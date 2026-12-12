//
//  NoteMetadata.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Beschreibung einer Notiz (`notiz.json`): Art (Notizbuch oder
//  lose Notiz), Titel, Einbandfarbe, Ordner, Zeitpunkte, Papierkorb und
//  die Reihenfolge der Seiten. Dazu die Papiereinstellung, die neue
//  Seiten der Notiz übernehmen.
//
//  Abgrenzung: Inhalt einer Seite → PageMetadata; Ordner → LibraryFolder.
//
//  Abhängigkeiten: Foundation, Paper.
//

import Foundation

/// Art einer Notiz.
public enum NoteKind: String, Codable, CaseIterable, Sendable {
    /// Notizbuch mit Einband und mehreren Seiten.
    case notebook
    /// Lose Notiz ohne Einband.
    case looseNote
}

/// Papier einer Seite: Lineatur und Format.
public struct PaperSettings: Codable, Equatable, Hashable, Sendable {
    /// Lineatur.
    public var style: PaperStyle
    /// Format.
    public var format: PaperFormat

    /// Standardpapier: liniert, A4 hochkant.
    public static let standard = PaperSettings(style: .lined, format: .a4Portrait)

    /// Legt eine Papiereinstellung an.
    ///
    /// - Parameters:
    ///   - style: Lineatur.
    ///   - format: Format.
    public init(style: PaperStyle, format: PaperFormat) {
        self.style = style
        self.format = format
    }
}

/// Beschreibung einer Notiz.
public struct NoteMetadata: Codable, Equatable, Identifiable, Sendable {
    /// Version des Dateiformats.
    public var formatVersion: Int
    /// Kennung; zugleich Name des Notizordners.
    public let id: UUID
    /// Notizbuch oder lose Notiz.
    public var kind: NoteKind
    /// Titel.
    public var title: String
    /// Einbandfarbe als Hex-Text („#RRGGBB“).
    public var coverColorHex: String
    /// Ordner der Bibliothek oder `nil` für „ohne Ordner“.
    public var folderID: UUID?
    /// Zeitpunkt der Anlage.
    public var createdAt: Date
    /// Zeitpunkt der letzten Änderung.
    public var modifiedAt: Date
    /// Zeitpunkt, zu dem die Notiz in den Papierkorb gelegt wurde; `nil` = nicht im Papierkorb.
    public var trashedAt: Date?
    /// Seiten in ihrer Reihenfolge.
    public var pageIDs: [UUID]
    /// Papier, das neue Seiten übernehmen.
    public var defaultPaper: PaperSettings

    /// `true`, wenn die Notiz im Papierkorb liegt.
    public var isTrashed: Bool {
        trashedAt != nil
    }

    /// Legt eine Beschreibung an.
    ///
    /// - Parameters:
    ///   - formatVersion: Version des Dateiformats.
    ///   - id: Kennung.
    ///   - kind: Notizbuch oder lose Notiz.
    ///   - title: Titel.
    ///   - coverColorHex: Einbandfarbe als Hex-Text.
    ///   - folderID: Ordner oder `nil`.
    ///   - createdAt: Zeitpunkt der Anlage.
    ///   - modifiedAt: Zeitpunkt der letzten Änderung.
    ///   - trashedAt: Zeitpunkt im Papierkorb oder `nil`.
    ///   - pageIDs: Seiten in ihrer Reihenfolge.
    ///   - defaultPaper: Papier für neue Seiten.
    public init(
        formatVersion: Int = StorageFormat.current,
        id: UUID = UUID(),
        kind: NoteKind,
        title: String,
        coverColorHex: String,
        folderID: UUID? = nil,
        createdAt: Date,
        modifiedAt: Date,
        trashedAt: Date? = nil,
        pageIDs: [UUID] = [],
        defaultPaper: PaperSettings = .standard
    ) {
        self.formatVersion = formatVersion
        self.id = id
        self.kind = kind
        self.title = title
        self.coverColorHex = coverColorHex
        self.folderID = folderID
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.trashedAt = trashedAt
        self.pageIDs = pageIDs
        self.defaultPaper = defaultPaper
    }
}
