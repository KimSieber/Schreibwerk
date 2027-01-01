//
//  HandGuardTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.3, SW-54, SW-57, SW-58, SW-59, SW-62)
//
//  Geändert: 25.12.2026 (v0.6.1: Zoomen und Blättern mit dem Finger, SW-71, SW-70)
//  Geändert: 01.01.2027 (v0.7.1: Ein einzelner großer Kontakt wird erst gemeldet, wenn kein zweiter Finger folgt, SW-86)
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
    /// Gemeldete Aufforderungen: `true`, wenn zurückzunehmen ist.
    var calls: [Bool] = []
    /// Seit wann jeweils zurückzunehmen ist.
    var since: [TimeInterval?] = []

    /// Merkt eine Aufforderung.
    func handWasRejected(rewindsSince since: TimeInterval?) {
        calls.append(since != nil)
        self.since.append(since)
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

    @Test("SW-90: Drückt der Stift einen Knopf, zählt der Tipp auch, wenn sich dabei die Hand auflegt; beim Schreiben gilt die Hand")
    func penPressesWithRestingHand() {
        var time: TimeInterval = 100
        let hand = HandGuard(defaults: Support.defaults(), uptime: { time })
        hand.isActive = true
        // Der Stift steht auf einem Knopf, erst danach legt sich die Hand auf und bleibt liegen.
        hand.began(HandTouch(id: 1, isPen: true, time: 100, isOnInk: false))
        #expect(!hand.began(HandTouch(id: 2, isPen: false, time: 100.05)))
        #expect(hand.allowsPress(), "der Knopf meldet sich vor dem Beobachter")
        hand.ended(HandTouch(id: 1, isPen: true, time: 100.1))
        #expect(hand.allowsPress(), "der Knopf meldet sich nach dem Beobachter")
        // Später gilt wieder die Hand.
        time = 101
        #expect(!hand.allowsPress())
        // Der Stift schreibt: Die Hand drückt keinen Knopf.
        hand.began(HandTouch(id: 1, isPen: true, time: 101))
        #expect(!hand.began(HandTouch(id: 3, isPen: false, time: 101.1)))
        #expect(!hand.allowsPress())

        // Zeichenflächen und alles darin zählen als Fläche, Leisten nicht.
        let canvas = PKCanvasView(), inner = UIView(), bar = UIView()
        canvas.addSubview(inner)
        #expect(HandTouch.isInk(canvas) && HandTouch.isInk(inner) && !HandTouch.isInk(bar) && !HandTouch.isInk(nil))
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
        // Seit 0.7.1 (SW-86) steht ein einzelner großer Kontakt erst fest, wenn kein zweiter Finger mehr folgen kann –
        // hier beim Abheben. Vorher wurde er schon beim Aufsetzen gemeldet.
        hand.began(HandTouch(id: 3, isPen: false, radius: 50, time: 9))
        #expect(client.calls == [true] && reports.map(\.0) == [.beforePen])
        hand.ended(HandTouch(id: 3, isPen: false, time: 9.1))
        #expect(client.calls == [true] && reports.map(\.0) == [.beforePen, .palm])
        hand.began(HandTouch(id: 4, isPen: false, radius: 10, time: 10))
        hand.moved(HandTouch(id: 4, isPen: false, radius: 40, time: 10.2))
        #expect(client.calls == [true, true] && client.since == [1, 10], "Rollen und Ziehen enden sofort")
        hand.ended(HandTouch(id: 4, isPen: false, time: 10.3))
        #expect(reports.last?.0 == .grown && reports.count == 3)

        let root = Support.emptyDirectory()
        let device = SyncDevice(id: "iPad-TEST0001", model: "iPad", system: "27.2", version: "0.5.3", build: "14")
        let log = SyncLog(root: root, device: device, isEnabled: true)
        hand.record(in: log)
        hand.began(HandTouch(id: 5, isPen: false, radius: 52.4, time: 20))
        hand.ended(HandTouch(id: 5, isPen: false, time: 20.2))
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
        free.onFirstTouch = { _ in touched += 1 }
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
        view.touch.longPressTimerFired()
        view.track(.ended, at: CGPoint(x: 200, y: 200), time: 1.1, touchCount: 0)
        #expect(recorder.taps == 0 && !view.touch.didLongPress)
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
        let stored = try await model.service.perform { try $0.loadAssignments(noteID: id, pageID: page) }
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
        view.handWasRejected(rewindsSince: 0)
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
        #expect(!strip.activePane.touch.endedWithHold)
    }
}

