//
//  SketchTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.6)
//  Geändert: 18.12.2026 (v0.3.4: Ein Symbol wartet auf den Tipp, der seinen
//  Ort bestimmt, und erscheint ausgewählt im Rahmen – SW-38)
//
//  Zweck: Oberflächentests des Bereichs „Zeichnen lernen“: Gruppe und
//  Vorlage öffnen, Schritte vor und zurück und von selbst, durchpausen,
//  frei üben, als geübt markieren, Zeichnung als lose Notiz ablegen,
//  Suche nach Namen; Symbol in eine Notiz, ein Whiteboard und eine
//  Mindmap einfügen (Hinweis mit „Abbrechen“, Tipp setzt den Ort, Rahmen
//  zum Verschieben und Vergrößern); die Dialoge des Bereichs.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Hilfen), DialogSupport,
//  BoardTests, MindTests.
//

import XCTest

extension SchreibwerkUITests {
    /// Öffnet den Bereich „Zeichnen lernen“ über die Seitenleiste.
    func openSketching() {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        showSidebar()
        tap(element("section.sketching"))
        XCTAssertTrue(app.buttons["sketch.group.shapes"].waitForExistence(timeout: 10), "Die Gruppen der Vorlagen fehlen")
    }

    /// Öffnet eine Gruppe und darin eine Vorlage.
    ///
    /// - Parameters:
    ///   - group: Kennung der Gruppe, z. B. „objects“.
    ///   - template: Kennung der Vorlage, z. B. „haus“.
    func openSketch(group: String, template: String) {
        let card = app.buttons["sketch.group." + group]
        XCTAssertTrue(card.waitForExistence(timeout: 8), "Die Gruppe \(group) fehlt")
        // Auf dem iPhone liegt das Suchfeld über dem unteren Rand; die Karte muss darüber stehen.
        for _ in 0..<5 where card.frame.maxY > app.frame.height * 0.8 {
            scrollUpGently()
        }
        card.tap()
        let tile = app.buttons["sketch.template." + template]
        scrollUntilShown(tile)
        XCTAssertTrue(tile.exists, "Die Vorlage \(template) fehlt im Raster")
        tile.tap()
        XCTAssertTrue(element("sketch.steps").waitForExistence(timeout: 8), "Die Übung öffnet sich nicht")
    }

    /// Schiebt den Inhalt ein Stück nach oben (ein Viertel der Bildschirmhöhe).
    func scrollUpGently() {
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
        from.press(forDuration: 0.05, thenDragTo: to)
    }

    /// Schiebt den Inhalt nach oben, bis eine Kachel da und frei antippbar ist.
    ///
    /// Die Raster bauen ihre Kacheln erst, wenn sie in Sicht kommen.
    ///
    /// - Parameter tile: gesuchte Kachel.
    func scrollUntilShown(_ tile: XCUIElement) {
        _ = tile.waitForExistence(timeout: 3)
        for _ in 0..<14 where !tile.exists || !tile.isHittable || tile.frame.maxY > app.frame.height * 0.85 {
            scrollUpGently()
        }
    }

    /// Text eines beschrifteten Elements der Übung.
    ///
    /// - Parameter identifier: Kennung, z. B. „sketch.progress“.
    /// - Returns: gezeigter Text.
    func sketchText(_ identifier: String) -> String {
        app.staticTexts[identifier].label
    }

    /// Geht in der Leiste eine Ebene zurück.
    ///
    /// - Parameter title: Titel der Ebene, zu der der Zurück-Knopf führt.
    func sketchBack(to title: String) {
        let button = app.navigationBars.buttons[title].firstMatch
        if button.waitForExistence(timeout: 5) {
            button.tap()
        } else {
            app.navigationBars.buttons["Zurück"].firstMatch.tap()
        }
    }

    /// Zeichenfläche des geöffneten Dokuments: das Blatt einer Notiz oder die Fläche von Whiteboard und Mindmap.
    var openCanvas: XCUIElement {
        let sheet = element("editor.canvas")
        return sheet.exists ? sheet : element("board.canvas")
    }

