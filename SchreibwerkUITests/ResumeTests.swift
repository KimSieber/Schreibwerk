//
//  ResumeTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.2, SW-56)
//
//  Zweck: Oberflächentests zum Fortsetzen an derselben Stelle: Die App wird
//  beendet und mit derselben Test-Ablage neu gestartet – je Dokumentart,
//  mit Auftragsliste, Lupenleiste und App-Sperre. Hat der Nutzer das
//  Dokument geschlossen, liegt es im Papierkorb oder gibt es das Dokument
//  nicht mehr, erscheint die Bibliothek im zuletzt gewählten Bereich.
//  Dazu die Einstellung „Bildschirm anlassen“.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen), DialogSupport,
//  BoardTests, MindTests.
//

import XCTest

extension SchreibwerkUITests {
    /// Beendet die App ohne Vorwarnung und startet sie mit derselben Test-Ablage neu.
    ///
    /// - Parameter between: wird ausgeführt, während die App beendet ist.
    /// - Throws: Fehler aus `between`.
    func restartKeeping(after between: () throws -> Void) rethrows {
        // Der Ausschnitt wird gebündelt gemerkt; so lange steht ein Nutzer mindestens still, bevor das Gerät sperrt.
        Thread.sleep(forTimeInterval: 1.2)
        app.terminate()
        try between()
        if let index = app.launchArguments.firstIndex(of: "-UITestStorage") {
            app.launchArguments[index + 1] = "keep"
        }
        app.launch()
    }

    /// Beendet die App ohne Vorwarnung und startet sie mit derselben Test-Ablage neu.
    func restartKeeping() {
        restartKeeping(after: {})
    }

    /// Vergleicht zwei Rahmen auf wenige Punkt genau.
    ///
    /// - Parameters:
    ///   - first: Rahmen vor dem Neustart.
    ///   - second: Rahmen nach dem Neustart.
    /// - Returns: `true`, wenn Lage und Größe übereinstimmen.
    private func isSame(_ first: CGRect, _ second: CGRect) -> Bool {
        abs(first.minX - second.minX) < 4 && abs(first.minY - second.minY) < 4
            && abs(first.width - second.width) < 4 && abs(first.height - second.height) < 4
    }

    /// Notizbuch: dieselbe Seite, derselbe Zoom und Ausschnitt; auf dem iPad mit der Lupenleiste an derselben Stelle.
    /// Danach die Auftragsliste, das selbst geschlossene Notizbuch und das Notizbuch im Papierkorb.
    func testResumeNotebook() throws {
        let canvas = openNewNotebook("Weiter")
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitUntil { (self.element("page.indicator").value as? String)?.hasPrefix("2 ") == true }, "Die zweite Seite ist zu sehen")
        canvas.pinch(withScale: 1.6, velocity: 1)
        canvas.swipeUp(velocity: .slow)
        Thread.sleep(forTimeInterval: 1)
        let sheet = element("editor.sheet"), lens = element("lens.frame")
        if !isPhone {
            tap(app.buttons["editor.lens"])
            XCTAssertTrue(lens.waitForExistence(timeout: 8), "Rahmen der Lupe fehlt")
            tap(app.buttons["lens.right"])
            Thread.sleep(forTimeInterval: 1)
        }
        let sheetBefore = sheet.frame
        let lensBefore = isPhone ? CGRect.zero : lens.frame
        let position = element("page.indicator").value as? String
        restartKeeping()
        XCTAssertTrue(canvas.waitForExistence(timeout: 20), "Nach dem Neustart ist das Notizbuch wieder offen")
        XCTAssertTrue(waitUntil { self.element("page.indicator").value as? String == position }, "Dieselbe Seite")
        XCTAssertTrue(waitUntil { self.isSame(sheet.frame, sheetBefore) }, "Derselbe Zoom und Ausschnitt: vorher \(sheetBefore), nachher \(sheet.frame)")
        if !isPhone {
            XCTAssertTrue(waitUntil { lens.exists && self.isSame(lens.frame, lensBefore) }, "Die Lupe an derselben Stelle: vorher \(lensBefore), nachher \(lens.frame)")
            tap(app.buttons["editor.lens"])
        }
        shot("110-Fortsetzen-Notizbuch")

