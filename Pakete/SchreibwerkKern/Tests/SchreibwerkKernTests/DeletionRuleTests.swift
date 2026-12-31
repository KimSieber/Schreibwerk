//
//  DeletionRuleTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-83)
//
//  Zweck: Tests zu den Regeln für Konflikte: Eine Löschung gilt, außer hier
//  wurde danach geändert; je Datei gilt die letzte Änderung; Handschrift
//  wird strichweise zusammengeführt; ein Übernehmen löscht nie, was nur
//  hier steht – je Regel ein Fall für Notiz und Fläche.
//
//  Abhängigkeiten: Testing, SchreibwerkKern, TestSupport.
//

import Foundation
import Testing
@testable import SchreibwerkKern

/// Tests zu den Regeln für Konflikte.
@Suite("Einfache Regeln für Konflikte")
struct DeletionRuleTests {
    @Test("Löschung: gilt ohne eigene spätere Änderung; bei gleicher Sekunde und bei unbekanntem Zeitpunkt bleibt das Eigene")
    func deletion() {
        #expect(DeletionRule.outcome(deletedAt: T.at(10), changedAt: nil) == .deleted)
        #expect(DeletionRule.outcome(deletedAt: nil, changedAt: nil) == .deleted)
        #expect(DeletionRule.outcome(deletedAt: T.at(10), changedAt: T.at(9)) == .deleted)
        #expect(DeletionRule.outcome(deletedAt: T.at(10.8), changedAt: T.at(10.2)) == .kept)
        #expect(DeletionRule.outcome(deletedAt: T.at(10), changedAt: T.at(11)) == .kept)
        #expect(DeletionRule.outcome(deletedAt: nil, changedAt: T.at(1)) == .kept)
    }

    /// Führt Zeichnungen für den Test zusammen: Es bleibt, was in einem der beiden Stände steht.
    ///
    /// - Parameter store: Ablage.
    /// - Returns: Auflöser für Konfliktkopien.
    private func resolver(_ store: LibraryStore) -> ConflictResolver {
        ConflictResolver(store: store) { first, second in first + Data("+".utf8) + second }
    }

    @Test("Je Datei gilt die letzte Änderung, Handschrift beider Seiten bleibt: Notiz")
    func note() throws {
        let temp = TempStorage()
        let store = temp.store
        try store.prepare(now: T.at(0))
        let note = try store.createNote(kind: .notebook, title: "Alt", coverColorHex: "#378ADD", now: T.at(1))
        try store.saveDrawing(Data("hier".utf8), noteID: note.id, pageID: note.pageIDs[0])
        var newer = note
        newer.title = "Neu"
        newer.modifiedAt = T.at(5)
        try StorageCoding.encode(newer).write(to: store.paths.note(note.id).appendingPathComponent("notiz (Konflikt).json"))
        try Data("dort".utf8).write(to: store.paths.page(note.id, note.pageIDs[0]).appendingPathComponent("zeichnung (Konflikt).data"))
        #expect(try resolver(store).resolveAll(now: T.at(9)).unresolved == 0)
        #expect(try store.loadNote(note.id).title == "Neu")
        #expect(try store.loadDrawing(noteID: note.id, pageID: note.pageIDs[0]) == Data("hier+dort".utf8))

        // Ein älterer Stand ändert nichts.
        var older = newer
        older.title = "Uralt"
        older.modifiedAt = T.at(2)
        try StorageCoding.encode(older).write(to: store.paths.note(note.id).appendingPathComponent("notiz (Konflikt).json"))
        _ = try resolver(store).resolveAll(now: T.at(10))
        #expect(try store.loadNote(note.id).title == "Neu")
    }

    @Test("Je Datei gilt die letzte Änderung, Handschrift beider Seiten bleibt: Fläche")
    func board() throws {
        let temp = TempStorage()
        let store = temp.store
        try store.prepare(now: T.at(0))
        let board = try store.createBoard(kind: .whiteboard, title: "Alt", coverColorHex: "#378ADD", background: .blank, folderID: nil, now: T.at(1))
        let tile = TileID(x: 0, y: 0)
        let summary = TileSummary(bounds: PageFrame(x: 0, y: 0, width: 10, height: 10), strokeCount: 1)
        try store.saveTile(Data("hier".utf8), summary: summary, boardID: board.id, tile: tile)
        var newer = board
        newer.title = "Neu"
        newer.modifiedAt = T.at(5)
        try StorageCoding.encode(newer).write(to: store.paths.board(board.id).appendingPathComponent("flaeche (Konflikt).json"))
        try Data("dort".utf8).write(to: store.paths.tile(board.id, tile).appendingPathComponent("zeichnung (Konflikt).data"))
        #expect(try resolver(store).resolveAll(now: T.at(9)).unresolved == 0)
        #expect(try store.loadNote(board.id).title == "Neu")
        #expect(try store.loadTileDrawing(boardID: board.id, tile: tile) == Data("hier+dort".utf8))
    }

    @Test("Seiten, die nur im älteren Stand stehen, gehen beim Übernehmen nicht verloren – solange es sie gibt")
    func pagesSurvive() throws {
        let temp = TempStorage()
        let store = temp.store
        try store.prepare(now: T.at(0))
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        let here = try store.addPage(to: note.id, now: T.at(2)).page
        // Das andere Gerät kannte die neue Seite noch nicht und hat danach umbenannt.
        var other = note
        other.title = "Umbenannt"
        other.modifiedAt = T.at(5)
        try StorageCoding.encode(other).write(to: store.paths.note(note.id).appendingPathComponent("notiz (Konflikt).json"))
        _ = try resolver(store).resolveAll(now: T.at(9))
        let merged = try store.loadNote(note.id)
        #expect(merged.title == "Umbenannt" && merged.pageIDs == [note.pageIDs[0], here.id])
    }

    @Test("Eine gelöschte Seite kommt über einen älteren Stand der Beschreibung nicht als leerer Verweis zurück")
    func deletedPagesStay() throws {
        let temp = TempStorage()
        let store = temp.store
        try store.prepare(now: T.at(0))
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        let second = try store.addPage(to: note.id, now: T.at(2))
        try store.removePage(noteID: note.id, pageID: second.page.id, now: T.at(5))
        try StorageCoding.encode(second.note).write(to: store.paths.note(note.id).appendingPathComponent("notiz (Konflikt).json"))
        _ = try resolver(store).resolveAll(now: T.at(9))
        #expect(try store.loadNote(note.id).pageIDs == note.pageIDs, "`notiz.json` nennt keine Seite, die es nicht gibt")
    }
}
