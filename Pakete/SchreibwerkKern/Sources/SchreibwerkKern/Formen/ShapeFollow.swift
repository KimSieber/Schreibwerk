//
//  ShapeFollow.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 20.12.2026 (v0.4.3)
//  Geändert: 20.12.2026 (v0.5.1: schräge Rechtecke und Ellipsen, SW-50)
//
//  Zweck: Die Form bleibt am Stift (SW-44). Ist ein Strich beim Ruhen des
//  Stifts in eine Form umgewandelt worden, passt sie sich an, solange der
//  Stift noch aufliegt und sich weiterbewegt:
//  - Linie und Pfeil: Der Anfang bleibt, das Ende folgt dem Stift
//    (Länge und Richtung).
//  - Ellipse, Rechteck und Dreieck: Die Mitte bleibt. Der Abstand des
//    Stifts von der Mitte bestimmt die Größe, sein Winkel um die Mitte
//    die Drehung – jeweils im Verhältnis zur Stelle, an der der Stift
//    beim Umwandeln lag.
//  Kleine Bewegungen ändern nichts (der ruhende Stift zittert), und eine
//  fast unveränderte Drehung rastet auf die ursprüngliche Lage ein, damit
//  ein Rechteck beim bloßen Vergrößern gerade bleibt.
//
//  Abgrenzung: Erkennen der Form → ShapeRecognizer; Ruhen des Stifts →
//  HoldTracker; Zeichnen und Übernehmen → App (`ShapeHoldController`).
//
//  Abhängigkeiten: Foundation, CoreGraphics, ShapeRecognizer (RecognizedShape,
//  ShapeGeometry).
//

import CoreGraphics
import Foundation

/// Eine erkannte Form, die dem Stift folgt, bis er abhebt.
public struct ShapeFollow: Equatable, Sendable {
    /// Weg in Punkt, den der Stift nach dem Umwandeln zurücklegen muss, bevor die Form sich ändert.
    public static let deadZone: CGFloat = 6
    /// Kleinster Abstand zwischen Mitte und Stift beim Umwandeln, ab dem Größe und Drehung folgen.
    public static let minimumArm: CGFloat = 12
    /// Kleinstes Maß, auf das eine Form schrumpfen kann, im Verhältnis zur erkannten Größe.
    public static let minimumScale: CGFloat = 0.2
    /// Kürzeste Linie in Punkt.
    public static let minimumLength: CGFloat = 8
    /// Drehung, unterhalb derer die Form ihre ursprüngliche Lage behält (5 Grad).
    public static let snapAngle: CGFloat = 5 * .pi / 180

    /// Erkannte Form, wie sie beim Umwandeln stand.
    public let shape: RecognizedShape
    /// Stelle, an der der Stift beim Umwandeln lag.
    public let anchor: CGPoint

    /// Legt die Verfolgung an.
    ///
    /// - Parameters:
    ///   - shape: erkannte Form.
    ///   - anchor: Lage des Stifts beim Umwandeln.
    public init(shape: RecognizedShape, anchor: CGPoint) {
        self.shape = shape
        self.anchor = anchor
    }

    /// Mitte der Form: bei Linie und Pfeil die Mitte der Strecke, sonst die Mitte der Fläche.
    public var center: CGPoint {
        switch shape {
        case .line(let from, let to), .arrow(let from, let to):
            return CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
        case .ellipse(let rect), .rectangle(let rect), .tiltedRectangle(let rect, _), .tiltedEllipse(let rect, _):
            return CGPoint(x: rect.midX, y: rect.midY)
        case .triangle(let first, let second, let third):
            return CGPoint(x: (first.x + second.x + third.x) / 3, y: (first.y + second.y + third.y) / 3)
        }
    }

