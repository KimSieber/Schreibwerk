//
//  NoteAppend.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 19.12.2026 (v0.4.2)
//
//  Zweck: Fügt eine lose Notiz einem Notizbuch hinzu (SW-43) und nimmt
//  das wieder zurück. Alle Seiten der Notiz kommen in ihrer Reihenfolge
//  ans Ende des Notizbuchs – als Kopien mit neuen Kennungen, je mit
//  eigenem Papier und allem, was im Seitenordner liegt (Handschrift,
//  Aufträge, erkannter Text, Lage der Wörter, Vorschaubild); Anhänge
//  gehen mit, namensgleiche werden umbenannt und die Verweise angepasst.
//
//  Reihenfolge der Schreibschritte, damit bei einem Abbruch nichts
//  verloren geht und keine Seitenkennung zweimal vorkommt:
//    1. Anhänge und Seitenordner im Notizbuch schreiben,
//    2. Seitenfolge in `notiz.json` des Notizbuchs ergänzen,
//    3. lose Notiz in den Papierkorb legen (`trashedAt`).
//  Vor dem ersten Schreiben wird geprüft, ob beide Dokumente vollständig
//  geladen sind (Leseweg seit 0.4); sonst `StorageError.notLoaded`, und
//  nichts ist geschrieben. Scheitert Schritt 1 oder 2, werden die schon
//  geschriebenen Kopien wieder entfernt. Kein neues Dateiformat.
//
//  Abhängigkeiten: Foundation, LibraryStore, StoragePaths, FileAccess,
//  AssignmentStore (neue Kennungen der Aufträge).
//

import Foundation

/// Was beim Hinzufügen einer Notiz zu einem Notizbuch entstanden ist – genug, um es zurückzunehmen.
public struct NoteAppendRecord: Equatable, Sendable {
    /// Kennung der losen Notiz, die jetzt im Papierkorb liegt.
    public let sourceID: UUID
    /// Kennung des Notizbuchs.
    public let notebookID: UUID
    /// Kennungen der angefügten Seiten, in ihrer Reihenfolge.
    public let pageIDs: [UUID]
    /// Namen der Anhänge, die im Notizbuch dazugekommen sind.
    public let attachments: [String]

    /// Legt den Vermerk an.
    ///
    /// - Parameters:
    ///   - sourceID: Kennung der losen Notiz.
    ///   - notebookID: Kennung des Notizbuchs.
    ///   - pageIDs: Kennungen der angefügten Seiten.
    ///   - attachments: Namen der dazugekommenen Anhänge.
    public init(sourceID: UUID, notebookID: UUID, pageIDs: [UUID], attachments: [String]) {
        self.sourceID = sourceID
        self.notebookID = notebookID
        self.pageIDs = pageIDs
        self.attachments = attachments
    }
}

/// Schreibschritte des Hinzufügens; Tests brechen zwischen ihnen ab.
public enum NoteAppendStage: Equatable, Sendable {
    /// Eine Seite samt ihren Anhängen ist ins Notizbuch kopiert (Zählung ab 0).
    case pageCopied(Int)
    /// Die Seitenfolge des Notizbuchs ist ergänzt.
    case orderExtended
}

extension LibraryStore {
    /// Prüft, ob eine Notiz einem Notizbuch hinzugefügt werden kann.
    ///
    /// - Parameters:
    ///   - source: Notiz, die hinzugefügt werden soll.
    ///   - notebook: Ziel.
    /// - Returns: `true` für eine lose Notiz und ein Notizbuch, beide nicht im Papierkorb und nicht dasselbe Dokument.
    public static func canAppend(_ source: NoteMetadata, to notebook: NoteMetadata) -> Bool {
        source.kind == .looseNote && notebook.kind == .notebook && !source.isTrashed && !notebook.isTrashed && source.id != notebook.id
    }

