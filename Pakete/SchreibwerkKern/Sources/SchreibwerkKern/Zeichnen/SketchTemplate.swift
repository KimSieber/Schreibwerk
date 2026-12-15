//
//  SketchTemplate.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.6)
//
//  Zweck: Vorlagen des Bereichs „Zeichnen lernen“ – einfache Symbole,
//  Figuren, Rahmen und Pfeile zum Nachzeichnen. Eine Vorlage ist eine
//  Folge von Strichen in fester Reihenfolge; jeder Strich ist eine
//  Grundform (Linienzug, Vieleck, Rechteck, Kreis/Oval/Bogen, weiche
//  Kurve) in einem quadratischen Zeichenfeld von 100 × 100 Einheiten,
//  mit einem kurzen Hinweis in beiden Sprachen.
//
//  Die Vorlagen liegen als Daten in den Ressourcen der App
//  (`vorlagen.json`):
//
//      {"formatVersion": 1,
//       "templates": [{
//          "id": "haus", "group": "objects",
//          "name": {"de": "Haus", "en": "House"},
//          "strokes": [
//            {"hint": {"de": "…", "en": "…"}, "kind": "rect", "frame": [22, 46, 56, 40]},
//            {"hint": {…}, "kind": "polygon", "points": [[14, 46], [50, 14], [86, 46]]},
//            {"hint": {…}, "kind": "line", "points": [[x, y], …]},
//            {"hint": {…}, "kind": "ellipse", "center": [50, 50], "radius": [30, 30], "from": 0, "sweep": 360},
//            {"hint": {…}, "kind": "curve", "points": [[x, y], …]}]}]}
//
//  Abgrenzung: Prüfen der Daten → SketchCheck; Umrechnung in Punktfolgen
//  für eine Größe → SketchGeometry; Übungsstand → SketchPractice.
//
//  Abhängigkeiten: Foundation, CoreGraphics.
//

import CoreGraphics
import Foundation

/// Text einer Vorlage in beiden Sprachen der App.
public struct SketchText: Codable, Equatable, Hashable, Sendable {
    /// Deutscher Text.
    public var de: String
    /// Englischer Text.
    public var en: String

    /// Legt einen Text in beiden Sprachen an.
    ///
    /// - Parameters:
    ///   - de: deutscher Text.
    ///   - en: englischer Text.
    public init(de: String, en: String) {
        self.de = de
        self.en = en
    }

    /// Text in einer Sprache.
    ///
    /// - Parameter languageCode: Sprachkürzel der Oberfläche, z. B. „de“ oder „en-GB“.
    /// - Returns: deutscher Text für Deutsch, sonst der englische.
    public func text(for languageCode: String?) -> String {
        (languageCode ?? "").lowercased().hasPrefix("de") ? de : en
    }

