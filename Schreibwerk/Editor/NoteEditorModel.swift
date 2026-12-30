//
//  NoteEditorModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Geändert: 13.12.2026 (v0.1.1: Abgleich mit Änderungen anderer Geräte)
//  Geändert: 15.12.2026 (v0.2.1: vor dem sofortigen Speichern wird die laufende Eingabe übernommen;
//  v0.2.2: fehlende und veraltete Vorschaubilder werden nachgezeichnet; v0.2.3: Auftragsliste als erste Seite des Notizbuchs, zuletzt gezeigte Seite je Gerät, Suche in der Notiz)
//  Geändert: 17.12.2026 (v0.3.2: drei Zustände je Datei, „Wird geladen …“, erneuter Versuch, Entscheidungen im Protokoll)
//  Geändert: 19.12.2026 (v0.4.1: vermerkt entfernte Striche, wendet den Vermerk beim Zusammenführen und Laden an, SW-47)
//  Geändert: 22.12.2026 (v0.5.2: Fortsetzen nach dem Start ohne Fehlermeldung, wenn es die Notiz nicht mehr gibt, SW-56)
//  Geändert: 25.12.2026 (v0.6.1: Zustand „nicht lesbar“ – unlesbare Handschrift wird nie überschrieben, eigene Striche hält das Gerät zurück, SW-74)
//
//  Zweck: Zustand und Aktionen einer geöffneten Notiz – lädt Notiz und
//  Seiten, hält die gezeigte Seite mit Handschrift, speichert Änderungen
//  kurz verzögert und beim Verlassen der Seite, und führt die
//  Seitenaktionen aus (hinzufügen, duplizieren, löschen, verschieben,
//  Papier ändern).
//
//  Speichern: Jede Änderung der Handschrift wird nach einer kurzen Pause
//  geschrieben; beim Seitenwechsel, beim Schließen und wenn die App in den
//  Hintergrund geht sofort – dann entsteht auch das Vorschaubild. Die
//  zuletzt gezeigte Seite je Notiz merkt sich das Gerät.
//
//  Abgleich: Nach dem Öffnen und bei der Rückkehr in die App wird
//  nachgesehen, was andere Geräte geändert haben (`checkStorage`), nicht
//  laufend (seit 0.7, SW-83). Titel, Papier und Seitenfolge gelten dann
//  sofort; Handschrift und Elemente der gezeigten Seite werden mit dem
//  eigenen Stand zusammengeführt (gemeinsamer Ausgangsstand, eigener
//  Stand, fremder Stand). Geschrieben wird nur über den Stand, den das
//  Modell kennt – liegt inzwischen ein anderer in der Ablage, wird erst
//  zusammengeführt. Wird die Notiz woanders in den Papierkorb gelegt oder
//  gelöscht, gilt das – außer sie wurde danach hier geändert
//  (`DeletionRule`); sonst steht es in `externalNotice`.
//
//  Fundstellen: Wird die Notiz aus der Suche geöffnet, bestimmt das Modell
//  die Fundstellen der gezeigten Seite (`search`, `refreshSearchMarks`).
//
//  Aufträge: `assignments` führt die Aufträge der gezeigten Seite; das
//  Modell lädt sie mit der Seite, übernimmt Änderungen anderer Geräte und
//  hält Vorschaubild, Export und Fundstellen auf ihrem Stand.
//
//  Abhängigkeiten: Foundation, Observation, PencilKit, UIKit,
//  SchreibwerkKern, LibraryService, StorageCheck, DrawingMerger,
//  PageRenderer, SearchHighlight, AssignmentBoard, TextRecognizer
//  (SearchIndexer), ErrorText.
//

import Foundation
import Observation
import PDFKit
import PencilKit
import SchreibwerkKern
import UIKit

/// Zustand und Aktionen einer geöffneten Notiz.
@Observable
final class NoteEditorModel {
    /// Höchstzahl der Versuche, einen Stand zu schreiben, wenn dabei fremde Änderungen dazwischenkommen.
    static let maximumSaveAttempts = 4

    /// Änderung der ganzen Notiz durch ein anderes Gerät, über die der Nutzer entscheidet.
    enum ExternalNotice: Equatable {
        /// Die Notiz wurde woanders in den Papierkorb gelegt.
        case trashed
        /// Die Notiz wurde woanders gelöscht.
        case deleted
    }

    /// Kennung der Notiz.
    let noteID: UUID
    /// Zugriff auf die Ablage.
    let service: LibraryService
    /// Kennung, unter der dieses Modell schreibt; daran erkennt der Abgleich eigene Stände wieder.
    let writer = UUID()

    /// Beschreibung der Notiz, sobald geladen.
    private(set) var note: NoteMetadata?
    /// Vorhandene Seiten in ihrer Reihenfolge.
    private(set) var pageIDs: [UUID] = []
    /// Position der gezeigten Seite.
    private(set) var pageIndex = 0
    /// Beschreibung der gezeigten Seite.
    private(set) var page: PageMetadata?
    /// Handschrift der gezeigten Seite.
    private(set) var drawing = PKDrawing()
    /// `true`, wenn sich die abgelegte Handschrift der gezeigten Seite auf diesem Gerät nicht lesen lässt (SW-74).
    /// Sie wird dann weder geschrieben noch entfernt noch zusammengeführt; auf der Seite schreibt der Stift nicht.
    /// Gezeigt werden nur eigene Striche, die das Gerät zurückhält.
    private(set) var isDrawingUnreadable = false
    /// `true`, sobald in diesem Dokument einmal gemeldet wurde, dass Handschrift nicht lesbar ist.
    @ObservationIgnored private var hasReportedUnreadable = false
    /// `true`, wenn für die gezeigte Seite eigene Striche auf dem Gerät zurückgehalten sind.
    @ObservationIgnored private var hasHeldInk = false
    /// Nicht lesbarer fremder Stand, der auf eine Schreibpause wartet, bevor die Seite gesperrt wird.
    @ObservationIgnored private var pendingUnreadable: Data?
    /// Bild der PDF-Seite im Hintergrund oder `nil`.
    private(set) var background: UIImage?
    /// Geladene Bilder der Bildelemente nach Dateiname.
    private(set) var images: [String: UIImage] = [:]
    /// Zählt jedes Laden eines Seiteninhalts; die Zeichenfläche übernimmt ihn dann.
    private(set) var contentVersion = 0
    /// Zählt Änderungen an Papier und Elementen der gezeigten Seite.
    private(set) var pageVersion = 0
    /// Zeitpunkt der letzten gespeicherten Vorschau (lädt Vorschauen neu).
    private(set) var previewStamp = Date.distantPast
    /// `true`, sobald die Notiz geladen ist.
    private(set) var isLoaded = false
    /// `false`, solange die gezeigte Seite noch nicht geladen ist; bis dahin wird nichts geschrieben.
    private(set) var isPageLoaded = true
    /// `true`, solange Notiz oder Seite auf diesem Gerät noch nicht angekommen sind („Wird geladen …“).
    private(set) var isWaitingForStorage = false
    /// `true`, wenn die App die Notiz nach dem Start von selbst wieder öffnet; gibt es sie nicht mehr, ist das kein Fehler.
    @ObservationIgnored var isResumed = false
    /// `true`, wenn es die Notiz, mit der die App fortsetzen wollte, nicht mehr gibt oder sie im Papierkorb liegt.
    private(set) var isResumeMissing = false
    /// `true`, wenn der letzte Zugriff mit „noch nicht geladen“ endete.
    @ObservationIgnored private var lastFailureWasNotLoaded = false
    /// Geplanter neuer Versuch nach „noch nicht geladen“.
    @ObservationIgnored private let retry: RetryLater
    /// `true`, sobald die Notiz geschlossen wurde.
    @ObservationIgnored private var isClosed = false
    /// Zeitwerte.
    @ObservationIgnored private let timing: StorageTiming
    /// Meldung der zuletzt fehlgeschlagenen Aktion.
    var errorMessage: String?
    /// Änderung der ganzen Notiz durch ein anderes Gerät, die der Nutzer noch nicht beantwortet hat.
    private(set) var externalNotice: ExternalNotice?
    /// Listenseite der Auftragsliste, die anstelle einer Seite gezeigt wird (ab 0), oder `nil`.
    ///
    /// Die Auftragsliste steht in Notizbüchern vor der ersten Seite. Sie wird erzeugt, nicht
    /// gespeichert; die zuletzt gezeigte Seite bleibt darunter geladen.
    private(set) var listPage: Int?
    /// Zeilen der Auftragsliste je Listenseite; immer mindestens eine Seite.
    private(set) var listPages: [[AssignmentBookRow]] = [[.hint]]
    /// Zählt Änderungen am Inhalt der Auftragsliste; Ansicht und Miniatur zeichnen dann neu.
    private(set) var listVersion = 0
    /// Hervorgehobene Fundstellen: aus der Suche der Bibliothek oder der Suche in dieser Notiz.
    let search: SearchHighlight
    /// Aufträge der Notiz: die der gezeigten Seite, ihre Änderung und die Listen.
    let assignments: AssignmentBoard
    /// Notizzettel der gezeigten Seite.
    let slips: SlipBoard

    /// Wird aufgerufen, wenn fremde Striche auf das Zusammenführen warten; die Zeichenfläche
    /// ruft dann `mergeRemoteDrawing()`, sobald gerade nicht geschrieben wird.
    @ObservationIgnored var onRemoteDrawingPending: (() -> Void)?
    /// Wird mit der zusammengeführten Handschrift aufgerufen, damit die Zeichenfläche sie zeigt.
    @ObservationIgnored var onDrawingMerged: ((PKDrawing) -> Void)?
    /// Liefert, ob auf der Zeichenfläche gerade nicht geschrieben wird.
    @ObservationIgnored var isCanvasIdle: (() -> Bool)?

    /// Hinweis nach dem Herauslösen einer Seite, mit „Rückgängig“; `nil`, wenn keiner zu sehen ist.
    private(set) var extractNotice: PageExtractRecord?
    /// Gelöschte Seiten, solange der Hinweis mit „Rückgängig“ zu sehen ist (SW-66); sonst `nil`.
    private(set) var removalNotice: PageRemovalRecord?
    /// Auswahl von Seiten in der Seitenübersicht.
    let selection = PageSelection()
    /// Wartet auf das Verschwinden des Hinweises.
    @ObservationIgnored private var extractTask: Task<Void, Never>?
    /// Wartet auf das erneute Zählen der Fundstellen, wenn dafür noch nicht alles geladen war.
    @ObservationIgnored private let searchRetry: RetryLater
    /// Seite, deren neu verlangte Bilder noch nicht geladen sind; der neue Versuch holt sie nach.
    @ObservationIgnored private var imagesPendingFor: UUID?
    /// `true`, solange „Rückgängig“ des Hinweises läuft.
    @ObservationIgnored private var isUndoingExtract = false
    /// Meldet eine gelöschte Notiz an die Bibliothek („Rückgängig“ nach dem Herauslösen einer Seite).
    @ObservationIgnored var onNoteRemoved: (UUID) -> Void = { _ in }
    /// Meldet eine geänderte Notiz an die Bibliothek.
    private let onNoteChange: (NoteMetadata) -> Void
    /// Liefert den aktuellen Zeitpunkt.
    private let now: () -> Date
    /// Einstellungen des Geräts (zuletzt gezeigte Seite).
    private let defaults: UserDefaults
    /// Seite, die beim Öffnen zuerst gezeigt wird, oder `nil` für die zuletzt gezeigte.
    private let initialPageID: UUID?
    /// Auftrag, dessen Zeichen nach dem Öffnen hervorgehoben wird, oder `nil`.
    private let initialAssignmentID: UUID?
    /// Handschrift wurde geändert und noch nicht gespeichert.
    private var hasUnsavedDrawing = false
    /// Die gezeigte Seite wurde seit der letzten Vorschau geändert.
    private var isPageDirty = false
    /// Seit dem Öffnen wurde etwas geändert.
    private var hasChanges = false {
        didSet {
            if hasChanges {
                changedAt = now()
            }
        }
    }
    /// Zeitpunkt der letzten Änderung auf diesem Gerät seit dem Öffnen; er entscheidet, ob eine Löschung woanders gilt.
    @ObservationIgnored private var changedAt: Date?
    /// Geplanter neuer Versuch, die Aufträge für die Liste zu lesen.
    @ObservationIgnored private let listRetry: RetryLater
    /// Laufender Neuaufbau der Auftragsliste nach einer Änderung an Aufträgen.
    private var listTask: Task<Void, Never>?
    /// Laufende verzögerte Speicherung.
    private var saveTask: Task<Void, Never>?
    /// Die Beschreibung der gezeigten Seite wartet auf das Schreiben.
    private var needsPageSave = false
    /// Laufendes Schreiben der Seitenbeschreibung.
    private var pageSaveTask: Task<Void, Never>?
    /// Laufendes Schreiben der Handschrift.
    private var drawingSaveTask: Task<Void, Never>?

