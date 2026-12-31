//
//  BoardModelTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//  Geändert: 25.12.2026 (v0.6.1: eine nicht lesbare Kachel bleibt erhalten, SW-74)
//
//  Zweck: Prüft den Zustand eines geöffneten Whiteboards und das Zeichnen
//  des belegten Bereichs – Öffnen und Schließen, Kacheln laden, entladen
//  und speichern, Zusammenführen mit dem Stand eines anderen Geräts,
//  Textfelder und Bilder, Fundstellen, gemerkter Ausschnitt, Vorschaubild
//  und Export; dazu eine große erzeugte Fläche (Ladezeit und Speicher).
//
//  Abhängigkeiten: Testing, Foundation, PDFKit, PencilKit, UIKit,
//  SchreibwerkKern, Schreibwerk.
//

import Foundation
import PDFKit
import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

/// Stellvertreter der Zeichenfläche: hält die Striche je Kachel, wie die Fläche sie zeigen würde.
final class BoardSurfaceFake {
    /// Gezeigte Striche je Kachel (Flächenkoordinaten).
    var strokes: [TileID: [PKStroke]] = [:]
    /// Kacheln, auf die sich gemerkte Schritte beziehen.
    var pinned: Set<TileID> = []
    /// Kacheln, die nach dem Zusammenführen ersetzt wurden.
    var merged: [TileID] = []
    /// Kacheln, die entladen werden sollten, je Meldung.
    var hidden: [Set<TileID>] = []
    /// Anzahl der Aufforderungen, laufende Eingaben zu melden.
    var commits = 0

    /// Verbindet den Stellvertreter mit einem Modell.
    ///
    /// - Parameter model: Zustand des Whiteboards.
    func connect(_ model: BoardModel) {
        model.strokesOfTile = { [weak self] tile in
            self?.strokes[tile] ?? []
        }
        model.pinnedTiles = { [weak self] in
            self?.pinned ?? []
        }
        model.showTile = { [weak self, weak model] tile, loaded in
            guard let self, let model else {
                return
            }
            var current = strokes[tile] ?? []
            let known = Set(current.map { BoardInk.mark($0).identity(in: tile) })
            current += loaded.filter { !known.contains(BoardInk.mark($0).identity(in: tile)) }
            strokes[tile] = current
            model.tileShown(tile)
        }
        model.hideTiles = { [weak self, weak model] tiles in
            guard let self, let model else {
                return
            }
            hidden.append(tiles)
            for tile in tiles where model.canHide(tile) {
                strokes[tile] = nil
            }
        }
        model.mergeTile = { [weak self, weak model] tile, _, written in
            guard let self, let model, model.commitIncoming(tile) else {
                return
            }
            strokes[tile] = written
            merged.append(tile)
            model.tileShown(tile)
        }
        model.commitPendingInput = { [weak self] in
            self?.commits += 1
        }
    }
}

/// Ein Whiteboard in einer eigenen Ablage, mit Modell und Stellvertreter der Fläche.
@MainActor
final class BoardFixture {
    /// Bibliothek der Ablage.
    let library: LibraryModel
    /// Wurzelordner der Ablage.
    let root: URL
    /// Kennung des Whiteboards.
    let boardID: UUID
    /// Einstellungen des Geräts.
    let defaults = Support.defaults()
    /// Uhr der Modelle.
    let clock = Clock()
    /// Beschreibungen, die das Modell der Bibliothek gemeldet hat.
    var reported: [NoteMetadata] = []

    /// Legt Ablage und Whiteboard an.
    ///
    /// - Parameter background: Hintergrund des Whiteboards.
    init(background: PaperStyle = .dotted) async throws {
        let made = Support.library()
        library = made.model
        root = made.root
        let board = await made.model.createNote(
            kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", paper: PaperSettings(style: background, format: .a4Portrait), folderID: nil
        )
        boardID = try #require(board).id
    }

    /// Zugang zur Ablage.
    var service: LibraryService {
        library.service
    }

    /// Pfade der Ablage.
    var paths: StoragePaths {
        StoragePaths(root: root)
    }

