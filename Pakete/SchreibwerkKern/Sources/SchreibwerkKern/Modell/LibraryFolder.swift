//
//  LibraryFolder.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 18.12.2026 (v0.3.7: Zeitpunkte auf ganze Sekunden, wie die Ablage sie schreibt – Befund vom Testabend)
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
    /// Zeitpunkt der Anlage, auf ganze Sekunden – so, wie die Ablage ihn schreibt.
    public var createdAt: Date {
        didSet { createdAt = createdAt.wholeSeconds }
    }
    /// Zeitpunkt der letzten Änderung, auf ganze Sekunden: Der Stand im Speicher gleicht dem, der nach dem Schreiben und Lesen entsteht.
    public var modifiedAt: Date {
        didSet { modifiedAt = modifiedAt.wholeSeconds }
    }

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
        self.createdAt = createdAt.wholeSeconds
        self.modifiedAt = modifiedAt.wholeSeconds
    }
}
