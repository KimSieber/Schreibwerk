//
//  EditorAdditionsTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.3)
//  Geändert: 17.12.2026 (v0.3.3: Platzrechnung der Stiftleiste, Menü „Mehr“, Stifte umordnen)
//
//  Zweck: Prüft die kleinen Erweiterungen des Editors aus Schritt 0.2.3 –
//  die zuletzt gezeigte Seite je Gerät (samt Aufräumen der Merker), die
//  Suche in der geöffneten Notiz (Zustand, Zählen, Wechsel über die
//  Seiten, Leiste), den gemeinsamen Farbspeicher für Stifte und
//  Textfelder (langer Druck ersetzt eine Farbe) und den Knopf der Lupe in
//  der Stiftleiste.
//
//  Abhängigkeiten: Testing, Foundation, SwiftUI, UIKit, SchreibwerkKern,
//  Schreibwerk.
//

import Foundation
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

@Suite("Zuletzt gezeigte Seite je Gerät")
struct PageMemoryModelTests {
    /// Notiz mit drei Seiten.
    ///
    /// - Parameter kind: Art der Notiz.
    /// - Returns: Testumgebung und die Kennungen der Seiten.
    private func sample(kind: NoteKind = .notebook) throws -> (fixture: EditorFixture, pages: [UUID]) {
        let fixture = try EditorFixture(kind: kind)
        _ = try fixture.store.addPage(to: fixture.note.id, at: nil, paper: nil, now: AssignmentSupport.at(1))
        let note = try fixture.store.addPage(to: fixture.note.id, at: nil, paper: nil, now: AssignmentSupport.at(2)).note
        return (fixture, note.pageIDs)
    }

    /// Öffnet die Notiz in einem neuen Editor mit denselben Einstellungen des Geräts.
    ///
    /// - Parameters:
    ///   - fixture: Testumgebung.
    ///   - target: Seite, die der Aufruf verlangt, oder `nil`.
    /// - Returns: geöffneter Editor.
    private func reopen(_ fixture: EditorFixture, target: UUID? = nil) async -> NoteEditorModel {
        let model = NoteEditorModel(
            noteID: fixture.note.id, service: LibraryService(store: fixture.store), defaults: fixture.defaults, initialPageID: target
        )
        await model.open()
        return model
    }

    @Test("Ohne Merker die letzte Seite; danach die zuletzt gezeigte; ein Aufruf mit Ziel geht vor")
    func remembered() async throws {
        let (fixture, pages) = try sample()
        let key = PageMemory.key(for: fixture.note.id)
        #expect(fixture.defaults.string(forKey: key) == nil)
        let first = await reopen(fixture)
        #expect(first.currentPageID == pages[2], "ohne gemerkte Seite erscheint die letzte")
        #expect(fixture.defaults.string(forKey: key) == RememberedPage.page(id: pages[2], index: 2).text)
        await first.goToPage(1)
        await first.close()

        let second = await reopen(fixture)
        #expect(second.currentPageID == pages[1])
        await second.close()

        let aimed = await reopen(fixture, target: pages[0])
        #expect(aimed.currentPageID == pages[0], "Suchtreffer und Einträge der Auftragsliste gehen vor")
        await aimed.close()
        let after = await reopen(fixture)
        #expect(after.currentPageID == pages[0], "auch die so gezeigte Seite wird gemerkt")
        await after.close()
    }

    @Test("Gibt es die gemerkte Seite nicht mehr, erscheint die nächstgelegene")
    func missingPage() async throws {
        let (fixture, pages) = try sample()
        let first = await reopen(fixture)
        await first.goToPage(1)
        await first.close()
        _ = try fixture.store.removePage(noteID: fixture.note.id, pageID: pages[1], now: AssignmentSupport.at(9))
        let second = await reopen(fixture)
        #expect(second.pageIDs == [pages[0], pages[2]])
        #expect(second.currentPageID == pages[2], "an der Stelle der gelöschten Seite steht jetzt die folgende")
        await second.close()

        // Merker im Format von Version 0.2 (nur die Kennung): Die Seite wird gefunden.
        fixture.defaults.set(pages[0].uuidString, forKey: PageMemory.key(for: fixture.note.id))
        let legacy = await reopen(fixture)
        #expect(legacy.currentPageID == pages[0])
        await legacy.close()
    }

