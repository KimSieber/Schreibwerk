//
//  SlipTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.9, SW-60)
//
//  Zweck: Tests zu Notizzetteln in der App: einfügen, ändern, auf den
//  Zettel schreiben (Rand, Form, Radierer), gemeinsame Rückgängig-Folge mit
//  dem Blatt, Berührungen, Speichern, zwei Geräte, Konfliktkopie, andere
//  Seite, Vorschau und PDF, Schreibstreifen der Lupe, Erkennung und Suche,
//  Seite mit 20 Zetteln.
//
//  Abhängigkeiten: Testing, PencilKit, SwiftUI, SchreibwerkKern,
//  Schreibwerk.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

/// Tests zu Notizzetteln.
@Suite("Notizzettel", .serialized)
struct SlipTests {
    /// Größe der Testseite.
    private let page = PaperFormat.a4Portrait.size

    /// Geöffnete Notiz mit angeschlossenem Blatt.
    ///
    /// - Returns: Notiz und Bühne; das Fenster der Bühne hält der Test.
    private func makeEditor() async throws -> (fixture: EditorFixture, stage: SelectionStage) {
        let fixture = try EditorFixture()
        await fixture.model.open()
        let stage = SelectionStage(tool: .pen)
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = false
        stage.view.apply(state, isRulerOn: false, isReadOnly: false)
        stage.view.showSlips(fixture.model.slips)
        return (fixture, stage)
    }

    /// Zeigt den Stand des Modells auf dem Blatt, wie es die Oberfläche nach jeder Änderung tut.
    ///
    /// - Parameters:
    ///   - fixture: Notiz.
    ///   - stage: Bühne.
    private func refresh(_ fixture: EditorFixture, _ stage: SelectionStage) {
        stage.view.showSlips(fixture.model.slips)
        stage.settle()
    }

    /// Schreibt mit der Schreibfläche einen Strich, als käme er von PencilKit.
    ///
    /// - Parameters:
    ///   - stroke: Strich in Koordinaten des Zettels.
    ///   - pen: Schreibfläche.
    private func write(_ stroke: PKStroke, with pen: SlipPen) {
        pen.canvasViewDidBeginUsingTool(pen.pane.canvas)
        pen.pane.canvas.drawing.strokes.append(stroke)
        pen.canvasViewDrawingDidChange(pen.pane.canvas)
        pen.canvasViewDidEndUsingTool(pen.pane.canvas)
    }

    /// Stelle in der Ansicht der Zettel zu einer Stelle der Seite.
    ///
    /// - Parameters:
    ///   - point: Stelle in Seitenkoordinaten.
    ///   - stage: Bühne.
    /// - Returns: Stelle in der Ansicht.
    private func onView(_ point: CGPoint, _ stage: SelectionStage) -> CGPoint {
        stage.content(point)
    }

    @Test("Farbe neuer Zettel wird je Gerät gemerkt; alle Farben haben Namen")
    func memory() {
        let defaults = Support.defaults()
        #expect(SlipMemory.color(defaults: defaults) == .yellow)
        SlipMemory.remember(.blue, defaults: defaults)
        #expect(SlipMemory.color(defaults: defaults) == .blue)
        #expect(Set(StickyColor.allCases.map(\.displayName)).count == 5)
    }

