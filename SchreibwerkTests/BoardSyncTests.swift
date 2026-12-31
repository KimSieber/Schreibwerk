//
//  BoardSyncTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//
//  Zweck: Prüft den Abgleich von Whiteboard und Mindmap: Was ein
//  anderes Gerät an Kacheln, Elementen, Knoten und Beschreibung ändert,
//  kommt an, ohne dass das Dokument neu geöffnet wird; eigene
//  ungespeicherte Änderungen bleiben; woanders Gelöschtes wird gemeldet.
//  Dazu die Ladezustände der Fläche hinter der Nachbildung eines
//  Dateianbieters.
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

@Suite("Whiteboard und Mindmap: Abgleich mit anderen Geräten", .serialized)
@MainActor
struct BoardSyncTests {
    /// Größe der gedachten Zeichenfläche.
    static let viewSize = CGSize(width: 800, height: 1000)
    /// Kachel am Ursprung.
    static let home = TileID(x: 0, y: 0)

    /// Öffnet das Whiteboard einer Ablage mit einer geschriebenen Kachel und wartet, bis sie auf der Fläche liegt.
    ///
    /// - Parameter fixture: Ablage mit Whiteboard.
    /// - Returns: Modell, Stellvertreter der Fläche und der abgelegte Strich.
    static func opened(_ fixture: BoardFixture) async throws -> (model: BoardModel, surface: BoardSurfaceFake, first: PKStroke) {
        let first = BoardSupport.stroke(x: 100, y: 100)
        try await fixture.writeTile([first], tile: home)
        let (model, surface) = fixture.model()
        await model.open()
        model.viewportChanged(.home, viewSize: viewSize)
        #expect(await fixture.wait { model.tiles[home]?.isShown == true })
        return (model, surface, first)
    }

    @Test("Striche eines anderen Geräts kommen auf die geladene Kachel; neue und gelöschte Kacheln folgen")
    func remoteTiles() async throws {
        let fixture = try await BoardFixture()
        let (model, surface, first) = try await Self.opened(fixture)
        #expect(surface.strokes[Self.home]?.count == 1)
        await model.syncFromStorage()
        #expect(surface.merged.isEmpty, "ohne Änderung wird nichts gelesen")

        let second = BoardSupport.stroke(x: 300, y: 300, created: 1)
        try await fixture.writeTile([first, second], tile: Self.home)
        await model.syncFromStorage()
        #expect(surface.merged == [Self.home])
        #expect(surface.strokes[Self.home]?.count == 2)
        #expect(model.dirtyTiles.isEmpty && model.index.strokeCount == 2)
        await model.syncFromStorage()
        #expect(surface.merged == [Self.home])

        // Eine Konfliktkopie des Anbieters wird beim Abgleich strichweise zusammengeführt.
        let third = BoardSupport.stroke(x: 600, y: 600, created: 7)
        let copy = fixture.paths.tileItem(StoragePaths.drawingFile, fixture.boardID, Self.home).deletingLastPathComponent()
            .appendingPathComponent("zeichnung (Konflikt).data")
        try PKDrawing(strokes: [first, third]).dataRepresentation().write(to: copy)
        await model.syncFromStorage()
        #expect(surface.strokes[Self.home]?.count == 3)
        #expect(!FileManager.default.fileExists(atPath: copy.path), "die Konfliktkopie ist aufgelöst")

        // Eine Kachel, die es hier noch nicht gab.
        let below = TileID(x: 0, y: 1)
        try await fixture.writeTile([BoardSupport.stroke(x: 200, y: 1300, created: 2)], tile: below)
        await model.syncFromStorage()
        #expect(model.index.tiles[below] != nil)
        model.viewportChanged(BoardCamera(center: CGPoint(x: 400, y: 1500), zoom: 1), viewSize: Self.viewSize)
        #expect(await fixture.wait { model.tiles[below]?.isShown == true }, "sie wird geladen, weil sie in den Ausschnitt reicht")

        // Das andere Gerät radiert die erste Kachel leer.
        let id = fixture.boardID
        let home = Self.home
        try await fixture.service.perform { try $0.removeTile(boardID: id, tile: home) }
        await model.syncFromStorage()
        #expect((surface.strokes[Self.home] ?? []).isEmpty)
        #expect(model.index.tiles[Self.home] == nil && model.errorMessage == nil)
        await model.close()
        await model.syncFromStorage()
        try await Support.remove(fixture.root)
    }

