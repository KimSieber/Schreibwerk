//
//  SlipTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.9, SW-60)
//
//  Zweck: Oberflächentests zu Notizzetteln auf iPad und iPhone: einfügen,
//  wählen, verschieben, Größe, Farbe, duplizieren, löschen, Rückgängig,
//  auf andere Seite; auf dem iPad schreiben, auch über den Rand in beide
//  Richtungen. Geprüft wird an der Oberfläche und in der Test-Ablage
//  (`Zettel/<Kennung>.json` und `.data`).
//
//  Abhängigkeiten: XCTest, PencilKit, SchreibwerkUITests (Grundhilfen),
//  DialogSupport, UndoTests (storedStrokeCounts).
//

import PencilKit
import XCTest

extension SchreibwerkUITests {
    /// Abgelegter Notizzettel.
    private struct StoredSlip {
        /// Ordner der Seite.
        let page: String
        /// Farbe.
        let color: String
        /// Rahmen in Seitenkoordinaten.
        let frame: CGRect
        /// Anzahl der Striche.
        let strokes: Int
    }

    /// Abgelegte Notizzettel einer Notiz, der ältere zuerst.
    ///
    /// - Parameter folder: Ordner der Notiz.
    /// - Returns: Zettel aller Seiten.
    private func storedSlips(in folder: URL) -> [StoredSlip] {
        let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
        var found: [(date: String, slip: StoredSlip)] = []
        while let url = walker?.nextObject() as? URL {
            guard url.pathExtension == "json", url.deletingLastPathComponent().lastPathComponent == "Zettel", let data = try? Data(contentsOf: url),
                  let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let frame = fields["frame"] as? [String: Double] else {
                continue
            }
            let ink = try? Data(contentsOf: url.deletingPathExtension().appendingPathExtension("data"))
            let drawing = ink.flatMap { try? PKDrawing(data: $0) }
            found.append((fields["createdAt"] as? String ?? "", StoredSlip(
                page: url.deletingLastPathComponent().deletingLastPathComponent().lastPathComponent, color: fields["color"] as? String ?? "",
                frame: CGRect(x: frame["x"] ?? 0, y: frame["y"] ?? 0, width: frame["width"] ?? 0, height: frame["height"] ?? 0),
                strokes: drawing?.strokes.count ?? 0
            )))
        }
        return found.sorted { $0.date < $1.date }.map(\.slip)
    }

    /// Zieht mit einem Finger von einer Stelle eines Elements aus.
    ///
    /// - Parameters:
    ///   - target: Element.
    ///   - start: Ausgangsstelle im Verhältnis zum Element.
    ///   - way: Weg in Punkt.
    private func pullSlip(_ target: XCUIElement, from start: CGVector = CGVector(dx: 0.5, dy: 0.5), by way: CGVector) {
        XCTAssertTrue(target.waitForExistence(timeout: 8), "Element fehlt: \(target)")
        let point = target.coordinate(withNormalizedOffset: start)
        point.press(forDuration: 0.1, thenDragTo: point.withOffset(way), withVelocity: .slow, thenHoldForDuration: 0.2)
    }

    /// Fügt über das Menü einen Notizzettel ein.
    ///
    /// - Parameters:
    ///   - canvas: Zeichenfläche.
    ///   - point: Stelle im Verhältnis zur Fläche.
    private func insertSlip(on canvas: XCUIElement, at point: CGVector) {
        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.slip"])
        XCTAssertTrue(app.staticTexts["symbol.hint"].waitForExistence(timeout: 8), "Ein Hinweis sagt, dass die App auf einen Tipp wartet")
        XCTAssertTrue(app.staticTexts["symbol.hint"].label.contains("Notizzettel"), app.staticTexts["symbol.hint"].label)
        canvas.coordinate(withNormalizedOffset: point).tap()
        XCTAssertTrue(element("slip.bar").waitForExistence(timeout: 8), "Die Leiste des Notizzettels fehlt")
    }

    /// Wartet, bis die Ablage einer Bedingung genügt.
    ///
    /// - Parameters:
    ///   - message: Meldung bei Abweichung.
    ///   - folder: Ordner der Notiz.
    ///   - line: Zeile des Aufrufers.
    ///   - check: Bedingung.
    private func assertSlips(_ message: String, in folder: URL, line: UInt = #line, _ check: @escaping ([StoredSlip]) -> Bool) {
        XCTAssertTrue(waitUntil(timeout: 12) { check(self.storedSlips(in: folder)) }, "\(message): \(storedSlips(in: folder))", line: line)
    }

