//
//  SketchPractice.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.6)
//  Geändert: 17.12.2026 (v0.3.2: Leseweg mit „noch nicht geladen“)
//
//  Zweck: Übungsstand einer Vorlage des Bereichs „Zeichnen lernen“ –
//  wann sie als geübt markiert wurde. Liegt als eine Datei je Vorlage in
//  der Ablage und gilt damit auf allen Geräten:
//
//      <Ablage>/Zeichnen/<Kennung der Vorlage>.json
//
//  Festgehalten sind die Zeitpunkte der Markierungen, nicht nur ihre
//  Zahl: So lassen sich die Stände zweier Geräte ohne Verlust
//  zusammenführen (Vereinigung der Zeitpunkte). „Zurücksetzen“ merkt
//  seinen Zeitpunkt; ältere Markierungen zählen danach nicht mehr – auch
//  nicht, wenn sie von einem anderen Gerät nachkommen.
//
//  Übungszeichnungen werden nicht aufbewahrt. Felder, die diese Version
//  nicht kennt, bleiben beim Schreiben erhalten.
//
//  Abgrenzung: Vorlagen selbst → SketchTemplate (Ressourcen der App).
//
//  Abhängigkeiten: Foundation, JSONValue, StorageFormat, StoragePaths,
//  LibraryStore.
//

import Foundation

/// Übungsstand einer Vorlage.
public struct SketchPractice: Codable, Equatable, Sendable {
    /// Namen der Felder, die diese Version kennt.
    enum Field: String, CaseIterable {
        case formatVersion, templateID, sessions, clearedAt

        /// Schlüssel des Felds.
        var key: AnyCodingKey {
            AnyCodingKey(rawValue)
        }
    }

    /// Version des Dateiformats, in der die Datei geschrieben wurde.
    public var formatVersion: Int
    /// Kennung der Vorlage; zugleich der Dateiname.
    public let templateID: String
    /// Zeitpunkte, zu denen die Vorlage als geübt markiert wurde: aufsteigend, auf ganze Sekunden, jeder nur einmal.
    public private(set) var sessions: [Date]
    /// Zeitpunkt des letzten Zurücksetzens; Markierungen bis zu diesem Zeitpunkt zählen nicht.
    public private(set) var clearedAt: Date?
    /// Felder der Datei, die diese Version nicht kennt.
    public var unknownFields: [String: JSONValue]

    /// Legt einen Übungsstand an.
    ///
    /// - Parameters:
    ///   - templateID: Kennung der Vorlage.
    ///   - sessions: Zeitpunkte der Markierungen.
    ///   - clearedAt: Zeitpunkt des letzten Zurücksetzens oder `nil`.
    public init(templateID: String, sessions: [Date] = [], clearedAt: Date? = nil) {
        self.formatVersion = StorageFormat.current
        self.templateID = templateID
        self.clearedAt = clearedAt?.wholeSeconds
        self.sessions = Self.ordered(sessions, after: clearedAt?.wholeSeconds)
        self.unknownFields = [:]
    }

    /// Ordnet Zeitpunkte: auf ganze Sekunden, ohne Doppelte, aufsteigend, nur nach dem Zurücksetzen.
    ///
    /// - Parameters:
    ///   - dates: Zeitpunkte.
    ///   - cleared: Zeitpunkt des Zurücksetzens oder `nil`.
    /// - Returns: geordnete Zeitpunkte.
    private static func ordered(_ dates: [Date], after cleared: Date?) -> [Date] {
        Set(dates.map(\.wholeSeconds)).filter { date in cleared.map { date > $0 } ?? true }.sorted()
    }

