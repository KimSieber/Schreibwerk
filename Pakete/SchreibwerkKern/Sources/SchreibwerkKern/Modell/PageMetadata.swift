//
//  PageMetadata.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 16.12.2026 (v0.3.1) – `PageFrame.staggered(past:)`.
//  Geändert: 18.12.2026 (v0.3.7: Zeitpunkte auf ganze Sekunden, wie die Ablage sie schreibt – Befund vom Testabend)
//  Geändert: 25.12.2026 (v0.6.1: geprüfte Namen der Anhänge, SW-75)
//
//  Zweck: Beschreibung einer Seite (`seite.json`): Papier, Größe,
//  optionaler PDF-Hintergrund und die Elemente auf der Seite (Textfelder,
//  Bilder). Die Handschrift liegt als eigene Datei daneben und wird vom
//  Kern nicht ausgewertet.
//
//  Alle Maße sind Seitenkoordinaten in Punkt, Ursprung oben links.
//
//  Abhängigkeiten: Foundation, CoreGraphics, Paper, NoteMetadata.
//

import CoreGraphics
import Foundation

/// Größe einer Seite in Punkt.
public struct PageSize: Codable, Equatable, Hashable, Sendable {
    /// Breite in Punkt.
    public var width: Double
    /// Höhe in Punkt.
    public var height: Double

    /// Legt eine Größe an.
    ///
    /// - Parameters:
    ///   - width: Breite in Punkt.
    ///   - height: Höhe in Punkt.
    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    /// Übernimmt eine CoreGraphics-Größe.
    ///
    /// - Parameter size: Größe in Punkt.
    public init(_ size: CGSize) {
        self.init(width: Double(size.width), height: Double(size.height))
    }

    /// Größe für CoreGraphics.
    public var cgSize: CGSize {
        CGSize(width: width, height: height)
    }
}

/// Rahmen eines Elements auf der Seite in Punkt.
public struct PageFrame: Codable, Equatable, Hashable, Sendable {
    /// Linke Kante.
    public var x: Double
    /// Obere Kante.
    public var y: Double
    /// Breite.
    public var width: Double
    /// Höhe.
    public var height: Double

    /// Legt einen Rahmen an.
    ///
    /// - Parameters:
    ///   - x: linke Kante.
    ///   - y: obere Kante.
    ///   - width: Breite.
    ///   - height: Höhe.
    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    /// Übernimmt ein CoreGraphics-Rechteck.
    ///
    /// - Parameter rect: Rechteck in Seitenkoordinaten.
    public init(_ rect: CGRect) {
        self.init(
            x: Double(rect.origin.x), y: Double(rect.origin.y),
            width: Double(rect.size.width), height: Double(rect.size.height)
        )
    }

    /// Rahmen für CoreGraphics.
    public var cgRect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }

    /// Rahmen, der nicht deckungsgleich auf einem vorhandenen liegt.
    ///
    /// Verarbeitung: Liegt die linke obere Ecke auf der eines vorhandenen
    /// Rahmens (bis auf einen Punkt), rückt der Rahmen um `step` nach rechts
    /// unten – so oft, bis die Ecke frei ist oder `tries` erreicht ist. So
    /// verdeckt ein neu eingefügtes Element kein vorhandenes vollständig.
    ///
    /// - Parameters:
    ///   - others: Rahmen der vorhandenen Elemente.
    ///   - step: Versatz je Schritt in Punkt.
    ///   - tries: Höchstzahl der Schritte.
    /// - Returns: versetzter Rahmen gleicher Größe.
    public func staggered(past others: [PageFrame], step: Double = 28, tries: Int = 12) -> PageFrame {
        var result = self
        var count = 0
        while count < tries, others.contains(where: { abs($0.x - result.x) < 1 && abs($0.y - result.y) < 1 }) {
            result.x += step
            result.y += step
            count += 1
        }
        return result
    }

    /// Rahmen, der vollständig innerhalb der Seite liegt.
    ///
    /// Verarbeitung: Die Größe wird auf die Seite und eine Mindestgröße
    /// begrenzt, danach wird der Rahmen in die Seite geschoben.
    ///
    /// - Parameters:
    ///   - page: Größe der Seite.
    ///   - minimum: kleinste zulässige Kantenlänge.
    /// - Returns: begrenzter Rahmen.
    public func clamped(to page: PageSize, minimum: Double = 24) -> PageFrame {
        let newWidth = min(max(width, minimum), max(page.width, minimum))
        let newHeight = min(max(height, minimum), max(page.height, minimum))
        let newX = min(max(x, 0), max(page.width - newWidth, 0))
        let newY = min(max(y, 0), max(page.height - newHeight, 0))
        return PageFrame(x: newX, y: newY, width: newWidth, height: newHeight)
    }
}

