//
//  NoteCard.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.2: Vorschau zeigt ohne Bild das Papier der
//  Seite, nicht das der Notiz)
//  Geändert: 15.12.2026 (v0.2.4: Karte des Whiteboards)
//  Geändert: 17.12.2026 (v0.3.2: Miniatur unterscheidet „fehlt“ von „noch nicht geladen“)
//  Geändert: 18.12.2026 (v0.3.5: Einbandbild des Notizbuchs, SW-28)
//  Geändert: 19.12.2026 (v0.4.2: Einbandbild eingepasst statt beschnitten, SW-42)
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
    /// Zählerstand der Änderungen an Einbandbildern.
    var coverRevision = 0

    /// Einband bzw. Blatt, darunter Titel, Datum und Fundstelle.
    var body: some View {
        VStack(spacing: WerkSpacing.regular) {
            Group {
                if note.kind == .notebook {
                    NotebookCover(note: note, stamp: CoverStamp(modified: max(note.modifiedAt, previewStamp), revision: coverRevision), service: service)
                } else if note.kind == .pdf {
                    PDFCover(note: note, stamp: max(note.modifiedAt, previewStamp), service: service)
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

/// Stand, an dem ein Einband erkennt, dass er sein Bild neu laden muss.
struct CoverStamp: Hashable {
    /// Stand der Notiz bzw. Zeitpunkt des letzten Abgleichs.
    let modified: Date
    /// Zählerstand der Änderungen an Einbandbildern auf diesem Gerät.
    let revision: Int
}

/// Einband eines Notizbuchs: farbige Fläche mit Buchrücken und Titelschild, darüber – wenn gewählt – das Einbandbild,
/// eingepasst in sein Feld.
struct NotebookCover: View {
    /// Anteil der Einbandhöhe, den das Bild einnimmt.
    static let imageShare: CGFloat = 0.5

    /// Notizbuch.
    let note: NoteMetadata
    /// Stand des Notizbuchs; ändert er sich, wird das Einbandbild neu geladen. `nil` = es wird kein Bild geladen.
    var stamp: CoverStamp?
    /// Zugriff auf die Ablage; `nil` = es wird kein Bild geladen.
    var service: LibraryService?
    /// Bild, das statt des abgelegten gezeigt wird (Vorschau im Formular).
    var preview: UIImage?

    /// Geladenes Einbandbild.
    @State private var image: UIImage?

    /// Farbwert des Einbands; unbekannte Werte fallen auf Blau zurück.
    private var rgb: UInt32 {
        WerkPalette.value(fromHex: note.coverColorHex) ?? WerkSwatch.blue.rgb
    }

    /// Bild, das der Einband zeigt.
    private var shownImage: UIImage? {
        preview ?? image
    }

    /// Einband im Hochformat 3:4.
    var body: some View {
        ZStack(alignment: .leading) {
            WerkTheme.color(rgb)
            Rectangle()
                .fill(Color.black.opacity(0.18))
                .frame(width: 12)
            GeometryReader { proxy in
                VStack(spacing: WerkSpacing.small) {
                    if let shownImage {
                        // Festes Feld über dem Titel: Das Bild ist eingepasst und ganz zu sehen, mittig, mit eigener Rundung;
                        // die freie Fläche daneben zeigt die Einbandfarbe (SW-42).
                        let field = CGSize(
                            width: max(proxy.size.width - 12 - 2 * WerkSpacing.regular, 0), height: proxy.size.height * Self.imageShare
                        )
                        let fitted = CoverLayout.fittedSize(image: shownImage.size, in: field)
                        Image(uiImage: shownImage)
                            .resizable()
                            .frame(width: fitted.width, height: fitted.height)
                            .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous))
                            .accessibilityElement()
                            .accessibilityLabel(Text("Einbandbild"))
                            .accessibilityAddTraits(.isImage)
                            .accessibilityIdentifier("cover.image")
                            .frame(width: field.width, height: field.height)
                    }
                    VStack(spacing: WerkSpacing.xSmall) {
                        Text(verbatim: note.title)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(WerkTheme.readableForeground(on: rgb))
                            .lineLimit(shownImage == nil ? 3 : 2)
                            .multilineTextAlignment(.center)
                        Text(verbatim: "\(note.pageIDs.count)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(WerkTheme.readableForeground(on: rgb).opacity(0.75))
                            .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.leading, 12 + WerkSpacing.regular)
                .padding(.trailing, WerkSpacing.regular)
                .padding(.vertical, shownImage == nil ? 0 : WerkSpacing.regular)
            }
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.medium, style: .continuous))
        .task(id: stamp) {
            if let service, stamp != nil {
                image = await NotebookCover.load(note.id, service: service)
            }
        }
    }

    /// Lädt das Einbandbild eines Notizbuchs.
    ///
    /// - Parameters:
    ///   - noteID: Kennung des Notizbuchs.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Bild oder `nil`, wenn es keines gibt oder es noch nicht geladen ist.
    static func load(_ noteID: UUID, service: LibraryService) async -> UIImage? {
        let data = try? await service.perform { try $0.loadCoverImage(noteID: noteID) }
        return data.flatMap { UIImage(data: $0) }
    }
}

/// Vorschaubild einer Karte aus der Ablage, mit erneutem Versuch, solange es noch nicht geladen ist (SW-78).
///
/// „Noch nicht geladen“ ist nicht „kein Bild“: Die Karte zeigt dann „Wird geladen …“ und liest in den Abständen der
/// Seitenvorschau erneut (`PagePreview.standardRetryInterval`, höchstens `PagePreview.retryLimit` Versuche je Stand).
enum CoverPreview {
    /// Liest ein Vorschaubild einmal.
    ///
    /// - Parameters:
    ///   - service: Zugriff auf die Ablage.
    ///   - work: liest die Bilddaten; `nil`, wenn es kein Bild gibt.
    /// - Returns: Bild, wenn eines vorliegt, und ob es noch nicht geladen ist.
    static func read(service: LibraryService, _ work: @escaping @Sendable (LibraryStore) throws -> Data?) async -> (image: UIImage?, isPending: Bool) {
        do {
            return (try await service.perform(work).flatMap { UIImage(data: $0) }, false)
        } catch {
            return (nil, StorageError.isNotLoaded(error))
        }
    }

    /// Liest ein Vorschaubild und versucht es erneut, solange es noch nicht geladen ist.
    ///
    /// - Parameters:
    ///   - service: Zugriff auf die Ablage.
    ///   - retryInterval: Abstand der Versuche; Tests übergeben einen kürzeren.
    ///   - work: liest die Bilddaten; `nil`, wenn es kein Bild gibt.
    ///   - adopt: übernimmt nach jedem Versuch das Bild und ob noch gewartet wird.
    static func load(
        service: LibraryService, retryInterval: Duration = PagePreview.standardRetryInterval,
        _ work: @escaping @Sendable (LibraryStore) throws -> Data?, adopt: (UIImage?, Bool) -> Void
    ) async {
        var attempt = 0
        var isPending = false
        repeat {
            let loaded = await read(service: service, work)
            isPending = loaded.isPending
            adopt(loaded.image, isPending)
            attempt += 1
            if isPending {
                try? await Task.sleep(for: retryInterval)
            }
        } while isPending && !Task.isCancelled && attempt < PagePreview.retryLimit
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
    /// `true`, solange das Vorschaubild noch nicht geladen ist.
    @State private var isPending = false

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
            } else if isPending {
                ProgressView()
                    .accessibilityLabel(Text("Wird geladen …"))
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
            let id = note.id
            await CoverPreview.load(service: service, { try $0.loadBoardPreview(id) }, adopt: adopt)
        }
    }

    /// Übernimmt das Ergebnis eines Leseversuchs: Solange noch gewartet wird, bleibt ein schon gezeigtes Bild stehen.
    ///
    /// - Parameters:
    ///   - loaded: gelesenes Bild oder `nil`.
    ///   - pending: `true`, wenn das Bild noch nicht geladen ist.
    private func adopt(_ loaded: UIImage?, _ pending: Bool) {
        if loaded != nil || !pending {
            image = loaded
        }
        isPending = pending
    }

    /// Liest das Vorschaubild eines Whiteboards einmal.
    ///
    /// - Parameters:
    ///   - boardID: Kennung des Whiteboards.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Bild des belegten Bereichs – `nil`, wenn es keines gibt (leeres Whiteboard) – und ob es noch nicht geladen ist.
    static func read(_ boardID: UUID, service: LibraryService) async -> (image: UIImage?, isPending: Bool) {
        await CoverPreview.read(service: service) { try $0.loadBoardPreview(boardID) }
    }
}

/// Karte eines PDF-Dokuments: Bild der ersten Seite mit der Kennzeichnung „PDF“ in der gewählten Farbe.
struct PDFCover: View {
    /// Dokument.
    let note: NoteMetadata
    /// Stand des Dokuments; ändert er sich, wird das Bild neu geladen.
    let stamp: Date
    /// Zugriff auf die Ablage.
    let service: LibraryService

    /// Geladenes Bild der ersten Seite.
    @State private var image: UIImage?
    /// `true`, solange das Bild noch nicht geladen ist.
    @State private var isPending = false

    /// Farbwert der Karte; unbekannte Werte fallen auf Blau zurück.
    private var rgb: UInt32 {
        WerkPalette.value(fromHex: note.coverColorHex) ?? WerkSwatch.blue.rgb
    }

    /// Erste Seite in ihrem eigenen Format, unten links die Kennzeichnung.
    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                Color.white
                    .aspectRatio(PaperFormat.a4Portrait.size.width / PaperFormat.a4Portrait.size.height, contentMode: .fit)
                    .overlay {
                        if isPending {
                            ProgressView()
                                .accessibilityLabel(Text("Wird geladen …"))
                        }
                    }
            }
        }
        .overlay(alignment: .bottomLeading) {
            Text(verbatim: "PDF")
                .font(.caption2.weight(.bold))
                .foregroundStyle(WerkTheme.readableForeground(on: rgb))
                .padding(.horizontal, WerkSpacing.small)
                .padding(.vertical, WerkSpacing.tiny)
                .background(WerkTheme.color(rgb), in: Capsule())
                .padding(WerkSpacing.small)
                .accessibilityLabel(Text("PDF"))
        }
        .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous))
        .task(id: stamp) {
            let id = note.id
            await CoverPreview.load(service: service, { try $0.loadPDFPreview(id) }, adopt: adopt)
        }
    }

    /// Übernimmt das Ergebnis eines Leseversuchs: Ein schon gezeigtes Bild bleibt, solange kein neues vorliegt.
    ///
    /// - Parameters:
    ///   - loaded: gelesenes Bild oder `nil`.
    ///   - pending: `true`, wenn das Bild noch nicht geladen ist.
    private func adopt(_ loaded: UIImage?, _ pending: Bool) {
        if let loaded {
            image = loaded
        }
        isPending = pending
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
    /// Abstand, in dem ein noch nicht geladenes Vorschaubild erneut versucht wird; Tests übergeben einen kürzeren.
    var retryInterval: Duration = PagePreview.standardRetryInterval

    /// Geladenes Vorschaubild.
    @State private var image: UIImage?
    /// Papier und Größe der Seite selbst; dieselbe Quelle wie das Blatt im Editor.
    @State private var sheet: Sheet?
    /// `true`, solange das Vorschaubild auf diesem Gerät noch nicht geladen ist.
    @State private var isPending = false

    /// Papier der Seite, darüber das Vorschaubild, sobald es geladen ist; solange es noch nicht geladen ist, eine Fortschrittsanzeige.
    var body: some View {
        PaperView(style: sheet?.style ?? paper.style, pageSize: sheet?.size ?? paper.format.size)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else if isPending {
                    ProgressView()
                        .accessibilityLabel(Text("Wird geladen …"))
                }
            }
            .clipped()
            .task(id: PreviewKey(pageID: pageID, stamp: stamp)) {
                var attempt = 0
                repeat {
                    let loaded = await PagePreview.read(noteID: noteID, pageID: pageID, service: service)
                    if loaded.image != nil || !loaded.isPending {
                        image = loaded.image
                    }
                    isPending = loaded.isPending
                    sheet = await PagePreview.loadSheet(noteID: noteID, pageID: pageID, service: service)
                    attempt += 1
                    if isPending {
                        try? await Task.sleep(for: retryInterval)
                    }
                } while isPending && !Task.isCancelled && attempt < PagePreview.retryLimit
            }
    }

    /// Üblicher Abstand, in dem ein noch nicht geladenes Vorschaubild erneut versucht wird.
    nonisolated static let standardRetryInterval: Duration = .seconds(3)
    /// Höchstzahl der Versuche je Stand der Notiz.
    static let retryLimit = 20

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
        await read(noteID: noteID, pageID: pageID, service: service).image
    }

    /// Lädt das Vorschaubild einer Seite und unterscheidet „keines vorhanden“ von „noch nicht geladen“.
    ///
    /// Das Abgleichprotokoll hält fest, woher das Bild der Miniatur stammt und wie groß es ist.
    ///
    /// - Parameters:
    ///   - noteID: Notiz.
    ///   - pageID: Seite oder `nil`.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Bild, wenn eines vorliegt, und ob es noch nicht geladen ist.
    static func read(noteID: UUID, pageID: UUID?, service: LibraryService) async -> (image: UIImage?, isPending: Bool) {
        guard let pageID else {
            return (nil, false)
        }
        let url = service.paths.pageItem(StoragePaths.previewFile, noteID, pageID)
        let log = service.log
        do {
            let data = try await service.perform { try $0.loadPreview(noteID: noteID, pageID: pageID) }
            let image = data.flatMap { UIImage(data: $0) }
            if let log, log.isEnabled {
                log.preview(image == nil ? "Platzhalter" : "Datei", at: url, detail: describe(image, bytes: data?.count))
            }
            return (image, false)
        } catch {
            let isPending = StorageError.isNotLoaded(error)
            if let log, log.isEnabled {
                log.preview(isPending ? "noch nicht geladen" : "Platzhalter", at: url, detail: error.localizedDescription)
            }
            return (nil, isPending)
        }
    }

    /// Größe eines Vorschaubilds für das Abgleichprotokoll.
    ///
    /// - Parameters:
    ///   - image: Bild oder `nil`.
    ///   - bytes: Größe der Datei in Byte oder `nil`, wenn es keine gibt.
    /// - Returns: Bildpunkte, Maßstab und Dateigröße als Text.
    static func describe(_ image: UIImage?, bytes: Int?) -> String {
        guard let image, let bytes else {
            return bytes.map { "\($0) Byte, nicht lesbar" } ?? "kein Vorschaubild"
        }
        return "\(Int(image.size.width * image.scale))×\(Int(image.size.height * image.scale)) Bildpunkte, Maßstab \(Int(image.scale)), \(bytes) Byte"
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

/// Karte für eine Notiz oder Fläche, deren Beschreibung auf diesem Gerät noch nicht geladen ist.
struct PendingCard: View {
    /// Platzhalter in der Größe eines Einbands mit Fortschrittsanzeige.
    var body: some View {
        VStack(spacing: WerkSpacing.regular) {
            RoundedRectangle(cornerRadius: WerkCornerRadius.medium, style: .continuous)
                .fill(Color.secondary.opacity(0.15))
                .aspectRatio(3.0 / 4.0, contentMode: .fit)
                .overlay {
                    ProgressView()
                }
            Text("Wird geladen …")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("note.pending")
    }
}

/// Hinweise über dem Raster: Bibliothek nicht vollständig geladen, Einträge, die sich nicht lesen lassen.
struct LibraryNotices: View {
    /// Modell der Bibliothek.
    let model: LibraryModel

    /// Zeilen mit den Hinweisen; ohne Anlass leer.
    var body: some View {
        VStack(alignment: .leading, spacing: WerkSpacing.xSmall) {
            if model.isIncomplete {
                Label("Die Bibliothek ist noch nicht vollständig geladen. Angezeigt wird der zuletzt bekannte Stand.", systemImage: "arrow.triangle.2.circlepath")
                    .accessibilityIdentifier("library.incomplete")
            }
            if model.unreadableCount > 0 {
                Label("Einträge, die sich nicht lesen lassen: \(String(model.unreadableCount))", systemImage: "exclamationmark.triangle")
                    .accessibilityIdentifier("library.unreadable")
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, model.isIncomplete || model.unreadableCount > 0 ? WerkSpacing.xxLarge : 0)
        .padding(.vertical, model.isIncomplete || model.unreadableCount > 0 ? WerkSpacing.regular : 0)
        .background(.bar.opacity(model.isIncomplete || model.unreadableCount > 0 ? 1 : 0))
    }
}
