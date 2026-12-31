//
//  BoardTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Oberflächentests des Whiteboards – anlegen, schreiben, über den
//  Rand hinaus weiterschreiben, „Alles zeigen“, „Zum Anfang“, kleine
//  Übersicht, Textfeld setzen, exportieren, schließen und wieder öffnen
//  (Inhalt und Lage unverändert); dazu die Dialoge des Whiteboards.
//
//  Auf dem iPhone gibt es keine Stifteingabe: Dort wird verschoben,
//  gezoomt und mit Textfeldern und Bildern gearbeitet.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen, DialogSupport).
//

import XCTest

extension SchreibwerkUITests {
    /// Legt ein Whiteboard mit Titel, Farbe und Hintergrund an und öffnet es.
    ///
    /// - Parameters:
    ///   - title: Titel des Whiteboards.
    ///   - background: Beschriftung des Hintergrunds („Blanko“, „Gepunktet“, „Kariert“).
    /// - Returns: Zeichenfläche des geöffneten Whiteboards.
    func openNewBoard(_ title: String, background: String = "Gepunktet") -> XCUIElement {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.whiteboard"])
        let field = app.textFields["note.form.title"]
        tap(field)
        field.typeText(title + "\n")
        tap(app.buttons["swatch.#1D9E75"])
        choosePickerValue(background, in: "note.form.background")
        XCTAssertFalse(element("note.form.style").exists, "Ein Whiteboard hat keine Lineatur und kein Format")
        saveForm()
        tap(app.buttons["note." + title])
        let canvas = element("board.canvas")
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "Die Fläche des Whiteboards fehlt")
        return canvas
    }

    /// Ordner des ersten Whiteboards in der Test-Ablage.
    ///
    /// - Returns: Ordner der Fläche.
    /// - Throws: `XCTSkip`, wenn die Test-Ablage nicht erreichbar ist; Fehler, wenn es kein Whiteboard gibt.
    func boardFolder() throws -> URL {
        let boards = try storageRoot().appendingPathComponent("Flaechen", isDirectory: true)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: boards.path)) ?? []
        let name = try XCTUnwrap(names.filter { UUID(uuidString: $0) != nil }.sorted().first, "In der Ablage liegt kein Whiteboard")
        return boards.appendingPathComponent(name, isDirectory: true)
    }

    /// Beschreibung eines Whiteboards in der Test-Ablage.
    ///
    /// - Parameter folder: Ordner der Fläche.
    /// - Returns: Felder von `flaeche.json`; leer, wenn die Datei fehlt.
    func boardFields(in folder: URL) -> [String: Any] {
        let url = folder.appendingPathComponent("flaeche.json")
        guard let data = try? Data(contentsOf: url) else {
            return [:]
        }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }

    /// Hintergrund eines Whiteboards in der Test-Ablage.
    ///
    /// - Parameter folder: Ordner der Fläche.
    /// - Returns: abgelegter Name des Hintergrunds oder `nil`.
    func boardBackground(in folder: URL) -> String? {
        (boardFields(in: folder)["defaultPaper"] as? [String: Any])?["style"] as? String
    }

    /// Kacheln eines Whiteboards, die eine Zeichnung tragen.
    ///
    /// - Parameter folder: Ordner der Fläche.
    /// - Returns: Spalte und Zeile je Kachel.
    func boardTiles(in folder: URL) -> [(x: Int, y: Int)] {
        let tiles = folder.appendingPathComponent("Kacheln", isDirectory: true)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: tiles.path)) ?? []
        return names.compactMap { name in
            let parts = name.split(separator: "_").compactMap { Int($0) }
            let drawing = tiles.appendingPathComponent(name).appendingPathComponent("zeichnung.data")
            guard parts.count == 2, FileManager.default.fileExists(atPath: drawing.path) else {
                return nil
            }
            return (parts[0], parts[1])
        }
    }

    /// Inhalt eines Whiteboards in der Test-Ablage: Beschreibung, Zeichnungen der Kacheln und Elemente.
    ///
    /// Vorschaubild und erkannter Text gehören nicht dazu; sie entstehen im Hintergrund neu.
    ///
    /// - Parameter folder: Ordner der Fläche.
    /// - Returns: Inhalt je Datei, nach Pfad im Ordner.
    func boardContent(in folder: URL) -> [String: Data] {
        var content: [String: Data] = [:]
        let files = FileManager.default
        guard let walker = files.enumerator(at: folder, includingPropertiesForKeys: nil) else {
            return content
        }
        for case let url as URL in walker {
            let name = url.lastPathComponent
            let isContent = name == "flaeche.json" || name == "zeichnung.data" || name == "kachel.json"
                || url.deletingLastPathComponent().lastPathComponent == "Elemente"
            if isContent, let data = try? Data(contentsOf: url) {
                content[url.path.replacingOccurrences(of: folder.path, with: "")] = data
            }
        }
        return content
    }

    /// Zoomstufe, wie die Leiste des Whiteboards sie zeigt.
    ///
    /// - Returns: Zoom in Prozent; 0, wenn die Anzeige fehlt.
    func boardZoom() -> Double {
        let text = element("board.zoom").value as? String ?? ""
        return Double(text.replacingOccurrences(of: "%", with: "").replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) ?? 0
    }

    /// Verschiebt die Fläche mit einem Finger nach links, sodass der Ausschnitt nach rechts wandert.
    ///
    /// Auf dem iPad zeichnet ein Finger, solange „Mit Finger zeichnen“ eingeschaltet ist; dort muss es vorher aus sein.
    ///
    /// - Parameters:
    ///   - canvas: Zeichenfläche.
    ///   - times: Anzahl der Züge über gut die halbe Breite.
    func panBoard(_ canvas: XCUIElement, times: Int) {
        for _ in 0 ..< times {
            let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
            let end = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.20, dy: 0.55))
            start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .default, thenHoldForDuration: 0.4)
        }
    }

    /// Whiteboard: anlegen, schreiben, über den Rand hinaus weiterschreiben, „Alles zeigen“, „Zum Anfang“, Übersicht,
    /// Textfeld, Export, schließen und wieder öffnen.
    func testBoard() throws {
        let canvas = openNewBoard("Tafel")
        let folder = try boardFolder()
        let more = app.buttons["editor.more"]
        let minimap = element("board.minimapView")
        XCTAssertEqual(boardBackground(in: folder), "dotted", "Der im Formular gewählte Hintergrund gilt")
        XCTAssertEqual(boardFields(in: folder)["coverColorHex"] as? String, "#1D9E75", "Die im Formular gewählte Farbe gilt")
        XCTAssertEqual(boardZoom(), 100, "Ein neues Whiteboard beginnt in natürlicher Größe")
        XCTAssertTrue(minimap.waitForExistence(timeout: 5), "Die kleine Übersicht fehlt")
        XCTAssertEqual(minimap.value as? String, "Leer")
        XCTAssertFalse(element("page.indicator").exists, "Ein Whiteboard hat keine Seiten")
        shot("60-Whiteboard-leer")

        // Ein leeres Whiteboard meldet, dass es nichts zu exportieren gibt.
        tap(more)
        tap(app.buttons["editor.export"])
        let notice = app.alerts.firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 8), "Der Hinweis zum leeren Whiteboard fehlt")
        XCTAssertTrue(notice.staticTexts["Dieses Whiteboard ist leer. Es gibt nichts zu exportieren."].exists)
        tapInAlert(notice.buttons["OK"])
        XCTAssertTrue(notice.waitForNonExistence(timeout: 5))

        if !isPhone {
            // Schreiben am Anfang der Fläche.
            draw(on: canvas, (CGVector(dx: 0.35, dy: 0.40), CGVector(dx: 0.55, dy: 0.44)))
            draw(on: canvas, (CGVector(dx: 0.35, dy: 0.50), CGVector(dx: 0.50, dy: 0.58)))
            XCTAssertTrue(waitUntil(timeout: 10) { !self.boardTiles(in: folder).isEmpty }, "Geschriebenes liegt als Kachel in der Ablage")
            XCTAssertTrue(waitUntil(timeout: 10) { self.boardFields(in: folder)["occupied"] != nil }, "Der belegte Bereich steht in der Beschreibung")
            XCTAssertTrue(waitUntil { (minimap.value as? String) == "Ausschnitt im belegten Bereich" })
            tap(app.buttons["editor.undo"])
            tap(app.buttons["editor.redo"])
            // Mit dem Finger verschieben geht, wenn der Finger nicht zeichnet.
            tap(app.buttons["tool.finger"])
        }

        // Wechsel in den Hintergrund: Das Whiteboard speichert und steht danach unverändert da.
        XCTAssertTrue(sendToBackground(), "Die App ist nicht in den Hintergrund gegangen")
        app.activate()
        XCTAssertTrue(minimap.waitForExistence(timeout: 10), "Nach der Rückkehr steht das Whiteboard wieder da")
        XCTAssertEqual(boardZoom(), 100)

        // Über den Rand des Belegten hinaus: Die Fläche hört nicht auf.
        panBoard(canvas, times: 2)
        if !isPhone {
            XCTAssertTrue(waitUntil { (minimap.value as? String) == "Ausschnitt neben dem belegten Bereich" }, "Der Ausschnitt liegt neben dem Geschriebenen")
            // Tipp in die Übersicht, dorthin, wo das Geschriebene liegt: Der Ausschnitt springt zurück.
            minimap.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5)).tap()
            XCTAssertTrue(waitUntil { (minimap.value as? String) == "Ausschnitt im belegten Bereich" }, "Tippen in die Übersicht versetzt den Ausschnitt")
            panBoard(canvas, times: 2)
            tap(app.buttons["tool.finger"])
            draw(on: canvas, (CGVector(dx: 0.50, dy: 0.45), CGVector(dx: 0.70, dy: 0.50)))
            XCTAssertTrue(
                waitUntil(timeout: 10) { self.boardTiles(in: folder).contains { $0.x >= 1 } },
                "Der Strich jenseits des bisherigen Rands liegt in einer weiteren Kachel"
            )
            shot("61-Whiteboard-geschrieben")
        }

        // Textfeld an beliebiger Stelle.
        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.text"])
        typeIntoNewTextBox("Idee")
        let elements = folder.appendingPathComponent("Elemente", isDirectory: true)
        XCTAssertTrue(
            waitUntil(timeout: 10) { ((try? FileManager.default.contentsOfDirectory(atPath: elements.path)) ?? []).count == 1 },
            "Das Textfeld liegt als eigene Datei in der Ablage"
        )
        XCTAssertTrue(element("element.text").exists)

        // „Alles zeigen“ und „Zum Anfang“.
        if isPhone {
            canvas.pinch(withScale: 0.5, velocity: -1)
            if !waitUntil(timeout: 4, { self.boardZoom() < 100 }) {
                // Unter Last verschluckt der Simulator die Geste gelegentlich; ein zweiter Versuch entscheidet.
                canvas.pinch(withScale: 0.5, velocity: -1)
            }
            XCTAssertTrue(waitUntil { self.boardZoom() < 100 }, "Spreizen und Zusammenziehen zoomt")
            tap(app.buttons["board.showAll"])
            XCTAssertTrue(waitUntil { self.boardZoom() == 100 }, "„Alles zeigen“ vergrößert nicht über die natürliche Größe")
        } else {
            tap(app.buttons["board.showAll"])
            XCTAssertTrue(waitUntil { self.boardZoom() < 100 && self.boardZoom() > 0 }, "„Alles zeigen“ passt den belegten Bereich in den Bildschirm")
            XCTAssertEqual(minimap.value as? String, "Ausschnitt im belegten Bereich")
            shot("62-Whiteboard-alles")
        }
        tap(app.buttons["board.home"])
        XCTAssertTrue(waitUntil { self.boardZoom() == 100 }, "„Zum Anfang“ zeigt die Mitte in natürlicher Größe")
        tap(app.buttons["board.showAll"])

        // Die Übersicht lässt sich ausblenden.
        tap(app.buttons["board.minimap"])
        XCTAssertTrue(minimap.waitForNonExistence(timeout: 5), "Die Übersicht lässt sich ausblenden")
        tap(app.buttons["board.minimap"])
        XCTAssertTrue(minimap.waitForExistence(timeout: 5))

        // Export: Teilen-Blatt.
        tap(more)
        tap(app.buttons["editor.export"])
        closeShareSheet()

        // Schließen und wieder öffnen: Inhalt und Lage unverändert.
        let zoom = boardZoom()
        leaveEditor()
        let card = app.buttons["note.Tafel"]
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        XCTAssertTrue(
            waitUntil(timeout: 10) { FileManager.default.fileExists(atPath: folder.appendingPathComponent("vorschau.jpg").path) },
            "Die Karte bekommt das Vorschaubild des belegten Bereichs"
        )
        let before = boardContent(in: folder)
        XCTAssertGreaterThanOrEqual(before.count, isPhone ? 2 : 4)
        shot("63-Whiteboard-Karte")
        tap(card)
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        XCTAssertTrue(waitUntil { self.boardZoom() == zoom }, "Das Whiteboard öffnet sich mit dem zuletzt gezeigten Ausschnitt")
        XCTAssertTrue(element("element.text").waitForExistence(timeout: 8), "Das Textfeld steht an seiner Stelle im Ausschnitt")
        leaveEditor()
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(boardContent(in: folder), before, "Öffnen und Schließen ändert nichts am Inhalt")

        // Bearbeiten in der Bibliothek: Hintergrund.
        choose("Bearbeiten", for: card)
        choosePickerValue("Kariert", in: "note.form.background")
        saveForm()
        XCTAssertTrue(waitUntil { self.boardBackground(in: folder) == "squared" }, "Der Hintergrund lässt sich in der Bibliothek ändern")
    }

    /// SW-87: Auf dem iPad liegen Bedienzeile und Übersicht unter der Stiftleiste, quer und hoch, ohne etwas zu verdecken; auf dem iPhone bleiben sie unten.
    func testBoardBarsOnTop() throws {
        let canvas = openNewBoard("Leisten")
        let home = app.buttons["board.home"], minimap = element("board.minimapView"), window = app.windows.firstMatch
        XCTAssertTrue(minimap.waitForExistence(timeout: 8))
        guard !isPhone else {
            XCTAssertGreaterThan(home.frame.minY, window.frame.height * 0.8, "Auf dem iPhone bleibt die Bedienzeile unten")
            XCTAssertGreaterThan(minimap.frame.minY, window.frame.height * 0.6)
            return
        }
        /// Prüft die Lage der Leisten in der gezeigten Ausrichtung.
        ///
        /// - Parameter name: Ausrichtung, für die Meldung.
        func check(_ name: String) {
            let tools = app.buttons["tool.eraser"].frame
            XCTAssertGreaterThanOrEqual(home.frame.minY, tools.maxY, "\(name): Die Bedienzeile liegt unter der Stiftleiste")
            XCTAssertGreaterThanOrEqual(minimap.frame.minY, tools.maxY, "\(name): Die Übersicht liegt unter der Stiftleiste")
            XCTAssertLessThan(minimap.frame.maxY, window.frame.height * 0.35, "\(name): Beides liegt oben, fern der Hand")
            XCTAssertFalse(minimap.frame.intersects(app.buttons["board.minimap"].frame), "\(name): Bedienzeile und Übersicht liegen nebeneinander")
            // Der Hinweis beim Einfügen steht daneben oder darunter.
            pickInRing("ring.shape.ellipse") { tap(app.buttons["tool.ring"]) }
            let hint = app.staticTexts["symbol.hint"], cancel = app.buttons["symbol.cancel"]
            XCTAssertTrue(hint.waitForExistence(timeout: 8))
            for frame in [hint.frame, cancel.frame] {
                XCTAssertFalse(frame.intersects(minimap.frame) || frame.intersects(home.frame), "\(name): Der Hinweis überdeckt etwas: \(frame)")
            }
            tap(cancel)
            XCTAssertTrue(hint.waitForNonExistence(timeout: 8))
        }
        check("quer")
        shot("162-Whiteboard-Leisten-oben")
        // Die Übersicht bleibt bedienbar: Ziehen versetzt den Ausschnitt.
        draw(on: canvas, (CGVector(dx: 0.35, dy: 0.50), CGVector(dx: 0.55, dy: 0.54)))
        XCTAssertTrue(waitUntil { (minimap.value as? String) == "Ausschnitt im belegten Bereich" })
        minimap.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 0.1, thenDragTo: minimap.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.05))
        )
        XCTAssertTrue(waitUntil { (minimap.value as? String) == "Ausschnitt neben dem belegten Bereich" }, "Ziehen in der Übersicht versetzt den Ausschnitt")
        XCUIDevice.shared.orientation = .portrait
        addTeardownBlock {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        XCTAssertTrue(waitUntil { window.frame.height > window.frame.width })
        Thread.sleep(forTimeInterval: 1.5)
        check("hoch")
        shot("163-Whiteboard-Leisten-hoch")
        XCUIDevice.shared.orientation = .landscapeLeft
    }

    /// Dialoge des Whiteboards: Menüs, Hintergrund, Bild- und Dateiauswahl, Teilen-Blatt und die runde Stiftpalette.
    func testDialogBoard() throws {
        let canvas = openNewBoard("Dialoge", background: "Blanko")
        let folder = try boardFolder()
        let insert = app.buttons["editor.insert"]
        let more = app.buttons["editor.more"]
        let image = try writeSampleImage(named: "Schreibwerk-Tafelbild")
        addTeardownBlock {
            try? FileManager.default.removeItem(at: image)
        }

        // Menüs ohne Auswahl schließen.
        tap(insert)
        dismissWithoutChoice(app.buttons["insert.text"])
        XCTAssertFalse(element("element.text").exists, "Ohne Auswahl entsteht kein Textfeld")
        tap(more)
        dismissWithoutChoice(app.buttons["editor.export"])

        // Jeder Hintergrund.
        for (label, stored) in [("Kariert", "squared"), ("Gepunktet", "dotted"), ("Blanko", "blank")] {
            tap(more)
            tap(app.buttons["Hintergrund"])
            tap(app.buttons[label])
            XCTAssertTrue(waitUntil(timeout: 8) { self.boardBackground(in: folder) == stored }, "Der Hintergrund „\(label)“ gilt für die Fläche")
        }

        // „Foto“: Bildauswahl öffnen und abbrechen.
        tap(insert)
        tap(app.buttons["insert.photo"])
        let cancelPhotos = app.buttons[SystemNames.photosCancel]
        XCTAssertTrue(cancelPhotos.waitForExistence(timeout: 30), "Die Bildauswahl erscheint nicht")
        cancelPhotos.tap()
        XCTAssertTrue(cancelPhotos.waitForNonExistence(timeout: 10), "„Abbrechen“ schließt die Bildauswahl")
        XCTAssertFalse(element("element.image").exists, "Ohne Auswahl wird kein Bild eingefügt")

        // „Bild aus Dateien“: abbrechen, dann ein Bild wählen.
        tap(insert)
        tap(app.buttons["insert.file"])
        cancelFilePicker()
        XCTAssertFalse(element("element.image").exists, "Ohne Auswahl wird kein Bild eingefügt")
        tap(insert)
        tap(app.buttons["insert.file"])
        tapLocalFile("Schreibwerk-Tafelbild")
        XCTAssertTrue(element("element.image").waitForExistence(timeout: 20), "Das gewählte Bild liegt auf der Fläche")
        shot("64-Whiteboard-Bild")

        // „Als PDF exportieren“: Teilen-Blatt schließen; ein Ziel wählen.
        tap(more)
        tap(app.buttons["editor.export"])
        closeShareSheet()
        tap(more)
        tap(app.buttons["editor.export"])
        let copy = app.cells.matching(NSPredicate(format: "label == 'Kopieren'")).firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout: 30), "Das Ziel „Kopieren“ fehlt im Teilen-Blatt")
        copy.tap()
        XCTAssertTrue(app.buttons[SystemNames.shareClose].waitForNonExistence(timeout: 15), "Nach „Kopieren“ schließt sich das Teilen-Blatt")

        guard !isPhone else {
            return
        }
        // Runde Stiftpalette: über den Knopf und über den langen Druck; ohne Einträge für Aufträge.
        tap(app.buttons["pen.0"])
        draw(on: canvas, (CGVector(dx: 0.25, dy: 0.30), CGVector(dx: 0.45, dy: 0.34)))
        checkRing(
            open: { self.tap(self.app.buttons["tool.ring"]) }, undone: { self.app.buttons["editor.redo"].isEnabled },
            redone: { !self.app.buttons["editor.redo"].isEnabled }
        )
        let press = { canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.7)).press(forDuration: 1.0) }
        press()
        XCTAssertTrue(app.buttons["ring.pen.0"].waitForExistence(timeout: 8), "Ein langer Druck öffnet die Stiftpalette an der Stelle")
        for identifier in ["ring.assignment", "ring.delegation", "ring.slip"] {
            XCTAssertFalse(app.buttons[identifier].exists, "\(identifier) gibt es auf dem Whiteboard nicht")
        }
        closeRing()
        // Formen: an der Stelle des langen Drucks, über den Knopf nach einem Tipp.
        for (index, outline) in ["ring.shape.rectangle", "ring.shape.ellipse"].enumerated() {
            pickInRing(outline, open: press)
            XCTAssertTrue(waitUntil(timeout: 10) { self.storedFiles(in: folder, named: "Formen") == index + 1 }, "\(outline) liegt auf der Fläche")
        }
        pickInRing("ring.shape.ellipse") { tap(app.buttons["tool.ring"]) }
        tap(app.buttons["symbol.cancel"])
        XCTAssertTrue(waitUntil(timeout: 10) { self.boardTiles(in: folder).count == 1 }, "Der lange Druck hinterlässt keinen Punkt in einer weiteren Kachel")
    }
}
