//
//  TextRecognizer.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Texterkennung für die Handschriftsuche.
//  - `TextRecognizer`: erkennt Text in einem Bild mit der Texterkennung
//    des Systems; alles läuft auf dem Gerät.
//  - `SearchIndexer`: erkennt den Text der Seiten einer Notiz, für die
//    noch keiner abgelegt ist (Handschrift und Text der PDF-Seite), und
//    legt ihn als `text.txt` neben die Seite. Ändert sich die Handschrift,
//    löscht der Editor die Datei; die Seite wird dann neu erkannt.
//
//  Abhängigkeiten: Vision, PencilKit, UIKit, SchreibwerkKern,
//  LibraryService, PageRenderer, PDFSupport.
//

import PencilKit
import SchreibwerkKern
import UIKit
import Vision

/// Texterkennung in Bildern.
nonisolated enum TextRecognizer {
    /// Sprachen, in denen bevorzugt erkannt wird.
    static let languages = ["de-DE", "en-US"]

    /// Erkennt Text in einem Bild.
    ///
    /// - Parameter image: Bild, z. B. die Handschrift einer Seite auf weißem Grund.
    /// - Returns: erkannte Zeilen, durch Zeilenumbrüche getrennt; leer, wenn nichts erkannt wurde.
    static func recognize(_ image: CGImage) async -> String {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.recognitionLanguages = languages
                request.usesLanguageCorrection = true
                try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
                let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
                continuation.resume(returning: lines.joined(separator: "\n"))
            }
        }
    }
}

/// Erkennt und speichert den Text von Seiten für die Suche.
enum SearchIndexer {
    /// Breite des Bilds, in dem die Handschrift erkannt wird, in Pixel.
    static let recognitionWidth: CGFloat = 1500

    /// Inhalt einer Seite, deren Text erkannt werden soll.
    private struct PendingPage: Sendable {
        /// Beschreibung der Seite.
        let page: PageMetadata
        /// Daten der Handschrift.
        let drawing: Data?
        /// PDF-Datei des Hintergrunds.
        let pdf: Data?
    }

    /// Erkennt den Text aller Seiten einer Notiz, für die noch keiner abgelegt ist.
    ///
    /// - Parameters:
    ///   - note: Notiz.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Anzahl der Seiten, deren Text neu abgelegt wurde.
    @discardableResult
    static func indexMissingPages(of note: NoteMetadata, service: LibraryService) async -> Int {
        let noteID = note.id
        let pending = (try? await service.perform { store -> [PendingPage] in
            store.pagesNeedingRecognition(of: note).compactMap { pageID in
                guard let page = try? store.loadPage(noteID: noteID, pageID: pageID) else {
                    return nil
                }
                let drawing = (try? store.loadDrawing(noteID: noteID, pageID: pageID)) ?? nil
                let pdf = page.background.flatMap { try? store.loadAttachment($0.attachment, noteID: noteID) }
                return PendingPage(page: page, drawing: drawing, pdf: pdf)
            }
        }) ?? []
        var indexed = 0
        for item in pending {
            if Task.isCancelled {
                break
            }
            let text = await text(of: item.page, drawing: item.drawing, pdf: item.pdf)
            let pageID = item.page.id
            let saved: Bool? = try? await service.perform { store in
                try store.saveRecognizedText(text, noteID: noteID, pageID: pageID)
                return true
            }
            if saved == true {
                indexed += 1
            }
        }
        return indexed
    }

    /// Durchsuchbarer Text einer Seite: erkannte Handschrift und Text der PDF-Seite.
    ///
    /// - Parameters:
    ///   - page: Beschreibung der Seite.
    ///   - drawing: Daten der Handschrift oder `nil`.
    ///   - pdf: PDF-Datei des Hintergrunds oder `nil`.
    /// - Returns: Text; leer, wenn die Seite weder Handschrift noch PDF-Text trägt.
    static func text(of page: PageMetadata, drawing: Data?, pdf: Data?) async -> String {
        var parts: [String] = []
        if let drawing, let ink = try? PKDrawing(data: drawing), !ink.strokes.isEmpty {
            var plain = page
            plain.paper.style = .blank
            plain.background = nil
            plain.elements = []
            let image = PageRenderer.image(PageRenderInput(page: plain, drawing: ink), width: recognitionWidth)
            if let cgImage = image.cgImage {
                parts.append(await TextRecognizer.recognize(cgImage))
            }
        }
        if let pdf, let reference = page.background {
            parts.append(PDFSupport.text(of: pdf, pageIndex: reference.pageIndex))
        }
        return parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
