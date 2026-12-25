//
//  BoardEditorTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//
//  Zweck: Prüft das Whiteboard oberhalb des Modells – die Vermittlung
//  zwischen Zeichenfläche und Modell, die Ansicht mit ihren Leisten und
//  der kleinen Übersicht, das Einfügen von Bildern, die Einbindung in die
//  Bibliothek (anlegen, Karte, Bereich, Suche, Öffnen an der Fundstelle)
//  und die Texterkennung je Kachel.
//
//  Abhängigkeiten: Testing, Foundation, PencilKit, SwiftUI, UIKit,
//  SchreibwerkKern, WerkDesign, Schreibwerk.
//

import Foundation
import PencilKit
import PhotosUI
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
import WerkDesign
@testable import Schreibwerk

@Suite("Whiteboard: Ansicht und Bibliothek")
@MainActor
struct BoardEditorTests {
    /// Zeichenfläche, Modell und Vermittler eines Whiteboards, verbunden wie in der App.
    ///
    /// - Parameter fixture: Whiteboard in eigener Ablage.
    /// - Returns: Modell, Fläche, Vermittler, Zugang der Oberfläche und Fenster.
    private func connected(_ fixture: BoardFixture) -> (
        model: BoardModel, view: BoardCanvasView, coordinator: BoardCanvas.Coordinator, proxy: CanvasProxy, toolbox: ToolboxStore, window: UIWindow
    ) {
        let model = BoardModel(boardID: fixture.boardID, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next)
        let toolbox = ToolboxStore(defaults: Support.defaults())
        let proxy = CanvasProxy()
        let coordinator = BoardCanvas.Coordinator(model: model, toolbox: toolbox, proxy: proxy)
        let view = BoardCanvasView(frame: .zero)
        view.delegate = coordinator
        proxy.surface = view
        coordinator.connect(view)
        let window = Support.host(view)
        view.layoutIfNeeded()
        return (model, view, coordinator, proxy, toolbox, window)
    }

    @Test("Fläche und Modell arbeiten zusammen: schreiben, speichern, an anderer Stelle weiterschreiben, wieder öffnen")
    func canvasAndModel() async throws {
        let fixture = try await BoardFixture()
        let first = connected(fixture)
        await first.model.open()
        first.coordinator.boardCanvasDidMove(first.view)
        #expect(first.model.viewSize == CGSize(width: 800, height: 1000))

        let near = BoardSupport.stroke(x: 50, y: 50)
        first.view.setStrokesAsUserChange([near])
        #expect(first.model.dirtyTiles == [TileID(x: 0, y: 0)])
        try await Task.sleep(for: .milliseconds(50))
        #expect(first.proxy.canUndo)

        // Am Rand des Belegten weiterschreiben: Die Fläche wächst, ohne dass etwas zu tun wäre.
        let far = BoardSupport.stroke(x: 20_000, y: -15_000, created: 1)
        first.view.show(BoardCamera(center: CGPoint(x: 20_000, y: -15_000), zoom: 1), animated: false)
        first.view.setStrokesAsUserChange([near, far])
        await first.model.flush()
        let occupied = try #require(first.model.occupied)
        #expect(occupied.maxX > 20_000 && occupied.minY < -15_000)
        #expect(first.model.tiles[TileID(x: 19, y: -15)] != nil)

        // Was weit weg liegt und gespeichert ist, gibt die Fläche wieder ab – aber nicht, solange ein Schritt darauf zeigt.
        #expect(first.view.shownTiles.count == 2)
        first.view.undo()
        first.view.redo()
        await first.model.flush()
        first.window.isHidden = true
        await first.model.close()

        let again = connected(fixture)
        defer { again.window.isHidden = true }
        await again.model.open()
        again.coordinator.boardCanvasDidMove(again.view)
        #expect(await fixture.wait { again.view.shownTiles == [TileID(x: 0, y: 0)] })
        #expect(DrawingMerger.isSame(PKDrawing(strokes: again.view.strokes(of: TileID(x: 0, y: 0))), PKDrawing(strokes: [near])))
        again.view.showAll(again.model.occupied, animated: false)
        #expect(await fixture.wait { again.view.shownTiles.count == 2 })
        #expect(again.view.canvas.drawing.strokes.count == 2)
        again.view.showAll(nil, animated: false)
        #expect(await fixture.wait { again.view.shownTiles == [TileID(x: 0, y: 0)] })
        #expect(!again.view.canUndo)
        try await Support.remove(fixture.root)
    }

