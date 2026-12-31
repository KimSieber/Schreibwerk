//
//  EnergyMeasureTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.5, SW-65)
//
//  Zweck: Messung zum Energieverbrauch – Dateizugriffe und Prozessorzeit je
//  Minute bei offener, unberührter Notiz, beim Schreiben und in der
//  Bibliothek; für die unberührte Notiz und die Bibliothek je zwei Minuten,
//  weil die Nachschau nach dem Öffnen in die erste fällt (seit 0.7). Läuft
//  nur auf Verlangen (Umgebungsvariable `MESSUNG`, beim Aufruf von
//  xcodebuild als `TEST_RUNNER_MESSUNG=1`), weil sie fünf Minuten dauert;
//  die Ergebnisse stehen im Protokoll des Laufs. Die Datei kommt ohne Neues
//  aus, damit sie auch mit einer älteren Marke misst.
//
//  Abgrenzung: Die Grenze für den Ruhezustand hält StorageCheckTests fest.
//
//  Abhängigkeiten: Testing, PencilKit, SchreibwerkKern, Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
@testable import Schreibwerk

/// Zählt die Zugriffe auf das Dateisystem.
final class CountingBackend: FileBackend, @unchecked Sendable {
    /// Der wirkliche Zugriff.
    private let disk = DiskBackend(hints: FolderHints())
    /// Sperre für die Zähler.
    private let lock = NSLock()
    /// Zahl der Zugriffe je Art.
    private var counts: [String: Int] = [:]

    /// Legt den Zähler an.
    init() {}

    /// Zahl aller Zugriffe je Art seit dem letzten Aufruf; danach beginnt die Zählung neu.
    ///
    /// - Returns: Zugriffe je Art.
    func take() -> [String: Int] {
        lock.withLock {
            defer { counts = [:] }
            return counts
        }
    }

    /// Zählt einen Zugriff.
    ///
    /// - Parameter kind: Art.
    private func count(_ kind: String) {
        lock.withLock { counts[kind, default: 0] += 1 }
    }

    /// Zählt ein Auflisten.
    func entries(in directory: URL) -> [FileEntry]? {
        count("auflisten")
        return disk.entries(in: directory)
    }

    /// Zählt ein Nachsehen.
    func entry(_ url: URL) -> FileEntry? {
        count("nachsehen")
        return disk.entry(url)
    }

    /// Zählt ein Auffrischen.
    func refresh(_ directory: URL, level: RefreshLevel, deadline: TimeInterval) -> RefreshOutcome {
        count("auffrischen")
        return disk.refresh(directory, level: level, deadline: deadline)
    }

    /// Zählt ein Lesen.
    func read(_ url: URL, deadline: TimeInterval) throws -> Data {
        count("lesen")
        return try disk.read(url, deadline: deadline)
    }

    /// Zählt ein Lesen mehrerer Dateien in einem Zug.
    func readAll(_ urls: [URL], deadline: TimeInterval) -> [Result<Data, Error>] {
        count("lesen")
        return disk.readAll(urls, deadline: deadline)
    }

    /// Zählt ein Schreiben.
    func write(_ data: Data, to url: URL) throws {
        count("schreiben")
        try disk.write(data, to: url)
    }

    /// Legt einen Ordner an; das zählt nicht.
    func createDirectory(_ url: URL) throws {
        try disk.createDirectory(url)
    }

    /// Zählt ein Löschen als Schreiben.
    func remove(_ url: URL) throws {
        count("schreiben")
        try disk.remove(url)
    }

    /// Zählt ein Kopieren als Schreiben.
    func copy(from source: URL, to destination: URL) throws {
        count("schreiben")
        try disk.copy(from: source, to: destination)
    }

    /// Zählt ein Kopieren im Ganzen als Schreiben.
    func copyWhole(from source: URL, to destination: URL) throws {
        count("schreiben")
        try disk.copyWhole(from: source, to: destination)
    }

    /// Zählt das Holen einer großen Datei als Lesen.
    func fetch(_ url: URL, to local: URL?, deadline: TimeInterval, control: TransferControl) throws {
        count("lesen")
        try disk.fetch(url, to: local, deadline: deadline, control: control)
    }

    /// Zählt das Setzen des Zeitpunkts als Schreiben.
    func setModificationDate(_ date: Date, of url: URL) throws {
        count("schreiben")
        try disk.setModificationDate(date, of: url)
    }
}

