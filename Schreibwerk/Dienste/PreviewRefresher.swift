//
//  PreviewRefresher.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.2)
//  Geändert: 17.12.2026 (v0.3.2: schreibt kein Vorschaubild aus unvollständigem Stand; Herkunft im Protokoll)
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
    /// - Returns: Inhalt je Seite (PDF-Hintergründe als Vektorseite).
    /// - Throws: Fehler der Ablage, etwa wenn eine Seite fehlt.
    static func renderInputs(for ids: [UUID], noteID: UUID, service: LibraryService) async throws -> [PageRenderInput] {
        let content = try await service.perform { store -> StoredContent in
            var pages: [StoredPage] = []
            var attachments: [String: Data] = [:]
            for pageID in ids {
                try store.refreshPage(noteID: noteID, pageID: pageID)
                let page = try store.loadPage(noteID: noteID, pageID: pageID)
                for name in page.referencedAttachments where attachments[name] == nil {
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
                    assignments: store.loadAssignments(noteID: noteID, pageID: pageID)
                ))
            }
            return StoredContent(pages: pages, attachments: attachments)
        }
        var documents: [String: PDFDocument] = [:]
        var loadedImages: [String: UIImage] = [:]
        return content.pages.map { item -> PageRenderInput in
            for element in item.page.elements where element.kind == .image {
                if let name = element.attachment, loadedImages[name] == nil, let data = content.attachments[name] {
                    loadedImages[name] = UIImage(data: data)
                }
            }
            var input = PageRenderInput(
                page: item.page, drawing: item.drawing.flatMap { try? PKDrawing(data: $0) }, images: loadedImages
            )
            if let reference = item.page.background, let data = content.attachments[reference.attachment] {
                let document = documents[reference.attachment] ?? PDFDocument(data: data)
                documents[reference.attachment] = document
                input.pdfPage = document?.page(at: reference.pageIndex)
            }
            input.assignments = item.assignments
            return input
        }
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
            guard let input = try? await renderInputs(for: [pageID], noteID: noteID, service: service).first,
                  let data = PageRenderer.previewData(input) else {
                continue
            }
            let saved: Bool? = try? await service.perform { store in
                try store.savePreview(data, noteID: noteID, pageID: pageID)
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
