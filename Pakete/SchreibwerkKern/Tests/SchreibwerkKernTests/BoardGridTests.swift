//
//  BoardGridTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//
//  Zweck: Prüft die Kachelrechnung der Fläche und die Regel, zu welcher
//  Kachel ein Strich gehört – auch beim Verschieben und Radieren über
//  Kachelgrenzen hinweg.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Fläche: Kacheln und Striche")
struct BoardGridTests {
    /// Strich mit Kennung, erstem Punkt und einem Rahmen, der vom ersten Punkt aus nach rechts unten reicht.
    private func stroke(_ key: String, _ x: Double, _ y: Double, width: Double = 40, height: Double = 20) -> BoardStroke {
        BoardStroke(key: key, anchor: CGPoint(x: x, y: y), bounds: CGRect(x: x, y: y, width: width, height: height))
    }

    @Test("Kennung der Kachel: Ordnername hin und zurück, Reihenfolge, ungültige Namen")
    func tileNames() {
        #expect(TileID(x: -3, y: 12).name == "-3_12")
        #expect(TileID(name: "-3_12") == TileID(x: -3, y: 12))
        #expect(TileID(name: "0_0") == TileID(x: 0, y: 0))
        #expect(TileID(name: "-64_63") == TileID(x: -64, y: 63))
        for name in ["", "3", "3_", "_3", "a_b", "1_2_3", "64_0", "0_-65", "03_1", "+3_1", "1.5_2", "3_1 2", "3_1 (Konflikt)"] {
            #expect(TileID(name: name) == nil, "\(name)")
        }
        let sorted = [TileID(x: 1, y: 0), TileID(x: -1, y: 1), TileID(x: 0, y: -1), TileID(x: -2, y: 0)].sorted()
        #expect(sorted == [TileID(x: 0, y: -1), TileID(x: -2, y: 0), TileID(x: 1, y: 0), TileID(x: -1, y: 1)])
    }

    @Test("Kachel zu einem Ort: Kanten, negative Seite, Orte außerhalb der Fläche")
    func tileForPoint() {
        let size = BoardGrid.tileSize
        #expect(BoardGrid.tile(containing: .zero) == TileID(x: 0, y: 0))
        #expect(BoardGrid.tile(containing: CGPoint(x: size - 0.001, y: size - 0.001)) == TileID(x: 0, y: 0))
        #expect(BoardGrid.tile(containing: CGPoint(x: size, y: 0)) == TileID(x: 1, y: 0), "die rechte Kante gehört zur nächsten Kachel")
        #expect(BoardGrid.tile(containing: CGPoint(x: -0.001, y: -0.001)) == TileID(x: -1, y: -1))
        #expect(BoardGrid.tile(containing: CGPoint(x: -size, y: -size)) == TileID(x: -1, y: -1))
        #expect(BoardGrid.tile(containing: CGPoint(x: -size - 1, y: 2.5 * size)) == TileID(x: -2, y: 2))
        #expect(BoardGrid.tile(containing: CGPoint(x: 1e9, y: -1e9)) == TileID(x: 63, y: -64), "außerhalb: Kachel am Rand")
        #expect(BoardGrid.tile(containing: CGPoint(x: Double.nan, y: Double.infinity)) == TileID(x: 0, y: 0))
        #expect(BoardGrid.clamped(CGPoint(x: 70_000, y: -70_000)) == CGPoint(x: 65_535, y: -65_536))
        #expect(BoardGrid.bounds == CGRect(x: -65_536, y: -65_536, width: 131_072, height: 131_072))
        let columns = BoardGrid.tileRange.count
        #expect(columns == 128)
        #expect(Double(columns) * size == Double(BoardGrid.bounds.width), "die Kacheln füllen die Fläche genau")
    }