    /// Notizzettel bedienen: alles außer Schreiben, auf iPad und iPhone.
    func testSlip() throws {
        let canvas = openNewNotebook("Zettel")
        let folder = try XCTUnwrap(try noteFolders().first)
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitUntil { self.pagePosition == "2 / 2" })
        if !isPhone {
            tap(app.buttons["tool.finger"])
        }
        // Abbrechen: Es entsteht nichts.
        tap(app.buttons["editor.insert"])
        tap(app.buttons["insert.slip"])
        tap(app.buttons["symbol.cancel"])
        XCTAssertTrue(app.staticTexts["symbol.hint"].waitForNonExistence(timeout: 8))
        XCTAssertFalse(element("slip").exists)

        // Aus einem anderen Werkzeug heraus: Danach ist der Stift gewählt.
        if !isPhone {
            tap(app.buttons["tool.eraser"])
            XCTAssertTrue(waitUntil { self.app.buttons["tool.eraser"].isSelected })
        }
        insertSlip(on: canvas, at: CGVector(dx: 0.45, dy: 0.45))
        if !isPhone {
            XCTAssertTrue(waitUntil { !self.app.buttons["tool.eraser"].isSelected }, "Nach dem Einfügen ist wieder der Stift gewählt")
        }
        let slip = element("slip"), strip = element("slip.strip"), bar = element("slip.bar")
        assertSlips("Neuer Zettel: gelb, 160 Punkt", in: folder) { $0.count == 1 && $0[0].color == "yellow" && $0[0].frame.size == CGSize(width: 160, height: 160) }
        for color in ["pink", "blue", "green", "orange", "yellow", "blue"] {
            tap(app.buttons["slip.color.\(color)"])
            XCTAssertTrue(waitUntil { self.app.buttons["slip.color.\(color)"].isSelected }, color)
        }
        assertSlips("Blau", in: folder) { $0.first?.color == "blue" }
        shot("150-Notizzettel")

        // Verschieben am Klebestreifen und im Inneren, Größe am Griff; das Blatt rollt dabei nicht.
        let sheet = element("editor.sheet").frame
        var before = strip.frame
        pullSlip(strip, by: CGVector(dx: 40, dy: 50))
        XCTAssertTrue(waitUntil { abs(strip.frame.minX - before.minX - 40) < 14 && abs(strip.frame.minY - before.minY - 50) < 14 }, "Der Zettel folgt am Streifen: \(before) → \(strip.frame)")
        before = strip.frame
        pullSlip(slip, by: CGVector(dx: -50, dy: -30))
        XCTAssertTrue(waitUntil { abs(strip.frame.minX - before.minX + 50) < 14 && abs(strip.frame.minY - before.minY + 30) < 14 }, "Der Zettel folgt im Inneren: \(before) → \(strip.frame)")
        XCTAssertEqual(element("editor.sheet").frame.minY, sheet.minY, accuracy: 2, "Das Blatt bleibt stehen")
        XCTAssertEqual(pagePosition, "2 / 2", "Es wird nicht geblättert")
        pullSlip(element("slip.grip"), by: CGVector(dx: 60, dy: 40))
        assertSlips("Größer in beide Richtungen", in: folder) { ($0.first?.frame.width ?? 0) > 175 && ($0.first?.frame.height ?? 0) > 170 }

