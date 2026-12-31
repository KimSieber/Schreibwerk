//
//  UnreadableTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1, SW-74)
//
//  Zweck: Oberflächentest zum Zustand „nicht lesbar“: Liegt für eine Seite
//  Handschrift in der Ablage, die sich auf diesem Gerät nicht lesen lässt,
//  meldet die Notiz das einmal, zeigt einen Hinweis auf dem Blatt, schreibt
//  dort nicht und lässt die Datei Byte für Byte unverändert. Der Export als
//  PDF meldet, dass Handschrift fehlt, und zeigt danach das Teilen-Blatt.
//  Wird die Datei wieder lesbar, erscheint sie bei der Rückkehr in die App
//  (seit 0.7, SW-83: Die offene Notiz fragt die Ablage nicht laufend ab).
//
//  Abhängigkeiten: XCTest, PencilKit (eine lesbare Zeichnung ablegen),
//  SchreibwerkUITests (Grundhilfen), DialogSupport, ResumeTests (Neustart
//  mit derselben Ablage), SystemEventTests (verlassen und zurückkehren),
//  UndoTests (Striche zählen).
//

import PencilKit
import XCTest

extension SchreibwerkUITests {
    /// Unlesbare Handschrift einer Seite (SW-74): melden, sperren, erhalten, exportieren, wieder lesbar.
    func testUnreadableInk() throws {
        let canvas = openNewNotebook("Unlesbar")
        let folder = try XCTUnwrap(try noteFolders().first)
        let noteData = try Data(contentsOf: folder.appendingPathComponent("notiz.json"))
        let note = try XCTUnwrap(try JSONSerialization.jsonObject(with: noteData) as? [String: Any])
        let page = try XCTUnwrap((note["pageIDs"] as? [String])?.first)
        let file = folder.appendingPathComponent("Seiten/\(page)/zeichnung.data")
        let broken = Data("keine Zeichnung".utf8)

        // Wie nach einem Abgleich: Beim nächsten Start liegt dort etwas, das sich nicht lesen lässt.
        try restartKeeping(after: { try broken.write(to: file) })
        let hint = app.alerts["Hinweis"]
        XCTAssertTrue(hint.waitForExistence(timeout: 40), "Die Notiz meldet die nicht lesbare Handschrift nicht")
        let unreadable = NSPredicate(format: "label CONTAINS 'kann auf diesem Gerät nicht gelesen werden'")
        XCTAssertTrue(hint.staticTexts.matching(unreadable).firstMatch.exists, "Die Meldung nennt den Grund nicht")
        tapInAlert(hint.buttons["OK"])
        let mark = element("unreadable.hint")
        XCTAssertTrue(mark.waitForExistence(timeout: 10), "Der Hinweis auf dem Blatt fehlt")

        // Auf der Seite schreibt nichts – auch nicht der Finger (auf dem iPad zeichnet er in den Tests von Beginn an).
        if !isPhone {
            draw(on: canvas, (CGVector(dx: 0.3, dy: 0.4), CGVector(dx: 0.6, dy: 0.5)))
            Thread.sleep(forTimeInterval: 2.5)
        }
        XCTAssertEqual(try Data(contentsOf: file), broken, "Die Datei ist nicht mehr unverändert")
        XCTAssertFalse(hint.exists, "Gemeldet wird einmal je Dokument")

        // „Als PDF exportieren“: erst die Meldung, dann das Teilen-Blatt.
        tap(app.buttons["editor.more"])
        tap(app.buttons["editor.export"])
        XCTAssertTrue(hint.waitForExistence(timeout: 30), "Der Export meldet die fehlende Handschrift nicht")
        XCTAssertTrue(
            hint.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Im PDF fehlt Handschrift'")).firstMatch.exists,
            "Die Meldung nennt die fehlende Handschrift nicht"
        )
        let closeShare = app.buttons[SystemNames.shareClose]
        XCTAssertFalse(closeShare.exists, "Das Teilen-Blatt wartet auf die Meldung")
        tapInAlert(hint.buttons["OK"])
        closeShareSheet("Nach der Meldung erscheint das Teilen-Blatt nicht")
        XCTAssertEqual(try Data(contentsOf: file), broken, "Die Datei ist nach dem Export nicht mehr unverändert")

        // Ein anderes Gerät schreibt die Handschrift neu: Bei der Rückkehr in die App erscheint sie, die Seite lässt sich wieder beschreiben.
        let points = (0..<12).map { index in
            PKStrokePoint(
                location: CGPoint(x: 100 + CGFloat(index) * 12, y: 200), timeOffset: Double(index) * 0.02,
                size: CGSize(width: 4, height: 4), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2
            )
        }
        let stroke = PKStroke(ink: PKInk(.pen, color: .black), path: PKStrokePath(controlPoints: points, creationDate: Date()))
        try PKDrawing(strokes: [stroke]).dataRepresentation().write(to: file, options: .atomic)
        leaveAndReturn()
        XCTAssertTrue(mark.waitForNonExistence(timeout: 40), "Die wieder lesbare Handschrift erscheint bei der Rückkehr nicht")
        XCTAssertFalse(hint.exists)
        if !isPhone {
            draw(on: canvas, (CGVector(dx: 0.3, dy: 0.6), CGVector(dx: 0.6, dy: 0.7)))
            XCTAssertTrue(waitUntil(timeout: 20) { self.storedStrokeCounts(in: folder).first == 2 }, "Der neue Strich steht nicht neben dem fremden in der Ablage: \(self.storedStrokeCounts(in: folder))")
        }
        leaveEditor()
        XCTAssertEqual(storedStrokeCounts(in: folder).first, isPhone ? 1 : 2)
    }
}
