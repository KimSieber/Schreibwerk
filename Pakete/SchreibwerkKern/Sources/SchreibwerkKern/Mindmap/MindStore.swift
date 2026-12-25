//
//  MindStore.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//  Geändert: 17.12.2026 (v0.3.2: Leseweg mit „noch nicht geladen“)
//  Geändert: 18.12.2026 (v0.3.5: Bild am Knoten als zusätzliche Datei, SW-37)
//
//  Zweck: Liest und schreibt die Knoten einer Mindmap. Die Mindmap ist
//  eine Fläche (`Flaechen/<UUID>/`, siehe BoardStore) mit dem zusätzlichen
//  Ordner `Knoten/`:
//
//      Knoten/<UUID>.json   ein Knoten (Elternknoten, Reihenfolge, Lage,
//                           Text, Farbe, eingeklappt, Änderungszeit)
//      Knoten/<UUID>.data   Handschrift des Knotens (Zeichnungsdatei)
//      Knoten/<UUID>.txt    erkannter Text der Handschrift (abgeleitet)
//
//  Eine Datei je Knoten, damit zwei Geräte selten dieselbe Datei ändern.
//  Das Thema wird mit der Kennung der Fläche angelegt; maßgeblich ist
//  beim Lesen aber der Knoten ohne Elternknoten (siehe `MindTree`), damit
//  eine duplizierte Mindmap ihr Thema behält.
//
//  Abgrenzung: Baum und Reparatur beschädigter Verweise → MindTree;
//  Konfliktkopien → ConflictResolver; freie Handschrift, Textfelder und
//  Bilder neben den Knoten → BoardStore.
//
//  Abhängigkeiten: Foundation, LibraryStore, BoardStore, StoragePaths,
//  FileAccess, MindNode, MindTree, NoteSearch.
//

import Foundation

public extension LibraryStore {
    // MARK: - Anlegen

    /// Legt eine Mindmap an: die Fläche und ihr Thema mit dem Titel als Text.
    ///
    /// - Parameters:
    ///   - title: Titel der Mindmap und Text des Themas.
    ///   - coverColorHex: Farbe der Karte als Hex-Text.
    ///   - background: Hintergrund der Fläche (blank, Punkte oder Karos).
    ///   - folderID: Ordner oder `nil`.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Beschreibung der neuen Mindmap.
    /// - Throws: Fehler des Dateisystems.
    func createMindmap(
        title: String, coverColorHex: String, background: PaperStyle = .blank, folderID: UUID? = nil, now: Date
    ) throws -> NoteMetadata {
        let board = try createBoard(
            kind: .mindmap, title: title, coverColorHex: coverColorHex, background: background, folderID: folderID, now: now
        )
        try saveMindNode(MindNode(id: board.id, parentID: nil, text: title, modifiedAt: now), boardID: board.id)
        return board
    }

    // MARK: - Knoten

    /// Liest die Knoten einer Mindmap, so wie sie in der Ablage liegen.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Knoten nach Kennung geordnet. Nicht lesbare Dateien und Dateien, deren Name nicht zur Kennung
    ///   passt, bleiben außen vor.
    /// - Throws: Fehler des Dateisystems beim Auflisten.
    func loadMindNodes(_ boardID: UUID) throws -> [MindNode] {
        var result: [MindNode] = []
        for name in try files.entryNames(in: paths.mindNodes(boardID)).sorted() {
            guard name.hasSuffix(StoragePaths.nodeSuffix),
                  let id = UUID(uuidString: String(name.dropLast(StoragePaths.nodeSuffix.count))),
                  let data = try loaded(paths.mindNode(id, StoragePaths.nodeSuffix, boardID)),
                  let node = try? StorageCoding.decode(MindNode.self, from: data, name: name), node.id == id else {
                continue
            }
            result.append(node)
        }
        return result
    }

