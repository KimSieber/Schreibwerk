//
//  UnreadableInkTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1, SW-74)
//
//  Zweck: Tests zum Zustand „nicht lesbar“: Abgelegte Handschrift, die
//  sich auf diesem Gerät nicht lesen lässt, bleibt Byte für Byte erhalten
//  – auf der Seite, in der Kachel des Whiteboards, auf dem Notizzettel und
//  im Knoten der Mindmap. Je Art der Fläche: unlesbare Bytes ablegen,
//  öffnen, schreiben, schließen. Dazu: Meldung einmal je Dokument, eigene
//  ungespeicherte Striche bleiben auf dem Gerät und kommen in die Ablage,
//  sobald die Einheit wieder lesbar ist; Löschen wird verweigert; PDF und
//  Vorschaubild lassen nichts stillschweigend weg.
//
//  Abhängigkeiten: Testing, PencilKit, SwiftUI, SchreibwerkKern, Schreibwerk.
//

import PencilKit
import SchreibwerkKern
import SchreibwerkKernTestSupport
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

@Suite("Unlesbare Handschrift bleibt erhalten (SW-74)")
@MainActor
struct UnreadableInkTests {
    /// Bytes, die keine Zeichnung sind.
    static let broken = Data("keine Zeichnung".utf8)
    /// Größe der Ansicht des Whiteboards.
    static let viewSize = CGSize(width: 800, height: 600)

    /// Textfeld für eine Seite.
    ///
    /// - Returns: Element.
    private static func textBox() -> PageElement {
        PageElement.text(frame: PageFrame(x: 40, y: 40, width: 200, height: 40), text: "getippt")
    }

    /// Datei der Handschrift einer Seite.
    ///
    /// - Parameters:
    ///   - fixture: Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Adresse der Datei.
    private func drawingFile(_ fixture: EditorFixture, _ pageID: UUID) -> URL {
        fixture.store.paths.pageItem(StoragePaths.drawingFile, fixture.note.id, pageID)
    }

    /// Datei der Handschrift eines Notizzettels.
    ///
    /// - Parameters:
    ///   - fixture: Notiz.
    ///   - slipID: Kennung des Zettels.
    /// - Returns: Adresse der Datei.
    private func slipFile(_ fixture: EditorFixture, _ slipID: UUID) -> URL {
        fixture.store.paths.pageItem(StoragePaths.slipsDirectory, fixture.note.id, fixture.note.pageIDs[0])
            .appendingPathComponent(slipID.uuidString + StoragePaths.nodeInkSuffix)
    }

    /// Öffnet die Notiz ein weiteres Mal – wie nach einem Neustart.
    ///
    /// - Parameter fixture: Notiz.
    /// - Returns: neues Modell auf derselben Ablage.
    private func reopen(_ fixture: EditorFixture) async -> NoteEditorModel {
        let model = NoteEditorModel(noteID: fixture.note.id, service: LibraryService(store: fixture.store), defaults: fixture.defaults)
        await model.open()
        return model
    }

    /// Was das Gerät für eine Einheit zurückhält.
    ///
    /// - Parameters:
    ///   - store: Ablage.
    ///   - document: Kennung der Notiz oder Fläche.
    ///   - unit: Name der Einheit.
    /// - Returns: Höhen der Anfangspunkte der zurückgehaltenen Striche.
    private func held(_ store: LibraryStore, _ document: UUID, _ unit: String) -> [Int] {
        SyncSupport.heights(PKDrawing(strokes: InkHold.strokes(store.heldInk, document: document, unit: unit)))
    }

    // MARK: - Was als lesbar gilt

    @Test("Eigene Striche über den Ausgangsstand hinaus: nur Neues zählt, auch wenn der Ausgangsstand einen Strich doppelt führt")
    func ownStrokes() {
        let shared = SyncSupport.stroke(40), mine = SyncSupport.stroke(90)
        #expect(SyncSupport.heights(PKDrawing(strokes: DrawingMerger.own(of: [shared, shared, mine], beyond: [shared, shared]))) == [90])
        #expect(SyncSupport.heights(PKDrawing(strokes: DrawingMerger.own(of: [shared], beyond: []))) == [40])
        #expect(DrawingMerger.own(of: [], beyond: [shared]).isEmpty)
    }

