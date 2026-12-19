//
//  InkMapping.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 18.12.2026 (v0.3.4: Das Lasso ist eine eigene Auswahl; PencilKit bekommt dafür kein Werkzeug mehr)
//  Geändert: 19.12.2026 (v0.4.1: neu aufgebaute Zeichnung für Flächen, die selbst gezeichnet haben – SW-47)
//
//  Zweck: Übersetzt den Zustand der Stiftleiste (Kern) in Werkzeuge von
//  PencilKit – Stiftart in Tinte, Stärke als Anteil in die zulässige
//  Breite der Tinte, Hex-Farbe in Systemfarbe – und liefert Symbol und
//  Anzeigenamen der Stiftarten. Dazu die neu aufgebaute Zeichnung
//  (`PKDrawing.rebuilt`), mit der eine Zeichenfläche auf einen früheren
//  Stand gesetzt wird.
//
//  Abhängigkeiten: PencilKit, UIKit, SchreibwerkKern, WerkDesign.
//

import PencilKit
import SchreibwerkKern
import UIKit
import WerkDesign

nonisolated extension PKDrawing {
    /// Dieselben Striche als neu aufgebaute Zeichnung.
    ///
    /// PencilKit führt eine Zeichnung mit ihrer Herkunft: Bekommt eine Fläche,
    /// die Striche selbst gezeichnet hat, einen früheren Stand derselben
    /// Zeichnung zugewiesen, gilt der als Fortschreibung – die Fläche zeigt
    /// ihn zwar, ergänzt aber beim nächsten Strich wieder, was sie selbst
    /// gezeichnet hatte. So kamen zurückgenommene Striche aus dem
    /// Schreibstreifen der Lupenleiste zurück (SW-47). Eine neu aufgebaute
    /// Zeichnung hat keine gemeinsame Herkunft; die Fläche übernimmt sie
    /// ohne Ergänzung. Die Striche selbst bleiben dieselben (Entstehungszeit,
    /// Punkte, Tinte), das strichweise Zusammenführen erkennt sie wieder.
    ///
    /// - Returns: Zeichnung mit denselben Strichen in derselben Reihenfolge.
    var rebuilt: PKDrawing {
        PKDrawing(strokes: strokes)
    }
}

