//
//  ShapeFollowTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 20.12.2026 (v0.4.3)
//
//  Zweck: Prüft die Regeln der Formenerkennung während des Strichs
//  (SW-44): Ruhen des Stifts noch vor dem Abheben und das Anpassen der
//  Form an die Lage des Stifts – Ende der Linie, Größe und Drehung von
//  Ellipse, Rechteck und Dreieck, Ruhezone und Einrasten.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Formenerkennung während des Strichs")
struct ShapeFollowTests {
    /// Umschließendes Rechteck von Linienzügen.
    ///
    /// - Parameter outline: Linienzüge.
    /// - Returns: kleinstes Rechteck um alle Punkte.
    private func bounds(_ outline: [[CGPoint]]) -> CGRect {
        let points = outline.flatMap { $0 }
        let xs = points.map(\.x), ys = points.map(\.y)
        return CGRect(x: xs.min() ?? 0, y: ys.min() ?? 0, width: (xs.max() ?? 0) - (xs.min() ?? 0), height: (ys.max() ?? 0) - (ys.min() ?? 0))
    }

    @Test("Ruhen während der Berührung: nach 0,45 s ohne Bewegung, jede Bewegung über die Schwelle beginnt neu")
    func holding() {
        var tracker = HoldTracker()
        #expect(tracker.holdTime == nil && !tracker.isHolding(at: 100))
        tracker.began(at: .zero, time: 10)
        #expect(tracker.holdTime == 10.45)
        #expect(!tracker.isHolding(at: 10.44) && tracker.isHolding(at: 10.45))
        tracker.moved(to: CGPoint(x: 50, y: 0), time: 10.3)
        #expect(tracker.holdTime == 10.75 && !tracker.isHolding(at: 10.5))
        // Zittern unter der Schwelle zählt nicht als Bewegung.
        tracker.moved(to: CGPoint(x: 52, y: 1), time: 10.6)
        #expect(tracker.holdTime == 10.75 && tracker.isHolding(at: 10.8))
        let held = tracker.ended(time: 10.9)
        #expect(held)
        #expect(tracker.holdTime == nil && !tracker.isHolding(at: 20), "nach dem Abheben ruht nichts mehr")
    }

    @Test("Linie und Pfeil: Der Anfang bleibt, das Ende folgt dem Stift – erst außerhalb der Ruhezone, nie kürzer als die kürzeste Linie")
    func lines() {
        let from = CGPoint(x: 10, y: 10), to = CGPoint(x: 110, y: 10)
        let follow = ShapeFollow(shape: .line(from: from, to: to), anchor: to)
        #expect(follow.center == CGPoint(x: 60, y: 10))
        #expect(follow.outline(pen: CGPoint(x: 113, y: 12)) == ShapeGeometry.outline(.line(from: from, to: to)), "in der Ruhezone ändert sich nichts")
        let pen = CGPoint(x: 150, y: 90)
        #expect(follow.outline(pen: pen) == ShapeGeometry.outline(.line(from: from, to: pen)))
        #expect(follow.outline(pen: CGPoint(x: 12, y: 12)) == ShapeGeometry.outline(.line(from: from, to: to)), "zu nah am Anfang bleibt die Linie")
        #expect(follow.adjustment(pen: pen) == (1, 0))

        let arrow = ShapeFollow(shape: .arrow(from: from, to: to), anchor: to)
        let moved = arrow.outline(pen: pen)
        #expect(moved == ShapeGeometry.outline(.arrow(from: from, to: pen)))
        #expect(moved.count == 2, "Schaft und Spitze")
        #expect(arrow.outline(pen: to) == ShapeGeometry.outline(.arrow(from: from, to: to)))
        #expect(arrow.outline(pen: CGPoint(x: 11, y: 11)) == ShapeGeometry.outline(.arrow(from: from, to: to)))
        #expect(arrow.center == CGPoint(x: 60, y: 10) && arrow.adjustment(pen: pen) == (1, 0))
    }

    @Test("Rechteck: Der Abstand des Stifts von der Mitte bestimmt die Größe; die Mitte bleibt")
    func rectangleScales() {
        let rect = CGRect(x: 100, y: 100, width: 200, height: 100)
        let anchor = CGPoint(x: 300, y: 150)
        let follow = ShapeFollow(shape: .rectangle(rect), anchor: anchor)
        #expect(follow.center == CGPoint(x: 200, y: 150))
        #expect(follow.outline(pen: CGPoint(x: 304, y: 150)) == ShapeGeometry.outline(.rectangle(rect)))

        // Doppelt so weit von der Mitte, gleiche Richtung: doppelt so groß, nicht gedreht.
        let grown = follow.adjustment(pen: CGPoint(x: 400, y: 150))
        #expect(abs(grown.scale - 2) < 0.001 && grown.angle == 0)
        let outline = bounds(follow.outline(pen: CGPoint(x: 400, y: 150)))
        #expect(abs(outline.width - 400) < 0.01 && abs(outline.height - 200) < 0.01)
        #expect(abs(outline.midX - 200) < 0.01 && abs(outline.midY - 150) < 0.01)

        // Fast in der Mitte: nicht kleiner als das kleinste Maß.
        let tiny = follow.adjustment(pen: CGPoint(x: 201, y: 150))
        #expect(tiny.scale == ShapeFollow.minimumScale)
        // Wenig Drehung rastet ein: Das Rechteck bleibt gerade.
        #expect(follow.adjustment(pen: CGPoint(x: 350, y: 156)).angle == 0)
    }