    /// Öffnet über „Einfügen › Symbol“ die Auswahl und wählt ein Symbol; danach wartet die App auf den Tipp, der seinen Ort bestimmt.
    ///
    /// - Parameter template: Kennung der Vorlage.
    func pickSymbol(_ template: String) {
        tap(app.buttons["editor.insert"])
        // Schließt sich gerade noch ein anderes Fenster, geht der Tipp auf das Menü mitunter ins Leere; dann noch einmal.
        if !app.buttons["insert.symbol"].waitForExistence(timeout: 4) {
            tap(app.buttons["editor.insert"])
        }
        tap(app.buttons["insert.symbol"])
        XCTAssertTrue(app.buttons["sketch.pick.cancel"].waitForExistence(timeout: 8), "Die Auswahl der Symbole öffnet sich nicht")
        let tile = app.buttons["sketch.pick." + template]
        scrollUntilShown(tile)
        XCTAssertTrue(tile.exists, "Das Symbol \(template) fehlt in der Auswahl")
        tile.tap()
        XCTAssertTrue(app.buttons["sketch.pick.cancel"].waitForNonExistence(timeout: 8), "Nach der Wahl schließt sich die Auswahl")
        XCTAssertTrue(app.staticTexts["symbol.hint"].waitForExistence(timeout: 8), "Nach der Wahl sagt ein Hinweis, dass die App auf einen Tipp wartet")
        XCTAssertTrue(app.buttons["symbol.cancel"].exists, "Der Hinweis bietet „Abbrechen“")
    }

    /// Wählt ein Symbol und setzt es mit einem Tipp auf die Fläche (SW-38); es erscheint ausgewählt im Rahmen.
    ///
    /// - Parameters:
    ///   - template: Kennung der Vorlage.
    ///   - offset: Ort des Tipps als Anteil der Zeichenfläche.
    func insertSymbol(_ template: String, at offset: CGVector = CGVector(dx: 0.5, dy: 0.62)) {
        pickSymbol(template)
        openCanvas.coordinate(withNormalizedOffset: offset).tap()
        XCTAssertTrue(app.staticTexts["symbol.hint"].waitForNonExistence(timeout: 8), "Nach dem Tipp verschwindet der Hinweis")
        XCTAssertTrue(element("selection.frame").waitForExistence(timeout: 8), "Das Symbol erscheint ausgewählt im Rahmen")
    }

