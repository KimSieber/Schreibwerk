//
//  MindEditorTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Prüft die Mindmap oberhalb der Knotenebene: Leiste am gewählten
//  Knoten, Farbwahl, Schreibfeld für die Handschrift, die Ansicht der
//  Fläche mit einer Mindmap und die Bibliothek (anlegen, Bereich,
//  Formular, Duplizieren, Papierkorb, Erkennung im Hintergrund).
//
//  Abhängigkeiten: Testing, Foundation, SwiftUI, UIKit, PencilKit,
//  SchreibwerkKern, WerkDesign, Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
import WerkDesign
@testable import Schreibwerk

@Suite("Mindmap: Leiste, Schreibfeld, Ansicht und Bibliothek")
@MainActor
struct MindEditorTests {
    @Test("Die Leiste am gewählten Knoten und die Farbwahl bauen sich auf – am Thema, an einem Ast, eingeklappt")
    func bar() async throws {
        let fixture = try await MindFixture()
        let (_, mind) = try await fixture.open()
        let first = try fixture.add("Strand", under: fixture.boardID, in: mind)
        _ = try fixture.add("Sand", under: first, in: mind)
        mind.select(fixture.boardID)
        Support.render(MindBar(mind: mind, canWrite: true), size: CGSize(width: 600, height: 120))
        mind.select(first)
        mind.toggleCollapsed()
        Support.render(MindBar(mind: mind, canWrite: false), size: CGSize(width: 390, height: 120))
        mind.select(nil)
        Support.render(MindBar(mind: mind, canWrite: true), size: CGSize(width: 600, height: 120))

        var chosen: [String?] = []
        Support.render(MindColorPanel(selectedHex: "#378ADD", canReset: true) { chosen.append($0) }, size: CGSize(width: 360, height: 300))
        Support.render(MindColorPanel(selectedHex: nil, canReset: false) { chosen.append($0) }, size: CGSize(width: 360, height: 300))
        #expect(chosen.isEmpty)
        #expect(WerkSwatch.from(hex: MindPainter.branchPalette[0]) != nil, "die Farben der Äste stehen im Raster der Kennfarben")
    }

    @Test("Schreibfeld: Die Zeichnung folgt der Fläche; Rückgängig nimmt den letzten Strich, Leeren alle")
    func inkPad() throws {
        let draft = MindInkDraft()
        #expect(draft.drawing.strokes.isEmpty && draft.resetVersion == 0 && draft.undoVersion == 0)
        draft.undoLastStroke()
        #expect(draft.undoVersion == 0)
        let coordinator = MindInkCanvas.Coordinator(draft: draft)
        let canvas = PKCanvasView()
        canvas.drawing = PKDrawing(strokes: [BoardSupport.stroke(x: 10, y: 10), BoardSupport.stroke(x: 10, y: 40, created: 1)])
        coordinator.canvasViewDrawingDidChange(canvas)
        #expect(draft.drawing.strokes.count == 2)
        coordinator.canvasViewDrawingDidChange(canvas)
        draft.undoLastStroke()
        #expect(draft.drawing.strokes.count == 1 && draft.undoVersion == 1)
        draft.clear()
        #expect(draft.drawing.strokes.isEmpty && draft.resetVersion == 1)

        // Werkzeug: der gewählte Stift; ist ein anderes Werkzeug gewählt, ein schwarzer Stift.
        var state = ToolboxStore(defaults: Support.defaults()).state
        let pen = try #require(MindInkCanvas.tool(for: state) as? PKInkingTool)
        #expect(pen.inkType == (InkMapping.tool(for: state) as? PKInkingTool)?.inkType)
        state.select(.eraser)
        let fallback = try #require(MindInkCanvas.tool(for: state) as? PKInkingTool)
        #expect(fallback.inkType == .pen && fallback.width == 4)

        var finished: [PKDrawing?] = []
        let existing = MindFixture.drawing()
        Support.render(MindInkPad(drawing: existing, tool: pen) { finished.append($0) }, size: CGSize(width: 820, height: 600))
        Support.render(MindInkPad(drawing: nil, tool: fallback) { finished.append($0) }, size: CGSize(width: 390, height: 600))
        #expect(finished.isEmpty)
    }

