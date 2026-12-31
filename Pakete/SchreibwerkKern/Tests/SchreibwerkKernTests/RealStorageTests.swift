//
//  RealStorageTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//
//  Zweck: Zwischenprüfung auf dem Mac gegen einen echten Ablageordner beim
//  Cloud-Anbieter (Auftrag 0.4, Abschnitt 3.7). Der Test läuft nur über
//  `Werkzeuge/Pruefung/echtablage_pruefen.sh`, das den Ordner in der
//  Umgebungsvariable `SCHREIBWERK_ECHTABLAGE` nennt; ohne die Variable tut
//  er nichts. Er arbeitet mit dem echten Dateizugriff (`DiskBackend`,
//  höchste Stufe des Auffrischens) und ausschließlich mit eigenen
//  Probedokumenten: Vorhandene Notizen werden gelesen, nie geändert; am
//  Ende ist jede Datei, die vorher da war, unverändert, und die Proben
//  sind wieder gelöscht.
//
//  Abgrenzung: Belegt werden Lesen, Erkennen und Übernehmen am echten
//  Ordner. Der Transport zwischen iPad und iPhone lässt sich auf dem Mac
//  nicht belegen; ein zweites Gerät wird durch einen zweiten, getrennten
//  Dateizugriff ohne Auffrischen ersetzt.
//
//  Abhängigkeiten: Foundation, Testing, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Zwischenprüfung: Leseweg gegen einen echten Ablageordner")
struct RealStorageTests {
    /// Stand aller Dateien unter einem Ordner (ohne versteckte Dateien und ohne das Abgleichprotokoll).
    ///
    /// - Parameter root: Wurzel der Ablage.
    /// - Returns: Größe und Inhalt je Pfad relativ zur Wurzel.
    private func snapshot(of root: URL) -> [String: Data] {
        var result: [String: Data] = [:]
        let base = root.standardizedFileURL.path
        let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])
        while let url = walker?.nextObject() as? URL {
            let path = String(url.standardizedFileURL.path.dropFirst(base.count))
            if !path.hasPrefix("/" + SyncLog.directoryName), (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true {
                result[path] = try? Data(contentsOf: url)
            }
        }
        return result
    }

    /// Misst die Dauer eines Aufrufs.
    ///
    /// - Parameter work: Aufruf.
    /// - Returns: Ergebnis und Dauer in Millisekunden.
    /// - Throws: Fehler des Aufrufs.
    private func timed<T>(_ work: () throws -> T) rethrows -> (value: T, milliseconds: Int) {
        let start = Date()
        let value = try work()
        return (value, Int(Date().timeIntervalSince(start) * 1000))
    }

    @Test("Echte Ablage: vollständig lesen, eine Probe von außen erkennen und übernehmen, nichts Vorhandenes ändern")
    func realStorage() throws {
        guard let path = ProcessInfo.processInfo.environment["SCHREIBWERK_ECHTABLAGE"] else {
            return
        }
        let root = URL(fileURLWithPath: path, isDirectory: true)
        try #require(FileManager.default.fileExists(atPath: root.appendingPathComponent(StoragePaths.markerName).path), "der Ordner ist keine Ablage")
        let before = snapshot(of: root)
        let hints = FolderHints(limit: 48)
        let settings = RefreshSettings()
        #expect(settings.level == .highest)
        let store = LibraryStore(root: root, files: FileAccess(backend: DiskBackend(hints: hints), settings: settings))
        // Das „andere Gerät“: eigener Dateizugriff, ohne Auffrischen und ohne gemeinsames Gedächtnis.
        let outside = LibraryStore(root: root, files: FileAccess(settings: RefreshSettings(level: .plain)))

        // 1. Die Ablage wird angenommen und vollständig gelesen.
        #expect(try store.prepare(now: Date()).formatVersion == StorageFormat.current)
        let first = try timed { try store.loadLibrary() }
        let documents = try [store.paths.notes, store.paths.boards].flatMap { directory in
            try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { UUID(uuidString: $0) != nil }
        }
        #expect(first.value.notes.count + first.value.pending.count + first.value.unreadable.count == documents.count)
        #expect(first.value.unreadable.isEmpty, "nicht lesbar: \(first.value.unreadable)")
        #expect(first.value.pending.isEmpty, "auf dem Mac liegt alles lokal vor")
        let stamps = try timed { try store.librarySweep(restAge: 0).stamps }
        var report = ["Dokumente: \(documents.count), Dateien: \(before.count)", "Bibliothek lesen: \(first.milliseconds) ms, Stände vergleichen: \(stamps.milliseconds) ms"]

        // 2. Eine neue Notiz, die außerhalb dieses Dateizugriffs entsteht, wird am Vergleich der Stände erkannt und gelesen.
        let title = "Abgleichprobe Mac " + SyncLog.timeText(Date())
        let probe = try outside.createNote(kind: .looseNote, title: title, coverColorHex: "#378ADD", now: Date())
        defer { try? FileManager.default.removeItem(at: store.paths.note(probe.id)) }
        let pageID = probe.pageIDs[0]
        let seen = try timed { try store.librarySweep(restAge: 0).stamps }
        #expect(seen.value != stamps.value, "der neue Ordner fällt beim Vergleich auf")
        #expect(try store.loadLibrary().notes.contains { $0.id == probe.id && $0.title == title })
        report.append("Neue Notiz erkannt nach: \(seen.milliseconds) ms")

        // 3. Eine Änderung in der geöffneten Notiz – geänderte Seite, neue Seite – wird erkannt und gelesen.
        let open = try store.noteStamps(probe.id, focus: pageID)
        try outside.saveDrawing(Data("Strich".utf8), noteID: probe.id, pageID: pageID)
        let added = try outside.addPage(to: probe.id, now: Date()).page
        let changed = try timed { try store.noteStamps(probe.id, focus: pageID) }
        #expect(changed.value != open)
        #expect(try store.loadDrawing(noteID: probe.id, pageID: pageID) == Data("Strich".utf8))
        #expect(try store.loadNote(probe.id).pageIDs == [pageID, added.id])
        #expect(try store.files.isPresent(store.paths.page(probe.id, added.id), maxAge: 0), "die neue Seite ist vorhanden, nicht nur genannt")
        report.append("Änderung in der Notiz erkannt nach: \(changed.milliseconds) ms")

        // 4. Löschen von außen: Die Notiz fehlt – und gilt nicht als „noch nicht geladen“.
        try outside.deleteNote(probe.id)
        #expect(try !store.files.isPresent(store.paths.noteFile(probe.id), maxAge: 0))
        let last = try store.loadLibrary()
        #expect(!last.notes.contains { $0.id == probe.id } && last.pending.isEmpty && last.unreadable.isEmpty)
        #expect(try store.librarySweep(restAge: 0).stamps == stamps.value, "nach dem Löschen der Probe ist der Stand der alte")

        // 5. Nichts Vorhandenes wurde geändert; die Probe ist fort.
        #expect(snapshot(of: root) == before, "jede Datei der Ablage ist unverändert")
        print("ECHTABLAGE: " + report.joined(separator: "; "))
    }
}
