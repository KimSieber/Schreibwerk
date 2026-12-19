//
//  RemovalTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 19.12.2026 (v0.4.1)
//
//  Zweck: Prüft den Grundsatz „Was der Nutzer rückgängig gemacht, radiert
//  oder gelöscht hat, kommt durch kein Zusammenführen und keinen Abgleich
//  zurück“ (SW-47) in der App: Zusammenführen zweier und dreier Stände in
//  Kenntnis der hier entfernten Striche, geöffnete Notiz gegen den
//  veralteten Stand eines anderen Geräts, gegen den eigenen veralteten
//  Stand und gegen eine Konfliktkopie, bereinigtes Laden, „Wiederholen“,
//  Duplikate, Kacheln des Whiteboards, Handschrift der Knoten – und die
//  neu aufgebaute Zeichnung für Flächen (`PKDrawing.rebuilt`). Das andere
//  Gerät ist ein zweiter Zugriff auf denselben Ordner oder die Nachbildung
//  eines Dateianbieters (`ProviderDouble`).
//
//  Abhängigkeiten: Testing, Foundation, PencilKit, UIKit, SchreibwerkKern,
//  Schreibwerk, EditorModelTests (EditorFixture), NoteSyncModelTests
//  (SyncSupport), SyncStateTests (ProviderFixture), BoardModelTests
//  (BoardFixture), BoardCanvasTests (BoardSupport).
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

