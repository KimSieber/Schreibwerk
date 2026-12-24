//
//  ShapeElement.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.8, SW-61)
//
//  Zweck: Formen mit Füllung – Rechteck und Ellipse als eigene Ebene hinter
//  der Handschrift, auf Seite und Fläche.
//  - `ShapeLook`: Umriss, Füllung, Linie; dazu die Regel, dass Linie und
//    Füllung nie beide fehlen.
//  - `ShapeStep`: Schritt der Rückgängig-Folge.
//  - `ShapeHandle`: acht Griffe und der Rahmen, der beim Ziehen entsteht.
//  - `ShapeFile`: die Datei einer Form, `Formen/<UUID>.json` bei der Seite
//    oder der Fläche; unbekannte Felder bleiben erhalten.
//  - Ablage: Im Speicher ist eine Form ein `PageElement` der Art `.shape`
//    und nimmt dieselben Wege wie Textfelder und Bilder. In `seite.json`
//    und `Elemente/` steht sie nie: Version 0.5 kennt die Art nicht und
//    könnte die Seite sonst nicht mehr lesen.
//
//  Abhängigkeiten: Foundation, CoreGraphics, PageMetadata, LibraryStore,
//  BoardElement, ConflictResolver, JSONValue.
//

import CoreGraphics
import Foundation

/// Aussehen einer Form.
public struct ShapeLook: Codable, Equatable, Hashable, Sendable {
    /// Umriss einer Form.
    public enum Outline: String, Codable, CaseIterable, Sendable {
        /// Rechteck.
        case rectangle
        /// Ellipse.
        case ellipse
    }

    /// Wählbare Deckkraft der Füllung.
    public static let opacities = [0.25, 0.5, 1]
    /// Wählbare Linienstärken in Punkt: dünn, mittel, dick.
    public static let lineWidths = [1.5, 3, 6]

    /// Umriss.
    public var outline: Outline
    /// Farbe der Füllung als Hex-Text; `nil` = keine.
    public private(set) var fillHex: String?
    /// Deckkraft der Füllung (0…1).
    public var fillOpacity: Double
    /// Farbe der Linie als Hex-Text; `nil` = keine.
    public private(set) var lineHex: String?
    /// Stärke der Linie in Punkt.
    public var lineWidth: Double
    /// Zeitpunkt des Einfügens, auf ganze Sekunden; die neuere Form liegt oben.
    public private(set) var createdAt: Date

    /// Legt ein Aussehen an; fehlen Füllung und Linie, bekommt die Form eine Linie in der Standardfarbe.
    ///
    /// - Parameters:
    ///   - outline: Umriss.
    ///   - fillHex: Farbe der Füllung oder `nil`.
    ///   - fillOpacity: Deckkraft der Füllung.
    ///   - lineHex: Farbe der Linie oder `nil`.
    ///   - lineWidth: Stärke der Linie.
    ///   - createdAt: Zeitpunkt des Einfügens.
    public init(
        outline: Outline, fillHex: String?, fillOpacity: Double = opacities[0], lineHex: String?, lineWidth: Double = lineWidths[1],
        createdAt: Date = .distantPast
    ) {
        self.outline = outline
        self.fillHex = fillHex
        self.fillOpacity = min(max(fillOpacity, 0), 1)
        self.lineHex = fillHex == nil && lineHex == nil ? PageElement.defaultColorHex : lineHex
        self.lineWidth = max(lineWidth, 0.1)
        self.createdAt = createdAt.wholeSeconds
    }

    /// Dasselbe Aussehen mit einem anderen Zeitpunkt des Einfügens.
    ///
    /// - Parameter date: Zeitpunkt.
    /// - Returns: Aussehen.
    public func inserted(at date: Date) -> ShapeLook {
        var copy = self
        copy.createdAt = date.wholeSeconds
        return copy
    }

