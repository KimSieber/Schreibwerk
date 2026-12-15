//
//  MindNode.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//
//  Zweck: Knoten einer Mindmap – Elternknoten, Reihenfolge unter den
//  Geschwistern, von Hand gesetzte Lage, Text, Farbe, eingeklappt,
//  Größe der Handschrift und Änderungszeit. Liegt als eine Datei je
//  Knoten im Ordner der Fläche:
//
//      Flaechen/<Kennung>/Knoten/<Kennung>.json
//
//  Die Handschrift eines Knotens ist eine eigene Zeichnungsdatei daneben
//  (`<Kennung>.data`). Felder, die diese Version nicht kennt, bleiben
//  beim Lesen erhalten und werden unverändert zurückgeschrieben.
//
//  Das Thema der Mindmap ist der Knoten ohne Elternknoten; angelegt wird
//  es mit der Kennung der Fläche.
//
//  Abgrenzung: Baum und Reparatur beschädigter Verweise → MindTree;
//  Anordnung → MindLayout.
//
//  Abhängigkeiten: Foundation, CoreGraphics, JSONValue, StorageFormat.
//

import CoreGraphics
import Foundation

/// Versatz oder Größe in Flächenkoordinaten, wie sie in der Datei eines Knotens stehen.
public struct MindVector: Codable, Equatable, Hashable, Sendable {
    /// Waagerechter Anteil.
    public var x: Double
    /// Senkrechter Anteil.
    public var y: Double

    /// Legt einen Versatz an.
    ///
    /// - Parameters:
    ///   - x: waagerechter Anteil.
    ///   - y: senkrechter Anteil.
    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    /// Versatz aus einem Punkt.
    ///
    /// - Parameter point: Punkt.
    public init(_ point: CGPoint) {
        self.init(x: Double(point.x), y: Double(point.y))
    }

    /// Größe als Versatz (Breite, Höhe).
    ///
    /// - Parameter size: Größe.
    public init(_ size: CGSize) {
        self.init(x: Double(size.width), y: Double(size.height))
    }

    /// Der Versatz als Punkt.
    public var cgPoint: CGPoint {
        CGPoint(x: x, y: y)
    }

    /// Der Versatz als Größe; negative Anteile gelten als null.
    public var cgSize: CGSize {
        CGSize(width: max(x, 0), height: max(y, 0))
    }

    /// `true`, wenn beide Anteile endliche Zahlen sind.
    public var isFinite: Bool {
        x.isFinite && y.isFinite
    }
}

/// Knoten einer Mindmap.
public struct MindNode: Codable, Equatable, Identifiable, Sendable {
    /// Namen der Felder, die diese Version kennt.
    enum Field: String, CaseIterable {
        case formatVersion, id, parentID, order, position, text, colorHex, isCollapsed, inkSize, modifiedAt

        /// Schlüssel des Felds.
        var key: AnyCodingKey {
            AnyCodingKey(rawValue)
        }
    }

    /// Version des Dateiformats, in der die Datei geschrieben wurde.
    public var formatVersion: Int
    /// Kennung; zugleich der Dateiname.
    public let id: UUID
    /// Elternknoten; `nil` beim Thema.
    public var parentID: UUID?
    /// Reihenfolge unter den Geschwistern, aufsteigend.
    public var order: Double
    /// Von Hand gesetzte Lage: Versatz vom Mittelpunkt des Elternknotens zum eigenen Mittelpunkt, beim Thema die Lage
    /// auf der Fläche. `nil` = die Anordnung bestimmt die Lage.
    public var position: MindVector?
    /// Text des Knotens.
    public var text: String
    /// Eigene Farbe als Hex-Text; `nil` = die Farbe des Astes gilt.
    public var colorHex: String?
    /// `true`, wenn der Ast unter dem Knoten eingeklappt ist.
    public var isCollapsed: Bool
    /// Größe der Handschrift des Knotens (ihre Zeichnungsdatei liegt daneben); `nil` bei einem Knoten ohne Handschrift.
    public var inkSize: MindVector?
    /// Zeitpunkt der letzten Änderung, auf ganze Sekunden; beim Zusammenführen gewinnt der jüngere Stand.
    public var modifiedAt: Date {
        didSet { modifiedAt = modifiedAt.wholeSeconds }
    }
    /// Felder der Datei, die diese Version nicht kennt.
    public var unknownFields: [String: JSONValue]

