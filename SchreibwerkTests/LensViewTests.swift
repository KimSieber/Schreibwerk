//
//  LensViewTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 14.12.2026 (v0.1.6)
//
//  Zweck: Prüft die Lupenleiste in der App – den Zustand (ein und aus,
//  Lage je Seite, Breite je Gerät, Knöpfe), den Rahmen auf dem Blatt
//  (Greifen, Verschieben, Größe ändern, Sichtbarhalten), die Übernahme
//  der Striche aus dem Schreibstreifen in die eine Rückgängig-Folge und
//  den Schreibstreifen selbst (Einstellung auf das Fenster, Feld zum
//  Weiterschreiben, Ansetzen im Feld, Weitergabe der Zeichnung).
//
//  Abhängigkeiten: Testing, Foundation, PencilKit, SwiftUI, UIKit,
//  SchreibwerkKern, Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

/// Hilfen für die Tests der Lupe.
enum LensViewSupport {
    /// Schreibfläche: 1000 × 220 Punkt.
    static let strip = CGSize(width: 1000, height: 220)
    /// Seite A4 hochkant, liniert.
    static let page = LensStore.PageInfo(id: UUID(), size: PaperFormat.a4Portrait.size, style: .lined)

    /// Eingeschaltete Lupe auf einer A4-Seite.
    ///
    /// - Parameter defaults: Einstellungen des Tests.
    /// - Returns: Zustand mit Seite und Schreibfläche.
    static func store(defaults: UserDefaults = Support.defaults()) -> LensStore {
        let store = LensStore(defaults: defaults)
        store.show(page)
        store.setStripSize(strip)
        store.toggle()
        return store
    }

    /// Rechenwerk mit einem Fenster von 250 Punkt Breite (vierfache Vergrößerung).
    ///
    /// - Parameter origin: linke obere Ecke des Fensters.
    /// - Returns: Rechenwerk auf einer linierten A4-Seite.
    static func lens(origin: CGPoint = CGPoint(x: 30, y: 96)) -> Lens {
        Lens(
            pageSize: PaperFormat.a4Portrait.size, ruling: LensRuling.of(.lined), stripSize: strip, width: 250,
            placement: LensPlacement(origin: origin, leftMargin: origin.x), visibleRect: .zero
        )
    }

    /// Zeichenfläche mit geladener A4-Seite in einem Fenster.
    ///
    /// - Returns: Fläche, Aufzeichnung ihrer Meldungen und Fenster.
    static func canvas() -> (view: PageCanvasView, recorder: CanvasRecorder, window: UIWindow) {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        let recorder = CanvasRecorder()
        view.delegate = recorder
        let window = Support.host(view)
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        view.apply(ToolboxState.standard(), isRulerOn: false, isReadOnly: false)
        view.layoutIfNeeded()
        return (view, recorder, window)
    }

    /// Kurzer Strich um eine Stelle der Seite.
    ///
    /// - Parameter x: Mitte des Strichs.
    /// - Returns: Strich auf Höhe 110.
    static func stroke(atX x: CGFloat) -> PKStroke {
        Support.stroke([CGPoint(x: x - 10, y: 105), CGPoint(x: x, y: 115), CGPoint(x: x + 10, y: 105)])
    }
}

/// Zeichnet auf, was das Blatt dem Schreibstreifen zeigt.
final class MirrorRecorder: PageDrawingMirror {
    /// Gezeigte Zeichnungen.
    var shown: [PKDrawing] = []
    /// Antwort auf die Frage, ob im Streifen geschrieben wird.
    var isBusy = false

    /// Merkt die gezeigte Zeichnung.
    func sheetDidShow(_ drawing: PKDrawing) {
        shown.append(drawing)
    }
}

@Suite("Lupe: Zustand")
struct LensStoreTests {
    @Test("Aus beim Anlegen; eingeschaltet steht der Rahmen im sichtbaren Ausschnitt, sobald Seite und Schreibfläche bekannt sind")
    func toggle() {
        let store = LensStore(defaults: Support.defaults())
        #expect(!store.isOn)
        #expect(store.lens == nil)
        #expect(store.storedWidth == nil)
        store.visibleRect = { CGRect(x: 100, y: 130, width: 300, height: 300) }
        store.toggle()
        #expect(store.isOn)
        #expect(store.lens == nil)
        store.show(LensViewSupport.page)
        #expect(store.lens == nil)
        store.setStripSize(LensViewSupport.strip)
        let lens = store.lens
        #expect(lens?.window.origin == CGPoint(x: 100, y: 144))
        #expect(lens?.window.width == 400)
        #expect(lens?.stripSize == LensViewSupport.strip)
        #expect(store.revealVersion == 1)
        store.setStripSize(LensViewSupport.strip)
        store.show(LensViewSupport.page)
        #expect(store.revealVersion == 1)

        store.toggle()
        #expect(!store.isOn)
        #expect(store.lens == nil)
        store.visibleRect = { nil }
        store.toggle()
        #expect(store.lens?.window.origin == CGPoint(x: 100, y: 144), "die Lage bleibt für die Sitzung gemerkt")
    }

