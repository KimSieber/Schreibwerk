//
//  ConflictResolverTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Prüft Erkennung und Auflösung von Konfliktkopien.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Konfliktkopien")
struct ConflictResolverTests {
    /// Auflöser, der Zeichnungen durch Aneinanderhängen zusammenführt.
    private func resolver(_ temp: TempStorage) -> ConflictResolver {
        ConflictResolver(store: temp.store) { primary, other in primary + other }
    }

    @Test("Erkennung am Dateinamen, unabhängig vom Anbieter")
    func naming() {
        let names = [
            "notiz.json", "notiz (Konfliktkopie von iPad 2026-12-12).json", "notiz-iPhone.json",
            "notiz 2.json", "notiz_alt.JSON", "notiz.sync.json", "notizen.json", "notiz.txt",
            "seite.json", "anders (Kopie).json",
        ]
        #expect(ConflictNaming.conflictCopies(of: "notiz.json", in: names) == [
            "notiz (Konfliktkopie von iPad 2026-12-12).json", "notiz 2.json", "notiz-iPhone.json",
            "notiz.sync.json", "notiz_alt.JSON",
        ])
        #expect(ConflictNaming.conflictCopies(of: "seite.json", in: names).isEmpty)
    }

    @Test("Zusammenführen: jüngerer Stand gewinnt, nichts geht verloren")
    func merges() {
        let p1 = UUID(), p2 = UUID(), p3 = UUID()
        let older = NoteMetadata(kind: .notebook, title: "Alt", coverColorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(1), pageIDs: [p1, p2])
        var newer = older
        newer.title = "Neu"
        newer.modifiedAt = T.at(2)
        newer.pageIDs = [p1, p3]
        #expect(ConflictMerge.notes(older, newer).title == "Neu")
        #expect(ConflictMerge.notes(older, newer).pageIDs == [p1, p3, p2])
        #expect(ConflictMerge.notes(newer, older).pageIDs == [p1, p3, p2])
        #expect(ConflictMerge.notes(older, older) == older)

        let a = PageElement.text(frame: PageFrame(x: 0, y: 0, width: 1, height: 1), text: "a")
        let b = PageElement.text(frame: PageFrame(x: 0, y: 0, width: 1, height: 1), text: "b")
        var changedA = a
        changedA.text = "a2"
        let oldPage = PageMetadata(paper: .standard, elements: [a, b], createdAt: T.at(0), modifiedAt: T.at(1))
        var newPage = oldPage
        newPage.elements = [changedA]
        newPage.modifiedAt = T.at(2)
        #expect(ConflictMerge.pages(oldPage, newPage).elements == [changedA, b])
        #expect(ConflictMerge.pages(newPage, oldPage).elements == [changedA, b])

        let oldFolder = LibraryFolder(name: "Alt", colorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(1))
        var newFolder = oldFolder
        newFolder.name = "Neu"
        newFolder.modifiedAt = T.at(2)
        #expect(ConflictMerge.folders(oldFolder, newFolder).name == "Neu")
        #expect(ConflictMerge.folders(newFolder, oldFolder).name == "Neu")
    }

    @Test("Ablage ohne Konflikte bleibt unberührt")
    func nothingToDo() throws {
        let temp = TempStorage()
        try temp.store.prepare(now: T.at(0))
        let note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let report = try resolver(temp).resolveAll(now: T.at(2))
        #expect(report.isEmpty)
        #expect(report == ConflictResolver.Report())
        #expect(try temp.store.loadNote(note.id) == note)
    }

    @Test("Beschreibungen von Ordner, Notiz und Seite werden zusammengeführt")
    func descriptions() throws {
        let temp = TempStorage()
        try temp.store.prepare(now: T.at(0))
        let folder = LibraryFolder(name: "Alt", colorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(1))
        try temp.store.saveFolder(folder)
        var folderCopy = folder
        folderCopy.name = "Neu"
        folderCopy.modifiedAt = T.at(5)
        let folderCopyURL = temp.store.paths.folders.appendingPathComponent(folder.id.uuidString + " (Konflikt).json")
        try temp.store.files.write(try StorageCoding.encode(folderCopy), to: folderCopyURL)
        try temp.writeRaw("x", to: temp.store.paths.folders.appendingPathComponent("fremd.txt"))

        let note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let extra = PageMetadata(paper: .standard, createdAt: T.at(2), modifiedAt: T.at(2))
        try temp.store.savePage(extra, noteID: note.id)
        var noteCopy = note
        noteCopy.title = "Vom iPad"
        noteCopy.modifiedAt = T.at(6)
        noteCopy.pageIDs = [extra.id]
        try temp.store.files.write(try StorageCoding.encode(noteCopy), to: temp.store.paths.note(note.id).appendingPathComponent("notiz-iPad.json"))

        let pageID = note.pageIDs[0]
        var page = try temp.store.loadPage(noteID: note.id, pageID: pageID)
        let element = PageElement.text(frame: PageFrame(x: 0, y: 0, width: 1, height: 1), text: "nur hier")
        page.elements = [element]
        try temp.store.savePage(page, noteID: note.id)
        var pageCopy = page
        pageCopy.elements = []
        pageCopy.modifiedAt = T.at(9)
        try temp.store.files.write(try StorageCoding.encode(pageCopy), to: temp.store.paths.page(note.id, pageID).appendingPathComponent("seite 2.json"))
        try temp.writeRaw("x", to: temp.store.paths.pages(note.id).appendingPathComponent("fremd.txt"))
        try temp.writeRaw("x", to: temp.store.paths.notes.appendingPathComponent("fremd.txt"))

        let report = try resolver(temp).resolveAll(now: T.at(10))
        #expect(report.resolved == 3)
        #expect(report.unresolved == 0)
        #expect(!report.isEmpty)
        #expect(try temp.store.loadFolder(folder.id).name == "Neu")
        #expect(!temp.store.files.exists(folderCopyURL))
        let merged = try temp.store.loadNote(note.id)
        #expect(merged.title == "Vom iPad")
        #expect(merged.pageIDs == [extra.id, pageID])
        let mergedPage = try temp.store.loadPage(noteID: note.id, pageID: pageID)
        #expect(mergedPage.modifiedAt == T.at(9))
        #expect(mergedPage.elements == [element])
        #expect(try temp.store.files.entryNames(in: temp.store.paths.note(note.id)) == ["Seiten", "notiz.json"])
    }

    @Test("Fehlt die eigentliche Datei, tritt die Kopie an ihre Stelle; Unlesbares bleibt liegen")
    func missingPrimaryAndUnreadable() throws {
        let temp = TempStorage()
        try temp.store.prepare(now: T.at(0))
        let folder = LibraryFolder(name: "Nur Kopie", colorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(1))
        let onlyCopy = temp.store.paths.folders.appendingPathComponent(folder.id.uuidString + "-iPad.json")
        try temp.store.files.write(try StorageCoding.encode(folder), to: onlyCopy)
        let brokenID = UUID()
        let broken = temp.store.paths.folders.appendingPathComponent(brokenID.uuidString + " (2).json")
        try temp.writeRaw("{", to: broken)
        let noteID = UUID()
        let orphanNoteCopy = temp.store.paths.note(noteID).appendingPathComponent("notiz (Kopie).json")
        try temp.writeRaw("{", to: orphanNoteCopy)

        let report = try resolver(temp).resolveAll(now: T.at(2))
        #expect(report.resolved == 1)
        #expect(report.unresolved == 2)
        #expect(try temp.store.loadFolder(folder.id) == folder)
        #expect(!temp.store.files.exists(onlyCopy))
        #expect(temp.store.files.exists(broken))
        #expect(temp.store.files.exists(orphanNoteCopy))
    }

    @Test("Handschrift wird zusammengeführt, abgeleitete Dateien werden neu fällig")
    func drawings() throws {
        let temp = TempStorage()
        let note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let pageID = note.pageIDs[0]
        let directory = temp.store.paths.page(note.id, pageID)
        try temp.store.saveDrawing(Data([1]), noteID: note.id, pageID: pageID)
        try temp.store.saveRecognizedText("alt", noteID: note.id, pageID: pageID)
        try temp.store.savePreview(Data([5]), noteID: note.id, pageID: pageID)
        try temp.store.files.write(Data([2]), to: directory.appendingPathComponent("zeichnung (Konflikt).data"))
        try temp.store.files.write(Data([3]), to: directory.appendingPathComponent("text (Konflikt).txt"))
        try temp.store.files.write(Data([4]), to: directory.appendingPathComponent("vorschau-iPad.jpg"))

        let report = try resolver(temp).resolveAll(now: T.at(2))
        #expect(report.resolved == 3)
        #expect(report.unresolved == 0)
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: pageID) == Data([1, 2]))
        #expect(try temp.store.loadRecognizedText(noteID: note.id, pageID: pageID) == nil)
        #expect(try temp.store.loadPreview(noteID: note.id, pageID: pageID) == nil)
        #expect(try temp.store.files.entryNames(in: directory) == ["seite.json", "zeichnung.data"])
    }

    @Test("Handschrift: Kopie ohne Hauptdatei, nicht zusammenführbare Kopie, abgeleitete Kopien allein")
    func drawingEdgeCases() throws {
        let temp = TempStorage()
        let note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let pageID = note.pageIDs[0]
        let directory = temp.store.paths.page(note.id, pageID)
        try temp.store.files.write(Data([8]), to: directory.appendingPathComponent("zeichnung-iPad.data"))
        #expect(try resolver(temp).resolveAll(now: T.at(2)).resolved == 1)
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: pageID) == Data([8]))

        try temp.store.saveRecognizedText("bleibt", noteID: note.id, pageID: pageID)
        try temp.store.files.write(Data([3]), to: directory.appendingPathComponent("text 2.txt"))
        let derivedOnly = try resolver(temp).resolveAll(now: T.at(3))
        #expect(derivedOnly.resolved == 1)
        #expect(try temp.store.loadRecognizedText(noteID: note.id, pageID: pageID) == "bleibt")

        let stubborn = directory.appendingPathComponent("zeichnung (2).data")
        try temp.store.files.write(Data([9]), to: stubborn)
        let refusing = ConflictResolver(store: temp.store) { _, _ in nil }
        let report = try refusing.resolveAll(now: T.at(4))
        #expect(report.resolved == 0)
        #expect(report.unresolved == 1)
        #expect(temp.store.files.exists(stubborn))
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: pageID) == Data([8]))
        #expect(try temp.store.loadRecognizedText(noteID: note.id, pageID: pageID) == "bleibt")
    }
}
