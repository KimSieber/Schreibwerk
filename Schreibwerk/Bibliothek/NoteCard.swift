//
//  NoteCard.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.2: Vorschau zeigt ohne Bild das Papier der
//  Seite, nicht das der Notiz)
//  Geändert: 15.12.2026 (v0.2.4: Karte des Whiteboards)
//
//  Zweck: Karte einer Notiz im Raster – Notizbücher als farbiger Einband
//  mit Titel, lose Notizen als Blatt mit der Vorschau ihrer ersten Seite;
//  darunter Titel, Datum der letzten Änderung und bei einer Suche die
//  Fundstelle.
//
//  Abhängigkeiten: SwiftUI, UIKit, SchreibwerkKern, WerkDesign,
//  LibraryService, PaperView.
//

import SchreibwerkKern
import SwiftUI
import UIKit
import WerkDesign

/// Karte einer Notiz im Raster.
struct NoteCard: View {
    /// Notiz.
    let note: NoteMetadata
    /// Fundstelle der Suche oder `nil`.
    let hit: String?
    /// Zugriff auf die Ablage (für die Vorschau).
    let service: LibraryService
    /// Zeitpunkt, zu dem zuletzt Vorschaubilder nachgezeichnet wurden.
    var previewStamp = Date.distantPast

    /// Einband bzw. Blatt, darunter Titel, Datum und Fundstelle.
    var body: some View {
        VStack(spacing: WerkSpacing.regular) {
            Group {
                if note.kind == .notebook {
                    NotebookCover(note: note)
                } else if note.kind.isBoard {
                    BoardCover(note: note, stamp: max(note.modifiedAt, previewStamp), service: service)
                } else {
                    PagePreview(
                        noteID: note.id, pageID: note.pageIDs.first, paper: note.defaultPaper,
                        stamp: max(note.modifiedAt, previewStamp), service: service
                    )
                        .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous))
                }
            }
            .shadow(color: .black.opacity(0.16), radius: 4, y: 2)
            VStack(spacing: WerkSpacing.tiny) {
                Text(verbatim: note.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                Text(note.modifiedAt, format: .dateTime.day().month().year())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let hit, !hit.isEmpty {
                    Text(verbatim: hit)
                        .font(.caption2)
                        .foregroundStyle(WerkTheme.accent)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

/// Einband eines Notizbuchs: farbige Fläche mit Buchrücken und Titelschild.
struct NotebookCover: View {
    /// Notizbuch.
    let note: NoteMetadata

    /// Farbwert des Einbands; unbekannte Werte fallen auf Blau zurück.
    private var rgb: UInt32 {
        WerkPalette.value(fromHex: note.coverColorHex) ?? WerkSwatch.blue.rgb
    }

    /// Einband im Hochformat 3:4.
    var body: some View {
        ZStack(alignment: .leading) {
            WerkTheme.color(rgb)
            Rectangle()
                .fill(Color.black.opacity(0.18))
                .frame(width: 12)
            VStack(spacing: WerkSpacing.xSmall) {
                Text(verbatim: note.title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(WerkTheme.readableForeground(on: rgb))
                    .lineLimit(3)
                    .multilineTextAlignment(.center)
                Text(verbatim: "\(note.pageIDs.count)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(WerkTheme.readableForeground(on: rgb).opacity(0.75))
                    .accessibilityHidden(true)
            }
            .padding(.leading, 12 + WerkSpacing.regular)
            .padding(.trailing, WerkSpacing.regular)
            .frame(maxWidth: .infinity)
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.medium, style: .continuous))
    }
}

/// Karte eines Whiteboards: der belegte Bereich als Bild, oben ein Streifen in der Farbe des Whiteboards, unten sein Zeichen.
struct BoardCover: View {
    /// Whiteboard.
    let note: NoteMetadata
    /// Stand des Whiteboards; ändert er sich, wird die Vorschau neu geladen.
    let stamp: Date
    /// Zugriff auf die Ablage.
    let service: LibraryService

    /// Geladenes Vorschaubild.
    @State private var image: UIImage?

    /// Farbwert des Whiteboards; unbekannte Werte fallen auf Blau zurück.
    private var rgb: UInt32 {
        WerkPalette.value(fromHex: note.coverColorHex) ?? WerkSwatch.blue.rgb
    }

    /// Helle Karte im Querformat 4:3 mit Vorschaubild, Farbstreifen und Zeichen.
    var body: some View {
        ZStack {
            Color.white
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding(.top, 8)
            }
        }
        .aspectRatio(4.0 / 3.0, contentMode: .fit)
        .overlay(alignment: .top) {
            WerkTheme.color(rgb)
                .frame(height: 8)
        }
        .overlay(alignment: .bottomLeading) {
            Image(systemName: note.kind.systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(WerkTheme.readableForeground(on: rgb))
                .frame(width: 26, height: 26)
                .background(WerkTheme.color(rgb), in: Circle())
                .padding(WerkSpacing.small)
                .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.medium, style: .continuous))
        .task(id: stamp) {
            image = await BoardCover.load(note.id, service: service)
        }
    }

    /// Lädt das Vorschaubild eines Whiteboards.
    ///
    /// - Parameters:
    ///   - boardID: Kennung des Whiteboards.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Bild des belegten Bereichs oder `nil`, wenn es keines gibt (leeres Whiteboard).
    static func load(_ boardID: UUID, service: LibraryService) async -> UIImage? {
        let data = try? await service.perform { try $0.loadBoardPreview(boardID) }
        return data.flatMap { UIImage(data: $0) }
    }
}

/// Vorschau einer Seite: gespeichertes Vorschaubild, sonst das leere Papier der Seite.
struct PagePreview: View {
    /// Notiz der Seite.
    let noteID: UUID
    /// Seite oder `nil`, wenn die Notiz (noch) keine Seite kennt.
    let pageID: UUID?
    /// Papier der Notiz; gezeigt, solange weder Vorschaubild noch Beschreibung der Seite geladen sind.
    let paper: PaperSettings
    /// Stand der Notiz; ändert er sich, wird die Vorschau neu geladen.
    let stamp: Date
    /// Zugriff auf die Ablage.
    let service: LibraryService

    /// Geladenes Vorschaubild.
    @State private var image: UIImage?
    /// Papier und Größe der Seite selbst; dieselbe Quelle wie das Blatt im Editor.
    @State private var sheet: Sheet?

    /// Papier der Seite, darüber das Vorschaubild, sobald es geladen ist.
    var body: some View {
        PaperView(style: sheet?.style ?? paper.style, pageSize: sheet?.size ?? paper.format.size)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                }
            }
            .clipped()
            .task(id: PreviewKey(pageID: pageID, stamp: stamp)) {
                image = await PagePreview.load(noteID: noteID, pageID: pageID, service: service)
                sheet = await PagePreview.loadSheet(noteID: noteID, pageID: pageID, service: service)
            }
    }

    /// Papier einer Seite, wie es ohne Vorschaubild gezeigt wird.
    struct Sheet: Equatable, Sendable {
        /// Lineatur; blank auf einer PDF-Seite.
        let style: PaperStyle
        /// Größe der Seite in Punkt.
        let size: CGSize
    }

    /// Schlüssel, der das Neuladen auslöst.
    private struct PreviewKey: Equatable {
        /// Seite.
        let pageID: UUID?
        /// Stand der Notiz.
        let stamp: Date
    }

    /// Lädt das Vorschaubild einer Seite.
    ///
    /// - Parameters:
    ///   - noteID: Notiz.
    ///   - pageID: Seite oder `nil`.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Bild oder `nil`, wenn keine Vorschau vorliegt.
    static func load(noteID: UUID, pageID: UUID?, service: LibraryService) async -> UIImage? {
        guard let pageID else {
            return nil
        }
        let data = try? await service.perform { try $0.loadPreview(noteID: noteID, pageID: pageID) }
        return data.flatMap { UIImage(data: $0) }
    }

    /// Lädt Papier und Größe einer Seite aus ihrer Beschreibung.
    ///
    /// - Parameters:
    ///   - noteID: Notiz.
    ///   - pageID: Seite oder `nil`.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Papier der Seite oder `nil`, wenn sie sich nicht lesen lässt.
    static func loadSheet(noteID: UUID, pageID: UUID?, service: LibraryService) async -> Sheet? {
        guard let pageID, let page = try? await service.perform({ try $0.loadPage(noteID: noteID, pageID: pageID) }) else {
            return nil
        }
        return Sheet(style: page.background == nil ? page.paper.style : .blank, size: page.size.cgSize)
    }
}