        // Ein Tipp hebt die Auswahl auf, ein zweiter wählt wieder.
        slip.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 8), "Die Auswahl ist aufgehoben")
        slip.tap()
        XCTAssertTrue(bar.waitForExistence(timeout: 8), "Ein Tipp wählt den Zettel")

        tap(app.buttons["slip.duplicate"])
        assertSlips("Zwei Zettel", in: folder) { $0.count == 2 && $0[1].color == "blue" }
        tap(app.buttons["slip.delete"])
        assertSlips("Die Kopie ist gelöscht", in: folder) { $0.count == 1 }
        tap(app.buttons["editor.undo"])
        assertSlips("„Rückgängig“ bringt sie zurück", in: folder) { $0.count == 2 }
        tap(app.buttons["editor.redo"])
        assertSlips("„Wiederholen“ löscht sie wieder", in: folder) { $0.count == 1 }

        try checkOtherPage(on: slip, in: folder)
        leaveEditor()
        tap(app.buttons["note.Zettel"])
        XCTAssertTrue(element("slip").waitForExistence(timeout: 15), "Nach dem Öffnen ist der Zettel wieder da")
    }

    /// Bringt den Zettel der zweiten Seite auf die erste und zurück: Menü, Auswahl der Seite, Hinweis.
    ///
    /// - Parameters:
    ///   - slip: Zettel.
    ///   - folder: Ordner der Notiz.
    private func checkOtherPage(on slip: XCUIElement, in folder: URL) throws {
        let bar = element("slip.bar"), notice = element("slip.notice"), menu = app.buttons["slip.move"]
        let second = try XCTUnwrap(storedSlips(in: folder).first?.page)
        slip.tap()
        XCTAssertTrue(bar.waitForExistence(timeout: 8))
        tap(menu)
        XCTAssertTrue(app.buttons["slip.move.previous"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["slip.move.next"].isEnabled, "Hinter der letzten Seite kommt keine")
        dismissWithoutChoice(app.buttons["slip.move.previous"])
        XCTAssertFalse(softwareKeyboardCovers(timeout: 2), "Es erscheint keine Tastatur")
        XCTAssertTrue(slip.exists)
        // Der Tipp neben das Menü kann das Blatt treffen; er hebt dann die Auswahl auf.
        if !menu.exists {
            slip.tap()
        }
        tap(menu)
        tap(app.buttons["slip.move.previous"])
        XCTAssertTrue(notice.waitForExistence(timeout: 8), "Der Hinweis fehlt")
        assertSlips("Auf der vorigen Seite", in: folder) { $0.count == 1 && $0[0].page != second }
        XCTAssertTrue(slip.waitForNonExistence(timeout: 8))
        tap(app.buttons["slip.undo"])
        assertSlips("Wieder auf der zweiten Seite", in: folder) { $0.count == 1 && $0[0].page == second }
        XCTAssertTrue(slip.waitForExistence(timeout: 8))
        XCTAssertTrue(notice.waitForNonExistence(timeout: 8))

        // Seite wählen: abbrechen, dann wählen. Der Hinweis geht von selbst.
        slip.tap()
        tap(menu)
        tap(app.buttons["slip.move.choose"])
        XCTAssertTrue(app.buttons["slip.page.1"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["slip.page.2"].isEnabled, "Dort liegt der Zettel schon")
        shot("151-Notizzettel-Seite-waehlen")
        tap(app.buttons["slip.page.cancel"])
        XCTAssertTrue(app.buttons["slip.page.1"].waitForNonExistence(timeout: 8))
        XCTAssertTrue(slip.exists)
        tap(menu)
        tap(app.buttons["slip.move.choose"])
        tap(app.buttons["slip.page.1"])
        assertSlips("Auf der gewählten Seite", in: folder) { $0.count == 1 && $0[0].page != second }
        XCTAssertTrue(notice.waitForExistence(timeout: 8))
        XCTAssertTrue(notice.waitForNonExistence(timeout: 20), "Der Hinweis verschwindet von selbst")
        tap(app.buttons["page.previous"])
        XCTAssertTrue(waitUntil { self.pagePosition == "1 / 2" })
        XCTAssertTrue(slip.waitForExistence(timeout: 8), "Auf der ersten Seite liegt der Zettel")
        slip.tap()
        tap(menu)
        XCTAssertFalse(app.buttons["slip.move.previous"].isEnabled, "Vor der ersten Seite kommt keine")
        tap(app.buttons["slip.move.next"])
        assertSlips("Auf der nächsten Seite", in: folder) { $0.count == 1 && $0[0].page == second }
        tap(app.buttons["slip.undo"])
        assertSlips("Zurück auf der ersten", in: folder) { $0.count == 1 && $0[0].page != second }
    }

    /// Schreiben auf dem iPad: auf dem Zettel, über seinen Rand hinaus und vom Blatt über ihn hinweg; Rückgängig quer über beides.
    func testSlipWriting() throws {
        try XCTSkipIf(isPhone, "Auf dem iPhone wird auf Zettel nicht geschrieben")
        let canvas = openNewNotebook("Zettelschrift")
        let folder = try XCTUnwrap(try noteFolders().first)
        insertSlip(on: canvas, at: CGVector(dx: 0.5, dy: 0.45))
        let slip = element("slip"), strip = element("slip.strip")
        XCTAssertTrue(slip.waitForExistence(timeout: 8))
        pullSlip(slip, from: CGVector(dx: 0.2, dy: 0.3), by: CGVector(dx: 80, dy: 20))
        assertSlips("Der Strich gehört dem Zettel", in: folder) { $0.first?.strokes == 1 }
        XCTAssertTrue(element("slip.bar").waitForNonExistence(timeout: 8), "Wer schreibt, hat nicht mehr gewählt")
        // Vom Zettel auf das Blatt: gehört dem Zettel. Vom Blatt über den Zettel: gehört dem Blatt.
        pullSlip(slip, from: CGVector(dx: 0.7, dy: 0.5), by: CGVector(dx: 260, dy: 0))
        assertSlips("Auch über den Rand hinaus", in: folder) { $0.first?.strokes == 2 }
        XCTAssertEqual(storedStrokeCounts(in: folder).first, 0, "Auf dem Blatt ist nichts angekommen")
        pullSlip(slip, from: CGVector(dx: -0.5, dy: 0.7), by: CGVector(dx: slip.frame.width * 2, dy: 0))
        XCTAssertTrue(waitUntil(timeout: 8) { self.storedStrokeCounts(in: folder).first == 1 }, "Der Strich vom Blatt gehört dem Blatt")
        assertSlips("Der Zettel bleibt unberührt", in: folder) { $0.first?.strokes == 2 }
        shot("152-Notizzettel-Schrift")
        // Nach dem Schreiben auf dem Zettel wie auf dem Blatt: Ein Menü ruft keine Tastatur hervor.
        for target in [slip, canvas] {
            pullSlip(target, from: CGVector(dx: 0.2, dy: 0.85), by: CGVector(dx: 30, dy: 0))
            tap(app.buttons["editor.insert"])
            dismissWithoutChoice(app.buttons["insert.slip"])
            XCTAssertFalse(softwareKeyboardCovers(timeout: 2), "Es erscheint keine Tastatur")
            tap(app.buttons["editor.undo"])
        }
        assertSlips("Wieder zwei Striche", in: folder) { $0.first?.strokes == 2 }
        // Zurück in umgekehrter Reihenfolge: Blatt, Zettel, Zettel.
        tap(app.buttons["editor.undo"])
        XCTAssertTrue(waitUntil(timeout: 8) { self.storedStrokeCounts(in: folder).first == 0 }, "Zuerst der Strich des Blatts")
        assertSlips("Der Zettel hat noch beide", in: folder) { $0.first?.strokes == 2 }
        tap(app.buttons["editor.undo"])
        assertSlips("Dann der des Zettels", in: folder) { $0.first?.strokes == 1 }
        tap(app.buttons["editor.redo"])
        assertSlips("Wiederholen", in: folder) { $0.first?.strokes == 2 }
        // Radieren auf dem Zettel.
        tap(app.buttons["tool.eraser"])
        pullSlip(slip, from: CGVector(dx: 0.75, dy: 0.35), by: CGVector(dx: 0, dy: slip.frame.height * 0.3))
        assertSlips("Der Radierer wirkt auf dem Zettel", in: folder) { $0.first?.strokes == 1 }
        // Am Streifen verschiebt auch der Finger, der zeichnet; die Schrift wandert mit.
        let before = strip.frame
        pullSlip(strip, by: CGVector(dx: 0, dy: 60))
        XCTAssertTrue(waitUntil { abs(strip.frame.minY - before.minY - 60) < 14 }, "Der Zettel folgt: \(before) → \(strip.frame)")
        assertSlips("Verschieben ändert die Schrift nicht", in: folder) { $0.first?.strokes == 1 }
        XCTAssertEqual(storedStrokeCounts(in: folder).first, 0, "Das Ziehen am Streifen zeichnet nicht auf dem Blatt")
        // Im Schreibstreifen der Lupe ist er zu sehen, aber nicht zu beschreiben.
        tap(app.buttons["pen.0"])
        tap(app.buttons["editor.lens"])
        XCTAssertTrue(element("lens.frame").waitForExistence(timeout: 8))
        shot("153-Notizzettel-Lupe")
        tap(app.buttons["editor.lens"])
        leaveEditor()
        tap(app.buttons["note.Zettelschrift"])
        XCTAssertTrue(slip.waitForExistence(timeout: 15), "Nach dem Öffnen ist der Zettel wieder da")
        assertSlips("mit seiner Schrift", in: folder) { $0.first?.strokes == 1 }
    }
}
