//
//  DeviceActivity.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.5, SW-65)
//  Geändert: 29.12.2026 (v0.7: Die Uhr der regelmäßigen Abfrage ist entfallen, SW-83)
//
//  Zweck: Wonach sich Hintergrundarbeit richtet:
//  - `PowerState`: Stromsparmodus des Geräts;
//  - `WritingActivity`: ob gerade geschrieben wird. Texterkennung und
//    Vorschaubilder entstehen nur in Schreibpausen.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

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