    @Test("Die Auftragsliste wird gemerkt; in losen Notizen gilt sie nicht")
    func rememberedList() async throws {
        let (fixture, pages) = try sample()
        let task = Assignment(kind: .own, y: 90, createdAt: AssignmentSupport.at(3))
        try fixture.store.saveAssignment(task, noteID: fixture.note.id, pageID: pages[1])
        let first = await reopen(fixture)
        await first.showList()
        #expect(fixture.defaults.string(forKey: PageMemory.key(for: fixture.note.id)) == RememberedPage.list.text)
        await first.close()
        let second = await reopen(fixture)
        #expect(second.isListShown && second.listPage == 0)
        #expect(second.currentPageID == pages[0], "unter der Liste liegt die erste Seite")
        await second.goForward()
        #expect(!second.isListShown && second.currentPageID == pages[0])
        await second.showList()
        await second.close()
        // Ist der letzte Auftrag inzwischen fort, erscheint statt der gemerkten Liste Seite 1.
        try fixture.store.removeAssignment(task.id, noteID: fixture.note.id, pageID: pages[1])
        let third = await reopen(fixture)
        #expect(!third.hasList && !third.isListShown && third.currentPageID == pages[0])
        await third.close()

        let (loose, loosePages) = try sample(kind: .looseNote)
        loose.defaults.set(RememberedPage.list.text, forKey: PageMemory.key(for: loose.note.id))
        let model = await reopen(loose)
        #expect(!model.isListShown && model.currentPageID == loosePages[0])
        await model.close()
    }

    @Test("Verschieben und Löschen von Seiten halten den Merker aktuell")
    func keptCurrent() async throws {
        let (fixture, pages) = try sample()
        let key = PageMemory.key(for: fixture.note.id)
        let model = await reopen(fixture)
        await model.movePage(pages[2], onto: pages[0])
        #expect(model.pageIDs == [pages[2], pages[0], pages[1]])
        #expect(fixture.defaults.string(forKey: key) == RememberedPage.page(id: pages[2], index: 0).text)
        await model.deletePage(pages[2])
        #expect(fixture.defaults.string(forKey: key) == RememberedPage.page(id: pages[0], index: 0).text)
        await model.close()
    }

    @Test("Bibliothek: Merker gelöschter Notizen werden aufgeräumt, die vorhandener und der im Papierkorb bleiben")
    func cleanup() async throws {
        let root = Support.emptyDirectory()
        let defaults = Support.defaults()
        let model = LibraryModel(service: LibraryService(store: LibraryStore(root: root)), defaults: defaults)
        await model.reload()
        let kept = try #require(await model.createNote(kind: .notebook, title: "Bleibt", coverColorHex: "#378ADD", paper: .standard, folderID: nil))
        let trashed = try #require(await model.createNote(kind: .looseNote, title: "Papierkorb", coverColorHex: "#378ADD", paper: .standard, folderID: nil))
        await model.setTrashed(trashed.id, trashed: true)
        let gone = UUID()
        defaults.set(RememberedPage.list.text, forKey: PageMemory.key(for: kept.id))
        defaults.set(RememberedPage.list.text, forKey: PageMemory.key(for: trashed.id))
        defaults.set(RememberedPage.list.text, forKey: PageMemory.key(for: gone))
        defaults.set(true, forKey: "editor.pageStrip")
        await model.reload()
        #expect(defaults.string(forKey: PageMemory.key(for: kept.id)) != nil)
        #expect(defaults.string(forKey: PageMemory.key(for: trashed.id)) != nil, "im Papierkorb gibt es die Notiz noch")
        #expect(defaults.string(forKey: PageMemory.key(for: gone)) == nil)
        #expect(defaults.bool(forKey: "editor.pageStrip"), "andere Einstellungen bleiben")

        await model.deletePermanently(trashed.id)
        #expect(defaults.string(forKey: PageMemory.key(for: trashed.id)) == nil, "endgültig gelöscht: Der Merker geht sofort")
        #expect(defaults.string(forKey: PageMemory.key(for: kept.id)) != nil)
    }
}

@Suite("Suche in der geöffneten Notiz")
struct NoteSearchModelTests {
    /// Fundstelle mit Rahmen.
    private func mark(_ x: Double) -> SearchMark {
        SearchMark(frame: PageFrame(x: x, y: 10, width: 40, height: 20), origin: .handwriting)
    }

