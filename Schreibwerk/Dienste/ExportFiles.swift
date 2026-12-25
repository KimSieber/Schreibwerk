//
//  ExportFiles.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1, SW-79)
//
//  Zweck: Ordner für exportierte PDF-Dateien im temporären Verzeichnis und
//  ihr Aufräumen. Jeder Export bekommt einen eigenen Ordner, damit die
//  Datei den Titel der Notiz tragen kann. Vorher blieb jeder dieser Ordner
//  liegen, bis das System den temporären Bereich leerte – bei großen
//  Notizbüchern mit vielen Megabyte je Export.
//  - Schließt sich das Teilen-Blatt, wird der Ordner entfernt.
//  - Beim Start der App wird entfernt, was eine frühere Sitzung
//    zurückgelassen hat (etwa nach einem Absturz bei offenem Blatt).
//
//  Abgrenzung: Die Dateien schreiben `PDFExporter` und `BoardRenderer`.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Ordner der exportierten PDF-Dateien.
nonisolated enum ExportFiles {
    /// Beginn des Namens jedes Ordners; darauf folgt eine Kennung.
    static let prefix = "Export-"

    /// Legt einen Ordner für einen Export an.
    ///
    /// - Parameter base: Verzeichnis, in dem die Ordner liegen.
    /// - Returns: neuer, leerer Ordner.
    /// - Throws: Fehler des Dateisystems.
    static func makeFolder(in base: URL = FileManager.default.temporaryDirectory) throws -> URL {
        let folder = base.appendingPathComponent(prefix + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Entfernt eine exportierte Datei mit ihrem Ordner, sobald sie nicht mehr gebraucht wird.
    ///
    /// Entfernt wird nur ein Ordner, den `makeFolder` angelegt hat; jede andere Datei bleibt unberührt.
    ///
    /// - Parameter file: Datei aus einem Export.
    static func discard(_ file: URL) {
        let folder = file.deletingLastPathComponent()
        guard folder.lastPathComponent.hasPrefix(prefix) else {
            return
        }
        // Ist der Ordner schon fort, ist nichts zu tun.
        try? FileManager.default.removeItem(at: folder)
    }

    /// Entfernt alle Ordner früherer Exporte.
    ///
    /// - Parameter base: Verzeichnis, in dem die Ordner liegen.
    /// - Returns: Anzahl der entfernten Ordner.
    @discardableResult
    static func clearAll(in base: URL = FileManager.default.temporaryDirectory) -> Int {
        // Lässt sich das Verzeichnis nicht lesen, gibt es nichts aufzuräumen; der nächste Start versucht es wieder.
        let names = (try? FileManager.default.contentsOfDirectory(atPath: base.path)) ?? []
        var removed = 0
        for name in names where name.hasPrefix(prefix) {
            if (try? FileManager.default.removeItem(at: base.appendingPathComponent(name, isDirectory: true))) != nil {
                removed += 1
            }
        }
        return removed
    }
}
