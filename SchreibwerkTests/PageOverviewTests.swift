//
//  PageOverviewTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.4)
//
//  Zweck: Prüft die Seitenübersicht – Wahl der Form (Leiste oder Raster),
//  Spaltenzahl, Sichtbarkeit der Leiste neben der Seitenleiste der
//  Bibliothek, das Verschieben einer Seite an die Stelle einer anderen,
//  das Einfügen hinter einer beliebigen Seite, das Beenden der Auswahl
//  und das Zurücksetzen der Einstellung für Oberflächentests.
//
//  Abhängigkeiten: Testing, Foundation, PencilKit, SwiftUI,
//  SchreibwerkKern, Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
@testable import Schreibwerk

@Suite("Seitenübersicht")
struct PageOverviewTests {
    @Test("Form: Leiste nur auf dem iPad im Querformat bei voller Breite, sonst Raster")
    func layout() {
        let landscape = CGSize(width: 1366, height: 950)
        let portrait = CGSize(width: 1024, height: 1290)
        #expect(PageOverview.layout(isPad: true, size: landscape, isCompact: false) == .strip)
        #expect(PageOverview.layout(isPad: true, size: portrait, isCompact: false) == .grid)
        #expect(PageOverview.layout(isPad: true, size: CGSize(width: 500, height: 400), isCompact: true) == .grid)
        #expect(PageOverview.layout(isPad: false, size: CGSize(width: 874, height: 402), isCompact: false) == .grid)
        #expect(PageOverview.layout(isPad: true, size: .zero, isCompact: false) == .grid)
    }

    @Test("Raster: zwei Spalten bei schmaler, drei bei breiter Fläche")
    func columns() {
        #expect(PageOverview.columnCount(for: 390) == 2)
        #expect(PageOverview.columnCount(for: 519) == 2)
        #expect(PageOverview.columnCount(for: 520) == 3)
        #expect(PageOverview.columnCount(for: 1024) == 3)
    }

    @Test("Leiste ist nur zu sehen, wenn sie gewählt ist und die Seitenleiste der Bibliothek ausgeblendet ist")
    func stripVisibility() {
        #expect(NoteEditorView.isStripVisible(isChosen: true, layout: .strip, isSidebarHidden: true))
        #expect(!NoteEditorView.isStripVisible(isChosen: true, layout: .strip, isSidebarHidden: false))
        #expect(!NoteEditorView.isStripVisible(isChosen: true, layout: .grid, isSidebarHidden: true))
        #expect(!NoteEditorView.isStripVisible(isChosen: false, layout: .strip, isSidebarHidden: true))

        let sidebar = SidebarState()
        #expect(!sidebar.isHidden)
        sidebar.visibility = .all
        #expect(!sidebar.isHidden)
        sidebar.visibility = .doubleColumn
        #expect(!sidebar.isHidden)
        sidebar.hide()
        #expect(sidebar.isHidden && sidebar.visibility == .detailOnly)
        #expect(SidebarState.isHidden(.detailOnly))
        #expect(!SidebarState.isHidden(.automatic))
        #expect(!SidebarState.isHidden(.all) && !SidebarState.isHidden(.doubleColumn))
        let codes = [NavigationSplitViewVisibility.automatic, .all, .doubleColumn, .detailOnly].map { SidebarState.code(of: $0) }
        #expect(Set(codes).count == 4 && !codes.contains(Data()), "jede Sichtbarkeit hat ihre eigene gespeicherte Form")
        for _ in 0..<20 {
            #expect(SidebarState.code(of: .detailOnly) == codes[3] && SidebarState.code(of: .automatic) == codes[0])
        }
    }

    @Test("Gezogene Seite: nur Seiten dieser Notiz, nicht auf sich selbst")
    func droppedPage() {
        let a = UUID(), b = UUID(), c = UUID()
        #expect(PageOverview.droppedPage([DraggedPage(id: a)], on: b, in: [a, b]) == a)
        #expect(PageOverview.droppedPage([DraggedPage(id: a), DraggedPage(id: c)], on: b, in: [a, b, c]) == a)
        #expect(PageOverview.droppedPage([DraggedPage(id: a)], on: a, in: [a, b]) == nil)
        #expect(PageOverview.droppedPage([DraggedPage(id: c)], on: b, in: [a, b]) == nil)
        #expect(PageOverview.droppedPage([DraggedPage(id: a)], on: c, in: [a, b]) == nil)
        #expect(PageOverview.droppedPage([], on: b, in: [a, b]) == nil)
    }

