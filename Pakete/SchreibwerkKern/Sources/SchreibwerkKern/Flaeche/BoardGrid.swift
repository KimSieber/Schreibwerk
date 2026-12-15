//
//  BoardGrid.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//
//  Zweck: Kachelrechnung der Fläche eines Whiteboards. Die Fläche ist in
//  Kacheln fester Größe geteilt; je Kachel liegt eine Zeichnungsdatei in
//  der Ablage.
//  - `TileID`: Spalte und Zeile einer Kachel, Schreibweise als Ordnername.
//  - `BoardGrid`: Größe der Kacheln, Grenzen der Fläche, Kachel zu einem
//    Ort, Rahmen einer Kachel, Kacheln unter einem Rechteck.
//  - `BoardStroke`, `BoardTiling`: Regel, zu welcher Kachel ein Strich
//    gehört, Aufteilung einer Zeichnung auf Kacheln und Vergleich zweier
//    Aufteilungen (welche Kacheln neu zu schreiben sind).
//
//  Koordinaten: Punkt, Ursprung in der Mitte der Fläche („Anfang“), x nach
//  rechts, y nach unten; negative Werte liegen links und oberhalb.
//
//  Abgrenzung: Striche sind für den Kern undurchsichtig. Die App nennt je
//  Strich nur Kennung, Ankerpunkt und Rahmen.
//
//  Abhängigkeiten: Foundation, CoreGraphics.
//

import CoreGraphics
import Foundation

/// Kachel der Fläche: Spalte und Zeile, gezählt vom Anfang der Fläche. Die Kachel (0, 0) liegt rechts unterhalb des Anfangs.
public struct TileID: Hashable, Comparable, Codable, Sendable {
    /// Spalte; negative Spalten liegen links vom Anfang.
    public let x: Int
    /// Zeile; negative Zeilen liegen oberhalb des Anfangs.
    public let y: Int

    /// Legt die Kennung einer Kachel an.
    ///
    /// - Parameters:
    ///   - x: Spalte.
    ///   - y: Zeile.
    public init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }

    /// Liest die Kennung aus dem Namen des Kachelordners.
    ///
    /// - Parameter name: Ordnername, z. B. „-3_12“.
    /// - Returns: Kennung oder `nil`, wenn der Name keine Kachel innerhalb der Fläche bezeichnet.
    public init?(name: String) {
        let parts = name.split(separator: "_", omittingEmptySubsequences: false)
        guard parts.count == 2, let x = Int(parts[0]), let y = Int(parts[1]),
              String(x) == parts[0], String(y) == parts[1],
              BoardGrid.tileRange.contains(x), BoardGrid.tileRange.contains(y) else {
            return nil
        }
        self.init(x: x, y: y)
    }

    /// Name des Kachelordners in der Ablage: Spalte und Zeile, mit Unterstrich getrennt.
    public var name: String {
        "\(x)_\(y)"
    }

    /// Ordnet Kacheln zeilenweise von oben nach unten, in der Zeile von links nach rechts.
    ///
    /// - Parameters:
    ///   - first: erste Kachel.
    ///   - second: zweite Kachel.
    /// - Returns: `true`, wenn `first` vor `second` steht.
    public static func < (first: TileID, second: TileID) -> Bool {
        first.y != second.y ? first.y < second.y : first.x < second.x
    }
}

/// Kachelrechnung der Fläche.
public enum BoardGrid {
    /// Kantenlänge einer Kachel in Punkt.
    public static let tileSize: Double = 1024
    /// Abstand der Flächengrenze vom Anfang in Punkt, in jede Richtung (64 Kacheln, rund 23 m).
    public static let halfExtent: Double = 65_536
    /// Zulässige Spalten und Zeilen.
    public static let tileRange: ClosedRange<Int> = -64...63

    /// Ganze Fläche in Flächenkoordinaten.
    public static var bounds: CGRect {
        CGRect(x: -halfExtent, y: -halfExtent, width: 2 * halfExtent, height: 2 * halfExtent)
    }

    /// Zieht einen Ort auf die Fläche: Orte außerhalb landen am nächsten Rand.
    ///
    /// - Parameter point: Ort in Flächenkoordinaten.
    /// - Returns: Ort innerhalb der Fläche; nicht darstellbare Werte werden zum Anfang.
    public static func clamped(_ point: CGPoint) -> CGPoint {
        let limit = halfExtent - 1
        let x = point.x.isFinite ? Double(point.x) : 0
        let y = point.y.isFinite ? Double(point.y) : 0
        return CGPoint(x: min(max(x, -halfExtent), limit), y: min(max(y, -halfExtent), limit))
    }

    /// Kachel, in der ein Ort liegt.
    ///
    /// Die linke und die obere Kante gehören zur Kachel, die rechte und die untere zur nächsten.
    ///
    /// - Parameter point: Ort in Flächenkoordinaten.
    /// - Returns: Kachel; für Orte außerhalb der Fläche die Kachel am nächsten Rand.
    public static func tile(containing point: CGPoint) -> TileID {
        let inside = clamped(point)
        return TileID(x: Int((Double(inside.x) / tileSize).rounded(.down)), y: Int((Double(inside.y) / tileSize).rounded(.down)))
    }

    /// Rahmen einer Kachel.
    ///
    /// - Parameter tile: Kachel.
    /// - Returns: Rahmen in Flächenkoordinaten.
    public static func frame(of tile: TileID) -> CGRect {
        CGRect(x: Double(tile.x) * tileSize, y: Double(tile.y) * tileSize, width: tileSize, height: tileSize)
    }