    @Test("Ein Tipp setzt den Zettel; ziehen, Größe, Farbe, duplizieren, löschen und zurück bis zum Anfang")
    func editing() async throws {
        let (fixture, stage) = try await makeEditor()
        defer { stage.window.isHidden = true }
        let board = fixture.model.slips, view = stage.view, slips = stage.view.slipsView, proxy = CanvasProxy()
        proxy.beginPlacing(StickyColor.pink) {}
        #expect(proxy.placing == nil)
        proxy.view = view
        proxy.surface = view
        var placed = 0
        proxy.beginPlacing(StickyColor.pink) { placed += 1 }
        #expect(proxy.placing == .slip)
        proxy.cancelPlacing()
        #expect(proxy.placing == nil && board.items.isEmpty)
        proxy.beginPlacing(StickyColor.pink) { placed += 1 }
        view.selection.tap(at: stage.content(CGPoint(x: 300, y: 300)))
        refresh(fixture, stage)
        let slip = try #require(board.items.first)
        #expect(placed == 1 && slip.note.color == .pink && board.selectedID == slip.id)
        #expect(slip.note.frame.width == StickyRule.side && abs(slip.note.frame.cgRect.midX - 300) < 1)
        let item = try #require(slips.views[slip.id])
        #expect(!item.grip.isHidden && slips.accessibleViews.count == 3)
        #expect(!view.canLongPress(at: stage.content(CGPoint(x: 300, y: 300))), "auf dem Zettel keine Stiftpalette")

        // Am Streifen ziehen: erst beim Loslassen ein Schritt.
        let zoom = view.canvas.zoomScale
        let strip = onView(CGPoint(x: slip.note.frame.x + 80, y: slip.note.frame.y + 6), stage)
        slips.pan(.began, from: strip, translation: .zero)
        slips.pan(.changed, from: strip, translation: CGPoint(x: 30 * zoom, y: 0))
        #expect(slips.isBusy && board.items[0].note.frame == slip.note.frame && item.frame.minX > slip.note.frame.x * zoom + 10)
        slips.pan(.ended, from: strip, translation: CGPoint(x: 50 * zoom, y: 20 * zoom))
        refresh(fixture, stage)
        #expect(!slips.isBusy && abs(board.items[0].note.frame.x - slip.note.frame.x - 50) < 0.01)
        // Abgebrochen: Der Zettel kehrt zurück.
        slips.pan(.began, from: onView(CGPoint(x: 350, y: 250), stage), translation: .zero)
        slips.pan(.cancelled, from: .zero, translation: .zero)
        slips.pan(.ended, from: .zero, translation: .zero)
        #expect(slips.drag == nil && abs(item.frame.minX - board.items[0].note.frame.x * zoom) < 0.5)
        // Griff: Größe.
        let moved = board.items[0].note.frame
        let grip = onView(CGPoint(x: moved.x + moved.width, y: moved.y + moved.height), stage)
        slips.pan(.began, from: grip, translation: .zero)
        #expect(slips.drag?.isResizing == true)
        slips.pan(.ended, from: grip, translation: CGPoint(x: 40 * zoom, y: 10 * zoom))
        refresh(fixture, stage)
        #expect(abs(board.items[0].note.frame.width - 200) < 0.01 && abs(board.items[0].note.frame.height - 170) < 0.01)
        board.update(slip.id) { $0.color = .green }
        board.update(slip.id) { $0.color = .green }
        refresh(fixture, stage)
        board.duplicateSelected(on: PageSize(page))
        refresh(fixture, stage)
        #expect(board.items.count == 2 && board.selectedID == board.items[1].id && board.items[1].note.color == .green)
        board.remove(board.items[1].id)
        refresh(fixture, stage)
        #expect(board.items.count == 1 && slips.views.count == 1)

        for expected in [2, 1] {
            view.canvas.undoManager?.undo()
            refresh(fixture, stage)
            #expect(board.items.count == expected)
        }
        view.canvas.undoManager?.undo()
        #expect(board.items[0].note.color == .pink)
        view.canvas.undoManager?.undo()
        #expect(board.items[0].note.frame == moved)
        view.canvas.undoManager?.undo()
        #expect(board.items[0].note.frame == slip.note.frame)
        view.canvas.undoManager?.undo()
        refresh(fixture, stage)
        #expect(board.items.isEmpty && !view.canUndo && slips.views.isEmpty)
        for _ in 0..<4 {
            view.canvas.undoManager?.redo()
        }
        #expect(board.items.count == 1 && board.items[0].note.color == .green && board.items[0].note.frame.width > 199)
        board.duplicateSelected(on: PageSize(page))
        #expect(board.items.count == 1, "ohne Auswahl gibt es nichts zu duplizieren")
        await fixture.model.close()
    }

