//
//  IdlePoll.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1, SW-79)
//
//  Zweck: Zeitgeber, mit dem eine Zeichenfläche auf die Schreibpause
//  wartet. Er prüft in kurzen Abständen und endet mit seiner Fläche: Gibt
//  es sie nicht mehr, beendet er sich selbst. Vorher lief er in diesem Fall
//  für den Rest der Sitzung zehnmal je Sekunde weiter.
//
//  Abgrenzung: Wann die Schreibpause erreicht ist und was dann geschieht,
//  entscheidet die Fläche (`PageCanvasView`, `BoardCanvasView`).
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Wartet für eine Zeichenfläche auf die Schreibpause.
enum IdlePoll {
    /// Abstand zwischen zwei Prüfungen in Sekunden.
    static let interval: TimeInterval = 0.1

    /// Beginnt, in kurzen Abständen zu prüfen.
    ///
    /// Die Fläche wird nicht festgehalten. Wer den Zeitgeber bekommt, beendet ihn, sobald nichts mehr wartet; gibt es
    /// die Fläche vorher nicht mehr, beendet er sich selbst.
    ///
    /// - Parameters:
    ///   - owner: Fläche, die wartet.
    ///   - check: prüft, ob die Schreibpause erreicht ist, und führt dann aus, was wartet.
    /// - Returns: laufender Zeitgeber.
    static func start<Owner: AnyObject & Sendable>(for owner: Owner, _ check: @escaping @MainActor (Owner) -> Void) -> Timer {
        Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak owner] timer in
            guard let owner else {
                timer.invalidate()
                return
            }
            MainActor.assumeIsolated {
                check(owner)
            }
        }
    }
}
