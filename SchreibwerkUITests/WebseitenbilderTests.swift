//
//  WebseitenbilderTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 21.12.2026 (SW-10)
//  Geändert: 28.12.2026 (v0.6.2: achtes Motiv – geöffnetes PDF-Dokument)
//
//  Zweck: Nimmt die Bildschirmfotos für Webseite und App Store auf. Jeder
//  Test startet die App mit den Vorführinhalten (`-UITestStorage demo`),
//  öffnet eine Ansicht, prüft, dass sie vollständig ist, und hängt ein Bild
//  an das Testergebnis.
//
//  Die Tests laufen nur mit der Umgebungsvariablen `SCHREIBWERK_BILDER=1`;
//  im regulären Prüflauf werden sie übersprungen. `SCHREIBWERK_SPRACHE`
//  wählt die Sprache (`de` oder `en`). Beides setzt
//  Werkzeuge/Bilder/bilder_erzeugen.sh.
//
//  Abgrenzung: Inhalte der Bilder → DemoContent (App); Statusleiste,
//  Zuschnitt und Ablage → bilder_erzeugen.sh.
//
//  Abhängigkeiten: XCTest.
//

import XCTest

/// Aufnahme der Bildschirmfotos.
final class WebseitenbilderTests: XCTestCase {
    /// Die App mit Vorführinhalten.
    private var app: XCUIApplication!
    /// `true` für deutsche Bilder, sonst englische.
    private var isGerman = true

    /// `true` auf dem iPhone.
    private var isPhone: Bool {
        UIDevice.current.userInterfaceIdiom == .phone
    }

    /// Startet die App in der verlangten Sprache mit Vorführinhalten und wartet auf die Bibliothek.
    override func setUpWithError() throws {
        let environment = ProcessInfo.processInfo.environment
        try XCTSkipUnless(environment["SCHREIBWERK_BILDER"] == "1", "Bildschirmfotos entstehen nur über Werkzeuge/Bilder/bilder_erzeugen.sh")
        continueAfterFailure = false
        isGerman = environment["SCHREIBWERK_SPRACHE"] != "en"
        XCUIDevice.shared.orientation = isPhone ? .portrait : .landscapeLeft
        app = XCUIApplication()
        app.launchArguments += [
            "-AppleLanguages", isGerman ? "(de)" : "(en)", "-AppleLocale", isGerman ? "de_DE" : "en_US", "-UITestStorage", "demo",
        ]
        app.launch()
        // Die Vorführinhalte entstehen beim Start, samt Texterkennung aller Seiten.
        XCTAssertTrue(app.buttons["note." + text("Garten", "Garden")].waitForExistence(timeout: 120), "Die Vorführinhalte fehlen")
    }

    /// Wählt den Text in der Sprache der Bilder.
    ///
    /// - Parameters:
    ///   - german: deutscher Text.
    ///   - english: englischer Text.
    /// - Returns: Text.
    private func text(_ german: String, _ english: String) -> String {
        isGerman ? german : english
    }

    /// Sucht ein Element beliebiger Art über seine Kennung.
    ///
    /// - Parameter identifier: Kennung für Oberflächentests.
    /// - Returns: erstes passendes Element.
    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Wartet auf ein Element.
    ///
    /// - Parameters:
    ///   - identifier: Kennung für Oberflächentests.
    ///   - line: Zeile des Aufrufers (für Fehlermeldungen).
    /// - Returns: das Element.
    @discardableResult
    private func waitFor(_ identifier: String, line: UInt = #line) -> XCUIElement {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: 20), "Element fehlt: \(identifier)", line: line)
        return target
    }

    /// Sucht die Karte eines Dokuments in der Bibliothek und rollt bei Bedarf zu ihr.
    ///
    /// Auf dem iPhone liegen die hinteren Dokumente unter dem sichtbaren Bereich; dort gibt es ihre Karte erst nach dem Rollen.
    ///
    /// - Parameters:
    ///   - title: Titel des Dokuments.
    ///   - line: Zeile des Aufrufers (für Fehlermeldungen).
    /// - Returns: die Karte.
    @discardableResult
    private func card(_ title: String, line: UInt = #line) -> XCUIElement {
        let target = element("note." + title)
        for _ in 0 ..< 4 where !target.waitForExistence(timeout: 5) {
            app.swipeUp()
        }
        return waitFor("note." + title, line: line)
    }

    /// Zahl der Aufnahmen einer Ansicht mit Handschrift.
    private static let takes = 4

