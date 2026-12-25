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

import PDFKit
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
    /// - Returns: erkannte Zeilen, durch Zeilenumbrüche getrennt; leer, wenn nichts erkannt wurde; `nil`, wenn die
    ///   Erkennung gescheitert ist.
    static func recognize(_ image: CGImage) async -> String? {
        await recognizeLines(image)?.map(\.text).joined(separator: "\n")
    }

    /// Führt eine Anfrage der Texterkennung aus.
    typealias Performer = @Sendable (VNImageRequestHandler, VNRecognizeTextRequest) throws -> Void

    /// Erkennt Text in einem Bild, Zeile für Zeile mit der Lage jedes Worts.
    ///
    /// Eine gescheiterte Erkennung ist nicht „kein Text“ (SW-78): Wer das Ergebnis ablegt, legt dann nichts ab, und der
    /// nächste Durchlauf versucht es erneut. Sonst gälte die Handschrift als erkannt, bis sie sich ändert.
    ///
    /// - Parameters:
    ///   - image: Bild, z. B. die Handschrift einer Seite auf weißem Grund.
    ///   - perform: führt die Anfrage aus; ersetzbar, damit sich das Scheitern prüfen lässt.
    /// - Returns: erkannte Zeilen in der Reihenfolge der Erkennung; leer, wenn nichts erkannt wurde; `nil`, wenn die
    ///   Erkennung gescheitert ist.
    static func recognizeLines(_ image: CGImage, perform: @escaping Performer = { try $0.perform([$1]) }) async -> [Line]? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.recognitionLanguages = languages
                request.usesLanguageCorrection = true
                do {
                    try perform(VNImageRequestHandler(cgImage: image, options: [:]), request)
                } catch {
                    continuation.resume(returning: nil)
                    return
                }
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
        let pending = (try? await service.perform { try $0.pagesNeedingRecognition(of: note) }) ?? []
        var indexed = 0
        for pageID in pending {
            // Während geschrieben wird, ruht die Erkennung; geladen wird Seite für Seite, nie alles auf einmal (SW-64, SW-65).
            await WritingActivity.shared.waitForPause()
            if Task.isCancelled {
                break
            }
            if await indexPage(pageID, noteID: noteID, service: service) {
                indexed += 1
            }
        }
        for unit in (try? await service.perform({ try $0.slipsNeedingText(of: note) })) ?? [] {
            await WritingActivity.shared.waitForPause()
            if Task.isCancelled {
                break
            }
            if case .slip(_, let pageID, let id) = unit, await indexSlip(id, noteID: noteID, pageID: pageID, service: service) {
                indexed += 1
            }
        }
        return indexed
    }

    /// Erkennt die Handschrift eines Notizzettels neu und legt das Ergebnis ab, wenn sie noch dieselbe ist.
    ///
    /// - Parameters:
    ///   - id: Kennung des Zettels.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: `true`, wenn geschrieben wurde.
    @discardableResult
    static func indexSlip(_ id: UUID, noteID: UUID, pageID: UUID, service: LibraryService) async -> Bool {
        guard let drawing = (try? await service.perform({ try $0.loadSlipInk(id, noteID: noteID, pageID: pageID) })) ?? nil else {
            return false
        }
        guard let outcome = await tileRecognition(drawing: drawing)?.outcome else {
            return notRecognized(service.store.paths.pageItem(StoragePaths.slipsDirectory, noteID, pageID), service: service)
        }
        let saved: Bool? = try? await service.perform { store in
            guard try store.loadSlipInk(id, noteID: noteID, pageID: pageID) == drawing else {
                return false
            }
            return try store.saveRecognition(outcome, for: .slip(note: noteID, page: pageID, slip: id))
        }
        return saved == true
    }

    /// Liest Einheiten, deren Text von einer schlechteren Erkennung stammt, noch einmal – nur in Schreibpausen.
    ///
    /// - Parameters:
    ///   - note: Notiz, Whiteboard oder Mindmap.
    ///   - limit: höchstens so viele Einheiten.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Zahl der neu abgelegten Einheiten und ob danach noch welche übrig sind.
    static func reread(_ note: NoteMetadata, limit: Int, service: LibraryService) async -> (done: Int, isMore: Bool) {
        let engine = StrokeReader.engine
        guard let pending = try? await service.perform({ try $0.unitsToReread(of: note, with: engine) }) else {
            return (0, true)
        }
        var done = 0
        for unit in pending.prefix(limit) {
            await WritingActivity.shared.waitForPause()
            if Task.isCancelled || PowerState.shared.isLowPower() {
                return (done, true)
            }
            let isSaved = switch unit {
            case .page(let noteID, let page): await indexPage(page, noteID: noteID, service: service)
            case .tile(let board, let tile): await indexTile(tile, boardID: board, service: service)
            case .node(let board, let node): await indexNode(node, boardID: board, service: service)
            case .slip(let noteID, let page, let slip): await indexSlip(slip, noteID: noteID, pageID: page, service: service)
            }
            done += isSaved ? 1 : 0
        }
        return (done, pending.count > limit)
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
        let pending = (try? await service.perform { store in
            // Vorausgewählt wird nach dem Stand am Gerät; erkannt wird nur, wenn der Text auch am aufgefrischten Ordner fehlt.
            try store.tilesNeedingText(boardID).filter { (try? store.needsTileText(boardID: boardID, tile: $0)) == true }
        }) ?? []
        var indexed = 0
        for tile in pending {
            await WritingActivity.shared.waitForPause()
            if Task.isCancelled {
                break
            }
            if await indexTile(tile, boardID: boardID, service: service) {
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
        let pending = (try? await service.perform { try $0.mindNodesNeedingText(boardID) }) ?? []
        var indexed = 0
        for node in pending {
            await WritingActivity.shared.waitForPause()
            if Task.isCancelled {
                break
            }
            if await indexNode(node, boardID: boardID, service: service) {
                indexed += 1
            }
        }
        return indexed
    }

    /// Erkennt die Handschrift einer Kachel neu und legt das Ergebnis ab, wenn sie noch dieselbe ist.
    ///
    /// - Parameters:
    ///   - tile: Kachel.
    ///   - boardID: Kennung der Fläche.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: `true`, wenn geschrieben wurde.
    @discardableResult
    static func indexTile(_ tile: TileID, boardID: UUID, service: LibraryService) async -> Bool {
        guard let drawing = try? await service.perform({ try $0.loadTileDrawing(boardID: boardID, tile: tile) }) else {
            return false
        }
        guard let outcome = await tileRecognition(drawing: drawing)?.outcome else {
            return notRecognized(service.store.paths.tileItem(StoragePaths.drawingFile, boardID, tile), service: service)
        }
        let saved: Bool? = try? await service.perform { store in
            // Hat der Editor die Kachel inzwischen geändert, gilt der Text nicht mehr.
            guard try store.loadTileDrawing(boardID: boardID, tile: tile) == drawing else {
                return false
            }
            return try store.saveRecognition(outcome, for: .tile(board: boardID, tile: tile))
        }
        return saved == true
    }

    /// Erkennt die Handschrift eines Knotens neu und legt das Ergebnis ab, wenn sie noch dieselbe ist.
    ///
    /// - Parameters:
    ///   - node: Kennung des Knotens.
    ///   - boardID: Kennung der Fläche.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: `true`, wenn geschrieben wurde.
    @discardableResult
    static func indexNode(_ node: UUID, boardID: UUID, service: LibraryService) async -> Bool {
        guard let drawing = (try? await service.perform({ try $0.loadMindInk(nodeID: node, boardID: boardID) })) ?? nil else {
            return false
        }
        guard var outcome = await tileRecognition(drawing: drawing)?.outcome else {
            return notRecognized(service.store.paths.mindNode(node, StoragePaths.nodeInkSuffix, boardID), service: service)
        }
        // Fundstellen markieren den ganzen Knoten; die Lage der Wörter braucht es nicht.
        outcome.layout = nil
        let result = outcome
        let saved: Bool? = try? await service.perform { store in
            guard try store.loadMindInk(nodeID: node, boardID: boardID) == drawing else {
                return false
            }
            return try store.saveRecognition(result, for: .node(board: boardID, node: node))
        }
        return saved == true
    }

    /// Vermerkt im Abgleichprotokoll, dass sich eine Handschrift nicht erkennen ließ; abgelegt wird dann nichts.
    ///
    /// - Parameters:
    ///   - url: Datei oder Ordner der Handschrift.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: immer `false` – es wurde nichts geschrieben.
    private static func notRecognized(_ url: URL, service: LibraryService) -> Bool {
        service.store.files.logFailure("Handschrift nicht erkannt", RecognitionFailure(), at: url)
        return false
    }

    /// Die Erkennung ist gescheitert, oder die Handschrift lässt sich auf diesem Gerät nicht lesen.
    struct RecognitionFailure: Error {}

    /// Erkannte Handschrift einer Kachel und die Lage ihrer Wörter auf der Fläche.
    ///
    /// - Parameters:
    ///   - drawing: Daten der Zeichnung in Flächenkoordinaten.
    ///   - perform: führt die Anfrage der Erkennung aus dem Bild aus.
    /// - Returns: Text (leer, wenn nichts erkannt wurde), Lage der Wörter und Lesarten; `nil`, wenn sich die Daten auf
    ///   diesem Gerät nicht lesen lassen oder die Erkennung gescheitert ist – beides ist nicht „keine Handschrift“.
    static func tileRecognition(drawing: Data, perform: @escaping TextRecognizer.Performer = { try $0.perform([$1]) }) async -> Recognition? {
        guard let ink = InkHold.drawing(drawing) else {
            return nil
        }
        guard !ink.strokes.isEmpty else {
            return Recognition(ink: InkText(), drawing: drawing)
        }
        guard let text = await inkText(of: ink, fromImage: { await imageLines(of: ink, perform: perform) }) else {
            return nil
        }
        return Recognition(ink: text, drawing: drawing)
    }

    /// Erkennt Handschrift aus dem Bild des Bereichs, den die Striche belegen.
    ///
    /// Verarbeitung: Gezeichnet wird auf weißem Grund – die Striche einer
    /// Kachel können über sie hinausreichen –; die Rahmen der Wörter werden
    /// vom Bild auf die Fläche umgerechnet.
    ///
    /// - Parameters:
    ///   - ink: Zeichnung in Flächenkoordinaten, nicht leer.
    ///   - perform: führt die Anfrage der Erkennung aus.
    /// - Returns: Text und Zeilen mit der Lage ihrer Wörter; `nil`, wenn die Erkennung gescheitert ist.
    private static func imageLines(of ink: PKDrawing, perform: @escaping TextRecognizer.Performer) async -> InkText? {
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
        guard let cgImage = image.cgImage, let recognized = await TextRecognizer.recognizeLines(cgImage, perform: perform) else {
            return nil
        }
        return InkText(text: recognized.map(\.text).joined(separator: "\n"), lines: boardLines(recognized, in: area))
    }

    /// Erkannte Handschrift ohne Bezug zu einer Datei.
    struct InkText: Sendable {
        /// Text; leer, wenn nichts erkannt wurde.
        var text = ""
        /// Zeilen mit der Lage ihrer Wörter.
        var lines: [RecognizedLine] = []
        /// Wörter mit weiteren Lesarten.
        var readings: [RecognizedReading] = []
    }

    /// Erkennt Handschrift mit der besten Erkennung des Geräts.
    ///
    /// Verarbeitung: Ab iOS und iPadOS 27 werden die Striche gelesen. Liefert
    /// das nichts, liest wie bisher die Erkennung aus dem Bild; fehlt nur die
    /// Lage einzelner Wörter, ergänzt sie das Bild, damit sich Fundstellen
    /// hervorheben lassen. Scheitert dabei die Erkennung aus dem Bild, bleibt
    /// der gelesene Text gültig; nur die Lage dieser Wörter fehlt.
    ///
    /// - Parameters:
    ///   - ink: Zeichnung, nicht leer.
    ///   - fromImage: Erkennung aus dem Bild; `nil`, wenn sie gescheitert ist.
    /// - Returns: Text, Lage der Wörter und Lesarten; `nil`, wenn die Striche nichts lieferten und die Erkennung aus
    ///   dem Bild gescheitert ist.
    private static func inkText(of ink: PKDrawing, fromImage: () async -> InkText?) async -> InkText? {
        guard let read = await StrokeReader.read(ink) else {
            return await fromImage()
        }
        let lines = read.isComplete ? read.lines : StrokeReading.supplement(read.lines, with: await fromImage()?.lines ?? [])
        return InkText(text: read.text, lines: lines, readings: read.readings)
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
            // Eine Seite, deren Handschrift oder PDF noch nicht geladen ist, wird nicht erkannt – sonst läge leerer Text bei ihr.
            let page = try store.loadPage(noteID: noteID, pageID: pageID)
            let drawing = try store.loadDrawing(noteID: noteID, pageID: pageID)
            return PendingPage(page: page, drawing: drawing)
        }
        guard let pending else {
            return false
        }
        if let drawing = pending.drawing, !InkHold.isReadable(drawing) {
            // Handschrift, die dieses Gerät nicht lesen kann, ist nicht „keine“: Es wird kein leerer Text abgelegt (SW-74, SW-78).
            return notRecognized(service.store.paths.pageItem(StoragePaths.drawingFile, noteID, pageID), service: service)
        }
        var pdf: PDFDocument?
        if let reference = pending.page.background {
            // Für alle Seiten dieselbe geöffnete Datei – nie mehrere Kopien im Speicher (SW-64).
            guard let document = try? await PDFAttachments.shared.document(reference.attachment, noteID: noteID, service: service) else {
                return false
            }
            pdf = document
        }
        guard let recognized = await recognition(of: pending.page, drawing: pending.drawing, pdf: pdf) else {
            return notRecognized(service.store.paths.pageItem(StoragePaths.drawingFile, noteID, pageID), service: service)
        }
        return await save(recognized, for: pending, noteID: noteID, service: service)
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
        let outcome = recognition.outcome
        let saved: Bool? = try? await service.perform { store in
            guard try store.loadDrawing(noteID: noteID, pageID: pageID) == recognized else {
                return false
            }
            return try store.saveRecognition(outcome, for: .page(note: noteID, page: pageID))
        }
        return saved == true
    }

    /// Ergebnis der Erkennung einer Seite.
    struct Recognition: Equatable, Sendable {
        /// Durchsuchbarer Text.
        let text: String
        /// Lage der erkannten Wörter.
        let layout: RecognizedLayout
        /// Weitere Lesarten mit dem Vermerk der Erkennung; `nil`, wenn aus dem Bild erkannt wurde oder keine Handschrift da ist.
        let readings: RecognizedReadings?

        /// Legt ein Ergebnis an und vermerkt, womit erkannt wurde.
        ///
        /// - Parameters:
        ///   - ink: erkannte Handschrift.
        ///   - drawing: Daten der Handschrift oder `nil`.
        ///   - other: weiterer Text der Seite mit seinen Zeilen (PDF).
        init(ink: InkText, drawing: Data?, other: InkText = InkText()) {
            text = [ink.text, other.text].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: "\n")
            layout = RecognizedLayout(drawing: drawing, lines: (ink.lines + other.lines).filter { !$0.words.isEmpty })
            let engine = StrokeReader.engine
            let text = text
            readings = engine == .image ? nil : drawing.map { RecognizedReadings(engine: engine, drawing: $0, text: text, readings: ink.readings) }
        }

        /// Ergebnis zum Ablegen.
        var outcome: RecognitionOutcome {
            RecognitionOutcome(text: text, layout: layout, readings: readings)
        }
    }

    /// Durchsuchbarer Text einer Seite: erkannte Handschrift und Text der PDF-Seite.
    ///
    /// - Parameters:
    ///   - page: Beschreibung der Seite.
    ///   - drawing: Daten der Handschrift oder `nil`.
    ///   - pdf: PDF-Datei des Hintergrunds oder `nil`.
    /// - Returns: Text; leer, wenn die Seite weder Handschrift noch PDF-Text trägt; `nil`, wenn sich die Handschrift
    ///   nicht lesen oder nicht erkennen ließ.
    static func text(of page: PageMetadata, drawing: Data?, pdf: PDFDocument?) async -> String? {
        await recognition(of: page, drawing: drawing, pdf: pdf)?.text
    }

    /// Durchsuchbarer Text einer Seite und die Lage seiner Wörter.
    ///
    /// Verarbeitung: Die Handschrift wird ohne Papier, Hintergrund und
    /// Elemente gelesen; aus dem Bild erkannte Rahmen werden auf die Seite
    /// umgerechnet. Vom PDF-Hintergrund kommen Text und Rahmen aus der
    /// PDF-Datei selbst.
    ///
    /// - Parameters:
    ///   - page: Beschreibung der Seite.
    ///   - drawing: Daten der Handschrift oder `nil`.
    ///   - pdf: PDF-Datei des Hintergrunds oder `nil`.
    ///   - perform: führt die Anfrage der Erkennung aus dem Bild aus.
    /// - Returns: Text (leer, wenn die Seite weder Handschrift noch PDF-Text trägt), Lage der Wörter und Lesarten;
    ///   `nil`, wenn sich die Handschrift auf diesem Gerät nicht lesen lässt oder die Erkennung gescheitert ist –
    ///   beides ist nicht „keine Handschrift“ (SW-78).
    static func recognition(
        of page: PageMetadata, drawing: Data?, pdf: PDFDocument?, perform: @escaping TextRecognizer.Performer = { try $0.perform([$1]) }
    ) async -> Recognition? {
        var handwriting = InkText(), printed = InkText()
        if let drawing {
            guard let ink = InkHold.drawing(drawing) else {
                return nil
            }
            if !ink.strokes.isEmpty {
                let read = await inkText(of: ink) {
                    var plain = page
                    plain.paper.style = .blank
                    plain.background = nil
                    plain.elements = []
                    guard let image = PageRenderer.image(PageRenderInput(page: plain, drawing: ink), width: recognitionWidth).cgImage,
                          let recognized = await TextRecognizer.recognizeLines(image, perform: perform) else {
                        return nil
                    }
                    return InkText(text: recognized.map(\.text).joined(separator: "\n"), lines: handwritingLines(recognized, pageSize: page.size))
                }
                guard let read else {
                    return nil
                }
                handwriting = read
            }
        }
        if let pdf, let reference = page.background {
            printed.text = PDFSupport.text(of: pdf, pageIndex: reference.pageIndex)
            printed.lines = pdf.page(at: reference.pageIndex).map { PDFSupport.lines(of: $0, pageSize: page.size.cgSize) } ?? []
        }
        return Recognition(ink: handwriting, drawing: drawing, other: printed)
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
