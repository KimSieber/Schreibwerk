//
//  CoverStore.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//
//  Zweck: Einbandbild eines Notizbuchs in der Ablage (SW-28) – eine
//  zusätzliche Datei `einband.jpg` im Ordner der Notiz. Die Beschreibung
//  der Notiz bleibt unverändert: Vorhanden ist das Bild, wenn die Datei
//  da ist. Eine ältere Version übergeht die Datei; „Duplizieren“ nimmt sie
//  mit, weil der ganze Ordner kopiert wird.
//
//  Abgrenzung: Verkleinern und Umwandeln des Bilds → App (`PickedImage`).
//
//  Abhängigkeiten: Foundation, LibraryStore, StoragePaths, FileAccess.
//

import Foundation

extension LibraryStore {
    /// Liest das Einbandbild eines Notizbuchs.
    ///
    /// - Parameter noteID: Kennung der Notiz.
    /// - Returns: Bilddaten oder `nil`, wenn das Notizbuch kein Einbandbild hat.
    /// - Throws: Fehler des Dateisystems; `StorageError.notLoaded`, solange die Datei noch nicht geladen ist.
    public func loadCoverImage(noteID: UUID) throws -> Data? {
        try files.readIfPresent(paths.coverImage(noteID))
    }

    /// Legt das Einbandbild eines Notizbuchs ab oder ersetzt es.
    ///
    /// - Parameters:
    ///   - data: Bilddaten (JPEG).
    ///   - noteID: Kennung der Notiz.
    /// - Throws: `StorageError`, wenn es die Notiz nicht gibt; Fehler des Dateisystems.
    public func saveCoverImage(_ data: Data, noteID: UUID) throws {
        _ = try loadNote(noteID)
        try files.write(data, to: paths.coverImage(noteID))
    }

    /// Entfernt das Einbandbild eines Notizbuchs.
    ///
    /// - Parameter noteID: Kennung der Notiz.
    /// - Throws: Fehler des Dateisystems.
    public func removeCoverImage(noteID: UUID) throws {
        try files.remove(paths.coverImage(noteID))
    }
}
