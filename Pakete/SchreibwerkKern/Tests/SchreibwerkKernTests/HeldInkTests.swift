//
//  HeldInkTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1)
//
//  Zweck: Prüft die auf dem Gerät zurückgehaltene Handschrift (SW-74):
//  zurückhalten, ersetzen, über einen Neustart hinweg lesen, Einheiten
//  nennen, freigeben – und dass sie mit dem endgültig gelöschten Dokument
//  verschwindet, nie aber in der Ablage liegt.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, TestSupport.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Zurückgehaltene Handschrift je Gerät")
struct HeldInkTests {
    /// Leerer Ordner des Tests.
    ///
    /// - Returns: Ordner, den es noch nicht gibt.
    private static func directory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Zurueckgehalten-" + UUID().uuidString, isDirectory: true)
    }

    @Test("Zurückhalten, ersetzen, nach einem Neustart lesen, freigeben")
    func holdAndRelease() throws {
        let directory = Self.directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let document = UUID(), other = UUID()
        let page = RemovalLedger.unit(page: UUID()), tile = RemovalLedger.unit(tile: TileID(x: -1, y: 2))
        let held = HeldInk(directory: directory)
        #expect(held.held(document: document, unit: page) == nil)
        #expect(held.units(document: document).isEmpty)

        #expect(held.hold(Data("eins".utf8), document: document, unit: page))
        #expect(held.hold(Data("zwei".utf8), document: document, unit: page))
        #expect(held.hold(Data("kachel".utf8), document: document, unit: tile))
        #expect(held.hold(Data("fremd".utf8), document: other, unit: page))
        #expect(held.held(document: document, unit: page) == Data("zwei".utf8))
        #expect(held.units(document: document) == [page, tile].sorted())

        // Ein Neustart ändert nichts: Es liegt auf dem Gerät.
        let again = HeldInk(directory: directory)
        #expect(again.held(document: document, unit: tile) == Data("kachel".utf8))

        again.release(document: document, unit: page)
        #expect(again.held(document: document, unit: page) == nil)
        #expect(again.units(document: document) == [tile])
        #expect(again.hold(nil, document: document, unit: tile), "ohne Daten wird freigegeben")
        #expect(again.units(document: document).isEmpty)
        #expect(!FileManager.default.fileExists(atPath: directory.appendingPathComponent(document.uuidString).path), "der leere Ordner des Dokuments verschwindet")
        again.release(document: document, unit: tile)
        #expect(again.held(document: other, unit: page) == Data("fremd".utf8), "andere Dokumente bleiben unberührt")
    }

    @Test("Einheiten nennen ihre Kachel und ihren Knoten wieder")
    func units() {
        let node = UUID(), tile = TileID(x: -3, y: 12)
        #expect(RemovalLedger.tile(ofUnit: RemovalLedger.unit(tile: tile)) == tile)
        #expect(RemovalLedger.node(ofUnit: RemovalLedger.unit(node: node)) == node)
        #expect(RemovalLedger.tile(ofUnit: RemovalLedger.unit(node: node)) == nil)
        #expect(RemovalLedger.node(ofUnit: RemovalLedger.unit(tile: tile)) == nil)
        #expect(RemovalLedger.tile(ofUnit: "Kachel x_y") == nil)
        #expect(RemovalLedger.node(ofUnit: RemovalLedger.unit(page: node)) == nil)
    }

    @Test("Ein Ordner, der sich nicht anlegen lässt, wird gemeldet")
    func failure() throws {
        let directory = Self.directory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let blocked = directory.appendingPathComponent("belegt")
        try Data("x".utf8).write(to: blocked)
        let held = HeldInk(directory: blocked)
        #expect(!held.hold(Data("eins".utf8), document: UUID(), unit: "Seite"))
    }

    @Test("Mit dem endgültig gelöschten Dokument verschwindet das Zurückgehaltene; in der Ablage liegt davon nichts")
    func forgetting() throws {
        let root = Self.directory(), directory = Self.directory()
        defer {
            try? FileManager.default.removeItem(at: root)
            try? FileManager.default.removeItem(at: directory)
        }
        let held = HeldInk(directory: directory)
        let store = LibraryStore(root: root, heldInk: held)
        try store.prepare(now: T.at(0))
        let note = try store.createNote(kind: .looseNote, title: "Zettel", coverColorHex: "#378ADD", now: T.at(1))
        let unit = RemovalLedger.unit(page: note.pageIDs[0])
        #expect(held.hold(Data("eigenes".utf8), document: note.id, unit: unit))
        let names = FileManager.default.enumerator(atPath: root.path)?.allObjects.compactMap { $0 as? String } ?? []
        #expect(!names.contains { $0.hasSuffix(".data") }, "keine neue Datei in der Ablage")
        try store.deleteNote(note.id)
        #expect(held.held(document: note.id, unit: unit) == nil)
    }
}
