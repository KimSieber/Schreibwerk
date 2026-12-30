//
//  ShapeHoldTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 20.12.2026 (v0.4.3)
//
//  Zweck: Prüft die Formenerkennung noch vor dem Abheben (SW-44) auf
//  Blatt, Fläche und Schreibstreifen: Umwandeln beim Ruhen, die Form am
//  Stift, Übernehmen beim Abheben mit zwei Schritten für „Rückgängig“,
//  die Fälle ohne Umwandeln, die Ansicht der Form und den einmaligen
//  Hinweis. Dazu das Lupenfenster, das der Finger im Inneren verschiebt
//  (SW-46).
//
//  Abhängigkeiten: Testing, UIKit, PencilKit, SchreibwerkKern, Schreibwerk
//  (TestSupport, EditorCanvasTests, BoardCanvasTests, LensViewTests).
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

/// Uhr, die ein Test stellt.
@MainActor
final class TestClock {
    /// Jetziger Zeitpunkt in Sekunden.
    var time: TimeInterval = 100
}

@Suite("Formenerkennung vor dem Abheben")
@MainActor
struct ShapeHoldTests {
    /// Blatt in einem Fenster mit dem ersten Stift; die Uhr der Formenerkennung stellt der Test.
    ///
    /// - Parameter state: Zustand der Stiftleiste.
    /// - Returns: Blatt, Aufzeichnung, Fenster und Uhr.
    private func makeSheet(
        _ state: ToolboxState = .standard()
    ) -> (view: PageCanvasView, recorder: CanvasRecorder, window: UIWindow, clock: TestClock) {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        let recorder = CanvasRecorder()
        view.delegate = recorder
        let window = Support.host(view)
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing())
        view.apply(state, isRulerOn: false, isReadOnly: false)
        let clock = TestClock()
        view.shapeHold.now = { clock.time }
        view.shapeHold.defaults = Self.emptyDefaults()
        return (view, recorder, window, clock)
    }

    /// Leere Einstellungen nur für einen Test: Die Maße der Stifte hängen so nicht von anderen Tests ab.
    ///
    /// - Returns: Einstellungen ohne Inhalt.
    static func emptyDefaults() -> UserDefaults {
        let name = "ShapeHoldTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    /// Vergleicht ein Maß; PencilKit legt Größe und Deckkraft gerundet ab.
    ///
    /// - Parameters:
    ///   - measure: Maß.
    ///   - side: erwartete Größe.
    ///   - opacity: erwartete Deckkraft.
    /// - Returns: `true` bei Übereinstimmung auf ein Hundertstel.
    static func isNear(_ measure: InkMeasure?, side: CGFloat, opacity: CGFloat) -> Bool {
        guard let measure else {
            return false
        }
        return abs(measure.size.width - side) < 0.01 && abs(measure.size.height - side) < 0.01 && abs(measure.opacity - opacity) < 0.01
    }

    /// Prüft, ob alle Punkte eines Strichs eine Größe und Deckkraft haben.
    ///
    /// - Parameters:
    ///   - stroke: Strich.
    ///   - side: erwartete Größe.
    ///   - opacity: erwartete Deckkraft.
    /// - Returns: `true`, wenn der Strich Punkte hat und alle übereinstimmen.
    static func has(_ stroke: PKStroke?, side: CGFloat, opacity: CGFloat) -> Bool {
        guard let stroke, stroke.path.count > 0 else {
            return false
        }
        return stroke.path.allSatisfy { isNear(InkMeasure(size: $0.size, opacity: $0.opacity), side: side, opacity: opacity) }
    }

    /// Strich, wie PencilKit ihn ablegt: Größe und Deckkraft je Punkt, mit dünnem An- und Absetzen.
    ///
    /// - Parameters:
    ///   - inkType: Tinte.
    ///   - side: Größe der Punkte in der Mitte des Strichs.
    ///   - opacity: Deckkraft.
    ///   - y: Höhe des Strichs auf dem Blatt.
    /// - Returns: Strich mit jetzigem Entstehungszeitpunkt.
    static func realStroke(_ inkType: PKInkingTool.InkType, side: CGFloat, opacity: CGFloat, y: CGFloat = 50) -> PKStroke {
        let points = (0..<12).map { index in
            let taper: CGFloat = index < 2 || index > 9 ? 0.4 : 1
            return PKStrokePoint(
                location: CGPoint(x: 20 + CGFloat(index) * 10, y: y), timeOffset: Double(index) * 0.01,
                size: CGSize(width: side * taper, height: side * taper), opacity: opacity, force: 0, azimuth: 0, altitude: .pi / 2
            )
        }
        return PKStroke(ink: PKInk(inkType, color: .black), path: PKStrokePath(controlPoints: points, creationDate: Date()))
    }

    @Test("SW-48, SW-49: Jede Stiftart ergibt in jeder Stärke eine sichtbare Form im Maß echter Striche")
    func gaugeEstimate() {
        for kind in PenKind.allCases {
            for width in [0.0, 0.25, 0.5, 1.0] {
                let tool = InkMapping.inkingTool(for: PenPreset(kind: kind, width: width))
                let measure = InkGauge.measure(for: tool, defaults: Self.emptyDefaults())
                #expect(measure.size.width >= InkGauge.minimumSize && measure.size.width == measure.size.height, "\(kind) \(width): \(measure)")
                #expect(measure.opacity > 0, "\(kind) \(width)")
                #expect(InkGauge.lineWidth(measure) == measure.size.width)
            }
        }
        // Messwerte: so zeichnet PencilKit. Der Fineliner ist breiter als sein Werkzeug, Kugelschreiber und Bleistift schmaler.
        #expect(abs(InkGauge.estimate(inkType: .monoline, width: 1.2).size.width - 3.2) < 0.01)
        #expect(abs(InkGauge.estimate(inkType: .monoline, width: 0.52).size.width - 2.52) < 0.01, "auch die geringste Stärke bleibt sichtbar")
        #expect(abs(InkGauge.estimate(inkType: .monoline, width: 5).size.width - 7) < 0.01)
        #expect(abs(InkGauge.estimate(inkType: .pen, width: 5.83).size.width - 3.31) < 0.01)
        #expect(abs(InkGauge.estimate(inkType: .pen, width: 9.635).size.width - 3.46) < 0.01, "zwischen zwei Messwerten geradlinig")
        #expect(InkGauge.estimate(inkType: .pencil, width: 5.12) == InkMeasure(size: CGSize(width: 1.76, height: 1.76), opacity: 0.4))
        #expect(abs(InkGauge.estimate(inkType: .crayon, width: 9).size.width - 5.545) < 0.01, "ein Messwert: im Verhältnis")
        #expect(InkGauge.estimate(inkType: .watercolor, width: 24).opacity == 0.17)
        #expect(InkGauge.estimate(inkType: .pencil, width: 0.1).size.width == InkGauge.minimumSize)
        #expect(InkGauge.estimate(inkType: .fountainPen, width: 4).size.width == 4.55)
    }

    @Test("SW-49: Das Maß des letzten echten Strichs eines Stifts gilt für seine Formen – je Tinte und Stärke")
    func gaugeLearns() {
        let defaults = Self.emptyDefaults()
        let tool = PKInkingTool(.pen, color: .black, width: 5.83)
        #expect(Self.isNear(InkGauge.measure(of: Self.realStroke(.pen, side: 2.4, opacity: 0.9)), side: 2.4, opacity: 0.9))
        #expect(InkGauge.measure(of: PKStroke(ink: PKInk(.pen, color: .black), path: PKStrokePath(controlPoints: [], creationDate: Date()))) == nil)
        InkGauge.learn(Self.realStroke(.pencil, side: 9, opacity: 0.5), tool: tool, defaults: defaults)
        #expect(InkGauge.measure(for: tool, defaults: defaults) == InkGauge.estimate(inkType: .pen, width: 5.83), "ein Strich in anderer Tinte zählt nicht")
        InkGauge.learn(Self.realStroke(.pen, side: 2.4, opacity: 0.9), tool: tool, defaults: defaults)
        #expect(Self.isNear(InkGauge.measure(for: tool, defaults: defaults), side: 2.4, opacity: 0.9))
        #expect(Self.isNear(InkGauge.measure(for: PKInkingTool(.pen, color: .red, width: 5.83), defaults: defaults), side: 2.4, opacity: 0.9), "die Farbe ändert das Maß nicht")
        #expect(!Self.isNear(InkGauge.measure(for: PKInkingTool(.pen, color: .black, width: 9), defaults: defaults), side: 2.4, opacity: 0.9), "eine andere Stärke ist ein anderer Stift")
        // Ein gemessener Strich gilt, wie er ist – auch ein sehr dünner; Unbrauchbares wird übergangen.
        InkGauge.learn(Self.realStroke(.pen, side: 0.5, opacity: 1), tool: tool, defaults: defaults)
        #expect(Self.isNear(InkGauge.measure(for: tool, defaults: defaults), side: 0.5, opacity: 1))
        defaults.set([InkGauge.identifier(inkType: .pen, width: 5.83): [1.0]], forKey: InkGauge.key)
        #expect(InkGauge.measure(for: tool, defaults: defaults) == InkGauge.estimate(inkType: .pen, width: 5.83))
        InkGauge.learn(Self.realStroke(.pen, side: 0, opacity: 1), tool: tool, defaults: defaults)
        #expect(InkGauge.measure(for: tool, defaults: defaults) == InkGauge.estimate(inkType: .pen, width: 5.83))
    }

    @Test("SW-48, SW-49: Auf dem Blatt bekommen Form und Originalstrich das Maß des letzten echten Strichs; ohne einen solchen die Umrechnung")
    func sheetUsesGauge() {
        var state = ToolboxState.standard()
        state.updateSelectedPen(kind: .fineliner)
        state.updateSelectedPen(width: 0)
        let (view, _, window, clock) = makeSheet(state)
        defer { window.isHidden = true }
        let zoom = view.canvas.zoomScale
        guard let tool = view.canvas.tool as? PKInkingTool else {
            Issue.record("kein Stift gewählt")
            return
        }
        let estimate = InkGauge.estimate(inkType: tool.inkType, width: tool.width)
        #expect(estimate.size.width > tool.width + 1.5, "der Fineliner zeichnet breiter, als sein Werkzeug nennt")

        // Erste Form ohne echten Strich: Umrechnung aus Messwerten – nicht die Breite des Werkzeugs.
        drag(on: view, clock: clock, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 100))
        clock.time += 0.5
        view.shapeHold.holdTimerFired()
        #expect(view.shapeHold.isShaping)
        view.track(.ended, at: CGPoint(x: 300 * zoom, y: 100 * zoom), time: clock.time, touchCount: 0)
        #expect(view.canvas.drawing.strokes.count == 1)
        #expect(Self.has(view.canvas.drawing.strokes.last, side: estimate.size.width, opacity: estimate.opacity))

        // Ein gewöhnlicher Strich: PencilKit legt ihn ab; beim nächsten Strich ist sein Maß gemerkt.
        drag(on: view, clock: clock, from: CGPoint(x: 100, y: 200), to: CGPoint(x: 300, y: 260))
        var drawing = view.canvas.drawing
        drawing.strokes.append(Self.realStroke(tool.inkType, side: 3.7, opacity: 0.8, y: 230))
        view.canvas.drawing = drawing
        view.track(.ended, at: CGPoint(x: 300 * zoom, y: 260 * zoom), time: clock.time, touchCount: 0)
        clock.time += 1
        drag(on: view, clock: clock, from: CGPoint(x: 100, y: 400), to: CGPoint(x: 300, y: 400))
        clock.time += 0.5
        view.shapeHold.holdTimerFired()
        #expect(view.shapeHold.isShaping)
        #expect(abs(view.shapeHold.overlay.shownLineWidth - 3.7 * zoom) < 0.01, "auch die Form am Stift zeigt diese Stärke")
        view.track(.ended, at: CGPoint(x: 300 * zoom, y: 400 * zoom), time: clock.time, touchCount: 0)
        let shape = view.canvas.drawing.strokes.last
        #expect(Self.has(shape, side: 3.7, opacity: 0.8) && shape?.path.allSatisfy { $0.force == 1 } == true)
        view.canvas.undoManager?.undo()
        let original = view.canvas.drawing.strokes.last
        #expect(Self.has(original, side: 3.7, opacity: 0.8), "auch der Originalstrich")
    }

    /// Führt eine Berührung in gerader Linie über das Blatt, ohne sie zu beenden.
    ///
    /// - Parameters:
    ///   - view: Blatt.
    ///   - clock: Uhr des Tests.
    ///   - from: Anfang in Seitenkoordinaten.
    ///   - to: Ende in Seitenkoordinaten.
    private func drag(on view: PageCanvasView, clock: TestClock, from: CGPoint, to: CGPoint) {
        let zoom = view.canvas.zoomScale
        view.track(.began, at: CGPoint(x: from.x * zoom, y: from.y * zoom), time: clock.time)
        view.canvasViewDidBeginUsingTool(view.canvas)
        for step in 1...20 {
            clock.time += 0.01
            let part = CGFloat(step) / 20
            view.track(.moved, at: CGPoint(x: (from.x + (to.x - from.x) * part) * zoom, y: (from.y + (to.y - from.y) * part) * zoom), time: clock.time)
        }
    }

    @Test("Blatt: Ruht der Stift, wird der Strich zur Form, die Form folgt dem Stift, und „Rückgängig“ bringt den Originalstrich")
    func sheet() {
        let (view, recorder, window, clock) = makeSheet()
        defer { window.isHidden = true }
        let zoom = view.canvas.zoomScale
        drag(on: view, clock: clock, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 104))
        #expect(!view.shapeHold.isShaping)
        // Vor Ablauf der Ruhezeit geschieht nichts.
        clock.time += 0.2
        view.shapeHold.holdTimerFired()
        #expect(!view.shapeHold.isShaping && view.shapeHold.overlay.isHidden)
        clock.time += 0.3
        view.shapeHold.holdTimerFired()
        #expect(view.shapeHold.isShaping)
        #expect(!view.shapeHold.overlay.isHidden && view.shapeHold.overlay.isFlashing, "die Form erscheint und leuchtet kurz auf")
        #expect(view.shapeHold.overlay.superview === view.canvas)
        let first = view.shapeHold.overlay.shownBounds
        #expect(abs(first.minX - 100 * zoom) < 2 && abs(first.maxX - 300 * zoom) < 2)
        view.shapeHold.holdTimerFired()
        #expect(view.shapeHold.overlay.shownBounds == first, "ein zweites Ablaufen ändert nichts")

        // Der Stift liegt noch auf und zieht weiter: Das Ende der Linie folgt.
        clock.time += 0.1
        view.track(.moved, at: CGPoint(x: 400 * zoom, y: 300 * zoom), time: clock.time)
        let moved = view.shapeHold.overlay.shownBounds
        #expect(abs(moved.maxX - 400 * zoom) < 2 && abs(moved.maxY - 300 * zoom) < 2)
        #expect(view.canvas.drawing.strokes.isEmpty, "vor dem Abheben steht nichts in der Zeichnung")

        clock.time += 0.1
        view.track(.ended, at: CGPoint(x: 400 * zoom, y: 300 * zoom), time: clock.time)
        #expect(!view.shapeHold.isShaping && view.shapeHold.overlay.isHidden)
        #expect(!view.touch.endedWithHold, "nach dem Abheben wird nicht noch einmal erkannt")
        #expect(recorder.taps == 0)
        let shape = view.canvas.drawing.strokes
        #expect(shape.count == 1)
        #expect(abs(shape[0].renderBounds.maxX - 400) < 6 && abs(shape[0].renderBounds.maxY - 300) < 6)
        #expect(recorder.addedStrokes.count == 1)

        view.undo()
        let original = view.canvas.drawing.strokes
        #expect(original.count == 1 && original[0].path.count == 21, "der Originalstrich aus den mitverfolgten Stellen")
        #expect(abs(original[0].renderBounds.maxX - 300) < 6)
        view.undo()
        #expect(view.canvas.drawing.strokes.isEmpty)
        view.redo()
        view.redo()
        #expect(view.canvas.drawing.strokes.count == 1 && abs(view.canvas.drawing.strokes[0].renderBounds.maxX - 400) < 6)
    }

    @Test("Blatt: Ohne Formenerkennung, mit dem Radierer, ohne Form und ohne geführten Stift wird nichts umgewandelt")
    func notAllowed() {
        var off = ToolboxState.standard()
        off.isShapeAssistOn = false
        var eraser = ToolboxState.standard()
        eraser.select(.eraser)
        for state in [off, eraser] {
            let (view, _, window, clock) = makeSheet(state)
            drag(on: view, clock: clock, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 104))
            clock.time += 1
            view.shapeHold.holdTimerFired()
            #expect(!view.shapeHold.isShaping)
            view.track(.ended, at: .zero, time: clock.time)
            #expect(view.canvas.drawing.strokes.isEmpty)
            window.isHidden = true
        }

        let (view, _, window, clock) = makeSheet()
        defer { window.isHidden = true }
        let zoom = view.canvas.zoomScale
        // Zickzack ist keine Form: Der Stift schreibt weiter.
        view.track(.began, at: CGPoint(x: 100 * zoom, y: 100 * zoom), time: clock.time)
        view.canvasViewDidBeginUsingTool(view.canvas)
        for (index, point) in [CGPoint(x: 140, y: 160), CGPoint(x: 180, y: 100), CGPoint(x: 220, y: 160), CGPoint(x: 260, y: 100)].enumerated() {
            view.track(.moved, at: CGPoint(x: point.x * zoom, y: point.y * zoom), time: clock.time + Double(index) * 0.01)
        }
        clock.time += 1
        view.shapeHold.holdTimerFired()
        #expect(!view.shapeHold.isShaping)
        view.track(.ended, at: .zero, time: clock.time)

        // Am Lineal richtet PencilKit den Strich aus: Dort wird erst nach dem Abheben umgewandelt.
        view.apply(ToolboxState.standard(), isRulerOn: true, isReadOnly: false)
        drag(on: view, clock: clock, from: CGPoint(x: 100, y: 300), to: CGPoint(x: 300, y: 304))
        clock.time += 1
        view.shapeHold.holdTimerFired()
        #expect(view.canvas.isRulerActive && !view.shapeHold.isShaping)
        view.track(.ended, at: .zero, time: clock.time)
        #expect(view.touch.endedWithHold, "der Weg nach dem Abheben bleibt")
        view.apply(ToolboxState.standard(), isRulerOn: false, isReadOnly: false)

        // PencilKit führt kein Werkzeug (z. B. Finger bei „nur Stift“): nichts.
        view.canvasViewDidEndUsingTool(view.canvas)
        let begin = CGPoint(x: 100 * zoom, y: 400 * zoom)
        view.track(.began, at: begin, time: clock.time)
        view.track(.moved, at: CGPoint(x: 300 * zoom, y: 400 * zoom), time: clock.time)
        clock.time += 1
        view.shapeHold.holdTimerFired()
        #expect(!view.shapeHold.isShaping)
        view.track(.ended, at: .zero, time: clock.time)
        // Bewegung ohne Berührung wird übergangen.
        view.shapeHold.moved(to: .zero, time: clock.time)
        #expect(!view.shapeHold.ended(time: clock.time))
    }

    @Test("Blatt: Ein zweiter Finger und ein langer Druck lassen eine Form am Stift feststehen")
    func interrupted() {
        let (view, _, window, clock) = makeSheet()
        defer { window.isHidden = true }
        let zoom = view.canvas.zoomScale
        drag(on: view, clock: clock, from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 100))
        clock.time += 0.5
        view.shapeHold.holdTimerFired()
        #expect(view.shapeHold.isShaping)
        view.track(.moved, at: CGPoint(x: 300 * zoom, y: 100 * zoom), time: clock.time, touchCount: 2)
        #expect(!view.shapeHold.isShaping && view.canvas.drawing.strokes.count == 1)
        view.track(.ended, at: .zero, time: clock.time, touchCount: 0)
        #expect(view.canvas.drawing.strokes.count == 1)

        // Ein zweiter Finger gleich zu Beginn: Es wird nicht gewartet.
        view.track(.began, at: CGPoint(x: 100 * zoom, y: 300 * zoom), time: clock.time, touchCount: 2)
        clock.time += 1
        view.shapeHold.holdTimerFired()
        #expect(!view.shapeHold.isShaping)
        view.track(.ended, at: .zero, time: clock.time, touchCount: 0)

        // Der lange Druck beendet das Warten.
        view.track(.began, at: CGPoint(x: 100 * zoom, y: 500 * zoom), time: clock.time)
        view.touch.longPressTimerFired()
        #expect(view.touch.didLongPress)
        clock.time += 1
        view.shapeHold.holdTimerFired()
        #expect(!view.shapeHold.isShaping)
        view.track(.ended, at: .zero, time: clock.time, touchCount: 0)
        view.commitShape(original: Support.stroke([.zero, CGPoint(x: 10, y: 0)]), shape: [])
        #expect(view.canvas.drawing.strokes.count == 1, "ohne Striche der Form wird nichts übernommen")
    }

    @Test("Der Zeitgeber wandelt von selbst um, sobald der Stift 0,45 s ruht")
    func timer() async throws {
        let (view, _, window, _) = makeSheet()
        defer { window.isHidden = true }
        // Echte Uhr: Die Zeitpunkte der Berührung stammen aus derselben Betriebszeit.
        view.shapeHold.now = { ProcessInfo.processInfo.systemUptime }
        let zoom = view.canvas.zoomScale
        let start = ProcessInfo.processInfo.systemUptime
        view.track(.began, at: CGPoint(x: 100 * zoom, y: 100 * zoom), time: start)
        view.canvasViewDidBeginUsingTool(view.canvas)
        for step in 1...10 {
            view.track(.moved, at: CGPoint(x: (100 + CGFloat(step) * 20) * zoom, y: 100 * zoom), time: start + Double(step) * 0.001)
        }
        #expect(!view.shapeHold.isShaping)
        try await Task.sleep(for: .milliseconds(900))
        #expect(view.shapeHold.isShaping)
        view.track(.ended, at: CGPoint(x: 300 * zoom, y: 100 * zoom), time: ProcessInfo.processInfo.systemUptime)
        #expect(view.canvas.drawing.strokes.count == 1)
    }

    @Test("Fläche: Umwandeln vor dem Abheben, zwei Schritte der eigenen Rückgängig-Folge")
    func board() {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        view.apply(ToolboxStore(defaults: Support.defaults()).state, isRulerOn: false, isReadOnly: false)
        let clock = TestClock()
        view.shapeHold.now = { clock.time }
        let from = BoardSupport.contentPoint(CGPoint(x: 100, y: 200), in: view)
        let to = BoardSupport.contentPoint(CGPoint(x: 400, y: 204), in: view)
        view.track(.began, at: from, time: clock.time)
        view.canvasViewDidBeginUsingTool(view.canvas)
        for step in 1...20 {
            clock.time += 0.01
            let part = CGFloat(step) / 20
            view.track(.moved, at: CGPoint(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part), time: clock.time)
        }
        clock.time += 0.5
        view.shapeHold.holdTimerFired()
        #expect(view.shapeHold.isShaping && !view.shapeHold.overlay.isHidden)
        view.track(.moved, at: to, time: clock.time, touchCount: 2)
        #expect(!view.shapeHold.isShaping, "ein zweiter Finger lässt die Form feststehen")
        view.track(.ended, at: to, time: clock.time, touchCount: 0)
        #expect(view.canvas.drawing.strokes.count == 1)
        #expect(view.history.undoSteps.count == 2)
        #expect(recorder.changedTiles.count == 2)
        view.undo()
        #expect(view.canvas.drawing.strokes.count == 1 && view.canvas.drawing.strokes[0].path.count == 21)
        view.undo()
        #expect(view.canvas.drawing.strokes.isEmpty)

        // Beim Abheben selbst: Die Form geht an die Fläche, und es wird nicht noch einmal erkannt.
        view.track(.began, at: from, time: clock.time)
        view.canvasViewDidBeginUsingTool(view.canvas)
        view.track(.moved, at: to, time: clock.time + 0.01)
        clock.time += 0.6
        view.shapeHold.holdTimerFired()
        #expect(view.shapeHold.isShaping)
        view.track(.ended, at: to, time: clock.time)
        #expect(!view.touch.endedWithHold && view.canvas.drawing.strokes.count == 1)

        // Der lange Druck beendet das Warten; ohne Striche der Form wird nichts übernommen.
        view.track(.began, at: from, time: clock.time)
        view.touch.longPressTimerFired()
        clock.time += 1
        view.shapeHold.holdTimerFired()
        #expect(!view.shapeHold.isShaping)
        view.track(.ended, at: from, time: clock.time, touchCount: 0)
        view.track(.began, at: from, time: clock.time, touchCount: 2)
        view.track(.ended, at: from, time: clock.time, touchCount: 0)
        let steps = view.history.undoSteps.count
        view.commitShape(original: Support.stroke([.zero, CGPoint(x: 10, y: 0)]), shape: [])
        #expect(view.history.undoSteps.count == steps)
    }

    @Test("Schreibstreifen: Die Form geht in Seitenkoordinaten an das Blatt; neben dem Blatt wird sie verworfen")
    func strip() {
        let strip = LensStripView(frame: CGRect(origin: .zero, size: LensViewSupport.strip))
        let window = Support.host(strip, size: CGSize(width: 1000, height: 400))
        defer { window.isHidden = true }
        strip.frame = CGRect(origin: .zero, size: LensViewSupport.strip)
        strip.apply(ToolboxState.standard())
        let store = LensViewSupport.store()
        store.resize(toWidth: 250)
        store.move(to: CGPoint(x: 100, y: 200))
        strip.show(store.lens)
        let pane = strip.activePane
        let zoom = pane.canvas.zoomScale
        let clock = TestClock()
        pane.shapeHold.now = { clock.time }
        var received: [(original: PKStroke, shape: [PKStroke])] = []
        strip.onShape = { original, shape in
            received.append((original, shape))
            strip.sheetDidShow(PKDrawing(strokes: shape))
        }

        /// Zieht im Streifen eine gerade Linie und lässt den Stift ruhen.
        func hold(from: CGPoint, to: CGPoint) {
            strip.track(.began, in: pane, at: CGPoint(x: from.x * zoom, y: from.y * zoom), time: clock.time, touchType: .pencil)
            strip.canvasViewDidBeginUsingTool(pane.canvas)
            for step in 1...10 {
                clock.time += 0.01
                let part = CGFloat(step) / 10
                strip.track(
                    .moved, in: pane, at: CGPoint(x: (from.x + (to.x - from.x) * part) * zoom, y: (from.y + (to.y - from.y) * part) * zoom),
                    time: clock.time, touchType: .pencil
                )
            }
            clock.time += 0.5
            pane.shapeHold.holdTimerFired()
        }

        hold(from: CGPoint(x: 120, y: 220), to: CGPoint(x: 300, y: 222))
        #expect(pane.shapeHold.isShaping)
        strip.track(.ended, in: pane, at: .zero, time: clock.time, touchType: .pencil)
        #expect(!pane.touch.endedWithHold, "nach dem Abheben wird nicht noch einmal erkannt")
        #expect(received.count == 1)
        #expect(abs((received.first?.shape.first?.renderBounds.minX ?? 0) - 120) < 6)
        #expect(pane.canvas.drawing.strokes.count == 1, "die schreibende Fläche zeigt den Stand des Blatts")

        // Ganz neben dem Blatt: verworfen wie ein Strich dort.
        hold(from: CGPoint(x: -300, y: 220), to: CGPoint(x: -100, y: 222))
        #expect(pane.shapeHold.isShaping)
        strip.track(.ended, in: pane, at: .zero, time: clock.time, touchType: .pencil)
        #expect(received.count == 1)

        // Formenerkennung aus: Im Streifen wird nichts umgewandelt.
        var off = ToolboxState.standard()
        off.isShapeAssistOn = false
        strip.apply(off)
        hold(from: CGPoint(x: 120, y: 230), to: CGPoint(x: 300, y: 232))
        #expect(!pane.shapeHold.isShaping)
        strip.track(.ended, in: pane, at: .zero, time: clock.time, touchType: .pencil)
    }

    @Test("Ansicht der Form: zeigt Linienzüge in der Vergrößerung der Fläche, leuchtet auf, verschwindet")
    func overlay() {
        let view = ShapeOverlayView(frame: .zero)
        #expect(view.isHidden && view.shownBounds.isNull && !view.isUserInteractionEnabled)
        #expect(view.accessibilityIdentifier == "shape.preview")
        view.show([[CGPoint(x: 10, y: 10), CGPoint(x: 60, y: 40)], []], scale: 2, color: .red, width: 3)
        #expect(!view.isHidden)
        #expect(view.shownBounds == CGRect(x: 20, y: 20, width: 100, height: 60))
        #expect(!view.isFlashing)
        view.flash()
        #expect(view.isFlashing)
        view.clear()
        #expect(view.isHidden && !view.isFlashing && view.shownBounds.isNull)
        #expect(ShapeOverlayView(coder: NSCoder()) == nil)
    }

    @Test("Striche: Originalstrich aus mitverfolgten Stellen, Form entlang von Linienzügen in der Tinte der Vorlage")
    func strokes() {
        let tool = PKInkingTool(.marker, color: .blue, width: 8)
        let measure = InkMeasure(size: CGSize(width: 8, height: 8), opacity: 1.5)
        let stroke = ShapeHoldController.stroke(through: [(CGPoint(x: 1, y: 2), 5.0), (CGPoint(x: 30, y: 40), 5.2)], tool: tool, measure: measure)
        #expect(Self.has(stroke, side: 8, opacity: 1.5))
        #expect(stroke.ink.inkType == .marker && stroke.path.count == 2)
        #expect(stroke.path.first?.location == CGPoint(x: 1, y: 2) && stroke.path.first?.size.width == 8)
        #expect(abs((stroke.path.last?.timeOffset ?? 0) - 0.2) < 0.001)
        #expect(ShapeHoldController.stroke(through: [], tool: tool, measure: measure).path.count == 0)

        let outline = [[CGPoint(x: 0, y: 0), CGPoint(x: 50, y: 0)], [CGPoint(x: 50, y: 0), CGPoint(x: 40, y: 10)]]
        let shape = ShapeAssist.strokes(forOutline: outline, like: stroke)
        #expect(shape.count == 2 && shape[0].ink.inkType == .marker && shape[0].path.first?.size.width == 8)
        #expect(ShapeAssist.strokes(for: .line(from: .zero, to: CGPoint(x: 50, y: 0)), like: stroke).count == 1)

        // Ohne Fläche gibt es nichts abzubrechen und nichts zu zeigen.
        let controller = ShapeHoldController()
        controller.isAllowed = { true }
        controller.cancelStroke()
        controller.began(at: .zero, time: 0)
        controller.moved(to: CGPoint(x: 100, y: 0), time: 0.1)
        controller.now = { 10 }
        controller.holdTimerFired()
        #expect(!controller.isShaping)
        controller.interrupt()
        let canvas = PKCanvasView()
        controller.attach(to: canvas)
        canvas.drawingGestureRecognizer.isEnabled = false
        controller.cancelStroke()
        #expect(!canvas.drawingGestureRecognizer.isEnabled, "eine gesperrte Zeichengeste bleibt gesperrt")
    }

    @Test("Hinweis zur Formenerkennung: einmal beim ersten Einschalten auf dem Gerät, verschwindet von selbst")
    func hint() async throws {
        let defaults = Support.defaults()
        let saved = ToolboxStore.shapeHintDuration
        ToolboxStore.shapeHintDuration = .milliseconds(150)
        defer { ToolboxStore.shapeHintDuration = saved }
        let store = ToolboxStore(defaults: defaults)
        #expect(store.state.isShapeAssistOn && !store.isShapeHintVisible)
        store.toggleShapeAssist()
        #expect(!store.state.isShapeAssistOn && !store.isShapeHintVisible, "beim Ausschalten erscheint nichts")
        store.toggleShapeAssist()
        #expect(store.state.isShapeAssistOn && store.isShapeHintVisible)
        #expect(defaults.bool(forKey: ToolboxStore.shapeHintKey))
        try await Task.sleep(for: .milliseconds(500))
        #expect(!store.isShapeHintVisible, "der Hinweis verschwindet von selbst")
        store.toggleShapeAssist()
        store.toggleShapeAssist()
        #expect(!store.isShapeHintVisible, "nie wieder auf diesem Gerät")
        #expect(!ToolboxStore(defaults: defaults).isShapeHintVisible)

        // Ausschalten nimmt einen sichtbaren Hinweis sofort weg.
        let other = ToolboxStore(defaults: Support.defaults())
        other.toggleShapeAssist()
        other.toggleShapeAssist()
        #expect(other.isShapeHintVisible)
        other.toggleShapeAssist()
        #expect(!other.isShapeHintVisible)
        try await Task.sleep(for: .milliseconds(300))
        #expect(!other.isShapeHintVisible)

        let hosted = Support.host(UIHostingController(rootView: ShapeHint()).view, size: CGSize(width: 500, height: 120))
        hosted.layoutIfNeeded()
        hosted.isHidden = true
        // Ein frischer Start der Oberflächentests zeigt den Hinweis wieder.
        defaults.set(true, forKey: ToolboxStore.shapeHintKey)
        _ = StorageLocationResolver.resolve(arguments: ["-UITestStorage", "fresh"], defaults: defaults)
        #expect(!defaults.bool(forKey: ToolboxStore.shapeHintKey))
    }
}

