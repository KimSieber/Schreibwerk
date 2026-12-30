//
//  CleanupTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1, SW-79)
//
//  Zweck: Prüft, dass nichts liegen oder offen bleibt, was nicht mehr
//  gebraucht wird: der Zugriff auf einen gewählten Ablageordner (höchstens
//  einer, beim Wechsel endet der vorige), die Anmeldung von `PowerState`
//  beim System, die Zeitgeber der Zeichenflächen und die Ordner
//  exportierter PDF-Dateien.
//
//  Abhängigkeiten: Testing, Foundation, PencilKit, UIKit, SchreibwerkKern,
//  Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

/// Zeichnet auf, auf welche Ordner ein Zugriff begonnen und beendet wurde.
nonisolated final class AccessRecorder: @unchecked Sendable {
    /// Sperre für die Listen.
    private let lock = NSLock()
    /// Ordner, auf die ein Zugriff begonnen wurde, in der Reihenfolge der Aufrufe.
    private var startedFolders: [URL] = []
    /// Ordner, auf die ein Zugriff beendet wurde.
    private var stoppedFolders: [URL] = []
    /// `false`: Das System gewährt keinen Zugriff, der wieder abzugeben wäre (Ordner im Bereich der App).
    private let grants: Bool

    /// Legt die Aufzeichnung an.
    ///
    /// - Parameter grants: ob das System einen Zugriff gewährt.
    init(grants: Bool = true) {
        self.grants = grants
    }

    /// Halter, der statt des Systems diese Aufzeichnung benutzt.
    ///
    /// - Returns: Halter des Zugriffs.
    func access() -> StorageAccess {
        StorageAccess(
            start: { [self] url in
                lock.withLock { startedFolders.append(url) }
                return grants
            },
            stop: { [self] url in
                lock.withLock { stoppedFolders.append(url) }
            }
        )
    }

    /// Anzahl der begonnenen Zugriffe.
    var started: Int {
        lock.withLock { startedFolders.count }
    }

    /// Anzahl der beendeten Zugriffe.
    var stopped: Int {
        lock.withLock { stoppedFolders.count }
    }

    /// Pfade der Ordner, auf die gerade ein Zugriff offen ist.
    var open: [String] {
        lock.withLock {
            var rest = startedFolders.map(\.standardizedFileURL.path)
            for folder in stoppedFolders.map(\.standardizedFileURL.path) {
                if let index = rest.firstIndex(of: folder) {
                    rest.remove(at: index)
                }
            }
            return grants ? rest : []
        }
    }
}

/// Stelle für Meldungen, die mitzählt, wie oft sich jemand abmeldet.
nonisolated final class CountingCenter: NotificationCenter, @unchecked Sendable {
    /// Sperre für den Zähler.
    private let lock = NSLock()
    /// Anzahl der Abmeldungen.
    private var count = 0

    /// Anzahl der Abmeldungen.
    var removed: Int {
        lock.withLock { count }
    }

    /// Zählt die Abmeldung und führt sie aus.
    ///
    /// - Parameter observer: Kennung der Anmeldung.
    override func removeObserver(_ observer: Any) {
        lock.withLock { count += 1 }
        super.removeObserver(observer)
    }
}

/// Besitzer eines Zeitgebers, der zählt, wie oft geprüft wurde.
@MainActor
final class PollProbe {
    /// Anzahl der Prüfungen.
    var checks = 0
}