    /// Kacheln, die ein Rechteck berührt.
    ///
    /// - Parameter rect: Rechteck in Flächenkoordinaten.
    /// - Returns: Kacheln zeilenweise; leer für ein leeres oder nicht darstellbares Rechteck.
    public static func tiles(intersecting rect: CGRect) -> [TileID] {
        let area = rect.standardized.intersection(bounds)
        guard !area.isNull, !area.isInfinite, area.width > 0, area.height > 0 else {
            return []
        }
        let first = tile(containing: area.origin)
        // Die rechte und die untere Kante gehören nicht mehr zum Rechteck.
        let last = tile(containing: CGPoint(x: area.maxX.nextDown, y: area.maxY.nextDown))
        var result: [TileID] = []
        for y in first.y...last.y {
            for x in first.x...last.x {
                result.append(TileID(x: x, y: y))
            }
        }
        return result
    }
}

/// Was der Kern von einem Strich weiß.
public struct BoardStroke: Equatable, Sendable {
    /// Kennung des Strichs samt seiner Gestalt: Sie ändert sich, wenn der Strich verschoben, gefärbt oder gekürzt wird.
    public let key: String
    /// Ankerpunkt: der erste Punkt des Strichs in Flächenkoordinaten.
    public let anchor: CGPoint
    /// Rahmen des gezeichneten Strichs in Flächenkoordinaten.
    public let bounds: CGRect

    /// Legt die Angaben zu einem Strich an.
    ///
    /// - Parameters:
    ///   - key: Kennung samt Gestalt.
    ///   - anchor: erster Punkt des Strichs.
    ///   - bounds: Rahmen des gezeichneten Strichs.
    public init(key: String, anchor: CGPoint, bounds: CGRect) {
        self.key = key
        self.anchor = anchor
        self.bounds = bounds
    }
}

/// Zuordnung der Striche zu Kacheln.
///
/// Regel: Ein Strich gehört zu der Kachel, in der sein erster Punkt liegt –
/// ganz, auch wenn er über Kachelgrenzen läuft. Er wird nie zerschnitten.
/// Wird er verschoben, wandert er mit seinem ersten Punkt in die Kachel des
/// neuen Orts; teilt der Radierer ihn, gehört jedes Stück zur Kachel seines
/// eigenen ersten Punkts.
public enum BoardTiling {
    /// Aufteilung einer Zeichnung: je Kachel die Kennungen ihrer Striche in Zeichenreihenfolge.
    public typealias Layout = [TileID: [String]]

    /// Kachel, zu der ein Strich gehört.
    ///
    /// - Parameter stroke: Strich.
    /// - Returns: Kachel seines ersten Punkts.
    public static func tile(for stroke: BoardStroke) -> TileID {
        BoardGrid.tile(containing: stroke.anchor)
    }

    /// Teilt die Striche einer Zeichnung auf Kacheln auf.
    ///
    /// - Parameter strokes: Striche in Zeichenreihenfolge.
    /// - Returns: je Kachel die Positionen ihrer Striche, in Zeichenreihenfolge; jeder Strich steht in genau einer Kachel.
    public static func assign(_ strokes: [BoardStroke]) -> [TileID: [Int]] {
        var result: [TileID: [Int]] = [:]
        for (index, stroke) in strokes.enumerated() {
            result[tile(for: stroke), default: []].append(index)
        }
        return result
    }

    /// Aufteilung einer Zeichnung als Kennungen je Kachel.
    ///
    /// - Parameter strokes: Striche in Zeichenreihenfolge.
    /// - Returns: je Kachel die Kennungen ihrer Striche.
    public static func layout(of strokes: [BoardStroke]) -> Layout {
        assign(strokes).mapValues { indices in indices.map { strokes[$0].key } }
    }

    /// Rahmen, den die Striche einer Kachel bedecken – auch über die Kachel hinaus.
    ///
    /// - Parameters:
    ///   - strokes: Striche der Zeichnung.
    ///   - indices: Positionen der Striche der Kachel.
    /// - Returns: gemeinsamer Rahmen oder `nil` ohne Striche.
    public static func contentBounds(of strokes: [BoardStroke], at indices: [Int]) -> CGRect? {
        var result: CGRect?
        for index in indices where strokes.indices.contains(index) {
            let bounds = strokes[index].bounds.standardized
            guard !bounds.isNull, !bounds.isInfinite else {
                continue
            }
            result = result.map { $0.union(bounds) } ?? bounds
        }
        return result
    }

    /// Vergleicht zwei Aufteilungen.
    ///
    /// - Parameters:
    ///   - old: Aufteilung, wie sie in der Ablage liegt.
    ///   - new: Aufteilung nach der Änderung.
    /// - Returns: Kacheln, die neu zu schreiben sind (geänderter Inhalt), und Kacheln, die leer geworden sind und entfallen.
    public static func changes(from old: Layout, to new: Layout) -> (written: Set<TileID>, removed: Set<TileID>) {
        var written: Set<TileID> = []
        var removed: Set<TileID> = []
        for (tile, keys) in new where !keys.isEmpty && old[tile] != keys {
            written.insert(tile)
        }
        for (tile, keys) in old where !keys.isEmpty && (new[tile] ?? []).isEmpty {
            removed.insert(tile)
        }
        return (written, removed)
    }
}
