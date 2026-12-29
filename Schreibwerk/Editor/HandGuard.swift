//
//  HandGuard.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.3, SW-62)
//
//  Geändert: 25.12.2026 (v0.6.1: Gesten mit zwei Fingern und einzelnem Finger nach dem neuen Regelwerk, Eintrag „belassen“ im Protokoll, SW-71, SW-70)
//
//  Geändert: 29.12.2026 (v0.7: Ein Knopf, den der Stift drückt, löst auch aus, wenn sich dabei die Hand auflegt, SW-90)
//
//  Zweck: Handballenschutz eines geöffneten Dokuments. Die Regeln stehen im
//  Kern (`TouchGuard`); hier werden Berührungen beobachtet und verworfen:
//  - `HandGuard`: Zustand je Dokument, gemeinsam für Blatt, Fläche,
//    Schreibstreifen, Übungsfeld und Leisten; nennt den Zeichenflächen,
//    wann ein Rollen abzubrechen und zurückzunehmen ist, und hält
//    verworfene Berührungen im Abgleichprotokoll fest (Größe und Grund,
//    keine Inhalte);
//  - `HandObserver`: läuft am Fenster mit und meldet jede Berührung;
//  - `HandWatcher`: hängt den Schutz an Ansichten ohne eigene Fläche dafür;
//  - `HandBlocker`: Geste, auf deren Scheitern Rollen und Zoomen warten –
//    sie scheitert sofort, wenn die Berührung wirken darf.
//
//  Ob Finger oder Stift, steht beim Treffertest noch nicht fest; deshalb
//  entscheidet überall die Berührung in der Geste, nie `hitTest`. Der
//  Schutz baut nicht auf den schwebenden Stift.
//
//  Seit 0.6.1 (SW-70, SW-71): Berührungen melden auch ihren Ort – eine
//  gewollte Geste verwirft keine wachsende Auflagefläche mehr (Regel im
//  Kern); das Protokoll hält auch solche belassenen Berührungen fest. Die
//  Zeichenflächen erfahren, seit wann zurückzunehmen ist, und kehren nur
//  an eine Stelle zurück, die zu dieser Berührung gehört. `reset` leert
//  den Zustand bei Seitenwechsel, im Hintergrund und ohne Fenster.
//
//  Abhängigkeiten: SwiftUI, UIKit, PencilKit, SchreibwerkKern.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Was der Handballenschutz von einer Berührung wissen muss.
struct HandTouch: Equatable {
    /// Kennung, solange die Berührung liegt.
    let id: Int
    /// `true` für den Stift.
    let isPen: Bool
    /// Auflagefläche (Halbmesser in Punkt).
    let radius: Double
    /// Zeitpunkt (Betriebszeit in Sekunden).
    let time: TimeInterval
    /// Ort im Fenster oder `nil`, wenn er nicht bekannt ist.
    let location: CGPoint?
    /// `true`, wenn die Berührung auf einer Zeichenfläche aufsetzte – sie kann dann keinen Knopf drücken.
    let isOnInk: Bool

    /// Legt die Angaben an.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - isPen: `true` für den Stift.
    ///   - radius: Auflagefläche.
    ///   - time: Zeitpunkt.
    ///   - location: Ort im Fenster.
    ///   - isOnInk: `true` auf einer Zeichenfläche.
    init(id: Int, isPen: Bool, radius: Double = 8, time: TimeInterval, location: CGPoint? = nil, isOnInk: Bool = true) {
        self.id = id
        self.isPen = isPen
        self.radius = radius
        self.time = time
        self.location = location
        self.isOnInk = isOnInk
    }

    /// Prüft, ob eine Ansicht zu einer Zeichenfläche gehört.
    ///
    /// - Parameter view: Ansicht, die eine Berührung getroffen hat.
    /// - Returns: `true` für eine PencilKit-Fläche und alles darin.
    static func isInk(_ view: UIView?) -> Bool {
        var current = view
        while let candidate = current {
            if candidate is PKCanvasView {
                return true
            }
            current = candidate.superview
        }
        return false
    }

