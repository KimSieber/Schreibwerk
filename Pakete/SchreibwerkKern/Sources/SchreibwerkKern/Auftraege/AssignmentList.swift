//
//  AssignmentList.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//
//  Zweck: Listen der Aufträge einer Notiz als Abfrage – Art (Aufträge
//  oder Delegationen), Filter (offen, erledigt, alle), Sortierung nach
//  Datum und Seitenreihenfolge, Delegationen wahlweise nach Empfänger
//  gruppiert. Die Ansicht zeigt nur an, was die Abfrage liefert; eine
//  spätere Wochenansicht kann dieselben Einträge anders gruppieren.
//
//  Abhängigkeiten: Foundation, Assignment, NoteSearch (Vergleich ohne
//  Groß-/Kleinschreibung und Akzente).
//

import Foundation

/// Auftrag mit der Seite, auf der er steht.
public struct AssignmentEntry: Equatable, Identifiable, Sendable {
    /// Auftrag.
    public var assignment: Assignment
    /// Kennung der Seite.
    public let pageID: UUID
    /// Seitenzahl in der Notiz, ab 1.
    public let pageNumber: Int

    /// Legt den Eintrag an.
    ///
    /// - Parameters:
    ///   - assignment: Auftrag.
    ///   - pageID: Kennung der Seite.
    ///   - pageNumber: Seitenzahl in der Notiz, ab 1.
    public init(assignment: Assignment, pageID: UUID, pageNumber: Int) {
        self.assignment = assignment
        self.pageID = pageID
        self.pageNumber = pageNumber
    }

    /// Kennung aus Seite und Auftrag; eindeutig, auch wenn eine ältere App eine Seite samt Aufträgen kopiert hat.
    public var id: String {
        pageID.uuidString + "/" + assignment.id.uuidString
    }
}

/// Welche Aufträge eine Liste zeigt.
public enum AssignmentFilter: String, CaseIterable, Sendable {
    /// Nur offene.
    case open
    /// Nur erledigte.
    case done
    /// Alle.
    case all
}

/// Wie eine Liste gruppiert ist.
public enum AssignmentGrouping: String, CaseIterable, Sendable {
    /// Eine Liste, nur nach Datum sortiert.
    case none
    /// Je Empfänger ein Abschnitt.
    case recipient
}

/// Abfrage einer Liste.
public struct AssignmentQuery: Equatable, Sendable {
    /// Eigene Aufträge oder Delegationen.
    public var kind: AssignmentKind
    /// Offen, erledigt oder alle.
    public var filter: AssignmentFilter
    /// Gruppierung; wirkt nur bei Delegationen.
    public var grouping: AssignmentGrouping

    /// Legt die Abfrage an.
    ///
    /// - Parameters:
    ///   - kind: eigene Aufträge oder Delegationen.
    ///   - filter: offen (Vorgabe), erledigt oder alle.
    ///   - grouping: Gruppierung der Delegationen.
    public init(kind: AssignmentKind, filter: AssignmentFilter = .open, grouping: AssignmentGrouping = .none) {
        self.kind = kind
        self.filter = filter
        self.grouping = grouping
    }
}

/// Abschnitt einer Liste.
public struct AssignmentSection: Equatable, Identifiable, Sendable {
    /// Empfänger, nach dem gruppiert wurde; `nil` in der ungruppierten Liste und für Delegationen ohne Empfänger.
    public let recipient: String?
    /// Einträge in ihrer Reihenfolge.
    public let entries: [AssignmentEntry]

    /// Legt den Abschnitt an.
    ///
    /// - Parameters:
    ///   - recipient: Empfänger oder `nil`.
    ///   - entries: Einträge.
    public init(recipient: String?, entries: [AssignmentEntry]) {
        self.recipient = recipient
        self.entries = entries
    }

    /// Kennung des Abschnitts: der vereinheitlichte Empfänger.
    public var id: String {
        recipient.map { AssignmentList.recipientKey($0) } ?? ""
    }
}