    @Test("Blättern: neue Seite am Seitenanfang, zurück an der gemerkten Stelle; geändertes Papier behält die Lage")
    func pages() {
        let store = LensViewSupport.store()
        store.move(to: CGPoint(x: 60, y: 300))
        store.resize(toWidth: 300)
        let second = LensStore.PageInfo(id: UUID(), size: PaperFormat.a4Landscape.size, style: .blank)
        store.show(second)
        #expect(store.page == second)
        #expect(store.lens?.window.origin == CGPoint(x: 24, y: 0))
        #expect(store.lens?.window.width == 300)
        #expect(store.lens?.ruling == nil)
        #expect(store.lens?.pageSize == PaperFormat.a4Landscape.size)
        store.show(LensViewSupport.page)
        #expect(store.lens?.window.origin == CGPoint(x: 60, y: 300))
        #expect(store.lens?.leftMargin == 60)

        let squared = LensStore.PageInfo(id: LensViewSupport.page.id, size: PaperFormat.a5Portrait.size, style: .squared)
        store.show(squared)
        #expect(store.lens?.window.origin == CGPoint(x: 60, y: 300))
        #expect(store.lens?.ruling == LensRuling.of(.squared))
        store.show(nil)
        #expect(store.lens == nil)
        #expect(store.isOn)
    }

    @Test("Größe und Lage von Hand; die Breite merkt sich das Gerät")
    func frame() {
        let defaults = Support.defaults()
        let store = LensViewSupport.store(defaults: defaults)
        let reveals = store.revealVersion
        store.move(to: CGPoint(x: 50, y: 200))
        #expect(store.lens?.window.origin == CGPoint(x: 50, y: 200))
        store.resize(toWidth: 280)
        #expect(store.lens?.window.width == 280)
        #expect(store.revealVersion == reveals, "beim Ziehen von Hand folgt das Blatt nicht")
        #expect(defaults.double(forKey: LensStore.widthKey) == 280)
        store.resize(toWidth: 10)
        #expect(store.storedWidth == 200)

        let next = LensViewSupport.store(defaults: defaults)
        #expect(next.lens?.window.width == 200)

        store.setStripSize(CGSize(width: 700, height: 220))
        #expect(store.lens?.window.width == 200)
        #expect(store.lens?.stripSize.width == 700)
        #expect(store.revealVersion == reveals + 1)
        store.setStripSize(.zero)
        #expect(store.lens == nil)
        store.setStripSize(LensViewSupport.strip)
        #expect(store.lens?.window.origin == CGPoint(x: 50, y: 200))
    }

    @Test("Knöpfe und Weiterschreiben; ausgeschaltet geschieht nichts")
    func buttons() {
        let store = LensViewSupport.store()
        store.resize(toWidth: 240)
        store.move(to: CGPoint(x: 30, y: 96))
        let reveals = store.revealVersion
        store.nudge(1)
        #expect(store.lens?.window.minX == 110)
        #expect(store.revealVersion == reveals + 1)
        store.nudge(-1)
        store.nudge(-1)
        #expect(store.lens?.window.minX == 0)
        store.nudge(-1)
        #expect(store.revealVersion == reveals + 3, "ohne Bewegung folgt das Blatt nicht")
        store.setLeftMargin()
        #expect(store.lens?.leftMargin == 0)
        store.setRightMargin()
        #expect(store.lens?.rightMargin == 240)
        store.startNewLine()
        #expect(store.lens?.window.origin == CGPoint(x: 0, y: 144))

        store.noteStroke(bounds: CGRect(x: 10, y: 150, width: 20, height: 10))
        #expect(store.lens?.field == nil)
        store.noteStroke(bounds: CGRect(x: 200, y: 150, width: 20, height: 10))
        #expect(store.lens?.field?.kind == .newLine)
        store.dismissField()
        #expect(store.lens?.field == nil)
        store.noteStroke(bounds: CGRect(x: 200, y: 150, width: 20, height: 10))
        let before = store.revealVersion
        store.acceptField()
        #expect(store.lens?.window.origin == CGPoint(x: 0, y: 192))
        #expect(store.revealVersion == before + 1)

        store.turnOff()
        store.nudge(1)
        store.move(to: .zero)
        store.resize(toWidth: 300)
        store.startNewLine()
        store.setLeftMargin()
        store.setRightMargin()
        store.noteStroke(bounds: .zero)
        store.dismissField()
        store.acceptField()
        #expect(store.lens == nil)
        store.toggle()
        #expect(store.lens?.window.origin == CGPoint(x: 0, y: 192))
        #expect(store.lens?.rightMargin == 240)
    }
}

@Suite("Lupe: Rahmen auf dem Blatt")
@MainActor
struct LensFrameTests {
    @Test("Rahmen: greifbar am Rand und am Griff, durchlässig im Inneren")
    func hitTesting() {
        let view = LensFrameView(frame: CGRect(x: 0, y: 0, width: 328, height: 128))
        #expect(view.borderRect == CGRect(x: 14, y: 14, width: 300, height: 100))
        #expect(view.mode(at: CGPoint(x: 14, y: 60)) == .move)
        #expect(view.mode(at: CGPoint(x: 2, y: 2)) == .move)
        #expect(view.mode(at: CGPoint(x: 160, y: 20)) == .move)
        #expect(view.mode(at: CGPoint(x: 160, y: 64)) == nil)
        #expect(view.mode(at: CGPoint(x: 310, y: 110)) == .resize)
        #expect(view.mode(at: CGPoint(x: 290, y: 92)) == .resize)
        #expect(view.mode(at: CGPoint(x: 400, y: 64)) == nil)
        #expect(view.point(inside: CGPoint(x: 14, y: 60), with: nil))
        #expect(!view.point(inside: CGPoint(x: 160, y: 64), with: nil))
        #expect(view.accessibilityIdentifier == "lens.frame")
        #expect(view.accessibilityTraits.contains(.adjustable))

        let flat = LensFrameView(frame: CGRect(x: 0, y: 0, width: 100, height: 50))
        #expect(flat.mode(at: CGPoint(x: 50, y: 25)) == .move, "ein sehr kleiner Rahmen ist überall greifbar")
        #expect(flat.handleRect.width <= 22)
    }

