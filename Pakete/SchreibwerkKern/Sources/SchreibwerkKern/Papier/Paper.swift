//
//  Paper.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Papier einer Seite – Lineatur (blanko, liniert, kariert,
//  gepunktet) und Format (A4 hoch/quer, A5, Letter, Quadrat) – sowie die
//  Berechnung des Linienmusters als reine Geometrie. Die Oberfläche
//  zeichnet das Muster nur noch; dasselbe Muster geht in den PDF-Export.
//
//  Abhängigkeiten: Foundation, CoreGraphics.
//

import CoreGraphics
import Foundation

/// Lineatur einer Seite.
public enum PaperStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Ohne Linien.
    case blank
    /// Waagerechte Schreiblinien.
    case lined
    /// Kästchen (5 mm).
    case squared
    /// Punktraster (5 mm).
    case dotted

    /// Kennung für Listen.
    public var id: String { rawValue }
}

/// Format einer Seite. Maße in Punkt (1/72 Zoll), wie im PDF.
public enum PaperFormat: String, Codable, CaseIterable, Identifiable, Sendable {
    /// DIN A4 hochkant.
    case a4Portrait
    /// DIN A4 quer.
    case a4Landscape
    /// DIN A5 hochkant.
    case a5Portrait
    /// US Letter hochkant.
    case letterPortrait
    /// Quadratisches Blatt.
    case square

    /// Kennung für Listen.
    public var id: String { rawValue }

    /// Seitengröße in Punkt.
    public var size: CGSize {
        switch self {
        case .a4Portrait: return CGSize(width: 595, height: 842)
        case .a4Landscape: return CGSize(width: 842, height: 595)
        case .a5Portrait: return CGSize(width: 420, height: 595)
        case .letterPortrait: return CGSize(width: 612, height: 792)
        case .square: return CGSize(width: 700, height: 700)
        }
    }
}

/// Gerade Linie des Papiermusters.
public struct PaperSegment: Equatable, Sendable {
    /// Anfangspunkt in Seitenkoordinaten.
    public let start: CGPoint
    /// Endpunkt in Seitenkoordinaten.
    public let end: CGPoint

    /// Legt eine Linie an.
    ///
    /// - Parameters:
    ///   - start: Anfangspunkt.
    ///   - end: Endpunkt.
    public init(start: CGPoint, end: CGPoint) {
        self.start = start
        self.end = end
    }
}

/// Muster eines Papiers: Linien und Punkte in Seitenkoordinaten.
public struct PaperPattern: Equatable, Sendable {
    /// Linien (Schreiblinien, Kästchen).
    public let segments: [PaperSegment]
    /// Punkte (Punktraster).
    public let dots: [CGPoint]

    /// Legt ein Muster an.
    ///
    /// - Parameters:
    ///   - segments: Linien des Musters.
    ///   - dots: Punkte des Musters.
    public init(segments: [PaperSegment] = [], dots: [CGPoint] = []) {
        self.segments = segments
        self.dots = dots
    }
}

/// Berechnet das Muster eines Papiers.
public enum PaperRuling {
    /// Abstand der Schreiblinien in Punkt (rund 8,5 mm).
    public static let lineSpacing: CGFloat = 24
    /// Rasterweite von Kästchen und Punkten in Punkt (5 mm).
    public static let gridSpacing: CGFloat = 5 * 72 / 25.4
    /// Freier Kopfbereich über der ersten Schreiblinie in Punkt.
    public static let topMargin: CGFloat = 48
    /// Freier Fußbereich unter der letzten Schreiblinie in Punkt.
    public static let bottomMargin: CGFloat = 24

    /// Liefert das Muster für eine Lineatur auf einer Seitengröße.
    ///
    /// Verarbeitung: Schreiblinien laufen über die ganze Breite zwischen
    /// Kopf- und Fußbereich; Kästchen überziehen die ganze Seite; Punkte
    /// sitzen auf den inneren Kreuzungen des Rasters.
    ///
    /// - Parameters:
    ///   - style: Lineatur.
    ///   - size: Seitengröße in Punkt.
    /// - Returns: Linien und Punkte in Seitenkoordinaten; bei `blank`
    ///   oder leerer Seite ein leeres Muster.
    public static func pattern(style: PaperStyle, size: CGSize) -> PaperPattern {
        guard size.width > 0, size.height > 0 else {
            return PaperPattern()
        }
        switch style {
        case .blank:
            return PaperPattern()
        case .lined:
            let rows = positions(from: topMargin, to: size.height - bottomMargin, step: lineSpacing)
            return PaperPattern(segments: rows.map { y in
                PaperSegment(start: CGPoint(x: 0, y: y), end: CGPoint(x: size.width, y: y))
            })
        case .squared:
            let rows = positions(from: gridSpacing, to: size.height - 1, step: gridSpacing)
            let columns = positions(from: gridSpacing, to: size.width - 1, step: gridSpacing)
            let horizontal = rows.map { y in
                PaperSegment(start: CGPoint(x: 0, y: y), end: CGPoint(x: size.width, y: y))
            }
            let vertical = columns.map { x in
                PaperSegment(start: CGPoint(x: x, y: 0), end: CGPoint(x: x, y: size.height))
            }
            return PaperPattern(segments: horizontal + vertical)
        case .dotted:
            let rows = positions(from: gridSpacing, to: size.height - 1, step: gridSpacing)
            let columns = positions(from: gridSpacing, to: size.width - 1, step: gridSpacing)
            var dots: [CGPoint] = []
            dots.reserveCapacity(rows.count * columns.count)
            for y in rows {
                for x in columns {
                    dots.append(CGPoint(x: x, y: y))
                }
            }
            return PaperPattern(dots: dots)
        }
    }

    /// Gleichmäßig verteilte Positionen in einem Bereich.
    ///
    /// - Parameters:
    ///   - start: erste Position.
    ///   - end: letzte zulässige Position (einschließlich).
    ///   - step: Abstand zwischen den Positionen (größer als 0).
    /// - Returns: Positionen von `start` bis höchstens `end`.
    static func positions(from start: CGFloat, to end: CGFloat, step: CGFloat) -> [CGFloat] {
        guard step > 0, end >= start else {
            return []
        }
        let count = Int(((end - start) / step).rounded(.down)) + 1
        return (0..<count).map { start + CGFloat($0) * step }
    }
}