    /// Legt ein Modell mit Stellvertreter der Fläche an.
    ///
    /// - Parameter query: Suchtext oder `nil`.
    /// - Returns: Modell und Stellvertreter.
    func model(query: String? = nil) -> (model: BoardModel, surface: BoardSurfaceFake) {
        let model = BoardModel(
            boardID: boardID, service: service, defaults: defaults, searchQuery: query, now: clock.next, timing: Support.timing(),
            onBoardChange: { [weak self] in self?.reported.append($0) }
        )
        let surface = BoardSurfaceFake()
        surface.connect(model)
        return (model, surface)
    }

    /// Schreibt eine Kachel von außen – wie ein anderes Gerät.
    ///
    /// - Parameters:
    ///   - strokes: Striche der Kachel in Flächenkoordinaten.
    ///   - tile: Kachel.
    func writeTile(_ strokes: [PKStroke], tile: TileID) async throws {
        let id = boardID
        let data = PKDrawing(strokes: strokes).dataRepresentation()
        let summary = try #require(BoardInk.summary(of: strokes))
        try await service.perform { try $0.saveTile(data, summary: summary, boardID: id, tile: tile) }
    }

    /// Liest die Striche einer Kachel aus der Ablage.
    ///
    /// - Parameter tile: Kachel.
    /// - Returns: Striche; leer, wenn es die Kachel nicht gibt.
    func storedStrokes(_ tile: TileID) async throws -> [PKStroke] {
        let id = boardID
        let data = try await service.perform { try $0.loadTileDrawing(boardID: id, tile: tile) }
        return try data.map { try PKDrawing(data: $0).strokes } ?? []
    }

    /// Wartet, bis eine Bedingung gilt.
    ///
    /// - Parameters:
    ///   - seconds: längste Wartezeit.
    ///   - condition: Bedingung.
    /// - Returns: `true`, wenn die Bedingung innerhalb der Zeit eintrat.
    @discardableResult
    func wait(_ seconds: Double = 5, until condition: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while !condition() {
            if Date() > deadline {
                return false
            }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return true
    }
}

@Suite("Whiteboard: Modell und Zeichner")
@MainActor
struct BoardModelTests {
    /// Größe der Zeichenfläche in den Tests.
    static let viewSize = CGSize(width: 800, height: 1000)

    @Test("Ein leeres Whiteboard öffnet sich, meldet beim Export, dass es leer ist, und bekommt kein Vorschaubild")
    func emptyBoard() async throws {
        let fixture = try await BoardFixture()
        let (model, surface) = fixture.model()
        #expect(model.background == .blank)
        await model.setBackground(.squared)
        await model.close()
        await model.flush()
        #expect(await model.exportPDF() == nil)
        #expect(model.errorMessage == nil)
        model.updateTiles()

        await model.open()
        #expect(model.isLoaded)
        #expect(model.board?.title == "Tafel")
        #expect(model.background == .dotted)
        #expect(model.occupied == nil)
        #expect(model.startCamera == nil)
        #expect(model.startVersion == 1)
        #expect(model.minimumZoom(covered: .none) == BoardCamera.overviewZoom)
        await model.open()
        #expect(model.startVersion == 1)
        model.viewportChanged(.home, viewSize: Self.viewSize)
        model.viewportChanged(.home, viewSize: Self.viewSize)
        #expect(model.wantedTiles.isEmpty)

        #expect(await model.exportPDF() == nil)
        #expect(model.errorMessage?.contains("leer") == true)
        #expect(!model.isExporting)
        model.errorMessage = nil
        #expect(await model.renderInput() == nil)

        await model.setBackground(.dotted)
        #expect(fixture.reported.isEmpty)
        await model.setBackground(.squared)
        #expect(model.background == .squared)
        #expect(fixture.reported.last?.defaultPaper.style == .squared)
        await model.close()
        let id = fixture.boardID
        #expect(try await fixture.service.perform { try $0.loadBoardPreview(id) } == nil)
        #expect(surface.commits > 0)
        #expect(fixture.library.snapshot.note(id)?.kind == .whiteboard)
        try await Support.remove(fixture.root)
    }

