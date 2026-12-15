//
//  MindTreeTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//
//  Zweck: Prüft den Knoten der Mindmap (Datei mit unbekannten Feldern,
//  Zusammenführen nach jüngerem Stand) und den Baum: Reparatur
//  beschädigter Verweise, Abfragen, alle Änderungen mit dem Stand davor
//  und danach, Rückgängig und Übernahme aus der Ablage.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

/// Hilfen für die Tests der Mindmap.
enum MindSupport {
    /// Fester Zeitpunkt der Tests.
    static let start = Date(timeIntervalSince1970: 1_800_000_000)
    /// Palette der Hauptäste.
    static let palette = ["#111111", "#222222", "#333333"]

    /// Kennung aus einer Zahl – so lassen sich Kennungen in Tests ordnen.
    ///
    /// - Parameter number: Zahl von 0 bis 0xFFFF.
    /// - Returns: Kennung, deren letzte Stellen die Zahl tragen.
    static func id(_ number: Int) -> UUID {
        let hex = String(number, radix: 16, uppercase: true)
        return UUID(uuidString: "00000000-0000-0000-0000-" + String(repeating: "0", count: 12 - hex.count) + hex) ?? UUID()
    }

    /// Zeitpunkt einige Sekunden nach dem Anfang.
    ///
    /// - Parameter seconds: Sekunden nach `start`.
    /// - Returns: Zeitpunkt.
    static func time(_ seconds: Double) -> Date {
        start.addingTimeInterval(seconds)
    }

    /// Knoten mit Kennung aus einer Zahl.
    ///
    /// - Parameters:
    ///   - number: Zahl der Kennung.
    ///   - parent: Zahl der Kennung des Elternknotens oder `nil`.
    ///   - order: Reihenfolge.
    ///   - text: Text.
    /// - Returns: Knoten.
    static func node(_ number: Int, parent: Int?, order: Double = 0, text: String = "") -> MindNode {
        MindNode(id: id(number), parentID: parent.map(id), order: order, text: text.isEmpty ? "K\(number)" : text, modifiedAt: start)
    }

    /// Baum mit dem Thema 0 und den Hauptästen 1 (Kinder 3, 4; Enkel 5 unter 3) und 2.
    ///
    /// - Returns: Baum.
    static func sample() -> MindTree {
        MindTree(
            rootID: id(0), title: "Thema",
            nodes: [
                node(0, parent: nil, text: "Thema"), node(1, parent: 0, order: 1), node(2, parent: 0, order: 2),
                node(3, parent: 1, order: 1), node(4, parent: 1, order: 2), node(5, parent: 3, order: 1)
            ],
            now: start
        )
    }
}

@Suite("Mindmap: Knoten und Baum")
struct MindTreeTests {
    /// Kürzel für die Kennung aus einer Zahl.
    private func id(_ number: Int) -> UUID {
        MindSupport.id(number)
    }

    @Test("Datei eines Knotens: alle Felder hin und zurück, unbekannte Felder bleiben erhalten")
    func nodeFile() throws {
        var node = MindNode(id: id(7), parentID: id(1), order: 2.5, text: "Idee", colorHex: "#AABBCC", modifiedAt: MindSupport.time(0.7))
        node.position = MindVector(x: 120, y: -40)
        node.isCollapsed = true
        node.inkSize = MindVector(CGSize(width: 200, height: 80))
        #expect(node.modifiedAt == MindSupport.start, "Zeitpunkte gelten auf ganze Sekunden")
        #expect(node.hasInk && node.inkSize?.cgSize == CGSize(width: 200, height: 80))
        #expect(node.position?.cgPoint == CGPoint(x: 120, y: -40))

        let data = try StorageCoding.encode(node)
        let read = try StorageCoding.decode(MindNode.self, from: data, name: "knoten")
        #expect(read == node)

        var fields = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        fields["spaeter"] = ["wert": 3, "liste": [1, 2]]
        fields["kennzeichen"] = "neu"
        let extended = try JSONSerialization.data(withJSONObject: fields)
        var newer = try StorageCoding.decode(MindNode.self, from: extended, name: "knoten")
        #expect(newer.unknownFields.count == 2)
        newer.text = "geändert"
        let written = try #require(try JSONSerialization.jsonObject(with: StorageCoding.encode(newer)) as? [String: Any])
        #expect(written["kennzeichen"] as? String == "neu")
        #expect((written["spaeter"] as? [String: Any])?["wert"] as? Int == 3)
        #expect(written["text"] as? String == "geändert")
    }