    @Test("Der Vermittler gibt Ereignisse der Fläche an Modell, Stiftleiste und Oberfläche weiter")
    func coordinator() async throws {
        let fixture = try await BoardFixture()
        let made = connected(fixture)
        defer { made.window.isHidden = true }
        await made.model.open()
        made.coordinator.boardCanvasDidMove(made.view)

        made.view.insertText()
        #expect(made.model.elements.count == 1)
        #expect(made.proxy.selectedElement != nil)
        made.view.elementsView.select(nil)
        #expect(made.proxy.selectedElement == nil)

        made.coordinator.boardCanvas(made.view, didLongPressAt: CGPoint(x: 120, y: 340))
        #expect(made.proxy.isRingShown)
        #expect(made.proxy.ringAnchor?.point == CGPoint(x: 120, y: 340))
        made.proxy.closeRing()

        made.toolbox.update { $0.doubleTapAction = .switchEraser }
        made.coordinator.boardCanvas(made.view, didReceive: .doubleTap)
        #expect(made.toolbox.state.activeTool == .eraser)
        made.toolbox.update { $0.squeezeAction = .showPalette }
        made.coordinator.boardCanvas(made.view, didReceive: .squeeze)
        #expect(made.proxy.isRingShown)
        made.proxy.closeRing()
        made.view.setStrokesAsUserChange([BoardSupport.stroke(x: 10, y: 10)])
        made.toolbox.update { $0.squeezeAction = .undo }
        made.coordinator.boardCanvas(made.view, didReceive: .squeeze)
        #expect(made.view.canvas.drawing.strokes.isEmpty)
        made.toolbox.update { $0.squeezeAction = .none }
        made.coordinator.boardCanvas(made.view, didReceive: .squeeze)

        // Zusammengeführter Stand: Was inzwischen geschrieben wurde, bleibt.
        let tile = TileID(x: 0, y: 0)
        let saved = BoardSupport.stroke(x: 10, y: 100, created: 1)
        let theirs = BoardSupport.stroke(x: 10, y: 200, created: 2)
        let later = BoardSupport.stroke(x: 10, y: 300, created: 3)
        made.view.setStrokesAsUserChange([saved, later])
        BoardCanvas.Coordinator.adoptMerged(tile, captured: [saved], merged: [saved, theirs], on: made.view, model: made.model)
        #expect(made.view.strokes(of: tile).count == 3)
        #expect(made.model.dirtyTiles.contains(tile))
        BoardCanvas.Coordinator.adoptMerged(tile, captured: [saved, theirs, later], merged: [saved, theirs, later], on: made.view, model: made.model)
        #expect(made.view.strokes(of: tile).count == 3)

        // Die Wege des Modells zur Fläche: zusammenführen, Eingabe melden.
        made.model.mergeTile(tile, [saved, theirs, later], [saved])
        #expect(made.view.strokes(of: tile).count == 1)
        made.model.commitPendingInput()
        #expect(!made.model.isElementSelected(), "Ohne gewähltes Element wartet die Übernahme fremder Elemente nicht")
        made.model.hideTiles([tile])
        #expect(made.view.strokes(of: tile).count == 1)

        let query = BoardModel(boardID: fixture.boardID, service: fixture.service, defaults: fixture.defaults, searchQuery: "text")
        _ = query
        made.coordinator.boardCanvasDidTap(made.view)
        #expect(made.model.marks.isEmpty)
        await made.model.flush()
        try await Support.remove(fixture.root)
    }