    /// Liest die Mindmap als Baum; beschädigte Verweise sind dabei berichtigt (siehe `MindTree`).
    ///
    /// - Parameters:
    ///   - board: Beschreibung der Mindmap.
    ///   - now: aktueller Zeitpunkt, Änderungszeit eines neu entstehenden Themas.
    /// - Returns: Baum; eine Mindmap ohne Knoten besteht nur aus dem Thema.
    /// - Throws: `StorageError.notLoaded`, wenn die Knoten auf diesem Gerät noch nicht geladen sind – dann darf kein Thema entstehen.
    func loadMindTree(_ board: NoteMetadata, now: Date) throws -> MindTree {
        MindTree(rootID: board.id, title: board.title, nodes: try loadMindNodes(board.id), now: now)
    }

    /// Schreibt einen Knoten in seine eigene Datei.
    ///
    /// - Parameters:
    ///   - node: Knoten mit Änderungszeitpunkt.
    ///   - boardID: Kennung der Fläche.
    /// - Throws: Fehler des Dateisystems.
    func saveMindNode(_ node: MindNode, boardID: UUID) throws {
        try files.write(try StorageCoding.encode(node), to: paths.mindNode(node.id, StoragePaths.nodeSuffix, boardID))
    }

    /// Löscht einen Knoten samt Handschrift, erkanntem Text und Bild.
    ///
    /// - Parameters:
    ///   - nodeID: Kennung des Knotens.
    ///   - boardID: Kennung der Fläche.
    /// - Throws: Fehler des Dateisystems.
    func removeMindNode(_ nodeID: UUID, boardID: UUID) throws {
        for suffix in [
            StoragePaths.nodeSuffix, StoragePaths.nodeInkSuffix, StoragePaths.nodeTextSuffix, StoragePaths.nodeReadingsSuffix,
            StoragePaths.nodeImageSuffix,
        ] {
            try files.remove(paths.mindNode(nodeID, suffix, boardID))
        }
    }

    /// Schreibt eine Änderung des Baums: geänderte und neue Knoten in ihre Dateien, gelöschte Knoten werden entfernt.
    ///
    /// - Parameters:
    ///   - change: Änderung (siehe `MindChange`).
    ///   - boardID: Kennung der Fläche.
    /// - Throws: Fehler des Dateisystems.
    func saveMindChange(_ change: MindChange, boardID: UUID) throws {
        for node in change.written {
            try saveMindNode(node, boardID: boardID)
        }
        for id in change.removedIDs {
            try removeMindNode(id, boardID: boardID)
        }
    }

    // MARK: - Handschrift

    /// Liest die Handschrift eines Knotens.
    ///
    /// - Parameters:
    ///   - nodeID: Kennung des Knotens.
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Zeichnungsdaten oder `nil`, wenn der Knoten keine Handschrift hat.
    /// - Throws: Fehler des Dateisystems.
    func loadMindInk(nodeID: UUID, boardID: UUID) throws -> Data? {
        try files.readIfPresent(paths.mindNode(nodeID, StoragePaths.nodeInkSuffix, boardID))
    }

    /// Schreibt die Handschrift eines Knotens. Der erkannte Text gilt danach nicht mehr und wird entfernt.
    ///
    /// - Parameters:
    ///   - data: Zeichnungsdaten; `nil` entfernt die Handschrift.
    ///   - nodeID: Kennung des Knotens.
    ///   - boardID: Kennung der Fläche.
    /// - Throws: Fehler des Dateisystems.
    func saveMindInk(_ data: Data?, nodeID: UUID, boardID: UUID) throws {
        let url = paths.mindNode(nodeID, StoragePaths.nodeInkSuffix, boardID)
        if let data {
            try files.write(data, to: url)
        } else {
            try files.remove(url)
        }
        try files.remove(paths.mindNode(nodeID, StoragePaths.nodeTextSuffix, boardID))
        try files.remove(paths.mindNode(nodeID, StoragePaths.nodeReadingsSuffix, boardID))
    }

