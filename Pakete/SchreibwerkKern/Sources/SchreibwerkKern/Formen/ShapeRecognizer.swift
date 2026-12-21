//
//  ShapeRecognizer.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 20.12.2026 (v0.5.1: geschlossene Formen über den Vergleich der Passgenauigkeit, schräge Rechtecke und Ellipsen, SW-50)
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
//  - Geschlossener Strich (seit 0.5.1, SW-50): Häkchen am Anfang und ein
//    Überlappen am Schluss werden abgeschnitten, der Umriss gleichmäßig
//    mit Punkten belegt. Dann werden Rechteck, Ellipse und Dreieck an den
//    Umriss angepasst – Rechteck und Ellipse in beliebiger Lage –, und
//    die Form gewinnt, von der die Punkte im Mittel am wenigsten
//    abweichen. Runde Ecken machen so aus einem Rechteck keine Ellipse.
//    Eine geringe Schräglage (bis 12 Grad) wird gerade gerichtet.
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
    /// Schräg liegendes Rechteck: das Rechteck, um seine Mitte um den Winkel gedreht (Bogenmaß).
    case tiltedRectangle(CGRect, angle: CGFloat)
    /// Schräg liegende Ellipse: die Ellipse im Rechteck, um ihre Mitte um den Winkel gedreht (Bogenmaß).
    case tiltedEllipse(CGRect, angle: CGFloat)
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
        guard points.count >= 2 else {
            return nil
        }
        let length = pathLength(points)
        guard length >= minimumLength else {
            return nil
        }
        let box = boundingBox(points)
        let diagonal = hypot(box.width, box.height)
        if let loop = closedLoop(points, length: length, diagonal: diagonal) {
            return closedShape(loop)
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

    /// Anzahl der Punkte, auf die ein geschlossener Umriss für das Anpassen gleichmäßig verteilt wird.
    static let loopSamples = 120
    /// Größter mittlerer Abstand der Punkte vom Rechteck, im Verhältnis zur halben mittleren Seitenlänge.
    static let rectangleLimit: CGFloat = 0.075
    /// Größte mittlere Abweichung der Punkte von der Ellipse, im Verhältnis zum Halbmesser.
    static let ellipseLimit: CGFloat = 0.085
    /// Größter mittlerer Abstand der Punkte vom Dreieck, im Verhältnis zur halben mittleren Ausdehnung.
    static let triangleLimit: CGFloat = 0.075
    /// Schräglage, unterhalb derer eine Form gerade ausgerichtet wird (12 Grad).
    static let snapTilt: CGFloat = 12 * .pi / 180
    /// Größter Abstand zwischen Anfang und Ende eines Umrisses, im Verhältnis zur Diagonale, bis zu dem er als sauber geschlossen gilt.
    static let closingDistance: CGFloat = 0.14

    /// Prüft, ob ein Strich einen geschlossenen Umriss beschreibt, und liefert diesen Umriss.
    ///
    /// Verarbeitung: Gesucht wird die Stelle, an der das Ende des Strichs seinem Anfang am nächsten kommt. Was davor
    /// und danach liegt – ein Häkchen beim Ansetzen, ein Überlappen am Schluss –, wird abgeschnitten. Kommt das Ende
    /// dem Anfang nicht so nah, gilt die großzügigere Regel für nicht ganz geschlossene Umrisse.
    ///
    /// - Parameters:
    ///   - points: Punkte des Strichs.
    ///   - length: Länge des Strichs.
    ///   - diagonal: Diagonale des umschließenden Rechtecks.
    /// - Returns: Umriss aus gleichmäßig verteilten Punkten (ohne wiederholten Schlusspunkt) oder `nil` bei einem offenen Strich.
    static func closedLoop(_ points: [CGPoint], length: CGFloat, diagonal: CGFloat) -> [CGPoint]? {
        guard points.count >= 4, diagonal > 0, let first = points.first, let last = points.last else {
            return nil
        }
        var travelled: [CGFloat] = [0]
        for (start, end) in zip(points, points.dropFirst()) {
            travelled.append((travelled.last ?? 0) + distance(start, end))
        }
        let head = points.indices.filter { travelled[$0] <= 0.25 * length }
        let tail = points.indices.filter { travelled[$0] >= 0.75 * length }
        var best = (gap: CGFloat.greatestFiniteMagnitude, from: 0, to: points.count - 1)
        for start in head {
            for end in tail where distance(points[start], points[end]) < best.gap {
                best = (distance(points[start], points[end]), start, end)
            }
        }
        if best.gap <= closingDistance * diagonal {
            return resampled(Array(points[best.from...best.to]), count: loopSamples)
        }
        let gap = distance(first, last)
        if gap <= 0.2 * length, gap <= 0.4 * diagonal {
            return resampled(points, count: loopSamples)
        }
        return nil
    }

    /// Verteilt Punkte gleichmäßig auf einem geschlossenen Umriss.
    ///
    /// - Parameters:
    ///   - points: Punkte des Umrisses; der Schluss zum ersten Punkt wird ergänzt.
    ///   - count: Anzahl der Punkte.
    /// - Returns: Punkte in gleichem Abstand entlang des Umrisses.
    static func resampled(_ points: [CGPoint], count: Int) -> [CGPoint] {
        let closed = points + [points[0]]
        let total = pathLength(closed)
        guard total > 0, count > 0 else {
            return points
        }
        let step = total / CGFloat(count)
        var result: [CGPoint] = []
        var index = 0
        var covered: CGFloat = 0
        for sample in 0..<count {
            let target = CGFloat(sample) * step
            while index < closed.count - 2, covered + distance(closed[index], closed[index + 1]) < target {
                covered += distance(closed[index], closed[index + 1])
                index += 1
            }
            let segment = distance(closed[index], closed[index + 1])
            let position = segment > 0 ? min(max((target - covered) / segment, 0), 1) : 0
            result.append(CGPoint(
                x: closed[index].x + (closed[index + 1].x - closed[index].x) * position,
                y: closed[index].y + (closed[index + 1].y - closed[index].y) * position
            ))
        }
        return result
    }

    /// Erkennt Dreieck, Rechteck oder Ellipse in einem geschlossenen Umriss.
    ///
    /// Verarbeitung: Jede der drei Formen wird an den Umriss angepasst; gemessen wird, wie weit die Punkte im Mittel
    /// von der angepassten Form abliegen, im Verhältnis zu ihrer Größe und zur Schwelle der Form. Die Form mit dem
    /// kleinsten Wert gewinnt. Liegt keine unter ihrer Schwelle, bleibt der Strich, wie er ist.
    ///
    /// - Parameter loop: Umriss aus gleichmäßig verteilten Punkten.
    /// - Returns: Form oder `nil`.
    static func closedShape(_ loop: [CGPoint]) -> RecognizedShape? {
        var candidates: [(score: CGFloat, shape: RecognizedShape)] = []
        if let fit = fitRectangle(loop) {
            candidates.append((fit.error / rectangleLimit, fit.shape))
        }
        if let fit = fitEllipse(loop) {
            candidates.append((fit.error / ellipseLimit, fit.shape))
        }
        if let fit = fitTriangle(loop) {
            candidates.append((fit.error / triangleLimit, fit.shape))
        }
        guard let best = candidates.min(by: { $0.score < $1.score }), best.score <= 1 else {
            return nil
        }
        return best.shape
    }

    /// Punkte in einem um die Mitte gedrehten Bezugssystem.
    ///
    /// - Parameters:
    ///   - points: Punkte.
    ///   - angle: Winkel des Bezugssystems im Bogenmaß.
    ///   - center: Ursprung.
    /// - Returns: Punkte bezogen auf den Ursprung, um `-angle` gedreht.
    static func local(_ points: [CGPoint], angle: CGFloat, center: CGPoint) -> [CGPoint] {
        let cosine = cos(angle), sine = sin(angle)
        return points.map { point in
            let dx = point.x - center.x, dy = point.y - center.y
            return CGPoint(x: dx * cosine + dy * sine, y: -dx * sine + dy * cosine)
        }
    }

    /// Ort der Seite zu einem Punkt des gedrehten Bezugssystems.
    ///
    /// - Parameters:
    ///   - point: Punkt im Bezugssystem.
    ///   - angle: Winkel des Bezugssystems.
    ///   - center: Ursprung.
    /// - Returns: Punkt in Seitenkoordinaten.
    static func global(_ point: CGPoint, angle: CGFloat, center: CGPoint) -> CGPoint {
        let cosine = cos(angle), sine = sin(angle)
        return CGPoint(x: center.x + point.x * cosine - point.y * sine, y: center.y + point.x * sine + point.y * cosine)
    }

    /// Schwerpunkt von Punkten.
    ///
    /// - Parameter points: Punkte (mindestens einer).
    /// - Returns: Mittel der Koordinaten.
    static func centroid(_ points: [CGPoint]) -> CGPoint {
        let count = CGFloat(max(points.count, 1))
        return CGPoint(x: points.reduce(0) { $0 + $1.x } / count, y: points.reduce(0) { $0 + $1.y } / count)
    }

    /// Ausdehnung von Punkten, ohne einzelne Ausreißer (ein Häkchen am Anfang, ein Schwung über die Ecke hinaus).
    ///
    /// - Parameters:
    ///   - points: Punkte.
    ///   - trim: Anteil der Punkte, der an jedem Rand außer Acht bleibt.
    /// - Returns: Rechteck um die verbleibenden Punkte.
    static func extent(_ points: [CGPoint], trim: CGFloat) -> CGRect {
        let xs = points.map(\.x).sorted(), ys = points.map(\.y).sorted()
        let skip = min(Int(CGFloat(points.count) * trim), max(points.count / 2 - 1, 0))
        let minX = xs[skip], maxX = xs[xs.count - 1 - skip], minY = ys[skip], maxY = ys[ys.count - 1 - skip]
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// Passt ein Rechteck beliebiger Lage an einen Umriss an.
    ///
    /// Verarbeitung: Für jede Lage zwischen 0 und 90 Grad wird das umschließende Rechteck gebildet und gemessen, wie
    /// weit die Punkte im Mittel von seinem Rand abliegen. Die beste Lage wird fein nachgesucht. Jede der vier Seiten
    /// muss vom Umriss belegt sein – ein „U“ ist kein Rechteck. Eine geringe Schräglage wird gerade gerichtet.
    ///
    /// - Parameter loop: Umriss aus gleichmäßig verteilten Punkten.
    /// - Returns: Rechteck und mittlerer Abstand im Verhältnis zur halben mittleren Seitenlänge, oder `nil`.
    static func fitRectangle(_ loop: [CGPoint]) -> (shape: RecognizedShape, error: CGFloat)? {
        let center = centroid(loop)
        var best: (error: CGFloat, angle: CGFloat, box: CGRect)?
        /// Misst eine Lage.
        func measure(_ angle: CGFloat) {
            let points = local(loop, angle: angle, center: center)
            let box = extent(points, trim: 0.02)
            guard box.width > 0, box.height > 0 else {
                return
            }
            let total = points.reduce(CGFloat(0)) { sum, point in
                let dx = abs(point.x - box.midX) - box.width / 2, dy = abs(point.y - box.midY) - box.height / 2
                return sum + (dx < 0 && dy < 0 ? min(-dx, -dy) : hypot(max(dx, 0), max(dy, 0)))
            }
            let error = total / CGFloat(points.count) / ((box.width + box.height) / 4)
            if best == nil || error < (best?.error ?? 0) {
                best = (error, angle, box)
            }
        }
        for step in 0..<30 {
            measure(CGFloat(step) * 3 * .pi / 180)
        }
        let coarse = best?.angle ?? 0
        for step in -5...5 where step != 0 {
            measure(coarse + CGFloat(step) * 0.5 * .pi / 180)
        }
        guard let fit = best, min(fit.box.width, fit.box.height) >= 8,
              max(fit.box.width, fit.box.height) <= 12 * min(fit.box.width, fit.box.height) else {
            return nil
        }
        let points = local(loop, angle: fit.angle, center: center)
        guard coversAllSides(points, of: fit.box) else {
            return nil
        }
        // Lage auf −45 … 45 Grad bringen; jenseits davon tauschen Breite und Höhe.
        var angle = fit.angle, size = fit.box.size
        if angle > .pi / 4 {
            angle -= .pi / 2
            size = CGSize(width: size.height, height: size.width)
        }
        let middle = global(CGPoint(x: fit.box.midX, y: fit.box.midY), angle: fit.angle, center: center)
        let rect = CGRect(x: middle.x - size.width / 2, y: middle.y - size.height / 2, width: size.width, height: size.height)
        return (abs(angle) <= snapTilt ? .rectangle(rect) : .tiltedRectangle(rect, angle: angle), fit.error)
    }

    /// Prüft, ob alle vier Seiten eines Rechtecks vom Umriss belegt sind.
    ///
    /// - Parameters:
    ///   - points: Punkte im Bezugssystem des Rechtecks.
    ///   - box: Rechteck.
    /// - Returns: `true`, wenn an jeder Seite mindestens sieben von zehn Abschnitten einen Punkt in der Nähe haben.
    static func coversAllSides(_ points: [CGPoint], of box: CGRect) -> Bool {
        var covered = Array(repeating: Set<Int>(), count: 4)
        let reach = 0.2 * min(box.width, box.height)
        for point in points {
            let along = (x: (point.x - box.minX) / box.width, y: (point.y - box.minY) / box.height)
            let sides: [(offset: CGFloat, position: CGFloat)] = [
                (abs(point.y - box.minY), along.x), (abs(point.x - box.maxX), along.y),
                (abs(point.y - box.maxY), along.x), (abs(point.x - box.minX), along.y),
            ]
            for (index, side) in sides.enumerated() where side.offset <= reach && side.position >= 0 && side.position <= 1 {
                covered[index].insert(min(Int(side.position * 10), 9))
            }
        }
        return covered.allSatisfy { $0.count >= 7 }
    }

    /// Passt eine Ellipse beliebiger Lage an einen Umriss an.
    ///
    /// Verarbeitung: Die Lage folgt der Hauptrichtung der Punkte; ist der Umriss fast rund, gibt es keine. Die
    /// Halbachsen ergeben sich aus der Ausdehnung in dieser Lage. Gemessen wird die mittlere Abweichung der Punkte vom
    /// Rand der Ellipse. Fast gleiche Achsen ergeben einen Kreis, eine geringe Schräglage wird gerade gerichtet.
    ///
    /// - Parameter loop: Umriss aus gleichmäßig verteilten Punkten.
    /// - Returns: Ellipse und mittlere Abweichung im Verhältnis zum Halbmesser, oder `nil`.
    static func fitEllipse(_ loop: [CGPoint]) -> (shape: RecognizedShape, error: CGFloat)? {
        let center = centroid(loop)
        let count = CGFloat(loop.count)
        let sxx = loop.reduce(CGFloat(0)) { $0 + ($1.x - center.x) * ($1.x - center.x) } / count
        let syy = loop.reduce(CGFloat(0)) { $0 + ($1.y - center.y) * ($1.y - center.y) } / count
        let sxy = loop.reduce(CGFloat(0)) { $0 + ($1.x - center.x) * ($1.y - center.y) } / count
        let spread = sqrt((sxx - syy) * (sxx - syy) + 4 * sxy * sxy)
        let major = (sxx + syy + spread) / 2, minor = (sxx + syy - spread) / 2
        guard minor > 0 else {
            return nil
        }
        // Fast rund: Die Hauptrichtung ist zufällig; gerechnet wird ohne Drehung.
        var angle = major / minor < 1.45 ? 0 : 0.5 * atan2(2 * sxy, sxx - syy)
        if abs(angle) <= snapTilt {
            angle = 0
        } else if abs(abs(angle) - .pi / 2) <= snapTilt {
            angle = .pi / 2
        }
        let points = local(loop, angle: angle, center: center)
        let box = extent(points, trim: 0)
        guard box.width >= 8, box.height >= 8 else {
            return nil
        }
        let error = points.reduce(CGFloat(0)) { sum, point in
            let dx = (point.x - box.midX) / (box.width / 2), dy = (point.y - box.midY) / (box.height / 2)
            return sum + abs(sqrt(dx * dx + dy * dy) - 1)
        } / count
        let middle = global(CGPoint(x: box.midX, y: box.midY), angle: angle, center: center)
        var size = box.size
        if angle == .pi / 2 {
            size = CGSize(width: size.height, height: size.width)
            angle = 0
        }
        if abs(size.width - size.height) <= 0.15 * max(size.width, size.height) {
            let side = (size.width + size.height) / 2
            return (.ellipse(CGRect(x: middle.x - side / 2, y: middle.y - side / 2, width: side, height: side)), error)
        }
        let rect = CGRect(x: middle.x - size.width / 2, y: middle.y - size.height / 2, width: size.width, height: size.height)
        return (angle == 0 ? .ellipse(rect) : .tiltedEllipse(rect, angle: angle), error)
    }

    /// Passt ein Dreieck an einen Umriss an.
    ///
    /// - Parameter loop: Umriss aus gleichmäßig verteilten Punkten.
    /// - Returns: Dreieck aus den drei Ecken des Umrisses und mittlerer Abstand der Punkte von seinen Kanten, im
    ///   Verhältnis zur halben mittleren Ausdehnung; `nil`, wenn der Umriss nicht genau drei Ecken hat.
    static func fitTriangle(_ loop: [CGPoint]) -> (shape: RecognizedShape, error: CGFloat)? {
        let box = boundingBox(loop)
        let corners = closedCorners(loop, diagonal: hypot(box.width, box.height))
        guard corners.count == 3, box.width + box.height > 0 else {
            return nil
        }
        let total = loop.reduce(CGFloat(0)) { sum, point in
            sum + min(
                distanceToSegment(point, corners[0], corners[1]), distanceToSegment(point, corners[1], corners[2]),
                distanceToSegment(point, corners[2], corners[0])
            )
        }
        return (.triangle(corners[0], corners[1], corners[2]), total / CGFloat(loop.count) / ((box.width + box.height) / 4))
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
        case .tiltedRectangle(let rect, let angle):
            return rotated(outline(.rectangle(rect)), by: angle, around: CGPoint(x: rect.midX, y: rect.midY))
        case .tiltedEllipse(let rect, let angle):
            return rotated(outline(.ellipse(rect)), by: angle, around: CGPoint(x: rect.midX, y: rect.midY))
        case .ellipse(let rect):
            let circumference = CGFloat.pi * (rect.width + rect.height) / 2
            let steps = max(Int(circumference / spacing), 24)
            return [(0...steps).map { step in
                let angle = 2 * CGFloat.pi * CGFloat(step) / CGFloat(steps)
                return CGPoint(x: rect.midX + rect.width / 2 * cos(angle), y: rect.midY + rect.height / 2 * sin(angle))
            }]
        }
    }

    /// Dreht Linienzüge um einen Punkt.
    ///
    /// - Parameters:
    ///   - outline: Linienzüge.
    ///   - angle: Drehwinkel im Bogenmaß; 0 lässt die Punkte unverändert.
    ///   - center: Drehpunkt.
    /// - Returns: gedrehte Linienzüge.
    public static func rotated(_ outline: [[CGPoint]], by angle: CGFloat, around center: CGPoint) -> [[CGPoint]] {
        guard angle != 0 else {
            return outline
        }
        let cosine = cos(angle), sine = sin(angle)
        return outline.map { line in
            line.map { point in
                let dx = point.x - center.x, dy = point.y - center.y
                return CGPoint(x: center.x + dx * cosine - dy * sine, y: center.y + dx * sine + dy * cosine)
            }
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
