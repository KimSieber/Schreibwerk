//
//  HandPairTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 01.01.2027 (v0.7.1, SW-86)
//
//  Zweck: Tests zur Geste mit zwei flach aufliegenden Fingern in der App:
//  Die Sperre gibt Rollen und Zoomen frei, sobald der zweite Finger
//  aufsetzt; Blatt und Fläche melden die Sperre auf dieselbe Weise an;
//  das Protokoll nennt das zugelassene Paar. Die Auflageflächen sind am
//  iPad gemessen (42 bis 73 Punkt). Die Regel selbst prüft der Kern
//  (TouchPairTests), die echten Gesten der Oberflächentest
//  `testZoomWithFlatFingers`.
//
//  Abhängigkeiten: Testing, PencilKit, SchreibwerkKern, Schreibwerk.
//

import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

/// Tests zur Geste mit zwei flach aufliegenden Fingern.
@Suite("Zwei Finger mit großer Auflagefläche (SW-86)", .serialized)
struct HandPairTests {
    /// Am Gerät gemessene Halbmesser gespreizter Finger in Punkt.
    nonisolated static let measured: [Double] = [42, 52, 63, 73]
    /// Paare aus Halbmessern: beide groß in jeder Reihenfolge, dazu je ein kleiner Finger vor und nach einem großen.
    nonisolated static let pairs: [[Double]] = measured.flatMap { first in measured.map { [first, $0] } } + measured.flatMap { [[20, $0], [$0, 20]] }

    /// Fingerberührung auf einer Zeichenfläche.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - radius: Auflagefläche.
    ///   - time: Zeitpunkt.
    /// - Returns: Berührung.
    private func finger(_ id: Int, _ radius: Double, at time: TimeInterval) -> HandTouch {
        HandTouch(id: id, isPen: false, radius: radius, time: time, location: CGPoint(x: 100 + 300 * Double(id), y: 400))
    }

    @Test("Die Sperre gibt Rollen und Zoomen frei, sobald der zweite Finger aufsetzt – auch flach aufliegend", arguments: pairs)
    func blockerReleases(radii: [Double]) {
        let hand = HandGuard(defaults: Support.defaults())
        hand.isActive = true
        let blocker = HandBlocker(hand: hand)
        blocker.begin([finger(1, radii[0], at: 1)])
        blocker.begin([finger(2, radii[1], at: 1.15)])
        #expect(blocker.verdict == .released, "\(radii): Rollen und Zoomen sind frei")
        blocker.end([finger(1, radii[0], at: 2), finger(2, radii[1], at: 2)])
        #expect(blocker.verdict == .released, "\(radii): nach dem Abheben nicht verweigert")
    }

    @Test("Setzen beide Finger im selben Augenblick auf, ist die Sperre sofort frei")
    func blockerTogether() {
        let hand = HandGuard(defaults: Support.defaults())
        hand.isActive = true
        let blocker = HandBlocker(hand: hand)
        blocker.begin([finger(1, 63, at: 1), finger(2, 52, at: 1)])
        #expect(blocker.verdict == .released)
    }

    @Test("Die Sperre hält weiter: einzelner großer Kontakt, Stift liegt auf, zweiter Finger zu spät, Stufe „Stark“; Stufe „Aus“ ist frei")
    func blockerHolds() {
        let hand = HandGuard(defaults: Support.defaults())
        hand.isActive = true
        let single = HandBlocker(hand: hand)
        single.begin([finger(1, 52, at: 1)])
        #expect(single.verdict == .waiting)
        single.end([finger(1, 52, at: 2)])
        #expect(single.verdict == .refused, "ein einzelner Kontakt mit großer Auflagefläche rollt nicht")
        hand.ended(finger(1, 52, at: 2))

        let late = HandBlocker(hand: hand)
        late.begin([finger(2, 52, at: 10)])
        late.begin([finger(3, 63, at: 10 + TouchGuard.pairTime + 0.2)])
        #expect(late.verdict == .waiting, "später als die Frist ist es kein Paar")
        late.end([finger(2, 52, at: 12), finger(3, 63, at: 12)])
        #expect(late.verdict == .refused)
        hand.ended(finger(2, 52, at: 12))
        hand.ended(finger(3, 63, at: 12))

        hand.began(HandTouch(id: 9, isPen: true, time: 20))
        let writing = HandBlocker(hand: hand)
        writing.begin([finger(4, 52, at: 20.5), finger(5, 63, at: 20.6)])
        #expect(writing.verdict == .waiting, "solange der Stift aufliegt, bewirken auch zwei Finger nichts")
        writing.end([finger(4, 52, at: 21), finger(5, 63, at: 21)])
        #expect(writing.verdict == .refused)

        let defaults = Support.defaults()
        defaults.set(PalmProtection.strong.rawValue, forKey: HandGuard.key)
        let strongHand = HandGuard(defaults: defaults)
        strongHand.isActive = true
        let strong = HandBlocker(hand: strongHand)
        strong.begin([finger(1, 30, at: 1)])
        #expect(strong.verdict == .waiting, "in der Stufe „Stark“ gilt ein Kontakt ab 28 Punkt als Hand")
        strong.begin([finger(2, 30, at: 1.2)])
        #expect(strong.verdict == .released, "das Paar gilt auch in der Stufe „Stark“")

        defaults.set(PalmProtection.off.rawValue, forKey: HandGuard.key)
        let offHand = HandGuard(defaults: defaults)
        offHand.isActive = true
        let off = HandBlocker(hand: offHand)
        off.begin([finger(1, 73, at: 1)])
        #expect(off.verdict == .released, "Stufe „Aus“: Jeder Finger wirkt")
    }

