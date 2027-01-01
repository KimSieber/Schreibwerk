//
//  TouchGuard.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.3, SW-62)
//
//  Geändert: 25.12.2026 (v0.6.1: zwei Finger gelten von Beginn an als Geste, ein einzelner Finger nach deutlichem Weg; eine Abweisung nimmt nur zurück, was zur Berührung gehört, SW-71, SW-70)
//
//  Geändert: 01.01.2027 (v0.7.1: Zwei Finger kurz nacheinander sind eine Geste, auch wenn sie flach aufliegen, SW-86)
//
//  Zweck: Regelwerk des Handballenschutzes – welche Fingerberührung etwas
//  bewirken darf, während mit dem Stift geschrieben wird:
//  - `PalmProtection`: die drei Stufen mit ihren Werten;
//  - `TouchGuard`: verfolgt Stift und Finger und verwirft Berührungen –
//    solange der Stift aufliegt und kurz danach, bei großer oder
//    wachsender Auflagefläche und wenn der Stift kurz nach der Hand
//    aufsetzt.
//  Verworfen bleibt eine Berührung, bis der Finger abhebt. Ausnahmen: Zwei
//  Finger, die beide erst nach dem Abheben des Stifts aufsetzen, dürfen
//  rollen und zoomen; ebenso zwei Finger, die kurz nacheinander aufsetzen,
//  auch wenn einer oder beide so groß aufliegen wie eine Hand.
//
//  Seit 0.6.1 (SW-70, SW-71): Eine gewollte Geste verwirft keine wachsende
//  Auflagefläche mehr – zwei zugelassene Finger (Zoomen, Rollen) und ein
//  einzelner Finger, der schon ein Stück gezogen hat (Rollen, Blättern).
//  Beim Zoomen und Ziehen liegen Daumen und Finger flacher auf als beim
//  Tippen; das Blatt sprang sonst auf den Stand vor der Geste zurück.
//  Eine Kennung, die das System neu vergibt, erbt keine alte Entscheidung;
//  `reset` leert den Zustand (Seitenwechsel, Hintergrund).
//
//  Seit 0.7.1 (SW-86): Gespreizte Finger setzen am Gerät mit 42 bis 73
//  Punkt Halbmesser auf – über der Schwelle für eine Hand. Setzen zwei
//  Finger innerhalb von `pairTime` auf und liegt sonst keiner, gelten
//  beide als gewollte Geste, gleich in welcher Reihenfolge und wie groß
//  sie aufliegen; der zuerst verworfene wird wieder zugelassen. Es bleibt:
//  Solange der Stift aufliegt und in der Sperrzeit nach seinem Abheben,
//  wirkt keine große Auflagefläche; ein einzelner großer Kontakt wirkt
//  nie; der Stift beendet auch diese Geste und nimmt sie zurück, wenn er
//  rasch folgt.
//
//  Abgrenzung: Gesten, Rollen und Zeichenfläche → App (`HandGuard`,
//  `HandBlocker`); Blättern mit dem Finger → `PageTurn`.
//
//  Abhängigkeiten: Foundation, CoreGraphics.
//

import CoreGraphics
import Foundation

/// Stufe des Handballenschutzes.
public enum PalmProtection: String, CaseIterable, Identifiable, Sendable {
    /// Vorgabe.
    case normal
    /// Längere Sperre, kleinere Auflagefläche.
    case strong
    /// Kein Schutz: Fingerberührungen wirken immer.
    case off

    /// Kennung für Listen.
    public var id: String {
        rawValue
    }

    /// Sekunden nach dem Abheben des Stifts, in denen Finger noch nicht wirken.
    public var lockTime: TimeInterval {
        switch self {
        case .normal: return 0.8
        case .strong: return 3
        case .off: return 0
        }
    }

    /// Auflagefläche (Halbmesser in Punkt), ab der eine Berührung als Hand gilt; `nil` = nie.
    public var palmRadius: Double? {
        switch self {
        case .normal: return 35
        case .strong: return 28
        case .off: return nil
        }
    }

    /// Sekunden, innerhalb derer der Stift einer Fingerberührung folgen muss, damit das Blatt zurückkehrt.
    public var rewindTime: TimeInterval {
        switch self {
        case .normal: return 0.3
        case .strong: return 0.6
        case .off: return 0
        }
    }
}

