//
//  RecognizedTextTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//
//  Zweck: Oberflächentests zum Blatt „Erkannter Text“ (SW-32) in Notiz
//  und Whiteboard. Den erkannten Text legen die Tests von außen in die
//  Testablage – so, wie ihn die Erkennung ablegt –, damit das Ergebnis
//  nicht von der Erkennung im Simulator abhängt; „Neu erkennen“ läuft
//  danach über die echte Erkennung.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Hilfen), DialogSupport,
//  BoardTests (Hilfen zur Fläche).
//

import XCTest

extension SchreibwerkUITests {
    /// Legt für jede Seite des einzigen Notizbuchs der Testablage erkannten Text ab.
    ///
    /// - Parameter text: Text; die Seiten bekommen ihn mit laufender Nummer.
    /// - Returns: Anzahl der Seiten.
    /// - Throws: Fehler beim Schreiben.
    @discardableResult
    private func writeRecognizedText(_ text: String) throws -> Int {
        let pages = try XCTUnwrap(noteFolders().first).appendingPathComponent("Seiten", isDirectory: true)
        let names = try FileManager.default.contentsOfDirectory(atPath: pages.path).filter { UUID(uuidString: $0) != nil }
        for name in names {
            try Data(text.utf8).write(to: pages.appendingPathComponent(name).appendingPathComponent("text.txt"), options: .atomic)
        }
        return names.count
    }

    /// SW-32, Notiz: Blatt öffnen, Text der Seite sehen, kopieren, ganze Notiz mit Seitennummern, neu erkennen, schließen.
    func testRecognizedTextInNote() throws {
        _ = openNewNotebook("Lesen")
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitUntil(timeout: 10) { (try? self.writeRecognizedText("Hallo Welt")) == 2 }, "Das Notizbuch hat zwei Seiten in der Ablage")
        let more = app.buttons["editor.more"]
        let text = element("recognized.text")
        // Die Erkennung der App kann für die noch leere Seite gerade selbst einen (leeren) Text ablegen und den von außen
        // geschriebenen ersetzen. Dann wird er erneut geschrieben und das Blatt noch einmal geöffnet.
        for attempt in 1...3 {
            tap(more)
            tap(app.buttons["editor.recognized"])
            if text.waitForExistence(timeout: attempt == 3 ? 15 : 8) {
                break
            }
            tap(app.buttons["recognized.done"])
            try writeRecognizedText("Hallo Welt")
        }
        XCTAssertTrue(text.waitForExistence(timeout: 2), "Das Blatt zeigt den erkannten Text der Seite")
        XCTAssertEqual(text.label, "Hallo Welt")
        XCTAssertFalse(app.staticTexts["Seite 2"].exists, "Für die einzelne Seite steht keine Seitennummer")
        shot("105-Erkannter-Text")

        // Kopieren: Der Knopf bestätigt es.
        let copy = app.buttons["recognized.copy"]
        tap(copy)
        XCTAssertTrue(waitForLabel("Kopiert", of: copy), "„Kopieren“ legt den Text in die Zwischenablage und bestätigt es")

        // Ganze Notiz: Seite für Seite mit Seitennummer.
        tap(app.buttons["Ganze Notiz"])
        XCTAssertTrue(app.staticTexts["Seite 2"].waitForExistence(timeout: 10), "Die ganze Notiz steht Seite für Seite mit Seitennummer da")
        XCTAssertTrue(app.staticTexts["Seite 1"].exists)
        XCTAssertEqual(app.staticTexts.matching(identifier: "recognized.text").count, 2)
        tap(app.buttons["Diese Seite"])
        XCTAssertTrue(app.staticTexts["Seite 2"].waitForNonExistence(timeout: 10))

        // Neu erkennen: Die Seite ist leer, also bleibt kein Text.
        tap(app.buttons["recognized.again"])
        XCTAssertTrue(element("recognized.none").waitForExistence(timeout: 30), "„Neu erkennen“ ersetzt den abgelegten Text durch das Ergebnis der Erkennung")
        XCTAssertFalse(copy.isEnabled, "Ohne Text gibt es nichts zu kopieren")
        tap(app.buttons["recognized.done"])
        XCTAssertTrue(copy.waitForNonExistence(timeout: 8), "„Fertig“ schließt das Blatt")
        XCTAssertTrue(more.isHittable)
    }

    /// SW-32, Whiteboard: Blatt für die ganze Fläche – Text sehen, kopieren, neu erkennen, schließen.
    func testRecognizedTextOnBoard() throws {
        let canvas = openNewBoard("Lesetafel")
        let folder = try boardFolder()
        if isPhone {
            // Auf dem iPhone wird nicht geschrieben: Die Kachel entsteht über ein Symbol.
            insertSymbol("haus", at: CGVector(dx: 0.4, dy: 0.4))
        } else {
            draw(on: canvas, (CGVector(dx: 0.3, dy: 0.4), CGVector(dx: 0.6, dy: 0.4)))
        }
        XCTAssertTrue(waitUntil(timeout: 15) { !self.boardTiles(in: folder).isEmpty }, "Der Strich liegt in einer Kachel")
        // Die Erkennung im Hintergrund legt für die neue Kachel selbst einen Text ab; erst danach wird er von außen ersetzt,
        // sonst überschriebe sie ihn.
        _ = waitUntil(timeout: 30) {
            self.boardTiles(in: folder).allSatisfy {
                FileManager.default.fileExists(atPath: folder.appendingPathComponent("Kacheln/\($0.x)_\($0.y)/text.txt").path)
            }
        }
        // Zwei Durchgänge der Erkennung können sich überschneiden; der spätere überschriebe den Text noch einmal.
        // Deshalb gilt er erst, wenn er zwei Sekunden lang stehen geblieben ist.
        var isSettled = false
        for _ in 0 ..< 8 where !isSettled {
            for tile in boardTiles(in: folder) {
                let url = folder.appendingPathComponent("Kacheln/\(tile.x)_\(tile.y)/text.txt")
                try Data("Tafeltext".utf8).write(to: url, options: .atomic)
            }
            Thread.sleep(forTimeInterval: 2)
            isSettled = boardTiles(in: folder).allSatisfy {
                (try? String(contentsOf: folder.appendingPathComponent("Kacheln/\($0.x)_\($0.y)/text.txt"), encoding: .utf8)) == "Tafeltext"
            }
        }
        XCTAssertTrue(isSettled, "Der von außen abgelegte Text bleibt stehen")
        tap(app.buttons["editor.more"])
        tap(app.buttons["board.recognized"])
        let text = element("recognized.text")
        XCTAssertTrue(text.waitForExistence(timeout: 15), "Das Blatt zeigt den erkannten Text der Fläche")
        XCTAssertTrue(text.label.contains("Tafeltext"))
        XCTAssertFalse(app.buttons["Ganze Notiz"].exists, "Auf dem Whiteboard gibt es keinen Umschalter")
        let copy = app.buttons["recognized.copy"]
        tap(copy)
        XCTAssertTrue(waitForLabel("Kopiert", of: copy))
        tap(app.buttons["recognized.again"])
        XCTAssertTrue(waitUntil(timeout: 40) { self.element("recognized.none").exists || (!self.element("recognized.progress").exists && text.exists && !text.label.contains("Tafeltext")) },
                      "„Neu erkennen“ ersetzt den abgelegten Text durch das Ergebnis der Erkennung")
        tap(app.buttons["recognized.done"])
        XCTAssertTrue(copy.waitForNonExistence(timeout: 8))
    }
}
