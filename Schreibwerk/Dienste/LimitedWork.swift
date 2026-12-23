//
//  LimitedWork.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.3)
//
//  Zweck: Arbeiten, die auf Dateien warten, wenige zugleich und abseits der
//  Threads für Swift-Aufgaben. Davon gibt es nur so viele, wie das Gerät
//  Kerne hat: Warten dort viele Arbeiten auf einen langsamen Anbieter,
//  steht alles Übrige still, auch das Lesen der Bibliothek.
//
//  Abgrenzung: Zugriffe auf die Ablage laufen nacheinander über
//  `LibraryService`; sie brauchen das nicht.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Führt wartende Arbeiten aus, höchstens eine feste Anzahl zugleich.
nonisolated final class LimitedWork: @unchecked Sendable {
    /// Merker, dass niemand mehr auf eine Arbeit wartet.
    private final class Mark: @unchecked Sendable {
        /// Sperre für den Zustand.
        private let lock = NSLock()
        /// `true`, sobald die Aufgabe abgebrochen ist.
        private var isCancelled = false

        /// `true`, sobald die Aufgabe abgebrochen ist.
        var isSet: Bool {
            lock.withLock { isCancelled }
        }

        /// Merkt den Abbruch.
        func set() {
            lock.withLock { isCancelled = true }
        }
    }

    /// Warteschlange mit eigenen Threads.
    private let queue = OperationQueue()

    /// Legt die Warteschlange an.
    ///
    /// - Parameter limit: höchstens so viele Arbeiten zugleich.
    init(limit: Int) {
        queue.maxConcurrentOperationCount = limit
        queue.qualityOfService = .utility
    }

    /// Führt eine Arbeit aus, sobald ein Platz frei ist.
    ///
    /// Ist die aufrufende Aufgabe bis dahin abgebrochen – etwa weil die Kachel aus dem Bild gerollt ist –, entfällt die Arbeit.
    ///
    /// - Parameters:
    ///   - skipped: Ergebnis, wenn die Arbeit entfällt.
    ///   - work: Arbeit; sie darf warten.
    /// - Returns: Ergebnis der Arbeit oder `skipped`.
    func run<T: Sendable>(ifCancelled skipped: T, _ work: @escaping @Sendable () -> T) async -> T {
        let mark = Mark()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                queue.addOperation {
                    continuation.resume(returning: mark.isSet ? skipped : work())
                }
            }
        } onCancel: {
            mark.set()
        }
    }
}
