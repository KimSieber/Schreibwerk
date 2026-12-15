//
//  MindTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//
//  Zweck: Oberflächentests der Mindmap – anlegen, Unter- und Nachbarpunkt
//  (über die Leiste und über Tabulator- und Eingabetaste), Text,
//  verschieben, umhängen, einklappen, löschen mit Rückfrage, neu anordnen,
//  exportieren; dazu die Dialoge der Mindmap (Farbwahl, Schreibfeld für
//  Handschrift, Rückfrage, Einträge des Menüs).
//
//  Auf dem iPhone gibt es keine Stifteingabe: Dort entfällt das Schreibfeld
//  für die Handschrift eines Knotens; alles Übrige läuft auch dort.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen, DialogSupport,
//  Hilfen des Whiteboards).
//

import XCTest

extension SchreibwerkUITests {
    /// Legt eine Mindmap mit Titel und Farbe an und öffnet sie.
    ///
    /// - Parameter title: Titel der Mindmap; ihr Thema trägt ihn.
    /// - Returns: Zeichenfläche der geöffneten Mindmap.
    func openNewMindmap(_ title: String) -> XCUIElement {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.mindmap"])
        let field = app.textFields["note.form.title"]
        tap(field)
        field.typeText(title + "\n")
        tap(app.buttons["swatch.#7F77DD"])
        XCTAssertFalse(element("note.form.style").exists, "Eine Mindmap hat keine Lineatur und kein Format")
        saveForm()
        tap(app.buttons["note." + title])
        let canvas = element("board.canvas")
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "Die Fläche der Mindmap fehlt")
        return canvas
    }

    /// Knoten der geöffneten Mindmap mit einem Text.
    ///
    /// - Parameter text: Text des Knotens (für einen leeren Knoten „Neuer Punkt“).
    /// - Returns: erster passender Knoten.
    func mindNode(_ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "mind.node").matching(NSPredicate(format: "label == %@", text)).firstMatch
    }

    /// Knoten der geöffneten Mindmap, im freien Teil des Bildschirms.
    ///
    /// Liegt der Knoten außerhalb (auf dem iPhone ist eine Mindmap schnell
    /// breiter als der Bildschirm), zeigt „Alles zeigen“ die ganze Mindmap.
    ///
    /// - Parameter text: Text des Knotens.
    /// - Returns: der Knoten.
    func shownMindNode(_ text: String) -> XCUIElement {
        let node = mindNode(text)
        XCTAssertTrue(node.waitForExistence(timeout: 8), "Knoten fehlt: \(text)")
        let screen = app.windows.firstMatch.frame
        let free = CGRect(x: screen.minX + 8, y: screen.minY + 120, width: screen.width - 16, height: screen.height - 120 - (isPhone ? 190 : 110))
        if !free.contains(node.frame) {
            tap(app.buttons["board.showAll"])
            Thread.sleep(forTimeInterval: 0.8)
        }
        return node
    }

    /// Wählt einen Knoten der geöffneten Mindmap; danach steht die Leiste des Knotens da.
    ///
    /// - Parameter text: Text des Knotens.
    func selectMindNode(_ text: String) {
        let node = shownMindNode(text)
        node.tap()
        XCTAssertTrue(app.buttons["mind.addChild"].waitForExistence(timeout: 5), "Die Leiste des Knotens „\(text)“ fehlt")
    }

    /// Knoten einer Mindmap in der Test-Ablage.
    ///
    /// - Parameter folder: Ordner der Fläche.
    /// - Returns: Felder je Knotendatei.
    func mindNodes(in folder: URL) -> [[String: Any]] {
        let nodes = folder.appendingPathComponent("Knoten", isDirectory: true)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: nodes.path)) ?? []
        return names.filter { $0.hasSuffix(".json") }.compactMap { name in
            guard let data = try? Data(contentsOf: nodes.appendingPathComponent(name)) else {
                return nil
            }
            return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        }
    }

    /// Ein Knoten der Test-Ablage nach seinem Text.
    ///
    /// - Parameters:
    ///   - text: Text des Knotens.
    ///   - folder: Ordner der Fläche.
    /// - Returns: Felder der Knotendatei oder `nil`.
    func mindNode(_ text: String, in folder: URL) -> [String: Any]? {
        mindNodes(in: folder).first { $0["text"] as? String == text }
    }

    /// Texte der Knoten in der Test-Ablage.
    ///
    /// - Parameter folder: Ordner der Fläche.
    /// - Returns: Texte, alphabetisch.
    func mindTexts(in folder: URL) -> [String] {
        mindNodes(in: folder).compactMap { $0["text"] as? String }.sorted()
    }

    /// Tippt in das Eingabefeld des Knotens, der gerade bearbeitet wird.
    ///
    /// - Parameter text: Text; „\n“ legt einen Nachbarpunkt an, „\t“ einen Unterpunkt.
    func typeIntoMindNode(_ text: String) {
        let focused = NSPredicate(format: "identifier == 'mind.editor' AND hasKeyboardFocus == true")
        let field = app.textViews.matching(focused).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Eingabefeld des Knotens mit Tastatur fehlt")
        field.typeText(text)
    }

    /// Beendet die Texteingabe mit einem Tipp neben die Knoten.
    ///
    /// - Parameter canvas: Zeichenfläche.
    func endMindTyping(on canvas: XCUIElement) {
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.30)).tap()
        XCTAssertTrue(element("mind.editor").waitForNonExistence(timeout: 5), "Ein Tipp neben die Knoten beendet die Eingabe")
    }

    /// Zieht einen Knoten mit dem Finger an eine andere Stelle.
    ///
    /// - Parameters:
    ///   - node: Knoten.
    ///   - target: Ziel.
    func dragMindNode(_ node: XCUIElement, to target: XCUICoordinate) {
        XCTAssertTrue(node.waitForExistence(timeout: 8), "Knoten fehlt: \(node)")
        let start = node.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.15, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    /// Mindmap: anlegen, Unter- und Nachbarpunkt, Text, verschieben, umhängen, einklappen, löschen mit Rückfrage,
    /// neu anordnen, exportieren, schließen und wieder öffnen.
    func testMindmap() throws {
        let canvas = openNewMindmap("Urlaub")
        let folder = try boardFolder()
        let more = app.buttons["editor.more"]
        XCTAssertEqual(boardFields(in: folder)["kind"] as? String, "mindmap")
        XCTAssertEqual(boardFields(in: folder)["coverColorHex"] as? String, "#7F77DD", "Die im Formular gewählte Farbe gilt")
        XCTAssertTrue(mindNode("Urlaub").waitForExistence(timeout: 8), "Das Thema trägt den Titel")
        XCTAssertEqual(mindTexts(in: folder), ["Urlaub"], "Das Thema liegt als Knoten in der Ablage")
        XCTAssertFalse(element("mind.addChild").exists, "Ohne gewählten Knoten gibt es keine Leiste")
        XCTAssertFalse(element("page.indicator").exists, "Eine Mindmap hat keine Seiten")

        // Thema wählen: Die Leiste erscheint; das Thema lässt sich weder löschen noch einklappen.
        selectMindNode("Urlaub")
        XCTAssertTrue(app.buttons["mind.addChild"].waitForExistence(timeout: 5), "Die Leiste am gewählten Knoten fehlt")
        XCTAssertFalse(app.buttons["mind.delete"].isEnabled, "Das Thema lässt sich nicht löschen")
        XCTAssertFalse(app.buttons["mind.collapse"].isEnabled, "Ohne Unterpunkte gibt es nichts einzuklappen")
        XCTAssertEqual(app.buttons["mind.ink"].exists, !isPhone, "Handschrift im Knoten gibt es nur mit Stifteingabe")

        // Unterpunkt über die Leiste; Eingabetaste = Nachbarpunkt, Tabulator = Unterpunkt.
        tap(app.buttons["mind.addChild"])
        typeIntoMindNode("Strand\n")
        typeIntoMindNode("Berge\t")
        typeIntoMindNode("Gipfel")
        endMindTyping(on: canvas)
        XCTAssertTrue(mindNode("Strand").exists && mindNode("Berge").exists && mindNode("Gipfel").exists)
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindTexts(in: folder) == ["Berge", "Gipfel", "Strand", "Urlaub"] }, "Jeder Knoten liegt als eigene Datei in der Ablage")
        let topicID = mindNode("Urlaub", in: folder)?["id"] as? String
        let bergeID = mindNode("Berge", in: folder)?["id"] as? String
        XCTAssertNotNil(topicID)
        XCTAssertEqual(mindNode("Strand", in: folder)?["parentID"] as? String, topicID)
        XCTAssertEqual(mindNode("Berge", in: folder)?["parentID"] as? String, topicID, "Die Eingabetaste legt einen Nachbarpunkt an")
        XCTAssertEqual(mindNode("Gipfel", in: folder)?["parentID"] as? String, bergeID, "Die Tabulatortaste legt einen Unterpunkt an")
        XCTAssertNotNil(mindNode("Strand", in: folder)?["colorHex"], "Hauptäste bekommen eine Farbe")
        XCTAssertNotEqual(
            mindNode("Strand", in: folder)?["colorHex"] as? String, mindNode("Berge", in: folder)?["colorHex"] as? String, "Jeder Hauptast hat seine Farbe"
        )
        XCTAssertTrue(boardTiles(in: folder).isEmpty, "Tippen und Wählen zeichnet nichts auf die Fläche")
        shot("70-Mindmap-Knoten")

        // Die Eingabetaste im leeren neuen Knoten beendet die Reihe.
        selectMindNode("Strand")
        tap(app.buttons["mind.addSibling"])
        XCTAssertTrue(mindNode("Neuer Punkt").waitForExistence(timeout: 5), "Ein neuer Knoten zeigt den Platzhalter")
        typeIntoMindNode("\n")
        XCTAssertTrue(mindNode("Neuer Punkt").waitForNonExistence(timeout: 5), "Ein leer gebliebener neuer Knoten verschwindet wieder")
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindNodes(in: folder).count == 4 })

        // Nachbarpunkt über die Leiste, Text bearbeiten.
        selectMindNode("Strand")
        tap(app.buttons["mind.addSibling"])
        typeIntoMindNode("See")
        endMindTyping(on: canvas)
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindNode("See", in: folder)?["parentID"] as? String == topicID })
        selectMindNode("See")
        tap(app.buttons["mind.edit"])
        typeIntoMindNode("bad")
        endMindTyping(on: canvas)
        XCTAssertTrue(mindNode("Seebad").waitForExistence(timeout: 5), "Der Text des Knotens lässt sich ändern")
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindNode("Seebad", in: folder) != nil })
        // Ein Tipp auf den gewählten Knoten öffnet die Eingabe ebenfalls.
        selectMindNode("Seebad")
        mindNode("Seebad").tap()
        XCTAssertTrue(element("mind.editor").waitForExistence(timeout: 5), "Ein Tipp auf den gewählten Knoten beginnt die Eingabe")
        endMindTyping(on: canvas)

        // Rückgängig und Wiederherstellen: Anlegen und Text eines Knotens sind ein Schritt.
        tap(app.buttons["editor.undo"])
        XCTAssertTrue(mindNode("See").waitForExistence(timeout: 5), "„Rückgängig“ nimmt die Textänderung zurück")
        tap(app.buttons["editor.undo"])
        XCTAssertTrue(mindNode("See").waitForNonExistence(timeout: 5), "„Rückgängig“ nimmt den Knoten samt Text zurück")
        tap(app.buttons["editor.redo"])
        tap(app.buttons["editor.redo"])
        XCTAssertTrue(mindNode("Seebad").waitForExistence(timeout: 5), "„Wiederherstellen“ bringt Knoten und Text zurück")

        // Verschieben: Der Knoten bleibt, wo er losgelassen wird – auch wenn der Finger zeichnen darf.
        XCTAssertNil(mindNode("Seebad", in: folder)?["position"], "Neue Knoten sind selbsttätig angeordnet")
        dragMindNode(shownMindNode("Seebad"), to: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.80)))
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindNode("Seebad", in: folder)?["position"] != nil }, "Die von Hand gesetzte Lage steht in der Ablage")
        XCTAssertTrue(boardTiles(in: folder).isEmpty, "Auf einem Knoten wird nicht gezeichnet")
        shot("71-Mindmap-verschoben")

        // Umhängen: „Gipfel“ auf „Strand“ ziehen.
        let strandID = mindNode("Strand", in: folder)?["id"] as? String
        dragMindNode(shownMindNode("Gipfel"), to: mindNode("Strand").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        XCTAssertTrue(
            waitUntil(timeout: 10) { self.mindNode("Gipfel", in: folder)?["parentID"] as? String == strandID }, "Der Knoten hängt am Ziel"
        )

        // Einklappen und Ausklappen.
        selectMindNode("Strand")
        XCTAssertTrue(app.buttons["mind.collapse"].isEnabled)
        tap(app.buttons["mind.collapse"])
        XCTAssertTrue(mindNode("Gipfel").waitForNonExistence(timeout: 5), "Der eingeklappte Ast ist verborgen")
        XCTAssertEqual(mindNode("Strand").value as? String, "eingeklappt, 1 verborgen", "Der Knoten nennt die Zahl der verborgenen Unterpunkte")
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindNode("Strand", in: folder)?["isCollapsed"] as? Bool == true })
        shot("72-Mindmap-eingeklappt")
        tap(app.buttons["mind.collapse"])
        XCTAssertTrue(mindNode("Gipfel").waitForExistence(timeout: 5), "Ausklappen zeigt den Ast wieder")

        // Löschen: ein Blatt sofort, ein Knoten mit Unterpunkten erst nach der Rückfrage.
        selectMindNode("Berge")
        tap(app.buttons["mind.delete"])
        XCTAssertTrue(mindNode("Berge").waitForNonExistence(timeout: 5), "Ein Knoten ohne Unterpunkte verschwindet sofort")
        XCTAssertFalse(app.alerts.firstMatch.exists)
        selectMindNode("Strand")
        tap(app.buttons["mind.delete"])
        let question = app.alerts["Punkt mit Unterpunkten löschen?"]
        XCTAssertTrue(question.waitForExistence(timeout: 8), "Die Rückfrage vor dem Löschen fehlt")
        XCTAssertTrue(question.staticTexts["Unterpunkte, die mit gelöscht werden: 1"].exists)
        question.buttons["Abbrechen"].tap()
        XCTAssertTrue(question.waitForNonExistence(timeout: 5))
        XCTAssertTrue(mindNode("Strand").exists && mindNode("Gipfel").exists, "„Abbrechen“ löscht nichts")
        tap(app.buttons["mind.delete"])
        XCTAssertTrue(question.waitForExistence(timeout: 8))
        question.buttons["Löschen"].tap()
        XCTAssertTrue(mindNode("Strand").waitForNonExistence(timeout: 5), "„Löschen“ entfernt den Knoten")
        XCTAssertFalse(mindNode("Gipfel").exists, "… samt seinen Unterpunkten")
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindTexts(in: folder) == ["Seebad", "Urlaub"] }, "Die Dateien der gelöschten Knoten sind entfernt")
        tap(app.buttons["editor.undo"])
        XCTAssertTrue(mindNode("Gipfel").waitForExistence(timeout: 5), "„Rückgängig“ bringt den Ast zurück")
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindTexts(in: folder) == ["Gipfel", "Seebad", "Strand", "Urlaub"] })

        // Neu anordnen: Die von Hand gesetzte Lage verfällt – für einen Ast und für die ganze Mindmap.
        selectMindNode("Seebad")
        tap(more)
        tap(app.buttons["mind.rearrangeBranch"])
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindNode("Seebad", in: folder)?["position"] == nil }, "„Ast neu anordnen“ ordnet den gewählten Ast selbsttätig an")
        dragMindNode(shownMindNode("Seebad"), to: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.80)))
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindNode("Seebad", in: folder)?["position"] != nil })
        tap(more)
        tap(app.buttons["mind.rearrange"])
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindNode("Seebad", in: folder)?["position"] == nil }, "„Neu anordnen“ ordnet alle Knoten selbsttätig an")

        if !isPhone {
            // Freies Schreiben neben den Knoten.
            draw(on: canvas, (CGVector(dx: 0.15, dy: 0.72), CGVector(dx: 0.30, dy: 0.76)))
            XCTAssertTrue(waitUntil(timeout: 10) { !self.boardTiles(in: folder).isEmpty }, "Neben den Knoten lässt sich frei schreiben")
        }

        // Als Text kopieren.
        tap(more)
        tap(app.buttons["mind.copy"])
        let notice = app.alerts.firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 8), "Der Hinweis zur Zwischenablage fehlt")
        XCTAssertTrue(notice.staticTexts["Die Mindmap liegt als gegliederter Text in der Zwischenablage."].exists)
        notice.buttons["OK"].tap()
        XCTAssertTrue(notice.waitForNonExistence(timeout: 5))

        // Export: Teilen-Blatt.
        tap(more)
        tap(app.buttons["editor.export"])
        let closeShare = app.buttons["header.closeButton"]
        XCTAssertTrue(closeShare.waitForExistence(timeout: 30), "Das Teilen-Blatt erscheint nicht")
        closeShare.tap()
        XCTAssertTrue(closeShare.waitForNonExistence(timeout: 10))
        shot("73-Mindmap")

        // Schließen und wieder öffnen: Knoten unverändert; die Karte zeigt die Mindmap.
        leaveEditor()
        let card = app.buttons["note.Urlaub"]
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        XCTAssertTrue(
            waitUntil(timeout: 10) { FileManager.default.fileExists(atPath: folder.appendingPathComponent("vorschau.jpg").path) },
            "Die Karte bekommt das Vorschaubild der Mindmap"
        )
        let before = mindNodes(in: folder).map { NSDictionary(dictionary: $0) }
        shot("74-Mindmap-Karte")
        tap(card)
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        XCTAssertTrue(mindNode("Gipfel").waitForExistence(timeout: 8), "Die Knoten stehen nach dem Öffnen wieder da")
        leaveEditor()
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1.5)
        let after = mindNodes(in: folder).map { NSDictionary(dictionary: $0) }
        XCTAssertEqual(Set(after), Set(before), "Öffnen und Schließen ändert nichts an den Knoten")

        // Die Suche der Bibliothek findet den Text eines Knotens.
        let search = app.searchFields.firstMatch
        if search.waitForExistence(timeout: 5) {
            search.tap()
            search.typeText("Gipfel")
            XCTAssertTrue(card.waitForExistence(timeout: 8), "Die Suche findet die Mindmap über den Text eines Knotens")
        }
    }

    /// Dialoge der Mindmap: Menü „Hinzufügen“, Farbwahl, Schreibfeld für Handschrift, Rückfrage vor dem Löschen und die Einträge des Menüs.
    func testDialogMindmap() throws {
        let canvas = openNewMindmap("Dialoge")
        let folder = try boardFolder()
        let more = app.buttons["editor.more"]
        selectMindNode("Dialoge")
        tap(app.buttons["mind.addChild"])
        typeIntoMindNode("Farbe\t")
        typeIntoMindNode("Unten")
        endMindTyping(on: canvas)
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindNodes(in: folder).count == 3 })

        // Menü: ohne Auswahl schließen; „Ast neu anordnen“ gibt es nur mit einem gewählten Ast.
        selectMindNode("Dialoge")
        tap(more)
        XCTAssertFalse(app.buttons["mind.rearrangeBranch"].isEnabled, "Am Thema gibt es keinen Ast neu anzuordnen")
        dismissWithoutChoice(app.buttons["mind.rearrange"])

        // Farbwahl: ohne Wahl schließen, eine Kennfarbe wählen, zurücksetzen.
        selectMindNode("Unten")
        tap(app.buttons["mind.color"])
        XCTAssertFalse(app.buttons["mind.color.reset"].isEnabled, "Ohne eigene Farbe gibt es nichts zurückzusetzen")
        dismissWithoutChoice(app.buttons["mind.color.reset"])
        XCTAssertNil(mindNode("Unten", in: folder)?["colorHex"], "Ohne Wahl bleibt die Farbe des Asts")
        tap(app.buttons["mind.color"])
        tap(app.buttons["swatch.#E24B4A"])
        XCTAssertTrue(app.buttons["mind.color.reset"].waitForNonExistence(timeout: 5), "Die Wahl schließt die Farbwahl")
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindNode("Unten", in: folder)?["colorHex"] as? String == "#E24B4A" }, "Der Knoten trägt die gewählte Farbe")
        tap(app.buttons["mind.color"])
        tap(app.buttons["mind.color.reset"])
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindNode("Unten", in: folder)?["colorHex"] == nil }, "„Farbe zurücksetzen“ übernimmt wieder die Farbe des Asts")
        shot("75-Mindmap-Farbe")

        // Rückfrage vor dem Löschen: beide Knöpfe.
        selectMindNode("Farbe")
        tap(app.buttons["mind.delete"])
        let question = app.alerts["Punkt mit Unterpunkten löschen?"]
        XCTAssertTrue(question.waitForExistence(timeout: 8))
        question.buttons["Abbrechen"].tap()
        XCTAssertTrue(question.waitForNonExistence(timeout: 5))
        XCTAssertEqual(mindNodes(in: folder).count, 3, "„Abbrechen“ löscht nichts")

        if !isPhone {
            // Schreibfeld für die Handschrift eines Knotens: Abbrechen, Rückgängig, Leeren, Fertig.
            let nodes = folder.appendingPathComponent("Knoten", isDirectory: true)
            let inkFiles = { ((try? FileManager.default.contentsOfDirectory(atPath: nodes.path)) ?? []).filter { $0.hasSuffix(".data") } }
            selectMindNode("Unten")
            tap(app.buttons["mind.ink"])
            let pad = element("mind.ink.canvas")
            XCTAssertTrue(pad.waitForExistence(timeout: 8), "Das Schreibfeld fehlt")
            XCTAssertFalse(app.buttons["mind.ink.undo"].isEnabled)
            XCTAssertFalse(app.buttons["mind.ink.clear"].isEnabled)
            draw(on: pad, (CGVector(dx: 0.30, dy: 0.40), CGVector(dx: 0.60, dy: 0.45)))
            XCTAssertTrue(waitUntil { self.app.buttons["mind.ink.undo"].isEnabled }, "Mit dem ersten Strich lässt sich zurücknehmen")
            tap(app.buttons["mind.ink.cancel"])
            XCTAssertTrue(pad.waitForNonExistence(timeout: 5), "„Abbrechen“ schließt das Schreibfeld")
            Thread.sleep(forTimeInterval: 1)
            XCTAssertTrue(inkFiles().isEmpty, "„Abbrechen“ übernimmt nichts")

            tap(app.buttons["mind.ink"])
            XCTAssertTrue(pad.waitForExistence(timeout: 8))
            draw(on: pad, (CGVector(dx: 0.30, dy: 0.40), CGVector(dx: 0.60, dy: 0.45)))
            draw(on: pad, (CGVector(dx: 0.30, dy: 0.55), CGVector(dx: 0.55, dy: 0.60)))
            tap(app.buttons["mind.ink.undo"])
            XCTAssertTrue(app.buttons["mind.ink.undo"].isEnabled, "„Rückgängig“ nimmt nur den letzten Strich")
            tap(app.buttons["mind.ink.clear"])
            XCTAssertTrue(waitUntil { !self.app.buttons["mind.ink.clear"].isEnabled }, "„Leeren“ entfernt alle Striche")
            draw(on: pad, (CGVector(dx: 0.30, dy: 0.40), CGVector(dx: 0.60, dy: 0.45)))
            tap(app.buttons["mind.ink.done"])
            XCTAssertTrue(pad.waitForNonExistence(timeout: 5), "„Fertig“ schließt das Schreibfeld")
            XCTAssertTrue(waitUntil(timeout: 10) { inkFiles().count == 1 }, "Die Handschrift des Knotens liegt als eigene Zeichnungsdatei in der Ablage")
            XCTAssertTrue(waitUntil(timeout: 10) { self.mindNode("Unten", in: folder)?["inkSize"] != nil })
            XCTAssertTrue(boardTiles(in: folder).isEmpty, "Die Handschrift eines Knotens gehört nicht zur freien Handschrift der Fläche")
            shot("76-Mindmap-Handschrift")
            // Ohne Striche übernommen: Der Knoten verliert seine Handschrift.
            tap(app.buttons["mind.ink"])
            XCTAssertTrue(pad.waitForExistence(timeout: 8))
            tap(app.buttons["mind.ink.clear"])
            tap(app.buttons["mind.ink.done"])
            XCTAssertTrue(waitUntil(timeout: 10) { inkFiles().isEmpty }, "Ein leeres Schreibfeld entfernt die Handschrift")
        }

        selectMindNode("Farbe")
        tap(app.buttons["mind.delete"])
        XCTAssertTrue(question.waitForExistence(timeout: 8))
        question.buttons["Löschen"].tap()
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindNodes(in: folder).count == 1 }, "„Löschen“ entfernt den Knoten samt Unterpunkten")
    }
}