    /// Liest einen Übungsstand; unbekannte Felder werden aufbewahrt.
    ///
    /// - Parameter decoder: Dekodierer.
    /// - Throws: `DecodingError`, wenn die Kennung der Vorlage fehlt.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: AnyCodingKey.self)
        formatVersion = try container.decodeIfPresent(Int.self, forKey: Field.formatVersion.key) ?? 1
        templateID = try container.decode(String.self, forKey: Field.templateID.key)
        let cleared = try container.decodeIfPresent(Date.self, forKey: Field.clearedAt.key)?.wholeSeconds
        clearedAt = cleared
        sessions = Self.ordered(try container.decodeIfPresent([Date].self, forKey: Field.sessions.key) ?? [], after: cleared)
        let known = Set(Field.allCases.map(\.rawValue))
        var unknown: [String: JSONValue] = [:]
        for key in container.allKeys where !known.contains(key.stringValue) {
            unknown[key.stringValue] = try container.decode(JSONValue.self, forKey: key)
        }
        unknownFields = unknown
    }

    /// Schreibt den Übungsstand samt der aufbewahrten unbekannten Felder.
    ///
    /// - Parameter encoder: Kodierer.
    /// - Throws: Fehler des Kodierers.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: AnyCodingKey.self)
        let known = Set(Field.allCases.map(\.rawValue))
        for (name, value) in unknownFields where !known.contains(name) {
            try container.encode(value, forKey: AnyCodingKey(name))
        }
        try container.encode(formatVersion, forKey: Field.formatVersion.key)
        try container.encode(templateID, forKey: Field.templateID.key)
        try container.encode(sessions, forKey: Field.sessions.key)
        try container.encodeIfPresent(clearedAt, forKey: Field.clearedAt.key)
    }

    /// Wie oft die Vorlage als geübt markiert wurde.
    public var count: Int {
        sessions.count
    }

    /// `true`, wenn die Vorlage mindestens einmal als geübt markiert wurde.
    public var isPracticed: Bool {
        !sessions.isEmpty
    }

    /// Zeitpunkt der letzten Markierung.
    public var lastPracticedAt: Date? {
        sessions.last
    }

    /// Markiert die Vorlage als geübt.
    ///
    /// - Parameter date: Zeitpunkt der Markierung.
    /// - Returns: `true`, wenn die Markierung hinzukam; `false`, wenn es zu dieser Sekunde schon eine gibt oder sie nicht nach dem Zurücksetzen liegt.
    @discardableResult
    public mutating func mark(at date: Date) -> Bool {
        let before = sessions
        sessions = Self.ordered(sessions + [date], after: clearedAt)
        return sessions != before
    }

    /// Setzt den Übungsstand zurück: Alle bisherigen Markierungen zählen nicht mehr.
    ///
    /// - Parameter date: Zeitpunkt des Zurücksetzens.
    public mutating func clear(at date: Date) {
        let moment = max(date.wholeSeconds, sessions.last ?? .distantPast, clearedAt ?? .distantPast)
        clearedAt = moment
        sessions = []
    }

    /// Führt zwei Stände derselben Vorlage zusammen.
    ///
    /// Verarbeitung: Es gilt das spätere Zurücksetzen; die Markierungen beider
    /// Stände, die danach liegen, werden vereinigt. Nichts geht verloren, was
    /// auf einem der Geräte nach dem Zurücksetzen markiert wurde.
    ///
    /// - Parameters:
    ///   - primary: Stand der eigentlichen Datei.
    ///   - other: Stand der Konfliktkopie.
    /// - Returns: zusammengeführter Stand unter der Kennung der eigentlichen Datei.
    public static func merged(_ primary: SketchPractice, _ other: SketchPractice) -> SketchPractice {
        let cleared = [primary.clearedAt, other.clearedAt].compactMap { $0 }.max()
        var result = SketchPractice(templateID: primary.templateID, sessions: primary.sessions + other.sessions, clearedAt: cleared)
        result.formatVersion = max(primary.formatVersion, other.formatVersion)
        result.unknownFields = other.unknownFields.merging(primary.unknownFields) { _, own in own }
        return result
    }
}

public extension StoragePaths {
    /// Ordner mit den Übungsständen des Bereichs „Zeichnen lernen“ (seit 0.3 – ältere Versionen übergehen ihn).
    static let practiceDirectory = "Zeichnen"
    /// Endung der Datei eines Übungsstands.
    static let practiceSuffix = ".json"

    /// Ordner mit den Übungsständen.
    var practice: URL {
        root.appendingPathComponent(Self.practiceDirectory, isDirectory: true)
    }

