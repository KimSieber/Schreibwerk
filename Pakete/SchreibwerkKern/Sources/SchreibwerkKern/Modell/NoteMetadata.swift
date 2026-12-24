//
//  NoteMetadata.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.4: Dokumentart Whiteboard)
//  Geändert: 15.12.2026 (v0.2.5: Dokumentart Mindmap)
//  Geändert: 18.12.2026 (v0.3.7: Zeitpunkte auf ganze Sekunden, wie die Ablage sie schreibt – Befund vom Testabend)
//
//  Zweck: Beschreibung einer Notiz (`notiz.json`): Art (Notizbuch oder
//  lose Notiz), Titel, Einbandfarbe, Ordner, Zeitpunkte, Papierkorb und
//  die Reihenfolge der Seiten. Dazu die Papiereinstellung, die neue
//  Seiten der Notiz übernehmen.
//
//  Ein Whiteboard hat dieselbe Beschreibung in einer eigenen Datei
//  (`Flaechen/<Kennung>/flaeche.json`): keine Seiten; die Lineatur der
//  Papiereinstellung ist der Hintergrund der Fläche, `occupied` ihr
//  belegter Bereich. So gelten Titel, Farbe, Ordner, Papierkorb, Suche
//  und Sortierung der Bibliothek für alle Dokumentarten gleich.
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
    /// Whiteboard: eine Fläche ohne Seitengrenzen (seit 0.3). Liegt in der Ablage unter `Flaechen/`, nicht unter `Notizen/`.
    case whiteboard
    /// Mindmap: eine Fläche mit Knoten und Verbindungen (seit 0.3). Liegt wie das Whiteboard unter `Flaechen/`.
    case mindmap
    /// PDF-Datei zum Ansehen (seit 0.6). Liegt unter `Dokumente/`; nur dort darf diese Art vorkommen – eine ältere Version kennt sie nicht.
    case pdf

    /// `true` für Dokumentarten mit einer Fläche statt Seiten.
    public var isBoard: Bool {
        self == .whiteboard || self == .mindmap
    }

    /// `true` für Dokumentarten mit beschreibbaren Seiten (Notizbuch, lose Notiz).
    public var hasPages: Bool {
        self == .notebook || self == .looseNote
    }

    /// Ordner der Ablage, in dem Dokumente dieser Art liegen.
    public var place: DocumentPlace {
        self == .pdf ? .documents : isBoard ? .boards : .notes
    }
}

/// Ordner der Ablage für eine Gruppe von Dokumentarten.
public enum DocumentPlace: CaseIterable, Equatable, Sendable {
    /// `Notizen/`: Notizbücher und lose Notizen.
    case notes
    /// `Flaechen/`: Whiteboards und Mindmaps.
    case boards
    /// `Dokumente/`: PDF-Dateien (seit 0.6).
    case documents

    /// Name des Ordners.
    public var directoryName: String {
        switch self {
        case .notes: StoragePaths.notesDirectory
        case .boards: StoragePaths.boardsDirectory
        case .documents: StoragePaths.documentsDirectory
        }
    }

    /// Name der Beschreibungsdatei im Ordner eines Dokuments.
    public var fileName: String {
        switch self {
        case .notes: StoragePaths.noteFile
        case .boards: StoragePaths.boardFile
        case .documents: StoragePaths.documentFile
        }
    }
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
    /// Zeitpunkt der Anlage, auf ganze Sekunden – so, wie die Ablage ihn schreibt.
    public var createdAt: Date {
        didSet { createdAt = createdAt.wholeSeconds }
    }
    /// Zeitpunkt der letzten Änderung, auf ganze Sekunden: Der Stand im Speicher gleicht dem, der nach dem Schreiben und Lesen entsteht.
    public var modifiedAt: Date {
        didSet { modifiedAt = modifiedAt.wholeSeconds }
    }
    /// Zeitpunkt, zu dem die Notiz in den Papierkorb gelegt wurde; `nil` = nicht im Papierkorb.
    public var trashedAt: Date? {
        didSet { trashedAt = trashedAt?.wholeSeconds }
    }
    /// Seiten in ihrer Reihenfolge.
    public var pageIDs: [UUID]
    /// Papier, das neue Seiten übernehmen; bei einer Fläche gibt die Lineatur den Hintergrund an.
    public var defaultPaper: PaperSettings
    /// Belegter Bereich einer Fläche in Flächenkoordinaten; `nil` bei Notizen und bei einer leeren Fläche.
    public var occupied: PageFrame?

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
    ///   - occupied: belegter Bereich einer Fläche.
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
        defaultPaper: PaperSettings = .standard,
        occupied: PageFrame? = nil
    ) {
        self.formatVersion = formatVersion
        self.id = id
        self.kind = kind
        self.title = title
        self.coverColorHex = coverColorHex
        self.folderID = folderID
        self.createdAt = createdAt.wholeSeconds
        self.modifiedAt = modifiedAt.wholeSeconds
        self.trashedAt = trashedAt?.wholeSeconds
        self.pageIDs = pageIDs
        self.defaultPaper = defaultPaper
        self.occupied = occupied
    }
}
