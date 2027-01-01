//
//  BoardStore.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 17.12.2026 (v0.3.2: Leseweg mit „noch nicht geladen“; Stände der Fläche für den Abgleich; Angaben der Kacheln in einem Zug)
//  Geändert: 18.12.2026 (v0.3.7: Zeitpunkte auf ganze Sekunden, wie die Ablage sie schreibt – Befund vom Testabend)
//  Geändert: 25.12.2026 (v0.6.1: Namen von Anhängen geprüft, SW-75)
//
//  Zweck: Liest und schreibt den Inhalt einer Fläche (Whiteboard): je
//  Kachel eine Zeichnungsdatei mit Angaben zu ihrem Inhalt, je Textfeld
//  oder Bild eine Datei, dazu Anhänge, erkannten Text je Kachel und das
//  Vorschaubild.
//  - `BoardElement`: Textfeld oder Bild der Fläche mit Änderungszeitpunkt.
//  - `LibraryStore`-Erweiterung: Fläche anlegen, Kacheln, Elemente,
//    Anhänge, Text, Vorschau.
//
//  Die Beschreibung der Fläche (Titel, Farbe, Ordner, Papierkorb,
//  Hintergrund, belegter Bereich) ist eine `NoteMetadata` und läuft über
//  die Funktionen der Bibliothek in `LibraryStore`.
//
//  Abgrenzung: Kachelrechnung → BoardGrid; Verzeichnis und Ausschnitt →
//  BoardView; Konfliktkopien → ConflictResolver.
//
//  Abhängigkeiten: Foundation, LibraryStore, StoragePaths, FileAccess,
//  BoardGrid, BoardView, Modell.
//

import Foundation

/// Textfeld oder Bild auf einer Fläche: das Element wie auf einer Seite, dazu sein Änderungszeitpunkt.
///
/// In der Datei stehen die Felder des Elements und `modifiedAt` nebeneinander.
public struct BoardElement: Codable, Equatable, Identifiable, Sendable {
    /// Zusätzliches Feld neben denen des Elements.
    enum CodingKeys: String, CodingKey {
        /// Zeitpunkt der letzten Änderung.
        case modifiedAt
    }

    /// Textfeld oder Bild; der Rahmen steht in Flächenkoordinaten.
    public var element: PageElement
    /// Zeitpunkt der letzten Änderung, auf ganze Sekunden; beim Zusammenführen gewinnt der jüngere Stand.
    public var modifiedAt: Date {
        didSet { modifiedAt = modifiedAt.wholeSeconds }
    }

    /// Kennung des Elements; zugleich Name seiner Datei.
    public var id: UUID {
        element.id
    }

    /// Legt ein Element der Fläche an.
    ///
    /// - Parameters:
    ///   - element: Textfeld oder Bild.
    ///   - modifiedAt: Zeitpunkt der letzten Änderung.
    public init(element: PageElement, modifiedAt: Date) {
        self.element = element
        self.modifiedAt = modifiedAt.wholeSeconds
    }

    /// Liest ein Element aus seiner Datei.
    ///
    /// - Parameter decoder: Leser der Datei.
    /// - Throws: wenn Felder fehlen oder nicht passen.
    public init(from decoder: Decoder) throws {
        element = try PageElement(from: decoder)
        modifiedAt = try decoder.container(keyedBy: CodingKeys.self).decode(Date.self, forKey: .modifiedAt)
    }

    /// Schreibt die Felder des Elements und den Änderungszeitpunkt nebeneinander.
    ///
    /// - Parameter encoder: Schreiber der Datei.
    /// - Throws: Fehler des Schreibers.
    public func encode(to encoder: Encoder) throws {
        try element.encode(to: encoder)
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(modifiedAt, forKey: .modifiedAt)
    }

    /// Führt zwei Stände desselben Elements zusammen.
    ///
    /// - Parameters:
    ///   - primary: Stand der eigentlichen Datei.
    ///   - other: Stand der Konfliktkopie.
    /// - Returns: jüngerer Stand; bei gleichem Zeitpunkt der der eigentlichen Datei.
    public static func merged(_ primary: BoardElement, _ other: BoardElement) -> BoardElement {
        other.modifiedAt > primary.modifiedAt ? other : primary
    }
}

