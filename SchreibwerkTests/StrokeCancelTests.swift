//
//  StrokeCancelTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-92, SW-88, SW-89)
//
//  Zweck: Tests zum gemeinsamen Abbrechen eines begonnenen Strichs, zur
//  gemeinsamen Verfolgung einer Berührung und zu dem, was die runde
//  Stiftpalette an der Stelle eines langen Drucks anlegt.
//
//  `bothGestures` zeigt den Fehler aus SW-92: Am Stand von 0.6.2 sperrten
//  Whiteboard und Formenerkennung nur die genannte Zeichengeste.
//  `drawingGestures` hält die Annahme fest, auf der das Abbrechen beruht:
//  PencilKit führt auf einer Fläche zwei Zeichengesten und nennt nur eine.
//  Geprüft mit iOS und iPadOS 27.2. Schlägt der Test an, hat eine
//  Systemversion das geändert; dann ist `drawingRecognizers` zu prüfen.
//
//  Abhängigkeiten: Testing, PencilKit, SchreibwerkKern, Schreibwerk.
//

import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

/// Geste, die mitzählt, wie oft sie gesperrt wurde.
private final class CountingGesture: UIGestureRecognizer {
    /// Zahl der Sperrungen.
    var locks = 0

    /// Zählt jede Sperrung.
    override var isEnabled: Bool {
        didSet {
            if !isEnabled {
                locks += 1
            }
        }
    }
}

/// Zählt über die Beobachtung des Systems, wie oft fremde Gesten gesperrt werden – auch solche von PencilKit, die sich nicht ableiten lassen.
private final class LockWatch: NSObject {
    /// Beobachtete Gesten.
    private let gestures: [UIGestureRecognizer]
    /// Zahl der Sperrungen je Geste.
    private var locks: [ObjectIdentifier: Int] = [:]

    /// Zahl der Sperrungen in der Reihenfolge der Gesten.
    var counts: [Int] {
        gestures.map { locks[ObjectIdentifier($0)] ?? 0 }
    }

    /// Beginnt zu beobachten.
    ///
    /// - Parameter gestures: Gesten.
    init(_ gestures: [UIGestureRecognizer]) {
        self.gestures = gestures
        super.init()
        gestures.forEach { $0.addObserver(self, forKeyPath: "enabled", options: [.new], context: nil) }
    }

    /// Beendet das Beobachten.
    func stop() {
        gestures.forEach { $0.removeObserver(self, forKeyPath: "enabled") }
    }

    /// Zählt eine Sperrung.
    ///
    /// - Parameter gesture: Kennung der Geste.
    private func count(_ gesture: ObjectIdentifier) {
        locks[gesture, default: 0] += 1
    }

    /// Nimmt eine Änderung von „enabled“ entgegen; gezählt wird nur das Sperren.
    ///
    /// - Parameters:
    ///   - keyPath: Name der Eigenschaft.
    ///   - object: Geste.
    ///   - change: neuer Wert.
    ///   - context: unbenutzt.
    nonisolated override func observeValue(
        forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?
    ) {
        guard let gesture = object as? UIGestureRecognizer, change?[.newKey] as? Bool == false else {
            return
        }
        let id = ObjectIdentifier(gesture)
        MainActor.assumeIsolated {
            count(id)
        }
    }
}

@Suite("Begonnenen Strich abbrechen", .serialized)
struct StrokeCancelTests {
    @Test("SW-92: Langer Druck auf dem Whiteboard und eine erkannte Form brechen beide Zeichengesten ab, nicht nur die genannte")
    func bothGestures() {
        let (view, _, window) = BoardSupport.canvas()
        view.apply(ToolboxStore(defaults: Support.defaults()).state, isRulerOn: false, isReadOnly: false)
        let point = BoardSupport.contentPoint(CGPoint(x: 40, y: 40), in: view)
        let boardWatch = LockWatch(view.canvas.drawingRecognizers)
        view.track(.began, at: point, time: 1)
        view.touch.longPressTimerFired()
        #expect(boardWatch.counts == [1, 1], "Whiteboard, langer Druck: \(boardWatch.counts)")
        boardWatch.stop()
        view.track(.ended, at: point, time: 2)
        window.isHidden = true

        let canvas = PKCanvasView(frame: CGRect(x: 0, y: 0, width: 400, height: 400)), hold = ShapeHoldController()
        let host = Support.host(canvas)
        hold.attach(to: canvas)
        let holdWatch = LockWatch(canvas.drawingRecognizers)
        hold.cancelStroke()
        #expect(holdWatch.counts == [1, 1], "Formenerkennung: \(holdWatch.counts)")
        holdWatch.stop()
        host.isHidden = true
    }