@Suite("Entferntes kommt nicht zurück: Zusammenführen")
struct RemovalMergeTests {
    @Test("Zwei Stände: Was hier entfernt wurde, bringt die Kopie nicht zurück; alles andere bleibt")
    func twoStates() throws {
        let kept = SyncSupport.stroke(100)
        let removed = SyncSupport.stroke(200)
        let theirs = SyncSupport.stroke(300)
        let primary = PKDrawing(strokes: [kept]).dataRepresentation()
        let copy = PKDrawing(strokes: [kept, removed, theirs]).dataRepresentation()
        let plain = try PKDrawing(data: try #require(DrawingMerger.merge(primary: primary, other: copy)))
        #expect(SyncSupport.heights(plain) == [100, 200, 300], "ohne Vermerk bleibt jeder Strich beider Stände")
        let known = try PKDrawing(data: try #require(DrawingMerger.merge(primary: primary, other: copy, removed: [DrawingMerger.key(removed)])))
        #expect(SyncSupport.heights(known) == [100, 300])
        // Auch wenn die Hauptdatei selbst den entfernten Strich führt (das andere Gerät hat sie geschrieben).
        let swapped = try PKDrawing(data: try #require(DrawingMerger.merge(primary: copy, other: primary, removed: [DrawingMerger.key(removed)])))
        #expect(SyncSupport.heights(swapped) == [100, 300])
        #expect(DrawingMerger.merge(primary: Data("kaputt".utf8), other: copy, removed: []) == nil)
    }

    @Test("Drei Stände: „hier entfernt“ bleibt entfernt, „dort neu“ kommt hinzu")
    func threeStates() {
        let kept = SyncSupport.stroke(100)
        let removed = SyncSupport.stroke(200)
        let theirs = SyncSupport.stroke(300)
        let local = PKDrawing(strokes: [kept])
        // Der eigene Stand ist schon gespeichert: Der Ausgangsstand kennt den entfernten Strich nicht mehr.
        let stale = PKDrawing(strokes: [kept, removed, theirs])
        #expect(SyncSupport.heights(DrawingMerger.merge(base: local, local: local, remote: stale)) == [100, 200, 300])
        let merged = DrawingMerger.merge(base: local, local: local, remote: stale, removed: [DrawingMerger.key(removed)])
        #expect(SyncSupport.heights(merged) == [100, 300])
    }

    @Test("Merkmale und Bereinigen; gleiche Striche zählen einmal")
    func keysAndDropping() {
        let first = SyncSupport.stroke(100)
        let second = SyncSupport.stroke(200)
        var twin = first
        twin.transform = CGAffineTransform(translationX: 40, y: 40)
        let drawing = PKDrawing(strokes: [first, second, twin])
        #expect(DrawingMerger.keys(drawing).count == 2)
        #expect(DrawingMerger.keys([first, twin]) == [DrawingMerger.key(first)])
        #expect(DrawingMerger.dropping([], from: drawing) == nil)
        #expect(DrawingMerger.dropping(["unbekannt"], from: drawing) == nil, "kommt kein vermerkter Strich vor, bleibt die Zeichnung, wie sie ist")
        #expect(DrawingMerger.dropping([DrawingMerger.key(second)], from: drawing)?.strokes.count == 2)
        #expect(DrawingMerger.dropping([DrawingMerger.key(second)], from: drawing.strokes).count == 2)
        #expect(DrawingMerger.dropping([], from: drawing.strokes).count == 3)
    }

    @Test("Neu aufgebaute Zeichnung: dieselben Striche in derselben Reihenfolge")
    func rebuilt() {
        let drawing = PKDrawing(strokes: [SyncSupport.stroke(100), SyncSupport.stroke(200)])
        #expect(DrawingMerger.isSame(drawing.rebuilt, drawing))
        #expect(PKDrawing().rebuilt.strokes.isEmpty)
    }
}

@Suite("Entferntes kommt nicht zurück: geöffnete Notiz", .serialized)
@MainActor
struct RemovalNoteTests {
    /// Öffnet die Notiz, schreibt zwei Striche, nimmt den zweiten zurück und speichert.
    ///
    /// - Parameter fixture: Notiz in eigener Ablage.
    /// - Returns: Kennung der Seite, der gebliebene und der entfernte Strich.
    private func openedWithRemoval(_ fixture: EditorFixture) async throws -> (pageID: UUID, kept: PKStroke, removed: PKStroke) {
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        let kept = SyncSupport.stroke(100)
        let removed = SyncSupport.stroke(200)
        model.drawingChanged(PKDrawing(strokes: [kept, removed]))
        await model.flush()
        model.drawingChanged(PKDrawing(strokes: [kept]))
        await model.flush()
        #expect(SyncSupport.heights(try SyncSupport.drawing(in: fixture.store, fixture.note.id, pageID)) == [100])
        return (pageID, kept, removed)
    }

    @Test("Ein anderes Gerät schreibt aus einem veralteten Stand: Der entfernte Strich bleibt weg, der neue kommt an")
    func staleForeignState() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        let made = try await openedWithRemoval(fixture)
        let noteID = fixture.note.id
        let theirs = SyncSupport.stroke(500)
        try SyncSupport.write([made.kept, made.removed, theirs], to: fixture.store, noteID, made.pageID)
        await model.syncFromStorage()
        #expect(SyncSupport.heights(model.drawing) == [100, 500])
        await model.flush()
        #expect(SyncSupport.heights(try SyncSupport.drawing(in: fixture.store, noteID, made.pageID)) == [100, 500], "der bereinigte Stand steht in der Ablage")

        // Der eigene frühere Stand taucht wieder auf (der Anbieter liefert verzögert): Es bleibt beim Entfernten.
        try SyncSupport.write([made.kept, made.removed], to: fixture.store, noteID, made.pageID)
        await model.syncFromStorage()
        #expect(!SyncSupport.heights(model.drawing).contains(200))
        await model.close()
    }

    @Test("Eine Konfliktkopie mit dem entfernten Strich bringt ihn nicht zurück")
    func conflictCopy() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        let made = try await openedWithRemoval(fixture)
        let noteID = fixture.note.id
        let copy = fixture.store.paths.page(noteID, made.pageID).appendingPathComponent("zeichnung (Konfliktkopie).data")
        try fixture.store.files.write(PKDrawing(strokes: [made.kept, made.removed, SyncSupport.stroke(600)]).dataRepresentation(), to: copy)
        await model.syncFromStorage()
        #expect(SyncSupport.heights(model.drawing) == [100, 600])
        #expect(!fixture.store.files.exists(copy))
        #expect(SyncSupport.heights(try SyncSupport.drawing(in: fixture.store, noteID, made.pageID)) == [100, 600])
        await model.close()
    }

    @Test("„Wiederholen“ hebt den Vermerk auf: Der Strich gilt wieder und bleibt beim Zusammenführen")
    func restored() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        let made = try await openedWithRemoval(fixture)
        let noteID = fixture.note.id
        let ledger = try #require(fixture.store.removalLedger)
        let unit = RemovalLedger.unit(page: made.pageID)
        #expect(ledger.removed(document: noteID, unit: unit) == [DrawingMerger.key(made.removed)])
        model.drawingChanged(PKDrawing(strokes: [made.kept, made.removed]))
        #expect(ledger.removed(document: noteID, unit: unit).isEmpty)
        await model.flush()
        try SyncSupport.write([made.kept, made.removed, SyncSupport.stroke(700)], to: fixture.store, noteID, made.pageID)
        await model.syncFromStorage()
        #expect(SyncSupport.heights(model.drawing) == [100, 200, 700])
        await model.close()
    }

