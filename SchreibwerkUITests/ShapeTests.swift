//
//  ShapeTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 20.12.2026 (v0.4.3)
//  Geändert: 20.12.2026 (v0.5.1: Strichstärke und Deckkraft der Form je Stiftart)
//
//  Zweck: Oberflächentests zur Formenerkennung noch vor dem Abheben
//  (SW-44): Ruht der Finger am Ende eines Strichs, steht in der Ablage
//  genau die Form – der laufende Strich von PencilKit ist verworfen.
//  „Rückgängig“ bringt den Originalstrich zurück, ein zweites Mal nimmt
//  auch ihn. Dazu der einmalige Hinweis beim ersten Einschalten und der
//  Vergleich der Form mit echten Strichen je Stiftart (SW-48, SW-49).
//
//  Abhängigkeiten: XCTest, PencilKit (abgelegte Zeichnung lesen),
//  SchreibwerkUITests (Grundhilfen), DialogSupport, UndoTests, BoardTests.
//

import PencilKit
import XCTest

extension SchreibwerkUITests {
    /// Striche der ersten Seite einer Notiz in der Test-Ablage.
    ///
    /// - Parameter folder: Ordner der Notiz.
    /// - Returns: abgelegte Striche; leer ohne Zeichnung.
    func storedStrokes(in folder: URL) -> [PKStroke] {
        guard let noteData = try? Data(contentsOf: folder.appendingPathComponent("notiz.json")),
              let note = try? JSONSerialization.jsonObject(with: noteData) as? [String: Any],
              let page = (note["pageIDs"] as? [String])?.first,
              let data = try? Data(contentsOf: folder.appendingPathComponent("Seiten/\(page)/zeichnung.data")),
              let drawing = try? PKDrawing(data: data) else {
            return []
        }
        return drawing.strokes
    }

