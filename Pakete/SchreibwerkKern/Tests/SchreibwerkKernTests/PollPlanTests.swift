//
//  PollPlanTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.5, SW-65)
//
//  Zweck: Tests zu den Abständen der Prüfungen, zur Höchstzeit bis zum
//  Speichern und zum Erkennen eigener Änderungen an den Ständen der
//  Dateien – auch hinter einem Dateianbieter.
//
//  Abhängigkeiten: Testing, SchreibwerkKern, TestSupport.
//

import Foundation
import Testing
@testable import SchreibwerkKern

/// Tests zum selteneren Abfragen.
@Suite("Seltener abfragen, spätestens speichern")
struct PollPlanTests {
    @Test("Abstände: rasch nach einer fremden Änderung, sonst seltener, im Stromsparmodus immer am seltensten")
    func intervals() {
        #expect(PollPlan.interval(for: .document, sinceForeignChange: nil, isLowPower: false) == 15)
        #expect(PollPlan.interval(for: .document, sinceForeignChange: 0, isLowPower: false) == 3)
        #expect(PollPlan.interval(for: .document, sinceForeignChange: 119.9, isLowPower: false) == 3)
        #expect(PollPlan.interval(for: .document, sinceForeignChange: 120, isLowPower: false) == 15)
        #expect(PollPlan.interval(for: .document, sinceForeignChange: 1, isLowPower: true) == 30)
        #expect(PollPlan.interval(for: .library, sinceForeignChange: nil, isLowPower: false) == 30)
        #expect(PollPlan.interval(for: .library, sinceForeignChange: 5, isLowPower: false) == 10)
        #expect(PollPlan.interval(for: .library, sinceForeignChange: 5, isLowPower: true) == 60)
        #expect(PollPlan.interval(for: .library, sinceForeignChange: nil, isLowPower: true) == 60)
        #expect(PollPlan.restAge(sinceForeignChange: nil, isLowPower: false) == 90 && PollPlan.restAge(sinceForeignChange: 5, isLowPower: false) == 30)
        #expect(PollPlan.restAge(sinceForeignChange: 5, isLowPower: true) == 120)
    }

    @Test("Speichern: 0,9 s nach der letzten Änderung, spätestens 15 s nach der ersten ungespeicherten")
    func saving() {
        var delay = SaveDelay()
        #expect(delay.noteChange(at: 100) == 0.9)
        #expect(delay.noteChange(at: 110) == 0.9)
        #expect(abs(delay.noteChange(at: 114.5) - 0.5) < 0.0001, "die Höchstzeit rückt näher")
        #expect(delay.noteChange(at: 114.95) == SaveDelay.least)
        #expect(delay.noteChange(at: 200) == SaveDelay.least, "nie sofort, damit kein Versuch den nächsten jagt")
        delay.noteSaved()
        #expect(delay.noteChange(at: 201) == 0.9)
    }

    @Test("Eigenes Schreiben und Löschen wird an den Ständen erkannt, fremdes nicht")
    func ownChanges() throws {
        let temp = TempStorage()
        let store = temp.store
        try store.prepare(now: T.at(0))
        var note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        note = try store.addPage(to: note.id, now: T.at(2)).note
        let folder = store.paths.note(note.id)
        let me = UUID()
        var known = try store.noteStamps(note.id)
        #expect(store.files.isOwnChange(from: known, to: known, in: folder, by: me))

        try FileAccess.$writer.withValue(me) {
            try store.saveDrawing(Data("eigene Striche".utf8), noteID: note.id, pageID: note.pageIDs[0])
            try store.removePage(noteID: note.id, pageID: note.pageIDs[1], now: T.at(3))
        }
        var current = try store.noteStamps(note.id)
        #expect(current != known && store.files.isOwnChange(from: known, to: current, in: folder, by: me))
        known = current

        // Selbst angelegt und von einem anderen Gerät gelöscht, bevor es in den bekannten Ständen stand.
        let page = try FileAccess.$writer.withValue(me) { try store.addPage(to: note.id, now: T.at(4)).page }
        #expect(store.files.isOwnChange(from: known, to: try store.noteStamps(note.id), in: folder, by: me))
        try LibraryStore(root: temp.root).files.remove(store.paths.page(note.id, page.id))
        #expect(!store.files.isOwnChange(from: known, to: try store.noteStamps(note.id), in: folder, by: me))
        try FileAccess.$writer.withValue(me) { try store.savePage(page, noteID: note.id) }
        known = try store.noteStamps(note.id)

        // Ein anderes Gerät (eigener Zugriff ohne gemeinsames Gedächtnis) schreibt dieselbe Datei.
        let other = LibraryStore(root: temp.root)
        try other.saveDrawing(Data("fremde Striche, länger".utf8), noteID: note.id, pageID: note.pageIDs[0])
        current = try store.noteStamps(note.id)
        #expect(!store.files.isOwnChange(from: known, to: current, in: folder, by: me))
        known = current
        // Eigenes und Fremdes zusammen gilt als fremd.
        try store.saveRecognizedText("Text", noteID: note.id, pageID: note.pageIDs[0])
        try other.savePreview(Data("Bild".utf8), noteID: note.id, pageID: note.pageIDs[0])
        #expect(!store.files.isOwnChange(from: known, to: try store.noteStamps(note.id), in: folder, by: me))
        // Ein anderer Teil der App zählt nicht als eigener – außer beim erkannten Text, der im Hintergrund entsteht.
        known = try store.noteStamps(note.id)
        try store.saveRecognizedText("Neuer Text", noteID: note.id, pageID: note.pageIDs[0])
        #expect(store.files.isOwnChange(from: known, to: try store.noteStamps(note.id), in: folder, by: me))
        try store.savePreview(Data("Anderes Bild".utf8), noteID: note.id, pageID: note.pageIDs[0])
        current = try store.noteStamps(note.id)
        #expect(!store.files.isOwnChange(from: known, to: current, in: folder, by: me))
        let preview = store.paths.pageItem(StoragePaths.previewFile, note.id, note.pageIDs[0])
        #expect(store.files.isOwnStamp(store.files.stamp(preview), of: preview), "für die App als Ganzes schon")
        // Fremdes Löschen auch.
        known = try store.noteStamps(note.id)
        try other.files.remove(other.paths.pageItem(StoragePaths.drawingFile, note.id, note.pageIDs[0]))
        #expect(!store.files.isOwnChange(from: known, to: try store.noteStamps(note.id), in: folder, by: me))
    }
}
