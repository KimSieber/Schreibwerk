//
//  LibraryFolder.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Beschreibung eines Ordners der Bibliothek (`Ordner/<Kennung>.json`).
//  Ordner sind flach (keine Unterordner) und tragen Namen und Kennfarbe.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Ordner der Bibliothek.
public struct LibraryFolder: Codable, Equatable, Identifiable, Sendable {
    /// Version des Dateiformats.
    public var formatVersion: Int
    /// Kennung; zugleich Dateiname ohne Endung.
    public let id: UUID
    /// Name des Ordners.
    public var name: String
    /// Kennfarbe als Hex-Text („#RRGGBB“).
    public var colorHex: String
    /// Zeitpunkt der Anlage.
    public var createdAt: Date
    /// Zeitpunkt der letzten Änderung.
    public var modifiedAt: Date

    /// Legt einen Ordner an.
    ///
    /// - Parameters:
    ///   - formatVersion: Version des Dateiformats.
    ///   - id: Kennung.
    ///   - name: Name.
    ///   - colorHex: Kennfarbe als Hex-Text.
    ///   - createdAt: Zeitpunkt der Anlage.
    ///   - modifiedAt: Zeitpunkt der letzten Änderung.
    public init(
        formatVersion: Int = StorageFormat.current,
        id: UUID = UUID(),
        name: String,
        colorHex: String,
        createdAt: Date,
        modifiedAt: Date
    ) {
        self.formatVersion = formatVersion
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
    }
}