extension LibraryStore {
    // MARK: - Fläche

    /// Legt eine leere Fläche an.
    ///
    /// - Parameters:
    ///   - kind: Dokumentart mit Fläche.
    ///   - title: Titel.
    ///   - coverColorHex: Farbe der Karte als Hex-Text.
    ///   - background: Hintergrund der Fläche (blank, Punkte oder Karos).
    ///   - folderID: Ordner oder `nil`.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Beschreibung der neuen Fläche.
    /// - Throws: Fehler des Dateisystems.
    public func createBoard(
        kind: NoteKind = .whiteboard,
        title: String,
        coverColorHex: String,
        background: PaperStyle = .blank,
        folderID: UUID? = nil,
        now: Date
    ) throws -> NoteMetadata {
        let board = NoteMetadata(
            kind: kind.isBoard ? kind : .whiteboard, title: title, coverColorHex: coverColorHex, folderID: folderID,
            createdAt: now, modifiedAt: now, defaultPaper: PaperSettings(style: background, format: .a4Portrait)
        )
        try saveNote(board)
        return board
    }

    // MARK: - Kacheln

    /// Kacheln einer Fläche, für die eine Zeichnung in der Ablage liegt.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Kacheln zeilenweise; Ordner, die keine Kachel bezeichnen oder keine Zeichnung enthalten, bleiben außen vor.
    /// - Throws: Fehler des Dateisystems beim Auflisten.
    public func boardTileIDs(_ boardID: UUID) throws -> [TileID] {
        try files.entryNames(in: paths.tiles(boardID))
            .compactMap { TileID(name: $0) }
            .filter { try files.isPresent(paths.tileItem(StoragePaths.drawingFile, boardID, $0)) }
            .sorted()
    }

    /// Liest das Verzeichnis der Kacheln einer Fläche, ohne eine Zeichnung zu laden.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Verzeichnis; für Kacheln ohne lesbare Angaben steht `nil`.
    /// - Throws: Fehler des Dateisystems beim Auflisten.
    public func loadBoardIndex(_ boardID: UUID) throws -> BoardIndex {
        var index = BoardIndex()
        let tiles = try boardTileIDs(boardID)
        var urls: [URL] = []
        for tile in tiles {
            urls.append(paths.tileItem(StoragePaths.tileFile, boardID, tile))
        }
        // Die Angaben aller Kacheln in einem Zug: Bei großen Flächen summiert sich sonst die Koordination je Datei.
        for (tile, result) in zip(tiles, files.readAll(urls)) {
            index.set(tile, try Self.summary(from: result))
        }
        return index
    }

    /// Liest die Angaben zum Inhalt einer Kachel.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Returns: Angaben oder `nil`, wenn die Datei fehlt oder nicht lesbar ist.
    public func loadTileSummary(boardID: UUID, tile: TileID) -> TileSummary? {
        (try? tileSummary(boardID: boardID, tile: tile)) ?? nil
    }

    /// Liest die Angaben zu einer Kachel und unterscheidet „noch nicht geladen“ von „fehlt“.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Returns: Angaben oder `nil`, wenn die Datei fehlt oder beschädigt ist.
    /// - Throws: `StorageError.notLoaded`, wenn die Angaben noch nicht geladen sind.
    func tileSummary(boardID: UUID, tile: TileID) throws -> TileSummary? {
        let url = paths.tileItem(StoragePaths.tileFile, boardID, tile)
        return try Self.summary(from: Result { try files.read(url) })
    }

