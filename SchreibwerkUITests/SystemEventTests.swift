//
//  SystemEventTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.1)
//
//  Zweck: Oberflächentests für Wege, die kein Dialog sind und deshalb im
//  Dialogverzeichnis nicht stehen, aber bedient werden: Wechsel der App in
//  den Hintergrund und zurück bei geöffneter Notiz, Blättern und Verlassen
//  der Notiz während der Eingabe in ein Textfeld, Neuladen der Bibliothek
//  durch Ziehen und die Wischaktionen der Ordner in der Seitenleiste.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen), DialogSupport,
//  EditorDialogTests (storedPage).
//

import XCTest

extension SchreibwerkUITests {
    /// Texte der Textfelder einer Seite in der Test-Ablage.
    ///
    /// - Parameters:
    ///   - index: Stelle der Seite in der Notiz, ab 0.
    ///   - folder: Ordner der Notiz.
    /// - Returns: Texte in der Reihenfolge der Elemente.
    func storedTexts(page index: Int, in folder: URL) -> [String] {
        let elements = storedPage(index, in: folder)["elements"] as? [[String: Any]] ?? []
        return elements.compactMap { $0["text"] as? String }
    }

    /// Fügt auf der gezeigten Seite ein Textfeld ein und tippt, ohne die Eingabe zu beenden.
    ///
    /// - Parameter text: Text, der getippt wird.
    func typeWithoutFinishing(_ text: String) {
        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.text"])
        typeIntoNewTextBox(text)
    }

    /// Zieht eine Zeile so weit nach links, dass ihre Wischaktionen stehen bleiben.
    ///
    /// - Parameter row: Zeile einer Liste.
    func revealSwipeActions(of row: XCUIElement) {
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        let end = row.coordinate(withNormalizedOffset: CGVector(dx: 0.30, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    /// Verlässt die App und kehrt zurück; dabei prüft sie das offene Dokument (SW-83).
    func leaveAndReturn() {
        XCTAssertTrue(sendToBackground(), "Die App ist nicht in den Hintergrund gegangen")
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    }

    /// Was gerade in ein Textfeld getippt wird, geht nicht verloren: nicht beim Wechsel der App in den
    /// Hintergrund, nicht beim Blättern und nicht beim Verlassen der Notiz. Nach der Rückkehr aus dem
    /// Hintergrund bleibt die Notiz offen und übernimmt bei der nächsten Rückkehr, was ein anderes Gerät geändert hat (SW-83).
    func testTypedTextSurvives() throws {
        let canvas = openNewNotebook("Eingabe")
        let folder = try XCTUnwrap(try noteFolders().first)
        let indicator = element("page.indicator")

        // Hintergrund: Der getippte Text steht in der Ablage, obwohl die Eingabe noch läuft.
        typeWithoutFinishing("vor dem Hintergrund")
        XCTAssertTrue(sendToBackground(), "Die App ist nicht in den Hintergrund gegangen")
        XCTAssertTrue(
            waitUntil(timeout: 10) { self.storedTexts(page: 0, in: folder) == ["vor dem Hintergrund"] },
            "Beim Wechsel in den Hintergrund wird der getippte Text gespeichert"
        )
        app.activate()
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "Die Notiz bleibt nach der Rückkehr offen")
        XCTAssertTrue(waitForValue("1 / 1", of: indicator))

        // Ein anderes Gerät legt die Notiz in den Papierkorb: Solange die App vorn ist, bleibt es ruhig; die Rückkehr zeigt es.
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 8), "Tastatur bleibt stehen")
        // Die Nachschau der ersten Rückkehr ist nach 15 Sekunden vorbei.
        Thread.sleep(forTimeInterval: 17)
        let stamp = storageTimestamp()
        try rewriteNote(in: folder) { fields in
            fields["trashedAt"] = stamp
            fields["modifiedAt"] = stamp
        }
        let trashed = app.alerts["Notiz im Papierkorb"]
        XCTAssertFalse(trashed.waitForExistence(timeout: 6), "Ohne Anlass fragt die App die Ablage nicht ab")
        leaveAndReturn()
        XCTAssertTrue(trashed.waitForExistence(timeout: 30), "Bei der Rückkehr in die App wird geprüft")
        tapInAlert(trashed.buttons["Wiederherstellen"])
        XCTAssertTrue(trashed.waitForNonExistence(timeout: 8))

        // Blättern während der Eingabe: Der Text bleibt auf seiner Seite, die neue Seite bleibt leer.
        typeWithoutFinishing("vor dem Blättern")
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitForValue("2 / 2", of: indicator))
        XCTAssertTrue(
            waitUntil(timeout: 10) { Set(self.storedTexts(page: 0, in: folder)) == ["vor dem Hintergrund", "vor dem Blättern"] },
            "Beim Blättern wird der getippte Text auf seiner Seite gespeichert"
        )
        XCTAssertFalse(element("element.text").waitForExistence(timeout: 2), "Auf der neuen Seite steht kein Textfeld")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 8), "Die Tastatur der verlassenen Seite bleibt stehen")
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(storedTexts(page: 1, in: folder), [], "Das Textfeld wandert nicht auf die neue Seite")

        // Verlassen der Notiz während der Eingabe.
        typeWithoutFinishing("vor dem Schließen")
        leaveEditor()
        XCTAssertTrue(app.buttons["note.Eingabe"].waitForExistence(timeout: 10), "Die Bibliothek erscheint nicht")
        XCTAssertTrue(
            waitUntil(timeout: 10) { self.storedTexts(page: 1, in: folder) == ["vor dem Schließen"] },
            "Beim Verlassen der Notiz wird der getippte Text gespeichert"
        )
        XCTAssertEqual(Set(storedTexts(page: 0, in: folder)), ["vor dem Hintergrund", "vor dem Blättern"])
    }

    /// Bibliothek: Ziehen nach unten lädt die Ablage neu. Seitenleiste: Wischen über einen Ordner zeigt
    /// „Ordner bearbeiten“ und „Ordner löschen“.
    func testRefreshAndFolderSwipe() throws {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        let card = addNotebook("Neuladen")
        let folder = try XCTUnwrap(try noteFolders().first)

        // Ein anderes Gerät legt die Notiz in den Papierkorb; erst das Neuladen zeigt es.
        let stamp = storageTimestamp()
        try rewriteNote(in: folder) { fields in
            fields["trashedAt"] = stamp
            fields["modifiedAt"] = stamp
        }
        XCTAssertTrue(card.exists, "Ohne Neuladen steht die Karte noch da")
        let grid = app.scrollViews.firstMatch
        grid.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
            .press(forDuration: 0.1, thenDragTo: grid.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)))
        XCTAssertTrue(card.waitForNonExistence(timeout: 10), "Ziehen nach unten lädt die Bibliothek neu")
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 8))

        // Wischaktionen eines Ordners.
        addFolder("Wischen")
        showSidebar()
        let row = element("folder.Wischen")
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        revealSwipeActions(of: row)
        tap(app.buttons["Ordner bearbeiten"])
        let name = app.textFields["folder.form.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 8), "„Ordner bearbeiten“ öffnet das Blatt")
        XCTAssertEqual(name.value as? String, "Wischen")
        tap(app.buttons["form.cancel"])
        XCTAssertTrue(name.waitForNonExistence(timeout: 8))

        showSidebar()
        revealSwipeActions(of: row)
        tap(app.buttons["Ordner löschen"])
        let confirm = app.buttons["folder.delete.confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 8), "„Ordner löschen“ öffnet die Rückfrage")
        confirm.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 8), "Der Ordner ist gelöscht")
    }
}