    @Test("Eigene ungespeicherte Striche gehen beim Abgleich nicht verloren")
    func ownChangesSurvive() async throws {
        let fixture = try await BoardFixture()
        let (model, surface, first) = try await Self.opened(fixture)
        let mine = BoardSupport.stroke(x: 500, y: 500, created: 5)
        surface.strokes[Self.home] = [first, mine]
        model.strokesChanged(in: [Self.home])
        let theirs = BoardSupport.stroke(x: 300, y: 300, created: 1)
        try await fixture.writeTile([first, theirs], tile: Self.home)
        await model.syncFromStorage()
        #expect(surface.strokes[Self.home]?.count == 2, "die Kachel mit eigener Änderung führt erst das Speichern zusammen")
        await model.flush()
        #expect(try await fixture.storedStrokes(Self.home).count == 3)
        #expect(surface.strokes[Self.home]?.count == 3)

        // Ein fremder Stand, der wartet, während die Kachel entladen wird, kommt nicht mehr auf die Fläche.
        try await fixture.writeTile([first], tile: Self.home)
        model.mergeTile = { _, _, _ in }
        await model.syncFromStorage()
        model.viewportChanged(BoardCamera(center: CGPoint(x: 50_000, y: 50_000), zoom: 1), viewSize: Self.viewSize)
        #expect(model.tiles[Self.home] == nil)
        #expect(!model.commitIncoming(Self.home))
        #expect(model.commitIncoming(Self.home), "ohne wartenden Stand ist nichts zu tun")
        try await Support.remove(fixture.root)
    }

    @Test("Textfelder und Bilder: je Element gilt der eigene ungespeicherte Stand, sonst der der Ablage")
    func remoteElements() async throws {
        let fixture = try await BoardFixture()
        let (model, _, _) = try await Self.opened(fixture)
        let id = fixture.boardID
        let time = Date(timeIntervalSince1970: 1_767_225_700)
        let theirs = PageElement.text(frame: PageFrame(x: 10, y: 10, width: 200, height: 60), text: "Vom iPhone")
        let picture = Support.picture()
        let name = try await fixture.service.perform { store -> String in
            try store.saveBoardElement(BoardElement(element: theirs, modifiedAt: time), boardID: id)
            return try store.addBoardAttachment(picture.data, fileExtension: "jpg", boardID: id)
        }
        let image = PageElement.image(frame: PageFrame(x: 300, y: 10, width: 80, height: 40), attachment: name)
        try await fixture.service.perform { try $0.saveBoardElement(BoardElement(element: image, modifiedAt: time), boardID: id) }
        let version = model.elementsVersion
        await model.syncFromStorage()
        #expect(Set(model.elements.map(\.id)) == [theirs.id, image.id])
        #expect(model.elementsVersion == version + 1 && model.images[name] != nil)

        // Eigenes neues Element (noch nicht gespeichert) bleibt; das fremde wird geändert und kommt an.
        let mine = PageElement.text(frame: PageFrame(x: 10, y: 200, width: 200, height: 60), text: "Von hier")
        model.updateElements(model.elements.map(\.element) + [mine])
        var edited = theirs
        edited.text = "Geändert"
        let changed = edited
        try await fixture.service.perform { store in
            try store.saveBoardElement(BoardElement(element: changed, modifiedAt: time.addingTimeInterval(5)), boardID: id)
            try store.removeBoardElement(image.id, boardID: id)
        }
        await model.syncFromStorage()
        #expect(model.elements.first { $0.id == theirs.id }?.element.text == "Geändert")
        #expect(model.elements.contains { $0.id == mine.id }, "das eigene ungespeicherte Element bleibt")
        #expect(!model.elements.contains { $0.id == image.id }, "woanders gelöscht")
        await model.flush()

        // Solange ein Element gewählt ist, wartet die Übernahme bis zur nächsten Prüfung.
        model.isElementSelected = { true }
        let late = PageElement.text(frame: PageFrame(x: 10, y: 400, width: 200, height: 60), text: "Später")
        try await fixture.service.perform { try $0.saveBoardElement(BoardElement(element: late, modifiedAt: time), boardID: id) }
        await model.syncFromStorage()
        #expect(!model.elements.contains { $0.id == late.id })
        model.isElementSelected = { false }
        await model.syncFromStorage()
        #expect(model.elements.contains { $0.id == late.id })

        // Ein hier entferntes, noch nicht gespeichertes Element kommt nicht aus der Ablage zurück.
        model.updateElements(model.elements.map(\.element).filter { $0.id != late.id })
        let other = PageElement.text(frame: PageFrame(x: 10, y: 600, width: 200, height: 60), text: "Noch eins")
        try await fixture.service.perform { try $0.saveBoardElement(BoardElement(element: other, modifiedAt: time), boardID: id) }
        await model.syncFromStorage()
        #expect(!model.elements.contains { $0.id == late.id } && model.elements.contains { $0.id == other.id })
        await model.close()
        try await Support.remove(fixture.root)
    }