    /// Wertet das Ergebnis des Lesens von `kachel.json` aus.
    ///
    /// - Parameter result: Inhalt der Datei oder Fehler des Lesens.
    /// - Returns: Angaben oder `nil`, wenn die Datei fehlt oder beschädigt ist.
    /// - Throws: `StorageError.notLoaded`, wenn die Angaben noch nicht geladen sind.
    static func summary(from result: Result<Data, Error>) throws -> TileSummary? {
        switch result {
        case .success(let data):
            return try? StorageCoding.decode(TileSummary.self, from: data, name: StoragePaths.tileFile)
        case .failure(let error):
            if StorageError.isNotLoaded(error) {
                throw error
            }
            return nil
        }
    }

    /// Liest die Zeichnung einer Kachel.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Returns: Zeichnung oder `nil`, wenn die Kachel leer ist.
    /// - Throws: Fehler des Dateisystems.
    public func loadTileDrawing(boardID: UUID, tile: TileID) throws -> Data? {
        try files.readIfPresent(paths.tileItem(StoragePaths.drawingFile, boardID, tile))
    }

    /// Stand der Zeichnungsdatei einer Kachel (Änderungszeitpunkt und Größe).
    ///
    /// Gebraucht, um vor dem Schreiben zu erkennen, ob ein anderes Gerät die Kachel inzwischen geändert hat.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Returns: Stand oder `nil`, wenn die Kachel keine Zeichnung hat.
    public func tileStamp(boardID: UUID, tile: TileID) -> FileStamp? {
        files.stamp(paths.tileItem(StoragePaths.drawingFile, boardID, tile))
    }

    /// Schreibt die Zeichnung einer Kachel samt den Angaben zu ihrem Inhalt.
    ///
    /// Der erkannte Text der Kachel gilt danach nicht mehr und wird entfernt; die Erkennung holt ihn nach.
    ///
    /// - Parameters:
    ///   - data: Zeichnung mit den Strichen der Kachel.
    ///   - summary: Rahmen und Anzahl der Striche.
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Throws: Fehler des Dateisystems.
    public func saveTile(_ data: Data, summary: TileSummary, boardID: UUID, tile: TileID) throws {
        try files.write(data, to: paths.tileItem(StoragePaths.drawingFile, boardID, tile))
        try files.write(try StorageCoding.encode(summary), to: paths.tileItem(StoragePaths.tileFile, boardID, tile))
        try files.remove(paths.tileItem(StoragePaths.textFile, boardID, tile))
        try files.remove(paths.tileItem(StoragePaths.layoutFile, boardID, tile))
        try files.remove(paths.tileItem(StoragePaths.readingsFile, boardID, tile))
    }

    /// Entfernt eine Kachel, die keine Striche mehr hat, samt allem, was zu ihr gehört.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Throws: Fehler des Dateisystems.
    public func removeTile(boardID: UUID, tile: TileID) throws {
        try files.remove(paths.tile(boardID, tile))
    }

    // MARK: - Erkannter Text der Kacheln

    /// Liest den erkannten Text einer Kachel.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Returns: Text oder `nil`, wenn die Kachel noch nicht erkannt wurde.
    /// - Throws: Fehler des Dateisystems.
    public func loadTileText(boardID: UUID, tile: TileID) throws -> String? {
        try files.readIfPresent(paths.tileItem(StoragePaths.textFile, boardID, tile))
            .map { String(decoding: $0, as: UTF8.self) }
    }

    /// Legt den erkannten Text einer Kachel und die Lage seiner Wörter ab.
    ///
    /// - Parameters:
    ///   - text: erkannter Text; leer, wenn nichts erkannt wurde.
    ///   - layout: Lage der Wörter in Flächenkoordinaten oder `nil`.
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Throws: Fehler des Dateisystems.
    public func saveTileText(_ text: String, layout: RecognizedLayout?, boardID: UUID, tile: TileID) throws {
        try saveRecognition(RecognitionOutcome(text: text, layout: layout), for: .tile(board: boardID, tile: tile))
    }