    /// Notizbuch mit drei Seiten: zwei Aufträge mit „Apfel“ auf Seite 1, keiner auf Seite 2, einer auf Seite 3.
    ///
    /// - Returns: Testumgebung und die Kennungen der Seiten.
    private func sample() throws -> (fixture: EditorFixture, pages: [UUID]) {
        let fixture = try EditorFixture()
        _ = try fixture.store.addPage(to: fixture.note.id, at: nil, paper: nil, now: AssignmentSupport.at(1))
        let pages = try fixture.store.addPage(to: fixture.note.id, at: nil, paper: nil, now: AssignmentSupport.at(2)).note.pageIDs
        let texts: [(Int, String, Double)] = [(0, "Apfel ernten", 100), (0, "Apfelsaft pressen", 300), (1, "Birnen holen", 100), (2, "Apfelkuchen backen", 200)]
        for (index, (page, note, y)) in texts.enumerated() {
            try fixture.store.saveAssignment(
                Assignment(kind: .own, y: y, createdAt: AssignmentSupport.at(Double(10 + index)), note: note), noteID: fixture.note.id, pageID: pages[page]
            )
        }
        return (fixture, pages)
    }

    /// Stellt für den Test die Zeichenfläche dar: Sie ordnet die Fundstellen der gezeigten Seite an und meldet sie.
    ///
    /// - Parameter model: Editor.
    private func present(_ model: NoteEditorModel) {
        model.search.show(model.search.layoutMarks)
    }

    @Test("Zustand: öffnen, Suchtext, Zählung, laufende Nummer, schließen")
    func state() {
        let search = SearchHighlight()
        #expect(!search.isOpen && !search.isActive && !search.allowsMarks && search.query.isEmpty)
        #expect(search.total == 0 && search.position == nil && !search.canStep)
        search.clear()
        #expect(search.displayVersion == 0, "nichts offen: Schließen ändert nichts")
        search.open()
        #expect(search.isOpen && !search.isActive)
        #expect(!search.setQuery("   "), "Leerzeichen sind kein Suchwort")
        #expect(search.query == "   ")
        search.setMatches([PageMatches(pageID: UUID(), count: 3)], isHit: true)
        #expect(search.pageMatches.isEmpty, "ohne Suchwort wird keine Zählung übernommen")

        #expect(search.setQuery("Apfel"))
        #expect(search.terms == ["apfel"] && search.scope == .note && search.isHit == nil && search.allowsMarks)
        #expect(!search.setQuery("apfel "), "dieselben Suchwörter: nichts zu zählen")
        let first = UUID(), second = UUID(), third = UUID()
        search.setMatches([PageMatches(pageID: first, count: 2), PageMatches(pageID: second, count: 0), PageMatches(pageID: third, count: 1)], isHit: true)
        #expect(search.total == 3 && search.position == nil && search.canStep)

        search.setInput(layoutMarks: [mark(10), mark(60)], elementRanges: [:], pageID: first)
        #expect(search.pageID == first)
        search.show([mark(10), mark(60)])
        #expect(search.position == 1 && search.total == 3)
        search.select(1)
        #expect(search.position == 2 && search.currentIndex == 1)
        search.select(5)
        #expect(search.currentIndex == 1, "eine Fundstelle, die es nicht gibt, wird nicht gewählt")
        // Erneutes Anordnen derselben Seite: Die gewählte Fundstelle bleibt die aktuelle.
        search.setInput(layoutMarks: [mark(10), mark(60)], elementRanges: [:], pageID: first)
        search.show([mark(10), mark(60)])
        #expect(search.currentIndex == 1)

        // Auf der Seite ist weniger markiert als gezählt: Die Zählung folgt dem, was zu sehen ist.
        search.setInput(layoutMarks: [mark(10)], elementRanges: [:], pageID: third)
        search.aim(at: SearchWalk.Stop(pageID: third, index: 4))
        search.show([mark(10)])
        #expect(search.currentIndex == 0, "die vorgemerkte Position wird auf die vorhandenen Fundstellen begrenzt")
        #expect(search.position == 3)
        search.setInput(layoutMarks: [], elementRanges: [:], pageID: first)
        search.show([])
        #expect(search.pageMatches.first?.count == 0 && search.total == 1)
        #expect(search.position == nil && search.canStep, "eine Fundstelle auf einer anderen Seite: Dorthin lässt sich wechseln")

        // Eine einzige Fundstelle auf der gezeigten Seite: kein Wechsel möglich.
        search.setInput(layoutMarks: [mark(10)], elementRanges: [:], pageID: third)
        search.show([mark(10)])
        #expect(search.total == 1 && !search.canStep)

        search.setMatches([], isHit: false)
        #expect(!search.allowsMarks && search.total == 1, "ohne Zählung gilt, was die Seite zeigt")
        let blur = search.blurVersion
        search.isEditing = true
        search.endEditing()
        #expect(search.blurVersion == blur + 1 && search.isOpen)
        search.clear()
        #expect(!search.isOpen && !search.isActive && !search.isEditing && search.query.isEmpty && search.pageMatches.isEmpty && search.isHit == nil)

        let brought = SearchHighlight(query: "  Zelle ")
        #expect(brought.isOpen && brought.query == "Zelle" && brought.scope == .library && brought.isHit == true)
        brought.show([mark(1), mark(2)])
        #expect(brought.total == 2 && brought.position == 1, "noch nicht gezählt: Es gilt die gezeigte Seite")
    }

