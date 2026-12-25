//
//  ExtractTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.4, SW-51)
//
//  Zweck: Tests zum Herauslösen einer Seite im Editor und zum Kopieren
//  einer losen Notiz in ein Notizbuch: Hinweis mit „Rückgängig“, gezeigte
//  Seite, Bibliothek, Fehler, und ein zweites Gerät, auf dem das Notizbuch
//  währenddessen geöffnet ist. Die Schreibschritte prüft der Kern
//  (PageTransferTests).
//
//  Abhängigkeiten: Testing, PencilKit, SwiftUI, SchreibwerkKern, Schreibwerk.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
@testable import Schreibwerk

/// Tests zum Herauslösen einer Seite.
@Suite("Seite herauslösen im Editor", .serialized)
struct ExtractTests {
    /// Notizbuch mit drei Seiten, geöffnet im Editor, samt Bibliothek.
    ///
    /// - Returns: Bibliothek und Editor.
    private func opened() async throws -> (library: LibraryModel, model: NoteEditorModel) {
        let library = Support.library().model
        let note = try #require(await library.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", paper: .standard, folderID: nil))
        let model = NoteEditorModel(noteID: note.id, service: library.service, defaults: Support.defaults(), onNoteChange: { library.adopt($0) })
        model.onNoteRemoved = { library.forget($0) }
        await model.open()
        model.drawingChanged(EditorFixture.sketch)
        await model.addPage()
        await model.addPage()
        return (library, model)
    }

    @Test("Verschieben: Hinweis, neue Notiz in der Bibliothek, die gezeigte Seite bleibt; „Rückgängig“ stellt alles wieder her")
    func move() async throws {
        let (library, model) = try await opened()
        let pages = model.pageIDs
        #expect(model.pageIndex == 2)
        await model.extractPage(pages[0], isMove: true)
        #expect(model.pageIDs == Array(pages.dropFirst()) && model.currentPageID == pages[2] && model.pageIndex == 1)
        let record = try #require(model.extractNotice)
        #expect(record.note.title == "Heft – Seite 1" && library.snapshot.note(record.note.id)?.kind == .looseNote)
        #expect(library.snapshot.note(model.noteID)?.pageIDs.count == 2)
        let id = record.note.id, page = record.note.pageIDs[0]
        let data = try await model.service.perform { try $0.loadDrawing(noteID: id, pageID: page) }
        #expect(data != nil, "die Handschrift ist mitgekommen, auch die eben erst geschriebene")
        Support.render(ExtractNoticeBar(model: model), size: CGSize(width: 500, height: 120))

        await model.undoExtract()
        #expect(model.pageIDs == pages && model.currentPageID == pages[2] && model.extractNotice == nil)
        #expect(library.snapshot.note(id) == nil)
        await model.undoExtract()

        // Die gezeigte Seite herauslösen: Es erscheint die Nachbarseite.
        await model.extractPage(pages[2], isMove: true)
        #expect(model.currentPageID == pages[1] && model.pageCount == 2)
        await model.undoExtract()
        #expect(model.pageIDs == pages && model.currentPageID == pages[1])
        await model.extractPage(UUID(), isMove: true)
        #expect(model.extractNotice == nil)
        await model.close()
    }

    @Test("Kopieren: Das Notizbuch bleibt, wie es ist; wurde die Notiz inzwischen geändert, kommt sie beim Zurücknehmen in den Papierkorb")
    func copy() async throws {
        let (library, model) = try await opened()
        let pages = model.pageIDs
        await model.extractPage(pages[0], isMove: false)
        #expect(model.pageIDs == pages)
        let record = try #require(model.extractNotice)
        let id = record.note.id, page = record.note.pageIDs[0]
        try await model.service.perform { try $0.saveDrawing(Data("anders".utf8), noteID: id, pageID: page) }
        await model.undoExtract()
        #expect(library.snapshot.note(id)?.isTrashed == true && model.pageIDs == pages)
        await model.close()
    }

