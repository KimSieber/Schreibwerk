//
//  ResumePointTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.2, SW-56)
//
//  Zweck: Tests zum Fortsetzen an derselben Stelle: Merker schreiben und
//  lesen, Zoom für eine andere Breite, Regel beim Start, gemerkter Bereich.
//
//  Abhängigkeiten: Testing, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

/// Tests zum Merker des geöffneten Dokuments.
@Suite("Fortsetzen an derselben Stelle")
struct ResumePointTests {
    @Test("Ein Merker übersteht Schreiben und Lesen; Unlesbares ergibt keinen")
    func roundTrip() throws {
        let page = UUID()
        let point = ResumePoint(
            documentID: UUID(), kind: .mindmap,
            viewport: SheetViewport(pageID: page, origin: CGPoint(x: -12.5, y: 340), zoom: 2.25, viewWidth: 1180),
            lens: ResumeLens(pageID: page, placement: LensPlacement(origin: CGPoint(x: 40, y: 80), leftMargin: 30, rightMargin: 500))
        )
        let data = try #require(point.data)
        #expect(ResumePoint(data: data) == point)
        let bare = ResumePoint(documentID: UUID(), kind: .notebook)
        #expect(bare.data.flatMap(ResumePoint.init(data:)) == bare)
        #expect(ResumePoint(data: Data("{}".utf8)) == nil)
        let unknown = Data("{\"documentID\":\"\(UUID().uuidString)\",\"kind\":\"spaeter\"}".utf8)
        #expect(ResumePoint(data: unknown) == nil, "eine unbekannte Art wird nicht geraten")
    }

    @Test("Der Zoom bleibt bei gleicher Breite und folgt einer anderen Breite")
    func zoom() {
        var viewport = SheetViewport(pageID: UUID(), origin: .zero, zoom: 2, viewWidth: 1000)
        #expect(viewport.zoom(forWidth: 1000.4) == 2)
        #expect(viewport.zoom(forWidth: 500) == 1)
        #expect(viewport.zoom(forWidth: 0) == nil)
        viewport.zoom = 0
        #expect(viewport.zoom(forWidth: 1000) == nil)
        viewport.zoom = .infinity
        #expect(viewport.zoom(forWidth: 1000) == nil)
    }

    @Test("Beim Start: vorhanden öffnen, Papierkorb und Gelöschtes verwerfen, Ungeladenes nicht für gelöscht halten")
    func rule() {
        let date = Date(timeIntervalSince1970: 1_780_000_000)
        var note = NoteMetadata(kind: .notebook, title: "A", coverColorHex: "#000000", createdAt: date, modifiedAt: date)
        var snapshot = LibrarySnapshot(notes: [note], folders: [])
        #expect(ResumeRule.outcome(for: note.id, in: snapshot, isComplete: true) == .open)
        #expect(ResumeRule.outcome(for: UUID(), in: snapshot, isComplete: true) == .discard)
        #expect(ResumeRule.outcome(for: UUID(), in: snapshot, isComplete: false) == .open)
        note.trashedAt = date
        snapshot = LibrarySnapshot(notes: [note], folders: [])
        #expect(ResumeRule.outcome(for: note.id, in: snapshot, isComplete: false) == .discard)
    }

    @Test("Der gewählte Bereich übersteht Schreiben und Lesen")
    func section() {
        let sections: [LibrarySection] = [.all, .notebooks, .looseNotes, .whiteboards, .mindmaps, .trash, .sketching, .folder(UUID())]
        for section in sections {
            #expect(LibrarySection(storageText: section.storageText) == section)
        }
        #expect(Set(sections.map(\.storageText)).count == sections.count)
        for text in ["", "folder|", "folder|x", "ordner|" + UUID().uuidString, "unbekannt"] {
            #expect(LibrarySection(storageText: text) == nil, "\(text)")
        }
    }
}
