//
//  TouchGuard.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.3, SW-62)
//
//  Zweck: Regelwerk des Handballenschutzes – welche Fingerberührung etwas
//  bewirken darf, während mit dem Stift geschrieben wird:
//  - `PalmProtection`: die drei Stufen mit ihren Werten;
//  - `TouchGuard`: verfolgt Stift und Finger und verwirft Berührungen –
//    solange der Stift aufliegt und kurz danach, bei großer oder
//    wachsender Auflagefläche und wenn der Stift kurz nach der Hand
//    aufsetzt.
//  Verworfen bleibt eine Berührung, bis der Finger abhebt. Ausnahme: Zwei
//  Finger, die beide erst nach dem Abheben des Stifts aufsetzen, dürfen
//  rollen und zoomen.
//
//  Abgrenzung: Gesten, Rollen und Zeichenfläche → App (`HandGuard`,
//  `HandBlocker`); Blättern mit dem Finger → `PageTurn`.
//
//  Abhängigkeiten: Foundation.
//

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
    }

    /// Folge des Aufsetzens des Stifts.
    public struct PenArrival: Equatable, Sendable {
        /// Fingerberührungen, die damit nichts mehr bewirken.
        public let rejected: [Int]
        /// `true`, wenn das Blatt an die Stelle zurückkehrt, an der es vor der letzten Fingerberührung stand.
        public let rewinds: Bool
    }

    /// Stufe des Schutzes.
    public var protection: PalmProtection
    /// Liegende Stifte.
    private var pens: Set<Int> = []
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
        guard pens.insert(id).inserted, protection != .off else {
            return PenArrival(rejected: [], rewinds: false)
        }
        let active = fingers.filter { $0.value.rejection == nil }.keys.sorted()
        for finger in active {
            fingers[finger]?.rejection = .beforePen
        }
        let rewinds = lastFingerBegan.map { time - $0 <= protection.rewindTime } ?? false
        lastFingerBegan = nil
        return PenArrival(rejected: active, rewinds: rewinds)
    }

    /// Der Stift hebt ab oder seine Berührung wird abgebrochen.
    ///
    /// - Parameters:
    ///   - id: Kennung der Berührung.
    ///   - time: Zeitpunkt.
    public mutating func penEnded(_ id: Int, at time: TimeInterval) {
        if pens.remove(id) != nil {
            liftedAt = time
        }
    }

    /// Ein Finger setzt auf.
    ///
    /// - Parameters:
    ///   - id: Kennung der Berührung; ein zweiter Aufruf mit derselben Kennung ändert nichts.
    ///   - radius: Auflagefläche (Halbmesser in Punkt).
    ///   - time: Zeitpunkt.
    /// - Returns: Grund, aus dem die Berührung nichts bewirkt, oder `nil`.
    @discardableResult
    public mutating func fingerBegan(_ id: Int, radius: Double, at time: TimeInterval) -> TouchRejection? {
        if let known = fingers[id] {
            return known.rejection
        }
        var reason = rejection(radius: radius, at: time)
        // Zwei Finger, die beide erst nach dem Abheben kamen, sind Absicht: Sie dürfen rollen und zoomen.
        let waiting = fingers.filter { $0.value.rejection == .lifted }.keys
        if reason == .lifted, waiting.count == 1, fingers.count == 1 {
            reason = nil
            waiting.forEach { fingers[$0]?.rejection = nil }
        }
        fingers[id] = Finger(began: time, radius: radius, rejection: reason)
        if reason == nil {
            lastFingerBegan = time
        }
        return reason
    }

    /// Die Auflagefläche eines Fingers ändert sich.
    ///
    /// - Parameters:
    ///   - id: Kennung der Berührung.
    ///   - radius: Auflagefläche (Halbmesser in Punkt).
    /// - Returns: Grund, wenn die Berührung gerade jetzt verworfen wird; sonst `nil`.
    public mutating func fingerMoved(_ id: Int, radius: Double) -> TouchRejection? {
        guard var finger = fingers[id] else {
            return nil
        }
        finger.radius = max(finger.radius, radius)
        defer { fingers[id] = finger }
        guard finger.rejection == nil || finger.rejection == .lifted, let palmRadius = protection.palmRadius, finger.radius >= palmRadius else {
            return nil
        }
        finger.rejection = .grown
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

    /// `true`, wenn alle liegenden Finger noch wirken können: keiner ist verworfen.
    public var hasOnlyAccepted: Bool {
        !fingers.isEmpty && fingers.values.allSatisfy { $0.rejection == nil }
    }

    /// `true`, solange nur ein Finger liegt, der allein nichts bewirkt, mit einem zweiten zusammen aber wirken darf.
    public var isWaitingForSecondFinger: Bool {
        fingers.count == 1 && fingers.values.first?.rejection == .lifted
    }
}