    /// Liest die Lage der erkannten Wörter einer Kachel.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Returns: Lage der Wörter oder `nil`, wenn sie fehlt oder nicht lesbar ist.
    public func loadTileLayout(boardID: UUID, tile: TileID) -> RecognizedLayout? {
        guard let data = try? files.readIfPresent(paths.tileItem(StoragePaths.layoutFile, boardID, tile)) else {
            return nil
        }
        return (try? StorageCoding.decode(RecognizedLayout.self, from: data, name: StoragePaths.layoutFile))
            .map { withReadings($0, of: .tile(board: boardID, tile: tile)) }
    }

    /// Kacheln einer Fläche, deren Handschrift noch nicht erkannt ist.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Kacheln mit Zeichnung, aber – nach dem Stand am Gerät – ohne abgelegten Text. Vorauswahl:
    ///   Ob der Text wirklich fehlt, zeigt `needsTileText` am aufgefrischten Ordner der einzelnen Kachel.
    /// - Throws: Fehler des Dateisystems beim Auflisten.
    public func tilesNeedingText(_ boardID: UUID) throws -> [TileID] {
        try boardTileIDs(boardID).filter { !files.exists(paths.tileItem(StoragePaths.textFile, boardID, $0)) }
    }

    /// Prüft am aufgefrischten Ordner einer Kachel, ob ihr erkannter Text fehlt.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Returns: `true`, wenn die Kachel eine Zeichnung, aber keinen abgelegten Text hat.
    /// - Throws: `StorageError.notLoaded`, wenn sich der Ordner nicht auffrischen lässt.
    public func needsTileText(boardID: UUID, tile: TileID) throws -> Bool {
        try refreshTile(boardID: boardID, tile: tile)
        return try files.isPresent(paths.tileItem(StoragePaths.drawingFile, boardID, tile))
            && !files.isPresent(paths.tileItem(StoragePaths.textFile, boardID, tile))
    }

    // MARK: - Textfelder und Bilder

    /// Liest die Textfelder und Bilder einer Fläche.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Elemente in Zeichenreihenfolge: das zuletzt geänderte liegt oben. Nicht lesbare Dateien bleiben außen vor.
    /// - Throws: Fehler des Dateisystems beim Auflisten.
    public func loadBoardElements(_ boardID: UUID) throws -> [BoardElement] {
        var result: [BoardElement] = []
        for name in try files.entryNames(in: paths.boardElements(boardID)) {
            guard name.hasSuffix(".json"), let id = UUID(uuidString: String(name.dropLast(5))),
                  let data = try loaded(paths.boardElement(id, boardID)),
                  let element = try? StorageCoding.decode(BoardElement.self, from: data, name: name), element.id == id else {
                continue
            }
            result.append(element)
        }
        result.sort { first, second in
            first.modifiedAt != second.modifiedAt ? first.modifiedAt < second.modifiedAt : first.id.uuidString < second.id.uuidString
        }
        // Formen liegen in eigenen Dateien und unter Textfeldern und Bildern (seit 0.6).
        return try loadShapes(in: paths.board(boardID)).map { BoardElement(element: $0.element, modifiedAt: $0.modifiedAt) } + result
    }

    /// Schreibt ein Textfeld oder Bild einer Fläche in seine eigene Datei.
    ///
    /// - Parameters:
    ///   - element: Element mit Änderungszeitpunkt.
    ///   - boardID: Kennung der Fläche.
    /// - Throws: Fehler des Dateisystems.
    public func saveBoardElement(_ element: BoardElement, boardID: UUID) throws {
        guard element.element.kind != .shape else {
            try saveShape(element.element, modifiedAt: element.modifiedAt, in: paths.board(boardID))
            return
        }
        try files.write(try StorageCoding.encode(element), to: paths.boardElement(element.id, boardID))
    }

    /// Löscht ein Textfeld oder Bild einer Fläche.
    ///
    /// - Parameters:
    ///   - elementID: Kennung des Elements.
    ///   - boardID: Kennung der Fläche.
    /// - Throws: Fehler des Dateisystems.
    public func removeBoardElement(_ elementID: UUID, boardID: UUID) throws {
        try files.remove(paths.boardElement(elementID, boardID))
        try removeShape(elementID, in: paths.board(boardID))
    }

