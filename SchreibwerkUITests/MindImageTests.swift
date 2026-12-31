//
//  MindImageTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//
//  Zweck: Oberflächentest zum Bild im Knoten einer Mindmap (SW-37): Menü
//  „Bild“ an der Leiste des gewählten Knotens, Bildauswahl und
//  Dateiauswahl, Ablage als zusätzliche Datei neben dem Knoten,
//  „Bild entfernen“, „Rückgängig“, Löschen des Knotens. Den gegliederten
//  Text („[Bild]“) belegen die Einzeltests.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Hilfen), DialogSupport,
//  BoardTests und MindTests (Hilfen zu Fläche und Knoten).
//

import XCTest

extension SchreibwerkUITests {
    /// Namen der Bilddateien neben den Knoten einer Mindmap der Testablage.
    ///
    /// - Parameter folder: Ordner der Fläche.
    /// - Returns: Dateinamen mit der Endung „.jpg“, sortiert.
    private func mindImageFiles(in folder: URL) -> [String] {
        let nodes = folder.appendingPathComponent("Knoten", isDirectory: true)
        return ((try? FileManager.default.contentsOfDirectory(atPath: nodes.path)) ?? []).filter { $0.hasSuffix(".jpg") }.sorted()
    }

    /// Öffnet an der Leiste des gewählten Knotens das Menü „Bild“ und tippt einen Eintrag.
    ///
    /// - Parameter entry: Kennung des Eintrags.
    private func chooseMindImage(_ entry: String) {
        tap(app.buttons["mind.image"])
        tap(app.buttons[entry])
    }

    /// SW-37: Bild am Knoten wählen (Fotos abbrechen, Dateien abbrechen, kein Bild, Bild), entfernen, rückgängig, Knoten löschen.
    func testMindNodeImage() throws {
        try writeSampleImage(named: "Schreibwerk-Knotenbild")
        try Data("kein Bild".utf8).write(to: try localFilesRoot().appendingPathComponent("Schreibwerk-Knotenkaputt.png"))
        let canvas = openNewMindmap("Reise")
        let folder = try boardFolder()
        selectMindNode("Reise")
        tap(app.buttons["mind.addChild"])
        typeIntoMindNode("Hafen")
        endMindTyping(on: canvas)
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindTexts(in: folder) == ["Hafen", "Reise"] })
        // Der Knoten bleibt nach der Eingabe gewählt; ein weiterer Tipp auf ihn begänne wieder mit dem Tippen.
        let node = mindNode("Hafen")
        if !node.isSelected {
            selectMindNode("Hafen")
        }
        XCTAssertTrue(app.buttons["mind.image"].waitForExistence(timeout: 5), "Die Leiste des Knotens zeigt „Bild“")
        XCTAssertFalse(element("mind.editor").exists, "Es wird nicht mehr getippt")
        let plain = node.frame.size
        let nodeFile = try XCTUnwrap(mindNode("Hafen", in: folder)?["id"] as? String)
        let description = folder.appendingPathComponent("Knoten/\(nodeFile).json")

        // Auswahl „Bild“: ohne Bild gibt es „Bild entfernen“ nicht; ohne Auswahl schließen.
        tap(app.buttons["mind.image"])
        XCTAssertTrue(app.buttons["mind.image.photo"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["mind.image.file"].exists)
        XCTAssertFalse(app.buttons["mind.image.remove"].exists, "Ohne Bild gibt es „Bild entfernen“ nicht")
        dismissWithoutChoice(app.buttons["mind.image.photo"])
        XCTAssertTrue(node.isSelected, "Der Tipp daneben schließt nur die Auswahl „Bild“; der Knoten bleibt gewählt")
        XCTAssertFalse(app.keyboards.firstMatch.exists, "Die Auswahl „Bild“ ruft keine Tastatur")

        // „Foto“: Die Bildauswahl öffnet sich; „Abbrechen“ wählt nichts.
        chooseMindImage("mind.image.photo")
        let cancelPhotos = app.buttons[SystemNames.photosCancel]
        XCTAssertTrue(cancelPhotos.waitForExistence(timeout: 30), "Die Bildauswahl erscheint nicht")
        cancelPhotos.tap()
        XCTAssertTrue(cancelPhotos.waitForNonExistence(timeout: 10))
        XCTAssertTrue(mindImageFiles(in: folder).isEmpty)

        // „Bild aus Dateien“: abbrechen; eine Datei, die kein Bild ist; dann ein Bild.
        chooseMindImage("mind.image.file")
        cancelFilePicker()
        XCTAssertTrue(mindImageFiles(in: folder).isEmpty)
        chooseMindImage("mind.image.file")
        tapLocalFile("Schreibwerk-Knotenkaputt")
        let hint = app.staticTexts["Diese Datei ist kein Bild, das Schreibwerk lesen kann."]
        XCTAssertTrue(hint.waitForExistence(timeout: 20), "Eine Datei, die kein Bild ist, führt zu einem Hinweis")
        tapInAlert(app.alerts.buttons["OK"])
        XCTAssertTrue(mindImageFiles(in: folder).isEmpty)
        let before = try Data(contentsOf: description)
        chooseMindImage("mind.image.file")
        tapLocalFile("Schreibwerk-Knotenbild")
        XCTAssertTrue(waitUntil(timeout: 20) { self.mindImageFiles(in: folder) == [nodeFile + ".jpg"] }, "Das Bild liegt als zusätzliche Datei neben dem Knoten")
        XCTAssertTrue(waitUntil(timeout: 8) { node.frame.height > plain.height + 40 }, "Der Knoten wächst mit dem Bild")
        XCTAssertLessThanOrEqual(node.frame.width, 160 + 2 * 14 + 2 * 6 + 2, "Das Bild ist im Knoten höchstens 160 Punkt breit")
        XCTAssertEqual(node.value as? String, "mit Bild", "Bedienungshilfen nennen das Bild")
        XCTAssertEqual(try Data(contentsOf: description), before, "Die Beschreibung des Knotens bleibt unverändert")
        shot("106-Mindmap-Bild-im-Knoten")

        // „Bild entfernen“ löscht die Datei; „Rückgängig“ bringt sie zurück, „Wiederholen“ entfernt sie wieder.
        chooseMindImage("mind.image.remove")
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindImageFiles(in: folder).isEmpty }, "„Bild entfernen“ löscht die Datei")
        XCTAssertTrue(waitUntil(timeout: 8) { abs(node.frame.height - plain.height) < 2 }, "Ohne Bild hat der Knoten wieder seine Größe")
        tap(app.buttons["editor.undo"])
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindImageFiles(in: folder) == [nodeFile + ".jpg"] }, "„Rückgängig“ bringt das Bild zurück")
        tap(app.buttons["editor.redo"])
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindImageFiles(in: folder).isEmpty }, "„Wiederholen“ entfernt es wieder")
        tap(app.buttons["editor.undo"])
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindImageFiles(in: folder) == [nodeFile + ".jpg"] })

        // Löschen des Knotens entfernt die Datei; „Rückgängig“ bringt Knoten und Bild zurück.
        selectMindNode("Hafen")
        tap(app.buttons["mind.delete"])
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindTexts(in: folder) == ["Reise"] && self.mindImageFiles(in: folder).isEmpty }, "Mit dem Knoten verschwindet sein Bild")
        tap(app.buttons["editor.undo"])
        XCTAssertTrue(waitUntil(timeout: 10) { self.mindTexts(in: folder) == ["Hafen", "Reise"] && self.mindImageFiles(in: folder) == [nodeFile + ".jpg"] })
    }
}