    @Test("Schreiben: Der Strich gehört dem Zettel und endet an seinem Rand; Rückgängig geht quer über Blatt und Zettel")
    func writing() async throws {
        let (fixture, stage) = try await makeEditor()
        defer { stage.window.isHidden = true }
        let board = fixture.model.slips, view = stage.view, slips = stage.view.slipsView, pen = stage.view.slipsView.pen
        let slip = try #require(board.add(.yellow, at: CGPoint(x: 300, y: 300), on: PageSize(page)))
        refresh(fixture, stage)
        // Der Stift setzt auf dem Zettel auf: Die Schreibfläche liegt schon dort; daneben gehört die Berührung dem Blatt.
        #expect(slips.hitTest(onView(CGPoint(x: 300, y: 300), stage), with: nil)?.isDescendant(of: pen.pane) == true && pen.slipID == slip.id)
        #expect(slips.views[slip.id]?.inkView.isHidden == true)
        #expect(slips.hitTest(onView(CGPoint(x: 300, y: 500), stage), with: nil) == nil)
        #expect(!slips.point(inside: onView(CGPoint(x: 300, y: 500), stage), with: nil))
        #expect(slips.hitTest(onView(CGPoint(x: 300, y: slip.note.frame.y + 5), stage), with: nil) === slips.views[slip.id], "am Streifen wird nicht geschrieben")

        let sheetStrokes = stage.strokes.count
        write(Support.stroke([CGPoint(x: 20, y: 60), CGPoint(x: 60, y: 62), CGPoint(x: 100, y: 60)]), with: pen)
        #expect(board.selectedID == nil, "wer schreibt, hat nicht mehr gewählt")
        refresh(fixture, stage)
        // Über den Rand hinaus: gekürzt.
        write(Support.stroke((0...30).map { CGPoint(x: 100 + CGFloat($0) * 5, y: 100) }), with: pen)
        refresh(fixture, stage)
        #expect(board.items[0].drawing.strokes.count == 2 && stage.strokes.count == sheetStrokes)
        let last = try #require(board.items[0].drawing.strokes.last)
        #expect(last.path.allSatisfy { $0.location.x <= 160.5 } && last.path.count > 5)
        // Auf dem Blatt geschrieben, dann wieder auf dem Zettel.
        view.canvas.drawing.strokes.append(SelectionStage.line(600))
        view.canvas.undoManager?.registerUndo(withTarget: view.canvas) { canvas in
            MainActor.assumeIsolated { canvas.drawing = PKDrawing(strokes: Array(canvas.drawing.strokes.dropLast())) }
        }
        stage.settle()
        write(Support.stroke([CGPoint(x: 20, y: 130), CGPoint(x: 80, y: 130)]), with: pen)
        refresh(fixture, stage)
        #expect(board.items[0].drawing.strokes.count == 3 && stage.strokes.count == sheetStrokes + 1)
        view.canvas.undoManager?.undo()
        refresh(fixture, stage)
        #expect(board.items[0].drawing.strokes.count == 2 && stage.strokes.count == sheetStrokes + 1 && pen.pane.canvas.drawing.strokes.count == 2)
        view.canvas.undoManager?.undo()
        #expect(stage.strokes.count == sheetStrokes && board.items[0].drawing.strokes.count == 2)
        view.canvas.undoManager?.undo()
        refresh(fixture, stage)
        #expect(board.items[0].drawing.strokes.count == 1)
        // Nach dem Zurücknehmen weitergeschrieben: Nichts Zurückgenommenes kehrt wieder.
        write(Support.stroke([CGPoint(x: 20, y: 90), CGPoint(x: 80, y: 90)]), with: pen)
        refresh(fixture, stage)
        #expect(SyncSupport.heights(board.items[0].drawing) == [60, 90])
        // Radieren: die Fläche meldet weniger Striche.
        pen.pane.canvas.drawing = PKDrawing(strokes: Array(pen.pane.canvas.drawing.strokes.dropFirst()))
        pen.canvasViewDrawingDidChange(pen.pane.canvas)
        #expect(board.items[0].drawing.strokes.count == 1)
        await fixture.model.flush()
        let stored = try fixture.store.loadSlips(noteID: fixture.note.id, pageID: fixture.note.pageIDs[0])
        #expect(SyncSupport.heights(try PKDrawing(data: try #require(stored.first?.ink))) == [90])
        // Ein zweiter Zettel: Die eine Fläche wechselt, der erste zeigt wieder sein Bild.
        let second = try #require(board.add(.blue, at: CGPoint(x: 100, y: 600), on: PageSize(page)))
        refresh(fixture, stage)
        #expect(slips.hitTest(onView(CGPoint(x: 100, y: 600), stage), with: nil)?.isDescendant(of: pen.pane) == true && pen.slipID == second.id)
        #expect(slips.views[slip.id]?.inkView.isHidden == false && slips.views[slip.id]?.inkView.image != nil)
        #expect(pen.pane.canvas.drawing.strokes.isEmpty)
        // Auf dem iPhone und mit dem Lasso wird nicht geschrieben.
        view.apply(ToolboxState.standard(), isRulerOn: false, isReadOnly: true)
        #expect(pen.slipID == nil && slips.hitTest(onView(CGPoint(x: 100, y: 600), stage), with: nil) === slips.views[second.id])
        await fixture.model.close()
    }

    @Test("Formenerkennung auf dem Zettel: Originalstrich und Form sind zwei Schritte")
    func shapes() async throws {
        let (fixture, stage) = try await makeEditor()
        defer { stage.window.isHidden = true }
        let board = fixture.model.slips, pen = stage.view.slipsView.pen, clock = TestClock()
        let slip = try #require(board.add(.yellow, at: CGPoint(x: 300, y: 300), on: PageSize(page)))
        refresh(fixture, stage)
        _ = stage.view.slipsView.hitTest(onView(CGPoint(x: 300, y: 300), stage), with: nil)
        pen.pane.shapeHold.now = { clock.time }
        let zoom = stage.view.canvas.zoomScale
        /// Führt die Berührung an eine Stelle des Zettels.
        ///
        /// - Parameters:
        ///   - phase: Abschnitt.
        ///   - x: waagerechte Stelle in Zettelkoordinaten.
        func touch(_ phase: TouchObserver.Phase, _ x: CGFloat) {
            pen.pane.touch.track(phase, at: CGPoint(x: x * zoom, y: 80 * zoom), time: clock.time)
        }
        touch(.began, 20)
        pen.canvasViewDidBeginUsingTool(pen.pane.canvas)
        for step in 1...20 {
            clock.time += 0.01
            touch(.moved, 20 + CGFloat(step) * 5)
        }
        clock.time += 0.5
        pen.pane.shapeHold.holdTimerFired()
        #expect(pen.pane.shapeHold.isShaping)
        clock.time += 0.1
        touch(.ended, 120)
        pen.canvasViewDidEndUsingTool(pen.pane.canvas)
        refresh(fixture, stage)
        let shaped = try #require(board.item(slip.id)?.drawing)
        #expect(shaped.strokes.count == 1)
        stage.view.canvas.undoManager?.undo()
        let original = try #require(board.item(slip.id)?.drawing)
        #expect(original.strokes.count == 1 && !DrawingMerger.isSame(original, shaped), "der Originalstrich")
        stage.view.canvas.undoManager?.undo()
        #expect(board.item(slip.id)?.drawing.strokes.isEmpty == true)

        // Erst nach dem Abheben erkannt (Ruhe am Ende ohne laufende Form).
        refresh(fixture, stage)
        pen.pane.touch.endedWithHold = true
        write(Support.stroke((0...20).map { CGPoint(x: 20 + CGFloat($0) * 5, y: 100 + CGFloat($0 % 2) * 0.4) }), with: pen)
        #expect(board.item(slip.id)?.drawing.strokes.count == 1)
        touch(.began, 20)
        touch(.discarded, 20)
        #expect(!pen.pane.touch.endedWithHold)
        await fixture.model.close()
    }