    /// Stände der Dateien beim letzten Abgleich.
    private var knownStamps: [String: FileStamp] = [:]
    /// Handschrift der gezeigten Seite, wie sie zuletzt in die eigene eingeflossen ist (gemeinsamer Ausgangsstand).
    private var baseDrawing = PKDrawing()
    /// Daten der Handschrift, wie sie nach Kenntnis des Modells in der Ablage liegen.
    private var diskDrawingData: Data?
    /// Stand der Zeichnungsdatei nach dem letzten eigenen Schreiben, falls bekannt.
    private var diskDrawingStamp: FileStamp?
    /// Handschrift eines anderen Geräts, die noch nicht zusammengeführt ist.
    private var pendingRemoteDrawing: PKDrawing?
    /// Beschreibung der gezeigten Seite, wie sie nach Kenntnis des Modells in der Ablage liegt.
    private var basePage: PageMetadata?
    /// `true`, solange ein Abgleich läuft.
    private var isSyncing = false
    /// `true`, wenn der letzte Durchgang des Abgleichs das Gelesene verworfen hat.
    private var readWasDiscarded = false
    /// Zählt eigene Schreibvorgänge; ein Abgleich, währenddessen geschrieben wurde, wird verworfen.
    private var writeGeneration = 0
    /// Zeit, die eine Datei fehlen muss, bevor Notiz oder Seite als woanders gelöscht gelten.
    /// Cloud-Anbieter tauschen Dateien mitunter aus, indem sie sie kurz entfernen.
    @ObservationIgnored private var deletionGrace: Duration
    /// Sieht nach dieser Zeit noch einmal nach, ob wirklich etwas fehlt.
    @ObservationIgnored private let graceCheck: RetryLater
    /// `true`, wenn Aufträge oder Zettel der gezeigten Seite beim letzten Durchgang noch nicht geladen waren.
    @ObservationIgnored private var isSyncIncomplete = false
    /// Zeitpunkt, seit dem die Beschreibung der Notiz in der Ablage fehlt.
    private var noteMissingSince: ContinuousClock.Instant?
    /// Zeitpunkt, seit dem die gezeigte Seite vorhanden ist, aber nicht mehr in der Notiz steht.
    private var pageUnlistedSince: ContinuousClock.Instant?
    /// `true`, solange nichts geschrieben wird, weil die Beschreibung der Notiz in der Ablage fehlt.
    private(set) var isSuspended = false
    /// `true`, wenn in die gezeigte Seite geschrieben wurde, während ihre Dateien in der Ablage fehlten.
    private var wroteWhilePageMissing = false
    /// Seite, für die das Nacherkennen der Wortlage schon angestoßen wurde (einmal je gezeigter Seite).
    private var layoutRequestedFor: UUID?
    /// Laufendes Nacherkennen der Wortlage der gezeigten Seite.
    private var layoutTask: Task<Void, Never>?
    /// Übernimmt Eingaben, die die Oberfläche noch nicht gemeldet hat – den Text, der gerade in ein
    /// Textfeld getippt wird. Die Ansicht des Editors setzt den Aufruf; er läuft vor jedem sofortigen Speichern.
    var commitPendingInput: () -> Void = {}
    /// Laufendes Zählen der Fundstellen der Suche in der Notiz.
    private var searchTask: Task<Void, Never>?
    /// Laufendes Erkennen der Seiten, denen Text oder Wortlage fehlt (Vorbereitung der Suche in der Notiz).
    private var prepareTask: Task<Void, Never>?
    /// `true`, wenn die Seiten für die laufende Suche schon vorbereitet werden oder wurden.
    private var isSearchPrepared = false
    /// Laufendes Neuzeichnen des Vorschaubilds einer nicht gezeigten Seite, deren Aufträge geändert wurden.
    private var previewTask: Task<Void, Never>?
    /// Prüfung der Ablage nach dem Öffnen und bei der Rückkehr in die App (SW-83).
    @ObservationIgnored private let check: StorageCheck
    /// Wartezeit bis zum Speichern: kurz nach der letzten Änderung, spätestens nach 15 Sekunden.
    @ObservationIgnored private var saveDelay = SaveDelay()

    /// Legt das Modell an.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - service: Zugriff auf die Ablage.
    ///   - defaults: Einstellungen des Geräts.
    ///   - initialPageID: Seite, die zuerst gezeigt wird, oder `nil` für die zuletzt gezeigte.
    ///   - initialAssignmentID: Auftrag, dessen Zeichen nach dem Öffnen hervorgehoben wird, oder `nil`.
    ///   - searchQuery: Suchtext, dessen Fundstellen hervorgehoben werden, oder `nil`.
    ///   - now: liefert den aktuellen Zeitpunkt.
    ///   - timing: Zeitwerte.
    ///   - onNoteChange: wird mit der geänderten Notiz aufgerufen.
    init(
        noteID: UUID,
        service: LibraryService,
        defaults: UserDefaults = .standard,
        initialPageID: UUID? = nil,
        initialAssignmentID: UUID? = nil,
        searchQuery: String? = nil,
        now: @escaping () -> Date = Date.init,
        timing: StorageTiming = .standard,
        onNoteChange: @escaping (NoteMetadata) -> Void = { _ in }
    ) {
        self.timing = timing
        deletionGrace = timing.deletionGrace
        graceCheck = RetryLater(after: timing.deletionGrace)
        retry = RetryLater(after: timing.retry)
        listRetry = RetryLater(after: timing.retry)
        searchRetry = RetryLater(after: timing.retry)
        check = StorageCheck(timing: timing)
        self.noteID = noteID
        self.service = service
        self.defaults = defaults
        self.initialPageID = initialPageID
        self.initialAssignmentID = initialAssignmentID
        search = SearchHighlight(query: searchQuery)
        assignments = AssignmentBoard(noteID: noteID, service: service, writer: writer, retryInterval: timing.retry, now: now)
        slips = SlipBoard(noteID: noteID, service: service, writer: writer, timing: timing, now: now)
        self.now = now
        self.onNoteChange = onNoteChange
        assignments.onError = { [weak self] message in
            self?.errorMessage = message
        }
        assignments.onChange = { [weak self] pageID in
            self?.assignmentsChanged(on: pageID)
        }
        assignments.canWrite = { [weak self] in
            !(self?.isSuspended ?? false)
        }
        slips.onError = { [weak self] message in
            self?.errorMessage = message
        }
        slips.onChange = { [weak self] pages in
            self?.slipsChanged(on: pages)
        }
        slips.onUnreadable = { [weak self] in
            self?.reportUnreadable(String(localized: "Die Handschrift eines Notizzettels kann auf diesem Gerät nicht gelesen werden. Sie bleibt unverändert erhalten."))
        }
        slips.canWrite = { [weak self] in
            !(self?.isSuspended ?? false)
        }
    }

    /// Anzahl der vorhandenen Seiten.
    var pageCount: Int {
        pageIDs.count
    }

    /// Kennung der gezeigten Seite.
    var currentPageID: UUID? {
        pageIDs.indices.contains(pageIndex) ? pageIDs[pageIndex] : nil
    }

    /// Schlüssel, unter dem die zuletzt gezeigte Seite gemerkt wird.
    private var lastPageKey: String {
        PageMemory.key(for: noteID)
    }

    /// Merkt sich in den Einstellungen des Geräts, was gerade gezeigt wird: die Auftragsliste oder die Seite mit ihrer Position.
    private func remember() {
        if listPage != nil {
            defaults.set(RememberedPage.list.text, forKey: lastPageKey)
        } else if let pageID = currentPageID {
            defaults.set(RememberedPage.page(id: pageID, index: pageIndex).text, forKey: lastPageKey)
        }
    }

    /// Inhalt der gezeigten Seite für Vorschau, Texterkennung und Export.
    var renderInput: PageRenderInput? {
        page.map { shown in
            var input = PageRenderInput(page: shown, drawing: drawing, background: background, images: images)
            input.assignments = assignments.pageID == shown.id ? assignments.items : []
            input.slips = slips.pageID == shown.id ? slips.items : []
            return input
        }
    }

    /// Führt einen Zugriff auf die Ablage aus und fängt Fehler als Meldung ab.
    ///
    /// - Parameter work: Zugriff auf die Ablage.
    /// - Returns: Ergebnis oder `nil`, wenn der Zugriff fehlschlug.
    private func run<T: Sendable>(_ work: @Sendable (LibraryStore) throws -> T) async -> T? {
        do {
            let result = try await service.perform(as: writer, work)
            lastFailureWasNotLoaded = false
            return result
        } catch where StorageError.isNotLoaded(error) {
            // Kein Fehler der Daten: Der Stand ist auf diesem Gerät nur noch nicht angekommen.
            lastFailureWasNotLoaded = true
            scheduleRetry()
            return nil
        } catch {
            lastFailureWasNotLoaded = false
            errorMessage = ErrorText.message(for: error)
            return nil
        }
    }

    /// Plant einen neuen Versuch, nachdem ein Zugriff mit „noch nicht geladen“ endete.
    private func scheduleRetry() {
        guard !isClosed else {
            return
        }
        retry.schedule { [weak self] in
            await self?.retryPending()
        }
    }

    /// Holt nach, was beim letzten Versuch noch nicht geladen war: die Notiz, die gezeigte Seite oder das Speichern.
    func retryPending() async {
        guard !isClosed else {
            return
        }
        if !isLoaded {
            await open()
        } else if !isPageLoaded {
            await loadCurrentPage()
        } else {
            if hasUnsavedDrawing {
                scheduleSave()
            }
            if needsPageSave {
                requestPageSave()
            }
            if let shown = page, shown.id == imagesPendingFor {
                await loadMissingImages(for: shown)
            }
            if isSyncIncomplete {
                await syncFromStorage()
            }
        }
    }

    /// Wartet einen geplanten neuen Versuch ab (für Tests).
    func waitForRetry() async {
        await retry.wait()
    }

    /// Hält einen Vorgang des Abgleichs im Abgleichprotokoll fest.
    ///
    /// - Parameters:
    ///   - result: „übernommen“, „zusammengeführt“, „verworfen“ oder „eigener Stand geschrieben“.
    ///   - file: Datei der gezeigten Seite, z. B. `zeichnung.data`; `nil` = die Beschreibung der Notiz.
    ///   - detail: weitere Angabe.
    private func logDecision(_ result: String, file: String?, detail: String? = nil) {
        guard let log = service.log, log.isEnabled else {
            return
        }
        let paths = service.paths
        let url = file.flatMap { name in currentPageID.map { paths.pageItem(name, noteID, $0) } } ?? paths.noteFile(noteID)
        log.decision(result, at: url, detail: detail)
    }

    /// Übernimmt eine geänderte Notiz und die Liste ihrer vorhandenen Seiten.
    ///
    /// - Parameters:
    ///   - note: geänderte Notiz.
    ///   - existing: vorhandene Seiten in ihrer Reihenfolge.
    private func adopt(_ note: NoteMetadata, existing: [UUID]) {
        self.note = note
        pageIDs = existing
        selection.keep(existing)
        hasChanges = true
        writeGeneration += 1
        onNoteChange(note)
    }

    // MARK: - Öffnen und Schließen

    /// Lädt die Notiz und zeigt die zuletzt gezeigte Seite.
    ///
    /// Verarbeitung: Ein Ziel des Aufrufs (Suchtreffer, Eintrag einer Auftragsliste) geht vor.
    /// Sonst erscheint, was dieses Gerät zuletzt gezeigt hat; gibt es die Seite nicht mehr, die
    /// nächstgelegene; ohne Merker die letzte Seite (Regel: `PageMemory.start`).
    func open() async {
        guard !isLoaded else {
            return
        }
        let id = noteID
        let time = now()
        let loaded = await run { store -> NoteState in
            // Die Ordner der Notiz zuerst auffrischen: Gezeigt wird, was dort jetzt liegt. Gelingt es nicht, gilt, was das
            // Gerät kennt; die Prüfung nach dem Öffnen versucht es noch einmal.
            _ = try? store.noteStamps(id)
            var note = try store.reconcilePages(noteID: id, now: time)
            // Eine Notiz, die Seiten nennt, von denen keine da ist, ist noch nicht geladen – sie bekommt keine neue Seite.
            var existing = try store.loadedPageIDs(of: note)
            if existing.isEmpty {
                note = try store.addPage(to: id, now: time).note
                existing = try store.existingPageIDs(of: note)
            }
            return NoteState(note: note, existing: existing)
        }
        if isResumed, loaded == nil ? !lastFailureWasNotLoaded : loaded?.note.isTrashed == true {
            errorMessage = nil
            isWaitingForStorage = false
            isResumeMissing = true
            return
        }
        guard let loaded else {
            isWaitingForStorage = lastFailureWasNotLoaded
            return
        }
        note = loaded.note
        pageIDs = loaded.existing
        // Ob es die Auftragsliste gibt, entscheidet, was zuerst erscheint.
        await reloadList()
        let remembered = defaults.string(forKey: lastPageKey).flatMap(RememberedPage.init(text:))
        switch PageMemory.start(remembered: remembered, target: initialPageID, pages: pageIDs, hasList: hasList) {
        case .list:
            pageIndex = 0
            listPage = 0
        case .page(let index):
            pageIndex = index
        }
        await loadCurrentPage()
        // Ohne bekannte Stände vergleicht die Prüfung nach dem Öffnen den ganzen Inhalt: Was der Anbieter zwischen
        // dem Lesen und jetzt geliefert hat, geht so nicht unter.
        knownStamps = [:]
        isLoaded = true
        isWaitingForStorage = !isPageLoaded
        if let initialAssignmentID {
            assignments.requestHighlight(initialAssignmentID)
        }
        if search.isActive {
            // Aus der Suche der Bibliothek geöffnet: Fundstellen über alle Seiten zählen, damit Zähler und Wechsel stimmen.
            await countMatches()
            prepareSearch()
        }
        checkStorage()
    }

    /// Notiz und ihre vorhandenen Seiten als Ergebnis eines Zugriffs.
    private struct NoteState: Sendable {
        /// Notiz.
        let note: NoteMetadata
        /// Vorhandene Seiten.
        let existing: [UUID]
        /// Neu entstandene Seite, falls die Aktion eine anlegt.
        var created: UUID?
    }

    /// Ergebnis des Herauslösens einer Seite.
    private struct ExtractState: Sendable {
        /// Vermerk für „Rückgängig“.
        let record: PageExtractRecord
        /// Notizbuch danach.
        let state: NoteState
    }

    /// Inhalt einer Seite als Ergebnis eines Zugriffs.
    private struct PageContent: Sendable {
        /// Beschreibung der Seite.
        let page: PageMetadata
        /// Daten der Handschrift.
        let drawing: Data?
        /// Anhänge der Seite nach Dateiname (PDF-Hintergrund, Bilder).
        let attachments: [String: Data]
        /// Stand der Zeichnungsdatei.
        let drawingStamp: FileStamp?
        /// Aufträge der Seite.
        let assignments: [Assignment]
        /// Notizzettel der Seite.
        let slips: [StoredSlip]
    }

