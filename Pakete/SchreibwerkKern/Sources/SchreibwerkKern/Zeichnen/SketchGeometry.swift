//
//  SketchGeometry.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.6)
//
//  Zweck: Rechnet die Grundformen einer Vorlage in Punktfolgen um – im
//  Zeichenfeld (für die Prüfung) und in einem beliebigen Rahmen (für die
//  Anzeige, das Durchpausen und das Einfügen als Symbol). Die Punkte
//  liegen so dicht, dass Ecken Ecken bleiben, wenn die App daraus
//  Striche der Zeichenfläche macht.
//
//  Abgrenzung: Kennt keine Zeichenfläche; die App macht aus den
//  Punktfolgen Striche in Farbe und Stärke des gewählten Stifts.
//
//  Abhängigkeiten: Foundation, CoreGraphics, SketchTemplate.
//

import CoreGraphics
import Foundation

/// Umrechnung der Grundformen in Punktfolgen.
public enum SketchGeometry {
    /// Größter Abstand zweier Punkte einer Punktfolge im Zielrahmen, wenn nichts anderes verlangt ist.
    public static let defaultSpacing: CGFloat = 3

    /// Größte Zahl von Teilstücken zwischen zwei Stützpunkten – Schutz vor unbrauchbaren Daten.
    static let maximumParts = 4000

    /// Zahl der Teilstücke für eine Strecke.
    ///
    /// - Parameters:
    ///   - length: Länge der Strecke.
    ///   - step: größter Abstand zweier Punkte.
    ///   - minimum: kleinste Zahl von Teilstücken.
    /// - Returns: Zahl der Teilstücke; die kleinste bei unbrauchbaren Zahlen, nie mehr als `maximumParts`.
    static func parts(for length: Double, step: Double, minimum: Int) -> Int {
        let wanted = length / max(step, 0.0001)
        guard wanted.isFinite else {
            return minimum
        }
        return min(max(Int(wanted.rounded(.up)), minimum), maximumParts)
    }

