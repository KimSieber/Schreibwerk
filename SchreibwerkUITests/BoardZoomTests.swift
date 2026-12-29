//
//  BoardZoomTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-86)
//
//  Zweck: Oberflächentest zum Herauszoomen auf einem breiten Whiteboard:
//  Zusammenziehen mit zwei Fingern verkleinert aus jeder Zoomstufe sofort,
//  auch während dabei Kacheln nachgeladen werden; an der Grenze ist der
//  ganze belegte Bereich zu sehen, und die Übersicht folgt.
//
//  Die beschriebenen Kacheln legt der Test von außen in die Test-Ablage,
//  so wie ein anderes Gerät es täte: Von Hand geschrieben dauerte es zu
//  lange, und auf dem iPhone gibt es keine Stifteingabe.
//
//  Abhängigkeiten: XCTest, PencilKit, SchreibwerkUITests (Grundhilfen,
//  BoardTests, DialogSupport).
//

import PencilKit
import XCTest

extension SchreibwerkUITests {
    /// Eine Zeile „Schrift“ als Wellenlinie.
    ///
    /// - Parameters:
    ///   - line: Nummer der Zeile in der Kachel.
    ///   - origin: linke obere Ecke der Kachel in Flächenkoordinaten.
    ///   - start: Entstehungszeit in Sekunden; sie bestimmt die Reihenfolge der Striche.
    /// - Returns: Strich in Flächenkoordinaten.
    private func writtenLine(_ line: Int, from origin: CGPoint, start: TimeInterval) -> PKStroke {
        let left: CGFloat = origin.x + 80, height: CGFloat = origin.y + 80 + CGFloat(line) * 76
        var points: [PKStrokePoint] = []
        for step in 0..<60 {
            let wave: CGFloat = 14 * sin(CGFloat(step) * 0.9)
            let place = CGPoint(x: left + CGFloat(step) * 14, y: height + wave)
            points.append(PKStrokePoint(
                location: place, timeOffset: Double(step) * 0.01, size: CGSize(width: 4, height: 4), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2
            ))
        }
        let path = PKStrokePath(controlPoints: points, creationDate: Date(timeIntervalSinceReferenceDate: start))
        return PKStroke(ink: PKInk(.pen, color: .blue), path: path)
    }

    /// Beschreibt eine Reihe von Kacheln eines Whiteboards in der Test-Ablage mit je zwölf Zeilen Schrift.
    ///
    /// - Parameters:
    ///   - folder: Ordner der Fläche.
    ///   - columns: Spalten der Kacheln.
    ///   - rows: Zeilen der Kacheln.
    /// - Throws: Fehler beim Schreiben.
    func writeTiles(in folder: URL, columns: Range<Int>, rows: Range<Int>) throws {
        let side = 1024.0
        for column in columns {
            for row in rows {
                let origin = CGPoint(x: Double(column) * side, y: Double(row) * side)
                let strokes = (0..<12).map { writtenLine($0, from: origin, start: Double(column * 1000 + row * 100 + $0)) }
                let tile = folder.appendingPathComponent("Kacheln/\(column)_\(row)", isDirectory: true)
                try FileManager.default.createDirectory(at: tile, withIntermediateDirectories: true)
                let summary: [String: Any] = [
                    "bounds": ["x": origin.x + 78, "y": origin.y + 64, "width": 832.0, "height": 868.0], "strokeCount": strokes.count,
                ]
                try JSONSerialization.data(withJSONObject: summary).write(to: tile.appendingPathComponent("kachel.json"), options: .atomic)
                try PKDrawing(strokes: strokes).dataRepresentation().write(to: tile.appendingPathComponent("zeichnung.data"), options: .atomic)
            }
        }
    }

    /// SW-86: Zusammenziehen mit zwei Fingern verkleinert aus jeder Zoomstufe sofort, auch mit weit gespreizten Fingern als Start.
    func testBoardZoomOut() throws {
        if !isPhone, XCUIDevice.shared.orientation.isPortrait {
            throw XCTSkip("XCUITest setzt die Finger in die Ecken der Fläche; im Hochformat liegt dort auf dem iPad die Stiftleiste")
        }
        var canvas = openNewBoard("Breit")
        let folder = try boardFolder()
        leaveEditor()
        let card = app.buttons["note.Breit"]
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        try writeTiles(in: folder, columns: -2..<9, rows: -1..<1)
        tap(card)
        canvas = element("board.canvas")
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        if !isPhone {
            // Der Finger verschiebt und zoomt; gezeichnet wird mit dem Stift.
            tap(app.buttons["tool.finger"])
        }
        // XCUITest setzt die Finger zum Zusammenziehen an die Enden der kürzeren Seite, also weit auseinander.
        for round in 1...4 {
            tap(app.buttons["board.home"])
            XCTAssertTrue(waitUntil { self.boardZoom() == 100 }, "Runde \(round): Zoom \(boardZoom())")
            var zooms = [boardZoom()]
            for _ in 0..<3 {
                canvas.pinch(withScale: 0.6, velocity: -1)
                Thread.sleep(forTimeInterval: 0.8)
                zooms.append(boardZoom())
            }
            print("SW-86 Runde \(round): \(zooms)")
            XCTAssertLessThan(zooms[1], 80, "Runde \(round): Schon das erste Zusammenziehen verkleinert: \(zooms)")
            XCTAssertLessThan(zooms[2], zooms[1], "Runde \(round): \(zooms)")
        }
        // „Alles zeigen“ ist nicht die Grenze: Auch von dort verkleinert schon das erste Zusammenziehen.
        tap(app.buttons["board.showAll"])
        Thread.sleep(forTimeInterval: 1)
        let whole = boardZoom()
        XCTAssertLessThan(whole, 25, "Das Whiteboard ist breiter, als die Stufe 25 % zeigt")
        canvas.pinch(withScale: 0.6, velocity: -1)
        Thread.sleep(forTimeInterval: 1)
        let below = boardZoom()
        print("SW-86 Alles zeigen: \(whole), danach \(below)")
        XCTAssertLessThan(below, whole, "Aus „Alles zeigen“ lässt sich weiter verkleinern")
        shot("100-Whiteboard-ganz-klein")
        // An der Grenze federt die Fläche und steht danach wieder auf der Grenze.
        for _ in 0..<3 {
            canvas.pinch(withScale: 0.4, velocity: -1.5)
            Thread.sleep(forTimeInterval: 1)
            XCTAssertEqual(boardZoom(), below, accuracy: 1, "Nach dem Federn steht die Fläche auf der Grenze")
        }
        // Und von der Grenze lässt sich wieder vergrößern. XCUITest beginnt das Aufziehen mit 14 Punkt Abstand; das
        // System verlangt einen Mindestweg, deshalb ein großer Maßstab.
        canvas.pinch(withScale: 8, velocity: 3)
        XCTAssertTrue(waitUntil { self.boardZoom() > below + 3 }, "Zoom \(boardZoom())")
    }
}
