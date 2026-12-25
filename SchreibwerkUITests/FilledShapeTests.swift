//
//  FilledShapeTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.8, SW-61)
//
//  Zweck: Oberflächentests zu Formen mit Füllung auf Blatt und Whiteboard,
//  iPad und iPhone: einfügen per Tipp, verschieben, Größe an den Griffen,
//  alle Bedienelemente der Leiste, Rückgängig und Wiederholen, darüber
//  schreiben, wieder öffnen. Geprüft wird an der Oberfläche und in der
//  Test-Ablage (`Formen/<Kennung>.json`).
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen), DialogSupport,
//  BoardTests (openNewBoard, boardFolder).
//

import XCTest

extension SchreibwerkUITests {
    /// Abgelegte Formen unter einem Ordner, die ältere zuerst.
    ///
    /// - Parameter folder: Ordner der Notiz oder Fläche.
    /// - Returns: Felder je Datei.
    private func storedShapes(in folder: URL) -> [[String: Any]] {
        let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
        var found: [[String: Any]] = []
        while let url = walker?.nextObject() as? URL {
            if url.deletingLastPathComponent().lastPathComponent == "Formen", let data = try? Data(contentsOf: url),
               let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                found.append(fields)
            }
        }
        return found.sorted { ($0["createdAt"] as? String ?? "") < ($1["createdAt"] as? String ?? "") }
    }

    /// Wählt im Menü „Einfügen“ › „Form“ einen Umriss.
    ///
    /// - Parameter outline: „Rechteck“ oder „Ellipse“; Untermenüs geben Kennungen nicht weiter.
    private func chooseShape(_ outline: String) {
        tap(app.buttons["editor.insert"])
        tap(app.buttons["Form"])
        tap(app.buttons[outline])
        XCTAssertTrue(app.staticTexts["symbol.hint"].waitForExistence(timeout: 8), "Ein Hinweis sagt, dass die App auf einen Tipp wartet")
        XCTAssertTrue(app.staticTexts["symbol.hint"].label.contains("Form"), app.staticTexts["symbol.hint"].label)
    }

    /// Bedient eine Form: einfügen, verschieben, Größe, Leiste, Rückgängig und Wiederholen.
    ///
    /// - Parameters:
    ///   - canvas: Zeichenfläche.
    ///   - folder: Ordner der Notiz oder Fläche in der Test-Ablage.
    private func checkShape(on canvas: XCUIElement, in folder: URL) {
        /// Wartet, bis die Ablage einer Bedingung genügt.
        ///
        /// - Parameters:
        ///   - message: Meldung bei Abweichung.
        ///   - check: Bedingung.
        func assertStored(_ message: String, line: UInt = #line, _ check: @escaping ([[String: Any]]) -> Bool) {
            XCTAssertTrue(waitUntil(timeout: 12) { check(self.storedShapes(in: folder)) }, "\(message): \(storedShapes(in: folder))", line: line)
        }
        /// Breite und Höhe einer abgelegten Form.
        ///
        /// - Parameter fields: Felder der Datei.
        /// - Returns: Größe.
        func size(_ fields: [String: Any]?) -> CGSize {
            let frame = fields?["frame"] as? [String: Double] ?? [:]
            return CGSize(width: frame["width"] ?? 0, height: frame["height"] ?? 0)
        }
        // Menü schließen, abbrechen: Es entsteht nichts.
        tap(app.buttons["editor.insert"])
        tap(app.buttons["Form"])
        dismissWithoutChoice(app.buttons["Rechteck"])
        chooseShape("Ellipse")
        tap(app.buttons["symbol.cancel"])
        XCTAssertTrue(app.staticTexts["symbol.hint"].waitForNonExistence(timeout: 8))
        XCTAssertFalse(element("element.shape").exists)

        // Ein Tipp bestimmt die Stelle; die Form ist gewählt.
        chooseShape("Rechteck")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).tap()
        let shape = element("element.shape")
        XCTAssertTrue(shape.waitForExistence(timeout: 8), "Die Form fehlt")
        XCTAssertTrue(element("shape.bar").waitForExistence(timeout: 8), "Die Leiste der Form fehlt")
        assertStored("Neue Form: 25 % Füllung, mittlere Linie") {
            $0.count == 1 && $0[0]["outline"] as? String == "rectangle" && $0[0]["fillOpacity"] as? Double == 0.25 && $0[0]["lineWidth"] as? Double == 3
        }
        shot("140-Form")

        // Größe: rechter Griff nur die Breite, Ecke beides. Verschieben an der Form selbst.
        let start = size(storedShapes(in: folder).first)
        drag(element("element.handle.right"), by: CGVector(dx: 40, dy: 0))
        assertStored("Der rechte Griff ändert nur die Breite") { size($0.first).width > start.width + 5 && abs(size($0.first).height - start.height) < 1 }
        let wide = size(storedShapes(in: folder).first)
        drag(element("element.handle.bottomRight"), by: CGVector(dx: 20, dy: 40))
        assertStored("Die Ecke ändert beides") { size($0.first).width > wide.width + 2 && size($0.first).height > wide.height + 5 }
        let before = shape.frame
        drag(shape, by: CGVector(dx: -30, dy: -40))
        XCTAssertTrue(waitUntil { shape.frame.midX < before.midX - 15 && shape.frame.midY < before.midY - 20 }, "Die Form folgt dem Finger")

        // Leiste: Füllung, Deckkraft, Linie, Stärke.
        tap(app.buttons["shape.fill"])
        tap(element("shape.fill.1"))
        XCTAssertTrue(element("shape.fill.1").waitForNonExistence(timeout: 8), "Nach der Wahl schließt sich das Fenster")
        tap(app.buttons["shape.opacity"])
        tap(app.buttons["100 %"])
        assertStored("Volle Deckkraft") { $0.first?["fillOpacity"] as? Double == 1 }
        tap(app.buttons["shape.opacity"])
        dismissWithoutChoice(app.buttons["50 %"])
        tap(app.buttons["shape.line"])
        tap(element("shape.line.2"))
        assertStored("Füllung und Linie haben verschiedene Farben") { $0.first?["lineHex"] as? String != $0.first?["fillHex"] as? String }
        tap(app.buttons["shape.width"])
        tap(app.buttons["Dick"])
        assertStored("Dicke Linie") { $0.first?["lineWidth"] as? Double == 6 }
        tap(app.buttons["shape.width"])
        dismissWithoutChoice(app.buttons["Dünn"])
        // Keine Linie; dann lässt sich die Füllung nicht auch noch entfernen.
        tap(app.buttons["shape.line"])
        tap(app.buttons["shape.line.none"])
        assertStored("Ohne Linie") { $0.first?["lineHex"] == nil }
        XCTAssertFalse(app.buttons["shape.width"].isEnabled, "Ohne Linie gibt es keine Stärke")
        tap(app.buttons["shape.fill"])
        XCTAssertTrue(app.buttons["shape.fill.none"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["shape.fill.none"].isEnabled, "Linie und Füllung können nicht beide fehlen")
        dismissWithoutChoice(app.buttons["shape.fill.none"])
        tap(app.buttons["shape.line"])
        tap(element("shape.line.2"))
        assertStored("Wieder mit Linie") { $0.first?["lineHex"] != nil }
        tap(app.buttons["shape.fill"])
        tap(app.buttons["shape.fill.none"])
        assertStored("Ohne Füllung") { $0.first?["fillHex"] == nil }
        tap(app.buttons["shape.line"])
        dismissWithoutChoice(app.buttons["shape.line.none"])

        // Duplizieren und Löschen, zurück und wieder vor.
        tap(app.buttons["shape.duplicate"])
        assertStored("Zwei Formen") { $0.count == 2 && $0[1]["fillHex"] == nil }
        tap(app.buttons["element.remove"])
        assertStored("Die Kopie ist gelöscht") { $0.count == 1 }
        tap(app.buttons["editor.undo"])
        assertStored("„Rückgängig“ bringt sie zurück") { $0.count == 2 }
        tap(app.buttons["editor.redo"])
        assertStored("„Wiederholen“ löscht sie wieder") { $0.count == 1 }
    }

    /// Zieht mit einem Finger an einem Element.
    ///
    /// Gezogen wird langsamer als mit `.slow`: Die Geste beginnt erst nach einem Stück Weg, und stockt der Simulator
    /// beim Ansetzen, geht bei schnellem Zug so viel Weg verloren, dass das Element nur die Hälfte mitgeht.
    ///
    /// - Parameters:
    ///   - target: Element.
    ///   - way: Weg in Punkt.
    private func drag(_ target: XCUIElement, by way: CGVector) {
        XCTAssertTrue(target.waitForExistence(timeout: 8), "Element fehlt: \(target)")
        let start = target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(way), withVelocity: XCUIGestureVelocity(100), thenHoldForDuration: 0.2)
    }

    /// Form auf dem Blatt; auf dem iPad schreibt der Stift darüber, ohne sie zu berühren. Danach geschlossen und wieder geöffnet.
    func testFilledShapeOnSheet() throws {
        let canvas = openNewNotebook("Formen")
        let folder = try XCTUnwrap(try noteFolders().first)
        checkShape(on: canvas, in: folder)
        if !isPhone {
            tap(app.buttons["pen.0"])
            XCTAssertTrue(element("shape.bar").waitForNonExistence(timeout: 8), "Mit dem Stift ist die Form nicht mehr gewählt")
            let before = element("element.shape").frame
            draw(on: canvas, (CGVector(dx: 0.35, dy: 0.42), CGVector(dx: 0.6, dy: 0.44)))
            assertStoredPageStrokes(1, page: 0, in: folder, "Über der Form wird geschrieben")
            XCTAssertEqual(element("element.shape").frame, before, "Schreiben bewegt die Form nicht")
            shot("141-Form-unter-Schrift")
        }
        leaveEditor()
        tap(app.buttons["note.Formen"])
        XCTAssertTrue(element("element.shape").waitForExistence(timeout: 15), "Nach dem Öffnen ist die Form wieder da")
    }

    /// Form auf dem Whiteboard.
    func testFilledShapeOnBoard() throws {
        let canvas = openNewBoard("Formen", background: "Blanko")
        checkShape(on: canvas, in: try boardFolder())
        leaveEditor()
        tap(app.buttons["note.Formen"])
        XCTAssertTrue(element("element.shape").waitForExistence(timeout: 15), "Nach dem Öffnen ist die Form wieder da")
    }
}
