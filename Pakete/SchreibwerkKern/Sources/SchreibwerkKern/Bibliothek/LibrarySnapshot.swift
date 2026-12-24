//
//  LibrarySnapshot.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.4: Bereich „Whiteboards“)
//  Geändert: 15.12.2026 (v0.2.5: Bereich „Mindmaps“)
//  Geändert: 15.12.2026 (v0.2.6: Bereich „Zeichnen lernen“)
//
//  Zweck: Stand der Bibliothek im Speicher und die Regeln, nach denen die
//  Oberfläche ihn zeigt: Bereiche (alle, Notizbücher, lose Notizen,
//  Whiteboards, ein Ordner, Papierkorb), Sortierung, Zähler und Vorschläge für freie Titel.
//
//  Abhängigkeiten: Foundation, Modell.
//

import Foundation

/// Bereich der Bibliothek.
public enum LibrarySection: Hashable, Sendable {
    /// Alle Notizen außerhalb des Papierkorbs.
    case all
    /// Nur Notizbücher.
    case notebooks
    /// Nur lose Notizen.
    case looseNotes
    /// Nur Whiteboards.
    case whiteboards
    /// Nur Mindmaps.
    case mindmaps
    /// PDF-Dateien (seit 0.6).
    case pdfs
    /// Notizen eines Ordners.
    case folder(UUID)
    /// Papierkorb.
    case trash
    /// Zeichnen lernen: Vorlagen zum Nachzeichnen; der Bereich enthält keine Notizen.
    case sketching
}

/// Sortierung der Notizen.
public enum NoteSortOrder: String, CaseIterable, Identifiable, Sendable {
    /// Zuletzt geändert zuerst.
    case modifiedNewest
    /// Zuletzt angelegt zuerst.
    case createdNewest
    /// Nach Titel.
    case title

    /// Kennung für Listen.
    public var id: String { rawValue }
}

/// Stand der Bibliothek im Speicher.
public struct LibrarySnapshot: Equatable, Sendable {
    /// Alle Notizen, auch die im Papierkorb.
    public var notes: [NoteMetadata]
    /// Alle Ordner.
    public var folders: [LibraryFolder]

    /// Legt einen Stand an.
    ///
    /// - Parameters:
    ///   - notes: Notizen.
    ///   - folders: Ordner.
    public init(notes: [NoteMetadata] = [], folders: [LibraryFolder] = []) {
        self.notes = notes
        self.folders = folders
    }

    /// Prüft, ob eine Notiz in einen Bereich gehört.
    ///
    /// - Parameters:
    ///   - note: Notiz.
    ///   - section: Bereich.
    /// - Returns: `true`, wenn die Notiz im Bereich erscheint.
    public static func contains(_ note: NoteMetadata, in section: LibrarySection) -> Bool {
        switch section {
        case .trash:
            return note.isTrashed
        case .all:
            return !note.isTrashed
        case .notebooks:
            return !note.isTrashed && note.kind == .notebook
        case .looseNotes:
            return !note.isTrashed && note.kind == .looseNote
        case .whiteboards:
            return !note.isTrashed && note.kind == .whiteboard
        case .mindmaps:
            return !note.isTrashed && note.kind == .mindmap
        case .pdfs:
            return !note.isTrashed && note.kind == .pdf
        case .folder(let id):
            return !note.isTrashed && note.folderID == id
        case .sketching:
            return false
        }
    }

    /// Notizen eines Bereichs in der gewünschten Reihenfolge.
    ///
    /// - Parameters:
    ///   - section: Bereich.
    ///   - order: Sortierung. Im Papierkorb gilt bei `modifiedNewest` der
    ///     Zeitpunkt des Löschens.
    /// - Returns: sortierte Notizen des Bereichs.
    public func notes(in section: LibrarySection, sortedBy order: NoteSortOrder = .modifiedNewest) -> [NoteMetadata] {
        let selected = notes.filter { Self.contains($0, in: section) }
        switch order {
        case .modifiedNewest:
            return selected.sorted { ($0.modifiedAt, $0.id.uuidString) > ($1.modifiedAt, $1.id.uuidString) }
        case .createdNewest:
            return selected.sorted { ($0.createdAt, $0.id.uuidString) > ($1.createdAt, $1.id.uuidString) }
        case .title:
            return selected.sorted { first, second in
                let comparison = first.title.localizedStandardCompare(second.title)
                return comparison == .orderedSame
                    ? first.id.uuidString < second.id.uuidString
                    : comparison == .orderedAscending
            }
        }
    }