@Suite("Aufräumen: Zugriffe, Anmeldungen, Zeitgeber und exportierte Dateien (SW-79)", .serialized)
@MainActor
struct CleanupTests {
    @Test("Zugriff auf den Ablageordner: Der Halter führt höchstens einen; der vorige endet, sobald niemand mehr auf dem Ordner arbeitet")
    func storageAccess() {
        let recorder = AccessRecorder()
        let access = recorder.access()
        let first = URL(fileURLWithPath: "/tmp/eins", isDirectory: true)
        let second = URL(fileURLWithPath: "/tmp/zwei", isDirectory: true)
        #expect(access.folder == nil)
        access.hold(first)
        access.hold(first)
        #expect(recorder.started == 1 && recorder.stopped == 0, "derselbe Ordner noch einmal öffnet keinen zweiten Zugriff")
        #expect(access.folder == first)
        access.hold(second)
        #expect(recorder.open == [second.path], "der Zugriff auf den vorigen Ordner ist abgegeben")
        // Wer auf dem Ordner arbeitet, hält den Zugriff fest: Er endet erst mit ihm.
        var working = access.lease
        #expect(working?.folder == second)
        access.hold(first)
        #expect(Set(recorder.open) == [first.path, second.path], "auf dem bisherigen Ordner wird noch gearbeitet")
        working = nil
        #expect(recorder.open == [first.path], "ist die Arbeit zu Ende, endet der Zugriff")
        access.hold(nil)
        #expect(recorder.open.isEmpty && recorder.started == 3 && recorder.stopped == 3)
        #expect(access.folder == nil)
        access.hold(nil)
        #expect(recorder.stopped == 3)

        // Gewährt das System keinen Zugriff (Ordner im Bereich der App), ist auch keiner abzugeben.
        let plain = AccessRecorder(grants: false)
        let none = plain.access()
        none.hold(first)
        #expect(none.folder == nil)
        none.hold(nil)
        #expect(plain.started == 1 && plain.stopped == 0)

        // Der Zugriff des Systems auf einen Ordner der App: nichts zu gewähren, nichts abzugeben.
        let own = Support.emptyDirectory()
        defer { try? FileManager.default.removeItem(at: own) }
        let system = StorageAccess(start: StorageAccess.systemStart, stop: StorageAccess.systemStop)
        system.hold(own)
        system.hold(nil)
        #expect(system.folder == nil)
        // Das Abgeben selbst: ohne gewährten Zugriff ohne Wirkung.
        StorageAccess.systemStop(own)
        #expect(FileManager.default.fileExists(atPath: own.path))
    }

    @Test("Lesezeichen auflösen: „Erneut versuchen“ öffnet keinen weiteren Zugriff; ist der Ordner fort, wird der Zugriff abgegeben")
    func resolveKeepsOneAccess() throws {
        let defaults = Support.defaults()
        let folder = Support.emptyDirectory()
        StorageLocationResolver.remember(try StorageLocationResolver.bookmark(for: folder), defaults: defaults)
        let recorder = AccessRecorder()
        let access = recorder.access()
        for _ in 0..<3 {
            guard case .ready(let location) = StorageLocationResolver.resolve(arguments: [], defaults: defaults, access: access) else {
                Issue.record("Ordner nicht gefunden")
                return
            }
            #expect(location.kind == .custom)
        }
        #expect(recorder.open.count == 1, "vorher kam mit jedem Auflösen ein offener Zugriff hinzu")
        #expect(recorder.started - recorder.stopped == 1)

        try FileManager.default.removeItem(at: folder)
        #expect(StorageLocationResolver.resolve(arguments: [], defaults: defaults, access: access) == .unavailable)
        #expect(recorder.open.isEmpty, "ein Ordner, der nicht erreichbar ist, hält keinen Zugriff")
        defaults.set(Data("kein Lesezeichen".utf8), forKey: StorageLocationResolver.bookmarkKey)
        #expect(StorageLocationResolver.resolve(arguments: [], defaults: defaults, access: access) == .unavailable)
        #expect(recorder.started == recorder.stopped)
    }

