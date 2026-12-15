//
//  BoardModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 15.12.2026 (v0.2.5: Mindmap – Knoten zählen zum belegten Bereich, zu Vorschau, Export und Fundstellen)
//
//  Zweck: Zustand eines geöffneten Whiteboards – Beschreibung, Verzeichnis
//  der Kacheln, geladene Kacheln, Textfelder und Bilder, Ausschnitt,
//  Fundstellen der Suche – und alles, was dafür mit der Ablage zu tun ist.
//
//  Kacheln: Geladen wird, was in den Ausschnitt und knapp daneben reicht
//  (`BoardCamera.loadRect`); entladen wird, was weiter weg liegt
//  (`keepRect`), nicht geändert ist und in keinem gemerkten Schritt der
//  Rückgängig-Folge vorkommt. Die Striche selbst hält die Zeichenfläche;
//  das Modell kennt je geladener Kachel den Stand ihrer Datei.
//
//  Speichern: kurz verzögert nach jeder Änderung, sofort beim Schließen und
//  beim Wechsel in den Hintergrund. Eine Kachel wird nur über den Stand
//  geschrieben, den das Modell kennt. Hat ein anderes Gerät die Datei
//  inzwischen geändert – oder wurde in eine Kachel geschrieben, bevor sie
//  geladen war –, werden die Stände strichweise zusammengeführt
//  (`DrawingMerger`). Einen Beobachter des Ordners wie bei Notizen gibt es
//  hier nicht (Abgleich zwischen Geräten: Version 0.4).
//
//  Abgrenzung: Zeichenfläche → BoardCanvasView; Rechenregeln (Kacheln,
//  Ausschnitt, belegter Bereich) → SchreibwerkKern; Bild und PDF →
//  BoardRenderer.
//
//  Abhängigkeiten: Foundation, Observation, PencilKit, UIKit,
//  SchreibwerkKern, LibraryService, DrawingMerger, BoardInk,
//  BoardRenderer, ErrorText.
//

import Foundation
import Observation
import PencilKit
import SchreibwerkKern
import UIKit

/// Zustand eines geöffneten Whiteboards.
@Observable
final class BoardModel {
    /// Verzögerung, nach der eine Änderung gespeichert wird.
    static let saveDelay: Duration = .milliseconds(900)

    /// Stand einer geladenen Kachel.
    struct TileState {
        /// Striche der Datei, wie sie zuletzt gelesen oder geschrieben wurden (Flächenkoordinaten).
        var base: [PKStroke]
        /// Stand der Datei zu diesem Zeitpunkt; `nil`, wenn es keine gab.
        var stamp: FileStamp?
        /// `true`, sobald die Zeichenfläche die Striche aufgenommen hat.
        var isShown = false
    }

    /// Kennung der Fläche.
    let boardID: UUID
    /// Zugang zur Ablage.
    @ObservationIgnored let service: LibraryService
    /// Einstellungen des Geräts (gemerkter Ausschnitt).
    @ObservationIgnored private let defaults: UserDefaults
    /// Liefert den aktuellen Zeitpunkt.
    @ObservationIgnored private let now: () -> Date
    /// Meldet die geänderte Beschreibung an die Bibliothek.
    @ObservationIgnored private let onBoardChange: (NoteMetadata) -> Void
    /// Vereinheitlichte Suchwörter, deren Fundstellen beim Öffnen gezeigt werden.
    @ObservationIgnored let searchTerms: [String]

