//
//  SymbolInkTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.2, SW-63)
//
//  Zweck: Oberflächentest zu eingefügten Symbolen: Für alle acht Stiftarten
//  in geringster und größter Stärke ist das Symbol auf Blatt und Whiteboard
//  im Bild des Bildschirms zu sehen und liegt in Stärke und Deckkraft am
//  echten Strich von PencilKit.
//
//  Abhängigkeiten: XCTest, PencilKit (abgelegte Zeichnung lesen),
//  SchreibwerkUITests (Grundhilfen), DialogSupport, SketchTests, ShapeTests,
//  UndoTests, BoardTests.
//

import PencilKit
import XCTest

extension SchreibwerkUITests {
    /// Striche eines Whiteboards in der Test-Ablage, über alle Kacheln.
    ///
    /// - Parameter folder: Ordner der Fläche.
    /// - Returns: abgelegte Striche, nach Entstehungszeit geordnet.
    func storedBoardInk(in folder: URL) -> [PKStroke] {
        let tiles = folder.appendingPathComponent("Kacheln", isDirectory: true)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: tiles.path)) ?? []
        let strokes = names.flatMap { name -> [PKStroke] in
            let file = tiles.appendingPathComponent(name).appendingPathComponent("zeichnung.data")
            guard let data = try? Data(contentsOf: file), let drawing = try? PKDrawing(data: data) else {
                return []
            }
            return drawing.strokes
        }
        return strokes.sorted { $0.path.creationDate < $1.path.creationDate }
    }

    /// Helligkeit der Bildpunkte eines Bildschirmausschnitts.
    ///
    /// - Parameter frame: Ausschnitt in Punkt des Bildschirms.
    /// - Returns: Grauwerte von 0 bis 255, ein Wert je Punkt.
    func brightness(in frame: CGRect) -> [UInt8] {
        let shot = app.windows.firstMatch.screenshot().image
        let width = Int(frame.width), height = Int(frame.height)
        guard width > 0, height > 0 else {
            return []
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let part = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { _ in
            shot.draw(at: CGPoint(x: -frame.minX, y: -frame.minY))
        }
        var pixels = [UInt8](repeating: 255, count: width * height)
        guard let picture = part.cgImage, let context = CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else {
            return []
        }
        context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
        return pixels
    }

    /// Prüft für alle Stiftarten in geringster und größter Stärke, dass ein Symbol zu sehen ist und zum echten Strich passt.
    ///
    /// - Parameters:
    ///   - canvas: Zeichenfläche.
    ///   - spot: Ort des Symbols als Anteil der Fläche.
    ///   - stored: liest die abgelegten Striche in der Reihenfolge ihres Entstehens.
    private func checkSymbolInk(on canvas: XCUIElement, at spot: CGVector, stored: () -> [PKStroke]) throws {
        let undo = app.buttons["editor.undo"]
        let outside = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.9))
        let side: CGFloat = 60
        let center = canvas.coordinate(withNormalizedOffset: spot).screenPoint
        // Das Symbol ist ein schräger Strich durch die Mitte. Der Ausschnitt liegt ganz im Rahmen des Symbols, ohne die Griffe an den Ecken.
        let window = CGRect(x: center.x - side, y: center.y - side, width: 2 * side, height: 2 * side)
        let kinds = ["Füller", "Fineliner", "Kugelschreiber", "Bleistift", "Buntstift", "Aquarell", "Textmarker", "Kalligrafiefeder"]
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

                let empty = brightness(in: window)
                insertSymbol("schraege", at: spot)
                XCTAssertTrue(waitUntil(timeout: 10) { !stored().isEmpty }, "\(name): Das Symbol liegt nicht in der Ablage")
                Thread.sleep(forTimeInterval: 0.4)
                let filled = brightness(in: window)
                let changed = zip(empty, filled).filter { Int($0) - Int($1) > 8 }.count
                XCTAssertGreaterThan(changed, 60, "\(name): Das Symbol ist auf dem Bildschirm nicht zu sehen")
                if kind == "Fineliner" {
                    shot("100-Symbol-\(kind)-\(Int(position))")
                }
                let symbol = try XCTUnwrap(stored().last, "\(name): kein Strich in der Ablage")
                let count = stored().count

                // Echter Strich von PencilKit zum Vergleich, unterhalb des Rahmens und seiner Griffe.
                draw(on: canvas, (CGVector(dx: spot.dx - 0.15, dy: spot.dy + 0.33), CGVector(dx: spot.dx + 0.15, dy: spot.dy + 0.34)))
                XCTAssertTrue(waitUntil(timeout: 10) { stored().count == count + 1 }, "\(name): kein Vergleichsstrich in der Ablage")
                let real = try XCTUnwrap(stored().last)
                XCTAssertTrue(real.path.allSatisfy { $0.force != 1 }, "\(name): Der Vergleichsstrich ist kein Strich von PencilKit")
                let built = measure(of: symbol), drawn = measure(of: real)
                XCTAssertEqual(built.size, drawn.size, accuracy: max(0.3 * drawn.size, 0.8), "\(name): Das Symbol weicht in der Stärke vom echten Strich ab")
                XCTAssertEqual(built.opacity, drawn.opacity, accuracy: 0.05, "\(name): Das Symbol weicht in der Deckkraft ab")
                XCTAssertEqual(undoAll(), 2, "\(name): Symbol und Strich sind je ein Schritt")
                XCTAssertTrue(waitUntil(timeout: 10) { stored().isEmpty }, "\(name): Die Fläche ist nicht wieder leer")
            }
        }
        XCTAssertFalse(undo.isEnabled)
    }

    /// Symbol auf dem Blatt (SW-63): alle Stiftarten, geringste und größte Stärke.
    ///
    /// Nur auf dem iPad; auf dem iPhone gibt es keine Stiftleiste.
    func testSymbolInkOnSheet() throws {
        try XCTSkipIf(isPhone, "Die Stiftleiste gibt es nur auf dem iPad")
        let canvas = openNewNotebook("Symbolstärken")
        let folder = try XCTUnwrap(try noteFolders().first)
        try checkSymbolInk(on: canvas, at: CGVector(dx: 0.4, dy: 0.45)) { self.storedStrokes(in: folder) }
    }

    /// Symbol auf dem Whiteboard (SW-63): alle Stiftarten, geringste und größte Stärke.
    ///
    /// Nur auf dem iPad; auf dem iPhone gibt es keine Stiftleiste.
    func testSymbolInkOnBoard() throws {
        try XCTSkipIf(isPhone, "Die Stiftleiste gibt es nur auf dem iPad")
        let canvas = openNewBoard("Symbolstärken", background: "Blanko")
        let folder = try boardFolder()
        try checkSymbolInk(on: canvas, at: CGVector(dx: 0.4, dy: 0.45)) { self.storedBoardInk(in: folder) }
    }
}