    @Test("SW-92: PencilKit führt auf einer frischen Fläche zwei Zeichengesten und nennt eine davon")
    func drawingGestures() {
        let canvas = PKCanvasView(frame: CGRect(x: 0, y: 0, width: 400, height: 400))
        let window = Support.host(canvas)
        let found = canvas.drawingRecognizers
        #expect(found.count == 2, "Zeichengesten: \(found.map { String(describing: type(of: $0)) })")
        #expect(found.first === canvas.drawingGestureRecognizer)
        #expect(Set(found.map { ObjectIdentifier(type(of: $0)) }).count == 1)
        window.isHidden = true
    }

    @Test("Abbrechen sperrt eine Geste kurz und gibt sie wieder frei; eine gesperrte bleibt gesperrt")
    func cancelling() {
        let gesture = CountingGesture()
        gesture.cancelCurrent()
        #expect(gesture.locks == 1 && gesture.isEnabled)
        gesture.isEnabled = false
        gesture.cancelCurrent()
        #expect(gesture.locks == 2 && !gesture.isEnabled)
        let canvas = PKCanvasView()
        canvas.drawingGestureRecognizer.isEnabled = false
        canvas.cancelInput()
        #expect(!canvas.drawingGestureRecognizer.isEnabled && canvas.panGestureRecognizer.isEnabled)
    }

    @Test("Berührung verfolgen: Die Hand beendet eine Form am Stift – außer im Schreibstreifen und auf dem Zettel; ein zweiter Finger wird gemeldet")
    func discarding() {
        for keepsShape in [false, true] {
            let canvas = PKCanvasView(frame: CGRect(x: 0, y: 0, width: 400, height: 400)), tracker = StrokeTracker()
            canvas.tool = PKInkingTool(.pen, color: .black, width: 4)
            tracker.keepsShapeUnderHand = keepsShape
            tracker.attach(to: canvas)
            var clock: TimeInterval = 0, seconds = 0, taps = 0
            tracker.shapeHold.now = { clock }
            tracker.shapeHold.isAllowed = { true }
            tracker.onSecondTouch = { seconds += 1 }
            tracker.onTap = { _ in taps += 1 }
            tracker.track(.began, at: CGPoint(x: 10, y: 10), time: 0)
            for step in 1...20 {
                tracker.track(.moved, at: CGPoint(x: 10 + 10 * CGFloat(step), y: 10), time: 0.01 * Double(step))
            }
            clock = 1
            tracker.shapeHold.holdTimerFired()
            #expect(tracker.shapeHold.isShaping)
            tracker.track(.discarded, at: .zero, time: 1.1)
            #expect(tracker.shapeHold.isShaping == keepsShape && !tracker.hasActiveTouch)
            tracker.track(.began, at: .zero, time: 2)
            tracker.track(.began, at: .zero, time: 2.1, touchCount: 2)
            #expect(seconds == 1)
            tracker.track(.ended, at: .zero, time: 2.2)
            #expect(taps == 0, "zwei Finger sind kein Tipp")
            tracker.track(.began, at: .zero, time: 3)
            tracker.track(.ended, at: .zero, time: 3.1)
            #expect(taps == 1)
        }
    }

