//
//  ToolbarTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.3)
//
//  Zweck: Oberflächentests zu den Befunden aus dem Test von Version 0.3,
//  die Stiftleiste und Blatt betreffen:
//  - SW-21, SW-30: Reihenfolge der Stiftleiste; was bei Platzmangel von
//    rechts verschwindet, steht im Menü „Mehr“ und wirkt dort genauso.
//  - SW-29: Halten und Verschieben ändert die Reihenfolge der Stifte.
//  - SW-90 (v0.7): Ein Tipp mit rutschender Spitze wählt den Stift.
//  - SW-31: Die Leisten zählen als Rand der Anzeige – das Blatt liegt nach
//    dem Öffnen und nach neuem Einpassen sichtbar darunter und lässt sich
//    oben wie unten ganz hervorschieben.
//
//  Die Stiftleiste gibt es nur auf dem iPad; SW-31 läuft auch auf dem
//  iPhone (dort gegen Navigationsleiste und Seitenleiste). Der Prüflauf
//  nutzt ein 13-Zoll-iPad, auf dem die Leiste immer Platz hat; das Menü
//  „Mehr“ belegt der Test deshalb mit dem Startargument
//  `-UITestToolbarWidth`. Auf einem 11-Zoll-iPad laufen dieselben Tests
//  zusätzlich von Hand (siehe Entwicklungsdokumentation).
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen), DialogSupport.
//

import XCTest

extension SchreibwerkUITests {
    /// Knöpfe der Stiftleiste hinter den Stiften in ihrer Reihenfolge.
    private var barItems: [String] {
        ["editor.lens", "tool.eraser", "tool.lasso", "tool.elements", "tool.shapes", "tool.finger", "tool.ruler", "tool.ring"]
    }

    /// Anzahl der Stifte in der Leiste.
    private var penCount: Int {
        app.buttons.matching(NSPredicate(format: "identifier MATCHES 'pen\\\\.[0-9]+'")).count
    }

    /// Breite, die die Stiftleiste mit den genannten Knöpfen braucht – dieselbe Rechnung wie im Kern.
    ///
    /// - Parameters:
    ///   - pens: Anzahl der Stifte.
    ///   - items: Knöpfe hinter den Stiften.
    ///   - groups: Anzahl der Gruppen, aus denen sie stammen.
    /// - Returns: Breite in Punkt.
    private func barWidth(pens: Int, items: Int, groups: Int) -> Int {
        let buttons = pens + 1 + items
        return buttons * 40 + groups * 9 + (buttons + groups - 1) * 4 + 48
    }

    /// Startet die App neu und begrenzt die Rechnung der Stiftleiste auf eine Breite.
    ///
    /// - Parameter width: Breite in Punkt.
    private func relaunch(toolbarWidth width: Int) {
        app.terminate()
        if let index = app.launchArguments.firstIndex(of: "-UITestToolbarWidth") {
            app.launchArguments.removeSubrange(index...(index + 1))
        }
        app.launchArguments += ["-UITestToolbarWidth", String(width)]
        app.launch()
    }

    /// Öffnet das Menü „Mehr“ des Editors und wartet auf einen Eintrag.
    ///
    /// - Parameter identifier: Kennung des Eintrags.
    /// - Returns: Eintrag im offenen Menü.
    private func moreEntry(_ identifier: String) -> XCUIElement {
        tap(app.buttons["editor.more"])
        let entry = app.buttons[identifier]
        XCTAssertTrue(entry.waitForExistence(timeout: 5), "\(identifier) fehlt im Menü „Mehr“")
        return entry
    }

