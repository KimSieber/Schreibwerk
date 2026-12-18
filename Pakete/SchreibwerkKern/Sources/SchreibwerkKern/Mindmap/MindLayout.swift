//
//  MindLayout.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//  Geändert: 18.12.2026 (v0.3.5: Vermerk für das Bild eines Knotens im gegliederten Text)
//
//  Zweck: Anordnung einer Mindmap auf der Fläche.
//  - `MindLayout`: Rahmen aller sichtbaren Knoten. Das Thema steht in der
//    Mitte, die Hauptäste verteilen sich ausgewogen nach rechts und
//    links, jeder Ast wächst von seinem Elternknoten weg. Knoten, die die
//    Anordnung setzt, überdecken einander nicht. Ein von Hand gesetzter
//    Knoten bleibt, wo er ist; sein Ast folgt ihm.
//  - `MindConnector`: geschwungene Verbindung zwischen Eltern- und
//    Kindknoten.
//  - `MindOutline`: die Mindmap als gegliederter Text mit Einrückung je
//    Ebene.
//
//  Abgrenzung: Die Größe eines Knotens (Text oder Handschrift) misst die
//  App; der Kern rechnet mit den übergebenen Größen.
//
//  Abhängigkeiten: Foundation, CoreGraphics, MindTree, MindNode.
//

import CoreGraphics
import Foundation

/// Seite, auf der ein Ast vom Thema aus liegt.
public enum MindSide: String, Sendable {
    /// Rechts vom Elternknoten.
    case right
    /// Links vom Elternknoten.
    case left

    /// Vorzeichen der Richtung: 1 nach rechts, −1 nach links.
    public var sign: Double {
        self == .right ? 1 : -1
    }
}

/// Anordnung der sichtbaren Knoten einer Mindmap.
public struct MindLayout: Equatable, Sendable {
    /// Waagerechter Abstand zwischen Eltern- und Kindknoten, Kante zu Kante, in Punkt.
    public static let levelGap = 56.0
    /// Senkrechter Abstand zwischen benachbarten Ästen in Punkt.
    public static let siblingGap = 14.0
    /// Größe eines Knotens, dessen Größe nicht bekannt ist.
    public static let defaultSize = CGSize(width: 120, height: 40)

    /// Rahmen der sichtbaren Knoten in Flächenkoordinaten.
    public private(set) var frames: [UUID: CGRect] = [:]
    /// Seite, nach der die Kinder eines Knotens wachsen.
    public private(set) var sides: [UUID: MindSide] = [:]
    /// Sichtbare Knoten, Eltern vor Kindern – zugleich die Zeichenreihenfolge.
    public private(set) var order: [UUID] = []

    /// Ordnet die sichtbaren Knoten eines Baums an.
    ///
    /// Verarbeitung:
    /// 1. Das Thema steht an seiner Lage (ohne Angabe in der Mitte der Fläche).
    /// 2. Jeder Ast braucht in der Höhe so viel Platz wie sein Knoten oder wie seine Kinder zusammen (`extent`).
    /// 3. Die Hauptäste füllen erst die rechte Seite bis zur halben Gesamthöhe, die übrigen stehen links.
    /// 4. Kinder stehen neben ihrem Elternknoten übereinander, mittig zu ihm; die Bänder der Äste berühren sich nicht.
    /// 5. Ein von Hand gesetzter Knoten steht um seinen Versatz neben dem Elternknoten und nimmt an der Verteilung
    ///    seiner Geschwister nicht teil; seine Kinder wachsen nach der Seite, auf der er liegt.
    ///
    /// - Parameters:
    ///   - tree: Baum.
    ///   - sizes: Größe je Knoten; fehlt sie, gilt `defaultSize`.
    public init(tree: MindTree, sizes: [UUID: CGSize]) {
        let visible = tree.visibleIDs
        order = visible
        var extents: [UUID: Double] = [:]
        for id in visible.reversed() {
            extents[id] = Self.extent(of: id, tree: tree, sizes: sizes, extents: extents)
        }
        let rootID = tree.rootID
        let center = tree.root.position?.cgPoint ?? .zero
        frames[rootID] = Self.frame(center: center, size: Self.size(of: rootID, sizes))
        sides[rootID] = .right
        let (manual, automatic) = Self.split(tree.visibleChildIDs(of: rootID), tree: tree)
        var right: [UUID] = []
        var left: [UUID] = []
        let total = automatic.reduce(0.0) { $0 + (extents[$1] ?? 0) }
        var used = 0.0
        for id in automatic {
            let extent = extents[id] ?? 0
            if used + extent / 2 <= total / 2 {
                right.append(id)
            } else {
                left.append(id)
            }
            used += extent
        }
        stack(right, beside: rootID, side: .right, tree: tree, sizes: sizes, extents: extents)
        stack(left, beside: rootID, side: .left, tree: tree, sizes: sizes, extents: extents)
        for id in manual {
            placeManual(id, parent: rootID, tree: tree, sizes: sizes, extents: extents)
        }
    }