    @Test("Ziehen meldet Art und Weg; Bedienungshilfen ändern die Größe; der Rahmen lässt sich zeichnen")
    func dragging() {
        let view = LensFrameView(frame: CGRect(x: 0, y: 0, width: 328, height: 128))
        var drags: [(LensFrameView.DragMode, CGPoint, UIGestureRecognizer.State)] = []
        view.onDrag = { mode, translation, state in
            drags.append((mode, translation, state))
        }
        view.drag(at: CGPoint(x: 14, y: 60), translation: .zero, state: .changed)
        #expect(drags.isEmpty, "ohne Beginn keine Meldung")
        view.drag(at: CGPoint(x: 14, y: 60), translation: .zero, state: .began)
        view.drag(at: CGPoint(x: 160, y: 64), translation: CGPoint(x: 30, y: 12), state: .changed)
        #expect(view.dragMode == .move)
        view.drag(at: CGPoint(x: 160, y: 64), translation: CGPoint(x: 40, y: 20), state: .ended)
        #expect(view.dragMode == nil)
        #expect(drags.map(\.0) == [.move, .move, .move])
        #expect(drags.last?.1 == CGPoint(x: 40, y: 20))
        view.drag(at: CGPoint(x: 310, y: 110), translation: .zero, state: .began)
        #expect(view.dragMode == .resize)
        view.drag(at: CGPoint(x: 310, y: 110), translation: CGPoint(x: 5, y: 5), state: .cancelled)
        #expect(drags.last?.0 == .resize)
        #expect(view.dragMode == nil)

        var adjustments: [Int] = []
        view.onAdjust = { adjustments.append($0) }
        view.accessibilityIncrement()
        view.accessibilityDecrement()
        #expect(adjustments == [1, -1])

        let window = Support.host(view, size: CGSize(width: 400, height: 300))
        view.tintColor = .systemRed
        let image = UIGraphicsImageRenderer(bounds: view.bounds).image { context in
            view.layer.render(in: context.cgContext)
        }
        #expect(image.size == view.bounds.size)
        #expect(abs(view.accessibilityFrame.width - view.borderRect.width) < 0.5)
        #expect(view.accessibilityFrame.width < view.bounds.width)
        view.accessibilityFrame = .zero
        #expect(abs(view.accessibilityFrame.width - view.borderRect.width) < 0.5, "der Rahmen folgt der Rahmenlinie, nicht einer Zuweisung")
        let empty = LensFrameView(frame: CGRect(x: 0, y: 0, width: 20, height: 20))
        empty.draw(empty.bounds)
        #expect(LensFrameView(coder: NSCoder()) == nil)
        window.isHidden = true
    }

    @Test("Blatt: zeigt den Rahmen an der Stelle des Fensters, meldet Verschieben und Größe in Seitenkoordinaten")
    func sheet() {
        let (view, recorder, window) = LensViewSupport.canvas()
        let zoom = view.canvas.zoomScale
        #expect(view.lensFrameView.isHidden)
        #expect(view.accessibilityElements?.contains { $0 as? UIView === view.lensFrameView } == false)
        let visible = view.visiblePageRect
        #expect(visible.minX == 0 && visible.minY == 0)
        #expect(abs(visible.width - 595) < 0.5)

        let lensWindow = CGRect(x: 100, y: 96, width: 250, height: 55)
        view.showLens(lensWindow, valueText: "4,0-fach")
        #expect(!view.lensFrameView.isHidden)
        #expect(view.lensWindow == lensWindow)
        let frame = view.lensFrameView.frame
        #expect(abs(frame.minX - (100 * zoom - 14)) < 0.01)
        #expect(abs(frame.minY - (96 * zoom - 14)) < 0.01)
        #expect(abs(frame.width - (250 * zoom + 28)) < 0.01)
        #expect(view.lensFrameView.accessibilityValue == "4,0-fach")
        #expect(view.accessibilityElements?.contains { $0 as? UIView === view.lensFrameView } == true)
        #expect(view.layers.last === view.lensFrameView)

        #expect(!view.canLongPress(at: CGPoint(x: 100 * zoom, y: 110 * zoom)), "auf dem Rand des Rahmens kein langer Druck")
        #expect(view.canLongPress(at: CGPoint(x: 200 * zoom, y: 120 * zoom)))

        view.lensFrameView.onDrag?(.move, .zero, .began)
        view.lensFrameView.onDrag?(.move, CGPoint(x: 20 * zoom, y: -10 * zoom), .changed)
        #expect(abs((recorder.lensMoves.last?.x ?? 0) - 120) < 0.01)
        #expect(abs((recorder.lensMoves.last?.y ?? 0) - 86) < 0.01)
        view.lensFrameView.onDrag?(.move, CGPoint(x: 30 * zoom, y: 0), .ended)
        #expect(recorder.lensMoves.count == 3)

        view.dragLens(.resize, translation: CGPoint(x: 50 * zoom, y: 2 * zoom), state: .changed)
        #expect(abs((recorder.lensWidths.last ?? 0) - 300) < 0.01)
        view.dragLens(.resize, translation: CGPoint(x: 1 * zoom, y: 22 * zoom), state: .ended)
        #expect(abs((recorder.lensWidths.last ?? 0) - 350) < 0.01, "die größere Richtung zählt")
        view.lensFrameView.onAdjust?(1)
        #expect(abs((recorder.lensWidths.last ?? 0) - 275) < 0.01)
        view.lensFrameView.onAdjust?(-1)
        #expect(abs((recorder.lensWidths.last ?? 0) - 250 / 1.1) < 0.01)

        view.canvas.zoomScale = zoom * 1.5
        view.scrollViewDidZoom(view.canvas)
        #expect(abs(view.lensFrameView.frame.width - (250 * zoom * 1.5 + 28)) < 0.01)

        view.showLens(nil)
        #expect(view.lensFrameView.isHidden)
        let moves = recorder.lensMoves.count
        view.dragLens(.move, translation: .zero, state: .began)
        view.adjustLens(1)
        view.revealLens(animated: false)
        #expect(recorder.lensMoves.count == moves)
        window.isHidden = true
    }

