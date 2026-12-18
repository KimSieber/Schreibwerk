//
//  InkSelection.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.4)
//
//  Zweck: Regeln der eigenen Auswahl von Handschrift (SW-39) – welche
//  Striche eine gezeichnete Auswahllinie erfasst, und die Geometrie des
//  Rahmens um die Auswahl: Griffe, Verschieben, Größe ändern bei festem
//  Seitenverhältnis.
//
//  - `InkSelection.selects`: Ein Strich ist ausgewählt, wenn er überwiegend
//    in der Auswahllinie liegt – mehr als die Hälfte seiner Punkte.
//  - `InkSelection.hit`: Ein Tipp wählt den obersten Strich, der in
//    Reichweite liegt.
//  - `SelectionFrame`: Rahmen mit vier Eckgriffen; rechnet aus dem Weg
//    eines Griffs den neuen Rahmen und daraus die Abbildung, die auf die
//    Striche angewandt wird. Die Strichstärke ändert sich im selben
//    Verhältnis wie die Größe.
//
//  Abgrenzung: Der Kern kennt keine Zeichnungen; die App reicht die Punkte
//  der Striche herein und wendet die Abbildung selbst an.
//
//  Abhängigkeiten: Foundation, CoreGraphics.
//

import CoreGraphics
import Foundation

/// Regel der Auswahllinie.
public enum InkSelection {
    /// Kleinste Ausdehnung einer Auswahllinie in Punkt; darunter gilt sie als Tipp und wählt nichts.
    public static let minimumExtent: CGFloat = 8

    /// Prüft, ob ein Punkt in einer geschlossenen Linie liegt.
    ///
    /// Die Linie wird vom letzten zum ersten Punkt geschlossen; bei Überschneidungen gilt die Gerade-Ungerade-Regel.
    ///
    /// - Parameters:
    ///   - point: Punkt.
    ///   - outline: Punkte der Linie.
    /// - Returns: `true`, wenn der Punkt innen liegt.
    public static func contains(_ point: CGPoint, in outline: [CGPoint]) -> Bool {
        guard outline.count >= 3 else {
            return false
        }
        var isInside = false
        var previous = outline[outline.count - 1]
        for current in outline {
            if (current.y > point.y) != (previous.y > point.y) {
                let crossing = (previous.x - current.x) * (point.y - current.y) / (previous.y - current.y) + current.x
                if point.x < crossing {
                    isInside.toggle()
                }
            }
            previous = current
        }
        return isInside
    }

    /// Prüft, ob eine Auswahllinie groß genug ist, um etwas zu erfassen.
    ///
    /// - Parameter outline: Punkte der Linie.
    /// - Returns: `false` für einen Tipp oder einen Strich ohne Fläche.
    public static func isUsable(_ outline: [CGPoint]) -> Bool {
        guard outline.count >= 3, let box = bounds(of: outline) else {
            return false
        }
        return box.width >= minimumExtent && box.height >= minimumExtent
    }

    /// Kleinstes Rechteck um Punkte.
    ///
    /// - Parameter points: Punkte.
    /// - Returns: Rechteck oder `nil` ohne Punkte.
    public static func bounds(of points: [CGPoint]) -> CGRect? {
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

    /// Prüft, ob ein Strich überwiegend in der Auswahllinie liegt.
    ///
    /// - Parameters:
    ///   - points: Punkte des Strichs.
    ///   - outline: Punkte der Auswahllinie.
    /// - Returns: `true`, wenn mehr als die Hälfte der Punkte innen liegt.
    public static func selects(_ points: [CGPoint], outline: [CGPoint]) -> Bool {
        guard !points.isEmpty, isUsable(outline) else {
            return false
        }
        let inside = points.filter { contains($0, in: outline) }.count
        return inside * 2 > points.count
    }

    /// Abstand eines Punkts von einer Strecke.
    ///
    /// - Parameters:
    ///   - point: Punkt.
    ///   - start: Anfang der Strecke.
    ///   - end: Ende der Strecke.
    /// - Returns: kürzester Abstand in Punkt.
    public static func distance(from point: CGPoint, toSegment start: CGPoint, _ end: CGPoint) -> CGFloat {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let length = dx * dx + dy * dy
        guard length > 0 else {
            return hypot(point.x - start.x, point.y - start.y)
        }
        let part = min(max(((point.x - start.x) * dx + (point.y - start.y) * dy) / length, 0), 1)
        return hypot(point.x - (start.x + part * dx), point.y - (start.y + part * dy))
    }

    /// Strich, den ein Tipp trifft.
    ///
    /// - Parameters:
    ///   - point: Ort des Tipps.
    ///   - strokes: Punkte je Strich, in Zeichenreihenfolge.
    ///   - reach: Abstand, bis zu dem ein Strich als getroffen gilt.
    /// - Returns: Nummer des obersten (zuletzt gezeichneten) Strichs in Reichweite oder `nil`.
    public static func hit(_ point: CGPoint, in strokes: [[CGPoint]], reach: CGFloat) -> Int? {
        strokes.indices.reversed().first { index in
            let points = strokes[index]
            guard let box = bounds(of: points), box.insetBy(dx: -reach, dy: -reach).contains(point) else {
                return false
            }
            guard points.count > 1 else {
                return true
            }
            return zip(points, points.dropFirst()).contains { distance(from: point, toSegment: $0, $1) <= reach }
        }
    }

    /// Striche, die eine Auswahllinie erfasst.
    ///
    /// - Parameters:
    ///   - strokes: Punkte je Strich.
    ///   - outline: Punkte der Auswahllinie.
    /// - Returns: Nummern der erfassten Striche in ihrer Reihenfolge.
    public static func selected(_ strokes: [[CGPoint]], outline: [CGPoint]) -> [Int] {
        guard isUsable(outline), let box = bounds(of: outline) else {
            return []
        }
        return strokes.indices.filter { index in
            // Schneller Ausschluss: Ein Strich ganz außerhalb des Rechtecks der Linie liegt nie überwiegend darin.
            guard let own = bounds(of: strokes[index]), own.intersects(box.insetBy(dx: -1, dy: -1)) else {
                return false
            }
            return selects(strokes[index], outline: outline)
        }
    }
}

/// Ecke des Rahmens um eine Auswahl.
public enum SelectionCorner: String, CaseIterable, Sendable {
    /// Oben links.
    case topLeft
    /// Oben rechts.
    case topRight
    /// Unten links.
    case bottomLeft
    /// Unten rechts.
    case bottomRight

