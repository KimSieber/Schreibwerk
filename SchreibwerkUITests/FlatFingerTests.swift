//
//  FlatFingerTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 01.01.2027 (v0.7.1, SW-86)
//
//  Zweck: Oberflächentest zum Zoomen mit flach aufliegenden Fingern auf
//  Notizseite, Whiteboard und Mindmap. Am iPad setzen gespreizte Finger
//  mit 42 bis 73 Punkt Halbmesser auf – so groß wie eine Hand. Zwei solche
//  Finger sind trotzdem eine Geste; ein einzelner bewirkt nichts.
//
//  Der Simulator misst keine Auflagefläche. Der Test gibt sie deshalb über
//  den Schalter `-UITestFingerRadius` vor; er gilt nur für Berührungen auf
//  den Zeichenflächen, damit Knöpfe weiter auslösen. Die Gesten selbst
//  sind echt: Sie laufen durch die Sperre, auf die Rollen und Zoomen der
//  Fläche warten – das können die Einzeltests nicht prüfen.
//
//  Abgrenzung: Regeln im Einzelnen → TouchGuardTests (Kern) und
//  HandPairTests (App); Stift und echte Hand → Prüfliste für echte Geräte.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen, HandTests,
//  BoardTests, MindTests).
//

import XCTest

extension SchreibwerkUITests {
    /// Startet die App neu – wieder mit leerer Ablage – und gibt die Auflagefläche der Finger auf den Zeichenflächen vor.
    ///
    /// - Parameter radius: Halbmesser in Punkt, wie am Gerät gemessen.
    private func relaunch(fingerRadius radius: Int) {
        app.terminate()
        app.launchArguments.removeAll { $0 == "-UITestFingerRadius" || Int($0) != nil }
        app.launchArguments += ["-UITestFingerRadius", String(radius)]
        app.launch()
    }

    /// Zieht zwei Finger auseinander, bis das Blatt deutlich breiter ist.
    ///
    /// - Parameters:
    ///   - canvas: Zeichenfläche.
    ///   - sheet: Blatt.
    /// - Returns: Breite des Blatts danach.
    private func spread(on canvas: XCUIElement, sheet: XCUIElement) -> CGFloat {
        let before = sheet.frame.width
        for _ in 0..<4 where sheet.frame.width < before * 1.15 {
            canvas.pinch(withScale: 3, velocity: 3)
            Thread.sleep(forTimeInterval: 0.8)
        }
        return sheet.frame.width
    }

    /// SW-86: Zwei flach aufliegende Finger zoomen auf Notizseite, Whiteboard und Mindmap in beide Richtungen; ein
    /// einzelner flacher Finger rollt nicht.
    func testZoomWithFlatFingers() throws {
        if isPhone {
            throw XCTSkip("Der Handballenschutz gilt nur, wo der Stift schreibt: auf dem iPad")
        }
        if isPortraitRun {
            throw XCTSkip("XCUITest setzt die Finger zum Zusammenziehen an die Enden der kürzeren Seite; im Hochformat liegen dort die Leisten")
        }
        // Gegenprobe mit der Fingerkuppe: Ein einzelner Finger rollt das vergrößerte Blatt.
        var canvas = openNewNotebook("Kuppe")
        var sheet = element("editor.sheet")
        tap(app.buttons["tool.finger"])
        var fitted = sheet.frame.width
        XCTAssertGreaterThan(spread(on: canvas, sheet: sheet), fitted * 1.15, "Fingerkuppen: Aufziehen vergrößert das Blatt")
        var top = sheet.frame.minY
        pull(canvas, by: CGVector(dx: 0, dy: -160))
        XCTAssertLessThan(sheet.frame.minY, top - 40, "Fingerkuppe: Ein einzelner Finger rollt das Blatt")

        // Notizseite mit flachen Fingern.
        relaunch(fingerRadius: 52)
        canvas = openNewNotebook("Flach")
        sheet = element("editor.sheet")
        tap(app.buttons["tool.finger"])
        fitted = sheet.frame.width
        let grown = spread(on: canvas, sheet: sheet)
        print("SW-86 Notizseite: eingepasst \(fitted), aufgezogen \(grown)")
        XCTAssertGreaterThan(grown, fitted * 1.15, "Notizseite: Aufziehen mit flachen Fingern vergrößert das Blatt")
        top = sheet.frame.minY
        pull(canvas, by: CGVector(dx: 0, dy: -160))
        XCTAssertEqual(sheet.frame.minY, top, accuracy: 1, "Notizseite: Ein einzelner Kontakt mit großer Auflagefläche rollt nicht")
        for _ in 0..<4 where sheet.frame.width > grown - 10 {
            canvas.pinch(withScale: 0.6, velocity: -1.5)
            Thread.sleep(forTimeInterval: 0.8)
        }
        print("SW-86 Notizseite: zusammengezogen \(sheet.frame.width)")
        XCTAssertLessThan(sheet.frame.width, grown - 10, "Notizseite: Zusammenziehen mit flachen Fingern verkleinert das Blatt")

        // Whiteboard.
        relaunch(fingerRadius: 63)
        canvas = openNewBoard("Flach")
        tap(app.buttons["tool.finger"])
        assertBoardZooms(canvas, "Whiteboard")

        // Mindmap.
        relaunch(fingerRadius: 73)
        canvas = openNewMindmap("Flach")
        tap(app.buttons["tool.finger"])
        assertBoardZooms(canvas, "Mindmap")
    }

    /// Prüft, dass die Fläche mit zwei flachen Fingern kleiner und wieder größer wird.
    ///
    /// - Parameters:
    ///   - canvas: Fläche von Whiteboard oder Mindmap.
    ///   - name: Name für die Meldungen.
    private func assertBoardZooms(_ canvas: XCUIElement, _ name: String) {
        XCTAssertTrue(waitUntil { self.boardZoom() > 0 }, "\(name): Zoomanzeige fehlt")
        let start = boardZoom()
        var zooms = [start]
        for _ in 0..<2 {
            canvas.pinch(withScale: 0.6, velocity: -1)
            Thread.sleep(forTimeInterval: 0.8)
            zooms.append(boardZoom())
        }
        print("SW-86 \(name): \(zooms)")
        XCTAssertLessThan(zooms[1], start * 0.85, "\(name): Schon das erste Zusammenziehen mit flachen Fingern verkleinert: \(zooms)")
        XCTAssertLessThan(zooms[2], zooms[1], "\(name): \(zooms)")
        let small = zooms[2]
        canvas.pinch(withScale: 8, velocity: 3)
        XCTAssertTrue(waitUntil { self.boardZoom() > small + 3 }, "\(name): Aufziehen vergrößert wieder: \(boardZoom())")
    }
}
