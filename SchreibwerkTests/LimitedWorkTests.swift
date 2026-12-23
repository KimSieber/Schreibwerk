//
//  LimitedWorkTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.3)
//
//  Zweck: Tests zu `LimitedWork`: Die Grenze gilt, jede Arbeit liefert ihr
//  Ergebnis, eine abgebrochene Aufgabe lässt ihre Arbeit entfallen.
//
//  Abhängigkeiten: Testing, Schreibwerk.
//

import Foundation
@testable import Schreibwerk
import Testing

/// Zählt, wie viele Arbeiten zugleich laufen.
private nonisolated final class Gauge: @unchecked Sendable {
    /// Sperre für die Zähler.
    private let lock = NSLock()
    /// Gerade laufende Arbeiten.
    private var running = 0
    /// Größte Zahl gleichzeitiger Arbeiten.
    private var highest = 0

    /// Größte Zahl gleichzeitiger Arbeiten.
    var peak: Int {
        lock.withLock { highest }
    }

    /// Beginn einer Arbeit.
    func enter() {
        lock.withLock {
            running += 1
            highest = max(highest, running)
        }
    }

    /// Ende einer Arbeit.
    func leave() {
        lock.withLock { running -= 1 }
    }
}

/// Tests zu wartenden Arbeiten mit Grenze.
@Suite("Wartende Arbeiten mit Grenze", .serialized)
struct LimitedWorkTests {
    @Test("Höchstens so viele zugleich wie erlaubt; jede liefert ihr Ergebnis, andere Aufgaben laufen währenddessen weiter")
    func limit() async {
        let work = LimitedWork(limit: 3)
        let gauge = Gauge()
        let start = ContinuousClock.now
        let results = Task {
            await withTaskGroup(of: Int.self) { group in
                for number in 0 ..< 24 {
                    group.addTask(priority: .utility) {
                        await work.run(ifCancelled: -1) {
                            gauge.enter()
                            Thread.sleep(forTimeInterval: 0.05)
                            gauge.leave()
                            return number
                        }
                    }
                }
                return await group.reduce(into: []) { $0.append($1) }.sorted()
            }
        }
        // Mehr Arbeiten als Kerne warten; eine gewöhnliche Aufgabe kommt trotzdem sofort an die Reihe.
        let other = await Task.detached(priority: .utility) { ContinuousClock.now }.value
        #expect(other - start < .milliseconds(300))
        #expect(await results.value == Array(0 ..< 24))
        #expect(gauge.peak <= 3 && gauge.peak >= 1)
    }

    @Test("Abgebrochen, bevor ein Platz frei ist: Die Arbeit entfällt")
    func cancelled() async {
        let work = LimitedWork(limit: 1)
        let gate = DispatchSemaphore(value: 0)
        let first = Task { await work.run(ifCancelled: "entfallen") { gate.wait(); return "fertig" } }
        try? await Task.sleep(for: .milliseconds(100))
        let second = Task { await work.run(ifCancelled: "entfallen") { "fertig" } }
        try? await Task.sleep(for: .milliseconds(100))
        second.cancel()
        gate.signal()
        #expect(await first.value == "fertig")
        #expect(await second.value == "entfallen")
    }
}