    @Test("Umbenennen und Papierkorb auf einem anderen Gerät kommen in der geöffneten Fläche an")
    func remoteDescription() async throws {
        let fixture = try await BoardFixture()
        let (model, _, _) = try await Self.opened(fixture)
        let id = fixture.boardID
        let time = Date(timeIntervalSince1970: 1_767_229_999)
        try await fixture.service.perform { _ = try $0.updateNote(id, now: time) { $0.title = "Planung" } }
        await model.syncFromStorage()
        #expect(model.board?.title == "Planung" && fixture.reported.last?.title == "Planung")
        #expect(model.errorMessage == nil)
        try await fixture.service.perform { _ = try $0.updateNote(id, now: time) { $0.trashedAt = time } }
        await model.syncFromStorage()
        #expect(model.board?.trashedAt != nil)
        #expect(model.errorMessage?.contains("Papierkorb") == true)
        await model.close()
        try await Support.remove(fixture.root)
    }

    @Test("Woanders gelöscht: ohne eigene Änderung wird gemeldet und nichts mehr geschrieben")
    func removedElsewhere() async throws {
        let fixture = try await BoardFixture()
        let (model, _, _) = try await Self.opened(fixture)
        try FileManager.default.removeItem(at: fixture.paths.board(fixture.boardID))
        model.checkStorage()
        #expect(await fixture.wait { model.isGone }, "die Prüfung bei der Rückkehr bemerkt es")
        #expect(model.errorMessage?.contains("gelöscht") == true)
        model.checkStorage()
        await model.syncFromStorage()
        await model.flush()
        await model.close()
        #expect(!FileManager.default.fileExists(atPath: fixture.paths.board(fixture.boardID).path), "nichts legt die Fläche in Teilen wieder an")
        try await Support.remove(fixture.root)
    }

    @Test("Woanders gelöscht, hier gerade geändert: Die Fläche bleibt erhalten")
    func removedButChanged() async throws {
        let fixture = try await BoardFixture()
        let (model, surface, first) = try await Self.opened(fixture)
        let mine = BoardSupport.stroke(x: 500, y: 500, created: 5)
        surface.strokes[Self.home] = [first, mine]
        model.strokesChanged(in: [Self.home])
        try FileManager.default.removeItem(at: fixture.paths.board(fixture.boardID))
        await model.syncFromStorage()
        #expect(!model.isGone)
        #expect(model.errorMessage == nil, "ohne Hinweis")
        await model.flush()
        #expect(try await fixture.storedStrokes(Self.home).count == 2)
        let id = fixture.boardID
        #expect(try await fixture.service.perform { try $0.loadNote(id) }.title == "Tafel")
        await model.close()
        try await Support.remove(fixture.root)
    }

