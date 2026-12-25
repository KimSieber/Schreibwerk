//
//  BoardSearch.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 15.12.2026 (v0.2.5: Texte der Knoten einer Mindmap)
//
//  Zweck: Suche in Flächen (Whiteboards) – durchsuchbare Texte aus den
//  Kacheln (erkannte Handschrift) und den Textfeldern, Fundstelle für die
//  Bibliothek und Lage der Fundstellen auf der Fläche.
//
//  Abgrenzung: Regeln des Vergleichs, Ausschnitt und Reihenfolge →
//  NoteSearch; das Erkennen der Handschrift geschieht in der App.
//
//  Abhängigkeiten: Foundation, NoteSearch, RecognizedLayout, BoardStore.
//

import Foundation

public extension NoteSearch {
    /// Sucht eine Fläche, deren Titel und Texte alle Suchwörter enthalten.
    ///
    /// - Parameters:
    ///   - queryTerms: vereinheitlichte Suchwörter (siehe `terms`).
    ///   - board: Beschreibung der Fläche.
    ///   - texts: durchsuchbare Texte der Fläche (siehe `LibraryStore.boardSearchTexts`).
    ///   - readings: weitere Lesarten der Handschrift (siehe `LibraryStore.boardSearchReadings`).
    /// - Returns: Fundstelle ohne Seite, mit dem Textausschnitt um das erste gefundene Suchwort;
    ///   `nil`, wenn nicht alle Suchwörter vorkommen oder keine angegeben sind.
    static func boardHit(for queryTerms: [String], in board: NoteMetadata, texts: [String], readings: [RecognizedReading] = []) -> SearchHit? {
        let parts = texts.map { PageText(pageID: board.id, text: $0) } + [PageText(pageID: board.id, text: "", readings: readings)]
        guard let found = hit(for: queryTerms, in: board, pages: parts) else {
            return nil
        }
        return SearchHit(noteID: board.id, pageID: nil, pageNumber: nil, snippet: found.snippet)
    }
}

public extension LibraryStore {
    /// Durchsuchbare Texte einer Fläche.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// Eine Kachel, ein Textfeld oder ein Knoten, der sich nicht lesen lässt, trägt nichts bei. Was noch nicht geladen
    /// ist, gilt dagegen nicht als leer (SW-78): Der Aufruf endet dann mit `StorageError.notLoaded`, und wer sucht,
    /// versucht es erneut.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: erkannte Handschrift je Kachel (zeilenweise über die Fläche), danach die Texte der Textfelder und
    ///   – bei einer Mindmap – die Texte und die erkannte Handschrift der Knoten; ohne leere Texte.
    /// - Throws: `StorageError.notLoaded`, wenn Kacheln, Textfelder oder Knoten noch nicht geladen sind.
    func boardSearchTexts(_ boardID: UUID) throws -> [String] {
        let tiles = try boardTileIDs(boardID).map { try tileSearchText(boardID, $0) ?? "" }
        let typed = try loadBoardElements(boardID).map { $0.element.text ?? "" }
        return try (tiles + typed).filter { !$0.isEmpty } + mindSearchTexts(boardID)
    }

    /// Erkannter Text einer Kachel für die Suche.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Returns: Text; `nil`, wenn keiner abgelegt ist oder er sich nicht lesen lässt.
    /// - Throws: `StorageError.notLoaded`, wenn er noch nicht geladen ist.
    private func tileSearchText(_ boardID: UUID, _ tile: TileID) throws -> String? {
        try loadedIfPresent(paths.tileItem(StoragePaths.textFile, boardID, tile)).map { String(decoding: $0, as: UTF8.self) }
    }

    /// Weitere Lesarten der Handschrift einer Fläche: Kacheln und Knoten.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Wörter mit weiteren Lesarten.
    /// - Throws: `StorageError.notLoaded`, wenn Kacheln oder Knoten noch nicht geladen sind.
    func boardSearchReadings(_ boardID: UUID) throws -> [RecognizedReading] {
        let tiles = try boardTileIDs(boardID).flatMap { tile in
            searchReadings(.tile(board: boardID, tile: tile), text: try tileSearchText(boardID, tile))
        }
        return try tiles + mindInkReadings(mindInkTexts(boardID), boardID: boardID).values.flatMap { $0 }
    }

    /// Fundstellen der Suchwörter auf einer Fläche.
    ///
    /// Verarbeitung: In der Handschrift ist jedes erkannte Wort, das ein
    /// Suchwort enthält, eine Fundstelle; ein Textfeld mit einem Suchwort
    /// zählt mit seinem Rahmen. Kommt nicht jedes Suchwort auf der Fläche
    /// vor, gibt es keine Fundstellen.
    ///
    /// - Parameters:
    ///   - queryTerms: vereinheitlichte Suchwörter (siehe `NoteSearch.terms`).
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Fundstellen in Flächenkoordinaten, in Lesereihenfolge.
    /// - Throws: `StorageError.notLoaded`, wenn Kacheln, Textfelder oder Knoten noch nicht geladen sind.
    func boardMarks(for queryTerms: [String], boardID: UUID) throws -> [SearchMark] {
        guard !queryTerms.isEmpty else {
            return []
        }
        let texts = try boardSearchTexts(boardID).map(NoteSearch.normalize)
        let readings = try boardSearchReadings(boardID)
        guard queryTerms.allSatisfy({ term in texts.contains { $0.contains(term) } || readings.contains { $0.contains(term) } }) else {
            return []
        }
        var marks: [SearchMark] = []
        for tile in try boardTileIDs(boardID) {
            if let layout = loadTileLayout(boardID: boardID, tile: tile) {
                marks += NoteSearch.marks(for: queryTerms, in: layout)
            }
        }
        for item in try loadBoardElements(boardID) where item.element.kind == .text {
            if !NoteSearch.ranges(of: queryTerms, in: item.element.text ?? "").isEmpty {
                marks.append(SearchMark(frame: item.element.frame, origin: .element(item.id)))
            }
        }
        return NoteSearch.ordered(marks)
    }
}
