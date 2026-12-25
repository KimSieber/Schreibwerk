//
//  PageTransfer.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.4, SW-51)
//  Geändert: 25.12.2026 (v0.6.1: kopierte Anhänge bekommen immer neu erzeugte Namen, SW-75)
//
//  Zweck: Kopiert Seiten samt allem, was in ihrem Ordner liegt, von einem
//  Dokument in ein anderes, und löst eine Seite eines Notizbuchs als
//  eigene lose Notiz heraus (Verschieben oder Kopieren), umkehrbar.
//
//  - `PageCopier`: Kopie einer Seite mit neuer Kennung, neuen Kennungen der
//    Aufträge und mitgenommenen Anhängen; namensgleiche werden umbenannt
//    und die Verweise angepasst. Auch das Hinzufügen zu einem Notizbuch
//    (NoteAppend) kopiert damit.
//  - `extractPage` / `undoExtract`: Schreibreihenfolge
//      1. neue Notiz vollständig schreiben – Anhänge, Seite, zuletzt
//         `notiz.json`; erst damit gibt es sie,
//      2. beim Verschieben die Seite aus dem Notizbuch nehmen.
//    Bricht Schritt 1 ab, verschwindet das Geschriebene wieder; bricht
//    Schritt 2 ab, ist die Seite noch im Notizbuch, und die Kopie wird
//    entfernt. Vor dem ersten Schreiben wird geprüft, ob Notizbuch und
//    Seite vollständig geladen sind.
//
//  Abhängigkeiten: Foundation, LibraryStore, StoragePaths, FileAccess,
//  AssignmentStore (neue Kennungen der Aufträge).
//

import Foundation

/// Was beim Herauslösen einer Seite entstanden ist – genug, um es zurückzunehmen.
public struct PageExtractRecord: Equatable, Sendable {
    /// Kennung des Notizbuchs.
    public let notebookID: UUID
    /// Kennung der Seite im Notizbuch.
    public let pageID: UUID
    /// Position der Seite im Notizbuch vor dem Herauslösen.
    public let position: Int
    /// `true`, wenn die Seite aus dem Notizbuch entfernt wurde.
    public let isMove: Bool
    /// Kennung der Seite, die das Notizbuch bekam, weil es sonst leer gewesen wäre, oder `nil`.
    public let replacementID: UUID?
    /// Die neue lose Notiz, wie sie angelegt wurde.
    public let note: NoteMetadata
    /// Stände der Dateien der neuen Notiz unmittelbar nach dem Anlegen; daran zeigt sich, ob sie inzwischen geändert wurde.
    let stamps: [String: FileStamp]
}

/// Schreibschritte des Herauslösens; Tests brechen zwischen ihnen ab.
public enum PageExtractStage: Equatable, Sendable {
    /// Anhänge und Seite der neuen Notiz sind geschrieben, ihre Beschreibung noch nicht.
    case pageCopied
    /// Die neue Notiz ist vollständig.
    case noteWritten
    /// Die Seite ist aus dem Notizbuch entfernt.
    case pageRemoved
}

/// Kopiert Seiten von einem Dokument in ein anderes.
struct PageCopier {
    /// Ablage.
    let store: LibraryStore
    /// Quelle.
    let sourceID: UUID
    /// Ziel.
    let targetID: UUID
    /// Namen der Anhänge: in der Quelle → im Ziel. Im Ziel stehen nur Namen, die dieser Vorgang erzeugt hat.
    private(set) var attachments: [String: String] = [:]

    /// Bereitet das Kopieren vor.
    ///
    /// - Parameters:
    ///   - store: Ablage.
    ///   - sourceID: Kennung der Quelle.
    ///   - targetID: Kennung des Ziels.
    /// - Throws: `StorageError.notLoaded`, wenn sich die Anhänge des Ziels nicht auflisten lassen – das Ziel ist dann
    ///   nicht vollständig geladen, und es wird nichts geschrieben.
    init(store: LibraryStore, from sourceID: UUID, to targetID: UUID) throws {
        self.store = store
        self.sourceID = sourceID
        self.targetID = targetID
        _ = try store.files.entryNames(in: store.paths.attachments(targetID))
    }

