//
//  StorageFormat.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 17.12.2026 (v0.3.2: Fehler „noch nicht geladen“, Ordner `Protokoll/`)
//
//  Zweck: Version des Dateiformats, die Kennzeichnungsdatei der Ablage,
//  die gemeinsame JSON-Kodierung aller Beschreibungen und die Fehler der
//  Ablage.
//
//  Die Beschreibungen sind lesbares JSON (eingerückt, Schlüssel sortiert,
//  Zeitpunkte nach ISO 8601). Unbekannte Schlüssel werden beim Lesen
//  übergangen, damit neuere Versionen Felder ergänzen können.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Version des Dateiformats.
public enum StorageFormat {
    /// Version, die diese App schreibt.
    public static let current = 1
}

/// Kennzeichnungsdatei im Wurzelordner der Ablage (`schreibwerk.json`).
public struct StorageMarker: Codable, Equatable, Sendable {
    /// Version des Dateiformats der Ablage.
    public var formatVersion: Int
    /// Zeitpunkt, zu dem die Ablage angelegt wurde.
    public var createdAt: Date

    /// Legt eine Kennzeichnung an.
    ///
    /// - Parameters:
    ///   - formatVersion: Version des Dateiformats.
    ///   - createdAt: Zeitpunkt der Anlage.
    public init(formatVersion: Int = StorageFormat.current, createdAt: Date) {
        self.formatVersion = formatVersion
        self.createdAt = createdAt
    }
}

/// Fehler der Ablage.
public enum StorageError: Error, Equatable, Sendable {
    /// Eine erwartete Datei oder ein Ordner fehlt. Wert: Name.
    case notFound(String)
    /// Eine Datei ließ sich nicht lesen oder nicht auswerten. Wert: Name.
    case unreadable(String)
    /// Die Daten stammen aus einer neueren Version der App. Wert: Formatversion.
    case newerFormat(Int)
    /// Ein Wert ist für die Aktion unzulässig. Wert: Beschreibung.
    case invalid(String)
    /// Eine Datei oder ein Ordner ist noch nicht geladen: Platzhalter des Dateianbieters, Ordner nicht
    /// aufgefrischt oder Auffrischen nicht möglich. Kein Fehler der Daten; später erneut versuchen. Wert: Name.
    case notLoaded(String)

    /// `true`, wenn der Fehler „noch nicht geladen“ bedeutet.
    ///
    /// - Parameter error: beliebiger Fehler.
    /// - Returns: `true` für `StorageError.notLoaded`.
    public static func isNotLoaded(_ error: Error) -> Bool {
        if case StorageError.notLoaded = error {
            return true
        }
        return false
    }
}

/// Gemeinsame JSON-Kodierung aller Beschreibungen.
public enum StorageCoding {
    /// Kodiert einen Wert als lesbares JSON.
    ///
    /// - Parameter value: zu kodierender Wert.
    /// - Returns: JSON-Daten (eingerückt, Schlüssel sortiert, ISO-8601-Zeitpunkte).
    /// - Throws: Fehler des Kodierers.
    public static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(value)
    }

    /// Liest einen Wert aus JSON.
    ///
    /// - Parameters:
    ///   - type: erwarteter Typ.
    ///   - data: JSON-Daten.
    ///   - name: Dateiname für die Fehlermeldung.
    /// - Returns: gelesener Wert.
    /// - Throws: `StorageError.unreadable`, wenn die Daten nicht zum Typ passen.
    public static func decode<T: Decodable>(_ type: T.Type, from data: Data, name: String) throws -> T {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw StorageError.unreadable(name)
        }
    }

    /// Prüft, ob eine gelesene Formatversion von dieser App verarbeitet werden kann.
    ///
    /// - Parameter version: gelesene Formatversion.
    /// - Throws: `StorageError.newerFormat`, wenn die Version neuer ist als die der App.
    public static func checkVersion(_ version: Int) throws {
        if version > StorageFormat.current {
            throw StorageError.newerFormat(version)
        }
    }
}