    @Test("Drehung: Der Winkel des Stifts um die Mitte dreht Rechteck, Ellipse und Dreieck")
    func rotation() {
        let rect = CGRect(x: 100, y: 100, width: 200, height: 100)
        let follow = ShapeFollow(shape: .rectangle(rect), anchor: CGPoint(x: 300, y: 150))
        // Vierteldrehung bei gleichem Abstand: Breite und Höhe tauschen.
        let quarter = follow.adjustment(pen: CGPoint(x: 200, y: 250))
        #expect(abs(quarter.scale - 1) < 0.001 && abs(quarter.angle - .pi / 2) < 0.001)
        let turned = bounds(follow.outline(pen: CGPoint(x: 200, y: 250)))
        #expect(abs(turned.width - 100) < 0.01 && abs(turned.height - 200) < 0.01)
        #expect(abs(turned.midX - 200) < 0.01 && abs(turned.midY - 150) < 0.01)
        // Über die Naht bei ±180 Grad hinweg bleibt der Winkel klein.
        let seam = ShapeFollow(shape: .rectangle(rect), anchor: CGPoint(x: 100, y: 149))
        #expect(abs(seam.adjustment(pen: CGPoint(x: 100, y: 170)).angle) < 0.3)

        let ellipse = ShapeFollow(shape: .ellipse(rect), anchor: CGPoint(x: 300, y: 150))
        #expect(ellipse.center == CGPoint(x: 200, y: 150))
        let wide = bounds(ellipse.outline(pen: CGPoint(x: 350, y: 150)))
        #expect(abs(wide.width - 300) < 0.5 && abs(wide.height - 150) < 0.5)
        let upright = bounds(ellipse.outline(pen: CGPoint(x: 200, y: 50)))
        #expect(abs(upright.width - 100) < 0.5 && abs(upright.height - 200) < 0.5)
        #expect(ellipse.outline(pen: CGPoint(x: 300, y: 150)) == ShapeGeometry.outline(.ellipse(rect)))

        let corners = [CGPoint(x: 0, y: 90), CGPoint(x: 120, y: 90), CGPoint(x: 60, y: 0)]
        let triangle = ShapeFollow(shape: .triangle(corners[0], corners[1], corners[2]), anchor: corners[1])
        #expect(triangle.center == CGPoint(x: 60, y: 60))
        #expect(triangle.outline(pen: corners[1]) == ShapeGeometry.outline(.triangle(corners[0], corners[1], corners[2])))
        // Der Stift zieht die Ecke auf den doppelten Abstand: Das Dreieck wächst um die Mitte auf das Doppelte.
        let pulled = CGPoint(x: 60 + 2 * 60, y: 60 + 2 * 30)
        let big = bounds(triangle.outline(pen: pulled))
        #expect(abs(big.width - 240) < 0.01 && abs(big.height - 180) < 0.01)
        #expect(triangle.outline(pen: pulled).first?.contains { abs($0.x - pulled.x) < 0.01 && abs($0.y - pulled.y) < 0.01 } == true, "die Ecke liegt unter dem Stift")
    }

    @Test("Ruht der Stift in der Mitte der Form, bleibt sie, wie sie erkannt wurde")
    func noArm() {
        let rect = CGRect(x: 0, y: 0, width: 100, height: 100)
        let follow = ShapeFollow(shape: .ellipse(rect), anchor: CGPoint(x: 52, y: 50))
        #expect(follow.adjustment(pen: CGPoint(x: 150, y: 150)) == (1, 0))
        #expect(follow.outline(pen: CGPoint(x: 150, y: 150)) == ShapeGeometry.outline(.ellipse(rect)))
        #expect(ShapeFollow.rotated([[CGPoint(x: 1, y: 0)]], by: 0, around: .zero) == [[CGPoint(x: 1, y: 0)]])
        #expect(ShapeFollow.scaled(rect, by: 0.5) == CGRect(x: 25, y: 25, width: 50, height: 50))
        #expect(follow == ShapeFollow(shape: .ellipse(rect), anchor: CGPoint(x: 52, y: 50)))
    }

    @Test("Schräge Formen folgen dem Stift um ihre Mitte und behalten ihre Lage")
    func tilted() {
        let rect = CGRect(x: 100, y: 100, width: 100, height: 60)
        let tilt = CGFloat.pi / 6
        for shape in [RecognizedShape.tiltedRectangle(rect, angle: tilt), .tiltedEllipse(rect, angle: tilt)] {
            let follow = ShapeFollow(shape: shape, anchor: CGPoint(x: 200, y: 130))
            #expect(follow.center == CGPoint(x: 150, y: 130))
            #expect(follow.outline(pen: CGPoint(x: 203, y: 130)) == ShapeGeometry.outline(shape), "in der Ruhezone bleibt die Form")
            // Doppelter Abstand von der Mitte, gleiche Richtung: doppelte Größe, gleiche Lage.
            let grown = follow.outline(pen: CGPoint(x: 250, y: 130))
            let reach = grown[0].map { hypot($0.x - 150, $0.y - 130) }.max() ?? 0
            let before = ShapeGeometry.outline(shape)[0].map { hypot($0.x - 150, $0.y - 130) }.max() ?? 0
            #expect(abs(reach - 2 * before) < 0.001)
            #expect(follow.adjustment(pen: CGPoint(x: 250, y: 130)).angle == 0)
        }
        let turned = ShapeFollow(shape: .tiltedRectangle(rect, angle: tilt), anchor: CGPoint(x: 200, y: 130))
        let outline = turned.outline(pen: CGPoint(x: 150, y: 180))
        let expected = ShapeGeometry.outline(.tiltedRectangle(rect, angle: tilt + .pi / 2))
        #expect(zip(outline[0], expected[0]).allSatisfy { hypot($0.x - $1.x, $0.y - $1.y) < 0.001 }, "die Drehung kommt zur Schräglage hinzu")
    }
}