    @Test("Lesbar ist nur, was sicher eine Zeichnung ist: Nullen und fremde Bytes sind keine leere Seite")
    func readable() throws {
        // Was PencilKit selbst schreibt, beginnt mit seiner Kennung – auch die leere und die geleerte Zeichnung.
        let full = PKDrawing(strokes: [SyncSupport.stroke(100), SyncSupport.stroke(200)]).dataRepresentation()
        var emptied = try PKDrawing(data: full)
        emptied.strokes.removeAll()
        for data in [PKDrawing().dataRepresentation(), emptied.dataRepresentation(), full] {
            #expect(data.starts(with: InkHold.signature))
            #expect(InkHold.isReadable(data))
        }
        #expect(InkHold.drawing(full)?.strokes.count == 2)
        #expect(InkHold.drawing(emptied.dataRepresentation())?.strokes.isEmpty == true)

        // PencilKit liest eine Datei nur aus Nullen ohne Fehler als leere Zeichnung; für Schreibwerk ist sie nicht lesbar.
        let zeros = Data(count: full.count)
        #expect((try? PKDrawing(data: zeros))?.strokes.isEmpty == true, "Anlass der strengeren Prüfung")
        #expect(!InkHold.isReadable(zeros))
        #expect(!InkHold.isReadable(Data()))
        #expect(!InkHold.isReadable(Self.broken))
        #expect(!InkHold.isReadable(full.prefix(full.count / 2)), "erst zum Teil angekommen")

        // Auch beim Zusammenführen einer Konfliktkopie zählt ein solcher Stand nicht als leer.
        #expect(DrawingMerger.merge(primary: zeros, other: full) == nil)
        #expect(DrawingMerger.merge(primary: full, other: zeros) == nil)
        #expect(throws: StorageError.self) {
            try PreviewRefresher.drawing(from: zeros)
        }
    }

    // MARK: - Seite

    @Test("Seite: öffnen, schreiben, schließen – die Datei ist unverändert; gemeldet wird einmal")
    func page() async throws {
        let fixture = try EditorFixture()
        let pageID = fixture.note.pageIDs[0]
        let url = drawingFile(fixture, pageID)
        try Self.broken.write(to: url)
        let model = fixture.model
        await model.open()
        #expect(model.isDrawingUnreadable)
        #expect(model.drawing.strokes.isEmpty)
        #expect(model.errorMessage?.contains("Handschrift dieser Seite") == true)
        model.errorMessage = nil

        // Die Seite ist für den Stift gesperrt. Kommt dennoch ein Strich an, bleibt er auf dem Gerät – nicht in der Datei.
        model.drawingChanged(PKDrawing(strokes: [SyncSupport.stroke(100)]))
        await model.flush()
        #expect(try Data(contentsOf: url) == Self.broken)
        #expect(held(fixture.store, fixture.note.id, RemovalLedger.unit(page: pageID)) == [100])
        #expect(model.errorMessage == nil, "einmal je Dokument")

        // Alles Übrige bleibt bearbeitbar: ein Textfeld auf derselben Seite, eine weitere Seite mit Handschrift.
        model.updateElements([Self.textBox()])
        await model.addPage()
        #expect(!model.isDrawingUnreadable)
        model.drawingChanged(EditorFixture.sketch)
        await model.goToPage(0)
        #expect(model.isDrawingUnreadable)
        #expect(model.page?.elements.count == 1)
        #expect(model.errorMessage == nil)
        await model.close()
        #expect(try Data(contentsOf: url) == Self.broken)
        #expect(try SyncSupport.drawing(in: fixture.store, fixture.note.id, model.pageIDs[1]).strokes.count == 1)

        // Nach dem Neustart: weiter gesperrt, der zurückgehaltene Strich ist zu sehen. Kein Vorschaubild ohne die Handschrift.
        let again = await reopen(fixture)
        #expect(again.isDrawingUnreadable)
        #expect(SyncSupport.heights(again.drawing) == [100])
        again.drawingChanged(PKDrawing())
        #expect(held(fixture.store, fixture.note.id, RemovalLedger.unit(page: pageID)).isEmpty, "ohne Striche wird freigegeben")
        await again.close()
        #expect(try Data(contentsOf: url) == Self.broken)
    }

    @Test("Seite: Wird die Datei wieder lesbar, erscheint sie von selbst; Zurückgehaltenes kommt dazu und in die Ablage")
    func pageRecovers() async throws {
        let fixture = try EditorFixture()
        let noteID = fixture.note.id, pageID = fixture.note.pageIDs[0]
        let url = drawingFile(fixture, pageID)
        try Self.broken.write(to: url)
        let model = fixture.model
        await model.open()
        model.drawingChanged(PKDrawing(strokes: [SyncSupport.stroke(100)]))
        let version = model.contentVersion

        // Ein anderer, ebenfalls nicht lesbarer Stand: Es bleibt dabei.
        try Data("ebenfalls keine".utf8).write(to: url)
        await model.syncFromStorage()
        #expect(model.isDrawingUnreadable)
        #expect(try Data(contentsOf: url) == Data("ebenfalls keine".utf8))

        // Ein anderes Gerät schreibt die Datei neu.
        try SyncSupport.write([SyncSupport.stroke(300)], to: fixture.store, noteID, pageID)
        await model.syncFromStorage()
        #expect(!model.isDrawingUnreadable)
        #expect(SyncSupport.heights(model.drawing) == [100, 300])
        #expect(model.contentVersion > version, "die Zeichenfläche zeigt den neuen Stand")
        await model.flush()
        #expect(SyncSupport.heights(try SyncSupport.drawing(in: fixture.store, noteID, pageID)) == [100, 300])
        #expect(held(fixture.store, noteID, RemovalLedger.unit(page: pageID)).isEmpty, "geschrieben und freigegeben")
        await model.close()

        // Wird die Datei entfernt, während die Seite gesperrt ist, gilt sie als leer; das Eigene wird geschrieben.
        try Self.broken.write(to: url)
        let second = await reopen(fixture)
        second.drawingChanged(PKDrawing(strokes: [SyncSupport.stroke(500)]))
        try FileManager.default.removeItem(at: url)
        await second.syncFromStorage()
        #expect(!second.isDrawingUnreadable)
        await second.flush()
        #expect(SyncSupport.heights(try SyncSupport.drawing(in: fixture.store, noteID, pageID)) == [500])
        await second.close()

        // Ohne Zurückgehaltenes wird beim Lesbarwerden nichts geschrieben.
        try Self.broken.write(to: url)
        let third = await reopen(fixture)
        let written = try SyncSupport.write([SyncSupport.stroke(700)], to: fixture.store, noteID, pageID)
        await third.syncFromStorage()
        #expect(SyncSupport.heights(third.drawing) == [700])
        await third.close()
        #expect(try Data(contentsOf: url) == written.dataRepresentation())
    }

    @Test("Seite: Zurückgehaltenes kommt beim nächsten Öffnen dazu, wenn die Datei dann lesbar ist")
    func pageHeldAtLoad() async throws {
        let fixture = try EditorFixture()
        let noteID = fixture.note.id, pageID = fixture.note.pageIDs[0]
        let unit = RemovalLedger.unit(page: pageID)
        try SyncSupport.write([SyncSupport.stroke(300)], to: fixture.store, noteID, pageID)
        InkHold.keep([SyncSupport.stroke(100)], fixture.store.heldInk, document: noteID, unit: unit)
        let model = fixture.model
        await model.open()
        #expect(SyncSupport.heights(model.drawing) == [100, 300])
        await model.close()
        #expect(SyncSupport.heights(try SyncSupport.drawing(in: fixture.store, noteID, pageID)) == [100, 300])
        #expect(held(fixture.store, noteID, unit).isEmpty)

        // Führt die Ablage den Strich schon, wird nur freigegeben.
        InkHold.keep([try #require(try SyncSupport.drawing(in: fixture.store, noteID, pageID).strokes.first)], fixture.store.heldInk, document: noteID, unit: unit)
        let before = try Data(contentsOf: drawingFile(fixture, pageID))
        let again = await reopen(fixture)
        #expect(held(fixture.store, noteID, unit).isEmpty)
        await again.close()
        #expect(try Data(contentsOf: drawingFile(fixture, pageID)) == before)

        // Ohne Zugang zum Zurückgehaltenen bleibt das Eigene nur im Speicher; die Datei bleibt trotzdem unberührt.
        #expect(InkHold.keep([], nil, document: noteID, unit: unit))
        #expect(!InkHold.keep([SyncSupport.stroke(1)], nil, document: noteID, unit: unit))
        #expect(InkHold.strokes(nil, document: noteID, unit: unit).isEmpty)
        try Self.broken.write(to: drawingFile(fixture, pageID))
        let bare = NoteEditorModel(noteID: noteID, service: LibraryService(store: LibraryStore(root: fixture.store.paths.root)), defaults: fixture.defaults)
        await bare.open()
        bare.drawingChanged(PKDrawing(strokes: [SyncSupport.stroke(900)]))
        await bare.close()
        #expect(try Data(contentsOf: drawingFile(fixture, pageID)) == Self.broken)
    }

    @Test("Seite: Ist nur der fremde Stand nicht lesbar, bleibt die eigene ungespeicherte Handschrift auf dem Gerät")
    func pageForeign() async throws {
        let fixture = try EditorFixture()
        let noteID = fixture.note.id, pageID = fixture.note.pageIDs[0]
        let url = drawingFile(fixture, pageID)
        let model = fixture.model
        await model.open()
        model.drawingChanged(PKDrawing(strokes: [SyncSupport.stroke(100)]))
        await model.flush()

        // Es wird gerade geschrieben: Gesperrt wird erst in der Schreibpause, der laufende Strich geht nicht verloren.
        var isIdle = false
        var pending = 0
        model.isCanvasIdle = { isIdle }
        model.onRemoteDrawingPending = { pending += 1 }
        model.drawingChanged(PKDrawing(strokes: model.drawing.strokes + [SyncSupport.stroke(200)]))
        try Self.broken.write(to: url)
        await model.syncFromStorage()
        #expect(pending == 1 && !model.isDrawingUnreadable)
        model.drawingChanged(PKDrawing(strokes: model.drawing.strokes + [SyncSupport.stroke(250)]))
        isIdle = true
        model.mergeRemoteDrawing()
        #expect(model.isDrawingUnreadable)
        #expect(SyncSupport.heights(model.drawing) == [200, 250], "gezeigt wird, was das Gerät zurückhält")
        #expect(held(fixture.store, noteID, RemovalLedger.unit(page: pageID)) == [200, 250])
        #expect(model.errorMessage?.contains("Handschrift dieser Seite") == true)
        await model.flush()
        await model.close()
        #expect(try Data(contentsOf: url) == Self.broken)

        // Beim Speichern während des Schreibens: Auch hier wartet die Sperre auf die Schreibpause.
        try SyncSupport.write([SyncSupport.stroke(100)], to: fixture.store, noteID, pageID)
        let second = await reopen(fixture)
        #expect(SyncSupport.heights(second.drawing) == [100, 200, 250])
        await second.flush()
        var secondIdle = false
        second.isCanvasIdle = { secondIdle }
        second.onRemoteDrawingPending = { pending += 1 }
        second.drawingChanged(PKDrawing(strokes: second.drawing.strokes + [SyncSupport.stroke(400)]))
        try Self.broken.write(to: url)
        try await Task.sleep(for: .milliseconds(1400))
        #expect(!second.isDrawingUnreadable && pending == 2)
        secondIdle = true
        await second.flush()
        #expect(second.isDrawingUnreadable)
        #expect(SyncSupport.heights(second.drawing) == [400])
        await second.close()
        #expect(try Data(contentsOf: url) == Self.broken)
    }

    @Test("Seite: PDF mit Meldung, kein Vorschaubild ohne die Handschrift, Protokolleinträge")
    func pageExportAndPreview() async throws {
        let root = Support.emptyDirectory()
        let device = SyncDevice(id: "iPad-TEST0001", model: "iPad", system: "27.2", version: "0.6.1", build: "16")
        let log = SyncLog(root: root, device: device, isEnabled: true)
        let store = LibraryStore(
            root: root, files: FileAccess(log: log), previewLedger: PreviewLedger(directory: Support.emptyDirectory()),
            heldInk: HeldInk(directory: Support.emptyDirectory())
        )
        try store.prepare(now: Date())
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#1D9E75", now: Date(timeIntervalSince1970: 1_767_225_600))
        let pageID = note.pageIDs[0]
        let service = LibraryService(store: store)
        let model = NoteEditorModel(noteID: note.id, service: service, defaults: Support.defaults())
        await model.open()
        let slip = try #require(model.slips.add(.yellow, at: CGPoint(x: 300, y: 300), on: PageSize(PaperFormat.a4Portrait.size)))
        model.slips.setDrawing(PKDrawing(strokes: [SyncSupport.stroke(40)]), of: slip.id)
        await model.close()
        try Self.broken.write(to: store.paths.pageItem(StoragePaths.drawingFile, note.id, pageID))
        let slipURL = store.paths.pageItem(StoragePaths.slipsDirectory, note.id, pageID).appendingPathComponent(slip.id.uuidString + StoragePaths.nodeInkSuffix)
        try Self.broken.write(to: slipURL)

        let again = NoteEditorModel(noteID: note.id, service: service, defaults: Support.defaults())
        await again.open()
        #expect(again.isDrawingUnreadable && again.slips.items.first?.isInkUnreadable == true)
        again.errorMessage = nil
        let url = try #require(await again.exportPDF())
        #expect(FileManager.default.fileExists(atPath: url.path), "exportiert wird, was lesbar ist")
        #expect(again.errorMessage?.contains("Im PDF fehlt Handschrift") == true)
        try? FileManager.default.removeItem(at: url)

        // Die Seite wird geändert: Ihr Vorschaubild wird dennoch nicht ohne die Handschrift neu gezeichnet.
        try? FileManager.default.removeItem(at: store.paths.pageItem(StoragePaths.previewFile, note.id, pageID))
        again.updateElements([Self.textBox()])
        await again.flush()
        #expect(!FileManager.default.fileExists(atPath: store.paths.pageItem(StoragePaths.previewFile, note.id, pageID).path))
        #expect(await PreviewRefresher.refresh(note, service: service) == 0)
        let inputs = try await PreviewRefresher.renderInputs(for: [pageID], noteID: note.id, service: service)
        #expect(inputs.first?.isInkUnreadable == true && inputs.first?.drawing == nil)
        await again.close()

        log.flush()
        let name = try #require(try FileManager.default.contentsOfDirectory(atPath: log.deviceDirectory.path).first)
        let events = SyncLog.read(log.deviceDirectory.appendingPathComponent(name)).events
        #expect(events.contains { $0.result == "nicht lesbar" && $0.path?.hasSuffix(StoragePaths.drawingFile) == true })
        #expect(events.contains { $0.result == "nicht lesbar" && $0.path?.hasSuffix(StoragePaths.nodeInkSuffix) == true })
        #expect(events.contains { $0.result == "nicht lesbar" && $0.detail?.contains("PDF") == true })
        #expect(events.contains { $0.result == "nicht gezeichnet" && $0.kind == "entscheidung" })
        #expect(events.contains { $0.result == "nicht gezeichnet" && $0.kind == "miniatur" })
        try await Support.remove(root)
    }

    @Test("Blatt: Auf einer nicht lesbaren Seite ruhen Stift und Auswahllinie; der Hinweis steht da")
    func pageView() async throws {
        let stage = SelectionStage(tool: .pen)
        defer { stage.window.isHidden = true }
        #expect(stage.view.canvas.drawingGestureRecognizer.isEnabled)
        stage.view.isInkLocked = true
        #expect(!stage.view.canvas.drawingGestureRecognizer.isEnabled)
        var state = ToolboxState.standard()
        state.select(.lasso)
        stage.view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(!stage.view.selection.isLassoOn)
        stage.view.isInkLocked = false
        #expect(stage.view.selection.isLassoOn)
        Support.render(UnreadableHint(), size: CGSize(width: 600, height: 120))

        // Im Editor: Die Seite öffnet mit Hinweis, ohne Lupenleiste.
        let made = Support.library()
        let note = try #require(await made.model.createNote(
            kind: .looseNote, title: "Zettel", coverColorHex: "#378ADD", paper: PaperSettings(style: .blank, format: .a4Portrait), folderID: nil
        ))
        let url = StoragePaths(root: made.root).pageItem(StoragePaths.drawingFile, note.id, note.pageIDs[0])
        try Self.broken.write(to: url)
        await Support.renderAndWait(NavigationStack { NoteEditorView(noteID: note.id, library: made.model) })
        #expect(try Data(contentsOf: url) == Self.broken)
        try await Support.remove(made.root)
    }

    // MARK: - Notizzettel

    /// Notiz mit einem beschriebenen Zettel, dessen Datei danach unlesbare Bytes trägt.
    ///
    /// - Returns: Notiz, Kennung des Zettels und Adresse der Datei.
    private func brokenSlip() async throws -> (fixture: EditorFixture, slipID: UUID, url: URL) {
        let fixture = try EditorFixture()
        await fixture.model.open()
        let slip = try #require(fixture.model.slips.add(.yellow, at: CGPoint(x: 300, y: 300), on: PageSize(PaperFormat.a4Portrait.size)))
        fixture.model.slips.setDrawing(PKDrawing(strokes: [SyncSupport.stroke(40)]), of: slip.id)
        await fixture.model.flush()
        await fixture.model.close()
        let url = slipFile(fixture, slip.id)
        try Self.broken.write(to: url)
        return (fixture, slip.id, url)
    }

    @Test("Notizzettel: öffnen, schreiben, schließen – die Datei ist unverändert; Löschen wird verweigert")
    func slip() async throws {
        let (fixture, slipID, url) = try await brokenSlip()
        let noteID = fixture.note.id
        let again = await reopen(fixture)
        let board = again.slips
        #expect(board.items.first?.isInkUnreadable == true)
        #expect(again.errorMessage?.contains("Notizzettels") == true)
        again.errorMessage = nil

        // Der Zettel bekommt die Schreibfläche nicht; kommt dennoch ein Strich an, bleibt er auf dem Gerät.
        var steps = 0
        board.onStep = { _ in steps += 1 }
        board.setDrawing(PKDrawing(strokes: [SyncSupport.stroke(60)]), of: slipID)
        #expect(steps == 0)
        await again.flush()
        #expect(try Data(contentsOf: url) == Self.broken)
        #expect(held(fixture.store, noteID, RemovalLedger.unit(slip: slipID)) == [60])

        // Löschen wird verweigert; Lage und Farbe bleiben änderbar; kein Schritt der Rückgängig-Folge nimmt den Zettel weg.
        board.remove(slipID)
        #expect(board.items.count == 1 && again.errorMessage?.contains("nicht löschen") == true)
        again.errorMessage = nil
        let before = try #require(board.item(slipID))
        board.update(slipID) { $0.color = .orange }
        #expect(board.item(slipID)?.note.color == .orange && board.item(slipID)?.isInkUnreadable == true)
        board.apply(SlipStep(before: nil, after: before), isUndo: true)
        #expect(board.items.count == 1)
        var replaced = before
        replaced.isInkUnreadable = false
        replaced.drawing = PKDrawing(strokes: [SyncSupport.stroke(80)])
        board.apply(SlipStep(before: before, after: replaced), isUndo: false)
        #expect(board.item(slipID)?.isInkUnreadable == true && SyncSupport.heights(board.item(slipID)?.drawing ?? PKDrawing()) == [60])
        await again.flush()
        #expect(try Data(contentsOf: url) == Self.broken)
        #expect(again.errorMessage == nil, "einmal je Dokument")

        // Ein anderes Gerät schreibt die Handschrift neu: Sie erscheint, das Zurückgehaltene kommt dazu und in die Ablage.
        let other = LibraryStore(root: fixture.store.paths.root)
        try other.files.write(PKDrawing(strokes: [SyncSupport.stroke(40)]).dataRepresentation(), to: url)
        await board.reload()
        #expect(board.item(slipID)?.isInkUnreadable == false)
        #expect(SyncSupport.heights(board.item(slipID)?.drawing ?? PKDrawing()) == [40, 60])
        await again.flush()
        #expect(SyncSupport.heights(try PKDrawing(data: Data(contentsOf: url))) == [40, 60])
        #expect(held(fixture.store, noteID, RemovalLedger.unit(slip: slipID)).isEmpty)
        await again.close()
    }

    @Test("Notizzettel: Zurückgehaltenes kommt beim Öffnen dazu; ein fremder nicht lesbarer Stand sperrt den Zettel")
    func slipForeign() async throws {
        let (fixture, slipID, url) = try await brokenSlip()
        let noteID = fixture.note.id
        let unit = RemovalLedger.unit(slip: slipID)
        let other = LibraryStore(root: fixture.store.paths.root)
        // Lesbarer Stand und Zurückgehaltenes beim Öffnen: zusammen gezeigt und geschrieben.
        try other.files.write(PKDrawing(strokes: [SyncSupport.stroke(40)]).dataRepresentation(), to: url)
        InkHold.keep([SyncSupport.stroke(60)], fixture.store.heldInk, document: noteID, unit: unit)
        let model = await reopen(fixture)
        let board = model.slips
        #expect(SyncSupport.heights(board.item(slipID)?.drawing ?? PKDrawing()) == [40, 60])
        await model.flush()
        #expect(SyncSupport.heights(try PKDrawing(data: Data(contentsOf: url))) == [40, 60])
        #expect(held(fixture.store, noteID, unit).isEmpty)
        // Führt die Ablage das Zurückgehaltene schon, wird nur freigegeben.
        InkHold.keep([try #require(try PKDrawing(data: Data(contentsOf: url)).strokes.last)], fixture.store.heldInk, document: noteID, unit: unit)
        let known = await reopen(fixture)
        #expect(held(fixture.store, noteID, unit).isEmpty)
        await known.close()

        // Beim Speichern liegt dort ein Stand, der sich nicht lesen lässt: Er bleibt; das Eigene hält das Gerät zurück.
        board.setDrawing(PKDrawing(strokes: board.items[0].drawing.strokes + [SyncSupport.stroke(80)]), of: slipID)
        try Self.broken.write(to: url)
        await model.flush()
        #expect(try Data(contentsOf: url) == Self.broken)
        #expect(board.item(slipID)?.isInkUnreadable == true)
        #expect(held(fixture.store, noteID, unit) == [80])
        #expect(model.errorMessage?.contains("Notizzettels") == true)
        await board.reload()
        #expect(board.item(slipID)?.isInkUnreadable == true && held(fixture.store, noteID, unit) == [80])

        // Wieder lesbar; danach beim Abgleich (nicht beim Speichern) nicht lesbar.
        try other.files.write(PKDrawing(strokes: [SyncSupport.stroke(40)]).dataRepresentation(), to: url)
        await board.reload()
        await model.flush()
        #expect(SyncSupport.heights(try PKDrawing(data: Data(contentsOf: url))) == [40, 80])
        board.setDrawing(PKDrawing(strokes: board.items[0].drawing.strokes + [SyncSupport.stroke(90)]), of: slipID)
        try Self.broken.write(to: url)
        await board.reload()
        #expect(board.item(slipID)?.isInkUnreadable == true && held(fixture.store, noteID, unit) == [90])
        await model.close()
        #expect(try Data(contentsOf: url) == Self.broken)
    }

    @Test("Notizzettel auf dem Blatt: Zeichen statt Schreibfläche; die Schreibfläche verlässt einen Zettel, der unlesbar wird")
    func slipView() async throws {
        let (fixture, slipID, url) = try await brokenSlip()
        let other = LibraryStore(root: fixture.store.paths.root)
        try other.files.write(PKDrawing(strokes: [SyncSupport.stroke(40)]).dataRepresentation(), to: url)
        let model = await reopen(fixture)
        let stage = SelectionStage(tool: .pen)
        defer { stage.window.isHidden = true }
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = false
        stage.view.apply(state, isRulerOn: false, isReadOnly: false)
        stage.view.showSlips(model.slips)
        stage.settle()
        let slips = stage.view.slipsView, pen = stage.view.slipsView.pen
        let inside = stage.content(CGPoint(x: 300, y: 300))
        #expect(slips.hitTest(inside, with: nil)?.isDescendant(of: pen.pane) == true && pen.slipID == slipID)
        #expect(slips.views[slipID]?.unreadableMark.isHidden == true)

        try Self.broken.write(to: url)
        await model.slips.reload()
        stage.view.showSlips(model.slips)
        stage.settle()
        #expect(pen.slipID == nil, "die Schreibfläche verlässt den Zettel")
        #expect(slips.views[slipID]?.unreadableMark.isHidden == false)
        #expect(slips.views[slipID]?.body.accessibilityValue?.contains("nicht lesbar") == true)
        #expect(slips.hitTest(inside, with: nil) === slips.views[slipID] && pen.slipID == nil)
        await model.close()
    }

    // MARK: - Kachel

    @Test("Kachel: öffnen, schreiben, schließen – die Datei ist unverändert, die Kachel bleibt; wieder lesbar kommt alles zusammen")
    func tile() async throws {
        let fixture = try await BoardFixture()
        let store = fixture.service.heldInk
        let id = fixture.boardID
        let tile = TileID(x: 0, y: 0)
        let unit = RemovalLedger.unit(tile: tile)
        try await fixture.writeTile([BoardSupport.stroke(x: 10, y: 10)], tile: tile)
        let url = fixture.paths.tileItem(StoragePaths.drawingFile, id, tile)
        try Self.broken.write(to: url)
        let (model, surface) = fixture.model()
        await model.open()
        model.viewportChanged(.home, viewSize: Self.viewSize)
        #expect(await fixture.wait { model.tiles[tile]?.isUnreadable == true })
        #expect(model.errorMessage?.contains("Teil der Handschrift") == true)
        model.errorMessage = nil
        #expect((surface.strokes[tile] ?? []).isEmpty)

        // Eine einzelne Kachel lässt sich nicht sperren: Was dort geschrieben wird, hält das Gerät zurück.
        let own = BoardSupport.stroke(x: 200, y: 200, created: 5)
        surface.strokes[tile, default: []].append(own)
        model.strokesChanged(in: [tile])
        await model.flush()
        #expect(try Data(contentsOf: url) == Self.broken)
        #expect(InkHold.strokes(store, document: id, unit: unit).count == 1)
        #expect(model.index.tiles[tile] != nil)
        #expect(model.errorMessage == nil, "einmal je Dokument")

        // PDF mit Meldung; kein Vorschaubild ohne die Handschrift.
        let pdf = try #require(await model.exportPDF())
        #expect(model.errorMessage?.contains("Im PDF fehlt Handschrift") == true)
        model.errorMessage = nil
        try? FileManager.default.removeItem(at: pdf)
        let input = try #require(await model.renderInput())
        #expect(BoardRenderer.unreadableTiles(in: input) == [tile])
        await model.close()
        #expect(try Data(contentsOf: url) == Self.broken)
        #expect(try await fixture.service.perform { try $0.loadBoardPreview(id) } == nil)

        // Nach dem Neustart: weiter nicht lesbar, der zurückgehaltene Strich ist zu sehen.
        let (again, shown) = fixture.model()
        await again.open()
        again.viewportChanged(.home, viewSize: Self.viewSize)
        #expect(await fixture.wait { again.tiles[tile]?.isUnreadable == true && shown.strokes[tile]?.count == 1 })

        // Ein anderer, ebenfalls nicht lesbarer Stand: Es bleibt dabei.
        try await Task.sleep(for: .milliseconds(1100))
        try Data(count: 4096).write(to: url)
        await again.syncFromStorage()
        #expect(again.tiles[tile]?.isUnreadable == true)

        // Ein anderes Gerät schreibt die Kachel neu: Sie erscheint von selbst, das Zurückgehaltene kommt dazu und in die Ablage.
        try await Task.sleep(for: .milliseconds(1100))
        try await fixture.writeTile([BoardSupport.stroke(x: 10, y: 10), BoardSupport.stroke(x: 400, y: 400, created: 9)], tile: tile)
        await again.syncFromStorage()
        #expect(await fixture.wait { again.tiles[tile]?.isUnreadable == false && shown.strokes[tile]?.count == 3 })
        await again.flush()
        #expect(try await fixture.storedStrokes(tile).count == 3)
        #expect(InkHold.strokes(store, document: id, unit: unit).isEmpty)
        await again.close()
        try await Support.remove(fixture.root)
    }

    @Test("Kachel: Ein fremder nicht lesbarer Stand sperrt sie beim Speichern und beim Abgleich; eigene Striche bleiben auf dem Gerät")
    func tileForeign() async throws {
        let fixture = try await BoardFixture()
        let store = fixture.service.heldInk
        let id = fixture.boardID
        let tile = TileID(x: 0, y: 0)
        let unit = RemovalLedger.unit(tile: tile)
        let base = BoardSupport.stroke(x: 10, y: 10)
        try await fixture.writeTile([base], tile: tile)
        let url = fixture.paths.tileItem(StoragePaths.drawingFile, id, tile)
        let (model, surface) = fixture.model()
        await model.open()
        model.viewportChanged(.home, viewSize: Self.viewSize)
        #expect(await fixture.wait { surface.strokes[tile]?.count == 1 })

        // Beim Speichern: Der Nutzer hat geschrieben, inzwischen liegt dort ein Stand, der sich nicht lesen lässt.
        try Self.broken.write(to: url)
        surface.strokes[tile, default: []].append(BoardSupport.stroke(x: 200, y: 200, created: 5))
        model.strokesChanged(in: [tile])
        await model.flush()
        #expect(try Data(contentsOf: url) == Self.broken)
        #expect(model.tiles[tile]?.isUnreadable == true)
        #expect(surface.strokes[tile]?.count == 1, "die Fläche zeigt für die Kachel nur noch das Eigene")
        #expect(InkHold.strokes(store, document: id, unit: unit).count == 1)
        #expect(model.errorMessage?.contains("Teil der Handschrift") == true)

        // Die Kachel wird in der Ablage entfernt: Das Zurückgehaltene wird als neue Kachel geschrieben.
        try FileManager.default.removeItem(at: fixture.paths.tile(id, tile))
        await model.syncFromStorage()
        #expect(await fixture.wait { model.tiles[tile]?.isUnreadable != true })
        await model.flush()
        #expect(try await fixture.storedStrokes(tile).count == 1)
        #expect(InkHold.strokes(store, document: id, unit: unit).isEmpty)

        // Beim Abgleich: Nichts ist ungespeichert, der fremde Stand ist nicht lesbar.
        try await Task.sleep(for: .milliseconds(1100))
        try Self.broken.write(to: url)
        await model.syncFromStorage()
        #expect(model.tiles[tile]?.isUnreadable == true)
        #expect((surface.strokes[tile] ?? []).isEmpty)
        await model.close()
        #expect(try Data(contentsOf: url) == Self.broken)
        try await Support.remove(fixture.root)
    }

    @Test("Kachel: In eine noch nicht geladene, nicht lesbare Kachel Geschriebenes bleibt auf dem Gerät; Zurückgehaltenes ohne Kachel erscheint wieder")
    func tileUnloaded() async throws {
        let fixture = try await BoardFixture()
        let store = fixture.service.heldInk
        let id = fixture.boardID
        let far = TileID(x: 4, y: 4)
        try await fixture.writeTile([BoardSupport.stroke(x: 4200, y: 4200)], tile: far)
        let url = fixture.paths.tileItem(StoragePaths.drawingFile, id, far)
        try Self.broken.write(to: url)
        let (model, surface) = fixture.model()
        await model.open()
        model.viewportChanged(.home, viewSize: Self.viewSize)
        // Der Strich beginnt in der fernen Kachel, bevor ihr Inhalt gelesen ist.
        surface.strokes[far, default: []].append(BoardSupport.stroke(x: 4300, y: 4300, created: 3))
        model.strokesChanged(in: [far])
        #expect(await fixture.wait { model.tiles[far]?.isUnreadable == true })
        await model.flush()
        #expect(try Data(contentsOf: url) == Self.broken)
        #expect(InkHold.strokes(store, document: id, unit: RemovalLedger.unit(tile: far)).count == 1)
        await model.close()

        // Für eine Kachel, die es in der Ablage nicht (mehr) gibt, hält das Gerät Striche zurück: Sie kommen wieder auf die Fläche und in die Ablage.
        let lost = TileID(x: 0, y: 0)
        InkHold.keep([BoardSupport.stroke(x: 100, y: 100, created: 7)], store, document: id, unit: RemovalLedger.unit(tile: lost))
        let (again, shown) = fixture.model()
        await again.open()
        #expect(again.index.tiles[lost] != nil)
        again.viewportChanged(.home, viewSize: Self.viewSize)
        #expect(await fixture.wait { shown.strokes[lost]?.count == 1 })
        await again.flush()
        #expect(try await fixture.storedStrokes(lost).count == 1)
        #expect(InkHold.strokes(store, document: id, unit: RemovalLedger.unit(tile: lost)).isEmpty)
        await again.close()
        #expect(try Data(contentsOf: url) == Self.broken)
        try await Support.remove(fixture.root)
    }

    // MARK: - Knoten

    @Test("Knoten: öffnen, schreiben, schließen – die Datei ist unverändert; Ändern und Löschen werden verweigert")
    func node() async throws {
        let fixture = try await MindFixture()
        let (board, mind) = try await fixture.open()
        let parent = try fixture.add("Strand", under: fixture.boardID, in: mind)
        let node = try fixture.add("Sand", under: parent, in: mind)
        mind.setInk(MindFixture.drawing(), of: node)
        await board.flush()
        await board.close()
        let url = fixture.paths.mindNode(node, StoragePaths.nodeInkSuffix, fixture.boardID)
        try Self.broken.write(to: url)

        let (again, reopened) = try await fixture.open()
        #expect(reopened.unreadableInks == [node])
        #expect(reopened.inks[node] == nil)
        #expect(again.errorMessage?.contains("Teil der Handschrift") == true)
        again.errorMessage = nil

        // Schreibfeld, Handschrift, Löschen – auch über den Elternknoten und über die Rückgängig-Folge – werden verweigert.
        reopened.select(node)
        reopened.openInkPad()
        #expect(reopened.inkPadID == nil && again.errorMessage?.contains("Handschrift dieses Knotens") == true)
        again.errorMessage = nil
        reopened.setInk(MindFixture.drawing(length: 200), of: node)
        #expect(again.errorMessage != nil)
        again.errorMessage = nil
        reopened.requestDelete()
        #expect(reopened.tree.node(node) != nil && again.errorMessage != nil)
        again.errorMessage = nil
        reopened.select(parent)
        reopened.requestDelete()
        #expect(reopened.deletionID == nil && reopened.tree.node(parent) != nil && again.errorMessage != nil)
        again.errorMessage = nil
        let removal = MindChange(entries: [MindChange.Entry(id: node, before: reopened.tree.node(node), after: nil)])
        reopened.apply(MindStep(change: removal), isUndo: false)
        #expect(reopened.tree.node(node) != nil && again.errorMessage != nil)
        again.errorMessage = nil
        // Text und Farbe des Knotens bleiben änderbar; ein lesbarer Knoten bekommt sein Schreibfeld.
        reopened.select(node)
        reopened.setColor("#E24B4A")
        reopened.select(parent)
        reopened.openInkPad()
        #expect(reopened.inkPadID == parent)
        reopened.inkPadID = nil
        reopened.select(nil)
        reopened.openInkPad()
        #expect(reopened.inkPadID == nil)
        await again.flush()

        // PDF mit Meldung.
        let pdf = try #require(await again.exportPDF())
        #expect(again.errorMessage?.contains("Im PDF fehlt Handschrift") == true)
        try? FileManager.default.removeItem(at: pdf)
        await again.close()
        #expect(try Data(contentsOf: url) == Self.broken)
        #expect(try await fixture.storedTree().node(node)?.colorHex == "#E24B4A")
        try await Support.remove(fixture.root)
    }

    @Test("Knoten: Ein fremder nicht lesbarer Stand wird nicht überschrieben und nicht entfernt; das Eigene kommt später dazu")
    func nodeForeign() async throws {
        let fixture = try await MindFixture()
        let store = fixture.service.heldInk
        let id = fixture.boardID
        let (board, mind) = try await fixture.open()
        let node = try fixture.add("Strand", under: id, in: mind)
        let doomed = try fixture.add("Sand", under: id, in: mind)
        mind.setInk(MindFixture.drawing(), of: node)
        mind.setInk(MindFixture.drawing(), of: doomed)
        await board.flush()
        let url = fixture.paths.mindNode(node, StoragePaths.nodeInkSuffix, id)
        let doomedURL = fixture.paths.mindNode(doomed, StoragePaths.nodeInkSuffix, id)
        let unit = RemovalLedger.unit(node: node)

        // Ein anderes Gerät hat inzwischen Stände abgelegt, die sich hier nicht lesen lassen.
        try Self.broken.write(to: url)
        try Self.broken.write(to: doomedURL)
        let own = PKDrawing(strokes: [BoardSupport.stroke(x: 20, y: 90, length: 60, created: 4)])
        mind.setInk(own, of: node)
        mind.delete(doomed)
        await board.flush()
        #expect(try Data(contentsOf: url) == Self.broken)
        #expect(try Data(contentsOf: doomedURL) == Self.broken, "die Handschrift wird nicht entfernt")
        #expect(fixture.nodeFiles().contains(doomed.uuidString + StoragePaths.nodeSuffix), "der Knoten bleibt in der Ablage")
        #expect(mind.unreadableInks == [node, doomed])
        #expect(InkHold.strokes(store, document: id, unit: unit).count == 1)
        #expect(board.errorMessage?.contains("Teil der Handschrift") == true)
        await board.close()

        // Nach dem Neustart: nicht lesbar, das Zurückgehaltene ist zu sehen.
        let (again, reopened) = try await fixture.open()
        #expect(reopened.unreadableInks.contains(node) && reopened.inks[node]?.strokes.count == 1)
        await again.close()

        // Die Handschrift ist wieder lesbar: Sie erscheint, das Eigene kommt strichweise dazu und in die Ablage.
        try MindFixture.drawing().dataRepresentation().write(to: url)
        let (third, merged) = try await fixture.open()
        #expect(!merged.unreadableInks.contains(node))
        #expect(merged.inks[node]?.strokes.count == 2)
        await third.flush()
        #expect(try PKDrawing(data: Data(contentsOf: url)).strokes.count == 2)
        #expect(InkHold.strokes(store, document: id, unit: unit).isEmpty)
        await third.close()

        // Führt die Ablage das Zurückgehaltene schon, wird nur freigegeben.
        InkHold.keep(own.strokes, store, document: id, unit: unit)
        let (fourth, _) = try await fixture.open()
        #expect(InkHold.strokes(store, document: id, unit: unit).isEmpty)
        await fourth.close()
        try await Support.remove(fixture.root)
    }

    @Test("Mindmap: Lässt sich der Ordner der Knoten nicht lesen, öffnet sie nicht mit dem Thema allein; eine einzelne Datei fehlt nur selbst")
    func mindReading() async throws {
        let fixture = try await MindFixture()
        let id = fixture.boardID
        let (board, mind) = try await fixture.open()
        let node = try fixture.add("Strand", under: id, in: mind)
        mind.setInk(MindFixture.drawing(), of: node)
        await board.flush()
        await board.close()

        // Die Datei einer einzelnen Handschrift lässt sich nicht lesen (hier: ein Ordner an ihrer Stelle):
        // Der Knoten gilt als nicht lesbar, nicht als Knoten ohne Handschrift.
        let ink = fixture.paths.mindNode(node, StoragePaths.nodeInkSuffix, id)
        try FileManager.default.removeItem(at: ink)
        try FileManager.default.createDirectory(at: ink, withIntermediateDirectories: true)
        try await fixture.service.perform { $0.files.invalidate() }
        let loaded = try await fixture.service.perform { try MindModel.read($0, boardID: id) }
        #expect(loaded.nodes.count == 2 && loaded.inks[node] == Data())
        let (again, reopened) = try await fixture.open()
        #expect(reopened.unreadableInks == [node])
        await again.close()
        #expect((try? FileManager.default.contentsOfDirectory(atPath: ink.path)) == [], "nichts überschrieben")
        try FileManager.default.removeItem(at: ink)

        // Der Ordner der Knoten lässt sich nicht auflisten (der Anbieter antwortet nicht): Der Fehler wird weitergegeben,
        // statt die Mindmap mit dem Thema allein zu öffnen.
        let double = ProviderDouble(root: fixture.root)
        let remote = LibraryStore(root: fixture.root, files: FileAccess(backend: double))
        #expect(try MindModel.read(remote, boardID: id).nodes.count == 2)
        double.refreshArrives = false
        remote.files.invalidate()
        #expect(throws: (any Error).self) {
            try MindModel.read(remote, boardID: id)
        }
        try await Support.remove(fixture.root)
    }
}
