//
//  LockState.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.2)
//
//  Zweck: Regeln der optionalen App-Sperre, ohne Oberfläche und ohne
//  Zugriff auf Face ID oder Gerätecode: wann die App gesperrt ist und wann
//  ihr Inhalt abgedeckt werden muss.
//
//  - Bei eingeschalteter Sperre ist die App nach dem Start gesperrt.
//  - Nach einem Aufenthalt im Hintergrund wird gesperrt, wenn er
//    mindestens so lang war wie die gewählte Verzögerung.
//  - Der Inhalt wird abgedeckt, solange die App gesperrt oder nicht im
//    Vordergrund ist (App-Umschalter) – nur bei eingeschalteter Sperre.
//
//  Abgrenzung: Das Entsperren selbst (LocalAuthentication) und das
//  Speichern der Einstellung liegen in der App.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Verzögerung, nach der die App im Hintergrund gesperrt wird.
public enum LockDelay: String, CaseIterable, Codable, Identifiable, Sendable {
    /// Sofort beim Verlassen der App.
    case immediately
    /// Nach einer Minute im Hintergrund.
    case oneMinute
    /// Nach fünf Minuten im Hintergrund.
    case fiveMinutes

    /// Kennung für Listen.
    public var id: String { rawValue }

    /// Dauer in Sekunden, die die App im Hintergrund bleiben darf, ohne gesperrt zu werden.
    public var seconds: TimeInterval {
        switch self {
        case .immediately: return 0
        case .oneMinute: return 60
        case .fiveMinutes: return 300
        }
    }
}

/// Zustand der App-Sperre.
public struct LockState: Equatable, Sendable {
    /// `true`, wenn die Sperre eingeschaltet ist.
    public private(set) var isEnabled: Bool
    /// Gewählte Verzögerung.
    public var delay: LockDelay
    /// `true`, solange die App gesperrt ist.
    public private(set) var isLocked: Bool

    /// Legt den Zustand beim Start der App an.
    ///
    /// - Parameters:
    ///   - isEnabled: `true`, wenn die Sperre eingeschaltet ist; die App ist dann sofort gesperrt.
    ///   - delay: gewählte Verzögerung.
    public init(isEnabled: Bool = false, delay: LockDelay = .immediately) {
        self.isEnabled = isEnabled
        self.delay = delay
        isLocked = isEnabled
    }

    /// Schaltet die Sperre ein oder aus.
    ///
    /// Einschalten sperrt nicht sofort – der Nutzer hat sich dabei gerade
    /// ausgewiesen. Ausschalten hebt eine bestehende Sperre auf.
    ///
    /// - Parameter enabled: `true` zum Einschalten.
    public mutating func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        if !enabled {
            isLocked = false
        }
    }

    /// Vermerkt die Rückkehr aus dem Hintergrund und sperrt, wenn die Verzögerung abgelaufen ist.
    ///
    /// - Parameter seconds: Dauer des Aufenthalts im Hintergrund. Eine negative Dauer
    ///   (verstellte Uhr) sperrt immer.
    public mutating func returned(afterBackground seconds: TimeInterval) {
        guard isEnabled else {
            return
        }
        if seconds < 0 || seconds >= delay.seconds {
            isLocked = true
        }
    }

    /// Hebt die Sperre nach erfolgreichem Entsperren auf.
    public mutating func unlocked() {
        isLocked = false
    }

    /// Stellt fest, ob der Inhalt der App abgedeckt werden muss.
    ///
    /// - Parameter isActive: `true`, wenn die App im Vordergrund und bedienbar ist.
    /// - Returns: `true` bei eingeschalteter Sperre, solange die App gesperrt oder nicht im Vordergrund ist.
    public func needsCover(isActive: Bool) -> Bool {
        isEnabled && (isLocked || !isActive)
    }
}