    /// Länge eines Linienzugs.
    ///
    /// - Parameter points: Punkte des Linienzugs.
    /// - Returns: Summe der Abstände aufeinanderfolgender Punkte.
    public static func length(of points: [CGPoint]) -> Double {
        zip(points, points.dropFirst()).reduce(0) { $0 + Double(hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y)) }
    }

    /// Verdichtet einen Linienzug: Zwischen zwei Punkten liegen so viele weitere, dass kein Abstand größer als die Schrittweite ist.
    ///
    /// - Parameters:
    ///   - points: Eckpunkte des Linienzugs.
    ///   - step: größter Abstand zweier Punkte.
    /// - Returns: verdichteter Linienzug; die Eckpunkte bleiben enthalten.
    public static func densified(_ points: [CGPoint], step: Double) -> [CGPoint] {
        guard let first = points.first, step > 0 else {
            return points
        }
        var result = [first]
        for (start, end) in zip(points, points.dropFirst()) {
            let distance = Double(hypot(end.x - start.x, end.y - start.y))
            let parts = Self.parts(for: distance, step: step, minimum: 1)
            for part in 1...parts {
                let share = CGFloat(part) / CGFloat(parts)
                result.append(CGPoint(x: start.x + (end.x - start.x) * share, y: start.y + (end.y - start.y) * share))
            }
        }
        return result
    }

    /// Punkte auf einem Bogen einer Ellipse.
    ///
    /// - Parameters:
    ///   - center: Mittelpunkt.
    ///   - radius: Halbmesser waagerecht und senkrecht.
    ///   - from: Anfangswinkel in Grad (0° zeigt nach rechts, positive Winkel laufen im Uhrzeigersinn).
    ///   - sweep: überstrichener Winkel in Grad; negativ läuft gegen den Uhrzeigersinn.
    ///   - step: größter Abstand zweier Punkte.
    /// - Returns: Punkte vom Anfang bis zum Ende des Bogens.
    public static func arc(center: CGPoint, radius: CGSize, from: Double, sweep: Double, step: Double) -> [CGPoint] {
        let reach = Double(max(abs(radius.width), abs(radius.height)))
        let arcLength = abs(sweep) * .pi / 180 * reach
        let parts = Self.parts(for: arcLength, step: step, minimum: 8)
        return (0...parts).map { part in
            let angle = (from + sweep * Double(part) / Double(parts)) * .pi / 180
            return CGPoint(x: center.x + radius.width * CGFloat(cos(angle)), y: center.y + radius.height * CGFloat(sin(angle)))
        }
    }

    /// Punkte auf einer weichen Kurve durch die gegebenen Punkte (Catmull-Rom).
    ///
    /// - Parameters:
    ///   - points: Punkte, durch die die Kurve läuft.
    ///   - step: größter Abstand zweier Punkte.
    /// - Returns: Punkte der Kurve; sie beginnt im ersten und endet im letzten Punkt.
    public static func smooth(_ points: [CGPoint], step: Double) -> [CGPoint] {
        guard points.count > 2 else {
            return densified(points, step: step)
        }
        var result = [points[0]]
        for index in 0 ..< points.count - 1 {
            let before = points[max(index - 1, 0)]
            let start = points[index]
            let end = points[index + 1]
            let after = points[min(index + 2, points.count - 1)]
            let distance = Double(hypot(end.x - start.x, end.y - start.y))
            let parts = Self.parts(for: distance * 1.3, step: step, minimum: 4)
            for part in 1...parts {
                let t = CGFloat(part) / CGFloat(parts)
                let t2 = t * t
                let t3 = t2 * t
                let x = 0.5 * ((2 * start.x) + (end.x - before.x) * t + (2 * before.x - 5 * start.x + 4 * end.x - after.x) * t2
                    + (3 * start.x - before.x - 3 * end.x + after.x) * t3)
                let y = 0.5 * ((2 * start.y) + (end.y - before.y) * t + (2 * before.y - 5 * start.y + 4 * end.y - after.y) * t2
                    + (3 * start.y - before.y - 3 * end.y + after.y) * t3)
                result.append(CGPoint(x: x, y: y))
            }
        }
        return result
    }

    /// Punkte auf dem Umriss eines Rechtecks, bei runden Ecken mit Viertelbögen.
    ///
    /// - Parameters:
    ///   - frame: Rechteck.
    ///   - corner: Halbmesser der Ecken; höchstens die halbe kürzere Seite.
    ///   - step: größter Abstand zweier Punkte.
    /// - Returns: geschlossener Linienzug, beginnend oben links und im Uhrzeigersinn.
    public static func rectangle(_ frame: CGRect, corner: Double, step: Double) -> [CGPoint] {
        let radius = CGFloat(min(max(corner, 0), Double(min(frame.width, frame.height)) / 2))
        guard radius > 0 else {
            let corners = [
                CGPoint(x: frame.minX, y: frame.minY), CGPoint(x: frame.maxX, y: frame.minY), CGPoint(x: frame.maxX, y: frame.maxY),
                CGPoint(x: frame.minX, y: frame.maxY), CGPoint(x: frame.minX, y: frame.minY)
            ]
            return densified(corners, step: step)
        }
        let size = CGSize(width: radius, height: radius)
        var outline: [CGPoint] = []
        outline += arc(center: CGPoint(x: frame.maxX - radius, y: frame.minY + radius), radius: size, from: -90, sweep: 90, step: step)
        outline += arc(center: CGPoint(x: frame.maxX - radius, y: frame.maxY - radius), radius: size, from: 0, sweep: 90, step: step)
        outline += arc(center: CGPoint(x: frame.minX + radius, y: frame.maxY - radius), radius: size, from: 90, sweep: 90, step: step)
        outline += arc(center: CGPoint(x: frame.minX + radius, y: frame.minY + radius), radius: size, from: 180, sweep: 90, step: step)
        outline.insert(CGPoint(x: frame.minX + radius, y: frame.minY), at: 0)
        outline.append(CGPoint(x: frame.minX + radius, y: frame.minY))
        return densified(outline, step: step)
    }

    /// Punktfolge einer Grundform im Zeichenfeld.
    ///
    /// - Parameters:
    ///   - path: Grundform.
    ///   - step: größter Abstand zweier Punkte in Einheiten des Zeichenfelds.
    /// - Returns: Punkte in der Reihenfolge, in der der Strich gezeichnet wird.
    public static func points(of path: SketchPath, step: Double) -> [CGPoint] {
        switch path {
        case .line(let points):
            return densified(points, step: step)
        case .polygon(let points):
            return densified(points + points.prefix(1), step: step)
        case .rect(let frame, let corner):
            return rectangle(frame, corner: corner, step: step)
        case .ellipse(let center, let radius, let from, let sweep):
            return arc(center: center, radius: radius, from: from, sweep: sweep, step: step)
        case .curve(let points):
            return smooth(points, step: step)
        }
    }

    /// Lage des Zeichenfelds in einem Rahmen: so groß wie möglich, mittig, ohne Verzerrung.
    ///
    /// - Parameter rect: Zielrahmen.
    /// - Returns: Quadrat im Rahmen, auf das das Zeichenfeld abgebildet wird.
    public static func fieldFrame(in rect: CGRect) -> CGRect {
        let side = max(min(rect.width, rect.height), 0)
        return CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side)
    }

    /// Punktfolge eines Strichs in einem Zielrahmen.
    ///
    /// - Parameters:
    ///   - stroke: Strich der Vorlage.
    ///   - rect: Zielrahmen; das Zeichenfeld liegt mittig und unverzerrt darin.
    ///   - spacing: größter Abstand zweier Punkte im Zielrahmen.
    /// - Returns: Punkte im Zielrahmen; leer bei einem Rahmen ohne Fläche.
    public static func points(of stroke: SketchStroke, in rect: CGRect, spacing: CGFloat = defaultSpacing) -> [CGPoint] {
        let frame = fieldFrame(in: rect)
        guard frame.width > 0 else {
            return []
        }
        let scale = frame.width / CGFloat(SketchCheck.field)
        let step = Double(max(spacing, 0.1) / scale)
        return points(of: stroke.path, step: step).map { CGPoint(x: frame.minX + $0.x * scale, y: frame.minY + $0.y * scale) }
    }

    /// Punktfolgen der Striche einer Vorlage in einem Zielrahmen.
    ///
    /// - Parameters:
    ///   - template: Vorlage.
    ///   - rect: Zielrahmen.
    ///   - count: Zahl der Striche vom Anfang an; `nil` oder mehr als vorhanden liefert alle.
    ///   - spacing: größter Abstand zweier Punkte im Zielrahmen.
    /// - Returns: je Strich seine Punkte, in der Reihenfolge der Vorlage.
    public static func strokes(of template: SketchTemplate, in rect: CGRect, count: Int? = nil, spacing: CGFloat = defaultSpacing) -> [[CGPoint]] {
        let shown = min(max(count ?? template.strokes.count, 0), template.strokes.count)
        return template.strokes.prefix(shown).map { points(of: $0, in: rect, spacing: spacing) }
    }

    /// Rahmen, den die Striche einer Vorlage im Zeichenfeld einnehmen.
    ///
    /// - Parameter template: Vorlage.
    /// - Returns: kleinster Rahmen um alle Punkte; `nil` bei einer Vorlage ohne Striche.
    public static func bounds(of template: SketchTemplate) -> CGRect? {
        let points = template.strokes.flatMap { Self.points(of: $0.path, step: 1) }
        guard let first = points.first else {
            return nil
        }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for point in points.dropFirst() {
            minX = min(minX, point.x)
            maxX = max(maxX, point.x)
            minY = min(minY, point.y)
            maxY = max(maxY, point.y)
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// Sucht für ein Symbol einen Platz, an dem es nichts überdeckt.
    ///
    /// Verarbeitung: Liegt der gewünschte Rahmen frei, bleibt er. Sonst
    /// wird ringsum in Schritten von Rahmengröße plus Abstand gesucht –
    /// zuerst darunter, dann darüber, rechts und links, danach in den
    /// Ecken –, erst nah, dann weiter weg.
    ///
    /// - Parameters:
    ///   - rect: gewünschter Rahmen.
    ///   - obstacles: Rahmen, die frei bleiben sollen (z. B. die Knoten einer Mindmap).
    ///   - gap: Abstand zu den Hindernissen.
    ///   - rings: Zahl der Ringe, die abgesucht werden.
    /// - Returns: freier Rahmen gleicher Größe; der gewünschte, wenn sich in der Nähe kein freier findet.
    public static func freePlace(for rect: CGRect, avoiding obstacles: [CGRect], gap: CGFloat = 16, rings: Int = 6) -> CGRect {
        let blocked = obstacles.filter { !$0.isNull && !$0.isEmpty }.map { $0.insetBy(dx: -gap, dy: -gap) }
        var candidates = [rect]
        let directions: [(CGFloat, CGFloat)] = [(0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, 1), (1, -1), (-1, -1)]
        for ring in 0..<max(rings, 0) {
            let dx = (rect.width + gap) * CGFloat(ring + 1), dy = (rect.height + gap) * CGFloat(ring + 1)
            for direction in directions {
                candidates.append(rect.offsetBy(dx: direction.0 * dx, dy: direction.1 * dy))
            }
        }
        for candidate in candidates where !isBlocked(candidate, by: blocked) {
            return candidate
        }
        return rect
    }

    /// Prüft, ob ein Rahmen eines der Hindernisse berührt.
    ///
    /// - Parameters:
    ///   - rect: geprüfter Rahmen.
    ///   - obstacles: Hindernisse.
    /// - Returns: `true`, wenn sich der Rahmen mit einem Hindernis überschneidet.
    private static func isBlocked(_ rect: CGRect, by obstacles: [CGRect]) -> Bool {
        for obstacle in obstacles where obstacle.intersects(rect) {
            return true
        }
        return false
    }
}
