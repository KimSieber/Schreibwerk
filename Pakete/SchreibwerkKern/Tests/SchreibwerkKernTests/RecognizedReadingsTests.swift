//
//  RecognizedReadingsTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.6, SW-41)
//
//  Zweck: Tests zu den weiteren Lesarten: Zusammensetzen aus Text und
//  Fundstellen, Vermerk der Erkennung, Vorrang der besseren Erkennung,
//  Bestand zum Nachlesen und Suche über die Lesarten – auf Seite, Kachel
//  und Knoten.
//
//  Abhängigkeiten: Testing, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

/// Tests zu Lesarten und Vermerk der Erkennung.
@Suite("Lesarten der Handschrift und Vermerk der Erkennung")
struct RecognizedReadingsTests {
    /// Strich-Erkennung in der Version, die die Tests annehmen.
    private let strokes = RecognitionEngine.strokes(version: 9)

    /// Rahmen an einer Stelle.
    ///
    /// - Parameters:
    ///   - x: linker Rand.
    ///   - y: oberer Rand.
    /// - Returns: Rahmen von 60 × 30 Punkt.
    private func frame(_ x: Double, _ y: Double) -> PageFrame {
        PageFrame(x: x, y: y, width: 60, height: 30)
    }

    /// Ergebnis der Strich-Erkennung zu einer Zeichnung mit einer weiteren Lesart.
    ///
    /// - Parameters:
    ///   - drawing: Handschrift.
    ///   - engine: Erkennung.
    /// - Returns: „Brot und Käse“ mit der Lesart „Vase“.
    private func outcome(_ drawing: Data, engine: RecognitionEngine) -> RecognitionOutcome {
        let text = "Brot und Käse"
        let words = [RecognizedWord(text: "Brot", frame: frame(0, 0)), RecognizedWord(text: "Käse", frame: frame(200, 0))]
        return RecognitionOutcome(
            text: text, layout: RecognizedLayout(drawing: drawing, lines: [RecognizedLine(source: .handwriting, words: words)]),
            readings: RecognizedReadings(
                engine: engine, drawing: drawing, text: text,
                readings: [
                    RecognizedReading(word: "Käse", others: ["Vase", "Nase"], frame: frame(200, 0)),
                    RecognizedReading(word: "", others: ["Pfeil"], frame: frame(0, 300)),
                ]
            )
        )
    }

