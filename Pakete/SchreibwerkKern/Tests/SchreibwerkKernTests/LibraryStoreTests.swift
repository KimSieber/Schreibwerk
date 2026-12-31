//
//  LibraryStoreTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Prüft Dateizugriffe und Ablage – vorbereiten, Ordner, Notizen,
//  Seiten, Inhalte einer Seite und Anhänge – in einem leeren Testordner.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern
import SchreibwerkKernTestSupport

@Suite("Dateizugriff")
struct FileAccessTests {
    @Test("Schreiben, Lesen, Auflisten, Kopieren, Löschen")
    func basics() throws {
        let temp = TempStorage()
        let files = FileAccess()
        let file = temp.root.appendingPathComponent("a/b/datei.txt")
        #expect(!files.exists(file))
        #expect(try files.readIfPresent(file) == nil)
        #expect(throws: StorageError.notFound("datei.txt")) { try files.read(file) }
        try files.write(Data("eins".utf8), to: file)
        try files.write(Data("zwei".utf8), to: file)
        #expect(String(decoding: try files.read(file), as: UTF8.self) == "zwei")
        #expect(files.modificationDate(file) != nil)
        #expect(files.modificationDate(temp.root.appendingPathComponent("fehlt")) == nil)
        try temp.writeRaw("x", to: temp.root.appendingPathComponent("a/b/.versteckt"))
        #expect(try files.entryNames(in: file.deletingLastPathComponent()) == ["datei.txt"])
        #expect(try files.entryNames(in: temp.root.appendingPathComponent("fehlt")).isEmpty)
        let copy = temp.root.appendingPathComponent("c/kopie.txt")
        try files.copy(from: file, to: copy)
        #expect(String(decoding: try files.read(copy), as: UTF8.self) == "zwei")
        #expect(throws: StorageError.notFound("fehlt")) {
            try files.copy(from: temp.root.appendingPathComponent("fehlt"), to: copy)
        }
        try files.remove(temp.root.appendingPathComponent("a"))
        try files.remove(temp.root.appendingPathComponent("a"))
        #expect(!files.exists(file))
    }
}

@Suite("Ablage")
struct LibraryStoreTests {
    @Test("Vorbereiten legt Ordner und Kennzeichnung an und bleibt dabei")
    func prepare() throws {
        let temp = TempStorage()
        let first = try temp.store.prepare(now: T.at(0))
        #expect(first == StorageMarker(createdAt: T.at(0)))
        #expect(temp.store.files.exists(temp.store.paths.notes))
        #expect(temp.store.files.exists(temp.store.paths.folders))
        #expect(try temp.store.prepare(now: T.at(99)) == first)
        #expect(try temp.store.loadLibrary() == LibraryContents())
    }

    @Test("Ablage aus neuerer Version und beschädigte Kennzeichnung werden abgelehnt")
    func prepareFailures() throws {
        let newer = TempStorage()
        try newer.writeRaw("{\"formatVersion\":99,\"createdAt\":\"2026-01-01T00:00:00Z\"}", to: newer.store.paths.marker)
        #expect(throws: StorageError.newerFormat(99)) { try newer.store.prepare(now: T.at(0)) }
        let broken = TempStorage()
        try broken.writeRaw("kaputt", to: broken.store.paths.marker)
        #expect(throws: StorageError.unreadable(StoragePaths.markerName)) { try broken.store.prepare(now: T.at(0)) }
    }

    @Test("Bibliothek in eine andere Ablage kopieren lässt Vorhandenes unberührt")
    func copyLibrary() throws {
        let source = TempStorage(), target = TempStorage()
        #expect(!source.store.isInitialized)
        try source.store.prepare(now: T.at(0))
        #expect(source.store.isInitialized)
        let folder = LibraryFolder(name: "F", colorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(0))
        try source.store.saveFolder(folder)
        let note = try source.store.createNote(kind: .notebook, title: "Quelle", coverColorHex: "#378ADD", now: T.at(1))
        try source.store.saveDrawing(Data([4]), noteID: note.id, pageID: note.pageIDs[0])
        var existing = note
        existing.title = "Schon da"
        try target.store.saveNote(existing)
        let other = try source.store.createNote(kind: .looseNote, title: "Zweite", coverColorHex: "#378ADD", now: T.at(2))
        #expect(try source.store.copyLibrary(to: target.store, now: T.at(3)) == 2)
        #expect(target.store.isInitialized)
        #expect(try target.store.loadFolder(folder.id) == folder)
        #expect(try target.store.loadNote(note.id).title == "Schon da")
        #expect(try target.store.loadNote(other.id) == other)
        #expect(try source.store.loadNote(note.id) == note)
        #expect(try source.store.copyLibrary(to: target.store, now: T.at(4)) == 0)
    }

