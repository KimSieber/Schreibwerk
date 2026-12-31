//
//  SchreibwerkUITests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 12.12.2026 (v0.0.3: Abläufe der Bibliothek); 13.12.2026
//  (v0.1.1–v0.1.4: Formulare sichern, Sperre, Fundstellen,
//  Seitenübersicht); 14.12.2026 (v0.1.5: Aufträge; v0.1.6: Lupenleiste;
//  v0.2: Bildschirmtastatur an ihrer sichtbaren Höhe erkannt)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Oberflächentests – starten die App auf Deutsch mit einer leeren
//  Test-Ablage, gehen die Abläufe durch und hängen Bildschirmfotos an das
//  Testergebnis.
//
//  Abhängigkeiten: XCTest, IdleWait.
//

import XCTest

/// Oberflächentests der App.
final class SchreibwerkUITests: XCTestCase {
    /// Die App unter Test.
    var app: XCUIApplication!

    /// Startet die App vor jedem Test auf Deutsch mit leerer Test-Ablage; iPads im Querformat, in einem Zusatzlauf im Hochformat.
    override func setUp() {
        continueAfterFailure = false
        IdleWait.install()
        IdleWait.isSkipped = false
        IdleWait.isStalled = false
        if UIDevice.current.userInterfaceIdiom == .pad {
            // Zusatzläufe im Hochformat: `TEST_RUNNER_HOCHFORMAT=1 xcodebuild test …`.
            XCUIDevice.shared.orientation = isPortraitRun ? .portrait : .landscapeLeft
        }
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE", "-UITestStorage", "fresh"]
        app.launch()
        expectFailuresInSmallWindow()
    }

    /// Hinweis für Simulatoren im Modus „Fenster-Apps“: Dort läuft die App in einem verkleinerten Fenster, das über den
    /// Bildschirmrand ragen kann; Gesten am unteren Rand treffen dann nichts, und Abläufe mit Ziehen scheitern, ohne
    /// dass die App einen Fehler hat. Schlägt ein Test dort fehl, erscheint er mit dieser Begründung als erwarteter
    /// Fehlschlag. Im Vollbild – dem Zustand, in dem der Prüflauf gilt – ändert sich nichts.
    func expectFailuresInSmallWindow() {
        guard !isPhone else {
            return
        }
        let window = app.windows.firstMatch
        guard window.waitForExistence(timeout: 10) else {
            return
        }
        // Der Startbildschirm des Systems füllt immer den ganzen Bildschirm.
        let screen = XCUIApplication(bundleIdentifier: "com.apple.springboard").frame.size
        guard screen.width > 0, screen.height > 0 else {
            return
        }
        let frame = window.frame.size
        guard frame.width * frame.height < 0.9 * screen.width * screen.height else {
            return
        }
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        XCTExpectFailure(
            "Der Simulator steht im Modus „Fenster-Apps“ (App-Fenster \(Int(frame.width)) × \(Int(frame.height)) statt Vollbild). "
                + "Oberflächentests gelten nur im Vollbild: Einstellungen › Multitasking & Gesten › Vollbild-Apps, oder einen anderen Simulator wählen.",
            options: options
        )
    }

    /// `true` auf dem iPhone: schmale Oberfläche ohne Stifteingabe.
    var isPhone: Bool {
        UIDevice.current.userInterfaceIdiom == .phone
    }

    /// `true` in einem Zusatzlauf im Hochformat auf dem iPad (`TEST_RUNNER_HOCHFORMAT=1`).
    var isPortraitRun: Bool {
        !isPhone && ProcessInfo.processInfo.environment["HOCHFORMAT"] == "1"
    }

    /// `true`, wenn die Seitenübersicht als Leiste neben dem Blatt steht: auf dem iPad im Querformat.
    /// Sonst – iPhone, iPad im Hochformat – ist sie ein Raster, das nach der Auswahl einer Seite dem Blatt weicht.
    var hasPageStrip: Bool {
        !isPhone && !isPortraitRun
    }

