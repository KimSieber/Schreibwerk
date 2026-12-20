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

    /// Lose Notiz einem Notizbuch hinzufügen: Kontextmenü mit Auswahl, Ziehen und Ablegen, Hinweis mit „Rückgängig“.
    func testAppendNoteToNotebook() throws {
        relaunch(noticeSeconds: 25)
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        let zettel = addLooseNote("Zettel")
        let append = app.buttons["note.append"]

        // Ohne Notizbuch: Die Auswahl sagt, was fehlt; „Abbrechen“ schließt sie.
        choose("Zu Notizbuch hinzufügen …", for: zettel)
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
        choose("Zu Notizbuch hinzufügen …", for: zettel)
        let target = app.buttons["append.target.Heft"]
        XCTAssertTrue(target.waitForExistence(timeout: 8), "Die Auswahl nennt das Notizbuch")
        tap(app.buttons["append.cancel"])
        XCTAssertTrue(target.waitForNonExistence(timeout: 8))
        choose("Zu Notizbuch hinzufügen …", for: zettel)
        swipeSheetAway(app.navigationBars["Zu Notizbuch hinzufügen"])
        XCTAssertTrue(target.waitForNonExistence(timeout: 8), "Die Auswahl lässt sich nicht wegwischen")
        XCTAssertTrue(zettel.exists)
        try assertStored("Heft", pages: 1, isTrashed: false, "Ohne Auswahl bleibt das Notizbuch, wie es ist")

        // Notizbuch wählen: Die Seite kommt ans Ende, die Notiz in den Papierkorb, der Hinweis erscheint.
        choose("Zu Notizbuch hinzufügen …", for: zettel)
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
}
