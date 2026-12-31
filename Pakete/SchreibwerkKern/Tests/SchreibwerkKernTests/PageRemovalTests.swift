//
//  PageRemovalTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-66)
//
//  Zweck: Tests zu mehreren Seiten in einem Zug: löschen, in ein neues
//  Notizbuch kopieren und verschieben, jeweils mit „Rückgängig“ –
//  Reihenfolge, Positionen, Anhänge, alle Seiten auf einmal, nicht
//  geladener Stand.
//
//  Abhängigkeiten: Testing, SchreibwerkKern, TestSupport, NoteAppendTests.
//

import Foundation
import Testing
@testable import SchreibwerkKern

/// Tests zu mehreren Seiten in einem Zug.
@Suite("Mehrere Seiten löschen, kopieren und verschieben")
struct PageRemovalTests {
    /// Hilfen und Beispieldokumente der Tests zum Hinzufügen.
    private let support = NoteAppendTests()

    /// Notizbuch mit fünf Seiten: Heftseite, Seite mit Handschrift, Bild, Text und Auftrag, PDF-Seite, zwei leere.
    ///
    /// - Parameter store: Ablage.
    /// - Returns: Notizbuch.
    private func notebook(in store: LibraryStore) throws -> NoteMetadata {
        let made = try support.sample(in: store)
        _ = try store.appendNote(made.loose.id, to: made.notebook.id, now: T.at(6))
        try store.deleteNote(made.loose.id)
        _ = try store.addPage(to: made.notebook.id, now: T.at(7))
        return try store.addPage(to: made.notebook.id, now: T.at(8)).note
    }

