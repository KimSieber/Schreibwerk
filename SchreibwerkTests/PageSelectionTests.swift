//
//  PageSelectionTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-66, SW-69)
//
//  Zweck: Tests zur Auswahl mehrerer Seiten im Editor – löschen, in ein
//  neues Notizbuch kopieren und verschieben, Hinweis mit „Rückgängig“,
//  nicht lesbare und nicht geladene Seiten – und zum Übergang beim
//  Blättern mit dem Finger.
//
//  Abhängigkeiten: Testing, PencilKit, SwiftUI, SchreibwerkKern, Schreibwerk.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
@testable import Schreibwerk

/// Tests zu mehreren Seiten und zum Übergang beim Blättern.
@Suite("Mehrere Seiten auswählen, weich blättern", .serialized)
struct PageSelectionTests {
    /// Notizbuch mit vier Seiten, geöffnet im Editor, samt Bibliothek; die erste trägt Handschrift.
    ///
    /// - Returns: Bibliothek und Editor.
    private func opened() async throws -> (library: LibraryModel, model: NoteEditorModel) {
        let library = Support.library().model
        let note = try #require(await library.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", paper: .standard, folderID: nil))
        let model = NoteEditorModel(noteID: note.id, service: library.service, defaults: Support.defaults(), timing: Support.timing(), onNoteChange: { library.adopt($0) })
        model.onNoteRemoved = { library.forget($0) }
        await model.open()
        model.drawingChanged(EditorFixture.sketch)
        for _ in 0..<3 {
            await model.addPage()
        }
        return (library, model)
    }

    @Test("Auswahl: beginnen, dazu- und abwählen, woanders Gelöschtes fällt heraus, beenden")
    func selection() {
        let selection = PageSelection(), first = UUID(), second = UUID()
        selection.begin(with: first)
        selection.toggle(second)
        #expect(selection.isActive && selection.pageIDs == [first, second])
        selection.toggle(first)
        selection.keep([first])
        #expect(selection.isActive && selection.pageIDs.isEmpty)
        selection.end()
        #expect(!selection.isActive)
        #expect(PageSelectionBar.deleteQuestion(count: 1) == "1 Seite löschen?" && PageSelectionBar.deleteQuestion(count: 3) == "3 Seiten löschen?")
        #expect(PageSelectionBar.countText(2) == "2 gewählt")
    }

    @Test("Löschen: Hinweis mit der Zahl, die gezeigte Seite bleibt; „Rückgängig“ bringt alles zurück, danach ist der Inhalt auf dem Gerät fort")
    func delete() async throws {
        let (_, model) = try await opened()
        let pages = model.pageIDs
        await model.goToPage(3)
        model.selection.begin(with: pages[1])
        model.selection.toggle(pages[0])
        Support.render(PageSelectionBar(model: model, isNarrow: true), size: CGSize(width: 200, height: 120))
        Support.render(PageSelectionBar(model: model, isNarrow: false), size: CGSize(width: 600, height: 60))
        await model.deletePages(Array(model.selection.pageIDs))
        #expect(model.pageIDs == [pages[2], pages[3]] && model.currentPageID == pages[3] && !model.selection.isActive)
        let record = try #require(model.removalNotice)
        #expect(record.pageIDs == [pages[0], pages[1]])
        Support.render(ExtractNoticeBar(model: model), size: CGSize(width: 500, height: 120))
        await model.undoRemoval()
        #expect(model.pageIDs == pages && model.currentPageID == pages[3] && model.removalNotice == nil)
        #expect(!FileManager.default.fileExists(atPath: record.directory.path))
        let id = model.noteID
        let ink = try await model.service.perform { try $0.loadDrawing(noteID: id, pageID: pages[0]) }
        #expect(ink != nil, "die Handschrift ist wieder da")
        await model.undoRemoval()

        // Alle Seiten: Es bleibt eine leere.
        await model.deletePages(pages)
        #expect(model.pageCount == 1 && !pages.contains(model.pageIDs[0]))
        // Ein zweites Löschen löst den Hinweis ab; der Inhalt des ersten ist damit fort.
        let first = try #require(model.removalNotice)
        await model.deletePages(model.pageIDs)
        #expect(model.removalNotice != first && !FileManager.default.fileExists(atPath: first.directory.path))
        await model.close()
        RemovedPages.cleanUp()
        #expect(!FileManager.default.fileExists(atPath: RemovedPages.root.path))
    }

    @Test("In ein neues Notizbuch kopieren und verschieben: Titel mit der Zahl, neues Notizbuch in der Bibliothek, „Rückgängig“")
    func extract() async throws {
        let (library, model) = try await opened()
        let pages = model.pageIDs
        await model.extractPages([pages[2], pages[0]], isMove: false)
        var record = try #require(model.extractNotice)
        #expect(record.note.title == "Heft – 2 Seiten" && library.snapshot.note(record.note.id)?.kind == .notebook && model.pageIDs == pages)
        Support.render(ExtractNoticeBar(model: model), size: CGSize(width: 500, height: 120))
        await model.undoExtract()
        #expect(library.snapshot.note(record.note.id) == nil)

        await model.extractPages([pages[1]], isMove: true)
        record = try #require(model.extractNotice)
        #expect(record.note.title == "Heft – 1 Seite" && model.pageIDs == [pages[0], pages[2], pages[3]])
        Support.render(ExtractNoticeBar(model: model), size: CGSize(width: 500, height: 120))
        await model.undoExtract()
        #expect(model.pageIDs == pages)
        await model.close()
    }

