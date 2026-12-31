//
//  BoardModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 15.12.2026 (v0.2.5: Mindmap – Knoten zählen zum belegten Bereich, zu Vorschau, Export und Fundstellen)
//  Geändert: 17.12.2026 (v0.3.2: laufender Abgleich mit anderen Geräten, „noch nicht geladen“, woanders gelöscht)
//  Geändert: 18.12.2026 (v0.3.5: Miniatur der kleinen Übersicht, kurz nach einer Änderung und nie während des Schreibens)
//  Geändert: 19.12.2026 (v0.4.1: vermerkt entfernte Striche je Kachel, wendet den Vermerk beim Zusammenführen und Laden an, SW-47)
//  Geändert: 22.12.2026 (v0.5.2: merkt den Ausschnitt laufend, Fortsetzen nach dem Start, SW-56)
//  Geändert: 25.12.2026 (v0.6.1: Zustand „nicht lesbar“ je Kachel – nie überschreiben, nie entfernen, eigene Striche zurückhalten, SW-74)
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
//  (`DrawingMerger`).
//
//  Abgleich (seit 0.3.2): Solange die Fläche sichtbar ist, prüft das Modell
//  in Abständen die Stände der Ablage und übernimmt, was ein anderes Gerät
//  geändert hat – Kacheln strichweise, Elemente und Knoten je Stück. Was
//  noch nicht geladen ist, gilt nicht als leer.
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
    /// Stand einer geladenen Kachel.
    struct TileState {
        /// Striche der Datei, wie sie zuletzt gelesen oder geschrieben wurden (Flächenkoordinaten).
        var base: [PKStroke]
        /// Stand der Datei zu diesem Zeitpunkt; `nil`, wenn es keine gab.
        var stamp: FileStamp?
        /// `true`, sobald die Zeichenfläche die Striche aufgenommen hat.
        var isShown = false
        /// `true`, wenn sich die abgelegte Handschrift der Kachel auf diesem Gerät nicht lesen lässt (SW-74): Die Datei wird
        /// nie geschrieben und nie entfernt. Die Fläche zeigt für die Kachel nur eigene Striche, die das Gerät zurückhält.
        var isUnreadable = false
    }

    /// Kacheln, für die das Gerät eigene Striche zurückhält, weil ihre abgelegte Handschrift nicht lesbar ist oder war (SW-74).
    @ObservationIgnored private var heldTiles: Set<TileID> = []
    /// `true`, sobald in diesem Dokument einmal gemeldet wurde, dass Handschrift nicht lesbar ist.
    @ObservationIgnored private var hasReportedUnreadable = false

    /// Merkmale der Striche je Kachel, wie die Fläche sie zuletzt zeigte – Vergleichsstand für den Vermerk entfernter Striche.
    @ObservationIgnored private var shownKeys: [TileID: Set<String>] = [:]

    /// Kennung der Fläche.
    let boardID: UUID
    /// Zugang zur Ablage.
    @ObservationIgnored let service: LibraryService
    /// Kennung, unter der dieses Modell schreibt; daran erkennt der Abgleich eigene Stände wieder.
    @ObservationIgnored let writer = UUID()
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
    /// `true`, solange Inhalt der Fläche auf diesem Gerät noch nicht geladen ist: Die Ansicht zeigt „Wird geladen …“ und nimmt keine Eingabe an.
    private(set) var isWaitingForStorage = false
    /// `true`, wenn die App das Dokument nach dem Start von selbst wieder öffnet; gibt es es nicht mehr, ist das kein Fehler.
    @ObservationIgnored var isResumed = false
    /// `true`, wenn es das Dokument, mit dem die App fortsetzen wollte, nicht mehr gibt oder es im Papierkorb liegt.
    private(set) var isResumeMissing = false
    /// Geplantes Merken des Ausschnitts.
    @ObservationIgnored private var cameraTask: Task<Void, Never>?
    /// `true`, wenn die Fläche auf einem anderen Gerät gelöscht wurde; hier wird dann nichts mehr geschrieben.
    private(set) var isGone = false
    /// Kacheln im Ausschnitt, deren Zeichnung noch nicht geladen ist.
    @ObservationIgnored private var pendingTiles: Set<TileID> = []
    /// Stand eines anderen Geräts je Kachel, der in der nächsten Schreibpause auf die Fläche kommt.
    @ObservationIgnored private var incoming: [TileID: (strokes: [PKStroke], stamp: FileStamp?)] = [:]
    /// Stände der Dateien der Fläche beim letzten Abgleich.
    @ObservationIgnored private var knownStamps: [String: FileStamp]?
    /// Prüfung der Ablage nach dem Öffnen und bei der Rückkehr in die App (SW-83).
    @ObservationIgnored private let check: StorageCheck
    /// `true`, wenn der gelesene Stand noch nicht übernommen werden konnte, weil gerade ein Element oder Knoten bearbeitet wird.
    @ObservationIgnored private var isAdoptionPending = false
    /// Zeitpunkt der letzten Änderung auf diesem Gerät seit dem Öffnen; er entscheidet, ob eine Löschung woanders gilt.
    @ObservationIgnored private var changedAt: Date?
    /// Wartezeit bis zum Speichern: kurz nach der letzten Änderung, spätestens nach 15 Sekunden.
    @ObservationIgnored private var saveDelay = SaveDelay()
    /// Geplanter erneuter Versuch nach „noch nicht geladen“.
    @ObservationIgnored private let retry: RetryLater
    /// `true`, solange ein Abgleich läuft.
    @ObservationIgnored private var isSyncing = false
    /// `true`, nachdem die Fläche geschlossen wurde.
    @ObservationIgnored private var isClosed = false
    /// Meldet, ob gerade ein Textfeld oder Bild gewählt ist; dann warten fremde Änderungen an den Elementen.
    @ObservationIgnored var isElementSelected: () -> Bool = { false }
    /// Wartendes Speichern.
    @ObservationIgnored private var saveTimer: Task<Void, Never>?
    /// Verkleinertes Bild des belegten Bereichs für die kleine Übersicht.
    let miniature = BoardMiniature()
    /// Meldet, ob gerade geschrieben wird; dann wird die Miniatur nicht neu gezeichnet.
    @ObservationIgnored var isWriting: () -> Bool = { false }
    /// Wartendes oder laufendes Zeichnen der Miniatur.
    @ObservationIgnored private var miniatureTask: Task<Void, Never>?
    /// Wartezeit nach einer Änderung, bevor die Miniatur neu gezeichnet wird; auch der Abstand der Versuche, solange geschrieben wird.
    @ObservationIgnored private let miniatureDelay: Duration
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
    ///   - timing: Zeitwerte.
    ///   - miniatureDelay: Wartezeit, bevor die Miniatur neu gezeichnet wird; Tests übergeben eine kürzere.
    ///   - onBoardChange: wird mit der geänderten Beschreibung aufgerufen.
    init(
        boardID: UUID,
        service: LibraryService,
        defaults: UserDefaults = .standard,
        searchQuery: String? = nil,
        now: @escaping () -> Date = Date.init,
        timing: StorageTiming = .standard,
        miniatureDelay: Duration = .milliseconds(900),
        onBoardChange: @escaping (NoteMetadata) -> Void = { _ in }
    ) {
        self.miniatureDelay = miniatureDelay
        check = StorageCheck(timing: timing)
        retry = RetryLater(after: timing.retry)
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
    ///
    /// - Parameter covered: von Leisten bedeckte Ränder der Ansicht.
    /// - Returns: Zoomstufe; sie liegt immer unter „Alles zeigen“ (SW-86).
    func minimumZoom(covered: BoardEdges) -> Double {
        BoardCamera.minimumZoom(occupied: occupied, viewSize: viewSize, covered: covered)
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
            return try await service.perform(as: writer, work)
        } catch where StorageError.isNotLoaded(error) {
            // Kein Fehler: Der Stand der Ablage ist auf diesem Gerät noch nicht geladen. Es wird erneut versucht.
            if !isLoaded {
                isWaitingForStorage = true
            }
            scheduleRetry()
            return nil
        } catch {
            errorMessage = ErrorText.message(for: error)
            return nil
        }
    }

    /// Plant einen erneuten Versuch, nachdem ein Zugriff am noch nicht geladenen Stand der Ablage scheiterte.
    private func scheduleRetry() {
        guard !isClosed else {
            return
        }
        retry.schedule { [weak self] in
            await self?.retryPending()
        }
    }

    /// Versucht erneut, was am noch nicht geladenen Stand der Ablage scheiterte: Öffnen, Kacheln laden, Speichern.
    func retryPending() async {
        guard !isClosed else {
            return
        }
        guard isLoaded else {
            await open()
            return
        }
        pendingTiles = []
        updateTiles()
        if loading.isEmpty {
            updateWaiting()
        }
        await mind?.retrySave()
        if !dirtyTiles.isEmpty || !dirtyElements.isEmpty || !removedElements.isEmpty || isDescriptionDirty {
            await save()
        }
    }

    /// Wartet einen geplanten erneuten Versuch ab (für Tests).
    func waitForRetry() async {
        await retry.wait()
    }

    /// Setzt die Anzeige „Wird geladen …“ nach dem, was noch fehlt.
    private func updateWaiting() {
        let waiting = isLoaded && !pendingTiles.isEmpty
        if waiting != isWaitingForStorage {
            isWaitingForStorage = waiting
        }
    }

    /// Hält einen Vorgang des Abgleichs im Abgleichprotokoll fest.
    ///
    /// - Parameters:
    ///   - result: „übernommen“, „zusammengeführt“, „verworfen“ oder „eigener Stand geschrieben“.
    ///   - file: Pfad der Datei relativ zum Ordner der Fläche.
    ///   - detail: weitere Angabe.
    private func logDecision(_ result: String, file: String, detail: String? = nil) {
        guard let log = service.log, log.isEnabled else {
            return
        }
        log.decision(result, at: service.paths.board(boardID).appendingPathComponent(file), detail: detail)
    }

    /// Liest ein Bild der Fläche und unterscheidet „noch nicht geladen“ von „nicht lesbar“.
    ///
    /// - Parameters:
    ///   - name: Dateiname im Anhangsordner.
    ///   - store: Ablage.
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Bilddaten oder `nil`, wenn die Datei fehlt oder nicht lesbar ist.
    /// - Throws: `StorageError.notLoaded`, wenn die Datei noch nicht geladen ist.
    nonisolated private static func attachment(_ name: String, _ store: LibraryStore, _ boardID: UUID) throws -> Data? {
        do {
            return try store.loadBoardAttachment(name, boardID: boardID)
        } catch where StorageError.isNotLoaded(error) {
            throw error
        } catch {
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
        /// `true`, wenn sicher kein Vorschaubild abgelegt ist (nicht nur keines geladen).
        let isPreviewMissing: Bool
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
            // Zuerst die Ordner der Fläche auffrischen: Gezeigt wird, was dort jetzt liegt.
            _ = try? store.boardStamps(id)
            let elements = try store.loadBoardElements(id)
            var images: [String: Data] = [:]
            for name in elements.compactMap(\.element.attachment) {
                images[name] = try Self.attachment(name, store, id)
            }
            return Opened(
                board: board, index: try store.loadBoardIndex(id), elements: elements, images: images,
                marks: try store.boardMarks(for: terms, boardID: id),
                mind: board.kind == .mindmap ? try MindModel.read(store, boardID: id, terms: terms) : nil,
                isPreviewMissing: store.isBoardPreviewMissing(id)
            )
        }
        if isResumed, opened == nil ? !isWaitingForStorage : opened?.board.isTrashed == true {
            errorMessage = nil
            isResumeMissing = true
            return
        }
        guard let opened, !isLoaded else {
            return
        }
        // Ohne bekannte Stände vergleicht die Prüfung nach dem Öffnen den ganzen Inhalt.
        knownStamps = nil
        board = opened.board
        index = opened.index
        // Hält das Gerät eigene Striche für eine Kachel zurück, die es in der Ablage nicht mehr gibt, wird die Kachel
        // geführt: Beim Laden kommen die Striche auf die Fläche und in die Ablage (SW-74).
        for unit in service.heldInk?.units(document: boardID) ?? [] {
            guard let tile = RemovalLedger.tile(ofUnit: unit), index.tiles[tile] == nil else {
                continue
            }
            if let summary = BoardInk.summary(of: InkHold.strokes(service.heldInk, document: boardID, unit: unit)) {
                index.set(tile, summary)
            }
        }
        elements = opened.elements
        images = opened.images.compactMapValues { UIImage(data: $0) }
        elementsVersion += 1
        if let loaded = opened.mind {
            mind = makeMind(board: opened.board, loaded: loaded)
            // Eine Mindmap ist nie leer: Sie bekommt ihr Vorschaubild auch dann, wenn sie nur angesehen wurde –
            // aber nur, wenn es sicher fehlt. Ein noch nicht geladenes Vorschaubild ist kein Anlass zu schreiben.
            hasChanges = opened.isPreviewMissing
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
        isWaitingForStorage = false
        updateTiles()
        scheduleMiniature()
    }

    /// Speichert alles, schreibt das Vorschaubild, räumt unbenutzte Bilder ab und merkt den Ausschnitt.
    func close() async {
        isClosed = true
        miniatureTask?.cancel()
        miniatureTask = nil
        stopChecking()
        retry.cancel()
        guard isLoaded else {
            return
        }
        await flush()
        // Nichts schreiben, was auf einem unvollständigen Stand beruht oder eine woanders gelöschte Fläche in Teilen wieder anlegt.
        guard hasChanges, !isGone, !isWaitingForStorage else {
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
        let mind = MindModel(board: board, loaded: loaded, service: service, writer: writer, now: now)
        mind.onChange = { [weak self] in
            self?.scheduleSave()
        }
        mind.onError = { [weak self] message in
            self?.errorMessage = message
        }
        mind.onRetryNeeded = { [weak self] in
            self?.scheduleRetry()
        }
        mind.onAdopt = { [weak self] in
            self?.mindAdopted()
        }
        mind.onUnreadable = { [weak self] in
            self?.reportUnreadable()
        }
        if !mind.unreadableInks.isEmpty {
            reportUnreadable()
        }
        mind.canSave = { [weak self] in
            await self?.ensurePresent() ?? false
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
        rememberCamera()
        await mind?.flush()
        saveTimer?.cancel()
        saveTimer = nil
        await save()
    }

    /// Plant das Speichern nach kurzer Verzögerung.
    private func scheduleSave() {
        hasChanges = true
        changedAt = now()
        isDescriptionDirty = true
        saveTimer?.cancel()
        let delay = saveDelay.noteChange(at: ProcessInfo.processInfo.systemUptime)
        saveTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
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
        let isDirty = !dirtyTiles.isEmpty || !dirtyElements.isEmpty || !removedElements.isEmpty || isDescriptionDirty
        guard isDirty, await ensurePresent() else {
            return
        }
        saveDelay.noteSaved()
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
        scheduleMiniature()
        adoptPending()
    }

    // MARK: - Miniatur der Übersicht

    /// Plant das Zeichnen der Miniatur kurz nach einer Änderung; eine weitere Änderung schiebt es hinaus.
    ///
    /// Solange geschrieben wird, wird nichts gezeichnet und in Abständen erneut versucht.
    func scheduleMiniature() {
        guard !isClosed else {
            return
        }
        miniatureTask?.cancel()
        miniatureTask = Task { [weak self, miniatureDelay] in
            try? await Task.sleep(for: miniatureDelay)
            guard !Task.isCancelled, let self else {
                return
            }
            if await self.refreshMiniature() == .postponed, !Task.isCancelled {
                self.scheduleMiniature()
            }
        }
    }

    /// Wartet das geplante Zeichnen der Miniatur ab (für Tests).
    func waitForMiniature() async {
        await miniatureTask?.value
    }

    /// Bringt die Miniatur auf den gespeicherten Stand der Fläche.
    ///
    /// - Returns: ob die Miniatur auf dem Stand ist oder das Zeichnen aufgeschoben wurde.
    @discardableResult
    func refreshMiniature() async -> BoardMiniature.Outcome {
        guard isLoaded, !isGone else {
            return .done
        }
        guard let occupied else {
            miniature.clear()
            return .done
        }
        let id = boardID
        let service = service
        let source = BoardMiniature.Source(
            stamps: { tiles in
                let found = try? await service.perform { store in
                    tiles.map { store.tileStamp(boardID: id, tile: $0) }
                }
                var stamps: [TileID: FileStamp] = [:]
                for (tile, stamp) in zip(tiles, found ?? []) {
                    stamps[tile] = stamp
                }
                return stamps
            },
            drawing: { tile in
                // Ohne Auffrischen: Die Miniatur zeigt, was auf dem Gerät liegt; Neues meldet der Abgleich.
                try? await service.perform { store in try store.loadTileDrawing(boardID: id, tile: tile) }
            }
        )
        return await miniature.refresh(
            occupied: occupied, tiles: index.tiles.keys.sorted(),
            overlay: { [weak self] in
                BoardMiniature.Overlay(elements: self?.elements.map(\.element) ?? [], images: self?.images ?? [:], mind: self?.mind?.renderInput)
            },
            source: source, isBusy: isWriting
        )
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
        guard cameraTask == nil else {
            return
        }
        // Gebündelt und ohne auf das Schließen zu warten: Nach einem Neustart geht es an derselben Stelle weiter (SW-56).
        cameraTask = Task { [weak self] in
            try? await Task.sleep(for: ResumeStore.delay)
            self?.cameraTask = nil
            self?.rememberCamera()
        }
    }

    /// Merkt den gezeigten Ausschnitt in den Einstellungen des Geräts.
    private func rememberCamera() {
        if isLoaded, viewSize.width > 0 {
            defaults.set(camera.text, forKey: cameraKey)
        }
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
        let missing = wantedTiles.filter { tiles[$0] == nil && !loading.contains($0) && !pendingTiles.contains($0) }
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
        shownKeys[tile] = DrawingMerger.keys(strokesOfTile(tile))
    }

    /// Der Nutzer hat Striche geändert: vermerkt je Gerät, was er dabei entfernt oder zurückgeholt hat (SW-47).
    ///
    /// Nur für Änderungen des Nutzers (Schreiben, Radieren, Auswahl, Rückgängig, Wiederholen) – nicht, wenn
    /// der Stand eines anderen Geräts auf die Fläche kommt. Für eine Kachel, deren abgelegter Inhalt noch nicht
    /// auf der Fläche ist, gilt nichts als entfernt.
    ///
    /// - Parameter changed: Kacheln, deren Inhalt der Nutzer geändert hat.
    func noteRemovals(in changed: Set<TileID>) {
        guard let ledger = service.removalLedger else {
            return
        }
        for tile in changed {
            let after = DrawingMerger.keys(strokesOfTile(tile))
            let before = tiles[tile]?.isShown == true ? shownKeys[tile] ?? [] : []
            ledger.note(before: before, after: after, document: boardID, unit: RemovalLedger.unit(tile: tile))
            if tiles[tile]?.isShown == true {
                shownKeys[tile] = after
            }
        }
    }

    /// Merkmale der Striche, die der Nutzer in einer Kachel auf diesem Gerät entfernt hat.
    ///
    /// - Parameter tile: Kachel.
    /// - Returns: Merkmale; leer ohne Vermerk.
    func removedStrokeKeys(in tile: TileID) -> Set<String> {
        service.removalLedger?.removed(document: boardID, unit: RemovalLedger.unit(tile: tile)) ?? []
    }

    /// Aus der Ablage gelesene Kachel.
    private struct LoadedTile: Sendable {
        /// Kachel.
        let tile: TileID
        /// Daten der Zeichnung oder `nil`, wenn es keine gibt.
        let data: Data?
        /// Stand der Datei.
        let stamp: FileStamp?
        /// `true`, wenn die Zeichnung auf diesem Gerät noch nicht geladen ist.
        var isPending = false
        /// Eigene Striche, die das Gerät für die Kachel zurückhält, oder `nil`.
        var held: Data?
    }

    /// Gelesene Kachel mit ihren Strichen.
    struct DecodedTile {
        /// Kachel.
        let tile: TileID
        /// Striche der Datei in Flächenkoordinaten; leer, wenn es keine gibt oder sie nicht lesbar ist.
        let strokes: [PKStroke]
        /// Stand der Datei.
        let stamp: FileStamp?
        /// `true`, wenn es eine Zeichnung gibt, die sich auf diesem Gerät nicht lesen lässt – das ist nicht „leer“.
        var isUnreadable = false
        /// Eigene Striche, die das Gerät für die Kachel zurückhält.
        var held: [PKStroke] = []
    }

    /// Liest Kacheln im Hintergrund und gibt ihre Striche an die Zeichenfläche.
    ///
    /// - Parameter wanted: Kacheln.
    private func load(_ wanted: [TileID]) {
        loading.formUnion(wanted)
        let id = boardID
        Task { [weak self, service] in
            let loaded = (try? await service.perform { store in
                wanted.map { tile in Self.read(tile, store, id) }
            }) ?? []
            let decoded = await Self.decode(loaded.filter { !$0.isPending })
            self?.adopt(decoded, requested: wanted, pending: Set(loaded.filter(\.isPending).map(\.tile)))
        }
    }

    /// Liest die Zeichnung einer Kachel und hält fest, wenn sie auf diesem Gerät noch nicht geladen ist.
    ///
    /// - Parameters:
    ///   - tile: Kachel.
    ///   - store: Ablage.
    ///   - boardID: Kennung der Fläche.
    ///   - refreshing: `true` frischt den Ordner der Kachel vorher auf; `false` für das Vorschaubild über alle Kacheln.
    /// - Returns: gelesene Kachel samt dem, was das Gerät für sie zurückhält; ob die Zeichnung lesbar ist, zeigt erst `decode`.
    nonisolated private static func read(_ tile: TileID, _ store: LibraryStore, _ boardID: UUID, refreshing: Bool = true) -> LoadedTile {
        do {
            // Eine Kachel, die auf die Fläche kommt, ist „im Blick“: Ihr Ordner wird vorher aufgefrischt.
            if refreshing {
                try store.refreshTile(boardID: boardID, tile: tile)
            }
            let data = try store.loadTileDrawing(boardID: boardID, tile: tile)
            return LoadedTile(
                tile: tile, data: data, stamp: store.tileStamp(boardID: boardID, tile: tile),
                held: store.heldInk?.held(document: boardID, unit: RemovalLedger.unit(tile: tile))
            )
        } catch {
            return LoadedTile(tile: tile, data: nil, stamp: store.tileStamp(boardID: boardID, tile: tile), isPending: StorageError.isNotLoaded(error))
        }
    }

    /// Liest die Striche gelesener Kacheln abseits des Hauptthreads.
    ///
    /// - Parameter loaded: gelesene Kacheln.
    /// - Returns: Kachel, Striche in Flächenkoordinaten und Stand der Datei; eine Zeichnung, die sich nicht lesen lässt,
    ///   gilt nicht als leer, sondern als nicht lesbar (SW-74).
    nonisolated private static func decode(_ loaded: [LoadedTile]) async -> [DecodedTile] {
        loaded.map { item in
            let drawing = item.data.map { InkHold.drawing($0) }
            let held = item.held.flatMap { try? PKDrawing(data: $0) }?.strokes ?? []
            if case .some(.none) = drawing {
                return DecodedTile(tile: item.tile, strokes: [], stamp: item.stamp, isUnreadable: true, held: held)
            }
            return DecodedTile(tile: item.tile, strokes: (drawing ?? nil)?.strokes ?? [], stamp: item.stamp, held: held)
        }
    }

    /// Übernimmt gelesene Kacheln.
    ///
    /// - Parameters:
    ///   - decoded: gelesene Kacheln mit ihren Strichen.
    ///   - requested: alle Kacheln, die gelesen werden sollten.
    ///   - pending: Kacheln, deren Zeichnung noch nicht geladen ist; sie bleiben ungeladen und werden erneut versucht.
    private func adopt(_ decoded: [DecodedTile], requested: [TileID], pending: Set<TileID>) {
        loading.subtract(requested)
        pendingTiles = pendingTiles.subtracting(requested).union(pending)
        updateWaiting()
        if !pending.isEmpty {
            scheduleRetry()
        }
        batchTiles {
            adoptTiles(decoded)
        }
        updateTiles()
    }

    /// Nimmt gelesene Kacheln in den Stand auf und gibt sie an die Zeichenfläche.
    ///
    /// - Parameter decoded: gelesene Kacheln mit ihren Strichen.
    private func adoptTiles(_ decoded: [DecodedTile]) {
        for item in decoded where tiles[item.tile] == nil {
            let removed = removedStrokeKeys(in: item.tile)
            // Eigene Striche, die das Gerät zurückhält; was die Fläche davon schon zeigt, kommt nicht doppelt.
            let onCanvas = item.held.isEmpty ? [] : DrawingMerger.keys(strokesOfTile(item.tile))
            let held = DrawingMerger.dropping(removed, from: item.held).filter { !onCanvas.contains(DrawingMerger.key($0)) }
            if item.held.isEmpty {
                heldTiles.remove(item.tile)
            } else {
                heldTiles.insert(item.tile)
            }
            if item.isUnreadable {
                // Nicht lesbar ist nicht leer: Die Kachel wird geführt, aber nie geschrieben und nie entfernt.
                tiles[item.tile] = TileState(base: [], stamp: item.stamp, isUnreadable: true)
                noteUnreadable(item.tile, held: item.held.count)
                showTile(item.tile, held)
                continue
            }
            // Hat das Speichern die Kachel inzwischen geschrieben, gilt dessen Stand; der hier gelesene ist älter.
            tiles[item.tile] = TileState(base: item.strokes, stamp: item.stamp)
            // Führt die Ablage einen Strich wieder, den der Nutzer hier entfernt hat, bleibt er entfernt; die Kachel wird neu geschrieben.
            var shown = DrawingMerger.dropping(removed, from: item.strokes)
            if !item.held.isEmpty {
                // Die Kachel ist lesbar: Zurückgehaltenes kommt dazu und wird geschrieben.
                let known = DrawingMerger.keys(shown)
                shown += held.filter { !known.contains(DrawingMerger.key($0)) }
                logDecision("zusammengeführt", file: StoragePaths.tilesDirectory + "/" + item.tile.name + "/" + StoragePaths.drawingFile)
                dirtyTiles.insert(item.tile)
                scheduleSave()
            }
            if shown.count != item.strokes.count, item.held.isEmpty {
                logDecision("bereinigt", file: StoragePaths.tilesDirectory + "/" + item.tile.name + "/" + StoragePaths.drawingFile)
                dirtyTiles.insert(item.tile)
                scheduleSave()
            }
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
            showTile(item.tile, shown)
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
            if tiles[tile]?.isUnreadable == true {
                // Nicht lesbar: Am Verzeichnis ändert sich nichts; die Striche hält das Speichern auf dem Gerät zurück.
                dirtyTiles.insert(tile)
                continue
            }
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
        /// `true`, wenn in der Ablage ein Stand liegt, der sich nicht lesen lässt: Es wurde nichts geschrieben.
        var isUnreadable = false
    }

    /// Vermerkt im Abgleichprotokoll, dass die Handschrift einer Kachel nicht lesbar ist, und meldet es einmal je Dokument.
    ///
    /// - Parameters:
    ///   - tile: Kachel.
    ///   - held: Anzahl der eigenen Striche, die das Gerät zurückhält.
    private func noteUnreadable(_ tile: TileID, held: Int) {
        logDecision(
            "nicht lesbar", file: StoragePaths.tilesDirectory + "/" + tile.name + "/" + StoragePaths.drawingFile,
            detail: "zurückgehaltene eigene Striche: \(held)"
        )
        reportUnreadable()
    }

    /// Meldet einmal je Dokument, dass ein Teil der Handschrift auf diesem Gerät nicht gelesen werden kann.
    func reportUnreadable() {
        guard !hasReportedUnreadable else {
            return
        }
        hasReportedUnreadable = true
        errorMessage = String(localized: "Ein Teil der Handschrift kann auf diesem Gerät nicht gelesen werden. Er bleibt unverändert erhalten.")
    }

    /// Hält die eigenen Striche einer Kachel auf dem Gerät zurück; ohne Striche wird die Kachel freigegeben.
    ///
    /// - Parameters:
    ///   - strokes: eigene Striche, die noch nicht in der Ablage stehen.
    ///   - tile: Kachel.
    private func holdOwn(_ strokes: [PKStroke], in tile: TileID) {
        InkHold.keep(strokes, service.heldInk, document: boardID, unit: RemovalLedger.unit(tile: tile))
        if strokes.isEmpty {
            heldTiles.remove(tile)
        } else {
            heldTiles.insert(tile)
        }
    }

    /// Sperrt eine Kachel, deren Stand in der Ablage sich nicht mehr lesen lässt.
    ///
    /// Verarbeitung: Die Datei bleibt, wie sie ist. Eigene Striche, die noch
    /// nicht in der Ablage stehen, hält das Gerät zurück; die Fläche zeigt für
    /// die Kachel nur noch sie.
    ///
    /// - Parameters:
    ///   - tile: Kachel.
    ///   - stamp: Stand der Datei.
    ///   - local: Striche, die die Fläche zur Kachel zeigt.
    ///   - base: Striche des zuletzt bekannten lesbaren Stands.
    private func lock(_ tile: TileID, stamp: FileStamp?, local: [PKStroke], base: [PKStroke]) {
        let own = DrawingMerger.own(of: local, beyond: base)
        tiles[tile] = TileState(base: [], stamp: stamp, isShown: true, isUnreadable: true)
        dirtyTiles.remove(tile)
        holdOwn(own, in: tile)
        noteUnreadable(tile, held: own.count)
        if own.count != local.count {
            mergeTile(tile, local, own)
        }
    }

    /// Gibt die zurückgehaltenen Striche einer Kachel frei, sobald die Ablage sie alle führt.
    ///
    /// - Parameters:
    ///   - tile: Kachel.
    ///   - written: Striche, wie sie jetzt in der Datei stehen.
    private func releaseHeld(in tile: TileID, written: [PKStroke]) {
        let unit = RemovalLedger.unit(tile: tile)
        let held = DrawingMerger.dropping(removedStrokeKeys(in: tile), from: InkHold.strokes(service.heldInk, document: boardID, unit: unit))
        if DrawingMerger.keys(held).isSubset(of: DrawingMerger.keys(written)) {
            InkHold.release(service.heldInk, document: boardID, unit: unit)
            heldTiles.remove(tile)
        } else {
            // Die Fläche hatte das Zurückgehaltene noch nicht aufgenommen: Es bleibt liegen und wird beim nächsten Speichern geschrieben.
            dirtyTiles.insert(tile)
            scheduleSave()
        }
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
        if known?.isUnreadable == true {
            // Nicht Lesbares wird nie überschrieben (SW-74): Was hier geschrieben wurde, bleibt auf dem Gerät.
            holdOwn(local, in: tile)
            return true
        }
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
                let stored = try store.loadTileDrawing(boardID: id, tile: tile)
                if let stored, !InkHold.isReadable(stored) {
                    // Ein nicht lesbarer Stand ist kein leerer: Er wird weder zusammengeführt noch ersetzt.
                    return SavedTile(merged: nil, stamp: current, summary: nil, isUnreadable: true)
                }
                let remote = stored.flatMap { InkHold.drawing($0) } ?? PKDrawing()
                let base = shownBase.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
                let removed = store.removalLedger?.removed(document: id, unit: RemovalLedger.unit(tile: tile)) ?? []
                let result = DrawingMerger.merge(
                    base: base, local: (try? PKDrawing(data: localData)) ?? PKDrawing(), remote: remote, removed: removed
                )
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
        if saved.isUnreadable {
            lock(tile, stamp: saved.stamp, local: local, base: isShown ? known?.base ?? [] : [])
            return true
        }
        let written = saved.merged.flatMap { try? PKDrawing(data: $0) }?.strokes ?? local
        if heldTiles.contains(tile) {
            releaseHeld(in: tile, written: written)
        }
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
        let own = changedAt
        let written = await run { store in
            try store.updateNote(id, now: time) { board in
                board.occupied = area
                // Hat ein anderes Gerät die Fläche in den Papierkorb gelegt und wurde sie danach hier geändert, bleibt sie erhalten.
                if DeletionRule.outcome(deletedAt: board.trashedAt, changedAt: own) == .kept {
                    board.trashedAt = nil
                }
            }
        }
        if let changed = written {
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
            changedAt = time
            onBoardChange(changed)
        }
    }

    // MARK: - Abgleich mit anderen Geräten

    /// Was der Abgleich aus der Ablage liest.
    nonisolated private struct Remote: Sendable {
        /// Beschreibung der Fläche; `nil`, wenn sie in der Ablage fehlt.
        var board: NoteMetadata?
        /// Verzeichnis der Kacheln.
        var index = BoardIndex()
        /// Textfelder und Bilder.
        var elements: [BoardElement] = []
        /// Daten der Bilder, die hier noch nicht vorliegen.
        var images: [String: Data] = [:]
        /// Geladene Kacheln, deren Datei sich geändert hat.
        var tiles: [LoadedTile] = []
        /// Knoten einer Mindmap.
        var mind: MindModel.Loaded?
        /// Stände der Dateien nach dem Lesen.
        var stamps: [String: FileStamp] = [:]
    }

    /// Sieht nach, was andere Geräte an der Fläche geändert haben: nach dem Öffnen und bei der Rückkehr in die App (SW-83).
    ///
    /// Danach wird noch so oft nachgesehen, wie die Zeitwerte es nennen – der Anbieter liefert verzögert –, dann nicht
    /// mehr. Solange die Fläche offen ist, wird sonst nur gelesen, was Speichern und sichtbare Kacheln brauchen.
    func checkStorage() {
        guard isLoaded, !isGone, !isClosed else {
            return
        }
        check.start { [weak self] in
            await self?.syncFromStorage()
        }
    }

    /// Beendet die Nachschau (beim Schließen und im Hintergrund).
    func stopChecking() {
        check.stop()
    }

    /// Wartet Prüfung und Nachschau ab (für Tests).
    func waitForCheck() async {
        await check.wait()
    }

    /// Holt die Übernahme eines fremden Stands nach, die warten musste, weil gerade ein Element oder Knoten bearbeitet wurde.
    ///
    /// Aufgerufen, wenn die Auswahl eines Elements endet und nach jedem Speichern.
    func adoptPending() {
        guard isAdoptionPending, !isClosed, !isElementSelected(), mind?.isBusy != true else {
            return
        }
        isAdoptionPending = false
        Task { await syncFromStorage() }
    }

    /// Übernimmt, was ein anderes Gerät an der Fläche geändert hat, ohne dass sie neu geöffnet wird.
    ///
    /// Verarbeitung:
    /// 1. Die Ordner der Fläche werden aufgefrischt und die Stände ihrer Dateien verglichen; gelesen
    ///    wird nur, wenn sich etwas geändert hat. Lässt sich nicht auffrischen, bleibt alles stehen.
    /// 2. Konfliktkopien des Anbieters werden zusammengeführt.
    /// 3. Geladene Kacheln mit fremdem Stand kommen in der nächsten Schreibpause auf die Fläche,
    ///    strichweise zusammengeführt mit dem, was hier inzwischen geschrieben wurde. Kacheln mit
    ///    eigenen ungespeicherten Änderungen führt das Speichern zusammen.
    /// 4. Elemente gelten je Element: Der eigene ungespeicherte Stand bleibt, sonst der der Ablage.
    /// 5. Knoten einer Mindmap: je Knoten der jüngere Stand.
    /// 6. Fehlt die Beschreibung der Fläche, wurde sie woanders gelöscht (siehe `handleRemoved`).
    func syncFromStorage() async {
        guard isLoaded, !isSyncing, !isGone, !isClosed else {
            return
        }
        isSyncing = true
        defer { isSyncing = false }
        let id = boardID
        let focus = Array(tiles.keys)
        let known = knownStamps, writer = writer
        let compared = try? await service.perform { store -> (stamps: [String: FileStamp], isOwn: Bool) in
            let stamps = try store.boardStamps(id, focus: focus)
            return (stamps, known.map { store.files.isOwnChange(from: $0, to: stamps, in: store.paths.board(id), by: writer) } ?? false)
        }
        guard let (stamps, isOwn) = compared, stamps != knownStamps else {
            return
        }
        if isOwn {
            // Nur eigenes Schreiben: Der Stand ist bekannt, gelesen wird nichts (SW-65).
            knownStamps = stamps
            return
        }
        await saving?.value
        let shown = tiles.filter { !dirtyTiles.contains($0.key) }.map { (tile: $0.key, stamp: $0.value.stamp) }
        let held = Set(images.keys)
        let isMind = mind != nil
        let read: Remote?
        do {
            read = try await service.perform { store -> Remote in
                var report = ConflictResolver.Report()
                do {
                    try ConflictResolver(store: store) { DrawingMerger.merge(primary: $0, other: $1, removed: $2) }.resolveBoard(id, &report)
                } catch {
                    // Die Kopien bleiben liegen, der nächste Durchgang versucht es erneut; gelesen wird trotzdem (SW-78).
                    store.files.logFailure("Konfliktkopien nicht aufgelöst", error, at: store.paths.board(id))
                }
                if !report.isEmpty {
                    store.files.log?.decision(
                        "Konfliktkopien", at: store.paths.board(id), detail: "aufgelöst: \(report.resolved), liegen geblieben: \(report.unresolved)"
                    )
                }
                var remote = Remote()
                do {
                    remote.board = try store.loadNote(id)
                } catch StorageError.notFound {
                    remote.stamps = stamps
                    return remote
                }
                remote.elements = try store.loadBoardElements(id)
                for name in Set(remote.elements.compactMap(\.element.attachment)).subtracting(held) {
                    remote.images[name] = try Self.attachment(name, store, id)
                }
                remote.index = try store.loadBoardIndex(id)
                for item in shown where store.tileStamp(boardID: id, tile: item.tile) != item.stamp {
                    let tile = Self.read(item.tile, store, id)
                    if tile.isPending {
                        throw StorageError.notLoaded(item.tile.name)
                    }
                    remote.tiles.append(tile)
                }
                remote.mind = isMind ? try MindModel.read(store, boardID: id) : nil
                remote.stamps = (try? store.boardStamps(id, focus: focus)) ?? stamps
                return remote
            }
        } catch {
            // Ließ sich etwas nicht vollständig lesen, wird nichts übernommen; die nächste Prüfung liest erneut.
            // Ein Durchgang im Hintergrund meldet nichts am Bildschirm; ein Fehler, der bleibt, steht im Abgleichprotokoll.
            if !StorageError.isNotLoaded(error) {
                service.logFailure("Abgleich nicht gelesen", error, at: service.paths.board(id))
            }
            read = nil
        }
        guard let read, isLoaded, !isClosed else {
            return
        }
        guard let remoteBoard = read.board else {
            await handleRemoved()
            return
        }
        let decoded = await Self.decode(read.tiles)
        adopt(read, board: remoteBoard, tiles: decoded)
    }

    /// Übernimmt den gelesenen Stand der Ablage in die geöffnete Fläche.
    ///
    /// - Parameters:
    ///   - remote: gelesener Stand.
    ///   - remoteBoard: Beschreibung der Fläche in der Ablage.
    ///   - changed: geladene Kacheln mit fremdem Stand samt ihren Strichen.
    private func adopt(_ remote: Remote, board remoteBoard: NoteMetadata, tiles changed: [DecodedTile]) {
        knownStamps = remote.stamps
        if remoteBoard != board {
            let wasTrashed = board?.trashedAt != nil
            board = remoteBoard
            onBoardChange(remoteBoard)
            logDecision("übernommen", file: StoragePaths.boardFile)
            if remoteBoard.trashedAt != nil, !wasTrashed {
                if DeletionRule.outcome(deletedAt: remoteBoard.trashedAt, changedAt: changedAt) == .kept {
                    // Hier danach geändert: Das Speichern nimmt die Fläche wieder aus dem Papierkorb.
                    logDecision("eigener Stand geschrieben", file: StoragePaths.boardFile, detail: "woanders in den Papierkorb gelegt, hier danach geändert")
                    scheduleSave()
                } else {
                    end(with: String(localized: "Dieses Dokument wurde auf einem anderen Gerät in den Papierkorb gelegt."))
                }
            }
        }
        // Verzeichnis der Kacheln: Es gilt die Ablage, für Kacheln mit eigenen ungespeicherten Änderungen der eigene Eintrag.
        var merged = remote.index
        for tile in dirtyTiles {
            if let own = index.tiles[tile] {
                merged.set(tile, own)
            } else {
                merged.remove(tile)
            }
        }
        if merged != index {
            index = merged
        }
        for item in changed where tiles[item.tile] != nil && !dirtyTiles.contains(item.tile) {
            let wasUnreadable = tiles[item.tile]?.isUnreadable == true
            if item.isUnreadable {
                if wasUnreadable {
                    // Weiter nicht lesbar, nur ein anderer Stand.
                    tiles[item.tile]?.stamp = item.stamp
                } else {
                    lock(item.tile, stamp: item.stamp, local: strokesOfTile(item.tile), base: tiles[item.tile]?.base ?? [])
                }
                continue
            }
            if wasUnreadable {
                // Wieder lesbar (oder entfernt): Die Kachel kommt wie frisch gelesen auf die Fläche, zurückgehaltene Striche dazu.
                logDecision("wieder lesbar", file: StoragePaths.tilesDirectory + "/" + item.tile.name + "/" + StoragePaths.drawingFile)
                tiles[item.tile] = nil
                batchTiles {
                    adoptTiles([item])
                }
                continue
            }
            incoming[item.tile] = (item.strokes, item.stamp)
            mergeTile(item.tile, tiles[item.tile]?.base ?? [], item.strokes)
            logDecision("zusammengeführt", file: StoragePaths.tilesDirectory + "/" + item.tile.name + "/" + StoragePaths.drawingFile)
        }
        adoptElements(remote)
        if let loaded = remote.mind {
            if mind?.isBusy == true {
                knownStamps = nil
                isAdoptionPending = true
            } else if mind?.adopt(loaded) == true {
                logDecision("übernommen", file: StoragePaths.nodesDirectory)
            }
        }
        updateTiles()
        scheduleMiniature()
    }

    /// Setzt den Stand eines anderen Geräts als bekannten Stand einer Kachel, unmittelbar bevor er auf die Fläche kommt.
    ///
    /// - Parameter tile: Kachel.
    /// - Returns: `false`, wenn ein fremder Stand wartete, die Kachel aber nicht mehr geladen ist – dann kommt nichts auf die Fläche.
    func commitIncoming(_ tile: TileID) -> Bool {
        guard let arrived = incoming.removeValue(forKey: tile) else {
            return true
        }
        guard tiles[tile] != nil else {
            return false
        }
        tiles[tile] = TileState(base: arrived.strokes, stamp: arrived.stamp, isShown: false)
        return true
    }

    /// Führt die Elemente der Ablage mit den gezeigten zusammen: je Element gilt der eigene ungespeicherte Stand, sonst der der Ablage.
    ///
    /// Solange ein Element gewählt ist (es wird getippt, verschoben oder in der Größe geändert), wartet die Übernahme, bis die Auswahl endet (`adoptPending`).
    ///
    /// - Parameter remote: gelesener Stand.
    private func adoptElements(_ remote: Remote) {
        var theirs: [UUID: BoardElement] = [:]
        for element in remote.elements where theirs[element.id] == nil {
            theirs[element.id] = element
        }
        var result: [BoardElement] = []
        var changed = false
        for element in elements {
            if dirtyElements.contains(element.id) {
                result.append(element)
            } else if let stored = theirs[element.id] {
                result.append(stored)
                changed = changed || stored != element
            } else {
                changed = true
            }
        }
        let held = Set(elements.map(\.id))
        for element in remote.elements where !held.contains(element.id) && !removedElements.contains(element.id) {
            result.append(element)
            changed = true
        }
        guard changed else {
            return
        }
        guard !isElementSelected() else {
            knownStamps = nil
            isAdoptionPending = true
            return
        }
        for (name, data) in remote.images {
            images[name] = UIImage(data: data)
        }
        // Formen liegen unter Textfeldern und Bildern, auch die eines anderen Geräts.
        let order = PageElement.layered(result.map(\.element)).map(\.id)
        elements = order.compactMap { id in result.first { $0.id == id } }
        elementsVersion += 1
        logDecision("übernommen", file: StoragePaths.elementsDirectory)
    }

    /// Die Knoten der Mindmap haben den Stand eines anderen Geräts übernommen: Der belegte Bereich kann sich geändert haben.
    private func mindAdopted() {
        updateTiles()
    }

    /// Stellt vor dem Schreiben sicher, dass es die Fläche in der Ablage noch gibt – sonst legte das Schreiben
    /// eine woanders gelöschte Fläche in Teilen wieder an.
    ///
    /// - Returns: `true`, wenn geschrieben werden darf; `false`, wenn der Stand noch nicht geladen ist (es wird erneut versucht) oder die Fläche fort ist.
    func ensurePresent() async -> Bool {
        guard !isGone else {
            return false
        }
        let id = boardID
        guard let isPresent = await run({ store in try store.files.isPresent(store.paths.boardFile(id)) }) else {
            return false
        }
        if !isPresent {
            await handleRemoved(isSaving: true)
        }
        return !isGone
    }

    /// Reagiert darauf, dass die Beschreibung der Fläche in der Ablage fehlt: Sie wurde auf einem anderen Gerät gelöscht.
    ///
    /// Verarbeitung: Ohne eigene ungespeicherte Änderungen gilt die Löschung – es wird nichts mehr
    /// geschrieben, und die Ansicht meldet es und schließt. Mit eigenen Änderungen bleibt die Fläche
    /// erhalten: Beschreibung, geladene Kacheln, Elemente und Knoten werden zurückgeschrieben.
    ///
    /// - Parameter isSaving: `true`, wenn gerade eigene Änderungen geschrieben werden sollen – dann bleibt die Fläche in jedem Fall erhalten.
    private func handleRemoved(isSaving: Bool = false) async {
        let unwritten = isSaving || !dirtyTiles.isEmpty || !dirtyElements.isEmpty || !removedElements.isEmpty || mind?.hasPending == true
        let outcome = DeletionRule.outcome(deletedAt: nil, changedAt: unwritten ? changedAt ?? now() : nil)
        guard !isGone, outcome == .kept, let board else {
            logDecision("übernommen", file: StoragePaths.boardFile, detail: "woanders gelöscht")
            end(with: String(localized: "Dieses Dokument wurde auf einem anderen Gerät gelöscht."))
            return
        }
        let restored: Bool? = await run { store in
            try store.saveNote(board)
            return true
        }
        guard restored != nil else {
            return
        }
        knownStamps = nil
        // Die Dateien sind fort: Geschrieben wird der eigene Stand, nicht das Ergebnis eines Vergleichs mit der leeren Ablage.
        for tile in tiles.keys {
            tiles[tile]?.base = []
            tiles[tile]?.stamp = nil
        }
        dirtyTiles.formUnion(tiles.keys)
        dirtyElements.formUnion(elements.map(\.id))
        mind?.rewriteAll()
        scheduleSave()
        logDecision("eigener Stand geschrieben", file: StoragePaths.boardFile, detail: "woanders gelöscht, hier geändert")
    }

    /// Die Löschung auf einem anderen Gerät gilt: Es wird nichts mehr geschrieben, und die Ansicht schließt mit einer Meldung.
    ///
    /// - Parameter message: Meldung.
    private func end(with message: String) {
        isGone = true
        stopChecking()
        saveTimer?.cancel()
        saveTimer = nil
        errorMessage = message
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
            let read = listed.map { Self.read($0, store, id, refreshing: false) }
            // Eine Kachel, die noch nicht geladen ist, darf im Bild nicht einfach fehlen.
            if let pending = read.first(where: \.isPending) {
                throw StorageError.notLoaded(pending.tile.name)
            }
            return read.compactMap { item in item.data.map { BoardRenderInput.Tile(tile: item.tile, drawing: $0) } }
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
        guard occupied != nil else {
            _ = await run { store in try store.removeBoardPreview(id) }
            return
        }
        // Lässt sich die Fläche nicht vollständig lesen, bleibt das vorhandene Vorschaubild stehen.
        guard let input = await renderInput() else {
            return
        }
        let unreadable = BoardRenderer.unreadableTiles(in: input).count + (mind?.unreadableInks.count ?? 0)
        guard unreadable == 0 else {
            // Nicht lesbare Handschrift fehlt nicht stillschweigend: Das Protokoll nennt den Grund (SW-74).
            logDecision("nicht gezeichnet", file: StoragePaths.previewFile, detail: "Handschrift auf diesem Gerät nicht lesbar: \(unreadable)")
            return
        }
        guard let data = BoardRenderer.previewData(input) else {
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
        let unreadable = BoardRenderer.unreadableTiles(in: input).count + (mind?.unreadableInks.count ?? 0)
        if unreadable > 0 {
            // Der Export lässt nicht lesbare Handschrift nicht stillschweigend weg (SW-74).
            logDecision("nicht lesbar", file: StoragePaths.tilesDirectory, detail: "PDF ohne nicht lesbare Handschrift: \(unreadable)")
            errorMessage = String(localized: "Im PDF fehlt Handschrift, die auf diesem Gerät nicht gelesen werden kann.")
        }
        do {
            return try BoardRenderer.write(input, title: board?.title ?? "")
        } catch {
            errorMessage = ErrorText.message(for: error)
            return nil
        }
    }
}