    /// Liest die Angaben einer Berührung des Systems.
    ///
    /// Der Simulator misst keine Auflagefläche, sondern meldet je Gerätemodell einen festen Wert (iPad 13 Zoll 37,2 Punkt,
    /// iPad 11 Zoll 31,9 Punkt). Dort gilt deshalb die Fläche einer Fingerkuppe; sonst wäre jeder Finger eine Hand.
    ///
    /// - Parameter touch: Berührung.
    init(_ touch: UITouch) {
        #if targetEnvironment(simulator)
        self.init(
            id: ObjectIdentifier(touch).hashValue, isPen: touch.type == .pencil, time: touch.timestamp, location: touch.location(in: nil),
            isOnInk: Self.isInk(touch.view)
        )
        #else
        self.init(
            id: ObjectIdentifier(touch).hashValue, isPen: touch.type == .pencil, radius: Double(touch.majorRadius), time: touch.timestamp,
            location: touch.location(in: nil), isOnInk: Self.isInk(touch.view)
        )
        #endif
    }
}

extension PalmProtection {
    /// Text für die Auswahl.
    var displayName: String {
        switch self {
        case .normal: return String(localized: "Normal")
        case .strong: return String(localized: "Stark")
        case .off: return String(localized: "Aus")
        }
    }
}

/// Zeichenfläche, die auf den Handballenschutz hört.
protocol HandGuardClient: AnyObject {
    /// Fingerberührungen bewirken nichts mehr: Laufendes Rollen, Zoomen und Ziehen endet.
    ///
    /// - Parameter since: Zeitpunkt, zu dem die früheste der verworfenen Berührungen aufsetzte, wenn zurückzunehmen
    ///   ist, was sie bewirkt haben; `nil`, wenn nichts zurückzunehmen ist. Die Fläche kehrt nur an eine Stelle zurück,
    ///   die sie sich für diese Berührungen gemerkt hat – nicht an eine ältere.
    func handWasRejected(rewindsSince since: TimeInterval?)
}

/// Handballenschutz eines geöffneten Dokuments.
final class HandGuard {
    /// Schlüssel der Einstellung „Handballenschutz“ (je Gerät).
    nonisolated static let key = "hand.protection"
    /// Zeit nach dem Abheben, in der ein Knopf noch zu der Berührung gehört, die ihn gedrückt hat.
    static let pressTime: TimeInterval = 0.3

    /// Regeln und ihr Zustand.
    private(set) var rules: TouchGuard
    /// Gewählte Stufe.
    let protection: PalmProtection
    /// `true`, wenn der Schutz gilt: auf dem iPad, solange der Finger nicht zeichnet.
    var isActive = false {
        didSet { rules.protection = isActive ? protection : .off }
    }
    /// Hält eine verworfene Berührung fest: Grund und Auflagefläche.
    var onReject: ((TouchRejection, Double) -> Void)?
    /// Hält eine Berührung fest, deren Auflagefläche gewachsen ist und die als Teil einer gewollten Geste weiter wirkt.
    var onSpare: ((Double) -> Void)?
    /// Zeichenflächen, die Rollen und Ziehen abbrechen.
    private var clients: [() -> HandGuardClient?] = []
    /// Letzte Fingerberührung des Fensters: Kennung, ob sie verworfen ist, und wann sie endete.
    private var lastPress: (id: Int, isRejected: Bool, endedAt: TimeInterval?)?
    /// Letzte Berührung des Stifts neben den Zeichenflächen: Kennung und wann sie endete.
    private var penPress: (id: Int, endedAt: TimeInterval?)?
    /// Liefert die Betriebszeit.
    private let uptime: () -> TimeInterval

    /// Stufe, die auf diesem Gerät gewählt ist.
    ///
    /// - Parameter defaults: Einstellungen des Geräts.
    /// - Returns: Stufe; „Normal“, solange nichts gewählt ist.
    nonisolated static func stored(in defaults: UserDefaults) -> PalmProtection {
        defaults.string(forKey: key).flatMap(PalmProtection.init(rawValue:)) ?? .normal
    }

    /// Legt den Schutz an; er gilt erst, wenn eine Zeichenfläche ihn einschaltet.
    ///
    /// - Parameters:
    ///   - defaults: Einstellungen des Geräts.
    ///   - uptime: liefert die Betriebszeit in Sekunden.
    init(defaults: UserDefaults = .standard, uptime: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        protection = Self.stored(in: defaults)
        rules = TouchGuard(protection: .off)
        self.uptime = uptime
    }

    /// Meldet eine Zeichenfläche an; sie wird nicht festgehalten.
    ///
    /// - Parameter client: Zeichenfläche.
    func add(_ client: HandGuardClient) {
        clients.removeAll { $0() == nil || $0() === client }
        clients.append { [weak client] in client }
    }

    // MARK: - Berührungen

