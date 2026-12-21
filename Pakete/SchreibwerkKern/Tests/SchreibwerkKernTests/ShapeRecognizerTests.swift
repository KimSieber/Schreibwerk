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
        #expect(ShapeRecognizer.centroid([.zero, CGPoint(x: 10, y: 4)]) == CGPoint(x: 5, y: 2))
        let turned = ShapeRecognizer.local([CGPoint(x: 10, y: 20)], angle: .pi / 2, center: CGPoint(x: 10, y: 10))[0]
        #expect(abs(turned.x - 10) < 0.0001 && abs(turned.y) < 0.0001)
        let back = ShapeRecognizer.global(turned, angle: .pi / 2, center: CGPoint(x: 10, y: 10))
        #expect(abs(back.x - 10) < 0.0001 && abs(back.y - 20) < 0.0001)
        let spread = [CGPoint(x: -50, y: 0)] + (0..<48).map { CGPoint(x: CGFloat($0), y: CGFloat($0 % 5)) } + [CGPoint(x: 400, y: 99)]
        #expect(ShapeRecognizer.extent(spread, trim: 0.02) == CGRect(x: 0, y: 0, width: 47, height: 4), "einzelne Ausreißer zählen nicht")
        #expect(ShapeRecognizer.extent(spread, trim: 0).width == 450)
        let square = [CGPoint.zero, CGPoint(x: 40, y: 0), CGPoint(x: 40, y: 40), CGPoint(x: 0, y: 40)]
        let even = ShapeRecognizer.resampled(square, count: 16)
        #expect(even.count == 16 && even[0] == .zero && even[4] == CGPoint(x: 40, y: 0) && even[14] == CGPoint(x: 0, y: 20))
        #expect(ShapeRecognizer.resampled([.zero, .zero], count: 8).count == 2, "ohne Länge bleibt es bei den Punkten")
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

    /// Wiederholbare Zufallszahlen für handgezeichnete Formen.
    private struct Dice {
        /// Zustand.
        var state: UInt64
        /// Nächste Zahl von 0 bis 1.
        mutating func next() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double((state >> 33) % 1_000_000) / 1_000_000
        }

        /// Nächste Zahl von −Betrag bis +Betrag.
        mutating func spread(_ amount: Double) -> Double {
            (next() * 2 - 1) * amount
        }
    }

    /// Handgezeichnetes Rechteck: runde Ecken, Schräglage, Zittern, Überlappen oder Lücke am Schluss, Beginn auf der Kante.
    private func drawnRectangle(
        width: Double, height: Double, radius: Double, tilt: Double, jitter: Double, overlap: Double, startOnEdge: Bool, dice: inout Dice
    ) -> [CGPoint] {
        var points: [CGPoint] = []
        let round = min(radius, min(width, height) / 2)
        /// Belegt eine Kante mit Punkten.
        func line(_ start: (Double, Double), _ end: (Double, Double)) {
            let steps = max(Int(hypot(end.0 - start.0, end.1 - start.1) / 3), 1)
            for step in 0..<steps {
                let position = Double(step) / Double(steps)
                points.append(CGPoint(x: start.0 + (end.0 - start.0) * position, y: start.1 + (end.1 - start.1) * position))
            }
        }
        /// Belegt eine runde Ecke mit Punkten.
        func arc(_ centerX: Double, _ centerY: Double, _ from: Double, _ to: Double) {
            let steps = max(Int(round * abs(to - from) / 3), 2)
            for step in 0..<steps {
                let angle = from + (to - from) * Double(step) / Double(steps)
                points.append(CGPoint(x: centerX + round * cos(angle), y: centerY + round * sin(angle)))
            }
        }
        line((round, 0), (width - round, 0))
        arc(width - round, round, -.pi / 2, 0)
        line((width, round), (width, height - round))
        arc(width - round, height - round, 0, .pi / 2)
        line((width - round, height), (round, height))
        arc(round, height - round, .pi / 2, .pi)
        line((0, height - round), (0, round))
        arc(round, round, .pi, 1.5 * .pi)
        if startOnEdge {
            let shift = points.count / 9
            points = Array(points[shift...] + points[..<shift])
        }
        let extra = Int(overlap * Double(points.count))
        if extra > 0 {
            points += points[..<extra]
        } else if extra < 0 {
            points = Array(points.dropLast(-extra))
        }
        let cosine = cos(tilt), sine = sin(tilt), phase = dice.next() * 6.28
        return points.enumerated().map { index, point in
            let x = Double(point.x) + sin(Double(index) / 14 + phase) * jitter * 2 + dice.spread(jitter)
            let y = Double(point.y) + cos(Double(index) / 11 + phase) * jitter * 2 + dice.spread(jitter)
            return CGPoint(x: 200 + x * cosine - y * sine, y: 200 + x * sine + y * cosine)
        }
    }

    @Test("SW-50: Handgezeichnete Rechtecke mit runden Ecken bleiben Rechtecke – mindestens 95 von 100, keines wird zur Ellipse")
    func roundedRectangles() {
        var dice = Dice(state: 42)
        for radius in [0.0, 0.1, 0.15, 0.2] {
            var rectangles = 0, ellipses = 0
            for _ in 0..<200 {
                let width = 80 + dice.next() * 160, height = 60 + dice.next() * 120
                let points = drawnRectangle(
                    width: width, height: height, radius: radius * min(width, height), tilt: dice.spread(6) * .pi / 180,
                    jitter: 0.012 * min(width, height), overlap: dice.spread(0.06), startOnEdge: dice.next() < 0.5, dice: &dice
                )
                switch ShapeRecognizer.recognize(points) {
                case .rectangle: rectangles += 1
                case .ellipse, .tiltedEllipse: ellipses += 1
                default: break
                }
            }
            #expect(rectangles >= 190, "Eckenrundung \(radius): nur \(rectangles) von 200 als Rechteck erkannt")
            #expect(ellipses == 0, "Eckenrundung \(radius): \(ellipses) Rechtecke wurden zur Ellipse")
        }
    }

    @Test("Schräges Rechteck: Lage und Maße bleiben; eine geringe Schräglage wird gerade gerichtet")
    func tiltedRectangles() {
        var dice = Dice(state: 7)
        let slanted = drawnRectangle(width: 200, height: 90, radius: 6, tilt: 30 * .pi / 180, jitter: 1, overlap: 0.03, startOnEdge: false, dice: &dice)
        guard case .tiltedRectangle(let rect, let angle) = ShapeRecognizer.recognize(slanted) else {
            Issue.record("kein schräges Rechteck erkannt")
            return
        }
        #expect(abs(angle - 30 * .pi / 180) < 3 * .pi / 180)
        #expect(abs(rect.width - 200) < 10 && abs(rect.height - 90) < 10)
        let outline = ShapeGeometry.outline(.tiltedRectangle(rect, angle: angle))[0]
        #expect(outline.first == outline.last && slanted.allSatisfy { point in outline.contains { hypot($0.x - point.x, $0.y - point.y) < 12 } })
        // Steiler als 45 Grad: dieselbe Form, Breite und Höhe getauscht.
        let steep = drawnRectangle(width: 200, height: 90, radius: 0, tilt: 70 * .pi / 180, jitter: 1, overlap: 0, startOnEdge: true, dice: &dice)
        guard case .tiltedRectangle(let upright, let steepAngle) = ShapeRecognizer.recognize(steep) else {
            Issue.record("kein steiles Rechteck erkannt")
            return
        }
        #expect(abs(steepAngle + 20 * .pi / 180) < 3 * .pi / 180 && upright.height > upright.width * 1.8)
        let nearly = drawnRectangle(width: 200, height: 90, radius: 6, tilt: 7 * .pi / 180, jitter: 1, overlap: 0.03, startOnEdge: false, dice: &dice)
        guard case .rectangle(let straight) = ShapeRecognizer.recognize(nearly) else {
            Issue.record("geringe Schräglage nicht gerade gerichtet")
            return
        }
        #expect(abs(straight.width - 200) < 12 && abs(straight.height - 90) < 12)
    }

    @Test("Häkchen am Anfang und Überlappen am Schluss stören nicht; ein „U“ ist kein Rechteck")
    func closing() {
        let hooked = [
            CGPoint(x: 40, y: 62), CGPoint(x: 50, y: 50), CGPoint(x: 250, y: 50), CGPoint(x: 250, y: 170), CGPoint(x: 50, y: 170),
            CGPoint(x: 50, y: 50), CGPoint(x: 110, y: 51),
        ]
        guard case .rectangle(let rect) = ShapeRecognizer.recognize(sketch(hooked)) else {
            Issue.record("Rechteck mit Häkchen und Überlappen nicht erkannt")
            return
        }
        #expect(abs(rect.width - 200) < 10 && abs(rect.height - 120) < 10 && abs(rect.minX - 50) < 6)
        let open = [CGPoint(x: 50, y: 50), CGPoint(x: 50, y: 170), CGPoint(x: 250, y: 170), CGPoint(x: 250, y: 50)]
        #expect(ShapeRecognizer.recognize(sketch(open)) == nil)
        // Drei Seiten: Die vierte bleibt unbelegt.
        let box = CGRect(x: 0, y: 0, width: 100, height: 40)
        let three = (0...20).map { CGPoint(x: 0, y: CGFloat($0) * 2) } + (0...50).map { CGPoint(x: CGFloat($0) * 2, y: 40) }
            + (0...20).map { CGPoint(x: 100, y: 40 - CGFloat($0) * 2) }
        #expect(!ShapeRecognizer.coversAllSides(three, of: box))
        // Ein Dreieck belegt die Seiten seines umschließenden Rechtecks nicht.
        let wedge = ShapeRecognizer.resampled([.zero, CGPoint(x: 200, y: 60), CGPoint(x: 0, y: 120)], count: 120)
        #expect(ShapeRecognizer.fitRectangle(wedge) == nil)
        // Schmaler als 8 Punkt oder ohne Fläche: kein Rechteck, keine Ellipse.
        let sliver = ShapeRecognizer.resampled([.zero, CGPoint(x: 100, y: 0), CGPoint(x: 100, y: 3), CGPoint(x: 0, y: 3)], count: 120)
        #expect(ShapeRecognizer.fitRectangle(sliver) == nil && ShapeRecognizer.fitEllipse(sliver) == nil)
        let flat = ShapeRecognizer.resampled([.zero, CGPoint(x: 100, y: 0)], count: 120)
        #expect(ShapeRecognizer.fitRectangle(flat) == nil && ShapeRecognizer.fitEllipse(flat) == nil && ShapeRecognizer.fitTriangle(flat) == nil)
        #expect(ShapeRecognizer.closedLoop([.zero, CGPoint(x: 1, y: 0), CGPoint(x: 2, y: 0), CGPoint(x: 3, y: 0)], length: 3, diagonal: 0) == nil)
    }

    @Test("Schräge Ellipse behält ihre Lage; fast gerade und stehende werden gerade gerichtet")
    func tiltedEllipses() {
        /// Leicht verwackelte Ellipse mit den Halbachsen 120 und 50 in gegebener Schräglage.
        func oval(tilt: Double) -> [CGPoint] {
            (0..<90).map { step in
                let angle = 0.3 + 2 * Double.pi * Double(step) / 90, wobble = 1 + 0.03 * sin(Double(step) * 0.9)
                let x = 120 * cos(angle) * wobble, y = 50 * sin(angle) * wobble
                return CGPoint(x: 300 + x * cos(tilt) - y * sin(tilt), y: 300 + x * sin(tilt) + y * cos(tilt))
            }
        }
        guard case .tiltedEllipse(let rect, let angle) = ShapeRecognizer.recognize(oval(tilt: 35 * .pi / 180)) else {
            Issue.record("keine schräge Ellipse erkannt")
            return
        }
        #expect(abs(angle - 35 * .pi / 180) < 4 * .pi / 180 && abs(rect.width - 240) < 16 && abs(rect.height - 100) < 12)
        #expect(ShapeGeometry.outline(.tiltedEllipse(rect, angle: angle))[0].count > 24)
        guard case .ellipse(let level) = ShapeRecognizer.recognize(oval(tilt: 6 * .pi / 180)) else {
            Issue.record("fast gerade Ellipse nicht gerade gerichtet")
            return
        }
        #expect(level.width > level.height * 2)
        guard case .ellipse(let standing) = ShapeRecognizer.recognize(oval(tilt: 86 * .pi / 180)) else {
            Issue.record("stehende Ellipse nicht gerade gerichtet")
            return
        }
        #expect(standing.height > standing.width * 2)
    }
}