    /// Anzahl der Notizen eines Bereichs.
    ///
    /// - Parameter section: Bereich.
    /// - Returns: Anzahl.
    public func count(in section: LibrarySection) -> Int {
        notes.reduce(0) { $0 + (Self.contains($1, in: section) ? 1 : 0) }
    }

    /// Ordner nach Namen sortiert.
    public var sortedFolders: [LibraryFolder] {
        folders.sorted { first, second in
            let comparison = first.name.localizedStandardCompare(second.name)
            return comparison == .orderedSame
                ? first.id.uuidString < second.id.uuidString
                : comparison == .orderedAscending
        }
    }

    /// Sucht eine Notiz.
    ///
    /// - Parameter id: Kennung der Notiz.
    /// - Returns: Notiz oder `nil`.
    public func note(_ id: UUID) -> NoteMetadata? {
        notes.first { $0.id == id }
    }

    /// Sucht einen Ordner.
    ///
    /// - Parameter id: Kennung des Ordners.
    /// - Returns: Ordner oder `nil`.
    public func folder(_ id: UUID?) -> LibraryFolder? {
        guard let id else {
            return nil
        }
        return folders.first { $0.id == id }
    }

    /// Übernimmt eine neue oder geänderte Notiz in den Stand.
    ///
    /// - Parameter note: Notiz.
    public mutating func upsert(_ note: NoteMetadata) {
        if let index = notes.firstIndex(where: { $0.id == note.id }) {
            notes[index] = note
        } else {
            notes.append(note)
        }
    }

    /// Übernimmt einen neuen oder geänderten Ordner in den Stand.
    ///
    /// - Parameter folder: Ordner.
    public mutating func upsert(_ folder: LibraryFolder) {
        if let index = folders.firstIndex(where: { $0.id == folder.id }) {
            folders[index] = folder
        } else {
            folders.append(folder)
        }
    }

    /// Entfernt eine Notiz aus dem Stand.
    ///
    /// - Parameter id: Kennung der Notiz.
    public mutating func removeNote(_ id: UUID) {
        notes.removeAll { $0.id == id }
    }

    /// Entfernt einen Ordner aus dem Stand; seine Notizen stehen danach ohne Ordner da.
    ///
    /// - Parameter id: Kennung des Ordners.
    public mutating func removeFolder(_ id: UUID) {
        folders.removeAll { $0.id == id }
        for index in notes.indices where notes[index].folderID == id {
            notes[index].folderID = nil
        }
    }

    /// Schlägt einen Titel vor, den noch keine Notiz außerhalb des Papierkorbs trägt.
    ///
    /// - Parameter base: Grundtitel, z. B. „Notizbuch“.
    /// - Returns: `base` oder `base` mit der kleinsten freien Nummer ab 2.
    public func uniqueTitle(base: String) -> String {
        Self.unique(base: base, taken: notes.filter { !$0.isTrashed }.map(\.title))
    }

    /// Schlägt einen Ordnernamen vor, den noch kein Ordner trägt.
    ///
    /// - Parameter base: Grundname, z. B. „Ordner“.
    /// - Returns: `base` oder `base` mit der kleinsten freien Nummer ab 2.
    public func uniqueFolderName(base: String) -> String {
        Self.unique(base: base, taken: folders.map(\.name))
    }

    /// Kleinste freie Variante eines Namens.
    ///
    /// - Parameters:
    ///   - base: Grundname.
    ///   - taken: vergebene Namen (Groß-/Kleinschreibung egal).
    /// - Returns: `base`, „base 2“, „base 3“ …
    static func unique(base: String, taken: [String]) -> String {
        let used = Set(taken.map { $0.lowercased() })
        guard used.contains(base.lowercased()) else {
            return base
        }
        var number = 2
        while used.contains("\(base) \(number)".lowercased()) {
            number += 1
        }
        return "\(base) \(number)"
    }
}