    /// Beschreibung der Fläche, sobald sie geladen ist.
    private(set) var board: NoteMetadata?
    /// `true`, sobald Beschreibung, Verzeichnis und Elemente gelesen sind.
    private(set) var isLoaded = false
    /// Meldung für den Nutzer oder `nil`.
    var errorMessage: String?
    /// Textfelder und Bilder in Zeichenreihenfolge.
    private(set) var elements: [BoardElement] = []
    /// Geladene Bilder der Bildelemente nach Dateiname.
    private(set) var images: [String: UIImage] = [:]
    /// Zähler: steigt, wenn die Zeichenfläche die Elemente neu zeigen muss.
    private(set) var elementsVersion = 0
    /// Verzeichnis der Kacheln.
    private(set) var index = BoardIndex()
    /// Gezeigter Ausschnitt.
    private(set) var camera = BoardCamera.home
    /// Größe der Zeichenfläche.
    private(set) var viewSize = CGSize.zero
    /// Fundstellen der Suche in Lesereihenfolge.
    private(set) var marks: [SearchMark] = []
    /// Zähler: steigt, wenn sich die Fundstellen ändern.
    private(set) var marksVersion = 0
    /// Ausschnitt, den die Zeichenfläche nach dem Öffnen zeigen soll; `nil` = Anfang.
    private(set) var startCamera: BoardCamera?
    /// Zähler: steigt, wenn die Zeichenfläche den Ausschnitt `startCamera` zeigen soll.
    private(set) var startVersion = 0
    /// `true`, solange exportiert wird.
    private(set) var isExporting = false
    /// Zustand der Knoten, wenn die Fläche eine Mindmap ist.
    private(set) var mind: MindModel?

    /// Geladene Kacheln.
    @ObservationIgnored private(set) var tiles: [TileID: TileState] = [:]
    /// Kacheln, die gerade gelesen werden.
    @ObservationIgnored private var loading: Set<TileID> = []
    /// Kacheln mit ungespeicherten Änderungen.
    @ObservationIgnored private(set) var dirtyTiles: Set<TileID> = []
    /// Elemente mit ungespeicherten Änderungen.
    @ObservationIgnored private var dirtyElements: Set<UUID> = []
    /// Elemente, deren Datei zu löschen ist.
    @ObservationIgnored private var removedElements: Set<UUID> = []
    /// `true`, wenn seit dem Öffnen etwas geändert wurde (Vorschaubild, Beschreibung).
    @ObservationIgnored private(set) var hasChanges = false
    /// `true`, wenn die Beschreibung (belegter Bereich, Änderungszeit) noch zu schreiben ist.
    @ObservationIgnored private var isDescriptionDirty = false
    /// Wartendes Speichern.
    @ObservationIgnored private var saveTimer: Task<Void, Never>?
    /// Laufendes Speichern; das nächste reiht sich dahinter ein.
    @ObservationIgnored private var saving: Task<Void, Never>?

    /// Zeigt die Striche einer geladenen Kachel auf der Zeichenfläche (in einer Schreibpause).
    @ObservationIgnored var showTile: (TileID, [PKStroke]) -> Void = { _, _ in }
    /// Fasst mehrere Änderungen an den gezeigten Kacheln zusammen, damit die Zeichenfläche ihre Zeichnung nur einmal neu setzt.
    @ObservationIgnored var batchTiles: (() -> Void) -> Void = { $0() }
    /// Nimmt entladene Kacheln von der Zeichenfläche.
    @ObservationIgnored var hideTiles: (Set<TileID>) -> Void = { _ in }
    /// Bringt den zusammengeführten Stand einer Kachel auf die Zeichenfläche: Kachel, Striche beim Speichern, zusammengeführte Striche.
    @ObservationIgnored var mergeTile: (TileID, [PKStroke], [PKStroke]) -> Void = { _, _, _ in }
    /// Liefert die Striche, die die Zeichenfläche zu einer Kachel zeigt (Flächenkoordinaten).
    @ObservationIgnored var strokesOfTile: (TileID) -> [PKStroke] = { _ in [] }
    /// Liefert die Kacheln, die wegen der Rückgängig-Folge geladen bleiben.
    @ObservationIgnored var pinnedTiles: () -> Set<TileID> = { [] }
    /// Holt Text, der gerade in ein Textfeld getippt wird, bevor sofort gespeichert wird.
    @ObservationIgnored var commitPendingInput: () -> Void = {}

