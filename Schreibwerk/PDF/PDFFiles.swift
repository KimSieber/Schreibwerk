//
//  PDFFiles.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//
//  Zweck: Umgang mit den großen Dateien der PDF-Dokumente.
//  - `PDFFiles`: holt eine PDF-Datei einmal auf das Gerät und gibt danach
//    die lokale Kopie heraus. Übertragen wird neben den übrigen Zugriffen
//    auf die Ablage, damit ein langer Download nichts aufhält; im
//    Hintergrund ruht auch das, danach beginnt es von vorn.
//  - `PDFLibrary`: hinzufügen und duplizieren mit Fortschritt und Abbruch.
//  - `PDFProblem`: verständliche Meldungen zu unbrauchbaren Dateien.
//
//  Abgrenzung: Ablage und Zwischenspeicher → Kern (`PDFStore`,
//  `FileTransfer`); Zeichnen der Seiten → `PDFSource`.
//
//  Abhängigkeiten: Foundation, Observation, SchreibwerkKern,
//  LibraryService, PDFSource, ErrorText.
//

import Foundation
import Observation
import SchreibwerkKern

/// Grund, warum sich eine PDF-Datei nicht zeigen lässt.
nonisolated enum PDFProblem: LocalizedError, Equatable {
    /// Die Datei ist kein lesbares PDF.
    case damaged
    /// Die Datei hat keinen Inhalt oder keine Seite.
    case empty
    /// Die Datei ist mit einem Kennwort geschützt.
    case locked

    /// Meldung in der Sprache der Oberfläche.
    var errorDescription: String? {
        switch self {
        case .damaged: String(localized: "Diese PDF-Datei ist beschädigt und lässt sich nicht öffnen.")
        case .empty: String(localized: "Diese PDF-Datei ist leer.")
        case .locked: String(localized: "Diese PDF-Datei ist mit einem Kennwort geschützt. Bitte entferne den Schutz und füge sie dann noch einmal hinzu.")
        }
    }
}

/// Holt PDF-Dateien der Ablage auf das Gerät.
struct PDFFiles {
    /// Zugriff auf die Ablage.
    let service: LibraryService
    /// Kopien auf dem Gerät.
    var cache = LocalFileCache(directory: URL.cachesDirectory.appending(path: "PDF", directoryHint: .isDirectory))

    /// Führt eine lange Übertragung neben den übrigen Zugriffen auf die Ablage aus.
    ///
    /// Verarbeitung: Ist die App im Hintergrund, wartet die Übertragung; wird sie dabei unterbrochen, beginnt sie
    /// nach der Rückkehr von vorn.
    ///
    /// - Parameter work: Übertragung; erhält die Ablage.
    /// - Returns: Ergebnis.
    /// - Throws: Fehler der Übertragung.
    func transfer<T: Sendable>(_ work: @escaping @Sendable (LibraryStore) throws -> T) async throws -> T {
        let gate = service.gate, store = service.store
        while true {
            while !gate.isOpen {
                await gate.waitUntilOpen()
            }
            let closings = gate.closings
            do {
                return try await Task.detached(priority: .userInitiated) { try work(store) }.value
            } catch where StorageError.isNotLoaded(error) && gate.closings != closings {
                continue
            }
        }
    }

    /// Kopie einer PDF-Datei auf dem Gerät; fehlt sie, wird sie einmal geholt.
    ///
    /// - Parameters:
    ///   - id: Kennung des Dokuments.
    ///   - control: Fortschritt und Abbruch.
    /// - Returns: Pfad der Kopie.
    /// - Throws: `CancellationError`, `StorageError`; sonst Fehler des Dateisystems.
    func localFile(_ id: UUID, control: TransferControl) async throws -> URL {
        let entry = try await service.perform { try $0.pdfEntry(id) }
        // Ein Platzhalter nennt seine Größe nicht verlässlich; die Datei selbst ändert sich nie.
        if let copy = cache.existing(id, size: entry.isPlaceholder ? nil : entry.stamp?.size) {
            return copy
        }
        let part = try cache.partial()
        do {
            try await transfer { try $0.fetchPDF(id, to: part, control: control) }
            return try cache.adopt(part, as: id)
        } catch {
            try? FileManager.default.removeItem(at: part)
            throw error
        }
    }
}

/// Hinzufügen und Duplizieren von PDF-Dokumenten.
@Observable
final class PDFLibrary {
    /// Laufender Vorgang.
    struct Work {
        /// Titel des entstehenden Dokuments.
        let title: String
        /// Fortschritt (0…1); `nil`, solange er nicht bekannt ist.
        var progress: Double?
        /// Steuerung zum Abbrechen.
        let control: TransferControl
    }

    /// Schlüssel des Dokuments, das gerade entsteht: Wird die App dabei beendet, räumt der nächste Start es weg.
    nonisolated static let unfinishedKey = "pdf.unfinished"
    /// Längste Seite des Vorschaubilds in Bildpunkten.
    static let previewSide: CGFloat = 900

    /// Zugang zu den Dateien.
    @ObservationIgnored let files: PDFFiles
    /// Einstellungen des Geräts.
    @ObservationIgnored private let defaults: UserDefaults
    /// Laufender Vorgang; `nil`, wenn nichts entsteht.
    private(set) var work: Work?