    /// Fügt eine lose Notiz einem Notizbuch hinzu: Ihre Seiten kommen als Kopien ans Ende, sie selbst in den Papierkorb.
    ///
    /// - Parameters:
    ///   - sourceID: Kennung der losen Notiz.
    ///   - notebookID: Kennung des Notizbuchs.
    ///   - now: aktueller Zeitpunkt.
    ///   - checkpoint: wird nach jedem Schreibschritt gerufen; wirft er, bricht der Vorgang dort ab (für Tests).
    /// - Returns: Vermerk des Vorgangs für „Rückgängig“.
    /// - Throws: `StorageError.invalid`, wenn die Dokumente nicht passen; `StorageError.notLoaded`, wenn Notiz oder
    ///   Notizbuch nicht vollständig geladen sind (dann ist nichts geschrieben); sonst Fehler des Dateisystems.
    public func appendNote(
        _ sourceID: UUID,
        to notebookID: UUID,
        now: Date,
        checkpoint: (NoteAppendStage) throws -> Void = { _ in }
    ) throws -> NoteAppendRecord {
        // Erst lesen und prüfen – bis hierher wird nichts geschrieben.
        let source = try loadNote(sourceID)
        let notebook = try loadNote(notebookID)
        guard Self.canAppend(source, to: notebook) else {
            throw StorageError.invalid("append")
        }
        try files.ensureLoaded(paths.note(sourceID))
        guard try existingPageIDs(of: source) == source.pageIDs else {
            // Die Notiz nennt Seiten, die (noch) nicht da sind: Sie ist nicht vollständig.
            throw StorageError.notLoaded(StoragePaths.pagesDirectory)
        }
        _ = try loadedPageIDs(of: notebook)
        let pages = try source.pageIDs.map { try loadPage(noteID: sourceID, pageID: $0) }
        var takenNames = Set(try files.entryNames(in: paths.attachments(notebookID)))

        var written: [UUID] = []
        var attachments: [String: String] = [:]
        /// Vermerk über das bisher Geschriebene.
        func record() -> NoteAppendRecord {
            NoteAppendRecord(sourceID: sourceID, notebookID: notebookID, pageIDs: written, attachments: attachments.values.sorted())
        }
        do {
            for (index, page) in pages.enumerated() {
                // Anhänge der Seite: gleicher Name im Notizbuch → neuer Name, Verweise folgen.
                for name in page.referencedAttachments.sorted() where attachments[name] == nil {
                    var target = name
                    if takenNames.contains(target) {
                        let fileExtension = (name as NSString).pathExtension
                        target = UUID().uuidString + (fileExtension.isEmpty ? "" : "." + fileExtension)
                    }
                    takenNames.insert(target)
                    attachments[name] = target
                    try files.copy(from: paths.attachment(name, sourceID), to: paths.attachment(target, notebookID))
                }
                var copy = PageMetadata(
                    formatVersion: page.formatVersion, paper: page.paper, size: page.size, background: page.background,
                    elements: page.elements, createdAt: page.createdAt, modifiedAt: page.modifiedAt
                )
                if let background = page.background {
                    copy.background?.attachment = attachments[background.attachment] ?? background.attachment
                }
                copy.elements = page.elements.map { element in
                    var changed = element
                    changed.attachment = element.attachment.map { attachments[$0] ?? $0 }
                    return changed
                }
                written.append(copy.id)
                try files.copy(from: paths.page(sourceID, page.id), to: paths.page(notebookID, copy.id))
                try savePage(copy, noteID: notebookID)
                try renewAssignmentIDs(noteID: notebookID, pageID: copy.id, now: now)
                try checkpoint(.pageCopied(index))
            }
            try updateNote(notebookID, now: now) { $0.pageIDs.append(contentsOf: written) }
            try checkpoint(.orderExtended)
            try setTrashed(sourceID, trashed: true, now: now)
        } catch {
            // Nichts halb stehen lassen: Die Kopien verschwinden wieder; die lose Notiz ist unberührt.
            try? removeAppended(record(), now: now)
            throw error
        }
        return record()
    }

    /// Nimmt das Hinzufügen zurück: holt die lose Notiz aus dem Papierkorb und entfernt die angefügten Seiten wieder.
    ///
    /// Zuerst kommt die Notiz zurück, dann verschwinden die Kopien – bei einem Abbruch dazwischen ist nichts verloren.
    ///
    /// - Parameters:
    ///   - record: Vermerk des Hinzufügens.
    ///   - now: aktueller Zeitpunkt.
    /// - Throws: `StorageError.notLoaded`, wenn Notiz oder Notizbuch nicht geladen sind (dann ist nichts geschrieben);
    ///   sonst Fehler beim Lesen oder Schreiben.
    public func undoAppend(_ record: NoteAppendRecord, now: Date) throws {
        _ = try loadNote(record.notebookID)
        try setTrashed(record.sourceID, trashed: false, now: now)
        try removeAppended(record, now: now)
    }

    /// Entfernt angefügte Seiten und ihre Anhänge wieder aus dem Notizbuch.
    ///
    /// Ein Anhang bleibt, solange eine andere Seite des Notizbuchs auf ihn verweist.
    ///
    /// - Parameters:
    ///   - record: Vermerk mit Seiten und Anhängen.
    ///   - now: aktueller Zeitpunkt.
    /// - Throws: `StorageError` beim Lesen; Fehler des Dateisystems.
    private func removeAppended(_ record: NoteAppendRecord, now: Date) throws {
        let notebook = try loadNote(record.notebookID)
        let appended = Set(record.pageIDs)
        if notebook.pageIDs.contains(where: appended.contains) {
            try updateNote(record.notebookID, now: now) { $0.pageIDs.removeAll(where: appended.contains) }
        }
        for pageID in record.pageIDs {
            try files.remove(paths.page(record.notebookID, pageID))
        }
        var referenced = Set<String>()
        for pageID in notebook.pageIDs where !appended.contains(pageID) {
            referenced.formUnion((try? loadPage(noteID: record.notebookID, pageID: pageID))?.referencedAttachments ?? Set(record.attachments))
        }
        for name in record.attachments where !referenced.contains(name) {
            try files.remove(paths.attachment(name, record.notebookID))
        }
    }
}