    @Test("Das Blatt folgt dem Rahmen: nach dem Versetzen, nach geänderter Höhe und nach neuem Einpassen")
    func reveal() {
        let (view, _, window) = LensViewSupport.canvas()
        let zoom = view.canvas.zoomScale
        let low = CGRect(x: 24, y: 760, width: 250, height: 55)
        view.showLens(low)
        view.revealLens(animated: false)
        let bottom = low.maxY * zoom - view.canvas.contentOffset.y
        #expect(bottom <= view.canvas.bounds.height - PageCanvasView.bottomSpace + 1)
        let offset = view.canvas.contentOffset
        view.revealLens(animated: false)
        #expect(view.canvas.contentOffset == offset)

        view.frame.size.height = 600
        view.layoutIfNeeded()
        let shrunk = low.maxY * view.canvas.zoomScale - view.canvas.contentOffset.y
        #expect(shrunk <= 600 - PageCanvasView.bottomSpace + 1)

        view.frame.size.width = 700
        view.layoutIfNeeded()
        let refit = low.maxY * view.canvas.zoomScale - view.canvas.contentOffset.y
        #expect(refit <= 600 - PageCanvasView.bottomSpace + 1)
        #expect(refit > 0)
        window.isHidden = true
    }

    @Test("Striche aus dem Streifen: sofort auf dem Blatt, ein Schritt der einen Rückgängig-Folge, gemeldet und gespiegelt")
    func mirrored() async throws {
        let (view, recorder, window) = LensViewSupport.canvas()
        let mirror = MirrorRecorder()
        view.mirror = mirror
        let first = PKDrawing(strokes: [LensViewSupport.stroke(atX: 100)])
        let second = PKDrawing(strokes: [LensViewSupport.stroke(atX: 100), LensViewSupport.stroke(atX: 200)])

        view.applyMirroredDrawing(first, addedStroke: first.strokes[0].renderBounds, endedWithHold: false)
        #expect(view.canvas.drawing.strokes.count == 1)
        #expect(recorder.drawingChanges == 1)
        #expect(recorder.addedStrokes == [first.strokes[0].renderBounds])
        #expect(mirror.shown.last?.strokes.count == 1)
        #expect(view.canUndo)
        try await Task.sleep(for: .milliseconds(30))
        view.applyMirroredDrawing(second, addedStroke: second.strokes[1].renderBounds, endedWithHold: false)
        try await Task.sleep(for: .milliseconds(30))
        view.applyMirroredDrawing(first, addedStroke: nil, endedWithHold: true)
        try await Task.sleep(for: .milliseconds(30))
        #expect(recorder.addedStrokes.count == 2, "Radieren meldet keinen Strich")
        #expect(view.canvas.drawing.strokes.count == 1)

        view.undo()
        #expect(view.canvas.drawing.strokes.count == 2)
        #expect(mirror.shown.last?.strokes.count == 2)
        view.undo()
        view.undo()
        #expect(view.canvas.drawing.strokes.isEmpty)
        #expect(!view.canUndo)
        view.redo()
        #expect(view.canvas.drawing.strokes.count == 1)

        mirror.isBusy = true
        #expect(!view.isIdle)
        mirror.isBusy = false
        try await Task.sleep(for: .milliseconds(30))

        let circle = Support.stroke(Support.circlePoints(center: CGPoint(x: 300, y: 400), radius: 80))
        let withCircle = PKDrawing(strokes: [first.strokes[0], circle])
        view.applyMirroredDrawing(withCircle, addedStroke: circle.renderBounds, endedWithHold: true)
        try await Task.sleep(for: .milliseconds(200))
        #expect(view.canvas.drawing.strokes.last?.path.count != circle.path.count, "die Formenerkennung gilt auch im Streifen")
        #expect(mirror.shown.last == view.canvas.drawing)
        view.undo()
        #expect(view.canvas.drawing.strokes.last?.path.count == circle.path.count)

        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: second)
        #expect(mirror.shown.last?.strokes.count == 2)
        view.adoptExternalDrawing(first)
        #expect(mirror.shown.last?.strokes.count == 1)
        let shown = mirror.shown.count
        view.canvas.drawing = second
        if mirror.shown.count == shown {
            view.canvasViewDrawingDidChange(view.canvas)
        }
        #expect(mirror.shown.last?.strokes.count == 2)
        #expect(recorder.addedStrokes.last == second.strokes[1].renderBounds)
        window.isHidden = true
    }

    @Test("Vermittler: Rahmen und Vergrößerung auf dem Blatt, Ziehen ändert den Zustand, ein Strich im rechten Drittel fordert das Feld an")
    func coordinator() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let store = LensStore(defaults: fixture.defaults)
        let proxy = CanvasProxy()
        let coordinator = PageCanvas.Coordinator(model: model, toolbox: ToolboxStore(defaults: fixture.defaults), proxy: proxy, lens: store)
        let (view, _, window) = LensViewSupport.canvas()
        view.delegate = coordinator
        proxy.view = view
        coordinator.connect(view)
        coordinator.updateLens(on: view)
        #expect(view.lensFrameView.isHidden)

        store.show(LensViewSupport.page)
        store.setStripSize(LensViewSupport.strip)
        store.toggle()
        #expect(store.lens?.window.origin == CGPoint(x: 24, y: 0), "der sichtbare Ausschnitt kommt von der Fläche")
        coordinator.updateLens(on: view)
        #expect(view.lensWindow == store.lens?.window)
        #expect(view.lensFrameView.accessibilityValue?.hasPrefix("2") == true)
        #expect(coordinator.revealedLens == store.revealVersion)

        coordinator.pageCanvas(view, didResizeLensToWidth: 250)
        coordinator.pageCanvas(view, didMoveLensTo: CGPoint(x: 30, y: 96))
        #expect(store.lens?.window == CGRect(x: 30, y: 96, width: 250, height: 55))
        #expect(view.lensWindow == store.lens?.window)
        #expect(view.lensFrameView.accessibilityValue?.hasPrefix("4") == true)
        coordinator.pageCanvas(view, didAddStrokeWith: CGRect(x: 250, y: 100, width: 10, height: 10))
        #expect(store.lens?.field?.kind == .advance)

        store.move(to: CGPoint(x: 24, y: 760))
        store.nudge(1)
        #expect(coordinator.revealedLens != store.revealVersion)
        coordinator.updateLens(on: view)
        #expect(coordinator.revealedLens == store.revealVersion)
        view.revealLens(animated: false)
        #expect(view.canvas.contentOffset.y > 0, "das Blatt folgt dem Fenster")
        store.turnOff()
        coordinator.updateLens(on: view)
        #expect(view.lensFrameView.isHidden)

        let plain = PageCanvas.Coordinator(model: model, toolbox: ToolboxStore(defaults: fixture.defaults), proxy: proxy)
        plain.updateLens(on: view)
        plain.pageCanvas(view, didMoveLensTo: .zero)
        plain.pageCanvas(view, didResizeLensToWidth: 300)
        plain.pageCanvas(view, didAddStrokeWith: .zero)
        #expect(view.lensFrameView.isHidden)
        await model.close()
        window.isHidden = true
    }
}

