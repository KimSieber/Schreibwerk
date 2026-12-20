//
//  ShapeAssist.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 20.12.2026 (v0.4.3: Striche auch entlang von Linienzügen einer Form, die dem Stift gefolgt ist – SW-44)
//
//  Zweck: Brücke zwischen der Formenerkennung des Kerns und PencilKit.
//  Liest die Punkte des zuletzt gezeichneten Strichs, lässt die Form
//  erkennen und baut daraus saubere Striche in derselben Tinte.
//
//  Abhängigkeiten: PencilKit, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import PencilKit
import SchreibwerkKern

/// Ersetzt handgezeichnete Striche durch erkannte Formen.
nonisolated enum ShapeAssist {
    /// Abstand in Punkt, in dem ein Strich für die Erkennung abgetastet wird.
    static let samplingDistance: CGFloat = 4

    /// Punkte eines Strichs in Seitenkoordinaten.
    ///
    /// - Parameter stroke: Strich.
    /// - Returns: Punkte entlang des Strichs in gleichmäßigem Abstand.
    static func points(of stroke: PKStroke) -> [CGPoint] {
        stroke.path.interpolatedPoints(by: .distance(samplingDistance)).map { $0.location.applying(stroke.transform) }
    }

    /// Baut saubere Striche für eine Form in der Tinte einer Vorlage.
    ///
    /// - Parameters:
    ///   - shape: erkannte Form.
    ///   - template: handgezeichneter Strich, dessen Tinte und Strichstärke übernommen werden.
    /// - Returns: Striche, die die Form nachzeichnen.
    static func strokes(for shape: RecognizedShape, like template: PKStroke) -> [PKStroke] {
        strokes(forOutline: ShapeGeometry.outline(shape), like: template)
    }

    /// Baut saubere Striche entlang gegebener Linienzüge in der Tinte einer Vorlage.
    ///
    /// - Parameters:
    ///   - outline: Linienzüge einer Form – auch einer, die dem Stift gefolgt ist (gedreht, vergrößert).
    ///   - template: handgezeichneter Strich, dessen Tinte und Strichstärke übernommen werden.
    /// - Returns: je Linienzug ein Strich.
    static func strokes(forOutline outline: [[CGPoint]], like template: PKStroke) -> [PKStroke] {
        let samples = Array(template.path)
        let count = CGFloat(max(samples.count, 1))
        let width = samples.reduce(CGFloat(0)) { $0 + $1.size.width } / count
        let height = samples.reduce(CGFloat(0)) { $0 + $1.size.height } / count
        let size = CGSize(width: max(width, 1), height: max(height, 1))
        let reference = samples.first
        return outline.map { line in
            let controlPoints = line.enumerated().map { index, location in
                PKStrokePoint(
                    location: location, timeOffset: TimeInterval(index) * 0.005, size: size,
                    opacity: reference?.opacity ?? 1, force: reference?.force ?? 1,
                    azimuth: reference?.azimuth ?? 0, altitude: reference?.altitude ?? .pi / 2
                )
            }
            return PKStroke(ink: template.ink, path: PKStrokePath(controlPoints: controlPoints, creationDate: Date()))
        }
    }

    /// Ersetzt den letzten Strich einer Zeichnung durch die darin erkannte Form.
    ///
    /// - Parameter drawing: Zeichnung.
    /// - Returns: Zeichnung mit sauberer Form oder `nil`, wenn keine Form erkannt wurde.
    static func replacingLastStroke(in drawing: PKDrawing) -> PKDrawing? {
        guard let last = drawing.strokes.last, let shape = ShapeRecognizer.recognize(points(of: last)) else {
            return nil
        }
        var result = drawing
        result.strokes.removeLast()
        result.strokes.append(contentsOf: strokes(for: shape, like: last))
        return result
    }
}
