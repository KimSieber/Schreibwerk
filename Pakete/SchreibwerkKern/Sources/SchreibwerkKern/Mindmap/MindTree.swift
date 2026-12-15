//
//  MindTree.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//
//  Zweck: Baum einer Mindmap aus den Knoten der Ablage.
//  - Lesen mit Reparatur: Ein Knoten, dessen Elternknoten fehlt, hängt am
//    Thema; ein Kreis in den Verweisen wird aufgelöst; fehlt das Thema,
//    entsteht es neu. Nichts wird verworfen.
//  - Abfragen: Kinder in Reihenfolge, Äste, Tiefe, sichtbare Knoten,
//    Zahl der verborgenen Knoten, Farbe eines Astes.
//  - Änderungen: Unterpunkt, Nachbarpunkt, Text, Farbe, ein- und
//    ausklappen, Lage, umhängen, löschen, neu anordnen. Jede Änderung
//    liefert den Stand davor und danach je Knoten (`MindChange`) – daraus
//    entstehen das Speichern und die Rückgängig-Folge.
//
//  Abgrenzung: Die Reparatur gilt im Speicher; geschrieben wird ein
//  berichtigter Knoten erst, wenn er sich ändert. Lage der Knoten auf der
//  Fläche → MindLayout.
//
//  Abhängigkeiten: Foundation, MindNode.
//

import Foundation

/// Änderung an den Knoten einer Mindmap: je Knoten der Stand davor und danach.
public struct MindChange: Equatable, Sendable {
    /// Stand eines Knotens vor und nach der Änderung; `nil` heißt: Es gibt ihn nicht.
    public struct Entry: Equatable, Sendable {
        /// Kennung des Knotens.
        public let id: UUID
        /// Stand davor oder `nil`, wenn der Knoten neu ist.
        public let before: MindNode?
        /// Stand danach oder `nil`, wenn der Knoten gelöscht ist.
        public let after: MindNode?

        /// Legt einen Eintrag an.
        ///
        /// - Parameters:
        ///   - id: Kennung des Knotens.
        ///   - before: Stand davor oder `nil`.
        ///   - after: Stand danach oder `nil`.
        public init(id: UUID, before: MindNode?, after: MindNode?) {
            self.id = id
            self.before = before
            self.after = after
        }
    }

    /// Einträge in der Reihenfolge, in der sie entstanden sind.
    public var entries: [Entry]

    /// Legt eine Änderung an.
    ///
    /// - Parameter entries: Einträge.
    public init(entries: [Entry] = []) {
        self.entries = entries
    }

    /// `true`, wenn sich nichts geändert hat.
    public var isEmpty: Bool {
        entries.isEmpty
    }

    /// Die Änderung in Gegenrichtung: Was danach galt, gilt davor – für „Rückgängig“.
    public var reversed: MindChange {
        MindChange(entries: entries.reversed().map { Entry(id: $0.id, before: $0.after, after: $0.before) })
    }

    /// Knoten, die nach der Änderung zu schreiben sind.
    public var written: [MindNode] {
        entries.compactMap(\.after)
    }

    /// Kennungen der Knoten, die nach der Änderung nicht mehr bestehen.
    public var removedIDs: [UUID] {
        entries.filter { $0.after == nil }.map(\.id)
    }
}

/// Baum einer Mindmap.
public struct MindTree: Equatable, Sendable {
    /// Kennung des Themas: des Knotens ohne Elternknoten.
    public let rootID: UUID
    /// Alle Knoten nach Kennung.
    public private(set) var nodes: [UUID: MindNode]
    /// Knoten, deren Verweis auf den Elternknoten beim Lesen berichtigt wurde oder die neu entstanden sind.
    public private(set) var repairedIDs: Set<UUID> = []
    /// Kinder je Knoten in Reihenfolge.
    private var childIDs: [UUID: [UUID]] = [:]