    /// Bedient die Einträge der Stiftleiste im Menü „Mehr“ – das Menü ist offen, „Lasso“ wurde eben getippt.
    ///
    /// Jeder Eintrag wirkt wie der Knopf der Leiste: einschalten, Haken, wieder ausschalten.
    ///
    /// - Parameter ringEntry: Kennung eines Knopfs der runden Stiftpalette, an dem sie zu erkennen ist.
    private func useOverflowEntries(ringEntry: String) {
        let selectedPen = app.buttons.matching(NSPredicate(format: "identifier MATCHES 'pen\\\\.[0-9]+' AND selected == true"))
        XCTAssertTrue(waitUntil { selectedPen.count == 0 }, "Mit dem Lasso ist kein Stift mehr gewählt")
        XCTAssertTrue(moreEntry("tool.lasso").isSelected, "Das gewählte Werkzeug trägt im Menü den Haken")
        app.buttons["tool.elements"].tap()
        XCTAssertTrue(moreEntry("tool.elements").isSelected)
        XCTAssertFalse(app.buttons["tool.lasso"].isSelected)
        app.buttons["tool.elements"].tap()
        XCTAssertTrue(waitUntil { selectedPen.count == 1 }, "Ein zweites Mal gewählt, gilt wieder der Stift")
        for identifier in ["tool.shapes", "tool.finger", "tool.ruler"] {
            let before = moreEntry(identifier).isSelected
            app.buttons[identifier].tap()
            XCTAssertNotEqual(moreEntry(identifier).isSelected, before, "\(identifier) schaltet um")
            app.buttons[identifier].tap()
            XCTAssertEqual(moreEntry(identifier).isSelected, before, "\(identifier) schaltet zurück")
            dismissWithoutChoice(app.buttons[identifier])
        }
        moreEntry("tool.ring").tap()
        XCTAssertTrue(app.buttons[ringEntry].waitForExistence(timeout: 8), "Der Eintrag öffnet die Stiftpalette")
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons[ringEntry].waitForNonExistence(timeout: 8))
    }

    /// SW-21, SW-30 auf dem Whiteboard: Auch dort steht im Menü „Mehr“, was in der Stiftleiste keinen Platz hat.
    func testToolbarOverflowOnBoard() throws {
        guard !isPhone else {
            throw XCTSkip("Die Stiftleiste gibt es nur auf dem iPad")
        }
        _ = openNewBoard("Leiste W")
        XCTAssertTrue(app.buttons["tool.ring"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["editor.lens"].exists, "Auf dem Whiteboard gibt es keine Lupenleiste")
        var previous = app.buttons["pen.add"]
        for identifier in barItems.dropFirst() {
            let button = app.buttons[identifier]
            XCTAssertTrue(button.exists, "\(identifier) fehlt in der Leiste")
            XCTAssertTrue(previous.frame.maxX <= button.frame.minX + 1, "\(identifier) steht an der falschen Stelle")
            previous = button
        }
        let pens = penCount
        relaunch(toolbarWidth: barWidth(pens: pens, items: 1, groups: 1))
        _ = openNewBoard("Leiste W2")
        XCTAssertTrue(app.buttons["tool.eraser"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["tool.lasso"].exists)
        moreEntry("tool.lasso").tap()
        useOverflowEntries(ringEntry: "ring.undo")
        XCTAssertFalse(moreEntry("tool.lasso").isSelected)
        XCTAssertFalse(app.buttons["editor.lens"].exists, "Auch im Menü steht auf dem Whiteboard keine Lupe")
        dismissWithoutChoice(app.buttons["tool.lasso"])
    }

    /// SW-21, SW-30: Reihenfolge der Leiste, Kürzen von rechts, Menü „Mehr“ in derselben Reihenfolge und mit derselben Wirkung.
    func testToolbarOrderAndOverflow() throws {
        var canvas = openNewNotebook("Leiste")
        guard !isPhone else {
            XCTAssertFalse(app.buttons["tool.eraser"].exists, "auf dem iPhone gibt es keine Stiftleiste")
            throw XCTSkip("Die Stiftleiste gibt es nur auf dem iPad")
        }
        // Volle Breite: alles in der Leiste, in der verlangten Reihenfolge.
        var previous = app.buttons["pen.add"]
        XCTAssertTrue(previous.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["pen.0"].frame.maxX <= previous.frame.minX + 1, "Stifte, dann „+“")
        for identifier in barItems {
            let button = app.buttons[identifier]
            XCTAssertTrue(button.exists, "\(identifier) fehlt in der Leiste")
            XCTAssertTrue(previous.frame.maxX <= button.frame.minX + 1, "\(identifier) steht an der falschen Stelle")
            XCTAssertEqual(button.frame.midY, previous.frame.midY, accuracy: 2)
            previous = button
        }
        shot("70-Stiftleiste-Reihenfolge")
        let pens = penCount
        XCTAssertGreaterThan(pens, 0)

        // Eine Stufe zu schmal: Nur die Schnellauswahl geht ins Menü.
        relaunch(toolbarWidth: barWidth(pens: pens, items: 8, groups: 3) - 1)
        canvas = openNewNotebook("Leiste 2")
        XCTAssertTrue(app.buttons["tool.ruler"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["tool.ring"].exists, "zuerst verschwindet die Schnellauswahl")
        moreEntry("tool.ring").tap()
        XCTAssertTrue(app.buttons["ring.assignment"].waitForExistence(timeout: 8), "Der Eintrag öffnet die Stiftpalette")
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["ring.assignment"].waitForNonExistence(timeout: 8))

        // So schmal, dass nur Stifte, „+“, Lupe und Radierer bleiben.
        relaunch(toolbarWidth: barWidth(pens: pens, items: 2, groups: 1))
        canvas = openNewNotebook("Leiste 3")
        let lens = app.buttons["editor.lens"], eraser = app.buttons["tool.eraser"]
        XCTAssertTrue(eraser.waitForExistence(timeout: 8))
        XCTAssertTrue(lens.exists, "Die Lupe bleibt in der Leiste")
        XCTAssertTrue(lens.frame.maxX <= eraser.frame.minX + 1, "Lupe direkt vor dem Radierer")
        let gone = ["tool.lasso", "tool.elements", "tool.shapes", "tool.finger", "tool.ruler", "tool.ring"]
        for identifier in gone {
            XCTAssertFalse(app.buttons[identifier].exists, "\(identifier) hat keinen Platz mehr")
        }
        // Im Menü stehen sie in der Reihenfolge der Leiste.
        _ = moreEntry("tool.lasso")
        var lastY = -CGFloat.greatestFiniteMagnitude
        for identifier in gone {
            let entry = app.buttons[identifier]
            XCTAssertTrue(entry.exists, "\(identifier) fehlt im Menü „Mehr“")
            XCTAssertGreaterThan(entry.frame.minY, lastY, "\(identifier) steht im Menü an der falschen Stelle")
            lastY = entry.frame.minY
        }
        XCTAssertFalse(app.buttons.matching(identifier: "editor.lens").count > 1, "Die Lupe steht nicht doppelt")
        shot("71-Stiftleiste-Mehr")
        app.buttons["tool.lasso"].tap()
        useOverflowEntries(ringEntry: "ring.assignment")

        // Noch schmaler: Zuletzt geht die Lupe ins Menü und bleibt dort hervorgehoben, solange sie an ist.
        relaunch(toolbarWidth: barWidth(pens: pens, items: 2, groups: 1) - 1)
        canvas = openNewNotebook("Leiste 4")
        XCTAssertTrue(app.buttons["tool.eraser"].waitForExistence(timeout: 8), "Der Radierer bleibt immer")
        XCTAssertFalse(app.buttons["editor.lens"].exists)
        let entry = moreEntry("editor.lens")
        XCTAssertTrue(entry.frame.minY < app.buttons["tool.lasso"].frame.minY, "Die Lupe steht im Menü vor dem Lasso")
        XCTAssertFalse(entry.isSelected)
        entry.tap()
        XCTAssertTrue(element("lens.strip").waitForExistence(timeout: 8), "Der Eintrag schaltet die Lupe ein")
        XCTAssertTrue(moreEntry("editor.lens").isSelected, "Die Lupe bleibt hervorgehoben, solange sie an ist")
        app.buttons["editor.lens"].tap()
        XCTAssertTrue(element("lens.strip").waitForNonExistence(timeout: 8))
        _ = canvas
    }

    /// SW-29: Halten und Verschieben ändert die Reihenfolge der Stifte; sie gilt je Gerät und in der runden Stiftpalette.
    func testPenReorder() throws {
        _ = openNewNotebook("Stifte")
        guard !isPhone else {
            throw XCTSkip("Die Stiftleiste gibt es nur auf dem iPad")
        }
        XCTAssertTrue(app.buttons["pen.0"].waitForExistence(timeout: 8))
        // Drei unterscheidbare Stifte am Anfang sind nicht sicher: Arten hinzufügen, bis es mindestens vier gibt.
        let kinds = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'pen.add.'"))
        var added = 0
        while penCount < 4 {
            tap(app.buttons["pen.add"])
            XCTAssertTrue(kinds.firstMatch.waitForExistence(timeout: 5))
            kinds.element(boundBy: added + 3).tap()
            XCTAssertTrue(kinds.firstMatch.waitForNonExistence(timeout: 5))
            added += 1
        }
        let count = penCount
        let labels: () -> [String] = { (0..<count).map { self.app.buttons["pen.\($0)"].label } }
        let start = labels()

        // Kurzer Tipp: wählt den Stift – auch aus einem anderen Werkzeug heraus; ein Tipp auf den gewählten öffnet seine Einstellungen.
        tap(app.buttons["pen.2"])
        XCTAssertTrue(waitUntil { self.app.buttons["pen.2"].isSelected }, "Ein kurzer Tipp wählt den Stift")
        tap(app.buttons["tool.eraser"])
        XCTAssertTrue(waitUntil { !self.app.buttons["pen.2"].isSelected })
        tap(app.buttons["pen.0"])
        XCTAssertTrue(waitUntil { self.app.buttons["pen.0"].isSelected }, "Ein kurzer Tipp wählt den Stift aus dem Radierer heraus")
        XCTAssertFalse(app.buttons["pen.editor.remove"].exists, "Der erste Tipp öffnet die Einstellungen nicht")
        tap(app.buttons["pen.0"])
        XCTAssertTrue(app.buttons["pen.editor.remove"].waitForExistence(timeout: 8), "Ein Tipp auf den gewählten Stift öffnet seine Einstellungen")
        dismissWithoutChoice(app.buttons["pen.editor.remove"])
        XCTAssertEqual(labels(), start)

        // Langer Druck ohne Bewegung: wie bisher wird der Stift gewählt, die Reihenfolge bleibt.
        app.buttons["pen.1"].press(forDuration: 0.9)
        XCTAssertTrue(waitUntil { self.app.buttons["pen.1"].isSelected }, "Ein langer Druck ohne Bewegung wählt den Stift")
        XCTAssertEqual(labels(), start)
        if app.buttons["pen.editor.remove"].exists {
            dismissWithoutChoice(app.buttons["pen.editor.remove"])
        }

        // Halten und nach rechts schieben: Der erste Stift wandert auf Platz 3, die anderen weichen aus.
        app.buttons["pen.0"].press(forDuration: 0.9, thenDragTo: app.buttons["pen.2"])
        var expected = start
        expected.insert(expected.remove(at: 0), at: 2)
        XCTAssertTrue(waitUntil { labels() == expected }, "Reihenfolge nach dem Verschieben: \(labels()) statt \(expected)")
        shot("72-Stifte-umgeordnet")
        // Und zurück nach links.
        app.buttons["pen.2"].press(forDuration: 0.9, thenDragTo: app.buttons["pen.1"])
        expected.insert(expected.remove(at: 2), at: 1)
        XCTAssertTrue(waitUntil { labels() == expected }, "Reihenfolge nach dem Zurückschieben: \(labels()) statt \(expected)")

        // Die runde Stiftpalette zeigt dieselbe Reihenfolge.
        tap(app.buttons["tool.ring"])
        XCTAssertTrue(app.buttons["ring.pen.0"].waitForExistence(timeout: 8))
        XCTAssertEqual((0..<count).map { app.buttons["ring.pen.\($0)"].label }, expected)
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["ring.pen.0"].waitForNonExistence(timeout: 8))

        // Sie gilt je Gerät: Nach dem Schließen und Öffnen steht sie noch.
        leaveEditor()
        tap(app.buttons["note.Stifte"])
        XCTAssertTrue(app.buttons["pen.0"].waitForExistence(timeout: 10))
        XCTAssertEqual(labels(), expected)
    }

    /// SW-90: Ein Tipp wählt einen Stift auch dann, wenn die Spitze beim Tippen einige Punkt rutscht und etwas länger aufliegt.
    ///
    /// Der Simulator kennt keinen Stift; der Finger rutscht hier so, wie es eine Stiftspitze tut.
    func testPenTapWithSlippingTip() throws {
        _ = openNewNotebook("Rutschen")
        guard !isPhone else {
            throw XCTSkip("Die Stiftleiste gibt es nur auf dem iPad")
        }
        XCTAssertTrue(app.buttons["pen.0"].waitForExistence(timeout: 8))
        // Mit vielen Stiften ist die Reihe breiter als die Leiste und lässt sich rollen: So gingen Tipps verloren.
        while penCount < 12, app.buttons["pen.add"].isEnabled {
            let before = penCount
            tap(app.buttons["pen.add"])
            tap(app.buttons["pen.add.crayon"])
            XCTAssertTrue(waitUntil { self.penCount > before })
        }
        let labels = (0..<penCount).map { app.buttons["pen.\($0)"].label }
        var missed: [String] = []
        for round in 0..<15 {
            let pen = app.buttons["pen.\((round + 1) % 3)"]
            // Bis gut eine drittel Knopfbreite; mit 0,3 Sekunden Ruhe davor ist die Haltezeit beim Abheben überschritten.
            let slip = CGFloat([0, 5, 9, 12, 15][round % 5]), time = [0.0, 0.15, 0.3][round / 5]
            let start = pen.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5))
            start.press(forDuration: time, thenDragTo: start.withOffset(CGVector(dx: slip, dy: slip / 3)), withVelocity: 60, thenHoldForDuration: 0)
            if !waitUntil(timeout: 2, { pen.isSelected }) {
                missed.append("Runde \(round): \(Int(slip)) Punkt, \(time) s")
            }
        }
        XCTAssertEqual(missed, [], "Jeder Tipp wählt seinen Stift")
        XCTAssertEqual((0..<labels.count).map { app.buttons["pen.\($0)"].label }, labels, "Kein Tipp ordnet um")
    }

    /// SW-31: Das Blatt liegt nach dem Öffnen und nach neuem Einpassen unter der Leiste und lässt sich oben wie unten ganz hervorschieben.
    func testSheetBelowBars() throws {
        let canvas = openNewNotebook("Blatt")
        let sheet = element("editor.sheet")
        XCTAssertTrue(sheet.waitForExistence(timeout: 8))
        let indicator = element("page.indicator")
        // Untere Kante dessen, was den oberen Rand verdeckt.
        let topEdge: () -> CGFloat = {
            if self.isPhone {
                return self.app.navigationBars.firstMatch.frame.maxY
            }
            // Unter der Stiftleiste liegt die Seitenleiste (SW-54).
            return indicator.frame.maxY
        }
        // Obere Kante dessen, was den unteren Rand verdeckt: auf dem iPhone die Seitenleiste, auf dem iPad nichts.
        let bottomEdge: () -> CGFloat = {
            self.isPhone ? indicator.frame.minY : self.app.windows.firstMatch.frame.maxY
        }
        let assertTop: (String) -> Void = { step in
            XCTAssertTrue(
                self.waitUntil { sheet.frame.minY >= topEdge() - 0.5 },
                "\(step): oberer Rand des Blatts (\(sheet.frame.minY)) liegt unter der Leiste (\(topEdge()))"
            )
            Thread.sleep(forTimeInterval: 1)
            XCTAssertGreaterThanOrEqual(sheet.frame.minY, topEdge() - 0.5, "\(step): nichts federt zurück")
        }
        assertTop("nach dem Öffnen")
        shot("73-Blatt-unter-der-Leiste")

        // Nach unten schieben: Der untere Rand des Blatts kommt über die Leiste am unteren Rand.
        let up = { canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).press(
            forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)), withVelocity: .fast, thenHoldForDuration: 0
        ) }
        let down = { canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).press(
            forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)), withVelocity: .fast, thenHoldForDuration: 0
        ) }
        if !isPhone, app.buttons["tool.finger"].isSelected {
            // Mit dem Finger wird hier verschoben, nicht gezeichnet.
            tap(app.buttons["tool.finger"])
            XCTAssertTrue(waitUntil { !self.app.buttons["tool.finger"].isSelected })
        }
        for _ in 0..<4 {
            up()
        }
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertLessThanOrEqual(sheet.frame.maxY, bottomEdge() + 0.5, "unterer Rand des Blatts über dem, was unten verdeckt")
        for _ in 0..<4 {
            down()
        }
        assertTop("nach dem Zurückschieben")

        // Trefferleiste: Sie zählt mit zum Rand.
        if isPhone {
            tap(app.buttons["editor.more"])
        }
        tap(app.buttons["editor.search"])
        let searchBar = element("search.marks.bar")
        XCTAssertTrue(searchBar.waitForExistence(timeout: 8))
        XCTAssertTrue(
            waitUntil { sheet.frame.minY >= searchBar.frame.maxY - 0.5 },
            "Mit der Trefferleiste liegt der obere Rand (\(sheet.frame.minY)) unter ihr (\(searchBar.frame.maxY))"
        )
        tap(app.buttons["search.marks.close"])
        XCTAssertTrue(searchBar.waitForNonExistence(timeout: 8))
        assertTop("nach der Suche")

        guard !isPhone else {
            return
        }
        // Lupenleiste: Am unteren Anschlag liegt das Blatt über ihr.
        tap(app.buttons["editor.lens"])
        let strip = element("lens.strip")
        XCTAssertTrue(strip.waitForExistence(timeout: 8))
        for _ in 0..<4 {
            up()
        }
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertLessThanOrEqual(sheet.frame.maxY, strip.frame.minY + 0.5, "unterer Rand des Blatts über der Lupenleiste")
        tap(app.buttons["editor.lens"])
        XCTAssertTrue(strip.waitForNonExistence(timeout: 8))

        // Neues Einpassen (Drehen): wieder unter der Leiste.
        XCUIDevice.shared.orientation = .portrait
        addTeardownBlock {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        Thread.sleep(forTimeInterval: 1.5)
        assertTop("nach dem Drehen ins Hochformat")
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 1.5)
        assertTop("nach dem Drehen ins Querformat")
    }
}
