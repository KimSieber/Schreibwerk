//
//  HandGuardTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.3, SW-54, SW-57, SW-58, SW-59, SW-62)
//
//  Zweck: Tests zu Stift, Finger und Hand in der App: Handballenschutz auf
//  Blatt, Fläche und Leisten, Rückkehr des Blatts, Blättern mit dem
//  Finger, Lupe durch Tippen setzen, Auftragszeichen verschieben. Die
//  Regeln selbst prüft der Kern (TouchGuardTests).
//
//  Abhängigkeiten: Testing, PencilKit, SwiftUI, SchreibwerkKern, Schreibwerk.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

/// Merkt, was der Handballenschutz einer Zeichenfläche nennt.
private final class RecordingClient: HandGuardClient {
    /// Gemeldete Aufforderungen.
    var calls: [Bool] = []

    /// Merkt eine Aufforderung.
    func handWasRejected(rewinds: Bool) {
        calls.append(rewinds)
    }
}

/// Tests zu Stift, Finger und Hand.
@Suite("Stift, Finger und Hand", .serialized)
struct HandGuardTests {
    /// Baut eine Fläche mit einer leeren Seite im Fenster; der Finger zeichnet nicht.
    ///
    /// - Parameters:
    ///   - hand: Handballenschutz.
    ///   - fingerDraws: `true`, wenn der Finger zeichnet.
    /// - Returns: Fläche, Aufzeichnung und Fenster.
    private func makeCanvas(hand: HandGuard = HandGuard(defaults: Support.defaults()), fingerDraws: Bool = false)
        -> (view: PageCanvasView, recorder: CanvasRecorder, window: UIWindow) {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000), hand: hand)
        let recorder = CanvasRecorder()
        view.delegate = recorder
        let window = Support.host(view)
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = fingerDraws
        view.apply(state, isRulerOn: false, isReadOnly: false)
        view.layoutIfNeeded()
        return (view, recorder, window)
    }

    @Test("Die Stufe gilt je Gerät; der Schutz ist nur eingeschaltet, wenn der Finger nicht zeichnet")
    func setting() {
        let defaults = Support.defaults()
        #expect(HandGuard.stored(in: defaults) == .normal)
        defaults.set(PalmProtection.strong.rawValue, forKey: HandGuard.key)
        let hand = HandGuard(defaults: defaults)
        #expect(hand.protection == .strong && hand.rules.protection == .off)
        let (view, _, window) = makeCanvas(hand: hand)
        #expect(hand.isActive && hand.rules.protection == .strong)
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = true
        view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(!hand.isActive && hand.rules.protection == .off)
        state.isFingerDrawingOn = false
        view.apply(state, isRulerOn: false, isReadOnly: true)
        #expect(!hand.isActive, "auf dem iPhone gibt es keinen Stift")
        window.isHidden = true
        #expect(Set(PalmProtection.allCases.map(\.displayName)).count == 3)
    }

    @Test("Ein Knopf unter der aufgelegten Hand löst nicht aus; Stift, freier Finger und Bedienungshilfen schon")
    func buttons() {
        var time: TimeInterval = 100
        let hand = HandGuard(defaults: Support.defaults(), uptime: { time })
        hand.isActive = true
        var pressed = 0
        hand.press { pressed += 1 }
        #expect(pressed == 1, "ohne Berührung (Bedienungshilfen)")
        hand.began(HandTouch(id: 1, isPen: true, time: 100))
        #expect(!hand.began(HandTouch(id: 2, isPen: false, time: 100.1)))
        #expect(!hand.began(HandTouch(id: 2, isPen: false, time: 100.1)))
        hand.press { pressed += 1 }
        #expect(pressed == 1, "die Hand neben dem schreibenden Stift")
        #expect(!hand.ended(HandTouch(id: 2, isPen: false, time: 100.2)))
        hand.press { pressed += 1 }
        #expect(pressed == 1, "der Knopf meldet sich erst beim Abheben")
        time = 101
        hand.press { pressed += 1 }
        #expect(pressed == 2)
        hand.ended(HandTouch(id: 1, isPen: true, time: 101))
        #expect(!hand.began(HandTouch(id: 3, isPen: false, time: 101.5)), "kurz nach dem Abheben")
        hand.ended(HandTouch(id: 3, isPen: false, time: 101.6))
        #expect(hand.began(HandTouch(id: 4, isPen: false, time: 102)))
        hand.press { pressed += 1 }
        #expect(pressed == 3)
        #expect(!hand.moved(HandTouch(id: 4, isPen: false, radius: 60, time: 102.1)), "zur Hand gewachsen")
        hand.press { pressed += 1 }
        #expect(pressed == 3)
        #expect(hand.moved(HandTouch(id: 9, isPen: true, radius: 60, time: 102.1)))
        hand.began(HandTouch(id: 5, isPen: true, time: 103))
        hand.press { pressed += 1 }
        #expect(pressed == 4, "der Stift drückt immer")
    }

    @Test("Zeichenflächen erfahren, wann Rollen und Ziehen enden; das Protokoll nennt Größe und Grund")
    func clients() async throws {
        let hand = HandGuard(defaults: Support.defaults())
        hand.isActive = true
        let client = RecordingClient()
        hand.add(client)
        hand.add(client)
        do {
            let gone = RecordingClient()
            hand.add(gone)
        }
        var reports: [(TouchRejection, Double)] = []
        hand.onReject = { reports.append(($0, $1)) }
        hand.began(HandTouch(id: 1, isPen: false, radius: 9, time: 1))
        hand.began(HandTouch(id: 2, isPen: true, time: 1.1))
        #expect(client.calls == [true] && reports.map(\.0) == [.beforePen] && reports[0].1 == 9)
        hand.ended(HandTouch(id: 1, isPen: false, time: 1.2))
        hand.ended(HandTouch(id: 2, isPen: true, time: 1.2))
        hand.began(HandTouch(id: 3, isPen: false, radius: 50, time: 9))
        #expect(client.calls == [true] && reports.map(\.0) == [.beforePen, .palm])
        hand.ended(HandTouch(id: 3, isPen: false, time: 9.1))
        hand.began(HandTouch(id: 4, isPen: false, radius: 10, time: 10))
        hand.moved(HandTouch(id: 4, isPen: false, radius: 40, time: 10.2))
        #expect(client.calls == [true, true] && reports.last?.0 == .grown)

        let root = Support.emptyDirectory()
        let device = SyncDevice(id: "iPad-TEST0001", model: "iPad", system: "27.2", version: "0.5.3", build: "14")
        let log = SyncLog(root: root, device: device, isEnabled: true)
        hand.record(in: log)
        hand.began(HandTouch(id: 5, isPen: false, radius: 52.4, time: 20))
        log.flush()
        let folder = log.deviceDirectory
        let name = try #require(try FileManager.default.contentsOfDirectory(atPath: folder.path).first)
        let events = SyncLog.read(folder.appendingPathComponent(name)).events
        let entry = try #require(events.first { $0.kind == "beruehrung" })
        #expect(entry.detail == "große Auflagefläche, 52 pt" && entry.result == "verworfen")
        hand.record(in: nil)
        hand.began(HandTouch(id: 6, isPen: false, radius: 52.4, time: 21))
        try await Support.remove(root)
    }

    @Test("Rollen und Zoomen warten nur, wenn eine Berührung nicht wirken darf; zwei Finger nach dem Abheben dürfen")
    func blocker() {
        let hand = HandGuard(defaults: Support.defaults())
        hand.isActive = true
        var touched = 0
        let free = HandBlocker(hand: hand)
        free.onFirstTouch = { touched += 1 }
        free.begin([HandTouch(id: 1, isPen: false, time: 1)])
        #expect(free.verdict == .released && touched == 1)
        hand.ended(HandTouch(id: 1, isPen: false, time: 1.1))

        hand.began(HandTouch(id: 2, isPen: true, time: 2))
        let blocked = HandBlocker(hand: hand)
        blocked.begin([HandTouch(id: 3, isPen: false, time: 2.1)])
        #expect(blocked.verdict == .waiting)
        hand.ended(HandTouch(id: 2, isPen: true, time: 3))
        blocked.begin([HandTouch(id: 4, isPen: false, time: 3.1)])
        #expect(blocked.verdict == .waiting, "die Hand lag schon beim Schreiben")
        blocked.end([HandTouch(id: 3, isPen: false, time: 3.2)])
        #expect(blocked.verdict == .waiting)
        blocked.end([HandTouch(id: 4, isPen: false, time: 3.2)])
        #expect(blocked.verdict == .refused, "nach dem Abheben entfällt das Rollen")
        hand.ended(HandTouch(id: 3, isPen: false, time: 3.2))
        hand.ended(HandTouch(id: 4, isPen: false, time: 3.2))

        let two = HandBlocker(hand: hand)
        two.begin([HandTouch(id: 5, isPen: false, time: 3.3)])
        #expect(two.verdict == .waiting)
        two.begin([HandTouch(id: 6, isPen: false, time: 3.4)])
        #expect(two.verdict == .released, "zwei Finger dürfen rollen und zoomen")
        two.reset()
        #expect(two.verdict == .waiting)
        #expect(!two.canPrevent(UITapGestureRecognizer()) && !two.canBePrevented(by: UITapGestureRecognizer()))
        let observer = HandObserver(hand: hand)
        #expect(!observer.canPrevent(UITapGestureRecognizer()) && !observer.canBePrevented(by: UITapGestureRecognizer()))
        let orphan = HandBlocker(hand: HandGuard())
        orphan.begin([HandTouch(id: 7, isPen: false, time: 1)])
        #expect(orphan.verdict == .released)
    }

    @Test("Berührungen des Systems gehen durch Beobachter, Sperre und Tippfläche")
    func systemTouches() {
        let hand = HandGuard(defaults: Support.defaults())
        let touches: Set<UITouch> = [UITouch()]
        let observer = HandObserver(hand: hand)
        observer.touchesBegan(touches, with: UIEvent())
        #expect(hand.rules.hasOnlyAccepted)
        observer.touchesMoved(touches, with: UIEvent())
        observer.touchesEnded(touches, with: UIEvent())
        #expect(!hand.rules.hasOnlyAccepted)
        observer.touchesCancelled(touches, with: UIEvent())
        let blocker = HandBlocker(hand: hand)
        blocker.touchesBegan(touches, with: UIEvent())
        blocker.touchesEnded(touches, with: UIEvent())
        blocker.touchesCancelled(touches, with: UIEvent())
        #expect(hand.accepts(UITouch()))

        let counting = TouchObserver(target: nil, action: nil)
        counting.hand = hand
        #expect(!counting.canPrevent(UITapGestureRecognizer()) && !counting.canBePrevented(by: UITapGestureRecognizer()))
        var phases: [TouchObserver.Phase] = []
        counting.handler = { phase, _, _ in phases.append(phase) }
        counting.touchesBegan(touches, with: UIEvent())
        #expect(counting.activeTouchCount == 1)
        counting.touchesMoved(touches, with: UIEvent())
        // Der Stift setzt auf: Der Finger zählt nicht mehr.
        hand.isActive = true
        hand.began(HandTouch(id: 99, isPen: true, time: touches.first?.timestamp ?? 0))
        counting.dropRejected()
        #expect(counting.activeTouchCount == 0 && phases == [.began, .moved, .discarded])
        counting.touchesEnded(touches, with: UIEvent())
        #expect(phases.count == 3, "vom Abheben der Hand erfährt niemand etwas")
        counting.touchesBegan([UITouch()], with: UIEvent())
        #expect(counting.activeTouchCount == 0, "neben dem schreibenden Stift zählt kein Finger")
    }

    @Test("Folgt der Stift rasch auf die Hand, kehrt das Blatt an seine Stelle zurück; sonst bleibt es")
    func rewind() {
        let (view, recorder, window) = makeCanvas()
        defer { window.isHidden = true }
        view.canvas.contentOffset = CGPoint(x: -20, y: 100)
        view.handBlocker.begin([HandTouch(id: 1, isPen: false, time: 1)])
        view.canvas.contentOffset = CGPoint(x: -20, y: 260)
        view.canvas.zoomScale *= 1.2
        view.hand.began(HandTouch(id: 2, isPen: true, time: 1.2))
        #expect(abs(view.canvas.contentOffset.y - 100) < 1, "\(view.canvas.contentOffset)")
        view.hand.ended(HandTouch(id: 1, isPen: false, time: 1.3))
        view.hand.ended(HandTouch(id: 2, isPen: true, time: 1.3))

        view.handBlocker.reset()
        view.handBlocker.begin([HandTouch(id: 3, isPen: false, time: 10)])
        view.canvas.contentOffset = CGPoint(x: -20, y: 260)
        view.hand.began(HandTouch(id: 4, isPen: true, time: 12))
        #expect(abs(view.canvas.contentOffset.y - 260) < 1, "wer in Ruhe rollt und dann schreibt, behält den Ausschnitt")
        view.hand.ended(HandTouch(id: 3, isPen: false, time: 12.1))
        view.hand.ended(HandTouch(id: 4, isPen: true, time: 12.1))

        // Auch das Fenster der Lupe kehrt zurück, wenn die Hand es gefasst hatte.
        view.showLens(CGRect(x: 100, y: 200, width: 200, height: 50))
        view.lensFrameView.dragInterior(translation: CGPoint(x: 50, y: 0), state: .began)
        #expect(view.lensFrameView.dragMode == .move)
        view.hand.began(HandTouch(id: 5, isPen: false, time: 20))
        view.hand.began(HandTouch(id: 6, isPen: true, time: 20.1))
        #expect(view.lensFrameView.dragMode == nil && recorder.lensMoves.last == CGPoint(x: 100, y: 200))
    }

    @Test("Die Hand ist kein Tipp und kein langer Druck; eine laufende Form am Stift bleibt")
    func discarded() {
        let (view, recorder, window) = makeCanvas()
        defer { window.isHidden = true }
        view.track(.began, at: CGPoint(x: 200, y: 200), time: 1)
        view.track(.discarded, at: .zero, time: 0)
        view.longPressTimerFired()
        view.track(.ended, at: CGPoint(x: 200, y: 200), time: 1.1, touchCount: 0)
        #expect(recorder.taps == 0 && !view.didLongPress)
    }

    @Test("Blättern: über den Rand gezogen, mit einem Finger, vom Rand aus – sonst federt das Blatt zurück")
    func pulling() {
        let (view, recorder, window) = makeCanvas()
        defer { window.isHidden = true }
        #expect(view.canvas.alwaysBounceHorizontal && view.canvas.isDirectionalLockEnabled)
        /// Ein ganzer Zug mit einem Finger.
        func drag(_ way: CGPoint, touches: Int = 1) {
            view.handBlocker.reset()
            view.handBlocker.begin([HandTouch(id: Int.random(in: 1000...9_999_999), isPen: false, time: 50)])
            view.pull(.began, translation: .zero, touches: touches)
            view.pull(.changed, translation: CGPoint(x: way.x / 2, y: way.y / 2), touches: touches)
            view.pull(.changed, translation: way, touches: touches)
        }
        drag(CGPoint(x: -120, y: 10))
        #expect(view.pulled == .next && recorder.pulls.last?.direction == .next && recorder.pulls.last?.isReleased == false)
        view.pull(.ended, translation: CGPoint(x: -120, y: 10), touches: 0)
        #expect(recorder.pulls.last?.direction == .next && recorder.pulls.last?.isReleased == true && view.pulled == nil)
        drag(CGPoint(x: 120, y: 10))
        #expect(view.pulled == .previous)
        view.pull(.changed, translation: CGPoint(x: 60, y: 10), touches: 1)
        #expect(view.pulled == nil && recorder.pulls.last?.direction == nil, "zurückgezogen verschwindet der Pfeil")
        view.pull(.ended, translation: CGPoint(x: 60, y: 10), touches: 0)
        #expect(recorder.pulls.last?.direction == nil && recorder.pulls.last?.isReleased == true)
        drag(CGPoint(x: -120, y: 0))
        view.pull(.cancelled, translation: CGPoint(x: -120, y: 0), touches: 0)
        #expect(view.pulled == nil && recorder.pulls.last?.isReleased == false, "abgebrochen wird nicht geblättert")
        drag(CGPoint(x: -120, y: 0), touches: 2)
        #expect(view.pulled == nil, "zwei Finger blättern nicht")
        drag(CGPoint(x: -120, y: 0))
        view.pull(.changed, translation: CGPoint(x: -130, y: 0), touches: 2)
        #expect(view.pulled == nil, "kommt ein zweiter Finger dazu, zählt der Zug nicht mehr")

        // Vergrößert: aus der Mitte nicht, vom rechten Rand zur nächsten Seite.
        view.canvas.zoomScale *= 2
        view.scrollViewDidZoom(view.canvas)
        view.canvas.contentOffset.x = 300
        drag(CGPoint(x: -300, y: 0))
        #expect(view.pulled == nil)
        view.canvas.contentOffset.x = view.canvas.contentSize.width + view.canvas.adjustedContentInset.right - view.canvas.bounds.width
        drag(CGPoint(x: -120, y: 0))
        #expect(view.pulled == .next)

        // Zeichnet der Finger, blättert er nicht; beim Ansehen immer.
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = true
        view.apply(state, isRulerOn: false, isReadOnly: false)
        view.pull(.cancelled, translation: .zero, touches: 0)
        drag(CGPoint(x: -120, y: 0))
        #expect(view.pulled == nil && !view.canvas.alwaysBounceHorizontal)
        view.apply(state, isRulerOn: false, isReadOnly: true)
        drag(CGPoint(x: -120, y: 0))
        #expect(view.pulled == .next)
        let bare = PageCanvasView(frame: .zero, hand: HandGuard(defaults: Support.defaults()))
        bare.pull(.began, translation: .zero, touches: 1)
        bare.pull(.changed, translation: CGPoint(x: -120, y: 0), touches: 1)
        #expect(bare.pulled == nil)
    }

    @Test("Ein Fingertipp setzt die Lupe; im Fenster, auf Zeichen und Elementen, neben dem Blatt und mit dem Stift nicht")
    func lensTap() {
        let (view, recorder, window) = makeCanvas()
        defer { window.isHidden = true }
        let zoom = view.canvas.zoomScale
        /// Ort in der Fläche zu einer Stelle der Seite.
        func spot(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: x * zoom, y: y * zoom)
        }
        view.aimLens(at: spot(300, 300), touchType: .direct)
        #expect(recorder.aims.isEmpty, "ohne Lupe geschieht nichts")
        view.showLens(CGRect(x: 100, y: 100, width: 200, height: 44))
        view.showAssignments([Assignment(kind: .own, y: 400, createdAt: Date())])
        view.showElements([.text(frame: PageFrame(x: 300, y: 600, width: 100, height: 40), text: "x")], images: [:])
        view.aimLens(at: spot(200, 120), touchType: .direct)
        view.aimLens(at: spot(17, 400), touchType: .direct)
        view.aimLens(at: spot(350, 620), touchType: .direct)
        view.aimLens(at: spot(-5, 300), touchType: .direct)
        view.aimLens(at: spot(300, 300), touchType: .pencil)
        #expect(recorder.aims.isEmpty)
        // Über den ganzen Weg: kurzer Tipp auf das Blatt.
        view.track(.began, at: spot(320, 300), time: 1)
        view.track(.ended, at: spot(320, 300), time: 1.1)
        #expect(recorder.aims.count == 1 && abs((recorder.aims.first?.x ?? 0) - 320) < 0.1 && recorder.taps == 1)
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = true
        view.apply(state, isRulerOn: false, isReadOnly: false)
        view.aimLens(at: spot(320, 300), touchType: .direct)
        #expect(recorder.aims.count == 1, "zeichnet der Finger, setzt er die Lupe nicht")
    }

    @Test("Vermittler: Lupe setzen, Zeichen verschieben und speichern, Pfeil mit Zielseite und Blättern samt Auftragsliste")
    func coordinator() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        await model.addPage()
        let proxy = CanvasProxy(hand: HandGuard(defaults: Support.defaults())), lens = LensStore(defaults: Support.defaults())
        let coordinator = PageCanvas.Coordinator(model: model, toolbox: ToolboxStore(defaults: fixture.defaults), proxy: proxy, lens: lens)
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000), hand: proxy.hand)
        view.delegate = coordinator
        proxy.view = view

        lens.toggle()
        lens.show(LensStore.PageInfo(id: UUID(), size: PaperFormat.a4Portrait.size, style: .lined))
        lens.setStripSize(CGSize(width: 1000, height: 220))
        let revealed = lens.revealVersion
        coordinator.pageCanvas(view, didAimLensAt: CGPoint(x: 300, y: 500))
        #expect(abs((lens.lens?.window.midX ?? 0) - 300) < 0.5 && lens.revealVersion == revealed, "das Blatt bewegt sich nicht")

        let added = try #require(model.assignments.add(kind: .own, y: 200))
        view.assignmentMarks(view.assignmentsView, didMove: added.id, to: 350)
        view.assignmentMarks(view.assignmentsView, didMove: added.id, to: 350)
        view.assignmentMarks(view.assignmentsView, didMove: UUID(), to: 350)
        #expect(model.assignments.item(added.id)?.y == 350)
        await model.assignments.waitForWrites()
        let id = model.noteID, page = try #require(model.currentPageID)
        let stored = try await model.service.perform { $0.loadAssignments(noteID: id, pageID: page) }
        #expect(stored.map(\.y) == [350], "gespeichert wie jede andere Änderung")

        // Letzte Seite: dahinter kommt nichts, es entsteht keine neue Seite.
        let count = model.pageCount
        await model.goToLast()
        coordinator.pageCanvas(view, didPull: .next, isReleased: false)
        #expect(proxy.turnHint == nil && model.turnTarget(.next) == nil)
        coordinator.pageCanvas(view, didPull: .next, isReleased: true)
        await model.turn(.next)
        #expect(model.pageCount == count && model.pageIndex == count - 1)
        coordinator.pageCanvas(view, didPull: .previous, isReleased: false)
        #expect(proxy.turnHint == PageTurnTarget(direction: .previous, label: "Seite \(count - 1)"))
        coordinator.pageCanvas(view, didPull: .previous, isReleased: true)
        #expect(proxy.turnHint == nil)
        for _ in 0..<100 where model.pageIndex != count - 2 {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(model.pageIndex == count - 2)
        #expect(model.turnTarget(.next)?.label == "Seite \(count)")

        // Vor Seite 1 liegt die Auftragsliste; auch dort und zurück.
        await model.goToPage(0)
        if model.hasList {
            #expect(model.turnTarget(.previous)?.label == "Aufträge")
            await model.turn(.previous)
            #expect(model.isListShown && model.turnTarget(.previous) == nil)
            #expect(model.turnTarget(.next)?.label == "Seite 1")
            let list = AssignmentBookView(model: model, proxy: proxy)
            list.pull(.next, isReleased: false)
            #expect(proxy.turnHint?.direction == .next)
            list.pull(nil, isReleased: false)
            #expect(proxy.turnHint == nil)
            list.pull(.next, isReleased: true)
            for _ in 0..<100 where model.isListShown {
                try await Task.sleep(for: .milliseconds(20))
            }
            #expect(!model.isListShown && model.pageIndex == 0)
        }
        for target in [PageTurnTarget(direction: .next, label: "Seite 2"), PageTurnTarget(direction: .previous, label: "Aufträge"), nil] {
            Support.render(PageTurnHint(target: target), size: CGSize(width: 400, height: 300))
        }
        await model.close()
    }

    @Test("Whiteboard und Mindmap: Die Fläche kehrt zurück, ein Finger an einem Knoten lässt los")
    func board() {
        let hand = HandGuard(defaults: Support.defaults())
        let view = BoardCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 600), hand: hand)
        let window = Support.host(view, size: CGSize(width: 800, height: 600))
        defer { window.isHidden = true }
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = false
        view.apply(state, isRulerOn: false, isReadOnly: false)
        view.layoutIfNeeded()
        view.show(BoardCamera(center: .zero, zoom: 1), animated: false)
        #expect(hand.isActive)
        view.handBlocker.begin([HandTouch(id: 1, isPen: false, time: 1)])
        view.show(BoardCamera(center: CGPoint(x: 400, y: 300), zoom: 1.5), animated: false)
        hand.began(HandTouch(id: 2, isPen: true, time: 1.1))
        #expect(abs(view.camera.center.x) < 1 && abs(view.camera.zoom - 1) < 0.01, "\(view.camera)")
        view.handWasRejected(rewinds: true)
        view.track(.began, at: CGPoint(x: 5, y: 5), time: 2)
        view.track(.discarded, at: .zero, time: 0)
        let sheet = MindSheetView(frame: .zero)
        let touches = MindTouchRecognizer(sheet: sheet)
        touches.hand = hand
        touches.touchesBegan([UITouch()], with: UIEvent())
        #expect(!sheet.lastTouchHit, "die Hand wählt keinen Knoten")
        touches.cancelFinger()
        #expect(!touches.gestureRecognizer(touches, shouldBeRequiredToFailBy: HandBlocker(hand: hand)))
    }

    @Test("Üben: Der Schutz hängt am Fenster und gilt nur, wenn der Finger nicht zeichnet")
    func practice() {
        let hand = HandGuard(defaults: Support.defaults())
        let window = Support.window(size: CGSize(width: 200, height: 200))
        window.rootViewController = UIHostingController(rootView: HandWatcher(hand: hand, isActive: true))
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        #expect(hand.isActive)
        #expect(window.gestureRecognizers?.contains { $0 is HandObserver } == true)
        window.isHidden = true
        let strip = LensStripView(frame: CGRect(x: 0, y: 0, width: 400, height: 220))
        strip.hand = hand
        #expect(strip.activePane.observer.hand === hand && strip.fieldPane.observer.hand === hand)
        strip.track(.discarded, in: strip.activePane, at: .zero, time: 0, touchType: .direct)
        #expect(!strip.activePane.endedWithHold)
    }
}