    @Test("Geschriebenes liegt je Kachel in der Ablage und steht nach dem Schließen und Öffnen unverändert da")
    func writeAndReopen() async throws {
        let fixture = try await BoardFixture()
        let (model, surface) = fixture.model()
        await model.open()
        model.viewportChanged(.home, viewSize: Self.viewSize)
        model.strokesChanged(in: [])
        #expect(!model.hasChanges)

        let home = TileID(x: 0, y: 0)
        let right = TileID(x: 1, y: 0)
        let first = BoardSupport.stroke(x: 100, y: 100)
        let crossing = BoardSupport.stroke(x: 1000, y: 300, length: 200, created: 1)
        let beyond = BoardSupport.stroke(x: 1100, y: 500, created: 2)
        surface.strokes[home] = [first, crossing]
        surface.strokes[right] = [beyond]
        model.strokesChanged(in: [home, right])
        #expect(model.hasChanges)
        #expect(model.dirtyTiles == [home, right])
        #expect(model.index.strokeCount == 3)
        await model.flush()
        #expect(model.dirtyTiles.isEmpty)
        #expect(try await fixture.storedStrokes(home).count == 2)
        #expect(try await fixture.storedStrokes(right).count == 1)
        let occupied = try #require(model.occupied)
        #expect(occupied.minX < 100 && occupied.maxX > 1199)
        #expect(fixture.reported.last?.occupied?.cgRect == occupied)
        #expect(model.minimumZoom(covered: .none) <= BoardCamera.overviewZoom)

        let camera = BoardCamera(center: CGPoint(x: 400, y: 250), zoom: 1)
        model.viewportChanged(camera, viewSize: Self.viewSize)
        await model.close()
        let id = fixture.boardID
        #expect(try await fixture.service.perform { try $0.loadBoardPreview(id) } != nil)
        #expect(fixture.defaults.string(forKey: PageMemory.key(for: id)) == camera.text)

        let (again, shown) = fixture.model()
        await again.open()
        #expect(again.startCamera == camera)
        #expect(again.occupied == occupied)
        again.viewportChanged(camera, viewSize: Self.viewSize)
        #expect(Set(again.wantedTiles) == [home, right])
        #expect(await fixture.wait { shown.strokes[home]?.count == 2 && shown.strokes[right]?.count == 1 })
        #expect(DrawingMerger.isSame(PKDrawing(strokes: shown.strokes[home] ?? []), PKDrawing(strokes: [first, crossing])))
        #expect(again.tiles[home]?.isShown == true)
        #expect(!again.hasChanges)
        await again.close()
        try await Support.remove(fixture.root)
    }

    @Test("Geladen ist, was im Ausschnitt und knapp daneben liegt; was weit weg liegt, wird entladen")
    func tilesFollowViewport() async throws {
        let fixture = try await BoardFixture()
        let near = TileID(x: 0, y: 0)
        let far = TileID(x: 30, y: -20)
        try await fixture.writeTile([BoardSupport.stroke(x: 100, y: 100)], tile: near)
        try await fixture.writeTile([BoardSupport.stroke(x: 30 * 1024 + 50, y: -20 * 1024 + 50)], tile: far)
        let (model, surface) = fixture.model()
        await model.open()
        #expect(model.index.tiles.count == 2)
        model.viewportChanged(.home, viewSize: Self.viewSize)
        #expect(await fixture.wait { model.tiles[near]?.isShown == true })
        #expect(model.tiles[far] == nil)
        #expect(surface.strokes[far] == nil)
        #expect(!model.canHide(near))

        surface.pinned = [near]
        let away = BoardCamera(center: CGPoint(x: 30 * 1024 + 500, y: -20 * 1024 + 500), zoom: 1)
        model.viewportChanged(away, viewSize: Self.viewSize)
        #expect(await fixture.wait { model.tiles[far]?.isShown == true })
        #expect(model.tiles[near] != nil)
        surface.pinned = []
        model.updateTiles()
        #expect(model.tiles[near] == nil)
        #expect(surface.hidden.last == [near])
        #expect(surface.strokes[near] == nil)
        #expect(model.canHide(near))

        // In der Gesamtansicht liegt alles im Ausschnitt.
        model.viewportChanged(BoardCamera.showingAll(model.occupied, viewSize: Self.viewSize), viewSize: Self.viewSize)
        #expect(await fixture.wait { model.tiles[near]?.isShown == true && model.tiles[far]?.isShown == true })
        try await Support.remove(fixture.root)
    }

