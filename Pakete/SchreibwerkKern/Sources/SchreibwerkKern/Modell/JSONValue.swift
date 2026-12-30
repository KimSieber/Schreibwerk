//
//  JSONValue.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//
//  Zweck: Beliebiger JSON-Wert. Damit behalten Beschreibungen Felder, die
//  diese Version der App nicht kennt, beim Lesen und schreiben sie
//  unverändert zurück – eine neuere Version verliert so nichts, wenn eine
//  ältere dieselbe Datei ändert.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Beliebiger JSON-Wert.
public enum JSONValue: Codable, Equatable, Sendable {
    /// `null`.
    case null
    /// Wahrheitswert.
    case bool(Bool)
    /// Ganze Zahl.
    case integer(Int64)
    /// Kommazahl.
    case number(Double)
    /// Text.
    case string(String)
    /// Liste.
    case array([JSONValue])
    /// Objekt.
    case object([String: JSONValue])

    /// Liest einen beliebigen JSON-Wert.
    ///
    /// - Parameter decoder: Dekodierer.
    /// - Throws: `DecodingError`, wenn an der Stelle kein JSON-Wert steht.
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int64.self) {
            self = .integer(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    /// Schreibt den Wert so, wie er gelesen wurde.
    ///
    /// - Parameter encoder: Kodierer.
    /// - Throws: Fehler des Kodierers.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .integer(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }
}

/// Schlüssel mit beliebigem Namen, für Beschreibungen mit unbekannten Feldern.
struct AnyCodingKey: CodingKey, Hashable {
    /// Name des Felds.
    let stringValue: String
    /// Schlüssel sind immer Namen, nie Positionen.
    var intValue: Int? { nil }

    /// Legt einen Schlüssel mit Namen an.
    ///
    /// - Parameter stringValue: Name des Felds.
    init(stringValue: String) {
        self.stringValue = stringValue
    }

    /// Schlüssel nach Position gibt es nicht.
    ///
    /// - Parameter intValue: Position.
    init?(intValue: Int) {
        nil
    }

    /// Legt einen Schlüssel mit Namen an.
    ///
    /// - Parameter name: Name des Felds.
    init(_ name: String) {
        self.stringValue = name
    }
}

// MARK: - Unbekannte Felder (M2-38aa7e14)

extension KeyedDecodingContainer where Key == AnyCodingKey {
    /// Felder der Datei, die diese Version nicht kennt.
    ///
    /// - Parameter known: Namen der bekannten Felder.
    /// - Returns: Name → Wert aller übrigen Felder.
    /// - Throws: `DecodingError`, wenn ein Wert kein JSON ist.
    func unknownFields(besides known: some Sequence<String>) throws -> [String: JSONValue] {
        let known = Set(known)
        var unknown: [String: JSONValue] = [:]
        for key in allKeys where !known.contains(key.stringValue) {
            unknown[key.stringValue] = try decode(JSONValue.self, forKey: key)
        }
        return unknown
    }
}

extension KeyedEncodingContainer where Key == AnyCodingKey {
    /// Schreibt die aufbewahrten unbekannten Felder zurück; ein inzwischen bekannter Name wird übergangen.
    ///
    /// - Parameters:
    ///   - unknown: aufbewahrte Felder.
    ///   - known: Namen der bekannten Felder.
    /// - Throws: Fehler des Kodierers.
    mutating func encode(unknown: [String: JSONValue], besides known: some Sequence<String>) throws {
        let known = Set(known)
        for (name, value) in unknown where !known.contains(name) {
            try encode(value, forKey: AnyCodingKey(name))
        }
    }
}
