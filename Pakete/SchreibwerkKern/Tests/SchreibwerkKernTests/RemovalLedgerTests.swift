//
//  RemovalLedgerTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 19.12.2026 (v0.4.1)
//
//  Zweck: Prüft den Vermerk je Gerät über hier entfernte Striche (SW-47):
//  Regeln (entfernt, zurückgeholt, Duplikat, Verfall), Ablage in einem
//  Ordner des Geräts über den Neustart hinweg, Verwerfen mit dem
//  Dokument – und dass die Auflösung von Konfliktkopien der Handschrift
//  die entfernten Striche der richtigen Einheit an das Zusammenführen gibt.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, TestSupport.
//

import Foundation
import Testing
@testable import SchreibwerkKern

/// Uhr, die ein Test von Hand stellt; für den Vermerk aus mehreren Threads lesbar.
final class LedgerClock: @unchecked Sendable {
    /// Schützt den Zeitpunkt.
    private let lock = NSLock()
    /// Aktueller Zeitpunkt.
    private var date = Date(timeIntervalSince1970: 1_767_225_600)

    /// Liefert den Zeitpunkt.
    ///
    /// - Returns: aktueller Zeitpunkt.
    func now() -> Date {
        lock.lock()
        defer { lock.unlock() }
        return date
    }

    /// Stellt die Uhr vor.
    ///
    /// - Parameter seconds: Sekunden.
    func advance(_ seconds: TimeInterval) {
        lock.lock()
        date = date.addingTimeInterval(seconds)
        lock.unlock()
    }
}