    @Test("Eine nicht lesbare Seite wird weder gelöscht noch verschoben; die Meldung sagt es, kopiert wird sie (SW-74)")
    func unreadable() async throws {
        let (_, model) = try await opened()
        let pages = model.pageIDs, id = model.noteID
        let paths = model.service.paths
        try Data(count: 4096).write(to: paths.pageItem(StoragePaths.drawingFile, id, pages[1]))
        try Data(count: 4096).write(to: paths.pageItem(StoragePaths.drawingFile, id, pages[2]))
        await model.deletePages([pages[1]])
        #expect(model.pageIDs == pages && model.removalNotice == nil && model.errorMessage?.hasPrefix("1 Seite bleibt") == true)
        model.errorMessage = nil
        await model.extractPages(Array(pages.prefix(3)), isMove: true)
        #expect(model.pageIDs == Array(pages.dropFirst()) && model.errorMessage?.hasPrefix("2 Seiten bleiben") == true)
        #expect(model.extractNotice?.note.title == "Heft – 1 Seite")
        await model.close()
    }

    @Test("Scheitert das Löschen oder das Zurücknehmen, ist nichts geändert, und der Hinweis bleibt für einen erneuten Versuch (SW-77)")
    func failures() async throws {
        let (_, model) = try await opened()
        let pages = model.pageIDs
        let file = model.service.paths.noteFile(model.noteID)
        let good = try Data(contentsOf: file)
        try Data("kaputt".utf8).write(to: file)
        await model.deletePages([pages[1]])
        #expect(model.errorMessage != nil && model.pageIDs == pages && model.removalNotice == nil)
        try good.write(to: file)
        model.errorMessage = nil
        await model.deletePages([pages[1]])
        let record = try #require(model.removalNotice)
        let now = try Data(contentsOf: file)
        try Data("kaputt".utf8).write(to: file)
        await model.undoRemoval()
        #expect(model.errorMessage != nil && model.removalNotice == record)
        try now.write(to: file)
        await model.undoRemoval()
        #expect(model.removalNotice == nil && model.pageIDs == pages)
        await model.close()
    }

    @Test("Übergang beim Blättern: Bild der alten Seite, Fahrt, Ende; ein aufsetzender Stift beendet ihn sofort")
    func transition() async throws {
        let window = Support.window(size: CGSize(width: 800, height: 1000))
        let host = UIView(frame: window.bounds)
        host.backgroundColor = .white
        window.addSubview(host)
        let transition = PageTurnTransition()
        let picture = UIGraphicsImageRenderer(size: CGSize(width: 10, height: 10)).image { _ in }
        transition.slide(to: picture, frame: host.bounds)
        #expect(transition.phase == .idle, "ohne Beginn keine Fahrt")
        // Von einer Ansicht, die noch nie gezeichnet wurde, gibt das System kein Bild: Dann wird ohne Übergang geblättert.
        transition.begin(.next, on: UIView(frame: host.bounds))
        #expect(transition.phase == .idle, "ohne Bild der alten Seite kein Übergang")
        // Ein Bild gibt es erst, wenn das Fenster sichtbar ist und einmal gezeichnet wurde.
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        for _ in 0..<150 where host.snapshotView(afterScreenUpdates: false) == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        for direction in [PageTurnDirection.next, .previous] {
            transition.begin(direction, on: host)
            #expect(transition.phase == .waiting && host.subviews.last?.isUserInteractionEnabled == true)
            transition.slide(to: picture, frame: host.bounds)
            #expect(transition.phase == .sliding && host.subviews.last?.isUserInteractionEnabled == false, "die Fläche nimmt Berührungen an")
            for _ in 0..<100 where transition.phase != .idle {
                try await Task.sleep(for: .milliseconds(20))
            }
            #expect(transition.phase == .idle && host.subviews.isEmpty)
        }
        transition.begin(.next, on: host)
        transition.slide(to: picture, frame: host.bounds)
        transition.end()
        #expect(transition.phase == .idle && host.subviews.isEmpty)
        // Das Bild der neuen Seite ist nie breiter als die Ansicht, auch bei vierfacher Vergrößerung.
        #expect(PageTurnTransition.imageWidth(sheetWidth: 700, viewWidth: 1024, scale: 2) == 1400)
        #expect(PageTurnTransition.imageWidth(sheetWidth: 4096, viewWidth: 1024, scale: 2) == 2048)
        #expect(PageTurnTransition.imageWidth(sheetWidth: 0, viewWidth: 1024, scale: 2) == 1)
    }
}