        // „Zurück“ führt zur Bibliothek; danach beginnt die App dort.
        leaveEditor()
        let card = app.buttons["note.Weiter"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), "„Zurück“ führt zur Bibliothek")
        restartKeeping()
        XCTAssertTrue(card.waitForExistence(timeout: 20), "Nach dem Schließen beginnt die App in der Bibliothek")
        XCTAssertFalse(canvas.exists)

        // Im Papierkorb (von einem anderen Gerät, während die App beendet ist): Bibliothek ohne Meldung.
        card.tap()
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        let folder = try XCTUnwrap(try noteFolders().first)
        try restartKeeping(after: {
            try rewriteNote(in: folder) { $0["trashedAt"] = storageTimestamp() }
        })
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20), "Ein Dokument im Papierkorb wird nicht geöffnet")
        XCTAssertFalse(app.alerts.firstMatch.exists, "Es erscheint keine Meldung")
    }

    /// Whiteboard und Mindmap: dieselbe Ansicht mit demselben Ausschnitt; ein gelöschtes Dokument führt in die Bibliothek.
    func testResumeBoard() throws {
        let canvas = openNewBoard("Tafel")
        // XCUITest setzt die Finger in die Ecken der Fläche; im Hochformat liegt dort auf dem iPad die Stiftleiste. Dann
        // bleibt die Zoomstufe, wie sie ist, und der Rest des Tests gilt trotzdem.
        let canPinch = isPhone || !XCUIDevice.shared.orientation.isPortrait
        if canPinch {
            canvas.pinch(withScale: 0.6, velocity: -1)
            Thread.sleep(forTimeInterval: 1)
        }
        let zoom = boardZoom()
        if canPinch {
            XCTAssertLessThan(zoom, 95)
        }
        restartKeeping()
        XCTAssertTrue(canvas.waitForExistence(timeout: 20), "Nach dem Neustart ist das Whiteboard wieder offen – als Whiteboard")
        XCTAssertTrue(waitUntil { abs(self.boardZoom() - zoom) < 2 }, "Derselbe Ausschnitt: vorher \(zoom), nachher \(boardZoom())")
        shot("111-Fortsetzen-Whiteboard")
        let folder = try boardFolder()
        try restartKeeping(after: {
            try FileManager.default.removeItem(at: folder)
        })
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20), "Ein gelöschtes Dokument wird nicht geöffnet")
        XCTAssertFalse(app.alerts.firstMatch.exists, "Es erscheint keine Meldung")

        _ = openNewMindmap("Plan")
        restartKeeping()
        XCTAssertTrue(mindNode("Plan").waitForExistence(timeout: 20), "Nach dem Neustart ist die Mindmap wieder offen")
    }

    /// Mit App-Sperre: erst entsperren, dann dieselbe Stelle. Dazu der zuletzt gewählte Bereich der Bibliothek.
    func testResumeWithLock() throws {
        app.terminate()
        app.launchArguments += ["-UITestAuthentication", "ok,ok"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        showSidebar()
        tap(app.buttons["settings.open"])
        let toggle = app.switches["lock.toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 8))
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(element("lock.delay").waitForExistence(timeout: 8))
        tap(app.buttons["settings.done"])
        tap(element("section.notebooks"))
        XCTAssertTrue(app.navigationBars["Notizbücher"].waitForExistence(timeout: 8))
        if let index = app.launchArguments.firstIndex(of: "-UITestAuthentication") {
            app.launchArguments[index + 1] = "fail,ok"
        }
        restartKeeping()
        let unlock = app.buttons["lock.unlock"]
        XCTAssertTrue(app.buttons["Erneut versuchen"].waitForExistence(timeout: 20), "Die App ist nach dem Start gesperrt")
        unlock.tap()
        XCTAssertTrue(unlock.waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.navigationBars["Notizbücher"].waitForExistence(timeout: 8), "Die Bibliothek beginnt im zuletzt gewählten Bereich")

        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.notebook"])
        let field = app.textFields["note.form.title"]
        tap(field)
        field.typeText("Geheim\n")
        saveForm()
        tap(app.buttons["note.Geheim"])
        XCTAssertTrue(element("editor.canvas").waitForExistence(timeout: 10))
        restartKeeping()
        XCTAssertTrue(app.buttons["Erneut versuchen"].waitForExistence(timeout: 20), "Auch mit offenem Dokument ist die App erst gesperrt")
        XCTAssertFalse(element("editor.canvas").isHittable, "Vor dem Entsperren ist vom Dokument nichts zu bedienen")
        unlock.tap()
        XCTAssertTrue(unlock.waitForNonExistence(timeout: 8))
        XCTAssertTrue(element("editor.canvas").waitForExistence(timeout: 10), "Nach dem Entsperren steht das Notizbuch wieder da")
    }

    /// War die App nur im Hintergrund, bleibt alles, wie es war: derselbe Ausschnitt, und es wird weiter gespeichert.
    func testBackgroundAndReturn() throws {
        let canvas = openNewNotebook("Pause")
        let folder = try XCTUnwrap(try noteFolders().first)
        canvas.pinch(withScale: 1.5, velocity: 1)
        Thread.sleep(forTimeInterval: 1)
        let sheet = element("editor.sheet")
        if !isPhone {
            draw(on: canvas, (CGVector(dx: 0.3, dy: 0.4), CGVector(dx: 0.5, dy: 0.45)))
        }
        let before = sheet.frame
        XCTAssertTrue(sendToBackground(), "Die App ist nicht in den Hintergrund gegangen")
        if !isPhone {
            assertStoredStrokes(1, in: folder, "Beim Wechsel in den Hintergrund ist der Strich gesichert")
        }
        app.activate()
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        XCTAssertTrue(waitUntil { self.isSame(sheet.frame, before) }, "Nichts springt: vorher \(before), nachher \(sheet.frame)")
        if !isPhone {
            draw(on: canvas, (CGVector(dx: 0.3, dy: 0.5), CGVector(dx: 0.5, dy: 0.55)))
            assertStoredStrokes(2, in: folder, "Nach der Rückkehr wird weiter gespeichert")
        }
    }

    /// Einstellung „Bildschirm anlassen“: ab Werk aus, wählbar, bleibt nach einem Neustart stehen.
    func testKeepScreenOn() {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        showSidebar()
        tap(app.buttons["settings.open"])
        revealInSettings("screen.awake")
        XCTAssertTrue(element("screen.awake").waitForExistence(timeout: 8), "Die Einstellung fehlt")
        XCTAssertTrue(pickerShows("Aus", in: "screen.awake"), "Ab Werk ist sie aus")
        choosePickerValue("10 Minuten", in: "screen.awake")
        XCTAssertTrue(pickerShows("10 Minuten", in: "screen.awake"))
        choosePickerValue("5 Minuten", in: "screen.awake")
        XCTAssertTrue(pickerShows("5 Minuten", in: "screen.awake"))
        shot("112-Bildschirm-anlassen")
        tap(app.buttons["settings.done"])
        restartKeeping()
        showSidebar()
        tap(app.buttons["settings.open"])
        revealInSettings("screen.awake")
        XCTAssertTrue(pickerShows("5 Minuten", in: "screen.awake"), "Die Wahl gilt weiter")
    }
}
