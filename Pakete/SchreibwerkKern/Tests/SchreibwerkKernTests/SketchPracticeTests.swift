//
//  SketchPracticeTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.6)
//
//  Zweck: Prüft den Übungsstand des Bereichs „Zeichnen lernen“:
//  Markieren und Zurücksetzen, die Datei je Vorlage in der Ablage,
//  unbekannte Felder, das Zusammenführen zweier Stände und die
//  Konfliktkopien eines Cloud-Anbieters.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, TestSupport.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Zeichnen lernen: Übungsstand")
struct SketchPracticeTests {
    /// Namen der Dateien im Ordner der Übungsstände.
    ///
    /// - Parameter storage: Test-Ablage.
    /// - Returns: Dateinamen, alphabetisch.
    private func names(_ storage: TempStorage) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: storage.store.paths.practice.path)) ?? []).sorted()
    }

    @Test("Markieren zählt je Sekunde einmal; Zurücksetzen verwirft alles Frühere")
    func markAndClear() {
        var practice = SketchPractice(templateID: "haus")
        #expect(practice.count == 0 && !practice.isPracticed && practice.lastPracticedAt == nil && practice.clearedAt == nil)
        let first = practice.mark(at: T.at(10.4))
        let same = practice.mark(at: T.at(10.9))
        let second = practice.mark(at: T.at(5))
        #expect(first && !same && second)
        #expect(practice.sessions == [T.at(5), T.at(10)] && practice.count == 2 && practice.isPracticed && practice.lastPracticedAt == T.at(10))

        practice.clear(at: T.at(8))
        #expect(practice.sessions.isEmpty && practice.clearedAt == T.at(10), "das Zurücksetzen liegt nie vor der letzten Markierung")
        let early = practice.mark(at: T.at(10))
        let late = practice.mark(at: T.at(11))
        #expect(!early && late && practice.sessions == [T.at(11)])
        practice.clear(at: T.at(20.7))
        #expect(practice.clearedAt == T.at(20) && !practice.isPracticed)
        practice.clear(at: T.at(15))
        #expect(practice.clearedAt == T.at(20), "ein Zurücksetzen geht nicht zurück")

        let made = SketchPractice(templateID: "haus", sessions: [T.at(3), T.at(9), T.at(9.5), T.at(1)], clearedAt: T.at(2.2))
        #expect(made.sessions == [T.at(3), T.at(9)] && made.clearedAt == T.at(2))
    }

    @Test("Zusammenführen: Markierungen beider Geräte bleiben, das spätere Zurücksetzen gilt")
    func merging() {
        let here = SketchPractice(templateID: "haus", sessions: [T.at(10), T.at(30)])
        let there = SketchPractice(templateID: "haus", sessions: [T.at(20), T.at(30), T.at(40)])
        #expect(SketchPractice.merged(here, there).sessions == [T.at(10), T.at(20), T.at(30), T.at(40)])
        #expect(SketchPractice.merged(here, there) == SketchPractice.merged(there, here), "die Reihenfolge spielt keine Rolle")

        var cleared = SketchPractice(templateID: "haus", sessions: [T.at(10)])
        cleared.clear(at: T.at(25))
        cleared.mark(at: T.at(50))
        let merged = SketchPractice.merged(cleared, there)
        #expect(merged.clearedAt == T.at(25) && merged.sessions == [T.at(30), T.at(40), T.at(50)], "was vor dem Zurücksetzen lag, kommt nicht zurück")
        var later = there
        later.clear(at: T.at(60))
        #expect(SketchPractice.merged(cleared, later).sessions.isEmpty && SketchPractice.merged(cleared, later).clearedAt == T.at(60))

        var known = SketchPractice(templateID: "haus", sessions: [T.at(1)])
        known.unknownFields = ["note": .string("hier"), "stufe": .number(2)]
        var other = SketchPractice(templateID: "anders", sessions: [T.at(2)])
        other.unknownFields = ["note": .string("dort"), "neu": .bool(true)]
        other.formatVersion = 3
        let both = SketchPractice.merged(known, other)
        #expect(both.templateID == "haus" && both.formatVersion == 3)
        #expect(both.unknownFields == ["note": .string("hier"), "stufe": .number(2), "neu": .bool(true)])
    }

    @Test("Ablage: eine Datei je Vorlage, lesen, markieren, zurücksetzen; unbekannte Felder bleiben erhalten")
    func storage() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        #expect(try store.loadPractice().isEmpty && names(storage).isEmpty)
        #expect(store.loadPractice("haus") == SketchPractice(templateID: "haus"))

        let first = try store.markPracticed("haus", now: T.at(10))
        try store.markPracticed("haus", now: T.at(20))
        try store.markPracticed("kreis", now: T.at(30))
        #expect(first.count == 1 && names(storage) == ["haus.json", "kreis.json"])
        #expect(FileManager.default.fileExists(atPath: storage.root.appendingPathComponent("Zeichnen/haus.json").path))
        let all = try store.loadPractice()
        #expect(all.keys.sorted() == ["haus", "kreis"] && all["haus"]?.sessions == [T.at(10), T.at(20)] && all["kreis"]?.count == 1)

        // Ein Feld einer späteren Version übersteht Markieren und Zurücksetzen.
        try storage.writeRaw(
            #"{"formatVersion": 1, "templateID": "haus", "sessions": ["2026-01-01T00:00:10Z"], "bewertung": {"sterne": 4}}"#,
            to: store.paths.practice("haus")
        )
        #expect(store.loadPractice("haus").sessions == [T.at(10)])
        try store.markPracticed("haus", now: T.at(40))
        let text = String(decoding: try store.files.read(store.paths.practice("haus")), as: UTF8.self)
        #expect(text.contains("bewertung") && text.contains("sterne"))
        #expect(store.loadPractice("haus").sessions == [T.at(10), T.at(40)])
        let cleared = try store.clearPractice("haus", now: T.at(50))
        #expect(cleared.sessions.isEmpty && cleared.clearedAt == T.at(50) && cleared.unknownFields["bewertung"] != nil)
        #expect(store.loadPractice("haus") == cleared && names(storage).count == 2, "die Datei bleibt: Sie trägt das Zurücksetzen zu den anderen Geräten")

        #expect(throws: StorageError.invalid("../haus")) {
            try store.markPracticed("../haus", now: T.at(60))
        }
        #expect(throws: StorageError.invalid("")) {
            try store.clearPractice("", now: T.at(60))
        }
    }

    @Test("Unlesbares und Fremdes im Ordner bleibt liegen und stört nicht")
    func foreignFiles() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        try store.markPracticed("haus", now: T.at(10))
        try storage.writeRaw("kaputt", to: store.paths.practice("kreis"))
        try storage.writeRaw(#"{"templateID": "anders", "sessions": []}"#, to: store.paths.practice("pfeil"))
        try storage.writeRaw("{}", to: store.paths.practice.appendingPathComponent("Mein Bild.json"))
        try storage.writeRaw("notiz", to: store.paths.practice.appendingPathComponent("liesmich.txt"))
        try storage.writeRaw(#"{"templateID": "alt", "sessions": ["2026-01-01T00:00:05Z"]}"#, to: store.paths.practice("alt"))

        let all = try store.loadPractice()
        #expect(all.keys.sorted() == ["alt", "haus"] && all["alt"]?.formatVersion == 1 && all["alt"]?.sessions == [T.at(5)])
        #expect(store.loadPractice("kreis") == SketchPractice(templateID: "kreis"))
        #expect(store.loadPractice("pfeil") == SketchPractice(templateID: "pfeil"), "eine Datei unter falschem Namen zählt nicht")
        #expect(names(storage).count == 6)
        // Markieren ersetzt die unlesbare Datei durch einen gültigen Stand.
        try store.markPracticed("kreis", now: T.at(70))
        #expect(try store.loadPractice()["kreis"]?.sessions == [T.at(70)])
    }

    @Test("Konfliktkopien eines Cloud-Anbieters werden je Vorlage zusammengeführt; nichts Geübtes geht verloren")
    func conflicts() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        try store.markPracticed("haus", now: T.at(10))
        try store.markPracticed("kreis", now: T.at(11))
        try store.markPracticed("haus2", now: T.at(12))
        let other = SketchPractice(templateID: "haus", sessions: [T.at(10), T.at(20), T.at(30)])
        try store.files.write(try StorageCoding.encode(other), to: store.paths.practice.appendingPathComponent("haus 2.json"))
        var third = SketchPractice(templateID: "haus", sessions: [T.at(5)])
        third.clear(at: T.at(15))
        try store.files.write(try StorageCoding.encode(third), to: store.paths.practice.appendingPathComponent("haus (Konfliktkopie von Tablet).json"))
        try storage.writeRaw("kaputt", to: store.paths.practice.appendingPathComponent("kreis-konflikt.json"))
        #expect(try store.loadPractice().keys.sorted() == ["haus", "haus2", "kreis"], "Konfliktkopien zählen nicht als Vorlage")

        let resolver = ConflictResolver(store: store) { primary, _ in primary }
        var report = ConflictResolver.Report()
        try resolver.resolvePractice(&report)
        #expect(report.resolved == 2 && report.unresolved == 1)
        let house = store.loadPractice("haus")
        #expect(house.sessions == [T.at(20), T.at(30)] && house.clearedAt == T.at(15))
        #expect(store.loadPractice("haus2").sessions == [T.at(12)], "eine Vorlage, deren Kennung mit derselben Zeichenfolge beginnt, bleibt unberührt")
        #expect(store.loadPractice("kreis").sessions == [T.at(11)])
        #expect(names(storage) == ["haus.json", "haus2.json", "kreis-konflikt.json", "kreis.json"], "die unlesbare Kopie bleibt liegen")

        // Über den ganzen Lauf der Ablage: nichts mehr zu tun; ohne Ordner kein Fehler.
        #expect(try resolver.resolveAll(now: T.at(100)).resolved == 0)
        let empty = TempStorage()
        try empty.store.prepare(now: T.at(0))
        var none = ConflictResolver.Report()
        try ConflictResolver(store: empty.store) { primary, _ in primary }.resolvePractice(&none)
        #expect(none.resolved == 0 && none.unresolved == 0)
    }
}
