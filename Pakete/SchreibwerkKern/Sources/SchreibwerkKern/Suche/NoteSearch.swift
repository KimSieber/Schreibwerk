//
//  NoteSearch.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Volltextsuche über Notizen – Titel, erkannte Handschrift, Text
//  aus PDF-Seiten und Textfelder. Die Suche unterscheidet weder Groß- und
//  Kleinschreibung noch Akzente; mehrere Suchwörter müssen alle in der
//  Notiz vorkommen (auch auf verschiedenen Seiten). Als Fundstelle dient
//  die erste Seite, die das erste Suchwort enthält.
//
//  Abgrenzung: Das Erkennen der Handschrift geschieht in der App; der
//  Kern liest nur die abgelegten Texte (`LibraryStore.searchTexts`).
//
//  Abhängigkeiten: Foundation, Modell, LibraryStore.
//

import Foundation

/// Durchsuchbarer Text einer Seite.
public struct PageText: Equatable, Sendable {
    /// Kennung der Seite.
    public let pageID: UUID
    /// Erkannte Handschrift, PDF-Text und Textfelder der Seite.
    public let text: String

    /// Legt den Text einer Seite an.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite.
    ///   - text: durchsuchbarer Text.
    public init(pageID: UUID, text: String) {
        self.pageID = pageID
        self.text = text
    }
}

/// Fundstelle in einer Notiz.
public struct SearchHit: Equatable, Sendable {
    /// Kennung der Notiz.
    public let noteID: UUID
    /// Seite mit der Fundstelle; `nil`, wenn nur der Titel passt.
    public let pageID: UUID?
    /// Nummer der Seite (ab 1); `nil`, wenn nur der Titel passt.
    public let pageNumber: Int?
    /// Textausschnitt um die Fundstelle; leer, wenn nur der Titel passt.
    public let snippet: String

    /// Legt eine Fundstelle an.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Seite mit der Fundstelle oder `nil`.
    ///   - pageNumber: Nummer der Seite ab 1 oder `nil`.
    ///   - snippet: Textausschnitt.
    public init(noteID: UUID, pageID: UUID?, pageNumber: Int?, snippet: String) {
        self.noteID = noteID
        self.pageID = pageID
        self.pageNumber = pageNumber
        self.snippet = snippet
    }
}

/// Volltextsuche über Notizen.
public enum NoteSearch {
    /// Zeichen, die der Ausschnitt vor und nach der Fundstelle zeigt.
    public static let snippetRadius = 28

    /// Vereinheitlicht Text für den Vergleich: ohne Groß-/Kleinschreibung und ohne Akzente.
    ///
    /// - Parameter text: Text.
    /// - Returns: vereinheitlichter Text.
    public static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }

    /// Zerlegt eine Suchanfrage in vereinheitlichte Suchwörter.
    ///
    /// - Parameter query: Suchanfrage.
    /// - Returns: Suchwörter ohne Leerraum; leer bei leerer Anfrage.
    public static func terms(_ query: String) -> [String] {
        normalize(query).split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    /// Textausschnitt um das erste Vorkommen eines Suchworts.
    ///
    /// - Parameters:
    ///   - text: Text der Seite.
    ///   - term: vereinheitlichtes Suchwort.
    /// - Returns: Ausschnitt in einer Zeile, mit Auslassungszeichen an gekürzten Rändern;
    ///   `nil`, wenn das Suchwort nicht vorkommt.
    public static func snippet(of text: String, around term: String) -> String? {
        let flat = text.split(whereSeparator: { $0.isNewline }).joined(separator: " ")
        guard let range = flat.range(of: term, options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]) else {
            return nil
        }
        let start = flat.index(range.lowerBound, offsetBy: -snippetRadius, limitedBy: flat.startIndex) ?? flat.startIndex
        let end = flat.index(range.upperBound, offsetBy: snippetRadius, limitedBy: flat.endIndex) ?? flat.endIndex
        let core = flat[start..<end].trimmingCharacters(in: .whitespaces)
        return (start > flat.startIndex ? "… " : "") + core + (end < flat.endIndex ? " …" : "")
    }

    /// Sucht eine Notiz, deren Titel und Seitentexte alle Suchwörter enthalten.
    ///
    /// - Parameters:
    ///   - queryTerms: vereinheitlichte Suchwörter (siehe `terms`).
    ///   - note: Notiz.
    ///   - pages: durchsuchbare Texte ihrer Seiten in Seitenreihenfolge.
    /// - Returns: Fundstelle oder `nil`, wenn nicht alle Suchwörter vorkommen oder keine angegeben sind.
    public static func hit(for queryTerms: [String], in note: NoteMetadata, pages: [PageText]) -> SearchHit? {
        guard !queryTerms.isEmpty else {
            return nil
        }
        let title = normalize(note.title)
        let texts = pages.map { normalize($0.text) }
        for term in queryTerms {
            guard title.contains(term) || texts.contains(where: { $0.contains(term) }) else {
                return nil
            }
        }
        for term in queryTerms {
            for (index, page) in pages.enumerated() {
                if let snippet = snippet(of: page.text, around: term) {
                    return SearchHit(noteID: note.id, pageID: page.pageID, pageNumber: index + 1, snippet: snippet)
                }
            }
        }
        return SearchHit(noteID: note.id, pageID: nil, pageNumber: nil, snippet: "")
    }
}

public extension LibraryStore {
    /// Durchsuchbare Texte der vorhandenen Seiten einer Notiz.
    ///
    /// Verarbeitung: Je Seite werden der abgelegte erkannte Text, der
    /// Text der Textfelder und die Texte der Aufträge (Notiz, Empfänger,
    /// Erledigungsvermerk) verbunden. Seiten, die sich nicht lesen lassen,
    /// tragen einen leeren Text bei.
    ///
    /// - Parameter note: Notiz.
    /// - Returns: Texte in Seitenreihenfolge.
    func searchTexts(of note: NoteMetadata) -> [PageText] {
        existingPageIDs(of: note).map { pageID in
            let recognized = (try? loadRecognizedText(noteID: note.id, pageID: pageID)) ?? nil
            let typed = (try? loadPage(noteID: note.id, pageID: pageID))?.typedText ?? ""
            let assigned = loadAssignments(noteID: note.id, pageID: pageID).map(\.searchText)
            let parts = ([recognized ?? "", typed] + assigned).filter { !$0.isEmpty }
            return PageText(pageID: pageID, text: parts.joined(separator: "\n"))
        }
    }

    /// Seiten einer Notiz, deren Text noch nicht oder noch ohne die Lage der Wörter erkannt wurde.
    ///
    /// Seiten aus älteren Ablagen tragen nur den Text; sie werden nacherkannt,
    /// damit Fundstellen hervorgehoben werden können.
    ///
    /// - Parameter note: Notiz.
    /// - Returns: Kennungen der Seiten, denen `text.txt` oder `rahmen.json` fehlt, in Seitenreihenfolge.
    func pagesNeedingRecognition(of note: NoteMetadata) -> [UUID] {
        existingPageIDs(of: note).filter { pageID in
            !files.exists(paths.pageItem(StoragePaths.textFile, note.id, pageID))
                || !files.exists(paths.pageItem(StoragePaths.layoutFile, note.id, pageID))
        }
    }
}