    /// Setzt die Farbe der Füllung.
    ///
    /// - Parameter hex: Farbe; `nil` = keine.
    /// - Returns: `false`, wenn die Form dann weder Füllung noch Linie hätte; es bleibt, wie es war.
    @discardableResult
    public mutating func setFill(_ hex: String?) -> Bool {
        guard hex != nil || lineHex != nil else {
            return false
        }
        fillHex = hex
        return true
    }

    /// Setzt die Farbe der Linie.
    ///
    /// - Parameter hex: Farbe; `nil` = keine.
    /// - Returns: `false`, wenn die Form dann weder Füllung noch Linie hätte; es bleibt, wie es war.
    @discardableResult
    public mutating func setLine(_ hex: String?) -> Bool {
        guard hex != nil || fillHex != nil else {
            return false
        }
        lineHex = hex
        return true
    }

    /// Umriss in einem Rahmen; die Linie liegt ganz innerhalb.
    ///
    /// - Parameter frame: Rahmen der Form.
    /// - Returns: Pfad.
    public func path(in frame: CGRect) -> CGPath {
        let inset = lineHex == nil ? 0 : min(CGFloat(lineWidth) / 2, frame.width / 2, frame.height / 2)
        let rect = frame.insetBy(dx: inset, dy: inset)
        return outline == .ellipse ? CGPath(ellipseIn: rect, transform: nil) : CGPath(rect: rect, transform: nil)
    }
}

public extension PageElement {
    /// Größe einer neuen Form in Punkt.
    static let newShapeSize = CGSize(width: 180, height: 120)

    /// Legt eine Form an.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - frame: Lage und Größe.
    ///   - style: Aussehen.
    /// - Returns: Form.
    static func shape(id: UUID = UUID(), frame: PageFrame, style: ShapeLook) -> PageElement {
        var element = PageElement(id: id, kind: .shape, frame: frame, text: nil, fontSize: nil, colorHex: nil, attachment: nil)
        element.shape = style
        return element
    }

    /// Ordnet Elemente in Zeichenreihenfolge: Formen unten, die neuere über der älteren, darüber Textfelder und Bilder wie bisher.
    ///
    /// - Parameter elements: Elemente.
    /// - Returns: dieselben Elemente.
    static func layered(_ elements: [PageElement]) -> [PageElement] {
        let shapes = elements.filter { $0.kind == .shape }
        guard !shapes.isEmpty else {
            return elements
        }
        let ordered = shapes.sorted { first, second in
            let one = first.shape?.createdAt ?? .distantPast, two = second.shape?.createdAt ?? .distantPast
            return one != two ? one < two : first.id.uuidString < second.id.uuidString
        }
        return ordered + elements.filter { $0.kind != .shape }
    }
}

/// Schritt der Rückgängig-Folge: was an den Formen hinzukam und was wegfiel; eine geänderte Form steht in beidem.
///
/// Festgehalten wird nur der Unterschied: Formen, die ein anderes Gerät inzwischen eingefügt hat, bleiben beim Zurücknehmen stehen.
public struct ShapeStep: Equatable, Sendable {
    /// Formen im Stand davor.
    public let removed: [PageElement]
    /// Formen im Stand danach.
    public let added: [PageElement]

    /// Vergleicht zwei Stände.
    ///
    /// - Parameters:
    ///   - before: Elemente davor.
    ///   - after: Elemente danach.
    /// - Returns: `nil`, wenn sich an den Formen nichts geändert hat.
    public init?(from before: [PageElement], to after: [PageElement]) {
        let old = before.filter { $0.kind == .shape }, new = after.filter { $0.kind == .shape }
        removed = old.filter { !new.contains($0) }
        added = new.filter { !old.contains($0) }
        if removed.isEmpty, added.isEmpty {
            return nil
        }
    }

