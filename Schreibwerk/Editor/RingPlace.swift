//
//  RingPlace.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-88, SW-89)
//
//  Zweck: Was die runde Stiftpalette über Stifte und Farben hinaus
//  anbietet und was diese Einträge tun:
//  - `RingPlace`: worüber die Palette liegt, und welche Einträge es dort
//    gibt – auf dem Blatt Auftrag, Delegation, Notizzettel, Rechteck und
//    Ellipse, auf dem Whiteboard nur die Formen, auf Notizzettel, Mindmap
//    und beim Üben keine;
//  - `CanvasInsertion`: legt Notizzettel und Formen an, für Palette und
//    Menü „Einfügen“ derselbe Weg.
//
//  Abgrenzung: Gestalt der Palette → PenRing; Anlegen eines Auftrags →
//  NoteEditorView.
//
//  Abhängigkeiten: SchreibwerkKern, PageCanvas (CanvasProxy),
//  ToolboxStore, ShapeBar (ShapeMemory), SlipBar (SlipMemory).
//

import SchreibwerkKern
import UIKit

/// Worüber die runde Stiftpalette liegt.
enum RingPlace {
    /// Blatt einer Notiz.
    case sheet
    /// Notizzettel auf dem Blatt.
    case slip
    /// Whiteboard.
    case board
    /// Mindmap.
    case mindmap
    /// Zeichenfeld beim Üben.
    case practice

    /// `true`, wenn sich dort Aufträge, Delegationen und Notizzettel anlegen lassen.
    var hasSheetEntries: Bool {
        self == .sheet
    }

    /// `true`, wenn sich dort Formen anlegen lassen.
    var hasShapes: Bool {
        self == .sheet || self == .board
    }

    /// Zahl der Zeilen mit Einträgen über der Scheibe.
    var rowCount: Int {
        (hasSheetEntries ? 1 : 0) + (hasShapes ? 1 : 0)
    }
}

/// Legt Notizzettel und Formen an: an der Stelle des langen Drucks oder nach einem Tipp.
struct CanvasInsertion {
    /// Zugang zur Zeichenfläche.
    let proxy: CanvasProxy
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore

    /// Legt eine Form an.
    ///
    /// Wurde die Stiftpalette mit einem langen Druck geöffnet, entsteht die Form dort, und der Stift schreibt gleich
    /// weiter. Sonst wartet sie auf einen Tipp und erscheint gewählt, mit Griffen.
    ///
    /// - Parameter outline: Umriss; Farben, Füllung und Linie sind die zuletzt benutzten.
    func insertShape(_ outline: ShapeLook.Outline) {
        let style = ShapeMemory.style(outline, penHex: toolbox.state.selectedPen.colorHex)
        if let anchor = proxy.ringAnchor {
            proxy.insert(style, at: anchor.point)
            ShapeMemory.remember(style)
            return
        }
        proxy.beginPlacing(style) {
            ShapeMemory.remember(style)
            toolbox.update { $0.select(.elements) }
        }
    }

    /// Legt einen Notizzettel in der zuletzt benutzten Farbe an, an der Stelle des langen Drucks oder nach einem Tipp.
    ///
    /// Danach kann der Stift gleich darauf schreiben; war ein anderes Werkzeug gewählt, kommt der Stift zurück.
    ///
    /// - Parameter canWrite: `false` auf dem iPhone: Dort bleibt das Werkzeug, wie es ist.
    func insertSlip(canWrite: Bool = true) {
        let toolbox = toolbox
        let returnToPen = {
            if canWrite, toolbox.state.activeTool != .pen {
                toolbox.update { $0.select(.pen) }
            }
        }
        if let anchor = proxy.ringAnchor {
            proxy.insert(SlipMemory.color(), at: anchor.point)
            returnToPen()
        } else {
            proxy.beginPlacing(SlipMemory.color(), onPlace: returnToPen)
        }
    }
}
