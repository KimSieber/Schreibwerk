//
//  MetricSummaryTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.5, SW-56, SW-65)
//
//  Zweck: Tests zur Kurzfassung der täglichen Berichte des Systems für das
//  Abgleichprotokoll. Die Beispiele folgen dem Aufbau der Berichte.
//
//  Abhängigkeiten: Testing, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

/// Tests zur Kurzfassung der Berichte.
@Suite("Tägliche Werte des Systems im Abgleichprotokoll")
struct MetricSummaryTests {
    @Test("Tageswerte: Beendigungsgründe, Prozessorzeit, Laufzeit, Schreibvolumen – ohne Nullwerte und Verteilungen")
    func metrics() throws {
        let json = Data("""
        {"timeStampBegin":"2026-12-23 00:00:00","timeStampEnd":"2026-12-23 23:59:00",
         "applicationExitMetrics":{"backgroundExitData":{"cumulativeSuspendedWithLockedFileExitCount":3,"cumulativeNormalAppExitCount":0},
           "foregroundExitData":{"cumulativeMemoryResourceLimitExitCount":1}},
         "cpuMetrics":{"cumulativeCPUTime":"412 sec","cumulativeCPUInstructions":"0 kiloinstructions"},
         "applicationTimeMetrics":{"cumulativeForegroundTime":"5,400 sec","histogrammedX":{"a":1}},
         "diskIOMetrics":{"cumulativeLogicalWrites":"18,300 kB"},
         "networkTransferMetrics":{"cumulativeWifiUpload":"5 kB"}}
        """.utf8)
        let events = MetricSummary.metrics(from: json)
        #expect(events.map(\.result) == ["Beendigungsgründe", "Prozessorzeit", "Laufzeit", "Schreibvolumen"])
        #expect(events.allSatisfy { $0.kind == "metrik" && $0.detail == "2026-12-23 00:00:00 – 2026-12-23 23:59:00" })
        #expect(events[0].values == [
            "backgroundExitData.cumulativeSuspendedWithLockedFileExitCount": "3", "foregroundExitData.cumulativeMemoryResourceLimitExitCount": "1",
        ])
        #expect(events[1].values == ["cumulativeCPUTime": "412 sec"])
        #expect(events[2].values == ["cumulativeForegroundTime": "5,400 sec"])
        #expect(events[3].values == ["cumulativeLogicalWrites": "18,300 kB"])
        // Ein Eintrag übersteht das Schreiben und Lesen.
        let data = try JSONEncoder().encode(events[0])
        #expect(String(decoding: data, as: UTF8.self).contains("\"werte\""))
        #expect(try JSONDecoder().decode(SyncEvent.self, from: data) == events[0])
    }

    @Test("Ohne Gründe steht ein leerer Eintrag da; Unlesbares ergibt nichts")
    func empty() {
        let events = MetricSummary.metrics(from: Data("{\"applicationExitMetrics\":{\"foregroundExitData\":{\"cumulativeNormalAppExitCount\":0}},\"cpuMetrics\":{}}".utf8))
        #expect(events.count == 1 && events[0].values == [:] && events[0].detail == nil)
        #expect(MetricSummary.metrics(from: Data("kein JSON".utf8)).isEmpty)
        #expect(MetricSummary.diagnostics(from: Data("kein JSON".utf8)).isEmpty)
        #expect(MetricSummary.diagnostics(from: Data("{}".utf8)).isEmpty)
    }

    @Test("Absturz und Hänger: Angaben und die ersten Stellen des Aufrufwegs")
    func reports() {
        let json = Data("""
        {"timeStampBegin":"a","timeStampEnd":"b",
         "crashDiagnostics":[{"diagnosticMetaData":{"signal":9,"terminationReason":"Namespace RUNNINGBOARD, Code 0xdead10cc"},
           "callStackTree":{"callStacks":[{"threadAttributed":false,"callStackRootFrames":[{"binaryName":"andere","offsetIntoBinaryTextSegment":1}]},
             {"threadAttributed":true,"callStackRootFrames":[{"binaryName":"Schreibwerk","offsetIntoBinaryTextSegment":4096,
               "subFrames":[{"binaryName":"Foundation","offsetIntoBinaryTextSegment":77}]}]}]}}],
         "hangDiagnostics":[{"diagnosticMetaData":{"hangDuration":"4 sec"}}]}
        """.utf8)
        let events = MetricSummary.diagnostics(from: json)
        #expect(events.map(\.result) == ["Absturz", "Hänger"])
        #expect(events[0].values?["terminationReason"] == "Namespace RUNNINGBOARD, Code 0xdead10cc" && events[0].values?["signal"] == "9")
        #expect(events[0].after == ["Schreibwerk + 4096", "Foundation + 77"])
        #expect(events[1].values == ["hangDuration": "4 sec"] && events[1].after == nil)
    }
}