/// Grund, aus dem eine Fingerberührung nichts bewirkt.
public enum TouchRejection: String, Equatable, Sendable {
    /// Der Stift liegt auf.
    case writing = "Stift schreibt"
    /// Der Stift wurde gerade erst abgehoben.
    case lifted = "Stift gerade abgehoben"
    /// Die Auflagefläche ist so groß wie eine Hand.
    case palm = "große Auflagefläche"
    /// Die Auflagefläche ist nach dem Aufsetzen auf die Größe einer Hand gewachsen.
    case grown = "Auflagefläche gewachsen"
    /// Der Stift setzte nach dem Finger auf.
    case beforePen = "Hand vor dem Stift"
}

/// Verfolgt Stift und Finger und entscheidet, welche Fingerberührung etwas bewirken darf.
public struct TouchGuard: Equatable, Sendable {
    /// Eine liegende Fingerberührung.
    struct Finger: Equatable, Sendable {
        /// Zeitpunkt des Aufsetzens.
        let began: TimeInterval
        /// Größte bisherige Auflagefläche.
        var radius: Double
        /// Grund, aus dem sie nichts bewirkt, oder `nil`.
        var rejection: TouchRejection?
        /// Ort beim Aufsetzen oder `nil`, wenn er nicht bekannt ist.
        var start: CGPoint?
        /// Größte bisherige Entfernung vom Ort des Aufsetzens in Punkt.
        var travel: Double = 0
        /// `true`, sobald die Berührung zu einer gewollten Geste gehört: Wachsende Auflagefläche verwirft sie nicht mehr.
        var isDeliberate = false
        /// `true`, wenn die Auflagefläche während einer gewollten Geste auf die Größe einer Hand gewachsen ist.
        var isSpared = false
        /// `true`, wenn die Berührung so groß wie eine Hand aufsetzte und als einer von zwei Fingern trotzdem wirkt.
        var isAdmittedLarge = false
    }

    /// Folge des Aufsetzens des Stifts.
    public struct PenArrival: Equatable, Sendable {
        /// Fingerberührungen, die damit nichts mehr bewirken.
        public let rejected: [Int]
        /// `true`, wenn das Blatt an die Stelle zurückkehrt, an der es vor der letzten Fingerberührung stand.
        public let rewinds: Bool
        /// Zeitpunkt, zu dem die früheste der Berührungen aufsetzte, deren Wirkung zurückgenommen wird; `nil` ohne Rückkehr.
        public let since: TimeInterval?

        /// Legt die Folge an.
        ///
        /// - Parameters:
        ///   - rejected: verworfene Fingerberührungen.
        ///   - rewinds: `true`, wenn das Blatt zurückkehrt.
        ///   - since: Aufsetzen der frühesten betroffenen Berührung.
        public init(rejected: [Int], rewinds: Bool, since: TimeInterval? = nil) {
            self.rejected = rejected
            self.rewinds = rewinds
            self.since = since
        }
    }

    /// Weg in Punkt, ab dem ein einzelner Finger als gewollte Bewegung gilt (Rollen, Blättern).
    public static let deliberateTravel: Double = 20
    /// Weg in Punkt, ab dem zwei zugelassene Finger als begonnene Geste gelten, wenn sie nicht kurz nacheinander aufsetzten.
    public static let pairTravel: Double = 10
    /// Sekunden, innerhalb derer ein zweiter Finger dem ersten folgen muss, damit die beiden schon beim Aufsetzen als Geste gelten.
    public static let pairTime: TimeInterval = 0.5

    /// Stufe des Schutzes.
    public var protection: PalmProtection
    /// Liegende Stifte mit dem Zeitpunkt ihres Aufsetzens.
    private var pens: [Int: TimeInterval] = [:]
    /// Zeitpunkt, zu dem der letzte Stift abhob.
    private var liftedAt: TimeInterval?
    /// Liegende Finger.
    private var fingers: [Int: Finger] = [:]
    /// Zeitpunkt, zu dem zuletzt eine Fingerberührung aufsetzte, die wirken durfte.
    private var lastFingerBegan: TimeInterval?

    /// Legt den Schutz an.
    ///
    /// - Parameter protection: Stufe.
    public init(protection: PalmProtection = .normal) {
        self.protection = protection
    }

    /// `true`, solange ein Stift aufliegt.
    public var isPenDown: Bool {
        !pens.isEmpty
    }

    /// Prüft eine neue Fingerberührung, ohne sie zu vermerken.
    ///
    /// - Parameters:
    ///   - radius: Auflagefläche (Halbmesser in Punkt).
    ///   - time: Zeitpunkt.
    /// - Returns: Grund, aus dem sie nichts bewirkt, oder `nil`.
    public func rejection(radius: Double, at time: TimeInterval) -> TouchRejection? {
        guard protection != .off else {
            return nil
        }
        if isPenDown {
            return .writing
        }
        if let palmRadius = protection.palmRadius, radius >= palmRadius {
            return .palm
        }
        if let liftedAt, time - liftedAt < protection.lockTime {
            return .lifted
        }
        return nil
    }