    /// Legt den Zugang an.
    ///
    /// - Parameters:
    ///   - files: Zugang zu den Dateien.
    ///   - defaults: Einstellungen des Geräts.
    init(files: PDFFiles, defaults: UserDefaults) {
        self.files = files
        self.defaults = defaults
    }

    /// Bricht den laufenden Vorgang ab.
    func cancel() {
        work?.control.cancel()
    }

    /// Räumt ein Dokument weg, dessen Entstehen unterbrochen wurde.
    func removeUnfinished() async {
        guard work == nil, let id = defaults.string(forKey: Self.unfinishedKey).flatMap(UUID.init(uuidString:)) else {
            return
        }
        if (try? await files.service.perform({ try $0.removeUnfinishedPDF(id) })) != nil {
            defaults.removeObject(forKey: Self.unfinishedKey)
        }
    }

    /// Fügt eine gewählte PDF-Datei der Ablage hinzu.
    ///
    /// Verarbeitung: Die Datei wird auf das Gerät kopiert und geprüft (lesbar, nicht leer, ohne Kennwort); dann kommt sie
    /// mit dem Bild ihrer ersten Seite in die Ablage. Beschrieben wird das Dokument zuletzt.
    ///
    /// - Parameters:
    ///   - url: gewählte Datei.
    ///   - title: Titel.
    ///   - coverColorHex: Farbe der Karte.
    ///   - folderID: Ordner oder `nil`.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: neues Dokument; `nil`, wenn abgebrochen wurde oder schon ein Vorgang läuft.
    /// - Throws: `PDFProblem`, `StorageError`; sonst Fehler des Dateisystems.
    func add(_ url: URL, title: String, coverColorHex: String, folderID: UUID?, now: Date) async throws -> NoteMetadata? {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer {
            if isScoped {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return try await perform(title: title) { control in
            let part = try self.files.cache.partial()
            do {
                let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
                _ = try await self.files.transfer { store in
                    try DiskBackend().fetch(
                        url, to: part, deadline: FileAccess.deadline(store.files.settings.fileDeadline, bytes: size), control: control
                    )
                }
                return part
            } catch {
                try? FileManager.default.removeItem(at: part)
                throw error
            }
        } store: { local, id, preview, store in
            try store.createPDF(id: id, from: local, preview: preview, title: title, coverColorHex: coverColorHex, folderID: folderID, now: now)
        }
    }

    /// Dupliziert ein PDF-Dokument.
    ///
    /// - Parameters:
    ///   - source: Vorlage.
    ///   - title: Titel der Kopie.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Kopie; `nil`, wenn abgebrochen wurde oder schon ein Vorgang läuft.
    /// - Throws: `PDFProblem`, `StorageError`; sonst Fehler des Dateisystems.
    func duplicate(_ source: NoteMetadata, title: String, now: Date) async throws -> NoteMetadata? {
        try await perform(title: title) { control in
            let original = try await self.files.localFile(source.id, control: control)
            let part = try self.files.cache.partial()
            try TransferControl().copy(from: original, to: part)
            return part
        } store: { local, id, preview, store in
            try store.createPDF(
                id: id, from: local, preview: preview, title: title, coverColorHex: source.coverColorHex, folderID: source.folderID, now: now
            )
        }
    }

    /// Führt einen Vorgang mit Fortschritt und Abbruch aus.
    ///
    /// - Parameters:
    ///   - title: Titel des entstehenden Dokuments.
    ///   - fetch: legt die Datei als Teilkopie auf dem Gerät ab.
    ///   - store: legt das Dokument in der Ablage an.
    /// - Returns: neues Dokument; `nil`, wenn abgebrochen wurde oder schon ein Vorgang läuft.
    /// - Throws: Fehler eines der Schritte.
    private func perform(
        title: String, fetch: (TransferControl) async throws -> URL,
        store: @escaping @Sendable (URL, UUID, Data?, LibraryStore) throws -> NoteMetadata
    ) async throws -> NoteMetadata? {
        guard work == nil else {
            return nil
        }
        let control = TransferControl { [weak self] value in
            Task { @MainActor [weak self] in self?.work?.progress = value }
        }
        work = Work(title: title, progress: nil, control: control)
        defer { work = nil }
        let id = UUID()
        do {
            let part = try await fetch(control)
            let preview: Data?
            do {
                let side = Self.previewSide
                preview = try await Task.detached { try await PDFSource(url: part).preview(longestSide: side) }.value
            } catch {
                try? FileManager.default.removeItem(at: part)
                throw error
            }
            let local = try files.cache.adopt(part, as: id)
            defaults.set(id.uuidString, forKey: Self.unfinishedKey)
            let note = try await files.transfer { target in
                guard !control.isCancelled else {
                    throw CancellationError()
                }
                return try store(local, id, preview, target)
            }
            defaults.removeObject(forKey: Self.unfinishedKey)
            guard !control.isCancelled else {
                try await files.service.perform { try $0.deleteNote(id) }
                files.cache.remove(id)
                return nil
            }
            return note
        } catch is CancellationError {
            files.cache.remove(id)
            defaults.removeObject(forKey: Self.unfinishedKey)
            return nil
        } catch {
            files.cache.remove(id)
            throw error
        }
    }
}