    /// Größe eines Knotens.
    ///
    /// - Parameters:
    ///   - id: Kennung des Knotens.
    ///   - sizes: bekannte Größen.
    /// - Returns: bekannte Größe, sonst `defaultSize`; nie kleiner als ein Punkt.
    private static func size(of id: UUID, _ sizes: [UUID: CGSize]) -> CGSize {
        let size = sizes[id] ?? defaultSize
        return CGSize(width: max(size.width, 1), height: max(size.height, 1))
    }

    /// Rahmen um einen Mittelpunkt.
    ///
    /// - Parameters:
    ///   - center: Mittelpunkt.
    ///   - size: Größe.
    /// - Returns: Rahmen.
    private static func frame(center: CGPoint, size: CGSize) -> CGRect {
        CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
    }

    /// Teilt Kinder in von Hand gesetzte und solche, die die Anordnung setzt.
    ///
    /// - Parameters:
    ///   - ids: Kennungen der Kinder in Reihenfolge.
    ///   - tree: Baum.
    /// - Returns: von Hand gesetzte und übrige Kinder, je in Reihenfolge.
    private static func split(_ ids: [UUID], tree: MindTree) -> (manual: [UUID], automatic: [UUID]) {
        var manual: [UUID] = []
        var automatic: [UUID] = []
        for id in ids {
            if tree.node(id)?.position != nil {
                manual.append(id)
            } else {
                automatic.append(id)
            }
        }
        return (manual, automatic)
    }

    /// Höhe, die ein Ast braucht: die seines Knotens oder die seiner von der Anordnung gesetzten Kinder samt Abständen.
    ///
    /// - Parameters:
    ///   - id: Kennung des Knotens.
    ///   - tree: Baum.
    ///   - sizes: Größen der Knoten.
    ///   - extents: schon bestimmte Höhen der Kinder.
    /// - Returns: Höhe in Punkt.
    private static func extent(of id: UUID, tree: MindTree, sizes: [UUID: CGSize], extents: [UUID: Double]) -> Double {
        let children = split(tree.visibleChildIDs(of: id), tree: tree).automatic
        let below = children.reduce(0.0) { $0 + (extents[$1] ?? 0) } + siblingGap * Double(max(children.count - 1, 0))
        return max(Double(size(of: id, sizes).height), below)
    }

    /// Stellt Kinder neben ihrem Elternknoten übereinander und ordnet ihre Äste an.
    ///
    /// - Parameters:
    ///   - ids: Kinder in Reihenfolge, von oben nach unten.
    ///   - parent: Elternknoten; sein Rahmen steht fest.
    ///   - side: Seite, auf der die Kinder stehen.
    ///   - tree: Baum.
    ///   - sizes: Größen der Knoten.
    ///   - extents: Höhen der Äste.
    private mutating func stack(
        _ ids: [UUID], beside parent: UUID, side: MindSide, tree: MindTree, sizes: [UUID: CGSize], extents: [UUID: Double]
    ) {
        guard let anchor = frames[parent], !ids.isEmpty else {
            return
        }
        let total = ids.reduce(0.0) { $0 + (extents[$1] ?? 0) } + Self.siblingGap * Double(ids.count - 1)
        var top = Double(anchor.midY) - total / 2
        for id in ids {
            let size = Self.size(of: id, sizes)
            let extent = extents[id] ?? Double(size.height)
            let distance = Double(anchor.width) / 2 + Self.levelGap + Double(size.width) / 2
            let center = CGPoint(x: Double(anchor.midX) + side.sign * distance, y: top + extent / 2)
            frames[id] = Self.frame(center: center, size: size)
            sides[id] = side
            top += extent + Self.siblingGap
            placeChildren(of: id, tree: tree, sizes: sizes, extents: extents)
        }
    }

    /// Ordnet die Kinder eines Knotens an, dessen Rahmen und Seite feststehen.
    ///
    /// - Parameters:
    ///   - id: Kennung des Knotens.
    ///   - tree: Baum.
    ///   - sizes: Größen der Knoten.
    ///   - extents: Höhen der Äste.
    private mutating func placeChildren(of id: UUID, tree: MindTree, sizes: [UUID: CGSize], extents: [UUID: Double]) {
        let (manual, automatic) = Self.split(tree.visibleChildIDs(of: id), tree: tree)
        stack(automatic, beside: id, side: sides[id] ?? .right, tree: tree, sizes: sizes, extents: extents)
        for child in manual {
            placeManual(child, parent: id, tree: tree, sizes: sizes, extents: extents)
        }
    }

