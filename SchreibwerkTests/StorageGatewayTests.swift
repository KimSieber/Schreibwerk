//
//  StorageGatewayTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-84)
//
//  Zweck: Hält fest, dass jeder Zugriff auf die Ablage durch den Dienst
//  geht (Befund A4-40a5e463): Am Quelltext der App, dass nur die benannten
//  Stellen einen eigenen Dateizugriff bauen; am Dienst, dass auch
//  Übertragungen und das Abgleichprotokoll am geschlossenen Tor warten.
//
//  Abhängigkeiten: Testing, SchreibwerkKern, Schreibwerk, AppSources
//  (TestArgumentsTests).
//

import Foundation
import SchreibwerkKern
import Testing
@testable import Schreibwerk

/// Tests zum einzigen Zugang zur Ablage.
@Suite("Alle Zugriffe auf die Ablage gehen durch den Dienst (SW-84)", .serialized)
struct StorageGatewayTests {
    @Test("Quelltext: Einen Dateizugriff bauen nur App-Start und Einrichtung – und zwei benannte Stellen außerhalb der Ablage")
    func sources() throws {
        try #require(AppSources.isAvailable)
        let allowed: Set<String> = [
            // Baut die Ablage und übergibt sie dem Dienst.
            "App/AppModel.swift",
            "Dienste/SyncSetup.swift",
            // Liest die vom Nutzer gewählte PDF-Datei, bevor sie in die Ablage kommt.
            "PDF/PDFFiles.swift",
            // Der Ordner für eigene Vorlagen liegt außerhalb der Ablage; Schreibwerk liest ihn nur.
            "Zeichnen/OwnSketchModel.swift",
        ]
        var found: Set<String> = []
        for file in try AppSources.files() {
            for line in AppSources.code(file.lines) where line.text.contains(/\b(LibraryStore|DiskBackend|FileAccess)\(/) {
                found.insert(file.path)
                #expect(allowed.contains(file.path), "\(file.path):\(line.number) baut einen eigenen Zugriff: \(line.text)")
            }
        }
        #expect(found == allowed, "eine Ausnahme ohne Bedarf gehört aus der Liste")
    }

    @Test("Übertragung und Protokoll warten am geschlossenen Tor und laufen nach dem Öffnen weiter")
    func gate() async throws {
        let root = Support.emptyDirectory()
        let device = SyncDevice(id: "iPad-TEST0007", model: "iPad", system: "27.2", version: "0.7", build: "18")
        let log = SyncLog(root: root, device: device, isEnabled: true)
        let store = LibraryStore(root: root, files: FileAccess(log: log))
        try store.prepare(now: Date())
        let service = LibraryService(store: store)
        #expect(service.log === log && service.paths.root == store.paths.root)

        service.gate.close()
        service.logFailure("Probe", StorageError.invalid("x"), at: service.paths.notes)
        let transfer = Task { try await service.transfer { $0.paths.root } }
        try await Task.sleep(for: .milliseconds(300))
        #expect(!FileManager.default.fileExists(atPath: log.deviceDirectory.path), "im Hintergrund schreibt das Protokoll nichts")
        service.gate.open()
        #expect(try await transfer.value == root)
        await service.flushLog()
        let events = try FileManager.default.contentsOfDirectory(at: log.deviceDirectory, includingPropertiesForKeys: nil).flatMap { SyncLog.read($0).events }
        #expect(events.contains { $0.kind == "fehler" && $0.result == "Probe" })
        await service.cleanUpLog()
        #expect(FileManager.default.fileExists(atPath: log.deviceDirectory.path), "Heutiges bleibt")
        try await Support.remove(root)
    }
}
