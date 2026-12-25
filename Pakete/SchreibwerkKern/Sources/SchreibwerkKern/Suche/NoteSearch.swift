//
//  NoteSearch.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 17.12.2026 (v0.3.2: liest über den aufgefrischten Leseweg)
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
    /// Weitere Lesarten der Handschrift.
    public let readings: [RecognizedReading]

    /// Legt den Text einer Seite an.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite.
    ///   - text: durchsuchbarer Text.
    ///   - readings: weitere Lesarten der Handschrift.
    public init(pageID: UUID, text: String, readings: [RecognizedReading] = []) {
        self.pageID = pageID
        self.text = text
        self.readings = readings
    }

    /// Prüft, ob ein Suchwort in einer weiteren Lesart vorkommt.
    ///
    /// - Parameter term: vereinheitlichtes Suchwort.
    /// - Returns: `true`, wenn es vorkommt.
    func readingsContain(_ term: String) -> Bool {
        readings.contains { $0.contains(term) }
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
            guard title.contains(term) || texts.contains(where: { $0.contains(term) }) || pages.contains(where: { $0.readingsContain(term) }) else {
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
        // Nur eine weitere Lesart passt: Gezeigt wird die Stelle mit dem Wort, wie es im erkannten Text steht.
        for term in queryTerms where !title.contains(term) {
            for (index, page) in pages.enumerated() {
                if let reading = page.readings.first(where: { $0.contains(term) }) {
                    let excerpt = reading.word.isEmpty ? nil : pages.lazy.compactMap { snippet(of: $0.text, around: normalize(reading.word)) }.first
                    return SearchHit(noteID: note.id, pageID: page.pageID, pageNumber: index + 1, snippet: excerpt ?? reading.word)
                }
            }
        }
        return SearchHit(noteID: note.id, pageID: nil, pageNumber: nil, snippet: "")
    }
}

public extension LibraryStore {
    /// Liest die Beschreibung einer Seite für die Suche.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Beschreibung; `nil`, wenn sie sich nicht lesen lässt.
    /// - Throws: `StorageError.notLoaded`, wenn sie noch nicht geladen ist.
    internal func loadedPage(noteID: UUID, pageID: UUID) throws -> PageMetadata? {
        do {
            return try loadPage(noteID: noteID, pageID: pageID)
        } catch where StorageError.isNotLoaded(error) {
            throw error
        } catch {
            return nil
        }
    }

    /// Durchsuchbare Texte der vorhandenen Seiten einer Notiz.
    ///
    /// Verarbeitung: Je Seite werden der abgelegte erkannte Text, der
    /// Text der Textfelder und die Texte der Aufträge (Notiz, Empfänger,
    /// Erledigungsvermerk) verbunden. Seiten, die sich nicht lesen lassen,
    /// tragen einen leeren Text bei. Was noch nicht geladen ist, gilt dagegen
    /// nicht als leer (SW-78): Der Aufruf endet mit `StorageError.notLoaded`,
    /// und wer sucht, versucht es erneut.
    ///
    /// - Parameter note: Notiz.
    /// - Returns: Texte in Seitenreihenfolge.
    /// - Throws: `StorageError.notLoaded`, wenn Seiten, Texte, Aufträge oder Zettel noch nicht geladen sind.
    func searchTexts(of note: NoteMetadata) throws -> [PageText] {
        try existingPageIDs(of: note).map { pageID in
            let recognized = try loadedIfPresent(paths.pageItem(StoragePaths.textFile, note.id, pageID)).map { String(decoding: $0, as: UTF8.self) }
            let typed = try loadedPage(noteID: note.id, pageID: pageID)?.typedText ?? ""
            let assigned = try loadAssignments(noteID: note.id, pageID: pageID).map(\.searchText)
            let slips = try slipTexts(noteID: note.id, pageID: pageID)
            let parts = ([recognized ?? "", typed] + slips.map(\.text) + assigned).filter { !$0.isEmpty }
            return PageText(
                pageID: pageID, text: parts.joined(separator: "\n"),
                readings: searchReadings(.page(note: note.id, page: pageID), text: recognized) + slips.flatMap(\.readings)
            )
        }
    }

    /// Seiten einer Notiz, deren Text noch nicht oder noch ohne die Lage der Wörter erkannt wurde.
    ///
    /// Seiten aus älteren Ablagen tragen nur den Text; sie werden nacherkannt,
    /// damit Fundstellen hervorgehoben werden können.
    ///
    /// - Parameter note: Notiz.
    /// - Returns: Kennungen der Seiten, denen `text.txt` oder `rahmen.json` fehlt, in Seitenreihenfolge.
    /// - Throws: `StorageError.notLoaded`, wenn eine Seite noch nicht geladen ist – dann wird nicht nacherkannt.
    func pagesNeedingRecognition(of note: NoteMetadata) throws -> [UUID] {
        try existingPageIDs(of: note).filter { pageID in
            // Vorauswahl nach dem Stand am Gerät; nur für Seiten, denen dort etwas fehlt, wird der Ordner aufgefrischt.
            guard !files.exists(paths.pageItem(StoragePaths.textFile, note.id, pageID))
                || !files.exists(paths.pageItem(StoragePaths.layoutFile, note.id, pageID)) else {
                return false
            }
            let names = Set(try files.entryNames(in: paths.page(note.id, pageID)))
            return !names.contains(StoragePaths.textFile) || !names.contains(StoragePaths.layoutFile)
        }
    }
}

