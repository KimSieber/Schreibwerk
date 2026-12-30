//
//  AltablageTests.swift
//  Schreibwerk – Prüfwerkzeug, gehört zu keinem Ziel des Projekts
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 17.12.2026 (v0.3.2: auch für die Marke v0.3; Abgleichprotokoll und Proben bleiben unberührt)
//  Geändert: 18.12.2026 (v0.3.5: Einbandbild und Bild eines Knotens bleiben unberührt)
//  Geändert: 22.12.2026 (v0.5.6: Lesarten bei Seite und Knoten bleiben unberührt; v0.5.7: ebenso `Dokumente/`; v0.5.8: ebenso `Formen/`; v0.5.9: ebenso `Zettel/`)
//  Geändert: 25.12.2026 (v0.6.1: auch für die Marke v0.6, die PDF-Dokumente schon kennt)
//
//  Zweck: Mittlerer Schritt der Gegenprobe zum Dateiformat. Die Datei wird
//  von `Werkzeuge/Pruefung/altversion_pruefen.sh` in die Tests des Kerns
//  einer älteren Marke (`v0.2`, `v0.3`) kopiert und dort ausgeführt – sie
//  benutzt deshalb nur, was es in 0.2 schon gab. Geprüft wird, dass die
//  ältere Version die Ablage annimmt (Formatversion 1) und bei allem, was
//  sie mit der Ablage tun kann, keine Datei ändert, die sie nicht kennt:
//  für 0.2 die Flächen, für 0.2 und 0.3 den Ordner `Protokoll/`
//  (Abgleichprotokoll und Proben, seit 0.3.2). Die Marke nennt die
//  Umgebungsvariable `SCHREIBWERK_ALTMARKE`.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern (Stand 0.2).
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Gegenprobe: ältere Version mit einer Ablage der aktuellen Version")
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

    @Test("Die ältere Version nimmt die Ablage an, übergeht, was sie nicht kennt, und ändert keine dieser Dateien")
    func olderVersionLeavesBoardsAlone() throws {
        guard let path = ProcessInfo.processInfo.environment["SCHREIBWERK_ALTABLAGE"] else {
            Issue.record("SCHREIBWERK_ALTABLAGE ist nicht gesetzt – die Gegenprobe läuft über altversion_pruefen.sh")
            return
        }
        let root = URL(fileURLWithPath: path, isDirectory: true)
        // Version 0.2 kennt keine Flächen; ab 0.3 gehören sie zur Bibliothek.
        let tag = ProcessInfo.processInfo.environment["SCHREIBWERK_ALTMARKE"] ?? "v0.2"
        let knowsBoards = tag != "v0.2"
        // PDF-Dokumente gehören seit 0.6 zur Bibliothek; ältere Versionen übergehen den Ordner `Dokumente/`.
        let knowsDocuments = !["v0.2", "v0.3", "v0.4", "v0.5.1"].contains(tag)
        let boards = root.appendingPathComponent("Flaechen", isDirectory: true)
        let logs = root.appendingPathComponent("Protokoll", isDirectory: true)
        let before = snapshot(of: boards)
        // Zusätzliche Dateien, die auch 0.5.1 nicht kennt: Lesarten der Handschrift bei Seite und Knoten, Formen auf Seite und Whiteboard, Notizzettel.
        let unknown = { self.snapshot(of: root).filter { file in
            (file.key.contains("/Zettel/") && file.key.contains("/11111111-")) || (file.key.hasSuffix(".lesarten") && file.key.contains("/Flaechen/")) || (file.key.hasSuffix("/lesarten.json") && file.key.contains("/11111111-1111-4111-8111-111111111111/"))
                || (file.key.contains("/Formen/") && (file.key.contains("/11111111-") || file.key.contains("/Flaechen/")))
        } }
        let additions = unknown()
        #expect(additions.count == 9, "die Ablage enthält die Lesarten einer Seite und eines Knotens, zwei Formen und einen Notizzettel mit fünf Dateien")
        let logged = snapshot(of: logs)
        #expect(before.count >= 7, "die Ablage enthält ein Whiteboard mit Kachel, Element, Anhang, Vorschau und Konfliktkopie")
        #expect(logged.count == 5, "die Ablage enthält Tagesdatei, Konfliktkopie und Proben des Abgleichprotokolls")
        let documents = root.appendingPathComponent("Dokumente", isDirectory: true)
        let filed = snapshot(of: documents)
        #expect(filed.count == 3, "die Ablage enthält ein PDF-Dokument mit Beschreibung, Datei und Vorschaubild")
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let store = LibraryStore(root: root)

        // Öffnen: keine Meldung „neueres Format“.
        let marker = try store.prepare(now: now)
        #expect(marker.formatVersion == 1)

        // Bibliothek: Das Whiteboard erscheint nicht – auch nicht als unlesbarer Eintrag.
        let library = try store.loadLibrary()
        #expect(library.notes.map(\.title).sorted() == (knowsDocuments ? ["Altes Heft"] : []) + (knowsBoards ? ["Heft", "Plan", "Tafel"] : ["Heft"]))
        #expect(library.folders.map(\.name) == ["Projekte"])
        #expect(library.unreadable.isEmpty)

        // Konfliktkopien: Die Kopie in der Fläche bleibt liegen.
        let resolver = ConflictResolver(store: store) { primary, other in primary + Data("+".utf8) + other }
        let report = try resolver.resolveAll(now: now)
        #expect(report.resolved == (knowsBoards ? 3 : 0) && report.unresolved == 0)
        #expect(snapshot(of: logs) == logged, "die Konfliktkopie im Protokoll bleibt liegen")

        // Alles, was die ältere Version mit der Bibliothek tun kann.
        let note = try #require(library.notes.first { $0.title == "Heft" })
        let folder = try #require(library.folders.first)
        let added = try store.createNote(kind: .looseNote, title: "Zettel", coverColorHex: "#378ADD", folderID: folder.id, now: now)
        let page = try store.addPage(to: added.id, now: now).page
        try store.saveDrawing(Data("neu".utf8), noteID: added.id, pageID: page.id)
        let copy = try store.duplicateNote(note.id, title: "Heft 2", now: now)
        _ = try store.setTrashed(copy.id, trashed: true, now: now)
        try store.deleteNote(copy.id)
        _ = try store.updateNote(note.id, now: now) { $0.title = "Heft, umbenannt" }
        // Auftrag mit einem Feld, das diese Version nicht kennt (geplante Wochentage, seit 0.7): ändern und schreiben.
        let taskPage = try #require(note.pageIDs.first { (try? store.loadAssignments(noteID: note.id, pageID: $0))?.isEmpty == false })
        var task = try #require(try store.loadAssignments(noteID: note.id, pageID: taskPage).first)
        task.note += ", geändert"
        try store.saveAssignment(task, noteID: note.id, pageID: taskPage)
        _ = try store.reconcilePages(noteID: note.id, now: now)
        _ = try store.removeUnusedAttachments(noteID: note.id)
        // Der Ordner, in dem auch das Whiteboard liegt, wird gelöscht.
        try store.deleteFolder(folder.id, now: now)
        #expect(try store.loadLibrary().folders.isEmpty)
        #expect(try store.loadLibrary().unreadable.isEmpty)

        if !knowsBoards {
            #expect(snapshot(of: boards) == before, "keine Datei der Fläche wurde geändert, gelöscht oder ergänzt")
        }
        #expect(snapshot(of: logs) == logged, "keine Datei des Abgleichprotokolls wurde geändert, gelöscht oder ergänzt")

        // Umzug der Ablage: Die ältere Version nimmt die Flächen nicht mit (bekannte Grenze); die Quelle bleibt vollständig.
        let target = FileManager.default.temporaryDirectory.appendingPathComponent("Altablage-Ziel-" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: target) }
        _ = try store.copyLibrary(to: LibraryStore(root: target), now: now)
        #expect(FileManager.default.fileExists(atPath: target.appendingPathComponent("Flaechen").path) == knowsBoards)
        #expect(!FileManager.default.fileExists(atPath: target.appendingPathComponent("Protokoll").path), "das Protokoll zieht nicht mit um")
        if !knowsBoards {
            #expect(snapshot(of: boards) == before)
        }
        #expect(snapshot(of: logs) == logged)

        // Zusätzliche Dateien seit 0.3.5 (Einbandbild im Ordner der Notiz): unberührt, obwohl die Notiz umbenannt und dupliziert wurde.
        let cover = root.appendingPathComponent("Notizen/11111111-1111-4111-8111-111111111111/einband.jpg")
        #expect((try? Data(contentsOf: cover)) == Data("einband".utf8), "das Einbandbild wurde nicht geändert oder gelöscht")
        // Bild eines Knotens der Mindmap (zusätzliche Datei neben dem Knoten): unberührt.
        let picture = root.appendingPathComponent("Flaechen/55555555-5555-4555-8555-555555555555/Knoten/66666666-6666-4666-8666-666666666666.jpg")
        #expect((try? Data(contentsOf: picture)) == Data("knotenbild".utf8), "das Bild des Knotens wurde nicht geändert oder gelöscht")

        // PDF-Dokumente (seit 0.5.7): unberührt.
        #expect(snapshot(of: documents) == filed, "keine Datei unter Dokumente/ wurde geändert, gelöscht oder ergänzt")
        // Lesarten (seit 0.5.6), Formen (seit 0.5.8) und Notizzettel (seit 0.5.9): unberührt.
        #expect(unknown() == additions, "Lesarten, Formen und Notizzettel wurden nicht geändert oder gelöscht")

        try Data().write(to: root.appendingPathComponent("altversion-fertig"))
    }
}
