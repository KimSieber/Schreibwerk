//
//  MindLayoutTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//
//  Zweck: Prüft die Anordnung der Mindmap – Thema in der Mitte, Äste
//  ausgewogen nach beiden Seiten, keine Überdeckung, von Hand gesetzte
//  Knoten, eingeklappte Äste –, den Verlauf der Verbindungen und den
//  gegliederten Text.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Mindmap: Anordnung, Verbindungen, gegliederter Text")
struct MindLayoutTests {
    /// Kürzel für die Kennung aus einer Zahl.
    private func id(_ number: Int) -> UUID {
        MindSupport.id(number)
    }

    /// Prüft, dass sich keine zwei Rahmen überdecken.
    ///
    /// - Parameter layout: Anordnung.
    /// - Returns: Paare von Kennungen, deren Rahmen sich überdecken.
    private func overlaps(in layout: MindLayout) -> [(UUID, UUID)] {
        let ids = layout.order
        var found: [(UUID, UUID)] = []
        for (index, first) in ids.enumerated() {
            for second in ids[(index + 1)...] {
                if let one = layout.frames[first], let two = layout.frames[second], one.insetBy(dx: 0.5, dy: 0.5).intersects(two) {
                    found.append((first, second))
                }
            }
        }
        return found
    }

    /// Baum mit vielen Ästen unterschiedlicher Tiefe und Größe.
    ///
    /// - Parameter branches: Zahl der Hauptäste.
    /// - Returns: Baum und Größen der Knoten.
    private func large(branches: Int) -> (tree: MindTree, sizes: [UUID: CGSize]) {
        var nodes = [MindSupport.node(0, parent: nil, text: "Thema")]
        var sizes: [UUID: CGSize] = [id(0): CGSize(width: 180, height: 60)]
        var next = 1
        for branch in 0 ..< branches {
            let main = next
            nodes.append(MindSupport.node(main, parent: 0, order: Double(branch)))
            sizes[id(main)] = CGSize(width: 100 + Double(branch % 4) * 30, height: 36)
            next += 1
            for child in 0 ..< (branch % 5) {
                let sub = next
                nodes.append(MindSupport.node(sub, parent: main, order: Double(child)))
                sizes[id(sub)] = CGSize(width: 80 + Double(child) * 25, height: 30 + Double((branch + child) % 3) * 40)
                next += 1
                for leaf in 0 ..< ((branch + child) % 3) {
                    nodes.append(MindSupport.node(next, parent: sub, order: Double(leaf)))
                    sizes[id(next)] = CGSize(width: 60 + Double(leaf) * 50, height: 28)
                    next += 1
                }
            }
        }
        return (MindTree(rootID: id(0), title: "Thema", nodes: nodes, now: MindSupport.start), sizes)
    }

    @Test("Thema in der Mitte; ein Ast rechts, zwei Äste rechts und links, auf gleicher Höhe wie das Thema")
    func smallMaps() {
        let alone = MindLayout(tree: MindTree(rootID: id(0), title: "T", nodes: [], now: MindSupport.start), sizes: [:])
        #expect(alone.frames[id(0)] == CGRect(x: -60, y: -20, width: 120, height: 40), "ohne bekannte Größe gilt die Vorgabe")
        #expect(alone.order == [id(0)] && alone.bounds == alone.frames[id(0)])

        let size = CGSize(width: 100, height: 40)
        let one = MindTree(rootID: id(0), title: "T", nodes: [MindSupport.node(0, parent: nil), MindSupport.node(1, parent: 0)], now: MindSupport.start)
        let single = MindLayout(tree: one, sizes: [id(0): size, id(1): size])
        let singleFrame = single.frames[id(1)] ?? .zero
        #expect(Double(singleFrame.minX) == 50 + MindLayout.levelGap && singleFrame.midY == 0 && singleFrame.size == size)
        #expect(single.sides[id(1)] == .right)

        let two = MindTree(
            rootID: id(0), title: "T",
            nodes: [MindSupport.node(0, parent: nil), MindSupport.node(1, parent: 0, order: 1), MindSupport.node(2, parent: 0, order: 2)],
            now: MindSupport.start
        )
        let both = MindLayout(tree: two, sizes: [id(0): size, id(1): size, id(2): size])
        #expect(both.sides[id(1)] == .right && both.sides[id(2)] == .left)
        #expect(both.frames[id(1)]?.midY == 0 && both.frames[id(2)]?.midY == 0)
        let leftEdge = Double(both.frames[id(2)]?.maxX ?? 0)
        #expect(leftEdge == -50 - MindLayout.levelGap)
        #expect(MindSide.right.sign == 1 && MindSide.left.sign == -1)
    }

