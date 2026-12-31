//
//  SaveDelay.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.5, SW-65)
//  Geändert: 29.12.2026 (v0.7: Die Abstände der Abfrage sind entfallen, SW-83)
//
//  Zweck: Wie lange ein eigener Stand höchstens ungespeichert bleibt:
//  kurze Pause nach der letzten Änderung, aber nie länger als die
//  Höchstzeit seit der ersten ungespeicherten.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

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