    /// Zieht am Rahmen der Auswahl: erst verschieben, dann an der unteren rechten Ecke vergrößern.
    ///
    /// - Returns: Rahmen nach beiden Zügen.
    @discardableResult
    func moveAndResizeSelection() -> CGRect {
        let frame = element("selection.frame")
        let before = frame.frame
        let middle = frame.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.press(forDuration: 0.2, thenDragTo: middle.withOffset(CGVector(dx: 60, dy: 40)))
        XCTAssertTrue(
            waitUntil { abs(frame.frame.minX - before.minX - 60) < 15 && abs(frame.frame.minY - before.minY - 40) < 15 },
            "Ziehen im Rahmen verschiebt die Auswahl (vorher \(before), nachher \(frame.frame))"
        )
        let moved = frame.frame
        // Gezogen wird entlang der Diagonale des Rahmens – daran bemisst sich die neue Größe.
        let diagonal = (moved.width * moved.width + moved.height * moved.height).squareRoot()
        let way = CGVector(dx: 70 * moved.width / diagonal, dy: 70 * moved.height / diagonal)
        let factor = 1 + 70 / diagonal
        let corner = frame.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1))
        corner.press(forDuration: 0.2, thenDragTo: corner.withOffset(way))
        XCTAssertTrue(
            waitUntil { abs(frame.frame.width - moved.width * factor) < 12 },
            "Der Eckgriff ändert die Größe (vorher \(moved), nachher \(frame.frame), erwartet das \(factor)-Fache)"
        )
        let grown = frame.frame
        if min(moved.width, moved.height) > 40 {
            XCTAssertEqual(grown.width / grown.height, moved.width / moved.height, accuracy: 0.08, "Das Seitenverhältnis bleibt")
        } else {
            XCTAssertGreaterThan(grown.height, moved.height, "Auch die kurze Seite wächst mit")
        }
        XCTAssertEqual(grown.minX, moved.minX, accuracy: 6, "Die gegenüberliegende Ecke steht")
        return grown
    }

    /// Tippt „Rückgängig“, bis nichts mehr zurückzunehmen ist.
    ///
    /// - Returns: Anzahl der zurückgenommenen Schritte (höchstens 20).
    func undoAll() -> Int {
        let undo = app.buttons["editor.undo"]
        var steps = 0
        while undo.isEnabled, steps < 20 {
            undo.tap()
            steps += 1
            _ = waitUntil(timeout: 1) { !undo.isEnabled }
        }
        return steps
    }

    /// Prüft die Auswahl der Symbole: Abbrechen, Wegwischen, Suche nach Namen.
    func checkSymbolPicker() {
        let cancel = app.buttons["sketch.pick.cancel"]
        let undo = app.buttons["editor.undo"]
        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.symbol"])
        XCTAssertTrue(cancel.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Grundformen"].exists, "Die Symbole stehen nach Gruppen")
        shot("92-Symbol-einfuegen")
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 8), "„Abbrechen“ schließt die Auswahl")
        XCTAssertFalse(undo.isEnabled, "„Abbrechen“ fügt nichts ein")

        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.symbol"])
        XCTAssertTrue(cancel.waitForExistence(timeout: 8))
        swipeSheetAway(app.navigationBars["Symbol einfügen"])
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 8), "Die Auswahl lässt sich wegwischen")
        XCTAssertFalse(undo.isEnabled)

        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.symbol"])
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        search.tap()
        search.typeText("Glüh")
        let bulb = app.buttons["sketch.pick.gluehbirne"]
        XCTAssertTrue(bulb.waitForExistence(timeout: 8), "Die Suche findet die Vorlage nach ihrem Namen")
        XCTAssertFalse(app.buttons["sketch.pick.kreis"].exists, "Was nicht passt, ist ausgeblendet")
        bulb.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 8))

        // Die App wartet auf den Tipp; „Abbrechen“ im Hinweis fügt nichts ein.
        let hint = app.staticTexts["symbol.hint"]
        XCTAssertTrue(hint.waitForExistence(timeout: 8), "Nach der Wahl wartet die App auf einen Tipp")
        XCTAssertFalse(undo.isEnabled, "Vor dem Tipp ist nichts eingefügt")
        shot("93-Symbol-wartet-auf-Tipp")
        tap(app.buttons["symbol.cancel"])
        XCTAssertTrue(hint.waitForNonExistence(timeout: 8), "„Abbrechen“ beendet das Warten")
        XCTAssertFalse(undo.isEnabled, "„Abbrechen“ fügt nichts ein")

        insertSymbol("gluehbirne")
        XCTAssertTrue(waitUntil { undo.isEnabled }, "Das Symbol ist eingefügt")
    }

    /// Zeichnen lernen (Auftrag 6): Gruppe öffnen, Vorlage öffnen, Schritte vor und zurück, durchpausen, frei üben,
    /// als geübt markieren, Zeichnung als lose Notiz ablegen, Suche nach Namen. Läuft auch auf dem iPhone (mit dem Finger).
    func testSketching() throws {
        openSketching()
        let objects = app.buttons["sketch.group.objects"]
        XCTAssertEqual(objects.label, "Gegenstände und Symbole")
        XCTAssertTrue((objects.value as? String)?.hasSuffix("0 geübt") == true, "Die Gruppe nennt Umfang und Übungsstand")
        shot("90-Zeichnen-lernen-Gruppen")
        openSketch(group: "objects", template: "haus")
        shot("91-Zeichnen-lernen-Schritte")

        // Schritt für Schritt: vor, zurück, von selbst.
        let forward = app.buttons["sketch.forward"], back = app.buttons["sketch.back"], play = app.buttons["sketch.play"]
        XCTAssertEqual(sketchText("sketch.progress"), "Schritt 1 von 4")
        let firstHint = sketchText("sketch.hint")
        XCTAssertFalse(firstHint.isEmpty, "Der Hinweis zum Schritt fehlt")
        XCTAssertFalse(back.isEnabled)
        forward.tap()
        forward.tap()
        XCTAssertEqual(sketchText("sketch.progress"), "Schritt 3 von 4")
        XCTAssertNotEqual(sketchText("sketch.hint"), firstHint, "Jeder Schritt hat seinen Hinweis")
        back.tap()
        XCTAssertEqual(sketchText("sketch.progress"), "Schritt 2 von 4")
        XCTAssertEqual(play.label, "Ablaufen lassen")
        play.tap()
        XCTAssertTrue(waitUntil(timeout: 10) { self.sketchText("sketch.progress") == "Schritt 4 von 4" }, "Die Schritte laufen von selbst bis zum Ende")
        XCTAssertTrue(waitUntil { play.label == "Ablaufen lassen" }, "Am Ende hält der Ablauf an")
        XCTAssertFalse(forward.isEnabled)
        play.tap()
        XCTAssertTrue(waitUntil { play.label == "Anhalten" })
        play.tap()
        XCTAssertTrue(waitUntil { play.label == "Ablaufen lassen" }, "„Anhalten“ hält den Ablauf an")

        // Durchpausen: Jeder Strich rückt den hervorgehobenen weiter; Leeren beginnt von vorn.
        tap(app.buttons["Durchpausen"])
        let pad = element("sketch.pad")
        let clear = app.buttons["sketch.clear"]
        XCTAssertTrue(pad.waitForExistence(timeout: 8), "Das Zeichenfeld fehlt")
        XCTAssertEqual(sketchText("sketch.progress"), "Strich 1 von 4")
        XCTAssertFalse(clear.isEnabled)
        draw(on: pad, (CGVector(dx: 0.25, dy: 0.5), CGVector(dx: 0.75, dy: 0.5)))
        XCTAssertTrue(waitForValue("1 Striche", of: pad), "Im Zeichenfeld lässt sich mit dem Finger zeichnen")
        XCTAssertTrue(waitUntil { self.sketchText("sketch.progress") == "Strich 2 von 4" })
        draw(on: pad, (CGVector(dx: 0.2, dy: 0.45), CGVector(dx: 0.5, dy: 0.2)))
        XCTAssertTrue(waitForValue("2 Striche", of: pad))
        shot("93-Zeichnen-lernen-Durchpausen")
        clear.tap()
        XCTAssertTrue(waitForValue("0 Striche", of: pad), "„Leeren“ räumt das Feld")
        XCTAssertEqual(sketchText("sketch.progress"), "Strich 1 von 4")

        // Geübt setzt der Nutzer selbst; gezählt wird jedes Mal.
        XCTAssertEqual(sketchText("sketch.status"), "Noch nicht geübt")
        tap(app.buttons["sketch.practiced"])
        XCTAssertTrue(waitUntil { self.sketchText("sketch.status") == "1-mal geübt" })
        Thread.sleep(forTimeInterval: 1.1)
        tap(app.buttons["sketch.practiced"])
        XCTAssertTrue(waitUntil { self.sketchText("sketch.status") == "2-mal geübt" })

        // Frei üben; die Zeichnung wird eine lose Notiz.
        tap(app.buttons["Frei üben"])
        XCTAssertTrue(element("sketch.model").waitForExistence(timeout: 8), "Neben dem Feld steht die Vorlage")
        XCTAssertTrue(waitForValue("0 Striche", of: pad), "Frei geübt wird in einem eigenen, leeren Feld")
        draw(on: pad, (CGVector(dx: 0.3, dy: 0.3), CGVector(dx: 0.7, dy: 0.3)))
        draw(on: pad, (CGVector(dx: 0.3, dy: 0.7), CGVector(dx: 0.7, dy: 0.7)))
        XCTAssertTrue(waitForValue("2 Striche", of: pad))
        shot("94-Zeichnen-lernen-Frei")
        tap(app.buttons["sketch.more"])
        tap(app.buttons["sketch.adopt"])
        XCTAssertTrue(waitUntil(timeout: 10) { self.sketchText("sketch.status").contains("Als lose Notiz „Haus“ abgelegt") }, "Das Ablegen wird bestätigt")
        XCTAssertEqual(try noteFolders().count, 1, "Die Zeichnung liegt als Notiz in der Ablage")
        XCTAssertTrue(waitForValue("2 Striche", of: pad), "Die Zeichnung bleibt zum Weiterüben stehen")

        // Übungsstand in der Ablage: eine Datei je Vorlage; im Raster und an der Gruppe sichtbar.
        let practice = try storageRoot().appendingPathComponent("Zeichnen/haus.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: practice.path), "Der Übungsstand liegt als Datei je Vorlage in der Ablage")
        sketchBack(to: "Gegenstände und Symbole")
        let tile = app.buttons["sketch.template.haus"]
        XCTAssertTrue(tile.waitForExistence(timeout: 8))
        XCTAssertEqual(tile.value as? String, "2-mal geübt")
        XCTAssertEqual(app.buttons["sketch.template.uhr"].value as? String, "Noch nicht geübt")
        shot("95-Zeichnen-lernen-Raster")
        sketchBack(to: "Zeichnen lernen")
        XCTAssertTrue(objects.waitForExistence(timeout: 8))
        XCTAssertTrue((objects.value as? String)?.hasSuffix("1 geübt") == true, "Die Gruppe zählt die geübten Vorlagen")

        // Suche nach Namen über alle Gruppen.
        let search = app.searchFields.firstMatch
        if !search.exists {
            app.swipeDown()
        }
        tap(search)
        search.typeText("Pfeil nach")
        XCTAssertTrue(app.buttons["sketch.template.pfeilrechts"].waitForExistence(timeout: 8), "Die Suche findet Vorlagen nach ihrem Namen")
        XCTAssertFalse(app.buttons["sketch.template.haus"].exists)
        search.typeText(" xyz")
        XCTAssertTrue(element("sketch.search.empty").waitForExistence(timeout: 8), "Ohne Treffer steht ein Hinweis da")
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4))
        tap(app.buttons["sketch.template.pfeilrechts"])
        XCTAssertTrue(element("sketch.steps").waitForExistence(timeout: 8), "Aus der Suche öffnet sich die Übung")
        XCTAssertEqual(sketchText("sketch.progress"), "Schritt 1 von 2")

        // Die abgelegte Zeichnung steht als lose Notiz in der Bibliothek.
        sketchBack(to: "Zeichnen lernen")
        // Auf dem iPhone verdeckt die laufende Suche die Leiste mit dem Zurück-Knopf: erst die Suche schließen.
        let closeSearch = app.buttons["Schließen"]
        if closeSearch.waitForExistence(timeout: 2), closeSearch.isHittable {
            closeSearch.tap()
            XCTAssertTrue(objects.waitForExistence(timeout: 8), "Ohne Suche stehen wieder die Gruppen da")
        }
        showSidebar()
        tap(element("section.looseNotes"))
        XCTAssertTrue(app.buttons["note.Haus"].waitForExistence(timeout: 10), "Die lose Notiz mit der Zeichnung fehlt")
    }

    /// Dialoge des Bereichs „Zeichnen lernen“: Menü „Mehr“ (schließen ohne Auswahl, Übungsstand zurücksetzen) und
    /// der Hinweis bei einem Fehler der Ablage.
    func testDialogSketch() throws {
        openSketching()
        openSketch(group: "shapes", template: "kreis")
        let more = app.buttons["sketch.more"], reset = app.buttons["sketch.reset"], adopt = app.buttons["sketch.adopt"]
        tap(more)
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        XCTAssertFalse(reset.isEnabled, "Ohne Übungsstand gibt es nichts zurückzusetzen")
        XCTAssertFalse(adopt.isEnabled, "Ohne Zeichnung gibt es nichts abzulegen")
        dismissWithoutChoice(reset)
        XCTAssertEqual(sketchText("sketch.status"), "Noch nicht geübt")
        XCTAssertFalse(app.buttons["sketch.play"].isEnabled, "Eine Vorlage aus einem Strich läuft nicht ab")

        tap(app.buttons["sketch.practiced"])
        XCTAssertTrue(waitUntil { self.sketchText("sketch.status") == "1-mal geübt" })
        tap(more)
        tap(reset)
        XCTAssertTrue(waitUntil { self.sketchText("sketch.status") == "Noch nicht geübt" }, "„Übungsstand zurücksetzen“ setzt die Zählung zurück")

        // Fehler der Ablage: Der Ordner der Übungsstände ist von außen durch eine Datei ersetzt.
        let folder = try storageRoot().appendingPathComponent("Zeichnen")
        try FileManager.default.removeItem(at: folder)
        try Data("x".utf8).write(to: folder)
        tap(app.buttons["sketch.practiced"])
        let alert = app.alerts["Hinweis"]
        XCTAssertTrue(alert.waitForExistence(timeout: 8), "Der Fehler wird gemeldet")
        shot("96-Hinweis-Zeichnen-lernen")
        tapInAlert(alert.buttons["OK"])
        XCTAssertTrue(alert.waitForNonExistence(timeout: 8), "„OK“ schließt den Hinweis")
        XCTAssertEqual(sketchText("sketch.status"), "Noch nicht geübt")
    }

    /// Symbol in eine Notiz einfügen (Auftrag 6): Auswahl mit Abbrechen, Wegwischen und Suche; das Symbol kommt als
    /// Striche auf die Seite und ist ein Schritt der Rückgängig-Folge.
    func testSketchSymbolInNote() throws {
        _ = openNewNotebook("Symbole")
        let undo = app.buttons["editor.undo"]
        XCTAssertFalse(undo.isEnabled)
        checkSymbolPicker()
        undo.tap()
        XCTAssertTrue(waitUntil { !undo.isEnabled }, "„Rückgängig“ nimmt das ganze Symbol in einem Schritt zurück")
        XCTAssertTrue(element("selection.frame").waitForNonExistence(timeout: 8), "Mit dem Symbol verschwindet sein Rahmen")
        insertSymbol("stern", at: CGVector(dx: 0.4, dy: 0.5))
        XCTAssertTrue(waitUntil { undo.isEnabled })
        shot("97-Symbol-in-der-Notiz")
        // Lage und Größe lassen sich sofort ändern – auch auf dem iPhone, und ohne dass dabei gezeichnet wird.
        moveAndResizeSelection()
        XCTAssertEqual(undoAll(), 3, "Einfügen, Verschieben und Größe ändern sind je ein Schritt; mehr ist nicht entstanden")
        insertSymbol("stern", at: CGVector(dx: 0.4, dy: 0.5))
        leaveEditor()
        let page = try noteFolders()[0].appendingPathComponent("Seiten", isDirectory: true)
        let drawings = (FileManager.default.enumerator(at: page, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? [])
            .filter { $0.lastPathComponent == "zeichnung.data" }
        XCTAssertEqual(drawings.count, 1, "Das Symbol liegt als Handschrift der Seite in der Ablage")
        XCTAssertGreaterThan((try? Data(contentsOf: drawings[0]).count) ?? 0, 100)
    }

    /// Symbol in ein Whiteboard einfügen: Auswahl mit Abbrechen, Wegwischen und Suche; Striche auf der Fläche, ein Schritt zurück.
    func testSketchSymbolOnBoard() throws {
        _ = openNewBoard("Symboltafel")
        let undo = app.buttons["editor.undo"]
        checkSymbolPicker()
        undo.tap()
        XCTAssertTrue(waitUntil { !undo.isEnabled }, "„Rückgängig“ nimmt das ganze Symbol in einem Schritt zurück")
        // Weiter oben setzen: Unten rechts liegt die kleine Übersicht, auf dem iPhone sonst unter dem Eckgriff.
        insertSymbol("haus", at: CGVector(dx: 0.4, dy: 0.4))
        XCTAssertTrue(waitUntil { undo.isEnabled })
        shot("98-Symbol-auf-dem-Whiteboard")
        moveAndResizeSelection()
        let folder = try boardFolder()
        XCTAssertTrue(waitUntil(timeout: 10) { !self.boardTiles(in: folder).isEmpty }, "Die Striche des Symbols liegen in den Kacheln der Fläche")
    }

    /// Symbol in eine Mindmap einfügen: Striche auf der Fläche an der getippten Stelle, ein Schritt zurück.
    func testSketchSymbolInMindmap() throws {
        _ = openNewMindmap("Symbolplan")
        let undo = app.buttons["editor.undo"]
        insertSymbol("gluehbirne", at: CGVector(dx: 0.5, dy: 0.72))
        XCTAssertTrue(waitUntil { undo.isEnabled }, "Das Symbol ist eingefügt")
        shot("99-Symbol-in-der-Mindmap")
        let folder = try boardFolder()
        XCTAssertTrue(waitUntil(timeout: 10) { !self.boardTiles(in: folder).isEmpty }, "Die Striche des Symbols liegen in den Kacheln der Fläche")
        undo.tap()
        XCTAssertTrue(waitUntil { !undo.isEnabled }, "„Rückgängig“ nimmt das ganze Symbol in einem Schritt zurück")
        XCTAssertTrue(mindNode("Symbolplan").exists, "Das Thema der Mindmap bleibt unberührt")
    }
}
