//
//  PageMemoryTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.3)
//
//  Zweck: Prüft, welche Seite beim Öffnen einer Notiz erscheint – die
//  zuletzt gezeigte, die nächstgelegene, die letzte oder ein Ziel – und
//  das Aufräumen der Merker gelöschter Notizen.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Zuletzt gezeigte Seite")
struct PageMemoryTests {
    /// Fünf Seiten einer Notiz.
    private let pages = (0..<5).map { _ in UUID() }

    @Test("Merker lesen und schreiben, auch die ältere Schreibweise ohne Position")
    func text() {
        let id = UUID()
        #expect(RememberedPage.page(id: id, index: 3).text == id.uuidString + "|3")
        #expect(RememberedPage(text: id.uuidString + "|3") == .page(id: id, index: 3))
        #expect(RememberedPage(text: id.uuidString) == .page(id: id, index: nil), "Merker aus Version 0.2")
        #expect(RememberedPage.page(id: id, index: nil).text == id.uuidString)
        #expect(RememberedPage.list.text == "liste")
        #expect(RememberedPage(text: "liste") == .list)
        #expect(RememberedPage(text: "") == nil)
        #expect(RememberedPage(text: "kein Merker|2") == nil)
        #expect(RememberedPage(text: id.uuidString + "|x") == .page(id: id, index: nil))
        #expect(RememberedPage(text: id.uuidString + "|-4") == .page(id: id, index: nil))
    }

    @Test("Beim Öffnen: gemerkte Seite, sonst die nächstgelegene, ohne Merker die letzte")
    func start() {
        #expect(PageMemory.start(remembered: .page(id: pages[1], index: 1), target: nil, pages: pages, hasList: true) == .page(1))
        // Die Seite steht inzwischen an anderer Stelle: Es zählt die Kennung.
        #expect(PageMemory.start(remembered: .page(id: pages[3], index: 0), target: nil, pages: pages, hasList: true) == .page(3))
        // Die Seite gibt es nicht mehr: die Seite, die jetzt an ihrer Stelle steht.
        #expect(PageMemory.start(remembered: .page(id: UUID(), index: 2), target: nil, pages: pages, hasList: true) == .page(2))
        // Sie war die letzte: die jetzt letzte.
        #expect(PageMemory.start(remembered: .page(id: UUID(), index: 9), target: nil, pages: pages, hasList: true) == .page(4))
        // Merker aus Version 0.2 ohne Position, Seite fehlt: wie ohne Merker.
        #expect(PageMemory.start(remembered: .page(id: UUID(), index: nil), target: nil, pages: pages, hasList: true) == .page(4))
        #expect(PageMemory.start(remembered: nil, target: nil, pages: pages, hasList: true) == .page(4), "ohne Merker die letzte Seite")
        #expect(PageMemory.start(remembered: nil, target: nil, pages: [], hasList: false) == .page(0))
    }

    @Test("Auftragsliste: wird gemerkt, wenn die Notiz eine hat")
    func list() {
        #expect(PageMemory.start(remembered: .list, target: nil, pages: pages, hasList: true) == .list)
        #expect(PageMemory.start(remembered: .list, target: nil, pages: pages, hasList: false) == .page(0), "ist die Liste fort, erscheint Seite 1 (SW-53)")
    }

    @Test("Ein Aufruf mit Ziel geht vor")
    func target() {
        #expect(PageMemory.start(remembered: .page(id: pages[1], index: 1), target: pages[3], pages: pages, hasList: true) == .page(3))
        #expect(PageMemory.start(remembered: .list, target: pages[0], pages: pages, hasList: true) == .page(0))
        // Das Ziel gibt es nicht mehr: Es gilt der Merker.
        #expect(PageMemory.start(remembered: .page(id: pages[1], index: 1), target: UUID(), pages: pages, hasList: true) == .page(1))
    }

    @Test("Aufräumen: Merker von Notizen, die es nicht mehr gibt")
    func cleanup() {
        let kept = UUID(), gone = UUID()
        let keys = [
            PageMemory.key(for: kept), PageMemory.key(for: gone), "toolbox.state", PageMemory.keyPrefix + "kein-uuid", "editor.lastPageX",
        ]
        #expect(PageMemory.key(for: kept) == "editor.lastPage." + kept.uuidString, "derselbe Schlüssel wie in Version 0.2")
        #expect(PageMemory.staleKeys(keys, existing: [kept]) == [PageMemory.key(for: gone), PageMemory.keyPrefix + "kein-uuid"])
        #expect(PageMemory.staleKeys([], existing: [kept]).isEmpty)
    }
}
