//
//  StrokeTracker.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-89)
//
//  Zweck: Verfolgt eine Berührung auf einer Zeichenfläche und erkennt
//  daran, was sie neben dem Strich noch ist: ruhig gehaltener Stift am
//  Strichende, Form am Stift, langer Druck, Tipp. Eine Stelle für
//  Notizblatt, Whiteboard und Mindmap, Schreibstreifen der Lupe und
//  Notizzettel; vorher stand dasselbe viermal da.
//
//  Abgrenzung: Woher die Berührungen kommen → TouchObserver; ob an einer
//  Stelle ein langer Druck möglich ist und was er bewirkt → die Fläche;
//  Umwandeln in eine Form → ShapeHoldController.
//
//  Abhängigkeiten: PencilKit, UIKit, SchreibwerkKern (HoldTracker),
//  ShapeHold, StrokeCancel.
//

import PencilKit
import SchreibwerkKern
import UIKit

/// Verfolgt eine Berührung auf einer Zeichenfläche.
final class StrokeTracker {
    /// Längste Dauer einer Berührung, die als Tipp gilt.
    static let tapDuration: TimeInterval = 0.35
    /// Größte Bewegung einer Berührung, die als Tipp gilt.
    static let tapDistance: CGFloat = 10
    /// Dauer eines langen Drucks.
    static let longPressDuration: TimeInterval = 0.5
    /// Größte Bewegung während eines langen Drucks.
    static let longPressTolerance: CGFloat = 6

    /// Wandelt den laufenden Strich beim Ruhen des Stifts in eine Form um und führt sie am Stift (SW-44).
    let shapeHold = ShapeHoldController()
    /// Prüft, ob an einem Ort der Fläche ein langer Druck möglich ist.
    var canLongPress: (CGPoint) -> Bool = { _ in false }
    /// Meldet einen langen Druck, nachdem der begonnene Strich verworfen ist.
    var onLongPress: (CGPoint) -> Void = { _ in }
    /// Meldet einen Tipp.
    var onTap: (CGPoint) -> Void = { _ in }
    /// Meldet, dass eine zweite Berührung aufsetzt: Zwei Finger verschieben die Fläche.
    var onSecondTouch: () -> Void = {}
    /// `true`, wenn eine Form am Stift bleibt, während die Hand verworfen wird (Schreibstreifen, Notizzettel).
    var keepsShapeUnderHand = false

    /// `true`, wenn die letzte Berührung mit ruhig gehaltenem Stift endete.
    var endedWithHold = false
    /// `true`, wenn die laufende Berührung ein langer Druck war.
    private(set) var didLongPress = false
    /// `true`, solange eine Berührung auf der Fläche liegt.
    private(set) var hasActiveTouch = false

    /// PencilKit-Fläche, deren Strich ein langer Druck verwirft.
    private weak var canvas: PKCanvasView?
    /// Erkennung des ruhig gehaltenen Stifts.
    private var holdTracker = HoldTracker()
    /// Beginn der laufenden Berührung.
    private var start: (point: CGPoint, time: TimeInterval)?
    /// Weiteste Bewegung der laufenden Berührung.
    private var travel: CGFloat = 0
    /// Uhr des langen Drucks.
    private var longPressTimer: Timer?
    /// `true`, solange auf einen langen Druck gewartet wird.
    private var isLongPressPending = false

    /// Verbindet die Verfolgung mit einer PencilKit-Fläche.
    ///
    /// - Parameter canvas: Fläche.
    func attach(to canvas: PKCanvasView) {
        self.canvas = canvas
        shapeHold.attach(to: canvas)
    }

    /// Verfolgt einen Abschnitt einer Berührung.
    ///
    /// - Parameters:
    ///   - phase: Abschnitt der Berührung.
    ///   - point: Ort in der Fläche.
    ///   - time: Zeitpunkt in Sekunden.
    ///   - touchCount: Anzahl der Berührungen, die nach diesem Abschnitt auf der Fläche liegen; `nil` steht für eine einzelne.
    func track(_ phase: TouchObserver.Phase, at point: CGPoint, time: TimeInterval, touchCount: Int? = nil) {
        let touchCount = touchCount ?? (phase == .ended ? 0 : 1)
        switch phase {
        case .began: began(at: point, time: time, touchCount: touchCount)
        case .moved: moved(to: point, time: time, touchCount: touchCount)
        case .ended: ended(at: point, time: time, touchCount: touchCount)
        case .discarded:
            // Die Hand, nicht der Finger: kein Tipp, kein langer Druck, keine Form.
            cancelLongPress()
            if !keepsShapeUnderHand {
                shapeHold.interrupt()
            }
            _ = holdTracker.ended(time: time)
            endedWithHold = false
            hasActiveTouch = false
            start = nil
        }
    }