    /// Baut den Baum aus den gelesenen Knoten und berichtigt beschädigte Verweise.
    ///
    /// Verarbeitung:
    /// 1. Bei doppelter Kennung gilt der jüngere Stand.
    /// 2. Thema ist der Knoten ohne Elternknoten – bei mehreren der mit der bevorzugten Kennung, sonst der mit der
    ///    kleinsten Kennung. Gibt es keinen, wird der Knoten mit der bevorzugten Kennung zum Thema; fehlt auch er,
    ///    entsteht das Thema mit dem Titel der Mindmap neu.
    /// 3. Jeder andere Knoten ohne Elternknoten, mit unbekanntem Elternknoten oder mit sich selbst als Elternknoten
    ///    hängt am Thema.
    /// 4. Ein Kreis wird aufgelöst: Der Knoten des Kreises mit der kleinsten Kennung hängt am Thema.
    ///
    /// - Parameters:
    ///   - rootID: bevorzugte Kennung des Themas: die Kennung der Fläche (so legt die Ablage das Thema an) oder das
    ///     bisherige Thema. Eine kopierte Mindmap behält die Kennung ihres Themas; dort entscheidet Schritt 2.
    ///   - title: Titel der Mindmap, Text eines neu entstehenden Themas.
    ///   - nodes: gelesene Knoten.
    ///   - now: aktueller Zeitpunkt, Änderungszeit eines neu entstehenden Themas.
    public init(rootID preferred: UUID, title: String, nodes: [MindNode], now: Date) {
        var table: [UUID: MindNode] = [:]
        for node in nodes {
            if let known = table[node.id] {
                table[node.id] = MindNode.merged(known, node)
            } else {
                table[node.id] = node
            }
        }
        var repaired: Set<UUID> = []
        let parentless = table.values.filter { $0.parentID == nil }.map(\.id)
        let rootID: UUID
        if parentless.contains(preferred) {
            rootID = preferred
        } else if let first = parentless.min(by: { $0.uuidString < $1.uuidString }) {
            rootID = first
        } else {
            rootID = preferred
            if table[rootID] != nil {
                table[rootID]?.parentID = nil
            } else {
                table[rootID] = MindNode(id: rootID, parentID: nil, text: title, modifiedAt: now)
            }
            repaired.insert(rootID)
        }
        self.rootID = rootID
        for (id, node) in table where id != rootID {
            let parent = node.parentID
            if parent == nil || parent == id || table[parent ?? id] == nil {
                table[id]?.parentID = rootID
                repaired.insert(id)
            }
        }
        // Kreise: Jeder Knoten muss über seine Eltern das Thema erreichen.
        var reaching: Set<UUID> = [rootID]
        for id in table.keys.sorted(by: { $0.uuidString < $1.uuidString }) {
            var path: [UUID] = []
            var current = id
            while !reaching.contains(current) {
                if let start = path.firstIndex(of: current) {
                    let cycle = path[start...]
                    let cut = cycle.min { $0.uuidString < $1.uuidString } ?? current
                    table[cut]?.parentID = rootID
                    repaired.insert(cut)
                    break
                }
                path.append(current)
                current = table[current]?.parentID ?? rootID
            }
            reaching.formUnion(path)
        }
        self.nodes = table
        self.repairedIDs = repaired
        reindex()
    }

    /// Ordnet die Kinder je Knoten neu: nach Reihenfolge, bei Gleichstand nach Kennung.
    private mutating func reindex() {
        var index: [UUID: [UUID]] = [:]
        for (id, node) in nodes {
            if let parent = node.parentID {
                index[parent, default: []].append(id)
            }
        }
        for key in Array(index.keys) {
            index[key]?.sort { first, second in
                let one = nodes[first]?.order ?? 0, two = nodes[second]?.order ?? 0
                return one == two ? first.uuidString < second.uuidString : one < two
            }
        }
        childIDs = index
    }

    // MARK: - Abfragen

    /// Das Thema.
    public var root: MindNode {
        nodes[rootID] ?? MindNode(id: rootID, parentID: nil, modifiedAt: Date(timeIntervalSince1970: 0))
    }

    /// Knoten zu einer Kennung.
    ///
    /// - Parameter id: Kennung.
    /// - Returns: Knoten oder `nil`.
    public func node(_ id: UUID) -> MindNode? {
        nodes[id]
    }

    /// Kennungen der Kinder eines Knotens in Reihenfolge.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: Kinder; leer bei einem Blatt oder unbekannter Kennung.
    public func childIDs(of id: UUID) -> [UUID] {
        childIDs[id] ?? []
    }

    /// Kinder eines Knotens in Reihenfolge.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: Kinder.
    public func children(of id: UUID) -> [MindNode] {
        childIDs(of: id).compactMap { nodes[$0] }
    }

