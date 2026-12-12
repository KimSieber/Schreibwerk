//
//  SchreibwerkUITests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Oberflächentests – starten die App auf Deutsch, gehen die
//  Ansichten durch und hängen Bildschirmfotos an das Testergebnis.
//
//  Abhängigkeiten: XCTest.
//

import XCTest

/// Oberflächentests der App.
final class SchreibwerkUITests: XCTestCase {
    /// Die App unter Test.
    private var app: XCUIApplication!

    /// Startet die App vor jedem Test auf Deutsch.
    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
    }

    /// Hängt ein Bildschirmfoto an das Testergebnis.
    ///
    /// - Parameter name: Name des Anhangs.
    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Startansicht zeigt den leeren Zustand; „Über Schreibwerk“ öffnet und schließt sich.
    func testStartAndAbout() {
        XCTAssertTrue(app.navigationBars["Schreibwerk"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].exists)
        attachScreenshot("01-Start")

        app.buttons["about.open"].tap()
        let version = app.staticTexts["about.version"]
        XCTAssertTrue(version.waitForExistence(timeout: 5))
        XCTAssertTrue(version.label.hasPrefix("Version "))
        attachScreenshot("02-Ueber")

        app.buttons["about.done"].tap()
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 5))
    }
}