    /// Legt den Zustand an.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - service: Zugang zur Ablage.
    ///   - defaults: Einstellungen des Geräts.
    ///   - searchQuery: Suchtext, dessen Fundstellen gezeigt werden, oder `nil`.
    ///   - now: liefert den aktuellen Zeitpunkt.
    ///   - onBoardChange: wird mit der geänderten Beschreibung aufgerufen.
    init(
        boardID: UUID,
        service: LibraryService,
        defaults: UserDefaults = .standard,
        searchQuery: String? = nil,
        now: @escaping () -> Date = Date.init,
        onBoardChange: @escaping (NoteMetadata) -> Void = { _ in }
    ) {
        self.boardID = boardID
        self.service = service
        self.defaults = defaults
        searchTerms = NoteSearch.terms(searchQuery ?? "")
        self.now = now
        self.onBoardChange = onBoardChange
    }

    /// Hintergrund der Fläche.
    var background: PaperStyle {
        board?.defaultPaper.style ?? .blank
    }

    /// Belegter Bereich: alle Striche, Textfelder und Bilder, in einer Mindmap dazu die Knoten; `nil` auf einer leeren Fläche.
    var occupied: CGRect? {
        let drawn = index.occupied(elements: elements.map(\.element.frame))
        guard let nodes = mind?.bounds else {
            return drawn
        }
        return drawn.map { $0.union(nodes) } ?? nodes
    }

    /// Kleinste Zoomstufe, bis zu der sich die Fläche verkleinern lässt.
    var minimumZoom: Double {
        BoardCamera.minimumZoom(occupied: occupied, viewSize: viewSize)
    }

    /// Schlüssel, unter dem das Gerät den zuletzt gezeigten Ausschnitt merkt.
    private var cameraKey: String {
        PageMemory.key(for: boardID)
    }

    /// Führt einen Zugriff auf die Ablage aus und fängt Fehler als Meldung ab.
    ///
    /// - Parameter work: Zugriff auf die Ablage.
    /// - Returns: Ergebnis oder `nil`, wenn der Zugriff fehlschlug.
    private func run<T: Sendable>(_ work: @Sendable (LibraryStore) throws -> T) async -> T? {
        do {
            return try await service.perform(work)
        } catch {
            errorMessage = ErrorText.message(for: error)
            return nil
        }
    }

    // MARK: - Öffnen und Schließen

    /// Was beim Öffnen aus der Ablage gelesen wird.
    private struct Opened: Sendable {
        /// Beschreibung der Fläche.
        let board: NoteMetadata
        /// Verzeichnis der Kacheln.
        let index: BoardIndex
        /// Textfelder und Bilder.
        let elements: [BoardElement]
        /// Daten der Bilder nach Dateiname.
        let images: [String: Data]
        /// Fundstellen der Suche.
        let marks: [SearchMark]
        /// Knoten einer Mindmap; `nil` auf einem Whiteboard.
        let mind: MindModel.Loaded?
        /// `true`, wenn schon ein Vorschaubild abgelegt ist.
        let hasPreview: Bool
    }