    @Test("Geprüft wird nur auf Anlass: Eine offene Fläche fragt nicht nach; die Rückkehr übernimmt Fremdes, eine beendete Prüfung nicht (SW-83)")
    func checking() async throws {
        let fixture = try await BoardFixture()
        let (model, surface, first) = try await Self.opened(fixture)
        await model.waitForCheck()
        try await fixture.writeTile([first, BoardSupport.stroke(x: 300, y: 300, created: 1)], tile: Self.home)
        try await Task.sleep(for: .milliseconds(300))
        #expect(surface.strokes[Self.home]?.count == 1)
        model.checkStorage()
        #expect(await fixture.wait { surface.strokes[Self.home]?.count == 2 })
        await model.waitForCheck()
        try await fixture.writeTile([first], tile: Self.home)
        model.checkStorage()
        model.stopChecking()
        await model.waitForCheck()
        await model.close()
        model.checkStorage()
        try await Support.remove(fixture.root)
    }

    @Test("Mindmap: Knoten eines anderen Geräts erscheinen, gelöschte verschwinden; beim Tippen bleibt der eigene Stand")
    func remoteNodes() async throws {
        let fixture = try await MindFixture()
        let (board, mind) = try await fixture.open()
        let (otherBoard, otherMind) = try await fixture.open()
        otherMind.select(fixture.boardID)
        let added = try #require(otherMind.addChild(edits: false))
        await otherBoard.flush()
        #expect(mind.tree.node(added) == nil)
        await board.syncFromStorage()
        #expect(mind.tree.node(added) != nil)

        // Während hier getippt wird, wartet die Übernahme.
        mind.select(added)
        mind.beginEditing(added)
        otherMind.delete(added)
        await otherBoard.flush()
        await board.syncFromStorage()
        #expect(mind.tree.node(added) != nil)
        mind.endEditing()
        await board.flush()
        await board.syncFromStorage()
        #expect(await SyncSupport.wait { mind.tree.node(added) == nil }, "woanders gelöscht")
        #expect(mind.selectedID == nil)

        // Alle Knoten erneut schreiben (gebraucht, wenn die Mindmap woanders gelöscht, hier aber geändert wurde).
        mind.setInk(MindFixture.drawing(), of: fixture.boardID)
        await mind.retrySave()
        mind.rewriteAll()
        #expect(mind.hasPending)
        await mind.retrySave()
        #expect(!mind.hasPending)
        try FileManager.default.removeItem(at: fixture.paths.board(fixture.boardID))
        mind.select(fixture.boardID)
        #expect(mind.addChild(edits: false) != nil)
        await mind.retrySave()
        await board.syncFromStorage()
        #expect(!board.isGone && board.errorMessage == nil, "die Mindmap bleibt, ohne Hinweis")
        await board.flush()
        #expect(try await fixture.storedTree().nodes.count == 2)
        await board.close()
        await otherBoard.close()
        try await Support.remove(fixture.root)
    }
}

@Suite("Whiteboard und Mindmap: leer ist nicht noch nicht geladen", .serialized)
@MainActor
struct BoardLoadingTests {
    /// Legt in der Ablage hinter der Nachbildung ein Whiteboard oder eine Mindmap an.
    ///
    /// - Parameters:
    ///   - fixture: Ablage.
    ///   - kind: Art der Fläche.
    /// - Returns: Beschreibung der Fläche.
    static func board(_ fixture: ProviderFixture, kind: NoteKind) throws -> NoteMetadata {
        try fixture.store.createNote(kind: kind, title: "Tafel", coverColorHex: "#378ADD", now: Date(timeIntervalSince1970: 1_767_225_600))
    }

