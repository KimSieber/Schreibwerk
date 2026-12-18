//
//  OwnTemplates.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.6)
//
//  Zweck: Eigene Vorlagen für „Zeichnen lernen“ aus einem Ordner, den der
//  Nutzer wählt (SW-35). Jeder Unterordner ist eine Rubrik, jedes Bild
//  darin eine Vorlage; Bilder direkt im Ordner bilden eine Rubrik mit dem
//  Namen des Ordners. Tiefere Ebenen werden nicht gelesen.
//
//  - `OwnTemplate`, `OwnCategory`, `OwnTemplateCatalog`: was gefunden wurde.
//  - `OwnTemplateReader`: liest den Ordner über den Leseweg der Ablage
//    (`FileAccess`): Ordner werden vor dem Auflisten aufgefrischt; was noch
//    nicht geladen ist, führt zu `StorageError.notLoaded` und damit zu
//    „Wird geladen …“ – nie zu einer leeren Liste.
//
//  Abgrenzung: Aus dem Ordner wird nur gelesen. Der Übungsstand liegt in
//  der Ablage unter `Zeichnen/` (`SketchPractice`), die Kennung entsteht
//  aus Rubrik und Dateiname. Das Lesezeichen des Ordners und die
//  Vorschaubilder gehören der App.
//
//  Abhängigkeiten: Foundation, FileAccess, NoteSearch, SketchTemplate.
//

import Foundation

/// Eine eigene Vorlage: ein Bild in einem Ordner des Nutzers.
public struct OwnTemplate: Equatable, Hashable, Identifiable, Sendable {
    /// Kennung für den Übungsstand, gebildet aus Rubrik und Dateiname.
    public let id: String
    /// Name der Vorlage: der Dateiname ohne Endung.
    public let title: String
    /// Name der Rubrik.
    public let category: String
    /// Pfad des Bilds unterhalb des gewählten Ordners, z. B. `Tiere/Katze.png`.
    public let relativePath: String
    /// Stand der Bilddatei; ändert er sich, gilt das Vorschaubild nicht mehr.
    public let stamp: FileStamp?

    /// Legt eine Vorlage an.
    ///
    /// - Parameters:
    ///   - id: Kennung für den Übungsstand.
    ///   - title: Name der Vorlage.
    ///   - category: Name der Rubrik.
    ///   - relativePath: Pfad des Bilds unterhalb des gewählten Ordners.
    ///   - stamp: Stand der Bilddatei.
    public init(id: String, title: String, category: String, relativePath: String, stamp: FileStamp? = nil) {
        self.id = id
        self.title = title
        self.category = category
        self.relativePath = relativePath
        self.stamp = stamp
    }
}

/// Eine Rubrik eigener Vorlagen: ein Unterordner oder die Bilder direkt im gewählten Ordner.
public struct OwnCategory: Equatable, Hashable, Identifiable, Sendable {
    /// Name der Rubrik.
    public let name: String
    /// Vorlagen der Rubrik, nach Namen sortiert.
    public let templates: [OwnTemplate]

    /// Kennung für Listen: der Name.
    public var id: String { name }

    /// Legt eine Rubrik an.
    ///
    /// - Parameters:
    ///   - name: Name der Rubrik.
    ///   - templates: Vorlagen der Rubrik.
    public init(name: String, templates: [OwnTemplate]) {
        self.name = name
        self.templates = templates
    }
}

/// Alle eigenen Vorlagen eines Ordners.
public struct OwnTemplateCatalog: Equatable, Sendable {
    /// Rubriken, nach Namen sortiert; Rubriken ohne Bild fehlen.
    public let categories: [OwnCategory]

    /// Legt einen Katalog an.
    ///
    /// - Parameter categories: Rubriken.
    public init(categories: [OwnCategory] = []) {
        self.categories = categories
    }

    /// Alle Vorlagen in der Reihenfolge der Rubriken.
    public var templates: [OwnTemplate] {
        categories.flatMap(\.templates)
    }

