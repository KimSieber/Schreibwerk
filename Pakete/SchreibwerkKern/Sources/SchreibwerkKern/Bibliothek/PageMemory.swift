//
//  PageMemory.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.3)
//
//  Zweck: Regel dafür, welche Seite beim Öffnen einer Notiz erscheint.
//  Das Gerät merkt sich je Notiz die zuletzt gezeigte Seite – in seinen
//  eigenen Einstellungen, nicht in der Ablage.
//  - `RememberedPage`: der Merker – eine Seite mit Kennung und Position
//    oder die Auftragsliste des Notizbuchs – und seine Schreibweise.
//  - `PageMemory.start`: gemerkte Seite; gibt es sie nicht mehr, die
//    nächstgelegene; ohne Merker die letzte. Ein Ziel (Suchtreffer,
//    Eintrag der Auftragsliste) geht vor.
//  - `PageMemory.staleKeys`: Merker von Notizen, die es nicht mehr gibt.
//
//  Abgrenzung: Lesen und Schreiben der Einstellungen → App
//  (NoteEditorModel, LibraryModel).
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Merker der zuletzt gezeigten Seite einer Notiz.
public enum RememberedPage: Equatable, Sendable {
    /// Die erzeugte Auftragsliste vor der ersten Seite eines Notizbuchs.
    case list
    /// Eine Seite: ihre Kennung und ihre Position beim Merken (`nil` bei Merkern aus Version 0.2).
    case page(id: UUID, index: Int?)

    /// Schreibweise der Auftragsliste im Merker.
    static let listText = "liste"

    /// Liest einen Merker.
    ///
    /// - Parameter text: gespeicherter Text: „liste“, „<Kennung>|<Position>“ oder – aus Version 0.2 – nur die Kennung.
    public init?(text: String) {
        if text == Self.listText {
            self = .list
            return
        }
        let parts = text.split(separator: "|", maxSplits: 1).map(String.init)
        guard let first = parts.first, let id = UUID(uuidString: first) else {
            return nil
        }
        let index = parts.count > 1 ? Int(parts[1]).flatMap { $0 >= 0 ? $0 : nil } : nil
        self = .page(id: id, index: index)
    }

    /// Text, unter dem der Merker gespeichert wird.
    public var text: String {
        switch self {
        case .list:
            return Self.listText
        case .page(let id, let index):
            return index.map { "\(id.uuidString)|\($0)" } ?? id.uuidString
        }
    }
}

/// Was beim Öffnen einer Notiz zuerst erscheint.
public enum StartPage: Equatable, Sendable {
    /// Die Auftragsliste des Notizbuchs.
    case list
    /// Die Seite an dieser Position.
    case page(Int)
}

/// Regeln für die zuletzt gezeigte Seite.
public enum PageMemory {
    /// Anfang der Schlüssel in den Einstellungen des Geräts.
    public static let keyPrefix = "editor.lastPage."

    /// Schlüssel, unter dem der Merker einer Notiz liegt.
    ///
    /// - Parameter noteID: Kennung der Notiz.
    /// - Returns: Schlüssel in den Einstellungen des Geräts.
    public static func key(for noteID: UUID) -> String {
        keyPrefix + noteID.uuidString
    }

    /// Bestimmt, was beim Öffnen erscheint.
    ///
    /// Verarbeitung: Ein vorhandenes Ziel geht vor. Sonst gilt der Merker:
    /// die Auftragsliste, wenn die Notiz eine hat, sonst Seite 1; die gemerkte Seite nach
    /// ihrer Kennung; gibt es sie nicht mehr, die Seite, die jetzt an
    /// ihrer Position steht, höchstens die letzte. Ohne brauchbaren Merker
    /// erscheint die letzte Seite.
    ///
    /// - Parameters:
    ///   - remembered: Merker des Geräts oder `nil`.
    ///   - target: Seite, die der Aufruf verlangt (Suchtreffer, Eintrag der Auftragsliste), oder `nil`.
    ///   - pages: vorhandene Seiten in ihrer Reihenfolge.
    ///   - hasList: Die Notiz hat eine Auftragsliste vor der ersten Seite.
    /// - Returns: Auftragsliste oder Position einer Seite; `0`, wenn es keine Seiten gibt.
    public static func start(remembered: RememberedPage?, target: UUID?, pages: [UUID], hasList: Bool) -> StartPage {
        let last = max(pages.count - 1, 0)
        if let target, let index = pages.firstIndex(of: target) {
            return .page(index)
        }
        switch remembered {
        case .list:
            // Gibt es die Liste nicht mehr, weil der letzte Auftrag fort ist, erscheint die Seite dahinter (SW-53).
            return hasList ? .list : .page(0)
        case .page(let id, let index):
            if let found = pages.firstIndex(of: id) {
                return .page(found)
            }
            return .page(index.map { min($0, last) } ?? last)
        default:
            return .page(last)
        }
    }

    /// Merker von Notizen, die es nicht mehr gibt.
    ///
    /// - Parameters:
    ///   - keys: alle Schlüssel der Einstellungen des Geräts.
    ///   - existing: Kennungen aller Notizen der Ablage, auch derer im Papierkorb.
    /// - Returns: Schlüssel von Merkern, die zu keiner vorhandenen Notiz gehören, in der gegebenen Reihenfolge.
    public static func staleKeys(_ keys: [String], existing: Set<UUID>) -> [String] {
        keys.filter { key in
            guard key.hasPrefix(keyPrefix) else {
                return false
            }
            guard let id = UUID(uuidString: String(key.dropFirst(keyPrefix.count))) else {
                return true
            }
            return !existing.contains(id)
        }
    }
}