    @Test("Eine Kachel, die noch nicht geladen ist, gilt nicht als leer: „Wird geladen …“, dann wird zusammengeführt")
    func tilePending() async throws {
        let fixture = try ProviderFixture()
        let board = try Self.board(fixture, kind: .whiteboard)
        let first = BoardSupport.stroke(x: 100, y: 100)
        try fixture.store.saveTile(
            PKDrawing(strokes: [first]).dataRepresentation(), summary: try #require(BoardInk.summary(of: [first])), boardID: board.id,
            tile: BoardSyncTests.home
        )
        let drawing = fixture.store.paths.tileItem(StoragePaths.drawingFile, board.id, BoardSyncTests.home)
        try fixture.makePlaceholder(drawing)
        fixture.double.downloadDelay = 5

        let model = BoardModel(boardID: board.id, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next, timing: Support.timing())
        let surface = BoardSurfaceFake()
        surface.connect(model)
        await model.open()
        #expect(model.isLoaded && !model.isWaitingForStorage)
        model.viewportChanged(.home, viewSize: BoardSyncTests.viewSize)
        #expect(await fixture.wait { model.isWaitingForStorage })
        #expect(model.tiles[BoardSyncTests.home] == nil && model.errorMessage == nil)

        // Was vorher schon geschrieben war, geht nicht verloren – und überschreibt nichts.
        let mine = BoardSupport.stroke(x: 500, y: 500, created: 5)
        surface.strokes[BoardSyncTests.home] = [mine]
        model.strokesChanged(in: [BoardSyncTests.home])
        await model.flush()
        #expect(try Data(contentsOf: drawing).isEmpty, "der Platzhalter ist unberührt")
        #expect(model.errorMessage == nil && model.dirtyTiles == [BoardSyncTests.home])
        #expect(await model.renderInput() == nil, "ein Vorschaubild entsteht aus unvollständigem Stand nicht")

        fixture.double.downloadDelay = 0
        #expect(await fixture.wait { !model.isWaitingForStorage && model.dirtyTiles.isEmpty })
        // Die Kachel gilt schon als geschrieben, während das Schreiben noch läuft; erst danach steht die Datei.
        await model.flush()
        #expect(try PKDrawing(data: Data(contentsOf: drawing)).strokes.count == 2)
        await model.close()
        await model.retryPending()
        try await Support.remove(fixture.root)
    }

    @Test("Lässt sich die Fläche nicht lesen, wartet das Öffnen ohne Fehlermeldung und holt es nach")
    func openPending() async throws {
        let fixture = try ProviderFixture()
        let board = try Self.board(fixture, kind: .whiteboard)
        fixture.double.refreshArrives = false
        let model = BoardModel(boardID: board.id, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next, timing: Support.timing())
        await model.open()
        #expect(!model.isLoaded && model.isWaitingForStorage && model.errorMessage == nil)
        model.checkStorage()
        await model.syncFromStorage()
        fixture.double.refreshArrives = true
        #expect(await fixture.wait { model.isLoaded })
        #expect(!model.isWaitingForStorage)
        await model.waitForRetry()
        await model.close()
        await model.close()

        // Ein Bild der Fläche, das noch nicht geladen ist, hält das Öffnen ebenfalls auf.
        let name = try fixture.store.addBoardAttachment(Support.picture().data, fileExtension: "jpg", boardID: board.id)
        let image = PageElement.image(frame: PageFrame(x: 10, y: 10, width: 80, height: 40), attachment: name)
        try fixture.store.saveBoardElement(BoardElement(element: image, modifiedAt: Date()), boardID: board.id)
        try fixture.makePlaceholder(fixture.store.paths.boardAttachment(try AttachmentName(checking: name), board.id))
        fixture.double.downloadDelay = 5
        let second = BoardModel(boardID: board.id, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next, timing: Support.timing())
        await second.open()
        #expect(!second.isLoaded && second.isWaitingForStorage)
        fixture.double.downloadDelay = 0
        #expect(await fixture.wait { second.isLoaded && second.images[name] != nil })
        await second.close()
        try await Support.remove(fixture.root)
    }

