//
//  PageTransferTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.4, SW-51)
//
//  Zweck: Tests zum Herauslösen einer Seite als eigene Notiz: Verschieben
//  und Kopieren mit allem Inhalt, neue Kennungen, gleichnamige Anhänge,
//  einzige Seite, Abbruch zwischen allen Schritten, nicht geladener Stand,
//  „Rückgängig“ – auch, wenn die neue Notiz inzwischen woanders geändert
//  wurde.
//
//  Abhängigkeiten: Testing, SchreibwerkKern, TestSupport, NoteAppendTests.
//

import Foundation
import Testing
@testable import SchreibwerkKern

/// Tests zum Herauslösen einer Seite.
@Suite("Seite als eigene Notiz herauslösen")
struct PageTransferTests {
    /// Hilfen und Beispieldokumente der Tests zum Hinzufügen.
    private let support = NoteAppendTests()

    /// Notizbuch mit drei Seiten; die zweite trägt Handschrift, Bild, Text, Auftrag, die dritte einen PDF-Hintergrund.
    ///
    /// - Parameter store: Ablage.
    /// - Returns: Notizbuch.
    private func notebook(in store: LibraryStore) throws -> NoteMetadata {
        let made = try support.sample(in: store)
        _ = try store.appendNote(made.loose.id, to: made.notebook.id, now: T.at(6))
        try store.deleteNote(made.loose.id)
        let folder = LibraryFolder(name: "Schule", colorHex: "#378ADD", createdAt: T.at(6), modifiedAt: T.at(6))
        try store.saveFolder(folder)
        return try store.updateNote(made.notebook.id, now: T.at(7)) { $0.folderID = folder.id }
    }

    /// Dateien eines Dokuments ohne seine Beschreibung.
    ///
    /// - Parameters:
    ///   - store: Ablage.
    ///   - id: Kennung.
    /// - Returns: Pfad → Inhalt.
    private func contents(_ store: LibraryStore, _ id: UUID) -> [String: Data] {
        var files = support.files(of: store, id)
        files[StoragePaths.noteFile] = nil
        return files
    }

    @Test("Verschieben und Kopieren: vollständiger Inhalt, neue Kennungen, Ordner und Farbe des Notizbuchs", arguments: [true, false])
    func extracts(isMove: Bool) throws {
        let temp = TempStorage()
        let store = temp.store
        let book = try notebook(in: store)
        let page = book.pageIDs[1]
        let assignment = try #require(try store.loadAssignments(noteID: book.id, pageID: page).first)
        let before = contents(store, book.id)

        let record = try store.extractPage(page, from: book.id, title: "Heft – Seite 2", isMove: isMove, now: T.at(10))
        let note = try store.loadNote(record.note.id)
        #expect(note == record.note && note.kind == .looseNote && note.title == "Heft – Seite 2")
        #expect(note.coverColorHex == book.coverColorHex && note.folderID == book.folderID && !note.isTrashed)
        #expect(note.pageIDs.count == 1 && note.pageIDs[0] != page)
        let copy = try store.loadPage(noteID: note.id, pageID: note.pageIDs[0])
        #expect(copy.paper == PaperSettings(style: .squared, format: .a5Portrait) && note.defaultPaper == copy.paper)
        #expect(copy.elements.count == 2 && copy.elements[1].text == "Einkauf")
        let picture = try #require(copy.elements[0].attachment)
        #expect(try store.loadAttachment(picture, noteID: note.id) == Data("Zettelbild".utf8))
        #expect(try store.loadDrawing(noteID: note.id, pageID: copy.id) == Data("Striche 1".utf8))
        #expect(try store.loadRecognizedText(noteID: note.id, pageID: copy.id) == "Milch Brot")
        #expect(try store.loadPreview(noteID: note.id, pageID: copy.id) == Data("JPEG".utf8))
        let copied = try store.loadAssignments(noteID: note.id, pageID: copy.id)
        #expect(copied.map(\.note) == ["Besorgen"] && copied[0].id != assignment.id)

        let after = try store.loadNote(book.id)
        #expect(after.pageIDs == (isMove ? [book.pageIDs[0], book.pageIDs[2]] : book.pageIDs))
        #expect(record.positions == [1] && record.isMove == isMove && record.replacementID == nil)
        if isMove {
            #expect(!store.files.exists(store.paths.page(book.id, page)))
        } else {
            #expect(contents(store, book.id) == before, "beim Kopieren bleibt das Notizbuch, wie es ist")
        }

        // „Rückgängig“: Die Seite steht wieder an ihrer Stelle, die neue Notiz ist fort.
        let undone = try store.undoExtract(record, now: T.at(12))
        #expect(undone.trashed == nil && undone.notebook.pageIDs == book.pageIDs)
        #expect(!store.files.exists(store.paths.note(note.id)))
        #expect(try store.loadDrawing(noteID: book.id, pageID: page) == Data("Striche 1".utf8))
        let restored = try store.loadPage(noteID: book.id, pageID: page)
        let name = try #require(restored.elements[0].attachment)
        #expect(try store.loadAttachment(name, noteID: book.id) == Data("Zettelbild".utf8))
        #expect(try store.loadAssignments(noteID: book.id, pageID: page).map(\.note) == ["Besorgen"])
        #expect(try store.loadAttachment("bild.jpg", noteID: book.id) == Data("Heftbild".utf8), "der gleichnamige Anhang des Notizbuchs bleibt")
    }

