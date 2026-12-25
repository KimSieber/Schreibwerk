//
//  QuietFailureTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1, SW-78)
//
//  Zweck: Tests dazu, dass Fehler nicht mehr verschluckt werden: „Noch nicht
//  geladen“ ist nie „leer“ (Suche in Bibliothek und Notiz, Aufträge, Zettel,
//  Whiteboard, Mindmap, Vorschaubilder der Karten, „Erkannter Text“); eine
//  gescheiterte Erkennung legt keinen leeren Text ab; Hintergrundarbeit
//  hält ihr Scheitern im Abgleichprotokoll fest; ein unterbrochenes
//  Herauslösen wird weggeräumt.
//
//  Abhängigkeiten: Testing, PencilKit, SchreibwerkKern, Schreibwerk,
//  ProviderFixture (SyncStateTests), EditorFixture, Support.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

@Suite("Fehler bleiben nicht stumm, „noch nicht geladen“ ist nie „leer“ (SW-78)", .serialized)
@MainActor
struct QuietFailureTests {
    /// Fester Zeitpunkt der Testdaten.
    private static let start = Date(timeIntervalSince1970: 1_767_225_600)
    /// Daten, die keine Zeichnung sind.
    private static let broken = Data("keine Zeichnung".utf8)

    /// Fehler einer Erkennung, die im Test scheitern soll.
    private struct Stop: Error {}

    /// Einträge „fehler“ des Abgleichprotokolls.
    ///
    /// - Parameter log: Protokoll.
    /// - Returns: festgehaltene Fehler.
    private func failures(_ log: SyncLog) throws -> [SyncEvent] {
        log.flush()
        let names = try FileManager.default.contentsOfDirectory(atPath: log.deviceDirectory.path)
        return names.flatMap { SyncLog.read(log.deviceDirectory.appendingPathComponent($0)).events }.filter { $0.kind == "fehler" }
    }

