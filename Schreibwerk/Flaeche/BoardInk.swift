//
//  BoardInk.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//
//  Zweck: Striche einer Fläche (Whiteboard) zwischen Ablage und
//  PencilKit-Fläche.
//  - `BoardInk`: Umrechnung der Koordinaten, Merkmale der Striche, Kachel
//    eines Strichs, Angaben zum Inhalt einer Kachel.
//  - `InkStep`: ein Schritt der Rückgängig-Folge – welche Striche
//    hinzukamen und welche wegfielen.
//
//  Koordinaten: Die Fläche hat ihre Mitte bei (0, 0) und reicht in alle
//  Richtungen. PencilKit zeigt nur, was rechts und unterhalb seines
//  Ursprungs liegt; deshalb liegt die Mitte der Fläche in der
//  PencilKit-Fläche bei (`shift`, `shift`). Verschoben wird über die
//  Transformation der Striche, ihre Punkte bleiben unberührt – so
//  erkennen sich Striche zwischen Ablage, Fläche und anderen Geräten
//  wieder (`DrawingMerger.key`), und die Umrechnung geht ohne Verlust hin
//  und zurück.
//
//  Abhängigkeiten: PencilKit, UIKit, SchreibwerkKern (BoardGrid,
//  TileSummary).
//

import PencilKit
import SchreibwerkKern
import UIKit