    /// `true`, wenn der Ordner keine Vorlage enthält.
    public var isEmpty: Bool {
        categories.isEmpty
    }

    /// Sucht eine Vorlage.
    ///
    /// - Parameter id: Kennung.
    /// - Returns: Vorlage oder `nil`.
    public func template(_ id: String) -> OwnTemplate? {
        templates.first { $0.id == id }
    }

    /// Sucht eine Rubrik.
    ///
    /// - Parameter name: Name der Rubrik.
    /// - Returns: Rubrik oder `nil`.
    public func category(_ name: String) -> OwnCategory? {
        categories.first { $0.name == name }
    }

    /// Vorlagen, deren Name oder Rubrik alle Suchwörter enthält – ohne Rücksicht auf Groß- und Kleinschreibung und Akzente.
    ///
    /// - Parameter query: Suchtext.
    /// - Returns: passende Vorlagen; bei leerem Suchtext alle.
    public func search(_ query: String) -> [OwnTemplate] {
        let terms = NoteSearch.terms(query)
        guard !terms.isEmpty else {
            return templates
        }
        return templates.filter { template in
            let text = NoteSearch.normalize(template.title + " " + template.category)
            return terms.allSatisfy { text.contains($0) }
        }
    }
}

/// Liest eigene Vorlagen aus einem Ordner.
public enum OwnTemplateReader {
    /// Endungen der Bilder, die als Vorlage gelten (klein geschrieben).
    public static let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "heic"]
    /// Vorsatz der Kennungen eigener Vorlagen.
    public static let idPrefix = "eigen"

    /// Prüft, ob ein Dateiname ein Bild benennt, das als Vorlage gilt.
    ///
    /// - Parameter fileName: Dateiname.
    /// - Returns: `true` für JPEG, PNG und HEIC; versteckte Dateien zählen nicht.
    public static func isImage(_ fileName: String) -> Bool {
        guard !fileName.hasPrefix("."), let dot = fileName.lastIndex(of: "."), dot != fileName.startIndex else {
            return false
        }
        return imageExtensions.contains(fileName[fileName.index(after: dot)...].lowercased())
    }

    /// Name einer Vorlage: der Dateiname ohne Endung.
    ///
    /// - Parameter fileName: Dateiname.
    /// - Returns: Name ohne Endung.
    public static func title(of fileName: String) -> String {
        guard let dot = fileName.lastIndex(of: "."), dot != fileName.startIndex else {
            return fileName
        }
        return String(fileName[..<dot])
    }

    /// Streuwert nach FNV-1a über die Bytes eines Texts.
    ///
    /// - Parameters:
    ///   - text: Text.
    ///   - seed: Anfangswert.
    /// - Returns: 64 Bit.
    static func hash(_ text: String, seed: UInt64) -> UInt64 {
        var value = seed
        for byte in text.utf8 {
            value ^= UInt64(byte)
            value = value &* 0x0000_0100_0000_01B3
        }
        return value
    }

    /// Kennung einer eigenen Vorlage aus Rubrik und Dateiname.
    ///
    /// Verarbeitung: Die Kennung muss als Dateiname des Übungsstands taugen
    /// (nur a–z und Ziffern, höchstens 40 Zeichen) und auf jedem Gerät
    /// gleich ausfallen. Rubrik und Name ohne Endung werden deshalb in
    /// einheitlicher Schreibweise (zusammengesetzte Zeichen) zu zwei
    /// Streuwerten verrechnet; Dateisysteme liefern Umlaute verschieden
    /// zerlegt. Dieselbe Vorlage in anderem Bildformat behält ihre Kennung.
    ///
    /// - Parameters:
    ///   - category: Name der Rubrik.
    ///   - fileName: Dateiname des Bilds.
    /// - Returns: Kennung, z. B. `eigen3f…` (37 Zeichen).
    public static func id(category: String, fileName: String) -> String {
        let key = category.precomposedStringWithCanonicalMapping + "/" + title(of: fileName).precomposedStringWithCanonicalMapping
        let first = hash(key, seed: 0xCBF2_9CE4_8422_2325)
        let second = hash(key, seed: 0x8422_2325_CBF2_9CE4)
        let hex = String(first, radix: 16) + String(second, radix: 16)
        return idPrefix + String(repeating: "0", count: max(32 - hex.count, 0)) + hex
    }

    /// Bilder eines Ordners als Vorlagen einer Rubrik.
    ///
    /// - Parameters:
    ///   - entries: Einträge des Ordners.
    ///   - category: Name der Rubrik.
    ///   - folder: Pfad des Ordners unterhalb des gewählten Ordners; leer für den Ordner selbst.
    /// - Returns: Vorlagen, nach Namen sortiert; von zwei Bildern mit gleichem Namen (verschiedene Formate) gilt das erste.
    static func templates(in entries: [FileEntry], category: String, folder: String) -> [OwnTemplate] {
        var seen: Set<String> = []
        var result: [OwnTemplate] = []
        for entry in entries.sorted(by: { $0.name.localizedStandardCompare($1.name) == .orderedAscending })
        where !entry.isDirectory && isImage(entry.name) {
            let id = id(category: category, fileName: entry.name)
            guard seen.insert(id).inserted else {
                continue
            }
            result.append(
                OwnTemplate(
                    id: id, title: title(of: entry.name), category: category,
                    relativePath: folder.isEmpty ? entry.name : folder + "/" + entry.name, stamp: entry.stamp
                )
            )
        }
        return result
    }

    /// Liest die Vorlagen eines Ordners.
    ///
    /// Verarbeitung: Der Ordner und jeder Unterordner werden über den
    /// Leseweg aufgelistet, also vorher aufgefrischt. Unterordner sind
    /// Rubriken; Bilder direkt im Ordner bilden eine Rubrik mit dem Namen
    /// des Ordners. Tiefere Ebenen und versteckte Einträge werden
    /// übergangen. Tragen zwei Rubriken denselben Namen, werden sie
    /// zusammengelegt.
    ///
    /// - Parameters:
    ///   - root: der gewählte Ordner.
    ///   - files: Dateizugriff mit dem Leseweg der Ablage.
    /// - Returns: Katalog; leer, wenn der Ordner keine Bilder enthält.
    /// - Throws: `StorageError.notFound`, wenn es den Ordner nicht gibt; `StorageError.notLoaded`, solange er oder ein Unterordner noch nicht geladen ist.
    public static func read(root: URL, files: FileAccess) throws -> OwnTemplateCatalog {
        guard let entries = try files.listing(of: root) else {
            throw StorageError.notFound(root.lastPathComponent)
        }
        var found: [String: [OwnTemplate]] = [:]
        let own = templates(in: entries, category: root.lastPathComponent, folder: "")
        if !own.isEmpty {
            found[root.lastPathComponent] = own
        }
        for entry in entries where entry.isDirectory && !entry.name.hasPrefix(".") {
            let inner = try files.listing(of: root.appendingPathComponent(entry.name, isDirectory: true)) ?? []
            let templates = templates(in: inner, category: entry.name, folder: entry.name)
            if !templates.isEmpty {
                let known = Set((found[entry.name] ?? []).map(\.id))
                found[entry.name, default: []].append(contentsOf: templates.filter { !known.contains($0.id) })
            }
        }
        let categories = found.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.map { name in
            OwnCategory(name: name, templates: found[name] ?? [])
        }
        return OwnTemplateCatalog(categories: categories)
    }

    /// Liest die Daten eines Vorlagenbilds über den Leseweg.
    ///
    /// - Parameters:
    ///   - template: Vorlage.
    ///   - root: der gewählte Ordner.
    ///   - files: Dateizugriff mit dem Leseweg der Ablage.
    /// - Returns: Bilddaten.
    /// - Throws: `StorageError.notFound`, wenn das Bild fehlt; `StorageError.notLoaded`, solange es noch nicht geladen ist.
    public static func imageData(of template: OwnTemplate, root: URL, files: FileAccess) throws -> Data {
        try files.read(root.appendingPathComponent(template.relativePath, isDirectory: false))
    }
}