/// Listen der Aufträge einer Notiz.
public enum AssignmentList {
    /// Vereinheitlicht einen Empfänger für Vergleich und Gruppierung.
    ///
    /// - Parameter recipient: Empfänger, wie er eingegeben wurde.
    /// - Returns: ohne Leerraum an den Rändern, ohne Groß-/Kleinschreibung und Akzente.
    public static func recipientKey(_ recipient: String) -> String {
        NoteSearch.normalize(recipient.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Prüft, ob ein Auftrag zum Filter gehört.
    ///
    /// - Parameters:
    ///   - assignment: Auftrag.
    ///   - filter: Filter.
    /// - Returns: `true`, wenn die Liste den Auftrag zeigt.
    public static func matches(_ assignment: Assignment, _ filter: AssignmentFilter) -> Bool {
        switch filter {
        case .open: return !assignment.isDone
        case .done: return assignment.isDone
        case .all: return true
        }
    }

    /// Sortiert Einträge: nach Datum aufsteigend, Aufträge ohne Datum danach; innerhalb gleicher Daten in Seitenreihenfolge und von oben nach unten.
    ///
    /// - Parameter entries: Einträge.
    /// - Returns: sortierte Einträge.
    public static func ordered(_ entries: [AssignmentEntry]) -> [AssignmentEntry] {
        entries.sorted { first, second in
            switch (first.assignment.dueDay, second.assignment.dueDay) {
            case let (a?, b?) where a != b: return a < b
            case (_?, nil): return true
            case (nil, _?): return false
            default: break
            }
            if first.pageNumber != second.pageNumber {
                return first.pageNumber < second.pageNumber
            }
            if first.assignment.y != second.assignment.y {
                return first.assignment.y < second.assignment.y
            }
            if first.assignment.createdAt != second.assignment.createdAt {
                return first.assignment.createdAt < second.assignment.createdAt
            }
            return first.id < second.id
        }
    }

    /// Baut die Abschnitte einer Liste.
    ///
    /// Verarbeitung: Es bleiben die Einträge der gefragten Art, die zum
    /// Filter gehören. Delegationen mit Gruppierung nach Empfänger bilden
    /// je Empfänger einen Abschnitt (alphabetisch, ohne Empfänger zuletzt;
    /// die Schreibweise stammt vom ersten Eintrag des Abschnitts). Sonst
    /// entsteht ein einziger Abschnitt. Leere Listen haben keinen Abschnitt.
    ///
    /// - Parameters:
    ///   - entries: alle Aufträge der Notiz.
    ///   - query: Abfrage.
    /// - Returns: Abschnitte in Anzeigereihenfolge.
    public static func sections(_ entries: [AssignmentEntry], query: AssignmentQuery) -> [AssignmentSection] {
        let shown = ordered(entries.filter { $0.assignment.kind == query.kind && matches($0.assignment, query.filter) })
        guard !shown.isEmpty else {
            return []
        }
        guard query.kind == .delegation, query.grouping == .recipient else {
            return [AssignmentSection(recipient: nil, entries: shown)]
        }
        var keys: [String] = []
        var groups: [String: [AssignmentEntry]] = [:]
        for entry in shown {
            let key = recipientKey(entry.assignment.recipient)
            if groups[key] == nil {
                keys.append(key)
            }
            groups[key, default: []].append(entry)
        }
        return keys.sorted { first, second in
            if first.isEmpty != second.isEmpty {
                return second.isEmpty
            }
            return first < second
        }
        .map { key in
            let members = groups[key] ?? []
            let name = members.first?.assignment.recipient.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return AssignmentSection(recipient: key.isEmpty ? nil : name, entries: members)
        }
    }

    /// Anzahl der Einträge einer Art, die zum Filter gehören.
    ///
    /// - Parameters:
    ///   - entries: alle Aufträge der Notiz.
    ///   - kind: Art.
    ///   - filter: Filter.
    /// - Returns: Anzahl.
    public static func count(_ entries: [AssignmentEntry], kind: AssignmentKind, filter: AssignmentFilter) -> Int {
        entries.filter { $0.assignment.kind == kind && matches($0.assignment, filter) }.count
    }

    /// Vorschläge für den Empfänger einer Delegation.
    ///
    /// - Parameters:
    ///   - known: bekannte Empfänger.
    ///   - input: bisherige Eingabe.
    ///   - limit: größte Anzahl der Vorschläge.
    /// - Returns: bekannte Empfänger, die die Eingabe enthalten (Anfang zuerst), ohne die Eingabe selbst; bei leerer Eingabe alle.
    public static func suggestions(from known: [String], for input: String, limit: Int = 6) -> [String] {
        let key = recipientKey(input)
        let candidates = known.filter { recipientKey($0) != key }
        guard !key.isEmpty else {
            return Array(candidates.prefix(limit))
        }
        let starting = candidates.filter { recipientKey($0).hasPrefix(key) }
        let containing = candidates.filter { !recipientKey($0).hasPrefix(key) && recipientKey($0).contains(key) }
        return Array((starting + containing).prefix(limit))
    }
}