    @Test("Die Ansicht des Whiteboards baut sich mit Inhalt auf – breit und schmal, mit und ohne Übersicht")
    func editorView() async throws {
        let fixture = try await BoardFixture(background: .squared)
        try await fixture.writeTile([BoardSupport.stroke(x: 100, y: 100), BoardSupport.stroke(x: 300, y: 400, created: 1)], tile: TileID(x: 0, y: 0))
        let id = fixture.boardID
        let text = PageElement.text(frame: PageFrame(x: -200, y: 300, width: 240, height: 44), text: "Hallo Welt")
        let time = fixture.clock.next()
        try await fixture.service.perform { try $0.saveBoardElement(BoardElement(element: text, modifiedAt: time), boardID: id) }

        UserDefaults.standard.removeObject(forKey: BoardEditorView.minimapKey)
        await Support.renderAndWait(
            NavigationStack { BoardEditorView(boardID: id, library: fixture.library) }, size: CGSize(width: 1180, height: 820), milliseconds: 1200
        )
        UserDefaults.standard.set(false, forKey: BoardEditorView.minimapKey)
        await Support.renderAndWait(
            NavigationStack { BoardEditorView(boardID: id, searchQuery: "welt", library: fixture.library) }, size: CGSize(width: 390, height: 844), milliseconds: 1200
        )
        UserDefaults.standard.removeObject(forKey: BoardEditorView.minimapKey)

        var actions: [String] = []
        for (zoom, shown, disabled) in [(1.0, true, false), (0.05, false, true)] {
            Support.render(
                BoardBar(
                    zoom: zoom, isMinimapShown: shown, isDisabled: disabled,
                    goHome: { actions.append("home") }, showAll: { actions.append("all") }, toggleMinimap: { actions.append("map") }
                ),
                size: CGSize(width: 400, height: 80)
            )
        }
        #expect(BoardBar.zoomText(1) == "100 %")
        #expect(BoardBar.zoomText(0.25) == "25 %")
        #expect(BoardBar.zoomText(0.052).hasPrefix("5"))
        #expect(BoardBar.zoomText(0.052).count == 5)

        var moves: [CGPoint] = []
        let occupied = CGRect(x: -500, y: -500, width: 3000, height: 1500)
        Support.render(
            BoardMinimapView(occupied: occupied, visible: CGRect(x: 0, y: 0, width: 800, height: 600)) { moves.append($0) },
            size: CGSize(width: 200, height: 140)
        )
        Support.render(BoardMinimapView(occupied: nil, visible: CGRect(x: 0, y: 0, width: 800, height: 600)) { _ in }, size: CGSize(width: 200, height: 140))
        #expect(BoardMinimapView.valueText(occupied: nil, visible: .zero) == "Leer")
        #expect(BoardMinimapView.valueText(occupied: occupied, visible: CGRect(x: 0, y: 0, width: 10, height: 10)) == "Ausschnitt im belegten Bereich")
        #expect(BoardMinimapView.valueText(occupied: occupied, visible: CGRect(x: 9000, y: 0, width: 10, height: 10)) == "Ausschnitt neben dem belegten Bereich")

        let navigator = BoardNavigator()
        #expect(navigator.request == nil && navigator.version == 0)
        navigator.go(.showAll)
        navigator.go(.center(CGPoint(x: 5, y: 6)))
        #expect(navigator.request == .center(CGPoint(x: 5, y: 6)) && navigator.version == 2)
        try await Support.remove(fixture.root)
    }

