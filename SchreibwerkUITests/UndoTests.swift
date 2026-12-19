//
//  UndoTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 19.12.2026 (v0.4.1)
//
//  Zweck: Oberflächentests zum Grundsatz „Was zurückgenommen wurde, kommt
//  nicht zurück“ (SW-47), je Weg mit eigener oder zweiter Rückgängig-Folge:
//  Schreibstreifen der Lupenleiste, Blatt (Rückgängig, Wiederholen,
//  Formenerkennung, Radierer, Auswahl, Symbol), Whiteboard mit Kacheln,
//  die kommen und gehen, Handschrift im Knoten der Mindmap. Nach jedem
//  Entfernen folgt ein neuer Strich; in der Ablage steht nur, was nicht
//  entfernt wurde – auch nach Blättern und erneutem Öffnen.
//
//  Abhängigkeiten: XCTest, PencilKit (Striche der abgelegten Zeichnung
//  zählen), SchreibwerkUITests (Grundhilfen), DialogSupport, BoardTests,
//  MindTests, SketchTests (Hilfen).
//

import PencilKit
import XCTest

extension SchreibwerkUITests {
    /// Zahl der Striche je Seite einer Notiz in der Test-Ablage.
    ///
    /// - Parameter folder: Ordner der Notiz.
    /// - Returns: Strichzahlen in der Reihenfolge der Seiten; 0 für eine Seite ohne Zeichnung.
    func storedStrokeCounts(in folder: URL) -> [Int] {
        guard let noteData = try? Data(contentsOf: folder.appendingPathComponent("notiz.json")),
              let note = try? JSONSerialization.jsonObject(with: noteData) as? [String: Any],
              let pages = note["pageIDs"] as? [String] else {
            return []
        }
        return pages.map { page in
            let file = folder.appendingPathComponent("Seiten/\(page)/zeichnung.data")
            guard let data = try? Data(contentsOf: file), let drawing = try? PKDrawing(data: data) else {
                return 0
            }
            return drawing.strokes.count
        }
    }

    /// Wartet, bis die erste Seite der Notiz in der Ablage eine Strichzahl hat, und prüft, dass sie danach so bleibt.
    ///
    /// - Parameters:
    ///   - count: erwartete Zahl der Striche.
    ///   - folder: Ordner der Notiz.
    ///   - message: Meldung bei Abweichung.
    ///   - line: Zeile des Aufrufers.
    func assertStoredStrokes(_ count: Int, in folder: URL, _ message: String, line: UInt = #line) {
        _ = waitUntil(timeout: 8) { self.storedStrokeCounts(in: folder).first == count }
        // Ein später Schreibvorgang (Zusammenführen, Spiegeln aus dem Streifen) darf den Stand nicht mehr ändern.
        Thread.sleep(forTimeInterval: 2.0)
        XCTAssertEqual(storedStrokeCounts(in: folder).first, count, message, line: line)
    }