/// PDF-Seite als Hintergrund einer Seite.
public struct PageBackground: Codable, Equatable, Hashable, Sendable {
    /// Dateiname der PDF-Datei im Anhangsordner der Notiz.
    public var attachment: String
    /// Seite innerhalb der PDF-Datei, gezählt ab 0.
    public var pageIndex: Int

    /// Legt einen Hintergrund an.
    ///
    /// - Parameters:
    ///   - attachment: Dateiname der PDF-Datei im Anhangsordner.
    ///   - pageIndex: Seite innerhalb der PDF-Datei, ab 0.
    public init(attachment: String, pageIndex: Int) {
        self.attachment = attachment
        self.pageIndex = pageIndex
    }
}

/// Element auf einer Seite: Textfeld, Bild oder Form.
public struct PageElement: Codable, Equatable, Identifiable, Sendable {
    /// Art eines Elements.
    public enum Kind: String, Codable, Sendable {
        /// Textfeld.
        case text
        /// Bild aus dem Anhangsordner.
        case image
        /// Form mit Füllung (seit 0.6); sie steht nie in `seite.json`, sondern in einer eigenen Datei.
        case shape
    }

    /// Kennung.
    public let id: UUID
    /// Textfeld, Bild oder Form.
    public var kind: Kind
    /// Lage und Größe auf der Seite.
    public var frame: PageFrame
    /// Inhalt eines Textfelds.
    public var text: String?
    /// Schriftgröße eines Textfelds in Punkt.
    public var fontSize: Double?
    /// Schriftfarbe eines Textfelds als Hex-Text.
    public var colorHex: String?
    /// Dateiname eines Bilds im Anhangsordner.
    public var attachment: String?
    /// Aussehen einer Form.
    public var shape: ShapeLook?

    /// Standardschriftgröße neuer Textfelder in Punkt.
    public static let defaultFontSize: Double = 16
    /// Standardschriftfarbe neuer Textfelder.
    public static let defaultColorHex = "#1C2438"

    /// Legt ein Textfeld an.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - frame: Lage und Größe.
    ///   - text: Inhalt.
    ///   - fontSize: Schriftgröße in Punkt.
    ///   - colorHex: Schriftfarbe als Hex-Text.
    /// - Returns: Textfeld.
    public static func text(
        id: UUID = UUID(),
        frame: PageFrame,
        text: String,
        fontSize: Double = defaultFontSize,
        colorHex: String = defaultColorHex
    ) -> PageElement {
        PageElement(id: id, kind: .text, frame: frame, text: text, fontSize: fontSize, colorHex: colorHex, attachment: nil)
    }

    /// Legt ein Bild an.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - frame: Lage und Größe.
    ///   - attachment: Dateiname im Anhangsordner.
    /// - Returns: Bildelement.
    public static func image(id: UUID = UUID(), frame: PageFrame, attachment: String) -> PageElement {
        PageElement(id: id, kind: .image, frame: frame, text: nil, fontSize: nil, colorHex: nil, attachment: attachment)
    }