@Suite("Lupenfenster im Inneren verschieben")
@MainActor
struct LensInteriorTests {
    @Test("Nur der Finger fasst das Fenster im Inneren – und nur, wenn er nicht zeichnet")
    func accepts() {
        let frame = LensFrameView(frame: CGRect(x: 0, y: 0, width: 300, height: 120))
        let inside = CGPoint(x: 150, y: 60)
        #expect(!frame.acceptsInterior(.direct, at: inside, view: nil), "ohne Freigabe nichts")
        frame.allowsInteriorDrag = true
        #expect(frame.acceptsInterior(.direct, at: inside, view: nil))
        #expect(!frame.acceptsInterior(.pencil, at: inside, view: nil), "der Stift schreibt im Inneren")
        #expect(!frame.acceptsInterior(.direct, at: CGPoint(x: 4, y: 60), view: nil), "der Rand gehört der Geste des Rahmens")
        #expect(!frame.acceptsInterior(.direct, at: CGPoint(x: 290, y: 110), view: nil), "der Griff ändert die Größe")
        #expect(!frame.acceptsInterior(.direct, at: CGPoint(x: 500, y: 60), view: nil))
        let foreign = UIView()
        frame.isForeign = { $0 === foreign }
        #expect(!frame.acceptsInterior(.direct, at: inside, view: foreign), "ein Textfeld behält seine Berührung")
        #expect(frame.acceptsInterior(.direct, at: inside, view: UIView()))
        frame.isHidden = true
        #expect(!frame.acceptsInterior(.direct, at: inside, view: nil))
        #expect(frame.interiorRecognizer.allowedTouchTypes == [NSNumber(value: UITouch.TouchType.direct.rawValue)])
        #expect(frame.interiorRecognizer.delegate === frame)
        frame.isHidden = false
        #expect(frame.receives(frame.interiorRecognizer, .direct, at: inside, view: nil))
        #expect(!frame.receives(frame.interiorRecognizer, .pencil, at: inside, view: nil))
        #expect(frame.grabPoint == nil)
        // Die Geste am Rahmen bekommt jede Berührung und merkt sich, wo sie aufgesetzt hat.
        #expect(frame.receives(frame.panRecognizer, .pencil, at: CGPoint(x: 285, y: 105), view: frame))
        #expect(frame.grabPoint == CGPoint(x: 285, y: 105) && frame.panRecognizer.delegate === frame)
    }