/// Tests zu den Fehlern aus dem Test von 0.6: Zoomen springt zurück (SW-71), Blättern mit dem Finger setzt aus (SW-70).
@Suite("Zoomen und Blättern mit dem Finger (SW-70, SW-71)", .serialized)
struct HandGestureTests {
    /// Baut eine Fläche mit einer leeren Seite im Fenster; der Finger zeichnet nicht.
    ///
    /// - Parameter hand: Handballenschutz.
    /// - Returns: Fläche, Aufzeichnung und Fenster.
    private func makeCanvas(hand: HandGuard = HandGuard(defaults: Support.defaults())) -> (view: PageCanvasView, recorder: CanvasRecorder, window: UIWindow) {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000), hand: hand)
        let recorder = CanvasRecorder()
        view.delegate = recorder
        let window = Support.host(view)
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = false
        view.apply(state, isRulerOn: false, isReadOnly: false)
        view.layoutIfNeeded()
        return (view, recorder, window)
    }

    /// Setzt den Zoom, wie es die Geste mit zwei Fingern tut.
    ///
    /// - Parameters:
    ///   - view: Fläche.
    ///   - zoom: Zoomstufe.
    private func zoom(_ view: PageCanvasView, to zoom: CGFloat) {
        view.canvas.zoomScale = zoom
        view.scrollViewDidZoom(view.canvas)
    }

    @Test("SW-71: Zoomen mit zwei Fingern bleibt, auch wenn die Auflagefläche von Daumen und Finger wächst")
    func zoomKeeps() {
        let hand = HandGuard(defaults: Support.defaults())
        let (view, _, window) = makeCanvas(hand: hand)
        defer { window.isHidden = true }
        var spared: [Double] = []
        hand.onSpare = { spared.append($0) }
        let before = view.canvas.zoomScale
        view.handBlocker.begin([HandTouch(id: 1, isPen: false, radius: 20, time: 1, location: CGPoint(x: 300, y: 500))])
        hand.began(HandTouch(id: 2, isPen: false, radius: 22, time: 1.05, location: CGPoint(x: 400, y: 400)))
        zoom(view, to: before * 1.5)
        #expect(hand.moved(HandTouch(id: 1, isPen: false, radius: 37, time: 1.4, location: CGPoint(x: 250, y: 560))))
        #expect(hand.moved(HandTouch(id: 2, isPen: false, radius: 41, time: 1.4, location: CGPoint(x: 460, y: 340))))
        hand.moved(HandTouch(id: 2, isPen: false, radius: 45, time: 1.5, location: CGPoint(x: 470, y: 330)))
        #expect(abs(view.canvas.zoomScale - before * 1.5) < 0.001, "Zoom \(view.canvas.zoomScale), vorher \(before)")
        #expect(spared == [37, 41], "je Finger einmal vermerkt")
        // Hinaus ebenso.
        zoom(view, to: before * 0.9)
        hand.moved(HandTouch(id: 1, isPen: false, radius: 50, time: 1.8, location: CGPoint(x: 330, y: 470)))
        #expect(abs(view.canvas.zoomScale - before * 0.9) < 0.001)
        // Der Schutz bleibt: Setzt der Stift auf, enden Rollen und Zoomen – ohne Rückkehr, die Geste lief in Ruhe.
        hand.began(HandTouch(id: 9, isPen: true, time: 3))
        #expect(hand.rules.rejection(of: 1) == .beforePen && abs(view.canvas.zoomScale - before * 0.9) < 0.001)
    }

    @Test("SW-71: Legt sich die Hand neben das Blatt und folgt der Stift, bleibt der Zoom; auf dem Blatt kehrt es weiter zurück")
    func staleRestingPlace() {
        let (view, _, window) = makeCanvas()
        defer { window.isHidden = true }
        let before = view.canvas.zoomScale
        // Zoomen mit zwei Fingern, abgeschlossen.
        view.handBlocker.begin([HandTouch(id: 1, isPen: false, time: 1)])
        view.hand.began(HandTouch(id: 2, isPen: false, time: 1.05))
        zoom(view, to: before * 1.5)
        view.hand.ended(HandTouch(id: 1, isPen: false, time: 2))
        view.hand.ended(HandTouch(id: 2, isPen: false, time: 2))
        view.handBlocker.reset()
        // Viel später: Die Hand legt sich neben das Blatt (Leiste, Schreibstreifen der Lupe), der Stift folgt.
        view.hand.began(HandTouch(id: 3, isPen: false, time: 60))
        view.hand.began(HandTouch(id: 4, isPen: true, time: 60.1))
        #expect(abs(view.canvas.zoomScale - before * 1.5) < 0.001, "Zoom \(view.canvas.zoomScale), vorher \(before)")
        view.hand.ended(HandTouch(id: 3, isPen: false, time: 61))
        view.hand.ended(HandTouch(id: 4, isPen: true, time: 61))
        // Auf dem Blatt: Hand kurz vor dem Stift setzt das Blatt zurück (SW-62).
        view.handBlocker.begin([HandTouch(id: 5, isPen: false, time: 70)])
        zoom(view, to: before * 2)
        view.hand.began(HandTouch(id: 6, isPen: true, time: 70.2))
        #expect(abs(view.canvas.zoomScale - before * 1.5) < 0.001, "Zoom \(view.canvas.zoomScale)")
    }

    @Test("SW-62 bleibt: Eine Hand, die an ihrem Ort wächst, setzt das Blatt zurück; ein Finger im Zug nicht")
    func growthOnSheet() {
        let (view, _, window) = makeCanvas()
        defer { window.isHidden = true }
        view.canvas.contentOffset = CGPoint(x: -20, y: 100)
        view.handBlocker.begin([HandTouch(id: 1, isPen: false, radius: 20, time: 1, location: CGPoint(x: 400, y: 500))])
        view.canvas.contentOffset = CGPoint(x: -20, y: 112)
        #expect(!view.hand.moved(HandTouch(id: 1, isPen: false, radius: 44, time: 1.1, location: CGPoint(x: 400, y: 488))))
        #expect(abs(view.canvas.contentOffset.y - 100) < 1, "\(view.canvas.contentOffset)")
        view.hand.ended(HandTouch(id: 1, isPen: false, time: 1.2))
        view.handBlocker.reset()

        view.handBlocker.begin([HandTouch(id: 2, isPen: false, radius: 20, time: 5, location: CGPoint(x: 400, y: 500))])
        view.canvas.contentOffset = CGPoint(x: -20, y: 160)
        #expect(view.hand.moved(HandTouch(id: 2, isPen: false, radius: 24, time: 5.1, location: CGPoint(x: 400, y: 440))))
        #expect(view.hand.moved(HandTouch(id: 2, isPen: false, radius: 44, time: 5.2, location: CGPoint(x: 400, y: 430))))
        #expect(abs(view.canvas.contentOffset.y - 160) < 1, "das Rollen läuft weiter: \(view.canvas.contentOffset)")
    }

    @Test("SW-70: Nach leichtem Zoomen ist der Rand des Blatts zu sehen, und der Zug blättert in beide Richtungen")
    func edgeVisible() {
        let (view, _, window) = makeCanvas()
        defer { window.isHidden = true }
        zoom(view, to: view.canvas.zoomScale * 1.02)
        let inset = view.canvas.adjustedContentInset
        let lowest = -inset.left, highest = view.canvas.contentSize.width + inset.right - view.canvas.bounds.width
        #expect(highest > lowest + SheetEdges.tolerance && highest < 0, "das Blatt ragt weniger weit hinaus, als sein Rand breit ist: \(lowest) … \(highest)")
        /// Ein Zug mit einem Finger, vom Aufsetzen an.
        func drag(_ x: CGFloat, from offset: CGFloat) -> PageTurnDirection? {
            view.pull(.cancelled, translation: .zero, touches: 0)
            view.canvas.contentOffset.x = offset
            view.handBlocker.reset()
            view.handBlocker.begin([HandTouch(id: 1, isPen: false, time: 5)])
            view.pull(.began, translation: .zero, touches: 1)
            view.pull(.changed, translation: CGPoint(x: x, y: 5), touches: 1)
            view.hand.ended(HandTouch(id: 1, isPen: false, time: 6))
            return view.pulled
        }
        #expect(drag(120, from: highest) == .previous, "am rechten Ende liegend zurückblättern")
        #expect(drag(-120, from: lowest) == .next, "am linken Ende liegend vorblättern")
        #expect(drag(120, from: (lowest + highest) / 2) == .previous && drag(-120, from: (lowest + highest) / 2) == .next)
        // Ein vergrößertes Blatt, das nicht am Rand liegt, blättert weiterhin nicht.
        zoom(view, to: view.canvas.zoomScale * 2)
        #expect(drag(300, from: 200) == nil && drag(-300, from: 200) == nil)
        #expect(drag(300, from: 1) == nil, "der linke Blattrand liegt knapp außerhalb des Bilds")
        #expect(drag(300, from: 0) == .previous)
    }

    @Test("SW-70: Der Zustand der Berührungen wird bei Seitenwechsel, im Hintergrund und ohne Fenster geleert")
    func forgetting() {
        let hand = HandGuard(defaults: Support.defaults())
        let (view, recorder, window) = makeCanvas(hand: hand)
        /// Lässt einen Stift und einen Finger stehen, deren Ende nie gemeldet wird.
        func leaveTouches() {
            hand.began(HandTouch(id: 1, isPen: true, time: 1))
            hand.began(HandTouch(id: 2, isPen: false, time: 1.1))
            #expect(hand.rules.isPenDown && hand.rules.rejection(of: 2) == .writing && !hand.allowsPress())
        }
        leaveTouches()
        view.handBlocker.reset()
        view.handBlocker.begin([HandTouch(id: 3, isPen: false, time: 2)])
        view.pull(.began, translation: .zero, touches: 1)
        view.forgetTouches()
        #expect(!hand.rules.isPenDown && hand.rules.radius(of: 2) == nil && hand.allowsPress())
        #expect(view.pulled == nil && recorder.pulls.last?.direction == nil)
        #expect(hand.began(HandTouch(id: 2, isPen: false, time: 2.5)), "der nächste Finger wirkt wieder")
        hand.ended(HandTouch(id: 2, isPen: false, time: 2.6))

        leaveTouches()
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        #expect(!hand.rules.isPenDown && hand.rules.radius(of: 2) == nil)

        leaveTouches()
        view.removeFromSuperview()
        #expect(!hand.rules.isPenDown && hand.rules.radius(of: 2) == nil)
        window.isHidden = true

        // Whiteboard und Mindmap ebenso.
        let boardHand = HandGuard(defaults: Support.defaults())
        let board = BoardCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 600), hand: boardHand)
        let boardWindow = Support.host(board, size: CGSize(width: 800, height: 600))
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = false
        board.apply(state, isRulerOn: false, isReadOnly: false)
        boardHand.began(HandTouch(id: 1, isPen: true, time: 1))
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        #expect(!boardHand.rules.isPenDown)
        boardHand.began(HandTouch(id: 1, isPen: true, time: 2))
        board.removeFromSuperview()
        #expect(!boardHand.rules.isPenDown)
        boardWindow.isHidden = true
    }

    @Test("SW-70: Eine Berührung, die schon liegt, behält ihre Entscheidung; eine neu vergebene Kennung erbt keine")
    func identifiers() {
        let hand = HandGuard(defaults: Support.defaults())
        hand.isActive = true
        var reports: [TouchRejection] = []
        hand.onReject = { reason, _ in reports.append(reason) }
        #expect(!hand.began(HandTouch(id: 1, isPen: false, radius: 60, time: 1)))
        #expect(!hand.began(HandTouch(id: 1, isPen: false, radius: 60, time: 1)), "zweiter Beobachter")
        // Seit 0.7.1 (SW-86) wird ein einzelner großer Kontakt erst vermerkt, wenn kein zweiter Finger mehr folgen kann.
        #expect(reports.isEmpty, "noch kann ein zweiter Finger folgen")
        // Das Abheben blieb aus; die Kennung kommt wieder.
        #expect(hand.began(HandTouch(id: 1, isPen: false, radius: 10, time: 9)))
        #expect(reports == [.palm], "einmal vermerkt")
        #expect(hand.allowsPress())
        // Berührung des Systems: Solange sie liegt, gilt die erste Entscheidung.
        let touch = UITouch()
        #expect(hand.accepts(touch))
        hand.began(HandTouch(id: 77, isPen: true, time: touch.timestamp))
        #expect(!hand.accepts(touch), "der Stift hat aufgesetzt: der Finger ist verworfen")
        hand.reset()
        #expect(hand.accepts(touch) && !hand.rules.isPenDown)
    }

    @Test("SW-71: Das Protokoll hält auch Berührungen fest, die trotz gewachsener Auflagefläche weiter wirken")
    func sparedInLog() async throws {
        let hand = HandGuard(defaults: Support.defaults())
        hand.isActive = true
        let root = Support.emptyDirectory()
        let device = SyncDevice(id: "iPad-TEST0001", model: "iPad", system: "27.2", version: "0.6.1", build: "16")
        let log = SyncLog(root: root, device: device, isEnabled: true)
        hand.record(in: log)
        hand.began(HandTouch(id: 1, isPen: false, radius: 20, time: 1))
        hand.began(HandTouch(id: 2, isPen: false, radius: 20, time: 1.1))
        hand.moved(HandTouch(id: 1, isPen: false, radius: 38.6, time: 1.3))
        hand.moved(HandTouch(id: 1, isPen: false, radius: 50, time: 1.4))
        log.flush()
        let folder = log.deviceDirectory
        let name = try #require(try FileManager.default.contentsOfDirectory(atPath: folder.path).first)
        let entries = SyncLog.read(folder.appendingPathComponent(name)).events.filter { $0.kind == "beruehrung" }
        #expect(entries.map(\.result) == ["belassen"] && entries.first?.detail == "Auflagefläche gewachsen, Geste läuft, 39 pt")
        hand.record(in: nil)
        hand.moved(HandTouch(id: 2, isPen: false, radius: 50, time: 1.5))
        try await Support.remove(root)
    }

    @Test("SW-71: Whiteboard und Mindmap – Zoomen bleibt bei wachsender Auflagefläche; die Hand neben der Fläche setzt sie nicht zurück")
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
        view.handBlocker.begin([HandTouch(id: 1, isPen: false, radius: 20, time: 1)])
        hand.began(HandTouch(id: 2, isPen: false, radius: 20, time: 1.1))
        view.show(BoardCamera(center: CGPoint(x: 100, y: 50), zoom: 1.6), animated: false)
        #expect(hand.moved(HandTouch(id: 1, isPen: false, radius: 48, time: 1.5)))
        #expect(abs(view.camera.zoom - 1.6) < 0.01, "\(view.camera)")
        hand.ended(HandTouch(id: 1, isPen: false, time: 2))
        hand.ended(HandTouch(id: 2, isPen: false, time: 2))
        view.handBlocker.reset()
        hand.began(HandTouch(id: 3, isPen: false, time: 60))
        hand.began(HandTouch(id: 4, isPen: true, time: 60.1))
        #expect(abs(view.camera.zoom - 1.6) < 0.01, "\(view.camera)")
    }

    @Test("SW-70: 50 Runden vor- und zurückblättern im Wechsel mit Zoomen, Stift, Hand und abgebrochenen Berührungen")
    func endurance() {
        let hand = HandGuard(defaults: Support.defaults())
        let (view, recorder, window) = makeCanvas(hand: hand)
        defer { window.isHidden = true }
        let fitted = view.canvas.zoomScale
        var time: TimeInterval = 100
        /// Ein Zug mit einem Finger über den Rand, im Bogen und mit wachsender Auflagefläche; das System vergibt dieselben Kennungen immer wieder.
        func turn(_ direction: PageTurnDirection, id: Int, round: Int) {
            let sign: CGFloat = direction == .next ? -1 : 1
            time += 2
            view.handBlocker.reset()
            view.handBlocker.begin([HandTouch(id: id, isPen: false, radius: 18, time: time, location: CGPoint(x: 400, y: 500))])
            #expect(view.handBlocker.verdict == .released, "Runde \(round): Der Finger darf rollen")
            view.pull(.began, translation: .zero, touches: 1)
            for step in 1...6 {
                let way = CGPoint(x: sign * CGFloat(step) * 25, y: CGFloat(step) * 9)
                hand.moved(HandTouch(id: id, isPen: false, radius: 18 + Double(step) * 5, time: time + Double(step) * 0.02, location: CGPoint(x: 400 + way.x, y: 500 + way.y)))
                view.pull(.changed, translation: way, touches: 1)
            }
            #expect(view.pulled == direction, "Runde \(round): \(String(describing: view.pulled))")
            view.pull(.ended, translation: CGPoint(x: sign * 150, y: 54), touches: 0)
            #expect(recorder.pulls.last?.direction == direction && recorder.pulls.last?.isReleased == true, "Runde \(round)")
            hand.ended(HandTouch(id: id, isPen: false, time: time + 0.3))
            // Die neue Seite erscheint.
            view.forgetTouches()
            view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        }
        for round in 1...50 {
            turn(.next, id: 1, round: round)
            // Zoomen mit Daumen und Finger, die flacher aufliegen; danach liegt das Blatt knapp neben der Einpassung.
            time += 2
            view.handBlocker.reset()
            view.handBlocker.begin([HandTouch(id: 1, isPen: false, radius: 20, time: time)])
            hand.began(HandTouch(id: 2, isPen: false, radius: 24, time: time + 0.05))
            zoom(view, to: fitted * (round.isMultiple(of: 2) ? 1.015 : 0.9))
            hand.moved(HandTouch(id: 1, isPen: false, radius: 40, time: time + 0.2))
            #expect(abs(view.canvas.zoomScale - fitted * (round.isMultiple(of: 2) ? 1.015 : 0.9)) < 0.001, "Runde \(round): Der Zoom bleibt")
            hand.ended(HandTouch(id: 1, isPen: false, time: time + 0.5))
            hand.ended(HandTouch(id: 2, isPen: false, time: time + 0.5))
            // Schreiben: Die Hand liegt, der Stift setzt auf und hebt ab; das Abheben der Hand bleibt jedes dritte Mal aus.
            time += 2
            hand.began(HandTouch(id: 3, isPen: false, radius: 60, time: time))
            hand.began(HandTouch(id: 4, isPen: true, time: time + 0.5))
            hand.ended(HandTouch(id: 4, isPen: true, time: time + 1))
            if !round.isMultiple(of: 3) {
                hand.ended(HandTouch(id: 3, isPen: false, time: time + 1.1))
            }
            // Jede fünfte Runde bleibt auch der Stift stehen, und die App geht in den Hintergrund.
            if round.isMultiple(of: 5) {
                hand.began(HandTouch(id: 1, isPen: true, time: time + 1.2))
                NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
            }
            time += 4
            turn(.previous, id: round.isMultiple(of: 3) ? 3 : 1, round: round)
        }
        #expect(recorder.pulls.filter { $0.isReleased && $0.direction != nil }.count == 100)
    }
}
