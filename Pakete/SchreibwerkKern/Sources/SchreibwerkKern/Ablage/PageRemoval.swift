//
//  PageRemoval.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-66)
//
//  Zweck: Entfernt mehrere Seiten einer Notiz in einem Zug und nimmt das
//  zurück. Vor dem Entfernen kommt der ganze Inhalt der Seiten samt ihren
//  Anhängen in einen Ordner auf dem Gerät, außerhalb der Ablage; aus ihm
//  stellt „Rückgängig“ sie mit ihren Kennungen an ihrer Stelle wieder her.
//
//  Reihenfolge des Schreibens: Beim Entfernen verlassen die Seiten zuerst
//  die Beschreibung der Notiz, dann verschwinden ihre Ordner; beim
//  Zurücknehmen umgekehrt. Bricht es dazwischen ab, nennt die Notiz nie
//  eine Seite, die es nicht gibt.
//
//  Abhängigkeiten: Foundation, LibraryStore, StoragePaths, FileAccess,
//  AttachmentName.
//

import Foundation

/// Was beim Löschen mehrerer Seiten entfernt wurde – genug, um es zurückzunehmen.
public struct PageRemovalRecord: Equatable, Sendable {
    /// Kennung der Notiz.
    public let noteID: UUID
    /// Kennungen der Seiten in ihrer Reihenfolge.
    public let pageIDs: [UUID]
    /// Positionen dieser Seiten vor dem Löschen.
    public let positions: [Int]
    /// Kennung der leeren Seite, die die Notiz bekam, weil sonst keine übrig wäre, oder `nil`.
    public let replacementID: UUID?
    /// Ordner auf dem Gerät mit dem Inhalt der Seiten.
    public let directory: URL
}

extension LibraryStore {
    /// Seiten einer Notiz mit ihren Positionen, in der Reihenfolge der Notiz.
    ///
    /// - Parameters:
    ///   - pageIDs: Kennungen in beliebiger Reihenfolge.
    ///   - note: Notiz.
    /// - Returns: Kennung und Position je Seite.
    /// - Throws: `StorageError.notFound`, wenn die Notiz eine der Seiten nicht hat oder keine genannt ist.
    func places(of pageIDs: [UUID], in note: NoteMetadata) throws -> [(id: UUID, position: Int)] {
        let wanted = Set(pageIDs)
        let places = note.pageIDs.enumerated().filter { wanted.contains($0.element) }.map { (id: $0.element, position: $0.offset) }
        guard !wanted.isEmpty, places.count == wanted.count else {
            throw StorageError.notFound(pageIDs.first { !note.pageIDs.contains($0) }?.uuidString ?? "")
        }
        return places
    }

    /// Entfernt Seiten in einem Zug. Eine Notiz behält immer mindestens eine Seite: Bleibt keine übrig, entsteht eine neue leere.
    ///
    /// - Parameters:
    ///   - pageIDs: Kennungen der Seiten.
    ///   - noteID: Kennung der Notiz.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: geänderte Notiz.
    /// - Throws: `StorageError.notFound`, wenn eine Seite nicht zur Notiz gehört; sonst Fehler beim Lesen oder Schreiben.
    @discardableResult
    public func removePages(_ pageIDs: [UUID], from noteID: UUID, now: Date) throws -> NoteMetadata {
        var note = try loadNote(noteID)
        let gone = try places(of: pageIDs, in: note).map(\.id)
        note.pageIDs.removeAll(where: gone.contains)
        if try existingPageIDs(of: note).isEmpty {
            let page = PageMetadata(paper: note.defaultPaper, createdAt: now, modifiedAt: now)
            try savePage(page, noteID: noteID)
            note.pageIDs.append(page.id)
        }
        note.modifiedAt = now
        try saveNote(note)
        for id in gone {
            try files.remove(paths.page(noteID, id))
        }
        try removeUnusedAttachments(noteID: noteID)
        return note
    }

    /// Entfernt Seiten und bewahrt ihren Inhalt auf dem Gerät auf, damit es sich zurücknehmen lässt.
    ///
    /// - Parameters:
    ///   - pageIDs: Kennungen der Seiten.
    ///   - noteID: Kennung der Notiz.
    ///   - directory: Ordner auf dem Gerät, außerhalb der Ablage; er wird angelegt.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: geänderte Notiz und Vermerk für „Rückgängig“.
    /// - Throws: `StorageError.notLoaded`, wenn etwas nicht vollständig geladen ist (dann ist nichts geschrieben);
    ///   sonst Fehler beim Lesen oder Schreiben.
    public func removePages(
        _ pageIDs: [UUID], from noteID: UUID, keepingIn directory: URL, now: Date
    ) throws -> (note: NoteMetadata, record: PageRemovalRecord) {
        let note = try loadNote(noteID)
        let places = try places(of: pageIDs, in: note)
        _ = try loadedPageIDs(of: note)
        for place in places {
            try files.ensureLoaded(paths.page(noteID, place.id))
        }
        for place in places {
            let folder = StoragePaths.pagesDirectory + "/" + place.id.uuidString
            for name in files.localStamps(under: paths.page(noteID, place.id)).keys {
                try keep(paths.page(noteID, place.id).appendingPathComponent(name), as: folder + "/" + name, in: directory)
            }
            for name in try loadPage(noteID: noteID, pageID: place.id).attachmentNames() {
                try keepAttachment(name, of: noteID, in: directory)
            }
        }
        let changed = try removePages(places.map(\.id), from: noteID, now: now)
        return (changed, PageRemovalRecord(
            noteID: noteID, pageIDs: places.map(\.id), positions: places.map(\.position),
            replacementID: changed.pageIDs.first { !note.pageIDs.contains($0) }, directory: directory
        ))
    }