    @Test("Die Einbettung der Fläche setzt Hintergrund, Elemente, Fundstellen und gewünschte Ausschnitte")
    func canvasRepresentable() async throws {
        let fixture = try await BoardFixture(background: .dotted)
        let id = fixture.boardID
        let text = PageElement.text(frame: PageFrame(x: 4000, y: 3000, width: 240, height: 44), text: "Hallo Welt")
        let time = fixture.clock.next()
        try await fixture.service.perform { try $0.saveBoardElement(BoardElement(element: text, modifiedAt: time), boardID: id) }
        let model = BoardModel(boardID: id, service: fixture.service, defaults: fixture.defaults, searchQuery: "welt", now: fixture.clock.next)
        let toolbox = ToolboxStore(defaults: Support.defaults())
        let proxy = CanvasProxy()
        let navigator = BoardNavigator()
        let canvas = BoardCanvas(model: model, toolbox: toolbox, proxy: proxy, navigator: navigator, isRulerOn: false, isReadOnly: false)
        let controller = UIHostingController(rootView: canvas)
        let window = Support.window(size: CGSize(width: 800, height: 1000))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        controller.view.layoutIfNeeded()
        await model.open()
        #expect(await fixture.wait { (proxy.surface as? BoardCanvasView)?.marksView.marks.count == 1 })
        let view = try #require(proxy.surface as? BoardCanvasView)
        #expect(view.paperStyle == .dotted)
        #expect(view.elementsView.elements == [text])
        #expect(await fixture.wait { view.visibleRect.contains(text.frame.cgRect) })
        #expect(view.camera.zoom == 1)

        navigator.go(.showAll)
        #expect(await fixture.wait { abs(view.camera.center.x - 4120) < 400 && view.visibleRect.contains(text.frame.cgRect) })
        navigator.go(.home)
        #expect(await fixture.wait { view.visibleRect.contains(CGPoint.zero) })
        navigator.go(.center(CGPoint(x: -700, y: 900)))
        #expect(await fixture.wait { abs(view.camera.center.x + 700) < 1 && abs(view.camera.center.y - 900) < 1 })

        await model.setBackground(.squared)
        #expect(await fixture.wait { view.paperStyle == .squared })
        model.clearMarks()
        #expect(await fixture.wait { view.marksView.marks.isEmpty })
        #expect(await fixture.wait { model.viewSize.width == 800 })
        try await Support.remove(fixture.root)
    }

    @Test("Bilder werden als Anhang des Whiteboards abgelegt und in der Mitte des Ausschnitts eingefügt")
    func insertion() async throws {
        let fixture = try await BoardFixture()
        let made = connected(fixture)
        defer { made.window.isHidden = true }
        await made.model.open()
        let insertion = BoardInsertion(model: made.model, toolbox: made.toolbox, proxy: made.proxy)
        #expect(await insertion.insertImage(Support.picture().data))
        #expect(made.toolbox.state.activeTool == .elements)
        #expect(made.model.elements.count == 1)
        #expect(made.model.elements.first?.element.kind == .image)
        #expect(await !insertion.insertImage(Data([0, 1, 2])))
        made.model.errorMessage = nil
        #expect(await insertion.insertPhoto(PhotosPickerItem(itemIdentifier: "gibt-es-nicht")) == false)
        #expect(made.model.errorMessage == PickedImage.photoFailureText, "das Scheitern wird gemeldet (SW-78)")
        made.model.errorMessage = nil
        await insertion.filePicked(.failure(CocoaError(.userCancelled)))
        #expect(made.model.errorMessage == nil, "Abbrechen ist kein Fehler")
        await insertion.filePicked(.failure(CocoaError(.fileReadNoPermission)))
        #expect(made.model.errorMessage == PickedImage.fileFailureText(CocoaError(.fileReadNoPermission)))
        made.model.errorMessage = nil

        let file = fixture.root.appendingPathComponent("bild.png")
        try Support.picture().data.write(to: file)
        #expect(await insertion.importFile(file))
        #expect(made.model.elements.count == 2)
        #expect(await !insertion.importFile(fixture.root.appendingPathComponent("fehlt.png")))
        #expect(made.model.errorMessage == "Die Datei lässt sich nicht lesen.")
        await insertion.filePicked(.success(file))
        #expect(made.model.elements.count == 3, "eine gewählte Datei wird eingefügt")
        await made.model.close()
        try await Support.remove(fixture.root)
    }