    /// Ein kleines weißes Bild mit einem Wort.
    ///
    /// - Returns: Bild für die Erkennung.
    private func picture() throws -> CGImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 200), format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 600, height: 200))
            ("Zelle" as NSString).draw(at: CGPoint(x: 40, y: 40), withAttributes: [
                .font: UIFont.systemFont(ofSize: 90, weight: .medium), .foregroundColor: UIColor.black,
            ])
        }
        return try #require(image.cgImage)
    }

    @Test("Erkennung: Scheitert sie, ist das Ergebnis „keines“ – nicht „kein Text“")
    func recognitionFails() async throws {
        let image = try picture()
        #expect(await TextRecognizer.recognizeLines(image, perform: { _, _ in throw Stop() }) == nil)
        #expect(await TextRecognizer.recognizeLines(image) != nil)
        let drawing = EditorFixture.sketch.dataRepresentation()
        let page = PageMetadata(paper: .standard, createdAt: Self.start, modifiedAt: Self.start)
        // Aus dem Bild erkannt: Das Scheitern schlägt bis zum Ergebnis durch.
        let failed = await StrokeReader.$engine.withValue(.image) { () -> (tile: Bool, page: Bool) in
            let tile = await SearchIndexer.tileRecognition(drawing: drawing, perform: { _, _ in throw Stop() })
            let whole = await SearchIndexer.recognition(of: page, drawing: drawing, pdf: nil, perform: { _, _ in throw Stop() })
            return (tile == nil, whole == nil)
        }
        #expect(failed.tile && failed.page)
        // Ohne Handschrift gibt es nichts zu erkennen: Das ist ein Ergebnis, auch wenn die Erkennung scheitern würde.
        let empty = await SearchIndexer.recognition(of: page, drawing: nil, pdf: nil, perform: { _, _ in throw Stop() })
        #expect(empty?.text == "")
        let blank = await SearchIndexer.tileRecognition(drawing: PKDrawing().dataRepresentation(), perform: { _, _ in throw Stop() })
        #expect(blank?.text == "")
    }

    @Test("Erkennung: Handschrift, die dieses Gerät nicht lesen kann, bekommt keinen leeren Text; im Protokoll steht, warum")
    func unreadableInkIsNotIndexed() async throws {
        let fixture = try ProviderFixture()
        let store = fixture.store, service = fixture.service
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#1D9E75", now: Self.start)
        let pageID = note.pageIDs[0]
        try Self.broken.write(to: store.paths.pageItem(StoragePaths.drawingFile, note.id, pageID))
        let slip = StickyNote(frame: PageFrame(x: 10, y: 10, width: 160, height: 160), color: .yellow, createdAt: Self.start)
        try store.saveSlip(slip, noteID: note.id, pageID: pageID)
        try store.saveSlipInk(Self.broken, replacing: nil, merge: { $0 }, id: slip.id, noteID: note.id, pageID: pageID)
        let map = try store.createBoard(kind: .mindmap, title: "Karte", coverColorHex: "#378ADD", now: Self.start)
        let tile = TileID(x: 0, y: 0)
        try store.saveTile(Self.broken, summary: TileSummary(bounds: PageFrame(x: 0, y: 0, width: 10, height: 10), strokeCount: 1), boardID: map.id, tile: tile)
        let node = MindNode(parentID: map.id, text: "Ast", modifiedAt: Self.start)
        try store.saveMindNode(node, boardID: map.id)
        try store.saveMindInk(Self.broken, nodeID: node.id, boardID: map.id)

        #expect(await SearchIndexer.indexPage(pageID, noteID: note.id, service: service) == false)
        #expect(await SearchIndexer.indexSlip(slip.id, noteID: note.id, pageID: pageID, service: service) == false)
        #expect(await SearchIndexer.indexTile(tile, boardID: map.id, service: service) == false)
        #expect(await SearchIndexer.indexNode(node.id, boardID: map.id, service: service) == false)
        #expect(try store.loadRecognizedText(noteID: note.id, pageID: pageID) == nil, "kein leerer Text: Die Seite gälte sonst als erkannt")
        #expect(try store.slipTexts(noteID: note.id, pageID: pageID).isEmpty)
        #expect(try store.loadTileText(boardID: map.id, tile: tile) == nil)
        #expect(try store.loadMindInkText(nodeID: node.id, boardID: map.id) == nil)
        let found = try failures(fixture.log).filter { $0.result == "Handschrift nicht erkannt" }
        #expect(found.count == 4)
        #expect(found.contains { $0.path?.hasSuffix(StoragePaths.drawingFile) == true && $0.path?.hasPrefix("Notizen") == true })
        #expect(found.contains { $0.path?.hasSuffix(StoragePaths.nodeInkSuffix) == true })
        try await Support.remove(fixture.root)
    }

    @Test("Karte: Ein Vorschaubild, das noch nicht geladen ist, zeigt „Wird geladen …“ und kommt nach")
    func coverPreview() async throws {
        let fixture = try ProviderFixture()
        let board = try fixture.store.createBoard(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", now: Self.start)
        let none = await BoardCover.read(board.id, service: fixture.service)
        #expect(none.image == nil && !none.isPending, "ein leeres Whiteboard hat kein Bild")
        try fixture.store.saveBoardPreview(Support.picture().data, boardID: board.id)
        let first = await BoardCover.read(board.id, service: fixture.service)
        #expect(first.image != nil && !first.isPending)
        try fixture.makePlaceholder(fixture.store.paths.board(board.id).appendingPathComponent(StoragePaths.previewFile))
        fixture.double.downloadDelay = 60
        let waiting = await BoardCover.read(board.id, service: fixture.service)
        #expect(waiting.image == nil && waiting.isPending, "noch nicht geladen ist nicht „kein Bild“")

        // Die Karte liest erneut, bis das Bild da ist.
        PagePreview.retryInterval = .milliseconds(40)
        defer { PagePreview.retryInterval = .seconds(3) }
        var attempts: [(hasImage: Bool, isPending: Bool)] = []
        let double = fixture.double, id = board.id
        await CoverPreview.load(service: fixture.service, { try $0.loadBoardPreview(id) }, adopt: { image, isPending in
            attempts.append((image != nil, isPending))
            if attempts.count == 2 {
                double.downloadDelay = 0
            }
        })
        #expect(attempts.count == 3)
        #expect(attempts.prefix(2).allSatisfy { !$0.hasImage && $0.isPending })
        #expect(attempts.last?.hasImage == true && attempts.last?.isPending == false)
        Support.render(BoardCover(note: board, stamp: Self.start, service: fixture.service))
        try await Support.remove(fixture.root)
    }

    @Test("Herauslösen: Der Merker des Geräts räumt einen liegen gebliebenen halben Ordner weg – und nur den")
    func unfinishedExtract() async throws {
        let fixture = try ProviderFixture()
        let store = fixture.store, service = fixture.service, defaults = fixture.defaults
        let notebook = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#1D9E75", now: Self.start)
        /// Legt den halben Ordner einer Notiz an, wie ihn ein unterbrochenes Herauslösen hinterlässt.
        ///
        /// - Parameter id: Kennung der Notiz, die entstehen sollte.
        func leaveHalf(_ id: UUID) throws {
            try FileManager.default.createDirectory(at: store.paths.page(id, UUID()), withIntermediateDirectories: true)
            store.files.invalidate()
        }
        /// `true`, wenn es den Ordner der Notiz gibt.
        ///
        /// - Parameter id: Kennung.
        /// - Returns: `true`, wenn der Ordner da ist.
        func exists(_ id: UUID) -> Bool {
            FileManager.default.fileExists(atPath: store.paths.note(id).path)
        }

        // Ein laufender Vorgang wird nicht weggeräumt; scheitert er, verschwindet sein Rest sofort.
        let running = UUID()
        UnfinishedExtract.begin(running, defaults: defaults)
        try leaveHalf(running)
        await UnfinishedExtract.cleanUp(service: service, defaults: defaults)
        #expect(exists(running) && defaults.stringArray(forKey: UnfinishedExtract.key) == [running.uuidString])
        await UnfinishedExtract.end(running, isDone: false, service: service, defaults: defaults)
        #expect(!exists(running) && defaults.stringArray(forKey: UnfinishedExtract.key) == nil)

        // Ein gelungener Vorgang hinterlässt keinen Merker und rührt nichts an.
        let done = UUID()
        UnfinishedExtract.begin(done, defaults: defaults)
        await UnfinishedExtract.end(done, isDone: true, service: service, defaults: defaults)
        #expect(defaults.stringArray(forKey: UnfinishedExtract.key) == nil)

        // Nach einem Neustart: Der Merker nennt einen halben Ordner, eine fertige Notiz und etwas, das es nicht mehr gibt.
        let half = UUID(), gone = UUID()
        try leaveHalf(half)
        defaults.set([half.uuidString, notebook.id.uuidString, gone.uuidString, "keine Kennung"], forKey: UnfinishedExtract.key)
        await LibraryModel(service: service, defaults: defaults).reload()
        #expect(!exists(half) && exists(notebook.id), "die fertige Notiz bleibt")
        #expect(defaults.stringArray(forKey: UnfinishedExtract.key) == ["keine Kennung"], "was erledigt ist, ist vergessen")
        defaults.removeObject(forKey: UnfinishedExtract.key)

        // Lässt sich der Ordner nicht entfernen, bleibt der Merker für den nächsten Versuch; im Protokoll steht es.
        let stuck = UUID()
        try leaveHalf(stuck)
        defaults.set([stuck.uuidString], forKey: UnfinishedExtract.key)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: store.paths.notes.path)
        await UnfinishedExtract.cleanUp(service: service, defaults: defaults)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: store.paths.notes.path)
        #expect(exists(stuck) && defaults.stringArray(forKey: UnfinishedExtract.key) == [stuck.uuidString])
        #expect(try failures(fixture.log).contains { $0.result == "Unfertige Notiz nicht entfernt" && $0.path == "Notizen/\(stuck.uuidString)" })
        store.files.invalidate()
        await UnfinishedExtract.cleanUp(service: service, defaults: defaults)
        #expect(!exists(stuck) && defaults.stringArray(forKey: UnfinishedExtract.key) == nil)

        // Der Editor führt den Merker selbst: Nach einem gelungenen Herauslösen steht nichts mehr da.
        let model = NoteEditorModel(noteID: notebook.id, service: service, defaults: defaults)
        await model.open()
        await model.addPage()
        await model.extractPage(try #require(model.currentPageID), isMove: false)
        #expect(model.extractNotice != nil && defaults.stringArray(forKey: UnfinishedExtract.key) == nil)
        await model.close()
        try await Support.remove(fixture.root)
    }

    @Test("Bibliothek: Die Suche merkt sich ein unvollständiges Ergebnis nicht als vollständig und sucht mit der nächsten Abfrage erneut")
    func librarySearch() async throws {
        let fixture = try ProviderFixture()
        let store = fixture.store
        let note = try store.createNote(kind: .notebook, title: "Garten", coverColorHex: "#1D9E75", now: Self.start)
        // Text und Lage liegen beide da, wie ein anderes Gerät sie ablegt: Die Erkennung im Hintergrund hat hier nichts zu tun.
        try store.saveRecognition(text: "Regenfass aufstellen", layout: RecognizedLayout(drawing: nil, lines: []), noteID: note.id, pageID: note.pageIDs[0])
        let board = try store.createBoard(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", now: Self.start)
        let typed = BoardElement(element: .text(frame: PageFrame(x: 10, y: 10, width: 200, height: 40), text: "Regenfass kaufen"), modifiedAt: Self.start)
        try store.saveBoardElement(typed, boardID: board.id)
        let model = LibraryModel(service: fixture.service, now: fixture.clock.next, defaults: fixture.defaults)
        await model.reload()
        try fixture.makePlaceholder(store.paths.pageItem(StoragePaths.textFile, note.id, note.pageIDs[0]))
        try fixture.makePlaceholder(store.paths.boardElement(typed.id, board.id))
        fixture.double.downloadDelay = 60

        model.searchText = "regenfass"
        await model.runSearch()
        #expect(model.searchHits?.isEmpty == true && model.isSearchIncomplete, "kein Treffer heißt hier nur: noch nicht bekannt")
        model.searchText = "garten"
        await model.runSearch()
        #expect(model.searchHits?.keys.sorted { $0.uuidString < $1.uuidString } == [note.id], "der Titel zählt schon")
        #expect(model.isSearchIncomplete)

        // Die Texte kommen an: Die nächste Abfrage der Bibliothek sucht erneut – ohne weiteres Zutun und ohne eigene Abfrage.
        model.searchText = "regenfass"
        await model.runSearch()
        fixture.double.downloadDelay = 0
        await model.refreshIfChanged()
        #expect(Set(model.searchHits?.keys.map { $0 } ?? []) == [note.id, board.id])
        #expect(!model.isSearchIncomplete)
        model.searchText = ""
        await model.runSearch()
        #expect(model.searchHits == nil && !model.isSearchIncomplete)
        try await Support.remove(fixture.root)
    }

    @Test("Suche in der Notiz: Ist ein Text noch nicht geladen, bleibt die Zahl stehen und wird im üblichen Abstand neu gezählt")
    func noteSearchRetry() async throws {
        let fixture = try ProviderFixture()
        let store = fixture.store
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#1D9E75", now: Self.start)
        let pageID = note.pageIDs[0]
        try store.saveAssignment(Assignment(kind: .own, y: 200, createdAt: Self.start, note: "Milch holen"), noteID: note.id, pageID: pageID)
        try store.saveRecognition(text: "Milch und Brot", layout: RecognizedLayout(drawing: nil, lines: []), noteID: note.id, pageID: pageID)
        NoteEditorModel.retryInterval = .milliseconds(60)
        defer { NoteEditorModel.retryInterval = .seconds(2) }
        let model = NoteEditorModel(noteID: note.id, service: fixture.service, defaults: fixture.defaults)
        await model.open()
        try fixture.makePlaceholder(store.paths.pageItem(StoragePaths.textFile, note.id, pageID))
        fixture.double.downloadDelay = 60
        model.openSearch()
        model.setSearchText("milch", delay: .zero)
        await model.waitForSearch()
        #expect(model.search.total == 0 && model.search.isHit != true, "aus dem halben Stand wird nicht gezählt")
        #expect(model.errorMessage == nil)
        fixture.double.downloadDelay = 0
        await model.waitForSearchRetry()
        #expect(await fixture.wait { model.search.isHit == true })
        #expect(model.search.total == 1, "die Fundstelle am Auftrag")
        model.closeSearch()
        await model.waitForSearchRetry()
        await model.close()
        try await Support.remove(fixture.root)
    }

    @Test("Geöffnete Notiz: Aufträge und Zettel eines anderen Geräts, die noch nicht geladen sind, kommen mit dem nächsten Durchgang")
    func noteSyncReadsAgain() async throws {
        let fixture = try ProviderFixture()
        let store = fixture.store
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#1D9E75", now: Self.start)
        let pageID = note.pageIDs[0]
        let kept = Assignment(kind: .own, y: 100, createdAt: Self.start, note: "bleibt")
        try store.saveAssignment(kept, noteID: note.id, pageID: pageID)
        NoteEditorModel.retryInterval = .milliseconds(60)
        defer { NoteEditorModel.retryInterval = .seconds(2) }
        let model = NoteEditorModel(noteID: note.id, service: fixture.service, defaults: fixture.defaults)
        await model.open()
        #expect(model.assignments.items == [kept])

        // Ein anderes Gerät legt einen Auftrag und einen Zettel an; hier sind sie zunächst Platzhalter.
        let added = Assignment(kind: .delegation, y: 300, createdAt: Self.start.addingTimeInterval(60), note: "Angebot", recipient: "Anna")
        try fixture.other.saveAssignment(added, noteID: note.id, pageID: pageID)
        let slip = StickyNote(frame: PageFrame(x: 10, y: 10, width: 160, height: 160), color: .yellow, createdAt: Self.start.addingTimeInterval(60))
        try fixture.other.saveSlip(slip, noteID: note.id, pageID: pageID)
        try fixture.makePlaceholder(store.paths.assignmentFile(added.id, note.id, pageID))
        try fixture.makePlaceholder(store.paths.pageItem(StoragePaths.slipsDirectory, note.id, pageID).appendingPathComponent(slip.id.uuidString + ".json"))
        fixture.double.downloadDelay = 60
        await model.syncFromStorage()
        #expect(model.assignments.items == [kept], "der gezeigte Stand bleibt, es wird nicht „keine“ daraus")
        #expect(model.slips.items.isEmpty && model.errorMessage == nil)
        #expect(await model.assignments.reload() == false && model.assignments.items == [kept])
        #expect(await model.slips.reload() == false)

        fixture.double.downloadDelay = 0
        await model.syncFromStorage()
        #expect(await fixture.wait { model.assignments.items.count == 2 && model.slips.items.count == 1 })
        #expect(model.assignments.items.map(\.id) == [kept.id, added.id])
        #expect(await model.assignments.reload() && model.slips.items.map(\.id) == [slip.id])
        #expect(await model.slips.reload())
        await model.close()
        try await Support.remove(fixture.root)
    }

    @Test("Neue Seite: Ist die gezeigte Seite nicht lesbar, entsteht sie mit dem Papier der Notiz; ist sie nur noch nicht geladen, wird gewartet")
    func addPageReference() async throws {
        let fixture = try ProviderFixture()
        let store = fixture.store
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#1D9E75", now: Self.start)
        let pageFile = store.paths.pageItem(StoragePaths.pageFile, note.id, note.pageIDs[0])
        NoteEditorModel.retryInterval = .milliseconds(60)
        defer { NoteEditorModel.retryInterval = .seconds(2) }
        let model = NoteEditorModel(noteID: note.id, service: fixture.service, defaults: fixture.defaults)
        await model.open()
        let good = try Data(contentsOf: pageFile)

        // Noch nicht geladen: Es entsteht keine Seite mit irgendeinem Papier, und es gibt keine Fehlermeldung.
        try fixture.makePlaceholder(pageFile)
        fixture.double.downloadDelay = 60
        await model.addPage()
        #expect(model.pageCount == 1 && model.errorMessage == nil)
        #expect(try store.loadNote(note.id).pageIDs.count == 1)
        fixture.double.downloadDelay = 0
        #expect(try store.files.read(pageFile) == good, "die Beschreibung ist angekommen")

        // Nicht lesbar: Die neue Seite entsteht trotzdem, und im Protokoll steht, womit.
        try Data("kaputt".utf8).write(to: pageFile)
        store.files.invalidate()
        await model.addPage()
        #expect(model.pageCount == 2 && model.errorMessage == nil)
        #expect(try failures(fixture.log).contains { ($0.result ?? "").hasPrefix("Papier der Seite nicht lesbar") })
        await model.close()
        try await Support.remove(fixture.root)
    }

    @Test("Abgleich im Hintergrund: Lässt sich der Stand nicht lesen, steht es im Protokoll – ohne Meldung am Bildschirm")
    func syncFailureIsLogged() async throws {
        let fixture = try ProviderFixture()
        let store = fixture.store
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#1D9E75", now: Self.start)
        let board = try store.createBoard(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", now: Self.start)
        let editor = NoteEditorModel(noteID: note.id, service: fixture.service, defaults: fixture.defaults)
        await editor.open()
        let surface = BoardModel(boardID: board.id, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next)
        await surface.open()
        #expect(editor.isLoaded && surface.isLoaded)

        try Data("kaputt".utf8).write(to: store.paths.noteFile(note.id))
        try Data("kaputt und länger".utf8).write(to: store.paths.board(board.id).appendingPathComponent(StoragePaths.boardFile))
        store.files.invalidate()
        await editor.syncFromStorage()
        await surface.syncFromStorage()
        #expect(editor.errorMessage == nil && surface.errorMessage == nil, "ein Durchgang im Hintergrund stört nicht")
        #expect(editor.note?.title == "Heft" && surface.isLoaded, "der gezeigte Stand bleibt")
        let found = try failures(fixture.log).filter { $0.result == "Abgleich nicht gelesen" }
        #expect(found.contains { $0.path == "Notizen/\(note.id.uuidString)/\(StoragePaths.noteFile)" })
        #expect(found.contains { $0.path == "Flaechen/\(board.id.uuidString)" })
        await editor.close()
        await surface.close()
        try await Support.remove(fixture.root)
    }

    @Test("Whiteboard und Mindmap: Sind Texte für die Fundstellen oder Knoten noch nicht geladen, wird gewartet und nachgeholt")
    func boardWaits() async throws {
        let fixture = try ProviderFixture()
        let store = fixture.store
        BoardModel.retryInterval = .milliseconds(60)
        defer { BoardModel.retryInterval = .seconds(2) }

        // Whiteboard, aus der Suche geöffnet: Der Text der Kachel ist noch ein Platzhalter.
        let board = try store.createBoard(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", now: Self.start)
        let tile = TileID(x: 0, y: 0)
        let ink = PKDrawing(strokes: [BoardSupport.stroke(x: 100, y: 100, length: 80)]).dataRepresentation()
        try store.saveTile(ink, summary: TileSummary(bounds: PageFrame(x: 100, y: 100, width: 80, height: 10), strokeCount: 1), boardID: board.id, tile: tile)
        let word = RecognizedWord(text: "Gebirge", frame: PageFrame(x: 100, y: 95, width: 80, height: 20))
        try store.saveTileText("Gebirge", layout: RecognizedLayout(drawing: ink, lines: [RecognizedLine(source: .handwriting, words: [word])]), boardID: board.id, tile: tile)
        try fixture.makePlaceholder(store.paths.tileItem(StoragePaths.textFile, board.id, tile))
        fixture.double.downloadDelay = 60
        let surface = BoardModel(boardID: board.id, service: fixture.service, defaults: fixture.defaults, searchQuery: "gebirge", now: fixture.clock.next)
        await surface.open()
        #expect(!surface.isLoaded && surface.isWaitingForStorage && surface.errorMessage == nil, "ohne den Text gäbe es „keine Fundstelle“")
        fixture.double.downloadDelay = 0
        #expect(await fixture.wait { surface.isLoaded })
        #expect(surface.marks.count == 1 && !surface.isWaitingForStorage)
        await surface.close()

        // Mindmap: Der erkannte Text eines Knotens ist noch ein Platzhalter.
        let map = try store.createBoard(kind: .mindmap, title: "Urlaub", coverColorHex: "#378ADD", now: Self.start)
        let node = MindNode(parentID: map.id, text: "Meer", modifiedAt: Self.start)
        try store.saveMindNode(node, boardID: map.id)
        try store.saveMindInk(ink, nodeID: node.id, boardID: map.id)
        try store.saveMindInkText("Strand", nodeID: node.id, boardID: map.id)
        try fixture.makePlaceholder(store.paths.mindNode(node.id, StoragePaths.nodeTextSuffix, map.id))
        fixture.double.downloadDelay = 60
        let mind = BoardModel(boardID: map.id, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next)
        await mind.open()
        #expect(!mind.isLoaded && mind.isWaitingForStorage && mind.errorMessage == nil)
        fixture.double.downloadDelay = 0
        #expect(await fixture.wait { mind.isLoaded })
        #expect(mind.mind?.inkTexts == [node.id: "Strand"])
        await mind.close()
        try await Support.remove(fixture.root)
    }

    @Test("Vorschaubild und „Erkannter Text“: Was noch nicht geladen ist, wird weder ohne Aufträge gezeichnet noch neu erkannt")
    func previewAndRecognizedText() async throws {
        let fixture = try ProviderFixture()
        let store = fixture.store, service = fixture.service
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#1D9E75", now: Self.start)
        let pageID = note.pageIDs[0]
        let item = Assignment(kind: .own, y: 200, createdAt: Self.start, note: "Angebot")
        try store.saveAssignment(item, noteID: note.id, pageID: pageID)
        try store.saveRecognizedText("Zellkern", noteID: note.id, pageID: pageID)
        let ready = try await PreviewRefresher.renderInputs(for: [pageID], noteID: note.id, service: service)
        #expect(ready.first?.assignments == [item])
        let shown = await RecognizedTextReader.pageEntries(noteID: note.id, pages: [(pageID, 1)], showsNumbers: true, service: service)
        #expect(shown.first?.text == "Zellkern")

        // Der Auftrag ist ein Platzhalter: Ein Vorschaubild ohne sein Zeichen entsteht nicht.
        try fixture.makePlaceholder(store.paths.assignmentFile(item.id, note.id, pageID))
        fixture.double.downloadDelay = 60
        await #expect(throws: StorageError.self) {
            _ = try await PreviewRefresher.renderInputs(for: [pageID], noteID: note.id, service: service)
        }
        fixture.double.downloadDelay = 0
        #expect(try await PreviewRefresher.renderInputs(for: [pageID], noteID: note.id, service: service).first?.assignments == [item])

        // Der erkannte Text ist ein Platzhalter: Er steht als „noch nicht erkannt“ da und wird nicht durch eine neue Erkennung ersetzt.
        try fixture.makePlaceholder(store.paths.pageItem(StoragePaths.textFile, note.id, pageID))
        fixture.double.downloadDelay = 60
        let pending = await RecognizedTextReader.pageEntries(noteID: note.id, pages: [(pageID, 1)], showsNumbers: true, service: service)
        #expect(pending.count == 1 && pending.first?.text == nil)
        #expect(await RecognizedTextReader.recognizePages(noteID: note.id, pageIDs: [pageID], again: false, service: service) == 0)
        fixture.double.downloadDelay = 0
        let after = await RecognizedTextReader.pageEntries(noteID: note.id, pages: [(pageID, 1)], showsNumbers: true, service: service)
        #expect(after.first?.text == "Zellkern", "der Text des anderen Geräts ist unverändert angekommen")
        try await Support.remove(fixture.root)
    }

    @Test("Seitenleiste: Eine Sichtbarkeit ohne gespeicherte Form gilt nicht als ausgeblendet")
    func sidebar() {
        #expect(SidebarState.code(of: .detailOnly) != nil && SidebarState.code(of: .all) != SidebarState.code(of: .detailOnly))
        #expect(SidebarState.isHidden(.detailOnly) && !SidebarState.isHidden(.all) && !SidebarState.isHidden(.doubleColumn))
    }
}
