//
//  PenPressGesture.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-90)
//
//  Zweck: Geste auf einem Stift der Stiftleiste. Sie bekommt jede Berührung
//  unmittelbar vom System – ohne die Verzögerung und die Zustände der
//  rollbaren Reihe – und lässt den Kern entscheiden (`PenPress`), ob sie
//  ein Tipp, ein Halten zum Umordnen oder ein Rollen ist.
//
//  - `PenPressRecognizer`: die Geste;
//  - `PenPressGesture`: bindet sie an eine Ansicht von SwiftUI.
//
//  Vorher leitete die Leiste den Tipp aus dem Verlauf einer Geste von
//  SwiftUI ab und verwarf ihn, sobald die Reihe eine Berührung meldete –
//  auch ohne zu rollen. Mit dem Apple Pencil ging der Tipp so oft verloren.
//
//  Abhängigkeiten: SwiftUI, UIKit, SchreibwerkKern.
//

import SchreibwerkKern
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Geste für Tipp, Halten und Verschieben auf einem Stift der Stiftleiste.
final class PenPressRecognizer: UIGestureRecognizer {
    /// Regel mit dem Stand der liegenden Berührung.
    private(set) var press = PenPress()
    /// Wird aufgerufen, wenn die Berührung als Tipp endet.
    var onTap: () -> Void = {}
    /// Berührung, die gerade verfolgt wird; jede weitere bleibt ohne Wirkung.
    private weak var touch: UITouch?
    /// Uhr der Haltezeit.
    private var holdTimer: Timer?

    /// Die Berührung setzt auf.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        for new in touches {
            guard press.phase == .idle else {
                ignore(new, for: event)
                continue
            }
            touch = new
            begin(at: new.location(in: nil), time: new.timestamp)
        }
    }

    /// Die Berührung bewegt sich.
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch, touches.contains(touch) {
            move(to: touch.location(in: nil))
        }
    }

    /// Die Berührung hebt ab.
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch, touches.contains(touch) {
            finish()
        }
    }

    /// Das System bricht die Berührung ab.
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        cancel()
    }

    /// Beginnt eine Berührung und wartet auf die Haltezeit.
    ///
    /// - Parameters:
    ///   - point: Ort im Fenster.
    ///   - time: Zeitpunkt (Betriebszeit in Sekunden).
    func begin(at point: CGPoint, time: TimeInterval) {
        press.began(at: point, time: time)
        holdTimer?.invalidate()
        let timer = Timer(timeInterval: PenPress.holdTime, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.holdTimeReached(at: self?.touch?.location(in: nil) ?? point, time: time + PenPress.holdTime)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        holdTimer = timer
    }

    /// Verfolgt die Bewegung; nach dem Anheben meldet die Geste jeden neuen Ort.
    ///
    /// - Parameter point: Ort im Fenster.
    func move(to point: CGPoint) {
        press.moved(to: point)
        switch press.phase {
        case .held:
            state = .changed
        case .scrolled:
            // Ab hier gehört die Berührung der rollbaren Reihe.
            stopTimer()
            state = .failed
        case .idle, .pressed:
            break
        }
    }

    /// Die Haltezeit ist erreicht: Der Stift wird angehoben, wenn die Berührung ruhte.
    ///
    /// - Parameters:
    ///   - point: Ort im Fenster.
    ///   - time: Zeitpunkt.
    func holdTimeReached(at point: CGPoint, time: TimeInterval) {
        if press.hold(at: point, time: time) {
            state = .began
        }
    }

    /// Beendet die Berührung und meldet einen Tipp.
    func finish() {
        stopTimer()
        let wasHeld = press.phase == .held
        let isTap = press.ended()
        state = wasHeld || isTap ? .ended : .failed
        if isTap {
            onTap()
        }
    }

    /// Bricht die Berührung ab, ohne dass etwas geschieht.
    func cancel() {
        stopTimer()
        let wasHeld = press.phase == .held
        press.cancelled()
        state = wasHeld ? .cancelled : .failed
    }

    /// Hält die Uhr der Haltezeit an.
    private func stopTimer() {
        holdTimer?.invalidate()
        holdTimer = nil
    }

    /// Bereitet die Geste auf die nächste Berührung vor.
    override func reset() {
        super.reset()
        stopTimer()
        touch = nil
        press.cancelled()
    }

    /// Die rollbare Reihe beendet die Geste nicht: Ob gerollt wird, entscheidet die Regel des Kerns.
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }
}

/// Bindet die Geste an einen Stift der Leiste.
struct PenPressGesture: UIGestureRecognizerRepresentable {
    /// Name des Koordinatenraums, in dem der Ort des Fingers gemeldet wird.
    let space: String
    /// Tipp auf den Stift.
    let tapped: () -> Void
    /// Der angehobene Stift folgt dem Finger: Lage in der Reihe, und ob er den Platz schon wechseln darf.
    let dragged: (CGFloat, Bool) -> Void
    /// Der angehobene Stift wird losgelassen.
    let dropped: () -> Void

    /// Legt die Geste an.
    func makeUIGestureRecognizer(context: Context) -> PenPressRecognizer {
        PenPressRecognizer()
    }

    /// Übergibt die aktuelle Wirkung des Tipps.
    func updateUIGestureRecognizer(_ recognizer: PenPressRecognizer, context: Context) {
        recognizer.onTap = tapped
    }

    /// Meldet Anheben, Bewegung und Loslassen.
    func handleUIGestureRecognizerAction(_ recognizer: PenPressRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            dragged(context.converter.location(in: .named(space)).x, recognizer.press.isMoved)
        default:
            dropped()
        }
    }
}