    @Test("Die Bibliothek führt Whiteboards als eigene Art: anlegen, Bereich, Karte, Formular, Duplizieren, Papierkorb")
    func library() async throws {
        let fixture = try await BoardFixture(background: .lined)
        let library = fixture.library
        let board = try #require(library.snapshot.note(fixture.boardID))
        #expect(board.kind == .whiteboard)
        #expect(board.defaultPaper.style == .blank, "ein Whiteboard kennt nur blank, Punkte und Karos")
        #expect(board.pageIDs.isEmpty)
        let unnamed = try #require(await library.createNote(kind: .whiteboard, title: " ", coverColorHex: "#EF9F27", paper: PaperSettings(style: .squared, format: .square), folderID: nil))
        #expect(unnamed.title == "Whiteboard")
        #expect(unnamed.defaultPaper.style == .squared)
        #expect(library.resolvedTitle("", kind: .whiteboard) == "Whiteboard 2")
        #expect(library.resolvedTitle("", kind: .notebook) == "Notizbuch")
        #expect(library.resolvedTitle("", kind: .looseNote) == "Notiz")
        _ = await library.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", paper: .standard, folderID: nil)

        #expect(library.snapshot.count(in: .whiteboards) == 2)
        #expect(library.snapshot.count(in: .all) == 3)
        library.selectedSection = .whiteboards
        #expect(library.visibleNotes.map(\.kind) == [.whiteboard, .whiteboard])
        #expect(LibrarySection.whiteboards.title(in: library.snapshot) == "Whiteboards")
        #expect(LibrarySection.whiteboards.testIdentifier == "section.whiteboards")
        #expect(!LibrarySection.whiteboards.systemImage.isEmpty)
        #expect(Set(NoteKind.allCases.map(\.displayName)).count == NoteKind.allCases.count)
        #expect(Set(NoteKind.allCases.map(\.systemImage)).count == NoteKind.allCases.count)
        #expect(PaperStyle.boardStyles == [.blank, .dotted, .squared])
        #expect(PaperStyle.lined.boardStyle == .blank && PaperStyle.dotted.boardStyle == .dotted)

        await library.updateNote(board.id, title: "Tafel 1", coverColorHex: "#1D9E75", paper: PaperSettings(style: .dotted, format: .a4Portrait), folderID: nil)
        #expect(library.snapshot.note(board.id)?.title == "Tafel 1")
        #expect(library.snapshot.note(board.id)?.defaultPaper.style == .dotted)
        try await fixture.writeTile([BoardSupport.stroke(x: 10, y: 10)], tile: TileID(x: 0, y: 0))
        let copy = try #require(await library.duplicate(board.id))
        #expect(copy.kind == .whiteboard)
        let copyID = copy.id
        #expect(try await fixture.service.perform { try $0.boardTileIDs(copyID) } == [TileID(x: 0, y: 0)])
        await library.setTrashed(copy.id, trashed: true)
        #expect(library.snapshot.count(in: .whiteboards) == 2)
        #expect(library.snapshot.count(in: .trash) == 1)
        await library.deletePermanently(copy.id)
        #expect(!FileManager.default.fileExists(atPath: fixture.paths.board(copyID).path))

        #expect(NoteFormSheet.initialStyle(for: .create(.whiteboard)) == .blank)
        #expect(NoteFormSheet.initialStyle(for: .create(.notebook)) == PaperSettings.standard.style)
        #expect(NoteFormSheet.initialStyle(for: .edit(board)) == PaperSettings.standard.style)
        Support.render(NoteFormSheet(model: library, mode: .create(.whiteboard)))
        Support.render(NoteFormSheet(model: library, mode: .edit(board)))

        // Karte: ohne Vorschaubild die leere Karte, mit Vorschaubild der belegte Bereich.
        #expect(await BoardCover.read(board.id, service: fixture.service).image == nil)
        let model = BoardModel(boardID: board.id, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next)
        await model.open()
        model.updateElements([PageElement.text(frame: PageFrame(x: 0, y: 0, width: 240, height: 44), text: "Karte")])
        await model.close()
        #expect(await BoardCover.read(board.id, service: fixture.service).image != nil)
        library.selectedSection = .all
        await Support.renderAndWait(LibraryView(model: library, app: AppModel(arguments: ["-UITestStorage", "fresh"], defaults: Support.defaults())), size: CGSize(width: 1180, height: 820))
        await Support.renderAndWait(NoteCard(note: board, hit: "Karte", service: fixture.service), size: CGSize(width: 200, height: 260), milliseconds: 300)
        await library.waitForIndexing()
        try await Support.remove(fixture.root)
    }

