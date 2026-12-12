//
//  LibraryModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Zustand und Aktionen der Bibliothek für die Oberfläche –
//  geladener Stand, gewählter Bereich, Sortierung, Suchtext und alle
//  Aktionen auf Notizen und Ordnern. Jede Aktion schreibt zuerst in die
//  Ablage und übernimmt das Ergebnis dann in den Stand; schlägt sie fehl,
//  bleibt der Stand unverändert und die Meldung steht in `errorMessage`.
//
//  Abgrenzung: Regeln für Bereiche und Sortierung → LibrarySnapshot (Kern);
//  Dateizugriffe → LibraryStore (Kern) über LibraryService.
//
//  Abhängigkeiten: Foundation, Observation, SchreibwerkKern, LibraryService,
//  DrawingMerger, ErrorText.
//

import Foundation
import Observation
import SchreibwerkKern

/// Zustand und Aktionen der Bibliothek.
@Observable
final class LibraryModel {
    /// Geladener Stand der Bibliothek.
    private(set) var snapshot = LibrarySnapshot()
    /// Gewählter Bereich; `nil`, solange auf schmalen Geräten die Seitenleiste zu sehen ist.
    var selectedSection: LibrarySection? = .all
    /// Sortierung der Notizen.
    var sortOrder: NoteSortOrder = .modifiedNewest
    /// Suchtext.
    var searchText = ""
    /// `true`, solange die Bibliothek geladen wird.
    private(set) var isLoading = false
    /// Meldung der zuletzt fehlgeschlagenen Aktion.
    var errorMessage: String?
    /// Anzahl der Einträge, die sich beim Laden nicht lesen ließen.
    private(set) var unreadableCount = 0
    /// Treffer der Volltextsuche je Notiz; `nil`, solange keine Suche läuft.
    private(set) var searchHits: [UUID: String]?

    /// Zugriff auf die Ablage.
    let service: LibraryService
    /// Liefert den aktuellen Zeitpunkt.
    private let now: () -> Date

    /// Legt das Modell an.
    ///
    /// - Parameters:
    ///   - service: Zugriff auf die Ablage.
    ///   - now: liefert den aktuellen Zeitpunkt (für Tests austauschbar).
    init(service: LibraryService, now: @escaping () -> Date = Date.init) {
        self.service = service
        self.now = now
    }

    /// Bereich, dessen Notizen gezeigt werden.
    var section: LibrarySection {
        selectedSection ?? .all
    }