/// Umrechnung und Merkmale der Striche einer Fläche.
nonisolated enum BoardInk {
    /// Lage der Flächenmitte in der PencilKit-Fläche.
    static let shift = CGFloat(BoardGrid.halfExtent)
    /// Kantenlänge der PencilKit-Fläche in Punkt bei Zoomstufe 1.
    static let extent = CGFloat(2 * BoardGrid.halfExtent)

    /// Merkmal eines Strichs: woran er wiedererkannt wird und in welchem Zustand er ist.
    struct Mark: Hashable {
        /// Entstehungszeit in Millisekunden.
        let created: Double
        /// Anzahl der Stützpunkte.
        let count: Int
        /// Erster Stützpunkt, waagerecht, auf Zehntelpunkt.
        let startX: Double
        /// Erster Stützpunkt, senkrecht, auf Zehntelpunkt.
        let startY: Double
        /// Tintenart.
        let ink: String
        /// Transformation auf Hundertstel (Lage nach Verschieben, Drehen, Skalieren).
        let transform: [Double]
        /// Farbe als RGBA-Wert.
        let color: UInt32
        /// Rahmen der Maske eines teilweise radierten Strichs auf Zehntelpunkt; leer ohne Maske.
        let mask: [Double]
        /// Erster Punkt des Strichs, wie er auf der Fläche liegt (mit Transformation).
        let anchor: CGPoint

        /// Vergleicht ohne den Ankerpunkt – er folgt aus Stützpunkt und Transformation.
        static func == (first: Mark, second: Mark) -> Bool {
            first.created == second.created && first.count == second.count && first.startX == second.startX
                && first.startY == second.startY && first.ink == second.ink && first.transform == second.transform
                && first.color == second.color && first.mask == second.mask
        }

        /// Streuwert aus den Merkmalen, die den Strich wiedererkennen lassen.
        ///
        /// - Parameter hasher: Sammler des Streuwerts.
        func hash(into hasher: inout Hasher) {
            hasher.combine(created)
            hasher.combine(count)
            hasher.combine(startX)
            hasher.combine(startY)
        }

        /// `true`, wenn beide Merkmale denselben Strich meinen – auch wenn er inzwischen verschoben oder umgefärbt wurde.
        ///
        /// - Parameter other: anderes Merkmal.
        /// - Returns: `true` bei gleicher Entstehungszeit, Punktzahl, gleichem Anfang und gleicher Tintenart.
        func isSameStroke(as other: Mark) -> Bool {
            created == other.created && count == other.count && startX == other.startX && startY == other.startY && ink == other.ink
        }

        /// Schlüssel, an dem ein Strich innerhalb einer Kachel wiedererkannt wird – auch verschoben oder umgefärbt.
        struct Identity: Hashable {
            /// Entstehungszeit in Millisekunden.
            let created: Double
            /// Anzahl der Stützpunkte.
            let count: Int
            /// Erster Stützpunkt, waagerecht.
            let startX: Double
            /// Erster Stützpunkt, senkrecht.
            let startY: Double
            /// Tintenart.
            let ink: String
            /// Kachel des Strichs.
            let tile: TileID
        }

        /// Schlüssel des Strichs in einer Kachel.
        ///
        /// - Parameter tile: Kachel, zu der der Strich gehört.
        /// - Returns: Schlüssel aus den Merkmalen von `isSameStroke` und der Kachel.
        func identity(in tile: TileID) -> Identity {
            Identity(created: created, count: count, startX: startX, startY: startY, ink: ink, tile: tile)
        }

        /// Kachel, zu der der Strich gehört, wenn das Merkmal von der PencilKit-Fläche stammt.
        var tileOnCanvas: TileID {
            BoardGrid.tile(containing: CGPoint(x: anchor.x - BoardInk.shift, y: anchor.y - BoardInk.shift))
        }

        /// Kachel, zu der der Strich gehört, wenn das Merkmal aus der Ablage stammt (Flächenkoordinaten).
        var tileOnBoard: TileID {
            BoardGrid.tile(containing: anchor)
        }
    }

    /// Liest das Merkmal eines Strichs.
    ///
    /// - Parameter stroke: Strich.
    /// - Returns: Merkmal in dem Koordinatensystem, in dem der Strich liegt.
    static func mark(_ stroke: PKStroke) -> Mark {
        let path = stroke.path
        let start = path.first?.location ?? .zero
        let matrix = stroke.transform
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        stroke.ink.color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let part: (CGFloat) -> UInt32 = { UInt32((min(max($0, 0), 1) * 255).rounded()) }
        let maskBounds = stroke.mask.map(\.bounds)
        return Mark(
            created: (path.creationDate.timeIntervalSinceReferenceDate * 1000).rounded(),
            count: path.count,
            startX: Double((start.x * 10).rounded()),
            startY: Double((start.y * 10).rounded()),
            ink: stroke.ink.inkType.rawValue,
            transform: [matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty].map { Double(($0 * 100).rounded()) },
            color: part(red) << 24 | part(green) << 16 | part(blue) << 8 | part(alpha),
            mask: maskBounds.map { [$0.minX, $0.minY, $0.width, $0.height].map { Double(($0 * 10).rounded()) } } ?? [],
            anchor: start.applying(matrix)
        )
    }

    /// Verschiebt Striche, ohne ihre Punkte anzufassen.
    ///
    /// - Parameters:
    ///   - strokes: Striche.
    ///   - offset: Verschiebung in beiden Richtungen.
    /// - Returns: verschobene Striche.
    static func moved(_ strokes: [PKStroke], by offset: CGFloat) -> [PKStroke] {
        let move = CGAffineTransform(translationX: offset, y: offset)
        return strokes.map { stroke in
            var copy = stroke
            copy.transform = stroke.transform.concatenating(move)
            return copy
        }
    }

    /// Rechnet Striche aus der Ablage (Flächenkoordinaten) in die PencilKit-Fläche um.
    ///
    /// - Parameter strokes: Striche in Flächenkoordinaten.
    /// - Returns: Striche in den Koordinaten der PencilKit-Fläche.
    static func toCanvas(_ strokes: [PKStroke]) -> [PKStroke] {
        moved(strokes, by: shift)
    }

    /// Rechnet Striche der PencilKit-Fläche in Flächenkoordinaten um.
    ///
    /// - Parameter strokes: Striche der PencilKit-Fläche.
    /// - Returns: Striche in Flächenkoordinaten, wie sie abgelegt werden.
    static func toBoard(_ strokes: [PKStroke]) -> [PKStroke] {
        moved(strokes, by: -shift)
    }

    /// Angaben zum Inhalt einer Kachel.
    ///
    /// - Parameter strokes: Striche der Kachel in Flächenkoordinaten.
    /// - Returns: Rahmen aller Striche und ihre Anzahl; `nil` ohne Striche.
    static func summary(of strokes: [PKStroke]) -> TileSummary? {
        guard let first = strokes.first else {
            return nil
        }
        let bounds = strokes.dropFirst().reduce(first.renderBounds) { $0.union($1.renderBounds) }
        return TileSummary(bounds: PageFrame(bounds), strokeCount: strokes.count)
    }

    /// Teilt Striche in Flächenkoordinaten auf ihre Kacheln auf.
    ///
    /// - Parameter strokes: Striche in Flächenkoordinaten.
    /// - Returns: Striche je Kachel in der gegebenen Reihenfolge; jeder Strich gehört ungeteilt zu der Kachel seines ersten Punkts.
    static func byTile(_ strokes: [PKStroke]) -> [TileID: [PKStroke]] {
        var result: [TileID: [PKStroke]] = [:]
        for stroke in strokes {
            result[mark(stroke).tileOnBoard, default: []].append(stroke)
        }
        return result
    }
}