    /// `true`, wenn beide Sprachen einen Text haben.
    public var isComplete: Bool {
        !de.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !en.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// Gruppe von Vorlagen.
public enum SketchGroup: String, Codable, CaseIterable, Hashable, Sendable {
    /// Grundformen.
    case shapes
    /// Rahmen und Sprechblasen.
    case frames
    /// Pfeile und Verbinder.
    case arrows
    /// Figuren.
    case figures
    /// Gegenstände und Symbole.
    case objects
    /// Hervorhebungen.
    case highlights
}

/// Grundform eines Strichs im Zeichenfeld (0 … 100 in beiden Richtungen, y nach unten).
public enum SketchPath: Equatable, Sendable {
    /// Offener Linienzug durch die Punkte.
    case line(points: [CGPoint])
    /// Geschlossenes Vieleck durch die Punkte (Dreieck, Raute …).
    case polygon(points: [CGPoint])
    /// Rechteck, auf Wunsch mit runden Ecken.
    case rect(frame: CGRect, corner: Double)
    /// Kreis, Oval oder Bogen: Mittelpunkt, Halbmesser, Anfangswinkel und überstrichener Winkel in Grad
    /// (0° zeigt nach rechts, positive Winkel laufen im Uhrzeigersinn).
    case ellipse(center: CGPoint, radius: CGSize, from: Double, sweep: Double)
    /// Weiche Kurve durch die Punkte.
    case curve(points: [CGPoint])

    /// Name der Grundform in den Daten.
    public var kind: String {
        switch self {
        case .line: return "line"
        case .polygon: return "polygon"
        case .rect: return "rect"
        case .ellipse: return "ellipse"
        case .curve: return "curve"
        }
    }
}

/// Ein Strich einer Vorlage: Grundform und Hinweis zum Schritt.
public struct SketchStroke: Codable, Equatable, Sendable {
    /// Felder eines Strichs in den Daten.
    enum Field: String, CodingKey {
        case hint, kind, points, frame, corner, center, radius, from, sweep
    }

    /// Kurzer Hinweis zum Schritt.
    public var hint: SketchText
    /// Grundform.
    public var path: SketchPath

    /// Legt einen Strich an.
    ///
    /// - Parameters:
    ///   - hint: Hinweis zum Schritt.
    ///   - path: Grundform.
    public init(hint: SketchText, path: SketchPath) {
        self.hint = hint
        self.path = path
    }

    /// Liest Zahlenpaare als Punkte.
    ///
    /// - Parameters:
    ///   - container: Felder des Strichs.
    ///   - key: Feld mit den Paaren.
    /// - Returns: Punkte.
    /// - Throws: `DecodingError`, wenn ein Eintrag kein Paar aus zwei Zahlen ist.
    private static func points(in container: KeyedDecodingContainer<Field>, _ key: Field) throws -> [CGPoint] {
        try container.decode([[Double]].self, forKey: key).map { pair in
            guard pair.count == 2 else {
                throw DecodingError.dataCorruptedError(forKey: key, in: container, debugDescription: "Punkt braucht zwei Zahlen")
            }
            return CGPoint(x: pair[0], y: pair[1])
        }
    }

    /// Liest eine Liste fester Länge.
    ///
    /// - Parameters:
    ///   - container: Felder des Strichs.
    ///   - key: Feld mit den Zahlen.
    ///   - count: erwartete Anzahl.
    /// - Returns: Zahlen.
    /// - Throws: `DecodingError`, wenn die Anzahl nicht stimmt.
    private static func numbers(in container: KeyedDecodingContainer<Field>, _ key: Field, count: Int) throws -> [Double] {
        let values = try container.decode([Double].self, forKey: key)
        guard values.count == count else {
            throw DecodingError.dataCorruptedError(forKey: key, in: container, debugDescription: "erwartet: \(count) Zahlen")
        }
        return values
    }

    /// Liest einen Strich.
    ///
    /// - Parameter decoder: Dekodierer.
    /// - Throws: `DecodingError` bei unbekannter Grundform oder fehlenden Angaben.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: Field.self)
        hint = try container.decode(SketchText.self, forKey: .hint)
        let kind = try container.decode(String.self, forKey: .kind)
        switch kind {
        case "line":
            path = .line(points: try Self.points(in: container, .points))
        case "polygon":
            path = .polygon(points: try Self.points(in: container, .points))
        case "curve":
            path = .curve(points: try Self.points(in: container, .points))
        case "rect":
            let frame = try Self.numbers(in: container, .frame, count: 4)
            path = .rect(
                frame: CGRect(x: frame[0], y: frame[1], width: frame[2], height: frame[3]),
                corner: try container.decodeIfPresent(Double.self, forKey: .corner) ?? 0
            )
        case "ellipse":
            let center = try Self.numbers(in: container, .center, count: 2)
            let radius = try Self.numbers(in: container, .radius, count: 2)
            path = .ellipse(
                center: CGPoint(x: center[0], y: center[1]), radius: CGSize(width: radius[0], height: radius[1]),
                from: try container.decodeIfPresent(Double.self, forKey: .from) ?? 0,
                sweep: try container.decodeIfPresent(Double.self, forKey: .sweep) ?? 360
            )
        default:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: container, debugDescription: "unbekannte Grundform \(kind)")
        }
    }

    /// Schreibt einen Strich.
    ///
    /// - Parameter encoder: Kodierer.
    /// - Throws: Fehler des Kodierers.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: Field.self)
        try container.encode(hint, forKey: .hint)
        try container.encode(path.kind, forKey: .kind)
        switch path {
        case .line(let points), .polygon(let points), .curve(let points):
            try container.encode(points.map { [Double($0.x), Double($0.y)] }, forKey: .points)
        case .rect(let frame, let corner):
            try container.encode([Double(frame.minX), Double(frame.minY), Double(frame.width), Double(frame.height)], forKey: .frame)
            if corner != 0 {
                try container.encode(corner, forKey: .corner)
            }
        case .ellipse(let center, let radius, let from, let sweep):
            try container.encode([Double(center.x), Double(center.y)], forKey: .center)
            try container.encode([Double(radius.width), Double(radius.height)], forKey: .radius)
            try container.encode(from, forKey: .from)
            try container.encode(sweep, forKey: .sweep)
        }
    }
}