    @Test("Hat ein anderes Gerät die Kachel geändert, wird strichweise zusammengeführt statt überschrieben")
    func mergeWithOtherDevice() async throws {
        let fixture = try await BoardFixture()
        let tile = TileID(x: 0, y: 0)
        let mine = BoardSupport.stroke(x: 100, y: 100)
        let theirs = BoardSupport.stroke(x: 100, y: 200, created: 1)
        let added = BoardSupport.stroke(x: 100, y: 300, created: 2)
        try await fixture.writeTile([mine], tile: tile)
        let (model, surface) = fixture.model()
        await model.open()
        model.viewportChanged(.home, viewSize: Self.viewSize)
        #expect(await fixture.wait { model.tiles[tile]?.isShown == true })

        try await fixture.writeTile([mine, theirs], tile: tile)
        surface.strokes[tile] = [mine, added]
        model.strokesChanged(in: [tile])
        await model.flush()
        let stored = try await fixture.storedStrokes(tile)
        #expect(stored.count == 3)
        #expect(surface.merged == [tile])
        #expect(surface.strokes[tile]?.count == 3)
        #expect(model.index.strokeCount == 3)
        #expect(model.tiles[tile]?.isShown == true)

        // Das andere Gerät löscht seinen Strich, hier wird der eigene gelöscht: Beides gilt.
        try await fixture.writeTile([mine, added], tile: tile)
        surface.strokes[tile] = [theirs, added]
        model.strokesChanged(in: [tile])
        await model.flush()
        let after = try await fixture.storedStrokes(tile)
        #expect(after.count == 1)
        #expect(BoardInk.mark(after[0]).isSameStroke(as: BoardInk.mark(added)))
        try await Support.remove(fixture.root)
    }

    @Test("Ein Strich, der in eine nicht geladene Kachel geschoben wird, kommt zu deren Inhalt hinzu")
    func writeIntoUnloadedTile() async throws {
        let fixture = try await BoardFixture()
        let tile = TileID(x: 12, y: 12)
        let stored = BoardSupport.stroke(x: 12 * 1024 + 100, y: 12 * 1024 + 100)
        let pushed = BoardSupport.stroke(x: 12 * 1024 + 100, y: 12 * 1024 + 300, created: 1)
        try await fixture.writeTile([stored], tile: tile)
        let (model, surface) = fixture.model()
        await model.open()
        model.viewportChanged(.home, viewSize: Self.viewSize)
        #expect(model.tiles[tile] == nil)

        surface.strokes[tile] = [pushed]
        model.strokesChanged(in: [tile])
        #expect(model.index.tiles[tile]??.strokeCount == 2)
        await model.flush()
        #expect(try await fixture.storedStrokes(tile).count == 2)
        #expect(await fixture.wait { surface.strokes[tile]?.count == 2 && model.tiles[tile]?.isShown == true })

        // Eine neue Kachel weit draußen, in der noch nichts liegt.
        let fresh = TileID(x: -40, y: 7)
        surface.strokes[fresh] = [BoardSupport.stroke(x: -40 * 1024 + 10, y: 7 * 1024 + 10, created: 3)]
        model.strokesChanged(in: [fresh])
        await model.flush()
        #expect(try await fixture.storedStrokes(fresh).count == 1)
        #expect(await fixture.wait { model.tiles[fresh]?.isShown == true })
        #expect(surface.strokes[fresh]?.count == 1)
        try await Support.remove(fixture.root)
    }

