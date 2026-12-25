//
//  PollClock.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.5, SW-65)
//  Geändert: 25.12.2026 (v0.6.1, SW-79: `PowerState` meldet sich beim System wieder ab)
//
//  Zweck: Prüfungen in Abständen und Hintergrundarbeit, ohne Energie zu
//  verschwenden:
//  - `PollClock`: ruft in den Abständen des Kerns (`PollPlan`) eine Prüfung
//    auf – rasch, solange ein anderes Gerät mitarbeitet, sonst seltener,
//    am seltensten im Stromsparmodus; während geschrieben wird gar nicht,
//    die nächste Schreibpause holt es nach;
//  - `PowerState`: Stromsparmodus des Geräts;
//  - `WritingActivity`: ob gerade geschrieben wird; Texterkennung und
//    Vorschaubilder warten auf eine Pause.
//
//  Abgrenzung: Meldungen des Systems zu Dateien (NoteWatcher, FolderHints),
//  die Rückkehr in den Vordergrund und das Öffnen eines Dokuments prüfen
//  weiterhin sofort und ohne diese Uhr.
//
//  Abhängigkeiten: Foundation, SchreibwerkKern (PollPlan).
//

import Foundation
import SchreibwerkKern

/// Stromsparmodus des Geräts.
final class PowerState {
    /// Zustand des Geräts.
    static let shared = PowerState()

    /// Liefert, ob der Stromsparmodus eingeschaltet ist; für Tests austauschbar.
    var isLowPower: () -> Bool
    /// Wird beim Ein- und Ausschalten des Stromsparmodus aufgerufen, nach Kennung der Anmeldung.
    private var listeners: [UUID: () -> Void] = [:]
    /// Anmeldung beim System; sie endet mit diesem Zustand.
    private var observation: SystemObserver?

    /// Hält eine Anmeldung beim System und meldet sie ab, sobald niemand sie mehr hält.
    ///
    /// Tests legen eigene Zustände an; deren Anmeldung blieb sonst für den Rest des Laufs bestehen.
    private nonisolated final class SystemObserver: @unchecked Sendable {
        /// Kennung der Anmeldung.
        private let token: NSObjectProtocol
        /// Stelle, bei der angemeldet ist.
        private let center: NotificationCenter

        /// Übernimmt eine Anmeldung.
        ///
        /// - Parameters:
        ///   - token: Kennung aus `addObserver(forName:object:queue:using:)`.
        ///   - center: Stelle, bei der angemeldet wurde.
        init(_ token: NSObjectProtocol, center: NotificationCenter) {
            self.token = token
            self.center = center
        }

        deinit {
            center.removeObserver(token)
        }
    }

    /// Legt den Zustand an und hört auf das System.
    ///
    /// - Parameters:
    ///   - isLowPower: liefert, ob der Stromsparmodus eingeschaltet ist.
    ///   - center: Stelle, die den Wechsel meldet; für Tests austauschbar.
    init(isLowPower: @escaping () -> Bool = { ProcessInfo.processInfo.isLowPowerModeEnabled }, center: NotificationCenter = .default) {
        self.isLowPower = isLowPower
        let token = center.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.changed()
            }
        }
        observation = SystemObserver(token, center: center)
    }

    /// Meldet einen Empfänger an.
    ///
    /// - Parameter listener: wird bei jedem Wechsel aufgerufen.
    /// - Returns: Kennung zum Abmelden.
    func addListener(_ listener: @escaping () -> Void) -> UUID {
        let id = UUID()
        listeners[id] = listener
        return id
    }

    /// Meldet einen Empfänger ab.
    ///
    /// - Parameter id: Kennung aus `addListener`; `nil` wird übergangen.
    func removeListener(_ id: UUID?) {
        if let id {
            listeners[id] = nil
        }
    }

    /// Der Stromsparmodus wurde ein- oder ausgeschaltet.
    func changed() {
        listeners.values.forEach { $0() }
    }
}

/// Merkt, ob gerade geschrieben wird, für alle Zeichenflächen der App.
final class WritingActivity {
    /// Zustand der App.
    static let shared = WritingActivity()
    /// Ruhe nach dem letzten Strich, ab der Hintergrundarbeit laufen darf, in Sekunden.
    static let pause: TimeInterval = 3

    /// Zeitpunkt der letzten Eingabe (Betriebszeit in Sekunden).
    private var last: TimeInterval?
    /// Liefert die Betriebszeit.
    private let uptime: () -> TimeInterval

    /// Legt den Zustand an.
    ///
    /// - Parameter uptime: liefert die Betriebszeit in Sekunden.
    init(uptime: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.uptime = uptime
    }

    /// Vermerkt eine Eingabe auf einer Zeichenfläche.
    func note() {
        last = uptime()
    }