/// Eine Vorlage: Name, Gruppe und Striche in fester Reihenfolge.
public struct SketchTemplate: Codable, Equatable, Identifiable, Sendable {
    /// Kennung: Kleinbuchstaben a–z und Ziffern; zugleich der Dateiname des Übungsstands.
    public let id: String
    /// Gruppe.
    public var group: SketchGroup
    /// Name in beiden Sprachen.
    public var name: SketchText
    /// Striche in der Reihenfolge, in der sie gezeichnet werden.
    public var strokes: [SketchStroke]

    /// Legt eine Vorlage an.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - group: Gruppe.
    ///   - name: Name in beiden Sprachen.
    ///   - strokes: Striche in fester Reihenfolge.
    public init(id: String, group: SketchGroup, name: SketchText, strokes: [SketchStroke]) {
        self.id = id
        self.group = group
        self.name = name
        self.strokes = strokes
    }

    /// Prüft, ob ein Zeichen in einer Kennung stehen darf: Kleinbuchstaben a–z und Ziffern.
    ///
    /// Trennzeichen sind ausgeschlossen: An ihnen erkennt die Ablage die Konfliktkopien eines Cloud-Anbieters
    /// („kreis 2.json“, „kreis-konflikt.json“).
    ///
    /// - Parameter character: Zeichen.
    /// - Returns: `true` für ein zulässiges Zeichen.
    public static func isIDCharacter(_ character: Character) -> Bool {
        character.unicodeScalars.count == 1 && character.unicodeScalars.allSatisfy { scalar in
            (scalar.value >= 97 && scalar.value <= 122) || (scalar.value >= 48 && scalar.value <= 57)
        }
    }

    /// Prüft eine Kennung: nicht leer, höchstens 40 Zeichen, nur Kleinbuchstaben a–z und Ziffern.
    ///
    /// - Parameter id: Kennung.
    /// - Returns: `true`, wenn sie als Kennung und Dateiname taugt.
    public static func isValidID(_ id: String) -> Bool {
        !id.isEmpty && id.count <= 40 && id.allSatisfy(isIDCharacter)
    }
}

/// Alle Vorlagen der App.
public struct SketchCatalog: Equatable, Sendable {
    /// Aufbau der Datei mit den Vorlagen.
    private struct File: Codable {
        /// Version des Aufbaus.
        let formatVersion: Int
        /// Vorlagen in der Reihenfolge der Anzeige.
        let templates: [SketchTemplate]
    }

    /// Version des Aufbaus der Vorlagendatei, die diese App liest und schreibt.
    public static let formatVersion = 1

    /// Vorlagen in der Reihenfolge der Datei.
    public let templates: [SketchTemplate]

    /// Legt einen Katalog aus Vorlagen an.
    ///
    /// - Parameter templates: Vorlagen in der Reihenfolge der Anzeige.
    public init(templates: [SketchTemplate]) {
        self.templates = templates
    }

    /// Liest den Katalog aus den Daten der Vorlagendatei.
    ///
    /// - Parameter data: Inhalt von `vorlagen.json`.
    /// - Throws: `StorageError.unreadable`, wenn die Daten nicht zum Aufbau passen; `StorageError.newerFormat` bei einer neueren Version.
    public init(data: Data) throws {
        let file = try StorageCoding.decode(File.self, from: data, name: "vorlagen.json")
        guard file.formatVersion <= Self.formatVersion else {
            throw StorageError.newerFormat(file.formatVersion)
        }
        templates = file.templates
    }

    /// Schreibt den Katalog im Aufbau der Vorlagendatei.
    ///
    /// - Returns: JSON-Daten.
    /// - Throws: Fehler des Kodierers.
    public func encoded() throws -> Data {
        try StorageCoding.encode(File(formatVersion: Self.formatVersion, templates: templates))
    }

    /// Vorlagen einer Gruppe.
    ///
    /// - Parameter group: Gruppe.
    /// - Returns: Vorlagen in der Reihenfolge der Datei.
    public func templates(in group: SketchGroup) -> [SketchTemplate] {
        templates.filter { $0.group == group }
    }

    /// Vorlage mit einer Kennung.
    ///
    /// - Parameter id: Kennung.
    /// - Returns: Vorlage oder `nil`.
    public func template(_ id: String) -> SketchTemplate? {
        templates.first { $0.id == id }
    }

    /// Sucht Vorlagen nach ihrem Namen.
    ///
    /// Verarbeitung: Alle Suchwörter müssen im Namen vorkommen – im Namen der
    /// Sprache der Oberfläche oder im anderen; verglichen wird wie in der Suche
    /// der Bibliothek ohne Groß-/Kleinschreibung und Akzente.
    ///
    /// - Parameter query: Suchtext; leer liefert alle Vorlagen.
    /// - Returns: passende Vorlagen in der Reihenfolge der Datei.
    public func search(_ query: String) -> [SketchTemplate] {
        let terms = NoteSearch.terms(query)
        guard !terms.isEmpty else {
            return templates
        }
        return templates.filter { template in
            let name = NoteSearch.normalize(template.name.de + " " + template.name.en)
            return terms.allSatisfy { name.contains($0) }
        }
    }
}