/// Messung von Dateizugriffen und Prozessorzeit.
@Suite("Messung zum Energieverbrauch", .serialized, .enabled(if: ProcessInfo.processInfo.environment["MESSUNG"] != nil))
struct EnergyMeasureTests {
    /// Prozessorzeit des Prozesses.
    ///
    /// - Returns: Sekunden im Programm und im System.
    static func cpuTime() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        let user = Double(usage.ru_utime.tv_sec) + Double(usage.ru_utime.tv_usec) / 1_000_000
        let system = Double(usage.ru_stime.tv_sec) + Double(usage.ru_stime.tv_usec) / 1_000_000
        return user + system
    }

    /// Legt eine Ablage mit 12 Dokumenten an, darunter ein Notizbuch mit 12 beschriebenen Seiten.
    ///
    /// - Returns: Zähler, Dienst und Kennung des Notizbuchs.
    private func makeStorage() async throws -> (backend: CountingBackend, service: LibraryService, note: UUID) {
        let backend = CountingBackend()
        let root = Support.emptyDirectory()
        let store = LibraryStore(
            root: root, files: FileAccess(backend: backend, settings: RefreshSettings(level: .highest)),
            previewLedger: PreviewLedger(directory: Support.emptyDirectory()), removalLedger: RemovalLedger(directory: Support.emptyDirectory())
        )
        let time = Date()
        try store.prepare(now: time)
        var note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: time)
        for _ in 1..<12 {
            note = try store.addPage(to: note.id, now: time).note
        }
        let data = PKDrawing(strokes: [Support.stroke([CGPoint(x: 20, y: 20), CGPoint(x: 220, y: 60)])]).dataRepresentation()
        for page in note.pageIDs {
            try store.saveDrawing(data, noteID: note.id, pageID: page)
            try store.saveRecognizedText("Text", noteID: note.id, pageID: page)
        }
        for index in 0..<11 {
            _ = try store.createNote(kind: .looseNote, title: "Zettel \(index)", coverColorHex: "#378ADD", now: time)
        }
        return (backend, LibraryService(store: store), note.id)
    }

    /// Misst eine Minute lang und schreibt das Ergebnis in das Protokoll.
    ///
    /// - Parameters:
    ///   - name: Bezeichnung der Messung.
    ///   - backend: Zähler.
    ///   - work: was in dieser Minute geschieht.
    private func minute(_ name: String, _ backend: CountingBackend, _ work: () async -> Void) async {
        _ = backend.take()
        let start = Self.cpuTime()
        await work()
        let used = Self.cpuTime() - start
        let counts = backend.take()
        let total = counts.values.reduce(0, +)
        print("MESSUNG \(name): \(total) Zugriffe, \(String(format: "%.2f", used)) s Prozessorzeit, \(counts.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))")
    }

    @Test("Je Minute: Notiz offen und unberührt, beim Schreiben, Bibliothek")
    func measure() async throws {
        let (backend, service, noteID) = try await makeStorage()
        let model = NoteEditorModel(noteID: noteID, service: service, defaults: Support.defaults())
        await model.open()
        try await Task.sleep(for: .seconds(5))
        await minute("Notiz unberührt", backend) {
            try? await Task.sleep(for: .seconds(60))
        }
        // Seit 0.7 fällt in die erste Minute noch die Nachschau nach dem Öffnen; die zweite zeigt den Ruhezustand.
        await minute("Notiz unberührt, zweite Minute", backend) {
            try? await Task.sleep(for: .seconds(60))
        }
        await minute("Notiz beim Schreiben", backend) {
            // Fünf Sekunden schreiben, zwei Sekunden Pause.
            var drawing = model.drawing
            let end = ContinuousClock.now + .seconds(60)
            var step = 0
            while ContinuousClock.now < end {
                drawing.strokes.append(Support.stroke((0..<30).map { CGPoint(x: 40 + $0 * 8, y: 80 + step % 600) }))
                model.drawingChanged(drawing)
                step += 7
                try? await Task.sleep(for: step % 84 == 0 ? .seconds(2) : .milliseconds(420))
            }
        }
        await model.close()
        let library = LibraryModel(service: service, defaults: Support.defaults())
        await library.reload()
        await library.waitForIndexing()
        library.startListening()
        library.checkStorage()
        try await Task.sleep(for: .seconds(5))
        await minute("Bibliothek", backend) {
            try? await Task.sleep(for: .seconds(60))
        }
        await minute("Bibliothek, zweite Minute", backend) {
            try? await Task.sleep(for: .seconds(60))
        }
        library.stopListening()
    }
}