    /// Neuer Ordner auf dem Gerät.
    ///
    /// - Returns: Ordner; angelegt wird er erst beim Schreiben.
    private func directory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Entfernt-" + UUID().uuidString, isDirectory: true)
    }

    @Test("Löschen und zurücknehmen: gleiche Kennungen, gleiche Stellen, gleicher Inhalt samt Anhängen")
    func removesAndRestores() throws {
        let temp = TempStorage()
        let store = temp.store
        let book = try notebook(in: store)
        var before = support.files(of: store, book.id)
        let kept = directory()
        defer { try? FileManager.default.removeItem(at: kept) }
        // Reihenfolge der Auswahl ist ohne Belang.
        let removed = try store.removePages([book.pageIDs[3], book.pageIDs[1], book.pageIDs[2]], from: book.id, keepingIn: kept, now: T.at(10))
        #expect(removed.note.pageIDs == [book.pageIDs[0], book.pageIDs[4]])
        #expect(removed.record.pageIDs == Array(book.pageIDs[1...3]) && removed.record.positions == [1, 2, 3] && removed.record.replacementID == nil)
        #expect(!store.files.exists(store.paths.page(book.id, book.pageIDs[1])))
        #expect(support.files(of: store, book.id).keys.filter { $0.hasPrefix(StoragePaths.attachmentsDirectory) }.count == 1, "nur der Anhang der ersten Seite bleibt")

        let restored = try store.undoRemoval(removed.record, now: T.at(12))
        #expect(restored.pageIDs == book.pageIDs)
        var after = support.files(of: store, book.id)
        before[StoragePaths.noteFile] = nil
        after[StoragePaths.noteFile] = nil
        #expect(after == before)
    }

    @Test("Fehlt ein Anhang schon in der Ablage, lassen sich die Seiten trotzdem löschen und zurückholen")
    func missingAttachment() throws {
        let temp = TempStorage()
        let store = temp.store
        let book = try notebook(in: store)
        let pageID = try #require(try book.pageIDs.first { try !store.loadPage(noteID: book.id, pageID: $0).attachmentNames().isEmpty })
        for name in try store.loadPage(noteID: book.id, pageID: pageID).attachmentNames() {
            try store.files.remove(store.paths.attachment(name, book.id))
        }
        let kept = directory()
        defer { try? FileManager.default.removeItem(at: kept) }
        let removed = try store.removePages([pageID], from: book.id, keepingIn: kept, now: T.at(10))
        #expect(!removed.note.pageIDs.contains(pageID))
        #expect(try store.undoRemoval(removed.record, now: T.at(11)).pageIDs == book.pageIDs)
        #expect(try store.loadPage(noteID: book.id, pageID: pageID).id == pageID)
    }

    @Test("Alle Seiten auf einmal: Es bleibt eine leere; „Rückgängig“ ersetzt sie, solange sie leer ist")
    func allPages() throws {
        let temp = TempStorage()
        let store = temp.store
        let book = try notebook(in: store)
        let kept = directory()
        defer { try? FileManager.default.removeItem(at: kept) }
        let removed = try store.removePages(book.pageIDs, from: book.id, keepingIn: kept, now: T.at(10))
        let empty = try #require(removed.record.replacementID)
        #expect(removed.note.pageIDs == [empty])
        #expect(try store.undoRemoval(removed.record, now: T.at(11)).pageIDs == book.pageIDs)
        #expect(!store.files.exists(store.paths.page(book.id, empty)))

        let again = try store.removePages(book.pageIDs, from: book.id, keepingIn: directory(), now: T.at(12))
        let used = try #require(again.record.replacementID)
        try store.saveDrawing(Data("neu".utf8), noteID: book.id, pageID: used)
        #expect(try store.undoRemoval(again.record, now: T.at(13)).pageIDs == book.pageIDs + [used], "die beschriebene Seite bleibt")
    }

    @Test("Fremde, fehlende oder keine Seite: gemeldet, nichts geschrieben")
    func refuses() throws {
        let temp = TempStorage()
        let store = temp.store
        let book = try notebook(in: store)
        let before = support.files(of: store, book.id)
        #expect(throws: StorageError.self) { try store.removePages([], from: book.id, now: T.at(10)) }
        #expect(throws: StorageError.self) { try store.removePages([book.pageIDs[0], UUID()], from: book.id, keepingIn: directory(), now: T.at(10)) }
        #expect(throws: StorageError.self) {
            try store.extractPages([UUID()], from: book.id, as: .notebook, title: "A", isMove: true, now: T.at(10))
        }
        #expect(support.files(of: store, book.id) == before)
    }

    @Test("In ein neues Notizbuch kopieren und verschieben: Reihenfolge wie im Heft; „Rückgängig“ stellt alles wieder her", arguments: [true, false])
    func extractsMany(isMove: Bool) throws {
        let temp = TempStorage()
        let store = temp.store
        let book = try notebook(in: store)
        let chosen = [book.pageIDs[4], book.pageIDs[1], book.pageIDs[2]]
        let record = try store.extractPages(chosen, from: book.id, as: .notebook, title: "Heft – 3 Seiten", isMove: isMove, now: T.at(10))
        #expect(record.note.kind == .notebook && record.note.pageIDs.count == 3 && record.positions == [1, 2, 4])
        #expect(record.note.coverColorHex == book.coverColorHex && record.note.folderID == book.folderID)
        #expect(record.note.defaultPaper == PaperSettings(style: .squared, format: .a5Portrait), "Papier der ersten Seite")
        #expect(try store.loadDrawing(noteID: record.note.id, pageID: record.note.pageIDs[0]) == Data("Striche 1".utf8))
        #expect(try store.loadPage(noteID: record.note.id, pageID: record.note.pageIDs[1]).background != nil)
        let left = try store.loadNote(book.id)
        #expect(left.pageIDs == (isMove ? [book.pageIDs[0], book.pageIDs[3]] : book.pageIDs))
        let undone = try store.undoExtract(record, now: T.at(12))
        #expect(undone.notebook.pageIDs == book.pageIDs && !store.files.exists(store.paths.note(record.note.id)))
        #expect(try store.loadDrawing(noteID: book.id, pageID: book.pageIDs[1]) == Data("Striche 1".utf8))
    }

    @Test("Eine Seite des neuen Notizbuchs wurde dort gelöscht: „Rückgängig“ bringt die übrigen zurück")
    func partlyDeleted() throws {
        let temp = TempStorage()
        let store = temp.store
        let book = try notebook(in: store)
        let chosen = Array(book.pageIDs[1...2])
        let record = try store.extractPages(chosen, from: book.id, as: .notebook, title: "A", isMove: true, now: T.at(10))
        try store.removePage(noteID: record.note.id, pageID: record.note.pageIDs[1], now: T.at(11))
        let undone = try store.undoExtract(record, now: T.at(12))
        #expect(undone.notebook.pageIDs == [book.pageIDs[0], book.pageIDs[1], book.pageIDs[3], book.pageIDs[4]])

        // Sind alle Kopien fort, gibt es nichts zurückzuholen: gemeldet.
        let other = try store.extractPages([book.pageIDs[1]], from: book.id, as: .notebook, title: "B", isMove: true, now: T.at(13))
        try store.removePage(noteID: other.note.id, pageID: other.note.pageIDs[0], now: T.at(14))
        #expect(throws: StorageError.self) { try store.undoExtract(other, now: T.at(15)) }
    }
}