    @Test("Berührungen: Tipp wählt, der Streifen zieht immer, das Innere nur mit dem Finger, der nicht zeichnet")
    func touches() async throws {
        let (fixture, stage) = try await makeEditor()
        defer { stage.window.isHidden = true }
        let board = fixture.model.slips, slips = stage.view.slipsView, view = stage.view
        let lower = try #require(board.add(.yellow, at: CGPoint(x: 300, y: 300), on: PageSize(page)))
        let upper = try #require(board.add(.blue, at: CGPoint(x: 340, y: 340), on: PageSize(page)))
        board.select(nil)
        refresh(fixture, stage)
        let inside = onView(CGPoint(x: 340, y: 340), stage), strip = onView(CGPoint(x: 340, y: 268), stage), beside = onView(CGPoint(x: 40, y: 700), stage)
        #expect(slips.slipView(at: inside)?.slipID == upper.id, "der jüngere liegt oben")
        slips.tap(at: inside)
        #expect(board.selectedID == upper.id)
        slips.tap(at: inside)
        #expect(board.selectedID == nil)
        slips.tap(at: beside)
        slips.tap(at: onView(CGPoint(x: 240, y: 240), stage))
        #expect(board.selectedID == lower.id)
        refresh(fixture, stage)
        #expect(slips.slipView(at: onView(CGPoint(x: 300, y: 300), stage))?.slipID == lower.id, "der gewählte liegt vorn")
        // Ein Tipp aufs Blatt hebt die Auswahl auf.
        view.track(.began, at: beside, time: 10)
        view.track(.ended, at: beside, time: 10.1)
        #expect(board.selectedID == nil)
        refresh(fixture, stage)

        #expect(slips.receives(slips.edgeRecognizer, at: strip) && !slips.receives(slips.bodyRecognizer, at: strip) && slips.receives(slips.tapRecognizer, at: strip))
        #expect(!slips.receives(slips.edgeRecognizer, at: inside) && slips.receives(slips.bodyRecognizer, at: inside))
        #expect(!slips.receives(slips.tapRecognizer, at: beside))
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = true
        view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(!slips.receives(slips.bodyRecognizer, at: inside) && !slips.receives(slips.tapRecognizer, at: inside), "der Finger schreibt")
        #expect(slips.receives(slips.tapRecognizer, at: strip))
        slips.isForeign = { _ in true }
        #expect(!slips.receives(slips.edgeRecognizer, at: strip), "ein Auftragszeichen geht vor")
        // Bedienungshilfen verschieben in Schritten.
        #expect(slips.nudge(upper.id, by: CGPoint(x: 24, y: 0)) && !slips.nudge(UUID(), by: .zero))
        #expect(board.item(upper.id)?.note.frame.x == upper.note.frame.x + 24)
        #expect(slips.views[upper.id]?.strip.accessibilityLabel?.isEmpty == false)
        _ = slips.accessibleViews
        #expect(slips.views[upper.id]?.strip.accessibilityCustomActions?.count == 4)
        #expect(slips.views[upper.id]?.strip.accessibilityCustomActions?.first?.actionHandler?(UIAccessibilityCustomAction(name: "") { _ in true }) == true)
        await fixture.model.close()
    }

