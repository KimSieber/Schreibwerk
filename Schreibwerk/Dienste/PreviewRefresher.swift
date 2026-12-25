//
//  PreviewRefresher.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.2)
//  Geändert: 17.12.2026 (v0.3.2: schreibt kein Vorschaubild aus unvollständigem Stand; Herkunft im Protokoll;
//  v0.3.3: vermerkt den gezeichneten Stand, zeichnet nichts aus unlesbarer Handschrift – SW-27)
//  Geändert: 25.12.2026 (v0.6.1: nicht lesbare Handschrift: kein Vorschaubild ohne sie, Eintrag im Protokoll, SW-74)
//
//  Zweck: Zeichnet Vorschaubilder von Seiten aus der Ablage – für alle
//  Seiten, deren Vorschaubild fehlt oder älter ist als die Seite. Damit
//  hängt ein Vorschaubild nicht mehr davon ab, dass die Seite auf diesem
//  Gerät geöffnet und geändert wurde: Auch ein iPhone, das eine Notiz nur
//  ansieht, zeichnet nach, was fehlt.
//
//  - `renderInputs`: lädt, was zum Zeichnen von Seiten nötig ist
//    (Beschreibung, Handschrift, Bilder, PDF-Hintergrund, Aufträge). Das
//    ist dieselbe Quelle, aus der Blatt und PDF-Export entstehen; die
//    Miniatur zeigt deshalb immer das Papier der Seite.
//  - `refresh`: zeichnet die veralteten Vorschaubilder einer Notiz neu.
//
//  Abgrenzung: Wann ein Vorschaubild veraltet ist → PreviewState (Kern);
//  das Zeichnen → PageRenderer.
//
//  Abhängigkeiten: Foundation, PDFKit, PencilKit, UIKit, SchreibwerkKern,
//  LibraryService, PageRenderer.
//

import Foundation
import PDFKit
import PencilKit
import SchreibwerkKern
import UIKit

/// Zeichnet fehlende und veraltete Vorschaubilder nach.
enum PreviewRefresher {
    /// Inhalt einer Seite als Ergebnis eines Zugriffs auf die Ablage.
    private struct StoredPage: Sendable {
        /// Beschreibung der Seite.
        let page: PageMetadata
        /// Daten der Handschrift.
        let drawing: Data?
        /// Aufträge der Seite.
        let assignments: [Assignment]
        /// Notizzettel der Seite.
        let slips: [StoredSlip]
    }

    /// Seiten samt Anhängen als Ergebnis eines Zugriffs auf die Ablage.
    private struct StoredContent: Sendable {
        /// Seiten in der gewünschten Reihenfolge.
        let pages: [StoredPage]
        /// Anhänge nach Dateiname.
        let attachments: [String: Data]
    }

    /// Lädt, was zum Zeichnen von Seiten nötig ist: Beschreibung, Handschrift, Anhänge und Aufträge.
    ///
    /// - Parameters:
    ///   - ids: Kennungen der Seiten in der gewünschten Reihenfolge.
    ///   - noteID: Kennung der Notiz.
    ///   - service: Zugriff auf die Ablage.
    ///   - strict: `true` für Vorschaubilder – eine unlesbare Handschrift ist dann ein Fehler; sonst (Export) bleibt die Seite ohne sie
    ///     und trägt den Vermerk `isInkUnreadable`, damit der Export es meldet (SW-74).
    /// - Returns: Inhalt je Seite (PDF-Hintergründe als Vektorseite).
    /// - Throws: Fehler der Ablage, etwa wenn eine Seite fehlt.
    static func renderInputs(for ids: [UUID], noteID: UUID, service: LibraryService, strict: Bool = false) async throws -> [PageRenderInput] {
        let content = try await service.perform { store -> StoredContent in
            var pages: [StoredPage] = []
            var attachments: [String: Data] = [:]
            for pageID in ids {
                try store.refreshPage(noteID: noteID, pageID: pageID)
                let page = try store.loadPage(noteID: noteID, pageID: pageID)
                for name in page.referencedAttachments where attachments[name] == nil && name != page.background?.attachment {
                    do {
                        attachments[name] = try store.loadAttachment(name, noteID: noteID)
                    } catch where StorageError.isNotLoaded(error) {
                        // Ein Bild, das noch nicht geladen ist, darf im Vorschaubild nicht einfach fehlen.
                        throw error
                    } catch {
                        continue
                    }
                }
                pages.append(StoredPage(
                    page: page, drawing: try store.loadDrawing(noteID: noteID, pageID: pageID),
                    assignments: try store.loadAssignments(noteID: noteID, pageID: pageID), slips: try store.loadSlips(noteID: noteID, pageID: pageID)
                ))
            }
            return StoredContent(pages: pages, attachments: attachments)
        }
        // Eine PDF-Datei wird einmal geöffnet und für alle Seiten benutzt – auch über mehrere Aufrufe hinweg (SW-64).
        var documents: [String: PDFDocument] = [:]
        for reference in content.pages.compactMap(\.page.background) where documents[reference.attachment] == nil {
            documents[reference.attachment] = try await PDFAttachments.shared.document(reference.attachment, noteID: noteID, service: service)
        }
        var loadedImages: [String: UIImage] = [:]
        return try content.pages.map { item -> PageRenderInput in
            for element in item.page.elements where element.kind == .image {
                if let name = element.attachment, loadedImages[name] == nil, let data = content.attachments[name] {
                    loadedImages[name] = UIImage(data: data)
                }
            }
            let drawing = strict ? try item.drawing.map(Self.drawing) : item.drawing.flatMap { try? Self.drawing(from: $0) }
            var input = PageRenderInput(page: item.page, drawing: drawing, images: loadedImages)
            if let reference = item.page.background {
                input.pdfPage = documents[reference.attachment]?.page(at: reference.pageIndex)
            }
            input.assignments = item.assignments
            input.slips = try item.slips.map { stored in
                let ink = strict ? try stored.ink.map(Self.drawing) : stored.ink.flatMap { try? Self.drawing(from: $0) }
                return Slip(note: stored.note, drawing: ink ?? PKDrawing(), isInkUnreadable: stored.ink != nil && ink == nil)
            }
            input.isInkUnreadable = (item.drawing != nil && drawing == nil) || input.slips.contains(where: \.isInkUnreadable)
            return input
        }
    }