    /// Stellt einen von Hand gesetzten Knoten um seinen Versatz neben den Elternknoten und ordnet seinen Ast an.
    ///
    /// - Parameters:
    ///   - id: Kennung des Knotens.
    ///   - parent: Elternknoten; sein Rahmen steht fest.
    ///   - tree: Baum.
    ///   - sizes: Größen der Knoten.
    ///   - extents: Höhen der Äste.
    private mutating func placeManual(_ id: UUID, parent: UUID, tree: MindTree, sizes: [UUID: CGSize], extents: [UUID: Double]) {
        guard let anchor = frames[parent], let offset = tree.node(id)?.position else {
            return
        }
        let center = CGPoint(x: Double(anchor.midX) + offset.x, y: Double(anchor.midY) + offset.y)
        frames[id] = Self.frame(center: center, size: Self.size(of: id, sizes))
        sides[id] = offset.x >= 0 ? .right : .left
        placeChildren(of: id, tree: tree, sizes: sizes, extents: extents)
    }

    /// Rahmen um alle sichtbaren Knoten; `nil`, wenn es keine gibt.
    public var bounds: CGRect? {
        frames.values.reduce(nil) { partial, frame in
            partial.map { $0.union(frame) } ?? frame
        }
    }

    /// Oberster Knoten an einem Ort.
    ///
    /// - Parameters:
    ///   - point: Ort in Flächenkoordinaten.
    ///   - excluding: Knoten, die nicht zählen (z. B. der gezogene Ast).
    ///   - margin: Zugabe um jeden Rahmen in Punkt.
    /// - Returns: Kennung des zuletzt gezeichneten Knotens, dessen Rahmen den Ort enthält, oder `nil`.
    public func node(at point: CGPoint, excluding: Set<UUID> = [], margin: Double = 0) -> UUID? {
        order.last { id in
            !excluding.contains(id) && (frames[id]?.insetBy(dx: -margin, dy: -margin).contains(point) ?? false)
        }
    }

    /// Versatz, den ein Knoten als von Hand gesetzte Lage bekommt, wenn sein Mittelpunkt an einem Ort liegen soll.
    ///
    /// - Parameters:
    ///   - id: Kennung des Knotens.
    ///   - center: gewünschter Mittelpunkt in Flächenkoordinaten.
    ///   - tree: Baum.
    /// - Returns: Versatz zum Mittelpunkt des Elternknotens, beim Thema der Ort selbst; `nil`, wenn der Elternknoten nicht
    ///   angeordnet ist.
    public func position(for id: UUID, center: CGPoint, tree: MindTree) -> MindVector? {
        guard let parentID = tree.node(id)?.parentID else {
            return id == tree.rootID ? MindVector(center) : nil
        }
        guard let anchor = frames[parentID] else {
            return nil
        }
        return MindVector(x: Double(center.x - anchor.midX), y: Double(center.y - anchor.midY))
    }

    /// Verbindungen zwischen den sichtbaren Knoten.
    ///
    /// - Parameter tree: Baum, zu dem die Anordnung gehört.
    /// - Returns: je sichtbarem Knoten außer dem Thema die Verbindung zu seinem Elternknoten, in Zeichenreihenfolge.
    public func connectors(tree: MindTree) -> [MindConnector] {
        order.compactMap { id in
            guard let parentID = tree.node(id)?.parentID, let parent = frames[parentID], let child = frames[id] else {
                return nil
            }
            return MindConnector(parentID: parentID, childID: id, from: parent, to: child)
        }
    }
}

/// Geschwungene Verbindung zwischen einem Knoten und seinem Kind: eine kubische Bézierkurve.
public struct MindConnector: Equatable, Sendable {
    /// Kleinste Auslenkung der Kurve in Punkt.
    public static let minimumBend = 24.0

    /// Elternknoten.
    public let parentID: UUID
    /// Kindknoten.
    public let childID: UUID
    /// Anfang an der Kante des Elternknotens.
    public let start: CGPoint
    /// Erster Stützpunkt.
    public let control1: CGPoint
    /// Zweiter Stützpunkt.
    public let control2: CGPoint
    /// Ende an der Kante des Kindknotens.
    public let end: CGPoint

    /// Legt die Verbindung zwischen zwei Rahmen an.
    ///
    /// Die Kurve verlässt den Elternknoten in der Mitte der Kante, die dem Kind zugewandt ist, und erreicht das Kind in
    /// der Mitte der gegenüberliegenden Kante – an beiden Enden waagerecht.
    ///
    /// - Parameters:
    ///   - parentID: Elternknoten.
    ///   - childID: Kindknoten.
    ///   - parent: Rahmen des Elternknotens.
    ///   - child: Rahmen des Kindknotens.
    public init(parentID: UUID, childID: UUID, from parent: CGRect, to child: CGRect) {
        self.parentID = parentID
        self.childID = childID
        let direction: Double = child.midX >= parent.midX ? 1 : -1
        let from = CGPoint(x: direction > 0 ? parent.maxX : parent.minX, y: parent.midY)
        let to = CGPoint(x: direction > 0 ? child.minX : child.maxX, y: child.midY)
        let bend = max(abs(Double(to.x - from.x)) / 2, Self.minimumBend) * direction
        start = from
        end = to
        control1 = CGPoint(x: Double(from.x) + bend, y: Double(from.y))
        control2 = CGPoint(x: Double(to.x) - bend, y: Double(to.y))
    }