@Suite("Vermerk entfernter Striche")
struct RemovalLedgerTests {
    /// Leerer Ordner des Geräts für einen Test.
    ///
    /// - Returns: Ordner, der noch nicht angelegt ist.
    private func directory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Entfernt-" + UUID().uuidString, isDirectory: true)
    }

    @Test("Regeln: Entferntes wird vermerkt, Zurückgeholtes nicht mehr; ein Duplikat hält den Strich")
    func rules() {
        var entries = RemovalLedger.applying([:], before: ["a", "b", "c"], after: ["a"], time: 10)
        #expect(entries == ["b": 10, "c": 10])
        entries = RemovalLedger.applying(entries, before: ["a"], after: ["a", "b"], time: 20)
        #expect(entries == ["c": 10], "zurückgeholt: der Vermerk fällt weg")
        entries = RemovalLedger.applying(entries, before: ["a", "b"], after: ["a", "b", "d"], time: 30)
        #expect(entries == ["c": 10], "ein neuer Strich ändert nichts")
        // Von zwei gleichen Strichen bleibt einer: Das Merkmal steht vorher und nachher da.
        #expect(RemovalLedger.applying([:], before: ["x"], after: ["x"], time: 40).isEmpty)
        #expect(RemovalLedger.applying(["c": 10], before: ["c"], after: [], time: 50) == ["c": 50], "erneut entfernt: neuer Zeitpunkt")
    }

    @Test("Verfall nach 90 Tagen; leere Einheiten fallen weg")
    func pruning() {
        let day: Double = 24 * 3600
        let records = ["Seite": ["alt": 0.0, "neu": 80 * day], "leer": ["alt": 0.0]]
        #expect(RemovalLedger.pruned(records, time: 89 * day) == records)
        #expect(RemovalLedger.pruned(records, time: 90 * day) == ["Seite": ["neu": 80 * day]])
        #expect(RemovalLedger.pruned(records, time: 200 * day).isEmpty)
        #expect(RemovalLedger.keepTime == 90 * day)
    }

    @Test("Einheiten: Seite, Kachel und Knoten haben eigene Namen")
    func units() {
        let id = UUID()
        #expect(RemovalLedger.unit(page: id) == id.uuidString)
        #expect(RemovalLedger.unit(tile: TileID(x: -2, y: 3)) == "Kachel -2_3")
        #expect(RemovalLedger.unit(node: id) == "Knoten " + id.uuidString)
    }

    @Test("Der Vermerk gilt je Dokument und Einheit, übersteht den Neustart und verfällt")
    func persistence() {
        let directory = directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let clock = LedgerClock()
        let document = UUID(), other = UUID()
        let first = RemovalLedger(directory: directory, now: clock.now)
        #expect(first.removed(document: document, unit: "Seite").isEmpty)
        #expect(!FileManager.default.fileExists(atPath: directory.path), "ohne Vermerk entsteht kein Ordner")
        first.note(before: ["a", "b"], after: ["a", "b", "c"], document: document, unit: "Seite")
        #expect(!FileManager.default.fileExists(atPath: directory.path), "ohne Änderung der Vermerke wird nichts geschrieben")
        first.note(before: ["a", "b"], after: ["a"], document: document, unit: "Seite")
        first.note(before: ["x"], after: [], document: document, unit: "Kachel 0_0")
        first.note(before: ["y"], after: [], document: other, unit: "Seite")
        #expect(first.removed(document: document, unit: "Seite") == ["b"])
        #expect(first.removed(document: document, unit: "Kachel 0_0") == ["x"])
        #expect(first.removed(document: document, unit: "andere").isEmpty)
        #expect(first.removed(document: other, unit: "Seite") == ["y"])

        let second = RemovalLedger(directory: directory, now: clock.now)
        #expect(second.removed(document: document, unit: "Seite") == ["b"], "der Vermerk liegt auf dem Gerät")
        second.note(before: ["a"], after: ["a", "b"], document: document, unit: "Seite")
        #expect(second.removed(document: document, unit: "Seite").isEmpty)
        #expect(RemovalLedger(directory: directory, now: clock.now).removed(document: document, unit: "Seite").isEmpty, "das Zurückholen ist sofort geschrieben")
        #expect(RemovalLedger(directory: directory, now: clock.now).removed(document: document, unit: "Kachel 0_0") == ["x"])

        // Der letzte Vermerk eines Dokuments fällt weg: Die Datei verschwindet.
        second.note(before: [], after: ["x"], document: document, unit: "Kachel 0_0")
        #expect(!FileManager.default.fileExists(atPath: directory.appendingPathComponent(document.uuidString + ".json").path))

        // Verfall beim nächsten Lesen von der Platte.
        clock.advance(RemovalLedger.keepTime + 1)
        #expect(RemovalLedger(directory: directory, now: clock.now).removed(document: other, unit: "Seite").isEmpty)

        // Verwerfen mit dem Dokument.
        let third = RemovalLedger(directory: directory, now: clock.now)
        third.note(before: ["z"], after: [], document: other, unit: "Seite")
        third.forget(document: other)
        #expect(third.removed(document: other, unit: "Seite").isEmpty)
        #expect(RemovalLedger(directory: directory, now: clock.now).removed(document: other, unit: "Seite").isEmpty)
        // Ohne Uhr gilt die Zeit des Geräts.
        let plain = RemovalLedger(directory: directory)
        plain.note(before: ["q"], after: [], document: document, unit: "Seite")
        #expect(plain.removed(document: document, unit: "Seite") == ["q"])
    }

    @Test("Eine unlesbare Datei gilt als leer; ein nicht beschreibbarer Ordner hält die Vermerke bis zum Ende der App")
    func damaged() throws {
        let directory = directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let document = UUID()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("kaputt".utf8).write(to: directory.appendingPathComponent(document.uuidString + ".json"))
        #expect(RemovalLedger(directory: directory).removed(document: document, unit: "Seite").isEmpty)

        let blocked = FileManager.default.temporaryDirectory.appendingPathComponent("Entfernt-Datei-" + UUID().uuidString)
        try Data().write(to: blocked)
        defer { try? FileManager.default.removeItem(at: blocked) }
        let ledger = RemovalLedger(directory: blocked)
        ledger.note(before: ["a"], after: [], document: document, unit: "Seite")
        #expect(ledger.removed(document: document, unit: "Seite") == ["a"])
        #expect(RemovalLedger(directory: blocked).removed(document: document, unit: "Seite").isEmpty)
    }

    @Test("Konfliktkopien der Handschrift: Das Zusammenführen erfährt die entfernten Striche der Einheit; Löschen verwirft den Vermerk")
    func resolverPassesRemovals() throws {
        let temp = TempStorage()
        let directory = directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let ledger = RemovalLedger(directory: directory)
        let store = LibraryStore(root: temp.root, removalLedger: ledger)
        try store.prepare(now: T.at(0))
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        let pageID = try #require(note.pageIDs.first)
        try store.saveDrawing(Data("eins".utf8), noteID: note.id, pageID: pageID)
        let copy = store.paths.page(note.id, pageID).appendingPathComponent("zeichnung (Konfliktkopie).data")
        try Data("zwei".utf8).write(to: copy)
        ledger.note(before: ["weg"], after: [], document: note.id, unit: RemovalLedger.unit(page: pageID))
        ledger.note(before: ["fremd"], after: [], document: note.id, unit: "andere Einheit")

        let seen = SeenRemovals()
        let resolver = ConflictResolver(store: store, mergeKnowingRemovals: { primary, other, removed in
            seen.record(removed)
            return primary + other
        })
        var report = ConflictResolver.Report()
        try resolver.resolveNote(note.id, now: T.at(2), &report)
        #expect(seen.all == [["weg"]])
        #expect(try store.loadDrawing(noteID: note.id, pageID: pageID) == Data("einszwei".utf8))

        // Ohne Kopie wird der Vermerk nicht gelesen und nichts zusammengeführt.
        try resolver.resolveNote(note.id, now: T.at(3), &report)
        #expect(seen.all.count == 1)

        // Der bisherige Auflöser ohne Kenntnis der Vermerke arbeitet wie zuvor.
        try Data("drei".utf8).write(to: copy)
        try ConflictResolver(store: store) { primary, other in primary + other }.resolveNote(note.id, now: T.at(4), &report)
        #expect(try store.loadDrawing(noteID: note.id, pageID: pageID) == Data("einszweidrei".utf8))

        try store.deleteNote(note.id)
        #expect(ledger.removed(document: note.id, unit: RemovalLedger.unit(page: pageID)).isEmpty, "mit der Notiz verschwindet ihr Vermerk")
    }
}

/// Sammelt, welche entfernten Striche dem Zusammenführen genannt wurden.
final class SeenRemovals: @unchecked Sendable {
    /// Schützt die Liste.
    private let lock = NSLock()
    /// Genannte Mengen, in der Reihenfolge der Aufrufe.
    private var sets: [Set<String>] = []

    /// Merkt eine genannte Menge.
    ///
    /// - Parameter removed: Merkmale der entfernten Striche.
    func record(_ removed: Set<String>) {
        lock.lock()
        sets.append(removed)
        lock.unlock()
    }

    /// Alle genannten Mengen.
    var all: [Set<String>] {
        lock.lock()
        defer { lock.unlock() }
        return sets
    }
}