    @Test("Kinder stehen übereinander neben dem Elternknoten, mittig zu ihm; Äste wachsen vom Thema weg")
    func stacking() throws {
        let tree = MindSupport.sample()
        let size = CGSize(width: 100, height: 40)
        let layout = MindLayout(tree: tree, sizes: Dictionary(uniqueKeysWithValues: tree.nodes.keys.map { ($0, size) }))
        let first = try #require(layout.frames[id(1)]), third = try #require(layout.frames[id(3)])
        let fourth = try #require(layout.frames[id(4)]), fifth = try #require(layout.frames[id(5)])
        let second = try #require(layout.frames[id(2)])
        #expect(layout.sides[id(1)] == .right && layout.sides[id(3)] == .right && layout.sides[id(5)] == .right)
        #expect(layout.sides[id(2)] == .left)
        let firstStep = Double(third.minX - first.maxX), secondStep = Double(fifth.minX - third.maxX)
        #expect(firstStep == MindLayout.levelGap && secondStep == MindLayout.levelGap)
        #expect(third.midX == fourth.midX, "Geschwister stehen in einer Spalte")
        let between = Double(fourth.minY - third.maxY)
        #expect(between == MindLayout.siblingGap)
        let middle = Double((third.midY + fourth.midY) / 2)
        #expect(abs(middle - Double(first.midY)) < 0.001, "die Kinder stehen mittig zum Elternknoten")
        #expect(fifth.midY == third.midY)
        #expect(second.maxX < 0 && first.minX > 0)
        #expect(overlaps(in: layout).isEmpty)
        #expect(layout.order == tree.visibleIDs)
    }

    @Test("Ausgewogen nach beiden Seiten und ohne Überdeckung – auch bei vielen Ästen unterschiedlicher Größe")
    func balanceAndNoOverlap() throws {
        for branches in [3, 4, 7, 12, 25] {
            let (tree, sizes) = large(branches: branches)
            let layout = MindLayout(tree: tree, sizes: sizes)
            #expect(layout.frames.count == tree.nodes.count)
            #expect(overlaps(in: layout).isEmpty, "\(branches) Äste")
            let mains = tree.childIDs(of: id(0))
            let right = mains.filter { layout.sides[$0] == .right }, left = mains.filter { layout.sides[$0] == .left }
            #expect(!right.isEmpty && !left.isEmpty)
            #expect(right + left == mains, "die Reihenfolge bleibt: erst die rechte Seite, dann die linke")
            let height = { (ids: [UUID]) -> Double in
                let frames = ids.flatMap { tree.subtreeIDs(of: $0) }.compactMap { layout.frames[$0] }
                return Double((frames.map(\.maxY).max() ?? 0) - (frames.map(\.minY).min() ?? 0))
            }
            let tallest = mains.map { height([$0]) }.max() ?? 0
            #expect(abs(height(right) - height(left)) <= tallest + MindLayout.siblingGap, "die Seiten unterscheiden sich höchstens um einen Ast")
            // Jeder Ast liegt ganz auf seiner Seite des Themas.
            let root = try #require(layout.frames[id(0)])
            for main in mains {
                for key in tree.subtreeIDs(of: main) {
                    let frame = try #require(layout.frames[key])
                    #expect(layout.sides[main] == .right ? frame.minX > root.maxX : frame.maxX < root.minX)
                }
            }
        }
    }

    @Test("Eingeklappte Äste brauchen keinen Platz; ihre Knoten sind nicht angeordnet")
    func collapsed() throws {
        var tree = MindSupport.sample()
        let size = CGSize(width: 100, height: 40)
        let sizes = Dictionary(uniqueKeysWithValues: tree.nodes.keys.map { ($0, size) })
        let open = MindLayout(tree: tree, sizes: sizes)
        _ = tree.setCollapsed(true, of: id(1), now: MindSupport.time(1))
        let closed = MindLayout(tree: tree, sizes: sizes)
        #expect(closed.frames.count == 3 && closed.frames[id(3)] == nil && closed.frames[id(5)] == nil)
        #expect(closed.order == [id(0), id(1), id(2)])
        #expect(try #require(closed.bounds).height < (try #require(open.bounds)).height)
        #expect(closed.connectors(tree: tree).map(\.childID) == [id(1), id(2)])
    }