    /// Liest Beschreibung, Verzeichnis der Kacheln, Elemente und Fundstellen. Die Zeichnungen der Kacheln folgen mit dem Ausschnitt.
    func open() async {
        guard !isLoaded else {
            return
        }
        let id = boardID
        let terms = searchTerms
        let opened = await run { store -> Opened in
            let board = try store.loadNote(id)
            guard board.kind.isBoard else {
                throw StorageError.invalid(StoragePaths.boardFile)
            }
            let elements = try store.loadBoardElements(id)
            var images: [String: Data] = [:]
            for name in elements.compactMap(\.element.attachment) {
                images[name] = try? store.loadBoardAttachment(name, boardID: id)
            }
            return Opened(
                board: board, index: try store.loadBoardIndex(id), elements: elements, images: images,
                marks: store.boardMarks(for: terms, boardID: id),
                mind: board.kind == .mindmap ? MindModel.read(store, boardID: id, terms: terms) : nil,
                hasPreview: ((try? store.loadBoardPreview(id)) ?? nil) != nil
            )
        }
        guard let opened else {
            return
        }
        board = opened.board
        index = opened.index
        elements = opened.elements
        images = opened.images.compactMapValues { UIImage(data: $0) }
        elementsVersion += 1
        if let loaded = opened.mind {
            mind = makeMind(board: opened.board, loaded: loaded)
            // Eine Mindmap ist nie leer: Sie bekommt ihr Vorschaubild auch dann, wenn sie nur angesehen wurde.
            hasChanges = !opened.hasPreview
        }
        marks = NoteSearch.ordered(opened.marks + (mind?.searchMarks() ?? []))
        marksVersion += 1
        if let first = marks.first {
            startCamera = BoardCamera(center: CGPoint(x: first.frame.x + first.frame.width / 2, y: first.frame.y + first.frame.height / 2), zoom: 1)
        } else {
            startCamera = defaults.string(forKey: cameraKey).flatMap(BoardCamera.init(text:))
        }
        startVersion += 1
        isLoaded = true
        updateTiles()
    }

    /// Speichert alles, schreibt das Vorschaubild, räumt unbenutzte Bilder ab und merkt den Ausschnitt.
    func close() async {
        guard isLoaded else {
            return
        }
        await flush()
        defaults.set(camera.text, forKey: cameraKey)
        guard hasChanges else {
            return
        }
        hasChanges = false
        await writePreview()
        let id = boardID
        _ = await run { store in try store.removeUnusedBoardAttachments(id) }
    }

    /// Legt den Zustand der Knoten einer Mindmap an und verbindet ihn mit der Fläche.
    ///
    /// - Parameters:
    ///   - board: Beschreibung der Mindmap.
    ///   - loaded: Knoten, Handschrift und erkannter Text aus der Ablage.
    /// - Returns: Zustand der Knoten.
    private func makeMind(board: NoteMetadata, loaded: MindModel.Loaded) -> MindModel {
        let mind = MindModel(board: board, loaded: loaded, service: service, now: now)
        mind.onChange = { [weak self] in
            self?.scheduleSave()
        }
        mind.onError = { [weak self] message in
            self?.errorMessage = message
        }
        mind.onTopicChange = { [weak self] old, new in
            self?.topicChanged(from: old, to: new)
        }
        return mind
    }

    /// Der Text des Themas einer Mindmap hat sich geändert: Trug die Mindmap bisher denselben Titel, folgt er dem Thema.
    ///
    /// - Parameters:
    ///   - old: bisheriger Text des Themas.
    ///   - new: neuer Text des Themas.
    func topicChanged(from old: String, to new: String) {
        guard let board, board.title == old, !new.isEmpty, new != old else {
            return
        }
        let id = boardID
        let time = now()
        Task {
            if let changed = await run({ store in try store.updateNote(id, now: time) { $0.title = new } }) {
                self.board = changed
                onBoardChange(changed)
            }
        }
    }

    /// Speichert sofort, was noch nicht gespeichert ist.
    func flush() async {
        commitPendingInput()
        await mind?.flush()
        saveTimer?.cancel()
        saveTimer = nil
        await save()
    }

    /// Plant das Speichern nach kurzer Verzögerung.
    private func scheduleSave() {
        hasChanges = true
        isDescriptionDirty = true
        saveTimer?.cancel()
        saveTimer = Task { [weak self] in
            try? await Task.sleep(for: Self.saveDelay)
            guard !Task.isCancelled else {
                return
            }
            await self?.save()
        }
    }

    /// Speichert geänderte Kacheln, Elemente und die Beschreibung; mehrere Aufrufe laufen nacheinander.
    private func save() async {
        let previous = saving
        let task = Task { [weak self] in
            await previous?.value
            await self?.performSave()
        }
        saving = task
        await task.value
    }

