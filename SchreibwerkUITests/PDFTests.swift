//
//  PDFTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//
//  Zweck: Oberflächentests zur Dokumentart „PDF“ auf iPad und iPhone: über
//  die Dateiauswahl hinzufügen, Karte, blättern mit Leiste, Finger und
//  Übersicht, zoomen, suchen, teilen, fortsetzen nach dem Neustart;
//  beschädigte Datei; Löschen auf einem anderen Gerät.
//
//  Abhängigkeiten: XCTest, UIKit, SchreibwerkUITests (Grundhilfen),
//  DialogSupport, HandTests (pull), ResumeTests (restartKeeping).
//

import UIKit
import XCTest

extension SchreibwerkUITests {
    /// Legt im lokalen Speicherort der Dateien-App eine PDF-Datei mit Text an.
    ///
    /// - Parameters:
    ///   - name: Dateiname ohne Endung.
    ///   - pages: Zahl der Seiten; auf jeder steht „Blatt <Nummer>“, auf der dritten zusätzlich „Leuchtturm“.
    /// - Returns: Adresse der Datei.
    /// - Throws: Fehler beim Schreiben; `XCTSkip` auf einem echten Gerät.
    private func writeTextPDF(named name: String, pages: Int) throws -> URL {
        let url = try localFilesRoot().appendingPathComponent(name + ".pdf")
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 420, height: 595)).pdfData { context in
            for page in 1...pages {
                context.beginPage()
                let text = "Blatt \(page)" + (page == 3 ? "\nLeuchtturm" : "")
                (text as NSString).draw(at: CGPoint(x: 60, y: 80), withAttributes: [.font: UIFont.systemFont(ofSize: 32)])
            }
        }
        .write(to: url, options: .atomic)
        return url
    }

    /// Ordner des einzigen PDF-Dokuments der Test-Ablage.
    ///
    /// - Returns: Ordner unter `Dokumente/`.
    /// - Throws: `XCTSkip`, wenn die Test-Ablage nicht erreichbar ist.
    private func documentFolder() throws -> URL {
        let documents = try storageRoot().appendingPathComponent("Dokumente", isDirectory: true)
        let names = try FileManager.default.contentsOfDirectory(atPath: documents.path).filter { UUID(uuidString: $0) != nil }
        return documents.appendingPathComponent(try XCTUnwrap(names.first), isDirectory: true)
    }

    /// Fügt eine PDF-Datei des lokalen Speicherorts über Menü, Dateiauswahl und Formular hinzu.
    ///
    /// - Parameters:
    ///   - name: Dateiname ohne Endung.
    ///   - title: Titel, der eingegeben wird; `nil` lässt den vorgeschlagenen stehen.
    private func addPDF(_ name: String, title: String? = nil) {
        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.pdf"])
        tapLocalFile(name)
        let field = app.textFields["note.form.title"]
        XCTAssertTrue(field.waitForExistence(timeout: 15), "Nach der Auswahl erscheint das Formular")
        XCTAssertEqual(field.value as? String, name, "Der Dateiname ist als Titel vorgeschlagen")
        if let title {
            tap(field)
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: name.count) + title + "\n")
        }
    }

    /// PDF hinzufügen, ansehen, blättern, suchen, teilen, bearbeiten und nach dem Neustart fortsetzen.
    func testPDFDocument() throws {
        let file = try writeTextPDF(named: "Schreibwerk-Heft", pages: 4)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: file)
        }
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))

        // Dateiauswahl und Formular abbrechen: Es entsteht nichts.
        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.pdf"])
        cancelFilePicker()
        addPDF("Schreibwerk-Heft")
        XCTAssertFalse(app.buttons["note.form.style"].exists || element("note.form.format").exists, "Ein PDF hat kein Papier")
        tap(app.buttons["form.cancel"])
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 8), "„Abbrechen“ legt nichts an")
        addPDF("Schreibwerk-Heft")
        swipeSheetAway(app.navigationBars["PDF hinzufügen"])
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 8), "Wegwischen legt nichts an")

        // Hinzufügen mit Titel und Farbe: Karte, Bereich der Seitenleiste.
        addPDF("Schreibwerk-Heft", title: "Altes Heft")
        tap(app.buttons["swatch.#1D9E75"])
        choosePickerValue("Ohne Ordner", in: "note.form.folder")
        saveForm()
        let card = app.buttons["note.Altes Heft"]
        XCTAssertTrue(card.waitForExistence(timeout: 20), "Die Karte des PDF fehlt")
        let folder = try documentFolder()
        for name in ["dokument.json", "datei.pdf", "vorschau.jpg"] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent(name).path), "\(name) fehlt in der Ablage")
        }
        shot("130-PDF-Karte")
        showSidebar()
        tap(element("section.pdfs"))
        XCTAssertTrue(card.waitForExistence(timeout: 8), "Der Bereich „PDF-Dateien“ zeigt das Dokument")

        // Ansehen: Seitenleiste ohne „Neue Seite“, keine Stiftleiste.
        card.tap()
        let page = element("pdf.page")
        XCTAssertTrue(page.waitForExistence(timeout: 20), "Die Seite des PDF fehlt")
        XCTAssertTrue(waitUntil { self.pagePosition == "1 / 4" }, "Es beginnt mit Seite 1: \(pagePosition)")
        XCTAssertFalse(app.buttons["page.add"].exists || app.buttons["tool.eraser"].exists, "Ein PDF wird nur angesehen")
        shot("131-PDF-Ansicht")

        // Blättern: Leiste, Finger, am Rand nichts Neues.
        tap(app.buttons["page.next"])
        XCTAssertTrue(waitUntil { self.pagePosition == "2 / 4" })
        pull(page, by: CGVector(dx: -160, dy: 0), from: CGVector(dx: 0.7, dy: 0.4))
        XCTAssertTrue(waitUntil { self.pagePosition == "3 / 4" }, "Nach links gezogen kommt die nächste Seite: \(pagePosition)")
        pull(page, by: CGVector(dx: 160, dy: 0), from: CGVector(dx: 0.3, dy: 0.4))
        XCTAssertTrue(waitUntil { self.pagePosition == "2 / 4" }, "Nach rechts gezogen kommt die vorige Seite: \(pagePosition)")
        tap(app.buttons["page.last"])
        XCTAssertTrue(waitUntil { self.pagePosition == "4 / 4" })
        pull(page, by: CGVector(dx: -160, dy: 0), from: CGVector(dx: 0.7, dy: 0.4))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(pagePosition, "4 / 4", "Hinter der letzten Seite kommt nichts")
        // Rasche Züge nach rechts blättern höchstens zurück; sie sind kein „Zurück“, das Dokument bleibt offen.
        for _ in 0..<5 {
            let window = app.windows.firstMatch
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.4)).press(
                forDuration: 0.02, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.4)), withVelocity: .fast, thenHoldForDuration: 0
            )
            Thread.sleep(forTimeInterval: 1)
            XCTAssertTrue(page.exists, "Ein Zug mit dem Finger schließt das PDF nicht")
        }
        tap(app.buttons["page.last"])
        XCTAssertTrue(waitUntil { self.pagePosition == "4 / 4" })
        tap(app.buttons["page.previous"])
        tap(app.buttons["page.first"])
        XCTAssertTrue(waitUntil { self.pagePosition == "1 / 4" })

        // Seitenübersicht: Tipp auf eine Miniatur.
        tap(app.buttons["page.overview"])
        tap(app.buttons["pdf.overview.page.2"])
        XCTAssertTrue(waitUntil { self.pagePosition == "2 / 4" }, "Die Übersicht führt zur Seite: \(pagePosition)")
        if !app.buttons["pdf.overview.close"].exists {
            tap(app.buttons["page.overview"])
        }
        shot("132-PDF-Uebersicht")
        tap(app.buttons["pdf.overview.close"])
        XCTAssertTrue(app.buttons["pdf.overview.close"].waitForNonExistence(timeout: 8))

        // Suche im Text der Datei.
        tap(app.buttons["pdf.search"])
        let search = app.textFields["search.marks.field"]
        tap(search)
        search.typeText("leuchtturm\n")
        XCTAssertTrue(waitUntil { self.pagePosition == "3 / 4" }, "Die Suche blättert zur Fundstelle: \(pagePosition)")
        XCTAssertTrue(waitUntil { self.element("search.marks.count").label == "Treffer 1 von 1" }, element("search.marks.count").label)
        shot("133-PDF-Suche")
        tap(app.buttons["search.marks.close"])

        // Teilen über „Mehr“.
        tap(app.buttons["pdf.more"])
        dismissWithoutChoice(app.buttons["pdf.share"])
        tap(app.buttons["pdf.more"])
        tap(app.buttons["pdf.share"])
        let closeShare = app.buttons["header.closeButton"]
        XCTAssertTrue(closeShare.waitForExistence(timeout: 30), "Das Teilen-Blatt erscheint nicht")
        closeShare.tap()
        XCTAssertTrue(closeShare.waitForNonExistence(timeout: 10))

        // In den Hintergrund und zurück: Das Dokument bleibt offen, dieselbe Seite.
        XCTAssertTrue(sendToBackground(), "Die App ist nicht im Hintergrund")
        app.activate()
        XCTAssertTrue(page.waitForExistence(timeout: 15), "Nach der Rückkehr ist das PDF noch offen")
        XCTAssertTrue(waitUntil { self.pagePosition == "3 / 4" }, "Dieselbe Seite: \(pagePosition)")

        // Vergrößern und neu starten: dieselbe Seite, derselbe Ausschnitt.
        page.pinch(withScale: 1.8, velocity: 1.5)
        Thread.sleep(forTimeInterval: 1)
        let before = page.frame
        restartKeeping()
        XCTAssertTrue(page.waitForExistence(timeout: 20), "Nach dem Neustart ist das PDF wieder offen")
        XCTAssertTrue(waitUntil { self.pagePosition == "3 / 4" }, "Dieselbe Seite: \(pagePosition)")
        XCTAssertTrue(waitUntil { abs(page.frame.width - before.width) < 4 && abs(page.frame.minX - before.minX) < 4 && abs(page.frame.minY - before.minY) < 4 },
                      "Derselbe Ausschnitt: vorher \(before), nachher \(page.frame)")
    }

    /// Karte eines PDF: bearbeiten, duplizieren; beschädigte Datei mit Meldung; Löschen auf einem anderen Gerät schließt die Ansicht.
    func testPDFCard() throws {
        let file = try writeTextPDF(named: "Schreibwerk-Karte", pages: 1)
        let broken = try localFilesRoot().appendingPathComponent("Schreibwerk-Defekt.pdf")
        try Data("kein PDF".utf8).write(to: broken)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: file)
            try? FileManager.default.removeItem(at: broken)
        }
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        addPDF("Schreibwerk-Defekt")
        saveForm()
        XCTAssertTrue(app.alerts["Hinweis"].staticTexts["Diese PDF-Datei ist beschädigt und lässt sich nicht öffnen."].waitForExistence(timeout: 20), "Meldung fehlt")
        tap(app.alerts["Hinweis"].buttons["OK"])
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 8), "Von einer beschädigten Datei bleibt nichts")

        addPDF("Schreibwerk-Karte", title: "Karte")
        saveForm()
        let card = app.buttons["note.Karte"]
        XCTAssertTrue(card.waitForExistence(timeout: 20))
        card.press(forDuration: 1.0)
        XCTAssertTrue(app.buttons["Duplizieren"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["note.assignments"].exists || app.buttons["note.append"].exists, "Ein PDF hat keine Aufträge und kommt in kein Notizbuch")
        tap(app.buttons["Duplizieren"])
        let copy = app.buttons["note.Karte Kopie"]
        XCTAssertTrue(copy.waitForExistence(timeout: 20), "Die Kopie fehlt")
        choose("Bearbeiten", for: copy)
        let field = app.textFields["note.form.title"]
        tap(field)
        field.typeText(" zwei\n")
        saveForm()
        XCTAssertTrue(app.buttons["note.Karte Kopie zwei"].waitForExistence(timeout: 8), "Der neue Titel fehlt")
        choose("In den Papierkorb", for: app.buttons["note.Karte Kopie zwei"])
        XCTAssertTrue(app.buttons["note.Karte Kopie zwei"].waitForNonExistence(timeout: 8))

        // Die Datei kam beschädigt an: Meldung mit „Erneut versuchen“; ein anderes Gerät liefert sie heil nach.
        let documents = try storageRoot().appendingPathComponent("Dokumente", isDirectory: true)
        let id = UUID().uuidString, folder = documents.appendingPathComponent(id, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("halb".utf8).write(to: folder.appendingPathComponent("datei.pdf"))
        let stamp = storageTimestamp()
        try JSONSerialization.data(withJSONObject: [
            "formatVersion": 1, "id": id, "kind": "pdf", "title": "Fern", "coverColorHex": "#378ADD", "createdAt": stamp, "modifiedAt": stamp,
            "pageIDs": [String](), "defaultPaper": ["style": "lined", "format": "a4Portrait"],
        ] as [String: Any]).write(to: folder.appendingPathComponent("dokument.json"))
        let far = app.buttons["note.Fern"]
        XCTAssertTrue(far.waitForExistence(timeout: 45), "Das Dokument des anderen Geräts erscheint")
        far.tap()
        XCTAssertTrue(element("pdf.failure").waitForExistence(timeout: 20), "Eine beschädigte Datei sagt es")
        shot("134-PDF-Meldung")
        try FileManager.default.removeItem(at: folder.appendingPathComponent("datei.pdf"))
        try FileManager.default.copyItem(at: file, to: folder.appendingPathComponent("datei.pdf"))
        tap(app.buttons["pdf.retry"])
        XCTAssertTrue(element("pdf.page").waitForExistence(timeout: 20), "„Erneut versuchen“ zeigt die Datei")

        // Auf dem anderen Gerät gelöscht: Die Ansicht schließt sich mit einer Meldung.
        try FileManager.default.removeItem(at: folder)
        XCTAssertTrue(app.alerts["Hinweis"].waitForExistence(timeout: 45), "Die Meldung zum gelöschten PDF fehlt")
        tap(app.alerts["Hinweis"].buttons["OK"])
        XCTAssertTrue(card.waitForExistence(timeout: 8), "Danach erscheint die Bibliothek")
    }
}
