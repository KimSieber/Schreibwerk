//
//  MetricLogTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.5, SW-56, SW-65)
//
//  Zweck: Tests zur Aufzeichnung der täglichen Werte des Systems: nur bei
//  eingeschaltetem Protokoll, jeder Bericht einmal, Nachholen beim
//  Einschalten.
//
//  Abhängigkeiten: Testing, MetricKit, SchreibwerkKern, Schreibwerk.
//

import Foundation
import MetricKit
import SchreibwerkKern
import Testing
@testable import Schreibwerk

/// Tageswerte, wie das System sie liefert.
private final class DayPayload: MXMetricPayload {
    /// Ende des Zeitraums.
    override var timeStampEnd: Date {
        Date(timeIntervalSince1970: 1_790_000_200)
    }

    /// Ein Beendigungsgrund.
    override func jsonRepresentation() -> Data {
        Data("{\"applicationExitMetrics\":{\"foregroundExitData\":{\"cumulativeAbnormalExitCount\":1}}}".utf8)
    }
}

/// Fehlerbericht, wie das System ihn liefert.
private final class CrashPayload: MXDiagnosticPayload {
    /// Ende des Zeitraums.
    override var timeStampEnd: Date {
        Date(timeIntervalSince1970: 1_790_000_300)
    }

    /// Ein Absturz.
    override func jsonRepresentation() -> Data {
        Data("{\"crashDiagnostics\":[{\"diagnosticMetaData\":{\"signal\":11}}]}".utf8)
    }
}

/// Tests zur Aufzeichnung der Berichte des Systems.
@Suite("Beendigungsgründe und Tageswerte im Protokoll")
struct MetricLogTests {
    @Test("Geschrieben wird nur bei eingeschaltetem Protokoll, jeder Bericht genau einmal")
    func writes() async throws {
        let root = Support.emptyDirectory(), defaults = Support.defaults()
        let device = SyncDevice(id: "iPad-TEST0002", model: "iPad", system: "27.2", version: "0.5.5", build: "14")
        let log = SyncLog(root: root, device: device, isEnabled: false)
        let metrics = MetricLog(defaults: defaults)
        let day = MetricLog.Report(
            end: Date(timeIntervalSince1970: 1_790_000_000),
            json: Data("{\"applicationExitMetrics\":{\"backgroundExitData\":{\"cumulativeSuspendedWithLockedFileExitCount\":2}}}".utf8), isDiagnostic: false
        )
        let crash = MetricLog.Report(
            end: Date(timeIntervalSince1970: 1_790_000_100), json: Data("{\"crashDiagnostics\":[{\"diagnosticMetaData\":{\"signal\":9}}]}".utf8),
            isDiagnostic: true
        )
        metrics.write([day])
        metrics.start(log: log)
        metrics.write([day])
        log.isEnabled = true
        metrics.write([crash, day])
        metrics.write([day, crash])
        metrics.didReceive([DayPayload()])
        metrics.didReceive([CrashPayload()])
        metrics.writePast()
        log.flush()
        let name = try #require(try FileManager.default.contentsOfDirectory(atPath: log.deviceDirectory.path).first)
        let events = SyncLog.read(log.deviceDirectory.appendingPathComponent(name)).events.filter { $0.kind == MetricSummary.kind }
        #expect(events.map(\.result) == ["Beendigungsgründe", "Absturz", "Beendigungsgründe", "Absturz"])
        #expect(events.first?.values == ["backgroundExitData.cumulativeSuspendedWithLockedFileExitCount": "2"])
        MXMetricManager.shared.remove(metrics)
        try await Support.remove(root)
    }

    @Test("Beim Einschalten des Protokolls kommt nach, was das System noch vorhält")
    func enabling() async throws {
        let root = Support.emptyDirectory(), defaults = Support.defaults()
        let device = SyncDevice(id: "iPad-TEST0003", model: "iPad", system: "27.2", version: "0.5.5", build: "14")
        let log = SyncLog(root: root, device: device, isEnabled: false)
        let probe = SyncProbeModel(
            service: LibraryService(store: LibraryStore(root: root, files: FileAccess(log: log))), log: log, isProviderInvolved: false, defaults: defaults
        )
        var enabled = 0
        probe.onLogEnabled = { enabled += 1 }
        probe.setLogEnabled(true)
        probe.setLogEnabled(false)
        #expect(enabled == 1)
        try await Support.remove(root)
    }
}