    /// Schreibt, was sich geändert hat.
    private func performSave() async {
        for tile in dirtyTiles.sorted() {
            dirtyTiles.remove(tile)
            if await !saveTile(tile) {
                dirtyTiles.insert(tile)
            }
        }
        await saveElements()
        if isDescriptionDirty {
            isDescriptionDirty = false
            await saveDescription()
        }
    }

    // MARK: - Ausschnitt und Kacheln

    /// Die Zeichenfläche zeigt einen anderen Ausschnitt.
    ///
    /// - Parameters:
    ///   - camera: Mitte und Zoomstufe.
    ///   - viewSize: Größe der Zeichenfläche.
    func viewportChanged(_ camera: BoardCamera, viewSize: CGSize) {
        guard camera != self.camera || viewSize != self.viewSize else {
            return
        }
        self.camera = camera
        self.viewSize = viewSize
        updateTiles()
    }

    /// Kacheln, die für den Ausschnitt geladen sein sollen.
    var wantedTiles: [TileID] {
        index.tiles(reaching: camera.loadRect(viewSize: viewSize))
    }

    /// Lädt, was in den Ausschnitt reicht, und entlädt, was weit genug weg liegt.
    func updateTiles() {
        guard isLoaded, viewSize.width > 0, viewSize.height > 0 else {
            return
        }
        let missing = wantedTiles.filter { tiles[$0] == nil && !loading.contains($0) }
        if !missing.isEmpty {
            load(missing)
        }
        let kept = Set(index.tiles(reaching: camera.keepRect(viewSize: viewSize)))
            .union(dirtyTiles).union(loading).union(pinnedTiles())
        let gone = Set(tiles.keys).subtracting(kept)
        if !gone.isEmpty {
            for tile in gone {
                tiles[tile] = nil
            }
            hideTiles(gone)
        }
    }

    /// `true`, wenn die Zeichenfläche die Striche einer Kachel abgeben darf: Sie ist entladen und hat keine ungespeicherte Änderung.
    ///
    /// - Parameter tile: Kachel.
    /// - Returns: `true`, wenn nichts verloren geht.
    func canHide(_ tile: TileID) -> Bool {
        tiles[tile] == nil && !dirtyTiles.contains(tile) && !loading.contains(tile)
    }

    /// Die Zeichenfläche hat die Striche einer Kachel aufgenommen.
    ///
    /// - Parameter tile: Kachel.
    func tileShown(_ tile: TileID) {
        tiles[tile]?.isShown = true
    }

    /// Aus der Ablage gelesene Kachel.
    private struct LoadedTile: Sendable {
        /// Kachel.
        let tile: TileID
        /// Daten der Zeichnung oder `nil`, wenn es keine gibt.
        let data: Data?
        /// Stand der Datei.
        let stamp: FileStamp?
    }

    /// Liest Kacheln im Hintergrund und gibt ihre Striche an die Zeichenfläche.
    ///
    /// - Parameter wanted: Kacheln.
    private func load(_ wanted: [TileID]) {
        loading.formUnion(wanted)
        let id = boardID
        Task { [weak self, service] in
            let loaded = (try? await service.perform { store in
                wanted.map { tile in
                    LoadedTile(tile: tile, data: (try? store.loadTileDrawing(boardID: id, tile: tile)) ?? nil, stamp: store.tileStamp(boardID: id, tile: tile))
                }
            }) ?? []
            let decoded = await Self.decode(loaded)
            self?.adopt(decoded, requested: wanted)
        }
    }

    /// Liest die Striche gelesener Kacheln abseits des Hauptthreads.
    ///
    /// - Parameter loaded: gelesene Kacheln.
    /// - Returns: Kachel, Striche in Flächenkoordinaten und Stand der Datei.
    nonisolated private static func decode(_ loaded: [LoadedTile]) async -> [(tile: TileID, strokes: [PKStroke], stamp: FileStamp?)] {
        loaded.map { item in
            (item.tile, item.data.flatMap { try? PKDrawing(data: $0) }?.strokes ?? [], item.stamp)
        }
    }