    @Test("SW-89: Langer Druck auf einen Zettel meldet die Stelle und verwirft den Strich; ohne Zettel unter der Schreibfläche nicht")
    func longPressOnSlip() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000)), recorder = CanvasRecorder()
        view.delegate = recorder
        let window = Support.host(view)
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        view.apply(.standard(), isRulerOn: false, isReadOnly: false)
        view.layoutIfNeeded()
        let touch = view.slipsView.pen.pane.touch
        touch.track(.began, at: CGPoint(x: 20, y: 60), time: 1)
        touch.longPressTimerFired()
        #expect(recorder.slipPresses.isEmpty && !touch.didLongPress)
        touch.track(.ended, at: CGPoint(x: 20, y: 60), time: 2)

        let board = fixture.model.slips
        view.showSlips(board)
        let slip = try #require(board.add(.yellow, at: CGPoint(x: 300, y: 300), on: PageSize(view.pageSize)))
        view.showSlips(board)
        let zoom = view.canvas.zoomScale
        _ = view.slipsView.hitTest(CGPoint(x: 300 * zoom, y: 320 * zoom), with: nil)
        #expect(view.slipsView.pen.slipID == slip.id)
        touch.track(.began, at: CGPoint(x: 20, y: 60), time: 3)
        touch.longPressTimerFired()
        #expect(touch.didLongPress && recorder.slipPresses.count == 1 && recorder.longPresses.isEmpty)
        let expected = view.convert(CGPoint(x: 20, y: 60), from: view.slipsView.pen.pane.canvas)
        #expect(recorder.slipPresses.first == expected)
        window.isHidden = true
        await fixture.model.close()
    }

    @Test("SW-88: Aus der Palette entstehen Form und Zettel an der Stelle des langen Drucks; ohne Stelle warten sie auf einen Tipp")
    func inserting() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        let toolbox = ToolboxStore(defaults: fixture.defaults), proxy = CanvasProxy()
        toolbox.update { $0.select(.eraser) }
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000)), recorder = CanvasRecorder()
        view.delegate = recorder
        proxy.view = view
        let window = Support.host(view)
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        view.apply(.standard(), isRulerOn: false, isReadOnly: false)
        view.layoutIfNeeded()
        view.showSlips(fixture.model.slips)
        let insertion = CanvasInsertion(proxy: proxy, toolbox: toolbox), place = CGPoint(x: 400, y: 450)
        let onPage = view.pagePoint(for: view.canvas.convert(place, from: view))

        proxy.openRing(at: CanvasProxy.RingAnchor(point: place, pageY: 0))
        insertion.insertShape(.ellipse)
        let shape = try #require(view.elementsView.elements.first)
        #expect(!proxy.isRingShown && proxy.placing == nil && shape.shape?.outline == .ellipse)
        #expect(hypot(shape.frame.cgRect.midX - onPage.x, shape.frame.cgRect.midY - onPage.y) < 1)
        #expect(view.elementsView.selectedID == nil && toolbox.state.activeTool == .eraser, "das Werkzeug bleibt, der Stift schreibt gleich weiter")

        proxy.openRing(at: CanvasProxy.RingAnchor(point: place, pageY: 0))
        insertion.insertSlip()
        let slip = try #require(fixture.model.slips.items.first)
        #expect(hypot(slip.note.frame.cgRect.midX - onPage.x, slip.note.frame.cgRect.midY - onPage.y) < 1)
        #expect(!proxy.isRingShown && toolbox.state.activeTool == .pen, "auf dem neuen Zettel schreibt der Stift")

        proxy.toggleRing()
        insertion.insertShape(.rectangle)
        #expect(proxy.placing == .shape && !proxy.isRingShown)
        proxy.cancelPlacing()
        insertion.insertSlip(canWrite: false)
        #expect(proxy.placing == .slip)
        proxy.cancelPlacing()
        #expect(view.elementsView.elements.count == 1 && fixture.model.slips.items.count == 1)
        window.isHidden = true

        // Whiteboard: die Form liegt an der Stelle, das Werkzeug bleibt.
        let board = BoardCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 600))
        let boardWindow = Support.host(board, size: CGSize(width: 800, height: 600))
        board.apply(.standard(), isRulerOn: false, isReadOnly: false)
        board.insert(ShapeLook(outline: .rectangle, fillHex: "#112233", lineHex: nil), at: CGPoint(x: 200, y: 300))
        let frame = try #require(board.elementsView.elements.first?.frame.cgRect)
        let shown = board.viewRect(forBoardRect: frame)
        #expect(hypot(shown.midX - 200, shown.midY - 300) < 1 && board.elementsView.selectedID == nil && board.canUndo)
        boardWindow.isHidden = true
        await fixture.model.close()
    }
}