    @Test("Eine leer radierte Kachel verschwindet aus der Ablage; gespeichert wird nach kurzer Zeit von selbst")
    func eraseAndDelayedSave() async throws {
        let fixture = try await BoardFixture()
        let tile = TileID(x: 0, y: 0)
        let (model, surface) = fixture.model()
        await model.open()
        model.viewportChanged(.home, viewSize: Self.viewSize)
        surface.strokes[tile] = [BoardSupport.stroke(x: 10, y: 10)]
        model.strokesChanged(in: [tile])
        let id = fixture.boardID
        #expect(await fixture.wait(4) { fixture.reported.last?.occupied != nil })
        #expect(try await fixture.service.perform { try $0.boardTileIDs(id) } == [tile])
        #expect(await fixture.wait { model.tiles[tile]?.isShown == true })

        surface.strokes[tile] = []
        model.strokesChanged(in: [tile])
        #expect(model.index.tiles.isEmpty)
        await model.flush()
        #expect(try await fixture.service.perform { try $0.boardTileIDs(id) }.isEmpty)
        #expect(model.occupied == nil)
        #expect(fixture.reported.last?.occupied == nil)
        #expect(model.tiles[tile] == nil)
        await model.close()
        #expect(try await fixture.service.perform { try $0.loadBoardPreview(id) } == nil)
        try await Support.remove(fixture.root)
    }

    @Test("Textfelder und Bilder liegen je Element in einer Datei; unbenutzte Bilder räumt das Schließen ab")
    func elements() async throws {
        let fixture = try await BoardFixture()
        let (model, _) = fixture.model()
        await model.open()
        let id = fixture.boardID
        var text = PageElement.text(frame: PageFrame(x: -400, y: 900, width: 240, height: 44), text: "Idee")
        model.updateElements([text])
        #expect(model.elements.count == 1)
        #expect(model.occupied == text.frame.cgRect)
        await model.flush()
        var stored = try await fixture.service.perform { try $0.loadBoardElements(id) }
        #expect(stored.map(\.element) == [text])
        let firstTime = try #require(stored.first?.modifiedAt)

        model.updateElements([text])
        #expect(model.elements.first?.modifiedAt == firstTime)
        text.text = "Idee 2"
        model.updateElements([text])
        #expect((model.elements.first?.modifiedAt ?? firstTime) > firstTime)

        let picture = Support.picture()
        let added = try #require(await model.addImage(picture.data))
        #expect(model.images[added.name] != nil)
        let unused = try #require(await model.addImage(picture.data))
        #expect(await model.addImage(Data([1, 2, 3])) == nil)
        #expect(model.errorMessage != nil)
        model.errorMessage = nil
        let image = PageElement.image(frame: PageFrame(x: 0, y: 0, width: 40, height: 20), attachment: added.name)
        model.updateElements([image, text])
        #expect(model.elements.map(\.id) == [image.id, text.id])
        await model.flush()
        stored = try await fixture.service.perform { try $0.loadBoardElements(id) }
        #expect(Set(stored.map(\.id)) == [image.id, text.id])

        model.updateElements([image])
        await model.close()
        stored = try await fixture.service.perform { try $0.loadBoardElements(id) }
        #expect(stored.map(\.id) == [image.id])
        let files = try FileManager.default.contentsOfDirectory(atPath: fixture.paths.boardAttachments(id).path)
        #expect(files == [added.name])
        #expect(!files.contains(unused.name))

        let (again, _) = fixture.model()
        await again.open()
        #expect(again.elements.map(\.element) == [image])
        #expect(again.images[added.name] != nil)
        #expect(again.elementsVersion == 1)
        let input = try #require(await again.renderInput())
        #expect(input.tiles.isEmpty)
        #expect(input.elements == [image])
        try await Support.remove(fixture.root)
    }

