//
//  WeekPlan.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-55)
//
//  Zweck: „Erledigen geplant“ – welchen Wochentagen ein Auftrag mit welcher
//  Priorität zugeordnet ist. Die Zuordnung ist unspezifisch: kein Datum,
//  keine Kalenderwoche, nichts verschiebt sich von selbst.
//
//  In der Datei des Auftrags steht sie als Feld `weekPlan`, ein Objekt
//  Wochentag → Priorität, z. B. `{"monday": 1, "thursday": 3}`; ohne
//  Eintrag fehlt das Feld. Angaben, die diese Version nicht kennt, bleiben
//  erhalten.
//
//  Abhängigkeiten: Foundation, JSONValue.
//

import Foundation

/// Wochentag, beginnend mit Montag.
public enum PlanWeekday: String, CaseIterable, Sendable {
    /// Montag bis Sonntag.
    case monday, tuesday, wednesday, thursday, friday, saturday, sunday

    /// Position der Spalte, Montag = 0.
    public var column: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }
}

/// Priorität eines Auftrags an einem Wochentag.
public enum PlanPriority: Int, CaseIterable, Sendable {
    /// Höchste, mittlere und niedrigste Priorität.
    case first = 1, second, third
}

/// Zuordnung eines Auftrags zu Wochentagen.
public struct WeekPlan: Codable, Equatable, Sendable {
    /// Priorität je Wochentag; ein Tag ohne Eintrag fehlt.
    private var priorities: [PlanWeekday: PlanPriority] = [:]
    /// Angaben, die diese Version nicht kennt.
    private var unknown: [String: JSONValue] = [:]

    /// Leere Zuordnung.
    public init() {}

    /// Priorität an einem Wochentag oder `nil`.
    ///
    /// - Parameter weekday: Wochentag.
    public subscript(weekday: PlanWeekday) -> PlanPriority? {
        get {
            priorities[weekday]
        }
        set {
            priorities[weekday] = newValue
            unknown[weekday.rawValue] = nil
        }
    }

    /// `true`, wenn nichts eingetragen und nichts Unbekanntes aufbewahrt ist; das Feld steht dann nicht in der Datei.
    public var isEmpty: Bool {
        priorities.isEmpty && unknown.isEmpty
    }

    /// Liest die Zuordnung; was kein bekannter Tag mit Priorität 1 bis 3 ist, wird aufbewahrt.
    ///
    /// - Parameter decoder: Dekodierer.
    /// - Throws: `DecodingError`, wenn an der Stelle kein Objekt steht.
    public init(from decoder: Decoder) throws {
        for (name, value) in try decoder.singleValueContainer().decode([String: JSONValue].self) {
            if let weekday = PlanWeekday(rawValue: name), case .integer(let number) = value,
               let priority = Int(exactly: number).flatMap(PlanPriority.init(rawValue:)) {
                priorities[weekday] = priority
            } else {
                unknown[name] = value
            }
        }
    }

    /// Schreibt die Zuordnung samt Aufbewahrtem.
    ///
    /// - Parameter encoder: Kodierer.
    /// - Throws: Fehler des Kodierers.
    public func encode(to encoder: Encoder) throws {
        var fields = unknown
        for (weekday, priority) in priorities {
            fields[weekday.rawValue] = .integer(Int64(priority.rawValue))
        }
        var container = encoder.singleValueContainer()
        try container.encode(fields)
    }
}