    /// Eine Berührung setzt auf. Mehrere Beobachter dürfen dieselbe melden; es zählt die erste Meldung.
    ///
    /// - Parameter touch: Berührung.
    /// - Returns: `true`, wenn sie wirken darf.
    @discardableResult
    func began(_ touch: HandTouch) -> Bool {
        if touch.isPen {
            let arrival = rules.penBegan(touch.id, at: touch.time)
            for finger in arrival.rejected {
                report(.beforePen, radius: rules.radius(of: finger) ?? 0)
            }
            if !arrival.rejected.isEmpty || arrival.rewinds {
                tellClients(rewindsSince: arrival.since)
            }
            lastPress = nil
            penPress = touch.isOnInk ? nil : (touch.id, nil)
            return true
        }
        let isKnown = rules.began(of: touch.id) == touch.time
        let reason = rules.fingerBegan(touch.id, radius: touch.radius, at: touch.time, location: touch.location)
        if !isKnown {
            lastPress = (touch.id, reason != nil, nil)
            if let reason {
                report(reason, radius: touch.radius)
            }
        }
        return reason == nil
    }

    /// Eine Berührung bewegt sich oder ändert ihre Auflagefläche.
    ///
    /// - Parameter touch: Berührung.
    /// - Returns: `true`, solange sie wirken darf.
    @discardableResult
    func moved(_ touch: HandTouch) -> Bool {
        guard !touch.isPen else {
            return true
        }
        let wasSpared = rules.isSpared(touch.id)
        // Zurückgenommen wird, was seit dem Aufsetzen des frühesten liegenden Fingers geschah.
        let since = rules.earliestFingerBegan
        if let reason = rules.fingerMoved(touch.id, radius: touch.radius, location: touch.location) {
            report(reason, radius: touch.radius)
            if lastPress?.id == touch.id {
                lastPress?.isRejected = true
            }
            tellClients(rewindsSince: since)
        } else if !wasSpared, rules.isSpared(touch.id) {
            onSpare?(touch.radius)
        }
        return rules.rejection(of: touch.id) == nil
    }

    /// Eine Berührung hebt ab oder wird abgebrochen.
    ///
    /// - Parameter touch: Berührung.
    /// - Returns: `true`, wenn sie bis zuletzt wirken durfte.
    @discardableResult
    func ended(_ touch: HandTouch) -> Bool {
        if touch.isPen {
            rules.penEnded(touch.id, at: touch.time)
            if penPress?.id == touch.id {
                penPress?.endedAt = uptime()
            }
            return true
        }
        let isAccepted = rules.rejection(of: touch.id) == nil
        if lastPress?.id == touch.id {
            lastPress?.isRejected = !isAccepted
            lastPress?.endedAt = uptime()
        }
        rules.fingerEnded(touch.id)
        return isAccepted
    }

    /// Prüft, ob eine Berührung wirken darf, und vermerkt sie dabei.
    ///
    /// Eine Berührung, die schon liegt, behält ihre Entscheidung: Ihr Zeitpunkt ist inzwischen der der letzten
    /// Bewegung und taugt nicht mehr, sie von einer neuen Berührung mit derselben Kennung zu unterscheiden.
    ///
    /// - Parameter touch: Berührung des Systems.
    /// - Returns: `true` für den Stift und für Finger, die nicht verworfen sind.
    func accepts(_ touch: UITouch) -> Bool {
        let id = ObjectIdentifier(touch).hashValue
        if touch.phase != .began, touch.type != .pencil, rules.began(of: id) != nil {
            return rules.rejection(of: id) == nil
        }
        return began(HandTouch(touch))
    }

    /// Vergisst alle Berührungen: Seitenwechsel, Wechsel in den Hintergrund, Entfernen aus dem Fenster (SW-70).
    ///
    /// Dort kann das Ende einer Berührung ausbleiben; ein stehen gebliebener Finger oder Stift verwürfe sonst alles,
    /// was danach kommt.
    func reset() {
        rules.reset()
        lastPress = nil
        penPress = nil
    }

    /// Prüft, ob ein Knopf auslösen darf: nicht, wenn ihn eine verworfene Berührung gedrückt hat.
    ///
    /// Der Stift und die Bedienungshilfen lösen Knöpfe immer aus – der Stift auch dann, wenn sich beim Tippen die Hand
    /// auflegt (SW-90). Ein Stift, der auf einer Zeichenfläche schreibt, drückt keinen Knopf; dann gilt die Hand.
    ///
    /// - Returns: `true`, wenn der Knopf auslösen darf.
    func allowsPress() -> Bool {
        if let pen = penPress, pen.endedAt.map({ uptime() - $0 <= Self.pressTime }) ?? true {
            return true
        }
        guard let press = lastPress, press.isRejected else {
            return true
        }
        return press.endedAt.map { uptime() - $0 > Self.pressTime } ?? false
    }