    @Test("Suchen, zählen und über die Seiten hinweg im Kreis wechseln")
    func walk() async throws {
        let (fixture, pages) = try sample()
        let model = fixture.model
        await model.open()
        #expect(model.currentPageID == pages[2])
        await model.stepSearch(by: 1)
        await model.showFirstMatch()
        #expect(model.currentPageID == pages[2], "ohne Suchtext geschieht nichts")

        model.openSearch()
        model.openSearch()
        #expect(model.search.isOpen && !model.search.isActive)
        model.setSearchText("ap", delay: .seconds(30))
        model.setSearchText("apfel", delay: .zero)
        model.setSearchText("Apfel", delay: .seconds(30))
        await model.waitForSearch()
        #expect(model.search.pageMatches == [
            PageMatches(pageID: pages[0], count: 2), PageMatches(pageID: pages[1], count: 0), PageMatches(pageID: pages[2], count: 1),
        ])
        #expect(model.search.isHit == true && model.search.total == 3)
        #expect(model.search.layoutMarks.count == 1, "die Fundstelle der gezeigten Seite")
        present(model)
        #expect(model.search.position == 3)

        await model.stepSearch(by: 1)
        #expect(model.currentPageID == pages[0], "nach der letzten Fundstelle folgt die erste – auf Seite 1")
        present(model)
        #expect(model.search.position == 1)
        await model.stepSearch(by: 1)
        #expect(model.currentPageID == pages[0] && model.search.position == 2)
        await model.stepSearch(by: 1)
        #expect(model.currentPageID == pages[2], "über die Seite ohne Fundstelle hinweg")
        present(model)
        #expect(model.search.position == 3)
        await model.stepSearch(by: -1)
        present(model)
        #expect(model.currentPageID == pages[0] && model.search.position == 2, "rückwärts zur letzten Fundstelle der Seite davor")

        // Von der Seite ohne Fundstelle: Eingabetaste zeigt die nächste Fundstelle.
        await model.goToPage(1)
        present(model)
        #expect(model.search.position == nil && model.search.canStep)
        await model.showFirstMatch()
        #expect(model.currentPageID == pages[2])
        present(model)
        await model.showFirstMatch()
        #expect(model.currentPageID == pages[2], "die gezeigte Seite hat schon eine Fundstelle")

        // Von der Auftragsliste aus: vorwärts zur ersten, rückwärts zur letzten Fundstelle der Notiz.
        #expect(model.searchPosition != nil && model.canStepSearch)
        await model.showList()
        #expect(model.searchPosition == nil, "auf der Auftragsliste ist nichts markiert: nur die Zahl der Treffer")
        #expect(model.canStepSearch)
        await model.stepSearch(by: 1)
        #expect(!model.isListShown && model.currentPageID == pages[0])
        await model.showList()
        await model.stepSearch(by: -1)
        #expect(!model.isListShown && model.currentPageID == pages[2])
        await model.showList()
        await model.showFirstMatch()
        #expect(!model.isListShown && model.currentPageID == pages[2])

        model.closeSearch()
        #expect(!model.search.isOpen && !model.search.isActive && model.search.layoutMarks.isEmpty)
        await model.stepSearch(by: 1)
        #expect(model.currentPageID == pages[2])
        await model.close()
    }

    @Test("Alle Suchwörter müssen auf den Seiten stehen – sonst kein Treffer und keine Markierung")
    func rule() async throws {
        let (fixture, pages) = try sample()
        let model = fixture.model
        await model.open()
        await model.goToPage(0)
        model.openSearch()
        model.setSearchText("apfel kirsche", delay: .zero)
        await model.waitForSearch()
        #expect(model.search.isHit == false && model.search.total == 0)
        #expect(model.search.layoutMarks.isEmpty, "„Apfel“ steht auf der Seite, wird aber nicht markiert")
        #expect(SearchMarkBar.countText(position: model.search.position, total: model.search.total, isSearching: false, hasQuery: true) == "Keine Treffer")
        await model.stepSearch(by: 1)
        #expect(model.currentPageID == pages[0])

        model.setSearchText("apfel birnen", delay: .zero)
        await model.waitForSearch()
        #expect(model.search.isHit == true)
        #expect(model.search.pageMatches.map(\.count) == [2, 1, 1], "die Wörter stehen auf verschiedenen Seiten; markiert wird jedes Vorkommen")
        model.setSearchText("", delay: .zero)
        await model.waitForSearch()
        #expect(model.search.isOpen && !model.search.isActive && model.search.pageMatches.isEmpty)
        await model.countMatches()
        #expect(model.search.pageMatches.isEmpty)
        await model.close()
    }

    @Test("Aus der Suche der Bibliothek geöffnet: Der Titel zählt, gezählt wird über alle Seiten")
    func fromLibrary() async throws {
        let (fixture, pages) = try sample()
        let model = NoteEditorModel(
            noteID: fixture.note.id, service: LibraryService(store: fixture.store), defaults: fixture.defaults,
            initialPageID: pages[0], searchQuery: "zelle apfel"
        )
        await model.open()
        await model.waitForSearch()
        #expect(model.search.isOpen && model.search.scope == .library && model.search.isHit == true)
        #expect(model.search.pageMatches.map(\.count) == [2, 0, 1], "„Zelle“ steht nur im Titel; die Notiz bleibt Treffer")
        present(model)
        #expect(model.search.position == 1 && model.search.total == 3)
        // Im Suchfeld geändert: Jetzt gilt die Regel der Notiz.
        model.setSearchText("zelle apfel ", delay: .zero)
        #expect(model.search.scope == .library, "dieselben Suchwörter ändern nichts")
        model.setSearchText("zelle", delay: .zero)
        await model.waitForSearch()
        #expect(model.search.scope == .note && model.search.isHit == false)
        await model.close()
    }

    @Test("Vor der Zählung wechselt die Leiste innerhalb der gezeigten Seite")
    func beforeCount() async throws {
        let (fixture, _) = try sample()
        let model = fixture.model
        await model.open()
        model.openSearch()
        model.setSearchText("apfel", delay: .seconds(30))
        model.search.show([mark(10), mark(60), mark(110)])
        await model.stepSearch(by: 1)
        #expect(model.search.currentIndex == 1)
        await model.stepSearch(by: -1)
        await model.stepSearch(by: -1)
        #expect(model.search.currentIndex == 2)
        model.closeSearch()
        await model.close()
    }

    @Test("Zähler der Leiste")
    func countText() {
        #expect(SearchMarkBar.countText(position: 2, total: 5, isSearching: false, hasQuery: true) == "Treffer 2 von 5")
        #expect(SearchMarkBar.countText(position: nil, total: 5, isSearching: false, hasQuery: true) == "5 Treffer")
        #expect(SearchMarkBar.countText(position: nil, total: 0, isSearching: false, hasQuery: true) == "Keine Treffer")
        #expect(SearchMarkBar.countText(position: nil, total: 0, isSearching: true, hasQuery: true).isEmpty, "solange gezählt wird, steht nichts da")
        #expect(SearchMarkBar.countText(position: 1, total: 2, isSearching: true, hasQuery: true) == "Treffer 1 von 2")
        #expect(SearchMarkBar.countText(position: 1, total: 2, isSearching: false, hasQuery: false).isEmpty)
    }

    @Test("Ein Tipp auf die Seite schließt die Suche; wird im Suchfeld geschrieben, geht nur die Tastatur")
    func tap() async throws {
        let (fixture, _) = try sample()
        let model = fixture.model
        await model.open()
        let canvas = PageCanvas(model: model, toolbox: ToolboxStore(defaults: fixture.defaults), proxy: CanvasProxy(), isRulerOn: false, isReadOnly: false)
        let coordinator = canvas.makeCoordinator()
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        model.openSearch()
        model.setSearchText("apfel", delay: .zero)
        await model.waitForSearch()
        model.search.isEditing = true
        let blur = model.search.blurVersion
        coordinator.pageCanvasDidTap(view)
        #expect(model.search.isOpen && model.search.isActive && model.search.blurVersion == blur + 1)
        model.search.isEditing = false
        coordinator.pageCanvasDidTap(view)
        #expect(!model.search.isOpen && !model.search.isActive)
        await Support.renderAndWait(SearchMarkBar(model: model), size: CGSize(width: 390, height: 120))
        await model.close()
    }
}

