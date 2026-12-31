//
//  BackgroundKeeper.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.2, SW-56)
//
//  Zweck: Geordneter Wechsel in den Hintergrund. Das System hält eine App
//  dort nach kurzer Zeit an; geschieht das mitten in einem koordinierten
//  Dateizugriff, beendet es sie. Deshalb:
//  1. Das Sichern läuft in einer Hintergrundaufgabe des Systems.
//  2. Ist alles gesichert, beginnt kein Dateizugriff mehr (`StorageGate`);
//     wer einen will, wartet bis zur Rückkehr. Dann endet die Aufgabe.
//  3. Läuft die Frist vorher ab, werden wartende Zugriffe abgebrochen
//     (`ActiveCoordinations`) und die Aufgabe endet; Ungesichertes wird
//     nach der Rückkehr geschrieben.
//
//  Abgrenzung: Was gesichert wird, meldet die geöffnete Ansicht an
//  (`register`); den Wechsel meldet die Startansicht (RootView).
//
//  Abhängigkeiten: Foundation, UIKit, SchreibwerkKern (ActiveCoordinations).
//

import Foundation
import SchreibwerkKern
import UIKit

/// Tor vor der Ablage: Solange es geschlossen ist, beginnt kein Dateizugriff.
nonisolated final class StorageGate: @unchecked Sendable {
    /// Sperre für den Zustand.
    private let lock = NSLock()
    /// `true`, solange kein Zugriff beginnen darf.
    private var isClosed = false
    /// Zählt, wie oft das Tor geschlossen wurde.
    private var closed = 0
    /// Zugriffe, die auf das Öffnen warten.
    private var waiting: [CheckedContinuation<Void, Never>] = []

    /// Legt ein offenes Tor an.
    init() {}

    /// `true`, wenn Zugriffe beginnen dürfen.
    var isOpen: Bool {
        lock.withLock { !isClosed }
    }

    /// Zahl der Male, die das Tor geschlossen wurde: Hat sie sich während einer Übertragung geändert, war die App im Hintergrund.
    var closings: Int {
        lock.withLock { closed }
    }

    /// Schließt das Tor; laufende Zugriffe berührt das nicht.
    func close() {
        lock.withLock {
            isClosed = true
            closed += 1
        }
    }

    /// Öffnet das Tor und lässt alle wartenden Zugriffe beginnen.
    func open() {
        let released = lock.withLock { () -> [CheckedContinuation<Void, Never>] in
            isClosed = false
            defer { waiting = [] }
            return waiting
        }
        released.forEach { $0.resume() }
    }

    /// Wartet, bis das Tor offen ist.
    func waitUntilOpen() async {
        await withCheckedContinuation { continuation in
            let isFree = lock.withLock { () -> Bool in
                if isClosed {
                    waiting.append(continuation)
                }
                return !isClosed
            }
            if isFree {
                continuation.resume()
            }
        }
    }
}

/// Hintergrundaufgaben des Systems; für Tests austauschbar.
protocol BackgroundTasking: AnyObject {
    /// Bittet das System um Zeit zum Fertigwerden.
    ///
    /// - Parameters:
    ///   - name: Bezeichnung der Aufgabe.
    ///   - onExpiration: wird aufgerufen, kurz bevor die Frist abläuft.
    /// - Returns: Kennung der Aufgabe.
    func begin(_ name: String, onExpiration: @escaping () -> Void) -> Int

    /// Beendet eine Aufgabe.
    ///
    /// - Parameter id: Kennung der Aufgabe.
    func end(_ id: Int)
}

/// Hintergrundaufgaben über `UIApplication`.
final class SystemBackgroundTasks: BackgroundTasking {
    /// Beginnt eine Hintergrundaufgabe des Systems.
    func begin(_ name: String, onExpiration: @escaping () -> Void) -> Int {
        UIApplication.shared.beginBackgroundTask(withName: name, expirationHandler: onExpiration).rawValue
    }

    /// Beendet eine Hintergrundaufgabe des Systems.
    func end(_ id: Int) {
        UIApplication.shared.endBackgroundTask(UIBackgroundTaskIdentifier(rawValue: id))
    }
}

/// Bringt beim Wechsel in den Hintergrund alles in Sicherheit und hält danach die Ablage an.
final class BackgroundKeeper {
    /// Zugriff auf die Ablage, der im Hintergrund ruht.
    private let service: LibraryService
    /// Hintergrundaufgaben des Systems.
    private let tasks: BackgroundTasking
    /// Verzeichnis der laufenden Dateizugriffe, auch derer außerhalb der Ablage (eigene Vorlagen).
    private let active: ActiveCoordinations
    /// Längste Wartezeit auf Zugriffe außerhalb der Ablage; danach werden sie abgebrochen.
    static let patience: Duration = .seconds(5)
    /// Was beim Wechsel in den Hintergrund zu sichern ist, nach Kennung der Anmeldung.
    private var savers: [UUID: () async -> Void] = [:]
    /// Arbeiten, die zu Ende gebracht werden, auch wenn die App in den Hintergrund geht.
    private var kept: [UUID: Task<Void, Never>] = [:]
    /// Offene Hintergrundaufgaben.
    private var openTasks: Set<Int> = []
    /// Zählt die Wechsel zwischen Vorder- und Hintergrund; ein überholter Durchgang schließt die Ablage nicht mehr.
    private var generation = 0
    /// Laufender Durchgang des Sicherns.
    private var settling: Task<Void, Never>?