@Suite("Lupe: Schreibstreifen")
@MainActor
struct LensStripTests {
    /// Schreibstreifen in einem Fenster, mit dem Stift als Werkzeug; der Finger schreibt nicht.
    ///
    /// - Returns: Streifen und Fenster.
    func makeStrip() -> (strip: LensStripView, window: UIWindow) {
        let strip = LensStripView(frame: CGRect(origin: .zero, size: LensViewSupport.strip))
        let window = Support.host(strip, size: CGSize(width: 1000, height: 400))
        strip.frame = CGRect(origin: .zero, size: LensViewSupport.strip)
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = false
        strip.apply(state)
        return (strip, window)
    }

    @Test("Fläche des Streifens: eigene Rückgängig-Folge, Zoom und Ausschnitt nach dem Fenster")
    func pane() {
        let (strip, window) = makeStrip()
        let pane = strip.panes[0]
        #expect(pane.canvas.undoManager === pane.canvas.discardedUndo)
        #expect(pane.canvas.subviews.allSatisfy { $0.undoManager === pane.canvas.discardedUndo })
        #expect(pane.canvas.undoManager !== window.undoManager)
        #expect(!pane.canvas.isScrollEnabled)
        #expect(pane.canvas.pinchGestureRecognizer?.isEnabled != true)

        pane.show(window: CGRect(x: 100, y: 200, width: 250, height: 55), pageSize: PaperFormat.a4Portrait.size, stripSize: LensViewSupport.strip)
        #expect(abs(pane.canvas.zoomScale - 4) < 0.001)
        #expect(abs(pane.canvas.contentOffset.x - 400) < 0.01)
        #expect(abs(pane.canvas.contentOffset.y - 800) < 0.01)
        #expect(pane.canvas.frame == CGRect(origin: .zero, size: LensViewSupport.strip))
        #expect(pane.underlay.shownWindow == CGRect(x: 100, y: 200, width: 250, height: 55))
        pane.show(window: CGRect(x: 0, y: 0, width: 500, height: 110), pageSize: PaperFormat.a4Portrait.size, stripSize: LensViewSupport.strip)
        #expect(abs(pane.canvas.zoomScale - 2) < 0.001)
        #expect(pane.canvas.contentOffset == .zero)
        pane.show(window: .zero, pageSize: PaperFormat.a4Portrait.size, stripSize: LensViewSupport.strip)
        #expect(pane.shownWindow == CGRect(x: 0, y: 0, width: 500, height: 110))

        let drawing = PKDrawing(strokes: [LensViewSupport.stroke(atX: 100)])
        pane.isStale = true
        pane.setDrawing(drawing)
        #expect(pane.canvas.drawing.strokes.count == 1)
        #expect(!pane.isStale && pane.knownStrokeCount == 1)
        // Der Beobachter läuft neben der Zeichengeste mit: Keine andere Geste beendet ihn, und die Fläche erlaubt es auch auf Nachfrage.
        let drawingGesture = pane.canvas.drawingGestureRecognizer
        #expect(pane.observer.delegate === pane && !pane.observer.canBePrevented(by: drawingGesture))
        #expect(pane.gestureRecognizer(pane.observer, shouldRecognizeSimultaneouslyWith: drawingGesture))
        #expect(LensPane(coder: NSCoder()) == nil)
        #expect(LensCanvasView().inputView?.bounds.isEmpty == true, "PencilKit ruft hier keine Bildschirmtastatur")
        #expect(LensStripView(coder: NSCoder()) == nil)
        window.isHidden = true
    }

