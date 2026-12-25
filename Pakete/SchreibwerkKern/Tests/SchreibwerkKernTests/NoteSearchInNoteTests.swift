//
//  NoteSearchInNoteTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.3)
//
//  Zweck: Prüft die Suche in der geöffneten Notiz – Zahl der Fundstellen je
//  Seite (Handschrift und PDF-Text, Textfelder, Aufträge), die Regel „alle
//  Suchwörter müssen vorkommen“ und den Weg von Fundstelle zu Fundstelle
//  über die Seiten hinweg.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Suche in der geöffneten Notiz")
struct NoteSearchInNoteTests {
    /// Lage erkannter Wörter in einer Zeile.
    ///
    /// - Parameters:
    ///   - words: Wörter.
    ///   - drawing: Handschrift, zu der die Lage gehört.
    /// - Returns: Lage mit je einem Rahmen pro Wort.
    private func layout(_ words: [String], drawing: Data?) -> RecognizedLayout {
        RecognizedLayout(drawing: drawing, lines: [RecognizedLine(source: .handwriting, words: words.enumerated().map { index, word in
            RecognizedWord(text: word, frame: PageFrame(x: Double(index) * 60, y: 100, width: 50, height: 20))
        })])
    }

    /// Notiz mit drei Seiten: Handschrift auf Seite 1, Textfeld auf Seite 2, Auftrag auf Seite 3.
    ///
    /// - Parameter temp: Test-Ablage.
    /// - Returns: Notiz mit ihren Seiten.
    private func sample(in temp: TempStorage) throws -> NoteMetadata {
        let created = try temp.store.createNote(kind: .notebook, title: "Garten", coverColorHex: "#378ADD", now: T.at(1))
        _ = try temp.store.addPage(to: created.id, now: T.at(2))
        let note = try temp.store.addPage(to: created.id, now: T.at(3)).note
        let ids = note.pageIDs
        let ink = Data([1, 2, 3])
        try temp.store.saveDrawing(ink, noteID: note.id, pageID: ids[0])
        try temp.store.saveRecognition(
            text: "Apfel Birne Apfelbaum", layout: layout(["Apfel", "Birne", "Apfelbaum"], drawing: ink), noteID: note.id, pageID: ids[0]
        )
        var second = try temp.store.loadPage(noteID: note.id, pageID: ids[1])
        second.elements = [
            .text(frame: PageFrame(x: 10, y: 10, width: 200, height: 40), text: "Äpfel pflücken, Apfel wiegen"),
            .text(frame: PageFrame(x: 10, y: 80, width: 200, height: 40), text: "Birnen"),
        ]
        try temp.store.savePage(second, noteID: note.id)
        try temp.store.saveAssignment(
            Assignment(kind: .own, y: 120, createdAt: T.at(4), note: "Apfelkuchen backen"), noteID: note.id, pageID: ids[2]
        )
        try temp.store.saveAssignment(
            Assignment(kind: .delegation, y: 220, createdAt: T.at(5), note: "Zaun streichen", recipient: "Ole"), noteID: note.id, pageID: ids[2]
        )
        return note
    }

    @Test("Fundstellen je Seite: Wörter der Handschrift, Stellen in Textfeldern, Zeichen der Aufträge")
    func counts() throws {
        let temp = TempStorage()
        let note = try sample(in: temp)
        let ids = note.pageIDs
        let apple = try temp.store.searchCounts(for: NoteSearch.terms("apfel"), in: note)
        #expect(apple == [PageMatches(pageID: ids[0], count: 2), PageMatches(pageID: ids[1], count: 2), PageMatches(pageID: ids[2], count: 1)])
        let pear = try temp.store.searchCounts(for: NoteSearch.terms("BIRNE"), in: note)
        #expect(pear.map(\.count) == [1, 1, 0])
        #expect(try temp.store.searchCounts(for: NoteSearch.terms("ole"), in: note).map(\.count) == [0, 0, 1])
        #expect(try temp.store.searchCounts(for: [], in: note).map(\.count) == [0, 0, 0], "ohne Suchwort keine Fundstelle")
        #expect(try temp.store.searchCounts(for: NoteSearch.terms("garten"), in: note).map(\.count) == [0, 0, 0], "der Titel steht auf keiner Seite")
    }

    @Test("Alle Suchwörter müssen in der Notiz vorkommen, wie in der Bibliothek")
    func allTerms() throws {
        let temp = TempStorage()
        let note = try sample(in: temp)
        // „birne“ und „zaun“ stehen auf verschiedenen Seiten: Die Notiz ist Treffer, markiert wird jedes Vorkommen.
        #expect(try temp.store.searchCounts(for: NoteSearch.terms("birne zaun"), in: note).map(\.count) == [1, 1, 1])
        // „kirsche“ kommt nirgends vor: kein Treffer, auch nicht für „apfel“.
        #expect(try temp.store.searchCounts(for: NoteSearch.terms("apfel kirsche"), in: note).map(\.count) == [0, 0, 0])
        #expect(try temp.store.pagesContainAll(NoteSearch.terms("birne zaun"), in: note))
        #expect(try !temp.store.pagesContainAll(NoteSearch.terms("apfel kirsche"), in: note))
        #expect(try !temp.store.pagesContainAll([], in: note), "ohne Suchwort kein Treffer")
        // Aus der Bibliothek geöffnet („garten“ steht im Titel): gezählt wird, was auf den Seiten steht.
        #expect(try temp.store.searchCounts(for: NoteSearch.terms("garten apfel"), in: note, requiresAll: false).map(\.count) == [2, 2, 1])
        #expect(try temp.store.searchCounts(for: [], in: note, requiresAll: false).map(\.count) == [0, 0, 0])
    }

