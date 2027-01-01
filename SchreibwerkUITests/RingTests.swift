//
//  RingTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-88, SW-89, SW-91, SW-92)
//
//  Zweck: Oberflächentests der runden Stiftpalette und ihre gemeinsamen
//  Hilfen:
//  - sie schließt nach jeder Auswahl, und gleich danach lässt sich
//    schreiben;
//  - auf dem Blatt entstehen Notizzettel, Rechteck und Ellipse an der
//    Stelle des langen Drucks, sonst nach einem Tipp;
//  - auf einem Notizzettel öffnet sie sich ohne die Einträge der Seite,
//    und der lange Druck hinterlässt keinen Punkt.
//
//  Die Hilfe `checkRing` prüft Stift, Farbe, Stärke, Rückgängig,
//  Wiederholen, Radierer und den Tipp daneben; Blatt, Whiteboard und Üben
//  rufen sie mit ihrer eigenen Prüfung für „Rückgängig“ auf.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen), DialogSupport,
//  UndoTests (storedStrokeCounts).
//

import XCTest

extension SchreibwerkUITests {
    /// Tippt weit neben die offene Stiftpalette und wartet, bis sie sich schließt.
    ///
    /// - Parameters:
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func closeRing(file: StaticString = #filePath, line: UInt = #line) {
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        assertRingClosed("durch einen Tipp daneben", file: file, line: line)
    }