    /// Legt einen Knoten an.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - parentID: Elternknoten oder `nil` für das Thema.
    ///   - order: Reihenfolge unter den Geschwistern.
    ///   - text: Text.
    ///   - colorHex: eigene Farbe oder `nil`.
    ///   - modifiedAt: Zeitpunkt der letzten Änderung.
    public init(id: UUID = UUID(), parentID: UUID?, order: Double = 0, text: String = "", colorHex: String? = nil, modifiedAt: Date) {
        self.formatVersion = StorageFormat.current
        self.id = id
        self.parentID = parentID
        self.order = order
        self.position = nil
        self.text = text
        self.colorHex = colorHex
        self.isCollapsed = false
        self.inkSize = nil
        self.modifiedAt = modifiedAt.wholeSeconds
        self.unknownFields = [:]
    }

    /// Liest einen Knoten; unbekannte Felder werden aufbewahrt.
    ///
    /// Eine Lage oder Größe mit Werten, die keine endlichen Zahlen sind, gilt als nicht gesetzt.
    ///
    /// - Parameter decoder: Dekodierer.
    /// - Throws: `DecodingError`, wenn Kennung oder Änderungszeit fehlen oder nicht passen.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: AnyCodingKey.self)
        formatVersion = try container.decodeIfPresent(Int.self, forKey: Field.formatVersion.key) ?? 1
        id = try container.decode(UUID.self, forKey: Field.id.key)
        parentID = try container.decodeIfPresent(UUID.self, forKey: Field.parentID.key)
        let storedOrder = try container.decodeIfPresent(Double.self, forKey: Field.order.key) ?? 0
        order = storedOrder.isFinite ? storedOrder : 0
        position = try container.decodeIfPresent(MindVector.self, forKey: Field.position.key).flatMap { $0.isFinite ? $0 : nil }
        text = try container.decodeIfPresent(String.self, forKey: Field.text.key) ?? ""
        colorHex = try container.decodeIfPresent(String.self, forKey: Field.colorHex.key)
        isCollapsed = try container.decodeIfPresent(Bool.self, forKey: Field.isCollapsed.key) ?? false
        inkSize = try container.decodeIfPresent(MindVector.self, forKey: Field.inkSize.key).flatMap { $0.isFinite ? $0 : nil }
        modifiedAt = try container.decode(Date.self, forKey: Field.modifiedAt.key)
        let known = Set(Field.allCases.map(\.rawValue))
        var unknown: [String: JSONValue] = [:]
        for key in container.allKeys where !known.contains(key.stringValue) {
            unknown[key.stringValue] = try container.decode(JSONValue.self, forKey: key)
        }
        unknownFields = unknown
    }

    /// Schreibt den Knoten samt der aufbewahrten unbekannten Felder.
    ///
    /// - Parameter encoder: Kodierer.
    /// - Throws: Fehler des Kodierers.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: AnyCodingKey.self)
        let known = Set(Field.allCases.map(\.rawValue))
        for (name, value) in unknownFields where !known.contains(name) {
            try container.encode(value, forKey: AnyCodingKey(name))
        }
        try container.encode(formatVersion, forKey: Field.formatVersion.key)
        try container.encode(id, forKey: Field.id.key)
        try container.encodeIfPresent(parentID, forKey: Field.parentID.key)
        try container.encode(order, forKey: Field.order.key)
        try container.encodeIfPresent(position, forKey: Field.position.key)
        try container.encode(text, forKey: Field.text.key)
        try container.encodeIfPresent(colorHex, forKey: Field.colorHex.key)
        try container.encode(isCollapsed, forKey: Field.isCollapsed.key)
        try container.encodeIfPresent(inkSize, forKey: Field.inkSize.key)
        try container.encode(modifiedAt, forKey: Field.modifiedAt.key)
    }

    /// `true`, wenn der Knoten Handschrift trägt.
    public var hasInk: Bool {
        inkSize != nil
    }

    /// Text ohne Leerraum am Anfang und Ende.
    public var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Führt zwei Stände desselben Knotens zusammen.
    ///
    /// - Parameters:
    ///   - primary: Stand der eigentlichen Datei.
    ///   - other: Stand der Konfliktkopie.
    /// - Returns: jüngerer Stand; bei gleichem Zeitpunkt der der eigentlichen Datei.
    public static func merged(_ primary: MindNode, _ other: MindNode) -> MindNode {
        other.modifiedAt > primary.modifiedAt ? other : primary
    }
}
