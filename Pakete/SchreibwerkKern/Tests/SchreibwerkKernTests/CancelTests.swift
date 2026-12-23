//
//  CancelTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.2, SW-56)
//
//  Zweck: Tests zum Abbrechen laufender Dateizugriffe, wenn im Hintergrund
//  die Frist des Systems abläuft: Wer auf die Freigabe einer Datei wartet,
//  bekommt „noch nicht geladen“ – beim Lesen, beim Lesen mehrerer Dateien
//  und beim Schreiben –, und die Datei bleibt unverändert.
//
//  Abhängigkeiten: Testing, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

/// Beobachter, der eine Datei nicht freigibt – so wartet ein koordinierter Zugriff, bis er abgebrochen wird.
private final class HoldingPresenter: NSObject, NSFilePresenter, @unchecked Sendable {
    let presentedItemURL: URL?
    let presentedItemOperationQueue = OperationQueue()
    /// Sperre für die zurückgehaltenen Freigaben.
    private let lock = NSLock()
    /// Zurückgehaltene Freigaben.
    private var held: [() -> Void] = []

    /// Legt den Beobachter an.
    ///
    /// - Parameter url: Datei, die er nicht freigibt.
    init(url: URL) {
        presentedItemURL = url
        super.init()
    }

    /// Hält die Freigabe für ein Lesen zurück.
    func relinquishPresentedItem(toReader reader: @escaping @Sendable ((@Sendable () -> Void)?) -> Void) {
        lock.withLock { held.append { reader(nil) } }
    }

    /// Hält die Freigabe für ein Schreiben zurück.
    func relinquishPresentedItem(toWriter writer: @escaping @Sendable ((@Sendable () -> Void)?) -> Void) {
        lock.withLock { held.append { writer(nil) } }
    }

    /// Gibt alles frei, was zurückgehalten wurde.
    func release() {
        let waiting = lock.withLock { () -> [() -> Void] in
            defer { held = [] }
            return held
        }
        waiting.forEach { $0() }
    }
}

/// Tests zum Abbrechen koordinierter Zugriffe.
@Suite("Abbrechen laufender Dateizugriffe", .serialized)
struct CancelTests {
    /// Führt einen Zugriff aus, der an der zurückgehaltenen Datei wartet, und bricht ihn ab.
    ///
    /// - Parameter work: Zugriff auf die Datei.
    /// - Returns: Fehler des Zugriffs oder `nil`, und der Inhalt der Datei danach.
    private func cancelled(_ work: @escaping @Sendable (DiskBackend, URL) throws -> Void) async throws -> (error: Error?, content: String) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("a.txt")
        try Data("alt".utf8).write(to: file)
        let presenter = HoldingPresenter(url: file)
        NSFileCoordinator.addFilePresenter(presenter)
        defer {
            presenter.release()
            NSFileCoordinator.removeFilePresenter(presenter)
        }
        // Eigenes Verzeichnis: Andere Tests, die gleichzeitig laufen, bleiben unberührt.
        let active = ActiveCoordinations()
        let running = Task.detached { () -> Error? in
            do {
                try work(DiskBackend(hints: FolderHints(), active: active), file)
                return nil
            } catch {
                return error
            }
        }
        for _ in 0..<200 where active.count == 0 {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(active.count > 0, "der Zugriff wartet auf die Freigabe")
        try await Task.sleep(for: .milliseconds(200))
        active.cancelAll()
        let error = await running.value
        return (error, String(decoding: (try? Data(contentsOf: file)) ?? Data(), as: UTF8.self))
    }

    @Test("Schreiben: abgebrochen heißt „noch nicht geladen“, die Datei bleibt, wie sie war")
    func write() async throws {
        let result = try await cancelled { backend, url in try backend.write(Data("neu".utf8), to: url) }
        #expect(result.error.map(StorageError.isNotLoaded) == true, "\(String(describing: result.error))")
        #expect(result.content == "alt")
    }

    @Test("Lesen einer und mehrerer Dateien: abgebrochen heißt „noch nicht geladen“")
    func read() async throws {
        let one = try await cancelled { backend, url in _ = try backend.read(url, deadline: 10) }
        #expect(one.error.map(StorageError.isNotLoaded) == true, "\(String(describing: one.error))")
        let many = try await cancelled { backend, url in _ = try backend.readAll([url], deadline: 10).first?.get() }
        #expect(many.error.map(StorageError.isNotLoaded) == true, "\(String(describing: many.error))")
        let copied = try await cancelled { backend, url in try backend.copy(from: url, to: url.appendingPathExtension("kopie")) }
        #expect(copied.error.map(StorageError.isNotLoaded) == true, "\(String(describing: copied.error))")
    }

    @Test("Ein beendeter Zugriff steht nicht mehr im Verzeichnis")
    func bookkeeping() throws {
        let list = ActiveCoordinations()
        let coordinator = NSFileCoordinator(filePresenter: nil)
        list.begin(coordinator)
        #expect(list.count == 1)
        list.cancelAll()
        list.end(coordinator)
        #expect(list.count == 0)
        #expect(DiskBackend.isCancelled(CocoaError(.userCancelled)) && !DiskBackend.isCancelled(CocoaError(.fileNoSuchFile)))
    }

    @Test("Viele Zugriffe zugleich aus Aufgaben: Jeder bekommt seinen Thread, keiner läuft in die Frist")
    func manyAtOnce() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Viele-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let urls = (0 ..< 120).map { folder.appendingPathComponent("\($0).txt") }
        for url in urls {
            try Data(url.lastPathComponent.utf8).write(to: url)
        }
        let backend = DiskBackend()
        let start = ContinuousClock.now
        let loaded = await withTaskGroup(of: Bool.self) { group in
            for (index, url) in urls.enumerated() {
                // Zwei Dringlichkeiten zugleich, wie Vorschaubilder neben dem Lesen der Bibliothek.
                group.addTask(priority: index < 60 ? .utility : .userInitiated) {
                    let single = try? backend.read(url, deadline: 5)
                    let several = backend.readAll([url], deadline: 5).first.flatMap { try? $0.get() }
                    return single == Data(url.lastPathComponent.utf8) && several == single
                }
            }
            return await group.reduce(into: 0) { $0 += $1 ? 1 : 0 }
        }
        #expect(loaded == urls.count)
        #expect(ContinuousClock.now - start < .seconds(4), "niemand wartet auf einen Thread")
    }
}
