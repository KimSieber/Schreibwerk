//
//  RemovalLedger.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 19.12.2026 (v0.4.1)
//
//  Geändert: 25.12.2026 (v0.6.1: Kachel und Knoten aus dem Namen der Einheit, SW-74)
//
//  Zweck: Merkt je Gerät, welche Striche der Nutzer auf diesem Gerät
//  entfernt hat – zurückgenommen, radiert oder über die Auswahl gelöscht
//  (SW-47). Taucht ein solcher Strich beim Zusammenführen wieder auf, weil
//  ein anderes Gerät oder ein veralteter Stand der Ablage ihn noch führt,
//  ist er damit von einem Strich zu unterscheiden, der dort neu
//  geschrieben wurde: „hier entfernt“ bleibt entfernt, „dort neu“ kommt
//  hinzu.
//
//  Der Kern wertet Zeichnungen nicht aus. Er führt nur die Merkmale der
//  Striche als Text, so wie die App sie bildet (`DrawingMerger.key`), je
//  Dokument (Notiz oder Fläche) und Einheit (Seite, Kachel, Knoten).
//
//  Regeln:
//  - Ein Merkmal wird vermerkt, wenn es vor einer Änderung des Nutzers in
//    der Einheit vorkam und danach nicht mehr – solange noch ein Strich
//    mit demselben Merkmal dasteht (ein Duplikat), wird nichts vermerkt.
//  - Kommt das Merkmal durch den Nutzer zurück („Wiederholen“, „Rückgängig“
//    nach dem Radieren, Einfügen nach dem Ausschneiden), wird der Vermerk
//    sofort gelöscht.
//  - Ein Vermerk gilt `keepTime`; danach verfällt er.
//
//  Ablage: je Dokument eine kleine JSON-Datei in einem Ordner des Geräts,
//  nicht in der Ablage des Nutzers. Der Vermerk beschreibt, was auf diesem
//  Gerät getan wurde. Er wird bei jeder Änderung sofort geschrieben, damit
//  ein gelöschter Vermerk nicht nach einem Absturz wieder gilt.
//
//  Abgrenzung: Das Zusammenführen selbst → App (`DrawingMerger`); wann es
//  geschieht → ConflictResolver, NoteEditorModel, BoardModel.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Vermerk je Gerät: welche Striche der Nutzer hier entfernt hat.
public final class RemovalLedger: @unchecked Sendable {
    /// Dauer, für die ein Vermerk gilt, in Sekunden (90 Tage).
    public static let keepTime: TimeInterval = 90 * 24 * 3600

    /// Ordner der Vermerke auf diesem Gerät.
    private let directory: URL
    /// Liefert den aktuellen Zeitpunkt.
    private let now: @Sendable () -> Date
    /// Schützt den Zwischenspeicher.
    private let lock = NSLock()
    /// Gelesene Vermerke je Dokument: Einheit → Merkmal → Zeitpunkt des Entfernens (Sekunden seit dem Bezugsdatum).
    private var cache: [UUID: [String: [String: Double]]] = [:]

    /// Legt den Vermerk an.
    ///
    /// - Parameters:
    ///   - directory: Ordner des Geräts, in dem die Vermerke liegen; er wird bei Bedarf angelegt.
    ///   - now: liefert den aktuellen Zeitpunkt.
    public init(directory: URL, now: @escaping @Sendable () -> Date = { Date() }) {
        self.directory = directory
        self.now = now
    }

    /// Einheit einer Seite.
    ///
    /// - Parameter pageID: Kennung der Seite.
    /// - Returns: Name der Einheit.
    public static func unit(page pageID: UUID) -> String {
        pageID.uuidString
    }

    /// Einheit einer Kachel.
    ///
    /// - Parameter tile: Kachel.
    /// - Returns: Name der Einheit.
    public static func unit(tile: TileID) -> String {
        "Kachel \(tile.x)_\(tile.y)"
    }

    /// Kachel zu einer Einheit.
    ///
    /// - Parameter unit: Name der Einheit.
    /// - Returns: Kachel oder `nil`, wenn die Einheit keine Kachel bezeichnet.
    public static func tile(ofUnit unit: String) -> TileID? {
        unit.hasPrefix("Kachel ") ? TileID(name: String(unit.dropFirst(7))) : nil
    }

    /// Einheit der Handschrift eines Knotens.
    ///
    /// - Parameter nodeID: Kennung des Knotens.
    /// - Returns: Name der Einheit.
    public static func unit(node nodeID: UUID) -> String {
        "Knoten " + nodeID.uuidString
    }

    /// Knoten zu einer Einheit.
    ///
    /// - Parameter unit: Name der Einheit.
    /// - Returns: Kennung des Knotens oder `nil`, wenn die Einheit keinen Knoten bezeichnet.
    public static func node(ofUnit unit: String) -> UUID? {
        unit.hasPrefix("Knoten ") ? UUID(uuidString: String(unit.dropFirst(7))) : nil
    }