    @Test("Seite mit PDF-Hintergrund: Der Anhang geht mit, neue Seiten der Notiz bekommen das Papier des Notizbuchs")
    func pdfPage() throws {
        let temp = TempStorage()
        let store = temp.store
        let book = try notebook(in: store)
        let record = try store.extractPage(book.pageIDs[2], from: book.id, title: "PDF", isMove: false, now: T.at(10))
        let copy = try store.loadPage(noteID: record.note.id, pageID: record.note.pageIDs[0])
        let background = try #require(copy.background)
        #expect(background.pageIndex == 2 && record.note.defaultPaper == book.defaultPaper)
        #expect(try store.loadAttachment(background.attachment, noteID: record.note.id) == Data("PDF".utf8))
    }

    @Test("Die einzige Seite: Das Notizbuch bekommt eine leere; „Rückgängig“ ersetzt sie, solange sie leer ist")
    func onlyPage() throws {
        let temp = TempStorage()
        let store = temp.store
        try store.prepare(now: T.at(0))
        let book = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        try store.saveDrawing(Data("Striche".utf8), noteID: book.id, pageID: book.pageIDs[0])
        let record = try store.extractPage(book.pageIDs[0], from: book.id, title: "A", isMove: true, now: T.at(2))
        let left = try store.loadNote(book.id)
        #expect(left.pageIDs.count == 1 && left.pageIDs[0] == record.replacementID && left.pageIDs[0] != book.pageIDs[0])
        #expect(try store.undoExtract(record, now: T.at(3)).notebook.pageIDs == book.pageIDs)
        #expect(!store.files.exists(store.paths.page(book.id, left.pageIDs[0])))

        // Wurde in die leere Seite inzwischen geschrieben, bleibt sie.
        let again = try store.extractPage(book.pageIDs[0], from: book.id, title: "A", isMove: true, now: T.at(4))
        let replacement = try #require(again.replacementID)
        try store.saveDrawing(Data("neu".utf8), noteID: book.id, pageID: replacement)
        #expect(try store.undoExtract(again, now: T.at(5)).notebook.pageIDs == [book.pageIDs[0], replacement])
    }

    @Test("Wurde die neue Notiz inzwischen geändert, geht nichts verloren: Papierkorb statt Löschen, der neue Inhalt kommt mit zurück", arguments: [true, false])
    func changedElsewhere(isMove: Bool) throws {
        let temp = TempStorage()
        let store = temp.store
        let book = try notebook(in: store)
        let page = book.pageIDs[1]
        let record = try store.extractPage(page, from: book.id, title: "A", isMove: isMove, now: T.at(10))
        // Von selbst Erzeugtes ist keine Änderung …
        let new = record.note.pageIDs[0]
        try store.saveRecognizedText("Milch, Brot, Käse", noteID: record.note.id, pageID: new)
        // … eine neue Handschrift schon.
        try store.saveDrawing(Data("Striche 1 und mehr".utf8), noteID: record.note.id, pageID: new)
        let undone = try store.undoExtract(record, now: T.at(12))
        #expect(undone.trashed?.id == record.note.id && undone.trashed?.isTrashed == true)
        #expect(undone.notebook.pageIDs == book.pageIDs)
        let expected = isMove ? "Striche 1 und mehr" : "Striche 1"
        #expect(try store.loadDrawing(noteID: book.id, pageID: page) == Data(expected.utf8))
    }

    @Test("Hat jemand die neue Notiz gelöscht: nach dem Kopieren ist nichts zu tun, nach dem Verschieben meldet es der Vorgang")
    func deletedElsewhere() throws {
        let temp = TempStorage()
        let store = temp.store
        let book = try notebook(in: store)
        let copied = try store.extractPage(book.pageIDs[0], from: book.id, title: "A", isMove: false, now: T.at(10))
        try store.deleteNote(copied.note.id)
        #expect(try store.undoExtract(copied, now: T.at(11)).notebook.pageIDs == book.pageIDs)
        let moved = try store.extractPage(book.pageIDs[0], from: book.id, title: "A", isMove: true, now: T.at(12))
        try store.deleteNote(moved.note.id)
        #expect(throws: StorageError.self) { _ = try store.undoExtract(moved, now: T.at(13)) }
    }