@Suite("Gemeinsamer Farbspeicher und Stiftleiste")
struct PaletteViewTests {
    @Test("Eigene Farbe eines Textfelds bleibt erhalten und wird vor dem Farbspeicher gezeigt")
    func ownColor() {
        let palette = ["#111111", "#D85A30"]
        #expect(ElementBar.ownColor("#00FF00", in: palette) == "#00FF00")
        #expect(ElementBar.ownColor("#d85a30", in: palette) == nil, "Groß- und Kleinschreibung zählen nicht")
        #expect(ElementBar.ownColor(nil, in: palette) == nil)
        #expect(ElementBar.colorsWidth(count: 0) == 0)
        #expect(ElementBar.colorsWidth(count: 1) == 30)
        #expect(ElementBar.colorsWidth(count: 12) > ElementBar.colorsWidth(count: 6))
    }

    @Test("Farbauswahl: gemeldet wird die fertige Wahl, nicht das Ziehen über das Farbfeld")
    func chooser() {
        var picked: [String] = []
        let chooser = ColorChooser(colorHex: "#D85A30") { picked.append($0) }
        let coordinator = chooser.makeCoordinator()
        let picker = UIColorPickerViewController()
        coordinator.colorPickerViewController(picker, didSelect: .red, continuously: true)
        #expect(picked.isEmpty)
        coordinator.colorPickerViewController(picker, didSelect: UIColor(red: 0, green: 0, blue: 1, alpha: 1), continuously: false)
        #expect(picked == ["#0000FF"])
        #expect(PaletteSlot(index: 3).id == 3)
        #expect(ColorSpot.pressDuration >= 0.4)
    }