    /// Liest den erkannten Text zur Handschrift eines Knotens.
    ///
    /// - Parameters:
    ///   - nodeID: Kennung des Knotens.
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Text – leer, wenn nichts erkannt wurde – oder `nil`, solange die Handschrift nicht erkannt ist
    ///   oder der Text sich nicht lesen lässt.
    /// - Throws: `StorageError.notLoaded`, wenn der Text noch nicht geladen ist.
    func loadMindInkText(nodeID: UUID, boardID: UUID) throws -> String? {
        try loadedIfPresent(paths.mindNode(nodeID, StoragePaths.nodeTextSuffix, boardID)).map { String(decoding: $0, as: UTF8.self) }
    }

    /// Legt den erkannten Text zur Handschrift eines Knotens ab.
    ///
    /// - Parameters:
    ///   - text: erkannter Text; leer, wenn nichts erkannt wurde.
    ///   - nodeID: Kennung des Knotens.
    ///   - boardID: Kennung der Fläche.
    /// - Throws: Fehler des Dateisystems.
    func saveMindInkText(_ text: String, nodeID: UUID, boardID: UUID) throws {
        try saveRecognition(RecognitionOutcome(text: text, layout: nil), for: .node(board: boardID, node: nodeID))
    }

    /// Knoten, deren Handschrift noch nicht erkannt ist.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Kennungen der Knoten mit Handschrift, aber ohne abgelegten Text, nach Kennung geordnet.
    /// - Throws: Fehler des Dateisystems beim Auflisten.
    func mindNodesNeedingText(_ boardID: UUID) throws -> [UUID] {
        let names = Set(try files.entryNames(in: paths.mindNodes(boardID)))
        return names.sorted().compactMap { name in
            guard name.hasSuffix(StoragePaths.nodeInkSuffix),
                  let id = UUID(uuidString: String(name.dropLast(StoragePaths.nodeInkSuffix.count))),
                  !names.contains(id.uuidString + StoragePaths.nodeTextSuffix) else {
                return nil
            }
            return id
        }
    }

    /// Erkannter Text der Handschrift je Knoten.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Text je Kennung, ohne leere Texte.
    /// - Throws: `StorageError.notLoaded`, wenn der Ordner der Knoten oder ein Text noch nicht geladen ist –
    ///   „noch nicht geladen“ ist nicht „kein Text“ (SW-78).
    func mindInkTexts(_ boardID: UUID) throws -> [UUID: String] {
        var result: [UUID: String] = [:]
        for name in try files.entryNames(in: paths.mindNodes(boardID)) where name.hasSuffix(StoragePaths.nodeTextSuffix) {
            if let id = UUID(uuidString: String(name.dropLast(StoragePaths.nodeTextSuffix.count))),
               let text = try loadMindInkText(nodeID: id, boardID: boardID), !text.isEmpty {
                result[id] = text
            }
        }
        return result
    }

    /// Weitere Lesarten der Handschrift je Knoten.
    ///
    /// - Parameters:
    ///   - texts: erkannter Text je Kennung (siehe `mindInkTexts`).
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Lesarten je Kennung, ohne Knoten, die keine haben.
    func mindInkReadings(_ texts: [UUID: String], boardID: UUID) -> [UUID: [RecognizedReading]] {
        var result: [UUID: [RecognizedReading]] = [:]
        for (id, text) in texts {
            let readings = searchReadings(.node(board: boardID, node: id), text: text)
            if !readings.isEmpty {
                result[id] = readings
            }
        }
        return result
    }

    // MARK: - Bild

    /// Kennungen der Knoten, neben denen ein Bild liegt.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Kennungen, sortiert; Konfliktkopien zählen nicht.
    /// - Throws: Fehler des Dateisystems; `StorageError.notLoaded`, wenn der Ordner noch nicht geladen ist.
    func mindImageIDs(_ boardID: UUID) throws -> [UUID] {
        try files.entryNames(in: paths.mindNodes(boardID)).sorted().compactMap { name in
            name.hasSuffix(StoragePaths.nodeImageSuffix) ? UUID(uuidString: String(name.dropLast(StoragePaths.nodeImageSuffix.count))) : nil
        }
    }

