//
//  PDFStore.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//  Geändert: 25.12.2026 (v0.6.1: Übernahme von außen über `importFile`, SW-75)
//
//  Zweck: Ablage der Dokumentart „PDF“ in `Dokumente/<UUID>/`:
//  `dokument.json` (Beschreibung wie bei Notizen und Flächen),
//  `datei.pdf` (wird nie geändert) und `vorschau.jpg` (erste Seite).
//  Die PDF-Datei wird nur als Datei bewegt, nie in den Speicher gelesen.
//
//  Dazu `PDFPageID`: feste Kennungen der Seiten einer PDF-Datei, damit
//  gemerkte Seite, Ausschnitt und Suche dieselben Wege nehmen wie bei Notizen.
//
//  Abgrenzung: Titel, Farbe, Ordner, Papierkorb → `LibraryStore`;
//  Übertragen und lokale Kopien → `FileTransfer`.
//
//  Abhängigkeiten: Foundation, LibraryStore, StoragePaths.
//

import Foundation

/// Kennungen der Seiten einer PDF-Datei; sie ergeben sich aus der Position.
public enum PDFPageID {
    /// Kennung einer Seite.
    ///
    /// - Parameter index: Position ab 0.
    /// - Returns: Kennung; für dieselbe Position immer dieselbe.
    public static func id(_ index: Int) -> UUID {
        let part = UInt32(clamping: index).bigEndian
        return withUnsafeBytes(of: part) { bytes in
            UUID(uuid: (0x50, 0x44, 0x46, 0x53, 0x65, 0x69, 0x40, 0x65, 0x80, 0, 0, 0, bytes[0], bytes[1], bytes[2], bytes[3]))
        }
    }
}

public extension LibraryStore {
    /// Legt ein PDF-Dokument an.
    ///
    /// Verarbeitung: Erst kommt die Datei in die Ablage, dann das Vorschaubild,
    /// zuletzt die Beschreibung – vorher erscheint nichts in der Bibliothek.
    /// Scheitert etwas, bleibt nichts Halbes stehen.
    ///
    /// - Parameters:
    ///   - id: Kennung des neuen Dokuments.
    ///   - local: PDF-Datei auf dem Gerät.
    ///   - preview: Bild der ersten Seite oder `nil`.
    ///   - title: Titel.
    ///   - coverColorHex: Farbe der Karte als Hex-Text.
    ///   - folderID: Ordner oder `nil`.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Beschreibung.
    /// - Throws: Fehler des Dateisystems.
    func createPDF(
        id: UUID = UUID(), from local: URL, preview: Data?, title: String, coverColorHex: String, folderID: UUID? = nil, now: Date
    ) throws -> NoteMetadata {
        let note = NoteMetadata(id: id, kind: .pdf, title: title, coverColorHex: coverColorHex, folderID: folderID, createdAt: now, modifiedAt: now)
        do {
            try files.importFile(from: local, to: paths.documentItem(StoragePaths.pdfFile, id))
            if let preview {
                try files.write(preview, to: paths.documentItem(StoragePaths.previewFile, id))
            }
            try saveNote(note)
        } catch {
            try? files.remove(paths.folder(id, in: .documents))
            throw error
        }
        return note
    }

    /// Räumt ein PDF-Dokument weg, dessen Hinzufügen unterbrochen wurde (App beendet, bevor die Beschreibung stand).
    ///
    /// - Parameter id: Kennung.
    /// - Returns: `true`, wenn etwas zu entfernen war; ein fertiges Dokument bleibt.
    /// - Throws: `StorageError.notLoaded`, wenn sich der Stand nicht feststellen lässt; Fehler des Dateisystems.
    @discardableResult
    func removeUnfinishedPDF(_ id: UUID) throws -> Bool {
        let folder = paths.folder(id, in: .documents)
        guard try files.isPresent(folder), try !files.isPresent(paths.descriptionFile(id, in: .documents)) else {
            return false
        }
        try files.remove(folder)
        return true
    }

    /// Eintrag der PDF-Datei in der Ablage – nur ihr Stand, nie der Inhalt.
    ///
    /// - Parameter id: Kennung.
    /// - Returns: Eintrag mit Größe und der Angabe, ob sie schon auf dem Gerät liegt.
    /// - Throws: `StorageError.notFound`, wenn sie fehlt; `StorageError.notLoaded`, wenn sich der Ordner nicht auffrischen lässt.
    func pdfEntry(_ id: UUID) throws -> FileEntry {
        guard let entry = try files.entry(paths.documentItem(StoragePaths.pdfFile, id)) else {
            throw StorageError.notFound(StoragePaths.pdfFile)
        }
        return entry
    }

    /// Holt die PDF-Datei auf das Gerät.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - local: Ziel; noch nicht vorhanden.
    ///   - control: Fortschritt und Abbruch.
    /// - Throws: `CancellationError`, `StorageError`; sonst Fehler des Dateisystems.
    func fetchPDF(_ id: UUID, to local: URL, control: TransferControl) throws {
        try files.fetch(paths.documentItem(StoragePaths.pdfFile, id), to: local, control: control)
    }

    /// Liest das Vorschaubild eines PDF-Dokuments.
    ///
    /// - Parameter id: Kennung.
    /// - Returns: Bilddaten oder `nil`, wenn es keines gibt.
    /// - Throws: Fehler des Dateisystems.
    func loadPDFPreview(_ id: UUID) throws -> Data? {
        try files.readIfPresent(paths.documentItem(StoragePaths.previewFile, id))
    }
}