    @Test("Ein Suchtreffer öffnet das Whiteboard an der Fundstelle und markiert sie")
    func searchMarks() async throws {
        let fixture = try await BoardFixture()
        let id = fixture.boardID
        let text = PageElement.text(frame: PageFrame(x: 9000, y: -4000, width: 240, height: 44), text: "Hallo Welt")
        let time = fixture.clock.next()
        try await fixture.service.perform { try $0.saveBoardElement(BoardElement(element: text, modifiedAt: time), boardID: id) }
        fixture.defaults.set(BoardCamera(center: .zero, zoom: 3).text, forKey: PageMemory.key(for: id))

        let (model, _) = fixture.model(query: "welt")
        await model.open()
        #expect(model.marks.count == 1)
        #expect(model.marks.first?.origin == .element(text.id))
        #expect(model.startCamera == BoardCamera(center: CGPoint(x: 9120, y: -3978), zoom: 1))
        #expect(model.marksVersion == 1)
        model.clearMarks()
        #expect(model.marks.isEmpty)
        #expect(model.marksVersion == 2)
        model.clearMarks()
        #expect(model.marksVersion == 2)

        let (other, _) = fixture.model(query: "fehlt")
        await other.open()
        #expect(other.marks.isEmpty)
        #expect(other.startCamera?.zoom == 3)
        try await Support.remove(fixture.root)
    }

    @Test("Der Export schreibt den belegten Bereich mit Rand auf ein Blatt passender Größe")
    func export() async throws {
        let fixture = try await BoardFixture(background: .squared)
        let (model, surface) = fixture.model()
        await model.open()
        model.viewportChanged(.home, viewSize: Self.viewSize)
        let tile = TileID(x: -1, y: 0)
        surface.strokes[tile] = [BoardSupport.stroke(x: -600, y: 200, length: 300)]
        model.strokesChanged(in: [tile])
        model.updateElements([PageElement.text(frame: PageFrame(x: 100, y: 500, width: 240, height: 44), text: "Notiz")])
        let url = try #require(await model.exportPDF())
        #expect(url.lastPathComponent == "Tafel.pdf")
        let document = try #require(PDFDocument(url: url))
        #expect(document.pageCount == 1)
        let occupied = try #require(model.occupied)
        let page = try #require(document.page(at: 0)).bounds(for: .mediaBox).size
        #expect(page.width == (occupied.width + 72).rounded(.up))
        #expect(page.height == (occupied.height + 72).rounded(.up))
        #expect(!model.isExporting)
        #expect(model.errorMessage == nil)
        try await Support.remove(fixture.root)
    }

    @Test("Fehlen einer Kachel die Angaben zu ihrem Inhalt, werden sie beim Laden neu ermittelt; eine nicht lesbare Kachel bleibt erhalten")
    func missingSummary() async throws {
        let fixture = try await BoardFixture()
        let id = fixture.boardID
        let tile = TileID(x: 0, y: 0)
        let empty = TileID(x: 1, y: 0)
        try await fixture.writeTile([BoardSupport.stroke(x: 10, y: 10)], tile: tile)
        try await fixture.writeTile([BoardSupport.stroke(x: 1100, y: 10)], tile: empty)
        try FileManager.default.removeItem(at: fixture.paths.tileItem(StoragePaths.tileFile, id, tile))
        try FileManager.default.removeItem(at: fixture.paths.tileItem(StoragePaths.tileFile, id, empty))
        try Data("kaputt".utf8).write(to: fixture.paths.tileItem(StoragePaths.drawingFile, id, empty))

        let (model, _) = fixture.model()
        await model.open()
        #expect(model.index.tiles.count == 2)
        #expect(model.index.strokeCount == 0)
        model.viewportChanged(.home, viewSize: Self.viewSize)
        #expect(await fixture.wait { model.index.strokeCount == 1 && model.tiles[empty]?.isUnreadable == true })
        await model.flush()
        #expect(try await fixture.service.perform { $0.loadTileSummary(boardID: id, tile: tile) }?.strokeCount == 1)
        // Die Kachel mit der nicht lesbaren Zeichnung wird nicht entfernt (SW-74): Sie bleibt im Verzeichnis und Byte für Byte in der Ablage.
        #expect(model.index.tiles.count == 2)
        #expect(try await fixture.service.perform { try $0.boardTileIDs(id) } == [tile, empty])
        #expect(try Data(contentsOf: fixture.paths.tileItem(StoragePaths.drawingFile, id, empty)) == Data("kaputt".utf8))
        #expect(model.errorMessage?.contains("nicht gelesen werden") == true)
        try await Support.remove(fixture.root)
    }