    @Test("Ziehen im Inneren verschiebt und ändert nie die Größe; Bedienungshilfen verschieben in Schritten")
    func drag() {
        let frame = LensFrameView(frame: CGRect(x: 0, y: 0, width: 300, height: 120))
        var drags: [(LensFrameView.DragMode, CGPoint, UIGestureRecognizer.State)] = []
        frame.onDrag = { drags.append(($0, $1, $2)) }
        frame.dragInterior(translation: CGPoint(x: 5, y: 5), state: .changed)
        #expect(drags.isEmpty, "ohne Beginn keine Bewegung")
        frame.dragInterior(translation: .zero, state: .began)
        frame.dragInterior(translation: CGPoint(x: 40, y: 10), state: .changed)
        frame.dragInterior(translation: CGPoint(x: 60, y: 20), state: .ended)
        #expect(drags.count == 3 && drags.allSatisfy { $0.0 == .move })
        #expect(drags.last?.1 == CGPoint(x: 60, y: 20) && frame.dragMode == nil)

        let actions = frame.accessibilityCustomActions ?? []
        #expect(actions.map(\.name) == ["Nach oben verschieben", "Nach unten verschieben", "Nach links verschieben", "Nach rechts verschieben"])
        #expect(actions.first?.actionHandler?(actions[0]) == false, "ohne Abnehmer kein Erfolg")
        var nudges: [CGPoint] = []
        frame.onNudge = { nudges.append($0) }
        for action in actions {
            #expect(action.actionHandler?(action) == true)
        }
        #expect(nudges == [CGPoint(x: 0, y: -1), CGPoint(x: 0, y: 1), CGPoint(x: -1, y: 0), CGPoint(x: 1, y: 0)])
    }

