//
//  PreviewLedger.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.3)
//
//  Zweck: Merkt je Gerät, aus welchem Stand der Seite ein Vorschaubild
//  zuletzt gezeichnet wurde – Änderungszeit und Größe der Dateien, die es
//  zeigt. Damit erkennt das Gerät ein Vorschaubild als veraltet, auch wenn
//  eine Datei mit einer älteren Änderungszeit nachkommt (Handschrift eines
//  anderen Geräts, die der Anbieter erst nach der Beschreibung liefert).
//
//  Ablage: je Notiz eine kleine JSON-Datei in einem Ordner des Geräts,
//  nicht in der Ablage des Nutzers – der Vermerk beschreibt, was dieses
//  Gerät gesehen hat, und gilt für kein anderes.
//
//  Abgrenzung: Die Regel, wann neu gezeichnet wird → PreviewState.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Vermerk je Gerät: aus welchem Stand jedes Vorschaubild gezeichnet wurde.
public final class PreviewLedger: @unchecked Sendable {
    /// Stand einer Datei in der Schreibweise des Vermerks.
    struct Mark: Codable, Equatable {
        /// Änderungszeit in Sekunden seit dem Bezugsdatum.
        let time: Double
        /// Größe in Byte.
        let size: Int
    }

    /// Ordner der Vermerke auf diesem Gerät.
    private let directory: URL
    /// Schützt den Zwischenspeicher.
    private let lock = NSLock()
    /// Gelesene Vermerke je Notiz: Seite → Datei → Stand.
    private var cache: [UUID: [String: [String: Mark]]] = [:]

    /// Legt den Vermerk an.
    ///
    /// - Parameter directory: Ordner des Geräts, in dem die Vermerke liegen; er wird bei Bedarf angelegt.
    public init(directory: URL) {
        self.directory = directory
    }

    /// Datei mit den Vermerken einer Notiz.
    ///
    /// - Parameter noteID: Kennung der Notiz.
    /// - Returns: Adresse der Datei.
    private func file(_ noteID: UUID) -> URL {
        directory.appendingPathComponent(noteID.uuidString + ".json")
    }

    /// Vermerke einer Notiz, aus dem Zwischenspeicher oder von der Platte. Nur unter `lock` aufrufen.
    ///
    /// - Parameter noteID: Kennung der Notiz.
    /// - Returns: Seite → Datei → Stand; leer, wenn es keine lesbare Datei gibt.
    private func records(_ noteID: UUID) -> [String: [String: Mark]] {
        if let known = cache[noteID] {
            return known
        }
        let data = try? Data(contentsOf: file(noteID))
        let read = data.flatMap { try? JSONDecoder().decode([String: [String: Mark]].self, from: $0) } ?? [:]
        cache[noteID] = read
        return read
    }

    /// Stand, aus dem das Vorschaubild einer Seite auf diesem Gerät zuletzt gezeichnet wurde.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Stände der gezeigten Dateien oder `nil`, wenn dieses Gerät die Seite noch nie gezeichnet hat.
    public func sources(noteID: UUID, pageID: UUID) -> [String: FileStamp]? {
        lock.lock()
        defer { lock.unlock() }
        return records(noteID)[pageID.uuidString]?.mapValues {
            FileStamp(modified: Date(timeIntervalSinceReferenceDate: $0.time), size: $0.size)
        }
    }

    /// Vermerkt, aus welchem Stand das Vorschaubild einer Seite gezeichnet wurde.
    ///
    /// Lässt sich der Vermerk nicht schreiben, gilt er nur bis zum Ende der
    /// App; danach wird die Seite einmal neu gezeichnet. Das ist kein Fehler
    /// für den Nutzer.
    ///
    /// - Parameters:
    ///   - sources: Stände der gezeigten Dateien.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    public func record(_ sources: [String: FileStamp], noteID: UUID, pageID: UUID) {
        lock.lock()
        defer { lock.unlock() }
        var all = records(noteID)
        all[pageID.uuidString] = sources.mapValues { Mark(time: $0.modified.timeIntervalSinceReferenceDate, size: $0.size) }
        cache[noteID] = all
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try? encoder.encode(all).write(to: file(noteID), options: .atomic)
    }
}