/// Ein Schritt der Rückgängig-Folge einer Fläche: Striche, die wegfielen, und Striche, die hinzukamen.
nonisolated struct InkStep {
    /// Strich mit seiner Stelle in der Reihenfolge der Fläche.
    struct Placed {
        /// Stelle in der Reihenfolge der Striche.
        let index: Int
        /// Strich in den Koordinaten der PencilKit-Fläche.
        let stroke: PKStroke
        /// Merkmal des Strichs.
        let mark: BoardInk.Mark
    }

    /// Striche, die es nach dem Schritt nicht mehr gab (radiert, oder im alten Zustand vor Verschieben und Umfärben).
    var removed: [Placed] = []
    /// Striche, die mit dem Schritt hinzukamen (geschrieben, oder im neuen Zustand nach Verschieben und Umfärben).
    var added: [Placed] = []

    /// `true`, wenn sich nichts geändert hat.
    var isEmpty: Bool {
        removed.isEmpty && added.isEmpty
    }

    /// `true`, wenn der Schritt genau einen neuen Strich brachte.
    var isSingleNewStroke: Bool {
        removed.isEmpty && added.count == 1
    }

    /// Kacheln, deren Inhalt der Schritt ändert – auch die, aus denen ein Strich herausgeschoben wurde.
    var tiles: Set<TileID> {
        Set((removed + added).map(\.mark.tileOnCanvas))
    }

    /// Ermittelt, was sich zwischen zwei Ständen der Fläche geändert hat.
    ///
    /// - Parameters:
    ///   - oldStrokes: Striche vorher.
    ///   - oldMarks: ihre Merkmale.
    ///   - newStrokes: Striche nachher.
    ///   - newMarks: ihre Merkmale.
    /// - Returns: Schritt mit den weggefallenen und den hinzugekommenen Strichen; leer, wenn beide Stände gleich sind.
    static func difference(
        from oldStrokes: [PKStroke], _ oldMarks: [BoardInk.Mark], to newStrokes: [PKStroke], _ newMarks: [BoardInk.Mark]
    ) -> InkStep {
        guard oldMarks != newMarks else {
            return InkStep()
        }
        var step = InkStep()
        var remaining: [BoardInk.Mark: Int] = [:]
        for mark in newMarks {
            remaining[mark, default: 0] += 1
        }
        for (index, mark) in oldMarks.enumerated() {
            if let count = remaining[mark], count > 0 {
                remaining[mark] = count - 1
            } else {
                step.removed.append(Placed(index: index, stroke: oldStrokes[index], mark: mark))
            }
        }
        remaining.removeAll(keepingCapacity: true)
        for mark in oldMarks {
            remaining[mark, default: 0] += 1
        }
        for (index, mark) in newMarks.enumerated() {
            if let count = remaining[mark], count > 0 {
                remaining[mark] = count - 1
            } else {
                step.added.append(Placed(index: index, stroke: newStrokes[index], mark: mark))
            }
        }
        return step
    }

    /// Wendet eine Änderung auf einen Stand der Fläche an.
    ///
    /// - Parameters:
    ///   - strokes: Striche der Fläche; werden geändert.
    ///   - marks: ihre Merkmale; werden mitgeführt.
    ///   - taking: Striche, die verschwinden.
    ///   - placing: Striche, die an ihre Stelle zurückkommen (oder ans Ende, wenn die Stelle nicht mehr besteht).
    static func apply(_ strokes: inout [PKStroke], _ marks: inout [BoardInk.Mark], taking: [Placed], placing: [Placed]) {
        var doomed: [BoardInk.Mark: Int] = [:]
        for item in taking {
            doomed[item.mark, default: 0] += 1
        }
        if !doomed.isEmpty {
            var keptStrokes: [PKStroke] = []
            var keptMarks: [BoardInk.Mark] = []
            keptStrokes.reserveCapacity(strokes.count)
            keptMarks.reserveCapacity(marks.count)
            for (index, mark) in marks.enumerated() {
                if let count = doomed[mark], count > 0 {
                    doomed[mark] = count - 1
                } else {
                    keptStrokes.append(strokes[index])
                    keptMarks.append(mark)
                }
            }
            strokes = keptStrokes
            marks = keptMarks
        }
        for item in placing.sorted(by: { $0.index < $1.index }) {
            let index = min(max(item.index, 0), strokes.count)
            strokes.insert(item.stroke, at: index)
            marks.insert(item.mark, at: index)
        }
    }
}
