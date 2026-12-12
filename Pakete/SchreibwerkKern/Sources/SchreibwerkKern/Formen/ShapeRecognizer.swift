//
//  ShapeRecognizer.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Formenerkennung als reine Geometrie. Aus den Punkten eines
//  handgezeichneten Strichs wird eine saubere Form erkannt – Linie, Pfeil,
//  Kreis bzw. Ellipse, Rechteck oder Dreieck – und als Punktfolgen für
//  einen sauberen Strich ausgegeben.
//
//  Verfahren:
//  - Offener Strich: weicht er kaum von der Geraden zwischen Anfang und
//    Ende ab, ist er eine Linie. Führt er vom Ziel kurz zurück, wieder
//    zum Ziel und kurz zur anderen Seite, ist er ein Pfeil.
//  - Geschlossener Strich: Der Umriss wird auf seine Ecken vereinfacht.
//    Drei Ecken ergeben ein Dreieck, vier rechtwinklige, achsparallele
//    Ecken ein Rechteck. Sonst wird geprüft, ob die Punkte auf der
//    Ellipse im umschließenden Rechteck liegen.
//  - Passt nichts sicher, bleibt der Strich, wie er gezeichnet wurde.
//
//  Abhängigkeiten: Foundation, CoreGraphics.
//

import CoreGraphics
import Foundation

/// Erkannte Form in Seitenkoordinaten.
public enum RecognizedShape: Equatable, Sendable {
    /// Gerade Linie.
    case line(from: CGPoint, to: CGPoint)
    /// Pfeil mit Spitze am Ziel.
    case arrow(from: CGPoint, to: CGPoint)
    /// Ellipse im angegebenen Rechteck (Kreis bei quadratischem Rechteck).
    case ellipse(CGRect)
    /// Achsparalleles Rechteck.
    case rectangle(CGRect)
    /// Dreieck.
    case triangle(CGPoint, CGPoint, CGPoint)
}

/// Erkennt Formen in handgezeichneten Strichen.
public enum ShapeRecognizer {
    /// Kürzeste Strichlänge in Punkt, ab der eine Form gesucht wird.
    public static let minimumLength: CGFloat = 24

    /// Sucht die Form eines Strichs.
    ///
    /// - Parameter rawPoints: Punkte des Strichs in Zeichenreihenfolge.
    /// - Returns: erkannte Form oder `nil`, wenn keine sicher passt.
    public static func recognize(_ rawPoints: [CGPoint]) -> RecognizedShape? {
        let points = withoutRepeats(rawPoints)
        guard points.count >= 2, let first = points.first, let last = points.last else {
            return nil
        }
        let length = pathLength(points)
        guard length >= minimumLength else {
            return nil
        }
        let box = boundingBox(points)
        let diagonal = hypot(box.width, box.height)
        let gap = distance(first, last)
        if points.count >= 4, gap <= 0.2 * length, gap <= 0.4 * diagonal {
            return closedShape(points, box: box, diagonal: diagonal)
        }
        return openShape(points, length: length, diagonal: diagonal)
    }

    // MARK: - Offene Striche

    /// Erkennt Linie oder Pfeil in einem offenen Strich.
    ///
    /// - Parameters:
    ///   - points: Punkte des Strichs.
    ///   - length: Länge des Strichs.
    ///   - diagonal: Diagonale des umschließenden Rechtecks.
    /// - Returns: Linie, Pfeil oder `nil`.
    static func openShape(_ points: [CGPoint], length: CGFloat, diagonal: CGFloat) -> RecognizedShape? {
        let first = points[0], last = points[points.count - 1]
        let chord = distance(first, last)
        if chord > 0 {
            let deviation = points.map { distanceToLine($0, first, last) }.max() ?? 0
            if deviation <= 0.07 * chord, length <= 1.15 * chord {
                return .line(from: first, to: last)
            }
        }
        let corners = simplify(points, tolerance: 0.035 * diagonal)
        guard corners.count == 5 else {
            return nil
        }
        let start = corners[0], tip = corners[1], firstBarb = corners[2], back = corners[3], secondBarb = corners[4]
        let shaft = distance(start, tip)
        guard shaft > 0, distance(tip, back) <= 0.25 * shaft else {
            return nil
        }
        let firstLength = distance(tip, firstBarb), secondLength = distance(back, secondBarb)
        let range = (0.08 * shaft)...(0.6 * shaft)
        guard range.contains(firstLength), range.contains(secondLength) else {
            return nil
        }
        let firstAngle = angle(from: tip, to: start, and: firstBarb)
        let secondAngle = angle(from: tip, to: start, and: secondBarb)
        let allowed = (10.0 * .pi / 180)...(75.0 * .pi / 180)
        guard allowed.contains(firstAngle), allowed.contains(secondAngle) else {
            return nil
        }
        let firstSide = cross(start, tip, firstBarb), secondSide = cross(start, tip, secondBarb)
        guard firstSide * secondSide < 0 else {
            return nil
        }
        return .arrow(from: start, to: tip)
    }

