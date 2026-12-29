//
//  PenPressTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-90)
//
//  Zweck: Tests zur Regel „Tipp, Halten oder Rollen“ auf einem Stift der
//  Stiftleiste, auch mit einer Spitze, die beim Tippen rutscht.
//
//  Abhängigkeiten: Testing, SchreibwerkKern.
//

import CoreGraphics
import SchreibwerkKern
import Testing

@Suite("Tipp, Halten oder Rollen")
struct PenPressTests {
    /// Setzt auf und bewegt die Berührung waagerecht.
    ///
    /// - Parameter distances: Wege vom Aufsetzen in Punkt, nacheinander.
    /// - Returns: Regel mit liegender Berührung.
    private func pressed(moving distances: CGFloat...) -> PenPress {
        var press = PenPress()
        press.began(at: CGPoint(x: 100, y: 20), time: 5)
        for distance in distances {
            press.moved(to: CGPoint(x: 100 + distance, y: 20))
        }
        return press
    }

    @Test("SW-90: Ein Tipp bleibt ein Tipp, auch wenn die Spitze einige Punkt rutscht", arguments: [0, 3, 8, 12, 20] as [CGFloat])
    func slippingTap(distance: CGFloat) {
        var press = pressed(moving: distance)
        #expect(press.phase == .pressed)
        let isTap = press.ended()
        #expect(isTap)
        #expect(press.phase == .idle)
    }

    @Test("SW-90: Auch ein langsamer Tipp mit rutschender Spitze zählt; er hebt den Stift nicht an")
    func slowSlippingTap() {
        var press = pressed(moving: 12, 9)
        let isHeld = press.hold(at: CGPoint(x: 109, y: 20), time: 5.6)
        #expect(!isHeld)
        let isTap = press.ended()
        #expect(isTap)
    }

    @Test("Ein Zug über eine halbe Knopfbreite rollt die Reihe und ist auch nach der Rückkehr kein Tipp")
    func scrolling() {
        var press = pressed(moving: 21, 2)
        #expect(press.phase == .scrolled)
        let isHeld = press.hold(at: CGPoint(x: 102, y: 20), time: 6)
        #expect(!isHeld)
        let isTap = press.ended()
        #expect(!isTap)
    }

    @Test("SW-29: Halten hebt den Stift nach der Haltezeit an; verschoben ist es kein Tipp, ohne Bewegung schon")
    func holding() {
        var press = pressed(moving: 6)
        let isEarly = press.hold(at: CGPoint(x: 106, y: 20), time: 5.3)
        #expect(!isEarly)
        let isHeld = press.hold(at: CGPoint(x: 106, y: 20), time: 5.35)
        #expect(isHeld && press.phase == .held)
        let isHeldAgain = press.hold(at: CGPoint(x: 106, y: 20), time: 5.5)
        #expect(!isHeldAgain, "angehoben wird einmal")
        var moved = press
        press.moved(to: CGPoint(x: 121, y: 20))
        #expect(!press.isMoved, "15 Punkt nach dem Anheben tauschen keinen Platz")
        let isTap = press.ended()
        #expect(isTap, "SW-90: länger gedrückt und dabei gerutscht ist ein Tipp")
        moved.moved(to: CGPoint(x: 150, y: 20))
        #expect(moved.phase == .held && moved.isMoved, "nach dem Anheben rollt die Reihe nicht mehr, der Stift darf wandern")
        moved.moved(to: CGPoint(x: 107, y: 20))
        let isTapAfterMove = moved.ended()
        #expect(!isTapAfterMove)
    }

    @Test("Ohne Berührung und nach einem Abbruch geschieht nichts")
    func cancelling() {
        var press = PenPress()
        press.moved(to: CGPoint(x: 50, y: 0))
        let isTapWithoutTouch = press.ended()
        #expect(press.phase == .idle && !isTapWithoutTouch)
        press = pressed(moving: 1)
        press.cancelled()
        let isTap = press.ended()
        #expect(!isTap)
    }
}