    @Test("Fehler der Ablage werden gemeldet; Ungespeichertes bleibt vorgemerkt")
    func storageErrors() async throws {
        let fixture = try await BoardFixture()
        let id = fixture.boardID
        let notebook = try #require(await fixture.library.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", paper: .standard, folderID: nil))
        let wrong = BoardModel(boardID: notebook.id, service: fixture.service, defaults: fixture.defaults)
        await wrong.open()
        #expect(!wrong.isLoaded)
        #expect(wrong.errorMessage != nil)
        let missing = BoardModel(boardID: UUID(), service: fixture.service, defaults: fixture.defaults)
        await missing.open()
        #expect(!missing.isLoaded)

        let (model, surface) = fixture.model()
        await model.open()
        model.viewportChanged(.home, viewSize: Self.viewSize)
        let tile = TileID(x: 0, y: 0)
        try Data("x".utf8).write(to: fixture.paths.tiles(id))
        try Data("x".utf8).write(to: fixture.paths.boardElements(id))
        surface.strokes[tile] = [BoardSupport.stroke(x: 10, y: 10)]
        model.strokesChanged(in: [tile])
        let text = PageElement.text(frame: PageFrame(x: 0, y: 0, width: 240, height: 44), text: "Text")
        model.updateElements([text])
        await model.flush()
        #expect(model.errorMessage != nil)
        #expect(model.dirtyTiles == [tile])
        model.errorMessage = nil

        try FileManager.default.removeItem(at: fixture.paths.tiles(id))
        try FileManager.default.removeItem(at: fixture.paths.boardElements(id))
        await model.flush()
        #expect(model.errorMessage == nil)
        #expect(model.dirtyTiles.isEmpty)
        #expect(try await fixture.storedStrokes(tile).count == 1)
        #expect(try await fixture.service.perform { try $0.loadBoardElements(id) }.count == 1)

        try FileManager.default.removeItem(at: fixture.paths.board(id))
        model.updateElements([])
        await model.flush()
        // Der Ordner der Fläche ist fort (woanders gelöscht), hier wurde gerade geändert: Die Fläche bleibt erhalten, ohne Hinweis.
        #expect(model.errorMessage == nil && !model.isGone)
        await model.setBackground(.squared)
        #expect(model.errorMessage == nil && model.background == .squared)
        try await Support.remove(fixture.root)
    }

    @Test("Der Zeichner rechnet Blatt, Auflösung und Muster nach der Größe des Bereichs")
    func rendererRules() {
        let small = BoardRenderer.area(for: CGRect(x: 100, y: 200, width: 400, height: 300))
        #expect(small == CGRect(x: 64, y: 164, width: 472, height: 372))
        #expect(BoardRenderer.sheetScale(for: small) == 1)
        #expect(BoardRenderer.inkScale(for: small) == PDFExporter.inkScale)
        #expect(BoardRenderer.sheetSize(for: CGRect(x: 0, y: 0, width: 400.5, height: 300)) == CGSize(width: 473, height: 372))

        let huge = BoardRenderer.area(for: CGRect(x: -40_000, y: -10_000, width: 80_000, height: 20_000))
        let scale = BoardRenderer.sheetScale(for: huge)
        #expect(abs(huge.width * scale - BoardRenderer.maximumSheetSide) < 0.01)
        let sheet = BoardRenderer.sheetSize(for: CGRect(x: -40_000, y: -10_000, width: 80_000, height: 20_000))
        #expect(sheet.width <= BoardRenderer.maximumSheetSide + 1)
        let ink = BoardRenderer.inkScale(for: huge)
        #expect(ink == 0.5)
        let medium = CGRect(x: 0, y: 0, width: 6000, height: 4000)
        let mediumInk = BoardRenderer.inkScale(for: medium)
        #expect(mediumInk < 3 && mediumInk > 0.5)
        #expect(abs(medium.width * medium.height * mediumInk * mediumInk - BoardRenderer.pixelBudget) < 1000)

        #expect(BoardRenderer.patternStep(for: small, scale: 1) == CGFloat(BoardPattern.step(zoom: 1)))
        let step = BoardRenderer.patternStep(for: huge, scale: scale)
        #expect(huge.width / step <= CGFloat(BoardRenderer.patternLimit))
        #expect(huge.width / (step / 2) > CGFloat(BoardRenderer.patternLimit))

        #expect(BoardRenderer.pieces(of: .null).isEmpty)
        #expect(BoardRenderer.pieces(of: CGRect(x: 0, y: 0, width: 0, height: 10)).isEmpty)
        let pieces = BoardRenderer.pieces(of: CGRect(x: -100, y: 50, width: 2500, height: 1100))
        #expect(pieces.count == 6)
        #expect(abs(pieces.reduce(0) { $0 + $1.width * $1.height } - 2500 * 1100) < 0.5)
        #expect(pieces.reduce(CGRect.null) { $0.union($1) } == CGRect(x: -100, y: 50, width: 2500, height: 1100))
    }