    @Test("Datei eines Knotens: Vorgaben für fehlende Felder, unbrauchbare Zahlen, fehlende Pflichtfelder")
    func nodeDefaults() throws {
        let time = "2027-01-15T08:00:00Z"
        let minimal = Data("{\"id\":\"\(id(3).uuidString)\",\"modifiedAt\":\"\(time)\"}".utf8)
        let node = try StorageCoding.decode(MindNode.self, from: minimal, name: "knoten")
        #expect(node.parentID == nil && node.order == 0 && node.text.isEmpty && node.position == nil)
        #expect(!node.isCollapsed && !node.hasInk && node.colorHex == nil && node.formatVersion == 1)
        #expect(node.trimmedText.isEmpty)

        let odd = Data("{\"id\":\"\(id(3).uuidString)\",\"modifiedAt\":\"\(time)\",\"text\":\"  a \\n\",\"position\":{\"x\":1e999,\"y\":2}}".utf8)
        let repaired = try? StorageCoding.decode(MindNode.self, from: odd, name: "knoten")
        #expect(repaired == nil || repaired?.position == nil, "eine Lage ohne endliche Zahlen gilt als nicht gesetzt")
        #expect(!MindVector(x: .infinity, y: 0).isFinite && !MindVector(x: 0, y: .nan).isFinite)
        #expect(MindVector(x: -3, y: 4).cgSize == CGSize(width: 0, height: 4))

        #expect(throws: (any Error).self) {
            _ = try StorageCoding.decode(MindNode.self, from: Data("{\"text\":\"ohne Kennung\"}".utf8), name: "knoten")
        }
        #expect(throws: (any Error).self) {
            _ = try StorageCoding.decode(MindNode.self, from: Data("{\"id\":\"\(id(3).uuidString)\"}".utf8), name: "knoten")
        }
    }

    @Test("Zusammenführen je Knoten: Der jüngere Stand gewinnt, bei Gleichstand die eigentliche Datei")
    func mergeNodes() {
        var primary = MindSupport.node(1, parent: 0, text: "alt")
        var other = MindSupport.node(1, parent: 0, text: "neu")
        other.modifiedAt = MindSupport.time(5)
        #expect(MindNode.merged(primary, other).text == "neu")
        #expect(MindNode.merged(other, primary).text == "neu")
        primary.modifiedAt = MindSupport.time(5)
        #expect(MindNode.merged(primary, other).text == "alt")
    }

    @Test("Baum lesen: Kinder in Reihenfolge, Tiefe, Äste, Sichtbarkeit")
    func queries() {
        var tree = MindSupport.sample()
        #expect(tree.repairedIDs.isEmpty)
        #expect(tree.root.text == "Thema" && tree.rootID == id(0))
        #expect(tree.childIDs(of: id(0)) == [id(1), id(2)])
        #expect(tree.children(of: id(1)).map(\.id) == [id(3), id(4)])
        #expect(tree.childIDs(of: id(5)).isEmpty && tree.childIDs(of: id(99)).isEmpty)
        #expect(tree.node(id(99)) == nil)
        #expect(tree.depth(of: id(0)) == 0 && tree.depth(of: id(1)) == 1 && tree.depth(of: id(5)) == 3 && tree.depth(of: id(99)) == 0)
        #expect(tree.isDescendant(id(5), of: id(1)) && tree.isDescendant(id(5), of: id(0)))
        #expect(!tree.isDescendant(id(1), of: id(5)) && !tree.isDescendant(id(1), of: id(1)) && !tree.isDescendant(id(2), of: id(1)))
        #expect(tree.subtreeIDs(of: id(1)) == [id(1), id(3), id(5), id(4)])
        #expect(tree.subtreeIDs(of: id(99)).isEmpty)
        #expect(tree.descendantCount(of: id(1)) == 3 && tree.descendantCount(of: id(5)) == 0 && tree.descendantCount(of: id(99)) == 0)
        #expect(tree.mainBranchID(of: id(5)) == id(1) && tree.mainBranchID(of: id(2)) == id(2) && tree.mainBranchID(of: id(0)) == nil)
        #expect(tree.visibleIDs == [id(0), id(1), id(3), id(5), id(4), id(2)])
        #expect(tree.hiddenCount(of: id(1)) == 0)

        let collapsed = tree.setCollapsed(true, of: id(1), now: MindSupport.time(1))
        #expect(collapsed?.entries.count == 1)
        #expect(tree.hiddenCount(of: id(1)) == 3)
        #expect(tree.visibleIDs == [id(0), id(1), id(2)])
        #expect(tree.isVisible(id(1)) && !tree.isVisible(id(3)) && !tree.isVisible(id(5)) && !tree.isVisible(id(99)))
        #expect(tree.visibleChildIDs(of: id(1)).isEmpty && tree.visibleChildIDs(of: id(0)) == [id(1), id(2)])
        let outcome1 = tree.setCollapsed(true, of: id(1), now: MindSupport.time(2))
        #expect(outcome1 == nil, "schon eingeklappt")
        let outcome2 = tree.setCollapsed(true, of: id(5), now: MindSupport.time(2))
        #expect(outcome2 == nil, "ein Blatt lässt sich nicht einklappen")
        let outcome3 = tree.setCollapsed(false, of: id(1), now: MindSupport.time(2))
        #expect(outcome3 != nil)
        #expect(tree.isVisible(id(5)))
    }

    @Test("Gleiche Reihenfolge: Die Kennung entscheidet; doppelte Kennung: Der jüngere Stand gilt")
    func orderTies() {
        var late = MindSupport.node(2, parent: 0, order: 1, text: "jünger")
        late.modifiedAt = MindSupport.time(9)
        let tree = MindTree(
            rootID: id(0), title: "T",
            nodes: [MindSupport.node(0, parent: nil), MindSupport.node(3, parent: 0, order: 1), MindSupport.node(2, parent: 0, order: 1), late,
                    MindSupport.node(1, parent: 0, order: 4)],
            now: MindSupport.start
        )
        #expect(tree.childIDs(of: id(0)) == [id(2), id(3), id(1)])
        #expect(tree.node(id(2))?.text == "jünger")
    }

    @Test("Ein Knoten, dessen Elternknoten fehlt, hängt am Thema und wird nicht verworfen")
    func orphans() {
        let tree = MindTree(
            rootID: id(0), title: "Thema",
            nodes: [
                MindSupport.node(0, parent: nil), MindSupport.node(1, parent: 0), MindSupport.node(2, parent: 77, text: "verwaist"),
                MindSupport.node(3, parent: 2), MindSupport.node(4, parent: nil, text: "ohne Eltern"), MindSupport.node(5, parent: 5, text: "sich selbst")
            ],
            now: MindSupport.start
        )
        #expect(tree.nodes.count == 6, "kein Knoten geht verloren")
        #expect(tree.node(id(2))?.parentID == id(0) && tree.node(id(4))?.parentID == id(0) && tree.node(id(5))?.parentID == id(0))
        #expect(tree.node(id(3))?.parentID == id(2), "der Ast unter dem verwaisten Knoten bleibt beisammen")
        #expect(tree.repairedIDs == [id(2), id(4), id(5)])
        #expect(Set(tree.visibleIDs) == Set(tree.nodes.keys))
    }

    @Test("Fehlt das Thema, entsteht es mit dem Titel; ein Thema mit Elternknoten verliert ihn")
    func missingRoot() {
        let lost = MindTree(rootID: id(0), title: "Urlaub", nodes: [MindSupport.node(1, parent: 0), MindSupport.node(2, parent: 1)], now: MindSupport.time(3))
        #expect(lost.root.text == "Urlaub" && lost.root.parentID == nil && lost.root.modifiedAt == MindSupport.time(3))
        #expect(lost.repairedIDs == [id(0)])
        #expect(lost.childIDs(of: id(0)) == [id(1)] && lost.childIDs(of: id(1)) == [id(2)])

        let bent = MindTree(rootID: id(0), title: "T", nodes: [MindSupport.node(0, parent: 1), MindSupport.node(1, parent: 0)], now: MindSupport.start)
        #expect(bent.root.parentID == nil && bent.node(id(1))?.parentID == id(0))
        #expect(bent.repairedIDs == [id(0)])

        // Kopie einer Mindmap: Die Kennung der Fläche ist neu, Thema ist der Knoten ohne Elternknoten.
        let copied = MindTree(
            rootID: id(50), title: "Kopie",
            nodes: [MindSupport.node(4, parent: nil, text: "zweiter"), MindSupport.node(3, parent: nil, text: "erster"), MindSupport.node(5, parent: 4)],
            now: MindSupport.start
        )
        #expect(copied.rootID == id(3) && copied.root.text == "erster", "bei mehreren entscheidet die kleinste Kennung")
        #expect(copied.node(id(4))?.parentID == id(3) && copied.node(id(5))?.parentID == id(4) && copied.nodes.count == 3)
        #expect(copied.repairedIDs == [id(4)])

        let empty = MindTree(rootID: id(0), title: "Leer", nodes: [], now: MindSupport.start)
        #expect(empty.nodes.count == 1 && empty.visibleIDs == [id(0)])
    }

    @Test("Ein Kreis in den Verweisen wird aufgelöst: Der Knoten mit der kleinsten Kennung hängt am Thema")
    func cycles() {
        let tree = MindTree(
            rootID: id(0), title: "T",
            nodes: [
                MindSupport.node(0, parent: nil), MindSupport.node(6, parent: 8), MindSupport.node(7, parent: 6), MindSupport.node(8, parent: 7),
                MindSupport.node(9, parent: 8, text: "hängt am Kreis"), MindSupport.node(1, parent: 0)
            ],
            now: MindSupport.start
        )
        #expect(tree.nodes.count == 6)
        #expect(tree.node(id(6))?.parentID == id(0), "der Kreis 6 → 8 → 7 → 6 ist bei 6 geöffnet")
        #expect(tree.node(id(7))?.parentID == id(6) && tree.node(id(8))?.parentID == id(7) && tree.node(id(9))?.parentID == id(8))
        #expect(tree.repairedIDs == [id(6)])
        #expect(Set(tree.subtreeIDs(of: id(0))) == Set(tree.nodes.keys), "jeder Knoten ist vom Thema aus erreichbar")
        #expect(tree.depth(of: id(9)) == 4)

        let pair = MindTree(rootID: id(0), title: "T", nodes: [MindSupport.node(0, parent: nil), MindSupport.node(4, parent: 3), MindSupport.node(3, parent: 4)], now: MindSupport.start)
        #expect(pair.node(id(3))?.parentID == id(0) && pair.node(id(4))?.parentID == id(3))
    }

    @Test("Unterpunkt und Nachbarpunkt: Reihenfolge, Farbe der Hauptäste, eingeklappter Elternknoten klappt aus")
    func addNodes() throws {
        var tree = MindTree(rootID: id(0), title: "Thema", nodes: [], now: MindSupport.start)
        let palette = MindSupport.palette
        let outcome4 = tree.addChild(of: id(0), id: id(1), text: "A", palette: palette, now: MindSupport.time(1))
        let first = try #require(outcome4)
        #expect(first.entries.count == 1 && first.entries[0].before == nil && first.entries[0].after?.text == "A")
        #expect(first.written.map(\.id) == [id(1)] && first.removedIDs.isEmpty)
        #expect(tree.node(id(1))?.colorHex == "#111111" && tree.node(id(1))?.modifiedAt == MindSupport.time(1))
        _ = tree.addChild(of: id(0), id: id(2), palette: palette, now: MindSupport.time(2))
        _ = tree.addChild(of: id(0), id: id(3), palette: palette, now: MindSupport.time(3))
        _ = tree.addChild(of: id(0), id: id(4), palette: palette, now: MindSupport.time(4))
        #expect(tree.children(of: id(0)).map(\.colorHex) == ["#111111", "#222222", "#333333", "#111111"])
        #expect(tree.childIDs(of: id(0)) == [id(1), id(2), id(3), id(4)])

        // Unterpunkt eines Hauptasts: erbt die Farbe.
        _ = tree.addChild(of: id(1), id: id(10), palette: palette, now: MindSupport.time(5))
        #expect(tree.node(id(10))?.colorHex == nil && tree.colorHex(of: id(10)) == "#111111")

        // Nachbarpunkt direkt hinter dem Knoten.
        let outcome5 = tree.addSibling(of: id(1), id: id(5), palette: palette, now: MindSupport.time(6))
        let sibling = try #require(outcome5)
        #expect(sibling.entries.count == 1)
        #expect(tree.childIDs(of: id(0)) == [id(1), id(5), id(2), id(3), id(4)])
        #expect(tree.node(id(5))?.colorHex == "#222222", "die seltenste Farbe der Palette")
        _ = tree.addSibling(of: id(4), id: id(6), palette: palette, now: MindSupport.time(7))
        #expect(tree.childIDs(of: id(0)).last == id(6))
        _ = tree.addSibling(of: id(10), id: id(11), palette: palette, now: MindSupport.time(8))
        #expect(tree.childIDs(of: id(1)) == [id(10), id(11)] && tree.node(id(11))?.colorHex == nil)
        // Nachbarpunkt des Themas: ein Unterpunkt.
        _ = tree.addSibling(of: id(0), id: id(7), palette: palette, now: MindSupport.time(9))
        #expect(tree.node(id(7))?.parentID == id(0))

        // Eingeklappter Elternknoten klappt aus.
        _ = tree.setCollapsed(true, of: id(1), now: MindSupport.time(10))
        let outcome6 = tree.addChild(of: id(1), id: id(12), palette: palette, now: MindSupport.time(11))
        let shown = try #require(outcome6)
        #expect(shown.entries.map(\.id) == [id(1), id(12)])
        #expect(tree.node(id(1))?.isCollapsed == false && tree.isVisible(id(12)))

        let outcome7 = tree.addChild(of: id(99), palette: palette, now: MindSupport.start)
        #expect(outcome7 == nil)
        let outcome8 = tree.addChild(of: id(0), id: id(1), palette: palette, now: MindSupport.start)
        #expect(outcome8 == nil, "vergebene Kennung")
        let outcome9 = tree.addSibling(of: id(99), palette: palette, now: MindSupport.start)
        #expect(outcome9 == nil)
        let outcome10 = tree.addSibling(of: id(1), id: id(2), palette: palette, now: MindSupport.start)
        #expect(outcome10 == nil)
        #expect(tree.nextBranchColor(palette: []) == nil)
    }

    @Test("Text, Farbe, Lage und Handschrift: Nur echte Änderungen zählen")
    func updates() throws {
        var tree = MindSupport.sample()
        let outcome11 = tree.setText("Neu", of: id(3), now: MindSupport.time(1))
        let text = try #require(outcome11)
        #expect(text.entries[0].before?.text == "K3" && text.entries[0].after?.text == "Neu")
        let outcome12 = tree.setText("Neu", of: id(3), now: MindSupport.time(2))
        #expect(outcome12 == nil)
        let outcome13 = tree.setText("x", of: id(99), now: MindSupport.time(2))
        #expect(outcome13 == nil)
        #expect(tree.node(id(3))?.modifiedAt == MindSupport.time(1))

        #expect(tree.colorHex(of: id(5)) == nil && tree.colorHex(of: id(0)) == nil && tree.colorHex(of: id(99)) == nil)
        _ = tree.setColor("#ABCDEF", of: id(1), now: MindSupport.time(3))
        #expect(tree.colorHex(of: id(5)) == "#ABCDEF" && tree.colorHex(of: id(1)) == "#ABCDEF")
        _ = tree.setColor("#00FF00", of: id(3), now: MindSupport.time(4))
        #expect(tree.colorHex(of: id(5)) == "#00FF00" && tree.colorHex(of: id(4)) == "#ABCDEF")
        _ = tree.setColor("#FF0000", of: id(0), now: MindSupport.time(5))
        #expect(tree.colorHex(of: id(0)) == "#FF0000" && tree.colorHex(of: id(2)) == nil, "das Thema gibt seine Farbe nicht weiter")
        let outcome14 = tree.setColor(nil, of: id(3), now: MindSupport.time(6))
        #expect(outcome14 != nil)
        let outcome15 = tree.setColor(nil, of: id(3), now: MindSupport.time(7))
        #expect(outcome15 == nil)

        let outcome16 = tree.setPosition(MindVector(x: 200, y: 30), of: id(4), now: MindSupport.time(8))
        #expect(outcome16 != nil)
        let outcome17 = tree.setPosition(MindVector(x: 200, y: 30), of: id(4), now: MindSupport.time(9))
        #expect(outcome17 == nil)
        let outcome18 = tree.setPosition(MindVector(x: .nan, y: 0), of: id(4), now: MindSupport.time(9))
        #expect(outcome18 == nil)
        #expect(tree.node(id(4))?.position == MindVector(x: 200, y: 30))
        let outcome19 = tree.setInkSize(MindVector(x: 90, y: 40), of: id(4), now: MindSupport.time(10))
        #expect(outcome19 != nil)
        #expect(tree.node(id(4))?.hasInk == true)
        let outcome20 = tree.setInkSize(nil, of: id(4), now: MindSupport.time(11))
        #expect(outcome20 != nil)

        // Neu anordnen: Ast und ganze Mindmap; das Thema bleibt.
        _ = tree.setPosition(MindVector(x: 10, y: 10), of: id(0), now: MindSupport.time(12))
        _ = tree.setPosition(MindVector(x: -50, y: 0), of: id(2), now: MindSupport.time(12))
        _ = tree.setPosition(MindVector(x: 60, y: 5), of: id(5), now: MindSupport.time(12))
        let outcome21 = tree.rearrange(id(1), now: MindSupport.time(13))
        let branch = try #require(outcome21)
        #expect(Set(branch.entries.map(\.id)) == [id(4), id(5)])
        #expect(tree.node(id(2))?.position != nil)
        let outcome22 = tree.rearrange(id(1), now: MindSupport.time(14))
        #expect(outcome22 == nil)
        let outcome23 = tree.rearrange(now: MindSupport.time(15))
        let all = try #require(outcome23)
        #expect(all.entries.map(\.id) == [id(2)])
        #expect(tree.root.position == MindVector(x: 10, y: 10))
        let outcome24 = tree.rearrange(id(99), now: MindSupport.time(16))
        #expect(outcome24 == nil)
    }

    @Test("Umhängen: nicht unter den eigenen Ast; Lage verfällt, Farbe folgt dem neuen Ast")
    func reparent() throws {
        var tree = MindSupport.sample()
        let palette = MindSupport.palette
        _ = tree.setColor("#111111", of: id(1), now: MindSupport.time(1))
        _ = tree.setColor("#222222", of: id(2), now: MindSupport.time(1))
        #expect(!tree.canReparent(id(0), under: id(2)), "das Thema bleibt")
        #expect(!tree.canReparent(id(1), under: id(1)) && !tree.canReparent(id(1), under: id(5)) && !tree.canReparent(id(1), under: id(3)))
        #expect(!tree.canReparent(id(3), under: id(1)), "hängt dort schon")
        #expect(!tree.canReparent(id(3), under: id(99)) && !tree.canReparent(id(99), under: id(1)))
        #expect(tree.canReparent(id(3), under: id(2)) && tree.canReparent(id(5), under: id(0)) && tree.canReparent(id(2), under: id(5)))
        let outcome25 = tree.reparent(id(1), under: id(5), palette: palette, now: MindSupport.time(2))
        #expect(outcome25 == nil)

        _ = tree.setPosition(MindVector(x: 300, y: 0), of: id(3), now: MindSupport.time(2))
        _ = tree.setPosition(MindVector(x: 40, y: 40), of: id(5), now: MindSupport.time(2))
        let outcome26 = tree.reparent(id(3), under: id(2), palette: palette, now: MindSupport.time(3))
        let moved = try #require(outcome26)
        #expect(moved.entries.map(\.id) == [id(3)])
        #expect(tree.childIDs(of: id(2)) == [id(3)] && tree.childIDs(of: id(1)) == [id(4)])
        #expect(tree.node(id(3))?.position == nil && tree.node(id(5))?.position != nil, "der Ast behält seine Lage zum Knoten")
        #expect(tree.colorHex(of: id(5)) == "#222222")

        // Wird Hauptast: bekommt eine Farbe der Palette.
        let outcome27 = tree.reparent(id(5), under: id(0), palette: palette, now: MindSupport.time(4))
        let main = try #require(outcome27)
        #expect(main.entries[0].after?.colorHex == "#333333")
        #expect(tree.childIDs(of: id(0)) == [id(1), id(2), id(5)])
        // Hauptast verlässt das Thema: erbt.
        _ = tree.reparent(id(5), under: id(4), palette: palette, now: MindSupport.time(5))
        #expect(tree.node(id(5))?.colorHex == nil && tree.colorHex(of: id(5)) == "#111111")

        // Eingeklapptes Ziel klappt aus.
        _ = tree.setCollapsed(true, of: id(2), now: MindSupport.time(6))
        let outcome28 = tree.reparent(id(4), under: id(2), palette: palette, now: MindSupport.time(7))
        let opened = try #require(outcome28)
        #expect(opened.entries.map(\.id) == [id(2), id(4)])
        #expect(tree.node(id(2))?.isCollapsed == false)
        #expect(tree.childIDs(of: id(2)) == [id(3), id(4)], "hinter das letzte Kind")
    }

    @Test("Löschen samt Ast, Rückgängig und Wiederherstellen")
    func removeAndUndo() throws {
        var tree = MindSupport.sample()
        let outcome29 = tree.remove(id(0), now: MindSupport.time(1))
        #expect(outcome29 == nil, "das Thema lässt sich nicht löschen")
        let outcome30 = tree.remove(id(99), now: MindSupport.time(1))
        #expect(outcome30 == nil)
        let before = tree
        let outcome31 = tree.remove(id(1), now: MindSupport.time(2))
        let removed = try #require(outcome31)
        #expect(Set(removed.removedIDs) == [id(1), id(3), id(4), id(5)] && removed.written.isEmpty && !removed.isEmpty)
        #expect(tree.nodes.count == 2 && tree.childIDs(of: id(0)) == [id(2)])

        // Rückgängig: Der Ast ist wieder da, mit neuer Änderungszeit.
        let undone = tree.apply(removed.reversed, now: MindSupport.time(3))
        #expect(undone.written.count == 4 && undone.removedIDs.isEmpty)
        #expect(tree.visibleIDs == before.visibleIDs)
        #expect(tree.node(id(5))?.parentID == id(3) && tree.node(id(5))?.modifiedAt == MindSupport.time(3))
        // Wiederherstellen: wieder gelöscht.
        let redone = tree.apply(undone.reversed, now: MindSupport.time(4))
        #expect(Set(redone.removedIDs) == [id(1), id(3), id(4), id(5)])
        #expect(tree.nodes.count == 2)
        let outcome32 = tree.apply(redone, now: MindSupport.time(5))
        #expect(outcome32.isEmpty, "schon gelöschte Knoten zählen nicht noch einmal")
        #expect(MindChange().isEmpty && MindChange().reversed.isEmpty)

        // Mehrere Einträge zu einem Knoten: Der letzte Stand gilt.
        var other = MindSupport.sample()
        let outcome33 = other.setText("eins", of: id(2), now: MindSupport.time(6))
        let one = try #require(outcome33)
        let outcome34 = other.setText("zwei", of: id(2), now: MindSupport.time(7))
        let two = try #require(outcome34)
        let both = MindChange(entries: one.entries + two.entries)
        var fresh = MindSupport.sample()
        let outcome35 = fresh.apply(both, now: MindSupport.time(8))
        #expect(outcome35.entries.count == 1)
        #expect(fresh.node(id(2))?.text == "zwei")
        let outcome36 = fresh.apply(both.reversed, now: MindSupport.time(9))
        #expect(outcome36.entries.count == 1)
        #expect(fresh.node(id(2))?.text == "K2")
    }

    @Test("Übernahme aus der Ablage: jüngerer Stand je Knoten, gelöschte Knoten fallen weg, Ungeschriebenes bleibt")
    func adopt() {
        var tree = MindSupport.sample()
        _ = tree.addChild(of: id(2), id: id(20), text: "noch nicht geschrieben", palette: [], now: MindSupport.time(1))
        var newer = MindSupport.node(3, parent: 1, order: 1, text: "vom anderen Gerät")
        newer.modifiedAt = MindSupport.time(30)
        var older = MindSupport.node(4, parent: 1, order: 2, text: "veraltet")
        older.modifiedAt = MindSupport.time(-30)
        let stored = [
            MindSupport.node(0, parent: nil, text: "Thema"), MindSupport.node(1, parent: 0, order: 1), MindSupport.node(2, parent: 0, order: 2),
            newer, older, MindSupport.node(30, parent: 77, text: "fremd, verwaist")
        ]
        let outcome37 = tree.adopt(stored, keeping: [id(20)], title: "Thema", now: MindSupport.time(40))
        #expect(outcome37)
        #expect(tree.node(id(3))?.text == "vom anderen Gerät")
        #expect(tree.node(id(4))?.text == "K4", "der eigene Stand ist jünger")
        #expect(tree.node(id(5)) == nil, "auf dem anderen Gerät gelöscht")
        #expect(tree.node(id(20)) != nil, "noch nicht geschrieben")
        #expect(tree.node(id(30))?.parentID == id(0) && tree.repairedIDs.contains(id(30)))
        let outcome38 = tree.adopt(tree.nodes.values.filter { $0.id != tree.rootID }, keeping: [], title: "Thema", now: MindSupport.time(50))
        #expect(!outcome38,
                "das Thema bleibt auch ohne Datei; sonst ändert sich nichts")
    }
}