    @Test("Blatt: Die Freigabe folgt „Mit dem Finger zeichnen“; Ziehen im Inneren meldet die neue Lage, kein langer Druck")
    func sheet() {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        let recorder = CanvasRecorder()
        view.delegate = recorder
        let window = Support.host(view)
        defer { window.isHidden = true }
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing())
        var state = ToolboxState.standard()
        view.apply(state, isRulerOn: false, isReadOnly: false)
        view.showLens(CGRect(x: 100, y: 200, width: 250, height: 80))
        #expect(!view.lensFrameView.allowsInteriorDrag, "zeichnet der Finger, bleibt das Innere zum Schreiben")
        #expect(view.canvas.gestureRecognizers?.contains(view.lensFrameView.interiorRecognizer) == true)
        let zoom = view.canvas.zoomScale
        let inside = CGPoint(x: 220 * zoom, y: 240 * zoom)
        #expect(view.canLongPress(at: inside))

        state.isFingerDrawingOn = false
        view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(view.lensFrameView.allowsInteriorDrag)
        #expect(!view.canLongPress(at: inside), "der Finger fasst das Fenster; daraus wird kein langer Druck")
        #expect(view.canLongPress(at: CGPoint(x: 220 * zoom, y: 500 * zoom)), "außerhalb des Fensters wie bisher")
        view.lensFrameView.dragInterior(translation: .zero, state: .began)
        view.lensFrameView.dragInterior(translation: CGPoint(x: 30 * zoom, y: 40 * zoom), state: .ended)
        #expect(abs((recorder.lensMoves.last?.x ?? 0) - 130) < 0.01 && abs((recorder.lensMoves.last?.y ?? 0) - 240) < 0.01)
        #expect(recorder.lensWidths.isEmpty)