    /// Nimmt eine Ansicht mit Handschrift mehrmals auf und öffnet sie dazwischen neu.
    ///
    /// Im Simulator bleibt nach dem Öffnen vereinzelt eine Teilfläche von PencilKit leer, auf einem ausgelasteten Mac
    /// oft; weder Warten noch Verschieben füllt sie. `bilder_ablegen.py` nimmt die Aufnahme mit der meisten Tinte und
    /// verlangt, dass eine zweite sie bestätigt.
    ///
    /// - Parameters:
    ///   - name: Name des Bildes.
    ///   - title: Titel des Dokuments; seine Karte zeigt, dass die Bibliothek wieder da ist.
    ///   - open: öffnet die Ansicht aus der Bibliothek.
    private func shotsOfInk(_ name: String, of title: String, open: () -> Void) {
        for take in 1 ... Self.takes {
            open()
            shot("\(name)-\(take)")
            if take < Self.takes {
                let back = app.navigationBars.buttons["BackButton"].firstMatch
                XCTAssertTrue(back.waitForExistence(timeout: 10), "Der Zurück-Knopf fehlt")
                back.tap()
                card(title)
                Thread.sleep(forTimeInterval: 1)
            }
        }
    }

    /// Nimmt den ganzen Bildschirm auf, sobald Einblendungen abgeschlossen sind.
    ///
    /// - Parameter name: Name des Bildes; das Skript legt es unter diesem Namen ab.
    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 4)
        XCTAssertFalse(app.alerts.firstMatch.exists, "Ein Hinweis verdeckt das Bild")
        XCTAssertFalse(app.keyboards.firstMatch.exists && app.keyboards.firstMatch.frame.minY < app.frame.maxY - 1, "Die Tastatur ist im Bild")
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot(), quality: .original)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Öffnet das Notizbuch „Garten“ auf der Seite mit dem Kräuterbeet.
    private func openGarden() {
        waitFor("note." + text("Garten", "Garden")).tap()
        waitFor("editor.canvas")
        XCTAssertEqual(waitFor("page.indicator").value as? String, "3 / 12")
    }

    /// Notizbuch: Seite mit Handschrift, Textmarker, Form, Symbolen und Aufträgen am Rand.
    func testNotiz() {
        shotsOfInk("notiz", of: text("Garten", "Garden"), open: openGarden)
    }

    /// Suche in der geöffneten Notiz mit hervorgehobenen Fundstellen und Zähler.
    func testSuche() {
        shotsOfInk("suche", of: text("Garten", "Garden")) {
            openGarden()
            if !element("editor.search").exists {
                waitFor("editor.more").tap()
            }
            waitFor("editor.search").tap()
            let field = app.textFields["search.marks.field"]
            XCTAssertTrue(field.waitForExistence(timeout: 10))
            field.typeText(text("Regenfass", "barrel") + "\n")
            let count = waitFor("search.marks.count")
            let expected = NSPredicate(format: "label == %@", text("Treffer 1 von 2", "Match 1 of 2"))
            let found = XCTWaiter.wait(for: [expectation(for: expected, evaluatedWith: count)], timeout: 15)
            XCTAssertEqual(found, .completed, "Zähler: \(count.label)")
        }
    }

    /// Auftragsliste als erste Seite des Notizbuchs.
    func testAuftraege() {
        openGarden()
        waitFor("page.first").tap()
        waitFor("list.page")
        shot("auftraege")
    }

    /// Whiteboard mit Handschrift, Symbolen, Textfeld und kleiner Übersicht.
    func testWhiteboard() {
        let title = text("Werkstatt", "Garage")
        shotsOfInk("whiteboard", of: title) {
            card(title).tap()
            waitFor("board.canvas")
        }
    }

    /// Mindmap mit Ästen, einem geschriebenen Knoten und einem Knoten mit Bild.
    func testMindmap() {
        let title = text("Reiseplan", "Trip plan")
        shotsOfInk("mindmap", of: title) {
            card(title).tap()
            waitFor("mind.node")
        }
    }

    /// Bibliothek mit Seitenleiste, Ordnern und Einbänden.
    func testBibliothek() {
        if !isPhone {
            waitFor("section.all")
        }
        shot("bibliothek")
    }

    /// Geöffnetes PDF-Dokument auf seiner zweiten Seite mit Seitenleiste; auf dem iPad dazu die Seitenübersicht als Leiste.
    func testPDF() {
        waitFor("note." + text("Kräuterfibel", "Herb guide")).tap()
        waitFor("pdf.page")
        waitFor("page.next").tap()
        let shown = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "2 / 6"), object: waitFor("page.indicator"))
        XCTAssertEqual(XCTWaiter.wait(for: [shown], timeout: 20), .completed, "Die zweite Seite erscheint nicht")
        if !isPhone {
            waitFor("page.overview").tap()
            waitFor("pdf.overview.page.2")
        }
        shot("pdf")
    }

    /// „Zeichnen lernen“: Raster der Gruppe „Gegenstände und Symbole“.
    func testZeichnen() {
        if isPhone {
            app.navigationBars.buttons.firstMatch.tap()
        }
        waitFor("section.sketching").tap()
        waitFor("sketch.group.objects").tap()
        waitFor("sketch.template.gluehbirne")
        shot("zeichnen")
    }
}