    /// Übernimmt gelesene Kacheln.
    ///
    /// - Parameters:
    ///   - decoded: gelesene Kacheln mit ihren Strichen.
    ///   - requested: alle Kacheln, die gelesen werden sollten.
    private func adopt(_ decoded: [(tile: TileID, strokes: [PKStroke], stamp: FileStamp?)], requested: [TileID]) {
        loading.subtract(requested)
        batchTiles {
            adoptTiles(decoded)
        }
        updateTiles()
    }

    /// Nimmt gelesene Kacheln in den Stand auf und gibt sie an die Zeichenfläche.
    ///
    /// - Parameter decoded: gelesene Kacheln mit ihren Strichen.
    private func adoptTiles(_ decoded: [(tile: TileID, strokes: [PKStroke], stamp: FileStamp?)]) {
        for item in decoded where tiles[item.tile] == nil {
            // Hat das Speichern die Kachel inzwischen geschrieben, gilt dessen Stand; der hier gelesene ist älter.
            tiles[item.tile] = TileState(base: item.strokes, stamp: item.stamp)
            if case .some(.none) = index.tiles[item.tile] {
                // Der Kachel fehlten die Angaben zu ihrem Inhalt (z. B. nach dem Zusammenführen einer Konfliktkopie): neu ermitteln und schreiben.
                if let summary = BoardInk.summary(of: item.strokes) {
                    index.set(item.tile, summary)
                } else {
                    index.remove(item.tile)
                }
                dirtyTiles.insert(item.tile)
                scheduleSave()
            }
            showTile(item.tile, item.strokes)
        }
    }

    /// Auf der Zeichenfläche haben sich Striche geändert.
    ///
    /// - Parameter changed: Kacheln, deren Inhalt sich geändert hat.
    func strokesChanged(in changed: Set<TileID>) {
        guard !changed.isEmpty else {
            return
        }
        for tile in changed {
            let shown = BoardInk.summary(of: strokesOfTile(tile))
            if tiles[tile]?.isShown == true {
                if let shown {
                    index.set(tile, shown)
                } else {
                    index.remove(tile)
                }
            } else if let shown {
                // In die Kachel wurde geschrieben, bevor ihr abgelegter Inhalt auf der Fläche war: beides zählt.
                if case .some(.some(let stored)) = index.tiles[tile] {
                    let bounds = stored.bounds.cgRect.union(shown.bounds.cgRect)
                    index.set(tile, TileSummary(bounds: PageFrame(bounds), strokeCount: stored.strokeCount + shown.strokeCount))
                } else if index.tiles[tile] == nil {
                    index.set(tile, shown)
                }
                if tiles[tile] == nil, !loading.contains(tile) {
                    load([tile])
                }
            }
            dirtyTiles.insert(tile)
        }
        scheduleSave()
    }

    /// Ergebnis des Schreibens einer Kachel.
    private struct SavedTile: Sendable {
        /// Zusammengeführte Zeichnung, wenn sie von der gezeigten abweicht; sonst `nil`.
        let merged: Data?
        /// Stand der Datei nach dem Schreiben; `nil`, wenn die Kachel leer ist und entfernt wurde.
        let stamp: FileStamp?
        /// Angaben zum Inhalt; `nil` bei leerer Kachel.
        let summary: TileSummary?
    }

