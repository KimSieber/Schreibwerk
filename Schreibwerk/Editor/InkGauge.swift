//
//  InkGauge.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 20.12.2026 (v0.5.1)
//
//  Zweck: Maß eines echten Strichs je Stift (SW-48, SW-49). PencilKit
//  zeichnet einen Strich nicht in der Breite, die das Werkzeug nennt:
//  Jede Tinte rechnet die Breite auf ihre Weise in Größe und Deckkraft
//  der Strichpunkte um. Eine Form, die Schreibwerk selbst als Strich
//  baut, bekam bisher die Breite des Werkzeugs – beim Fineliner war sie
//  dünner als jeder echte Strich (in geringster Stärke unsichtbar), bei
//  Kugelschreiber, Bleistift und anderen deutlich dicker.
//
//  Der Baustein merkt sich, wie PencilKit zuletzt mit einem Stift (Tinte
//  und Breite) gezeichnet hat, und gibt dieses Maß für Formen und den
//  nachgebauten Originalstrich heraus. Gemessen wird der Zentralwert
//  über die Punkte eines Strichs, damit An- und Absetzen nicht zählen.
//  Für einen Stift, mit dem auf diesem Gerät noch kein Strich gezeichnet
//  wurde, gilt eine Umrechnung je Tinte aus Messwerten.
//
//  Abgrenzung: Stiftart und Breite des Werkzeugs → InkMapping; Bau der
//  Striche einer Form → ShapeAssist; Erkennen vor dem Abheben → ShapeHold.
//
//  Abhängigkeiten: PencilKit, UIKit, Foundation.
//

import Foundation
import PencilKit
import UIKit

/// Größe und Deckkraft, mit der PencilKit die Punkte eines Strichs zeichnet.
nonisolated struct InkMeasure: Equatable {
    /// Größe eines Strichpunkts in Punkt der Zeichnung.
    var size: CGSize
    /// Deckkraft eines Strichpunkts, wie PencilKit sie führt.
    var opacity: CGFloat
}

