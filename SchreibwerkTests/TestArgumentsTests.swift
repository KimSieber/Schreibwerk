//
//  TestArgumentsTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1, SW-82)
//  Geändert: 01.01.2027 (v0.7.1: Schalter für die Auflagefläche der Finger, SW-86)
//
//  Zweck: Hält fest, dass Testschalter nur in Debug-Bauten wirken:
//  - `TestArguments` liefert außerhalb von Debug-Bauten nichts; jeder
//    Schalter (Ablageordner, Sperre, Ausweis, Hinweisdauer, Breite der
//    Stiftleiste, Vorführinhalte) bleibt dann ohne Wirkung.
//  - Keine andere Datei der App liest die Startargumente.
//  - Der vorgegebene Ausweis (`ScriptedAuthenticator`) steht im Quelltext
//    nur in Abschnitten für Debug-Bauten. Dass er im Release-Bau wirklich
//    fehlt, prüft der Prüflauf am Archiv (`pruefen.sh`).
//
//  Die beiden Prüfungen am Quelltext brauchen den Projektordner; auf einem
//  Rechner ohne ihn erscheinen sie als übersprungen.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, Schreibwerk.
//

import Foundation
import SchreibwerkKern
import Testing
@testable import Schreibwerk

/// Zugang zum Quelltext der App für Prüfungen, die Regeln am Quelltext festhalten.
nonisolated enum AppSources {
    /// Ordner `Schreibwerk/` des Projekts, vom Ort dieser Datei aus.
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Schreibwerk", isDirectory: true)

    /// `true`, wenn der Quelltext auf diesem Rechner liegt (im Simulator auf dem Mac ja, auf einem Gerät nicht).
    static var isAvailable: Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent("App/TestArguments.swift").path)
    }

    /// Alle Swift-Dateien der App mit ihrem Inhalt.
    ///
    /// - Returns: Pfad ab dem Ordner der App und Zeilen der Datei, nach Pfad geordnet.
    /// - Throws: Fehler des Dateisystems.
    static func files() throws -> [(path: String, lines: [String])] {
        let all = try #require(FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)).compactMap { $0 as? URL }
        // Beide Seiten in derselben Schreibweise: Das Auflisten nennt einen Ordner unter `/tmp` als `/private/tmp`.
        let root = folder.resolvingSymlinksInPath().path + "/"
        return try all.filter { $0.pathExtension == "swift" }
            .map { file in
                let full = file.resolvingSymlinksInPath().path
                let path = try #require(full.hasPrefix(root) ? String(full.dropFirst(root.count)) : nil, "liegt nicht im Ordner der App: \(full)")
                return (path, try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n"))
            }
            .sorted { $0.path < $1.path }
    }

    /// Zeilen mit Quelltext (ohne reine Kommentarzeilen), jede mit der Angabe, ob sie nur in Debug-Bauten gilt.
    ///
    /// Verfolgt werden `#if DEBUG`, `#else` und `#endif`, auch ineinander; andere Bedingungen (`#if targetEnvironment…`)
    /// zählen als eigene Ebene, die an „nur Debug“ nichts ändert.
    ///
    /// - Parameter lines: Zeilen einer Datei.
    /// - Returns: Quelltextzeilen mit ihrer Nummer (ab 1) und `true`, wenn die Zeile nur in Debug-Bauten übersetzt wird.
    static func code(_ lines: [String]) -> [(number: Int, text: String, isDebugOnly: Bool)] {
        var result: [(number: Int, text: String, isDebugOnly: Bool)] = []
        // Je offener Bedingung: `true` = Abschnitt nur für Debug, `false` = nur für Release, `nil` = andere Bedingung.
        var levels: [Bool?] = []
        for (index, line) in lines.enumerated() {
            let text = line.trimmingCharacters(in: .whitespaces)
            if text.hasPrefix("#if") {
                levels.append(text == "#if DEBUG" ? true : nil)
            } else if text.hasPrefix("#else"), let last = levels.indices.last {
                levels[last] = levels[last].map { !$0 }
            } else if text.hasPrefix("#endif"), !levels.isEmpty {
                levels.removeLast()
            } else if !text.isEmpty, !text.hasPrefix("//") {
                result.append((index + 1, text, levels.contains(true)))
            }
        }
        return result
    }
}