    @Test("Zwei Geräte schreiben auf denselben Zettel: Alle Striche bleiben; Farbe und Lage nach dem jüngeren Stand")
    func twoDevices() async throws {
        let (fixture, stage) = try await makeEditor()
        defer { stage.window.isHidden = true }
        let model = fixture.model, board = fixture.model.slips, id = fixture.note.id, pageID = fixture.note.pageIDs[0]
        let slip = try #require(board.add(.yellow, at: CGPoint(x: 300, y: 300), on: PageSize(page)))
        board.setDrawing(PKDrawing(strokes: [SyncSupport.stroke(40)]), of: slip.id)
        await model.flush()
        let other = LibraryStore(root: fixture.store.paths.root)
        let known = try other.loadSlipInk(slip.id, noteID: id, pageID: pageID)
        // Beide schreiben; das andere Gerät legt zuerst ab und färbt den Zettel um.
        board.setDrawing(PKDrawing(strokes: [SyncSupport.stroke(40), SyncSupport.stroke(60)]), of: slip.id)
        try other.saveSlipInk(
            PKDrawing(strokes: [SyncSupport.stroke(40), SyncSupport.stroke(80)]).dataRepresentation(), replacing: known, merge: { $0 }, id: slip.id,
            noteID: id, pageID: pageID
        )
        var recolored = slip.note
        recolored.color = .orange
        recolored.modifiedAt = Date().addingTimeInterval(30)
        try other.saveSlip(recolored, noteID: id, pageID: pageID)
        await model.flush()
        await model.syncFromStorage()
        #expect(board.items.count == 1 && board.items[0].note.color == .orange)
        #expect(board.items[0].drawing.strokes.count >= 3, "\(SyncSupport.heights(board.items[0].drawing))")
        #expect(Set(SyncSupport.heights(board.items[0].drawing)) == [40, 60, 80])
        // Hier radiert: Ein veralteter Stand des anderen Geräts bringt es nicht zurück.
        let all = board.items[0].drawing
        board.setDrawing(PKDrawing(strokes: all.strokes.filter { ($0.path.first?.location.y ?? 0) < 70 }), of: slip.id)
        await model.flush()
        try other.saveSlipInk(all.dataRepresentation(), replacing: nil, merge: { _ in all.dataRepresentation() }, id: slip.id, noteID: id, pageID: pageID)
        await model.syncFromStorage()
        #expect(!SyncSupport.heights(board.items[0].drawing).contains(80))
        // Konfliktkopie der Handschrift: strichweise zusammengeführt.
        await model.flush()
        let conflicted = fixture.store.paths.pageItem("Zettel", id, pageID)
            .appendingPathComponent("\(slip.id.uuidString) (iPhones in Konflikt stehende Kopie 2026-12-23).data")
        try other.files.write(PKDrawing(strokes: [SyncSupport.stroke(120)]).dataRepresentation(), to: conflicted)
        await model.syncFromStorage()
        #expect(SyncSupport.heights(board.items[0].drawing).contains(120), "der Strich aus der Konfliktkopie ist übernommen")
        #expect(SyncSupport.heights(board.items[0].drawing).contains(60), "die eigenen Striche bleiben")
        #expect(!FileManager.default.fileExists(atPath: conflicted.path), "die Konfliktkopie ist aufgelöst")
        // Neuer Zettel und Löschen auf dem anderen Gerät.
        let foreign = StickyNote(frame: PageFrame(x: 10, y: 10, width: 160, height: 160), color: .blue, createdAt: Date().addingTimeInterval(60))
        try other.saveSlip(foreign, noteID: id, pageID: pageID)
        await model.syncFromStorage()
        #expect(board.item(foreign.id) != nil)
        board.select(foreign.id)
        try other.removeSlip(foreign.id, noteID: id, pageID: pageID)
        await model.syncFromStorage()
        #expect(board.item(foreign.id) == nil && board.selectedID == nil)
        // Woanders gelöscht, hier gerade beschrieben: Er bleibt.
        board.setDrawing(PKDrawing(strokes: board.items[0].drawing.strokes + [SyncSupport.stroke(140)]), of: slip.id)
        try other.removeSlip(slip.id, noteID: id, pageID: pageID)
        await board.reload()
        await model.flush()
        let kept = try other.loadSlips(noteID: id, pageID: pageID)
        #expect(board.items.count == 1 && kept.first?.ink != nil)
        await model.close()
    }

    @Test("SW-89: Dieselbe Handschrift noch einmal ist kein Schritt; „Wiederholen“ bleibt nach einem abgebrochenen Strich erhalten")
    func sameDrawingIsNoStep() async throws {
        let (fixture, stage) = try await makeEditor()
        defer { stage.window.isHidden = true }
        let board = fixture.model.slips, manager = try #require(stage.view.canvas.undoManager)
        let slip = try #require(board.add(.yellow, at: CGPoint(x: 300, y: 300), on: PageSize(page)))
        let written = PKDrawing(strokes: [SyncSupport.stroke(40)])
        board.setDrawing(written, of: slip.id)
        manager.undo()
        #expect(board.item(slip.id)?.drawing.strokes.isEmpty == true && manager.canRedo)
        // Ein langer Druck bricht den begonnenen Strich ab; die Schreibfläche meldet den unveränderten Stand.
        board.setDrawing(PKDrawing(), of: slip.id)
        #expect(manager.canRedo, "ohne Änderung bleibt „Wiederholen“")
        manager.redo()
        #expect(board.item(slip.id)?.drawing.strokes.count == 1)
        var steps = 0
        board.onStep = { _ in steps += 1 }
        board.setDrawing(written, of: slip.id)
        #expect(steps == 0)
        await fixture.model.close()
    }

