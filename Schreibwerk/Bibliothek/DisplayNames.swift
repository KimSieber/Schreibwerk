//
//  DisplayNames.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.4: Whiteboards – Bereich, Hintergründe,
//  Zeichen und Name der Dokumentart)
//  Geändert: 15.12.2026 (v0.2.5: Mindmap)
//  Geändert: 15.12.2026 (v0.2.6: Bereich „Zeichnen lernen“)
//
//  Zweck: Anzeigenamen und Symbole für Werte aus Kern und
//  Erscheinungsbild (Kennfarben, Lineaturen, Formate, Sortierungen,
//  Bereiche). Die Pakete selbst enthalten keine Texte.
//
//  Abhängigkeiten: Foundation, SchreibwerkKern, WerkDesign.
//

import Foundation
import SchreibwerkKern
import WerkDesign

nonisolated extension WerkSwatch {
    /// Anzeigename der Kennfarbe.
    var displayName: String {
        switch self {
        case .blue: return String(localized: "Blau")
        case .teal: return String(localized: "Türkis")
        case .green: return String(localized: "Grün")
        case .coral: return String(localized: "Koralle")
        case .red: return String(localized: "Rot")
        case .pink: return String(localized: "Rosa")
        case .purple: return String(localized: "Violett")
        case .amber: return String(localized: "Bernstein")
        case .brown: return String(localized: "Braun")
        case .slate: return String(localized: "Schiefer")
        case .navy: return String(localized: "Marine")
        case .magenta: return String(localized: "Magenta")
        }
    }
}

nonisolated extension PaperStyle {
    /// Anzeigename der Lineatur.
    var displayName: String {
        switch self {
        case .blank: return String(localized: "Blanko")
        case .lined: return String(localized: "Liniert")
        case .squared: return String(localized: "Kariert")
        case .dotted: return String(localized: "Gepunktet")
        }
    }

    /// SF-Symbol der Lineatur.
    var systemImage: String {
        switch self {
        case .blank: return "rectangle.portrait"
        case .lined: return "text.justify"
        case .squared: return "squareshape.split.3x3"
        case .dotted: return "circle.grid.3x3"
        }
    }

    /// Hintergründe, die ein Whiteboard haben kann: blank, Punkte und Karos.
    static let boardStyles: [PaperStyle] = [.blank, .dotted, .squared]

    /// Hintergrund eines Whiteboards zu einer beliebigen Lineatur.
    ///
    /// - Returns: die Lineatur selbst, wenn ein Whiteboard sie haben kann; sonst blank.
    var boardStyle: PaperStyle {
        PaperStyle.boardStyles.contains(self) ? self : .blank
    }
}

nonisolated extension NoteKind {
    /// SF-Symbol der Dokumentart.
    var systemImage: String {
        switch self {
        case .notebook: return "book.closed"
        case .looseNote: return "doc.text"
        case .whiteboard: return "scribble.variable"
        case .mindmap: return "point.3.connected.trianglepath.dotted"
        case .pdf: return "doc.richtext"
        }
    }

    /// Name der Dokumentart, zugleich Vorschlag für den Titel.
    var displayName: String {
        switch self {
        case .notebook: return String(localized: "Notizbuch")
        case .looseNote: return String(localized: "Notiz")
        case .whiteboard: return String(localized: "Whiteboard")
        case .mindmap: return String(localized: "Mindmap")
        case .pdf: return String(localized: "PDF")
        }
    }
}

nonisolated extension StickyColor {
    /// Anzeigename der Farbe.
    var displayName: String {
        switch self {
        case .yellow: return String(localized: "Gelb")
        case .pink: return String(localized: "Rosa")
        case .blue: return String(localized: "Blau")
        case .green: return String(localized: "Grün")
        case .orange: return String(localized: "Orange")
        }
    }
}

nonisolated extension ShapeLook.Outline {
    /// SF-Symbol des Umrisses.
    var systemImage: String {
        switch self {
        case .rectangle: return "rectangle"
        case .ellipse: return "oval"
        }
    }

    /// Anzeigename des Umrisses.
    var displayName: String {
        switch self {
        case .rectangle: return String(localized: "Rechteck")
        case .ellipse: return String(localized: "Ellipse")
        }
    }
}

nonisolated extension PaperFormat {
    /// Anzeigename des Formats.
    var displayName: String {
        switch self {
        case .a4Portrait: return String(localized: "A4 hoch")
        case .a4Landscape: return String(localized: "A4 quer")
        case .a5Portrait: return String(localized: "A5 hoch")
        case .letterPortrait: return String(localized: "Letter hoch")
        case .square: return String(localized: "Quadrat")
        }
    }
}

nonisolated extension NoteSortOrder {
    /// Anzeigename der Sortierung.
    var displayName: String {
        switch self {
        case .modifiedNewest: return String(localized: "Zuletzt geändert")
        case .createdNewest: return String(localized: "Zuletzt angelegt")
        case .title: return String(localized: "Titel")
        }
    }
}

nonisolated extension LibrarySection {
    /// SF-Symbol des Bereichs.
    var systemImage: String {
        switch self {
        case .all: return "tray.full"
        case .notebooks: return "books.vertical"
        case .looseNotes: return "doc.text"
        case .whiteboards: return "scribble.variable"
        case .mindmaps: return "point.3.connected.trianglepath.dotted"
        case .pdfs: return "doc.richtext"
        case .folder: return "folder"
        case .trash: return "trash"
        case .sketching: return "pencil.and.scribble"
        }
    }

    /// Titel des Bereichs.
    ///
    /// - Parameter snapshot: Stand der Bibliothek (für Ordnernamen).
    /// - Returns: Titel in der Sprache der Oberfläche.
    func title(in snapshot: LibrarySnapshot) -> String {
        switch self {
        case .all: return String(localized: "Alle Notizen")
        case .notebooks: return String(localized: "Notizbücher")
        case .looseNotes: return String(localized: "Lose Notizen")
        case .whiteboards: return String(localized: "Whiteboards")
        case .mindmaps: return String(localized: "Mindmaps")
        case .pdfs: return String(localized: "PDF-Dateien")
        case .folder(let id): return snapshot.folder(id)?.name ?? String(localized: "Ordner")
        case .trash: return String(localized: "Papierkorb")
        case .sketching: return String(localized: "Zeichnen lernen")
        }
    }

    /// Kennung für Oberflächentests.
    var testIdentifier: String {
        switch self {
        case .all: return "section.all"
        case .notebooks: return "section.notebooks"
        case .looseNotes: return "section.looseNotes"
        case .whiteboards: return "section.whiteboards"
        case .mindmaps: return "section.mindmaps"
        case .pdfs: return "section.pdfs"
        case .folder: return "section.folder"
        case .trash: return "section.trash"
        case .sketching: return "section.sketching"
        }
    }
}
