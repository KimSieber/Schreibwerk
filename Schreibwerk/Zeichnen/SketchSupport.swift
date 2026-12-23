//
//  SketchSupport.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.6)
//  Geändert: 20.12.2026 (v0.4.4: eigene Stiftleiste beim Üben, SW-45)
//  Geändert: 22.12.2026 (v0.5.2: Symbole im Maß echter Striche, SW-63)
//
//  Zweck: Bindeglied zwischen den Vorlagen des Kerns und der Oberfläche
//  des Bereichs „Zeichnen lernen“: liest die Vorlagen aus den Ressourcen
//  der App, nennt Gruppen und Texte in der Sprache der Oberfläche,
//  zeichnet Vorlagen als Linienzug (`SketchShape`) und macht aus ihnen
//  echte Striche der Zeichenfläche in Farbe und Stärke eines Stifts
//  (`SketchInk`).
//
//  Abgrenzung: Rechnen (Punktfolgen, Prüfung) → Kern (`SketchGeometry`,
//  `SketchCheck`); Übungsstand → `SketchModel`.
//
//  Abhängigkeiten: SwiftUI, PencilKit, SchreibwerkKern, InkMapping,
//  InkGauge.
//

import PencilKit
import SchreibwerkKern
import SwiftUI

/// Vorlagen aus den Ressourcen der App.
nonisolated enum SketchResources {
    /// Name der Vorlagendatei ohne Endung.
    static let fileName = "vorlagen"

    /// Alle Vorlagen der App; leer, wenn die Datei fehlt oder sich nicht lesen lässt.
    static let catalog = load(from: .main)

    /// Liest die Vorlagen aus einem Bündel.
    ///
    /// - Parameter bundle: Bündel mit der Vorlagendatei.
    /// - Returns: Katalog; leer, wenn die Datei fehlt oder sich nicht lesen lässt.
    static func load(from bundle: Bundle) -> SketchCatalog {
        guard let url = bundle.url(forResource: fileName, withExtension: "json"), let data = try? Data(contentsOf: url),
              let catalog = try? SketchCatalog(data: data) else {
            return SketchCatalog(templates: [])
        }
        return catalog
    }

    /// Sprachkürzel der Oberfläche.
    static var languageCode: String? {
        Bundle.main.preferredLocalizations.first
    }
}

nonisolated extension SketchText {
    /// Text in der Sprache der Oberfläche.
    var localized: String {
        text(for: SketchResources.languageCode)
    }
}

nonisolated extension SketchGroup {
    /// Titel der Gruppe.
    var title: String {
        switch self {
        case .shapes: return String(localized: "Grundformen")
        case .frames: return String(localized: "Rahmen und Sprechblasen")
        case .arrows: return String(localized: "Pfeile und Verbinder")
        case .figures: return String(localized: "Figuren")
        case .objects: return String(localized: "Gegenstände und Symbole")
        case .highlights: return String(localized: "Hervorhebungen")
        }
    }

    /// Kennung für Oberflächentests.
    var testIdentifier: String {
        "sketch.group." + rawValue
    }
}

