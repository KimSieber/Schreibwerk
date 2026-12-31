//
//  LibraryDialogTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.1)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Oberflächentests der Dialoge der Bibliothek und der
//  Einstellungen – jedes Blatt, jeder Hinweis, jede Rückfrage und jedes Menü
//  wird geöffnet, jedes Bedienelement bedient und seine Wirkung geprüft,
//  auch „Abbrechen“ und das Schließen ohne Eingabe. Welcher Test welches
//  Bedienelement belegt, steht in `Werkzeuge/Pruefung/dialoge.json`.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen), DialogSupport.
//

import XCTest

extension SchreibwerkUITests {
    /// Legt über das Formular einen Ordner an.
    ///
    /// - Parameter name: Name des Ordners.
    func addFolder(_ name: String) {
        showSidebar()
        tap(element("folder.new"))
        let field = app.textFields["folder.form.name"]
        tap(field)
        field.typeText(name + "\n")
        saveForm()
        XCTAssertTrue(element("folder." + name).waitForExistence(timeout: 8), "Ordner \(name) fehlt")
    }

    /// Legt über das Formular ein Notizbuch an, ohne es zu öffnen.
    ///
    /// - Parameter title: Titel des Notizbuchs.
    /// - Returns: Karte des Notizbuchs.
    @discardableResult
    func addNotebook(_ title: String) -> XCUIElement {
        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.notebook"])
        let field = app.textFields["note.form.title"]
        tap(field)
        field.typeText(title + "\n")
        saveForm()
        let card = app.buttons["note." + title]
        XCTAssertTrue(card.waitForExistence(timeout: 8), "Notizbuch \(title) fehlt")
        return card
    }

    /// Zeigt einen Bereich der Bibliothek.
    ///
    /// - Parameter identifier: Kennung der Zeile in der Seitenleiste.
    func showSection(_ identifier: String) {
        showSidebar()
        tap(element(identifier))
    }

    /// Prüft die Reihenfolge zweier Karten im Raster.
    ///
    /// - Parameters:
    ///   - first: Karte, die vorn stehen soll.
    ///   - second: Karte, die dahinter stehen soll.
    /// - Returns: `true`, wenn `first` innerhalb von sechs Sekunden vor `second` steht (Zeile, dann Spalte).
    func stands(_ first: XCUIElement, before second: XCUIElement) -> Bool {
        waitUntil {
            guard first.exists, second.exists else {
                return false
            }
            let one = first.frame, two = second.frame
            return one.minY < two.minY - 20 || (abs(one.minY - two.minY) <= 20 && one.minX < two.minX)
        }
    }