    @Test("Ordnerwechsel: Der Zugriff auf den bisherigen Ordner endet, sobald dort keine Arbeit mehr läuft; ein gescheiterter Wechsel lässt ihn bestehen")
    func switchReleasesPreviousFolder() async throws {
        let defaults = Support.defaults()
        let recorder = AccessRecorder()
        let app = AppModel(arguments: ["-UITestStorage", "fresh"], defaults: defaults, access: recorder.access())
        await app.start()
        #expect(recorder.started == 0, "der Testordner liegt im Bereich der App")
        let first = Support.emptyDirectory()
        let second = Support.emptyDirectory()
        await app.useFolder(first)
        #expect(recorder.open == [first.standardizedFileURL.path])
        // Ein geöffnetes Dokument des bisherigen Ordners arbeitet über dessen Dienst weiter: Solange bleibt der Zugriff.
        var working: LibraryService? = try #require(app.library).service
        await app.useFolder(second)
        #expect(app.location?.root.standardizedFileURL.path == second.standardizedFileURL.path)
        #expect(Set(recorder.open) == [first.standardizedFileURL.path, second.standardizedFileURL.path])
        #expect(try await working?.perform { try $0.loadLibrary().notes.count } == 0, "der bisherige Ordner ist weiter erreichbar")
        working = nil
        #expect(
            await SyncSupport.wait { recorder.open == [second.standardizedFileURL.path] },
            "vorher blieb der Zugriff auf jeden früheren Ordner bis zum Ende der App offen"
        )
        await app.useFolder(second)
        #expect(recorder.open == [second.standardizedFileURL.path], "derselbe Ordner noch einmal ändert nichts")

        // Ein Ordner aus einer neueren Version wird abgelehnt: Der bisherige bleibt offen und in Kraft.
        let newer = Support.emptyDirectory()
        let store = LibraryStore(root: newer)
        try store.files.write(Data("{\"formatVersion\":99,\"createdAt\":\"2026-01-01T00:00:00Z\"}".utf8), to: store.paths.marker)
        await app.useFolder(newer)
        #expect(app.location?.root.standardizedFileURL.path == second.standardizedFileURL.path)
        #expect(recorder.open == [second.standardizedFileURL.path])

        // Neustart: ein Zugriff; „Erneut versuchen“ bringt keinen zweiten.
        let again = AccessRecorder()
        let restarted = AppModel(arguments: [], defaults: defaults, access: again.access())
        await restarted.start()
        await restarted.start()
        #expect(restarted.location?.kind == .custom)
        #expect(again.open == [second.standardizedFileURL.path])
        await restarted.useAppDocuments()
        #expect(restarted.location?.kind == .appDocuments)
        #expect(await SyncSupport.wait { again.open.isEmpty }, "zurück im Ordner der App ist kein Zugriff mehr offen")

