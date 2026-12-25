//
//  NoteSearchTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Prüft die Volltextsuche und das Lesen der durchsuchbaren Texte.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Volltextsuche")
struct NoteSearchTests {
    /// Notiz für die Tests.
    private func note(_ title: String) -> NoteMetadata {
        NoteMetadata(kind: .notebook, title: title, coverColorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(0))
    }

    @Test("Vereinheitlichen und Zerlegen der Anfrage")
    func termsAndNormalize() {
        #expect(NoteSearch.normalize("Größe ÉCOLE") == "grosse ecole")
        #expect(NoteSearch.terms("  Zell  KERN\n") == ["zell", "kern"])
        #expect(NoteSearch.terms("   ").isEmpty)
    }

    @Test("Ausschnitt um die Fundstelle")
    func snippets() {
        #expect(NoteSearch.snippet(of: "Die Zelle", around: "zelle") == "Die Zelle")
        #expect(NoteSearch.snippet(of: "Die Zelle", around: "kern") == nil)
        let long = "Am Anfang steht eine lange Einleitung ohne Belang.\nDann kommt der Zellkern mit der DNA, und danach folgt noch viel mehr Text ohne Belang."
        let snippet = NoteSearch.snippet(of: long, around: "zellkern")
        #expect(snippet?.hasPrefix("… ") == true)
        #expect(snippet?.hasSuffix(" …") == true)
        #expect(snippet?.contains("Zellkern") == true)
        #expect(snippet?.contains("\n") == false)
        #expect(NoteSearch.snippet(of: "Größe zählt", around: "grosse") == "Größe zählt")
        #expect(NoteSearch.snippet(of: "Élan vital", around: "elan") == "Élan vital")
    }

    @Test("Alle Suchwörter müssen in Titel oder Seiten vorkommen")
    func hits() {
        let biology = note("Biologie")
        let p1 = UUID(), p2 = UUID()
        let pages = [PageText(pageID: p1, text: "Einleitung"), PageText(pageID: p2, text: "Der Zellkern enthält die DNA")]
        #expect(NoteSearch.hit(for: [], in: biology, pages: pages) == nil)
        #expect(NoteSearch.hit(for: ["chemie"], in: biology, pages: pages) == nil)
        #expect(NoteSearch.hit(for: ["bio"], in: biology, pages: pages) == SearchHit(noteID: biology.id, pageID: nil, pageNumber: nil, snippet: ""))
        let page = NoteSearch.hit(for: ["dna"], in: biology, pages: pages)
        #expect(page?.pageID == p2)
        #expect(page?.pageNumber == 2)
        #expect(page?.snippet == "Der Zellkern enthält die DNA")
        let mixed = NoteSearch.hit(for: ["bio", "einleitung"], in: biology, pages: pages)
        #expect(mixed?.pageID == p1)
        #expect(NoteSearch.hit(for: ["dna", "fehlt"], in: biology, pages: pages) == nil)
        #expect(NoteSearch.hit(for: ["zellkern", "einleitung"], in: biology, pages: pages)?.pageNumber == 2)
    }

    @Test("Durchsuchbare Texte: erkannter Text und Textfelder je Seite")
    func searchTexts() throws {
        let temp = TempStorage()
        var note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let first = note.pageIDs[0]
        let second = try temp.store.addPage(to: note.id, now: T.at(2))
        note = second.note
        try temp.store.saveRecognizedText("Handschrift", noteID: note.id, pageID: first)
        var page = try temp.store.loadPage(noteID: note.id, pageID: first)
        page.elements = [.text(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), text: "Getippt")]
        try temp.store.savePage(page, noteID: note.id)
        note.pageIDs.append(UUID())
        #expect(try temp.store.searchTexts(of: note) == [
            PageText(pageID: first, text: "Handschrift\nGetippt"),
            PageText(pageID: second.page.id, text: ""),
        ])
        #expect(try temp.store.pagesNeedingRecognition(of: note) == [first, second.page.id])
        try temp.store.saveRecognition(text: "Handschrift", layout: RecognizedLayout(drawing: nil, lines: []), noteID: note.id, pageID: first)
        #expect(try temp.store.pagesNeedingRecognition(of: note) == [second.page.id])
    }
}

@Suite("Fundstellen auf der Seite")
struct SearchMarkTests {
    /// Erkanntes Wort mit Rahmen.
    private func word(_ text: String, _ x: Double, _ y: Double, width: Double = 40, height: Double = 20) -> RecognizedWord {
        RecognizedWord(text: text, frame: PageFrame(x: x, y: y, width: width, height: height))
    }

    @Test("Prüfwert: gleich für gleiche Daten, 16 Ziffern, bekannte Werte")
    func digest() {
        #expect(RecognizedLayout.digest(Data()) == "cbf29ce484222325")
        #expect(RecognizedLayout.digest(Data("a".utf8)) == "af63dc4c8601ec8c")
        #expect(RecognizedLayout.digest(Data("Schreibwerk".utf8)) == RecognizedLayout.digest(Data("Schreibwerk".utf8)))
        #expect(RecognizedLayout.digest(Data("Schreibwerk".utf8)) != RecognizedLayout.digest(Data("Schreibwerl".utf8)))
        #expect(RecognizedLayout.digest(Data([0, 0, 0])).count == 16)
    }

    @Test("Rahmen gehören zu genau einer Handschrift")
    func matchesDrawing() {
        let drawing = Data("Striche".utf8)
        let layout = RecognizedLayout(drawing: drawing, lines: [])
        #expect(layout.drawingSize == 7)
        #expect(layout.matches(drawing: drawing))
        #expect(!layout.matches(drawing: Data("Strichf".utf8)))
        #expect(!layout.matches(drawing: Data("Striche!".utf8)))
        #expect(!layout.matches(drawing: nil))
        let empty = RecognizedLayout(drawing: nil, lines: [])
        #expect(empty.drawingSize == 0)
        #expect(empty.drawingDigest.isEmpty)
        #expect(empty.matches(drawing: nil))
        #expect(!empty.matches(drawing: drawing))
    }

