//
//  PreviewStateTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.2)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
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
}