    /// Legt den Wächter an.
    ///
    /// - Parameters:
    ///   - service: Zugriff auf die Ablage.
    ///   - tasks: Hintergrundaufgaben; `nil` = die des Systems.
    ///   - active: Verzeichnis der laufenden Dateizugriffe.
    init(service: LibraryService, tasks: BackgroundTasking? = nil, active: ActiveCoordinations = .shared) {
        self.service = service
        self.tasks = tasks ?? SystemBackgroundTasks()
        self.active = active
    }

    /// Meldet an, was beim Wechsel in den Hintergrund zu sichern ist.
    ///
    /// - Parameter save: sichert, was noch nicht geschrieben ist.
    /// - Returns: Kennung zum Abmelden.
    func register(_ save: @escaping () async -> Void) -> UUID {
        let id = UUID()
        savers[id] = save
        return id
    }

    /// Meldet eine Anmeldung ab.
    ///
    /// - Parameter id: Kennung aus `register`; `nil` wird übergangen.
    func unregister(_ id: UUID?) {
        if let id {
            savers[id] = nil
        }
    }

    /// Führt eine Arbeit aus, die auch dann zu Ende gebracht wird, wenn die App dabei in den Hintergrund geht (Sichern beim Schließen).
    ///
    /// - Parameter work: Arbeit.
    /// - Returns: laufende Arbeit.
    @discardableResult
    func finish(_ work: @escaping () async -> Void) -> Task<Void, Never> {
        let id = UUID()
        let token = beginTask("Sichern")
        let task = Task { [weak self] in
            await work()
            self?.kept[id] = nil
            self?.endTask(token)
        }
        kept[id] = task
        return task
    }

    /// Die App geht in den Hintergrund: sichert alles und hält danach die Ablage an.
    ///
    /// Als Letztes, wenn kein Zugriff mehr läuft, wird das Abgleichprotokoll geschrieben – noch vor dem Ende der Aufgabe.
    func enterBackground() {
        generation += 1
        let mine = generation
        let token = beginTask("Sichern im Hintergrund")
        settling = Task { [weak self] in
            await self?.saveAll()
            if let self, self.generation == mine {
                self.service.gate.close()
                await self.service.settle()
                await self.waitForQuiet()
                await self.service.flushLog()
            }
            self?.endTask(token)
        }
    }

    /// Die App ist wieder vorn: Zugriffe auf die Ablage beginnen wieder.
    func enterForeground() {
        generation += 1
        service.gate.open()
    }

    /// Wartet den laufenden Durchgang des Sicherns ab (für Tests).
    func waitUntilSettled() async {
        await settling?.value
    }

    /// Sichert alles Angemeldete und wartet auf Arbeiten, die noch laufen.
    private func saveAll() async {
        for save in Array(savers.values) {
            await save()
        }
        for task in Array(kept.values) {
            await task.value
        }
    }

    /// Wartet, bis kein Dateizugriff mehr läuft; was zu lange dauert, wird abgebrochen.
    private func waitForQuiet() async {
        let end = ContinuousClock.now + Self.patience
        while active.count > 0, ContinuousClock.now < end {
            try? await Task.sleep(for: .milliseconds(50))
        }
        if active.count > 0 {
            active.cancelAll()
        }
    }

    /// Beginnt eine Hintergrundaufgabe, die beim Ablauf der Frist alle Zugriffe anhält.
    ///
    /// - Parameter name: Bezeichnung.
    /// - Returns: Kennung der Aufgabe.
    private func beginTask(_ name: String) -> Int {
        var token = 0
        token = tasks.begin(name) { [weak self] in
            self?.expire(token)
        }
        openTasks.insert(token)
        return token
    }

    /// Beendet eine Hintergrundaufgabe genau einmal.
    ///
    /// - Parameter token: Kennung der Aufgabe.
    private func endTask(_ token: Int) {
        if openTasks.remove(token) != nil {
            tasks.end(token)
        }
    }

    /// Die Frist des Systems läuft ab: Kein Zugriff beginnt mehr, wartende werden abgebrochen, die Aufgabe endet.
    ///
    /// - Parameter token: Kennung der Aufgabe.
    private func expire(_ token: Int) {
        service.gate.close()
        active.cancelAll()
        endTask(token)
    }
}
