//
//  Assignment.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//
//  Zweck: Auftrag auf einer Seite – eigener Auftrag oder Delegation
//  (Auftrag an andere) – mit Lage am Seitenrand, Datum, Notiz, Empfänger
//  und Erledigung. Liegt als eine Datei je Auftrag im Ordner der Seite:
//
//      Seiten/<Kennung>/Auftraege/<Kennung>.json
//
//  Felder, die diese Version nicht kennt, bleiben beim Lesen erhalten und werden unverändert
//  zurückgeschrieben.
//
//  Abgrenzung: Das Datum ist ein Kalendertag ohne Uhrzeit und Zeitzone
//  (`CalendarDay`), damit es auf jedem Gerät derselbe Tag bleibt.
//
//  Abhängigkeiten: Foundation, JSONValue, StorageFormat, WeekPlan.
//

import Foundation

/// Art eines Auftrags.
public enum AssignmentKind: String, Codable, CaseIterable, Sendable {
    /// Eigener Auftrag.
    case own
    /// Auftrag an andere.
    case delegation
}

/// Kalendertag ohne Uhrzeit und Zeitzone.
public struct CalendarDay: Codable, Comparable, Hashable, Sendable {
    /// Jahr.
    public let year: Int
    /// Monat (1–12).
    public let month: Int
    /// Tag im Monat (1–31).
    public let day: Int

    /// Legt einen Kalendertag an.
    ///
    /// - Parameters:
    ///   - year: Jahr.
    ///   - month: Monat (1–12).
    ///   - day: Tag im Monat (1–31).
    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Liest einen Kalendertag aus der Schreibweise `JJJJ-MM-TT`.
    ///
    /// - Parameter text: Text, z. B. `2026-12-24`.
    /// - Returns: `nil`, wenn der Text nicht diese Form hat oder Monat und Tag außerhalb liegen.
    public init?(_ text: String) {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              (1...12).contains(month), (1...31).contains(day) else {
            return nil
        }
        self.init(year: year, month: month, day: day)
    }

    /// Kalendertag eines Zeitpunkts.
    ///
    /// - Parameters:
    ///   - date: Zeitpunkt.
    ///   - calendar: Kalender mit der Zeitzone, in der der Tag gilt.
    public init(_ date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 1, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    /// Schreibweise `JJJJ-MM-TT`.
    public var text: String {
        let padded = { (value: Int, length: Int) -> String in
            let digits = String(value)
            return String(repeating: "0", count: max(length - digits.count, 0)) + digits
        }
        return padded(year, 4) + "-" + padded(month, 2) + "-" + padded(day, 2)
    }

    /// Mittag dieses Tags in einem Kalender.
    ///
    /// - Parameter calendar: Kalender mit der Zeitzone, in der der Tag gilt.
    /// - Returns: Zeitpunkt oder `nil`, wenn es den Tag im Kalender nicht gibt.
    public func date(in calendar: Calendar) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }

    /// Liest den Tag aus seiner Schreibweise.
    ///
    /// - Parameter decoder: Dekodierer.
    /// - Throws: `DecodingError.dataCorrupted`, wenn der Text kein Kalendertag ist.
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let day = CalendarDay(text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Kein Kalendertag: \(text)")
        }
        self = day
    }

    /// Schreibt den Tag als `JJJJ-MM-TT`.
    ///
    /// - Parameter encoder: Kodierer.
    /// - Throws: Fehler des Kodierers.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }

    /// Früherer Tag zuerst.
    ///
    /// - Parameters:
    ///   - lhs: erster Tag.
    ///   - rhs: zweiter Tag.
    /// - Returns: `true`, wenn der erste Tag vor dem zweiten liegt.
    public static func < (lhs: CalendarDay, rhs: CalendarDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

/// Auftrag auf einer Seite.
public struct Assignment: Codable, Equatable, Identifiable, Sendable {
    /// Namen der Felder, die diese Version kennt.
    enum Field: String, CaseIterable {
        case formatVersion, id, kind, y, createdAt, dueDay, note, recipient, completedAt, completionNote, modifiedAt, weekPlan

        /// Schlüssel des Felds.
        var key: AnyCodingKey {
            AnyCodingKey(rawValue)
        }
    }

    /// Version des Dateiformats, in der die Datei geschrieben wurde.
    public var formatVersion: Int
    /// Kennung; zugleich der Dateiname.
    public let id: UUID
    /// Eigener Auftrag oder Delegation.
    public var kind: AssignmentKind
    /// Höhe der Stelle, an der der Auftrag erfasst wurde, in Seitenkoordinaten.
    public var y: Double
    /// Zeitpunkt der Erfassung, auf ganze Sekunden – so genau schreibt ihn die Ablage.
    public var createdAt: Date {
        didSet { createdAt = createdAt.wholeSeconds }
    }
    /// Datum des Auftrags oder `nil`.
    public var dueDay: CalendarDay?
    /// Notiz zum Auftrag.
    public var note: String
    /// Empfänger einer Delegation.
    public var recipient: String
    /// Zeitpunkt der Erledigung, auf ganze Sekunden, oder `nil`, solange der Auftrag offen ist.
    public var completedAt: Date? {
        didSet { completedAt = completedAt?.wholeSeconds }
    }
    /// Erledigungsvermerk.
    public var completionNote: String
    /// Zeitpunkt der letzten Änderung, auf ganze Sekunden; bei Konflikten gewinnt der jüngere Stand.
    public var modifiedAt: Date {
        didSet { modifiedAt = modifiedAt.wholeSeconds }
    }
    /// Geplante Wochentage mit Priorität (seit 0.7); gezeigt nur bei eigenen Aufträgen.
    public var weekPlan = WeekPlan()
    /// Felder der Datei, die diese Version nicht kennt.
    public var unknownFields: [String: JSONValue]

    /// Legt einen Auftrag an.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - kind: eigener Auftrag oder Delegation.
    ///   - y: Höhe der Stelle in Seitenkoordinaten.
    ///   - createdAt: Zeitpunkt der Erfassung; gilt auch als letzte Änderung.
    ///   - dueDay: Datum oder `nil`.
    ///   - note: Notiz.
    ///   - recipient: Empfänger.
    public init(
        id: UUID = UUID(), kind: AssignmentKind, y: Double, createdAt: Date,
        dueDay: CalendarDay? = nil, note: String = "", recipient: String = ""
    ) {
        self.formatVersion = StorageFormat.current
        self.id = id
        self.kind = kind
        self.y = y
        self.createdAt = createdAt.wholeSeconds
        self.dueDay = dueDay
        self.note = note
        self.recipient = recipient
        self.completedAt = nil
        self.completionNote = ""
        self.modifiedAt = createdAt.wholeSeconds
        self.unknownFields = [:]
    }

    /// Liest einen Auftrag; unbekannte Felder werden aufbewahrt.
    ///
    /// - Parameter decoder: Dekodierer.
    /// - Throws: `DecodingError`, wenn Kennung, Art, Lage oder Zeitpunkte fehlen oder nicht passen.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: AnyCodingKey.self)
        formatVersion = try container.decodeIfPresent(Int.self, forKey: Field.formatVersion.key) ?? 1
        id = try container.decode(UUID.self, forKey: Field.id.key)
        kind = try container.decode(AssignmentKind.self, forKey: Field.kind.key)
        y = try container.decode(Double.self, forKey: Field.y.key)
        createdAt = try container.decode(Date.self, forKey: Field.createdAt.key)
        dueDay = try container.decodeIfPresent(CalendarDay.self, forKey: Field.dueDay.key)
        note = try container.decodeIfPresent(String.self, forKey: Field.note.key) ?? ""
        recipient = try container.decodeIfPresent(String.self, forKey: Field.recipient.key) ?? ""
        completedAt = try container.decodeIfPresent(Date.self, forKey: Field.completedAt.key)
        completionNote = try container.decodeIfPresent(String.self, forKey: Field.completionNote.key) ?? ""
        modifiedAt = try container.decodeIfPresent(Date.self, forKey: Field.modifiedAt.key) ?? createdAt
        weekPlan = try container.decodeIfPresent(WeekPlan.self, forKey: Field.weekPlan.key) ?? WeekPlan()
        unknownFields = try container.unknownFields(besides: Field.allCases.map(\.rawValue))
    }

    /// Schreibt den Auftrag samt der aufbewahrten unbekannten Felder.
    ///
    /// - Parameter encoder: Kodierer.
    /// - Throws: Fehler des Kodierers.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: AnyCodingKey.self)
        try container.encode(unknown: unknownFields, besides: Field.allCases.map(\.rawValue))
        try container.encode(formatVersion, forKey: Field.formatVersion.key)
        try container.encode(id, forKey: Field.id.key)
        try container.encode(kind, forKey: Field.kind.key)
        try container.encode(y, forKey: Field.y.key)
        try container.encode(createdAt, forKey: Field.createdAt.key)
        try container.encodeIfPresent(dueDay, forKey: Field.dueDay.key)
        try container.encode(note, forKey: Field.note.key)
        try container.encode(recipient, forKey: Field.recipient.key)
        try container.encodeIfPresent(completedAt, forKey: Field.completedAt.key)
        try container.encode(completionNote, forKey: Field.completionNote.key)
        try container.encode(modifiedAt, forKey: Field.modifiedAt.key)
        if !weekPlan.isEmpty {
            try container.encode(weekPlan, forKey: Field.weekPlan.key)
        }
    }

    /// `true`, wenn der Auftrag erledigt ist.
    public var isDone: Bool {
        completedAt != nil
    }

    /// Erledigungsvermerk, solange der Auftrag erledigt ist; sonst leer.
    public var shownCompletionNote: String {
        isDone ? completionNote.trimmingCharacters(in: .whitespacesAndNewlines) : ""
    }

    /// Texte, die die Suche findet: Notiz, Empfänger einer Delegation und Erledigungsvermerk.
    public var searchText: String {
        [note, kind == .delegation ? recipient : "", shownCompletionNote]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    /// Derselbe Auftrag unter einer anderen Kennung.
    ///
    /// - Parameters:
    ///   - id: neue Kennung.
    ///   - now: Zeitpunkt, der als letzte Änderung gilt; `nil` lässt ihn stehen.
    /// - Returns: Kopie mit der neuen Kennung.
    public func with(id: UUID, now: Date? = nil) -> Assignment {
        var copy = Assignment(id: id, kind: kind, y: y, createdAt: createdAt, dueDay: dueDay, note: note, recipient: recipient)
        copy.formatVersion = formatVersion
        copy.completedAt = completedAt
        copy.completionNote = completionNote
        copy.modifiedAt = now ?? modifiedAt
        copy.weekPlan = weekPlan
        copy.unknownFields = unknownFields
        return copy
    }

    /// Markiert den Auftrag als erledigt.
    ///
    /// - Parameters:
    ///   - note: Erledigungsvermerk (darf leer sein).
    ///   - now: aktueller Zeitpunkt.
    public mutating func complete(note: String, now: Date) {
        completedAt = completedAt ?? now
        completionNote = note
        modifiedAt = now
    }

    /// Öffnet einen erledigten Auftrag wieder; der Vermerk bleibt für ein erneutes Erledigen stehen.
    ///
    /// - Parameter now: aktueller Zeitpunkt.
    public mutating func reopen(now: Date) {
        completedAt = nil
        modifiedAt = now
    }
}

extension Date {
    /// Derselbe Zeitpunkt ohne Sekundenbruchteile – so, wie die Ablage Zeitpunkte schreibt.
    ///
    /// Alle Beschreibungen der Ablage führen ihre Zeitpunkte so, damit der Stand
    /// im Speicher dem gleicht, der nach dem Schreiben und Lesen entsteht. Sonst
    /// hält der Abgleich den eigenen, gerade geschriebenen Stand für den eines
    /// anderen Geräts (Befund vom Testabend, 18.12.2026).
    var wholeSeconds: Date {
        Date(timeIntervalSinceReferenceDate: timeIntervalSinceReferenceDate.rounded(.down))
    }
}