    /// Datei des Übungsstands einer Vorlage.
    ///
    /// - Parameter templateID: Kennung der Vorlage.
    /// - Returns: Pfad der Datei.
    func practice(_ templateID: String) -> URL {
        practice.appendingPathComponent(templateID + Self.practiceSuffix)
    }
}

public extension LibraryStore {
    /// Liest die Übungsstände aller Vorlagen.
    ///
    /// - Returns: Übungsstand je Kennung der Vorlage; Dateien, die sich nicht lesen lassen, und Konfliktkopien bleiben außen vor.
    /// - Throws: `StorageError.notLoaded`, wenn der Ordner oder ein Stand noch nicht geladen ist; sonst Fehler des Dateisystems.
    func loadPractice() throws -> [String: SketchPractice] {
        var result: [String: SketchPractice] = [:]
        for name in try files.entryNames(in: paths.practice) where name.hasSuffix(StoragePaths.practiceSuffix) {
            let id = String(name.dropLast(StoragePaths.practiceSuffix.count))
            guard SketchTemplate.isValidID(id), let practice = try storedPractice(id) else {
                continue
            }
            result[id] = practice
        }
        return result
    }

    /// Liest den Übungsstand einer Vorlage.
    ///
    /// - Parameter templateID: Kennung der Vorlage.
    /// - Returns: abgelegter Stand; ein leerer, wenn es keinen gibt oder die Datei sich nicht lesen lässt.
    func loadPractice(_ templateID: String) -> SketchPractice {
        ((try? storedPractice(templateID)) ?? nil) ?? SketchPractice(templateID: templateID)
    }

    /// Liest den abgelegten Übungsstand einer Vorlage.
    ///
    /// - Parameter templateID: Kennung der Vorlage.
    /// - Returns: abgelegter Stand; `nil`, wenn es keinen gibt oder die Datei beschädigt ist.
    /// - Throws: `StorageError.notLoaded`, wenn der Stand noch nicht geladen ist.
    func storedPractice(_ templateID: String) throws -> SketchPractice? {
        let data: Data?
        do {
            data = try files.readIfPresent(paths.practice(templateID))
        } catch where StorageError.isNotLoaded(error) {
            throw error
        } catch {
            return nil
        }
        let stored = data.flatMap { try? StorageCoding.decode(SketchPractice.self, from: $0, name: templateID) }
        return stored?.templateID == templateID ? stored : nil
    }

    /// Ändert den Übungsstand einer Vorlage und schreibt ihn.
    ///
    /// - Parameters:
    ///   - templateID: Kennung der Vorlage.
    ///   - change: Änderung am abgelegten Stand.
    /// - Returns: geschriebener Stand.
    /// - Throws: `StorageError.invalid` bei einer Kennung, die nicht als Dateiname taugt; Fehler des Dateisystems.
    private func updatePractice(_ templateID: String, _ change: (inout SketchPractice) -> Void) throws -> SketchPractice {
        guard SketchTemplate.isValidID(templateID) else {
            throw StorageError.invalid(templateID)
        }
        var practice = try storedPractice(templateID) ?? SketchPractice(templateID: templateID)
        change(&practice)
        try files.write(try StorageCoding.encode(practice), to: paths.practice(templateID))
        return practice
    }

    /// Markiert eine Vorlage als geübt.
    ///
    /// - Parameters:
    ///   - templateID: Kennung der Vorlage.
    ///   - now: Zeitpunkt der Markierung.
    /// - Returns: neuer Übungsstand.
    /// - Throws: `StorageError.invalid` bei unzulässiger Kennung; Fehler des Dateisystems.
    @discardableResult
    func markPracticed(_ templateID: String, now: Date) throws -> SketchPractice {
        try updatePractice(templateID) { $0.mark(at: now) }
    }

    /// Setzt den Übungsstand einer Vorlage zurück.
    ///
    /// - Parameters:
    ///   - templateID: Kennung der Vorlage.
    ///   - now: Zeitpunkt des Zurücksetzens.
    /// - Returns: neuer Übungsstand.
    /// - Throws: `StorageError.invalid` bei unzulässiger Kennung; Fehler des Dateisystems.
    @discardableResult
    func clearPractice(_ templateID: String, now: Date) throws -> SketchPractice {
        try updatePractice(templateID) { $0.clear(at: now) }
    }
}
