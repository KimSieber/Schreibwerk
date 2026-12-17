//
//  LibraryModelTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Prüft Zustand und Aktionen der Bibliothek gegen eine echte
//  Ablage in einem leeren Testordner.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
@testable import Schreibwerk

@Suite("Bibliotheksmodell")
struct LibraryModelTests {
    @Test("Laden einer leeren Ablage")
    func reloadEmpty() async {
        let (model, root) = Support.library()
        #expect(model.section == .all)
        await model.reload()
        #expect(model.snapshot == LibrarySnapshot())
        #expect(model.errorMessage == nil)
        #expect(!model.isLoading)
        #expect(model.unreadableCount == 0)
        #expect(LibraryStore(root: root).isInitialized)
    }

    @Test("Notiz anlegen: Titel bereinigen, freien Standardtitel vergeben")
    func createNotes() async throws {
        let (model, root) = Support.library()
        await model.reload()
        let paper = PaperSettings(style: .squared, format: .a5Portrait)
        let first = await model.createNote(kind: .notebook, title: "  Biologie ", coverColorHex: "#1D9E75", paper: paper, folderID: nil)
        #expect(first?.title == "Biologie")
        #expect(first?.defaultPaper == paper)
        let second = await model.createNote(kind: .notebook, title: "", coverColorHex: "#1D9E75", paper: .standard, folderID: nil)
        let third = await model.createNote(kind: .notebook, title: " ", coverColorHex: "#1D9E75", paper: .standard, folderID: nil)
        let loose = await model.createNote(kind: .looseNote, title: "", coverColorHex: "#1D9E75", paper: .standard, folderID: nil)
        #expect(second?.title == "Notizbuch")
        #expect(third?.title == "Notizbuch 2")
        #expect(loose?.title == "Notiz")
        #expect(model.snapshot.notes.count == 4)
        #expect(try LibraryStore(root: root).loadLibrary().notes.count == 4)
    }