    /// Wendet den Schritt an.
    ///
    /// - Parameters:
    ///   - elements: jetzige Elemente.
    ///   - isUndo: `true` nimmt den Schritt zurück, `false` stellt ihn wieder her.
    /// - Returns: Elemente danach in Zeichenreihenfolge.
    public func applied(to elements: [PageElement], isUndo: Bool) -> [PageElement] {
        let gone = Set((isUndo ? added : removed).map(\.id)), back = isUndo ? removed : added
        let returning = Set(back.map(\.id))
        return PageElement.layered(elements.filter { !gone.contains($0.id) && !returning.contains($0.id) } + back)
    }
}

/// Griff einer Form: vier Ecken und vier Seitenmitten.
public enum ShapeHandle: CaseIterable, Equatable, Hashable, Sendable {
    /// Ecken und Seitenmitten im Uhrzeigersinn, oben links beginnend.
    case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left

    /// Lage am Rahmen als Anteil von Breite und Höhe.
    public var anchor: CGPoint {
        switch self {
        case .topLeft: CGPoint(x: 0, y: 0)
        case .top: CGPoint(x: 0.5, y: 0)
        case .topRight: CGPoint(x: 1, y: 0)
        case .right: CGPoint(x: 1, y: 0.5)
        case .bottomRight: CGPoint(x: 1, y: 1)
        case .bottom: CGPoint(x: 0.5, y: 1)
        case .bottomLeft: CGPoint(x: 0, y: 1)
        case .left: CGPoint(x: 0, y: 0.5)
        }
    }

    /// `true` für die Griffe an den Seitenmitten; sie ändern nur Breite oder Höhe.
    public var isMiddle: Bool {
        anchor.x == 0.5 || anchor.y == 0.5
    }