    /// Liest eine Datei eines Ordners, der gerade aufgelistet wurde.
    ///
    /// - Parameter url: Datei.
    /// - Returns: Inhalt; `nil`, wenn die Datei inzwischen fehlt oder sich nicht lesen lässt.
    /// - Throws: `StorageError.notLoaded`, wenn sie noch nicht geladen ist.
    func loaded(_ url: URL) throws -> Data? {
        do {
            return try files.read(url)
        } catch where StorageError.isNotLoaded(error) {
            throw error
        } catch {
            return nil
        }
    }

    /// Liest eine Datei, die es geben kann oder nicht – etwa den erkannten Text neben einer Handschrift.
    ///
    /// - Parameter url: Datei.
    /// - Returns: Inhalt; `nil`, wenn die Datei fehlt oder sich nicht lesen lässt.
    /// - Throws: `StorageError.notLoaded`, wenn sie oder ihr Ordner noch nicht geladen ist: „noch nicht geladen“ ist nicht „fehlt“ (SW-78).
    func loadedIfPresent(_ url: URL) throws -> Data? {
        do {
            return try files.readIfPresent(url)
        } catch where StorageError.isNotLoaded(error) {
            throw error
        } catch {
            return nil
        }
    }

    // MARK: - Anhänge und Vorschau

    /// Legt ein Bild im Anhangsordner der Fläche ab.
    ///
    /// - Parameters:
    ///   - data: Bilddaten.
    ///   - fileExtension: Dateiendung ohne Punkt.
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Dateiname des Anhangs – neu erzeugt; die Endung wird nur übernommen, wenn sie schlicht ist.
    /// - Throws: Fehler des Dateisystems.
    public func addBoardAttachment(_ data: Data, fileExtension: String, boardID: UUID) throws -> String {
        let name = AttachmentName.generated(fileExtension: fileExtension)
        try files.write(data, to: paths.boardAttachment(name, boardID))
        return name.value
    }

    /// Liest einen Anhang der Fläche.
    ///
    /// - Parameters:
    ///   - name: Dateiname des Anhangs, wie er gespeichert ist.
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Inhalt.
    /// - Throws: `StorageError.invalid`, wenn der Name kein einfacher Dateiname ist – das Element erscheint dann wie
    ///   ein fehlendes Bild (SW-75); `StorageError`, wenn die Datei fehlt; Fehler des Dateisystems.
    public func loadBoardAttachment(_ name: String, boardID: UUID) throws -> Data {
        try files.read(paths.boardAttachment(AttachmentName(checking: name), boardID))
    }

    /// Löscht Anhänge, auf die kein Bild der Fläche mehr verweist.
    ///
    /// Sicherheit, wie bei der Notiz: Lässt sich auch nur eine Datei in `Elemente/` nicht lesen – beschädigt, von
    /// einer späteren Version oder eine noch nicht aufgelöste Konfliktkopie –, wird nichts gelöscht; ihre Verweise
    /// sind dann unbekannt (seit 0.7).
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Namen der gelöschten Anhänge.
    /// - Throws: `StorageError.notLoaded`, wenn ein Element noch nicht geladen ist; Fehler des Dateisystems.
    @discardableResult
    public func removeUnusedBoardAttachments(_ boardID: UUID) throws -> [String] {
        guard let referenced = try referencedBoardAttachments(boardID) else {
            return []
        }
        // Namen aus dem Ordner selbst sind einfache Dateinamen; was es dennoch nicht ist, bleibt liegen.
        let unused = try files.entryNames(in: paths.boardAttachments(boardID)).filter { !referenced.contains($0) }.compactMap(AttachmentName.init)
        for name in unused {
            try files.remove(paths.boardAttachment(name, boardID))
        }
        return unused.map(\.value)
    }