/// Übersetzung der Stiftleiste in PencilKit-Werkzeuge.
nonisolated enum InkMapping {
    /// Kleinste Breite des punktgenauen Radierers in Punkt.
    static let minimumEraserWidth: CGFloat = 6
    /// Größte Breite des punktgenauen Radierers in Punkt.
    static let maximumEraserWidth: CGFloat = 60

    /// Tinte zu einer Stiftart.
    ///
    /// - Parameter kind: Stiftart.
    /// - Returns: Tinte von PencilKit.
    static func inkType(for kind: PenKind) -> PKInkingTool.InkType {
        switch kind {
        case .fountainPen: return .fountainPen
        case .fineliner: return .monoline
        case .ballpoint: return .pen
        case .pencil: return .pencil
        case .crayon: return .crayon
        case .watercolor: return .watercolor
        case .highlighter: return .marker
        case .calligraphy: return .reed
        }
    }

    /// Systemfarbe zu einem Hex-Text.
    ///
    /// - Parameter hex: Farbe als „#RRGGBB“.
    /// - Returns: deckende Farbe; bei unlesbarem Text Schwarz.
    static func color(hex: String) -> UIColor {
        let parts = WerkPalette.components(WerkPalette.value(fromHex: hex) ?? 0)
        return UIColor(red: parts.red, green: parts.green, blue: parts.blue, alpha: 1)
    }

    /// Hex-Text zu einer Systemfarbe.
    ///
    /// - Parameter color: Farbe.
    /// - Returns: „#RRGGBB“ im sRGB-Farbraum.
    static func hex(for color: UIColor) -> String {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let clamp: (CGFloat) -> UInt32 = { UInt32((min(max($0, 0), 1) * 255).rounded()) }
        return WerkPalette.hex((clamp(red) << 16) | (clamp(green) << 8) | clamp(blue))
    }

    /// Strichbreite eines Stifts in Punkt.
    ///
    /// - Parameter pen: Stift mit Stärke als Anteil von 0 bis 1.
    /// - Returns: Breite im zulässigen Bereich der Tinte.
    static func width(for pen: PenPreset) -> CGFloat {
        let range = inkType(for: pen.kind).validWidthRange
        return range.lowerBound + (range.upperBound - range.lowerBound) * CGFloat(pen.width)
    }

    /// Breite des punktgenauen Radierers in Punkt.
    ///
    /// - Parameter fraction: Anteil von 0 bis 1.
    /// - Returns: Breite in Punkt.
    static func eraserWidth(_ fraction: Double) -> CGFloat {
        minimumEraserWidth + (maximumEraserWidth - minimumEraserWidth) * CGFloat(min(max(fraction, 0), 1))
    }

    /// Zeichenwerkzeug zu einem Stift.
    ///
    /// - Parameter pen: Stift.
    /// - Returns: Tintenwerkzeug mit Farbe und Breite.
    static func inkingTool(for pen: PenPreset) -> PKInkingTool {
        PKInkingTool(inkType(for: pen.kind), color: color(hex: pen.colorHex), width: width(for: pen))
    }

    /// Werkzeug der Zeichenfläche zum Zustand der Stiftleiste.
    ///
    /// - Parameter state: Zustand der Stiftleiste.
    /// - Returns: Stift oder Radierer. Im Modus „Textfelder und Bilder“ und mit dem
    ///   Lasso bleibt der Stift gesetzt; das Zeichnen ist dann gesperrt – die
    ///   Auswahllinie zeichnet Schreibwerk selbst (`InkSelectionController`).
    static func tool(for state: ToolboxState) -> PKTool {
        switch state.activeTool {
        case .pen, .elements, .lasso:
            return inkingTool(for: state.selectedPen)
        case .eraser:
            return state.eraserMode == .stroke
                ? PKEraserTool(.vector)
                : PKEraserTool(.fixedWidthBitmap, width: eraserWidth(state.eraserWidth))
        }
    }
}

nonisolated extension PenKind {
    /// Anzeigename der Stiftart.
    var displayName: String {
        switch self {
        case .fountainPen: return String(localized: "Füller")
        case .fineliner: return String(localized: "Fineliner")
        case .ballpoint: return String(localized: "Kugelschreiber")
        case .pencil: return String(localized: "Bleistift")
        case .crayon: return String(localized: "Buntstift")
        case .watercolor: return String(localized: "Aquarell")
        case .highlighter: return String(localized: "Textmarker")
        case .calligraphy: return String(localized: "Kalligrafiefeder")
        }
    }

    /// SF-Symbol der Stiftart.
    var systemImage: String {
        switch self {
        case .fountainPen: return "pencil.tip"
        case .fineliner: return "pencil.line"
        case .ballpoint: return "pencil"
        case .pencil: return "applepencil"
        case .crayon: return "paintbrush.pointed"
        case .watercolor: return "paintbrush"
        case .highlighter: return "highlighter"
        case .calligraphy: return "scribble.variable"
        }
    }
}

nonisolated extension EraserMode {
    /// Anzeigename der Arbeitsweise des Radierers.
    var displayName: String {
        switch self {
        case .stroke: return String(localized: "Ganze Striche")
        case .pixel: return String(localized: "Punktgenau")
        }
    }
}

nonisolated extension PencilGestureAction {
    /// Anzeigename der Aktion einer Pencil-Geste.
    var displayName: String {
        switch self {
        case .showPalette: return String(localized: "Stiftpalette zeigen")
        case .switchEraser: return String(localized: "Zwischen Stift und Radierer wechseln")
        case .switchPrevious: return String(localized: "Voriges Werkzeug")
        case .undo: return String(localized: "Rückgängig")
        case .none: return String(localized: "Nichts")
        }
    }
}