    /// Rahmen, der beim Ziehen am Griff entsteht; die gegenüberliegende Seite bleibt stehen.
    ///
    /// - Parameters:
    ///   - start: Rahmen beim Beginn.
    ///   - translation: Weg seit dem Beginn.
    ///   - minimum: kleinste Kantenlänge.
    ///   - limits: Bereich, in dem die Form bleibt.
    /// - Returns: neuer Rahmen.
    public func frame(from start: CGRect, translation: CGPoint, minimum: CGFloat, limits: CGRect) -> CGRect {
        var (minX, maxX, minY, maxY) = (start.minX, start.maxX, start.minY, start.maxY)
        if anchor.x == 0 {
            minX = min(max(minX + translation.x, limits.minX), maxX - minimum)
        } else if anchor.x == 1 {
            maxX = max(min(maxX + translation.x, limits.maxX), minX + minimum)
        }
        if anchor.y == 0 {
            minY = min(max(minY + translation.y, limits.minY), maxY - minimum)
        } else if anchor.y == 1 {
            maxY = max(min(maxY + translation.y, limits.maxY), minY + minimum)
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}

/// Datei einer Form.
struct ShapeFile: Codable, Equatable {
    /// Namen der Felder, die diese Version kennt.
    enum Field: String, CaseIterable {
        case formatVersion, id, outline, frame, fillHex, fillOpacity, lineHex, lineWidth, createdAt, modifiedAt

        /// Schlüssel des Felds.
        var key: AnyCodingKey {
            AnyCodingKey(rawValue)
        }
    }

    /// Form.
    var element: PageElement
    /// Zeitpunkt der letzten Änderung; bei Konflikten gewinnt der jüngere Stand.
    var modifiedAt: Date
    /// Felder der Datei, die diese Version nicht kennt.
    var unknownFields: [String: JSONValue] = [:]

    /// Legt den Inhalt an.
    ///
    /// - Parameters:
    ///   - element: Form.
    ///   - modifiedAt: Zeitpunkt der letzten Änderung.
    init(element: PageElement, modifiedAt: Date) {
        self.element = element
        self.modifiedAt = modifiedAt.wholeSeconds
    }

    /// Liest eine Form; unbekannte Felder werden aufbewahrt.
    ///
    /// - Parameter decoder: Dekodierer.
    /// - Throws: `DecodingError`, wenn Kennung, Umriss, Rahmen oder Zeitpunkte fehlen oder nicht passen; so auch bei einem
    ///   Umriss, den erst eine spätere Version kennt – die Datei bleibt dann unberührt.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: AnyCodingKey.self)
        let createdAt = try container.decode(Date.self, forKey: Field.createdAt.key)
        let style = ShapeLook(
            outline: try container.decode(ShapeLook.Outline.self, forKey: Field.outline.key),
            fillHex: try container.decodeIfPresent(String.self, forKey: Field.fillHex.key),
            fillOpacity: try container.decodeIfPresent(Double.self, forKey: Field.fillOpacity.key) ?? ShapeLook.opacities[0],
            lineHex: try container.decodeIfPresent(String.self, forKey: Field.lineHex.key),
            lineWidth: try container.decodeIfPresent(Double.self, forKey: Field.lineWidth.key) ?? ShapeLook.lineWidths[1], createdAt: createdAt
        )
        element = .shape(
            id: try container.decode(UUID.self, forKey: Field.id.key), frame: try container.decode(PageFrame.self, forKey: Field.frame.key), style: style
        )
        modifiedAt = try container.decodeIfPresent(Date.self, forKey: Field.modifiedAt.key) ?? createdAt
        let known = Set(Field.allCases.map(\.rawValue))
        for key in container.allKeys where !known.contains(key.stringValue) {
            unknownFields[key.stringValue] = try container.decode(JSONValue.self, forKey: key)
        }
    }

    /// Schreibt die Form samt der aufbewahrten unbekannten Felder.
    ///
    /// - Parameter encoder: Kodierer.
    /// - Throws: Fehler des Kodierers.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: AnyCodingKey.self)
        for (name, value) in unknownFields {
            try container.encode(value, forKey: AnyCodingKey(name))
        }
        guard let style = element.shape else {
            throw StorageError.invalid("shape")
        }
        try container.encode(StorageFormat.current, forKey: Field.formatVersion.key)
        try container.encode(element.id, forKey: Field.id.key)
        try container.encode(style.outline, forKey: Field.outline.key)
        try container.encode(element.frame, forKey: Field.frame.key)
        try container.encodeIfPresent(style.fillHex, forKey: Field.fillHex.key)
        try container.encode(style.fillOpacity, forKey: Field.fillOpacity.key)
        try container.encodeIfPresent(style.lineHex, forKey: Field.lineHex.key)
        try container.encode(style.lineWidth, forKey: Field.lineWidth.key)
        try container.encode(style.createdAt, forKey: Field.createdAt.key)
        try container.encode(modifiedAt, forKey: Field.modifiedAt.key)
    }

    /// Führt zwei Stände derselben Form zusammen.
    ///
    /// - Parameters:
    ///   - primary: Stand der eigentlichen Datei.
    ///   - other: Stand der Konfliktkopie.
    /// - Returns: der jüngere Stand; bei gleichem Zeitpunkt der der eigentlichen Datei.
    static func merged(_ primary: ShapeFile, _ other: ShapeFile) -> ShapeFile {
        other.modifiedAt > primary.modifiedAt ? other : primary
    }
}

extension StoragePaths {
    /// Ordner mit den Formen einer Seite oder Fläche (seit 0.6; ältere Versionen übergehen ihn).
    public static let shapesDirectory = "Formen"
}

extension LibraryStore {
    /// Ordner mit den Formen.
    ///
    /// - Parameter container: Ordner der Seite oder der Fläche.
    /// - Returns: Pfad.
    func shapesFolder(in container: URL) -> URL {
        container.appendingPathComponent(StoragePaths.shapesDirectory, isDirectory: true)
    }

    /// Datei einer Form.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - container: Ordner der Seite oder der Fläche.
    /// - Returns: Pfad.
    func shapeFile(_ id: UUID, in container: URL) -> URL {
        shapesFolder(in: container).appendingPathComponent(id.uuidString + ".json", isDirectory: false)
    }