    @Test("Ansichten: Kreise des Farbspeichers, Leiste des Textfelds, Fenster des Stifts, Farbauswahl")
    func views() async {
        let toolbox = ToolboxStore(defaults: Support.defaults())
        let proxy = CanvasProxy()
        var chosen = 0, replaced = 0
        let spot = ColorSpot(hex: "#D85A30", size: 30, isSelected: true, identifier: "spot", choose: { chosen += 1 }, replace: { replaced += 1 })
        spot.choose?()
        spot.replace?()
        #expect(chosen == 1 && replaced == 1)
        Support.render(spot, size: CGSize(width: 80, height: 80))
        Support.render(ColorSpot(hex: "#111111", size: 24, isSelected: false, identifier: "plain"), size: CGSize(width: 80, height: 80))
        Support.render(
            ColorDots(colors: toolbox.state.colors, selected: "#111111", choose: { _ in }, replace: { _ in }), size: CGSize(width: 300, height: 200)
        )
        proxy.selectedElement = .text(frame: PageFrame(x: 0, y: 0, width: 100, height: 40), text: "A")
        proxy.selectedElement?.colorHex = "#00FF00"
        Support.render(ElementBar(proxy: proxy, toolbox: toolbox), size: CGSize(width: 390, height: 120))
        await Support.renderAndWait(ColorChooser(colorHex: "#D85A30") { _ in }, size: CGSize(width: 340, height: 620), milliseconds: 300)
        Support.render(PenEditor(toolbox: toolbox), size: CGSize(width: 340, height: 500))
    }