    /// Blatt und Schreibstreifen (SW-44): Der Strich wird beim Ruhen umgewandelt, solange der Finger noch aufliegt;
    /// dazu der einmalige Hinweis beim ersten Einschalten der Formenerkennung.
    ///
    /// Nur auf dem iPad; auf dem iPhone wird nicht geschrieben.
    func testShapeWhileHolding() throws {
        try XCTSkipIf(isPhone, "Stifteingabe gibt es nur auf dem iPad")
        let canvas = openNewNotebook("Formen")
        let folder = try XCTUnwrap(try noteFolders().first)
        let undo = app.buttons["editor.undo"]

        // Ein gewöhnlicher Strich zum Vergleich: So legt PencilKit einen Fingerstrich ab.
        draw(on: canvas, (CGVector(dx: 0.25, dy: 0.30), CGVector(dx: 0.55, dy: 0.33)))
        assertStoredStrokes(1, in: folder, "Ein Strich ohne Ruhen bleibt ein Strich")
        let plain = try XCTUnwrap(storedStrokes(in: folder).first)
        XCTAssertTrue(plain.path.allSatisfy { $0.force != 1 }, "Vergleichswert: Ein Fingerstrich von PencilKit hat keinen vollen Druck")

        draw(on: canvas, (CGVector(dx: 0.25, dy: 0.50), CGVector(dx: 0.65, dy: 0.56)), hold: 1.5)
        assertStoredStrokes(2, in: folder, "Nach dem Ruhen steht genau die Form in der Ablage – nicht zusätzlich der Strich von PencilKit")
        tap(undo)
        assertStoredStrokes(2, in: folder, "Einmal „Rückgängig“ bringt den Originalstrich zurück")
        // Der Originalstrich stammt aus den mitverfolgten Berührungen: Umgewandelt wurde also vor dem Abheben,
        // der laufende Strich von PencilKit ist verworfen.
        let original = try XCTUnwrap(storedStrokes(in: folder).last)
        XCTAssertTrue(original.path.count > 2 && original.path.allSatisfy { $0.force == 1 }, "Die Form entstand nicht vor dem Abheben")
        tap(undo)
        assertStoredStrokes(1, in: folder, "Ein zweites „Rückgängig“ nimmt auch den Originalstrich")
        draw(on: canvas, (CGVector(dx: 0.25, dy: 0.70), CGVector(dx: 0.55, dy: 0.73)))
        assertStoredStrokes(2, in: folder, "Danach schreibt der Stift wie gewohnt weiter; nichts kommt zurück")

        // Hinweis: nur beim ersten Einschalten, nimmt keine Berührung an, verschwindet von selbst.
        let hint = element("shape.hint")
        let shapes = app.buttons["tool.shapes"]
        XCTAssertFalse(hint.exists, "Ohne Einschalten kein Hinweis")
        tap(shapes)
        XCTAssertFalse(hint.waitForExistence(timeout: 1), "Beim Ausschalten erscheint kein Hinweis")
        draw(on: canvas, (CGVector(dx: 0.25, dy: 0.60), CGVector(dx: 0.65, dy: 0.63)), hold: 1.2)
        assertStoredStrokes(3, in: folder, "Ohne Formenerkennung bleibt der gehaltene Strich ein Strich")
        XCTAssertTrue(try XCTUnwrap(storedStrokes(in: folder).last).path.allSatisfy { $0.force != 1 }, "Ohne Formenerkennung wird nichts umgewandelt")
        tap(shapes)
        XCTAssertTrue(hint.waitForExistence(timeout: 3), "Der Hinweis zur Formenerkennung fehlt")
        XCTAssertEqual(hint.label, "Form zeichnen und den Stift am Ende kurz ruhen lassen")
        shot("60-Formenerkennung-Hinweis")
        // Ein Strich quer über den Hinweis: Er nimmt die Berührung nicht an, das Schreiben geht weiter.
        let across = hint.frame
        let origin = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: across.minX + 20, dy: across.midY))
            .press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: across.maxX - 20, dy: across.midY)))
        XCTAssertTrue(waitUntil(timeout: 12) { !hint.exists }, "Der Hinweis verschwindet nicht von selbst")
        assertStoredStrokes(4, in: folder, "Über dem Hinweis wird weitergeschrieben (Hinweis bei \(across), Fläche \(canvas.frame))")
        tap(shapes)
        tap(shapes)
        XCTAssertFalse(hint.waitForExistence(timeout: 2), "Der Hinweis erscheint auf diesem Gerät nur einmal")

        // Schreibstreifen der Lupe: dieselbe Regel, dieselbe Rückgängig-Folge.
        tap(app.buttons["editor.lens"])
        let strip = element("lens.strip")
        XCTAssertTrue(strip.waitForExistence(timeout: 8), "Schreibstreifen fehlt")
        draw(on: strip, (CGVector(dx: 0.30, dy: 0.40), CGVector(dx: 0.60, dy: 0.46)), hold: 1.5)
        assertStoredStrokes(5, in: folder, "Im Streifen steht nach dem Ruhen genau die Form in der Ablage")
        tap(undo)
        assertStoredStrokes(5, in: folder, "Einmal „Rückgängig“ bringt den Originalstrich aus dem Streifen zurück")
        let fromStrip = try XCTUnwrap(storedStrokes(in: folder).last)
        XCTAssertTrue(fromStrip.path.count > 2 && fromStrip.path.allSatisfy { $0.force == 1 }, "Im Streifen entstand die Form nicht vor dem Abheben")
        tap(undo)
        assertStoredStrokes(4, in: folder, "Ein zweites „Rückgängig“ nimmt auch ihn")
        draw(on: strip, (CGVector(dx: 0.30, dy: 0.70), CGVector(dx: 0.40, dy: 0.75)))
        assertStoredStrokes(5, in: folder, "Im Streifen wird danach wie gewohnt weitergeschrieben; nichts kommt zurück")
    }

    /// Zentralwerte von Größe und Deckkraft der Punkte eines Strichs.
    ///
    /// - Parameter stroke: Strich.
    /// - Returns: Größe (Breite) und Deckkraft.
    func measure(of stroke: PKStroke) -> (size: CGFloat, opacity: CGFloat) {
        let sizes = stroke.path.map(\.size.width).sorted(), opacities = stroke.path.map(\.opacity).sorted()
        guard !sizes.isEmpty else {
            return (0, 0)
        }
        return (sizes[sizes.count / 2], opacities[opacities.count / 2])
    }

    /// Zieht eine Linie und wartet, bis sie in der Ablage steht; kommt nichts an, wird einmal neu gezogen.
    ///
    /// - Parameters:
    ///   - canvas: Zeichenfläche.
    ///   - row: Zeile der Linie; jede bekommt ihre eigene Höhe.
    ///   - hold: Sekunden, die der Finger am Ende ruht.
    ///   - count: Zahl der Striche, die danach in der Ablage stehen.
    ///   - folder: Ordner der Notiz.
    /// - Returns: der zuletzt abgelegte Strich.
    func drawRow(on canvas: XCUIElement, row: Int, hold: TimeInterval, count: Int, in folder: URL) -> PKStroke? {
        let y = 0.24 + CGFloat(row) * 0.012
        for _ in 0..<2 {
            draw(on: canvas, (CGVector(dx: 0.22, dy: y), CGVector(dx: 0.62, dy: y + 0.004)), hold: hold)
            if waitUntil(timeout: 6, { self.storedStrokes(in: folder).count == count }) {
                break
            }
        }
        let strokes = storedStrokes(in: folder)
        return strokes.count == count ? strokes.last : nil
    }

    /// Strichstärke und Deckkraft der Form (SW-48, SW-49): Für jede Stiftart, in geringster und größter Stärke, wird eine
    /// Form mit einem echten Strich von PencilKit verglichen. Die erste Form eines Stifts entsteht ohne echten Strich
    /// (Umrechnung aus Messwerten) und muss sichtbar und nah am echten Strich sein; nach einem echten Strich muss die
    /// Form genau sein Maß haben. Eine unsichtbar dünne oder deutlich dickere Form lässt den Test scheitern.
    ///
    /// Nur auf dem iPad; auf dem iPhone wird nicht geschrieben.
    func testShapeStrokeMeasure() throws {
        try XCTSkipIf(isPhone, "Stifteingabe gibt es nur auf dem iPad")
        let canvas = openNewNotebook("Stärken")
        let folder = try XCTUnwrap(try noteFolders().first)
        let outside = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.95))
        let kinds = ["Füller", "Fineliner", "Kugelschreiber", "Bleistift", "Buntstift", "Aquarell", "Textmarker", "Kalligrafiefeder"]
        var row = 0, count = 0
        var report: [String] = []
        // Alle Stifte werden geprüft, auch wenn einer abweicht: Die Meldungen nennen dann jeden.
        continueAfterFailure = true
        for kind in kinds {
            for position in [CGFloat(0), 1] {
                tap(app.buttons["pen.0"])
                XCTAssertTrue(element("pen.editor.kind").waitForExistence(timeout: 8), "Fenster des Stifts fehlt")
                if app.buttons["pen.0"].label != kind {
                    choosePickerValue(kind, in: "pen.editor.kind")
                    XCTAssertTrue(waitForLabel(kind, of: app.buttons["pen.0"]), "Die Stiftart gilt nicht: \(kind)")
                }
                app.sliders["pen.editor.width"].adjust(toNormalizedSliderPosition: position)
                outside.tap()
                XCTAssertTrue(element("pen.editor.kind").waitForNonExistence(timeout: 8))
                Thread.sleep(forTimeInterval: 0.6)
                let name = "\(kind), Stärke \(Int(position))"

                // Erste Form dieses Stifts: noch kein echter Strich, es gilt die Umrechnung aus Messwerten.
                count += 1
                let first = try XCTUnwrap(drawRow(on: canvas, row: row, hold: 1.3, count: count, in: folder), "\(name): keine Form in der Ablage")
                XCTAssertTrue(first.path.allSatisfy { $0.force == 1 }, "\(name): Die gehaltene Linie wurde nicht zur Form")
                // Echter Strich von PencilKit.
                count += 1
                let real = try XCTUnwrap(drawRow(on: canvas, row: row + 1, hold: 0, count: count, in: folder), "\(name): kein Strich in der Ablage")
                XCTAssertTrue(real.path.allSatisfy { $0.force != 1 }, "\(name): Vergleichsstrich ist kein Strich von PencilKit")
                // Zweite Form: Jetzt gilt das Maß des echten Strichs.
                count += 1
                let second = try XCTUnwrap(drawRow(on: canvas, row: row + 2, hold: 1.3, count: count, in: folder), "\(name): keine zweite Form in der Ablage")
                XCTAssertTrue(second.path.allSatisfy { $0.force == 1 }, "\(name): Die zweite gehaltene Linie wurde nicht zur Form")
                row += 3

                let estimated = measure(of: first), drawn = measure(of: real), learned = measure(of: second)
                report.append("\(name): echt \(drawn), erste Form \(estimated), zweite Form \(learned)")
                XCTAssertGreaterThanOrEqual(estimated.size, 1.5, "\(name): Die erste Form ist unsichtbar dünn")
                XCTAssertEqual(estimated.size, drawn.size, accuracy: max(0.3 * drawn.size, 0.8), "\(name): Die erste Form weicht in der Stärke vom echten Strich ab")
                XCTAssertEqual(estimated.opacity, drawn.opacity, accuracy: 0.05, "\(name): Die erste Form weicht in der Deckkraft ab")
                XCTAssertEqual(learned.size, max(drawn.size, 1), accuracy: 0.02, "\(name): Die Form hat nicht die Stärke des echten Strichs")
                XCTAssertEqual(learned.opacity, drawn.opacity, accuracy: 0.01, "\(name): Die Form hat nicht die Deckkraft des echten Strichs")
            }
        }
        print("Strichmaße:\n" + report.joined(separator: "\n"))
        shot("62-Formen-Strichstaerke")
    }

    /// Whiteboard (SW-44): dieselbe Regel auf der Fläche, mit ihrer eigenen Rückgängig-Folge.
    ///
    /// Nur auf dem iPad; auf dem iPhone wird nicht geschrieben.
    func testShapeOnBoard() throws {
        try XCTSkipIf(isPhone, "Stifteingabe gibt es nur auf dem iPad")
        let canvas = openNewBoard("Formtafel")
        let folder = try boardFolder()
        let undo = app.buttons["editor.undo"]
        draw(on: canvas, (CGVector(dx: 0.30, dy: 0.40), CGVector(dx: 0.60, dy: 0.44)), hold: 1.5)
        assertBoardStrokes(1, in: folder, "Nach dem Ruhen steht genau die Form in der Ablage")
        tap(undo)
        assertBoardStrokes(1, in: folder, "Einmal „Rückgängig“ bringt den Originalstrich zurück")
        XCTAssertTrue(undo.isEnabled, "Der Originalstrich ist ein eigener Schritt")
        tap(undo)
        assertBoardStrokes(0, in: folder, "Ein zweites „Rückgängig“ nimmt auch den Originalstrich")
        draw(on: canvas, (CGVector(dx: 0.30, dy: 0.60), CGVector(dx: 0.50, dy: 0.63)))
        assertBoardStrokes(1, in: folder, "Danach wird wie gewohnt weitergeschrieben; nichts kommt zurück")
    }

    /// Lupenfenster (SW-46): Der Finger fasst das Fenster im Inneren, wenn er nicht zeichnet; zeichnet er, schreibt er dort.
    /// Größe ändern am Griff und Rollen des Blatts außerhalb des Fensters bleiben.
    ///
    /// Nur auf dem iPad; auf dem iPhone gibt es die Lupe nicht.
    func testLensInterior() throws {
        try XCTSkipIf(isPhone, "Die Lupenleiste gibt es nur auf dem iPad")
        _ = openNewNotebook("Fenster")
        let folder = try XCTUnwrap(try noteFolders().first)
        tap(app.buttons["editor.lens"])
        let frame = element("lens.frame")
        XCTAssertTrue(frame.waitForExistence(timeout: 8), "Rahmen fehlt")
        // Zuerst am Griff verkleinern, damit das Fenster nach allen Seiten Platz hat.
        let startWidth = frame.frame.width
        let handle = frame.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1)).withOffset(CGVector(dx: -6, dy: -6))
        handle.press(forDuration: 0.2, thenDragTo: handle.withOffset(CGVector(dx: -startWidth / 2, dy: -30)))
        XCTAssertTrue(waitUntil { frame.frame.width < startWidth * 0.6 }, "Rahmen wurde nicht kleiner")
        let inside = frame.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))

        // „Mit dem Finger zeichnen“ ist an: Im Inneren schreibt der Finger, das Fenster bleibt stehen.
        var before = frame.frame
        inside.press(forDuration: 0.1, thenDragTo: inside.withOffset(CGVector(dx: 60, dy: 30)))
        assertStoredStrokes(1, in: folder, "Mit eingeschaltetem Fingerzeichnen schreibt der Finger im Fenster")
        XCTAssertEqual(frame.frame.minX, before.minX, accuracy: 2, "Das Fenster darf sich nicht verschieben, wenn der Finger zeichnet")
        XCTAssertEqual(frame.frame.minY, before.minY, accuracy: 2)

        // Aus: Der Finger fasst das Fenster im Inneren und verschiebt es; es entsteht kein Strich.
        tap(app.buttons["tool.finger"])
        before = frame.frame
        let grip = frame.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        grip.press(forDuration: 0.1, thenDragTo: grip.withOffset(CGVector(dx: 120, dy: 90)), withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(
            waitUntil { frame.frame.minX > before.minX + 80 && frame.frame.minY > before.minY + 50 },
            "Das Fenster folgt dem Finger im Inneren nicht: \(before) → \(frame.frame)"
        )
        XCTAssertEqual(frame.frame.width, before.width, accuracy: 2, "Im Inneren wird verschoben, nicht die Größe geändert")
        shot("61-Lupenfenster-verschoben")

        // Am Griff ändert sich weiter die Größe – auch wenn der Finger nicht zeichnet.
        let width = frame.frame.width
        let corner = frame.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1)).withOffset(CGVector(dx: -6, dy: -6))
        corner.press(forDuration: 0.2, thenDragTo: corner.withOffset(CGVector(dx: width / 3, dy: 20)))
        XCTAssertTrue(waitUntil { frame.frame.width > width * 1.15 }, "Am Griff ändert sich die Größe nicht mehr: \(width) → \(frame.frame.width)")

        // Außerhalb des Fensters rollt der Finger das Blatt wie bisher: Das Fenster wandert mit dem Blatt.
        let placed = frame.frame
        let origin = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
        // Stelle neben dem Fenster: darunter, wenn bis zum Schreibstreifen Platz ist, sonst darüber.
        let stripTop = element("lens.strip").frame.minY
        let outsideY = stripTop - placed.maxY > 140 ? (placed.maxY + stripTop) / 2 + 30 : placed.minY - 50
        let outside = origin.withOffset(CGVector(dx: placed.midX, dy: outsideY))
        outside.press(forDuration: 0.1, thenDragTo: outside.withOffset(CGVector(dx: 0, dy: -100)), withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertTrue(waitUntil { frame.frame.minY < placed.minY - 40 }, "Außerhalb des Fensters rollt das Blatt nicht mehr: \(placed) → \(frame.frame), Streifen ab \(stripTop)")
        XCTAssertEqual(frame.frame.minX, placed.minX, accuracy: 3)
        assertStoredStrokes(1, in: folder, "Beim Verschieben und Rollen entsteht kein Strich")
    }
}