    /// Legt eine Kopie einer Datei der Ablage auf dem Gerät ab.
    ///
    /// - Parameters:
    ///   - url: Datei der Ablage.
    ///   - path: Pfad der Kopie im Ordner auf dem Gerät.
    ///   - directory: Ordner auf dem Gerät.
    /// - Throws: Fehler beim Lesen oder Schreiben.
    private func keep(_ url: URL, as path: String, in directory: URL) throws {
        let target = directory.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try files.read(url).write(to: target, options: .atomic)
    }

    /// Legt eine Kopie eines Anhangs auf dem Gerät ab – als Datei, nie über den Arbeitsspeicher: Ein Anhang kann ein
    /// großes PDF sein, und mehrere Seiten nennen oft denselben.
    ///
    /// - Parameters:
    ///   - name: Name des Anhangs.
    ///   - noteID: Kennung der Notiz.
    ///   - directory: Ordner auf dem Gerät.
    /// - Throws: `StorageError.notLoaded`, wenn der Anhang sich nicht laden lässt; sonst Fehler beim Schreiben.
    private func keepAttachment(_ name: AttachmentName, of noteID: UUID, in directory: URL) throws {
        let target = directory.appendingPathComponent(StoragePaths.attachmentsDirectory + "/" + name.value)
        guard !FileManager.default.fileExists(atPath: target.path) else {
            return
        }
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        do {
            try files.fetch(paths.attachment(name, noteID), to: target)
        } catch StorageError.notFound {
            // Der Anhang fehlt schon in der Ablage: Es gibt nichts aufzubewahren, und die Seite lässt sich trotzdem löschen.
        }
    }

    /// Nimmt das Löschen zurück: Die Seiten stehen mit ihrem Inhalt wieder an ihrer Stelle.
    ///
    /// - Parameters:
    ///   - record: Vermerk des Löschens.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: geänderte Notiz.
    /// - Throws: Fehler beim Lesen oder Schreiben; der Inhalt auf dem Gerät bleibt dann für einen erneuten Versuch.
    public func undoRemoval(_ record: PageRemovalRecord, now: Date) throws -> NoteMetadata {
        let names = try FileManager.default.subpathsOfDirectory(atPath: record.directory.path)
        for name in names.sorted() {
            let source = record.directory.appendingPathComponent(name)
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: source.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
                continue
            }
            let target = paths.note(record.noteID).appendingPathComponent(name)
            if name.hasPrefix(StoragePaths.attachmentsDirectory + "/") {
                // Ein Anhang, den andere Seiten noch nutzen, ist geblieben und hat denselben Inhalt.
                if try !files.isPresent(target) {
                    try files.importFile(from: source, to: target)
                }
                continue
            }
            try files.write(try Data(contentsOf: source), to: target)
        }
        return try returnPages(record.pageIDs, at: record.positions, to: record.noteID, replacing: record.replacementID, now: now)
    }

    /// Nimmt zurückgekehrte Seiten wieder in die Notiz auf und entfernt die leere Seite, die inzwischen an ihre Stelle trat.
    ///
    /// - Parameters:
    ///   - pageIDs: Kennungen der Seiten, deren Ordner schon geschrieben sind, in ihrer Reihenfolge.
    ///   - positions: ihre früheren Positionen.
    ///   - noteID: Kennung der Notiz.
    ///   - replacementID: leere Seite oder `nil`; wurde sie inzwischen benutzt, bleibt sie.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: geänderte Notiz.
    /// - Throws: Fehler beim Lesen oder Schreiben.
    func returnPages(_ pageIDs: [UUID], at positions: [Int], to noteID: UUID, replacing replacementID: UUID?, now: Date) throws -> NoteMetadata {
        // Lässt sich nicht feststellen, ob die leere Seite benutzt wurde, bleibt sie stehen: eine Seite zu viel, kein Verlust.
        let replacement = replacementID.flatMap { (try? isUntouched($0, of: noteID)) == true ? $0 : nil }
        let note = try updateNote(noteID, now: now) { note in
            note.pageIDs.removeAll { $0 == replacement || pageIDs.contains($0) }
            for (id, position) in zip(pageIDs, positions) {
                note.pageIDs.insert(id, at: min(position, note.pageIDs.count))
            }
        }
        if let replacement {
            try files.remove(paths.page(noteID, replacement))
        }
        return note
    }
}