    /// Eine Berührung setzt auf.
    ///
    /// - Parameters:
    ///   - point: Ort in der Fläche.
    ///   - time: Zeitpunkt.
    ///   - touchCount: Anzahl der liegenden Berührungen.
    private func began(at point: CGPoint, time: TimeInterval, touchCount: Int) {
        hasActiveTouch = true
        endedWithHold = false
        holdTracker.began(at: point, time: time)
        cancelLongPress()
        didLongPress = false
        guard touchCount <= 1 else {
            start = nil
            // Eine begonnene Auswahllinie endet, eine Form am Stift steht fest.
            onSecondTouch()
            shapeHold.interrupt()
            return
        }
        shapeHold.began(at: point, time: time)
        start = (point, time)
        travel = 0
        if canLongPress(point) {
            isLongPressPending = true
            startLongPressTimer()
        }
    }

    /// Eine Berührung bewegt sich.
    ///
    /// - Parameters:
    ///   - point: Ort in der Fläche.
    ///   - time: Zeitpunkt.
    ///   - touchCount: Anzahl der liegenden Berührungen.
    private func moved(to point: CGPoint, time: TimeInterval, touchCount: Int) {
        holdTracker.moved(to: point, time: time)
        if touchCount > 1 {
            shapeHold.interrupt()
        } else {
            shapeHold.moved(to: point, time: time)
        }
        if let start {
            travel = max(travel, hypot(point.x - start.point.x, point.y - start.point.y))
        }
        if travel > Self.longPressTolerance || touchCount > 1 {
            cancelLongPress()
        }
    }

    /// Eine Berührung hebt ab.
    ///
    /// - Parameters:
    ///   - point: Ort in der Fläche.
    ///   - time: Zeitpunkt.
    ///   - touchCount: Anzahl der noch liegenden Berührungen.
    private func ended(at point: CGPoint, time: TimeInterval, touchCount: Int) {
        cancelLongPress()
        hasActiveTouch = touchCount > 0
        defer { start = nil }
        let held = holdTracker.ended(time: time)
        if shapeHold.ended(time: time) {
            // Die Form ist schon umgewandelt und übergeben: kein zweites Erkennen, kein Tipp.
            endedWithHold = false
            return
        }
        endedWithHold = held && !didLongPress
        if let start, !didLongPress, time - start.time <= Self.tapDuration,
           max(travel, hypot(point.x - start.point.x, point.y - start.point.y)) <= Self.tapDistance {
            onTap(point)
        }
    }

    /// Liest, ob der letzte Strich mit ruhig gehaltenem Stift endete, und vergisst es dabei.
    ///
    /// - Returns: `true` nach einem Strich mit ruhigem Ende.
    func takeHold() -> Bool {
        defer { endedWithHold = false }
        return endedWithHold
    }

    /// Beginnt zu warten, ob die Berührung zum langen Druck wird.
    private func startLongPressTimer() {
        let timer = Timer(timeInterval: Self.longPressDuration, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.longPressTimerFired()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        longPressTimer = timer
    }

    /// Beendet das Warten auf einen langen Druck.
    func cancelLongPress() {
        longPressTimer?.invalidate()
        longPressTimer = nil
        isLongPressPending = false
    }

    /// Die Dauer des langen Drucks ist erreicht: verwirft den begonnenen Strich und meldet die Stelle.
    ///
    /// Verarbeitung: Gilt nur, wenn die Berührung noch liegt und sich seit dem Aufsetzen nicht weiter als
    /// `longPressTolerance` bewegt hat. Der bis dahin entstandene Punkt wird nicht gespeichert und erscheint nicht in
    /// „Rückgängig“: Die Zeichengesten werden abgebrochen, bevor PencilKit den Strich übernimmt.
    func longPressTimerFired() {
        longPressTimer = nil
        guard isLongPressPending, let start, hasActiveTouch, canLongPress(start.point) else {
            return
        }
        isLongPressPending = false
        didLongPress = true
        shapeHold.interrupt()
        canvas?.cancelInput()
        onLongPress(start.point)
    }
}