    @Test("Der Zeichner zeichnet Handschrift, Elemente und Muster an ihrer Stelle")
    func rendererDraws() throws {
        let stroke = BoardSupport.stroke(x: 0, y: 0, length: 400)
        let tile = BoardRenderInput.Tile(tile: TileID(x: 0, y: 0), drawing: PKDrawing(strokes: [stroke]).dataRepresentation())
        let broken = BoardRenderInput.Tile(tile: TileID(x: 5, y: 5), drawing: Data([9, 9]))
        let text = PageElement.text(frame: PageFrame(x: 0, y: 200, width: 240, height: 44), text: "Text")
        let outside = PageElement.text(frame: PageFrame(x: 5000, y: 5000, width: 240, height: 44), text: "fern")
        let occupied = CGRect(x: 0, y: -10, width: 400, height: 260)
        for style in [PaperStyle.blank, .dotted, .squared] {
            let input = BoardRenderInput(style: style, occupied: occupied, tiles: [tile, broken], elements: [text, outside], images: [:])
            let image = BoardRenderer.image(input, width: 472)
            #expect(image.size == CGSize(width: 472, height: 332))
            // Mitte des Strichs: Rand 36 nach rechts, 36 + 10 nach unten.
            #expect(Self.brightness(of: image, at: CGPoint(x: 236, y: 46)) < 0.4)
            #expect(Self.brightness(of: image, at: CGPoint(x: 236, y: 120)) > 0.7)
            #expect(BoardRenderer.previewData(input) != nil)
            let pdf = try #require(PDFDocument(data: BoardRenderer.pdfData(input)))
            #expect(pdf.page(at: 0)?.bounds(for: .mediaBox).size == CGSize(width: 472, height: 332))
        }
        let tall = BoardRenderInput(style: .dotted, occupied: CGRect(x: 0, y: 0, width: 100, height: 9000), tiles: [], elements: [], images: [:])
        let picture = BoardRenderer.image(tall, width: 480)
        #expect(picture.size.height == 960)
        #expect(picture.size.width < 20)
    }

    /// Helligkeit eines Bildpunkts.
    ///
    /// - Parameters:
    ///   - image: Bild im Maßstab 1.
    ///   - point: Bildpunkt.
    /// - Returns: Helligkeit von 0 (schwarz) bis 1 (weiß).
    static func brightness(of image: UIImage, at point: CGPoint) -> Double {
        guard let cgImage = image.cgImage else {
            return 1
        }
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        context?.draw(cgImage, in: CGRect(x: -point.x, y: point.y - CGFloat(cgImage.height) + 1, width: CGFloat(cgImage.width), height: CGFloat(cgImage.height)))
        return (Double(pixel[0]) + Double(pixel[1]) + Double(pixel[2])) / 765
    }
}