    @Test("Stiftleiste: Platzrechnung an einer Stelle; was nicht passt, steht im Menü „Mehr“")
    func toolbarLayout() {
        let all = PenToolbar.layout(penCount: 3, width: 1366, hasLens: true)
        #expect(all.visible == PenBarItem.allCases && all.overflow.isEmpty)
        let needed = ToolbarLayout.width(penCount: 3, items: PenBarItem.allCases, metrics: PenToolbar.metrics)
        #expect(PenToolbar.layout(penCount: 3, width: needed, hasLens: true).overflow.isEmpty)
        #expect(PenToolbar.layout(penCount: 3, width: needed - 1, hasLens: true).overflow == [.ring], "zuerst geht die Schnellauswahl")
        #expect(PenToolbar.metrics.gap == WerkSpacingProbe.xSmall)
        #expect(PenToolbar.metrics.button == PenToolbar.buttonSize)
        let split = PenToolbar.layout(penCount: 3, width: 330, hasLens: true)
        #expect(split.visible == [.lens, .eraser], "in schmaler geteilter Ansicht bleiben Lupe und Radierer")
        #expect(split.overflow == [.lasso, .elements, .shapes, .finger, .ruler, .ring])
        #expect(!PenToolbar.layout(penCount: 12, width: 375, hasLens: true).shows(.lens), "reicht es auch dafür nicht, geht zuletzt die Lupe")
        let full = PenToolbar.layout(penCount: ToolboxState.maximumPens, width: PenToolbar.maxWidth + 2 * WerkSpacingProbe.large, hasLens: true)
        #expect(full.overflow.isEmpty, "die Leiste darf so breit werden, wie sie mit allen Stiften braucht")
        #expect(PenToolbar.lensImage != "magnifyingglass", "anders als das Symbol der Suche")
        #expect(PenToolbar.testWidthLimit(["App", "-UITestToolbarWidth", "330"]) == 330)
        #expect(PenToolbar.testWidthLimit(["App", "-UITestToolbarWidth"]) == nil)
        #expect(PenToolbar.testWidthLimit(["App", "-UITestToolbarWidth", "breit"]) == nil)
        #expect(PenToolbar.testWidthLimit(["App"]) == nil)
        #expect(PenToolbar.widthLimit == nil, "ohne Startargument gilt die wirkliche Breite")

        let toolbox = ToolboxStore(defaults: Support.defaults())
        var toggled = 0
        let bar = PenToolbar(toolbox: toolbox, proxy: CanvasProxy(), isRulerOn: .constant(false), layout: all, isLensOn: true) { toggled += 1 }
        bar.toggleLens()
        #expect(toggled == 1)
        Support.render(bar, size: CGSize(width: 1100, height: 200))
        Support.render(
            PenToolbar(toolbox: toolbox, proxy: CanvasProxy(), isRulerOn: .constant(false), layout: split), size: CGSize(width: 375, height: 200)
        )
        Support.render(
            Menu("Mehr") {
                PenToolbarOverflow(
                    toolbox: toolbox, proxy: CanvasProxy(), isRulerOn: .constant(false),
                    items: PenBarItem.allCases, isLensOn: true, isLensDisabled: true
                )
            },
            size: CGSize(width: 300, height: 200)
        )
        PenToolbarOverflow(toolbox: toolbox, proxy: CanvasProxy(), isRulerOn: .constant(false), items: []).toggleLens()
    }

    @Test("Menü „Mehr“ wählt ein Werkzeug; ein zweites Mal gewählt, gilt wieder der Stift")
    func overflowChooser() {
        let toolbox = ToolboxStore(defaults: Support.defaults())
        let lasso = PenToolbarOverflow.chooser(.lasso, toolbox)
        lasso()
        #expect(toolbox.state.activeTool == .lasso)
        PenToolbarOverflow.chooser(.elements, toolbox)()
        #expect(toolbox.state.activeTool == .elements)
        lasso()
        #expect(toolbox.state.activeTool == .lasso)
        lasso()
        #expect(toolbox.state.activeTool == .pen)
    }

