//
//  PreviewStateTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.2)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst; v0.3.3: Vermerk des gezeichneten Stands, SW-27)
//
//  Zweck: Prüft, wann das Vorschaubild einer Seite fehlt oder veraltet ist
//  (Regel und Abfrage an der Ablage) und dass ein geschriebenes
//  Vorschaubild nie älter erscheint als die Seite, die es zeigt.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Stand der Vorschaubilder")
struct PreviewStateTests {
    /// Stand einer Datei zu einem festen Zeitpunkt.
    ///
    /// - Parameter seconds: Sekunden nach dem Bezugsdatum.
    /// - Returns: Stand mit diesem Änderungszeitpunkt.
    private func stamp(_ seconds: TimeInterval) -> FileStamp {
        FileStamp(modified: T.at(seconds), size: 10)
    }

    /// Setzt den Änderungszeitpunkt einer Datei.
    ///
    /// - Parameters:
    ///   - date: neuer Änderungszeitpunkt.
    ///   - url: Datei.
    private func touch(_ date: Date, _ url: URL) throws {
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
    }

    @Test("Regel: fehlend oder älter als Beschreibung, Handschrift oder ein Auftrag heißt veraltet")
    func rule() {
        #expect(!PreviewState.needsPreview([:]), "ohne Seite gibt es nichts zu zeichnen")
        #expect(PreviewState.needsPreview(["seite.json": stamp(1)]), "die Vorschau fehlt")
        #expect(!PreviewState.needsPreview(["seite.json": stamp(1), "vorschau.jpg": stamp(1)]), "gleich alt gilt als aktuell")
        #expect(!PreviewState.needsPreview(["seite.json": stamp(1), "zeichnung.data": stamp(2), "vorschau.jpg": stamp(3)]))
        #expect(PreviewState.needsPreview(["seite.json": stamp(4), "zeichnung.data": stamp(2), "vorschau.jpg": stamp(3)]))
        #expect(PreviewState.needsPreview(["seite.json": stamp(1), "zeichnung.data": stamp(4), "vorschau.jpg": stamp(3)]))
        #expect(PreviewState.needsPreview([
            "seite.json": stamp(1), "vorschau.jpg": stamp(3), "Auftraege/\(UUID().uuidString).json": stamp(5),
        ]))
        // Abgeleitete Dateien und Konfliktkopien machen die Vorschau nicht alt.
        #expect(!PreviewState.needsPreview([
            "seite.json": stamp(1), "vorschau.jpg": stamp(3), "text.txt": stamp(9), "rahmen.json": stamp(9),
            "zeichnung (Konfliktkopie).data": stamp(9), "Auftraege/notiz.txt": stamp(9),
        ]))
        #expect(PreviewState.newestSource(["seite.json": stamp(1), "zeichnung.data": stamp(7), "text.txt": stamp(9)]) == T.at(7))
        #expect(PreviewState.newestSource(["vorschau.jpg": stamp(3)]) == nil)
    }

    @Test("Ablage: Seiten mit fehlender oder veralteter Vorschau, in der Reihenfolge der Notiz")
    func pagesNeedingPreview() throws {
        let temp = TempStorage()
        let created = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        _ = try temp.store.addPage(to: created.id, now: T.at(2))
        let (note, third) = try temp.store.addPage(to: created.id, now: T.at(3))
        let ids = note.pageIDs
        #expect(ids.count == 3)
        #expect(temp.store.pagesNeedingPreview(of: note) == ids, "frisch angelegte Seiten haben noch keine Vorschau")

        for pageID in ids {
            try temp.store.savePreview(Data([1]), noteID: note.id, pageID: pageID)
        }
        #expect(temp.store.pagesNeedingPreview(of: note).isEmpty)

        // Seite 2 verliert ihre Vorschau, Seite 3 bekommt später Handschrift.
        try temp.store.files.remove(temp.store.paths.pageItem(StoragePaths.previewFile, note.id, ids[1]))
        try temp.store.saveDrawing(Data([7]), noteID: note.id, pageID: third.id)
        try touch(Date().addingTimeInterval(60), temp.store.paths.pageItem(StoragePaths.drawingFile, note.id, third.id))
        #expect(temp.store.pagesNeedingPreview(of: note) == [ids[1], ids[2]])
        #expect(try temp.store.needsPreview(noteID: note.id, pageID: ids[0]) == false)
        #expect(try temp.store.needsPreview(noteID: note.id, pageID: UUID()) == false, "eine Seite, die es nicht gibt, braucht keine Vorschau")
    }

    @Test("Geschriebene Vorschau ist nie älter als die Seite, auch wenn deren Uhr vorgeht")
    func savedPreviewIsNotOlder() throws {
        let temp = TempStorage()
        let note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let pageID = note.pageIDs[0]
        // Ein anderes Gerät mit vorgehender Uhr hat die Seite geschrieben.
        let ahead = Date().addingTimeInterval(3600)
        try touch(ahead, temp.store.paths.pageItem(StoragePaths.pageFile, note.id, pageID))
        #expect(try temp.store.needsPreview(noteID: note.id, pageID: pageID))
        try temp.store.savePreview(Data([1]), noteID: note.id, pageID: pageID)
        #expect(try !temp.store.needsPreview(noteID: note.id, pageID: pageID), "sonst zeichnete jedes Gerät die Vorschau immer wieder neu")
        let written = try #require(temp.store.files.modificationDate(temp.store.paths.pageItem(StoragePaths.previewFile, note.id, pageID)))
        #expect(abs(written.timeIntervalSince(ahead)) < 1)

        // Ohne vorgehende Uhr bleibt der Zeitpunkt des Schreibens stehen.
        let other = try temp.store.createNote(kind: .looseNote, title: "L", coverColorHex: "#378ADD", now: T.at(2))
        let before = Date().addingTimeInterval(-2)
        try temp.store.savePreview(Data([1]), noteID: other.id, pageID: other.pageIDs[0])
        let plain = try #require(temp.store.files.modificationDate(temp.store.paths.pageItem(StoragePaths.previewFile, other.id, other.pageIDs[0])))
        #expect(plain > before && plain < Date().addingTimeInterval(2))
    }

    /// Ablage mit Vermerk des Geräts, wie die App sie benutzt.
    ///
    /// - Parameter temp: Testablage.
    /// - Returns: Zugriff auf dieselbe Ablage mit einem eigenen, leeren Vermerk. Er liegt im Ordner der Testablage
    ///   und verschwindet mit ihr.
    private func ledgerStore(_ temp: TempStorage) -> LibraryStore {
        let directory = temp.root.appendingPathComponent(".vermerk")
        return LibraryStore(root: temp.root, previewLedger: PreviewLedger(directory: directory))
    }

    @Test("SW-27: Handschrift kommt nach dem Zeichnen und mit älterer Zeit an – die leere Vorschau gilt als veraltet")
    func lateDrawingWithOlderDate() throws {
        let temp = TempStorage()
        let store = ledgerStore(temp)
        let note = try store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let pageID = note.pageIDs[0]
        // Das Gerät kennt erst die Beschreibung und zeichnet daraus – nur Papier.
        #expect(store.pagesNeedingPreview(of: note) == [pageID])
        try store.savePreview(Data([1]), noteID: note.id, pageID: pageID)
        #expect(store.pagesNeedingPreview(of: note).isEmpty)

        // Jetzt liefert der Anbieter die Handschrift des anderen Geräts – mit dessen älterer Änderungszeit.
        try store.saveDrawing(Data([7, 7, 7]), noteID: note.id, pageID: pageID)
        try touch(Date().addingTimeInterval(-3600), store.paths.pageItem(StoragePaths.drawingFile, note.id, pageID))
        #expect(!temp.store.pagesNeedingPreview(of: note).contains(pageID), "der Vergleich der Zeiten übersieht den Fall")
        #expect(store.pagesNeedingPreview(of: note) == [pageID])
        #expect(try store.needsPreview(noteID: note.id, pageID: pageID))

        // Nach dem Neuzeichnen ist Ruhe.
        try store.savePreview(Data([2]), noteID: note.id, pageID: pageID)
        #expect(store.pagesNeedingPreview(of: note).isEmpty)
    }

    @Test("Vermerk: nie gezeichnet heißt einmal zeichnen; ein fremdes Vorschaubild bei gleichem Stand bleibt")
    func ledgerRule() throws {
        let temp = TempStorage()
        let note = try temp.store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(1))
        let pageID = note.pageIDs[0]
        // Ein anderes Gerät (oder eine ältere Version) hat die Vorschau geschrieben; dieses Gerät hat keinen Vermerk.
        try temp.store.savePreview(Data([1]), noteID: note.id, pageID: pageID)
        let store = ledgerStore(temp)
        #expect(store.pagesNeedingPreview(of: note) == [pageID], "ohne Vermerk wird einmal gezeichnet")
        let sources = try store.previewSources(noteID: note.id, pageID: pageID)
        #expect(Set(sources.keys) == [StoragePaths.pageFile])
        try store.savePreview(Data([2]), noteID: note.id, pageID: pageID, sources: sources)
        #expect(store.pagesNeedingPreview(of: note).isEmpty)

        // Das andere Gerät schreibt sein Vorschaubild erneut: Der Stand der Seite ist gleich, es wird nicht neu gezeichnet.
        try temp.store.savePreview(Data([3, 3]), noteID: note.id, pageID: pageID)
        #expect(store.pagesNeedingPreview(of: note).isEmpty, "sonst brächten sich zwei Geräte gegenseitig zum Zeichnen")

        // Ein neuer Auftrag, eine geänderte Größe oder ein fehlendes Vorschaubild machen es veraltet.
        let assignment = store.paths.page(note.id, pageID)
            .appendingPathComponent(StoragePaths.assignmentsDirectory).appendingPathComponent(UUID().uuidString + ".json")
        try store.files.write(Data("{}".utf8), to: assignment)
        #expect(store.pagesNeedingPreview(of: note) == [pageID])
        try store.savePreview(Data([4]), noteID: note.id, pageID: pageID)
        #expect(store.pagesNeedingPreview(of: note).isEmpty)
        try store.files.remove(store.paths.pageItem(StoragePaths.previewFile, note.id, pageID))
        #expect(store.pagesNeedingPreview(of: note) == [pageID])

        // War die Seite beim Lesen der Stände schon weiter als beim Zeichnen, wird noch einmal gezeichnet.
        try store.savePreview(Data([5]), noteID: note.id, pageID: pageID, sources: sources)
        #expect(store.pagesNeedingPreview(of: note) == [pageID])
    }

    @Test("Vermerk übersteht den Neustart und verträgt eine unlesbare Datei")
    func ledgerPersists() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("Vermerk-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let noteID = UUID()
        let pageID = UUID()
        let sources = ["seite.json": FileStamp(modified: Date(timeIntervalSinceReferenceDate: 1234.5678), size: 42)]
        let first = PreviewLedger(directory: directory)
        #expect(first.sources(noteID: noteID, pageID: pageID) == nil)
        first.record(sources, noteID: noteID, pageID: pageID)
        #expect(first.sources(noteID: noteID, pageID: pageID) == sources)
        let second = PreviewLedger(directory: directory)
        #expect(second.sources(noteID: noteID, pageID: pageID) == sources)
        #expect(second.sources(noteID: noteID, pageID: UUID()) == nil)

        try Data("kaputt".utf8).write(to: directory.appendingPathComponent(noteID.uuidString + ".json"))
        let third = PreviewLedger(directory: directory)
        #expect(third.sources(noteID: noteID, pageID: pageID) == nil, "unlesbar heißt: einmal neu zeichnen")
        third.record(sources, noteID: noteID, pageID: pageID)
        #expect(PreviewLedger(directory: directory).sources(noteID: noteID, pageID: pageID) == sources)
    }
}