    /// Führt die Aktion eines Knopfs aus, wenn ihn nicht die Hand gedrückt hat.
    ///
    /// - Parameter action: Aktion.
    func press(_ action: () -> Void) {
        if allowsPress() {
            action()
        }
    }

    /// Nennt allen Zeichenflächen, dass Fingerberührungen nichts mehr bewirken.
    ///
    /// - Parameter since: Aufsetzen der frühesten betroffenen Berührung, wenn das Bewirkte zurückzunehmen ist; sonst `nil`.
    private func tellClients(rewindsSince since: TimeInterval?) {
        for client in clients {
            client()?.handWasRejected(rewindsSince: since)
        }
    }

    /// Hält eine verworfene Berührung fest.
    ///
    /// - Parameters:
    ///   - reason: Grund.
    ///   - radius: Auflagefläche.
    private func report(_ reason: TouchRejection, radius: Double) {
        onReject?(reason, radius)
    }

    /// Schreibt verworfene Berührungen in das Abgleichprotokoll, solange es eingeschaltet ist.
    ///
    /// Seit 0.6.1 auch Berührungen, deren Auflagefläche in einer gewollten Geste gewachsen ist („belassen“): Daran
    /// lässt sich am echten Gerät ablesen, wie groß Daumen und Finger beim Zoomen und Blättern aufliegen.
    ///
    /// - Parameter log: Abgleichprotokoll oder `nil`.
    func record(in log: SyncLog?) {
        onReject = { reason, radius in
            guard let log, log.isEnabled else {
                return
            }
            log.record(SyncEvent(kind: "beruehrung", path: "", result: "verworfen", detail: "\(reason.rawValue), \(Int(radius.rounded())) pt"))
        }
        onSpare = { radius in
            guard let log, log.isEnabled else {
                return
            }
            log.record(SyncEvent(kind: "beruehrung", path: "", result: "belassen", detail: "Auflagefläche gewachsen, Geste läuft, \(Int(radius.rounded())) pt"))
        }
    }
}

/// Läuft am Fenster mit und meldet jede Berührung an den Handballenschutz.
final class HandObserver: UIGestureRecognizer {
    /// Empfänger der Berührungen.
    private weak var hand: HandGuard?

    /// Legt den Beobachter an.
    ///
    /// - Parameter hand: Handballenschutz.
    init(hand: HandGuard) {
        self.hand = hand
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    /// Hängt den Beobachter an ein Fenster und nimmt ihn vom bisherigen.
    ///
    /// - Parameter window: Fenster oder `nil`.
    func attach(to window: UIWindow?) {
        view?.removeGestureRecognizer(self)
        window?.addGestureRecognizer(self)
    }

    /// Berührungen setzen auf.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        touches.forEach { hand?.began(HandTouch($0)) }
    }

    /// Berührungen bewegen sich.
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        touches.forEach { hand?.moved(HandTouch($0)) }
    }

    /// Berührungen heben ab.
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        finish(touches, event)
    }

    /// Berührungen werden abgebrochen.
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        finish(touches, event)
    }

    /// Meldet das Ende und gibt die Berührungen frei, sobald keine mehr liegt.
    ///
    /// - Parameters:
    ///   - touches: beendete Berührungen.
    ///   - event: Ereignis.
    private func finish(_ touches: Set<UITouch>, _ event: UIEvent) {
        touches.forEach { hand?.ended(HandTouch($0)) }
        if event.allTouches?.allSatisfy({ $0.phase == .ended || $0.phase == .cancelled }) ?? true {
            state = .failed
        }
    }

    /// Der Beobachter hält keine andere Geste auf.
    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }

    /// Keine andere Geste beendet den Beobachter.
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }
}

/// Hängt den Handballenschutz an das Fenster einer Ansicht ohne eigene Zeichenfläche dafür (Üben in „Zeichnen lernen“).
struct HandWatcher: UIViewRepresentable {
    /// Handballenschutz.
    let hand: HandGuard
    /// `true`, wenn der Schutz gilt: Der Finger zeichnet nicht.
    let isActive: Bool