    @Test("SW-29: Tipp auf einen Stift wählt ihn, der nächste öffnet die Einstellungen; dieselbe Berührung zählt einmal")
    func penTap() {
        let toolbox = ToolboxStore(defaults: Support.defaults())
        while toolbox.state.pens.count < 2 {
            toolbox.update { $0.addPen(kind: .pencil) }
        }
        let ids = toolbox.state.pens.map(\.id)
        toolbox.update { $0.select(.eraser) }
        var isShown = false
        let shown = Binding(get: { isShown }, set: { isShown = $0 })
        let memory = PenTapMemory()
        let tap = PenTap(toolbox: toolbox, penID: ids[1], memory: memory, isEditorShown: shown)

        tap.perform()
        #expect(toolbox.state.activeTool == .pen)
        #expect(toolbox.state.selectedPenID == ids[1])
        tap.perform()
        #expect(!isShown, "dieselbe Berührung, von zwei Stellen gemeldet, öffnet die Einstellungen nicht")

        memory.lastTap = .distantPast
        tap.perform()
        #expect(isShown, "der nächste Tipp auf den gewählten Stift öffnet die Einstellungen")

        // Ein anderer Stift zählt sofort; ein Stift, den es nicht mehr gibt, ändert nichts.
        PenTap(toolbox: toolbox, penID: ids[0], memory: memory, isEditorShown: shown).perform()
        #expect(toolbox.state.selectedPenID == ids[0])
        PenTap(toolbox: toolbox, penID: UUID(), memory: memory, isEditorShown: shown).perform()
        #expect(toolbox.state.selectedPenID == ids[0])
    }

    @Test("SW-29: Stift wandert um ganze Plätze, nie über das Ende der Leiste hinaus")
    func penMove() {
        let defaults = Support.defaults()
        let toolbox = ToolboxStore(defaults: defaults)
        while toolbox.state.pens.count < 4 {
            toolbox.update { $0.addPen(kind: .pencil) }
        }
        let ids = toolbox.state.pens.map(\.id)
        let row = PenRow(button: 40, gap: 4, count: 4)
        #expect(row.slot(at: 0) == 0)
        #expect(row.slot(at: 41.9) == 0, "die Lücke teilen sich die Nachbarn")
        #expect(row.slot(at: 42) == 1)
        #expect(row.slot(at: 108) == 2)
        #expect(row.slot(at: -30) == 0, "vor der Reihe gilt ihr Anfang")
        #expect(row.slot(at: 900) == 3, "hinter der Reihe gilt ihr Ende")
        #expect(PenRow(button: 40, gap: 4, count: 0).slot(at: 50) == 0)
        #expect(row.center(of: 0) == 20)
        #expect(row.center(of: 2) == 108)
        #expect(row.grip(of: 30, at: 0) == 10)
        #expect(row.grip(of: 100, at: 0) == 20, "höchstens eine halbe Knopfbreite")
        #expect(row.grip(of: 0, at: 2) == -20)

        #expect(PenMove(toolbox: toolbox, penID: ids[0], step: 2).performCounting() == 2)
        #expect(toolbox.state.pens.map(\.id) == [ids[1], ids[2], ids[0], ids[3]])
        #expect(PenMove(toolbox: toolbox, penID: ids[0], step: 5).performCounting() == 1, "am Ende ist Schluss")
        #expect(PenMove(toolbox: toolbox, penID: ids[0], step: 1).performCounting() == 0)
        PenMove(toolbox: toolbox, penID: ids[3], step: -1).perform()
        #expect(toolbox.state.pens.map(\.id) == [ids[1], ids[3], ids[2], ids[0]])
        PenMove(toolbox: toolbox, penID: ids[1], step: -1).perform()
        #expect(toolbox.state.pens.map(\.id) == [ids[1], ids[3], ids[2], ids[0]], "ganz links geht es nicht weiter")
        #expect(PenMove(toolbox: toolbox, penID: UUID(), step: 1).performCounting() == 0)
        // Die Reihenfolge gilt je Gerät und übersteht den Neustart.
        #expect(ToolboxStore(defaults: defaults).state.pens.map(\.id) == toolbox.state.pens.map(\.id))
    }
}

/// Abstände des Erscheinungsbilds, die der Test der Stiftleiste braucht.
private enum WerkSpacingProbe {
    /// Abstand zwischen zwei Knöpfen der Stiftleiste.
    static let xSmall: CGFloat = 4
    /// Rand der Stiftleiste.
    static let large: CGFloat = 12
}