    @Test("Von Hand gesetzte Knoten bleiben, wo sie sind; ihr Ast folgt, die Geschwister rücken zusammen")
    func manualPositions() throws {
        var tree = MindSupport.sample()
        let size = CGSize(width: 100, height: 40)
        let sizes = Dictionary(uniqueKeysWithValues: tree.nodes.keys.map { ($0, size) })
        let before = MindLayout(tree: tree, sizes: sizes)
        _ = tree.setPosition(MindVector(x: -300, y: 200), of: id(3), now: MindSupport.time(1))
        let after = MindLayout(tree: tree, sizes: sizes)
        let parent = try #require(after.frames[id(1)]), moved = try #require(after.frames[id(3)]), child = try #require(after.frames[id(5)])
        #expect(Double(moved.midX - parent.midX) == -300 && Double(moved.midY - parent.midY) == 200)
        #expect(after.sides[id(3)] == .left, "der Ast wächst nach der Seite, auf der der Knoten liegt")
        let childStep = Double(moved.minX - child.maxX)
        #expect(childStep == MindLayout.levelGap && child.midY == moved.midY)
        #expect(after.frames[id(4)]?.midY == parent.midY, "das verbliebene Kind steht allein mittig")
        #expect(before.frames[id(4)]?.midY != parent.midY)

        // Thema von Hand gesetzt: Alles zieht mit.
        _ = tree.setPosition(MindVector(x: 1000, y: -500), of: id(0), now: MindSupport.time(2))
        let shifted = MindLayout(tree: tree, sizes: sizes)
        #expect(shifted.frames[id(0)]?.midX == 1000 && shifted.frames[id(0)]?.midY == -500)
        #expect(shifted.frames[id(2)]?.offsetBy(dx: -1000, dy: 500) == after.frames[id(2)])

        // Lage aus einem gewünschten Mittelpunkt.
        #expect(shifted.position(for: id(4), center: CGPoint(x: 1500, y: -400), tree: tree)
            == MindVector(x: 1500 - Double(shifted.frames[id(1)]?.midX ?? 0), y: -400 - Double(shifted.frames[id(1)]?.midY ?? 0)))
        #expect(shifted.position(for: id(0), center: CGPoint(x: 5, y: 6), tree: tree) == MindVector(x: 5, y: 6))
        #expect(shifted.position(for: id(99), center: .zero, tree: tree) == nil)
        _ = tree.setCollapsed(true, of: id(1), now: MindSupport.time(3))
        let hidden = MindLayout(tree: tree, sizes: sizes)
        #expect(hidden.position(for: id(5), center: .zero, tree: tree) == nil, "der Elternknoten ist nicht angeordnet")

