//
//  HandTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.3, SW-54, SW-57, SW-59, SW-62)
//
//  Geändert: 25.12.2026 (v0.6.1: Zoomen und Blättern im Wechsel, SW-71, SW-70)
//
//  Zweck: Oberflächentests zu Finger und Leisten: Lage der Seitenleiste,
//  Blättern mit dem Finger (Blatt, vergrößertes Blatt, Auftragsliste,
//  letzte Seite; auch auf dem iPhone), Lupe durch Tippen setzen,
//  Auftragszeichen tippen und verschieben, Einstellung „Handballenschutz“;
//  seit 0.6.1 Zoomen und Blättern im Wechsel mit echten Gesten (SW-70,
//  SW-71).
//
//  Abgrenzung: Stift und Auflagefläche kennt der Simulator nicht; die
//  Regeln dazu prüfen TouchGuardTests (Kern) und HandGuardTests (App),
//  das Verhalten mit echter Hand die Prüfliste für echte Geräte.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen), DialogSupport,
//  UndoTests, SketchTests.
//

import XCTest

extension SchreibwerkUITests {
    /// Gezeigte Stelle der Seitenleiste, z. B. „2 / 3“ oder „Aufträge“.
    var pagePosition: String {
        element("page.indicator").value as? String ?? ""
    }

