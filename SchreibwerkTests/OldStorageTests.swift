//
//  OldStorageTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-83)
//
//  Zweck: Eine Ablage, die Version 0.6.2 geschrieben hat – die erste im
//  App Store –, funktioniert ohne Zutun weiter: Bibliothek, Notizbuch,
//  Whiteboard, Mindmap und PDF-Dokument öffnen sich vollständig, eine
//  Änderung wird gespeichert, alles andere bleibt unverändert.
//
//  Die Ablage liegt versioniert unter `Werkzeuge/Pruefung/Altablage` und
//  entsteht mit `altablage_erzeugen.sh` aus dem Kern der Marke.
//
//  Abhängigkeiten: Testing, PencilKit, SchreibwerkKern, Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
@testable import Schreibwerk

@Suite("Ablage einer älteren Version öffnen", .serialized)
struct OldStorageTests {
    /// Kopiert die Ablage einer Marke in einen eigenen Ordner.
    ///
    /// - Parameter tag: Marke.
    /// - Returns: Ordner der Kopie.
    /// - Throws: Fehler, wenn die Ablage der Marke fehlt.
    private func copy(of tag: String) throws -> URL {
        let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let root = Support.emptyDirectory()
        try FileManager.default.removeItem(at: root)
        try FileManager.default.copyItem(at: project.appendingPathComponent("Werkzeuge/Pruefung/Altablage/\(tag)", isDirectory: true), to: root)
        return root
    }

    /// Inhalt aller Dateien unter einem Ordner, nach Pfad.
    ///
    /// - Parameter root: Ordner.
    /// - Returns: Dateiinhalt je Pfad relativ zum Ordner.
    private func files(in root: URL) -> [String: Data] {
        let names = (FileManager.default.enumerator(atPath: root.path)?.allObjects as? [String]) ?? []
        return Dictionary(uniqueKeysWithValues: names.compactMap { name in
            (try? Data(contentsOf: root.appendingPathComponent(name))).map { (name, $0) }
        })
    }

    @Test("Alles von 0.6.2 öffnet sich ganz; geschrieben wird nur, was der Nutzer ändert")
    func opens() async throws {
        let root = try copy(of: "v0.6.2")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LibraryStore(
            root: root, previewLedger: PreviewLedger(directory: Support.emptyDirectory()),
            removalLedger: RemovalLedger(directory: Support.emptyDirectory()), heldInk: HeldInk(directory: Support.emptyDirectory())
        )
        let service = LibraryService(store: store), defaults = Support.defaults()
        let before = files(in: root)
        #expect(before.count > 20)

        // Bibliothek.
        let library = LibraryModel(service: service, timing: Support.timing())
        await library.reload()
        #expect(library.snapshot.notes.map(\.title).sorted() == ["Heft", "Plan", "Skript", "Tafel"])
        #expect(library.snapshot.folders.map(\.name) == ["Schule"] && library.pendingEntries.isEmpty)
        let id = { (title: String) throws in try #require(library.snapshot.notes.first { $0.title == title }).id }

        // Notizbuch: Handschrift, Elemente, Aufträge, Notizzettel.
        let editor = NoteEditorModel(noteID: try id("Heft"), service: service, defaults: defaults, timing: Support.timing())
        await editor.open()
        // Ohne Merker des Geräts erscheint die letzte Seite.
        #expect(editor.pageCount == 2 && editor.pageIndex == 1 && editor.hasList && editor.errorMessage == nil)
        #expect(editor.drawing.strokes.count == 1)
        await editor.goToPage(0)
        #expect(await SyncSupport.wait { editor.assignments.items.count == 2 && editor.slips.items.first?.drawing.strokes.count == 1 })
        #expect(editor.drawing.strokes.count == 3 && editor.errorMessage == nil)
        #expect(Set(editor.page?.elements.map(\.kind) ?? []) == [.shape, .text])
        #expect(Set(editor.assignments.items.map(\.note)) == ["Formeln lernen", "Buch mitbringen"])
        #expect(editor.slips.items.first?.drawing.strokes.count == 1)
        await editor.close()

        // Whiteboard und Mindmap.
        let board = BoardModel(boardID: try id("Tafel"), service: service, defaults: defaults, timing: Support.timing())
        await board.open()
        board.viewportChanged(.home, viewSize: CGSize(width: 1200, height: 800))
        for _ in 0..<60 where board.tiles.count < 2 {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(board.tiles.count == 2 && board.elements.count == 1 && board.background == .dotted && board.errorMessage == nil)
        await board.close()
        let map = BoardModel(boardID: try id("Plan"), service: service, defaults: defaults, timing: Support.timing())
        await map.open()
        let mind = try #require(map.mind)
        #expect(mind.tree.nodes.count == 2 && mind.inks.values.map(\.strokes.count) == [1])
        await map.close()

        // PDF-Dokument.
        let reader = PDFReaderModel(documentID: try id("Skript"), files: library.pdfs.files, defaults: defaults, timing: Support.timing())
        await reader.open()
        #expect(reader.phase == .ready && reader.pageCount == 2)
        reader.close()

        // Ansehen ändert keine Datei von 0.6.2; dazugekommen sind höchstens Vorschaubilder und erkannter Text.
        let after = files(in: root)
        #expect(before.filter { after[$0.key] != $0.value }.isEmpty, "geändert: \(before.filter { after[$0.key] != $0.value }.keys.sorted())")

        // Eine Änderung landet in der Ablage und lässt alles andere stehen.
        let heft = try id("Heft")
        await library.updateNote(heft, title: "Heft 2027", coverColorHex: "#1D9E75", paper: .standard, folderID: nil)
        let changed = files(in: root)
        #expect(try store.loadNote(heft).title == "Heft 2027" && store.loadNote(heft).pageIDs.count == 2)
        #expect(before.keys.filter { changed[$0] != before[$0] } == ["Notizen/\(heft.uuidString)/notiz.json"])
    }
}