/// Echte Striche der Zeichenfläche aus den Strichen einer Vorlage.
nonisolated enum SketchInk {
    /// Seitenlänge eines eingefügten Symbols in Punkt der Seite oder Fläche.
    static let symbolSide: CGFloat = 160
    /// Abstand der Stützpunkte eines Strichs in Punkt; dicht genug, damit Ecken Ecken bleiben.
    static let spacing: CGFloat = 2

    /// Baut einen Strich aus einer Punktfolge.
    ///
    /// Größe und Deckkraft der Punkte sind die echter Striche dieses Stifts (`InkGauge`), nicht die Breite des
    /// Werkzeugs: Die rechnet PencilKit je Tinte anders um – mit ihr war ein Symbol in geringer Stärke unsichtbar
    /// und sonst zu dick (SW-63).
    ///
    /// - Parameters:
    ///   - points: Punkte in den Koordinaten der Zeichenfläche.
    ///   - pen: Stift, dessen Art, Farbe und Stärke der Strich bekommt.
    ///   - defaults: Einstellungen des Geräts mit den gemerkten Maßen der Stifte.
    /// - Returns: Strich, der sich wie Handschrift radieren, verschieben und umfärben lässt.
    static func stroke(through points: [CGPoint], pen: PenPreset, defaults: UserDefaults = .standard) -> PKStroke {
        let tool = InkMapping.inkingTool(for: pen)
        let measure = InkGauge.measure(for: tool, defaults: defaults)
        let controlPoints = points.enumerated().map { index, location in
            PKStrokePoint(
                location: location, timeOffset: TimeInterval(index) * 0.005, size: measure.size, opacity: measure.opacity, force: 1,
                azimuth: 0, altitude: .pi / 2
            )
        }
        return PKStroke(ink: PKInk(tool.inkType, color: tool.color), path: PKStrokePath(controlPoints: controlPoints, creationDate: Date()))
    }

    /// Baut die Striche einer Vorlage in einem Rahmen.
    ///
    /// - Parameters:
    ///   - template: Vorlage.
    ///   - rect: Rahmen in den Koordinaten der Zeichenfläche; die Vorlage liegt mittig und unverzerrt darin.
    ///   - pen: Stift, dessen Art, Farbe und Stärke die Striche bekommen.
    ///   - defaults: Einstellungen des Geräts mit den gemerkten Maßen der Stifte.
    /// - Returns: ein Strich je Strich der Vorlage, in ihrer Reihenfolge.
    static func strokes(of template: SketchTemplate, in rect: CGRect, pen: PenPreset, defaults: UserDefaults = .standard) -> [PKStroke] {
        SketchGeometry.strokes(of: template, in: rect, spacing: spacing).filter { $0.count >= 2 }.map {
            stroke(through: $0, pen: pen, defaults: defaults)
        }
    }

    /// Passt eine Übungszeichnung aus dem Zeichenfeld in einen Rahmen ein.
    ///
    /// Die Striche bleiben, wie sie gezeichnet sind (SW-45): Stift, Farbe und Stärke. Verschoben und im Maßstab
    /// geändert wird nur ihre Lage – die Stärke eines Strichs wird nicht mitverkleinert. Ein punktgenau radierter
    /// Strich mit Maske wird als Ganzes umgerechnet; seine Stärke folgt dabei dem Maßstab.
    ///
    /// - Parameters:
    ///   - drawing: Zeichnung in den Koordinaten des Zeichenfelds (Ursprung oben links).
    ///   - side: Seitenlänge des Zeichenfelds, in dem gezeichnet wurde.
    ///   - rect: Zielrahmen; das Zeichenfeld liegt mittig und unverzerrt darin.
    /// - Returns: verschobene und in der Lage skalierte Zeichnung.
    static func fitted(_ drawing: PKDrawing, from side: CGFloat, into rect: CGRect) -> PKDrawing {
        let target = SketchGeometry.fieldFrame(in: rect)
        let scale = target.width / max(side, 1)
        let move = CGAffineTransform(translationX: target.minX, y: target.minY).scaledBy(x: scale, y: scale)
        return PKDrawing(strokes: drawing.strokes.map { stroke in
            guard stroke.mask == nil else {
                var moved = stroke
                moved.transform = stroke.transform.concatenating(move)
                return moved
            }
            let transform = stroke.transform.concatenating(move)
            let points = stroke.path.map { point in
                PKStrokePoint(
                    location: point.location.applying(transform), timeOffset: point.timeOffset, size: point.size,
                    opacity: point.opacity, force: point.force, azimuth: point.azimuth, altitude: point.altitude
                )
            }
            return PKStroke(ink: stroke.ink, path: PKStrokePath(controlPoints: points, creationDate: stroke.path.creationDate))
        })
    }
}

/// Linienzug einer Vorlage: alle Striche oder ein Ausschnitt der Folge.
struct SketchShape: Shape {
    /// Vorlage.
    let template: SketchTemplate
    /// Erster gezeigter Strich (ab 0).
    var first = 0
    /// Zahl der gezeigten Striche; `nil` zeigt alle ab dem ersten.
    var count: Int?

    /// Baut den Linienzug der gezeigten Striche.
    ///
    /// - Parameter rect: Rahmen der Ansicht; die Vorlage liegt mittig und unverzerrt darin.
    /// - Returns: Pfad mit einem Teilstück je Strich.
    func path(in rect: CGRect) -> Path {
        let start = min(max(first, 0), template.strokes.count)
        let end = min(start + max(count ?? template.strokes.count, 0), template.strokes.count)
        var path = Path()
        for stroke in template.strokes[start ..< end] {
            path.addLines(SketchGeometry.points(of: stroke, in: rect, spacing: 2))
        }
        return path
    }
}

/// Bild einer Vorlage auf hellem Grund – für Raster, Übersicht und Auswahl.
struct SketchFigure: View {
    /// Vorlage.
    let template: SketchTemplate
    /// Strichstärke in Punkt.
    var lineWidth: CGFloat = 2

    /// Vorlage als dunkler Linienzug auf weißer, quadratischer Fläche.
    var body: some View {
        SketchShape(template: template)
            .stroke(Color.black.opacity(0.85), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            .aspectRatio(1, contentMode: .fit)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.primary.opacity(0.12), lineWidth: 0.5))
            .accessibilityHidden(true)
    }
}