    @Test("Die Ansicht der Fläche baut sich mit einer Mindmap auf – breit und schmal, mit gewähltem Knoten, Suchtext und offener Rückfrage")
    func editorView() async throws {
        let fixture = try await MindFixture()
        let id = fixture.boardID
        let (board, mind) = try await fixture.open()
        let first = try fixture.add("Strand", under: id, in: mind)
        _ = try fixture.add("Sandburg", under: first, in: mind)
        await board.close()

        await Support.renderAndWait(
            NavigationStack { BoardEditorView(boardID: id, library: fixture.library) }, size: CGSize(width: 1180, height: 820), milliseconds: 1200
        )
        await Support.renderAndWait(
            NavigationStack { BoardEditorView(boardID: id, searchQuery: "sandburg", library: fixture.library) }, size: CGSize(width: 390, height: 844),
            milliseconds: 1200
        )
        let stored = try await fixture.storedTree()
        #expect(stored.nodes.count == 3, "Ansehen ändert nichts")
    }

    @Test("Die Bibliothek führt Mindmaps als eigene Art: anlegen, Bereich, Formular, Duplizieren mit Knoten, Papierkorb, Erkennung im Hintergrund")
    func library() async throws {
        let fixture = try await MindFixture(title: " ")
        let library = fixture.library
        let map = try #require(library.snapshot.note(fixture.boardID))
        #expect(map.kind == .mindmap && map.kind.isBoard && map.title == "Mindmap" && map.pageIDs.isEmpty)
        #expect(map.defaultPaper.style == .blank)
        #expect(library.resolvedTitle("", kind: .mindmap) == "Mindmap 2")
        #expect(try await fixture.storedTree().root.text == "Mindmap", "das Thema trägt den Titel")
        _ = await library.createNote(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", paper: .standard, folderID: nil)

        #expect(library.snapshot.count(in: .mindmaps) == 1 && library.snapshot.count(in: .whiteboards) == 1 && library.snapshot.count(in: .all) == 2)
        library.selectedSection = .mindmaps
        #expect(library.visibleNotes.map(\.id) == [map.id])
        #expect(LibrarySection.mindmaps.title(in: library.snapshot) == "Mindmaps")
        #expect(LibrarySection.mindmaps.testIdentifier == "section.mindmaps" && !LibrarySection.mindmaps.systemImage.isEmpty)
        #expect(NoteKind.mindmap.displayName == "Mindmap")
        #expect(Set(NoteKind.allCases.map(\.displayName)).count == NoteKind.allCases.count)
        #expect(Set(NoteKind.allCases.map(\.systemImage)).count == NoteKind.allCases.count)
        #expect(NoteFormSheet.initialStyle(for: .create(.mindmap)) == .blank)
        Support.render(NoteFormSheet(model: library, mode: .create(.mindmap)))
        Support.render(NoteFormSheet(model: library, mode: .edit(map)))

        // Knoten mit Handschrift; die Kopie bringt Knoten und Handschrift mit und behält ihr Thema.
        let (board, mind) = try await fixture.open()
        let first = try fixture.add("Strand", under: map.id, in: mind)
        mind.setInk(MindFixture.drawing(), of: first)
        await board.close()
        let copy = try #require(await library.duplicate(map.id))
        #expect(copy.kind == .mindmap && copy.id != map.id)
        let copyID = copy.id
        let mapID = map.id
        let copied = try await fixture.service.perform { store in
            (
                tree: try store.loadMindTree(try store.loadNote(copyID), now: Date(timeIntervalSince1970: 0)),
                ink: try store.loadMindInk(nodeID: first, boardID: copyID), original: try store.loadMindInk(nodeID: first, boardID: mapID)
            )
        }
        #expect(copied.tree.nodes.count == 2 && copied.tree.rootID == map.id && copied.tree.root.text == "Mindmap" && copied.tree.repairedIDs.isEmpty)
        #expect(copied.ink != nil && copied.ink == copied.original, "die Handschrift des Knotens ist mitkopiert")

        // Die Bibliothek erkennt die Handschrift der Knoten im Hintergrund mit.
        library.startIndexing()
        await library.waitForIndexing()
        #expect(try await fixture.service.perform { try $0.mindNodesNeedingText(map.id) }.isEmpty)
        #expect(try await fixture.service.perform { try $0.mindNodesNeedingText(copyID) }.isEmpty)

        await library.setTrashed(copy.id, trashed: true)
        #expect(library.snapshot.count(in: .mindmaps) == 1 && library.snapshot.count(in: .trash) == 1)
        await library.deletePermanently(copy.id)
        #expect(!FileManager.default.fileExists(atPath: fixture.paths.board(copyID).path))

        library.selectedSection = .all
        await Support.renderAndWait(
            LibraryView(model: library, app: AppModel(arguments: ["-UITestStorage", "fresh"], defaults: Support.defaults())), size: CGSize(width: 1180, height: 820)
        )
        #expect(await BoardCover.read(map.id, service: fixture.service).image != nil, "eine Mindmap hat nach dem ersten Schließen ein Vorschaubild")
        await library.waitForIndexing()
        try await Support.remove(fixture.root)
    }
}
