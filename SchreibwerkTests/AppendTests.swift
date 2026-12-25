//
//  AppendTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 19.12.2026 (v0.4.2)
//
//  Zweck: Prüft „Lose Notiz einem Notizbuch hinzufügen“ (SW-43) in der
//  App: Aktionen der Bibliothek (hinzufügen, zurücknehmen, Ziele der
//  Auswahl), den Hinweis mit „Rückgängig“ und sein Verschwinden, Fehler
//  und nicht geladenen Stand hinter der Nachbildung eines Dateianbieters,
//  ein Notizbuch, das auf einem zweiten Gerät geöffnet ist, sowie die
//  Bausteine der Oberfläche (Ziehen und Ablegen, Auswahl, Hinweis).
//
//  Abhängigkeiten: Testing, Foundation, SwiftUI, SchreibwerkKern,
//  Schreibwerk, Support, EditorModelTests (EditorFixture), SyncStateTests
//  (ProviderFixture).
//

import Foundation
import SchreibwerkKern
import SwiftUI
import Testing
@testable import Schreibwerk

@Suite("Lose Notiz einem Notizbuch hinzufügen", .serialized)
@MainActor
struct AppendTests {
    /// Bibliothek mit einem Notizbuch und einer losen Notiz.
    ///
    /// - Returns: Modell, Ordner der Ablage, Notizbuch und lose Notiz.
    private func library() async throws -> (model: LibraryModel, root: URL, notebook: NoteMetadata, loose: NoteMetadata) {
        let made = Support.library()
        await made.model.reload()
        let notebook = try #require(await made.model.createNote(
            kind: .notebook, title: "Heft", coverColorHex: "#1D9E75", paper: .standard, folderID: nil
        ))
        let loose = try #require(await made.model.createNote(
            kind: .looseNote, title: "Zettel", coverColorHex: "#378ADD", paper: PaperSettings(style: .dotted, format: .a5Portrait), folderID: nil
        ))
        return (made.model, made.root, notebook, loose)
    }

    @Test("Hinzufügen und Rückgängig: Seiten am Ende des Notizbuchs, Notiz im Papierkorb, Hinweis mit dem Titel – und alles wieder zurück")
    func appendAndUndo() async throws {
        let made = try await library()
        let model = made.model
        let board = try #require(await model.createNote(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", paper: .standard, folderID: nil))
        #expect(model.appendTargets(for: made.loose.id).map(\.title) == ["Heft"])
        #expect(model.appendTargets(for: made.notebook.id).isEmpty && model.appendTargets(for: UUID()).isEmpty)
        #expect(model.canAppend(made.loose.id, to: made.notebook.id))
        #expect(!model.canAppend(made.loose.id, to: board.id) && !model.canAppend(made.notebook.id, to: made.notebook.id))
        #expect(!model.canAppend(UUID(), to: made.notebook.id) && !model.canAppend(made.loose.id, to: UUID()))

        let done = await model.append(made.loose.id, to: made.notebook.id)
        #expect(done && model.errorMessage == nil)
        let notebook = try #require(model.snapshot.note(made.notebook.id))
        #expect(notebook.pageIDs.count == 2 && notebook.pageIDs.first == made.notebook.pageIDs.first)
        #expect(model.snapshot.note(made.loose.id)?.isTrashed == true)
        #expect(model.snapshot.notes(in: .all).map(\.title).sorted() == ["Heft", "Tafel"], "die lose Notiz steht nicht mehr in der Bibliothek")
        #expect(model.snapshot.notes(in: .trash).map(\.title) == ["Zettel"])
        let notice = try #require(model.appendNotice)
        #expect(notice.notebookTitle == "Heft" && notice.record.pageIDs == Array(notebook.pageIDs.dropFirst()))
        let notebookID = made.notebook.id, firstAppended = notice.record.pageIDs[0]
        let page = try await model.service.perform { try $0.loadPage(noteID: notebookID, pageID: firstAppended) }
        #expect(page.paper == PaperSettings(style: .dotted, format: .a5Portrait), "die Seite behält ihr Papier")
        #expect(model.appendTargets(for: made.loose.id).isEmpty, "aus dem Papierkorb lässt sich nichts hinzufügen")

        await model.undoAppend()
        #expect(model.appendNotice == nil && model.errorMessage == nil)
        #expect(model.snapshot.note(made.notebook.id)?.pageIDs == made.notebook.pageIDs)
        #expect(model.snapshot.note(made.loose.id)?.isTrashed == false)
        let stored = try await model.service.perform { try $0.loadLibrary() }
        #expect(stored.notes.first { $0.id == made.notebook.id }?.pageIDs == made.notebook.pageIDs)

        // Ohne Hinweis gibt es nichts zurückzunehmen.
        await model.undoAppend()
        #expect(model.snapshot.note(made.loose.id)?.isTrashed == false)
        try await Support.remove(made.root)
    }

    @Test("„Rückgängig“ scheitert: Der Hinweis bleibt, der erneute Versuch gelingt; ein zweiter Tipp während des Versuchs löst nichts aus (SW-77)")
    func undoFailure() async throws {
        let made = try await library()
        let model = made.model
        await model.append(made.loose.id, to: made.notebook.id)
        let notice = try #require(model.appendNotice)
        // Die Beschreibung des Notizbuchs lässt sich gerade nicht lesen.
        let file = StoragePaths(root: made.root).noteFile(made.notebook.id)
        let good = try Data(contentsOf: file)
        try Data("kaputt".utf8).write(to: file)
        await model.undoAppend()
        #expect(model.errorMessage != nil && model.appendNotice == notice, "der Hinweis bleibt für einen erneuten Versuch")
        #expect(model.snapshot.note(made.loose.id)?.isTrashed == true, "nichts ist zurückgenommen")
        model.errorMessage = nil
        try good.write(to: file)

        // Nach dem Fehlschlag verschwindet der Hinweis wieder von selbst – aber nicht, solange ein Versuch läuft.
        let usual = LibraryModel.appendNoticeDuration
        defer { LibraryModel.appendNoticeDuration = usual }
        LibraryModel.appendNoticeDuration = .milliseconds(200)
        try Data("kaputt".utf8).write(to: file)
        await model.undoAppend()
        #expect(model.appendNotice == notice)
        try good.write(to: file)
        model.errorMessage = nil
        let service = model.service
        let blocker = Task { try await service.perform { _ in Thread.sleep(forTimeInterval: 0.6) } }
        try await Task.sleep(for: .milliseconds(60))
        let first = Task { await model.undoAppend() }
        try await Task.sleep(for: .milliseconds(300))
        #expect(model.appendNotice == notice, "der laufende Versuch hält den Hinweis über seine Zeit hinaus")
        await model.undoAppend()
        #expect(model.appendNotice == notice, "der zweite Tipp wartet nicht und nimmt nichts zurück")
        await first.value
        try await blocker.value
        #expect(model.appendNotice == nil && model.errorMessage == nil)
        #expect(model.snapshot.note(made.notebook.id)?.pageIDs == made.notebook.pageIDs)
        #expect(model.snapshot.note(made.loose.id)?.isTrashed == false)
        try await Support.remove(made.root)
    }

    @Test("Der Hinweis verschwindet von selbst; ein neuer ersetzt den alten; Ausblenden beendet das Angebot")
    func notice() async throws {
        let made = try await library()
        let model = made.model
        let second = try #require(await model.createNote(kind: .looseNote, title: "Zweiter", coverColorHex: "#378ADD", paper: .standard, folderID: nil))
        let usual = LibraryModel.appendNoticeDuration
        defer { LibraryModel.appendNoticeDuration = usual }
        #expect(usual == .seconds(8))

        LibraryModel.appendNoticeDuration = .milliseconds(400)
        await model.append(made.loose.id, to: made.notebook.id)
        let first = try #require(model.appendNotice)
        try await Task.sleep(for: .milliseconds(250))
        await model.append(second.id, to: made.notebook.id)
        let replaced = try #require(model.appendNotice)
        #expect(replaced != first && replaced.record.sourceID == second.id)
        try await Task.sleep(for: .milliseconds(250))
        #expect(model.appendNotice == replaced, "die Zeit des ersten Hinweises beendet den zweiten nicht")
        try await Task.sleep(for: .milliseconds(450))
        #expect(model.appendNotice == nil, "der Hinweis verschwindet von selbst")
        #expect(model.snapshot.note(made.notebook.id)?.pageIDs.count == 3, "ohne „Rückgängig“ bleibt es beim Hinzufügen")

        // Ausblenden (ein Dokument wird geöffnet): „Rückgängig“ steht nicht mehr bereit.
        await model.setTrashed(second.id, trashed: false)
        LibraryModel.appendNoticeDuration = .seconds(30)
        await model.append(second.id, to: made.notebook.id)
        #expect(model.appendNotice != nil)
        model.dismissAppendNotice()
        #expect(model.appendNotice == nil)
        await model.undoAppend()
        #expect(model.snapshot.note(made.notebook.id)?.pageIDs.count == 4)

        // Startargument der Oberflächentests.
        #expect(LibraryModel.testNoticeDuration(["-UITestNoticeSeconds", "25"]) == .seconds(25))
        #expect(LibraryModel.testNoticeDuration(["-UITestNoticeSeconds"]) == nil)
        #expect(LibraryModel.testNoticeDuration(["-UITestNoticeSeconds", "lang"]) == nil)
        #expect(LibraryModel.testNoticeDuration([]) == nil)
        try await Support.remove(made.root)
    }

    @Test("Fehler: Was sich nicht hinzufügen oder zurücknehmen lässt, wird gemeldet und ändert nichts")
    func errors() async throws {
        let made = try await library()
        let model = made.model
        let failed = await model.append(made.notebook.id, to: made.notebook.id)
        #expect(!failed && model.errorMessage != nil && model.appendNotice == nil)
        model.errorMessage = nil
        let unknown = await model.append(UUID(), to: made.notebook.id)
        #expect(!unknown && model.errorMessage != nil)
        model.errorMessage = nil

        // Das Notizbuch verschwindet (anderes Gerät), bevor „Rückgängig“ getippt wird.
        await model.append(made.loose.id, to: made.notebook.id)
        try await model.service.perform { try $0.deleteNote(made.notebook.id) }
        await model.undoAppend()
        #expect(model.errorMessage != nil && model.appendNotice != nil, "nach einem Fehlschlag bleibt der Hinweis stehen (SW-77)")
        #expect(model.snapshot.note(made.loose.id)?.isTrashed == true, "ohne Notizbuch wird nichts zurückgenommen")
        try await Support.remove(made.root)
    }

    @Test("Hinter einem Dateianbieter: Nicht vollständig geladen – nichts wird geschrieben, die App sagt es; später gelingt es")
    func notLoaded() async throws {
        let fixture = try ProviderFixture()
        let time = Date(timeIntervalSince1970: 1_767_225_600)
        let notebook = try fixture.store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#1D9E75", now: time)
        let loose = try fixture.store.createNote(kind: .looseNote, title: "Zettel", coverColorHex: "#378ADD", now: time)
        try fixture.store.saveDrawing(Data("Striche".utf8), noteID: loose.id, pageID: loose.pageIDs[0])
        let model = LibraryModel(service: fixture.service, now: fixture.clock.next, defaults: fixture.defaults)
        await model.reload()
        #expect(model.snapshot.notes.count == 2)

        try fixture.makePlaceholder(fixture.store.paths.pageItem(StoragePaths.drawingFile, loose.id, loose.pageIDs[0]))
        fixture.double.downloadDelay = 5
        let failed = await model.append(loose.id, to: notebook.id)
        #expect(!failed && model.appendNotice == nil)
        #expect(model.errorMessage == ErrorText.message(for: StorageError.notLoaded("zeichnung.data")))
        #expect(try fixture.other.loadNote(notebook.id).pageIDs == notebook.pageIDs, "nichts ist geschrieben")
        #expect(try !fixture.other.loadNote(loose.id).isTrashed)
        #expect(model.snapshot.note(loose.id)?.isTrashed == false)

        model.errorMessage = nil
        fixture.double.downloadDelay = 0
        let done = await model.append(loose.id, to: notebook.id)
        #expect(done && model.errorMessage == nil)
        let stored = try fixture.other.loadNote(notebook.id)
        #expect(stored.pageIDs.count == 2)
        #expect(try fixture.other.loadDrawing(noteID: notebook.id, pageID: stored.pageIDs[1]) == Data("Striche".utf8))
        model.dismissAppendNotice()
    }

    @Test("Das Notizbuch ist auf einem zweiten Gerät geöffnet: Die angefügten Seiten erscheinen dort über den Abgleich – und verschwinden mit „Rückgängig“")
    func openOnSecondDevice() async throws {
        // „Zweites Gerät“: der Editor mit dem geöffneten Notizbuch; „dieses Gerät“: ein eigener Zugriff auf denselben Ordner.
        let fixture = try EditorFixture()
        let editor = fixture.model
        await editor.open()
        #expect(editor.pageIDs.count == 1)
        let here = LibraryStore(root: fixture.store.paths.root)
        let time = Date(timeIntervalSince1970: 1_767_225_700)
        let loose = try here.createNote(kind: .looseNote, title: "Zettel", coverColorHex: "#378ADD", now: time)
        try here.saveDrawing(Data("Striche".utf8), noteID: loose.id, pageID: loose.pageIDs[0])
        let second = try here.addPage(to: loose.id, now: time)

        let record = try here.appendNote(loose.id, to: fixture.note.id, now: time.addingTimeInterval(10))
        await editor.syncFromStorage()
        #expect(editor.pageIDs == fixture.note.pageIDs + record.pageIDs, "die Seiten stehen am Ende, in ihrer Reihenfolge")
        #expect(record.pageIDs.count == 2 && second.note.pageIDs.count == 2)
        await editor.goToPage(1)
        #expect(editor.currentPageID == record.pageIDs[0])

        // „Rückgängig“ auf diesem Gerät: Dort verschwinden die Seiten wieder; die gezeigte weicht aus.
        try here.undoAppend(record, now: time.addingTimeInterval(20))
        await editor.syncFromStorage()
        #expect(editor.pageIDs == fixture.note.pageIDs)
        #expect(editor.currentPageID == fixture.note.pageIDs[0])
        await editor.close()
    }

    @Test("Oberfläche: Ziehen und Ablegen, Auswahl des Notizbuchs und Hinweis zeichnen sich; die Regeln des Ablegens")
    func views() async throws {
        let made = try await library()
        let model = made.model
        let board = try #require(await model.createNote(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", paper: .standard, folderID: nil))

        // Hervorhebung des Notizbuchs unter der gezogenen Notiz.
        let other = UUID()
        #expect(NoteAppendDragging.target(isOver: true, notebookID: made.notebook.id, current: nil) == made.notebook.id)
        #expect(NoteAppendDragging.target(isOver: true, notebookID: made.notebook.id, current: other) == made.notebook.id)
        #expect(NoteAppendDragging.target(isOver: false, notebookID: made.notebook.id, current: made.notebook.id) == nil)
        #expect(NoteAppendDragging.target(isOver: false, notebookID: made.notebook.id, current: other) == other, "das Verlassen löscht nur die eigene Hervorhebung")

        // Karten: lose Notiz (ziehbar), Notizbuch (nimmt an, hervorgehoben), Whiteboard und Papierkorb (unverändert).
        for note in [made.loose, made.notebook, board] {
            Support.render(
                NoteCard(note: note, hit: nil, service: model.service)
                    .modifier(NoteAppendDragging(model: model, note: note, target: .constant(made.notebook.id))),
                size: CGSize(width: 200, height: 320)
            )
        }
        Support.render(NotebookChooserSheet(model: model, note: made.loose))
        Support.render(NotebookChooserSheet(model: model, note: made.notebook))
        Support.render(AppendNoticeBar(model: model), size: CGSize(width: 400, height: 120))

        // Übertragung beim Ziehen: nur die Kennung.
        let item = NoteDragItem(noteID: made.loose.id)
        let coded = try JSONDecoder().decode(NoteDragItem.self, from: try JSONEncoder().encode(item))
        #expect(coded.noteID == made.loose.id)
        #expect(LibrarySheet.addToNotebook(made.loose, isMove: true).id == "append-" + made.loose.id.uuidString)

        // Ablegen: Whiteboards und Unbekanntes nimmt das Notizbuch nicht an; die lose Notiz schon.
        let refused = NoteAppendDragging.drop([NoteDragItem(noteID: board.id), NoteDragItem(noteID: UUID())], on: made.notebook.id, model: model)
        #expect(!refused)
        #expect(!NoteAppendDragging.drop([item], on: board.id, model: model), "nur ein Notizbuch nimmt an")
        let accepted = NoteAppendDragging.drop([NoteDragItem(noteID: board.id), item], on: made.notebook.id, model: model)
        #expect(accepted)
        let deadline = Date().addingTimeInterval(5)
        while model.appendNotice == nil, Date() < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(model.appendNotice?.notebookTitle == "Heft")
        Support.render(AppendNoticeBar(model: model), size: CGSize(width: 400, height: 120))
        Support.render(NavigationStack { NoteGridView(model: model, sheet: .constant(nil)) { _ in } })
        let trashed = try #require(model.snapshot.note(made.loose.id))
        Support.render(
            NoteCard(note: trashed, hit: nil, service: model.service).modifier(NoteAppendDragging(model: model, note: trashed, target: .constant(nil))),
            size: CGSize(width: 200, height: 320)
        )
        model.dismissAppendNotice()
        try await Support.remove(made.root)
    }
}