    @Test("Das Kopieren der Bibliothek bricht ab: Im Ziel steht kein halber Eintrag; ein erneuter Versuch baut auf dem Kopierten auf (SW-76)")
    func copyLibraryInterrupted() throws {
        let source = TempStorage(), target = TempStorage()
        try source.store.prepare(now: T.at(0))
        let folder = LibraryFolder(name: "F", colorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(0))
        try source.store.saveFolder(folder)
        let note = try source.store.createNote(kind: .notebook, title: "Quelle", coverColorHex: "#378ADD", now: T.at(1))
        try source.store.saveDrawing(Data([4]), noteID: note.id, pageID: note.pageIDs[0])
        let board = try source.store.createNote(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", now: T.at(2))

        // Im Ziel lässt sich unter „Notizen“ nichts anlegen: Der Ordner der Bibliothek kommt an, die Notiz nicht.
        let notes = target.store.paths.notes
        try FileManager.default.createDirectory(at: notes, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: notes.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: notes.path) }
        #expect(throws: (any Error).self) { try source.store.copyLibrary(to: target.store, now: T.at(3)) }
        #expect(try target.store.loadFolder(folder.id) == folder, "was schon kopiert ist, bleibt")
        #expect(try FileManager.default.contentsOfDirectory(atPath: notes.path).isEmpty, "kein halber Eintrag")
        #expect(try source.store.loadNote(note.id) == note, "die Quelle ist unberührt")

        // Erneuter Versuch: Es kommt nur, was noch fehlt.
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: notes.path)
        target.store.files.invalidate()
        // Ein Whiteboard besteht aus zwei Einträgen: seiner Beschreibung unter „Notizen“ und seiner Fläche.
        #expect(try source.store.copyLibrary(to: target.store, now: T.at(4)) == 3)
        #expect(try target.store.loadNote(note.id) == note && target.store.loadNote(board.id) == board)
        #expect(try target.store.loadDrawing(noteID: note.id, pageID: note.pageIDs[0]) == Data([4]))
        #expect(try target.store.loadLibrary().folders == [folder])
        #expect(try source.store.copyLibrary(to: target.store, now: T.at(5)) == 0)

