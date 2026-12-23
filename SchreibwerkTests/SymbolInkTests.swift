//
//  SymbolInkTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.2, SW-63)
//
//  Zweck: Eingefügte Symbole sind zu sehen: Für jede Stiftart in geringster
//  und größter Stärke wird ein Symbol mit der Zeichnung von PencilKit
//  gemalt und mit denselben Linien im Maß eines echten Strichs verglichen.
//  Vor 0.5.2 bekam ein Symbol die Breite des Werkzeugs – beim Fineliner in
//  geringer Stärke war es unsichtbar.
//
//  Abhängigkeiten: Testing, PencilKit, SchreibwerkKern, Schreibwerk.
//

import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

/// Tests zur Sichtbarkeit eingefügter Symbole.
@Suite("Symbole im Maß echter Striche", .serialized)
struct SymbolInkTests {
    /// Gemalte Menge eines Bildausschnitts: Summe der Abweichung von Weiß über alle Bildpunkte, 1 je ganz schwarzem Punkt.
    ///
    /// - Parameters:
    ///   - drawing: Zeichnung.
    ///   - rect: Ausschnitt in den Koordinaten der Zeichnung.
    /// - Returns: gemalte Menge in Bildpunkten.
    static func inkAmount(of drawing: PKDrawing, in rect: CGRect) -> Double {
        var image = UIImage()
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = drawing.image(from: rect, scale: 2)
        }
        let width = Int(rect.width * 2), height = Int(rect.height * 2)
        var pixels = [UInt8](repeating: 255, count: width * height)
        guard let context = CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ), let picture = image.cgImage else {
            return 0
        }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
        return pixels.reduce(0) { $0 + Double(255 - Int($1)) / 255 }
    }

    /// Stift einer Art in einer Stärke, schwarz.
    ///
    /// - Parameters:
    ///   - kind: Stiftart.
    ///   - width: Stärke von 0 bis 1.
    /// - Returns: Stift.
    static func pen(_ kind: PenKind, width: Double) -> PenPreset {
        var pen = ToolboxState.standard().selectedPen
        pen.kind = kind
        pen.width = width
        pen.colorHex = "#000000"
        return pen
    }

    @Test("Jede Stiftart, geringste und größte Stärke: Das Symbol ist zu sehen und so stark wie ein echter Strich", arguments: PenKind.allCases, [0.0, 1.0])
    func visible(kind: PenKind, width: Double) throws {
        let house = try #require(SketchResources.catalog.templates.first { $0.id == "haus" })
        let rect = CGRect(x: 40, y: 40, width: SketchInk.symbolSide, height: SketchInk.symbolSide)
        let pen = Self.pen(kind, width: width)
        let defaults = try #require(UserDefaults(suiteName: "SymbolInkTests"))
        defaults.removePersistentDomain(forName: "SymbolInkTests")
        let symbol = SketchInk.strokes(of: house, in: rect, pen: pen, defaults: defaults)
        let tool = InkMapping.inkingTool(for: pen)
        let measure = InkGauge.estimate(inkType: tool.inkType, width: tool.width)
        let reference = symbol.map { stroke in
            ShapeHoldController.stroke(through: stroke.path.map { ($0.location, $0.timeOffset) }, tool: tool, measure: measure)
        }
        let area = rect.insetBy(dx: -30, dy: -30)
        let drawn = Self.inkAmount(of: PKDrawing(strokes: symbol), in: area)
        let expected = Self.inkAmount(of: PKDrawing(strokes: reference), in: area)
        #expect(expected > 100, "Vergleichswert: Auch der echte Strich muss zu sehen sein")
        #expect(abs(drawn - expected) < 0.1 * expected, "\(kind) \(width): Symbol \(drawn), echter Strich \(expected)")
    }

    @Test("Ist das Maß eines Stifts gemessen, gilt es auch für Symbole")
    func learned() throws {
        let defaults = try #require(UserDefaults(suiteName: "SymbolInkTests"))
        defaults.removePersistentDomain(forName: "SymbolInkTests")
        let pen = Self.pen(.ballpoint, width: 0.5)
        let real = Support.stroke([CGPoint(x: 0, y: 0), CGPoint(x: 50, y: 0)])
        InkGauge.learn(real, tool: InkMapping.inkingTool(for: pen), defaults: defaults)
        let stroke = SketchInk.stroke(through: [CGPoint(x: 1, y: 2), CGPoint(x: 30, y: 40)], pen: pen, defaults: defaults)
        #expect(abs((stroke.path.first?.size.width ?? 0) - 3) < 0.05)
    }
}