        // Hauptast von Hand links: Er zählt bei der Verteilung nicht mit.
        var mains = MindSupport.sample()
        _ = mains.setPosition(MindVector(x: -400, y: 0), of: id(1), now: MindSupport.time(4))
        let placed = MindLayout(tree: mains, sizes: sizes)
        #expect(placed.sides[id(1)] == .left && placed.sides[id(2)] == .right)
        #expect(placed.frames[id(3)].map { $0.maxX < (placed.frames[id(1)]?.minX ?? 0) } == true)
    }

    @Test("Knoten an einem Ort: der zuletzt gezeichnete; ausgenommene Knoten zählen nicht")
    func hitTest() throws {
        let tree = MindSupport.sample()
        let size = CGSize(width: 100, height: 40)
        let layout = MindLayout(tree: tree, sizes: Dictionary(uniqueKeysWithValues: tree.nodes.keys.map { ($0, size) }))
        let third = try #require(layout.frames[id(3)])
        let center = CGPoint(x: third.midX, y: third.midY)
        #expect(layout.node(at: center) == id(3))
        #expect(layout.node(at: center, excluding: [id(3)]) == nil)
        #expect(layout.node(at: CGPoint(x: third.maxX + 6, y: third.midY)) == nil)
        #expect(layout.node(at: CGPoint(x: third.maxX + 6, y: third.midY), margin: 8) == id(3))
        #expect(layout.node(at: CGPoint(x: 0, y: 0)) == id(0))
        #expect(layout.node(at: CGPoint(x: 0, y: 5000)) == nil)
    }

    @Test("Verbindungen: von Kante zu Kante, an beiden Enden waagerecht, ohne Rücklauf")
    func connectors() throws {
        let tree = MindSupport.sample()
        let size = CGSize(width: 100, height: 40)
        let layout = MindLayout(tree: tree, sizes: Dictionary(uniqueKeysWithValues: tree.nodes.keys.map { ($0, size) }))
        let lines = layout.connectors(tree: tree)
        #expect(lines.map(\.childID) == [id(1), id(3), id(5), id(4), id(2)])
        for line in lines {
            let parent = try #require(layout.frames[line.parentID]), child = try #require(layout.frames[line.childID])
            let toRight = child.midX >= parent.midX
            #expect(line.start == CGPoint(x: toRight ? parent.maxX : parent.minX, y: parent.midY))
            #expect(line.end == CGPoint(x: toRight ? child.minX : child.maxX, y: child.midY))
            #expect(line.control1.y == line.start.y && line.control2.y == line.end.y, "die Kurve beginnt und endet waagerecht")
            #expect(line.point(at: 0) == line.start && line.point(at: 1) == line.end)
            #expect(line.point(at: -3) == line.start && line.point(at: 7) == line.end)
            var last = Double(line.start.x)
            for step in 1...20 {
                let x = Double(line.point(at: Double(step) / 20).x)
                #expect(toRight ? x >= last - 0.001 : x <= last + 0.001, "kein Rücklauf")
                last = x
            }
            let middle = line.point(at: 0.5)
            #expect(abs(Double(middle.y) - Double(line.start.y + line.end.y) / 2) < 0.001, "die Kurve ist punktsymmetrisch")
            #expect(line.bounds.insetBy(dx: -0.01, dy: -0.01).contains(middle))
        }

        // Kind dicht über dem Elternknoten (von Hand gesetzt): Die Kurve bekommt die kleinste Auslenkung.
        let near = MindConnector(
            parentID: id(1), childID: id(2), from: CGRect(x: 0, y: 0, width: 100, height: 40), to: CGRect(x: 90, y: -80, width: 100, height: 40)
        )
        #expect(near.start == CGPoint(x: 100, y: 20) && near.end == CGPoint(x: 90, y: -60))
        let nearOne = Double(near.control1.x), nearTwo = Double(near.control2.x)
        #expect(nearOne == 100 + MindConnector.minimumBend && nearTwo == 90 - MindConnector.minimumBend)
        let leftward = MindConnector(
            parentID: id(1), childID: id(2), from: CGRect(x: 0, y: 0, width: 100, height: 40), to: CGRect(x: -300, y: 0, width: 100, height: 40)
        )
        #expect(leftward.start == CGPoint(x: 0, y: 20) && leftward.end == CGPoint(x: -200, y: 20))
        #expect(leftward.control1.x == -100 && leftward.control2.x == -100)
    }

    @Test("Gegliederter Text: eine Zeile je Knoten, Einrückung je Ebene, auch eingeklappte Äste")
    func outline() throws {
        var tree = MindSupport.sample()
        _ = tree.setText("Erste Zeile\n  zweite Zeile \n", of: id(3), now: MindSupport.time(1))
        _ = tree.setText("   ", of: id(4), now: MindSupport.time(1))
        _ = tree.setText("", of: id(5), now: MindSupport.time(1))
        _ = tree.setCollapsed(true, of: id(1), now: MindSupport.time(2))
        let text = MindOutline.text(of: tree, inkText: [id(5): "von Hand\ngeschrieben"], placeholder: "(Handschrift)")
        #expect(text == "Thema\n\tK1\n\t\tErste Zeile zweite Zeile\n\t\t\tvon Hand geschrieben\n\t\t–\n\tK2", "ein leerer Knoten steht als Gedankenstrich")
        _ = tree.setInkSize(MindVector(x: 80, y: 30), of: id(4), now: MindSupport.time(3))
        _ = tree.setInkSize(MindVector(x: 80, y: 30), of: id(5), now: MindSupport.time(3))
        let written = MindOutline.text(of: tree, inkText: [id(5): "von Hand\ngeschrieben"], placeholder: "(Handschrift)")
        #expect(written == "Thema\n\tK1\n\t\tErste Zeile zweite Zeile\n\t\t\tvon Hand geschrieben\n\t\t(Handschrift)\n\tK2", "noch nicht erkannte Handschrift")
        #expect(MindOutline.text(of: tree, from: id(3), placeholder: "?") == "Erste Zeile zweite Zeile\n\t?")
        #expect(MindOutline.text(of: tree, from: id(99), placeholder: "?").isEmpty)
        // Bild am Knoten (SW-37): als Vermerk vor dem Text; ein Knoten nur mit Bild steht als Vermerk allein.
        _ = tree.setInkSize(nil, of: id(4), now: MindSupport.time(4))
        let pictured = MindOutline.text(
            of: tree, inkText: [id(5): "von Hand\ngeschrieben"], placeholder: "(Handschrift)", imageIDs: [id(1), id(4), id(5), id(99)], imageMark: "[Bild]"
        )
        #expect(pictured == "Thema\n\t[Bild] K1\n\t\tErste Zeile zweite Zeile\n\t\t\t[Bild] von Hand geschrieben\n\t\t[Bild]\n\tK2")
        _ = tree.setInkSize(MindVector(x: 80, y: 30), of: id(4), now: MindSupport.time(5))
        #expect(MindOutline.line(of: try #require(tree.node(id(4))), inkText: [:], placeholder: "(Handschrift)", imageMark: "[Bild]") == "[Bild] (Handschrift)")
    }
}