    @Test("Fundstellen in erkannten Wörtern: ganzes Wort, ohne Groß-/Kleinschreibung und Akzente")
    func marksInLayout() {
        let layout = RecognizedLayout(drawing: nil, lines: [
            RecognizedLine(source: .handwriting, words: [word("Der", 10, 10), word("Zellkern", 60, 10, width: 90), word("enthält", 160, 10)]),
            RecognizedLine(source: .pdf, words: [word("ZELLE", 10, 50), word("Größe", 60, 50)]),
            RecognizedLine(source: RecognizedSource(rawValue: "später"), words: [word("Zellwand", 10, 90)]),
        ])
        #expect(NoteSearch.marks(for: [], in: layout).isEmpty)
        #expect(NoteSearch.marks(for: ["fehlt"], in: layout).isEmpty)
        #expect(NoteSearch.marks(for: ["zell"], in: layout) == [
            SearchMark(frame: PageFrame(x: 60, y: 10, width: 90, height: 20), origin: .handwriting),
            SearchMark(frame: PageFrame(x: 10, y: 50, width: 40, height: 20), origin: .pdf),
            SearchMark(frame: PageFrame(x: 10, y: 90, width: 40, height: 20), origin: .handwriting),
        ])
        #expect(NoteSearch.marks(for: ["grosse", "zellkern", "kern"], in: layout).map(\.frame.x) == [60, 60])
        #expect(NoteSearch.marks(for: ["enthalt"], in: layout).count == 1)
    }

    @Test("Fundstellen in getipptem Text: alle Vorkommen, Überlappungen zusammengefasst")
    func rangesInText() {
        let text = "Zelle, Zellkern und zelle. Élan"
        let found = NoteSearch.ranges(of: ["zell"], in: text).map { String(text[$0]) }
        #expect(found == ["Zell", "Zell", "zell"])
        #expect(NoteSearch.ranges(of: ["zellkern", "kern", "ell"], in: text).map { String(text[$0]) } == ["ell", "Zellkern", "ell"])
        #expect(NoteSearch.ranges(of: ["elan"], in: text).map { String(text[$0]) } == ["Élan"])
        #expect(NoteSearch.ranges(of: ["zell", "le"], in: "Zelle").map { String("Zelle"[$0]) } == ["Zelle"])
        #expect(NoteSearch.ranges(of: ["fehlt"], in: text).isEmpty)
        #expect(NoteSearch.ranges(of: [], in: text).isEmpty)
        #expect(NoteSearch.ranges(of: [""], in: text).isEmpty)
        #expect(NoteSearch.ranges(of: ["a"], in: "").isEmpty)
    }

    @Test("Lesereihenfolge: zeilenweise von oben nach unten, in der Zeile von links nach rechts")
    func order() {
        let marks = [
            SearchMark(frame: PageFrame(x: 200, y: 102, width: 40, height: 20), origin: .handwriting),
            SearchMark(frame: PageFrame(x: 10, y: 300, width: 40, height: 20), origin: .pdf),
            SearchMark(frame: PageFrame(x: 20, y: 108, width: 40, height: 20), origin: .handwriting),
            SearchMark(frame: PageFrame(x: 300, y: 20, width: 40, height: 20), origin: .element(UUID(uuidString: "00000000-0000-0000-0000-000000000001")!)),
            SearchMark(frame: PageFrame(x: 100, y: 96, width: 40, height: 20), origin: .handwriting),
        ]
        #expect(NoteSearch.ordered(marks).map(\.frame.x) == [300, 20, 100, 200, 10])
        #expect(NoteSearch.ordered([]).isEmpty)
    }

    @Test("Lage der Wörter schreiben und lesen; Löschen entfernt Text und Lage")
    func storage() throws {
        let temp = TempStorage()
        let note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let page = note.pageIDs[0]
        #expect(temp.store.loadRecognizedLayout(noteID: note.id, pageID: page) == nil)
        let layout = RecognizedLayout(drawing: Data("abc".utf8), lines: [
            RecognizedLine(source: .handwriting, words: [word("Hallo", 1.5, 2.5)]),
        ])
        try temp.store.saveRecognition(text: "Hallo", layout: layout, noteID: note.id, pageID: page)
        #expect(temp.store.loadRecognizedLayout(noteID: note.id, pageID: page) == layout)
        #expect(try temp.store.loadRecognizedText(noteID: note.id, pageID: page) == "Hallo")
        #expect(try temp.store.pagesNeedingRecognition(of: note).isEmpty)

        let file = temp.store.paths.pageItem(StoragePaths.layoutFile, note.id, page)
        try temp.writeRaw("kein JSON", to: file)
        #expect(temp.store.loadRecognizedLayout(noteID: note.id, pageID: page) == nil)
        try temp.writeRaw(#"{"drawingDigest":"","drawingSize":0,"lines":[{"source":"neu","words":[],"extra":1}],"zusatz":true}"#, to: file)
        let tolerant = temp.store.loadRecognizedLayout(noteID: note.id, pageID: page)
        #expect(tolerant?.lines.first?.source == RecognizedSource(rawValue: "neu"))

        try temp.store.removeRecognizedText(noteID: note.id, pageID: page)
        #expect(temp.store.loadRecognizedLayout(noteID: note.id, pageID: page) == nil)
        #expect(try temp.store.loadRecognizedText(noteID: note.id, pageID: page) == nil)
        #expect(try temp.store.pagesNeedingRecognition(of: note) == [page])
    }
}