    /// Der Stift setzt auf: Alle liegenden Finger gelten als Hand.
    ///
    /// Zurückgenommen wird, was eine Fingerberührung bewirkt hat, wenn der Stift ihr rasch folgt. Gezählt wird ab dem
    /// Aufsetzen des Fingers – wer erst in Ruhe rollt und dann schreibt, bekommt sein Blatt nicht zurückgesetzt.
    ///
    /// - Parameters:
    ///   - id: Kennung der Berührung.
    ///   - time: Zeitpunkt.
    /// - Returns: verworfene Finger und ob das Blatt zurückkehrt.
    public mutating func penBegan(_ id: Int, at time: TimeInterval) -> PenArrival {
        // Dieselbe Berührung, von einem zweiten Beobachter gemeldet.
        if pens[id] == time {
            return PenArrival(rejected: [], rewinds: false)
        }
        // Die Kennung gehörte einem Finger, dessen Abheben nie gemeldet wurde.
        fingers[id] = nil
        pens[id] = time
        guard protection != .off else {
            return PenArrival(rejected: [], rewinds: false)
        }
        let active = fingers.filter { $0.value.rejection == nil }
        for finger in active.keys {
            fingers[finger]?.rejection = .beforePen
        }
        let rewinds = lastFingerBegan.map { time - $0 <= protection.rewindTime } ?? false
        let since = rewinds ? (active.values.map(\.began) + [lastFingerBegan].compactMap { $0 }).min() : nil
        lastFingerBegan = nil
        return PenArrival(rejected: active.keys.sorted(), rewinds: rewinds, since: since)
    }

    /// Der Stift hebt ab oder seine Berührung wird abgebrochen.
    ///
    /// - Parameters:
    ///   - id: Kennung der Berührung.
    ///   - time: Zeitpunkt.
    public mutating func penEnded(_ id: Int, at time: TimeInterval) {
        if pens.removeValue(forKey: id) != nil {
            liftedAt = time
        }
    }

    /// Ein Finger setzt auf.
    ///
    /// Mehrere Beobachter melden dieselbe Berührung; ein zweiter Aufruf mit derselben Kennung und demselben Zeitpunkt
    /// ändert nichts. Dieselbe Kennung mit einem anderen Zeitpunkt ist eine neue Berührung: Das System vergibt
    /// Kennungen neu, und das Abheben der früheren wurde nie gemeldet. Sie erbt deren Entscheidung nicht (SW-70).
    ///
    /// Zwei zugelassene Finger, die kurz nacheinander aufsetzen, gelten als gewollte Geste (SW-71). Seit 0.7.1 gilt
    /// das auch, wenn einer oder beide so groß aufliegen wie eine Hand: Der zuerst verworfene Finger wird dann wieder
    /// zugelassen (SW-86, `pairPartner`).
    ///
    /// - Parameters:
    ///   - id: Kennung der Berührung.
    ///   - radius: Auflagefläche (Halbmesser in Punkt).
    ///   - time: Zeitpunkt des Aufsetzens.
    ///   - location: Ort des Aufsetzens oder `nil`, wenn er nicht bekannt ist.
    /// - Returns: Grund, aus dem die Berührung nichts bewirkt, oder `nil`.
    @discardableResult
    public mutating func fingerBegan(_ id: Int, radius: Double, at time: TimeInterval, location: CGPoint? = nil) -> TouchRejection? {
        if let known = fingers[id], known.began == time {
            return known.rejection
        }
        fingers[id] = nil
        // Die Kennung gehörte einem Stift, dessen Abheben nie gemeldet wurde.
        pens[id] = nil
        var reason = rejection(radius: radius, at: time)
        // Zwei Finger, die beide erst nach dem Abheben kamen, sind Absicht: Sie dürfen rollen und zoomen.
        let waiting = fingers.filter { $0.value.rejection == .lifted }.keys
        if reason == .lifted, waiting.count == 1, fingers.count == 1 {
            reason = nil
            waiting.forEach { fingers[$0]?.rejection = nil }
        }
        // Zwei Finger kurz nacheinander sind eine Geste, auch wenn sie flach aufliegen (SW-86).
        let partner = pairPartner(for: reason, at: time)
        if let partner {
            reason = nil
            fingers[partner]?.rejection = nil
        }
        let others = fingers.values.map(\.began).max()
        fingers[id] = Finger(began: time, radius: radius, rejection: reason, start: location)
        if reason == nil {
            lastFingerBegan = time
            if let others, time - others <= Self.pairTime {
                markGesture()
            }
        }
        if let partner, let palmRadius = protection.palmRadius {
            for member in [partner, id] where (fingers[member]?.radius ?? 0) >= palmRadius {
                fingers[member]?.isAdmittedLarge = true
            }
        }
        return reason
    }