    @Test("Die Suche findet Textfelder und erkannte Handschrift eines Whiteboards; der Treffer führt mit dem Suchtext hinein")
    func search() async throws {
        let fixture = try await BoardFixture()
        let library = fixture.library
        let id = fixture.boardID
        let text = PageElement.text(frame: PageFrame(x: 0, y: 0, width: 240, height: 44), text: "Projektplan Sommer")
        let time = fixture.clock.next()
        try await fixture.service.perform { try $0.saveBoardElement(BoardElement(element: text, modifiedAt: time), boardID: id) }
        let tile = TileID(x: 3, y: 3)
        try await fixture.writeTile([BoardSupport.stroke(x: 3100, y: 3100)], tile: tile)
        let layout = RecognizedLayout(drawing: nil, lines: [
            RecognizedLine(source: .handwriting, words: [RecognizedWord(text: "Zellwand", frame: PageFrame(x: 3100, y: 3090, width: 90, height: 24))]),
        ])
        try await fixture.service.perform { try $0.saveTileText("Zellwand", layout: layout, boardID: id, tile: tile) }

        library.searchText = "sommer"
        await library.runSearch()
        #expect(library.searchHits?[id]?.pageID == nil)
        #expect(library.hitText(for: id)?.contains("Sommer") == true)
        #expect(library.route(for: id) == NoteRoute(noteID: id, pageID: nil, searchQuery: "sommer"))

        library.searchText = "ZELL"
        await library.runSearch()
        #expect(library.hitText(for: id)?.contains("Zellwand") == true)
        let opened = BoardModel(boardID: id, service: fixture.service, defaults: fixture.defaults, searchQuery: library.route(for: id).searchQuery)
        await opened.open()
        #expect(opened.marks == [SearchMark(frame: PageFrame(x: 3100, y: 3090, width: 90, height: 24), origin: .handwriting)])
        #expect(opened.startCamera?.center == CGPoint(x: 3145, y: 3102))

        library.searchText = "tafel"
        await library.runSearch()
        #expect(library.searchHits?[id] != nil, "der Titel passt")
        #expect(library.hitText(for: id) == nil)
        #expect(library.route(for: id) == NoteRoute(noteID: id, pageID: nil))
        library.searchText = "nirgends"
        await library.runSearch()
        #expect(library.searchHits?[id] == nil)
        #expect(library.route(for: id) == NoteRoute(noteID: id, pageID: nil))
        try await Support.remove(fixture.root)
    }

    @Test("Handschrift wird je Kachel erkannt; die Lage der Wörter steht in Flächenkoordinaten")
    func tileRecognition() async throws {
        let fixture = try await BoardFixture()
        let id = fixture.boardID
        let lines = [TextRecognizer.Line(text: "Hallo Welt", words: [
            TextRecognizer.Word(text: "Hallo", box: CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.5)),
            TextRecognizer.Word(text: "Welt", box: CGRect(x: 0.5, y: 0.2, width: 0.25, height: 0.5)),
        ])]
        let placed = SearchIndexer.boardLines(lines, in: CGRect(x: -2000, y: 5000, width: 400, height: 100))
        #expect(placed.first?.words.first?.frame == PageFrame(x: -1960, y: 5020, width: 120, height: 50))
        #expect(placed.first?.words.last?.frame == PageFrame(x: -1800, y: 5020, width: 100, height: 50))
        #expect(placed.first?.source == .handwriting)
        let withEmpty = SearchIndexer.boardLines(lines + [TextRecognizer.Line(text: "", words: [])], in: CGRect(x: 0, y: 0, width: 100, height: 100))
        #expect(withEmpty.count == 1, "Zeilen ohne Wörter entfallen")

