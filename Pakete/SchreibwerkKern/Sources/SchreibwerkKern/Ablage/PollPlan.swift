//
//  PollPlan.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.5, SW-65)
//
//  Zweck: Wie oft die App in Abständen nachsieht, ob ein anderes Gerät
//  etwas geändert hat, und wie lange ein eigener Stand höchstens
//  ungespeichert bleibt. Geändert wird nur, wie oft gefragt wird – die
//  Stufe des Auffrischens bleibt die höchste.
//  - `PollPlan`: Abstände je Zustand;
//  - `SaveDelay`: kurze Pause nach der letzten Änderung, aber nie länger
//    als die Höchstzeit seit der ersten ungespeicherten.
//
//  Abgrenzung: Uhr und Auslöser → App (`PollClock`, die Modelle).
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Abstände, in denen nach Änderungen anderer Geräte gesehen wird.
public enum PollPlan {
    /// Was geprüft wird.
    public enum Target: Sendable {
        /// Ein geöffnetes Dokument: Notiz, Whiteboard, Mindmap.
        case document
        /// Die Bibliothek.
        case library
    }

    /// So lange nach einer fremden Änderung wird rasch nachgesehen, in Sekunden.
    public static let activeTime: TimeInterval = 120

    /// Abstand bis zur nächsten Prüfung.
    ///
    /// - Parameters:
    ///   - target: was geprüft wird.
    ///   - sinceForeignChange: Sekunden seit der letzten fremden Änderung; `nil`, wenn noch keine ankam.
    ///   - isLowPower: Das Gerät läuft im Stromsparmodus; dann gilt immer der längste Abstand.
    /// - Returns: Abstand in Sekunden.
    public static func interval(for target: Target, sinceForeignChange: TimeInterval?, isLowPower: Bool) -> TimeInterval {
        let isActive = sinceForeignChange.map { $0 < activeTime } ?? false
        switch target {
        case .document: return isLowPower ? 30 : isActive ? 3 : 15
        case .library: return isLowPower ? 60 : isActive ? 10 : 30
        }
    }

    /// Höchstalter der Unterordner, die gerade nicht gezeigt werden (übrige Seiten, Kacheln, Dokumente); sie kommen reihum an die Reihe.
    ///
    /// - Parameters:
    ///   - sinceForeignChange: Sekunden seit der letzten fremden Änderung; `nil`, wenn noch keine ankam.
    ///   - isLowPower: Das Gerät läuft im Stromsparmodus.
    /// - Returns: Höchstalter in Sekunden.
    public static func restAge(sinceForeignChange: TimeInterval?, isLowPower: Bool) -> TimeInterval {
        let isActive = sinceForeignChange.map { $0 < activeTime } ?? false
        return isLowPower ? 120 : isActive ? 30 : 90
    }
}

/// Zeitpunkt des nächsten Speicherns: nach einer kurzen Pause, spätestens nach der Höchstzeit.
public struct SaveDelay: Equatable, Sendable {
    /// Pause nach der letzten Änderung in Sekunden.
    public static let pause: TimeInterval = 0.9
    /// Längste Zeit, die eine Änderung ungespeichert bleibt, auch wenn ohne Pause geschrieben wird, in Sekunden.
    public static let limit: TimeInterval = 15
    /// Kürzeste Wartezeit; sonst jagte ein Versuch, der gerade nicht schreiben kann, den nächsten.
    public static let least: TimeInterval = 0.25

    /// Zeitpunkt der ersten ungespeicherten Änderung oder `nil`.
    private var firstChange: TimeInterval?

    /// Beginnt ohne ungespeicherte Änderung.
    public init() {}

    /// Vermerkt eine Änderung und nennt die Wartezeit bis zum Speichern.
    ///
    /// - Parameter now: Zeitpunkt einer durchlaufenden Uhr in Sekunden.
    /// - Returns: Wartezeit in Sekunden.
    public mutating func noteChange(at now: TimeInterval) -> TimeInterval {
        let first = firstChange ?? now
        firstChange = first
        return min(Self.pause, max(first + Self.limit - now, Self.least))
    }

    /// Vermerkt, dass gespeichert ist.
    public mutating func noteSaved() {
        firstChange = nil
    }
}
