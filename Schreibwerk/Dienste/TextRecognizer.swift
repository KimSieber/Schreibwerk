//
//  TextRecognizer.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.1: Umrechnung der erkannten Zeilen in
//  Seitenkoordinaten als eigene Funktion)
//  Geändert: 15.12.2026 (v0.2.4: Handschrift der Whiteboards je Kachel)
//  Geändert: 15.12.2026 (v0.2.5: Handschrift der Knoten einer Mindmap)
//  Geändert: 17.12.2026 (v0.3.2: übergeht Seiten und Kacheln, die noch nicht geladen sind)
//
//  Zweck: Texterkennung für die Handschriftsuche.
//  - `TextRecognizer`: erkennt Text in einem Bild mit der Texterkennung
//    des Systems, Zeile für Zeile mit der Lage jedes Worts; alles läuft
//    auf dem Gerät.
//  - `SearchIndexer`: erkennt den Text der Seiten einer Notiz, für die
//    noch keiner abgelegt ist (Handschrift und Text der PDF-Seite), und
//    legt ihn als `text.txt` neben die Seite, dazu die Lage der Wörter
//    als `rahmen.json` (für das Hervorheben von Fundstellen). Ändert sich
//    die Handschrift, löscht der Editor beide Dateien; die Seite wird
//    dann neu erkannt. Seiten älterer Ablagen ohne `rahmen.json` werden
//    nacherkannt.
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

    /// Erkanntes Wort mit seiner Lage im Bild.
    struct Word: Equatable, Sendable {
        /// Text des Worts.
        let text: String
        /// Rahmen im Bild, in Anteilen von Breite und Höhe (0…1), Ursprung oben links.
        let box: CGRect
    }

    /// Erkannte Zeile.
    struct Line: Equatable, Sendable {
        /// Text der Zeile.
        let text: String
        /// Wörter der Zeile mit ihrer Lage; Wörter, deren Lage die Erkennung nicht liefert, fehlen.
        let words: [Word]
    }

    /// Erkennt Text in einem Bild.
    ///
    /// - Parameter image: Bild, z. B. die Handschrift einer Seite auf weißem Grund.
    /// - Returns: erkannte Zeilen, durch Zeilenumbrüche getrennt; leer, wenn nichts erkannt wurde.
    static func recognize(_ image: CGImage) async -> String {
        await recognizeLines(image).map(\.text).joined(separator: "\n")
    }

    /// Erkennt Text in einem Bild, Zeile für Zeile mit der Lage jedes Worts.
    ///
    /// - Parameter image: Bild, z. B. die Handschrift einer Seite auf weißem Grund.
    /// - Returns: erkannte Zeilen in der Reihenfolge der Erkennung; leer, wenn nichts erkannt wurde.
    static func recognizeLines(_ image: CGImage) async -> [Line] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.recognitionLanguages = languages
                request.usesLanguageCorrection = true
                try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
                let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first }.map { candidate in
                    Line(text: candidate.string, words: words(of: candidate))
                }
                continuation.resume(returning: lines)
            }
        }
    }

    /// Wörter einer erkannten Zeile mit ihrer Lage.
    ///
    /// - Parameter candidate: erkannte Zeile.
    /// - Returns: Wörter (durch Leerraum getrennt) mit Rahmen in Anteilen des Bilds, Ursprung oben links.
    static func words(of candidate: VNRecognizedText) -> [Word] {
        wordRanges(in: candidate.string).compactMap { range in
            guard let box = (try? candidate.boundingBox(for: range))?.boundingBox, box.width > 0, box.height > 0 else {
                return nil
            }
            return Word(text: String(candidate.string[range]), box: CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height))
        }
    }

    /// Zerlegt einen Text an Leerraum in Wörter.
    ///
    /// - Parameter text: Text einer Zeile.
    /// - Returns: Bereiche der Wörter in Leserichtung.
    static func wordRanges(in text: String) -> [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        var start: String.Index?
        for index in text.indices {
            if text[index].isWhitespace {
                if let begin = start {
                    ranges.append(begin..<index)
                    start = nil
                }
            } else if start == nil {
                start = index
            }
        }
        if let begin = start {
            ranges.append(begin..<text.endIndex)
        }
        return ranges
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
            try store.pagesNeedingRecognition(of: note).compactMap { pageID in
                // Eine Seite, deren Handschrift noch nicht geladen ist, wird nicht erkannt – sonst läge leerer Text bei ihr.
                guard let page = try? store.loadPage(noteID: noteID, pageID: pageID) else {
                    return nil
                }
                let drawing: Data?
                do {
                    drawing = try store.loadDrawing(noteID: noteID, pageID: pageID)
                } catch {
                    return nil
                }
                var pdf: Data?
                if let background = page.background {
                    guard let loaded = try? store.loadAttachment(background.attachment, noteID: noteID) else {
                        return nil
                    }
                    pdf = loaded
                }
                return PendingPage(page: page, drawing: drawing, pdf: pdf)
            }
        }) ?? []
        var indexed = 0
        for item in pending {
            if Task.isCancelled {
                break
            }
            if await save(recognition(of: item.page, drawing: item.drawing, pdf: item.pdf), for: item, noteID: noteID, service: service) {
                indexed += 1
            }
        }
        return indexed
    }

    /// Größte Auflösung, in der die Handschrift einer Kachel erkannt wird, in Bildpunkten je Punkt (wie bei einer A4-Seite).
    static let tileScale: CGFloat = 2.5
    /// Größte Kantenlänge des Bilds einer Kachel in Bildpunkten.
    static let tileImageSide: CGFloat = 3200

    /// Erkennt die Handschrift aller Kacheln einer Fläche, für die noch kein Text abgelegt ist.
    ///
    /// Hat der Editor die Kachel inzwischen geändert, wird nichts geschrieben;
    /// sie wird beim nächsten Durchlauf neu erkannt.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Anzahl der Kacheln, deren Text neu abgelegt wurde.
    @discardableResult
    static func indexMissingTiles(of boardID: UUID, service: LibraryService) async -> Int {
        let pending = (try? await service.perform { store -> [(tile: TileID, drawing: Data)] in
            try store.tilesNeedingText(boardID).compactMap { tile in
                // Vorausgewählt wird nach dem Stand am Gerät; erkannt wird nur, wenn der Text auch am aufgefrischten Ordner fehlt.
                guard (try? store.needsTileText(boardID: boardID, tile: tile)) == true,
                      let drawing = try? store.loadTileDrawing(boardID: boardID, tile: tile) else {
                    return nil
                }
                return (tile, drawing)
            }
        }) ?? []
        var indexed = 0
        for item in pending {
            if Task.isCancelled {
                break
            }
            let recognition = await tileRecognition(drawing: item.drawing)
            let tile = item.tile
            let recognized = item.drawing
            let saved: Bool? = try? await service.perform { store in
                guard try store.loadTileDrawing(boardID: boardID, tile: tile) == recognized else {
                    return false
                }
                try store.saveTileText(recognition.text, layout: recognition.layout, boardID: boardID, tile: tile)
                return true
            }
            if saved == true {
                indexed += 1
            }
        }
        return indexed
    }

    /// Erkennt die Handschrift aller Knoten einer Mindmap, für die noch kein Text abgelegt ist.
    ///
    /// Hat der Editor die Handschrift inzwischen geändert, wird nichts
    /// geschrieben; sie wird beim nächsten Durchlauf neu erkannt.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Anzahl der Knoten, deren Text neu abgelegt wurde.
    @discardableResult
    static func indexMissingNodes(of boardID: UUID, service: LibraryService) async -> Int {
        let pending = (try? await service.perform { store -> [(node: UUID, drawing: Data)] in
            try store.mindNodesNeedingText(boardID).compactMap { node in
                guard let drawing = try? store.loadMindInk(nodeID: node, boardID: boardID) else {
                    return nil
                }
                return (node, drawing)
            }
        }) ?? []
        var indexed = 0
        for item in pending {
            if Task.isCancelled {
                break
            }
            let text = await tileRecognition(drawing: item.drawing).text
            let node = item.node
            let recognized = item.drawing
            let saved: Bool? = try? await service.perform { store in
                guard try store.loadMindInk(nodeID: node, boardID: boardID) == recognized else {
                    return false
                }
                try store.saveMindInkText(text, nodeID: node, boardID: boardID)
                return true
            }
            if saved == true {
                indexed += 1
            }
        }
        return indexed
    }

    /// Erkannte Handschrift einer Kachel und die Lage ihrer Wörter auf der Fläche.
    ///
    /// Verarbeitung: Gezeichnet wird der Bereich, den die Striche der
    /// Kachel belegen – sie können über die Kachel hinausreichen –, auf
    /// weißem Grund; die Rahmen der Wörter werden vom Bild auf die Fläche
    /// umgerechnet.
    ///
    /// - Parameter drawing: Daten der Zeichnung in Flächenkoordinaten.
    /// - Returns: Text (leer, wenn nichts erkannt wurde) und Lage der Wörter.
    static func tileRecognition(drawing: Data) async -> Recognition {
        guard let ink = try? PKDrawing(data: drawing), !ink.strokes.isEmpty else {
            return Recognition(text: "", layout: RecognizedLayout(drawing: drawing, lines: []))
        }
        let area = ink.bounds.insetBy(dx: -12, dy: -12)
        let scale = min(tileScale, tileImageSide / max(area.width, area.height))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        let size = CGSize(width: (area.width * scale).rounded(.up), height: (area.height * scale).rounded(.up))
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            var picture: UIImage?
            UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
                picture = ink.image(from: area, scale: scale)
            }
            picture?.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let cgImage = image.cgImage else {
            return Recognition(text: "", layout: RecognizedLayout(drawing: drawing, lines: []))
        }
        let recognized = await TextRecognizer.recognizeLines(cgImage)
        let text = recognized.map(\.text).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = boardLines(recognized, in: area)
        return Recognition(text: text, layout: RecognizedLayout(drawing: drawing, lines: lines))
    }

    /// Rechnet erkannte Zeilen der Handschrift vom Bild auf die Fläche um.
    ///
    /// - Parameters:
    ///   - recognized: erkannte Zeilen; die Rahmen der Wörter in Anteilen von Breite und Höhe des Bilds.
    ///   - area: Bereich der Fläche, den das Bild zeigt.
    /// - Returns: Zeilen der Handschrift mit den Rahmen der Wörter in Flächenkoordinaten; Zeilen ohne Wörter entfallen.
    static func boardLines(_ recognized: [TextRecognizer.Line], in area: CGRect) -> [RecognizedLine] {
        recognized.compactMap { line in
            guard !line.words.isEmpty else {
                return nil
            }
            return RecognizedLine(source: .handwriting, words: line.words.map { word in
                RecognizedWord(text: word.text, frame: PageFrame(
                    x: area.minX + word.box.minX * area.width, y: area.minY + word.box.minY * area.height,
                    width: word.box.width * area.width, height: word.box.height * area.height
                ))
            })
        }
    }

    /// Erkennt den Text einer einzelnen Seite neu und legt ihn mit der Lage der Wörter ab.
    ///
    /// Dient dem Editor, wenn eine Fundstelle auf einer Seite gezeigt werden
    /// soll, deren Wörter noch keine Lage haben.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite.
    ///   - noteID: Kennung der Notiz.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: `true`, wenn Text und Lage abgelegt wurden.
    @discardableResult
    static func indexPage(_ pageID: UUID, noteID: UUID, service: LibraryService) async -> Bool {
        let pending = try? await service.perform { store -> PendingPage in
            let page = try store.loadPage(noteID: noteID, pageID: pageID)
            let drawing = try store.loadDrawing(noteID: noteID, pageID: pageID)
            let pdf = page.background.flatMap { try? store.loadAttachment($0.attachment, noteID: noteID) }
            return PendingPage(page: page, drawing: drawing, pdf: pdf)
        }
        guard let pending else {
            return false
        }
        return await save(recognition(of: pending.page, drawing: pending.drawing, pdf: pending.pdf), for: pending, noteID: noteID, service: service)
    }

    /// Legt das Ergebnis einer Erkennung ab, wenn die Handschrift der Seite noch dieselbe ist.
    ///
    /// Hat der Editor die Handschrift inzwischen geändert, wird nichts
    /// geschrieben; die Seite wird beim nächsten Durchlauf neu erkannt.
    ///
    /// - Parameters:
    ///   - recognition: erkannter Text und Lage der Wörter.
    ///   - item: Inhalt der Seite, aus dem erkannt wurde.
    ///   - noteID: Kennung der Notiz.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: `true`, wenn geschrieben wurde.
    private static func save(_ recognition: Recognition, for item: PendingPage, noteID: UUID, service: LibraryService) async -> Bool {
        let pageID = item.page.id
        let recognized = item.drawing
        let saved: Bool? = try? await service.perform { store in
            guard try store.loadDrawing(noteID: noteID, pageID: pageID) == recognized else {
                return false
            }
            try store.saveRecognition(text: recognition.text, layout: recognition.layout, noteID: noteID, pageID: pageID)
            return true
        }
        return saved == true
    }

    /// Ergebnis der Erkennung einer Seite.
    struct Recognition: Equatable, Sendable {
        /// Durchsuchbarer Text.
        let text: String
        /// Lage der erkannten Wörter.
        let layout: RecognizedLayout
    }

    /// Durchsuchbarer Text einer Seite: erkannte Handschrift und Text der PDF-Seite.
    ///
    /// - Parameters:
    ///   - page: Beschreibung der Seite.
    ///   - drawing: Daten der Handschrift oder `nil`.
    ///   - pdf: PDF-Datei des Hintergrunds oder `nil`.
    /// - Returns: Text; leer, wenn die Seite weder Handschrift noch PDF-Text trägt.
    static func text(of page: PageMetadata, drawing: Data?, pdf: Data?) async -> String {
        await recognition(of: page, drawing: drawing, pdf: pdf).text
    }

    /// Durchsuchbarer Text einer Seite und die Lage seiner Wörter.
    ///
    /// Verarbeitung: Die Handschrift wird ohne Papier, Hintergrund und
    /// Elemente gezeichnet und erkannt; die Rahmen der Wörter werden vom
    /// Bild auf die Seite umgerechnet. Vom PDF-Hintergrund kommen Text und
    /// Rahmen aus der PDF-Datei selbst.
    ///
    /// - Parameters:
    ///   - page: Beschreibung der Seite.
    ///   - drawing: Daten der Handschrift oder `nil`.
    ///   - pdf: PDF-Datei des Hintergrunds oder `nil`.
    /// - Returns: Text (leer, wenn die Seite weder Handschrift noch PDF-Text trägt) und Lage der Wörter.
    static func recognition(of page: PageMetadata, drawing: Data?, pdf: Data?) async -> Recognition {
        var parts: [String] = []
        var lines: [RecognizedLine] = []
        if let drawing, let ink = try? PKDrawing(data: drawing), !ink.strokes.isEmpty {
            var plain = page
            plain.paper.style = .blank
            plain.background = nil
            plain.elements = []
            let image = PageRenderer.image(PageRenderInput(page: plain, drawing: ink), width: recognitionWidth)
            if let cgImage = image.cgImage {
                let recognized = await TextRecognizer.recognizeLines(cgImage)
                parts.append(recognized.map(\.text).joined(separator: "\n"))
                lines += handwritingLines(recognized, pageSize: page.size)
            }
        }
        if let pdf, let reference = page.background {
            parts.append(PDFSupport.text(of: pdf, pageIndex: reference.pageIndex))
            lines += PDFSupport.lines(of: pdf, pageIndex: reference.pageIndex, pageSize: page.size.cgSize)
        }
        let text = parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: "\n")
        return Recognition(text: text, layout: RecognizedLayout(drawing: drawing, lines: lines.filter { !$0.words.isEmpty }))
    }

    /// Rechnet erkannte Zeilen der Handschrift vom Bild auf die Seite um.
    ///
    /// - Parameters:
    ///   - recognized: erkannte Zeilen; die Rahmen der Wörter in Anteilen von Breite und Höhe des Bilds.
    ///   - pageSize: Größe der Seite in Punkten.
    /// - Returns: Zeilen der Handschrift mit den Rahmen der Wörter in Seitenkoordinaten.
    static func handwritingLines(_ recognized: [TextRecognizer.Line], pageSize: PageSize) -> [RecognizedLine] {
        recognized.map { line in
            RecognizedLine(source: .handwriting, words: line.words.map { word in
                RecognizedWord(text: word.text, frame: PageFrame(
                    x: word.box.minX * pageSize.width, y: word.box.minY * pageSize.height,
                    width: word.box.width * pageSize.width, height: word.box.height * pageSize.height
                ))
            })
        }
    }
}