    @Test("Beim Öffnen bereinigt: Hat ein anderes Gerät den entfernten Strich zurückgeschrieben, bleibt er hier entfernt")
    func cleanedOnLoad() async throws {
        let fixture = try EditorFixture()
        let made = try await openedWithRemoval(fixture)
        let noteID = fixture.note.id
        await fixture.model.close()
        try SyncSupport.write([made.kept, made.removed, SyncSupport.stroke(800)], to: fixture.store, noteID, made.pageID)

        let again = NoteEditorModel(noteID: noteID, service: LibraryService(store: fixture.store), defaults: fixture.defaults)
        await again.open()
        #expect(SyncSupport.heights(again.drawing) == [100, 800])
        await again.flush()
        #expect(SyncSupport.heights(try SyncSupport.drawing(in: fixture.store, noteID, made.pageID)) == [100, 800])
        await again.close()

        // Ein Gerät ohne Vermerk (ein anderes) nimmt den Stand, wie er ist.
        try SyncSupport.write([made.kept, made.removed], to: fixture.store, noteID, made.pageID)
        let foreign = NoteEditorModel(noteID: noteID, service: LibraryService(store: LibraryStore(root: fixture.store.paths.root)), defaults: Support.defaults())
        await foreign.open()
        #expect(SyncSupport.heights(foreign.drawing) == [100, 200])
        foreign.drawingChanged(PKDrawing(strokes: [made.kept]))
        await foreign.close()
    }

    @Test("Was das andere Gerät entfernt und wieder schreibt, kommt an – vermerkt wird nur, was der Nutzer hier entfernt")
    func foreignRemovalIsNotNoted() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        let noteID = fixture.note.id
        let first = SyncSupport.stroke(100)
        let second = SyncSupport.stroke(200)
        model.drawingChanged(PKDrawing(strokes: [first, second]))
        await model.flush()
        try SyncSupport.write([first], to: fixture.store, noteID, pageID)
        await model.syncFromStorage()
        #expect(SyncSupport.heights(model.drawing) == [100])
        #expect(try #require(fixture.store.removalLedger).removed(document: noteID, unit: RemovalLedger.unit(page: pageID)).isEmpty)
        try SyncSupport.write([first, second], to: fixture.store, noteID, pageID)
        await model.syncFromStorage()
        #expect(SyncSupport.heights(model.drawing) == [100, 200])
        await model.close()
    }

    @Test("Duplikat: Solange ein gleicher Strich dasteht, wird nichts vermerkt und beim Laden nichts entfernt")
    func duplicates() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        let noteID = fixture.note.id
        let original = SyncSupport.stroke(100)
        var twin = original
        twin.transform = CGAffineTransform(translationX: 30, y: 300)
        model.drawingChanged(PKDrawing(strokes: [original, twin]))
        model.drawingChanged(PKDrawing(strokes: [original]))
        #expect(try #require(fixture.store.removalLedger).removed(document: noteID, unit: RemovalLedger.unit(page: pageID)).isEmpty)
        await model.close()
        let again = NoteEditorModel(noteID: noteID, service: LibraryService(store: fixture.store), defaults: fixture.defaults)
        await again.open()
        #expect(again.drawing.strokes.count == 1)
        await again.close()
    }
}