    @Test("Sichtbare Notizen folgen Bereich, Sortierung und Suche")
    func visibleNotes() async {
        let (model, _) = Support.library()
        await model.reload()
        let a = await model.createNote(kind: .notebook, title: "Zebra", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        let b = await model.createNote(kind: .looseNote, title: "Apfel", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        #expect(model.visibleNotes.map(\.title) == ["Apfel", "Zebra"])
        model.sortOrder = .title
        #expect(model.visibleNotes.map(\.title) == ["Apfel", "Zebra"])
        model.sortOrder = .createdNewest
        model.selectedSection = .notebooks
        #expect(model.visibleNotes.map(\.id) == [a?.id])
        model.selectedSection = nil
        #expect(model.section == .all)
        model.searchText = "apf"
        #expect(model.visibleNotes.map(\.id) == [b?.id])
        model.searchText = "zelle"
        #expect(model.visibleNotes.isEmpty)
        model.searchText = "   "
        #expect(model.visibleNotes.count == 2)
    }

    @Test("Bearbeiten, Bewegen, Duplizieren, Papierkorb, Löschen")
    func noteActions() async throws {
        let (model, root) = Support.library()
        await model.reload()
        let folder = await model.createFolder(name: "Studium", colorHex: "#7F77DD")
        let created = await model.createNote(kind: .notebook, title: "Alt", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        let note = try #require(created)
        let folderID = try #require(folder?.id)

        await model.updateNote(note.id, title: " Neu ", coverColorHex: "#E24B4A", paper: PaperSettings(style: .blank, format: .square), folderID: folderID)
        var current = try #require(model.snapshot.note(note.id))
        #expect(current.title == "Neu")
        #expect(current.coverColorHex == "#E24B4A")
        #expect(current.defaultPaper.style == .blank)
        #expect(current.folderID == folderID)
        await model.updateNote(note.id, title: "", coverColorHex: "#E24B4A", paper: .standard, folderID: folderID)
        #expect(model.snapshot.note(note.id)?.title == "Neu")

        await model.move(note.id, toFolder: nil)
        #expect(model.snapshot.note(note.id)?.folderID == nil)

        let copy = await model.duplicate(note.id)
        #expect(copy?.title == "Neu Kopie")
        let second = await model.duplicate(note.id)
        #expect(second?.title == "Neu Kopie 2")
        #expect(await model.duplicate(UUID()) == nil)

        await model.setTrashed(note.id, trashed: true)
        #expect(model.snapshot.count(in: .trash) == 1)
        await model.setTrashed(note.id, trashed: false)
        #expect(model.snapshot.count(in: .trash) == 0)

        await model.setTrashed(note.id, trashed: true)
        if let id = copy?.id {
            await model.setTrashed(id, trashed: true)
        }
        await model.emptyTrash()
        #expect(model.snapshot.notes.map(\.title) == ["Neu Kopie 2"])
        #expect(try LibraryStore(root: root).loadLibrary().notes.count == 1)

        current = try #require(model.snapshot.notes.first)
        var changed = current
        changed.title = "Übernommen"
        model.adopt(changed)
        #expect(model.snapshot.note(current.id)?.title == "Übernommen")
        #expect(model.errorMessage == nil)
    }

    @Test("Ordner anlegen, ändern, löschen")
    func folderActions() async throws {
        let (model, _) = Support.library()
        await model.reload()
        let first = await model.createFolder(name: "", colorHex: "#378ADD")
        let second = await model.createFolder(name: " ", colorHex: "#378ADD")
        #expect(first?.name == "Neuer Ordner")
        #expect(second?.name == "Neuer Ordner 2")
        let folderID = try #require(first?.id)
        await model.updateFolder(folderID, name: " Privat ", colorHex: "#D85A30")
        #expect(model.snapshot.folder(folderID)?.name == "Privat")
        #expect(model.snapshot.folder(folderID)?.colorHex == "#D85A30")
        await model.updateFolder(folderID, name: "", colorHex: "#D85A30")
        #expect(model.snapshot.folder(folderID)?.name == "Privat")
        await model.updateFolder(UUID(), name: "x", colorHex: "#D85A30")

        let note = await model.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", paper: .standard, folderID: folderID)
        model.selectedSection = .folder(folderID)
        #expect(model.visibleNotes.count == 1)
        await model.deleteFolder(folderID)
        #expect(model.snapshot.folder(folderID) == nil)
        #expect(model.section == .all)
        #expect(model.snapshot.note(note?.id ?? UUID())?.folderID == nil)
    }

    @Test("Fehlgeschlagene Aktionen melden sich und lassen den Stand unverändert")
    func failures() async {
        let (model, _) = Support.library()
        await model.reload()
        let before = model.snapshot
        await model.setTrashed(UUID(), trashed: true)
        #expect(model.errorMessage != nil)
        #expect(model.snapshot == before)
        model.errorMessage = nil
        await model.move(UUID(), toFolder: nil)
        await model.updateNote(UUID(), title: "x", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        #expect(model.errorMessage != nil)
        #expect(model.snapshot == before)
    }

    @Test("Neu laden übernimmt fremde Änderungen, zählt Unlesbares und verlässt gelöschte Ordner")
    func reloadPicksUpChanges() async throws {
        let (model, root) = Support.library()
        await model.reload()
        let folder = await model.createFolder(name: "F", colorHex: "#378ADD")
        let folderID = try #require(folder?.id)
        model.selectedSection = .folder(folderID)
        let store = LibraryStore(root: root)
        _ = try store.createNote(kind: .notebook, title: "Von außen", coverColorHex: "#378ADD", now: Date())
        try store.files.write(Data("{".utf8), to: store.paths.noteFile(UUID()))
        try store.files.remove(store.paths.folderFile(folderID))
        await model.reload()
        #expect(model.snapshot.notes.map(\.title) == ["Von außen"])
        #expect(model.unreadableCount == 1)
        #expect(model.section == .all)
    }

    @Test("Ablage aus neuerer Version wird gemeldet")
    func newerStorage() async throws {
        let (model, root) = Support.library()
        let store = LibraryStore(root: root)
        try store.files.write(Data("{\"formatVersion\":99,\"createdAt\":\"2026-01-01T00:00:00Z\"}".utf8), to: store.paths.marker)
        await model.reload()
        #expect(model.errorMessage == ErrorText.message(for: StorageError.newerFormat(99)))
    }

    @Test("Volltextsuche findet Titel, Textfelder und erkannten Text und nennt die Seite")
    func fullTextSearch() async throws {
        let (model, root) = Support.library()
        await model.reload()
        let created = await model.createNote(kind: .notebook, title: "Biologie", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        let other = await model.createNote(kind: .looseNote, title: "Einkauf", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        let note = try #require(created)
        let store = LibraryStore(root: root)
        let second = try store.addPage(to: note.id, now: Date())
        model.adopt(second.note)
        await model.waitForIndexing()
        try store.saveRecognizedText("Der Zellkern enthält die DNA", noteID: note.id, pageID: second.page.id)

        model.searchText = "zellkern"
        #expect(model.visibleNotes.isEmpty)
        await model.runSearch()
        #expect(model.visibleNotes.map(\.id) == [note.id])
        #expect(model.searchHits?[note.id]?.pageID == second.page.id)
        #expect(model.hitText(for: note.id)?.contains("Zellkern") == true)
        #expect(model.hitText(for: note.id)?.contains("2") == true)
        #expect(model.hitText(for: other?.id ?? UUID()) == nil)

        model.searchText = "einkauf"
        await model.runSearch()
        #expect(model.visibleNotes.map(\.title) == ["Einkauf"])
        #expect(model.hitText(for: other?.id ?? UUID()) == nil)

        model.searchText = ""
        await model.runSearch()
        #expect(model.searchHits == nil)
        #expect(model.visibleNotes.count == 2)
    }

    @Test("Texterkennung legt für jede Seite einen Text ab; geänderte Seiten werden neu erkannt")
    func indexing() async throws {
        let (model, root) = Support.library()
        await model.reload()
        let created = await model.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        let note = try #require(created)
        let store = LibraryStore(root: root)
        let pageID = try #require(note.pageIDs.first)
        model.startIndexing()
        await model.waitForIndexing()
        #expect(try store.loadRecognizedText(noteID: note.id, pageID: pageID) == "")
        #expect(try store.pagesNeedingRecognition(of: note).isEmpty)
        #expect(await SearchIndexer.indexMissingPages(of: note, service: model.service) == 0)
    }

    @Test("Laden führt die Konfliktkopie einer Handschrift strichweise zusammen")
    func reloadMergesDrawingConflict() async throws {
        let (model, root) = Support.library()
        await model.reload()
        let created = await model.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        let note = try #require(created)
        let pageID = try #require(note.pageIDs.first)
        let store = LibraryStore(root: root)
        let shared = Support.stroke([CGPoint(x: 30, y: 100), CGPoint(x: 220, y: 100)])
        let mine = Support.stroke([CGPoint(x: 30, y: 200), CGPoint(x: 220, y: 200)])
        let theirs = Support.stroke([CGPoint(x: 30, y: 300), CGPoint(x: 220, y: 300)])
        try store.saveDrawing(PKDrawing(strokes: [shared, mine]).dataRepresentation(), noteID: note.id, pageID: pageID)
        let copy = store.paths.page(note.id, pageID).appendingPathComponent("zeichnung (Konfliktkopie).data")
        try PKDrawing(strokes: [shared, theirs]).dataRepresentation().write(to: copy)

        await model.reload()
        #expect(!FileManager.default.fileExists(atPath: copy.path), "die Konfliktkopie ist aufgelöst")
        let merged = try PKDrawing(data: try #require(try store.loadDrawing(noteID: note.id, pageID: pageID)))
        let heights = merged.strokes.map { Int(($0.path.first?.location.y ?? 0).rounded()) }.sorted()
        #expect(heights == [100, 200, 300], "gemeinsame Striche einmal, eigene und fremde bleiben")
        #expect(model.errorMessage == nil)
    }

    @Test("Nach der Texterkennung wird eine laufende Suche wiederholt")
    func searchRefreshesAfterIndexing() async throws {
        let (model, _) = Support.library()
        await model.reload()
        await model.waitForIndexing()
        let created = await model.createNote(kind: .notebook, title: "Chemie", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        let note = try #require(created)
        model.searchText = "chemie"
        #expect(model.searchHits == nil)
        model.startIndexing()
        await model.waitForIndexing()
        #expect(model.searchHits?[note.id] != nil)
    }
}