@Suite("Testschalter wirken nur in Debug-Bauten (SW-82)")
@MainActor
struct TestArgumentsTests {
    /// Alle Schalter, wie ein Oberflächentest sie setzt.
    static let switches = [
        "Schreibwerk", "-UITestStorage", "fresh", "-UITestAuthentication", "ok", "-UITestNoticeSeconds", "25", "-UITestToolbarWidth", "330"
    ]

    @Test("Debug-Bau: Schalter und ihre Werte sind lesbar; fehlt der Wert oder der Schalter, gibt es keinen")
    func debugBuild() {
        #expect(TestArguments.isDebugBuild, "die Tests laufen im Debug-Bau")
        let arguments = TestArguments(Self.switches)
        #expect(arguments.values == Self.switches)
        #expect(arguments.contains("-UITestStorage") && !arguments.contains("-UITestAnderes"))
        #expect(arguments.value(of: "-UITestStorage") == "fresh")
        #expect(arguments.value(of: "-UITestToolbarWidth") == "330", "der letzte Schalter hat seinen Wert")
        #expect(arguments.value(of: "330") == nil, "nach dem letzten Argument folgt nichts")
        #expect(arguments.value(of: "-UITestAnderes") == nil)
        let literal: TestArguments = ["-UITestStorage", "keep"]
        #expect(literal == TestArguments(["-UITestStorage", "keep"]))
        #expect(!TestArguments.current.contains("-UITestStorage"), "der Testlauf selbst startet die App ohne Schalter")
    }

    @Test("Release-Bau: Die Argumente liefern nichts – Ablageordner, Einstellungen, Sperre und alle übrigen Schalter bleiben unberührt")
    func releaseBuild() async throws {
        let release = TestArguments(Self.switches, isDebugBuild: false)
        #expect(release.values.isEmpty)
        #expect(!release.contains("-UITestStorage") && release.value(of: "-UITestStorage") == nil)

        // Ablageordner: nicht der Testordner, und keine Einstellung des Geräts wird zurückgesetzt.
        let defaults = Support.defaults()
        defaults.set(Data("Stiftleiste".utf8), forKey: ToolboxStore.key)
        defaults.set(true, forKey: AppModel.folderChosenKey)
        defaults.set(true, forKey: LockModel.enabledKey)
        defaults.set(LockDelay.oneMinute.rawValue, forKey: LockModel.delayKey)
        let recorder = AccessRecorder()
        #expect(
            StorageLocationResolver.resolve(arguments: release, defaults: defaults, access: recorder.access())
                == .ready(StorageLocation(root: StorageLocationResolver.documentsDirectory(), kind: .appDocuments))
        )
        #expect(defaults.data(forKey: ToolboxStore.key) == Data("Stiftleiste".utf8))
        #expect(defaults.bool(forKey: AppModel.folderChosenKey))
        // Gegenprobe im Debug-Bau: Derselbe Aufruf mit wirksamen Schaltern wählt den Testordner und setzt zurück.
        let debugDefaults = Support.defaults()
        debugDefaults.set(Data("Stiftleiste".utf8), forKey: ToolboxStore.key)
        guard case .ready(let location) = StorageLocationResolver.resolve(arguments: ["-UITestStorage", "keep"], defaults: debugDefaults) else {
            Issue.record("Testordner nicht gefunden")
            return
        }
        #expect(location.kind == .uiTest)