@Suite("Entferntes kommt nicht zurück: Nachbildung des Anbieters", .serialized)
@MainActor
struct RemovalProviderTests {
    @Test("Notiz: Der Anbieter liefert den Stand eines anderen Geräts, das den entfernten Strich noch führt und einen neuen schreibt")
    func noteThroughProvider() async throws {
        let fixture = try ProviderFixture()
        let note = try fixture.store.createNote(kind: .notebook, title: "Zurück", coverColorHex: "#1D9E75", now: Date(timeIntervalSince1970: 1_767_225_600))
        let model = NoteEditorModel(noteID: note.id, service: fixture.service, defaults: fixture.defaults)
        await model.open()
        let pageID = try #require(model.currentPageID)
        let kept = SyncSupport.stroke(100)
        let removed = SyncSupport.stroke(200)
        model.drawingChanged(PKDrawing(strokes: [kept, removed]))
        await model.flush()
        model.drawingChanged(PKDrawing(strokes: [kept]))
        await model.flush()

        // Das andere Gerät hatte die Seite mit beiden Strichen geladen und schreibt seinen Stand samt neuem Strich.
        let file = fixture.relative(fixture.store.paths.pageItem(StoragePaths.drawingFile, note.id, pageID))
        let theirs = SyncSupport.stroke(500)
        fixture.double.remoteWrite(PKDrawing(strokes: [kept, removed, theirs]).dataRepresentation(), at: file)
        fixture.double.deliverAll()
        await model.syncFromStorage()
        #expect(SyncSupport.heights(model.drawing) == [100, 500], "entfernt bleibt entfernt, neu kommt an")
        await model.flush()
        #expect(SyncSupport.heights(try SyncSupport.drawing(in: fixture.other, note.id, pageID)) == [100, 500])

        // Der Anbieter legt denselben veralteten Stand als Konfliktkopie daneben.
        let copy = (file as NSString).deletingLastPathComponent + "/zeichnung (Konfliktkopie von iPhone).data"
        fixture.double.remoteWrite(PKDrawing(strokes: [kept, removed]).dataRepresentation(), at: copy)
        fixture.double.deliverAll()
        await model.syncFromStorage()
        await model.flush()
        #expect(SyncSupport.heights(model.drawing) == [100, 500])
        #expect(SyncSupport.heights(try SyncSupport.drawing(in: fixture.other, note.id, pageID)) == [100, 500])
        await model.close()
    }