    /// Anhänge, auf die die Elemente einer Fläche verweisen.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Namen der Anhänge, wie sie in den Elementen stehen; `nil`, wenn sich eine Datei in `Elemente/`
    ///   nicht lesen lässt oder nicht zu ihrem Namen passt.
    /// - Throws: `StorageError.notLoaded`, wenn ein Element noch nicht geladen ist; Fehler des Dateisystems.
    private func referencedBoardAttachments(_ boardID: UUID) throws -> Set<String>? {
        var referenced = Set<String>()
        for name in try files.entryNames(in: paths.boardElements(boardID)) where name.hasSuffix(".json") {
            guard let id = UUID(uuidString: String(name.dropLast(5))),
                  let data = try loaded(paths.boardElement(id, boardID)),
                  let element = try? StorageCoding.decode(BoardElement.self, from: data, name: name), element.id == id else {
                return nil
            }
            if let attachment = element.element.attachment {
                referenced.insert(attachment)
            }
        }
        return referenced
    }

    /// Stände aller Dateien einer Fläche außer den Anhängen; jeder Ordner wird vorher aufgefrischt.
    ///
    /// Gebraucht vom Abgleich der geöffneten Fläche: Er liest erst, wenn sich hier etwas geändert hat.
    ///
    /// Aufgefrischt werden der Ordner der Fläche, `Kacheln/`, `Elemente/`, `Knoten/` und die Ordner der
    /// geladenen Kacheln; die übrigen Kacheln kommen reihum an die Reihe (siehe `FileAccess.stamps`).
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tiles: geladene Kacheln, deren Ordner bei jedem Aufruf aufgefrischt werden.
    ///   - restAge: Höchstalter der Ordner der übrigen Kacheln in Sekunden; `nil` = laut Einstellungen.
    /// - Returns: Stand je Datei, benannt mit dem Pfad relativ zum Ordner der Fläche; leer, wenn der Ordner fehlt.
    /// - Throws: `StorageError.notLoaded`, wenn sich ein Ordner, der aufgefrischt sein muss, nicht auffrischen lässt.
    public func boardStamps(_ boardID: UUID, focus tiles: [TileID] = [], restAge: TimeInterval? = nil) throws -> [String: FileStamp] {
        try files.stamps(
            under: paths.board(boardID), skipping: [StoragePaths.attachmentsDirectory],
            focus: tiles.map { paths.tileItem(StoragePaths.drawingFile, boardID, $0).deletingLastPathComponent() }, restAge: restAge
        )
    }

    /// Frischt den Ordner einer Kachel auf, bevor sie auf die Fläche kommt.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Throws: `StorageError.notLoaded`, wenn sich der Ordner nicht auffrischen lässt.
    public func refreshTile(boardID: UUID, tile: TileID) throws {
        try files.refresh(paths.tileItem(StoragePaths.drawingFile, boardID, tile).deletingLastPathComponent())
    }

    /// `true`, wenn die Fläche sicher kein Vorschaubild hat – und nicht nur noch keines geladen ist.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: `true`, wenn der aufgefrischte Ordner kein Vorschaubild nennt.
    public func isBoardPreviewMissing(_ boardID: UUID) -> Bool {
        files.state(paths.boardItem(StoragePaths.previewFile, boardID)) == .missing
    }

    /// Liest das Vorschaubild einer Fläche.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Bilddaten oder `nil`, wenn es keines gibt.
    /// - Throws: Fehler des Dateisystems.
    public func loadBoardPreview(_ boardID: UUID) throws -> Data? {
        try files.readIfPresent(paths.boardItem(StoragePaths.previewFile, boardID))
    }

    /// Schreibt das Vorschaubild einer Fläche.
    ///
    /// - Parameters:
    ///   - data: Bilddaten.
    ///   - boardID: Kennung der Fläche.
    /// - Throws: Fehler des Dateisystems.
    public func saveBoardPreview(_ data: Data, boardID: UUID) throws {
        try files.write(data, to: paths.boardItem(StoragePaths.previewFile, boardID))
    }

    /// Entfernt das Vorschaubild einer Fläche (sie ist leer geworden).
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Throws: Fehler des Dateisystems.
    public func removeBoardPreview(_ boardID: UUID) throws {
        try files.remove(paths.boardItem(StoragePaths.previewFile, boardID))
    }
}