    /// Prüft, dass sich die Stiftpalette geschlossen hat.
    ///
    /// - Parameters:
    ///   - cause: wodurch, für die Meldung.
    ///   - file: Datei des Aufrufers.
    ///   - line: Zeile des Aufrufers.
    func assertRingClosed(_ cause: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.buttons["ring.undo"].waitForNonExistence(timeout: 8), "Die Stiftpalette schließt sich nicht \(cause)", file: file, line: line)
    }

    /// Öffnet die Stiftpalette, tippt einen Eintrag an und prüft, dass sie sich danach schließt (SW-91).
    ///
    /// - Parameters:
    ///   - identifier: Kennung des Eintrags.
    ///   - open: öffnet die Palette.
    ///   - file: Datei des Aufrufers.
    ///   - line: Zeile des Aufrufers.
    func pickInRing(_ identifier: String, file: StaticString = #filePath, line: UInt = #line, open: () -> Void) {
        open()
        tap(app.buttons[identifier], file: file, line: line)
        assertRingClosed("nach \(identifier)", file: file, line: line)
    }

    /// Prüft die Einträge, die es überall gibt: Stift, Farbe, Stärke, Rückgängig, Wiederholen, Radierer und den Tipp daneben.
    ///
    /// Auf der Fläche muss es schon einen Strich geben, den „Rückgängig“ zurücknimmt.
    ///
    /// - Parameters:
    ///   - open: öffnet die Palette.
    ///   - undone: `true`, wenn der letzte Strich zurückgenommen ist.
    ///   - redone: `true`, wenn er wieder da ist.
    ///   - file: Datei des Aufrufers.
    ///   - line: Zeile des Aufrufers.
    func checkRing(open: () -> Void, undone: () -> Bool, redone: () -> Bool, file: StaticString = #filePath, line: UInt = #line) {
        pickInRing("ring.pen.2", file: file, line: line, open: open)
        XCTAssertTrue(app.buttons["pen.2"].isSelected, "Der in der Palette gewählte Stift gilt", file: file, line: line)
        pickInRing("ring.color.5", file: file, line: line, open: open)
        open()
        XCTAssertTrue(app.buttons["ring.pen.2"].isSelected && app.buttons["ring.color.5"].isSelected, "Stift und Farbe sind markiert", file: file, line: line)
        let slider = app.sliders["ring.width"], before = slider.value as? String
        // Weit ziehen: Ein kurzer Zug (von 60 auf 80 %) besteht im Simulator aus so wenigen Bewegungen, dass der
        // Regler des Systems ihn beginnt, aber nichts ändert (Entwicklungsdokumentation 0.7.1, „Beim Prüfen gefunden“).
        slider.adjust(toNormalizedSliderPosition: farSliderPosition(from: before))
        assertRingClosed("nach dem Loslassen der Stärke", file: file, line: line)
        open()
        XCTAssertNotEqual(slider.value as? String, before, "Die Stärke ist geändert", file: file, line: line)
        tap(app.buttons["ring.undo"], file: file, line: line)
        assertRingClosed("nach „Rückgängig“", file: file, line: line)
        XCTAssertTrue(waitUntil(timeout: 8, undone), "„Rückgängig“ der Palette nimmt den Strich zurück", file: file, line: line)
        pickInRing("ring.redo", file: file, line: line, open: open)
        XCTAssertTrue(waitUntil(timeout: 8, redone), "„Wiederholen“ der Palette bringt ihn zurück", file: file, line: line)
        pickInRing("ring.eraser", file: file, line: line, open: open)
        open()
        XCTAssertTrue(app.buttons["ring.eraser"].isSelected, "Der Radierer ist gewählt", file: file, line: line)
        closeRing(file: file, line: line)
        pickInRing("ring.pen.2", file: file, line: line, open: open)
        XCTAssertTrue(app.buttons["pen.2"].isSelected, file: file, line: line)
    }

    /// Zahl der Dateien mit einer Endung in Ordnern eines Namens unterhalb eines Ordners der Test-Ablage.
    ///
    /// - Parameters:
    ///   - folder: Ordner einer Notiz oder Fläche.
    ///   - name: Name des Ordners, z. B. „Formen“.
    ///   - suffix: Endung.
    /// - Returns: Zahl der Dateien.
    func storedFiles(in folder: URL, named name: String, suffix: String = "json") -> Int {
        let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
        var count = 0
        while let url = walker?.nextObject() as? URL {
            if url.pathExtension == suffix, url.deletingLastPathComponent().lastPathComponent == name {
                count += 1
            }
        }
        return count
    }

    /// SW-88, SW-91, SW-92: Auf dem Blatt entstehen Zettel und Formen an der Stelle des langen Drucks; danach schreibt der Stift sofort.
    func testRingOnSheet() throws {
        try XCTSkipIf(isPhone, "Die runde Stiftpalette gibt es nur auf dem iPad")
        let canvas = openNewNotebook("Palette")
        let folder = try XCTUnwrap(try noteFolders().first)
        let press = { (place: CGVector) in canvas.coordinate(withNormalizedOffset: place).press(forDuration: 1.0) }
        let entries = ["ring.assignment", "ring.delegation", "ring.slip", "ring.shape.rectangle", "ring.shape.ellipse", "ring.eraser"]
        let window = app.windows.firstMatch.frame

        // Am Rand bleibt die Palette ganz zu sehen; jede Tippfläche misst mindestens 44 Punkt.
        press(CGVector(dx: 0.30, dy: 0.28))
        for identifier in entries + ["ring.undo", "ring.redo", "ring.pen.0", "ring.color.0", "ring.color.6"] {
            let button = app.buttons[identifier]
            XCTAssertTrue(button.waitForExistence(timeout: 8), "\(identifier) fehlt")
            XCTAssertGreaterThanOrEqual(min(button.frame.width, button.frame.height), 43.5, "Tippfläche von \(identifier) ist zu klein")
            XCTAssertTrue(window.contains(button.frame), "\(identifier) ragt über den Rand: \(button.frame)")
        }
        shot("160-Stiftpalette-Eintraege")
        closeRing()

        // Rechteck und Ellipse an der Stelle; der Stift bleibt gewählt, und gleich danach entsteht ein Strich.
        for (index, outline) in ["ring.shape.rectangle", "ring.shape.ellipse"].enumerated() {
            pickInRing(outline) { press(CGVector(dx: 0.5, dy: 0.45)) }
            draw(on: canvas, (CGVector(dx: 0.35, dy: 0.60 + 0.06 * Double(index)), CGVector(dx: 0.6, dy: 0.60 + 0.06 * Double(index))))
            XCTAssertTrue(waitUntil(timeout: 10) { self.storedFiles(in: folder, named: "Formen") == index + 1 }, "\(outline) liegt auf dem Blatt")
            XCTAssertTrue(
                waitUntil(timeout: 10) { self.storedStrokeCounts(in: folder).first == index + 1 },
                "Kein Punkt vom langen Druck, der erste Strich danach ist da: \(storedStrokeCounts(in: folder))"
            )
        }

        // Notizzettel an der Stelle: Er liegt um den Ort des Drucks.
        pickInRing("ring.slip") { press(CGVector(dx: 0.5, dy: 0.42)) }
        let slip = element("slip")
        XCTAssertTrue(slip.waitForExistence(timeout: 8), "Der Notizzettel fehlt")
        XCTAssertEqual(element("slip").frame.midX, canvas.frame.minX + canvas.frame.width * 0.5, accuracy: 12)
        XCTAssertEqual(storedStrokeCounts(in: folder).first, 2)

        // Ohne Stelle (Knopf der Stiftleiste) wartet der Eintrag auf einen Tipp.
        pickInRing("ring.shape.rectangle") { tap(app.buttons["tool.ring"]) }
        XCTAssertTrue(app.staticTexts["symbol.hint"].waitForExistence(timeout: 8))
        tap(app.buttons["symbol.cancel"])
        pickInRing("ring.slip") { tap(app.buttons["tool.ring"]) }
        XCTAssertTrue(app.staticTexts["symbol.hint"].waitForExistence(timeout: 8))
        tap(app.buttons["symbol.cancel"])
        XCTAssertTrue(app.staticTexts["symbol.hint"].waitForNonExistence(timeout: 8))
        XCTAssertEqual(storedFiles(in: folder, named: "Zettel"), 1)
    }

    /// SW-89: Ein langer Druck auf einen Notizzettel öffnet die Stiftpalette, ohne die Einträge der Seite und ohne einen Punkt zu hinterlassen.
    func testRingOnSlip() throws {
        try XCTSkipIf(isPhone, "Die runde Stiftpalette gibt es nur auf dem iPad")
        let canvas = openNewNotebook("Zettelpalette")
        let folder = try XCTUnwrap(try noteFolders().first)
        pickInRing("ring.slip") { canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 1.0) }
        let slip = element("slip")
        XCTAssertTrue(slip.waitForExistence(timeout: 8))
        /// Zieht auf dem Zettel einen waagerechten Strich.
        ///
        /// - Parameter height: Höhe im Verhältnis zum Papier.
        func write(at height: Double) {
            let start = slip.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: height))
            start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 70, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.1)
        }
        write(at: 0.2)
        XCTAssertTrue(waitUntil(timeout: 10) { self.storedFiles(in: folder, named: "Zettel", suffix: "data") == 1 }, "Der Strich liegt auf dem Zettel")
        let press = { slip.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.7)).press(forDuration: 1.0) }
        press()
        XCTAssertTrue(app.buttons["ring.eraser"].waitForExistence(timeout: 8), "Der lange Druck auf den Zettel öffnet die Stiftpalette")
        for identifier in ["ring.assignment", "ring.delegation", "ring.slip", "ring.shape.rectangle", "ring.shape.ellipse"] {
            XCTAssertFalse(app.buttons[identifier].exists, "\(identifier) gibt es auf dem Zettel nicht")
        }
        shot("161-Stiftpalette-Zettel")
        closeRing()
        // „Rückgängig“ nimmt den Strich zurück, nicht einen Punkt vom langen Druck.
        checkRing(
            open: press, undone: { self.storedFiles(in: folder, named: "Zettel", suffix: "data") == 0 },
            redone: { self.storedFiles(in: folder, named: "Zettel", suffix: "data") == 1 }
        )
        XCTAssertEqual(storedStrokeCounts(in: folder).first, 0, "Auf dem Blatt ist nichts entstanden")
        write(at: 0.4)
        tap(app.buttons["editor.undo"])
        tap(app.buttons["editor.undo"])
        XCTAssertTrue(
            waitUntil(timeout: 10) { self.storedFiles(in: folder, named: "Zettel", suffix: "data") == 0 }, "Zwei Striche, zwei Schritte: kein Punkt dazwischen"
        )
    }
}