    // MARK: - Geschlossene Striche

    /// Erkennt Dreieck, Rechteck oder Ellipse in einem geschlossenen Strich.
    ///
    /// - Parameters:
    ///   - points: Punkte des Strichs.
    ///   - box: umschließendes Rechteck.
    ///   - diagonal: Diagonale des umschließenden Rechtecks.
    /// - Returns: Form oder `nil`.
    static func closedShape(_ points: [CGPoint], box: CGRect, diagonal: CGFloat) -> RecognizedShape? {
        let corners = closedCorners(points, diagonal: diagonal)
        if corners.count == 3 {
            return .triangle(corners[0], corners[1], corners[2])
        }
        if corners.count == 4, isAxisAlignedRectangle(corners) {
            return .rectangle(box)
        }
        guard box.width > 0, box.height > 0, corners.count >= 4 else {
            return nil
        }
        let center = CGPoint(x: box.midX, y: box.midY)
        let deviation = points.reduce(CGFloat(0)) { sum, point in
            let dx = (point.x - center.x) / (box.width / 2)
            let dy = (point.y - center.y) / (box.height / 2)
            return sum + abs(sqrt(dx * dx + dy * dy) - 1)
        } / CGFloat(points.count)
        guard deviation <= 0.12 else {
            return nil
        }
        let larger = max(box.width, box.height)
        if abs(box.width - box.height) <= 0.15 * larger {
            let side = (box.width + box.height) / 2
            return .ellipse(CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side))
        }
        return .ellipse(box)
    }

    /// Ecken eines geschlossenen Umrisses.
    ///
    /// Verarbeitung: Vereinfachen, den doppelten Schlusspunkt entfernen
    /// und Punkte streichen, an denen der Umriss fast geradeaus läuft
    /// (dort begann der Strich mitten auf einer Kante).
    ///
    /// - Parameters:
    ///   - points: Punkte des Strichs.
    ///   - diagonal: Diagonale des umschließenden Rechtecks.
    /// - Returns: Ecken in Zeichenreihenfolge.
    static func closedCorners(_ points: [CGPoint], diagonal: CGFloat) -> [CGPoint] {
        var corners = simplify(points + [points[0]], tolerance: 0.06 * diagonal)
        if corners.count > 1, distance(corners[0], corners[corners.count - 1]) <= 0.15 * diagonal {
            corners.removeLast()
        }
        var changed = true
        while changed, corners.count > 3 {
            changed = false
            for index in corners.indices {
                let previous = corners[(index + corners.count - 1) % corners.count]
                let next = corners[(index + 1) % corners.count]
                if angle(from: corners[index], to: previous, and: next) > 155.0 * .pi / 180 {
                    corners.remove(at: index)
                    changed = true
                    break
                }
            }
        }
        return corners
    }

    /// Prüft, ob vier Ecken ein achsparalleles Rechteck bilden.
    ///
    /// - Parameter corners: vier Ecken in Zeichenreihenfolge.
    /// - Returns: `true`, wenn alle Winkel etwa recht und alle Kanten etwa waagerecht oder senkrecht sind.
    static func isAxisAlignedRectangle(_ corners: [CGPoint]) -> Bool {
        for index in corners.indices {
            let previous = corners[(index + 3) % 4], current = corners[index], next = corners[(index + 1) % 4]
            let interior = angle(from: current, to: previous, and: next)
            if abs(interior - .pi / 2) > 25.0 * .pi / 180 {
                return false
            }
            let dx = abs(next.x - current.x), dy = abs(next.y - current.y)
            let slant = atan2(min(dx, dy), max(dx, dy))
            if slant > 20.0 * .pi / 180 {
                return false
            }
        }
        return true
    }

    // MARK: - Geometrie

    /// Entfernt unmittelbar wiederholte Punkte.
    ///
    /// - Parameter points: Punkte.
    /// - Returns: Punkte ohne direkte Wiederholungen.
    static func withoutRepeats(_ points: [CGPoint]) -> [CGPoint] {
        var result: [CGPoint] = []
        for point in points where result.last != point {
            result.append(point)
        }
        return result
    }

    /// Abstand zweier Punkte.
    ///
    /// - Parameters:
    ///   - first: erster Punkt.
    ///   - second: zweiter Punkt.
    /// - Returns: Abstand in Punkt.
    static func distance(_ first: CGPoint, _ second: CGPoint) -> CGFloat {
        hypot(second.x - first.x, second.y - first.y)
    }

    /// Länge eines Linienzugs.
    ///
    /// - Parameter points: Punkte des Linienzugs.
    /// - Returns: Summe der Teilstrecken.
    static func pathLength(_ points: [CGPoint]) -> CGFloat {
        zip(points, points.dropFirst()).reduce(0) { $0 + distance($1.0, $1.1) }
    }

    /// Umschließendes Rechteck.
    ///
    /// - Parameter points: Punkte (mindestens einer).
    /// - Returns: kleinstes achsparalleles Rechteck um alle Punkte.
    static func boundingBox(_ points: [CGPoint]) -> CGRect {
        let xs = points.map(\.x), ys = points.map(\.y)
        let minX = xs.min() ?? 0, minY = ys.min() ?? 0
        return CGRect(x: minX, y: minY, width: (xs.max() ?? 0) - minX, height: (ys.max() ?? 0) - minY)
    }

    /// Kreuzprodukt der Vektoren von `origin` zu den beiden Punkten.
    ///
    /// - Parameters:
    ///   - origin: gemeinsamer Ausgangspunkt.
    ///   - first: erster Punkt.
    ///   - second: zweiter Punkt.
    /// - Returns: positiv, wenn `second` links von der Richtung `origin → first` liegt (y nach unten: rechts).
    static func cross(_ origin: CGPoint, _ first: CGPoint, _ second: CGPoint) -> CGFloat {
        (first.x - origin.x) * (second.y - origin.y) - (first.y - origin.y) * (second.x - origin.x)
    }

    /// Abstand eines Punkts von der Geraden durch zwei Punkte.
    ///
    /// - Parameters:
    ///   - point: Punkt.
    ///   - start: erster Punkt der Geraden.
    ///   - end: zweiter Punkt der Geraden.
    /// - Returns: senkrechter Abstand; fallen die Geradenpunkte zusammen, der Abstand zu ihnen.
    static func distanceToLine(_ point: CGPoint, _ start: CGPoint, _ end: CGPoint) -> CGFloat {
        let length = distance(start, end)
        guard length > 0 else {
            return distance(point, start)
        }
        return abs(cross(start, end, point)) / length
    }

    /// Winkel am Scheitel zwischen zwei Schenkeln.
    ///
    /// - Parameters:
    ///   - vertex: Scheitel.
    ///   - first: Punkt auf dem ersten Schenkel.
    ///   - second: Punkt auf dem zweiten Schenkel.
    /// - Returns: Winkel von 0 bis π; 0, wenn ein Schenkel die Länge 0 hat.
    static func angle(from vertex: CGPoint, to first: CGPoint, and second: CGPoint) -> CGFloat {
        let a = CGPoint(x: first.x - vertex.x, y: first.y - vertex.y)
        let b = CGPoint(x: second.x - vertex.x, y: second.y - vertex.y)
        let lengths = hypot(a.x, a.y) * hypot(b.x, b.y)
        guard lengths > 0 else {
            return 0
        }
        return acos(min(max((a.x * b.x + a.y * b.y) / lengths, -1), 1))
    }

    /// Vereinfacht einen Linienzug auf seine markanten Punkte (Ramer-Douglas-Peucker).
    ///
    /// - Parameters:
    ///   - points: Punkte des Linienzugs.
    ///   - tolerance: größter zulässiger Abstand eines gestrichenen Punkts vom vereinfachten Zug.
    /// - Returns: vereinfachter Linienzug mit erstem und letztem Punkt.
    static func simplify(_ points: [CGPoint], tolerance: CGFloat) -> [CGPoint] {
        guard points.count > 2, let first = points.first, let last = points.last else {
            return points
        }
        var farthest = 0
        var maximum: CGFloat = 0
        for index in 1..<(points.count - 1) {
            let offset = first == last ? distance(points[index], first) : distanceToSegment(points[index], first, last)
            if offset > maximum {
                maximum = offset
                farthest = index
            }
        }
        guard maximum > tolerance else {
            return [first, last]
        }
        let left = simplify(Array(points[...farthest]), tolerance: tolerance)
        let right = simplify(Array(points[farthest...]), tolerance: tolerance)
        return left.dropLast() + right
    }

    /// Abstand eines Punkts von einer Strecke.
    ///
    /// - Parameters:
    ///   - point: Punkt.
    ///   - start: Anfang der Strecke.
    ///   - end: Ende der Strecke.
    /// - Returns: kürzester Abstand zur Strecke.
    static func distanceToSegment(_ point: CGPoint, _ start: CGPoint, _ end: CGPoint) -> CGFloat {
        let dx = end.x - start.x, dy = end.y - start.y
        let squared = dx * dx + dy * dy
        guard squared > 0 else {
            return distance(point, start)
        }
        let position = min(max(((point.x - start.x) * dx + (point.y - start.y) * dy) / squared, 0), 1)
        return distance(point, CGPoint(x: start.x + position * dx, y: start.y + position * dy))
    }
}

