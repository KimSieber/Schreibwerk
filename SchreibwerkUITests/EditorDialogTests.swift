//
//  EditorDialogTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.1)
//
//  Zweck: Oberflächentests der Dialoge des Editors – Menüs „Einfügen“ und
//  „Seite und Export“, Fenster der Stiftleiste, runde Stiftpalette, Fenster
//  eines Auftrags, Kontextmenü und Rückfrage der Seitenübersicht sowie die
//  Hinweise, wenn ein anderes Gerät die geöffnete Notiz ändert. Welcher
//  Test welches Bedienelement belegt, steht in
//  `Werkzeuge/Pruefung/dialoge.json`.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen), DialogSupport,
//  IdleWait.
//

import XCTest

extension SchreibwerkUITests {
    /// Liest die Beschreibung einer Seite aus der Test-Ablage.
    ///
    /// - Parameters:
    ///   - index: Stelle der Seite in der Notiz, ab 0.
    ///   - folder: Ordner der Notiz.
    /// - Returns: Felder der Seitenbeschreibung; leer, solange die Datei fehlt.
    func storedPage(_ index: Int, in folder: URL) -> [String: Any] {
        guard let noteData = try? Data(contentsOf: folder.appendingPathComponent("notiz.json")),
              let note = try? JSONSerialization.jsonObject(with: noteData) as? [String: Any],
              let pages = note["pageIDs"] as? [String], pages.indices.contains(index),
              let data = try? Data(contentsOf: folder.appendingPathComponent("Seiten/\(pages[index])/seite.json")),
              let page = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return page
    }

    /// Wartet, bis das Papier einer Seite in der Ablage einen Wert hat.
    ///
    /// - Parameters:
    ///   - key: `style` oder `format`.
    ///   - value: erwarteter Wert, wie ihn die Ablage schreibt.
    ///   - folder: Ordner der Notiz.
    /// - Returns: `true`, wenn die erste Seite den Wert innerhalb von acht Sekunden trägt.
    func waitForPaper(_ key: String, _ value: String, in folder: URL) -> Bool {
        waitUntil(timeout: 8) {
            ((self.storedPage(0, in: folder)["paper"] as? [String: Any])?[key] as? String) == value
        }
    }

    /// Öffnet das Kontextmenü einer Miniatur der Seitenübersicht und schließt es ohne Auswahl.
    ///
    /// - Parameter page: Seitenzahl der Miniatur.
    func dismissPageMenu(page: Int) {
        let cell = app.buttons["overview.page.\(page)"]
        XCTAssertTrue(cell.waitForExistence(timeout: 5), "Miniatur \(page) fehlt")
        IdleWait.install()
        IdleWait.isSkipped = true
        cell.press(forDuration: 1.0)
        let entry = app.buttons["Seite duplizieren"].firstMatch
        let isShown = entry.waitForExistence(timeout: 8)
        Thread.sleep(forTimeInterval: 0.6)
        let frame = isShown ? entry.frame : .zero
        let window = app.windows.firstMatch
        let screen = window.frame
        window.coordinate(withNormalizedOffset: CGVector(dx: frame.midX < screen.midX ? 0.93 : 0.07, dy: frame.midY < screen.midY ? 0.90 : 0.13)).tap()
        let isGone = entry.waitForNonExistence(timeout: 5)
        Thread.sleep(forTimeInterval: 0.6)
        IdleWait.isSkipped = false
        XCTAssertTrue(isShown, "Kontextmenü der Miniatur fehlt")
        XCTAssertTrue(isGone, "Kontextmenü schließt sich nicht")
    }

