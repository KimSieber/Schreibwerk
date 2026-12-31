//
//  AppendTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 19.12.2026 (v0.4.2)
//
//  Zweck: Oberflächentest zu „Lose Notiz einem Notizbuch hinzufügen“
//  (SW-43): der Weg über das Kontextmenü mit der Auswahl des Notizbuchs
//  (auch „Abbrechen“, Wegwischen und der leere Zustand), das Ziehen der
//  Notiz auf das Notizbuch, der Hinweis mit „Rückgängig“ und sein
//  Verschwinden, der Papierkorb und das Wiederherstellen. Geprüft wird
//  an der Oberfläche und in der Test-Ablage. Läuft auf iPad und iPhone.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen), DialogSupport,
//  LibraryDialogTests (addNotebook, showSection).
//

import XCTest

extension SchreibwerkUITests {
    /// Startet die App neu mit einer längeren Dauer des Hinweises nach dem Hinzufügen.
    ///
    /// - Parameter seconds: Sekunden, nach denen der Hinweis von selbst verschwindet.
    private func relaunch(noticeSeconds seconds: Int) {
        app.terminate()
        app.launchArguments += ["-UITestNoticeSeconds", String(seconds)]
        app.launch()
    }

    /// Legt über das Formular eine lose Notiz an, ohne sie zu öffnen.
    ///
    /// - Parameter title: Titel der Notiz.
    /// - Returns: Karte der Notiz.
    private func addLooseNote(_ title: String) -> XCUIElement {
        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.loose"])
        let field = app.textFields["note.form.title"]
        tap(field)
        field.typeText(title + "\n")
        saveForm()
        let card = app.buttons["note." + title]
        XCTAssertTrue(card.waitForExistence(timeout: 8), "Notiz \(title) fehlt")
        return card
    }