    @Test("Untergrund: Papier im Fenster, daneben die Tischfarbe")
    func underlay() {
        let view = LensUnderlayView(frame: CGRect(origin: .zero, size: LensViewSupport.strip))
        let empty = AssignmentSupport.image(size: view.bounds.size) {
            if let context = UIGraphicsGetCurrentContext() {
                view.layer.render(in: context)
            }
        }
        #expect(abs(AssignmentSupport.pixel(empty, x: 20, y: 40).red - 0.84) < 0.03, "ohne Seite nur die Tischfarbe")
        var page = PageMetadata(paper: PaperSettings(style: .lined, format: .a4Portrait), createdAt: Date(), modifiedAt: Date())
        page.elements = [PageElement.text(frame: PageFrame(x: 500, y: 100, width: 80, height: 30), text: "Zelle")]
        view.input = PageRenderInput(page: page, drawing: nil)
        view.shownWindow = CGRect(x: 445, y: 96, width: 250, height: 55)
        view.setNeedsDisplay()
        let image = AssignmentSupport.image(size: view.bounds.size) {
            if let context = UIGraphicsGetCurrentContext() {
                view.layer.render(in: context)
            }
        }
        let paper = AssignmentSupport.pixel(image, x: 20, y: 40)
        let desk = AssignmentSupport.pixel(image, x: 900, y: 40)
        #expect(paper.red > 0.97 && paper.green > 0.97)
        #expect(abs(desk.red - 0.84) < 0.03, "neben dem Blatt liegt die Tischfarbe")
    }

    @Test("Fenster in voller Breite; das Feld zeigt das nächste Fenster über dem linken Drittel")
    func field() {
        let (strip, window) = makeStrip()
        strip.show(nil)
        #expect(strip.panes.allSatisfy { $0.isHidden })
        var lens = LensViewSupport.lens()
        strip.show(lens)
        let active = strip.activePane
        #expect(!active.isHidden && strip.fieldPane.isHidden)
        #expect(active.frame == CGRect(origin: .zero, size: LensViewSupport.strip))
        #expect(active.shownWindow == lens.window)
        #expect(active.canvas.accessibilityIdentifier == "lens.strip")
        #expect(!strip.isFieldShown && strip.fieldCloseButton.isHidden && strip.fieldTint.isHidden)

        lens.noteStroke(bounds: lens.rightThird)
        strip.show(lens)
        let field = strip.fieldPane
        #expect(strip.isFieldShown)
        #expect(!field.isHidden)
        #expect(abs(field.frame.width - 1000.0 / 3.0) < 0.01)
        #expect(field.frame.height == 220)
        #expect(field.shownWindow == lens.field?.window)
        #expect(abs(field.canvas.contentOffset.x - (30 + 250 * 2.0 / 3.0) * 4) <= 0.5, "bis auf die Rundung auf ganze Bildpunkte")
        #expect(abs(field.underlay.shownWindow.minX * 4 - field.canvas.contentOffset.x) < 0.001, "der Untergrund folgt dem tatsächlichen Ausschnitt")
        #expect(field.canvas.frame.width == 1000, "die Fläche des Felds hat schon die volle Breite")
        #expect(field.canvas.accessibilityIdentifier == "lens.field")
        #expect(!strip.fieldTint.isHidden && !strip.fieldCloseButton.isHidden)
        #expect(strip.fieldLineMark.isHidden)
        #expect(strip.subviews.last === strip.fieldCloseButton)
        #expect(active.shownWindow == lens.window, "das Fenster bleibt daneben stehen")

        var dismissed = 0
        strip.onDismissField = { dismissed += 1 }
        strip.fieldCloseButton.sendActions(for: .touchUpInside)
        if dismissed == 0 {
            strip.closeField()
        }
        #expect(dismissed == 1)
        #expect(!strip.isFieldShown && field.isHidden && strip.fieldCloseButton.isHidden)

        lens.move(to: CGPoint(x: 340, y: 96))
        lens.noteStroke(bounds: lens.rightThird)
        strip.show(lens)
        #expect(lens.field?.kind == .newLine)
        #expect(!strip.fieldLineMark.isHidden, "am Zeilenende zeigt das Feld den Anfang der nächsten Zeile")
        #expect(abs(strip.fieldPane.canvas.contentOffset.y - (96 + lens.lineStep) * 4) <= 0.5)
        window.isHidden = true
    }

