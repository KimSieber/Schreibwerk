//
//  NoteAppend.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 19.12.2026 (v0.4.2)
//  Geändert: 22.12.2026 (v0.5.4: Verschieben oder Kopieren, SW-51)
//  Geändert: 25.12.2026 (v0.6.1: Namen von Anhängen geprüft, entfernt wird nur selbst Angelegtes, SW-75)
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
//    3. beim Verschieben die lose Notiz in den Papierkorb legen
//       (`trashedAt`); beim Kopieren bleibt sie, wo sie ist.
//  Vor dem ersten Schreiben wird geprüft, ob beide Dokumente vollständig
//  geladen sind (Leseweg seit 0.4); sonst `StorageError.notLoaded`, und
//  nichts ist geschrieben. Scheitert Schritt 1 oder 2, werden die schon
//  geschriebenen Kopien wieder entfernt. Kein neues Dateiformat.
//
//  Abhängigkeiten: Foundation, LibraryStore, StoragePaths, FileAccess,
//  PageTransfer (PageCopier).
//

import Foundation

/// Was beim Hinzufügen einer Notiz zu einem Notizbuch entstanden ist – genug, um es zurückzunehmen.
public struct NoteAppendRecord: Equatable, Sendable {
    /// Kennung der losen Notiz; nach dem Verschieben liegt sie im Papierkorb.
    public let sourceID: UUID
    /// `true`, wenn die lose Notiz verschoben wurde; `false`, wenn sie als Kopie hinzukam und selbst blieb.
    public let isMove: Bool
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
    ///   - isMove: `true`, wenn die lose Notiz verschoben wurde.
    public init(sourceID: UUID, notebookID: UUID, pageIDs: [UUID], attachments: [String], isMove: Bool = true) {
        self.isMove = isMove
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

    /// Fügt eine lose Notiz einem Notizbuch hinzu: Ihre Seiten kommen als Kopien ans Ende, sie selbst beim Verschieben in den Papierkorb.
    ///
    /// - Parameters:
    ///   - sourceID: Kennung der losen Notiz.
    ///   - notebookID: Kennung des Notizbuchs.
    ///   - isMove: `true` verschiebt; `false` kopiert, die lose Notiz bleibt.
    ///   - now: aktueller Zeitpunkt.
    ///   - checkpoint: wird nach jedem Schreibschritt gerufen; wirft er, bricht der Vorgang dort ab (für Tests).
    /// - Returns: Vermerk des Vorgangs für „Rückgängig“.
    /// - Throws: `StorageError.invalid`, wenn die Dokumente nicht passen; `StorageError.notLoaded`, wenn Notiz oder
    ///   Notizbuch nicht vollständig geladen sind (dann ist nichts geschrieben); sonst Fehler des Dateisystems.
    public func appendNote(
        _ sourceID: UUID,
        to notebookID: UUID,
        isMove: Bool = true,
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
        // Ein Name, der kein einfacher Dateiname ist, beendet den Vorgang hier – geschrieben ist noch nichts (SW-75).
        for page in pages {
            _ = try page.attachmentNames()
        }
        var copier = try PageCopier(store: self, from: sourceID, to: notebookID)

        var written: [UUID] = []
        /// Vermerk über das bisher Geschriebene.
        func record() -> NoteAppendRecord {
            NoteAppendRecord(
                sourceID: sourceID, notebookID: notebookID, pageIDs: written, attachments: copier.attachments.values.sorted(), isMove: isMove
            )
        }
        do {
            for (index, page) in pages.enumerated() {
                // Anhänge der Seite: Jede Kopie bekommt einen neu erzeugten Namen, die Verweise folgen.
                try copier.copyAttachments(of: page)
                let copy = copier.description(for: page)
                written.append(copy.id)
                try copier.write(copy, from: page, now: now)
                try checkpoint(.pageCopied(index))
            }
            try updateNote(notebookID, now: now) { $0.pageIDs.append(contentsOf: written) }
            try checkpoint(.orderExtended)
            if isMove {
                try setTrashed(sourceID, trashed: true, now: now)
            }
        } catch {
            // Nichts halb stehen lassen: Die Kopien verschwinden wieder; die lose Notiz ist unberührt.
            do {
                try removeAppended(record(), now: now)
            } catch let cleanup {
                // Gemeldet wird der eigentliche Fehler. Dass Kopien liegen geblieben sind, steht im Abgleichprotokoll;
                // als Seiten ohne Eintrag nimmt sie der Abgleich der Seiten später in das Notizbuch auf – verloren ist nichts.
                files.logFailure("Angefügte Seiten nicht wieder entfernt", cleanup, at: paths.note(notebookID))
            }
            throw error
        }
        return record()
    }

    /// Nimmt das Hinzufügen zurück: holt eine verschobene Notiz aus dem Papierkorb und entfernt die angefügten Seiten wieder.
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
        if record.isMove {
            try setTrashed(record.sourceID, trashed: false, now: now)
        }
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
        // Der Vermerk nennt nur Namen, die der Vorgang selbst erzeugt hat; was kein einfacher Dateiname ist, wird übergangen.
        for name in record.attachments.compactMap(AttachmentName.init) where !referenced.contains(name.value) {
            try files.remove(paths.attachment(name, record.notebookID))
        }
    }
}
