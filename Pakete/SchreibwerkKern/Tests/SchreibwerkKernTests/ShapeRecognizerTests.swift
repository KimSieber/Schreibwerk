//
//  ShapeRecognizerTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Prüft die Formenerkennung mit leicht verwackelten Strichen und
//  die Punktfolgen der sauberen Formen.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Formenerkennung")
struct ShapeRecognizerTests {
    /// Belegt einen Linienzug dicht mit Punkten und verwackelt ihn leicht und wiederholbar.
    private func sketch(_ corners: [CGPoint], wobble: CGFloat = 1.5) -> [CGPoint] {
        var result: [CGPoint] = []
        var index = 0
        for (start, end) in zip(corners, corners.dropFirst()) {
            let steps = max(Int(hypot(end.x - start.x, end.y - start.y) / 5), 1)
            for step in 0..<steps {
                let position = CGFloat(step) / CGFloat(steps)
                let offset = wobble * CGFloat(sin(Double(index) * 1.7))
                result.append(CGPoint(
                    x: start.x + (end.x - start.x) * position + offset,
                    y: start.y + (end.y - start.y) * position - offset
                ))
                index += 1
            }
        }
        result.append(corners[corners.count - 1])
        return result
    }

    /// Punkte auf einer Ellipse, leicht verwackelt.
    private func ellipse(_ rect: CGRect, start: Double = 0.4) -> [CGPoint] {
        (0...70).map { step in
            let angle = start + 2 * Double.pi * Double(step) / 70 * 0.99
            let wobble = 1 + 0.03 * sin(Double(step) * 0.9)
            return CGPoint(
                x: rect.midX + rect.width / 2 * CGFloat(cos(angle) * wobble),
                y: rect.midY + rect.height / 2 * CGFloat(sin(angle) * wobble)
            )
        }
    }

    @Test("Zu kurze und leere Striche ergeben keine Form")
    func tooShort() {
        #expect(ShapeRecognizer.recognize([]) == nil)
        #expect(ShapeRecognizer.recognize([CGPoint(x: 1, y: 1)]) == nil)
        #expect(ShapeRecognizer.recognize([CGPoint(x: 1, y: 1), CGPoint(x: 1, y: 1)]) == nil)
        #expect(ShapeRecognizer.recognize([.zero, CGPoint(x: 10, y: 0)]) == nil)
    }

    @Test("Linie")
    func line() {
        let points = sketch([CGPoint(x: 10, y: 10), CGPoint(x: 210, y: 60)])
        #expect(ShapeRecognizer.recognize(points) == .line(from: points[0], to: CGPoint(x: 210, y: 60)))
    }

    @Test("Bogen und Zickzack bleiben, wie sie sind")
    func noShape() {
        let arc = (0...40).map { step -> CGPoint in
            let angle = Double.pi * Double(step) / 40
            return CGPoint(x: 100 + 80 * cos(angle), y: 100 - 80 * sin(angle))
        }
        #expect(ShapeRecognizer.recognize(arc) == nil)
        let zigzag = sketch([CGPoint(x: 0, y: 0), CGPoint(x: 40, y: 60), CGPoint(x: 80, y: 0), CGPoint(x: 120, y: 60)])
        #expect(ShapeRecognizer.recognize(zigzag) == nil)
    }

    @Test("Pfeil")
    func arrow() {
        let start = CGPoint(x: 20, y: 100), tip = CGPoint(x: 220, y: 100)
        let points = sketch([start, tip, CGPoint(x: 190, y: 80), tip, CGPoint(x: 190, y: 120)], wobble: 0.6)
        guard case .arrow(let from, let to) = ShapeRecognizer.recognize(points) else {
            Issue.record("kein Pfeil erkannt")
            return
        }
        #expect(hypot(from.x - start.x, from.y - start.y) < 5)
        #expect(hypot(to.x - tip.x, to.y - tip.y) < 8)
    }