    @Test("Ansetzen im Feld: Die Fläche des Felds wird unverändert zur Schreibfläche")
    func accept() {
        let (strip, window) = makeStrip()
        var lens = LensViewSupport.lens()
        lens.noteStroke(bounds: lens.rightThird)
        strip.show(lens)
        let field = strip.fieldPane
        let previous = strip.activePane
        let offset = field.canvas.contentOffset
        var accepted = 0
        strip.onAcceptField = { accepted += 1 }

        strip.track(.began, in: previous, at: CGPoint(x: 600, y: 100), time: 0, touchType: .pencil)
        #expect(accepted == 0, "rechts vom Feld gilt das alte Fenster")
        strip.track(.began, in: field, at: CGPoint(x: 100, y: 100), time: 1, touchType: .direct)
        #expect(accepted == 0, "der Finger schreibt nur, wenn das Schreiben mit dem Finger eingeschaltet ist")
        #expect(!strip.canDraw(with: .direct) && strip.canDraw(with: .pencil))

        strip.track(.began, in: field, at: CGPoint(x: 100, y: 100), time: 2, touchType: .pencil)
        #expect(accepted == 1)
        #expect(strip.activePane === field)
        #expect(field.frame == CGRect(origin: .zero, size: LensViewSupport.strip))
        #expect(field.canvas.contentOffset == offset, "die Fläche wird beim Aufdecken nicht angefasst")
        #expect(field.canvas.frame == CGRect(origin: .zero, size: LensViewSupport.strip))
        #expect(previous.isHidden)
        #expect(!strip.isFieldShown && strip.fieldTint.isHidden)
        #expect(field.canvas.accessibilityIdentifier == "lens.strip")
        strip.acceptField()
        #expect(accepted == 1)

        lens.acceptField()
        strip.show(lens)
        #expect(strip.activePane === field)
        #expect(field.canvas.contentOffset == offset)
        #expect(strip.fieldPane.isHidden)

        strip.apply(ToolboxState.standard())
        #expect(strip.canDraw(with: .direct))
        lens.noteStroke(bounds: lens.rightThird)
        strip.show(lens)
        strip.track(.began, in: strip.fieldPane, at: CGPoint(x: 50, y: 50), time: 3, touchType: .direct)
        #expect(accepted == 2)
        #expect(strip.activePane === previous)

        var elements = ToolboxState.standard()
        elements.select(.elements)
        strip.apply(elements)
        #expect(!strip.canDraw(with: .pencil))
        #expect(!LensStripView(frame: .zero).canDraw(with: .pencil))
        window.isHidden = true
    }

    @Test("Zeichnung: Änderungen gehen an das Blatt, ein geführtes Werkzeug wird abgewartet, das Blatt spiegelt zurück")
    func drawing() {
        let (strip, window) = makeStrip()
        let lens = LensViewSupport.lens()
        strip.show(lens)
        let pane = strip.activePane
        let other = strip.fieldPane
        var drawn: [(PKDrawing, CGRect?, Bool)] = []
        strip.onDraw = { drawing, added, held in
            drawn.append((drawing, added, held))
        }
        let first = PKDrawing(strokes: [LensViewSupport.stroke(atX: 100)])
        let second = PKDrawing(strokes: [LensViewSupport.stroke(atX: 100), LensViewSupport.stroke(atX: 200)])

        strip.sheetDidShow(first)
        #expect(pane.canvas.drawing.strokes.count == 1)
        #expect(other.isStale, "die ausgeblendete Fläche holt die Zeichnung beim Einblenden nach")
        #expect(drawn.isEmpty, "vom Programm gesetzte Zeichnungen werden nicht gemeldet")
        #expect(strip.latestDrawing.strokes.count == 1)

        strip.track(.began, in: pane, at: CGPoint(x: 700, y: 60), time: 10, touchType: .pencil)
        strip.track(.moved, in: pane, at: CGPoint(x: 760, y: 60), time: 10.1, touchType: .pencil)
        strip.track(.ended, in: pane, at: CGPoint(x: 760, y: 60), time: 11, touchType: .pencil)
        #expect(pane.touch.endedWithHold)
        pane.canvas.drawing = second
        if drawn.isEmpty {
            strip.canvasViewDrawingDidChange(pane.canvas)
        }
        #expect(drawn.count == 1)
        #expect(drawn.first?.0.strokes.count == 2)
        #expect(drawn.first?.1 == second.strokes[1].renderBounds)
        #expect(drawn.first?.2 == true)
        #expect(!pane.touch.endedWithHold)
        #expect(strip.latestDrawing.strokes.count == 2)
        #expect(pane.canvas.discardedUndo.canUndo == false)

        #expect(!strip.isBusy)
        strip.canvasViewDidBeginUsingTool(pane.canvas)
        #expect(strip.isBusy)
        pane.canvas.drawing = first
        strip.canvasViewDrawingDidChange(pane.canvas)
        #expect(drawn.count == 1, "während des Radierens wird gewartet")
        #expect(pane.hasPendingChange)
        strip.canvasViewDidEndUsingTool(pane.canvas)
        #expect(drawn.count == 2)
        #expect(drawn.last?.1 == nil)
        #expect(!strip.isBusy)
        strip.canvasViewDidEndUsingTool(pane.canvas)
        #expect(drawn.count == 2)
        strip.canvasViewDidBeginUsingTool(PKCanvasView())
        strip.canvasViewDidEndUsingTool(PKCanvasView())
        strip.canvasViewDrawingDidChange(PKCanvasView())
        #expect(drawn.count == 2)

        let beside = Support.stroke([CGPoint(x: 700, y: 100), CGPoint(x: 720, y: 110)])
        pane.canvas.drawing = PKDrawing(strokes: [first.strokes[0], beside])
        if pane.canvas.drawing.strokes.count == 2 {
            strip.canvasViewDrawingDidChange(pane.canvas)
        }
        #expect(drawn.count == 2, "ein Strich neben dem Blatt wird verworfen")
        #expect(pane.canvas.drawing.strokes.count == 1)
        strip.tintColor = .systemRed
        #expect(strip.fieldTint.backgroundColor == UIColor.systemRed.withAlphaComponent(0.12))

        var withField = lens
        withField.noteStroke(bounds: lens.rightThird)
        strip.show(withField)
        #expect(!other.isStale)
        #expect(other.canvas.drawing.strokes.count == 1, "das Feld zeigt das zuletzt Geschriebene")
        strip.onDraw = { drawing, _, _ in
            strip.sheetDidShow(drawing)
        }
        pane.canvas.drawing = second
        strip.canvasViewDrawingDidChange(pane.canvas)
        #expect(other.canvas.drawing.strokes.count == 2, "ein neuer Strich erscheint sofort auch im Feld")
        #expect(pane.knownStrokeCount == 2)
        window.isHidden = true
    }

