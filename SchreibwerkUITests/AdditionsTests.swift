//
//  AdditionsTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.3)
//  Geändert: 16.12.2026 (v0.3.1: Farbspeicher-Test auch auf kleineren iPads); 17.12.2026 (v0.3.3: neue Reihenfolge der Stiftleiste)
//
//  Zweck: Oberflächentests der kleinen Erweiterungen aus Schritt 0.2.3 –
//  Auftragsliste als erste Seite des Notizbuchs (Blättern, Einträge,
//  Seitenübersicht, Export), Suche in der geöffneten Notiz, gemeinsamer
//  Farbspeicher für Stifte und Textfelder mit der Farbauswahl, zuletzt
//  gezeigte Seite, Lupe in der Stiftleiste und die runde Stiftpalette in
//  heller und dunkler Darstellung.
//
//  Abhängigkeiten: XCTest, PDFKit, SchreibwerkUITests (Grundhilfen),
//  DialogSupport, EditorDialogTests (storedPage), PageFixTests
//  (openNotebookWithThreePages), SystemEventTests (storedTexts).
//

import PDFKit
import XCTest

extension SchreibwerkUITests {
    /// Öffnet die Suche in der Notiz: eigener Knopf, in schmaler Darstellung im Menü „Mehr“.
    ///
    /// - Returns: Suchfeld der Leiste.
    @discardableResult
    func openNoteSearch() -> XCUIElement {
        if !app.buttons["editor.search"].waitForExistence(timeout: 2) {
            tap(app.buttons["editor.more"])
        }
        tap(app.buttons["editor.search"])
        let field = app.textFields["search.marks.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 8), "Suchleiste fehlt")
        return field
    }

    /// Legt auf der gezeigten Seite über den langen Druck einen Auftrag oder eine Delegation an.
    ///
    /// - Parameters:
    ///   - kind: Kennung des Eintrags der Palette (`ring.assignment` oder `ring.delegation`).
    ///   - note: Notiz des Auftrags.
    ///   - height: Höhe des Drucks als Anteil der Fläche.
    ///   - canvas: Zeichenfläche.
    func addAssignment(_ kind: String, note: String, at height: CGFloat, on canvas: XCUIElement) {
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: height)).press(forDuration: 1.0)
        tap(app.buttons[kind])
        XCTAssertTrue(app.buttons["assignment.cancel"].waitForExistence(timeout: 8), "Fenster des Auftrags fehlt")
        type(note, into: "assignment.note")
        finishAssignment()
    }

    /// Zuletzt exportierte PDF-Datei der App, wenn es eine gibt.
    ///
    /// Die App räumt exportierte Dateien nach dem Teilen und beim Start fort (SW-79); dass keine da ist, ist kein Fehler.
    ///
    /// - Returns: Datei im temporären Ordner der App oder `nil`.
    /// - Throws: `XCTSkip`, wenn der Ordner der App nicht erreichbar ist.
    func findExport() throws -> URL? {
        let files = FileManager.default
        let temporary = try storageRoot().deletingLastPathComponent()
        var found: (url: URL, date: Date)?
        for name in (try? files.contentsOfDirectory(atPath: temporary.path)) ?? [] where name.hasPrefix("Export-") {
            let folder = temporary.appendingPathComponent(name)
            for file in (try? files.contentsOfDirectory(atPath: folder.path)) ?? [] where file.hasSuffix(".pdf") {
                let url = folder.appendingPathComponent(file)
                let date = (try? files.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date ?? .distantPast
                if found == nil || date > found!.date {
                    found = (url, date)
                }
            }
        }
        return found?.url
    }

    /// Zuletzt exportierte PDF-Datei der App.
    ///
    /// - Returns: Datei im temporären Ordner der App.
    /// - Throws: `XCTSkip`, wenn der Ordner der App nicht erreichbar ist; Fehler, wenn keine Datei da ist.
    func latestExport() throws -> URL {
        try XCTUnwrap(try findExport(), "Es gibt keine exportierte PDF-Datei")
    }

    /// Exportiert die Notiz über das Menü „Mehr“ und schließt das Teilen-Blatt wieder.
    ///
    /// Gelesen wird die Datei, solange das Teilen-Blatt offen ist: Mit dem Schließen räumt die App sie fort (SW-79) –
    /// auch das wird hier geprüft.
    ///
    /// - Returns: Anzahl der Blätter der exportierten PDF-Datei.
    /// - Throws: wenn die Datei nicht zu finden oder nicht lesbar ist.
    func exportedPageCount() throws -> Int {
        let before = try findExport()
        tap(app.buttons["editor.more"])
        tap(app.buttons["editor.export"])
        XCTAssertTrue(
            waitUntil(timeout: 20) {
                let found = try? self.findExport()
                return found != nil && found != before
            },
            "Die PDF-Datei entsteht nicht"
        )
        let exported = try latestExport()
        let document = try XCTUnwrap(PDFDocument(url: exported), "Die PDF-Datei ist nicht lesbar")
        let count = document.pageCount
        let close = app.navigationBars[SystemNames.shareBar].buttons.firstMatch
        if close.waitForExistence(timeout: 15) {
            // Erst tippen, wenn das Blatt an seinem Platz steht: Solange es sich aufbaut, nimmt das System den Tipp nicht an.
            waitUntilSettled(close)
            close.tap()
        } else {
            dismissWithoutChoice(app.otherElements[SystemNames.shareList])
        }
        XCTAssertTrue(app.buttons["editor.more"].waitForExistence(timeout: 15), "Der Editor erscheint nach dem Teilen nicht wieder")
        XCTAssertTrue(
            waitUntil(timeout: 10) { !FileManager.default.fileExists(atPath: exported.deletingLastPathComponent().path) },
            "Die exportierte Datei bleibt nach dem Teilen im temporären Ordner liegen (SW-79)"
        )
        return count
    }

    /// Stellt den Schalter „Auftragsliste im PDF“ im Menü „Mehr“ um.
    func toggleListExport() {
        tap(app.buttons["editor.more"])
        tap(element("editor.export.list"))
        // Das Menü schließt sich nach der Wahl; bleibt es offen, schließt ein Tipp daneben.
        if !app.buttons["editor.export"].waitForNonExistence(timeout: 3) {
            dismissWithoutChoice(app.buttons["editor.export"])
        }
    }

    /// Eintrag im offenen Menü einer Zelle der Auftragsliste.
    ///
    /// Das Menü trägt den Wochentag als Überschrift. Einträge unter einer solchen Überschrift gibt das System ohne
    /// Kennung weiter (Sonde in 0.7: Einträge außerhalb des Abschnitts behielten sie); angesprochen werden sie
    /// deshalb über ihre Beschriftung, und nur innerhalb des Menüs.
    ///
    /// - Parameter title: „1“, „2“, „3“ oder „Leer“.
    /// - Returns: Eintrag des Menüs.
    private func priorityEntry(_ title: String) -> XCUIElement {
        app.collectionViews.buttons[title]
    }

    /// Wählt im Menü einer Zelle der Auftragsliste eine Priorität.
    ///
    /// - Parameters:
    ///   - priority: „1“, „2“, „3“ oder „Leer“.
    ///   - cell: Zelle.
    private func choosePriority(_ priority: String, in cell: XCUIElement) {
        tap(cell)
        let entry = priorityEntry(priority)
        XCTAssertTrue(entry.waitForExistence(timeout: 8), "Das Menü mit den Prioritäten fehlt")
        entry.tap()
        XCTAssertTrue(entry.waitForNonExistence(timeout: 5))
    }

    /// Auftragsliste als erste Seite (Auftrag 3.5): Blättern mit den Knöpfen „Zur Auftragsliste“ und „Letzte Seite“,
    /// ohne Aufträge keine Liste, Wochentage mit Priorität, Fenster des Auftrags mit Sprung zur Seite, Miniatur in der Übersicht,
    /// gesperrte Werkzeuge, neue Seite von der Liste aus, Export mit und ohne Liste, lose Notiz ohne Liste.
    func testListPage() throws {
        let canvas = openNewNotebook("Planung")
        let indicator = element("page.indicator")
        let first = app.buttons["page.first"], last = app.buttons["page.last"]
        let previous = app.buttons["page.previous"], next = app.buttons["page.next"]
        let list = element("list.page")
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        // Ohne Aufträge gibt es keine Liste (SW-53): nicht beim Blättern, nicht in der Übersicht, nicht im Menü.
        XCTAssertEqual(first.label, "Erste Seite")
        XCTAssertFalse(first.isEnabled)
        XCTAssertFalse(previous.isEnabled, "Vor der ersten Seite kommt nichts")
        XCTAssertEqual(last.label, "Letzte Seite")
        XCTAssertFalse(last.isEnabled, "Die einzige Seite ist die letzte")
        tap(app.buttons["page.overview"])
        XCTAssertTrue(app.buttons["overview.page.1"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["overview.list"].exists, "Ohne Aufträge steht keine Liste in der Übersicht")
        tap(app.buttons["page.overview"])
        tap(app.buttons["editor.more"])
        XCTAssertTrue(app.buttons["editor.export"].waitForExistence(timeout: 5))
        XCTAssertFalse(element("editor.export.list").exists, "Ohne Aufträge fehlt der Schalter „Auftragsliste im PDF“")
        dismissWithoutChoice(app.buttons["editor.export"])

        // Mit dem ersten Auftrag kommt sie hinzu; die gezeigte Seite und die Seitenzahl bleiben.
        addAssignment("ring.assignment", note: "Angebot einholen", at: 0.30, on: canvas)
        XCTAssertTrue(waitUntil(timeout: 8) { first.label == "Zur Auftragsliste" }, "Die Liste kommt mit dem ersten Auftrag")
        XCTAssertTrue(waitForValue("1 / 1", of: indicator))
        XCTAssertTrue(previous.isEnabled, "Vor der ersten Seite steht die Auftragsliste")

        // Liste, gesperrte Werkzeuge.
        tap(first)
        XCTAssertTrue(list.waitForExistence(timeout: 8), "Die Auftragsliste erscheint nicht")
        XCTAssertTrue(waitForValue("Aufträge", of: indicator))
        XCTAssertTrue(app.buttons["list.entry.1"].waitForExistence(timeout: 8), "Eintrag des Auftrags fehlt")
        XCTAssertFalse(first.isEnabled)
        XCTAssertFalse(previous.isEnabled)
        XCTAssertFalse(app.buttons["editor.insert"].isEnabled, "Auf der Auftragsliste lässt sich nichts einfügen")
        if !isPhone {
            XCTAssertFalse(app.buttons["pen.1"].exists, "Auf der Auftragsliste gibt es keine Stiftleiste")
        }
        shot("60-Auftragsliste-kurz")
        // Zwei Finger vergrößern und verkleinern die Liste; sie bleibt dabei stehen.
        list.pinch(withScale: 1.6, velocity: 1.5)
        list.pinch(withScale: 0.6, velocity: -1.5)
        XCTAssertTrue(list.exists && app.buttons["list.entry.1"].exists, "Die Auftragsliste übersteht das Zoomen")
        tap(next)
        XCTAssertTrue(waitForValue("1 / 1", of: indicator))
        XCTAssertTrue(list.waitForNonExistence(timeout: 8))
        tap(previous)
        XCTAssertTrue(waitForValue("Aufträge", of: indicator))
        tap(last)
        XCTAssertTrue(waitForValue("1 / 1", of: indicator))

        // Zwei Seiten mit einem Auftrag und einer Delegation.
        XCTAssertTrue(element("assignment.sign.1").waitForExistence(timeout: 8))
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitForValue("2 / 2", of: indicator))
        addAssignment("ring.delegation", note: "Unterlagen", at: 0.40, on: canvas)
        XCTAssertTrue(element("assignment.sign.1").waitForExistence(timeout: 8))

        tap(first)
        XCTAssertTrue(list.waitForExistence(timeout: 8))
        let own = app.buttons["list.entry.1"], delegated = app.buttons["list.entry.2"]
        XCTAssertTrue(own.waitForExistence(timeout: 8), "Eintrag des Auftrags fehlt")
        XCTAssertTrue(delegated.waitForExistence(timeout: 8), "Eintrag der Delegation fehlt")
        XCTAssertTrue(own.label == "Auftrag, Angebot einholen", own.label)
        XCTAssertTrue(delegated.label.hasPrefix("Delegation, ") && delegated.label.contains("Unterlagen"), delegated.label)
        XCTAssertFalse(element("list.empty").exists)
        shot("61-Auftragsliste")

        // Wochentage mit Priorität (SW-55): nur bei eigenen Aufträgen, mehrere Tage, ändern, leeren.
        let monday = app.buttons["list.plan.1.monday"], friday = app.buttons["list.plan.1.friday"]
        XCTAssertFalse(app.buttons["list.plan.2.monday"].exists, "Delegationen haben keine Spalten")
        XCTAssertEqual(monday.label, "Angebot einholen, Montag")
        XCTAssertEqual(monday.value as? String, "Leer")
        choosePriority("1", in: monday)
        XCTAssertTrue(waitUntil { monday.value as? String == "Priorität 1" })
        choosePriority("3", in: friday)
        XCTAssertTrue(waitUntil { friday.value as? String == "Priorität 3" && monday.value as? String == "Priorität 1" }, "Mehrere Tage sind möglich")
        choosePriority("2", in: monday)
        XCTAssertTrue(waitUntil { monday.value as? String == "Priorität 2" })
        shot("61b-Auftragsliste-Wochentage")
        tap(friday)
        dismissWithoutChoice(priorityEntry("1"))
        XCTAssertEqual(friday.value as? String, "Priorität 3", "Ohne Auswahl bleibt der Eintrag")
        choosePriority("Leer", in: friday)
        XCTAssertTrue(waitUntil { friday.value as? String == "Leer" })

        // Tipp auf die Zeile: Fenster des Auftrags mit der Seite; erledigen (SW-67).
        tap(own)
        let done = app.switches["assignment.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 8), "Die Zeile öffnet das Fenster des Auftrags")
        XCTAssertTrue(app.buttons["assignment.show"].exists)
        done.switches.firstMatch.tap()
        finishAssignment()
        XCTAssertTrue(waitUntil(timeout: 8) { own.label.hasSuffix("Erledigt") }, "Der erledigte Auftrag ist in der Liste erledigt: \(own.label)")
        XCTAssertEqual(monday.value as? String, "Priorität 2", "Erledigte Aufträge behalten ihre Einträge")
        XCTAssertTrue(waitForValue("Aufträge", of: indicator), "Die Zeile selbst springt nicht")
        shot("62-Auftragsliste-erledigt")

        // Vom Fenster zur Stelle in den Notizen.
        tap(delegated)
        XCTAssertTrue(app.buttons["assignment.show"].waitForExistence(timeout: 8))
        tap(app.buttons["assignment.show"])
        XCTAssertTrue(waitForValue("2 / 2", of: indicator), "Der Knopf springt zur Seite des Auftrags")
        XCTAssertTrue(list.waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.buttons["assignment.finish"].waitForNonExistence(timeout: 8), "Das Fenster ist geschlossen")
        XCTAssertTrue(element("assignment.sign.1").waitForExistence(timeout: 8))

        // Übersicht: Die Liste ist die erste Miniatur, ohne Kontextmenü.
        tap(app.buttons["page.overview"])
        let cell = app.buttons["overview.list"]
        XCTAssertTrue(cell.waitForExistence(timeout: 8), "Miniatur der Auftragsliste fehlt")
        XCTAssertEqual(cell.label, "Auftragsliste")
        XCTAssertFalse(cell.isSelected)
        let pageOne = app.buttons["overview.page.1"]
        XCTAssertTrue(pageOne.waitForExistence(timeout: 8))
        XCTAssertTrue(cell.frame.minY < pageOne.frame.minY || cell.frame.minX < pageOne.frame.minX, "Die Auftragsliste steht vor Seite 1")
        cell.press(forDuration: 1.2)
        XCTAssertFalse(app.buttons["Seite löschen"].waitForExistence(timeout: 2), "Die Auftragsliste hat kein Kontextmenü")
        if !list.exists {
            cell.tap()
        }
        XCTAssertTrue(list.waitForExistence(timeout: 8), "Die Miniatur zeigt die Auftragsliste")
        XCTAssertTrue(waitForValue("Aufträge", of: indicator))
        if app.buttons["overview.list"].exists {
            XCTAssertTrue(waitUntil { cell.isSelected }, "Die Miniatur der gezeigten Liste ist hervorgehoben")
            tap(app.buttons["page.overview"])
        }

        // Export: mit Liste drei Blätter, ohne zwei; die Wahl bleibt stehen.
        XCTAssertEqual(try exportedPageCount(), 3, "Die Auftragsliste ist das erste Blatt des PDF")
        toggleListExport()
        XCTAssertEqual(try exportedPageCount(), 2, "Abgeschaltet fehlt die Auftragsliste im PDF")
        toggleListExport()

        // Neue Seite von der Liste aus: Sie wird die erste Seite.
        XCTAssertTrue(waitForValue("Aufträge", of: indicator))
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitForValue("1 / 3", of: indicator), "Von der Auftragsliste aus entsteht die neue Seite vorn")
        XCTAssertTrue(list.waitForNonExistence(timeout: 8))
        XCTAssertFalse(element("assignment.sign.1").waitForExistence(timeout: 2), "Die neue Seite ist leer")
        leaveEditor()

        // Lose Notiz: keine Auftragsliste.
        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.loose"])
        saveForm()
        tap(app.buttons["note.Notiz"])
        XCTAssertTrue(element("editor.canvas").waitForExistence(timeout: 10))
        XCTAssertEqual(first.label, "Erste Seite")
        XCTAssertFalse(first.isEnabled, "Die einzige Seite einer losen Notiz ist die erste")
        XCTAssertFalse(previous.isEnabled)
        tap(app.buttons["page.overview"])
        XCTAssertTrue(app.buttons["overview.page.1"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["overview.list"].exists, "Eine lose Notiz hat keine Auftragsliste")
        tap(app.buttons["editor.more"])
        XCTAssertTrue(app.buttons["editor.export"].waitForExistence(timeout: 5))
        XCTAssertFalse(element("editor.export.list").exists, "Der Schalter für die Auftragsliste fehlt bei losen Notizen")
        dismissWithoutChoice(app.buttons["editor.export"])
    }

    /// Suche in der Notiz (Auftrag 3.8): Knopf, Suchfeld, Zähler, Wechsel über Seiten hinweg im Kreis,
    /// keine Treffer, Schließen über den Knopf, über die Leiste und durch Tipp auf das Blatt.
    func testNoteSearch() {
        let canvas = openNewNotebook("Geometrie")
        let indicator = element("page.indicator")
        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.text"])
        typeIntoNewTextBox("Satz des Pythagoras")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitForValue("2 / 2", of: indicator))
        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.text"])
        typeIntoNewTextBox("Pythagoras im Alltag, Pythagoras")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 8), "Tastatur bleibt stehen")

        let field = openNoteSearch()
        let count = element("search.marks.count")
        let next = app.buttons["search.marks.next"], previous = app.buttons["search.marks.previous"]
        XCTAssertFalse(count.exists, "Ohne Suchwort gibt es keinen Zähler")
        XCTAssertFalse(next.isEnabled)
        field.typeText("pythag")
        XCTAssertTrue(count.waitForExistence(timeout: 10), "Zähler fehlt")
        XCTAssertTrue(waitForLabel("Treffer 2 von 3", of: count), "Gezählt wird über alle Seiten; aktuell ist die erste Fundstelle der gezeigten Seite: \(count.label)")
        XCTAssertTrue(waitForValue("2 / 2", of: indicator), "Beim Tippen wird nicht geblättert")
        shot("63-Suche-in-der-Notiz")

        tap(next)
        XCTAssertTrue(waitForLabel("Treffer 3 von 3", of: count))
        tap(next)
        XCTAssertTrue(waitForLabel("Treffer 1 von 3", of: count), "Nach der letzten Fundstelle folgt die erste")
        XCTAssertTrue(waitForValue("1 / 2", of: indicator), "Der Wechsel blättert zur Seite des Treffers")
        tap(previous)
        XCTAssertTrue(waitForLabel("Treffer 3 von 3", of: count))
        XCTAssertTrue(waitForValue("2 / 2", of: indicator))

        // Kein Treffer; danach wieder das alte Suchwort, Eingabetaste zeigt die erste Fundstelle ab der gezeigten Seite.
        // Das Feld wieder antippen und weiterschreiben: Die Schreibmarke steht am Ende des Suchworts, nichts ist ausgewählt.
        tap(field)
        field.typeText("xyz")
        XCTAssertTrue(waitForLabel("Keine Treffer", of: count))
        XCTAssertEqual(field.value as? String, "pythagxyz", "Wer das Suchfeld wieder antippt, schreibt am Suchwort weiter")
        XCTAssertFalse(next.isEnabled)
        // Die Löschtaste einzeln und mit Blick auf das Feld: Unter Last verschluckt der Simulator sonst einen Anschlag.
        for expected in ["pythagxy", "pythagx", "pythag"] {
            field.typeText(XCUIKeyboardKey.delete.rawValue)
            if !waitForValue(expected, of: field) {
                field.typeText(XCUIKeyboardKey.delete.rawValue)
            }
        }
        XCTAssertTrue(waitForValue("pythag", of: field), "Suchwort nach dem Löschen: \(String(describing: field.value))")
        field.typeText("\n")
        XCTAssertEqual(field.value as? String, "pythag", "Die Eingabetaste lässt das Suchwort stehen")
        XCTAssertTrue(waitForLabel("Treffer 2 von 3", of: count), "Die Eingabetaste zeigt die erste Fundstelle ab der gezeigten Seite")

        // Tipp auf das Blatt: Die Suche endet, die Leiste verschwindet.
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "Die Suche endet nicht mit dem Tipp auf das Blatt")

        // Von der Auftragsliste aus: Der Wechsel führt zur ersten Fundstelle der Notiz. Die Liste gibt es erst mit einem Auftrag (SW-51).
        if !isPhone {
            // Nach dem Textfeld ist dessen Modus noch gewählt; der lange Druck gilt mit dem Stift.
            tap(app.buttons["pen.0"])
        }
        addAssignment("ring.assignment", note: "Zirkel kaufen", at: 0.60, on: canvas)
        XCTAssertTrue(element("assignment.sign.1").waitForExistence(timeout: 8))
        tap(app.buttons["page.first"])
        XCTAssertTrue(waitForValue("Aufträge", of: indicator))
        openNoteSearch().typeText("alltag")
        XCTAssertTrue(waitForLabel("1 Treffer", of: count), "Auf der Auftragsliste steht nur die Zahl der Treffer")
        tap(next)
        XCTAssertTrue(waitForLabel("Treffer 1 von 1", of: count))
        XCTAssertTrue(waitForValue("2 / 2", of: indicator))

        // Schließen über die Leiste; erneut öffnen: leeres Feld; Schließen über den Knopf der oberen Leiste.
        tap(app.buttons["search.marks.close"])
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "„Suche schließen“ blendet die Leiste aus")
        XCTAssertEqual(openNoteSearch().value as? String, "In der Notiz suchen", "Nach dem Schließen ist das Suchwort weg")
        if !app.buttons["editor.search"].waitForExistence(timeout: 2) {
            tap(app.buttons["editor.more"])
        }
        tap(app.buttons["editor.search"])
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "Der Suchknopf schließt die offene Suche")
    }

    /// Schließt die Farbauswahl des Farbspeichers, ohne (weiter) zu wählen: Fenster auf dem iPad, Blatt auf dem iPhone.
    ///
    /// - Parameter swatch: ein Farbfeld der Auswahl; es muss danach verschwunden sein.
    func closeColorChooser(_ swatch: XCUIElement) {
        if isPhone {
            let handle = app.navigationBars["Farbe ersetzen"].firstMatch
            if handle.waitForExistence(timeout: 3) {
                swipeSheetAway(handle)
            } else {
                swipeSheetAway(app.staticTexts["Farbe ersetzen"])
            }
            XCTAssertTrue(swatch.waitForNonExistence(timeout: 8), "Die Farbauswahl schließt sich nicht")
        } else {
            // Die Tastatur des Textfelds steht: Ein Tipp in die untere Hälfte träfe ihre Tasten, nicht die App.
            XCTAssertTrue(swatch.waitForExistence(timeout: 8), "Die Farbauswahl fehlt")
            Thread.sleep(forTimeInterval: 0.4)
            // Daneben heißt: neben dem Fenster der Auswahl. Wo es steht, hängt von der Größe des App-Fensters ab
            // (im Modus „Fenster-Apps“ reicht es bis an den oberen Rand) – also an der breiteren freien Seite tippen.
            let window = app.windows.firstMatch.frame
            let chooser = app.popovers.firstMatch.frame
            var beside = CGVector(dx: 0.5, dy: 0.055)
            if !chooser.isEmpty, chooser.minY - window.minY < window.height * 0.11 {
                let left = chooser.minX - window.minX
                let right = window.maxX - chooser.maxX
                let x = left > right ? window.minX + left / 2 : chooser.maxX + right / 2
                beside.dx = (x - window.minX) / window.width
            }
            app.windows.firstMatch.coordinate(withNormalizedOffset: beside).tap()
            XCTAssertTrue(swatch.waitForNonExistence(timeout: 8), "Die Farbauswahl schließt sich nicht durch Tipp daneben")
        }
    }

    /// Farbe des einzigen Textfelds einer Seite in der Test-Ablage.
    ///
    /// - Parameters:
    ///   - text: Text des Textfelds.
    ///   - folder: Ordner der Notiz.
    /// - Returns: gespeicherte Farbe als Hex-Text oder `nil`.
    func storedColor(ofText text: String, in folder: URL) -> String? {
        let elements = storedPage(0, in: folder)["elements"] as? [[String: Any]] ?? []
        return elements.first { $0["text"] as? String == text }?["colorHex"] as? String
    }

    /// Gemeinsamer Farbspeicher (Auftrag 3.7): Tipp wählt die Farbe des Textfelds, langer Druck ersetzt eine Farbe
    /// über die Farbauswahl, Schließen ohne Wahl ändert nichts, die Farbe eines vorhandenen Textfelds bleibt
    /// erhalten, die Stiftleiste (iPad) zeigt denselben Farbspeicher.
    func testPaletteColors() throws {
        let canvas = openNewNotebook("Farben")
        let folder = try XCTUnwrap(try noteFolders().first)
        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.text"])
        typeIntoNewTextBox("alt")
        let spot = app.buttons["element.color.4"]
        XCTAssertTrue(spot.waitForExistence(timeout: 8), "Farben des Farbspeichers fehlen in der Leiste des Textfelds")
        let old = spot.label
        spot.tap()
        XCTAssertTrue(waitUntil { spot.isSelected }, "Ein Tipp wählt die Farbe des Textfelds")
        XCTAssertFalse(app.buttons["element.color.own"].exists, "Die Farbe steht im Farbspeicher")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 8), "Tastatur bleibt stehen")
        XCTAssertTrue(waitUntil(timeout: 10) { self.storedColor(ofText: "alt", in: folder)?.uppercased() == old.uppercased() })

        // Zweites Textfeld; langer Druck öffnet die Farbauswahl – erst ohne Wahl schließen.
        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.text"])
        typeIntoNewTextBox("neu")
        XCTAssertTrue(spot.waitForExistence(timeout: 8))
        spot.press(forDuration: 1.0)
        let yellow = app.otherElements[SystemNames.paletteYellow]
        XCTAssertTrue(yellow.waitForExistence(timeout: 15), "Der lange Druck öffnet die Farbauswahl")
        shot("64-Farbe-ersetzen")
        closeColorChooser(yellow)
        XCTAssertEqual(spot.label, old, "Schließen ohne Wahl ändert den Farbspeicher nicht")

        // Farbe ersetzen: Der Platz trägt die neue Farbe, das gewählte Textfeld bekommt sie.
        spot.press(forDuration: 1.0)
        XCTAssertTrue(yellow.waitForExistence(timeout: 15))
        yellow.tap()
        XCTAssertTrue(waitUntil(timeout: 8) { spot.label != old }, "Die gewählte Farbe ersetzt die alte im Farbspeicher")
        let new = spot.label
        closeColorChooser(yellow)
        XCTAssertTrue(waitUntil { spot.isSelected }, "Das gewählte Textfeld bekommt die neue Farbe")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 8), "Tastatur bleibt stehen")
        XCTAssertTrue(waitUntil(timeout: 10) { self.storedColor(ofText: "neu", in: folder)?.uppercased() == new.uppercased() })
        XCTAssertEqual(storedColor(ofText: "alt", in: folder)?.uppercased(), old.uppercased(), "Die Farbe des vorhandenen Textfelds bleibt erhalten")

        // Das alte Textfeld zeigt seine Farbe als eigene Farbe vor dem Farbspeicher.
        let kept = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'element.text' AND (value CONTAINS 'alt' OR label CONTAINS 'alt')")).firstMatch
        XCTAssertTrue(kept.waitForExistence(timeout: 5), "Textfeld „alt“ fehlt")
        // Auf dem iPad liegen Textfelder unter der Handschrift; gewählt werden sie im Modus „Textfelder und Bilder“.
        let elementsMode = app.buttons["tool.elements"]
        if !isPhone, !elementsMode.isSelected {
            tap(elementsMode)
        }
        // Unten links antippen: Die Mitte des Textfelds kann unter der schwebenden Stiftleiste liegen.
        kept.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.88)).tap()
        let own = app.buttons["element.color.own"]
        if !own.waitForExistence(timeout: 4) {
            // Auf kleineren iPads steht das Blatt nach der Eingabe noch verschoben, das alte Textfeld liegt
            // außerhalb des Ausschnitts: Der erste Tipp rollt es nur herein, erst der zweite trifft es.
            kept.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.88)).tap()
        }
        XCTAssertTrue(own.waitForExistence(timeout: 8), "Die Farbe außerhalb des Farbspeichers wird gezeigt")
        XCTAssertEqual(own.label.uppercased(), old.uppercased())
        XCTAssertTrue(own.isSelected)
        XCTAssertFalse(spot.isSelected)
        shot("65-Eigene-Farbe-des-Textfelds")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()

        // Stiftleiste (iPad): derselbe Farbspeicher; dort ersetzt der lange Druck ebenfalls.
        guard !isPhone else {
            return
        }
        tap(app.buttons["pen.1"])
        tap(app.buttons["pen.1"])
        let penSpot = app.buttons["color.4"]
        XCTAssertTrue(penSpot.waitForExistence(timeout: 8), "Fenster des Stifts fehlt")
        XCTAssertEqual(penSpot.label.uppercased(), new.uppercased(), "Stifte und Textfelder teilen den Farbspeicher")
        let other = app.buttons["color.5"]
        let before = other.label
        other.press(forDuration: 1.0)
        XCTAssertTrue(yellow.waitForExistence(timeout: 15), "Der lange Druck öffnet die Farbauswahl auch im Fenster des Stifts")
        yellow.tap()
        // Gelb steht schon im Farbspeicher: kein doppelter Eintrag, der Stift bekommt die vorhandene Farbe.
        dismissWithoutChoice(yellow)
        XCTAssertEqual(other.label, before, "Eine Farbe steht nicht doppelt im Farbspeicher")
        XCTAssertTrue(waitUntil { penSpot.isSelected }, "Der Stift bekommt die gewählte Farbe")
    }

    /// Zuletzt gezeigte Seite (Auftrag 3.9): Beim Öffnen erscheint die Seite, die zuletzt gezeigt wurde – auch die
    /// Auftragsliste; ohne gemerkte Seite die letzte; ein Aufruf mit Ziel geht vor; ist die Seite gelöscht, die nächstgelegene.
    func testLastShownPage() throws {
        let opened = try openNotebookWithThreePages("Merken")
        addAssignment("ring.assignment", note: "Merken", at: 0.35, on: element("editor.canvas"))
        let indicator = element("page.indicator")
        let card = app.buttons["note.Merken"]
        tap(app.buttons["page.previous"])
        XCTAssertTrue(waitForValue("2 / 3", of: indicator))
        leaveEditor()
        tap(card)
        XCTAssertTrue(indicator.waitForExistence(timeout: 10))
        XCTAssertTrue(waitForValue("2 / 3", of: indicator), "Es erscheint die zuletzt gezeigte Seite")

        // Auch die Auftragsliste wird gemerkt.
        tap(app.buttons["page.first"])
        XCTAssertTrue(waitForValue("Aufträge", of: indicator))
        leaveEditor()
        tap(card)
        XCTAssertTrue(element("list.page").waitForExistence(timeout: 10), "Zuletzt war die Auftragsliste zu sehen")
        tap(app.buttons["page.next"])
        tap(app.buttons["page.next"])
        XCTAssertTrue(waitForValue("2 / 3", of: indicator))
        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.text"])
        typeIntoNewTextBox("Zielwort")
        element("editor.canvas").coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()
        tap(app.buttons["page.next"])
        XCTAssertTrue(waitForValue("3 / 3", of: indicator))
        leaveEditor()

        // Ein Aufruf mit Ziel geht vor: Der Suchtreffer liegt auf Seite 2, gemerkt ist Seite 3.
        let search = app.searchFields.firstMatch
        tap(search)
        search.typeText("zielwort")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Zielwort'")).firstMatch.waitForExistence(timeout: 10), "Treffertext fehlt")
        tap(card)
        XCTAssertTrue(indicator.waitForExistence(timeout: 10))
        XCTAssertTrue(waitForValue("2 / 3", of: indicator), "Der Suchtreffer geht der gemerkten Seite vor")
        tap(app.buttons["search.marks.close"])
        leaveEditor()

        // Die gemerkte Seite (jetzt Seite 2) wird von außen gelöscht: Es erscheint die nächstgelegene.
        try rewriteNote(in: opened.folder) { fields in
            var pages = fields["pageIDs"] as? [String] ?? []
            pages.remove(at: 1)
            fields["pageIDs"] = pages
            fields["modifiedAt"] = self.storageTimestamp()
        }
        try FileManager.default.removeItem(at: opened.folder.appendingPathComponent("Seiten/\(opened.pages[1])"))
        let cancel = app.buttons["Abbrechen"]
        if cancel.exists {
            cancel.tap()
        }
        tap(card)
        XCTAssertTrue(indicator.waitForExistence(timeout: 10))
        XCTAssertTrue(waitForValue("2 / 2", of: indicator), "Gibt es die gemerkte Seite nicht mehr, erscheint die nächstgelegene")
    }

    /// Lupe in der Stiftleiste (Auftrag 3.6) und runde Stiftpalette in neuer Gestalt (Auftrag 3.4), hell und dunkel.
    ///
    /// Nur auf dem iPad: Stiftleiste und Lupe gibt es auf dem iPhone nicht.
    func testToolbarLensAndRing() throws {
        let canvas = openNewNotebook("Werkzeug")
        guard !isPhone else {
            XCTAssertFalse(app.buttons["editor.lens"].exists, "auf dem iPhone gibt es keine Lupe")
            throw XCTSkip("Stiftleiste und Lupe gibt es nur auf dem iPad")
        }
        let lens = app.buttons["editor.lens"]
        XCTAssertTrue(lens.waitForExistence(timeout: 8), "Die Lupe steht in der Stiftleiste")
        XCTAssertEqual(lens.label, "Lupe")
        let ring = app.buttons["tool.ring"]
        XCTAssertEqual(lens.frame.midY, ring.frame.midY, accuracy: 2, "Die Lupe steht in der Reihe der Stiftleiste")
        XCTAssertTrue(lens.frame.maxX <= app.buttons["tool.eraser"].frame.minX + 1, "Die Lupe steht direkt vor dem Radierer")
        XCTAssertFalse(lens.isSelected)
        tap(app.buttons["editor.more"])
        XCTAssertTrue(app.buttons["editor.export"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(identifier: "editor.lens").count, 1, "Im Menü „Mehr“ steht die Lupe nur, wenn die Leiste keinen Platz hat")
        dismissWithoutChoice(app.buttons["editor.export"])
        lens.tap()
        XCTAssertTrue(element("lens.strip").waitForExistence(timeout: 8), "Die Lupenleiste erscheint")
        XCTAssertTrue(waitUntil { lens.isSelected }, "Der Knopf ist hervorgehoben, solange die Lupe an ist")
        shot("66-Lupe-in-der-Stiftleiste")
        lens.tap()
        XCTAssertTrue(element("lens.strip").waitForNonExistence(timeout: 8))
        XCTAssertFalse(lens.isSelected)

        // Dass die Lupe bei Platzmangel im Menü „Mehr“ steht und dort genauso wirkt, belegt testToolbarOrderAndOverflow.

        // Stiftpalette: Einträge und Tippflächen; hell und dunkel.
        tap(ring)
        let assignment = app.buttons["ring.assignment"], delegation = app.buttons["ring.delegation"]
        XCTAssertTrue(assignment.waitForExistence(timeout: 8), "Eintrag „Auftrag“ fehlt")
        XCTAssertTrue(delegation.exists, "Eintrag „Delegation“ fehlt")
        for identifier in ["ring.undo", "ring.redo", "ring.eraser", "ring.slip", "ring.shape.ellipse", "ring.pen.0", "ring.color.0"] {
            let button = app.buttons[identifier]
            XCTAssertTrue(button.exists, "\(identifier) fehlt")
            XCTAssertGreaterThanOrEqual(button.frame.width, 43.5, "Tippfläche von \(identifier) ist zu schmal")
            XCTAssertGreaterThanOrEqual(button.frame.height, 43.5, "Tippfläche von \(identifier) ist zu niedrig")
        }
        shot("67-Stiftpalette-hell")
        XCUIDevice.shared.appearance = .dark
        addTeardownBlock {
            XCUIDevice.shared.appearance = .light
        }
        XCTAssertTrue(assignment.waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1)
        shot("68-Stiftpalette-dunkel")
        XCUIDevice.shared.appearance = .light
        tap(app.buttons["ring.color.1"])
        assertRingClosed("nach der Farbe")
        tap(ring)
        XCTAssertTrue(waitUntil { self.app.buttons["ring.color.1"].isSelected }, "Die gewählte Farbe ist markiert")
        closeRing()
        _ = canvas
    }
}
