//
//  PaperView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Zeichnet das Papier einer Seite – weißes Blatt mit Linien,
//  Kästchen oder Punkten. Das Muster kommt als Geometrie aus dem Kern und
//  wird auf die Größe der Ansicht skaliert; dieselbe Zeichenroutine
//  (`PaperPainter`) nutzt der PDF-Export.
//
//  Papier bleibt in hellem und dunklem Erscheinungsbild weiß, wie echtes
//  Papier und wie im Export.
//
//  Abhängigkeiten: SwiftUI, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import SchreibwerkKern
import SwiftUI

/// Zeichnet Papiermuster in einen Grafikkontext.
nonisolated enum PaperPainter {
    /// Farbe der Linien und Punkte (helles Blaugrau).
    static let lineColor = CGColor(red: 0.74, green: 0.79, blue: 0.90, alpha: 1)
    /// Strichstärke der Linien in Seitenpunkten.
    static let lineWidth: CGFloat = 0.6
    /// Radius der Punkte in Seitenpunkten.
    static let dotRadius: CGFloat = 0.9

    /// Zeichnet weißes Papier samt Muster.
    ///
    /// - Parameters:
    ///   - context: Grafikkontext, Ursprung oben links.
    ///   - style: Lineatur.
    ///   - pageSize: Größe der Seite in Punkt.
    ///   - scale: Faktor von Seitenpunkten auf Kontextkoordinaten.
    static func draw(in context: CGContext, style: PaperStyle, pageSize: CGSize, scale: CGFloat) {
        context.saveGState()
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: pageSize.width * scale, height: pageSize.height * scale))
        let pattern = PaperRuling.pattern(style: style, size: pageSize)
        context.setStrokeColor(lineColor)
        context.setFillColor(lineColor)
        context.setLineWidth(max(lineWidth * scale, 0.35))
        for segment in pattern.segments {
            context.move(to: CGPoint(x: segment.start.x * scale, y: segment.start.y * scale))
            context.addLine(to: CGPoint(x: segment.end.x * scale, y: segment.end.y * scale))
        }
        context.strokePath()
        let radius = max(dotRadius * scale, 0.5)
        for dot in pattern.dots {
            context.fillEllipse(in: CGRect(x: dot.x * scale - radius, y: dot.y * scale - radius, width: radius * 2, height: radius * 2))
        }
        context.restoreGState()
    }
}

/// Papier einer Seite als Ansicht; füllt die angebotene Fläche in der Breite.
struct PaperView: View {
    /// Lineatur.
    let style: PaperStyle
    /// Größe der Seite in Punkt.
    let pageSize: CGSize

    /// Weißes Blatt mit Muster im Seitenverhältnis der Seite.
    var body: some View {
        Canvas { context, size in
            let scale = size.width / max(pageSize.width, 1)
            context.withCGContext { cgContext in
                PaperPainter.draw(in: cgContext, style: style, pageSize: pageSize, scale: scale)
            }
        }
        .aspectRatio(pageSize.width / max(pageSize.height, 1), contentMode: .fit)
        .accessibilityHidden(true)
    }
}