    /// Legt ein Element mit allen Feldern an.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - kind: Textfeld oder Bild.
    ///   - frame: Lage und Größe.
    ///   - text: Inhalt eines Textfelds.
    ///   - fontSize: Schriftgröße eines Textfelds.
    ///   - colorHex: Schriftfarbe eines Textfelds.
    ///   - attachment: Dateiname eines Bilds.
    public init(
        id: UUID,
        kind: Kind,
        frame: PageFrame,
        text: String?,
        fontSize: Double?,
        colorHex: String?,
        attachment: String?
    ) {
        self.id = id
        self.kind = kind
        self.frame = frame
        self.text = text
        self.fontSize = fontSize
        self.colorHex = colorHex
        self.attachment = attachment
    }
}

/// Beschreibung einer Seite.
public struct PageMetadata: Codable, Equatable, Identifiable, Sendable {
    /// Version des Dateiformats.
    public var formatVersion: Int
    /// Kennung; zugleich Name des Seitenordners.
    public let id: UUID
    /// Papier der Seite.
    public var paper: PaperSettings
    /// Größe der Seite in Punkt.
    public var size: PageSize
    /// PDF-Seite als Hintergrund oder `nil`.
    public var background: PageBackground?
    /// Elemente in Zeichenreihenfolge (unten zuerst).
    public var elements: [PageElement]
    /// Zeitpunkt der Anlage, auf ganze Sekunden – so, wie die Ablage ihn schreibt.
    public var createdAt: Date {
        didSet { createdAt = createdAt.wholeSeconds }
    }
    /// Zeitpunkt der letzten Änderung, auf ganze Sekunden: Der Stand im Speicher gleicht dem, der nach dem Schreiben und Lesen entsteht.
    public var modifiedAt: Date {
        didSet { modifiedAt = modifiedAt.wholeSeconds }
    }

    /// Legt eine Seitenbeschreibung an.
    ///
    /// - Parameters:
    ///   - formatVersion: Version des Dateiformats.
    ///   - id: Kennung.
    ///   - paper: Papier.
    ///   - size: Größe; ohne Angabe die Größe des Papierformats.
    ///   - background: PDF-Hintergrund oder `nil`.
    ///   - elements: Elemente der Seite.
    ///   - createdAt: Zeitpunkt der Anlage.
    ///   - modifiedAt: Zeitpunkt der letzten Änderung.
    public init(
        formatVersion: Int = StorageFormat.current,
        id: UUID = UUID(),
        paper: PaperSettings,
        size: PageSize? = nil,
        background: PageBackground? = nil,
        elements: [PageElement] = [],
        createdAt: Date,
        modifiedAt: Date
    ) {
        self.formatVersion = formatVersion
        self.id = id
        self.paper = paper
        self.size = size ?? PageSize(paper.format.size)
        self.background = background
        self.elements = elements
        self.createdAt = createdAt.wholeSeconds
        self.modifiedAt = modifiedAt.wholeSeconds
    }

    /// Dieselbe Beschreibung mit einer anderen Kennung.
    ///
    /// - Parameter id: neue Kennung.
    /// - Returns: Beschreibung mit der neuen Kennung.
    func withID(_ id: UUID) -> PageMetadata {
        PageMetadata(
            formatVersion: formatVersion, id: id, paper: paper, size: size, background: background, elements: elements,
            createdAt: createdAt, modifiedAt: modifiedAt
        )
    }

    /// Dateinamen aller Anhänge, auf die die Seite verweist – wie sie gespeichert sind, ungeprüft.
    /// Nur zum Vergleichen; ein Dateipfad entsteht aus `attachmentNames()`.
    public var referencedAttachments: Set<String> {
        var names = Set(elements.compactMap(\.attachment))
        if let background {
            names.insert(background.attachment)
        }
        return names
    }

    /// Geprüfte Dateinamen aller Anhänge, auf die die Seite verweist.
    ///
    /// - Returns: Namen in fester Reihenfolge.
    /// - Throws: `StorageError.invalid`, wenn ein Verweis kein einfacher Dateiname ist (SW-75).
    public func attachmentNames() throws -> [AttachmentName] {
        try referencedAttachments.sorted().map { try AttachmentName(checking: $0) }
    }

    /// Text aller Textfelder, zeilenweise verbunden (für die Suche).
    public var typedText: String {
        elements.compactMap { $0.kind == .text ? $0.text : nil }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
}