/// Merkt je Stift das Maß echter Striche und rechnet es sonst aus Messwerten.
nonisolated enum InkGauge {
    /// Schlüssel der gemerkten Maße in den Einstellungen des Geräts.
    static let key = "ink.gauge"
    /// Kleinste Größe eines Strichpunkts, die die Umrechnung aus Messwerten ergibt. Ein gemessener Strich gilt, wie er ist.
    static let minimumSize: CGFloat = 1.5

    /// Messwerte je Tinte: Breite des Werkzeugs und Größe der Strichpunkte, die PencilKit daraus macht (aufsteigend),
    /// dazu die Deckkraft. Gemessen mit Strichen ohne Druckverlauf; dazwischen wird geradlinig gerechnet, bei einem
    /// einzelnen Messwert im Verhältnis. Der Oberflächentest `testShapeStrokeMeasure` vergleicht die Umrechnung für
    /// jede Stiftart in geringster und größter Stärke mit echten Strichen.
    static let table: [PKInkingTool.InkType: (points: [(width: CGFloat, size: CGFloat)], opacity: CGFloat)] = [
        .fountainPen: ([(1.68, 3.09), (4.0, 4.55), (7.95, 6.89), (14.0, 10.24)], 1),
        .monoline: ([(1.2, 3.2), (2.26, 4.26), (4.0, 6.0)], 1),
        .pen: ([(1.64, 3.12), (5.83, 3.31), (13.44, 3.61), (25.66, 4.0)], 1),
        .pencil: ([(2.98, 1.32), (5.12, 1.76), (9.48, 2.66), (15.95, 3.99)], 0.4),
        .crayon: ([(18.0, 11.09)], 1),
        .watercolor: ([(24.0, 13.49)], 0.17),
        .marker: ([(18.0, 12.0)], 1),
        .reed: ([(12.0, 12.02)], 1),
    ]

    /// Kennung eines Stifts: Tinte und Breite. Die Farbe ändert das Maß nicht.
    ///
    /// - Parameters:
    ///   - inkType: Tinte.
    ///   - width: Breite des Werkzeugs.
    /// - Returns: Schlüssel für die gemerkten Maße.
    static func identifier(inkType: PKInkingTool.InkType, width: CGFloat) -> String {
        "\(inkType.rawValue)|\(Int((width * 100).rounded()))"
    }

    /// Maß eines Strichs: Zentralwerte über seine Punkte.
    ///
    /// - Parameter stroke: Strich.
    /// - Returns: Größe und Deckkraft oder `nil` bei einem Strich ohne Punkte.
    static func measure(of stroke: PKStroke) -> InkMeasure? {
        let points = Array(stroke.path)
        guard !points.isEmpty else {
            return nil
        }
        return InkMeasure(
            size: CGSize(width: median(points.map(\.size.width)), height: median(points.map(\.size.height))),
            opacity: median(points.map(\.opacity))
        )
    }

    /// Zentralwert.
    ///
    /// - Parameter values: Werte (mindestens einer).
    /// - Returns: mittlerer Wert der sortierten Folge.
    static func median(_ values: [CGFloat]) -> CGFloat {
        values.sorted()[values.count / 2]
    }

    /// Merkt das Maß eines Strichs, den PencilKit mit einem Stift gezeichnet hat.
    ///
    /// - Parameters:
    ///   - stroke: Strich von PencilKit; ein Strich in anderer Tinte wird übergangen.
    ///   - tool: Stift, mit dem er gezeichnet wurde.
    ///   - defaults: Einstellungen des Geräts.
    static func learn(_ stroke: PKStroke, tool: PKInkingTool, defaults: UserDefaults = .standard) {
        guard stroke.ink.inkType == tool.inkType, let measure = measure(of: stroke), measure.size.width > 0, measure.size.height > 0 else {
            return
        }
        var stored = defaults.dictionary(forKey: key) ?? [:]
        stored[identifier(inkType: tool.inkType, width: tool.width)] = [
            Double(measure.size.width), Double(measure.size.height), Double(measure.opacity),
        ]
        defaults.set(stored, forKey: key)
    }

    /// Maß, mit dem eine Form oder ein nachgebauter Strich für einen Stift gezeichnet wird.
    ///
    /// - Parameters:
    ///   - tool: Stift.
    ///   - defaults: Einstellungen des Geräts.
    /// - Returns: das zuletzt gemessene Maß dieses Stifts, sonst die Umrechnung aus Messwerten.
    static func measure(for tool: PKInkingTool, defaults: UserDefaults = .standard) -> InkMeasure {
        let stored = defaults.dictionary(forKey: key)?[identifier(inkType: tool.inkType, width: tool.width)] as? [Double]
        if let stored, stored.count == 3, stored[0] > 0, stored[1] > 0 {
            return InkMeasure(size: CGSize(width: CGFloat(stored[0]), height: CGFloat(stored[1])), opacity: CGFloat(stored[2]))
        }
        return estimate(inkType: tool.inkType, width: tool.width)
    }

    /// Umrechnung aus Messwerten für einen Stift ohne gemessenen Strich.
    ///
    /// - Parameters:
    ///   - inkType: Tinte.
    ///   - width: Breite des Werkzeugs.
    /// - Returns: Maß; für eine unbekannte Tinte die Breite des Werkzeugs in voller Deckkraft.
    static func estimate(inkType: PKInkingTool.InkType, width: CGFloat) -> InkMeasure {
        guard let entry = table[inkType], let first = entry.points.first else {
            let side = max(width, minimumSize)
            return InkMeasure(size: CGSize(width: side, height: side), opacity: 1)
        }
        var side: CGFloat
        if entry.points.count == 1 {
            // Ein Messwert: im Verhältnis zur Breite.
            side = first.size * width / first.width
        } else {
            // Abschnitt, in dem die Breite liegt; außerhalb gilt die Steigung des ersten oder letzten Abschnitts.
            var lower = entry.points[0], upper = entry.points[1]
            for (start, end) in zip(entry.points, entry.points.dropFirst()) where width >= start.width {
                lower = start
                upper = end
            }
            side = lower.size + (upper.size - lower.size) * (width - lower.width) / (upper.width - lower.width)
        }
        side = max(side, minimumSize)
        return InkMeasure(size: CGSize(width: side, height: side), opacity: entry.opacity)
    }

    /// Breite der Linie, mit der eine Form vor dem Abheben gezeigt wird.
    ///
    /// - Parameter measure: Maß des Stifts.
    /// - Returns: Breite in Punkt der Zeichnung.
    static func lineWidth(_ measure: InkMeasure) -> CGFloat {
        min(measure.size.width, measure.size.height)
    }
}