    /// Liest das Bild eines Knotens.
    ///
    /// - Parameters:
    ///   - nodeID: Kennung des Knotens.
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Bilddaten (JPEG) oder `nil`, wenn der Knoten kein Bild hat.
    /// - Throws: Fehler des Dateisystems; `StorageError.notLoaded`, wenn das Bild noch nicht geladen ist.
    func loadMindImage(nodeID: UUID, boardID: UUID) throws -> Data? {
        try files.readIfPresent(paths.mindNode(nodeID, StoragePaths.nodeImageSuffix, boardID))
    }

    /// Schreibt das Bild eines Knotens als zusätzliche Datei neben den Knoten; die Beschreibung des Knotens bleibt unverändert.
    ///
    /// - Parameters:
    ///   - data: Bilddaten (JPEG, schon verkleinert); `nil` entfernt das Bild.
    ///   - nodeID: Kennung des Knotens.
    ///   - boardID: Kennung der Fläche.
    /// - Throws: Fehler des Dateisystems.
    func saveMindImage(_ data: Data?, nodeID: UUID, boardID: UUID) throws {
        let url = paths.mindNode(nodeID, StoragePaths.nodeImageSuffix, boardID)
        if let data {
            try files.write(data, to: url)
        } else {
            try files.remove(url)
        }
    }

    // MARK: - Suche

    /// Durchsuchbare Texte der Knoten einer Mindmap.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: je Knoten sein Text und die erkannte Handschrift, nach Kennung geordnet; ohne leere Texte.
    /// - Throws: `StorageError.notLoaded`, wenn Knoten oder Texte noch nicht geladen sind.
    func mindSearchTexts(_ boardID: UUID) throws -> [String] {
        let ink = try mindInkTexts(boardID)
        let nodes = try loadMindNodes(boardID)
        let known = Set(nodes.map(\.id))
        let orphaned = ink.keys.filter { !known.contains($0) }.sorted { $0.uuidString < $1.uuidString }
        return (nodes.flatMap { [$0.trimmedText, ink[$0.id] ?? ""] } + orphaned.map { ink[$0] ?? "" }).filter { !$0.isEmpty }
    }

    /// Knoten einer Mindmap, in denen ein Suchwort vorkommt.
    ///
    /// - Parameters:
    ///   - queryTerms: vereinheitlichte Suchwörter (siehe `NoteSearch.terms`).
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Kennungen der Knoten, nach Kennung geordnet (siehe `NoteSearch.nodeMatches`).
    /// - Throws: `StorageError.notLoaded`, wenn Knoten oder Texte noch nicht geladen sind.
    func mindMatches(for queryTerms: [String], boardID: UUID) throws -> [UUID] {
        let texts = try mindInkTexts(boardID)
        return try NoteSearch.nodeMatches(
            for: queryTerms, nodes: loadMindNodes(boardID), inkTexts: texts, readings: mindInkReadings(texts, boardID: boardID)
        )
    }
}

public extension NoteSearch {
    /// Knoten, in deren Text oder erkannter Handschrift ein Suchwort vorkommt.
    ///
    /// - Parameters:
    ///   - queryTerms: vereinheitlichte Suchwörter (siehe `terms`).
    ///   - nodes: Knoten der Mindmap.
    ///   - inkTexts: erkannter Text der Handschrift je Knoten.
    ///   - readings: weitere Lesarten der Handschrift je Knoten.
    /// - Returns: Kennungen der Knoten, nach Kennung geordnet; leer ohne Suchwörter.
    static func nodeMatches(
        for queryTerms: [String], nodes: [MindNode], inkTexts: [UUID: String], readings: [UUID: [RecognizedReading]] = [:]
    ) -> [UUID] {
        guard !queryTerms.isEmpty else {
            return []
        }
        return nodes.filter { node in
            let text = normalize(node.text + "\n" + (inkTexts[node.id] ?? ""))
            return queryTerms.contains { term in text.contains(term) || (readings[node.id] ?? []).contains { $0.contains(term) } }
        }
        .map(\.id)
        .sorted { $0.uuidString < $1.uuidString }
    }
}