        // Sperre: bleibt eingeschaltet, mit ihrer Verzögerung; kein vorgegebener Ausweis.
        let lock = LockModel(defaults: defaults, arguments: release)
        #expect(lock.isEnabled && lock.delay == .oneMinute, "kein Startargument führt an der Sperre vorbei")
        #expect(LockModel.scriptedAuthenticator(release) == nil)
        #expect(LockModel.scriptedAuthenticator(TestArguments(Self.switches)) != nil)
        #expect(ScriptedAuthenticator.fromArguments(release) == nil)

        // Die übrigen Schalter.
        #expect(StorageTiming(arguments: release) == StorageTiming())
        #expect(StorageTiming(arguments: TestArguments(Self.switches)).notice == .seconds(25))
        #expect(PenToolbar.testWidthLimit(release) == nil)
        #expect(PenToolbar.testWidthLimit(TestArguments(Self.switches)) == 330)
        #expect(HandTouch.testRadius(TestArguments(Self.switches + ["-UITestFingerRadius", "52"], isDebugBuild: false)) == nil)
        #expect(HandTouch.testRadius(TestArguments(Self.switches + ["-UITestFingerRadius", "52"])) == 52)
        #expect(!DemoContent.isRequested(TestArguments(["-UITestStorage", "demo"], isDebugBuild: false)))

        // Der App-Zustand als Ganzes: Mit den Schaltern eines Oberflächentests beginnt er im Release-Bau im Ordner der App.
        let app = AppModel(arguments: release, defaults: defaults, access: recorder.access())
        #expect(app.lock.isEnabled)
        #expect(recorder.started == 0)
    }

    @Test("Keine andere Datei der App liest die Startargumente", .enabled(if: AppSources.isAvailable, "braucht den Quelltext des Projekts auf dem Rechner"))
    func singleReader() throws {
        let files = try AppSources.files()
        #expect(files.count > 100, "der Quelltext der App ist gefunden (\(files.count) Dateien)")
        var readers: [String] = []
        for file in files {
            for line in AppSources.code(file.lines)
            where line.text.contains("ProcessInfo.processInfo.arguments") || line.text.contains("CommandLine.arguments")
                || line.text.contains("ProcessInfo().arguments") {
                readers.append("\(file.path):\(line.number)")
            }
        }
        #expect(readers.count == 1, "genau eine Stelle liest die Startargumente: \(readers)")
        #expect(readers.first?.hasPrefix("App/TestArguments.swift:") == true, "\(readers)")
    }

    @Test("Der vorgegebene Ausweis steht im Quelltext nur in Abschnitten für Debug-Bauten", .enabled(if: AppSources.isAvailable, "braucht den Quelltext des Projekts auf dem Rechner"))
    func scriptedAuthenticatorIsDebugOnly() throws {
        var mentions = 0
        var outside: [String] = []
        for file in try AppSources.files() {
            for line in AppSources.code(file.lines) where line.text.contains("ScriptedAuthenticator") {
                mentions += 1
                if !line.isDebugOnly {
                    outside.append("\(file.path):\(line.number)")
                }
            }
        }
        #expect(mentions >= 4, "Typ, Vorgaben und Aufruf sind gefunden (\(mentions) Zeilen)")
        #expect(outside.isEmpty, "außerhalb von #if DEBUG: \(outside)")

        // Die Zuordnung der Abschnitte selbst: Debug, Release und andere Bedingungen, auch ineinander.
        let sample = [
            "let a = 1", "#if DEBUG", "let b = 2", "#if targetEnvironment(simulator)", "let c = 3", "#else", "let d = 4", "#endif",
            "#else", "let e = 5", "#endif", "// let f = 6", "", "#if os(iOS)", "let g = 7", "#endif"
        ]
        let code = AppSources.code(sample)
        #expect(code.map(\.text) == ["let a = 1", "let b = 2", "let c = 3", "let d = 4", "let e = 5", "let g = 7"])
        #expect(code.map(\.isDebugOnly) == [false, true, true, true, false, false])
        #expect(code.map(\.number) == [1, 3, 5, 7, 10, 15])
    }
}
