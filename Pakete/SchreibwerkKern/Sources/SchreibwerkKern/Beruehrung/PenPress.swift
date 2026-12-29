//
//  PenPress.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-90)
//
//  Zweck: Regel, ob eine Berührung auf einem Stift der Stiftleiste ein
//  Tipp, ein Halten (Umordnen) oder ein Rollen der Reihe ist – mit allen
//  Schwellwerten an einer Stelle. Eine Stiftspitze rutscht beim Tippen
//  leicht; bis zu einer halben Knopfbreite bleibt das ein Tipp.
//
//  Abgrenzung: Geste und Wirkung → App (PenPressGesture, PenToolbar);
//  Plätze der Stifte beim Umordnen → App (PenRow).
//
//  Abhängigkeiten: Foundation, CoreGraphics.
//

import CoreGraphics
import Foundation

/// Verfolgt eine Berührung auf einem Stift der Leiste und entscheidet, was sie ist.
public struct PenPress: Equatable, Sendable {
    /// Was die Berührung bis jetzt ist.
    public enum Phase: Equatable, Sendable {
        /// Keine Berührung.
        case idle
        /// Die Berührung liegt; ein Tipp ist noch möglich.
        case pressed
        /// Der Stift wird gehalten und lässt sich verschieben.
        case held
        /// Die Berührung rollt die Reihe; beim Abheben geschieht nichts.
        case scrolled
    }

    /// Weg in Punkt, bis zu dem eine Berührung ein Tipp bleibt: eine halbe Knopfbreite.
    public static let tapTravel: Double = 20
    /// Weg in Punkt, bis zu dem ein ruhendes Halten den Stift anhebt.
    public static let holdTravel: Double = 10
    /// Sekunden, nach denen ein gehaltener Stift angehoben wird.
    public static let holdTime: TimeInterval = 0.35
    /// Weg in Punkt, bis zu dem ein angehobener Stift als nicht bewegt gilt: Er behält seinen Platz, und Loslassen wirkt wie ein Tipp.
    ///
    /// Derselbe Wert wie beim Tipp: Wer etwas länger drückt und dabei rutscht, will den Stift wählen, nicht umordnen.
    public static let stillTravel = tapTravel

    /// Was die Berührung bis jetzt ist.
    public private(set) var phase = Phase.idle
    /// Ort des Aufsetzens.
    private var start = CGPoint.zero
    /// Zeitpunkt des Aufsetzens.
    private var beganAt: TimeInterval = 0
    /// Weiteste Entfernung vom Ort des Aufsetzens; nach dem Anheben vom Ort des Anhebens.
    private var travel: Double = 0

    /// Legt die Regel ohne Berührung an.
    public init() {}

    /// `true`, sobald der angehobene Stift so weit bewegt wurde, dass er den Platz wechseln darf.
    public var isMoved: Bool {
        phase == .held && travel >= Self.stillTravel
    }

    /// Eine Berührung setzt auf.
    ///
    /// - Parameters:
    ///   - point: Ort in Punkt.
    ///   - time: Zeitpunkt in Sekunden.
    public mutating func began(at point: CGPoint, time: TimeInterval) {
        phase = .pressed
        start = point
        beganAt = time
        travel = 0
    }

    /// Die Berührung bewegt sich.
    ///
    /// - Parameter point: Ort in Punkt.
    public mutating func moved(to point: CGPoint) {
        guard phase != .idle else {
            return
        }
        travel = max(travel, Double(hypot(point.x - start.x, point.y - start.y)))
        if phase == .pressed, travel > Self.tapTravel {
            phase = .scrolled
        }
    }

    /// Prüft, ob die Haltezeit erreicht ist, und hebt den Stift dann an.
    ///
    /// Wer schon weiter als `holdTravel` gerutscht ist, hält nicht: Die Berührung bleibt ein möglicher Tipp.
    ///
    /// - Parameters:
    ///   - point: Ort der Berührung in Punkt.
    ///   - time: Zeitpunkt in Sekunden.
    /// - Returns: `true`, wenn der Stift gerade jetzt angehoben wurde.
    public mutating func hold(at point: CGPoint, time: TimeInterval) -> Bool {
        guard phase == .pressed, time - beganAt >= Self.holdTime - 0.001, travel <= Self.holdTravel else {
            return false
        }
        phase = .held
        start = point
        travel = 0
        return true
    }

    /// Die Berührung hebt ab.
    ///
    /// - Returns: `true`, wenn sie ein Tipp war: kurz oder lang ohne nennenswerten Weg, auch nach einem Halten ohne Bewegung.
    public mutating func ended() -> Bool {
        let isTap = phase == .pressed || (phase == .held && !isMoved)
        phase = .idle
        return isTap
    }

    /// Das System bricht die Berührung ab: Sie bewirkt nichts.
    public mutating func cancelled() {
        phase = .idle
    }
}