    /// Zieht einen kurzen Strich auf dem Blatt neben dem Fenster der Lupe: darunter, wenn dort Platz ist, sonst darüber.
    ///
    /// - Parameter index: Platz des Strichs von links, ab 0; jeder Strich bekommt seinen eigenen.
    func drawOnSheetBesideLens(_ index: Int) {
        let frame = element("lens.frame").frame
        let strip = element("lens.strip").frame
        let y = frame.maxY + 90 < strip.minY ? frame.maxY + 50 : frame.minY - 50
        let x = frame.minX + 20 + CGFloat(index) * 70
        let origin = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: x, dy: y))
        start.press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: x + 45, dy: y + 12)))
    }

    /// Lupenleiste (SW-47): Zurückgenommene Striche bleiben weg, wenn danach im Streifen oder auf dem Blatt
    /// weitergeschrieben wird – gleich, ob sie im Streifen oder auf dem Blatt entstanden sind.
    ///
    /// Nur auf dem iPad; auf dem iPhone gibt es die Lupe nicht.
    func testUndoWithLens() throws {
        try XCTSkipIf(isPhone, "Die Lupenleiste gibt es nur auf dem iPad")
        _ = openNewNotebook("Zurück")
        let folder = try XCTUnwrap(try noteFolders().first)
        let undo = app.buttons["editor.undo"]
        tap(app.buttons["editor.lens"])
        let strip = element("lens.strip")
        XCTAssertTrue(strip.waitForExistence(timeout: 8), "Schreibstreifen fehlt")

        // Fall 1: zwei Striche im Streifen, beide zurück, dann ein neuer Strich im Streifen.
        draw(on: strip, (CGVector(dx: 0.30, dy: 0.30), CGVector(dx: 0.36, dy: 0.70)))
        draw(on: strip, (CGVector(dx: 0.42, dy: 0.30), CGVector(dx: 0.48, dy: 0.70)))
        assertStoredStrokes(2, in: folder, "Zwei Striche aus dem Streifen liegen in der Ablage")
        tap(undo)
        tap(undo)
        XCTAssertTrue(waitUntil { !undo.isEnabled }, "Zwei Striche sind zwei Schritte")
        assertStoredStrokes(0, in: folder, "Zurückgenommene Striche stehen nicht mehr in der Ablage")
        draw(on: strip, (CGVector(dx: 0.54, dy: 0.30), CGVector(dx: 0.60, dy: 0.70)))
        assertStoredStrokes(1, in: folder, "Nach einem neuen Strich im Streifen kommen die zurückgenommenen nicht wieder")
        // … und ein neuer Strich auf dem Blatt, neben dem Fenster der Lupe.
        drawOnSheetBesideLens(0)
        assertStoredStrokes(2, in: folder, "Nach einem neuen Strich auf dem Blatt kommen die zurückgenommenen nicht wieder")

        // Fall 2: zwei Striche direkt auf dem Blatt, beide zurück, dann je ein neuer im Streifen und auf dem Blatt.
        drawOnSheetBesideLens(1)
        drawOnSheetBesideLens(2)
        assertStoredStrokes(4, in: folder, "Zwei Striche vom Blatt liegen in der Ablage")
        tap(undo)
        tap(undo)
        assertStoredStrokes(2, in: folder, "Zurückgenommene Striche vom Blatt stehen nicht mehr in der Ablage")
        draw(on: strip, (CGVector(dx: 0.66, dy: 0.30), CGVector(dx: 0.72, dy: 0.70)))
        assertStoredStrokes(3, in: folder, "Nach einem neuen Strich im Streifen kommen die vom Blatt zurückgenommenen nicht wieder")
        drawOnSheetBesideLens(3)
        assertStoredStrokes(4, in: folder, "Nach einem neuen Strich auf dem Blatt kommen sie nicht wieder")

        // Blättern und zurück, schließen und erneut öffnen: Es bleibt dabei.
        tap(app.buttons["page.add"])
        tap(app.buttons["page.previous"])
        assertStoredStrokes(4, in: folder, "Blättern bringt nichts zurück")
        leaveEditor()
        tap(app.buttons["note.Zurück"])
        XCTAssertTrue(element("editor.canvas").waitForExistence(timeout: 10))
        assertStoredStrokes(4, in: folder, "Erneutes Öffnen bringt nichts zurück")
    }

    /// Zahl der Striche eines Whiteboards oder einer Mindmap in der Test-Ablage, über alle Kacheln.
    ///
    /// - Parameter folder: Ordner der Fläche.
    /// - Returns: Summe der Striche aller abgelegten Kacheln.
    func storedBoardStrokes(in folder: URL) -> Int {
        let tiles = folder.appendingPathComponent("Kacheln", isDirectory: true)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: tiles.path)) ?? []
        return names.reduce(0) { sum, name in
            let file = tiles.appendingPathComponent(name).appendingPathComponent("zeichnung.data")
            guard let data = try? Data(contentsOf: file), let drawing = try? PKDrawing(data: data) else {
                return sum
            }
            return sum + drawing.strokes.count
        }
    }

    /// Wartet, bis die Fläche in der Ablage eine Strichzahl hat, und prüft, dass sie danach so bleibt.
    ///
    /// - Parameters:
    ///   - count: erwartete Zahl der Striche.
    ///   - folder: Ordner der Fläche.
    ///   - message: Meldung bei Abweichung.
    ///   - line: Zeile des Aufrufers.
    func assertBoardStrokes(_ count: Int, in folder: URL, _ message: String, line: UInt = #line) {
        _ = waitUntil(timeout: 8) { self.storedBoardStrokes(in: folder) == count }
        Thread.sleep(forTimeInterval: 2.0)
        XCTAssertEqual(storedBoardStrokes(in: folder), count, message, line: line)
    }

    /// Blatt ohne Lupe (SW-47): Was über „Rückgängig“, den Radierer, die Auswahl oder als Symbol entfernt wurde,
    /// kommt mit dem nächsten Strich nicht zurück; nach „Rückgängig“ der Formenerkennung steht nur der Originalstrich da.
    ///
    /// Nur auf dem iPad: Stiftleiste und Stifteingabe gibt es auf dem iPhone nicht.
    func testUndoOnSheet() throws {
        try XCTSkipIf(isPhone, "Stifteingabe gibt es nur auf dem iPad")
        let canvas = openNewNotebook("Blatt")
        let folder = try XCTUnwrap(try noteFolders().first)
        let undo = app.buttons["editor.undo"]
        let redo = app.buttons["editor.redo"]
        let frame = element("selection.frame")

        // Rückgängig, Wiederholen, Rückgängig – dann ein neuer Strich.
        draw(on: canvas, (CGVector(dx: 0.20, dy: 0.25), CGVector(dx: 0.30, dy: 0.27)))
        draw(on: canvas, (CGVector(dx: 0.20, dy: 0.32), CGVector(dx: 0.30, dy: 0.34)))
        assertStoredStrokes(2, in: folder, "Zwei Striche liegen in der Ablage")
        tap(undo)
        tap(undo)
        assertStoredStrokes(0, in: folder, "Beide Striche sind zurückgenommen")
        tap(redo)
        assertStoredStrokes(1, in: folder, "„Wiederholen“ bringt genau einen Strich zurück")
        tap(undo)
        draw(on: canvas, (CGVector(dx: 0.40, dy: 0.25), CGVector(dx: 0.50, dy: 0.27)))
        assertStoredStrokes(1, in: folder, "Nach „Rückgängig“ und einem neuen Strich steht nur der neue da")
        XCTAssertFalse(redo.isEnabled, "Nach einem neuen Strich gibt es nichts zu wiederholen")

        // Formenerkennung: Der ruhig gehaltene Strich wird zur Form; „Rückgängig“ bringt den Originalstrich, die Form bleibt weg.
        draw(on: canvas, (CGVector(dx: 0.20, dy: 0.45), CGVector(dx: 0.45, dy: 0.47)), hold: 1.0)
        assertStoredStrokes(2, in: folder, "Die Form ersetzt den Strich")
        tap(undo)
        draw(on: canvas, (CGVector(dx: 0.55, dy: 0.45), CGVector(dx: 0.65, dy: 0.47)))
        assertStoredStrokes(3, in: folder, "Nach „Rückgängig“ der Form stehen Originalstrich und neuer Strich da, die Form nicht")

        // Radierer: Der radierte Strich bleibt weg.
        tap(app.buttons["tool.eraser"])
        draw(on: canvas, (CGVector(dx: 0.60, dy: 0.40), CGVector(dx: 0.60, dy: 0.52)))
        assertStoredStrokes(2, in: folder, "Der Radierer entfernt den gekreuzten Strich")
        tap(app.buttons["pen.1"])
        draw(on: canvas, (CGVector(dx: 0.70, dy: 0.25), CGVector(dx: 0.80, dy: 0.27)))
        assertStoredStrokes(3, in: folder, "Nach dem Radieren kommt mit dem nächsten Strich nichts zurück")

        // Auswahl: verschieben und zurücknehmen, dann löschen – je gefolgt von einem neuen Strich.
        tap(app.buttons["tool.lasso"])
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.26)).tap()
        XCTAssertTrue(frame.waitForExistence(timeout: 8), "Ein Tipp auf den Strich wählt ihn aus")
        let middle = frame.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.press(forDuration: 0.2, thenDragTo: middle.withOffset(CGVector(dx: 40, dy: 60)))
        tap(undo)
        tap(app.buttons["pen.1"])
        draw(on: canvas, (CGVector(dx: 0.70, dy: 0.60), CGVector(dx: 0.80, dy: 0.62)))
        assertStoredStrokes(4, in: folder, "Zurückgenommenes Verschieben hinterlässt keinen zweiten Strich")
        tap(app.buttons["tool.lasso"])
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.61)).tap()
        XCTAssertTrue(frame.waitForExistence(timeout: 8), "Ein Tipp auf den Strich wählt ihn aus")
        tap(app.buttons["selection.delete"])
        XCTAssertTrue(frame.waitForNonExistence(timeout: 8))
        tap(app.buttons["pen.1"])
        draw(on: canvas, (CGVector(dx: 0.70, dy: 0.70), CGVector(dx: 0.80, dy: 0.72)))
        assertStoredStrokes(4, in: folder, "Der über die Auswahl gelöschte Strich kommt nicht zurück")

        // Symbol: einfügen, zurücknehmen, weiterschreiben.
        insertSymbol("stern", at: CGVector(dx: 0.3, dy: 0.7))
        tap(undo)
        XCTAssertTrue(frame.waitForNonExistence(timeout: 8), "Mit dem Symbol verschwindet sein Rahmen")
        tap(app.buttons["pen.1"])
        draw(on: canvas, (CGVector(dx: 0.20, dy: 0.80), CGVector(dx: 0.30, dy: 0.82)))
        assertStoredStrokes(5, in: folder, "Das zurückgenommene Symbol kommt nicht zurück")

        // Blättern und zurück, schließen und erneut öffnen.
        tap(app.buttons["page.add"])
        tap(app.buttons["page.previous"])
        assertStoredStrokes(5, in: folder, "Blättern bringt nichts zurück")
        leaveEditor()
        tap(app.buttons["note.Blatt"])
        XCTAssertTrue(element("editor.canvas").waitForExistence(timeout: 10))
        assertStoredStrokes(5, in: folder, "Erneutes Öffnen bringt nichts zurück")
    }

    /// Whiteboard (SW-47): eigene Rückgängig-Folge und Kacheln, die kommen und gehen – Zurückgenommenes, Radiertes
    /// und über die Auswahl Gelöschtes bleibt weg, auch nachdem der Ausschnitt verschoben und zurückgeholt wurde.
    ///
    /// Nur auf dem iPad: Stiftleiste und Stifteingabe gibt es auf dem iPhone nicht.
    func testUndoOnBoard() throws {
        try XCTSkipIf(isPhone, "Stifteingabe gibt es nur auf dem iPad")
        let canvas = openNewBoard("Zurücktafel")
        let folder = try boardFolder()
        let undo = app.buttons["editor.undo"]
        let redo = app.buttons["editor.redo"]
        let frame = element("selection.frame")

        draw(on: canvas, (CGVector(dx: 0.30, dy: 0.30), CGVector(dx: 0.40, dy: 0.32)))
        draw(on: canvas, (CGVector(dx: 0.30, dy: 0.40), CGVector(dx: 0.40, dy: 0.42)))
        assertBoardStrokes(2, in: folder, "Zwei Striche liegen in den Kacheln")
        tap(undo)
        tap(undo)
        assertBoardStrokes(0, in: folder, "Beide Striche sind zurückgenommen")
        tap(redo)
        assertBoardStrokes(1, in: folder, "„Wiederholen“ bringt genau einen Strich zurück")
        tap(undo)
        draw(on: canvas, (CGVector(dx: 0.50, dy: 0.30), CGVector(dx: 0.60, dy: 0.32)))
        assertBoardStrokes(1, in: folder, "Nach „Rückgängig“ und einem neuen Strich steht nur der neue da")

        // Formenerkennung.
        draw(on: canvas, (CGVector(dx: 0.30, dy: 0.50), CGVector(dx: 0.50, dy: 0.52)), hold: 1.0)
        tap(undo)
        draw(on: canvas, (CGVector(dx: 0.55, dy: 0.50), CGVector(dx: 0.65, dy: 0.52)))
        assertBoardStrokes(3, in: folder, "Nach „Rückgängig“ der Form stehen Originalstrich und neuer Strich da, die Form nicht")

        // Radierer.
        tap(app.buttons["tool.eraser"])
        draw(on: canvas, (CGVector(dx: 0.60, dy: 0.46), CGVector(dx: 0.60, dy: 0.57)))
        assertBoardStrokes(2, in: folder, "Der Radierer entfernt den gekreuzten Strich")
        tap(app.buttons["pen.1"])
        draw(on: canvas, (CGVector(dx: 0.30, dy: 0.60), CGVector(dx: 0.40, dy: 0.62)))
        assertBoardStrokes(3, in: folder, "Nach dem Radieren kommt mit dem nächsten Strich nichts zurück")

        // Auswahl löschen.
        tap(app.buttons["tool.lasso"])
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.61)).tap()
        XCTAssertTrue(frame.waitForExistence(timeout: 8), "Ein Tipp auf den Strich wählt ihn aus")
        tap(app.buttons["selection.delete"])
        XCTAssertTrue(frame.waitForNonExistence(timeout: 8))
        tap(app.buttons["pen.1"])
        draw(on: canvas, (CGVector(dx: 0.30, dy: 0.66), CGVector(dx: 0.40, dy: 0.68)))
        assertBoardStrokes(3, in: folder, "Der über die Auswahl gelöschte Strich kommt nicht zurück")

        // Kacheln gehen und kommen: Ausschnitt weit weg und zurück, dann weiterschreiben.
        tap(undo)
        assertBoardStrokes(2, in: folder, "Der letzte Strich ist zurückgenommen")
        tap(app.buttons["tool.finger"])
        panBoard(canvas, times: 3)
        Thread.sleep(forTimeInterval: 1.5)
        tap(app.buttons["tool.finger"])
        draw(on: canvas, (CGVector(dx: 0.30, dy: 0.30), CGVector(dx: 0.40, dy: 0.32)))
        assertBoardStrokes(3, in: folder, "Nach dem Verschieben des Ausschnitts kommt nichts zurück")
        leaveEditor()
        tap(app.buttons["note.Zurücktafel"])
        XCTAssertTrue(element("board.canvas").waitForExistence(timeout: 10))
        assertBoardStrokes(3, in: folder, "Erneutes Öffnen bringt nichts zurück")
    }

    /// Handschrift im Knoten der Mindmap (SW-47): Im Schreibfeld zurückgenommene und geleerte Striche
    /// stehen nach dem Weiterschreiben nicht in der Zeichnung des Knotens.
    ///
    /// Nur auf dem iPad: Handschrift im Knoten gibt es nur mit Stifteingabe.
    func testUndoInMindNode() throws {
        try XCTSkipIf(isPhone, "Handschrift im Knoten gibt es nur mit Stifteingabe")
        _ = openNewMindmap("Zurückkarte")
        let folder = try boardFolder()
        let nodes = folder.appendingPathComponent("Knoten", isDirectory: true)
        let strokes: () -> Int? = {
            let names = ((try? FileManager.default.contentsOfDirectory(atPath: nodes.path)) ?? []).filter { $0.hasSuffix(".data") }
            guard let name = names.first, let data = try? Data(contentsOf: nodes.appendingPathComponent(name)) else {
                return nil
            }
            return (try? PKDrawing(data: data))?.strokes.count
        }
        selectMindNode("Zurückkarte")
        tap(app.buttons["mind.ink"])
        let pad = element("mind.ink.canvas")
        XCTAssertTrue(pad.waitForExistence(timeout: 8), "Schreibfeld fehlt")
        draw(on: pad, (CGVector(dx: 0.20, dy: 0.30), CGVector(dx: 0.30, dy: 0.50)))
        draw(on: pad, (CGVector(dx: 0.35, dy: 0.30), CGVector(dx: 0.45, dy: 0.50)))
        tap(app.buttons["mind.ink.undo"])
        tap(app.buttons["mind.ink.undo"])
        draw(on: pad, (CGVector(dx: 0.50, dy: 0.30), CGVector(dx: 0.60, dy: 0.50)))
        tap(app.buttons["mind.ink.done"])
        XCTAssertTrue(waitUntil(timeout: 10) { strokes() == 1 }, "Nur der neue Strich steht im Knoten (abgelegt: \(String(describing: strokes())))")

        // Leeren und weiterschreiben.
        tap(app.buttons["mind.ink"])
        XCTAssertTrue(pad.waitForExistence(timeout: 8))
        draw(on: pad, (CGVector(dx: 0.20, dy: 0.60), CGVector(dx: 0.30, dy: 0.80)))
        tap(app.buttons["mind.ink.clear"])
        draw(on: pad, (CGVector(dx: 0.65, dy: 0.30), CGVector(dx: 0.75, dy: 0.50)))
        draw(on: pad, (CGVector(dx: 0.80, dy: 0.30), CGVector(dx: 0.90, dy: 0.50)))
        tap(app.buttons["mind.ink.done"])
        XCTAssertTrue(waitUntil(timeout: 10) { strokes() == 2 }, "Nach „Leeren“ stehen nur die neuen Striche im Knoten (abgelegt: \(String(describing: strokes())))")
    }
}
