//
//  PenPressGestureTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-90)
//
//  Zweck: Tests zur Geste auf einem Stift der Stiftleiste: Tipp mit
//  rutschender Spitze, Halten, Rollen, Abbruch und weitere Berührungen.
//  Die Regel selbst prüft der Kern (PenPressTests).
//
//  Abhängigkeiten: Testing, UIKit, SchreibwerkKern, Schreibwerk.
//

import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

@Suite("Geste auf einem Stift der Leiste", .serialized)
struct PenPressGestureTests {
    /// Legt eine Geste an einer Ansicht an und zählt ihre Tipps.
    ///
    /// - Returns: Geste, Ansicht und Zähler.
    private func makeGesture() -> (gesture: PenPressRecognizer, view: UIView, taps: TapCounter) {
        let gesture = PenPressRecognizer(), view = UIView(), taps = TapCounter()
        gesture.onTap = { taps.count += 1 }
        view.addGestureRecognizer(gesture)
        return (gesture, view, taps)
    }

    /// Zählt Tipps.
    private final class TapCounter {
        /// Zahl der Tipps.
        var count = 0
    }

    @Test("SW-90: Zehn Tipps mit rutschender Spitze zählen zehnmal; ein Zug rollt und zählt nicht")
    func taps() {
        let (gesture, view, taps) = makeGesture()
        for round in 0..<10 {
            gesture.begin(at: CGPoint(x: 50, y: 20), time: Double(round))
            gesture.move(to: CGPoint(x: 50 + 2 * CGFloat(round), y: 22))
            gesture.finish()
            gesture.reset()
        }
        #expect(taps.count == 10)
        gesture.begin(at: CGPoint(x: 50, y: 20), time: 20)
        gesture.move(to: CGPoint(x: 90, y: 20))
        #expect(gesture.press.phase == .scrolled)
        gesture.finish()
        gesture.reset()
        #expect(taps.count == 10)
        #expect(!gesture.canBePrevented(by: UIPanGestureRecognizer()), "die rollbare Reihe beendet den Tipp nicht")
        withExtendedLifetime(view) {}
    }

    @Test("SW-29: Nach der Haltezeit ist der Stift angehoben; verschoben ist es kein Tipp, still gehalten schon")
    func holding() async throws {
        let (gesture, view, taps) = makeGesture()
        gesture.begin(at: CGPoint(x: 50, y: 20), time: 1)
        for _ in 0..<60 where gesture.press.phase != .held {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(gesture.press.phase == .held)
        gesture.move(to: CGPoint(x: 120, y: 20))
        gesture.finish()
        gesture.reset()
        #expect(taps.count == 0)
        gesture.begin(at: CGPoint(x: 50, y: 20), time: 3)
        gesture.holdTimeReached(at: CGPoint(x: 50, y: 20), time: 3.4)
        gesture.finish()
        gesture.reset()
        #expect(taps.count == 1)
        gesture.begin(at: CGPoint(x: 50, y: 20), time: 5)
        gesture.holdTimeReached(at: CGPoint(x: 50, y: 20), time: 5.4)
        gesture.cancel()
        #expect(taps.count == 1 && gesture.press.phase == .idle)
        withExtendedLifetime(view) {}
    }

    @Test("Berührungen des Systems: Die erste zählt, eine zweite bleibt ohne Wirkung, ein Abbruch auch")
    func systemTouches() {
        let (gesture, view, taps) = makeGesture()
        let first = UITouch(), second = UITouch(), event = UIEvent()
        gesture.touchesBegan([first], with: event)
        #expect(gesture.press.phase == .pressed)
        gesture.touchesBegan([second], with: event)
        gesture.touchesMoved([second], with: event)
        gesture.touchesEnded([second], with: event)
        #expect(taps.count == 0 && gesture.press.phase == .pressed)
        gesture.touchesMoved([first], with: event)
        gesture.touchesEnded([first], with: event)
        #expect(taps.count == 1)
        gesture.reset()
        gesture.touchesBegan([first], with: event)
        gesture.touchesCancelled([first], with: event)
        #expect(taps.count == 1 && gesture.press.phase == .idle)
        withExtendedLifetime(view) {}
    }
}
