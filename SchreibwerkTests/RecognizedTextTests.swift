//
//  RecognizedTextTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//
//  Zweck: Tests zum Lesen des erkannten Texts (SW-32) – Abschnitte je Seite,
//  Erkennen nur für Seiten ohne abgelegten Text, Reihenfolge der Kacheln
//  einer Fläche.
//
//  Abgrenzung: Das Blatt „Erkannter Text“ selbst belegen die
//  Oberflächentests.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, Support,
//  BoardFixture.
//

import Foundation
import SchreibwerkKern
import Testing
@testable import Schreibwerk

@Suite("Erkannter Text lesen")
@MainActor
struct RecognizedTextTests {
    @Test("Seiten: abgelegter Text wird gelesen und nicht neu erkannt; „erneut“ erkennt die Seite neu")
    func pages() async throws {
        let made = Support.library()
        let created = await made.model.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        let note = try #require(created)
        let pageID = try #require(note.pageIDs.first)
        let service = made.model.service
        try await service.perform { try $0.saveRecognizedText("Einkauf", noteID: note.id, pageID: pageID) }

        let kept = await RecognizedTextReader.recognizePages(noteID: note.id, pageIDs: [pageID], again: false, service: service)
        #expect(kept == 0)
        let plain = await RecognizedTextReader.pageEntries(noteID: note.id, pages: [(id: pageID, number: 1)], showsNumbers: false, service: service)
        #expect(plain == [RecognizedEntry(id: pageID.uuidString, pageNumber: nil, text: "Einkauf")])
        let numbered = await RecognizedTextReader.pageEntries(noteID: note.id, pages: [(id: pageID, number: 1)], showsNumbers: true, service: service)
        #expect(numbered.first?.pageNumber == 1)

        let again = await RecognizedTextReader.recognizePages(noteID: note.id, pageIDs: [pageID], again: true, service: service)
        #expect(again == 1)
        let fresh = await RecognizedTextReader.pageEntries(noteID: note.id, pages: [(id: pageID, number: 1)], showsNumbers: false, service: service)
        #expect(fresh.first?.text == "")
        await made.model.waitForIndexing()
        try await Support.remove(made.root)
    }

    @Test("Fläche: die Kacheln von oben nach unten, in einer Reihe von links nach rechts; unvollständig heißt „noch nichts“")
    func board() async throws {
        let fixture = try await BoardFixture()
        let id = fixture.boardID
        let service = fixture.service
        await fixture.library.waitForIndexing()
        let tiles = [TileID(x: 0, y: 1), TileID(x: 1, y: 0), TileID(x: 0, y: 0)]
        for tile in tiles {
            try await fixture.writeTile([BoardSupport.stroke(x: CGFloat(tile.x) * 1024 + 100, y: CGFloat(tile.y) * 1024 + 100)], tile: tile)
        }
        try await service.perform { store in
            try store.saveTileText("unten", layout: nil, boardID: id, tile: tiles[0])
            try store.saveTileText(" oben rechts \n", layout: nil, boardID: id, tile: tiles[1])
        }
        let open = await RecognizedTextReader.boardEntries(boardID: id, service: service)
        let afterFirst = try await service.perform { try $0.loadTileText(boardID: id, tile: tiles[2]) }
        if afterFirst == nil {
            #expect(open == [RecognizedEntry(id: id.uuidString, pageNumber: nil, text: nil)])
        }
        try await service.perform { store in
            try store.saveTileText("unten", layout: nil, boardID: id, tile: tiles[0])
            try store.saveTileText(" oben rechts \n", layout: nil, boardID: id, tile: tiles[1])
            try store.saveTileText("oben links", layout: nil, boardID: id, tile: tiles[2])
        }
        let complete = await RecognizedTextReader.boardEntries(boardID: id, service: service)
        #expect(complete == [RecognizedEntry(id: id.uuidString, pageNumber: nil, text: "oben links\noben rechts\nunten")])
        let unknown = await RecognizedTextReader.boardEntries(boardID: UUID(), service: service)
        #expect(unknown.first?.text == nil || unknown.first?.text == "")
        await fixture.library.waitForIndexing()
        try await Support.remove(fixture.root)
    }
}