    /// Kopiert die Anhänge, auf die eine Seite verweist.
    ///
    /// Sicherheit (SW-75): Jede Kopie bekommt einen neu erzeugten Namen; der Name im Ziel hängt nie von gespeichertem
    /// Text ab, und im Vermerk des Vorgangs steht nur, was er selbst angelegt hat. Ein Name der Quelle, der kein
    /// einfacher Dateiname ist, bricht ab, bevor für diese Seite etwas kopiert ist.
    ///
    /// - Parameter page: Seite der Quelle.
    /// - Throws: `StorageError.invalid` bei einem unzulässigen Namen; sonst Fehler des Dateisystems.
    mutating func copyAttachments(of page: PageMetadata) throws {
        let names = try page.attachmentNames()
        for name in names where attachments[name.value] == nil {
            let target = AttachmentName.generated(fileExtension: name.fileExtension)
            attachments[name.value] = target.value
            try store.files.copy(from: store.paths.attachment(name, sourceID), to: store.paths.attachment(target, targetID))
        }
    }

    /// Beschreibung der Kopie: neue Kennung, sonst alles wie in der Quelle, Verweise auf die Anhänge des Ziels.
    ///
    /// - Parameter page: Seite der Quelle.
    /// - Returns: Beschreibung der Kopie.
    func description(for page: PageMetadata) -> PageMetadata {
        var copy = PageMetadata(
            formatVersion: page.formatVersion, paper: page.paper, size: page.size, background: page.background,
            elements: page.elements, createdAt: page.createdAt, modifiedAt: page.modifiedAt
        )
        if let background = page.background {
            copy.background?.attachment = attachments[background.attachment] ?? background.attachment
        }
        // Die Formen kommen mit dem Ordner der Seite und bekommen dort eigene Kennungen (`write`).
        copy.elements = page.elements.filter { $0.kind != .shape }.map { element in
            var changed = element
            changed.attachment = element.attachment.map { attachments[$0] ?? $0 }
            return changed
        }
        return copy
    }

    /// Schreibt den Ordner der Kopie: alles aus dem Ordner der Seite, ihre neue Beschreibung und neue Kennungen der Aufträge.
    ///
    /// - Parameters:
    ///   - copy: Beschreibung der Kopie.
    ///   - page: Seite der Quelle.
    ///   - now: aktueller Zeitpunkt.
    /// - Throws: Fehler des Dateisystems.
    func write(_ copy: PageMetadata, from page: PageMetadata, now: Date) throws {
        try store.files.copy(from: store.paths.page(sourceID, page.id), to: store.paths.page(targetID, copy.id))
        try store.savePage(copy, noteID: targetID)
        try store.renewShapeIDs(in: store.paths.page(targetID, copy.id))
        try store.renewSlipIDs(noteID: targetID, pageID: copy.id)
        try store.renewAssignmentIDs(noteID: targetID, pageID: copy.id, now: now)
    }
}