    /// Zahl der Seiten, die eine Notiz der Test-Ablage nennt, und ob sie im Papierkorb liegt.
    ///
    /// - Parameter title: Titel der Notiz.
    /// - Returns: Seitenzahl und Papierkorb; `nil`, wenn es die Notiz nicht gibt.
    /// - Throws: `XCTSkip`, wenn die Test-Ablage nicht erreichbar ist.
    private func storedNote(_ title: String) throws -> (pages: Int, isTrashed: Bool)? {
        for folder in try noteFolders() {
            guard let data = try? Data(contentsOf: folder.appendingPathComponent("notiz.json")),
                  let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any], fields["title"] as? String == title else {
                continue
            }
            return ((fields["pageIDs"] as? [Any])?.count ?? 0, fields["trashedAt"] != nil)
        }
        return nil
    }

    /// Wartet, bis eine Notiz der Test-Ablage einen Stand erreicht hat.
    ///
    /// - Parameters:
    ///   - title: Titel der Notiz.
    ///   - pages: erwartete Seitenzahl.
    ///   - isTrashed: erwartete Lage (Papierkorb oder nicht).
    ///   - message: Meldung, wenn der Stand ausbleibt.
    ///   - line: Zeile des Aufrufers.
    /// - Throws: `XCTSkip`, wenn die Test-Ablage nicht erreichbar ist.
    private func assertStored(_ title: String, pages: Int, isTrashed: Bool, _ message: String, line: UInt = #line) throws {
        let deadline = Date().addingTimeInterval(10)
        var found = try storedNote(title)
        while found?.pages != pages || found?.isTrashed != isTrashed, Date() < deadline {
            Thread.sleep(forTimeInterval: 0.3)
            found = try storedNote(title)
        }
        XCTAssertEqual(found?.pages, pages, message, line: line)
        XCTAssertEqual(found?.isTrashed, isTrashed, message, line: line)
    }

    /// Öffnet das Untermenü „Zu Notizbuch hinzufügen“ einer losen Notiz und wählt Verschieben oder Kopieren.
    ///
    /// - Parameters:
    ///   - item: Beschriftung des Eintrags, „Verschieben …“ oder „Kopieren …“ – Untermenüs im Kontextmenü geben Kennungen nicht weiter.
    ///   - card: Karte der Notiz.
    func chooseAppend(_ item: String, for card: XCUIElement) {
        choose("Zu Notizbuch hinzufügen", for: card)
        tap(app.buttons[item])
    }

    /// Lose Notiz einem Notizbuch hinzufügen: Kontextmenü mit Auswahl, Ziehen und Ablegen, Hinweis mit „Rückgängig“.
    func testAppendNoteToNotebook() throws {
        relaunch(noticeSeconds: 25)
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        let zettel = addLooseNote("Zettel")
        let append = app.buttons["note.append"]

        // Ohne Notizbuch: Die Auswahl sagt, was fehlt; „Abbrechen“ schließt sie.
        chooseAppend("Verschieben …", for: zettel)
        XCTAssertTrue(element("append.empty").waitForExistence(timeout: 8), "Ohne Notizbuch zeigt die Auswahl einen Hinweis")
        tap(app.buttons["append.cancel"])
        XCTAssertTrue(app.buttons["append.cancel"].waitForNonExistence(timeout: 8))

        let heft = addNotebook("Heft")
        try assertStored("Heft", pages: 1, isTrashed: false, "Das Notizbuch beginnt mit einer Seite")

        // Nur lose Notizen: Das Kontextmenü des Notizbuchs hat den Eintrag nicht.
        heft.press(forDuration: 1.0)
        XCTAssertTrue(app.buttons["Duplizieren"].waitForExistence(timeout: 8))
        XCTAssertFalse(append.exists, "Ein Notizbuch lässt sich keinem Notizbuch hinzufügen")
        dismissWithoutChoice(app.buttons["Duplizieren"])

        // Auswahl des Notizbuchs: „Abbrechen“ und Wegwischen ändern nichts.
        chooseAppend("Verschieben …", for: zettel)
        let target = app.buttons["append.target.Heft"]
        XCTAssertTrue(target.waitForExistence(timeout: 8), "Die Auswahl nennt das Notizbuch")
        tap(app.buttons["append.cancel"])
        XCTAssertTrue(target.waitForNonExistence(timeout: 8))
        chooseAppend("Verschieben …", for: zettel)
        swipeSheetAway(app.navigationBars["Zu Notizbuch hinzufügen"])
        XCTAssertTrue(target.waitForNonExistence(timeout: 8), "Die Auswahl lässt sich nicht wegwischen")
        XCTAssertTrue(zettel.exists)
        try assertStored("Heft", pages: 1, isTrashed: false, "Ohne Auswahl bleibt das Notizbuch, wie es ist")

        // Notizbuch wählen: Die Seite kommt ans Ende, die Notiz in den Papierkorb, der Hinweis erscheint.
        chooseAppend("Verschieben …", for: zettel)
        tap(target)
        let notice = element("append.notice")
        let undo = app.buttons["append.undo"]
        XCTAssertTrue(notice.waitForExistence(timeout: 10), "Der Hinweis „hinzugefügt“ fehlt")
        XCTAssertTrue(notice.label.contains("Heft"), "Der Hinweis nennt das Notizbuch: \(notice.label)")
        XCTAssertTrue(zettel.waitForNonExistence(timeout: 8), "Die lose Notiz verschwindet aus der Bibliothek")
        try assertStored("Heft", pages: 2, isTrashed: false, "Die Seite der Notiz steht im Notizbuch")
        try assertStored("Zettel", pages: 1, isTrashed: true, "Die lose Notiz liegt im Papierkorb")
        shot("Append-Hinweis")

        // „Rückgängig“ im Hinweis: Die Seite verschwindet, die Notiz ist wieder da.
        tap(undo)
        XCTAssertTrue(zettel.waitForExistence(timeout: 8), "„Rückgängig“ holt die Notiz zurück")
        XCTAssertTrue(notice.waitForNonExistence(timeout: 8))
        try assertStored("Heft", pages: 1, isTrashed: false, "„Rückgängig“ entfernt die angefügte Seite")
        try assertStored("Zettel", pages: 1, isTrashed: false, "„Rückgängig“ holt die Notiz aus dem Papierkorb")

        // Ziehen und Ablegen: lange drücken, auf das Notizbuch ziehen, loslassen.
        zettel.press(forDuration: 1.2, thenDragTo: heft, withVelocity: .slow, thenHoldForDuration: 0.8)
        XCTAssertTrue(notice.waitForExistence(timeout: 10), "Nach dem Ablegen auf das Notizbuch erscheint der Hinweis")
        XCTAssertTrue(zettel.waitForNonExistence(timeout: 8))
        try assertStored("Heft", pages: 2, isTrashed: false, "Die gezogene Notiz steht im Notizbuch")
        try assertStored("Zettel", pages: 1, isTrashed: true, "Die gezogene Notiz liegt im Papierkorb")

        // Der Hinweis verschwindet von selbst und steht der Arbeit nicht im Weg: Das Notizbuch lässt sich öffnen.
        tap(heft)
        XCTAssertTrue(element("editor.canvas").waitForExistence(timeout: 10))
        leaveEditor()
        XCTAssertTrue(heft.waitForExistence(timeout: 8))
        XCTAssertFalse(notice.exists, "Mit dem Öffnen eines Dokuments endet der Hinweis")

        // Aus dem Papierkorb geholt, steht die Notiz wieder für sich; die Seite im Notizbuch bleibt.
        showSection("section.trash")
        tap(zettel)
        tap(app.buttons["note.restore"])
        XCTAssertTrue(zettel.waitForNonExistence(timeout: 8))
        showSection("section.all")
        XCTAssertTrue(zettel.waitForExistence(timeout: 8))
        try assertStored("Heft", pages: 2, isTrashed: false, "Die Seiten im Notizbuch bleiben")

        // Ohne Eingriff verschwindet der Hinweis nach seiner Zeit.
        zettel.press(forDuration: 1.2, thenDragTo: heft, withVelocity: .slow, thenHoldForDuration: 0.8)
        XCTAssertTrue(notice.waitForExistence(timeout: 10))
        XCTAssertTrue(notice.waitForNonExistence(timeout: 45), "Der Hinweis verschwindet nicht von selbst")
        try assertStored("Heft", pages: 3, isTrashed: false, "Ohne „Rückgängig“ bleibt es beim Hinzufügen")
    }

    /// „Kopieren …“ (SW-51): Die Seite kommt ins Notizbuch, die lose Notiz bleibt; „Rückgängig“ nimmt nur die Kopie.
    func testAppendCopy() throws {
        relaunch(noticeSeconds: 25)
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        let zettel = addLooseNote("Zettel")
        _ = addNotebook("Heft")
        chooseAppend("Kopieren …", for: zettel)
        XCTAssertTrue(app.navigationBars["In Notizbuch kopieren"].waitForExistence(timeout: 8), "Die Auswahl sagt, dass kopiert wird")
        tap(app.buttons["append.target.Heft"])
        XCTAssertTrue(element("append.notice").waitForExistence(timeout: 10))
        try assertStored("Heft", pages: 2, isTrashed: false, "Die Kopie steht im Notizbuch")
        try assertStored("Zettel", pages: 1, isTrashed: false, "Die lose Notiz bleibt, wo sie ist")
        XCTAssertTrue(zettel.exists)
        tap(app.buttons["append.undo"])
        try assertStored("Heft", pages: 1, isTrashed: false, "„Rückgängig“ entfernt die Kopie")
        try assertStored("Zettel", pages: 1, isTrashed: false, "Die lose Notiz ist unberührt")
    }

    /// Seite als eigene Notiz herauslösen (SW-51): Verschieben und Kopieren aus der Seitenübersicht, Hinweis mit „Rückgängig“,
    /// Titel, das Notizbuch bleibt geöffnet; bei losen Notizen gibt es den Eintrag nicht.
    func testExtractPage() throws {
        relaunch(noticeSeconds: 25)
        let canvas = openNewNotebook("Heft")
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitForValue("2 / 2", of: element("page.indicator")))
        if !isPhone {
            draw(on: canvas, (CGVector(dx: 0.3, dy: 0.4), CGVector(dx: 0.5, dy: 0.45)))
        }
        tap(app.buttons["page.overview"])
        XCTAssertTrue(app.buttons["overview.page.2"].waitForExistence(timeout: 8))
        let notice = element("extract.notice"), undo = app.buttons["extract.undo"]

        // Verschieben: Die Seite ist fort, das Notizbuch bleibt offen.
        choosePageSubmenu("Als eigene Notiz", item: "Verschieben", page: 2)
        XCTAssertTrue(notice.waitForExistence(timeout: 10), "Der Hinweis „Als eigene Notiz gespeichert“ fehlt")
        XCTAssertEqual(notice.label, "Als eigene Notiz gespeichert")
        try assertStored("Heft", pages: 1, isTrashed: false, "Die Seite ist aus dem Notizbuch")
        try assertStored("Heft – Seite 2", pages: 1, isTrashed: false, "Die Seite ist eine eigene Notiz")
        XCTAssertTrue(waitUntil { !self.app.buttons["overview.page.2"].exists })
        shot("130-Seite-herausgeloest")
        tap(undo)
        XCTAssertTrue(notice.waitForNonExistence(timeout: 8))
        try assertStored("Heft", pages: 2, isTrashed: false, "„Rückgängig“ bringt die Seite zurück")
        XCTAssertNil(try storedNote("Heft – Seite 2"), "„Rückgängig“ entfernt die neue Notiz")
        XCTAssertTrue(app.buttons["overview.page.2"].waitForExistence(timeout: 8))

        // Kopieren: Die Seite bleibt.
        choosePageSubmenu("Als eigene Notiz", item: "Kopieren", page: 1)
        XCTAssertTrue(notice.waitForExistence(timeout: 10))
        try assertStored("Heft", pages: 2, isTrashed: false, "Beim Kopieren bleibt die Seite im Notizbuch")
        try assertStored("Heft – Seite 1", pages: 1, isTrashed: false, "Die Kopie ist eine eigene Notiz")
        XCTAssertTrue(notice.waitForNonExistence(timeout: 45), "Der Hinweis verschwindet von selbst")
        if app.buttons["overview.close"].exists {
            tap(app.buttons["overview.close"])
        }
        leaveEditor()
        let loose = app.buttons["note.Heft – Seite 1"]
        XCTAssertTrue(loose.waitForExistence(timeout: 10), "Die neue Notiz steht in der Bibliothek")
        XCTAssertFalse(app.buttons["note.Heft – Seite 2"].exists)

        // Lose Notiz: kein „Als eigene Notiz“.
        loose.tap()
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        tap(app.buttons["page.overview"])
        withPageMenu(page: 1) { entry in
            XCTAssertFalse(app.buttons["Als eigene Notiz"].exists, "Eine lose Notiz ist schon eine eigene Notiz")
            entry.tap()
        }
    }

    /// Öffnet das Kontextmenü einer Miniatur, darin ein Untermenü, und wählt einen Eintrag.
    ///
    /// - Parameters:
    ///   - menu: Beschriftung des Untermenüs.
    ///   - item: Beschriftung des Eintrags; Untermenüs im Kontextmenü geben Kennungen nicht weiter.
    ///   - page: Seitenzahl der Miniatur.
    private func choosePageSubmenu(_ menu: String, item: String, page: Int) {
        withPageMenu(page: page) { _ in
            let submenu = app.buttons[menu].firstMatch, entry = app.buttons[item].firstMatch
            XCTAssertTrue(submenu.exists, "Menüeintrag fehlt: \(menu)")
            if submenu.exists {
                submenu.tap()
            }
            let isOpen = entry.waitForExistence(timeout: 8)
            Thread.sleep(forTimeInterval: 0.6)
            if isOpen {
                entry.tap()
            }
            XCTAssertTrue(isOpen, "Menüeintrag fehlt: \(menu) › \(item)")
        }
    }

    /// Zahl der Seiten, die eine abgelegte Notiz nennt.
    ///
    /// - Parameter title: Titel der Notiz.
    /// - Returns: Kennungen der Seiten; ohne Notiz leer.
    private func storedPages(_ title: String) throws -> [String] {
        for folder in try noteFolders() {
            guard let data = try? Data(contentsOf: folder.appendingPathComponent("notiz.json")),
                  let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any], fields["title"] as? String == title else {
                continue
            }
            return fields["pageIDs"] as? [String] ?? []
        }
        return []
    }

    /// Mehrere Seiten auswählen (SW-66): „Auswählen“ im Kontextmenü, Kreise, Zahl; Löschen mit Rückfrage und „Rückgängig“,
    /// In neues Notizbuch kopieren und verschieben, „Fertig“. Die Auftragsliste lässt sich nicht wählen.
    func testSelectPages() throws {
        relaunch(noticeSeconds: 25)
        _ = openNewNotebook("Heft")
        for page in 2...4 {
            tap(app.buttons["page.add"])
            XCTAssertTrue(waitForValue("\(page) / \(page)", of: element("page.indicator")))
        }
        let pages = try storedPages("Heft")
        tap(app.buttons["page.overview"])
        XCTAssertTrue(app.buttons["overview.page.4"].waitForExistence(timeout: 8))
        let count = element("overview.selection.count"), done = app.buttons["overview.selection.done"]
        let delete = app.buttons["overview.selection.delete"], confirm = app.buttons["overview.selection.delete.confirm"]
        let notice = element("extract.notice"), undo = app.buttons["extract.undo"]

        // Auswählen, dazuwählen, abwählen, „Fertig“.
        choosePageMenu("Auswählen", page: 2)
        XCTAssertTrue(count.waitForExistence(timeout: 8))
        XCTAssertEqual(count.label, "1 gewählt")
        XCTAssertEqual(app.buttons["overview.page.2"].value as? String, "Gewählt")
        tap(app.buttons["overview.page.3"])
        XCTAssertTrue(waitUntil { count.label == "2 gewählt" })
        XCTAssertTrue(waitForValue("4 / 4", of: element("page.indicator")), "Ein Tipp wählt und blättert nicht")
        shot("140-Seiten-auswaehlen")
        tap(app.buttons["overview.page.2"])
        tap(app.buttons["overview.page.3"])
        XCTAssertTrue(waitUntil { count.label == "0 gewählt" })
        XCTAssertFalse(delete.isEnabled, "Ohne Auswahl gibt es nichts zu löschen")
        tap(done)
        XCTAssertTrue(count.waitForNonExistence(timeout: 5))

        // Löschen: erst ohne Auswahl schließen, dann bestätigen, dann zurücknehmen.
        choosePageMenu("Auswählen", page: 2)
        tap(app.buttons["overview.page.3"])
        tap(delete)
        XCTAssertTrue(app.staticTexts["2 Seiten löschen?"].waitForExistence(timeout: 8), "Die Rückfrage nennt die Zahl")
        dismissWithoutChoice(confirm)
        XCTAssertEqual(try storedPages("Heft"), pages)
        tap(delete)
        tap(confirm)
        XCTAssertTrue(notice.waitForExistence(timeout: 10))
        XCTAssertEqual(notice.label, "2 Seiten gelöscht")
        XCTAssertTrue(count.waitForNonExistence(timeout: 5), "Die Auswahl ist beendet")
        XCTAssertEqual(try storedPages("Heft"), [pages[0], pages[3]])
        tap(undo)
        XCTAssertTrue(notice.waitForNonExistence(timeout: 8))
        XCTAssertTrue(waitUntil { (try? self.storedPages("Heft")) == pages }, "Die Seiten stehen wieder an ihrer Stelle")

        // Kopieren: das Notizbuch bleibt.
        choosePageMenu("Auswählen", page: 3)
        tap(app.buttons["overview.page.1"])
        tap(app.buttons["overview.selection.copy"])
        XCTAssertTrue(notice.waitForExistence(timeout: 10))
        XCTAssertEqual(notice.label, "In ein neues Notizbuch kopiert")
        try assertStored("Heft", pages: 4, isTrashed: false, "Beim Kopieren bleiben die Seiten")
        try assertStored("Heft – 2 Seiten", pages: 2, isTrashed: false, "Die Kopie ist ein eigenes Notizbuch")
        tap(undo)
        XCTAssertTrue(notice.waitForNonExistence(timeout: 8))
        XCTAssertNil(try storedNote("Heft – 2 Seiten"))

        // Verschieben.
        choosePageMenu("Auswählen", page: 1)
        tap(app.buttons["overview.page.4"])
        tap(app.buttons["overview.selection.move"])
        XCTAssertTrue(notice.waitForExistence(timeout: 10))
        XCTAssertEqual(notice.label, "In ein neues Notizbuch verschoben")
        XCTAssertEqual(try storedPages("Heft"), [pages[1], pages[2]])
        try assertStored("Heft – 2 Seiten", pages: 2, isTrashed: false, "Die Seiten bilden ein neues Notizbuch")
        tap(undo)
        XCTAssertTrue(waitUntil { (try? self.storedPages("Heft")) == pages })
    }
}
