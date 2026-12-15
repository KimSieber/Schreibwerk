//
//  LibrarySnapshotTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Prüft Bereiche, Sortierung, Zähler, Änderungen am Stand und
//  Titelvorschläge der Bibliothek.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Bibliotheksstand")
struct LibrarySnapshotTests {
    /// Legt eine Notiz für die Tests an.
    private func note(_ title: String, _ kind: NoteKind, created: TimeInterval, modified: TimeInterval,
                      folder: UUID? = nil, trashed: Bool = false) -> NoteMetadata {
        NoteMetadata(kind: kind, title: title, coverColorHex: "#378ADD", folderID: folder,
                     createdAt: T.at(created), modifiedAt: T.at(modified), trashedAt: trashed ? T.at(modified) : nil)
    }

    @Test("Bereiche und Zähler")
    func sections() {
        let folder = UUID()
        let a = note("A", .notebook, created: 1, modified: 5, folder: folder)
        let b = note("B", .looseNote, created: 2, modified: 4)
        let c = note("C", .notebook, created: 3, modified: 3, folder: folder, trashed: true)
        let snapshot = LibrarySnapshot(notes: [a, b, c])
        #expect(snapshot.notes(in: .all).map(\.title) == ["A", "B"])
        #expect(snapshot.notes(in: .notebooks).map(\.title) == ["A"])
        #expect(snapshot.notes(in: .looseNotes).map(\.title) == ["B"])
        #expect(snapshot.notes(in: .folder(folder)).map(\.title) == ["A"])
        #expect(snapshot.notes(in: .folder(UUID())).isEmpty)
        #expect(snapshot.notes(in: .trash).map(\.title) == ["C"])
        #expect(snapshot.count(in: .all) == 2)
        #expect(snapshot.count(in: .trash) == 1)
        #expect(snapshot.note(a.id) == a)
        #expect(snapshot.note(UUID()) == nil)

        // Whiteboards: eigener Bereich, sonst wie die anderen Arten.
        let d = note("D", .whiteboard, created: 4, modified: 9, folder: folder)
        let e = note("E", .whiteboard, created: 5, modified: 1, trashed: true)
        let mixed = LibrarySnapshot(notes: [a, b, c, d, e])
        #expect(mixed.notes(in: .whiteboards).map(\.title) == ["D"])
        #expect(mixed.notes(in: .all).map(\.title) == ["D", "A", "B"])
        #expect(mixed.notes(in: .folder(folder)).map(\.title) == ["D", "A"])
        #expect(mixed.notes(in: .trash).map(\.title) == ["C", "E"])
        #expect(mixed.notes(in: .notebooks).map(\.title) == ["A"] && mixed.notes(in: .looseNotes).map(\.title) == ["B"])
    }

    @Test("Sortierung")
    func sorting() {
        let a = note("Zebra", .notebook, created: 1, modified: 9)
        let b = note("apfel", .notebook, created: 3, modified: 2)
        let c = note("Heft 10", .notebook, created: 2, modified: 5)
        let d = note("Heft 2", .notebook, created: 4, modified: 1)
        let snapshot = LibrarySnapshot(notes: [a, b, c, d])
        #expect(snapshot.notes(in: .all, sortedBy: .modifiedNewest).map(\.title) == ["Zebra", "Heft 10", "apfel", "Heft 2"])
        #expect(snapshot.notes(in: .all, sortedBy: .createdNewest).map(\.title) == ["Heft 2", "apfel", "Heft 10", "Zebra"])
        #expect(snapshot.notes(in: .all, sortedBy: .title).map(\.title) == ["apfel", "Heft 2", "Heft 10", "Zebra"])
        let twin1 = note("Gleich", .notebook, created: 1, modified: 1)
        let twin2 = note("Gleich", .notebook, created: 1, modified: 1)
        let twins = LibrarySnapshot(notes: [twin1, twin2])
        let expected = [twin1, twin2].sorted { $0.id.uuidString < $1.id.uuidString }.map(\.id)
        #expect(twins.notes(in: .all, sortedBy: .title).map(\.id) == expected)
        #expect(twins.notes(in: .all, sortedBy: .modifiedNewest).map(\.id) == expected.reversed())
        #expect(NoteSortOrder.allCases.map(\.id) == ["modifiedNewest", "createdNewest", "title"])
    }

    @Test("Ordner: Sortierung, Suche, Änderungen")
    func folders() {
        let f1 = LibraryFolder(name: "Studium", colorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(0))
        let f2 = LibraryFolder(name: "privat", colorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(0))
        let f3 = LibraryFolder(name: "privat", colorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(0))
        var snapshot = LibrarySnapshot(folders: [f1, f2])
        #expect(snapshot.sortedFolders.map(\.name) == ["privat", "Studium"])
        #expect(snapshot.folder(f1.id) == f1)
        #expect(snapshot.folder(nil) == nil)
        #expect(snapshot.folder(UUID()) == nil)
        snapshot.upsert(f3)
        #expect(snapshot.sortedFolders.prefix(2).map(\.id) == [f2, f3].sorted { $0.id.uuidString < $1.id.uuidString }.map(\.id))
        var renamed = f1
        renamed.name = "Uni"
        snapshot.upsert(renamed)
        #expect(snapshot.folders.count == 3)
        #expect(snapshot.folder(f1.id)?.name == "Uni")

        let inside = note("A", .notebook, created: 1, modified: 1, folder: f1.id)
        snapshot.upsert(inside)
        var changed = inside
        changed.title = "A2"
        snapshot.upsert(changed)
        #expect(snapshot.notes.count == 1)
        #expect(snapshot.note(inside.id)?.title == "A2")
        snapshot.removeFolder(f1.id)
        #expect(snapshot.folder(f1.id) == nil)
        #expect(snapshot.note(inside.id)?.folderID == nil)
        snapshot.removeNote(inside.id)
        #expect(snapshot.notes.isEmpty)
    }

    @Test("Vorschläge für freie Titel und Ordnernamen")
    func uniqueNames() {
        var snapshot = LibrarySnapshot()
        #expect(snapshot.uniqueTitle(base: "Notizbuch") == "Notizbuch")
        snapshot.upsert(note("Notizbuch", .notebook, created: 1, modified: 1))
        snapshot.upsert(note("notizbuch 2", .notebook, created: 1, modified: 1))
        snapshot.upsert(note("Notizbuch 3", .notebook, created: 1, modified: 1, trashed: true))
        #expect(snapshot.uniqueTitle(base: "Notizbuch") == "Notizbuch 3")
        #expect(snapshot.uniqueFolderName(base: "Ordner") == "Ordner")
        snapshot.upsert(LibraryFolder(name: "Ordner", colorHex: "#378ADD", createdAt: T.at(0), modifiedAt: T.at(0)))
        #expect(snapshot.uniqueFolderName(base: "Ordner") == "Ordner 2")
    }
}