    /// Vergisst die letzte Eingabe: Das Dokument ist geschlossen.
    func reset() {
        last = nil
    }

    /// `true`, solange geschrieben wird oder die letzte Eingabe weniger als `pause` zurückliegt.
    var isWriting: Bool {
        last.map { uptime() - $0 < Self.pause } ?? false
    }

    /// Wartet, bis nicht mehr geschrieben wird oder die Aufgabe abgebrochen ist.
    func waitForPause() async {
        while isWriting, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(500))
        }
    }
}

/// Ruft in wechselnden Abständen eine Prüfung auf.
final class PollClock {
    /// Was geprüft wird.
    private let target: PollPlan.Target
    /// Stromsparmodus.
    private let power: PowerState
    /// Fester Abstand für Tests; `nil` = laut Plan.
    var fixedInterval: Duration?
    /// Liefert den aktuellen Zeitpunkt.
    private let now: () -> ContinuousClock.Instant
    /// Zeitpunkt der letzten fremden Änderung.
    private var foreignChange: ContinuousClock.Instant?
    /// Zeitpunkt der letzten Prüfung.
    private var lastCheck: ContinuousClock.Instant
    /// Laufende Schleife.
    private var loop: Task<Void, Never>?
    /// Laufendes Warten; wird abgebrochen, wenn sich der Abstand ändert.
    private var waiting: Task<Void, Never>?
    /// Anmeldung beim Stromsparmodus.
    private var listener: UUID?

    /// Legt die Uhr an.
    ///
    /// - Parameters:
    ///   - target: was geprüft wird.
    ///   - power: Stromsparmodus.
    ///   - now: liefert den aktuellen Zeitpunkt.
    init(_ target: PollPlan.Target, power: PowerState = .shared, now: @escaping () -> ContinuousClock.Instant = { ContinuousClock.now }) {
        self.target = target
        self.power = power
        self.now = now
        lastCheck = now()
    }

    deinit {
        loop?.cancel()
        waiting?.cancel()
    }

    /// `true`, solange geprüft wird.
    var isRunning: Bool {
        loop != nil
    }

    /// Abstand bis zur nächsten Prüfung im jetzigen Zustand.
    var interval: Duration {
        fixedInterval ?? .seconds(PollPlan.interval(for: target, sinceForeignChange: sinceForeignChange, isLowPower: power.isLowPower()))
    }

    /// Höchstalter der Ordner, die gerade nicht gezeigt werden, im jetzigen Zustand, in Sekunden.
    var restAge: TimeInterval {
        PollPlan.restAge(sinceForeignChange: sinceForeignChange, isLowPower: power.isLowPower())
    }

    /// Sekunden seit der letzten fremden Änderung; `nil`, wenn noch keine ankam.
    private var sinceForeignChange: TimeInterval? {
        foreignChange.map { change in
            let elapsed = now() - change
            return Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) * 1e-18
        }
    }

    /// Beginnt zu prüfen; läuft die Uhr schon, geschieht nichts.
    ///
    /// - Parameters:
    ///   - isBusy: liefert, ob gerade geschrieben wird; dann wartet die Prüfung auf die nächste Pause.
    ///   - check: Prüfung.
    func start(isBusy: @escaping () -> Bool = { false }, check: @escaping () async -> Void) {
        guard loop == nil else {
            return
        }
        lastCheck = now()
        listener = power.addListener { [weak self] in
            self?.waiting?.cancel()
        }
        loop = Task { [weak self] in
            while !Task.isCancelled {
                guard let left = self?.timeLeft else {
                    return
                }
                if left > .zero {
                    await self?.wait(left)
                    continue
                }
                if isBusy() {
                    try? await Task.sleep(for: .milliseconds(400))
                    continue
                }
                self?.lastCheck = self?.now() ?? ContinuousClock.now
                await check()
            }
        }
    }

    /// Zeit bis zur nächsten Prüfung.
    private var timeLeft: Duration {
        interval - (now() - lastCheck)
    }

    /// Wartet, bis die Zeit um ist oder sich der Abstand geändert haben könnte.
    ///
    /// - Parameter duration: Wartezeit.
    private func wait(_ duration: Duration) async {
        let sleep = Task {
            _ = try? await Task.sleep(for: duration)
        }
        waiting = sleep
        await withTaskCancellationHandler {
            await sleep.value
        } onCancel: {
            sleep.cancel()
        }
        waiting = nil
    }

    /// Beendet die Prüfungen.
    func stop() {
        loop?.cancel()
        loop = nil
        waiting?.cancel()
        power.removeListener(listener)
        listener = nil
    }

    /// Ein anderes Gerät hat etwas geändert: Für eine Weile wird rasch nachgesehen.
    func noteForeignChange() {
        foreignChange = now()
        waiting?.cancel()
    }
}