    /// Prüft, ob ein Zeitpunkt in der Sperrzeit nach dem Abheben des Stifts liegt.
    ///
    /// - Parameter time: Zeitpunkt.
    /// - Returns: `true`, solange Finger nach dem Abheben noch nicht wirken.
    private func isLocked(at time: TimeInterval) -> Bool {
        liftedAt.map { time - $0 < protection.lockTime } ?? false
    }

    /// Sucht den einen liegenden Finger, mit dem eine neue Berührung trotz großer Auflagefläche eine Geste bildet (SW-86).
    ///
    /// Bedingungen: Der Stift liegt nicht auf; es liegt genau ein anderer Finger, und er setzte höchstens `pairTime`
    /// früher auf; beide setzten außerhalb der Sperrzeit nach dem Abheben des Stifts auf; keiner ist aus einem
    /// anderen Grund verworfen als wegen seiner Auflagefläche. Zwei Finger unter der Schwelle brauchen die Regel
    /// nicht – sie wirken ohnehin.
    ///
    /// - Parameters:
    ///   - reason: Grund, aus dem die neue Berührung für sich allein nichts bewirkte, oder `nil`.
    ///   - time: Zeitpunkt ihres Aufsetzens.
    /// - Returns: Kennung des liegenden Fingers oder `nil`, wenn die beiden keine solche Geste bilden.
    private func pairPartner(for reason: TouchRejection?, at time: TimeInterval) -> Int? {
        guard protection != .off, !isPenDown, fingers.count == 1, let other = fingers.first,
              time - other.value.began <= Self.pairTime, !isLocked(at: other.value.began), !isLocked(at: time) else {
            return nil
        }
        let isOwnSize = reason == nil || reason == .palm
        let isOtherSize = other.value.rejection == nil || other.value.rejection == .palm || other.value.rejection == .grown
        guard isOwnSize, isOtherSize, reason != nil || other.value.rejection != nil else {
            return nil
        }
        return other.key
    }

    /// Liegen mindestens zwei Finger und ist keiner verworfen, gehören alle zu einer gewollten Geste.
    private mutating func markGesture() {
        guard fingers.count >= 2, fingers.values.allSatisfy({ $0.rejection == nil }) else {
            return
        }
        for id in fingers.keys {
            fingers[id]?.isDeliberate = true
        }
    }

    /// Ein Finger bewegt sich, oder seine Auflagefläche ändert sich.
    ///
    /// Wächst die Auflagefläche auf die Größe einer Hand, wird die Berührung verworfen – außer sie gehört zu einer
    /// gewollten Geste: zwei zugelassene Finger, die kurz nacheinander aufsetzten oder sich schon bewegt haben, oder
    /// ein einzelner Finger, der schon `deliberateTravel` gezogen hat. Eine aufgelegte Hand wächst, bevor sie wandert.
    ///
    /// - Parameters:
    ///   - id: Kennung der Berührung.
    ///   - radius: Auflagefläche (Halbmesser in Punkt).
    ///   - location: Ort der Berührung oder `nil`, wenn er nicht bekannt ist.
    /// - Returns: Grund, wenn die Berührung gerade jetzt verworfen wird; sonst `nil`.
    public mutating func fingerMoved(_ id: Int, radius: Double, location: CGPoint? = nil) -> TouchRejection? {
        guard var finger = fingers[id] else {
            return nil
        }
        finger.radius = max(finger.radius, radius)
        if let start = finger.start, let location {
            finger.travel = max(finger.travel, Double(hypot(location.x - start.x, location.y - start.y)))
        }
        if finger.rejection == nil, finger.travel >= Self.deliberateTravel {
            finger.isDeliberate = true
        }
        fingers[id] = finger
        if finger.rejection == nil, !finger.isDeliberate, finger.travel >= Self.pairTravel {
            markGesture()
        }
        guard finger.rejection == nil || finger.rejection == .lifted, let palmRadius = protection.palmRadius, finger.radius >= palmRadius else {
            return nil
        }
        if finger.rejection == nil, fingers[id]?.isDeliberate == true {
            // Wer schon groß aufsetzte und als einer von zwei Fingern zugelassen ist, ist nicht „gewachsen“.
            fingers[id]?.isSpared = !finger.isAdmittedLarge
            return nil
        }
        fingers[id]?.rejection = .grown
        return .grown
    }