    @Test("Abbruch zwischen allen Schritten: Die Seite ist danach genau einmal oder doppelt da, nie gar nicht, und nichts bleibt halb stehen")
    func abort() throws {
        let temp = TempStorage()
        let store = temp.store
        let book = try notebook(in: store)
        let before = contents(store, book.id)
        var seen: [PageExtractStage] = []
        for stop in [PageExtractStage.pageCopied, .noteWritten] {
            #expect(throws: AppendAbort.self) {
                _ = try store.extractPage(book.pageIDs[1], from: book.id, title: "A", isMove: true, now: T.at(10)) { stage in
                    seen.append(stage)
                    if stage == stop {
                        throw AppendAbort()
                    }
                }
            }
            #expect(contents(store, book.id) == before, "Abbruch bei \(stop): das Notizbuch ist unberührt")
            #expect(try store.loadNote(book.id).pageIDs == book.pageIDs)
            #expect(try store.loadLibrary().notes.map(\.id) == [book.id], "Abbruch bei \(stop): keine halbe Notiz")
            #expect(try store.files.entryNames(in: store.paths.notes) == [book.id.uuidString])
        }
        #expect(seen == [.pageCopied, .pageCopied, .noteWritten])
        #expect(throws: AppendAbort.self) {
            _ = try store.extractPage(book.pageIDs[1], from: book.id, title: "A", isMove: true, now: T.at(11)) { stage in
                if stage == .pageRemoved {
                    throw AppendAbort()
                }
            }
        }
        let library = try store.loadLibrary()
        #expect(library.notes.count == 2, "ist die Seite schon aus dem Notizbuch, bleibt die neue Notiz")
        let loose = try #require(library.notes.first { $0.kind == .looseNote })
        #expect(try store.loadDrawing(noteID: loose.id, pageID: loose.pageIDs[0]) == Data("Striche 1".utf8))
    }

    @Test("Nur Seiten eines Notizbuchs außerhalb des Papierkorbs")
    func rules() throws {
        let temp = TempStorage()
        let store = temp.store
        let made = try support.sample(in: store)
        #expect(throws: StorageError.invalid("extract")) {
            _ = try store.extractPage(made.loose.pageIDs[0], from: made.loose.id, title: "A", isMove: true, now: T.at(9))
        }
        #expect(throws: StorageError.self) {
            _ = try store.extractPage(UUID(), from: made.notebook.id, title: "A", isMove: true, now: T.at(9))
        }
        try store.setTrashed(made.notebook.id, trashed: true, now: T.at(10))
        #expect(throws: StorageError.invalid("extract")) {
            _ = try store.extractPage(made.notebook.pageIDs[0], from: made.notebook.id, title: "A", isMove: true, now: T.at(11))
        }
    }

    @Test("Hinter einem Dateianbieter: Ist die Seite oder ihr Anhang nicht geladen, wird nichts geschrieben; später gelingt es")
    func notLoaded() throws {
        let both = ProviderStorage()
        let book = try notebook(in: both.other)
        both.sync()
        let store = both.store()
        both.double.deliverAll()
        #expect(try store.loadLibrary().notes.count == 1)
        let drawing = "Notizen/\(book.id.uuidString)/Seiten/\(book.pageIDs[1].uuidString)/zeichnung.data"
        both.double.downloadDelay = 9
        both.double.remoteWrite(Data("Striche 1".utf8), at: drawing, isPlaceholder: true)
        both.double.deliverAll()
        support.expectNotLoaded { _ = try store.extractPage(book.pageIDs[1], from: book.id, title: "A", isMove: true, now: T.at(10)) }
        let local = LibraryStore(root: both.local.root)
        #expect(try local.loadLibrary().notes.map(\.id) == [book.id] && local.loadNote(book.id).pageIDs == book.pageIDs)
        both.double.downloadDelay = 0
        let record = try store.extractPage(book.pageIDs[1], from: book.id, title: "A", isMove: true, now: T.at(11))
        #expect(try store.loadDrawing(noteID: record.note.id, pageID: record.note.pageIDs[0]) == Data("Striche 1".utf8))
        #expect(try store.undoExtract(record, now: T.at(12)).notebook.pageIDs == book.pageIDs)
    }
}