        #expect(await SearchIndexer.tileRecognition(drawing: Data([1, 2, 3])) == nil, "nicht lesbar ist nicht „keine Handschrift“ (SW-78)")
        let nothing = try #require(await SearchIndexer.tileRecognition(drawing: PKDrawing().dataRepresentation()))
        #expect(nothing.text.isEmpty && nothing.layout.lines.isEmpty)
        let drawing = PKDrawing(strokes: [BoardSupport.stroke(x: 9000, y: 9000, length: 300)]).dataRepresentation()
        let recognized = try #require(await SearchIndexer.tileRecognition(drawing: drawing))
        #expect(recognized.layout.matches(drawing: drawing))
        for line in recognized.layout.lines {
            for word in line.words {
                #expect(word.frame.x > 8900 && word.frame.y > 8900)
            }
        }

        let tile = TileID(x: 8, y: 8)
        try await fixture.writeTile([BoardSupport.stroke(x: 9000, y: 9000, length: 300)], tile: tile)
        #expect(try await fixture.service.perform { try $0.tilesNeedingText(id) } == [tile])
        #expect(await SearchIndexer.indexMissingTiles(of: id, service: fixture.service) == 1)
        #expect(try await fixture.service.perform { try $0.tilesNeedingText(id) }.isEmpty)
        #expect(await SearchIndexer.indexMissingTiles(of: id, service: fixture.service) == 0)

