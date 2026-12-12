//
//  NoteSearchTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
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
        #expect(temp.store.searchTexts(of: note) == [
            PageText(pageID: first, text: "Handschrift\nGetippt"),
            PageText(pageID: second.page.id, text: ""),
        ])
        #expect(temp.store.pagesNeedingRecognition(of: note) == [second.page.id])
    }
}
