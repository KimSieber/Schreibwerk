//
//  SchreibwerkUITests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 12.12.2026 (v0.0.3: Abläufe der Bibliothek)
//
//  Zweck: Oberflächentests – starten die App auf Deutsch mit einer leeren
//  Test-Ablage, gehen die Abläufe durch und hängen Bildschirmfotos an das
//  Testergebnis.
//
//  Abhängigkeiten: XCTest.
//

import XCTest

/// Oberflächentests der App.
final class SchreibwerkUITests: XCTestCase {
    /// Die App unter Test.
    private var app: XCUIApplication!

    /// Startet die App vor jedem Test auf Deutsch mit leerer Test-Ablage; iPads im Querformat.
    override func setUp() {
        continueAfterFailure = false
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE", "-UITestStorage", "fresh"]
        app.launch()
    }

    /// Hängt ein Bildschirmfoto an das Testergebnis.
    ///
    /// - Parameter name: Name des Anhangs.
    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Sucht ein Element beliebiger Art über seine Kennung.
    ///
    /// - Parameter identifier: Kennung für Oberflächentests.
    /// - Returns: erstes passendes Element.
    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Wartet auf ein Element und tippt es an.
    ///
    /// - Parameters:
    ///   - target: Element.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    private func tap(_ target: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let first = target.firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8), "Element fehlt: \(target)", file: file, line: line)
        first.tap()
    }

    /// Sorgt dafür, dass die Seitenleiste zu sehen ist.
    private func showSidebar() {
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
        }
    }

    /// Öffnet das Kontextmenü einer Notizkarte und wählt einen Eintrag.
    ///
    /// - Parameters:
    ///   - card: Notizkarte.
    ///   - item: Beschriftung des Eintrags.
    private func choose(_ item: String, for card: XCUIElement) {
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
        title.typeText("Biologie")
        tap(app.buttons["swatch.#1D9E75"])
        shot("02-Neues-Notizbuch")
        tap(app.buttons["form.save"])
        let notebook = app.buttons["note.Biologie"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 8))

        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.loose"])
        tap(app.buttons["form.save"])
        let loose = app.buttons["note.Notiz"]
        XCTAssertTrue(loose.waitForExistence(timeout: 8))

        showSidebar()
        tap(element("folder.new"))
        let name = app.textFields["folder.form.name"]
        tap(name)
        name.typeText("Studium")
        tap(app.buttons["swatch.#7F77DD"])
        tap(app.buttons["form.save"])
        XCTAssertTrue(element("folder.Studium").waitForExistence(timeout: 8))
        shot("03-Bibliothek")

        choose("In Ordner bewegen", for: notebook)
        tap(app.buttons["Studium"])
        tap(element("folder.Studium"))
        XCTAssertTrue(notebook.waitForExistence(timeout: 8))
        XCTAssertFalse(loose.exists)
        shot("04-Ordner")

        notebook.tap()
        XCTAssertTrue(element("editor").waitForExistence(timeout: 8))
        shot("05-Notiz")
        showSidebar()
        tap(element("section.all"))
        XCTAssertTrue(loose.waitForExistence(timeout: 8))

        choose("Duplizieren", for: loose)
        XCTAssertTrue(app.buttons["note.Notiz Kopie"].waitForExistence(timeout: 8))
        choose("Bearbeiten", for: loose)
        let editTitle = app.textFields["note.form.title"]
        tap(editTitle)
        editTitle.typeText(" Einkauf")
        tap(app.buttons["form.save"])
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
        tap(app.buttons["form.save"])
        let folder = element("folder.Neuer Ordner")
        XCTAssertTrue(folder.waitForExistence(timeout: 8))
        folder.tap()
        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.notebook"])
        tap(app.buttons["form.save"])
        XCTAssertTrue(app.buttons["note.Notizbuch"].waitForExistence(timeout: 8))

        showSidebar()
        folder.press(forDuration: 1.0)
        tap(app.buttons["Ordner bearbeiten"])
        let name = app.textFields["folder.form.name"]
        tap(name)
        name.typeText(" Privat")
        tap(app.buttons["form.save"])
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

    /// Einstellungen zeigen den Ablageort; „Über Schreibwerk“ zeigt die Version.
    func testSettingsAndAbout() {
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        showSidebar()
        tap(app.buttons["settings.open"])
        let location = element("storage.location")
        XCTAssertTrue(location.waitForExistence(timeout: 8))
        XCTAssertTrue(location.label.contains("Testordner") || app.staticTexts["Testordner"].exists)
        shot("08-Einstellungen")
        tap(element("about.open"))
        let version = app.staticTexts["about.version"]
        XCTAssertTrue(version.waitForExistence(timeout: 8))
        XCTAssertTrue(version.label.hasPrefix("Version "))
        shot("09-Ueber")
        tap(app.navigationBars["Über Schreibwerk"].buttons.firstMatch)
        tap(app.buttons["settings.done"])
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 8))
    }
}