/// Punktfolgen für saubere Striche erkannter Formen.
public enum ShapeGeometry {
    /// Abstand der Punkte entlang einer Kante in Punkt.
    public static let spacing: CGFloat = 4
    /// Winkel der Pfeilspitze gegen den Schaft.
    static let arrowAngle: CGFloat = 28 * .pi / 180

    /// Linienzüge, die eine Form nachzeichnen.
    ///
    /// Jeder Linienzug wird zu einem eigenen Strich. Kanten sind dicht mit
    /// Punkten belegt und Ecken dreifach, damit die Glättung der
    /// Zeichenfläche die Ecken nicht abrundet.
    ///
    /// - Parameter shape: erkannte Form.
    /// - Returns: Linienzüge in Seitenkoordinaten.
    public static func outline(_ shape: RecognizedShape) -> [[CGPoint]] {
        switch shape {
        case .line(let from, let to):
            return [polyline([from, to])]
        case .arrow(let from, let to):
            let length = ShapeRecognizer.distance(from, to)
            let head = min(max(0.18 * length, 10), 28)
            let direction = atan2(from.y - to.y, from.x - to.x)
            let firstBarb = CGPoint(x: to.x + head * cos(direction + arrowAngle), y: to.y + head * sin(direction + arrowAngle))
            let secondBarb = CGPoint(x: to.x + head * cos(direction - arrowAngle), y: to.y + head * sin(direction - arrowAngle))
            return [polyline([from, to]), polyline([firstBarb, to, secondBarb])]
        case .rectangle(let rect):
            let corners = [
                CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY),
            ]
            return [polyline(corners + [corners[0]])]
        case .triangle(let first, let second, let third):
            return [polyline([first, second, third, first])]
        case .ellipse(let rect):
            let circumference = CGFloat.pi * (rect.width + rect.height) / 2
            let steps = max(Int(circumference / spacing), 24)
            return [(0...steps).map { step in
                let angle = 2 * CGFloat.pi * CGFloat(step) / CGFloat(steps)
                return CGPoint(x: rect.midX + rect.width / 2 * cos(angle), y: rect.midY + rect.height / 2 * sin(angle))
            }]
        }
    }

    /// Belegt einen Linienzug dicht mit Punkten und verdreifacht seine Eckpunkte.
    ///
    /// - Parameter corners: Eckpunkte des Linienzugs.
    /// - Returns: dichte Punktfolge.
    static func polyline(_ corners: [CGPoint]) -> [CGPoint] {
        var result: [CGPoint] = []
        for (start, end) in zip(corners, corners.dropFirst()) {
            result.append(contentsOf: [start, start, start])
            let length = ShapeRecognizer.distance(start, end)
            let steps = max(Int(length / spacing), 1)
            for step in 1..<max(steps, 2) where step < steps {
                let position = CGFloat(step) / CGFloat(steps)
                result.append(CGPoint(x: start.x + (end.x - start.x) * position, y: start.y + (end.y - start.y) * position))
            }
        }
        if let last = corners.last {
            result.append(contentsOf: [last, last, last])
        }
        return result
    }
}