    /// Zieht mit einem Finger über den Bildschirm und lässt nach kurzem Ruhen los, ohne Schwung.
    ///
    /// - Parameters:
    ///   - target: Element, in dessen Mitte der Zug beginnt.
    ///   - way: Weg in Punkt.
    ///   - offset: Ort des Beginns als Anteil des Elements.
    func pull(_ target: XCUIElement, by way: CGVector, from offset: CGVector = CGVector(dx: 0.5, dy: 0.45)) {
        let start = target.coordinate(withNormalizedOffset: offset)
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(way), withVelocity: 400, thenHoldForDuration: 0.3)
    }

    /// Blättern mit dem Finger (SW-54): über den Rand gezogen, unter der Schwelle nicht, vergrößert nur vom Rand aus, am Ende
    /// keine neue Seite. Dazu die Lage der Seitenleiste (SW-62): auf dem iPad unter der Stiftleiste, auf dem iPhone unten.
    func testPageTurnWithFinger() throws {
        let canvas = openNewNotebook("Blättern")
        let folder = try XCTUnwrap(try noteFolders().first)
        let bar = element("page.bar"), window = app.windows.firstMatch.frame
        XCTAssertTrue(bar.waitForExistence(timeout: 8), "Seitenleiste fehlt")
        if isPhone {
            XCTAssertGreaterThan(bar.frame.minY, window.height * 0.8, "Auf dem iPhone bleibt die Seitenleiste unten")
        } else {
            let tools = app.buttons["tool.eraser"].frame
            XCTAssertGreaterThanOrEqual(bar.frame.minY, tools.maxY, "Die Seitenleiste liegt unter der Stiftleiste")
            XCTAssertLessThan(bar.frame.maxY, window.height * 0.25, "Die Seitenleiste liegt oben, fern der Hand")
            XCTAssertGreaterThanOrEqual(element("editor.sheet").frame.minY, bar.frame.maxY - 1, "Das Blatt beginnt unter der Seitenleiste")
        }
        tap(app.buttons["page.add"])
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitUntil { self.pagePosition == "3 / 3" }, "Drei Seiten: \(pagePosition)")

        if !isPhone {
            // Solange der Finger zeichnet, blättert er nicht.
            pull(canvas, by: CGVector(dx: 260, dy: 0))
            assertStoredPageStrokes(1, page: 2, in: folder, "Der Finger zeichnet")
            XCTAssertEqual(pagePosition, "3 / 3")
            tap(app.buttons["editor.undo"])
            tap(app.buttons["tool.finger"])
        }

        // Am Ende entsteht keine neue Seite.
        pull(canvas, by: CGVector(dx: -200, dy: 0), from: CGVector(dx: 0.8, dy: 0.45))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(pagePosition, "3 / 3", "Hinter der letzten Seite kommt nichts")

        // Unter der Schwelle federt das Blatt zurück; darüber wird geblättert.
        pull(canvas, by: CGVector(dx: 70, dy: 0))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(pagePosition, "3 / 3", "Unter der Schwelle wird nicht geblättert")
        pull(canvas, by: CGVector(dx: 160, dy: 0))
        XCTAssertTrue(waitUntil { self.pagePosition == "2 / 3" }, "Nach rechts gezogen kommt die vorige Seite: \(pagePosition)")
        pull(canvas, by: CGVector(dx: -160, dy: 0), from: CGVector(dx: 0.7, dy: 0.45))
        XCTAssertTrue(waitUntil { self.pagePosition == "3 / 3" }, "Nach links gezogen kommt die nächste Seite: \(pagePosition)")
        pull(canvas, by: CGVector(dx: 160, dy: 0))
        XCTAssertTrue(waitUntil { self.pagePosition == "2 / 3" })
        // Überwiegend senkrecht gezogen rollt nur.
        pull(canvas, by: CGVector(dx: 110, dy: -200))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(pagePosition, "2 / 3", "Überwiegend senkrecht gezogen wird nicht geblättert")

        // Vergrößert: aus der Mitte rollt der Finger nur; liegt das Blatt am Rand, blättert er.
        let fitted = element("editor.sheet").frame.width
        // Der Simulator führt die beiden Finger je nach Gerät nur wenige Punkt auseinander: aufziehen, bis es reicht.
        for _ in 0..<6 where element("editor.sheet").frame.width < fitted * 1.5 {
            canvas.pinch(withScale: 6, velocity: 6)
            Thread.sleep(forTimeInterval: 1)
        }
        XCTAssertTrue(waitUntil { self.element("editor.sheet").frame.width >= fitted * 1.5 }, "Aufziehen mit zwei Fingern vergrößert das Blatt: \(fitted) → \(element("editor.sheet").frame.width)")
        pull(canvas, by: CGVector(dx: 60, dy: 0), from: CGVector(dx: 0.4, dy: 0.45))
        let sheet = element("editor.sheet")
        let middle = sheet.frame
        pull(canvas, by: CGVector(dx: 150, dy: 0), from: CGVector(dx: 0.3, dy: 0.45))
        Thread.sleep(forTimeInterval: 1)
        if middle.minX < window.minX - 160 {
            XCTAssertEqual(pagePosition, "2 / 3", "Aus der Mitte eines vergrößerten Blatts wird nicht geblättert")
        }
        // Unter der Schwelle ziehen, bis das Blatt am Rand zur Ruhe kommt.
        for _ in 0..<12 where pagePosition == "2 / 3" {
            let last = sheet.frame.minX
            pull(canvas, by: CGVector(dx: 80, dy: 0), from: CGVector(dx: 0.3, dy: 0.45))
            Thread.sleep(forTimeInterval: 0.6)
            if abs(sheet.frame.minX - last) < 0.5 {
                break
            }
        }
        XCTAssertEqual(pagePosition, "2 / 3")
        pull(canvas, by: CGVector(dx: 160, dy: 0), from: CGVector(dx: 0.3, dy: 0.45))
        XCTAssertTrue(waitUntil { self.pagePosition == "1 / 3" }, "Vom Rand eines vergrößerten Blatts wird geblättert: \(pagePosition)")
        shot("120-Blaettern-Seitenleiste-oben")
    }

    /// Zoomen und Blättern im Wechsel mit echten Gesten (SW-70, SW-71): Der Zoom bleibt nach jeder Geste stehen, und nach dem
    /// Zoomen blättert der Finger in beide Richtungen – auch wenn das Blatt nicht mehr genau eingepasst ist.
    func testZoomAndPageTurnInTurns() throws {
        let canvas = openNewNotebook("Zoomen")
        let sheet = element("editor.sheet")
        tap(app.buttons["page.add"])
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitUntil { self.pagePosition == "3 / 3" }, "Drei Seiten: \(pagePosition)")
        if !isPhone {
            tap(app.buttons["tool.finger"])
        }
        let window = app.windows.firstMatch.frame
        // Das Zusammenziehen lässt sich auf dem iPad nur erzeugen, wenn die Fläche breiter als hoch ist: XCUITest setzt die
        // Finger dafür an die Enden der kürzeren Seite. Im Hochformat sind das die Bildschirmränder, und die Geste kommt
        // nicht an – auch nicht mit v0.6 (`testResumeBoard` im Hochformat, 25.12.2026). Dort wird vom Rand des vergrößerten
        // Blatts aus geblättert; die neue Seite erscheint eingepasst.
        let canPinchIn = isPhone || canvas.frame.width > canvas.frame.height
        for round in 1...6 {
            // Aufziehen: Das Blatt wird größer und bleibt es.
            let before = sheet.frame.width
            for _ in 0..<4 where sheet.frame.width < before * 1.15 {
                canvas.pinch(withScale: 3, velocity: 3)
                Thread.sleep(forTimeInterval: 0.8)
            }
            let grown = sheet.frame.width
            XCTAssertGreaterThan(grown, before * 1.15, "Runde \(round): Aufziehen vergrößert das Blatt")
            Thread.sleep(forTimeInterval: 1)
            XCTAssertEqual(sheet.frame.width, grown, accuracy: 1, "Runde \(round): Der Zoom springt nicht zurück")
            guard canPinchIn else {
                // Vergrößert: erst unter der Schwelle an den Rand, dann darüber hinaus – in beide Richtungen.
                rest(sheet, on: canvas, pulling: 80)
                XCTAssertEqual(pagePosition, "3 / 3", "Runde \(round): Unter der Schwelle wird nicht geblättert")
                pull(canvas, by: CGVector(dx: 170, dy: 60), from: CGVector(dx: 0.3, dy: 0.45))
                XCTAssertTrue(waitUntil { self.pagePosition == "2 / 3" }, "Runde \(round): zurückblättern vom Rand des vergrößerten Blatts: \(pagePosition)")
                rest(sheet, on: canvas, pulling: -80)
                XCTAssertEqual(pagePosition, "2 / 3", "Runde \(round): Unter der Schwelle wird nicht geblättert")
                pull(canvas, by: CGVector(dx: -170, dy: 60), from: CGVector(dx: 0.7, dy: 0.45))
                XCTAssertTrue(waitUntil { self.pagePosition == "3 / 3" }, "Runde \(round): vorblättern nach dem Zoomen: \(pagePosition)")
                continue
            }
            // Zuziehen, bis beide Ränder des Blatts im Bild liegen: kleiner und bleibt es.
            for _ in 0..<6 where sheet.frame.width > window.width - 30 {
                canvas.pinch(withScale: 0.6, velocity: -1.5)
                Thread.sleep(forTimeInterval: 0.8)
            }
            let shrunk = sheet.frame.width
            XCTAssertLessThan(shrunk, grown - 10, "Runde \(round): Zuziehen verkleinert das Blatt (Fenster \(window), Fläche \(canvas.frame))")
            Thread.sleep(forTimeInterval: 1)
            XCTAssertEqual(sheet.frame.width, shrunk, accuracy: 1, "Runde \(round): Der Zoom springt nicht zurück")
            // Blättern in beide Richtungen, der Zug leicht im Bogen.
            pull(canvas, by: CGVector(dx: 170, dy: 60))
            XCTAssertTrue(waitUntil { self.pagePosition == "2 / 3" }, "Runde \(round): zurückblättern nach dem Zoomen: \(pagePosition)")
            pull(canvas, by: CGVector(dx: -170, dy: 60), from: CGVector(dx: 0.7, dy: 0.45))
            XCTAssertTrue(waitUntil { self.pagePosition == "3 / 3" }, "Runde \(round): vorblättern nach dem Zoomen: \(pagePosition)")
        }
    }

    /// Zieht ein vergrößertes Blatt in kleinen Zügen unter der Schwelle des Blätterns, bis es an seinem Rand zur Ruhe kommt.
    ///
    /// - Parameters:
    ///   - sheet: Blatt.
    ///   - canvas: Zeichenfläche, auf der gezogen wird.
    ///   - way: waagerechter Weg je Zug in Punkt; positiv zieht nach rechts (zum linken Rand des Blatts).
    func rest(_ sheet: XCUIElement, on canvas: XCUIElement, pulling way: CGFloat) {
        for _ in 0..<12 {
            let last = sheet.frame.minX
            pull(canvas, by: CGVector(dx: way, dy: 0), from: CGVector(dx: way > 0 ? 0.3 : 0.7, dy: 0.45))
            Thread.sleep(forTimeInterval: 0.6)
            if abs(sheet.frame.minX - last) < 0.5 {
                return
            }
        }
    }

    /// Prüft die Zahl der Striche einer bestimmten Seite in der Ablage.
    ///
    /// - Parameters:
    ///   - count: erwartete Zahl.
    ///   - page: Position der Seite ab 0.
    ///   - folder: Ordner der Notiz.
    ///   - message: Meldung bei Abweichung.
    ///   - line: Zeile des Aufrufers.
    func assertStoredPageStrokes(_ count: Int, page: Int, in folder: URL, _ message: String, line: UInt = #line) {
        let isReached = waitUntil(timeout: 8) {
            let counts = self.storedStrokeCounts(in: folder)
            return counts.indices.contains(page) && counts[page] == count
        }
        XCTAssertTrue(isReached, "\(message): \(storedStrokeCounts(in: folder))", line: line)
    }

    /// Auftragszeichen bei eingeschaltetem Fingerzeichnen (SW-59): Das Ziehen gewinnt immer gegen die Zeichengesten von PencilKit.
    ///
    /// Wer gewann, entschied sich einst zufällig bei jedem Start der App; deshalb mehrere Neustarts. Nur auf dem iPad: Auf dem
    /// iPhone zeichnet der Finger nicht.
    func testSignWinsOverDrawing() throws {
        try XCTSkipIf(isPhone, "Auf dem iPhone zeichnet der Finger nicht")
        let canvas = openNewNotebook("Vorrang")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).press(forDuration: 1.0)
        tap(app.buttons["ring.assignment"])
        type("Anrufen", into: "assignment.note")
        finishAssignment()
        let sign = element("assignment.sign.1")
        let folder = try XCTUnwrap(try noteFolders().first)
        for round in 0..<6 {
            if round > 0 {
                restartKeeping()
            }
            XCTAssertTrue(sign.waitForExistence(timeout: 20), "Zeichen des Auftrags fehlt")
            for way in [CGFloat(100), -100] {
                let before = sign.frame.midY
                pull(sign, by: CGVector(dx: 40, dy: way), from: CGVector(dx: 0.5, dy: 0.5))
                XCTAssertTrue(waitUntil { abs(sign.frame.midY - before - way) < 14 }, "Start \(round): Das Zeichen folgt dem Finger: \(before) → \(sign.frame.midY)")
            }
        }
        XCTAssertEqual(storedStrokeCounts(in: folder).first ?? 0, 0, "Am Zeichen entsteht kein Strich")
    }

    /// Auftragsliste (SW-54): Vor Seite 1 liegt die Liste; auch dorthin und zurück wird mit dem Finger geblättert.
    /// Dazu das Auftragszeichen (SW-59): tippen öffnet das Fenster, ziehen verschiebt es nur in der Höhe.
    func testAssignmentWithFinger() throws {
        let canvas = openNewNotebook("Zeichen")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).press(forDuration: 1.0)
        tap(app.buttons["ring.assignment"])
        type("Anrufen", into: "assignment.note")
        finishAssignment()
        let sign = element("assignment.sign.1")
        XCTAssertTrue(sign.waitForExistence(timeout: 8), "Zeichen des Auftrags fehlt")
        let folder = try XCTUnwrap(try noteFolders().first)

        // Mit eingeschaltetem Fingerzeichnen (iPad) wie ohne: Tippen öffnet, Ziehen verschiebt, es entsteht kein Strich.
        for round in 0..<(isPhone ? 1 : 2) {
            if round == 1 {
                tap(app.buttons["tool.finger"])
            }
            sign.tap()
            XCTAssertTrue(app.buttons["assignment.cancel"].waitForExistence(timeout: 8), "Ein Tipp mit dem Finger öffnet das Fenster")
            tap(app.buttons["assignment.cancel"])
            XCTAssertTrue(app.buttons["assignment.cancel"].waitForNonExistence(timeout: 8))
            let before = sign.frame, sheet = element("editor.sheet").frame
            pull(sign, by: CGVector(dx: 60, dy: 120), from: CGVector(dx: 0.5, dy: 0.5))
            XCTAssertTrue(waitUntil { abs(sign.frame.midY - before.midY - 120) < 14 }, "Das Zeichen folgt dem Finger: \(before) → \(sign.frame)")
            XCTAssertEqual(sign.frame.midX, before.midX, accuracy: 2, "Waagerecht bewegt es sich nicht")
            XCTAssertEqual(element("editor.sheet").frame.minY, sheet.minY, accuracy: 2, "Das Blatt rollt dabei nicht")
            XCTAssertFalse(app.buttons["assignment.cancel"].exists, "Ziehen öffnet das Fenster nicht")
        }
        XCTAssertEqual(storedStrokeCounts(in: folder).first ?? 0, 0, "Am Zeichen entsteht kein Strich")
        shot("121-Auftragszeichen-verschoben")
        // Über den oberen Rand hinaus gezogen bleibt es auf dem Blatt.
        pull(sign, by: CGVector(dx: 0, dy: -900), from: CGVector(dx: 0.5, dy: 0.5))
        XCTAssertTrue(waitUntil { sign.frame.minY >= element("editor.sheet").frame.minY - 2 }, "Das Zeichen bleibt auf dem Blatt")

        // Vor Seite 1 liegt die Auftragsliste.
        pull(canvas, by: CGVector(dx: 160, dy: 0))
        let list = element("list.page")
        XCTAssertTrue(list.waitForExistence(timeout: 8), "Vor Seite 1 liegt die Auftragsliste")
        XCTAssertTrue(waitUntil { self.pagePosition == "Aufträge" })
        pull(list, by: CGVector(dx: 160, dy: 0), from: CGVector(dx: 0.4, dy: 0.7))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(pagePosition, "Aufträge", "Vor der Liste kommt nichts")
        pull(list, by: CGVector(dx: -160, dy: 0), from: CGVector(dx: 0.7, dy: 0.7))
        XCTAssertTrue(waitUntil { self.pagePosition == "1 / 1" }, "Von der Liste geht es zurück auf Seite 1: \(pagePosition)")
    }

    /// Lupe (SW-57): Ein Fingertipp auf das Blatt setzt das Fenster mit seiner Mitte dorthin; das Blatt bewegt sich nicht.
    /// Zeichnet der Finger, setzt er einen Punkt und die Lupe bleibt stehen.
    ///
    /// Nur auf dem iPad; auf dem iPhone gibt es die Lupe nicht.
    func testLensByTap() throws {
        try XCTSkipIf(isPhone, "Die Lupenleiste gibt es nur auf dem iPad")
        _ = openNewNotebook("Zielen")
        let folder = try XCTUnwrap(try noteFolders().first)
        tap(app.buttons["editor.lens"])
        let frame = element("lens.frame"), sheet = element("editor.sheet")
        XCTAssertTrue(frame.waitForExistence(timeout: 8), "Rahmen fehlt")
        let origin = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
        let strip = element("lens.strip").frame
        let handle = frame.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1)).withOffset(CGVector(dx: -6, dy: -6))
        handle.press(forDuration: 0.2, thenDragTo: handle.withOffset(CGVector(dx: -frame.frame.width / 2, dy: -30)))
        Thread.sleep(forTimeInterval: 0.6)

        var before = frame.frame
        let spot = CGVector(dx: before.maxX + 120, dy: min(before.maxY + 90, strip.minY - 80))
        origin.withOffset(spot).tap()
        assertStoredStrokes(1, in: folder, "Zeichnet der Finger, setzt er einen Punkt")
        XCTAssertEqual(frame.frame.midX, before.midX, accuracy: 2)
        tap(app.buttons["editor.undo"])
        tap(app.buttons["tool.finger"])

        before = frame.frame
        let page = sheet.frame
        origin.withOffset(spot).tap()
        XCTAssertTrue(
            waitUntil { abs(frame.frame.midX - spot.dx) < 6 && abs(frame.frame.midY - spot.dy) < 6 },
            "Die Lupe steht mit ihrer Mitte an der getippten Stelle \(spot): \(frame.frame)"
        )
        XCTAssertEqual(frame.frame.width, before.width, accuracy: 2, "Die Größe bleibt")
        XCTAssertEqual(sheet.frame.minY, page.minY, accuracy: 2, "Das Blatt bewegt sich nicht")
        // Ein Tipp im Fenster ändert nichts.
        let placed = frame.frame
        origin.withOffset(CGVector(dx: placed.midX + 30, dy: placed.midY)).tap()
        Thread.sleep(forTimeInterval: 0.8)
        XCTAssertEqual(frame.frame.midX, placed.midX, accuracy: 2, "Im Fenster bewirkt ein Tipp nichts")
        // Am Blattrand bleibt das Fenster auf dem Blatt.
        origin.withOffset(CGVector(dx: page.minX + 8, dy: placed.midY)).tap()
        XCTAssertTrue(waitUntil { abs(frame.frame.minX - page.minX) < 6 }, "Am Rand bleibt das Fenster auf dem Blatt: \(frame.frame), Blatt \(page)")
        shot("122-Lupe-gesetzt")
    }

    /// Einstellung „Handballenschutz“: ab Werk „Normal“, wählbar, bleibt stehen.
    ///
    /// Nur auf dem iPad; auf dem iPhone gibt es keinen Stift.
    func testPalmProtectionSetting() throws {
        try XCTSkipIf(isPhone, "Den Handballenschutz gibt es nur auf dem iPad")
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        showSidebar()
        tap(app.buttons["settings.open"])
        revealInSettings("pencil.palm")
        XCTAssertTrue(element("pencil.palm").waitForExistence(timeout: 8), "Die Einstellung fehlt")
        XCTAssertTrue(pickerShows("Normal", in: "pencil.palm"), "Ab Werk gilt „Normal“")
        for level in ["Stark", "Aus", "Normal", "Stark"] {
            choosePickerValue(level, in: "pencil.palm")
            XCTAssertTrue(pickerShows(level, in: "pencil.palm"), "\(level) gilt nicht")
        }
        shot("123-Handballenschutz")
        tap(app.buttons["settings.done"])
        tap(app.buttons["settings.open"])
        XCTAssertTrue(pickerShows("Stark", in: "pencil.palm"), "Die Wahl bleibt stehen")
    }
}