        for folder in [first, second, newer] {
            try await Support.remove(folder)
        }
    }

    @Test("Stromsparmodus: Ein Zustand meldet sich beim System ab, sobald es ihn nicht mehr gibt")
    func powerStateRemovesObserver() async {
        let center = CountingCenter()
        var calls = 0
        var state: PowerState? = PowerState(isLowPower: { true }, center: center)
        let listener = state?.addListener { calls += 1 }
        center.post(name: .NSProcessInfoPowerStateDidChange, object: nil)
        #expect(await SyncSupport.wait(seconds: 3) { calls == 1 }, "der Wechsel des Systems kommt an")
        #expect(center.removed == 0)
        state?.removeListener(listener)
        state = nil
        #expect(await SyncSupport.wait(seconds: 3) { center.removed == 1 }, "vorher blieb die Anmeldung für den Rest der Sitzung bestehen")
        center.post(name: .NSProcessInfoPowerStateDidChange, object: nil)
        #expect(calls == 1)
    }

    @Test("Warten auf die Schreibpause: Der Zeitgeber prüft, solange es seinen Besitzer gibt, und endet mit ihm")
    func idlePollEndsWithOwner() async {
        var probe: PollProbe? = PollProbe()
        weak let watched = probe
        let timer = IdlePoll.start(for: probe!) { $0.checks += 1 }
        #expect(await SyncSupport.wait(seconds: 3) { (watched?.checks ?? 0) >= 2 })
        #expect(timer.isValid)
        probe = nil
        #expect(watched == nil)
        #expect(await SyncSupport.wait(seconds: 3) { !timer.isValid }, "vorher lief er ohne Besitzer zehnmal je Sekunde weiter")
    }

    @Test("Blatt: Der Zeitgeber läuft nur, solange etwas wartet; außerhalb des Fensters löst kein langer Druck mehr aus")
    func pageCanvasTimers() async throws {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        let recorder = CanvasRecorder()
        view.delegate = recorder
        let window = Support.host(view)
        defer { window.isHidden = true }
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        view.apply(ToolboxState.standard(), isRulerOn: false, isReadOnly: false)
        view.layoutIfNeeded()
        #expect(view.idleTimer == nil)

        let point = CGPoint(x: 150 * view.canvas.zoomScale, y: 200 * view.canvas.zoomScale)
        view.track(.began, at: point, time: 0)
        var runs = 0
        view.whenIdle { runs += 1 }
        let timer = try #require(view.idleTimer)
        #expect(timer.isValid && runs == 0)
        // Die Fläche verlässt das Fenster, während die Berührung liegt: Der wartende lange Druck ist abgesagt.
        view.willMove(toWindow: nil)
        view.touch.longPressTimerFired()
        #expect(recorder.longPresses.isEmpty && !view.touch.didLongPress)
        // Was auf die Schreibpause wartet, geht dabei nicht verloren.
        view.track(.ended, at: point, time: 0.1)
        #expect(await SyncSupport.wait(seconds: 3) { runs == 1 })
        #expect(view.idleTimer == nil && !timer.isValid)
    }

    @Test("Whiteboard: Der Zeitgeber läuft nur, solange etwas wartet; außerhalb des Fensters löst kein langer Druck mehr aus")
    func boardCanvasTimers() async throws {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        view.apply(ToolboxStore(defaults: Support.defaults()).state, isRulerOn: false, isReadOnly: false)
        #expect(view.idleTimer == nil)

        let point = BoardSupport.contentPoint(CGPoint(x: 40, y: 40), in: view)
        view.track(.began, at: point, time: 10)
        var runs = 0
        view.whenIdle { runs += 1 }
        let timer = try #require(view.idleTimer)
        #expect(timer.isValid && runs == 0)
        view.willMove(toWindow: nil)
        view.touch.longPressTimerFired()
        #expect(recorder.longPresses.isEmpty && !view.touch.didLongPress)
        view.track(.ended, at: point, time: 10.1)
        #expect(await SyncSupport.wait(seconds: 3) { runs == 1 })
        #expect(view.idleTimer == nil && !timer.isValid)
    }

    @Test("Exportierte Dateien: Der Ordner verschwindet nach dem Teilen; beim Start wird entfernt, was liegen geblieben ist")
    func exportFiles() throws {
        let base = Support.emptyDirectory()
        defer { try? FileManager.default.removeItem(at: base) }
        let files = FileManager.default
        let first = try ExportFiles.makeFolder(in: base).appendingPathComponent("Eins.pdf")
        let second = try ExportFiles.makeFolder(in: base).appendingPathComponent("Zwei.pdf")
        let other = base.appendingPathComponent("Andere", isDirectory: true).appendingPathComponent("Drei.pdf")
        try files.createDirectory(at: other.deletingLastPathComponent(), withIntermediateDirectories: true)
        for file in [first, second, other] {
            try Data("pdf".utf8).write(to: file)
        }
        #expect(first.deletingLastPathComponent().lastPathComponent.hasPrefix(ExportFiles.prefix))
        #expect(first.deletingLastPathComponent() != second.deletingLastPathComponent())

        ExportFiles.discard(first)
        #expect(!files.fileExists(atPath: first.deletingLastPathComponent().path), "der Ordner des Exports ist entfernt")
        #expect(files.fileExists(atPath: second.path))
        ExportFiles.discard(first)
        ExportFiles.discard(other)
        #expect(files.fileExists(atPath: other.path), "was kein Export ist, bleibt unberührt")

        #expect(ExportFiles.clearAll(in: base) == 1)
        #expect(try files.contentsOfDirectory(atPath: base.path) == ["Andere"])
        #expect(ExportFiles.clearAll(in: base) == 0)
        #expect(ExportFiles.clearAll(in: base.appendingPathComponent("gibt es nicht")) == 0)

        // Der Export einer Notiz liegt in einem solchen Ordner und lässt sich so wieder entfernen.
        let exported = try PDFExporter.write([], title: "Aufräumen")
        #expect(files.fileExists(atPath: exported.path))
        #expect(exported.deletingLastPathComponent().lastPathComponent.hasPrefix(ExportFiles.prefix))
        ExportFiles.discard(exported)
        #expect(!files.fileExists(atPath: exported.deletingLastPathComponent().path))
    }
}