    @Test("Auf andere Seite: mit Handschrift, Hinweis und „Rückgängig“; alte Schritte holen ihn nicht zurück")
    func otherPage() async throws {
        let (fixture, stage) = try await makeEditor()
        defer { stage.window.isHidden = true }
        let model = fixture.model, board = fixture.model.slips, id = fixture.note.id
        let slip = try #require(board.add(.yellow, at: CGPoint(x: 500, y: 700), on: PageSize(page)))
        board.setDrawing(PKDrawing(strokes: [SyncSupport.stroke(40)]), of: slip.id)
        await model.addPage()
        await model.setPaper(format: .a5Portrait)
        await model.goToPage(0)
        stage.view.showSlips(board)
        let first = model.pageIDs[0], second = model.pageIDs[1]
        #expect(board.items.count == 1 && board.items[0].drawing.strokes.count == 1, "nach dem Blättern wieder da")
        board.update(slip.id) { $0.color = .pink }
        await board.moveSelected(to: second, pageNumber: 2)
        #expect(board.moveNotice == nil, "ohne Auswahl geschieht nichts")
        board.select(slip.id)
        await board.moveSelected(to: first, pageNumber: 1)
        #expect(board.items.count == 1)
        await board.moveSelected(to: second, pageNumber: 2)
        #expect(board.items.isEmpty && board.moveNotice?.pageNumber == 2 && board.selectedID == nil)
        let there = try #require(try fixture.store.loadSlips(noteID: id, pageID: second).first)
        let small = PaperFormat.a5Portrait.size
        #expect(there.ink != nil && there.note.frame.x + there.note.frame.width <= small.width + 0.01 && there.note.frame.y + there.note.frame.height <= small.height + 0.01)
        // Ein älterer Schritt der Folge bringt den weggezogenen Zettel nicht zurück.
        stage.view.canvas.undoManager?.undo()
        #expect(board.items.isEmpty)
        await board.undoMove()
        #expect(board.items.count == 1 && board.items[0].note.frame == slip.note.frame && board.moveNotice == nil)
        #expect(try fixture.store.loadSlips(noteID: id, pageID: second).isEmpty)
        await board.undoMove()
        // Zurücknehmen von der Zielseite aus.
        board.select(slip.id)
        await board.moveSelected(to: second, pageNumber: 2)
        await model.goToPage(1)
        #expect(board.items.count == 1)
        await board.undoMove()
        let back = try fixture.store.loadSlips(noteID: id, pageID: first)
        #expect(board.items.isEmpty && back.count == 1)
        // Eine Seite, die es nicht gibt, wird gemeldet.
        await model.goToPage(0)
        board.select(slip.id)
        await board.moveSelected(to: UUID(), pageNumber: 9)
        #expect(model.errorMessage != nil && board.items.count == 1)
        await model.close()
    }

    @Test("„Rückgängig“ nach dem Wechsel scheitert: Der Hinweis bleibt, der erneute Versuch gelingt; ein zweiter Tipp löst nichts aus (SW-77)")
    func undoMoveFailure() async throws {
        let (fixture, stage) = try await makeEditor()
        defer { stage.window.isHidden = true }
        let model = fixture.model, board = fixture.model.slips, id = fixture.note.id
        let slip = try #require(board.add(.yellow, at: CGPoint(x: 500, y: 700), on: PageSize(page)))
        await model.addPage()
        await model.goToPage(0)
        stage.view.showSlips(board)
        let first = model.pageIDs[0], second = model.pageIDs[1]
        board.select(slip.id)
        await board.moveSelected(to: second, pageNumber: 2)
        let move = try #require(board.moveNotice)
        // Die Datei des Zettels auf der neuen Seite lässt sich gerade nicht lesen.
        let file = fixture.store.paths.page(id, second).appendingPathComponent(StoragePaths.slipsDirectory + "/" + slip.id.uuidString + ".json")
        let good = try Data(contentsOf: file)
        try Data("kaputt".utf8).write(to: file)
        await board.undoMove()
        #expect(model.errorMessage != nil && board.moveNotice == move, "der Hinweis bleibt für einen erneuten Versuch")
        #expect(board.items.isEmpty, "nichts ist zurückgenommen")
        model.errorMessage = nil
        try good.write(to: file)

        // Solange ein Versuch läuft, bleibt der Hinweis stehen, und ein zweiter Tipp löst nichts aus.
        let service = model.service
        let blocker = Task { try await service.perform { _ in Thread.sleep(forTimeInterval: 0.5) } }
        try await Task.sleep(for: .milliseconds(60))
        let attempt = Task { await board.undoMove() }
        try await Task.sleep(for: .milliseconds(60))
        #expect(board.moveNotice == move)
        await board.undoMove()
        #expect(board.moveNotice == move, "der zweite Tipp wartet nicht und nimmt nichts zurück")
        await attempt.value
        try await blocker.value
        #expect(board.moveNotice == nil && model.errorMessage == nil)
        #expect(board.items.count == 1 && board.items[0].note.frame == slip.note.frame)
        #expect(try fixture.store.loadSlips(noteID: id, pageID: second).isEmpty)
        #expect(try fixture.store.loadSlips(noteID: id, pageID: first).count == 1)
        await model.close()
    }