    /// Wendet eine Änderung des Nutzers auf die Vermerke einer Einheit an.
    ///
    /// - Parameters:
    ///   - entries: bisherige Vermerke, Merkmal → Zeitpunkt.
    ///   - before: Merkmale der Striche vor der Änderung.
    ///   - after: Merkmale der Striche nach der Änderung.
    ///   - time: Zeitpunkt der Änderung in Sekunden seit dem Bezugsdatum.
    /// - Returns: neue Vermerke: Entferntes kommt hinzu, Zurückgekehrtes fällt weg.
    public static func applying(_ entries: [String: Double], before: Set<String>, after: Set<String>, time: Double) -> [String: Double] {
        var result = entries
        for key in before.subtracting(after) {
            result[key] = time
        }
        for key in after where result[key] != nil {
            result[key] = nil
        }
        return result
    }

    /// Entfernt verfallene Vermerke und leere Einheiten.
    ///
    /// - Parameters:
    ///   - records: Vermerke eines Dokuments.
    ///   - time: aktueller Zeitpunkt in Sekunden seit dem Bezugsdatum.
    /// - Returns: Vermerke, die noch gelten.
    public static func pruned(_ records: [String: [String: Double]], time: Double) -> [String: [String: Double]] {
        records.compactMapValues { entries in
            let kept = entries.filter { time - $0.value < keepTime }
            return kept.isEmpty ? nil : kept
        }
    }

    /// Datei mit den Vermerken eines Dokuments.
    ///
    /// - Parameter document: Kennung der Notiz oder Fläche.
    /// - Returns: Adresse der Datei.
    private func file(_ document: UUID) -> URL {
        directory.appendingPathComponent(document.uuidString + ".json")
    }

    /// Vermerke eines Dokuments, aus dem Zwischenspeicher oder von der Platte; Verfallenes ist entfernt. Nur unter `lock` aufrufen.
    ///
    /// - Parameter document: Kennung der Notiz oder Fläche.
    /// - Returns: Einheit → Merkmal → Zeitpunkt; leer, wenn es keine lesbare Datei gibt.
    private func records(_ document: UUID) -> [String: [String: Double]] {
        if let known = cache[document] {
            return known
        }
        let data = try? Data(contentsOf: file(document))
        let read = data.flatMap { try? JSONDecoder().decode([String: [String: Double]].self, from: $0) } ?? [:]
        let valid = Self.pruned(read, time: now().timeIntervalSinceReferenceDate)
        cache[document] = valid
        return valid
    }

    /// Merkmale der Striche, die der Nutzer in einer Einheit auf diesem Gerät entfernt hat.
    ///
    /// - Parameters:
    ///   - document: Kennung der Notiz oder Fläche.
    ///   - unit: Einheit (Seite, Kachel, Knoten).
    /// - Returns: Merkmale; leer, wenn nichts vermerkt ist.
    public func removed(document: UUID, unit: String) -> Set<String> {
        lock.lock()
        defer { lock.unlock() }
        return Set((records(document)[unit] ?? [:]).keys)
    }

    /// Vermerkt eine Änderung des Nutzers an den Strichen einer Einheit.
    ///
    /// Geschrieben wird nur, wenn sich die Vermerke dadurch ändern. Lässt
    /// sich die Datei nicht schreiben, gelten die Vermerke bis zum Ende der
    /// App.
    ///
    /// - Parameters:
    ///   - before: Merkmale der Striche vor der Änderung.
    ///   - after: Merkmale der Striche nach der Änderung.
    ///   - document: Kennung der Notiz oder Fläche.
    ///   - unit: Einheit (Seite, Kachel, Knoten).
    public func note(before: Set<String>, after: Set<String>, document: UUID, unit: String) {
        lock.lock()
        defer { lock.unlock() }
        var all = records(document)
        let known = all[unit] ?? [:]
        let changed = Self.applying(known, before: before, after: after, time: now().timeIntervalSinceReferenceDate)
        guard changed != known else {
            return
        }
        all[unit] = changed.isEmpty ? nil : changed
        cache[document] = all
        write(all, document)
    }

    /// Verwirft alle Vermerke eines Dokuments – wenn es endgültig gelöscht wurde.
    ///
    /// - Parameter document: Kennung der Notiz oder Fläche.
    public func forget(document: UUID) {
        lock.lock()
        defer { lock.unlock() }
        cache[document] = [:]
        try? FileManager.default.removeItem(at: file(document))
    }

    /// Schreibt die Vermerke eines Dokuments; ohne Vermerke wird die Datei entfernt. Nur unter `lock` aufrufen.
    ///
    /// - Parameters:
    ///   - records: Vermerke des Dokuments.
    ///   - document: Kennung der Notiz oder Fläche.
    private func write(_ records: [String: [String: Double]], _ document: UUID) {
        guard !records.isEmpty else {
            try? FileManager.default.removeItem(at: file(document))
            return
        }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try? encoder.encode(records).write(to: file(document), options: .atomic)
    }
}