        // Die Bibliothek erkennt Whiteboards im Hintergrund mit.
        try await fixture.writeTile([BoardSupport.stroke(x: 100, y: 100)], tile: TileID(x: 0, y: 0))
        fixture.library.startIndexing()
        await fixture.library.waitForIndexing()
        #expect(try await fixture.service.perform { try $0.tilesNeedingText(id) }.isEmpty)
        try await Support.remove(fixture.root)
    }

    @Test("Eine große erzeugte Fläche bleibt beim Öffnen, Verschieben und Zoomen schnell und sparsam")
    func largeBoard() async throws {
        let fixture = try await BoardFixture()
        let id = fixture.boardID
        // 400 Kacheln mit je 60 Strichen: 24 000 Striche auf gut 20 000 × 20 000 Punkt.
        let side = 20
        let perTile = 60
        let service = fixture.service
        for row in 0..<side {
            var batch: [(TileID, Data, TileSummary)] = []
            for column in 0..<side {
                let tile = TileID(x: column - side / 2, y: row - side / 2)
                let origin = BoardGrid.frame(of: tile).origin
                let strokes = (0..<perTile).map { index in
                    BoardSupport.stroke(
                        x: origin.x + 20 + CGFloat(index % 6) * 160, y: origin.y + 30 + CGFloat(index / 6) * 95, length: 120,
                        created: Double(row * side * perTile + column * perTile + index)
                    )
                }
                batch.append((tile, PKDrawing(strokes: strokes).dataRepresentation(), try #require(BoardInk.summary(of: strokes))))
            }
            let rows = batch
            try await service.perform { store in
                for (tile, data, summary) in rows {
                    try store.saveTile(data, summary: summary, boardID: id, tile: tile)
                }
            }
        }

        let memoryBefore = Self.residentMemory()
        let made = connected(fixture)
        defer { made.window.isHidden = true }
        var clock = ContinuousClock().now
        await made.model.open()
        made.coordinator.boardCanvasDidMove(made.view)
        #expect(await fixture.wait(10) { !made.view.shownTiles.isEmpty && made.model.tiles.values.allSatisfy(\.isShown) })
        let openTime = ContinuousClock().now - clock
        #expect(made.model.index.strokeCount == side * side * perTile)
        #expect(openTime < .seconds(2), "Öffnen bis zum ersten Inhalt: \(openTime)")
        #expect(made.view.shownTiles.count <= 12, "bei Zoomstufe 1 ist nur geladen, was im Ausschnitt und knapp daneben liegt")

        // Verschieben: Kacheln kommen und gehen, die Zahl der gezeigten Striche bleibt klein.
        clock = ContinuousClock().now
        for step in 1...8 {
            made.view.show(BoardCamera(center: CGPoint(x: CGFloat(step) * 1000, y: CGFloat(step) * 700), zoom: 1), animated: false)
            #expect(await fixture.wait(10) { made.model.wantedTiles.allSatisfy { made.model.tiles[$0]?.isShown == true } })
        }
        let panTime = (ContinuousClock().now - clock) / 8
        #expect(panTime < .milliseconds(700), "je Schritt beim Verschieben: \(panTime)")
        #expect(made.view.knownStrokes.count <= 20 * perTile)

        // Gesamtansicht: alles liegt im Ausschnitt.
        clock = ContinuousClock().now
        made.view.showAll(made.model.occupied, animated: false)
        #expect(await fixture.wait(30) { made.model.tiles.count == side * side && made.model.tiles.values.allSatisfy(\.isShown) })
        let allTime = ContinuousClock().now - clock
        #expect(made.view.knownStrokes.count == side * side * perTile)
        #expect(allTime < .seconds(12), "Gesamtansicht mit 24 000 Strichen: \(allTime)")
        let memoryAll = Self.residentMemory()
        #expect(memoryAll - memoryBefore < 600 * 1024 * 1024, "Speicher in der Gesamtansicht: \((memoryAll - memoryBefore) / 1024 / 1024) MB")

        // Miniatur der kleinen Übersicht (SW-33): Alle 400 Kacheln werden abseits des Hauptthreads klein gezeichnet;
        // währenddessen bleibt der Hauptthread frei, und danach kostet eine geänderte Kachel nur diese eine.
        var longestPause = Duration.zero
        let ticker = Task { @MainActor in
            var last = ContinuousClock().now
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(5))
                let now = ContinuousClock().now
                longestPause = max(longestPause, now - last)
                last = now
            }
        }
        clock = ContinuousClock().now
        #expect(await made.model.refreshMiniature() == .done)
        let miniatureTime = ContinuousClock().now - clock
        ticker.cancel()
        #expect(made.model.miniature.image != nil)
        #expect(made.model.miniature.pieces.count == side * side)
        #expect(miniatureTime < .seconds(30), "Miniatur der ganzen Fläche: \(miniatureTime)")
        #expect(longestPause < .milliseconds(400), "längste Pause des Hauptthreads beim Zeichnen der Miniatur: \(longestPause)")
        let drawn = made.model.miniature.renderCount
        let changedTile = TileID(x: 0, y: 0)
        let extra = [BoardSupport.stroke(x: 40, y: 40, length: 300, created: 9_999_999)]
        let extraSummary = try #require(BoardInk.summary(of: extra))
        try await service.perform { store in
            try store.saveTile(PKDrawing(strokes: extra).dataRepresentation(), summary: extraSummary, boardID: id, tile: changedTile)
        }
        clock = ContinuousClock().now
        #expect(await made.model.refreshMiniature() == .done)
        let againTime = ContinuousClock().now - clock
        #expect(made.model.miniature.renderCount == drawn + 1, "nur die geänderte Kachel wird neu gezeichnet")
        #expect(againTime < .seconds(2), "Miniatur nach einer Änderung: \(againTime)")
        print("WHITEBOARD-MINIATUR gesamt=\(miniatureTime) laengstePause=\(longestPause) nachAenderung=\(againTime)")

        // Zurück ins Detail: Was nicht mehr gebraucht wird, wird wieder abgegeben.
        made.view.showAll(nil, animated: false)
        // Geladen bleibt, was im Haltebereich liegt (dreifache Breite und Höhe um den Ausschnitt): höchstens 5 × 5 Kacheln.
        #expect(await fixture.wait(10) { made.view.shownTiles.count <= 25 })
        print("WHITEBOARD-LEISTUNG oeffnen=\(openTime) verschieben=\(panTime) gesamt=\(allTime) speicherMB=\((memoryAll - memoryBefore) / 1024 / 1024)")
        await made.model.close()
        try await Support.remove(fixture.root)
    }

    /// Arbeitsspeicher, den die App gerade belegt.
    ///
    /// - Returns: belegter Speicher in Byte; 0, wenn das System ihn nicht nennt.
    static func residentMemory() -> Int64 {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int64(info.resident_size) : 0
    }
}
