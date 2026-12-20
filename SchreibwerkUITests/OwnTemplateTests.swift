//
//  OwnTemplateTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.6)
//
//  Zweck: Oberflächentest der eigenen Vorlagen von „Zeichnen lernen“
//  (SW-35): Ordner wählen und entfernen (in „Zeichnen lernen“ und in den
//  Einstellungen), Rubrik und Vorlage öffnen, durchpausen mit einstellbarer
//  Deckkraft, frei üben, als geübt markieren, in eine Notiz übernehmen,
//  Suche, neu lesen nach dem Ziehen und der nicht erreichbare Ordner. Die
//  Bilder werden im Test erzeugt und liegen im lokalen Speicherort der
//  Dateien-App des Simulators.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Hilfen), DialogSupport.
//

import PencilKit
import XCTest

extension SchreibwerkUITests {
    /// Schreibt ein erzeugtes Bild in einen Ordner des lokalen Speicherorts.
    ///
    /// - Parameters:
    ///   - folder: Ordner für eigene Vorlagen.
    ///   - path: Pfad des Bilds unterhalb des Ordners.
    ///   - color: Farbe der Fläche.
    /// - Throws: Fehler beim Schreiben.
    func writeOwnTemplate(in folder: URL, _ path: String, color: UIColor) throws {
        let url = folder.appendingPathComponent(path, isDirectory: false)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let size = CGSize(width: 240, height: 180)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            color.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor.black.setStroke()
            let line = UIBezierPath(ovalIn: CGRect(x: 40, y: 30, width: 160, height: 120))
            line.lineWidth = 6
            line.stroke()
        }
        try XCTUnwrap(image.pngData()).write(to: url, options: .atomic)
    }

    /// Zieht die Liste von ihrem Anfang aus nach unten; die Ansicht liest dabei neu.
    func pullToRefresh() {
        app.swipeDown()
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
        from.press(forDuration: 0.1, thenDragTo: to)
    }

    /// Eigene Vorlagen aus einem Ordner: wählen, öffnen, durchpausen, frei üben, als geübt markieren, entfernen.
    func testOwnTemplates() throws {
        let files = FileManager.default
        let name = "Schreibwerk-Vorlagen"
        let folder = try localFilesRoot().appendingPathComponent(name, isDirectory: true)
        try? files.removeItem(at: folder)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: folder)
        }
        try writeOwnTemplate(in: folder, "Tiere/Katze.png", color: .systemTeal)
        try writeOwnTemplate(in: folder, "Tiere/Hund.png", color: .systemOrange)
        try writeOwnTemplate(in: folder, "Blumen/Rose.png", color: .systemPink)
        try writeOwnTemplate(in: folder, "Stern.png", color: .systemYellow)

        // Ohne Ordner: Unter den eingebauten Gruppen steht die Wahl des Ordners; „Ordner entfernen“ fehlt.
        openSketching()
        let choose = app.buttons["sketch.own.choose"]
        let remove = app.buttons["sketch.own.remove"]
        let notice = app.staticTexts["sketch.own.notice"]
        scrollUntilShown(choose)
        XCTAssertTrue(choose.exists, "„Ordner für eigene Vorlagen wählen“ fehlt in „Zeichnen lernen“")
        XCTAssertTrue(notice.label.hasPrefix("Wähle einen Ordner mit Bildern."), "Ohne Ordner erklärt ein Text, was der Ordner bewirkt")
        XCTAssertFalse(remove.exists)

        // Ordnerwahl abbrechen lässt alles, wie es ist; dann den Ordner wählen.
        tap(choose)
        cancelFilePicker()
        XCTAssertFalse(remove.exists, "Abbrechen wählt keinen Ordner")
        tap(choose)
        openLocalFolder(name)
        let animals = app.buttons["sketch.own.category.Tiere"]
        XCTAssertTrue(animals.waitForExistence(timeout: 30), "Die Unterordner erscheinen als Rubriken")
        XCTAssertEqual(animals.label, "Eigene Rubrik „Tiere“", "Eigene Rubriken sind als eigene erkennbar")
        XCTAssertEqual(animals.value as? String, "2 Vorlagen, 0 geübt")
        XCTAssertTrue(app.buttons["sketch.own.category.Blumen"].exists)
        XCTAssertTrue(app.buttons["sketch.own.category." + name].exists, "Bilder direkt im Ordner bilden eine Rubrik mit dessen Namen")
        XCTAssertTrue(remove.waitForExistence(timeout: 8), "Mit Ordner gibt es „Ordner entfernen“")
        shot("110-Eigene-Vorlagen-Rubriken")

        // Ziehen nach unten liest den Ordner neu.
        try writeOwnTemplate(in: folder, "Tiere/Maus.png", color: .systemGray)
        pullToRefresh()
        XCTAssertTrue(waitUntil(timeout: 20) { (animals.value as? String) == "3 Vorlagen, 0 geübt" || !animals.exists }, "Nach dem Ziehen wird neu gelesen")
        scrollUntilShown(animals)
        XCTAssertEqual(animals.value as? String, "3 Vorlagen, 0 geübt", "Das neue Bild zählt mit")

        // Rubrik öffnen: Raster mit den Bildern; auch hier liest das Ziehen neu.
        animals.tap()
        let cat = app.buttons["sketch.own.template.Katze"]
        XCTAssertTrue(cat.waitForExistence(timeout: 10), "Die Bilder der Rubrik erscheinen als Vorlagen")
        XCTAssertEqual(cat.label, "Katze", "Der Name ist der Dateiname ohne Endung")
        XCTAssertEqual(cat.value as? String, "Noch nicht geübt")
        try writeOwnTemplate(in: folder, "Tiere/Igel.png", color: .systemBrown)
        pullToRefresh()
        XCTAssertTrue(app.buttons["sketch.own.template.Igel"].waitForExistence(timeout: 20), "Auch in der Rubrik liest das Ziehen neu")
        shot("111-Eigene-Vorlagen-Raster")

        // Vorlage öffnen: Durchpausen mit einstellbarer Deckkraft; „Schritt für Schritt“ gibt es nicht.
        tap(cat)
        let pad = element("sketch.pad")
        let clear = app.buttons["sketch.clear"]
        XCTAssertTrue(pad.waitForExistence(timeout: 10), "Das Zeichenfeld fehlt")
        XCTAssertTrue(element("sketch.model").waitForExistence(timeout: 15), "Das Bild liegt unter dem Zeichenfeld")
        XCTAssertFalse(app.buttons["Schritt für Schritt"].exists, "Bilder haben keine Schritte")
        let opacity = app.sliders["sketch.own.opacity"]
        XCTAssertTrue(opacity.waitForExistence(timeout: 8), "Der Regler für die Deckkraft fehlt")
        let before = opacity.value as? String
        opacity.adjust(toNormalizedSliderPosition: 0.95)
        XCTAssertTrue(waitUntil { (opacity.value as? String) != before }, "Die Deckkraft des Bilds lässt sich einstellen")
        XCTAssertFalse(clear.isEnabled)
        draw(on: pad, (CGVector(dx: 0.25, dy: 0.5), CGVector(dx: 0.75, dy: 0.5)))
        XCTAssertTrue(waitForValue("1 Striche", of: pad), "Über dem Bild lässt sich zeichnen")
        shot("112-Eigene-Vorlagen-Durchpausen")
        clear.tap()
        XCTAssertTrue(waitForValue("0 Striche", of: pad), "„Leeren“ räumt das Feld zum Wiederholen")
        draw(on: pad, (CGVector(dx: 0.3, dy: 0.3), CGVector(dx: 0.7, dy: 0.6)))
        XCTAssertTrue(waitForValue("1 Striche", of: pad))

        // Geübt setzt der Nutzer selbst.
        XCTAssertEqual(sketchText("sketch.status"), "Noch nicht geübt")
        tap(app.buttons["sketch.practiced"])
        XCTAssertTrue(waitUntil { self.sketchText("sketch.status") == "1-mal geübt" }, "„Geübt“ zählt")

        // Frei üben: leeres Feld neben dem Bild; nur die eigene Zeichnung wird eine Notiz.
        tap(app.buttons["Frei üben"])
        XCTAssertTrue(element("sketch.model").waitForExistence(timeout: 8), "Neben dem Feld steht das Bild")
        XCTAssertTrue(waitForValue("0 Striche", of: pad), "Frei geübt wird in einem eigenen, leeren Feld")
        XCTAssertFalse(opacity.exists, "Den Regler gibt es nur beim Durchpausen")
        draw(on: pad, (CGVector(dx: 0.3, dy: 0.3), CGVector(dx: 0.7, dy: 0.3)))
        draw(on: pad, (CGVector(dx: 0.3, dy: 0.7), CGVector(dx: 0.7, dy: 0.7)))
        XCTAssertTrue(waitForValue("2 Striche", of: pad))
        shot("113-Eigene-Vorlagen-Frei")
        // Stiftleiste beim Üben (SW-45) auch bei eigenen Vorlagen: anderer Stift, Rückgängig, Wiederholen.
        tap(app.buttons["pen.add"])
        tap(app.buttons["pen.add.crayon"])
        draw(on: pad, (CGVector(dx: 0.3, dy: 0.5), CGVector(dx: 0.7, dy: 0.5)))
        XCTAssertTrue(waitForValue("3 Striche", of: pad), "Mit dem neuen Stift lässt sich zeichnen")
        tap(app.buttons["sketch.undo"])
        XCTAssertTrue(waitForValue("2 Striche", of: pad), "„Rückgängig“ nimmt den Strich zurück")
        tap(app.buttons["sketch.redo"])
        XCTAssertTrue(waitForValue("3 Striche", of: pad), "„Wiederholen“ bringt ihn zurück")
        tap(app.buttons["sketch.more"])
        tap(app.buttons["sketch.adopt"])
        XCTAssertTrue(waitUntil(timeout: 10) { self.sketchText("sketch.status").contains("Als lose Notiz „Katze“ abgelegt") }, "Das Ablegen wird bestätigt")
        XCTAssertEqual(try noteFolders().count, 1, "Die Zeichnung liegt als Notiz in der Ablage")
        let adopted = try XCTUnwrap(try noteFolders().first)
        XCTAssertTrue(waitUntil(timeout: 10) { self.storedStrokes(in: adopted).count == 3 }, "Die drei Striche liegen in der Notiz")
        XCTAssertEqual(storedStrokes(in: adopted).last?.ink.inkType, .crayon, "Übernommen wird, wie gezeichnet ist")

        // Der Übungsstand liegt in der Ablage unter Zeichnen/, der Ordner der Bilder bleibt unverändert.
        let practice = (try? files.contentsOfDirectory(atPath: try storageRoot().appendingPathComponent("Zeichnen").path)) ?? []
        XCTAssertEqual(practice.filter { $0.hasPrefix("eigen") && $0.hasSuffix(".json") }.count, 1, "Der Übungsstand liegt in der Ablage: \(practice)")
        XCTAssertEqual(try files.contentsOfDirectory(atPath: folder.appendingPathComponent("Tiere").path).sorted(), ["Hund.png", "Igel.png", "Katze.png", "Maus.png"], "Aus dem Ordner wird nur gelesen")
        sketchBack(to: "Tiere")
        XCTAssertTrue(cat.waitForExistence(timeout: 8))
        XCTAssertTrue(waitUntil { (cat.value as? String) == "1-mal geübt" }, "Das Raster zeigt den Übungsstand")
        sketchBack(to: "Zeichnen lernen")
        scrollUntilShown(animals)
        XCTAssertEqual(animals.value as? String, "4 Vorlagen, 1 geübt", "Die Rubrik zählt die geübten Vorlagen")

        // Die Suche findet auch eigene Vorlagen.
        let search = app.searchFields.firstMatch
        if !search.exists {
            app.swipeDown()
        }
        tap(search)
        search.typeText("Katz")
        XCTAssertTrue(cat.waitForExistence(timeout: 8), "Die Suche findet eigene Vorlagen nach ihrem Namen")
        XCTAssertFalse(app.buttons["sketch.own.template.Hund"].exists)
        tap(cat)
        XCTAssertTrue(pad.waitForExistence(timeout: 10), "Aus der Suche öffnet sich die Übung")
        sketchBack(to: "Zeichnen lernen")
        let closeSearch = app.buttons["Schließen"]
        if closeSearch.waitForExistence(timeout: 2), closeSearch.isHittable {
            closeSearch.tap()
        } else {
            search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4))
        }

        // Einstellungen: Der Ordner steht dort; entfernen, Wahl abbrechen, erneut wählen.
        showSidebar()
        let done = app.buttons["settings.done"]
        for _ in 0 ..< 3 where !done.exists {
            // Der erste Tipp kann nur die Suche beenden.
            tap(app.buttons["settings.open"])
            _ = done.waitForExistence(timeout: 4)
        }
        let location = element("sketch.own.location")
        scrollUntilShown(location)
        XCTAssertTrue(waitUntil(timeout: 10) { location.exists && location.label.contains(name) }, "Die Einstellungen nennen den Ordner")
        scrollUntilShown(remove)
        tap(remove)
        XCTAssertTrue(waitUntil { location.label.contains("Kein Ordner gewählt") }, "„Ordner entfernen“ vergisst den Ordner")
        XCTAssertTrue(remove.waitForNonExistence(timeout: 8))
        XCTAssertTrue(files.fileExists(atPath: folder.appendingPathComponent("Tiere/Katze.png").path), "Der Ordner selbst bleibt unberührt")
        tap(choose)
        cancelFilePicker()
        XCTAssertTrue(location.label.contains("Kein Ordner gewählt"), "Abbrechen wählt keinen Ordner")
        tap(choose)
        openLocalFolder(name)
        XCTAssertTrue(waitUntil(timeout: 30) { location.label.contains(name) }, "Der Ordner lässt sich auch in den Einstellungen wählen")
        shot("114-Eigene-Vorlagen-Einstellungen")
        tap(app.buttons["settings.done"])

        // Zurück in „Zeichnen lernen“: Die Rubriken sind wieder da, der Übungsstand ist geblieben.
        tap(element("section.sketching"))
        XCTAssertTrue(app.buttons["sketch.group.shapes"].waitForExistence(timeout: 10))
        scrollUntilShown(animals)
        XCTAssertTrue(waitUntil(timeout: 20) { (animals.value as? String) == "4 Vorlagen, 1 geübt" }, "Der Übungsstand hängt an Rubrik und Name, nicht am Lesezeichen")

        // Der Ordner ist nicht mehr erreichbar: Meldung; die eingebauten Vorlagen bleiben nutzbar.
        try files.removeItem(at: folder)
        pullToRefresh()
        scrollUntilShown(notice)
        XCTAssertTrue(waitUntil(timeout: 20) { notice.exists && notice.label.contains("nicht erreichbar") }, "Der fehlende Ordner wird gemeldet")
        XCTAssertFalse(animals.exists)
        shot("115-Eigene-Vorlagen-nicht-erreichbar")
        scrollUntilShown(remove)
        tap(remove)
        XCTAssertTrue(waitUntil { notice.exists && notice.label.hasPrefix("Wähle einen Ordner mit Bildern.") }, "Nach dem Entfernen steht wieder die Erklärung da")
        app.swipeDown()
        app.swipeDown()
        openSketch(group: "objects", template: "haus")
    }
}
