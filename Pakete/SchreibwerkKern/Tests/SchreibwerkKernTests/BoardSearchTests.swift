//
//  BoardSearchTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//
//  Zweck: Prüft die Suche in Flächen – Texte aus Kacheln und Textfeldern,
//  Fundstelle für die Bibliothek, Lage der Fundstellen auf der Fläche.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, TestSupport.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Fläche: Suche")
struct BoardSearchTests {
    /// Lage eines erkannten Worts.
    private func word(_ text: String, _ x: Double, _ y: Double) -> RecognizedWord {
        RecognizedWord(text: text, frame: PageFrame(x: x, y: y, width: 80, height: 30))
    }

    /// Fläche mit zwei beschriebenen Kacheln und zwei Textfeldern.
    private func filledBoard(_ storage: TempStorage) throws -> (board: NoteMetadata, field: BoardElement) {
        let store = storage.store
        let board = try store.createBoard(title: "Planung Herbst", coverColorHex: "#333333", now: T.at(1))
        let first = TileID(x: 0, y: 0), second = TileID(x: 3, y: -2)
        let summary = TileSummary(bounds: PageFrame(x: 0, y: 0, width: 10, height: 10), strokeCount: 1)
        try store.saveTile(Data("a".utf8), summary: summary, boardID: board.id, tile: first)
        try store.saveTile(Data("b".utf8), summary: summary, boardID: board.id, tile: second)
        let near = RecognizedLayout(drawing: Data("a".utf8), lines: [
            RecognizedLine(source: .handwriting, words: [word("Gärtnerei", 300, 400), word("anrufen", 400, 400)]),
        ])
        let far = RecognizedLayout(drawing: Data("b".utf8), lines: [
            RecognizedLine(source: .handwriting, words: [word("Garten", 3200, -1900), word("planen", 3300, -1900)]),
        ])
        try store.saveTileText("Gärtnerei anrufen", layout: near, boardID: board.id, tile: first)
        try store.saveTileText("Garten planen", layout: far, boardID: board.id, tile: second)
        let field = BoardElement(element: .text(frame: PageFrame(x: -500, y: 100, width: 200, height: 40), text: "Gartenzaun streichen"), modifiedAt: T.at(2))
        let empty = BoardElement(element: .text(frame: PageFrame(x: 0, y: 900, width: 200, height: 40), text: ""), modifiedAt: T.at(3))
        let image = BoardElement(element: .image(frame: PageFrame(x: 0, y: 0, width: 50, height: 50), attachment: "garten.jpg"), modifiedAt: T.at(4))
        for element in [field, empty, image] {
            try store.saveBoardElement(element, boardID: board.id)
        }
        return (board, field)
    }

    @Test("Durchsuchbare Texte: erkannte Handschrift je Kachel und Textfelder")
    func texts() throws {
        let storage = TempStorage()
        let (board, _) = try filledBoard(storage)
        #expect(try storage.store.boardSearchTexts(board.id) == ["Garten planen", "Gärtnerei anrufen", "Gartenzaun streichen"])
        #expect(try storage.store.boardSearchTexts(UUID()).isEmpty)
    }

    @Test("Fundstelle für die Bibliothek: alle Suchwörter, auch im Titel; Ausschnitt ohne Seitenzahl")
    func hit() throws {
        let storage = TempStorage()
        let (board, _) = try filledBoard(storage)
        let texts = try storage.store.boardSearchTexts(board.id)
        let found = try #require(NoteSearch.boardHit(for: NoteSearch.terms("gartnerei"), in: board, texts: texts))
        #expect(found == SearchHit(noteID: board.id, pageID: nil, pageNumber: nil, snippet: "Gärtnerei anrufen"), "ohne Akzente gefunden")
        #expect(NoteSearch.boardHit(for: NoteSearch.terms("herbst zaun"), in: board, texts: texts)?.snippet == "Gartenzaun streichen", "ein Wort im Titel, eines im Textfeld")
        #expect(NoteSearch.boardHit(for: NoteSearch.terms("Planung"), in: board, texts: texts) == SearchHit(noteID: board.id, pageID: nil, pageNumber: nil, snippet: ""), "nur der Titel passt")
        #expect(NoteSearch.boardHit(for: NoteSearch.terms("garten winter"), in: board, texts: texts) == nil)
        #expect(NoteSearch.boardHit(for: [], in: board, texts: texts) == nil)
    }

    @Test("Fundstellen auf der Fläche: Wörter der Handschrift und Rahmen der Textfelder, in Lesereihenfolge")
    func marks() throws {
        let storage = TempStorage()
        let store = storage.store
        let (board, field) = try filledBoard(storage)
        let marks = try store.boardMarks(for: NoteSearch.terms("gart"), boardID: board.id)
        #expect(marks == [
            SearchMark(frame: PageFrame(x: 3200, y: -1900, width: 80, height: 30), origin: .handwriting),
            SearchMark(frame: PageFrame(x: -500, y: 100, width: 200, height: 40), origin: .element(field.id)),
            SearchMark(frame: PageFrame(x: 300, y: 400, width: 80, height: 30), origin: .handwriting),
        ], "von oben nach unten")
        #expect(try store.boardMarks(for: NoteSearch.terms("anrufen planen"), boardID: board.id).count == 2)
        #expect(try store.boardMarks(for: NoteSearch.terms("garten winter"), boardID: board.id).isEmpty, "nicht jedes Suchwort kommt vor")
        #expect(try store.boardMarks(for: [], boardID: board.id).isEmpty)
        #expect(try store.boardMarks(for: NoteSearch.terms("garten"), boardID: UUID()).isEmpty)

        // Ohne Lage der Wörter bleibt die Kachel durchsuchbar, markiert wird dort nichts.
        try store.saveTileText("Gärtnerei anrufen", layout: nil, boardID: board.id, tile: TileID(x: 0, y: 0))
        #expect(try store.boardMarks(for: NoteSearch.terms("anrufen"), boardID: board.id).isEmpty)
        #expect(try NoteSearch.boardHit(for: NoteSearch.terms("anrufen"), in: board, texts: store.boardSearchTexts(board.id)) != nil)
    }
}