        // Mitten im Eintrag: Eine Datei einer weiteren Notiz lässt sich nicht lesen. Ihr Ordner darf nicht halb im Ziel
        // liegen bleiben – der erneute Versuch hielte ihn sonst für vollständig, und die Seite fehlte ohne Hinweis.
        let half = try source.store.createNote(kind: .looseNote, title: "Halb", coverColorHex: "#378ADD", now: T.at(6))
        try source.store.saveDrawing(Data([5]), noteID: half.id, pageID: half.pageIDs[0])
        let unreadable = source.store.paths.pageItem(StoragePaths.drawingFile, half.id, half.pageIDs[0])
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: unreadable.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: unreadable.path) }
        #expect(throws: (any Error).self) { try source.store.copyLibrary(to: target.store, now: T.at(7)) }
        let arrived = notes.appendingPathComponent(half.id.uuidString)
        #expect(!FileManager.default.fileExists(atPath: arrived.path), "kein halber Eintrag im Ziel")
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: unreadable.path)
        target.store.files.invalidate()
        #expect(try source.store.copyLibrary(to: target.store, now: T.at(8)) == 1, "der erneute Versuch holt die Notiz vollständig")
        #expect(try target.store.loadDrawing(noteID: half.id, pageID: half.pageIDs[0]) == Data([5]))
    }

    @Test("Ganz oder gar nicht kopieren: über den Zwischenordner, ohne ihn, mit vorhandenem Ziel und mit einem Ziel, das nichts annimmt")
    func copyWhole() throws {
        let temp = TempStorage()
        let manager = FileManager.default
        let source = temp.root.appendingPathComponent("quelle", isDirectory: true)
        try manager.createDirectory(at: source.appendingPathComponent("tief"), withIntermediateDirectories: true)
        try Data("a".utf8).write(to: source.appendingPathComponent("a.txt"))
        try Data("b".utf8).write(to: source.appendingPathComponent("tief/b.txt"))
        let backend = DiskBackend()

        // Über den Zwischenordner: Der Ordner steht vollständig am Ziel, der Zwischenordner ist fort.
        let first = temp.root.appendingPathComponent("eins")
        let staging = try #require(DiskBackend.stagingDirectory(for: first))
        try DiskBackend.copyWhole(from: source, to: first, staging: staging)
        #expect(try Data(contentsOf: first.appendingPathComponent("tief/b.txt")) == Data("b".utf8))
        #expect(!manager.fileExists(atPath: staging.path))
        // Über den Zugriff selbst und über den Dateizugriff der Ablage.
        try backend.copyWhole(from: source, to: temp.root.appendingPathComponent("zwei"))
        #expect(try Data(contentsOf: temp.root.appendingPathComponent("zwei/a.txt")) == Data("a".utf8))
        try temp.store.files.importFile(from: source, to: temp.root.appendingPathComponent("drei"), whole: true)
        #expect(backend.entries(in: temp.root.appendingPathComponent("drei"))?.map(\.name).sorted() == ["a.txt", "tief"])
        // Ohne Zwischenordner wird unmittelbar kopiert.
        try DiskBackend.copyWhole(from: source, to: temp.root.appendingPathComponent("vier"), staging: nil)
        #expect(try Data(contentsOf: temp.root.appendingPathComponent("vier/tief/b.txt")) == Data("b".utf8))

        // Ein vorhandenes Ziel bleibt, wie es ist.
        try Data("neu".utf8).write(to: source.appendingPathComponent("a.txt"))
        #expect(throws: (any Error).self) { try backend.copyWhole(from: source, to: first) }
        #expect(try Data(contentsOf: first.appendingPathComponent("a.txt")) == Data("a".utf8))
        // Eine Quelle, die es nicht gibt.
        #expect(throws: (any Error).self) { try backend.copyWhole(from: temp.root.appendingPathComponent("fehlt"), to: temp.root.appendingPathComponent("fuenf")) }
        #expect(!manager.fileExists(atPath: temp.root.appendingPathComponent("fuenf").path))

        // Ein Ziel, das nichts annimmt: Fehler, und nichts bleibt liegen – mit und ohne Zwischenordner.
        let closed = temp.root.appendingPathComponent("zu", isDirectory: true)
        try manager.createDirectory(at: closed, withIntermediateDirectories: true)
        try manager.setAttributes([.posixPermissions: 0o555], ofItemAtPath: closed.path)
        defer { try? manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: closed.path) }
        #expect(throws: (any Error).self) { try backend.copyWhole(from: source, to: closed.appendingPathComponent("kopie")) }
        #expect(throws: (any Error).self) { try DiskBackend.copyWhole(from: source, to: closed.appendingPathComponent("kopie"), staging: nil) }
        #expect(try manager.contentsOfDirectory(atPath: closed.path).isEmpty)

        // Die Nachbildung eines Anbieters kopiert wie das Dateisystem.
        let double = ProviderDouble(root: temp.root)
        try double.copyWhole(from: source, to: temp.root.appendingPathComponent("sechs"))
        #expect(manager.fileExists(atPath: temp.root.appendingPathComponent("sechs/tief/b.txt").path))
    }

    @Test("Ordner anlegen, lesen, löschen; Notizen des Ordners bleiben erhalten")
    func folders() throws {
        let temp = TempStorage()
        try temp.store.prepare(now: T.at(0))
        let folder = LibraryFolder(name: "Studium", colorHex: "#7F77DD", createdAt: T.at(0), modifiedAt: T.at(0))
        try temp.store.saveFolder(folder)
        #expect(try temp.store.loadFolder(folder.id) == folder)
        let inside = try temp.store.createNote(kind: .notebook, title: "A", coverColorHex: "#378ADD", folderID: folder.id, now: T.at(1))
        let outside = try temp.store.createNote(kind: .looseNote, title: "B", coverColorHex: "#378ADD", now: T.at(1))
        try temp.store.deleteFolder(folder.id, now: T.at(5))
        let contents = try temp.store.loadLibrary()
        #expect(contents.folders.isEmpty)
        #expect(try temp.store.loadNote(inside.id).folderID == nil)
        #expect(try temp.store.loadNote(inside.id).modifiedAt == T.at(5))
        #expect(try temp.store.loadNote(outside.id).modifiedAt == T.at(1))
        #expect(throws: StorageError.notFound(folder.id.uuidString + ".json")) { try temp.store.loadFolder(folder.id) }
    }

    @Test("Bibliothek laden meldet Unlesbares, statt abzubrechen")
    func loadLibraryTolerance() throws {
        let temp = TempStorage()
        try temp.store.prepare(now: T.at(0))
        let note = try temp.store.createNote(kind: .notebook, title: "Gut", coverColorHex: "#378ADD", now: T.at(1))
        let folder = LibraryFolder(name: "Gut", colorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(0))
        try temp.store.saveFolder(folder)
        let brokenNote = UUID(), brokenFolder = UUID(), emptyNote = UUID()
        try temp.writeRaw("{", to: temp.store.paths.noteFile(brokenNote))
        try temp.writeRaw("{", to: temp.store.paths.folderFile(brokenFolder))
        try temp.store.files.createDirectory(temp.store.paths.note(emptyNote))
        try temp.writeRaw("x", to: temp.store.paths.notes.appendingPathComponent("fremd.txt"))
        try temp.writeRaw("x", to: temp.store.paths.folders.appendingPathComponent("fremd.txt"))
        try temp.writeRaw("x", to: temp.store.paths.folders.appendingPathComponent("kein-uuid.json"))
        let contents = try temp.store.loadLibrary()
        #expect(contents.notes == [note])
        #expect(contents.folders == [folder])
        #expect(Set(contents.unreadable) == [brokenNote.uuidString, brokenFolder.uuidString + ".json"])
        #expect(contents.pending == [PendingEntry(id: emptyNote, isBoard: false)], "ein Ordner ohne Beschreibung ist noch nicht angekommen")
    }

    @Test("Notiz anlegen, ändern, in den Papierkorb, wiederherstellen, löschen")
    func noteLifecycle() throws {
        let temp = TempStorage()
        try temp.store.prepare(now: T.at(0))
        let paper = PaperSettings(style: .dotted, format: .a5Portrait)
        let note = try temp.store.createNote(kind: .notebook, title: "Songideen", coverColorHex: "#D85A30", paper: paper, now: T.at(1))
        #expect(note.pageIDs.count == 1)
        #expect(note.defaultPaper == paper)
        let page = try temp.store.loadPage(noteID: note.id, pageID: note.pageIDs[0])
        #expect(page.paper == paper)
        #expect(page.size == PageSize(width: 420, height: 595))
        let renamed = try temp.store.updateNote(note.id, now: T.at(2)) { $0.title = "Lieder" }
        #expect(renamed.title == "Lieder")
        #expect(renamed.modifiedAt == T.at(2))
        #expect(try temp.store.setTrashed(note.id, trashed: true, now: T.at(3)).trashedAt == T.at(3))
        #expect(try temp.store.setTrashed(note.id, trashed: false, now: T.at(4)).trashedAt == nil)
        try temp.store.deleteNote(note.id)
        #expect(throws: StorageError.notFound(StoragePaths.noteFile)) { try temp.store.loadNote(note.id) }
        #expect(throws: StorageError.self) { try temp.store.updateNote(note.id, now: T.at(5)) { $0.title = "x" } }
    }

    @Test("Notiz aus neuerer Version wird nicht gelesen")
    func newerNote() throws {
        let temp = TempStorage()
        var note = NoteMetadata(kind: .looseNote, title: "Neu", coverColorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(0))
        note.formatVersion = 5
        try temp.store.saveNote(note)
        #expect(throws: StorageError.newerFormat(5)) { try temp.store.loadNote(note.id) }
    }

    @Test("Notiz duplizieren kopiert Seiten, Handschrift und Anhänge")
    func duplicateNote() throws {
        let temp = TempStorage()
        try temp.store.prepare(now: T.at(0))
        let note = try temp.store.createNote(kind: .notebook, title: "Original", coverColorHex: "#378ADD", now: T.at(1))
        let pageID = note.pageIDs[0]
        try temp.store.saveDrawing(Data([1, 2, 3]), noteID: note.id, pageID: pageID)
        let attachment = try temp.store.addAttachment(Data([9]), fileExtension: "JPG", noteID: note.id)
        try temp.store.setTrashed(note.id, trashed: true, now: T.at(2))
        let copy = try temp.store.duplicateNote(note.id, title: "Kopie", now: T.at(3))
        #expect(copy.id != note.id)
        #expect(copy.title == "Kopie")
        #expect(copy.trashedAt == nil)
        #expect(copy.pageIDs == note.pageIDs)
        #expect(try temp.store.loadNote(copy.id) == copy)
        #expect(try temp.store.loadDrawing(noteID: copy.id, pageID: pageID) == Data([1, 2, 3]))
        #expect(try temp.store.loadAttachment(attachment, noteID: copy.id) == Data([9]))
        #expect(attachment.hasSuffix(".jpg"))
        #expect(throws: StorageError.self) { try temp.store.duplicateNote(UUID(), title: "x", now: T.at(4)) }
    }

    @Test("Einbandbild: zusätzliche Datei im Ordner der Notiz; ablegen, ersetzen, entfernen, Duplizieren nimmt es mit")
    func coverImage() throws {
        let temp = TempStorage()
        try temp.store.prepare(now: T.at(0))
        let note = try temp.store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        #expect(try temp.store.loadCoverImage(noteID: note.id) == nil)
        try temp.store.removeCoverImage(noteID: note.id)
        try temp.store.saveCoverImage(Data("bild".utf8), noteID: note.id)
        #expect(try temp.store.loadCoverImage(noteID: note.id) == Data("bild".utf8))
        #expect(temp.store.paths.coverImage(note.id).lastPathComponent == "einband.jpg")
        #expect(temp.store.paths.coverImage(note.id).deletingLastPathComponent().path == temp.store.paths.note(note.id).path)
        #expect(try temp.store.loadNote(note.id) == note, "die Beschreibung der Notiz bleibt unverändert")
        try temp.store.saveCoverImage(Data("anderes".utf8), noteID: note.id)
        #expect(try temp.store.loadCoverImage(noteID: note.id) == Data("anderes".utf8))

        let copy = try temp.store.duplicateNote(note.id, title: "Kopie", now: T.at(2))
        #expect(try temp.store.loadCoverImage(noteID: copy.id) == Data("anderes".utf8))
        try temp.store.removeCoverImage(noteID: note.id)
        #expect(try temp.store.loadCoverImage(noteID: note.id) == nil)
        #expect(try temp.store.loadCoverImage(noteID: copy.id) == Data("anderes".utf8), "die Kopie behält ihr Bild")
        #expect(try temp.store.loadLibrary().unreadable.isEmpty)
        #expect(throws: StorageError.self) { try temp.store.saveCoverImage(Data([1]), noteID: UUID()) }
    }

    @Test("Seiten hinzufügen, verschieben, duplizieren, entfernen")
    func pages() throws {
        let temp = TempStorage()
        try temp.store.prepare(now: T.at(0))
        let note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let first = note.pageIDs[0]
        let second = try temp.store.addPage(to: note.id, now: T.at(2))
        #expect(second.note.pageIDs == [first, second.page.id])
        #expect(second.page.paper == note.defaultPaper)
        let blank = PaperSettings(style: .blank, format: .square)
        let front = try temp.store.addPage(to: note.id, at: 0, paper: blank, now: T.at(3))
        #expect(front.note.pageIDs == [front.page.id, first, second.page.id])
        #expect(front.page.paper == blank)
        let pdf = try temp.store.addPage(
            to: note.id, at: 99, size: PageSize(width: 100, height: 200),
            background: PageBackground(attachment: "x.pdf", pageIndex: 0), now: T.at(4))
        #expect(pdf.note.pageIDs.last == pdf.page.id)
        #expect(pdf.page.size == PageSize(width: 100, height: 200))
        #expect(try temp.store.loadPage(noteID: note.id, pageID: pdf.page.id) == pdf.page)

        let moved = try temp.store.movePage(noteID: note.id, pageID: first, to: 3, now: T.at(5))
        #expect(moved.pageIDs == [front.page.id, second.page.id, pdf.page.id, first])
        #expect(throws: StorageError.invalid("index")) {
            try temp.store.movePage(noteID: note.id, pageID: first, to: 4, now: T.at(5))
        }
        #expect(throws: StorageError.invalid("index")) {
            try temp.store.movePage(noteID: note.id, pageID: first, to: -1, now: T.at(5))
        }
        let unknown = UUID()
        #expect(throws: StorageError.notFound(unknown.uuidString)) {
            try temp.store.movePage(noteID: note.id, pageID: unknown, to: 0, now: T.at(5))
        }

        try temp.store.saveDrawing(Data([7]), noteID: note.id, pageID: second.page.id)
        var withText = second.page
        withText.elements = [.text(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), text: "Hallo")]
        try temp.store.savePage(withText, noteID: note.id)
        let duplicate = try temp.store.duplicatePage(noteID: note.id, pageID: second.page.id, now: T.at(6))
        #expect(duplicate.note.pageIDs == [front.page.id, second.page.id, duplicate.page.id, pdf.page.id, first])
        #expect(duplicate.page.elements == withText.elements)
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: duplicate.page.id) == Data([7]))
        #expect(try temp.store.loadPage(noteID: note.id, pageID: duplicate.page.id).id == duplicate.page.id)
        #expect(throws: StorageError.notFound(unknown.uuidString)) {
            try temp.store.duplicatePage(noteID: note.id, pageID: unknown, now: T.at(6))
        }

        let removed = try temp.store.removePage(noteID: note.id, pageID: front.page.id, now: T.at(7))
        #expect(removed.pageIDs == [second.page.id, duplicate.page.id, pdf.page.id, first])
        #expect(!temp.store.files.exists(temp.store.paths.page(note.id, front.page.id)))
        #expect(throws: StorageError.notFound(unknown.uuidString)) {
            try temp.store.removePage(noteID: note.id, pageID: unknown, now: T.at(7))
        }
    }

    @Test("Letzte Seite entfernen erzeugt eine neue leere Seite")
    func removeLastPage() throws {
        let temp = TempStorage()
        let note = try temp.store.createNote(kind: .looseNote, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let after = try temp.store.removePage(noteID: note.id, pageID: note.pageIDs[0], now: T.at(2))
        #expect(after.pageIDs.count == 1)
        #expect(after.pageIDs[0] != note.pageIDs[0])
        #expect(try temp.store.existingPageIDs(of: after) == after.pageIDs)
    }

    @Test("Vorhandene Seiten und Aufnahme verwaister Seitenordner")
    func reconcile() throws {
        let temp = TempStorage()
        var note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let missing = UUID()
        note.pageIDs.append(missing)
        try temp.store.saveNote(note)
        #expect(try temp.store.existingPageIDs(of: note) == [note.pageIDs[0]])
        #expect(try temp.store.reconcilePages(noteID: note.id, now: T.at(2)) == note)

        let orphan = PageMetadata(paper: .standard, createdAt: T.at(1), modifiedAt: T.at(1))
        try temp.store.savePage(orphan, noteID: note.id)
        try temp.store.files.createDirectory(temp.store.paths.page(note.id, UUID()))
        try temp.writeRaw("x", to: temp.store.paths.pages(note.id).appendingPathComponent("fremd.txt"))
        let reconciled = try temp.store.reconcilePages(noteID: note.id, now: T.at(3))
        #expect(reconciled.pageIDs == note.pageIDs + [orphan.id])
        #expect(reconciled.modifiedAt == T.at(3))
        #expect(try temp.store.loadNote(note.id) == reconciled)
    }

    @Test("Inhalte einer Seite: Handschrift, erkannter Text, Vorschau")
    func pageContents() throws {
        let temp = TempStorage()
        let note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let pageID = note.pageIDs[0]
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: pageID) == nil)
        #expect(try temp.store.loadRecognizedText(noteID: note.id, pageID: pageID) == nil)
        #expect(try temp.store.loadPreview(noteID: note.id, pageID: pageID) == nil)
        try temp.store.saveDrawing(Data([1]), noteID: note.id, pageID: pageID)
        try temp.store.saveRecognizedText("Die Zelle – größte Übung", noteID: note.id, pageID: pageID)
        try temp.store.savePreview(Data([2, 3]), noteID: note.id, pageID: pageID)
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: pageID) == Data([1]))
        #expect(try temp.store.loadRecognizedText(noteID: note.id, pageID: pageID) == "Die Zelle – größte Übung")
        #expect(try temp.store.loadPreview(noteID: note.id, pageID: pageID) == Data([2, 3]))
        try temp.store.removeRecognizedText(noteID: note.id, pageID: pageID)
        try temp.store.removeRecognizedText(noteID: note.id, pageID: pageID)
        #expect(try temp.store.loadRecognizedText(noteID: note.id, pageID: pageID) == nil)
        #expect(throws: StorageError.notFound(StoragePaths.pageFile)) {
            try temp.store.loadPage(noteID: note.id, pageID: UUID())
        }
    }

    @Test("Anhänge: anlegen, übernehmen, Ungenutztes aufräumen")
    func attachments() throws {
        let temp = TempStorage()
        let note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let used = try temp.store.addAttachment(Data([1]), fileExtension: "jpg", noteID: note.id)
        let unused = try temp.store.addAttachment(Data([2]), fileExtension: "png", noteID: note.id)
        let source = temp.root.appendingPathComponent("Vorlage.PDF")
        try temp.writeRaw("pdf", to: source)
        let imported = try temp.store.importAttachment(from: source, noteID: note.id)
        #expect(imported.hasSuffix(".pdf"))
        let bare = temp.root.appendingPathComponent("ohneendung")
        try temp.writeRaw("x", to: bare)
        #expect(try temp.store.importAttachment(from: bare, noteID: note.id).hasSuffix(".dat"))
        #expect(throws: StorageError.notFound("fehlt.pdf")) {
            try temp.store.importAttachment(from: temp.root.appendingPathComponent("fehlt.pdf"), noteID: note.id)
        }
        var page = try temp.store.loadPage(noteID: note.id, pageID: note.pageIDs[0])
        page.background = PageBackground(attachment: imported, pageIndex: 0)
        page.elements = [.image(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), attachment: used)]
        try temp.store.savePage(page, noteID: note.id)
        let removed = try temp.store.removeUnusedAttachments(noteID: note.id)
        #expect(removed.count == 2)
        #expect(removed.contains(unused))
        #expect(try temp.store.loadAttachment(used, noteID: note.id) == Data([1]))
        #expect(String(decoding: try temp.store.loadAttachment(imported, noteID: note.id), as: UTF8.self) == "pdf")
        #expect(throws: StorageError.notFound(unused)) { try temp.store.loadAttachment(unused, noteID: note.id) }
    }

    @Test("Aufräumen löscht nichts, solange eine Seite nicht lesbar ist")
    func attachmentCleanupIsCareful() throws {
        let temp = TempStorage()
        var note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let name = try temp.store.addAttachment(Data([1]), fileExtension: "jpg", noteID: note.id)
        note.pageIDs.append(UUID())
        try temp.store.saveNote(note)
        #expect(try temp.store.removeUnusedAttachments(noteID: note.id).isEmpty)
        #expect(try temp.store.loadAttachment(name, noteID: note.id) == Data([1]))
    }
}