    /// Punkt auf der Kurve.
    ///
    /// - Parameter t: Anteil des Wegs von 0 (Anfang) bis 1 (Ende); Werte außerhalb werden begrenzt.
    /// - Returns: Punkt in Flächenkoordinaten.
    public func point(at t: Double) -> CGPoint {
        let part = min(max(t, 0), 1)
        let rest = 1 - part
        let a = rest * rest * rest, b = 3 * rest * rest * part, c = 3 * rest * part * part, d = part * part * part
        return CGPoint(
            x: a * Double(start.x) + b * Double(control1.x) + c * Double(control2.x) + d * Double(end.x),
            y: a * Double(start.y) + b * Double(control1.y) + c * Double(control2.y) + d * Double(end.y)
        )
    }

    /// Rahmen, in dem die Kurve liegt (ihre vier Punkte).
    public var bounds: CGRect {
        let xs = [start.x, control1.x, control2.x, end.x], ys = [start.y, control1.y, control2.y, end.y]
        let minX = xs.min() ?? 0, minY = ys.min() ?? 0
        return CGRect(x: minX, y: minY, width: (xs.max() ?? 0) - minX, height: (ys.max() ?? 0) - minY)
    }
}

/// Die Mindmap als gegliederter Text.
public enum MindOutline {
    /// Einrückung je Ebene.
    public static let indent = "\t"

    /// Zeichen für einen Knoten ohne Text und ohne Handschrift: ein Gedankenstrich.
    public static let emptyLine = "–"

    /// Zeile eines Knotens: sein Text in einer Zeile, sonst der erkannte Text seiner Handschrift, sonst ein Platzhalter.
    ///
    /// - Parameters:
    ///   - node: Knoten.
    ///   - inkText: erkannter Text der Handschrift je Knoten.
    ///   - placeholder: Text für einen Knoten, dessen Handschrift (noch) nicht erkannt ist.
    ///   - imageMark: Vermerk für das Bild des Knotens, z. B. „[Bild]“; `nil`, wenn der Knoten kein Bild hat.
    /// - Returns: Zeile ohne Zeilenumbruch; ein Bild steht als Vermerk vor dem Text; für einen leeren Knoten ohne Bild ein Gedankenstrich.
    public static func line(of node: MindNode, inkText: [UUID: String], placeholder: String, imageMark: String? = nil) -> String {
        var body: String?
        for candidate in [node.text, inkText[node.id] ?? ""] where body == nil {
            let words = candidate.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            if !words.isEmpty {
                body = words.joined(separator: " ")
            }
        }
        if body == nil, node.hasInk {
            body = placeholder
        }
        guard let imageMark else {
            return body ?? emptyLine
        }
        return body.map { imageMark + " " + $0 } ?? imageMark
    }

    /// Gliedert einen Ast als Text: je Knoten eine Zeile, je Ebene eine Einrückung; auch eingeklappte Äste stehen darin.
    ///
    /// - Parameters:
    ///   - tree: Baum.
    ///   - id: oberster Knoten; `nil` für die ganze Mindmap.
    ///   - inkText: erkannter Text der Handschrift je Knoten.
    ///   - placeholder: Text für einen Knoten, dessen Handschrift (noch) nicht erkannt ist.
    ///   - imageIDs: Knoten mit Bild.
    ///   - imageMark: Vermerk für ein Bild, z. B. „[Bild]“.
    /// - Returns: Text mit einer Zeile je Knoten; leer bei unbekannter Kennung.
    public static func text(
        of tree: MindTree, from id: UUID? = nil, inkText: [UUID: String] = [:], placeholder: String, imageIDs: Set<UUID> = [], imageMark: String = ""
    ) -> String {
        let top = id ?? tree.rootID
        let base = tree.depth(of: top)
        return tree.subtreeIDs(of: top).compactMap { key -> String? in
            guard let node = tree.node(key) else {
                return nil
            }
            let level = max(tree.depth(of: key) - base, 0)
            return String(repeating: indent, count: level)
                + line(of: node, inkText: inkText, placeholder: placeholder, imageMark: imageIDs.contains(key) ? imageMark : nil)
        }
        .joined(separator: "\n")
    }
}
