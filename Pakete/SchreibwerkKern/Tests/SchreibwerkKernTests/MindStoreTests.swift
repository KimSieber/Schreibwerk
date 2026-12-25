//
//  MindStoreTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Prüft die Ablage der Mindmap: Platz in der Bibliothek, eine
//  Datei je Knoten, Handschrift und erkannter Text eines Knotens,
//  beschädigte Verweise in der Ablage, Duplizieren, Konfliktkopien und
//  die Suche in den Knoten.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, TestSupport.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Mindmap: Ablage, Konfliktkopien, Suche")
struct MindStoreTests {
    /// Führt „Zeichnungen“ für die Tests zusammen: Zeilen beider Stände, jede einmal.
    private static let mergeLines: ConflictResolver.DrawingMerger = { primary, other in
        let first = String(decoding: primary, as: UTF8.self).split(separator: "\n").map(String.init)
        let second = String(decoding: other, as: UTF8.self).split(separator: "\n").map(String.init)
        guard !second.contains("kaputt") else {
            return nil
        }
        return Data((first + second.filter { !first.contains($0) }).joined(separator: "\n").utf8)
    }

    /// Namen der Dateien im Ordner der Knoten.
    ///
    /// - Parameters:
    ///   - store: Ablage.
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Dateinamen, alphabetisch.
    private func names(_ store: LibraryStore, _ boardID: UUID) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: store.paths.mindNodes(boardID).path)) ?? []).sorted()
    }

    @Test("Eine Mindmap ist eine Fläche mit dem Thema als erstem Knoten und steht in der Bibliothek")
    func mindmapInLibrary() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        let map = try store.createMindmap(title: "Urlaub", coverColorHex: "#333333", background: .dotted, now: T.at(1))
        let board = try store.createBoard(title: "Tafel", coverColorHex: "#111111", now: T.at(1))
        #expect(map.kind == .mindmap && map.kind.isBoard && map.defaultPaper.style == .dotted)
        #expect(store.isBoard(map.id))
        #expect(FileManager.default.fileExists(atPath: storage.root.appendingPathComponent("Flaechen/\(map.id.uuidString)/flaeche.json").path))
        #expect(names(store, map.id) == [map.id.uuidString + ".json"])

        let library = try store.loadLibrary()
        #expect(Set(library.notes.map(\.id)) == [map.id, board.id] && library.unreadable.isEmpty)
        let snapshot = LibrarySnapshot(notes: library.notes, folders: library.folders)
        #expect(snapshot.notes(in: .mindmaps).map(\.id) == [map.id])
        #expect(snapshot.notes(in: .whiteboards).map(\.id) == [board.id])
        #expect(snapshot.notes(in: .all).count == 2)

        let tree = try store.loadMindTree(map, now: T.at(2))
        #expect(tree.rootID == map.id && tree.root.text == "Urlaub" && tree.nodes.count == 1 && tree.repairedIDs.isEmpty)
        #expect(try store.loadMindNodes(board.id).isEmpty, "ein Whiteboard hat keine Knoten")
        #expect(try store.loadMindTree(board, now: T.at(2)).root.text == "Tafel")
    }

    @Test("Eine Datei je Knoten: schreiben, lesen, löschen; Unlesbares bleibt außen vor und wird nicht angefasst")
    func nodeFiles() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        let map = try store.createMindmap(title: "Thema", coverColorHex: "#333333", now: T.at(1))
        var tree = try store.loadMindTree(map, now: T.at(1))
        let outcome1 = tree.addChild(of: map.id, id: MindSupport.id(1), text: "A", palette: ["#AA0000"], now: T.at(2))
        let first = try #require(outcome1)
        try store.saveMindChange(first, boardID: map.id)
        let outcome2 = tree.addChild(of: MindSupport.id(1), id: MindSupport.id(2), text: "B", palette: [], now: T.at(3))
        let second = try #require(outcome2)
        try store.saveMindChange(second, boardID: map.id)
        #expect(names(store, map.id).count == 3)
        #expect(try store.loadMindTree(map, now: T.at(4)) == tree)

        // Unlesbare Datei, falscher Name, fremde Datei.
        let directory = store.paths.mindNodes(map.id)
        try storage.writeRaw("kein JSON", to: directory.appendingPathComponent(MindSupport.id(7).uuidString + ".json"))
        let stray = MindNode(id: MindSupport.id(8), parentID: map.id, text: "falscher Name", modifiedAt: T.at(3))
        try storage.writeRaw(String(decoding: try StorageCoding.encode(stray), as: UTF8.self),
                         to: directory.appendingPathComponent(MindSupport.id(9).uuidString + ".json"))
        try storage.writeRaw("x", to: directory.appendingPathComponent("notizen.md"))
        #expect(try store.loadMindNodes(map.id).map(\.id).sorted { $0.uuidString < $1.uuidString } == [MindSupport.id(1), MindSupport.id(2), map.id].sorted { $0.uuidString < $1.uuidString })

        // Löschen samt Ast: Dateien der Knoten, ihre Handschrift und ihr Text verschwinden.
        try store.saveMindInk(Data("strich".utf8), nodeID: MindSupport.id(2), boardID: map.id)
        try store.saveMindInkText("erkannt", nodeID: MindSupport.id(2), boardID: map.id)
        let outcome3 = tree.remove(MindSupport.id(1), now: T.at(5))
        let removed = try #require(outcome3)
        try store.saveMindChange(removed, boardID: map.id)
        #expect(names(store, map.id) == [
            MindSupport.id(7).uuidString + ".json", MindSupport.id(9).uuidString + ".json", map.id.uuidString + ".json", "notizen.md"
        ].sorted())
        // Rückgängig: Die Knoten stehen wieder in der Ablage.
        let restored = tree.apply(removed.reversed, now: T.at(6))
        try store.saveMindChange(restored, boardID: map.id)
        #expect(try store.loadMindTree(map, now: T.at(7)) == tree)
        #expect(tree.node(MindSupport.id(2))?.parentID == MindSupport.id(1))
    }

    @Test("Handschrift eines Knotens: eigene Zeichnungsdatei; der erkannte Text verfällt mit jeder Änderung")
    func nodeInk() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        let map = try store.createMindmap(title: "Thema", coverColorHex: "#333333", now: T.at(1))
        let one = MindSupport.id(1), two = MindSupport.id(2)
        #expect(try store.loadMindInk(nodeID: one, boardID: map.id) == nil)
        #expect(try store.loadMindInkText(nodeID: one, boardID: map.id) == nil)
        #expect(try store.mindNodesNeedingText(map.id).isEmpty)

        try store.saveMindInk(Data("eins".utf8), nodeID: one, boardID: map.id)
        try store.saveMindInk(Data("zwei".utf8), nodeID: two, boardID: map.id)
        #expect(try store.loadMindInk(nodeID: one, boardID: map.id) == Data("eins".utf8))
        #expect(names(store, map.id).contains(one.uuidString + ".data"))
        #expect(try store.mindNodesNeedingText(map.id) == [one, two])
        try store.saveMindInkText("Strand", nodeID: one, boardID: map.id)
        try store.saveMindInkText("", nodeID: two, boardID: map.id)
        #expect(try store.mindNodesNeedingText(map.id).isEmpty)
        #expect(try store.loadMindInkText(nodeID: one, boardID: map.id) == "Strand" && store.loadMindInkText(nodeID: two, boardID: map.id)?.isEmpty == true)
        #expect(try store.mindInkTexts(map.id) == [one: "Strand"], "leere Texte zählen nicht")

        try store.saveMindInk(Data("eins, geändert".utf8), nodeID: one, boardID: map.id)
        #expect(try store.loadMindInkText(nodeID: one, boardID: map.id) == nil)
        #expect(try store.mindNodesNeedingText(map.id) == [one])
        try store.saveMindInk(nil, nodeID: one, boardID: map.id)
        #expect(try store.loadMindInk(nodeID: one, boardID: map.id) == nil)
        #expect(try store.mindNodesNeedingText(map.id).isEmpty)
        #expect(try store.mindInkTexts(UUID()).isEmpty)
        #expect(try store.mindNodesNeedingText(UUID()).isEmpty)
    }

    @Test("Beschädigte Verweise in der Ablage: Verwaiste Knoten hängen am Thema, ein Kreis wird aufgelöst, nichts geht verloren")
    func damagedReferences() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        let map = try store.createMindmap(title: "Thema", coverColorHex: "#333333", now: T.at(1))
        let lost = MindNode(id: MindSupport.id(1), parentID: MindSupport.id(77), text: "verwaist", modifiedAt: T.at(2))
        let child = MindNode(id: MindSupport.id(2), parentID: MindSupport.id(1), text: "Kind", modifiedAt: T.at(2))
        let ringA = MindNode(id: MindSupport.id(3), parentID: MindSupport.id(4), text: "Ring A", modifiedAt: T.at(2))
        let ringB = MindNode(id: MindSupport.id(4), parentID: MindSupport.id(3), text: "Ring B", modifiedAt: T.at(2))
        for node in [lost, child, ringA, ringB] {
            try store.saveMindNode(node, boardID: map.id)
        }
        var tree = try store.loadMindTree(map, now: T.at(3))
        #expect(tree.nodes.count == 5)
        #expect(tree.node(lost.id)?.parentID == map.id && tree.node(child.id)?.parentID == lost.id)
        #expect(tree.node(ringA.id)?.parentID == map.id && tree.node(ringB.id)?.parentID == ringA.id)
        #expect(tree.repairedIDs == [lost.id, ringA.id])
        #expect(try store.loadMindNodes(map.id).first { $0.id == lost.id }?.parentID == MindSupport.id(77), "Lesen ändert die Ablage nicht")

        // Die nächste Änderung des Knotens schreibt den berichtigten Verweis.
        let outcome4 = tree.setText("gerettet", of: lost.id, now: T.at(4))
        let change = try #require(outcome4)
        try store.saveMindChange(change, boardID: map.id)
        #expect(try store.loadMindNodes(map.id).first { $0.id == lost.id }?.parentID == map.id)

        // Fehlt die Datei des Themas, entsteht es mit dem Titel neu.
        try store.removeMindNode(map.id, boardID: map.id)
        let again = try store.loadMindTree(map, now: T.at(5))
        #expect(again.rootID == map.id && again.root.text == "Thema" && again.nodes.count == 5)
        #expect(again.repairedIDs.contains(map.id))
    }

    @Test("Duplizieren: Die Kopie behält Thema, Knoten und Handschrift; in den Papierkorb und endgültig löschen")
    func duplicateAndDelete() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        let map = try store.createMindmap(title: "Urlaub", coverColorHex: "#333333", now: T.at(1))
        var tree = try store.loadMindTree(map, now: T.at(1))
        let outcome5 = tree.addChild(of: map.id, id: MindSupport.id(1), text: "Strand", palette: ["#AA0000"], now: T.at(2))
        let added = try #require(outcome5)
        try store.saveMindChange(added, boardID: map.id)
        try store.saveMindInk(Data("strich".utf8), nodeID: MindSupport.id(1), boardID: map.id)

        let copy = try store.duplicateNote(map.id, title: "Urlaub 2", now: T.at(5))
        #expect(copy.id != map.id && copy.kind == .mindmap)
        let copied = try store.loadMindTree(copy, now: T.at(6))
        #expect(copied.rootID == map.id, "das Thema ist der Knoten ohne Elternknoten, nicht der mit der Kennung der Fläche")
        #expect(copied.root.text == "Urlaub" && copied.repairedIDs.isEmpty && copied.nodes.count == 2)
        #expect(copied.node(MindSupport.id(1))?.colorHex == "#AA0000")
        #expect(try store.loadMindInk(nodeID: MindSupport.id(1), boardID: copy.id) == Data("strich".utf8))

        try store.deleteNote(map.id)
        #expect(!FileManager.default.fileExists(atPath: store.paths.board(map.id).path))
        #expect(try store.loadMindTree(copy, now: T.at(7)).nodes.count == 2)
    }

    @Test("Konfliktkopien: je Knoten der jüngere Stand, Handschrift strichweise, erkannter Text entsteht neu")
    func conflicts() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        let map = try store.createMindmap(title: "Thema", coverColorHex: "#333333", now: T.at(1))
        let resolver = ConflictResolver(store: store, mergeDrawings: Self.mergeLines)
        let directory = store.paths.mindNodes(map.id)
        let one = MindSupport.id(1), two = MindSupport.id(2), three = MindSupport.id(3), four = MindSupport.id(4)

        // Knoten 1: Die Kopie ist jünger. Knoten 2: Die eigentliche Datei ist jünger.
        let old = MindNode(id: one, parentID: map.id, text: "alt", modifiedAt: T.at(2))
        var newer = old
        newer.text = "neu"
        newer.modifiedAt = T.at(9)
        try store.saveMindNode(old, boardID: map.id)
        try storage.writeRaw(String(decoding: try StorageCoding.encode(newer), as: UTF8.self),
                         to: directory.appendingPathComponent(one.uuidString + " 2.json"))
        let kept = MindNode(id: two, parentID: map.id, text: "bleibt", modifiedAt: T.at(9))
        var stale = kept
        stale.text = "veraltet"
        stale.modifiedAt = T.at(3)
        try store.saveMindNode(kept, boardID: map.id)
        try storage.writeRaw(String(decoding: try StorageCoding.encode(stale), as: UTF8.self),
                         to: directory.appendingPathComponent(two.uuidString + " (Konfliktkopie).json"))
        // Knoten 3: nur als Kopie vorhanden – auf dem anderen Gerät neu angelegt.
        let only = MindNode(id: three, parentID: one, text: "nur als Kopie", modifiedAt: T.at(4))
        try storage.writeRaw(String(decoding: try StorageCoding.encode(only), as: UTF8.self),
                         to: directory.appendingPathComponent(three.uuidString + "-iPad.json"))

        // Handschrift: Knoten 1 mit Kopie, Knoten 2 ruhig mit Kopie nur des Texts, Knoten 4 mit unlesbarer Kopie.
        try store.saveMindInk(Data("a\nb".utf8), nodeID: one, boardID: map.id)
        try store.saveMindInkText("alt", nodeID: one, boardID: map.id)
        try storage.writeRaw("b\nc", to: directory.appendingPathComponent(one.uuidString + " 2.data"))
        try storage.writeRaw("fremd", to: directory.appendingPathComponent(one.uuidString + " 2.txt"))
        try store.saveMindInk(Data("ruhig".utf8), nodeID: two, boardID: map.id)
        try store.saveMindInkText("ruhig", nodeID: two, boardID: map.id)
        try storage.writeRaw("x", to: directory.appendingPathComponent(two.uuidString + " 2.txt"))
        try store.saveMindInk(Data("fest".utf8), nodeID: four, boardID: map.id)
        try storage.writeRaw("kaputt", to: directory.appendingPathComponent(four.uuidString + " 2.data"))

        let report = try resolver.resolveAll(now: T.at(20))
        #expect(report.unresolved == 1, "die Handschrift, die sich nicht zusammenführen lässt, bleibt liegen")
        #expect(report.resolved == 6)

        let tree = try store.loadMindTree(map, now: T.at(21))
        #expect(tree.node(one)?.text == "neu" && tree.node(two)?.text == "bleibt" && tree.node(three)?.text == "nur als Kopie")
        #expect(tree.node(three)?.parentID == one && tree.repairedIDs.isEmpty)
        #expect(try store.loadMindInk(nodeID: one, boardID: map.id) == Data("a\nb\nc".utf8), "strichweise zusammengeführt")
        #expect(try store.loadMindInkText(nodeID: one, boardID: map.id) == nil, "der Text wird neu erkannt")
        #expect(try store.loadMindInkText(nodeID: two, boardID: map.id) == "ruhig", "ohne geänderte Handschrift bleibt der Text")
        #expect(try store.loadMindInk(nodeID: four, boardID: map.id) == Data("fest".utf8))
        #expect(names(store, map.id) == [
            one.uuidString + ".data", one.uuidString + ".json", two.uuidString + ".data", two.uuidString + ".json", two.uuidString + ".txt",
            three.uuidString + ".json", four.uuidString + " 2.data", four.uuidString + ".data", map.id.uuidString + ".json"
        ].sorted())
        #expect(try resolver.resolveAll(now: T.at(22)).resolved == 0)
    }

    @Test("Bild am Knoten: zusätzliche Datei neben dem Knoten; Löschen des Knotens entfernt sie; Konfliktkopien nach jüngerem Stand")
    func nodeImage() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        let map = try store.createMindmap(title: "Thema", coverColorHex: "#333333", now: T.at(1))
        let directory = store.paths.mindNodes(map.id)
        let one = MindSupport.id(1), two = MindSupport.id(2), three = MindSupport.id(3)
        let node = MindNode(id: one, parentID: map.id, text: "mit Bild", modifiedAt: T.at(2))
        try store.saveMindNode(node, boardID: map.id)
        try store.saveMindNode(MindNode(id: two, parentID: map.id, text: "zweiter", modifiedAt: T.at(2)), boardID: map.id)
        let before = try Data(contentsOf: directory.appendingPathComponent(one.uuidString + ".json"))
        #expect(try store.loadMindImage(nodeID: one, boardID: map.id) == nil)
        #expect(try store.mindImageIDs(map.id).isEmpty)

        // Schreiben: Die Beschreibung des Knotens bleibt Byte für Byte, wie sie war.
        try store.saveMindImage(Data("bild".utf8), nodeID: one, boardID: map.id)
        #expect(try store.loadMindImage(nodeID: one, boardID: map.id) == Data("bild".utf8))
        #expect(try store.mindImageIDs(map.id) == [one])
        #expect(try Data(contentsOf: directory.appendingPathComponent(one.uuidString + ".json")) == before)
        #expect(try store.loadMindNodes(map.id).count == 3, "das Bild zählt nicht als Knoten")
        #expect(try store.boardStamps(map.id)["Knoten/" + one.uuidString + ".jpg"] != nil, "der Abgleich bemerkt das Bild")

        // Konfliktkopien: Die jüngere Kopie gewinnt, die ältere wird verworfen; eine Kopie ohne eigentliche Datei wird zur Datei.
        let resolver = ConflictResolver(store: store, mergeDrawings: Self.mergeLines)
        let own = directory.appendingPathComponent(one.uuidString + ".jpg")
        try FileManager.default.setAttributes([.modificationDate: T.at(100)], ofItemAtPath: own.path)
        let older = directory.appendingPathComponent(one.uuidString + " 2.jpg")
        try storage.writeRaw("alt", to: older)
        try FileManager.default.setAttributes([.modificationDate: T.at(50)], ofItemAtPath: older.path)
        #expect(try resolver.resolveAll(now: T.at(200)).resolved == 1)
        #expect(try store.loadMindImage(nodeID: one, boardID: map.id) == Data("bild".utf8), "die ältere Kopie ändert nichts")
        let newer = directory.appendingPathComponent(one.uuidString + " (Konfliktkopie).jpg")
        try storage.writeRaw("neu", to: newer)
        try FileManager.default.setAttributes([.modificationDate: T.at(150)], ofItemAtPath: newer.path)
        try storage.writeRaw("fremd", to: directory.appendingPathComponent(two.uuidString + " 2.jpg"))
        #expect(try resolver.resolveAll(now: T.at(201)).resolved == 2)
        #expect(try store.loadMindImage(nodeID: one, boardID: map.id) == Data("neu".utf8), "die jüngere Kopie gewinnt")
        #expect(try store.loadMindImage(nodeID: two, boardID: map.id) == Data("fremd".utf8), "nur als Kopie vorhanden: wird zur Datei")
        #expect(try store.mindImageIDs(map.id) == [one, two])
        #expect(try resolver.resolveAll(now: T.at(202)).resolved == 0)

        // Entfernen und Löschen des Knotens.
        try store.saveMindImage(nil, nodeID: two, boardID: map.id)
        #expect(try store.loadMindImage(nodeID: two, boardID: map.id) == nil)
        try store.saveMindChange(MindChange(entries: [MindChange.Entry(id: one, before: node, after: nil)]), boardID: map.id)
        #expect(try store.mindImageIDs(map.id).isEmpty, "mit dem Knoten verschwindet sein Bild")
        #expect(try store.loadMindImage(nodeID: three, boardID: map.id) == nil)

        // Duplizieren nimmt das Bild mit.
        try store.saveMindImage(Data("bleibt".utf8), nodeID: two, boardID: map.id)
        let copy = try store.duplicateNote(map.id, title: "Kopie", now: T.at(300))
        #expect(try store.mindImageIDs(copy.id) == [two])
    }

    @Test("Suche: Text und erkannte Handschrift der Knoten; Fundstelle ist der Knoten")
    func search() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        let map = try store.createMindmap(title: "Reise", coverColorHex: "#333333", now: T.at(1))
        let one = MindSupport.id(1), two = MindSupport.id(2), three = MindSupport.id(3)
        try store.saveMindNode(MindNode(id: one, parentID: map.id, text: "Strand und Meer", modifiedAt: T.at(2)), boardID: map.id)
        try store.saveMindNode(MindNode(id: two, parentID: map.id, text: "", modifiedAt: T.at(2)), boardID: map.id)
        try store.saveMindNode(MindNode(id: three, parentID: two, text: "Gebirge", modifiedAt: T.at(2)), boardID: map.id)
        try store.saveMindInk(Data("s".utf8), nodeID: two, boardID: map.id)
        try store.saveMindInkText("Fähre nach Rügen", nodeID: two, boardID: map.id)
        // Erkannter Text ohne Knoten: bleibt durchsuchbar, bis die Datei aufgeräumt ist.
        try store.saveMindInkText("Überbleibsel", nodeID: MindSupport.id(9), boardID: map.id)
        try store.saveMindInkText("Rest", nodeID: MindSupport.id(8), boardID: map.id)

        let texts = try store.boardSearchTexts(map.id)
        #expect(Set(texts) == ["Reise", "Strand und Meer", "Fähre nach Rügen", "Gebirge", "Überbleibsel", "Rest"])
        #expect(texts.suffix(2) == ["Rest", "Überbleibsel"], "Texte ohne Knoten stehen am Ende, nach Kennung geordnet")
        #expect(try store.mindSearchTexts(UUID()).isEmpty)

        #expect(try store.mindMatches(for: NoteSearch.terms("meer"), boardID: map.id) == [one])
        #expect(try store.mindMatches(for: NoteSearch.terms("rugen"), boardID: map.id) == [two], "ohne Akzente und Groß-/Kleinschreibung")
        #expect(try store.mindMatches(for: NoteSearch.terms("meer gebirge"), boardID: map.id) == [one, three])
        #expect(try store.mindMatches(for: NoteSearch.terms("r"), boardID: map.id) == [one, two, three, map.id].sorted { $0.uuidString < $1.uuidString })
        #expect(try store.mindMatches(for: NoteSearch.terms("wüste"), boardID: map.id).isEmpty)
        #expect(try store.mindMatches(for: [], boardID: map.id).isEmpty)

        // Die Bibliothek findet die Mindmap über Titel, Knotentext und Handschrift.
        #expect(NoteSearch.boardHit(for: NoteSearch.terms("fähre gebirge"), in: map, texts: texts) != nil)
        #expect(NoteSearch.boardHit(for: NoteSearch.terms("fähre wüste"), in: map, texts: texts) == nil)
    }
}