    @Test("Eine Mindmap, deren Knoten noch nicht geladen sind, schreibt weder Thema noch Vorschaubild")
    func mindPending() async throws {
        let fixture = try ProviderFixture()
        let board = try Self.board(fixture, kind: .mindmap)
        // Auf dem anderen Gerät entsteht die Mindmap mit einem Knoten und ihrem Vorschaubild.
        let direct = LibraryService(store: fixture.other)
        let origin = BoardModel(boardID: board.id, service: direct, defaults: Support.defaults(), now: fixture.clock.next)
        await origin.open()
        let originMind = try #require(origin.mind)
        originMind.select(board.id)
        let child = try #require(originMind.addChild(edits: false))
        await origin.flush()
        await origin.close()
        let preview = fixture.store.paths.boardItem(StoragePaths.previewFile, board.id)
        #expect(FileManager.default.fileExists(atPath: preview.path))
        let nodes = fixture.store.paths.board(board.id).appendingPathComponent(StoragePaths.nodesDirectory)
        let listed = try FileManager.default.contentsOfDirectory(atPath: nodes.path).sorted()

        try fixture.makePlaceholder(nodes.appendingPathComponent(child.uuidString + StoragePaths.nodeSuffix))
        try fixture.makePlaceholder(preview)
        fixture.double.downloadDelay = 5
        let model = BoardModel(boardID: board.id, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next, timing: Support.timing())
        await model.open()
        #expect(!model.isLoaded && model.isWaitingForStorage && model.mind == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: nodes.path).sorted() == listed, "kein Thema wird neu angelegt")

        fixture.double.downloadDelay = 0
        #expect(await fixture.wait { model.isLoaded })
        #expect(model.mind?.tree.node(child) != nil)
        // Das Vorschaubild ist da (nur noch nicht geladen): kein Anlass, eines zu schreiben.
        fixture.double.downloadDelay = 5
        #expect(!model.hasChanges)
        await model.close()
        #expect(try Data(contentsOf: preview).isEmpty, "der Platzhalter des Vorschaubilds ist unberührt")

        // Scheitert das Speichern eines Knotens am noch nicht geladenen Stand, bleibt die Änderung stehen und wird nachgeholt.
        fixture.double.downloadDelay = 0
        let again = BoardModel(boardID: board.id, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next, timing: Support.timing())
        await again.open()
        let mind = try #require(again.mind)
        fixture.double.refreshArrives = false
        mind.select(board.id)
        let late = try #require(mind.addChild(edits: false))
        await mind.retrySave()
        fixture.double.refreshArrives = true
        #expect(await fixture.wait { !mind.hasPending })
        #expect(again.errorMessage == nil)
        #expect(FileManager.default.fileExists(atPath: nodes.appendingPathComponent(late.uuidString + StoragePaths.nodeSuffix).path))

        // Bricht das System das Schreiben eines Knotens ab (Wechsel in den Hintergrund), bleibt die Änderung ohne Fehlermeldung
        // stehen, und die Fläche holt sie mit dem erneuten Versuch nach.
        fixture.double.writeInterrupted = true
        let interrupted = try #require(mind.addChild(edits: false))
        await mind.retrySave()
        #expect(mind.hasPending && again.errorMessage == nil)
        #expect(!FileManager.default.fileExists(atPath: nodes.appendingPathComponent(interrupted.uuidString + StoragePaths.nodeSuffix).path))
        fixture.double.writeInterrupted = false
        await again.waitForRetry()
        #expect(await fixture.wait { !mind.hasPending })
        #expect(FileManager.default.fileExists(atPath: nodes.appendingPathComponent(interrupted.uuidString + StoragePaths.nodeSuffix).path))

        // Auch die Prüfung der Ablage wartet am noch nicht geladenen Stand, ohne Fehlermeldung, und behält den bekannten Baum;
        // die nächste Prüfung liest erneut.
        try fixture.makePlaceholder(nodes.appendingPathComponent(late.uuidString + StoragePaths.nodeSuffix))
        fixture.double.downloadDelay = 5
        await again.syncFromStorage()
        #expect(mind.tree.node(late) != nil && again.errorMessage == nil)
        fixture.double.downloadDelay = 0
        await again.syncFromStorage()
        #expect(mind.tree.node(late) != nil && again.errorMessage == nil)
        await again.close()
        try await Support.remove(fixture.root)
    }
}