    /// Schreibt eine Kachel.
    ///
    /// Verarbeitung: Kennt das Modell den Stand der Datei und zeigt die
    /// Fläche ihn, werden die gezeigten Striche geschrieben. Sonst – ein
    /// anderes Gerät hat die Datei geändert, oder die Kachel war noch nicht
    /// auf der Fläche – werden die Stände strichweise zusammengeführt:
    /// Eigene Änderungen bleiben, fremde kommen hinzu.
    ///
    /// - Parameter tile: Kachel.
    /// - Returns: `true`, wenn geschrieben wurde.
    private func saveTile(_ tile: TileID) async -> Bool {
        let known = tiles[tile]
        let local = strokesOfTile(tile)
        let localData = PKDrawing(strokes: local).dataRepresentation()
        let localSummary = BoardInk.summary(of: local)
        let isShown = known?.isShown == true
        let shownBase = isShown ? PKDrawing(strokes: known?.base ?? []).dataRepresentation() : nil
        let knownStamp = known?.stamp
        let id = boardID
        let saved = await run { store -> SavedTile in
            let current = store.tileStamp(boardID: id, tile: tile)
            var content = localData
            var summary = localSummary
            var merged: Data?
            if !isShown || current != knownStamp {
                let remote = (try store.loadTileDrawing(boardID: id, tile: tile)).flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
                let base = shownBase.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
                let result = DrawingMerger.merge(base: base, local: (try? PKDrawing(data: localData)) ?? PKDrawing(), remote: remote)
                content = result.dataRepresentation()
                summary = BoardInk.summary(of: result.strokes)
                if !DrawingMerger.isSame(result, (try? PKDrawing(data: localData)) ?? PKDrawing()) {
                    merged = content
                }
            }
            if let summary {
                try store.saveTile(content, summary: summary, boardID: id, tile: tile)
            } else {
                try store.removeTile(boardID: id, tile: tile)
            }
            return SavedTile(merged: merged, stamp: store.tileStamp(boardID: id, tile: tile), summary: summary)
        }
        guard let saved else {
            return false
        }
        let written = saved.merged.flatMap { try? PKDrawing(data: $0) }?.strokes ?? local
        if let summary = saved.summary {
            index.set(tile, summary)
            tiles[tile] = TileState(base: written, stamp: saved.stamp, isShown: isShown && saved.merged == nil)
        } else {
            index.remove(tile)
            tiles[tile] = nil
        }
        if saved.merged != nil || (!isShown && saved.summary != nil) {
            mergeTile(tile, local, written)
        }
        return true
    }

    // MARK: - Textfelder und Bilder

    /// Übernimmt die Elemente, wie die Zeichenfläche sie nach einer Änderung zeigt.
    ///
    /// - Parameter shown: alle Elemente der Fläche in Zeichenreihenfolge.
    func updateElements(_ shown: [PageElement]) {
        let time = now()
        var previous: [UUID: BoardElement] = [:]
        for element in elements where previous[element.id] == nil {
            previous[element.id] = element
        }
        var result: [BoardElement] = []
        var changed = false
        for element in shown {
            if let old = previous.removeValue(forKey: element.id), old.element == element {
                result.append(old)
            } else {
                result.append(BoardElement(element: element, modifiedAt: time))
                dirtyElements.insert(element.id)
                removedElements.remove(element.id)
                changed = true
            }
        }
        for id in previous.keys {
            removedElements.insert(id)
            dirtyElements.remove(id)
            changed = true
        }
        guard changed || result.map(\.id) != elements.map(\.id) else {
            return
        }
        elements = result
        scheduleSave()
    }

    /// Schreibt geänderte Elemente und löscht die Dateien entfernter Elemente.
    private func saveElements() async {
        let changed = elements.filter { dirtyElements.contains($0.id) }
        let removed = removedElements
        guard !changed.isEmpty || !removed.isEmpty else {
            return
        }
        dirtyElements = []
        removedElements = []
        let id = boardID
        let done: Bool? = await run { store in
            for element in changed {
                try store.saveBoardElement(element, boardID: id)
            }
            for elementID in removed {
                try store.removeBoardElement(elementID, boardID: id)
            }
            return true
        }
        if done == nil {
            dirtyElements.formUnion(changed.map(\.id))
            removedElements.formUnion(removed)
        }
    }