extension LibraryStore {
    /// Löst eine Seite eines Notizbuchs als eigene lose Notiz heraus.
    ///
    /// Die Notiz bekommt Papier, Ordner und Farbe des Notizbuchs bzw. der Seite und den ganzen Inhalt der Seite.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite.
    ///   - notebookID: Kennung des Notizbuchs.
    ///   - title: Titel der neuen Notiz.
    ///   - isMove: `true` entfernt die Seite danach aus dem Notizbuch; war es die einzige, bekommt es eine leere.
    ///   - now: aktueller Zeitpunkt.
    ///   - noteID: Kennung der neuen Notiz. Wer sie vorgibt, kann einen unterbrochenen Vorgang später wegräumen
    ///     (siehe `removeUnfinishedNote`).
    ///   - checkpoint: wird nach jedem Schreibschritt gerufen; wirft er, bricht der Vorgang dort ab (für Tests).
    /// - Returns: Vermerk des Vorgangs für „Rückgängig“.
    /// - Throws: `StorageError.invalid`, wenn das Dokument kein Notizbuch ist; `StorageError.notFound`, wenn es die Seite
    ///   nicht hat; `StorageError.notLoaded`, wenn etwas nicht vollständig geladen ist (dann ist nichts geschrieben);
    ///   sonst Fehler des Dateisystems.
    public func extractPage(
        _ pageID: UUID, from notebookID: UUID, title: String, isMove: Bool, now: Date, noteID: UUID = UUID(),
        checkpoint: (PageExtractStage) throws -> Void = { _ in }
    ) throws -> PageExtractRecord {
        // Erst lesen und prüfen – bis hierher wird nichts geschrieben.
        let notebook = try loadNote(notebookID)
        guard notebook.kind == .notebook, !notebook.isTrashed else {
            throw StorageError.invalid("extract")
        }
        guard let position = notebook.pageIDs.firstIndex(of: pageID) else {
            throw StorageError.notFound(pageID.uuidString)
        }
        _ = try loadedPageIDs(of: notebook)
        try files.ensureLoaded(paths.page(notebookID, pageID))
        let page = try loadPage(noteID: notebookID, pageID: pageID)
        // Ein Name, der kein einfacher Dateiname ist, beendet den Vorgang hier – geschrieben ist noch nichts (SW-75).
        for name in try page.attachmentNames() {
            _ = try files.read(paths.attachment(name, notebookID))
        }

        var copied: PageMetadata?
        do {
            var copier = try PageCopier(store: self, from: notebookID, to: noteID)
            try copier.copyAttachments(of: page)
            let copy = copier.description(for: page)
            copied = copy
            try copier.write(copy, from: page, now: now)
            try checkpoint(.pageCopied)
            let note = NoteMetadata(
                id: noteID, kind: .looseNote, title: title, coverColorHex: notebook.coverColorHex, folderID: notebook.folderID,
                createdAt: now, modifiedAt: now, pageIDs: [copy.id], defaultPaper: page.background == nil ? page.paper : notebook.defaultPaper
            )
            try saveNote(note)
            try checkpoint(.noteWritten)
            var replacement: UUID?
            if isMove {
                let changed = try removePage(noteID: notebookID, pageID: pageID, now: now)
                replacement = changed.pageIDs.first { !notebook.pageIDs.contains($0) }
                try checkpoint(.pageRemoved)
            }
            return PageExtractRecord(
                notebookID: notebookID, pageID: pageID, position: position, isMove: isMove, replacementID: replacement, note: note,
                stamps: files.localStamps(under: paths.note(noteID))
            )
        } catch {
            // Nichts halb stehen lassen. Solange die Seite noch im Notizbuch steht, verschwindet die Kopie wieder;
            // ist sie dort schon fort, bleibt die neue Notiz – sonst wäre der Inhalt verloren.
            let isStillThere = (try? loadNote(notebookID))?.pageIDs.contains(pageID) ?? false
            if isStillThere || copied == nil {
                do {
                    try files.remove(paths.note(noteID))
                } catch let cleanup {
                    // Gemeldet wird der eigentliche Fehler; der liegen gebliebene Ordner steht im Abgleichprotokoll.
                    // Wer die Kennung vorgegeben hat, räumt ihn später weg (`removeUnfinishedNote`).
                    files.logFailure("Unfertige Notiz nicht entfernt", cleanup, at: paths.note(noteID))
                }
            }
            throw error
        }
    }

    /// Räumt den Ordner einer Notiz weg, deren Entstehen beim Herauslösen unterbrochen wurde (seit 0.6.1, SW-78).
    ///
    /// Die Beschreibung der neuen Notiz wird geschrieben, bevor die Seite das Notizbuch verlässt: Ein Ordner ohne
    /// Beschreibung enthält deshalb nichts, was es nicht noch im Notizbuch gibt. Aufgerufen wird das nur für eine
    /// Kennung, die dieses Gerät selbst vergeben hat – ein Ordner ohne Beschreibung kann sonst auch eine Notiz sein,
    /// die von einem anderen Gerät erst ankommt.
    ///
    /// - Parameter id: Kennung der Notiz, die entstehen sollte.
    /// - Returns: `true`, wenn etwas zu entfernen war; eine fertige Notiz bleibt.
    /// - Throws: `StorageError.notLoaded`, wenn sich der Stand nicht feststellen lässt; Fehler des Dateisystems.
    @discardableResult
    public func removeUnfinishedNote(_ id: UUID) throws -> Bool {
        let folder = paths.note(id)
        guard try files.isPresent(folder), try !files.isPresent(paths.noteFile(id)) else {
            return false
        }
        try files.remove(folder)
        return true
    }

