//
//  SyncProbeModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//  Geändert: 18.12.2026 (v0.3.7: keine Wahl der Stufe mehr; „Proben suchen“ sieht nach Wartezeiten erneut nach)
//
//  Zweck: Zustand der Einstellungen zum Abgleich auf diesem Gerät: der
//  Schalter „Abgleichprotokoll“ und die Abgleichprüfung mit „Probe
//  schreiben“ und „Proben suchen“. Die Prüfung selbst rechnet der Kern
//  (`SyncProbe`); hier liegen Bedienung, Anzeige und das Merken der
//  Einstellungen je Gerät. Nach dem Durchgang durch die Stufen sieht die
//  Suche in wachsenden Abständen erneut nach (`followUpWaits`): Der
//  Testabend zeigte, dass ein Anbieter erst Sekunden nach dem Auffrischen
//  liefert.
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
    /// Zugriff auf die Ablage.
    @ObservationIgnored let service: LibraryService
    /// Abgleichprotokoll dieses Geräts.
    @ObservationIgnored let log: SyncLog
    /// Einstellungen des Geräts.
    @ObservationIgnored private let defaults: UserDefaults
    /// Liefert den aktuellen Zeitpunkt.
    @ObservationIgnored private let now: () -> Date
    /// `true`, wenn die Ablage in einem vom Nutzer gewählten Ordner liegt, an dem ein Dateianbieter beteiligt sein kann.
    let isProviderInvolved: Bool

    /// Wird aufgerufen, sobald das Protokoll eingeschaltet wird: Die täglichen Werte des Systems kommen nach.
    @ObservationIgnored var onLogEnabled: () -> Void = {}
    /// `true`, solange das Abgleichprotokoll geschrieben wird.
    private(set) var isLogEnabled: Bool
    /// Sekunden bis zur nächsten Nachschau, solange „Proben suchen“ auf sie wartet; sonst `nil`.
    private(set) var followUpIn: Int?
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
    ///   - service: Zugriff auf die Ablage.
    ///   - log: Abgleichprotokoll dieses Geräts.
    ///   - isProviderInvolved: `true` für einen vom Nutzer gewählten Ordner.
    ///   - defaults: Einstellungen des Geräts.
    ///   - now: liefert den aktuellen Zeitpunkt.
    ///   - followUpWaits: Wartezeiten in Sekunden vor den Nachschauen von „Proben suchen“.
    ///   - followUpSecond: Dauer einer Sekunde des Wartens; Tests übergeben eine kürzere.
    init(
        service: LibraryService, log: SyncLog, isProviderInvolved: Bool, defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init,
        followUpWaits: [Int] = [5, 10, 15], followUpSecond: Duration = .seconds(1)
    ) {
        self.followUpWaits = followUpWaits
        self.followUpSecond = followUpSecond
        self.service = service
        self.log = log
        self.isProviderInvolved = isProviderInvolved
        self.defaults = defaults
        self.now = now
        isLogEnabled = log.isEnabled
    }

    /// Wartezeiten in Sekunden vor den Nachschauen von „Proben suchen“ (zusammen 30 Sekunden).
    @ObservationIgnored private let followUpWaits: [Int]
    /// Dauer einer Sekunde des Wartens.
    @ObservationIgnored private let followUpSecond: Duration

    /// Schaltet das Abgleichprotokoll ein oder aus.
    ///
    /// - Parameter isOn: `true` schaltet es dauerhaft ein; `false` schaltet es aus und beendet auch die Frist der Abgleichprüfung.
    func setLogEnabled(_ isOn: Bool) {
        defaults.set(isOn, forKey: SyncSetup.logKey)
        if !isOn {
            defaults.removeObject(forKey: SyncSetup.logUntilKey)
            Task { [service] in await service.flushLog() }
        }
        log.isEnabled = isOn
        isLogEnabled = isOn
        if isOn {
            onLogEnabled()
        }
    }

    /// Schaltet das Protokoll für die Dauer der Abgleichprüfung ein (24 Stunden), sofern es nicht ohnehin läuft.
    private func enableLogForProbe() {
        guard !log.isEnabled else {
            return
        }
        defaults.set(now().addingTimeInterval(SyncSetup.probeLogDuration), forKey: SyncSetup.logUntilKey)
        log.isEnabled = true
        isLogEnabled = true
        onLogEnabled()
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
        let time = now(), log = log
        do {
            writtenCounter = try await service.transfer { try SyncProbe(files: $0.files, log: log).write(now: time) }
        } catch {
            failure = ErrorText.message(for: error)
        }
    }

    /// Sucht die Proben der anderen Geräte: erst Stufe für Stufe, dann nach Wartezeiten erneut mit der höchsten Stufe.
    ///
    /// Verarbeitung: Das Ergebnis des Durchgangs durch die Stufen steht sofort da. Danach wird nach
    /// `followUpWaits` Sekunden jeweils noch einmal nachgesehen; was erst dann zu sehen ist, steht mit
    /// der Wartezeit im Ergebnis. Die Seite zeigt, wie lange die nächste Nachschau noch auf sich warten lässt.
    func search() async {
        guard !isBusy else {
            return
        }
        isBusy = true
        defer {
            isBusy = false
            followUpIn = nil
        }
        enableLogForProbe()
        failure = nil
        let log = log
        // Die Suche wartet Fristen ab; sie läuft deshalb neben den übrigen Zugriffen. Selbst wirft sie nicht.
        var found = (try? await service.transfer { SyncProbe(files: $0.files, log: log).search() }) ?? []
        findings = found
        var waited = 0
        for wait in followUpWaits {
            for left in stride(from: wait, to: 0, by: -1) {
                followUpIn = left
                try? await Task.sleep(for: followUpSecond)
            }
            followUpIn = 0
            waited += wait
            let seconds = waited
            let sights = (try? await service.transfer { SyncProbe(files: $0.files, log: log).look(waited: seconds) }) ?? []
            found = ProbeFinding.merged(found, with: sights, waited: seconds)
            findings = found
        }
        let result = found
        _ = try? await service.transfer { SyncProbe(files: $0.files, log: log).record(result) }
    }

    /// Text zu einem Fall der Abgleichprüfung: erste Stufe, nach der die Probe zu sehen war, oder die Wartezeit der Nachschau.
    ///
    /// - Parameters:
    ///   - level: Stufe oder `nil`.
    ///   - wait: Wartezeit der Nachschau in Sekunden oder `nil`.
    /// - Returns: „ohne Auffrischen“, „ab Stufe n“, „nach n Sekunden“ oder „nicht gesehen“.
    static func text(for level: RefreshLevel?, wait: Int? = nil) -> String {
        if let level {
            return level == .plain ? String(localized: "ohne Auffrischen") : String(localized: "ab Stufe \(String(level.rawValue))")
        }
        if let wait {
            return String(localized: "nach \(String(wait)) Sekunden")
        }
        return String(localized: "nicht gesehen")
    }
}