    @Test("Zusammensetzen: angehängte Zeilen werden getrennt, Lesarten finden ihr Wort, gleiche entfallen")
    func assemble() {
        let text = "Mi 1 und Karte und Kompass\nRest"
        let alternatives = "Mi: 1 und\nKate und Compass\nKARTE und\nM i\nPfeil"
        #expect(StrokeReading.words(text: text, alternatives: alternatives)
            == ["Mi", "1", "und", "Karte", "Kompass", "Rest", "Mi:", "Kate", "Compass", "KARTE", "Pfeil"])
        let result = StrokeReading.assemble(text: text, alternatives: alternatives, frames: [
            "Mi": [frame(0, 0)], "1": [frame(70, 2)], "und": [frame(70, 60), frame(140, 0)], "Karte": [frame(0, 58)], "Kompass": [frame(140, 61)],
            "Mi:": [frame(0, 0)], "Kate": [frame(0, 58)], "Compass": [frame(140, 61)], "KARTE": [frame(0, 58)], "Pfeil": [frame(300, 300)],
        ])
        #expect(result.text == "Mi 1 und\nKarte und Kompass\nRest")
        #expect(result.lines.map { $0.words.map(\.text) } == [["Mi", "1", "und"], ["Karte", "und", "Kompass"]])
        #expect(!result.isComplete, "„Rest“ hat keine Lage")
        #expect(result.readings == [
            RecognizedReading(word: "Mi", others: ["Mi:"], frame: frame(0, 0)), RecognizedReading(word: "Karte", others: ["Kate"], frame: frame(0, 58)),
            RecognizedReading(word: "Kompass", others: ["Compass"], frame: frame(140, 61)),
            RecognizedReading(word: "", others: ["Pfeil"], frame: frame(300, 300)),
        ])
        #expect(StrokeReading.assemble(text: "", alternatives: "", frames: [:]).text.isEmpty)
    }

    @Test("Fehlende Lagen ergänzt die zweite Erkennung nur dort, wo noch kein Wort steht")
    func supplement() {
        let known = [RecognizedLine(source: .handwriting, words: [RecognizedWord(text: "Karte", frame: frame(0, 0))])]
        let fallback = [
            RecognizedLine(source: .handwriting, words: [RecognizedWord(text: "Karto", frame: frame(2, 1))]),
            RecognizedLine(source: .handwriting, words: [RecognizedWord(text: "Rest", frame: frame(0, 60))]),
        ]
        #expect(StrokeReading.supplement(known, with: fallback).flatMap(\.words).map(\.text) == ["Karte", "Rest"])
    }

    @Test("Rang: Striche vor Bild, höhere Version vor niedrigerer, Unbekanntes vor beidem")
    func ranks() {
        #expect(strokes.outranks(.image) && !RecognitionEngine.image.outranks(strokes))
        #expect(RecognitionEngine.strokes(version: 10).outranks(strokes) && !strokes.outranks(strokes))
        #expect(RecognitionEngine(name: "morgen", version: 1).outranks(strokes))
    }

    @Test("Seite: Die ältere Erkennung überschreibt nichts, was die bessere gelesen hat – außer die Handschrift ist neu")
    func precedence() throws {
        let temp = TempStorage()
        let store = temp.store
        let note = try store.createNote(kind: .looseNote, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let page = note.pageIDs[0], unit = RecognitionUnit.page(note: note.id, page: note.pageIDs[0])
        let drawing = Data("striche".utf8)
        try store.saveDrawing(drawing, noteID: note.id, pageID: page)
        #expect(try store.recognitionEngine(of: unit) == nil)
        #expect(try store.unitsToReread(of: note, with: strokes).isEmpty, "was gar nicht erkannt ist, holt der gewöhnliche Durchgang")

        let old = RecognizedLayout(drawing: drawing, lines: [])
        try store.saveRecognition(text: "Brot und Häse", layout: old, noteID: note.id, pageID: page)
        #expect(try store.recognitionEngine(of: unit) == .image && store.loadReadings(unit) == nil)
        #expect(try store.unitsToReread(of: note, with: strokes) == [unit])
        #expect(try store.unitsToReread(of: note, with: .image).isEmpty)

        #expect(try store.saveRecognition(outcome(drawing, engine: strokes), for: unit))
        #expect(try store.recognitionEngine(of: unit) == strokes)
        #expect(try store.unitsToReread(of: note, with: strokes).isEmpty)
        #expect(try store.unitsToReread(of: note, with: .strokes(version: 10)) == [unit])
        #expect(try !store.saveRecognition(RecognitionOutcome(text: "alt", layout: old), for: unit))
        #expect(try store.loadRecognizedText(noteID: note.id, pageID: page) == "Brot und Käse")

        // Eine ältere Version der App kennt den Vermerk nicht und erkennt selbst neu: Er gilt dann nicht mehr.
        try store.files.write(Data("fremd".utf8), to: store.paths.pageItem(StoragePaths.textFile, note.id, page))
        #expect(try store.recognitionEngine(of: unit) == .image)
        #expect(try store.searchTexts(of: note)[0].readings.isEmpty)
        #expect(try store.unitsToReread(of: note, with: strokes) == [unit])

        // Neue Handschrift: Der alte Vermerk hält nichts auf.
        #expect(try store.saveRecognition(outcome(drawing, engine: strokes), for: unit))
        try store.saveDrawing(Data("neu".utf8), noteID: note.id, pageID: page)
        #expect(try store.saveRecognition(RecognitionOutcome(text: "neu", layout: nil), for: unit))
        #expect(store.loadReadings(unit) == nil && store.loadRecognizedLayout(noteID: note.id, pageID: page) == nil)

        try store.saveRecognition(outcome(Data("neu".utf8), engine: strokes), for: unit)
        try store.removeRecognizedText(noteID: note.id, pageID: page)
        #expect(store.loadReadings(unit) == nil)
    }

    @Test("Suche in der Notiz: Eine weitere Lesart wird gefunden und hervorgehoben, der Ausschnitt zeigt den erkannten Text")
    func pageSearch() throws {
        let temp = TempStorage()
        let store = temp.store
        let note = try store.createNote(kind: .looseNote, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let page = note.pageIDs[0], drawing = Data("striche".utf8)
        try store.saveDrawing(drawing, noteID: note.id, pageID: page)
        try store.saveRecognition(outcome(drawing, engine: strokes), for: .page(note: note.id, page: page))
        let texts = try store.searchTexts(of: note)
        #expect(texts[0].text == "Brot und Käse")
        let hit = try #require(NoteSearch.hit(for: NoteSearch.terms("vase"), in: note, pages: texts))
        #expect(hit.pageID == page && hit.snippet == "Brot und Käse")
        #expect(NoteSearch.hit(for: NoteSearch.terms("brot nase"), in: note, pages: texts)?.snippet == "Brot und Käse")
        #expect(NoteSearch.hit(for: NoteSearch.terms("pfeil"), in: note, pages: texts) == SearchHit(noteID: note.id, pageID: page, pageNumber: 1, snippet: ""))
        #expect(NoteSearch.hit(for: NoteSearch.terms("hase"), in: note, pages: texts) == nil)
        let layout = try #require(store.loadRecognizedLayout(noteID: note.id, pageID: page))
        #expect(NoteSearch.marks(for: ["vase"], in: layout).map(\.frame) == [frame(200, 0)])
        #expect(NoteSearch.marks(for: ["pfeil"], in: layout).map(\.frame) == [frame(0, 300)])
        #expect(try store.searchCounts(for: ["vase"], in: note).map(\.count) == [1])
        #expect(try store.pagesContainAll(["vase", "brot"], in: note) && !store.pagesContainAll(["hase"], in: note))
    }

    @Test("Whiteboard und Mindmap: Lesarten je Kachel und Knoten, Nachlesen, Aufräumen mit der Handschrift")
    func boards() throws {
        let temp = TempStorage()
        let store = temp.store
        let board = try store.createNote(kind: .mindmap, title: "M", coverColorHex: "#378ADD", now: T.at(1))
        let tile = TileID(x: 0, y: 0), node = MindSupport.id(3), drawing = Data("striche".utf8)
        let summary = TileSummary(bounds: frame(0, 0), strokeCount: 1)
        try store.saveTile(drawing, summary: summary, boardID: board.id, tile: tile)
        try store.saveMindNode(MindNode(id: node, parentID: board.id, text: "", modifiedAt: T.at(1)), boardID: board.id)
        try store.saveMindInk(drawing, nodeID: node, boardID: board.id)
        try store.saveTileText("alt", layout: nil, boardID: board.id, tile: tile)
        try store.saveMindInkText("alt", nodeID: node, boardID: board.id)
        let units = [RecognitionUnit.tile(board: board.id, tile: tile), .node(board: board.id, node: node)]
        #expect(try store.unitsToReread(of: board, with: strokes) == units)
        for unit in units {
            #expect(try store.saveRecognition(outcome(drawing, engine: strokes), for: unit))
        }
        #expect(try store.unitsToReread(of: board, with: strokes).isEmpty)
        let readings = try store.boardSearchReadings(board.id)
        #expect(readings.count == 4)
        #expect(try NoteSearch.boardHit(for: ["vase"], in: board, texts: store.boardSearchTexts(board.id), readings: readings)?.snippet == "Brot und Käse")
        #expect(try store.boardMarks(for: ["vase"], boardID: board.id).map(\.frame) == [frame(200, 0)])
        #expect(try store.mindMatches(for: ["vase"], boardID: board.id) == [node])

        try store.saveTile(Data("neu".utf8), summary: summary, boardID: board.id, tile: tile)
        try store.saveMindInk(Data("neu".utf8), nodeID: node, boardID: board.id)
        #expect(units.allSatisfy { store.loadReadings($0) == nil })
        try store.saveRecognition(outcome(Data("neu".utf8), engine: strokes), for: units[1])
        try store.removeMindNode(node, boardID: board.id)
        #expect(store.loadReadings(units[1]) == nil)
    }
}