    /// Lädt Beschreibung, Handschrift und Anhänge der gezeigten Seite.
    private func loadCurrentPage() async {
        guard let pageID = currentPageID else {
            return
        }
        let id = noteID
        let content = await run { store -> PageContent in
            // Die gezeigte Seite ist „im Blick“: Ihr Ordner wird aufgefrischt, bevor gelesen wird.
            try store.refreshPage(noteID: id, pageID: pageID)
            let page = try store.loadPage(noteID: id, pageID: pageID)
            var attachments: [String: Data] = [:]
            // Die PDF-Datei des Hintergrunds wird nicht mitgelesen: Sie ist einmal für die ganze Notiz geöffnet (SW-64).
            for name in page.referencedAttachments where name != page.background?.attachment {
                do {
                    attachments[name] = try store.loadAttachment(name, noteID: id)
                } catch where StorageError.isNotLoaded(error) {
                    throw error
                } catch {
                    continue
                }
            }
            let drawing = try store.loadDrawing(noteID: id, pageID: pageID)
            let stamp = store.files.stamp(store.paths.pageItem(StoragePaths.drawingFile, id, pageID))
            let assignments = try store.loadAssignments(noteID: id, pageID: pageID)
            let slips = try store.loadSlips(noteID: id, pageID: pageID)
            return PageContent(page: page, drawing: drawing, attachments: attachments, drawingStamp: stamp, assignments: assignments, slips: slips)
        }
        guard let content else {
            if lastFailureWasNotLoaded, currentPageID == pageID {
                clearUnloadedPage(pageID)
            }
            return
        }
        var backgroundImage: UIImage?
        if currentPageID == pageID, let reference = content.page.background {
            do {
                backgroundImage = try await PDFAttachments.shared.document(reference.attachment, noteID: id, service: service)
                    .flatMap { PDFSupport.image(of: $0, pageIndex: reference.pageIndex) }
            } catch {
                if currentPageID == pageID {
                    if StorageError.isNotLoaded(error) {
                        clearUnloadedPage(pageID)
                    } else {
                        errorMessage = ErrorText.message(for: error)
                    }
                }
                return
            }
        }
        guard currentPageID == pageID else {
            return
        }
        isPageLoaded = true
        isWaitingForStorage = false
        page = content.page
        // Drei Zustände der Handschrift: keine Datei (leer), lesbar, nicht lesbar. Nicht Lesbares gilt nie als leer (SW-74).
        let stored = content.drawing.map { InkHold.drawing($0) }
        let held = InkHold.strokes(service.heldInk, document: noteID, unit: RemovalLedger.unit(page: pageID))
        if case .some(.none) = stored {
            isDrawingUnreadable = true
            drawing = PKDrawing(strokes: held)
        } else {
            isDrawingUnreadable = false
            drawing = (stored ?? nil) ?? PKDrawing()
        }
        hasHeldInk = !held.isEmpty
        pendingUnreadable = nil
        background = backgroundImage
        var loadedImages: [String: UIImage] = [:]
        for element in content.page.elements where element.kind == .image {
            if let name = element.attachment, let data = content.attachments[name], let image = UIImage(data: data) {
                loadedImages[name] = image
            }
        }
        images = loadedImages
        hasUnsavedDrawing = false
        isPageDirty = false
        needsPageSave = false
        baseDrawing = isDrawingUnreadable ? PKDrawing() : drawing
        diskDrawingData = content.drawing
        diskDrawingStamp = content.drawingStamp
        pendingRemoteDrawing = nil
        basePage = content.page
        pageUnlistedSince = nil
        wroteWhilePageMissing = false
        remember()
        assignments.adopt(pageID: pageID, items: content.assignments)
        slips.adopt(pageID: pageID, stored: content.slips)
        contentVersion += 1
        layoutTask?.cancel()
        layoutRequestedFor = nil
        // Führt die Ablage einen Strich wieder, den der Nutzer hier entfernt hat (ein anderes Gerät hat ihn aus
        // einem veralteten Stand zurückgeschrieben), bleibt er entfernt; der bereinigte Stand wird geschrieben.
        if isDrawingUnreadable {
            logDecision("nicht lesbar", file: StoragePaths.drawingFile, detail: "zurückgehaltene eigene Striche: \(held.count)")
            reportUnreadable(String(localized: "Die Handschrift dieser Seite kann auf diesem Gerät nicht gelesen werden. Sie bleibt unverändert erhalten."))
        } else {
            if !held.isEmpty {
                // Eigene Striche, die das Gerät zurückgehalten hat, solange die Seite nicht lesbar war, kommen jetzt dazu.
                let merged = InkHold.merged(held, into: drawing, removed: removedStrokeKeys)
                if DrawingMerger.isSame(merged, drawing) {
                    releaseHeldInk(pageID)
                } else {
                    logDecision("zusammengeführt", file: StoragePaths.drawingFile, detail: "zurückgehaltene eigene Striche: \(held.count)")
                    drawing = merged
                    hasUnsavedDrawing = true
                    isPageDirty = true
                    scheduleSave()
                }
            }
            if let cleaned = DrawingMerger.dropping(removedStrokeKeys, from: drawing) {
                logDecision("bereinigt", file: StoragePaths.drawingFile, detail: "hier entfernte Striche: \(drawing.strokes.count - cleaned.strokes.count)")
                drawing = cleaned
                hasUnsavedDrawing = true
                isPageDirty = true
                scheduleSave()
            }
        }
        await refreshSearchMarks()
    }

    /// Leert die Anzeige für eine Seite, die noch nicht geladen ist. Bis sie da ist, wird nichts geschrieben.
    ///
    /// - Parameter pageID: Kennung der gezeigten Seite.
    private func clearUnloadedPage(_ pageID: UUID) {
        isPageLoaded = false
        isWaitingForStorage = true
        saveTask?.cancel()
        saveTask = nil
        page = nil
        drawing = PKDrawing()
        isDrawingUnreadable = false
        hasHeldInk = false
        pendingUnreadable = nil
        background = nil
        images = [:]
        hasUnsavedDrawing = false
        isPageDirty = false
        needsPageSave = false
        baseDrawing = drawing
        diskDrawingData = nil
        diskDrawingStamp = nil
        pendingRemoteDrawing = nil
        basePage = nil
        assignments.adopt(pageID: pageID, items: [])
        slips.adopt(pageID: nil, stored: [])
        contentVersion += 1
    }

    /// Speichert alles Offene, beendet die Nachschau und vermerkt die Änderung an der Notiz.
    ///
    /// Fehlt die Beschreibung der Notiz gerade in der Ablage, ohne dass der
    /// Nutzer schon gefragt wurde, wird noch einmal nachgesehen: Ist sie
    /// wieder da, wird gespeichert; fehlt sie weiter und gibt es
    /// ungespeicherte Änderungen, wird die Notiz zurückgeschrieben, damit
    /// nichts stillschweigend verloren geht.
    func close() async {
        isClosed = true
        retry.cancel()
        listRetry.cancel()
        graceCheck.cancel()
        stopChecking()
        layoutTask?.cancel()
        searchTask?.cancel()
        prepareTask?.cancel()
        if hasUnsavedDrawing || needsPageSave {
            // Woanders gelöscht? Dann wird die Notiz mit dem Ungeschriebenen zurückgeschrieben, statt es zu verlieren.
            _ = await ensurePresent()
        }
        if isSuspended, externalNotice == nil {
            deletionGrace = .zero
            await syncFromStorage()
            if isSuspended, hasUnsavedDrawing || needsPageSave {
                await keepDeletedNote()
            }
        }
        await flush()
        PDFAttachments.shared.closeAll()
        guard hasChanges, !isSuspended else {
            return
        }
        hasChanges = false
        let id = noteID
        let time = now()
        let changed = changedAt
        let updated = await run { store in
            try store.updateNote(id, now: time) { note in
                // Hat ein anderes Gerät die Notiz in den Papierkorb gelegt und wurde sie danach hier geändert, bleibt sie erhalten.
                if DeletionRule.outcome(deletedAt: note.trashedAt, changedAt: changed) == .kept {
                    note.trashedAt = nil
                }
            }
        }
        if let note = updated {
            self.note = note
            writeGeneration += 1
            onNoteChange(note)
        }
    }

    // MARK: - Speichern

    /// Übernimmt die geänderte Handschrift von der Zeichenfläche und plant das Speichern.
    ///
    /// - Parameter drawing: aktuelle Handschrift.
    func drawingChanged(_ drawing: PKDrawing) {
        guard isPageLoaded else {
            return
        }
        if isDrawingUnreadable {
            // Die Seite ist gesperrt. Kommt dennoch ein Strich an (er war beim Sperren in Arbeit), bleibt er auf dem Gerät.
            self.drawing = drawing
            holdOwnInk(drawing.strokes)
            return
        }
        search.clear()
        noteRemovals(from: self.drawing, to: drawing)
        self.drawing = drawing
        hasUnsavedDrawing = true
        isPageDirty = true
        hasChanges = true
        scheduleSave()
    }

    /// Vermerkt je Gerät, welche Striche der Nutzer mit einer Änderung entfernt oder zurückgeholt hat (SW-47).
    ///
    /// Damit unterscheidet das Zusammenführen später „hier entfernt“ von „dort neu“ (`RemovalLedger`).
    ///
    /// - Parameters:
    ///   - old: Handschrift vor der Änderung.
    ///   - new: Handschrift nach der Änderung.
    private func noteRemovals(from old: PKDrawing, to new: PKDrawing) {
        guard let ledger = service.removalLedger, let pageID = currentPageID else {
            return
        }
        ledger.note(before: DrawingMerger.keys(old), after: DrawingMerger.keys(new), document: noteID, unit: RemovalLedger.unit(page: pageID))
    }

    /// Merkmale der Striche, die der Nutzer auf der gezeigten Seite auf diesem Gerät entfernt hat.
    ///
    /// - Returns: Merkmale; leer ohne Vermerk oder ohne gezeigte Seite.
    private var removedStrokeKeys: Set<String> {
        guard let ledger = service.removalLedger, let pageID = currentPageID else {
            return []
        }
        return ledger.removed(document: noteID, unit: RemovalLedger.unit(page: pageID))
    }