    /// Nimmt das Herauslösen zurück.
    ///
    /// Nach dem Verschieben kommt die Seite an ihre alte Stelle – mit dem Inhalt, den die neue Notiz jetzt trägt –, danach
    /// verschwindet die Notiz. Nach dem Kopieren verschwindet nur die Notiz. Hat sie inzwischen jemand geändert, etwa auf
    /// einem anderen Gerät, wird sie nicht gelöscht, sondern in den Papierkorb gelegt.
    ///
    /// - Parameters:
    ///   - record: Vermerk des Herauslösens.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: das Notizbuch und die neue Notiz, falls sie im Papierkorb liegt.
    /// - Throws: `StorageError.notLoaded`, wenn etwas nicht vollständig geladen ist (dann ist nichts geschrieben); sonst
    ///   Fehler beim Lesen oder Schreiben.
    public func undoExtract(_ record: PageExtractRecord, now: Date) throws -> (notebook: NoteMetadata, trashed: NoteMetadata?) {
        var notebook = try loadNote(record.notebookID)
        let noteID = record.note.id
        let isPresent = try files.isPresent(paths.noteFile(noteID))
        if isPresent {
            try files.ensureLoaded(paths.note(noteID))
        }
        let isChanged = isPresent && files.localStamps(under: paths.note(noteID)).filter { !Self.isDerived($0.key) }
            != record.stamps.filter { !Self.isDerived($0.key) }
        if record.isMove, !notebook.pageIDs.contains(record.pageID) {
            guard isPresent, let pageID = try loadNote(noteID).pageIDs.first else {
                throw StorageError.notFound(noteID.uuidString)
            }
            let page = try loadPage(noteID: noteID, pageID: pageID)
            var copier = try PageCopier(store: self, from: noteID, to: record.notebookID)
            try copier.copyAttachments(of: page)
            // Die Seite bekommt ihre alte Kennung zurück: Merker und Verweise darauf gelten wieder.
            let restored = copier.description(for: page).withID(record.pageID)
            try files.remove(paths.page(record.notebookID, record.pageID))
            try copier.write(restored, from: page, now: now)
            let replacement = record.replacementID.flatMap { try? isUntouched($0, of: record.notebookID) ? $0 : nil }
            notebook = try updateNote(record.notebookID, now: now) { note in
                note.pageIDs.removeAll { $0 == replacement || $0 == record.pageID }
                note.pageIDs.insert(record.pageID, at: min(record.position, note.pageIDs.count))
            }
            if let replacement {
                try files.remove(paths.page(record.notebookID, replacement))
            }
        }
        guard isPresent else {
            return (notebook, nil)
        }
        if isChanged {
            return (notebook, try setTrashed(noteID, trashed: true, now: now))
        }
        try deleteNote(noteID)
        return (notebook, nil)
    }

    /// `true` für Dateien, die das Gerät von selbst neu erzeugt: erkannter Text, Lage der Wörter und Vorschaubild sind keine Änderung.
    ///
    /// - Parameter path: Pfad der Datei relativ zum Ordner der Notiz.
    /// - Returns: `true` für eine abgeleitete Datei.
    private static func isDerived(_ path: String) -> Bool {
        let name = (path as NSString).lastPathComponent
        if StoragePaths.isDerivedSlipFile(path) {
            return true
        }
        return [StoragePaths.previewFile, StoragePaths.textFile, StoragePaths.layoutFile, StoragePaths.readingsFile].contains(name)
    }

    /// Prüft, ob eine Seite noch leer ist, wie sie beim Herauslösen der einzigen Seite entstand.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite.
    ///   - noteID: Kennung des Notizbuchs.
    /// - Returns: `true` ohne Handschrift, Elemente, Aufträge und Hintergrund.
    /// - Throws: `StorageError.notLoaded`, wenn sich das nicht feststellen lässt.
    private func isUntouched(_ pageID: UUID, of noteID: UUID) throws -> Bool {
        let page = try loadPage(noteID: noteID, pageID: pageID)
        let names = Set(try files.entryNames(in: paths.page(noteID, pageID)))
        let derived: Set<String> = [
            StoragePaths.pageFile, StoragePaths.previewFile, StoragePaths.textFile, StoragePaths.layoutFile, StoragePaths.readingsFile,
        ]
        return page.elements.isEmpty && page.background == nil && names.isSubset(of: derived)
    }
}