    /// Menüs „Einfügen“ und „Seite und Export“: jeder Eintrag, jede Lineatur, jedes Format, Schließen ohne Auswahl.
    func testDialogEditorMenus() throws {
        _ = openNewNotebook("Menü")
        let folder = try XCTUnwrap(try noteFolders().first)
        let insert = app.buttons["editor.insert"]
        let more = app.buttons["editor.more"]

        // „Einfügen“ ohne Auswahl schließen.
        tap(insert)
        dismissWithoutChoice(app.buttons["insert.text"])
        XCTAssertFalse(element("element.text").exists, "Ohne Auswahl entsteht kein Textfeld")

        // „Seite und Export“ ohne Auswahl schließen.
        tap(more)
        dismissWithoutChoice(app.buttons["editor.export"])

        // Jede Lineatur.
        for (label, stored) in [("Liniert", "lined"), ("Kariert", "squared"), ("Gepunktet", "dotted"), ("Blanko", "blank")] {
            tap(more)
            tap(app.buttons["Lineatur"])
            tap(app.buttons[label])
            XCTAssertTrue(waitForPaper("style", stored, in: folder), "Die Lineatur „\(label)“ gilt für die Seite")
        }

        // Jedes Format.
        for (label, stored) in [("A4 quer", "a4Landscape"), ("A5 hoch", "a5Portrait"), ("Letter hoch", "letterPortrait"), ("Quadrat", "square"), ("A4 hoch", "a4Portrait")] {
            tap(more)
            tap(app.buttons["Format"])
            tap(app.buttons[label])
            XCTAssertTrue(waitForPaper("format", stored, in: folder), "Das Format „\(label)“ gilt für die Seite")
        }
        shot("42-Menue-Seite")
    }