    @Test("Seitenwechsel bricht Ziehen ab; Geschriebenes ist vorher gesichert")
    func leaving() async throws {
        let (fixture, stage) = try await makeEditor()
        defer { stage.window.isHidden = true }
        let model = fixture.model, board = fixture.model.slips, slips = stage.view.slipsView
        let slip = try #require(board.add(.yellow, at: CGPoint(x: 300, y: 300), on: PageSize(page)))
        refresh(fixture, stage)
        slips.pan(.began, from: onView(CGPoint(x: 300, y: 224), stage), translation: .zero)
        #expect(slips.isBusy)
        board.setDrawing(PKDrawing(strokes: [SyncSupport.stroke(40)]), of: slip.id)
        await model.addPage()
        stage.view.load(pageSize: page, paperStyle: .blank, background: nil, drawing: PKDrawing())
        stage.view.showSlips(board)
        #expect(!slips.isBusy && board.items.isEmpty && slips.views.isEmpty)
        let stored = try fixture.store.loadSlips(noteID: fixture.note.id, pageID: fixture.note.pageIDs[0])
        #expect(stored.first?.ink != nil && stored.first?.note.frame == slip.note.frame)
        await model.close()
    }

    @Test("Vorschau, PDF und Schreibstreifen zeigen Zettel; sie verdecken, was darunter liegt")
    func drawing() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model, board = fixture.model.slips
        await model.open()
        let slip = try #require(board.add(.blue, at: CGPoint(x: 300, y: 300), on: PageSize(page)))
        board.setDrawing(PKDrawing(strokes: [SyncSupport.stroke(60)]), of: slip.id)
        model.drawingChanged(PKDrawing(strokes: [Support.stroke((0...40).map { CGPoint(x: 250 + CGFloat($0) * 2, y: 340) })]))
        await model.flush()
        var input = try #require(model.renderInput)
        #expect(input.slips.count == 1)
        let shown = PageRenderer.image(input, width: page.width)
        input.slips = []
        let bare = PageRenderer.image(input, width: page.width)
        let covered = CGPoint(x: 290, y: 340)
        #expect(Self.color(shown, covered) == Self.color(shown, CGPoint(x: 290, y: 365)), "die Handschrift des Blatts ist verdeckt")
        #expect(Self.color(bare, covered) != Self.color(bare, CGPoint(x: 290, y: 365)))
        #expect(Self.color(shown, CGPoint(x: 300, y: 225)) != Self.color(shown, CGPoint(x: 300, y: 365)), "der Klebestreifen ist dunkler")
        // Export und nachgezeichnete Vorschau lesen die Zettel aus der Ablage.
        let inputs = try await PreviewRefresher.renderInputs(for: model.pageIDs, noteID: model.noteID, service: model.service, strict: true)
        #expect(inputs.first?.slips.first?.drawing.strokes.count == 1)
        #expect(!PDFExporter.data(for: inputs).isEmpty)

        let cover = LensSlipCover(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        #expect(!cover.point(inside: .zero, with: nil))
        cover.slips = board.items
        cover.shownWindow = CGRect(x: 200, y: 280, width: 200, height: 50)
        #expect(cover.point(inside: CGPoint(x: 200, y: 50), with: nil) && !cover.point(inside: CGPoint(x: 10, y: 50), with: nil))
        let window = Support.host(cover, size: CGSize(width: 400, height: 100))
        cover.layer.displayIfNeeded()
        window.isHidden = true
        await model.close()
    }

    /// Farbe eines Bildpunkts.
    ///
    /// - Parameters:
    ///   - image: Bild mit einem Bildpunkt je Punkt.
    ///   - point: Stelle.
    /// - Returns: Rot, Grün, Blau auf 8 Stufen gerundet.
    private static func color(_ image: UIImage, _ point: CGPoint) -> [Int] {
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        if let context, let source = image.cgImage {
            context.draw(source, in: CGRect(x: -point.x, y: point.y - CGFloat(source.height) + 1, width: CGFloat(source.width), height: CGFloat(source.height)))
        }
        return pixel.prefix(3).map { Int($0) / 32 }
    }

