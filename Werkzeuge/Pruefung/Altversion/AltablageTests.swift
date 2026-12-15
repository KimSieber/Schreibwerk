//
//  AltablageTests.swift
//  Schreibwerk – Prüfwerkzeug, gehört zu keinem Ziel des Projekts
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//
//  Zweck: Mittlerer Schritt der Gegenprobe zum Dateiformat. Die Datei wird
//  von `Werkzeuge/Pruefung/altversion_pruefen.sh` in die Tests des Kerns
//  einer älteren Marke (`v0.2`) kopiert und dort ausgeführt – sie benutzt
//  deshalb nur, was es in 0.2 schon gab. Geprüft wird, dass die ältere
//  Version eine Ablage mit Whiteboard annimmt (Formatversion 1), die
//  Fläche übergeht und bei allem, was sie mit der Ablage tun kann, keine
//  Datei der Fläche ändert.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern (Stand 0.2).
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Gegenprobe: ältere Version mit einer Ablage von 0.3")
struct AltablageTests {
    /// Inhalt aller Dateien unter einem Ordner, nach Pfad.
    ///
    /// - Parameter directory: Ordner.
    /// - Returns: Dateiinhalt je Pfad relativ zum Ordner.
    private func snapshot(of directory: URL) -> [String: Data] {
        var result: [String: Data] = [:]
        let base = directory.standardizedFileURL.path
        let walker = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: [.isRegularFileKey])
        while let url = walker?.nextObject() as? URL {
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true {
                result[String(url.standardizedFileURL.path.dropFirst(base.count))] = try? Data(contentsOf: url)
            }
        }
        return result
    }

    @Test("Die ältere Version nimmt die Ablage an, übergeht das Whiteboard und ändert keine seiner Dateien")
    func olderVersionLeavesBoardsAlone() throws {
        guard let path = ProcessInfo.processInfo.environment["SCHREIBWERK_ALTABLAGE"] else {
            Issue.record("SCHREIBWERK_ALTABLAGE ist nicht gesetzt – die Gegenprobe läuft über altversion_pruefen.sh")
            return
        }
        let root = URL(fileURLWithPath: path, isDirectory: true)
        let boards = root.appendingPathComponent("Flaechen", isDirectory: true)
        let before = snapshot(of: boards)
        #expect(before.count >= 7, "die Ablage enthält ein Whiteboard mit Kachel, Element, Anhang, Vorschau und Konfliktkopie")
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let store = LibraryStore(root: root)

        // Öffnen: keine Meldung „neueres Format“.
        let marker = try store.prepare(now: now)
        #expect(marker.formatVersion == 1)

        // Bibliothek: Das Whiteboard erscheint nicht – auch nicht als unlesbarer Eintrag.
        let library = try store.loadLibrary()
        #expect(library.notes.map(\.title) == ["Heft"])
        #expect(library.folders.map(\.name) == ["Projekte"])
        #expect(library.unreadable.isEmpty)

        // Konfliktkopien: Die Kopie in der Fläche bleibt liegen.
        let resolver = ConflictResolver(store: store) { primary, other in primary + other }
        let report = try resolver.resolveAll(now: now)
        #expect(report.resolved == 0 && report.unresolved == 0)

        // Alles, was die ältere Version mit der Bibliothek tun kann.
        let note = try #require(library.notes.first)
        let folder = try #require(library.folders.first)
        let added = try store.createNote(kind: .looseNote, title: "Zettel", coverColorHex: "#378ADD", folderID: folder.id, now: now)
        let page = try store.addPage(to: added.id, now: now).page
        try store.saveDrawing(Data("neu".utf8), noteID: added.id, pageID: page.id)
        let copy = try store.duplicateNote(note.id, title: "Heft 2", now: now)
        _ = try store.setTrashed(copy.id, trashed: true, now: now)
        try store.deleteNote(copy.id)
        _ = try store.updateNote(note.id, now: now) { $0.title = "Heft, umbenannt" }
        _ = try store.reconcilePages(noteID: note.id, now: now)
        _ = try store.removeUnusedAttachments(noteID: note.id)
        // Der Ordner, in dem auch das Whiteboard liegt, wird gelöscht.
        try store.deleteFolder(folder.id, now: now)
        #expect(try store.loadLibrary().folders.isEmpty)
        #expect(try store.loadLibrary().unreadable.isEmpty)

        #expect(snapshot(of: boards) == before, "keine Datei der Fläche wurde geändert, gelöscht oder ergänzt")

        // Umzug der Ablage: Die ältere Version nimmt die Flächen nicht mit (bekannte Grenze); die Quelle bleibt vollständig.
        let target = FileManager.default.temporaryDirectory.appendingPathComponent("Altablage-Ziel-" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: target) }
        _ = try store.copyLibrary(to: LibraryStore(root: target), now: now)
        #expect(!FileManager.default.fileExists(atPath: target.appendingPathComponent("Flaechen").path))
        #expect(snapshot(of: boards) == before)

        try Data().write(to: root.appendingPathComponent("altversion-fertig"))
    }
}
