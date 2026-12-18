//
//  SelectionTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.4)
//
//  Zweck: Oberflächentests der eigenen Auswahl von Handschrift (SW-39):
//  Mit dem Lasso einen Strich wählen, im Rahmen verschieben, am Eckgriff
//  die Größe ändern, duplizieren, kopieren, löschen, einfügen,
//  ausschneiden – jede Handlung ein Schritt für „Rückgängig“ – in einer
//  Notiz und auf dem Whiteboard.
//
//  Das Lasso steht in der Stiftleiste; die gibt es nur auf dem iPad. Auf
//  dem iPhone entsteht eine Auswahl nur durch ein eingefügtes Symbol
//  (siehe SketchTests). Die Auswahllinie selbst – welche Striche sie
//  erfasst – belegen die Einzeltests; die Oberflächentests können nur
//  gerade Züge ziehen und wählen deshalb mit einem Tipp auf den Strich.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Hilfen), SketchTests
//  (Hilfen zur Auswahl), BoardTests.
//

import XCTest

extension SchreibwerkUITests {
    /// Auswahl in einer Notiz (SW-39): wählen, verschieben, Größe ändern, alle Handlungen der Leiste, „Einfügen“ an der getippten Stelle,
    /// Tipp daneben; jede Handlung ist genau ein Schritt für „Rückgängig“.
    func testSelectionInNote() throws {
        try XCTSkipIf(isPhone, "Das Lasso steht in der Stiftleiste; die gibt es nur auf dem iPad")
        let canvas = openNewNotebook("Auswahl")
        let undo = app.buttons["editor.undo"]
        let frame = element("selection.frame")
        let paste = app.buttons["selection.paste"]
        draw(on: canvas, (CGVector(dx: 0.30, dy: 0.40), CGVector(dx: 0.50, dy: 0.40)))
        XCTAssertTrue(waitUntil { undo.isEnabled }, "Der Strich ist geschrieben")

        tap(app.buttons["tool.lasso"])
        // Ein gerader Zug mit dem Lasso schreibt nichts und wählt nichts.
        draw(on: canvas, (CGVector(dx: 0.30, dy: 0.55), CGVector(dx: 0.50, dy: 0.55)))
        XCTAssertFalse(frame.waitForExistence(timeout: 1), "Eine Linie ohne Fläche wählt nichts")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.40, dy: 0.40)).tap()
        XCTAssertTrue(frame.waitForExistence(timeout: 8), "Ein Tipp auf den Strich wählt ihn aus")
        for identifier in ["selection.duplicate", "selection.copy", "selection.cut", "selection.delete"] {
            XCTAssertTrue(app.buttons[identifier].waitForExistence(timeout: 5), "In der Leiste der Auswahl fehlt \(identifier)")
        }
        XCTAssertFalse(paste.exists, "„Einfügen“ steht nicht an der Auswahl, sondern an einer getippten freien Stelle")
        shot("100-Auswahl-in-der-Notiz")

        let grown = moveAndResizeSelection()
        shot("101-Auswahl-vergroessert")

        // Duplizieren: Die Kopie liegt versetzt und ist ausgewählt.
        tap(app.buttons["selection.duplicate"])
        XCTAssertTrue(waitUntil { frame.frame.minX > grown.minX + 8 && frame.frame.minY > grown.minY + 8 }, "Die Kopie liegt versetzt daneben")
        XCTAssertEqual(frame.frame.width, grown.width, accuracy: 6, "Die Kopie ist so groß wie das Original")

        // Kopieren lässt die Auswahl stehen; Löschen entfernt sie.
        tap(app.buttons["selection.copy"])
        XCTAssertTrue(frame.exists)
        tap(app.buttons["selection.delete"])
        XCTAssertTrue(frame.waitForNonExistence(timeout: 8), "Löschen entfernt Striche und Rahmen")

        // Einfügen: Ein Tipp auf eine freie Stelle bietet es an; ein Tipp daneben nimmt das Angebot zurück.
        let free = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.60, dy: 0.70))
        free.tap()
        XCTAssertTrue(paste.waitForExistence(timeout: 8), "Ein Tipp auf eine freie Stelle bietet „Einfügen“ an")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.30, dy: 0.80)).tap()
        XCTAssertTrue(paste.waitForNonExistence(timeout: 8), "Ein Tipp daneben nimmt das Angebot zurück")
        free.tap()
        tap(paste)
        XCTAssertTrue(frame.waitForExistence(timeout: 8), "Das Eingefügte ist ausgewählt")
        XCTAssertTrue(paste.waitForNonExistence(timeout: 8))
        let pasted = frame.frame
        // Die Stelle aus dem Rahmen der Zeichenfläche rechnen: `screenPoint` zählt im Querformat in gedrehten Koordinaten.
        let spot = CGPoint(x: canvas.frame.minX + 0.60 * canvas.frame.width, y: canvas.frame.minY + 0.70 * canvas.frame.height)
        XCTAssertTrue(abs(pasted.midX - spot.x) < 20 && abs(pasted.midY - spot.y) < 20, "Das Eingefügte liegt an der getippten Stelle (\(pasted) um \(spot))")

        // Ausschneiden; ein Tipp neben eine Auswahl beendet sie.
        tap(app.buttons["selection.cut"])
        XCTAssertTrue(frame.waitForNonExistence(timeout: 8), "Ausschneiden entfernt die Auswahl")
        let original = CGVector(dx: (grown.midX - canvas.frame.minX) / canvas.frame.width, dy: (grown.midY - canvas.frame.minY) / canvas.frame.height)
        canvas.coordinate(withNormalizedOffset: original).tap()
        XCTAssertTrue(frame.waitForExistence(timeout: 8), "Das Original liegt noch dort, wohin es geschoben wurde")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.30, dy: 0.80)).tap()
        XCTAssertTrue(frame.waitForNonExistence(timeout: 8), "Ein Tipp neben die Auswahl beendet sie")

        // Strich, Verschieben, Größe, Duplizieren, Löschen, Einfügen, Ausschneiden: sieben Schritte.
        XCTAssertEqual(undoAll(), 7, "Jede Handlung an der Auswahl ist genau ein Schritt für „Rückgängig“")
    }

    /// Auswahl auf dem Whiteboard (SW-39): wählen, verschieben, Größe ändern, duplizieren; die Striche liegen danach in den Kacheln der Fläche.
    func testSelectionOnBoard() throws {
        try XCTSkipIf(isPhone, "Das Lasso steht in der Stiftleiste; die gibt es nur auf dem iPad")
        let canvas = openNewBoard("Auswahltafel")
        let undo = app.buttons["editor.undo"]
        let frame = element("selection.frame")
        draw(on: canvas, (CGVector(dx: 0.35, dy: 0.45), CGVector(dx: 0.55, dy: 0.45)))
        XCTAssertTrue(waitUntil { undo.isEnabled }, "Der Strich ist geschrieben")
        tap(app.buttons["tool.lasso"])
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.45)).tap()
        XCTAssertTrue(frame.waitForExistence(timeout: 8), "Ein Tipp auf den Strich wählt ihn aus")
        let grown = moveAndResizeSelection()
        tap(app.buttons["selection.duplicate"])
        XCTAssertTrue(waitUntil { frame.frame.minX > grown.minX + 8 }, "Die Kopie liegt versetzt daneben")
        shot("102-Auswahl-auf-dem-Whiteboard")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.20, dy: 0.80)).tap()
        XCTAssertTrue(frame.waitForNonExistence(timeout: 8), "Ein Tipp neben die Auswahl beendet sie")
        let folder = try boardFolder()
        XCTAssertTrue(waitUntil(timeout: 10) { !self.boardTiles(in: folder).isEmpty }, "Die Striche liegen in den Kacheln der Fläche")
        XCTAssertEqual(undoAll(), 4, "Strich, Verschieben, Größe ändern und Duplizieren sind je ein Schritt")
    }
}