    /// Notizen des gewählten Bereichs, sortiert und nach dem Suchtext gefiltert.
    var visibleNotes: [NoteMetadata] {
        let notes = snapshot.notes(in: section, sortedBy: sortOrder)
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return notes
        }
        return notes.filter { note in
            note.title.localizedStandardContains(query) || searchHits?[note.id] != nil
        }
    }

    /// Führt einen Zugriff auf die Ablage aus und fängt Fehler als Meldung ab.
    ///
    /// - Parameter work: Zugriff auf die Ablage.
    /// - Returns: Ergebnis oder `nil`, wenn der Zugriff fehlschlug.
    private func run<T: Sendable>(_ work: @Sendable (LibraryStore) throws -> T) async -> T? {
        do {
            return try await service.perform(work)
        } catch {
            errorMessage = ErrorText.message(for: error)
            return nil
        }
    }

    /// Lädt die Bibliothek neu: bereitet die Ablage vor, löst Konfliktkopien auf und liest den Stand.
    func reload() async {
        isLoading = true
        defer { isLoading = false }
        let time = now()
        let contents = await run { store -> LibraryContents in
            try store.prepare(now: time)
            let resolver = ConflictResolver(store: store) { DrawingMerger.merge(primary: $0, other: $1) }
            _ = try? resolver.resolveAll(now: time)
            return try store.loadLibrary()
        }
        guard let contents else {
            return
        }
        snapshot = LibrarySnapshot(notes: contents.notes, folders: contents.folders)
        unreadableCount = contents.unreadable.count
        if case .folder(let id) = section, snapshot.folder(id) == nil {
            selectedSection = .all
        }
    }

    /// Übernimmt die Treffer der Volltextsuche.
    ///
    /// - Parameter hits: Notiz → Fundstelle; `nil` beendet die Suche.
    func setSearchHits(_ hits: [UUID: String]?) {
        searchHits = hits
    }

    // MARK: - Notizen

    /// Bereinigt einen eingegebenen Titel; ein leerer Titel wird durch einen freien Vorschlag ersetzt.
    ///
    /// - Parameters:
    ///   - title: Eingabe.
    ///   - kind: Art der Notiz (für den Vorschlag).
    /// - Returns: Titel ohne Leerraum am Rand oder ein freier Standardtitel.
    func resolvedTitle(_ title: String, kind: NoteKind) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty else {
            return trimmed
        }
        let base = kind == .notebook ? String(localized: "Notizbuch") : String(localized: "Notiz")
        return snapshot.uniqueTitle(base: base)
    }

    /// Legt eine Notiz an.
    ///
    /// - Parameters:
    ///   - kind: Notizbuch oder lose Notiz.
    ///   - title: Titel; leer = freier Standardtitel.
    ///   - coverColorHex: Einbandfarbe als Hex-Text.
    ///   - paper: Papier.
    ///   - folderID: Ordner oder `nil`.
    /// - Returns: neue Notiz oder `nil` bei einem Fehler.
    @discardableResult
    func createNote(kind: NoteKind, title: String, coverColorHex: String, paper: PaperSettings, folderID: UUID?) async -> NoteMetadata? {
        let finalTitle = resolvedTitle(title, kind: kind)
        let time = now()
        let note = await run { store in
            try store.createNote(kind: kind, title: finalTitle, coverColorHex: coverColorHex, paper: paper, folderID: folderID, now: time)
        }
        if let note {
            snapshot.upsert(note)
        }
        return note
    }

    /// Ändert Titel, Einbandfarbe, Papier für neue Seiten und Ordner einer Notiz.
    ///
    /// - Parameters:
    ///   - id: Kennung der Notiz.
    ///   - title: neuer Titel; leer = bisheriger Titel bleibt.
    ///   - coverColorHex: neue Einbandfarbe.
    ///   - paper: Papier für neue Seiten.
    ///   - folderID: neuer Ordner oder `nil`.
    func updateNote(_ id: UUID, title: String, coverColorHex: String, paper: PaperSettings, folderID: UUID?) async {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let time = now()
        let note = await run { store in
            try store.updateNote(id, now: time) { note in
                if !trimmed.isEmpty {
                    note.title = trimmed
                }
                note.coverColorHex = coverColorHex
                note.defaultPaper = paper
                note.folderID = folderID
            }
        }
        if let note {
            snapshot.upsert(note)
        }
    }

    /// Verschiebt eine Notiz in einen Ordner.
    ///
    /// - Parameters:
    ///   - id: Kennung der Notiz.
    ///   - folderID: Zielordner oder `nil` für „ohne Ordner“.
    func move(_ id: UUID, toFolder folderID: UUID?) async {
        let time = now()
        let note = await run { store in
            try store.updateNote(id, now: time) { $0.folderID = folderID }
        }
        if let note {
            snapshot.upsert(note)
        }
    }

    /// Legt eine Notiz in den Papierkorb oder holt sie zurück.
    ///
    /// - Parameters:
    ///   - id: Kennung der Notiz.
    ///   - trashed: `true` = Papierkorb, `false` = wiederherstellen.
    func setTrashed(_ id: UUID, trashed: Bool) async {
        let time = now()
        let note = await run { store in
            try store.setTrashed(id, trashed: trashed, now: time)
        }
        if let note {
            snapshot.upsert(note)
        }
    }

    /// Löscht eine Notiz endgültig.
    ///
    /// - Parameter id: Kennung der Notiz.
    func deletePermanently(_ id: UUID) async {
        let done: Bool? = await run { store in
            try store.deleteNote(id)
            return true
        }
        if done == true {
            snapshot.removeNote(id)
        }
    }

    /// Löscht alle Notizen im Papierkorb endgültig.
    func emptyTrash() async {
        for note in snapshot.notes(in: .trash) {
            await deletePermanently(note.id)
        }
    }

    /// Dupliziert eine Notiz; die Kopie bekommt einen freien Titel.
    ///
    /// - Parameter id: Kennung der Vorlage.
    /// - Returns: Kopie oder `nil` bei einem Fehler.
    @discardableResult
    func duplicate(_ id: UUID) async -> NoteMetadata? {
        guard let source = snapshot.note(id) else {
            return nil
        }
        let title = snapshot.uniqueTitle(base: String(localized: "\(source.title) Kopie"))
        let time = now()
        let copy = await run { store in
            try store.duplicateNote(id, title: title, now: time)
        }
        if let copy {
            snapshot.upsert(copy)
        }
        return copy
    }

    /// Übernimmt eine Notiz, die an anderer Stelle geändert wurde (z. B. im Editor), in den Stand.
    ///
    /// - Parameter note: geänderte Notiz.
    func adopt(_ note: NoteMetadata) {
        snapshot.upsert(note)
    }

    // MARK: - Ordner

    /// Legt einen Ordner an.
    ///
    /// - Parameters:
    ///   - name: Name; leer = freier Standardname.
    ///   - colorHex: Kennfarbe als Hex-Text.
    /// - Returns: neuer Ordner oder `nil` bei einem Fehler.
    @discardableResult
    func createFolder(name: String, colorHex: String) async -> LibraryFolder? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? snapshot.uniqueFolderName(base: String(localized: "Neuer Ordner")) : trimmed
        let time = now()
        let folder = LibraryFolder(name: finalName, colorHex: colorHex, createdAt: time, modifiedAt: time)
        let saved: LibraryFolder? = await run { store in
            try store.saveFolder(folder)
            return folder
        }
        if let saved {
            snapshot.upsert(saved)
        }
        return saved
    }

    /// Ändert Name und Kennfarbe eines Ordners.
    ///
    /// - Parameters:
    ///   - id: Kennung des Ordners.
    ///   - name: neuer Name; leer = bisheriger Name bleibt.
    ///   - colorHex: neue Kennfarbe.
    func updateFolder(_ id: UUID, name: String, colorHex: String) async {
        guard var folder = snapshot.folder(id) else {
            return
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            folder.name = trimmed
        }
        folder.colorHex = colorHex
        folder.modifiedAt = now()
        let changed = folder
        let saved: LibraryFolder? = await run { store in
            try store.saveFolder(changed)
            return changed
        }
        if let saved {
            snapshot.upsert(saved)
        }
    }

    /// Löscht einen Ordner; seine Notizen bleiben ohne Ordner erhalten.
    ///
    /// - Parameter id: Kennung des Ordners.
    func deleteFolder(_ id: UUID) async {
        let time = now()
        let done: Bool? = await run { store in
            try store.deleteFolder(id, now: time)
            return true
        }
        if done == true {
            snapshot.removeFolder(id)
            if section == .folder(id) {
                selectedSection = .all
            }
        }
    }
}