    /// Legt ein Bild als Anhang der Fläche ab.
    ///
    /// - Parameter data: Bilddaten (JPEG, PNG, HEIC …).
    /// - Returns: Dateiname im Anhangsordner und das Bild, oder `nil`, wenn die Daten kein Bild sind oder das Speichern fehlschlug.
    func addImage(_ data: Data) async -> (name: String, image: UIImage)? {
        guard let image = UIImage(data: data) else {
            errorMessage = String(localized: "Diese Datei ist kein Bild, das Schreibwerk lesen kann.")
            return nil
        }
        let id = boardID
        let stored = image.jpegData(compressionQuality: 0.85) ?? data
        guard let name = await run({ store in try store.addBoardAttachment(stored, fileExtension: "jpg", boardID: id) }) else {
            return nil
        }
        images[name] = image
        return (name, image)
    }

    // MARK: - Beschreibung

    /// Schreibt belegten Bereich und Änderungszeit in die Beschreibung und meldet sie der Bibliothek.
    private func saveDescription() async {
        let id = boardID
        let time = now()
        let area = occupied.map(PageFrame.init)
        if let changed = await run({ store in try store.updateNote(id, now: time) { $0.occupied = area } }) {
            board = changed
            onBoardChange(changed)
        } else {
            isDescriptionDirty = true
        }
    }

    /// Ändert den Hintergrund der Fläche.
    ///
    /// - Parameter style: blank, Punkte oder Karos.
    func setBackground(_ style: PaperStyle) async {
        guard isLoaded, style != background else {
            return
        }
        let id = boardID
        let time = now()
        if let changed = await run({ store in try store.updateNote(id, now: time) { $0.defaultPaper.style = style } }) {
            board = changed
            hasChanges = true
            onBoardChange(changed)
        }
    }

    // MARK: - Suche

    /// Entfernt die Fundstellen der Suche von der Fläche.
    func clearMarks() {
        guard !marks.isEmpty else {
            return
        }
        marks = []
        marksVersion += 1
    }

    // MARK: - Vorschau und Export

    /// Liest alles, was zum Zeichnen des belegten Bereichs nötig ist.
    ///
    /// - Returns: Eingabe für `BoardRenderer` oder `nil`, wenn die Fläche leer ist oder das Lesen fehlschlug.
    func renderInput() async -> BoardRenderInput? {
        guard let occupied else {
            return nil
        }
        let id = boardID
        let listed = index.tiles.keys.sorted()
        let pieces = await run { store in
            listed.compactMap { tile -> BoardRenderInput.Tile? in
                guard let data = (try? store.loadTileDrawing(boardID: id, tile: tile)) ?? nil else {
                    return nil
                }
                return BoardRenderInput.Tile(tile: tile, drawing: data)
            }
        }
        guard let pieces else {
            return nil
        }
        return BoardRenderInput(
            style: background, occupied: occupied, tiles: pieces, elements: elements.map(\.element), images: images, mind: mind?.renderInput
        )
    }

    /// Schreibt das Vorschaubild für die Bibliothek: den belegten Bereich; eine leere Fläche hat keines.
    private func writePreview() async {
        let id = boardID
        guard let input = await renderInput(), let data = BoardRenderer.previewData(input) else {
            _ = await run { store in try store.removeBoardPreview(id) }
            return
        }
        _ = await run { store in try store.saveBoardPreview(data, boardID: id) }
    }

    /// Exportiert den belegten Bereich als PDF-Datei.
    ///
    /// - Returns: Adresse der Datei; `nil`, wenn die Fläche leer ist (mit Meldung) oder der Export fehlschlug.
    func exportPDF() async -> URL? {
        guard isLoaded, !isExporting else {
            return nil
        }
        isExporting = true
        defer { isExporting = false }
        await flush()
        guard occupied != nil else {
            errorMessage = String(localized: "Dieses Whiteboard ist leer. Es gibt nichts zu exportieren.")
            return nil
        }
        guard let input = await renderInput() else {
            return nil
        }
        do {
            return try BoardRenderer.write(input, title: board?.title ?? "")
        } catch {
            errorMessage = ErrorText.message(for: error)
            return nil
        }
    }
}