    @Test("Rahmen einer Kachel und Kacheln unter einem Rechteck")
    func framesAndCover() {
        let size = BoardGrid.tileSize
        #expect(BoardGrid.frame(of: TileID(x: 0, y: 0)) == CGRect(x: 0, y: 0, width: size, height: size))
        #expect(BoardGrid.frame(of: TileID(x: -2, y: 3)) == CGRect(x: -2 * size, y: 3 * size, width: size, height: size))
        for tile in [TileID(x: -64, y: -64), TileID(x: 63, y: 63), TileID(x: -1, y: 5)] {
            let frame = BoardGrid.frame(of: tile)
            #expect(BoardGrid.tile(containing: frame.origin) == tile)
            #expect(BoardGrid.tile(containing: CGPoint(x: frame.midX, y: frame.midY)) == tile)
            #expect(BoardGrid.bounds.contains(frame))
        }
        #expect(BoardGrid.tiles(intersecting: CGRect(x: 10, y: 10, width: 100, height: 100)) == [TileID(x: 0, y: 0)])
        #expect(BoardGrid.tiles(intersecting: CGRect(x: 0, y: 0, width: size, height: size)) == [TileID(x: 0, y: 0)], "die rechte Kante zählt nicht mit")
        #expect(BoardGrid.tiles(intersecting: CGRect(x: -10, y: -10, width: 20, height: 20)) == [
            TileID(x: -1, y: -1), TileID(x: 0, y: -1), TileID(x: -1, y: 0), TileID(x: 0, y: 0),
        ])
        #expect(BoardGrid.tiles(intersecting: CGRect(x: size - 1, y: 5, width: size + 2, height: 10)).map(\.x) == [0, 1, 2])
        #expect(BoardGrid.tiles(intersecting: CGRect(x: 30, y: 30, width: -20, height: -20)) == [TileID(x: 0, y: 0)], "negative Größe wird gerichtet")
        #expect(BoardGrid.tiles(intersecting: .zero).isEmpty)
        #expect(BoardGrid.tiles(intersecting: .null).isEmpty)
        #expect(BoardGrid.tiles(intersecting: .infinite).count == 128 * 128, "mehr als die Fläche gibt es nicht")
        #expect(BoardGrid.tiles(intersecting: CGRect(x: 1e7, y: 0, width: 10, height: 10)).isEmpty, "außerhalb der Fläche")
        #expect(BoardGrid.tiles(intersecting: CGRect(x: 65_000, y: 65_000, width: 5_000, height: 5_000)) == [TileID(x: 63, y: 63)])
    }

    @Test("Ein Strich gehört zu genau einer Kachel: der seines ersten Punkts, auch wenn er über die Grenze läuft")
    func strokeBelongsToOneTile() {
        let size = BoardGrid.tileSize
        let crossing = stroke("a", size - 10, 100, width: 400)
        #expect(BoardTiling.tile(for: crossing) == TileID(x: 0, y: 0), "nicht zerschnitten: ganz in der Kachel des ersten Punkts")
        let strokes = [crossing, stroke("b", size + 5, 100), stroke("c", 20, 20), stroke("d", -5, -5), stroke("e", size + 6, 200)]
        let assigned = BoardTiling.assign(strokes)
        #expect(assigned == [TileID(x: 0, y: 0): [0, 2], TileID(x: 1, y: 0): [1, 4], TileID(x: -1, y: -1): [3]])
        #expect(assigned.values.flatMap { $0 }.sorted() == Array(strokes.indices), "jeder Strich genau einmal")
        #expect(BoardTiling.layout(of: strokes) == [TileID(x: 0, y: 0): ["a", "c"], TileID(x: 1, y: 0): ["b", "e"], TileID(x: -1, y: -1): ["d"]])
        #expect(BoardTiling.assign([]).isEmpty)

        // Der Rahmen des Inhalts reicht über die Kachel hinaus.
        let content = BoardTiling.contentBounds(of: strokes, at: [0, 2])
        #expect(content == CGRect(x: 20, y: 20, width: size - 10 + 400 - 20, height: 100))
        #expect((content?.maxX ?? 0) > BoardGrid.frame(of: TileID(x: 0, y: 0)).maxX)
        #expect(BoardTiling.contentBounds(of: strokes, at: []) == nil)
        #expect(BoardTiling.contentBounds(of: strokes, at: [99]) == nil)
        let broken = BoardStroke(key: "x", anchor: .zero, bounds: .null)
        #expect(BoardTiling.contentBounds(of: [broken, strokes[2]], at: [0, 1]) == strokes[2].bounds)
    }

    @Test("Verschieben über die Grenze: Der Strich wechselt die Kachel, beide Kacheln werden neu geschrieben")
    func movingAcrossBorder() {
        let size = BoardGrid.tileSize
        let before = [stroke("a", size - 30, 50), stroke("b", 100, 100), stroke("c", size + 300, 50)]
        // „a“ wird um 60 Punkt nach rechts geschoben; seine Kennung ändert sich mit der Gestalt.
        let after = [stroke("a'", size + 30, 50), before[1], before[2]]
        let old = BoardTiling.layout(of: before), new = BoardTiling.layout(of: after)
        #expect(new == [TileID(x: 0, y: 0): ["b"], TileID(x: 1, y: 0): ["a'", "c"]])
        let changes = BoardTiling.changes(from: old, to: new)
        #expect(changes.written == [TileID(x: 0, y: 0), TileID(x: 1, y: 0)])
        #expect(changes.removed.isEmpty)

        // Verschieben innerhalb der Kachel schreibt nur diese Kachel.
        let within = [before[0], stroke("b'", 140, 100), before[2]]
        #expect(BoardTiling.changes(from: old, to: BoardTiling.layout(of: within)).written == [TileID(x: 0, y: 0)])

        // Der einzige Strich einer Kachel wandert aus: Die Kachel entfällt.
        let lonely = [before[0], before[1], stroke("c'", size - 5, 50)]
        let moved = BoardTiling.changes(from: old, to: BoardTiling.layout(of: lonely))
        #expect(moved.written == [TileID(x: 0, y: 0)])
        #expect(moved.removed == [TileID(x: 1, y: 0)])
        #expect(BoardTiling.changes(from: old, to: old).written.isEmpty)
        #expect(BoardTiling.changes(from: old, to: old).removed.isEmpty)
    }

    @Test("Radieren über die Grenze: Jedes Stück gehört zur Kachel seines eigenen ersten Punkts")
    func erasingAcrossBorder() {
        let size = BoardGrid.tileSize
        // Ein langer Strich von Kachel (0,0) über (1,0) bis (2,0); daneben ein Strich in (1,0).
        let long = stroke("lang", size - 200, 300, width: size + 400)
        let other = stroke("rest", size + 500, 600)
        let old = BoardTiling.layout(of: [long, other])
        #expect(old == [TileID(x: 0, y: 0): ["lang"], TileID(x: 1, y: 0): ["rest"]])

        // Der Radierer nimmt ein Stück in der mittleren Kachel heraus: zwei Stücke.
        let left = stroke("lang-1", size - 200, 300, width: 500)
        let right = stroke("lang-2", size + 700, 300, width: 500)
        let pieces = BoardTiling.layout(of: [left, right, other])
        #expect(pieces == [TileID(x: 0, y: 0): ["lang-1"], TileID(x: 1, y: 0): ["lang-2", "rest"]])
        let cut = BoardTiling.changes(from: old, to: pieces)
        #expect(cut.written == [TileID(x: 0, y: 0), TileID(x: 1, y: 0)])
        #expect(cut.removed.isEmpty)

        // Der Anfang des Strichs wird wegradiert: Der Rest beginnt in der Nachbarkachel und gehört nun dorthin.
        let tail = stroke("lang-3", size + 50, 300, width: 800)
        let shortened = BoardTiling.changes(from: old, to: BoardTiling.layout(of: [tail, other]))
        #expect(shortened.written == [TileID(x: 1, y: 0)])
        #expect(shortened.removed == [TileID(x: 0, y: 0)])

        // Alles wegradiert.
        let erased = BoardTiling.changes(from: old, to: [:])
        #expect(erased.written.isEmpty)
        #expect(erased.removed == [TileID(x: 0, y: 0), TileID(x: 1, y: 0)])
        // Geänderte Reihenfolge in einer Kachel zählt als Änderung, eine leere Liste als „keine Striche“.
        #expect(BoardTiling.changes(from: [TileID(x: 0, y: 0): ["a", "b"]], to: [TileID(x: 0, y: 0): ["b", "a"]]).written == [TileID(x: 0, y: 0)])
        #expect(BoardTiling.changes(from: [TileID(x: 0, y: 0): []], to: [TileID(x: 0, y: 0): []]).removed.isEmpty)
        #expect(BoardTiling.changes(from: [TileID(x: 0, y: 0): ["a"]], to: [TileID(x: 0, y: 0): []]).removed == [TileID(x: 0, y: 0)])
    }
}