    /// Tiefe eines Knotens: 0 für das Thema, 1 für einen Hauptast.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: Tiefe; 0 bei unbekannter Kennung.
    public func depth(of id: UUID) -> Int {
        var depth = 0
        var current = id
        while let parent = nodes[current]?.parentID, depth < nodes.count {
            depth += 1
            current = parent
        }
        return depth
    }

    /// Prüft, ob ein Knoten unter einem anderen hängt.
    ///
    /// - Parameters:
    ///   - id: Knoten, der geprüft wird.
    ///   - ancestor: möglicher Vorfahr.
    /// - Returns: `true`, wenn `ancestor` auf dem Weg von `id` zum Thema liegt; ein Knoten ist nicht sein eigener Nachfahr.
    public func isDescendant(_ id: UUID, of ancestor: UUID) -> Bool {
        var steps = 0
        var current = id
        while let parent = nodes[current]?.parentID, steps < nodes.count {
            if parent == ancestor {
                return true
            }
            current = parent
            steps += 1
        }
        return false
    }

    /// Kennungen eines Astes: der Knoten und alles darunter, Eltern vor Kindern.
    ///
    /// - Parameter id: Kennung des obersten Knotens.
    /// - Returns: Kennungen; leer bei unbekannter Kennung.
    public func subtreeIDs(of id: UUID) -> [UUID] {
        guard nodes[id] != nil else {
            return []
        }
        var result: [UUID] = []
        var stack = [id]
        while let current = stack.popLast() {
            result.append(current)
            stack.append(contentsOf: childIDs(of: current).reversed())
        }
        return result
    }

    /// Zahl der Knoten unter einem Knoten.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: Zahl aller Nachfahren.
    public func descendantCount(of id: UUID) -> Int {
        max(subtreeIDs(of: id).count - 1, 0)
    }

    /// Zahl der Knoten, die ein eingeklappter Knoten verbirgt.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: Zahl der Nachfahren, wenn der Knoten eingeklappt ist; sonst 0.
    public func hiddenCount(of id: UUID) -> Int {
        nodes[id]?.isCollapsed == true ? descendantCount(of: id) : 0
    }

    /// Hauptast, zu dem ein Knoten gehört.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: Kennung des Vorfahren (oder des Knotens selbst), der direkt am Thema hängt; `nil` für das Thema.
    public func mainBranchID(of id: UUID) -> UUID? {
        var steps = 0
        var current = id
        while let parent = nodes[current]?.parentID, steps < nodes.count {
            if parent == rootID {
                return current
            }
            current = parent
            steps += 1
        }
        return nil
    }

    /// Farbe, die für einen Knoten gilt.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: eigene Farbe, sonst die des nächsten Vorfahren im Ast, der eine trägt; `nil`, wenn keiner eine trägt.
    ///   Das Thema gibt seine Farbe nicht weiter.
    public func colorHex(of id: UUID) -> String? {
        var steps = 0
        var current = id
        while let node = nodes[current], steps <= nodes.count {
            if let color = node.colorHex {
                return color
            }
            guard let parent = node.parentID, parent != rootID else {
                return nil
            }
            current = parent
            steps += 1
        }
        return nil
    }

    /// `true`, wenn ein Knoten zu sehen ist: Kein Vorfahr ist eingeklappt.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: `false` auch bei unbekannter Kennung.
    public func isVisible(_ id: UUID) -> Bool {
        guard nodes[id] != nil else {
            return false
        }
        var steps = 0
        var current = id
        while let parent = nodes[current]?.parentID, steps < nodes.count {
            if nodes[parent]?.isCollapsed == true {
                return false
            }
            current = parent
            steps += 1
        }
        return true
    }

    /// Sichtbare Kinder eines Knotens: keine, wenn er eingeklappt ist.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: Kennungen in Reihenfolge.
    public func visibleChildIDs(of id: UUID) -> [UUID] {
        nodes[id]?.isCollapsed == true ? [] : childIDs(of: id)
    }

    /// Kennungen aller sichtbaren Knoten, Eltern vor Kindern.
    public var visibleIDs: [UUID] {
        var result: [UUID] = []
        var stack = [rootID]
        while let current = stack.popLast() {
            result.append(current)
            stack.append(contentsOf: visibleChildIDs(of: current).reversed())
        }
        return result
    }