/// Beanstandung an den Daten der Vorlagen.
public enum SketchIssue: Equatable, Hashable, Sendable {
    /// Kennung fehlt oder enthält unzulässige Zeichen. Wert: Kennung.
    case invalidID(String)
    /// Kennung kommt mehrfach vor. Wert: Kennung.
    case duplicateID(String)
    /// Der Name fehlt in einer Sprache. Wert: Kennung.
    case missingName(String)
    /// Die Vorlage hat keinen Strich. Wert: Kennung.
    case noStrokes(String)
    /// Der Hinweis eines Strichs fehlt in einer Sprache. Werte: Kennung, Nummer des Strichs (ab 1).
    case missingHint(String, Int)
    /// Ein Strich hat keine Ausdehnung oder unbrauchbare Zahlen. Werte: Kennung, Nummer des Strichs.
    case degenerate(String, Int)
    /// Ein Strich ragt über die Grenzen des Zeichenfelds. Werte: Kennung, Nummer des Strichs.
    case outOfField(String, Int)
    /// Eine Gruppe hat zu wenige Vorlagen. Werte: Gruppe, Anzahl.
    case tooFewInGroup(SketchGroup, Int)
    /// Es gibt insgesamt zu wenige Vorlagen. Wert: Anzahl.
    case tooFew(Int)
}

/// Prüfung der Vorlagen: vollständig, in den Grenzen des Zeichenfelds, beide Sprachen.
public enum SketchCheck {
    /// Seitenlänge des Zeichenfelds.
    public static let field = 100.0
    /// Rand des Zeichenfelds, den kein Strich berühren darf – Platz für die Strichstärke.
    public static let margin = 4.0
    /// Kleinste Zahl von Vorlagen insgesamt.
    public static let minimumTotal = 60
    /// Kleinste Zahl von Vorlagen je Gruppe.
    public static let minimumPerGroup = 8
    /// Kleinste Länge eines Strichs in Einheiten des Zeichenfelds.
    public static let minimumLength = 2.0

    /// Prüft eine einzelne Vorlage.
    ///
    /// - Parameter template: Vorlage.
    /// - Returns: Beanstandungen in der Reihenfolge der Striche; leer, wenn alles stimmt.
    public static func issues(of template: SketchTemplate) -> [SketchIssue] {
        var issues: [SketchIssue] = []
        if !SketchTemplate.isValidID(template.id) {
            issues.append(.invalidID(template.id))
        }
        if !template.name.isComplete {
            issues.append(.missingName(template.id))
        }
        if template.strokes.isEmpty {
            issues.append(.noStrokes(template.id))
        }
        let allowed = CGRect(x: margin, y: margin, width: field - 2 * margin, height: field - 2 * margin)
        for (index, stroke) in template.strokes.enumerated() {
            let number = index + 1
            if !stroke.hint.isComplete {
                issues.append(.missingHint(template.id, number))
            }
            let points = SketchGeometry.points(of: stroke.path, step: 1)
            guard points.count >= 2, points.allSatisfy({ $0.x.isFinite && $0.y.isFinite }),
                  SketchGeometry.length(of: points) >= minimumLength else {
                issues.append(.degenerate(template.id, number))
                continue
            }
            // Ein Hauch Spielraum für Rundungen der Winkelrechnung.
            if !points.allSatisfy({ allowed.insetBy(dx: -0.001, dy: -0.001).contains($0) }) {
                issues.append(.outOfField(template.id, number))
            }
        }
        return issues
    }

    /// Prüft alle Vorlagen: jede für sich, eindeutige Kennungen und den geforderten Umfang.
    ///
    /// - Parameter catalog: Katalog.
    /// - Returns: Beanstandungen; leer, wenn alles stimmt.
    public static func issues(of catalog: SketchCatalog) -> [SketchIssue] {
        var issues: [SketchIssue] = []
        var seen: Set<String> = []
        for template in catalog.templates {
            if !seen.insert(template.id).inserted {
                issues.append(.duplicateID(template.id))
            }
            issues += Self.issues(of: template)
        }
        for group in SketchGroup.allCases {
            let count = catalog.templates(in: group).count
            if count < minimumPerGroup {
                issues.append(.tooFewInGroup(group, count))
            }
        }
        if catalog.templates.count < minimumTotal {
            issues.append(.tooFew(catalog.templates.count))
        }
        return issues
    }
}