    @Test("Der Hinweis verschwindet von selbst; ein Fehler der Ablage wird gemeldet und ändert nichts")
    func noticeAndFailure() async throws {
        let (_, model) = try await opened()
        let usual = LibraryModel.appendNoticeDuration
        LibraryModel.appendNoticeDuration = .milliseconds(150)
        defer { LibraryModel.appendNoticeDuration = usual }
        await model.extractPage(model.pageIDs[0], isMove: false)
        #expect(model.extractNotice != nil)
        try await Task.sleep(for: .milliseconds(500))
        #expect(model.extractNotice == nil)

        await model.extractPage(model.pageIDs[0], isMove: true)
        let record = try #require(model.extractNotice)
        let id = record.note.id
        try await model.service.perform { try $0.deleteNote(id) }
        await model.undoExtract()
        #expect(model.errorMessage != nil, "die neue Notiz ist woanders gelöscht worden")
        #expect(model.extractNotice == record, "nach einem Fehlschlag bleibt der Hinweis für einen erneuten Versuch (SW-77)")
        try await Task.sleep(for: .milliseconds(500))
        #expect(model.extractNotice == nil, "und verschwindet wieder von selbst")
        model.errorMessage = nil
        // Die Beschreibung einer Seite lässt sich nicht lesen: gemeldet, und nichts ist geändert.
        let pages = model.pageIDs
        let gone = pages[0], book = model.noteID
        let file = await model.service.store.paths.pageItem(StoragePaths.pageFile, book, gone)
        let good = try Data(contentsOf: file)
        try Data("kaputt".utf8).write(to: file)
        await model.extractPage(gone, isMove: true)
        #expect(model.errorMessage != nil && model.extractNotice == nil && model.pageIDs == pages)
        try good.write(to: file)
        model.errorMessage = nil
        // Der Ordner der Seite fehlt: gemeldet, kein Hinweis. Die Seitenzahl wird hier nicht geprüft – einen fehlenden
        // Seitenordner wertet der Editor als „woanders gelöscht“ und nimmt die Seite von sich aus heraus, sobald sein
        // Beobachter es bemerkt; ob das vor oder nach dieser Stelle geschieht, steht nicht fest.
        try await model.service.perform { store in try store.files.remove(store.paths.page(book, gone)) }
        await model.extractPage(gone, isMove: true)
        #expect(model.errorMessage != nil && model.extractNotice == nil)
        await model.close()
    }

    @Test("„Rückgängig“ scheitert: Der Hinweis bleibt, der erneute Versuch gelingt; ein zweiter Tipp während des Versuchs löst nichts aus (SW-77)")
    func undoFailure() async throws {
        let (library, model) = try await opened()
        let pages = model.pageIDs
        await model.extractPage(pages[0], isMove: true)
        let record = try #require(model.extractNotice)
        // Die Beschreibung des Notizbuchs lässt sich gerade nicht lesen.
        let store = await model.service.store
        let file = store.paths.noteFile(model.noteID)
        let good = try Data(contentsOf: file)
        try Data("kaputt".utf8).write(to: file)
        await model.undoExtract()
        #expect(model.errorMessage != nil && model.extractNotice == record, "der Hinweis bleibt für einen erneuten Versuch")
        #expect(library.snapshot.note(record.note.id) != nil, "nichts ist zurückgenommen")
        model.errorMessage = nil
        try good.write(to: file)

        // Solange ein Versuch läuft, bleibt der Hinweis stehen, und ein zweiter Tipp löst nichts aus.
        let service = model.service
        let blocker = Task { try await service.perform { _ in Thread.sleep(forTimeInterval: 0.5) } }
        try await Task.sleep(for: .milliseconds(60))
        let first = Task { await model.undoExtract() }
        try await Task.sleep(for: .milliseconds(60))
        #expect(model.extractNotice == record)
        await model.undoExtract()
        #expect(model.extractNotice == record, "der zweite Tipp wartet nicht und nimmt nichts zurück")
        await first.value
        try await blocker.value
        #expect(model.extractNotice == nil && model.errorMessage == nil)
        #expect(model.pageIDs == pages && library.snapshot.note(record.note.id) == nil)
        await model.close()
    }

    @Test("Ein zweites Gerät hat das Notizbuch offen: Es folgt der neuen Seitenfolge und behält die gezeigte Seite")
    func secondDevice() async throws {
        let (library, model) = try await opened()
        await model.flush()
        let pages = model.pageIDs
        let root = await library.service.store.paths.root
        let ledger = PreviewLedger(directory: Support.emptyDirectory()), removals = RemovalLedger(directory: Support.emptyDirectory())
        let other = NoteEditorModel(
            noteID: model.noteID, service: LibraryService(store: LibraryStore(root: root, previewLedger: ledger, removalLedger: removals)),
            defaults: Support.defaults(), initialPageID: pages[1]
        )
        await other.open()
        #expect(other.currentPageID == pages[1])
        await model.extractPage(pages[0], isMove: true)
        await other.syncFromStorage()
        #expect(other.pageIDs == [pages[1], pages[2]] && other.currentPageID == pages[1] && other.externalNotice == nil)
        await model.undoExtract()
        await other.syncFromStorage()
        #expect(other.pageIDs == pages && other.currentPageID == pages[1])
        await other.close()
        await model.close()
    }

    @Test("Bibliothek: Kopieren in ein Notizbuch lässt die lose Notiz stehen")
    func appendCopy() async throws {
        let library = Support.library().model
        let book = try #require(await library.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", paper: .standard, folderID: nil))
        let loose = try #require(await library.createNote(kind: .looseNote, title: "Zettel", coverColorHex: "#378ADD", paper: .standard, folderID: nil))
        #expect(await library.append(loose.id, to: book.id, isMove: false))
        #expect(library.snapshot.note(loose.id)?.isTrashed == false && library.snapshot.note(book.id)?.pageIDs.count == 2)
        Support.render(AppendNoticeBar(model: library), size: CGSize(width: 500, height: 120))
        await library.undoAppend()
        #expect(library.snapshot.note(loose.id)?.isTrashed == false && library.snapshot.note(book.id)?.pageIDs.count == 1)
        Support.render(NotebookChooserSheet(model: library, note: loose, isMove: false), size: CGSize(width: 390, height: 600))
        await library.waitForIndexing()
    }
}