    /// Farbe für einen neuen Hauptast: die Farbe der Palette, die unter den Hauptästen am seltensten vorkommt.
    ///
    /// - Parameter palette: Farben als Hex-Text, in der gewünschten Reihenfolge.
    /// - Returns: Farbe oder `nil` bei leerer Palette.
    public func nextBranchColor(palette: [String]) -> String? {
        let used = children(of: rootID).compactMap { $0.colorHex?.uppercased() }
        var best: (color: String, count: Int)?
        for color in palette {
            let count = used.filter { $0 == color.uppercased() }.count
            if best == nil || count < (best?.count ?? 0) {
                best = (color, count)
            }
        }
        return best?.color
    }

    /// Prüft, ob sich ein Knoten unter einen anderen hängen lässt.
    ///
    /// - Parameters:
    ///   - id: Knoten, der umgehängt werden soll.
    ///   - target: neuer Elternknoten.
    /// - Returns: `false` für das Thema, den Knoten selbst, seinen jetzigen Elternknoten, einen Knoten unter seinem eigenen
    ///   Ast und unbekannte Kennungen.
    public func canReparent(_ id: UUID, under target: UUID) -> Bool {
        guard let node = nodes[id], nodes[target] != nil, id != rootID, id != target, node.parentID != target else {
            return false
        }
        return !isDescendant(target, of: id)
    }

    // MARK: - Änderungen

    /// Setzt geänderte Knoten ein und liefert die Änderung.
    ///
    /// - Parameters:
    ///   - changed: Knoten im neuen Stand.
    ///   - removed: Kennungen gelöschter Knoten.
    ///   - now: Zeitpunkt, der als letzte Änderung gilt.
    /// - Returns: Änderung mit dem Stand davor und danach.
    private mutating func commit(_ changed: [MindNode], removed: [UUID] = [], now: Date) -> MindChange {
        var entries: [MindChange.Entry] = []
        for var node in changed {
            node.modifiedAt = now
            entries.append(MindChange.Entry(id: node.id, before: nodes[node.id], after: node))
            nodes[node.id] = node
            repairedIDs.remove(node.id)
        }
        for id in removed {
            entries.append(MindChange.Entry(id: id, before: nodes[id], after: nil))
            nodes[id] = nil
            repairedIDs.remove(id)
        }
        reindex()
        return MindChange(entries: entries)
    }

    /// Hängt einen neuen Unterpunkt an einen Knoten, hinter dessen letztes Kind.
    ///
    /// Ein Hauptast bekommt eine Farbe der Palette; tiefere Knoten erben die Farbe ihres Astes. Ein eingeklappter
    /// Elternknoten klappt aus, damit der neue Knoten zu sehen ist.
    ///
    /// - Parameters:
    ///   - parentID: Elternknoten.
    ///   - id: Kennung des neuen Knotens.
    ///   - text: Text des neuen Knotens.
    ///   - palette: Farben für Hauptäste als Hex-Text.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Änderung oder `nil` bei unbekanntem Elternknoten oder vergebener Kennung.
    public mutating func addChild(of parentID: UUID, id: UUID = UUID(), text: String = "", palette: [String], now: Date) -> MindChange? {
        guard var parent = nodes[parentID], nodes[id] == nil else {
            return nil
        }
        let last = children(of: parentID).last?.order
        var node = MindNode(id: id, parentID: parentID, order: (last ?? 0) + 1, text: text, modifiedAt: now)
        if parentID == rootID {
            node.colorHex = nextBranchColor(palette: palette)
        }
        var changed = [node]
        if parent.isCollapsed {
            parent.isCollapsed = false
            changed.insert(parent, at: 0)
        }
        return commit(changed, now: now)
    }

    /// Fügt einen Nachbarpunkt direkt hinter einem Knoten ein; beim Thema entsteht ein Unterpunkt.
    ///
    /// - Parameters:
    ///   - siblingID: Knoten, hinter dem der neue steht.
    ///   - id: Kennung des neuen Knotens.
    ///   - text: Text des neuen Knotens.
    ///   - palette: Farben für Hauptäste als Hex-Text.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Änderung oder `nil` bei unbekanntem Knoten oder vergebener Kennung.
    public mutating func addSibling(of siblingID: UUID, id: UUID = UUID(), text: String = "", palette: [String], now: Date) -> MindChange? {
        guard let sibling = nodes[siblingID], nodes[id] == nil else {
            return nil
        }
        guard let parentID = sibling.parentID else {
            return addChild(of: siblingID, id: id, text: text, palette: palette, now: now)
        }
        let siblings = children(of: parentID)
        let next = siblings.firstIndex { $0.id == siblingID }.flatMap { $0 + 1 < siblings.count ? siblings[$0 + 1] : nil }
        let order = next.map { (sibling.order + $0.order) / 2 } ?? sibling.order + 1
        var node = MindNode(id: id, parentID: parentID, order: order, text: text, modifiedAt: now)
        if parentID == rootID {
            node.colorHex = nextBranchColor(palette: palette)
        }
        return commit([node], now: now)
    }