    /// Liest die Formen einer Seite oder Fläche.
    ///
    /// - Parameter container: Ordner der Seite oder der Fläche.
    /// - Returns: lesbare Formen, die ältere zuerst.
    /// - Throws: `StorageError.notLoaded`, wenn eine Form noch nicht geladen ist.
    func loadShapes(in container: URL) throws -> [ShapeFile] {
        var result: [ShapeFile] = []
        for name in try files.entryNames(in: shapesFolder(in: container)) {
            guard name.hasSuffix(".json"), let id = UUID(uuidString: String(name.dropLast(5))),
                  let data = try loaded(shapeFile(id, in: container)),
                  let shape = try? StorageCoding.decode(ShapeFile.self, from: data, name: name), shape.element.id == id else {
                continue
            }
            result.append(shape)
        }
        let order = PageElement.layered(result.map(\.element)).map(\.id)
        return result.sorted { (order.firstIndex(of: $0.element.id) ?? 0) < (order.firstIndex(of: $1.element.id) ?? 0) }
    }

    /// Schreibt eine Form; Felder, die diese Version nicht kennt, bleiben in der Datei.
    ///
    /// - Parameters:
    ///   - element: Form.
    ///   - modifiedAt: Zeitpunkt der Änderung.
    ///   - container: Ordner der Seite oder der Fläche.
    /// - Throws: Fehler des Dateisystems.
    func saveShape(_ element: PageElement, modifiedAt: Date, in container: URL) throws {
        let url = shapeFile(element.id, in: container)
        var file = ShapeFile(element: element, modifiedAt: modifiedAt)
        if let data = try files.readIfPresent(url), let known = try? StorageCoding.decode(ShapeFile.self, from: data, name: url.lastPathComponent) {
            guard known.element != element else {
                return
            }
            file.unknownFields = known.unknownFields
        }
        try files.write(try StorageCoding.encode(file), to: url)
    }

    /// Entfernt eine Form.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - container: Ordner der Seite oder der Fläche.
    /// - Throws: Fehler des Dateisystems.
    func removeShape(_ id: UUID, in container: URL) throws {
        try files.remove(shapeFile(id, in: container))
    }

    /// Gibt den Formen einer kopierten Seite neue Kennungen; Konfliktkopien der Vorlage entfallen.
    ///
    /// - Parameter container: Ordner der kopierten Seite.
    /// - Throws: Fehler des Dateisystems.
    func renewShapeIDs(in container: URL) throws {
        let folder = shapesFolder(in: container)
        for name in try files.entryNames(in: folder) {
            let url = folder.appendingPathComponent(name)
            guard name.hasSuffix(".json"), let id = UUID(uuidString: String(name.dropLast(5))) else {
                try files.remove(url)
                continue
            }
            guard let data = try loaded(url), var file = try? StorageCoding.decode(ShapeFile.self, from: data, name: name), file.element.id == id,
                  let style = file.element.shape else {
                continue
            }
            file.element = .shape(frame: file.element.frame, style: style)
            try files.write(try StorageCoding.encode(file), to: shapeFile(file.element.id, in: container))
            try files.remove(url)
        }
    }
}

extension ConflictResolver {
    /// Löst die Konfliktkopien der Formen einer Seite oder Fläche auf: je Form gilt der jüngere Stand.
    ///
    /// - Parameters:
    ///   - container: Ordner der Seite oder der Fläche.
    ///   - report: Zähler, der fortgeschrieben wird.
    /// - Throws: Fehler des Dateisystems.
    func resolveShapes(in container: URL, _ report: inout Report) throws {
        let folder = store.shapesFolder(in: container)
        let ids = Set(try store.files.entryNames(in: folder).compactMap { UUID(uuidString: String($0.prefix(36))) })
        for id in ids.sorted(by: { $0.uuidString < $1.uuidString }) {
            try resolveDescription(ShapeFile.self, expected: id.uuidString + ".json", in: folder, &report, merge: ShapeFile.merged)
        }
    }
}