    @Test("Gezogene Seite: Kennung als Text hin und zurück, anderer Text wird abgewiesen")
    func draggedPage() throws {
        let id = UUID()
        #expect(try DraggedPage(text: id.uuidString) == DraggedPage(id: id))
        #expect(throws: CocoaError.self) {
            try DraggedPage(text: "kein Text einer Seite")
        }
    }

    @Test("Verdecktes Blatt nimmt keine Eingabe an und ist für Bedienungshilfen unsichtbar")
    func coveredCanvas() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        let toolbox = ToolboxStore(defaults: fixture.defaults)
        let proxy = CanvasProxy()
        let covered = PageCanvas(model: fixture.model, toolbox: toolbox, proxy: proxy, isRulerOn: false, isReadOnly: false, isCovered: true)
        let window = Support.window(size: CGSize(width: 800, height: 1000))
        let host = UIHostingController(rootView: covered)
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(200))
        let view = try #require(proxy.view)
        #expect(!view.isUserInteractionEnabled && view.accessibilityElementsHidden)

        host.rootView = PageCanvas(model: fixture.model, toolbox: toolbox, proxy: proxy, isRulerOn: false, isReadOnly: false)
        host.view.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(200))
        #expect(view.isUserInteractionEnabled && !view.accessibilityElementsHidden)
        window.isHidden = true
        await fixture.model.close()
    }

    @Test("Seite an die Stelle einer anderen setzen; die gezeigte Seite bleibt die gezeigte")
    func moveOnto() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        await model.addPage()
        await model.addPage()
        await model.addPage()
        let original = model.pageIDs
        #expect(original.count == 4)
        #expect(model.pageIndex == 3)

        await model.movePage(original[3], onto: original[0])
        #expect(model.pageIDs == [original[3], original[0], original[1], original[2]])
        #expect(model.pageIndex == 0)
        #expect(model.currentPageID == original[3])
        #expect(try fixture.store.loadNote(fixture.note.id).pageIDs == model.pageIDs)

        await model.movePage(original[0], onto: original[2])
        #expect(model.pageIDs == [original[3], original[1], original[2], original[0]])
        #expect(model.currentPageID == original[3])

        await model.movePage(original[1], onto: original[2])
        #expect(model.pageIDs == [original[3], original[2], original[1], original[0]])

        let before = model.pageIDs
        await model.movePage(original[1], onto: original[1])
        await model.movePage(UUID(), onto: original[1])
        await model.movePage(original[1], onto: UUID())
        #expect(model.pageIDs == before)

        await model.movePage(original[0], by: -1)
        #expect(model.pageIDs == [original[3], original[2], original[0], original[1]])
        await model.movePage(original[1], by: 1)
        #expect(model.pageIDs == [original[3], original[2], original[0], original[1]])
        await model.close()
    }

    @Test("Neue Seite hinter einer beliebigen Seite; ohne Angabe hinter der gezeigten")
    func addAfter() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        await model.addPage()
        let first = model.pageIDs[0], second = model.pageIDs[1]
        #expect(model.pageIndex == 1)

        await model.addPage(after: first)
        #expect(model.pageCount == 3)
        #expect(model.pageIDs[0] == first && model.pageIDs[2] == second)
        #expect(model.pageIndex == 1)
        let inserted = model.pageIDs[1]

        await model.addPage()
        #expect(model.pageCount == 4)
        #expect(model.pageIDs[1] == inserted && model.pageIDs[3] == second)
        #expect(model.pageIndex == 2)

        await model.addPage(after: UUID())
        #expect(model.pageCount == 5)
        #expect(model.pageIndex == 4)
        #expect(try fixture.store.loadNote(fixture.note.id).pageIDs == model.pageIDs)
        await model.close()
    }

    @Test("Das Raster beendet Eingabe und Auswahl und schließt die Stiftpalette")
    func endSelection() {
        let proxy = CanvasProxy()
        proxy.isRingShown = true
        proxy.endSelection()
        #expect(!proxy.isRingShown)

        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        let window = Support.host(view)
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing())
        proxy.view = view
        view.insertText()
        #expect(view.elementsView.selectedID != nil)
        proxy.isRingShown = true
        proxy.endSelection()
        #expect(view.elementsView.selectedID == nil)
        #expect(!proxy.isRingShown)
        window.isHidden = true
    }

    @Test("Oberflächentests mit leerer Ablage beginnen ohne eingeblendete Leiste")
    func resetForUITests() {
        let defaults = Support.defaults()
        defaults.set(true, forKey: PageOverview.stripKey)
        _ = StorageLocationResolver.resolve(arguments: ["-UITestStorage", "keep"], defaults: defaults)
        #expect(defaults.bool(forKey: PageOverview.stripKey))
        _ = StorageLocationResolver.resolve(arguments: ["-UITestStorage", "fresh"], defaults: defaults)
        #expect(defaults.object(forKey: PageOverview.stripKey) == nil)
    }
}