    /// Größe und Drehung, die sich aus der Lage des Stifts ergeben.
    ///
    /// - Parameter pen: Lage des Stifts.
    /// - Returns: Maßstab und Drehwinkel um die Mitte; `(1, 0)`, solange der Stift die Ruhezone nicht verlassen hat,
    ///   und immer für Linie und Pfeil (sie folgen mit dem Ende).
    public func adjustment(pen: CGPoint) -> (scale: CGFloat, angle: CGFloat) {
        switch shape {
        case .line, .arrow:
            return (1, 0)
        case .ellipse, .rectangle, .triangle, .tiltedRectangle, .tiltedEllipse:
            let middle = center
            let arm = hypot(anchor.x - middle.x, anchor.y - middle.y)
            guard hypot(pen.x - anchor.x, pen.y - anchor.y) > Self.deadZone, arm >= Self.minimumArm else {
                return (1, 0)
            }
            let reach = hypot(pen.x - middle.x, pen.y - middle.y)
            var angle = atan2(pen.y - middle.y, pen.x - middle.x) - atan2(anchor.y - middle.y, anchor.x - middle.x)
            // Auf den Bereich −π … π bringen, damit „fast keine Drehung“ erkennbar ist.
            angle = atan2(sin(angle), cos(angle))
            if abs(angle) < Self.snapAngle {
                angle = 0
            }
            return (max(reach / arm, Self.minimumScale), angle)
        }
    }

    /// Linienzüge der Form für eine Lage des Stifts.
    ///
    /// - Parameter pen: Lage des Stifts.
    /// - Returns: Linienzüge wie `ShapeGeometry.outline`, angepasst an den Stift.
    public func outline(pen: CGPoint) -> [[CGPoint]] {
        let moved = hypot(pen.x - anchor.x, pen.y - anchor.y) > Self.deadZone
        switch shape {
        case .line(let from, let to):
            let end = moved && hypot(pen.x - from.x, pen.y - from.y) >= Self.minimumLength ? pen : to
            return ShapeGeometry.outline(.line(from: from, to: end))
        case .arrow(let from, let to):
            let end = moved && hypot(pen.x - from.x, pen.y - from.y) >= Self.minimumLength ? pen : to
            return ShapeGeometry.outline(.arrow(from: from, to: end))
        case .ellipse(let rect):
            let change = adjustment(pen: pen)
            return Self.rotated(ShapeGeometry.outline(.ellipse(Self.scaled(rect, by: change.scale))), by: change.angle, around: center)
        case .rectangle(let rect):
            let change = adjustment(pen: pen)
            return Self.rotated(ShapeGeometry.outline(.rectangle(Self.scaled(rect, by: change.scale))), by: change.angle, around: center)
        case .tiltedRectangle(let rect, let angle):
            let change = adjustment(pen: pen)
            let outline = ShapeGeometry.outline(.rectangle(Self.scaled(rect, by: change.scale)))
            return Self.rotated(outline, by: angle + change.angle, around: center)
        case .tiltedEllipse(let rect, let angle):
            let change = adjustment(pen: pen)
            let outline = ShapeGeometry.outline(.ellipse(Self.scaled(rect, by: change.scale)))
            return Self.rotated(outline, by: angle + change.angle, around: center)
        case .triangle(let first, let second, let third):
            let change = adjustment(pen: pen)
            let middle = center
            let corners = [first, second, third].map {
                CGPoint(x: middle.x + ($0.x - middle.x) * change.scale, y: middle.y + ($0.y - middle.y) * change.scale)
            }
            return Self.rotated(ShapeGeometry.outline(.triangle(corners[0], corners[1], corners[2])), by: change.angle, around: middle)
        }
    }

    /// Vergrößert oder verkleinert ein Rechteck um seine Mitte.
    ///
    /// - Parameters:
    ///   - rect: Rechteck.
    ///   - scale: Maßstab.
    /// - Returns: Rechteck mit derselben Mitte.
    static func scaled(_ rect: CGRect, by scale: CGFloat) -> CGRect {
        CGRect(
            x: rect.midX - rect.width * scale / 2, y: rect.midY - rect.height * scale / 2,
            width: rect.width * scale, height: rect.height * scale
        )
    }

    /// Dreht Linienzüge um einen Punkt.
    ///
    /// - Parameters:
    ///   - outline: Linienzüge.
    ///   - angle: Drehwinkel im Bogenmaß; 0 lässt die Punkte unverändert.
    ///   - center: Drehpunkt.
    /// - Returns: gedrehte Linienzüge.
    static func rotated(_ outline: [[CGPoint]], by angle: CGFloat, around center: CGPoint) -> [[CGPoint]] {
        ShapeGeometry.rotated(outline, by: angle, around: center)
    }
}