    @Test("Untergrund des Streifens: Seite ohne Handschrift, mit Aufträgen")
    func page() {
        let (strip, window) = makeStrip()
        let page = PageMetadata(paper: PaperSettings(style: .squared, format: .a4Portrait), createdAt: Date(), modifiedAt: Date())
        var input = PageRenderInput(page: page, drawing: PKDrawing(strokes: [LensViewSupport.stroke(atX: 100)]))
        input.assignments = [Assignment(kind: .own, y: 100, createdAt: Date())]
        strip.showPage(input)
        #expect(strip.panes.allSatisfy { $0.underlay.input?.drawing == nil })
        #expect(strip.panes.allSatisfy { $0.underlay.input?.assignments.count == 1 })
        #expect(strip.panes[0].underlay.input?.page == page)
        strip.showPage(nil)
        #expect(strip.panes.allSatisfy { $0.underlay.input == nil })
        window.isHidden = true
    }
}

@Suite("Lupe: Ansichten")
@MainActor
struct LensPanelTests {
    @Test("Leiste und Schreibfläche lassen sich darstellen; der Streifen ist mit dem Blatt verbunden")
    func panel() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let toolbox = ToolboxStore(defaults: fixture.defaults)
        let proxy = CanvasProxy()
        let (view, _, window) = LensViewSupport.canvas()
        proxy.view = view
        let store = LensStore(defaults: fixture.defaults)
        store.show(LensViewSupport.page)
        store.toggle()
        await Support.renderAndWait(LensPanel(model: model, toolbox: toolbox, proxy: proxy, lens: store), size: CGSize(width: 900, height: 300))
        #expect(store.stripSize.height == LensStore.stripHeight)
        #expect(store.lens != nil)

        let strip = LensStrip(model: model, toolbox: toolbox, proxy: proxy, lens: store)
        let host = UIHostingController(rootView: strip)
        let panelWindow = Support.window(size: CGSize(width: 900, height: 300))
        panelWindow.rootViewController = host
        panelWindow.makeKeyAndVisible()
        host.view.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(300))
        let stripView = try #require(view.mirror as? LensStripView)
        #expect(stripView.lens == store.lens)
        store.noteStroke(bounds: try #require(store.lens).rightThird)
        stripView.onDraw?(PKDrawing(strokes: [LensViewSupport.stroke(atX: 100)]), nil, false)
        #expect(view.canvas.drawing.strokes.count == 1)
        let before = store.lens?.window
        stripView.onAcceptField?()
        #expect(store.lens?.window != before)
        store.noteStroke(bounds: try #require(store.lens).rightThird)
        stripView.onDismissField?()
        #expect(store.lens?.field == nil)
        panelWindow.isHidden = true
        await model.close()
        window.isHidden = true
    }

    @Test("Bildschirmtastatur: erst ab nennenswerter Höhe weicht der Streifen")
    func keyboard() {
        #expect(!NoteEditorView.keyboardCovers(nil, screenHeight: 1000))
        #expect(!NoteEditorView.keyboardCovers(CGRect(x: 0, y: 1000, width: 800, height: 300), screenHeight: 1000))
        #expect(!NoteEditorView.keyboardCovers(CGRect(x: 0, y: 945, width: 800, height: 55), screenHeight: 1000))
        #expect(NoteEditorView.keyboardCovers(CGRect(x: 0, y: 600, width: 800, height: 400), screenHeight: 1000))

        let name = UIResponder.keyboardWillChangeFrameNotification
        #expect(!NoteEditorView.keyboardCovers(Notification(name: name)), "ohne Rahmen der Tastatur bleibt der Streifen stehen")
        let window = Support.window(size: CGSize(width: 400, height: 300))
        if let screen = window.windowScene?.screen {
            let height = screen.bounds.height
            let shown = [UIResponder.keyboardFrameEndUserInfoKey: CGRect(x: 0, y: height - 300, width: 400, height: 300)]
            #expect(NoteEditorView.keyboardCovers(Notification(name: name, object: screen, userInfo: shown)))
            let hidden = [UIResponder.keyboardFrameEndUserInfoKey: CGRect(x: 0, y: height, width: 400, height: 300)]
            #expect(!NoteEditorView.keyboardCovers(Notification(name: name, object: screen, userInfo: hidden)))
            #expect(!NoteEditorView.keyboardCovers(Notification(name: name, object: screen)))
            #expect(NoteEditorView.keyboardCovers(Notification(name: name, object: nil, userInfo: shown)), "ohne Bildschirm in der Meldung gilt der der App")
        }
        window.isHidden = true
    }
}