/// Zahl der Fundstellen auf einer Seite (Suche in der geöffneten Notiz).
public struct PageMatches: Equatable, Sendable {
    /// Kennung der Seite.
    public let pageID: UUID
    /// Zahl der Fundstellen auf der Seite.
    public var count: Int

    /// Legt die Angabe an.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite.
    ///   - count: Zahl der Fundstellen.
    public init(pageID: UUID, count: Int) {
        self.pageID = pageID
        self.count = count
    }
}

/// Weg von Fundstelle zu Fundstelle über die Seiten einer Notiz.
public enum SearchWalk {
    /// Eine Fundstelle: die Seite und die Position unter den Fundstellen dieser Seite.
    public struct Stop: Equatable, Sendable {
        /// Kennung der Seite.
        public let pageID: UUID
        /// Position unter den Fundstellen der Seite, ab 0.
        public let index: Int

        /// Legt die Fundstelle an.
        ///
        /// - Parameters:
        ///   - pageID: Kennung der Seite.
        ///   - index: Position unter den Fundstellen der Seite.
        public init(pageID: UUID, index: Int) {
            self.pageID = pageID
            self.index = index
        }
    }

    /// Zahl aller Fundstellen der Notiz.
    ///
    /// - Parameter matches: Fundstellen je Seite in Seitenreihenfolge.
    /// - Returns: Summe.
    public static func total(_ matches: [PageMatches]) -> Int {
        matches.reduce(0) { $0 + $1.count }
    }

    /// Laufende Nummer einer Fundstelle über alle Seiten.
    ///
    /// - Parameters:
    ///   - page: Kennung der Seite.
    ///   - index: Position unter den Fundstellen der Seite, ab 0.
    ///   - matches: Fundstellen je Seite in Seitenreihenfolge.
    /// - Returns: Nummer ab 1; `nil`, wenn die Seite fehlt oder diese Fundstelle nicht hat.
    public static func position(page: UUID, index: Int, in matches: [PageMatches]) -> Int? {
        guard let at = matches.firstIndex(where: { $0.pageID == page }), index >= 0, index < matches[at].count else {
            return nil
        }
        return total(Array(matches[..<at])) + index + 1
    }

    /// Nächste oder vorige Fundstelle; nach der letzten folgt die erste und umgekehrt.
    ///
    /// - Parameters:
    ///   - page: Kennung der gezeigten Seite.
    ///   - index: Position der aktuellen Fundstelle auf dieser Seite.
    ///   - offset: `1` = weiter, `-1` = zurück.
    ///   - matches: Fundstellen je Seite in Seitenreihenfolge.
    /// - Returns: Fundstelle, zu der gewechselt wird; `nil`, wenn es keine gibt.
    public static func step(from page: UUID, index: Int, by offset: Int, in matches: [PageMatches]) -> Stop? {
        guard total(matches) > 0 else {
            return nil
        }
        let forward = offset >= 0
        guard let at = matches.firstIndex(where: { $0.pageID == page }) else {
            return forward ? edge(of: matches, first: true) : edge(of: matches, first: false)
        }
        let moved = index + (forward ? 1 : -1)
        if matches[at].count > 0, moved >= 0, moved < matches[at].count {
            return Stop(pageID: page, index: moved)
        }
        for distance in 1...matches.count {
            let other = matches[((at + (forward ? distance : -distance)) % matches.count + matches.count) % matches.count]
            if other.count > 0 {
                return Stop(pageID: other.pageID, index: forward ? 0 : other.count - 1)
            }
        }
        return nil
    }

    /// Erste Fundstelle ab einer Seite: auf ihr, sonst auf der nächsten Seite mit Fundstellen, sonst von vorn.
    ///
    /// - Parameters:
    ///   - page: Kennung der gezeigten Seite.
    ///   - matches: Fundstellen je Seite in Seitenreihenfolge.
    /// - Returns: Fundstelle; `nil`, wenn es keine gibt.
    public static func first(from page: UUID, in matches: [PageMatches]) -> Stop? {
        let start = matches.firstIndex { $0.pageID == page } ?? 0
        let order = Array(matches[start...]) + Array(matches[..<start])
        return order.first { $0.count > 0 }.map { Stop(pageID: $0.pageID, index: 0) }
    }