    /// Hängt ein Bildschirmfoto an das Testergebnis.
    ///
    /// - Parameter name: Name des Anhangs.
    func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Sucht ein Element beliebiger Art über seine Kennung.
    ///
    /// - Parameter identifier: Kennung für Oberflächentests.
    /// - Returns: erstes passendes Element.
    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Wartet auf ein Element und tippt es an.
    ///
    /// - Parameters:
    ///   - target: Element.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func tap(_ target: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let first = target.firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8), "Element fehlt: \(target)", file: file, line: line)
        first.tap()
    }

    /// Wartezeit, nach der ein Hinweis oder eine Rückfrage des Systems einen Tipp sicher annimmt (Sekunden).
    static let alertSettleTime: TimeInterval = 1.0

    /// Wartet auf einen Knopf in einem Hinweis oder einer Rückfrage des Systems und tippt ihn an.
    ///
    /// Solange ein Hinweis einblendet, nimmt das System keinen Tipp an: In einer Sonde (0.7, iPhone-Simulator) gingen
    /// Tipps bis 0,5 s nach dem Erscheinen verloren, ab 1,1 s kamen alle an. XCUITest wartet das meist von selbst ab,
    /// aber nicht immer; deshalb wird hier vor dem Tipp gewartet.
    ///
    /// - Parameters:
    ///   - button: Knopf des Hinweises.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func tapInAlert(_ button: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let first = button.firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8), "Knopf des Hinweises fehlt: \(button)", file: file, line: line)
        Thread.sleep(forTimeInterval: Self.alertSettleTime)
        first.tap()
    }

    /// Öffnet das Kontextmenü einer Miniatur der Seitenübersicht und führt darin etwas aus (M2-0bd12661).
    ///
    /// Solange das Menü einer ziehbaren Miniatur offen ist, wartet XCUITest vergeblich auf
    /// „App ruht“; bis zum Ende von `body` ist das Warten abgeschaltet (siehe `IdleWait`).
    ///
    /// - Parameters:
    ///   - page: Seitenzahl der Miniatur.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    ///   - body: Schritte im offenen Menü; bekommt den immer vorhandenen Eintrag „Seite duplizieren“.
    func withPageMenu(page: Int, file: StaticString = #filePath, line: UInt = #line, _ body: (XCUIElement) -> Void) {
        let cell = app.buttons["overview.page.\(page)"]
        XCTAssertTrue(cell.waitForExistence(timeout: 8), "Miniatur \(page) fehlt", file: file, line: line)
        IdleWait.install()
        IdleWait.isSkipped = true
        defer { IdleWait.isSkipped = false }
        cell.press(forDuration: 1.0)
        let entry = app.buttons["Seite duplizieren"].firstMatch
        guard entry.waitForExistence(timeout: 8) else {
            XCTFail("Kontextmenü der Miniatur \(page) fehlt", file: file, line: line)
            return
        }
        Thread.sleep(forTimeInterval: 0.6)
        body(entry)
    }

    /// Öffnet das Kontextmenü einer Miniatur und wählt einen Eintrag.
    ///
    /// - Parameters:
    ///   - item: Beschriftung des Menüeintrags.
    ///   - page: Seitenzahl der Miniatur.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func choosePageMenu(_ item: String, page: Int, file: StaticString = #filePath, line: UInt = #line) {
        withPageMenu(page: page, file: file, line: line) { _ in
            let entry = app.buttons[item].firstMatch
            XCTAssertTrue(entry.exists, "Menüeintrag fehlt: \(item)", file: file, line: line)
            if entry.exists {
                entry.tap()
            }
        }
    }

    /// Zieht eine Miniatur der Seitenübersicht auf eine andere.
    ///
    /// Gehalten wird eine halbe Sekunde: lang genug, dass das System die Miniatur anhebt, und so
    /// kurz, dass die Bewegung vor dem Kontextmenü beginnt.
    ///
    /// - Parameters:
    ///   - page: Seitenzahl der gezogenen Miniatur.
    ///   - target: Seitenzahl der Miniatur, auf der losgelassen wird.
    func dragPage(_ page: Int, onto target: Int) {
        IdleWait.install()
        IdleWait.isSkipped = true
        app.buttons["overview.page.\(page)"].press(
            forDuration: 0.5, thenDragTo: app.buttons["overview.page.\(target)"], withVelocity: .default, thenHoldForDuration: 0.5
        )
        Thread.sleep(forTimeInterval: 1.0)
        IdleWait.isSkipped = false
    }

    /// Tippt „Anlegen“ bzw. „Sichern“ eines Formulars und wartet, bis es sich geschlossen hat.
    ///
    /// Schließt sich das Formular nicht, wird einmal erneut getippt; der zweite Tipp
    /// wird im Testprotokoll vermerkt.
    ///
    /// - Parameters:
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func saveForm(file: StaticString = #filePath, line: UInt = #line) {
        let save = app.buttons["form.save"]
        tap(save, file: file, line: line)
        if save.waitForNonExistence(timeout: 3) {
            return
        }
        XCTContext.runActivity(named: "Formular noch offen: zweiter Tipp auf form.save") { _ in
            save.tap()
        }
        XCTAssertTrue(save.waitForNonExistence(timeout: 8), "Formular schließt sich nicht", file: file, line: line)
    }

    /// Sorgt dafür, dass die Seitenleiste zu sehen ist.
    func showSidebar() {
        if element("section.all").waitForExistence(timeout: 2), element("section.all").isHittable {
            return
        }
        let back = app.navigationBars.buttons["Schreibwerk"]
        if back.exists {
            back.tap()
            return
        }
        let toggle = app.buttons["ToggleSidebar"]
        if toggle.exists {
            toggle.tap()
        } else if !isPhone {
            // Im Hochformat trägt der Knopf diese Kennung nicht; er steht dann als erster in der Leiste.
            app.navigationBars.buttons.firstMatch.tap()
        }
    }

    /// Verlässt die geöffnete Notiz über den Zurück-Knopf der Leiste.
    func leaveEditor() {
        let bar = app.navigationBars.firstMatch
        for label in ["Alle Notizen", "Notizbücher", "Zurück", "Back"] {
            let button = bar.buttons[label]
            if button.exists {
                button.tap()
                return
            }
        }
        bar.buttons.firstMatch.tap()
    }

    /// Öffnet das Kontextmenü einer Notizkarte und wählt einen Eintrag.
    ///
    /// - Parameters:
    ///   - card: Notizkarte.
    ///   - item: Beschriftung des Eintrags.
    func choose(_ item: String, for card: XCUIElement) {
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        card.press(forDuration: 1.0)
        tap(app.buttons[item])
    }

    /// Bibliothek: Notizbuch, lose Notiz und Ordner anlegen, bewegen, öffnen, Papierkorb, wiederherstellen, löschen.
    func testLibraryFlow() {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        shot("01-Leere-Bibliothek")

        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.notebook"])
        let title = app.textFields["note.form.title"]
        tap(title)
        title.typeText("Biologie\n")
        tap(app.buttons["swatch.#1D9E75"])
        shot("02-Neues-Notizbuch")
        saveForm()
        let notebook = app.buttons["note.Biologie"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 8))

        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.loose"])
        saveForm()
        let loose = app.buttons["note.Notiz"]
        XCTAssertTrue(loose.waitForExistence(timeout: 8))

        showSidebar()
        tap(element("folder.new"))
        let name = app.textFields["folder.form.name"]
        tap(name)
        name.typeText("Studium\n")
        tap(app.buttons["swatch.#7F77DD"])
        saveForm()
        XCTAssertTrue(element("folder.Studium").waitForExistence(timeout: 8))
        shot("03-Bibliothek")

        tap(element("section.all"))
        choose("In Ordner bewegen", for: notebook)
        tap(app.buttons["Studium"])
        showSidebar()
        tap(element("folder.Studium"))
        XCTAssertTrue(notebook.waitForExistence(timeout: 8))
        XCTAssertFalse(loose.exists)
        shot("04-Ordner")

        notebook.tap()
        XCTAssertTrue(element("editor.canvas").waitForExistence(timeout: 8))
        shot("05-Notiz")
        leaveEditor()
        showSidebar()
        tap(element("section.all"))
        XCTAssertTrue(loose.waitForExistence(timeout: 8))

        choose("Duplizieren", for: loose)
        XCTAssertTrue(app.buttons["note.Notiz Kopie"].waitForExistence(timeout: 8))
        choose("Bearbeiten", for: loose)
        let editTitle = app.textFields["note.form.title"]
        tap(editTitle)
        editTitle.typeText(" Einkauf\n")
        saveForm()
        XCTAssertTrue(app.buttons["note.Notiz Einkauf"].waitForExistence(timeout: 8))

        choose("In den Papierkorb", for: notebook)
        choose("In den Papierkorb", for: app.buttons["note.Notiz Kopie"])
        showSidebar()
        tap(element("section.trash"))
        XCTAssertTrue(notebook.waitForExistence(timeout: 8))
        shot("06-Papierkorb")
        notebook.tap()
        tap(app.buttons["note.restore"])
        XCTAssertTrue(app.buttons["note.Notiz Kopie"].waitForExistence(timeout: 8))
        XCTAssertFalse(notebook.exists)
        tap(app.buttons["trash.empty"])
        tap(app.buttons["trash.empty.confirm"])
        XCTAssertTrue(app.staticTexts["Der Papierkorb ist leer"].waitForExistence(timeout: 8))

        showSidebar()
        tap(element("section.notebooks"))
        XCTAssertTrue(notebook.waitForExistence(timeout: 8))
        tap(app.buttons["sort.menu"])
        tap(app.buttons["Titel"])
        shot("07-Notizbuecher")
    }

    /// Ordner bearbeiten und löschen; die Notiz darin bleibt erhalten.
    func testFolderEditAndDelete() {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        showSidebar()
        tap(element("folder.new"))
        saveForm()
        let folder = element("folder.Neuer Ordner")
        XCTAssertTrue(folder.waitForExistence(timeout: 8))
        folder.tap()
        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.notebook"])
        saveForm()
        XCTAssertTrue(app.buttons["note.Notizbuch"].waitForExistence(timeout: 8))

        showSidebar()
        folder.press(forDuration: 1.0)
        tap(app.buttons["Ordner bearbeiten"])
        let name = app.textFields["folder.form.name"]
        tap(name)
        name.typeText(" Privat\n")
        saveForm()
        let renamed = element("folder.Neuer Ordner Privat")
        XCTAssertTrue(renamed.waitForExistence(timeout: 8))

        renamed.press(forDuration: 1.0)
        tap(app.buttons["Ordner löschen"])
        tap(app.buttons["folder.delete.confirm"])
        XCTAssertFalse(renamed.waitForExistence(timeout: 2))
        showSidebar()
        tap(element("section.all"))
        XCTAssertTrue(app.buttons["note.Notizbuch"].waitForExistence(timeout: 8))
    }

    /// Einstellungen zeigen den Ablageort und den Hinweis zu Cloud-Anbietern; „Über Schreibwerk“
    /// zeigt Version, Kontakt, Webseite und Copyright.
    func testSettingsAndAbout() {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        showSidebar()
        tap(app.buttons["settings.open"])
        let location = element("storage.location")
        XCTAssertTrue(location.waitForExistence(timeout: 8))
        XCTAssertTrue(location.label.contains("Testordner") || app.staticTexts["Testordner"].exists)
        XCTAssertTrue(element("storage.cloudHint").exists)
        XCTAssertTrue(element("lock.toggle").exists)
        XCTAssertTrue(
            element("lock.scope").label.contains("Die Dateien im Ablageordner bleiben in der Dateien-App lesbar"),
            "Unter der Sperre steht, was sie nicht schützt (SW-81)"
        )
        shot("08-Einstellungen")
        tap(app.buttons["storage.choose"])
        let introduction = app.alerts["Ordner für deine Notizen"]
        XCTAssertTrue(introduction.waitForExistence(timeout: 8))
        XCTAssertTrue(introduction.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Speicherorte'")).firstMatch.exists)
        shot("08a-Erste-Ordnerwahl")
        tapInAlert(introduction.buttons["Abbrechen"])
        revealInSettings("about.open")
        tap(element("about.open"))
        let version = app.staticTexts["about.version"]
        XCTAssertTrue(version.waitForExistence(timeout: 8))
        XCTAssertTrue(version.label.hasPrefix("Version "))
        XCTAssertTrue(element("about.contact").exists)
        XCTAssertTrue(element("about.website").exists)
        XCTAssertTrue(app.staticTexts["about.copyright"].label.hasPrefix("©"))
        shot("09-Ueber")
        tap(app.navigationBars["Über Schreibwerk"].buttons.firstMatch)
        tap(app.buttons["settings.done"])
        XCTAssertTrue(app.buttons["settings.open"].waitForExistence(timeout: 8))
    }

    /// Sperre einschalten, App verlassen und zurückkehren: gesperrt. Ein Fehlschlag lässt sie
    /// gesperrt; „Erneut versuchen“ entsperrt. Das Ausweisen ist für den Test vorgegeben.
    func testLock() {
        app.terminate()
        app.launchArguments += ["-UITestAuthentication", "ok,fail,ok"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        showSidebar()
        tap(app.buttons["settings.open"])
        let toggle = app.switches["lock.toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 8))
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(element("lock.delay").waitForExistence(timeout: 8))
        choosePickerValue("Nach 5 Minuten", in: "lock.delay")
        XCTAssertTrue(pickerShows("Nach 5 Minuten", in: "lock.delay"), "Die gewählte Frist wird gezeigt")
        choosePickerValue("Sofort", in: "lock.delay")
        XCTAssertTrue(pickerShows("Sofort", in: "lock.delay"))
        shot("23-Sperre-Einstellungen")
        tap(app.buttons["settings.done"])

        XCTAssertTrue(sendToBackground(), "Die App ist nicht in den Hintergrund gegangen")
        app.activate()
        let unlock = app.buttons["lock.unlock"]
        XCTAssertTrue(unlock.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Erneut versuchen"].waitForExistence(timeout: 8))
        shot("24-Gesperrt")
        unlock.tap()
        XCTAssertTrue(app.buttons["settings.open"].waitForExistence(timeout: 8))
        XCTAssertFalse(unlock.exists)

        tap(app.buttons["settings.open"])
        XCTAssertTrue(toggle.waitForExistence(timeout: 8))
        toggle.switches.firstMatch.tap()
        XCTAssertFalse(element("lock.delay").waitForExistence(timeout: 2))
        tap(app.buttons["settings.done"])
    }

    /// Schickt die App über die Home-Taste in den Hintergrund und wartet, bis sie dort ist; erst dann greift
    /// die Sperre und erst dann speichert die App wie beim Verlassen.
    ///
    /// Auf einem iPad im Modus „Fenster-Apps“ schiebt die Home-Taste ein verkleinertes Fenster nur an den
    /// Rand; die App bleibt im Vordergrund und aktiv. Dort verdrängt sie erst eine andere App: Die
    /// Einstellungen des Geräts werden geöffnet und, sobald Schreibwerk im Hintergrund ist, wieder beendet.
    ///
    /// - Returns: `true`, wenn die App den Vordergrund verlassen hat.
    func sendToBackground() -> Bool {
        XCUIDevice.shared.press(.home)
        if waitForBackground(timeout: 4) {
            return true
        }
        let other = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        other.activate()
        let left = waitForBackground(timeout: 10)
        other.terminate()
        return left
    }

    /// Wartet, bis die App im Hintergrund ist.
    ///
    /// - Parameter timeout: Wartezeit in Sekunden.
    /// - Returns: `true`, wenn die App innerhalb der Wartezeit den Vordergrund verlassen hat.
    func waitForBackground(timeout: TimeInterval) -> Bool {
        let app: XCUIApplication = self.app
        let left = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in app.state == .runningBackground || app.state == .runningBackgroundSuspended },
            object: nil
        )
        return XCTWaiter.wait(for: [left], timeout: timeout) == .completed
    }

    /// Legt ein Notizbuch mit Titel an und öffnet es.
    ///
    /// - Parameter title: Titel des Notizbuchs.
    /// - Returns: Zeichenfläche des geöffneten Notizbuchs.
    func openNewNotebook(_ title: String) -> XCUIElement {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.notebook"])
        let field = app.textFields["note.form.title"]
        tap(field)
        field.typeText(title + "\n")
        saveForm()
        tap(app.buttons["note." + title])
        let canvas = element("editor.canvas")
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        return canvas
    }

    /// Zieht mit dem Finger einen Strich über die Zeichenfläche.
    ///
    /// - Parameters:
    ///   - canvas: Zeichenfläche.
    ///   - points: Anfang und Ende als Anteile der Fläche (0 bis 1).
    ///   - hold: Sekunden, die der Finger am Ende ruht (für die Formenerkennung).
    func draw(on canvas: XCUIElement, _ points: (CGVector, CGVector), hold: TimeInterval = 0) {
        let start = canvas.coordinate(withNormalizedOffset: points.0)
        let end = canvas.coordinate(withNormalizedOffset: points.1)
        if hold > 0 {
            start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .default, thenHoldForDuration: hold)
        } else {
            start.press(forDuration: 0.1, thenDragTo: end)
        }
    }

    /// Wartet, bis das neu eingefügte Textfeld die Tastatur hat, und tippt dann.
    ///
    /// - Parameter text: Text, der getippt wird.
    func typeIntoNewTextBox(_ text: String) {
        let focused = NSPredicate(format: "identifier == 'element.text' AND hasKeyboardFocus == true")
        let field = app.textViews.matching(focused).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Textfeld mit Tastatur fehlt")
        field.typeText(text)
    }

    /// Editor: schreiben, Stifte, Radierer, Formenerkennung, Stiftpalette, Rückgängig.
    ///
    /// Nur auf dem iPad: Das iPhone hat keine Stifteingabe und zeigt keine Stiftleiste.
    func testEditorDrawing() throws {
        try XCTSkipIf(isPhone, "Stifteingabe gibt es nur auf dem iPad")
        let canvas = openNewNotebook("Mathe")
        draw(on: canvas, (CGVector(dx: 0.25, dy: 0.30), CGVector(dx: 0.55, dy: 0.34)))
        draw(on: canvas, (CGVector(dx: 0.25, dy: 0.40), CGVector(dx: 0.45, dy: 0.50)))
        tap(app.buttons["pen.3"])
        draw(on: canvas, (CGVector(dx: 0.25, dy: 0.32), CGVector(dx: 0.50, dy: 0.32)))
        tap(app.buttons["pen.1"])
        draw(on: canvas, (CGVector(dx: 0.30, dy: 0.60), CGVector(dx: 0.70, dy: 0.66)), hold: 1.0)
        shot("10-Editor")

        tap(app.buttons["editor.undo"])
        tap(app.buttons["editor.undo"])
        tap(app.buttons["editor.redo"])

        tap(app.buttons["pen.1"])
        tap(app.buttons["color.9"])
        shot("11-Stift-Einstellungen")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.9)).tap()
        draw(on: canvas, (CGVector(dx: 0.60, dy: 0.40), CGVector(dx: 0.75, dy: 0.50)))

        tap(app.buttons["pen.add"])
        tap(app.buttons["Aquarell"])
        XCTAssertTrue(app.buttons["pen.4"].waitForExistence(timeout: 5))
        draw(on: canvas, (CGVector(dx: 0.30, dy: 0.75), CGVector(dx: 0.60, dy: 0.72)))

        tap(app.buttons["tool.eraser"])
        draw(on: canvas, (CGVector(dx: 0.35, dy: 0.25), CGVector(dx: 0.35, dy: 0.55)))
        tap(app.buttons["tool.eraser"])
        tap(app.buttons["Punktgenau"])
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.9)).tap()
        draw(on: canvas, (CGVector(dx: 0.55, dy: 0.60), CGVector(dx: 0.55, dy: 0.70)))

        tap(app.buttons["tool.lasso"])
        draw(on: canvas, (CGVector(dx: 0.58, dy: 0.38), CGVector(dx: 0.78, dy: 0.52)))
        tap(app.buttons["tool.ruler"])
        tap(app.buttons["tool.ruler"])
        tap(app.buttons["tool.shapes"])
        tap(app.buttons["tool.shapes"])
        tap(app.buttons["tool.finger"])
        tap(app.buttons["tool.finger"])

        pickInRing("ring.pen.0") { tap(app.buttons["tool.ring"]) }
        tap(app.buttons["tool.ring"])
        XCTAssertTrue(app.buttons["ring.color.3"].waitForExistence(timeout: 8))
        shot("12-Stiftring")
        tap(app.buttons["ring.color.3"])
        assertRingClosed("nach der Farbe")
        draw(on: canvas, (CGVector(dx: 0.25, dy: 0.82), CGVector(dx: 0.70, dy: 0.80)))
        shot("13-Editor-Ende")

        leaveEditor()
        XCTAssertTrue(app.buttons["note.Mathe"].waitForExistence(timeout: 8))
    }

    /// Editor: Seiten, Papier, Textfeld, Seitenübersicht.
    func testEditorPagesAndText() {
        let canvas = openNewNotebook("Physik")
        if isPhone {
            XCTAssertFalse(app.buttons["pen.1"].exists, "Das iPhone zeigt keine Stiftleiste")
        }
        draw(on: canvas, (CGVector(dx: 0.25, dy: 0.30), CGVector(dx: 0.55, dy: 0.40)))
        let indicator = element("page.indicator")
        tap(app.buttons["page.add"])
        XCTAssertTrue(indicator.waitForExistence(timeout: 5))
        XCTAssertEqual(indicator.value as? String, "2 / 2")
        tap(app.buttons["page.previous"])
        XCTAssertEqual(indicator.value as? String, "1 / 2")
        tap(app.buttons["page.next"])

        tap(app.buttons["editor.more"])
        tap(app.buttons["Lineatur"])
        tap(app.buttons["Kariert"])
        tap(app.buttons["editor.more"])
        tap(app.buttons["Format"])
        tap(app.buttons["A4 quer"])

        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.text"])
        typeIntoNewTextBox("Satz des Pythagoras")
        tap(app.buttons["element.larger"])
        tap(app.buttons["element.larger"])
        tap(app.buttons["element.smaller"])
        tap(app.buttons["element.color.3"])
        shot("14-Textfeld")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()
        XCTAssertFalse(app.buttons["element.larger"].waitForExistence(timeout: 1))

        let text = element("element.text")
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        text.tap()
        let grip = element("element.move")
        XCTAssertTrue(grip.waitForExistence(timeout: 5))
        grip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.2, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.7)))
        let handle = element("element.resize")
        handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.2, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.85)))
        shot("15-Textfeld-verschoben")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()

        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.text"])
        typeIntoNewTextBox("weg")
        // Erst die Eingabe beenden, dann löschen: Verschwindet das Textfeld, während der
        // Simulator die Tastatur noch ausblendet, meldet er dem Testwerkzeug minutenlang keine Ruhe.
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 8), "Tastatur bleibt stehen")
        let leftover = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'element.text' AND (value CONTAINS 'weg' OR label CONTAINS 'weg')")).firstMatch
        XCTAssertTrue(leftover.waitForExistence(timeout: 5), "Textfeld mit „weg“ fehlt")
        leftover.tap()
        tap(app.buttons["element.remove"])
        XCTAssertTrue(leftover.waitForNonExistence(timeout: 5), "Textfeld wurde nicht gelöscht")

        let shownNumber = (indicator.value as? String)?.split(separator: " ").first.map(String.init) ?? "1"
        tap(app.buttons["page.overview"])
        let firstPage = app.buttons["overview.page.1"]
        XCTAssertTrue(firstPage.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["overview.page.\(shownNumber)"].isSelected, "Die gezeigte Seite ist in der Übersicht nicht hervorgehoben")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'overview.page.' AND selected == YES")).count, 1)
        shot("16-Seiten")
        choosePageMenu("Seite duplizieren", page: 1)
        XCTAssertTrue(app.buttons["overview.page.3"].waitForExistence(timeout: 5))
        choosePageMenu("Nach vorn", page: 3)
        choosePageMenu("Seite löschen", page: 3)
        tap(app.buttons["overview.delete.confirm"])
        XCTAssertTrue(app.buttons["overview.page.3"].waitForNonExistence(timeout: 5))
        tap(app.buttons["overview.add"])
        XCTAssertTrue(app.buttons["overview.page.3"].waitForExistence(timeout: 5))
        choosePageMenu("Neue Seite dahinter", page: 1)
        XCTAssertTrue(app.buttons["overview.page.4"].waitForExistence(timeout: 5))
        XCTAssertTrue(waitForValue("2 / 4", of: indicator), "Die neue Seite hinter Seite 1 wird nicht gezeigt")
        choosePageMenu("Seite löschen", page: 2)
        tap(app.buttons["overview.delete.confirm"])
        XCTAssertTrue(app.buttons["overview.page.4"].waitForNonExistence(timeout: 5))
        tap(app.buttons["overview.page.1"])
        XCTAssertTrue(waitForValue("1 / 3", of: indicator))
        let closeOverview = app.buttons["overview.close"]
        if !hasPageStrip {
            XCTAssertTrue(closeOverview.waitForNonExistence(timeout: 5), "Das Raster weicht nach der Auswahl nicht dem Blatt")
            tap(indicator)
        } else {
            XCTAssertTrue(closeOverview.exists, "Die Leiste bleibt nach der Auswahl nicht stehen")
            XCTAssertTrue(element("editor.canvas").exists, "Neben der Leiste fehlt das Blatt")
        }
        XCTAssertTrue(app.buttons["overview.page.3"].waitForExistence(timeout: 5))
        dragPage(3, onto: 1)
        XCTAssertTrue(waitForValue("2 / 3", of: indicator), "Die gezogene Seite steht nicht vor der gezeigten")
        shot("16b-Seiten-verschoben")
        tap(closeOverview)
        XCTAssertTrue(closeOverview.waitForNonExistence(timeout: 5))
        shot("17-Seite-1")

        tap(app.buttons["editor.more"])
        tap(app.buttons["editor.export"])
        let close = app.buttons["Schließen"].firstMatch
        if close.waitForExistence(timeout: 10) {
            shot("18-Export")
            close.tap()
        }
    }

    /// Seitenübersicht auf dem iPad: Leiste im Querformat, Raster im Hochformat.
    func testPageOverviewOrientation() throws {
        try XCTSkipIf(isPhone, "Leiste und Drehen gibt es nur auf dem iPad")
        addTeardownBlock {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        // Der Test dreht selbst und beginnt immer quer, auch in einem Zusatzlauf im Hochformat.
        XCUIDevice.shared.orientation = .landscapeLeft
        _ = openNewNotebook("Erdkunde")
        let indicator = element("page.indicator")
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitForValue("2 / 2", of: indicator))
        let overview = app.buttons["page.overview"]
        let close = app.buttons["overview.close"]
        tap(overview)
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertTrue(element("editor.canvas").exists, "Im Querformat bleibt das Blatt neben der Leiste")
        XCTAssertTrue(app.buttons["pen.1"].exists, "Im Querformat bleibt die Stiftleiste stehen")
        shot("18a-Seitenleiste-quer")

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(close.waitForNonExistence(timeout: 8), "Im Hochformat steht die Leiste noch")
        tap(overview)
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["pen.1"].exists, "Das Raster ersetzt das Blatt samt Stiftleiste")
        shot("18b-Seitenraster-hoch")
        tap(app.buttons["overview.page.1"])
        XCTAssertTrue(close.waitForNonExistence(timeout: 5), "Das Raster weicht nach der Auswahl nicht dem Blatt")
        XCTAssertTrue(waitForValue("1 / 2", of: indicator))
        XCTAssertTrue(app.buttons["pen.1"].waitForExistence(timeout: 5))

        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(close.waitForExistence(timeout: 8), "Zurück im Querformat fehlt die gewählte Leiste")
        tap(close)
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        leaveEditor()
    }

    /// Trefferseite mit markierten Fundstellen, Wechsel zwischen ihnen, Ende der Markierung durch Tipp und „Schließen“.
    func testSearch() {
        let canvas = openNewNotebook("Geometrie")
        tap(app.buttons["page.add"])
        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.text"])
        typeIntoNewTextBox("Satz des Pythagoras, Pythagoras")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.2)).tap()
        tap(app.buttons["page.previous"])
        leaveEditor()

        let search = app.searchFields.firstMatch
        tap(search)
        search.typeText("pythag")
        let card = app.buttons["note.Geometrie"]
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        let hit = app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Pythagoras'")).firstMatch
        XCTAssertTrue(hit.waitForExistence(timeout: 8), "Treffertext fehlt")
        shot("19-Suche")

        search.typeText("xyz")
        XCTAssertFalse(card.waitForExistence(timeout: 2))
        shot("20-Suche-ohne-Treffer")
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
        tap(card)
        let indicator = element("page.indicator")
        XCTAssertTrue(indicator.waitForExistence(timeout: 8))
        XCTAssertEqual(indicator.value as? String, "2 / 2")

        let count = element("search.marks.count")
        XCTAssertTrue(count.waitForExistence(timeout: 8), "Trefferleiste fehlt")
        XCTAssertEqual(count.label, "Treffer 1 von 2")
        shot("21-Fundstellen")
        tap(app.buttons["search.marks.next"])
        XCTAssertTrue(waitForLabel("Treffer 2 von 2", of: count))
        tap(app.buttons["search.marks.previous"])
        XCTAssertTrue(waitForLabel("Treffer 1 von 2", of: count))
        element("editor.canvas").coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.2)).tap()
        XCTAssertTrue(count.waitForNonExistence(timeout: 5), "Markierung bleibt nach dem Tipp stehen")

        leaveEditor()
        tap(card)
        XCTAssertTrue(count.waitForExistence(timeout: 8), "Trefferleiste fehlt beim zweiten Öffnen")
        tap(app.buttons["search.marks.close"])
        XCTAssertTrue(count.waitForNonExistence(timeout: 5), "Markierung bleibt nach „Schließen“ stehen")
    }

    /// Schließt das Fenster eines Auftrags über „Fertig“ und wartet, bis es verschwunden ist.
    ///
    /// Schließt es sich nicht (nach dem Tippen verschluckt der Simulator gelegentlich den
    /// ersten Tipp), wird einmal erneut getippt; der zweite Tipp wird im Testprotokoll vermerkt.
    ///
    /// - Parameters:
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func finishAssignment(file: StaticString = #filePath, line: UInt = #line) {
        let finish = app.buttons["assignment.finish"]
        tap(finish, file: file, line: line)
        if finish.waitForNonExistence(timeout: 3) {
            return
        }
        XCTContext.runActivity(named: "Fenster noch offen: zweiter Tipp auf assignment.finish") { _ in
            finish.tap()
        }
        XCTAssertTrue(finish.waitForNonExistence(timeout: 8), "Fenster des Auftrags schließt sich nicht", file: file, line: line)
    }

    /// Tippt in ein Feld des Auftragsfensters.
    ///
    /// - Parameters:
    ///   - text: Text, der getippt wird.
    ///   - identifier: Kennung des Felds.
    func type(_ text: String, into identifier: String) {
        let field = element(identifier)
        tap(field)
        field.typeText(text)
    }

    /// Öffnet die Listen der Aufträge aus dem Editor: eigener Knopf, in schmaler Darstellung im Menü „Mehr“.
    func openAssignmentList() {
        if !app.buttons["editor.assignments"].waitForExistence(timeout: 2) {
            tap(app.buttons["editor.more"])
        }
        tap(app.buttons["editor.assignments"])
        XCTAssertTrue(app.buttons["assignments.close"].waitForExistence(timeout: 8), "Listen der Aufträge fehlen")
    }

    /// Aufträge: langer Druck, Einträge der Palette, Fenster, Zeichen am Rand, Erledigen, Listen, Aufruf aus der Bibliothek.
    func testAssignments() {
        let canvas = openNewNotebook("Projekt")

        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.30)).press(forDuration: 1.0)
        tap(app.buttons["ring.assignment"])
        XCTAssertTrue(app.buttons["assignment.cancel"].waitForExistence(timeout: 8), "Fenster des Auftrags fehlt")
        XCTAssertFalse(element("assignment.done").exists, "Ein neuer Auftrag wird nicht sofort erledigt")
        type("Angebot einholen", into: "assignment.note")
        shot("30-Auftrag-Fenster")
        finishAssignment()
        let first = element("assignment.sign.1")
        XCTAssertTrue(first.waitForExistence(timeout: 8), "Zeichen des Auftrags fehlt")
        XCTAssertEqual(first.label, "Auftrag")
        XCTAssertTrue(waitForValue("Offen, Angebot einholen", of: first))
        if !isPhone {
            XCTAssertFalse(app.buttons["editor.undo"].isEnabled, "Der lange Druck hinterlässt keinen Strich")
        }

        if isPhone {
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).press(forDuration: 1.0)
        } else {
            tap(app.buttons["tool.ring"])
            shot("31-Stiftpalette-mit-Auftrag")
        }
        tap(app.buttons["ring.delegation"])
        type("Frau Maier", into: "assignment.recipient")
        type("Unterlagen", into: "assignment.note")
        finishAssignment()
        let second = element("assignment.sign.2")
        XCTAssertTrue(second.waitForExistence(timeout: 8), "Zeichen der Delegation fehlt")
        XCTAssertEqual(second.label, "Delegation")
        XCTAssertTrue(waitForValue("Offen, Frau Maier, Unterlagen", of: second))

        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.72)).press(forDuration: 1.0)
        tap(app.buttons["ring.delegation"])
        XCTAssertTrue(element("assignment.sign.3").waitForExistence(timeout: 8), "Das Zeichen steht, sobald die Art gewählt ist")
        let suggestion = app.buttons["assignment.suggestion.0"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 8), "Vorschlag für den Empfänger fehlt")
        XCTAssertEqual(suggestion.label, "Frau Maier")
        suggestion.tap()
        tap(app.buttons["assignment.cancel"])
        XCTAssertTrue(element("assignment.sign.3").waitForNonExistence(timeout: 8), "„Abbrechen“ verwirft den neuen Auftrag")

        first.tap()
        let done = app.switches["assignment.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 8), "Fenster des vorhandenen Auftrags fehlt")
        done.switches.firstMatch.tap()
        type("per Mail erledigt", into: "assignment.completionNote")
        shot("32-Auftrag-erledigen")
        finishAssignment()
        XCTAssertTrue(waitForValue("Erledigt, Angebot einholen, per Mail erledigt", of: first))
        shot("33-Zeichen-am-Rand")

        openAssignmentList()
        XCTAssertTrue(element("assignments.empty").waitForExistence(timeout: 8), "Der einzige eigene Auftrag ist erledigt")
        tap(app.buttons["Alle"])
        let entry = app.buttons["assignments.entry.1"]
        XCTAssertTrue(entry.waitForExistence(timeout: 8))
        shot("34-Liste-Auftraege")
        tap(app.buttons["assignments.toggle.1"])
        tap(app.buttons["Offen"])
        XCTAssertTrue(entry.waitForExistence(timeout: 8), "Der wieder geöffnete Auftrag steht unter „Offen“")
        tap(app.buttons["Delegationen"])
        XCTAssertTrue(entry.waitForExistence(timeout: 8), "Delegation fehlt in der Liste")
        tap(app.buttons["Nach Empfänger"])
        XCTAssertTrue(entry.waitForExistence(timeout: 8))
        shot("35-Liste-Delegationen")
        tap(app.buttons["assignments.toggle.1"])
        XCTAssertTrue(element("assignments.empty").waitForExistence(timeout: 8), "Die erledigte Delegation verlässt „Offen“")
        tap(app.buttons["Erledigt"])
        tap(entry)
        XCTAssertTrue(app.buttons["assignments.close"].waitForNonExistence(timeout: 8), "Die Liste schließt sich beim Öffnen eines Eintrags")
        XCTAssertTrue(waitForValue("Erledigt, Frau Maier, Unterlagen", of: second))
        XCTAssertTrue(waitForValue("Offen, Angebot einholen", of: first))

        leaveEditor()
        choose("Aufträge", for: app.buttons["note.Projekt"])
        XCTAssertTrue(entry.waitForExistence(timeout: 8), "Die Liste aus der Bibliothek zeigt den offenen Auftrag")
        tap(entry)
        XCTAssertTrue(element("editor.canvas").waitForExistence(timeout: 10), "Der Eintrag öffnet die Notiz")
        XCTAssertTrue(first.waitForExistence(timeout: 8))
    }

    /// Wartet, bis eine Bedingung erfüllt ist.
    ///
    /// - Parameters:
    ///   - timeout: längste Wartezeit in Sekunden.
    ///   - condition: Bedingung.
    /// - Returns: `true`, wenn die Bedingung innerhalb der Wartezeit erfüllt war.
    func waitUntil(timeout: TimeInterval = 6, _ condition: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if condition() {
                return true
            }
            usleep(150_000)
        }
        return condition()
    }

    /// Wartet, bis ein Element an seinem Platz steht: Sein Rahmen ändert sich über eine halbe Sekunde nicht mehr.
    ///
    /// - Parameter target: Element, das gerade erscheint.
    func waitUntilSettled(_ target: XCUIElement) {
        var last = CGRect.null
        _ = waitUntil(timeout: 8) {
            let frame = target.frame
            if !frame.isEmpty, frame == last {
                return true
            }
            last = frame
            Thread.sleep(forTimeInterval: 0.5)
            return false
        }
    }

    /// Schließt das Teilen-Blatt des Systems über seinen Knopf „Schließen“.
    ///
    /// Getippt wird erst, wenn das Blatt an seinem Platz steht: Solange es noch einfährt, nimmt das System den Tipp
    /// nicht an (gesehen auf dem 11-Zoll-iPad, v0.6.1). Bleibt das Blatt dennoch stehen, wird einmal nachgetippt –
    /// das Blatt gehört dem System, nicht der App.
    ///
    /// - Parameters:
    ///   - missing: Meldung, wenn das Blatt nicht erscheint.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func closeShareSheet(_ missing: String = "Das Teilen-Blatt erscheint nicht", file: StaticString = #filePath, line: UInt = #line) {
        let close = app.buttons[SystemNames.shareClose]
        XCTAssertTrue(close.waitForExistence(timeout: 30), missing, file: file, line: line)
        waitUntilSettled(close)
        close.tap()
        if !close.waitForNonExistence(timeout: 5), close.isHittable {
            close.tap()
        }
        XCTAssertTrue(close.waitForNonExistence(timeout: 10), "„Schließen“ schließt das Teilen-Blatt nicht", file: file, line: line)
    }

    /// Wartet darauf, dass die Bildschirmtastatur einen nennenswerten Teil des Bildschirms bedeckt.
    ///
    /// Dass es ein Tastaturelement gibt, genügt nicht: Mit angeschlossener Tastatur meldet der Simulator eines, ohne dass
    /// etwas zu sehen ist. Es gilt dieselbe Grenze wie in der App (120 Punkt sichtbare Höhe).
    ///
    /// - Parameter timeout: längste Wartezeit in Sekunden.
    /// - Returns: `true`, wenn die Tastatur innerhalb der Wartezeit mindestens 120 Punkt hoch zu sehen war.
    func softwareKeyboardCovers(timeout: TimeInterval = 3) -> Bool {
        let keyboard = app.keyboards.firstMatch
        let screen = app.windows.firstMatch.frame
        return waitUntil(timeout: timeout) {
            keyboard.exists && min(keyboard.frame.height, screen.maxY - keyboard.frame.minY) >= 120
        }
    }

    /// Lupenleiste: ein- und ausschalten, Größe des Rahmens ändern, Vorrücken, Zeilenwechsel und Ränder über die Knöpfe,
    /// schreiben im Streifen mit der einen Rückgängig-Folge, Feld zum Weiterschreiben, Weichen vor der Bildschirmtastatur.
    ///
    /// Nur auf dem iPad; auf dem iPhone gibt es die Lupe nicht.
    func testLens() throws {
        let canvas = openNewNotebook("Lupe")
        let lensButton = app.buttons["editor.lens"]
        if isPhone {
            tap(app.buttons["editor.more"])
            XCTAssertTrue(app.buttons["editor.export"].waitForExistence(timeout: 5))
            XCTAssertFalse(lensButton.exists, "auf dem iPhone gibt es keine Lupe")
            throw XCTSkip("Die Lupenleiste gibt es nur auf dem iPad")
        }
        let frame = element("lens.frame")
        let strip = element("lens.strip")
        let undo = app.buttons["editor.undo"]
        XCTAssertTrue(lensButton.waitForExistence(timeout: 5))
        XCTAssertFalse(frame.exists)
        XCTAssertFalse(strip.exists)

        tap(lensButton)
        XCTAssertTrue(strip.waitForExistence(timeout: 5), "Schreibstreifen fehlt")
        XCTAssertTrue(frame.waitForExistence(timeout: 5), "Rahmen fehlt")
        XCTAssertEqual(frame.value as? String, "2,5-fach")
        XCTAssertEqual(strip.frame.height, 220, accuracy: 1)
        XCTAssertEqual(frame.frame.width / frame.frame.height, strip.frame.width / strip.frame.height, accuracy: 0.1)
        shot("40-Lupe")

        let startWidth = frame.frame.width
        let handle = frame.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1)).withOffset(CGVector(dx: -6, dy: -6))
        handle.press(forDuration: 0.2, thenDragTo: handle.withOffset(CGVector(dx: -startWidth / 2, dy: -30)))
        XCTAssertTrue(waitUntil { frame.frame.width < startWidth * 0.6 }, "Rahmen wurde nicht kleiner")
        XCTAssertNotEqual(frame.value as? String, "2,5-fach")
        XCTAssertEqual(frame.frame.width / frame.frame.height, strip.frame.width / strip.frame.height, accuracy: 0.1)
        let width = frame.frame.width
        let left = frame.frame.minX
        let top = frame.frame.minY

        tap(app.buttons["lens.right"])
        XCTAssertTrue(waitUntil { abs(frame.frame.minX - (left + width / 3)) < 3 }, "Fenster rückte nicht ein Drittel nach rechts")
        tap(app.buttons["lens.left"])
        XCTAssertTrue(waitUntil { abs(frame.frame.minX - left) < 3 }, "Fenster rückte nicht zurück")
        tap(app.buttons["lens.newLine"])
        XCTAssertTrue(waitUntil { frame.frame.minY > top + 10 }, "keine neue Zeile")
        XCTAssertEqual(frame.frame.minX, left, accuracy: 3)
        tap(app.buttons["lens.right"])
        tap(app.buttons["lens.marginLeft"])
        tap(app.buttons["lens.newLine"])
        XCTAssertTrue(waitUntil { abs(frame.frame.minX - (left + width / 3)) < 3 }, "die neue Zeile beginnt nicht am gesetzten Rand")

        XCTAssertFalse(undo.isEnabled)
        draw(on: strip, (CGVector(dx: 0.42, dy: 0.35), CGVector(dx: 0.52, dy: 0.65)))
        XCTAssertTrue(waitUntil { undo.isEnabled }, "der Strich aus dem Streifen fehlt in Rückgängig")
        tap(undo)
        XCTAssertTrue(waitUntil { !undo.isEnabled }, "ein Strich im Streifen ist mehr als ein Schritt")
        tap(app.buttons["editor.redo"])
        XCTAssertTrue(waitUntil { undo.isEnabled })

        let fieldClose = app.buttons["lens.field.close"]
        XCTAssertFalse(fieldClose.exists)
        draw(on: strip, (CGVector(dx: 0.76, dy: 0.35), CGVector(dx: 0.90, dy: 0.65)))
        XCTAssertTrue(fieldClose.waitForExistence(timeout: 5), "Feld zum Weiterschreiben fehlt")
        shot("41-Lupe-Feld")
        tap(fieldClose)
        XCTAssertTrue(waitUntil { !fieldClose.exists })
        draw(on: strip, (CGVector(dx: 0.80, dy: 0.65), CGVector(dx: 0.92, dy: 0.35)))
        XCTAssertTrue(fieldClose.waitForExistence(timeout: 5), "Feld erscheint nach dem nächsten Strich nicht wieder")

        let before = frame.frame.minX
        draw(on: strip, (CGVector(dx: 0.08, dy: 0.40), CGVector(dx: 0.20, dy: 0.60)))
        XCTAssertTrue(waitUntil { abs(frame.frame.minX - (before + width * 2 / 3)) < 3 }, "Fenster rückte nicht um zwei Drittel vor")
        XCTAssertTrue(waitUntil { !fieldClose.exists })
        XCTAssertTrue(strip.exists)
        shot("42-Lupe-vorgerueckt")

        // Rechter Rand an der Kante des Fensters: Weiterschreiben führt in die nächste Zeile am linken Rand.
        let line = frame.frame.minY
        tap(app.buttons["lens.marginRight"])
        XCTAssertEqual(frame.frame.minY, line, accuracy: 3, "der rechte Rand versetzt das Fenster nicht")
        draw(on: strip, (CGVector(dx: 0.80, dy: 0.35), CGVector(dx: 0.92, dy: 0.65)))
        XCTAssertTrue(fieldClose.waitForExistence(timeout: 5), "Feld erscheint am rechten Rand nicht")
        draw(on: strip, (CGVector(dx: 0.08, dy: 0.40), CGVector(dx: 0.20, dy: 0.60)))
        XCTAssertTrue(
            waitUntil { frame.frame.minY > line + 10 && abs(frame.frame.minX - (left + width / 3)) < 3 },
            "am rechten Rand beginnt keine neue Zeile am linken Rand"
        )

        let kept = frame.frame.minX
        tap(app.buttons["lens.close"])
        XCTAssertTrue(waitUntil { !strip.exists && !frame.exists }, "Lupe blieb stehen")
        tap(lensButton)
        XCTAssertTrue(frame.waitForExistence(timeout: 5))
        XCTAssertEqual(frame.frame.minX, kept, accuracy: 3)
        XCTAssertEqual(frame.frame.width, width, accuracy: 3)

        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.text"])
        typeIntoNewTextBox("Text")
        // Ohne Bildschirmtastatur (angeschlossene Tastatur am Simulator) bleibt der Streifen stehen; dann entfällt die Prüfung.
        if softwareKeyboardCovers() {
            XCTAssertTrue(waitUntil { !strip.exists }, "der Streifen bleibt unter der Bildschirmtastatur stehen")
            XCTAssertTrue(frame.exists, "der Rahmen verschwand mit dem Streifen")
            shot("43-Lupe-Tastatur")
        }
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 8), "Tastatur bleibt stehen")
        XCTAssertTrue(strip.waitForExistence(timeout: 5), "der Streifen kehrt nach der Tastatur nicht zurück")

        tap(lensButton)
        XCTAssertTrue(waitUntil { !strip.exists && !frame.exists }, "der Knopf schaltet die Lupe nicht aus")

        leaveEditor()
        XCTAssertTrue(app.buttons["note.Lupe"].waitForExistence(timeout: 8))
    }

    /// Wartet, bis ein Element einen Wert zeigt.
    ///
    /// - Parameters:
    ///   - value: erwarteter Wert.
    ///   - target: Element.
    /// - Returns: `true`, wenn der Wert innerhalb von acht Sekunden erscheint.
    func waitForValue(_ value: String, of target: XCUIElement) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: target)
        return XCTWaiter.wait(for: [expectation], timeout: 8) == .completed
    }

    /// Wartet, bis ein Element eine bestimmte Beschriftung trägt.
    ///
    /// - Parameters:
    ///   - label: erwartete Beschriftung.
    ///   - target: Element.
    /// - Returns: `true`, wenn die Beschriftung innerhalb von fünf Sekunden erscheint.
    func waitForLabel(_ label: String, of target: XCUIElement) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", label), object: target)
        return XCTWaiter().wait(for: [expectation], timeout: 5) == .completed
    }

    /// Dunkles Erscheinungsbild: Bibliothek und Notiz bleiben bedienbar; das Blatt bleibt hell.
    func testDarkAppearance() {
        app.terminate()
        XCUIDevice.shared.appearance = .dark
        addTeardownBlock {
            XCUIDevice.shared.appearance = .light
        }
        app.launch()
        _ = openNewNotebook("Nacht")
        shot("21-Dunkel-Notiz")
        leaveEditor()
        XCTAssertTrue(app.buttons["note.Nacht"].waitForExistence(timeout: 8))
        shot("22-Dunkel-Bibliothek")
    }
}