    @Test("Pfeilähnliche Striche mit falschen Maßen sind kein Pfeil")
    func notArrows() {
        let start = CGPoint(x: 20, y: 100), tip = CGPoint(x: 220, y: 100)
        let sameSide = sketch([start, tip, CGPoint(x: 190, y: 80), tip, CGPoint(x: 185, y: 75)], wobble: 0)
        #expect(ShapeRecognizer.recognize(sameSide) == nil)
        let longBarbs = sketch([start, tip, CGPoint(x: 60, y: 20), tip, CGPoint(x: 60, y: 180)], wobble: 0)
        #expect(ShapeRecognizer.recognize(longBarbs) == nil)
        let farBack = sketch([start, tip, CGPoint(x: 190, y: 80), CGPoint(x: 150, y: 100), CGPoint(x: 120, y: 120)], wobble: 0)
        #expect(ShapeRecognizer.recognize(farBack) == nil)
        let steep = sketch([start, tip, CGPoint(x: 222, y: 60), tip, CGPoint(x: 222, y: 140)], wobble: 0)
        #expect(ShapeRecognizer.recognize(steep) == nil)
    }

    @Test("Rechteck, auch wenn der Strich mitten auf einer Kante beginnt")
    func rectangle() {
        let corners = [CGPoint(x: 50, y: 50), CGPoint(x: 250, y: 50), CGPoint(x: 250, y: 170), CGPoint(x: 50, y: 170), CGPoint(x: 50, y: 50)]
        guard case .rectangle(let rect) = ShapeRecognizer.recognize(sketch(corners)) else {
            Issue.record("kein Rechteck erkannt")
            return
        }
        #expect(abs(rect.width - 200) < 8)
        #expect(abs(rect.height - 120) < 8)
        let midEdge = [CGPoint(x: 150, y: 50), CGPoint(x: 250, y: 50), CGPoint(x: 250, y: 170), CGPoint(x: 50, y: 170), CGPoint(x: 50, y: 50), CGPoint(x: 148, y: 50)]
        guard case .rectangle = ShapeRecognizer.recognize(sketch(midEdge)) else {
            Issue.record("Rechteck mit Beginn auf der Kante nicht erkannt")
            return
        }
    }

    @Test("Schiefes Viereck wird nicht zum Rechteck")
    func slantedQuadrilateral() {
        let diamond = [CGPoint(x: 150, y: 20), CGPoint(x: 280, y: 110), CGPoint(x: 150, y: 200), CGPoint(x: 20, y: 110), CGPoint(x: 150, y: 20)]
        #expect(ShapeRecognizer.recognize(sketch(diamond)) == nil)
        let trapezoid = [CGPoint(x: 20, y: 20), CGPoint(x: 300, y: 20), CGPoint(x: 200, y: 120), CGPoint(x: 120, y: 120), CGPoint(x: 20, y: 20)]
        #expect(ShapeRecognizer.recognize(sketch(trapezoid)) == nil)
    }

    @Test("Dreieck")
    func triangle() {
        let corners = [CGPoint(x: 100, y: 20), CGPoint(x: 220, y: 200), CGPoint(x: 20, y: 180), CGPoint(x: 100, y: 20)]
        guard case .triangle(let first, let second, let third) = ShapeRecognizer.recognize(sketch(corners)) else {
            Issue.record("kein Dreieck erkannt")
            return
        }
        let found = [first, second, third]
        for corner in corners.dropLast() {
            #expect(found.contains { hypot($0.x - corner.x, $0.y - corner.y) < 10 })
        }
    }

    @Test("Kreis und Ellipse")
    func ellipses() {
        guard case .ellipse(let circle) = ShapeRecognizer.recognize(ellipse(CGRect(x: 40, y: 40, width: 160, height: 150))) else {
            Issue.record("kein Kreis erkannt")
            return
        }
        #expect(abs(circle.width - circle.height) < 0.001)
        guard case .ellipse(let oval) = ShapeRecognizer.recognize(ellipse(CGRect(x: 40, y: 40, width: 300, height: 120))) else {
            Issue.record("keine Ellipse erkannt")
            return
        }
        #expect(oval.width > oval.height * 2)
    }

    @Test("Geschlossene Kritzelei ist keine Form")
    func closedScribble() {
        let star = (0...10).map { step -> CGPoint in
            let angle = 2 * Double.pi * Double(step) / 10
            let radius: Double = step % 2 == 0 ? 100 : 35
            return CGPoint(x: 150 + radius * cos(angle), y: 150 + radius * sin(angle))
        }
        #expect(ShapeRecognizer.recognize(sketch(star, wobble: 0)) == nil)
    }