    /// Erste oder letzte Fundstelle der Notiz.
    ///
    /// - Parameters:
    ///   - matches: Fundstellen je Seite in Seitenreihenfolge.
    ///   - first: `true` = erste, `false` = letzte.
    /// - Returns: Fundstelle; `nil`, wenn es keine gibt.
    static func edge(of matches: [PageMatches], first: Bool) -> Stop? {
        if first {
            return matches.first { $0.count > 0 }.map { Stop(pageID: $0.pageID, index: 0) }
        }
        return matches.last { $0.count > 0 }.map { Stop(pageID: $0.pageID, index: $0.count - 1) }
    }
}

public extension LibraryStore {
    /// Seiten einer Notiz, deren Wortlage fehlt oder nicht zur Handschrift der Seite gehört.
    ///
    /// Solche Seiten werden vor der Suche in der Notiz nacherkannt, damit ihre Fundstellen gezählt
    /// und gezeigt werden können.
    ///
    /// - Parameter note: Notiz.
    /// - Returns: Kennungen in Seitenreihenfolge.
    func pagesNeedingLayout(of note: NoteMetadata) -> [UUID] {
        ((try? existingPageIDs(of: note)) ?? []).filter { pageID in
            guard let layout = loadRecognizedLayout(noteID: note.id, pageID: pageID) else {
                return true
            }
            return !layout.matches(drawing: (try? loadDrawing(noteID: note.id, pageID: pageID)) ?? nil)
        }
    }

    /// Prüft, ob alle Suchwörter auf den Seiten einer Notiz vorkommen.
    ///
    /// - Parameters:
    ///   - queryTerms: vereinheitlichte Suchwörter.
    ///   - note: Notiz.
    /// - Returns: `true`, wenn jedes Suchwort in Handschrift, Textfeldern, PDF-Text oder Aufträgen einer Seite steht;
    ///   `false` auch ohne Suchwort.
    /// - Throws: `StorageError.notLoaded`, wenn etwas noch nicht geladen ist.
    func pagesContainAll(_ queryTerms: [String], in note: NoteMetadata) throws -> Bool {
        guard !queryTerms.isEmpty else {
            return false
        }
        let pages = try searchTexts(of: note)
        let texts = pages.map { NoteSearch.normalize($0.text) }
        return queryTerms.allSatisfy { term in texts.contains { $0.contains(term) } || pages.contains { $0.readingsContain(term) } }
    }

    /// Zählt die Fundstellen je Seite für die Suche in der geöffneten Notiz.
    ///
    /// Verarbeitung: Es gilt die Regel der Bibliothek – alle Suchwörter
    /// müssen in den Seiten der Notiz vorkommen (der Titel zählt hier
    /// nicht, er steht auf keiner Seite). Dann zählt je Seite jedes
    /// erkannte Wort (Handschrift, PDF-Text), das ein Suchwort enthält,
    /// jede Stelle in einem Textfeld und jedes Zeichen eines Auftrags,
    /// dessen Texte ein Suchwort enthalten. Die Wortlage zählt nur, wenn
    /// sie zur Handschrift der Seite gehört.
    ///
    /// - Parameters:
    ///   - queryTerms: vereinheitlichte Suchwörter (siehe `NoteSearch.terms`).
    ///   - note: Notiz.
    ///   - requiresAll: `false` zählt auch, wenn nicht alle Suchwörter auf den Seiten stehen – für eine
    ///     Notiz, die die Suche der Bibliothek schon als Treffer bestimmt hat (dort zählt auch der Titel).
    /// - Returns: Zahl der Fundstellen für jede vorhandene Seite, in Seitenreihenfolge.
    /// - Throws: `StorageError.notLoaded`, wenn etwas noch nicht geladen ist: Eine Zahl aus einem unvollständigen
    ///   Stand wäre zu klein, ohne dass man es ihr ansieht.
    func searchCounts(for queryTerms: [String], in note: NoteMetadata, requiresAll: Bool = true) throws -> [PageMatches] {
        let pageIDs = try existingPageIDs(of: note)
        let none = pageIDs.map { PageMatches(pageID: $0, count: 0) }
        guard !queryTerms.isEmpty, try !requiresAll || pagesContainAll(queryTerms, in: note) else {
            return none
        }
        return try pageIDs.map { pageID in
            var count = 0
            if let layout = loadRecognizedLayout(noteID: note.id, pageID: pageID),
               layout.matches(drawing: (try? loadDrawing(noteID: note.id, pageID: pageID)) ?? nil) {
                count += NoteSearch.marks(for: queryTerms, in: layout).count
            }
            count += try slipMarks(for: queryTerms, noteID: note.id, pageID: pageID).count
            if let page = try loadedPage(noteID: note.id, pageID: pageID) {
                for element in page.elements where element.kind == .text {
                    count += NoteSearch.ranges(of: queryTerms, in: element.text ?? "").count
                }
                let signs = try loadAssignments(noteID: note.id, pageID: pageID)
                count += NoteSearch.marks(
                    for: queryTerms, in: signs, placements: AssignmentLayout.placements(for: signs, pageSize: page.size)
                ).count
            }
            return PageMatches(pageID: pageID, count: count)
        }
    }
}