    // MARK: - Blatt und Fläche

    /// Baut ein Notizblatt im Fenster; der Finger zeichnet nicht.
    ///
    /// - Parameter hand: Handballenschutz.
    /// - Returns: Blatt und Fenster.
    private func makeSheet(hand: HandGuard) -> (view: PageCanvasView, window: UIWindow) {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000), hand: hand)
        let window = Support.host(view)
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = false
        view.apply(state, isRulerOn: false, isReadOnly: false)
        view.layoutIfNeeded()
        return (view, window)
    }

    /// Baut die Fläche eines Whiteboards im Fenster; der Finger zeichnet nicht.
    ///
    /// - Parameter hand: Handballenschutz.
    /// - Returns: Fläche und Fenster.
    private func makeBoard(hand: HandGuard) -> (view: BoardCanvasView, window: UIWindow) {
        let view = BoardCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 600), hand: hand)
        let window = Support.host(view, size: CGSize(width: 800, height: 600))
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = false
        view.apply(state, isRulerOn: false, isReadOnly: false)
        view.layoutIfNeeded()
        view.show(BoardCamera(center: .zero, zoom: 1), animated: false)
        return (view, window)
    }

    @Test("Blatt und Fläche melden die Sperre gleich an: Rollen und Zoomen warten auf sie, andere Gesten nicht")
    func registration() throws {
        let hand = HandGuard(defaults: Support.defaults())
        let (sheet, sheetWindow) = makeSheet(hand: hand)
        defer { sheetWindow.isHidden = true }
        let (board, boardWindow) = makeBoard(hand: HandGuard(defaults: Support.defaults()))
        defer { boardWindow.isHidden = true }
        for (name, blocker, canvas) in [("Blatt", sheet.handBlocker, sheet.canvas as UIScrollView), ("Fläche", board.handBlocker, board.canvas as UIScrollView)] {
            let pinch = try #require(canvas.pinchGestureRecognizer, "\(name): Die Fläche kann zoomen und hat eine Zoomgeste")
            #expect(blocker.view === canvas, "\(name): Die Sperre hängt an der Fläche")
            #expect(blocker.holdsBack(pinch) && blocker.shouldBeRequiredToFail(by: pinch), "\(name): Das Zoomen wartet auf die Sperre")
            #expect(blocker.holdsBack(canvas.panGestureRecognizer) && blocker.shouldBeRequiredToFail(by: canvas.panGestureRecognizer), "\(name): Das Rollen wartet auf die Sperre")
            let tap = UITapGestureRecognizer()
            canvas.addGestureRecognizer(tap)
            #expect(!blocker.holdsBack(tap) && !blocker.shouldBeRequiredToFail(by: tap), "\(name): Andere Gesten warten nicht")
            canvas.removeGestureRecognizer(tap)
        }
        // Die Zoomgeste des Blatts entsteht erst, wenn das Blatt zoomen kann – nach dem Anmelden der Sperre. Sie wartet trotzdem.
        let fresh = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000), hand: hand)
        #expect(fresh.canvas.pinchGestureRecognizer == nil, "vor dem Laden einer Seite hat das Blatt keine Zoomgeste")
        // Fremde Flächen hält die Sperre nicht auf; ohne Fläche niemanden.
        let other = UIScrollView()
        #expect(!sheet.handBlocker.holdsBack(other.panGestureRecognizer))
        let loose = HandBlocker(hand: hand)
        #expect(!loose.holdsBack(other.panGestureRecognizer) && !loose.shouldBeRequiredToFail(by: other.panGestureRecognizer))
    }

    @Test("Notizblatt: Zwei flache Finger zoomen, der Zoom bleibt; folgt der Stift rasch, kehrt das Blatt zurück")
    func sheet() {
        let hand = HandGuard(defaults: Support.defaults())
        let (view, window) = makeSheet(hand: hand)
        defer { window.isHidden = true }
        let before = view.canvas.zoomScale
        view.handBlocker.begin([finger(1, 52, at: 1)])
        #expect(view.handBlocker.verdict == .waiting)
        view.handBlocker.begin([finger(2, 63, at: 1.1)])
        #expect(view.handBlocker.verdict == .released)
        view.canvas.zoomScale = before * 1.5
        view.scrollViewDidZoom(view.canvas)
        #expect(hand.moved(HandTouch(id: 1, isPen: false, radius: 70, time: 1.3, location: CGPoint(x: 350, y: 460))))
        #expect(hand.moved(HandTouch(id: 2, isPen: false, radius: 73, time: 1.3, location: CGPoint(x: 760, y: 340))))
        #expect(abs(view.canvas.zoomScale - before * 1.5) < 0.001, "der Zoom bleibt: \(view.canvas.zoomScale)")
        // Der Stift folgt in Ruhe: Rollen und Zoomen enden, der Zoom bleibt.
        hand.began(HandTouch(id: 9, isPen: true, time: 3))
        #expect(hand.rules.rejection(of: 1) == .beforePen && abs(view.canvas.zoomScale - before * 1.5) < 0.001)
        hand.ended(HandTouch(id: 9, isPen: true, time: 3.5))
        hand.ended(finger(1, 52, at: 3.6))
        hand.ended(finger(2, 63, at: 3.6))
        view.handBlocker.reset()

        // Die Hand legt sich mit zwei Kontakten auf, der Stift folgt rasch: Das Blatt kehrt an die Stelle davor zurück.
        let resting = view.canvas.zoomScale
        view.handBlocker.begin([finger(3, 52, at: 10)])
        view.handBlocker.begin([finger(4, 63, at: 10.1)])
        view.canvas.zoomScale = resting * 0.9
        view.scrollViewDidZoom(view.canvas)
        hand.began(HandTouch(id: 9, isPen: true, time: 10.3))
        #expect(abs(view.canvas.zoomScale - resting) < 0.001, "zurück auf \(resting): \(view.canvas.zoomScale)")
    }

    @Test("Whiteboard und Mindmap: Zwei flache Finger zoomen, der Zoom bleibt; folgt der Stift rasch, kehrt die Fläche zurück")
    func board() {
        let hand = HandGuard(defaults: Support.defaults())
        let (view, window) = makeBoard(hand: hand)
        defer { window.isHidden = true }
        view.handBlocker.begin([finger(1, 73, at: 1)])
        #expect(view.handBlocker.verdict == .waiting)
        view.handBlocker.begin([finger(2, 42, at: 1.2)])
        #expect(view.handBlocker.verdict == .released)
        view.show(BoardCamera(center: CGPoint(x: 100, y: 50), zoom: 0.5), animated: false)
        #expect(hand.moved(HandTouch(id: 1, isPen: false, radius: 80, time: 1.5, location: CGPoint(x: 420, y: 400))))
        #expect(abs(view.camera.zoom - 0.5) < 0.01, "\(view.camera)")
        hand.ended(finger(1, 73, at: 2))
        hand.ended(finger(2, 42, at: 2))
        view.handBlocker.reset()

        view.handBlocker.begin([finger(3, 63, at: 10), finger(4, 52, at: 10)])
        #expect(view.handBlocker.verdict == .released)
        view.show(BoardCamera(center: CGPoint(x: 300, y: 300), zoom: 0.8), animated: false)
        hand.began(HandTouch(id: 9, isPen: true, time: 10.2))
        #expect(abs(view.camera.zoom - 0.5) < 0.01 && abs(view.camera.center.x - 100) < 1, "zurück an die Stelle davor: \(view.camera)")
    }

    // MARK: - Protokoll und Zählung

    @Test("Das Protokoll nennt das zugelassene Paar als „belassen“; ein einzelner großer Kontakt steht erst als „verworfen“ darin, wenn kein zweiter Finger folgt")
    func log() async throws {
        let hand = HandGuard(defaults: Support.defaults())
        hand.isActive = true
        let root = Support.emptyDirectory()
        let device = SyncDevice(id: "iPad-TEST0001", model: "iPad", system: "27.2", version: "0.7.1", build: "19")
        let log = SyncLog(root: root, device: device, isEnabled: true)
        hand.record(in: log)
        // Paar: beide groß.
        hand.began(finger(1, 52.4, at: 1))
        hand.began(finger(2, 63, at: 1.1))
        hand.moved(HandTouch(id: 1, isPen: false, radius: 70, time: 1.3))
        hand.ended(finger(1, 52.4, at: 2))
        hand.ended(finger(2, 63, at: 2))
        // Paar: erst klein, dann groß; der kleine wächst später.
        hand.began(finger(3, 20, at: 5))
        hand.began(finger(4, 42, at: 5.2))
        hand.moved(HandTouch(id: 3, isPen: false, radius: 40, time: 5.4))
        hand.ended(finger(3, 20, at: 6))
        hand.ended(finger(4, 42, at: 6))
        // Einzelner großer Kontakt.
        hand.began(finger(5, 73, at: 9))
        hand.ended(finger(5, 73, at: 9.2))
        log.flush()
        let folder = log.deviceDirectory
        let name = try #require(try FileManager.default.contentsOfDirectory(atPath: folder.path).first)
        let entries = SyncLog.read(folder.appendingPathComponent(name)).events.filter { $0.kind == "beruehrung" }
        #expect(entries.map(\.result) == ["belassen", "belassen", "belassen", "belassen", "verworfen"])
        #expect(entries.map(\.detail) == [
            "große Auflagefläche, zwei Finger, 52 pt", "große Auflagefläche, zwei Finger, 63 pt", "große Auflagefläche, zwei Finger, 42 pt",
            "Auflagefläche gewachsen, Geste läuft, 40 pt", "große Auflagefläche, 73 pt",
        ])
        hand.record(in: nil)
        hand.began(finger(6, 52, at: 20))
        hand.began(finger(7, 52, at: 20.1))
        try await Support.remove(root)
    }

    @Test("Wann ein einzelner großer Kontakt als verworfen gilt: beim Abheben, nach der Frist, mit dem Stift, mit einem späten zweiten Finger – nie nach dem Leeren")
    func undecided() {
        let hand = HandGuard(defaults: Support.defaults())
        hand.isActive = true
        var rejected: [String] = []
        var admitted: [Double] = []
        hand.onReject = { rejected.append("\($0.rawValue) \(Int($1))") }
        hand.onAdmit = { admitted.append($0) }
        // Abheben.
        hand.began(finger(1, 52, at: 1))
        #expect(rejected.isEmpty, "noch kann ein zweiter Finger folgen")
        hand.ended(finger(1, 52, at: 1.2))
        #expect(rejected == ["große Auflagefläche 52"])
        // Frist verstrichen: Die nächste Bewegung hält es fest, einmal.
        hand.began(finger(2, 63, at: 5))
        hand.moved(HandTouch(id: 2, isPen: false, radius: 63, time: 5.3))
        #expect(rejected.count == 1)
        hand.moved(HandTouch(id: 2, isPen: false, radius: 63, time: 5.8))
        hand.moved(HandTouch(id: 2, isPen: false, radius: 63, time: 5.9))
        hand.ended(finger(2, 63, at: 6))
        #expect(rejected == ["große Auflagefläche 52", "große Auflagefläche 63"])
        // Der Stift setzt auf.
        hand.began(finger(3, 42, at: 10))
        hand.began(HandTouch(id: 9, isPen: true, time: 10.2))
        #expect(rejected.last == "große Auflagefläche 42" && rejected.count == 3)
        hand.ended(HandTouch(id: 9, isPen: true, time: 10.5))
        hand.ended(finger(3, 42, at: 10.6))
        #expect(rejected.count == 3)
        // Ein zweiter Finger kommt zu spät: beide verworfen, jeder einmal.
        hand.began(finger(4, 52, at: 20))
        hand.began(finger(5, 73, at: 20.9))
        #expect(rejected.suffix(2) == ["große Auflagefläche 73", "große Auflagefläche 52"] && rejected.count == 5)
        hand.ended(finger(4, 52, at: 21))
        hand.ended(finger(5, 73, at: 21))
        #expect(rejected.count == 5 && admitted.isEmpty)
        // Eine Fingerkuppe wächst an ihrem Ort und bekommt rechtzeitig einen zweiten Finger: belassen, nicht verworfen.
        hand.began(finger(6, 20, at: 30))
        #expect(!hand.moved(HandTouch(id: 6, isPen: false, radius: 44, time: 30.1)))
        #expect(rejected.count == 5, "noch offen")
        #expect(hand.began(finger(7, 52, at: 30.3)))
        #expect(rejected.count == 5 && admitted == [44, 52] && hand.rules.hasOnlyAccepted)
        hand.ended(finger(6, 20, at: 31))
        hand.ended(finger(7, 52, at: 31))
        // Die Kennung kommt wieder, ohne dass die frühere Berührung abhob: Die frühere steht als verworfen fest.
        hand.began(finger(10, 63, at: 35))
        hand.began(finger(10, 73, at: 35.2))
        #expect(rejected.count == 6 && rejected.last == "große Auflagefläche 63")
        hand.ended(finger(10, 73, at: 35.4))
        #expect(rejected.count == 7 && rejected.last == "große Auflagefläche 73")
        // Leeren: Ein offener Kontakt wird vergessen, nicht nachträglich gemeldet.
        hand.began(finger(8, 52, at: 40))
        hand.reset()
        hand.began(finger(9, 10, at: 50))
        hand.ended(finger(9, 10, at: 50.1))
        #expect(rejected.count == 7)
    }

    @Test("Ein Finger, der erst verworfen und dann mit einem zweiten zugelassen wird, zählt als Berührung mit")
    func observerCounts() {
        let hand = HandGuard(defaults: Support.defaults())
        hand.isActive = true
        let first: Set<UITouch> = [UITouch()], second: Set<UITouch> = [UITouch()]
        let time = first.first?.timestamp ?? 0
        // Der Stift hob gerade ab: Ein einzelner Finger wirkt noch nicht, zwei schon.
        hand.began(HandTouch(id: 99, isPen: true, time: time))
        hand.ended(HandTouch(id: 99, isPen: true, time: time))
        let observer = TouchObserver(target: nil, action: nil)
        observer.hand = hand
        var phases: [TouchObserver.Phase] = []
        observer.handler = { phase, _, _ in phases.append(phase) }
        observer.touchesBegan(first, with: UIEvent())
        #expect(observer.activeTouchCount == 0 && phases.isEmpty)
        observer.touchesBegan(second, with: UIEvent())
        #expect(observer.activeTouchCount == 2, "beide Finger liegen und zählen")
        observer.touchesEnded(first, with: UIEvent())
        #expect(observer.activeTouchCount == 1)
        observer.touchesEnded(second, with: UIEvent())
        #expect(observer.activeTouchCount == 0)
        // Ein Finger, der nachträglich verworfen wird, wartet ebenfalls – und ist nach dem Abheben vergessen.
        observer.reset()
        observer.touchesBegan(first, with: UIEvent())
        observer.touchesEnded(first, with: UIEvent())
        observer.reset()
        #expect(observer.activeTouchCount == 0)
    }

    @Test("Der Testschalter für die Auflagefläche gilt nur im Debug-Bau und nur mit einer Zahl über null")
    func testSwitch() {
        #expect(HandTouch.testRadius(["Schreibwerk", "-UITestFingerRadius", "52"]) == 52)
        #expect(HandTouch.testRadius(["Schreibwerk", "-UITestFingerRadius", "63.5"]) == 63.5)
        #expect(HandTouch.testRadius(["Schreibwerk", "-UITestFingerRadius"]) == nil)
        #expect(HandTouch.testRadius(["Schreibwerk", "-UITestFingerRadius", "groß"]) == nil)
        #expect(HandTouch.testRadius(["Schreibwerk", "-UITestFingerRadius", "0"]) == nil)
        #expect(HandTouch.testRadius(["Schreibwerk"]) == nil)
        #expect(HandTouch.testRadius(TestArguments(["Schreibwerk", "-UITestFingerRadius", "52"], isDebugBuild: false)) == nil)
        #expect(HandTouch.simulatedRadius == HandTouch.fingertipRadius, "die Einzeltests laufen ohne den Schalter")
        #expect(HandTouch(UITouch()).radius == HandTouch.fingertipRadius && !HandTouch(UITouch()).isOnInk)
    }
}