    /// Gegenüberliegende Ecke; sie bleibt beim Ändern der Größe stehen.
    public var opposite: SelectionCorner {
        switch self {
        case .topLeft:
            return .bottomRight
        case .topRight:
            return .bottomLeft
        case .bottomLeft:
            return .topRight
        case .bottomRight:
            return .topLeft
        }
    }
}

/// Rahmen um eine Auswahl: Griffe, Verschieben, Größe ändern.
public struct SelectionFrame: Equatable, Sendable {
    /// Rahmen in den Koordinaten des Blatts oder der Fläche.
    public var rect: CGRect

    /// Kleinste Seitenlänge, auf die sich eine Auswahl verkleinern lässt.
    public static let minimumSide: CGFloat = 12

    /// Legt den Rahmen an.
    ///
    /// - Parameter rect: Rahmen.
    public init(rect: CGRect) {
        self.rect = rect
    }

    /// Lage einer Ecke.
    ///
    /// - Parameter corner: Ecke.
    /// - Returns: Punkt der Ecke.
    public func point(_ corner: SelectionCorner) -> CGPoint {
        switch corner {
        case .topLeft:
            return CGPoint(x: rect.minX, y: rect.minY)
        case .topRight:
            return CGPoint(x: rect.maxX, y: rect.minY)
        case .bottomLeft:
            return CGPoint(x: rect.minX, y: rect.maxY)
        case .bottomRight:
            return CGPoint(x: rect.maxX, y: rect.maxY)
        }
    }

    /// Griff an einem Punkt.
    ///
    /// - Parameters:
    ///   - location: Punkt in den Koordinaten des Rahmens.
    ///   - reach: Abstand, bis zu dem ein Griff als getroffen gilt.
    /// - Returns: nächstgelegene Ecke innerhalb der Reichweite oder `nil`.
    public func corner(at location: CGPoint, reach: CGFloat) -> SelectionCorner? {
        let hits = SelectionCorner.allCases.map { corner -> (SelectionCorner, CGFloat) in
            let point = point(corner)
            return (corner, hypot(point.x - location.x, point.y - location.y))
        }
        return hits.filter { $0.1 <= reach }.min { $0.1 < $1.1 }?.0
    }

    /// Verschobener Rahmen.
    ///
    /// - Parameters:
    ///   - translation: Weg.
    ///   - limits: Bereich, in dem der Rahmen bleiben muss, oder `nil` (Fläche ohne Grenzen).
    /// - Returns: Rahmen am neuen Ort; an den Grenzen hält er an.
    public func moved(by translation: CGSize, within limits: CGRect? = nil) -> SelectionFrame {
        var moved = rect.offsetBy(dx: translation.width, dy: translation.height)
        if let limits {
            moved.origin.x = min(max(moved.minX, limits.minX), max(limits.maxX - moved.width, limits.minX))
            moved.origin.y = min(max(moved.minY, limits.minY), max(limits.maxY - moved.height, limits.minY))
        }
        return SelectionFrame(rect: moved)
    }

