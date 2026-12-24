//
//  MetricLog.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.5, SW-56, SW-65)
//
//  Zweck: Nimmt die täglichen Werte und Fehlerberichte des Systems
//  (MetricKit) entgegen und schreibt sie in das Abgleichprotokoll, solange
//  es eingeschaltet ist: warum die App beendet wurde, Prozessorzeit,
//  Schreibvolumen, Abstürze und Hänger. Sie liegen nur im Ordner
//  „Protokoll“ der eigenen Ablage; übertragen wird nichts, und
//  Notizinhalte kommen darin nicht vor.
//
//  Wird das Protokoll erst später eingeschaltet, kommen die Berichte nach,
//  die das System noch vorhält; ein Merker verhindert doppelte Einträge.
//
//  Abgrenzung: Kurzfassung der Berichte → Kern (`MetricSummary`).
//
//  Abhängigkeiten: Foundation, MetricKit, SchreibwerkKern.
//

import Foundation
import MetricKit
import SchreibwerkKern

/// Schreibt die Berichte des Systems in das Abgleichprotokoll.
nonisolated final class MetricLog: NSObject, MXMetricManagerSubscriber, @unchecked Sendable {
    /// Schlüssel des Merkers: Ende des jüngsten Berichts, der schon im Protokoll steht, je Art.
    static let writtenKey = "metric.written"

    /// Bericht des Systems als JSON mit seinem Ende.
    struct Report: Sendable {
        /// Ende des Zeitraums.
        let end: Date
        /// Bericht als JSON.
        let json: Data
        /// `true` für Fehlerberichte, `false` für Tageswerte.
        let isDiagnostic: Bool
    }

    /// Sperre für Protokoll und Merker.
    private let lock = NSLock()
    /// Abgleichprotokoll der geöffneten Ablage.
    private var log: SyncLog?
    /// Einstellungen des Geräts mit dem Merker.
    private let defaults: UserDefaults

    /// Legt den Empfänger an.
    ///
    /// - Parameter defaults: Einstellungen des Geräts.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        super.init()
    }

    /// Meldet den Empfänger beim System an und nennt ihm das Protokoll der geöffneten Ablage.
    ///
    /// - Parameter log: Abgleichprotokoll oder `nil`.
    func start(log: SyncLog?) {
        lock.withLock { self.log = log }
        MXMetricManager.shared.add(self)
        writePast()
    }

    /// Schreibt nach, was das System noch vorhält – beim Start und wenn das Protokoll eingeschaltet wird.
    func writePast() {
        write(Self.reports(MXMetricManager.shared.pastPayloads) + Self.reports(MXMetricManager.shared.pastDiagnosticPayloads))
    }

    /// Tageswerte des Systems als Berichte.
    ///
    /// - Parameter payloads: Tageswerte.
    /// - Returns: Berichte.
    private static func reports(_ payloads: [MXMetricPayload]) -> [Report] {
        payloads.map { Report(end: $0.timeStampEnd, json: $0.jsonRepresentation(), isDiagnostic: false) }
    }

    /// Fehlerberichte des Systems als Berichte.
    ///
    /// - Parameter payloads: Fehlerberichte.
    /// - Returns: Berichte.
    private static func reports(_ payloads: [MXDiagnosticPayload]) -> [Report] {
        payloads.map { Report(end: $0.timeStampEnd, json: $0.jsonRepresentation(), isDiagnostic: true) }
    }

    /// Das System liefert die Werte eines Tages.
    func didReceive(_ payloads: [MXMetricPayload]) {
        write(Self.reports(payloads))
    }

    /// Das System liefert Absturz- und Hängeberichte.
    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        write(Self.reports(payloads))
    }

    /// Schreibt Berichte in das Protokoll, sofern es eingeschaltet ist und sie noch nicht darin stehen.
    ///
    /// - Parameter reports: Berichte in beliebiger Reihenfolge.
    func write(_ reports: [Report]) {
        lock.withLock {
            guard let log, log.isEnabled else {
                return
            }
            var written = defaults.dictionary(forKey: Self.writtenKey) as? [String: Date] ?? [:]
            for report in reports.sorted(by: { $0.end < $1.end }) {
                let kind = report.isDiagnostic ? "fehler" : "werte"
                guard report.end > written[kind] ?? .distantPast else {
                    continue
                }
                let events = report.isDiagnostic ? MetricSummary.diagnostics(from: report.json) : MetricSummary.metrics(from: report.json)
                events.forEach(log.record)
                written[kind] = report.end
            }
            defaults.set(written, forKey: Self.writtenKey)
        }
    }
}