    /// Plant das Speichern der Handschrift nach einer kurzen Pause; eine frühere Planung verfällt.
    private func scheduleSave() {
        saveTask?.cancel()
        let delay = saveDelay.noteChange(at: ProcessInfo.processInfo.systemUptime)
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            if !Task.isCancelled {
                await self?.saveDrawing(forced: false)
            }
        }
    }

    /// Schreibt die Handschrift der gezeigten Seite, falls sie geändert wurde.
    ///
    /// Verarbeitung: Es schreibt immer nur ein Vorgang; weitere warten.
    /// Warten fremde Striche auf das Zusammenführen, geschieht das zuerst –
    /// beim verzögerten Speichern nur, wenn gerade nicht geschrieben wird,
    /// sonst wird das Speichern neu geplant.
    ///
    /// - Parameter forced: `true` beim Blättern, Schließen und Wechsel in den Hintergrund:
    ///   Es wird in jedem Fall zusammengeführt und geschrieben.
    private func saveDrawing(forced: Bool) async {
        while let running = drawingSaveTask {
            await running.value
        }
        guard !isSuspended, isPageLoaded, currentPageID != nil else {
            return
        }
        if pendingRemoteDrawing != nil || pendingUnreadable != nil {
            guard forced || (isCanvasIdle?() ?? true) else {
                scheduleSave()
                return
            }
            mergeRemoteDrawing()
        }
        // Nicht Lesbares wird nie überschrieben (SW-74).
        guard hasUnsavedDrawing, !isDrawingUnreadable else {
            return
        }
        let task = Task { [weak self] in
            await self?.writeDrawing(forced: forced)
            self?.drawingSaveTask = nil
        }
        drawingSaveTask = task
        await task.value
    }

    /// Schreibt die Handschrift über den bekannten Stand der Ablage.
    ///
    /// Verarbeitung: Liegt in der Ablage inzwischen ein anderer Stand, wird
    /// nichts überschrieben. Der fremde Stand wird mit dem eigenen
    /// zusammengeführt und das Ergebnis geschrieben. Fehlt die Datei, klärt
    /// erst der Abgleich, ob die Seite woanders gelöscht wurde.
    ///
    /// - Parameter forced: `true`, wenn auch während des Schreibens zusammengeführt werden darf.
    private func writeDrawing(forced: Bool) async {
        guard await ensurePresent() else {
            return
        }
        for _ in 0..<Self.maximumSaveAttempts {
            guard hasUnsavedDrawing, !isDrawingUnreadable, !isSuspended, let pageID = currentPageID else {
                return
            }
            hasUnsavedDrawing = false
            saveDelay.noteSaved()
            let snapshot = drawing
            let data = snapshot.dataRepresentation()
            let id = noteID
            let known = diskDrawingData
            let stamp = diskDrawingStamp
            let result = await run { store -> DrawingSaveResult in
                let result = try store.saveDrawing(data, replacing: known, knownStamp: stamp, noteID: id, pageID: pageID)
                if case .written = result {
                    try store.removeRecognizedText(noteID: id, pageID: pageID)
                }
                return result
            }
            guard currentPageID == pageID else {
                return
            }
            switch result {
            case .written(let newStamp):
                writeGeneration += 1
                diskDrawingData = data
                diskDrawingStamp = newStamp
                if pendingRemoteDrawing == nil {
                    baseDrawing = snapshot
                }
                if hasHeldInk, DrawingMerger.isSame(snapshot, drawing) {
                    releaseHeldInk(pageID)
                }
                return
            case .changedElsewhere(let foreign):
                hasUnsavedDrawing = true
                guard let foreign else {
                    await syncFromStorage()
                    guard currentPageID == pageID, hasUnsavedDrawing, !isSuspended else {
                        return
                    }
                    diskDrawingData = nil
                    diskDrawingStamp = nil
                    wroteWhilePageMissing = true
                    continue
                }
                guard let remote = InkHold.drawing(foreign) else {
                    // Der fremde Stand ist nicht lesbar: Er bleibt, wie er ist; die eigenen Striche hält das Gerät zurück.
                    noteUnreadable(foreign)
                    if forced || (isCanvasIdle?() ?? true) {
                        mergeRemoteDrawing()
                    } else {
                        announceRemoteDrawing()
                    }
                    return
                }
                diskDrawingData = foreign
                diskDrawingStamp = nil
                pendingRemoteDrawing = remote
                guard forced || (isCanvasIdle?() ?? true) else {
                    announceRemoteDrawing()
                    return
                }
                mergeRemoteDrawing()
            case nil:
                hasUnsavedDrawing = true
                return
            }
        }
    }

    /// Speichert sofort: Handschrift und – wenn die Seite geändert wurde – ihr Vorschaubild.
    ///
    /// Vorher wird übernommen, was die Oberfläche noch nicht gemeldet hat (Text, der gerade getippt wird).
    func flush() async {
        commitPendingInput()
        saveTask?.cancel()
        saveTask = nil
        await saveDrawing(forced: true)
        await pageSaveTask?.value
        await assignments.waitForWrites()
        await slips.flush()
        await previewTask?.value
        guard isPageDirty, !isSuspended, let pageID = currentPageID, let input = renderInput else {
            return
        }
        isPageDirty = false
        guard !isDrawingUnreadable else {
            // Ohne die nicht lesbare Handschrift wäre das Bild unvollständig: Das vorhandene bleibt stehen (SW-74).
            logDecision("nicht gezeichnet", file: StoragePaths.previewFile, detail: "Handschrift auf diesem Gerät nicht lesbar")
            return
        }
        let id = noteID
        if let data = PageRenderer.previewData(input) {
            let saved: Bool? = await run { store in
                try store.savePreview(data, noteID: id, pageID: pageID)
                return true
            }
            if saved == true {
                previewStamp = now()
            }
        }
    }

    // MARK: - Seiten

    /// Zeigt eine andere Seite; die bisherige wird vorher gespeichert. Die Auftragsliste weicht der Seite.
    ///
    /// - Parameter index: Position der Seite.
    func goToPage(_ index: Int) async {
        guard pageIDs.indices.contains(index) else {
            return
        }
        guard index != pageIndex else {
            if listPage != nil {
                listPage = nil
                remember()
            }
            return
        }
        await flush()
        pageIndex = index
        listPage = nil
        await loadCurrentPage()
    }

    // MARK: - Auftragsliste des Notizbuchs und Blättern

    /// `true`, wenn vor der ersten Seite die erzeugte Auftragsliste steht: in Notizbüchern mit mindestens einem Auftrag, offen oder erledigt (SW-53).
    ///
    /// Die eine Stelle dafür: Blättern, „Zum Anfang“, Seitenübersicht, gemerkte Seite und PDF-Export richten sich danach.
    var hasList: Bool {
        note?.kind == .notebook && hasEntries
    }

    /// `true`, wenn die Notiz nach allem, was geladen ist, Aufträge hat.
    private(set) var hasEntries = false

    /// `true`, solange die Auftragsliste anstelle einer Seite gezeigt wird.
    var isListShown: Bool {
        listPage != nil
    }

    /// Papier der Auftragsliste: das Papier des Notizbuchs.
    var listPaper: PaperSettings {
        note?.defaultPaper ?? .standard
    }

    /// Lage der Zeilen der Auftragsliste auf ihrem Papier.
    var listLayout: AssignmentBookLayout {
        AssignmentBookLayout(style: listPaper.style, pageSize: listPaper.format.size)
    }

    /// Liest die Aufträge der Notiz und baut die Listenseiten neu.
    ///
    /// Geschieht beim Öffnen, beim Aufschlagen der Liste, nach jeder eigenen Änderung an
    /// Aufträgen oder Seiten und wenn ein anderes Gerät Aufträge geändert hat. Lose Notizen haben
    /// keine Auftragsliste. Mit dem ersten Auftrag kommt die Liste hinzu, mit dem letzten verschwindet
    /// sie; steht sie dann gerade offen, erscheint Seite 1. Solange Aufträge noch nicht geladen sind,
    /// gilt „keiner gefunden“ nicht als „es gibt keinen“: Der bisherige Stand bleibt, und es wird erneut gelesen.
    func reloadList() async {
        guard let note, note.kind == .notebook else {
            return
        }
        let (entries, isComplete) = await assignments.listing(of: note)
        if !isComplete {
            scheduleListRetry()
        }
        guard isComplete || !entries.isEmpty else {
            return
        }
        hasEntries = !entries.isEmpty
        let pages = AssignmentBook.pages(entries, linesPerPage: listLayout.linesPerPage)
        if pages != listPages {
            listPages = pages
            listVersion += 1
        }
        if let shown = listPage, shown >= pages.count {
            listPage = pages.count - 1
        }
        if listPage != nil, !hasEntries {
            await goToPage(0)
        }
    }

    /// Plant, die Aufträge erneut zu lesen, weil sie auf diesem Gerät noch nicht alle angekommen sind.
    private func scheduleListRetry() {
        guard !isClosed else {
            return
        }
        listRetry.schedule { [weak self] in
            await self?.reloadList()
        }
    }

    /// Wartet den geplanten neuen Versuch für die Auftragsliste ab (für Tests).
    func waitForListRetry() async {
        await listRetry.wait()
    }

    /// Wartet, bis die Auftragsliste nach einer Änderung neu gebaut ist.
    func waitForList() async {
        await listTask?.value
    }

    /// Schlägt die Auftragsliste auf; die gezeigte Seite wird vorher gespeichert.
    ///
    /// - Parameter page: Listenseite ab 0; Werte außerhalb zeigen die erste bzw. letzte.
    func showList(page: Int = 0) async {
        guard note?.kind == .notebook, isLoaded else {
            return
        }
        await flush()
        await reloadList()
        guard hasList else {
            return
        }
        listPage = min(max(page, 0), listPages.count - 1)
        remember()
    }

    /// `true`, wenn es vor dem Gezeigten noch etwas gibt: eine Seite, eine Listenseite oder die Auftragsliste.
    var canGoBack: Bool {
        if let shown = listPage {
            return shown > 0
        }
        return pageIndex > 0 || hasList
    }

    /// `true`, wenn nach dem Gezeigten noch etwas folgt.
    var canGoForward: Bool {
        listPage != nil ? pageCount > 0 : pageIndex < pageCount - 1
    }

    /// Blättert eine Seite zurück; vor der ersten Seite eines Notizbuchs steht die Auftragsliste.
    func goBack() async {
        if let shown = listPage {
            listPage = max(shown - 1, 0)
        } else if pageIndex > 0 {
            await goToPage(pageIndex - 1)
        } else {
            await showList(page: .max)
        }
    }

    /// Blättert eine Seite vor; nach der letzten Listenseite folgt Seite 1.
    func goForward() async {
        if let shown = listPage {
            if shown < listPages.count - 1 {
                listPage = shown + 1
            } else {
                await goToPage(0)
            }
        } else {
            await goToPage(pageIndex + 1)
        }
    }

    /// Was ein Zug über den Rand aufschlägt.
    ///
    /// - Parameter direction: Richtung des Blätterns.
    /// - Returns: Richtung und Bezeichnung der Zielseite; `nil`, wenn dort nichts mehr kommt – am Ende entsteht keine neue Seite.
    func turnTarget(_ direction: PageTurnDirection) -> PageTurnTarget? {
        guard isLoaded, direction == .next ? canGoForward : canGoBack else {
            return nil
        }
        let leadsToList: Bool
        if let shown = listPage {
            leadsToList = direction == .previous || shown < listPages.count - 1
        } else {
            leadsToList = direction == .previous && pageIndex == 0
        }
        if leadsToList {
            return PageTurnTarget(direction: direction, label: String(localized: "Aufträge"), isList: true)
        }
        let index = listPage != nil ? 0 : pageIndex + (direction == .next ? 1 : -1)
        return PageTurnTarget(direction: direction, label: String(localized: "Seite \(String(index + 1))"))
    }

    /// Blättert nach einem Zug über den Rand.
    ///
    /// - Parameter direction: Richtung des Blätterns.
    func turn(_ direction: PageTurnDirection) async {
        switch direction {
        case .previous where canGoBack: await goBack()
        case .next where canGoForward: await goForward()
        default: break
        }
    }

    /// Zeigt den Anfang: im Notizbuch die Auftragsliste, sonst die erste Seite.
    func goToFirst() async {
        if hasList {
            await showList()
        } else {
            await goToPage(0)
        }
    }

    /// Zeigt die letzte Seite.
    func goToLast() async {
        await goToPage(pageCount - 1)
    }

    /// `true`, wenn der Anfang schon gezeigt wird.
    var isAtFirst: Bool {
        hasList ? listPage == 0 : pageIndex == 0
    }

    /// `true`, wenn die letzte Seite schon gezeigt wird.
    var isAtLast: Bool {
        listPage == nil && pageIndex >= pageCount - 1
    }

    /// Fügt hinter einer Seite eine neue Seite ein und zeigt sie.
    ///
    /// Die neue Seite bekommt das Papier der Seite, hinter der sie eingefügt wird, sofern diese
    /// keine PDF-Seite ist – auch dann, wenn gerade eine andere Seite gezeigt wird (Kontextmenü
    /// der Seitenübersicht). Aus der Auftragsliste heraus entsteht die neue Seite als erste
    /// Seite, mit dem Papier des Notizbuchs.
    ///
    /// - Parameter pageID: Seite, hinter der eingefügt wird; `nil` = die gezeigte Seite.
    func addPage(after pageID: UUID? = nil) async {
        await flush()
        let id = noteID
        let time = now()
        let isFromList = pageID == nil && listPage != nil
        let current = isFromList ? nil : pageID ?? currentPageID
        let state = await run { store -> NoteState in
            let note = try store.loadNote(id)
            let position = isFromList ? 0 : current.flatMap { note.pageIDs.firstIndex(of: $0) }.map { $0 + 1 }
            var reference: PageMetadata?
            do {
                reference = try current.map { try store.loadPage(noteID: id, pageID: $0) }
            } catch where StorageError.isNotLoaded(error) {
                // Die Seite ist nur noch nicht angekommen: Die neue Seite soll ihr Papier bekommen, nicht irgendeines.
                throw error
            } catch {
                // Die Seite lässt sich nicht lesen. Eine neue Seite muss sich trotzdem anlegen lassen: mit dem Papier der Notiz.
                store.files.logFailure("Papier der Seite nicht lesbar, neue Seite mit dem Papier der Notiz", error, at: store.paths.note(id))
            }
            let paper = reference?.background == nil ? reference?.paper : nil
            let result = try store.addPage(to: id, at: position, paper: paper, now: time)
            return NoteState(note: result.note, existing: try store.existingPageIDs(of: result.note), created: result.page.id)
        }
        await show(state)
    }

    /// Dupliziert eine Seite und zeigt die Kopie.
    ///
    /// - Parameter pageID: Kennung der Vorlage.
    func duplicatePage(_ pageID: UUID) async {
        await flush()
        let id = noteID
        let time = now()
        let state = await run { store -> NoteState in
            let result = try store.duplicatePage(noteID: id, pageID: pageID, now: time)
            return NoteState(note: result.note, existing: try store.existingPageIDs(of: result.note), created: result.page.id)
        }
        await show(state)
    }

    /// Löscht eine Seite; war es die gezeigte, erscheint die Nachbarseite.
    ///
    /// - Parameter pageID: Kennung der Seite.
    func deletePage(_ pageID: UUID) async {
        await flush()
        let id = noteID
        let time = now()
        let shown = currentPageID
        let position = pageIndex
        let state = await run { store -> NoteState in
            let note = try store.removePage(noteID: id, pageID: pageID, now: time)
            return NoteState(note: note, existing: try store.existingPageIDs(of: note))
        }
        guard let state else {
            return
        }
        adopt(state.note, existing: state.existing)
        if let shown, shown != pageID, let index = pageIDs.firstIndex(of: shown) {
            pageIndex = index
        } else {
            pageIndex = min(position, max(pageIDs.count - 1, 0))
            await loadCurrentPage()
        }
        await reloadList()
    }

    /// Löst eine Seite des Notizbuchs als eigene lose Notiz heraus (SW-51); das Notizbuch bleibt geöffnet.
    ///
    /// Danach steht der Hinweis mit „Rückgängig“ bereit; er verschwindet nach einigen Sekunden.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite.
    ///   - isMove: `true` entfernt die Seite danach aus dem Notizbuch, `false` lässt sie stehen.
    func extractPage(_ pageID: UUID, isMove: Bool) async {
        await flush()
        guard let note, let position = pageIDs.firstIndex(of: pageID) else {
            return
        }
        await extract([pageID], as: .looseNote, title: String(localized: "\(note.title) – Seite \(String(position + 1))"), isMove: isMove)
    }

    /// Bringt gewählte Seiten in ein neues Notizbuch (SW-66); dieses Notizbuch bleibt geöffnet, die Auswahl endet.
    ///
    /// Eine Seite, deren Handschrift dieses Gerät nicht lesen kann, wird nicht verschoben; eine Meldung sagt es.
    ///
    /// - Parameters:
    ///   - ids: Kennungen der Seiten.
    ///   - isMove: `true` entfernt die Seiten danach aus diesem Notizbuch, `false` lässt sie stehen.
    func extractPages(_ ids: [UUID], isMove: Bool) async {
        await flush()
        guard let note, let movable = isMove ? await readablePages(of: ids) : ids, !movable.isEmpty else {
            return
        }
        let count = movable.count
        let title = count == 1 ? String(localized: "\(note.title) – 1 Seite") : String(localized: "\(note.title) – \(String(count)) Seiten")
        await extract(movable, as: .notebook, title: title, isMove: isMove)
    }

    /// Löst Seiten als neues Dokument heraus und zeigt den Hinweis mit „Rückgängig“.
    ///
    /// - Parameters:
    ///   - ids: Kennungen der Seiten.
    ///   - kind: lose Notiz oder Notizbuch.
    ///   - title: Titel des neuen Dokuments.
    ///   - isMove: `true` entfernt die Seiten danach aus dem Notizbuch.
    private func extract(_ ids: [UUID], as kind: NoteKind, title: String, isMove: Bool) async {
        let id = noteID
        let time = now()
        // Das Gerät merkt sich die entstehende Notiz: Bleibt nach einem Abbruch ein halber Ordner liegen, wird er weggeräumt (SW-78).
        let newID = UUID()
        UnfinishedExtract.begin(newID, defaults: defaults)
        let done = await run { store -> ExtractState in
            let record = try store.extractPages(ids, from: id, as: kind, title: title, isMove: isMove, now: time, noteID: newID)
            let notebook = try store.loadNote(id)
            return ExtractState(record: record, state: NoteState(note: notebook, existing: try store.existingPageIDs(of: notebook)))
        }
        await UnfinishedExtract.end(newID, isDone: done != nil, service: service, defaults: defaults)
        guard let done else {
            reportPagesNotLoaded()
            return
        }
        selection.end()
        onNoteChange(done.record.note)
        if isMove {
            await adoptPages(done.state, without: Set(ids))
        }
        show(done.record)
    }

    /// Sagt, dass eine Aktion an Seiten nicht möglich war, weil noch nicht alles geladen ist; geschrieben wurde dann nichts.
    private func reportPagesNotLoaded() {
        if lastFailureWasNotLoaded {
            errorMessage = ErrorText.message(for: StorageError.notLoaded(StoragePaths.pagesDirectory))
        }
    }

    /// Lässt Seiten aus, deren Handschrift – auch auf einem Notizzettel – dieses Gerät nicht lesen kann, und meldet es (SW-74).
    ///
    /// - Parameter ids: Kennungen der Seiten.
    /// - Returns: übrige Seiten; `nil`, wenn sich das nicht feststellen ließ (mit Meldung).
    private func readablePages(of ids: [UUID]) async -> [UUID]? {
        let id = noteID
        let readable = await run { store in
            try ids.filter { pageID in
                let inks = [try store.loadDrawing(noteID: id, pageID: pageID)] + (try store.loadSlips(noteID: id, pageID: pageID)).map(\.ink)
                return inks.compactMap { $0 }.allSatisfy { InkHold.isReadable($0) }
            }
        }
        guard let readable else {
            reportPagesNotLoaded()
            return nil
        }
        let left = ids.count - readable.count
        if left == 1 {
            errorMessage = String(localized: "1 Seite bleibt, wo sie ist: Ihre Handschrift kann auf diesem Gerät nicht gelesen werden.")
        } else if left > 1 {
            errorMessage = String(localized: "\(String(left)) Seiten bleiben, wo sie sind: Ihre Handschrift kann auf diesem Gerät nicht gelesen werden.")
        }
        return readable
    }

    /// Löscht gewählte Seiten in einem Zug (SW-66); danach steht der Hinweis mit „Rückgängig“ bereit, die Auswahl endet.
    ///
    /// - Parameter ids: Kennungen der Seiten.
    func deletePages(_ ids: [UUID]) async {
        await flush()
        guard let deletable = await readablePages(of: ids), !deletable.isEmpty else {
            return
        }
        let id = noteID
        let time = now()
        let directory = RemovedPages.newDirectory()
        let done = await run { store -> (state: NoteState, record: PageRemovalRecord) in
            let removed = try store.removePages(deletable, from: id, keepingIn: directory, now: time)
            return (NoteState(note: removed.note, existing: try store.existingPageIDs(of: removed.note)), removed.record)
        }
        guard let done else {
            RemovedPages.discard(directory)
            reportPagesNotLoaded()
            return
        }
        selection.end()
        await adoptPages(done.state, without: Set(deletable))
        show(done.record)
    }

    /// Nimmt das Löschen gewählter Seiten zurück; der Hinweis verschwindet erst, wenn es gelungen ist (SW-77).
    func undoRemoval() async {
        guard let record = removalNotice, !isUndoingExtract else {
            return
        }
        isUndoingExtract = true
        defer { isUndoingExtract = false }
        extractTask?.cancel()
        await flush()
        let time = now()
        let done = await run { store -> NoteState in
            let note = try store.undoRemoval(record, now: time)
            return NoteState(note: note, existing: try store.existingPageIDs(of: note))
        }
        guard let done else {
            reportPagesNotLoaded()
            show(record)
            return
        }
        dismissExtractNotice()
        await adoptPages(done, without: Set([record.replacementID].compactMap { $0 }))
    }

    /// Zeigt den Hinweis zum Löschen und lässt ihn nach einigen Sekunden verschwinden; danach ist der Inhalt der Seiten fort.
    ///
    /// - Parameter record: Vermerk für „Rückgängig“.
    private func show(_ record: PageRemovalRecord) {
        extractTask?.cancel()
        extractNotice = nil
        if let old = removalNotice, old != record {
            RemovedPages.discard(old.directory)
        }
        removalNotice = record
        hideNoticeLater()
    }

    /// Blendet den Hinweis nach der üblichen Zeit aus.
    private func hideNoticeLater() {
        extractTask = Task { [weak self] in
            try? await Task.sleep(for: self?.timing.notice ?? .zero)
            if !Task.isCancelled {
                self?.dismissExtractNotice()
            }
        }
    }

    /// Nimmt das zuletzt gemeldete Herauslösen zurück: Die Seite steht wieder an ihrer Stelle, die neue Notiz verschwindet.
    ///
    /// Der Hinweis verschwindet erst, wenn das Zurücknehmen gelungen ist (SW-77). Scheitert es, erscheint die Meldung,
    /// und der Hinweis bleibt für einen erneuten Versuch stehen. Solange ein Versuch läuft, löst ein weiterer Tipp nichts aus.
    func undoExtract() async {
        guard let record = extractNotice, !isUndoingExtract else {
            return
        }
        isUndoingExtract = true
        defer { isUndoingExtract = false }
        // Solange der Versuch läuft, verschwindet der Hinweis nicht von selbst.
        extractTask?.cancel()
        await flush()
        let time = now()
        let id = noteID
        let done = await run { store -> (state: NoteState, trashed: NoteMetadata?) in
            let undone = try store.undoExtract(record, now: time)
            let note = try store.loadNote(id)
            return (NoteState(note: note, existing: try store.existingPageIDs(of: note)), undone.trashed)
        }
        guard let done else {
            reportPagesNotLoaded()
            if extractNotice == record {
                show(record)
            }
            return
        }
        if extractNotice == record {
            dismissExtractNotice()
        }
        if let trashed = done.trashed {
            onNoteChange(trashed)
        } else {
            onNoteRemoved(record.note.id)
        }
        if record.isMove {
            await adoptPages(done.state, without: Set([record.replacementID].compactMap { $0 }))
        }
    }

    /// Übernimmt eine geänderte Seitenfolge; die gezeigte Seite bleibt, ist sie fort, erscheint die Nachbarseite.
    ///
    /// - Parameters:
    ///   - state: Notiz und ihre vorhandenen Seiten.
    ///   - gone: Seiten, die nicht mehr zur Notiz gehören.
    private func adoptPages(_ state: NoteState, without gone: Set<UUID>) async {
        let shown = currentPageID
        let position = pageIndex
        adopt(state.note, existing: state.existing)
        if let shown, !gone.contains(shown), let index = pageIDs.firstIndex(of: shown) {
            pageIndex = index
            remember()
        } else {
            pageIndex = min(position, max(pageIDs.count - 1, 0))
            await loadCurrentPage()
        }
        previewStamp = now()
        await reloadList()
    }

    /// Zeigt den Hinweis zum Herauslösen und lässt ihn nach einigen Sekunden verschwinden.
    ///
    /// - Parameter record: Vermerk für „Rückgängig“.
    private func show(_ record: PageExtractRecord) {
        dismissExtractNotice()
        extractNotice = record
        hideNoticeLater()
    }

    /// Blendet den Hinweis zum Herauslösen oder Löschen aus; „Rückgängig“ steht danach nicht mehr bereit.
    func dismissExtractNotice() {
        extractTask?.cancel()
        extractTask = nil
        extractNotice = nil
        if let removalNotice {
            RemovedPages.discard(removalNotice.directory)
        }
        removalNotice = nil
    }

    /// Verschiebt eine Seite um eine Position nach vorn oder hinten.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite.
    ///   - offset: `-1` = nach vorn, `1` = nach hinten.
    func movePage(_ pageID: UUID, by offset: Int) async {
        guard let from = pageIDs.firstIndex(of: pageID), pageIDs.indices.contains(from + offset) else {
            return
        }
        await movePage(pageID, onto: pageIDs[from + offset])
    }

    /// Setzt eine Seite an die Stelle einer anderen; die Seiten dazwischen rücken auf.
    ///
    /// Die gezeigte Seite bleibt die gezeigte.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite, die verschoben wird.
    ///   - neighbor: Kennung der Seite, deren Stelle sie einnimmt.
    func movePage(_ pageID: UUID, onto neighbor: UUID) async {
        guard pageID != neighbor, pageIDs.contains(pageID), pageIDs.contains(neighbor) else {
            return
        }
        let id = noteID
        let time = now()
        let shown = currentPageID
        let state = await run { store -> NoteState in
            let note = try store.loadNote(id)
            guard let target = note.pageIDs.firstIndex(of: neighbor) else {
                throw StorageError.notFound(neighbor.uuidString)
            }
            let moved = try store.movePage(noteID: id, pageID: pageID, to: target, now: time)
            return NoteState(note: moved, existing: try store.existingPageIDs(of: moved))
        }
        guard let state else {
            return
        }
        adopt(state.note, existing: state.existing)
        if let shown, let index = pageIDs.firstIndex(of: shown) {
            pageIndex = index
        }
        remember()
        await reloadList()
    }

    /// Übernimmt das Ergebnis einer Aktion, die eine Seite anlegt, und zeigt die neue Seite.
    ///
    /// - Parameter state: Ergebnis der Aktion oder `nil` bei einem Fehler.
    private func show(_ state: NoteState?) async {
        guard let state else {
            return
        }
        adopt(state.note, existing: state.existing)
        if let created = state.created, let index = pageIDs.firstIndex(of: created) {
            pageIndex = index
            listPage = nil
            await loadCurrentPage()
        }
        await reloadList()
    }

    /// Ändert das Papier der gezeigten Seite.
    ///
    /// Das Vorschaubild wird sofort neu gezeichnet, nicht erst beim Verlassen der Seite: Die
    /// Seitenübersicht kann neben dem Blatt stehen und zeigte sonst noch das alte Papier.
    ///
    /// - Parameters:
    ///   - style: neue Lineatur oder `nil`.
    ///   - format: neues Format oder `nil`; Seiten mit PDF-Hintergrund behalten ihre Größe.
    func setPaper(style: PaperStyle? = nil, format: PaperFormat? = nil) async {
        guard var changed = page else {
            return
        }
        if let style {
            changed.paper.style = style
        }
        if let format, changed.background == nil {
            changed.paper.format = format
            changed.size = PageSize(format.size)
        }
        guard changed != page else {
            return
        }
        await savePage(changed)
        await flush()
    }

    /// Übernimmt eine geänderte Beschreibung der gezeigten Seite und speichert sie.
    ///
    /// - Parameter changed: geänderte Beschreibung.
    func savePage(_ changed: PageMetadata) async {
        guard changed != page else {
            return
        }
        applyPage(changed, refreshesCanvas: true)
        await pageSaveTask?.value
    }

    /// Übernimmt geänderte Textfelder und Bilder der gezeigten Seite von der Zeichenfläche.
    ///
    /// - Parameter elements: Elemente in Zeichenreihenfolge.
    func updateElements(_ elements: [PageElement]) {
        guard var changed = page, changed.elements != elements else {
            return
        }
        search.clear()
        changed.elements = elements
        applyPage(changed, refreshesCanvas: false)
    }

    // MARK: - Suche in der Notiz

    /// Öffnet die Suche in der Notiz und bereitet im Hintergrund die Seiten vor, deren Text noch nicht erkannt ist.
    func openSearch() {
        search.open()
        prepareSearch()
    }

    /// Beendet die Suche; die Markierungen sind fort.
    func closeSearch() {
        searchTask?.cancel()
        searchRetry.cancel()
        prepareTask?.cancel()
        isSearchPrepared = false
        search.clear()
    }

    /// Übernimmt den Text des Suchfelds und zählt nach kurzer Pause die Fundstellen der Notiz.
    ///
    /// - Parameters:
    ///   - text: Text des Suchfelds.
    ///   - delay: Pause, in der weitere Eingaben die Suche noch einmal aufschieben.
    func setSearchText(_ text: String, delay: Duration) {
        guard search.setQuery(text) else {
            return
        }
        searchTask?.cancel()
        searchTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else {
                return
            }
            await self?.countMatches()
        }
    }

    /// Wartet, bis die laufende Suche gezählt und die Vorbereitung der Seiten beendet ist.
    func waitForSearch() async {
        await prepareTask?.value
        await searchTask?.value
        await layoutTask?.value
    }

    /// Zählt die Fundstellen je Seite und markiert die der gezeigten Seite.
    ///
    /// Es gilt die Regel der Bibliothek: Alle Suchwörter müssen auf den Seiten der Notiz vorkommen.
    /// Kam der Suchtext aus der Bibliothek, ist die Notiz schon Treffer (dort zählt auch der Titel).
    func countMatches() async {
        guard search.isActive, let current = note else {
            return
        }
        await flush()
        let terms = search.terms
        let requiresAll = search.scope == .note
        let pages = pageIDs
        let result: (isHit: Bool, matches: [PageMatches])
        do {
            result = try await service.perform { store -> (isHit: Bool, matches: [PageMatches]) in
                var counted = current
                counted.pageIDs = pages
                let isHit = try !requiresAll || store.pagesContainAll(terms, in: counted)
                return (isHit, isHit ? try store.searchCounts(for: terms, in: counted, requiresAll: false) : [])
            }
        } catch {
            // Noch nicht alles geladen: Eine Zahl aus dem halben Stand wäre zu klein. Die bisherige bleibt stehen,
            // gezählt wird nach dem üblichen Abstand erneut (SW-78).
            scheduleSearchRetry()
            return
        }
        guard search.terms == terms else {
            return
        }
        search.setMatches(result.matches, isHit: result.isHit)
        await refreshSearchMarks()
    }

    /// Plant, die Fundstellen erneut zu zählen, weil dafür noch nicht alles geladen war.
    private func scheduleSearchRetry() {
        guard !isClosed else {
            return
        }
        searchRetry.schedule { [weak self] in
            await self?.countMatches()
        }
    }

    /// Wartet den geplanten neuen Versuch des Zählens ab (für Tests).
    func waitForSearchRetry() async {
        await searchRetry.wait()
    }

    /// Erkennt im Hintergrund den Text der Seiten, denen er oder die Lage der Wörter fehlt, und zählt danach neu.
    private func prepareSearch() {
        guard !isSearchPrepared, let current = note else {
            return
        }
        isSearchPrepared = true
        let service = service
        let pages = pageIDs
        prepareTask = Task { [weak self] in
            await self?.flush()
            var counted = current
            counted.pageIDs = pages
            let stale = counted
            var changed = await SearchIndexer.indexMissingPages(of: stale, service: service) > 0
            let pending = (try? await service.perform { $0.pagesNeedingLayout(of: stale) }) ?? []
            for pageID in pending {
                if Task.isCancelled {
                    return
                }
                if await SearchIndexer.indexPage(pageID, noteID: stale.id, service: service) {
                    changed = true
                }
            }
            if changed, !Task.isCancelled {
                await self?.countMatches()
            }
        }
    }

    /// Wechselt zur nächsten oder vorigen Fundstelle der Notiz; liegt sie auf einer anderen Seite, wird dorthin geblättert.
    ///
    /// Nach der letzten Fundstelle folgt die erste und umgekehrt.
    ///
    /// - Parameter offset: `1` = weiter, `-1` = zurück.
    func stepSearch(by offset: Int) async {
        guard search.isActive, let pageID = currentPageID else {
            return
        }
        search.endEditing()
        guard !search.pageMatches.isEmpty else {
            // Noch nicht gezählt: innerhalb der gezeigten Seite wechseln.
            offset >= 0 ? search.next() : search.previous()
            return
        }
        // Die Auftragsliste steht vor der ersten Seite: Von ihr aus geht es zur ersten bzw. letzten Fundstelle der Notiz.
        let origin = isListShown ? UUID() : pageID
        guard let stop = SearchWalk.step(from: origin, index: search.currentIndex, by: offset, in: search.pageMatches) else {
            return
        }
        await showMatch(stop)
    }

    /// Laufende Nummer der aktuellen Fundstelle; `nil`, wenn die gezeigte Seite keine hat oder die Auftragsliste zu sehen ist.
    ///
    /// Auf der Auftragsliste ist nichts markiert – dort steht nur die Zahl der Fundstellen der Notiz.
    var searchPosition: Int? {
        isListShown ? nil : search.position
    }

    /// `true`, wenn „Voriger“ und „Nächster“ etwas bewirken; von der Auftragsliste aus schon bei einer einzigen Fundstelle.
    var canStepSearch: Bool {
        search.canStep || (isListShown && search.total > 0)
    }

    /// Zeigt die erste Fundstelle ab der gezeigten Seite (Eingabetaste im Suchfeld).
    func showFirstMatch() async {
        await searchTask?.value
        search.endEditing()
        guard search.isActive, let pageID = currentPageID, let stop = SearchWalk.first(from: pageID, in: search.pageMatches) else {
            return
        }
        if stop.pageID != pageID || isListShown {
            await showMatch(stop)
        }
    }

    /// Macht eine Fundstelle zur aktuellen und blättert, wenn nötig, auf ihre Seite.
    ///
    /// - Parameter stop: Seite und Position der Fundstelle.
    private func showMatch(_ stop: SearchWalk.Stop) async {
        search.aim(at: stop)
        if stop.pageID == currentPageID, !isListShown {
            search.select(stop.index)
        } else if let index = pageIDs.firstIndex(of: stop.pageID) {
            await goToPage(index)
        }
    }

    // MARK: - Fundstellen der Suche

    /// Bestimmt die Fundstellen der gezeigten Seite, wenn die Notiz aus der Suche geöffnet wurde.
    ///
    /// Verarbeitung: Fundstellen in Handschrift und PDF-Text kommen aus
    /// der abgelegten Lage der Wörter (`rahmen.json`), sofern sie zur
    /// Handschrift der Seite gehört; Fundstellen in Textfeldern aus deren
    /// Text. Fehlt die Lage der Wörter (ältere Ablage) oder gehört sie zu
    /// einer anderen Handschrift, wird die Seite einmal im Hintergrund
    /// nacherkannt; bis dahin sind nur die Textfelder markiert.
    func refreshSearchMarks() async {
        guard search.isActive, let pageID = currentPageID, let shown = page else {
            return
        }
        guard search.allowsMarks else {
            // Nicht alle Suchwörter stehen in der Notiz: kein Treffer, also auch keine Markierung.
            search.setInput(layoutMarks: [], elementRanges: [:], pageID: pageID)
            return
        }
        let id = noteID
        let terms = search.terms
        let stored = (try? await service.perform { $0.loadRecognizedLayout(noteID: id, pageID: pageID) }) ?? nil
        let foundOnSlips = try? await service.perform { try $0.slipMarks(for: terms, noteID: id, pageID: pageID) }
        if foundOnSlips == nil {
            // Die Zettel sind noch nicht geladen: Ihre Fundstellen kommen mit dem nächsten Zählen nach.
            scheduleSearchRetry()
        }
        let slipMarks = foundOnSlips ?? []
        guard search.terms == terms, currentPageID == pageID else {
            return
        }
        let layout = stored.flatMap { $0.matches(drawing: diskDrawingData) ? $0 : nil }
        var ranges: [UUID: [NSRange]] = [:]
        for element in shown.elements where element.kind == .text {
            let text = element.text ?? ""
            let found = NoteSearch.ranges(of: terms, in: text).map { NSRange($0, in: text) }
            if !found.isEmpty {
                ranges[element.id] = found
            }
        }
        let signs = assignments.pageID == pageID ? assignments.items : []
        let signMarks = NoteSearch.marks(
            for: terms, in: signs, placements: AssignmentLayout.placements(for: signs, pageSize: shown.size)
        )
        search.setInput(
            layoutMarks: (layout.map { NoteSearch.marks(for: terms, in: $0) } ?? []) + slipMarks + signMarks, elementRanges: ranges, pageID: pageID
        )
        if layout == nil, layoutRequestedFor != pageID {
            layoutRequestedFor = pageID
            let service = service
            layoutTask = Task { [weak self] in
                guard await SearchIndexer.indexPage(pageID, noteID: id, service: service), !Task.isCancelled else {
                    return
                }
                await self?.refreshSearchMarks()
            }
        }
    }

    /// Wartet, bis das Nacherkennen der Wortlage der gezeigten Seite abgeschlossen ist.
    func waitForSearchLayout() async {
        await layoutTask?.value
    }

    /// Setzt die Beschreibung der gezeigten Seite sofort im Speicher und plant das Schreiben.
    ///
    /// Verarbeitung: Der Stand im Speicher gilt sofort, damit rasch
    /// aufeinanderfolgende Änderungen aufeinander aufbauen. Geschrieben
    /// wird nacheinander und immer der jüngste Stand.
    ///
    /// - Parameters:
    ///   - changed: geänderte Beschreibung.
    ///   - refreshesCanvas: `true`, wenn die Zeichenfläche den Stand neu übernehmen soll.
    private func applyPage(_ changed: PageMetadata, refreshesCanvas: Bool) {
        var stamped = changed
        stamped.modifiedAt = now()
        page = stamped
        if refreshesCanvas {
            pageVersion += 1
        }
        isPageDirty = true
        hasChanges = true
        requestPageSave()
    }

    /// Vermerkt, dass die Beschreibung der gezeigten Seite geschrieben werden muss, und beginnt damit.
    private func requestPageSave() {
        needsPageSave = true
        if pageSaveTask == nil {
            pageSaveTask = Task { [weak self] in
                await self?.persistPage()
            }
        }
    }

    /// Schreibt die Beschreibung der gezeigten Seite, bis kein neuerer Stand mehr wartet.
    ///
    /// Verarbeitung: Geschrieben wird nur über den bekannten Stand der
    /// Ablage. Liegt dort inzwischen ein anderer, wird er mit dem eigenen
    /// zusammengeführt und das Ergebnis geschrieben.
    private func persistPage() async {
        guard await ensurePresent() else {
            pageSaveTask = nil
            return
        }
        var attempts = 0
        while needsPageSave, !isSuspended, attempts < Self.maximumSaveAttempts, let snapshot = page {
            attempts += 1
            needsPageSave = false
            let id = noteID
            let known = basePage
            let result = await run { store in
                try store.savePage(snapshot, replacing: known, noteID: id)
            }
            guard page?.id == snapshot.id else {
                break
            }
            switch result {
            case .written:
                basePage = snapshot
                writeGeneration += 1
            case .changedElsewhere(let foreign):
                if let foreign {
                    await adoptRemotePage(foreign, forcingSave: true)
                } else {
                    needsPageSave = true
                    basePage = nil
                    wroteWhilePageMissing = true
                }
            case nil:
                needsPageSave = true
                attempts = Self.maximumSaveAttempts
            }
        }
        pageSaveTask = nil
    }

    // MARK: - Abgleich mit anderen Geräten

    /// Sieht nach, was andere Geräte an der Notiz geändert haben: nach dem Öffnen und bei der Rückkehr in die App (SW-83).
    ///
    /// Danach wird noch so oft nachgesehen, wie die Zeitwerte es nennen – der Anbieter liefert verzögert –, dann nicht
    /// mehr. Solange die Notiz offen ist, wird sonst nur gelesen, was Speichern und Blättern brauchen.
    ///
    /// - Parameter isReturning: `true` bei der Rückkehr in die App; die Auftragsliste wird dann mitgelesen.
    func checkStorage(isReturning: Bool = false) {
        guard isLoaded, !isClosed else {
            return
        }
        var readsList = isReturning
        check.start { [weak self] in
            await self?.syncFromStorage()
            if readsList {
                readsList = false
                await self?.reloadList()
            }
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

    /// Stellt vor dem Schreiben sicher, dass es die Notiz in der Ablage noch gibt – sonst legte das Schreiben eine woanders gelöschte Notiz in Teilen wieder an.
    ///
    /// Nachgesehen wird am Gerät; aufgefrischt wird nur, wenn die Beschreibung fehlt.
    ///
    /// - Returns: `true`, wenn geschrieben werden darf.
    private func ensurePresent() async -> Bool {
        guard !isSuspended else {
            return false
        }
        let id = noteID
        guard let isPresent = await run({ try $0.files.isPresent($0.paths.noteFile(id)) }) else {
            return false
        }
        if !isPresent {
            noteWentMissing()
        }
        return isPresent
    }

    /// Stände der Vorschaubilder aus den Ständen aller Dateien.
    ///
    /// - Parameter stamps: Stände aller Dateien der Notiz.
    /// - Returns: nur die Einträge der Vorschaubilder.
    static func previewStamps(_ stamps: [String: FileStamp]) -> [String: FileStamp] {
        stamps.filter { $0.key.hasSuffix(StoragePaths.previewFile) }
    }

    /// Stände der Auftragsdateien aller Seiten aus den Ständen aller Dateien.
    ///
    /// - Parameter stamps: Stände aller Dateien der Notiz.
    /// - Returns: nur die Einträge der Aufträge.
    static func assignmentStamps(_ stamps: [String: FileStamp]) -> [String: FileStamp] {
        stamps.filter { $0.key.contains("/" + StoragePaths.assignmentsDirectory + "/") }
    }

    /// Stände der Auftragsdateien einer Seite aus den Ständen aller Dateien.
    ///
    /// - Parameters:
    ///   - stamps: Stände aller Dateien der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: nur die Einträge der Aufträge dieser Seite.
    static func assignmentStamps(_ stamps: [String: FileStamp], of pageID: UUID) -> [String: FileStamp] {
        let prefix = StoragePaths.pagesDirectory + "/" + pageID.uuidString + "/" + StoragePaths.assignmentsDirectory + "/"
        return stamps.filter { $0.key.hasPrefix(prefix) }
    }

    /// Stände der Notizzettel einer Seite aus den Ständen aller Dateien.
    ///
    /// - Parameters:
    ///   - stamps: Stände aller Dateien der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: nur die Einträge der Zettel dieser Seite.
    static func slipStamps(_ stamps: [String: FileStamp], of pageID: UUID) -> [String: FileStamp] {
        let prefix = StoragePaths.pagesDirectory + "/" + pageID.uuidString + "/" + StoragePaths.slipsDirectory + "/"
        return stamps.filter { $0.key.hasPrefix(prefix) }
    }

    /// Gleicht die geöffnete Notiz mit der Ablage ab und übernimmt, was ein anderes Gerät geändert hat.
    ///
    /// Verarbeitung:
    /// 1. Haben sich Änderungszeit und Größe keiner Datei geändert, ist nichts zu tun
    ///    (sind keine Stände bekannt, wird immer gelesen); stammen alle Änderungen vom eigenen
    ///    Schreiben, werden nur die neuen Stände übernommen.
    /// 2. Konfliktkopien der Notiz werden aufgelöst, dann wird der Stand gelesen.
    /// 3. Wurde währenddessen selbst geschrieben oder geblättert, wird das
    ///    Gelesene verworfen und sofort neu gelesen (höchstens dreimal;
    ///    danach holt es die nächste Prüfung nach). Ohne die Wiederholung
    ///    bliebe eine fremde Änderung bis zur nächsten Prüfung liegen.
    /// 4. Fehlt die Beschreibung der Notiz, wird sofort nichts mehr
    ///    geschrieben; fehlt sie länger als `deletionGrace`, gilt die Notiz
    ///    als woanders gelöscht und der Nutzer entscheidet.
    /// 5. Sonst werden Notiz und Seitenfolge übernommen und Beschreibung,
    ///    Aufträge und Handschrift der gezeigten Seite mit dem eigenen Stand
    ///    zusammengeführt (Aufträge: der Stand der Ablage gilt, solange nicht
    ///    gerade selbst geändert wird).
    ///
    /// Läuft gerade ein Abgleich, wird er abgewartet und danach erneut abgeglichen: Er kann vor der Änderung gelesen haben.
    func syncFromStorage() async {
        while isSyncing {
            try? await Task.sleep(for: .milliseconds(20))
        }
        for _ in 0..<3 {
            readWasDiscarded = false
            await syncPass()
            guard readWasDiscarded else {
                return
            }
        }
    }

    /// Ein Durchgang des Abgleichs der geöffneten Notiz (siehe `syncFromStorage`).
    ///
    /// Vermerkt in `readWasDiscarded`, wenn das Gelesene verworfen wurde.
    private func syncPass() async {
        guard isLoaded, isPageLoaded, !isSyncing, externalNotice != .deleted else {
            return
        }
        isSyncing = true
        defer { isSyncing = false }
        let id = noteID
        let pageID = currentPageID
        let known = knownStamps
        let writer = writer
        let generation = writeGeneration
        let version = contentVersion
        let read: NoteDiskState?
        do {
            read = try await service.perform { store -> NoteDiskState? in
                let current = try store.noteStamps(id, focus: pageID)
                guard known.isEmpty || current != known else {
                    return nil
                }
                if !known.isEmpty, store.files.isOwnChange(from: known, to: current, in: store.paths.note(id), by: writer) {
                    // Nur eigenes Schreiben: Der Stand ist bekannt, gelesen wird nichts (SW-65).
                    return NoteDiskState(stamps: current, isOwn: true)
                }
                let resolver = ConflictResolver(store: store) { DrawingMerger.merge(primary: $0, other: $1, removed: $2) }
                do {
                    _ = try resolver.resolveCopies(of: id)
                } catch {
                    // Die Kopien bleiben liegen, der nächste Durchgang versucht es erneut; gelesen wird trotzdem.
                    store.files.logFailure("Konfliktkopien nicht aufgelöst", error, at: store.paths.noteFile(id))
                }
                return try store.diskState(noteID: id, pageID: pageID)
            }
        } catch {
            // Ein Durchgang im Hintergrund: keine Meldung, die beim Schreiben stört. Die nächste Prüfung liest erneut;
            // ein Fehler, der bleibt, steht im Abgleichprotokoll. „Noch nicht geladen“ ist kein Fehler.
            if !StorageError.isNotLoaded(error) {
                service.logFailure("Abgleich nicht gelesen", error, at: service.paths.noteFile(id))
            }
            return
        }
        guard let state = read else {
            return
        }
        if state.isOwn {
            if generation == writeGeneration {
                knownStamps = state.stamps
            }
            return
        }
        guard generation == writeGeneration, version == contentVersion, pageID == currentPageID else {
            logDecision("verworfen", file: nil, detail: "gelesener Stand verworfen: inzwischen selbst geschrieben oder geblättert")
            readWasDiscarded = true
            return
        }
        guard let diskNote = state.note else {
            noteWentMissing()
            return
        }
        noteIsPresent()
        if Self.previewStamps(state.stamps) != Self.previewStamps(known) {
            previewStamp = now()
        }
        let listDiffers = Self.assignmentStamps(state.stamps) != Self.assignmentStamps(known)
        let assignmentsDiffer = pageID.map { Self.assignmentStamps(state.stamps, of: $0) != Self.assignmentStamps(known, of: $0) } ?? false
        let slipsDiffer = pageID.map { Self.slipStamps(state.stamps, of: $0) != Self.slipStamps(known, of: $0) } ?? false
        knownStamps = state.stamps
        guard await adoptRemoteNote(diskNote, state: state, shownPage: pageID) else {
            return
        }
        guard pageID == currentPageID, version == contentVersion else {
            return
        }
        if listDiffers {
            // Auch ein Auftrag auf einer anderen Seite lässt die Liste erscheinen oder verschwinden.
            await reloadList()
            guard pageID == currentPageID, version == contentVersion else {
                return
            }
        }
        isSyncIncomplete = false
        if assignmentsDiffer, let pageID {
            if await !assignments.reload() {
                // Noch nicht geladen: Der nächste Durchgang liest die Aufträge dieser Seite erneut (SW-78).
                forgetStamps(Self.assignmentStamps(knownStamps, of: pageID))
            }
            guard pageID == currentPageID, version == contentVersion else {
                return
            }
        }
        if slipsDiffer, let pageID {
            if await !slips.reload() {
                forgetStamps(Self.slipStamps(knownStamps, of: pageID))
            }
            guard pageID == currentPageID, version == contentVersion else {
                return
            }
        }
        if let remotePage = state.page {
            await adoptRemotePage(remotePage, forcingSave: false)
        }
        guard pageID == currentPageID, version == contentVersion else {
            return
        }
        adoptRemoteDrawing(state.drawing)
    }

    /// Vergisst die bekannten Stände einiger Dateien, damit der nächste Durchgang des Abgleichs sie als geändert sieht.
    ///
    /// So wird erneut gelesen, was beim ersten Mal noch nicht geladen war; der Versuch endet, sobald es da ist.
    ///
    /// - Parameter part: Stände, die vergessen werden.
    private func forgetStamps(_ part: [String: FileStamp]) {
        for key in part.keys {
            knownStamps[key] = nil
        }
        isSyncIncomplete = true
        scheduleRetry()
    }

    /// Reagiert darauf, dass die Beschreibung der Notiz in der Ablage fehlt.
    ///
    /// Verarbeitung: Ab sofort wird nichts mehr geschrieben – Schreiben
    /// würde eine woanders gelöschte Notiz in Teilen wieder anlegen. Fehlt
    /// die Beschreibung nach `deletionGrace` immer noch, gilt sie als
    /// gelöscht (`noteIsGone`).
    private func noteWentMissing() {
        let clock = ContinuousClock()
        let since = noteMissingSince ?? clock.now
        noteMissingSince = since
        knownStamps = [:]
        isSuspended = true
        saveTask?.cancel()
        saveTask = nil
        guard clock.now - since >= deletionGrace else {
            confirmLater()
            return
        }
        // Eine Löschung gilt, außer hier steht noch Ungeschriebenes: Dann bleibt die Notiz ohne Rückfrage erhalten.
        let unwritten = hasUnsavedDrawing || needsPageSave ? changedAt ?? now() : nil
        if DeletionRule.outcome(deletedAt: nil, changedAt: unwritten) == .kept {
            Task { await keepDeletedNote() }
        } else {
            externalNotice = .deleted
        }
    }

    /// Sieht nach `deletionGrace` noch einmal nach, ob Notiz oder Seite wirklich fehlt.
    private func confirmLater() {
        guard !isClosed else {
            return
        }
        graceCheck.schedule { [weak self] in
            await self?.syncFromStorage()
        }
    }

    /// Nimmt das Schreiben wieder auf, wenn die Beschreibung der Notiz (wieder) in der Ablage liegt.
    private func noteIsPresent() {
        noteMissingSince = nil
        guard isSuspended else {
            return
        }
        isSuspended = false
        if hasUnsavedDrawing {
            scheduleSave()
        }
        if needsPageSave {
            requestPageSave()
        }
    }

    /// Übernimmt Beschreibung und Seitenfolge der Notiz aus der Ablage.
    ///
    /// Verarbeitung: Titel, Papier und Ordner gelten sofort und gehen an die
    /// Bibliothek. Liegt die Notiz jetzt im Papierkorb, wird das gemeldet.
    /// Für die gezeigte Seite gilt, wenn sie nicht unter den vorhandenen
    /// Seiten der Notiz ist:
    /// - Sie steht noch in der Notiz, ihre Datei fehlt: Der Abgleich des
    ///   Anbieters ist noch nicht fertig; sie bleibt.
    /// - Sie steht nicht mehr in der Notiz, ihre Datei ist noch da: Entweder
    ///   wird sie gerade gelöscht oder ein anderes Gerät hat die Seitenfolge
    ///   überschrieben. Sie bleibt für `deletionGrace` stehen; ist die Datei
    ///   dann noch da, kommt sie zurück in die Notiz (wie beim Öffnen).
    /// - Sie steht nicht mehr in der Notiz und ihre Datei fehlt: Sie wurde
    ///   woanders gelöscht (siehe `handleDeletedPage`).
    ///
    /// - Parameters:
    ///   - diskNote: Beschreibung aus der Ablage.
    ///   - state: gelesener Stand der Ablage.
    ///   - shownPage: gezeigte Seite.
    /// - Returns: `false`, wenn der Inhalt der gezeigten Seite in diesem Durchgang nicht weiter abgeglichen wird.
    private func adoptRemoteNote(_ diskNote: NoteMetadata, state: NoteDiskState, shownPage: UUID?) async -> Bool {
        let existing = state.existingPageIDs
        if diskNote != note {
            let wasTrashed = note?.isTrashed ?? false
            note = diskNote
            onNoteChange(diskNote)
            if diskNote.isTrashed, !wasTrashed {
                if DeletionRule.outcome(deletedAt: diskNote.trashedAt, changedAt: changedAt) == .kept {
                    // Hier danach geändert: Die Notiz bleibt erhalten, ohne Rückfrage.
                    logDecision("eigener Stand geschrieben", file: nil, detail: "woanders in den Papierkorb gelegt, hier danach geändert")
                    await restoreFromTrash()
                } else {
                    externalNotice = .trashed
                }
            } else if !diskNote.isTrashed, externalNotice == .trashed {
                externalNotice = nil
            }
        }
        var pages = existing
        if let shownPage, !existing.contains(shownPage) {
            if diskNote.pageIDs.contains(shownPage) {
                pages = diskNote.pageIDs.filter { $0 == shownPage || existing.contains($0) }
            } else if state.page != nil, !existing.isEmpty {
                let clock = ContinuousClock()
                let since = pageUnlistedSince ?? clock.now
                pageUnlistedSince = since
                guard clock.now - since < deletionGrace else {
                    await restoreShownPage(shownPage)
                    return false
                }
                confirmLater()
                pages.insert(shownPage, at: min(pageIndex, pages.count))
                knownStamps = [:]
            } else {
                await handleDeletedPage(shownPage, existing: existing)
                return false
            }
        } else {
            pageUnlistedSince = nil
        }
        if pages != pageIDs, !pages.isEmpty {
            pageIDs = pages
            if let shownPage, let index = pages.firstIndex(of: shownPage) {
                pageIndex = index
            }
        }
        return true
    }

    /// Reagiert darauf, dass die gezeigte Seite auf einem anderen Gerät gelöscht wurde.
    ///
    /// Verarbeitung: Gibt es hier ungespeicherte oder während des Löschens
    /// geschriebene Änderungen an der Seite, oder wäre die Notiz sonst leer,
    /// wird die Seite mit dem eigenen Stand zurückgeschrieben und bleibt an
    /// ihrer Stelle – eigene Änderungen gehen nie verloren. Sonst erscheint
    /// die Nachbarseite. Einen Hinweis gibt es nicht (SW-83).
    ///
    /// - Parameters:
    ///   - pageID: Kennung der gelöschten Seite.
    ///   - existing: vorhandene Seiten der Notiz.
    private func handleDeletedPage(_ pageID: UUID, existing: [UUID]) async {
        let hasLocalChanges = hasUnsavedDrawing || needsPageSave || wroteWhilePageMissing
            || pageSaveTask != nil || drawingSaveTask != nil || pendingRemoteDrawing != nil
        if hasLocalChanges || existing.isEmpty {
            await restoreShownPage(pageID)
        } else {
            logDecision("übernommen", file: StoragePaths.pageFile, detail: "Seite woanders gelöscht")
            pageIDs = existing
            pageIndex = min(pageIndex, existing.count - 1)
            await loadCurrentPage()
        }
    }

    /// Schreibt die gezeigte Seite mit dem eigenen Stand zurück und nimmt sie wieder in die Notiz auf.
    ///
    /// - Parameter pageID: Kennung der gezeigten Seite.
    private func restoreShownPage(_ pageID: UUID) async {
        guard let snapshot = page, snapshot.id == pageID else {
            return
        }
        let position = pageIndex
        let id = noteID
        let kept = drawing
        let data = kept.dataRepresentation()
        let time = now()
        logDecision("eigener Stand geschrieben", file: StoragePaths.pageFile, detail: "Seite woanders gelöscht, hier geändert")
        let state = await run { store -> NoteState in
            let note = try store.restorePage(snapshot, drawing: data, noteID: id, at: position, now: time)
            return NoteState(note: note, existing: try store.existingPageIDs(of: note))
        }
        guard let state, currentPageID == pageID || !pageIDs.contains(pageID) else {
            return
        }
        adopt(state.note, existing: state.existing)
        pageIndex = pageIDs.firstIndex(of: pageID) ?? pageIndex
        settle(drawing: kept, data: data, page: snapshot)
        assignments.rewriteItems()
        slips.rewriteItems()
    }

    /// Vermerkt, dass Handschrift und Beschreibung der gezeigten Seite gerade vollständig geschrieben wurden.
    ///
    /// - Parameters:
    ///   - kept: geschriebene Handschrift.
    ///   - data: ihre geschriebenen Daten.
    ///   - snapshot: geschriebene Beschreibung oder `nil`.
    private func settle(drawing kept: PKDrawing, data: Data, page snapshot: PageMetadata?) {
        baseDrawing = kept
        diskDrawingData = data
        diskDrawingStamp = nil
        pendingRemoteDrawing = nil
        basePage = snapshot
        pageUnlistedSince = nil
        wroteWhilePageMissing = false
        hasUnsavedDrawing = !DrawingMerger.isSame(drawing, kept)
        if hasUnsavedDrawing {
            scheduleSave()
        }
        if page != snapshot {
            requestPageSave()
        }
    }

    /// Führt die Beschreibung der gezeigten Seite mit dem Stand eines anderen Geräts zusammen.
    ///
    /// Verarbeitung: Eigene, noch nicht geschriebene Änderungen bleiben
    /// (`ConflictMerge.pages`); weicht das Ergebnis vom fremden Stand ab,
    /// wird es geschrieben. Bilder, die neu hinzukamen, werden nachgeladen.
    ///
    /// - Parameters:
    ///   - remote: Beschreibung aus der Ablage.
    ///   - forcingSave: `true` beim Aufruf aus dem Schreiben heraus: Ein abweichendes Ergebnis
    ///     wird nur vermerkt, der laufende Schreibvorgang schreibt es selbst.
    private func adoptRemotePage(_ remote: PageMetadata, forcingSave: Bool) async {
        guard let local = page, local.id == remote.id, remote != basePage else {
            return
        }
        var base = basePage ?? remote
        if basePage == nil {
            base.elements = []
        }
        let merged = ConflictMerge.pages(base: base, local: local, remote: remote)
        basePage = remote
        logDecision(merged == remote ? "übernommen" : "zusammengeführt", file: StoragePaths.pageFile)
        if merged != remote {
            isPageDirty = true
            hasChanges = true
            if forcingSave {
                needsPageSave = true
            } else {
                requestPageSave()
            }
        }
        guard merged != local else {
            return
        }
        page = merged
        pageVersion += 1
        await loadMissingImages(for: merged)
    }

    /// Lädt Bilder nach, die eine übernommene Seitenbeschreibung neu verlangt.
    ///
    /// - Parameter target: übernommene Beschreibung der gezeigten Seite.
    private func loadMissingImages(for target: PageMetadata) async {
        let wanted = target.elements.compactMap { $0.kind == .image ? $0.attachment : nil }.filter { images[$0] == nil }
        guard !wanted.isEmpty else {
            return
        }
        let id = noteID
        let loaded = await run { store -> [String: Data] in
            var result: [String: Data] = [:]
            for name in wanted {
                do {
                    result[name] = try store.loadAttachment(name, noteID: id)
                } catch where StorageError.isNotLoaded(error) {
                    // Ein Bild, das noch nicht angekommen ist, bleibt nicht unsichtbar: Der neue Versuch holt es nach (SW-78).
                    throw error
                } catch {
                    continue
                }
            }
            return result
        }
        guard let loaded else {
            if lastFailureWasNotLoaded {
                imagesPendingFor = target.id
            }
            return
        }
        guard page?.id == target.id else {
            return
        }
        imagesPendingFor = nil
        for (name, data) in loaded {
            if let image = UIImage(data: data) {
                images[name] = image
            }
        }
        pageVersion += 1
    }

    /// Nimmt die Handschrift der gezeigten Seite aus der Ablage zur Kenntnis.
    ///
    /// Verarbeitung: Entspricht sie dem bekannten Stand, ist nichts zu tun.
    /// Fehlt die Datei, wird der eigene Stand neu geschrieben. Sonst wartet
    /// der fremde Stand auf das Zusammenführen (`mergeRemoteDrawing`).
    ///
    /// - Parameter data: Zeichnungsdaten aus der Ablage oder `nil`.
    private func adoptRemoteDrawing(_ data: Data?) {
        guard data != diskDrawingData else {
            return
        }
        if isDrawingUnreadable {
            // Die Datei wurde neu geschrieben oder entfernt: Ist sie jetzt lesbar, erscheint sie ohne weiteres Zutun.
            if let data, !InkHold.isReadable(data) {
                diskDrawingData = data
                diskDrawingStamp = nil
            } else {
                leaveUnreadable(remote: data.flatMap { InkHold.drawing($0) } ?? PKDrawing(), data: data)
            }
            return
        }
        guard let data else {
            diskDrawingData = nil
            diskDrawingStamp = nil
            if !drawing.strokes.isEmpty {
                logDecision("eigener Stand geschrieben", file: StoragePaths.drawingFile, detail: "Datei fehlt in der Ablage")
                hasUnsavedDrawing = true
                wroteWhilePageMissing = true
                scheduleSave()
            }
            return
        }
        guard let remote = InkHold.drawing(data) else {
            noteUnreadable(data)
            announceRemoteDrawing()
            return
        }
        diskDrawingData = data
        diskDrawingStamp = nil
        pendingRemoteDrawing = remote
        announceRemoteDrawing()
    }

    // MARK: - Nicht lesbare Handschrift (SW-74)

    /// Meldet einmal je Dokument, dass Handschrift auf diesem Gerät nicht gelesen werden kann.
    ///
    /// - Parameter message: Meldung für die Stelle, an der es zuerst auffällt (Seite oder Notizzettel).
    private func reportUnreadable(_ message: String) {
        guard !hasReportedUnreadable else {
            return
        }
        hasReportedUnreadable = true
        errorMessage = message
    }

    /// Hält die eigenen Striche der gezeigten Seite auf dem Gerät zurück.
    ///
    /// - Parameter strokes: eigene Striche, die noch nicht in der Ablage stehen.
    private func holdOwnInk(_ strokes: [PKStroke]) {
        guard let pageID = currentPageID else {
            return
        }
        let isKept = InkHold.keep(strokes, service.heldInk, document: noteID, unit: RemovalLedger.unit(page: pageID))
        hasHeldInk = !strokes.isEmpty
        if !isKept {
            logDecision("nicht zurückgehalten", file: StoragePaths.drawingFile, detail: "eigene Striche nur im Speicher: \(strokes.count)")
        }
    }

    /// Gibt die zurückgehaltenen Striche einer Seite frei: Sie stehen in der Ablage.
    ///
    /// - Parameter pageID: Kennung der Seite.
    private func releaseHeldInk(_ pageID: UUID) {
        InkHold.release(service.heldInk, document: noteID, unit: RemovalLedger.unit(page: pageID))
        hasHeldInk = false
    }

    /// Merkt einen fremden Stand vor, der sich nicht lesen lässt. Gesperrt wird die Seite in der nächsten Schreibpause (`mergeRemoteDrawing`).
    ///
    /// - Parameter data: Daten der Ablage.
    private func noteUnreadable(_ data: Data) {
        diskDrawingData = data
        diskDrawingStamp = nil
        pendingRemoteDrawing = nil
        pendingUnreadable = data
    }

    /// Sperrt die gezeigte Seite: Ihre abgelegte Handschrift ist nicht lesbar.
    ///
    /// Verarbeitung: Die Datei bleibt, wie sie ist. Eigene Striche, die noch
    /// nicht in der Ablage stehen, hält das Gerät zurück und zeigt nur sie.
    /// Der Weg über einen eigenen Namen in der Ablage scheidet aus (keine
    /// neue Datei der Ablage), der Verbleib nur im Speicher ebenso (Verlust
    /// beim Schließen).
    private func enterUnreadable() {
        pendingUnreadable = nil
        let own = DrawingMerger.own(of: drawing.strokes, beyond: baseDrawing.strokes)
        isDrawingUnreadable = true
        baseDrawing = PKDrawing()
        drawing = PKDrawing(strokes: own)
        holdOwnInk(own)
        hasUnsavedDrawing = false
        saveTask?.cancel()
        saveTask = nil
        search.clear()
        contentVersion += 1
        logDecision("nicht lesbar", file: StoragePaths.drawingFile, detail: "fremder Stand; eigene Striche zurückgehalten: \(own.count)")
        reportUnreadable(String(localized: "Die Handschrift dieser Seite kann auf diesem Gerät nicht gelesen werden. Sie bleibt unverändert erhalten."))
    }

    /// Hebt die Sperre auf: Die Handschrift der Seite ist wieder lesbar oder die Datei ist entfernt.
    ///
    /// - Parameters:
    ///   - remote: gelesene Handschrift; leer, wenn es die Datei nicht mehr gibt.
    ///   - data: Daten der Ablage oder `nil`.
    private func leaveUnreadable(remote: PKDrawing, data: Data?) {
        let held = drawing.strokes
        let merged = InkHold.merged(held, into: remote, removed: removedStrokeKeys)
        isDrawingUnreadable = false
        pendingUnreadable = nil
        diskDrawingData = data
        diskDrawingStamp = nil
        baseDrawing = remote
        drawing = merged
        search.clear()
        contentVersion += 1
        logDecision("wieder lesbar", file: StoragePaths.drawingFile, detail: "zurückgehaltene eigene Striche: \(held.count), Ergebnis: \(merged.strokes.count)")
        if !DrawingMerger.isSame(merged, remote) {
            hasUnsavedDrawing = true
            isPageDirty = true
            hasChanges = true
            wroteWhilePageMissing = wroteWhilePageMissing || data == nil
            scheduleSave()
        } else if hasHeldInk, let pageID = currentPageID {
            releaseHeldInk(pageID)
        }
    }

    /// Lässt wartende fremde Striche zusammenführen: über die Zeichenfläche, sobald dort
    /// nicht geschrieben wird, oder – ohne Zeichenfläche – sofort.
    private func announceRemoteDrawing() {
        if let onRemoteDrawingPending {
            onRemoteDrawingPending()
        } else {
            mergeRemoteDrawing()
        }
    }

    /// Führt wartende fremde Striche mit der eigenen Handschrift zusammen.
    ///
    /// Verarbeitung: Eigene Striche und eigene Radierungen bleiben, fremde
    /// kommen hinzu (`DrawingMerger`). Das Ergebnis geht an die
    /// Zeichenfläche; weicht es vom fremden Stand ab, wird es gespeichert.
    /// Darf nur aufgerufen werden, wenn auf der Zeichenfläche kein Strich
    /// in Arbeit ist – die Fläche ruft es selbst im passenden Augenblick.
    func mergeRemoteDrawing() {
        if pendingUnreadable != nil {
            enterUnreadable()
            return
        }
        guard let remote = pendingRemoteDrawing else {
            return
        }
        pendingRemoteDrawing = nil
        let merged = DrawingMerger.merge(base: baseDrawing, local: drawing, remote: remote, removed: removedStrokeKeys)
        baseDrawing = remote
        let needsDisplay = !DrawingMerger.isSame(merged, drawing)
        logDecision(
            DrawingMerger.isSame(merged, remote) ? "übernommen" : "zusammengeführt", file: StoragePaths.drawingFile,
            detail: "eigene Striche: \(drawing.strokes.count), fremde: \(remote.strokes.count), Ergebnis: \(merged.strokes.count)"
        )
        if needsDisplay {
            search.clear()
        }
        drawing = merged
        if !DrawingMerger.isSame(merged, remote) {
            hasUnsavedDrawing = true
            isPageDirty = true
            hasChanges = true
        }
        if hasUnsavedDrawing {
            scheduleSave()
        }
        if needsDisplay {
            onDrawingMerged?(merged)
        }
    }

    /// Holt die Notiz zurück, nachdem ein anderes Gerät sie in den Papierkorb gelegt hat.
    func restoreFromTrash() async {
        let id = noteID
        let time = now()
        externalNotice = nil
        if let restored = await run({ store in try store.setTrashed(id, trashed: false, now: time) }) {
            note = restored
            writeGeneration += 1
            onNoteChange(restored)
        }
    }

    /// Schreibt die woanders gelöschte Notiz mit dem Stand zurück, der hier noch vorliegt.
    ///
    /// Verarbeitung: Die Notiz behält die Seiten, die noch in der Ablage
    /// liegen, und die gezeigte Seite samt Handschrift. Danach wird wieder
    /// gespeichert. Schlägt das Zurückschreiben fehl, bleibt die Rückfrage offen.
    func keepDeletedNote() async {
        guard isSuspended, let known = note else {
            return
        }
        externalNotice = nil
        let snapshot = page
        let kept = drawing
        let data = kept.dataRepresentation()
        let time = now()
        let state = await run { store -> NoteState in
            let note = try store.restoreNote(known, page: snapshot, drawing: snapshot == nil ? nil : data, now: time)
            return NoteState(note: note, existing: try store.existingPageIDs(of: note))
        }
        guard let state else {
            externalNotice = .deleted
            return
        }
        isSuspended = false
        noteMissingSince = nil
        let shown = currentPageID
        adopt(state.note, existing: state.existing)
        pageIndex = shown.flatMap { pageIDs.firstIndex(of: $0) } ?? 0
        settle(drawing: kept, data: data, page: snapshot)
        assignments.rewriteItems()
        slips.rewriteItems()
        isPageDirty = true
        knownStamps = [:]
    }

    /// Schließt die Rückfrage zu einer Änderung durch ein anderes Gerät.
    func dismissNotice() {
        externalNotice = nil
    }

    // MARK: - Bilder, PDF, Export

    /// Legt ein Bild als Anhang der Notiz ab.
    ///
    /// - Parameter data: Bilddaten (JPEG, PNG, HEIC …).
    /// - Returns: Dateiname im Anhangsordner und das Bild, oder `nil`, wenn
    ///   die Daten kein Bild sind oder das Speichern fehlschlug.
    func addImage(_ data: Data) async -> (name: String, image: UIImage)? {
        guard let image = UIImage(data: data) else {
            errorMessage = String(localized: "Diese Datei ist kein Bild, das Schreibwerk lesen kann.")
            return nil
        }
        let id = noteID
        let stored = image.jpegData(compressionQuality: 0.85) ?? data
        guard let name = await run({ store in try store.addAttachment(stored, fileExtension: "jpg", noteID: id) }) else {
            return nil
        }
        images[name] = image
        return (name, image)
    }

    /// Fügt die Seiten einer PDF-Datei hinter der gezeigten Seite ein und zeigt die erste davon.
    ///
    /// - Parameter data: Inhalt der PDF-Datei.
    /// - Returns: Anzahl der eingefügten Seiten.
    @discardableResult
    func importPDF(_ data: Data) async -> Int {
        let sizes = PDFDocument(data: data).map(PDFSupport.pageSizes) ?? []
        guard !sizes.isEmpty else {
            errorMessage = String(localized: "Diese Datei ist kein PDF, das Schreibwerk lesen kann.")
            return 0
        }
        await flush()
        let id = noteID
        let time = now()
        let current = currentPageID
        let state = await run { store -> NoteState in
            let name = try store.addAttachment(data, fileExtension: "pdf", noteID: id)
            var note = try store.loadNote(id)
            var position = current.flatMap { note.pageIDs.firstIndex(of: $0) }.map { $0 + 1 } ?? note.pageIDs.count
            var first: UUID?
            for (index, size) in sizes.enumerated() {
                let result = try store.addPage(
                    to: id, at: position, paper: PaperSettings(style: .blank, format: .a4Portrait), size: size,
                    background: PageBackground(attachment: name, pageIndex: index), now: time
                )
                note = result.note
                first = first ?? result.page.id
                position += 1
            }
            return NoteState(note: note, existing: try store.existingPageIDs(of: note), created: first)
        }
        await show(state)
        return state == nil ? 0 : sizes.count
    }

    /// Schreibt die ganze Notiz als PDF-Datei.
    ///
    /// - Parameter includesList: `true` stellt im Notizbuch die Auftragsliste als erste Blätter voran.
    /// - Returns: Adresse der Datei im temporären Ordner oder `nil` bei einem Fehler.
    func exportPDF(includesList: Bool = false) async -> URL? {
        await flush()
        guard let inputs = await renderInputs(for: pageIDs) else {
            return nil
        }
        let unreadable = inputs.filter(\.isInkUnreadable).count
        if unreadable > 0 {
            // Der Export lässt nicht lesbare Handschrift nicht stillschweigend weg (SW-74).
            logDecision("nicht lesbar", file: nil, detail: "PDF ohne die Handschrift von \(unreadable) Seiten")
            errorMessage = String(localized: "Im PDF fehlt Handschrift, die auf diesem Gerät nicht gelesen werden kann.")
        }
        var leading: [PDFExporter.LeadingSheet] = []
        if includesList, hasList {
            await reloadList()
            let layout = listLayout, style = listPaper.style, pages = listPages
            leading = pages.enumerated().map { index, rows in
                PDFExporter.LeadingSheet(size: layout.pageSize) { context in
                    AssignmentBookPainter.draw(rows, layout: layout, style: style, pageNumber: index + 1, pageCount: pages.count, in: context)
                }
            }
        }
        do {
            return try PDFExporter.write(inputs, leading: leading, title: note?.title ?? "")
        } catch {
            errorMessage = ErrorText.message(for: error)
            return nil
        }
    }

    /// Lädt, was zum Zeichnen von Seiten nötig ist: Beschreibung, Handschrift, Anhänge und Aufträge.
    ///
    /// - Parameter ids: Kennungen der Seiten in der gewünschten Reihenfolge.
    /// - Returns: Inhalt je Seite (PDF-Hintergründe als Vektorseite) oder `nil` bei einem Fehler.
    private func renderInputs(for ids: [UUID]) async -> [PageRenderInput]? {
        do {
            return try await PreviewRefresher.renderInputs(for: ids, noteID: noteID, service: service)
        } catch {
            errorMessage = ErrorText.message(for: error)
            return nil
        }
    }

    /// Zeichnet fehlende und veraltete Vorschaubilder der Notiz nach.
    ///
    /// Gebraucht für Seiten, die auf diesem Gerät nie geändert wurden (auf einem anderen Gerät
    /// geschrieben, importiert, Papier geändert). Die gezeigte Seite wird übergangen, solange sie
    /// ungespeicherte Änderungen trägt; ihr Vorschaubild entsteht beim Speichern.
    func refreshPreviews() async {
        guard isLoaded, !isSuspended, let note else {
            return
        }
        let skipped: Set<UUID> = isPageDirty ? Set([currentPageID].compactMap { $0 }) : []
        if await PreviewRefresher.refresh(note, service: service, skipping: skipped) > 0 {
            previewStamp = now()
        }
    }

    // MARK: - Aufträge

    /// Reagiert auf eine eigene Änderung an den Aufträgen einer Seite.
    ///
    /// Verarbeitung: Die Notiz gilt als geändert. Auf der gezeigten Seite
    /// wird das Vorschaubild beim nächsten Speichern neu gezeichnet und die
    /// Fundstellen der Suche werden neu bestimmt; für eine andere Seite
    /// (Erledigen aus der Liste) wird das Vorschaubild sofort neu gezeichnet.
    ///
    /// - Parameter pageID: Kennung der Seite.
    private func assignmentsChanged(on pageID: UUID) {
        hasChanges = true
        if note?.kind == .notebook {
            let previous = listTask
            listTask = Task { [weak self] in
                await previous?.value
                await self?.reloadList()
            }
        }
        guard pageID != currentPageID else {
            isPageDirty = true
            if search.isActive {
                Task { await refreshSearchMarks() }
            }
            return
        }
        let previous = previewTask
        previewTask = Task { [weak self] in
            await previous?.value
            await self?.redrawPreview(of: pageID)
        }
    }

    /// Reagiert auf eine eigene Änderung an den Notizzetteln.
    ///
    /// - Parameter pages: Seiten, deren Zettel sich geändert haben; beim Wechsel eines Zettels sind es zwei.
    private func slipsChanged(on pages: [UUID]) {
        hasChanges = true
        for pageID in pages where pageID != currentPageID {
            let previous = previewTask
            previewTask = Task { [weak self] in
                await previous?.value
                await self?.redrawPreview(of: pageID)
            }
        }
        if pages.contains(where: { $0 == currentPageID }) {
            isPageDirty = true
        }
    }

    /// Zeichnet das Vorschaubild einer nicht gezeigten Seite neu.
    ///
    /// - Parameter pageID: Kennung der Seite.
    private func redrawPreview(of pageID: UUID) async {
        await assignments.waitForWrites()
        guard !isSuspended, pageID != currentPageID, pageIDs.contains(pageID),
              let input = await renderInputs(for: [pageID])?.first, let data = PageRenderer.previewData(input) else {
            return
        }
        let id = noteID
        let saved: Bool? = await run { store in
            try store.savePreview(data, noteID: id, pageID: pageID)
            return true
        }
        if saved == true {
            previewStamp = now()
        }
    }

    /// Zeigt die Seite eines Auftrags, bringt sein Zeichen in den sichtbaren Ausschnitt und hebt es kurz hervor.
    ///
    /// - Parameter entry: Eintrag einer Liste.
    func showAssignment(_ entry: AssignmentEntry) async {
        if let index = pageIDs.firstIndex(of: entry.pageID) {
            await goToPage(index)
        }
        assignments.requestHighlight(entry.assignment.id)
    }
}