    /// Formulare „Neues Notizbuch“, „Neue Notiz“ und „Notiz bearbeiten“: jedes Feld, „Abbrechen“,
    /// Schließen ohne Eingabe, „Anlegen“ und „Sichern“.
    func testDialogNoteForm() {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        addFolder("Schule")
        showSection("section.all")
        let title = app.textFields["note.form.title"]
        let add = app.buttons["note.add"]

        // Menü „Hinzufügen“ ohne Auswahl schließen.
        tap(add)
        dismissWithoutChoice(app.buttons["note.add.notebook"])
        XCTAssertFalse(title.exists, "Ohne Auswahl öffnet sich kein Formular")

        // „Abbrechen“ verwirft die Eingaben.
        tap(add)
        tap(app.buttons["note.add.notebook"])
        tap(title)
        title.typeText("Verworfen\n")
        tap(app.buttons["form.cancel"])
        XCTAssertTrue(title.waitForNonExistence(timeout: 8))
        XCTAssertFalse(app.buttons["note.Verworfen"].exists, "„Abbrechen“ legt nichts an")

        // Schließen ohne Eingabe: das Blatt nach unten wischen.
        tap(add)
        tap(app.buttons["note.add.notebook"])
        swipeSheetAway(app.navigationBars["Neues Notizbuch"])
        XCTAssertTrue(title.waitForNonExistence(timeout: 8), "Das Blatt lässt sich nicht wegwischen")
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].exists, "Wegwischen legt nichts an")

        // Alle Felder füllen und anlegen.
        tap(add)
        tap(app.buttons["note.add.notebook"])
        tap(title)
        title.typeText("Chemie\n")
        tap(app.buttons["swatch.#1D9E75"])
        choosePickerValue("Kariert", in: "note.form.style")
        choosePickerValue("A5 hoch", in: "note.form.format")
        choosePickerValue("Schule", in: "note.form.folder")
        shot("40-Formular-Notizbuch")
        saveForm()
        let card = app.buttons["note.Chemie"]
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        showSection("folder.Schule")
        XCTAssertTrue(card.waitForExistence(timeout: 8), "Das Notizbuch liegt im gewählten Ordner")

        // Bearbeiten zeigt die Angaben; „Abbrechen“ lässt sie stehen.
        choose("Bearbeiten", for: card)
        XCTAssertTrue(app.navigationBars["Notiz bearbeiten"].waitForExistence(timeout: 8))
        XCTAssertEqual(title.value as? String, "Chemie")
        XCTAssertTrue(app.buttons["swatch.#1D9E75"].isSelected, "Die gewählte Einbandfarbe ist gemerkt")
        XCTAssertTrue(pickerShows("Kariert", in: "note.form.style"))
        XCTAssertTrue(pickerShows("A5 hoch", in: "note.form.format"))
        XCTAssertTrue(pickerShows("Schule", in: "note.form.folder"))
        tap(title)
        title.typeText(" alt\n")
        tap(app.buttons["swatch.#7F77DD"])
        choosePickerValue("Gepunktet", in: "note.form.style")
        tap(app.buttons["form.cancel"])
        XCTAssertTrue(title.waitForNonExistence(timeout: 8))
        XCTAssertTrue(card.exists, "„Abbrechen“ lässt den Titel stehen")
        XCTAssertFalse(app.buttons["note.Chemie alt"].exists)

        // Bearbeiten: jedes Feld ändern und sichern.
        choose("Bearbeiten", for: card)
        XCTAssertTrue(pickerShows("Kariert", in: "note.form.style"), "„Abbrechen“ lässt die Lineatur stehen")
        XCTAssertTrue(app.buttons["swatch.#1D9E75"].isSelected, "„Abbrechen“ lässt die Einbandfarbe stehen")
        tap(title)
        title.typeText(" 2\n")
        tap(app.buttons["swatch.#7F77DD"])
        choosePickerValue("Gepunktet", in: "note.form.style")
        choosePickerValue("Quadrat", in: "note.form.format")
        choosePickerValue("Ohne Ordner", in: "note.form.folder")
        saveForm()
        XCTAssertTrue(app.buttons["note.Chemie 2"].waitForNonExistence(timeout: 8), "Das Notizbuch hat den Ordner verlassen")
        showSection("section.all")
        let renamed = app.buttons["note.Chemie 2"]
        XCTAssertTrue(renamed.waitForExistence(timeout: 8), "„Sichern“ übernimmt den Titel")
        choose("Bearbeiten", for: renamed)
        XCTAssertTrue(app.buttons["swatch.#7F77DD"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["swatch.#7F77DD"].isSelected)
        XCTAssertTrue(pickerShows("Gepunktet", in: "note.form.style"))
        XCTAssertTrue(pickerShows("Quadrat", in: "note.form.format"))
        XCTAssertTrue(pickerShows("Ohne Ordner", in: "note.form.folder"))
        swipeSheetAway(app.navigationBars["Notiz bearbeiten"])
        XCTAssertTrue(title.waitForNonExistence(timeout: 8))

        // Lose Notiz: kein Einband; „Abbrechen“ und „Anlegen“.
        tap(add)
        tap(app.buttons["note.add.loose"])
        XCTAssertTrue(app.navigationBars["Neue Notiz"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["swatch.#1D9E75"].exists, "Eine lose Notiz hat keinen Einband")
        tap(app.buttons["form.cancel"])
        XCTAssertTrue(title.waitForNonExistence(timeout: 8))
        XCTAssertFalse(app.buttons["note.Notiz"].exists)
        tap(add)
        tap(app.buttons["note.add.loose"])
        tap(title)
        title.typeText("Zettel\n")
        choosePickerValue("Liniert", in: "note.form.style")
        choosePickerValue("Letter hoch", in: "note.form.format")
        choosePickerValue("Schule", in: "note.form.folder")
        saveForm()
        showSection("folder.Schule")
        XCTAssertTrue(app.buttons["note.Zettel"].waitForExistence(timeout: 8), "Die lose Notiz liegt im gewählten Ordner")
    }

    /// Formulare „Neuer Ordner“ und „Ordner bearbeiten“, Kontextmenü des Ordners und die Rückfrage vor dem Löschen.
    func testDialogFolderForm() {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        let name = app.textFields["folder.form.name"]
        showSidebar()

        // „Abbrechen“ und Wegwischen legen nichts an.
        tap(element("folder.new"))
        tap(name)
        name.typeText("Verworfen\n")
        tap(app.buttons["form.cancel"])
        XCTAssertTrue(name.waitForNonExistence(timeout: 8))
        XCTAssertFalse(element("folder.Verworfen").exists, "„Abbrechen“ legt keinen Ordner an")
        tap(element("folder.new"))
        swipeSheetAway(app.navigationBars["Neuer Ordner"])
        XCTAssertTrue(name.waitForNonExistence(timeout: 8), "Das Blatt lässt sich nicht wegwischen")
        XCTAssertFalse(element("folder.Neuer Ordner").exists, "Wegwischen legt keinen Ordner an")

        // Anlegen mit Name und Farbe.
        tap(element("folder.new"))
        tap(name)
        name.typeText("Schule\n")
        tap(app.buttons["swatch.#1D9E75"])
        saveForm()
        let folder = element("folder.Schule")
        XCTAssertTrue(folder.waitForExistence(timeout: 8))

        // Kontextmenü ohne Auswahl schließen.
        folder.press(forDuration: 1.0)
        dismissWithoutChoice(app.buttons["Ordner bearbeiten"])
        XCTAssertFalse(name.exists)
        XCTAssertTrue(folder.exists)

        // Bearbeiten: „Abbrechen“ lässt Name und Farbe stehen.
        folder.press(forDuration: 1.0)
        tap(app.buttons["Ordner bearbeiten"])
        XCTAssertTrue(app.navigationBars["Ordner bearbeiten"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["swatch.#1D9E75"].isSelected, "Die gewählte Farbe ist gemerkt")
        tap(name)
        name.typeText(" alt\n")
        tap(app.buttons["swatch.#E24B4A"])
        tap(app.buttons["form.cancel"])
        XCTAssertTrue(name.waitForNonExistence(timeout: 8))
        XCTAssertTrue(folder.exists, "„Abbrechen“ lässt den Namen stehen")
        XCTAssertFalse(element("folder.Schule alt").exists)

        // Bearbeiten: „Sichern“ übernimmt Name und Farbe.
        folder.press(forDuration: 1.0)
        tap(app.buttons["Ordner bearbeiten"])
        XCTAssertTrue(app.buttons["swatch.#1D9E75"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["swatch.#1D9E75"].isSelected, "„Abbrechen“ lässt die Farbe stehen")
        tap(name)
        name.typeText(" 2\n")
        tap(app.buttons["swatch.#E24B4A"])
        saveForm()
        let renamed = element("folder.Schule 2")
        XCTAssertTrue(renamed.waitForExistence(timeout: 8), "„Sichern“ übernimmt den Namen")
        renamed.press(forDuration: 1.0)
        tap(app.buttons["Ordner bearbeiten"])
        XCTAssertTrue(app.buttons["swatch.#E24B4A"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["swatch.#E24B4A"].isSelected, "„Sichern“ übernimmt die Farbe")
        tap(app.buttons["form.cancel"])
        XCTAssertTrue(name.waitForNonExistence(timeout: 8))

        // Löschen: Rückfrage ohne Auswahl schließen, dann bestätigen.
        renamed.press(forDuration: 1.0)
        tap(app.buttons["Ordner löschen"])
        dismissWithoutChoice(app.buttons["folder.delete.confirm"])
        XCTAssertTrue(renamed.exists, "Ohne Bestätigung bleibt der Ordner")
        renamed.press(forDuration: 1.0)
        tap(app.buttons["Ordner löschen"])
        tap(app.buttons["folder.delete.confirm"])
        XCTAssertTrue(renamed.waitForNonExistence(timeout: 8), "Der Ordner ist gelöscht")
    }

    /// Kontextmenü einer Notiz mit „In Ordner bewegen“, Menü der Sortierung, Blatt der Aufträge aus der Bibliothek.
    func testDialogNoteMenus() {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        addFolder("Schule")
        showSection("section.all")
        let anton = addNotebook("Anton")
        let zebra = addNotebook("Zebra")

        // Kontextmenü ohne Auswahl schließen.
        XCTAssertTrue(anton.waitForExistence(timeout: 8))
        anton.press(forDuration: 1.0)
        dismissWithoutChoice(app.buttons["Duplizieren"])
        XCTAssertFalse(app.buttons["note.Anton Kopie"].exists, "Ohne Auswahl geschieht nichts")

        // „Öffnen“.
        choose("Öffnen", for: anton)
        XCTAssertTrue(element("editor.canvas").waitForExistence(timeout: 10), "„Öffnen“ zeigt die Notiz")
        leaveEditor()

        // „Bearbeiten“ öffnet das Formular.
        choose("Bearbeiten", for: anton)
        XCTAssertTrue(app.navigationBars["Notiz bearbeiten"].waitForExistence(timeout: 8))
        tap(app.buttons["form.cancel"])
        XCTAssertTrue(app.buttons["form.cancel"].waitForNonExistence(timeout: 8))

        // „Aufträge“: Blatt mit „Fertig“ schließen und wegwischen.
        choose("Aufträge", for: anton)
        XCTAssertTrue(element("assignments.empty").waitForExistence(timeout: 8), "Die Listen der Aufträge sind leer")
        tap(app.buttons["Delegationen"])
        XCTAssertTrue(app.buttons["Nach Empfänger"].waitForExistence(timeout: 8), "Delegationen lassen sich gruppieren")
        tap(app.buttons["assignments.close"])
        XCTAssertTrue(app.buttons["assignments.close"].waitForNonExistence(timeout: 8))
        choose("Aufträge", for: anton)
        swipeSheetAway(app.navigationBars["Anton"])
        XCTAssertTrue(app.buttons["assignments.close"].waitForNonExistence(timeout: 8), "Das Blatt lässt sich nicht wegwischen")

        // Sortierung: Menü ohne Auswahl schließen, dann jede Reihenfolge.
        tap(app.buttons["sort.menu"])
        dismissWithoutChoice(app.buttons["Titel"])
        tap(app.buttons["sort.menu"])
        tap(app.buttons["Titel"])
        XCTAssertTrue(stands(anton, before: zebra), "Nach Titel steht Anton vor Zebra")
        tap(app.buttons["sort.menu"])
        tap(app.buttons["Zuletzt angelegt"])
        XCTAssertTrue(stands(zebra, before: anton), "Zuletzt angelegt wurde Zebra")

        // „In Ordner bewegen“: in den Ordner und wieder heraus.
        choose("In Ordner bewegen", for: anton)
        tap(app.buttons["Schule"])
        showSection("folder.Schule")
        XCTAssertTrue(anton.waitForExistence(timeout: 8), "Die Notiz liegt im Ordner")
        XCTAssertFalse(zebra.exists)
        choose("In Ordner bewegen", for: anton)
        tap(app.buttons["Ohne Ordner"])
        XCTAssertTrue(anton.waitForNonExistence(timeout: 8), "Die Notiz hat den Ordner verlassen")
        showSection("section.all")
        tap(app.buttons["sort.menu"])
        tap(app.buttons["Zuletzt geändert"])
        XCTAssertTrue(stands(anton, before: zebra), "Zuletzt geändert wurde Anton")

        // „Duplizieren“ und „In den Papierkorb“.
        choose("Duplizieren", for: anton)
        let copy = app.buttons["note.Anton Kopie"]
        XCTAssertTrue(copy.waitForExistence(timeout: 8))
        choose("In den Papierkorb", for: copy)
        XCTAssertTrue(copy.waitForNonExistence(timeout: 8), "Die Kopie liegt im Papierkorb")
        showSection("section.trash")
        XCTAssertTrue(copy.waitForExistence(timeout: 8))
    }

    /// Papierkorb: Kontextmenü, Rückfrage zur Notiz im Papierkorb, endgültiges Löschen und „Papierkorb leeren“.
    func testDialogTrash() {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        let anton = addNotebook("Anton")
        let berta = addNotebook("Berta")
        let caesar = addNotebook("Caesar")
        choose("In den Papierkorb", for: anton)
        choose("In den Papierkorb", for: berta)
        choose("In den Papierkorb", for: caesar)
        showSection("section.trash")
        XCTAssertTrue(caesar.waitForExistence(timeout: 8))

        // Kontextmenü im Papierkorb: ohne Auswahl schließen, „Wiederherstellen“.
        anton.press(forDuration: 1.0)
        dismissWithoutChoice(app.buttons["Wiederherstellen"])
        XCTAssertTrue(anton.exists)
        choose("Wiederherstellen", for: anton)
        XCTAssertTrue(anton.waitForNonExistence(timeout: 8), "Die Notiz hat den Papierkorb verlassen")

        // Kontextmenü „Endgültig löschen“: Rückfrage ohne Auswahl schließen, dann bestätigen.
        choose("Endgültig löschen", for: berta)
        dismissWithoutChoice(app.buttons["note.delete.confirm"])
        XCTAssertTrue(berta.exists, "Ohne Bestätigung bleibt die Notiz")
        choose("Endgültig löschen", for: berta)
        tap(app.buttons["note.delete.confirm"])
        XCTAssertTrue(berta.waitForNonExistence(timeout: 8), "Die Notiz ist gelöscht")

        // Tipp auf eine Notiz im Papierkorb: Rückfrage ohne Auswahl, „Endgültig löschen“ mit zweiter Rückfrage, „Wiederherstellen“.
        caesar.tap()
        dismissWithoutChoice(app.buttons["note.restore"])
        XCTAssertTrue(caesar.exists)
        caesar.tap()
        tap(app.buttons["note.delete"])
        dismissWithoutChoice(app.buttons["note.delete.confirm"])
        XCTAssertTrue(caesar.exists, "Ohne Bestätigung bleibt die Notiz")
        caesar.tap()
        tap(app.buttons["note.restore"])
        XCTAssertTrue(caesar.waitForNonExistence(timeout: 8), "Die Notiz ist wiederhergestellt")
        XCTAssertTrue(app.staticTexts["Der Papierkorb ist leer"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["trash.empty"].isEnabled, "Ein leerer Papierkorb lässt sich nicht leeren")

        // „Papierkorb leeren“: Rückfrage ohne Auswahl schließen, dann bestätigen.
        showSection("section.all")
        XCTAssertTrue(caesar.waitForExistence(timeout: 8))
        choose("In den Papierkorb", for: caesar)
        choose("In den Papierkorb", for: anton)
        showSection("section.trash")
        XCTAssertTrue(caesar.waitForExistence(timeout: 8))
        tap(app.buttons["trash.empty"])
        dismissWithoutChoice(app.buttons["trash.empty.confirm"])
        XCTAssertTrue(caesar.exists, "Ohne Bestätigung bleibt der Papierkorb gefüllt")
        tap(app.buttons["trash.empty"])
        tap(app.buttons["trash.empty.confirm"])
        XCTAssertTrue(app.staticTexts["Der Papierkorb ist leer"].waitForExistence(timeout: 8))
        XCTAssertFalse(anton.exists)
    }

    /// Hinweis der Bibliothek bei einem Fehler: Der Ordner der Notizen lässt sich nicht beschreiben, das Duplizieren schlägt fehl.
    ///
    /// Seit 0.3.2 bemerkt die Bibliothek selbst, wenn eine Notiz von außen gelöscht wird; die Karte verschwindet
    /// dann, bevor sich etwas an ihr auslösen ließe. Der Fehler entsteht deshalb über einen schreibgeschützten Ordner.
    func testDialogLibraryError() throws {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        let card = addNotebook("Fort")
        let folders = try noteFolders()
        XCTAssertEqual(folders.count, 1)
        let notes = folders[0].deletingLastPathComponent()
        let files = FileManager.default
        try files.setAttributes([.posixPermissions: 0o555], ofItemAtPath: notes.path)
        addTeardownBlock {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: notes.path)
        }
        choose("Duplizieren", for: card)
        let alert = app.alerts["Hinweis"]
        XCTAssertTrue(alert.waitForExistence(timeout: 8), "Der Fehler wird gemeldet")
        shot("41-Hinweis-Bibliothek")
        tapInAlert(alert.buttons["OK"])
        XCTAssertTrue(alert.waitForNonExistence(timeout: 8), "„OK“ schließt den Hinweis")
        XCTAssertFalse(app.buttons["note.Fort Kopie"].exists)
        try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: notes.path)

        // Von außen gelöscht: Bei der Rückkehr in die App bemerkt es die Bibliothek, die Karte verschwindet (SW-83).
        try files.removeItem(at: folders[0])
        leaveAndReturn()
        XCTAssertTrue(card.waitForNonExistence(timeout: 30), "Die gelöschte Notiz verschwindet aus der Bibliothek")
    }

    /// Einstellungen: Wegwischen, Belegung des Apple Pencil, erste Ordnerwahl mit „Weiter“, Ordnerwahl abbrechen und
    /// einen Ordner wählen, Hinweis „Ablage“, „Wieder in der App speichern“.
    func testDialogSettings() throws {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        let files = FileManager.default
        let target = try localFilesRoot().appendingPathComponent("Schreibwerk-Testablage", isDirectory: true)
        try? files.removeItem(at: target)
        try files.createDirectory(at: target, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: target)
        }
        addNotebook("Umzug")
        let done = app.buttons["settings.done"]
        let choose = app.buttons["storage.choose"]

        // Wegwischen schließt die Einstellungen.
        showSidebar()
        tap(app.buttons["settings.open"])
        swipeSheetAway(app.navigationBars["Einstellungen"])
        XCTAssertTrue(done.waitForNonExistence(timeout: 8), "Die Einstellungen lassen sich nicht wegwischen")
        tap(app.buttons["settings.open"])

        // Belegung der Gesten am Apple Pencil (nur iPad); die Wahl bleibt gemerkt.
        if !isPhone {
            choosePickerValue("Rückgängig", in: "pencil.doubleTap")
            choosePickerValue("Nichts", in: "pencil.squeeze")
            tap(done)
            XCTAssertTrue(done.waitForNonExistence(timeout: 8))
            tap(app.buttons["settings.open"])
            XCTAssertTrue(pickerShows("Rückgängig", in: "pencil.doubleTap"), "Die Belegung des Doppeltippens ist gemerkt")
            XCTAssertTrue(pickerShows("Nichts", in: "pencil.squeeze"), "Die Belegung des Drückens ist gemerkt")
        } else {
            XCTAssertFalse(element("pencil.doubleTap").exists, "Das iPhone kennt keinen Apple Pencil")
        }

        // Erste Ordnerwahl: „Weiter“ öffnet die Ordnerwahl; abbrechen lässt den Ort stehen.
        tap(choose)
        tapInAlert(app.buttons["storage.introduction.continue"])
        cancelFilePicker()
        XCTAssertTrue(locationShows("Testordner"), "Abbrechen lässt den Ablageort stehen")

        // Ordner wählen: Die Notizen ziehen um, der Hinweis „Ablage“ meldet es.
        tap(choose)
        tapInAlert(app.buttons["storage.introduction.continue"])
        openLocalFolder("Schreibwerk-Testablage")
        let notice = app.alerts["Ablage"]
        XCTAssertTrue(notice.waitForExistence(timeout: 30), "Der Ordnerwechsel wird gemeldet")
        XCTAssertTrue(notice.staticTexts.containing(NSPredicate(format: "label CONTAINS 'kopiert'")).firstMatch.exists, "Die Notizen wurden kopiert")
        shot("51-Hinweis-Ablage")
        tapInAlert(notice.buttons["OK"])
        XCTAssertTrue(notice.waitForNonExistence(timeout: 8), "„OK“ schließt den Hinweis")
        XCTAssertTrue(locationShows("Schreibwerk-Testablage"), "Der gewählte Ordner ist der Ablageort")
        XCTAssertTrue(files.fileExists(atPath: target.appendingPathComponent("schreibwerk.json").path), "Die Ablage liegt im gewählten Ordner")
        let moved = (try? files.contentsOfDirectory(atPath: target.appendingPathComponent("Notizen").path)) ?? []
        XCTAssertEqual(moved.filter { UUID(uuidString: $0) != nil }.count, 1, "Die Notiz ist umgezogen")

        // Zweite Ordnerwahl: ohne Erklärung; abbrechen.
        tap(choose)
        cancelFilePicker()
        XCTAssertFalse(app.alerts["Ordner für deine Notizen"].exists, "Die Erklärung erscheint nur vor der ersten Wahl")

        // „Wieder in der App speichern“.
        tap(app.buttons["storage.local"])
        XCTAssertTrue(locationShows("In der App"), "Die Ablage liegt wieder in der App")
        XCTAssertTrue(app.buttons["storage.local"].waitForNonExistence(timeout: 8))

        // Der gewählte Ordner ist beim nächsten Start nicht mehr erreichbar: Die App meldet es und bietet Auswege.
        tap(choose)
        openLocalFolder("Schreibwerk-Testablage")
        XCTAssertTrue(notice.waitForExistence(timeout: 30), "Der zweite Ordnerwechsel wird gemeldet")
        tapInAlert(notice.buttons["OK"])
        XCTAssertTrue(locationShows("Schreibwerk-Testablage"))
        app.terminate()
        try files.removeItem(at: target)
        app.launchArguments = ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        let unavailable = app.staticTexts["Ordner nicht erreichbar"]
        XCTAssertTrue(unavailable.waitForExistence(timeout: 20), "Der fehlende Ordner wird gemeldet")
        XCTAssertTrue(element("storage.cloudHint").exists, "Der Hinweis zum Cloud-Anbieter fehlt")
        shot("52-Ordner-nicht-erreichbar")
        tap(app.buttons["storage.retry"])
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(unavailable.exists, "Solange der Ordner fehlt, bleibt die Meldung")
        tap(choose)
        XCTAssertFalse(app.alerts["Ordner für deine Notizen"].exists)
        cancelFilePicker()
        XCTAssertTrue(unavailable.exists, "Abbrechen der Ordnerwahl lässt die Meldung stehen")
        tap(app.buttons["storage.local"])
        XCTAssertTrue(unavailable.waitForNonExistence(timeout: 20), "„In der App speichern“ öffnet die Bibliothek")
        showSidebar()
        tap(app.buttons["settings.open"])
        XCTAssertTrue(locationShows("In der App"), "Die Ablage liegt in der App")
        tap(done)
        XCTAssertTrue(done.waitForNonExistence(timeout: 8))
    }

    /// Abgleich in den Einstellungen: Schalter „Abgleichprotokoll“ und die Seite „Abgleichprüfung“ mit
    /// „Probe schreiben“, „Proben suchen“, Ergebnisanzeige und Stufe des Auffrischens. Der Simulator belegt
    /// Bedienung und Protokoll, nicht das Verhalten eines Dateianbieters.
    func testDialogSyncProbe() throws {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        let files = FileManager.default
        let logs = try storageRoot().appendingPathComponent("Protokoll", isDirectory: true)
        let probes = logs.appendingPathComponent("Proben", isDirectory: true)
        XCTAssertFalse(files.fileExists(atPath: logs.path), "Ohne Protokoll liegt nichts in der Ablage")
        showSidebar()
        tap(app.buttons["settings.open"])
        let done = app.buttons["settings.done"]

        // Schalter „Abgleichprotokoll“: aus im Auslieferungszustand; ein und wieder aus.
        revealInSettings("sync.log")
        let toggle = app.switches["sync.log"]
        XCTAssertEqual(toggle.value as? String, "0", "Das Protokoll ist zunächst aus")
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(waitUntil { toggle.value as? String == "1" }, "Der Schalter schaltet das Protokoll ein")
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(waitUntil { toggle.value as? String == "0" }, "Der Schalter schaltet das Protokoll aus")

        // Seite „Abgleichprüfung“.
        revealInSettings("sync.probe.open")
        tap(element("sync.probe.open"))
        let page = app.navigationBars["Abgleichprüfung"]
        XCTAssertTrue(page.waitForExistence(timeout: 8), "Die Seite der Abgleichprüfung öffnet sich")
        XCTAssertTrue(element("sync.probe.local").waitForExistence(timeout: 8), "Im Dokumentenordner der App ist kein Anbieter beteiligt – das wird gesagt")

        // „Probe schreiben“ legt die drei Proben ab.
        tap(app.buttons["sync.probe.write"])
        XCTAssertTrue(element("sync.probe.written").waitForExistence(timeout: 15), "Das Schreiben wird bestätigt")
        let written = ((try? files.contentsOfDirectory(atPath: probes.path)) ?? []).sorted()
        XCTAssertEqual(written.count, 2, "Ein Probenordner und die Zählerdatei: \(written)")
        let folder = try XCTUnwrap(written.first { !$0.hasSuffix(".zaehler.txt") })
        XCTAssertTrue(files.fileExists(atPath: probes.appendingPathComponent(folder + "/probe.txt").path))
        XCTAssertTrue(files.fileExists(atPath: probes.appendingPathComponent(folder + "/tief/probe.txt").path))
        shot("53-Abgleichpruefung")

        // „Proben suchen“: Zuerst gibt es kein anderes Gerät. Die Suche sieht danach noch eine halbe Minute lang
        // mehrmals nach; in dieser Zeit erscheint die Probe eines anderen Geräts (von außen angelegt).
        tap(app.buttons["sync.probe.search"])
        XCTAssertTrue(element("sync.probe.none").waitForExistence(timeout: 30), "Ohne anderes Gerät wird nichts gefunden")
        let busy = element("sync.probe.busy")
        XCTAssertTrue(waitUntil { busy.exists && busy.label.contains("noch einmal nach") }, "Die Suche kündigt die Nachschau an")
        XCTAssertFalse(app.buttons["sync.probe.search"].isEnabled, "Solange gesucht wird, ruht der Knopf")
        let other = "iPhone-TEST0002"
        let deep = probes.appendingPathComponent(other + "-3/tief", isDirectory: true)
        try files.createDirectory(at: deep, withIntermediateDirectories: true)
        let content = Data("3 12:00:00".utf8)
        try content.write(to: deep.appendingPathComponent("probe.txt"))
        try content.write(to: deep.deletingLastPathComponent().appendingPathComponent("probe.txt"))
        try content.write(to: probes.appendingPathComponent(other + ".zaehler.txt"))
        let finding = element("sync.probe.finding." + other)
        XCTAssertTrue(finding.waitForExistence(timeout: 45), "Die Nachschau findet die Probe, die inzwischen gekommen ist")
        XCTAssertTrue(finding.label.contains("Probe 3") && finding.label.contains("Sekunden"), "Je Fall steht die Wartezeit: \(finding.label)")
        XCTAssertTrue(busy.waitForNonExistence(timeout: 45), "Nach der letzten Nachschau ist die Suche beendet")
        // Eine neue Suche sieht die Probe sofort.
        tap(app.buttons["sync.probe.search"])
        XCTAssertTrue(waitUntil(timeout: 30) { finding.exists && finding.label.contains("ohne Auffrischen") }, "Die Probe des anderen Geräts wird gefunden")
        XCTAssertTrue(finding.label.contains("Probe 3"), "Der Zählerstand wird gezeigt: \(finding.label)")
        XCTAssertTrue(finding.label.contains("ohne Auffrischen"), "Je Fall steht die erste Stufe: \(finding.label)")
        XCTAssertFalse(finding.label.contains("nicht gesehen"), "Im Simulator ist alles zu sehen: \(finding.label)")
        shot("54-Abgleichpruefung-Ergebnis")

        XCTAssertTrue(busy.waitForNonExistence(timeout: 45), "Die Suche endet nach der letzten Nachschau")

        // Zurück: Die Prüfung hat das Protokoll eingeschaltet; es liegt im Ordner dieses Geräts.
        page.buttons.firstMatch.tap()
        revealInSettings("sync.log")
        XCTAssertTrue(waitUntil { toggle.value as? String == "1" }, "Die Abgleichprüfung schaltet das Protokoll ein")
        let devices = ((try? files.contentsOfDirectory(atPath: logs.path)) ?? []).filter { $0 != "Proben" && !$0.hasPrefix(".") }
        XCTAssertEqual(devices.count, 1, "Jedes Gerät schreibt in seinen eigenen Ordner: \(devices)")
        let own = logs.appendingPathComponent(try XCTUnwrap(devices.first))
        let days = ((try? files.contentsOfDirectory(atPath: own.path)) ?? []).filter { $0.hasSuffix(".log") }
        XCTAssertEqual(days.count, 1, "Eine Datei je Tag")
        let text = try String(contentsOf: own.appendingPathComponent(try XCTUnwrap(days.first)), encoding: .utf8)
        XCTAssertTrue(text.contains("probe-schreiben") && text.contains("proben-suchen") && text.contains("proben-ergebnis"), "Schreiben und Suchen stehen im Protokoll")
        XCTAssertTrue(text.contains("proben-nachschau"), "Auch die Nachschau steht im Protokoll")
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(waitUntil { toggle.value as? String == "0" }, "Ausschalten beendet auch die Frist der Prüfung")

        tap(done)
        XCTAssertTrue(done.waitForNonExistence(timeout: 8))
    }

    /// Schiebt das Formular der Einstellungen, bis ein Element zu sehen ist.
    ///
    /// - Parameters:
    ///   - identifier: Kennung des Elements.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func revealInSettings(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = element(identifier)
        var attempts = 0
        while !(target.exists && target.isHittable) && attempts < 5 {
            app.swipeUp()
            attempts += 1
        }
        XCTAssertTrue(target.waitForExistence(timeout: 4), "Element der Einstellungen fehlt: \(identifier)", file: file, line: line)
    }
}