    /// Ändert einen Knoten, wenn sich dabei etwas ändert.
    ///
    /// - Parameters:
    ///   - id: Kennung des Knotens.
    ///   - now: aktueller Zeitpunkt.
    ///   - change: Änderung am Knoten.
    /// - Returns: Änderung oder `nil`, wenn der Knoten unbekannt ist oder gleich bleibt.
    private mutating func update(_ id: UUID, now: Date, _ change: (inout MindNode) -> Void) -> MindChange? {
        guard let node = nodes[id] else {
            return nil
        }
        var changed = node
        change(&changed)
        return changed == node ? nil : commit([changed], now: now)
    }

    /// Setzt den Text eines Knotens.
    ///
    /// - Parameters:
    ///   - text: neuer Text.
    ///   - id: Kennung des Knotens.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Änderung oder `nil`, wenn sich nichts ändert.
    public mutating func setText(_ text: String, of id: UUID, now: Date) -> MindChange? {
        update(id, now: now) { $0.text = text }
    }

    /// Setzt die eigene Farbe eines Knotens; sein Ast erbt sie.
    ///
    /// - Parameters:
    ///   - colorHex: Farbe als Hex-Text oder `nil` für die Farbe des Astes.
    ///   - id: Kennung des Knotens.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Änderung oder `nil`, wenn sich nichts ändert.
    public mutating func setColor(_ colorHex: String?, of id: UUID, now: Date) -> MindChange? {
        update(id, now: now) { $0.colorHex = colorHex }
    }

    /// Klappt den Ast unter einem Knoten ein oder aus.
    ///
    /// - Parameters:
    ///   - isCollapsed: `true` = einklappen.
    ///   - id: Kennung des Knotens.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Änderung oder `nil`, wenn sich nichts ändert oder der Knoten keine Kinder hat.
    public mutating func setCollapsed(_ isCollapsed: Bool, of id: UUID, now: Date) -> MindChange? {
        guard !childIDs(of: id).isEmpty || !isCollapsed else {
            return nil
        }
        return update(id, now: now) { $0.isCollapsed = isCollapsed }
    }

    /// Setzt die Größe der Handschrift eines Knotens.
    ///
    /// - Parameters:
    ///   - inkSize: Größe oder `nil`, wenn der Knoten keine Handschrift mehr trägt.
    ///   - id: Kennung des Knotens.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Änderung oder `nil`, wenn sich nichts ändert.
    public mutating func setInkSize(_ inkSize: MindVector?, of id: UUID, now: Date) -> MindChange? {
        update(id, now: now) { $0.inkSize = inkSize }
    }

    /// Setzt die Lage eines Knotens von Hand.
    ///
    /// - Parameters:
    ///   - position: Versatz vom Mittelpunkt des Elternknotens, beim Thema die Lage auf der Fläche; `nil` gibt die Lage
    ///     an die Anordnung zurück.
    ///   - id: Kennung des Knotens.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Änderung oder `nil`, wenn sich nichts ändert oder die Lage keine endlichen Zahlen enthält.
    public mutating func setPosition(_ position: MindVector?, of id: UUID, now: Date) -> MindChange? {
        guard position?.isFinite ?? true else {
            return nil
        }
        return update(id, now: now) { $0.position = position }
    }