    @Test("Whiteboard: Die Kachel eines anderen Geräts mit dem entfernten Strich wird beim Speichern und beim Laden bereinigt")
    func boardThroughProvider() async throws {
        let fixture = try ProviderFixture()
        let board = try BoardLoadingTests.board(fixture, kind: .whiteboard)
        let home = TileID(x: 0, y: 0)
        let kept = BoardSupport.stroke(x: 100, y: 100, created: 1)
        let removed = BoardSupport.stroke(x: 100, y: 300, created: 2)
        try fixture.other.saveTile(
            PKDrawing(strokes: [kept, removed]).dataRepresentation(), summary: try #require(BoardInk.summary(of: [kept, removed])), boardID: board.id, tile: home
        )

        let model = BoardModel(boardID: board.id, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next)
        let surface = BoardSurfaceFake()
        surface.connect(model)
        await model.open()
        model.viewportChanged(.home, viewSize: CGSize(width: 800, height: 1000))
        #expect(await fixture.wait { model.tiles[home]?.isShown == true })

        // Der Nutzer radiert einen Strich.
        surface.strokes[home] = [kept]
        model.noteRemovals(in: [home])
        model.strokesChanged(in: [home])
        await model.flush()
        #expect(model.removedStrokeKeys(in: home) == [DrawingMerger.key(removed)])

        // Das andere Gerät schreibt die Kachel aus seinem veralteten Stand und mit einem neuen Strich; hier wird weitergeschrieben.
        let theirs = BoardSupport.stroke(x: 400, y: 400, created: 3)
        let file = fixture.relative(fixture.store.paths.tileItem(StoragePaths.drawingFile, board.id, home))
        fixture.double.remoteWrite(PKDrawing(strokes: [kept, removed, theirs]).dataRepresentation(), at: file)
        fixture.double.deliverAll()
        let mine = BoardSupport.stroke(x: 600, y: 600, created: 4)
        surface.strokes[home] = [kept, mine]
        model.noteRemovals(in: [home])
        model.strokesChanged(in: [home])
        await model.flush()
        let stored = try PKDrawing(data: try #require(try fixture.other.loadTileDrawing(boardID: board.id, tile: home))).strokes
        #expect(DrawingMerger.keys(stored) == DrawingMerger.keys([kept, theirs, mine]), "entfernt bleibt entfernt, fremd neu und eigen neu bleiben")
        await model.close()

        // Erneut geöffnet, nachdem das andere Gerät den Strich noch einmal zurückgeschrieben hat: Die Kachel kommt bereinigt auf die Fläche.
        fixture.double.remoteWrite(PKDrawing(strokes: [kept, removed, theirs, mine]).dataRepresentation(), at: file)
        fixture.double.deliverAll()
        let again = BoardModel(boardID: board.id, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next)
        let shown = BoardSurfaceFake()
        shown.connect(again)
        await again.open()
        again.viewportChanged(.home, viewSize: CGSize(width: 800, height: 1000))
        #expect(await fixture.wait { again.tiles[home]?.isShown == true })
        #expect(DrawingMerger.keys(shown.strokes[home] ?? []) == DrawingMerger.keys([kept, theirs, mine]))
        await again.flush()
        let cleaned = try PKDrawing(data: try #require(try fixture.other.loadTileDrawing(boardID: board.id, tile: home))).strokes
        #expect(cleaned.count == 3, "die bereinigte Kachel steht wieder in der Ablage")
        await again.close()
    }
}

@Suite("Entferntes kommt nicht zurück: Whiteboard und Mindmap", .serialized)
@MainActor
struct RemovalBoardTests {
    @Test("Vermerk je Kachel: nur für gezeigte Kacheln; Zurückholen hebt ihn auf; der Stand eines anderen Geräts wird nicht vermerkt")
    func tileLedger() async throws {
        let fixture = try await BoardFixture()
        let (model, surface, first) = try await BoardSyncTests.opened(fixture)
        let home = BoardSyncTests.home
        let second = BoardSupport.stroke(x: 300, y: 300, created: 1)
        surface.strokes[home] = [first, second]
        model.noteRemovals(in: [home])
        model.strokesChanged(in: [home])
        #expect(model.removedStrokeKeys(in: home).isEmpty)
        surface.strokes[home] = [second]
        model.noteRemovals(in: [home])
        #expect(model.removedStrokeKeys(in: home) == [DrawingMerger.key(first)])
        surface.strokes[home] = [first, second]
        model.noteRemovals(in: [home])
        #expect(model.removedStrokeKeys(in: home).isEmpty, "„Wiederholen“ hebt den Vermerk auf")

        // Eine Kachel, deren abgelegter Inhalt noch nicht auf der Fläche ist: Nichts gilt als entfernt.
        let far = TileID(x: 40, y: 40)
        surface.strokes[far] = [BoardSupport.stroke(x: 41_000, y: 41_000, created: 2)]
        model.noteRemovals(in: [far])
        #expect(model.removedStrokeKeys(in: far).isEmpty)

        // Das andere Gerät entfernt einen Strich: Das ist kein Vermerk dieses Geräts.
        model.strokesChanged(in: [home])
        await model.flush()
        try await fixture.writeTile([second], tile: home)
        await model.syncFromStorage()
        #expect(surface.strokes[home]?.count == 1)
        surface.strokes[home] = [second, BoardSupport.stroke(x: 500, y: 500, created: 3)]
        model.noteRemovals(in: [home])
        #expect(model.removedStrokeKeys(in: home).isEmpty)
        await model.close()
        try await Support.remove(fixture.root)
    }

    @Test("Fläche: Ein fremder Stand mit dem entfernten Strich kommt bereinigt auf die Fläche und wird neu gespeichert")
    func adoptMergedDropsRemoved() async throws {
        let fixture = try await BoardFixture()
        let model = BoardModel(boardID: fixture.boardID, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next)
        let toolbox = ToolboxStore(defaults: Support.defaults())
        let proxy = CanvasProxy()
        let coordinator = BoardCanvas.Coordinator(model: model, toolbox: toolbox, proxy: proxy)
        let view = BoardCanvasView(frame: .zero)
        view.delegate = coordinator
        proxy.surface = view
        coordinator.connect(view)
        let window = Support.host(view)
        defer { window.isHidden = true }
        view.layoutIfNeeded()
        await model.open()
        coordinator.boardCanvasDidMove(view)
        let tile = TileID(x: 0, y: 0)
        let kept = BoardSupport.stroke(x: 10, y: 100, created: 1)
        let removed = BoardSupport.stroke(x: 10, y: 200, created: 2)
        let theirs = BoardSupport.stroke(x: 10, y: 300, created: 3)
        view.setStrokesAsUserChange([kept, removed])
        await model.flush()
        #expect(await fixture.wait { model.tiles[tile]?.isShown == true })
        view.setStrokesAsUserChange([kept])
        #expect(model.removedStrokeKeys(in: tile) == [DrawingMerger.key(removed)])
        await model.flush()
        BoardCanvas.Coordinator.adoptMerged(tile, captured: [kept], merged: [kept, removed, theirs], on: view, model: model)
        #expect(DrawingMerger.keys(view.strokes(of: tile)) == DrawingMerger.keys([kept, theirs]))
        #expect(model.dirtyTiles.contains(tile), "der bereinigte Stand weicht vom fremden ab und wird geschrieben")
        // „Rückgängig“ auf der Fläche holt den Strich zurück und hebt den Vermerk auf.
        view.setStrokesAsUserChange([kept, removed, theirs])
        #expect(model.removedStrokeKeys(in: tile).isEmpty)
        await model.close()
        try await Support.remove(fixture.root)
    }

    @Test("Handschrift im Knoten: Entfernte Striche sind vermerkt, zurückgeholte nicht mehr")
    func nodeInk() async throws {
        let made = Support.library()
        let board = try #require(await made.model.createNote(
            kind: .mindmap, title: "Karte", coverColorHex: "#378ADD", paper: PaperSettings(style: .blank, format: .a4Portrait), folderID: nil
        ))
        let model = BoardModel(boardID: board.id, service: made.model.service, defaults: Support.defaults())
        await model.open()
        let mind = try #require(model.mind)
        let node = mind.tree.rootID
        let store = await made.model.service.store
        let ledger = try #require(store.removalLedger)
        let first = SyncSupport.stroke(20)
        let second = SyncSupport.stroke(40)
        mind.setInk(PKDrawing(strokes: [first, second]), of: node)
        mind.setInk(PKDrawing(strokes: [first]), of: node)
        #expect(ledger.removed(document: board.id, unit: RemovalLedger.unit(node: node)) == [DrawingMerger.key(second)])
        mind.setInk(PKDrawing(strokes: [first, second]), of: node)
        #expect(ledger.removed(document: board.id, unit: RemovalLedger.unit(node: node)).isEmpty)
        await model.close()
        try await Support.remove(made.root)
    }
}