        // Während der Stift schreibt, fasst die aufgelegte Hand das Fenster nicht.
        let within = CGPoint(x: view.lensFrameView.bounds.midX, y: view.lensFrameView.bounds.midY)
        #expect(view.lensFrameView.acceptsInterior(.direct, at: within, view: nil))
        view.canvasViewDidBeginUsingTool(view.canvas)
        #expect(!view.lensFrameView.acceptsInterior(.direct, at: within, view: nil))
        view.canvasViewDidEndUsingTool(view.canvas)
        #expect(view.lensFrameView.acceptsInterior(.direct, at: within, view: nil))

        // Was die Berührung selbst braucht, behält sie: Elemente, Auswahl. Die Zeichen der Aufträge haben eigene Gesten
        // (SW-58); hat ein Finger ein Zeichen gefasst, wartet das Fenster auf deren Scheitern.
        #expect(view.lensFrameView.isForeign?(nil) == false)
        #expect(view.lensFrameView.isForeign?(view.canvas) == false)
        #expect(view.lensFrameView.isForeign?(view.elementsView) == false, "die leere Ebene der Elemente lässt durch")
        let child = UIView()
        view.elementsView.addSubview(child)
        #expect(view.lensFrameView.isForeign?(child) == true)
        child.removeFromSuperview()
        let signs = view.assignmentsView
        #expect(signs.gestureRecognizer(signs.moveRecognizer, shouldBeRequiredToFailBy: view.lensFrameView.interiorRecognizer))
        #expect(signs.gestureRecognizer(signs.tapRecognizer, shouldBeRequiredToFailBy: view.lensFrameView.interiorRecognizer))
        #expect(view.lensFrameView.isForeign?(view.selection.frameView) == true)

        // Bedienungshilfen: ein Schritt nach rechts und nach unten.
        view.lensFrameView.accessibilityCustomActions?.forEach { _ = $0.actionHandler?($0) }
        #expect(recorder.lensMoves.suffix(4).map(\.x) == [100, 100, 100 - PageCanvasView.lensNudge, 100 + PageCanvasView.lensNudge])
        #expect(recorder.lensMoves.suffix(4).map(\.y) == [200 - PageCanvasView.lensNudge, 200 + PageCanvasView.lensNudge, 200, 200])
        view.showLens(nil)
        let moves = recorder.lensMoves.count
        view.nudgeLens(CGPoint(x: 1, y: 0))
        #expect(recorder.lensMoves.count == moves, "ohne Fenster nichts zu verschieben")

        // Nur lesen: kein Verschieben im Inneren.
        view.apply(state, isRulerOn: false, isReadOnly: true)
        #expect(!view.lensFrameView.allowsInteriorDrag)
    }
}