    /// Unsichtbare Ansicht, die ihren Beobachter an das Fenster hängt, in dem sie liegt.
    final class WatcherView: UIView {
        /// Beobachter der Berührungen am Fenster.
        var observer: HandObserver?

        /// Hängt den Beobachter an das neue Fenster und nimmt ihn vom bisherigen.
        override func didMoveToWindow() {
            super.didMoveToWindow()
            observer?.attach(to: window)
        }
    }

    /// Baut die Ansicht auf.
    func makeUIView(context: Context) -> WatcherView {
        let view = WatcherView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.observer = HandObserver(hand: hand)
        return view
    }

    /// Schaltet den Schutz ein oder aus.
    func updateUIView(_ view: WatcherView, context: Context) {
        hand.isActive = isActive
    }
}

/// Hält Rollen und Zoomen auf, solange eine Berührung nicht wirken darf.
///
/// Verarbeitung: Die Gesten der PencilKit-Fläche warten auf das Scheitern dieser Geste. Dürfen alle Berührungen
/// wirken, scheitert sie sofort. Sonst bleibt sie offen, bis alle abheben, und schlägt dann an – damit entfallen
/// Rollen und Zoomen für diese Berührungen ganz. Kommt zu einem Finger, der allein nach dem Abheben des Stifts
/// nichts bewirkt, ein zweiter, dürfen beide rollen und zoomen.
final class HandBlocker: UIGestureRecognizer {
    /// Entscheidung über die liegenden Berührungen.
    enum Verdict: Equatable {
        /// Noch offen: Rollen und Zoomen warten.
        case waiting
        /// Alle Berührungen dürfen wirken: Rollen und Zoomen sind frei.
        case released
        /// Die Berührungen waren die Hand: Rollen und Zoomen entfallen.
        case refused
    }

    /// Entscheidung über die liegenden Berührungen.
    private(set) var verdict = Verdict.waiting {
        didSet {
            switch verdict {
            case .waiting: break
            case .released: state = .failed
            case .refused: state = .ended
            }
        }
    }
    /// Handballenschutz.
    private weak var hand: HandGuard?
    /// Wird aufgerufen, wenn die erste Berührung aufsetzt: Die Fläche merkt sich, wo sie stand, und den Zeitpunkt der Berührung.
    var onFirstTouch: (TimeInterval) -> Void = { _ in }
    /// Berührungen, die gerade auf der Fläche liegen.
    private var active: Set<Int> = []

    /// Legt die Geste an.
    ///
    /// - Parameter hand: Handballenschutz.
    init(hand: HandGuard) {
        self.hand = hand
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
    }

    /// Lässt Rollen und Zoomen einer Fläche auf diese Geste warten.
    ///
    /// - Parameter scrollView: Zeichenfläche.
    func guardScrolling(of scrollView: UIScrollView) {
        scrollView.addGestureRecognizer(self)
        scrollView.panGestureRecognizer.require(toFail: self)
        scrollView.pinchGestureRecognizer?.require(toFail: self)
    }

    /// Finger setzen auf.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        begin(touches.map { HandTouch($0) })
    }

    /// Finger setzen auf: scheitert, wenn alle wirken dürfen.
    ///
    /// - Parameter touches: neue Berührungen.
    func begin(_ touches: [HandTouch]) {
        guard let hand else {
            verdict = .released
            return
        }
        if active.isEmpty, let first = touches.map(\.time).min() {
            onFirstTouch(first)
        }
        for touch in touches {
            active.insert(touch.id)
            hand.began(touch)
        }
        if active.allSatisfy({ hand.rules.rejection(of: $0) == nil }) {
            verdict = .released
        }
    }

    /// Finger heben ab.
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        end(touches.map { HandTouch($0) })
    }

    /// Finger werden abgebrochen.
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        end(touches.map { HandTouch($0) })
    }

    /// Finger heben ab: Liegt keiner mehr, schlägt die Geste an, und Rollen und Zoomen entfallen.
    ///
    /// - Parameter touches: beendete Berührungen.
    func end(_ touches: [HandTouch]) {
        active.subtract(touches.map(\.id))
        if active.isEmpty, verdict == .waiting {
            verdict = .refused
        }
    }

    /// Vergisst die Berührungen.
    override func reset() {
        super.reset()
        active = []
        verdict = .waiting
    }

    /// Nur die Gesten, die ausdrücklich warten, werden aufgehalten.
    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }

    /// Keine andere Geste beendet die Sperre.
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }
}