    /// Hängt einen Knoten samt Ast unter einen anderen, hinter dessen letztes Kind.
    ///
    /// Die von Hand gesetzte Lage des Knotens verfällt; die Lage seiner Nachfahren bleibt. Wird der Knoten Hauptast und
    /// trägt keine Farbe, bekommt er eine der Palette; verlässt ein Hauptast das Thema, erbt er die Farbe seines neuen
    /// Astes. Ein eingeklappter neuer Elternknoten klappt aus.
    ///
    /// - Parameters:
    ///   - id: Knoten, der umgehängt wird.
    ///   - target: neuer Elternknoten.
    ///   - palette: Farben für Hauptäste als Hex-Text.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Änderung oder `nil`, wenn das Umhängen nicht erlaubt ist (siehe `canReparent`).
    public mutating func reparent(_ id: UUID, under target: UUID, palette: [String], now: Date) -> MindChange? {
        guard canReparent(id, under: target), var node = nodes[id], var parent = nodes[target] else {
            return nil
        }
        let wasMain = node.parentID == rootID
        let last = children(of: target).last?.order
        node.parentID = target
        node.order = (last ?? 0) + 1
        node.position = nil
        if target == rootID {
            node.colorHex = node.colorHex ?? nextBranchColor(palette: palette)
        } else if wasMain {
            node.colorHex = nil
        }
        var changed = [node]
        if parent.isCollapsed {
            parent.isCollapsed = false
            changed.insert(parent, at: 0)
        }
        return commit(changed, now: now)
    }

    /// Löscht einen Knoten samt allem darunter.
    ///
    /// - Parameters:
    ///   - id: Kennung des Knotens.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Änderung oder `nil` für das Thema und unbekannte Kennungen.
    public mutating func remove(_ id: UUID, now: Date) -> MindChange? {
        guard id != rootID, nodes[id] != nil else {
            return nil
        }
        return commit([], removed: subtreeIDs(of: id).reversed(), now: now)
    }

    /// Gibt die von Hand gesetzte Lage an die Anordnung zurück – für die ganze Mindmap oder einen Ast.
    ///
    /// Das Thema bleibt, wo es ist.
    ///
    /// - Parameters:
    ///   - id: oberster Knoten des Astes; `nil` für die ganze Mindmap.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Änderung oder `nil`, wenn kein Knoten von Hand gesetzt war.
    public mutating func rearrange(_ id: UUID? = nil, now: Date) -> MindChange? {
        let changed = subtreeIDs(of: id ?? rootID).compactMap { key -> MindNode? in
            guard key != rootID, var node = nodes[key], node.position != nil else {
                return nil
            }
            node.position = nil
            return node
        }
        return changed.isEmpty ? nil : commit(changed, now: now)
    }

    /// Wendet eine Änderung an – für „Rückgängig“ (mit `reversed`) und „Wiederherstellen“.
    ///
    /// Die Knoten bekommen den aktuellen Zeitpunkt als letzte Änderung, damit der wiederhergestellte Stand beim
    /// Zusammenführen als der jüngere gilt.
    ///
    /// - Parameters:
    ///   - change: Änderung; maßgeblich ist je Knoten der Stand „danach“.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: die angewandte Änderung mit dem tatsächlichen Stand davor und danach.
    public mutating func apply(_ change: MindChange, now: Date) -> MindChange {
        var final: [UUID: MindNode?] = [:]
        var order: [UUID] = []
        for entry in change.entries {
            if final[entry.id] == nil {
                order.append(entry.id)
            }
            final[entry.id] = .some(entry.after)
        }
        let written = order.compactMap { final[$0] ?? nil }
        let removed = order.filter { (final[$0] ?? nil) == nil && nodes[$0] != nil }
        return commit(written, removed: removed, now: now)
    }

    /// Übernimmt Knoten aus der Ablage: Je Knoten gewinnt der jüngere Stand; Knoten, die es dort nicht mehr gibt, fallen weg.
    ///
    /// Beschädigte Verweise werden wie beim Lesen berichtigt.
    ///
    /// - Parameters:
    ///   - stored: Knoten der Ablage.
    ///   - keeping: Kennungen, die auch ohne Datei bleiben (noch nicht geschriebene Knoten).
    ///   - title: Titel der Mindmap für ein neu entstehendes Thema.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: `true`, wenn sich der Baum geändert hat.
    public mutating func adopt(_ stored: [MindNode], keeping: Set<UUID>, title: String, now: Date) -> Bool {
        var merged: [MindNode] = []
        var seen: Set<UUID> = []
        for node in stored {
            seen.insert(node.id)
            merged.append(nodes[node.id].map { MindNode.merged($0, node) } ?? node)
        }
        for (id, node) in nodes where !seen.contains(id) && (keeping.contains(id) || id == rootID) {
            merged.append(node)
        }
        let rebuilt = MindTree(rootID: rootID, title: title, nodes: merged, now: now)
        guard rebuilt.nodes != nodes else {
            return false
        }
        self = rebuilt
        return true
    }
}