    /// Ein Finger hebt ab oder seine Berührung wird abgebrochen.
    ///
    /// - Parameter id: Kennung der Berührung.
    public mutating func fingerEnded(_ id: Int) {
        fingers[id] = nil
    }

    /// Größte bisherige Auflagefläche einer liegenden Berührung.
    ///
    /// - Parameter id: Kennung der Berührung.
    /// - Returns: Halbmesser in Punkt oder `nil`.
    public func radius(of id: Int) -> Double? {
        fingers[id]?.radius
    }

    /// Grund, aus dem eine liegende Fingerberührung nichts bewirkt.
    ///
    /// - Parameter id: Kennung der Berührung.
    /// - Returns: Grund oder `nil`, wenn sie wirken darf oder nicht bekannt ist.
    public func rejection(of id: Int) -> TouchRejection? {
        fingers[id]?.rejection
    }

    /// Zeitpunkt, zu dem eine liegende Fingerberührung aufsetzte.
    ///
    /// - Parameter id: Kennung der Berührung.
    /// - Returns: Zeitpunkt oder `nil`, wenn die Berührung nicht bekannt ist.
    public func began(of id: Int) -> TimeInterval? {
        fingers[id]?.began
    }

    /// Prüft, ob die Auflagefläche einer liegenden Berührung gewachsen ist, ohne dass sie verworfen wurde.
    ///
    /// - Parameter id: Kennung der Berührung.
    /// - Returns: `true`, wenn die Berührung als Teil einer gewollten Geste trotz großer Auflagefläche weiter wirkt.
    public func isSpared(_ id: Int) -> Bool {
        fingers[id]?.isSpared ?? false
    }

    /// Liegende Finger, die so groß wie eine Hand aufsetzten und als einer von zwei Fingern trotzdem wirken (SW-86).
    public var admittedLarge: [Int] {
        fingers.filter { $0.value.isAdmittedLarge && $0.value.rejection == nil }.keys.sorted()
    }

    /// Prüft, ob ein einzelner Kontakt mit großer Auflagefläche noch eine Geste werden kann, wenn ein zweiter Finger folgt.
    ///
    /// Gebraucht für das Protokoll: Solange das offen ist, steht nicht fest, ob die Berührung verworfen bleibt.
    ///
    /// - Parameters:
    ///   - id: Kennung der Berührung.
    ///   - time: Zeitpunkt, zu dem gefragt wird.
    /// - Returns: `true`, solange die Berührung allein liegt, nur wegen ihrer Auflagefläche verworfen ist, der Stift
    ///   nicht aufliegt und `pairTime` seit ihrem Aufsetzen nicht verstrichen ist.
    public func awaitsPartner(_ id: Int, at time: TimeInterval) -> Bool {
        guard protection != .off, !isPenDown, fingers.count == 1, let finger = fingers[id] else {
            return false
        }
        return (finger.rejection == .palm || finger.rejection == .grown) && time - finger.began <= Self.pairTime && !isLocked(at: finger.began)
    }

    /// Zeitpunkt, zu dem der früheste der liegenden Finger aufsetzte.
    public var earliestFingerBegan: TimeInterval? {
        fingers.values.map(\.began).min()
    }

    /// Vergisst alle Berührungen und Zeitpunkte; die Stufe bleibt.
    ///
    /// Gebraucht bei Seitenwechsel, Wechsel in den Hintergrund und Entfernen aus dem Fenster: Dort kann das Ende einer
    /// Berührung ausbleiben, und ein stehen gebliebener Finger oder Stift verwürfe sonst alles Folgende (SW-70).
    public mutating func reset() {
        self = TouchGuard(protection: protection)
    }

    /// `true`, wenn alle liegenden Finger noch wirken können: keiner ist verworfen.
    public var hasOnlyAccepted: Bool {
        !fingers.isEmpty && fingers.values.allSatisfy { $0.rejection == nil }
    }

    /// `true`, solange nur ein Finger liegt, der allein nichts bewirkt, mit einem zweiten zusammen aber wirken darf.
    public var isWaitingForSecondFinger: Bool {
        fingers.count == 1 && fingers.values.first?.rejection == .lifted
    }
}