    @Test("Lage der Wörter zählt nur, wenn sie zur Handschrift der Seite gehört")
    func staleLayout() throws {
        let temp = TempStorage()
        let note = try sample(in: temp)
        let ids = note.pageIDs
        #expect(temp.store.pagesNeedingLayout(of: note) == [ids[1], ids[2]], "Seiten ohne abgelegte Lage")
        try temp.store.saveRecognition(text: "", layout: layout([], drawing: nil), noteID: note.id, pageID: ids[1])
        try temp.store.saveRecognition(text: "", layout: layout([], drawing: nil), noteID: note.id, pageID: ids[2])
        #expect(temp.store.pagesNeedingLayout(of: note).isEmpty)
        // Auf Seite 1 wird weitergeschrieben; die abgelegte Lage gehört zur alten Handschrift.
        try temp.store.saveDrawing(Data([9, 9, 9, 9]), noteID: note.id, pageID: ids[0])
        #expect(temp.store.pagesNeedingLayout(of: note) == [ids[0]])
        #expect(try temp.store.searchCounts(for: NoteSearch.terms("apfel"), in: note).map(\.count) == [0, 2, 1])
    }

    @Test("Von Fundstelle zu Fundstelle: über die Seiten hinweg und im Kreis")
    func walk() {
        let pages = [UUID(), UUID(), UUID(), UUID()]
        let matches = [
            PageMatches(pageID: pages[0], count: 2), PageMatches(pageID: pages[1], count: 0),
            PageMatches(pageID: pages[2], count: 3), PageMatches(pageID: pages[3], count: 1),
        ]
        #expect(SearchWalk.total(matches) == 6)
        #expect(SearchWalk.position(page: pages[0], index: 1, in: matches) == 2)
        #expect(SearchWalk.position(page: pages[2], index: 0, in: matches) == 3)
        #expect(SearchWalk.position(page: pages[3], index: 0, in: matches) == 6)
        #expect(SearchWalk.position(page: pages[1], index: 0, in: matches) == nil, "auf dieser Seite gibt es keine Fundstelle")
        #expect(SearchWalk.position(page: UUID(), index: 0, in: matches) == nil)

        // Innerhalb der Seite.
        #expect(SearchWalk.step(from: pages[0], index: 0, by: 1, in: matches) == SearchWalk.Stop(pageID: pages[0], index: 0 + 1))
        #expect(SearchWalk.step(from: pages[2], index: 2, by: -1, in: matches) == SearchWalk.Stop(pageID: pages[2], index: 1))
        // Über die Seite ohne Fundstellen hinweg.
        #expect(SearchWalk.step(from: pages[0], index: 1, by: 1, in: matches) == SearchWalk.Stop(pageID: pages[2], index: 0))
        #expect(SearchWalk.step(from: pages[2], index: 0, by: -1, in: matches) == SearchWalk.Stop(pageID: pages[0], index: 1))
        // Im Kreis.
        #expect(SearchWalk.step(from: pages[3], index: 0, by: 1, in: matches) == SearchWalk.Stop(pageID: pages[0], index: 0))
        #expect(SearchWalk.step(from: pages[0], index: 0, by: -1, in: matches) == SearchWalk.Stop(pageID: pages[3], index: 0))
        // Von einer Seite ohne Fundstellen: vorwärts zur nächsten, rückwärts zur vorigen Fundstelle.
        #expect(SearchWalk.step(from: pages[1], index: 0, by: 1, in: matches) == SearchWalk.Stop(pageID: pages[2], index: 0))
        #expect(SearchWalk.step(from: pages[1], index: 0, by: -1, in: matches) == SearchWalk.Stop(pageID: pages[0], index: 1))
        // Eine einzige Fundstelle: Sie bleibt stehen.
        let single = [PageMatches(pageID: pages[0], count: 1)]
        #expect(SearchWalk.step(from: pages[0], index: 0, by: 1, in: single) == SearchWalk.Stop(pageID: pages[0], index: 0))
        #expect(SearchWalk.step(from: pages[0], index: 0, by: 1, in: [PageMatches(pageID: pages[0], count: 0)]) == nil)
        #expect(SearchWalk.step(from: pages[0], index: 0, by: 1, in: []) == nil)
        // Erste Fundstelle ab einer Seite: auf ihr, sonst auf der nächsten mit Fundstellen, sonst von vorn.
        #expect(SearchWalk.first(from: pages[2], in: matches) == SearchWalk.Stop(pageID: pages[2], index: 0))
        #expect(SearchWalk.first(from: pages[1], in: matches) == SearchWalk.Stop(pageID: pages[2], index: 0))
        #expect(SearchWalk.first(from: pages[3], in: [matches[0], matches[1], PageMatches(pageID: pages[3], count: 0)]) == SearchWalk.Stop(pageID: pages[0], index: 0))
        #expect(SearchWalk.first(from: pages[0], in: [PageMatches(pageID: pages[0], count: 0)]) == nil)
    }
}