    /// Liest eine abgelegte Handschrift.
    ///
    /// - Parameter data: Daten der Handschrift.
    /// - Returns: Handschrift.
    /// - Throws: `StorageError.unreadable`, wenn die Daten keine Handschrift sind – etwa weil die Datei
    ///   erst zum Teil angekommen ist. Dann wird nicht gezeichnet, statt eine leere Seite zu zeigen.
    static func drawing(from data: Data) throws -> PKDrawing {
        guard let drawing = InkHold.drawing(data) else {
            throw StorageError.unreadable(StoragePaths.drawingFile)
        }
        return drawing
    }

    /// Zeichnet die fehlenden und veralteten Vorschaubilder einer Notiz neu.
    ///
    /// Verarbeitung: Die Ablage nennt die betroffenen Seiten; jede wird aus
    /// ihrem gespeicherten Stand gezeichnet und ihr Vorschaubild geschrieben.
    /// Zwischen zwei Seiten kommen andere Aufgaben zum Zug. Eine Seite, die
    /// sich nicht lesen lässt, wird übergangen.
    ///
    /// - Parameters:
    ///   - note: Notiz.
    ///   - service: Zugriff auf die Ablage.
    ///   - limit: höchstens so viele Seiten vom Anfang der Notiz betrachten; `nil` = alle.
    ///   - skipping: Seiten, die nicht gezeichnet werden (etwa die gezeigte mit ungespeicherten Änderungen).
    /// - Returns: Anzahl der geschriebenen Vorschaubilder.
    @discardableResult
    static func refresh(_ note: NoteMetadata, service: LibraryService, limit: Int? = nil, skipping: Set<UUID> = []) async -> Int {
        var considered = note
        if let limit {
            considered.pageIDs = Array(note.pageIDs.prefix(limit))
        }
        let candidates = considered
        let stale = await (try? service.perform { $0.pagesNeedingPreview(of: candidates) }) ?? []
        let noteID = note.id
        var written = 0
        for pageID in stale where !skipping.contains(pageID) {
            if Task.isCancelled {
                break
            }
            // Der Stand der Seite wird vor dem Laden gelesen: Ändert sie sich danach, wird noch einmal gezeichnet.
            guard let sources = try? await service.perform({ try $0.previewSources(noteID: noteID, pageID: pageID) }) else {
                continue
            }
            let input: PageRenderInput?
            do {
                input = try await renderInputs(for: [pageID], noteID: noteID, service: service, strict: true).first
            } catch StorageError.unreadable {
                // Nicht lesbare Handschrift fehlt nicht stillschweigend: Das vorhandene Vorschaubild bleibt, das Protokoll nennt den Grund (SW-74).
                if let log = service.store.files.log, log.isEnabled {
                    let url = service.store.paths.pageItem(StoragePaths.previewFile, noteID, pageID)
                    log.preview("nicht gezeichnet", at: url, detail: "Handschrift auf diesem Gerät nicht lesbar")
                }
                continue
            } catch {
                continue
            }
            guard let input, let data = PageRenderer.previewData(input) else {
                continue
            }
            let saved: Bool? = try? await service.perform { store in
                try store.savePreview(data, noteID: noteID, pageID: pageID, sources: sources)
                return true
            }
            if saved == true {
                written += 1
                if let log = service.store.files.log, log.isEnabled {
                    let url = service.store.paths.pageItem(StoragePaths.previewFile, noteID, pageID)
                    log.preview("neu gezeichnet", at: url, detail: PagePreview.describe(UIImage(data: data), bytes: data.count))
                }
            }
            await Task.yield()
        }
        return written
    }
}