    @Test("Geometrie: Abstände, Winkel, Vereinfachung")
    func geometry() {
        #expect(ShapeRecognizer.distanceToLine(CGPoint(x: 5, y: 5), .zero, .zero) == hypot(5, 5))
        #expect(ShapeRecognizer.distanceToLine(CGPoint(x: 5, y: 5), .zero, CGPoint(x: 10, y: 0)) == 5)
        #expect(ShapeRecognizer.distanceToSegment(CGPoint(x: 15, y: 0), .zero, CGPoint(x: 10, y: 0)) == 5)
        #expect(ShapeRecognizer.distanceToSegment(CGPoint(x: 3, y: 4), .zero, .zero) == 5)
        #expect(ShapeRecognizer.angle(from: .zero, to: .zero, and: CGPoint(x: 1, y: 0)) == 0)
        #expect(abs(ShapeRecognizer.angle(from: .zero, to: CGPoint(x: 1, y: 0), and: CGPoint(x: 0, y: 1)) - .pi / 2) < 0.0001)
        #expect(ShapeRecognizer.simplify([.zero, CGPoint(x: 5, y: 0.1), CGPoint(x: 10, y: 0)], tolerance: 1) == [.zero, CGPoint(x: 10, y: 0)])
        #expect(ShapeRecognizer.simplify([.zero, CGPoint(x: 5, y: 0)], tolerance: 1).count == 2)
        #expect(ShapeRecognizer.withoutRepeats([.zero, .zero, CGPoint(x: 1, y: 1), .zero]).count == 3)
        #expect(ShapeRecognizer.boundingBox([CGPoint(x: 1, y: 2), CGPoint(x: 5, y: 9)]) == CGRect(x: 1, y: 2, width: 4, height: 7))
        #expect(ShapeRecognizer.isAxisAlignedRectangle([.zero, CGPoint(x: 10, y: 0), CGPoint(x: 10, y: 5), CGPoint(x: 0, y: 5)]))
    }

    @Test("Saubere Formen als Punktfolgen")
    func outlines() {
        let line = ShapeGeometry.outline(.line(from: .zero, to: CGPoint(x: 40, y: 0)))
        #expect(line.count == 1)
        #expect(line[0].first == .zero)
        #expect(line[0].last == CGPoint(x: 40, y: 0))
        #expect(line[0].count == 3 + 9 + 3)
        #expect(ShapeGeometry.outline(.line(from: .zero, to: CGPoint(x: 2, y: 0)))[0].count == 6)

        let arrow = ShapeGeometry.outline(.arrow(from: .zero, to: CGPoint(x: 100, y: 0)))
        #expect(arrow.count == 2)
        #expect(arrow[1].first?.x ?? 0 < 100)
        #expect((arrow[1].first?.y ?? 0) * (arrow[1].last?.y ?? 0) < 0)

        let rect = ShapeGeometry.outline(.rectangle(CGRect(x: 0, y: 0, width: 40, height: 20)))
        #expect(rect.count == 1)
        #expect(rect[0].first == rect[0].last)
        #expect(rect[0].filter { $0 == CGPoint(x: 40, y: 20) }.count == 3)

        let triangle = ShapeGeometry.outline(.triangle(.zero, CGPoint(x: 40, y: 0), CGPoint(x: 20, y: 30)))
        #expect(triangle[0].first == triangle[0].last)

        let circle = ShapeGeometry.outline(.ellipse(CGRect(x: 0, y: 0, width: 100, height: 100)))[0]
        #expect(circle.count > 24)
        #expect(hypot((circle.first?.x ?? 0) - (circle.last?.x ?? 0), (circle.first?.y ?? 0) - (circle.last?.y ?? 0)) < 0.001)
        #expect(circle.allSatisfy { abs(hypot($0.x - 50, $0.y - 50) - 50) < 0.001 })
        #expect(ShapeGeometry.outline(.ellipse(CGRect(x: 0, y: 0, width: 4, height: 4)))[0].count == 25)
    }
}