    /// Fenster des Stifts und des Radierers, Menü „Stift hinzufügen“ und die runde Stiftpalette (nur iPad).
    func testDialogPenTools() throws {
        try XCTSkipIf(isPhone, "Die Stiftleiste gibt es nur auf dem iPad")
        let canvas = openNewNotebook("Stifte")
        let outside = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.9))

        // Fenster des Stifts: Art, Farbe, Stärke.
        tap(app.buttons["pen.1"])
        tap(app.buttons["pen.1"])
        XCTAssertTrue(element("pen.editor.kind").waitForExistence(timeout: 8), "Fenster des Stifts fehlt")
        choosePickerValue("Kugelschreiber", in: "pen.editor.kind")
        XCTAssertTrue(waitForLabel("Kugelschreiber", of: app.buttons["pen.1"]), "Die Stiftart gilt für den Stift")
        tap(app.buttons["color.9"])
        XCTAssertTrue(app.buttons["color.9"].isSelected, "Die gewählte Farbe ist markiert")
        XCTAssertFalse(app.buttons["color.0"].isSelected)
        let width = moveSlider("pen.editor.width", to: 0.9)
        shot("43-Fenster-Stift")

        // Schließen durch Tipp daneben; die Einstellungen bleiben.
        outside.tap()
        XCTAssertTrue(element("pen.editor.kind").waitForNonExistence(timeout: 8), "Das Fenster schließt sich durch Tipp daneben")
        tap(app.buttons["pen.1"])
        XCTAssertTrue(app.buttons["color.9"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["color.9"].isSelected, "Die Farbe ist gemerkt")
        XCTAssertEqual(app.sliders["pen.editor.width"].value as? String, width, "Die Stärke ist gemerkt")

        // „Stift entfernen“.
        XCTAssertTrue(app.buttons["pen.3"].exists)
        tap(app.buttons["pen.editor.remove"])
        XCTAssertTrue(app.buttons["pen.3"].waitForNonExistence(timeout: 8), "Der Stift ist entfernt")
        if element("pen.editor.kind").exists {
            outside.tap()
        }
        XCTAssertTrue(element("pen.editor.kind").waitForNonExistence(timeout: 8))

        // „Stift hinzufügen“: ohne Auswahl schließen, dann jede Art.
        let add = app.buttons["pen.add"]
        tap(add)
        dismissWithoutChoice(app.buttons["pen.add.watercolor"])
        XCTAssertFalse(app.buttons["pen.3"].exists, "Ohne Auswahl kommt kein Stift hinzu")
        let kinds = [
            ("fountainPen", "Füller"), ("fineliner", "Fineliner"), ("ballpoint", "Kugelschreiber"), ("pencil", "Bleistift"),
            ("crayon", "Buntstift"), ("watercolor", "Aquarell"), ("highlighter", "Textmarker"), ("calligraphy", "Kalligrafiefeder"),
        ]
        for (index, kind) in kinds.enumerated() {
            tap(add)
            tap(app.buttons["pen.add." + kind.0])
            let pen = app.buttons["pen.\(3 + index)"]
            XCTAssertTrue(pen.waitForExistence(timeout: 8), "Stift \(kind.1) fehlt")
            XCTAssertEqual(pen.label, kind.1)
            XCTAssertTrue(pen.isSelected, "Der neue Stift ist gewählt")
        }

        // Fenster des Radierers: Arbeitsweise und Breite.
        tap(app.buttons["tool.eraser"])
        tap(app.buttons["tool.eraser"])
        XCTAssertTrue(element("eraser.mode").waitForExistence(timeout: 8), "Fenster des Radierers fehlt")
        XCTAssertFalse(app.sliders["eraser.width"].exists, "Ganze Striche brauchen keine Breite")
        tap(app.buttons["Punktgenau"])
        moveSlider("eraser.width", to: 0.8)
        shot("44-Fenster-Radierer")
        tap(app.buttons["Ganze Striche"])
        XCTAssertTrue(app.sliders["eraser.width"].waitForNonExistence(timeout: 8))
        outside.tap()
        XCTAssertTrue(element("eraser.mode").waitForNonExistence(timeout: 8), "Das Fenster schließt sich durch Tipp daneben")

        // Runde Stiftpalette: Stift, Farbe, Stärke, Rückgängig, Wiederholen, Schließen.
        tap(app.buttons["pen.0"])
        draw(on: canvas, (CGVector(dx: 0.25, dy: 0.30), CGVector(dx: 0.55, dy: 0.34)))
        tap(app.buttons["tool.ring"])
        XCTAssertTrue(app.buttons["ring.pen.0"].waitForExistence(timeout: 8), "Stiftpalette fehlt")
        tap(app.buttons["ring.pen.2"])
        XCTAssertTrue(app.buttons["ring.pen.2"].isSelected)
        tap(app.buttons["ring.color.5"])
        XCTAssertTrue(app.buttons["ring.color.5"].isSelected, "Die gewählte Farbe ist markiert")
        moveSlider("ring.width", to: 0.8)
        tap(app.buttons["ring.undo"])
        XCTAssertTrue(waitUntil { self.app.buttons["editor.redo"].isEnabled }, "„Rückgängig“ der Palette nimmt den Strich zurück")
        tap(app.buttons["ring.redo"])
        XCTAssertTrue(waitUntil { !self.app.buttons["editor.redo"].isEnabled }, "„Wiederholen“ der Palette bringt den Strich zurück")
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["ring.pen.0"].waitForNonExistence(timeout: 8), "Die Palette schließt sich durch Tipp daneben")
        XCTAssertTrue(app.buttons["pen.2"].isSelected, "Der in der Palette gewählte Stift gilt")
    }

    /// Fenster eines Auftrags: Datum, Schließen ohne „Fertig“, „Abbrechen“ und „Entfernen“ mit Rückfrage; Auswahl ohne Wahl schließen.
    func testDialogAssignmentWindow() {
        let canvas = openNewNotebook("Fenster")
        let sign = element("assignment.sign.1")

        // Stiftpalette bzw. Auswahl ohne Wahl schließen: kein Auftrag.
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.30)).press(forDuration: 1.0)
        XCTAssertTrue(app.buttons["ring.assignment"].waitForExistence(timeout: 8))
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["ring.assignment"].waitForNonExistence(timeout: 8), "Die Auswahl schließt sich durch Tipp daneben")
        XCTAssertFalse(sign.exists, "Ohne Wahl entsteht kein Auftrag")

        // Neuer Auftrag mit Datum.
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.30)).press(forDuration: 1.0)
        tap(app.buttons["ring.assignment"])
        let hasDate = app.switches["assignment.hasDate"]
        XCTAssertTrue(hasDate.waitForExistence(timeout: 8), "Fenster des Auftrags fehlt")
        XCTAssertFalse(element("assignment.date").exists, "Ohne Datum gibt es keine Datumswahl")
        hasDate.switches.firstMatch.tap()
        XCTAssertTrue(element("assignment.date").waitForExistence(timeout: 8), "Datumswahl fehlt")
        chooseAnotherDay()
        type("Bericht", into: "assignment.note")
        shot("45-Auftrag-Datum")
        finishAssignment()
        XCTAssertTrue(sign.waitForExistence(timeout: 8))
        XCTAssertTrue(waitForValue("Offen, Bericht", of: sign))
        openAssignmentList()
        XCTAssertTrue(app.buttons["assignments.entry.1"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["Ohne Datum"].exists, "Der Auftrag trägt ein Datum")
        tap(app.buttons["assignments.close"])
        XCTAssertTrue(app.buttons["assignments.close"].waitForNonExistence(timeout: 8))

        // Datum wieder abschalten.
        sign.tap()
        XCTAssertTrue(hasDate.waitForExistence(timeout: 8))
        XCTAssertEqual(hasDate.value as? String, "1", "Das Datum ist gemerkt")
        hasDate.switches.firstMatch.tap()
        XCTAssertTrue(element("assignment.date").waitForNonExistence(timeout: 8))
        finishAssignment()
        openAssignmentList()
        XCTAssertTrue(app.staticTexts["Ohne Datum"].waitForExistence(timeout: 8), "Das Datum ist entfernt")
        tap(app.buttons["assignments.close"])
        XCTAssertTrue(app.buttons["assignments.close"].waitForNonExistence(timeout: 8))

        // Schließen ohne „Fertig“ übernimmt die Eingaben.
        // Wo die Schreibmarke im gefüllten Feld steht, bestimmt das System; verglichen wird mit dem, was im Feld steht.
        sign.tap()
        type("neu", into: "assignment.note")
        let changed = element("assignment.note").value as? String ?? ""
        XCTAssertTrue(changed == "Berichtneu" || changed == "neuBericht", "Die Eingabe steht nicht im Feld: \(changed)")
        shot("46-Auftrag-Eingabe")
        closeAssignmentWindowWithoutButton()
        XCTAssertTrue(waitForValue("Offen, " + changed, of: sign), "Schließen ohne „Fertig“ übernimmt die Eingabe")

        // „Abbrechen“ verwirft die Eingaben eines vorhandenen Auftrags.
        sign.tap()
        type("weg", into: "assignment.note")
        XCTAssertTrue((element("assignment.note").value as? String ?? "").contains("weg"))
        tap(app.buttons["assignment.cancel"])
        XCTAssertTrue(app.buttons["assignment.cancel"].waitForNonExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(sign.value as? String, "Offen, " + changed, "„Abbrechen“ verwirft die Eingabe")

        // „Entfernen“: Rückfrage ohne Bestätigung, dann bestätigen.
        sign.tap()
        tap(app.buttons["assignment.remove"])
        dismissWithoutChoice(app.buttons["assignment.remove.confirm"])
        XCTAssertTrue(app.buttons["assignment.remove"].exists, "Ohne Bestätigung bleibt das Fenster offen")
        tap(app.buttons["assignment.remove"])
        tap(app.buttons["assignment.remove.confirm"])
        XCTAssertTrue(sign.waitForNonExistence(timeout: 8), "Der Auftrag ist entfernt")
        XCTAssertTrue(app.buttons["assignment.cancel"].waitForNonExistence(timeout: 8))
    }

    /// Wählt in der offenen Datumswahl des Auftragsfensters einen anderen Tag und schließt den Kalender.
    func chooseAnotherDay() {
        let field = element("assignment.date").buttons.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 8), "Feld der Datumswahl fehlt")
        let before = field.value as? String ?? ""
        field.tap()
        let next = app.buttons["DatePicker.NextMonth"]
        XCTAssertTrue(next.waitForExistence(timeout: 8), "Kalender fehlt")
        next.tap()
        let day = app.buttons.matching(NSPredicate(format: "label CONTAINS ' 15. '")).firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 8), "Tag im Kalender fehlt")
        day.tap()
        // Der Kalender reicht einen Tipp daneben an das weiter, was darunter liegt: Ein Tipp neben das Fenster
        // des Auftrags schlösse dieses mit. Deshalb in das Fenster tippen, an eine Stelle ohne Bedienelement.
        // Auf dem iPhone liegt das Fenster als Blatt unten; dort schließt ein Tipp weit oben nur den Kalender.
        if isPhone {
            dismissWithoutChoice(next)
        }
        let window = element("assignment.window")
        for offset in [CGVector(dx: 0.5, dy: 0.04), CGVector(dx: 0.5, dy: 0.97), CGVector(dx: 0.03, dy: 0.5)] where next.exists {
            window.coordinate(withNormalizedOffset: offset).tap()
            _ = next.waitForNonExistence(timeout: 3)
        }
        XCTAssertFalse(next.exists, "Der Kalender schließt sich nicht")
        XCTAssertTrue(field.waitForExistence(timeout: 8), "Das Fenster des Auftrags bleibt offen")
        XCTAssertNotEqual(field.value as? String ?? "", before, "Die Datumswahl zeigt den gewählten Tag")
        XCTAssertTrue((field.value as? String ?? "").hasPrefix("15."), "Gewählt ist der 15.")
    }

    /// Schließt das Fenster eines Auftrags ohne „Fertig“ und ohne „Abbrechen“: Tipp daneben (iPad) bzw. Wegwischen (iPhone).
    func closeAssignmentWindowWithoutButton() {
        let finish = app.buttons["assignment.finish"]
        XCTAssertTrue(finish.waitForExistence(timeout: 8))
        if app.keyboards.firstMatch.exists, isPhone {
            app.staticTexts["Auftrag"].firstMatch.tap()
        }
        // Auf dem iPad liegt unten die Bildschirmtastatur: der Tipp geht rechts oben neben das Fenster.
        let beside = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.3))
        if isPhone {
            swipeSheetAway(app.staticTexts["Auftrag"].firstMatch)
        } else {
            beside.tap()
        }
        if !finish.waitForNonExistence(timeout: 4), !isPhone {
            beside.tap()
        }
        XCTAssertTrue(finish.waitForNonExistence(timeout: 8), "Das Fenster schließt sich nicht ohne Knopf")
    }

    /// Seitenübersicht: Kontextmenü ohne Auswahl, „Nach hinten“, „Nach vorn“ und die Rückfrage vor dem Löschen ohne Bestätigung.
    func testDialogPageOverview() {
        _ = openNewNotebook("Seiten")
        let indicator = element("page.indicator")
        tap(app.buttons["page.add"])
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitForValue("3 / 3", of: indicator))
        // Auch die Seitenanzeige öffnet und schließt die Übersicht.
        tap(indicator)
        XCTAssertTrue(app.buttons["overview.page.3"].waitForExistence(timeout: 8), "Die Seitenanzeige öffnet die Übersicht")
        tap(indicator)
        XCTAssertTrue(app.buttons["overview.page.3"].waitForNonExistence(timeout: 8), "Die Seitenanzeige schließt die Übersicht")
        tap(app.buttons["page.overview"])
        XCTAssertTrue(app.buttons["overview.page.3"].waitForExistence(timeout: 8))

        dismissPageMenu(page: 3)
        XCTAssertTrue(app.buttons["overview.page.3"].exists)
        XCTAssertFalse(app.buttons["overview.page.4"].exists, "Ohne Auswahl geschieht nichts")

        choosePageMenu("Nach vorn", page: 3)
        XCTAssertTrue(waitForValue("2 / 3", of: indicator), "„Nach vorn“ rückt die gezeigte Seite eine Stelle vor")
        choosePageMenu("Nach hinten", page: 2)
        XCTAssertTrue(waitForValue("3 / 3", of: indicator), "„Nach hinten“ rückt die gezeigte Seite eine Stelle zurück")

        choosePageMenu("Seite löschen", page: 3)
        dismissWithoutChoice(app.buttons["overview.delete.confirm"])
        XCTAssertTrue(app.buttons["overview.page.3"].exists, "Ohne Bestätigung bleibt die Seite")
        XCTAssertTrue(waitForValue("3 / 3", of: indicator))
    }

    /// Hinweise des Editors, wenn ein anderes Gerät die geöffnete Notiz ändert: Seite gelöscht, Notiz im Papierkorb, Notiz gelöscht.
    func testDialogEditorNotices() throws {
        _ = openNewNotebook("Fern")
        let indicator = element("page.indicator")
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitForValue("2 / 2", of: indicator))
        let folder = try XCTUnwrap(try noteFolders().first)
        let files = FileManager.default
        XCTAssertTrue(waitUntil(timeout: 8) { self.storedPage(1, in: folder)["id"] != nil }, "Die zweite Seite liegt in der Ablage")
        Thread.sleep(forTimeInterval: 1.5)

        // Die gezeigte Seite wird woanders gelöscht.
        var removed = ""
        try rewriteNote(in: folder) { fields in
            var pages = fields["pageIDs"] as? [String] ?? []
            removed = pages.removeLast()
            fields["pageIDs"] = pages
        }
        try files.removeItem(at: folder.appendingPathComponent("Seiten/" + removed))
        let hint = app.alerts["Hinweis"]
        XCTAssertTrue(hint.waitForExistence(timeout: 30), "Die gelöschte Seite wird gemeldet")
        shot("46-Hinweis-Seite-geloescht")
        hint.buttons["OK"].tap()
        XCTAssertTrue(hint.waitForNonExistence(timeout: 8), "„OK“ schließt den Hinweis")
        XCTAssertTrue(waitForValue("1 / 1", of: indicator))

        // Die Notiz wird woanders in den Papierkorb gelegt: „Wiederherstellen“.
        let stamp = storageTimestamp()
        try rewriteNote(in: folder) { fields in
            fields["trashedAt"] = stamp
            fields["modifiedAt"] = stamp
        }
        let trashed = app.alerts["Notiz im Papierkorb"]
        XCTAssertTrue(trashed.waitForExistence(timeout: 30), "Der Papierkorb wird gemeldet")
        shot("47-Hinweis-Papierkorb")
        trashed.buttons["Wiederherstellen"].tap()
        XCTAssertTrue(trashed.waitForNonExistence(timeout: 8))
        XCTAssertTrue(waitUntil(timeout: 8) {
            guard let data = try? Data(contentsOf: folder.appendingPathComponent("notiz.json")),
                  let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return false
            }
            return fields["trashedAt"] == nil || fields["trashedAt"] is NSNull
        }, "„Wiederherstellen“ holt die Notiz aus dem Papierkorb")
        XCTAssertTrue(element("editor.canvas").exists, "Die Notiz bleibt offen")

        // Erneut in den Papierkorb: „Notiz schließen“.
        Thread.sleep(forTimeInterval: 1.5)
        let second = storageTimestamp()
        try rewriteNote(in: folder) { fields in
            fields["trashedAt"] = second
            fields["modifiedAt"] = second
        }
        XCTAssertTrue(trashed.waitForExistence(timeout: 30))
        trashed.buttons["Notiz schließen"].tap()
        XCTAssertTrue(element("editor.canvas").waitForNonExistence(timeout: 8), "„Notiz schließen“ verlässt die Notiz")

        // Zurückholen, öffnen und von außen löschen: „Behalten“.
        showSection("section.trash")
        tap(app.buttons["note.Fern"])
        tap(app.buttons["note.restore"])
        showSection("section.all")
        tap(app.buttons["note.Fern"])
        XCTAssertTrue(element("editor.canvas").waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1.5)
        try files.removeItem(at: folder)
        let deleted = app.alerts["Notiz gelöscht"]
        XCTAssertTrue(deleted.waitForExistence(timeout: 40), "Das Löschen wird gemeldet")
        shot("48-Hinweis-Notiz-geloescht")
        deleted.buttons["Behalten"].tap()
        XCTAssertTrue(deleted.waitForNonExistence(timeout: 8))
        XCTAssertTrue(waitUntil(timeout: 8) { files.fileExists(atPath: folder.appendingPathComponent("notiz.json").path) }, "„Behalten“ schreibt die Notiz zurück")
        XCTAssertTrue(element("editor.canvas").exists, "Die Notiz bleibt offen")

        // Erneut löschen: „Notiz schließen“.
        Thread.sleep(forTimeInterval: 1.5)
        try files.removeItem(at: folder)
        XCTAssertTrue(deleted.waitForExistence(timeout: 40))
        deleted.buttons["Notiz schließen"].tap()
        XCTAssertTrue(element("editor.canvas").waitForNonExistence(timeout: 8), "„Notiz schließen“ verlässt die Notiz")
        XCTAssertTrue(app.buttons["note.Fern"].waitForNonExistence(timeout: 8), "Die gelöschte Notiz steht nicht mehr in der Bibliothek")
    }

    /// Bildauswahl, Dateiauswahl, Teilen-Blatt, Farbauswahl und das Wegwischen der Auftragslisten.
    func testDialogPickers() throws {
        _ = openNewNotebook("Auswahl")
        let indicator = element("page.indicator")
        let insert = app.buttons["editor.insert"]
        let more = app.buttons["editor.more"]
        let image = try writeSampleImage(named: "Schreibwerk-Bild")
        let pdf = try writeSamplePDF(named: "Schreibwerk-Probe")
        addTeardownBlock {
            try? FileManager.default.removeItem(at: image)
            try? FileManager.default.removeItem(at: pdf)
        }

        // „Foto“: Bildauswahl öffnen und abbrechen.
        tap(insert)
        tap(app.buttons["insert.photo"])
        let cancelPhotos = app.buttons["Cancel"]
        XCTAssertTrue(cancelPhotos.waitForExistence(timeout: 30), "Die Bildauswahl erscheint nicht")
        shot("49-Bildauswahl")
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
        tapLocalFile("Schreibwerk-Bild")
        XCTAssertTrue(element("element.image").waitForExistence(timeout: 20), "Das gewählte Bild liegt auf der Seite")

        // „PDF als Seiten“: abbrechen, dann eine Datei wählen.
        tap(insert)
        tap(app.buttons["insert.pdf"])
        cancelFilePicker()
        XCTAssertTrue(waitForValue("1 / 1", of: indicator), "Ohne Auswahl kommt keine Seite hinzu")
        tap(insert)
        tap(app.buttons["insert.pdf"])
        tapLocalFile("Schreibwerk-Probe")
        XCTAssertTrue(waitUntil(timeout: 20) { (indicator.value as? String ?? "").hasSuffix("/ 2") }, "Die PDF-Seite hängt an der Notiz")

        // „Als PDF exportieren“: Teilen-Blatt schließen; ein Ziel wählen.
        tap(more)
        tap(app.buttons["editor.export"])
        let closeShare = app.buttons["header.closeButton"]
        XCTAssertTrue(closeShare.waitForExistence(timeout: 30), "Das Teilen-Blatt erscheint nicht")
        closeShare.tap()
        XCTAssertTrue(closeShare.waitForNonExistence(timeout: 10), "„Schließen“ schließt das Teilen-Blatt")
        tap(more)
        tap(app.buttons["editor.export"])
        let copy = app.cells.matching(NSPredicate(format: "label == 'Kopieren'")).firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout: 30), "Das Ziel „Kopieren“ fehlt im Teilen-Blatt")
        copy.tap()
        XCTAssertTrue(closeShare.waitForNonExistence(timeout: 15), "Nach „Kopieren“ schließt sich das Teilen-Blatt")

        // Listen der Aufträge wegwischen.
        openAssignmentList()
        // Die Titelleiste des Editors dahinter trägt denselben Titel; das Blatt ist die letzte.
        let titleBars = app.navigationBars.matching(identifier: "Auswahl")
        XCTAssertTrue(waitUntil { titleBars.count == 2 }, "Blatt mit den Listen fehlt")
        swipeSheetAway(titleBars.element(boundBy: 1))
        XCTAssertTrue(app.buttons["assignments.close"].waitForNonExistence(timeout: 8), "Die Listen lassen sich nicht wegwischen")

        // „Eigene Farbe“: Farbauswahl des Systems (nur iPad).
        if !isPhone {
            tap(app.buttons["pen.1"])
            tap(app.buttons["pen.1"])
            let first = app.buttons["color.0"]
            XCTAssertTrue(first.waitForExistence(timeout: 8), "Fenster des Stifts fehlt")
            let stored = first.label
            app.buttons["Eigene Farbe"].coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
            let color = app.otherElements["gelb 49"]
            XCTAssertTrue(color.waitForExistence(timeout: 15), "Die Farbauswahl erscheint nicht")
            shot("50-Farbauswahl")
            color.tap()
            XCTAssertTrue(waitUntil { first.label != stored }, "Die eigene Farbe steht vorn im Farbspeicher")
            dismissWithoutChoice(color)
            XCTAssertTrue(first.isSelected, "Die eigene Farbe gilt für den Stift")
        }
    }
}