    /// Rahmen nach dem Ziehen an einer Ecke; das Seitenverhältnis bleibt, die gegenüberliegende Ecke steht.
    ///
    /// - Parameters:
    ///   - corner: gezogene Ecke.
    ///   - location: neuer Ort des Griffs.
    ///   - limits: Bereich, in dem der Rahmen bleiben muss, oder `nil`.
    /// - Returns: neuer Rahmen; nie kleiner als `minimumSide` an der kürzeren Seite (ein schon kleinerer Rahmen behält mindestens seine Größe) und nie über die Grenzen hinaus.
    public func resized(dragging corner: SelectionCorner, to location: CGPoint, within limits: CGRect? = nil) -> SelectionFrame {
        guard rect.width > 0, rect.height > 0 else {
            return self
        }
        let anchor = point(corner.opposite)
        // Der Griff folgt dem Finger entlang der Diagonale: Es gilt der Anteil des Wegs in ihrer Richtung. So lässt
        // sich auch ein flacher Rahmen (eine Zeile, ein gerader Strich) durch Ziehen entlang seiner langen Seite ändern.
        let grip = point(corner)
        let diagonal = CGPoint(x: grip.x - anchor.x, y: grip.y - anchor.y)
        let way = CGPoint(x: location.x - anchor.x, y: location.y - anchor.y)
        let wanted = max((way.x * diagonal.x + way.y * diagonal.y) / (diagonal.x * diagonal.x + diagonal.y * diagonal.y), 0)
        var factor = max(wanted, smallestFactor)
        if let limits {
            let roomX = corner == .topLeft || corner == .bottomLeft ? anchor.x - limits.minX : limits.maxX - anchor.x
            let roomY = corner == .topLeft || corner == .topRight ? anchor.y - limits.minY : limits.maxY - anchor.y
            factor = min(factor, max(roomX, 0) / rect.width, max(roomY, 0) / rect.height)
        }
        let size = CGSize(width: rect.width * factor, height: rect.height * factor)
        let x = corner == .topLeft || corner == .bottomLeft ? anchor.x - size.width : anchor.x
        let y = corner == .topLeft || corner == .topRight ? anchor.y - size.height : anchor.y
        return SelectionFrame(rect: CGRect(origin: CGPoint(x: x, y: y), size: size))
    }

    /// Kleinstes zulässiges Verhältnis beim Verkleinern.
    ///
    /// Die kürzere Seite bleibt mindestens `minimumSide`. Liegt sie schon darunter (ein einzelner gerader
    /// Strich), gilt die Grenze für die längere Seite, doppelt bemessen – der Rahmen wird nie zwangsweise größer.
    var smallestFactor: CGFloat {
        let short = min(rect.width, rect.height)
        guard short < Self.minimumSide else {
            return Self.minimumSide / short
        }
        return min(2 * Self.minimumSide / max(rect.width, rect.height), 1)
    }

    /// Rahmen, um seine Mitte vergrößert oder verkleinert (Bedienungshilfen).
    ///
    /// - Parameters:
    ///   - factor: Verhältnis der neuen zur alten Größe.
    ///   - limits: Bereich, in dem der Rahmen bleiben muss, oder `nil`.
    /// - Returns: neuer Rahmen mit gleichem Seitenverhältnis; nie kleiner als `minimumSide` an der kürzeren Seite, nie größer als die Grenzen.
    public func scaled(by factor: CGFloat, within limits: CGRect? = nil) -> SelectionFrame {
        guard rect.width > 0, rect.height > 0, factor > 0 else {
            return self
        }
        var applied = max(factor, smallestFactor)
        if let limits {
            applied = min(applied, limits.width / rect.width, limits.height / rect.height)
        }
        let size = CGSize(width: rect.width * applied, height: rect.height * applied)
        let scaled = SelectionFrame(rect: CGRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2, width: size.width, height: size.height))
        return scaled.moved(by: .zero, within: limits)
    }

    /// Abbildung, die den Inhalt dieses Rahmens in einen anderen überführt.
    ///
    /// - Parameter target: Zielrahmen (gleiches Seitenverhältnis oder nur verschoben).
    /// - Returns: Abbildung für die Punkte der Striche.
    public func transform(to target: SelectionFrame) -> CGAffineTransform {
        guard rect.width > 0, rect.height > 0 else {
            return CGAffineTransform(translationX: target.rect.minX - rect.minX, y: target.rect.minY - rect.minY)
        }
        let scaleX = target.rect.width / rect.width
        let scaleY = target.rect.height / rect.height
        return CGAffineTransform(translationX: target.rect.minX, y: target.rect.minY)
            .scaledBy(x: scaleX, y: scaleY)
            .translatedBy(x: -rect.minX, y: -rect.minY)
    }

    /// Verhältnis, in dem sich die Strichstärke ändert, wenn der Inhalt in einen anderen Rahmen überführt wird.
    ///
    /// - Parameter target: Zielrahmen.
    /// - Returns: Faktor; 1 beim bloßen Verschieben.
    public func widthFactor(to target: SelectionFrame) -> CGFloat {
        guard rect.width > 0 else {
            return 1
        }
        return target.rect.width / rect.width
    }
}