    @Test("Handschrift auf Zetteln wird erkannt, gefunden und auf dem Zettel hervorgehoben")
    func search() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model, board = fixture.model.slips, id = fixture.note.id, pageID = fixture.note.pageIDs[0]
        await model.open()
        let slip = try #require(board.add(.yellow, at: CGPoint(x: 300, y: 300), on: PageSize(page)))
        board.setDrawing(PKDrawing(strokes: [SyncSupport.stroke(60)]), of: slip.id)
        await model.flush()
        let missing = await SearchIndexer.indexSlip(UUID(), noteID: id, pageID: pageID, service: model.service)
        #expect(!missing)
        let found = await SearchIndexer.indexMissingPages(of: fixture.note, service: model.service)
        #expect(found == 2, "die Seite und der Zettel")
        let again = await SearchIndexer.indexMissingPages(of: fixture.note, service: model.service)
        #expect(again == 0, "schon erkannt")
        // Ein bekannter Text an der Stelle des erkannten.
        let ink = try #require(try fixture.store.loadSlipInk(slip.id, noteID: id, pageID: pageID))
        let word = RecognizedWord(text: "Mitochondrium", frame: PageFrame(x: 20, y: 50, width: 100, height: 20))
        let layout = RecognizedLayout(drawing: ink, lines: [RecognizedLine(source: .handwriting, words: [word])])
        let saved = try fixture.store.saveRecognition(
            RecognitionOutcome(
                text: "Mitochondrium", layout: layout,
                readings: RecognizedReadings(engine: .strokes(version: 999), drawing: ink, text: "Mitochondrium", readings: [])
            ), for: .slip(note: id, page: pageID, slip: slip.id)
        )
        #expect(saved)
        model.openSearch()
        model.setSearchText("mitochon", delay: .zero)
        await model.waitForSearch()
        await model.refreshSearchMarks()
        let mark = try #require(model.search.layoutMarks.first)
        #expect(mark.frame.x == slip.note.frame.x + 20 && mark.frame.y == slip.note.frame.y + 50, "die Fundstelle liegt auf dem Zettel")
        let entries = await RecognizedTextReader.pageEntries(noteID: id, pages: [(id: pageID, number: 1)], showsNumbers: true, service: model.service)
        #expect(entries.first?.text?.contains("Mitochondrium") == true)
        await RecognizedTextReader.recognizePages(noteID: id, pageIDs: [pageID], again: false, service: model.service)
        #expect(try fixture.store.slipTexts(noteID: id, pageID: pageID).map(\.text) == ["Mitochondrium"], "Bekanntes bleibt")
        await RecognizedTextReader.recognizePages(noteID: id, pageIDs: [pageID], again: true, service: model.service)
        await model.close()
    }

    @Test("Eine Seite mit 20 Zetteln: eine Schreibfläche, zügig aufgebaut")
    func many() async throws {
        let (fixture, stage) = try await makeEditor()
        defer { stage.window.isHidden = true }
        let board = fixture.model.slips, slips = stage.view.slipsView
        for index in 0..<20 {
            let slip = try #require(board.add(
                StickyColor.allCases[index % 5], at: CGPoint(x: 90 + CGFloat(index % 4) * 130, y: 100 + CGFloat(index / 4) * 150), on: PageSize(page)
            ))
            board.setDrawing(PKDrawing(strokes: (2...7).map { SyncSupport.stroke(CGFloat($0) * 20) }), of: slip.id)
        }
        let start = ContinuousClock.now
        stage.view.showSlips(board)
        let shown = ContinuousClock.now - start
        #expect(shown < .seconds(2), "\(shown)")
        #expect(slips.views.count == 20)
        /// Zählt PencilKit-Flächen unter einer Ansicht.
        ///
        /// - Parameter view: Ansicht.
        /// - Returns: Anzahl.
        func canvases(_ view: UIView) -> Int {
            view.subviews.reduce(view is PKCanvasView ? 1 : 0) { $0 + canvases($1) }
        }
        #expect(canvases(slips) == 0)
        for slip in board.items {
            _ = slips.hitTest(onView(CGPoint(x: slip.note.frame.cgRect.midX, y: slip.note.frame.cgRect.midY), stage), with: nil)
        }
        #expect(canvases(slips) == 1)
        await fixture.model.flush()
        #expect(try fixture.store.loadSlips(noteID: fixture.note.id, pageID: fixture.note.pageIDs[0]).filter { $0.ink != nil }.count == 20)
        await fixture.model.close()
    }

    @Test("Leiste, Seitenauswahl und Hinweis bauen sich auf; Laden aus einem Archiv gibt es nicht")
    func views() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        await model.addPage()
        model.slips.add(.yellow, at: CGPoint(x: 300, y: 300), on: PageSize(page))
        await Support.renderAndWait(VStack {
            SlipBar(model: model)
            SlipPageSheet(model: model)
        })
        await model.slips.moveSelected(to: model.pageIDs[0], pageNumber: 1)
        await Support.renderAndWait(SlipNoticeBar(model: model))
        #expect(model.slips.moveNotice != nil)
        #expect(SlipsView(coder: NSCoder()) == nil && SlipView(coder: NSCoder()) == nil)
        await model.close()
    }
}
