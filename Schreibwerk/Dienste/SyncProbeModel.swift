//
//  SyncProbeModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//
//  Zweck: Zustand der Einstellungen zum Abgleich auf diesem Gerät: der
//  Schalter „Abgleichprotokoll“, die Stufe des Auffrischens im Betrieb und
//  die Abgleichprüfung mit „Probe schreiben“ und „Proben suchen“. Die
//  Prüfung selbst rechnet der Kern (`SyncProbe`); hier liegen Bedienung,
//  Anzeige und das Merken der Einstellungen je Gerät.
//
//  Abgrenzung: Die Prüfung läuft abseits des Zugangs zur Ablage
//  (`LibraryService`), damit ein Auffrischen, das auf seine Frist wartet,
//  die übrige App nicht aufhält.
//
//  Abhängigkeiten: Foundation, Observation, SchreibwerkKern, SyncSetup,
//  ErrorText.
//

import Foundation
import Observation
import SchreibwerkKern

/// Zustand von Abgleichprotokoll und Abgleichprüfung.
@Observable
final class SyncProbeModel {
    /// Dateizugriff der Ablage.
    @ObservationIgnored let files: FileAccess
    /// Abgleichprotokoll dieses Geräts.
    @ObservationIgnored let log: SyncLog
    /// Einstellungen des Geräts.
    @ObservationIgnored private let defaults: UserDefaults
    /// Liefert den aktuellen Zeitpunkt.
    @ObservationIgnored private let now: () -> Date
    /// `true`, wenn die Ablage in einem vom Nutzer gewählten Ordner liegt, an dem ein Dateianbieter beteiligt sein kann.
    let isProviderInvolved: Bool

    /// `true`, solange das Abgleichprotokoll geschrieben wird.
    private(set) var isLogEnabled: Bool
    /// Stufe des Auffrischens im Betrieb.
    private(set) var level: RefreshLevel
    /// `true`, solange eine Probe geschrieben oder gesucht wird.
    private(set) var isBusy = false
    /// Zählerstand der zuletzt geschriebenen Probe.
    private(set) var writtenCounter: Int?
    /// Ergebnis der letzten Suche; `nil`, solange nicht gesucht wurde.
    private(set) var findings: [ProbeFinding]?
    /// Meldung, wenn Schreiben oder Suchen scheiterte.
    private(set) var failure: String?

    /// Legt den Zustand an.
    ///
    /// - Parameters:
    ///   - files: Dateizugriff der Ablage.
    ///   - log: Abgleichprotokoll dieses Geräts.
    ///   - isProviderInvolved: `true` für einen vom Nutzer gewählten Ordner.
    ///   - defaults: Einstellungen des Geräts.
    ///   - now: liefert den aktuellen Zeitpunkt.
    init(files: FileAccess, log: SyncLog, isProviderInvolved: Bool, defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.files = files
        self.log = log
        self.isProviderInvolved = isProviderInvolved
        self.defaults = defaults
        self.now = now
        isLogEnabled = log.isEnabled
        level = files.settings.level
    }

    /// Schaltet das Abgleichprotokoll ein oder aus.
    ///
    /// - Parameter isOn: `true` schaltet es dauerhaft ein; `false` schaltet es aus und beendet auch die Frist der Abgleichprüfung.
    func setLogEnabled(_ isOn: Bool) {
        defaults.set(isOn, forKey: SyncSetup.logKey)
        if !isOn {
            defaults.removeObject(forKey: SyncSetup.logUntilKey)
            log.flush()
        }
        log.isEnabled = isOn
        isLogEnabled = isOn
    }

    /// Legt die Stufe des Auffrischens im Betrieb fest; sie gilt sofort.
    ///
    /// - Parameter level: Stufe.
    func setLevel(_ level: RefreshLevel) {
        defaults.set(level.rawValue, forKey: SyncSetup.levelKey)
        files.settings.level = level
        files.invalidate()
        self.level = level
    }

    /// Schaltet das Protokoll für die Dauer der Abgleichprüfung ein (24 Stunden), sofern es nicht ohnehin läuft.
    private func enableLogForProbe() {
        guard !log.isEnabled else {
            return
        }
        defaults.set(now().addingTimeInterval(SyncSetup.probeLogDuration), forKey: SyncSetup.logUntilKey)
        log.isEnabled = true
        isLogEnabled = true
    }

    /// Schreibt eine Probe in die Ablage: neuer Ordner mit Datei, tiefer Unterordner mit Datei, Zählerdatei.
    func write() async {
        guard !isBusy else {
            return
        }
        isBusy = true
        defer { isBusy = false }
        enableLogForProbe()
        failure = nil
        let probe = SyncProbe(files: files, log: log)
        let time = now()
        do {
            writtenCounter = try await Task.detached { try probe.write(now: time) }.value
        } catch {
            failure = ErrorText.message(for: error)
        }
    }

    /// Sucht die Proben der anderen Geräte, Stufe für Stufe.
    func search() async {
        guard !isBusy else {
            return
        }
        isBusy = true
        defer { isBusy = false }
        enableLogForProbe()
        failure = nil
        let probe = SyncProbe(files: files, log: log)
        findings = await Task.detached { probe.search() }.value
    }

    /// Name einer Stufe des Auffrischens für die Auswahl.
    ///
    /// - Parameter level: Stufe.
    /// - Returns: Name in der Sprache der Oberfläche.
    static func name(of level: RefreshLevel) -> String {
        switch level {
        case .plain:
            String(localized: "Wie bisher (ohne Auffrischen)")
        case .coordinated:
            String(localized: "Stufe 1: koordiniert lesen")
        case .presented:
            String(localized: "Stufe 2: zusätzlich beobachten")
        case .requested:
            String(localized: "Stufe 3: zusätzlich anfordern")
        case .reopened:
            String(localized: "Stufe 4: alle Wege")
        }
    }

    /// Text zur ersten Stufe, nach der eine Probe zu sehen war.
    ///
    /// - Parameter level: Stufe oder `nil`.
    /// - Returns: „nicht gesehen“, „ohne Auffrischen“ oder „ab Stufe n“.
    static func text(for level: RefreshLevel?) -> String {
        guard let level else {
            return String(localized: "nicht gesehen")
        }
        return level == .plain ? String(localized: "ohne Auffrischen") : String(localized: "ab Stufe \(String(level.rawValue))")
    }
}
