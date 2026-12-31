//
//  LibraryModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 bis 19.12.2026 (v0.2.1 bis v0.4.2: siehe Entwicklungsdokumentationen)
//  Geändert: 22.12.2026 (v0.5.2: Merker des geöffneten Dokuments, geordneter Wechsel in den Hintergrund, SW-56)
//
//  Zweck: Zustand und Aktionen der Bibliothek für die Oberfläche –
//  geladener Stand, gewählter Bereich, Sortierung, Volltextsuche und alle
//  Aktionen auf Notizen und Ordnern. Jede Aktion schreibt zuerst in die
//  Ablage und übernimmt das Ergebnis dann in den Stand; schlägt sie fehl,
//  bleibt der Stand unverändert und die Meldung steht in `errorMessage`.
//
//  Abgrenzung: Regeln für Bereiche und Sortierung → LibrarySnapshot (Kern);
//  Dateizugriffe → LibraryStore (Kern) über LibraryService.
//
//  Abhängigkeiten: Foundation, Observation, SchreibwerkKern, LibraryService,
//  ResumeStore, BackgroundKeeper,
//  DrawingMerger, TextRecognizer (SearchIndexer), ErrorText.
//

import Foundation
import Observation
import SchreibwerkKern

/// Hinweis nach dem Hinzufügen einer Notiz zu einem Notizbuch.
struct AppendNotice: Equatable {
    /// Was hinzugefügt wurde – genug, um es zurückzunehmen.
    let record: NoteAppendRecord
    /// Titel des Notizbuchs.
    let notebookTitle: String
}

/// Ergebnis des Hinzufügens: Vermerk und die beiden geänderten Beschreibungen.
private struct AppendResult: Sendable {
    /// Vermerk für „Rückgängig“.
    let record: NoteAppendRecord
    /// Notizbuch mit den angefügten Seiten.
    let notebook: NoteMetadata
    /// Lose Notiz, jetzt im Papierkorb.
    let source: NoteMetadata
}

/// Zustand und Aktionen der Bibliothek.
@Observable
final class LibraryModel {
    /// Geladener Stand der Bibliothek.
    private(set) var snapshot = LibrarySnapshot()
    /// Gewählter Bereich; `nil`, solange auf schmalen Geräten die Seitenleiste zu sehen ist.
    var selectedSection: LibrarySection? = .all
    /// Sortierung der Notizen.
    var sortOrder: NoteSortOrder = .modifiedNewest
    /// Suchtext.
    var searchText = ""
    /// `true`, solange die Bibliothek geladen wird.
    private(set) var isLoading = false
    /// Meldung der zuletzt fehlgeschlagenen Aktion.
    var errorMessage: String?
    /// Anzahl der Einträge, die sich beim Laden nicht lesen ließen.
    private(set) var unreadableCount = 0
    /// Notizen und Flächen, deren Beschreibung noch nicht geladen ist (Karten „Wird geladen …“).
    private(set) var pendingEntries: [PendingEntry] = []
    /// `true`, wenn sich die Bibliothek beim letzten Laden nicht vollständig auffrischen ließ; gezeigt wird dann der bisherige Stand.
    private(set) var isIncomplete = false
    /// `true`, solange die Bibliothek zu sehen ist (kein Dokument geöffnet); sonst wird nicht nachgesehen.
    @ObservationIgnored var isVisible = true {
        didSet {
            if !isVisible {
                stopChecking()
            }
        }
    }
    /// Zeitpunkt, seit dem ein Eintrag als noch nicht geladen bekannt ist.
    @ObservationIgnored private var pendingSince: [UUID: Date] = [:]
    /// Stände der Beschreibungen beim letzten Laden.
    @ObservationIgnored private var knownStamps: [String: FileStamp]?
    /// Zeitwerte.
    @ObservationIgnored private let timing: StorageTiming
    /// Prüfung der Ablage beim Start, bei der Rückkehr und nach dem Schließen eines Dokuments (SW-83).
    @ObservationIgnored private let check: StorageCheck
    /// Erneuter Versuch, solange etwas noch nicht geladen ist.
    @ObservationIgnored private let retry: RetryLater
    /// Anmeldung beim Stromsparmodus.
    @ObservationIgnored private var powerListener: UUID?
    /// `true`, wenn Texterkennung und Vorschaubilder wegen des Stromsparmodus noch ausstehen.
    @ObservationIgnored private var isIndexingDeferred = false
    /// Sekunden, nach denen ein Eintrag ohne Beschreibung nicht mehr als „wird geladen“, sondern als unlesbar gilt.
    static let pendingPatience: TimeInterval = 60
    /// `true`, wenn der Text für die laufende Suche im Stromsparmodus schon erkannt wird oder wurde.
    @ObservationIgnored private var isSearchIndexing = false
    /// `true`, wenn beim letzten Suchen der Inhalt eines Dokuments noch nicht geladen war; der erneute Versuch sucht noch einmal.
    @ObservationIgnored private(set) var isSearchIncomplete = false
    /// Treffer der Volltextsuche je Notiz; `nil`, solange kein Ergebnis zum Suchtext vorliegt.
    private(set) var searchHits: [UUID: SearchHit]?
    /// Zeitpunkt, zu dem zuletzt Vorschaubilder nachgezeichnet wurden; die Karten laden ihre Vorschau danach neu.
    private(set) var previewStamp = Date.distantPast
    /// Zählt die Änderungen an Einbandbildern; die Karten laden ihr Bild danach neu.
    private(set) var coverRevision = 0
    /// Hinweis nach dem Hinzufügen einer Notiz zu einem Notizbuch, mit „Rückgängig“; `nil`, wenn keiner zu sehen ist.
    private(set) var appendNotice: AppendNotice?
    /// Wartet auf das Verschwinden des Hinweises.
    @ObservationIgnored private var appendNoticeTask: Task<Void, Never>?
    /// `true`, solange „Rückgängig“ des Hinweises läuft.
    @ObservationIgnored private var isUndoingAppend = false
    /// Laufende Hintergrundarbeit: Vorschaubilder nachzeichnen, Text für die Suche erkennen.
    private var indexTask: Task<Void, Never>?
    /// Laufendes Nachlesen des Bestands mit der besseren Erkennung.
    private var rereadTask: Task<Void, Never>?
    /// Schlüssel des Merkers, welche Dokumente mit welcher Erkennung durchgesehen sind.
    nonisolated static let rereadKey = "recognition.checked"

    /// Zugriff auf die Ablage.
    let service: LibraryService
    /// Hinzufügen, Duplizieren und Öffnen von PDF-Dokumenten.
    let pdfs: PDFLibrary
    /// Merker des geöffneten Dokuments und des gewählten Bereichs auf diesem Gerät.
    @ObservationIgnored let resume: ResumeStore
    /// Bringt beim Wechsel in den Hintergrund alles in Sicherheit und hält danach die Ablage an.
    @ObservationIgnored let keeper: BackgroundKeeper
    /// Liefert den aktuellen Zeitpunkt.
    private let now: () -> Date
    /// Einstellungen des Geräts (Merker der zuletzt gezeigten Seite je Notiz).
    private let defaults: UserDefaults

    /// Legt das Modell an.
    ///
    /// - Parameters:
    ///   - service: Zugriff auf die Ablage.
    ///   - now: liefert den aktuellen Zeitpunkt (für Tests austauschbar).
    ///   - defaults: Einstellungen des Geräts.
    ///   - timing: Zeitwerte.
    init(service: LibraryService, now: @escaping () -> Date = Date.init, defaults: UserDefaults = .standard, timing: StorageTiming = .standard) {
        self.timing = timing
        check = StorageCheck(timing: timing)
        retry = RetryLater(after: timing.libraryRetry)
        self.service = service
        self.now = now
        self.defaults = defaults
        resume = ResumeStore(defaults: defaults)
        pdfs = PDFLibrary(files: PDFFiles(service: service), defaults: defaults)
        keeper = BackgroundKeeper(service: service)
    }

    // MARK: - Fortsetzen und Hintergrund

    /// `true`, wenn der Stand der Bibliothek vollständig ist: Was er nicht nennt, gibt es nicht.
    var isComplete: Bool {
        !isIncomplete && pendingEntries.isEmpty && unreadableCount == 0
    }

    /// Ziel beim Start: das Dokument, das zuletzt offen war (SW-56).
    ///
    /// - Returns: Ziel mit der gemerkten Art; `nil`, wenn keines offen war, es im Papierkorb liegt oder es das Dokument nicht mehr gibt.
    func resumeRoute() -> NoteRoute? {
        guard let point = resume.point, ResumeRule.outcome(for: point.documentID, in: snapshot, isComplete: isComplete) == .open else {
            return nil
        }
        return NoteRoute(noteID: point.documentID, pageID: nil, kind: point.kind, isResumed: true)
    }

    /// Merkt, welches Dokument offen ist; ohne Dokument beginnt der nächste Start in der Bibliothek.
    ///
    /// - Parameter route: Ziel des geöffneten Dokuments oder `nil`.
    func noteOpened(_ route: NoteRoute?) {
        guard let route else {
            resume.closed()
            return
        }
        resume.opened(route.noteID, kind: snapshot.note(route.noteID)?.kind ?? route.kind ?? .notebook)
    }

    /// Die App geht in den Hintergrund: Sichern, Hintergrundarbeit beenden, Ablage anhalten.
    func enterBackground() {
        stopListening()
        indexTask?.cancel()
        rereadTask?.cancel()
        resume.save()
        keeper.enterBackground()
    }

    /// Die App ist wieder vorn: Zugriffe beginnen wieder, die Bibliothek wird aufgefrischt.
    func enterForeground() {
        keeper.enterForeground()
        startListening()
        checkStorage(reloading: true)
    }

    /// Entfernt die Merker der zuletzt gezeigten Seite von Notizen, die es in der Ablage nicht mehr gibt.
    ///
    /// Notizen im Papierkorb gibt es noch; ihre Merker bleiben.
    private func cleanPageMemory() {
        let existing = Set(snapshot.notes.map(\.id))
        for key in PageMemory.staleKeys(Array(defaults.dictionaryRepresentation().keys), existing: existing) {
            defaults.removeObject(forKey: key)
        }
    }

    /// Übernimmt, was die Oberfläche gerade zeigt, von der bisherigen Bibliothek: Bereich und Sortierung.
    ///
    /// Gebraucht beim Wechsel des Ablageordners. Ohne das spränge der Bereich auf „Alle Notizen“; auf
    /// schmalen Geräten wechselte die Ansicht dadurch von der Seitenleiste zur Notizliste und schlösse
    /// dabei die offenen Einstellungen samt der Meldung zum Ordnerwechsel. Einen Ordner, den es in der
    /// neuen Ablage nicht gibt, ersetzt das Laden durch „Alle Notizen“.
    ///
    /// - Parameter previous: bisherige Bibliothek.
    func adoptViewState(of previous: LibraryModel) {
        selectedSection = previous.selectedSection
        sortOrder = previous.sortOrder
    }

    /// Bereich, dessen Notizen gezeigt werden.
    var section: LibrarySection {
        selectedSection ?? .all
    }

    /// Notizen des gewählten Bereichs, sortiert und nach dem Suchtext gefiltert.
    var visibleNotes: [NoteMetadata] {
        let notes = snapshot.notes(in: section, sortedBy: sortOrder)
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return notes
        }
        if let searchHits {
            return notes.filter { searchHits[$0.id] != nil }
        }
        return notes.filter { $0.title.localizedStandardContains(query) }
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

    /// Lädt die Bibliothek neu: bereitet die Ablage vor, löst Konfliktkopien auf und liest den Stand.
    func reload() async {
        isLoading = true
        defer { isLoading = false }
        await pdfs.removeUnfinished()
        await UnfinishedExtract.cleanUp(service: service, defaults: defaults)
        let time = now()
        let loaded: (contents: LibraryContents, stamps: [String: FileStamp]?)
        do {
            loaded = try await service.perform { store in
                try store.prepare(now: time)
                let resolver = ConflictResolver(store: store) { DrawingMerger.merge(primary: $0, other: $1, removed: $2) }
                do {
                    _ = try resolver.resolveAll(now: time)
                } catch {
                    // Das Laden geht weiter: Konfliktkopien, die liegen bleiben, löst das nächste Laden auf. Ein Fehler,
                    // der bleibt, steht im Abgleichprotokoll (SW-78).
                    store.files.logFailure("Konfliktkopien nicht aufgelöst", error, at: store.paths.root)
                }
                // Ohne Stände vergleicht die nächste Prüfung nichts und liest neu – ein Lesen mehr, kein Verlust.
                return (try store.loadLibrary(), try? store.librarySweep(restAge: .greatestFiniteMagnitude).stamps)
            }
        } catch where StorageError.isNotLoaded(error) {
            // Kein Fehler: Der Ordner ließ sich nur nicht auffrischen. Der bisherige Stand bleibt stehen.
            isIncomplete = true
            scheduleRetry()
            return
        } catch {
            errorMessage = ErrorText.message(for: error)
            return
        }
        let contents = loaded.contents
        isIncomplete = false
        knownStamps = loaded.stamps
        snapshot = LibrarySnapshot(notes: contents.notes, folders: contents.folders)
        pendingSince = Dictionary(uniqueKeysWithValues: contents.pending.map { ($0.id, pendingSince[$0.id] ?? time) })
        pendingEntries = contents.pending.filter { time.timeIntervalSince(pendingSince[$0.id] ?? time) < Self.pendingPatience }
        unreadableCount = contents.unreadable.count + contents.pending.count - pendingEntries.count
        if case .folder(let id) = section, snapshot.folder(id) == nil {
            selectedSection = .all
        }
        // Nur aufräumen, wenn alles lesbar war: Eine Notiz, die sich gerade nicht lesen lässt, gibt es noch.
        if contents.unreadable.isEmpty, contents.pending.isEmpty {
            cleanPageMemory()
        }
        if !pendingEntries.isEmpty {
            scheduleRetry()
        }
        startIndexing()
    }

    /// Einträge „Wird geladen …“, die im gewählten Bereich zu zeigen sind: nur unter „Alle“ und ohne Suche.
    var visiblePending: [PendingEntry] {
        section == .all && searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? pendingEntries : []
    }

    /// Sieht nach, was andere Geräte geändert haben: beim Start, bei der Rückkehr in die App und nach dem Schließen eines Dokuments.
    ///
    /// Danach wird noch so oft nachgesehen, wie die Zeitwerte es nennen – der Anbieter liefert verzögert –, dann nicht
    /// mehr. Ist gerade ein Dokument geöffnet, bleibt es bei der einen Prüfung.
    ///
    /// - Parameter reloading: `true` liest auch ohne erkennbare Änderung neu; das löst Konfliktkopien auf.
    func checkStorage(reloading: Bool = false) {
        var isFirst = true
        check.start { [weak self] in
            guard let self, isFirst || self.isVisible else {
                return
            }
            let isForced = isFirst && reloading
            isFirst = false
            await self.refreshIfChanged(always: isForced)
        }
    }

    /// Ein Dokument ist geschlossen, sein letztes Sichern ist beendet: sieht nach, was sich geändert hat.
    ///
    /// Geprüft wird erst jetzt und nicht schon, wenn die Bibliothek wieder erscheint: Das Dokument sichert beim Schließen
    /// noch. Eine frühere Prüfung fände davon nichts; erst die Nachschau brächte den eigenen Stand in die Bibliothek –
    /// Sekunden später und womöglich, während dort gerade ein Menü offen ist, das dabei neu aufgebaut wird und einen Tipp
    /// verliert. Ist inzwischen ein anderes Dokument geöffnet, geschieht nichts.
    func documentClosed() {
        if isVisible {
            checkStorage()
        }
    }

    /// Beendet Nachschau und erneuten Versuch.
    private func stopChecking() {
        check.stop()
        retry.cancel()
    }

    /// Wartet Prüfung und Nachschau ab (für Tests).
    func waitForCheck() async {
        await check.wait()
    }

    /// Plant einen erneuten Versuch, weil etwas noch nicht geladen ist; er endet, sobald alles da ist.
    private func scheduleRetry() {
        retry.schedule { [weak self] in
            await self?.refreshIfChanged()
        }
    }

    /// Wartet einen geplanten erneuten Versuch ab (für Tests).
    func waitForRetry() async {
        await retry.wait()
    }

    /// Frischt die Bibliothek auf und lädt sie neu, wenn sich in der Ablage etwas geändert hat; auch beim Herunterziehen.
    ///
    /// Verarbeitung: Verglichen werden die Stände der Beschreibungen. Die Ordner aller Dokumente werden dabei
    /// aufgefrischt, in Gruppen, damit andere Zugriffe dazwischen an die Reihe kommen. Neu geladen wird bei einer
    /// Änderung – oder wenn der letzte Stand unvollständig war oder Einträge noch nicht geladen sind.
    ///
    /// - Parameter always: `true` lädt in jedem Fall neu.
    func refreshIfChanged(always: Bool = false) async {
        guard !isLoading else {
            return
        }
        if isSearchIncomplete {
            // Beim letzten Suchen war noch nicht alles geladen.
            await runSearch()
        }
        guard let stamps = await sweptStamps() else {
            isIncomplete = true
            scheduleRetry()
            return
        }
        if always || isIncomplete || !pendingEntries.isEmpty {
            await reload()
            return
        }
        guard stamps != knownStamps else {
            return
        }
        if let known = knownStamps, let own = await ownNotes(from: known, to: stamps) {
            // Nur eigenes Schreiben (SW-65): Es genügt, die eigenen Beschreibungen nachzulesen.
            await adoptOwn(own, stamps: stamps)
            return
        }
        await reload()
    }

    /// Frischt die Ordner aller Dokumente auf und liest die Stände ihrer Beschreibungen.
    ///
    /// - Returns: Stände; `nil`, wenn sich ein Ordner der Bibliothek nicht auffrischen ließ.
    private func sweptStamps() async -> [String: FileStamp]? {
        let clock = ContinuousClock(), start = clock.now
        var stamps: [String: FileStamp]?
        // Lässt sich ein einzelner Ordner nicht auffrischen, bleibt es bei dem, was das Gerät kennt: Die Zahl der Durchgänge ist begrenzt.
        for _ in 0...(snapshot.notes.count / 4 + 2) {
            let elapsed = (clock.now - start) / .seconds(1)
            guard let sweep = try? await service.perform({ try $0.librarySweep(restAge: elapsed) }) else {
                return nil
            }
            stamps = sweep.stamps
            if sweep.isComplete {
                break
            }
        }
        return stamps
    }

    /// Notizen und Flächen, deren Beschreibung sich seit dem bekannten Stand geändert hat, wenn alle Änderungen vom eigenen Schreiben stammen.
    ///
    /// - Parameters:
    ///   - known: bekannte Stände.
    ///   - stamps: jetzige Stände.
    /// - Returns: Kennungen; `nil`, wenn ein anderes Gerät beteiligt war oder sich ein Ordner der Bibliothek geändert hat.
    private func ownNotes(from known: [String: FileStamp], to stamps: [String: FileStamp]) async -> [UUID]? {
        let found = try? await service.perform { store -> [UUID]? in
            var changed: [UUID] = []
            for key in Set(known.keys).union(stamps.keys) where known[key] != stamps[key] {
                let parts = key.split(separator: "/").map(String.init)
                guard parts.count == 2, let id = UUID(uuidString: parts[1]),
                      let place = DocumentPlace.allCases.first(where: { $0.directoryName == parts[0] }),
                      store.files.isOwnStamp(stamps[key], of: store.paths.descriptionFile(id, in: place)) else {
                    return nil
                }
                changed.append(id)
            }
            return changed
        }
        return found ?? nil
    }

    /// Liest selbst geschriebene Beschreibungen nach; selbst gelöschte Notizen verschwinden.
    ///
    /// - Parameters:
    ///   - ids: Kennungen.
    ///   - stamps: Stände, zu denen sie gehören.
    private func adoptOwn(_ ids: [UUID], stamps: [String: FileStamp]) async {
        let read = try? await service.perform { store in
            try ids.map { id -> (id: UUID, note: NoteMetadata?) in
                do {
                    return (id, try store.loadNote(id))
                } catch StorageError.notFound {
                    return (id, nil)
                }
            }
        }
        guard let read else {
            return
        }
        for item in read {
            if let note = item.note {
                snapshot.upsert(note)
            } else {
                snapshot.removeNote(item.id)
            }
        }
        knownStamps = stamps
    }

    /// Hört auf den Stromsparmodus: Ist er aus, wird Aufgeschobenes nachgeholt.
    func startListening() {
        guard powerListener == nil else {
            return
        }
        powerListener = PowerState.shared.addListener { [weak self] in
            if self?.isIndexingDeferred == true, !PowerState.shared.isLowPower() {
                self?.startIndexing()
            }
        }
    }

    /// Beendet Prüfung und Abmeldung beim Stromsparmodus (App im Hintergrund).
    func stopListening() {
        stopChecking()
        PowerState.shared.removeListener(powerListener)
        powerListener = nil
    }

    // MARK: - Suche

    /// Sucht im Volltext aller Notizen nach dem Suchtext und übernimmt die Fundstellen.
    ///
    /// Verarbeitung: Ohne Suchtext wird das Ergebnis geleert. Sonst werden
    /// Titel, erkannte Handschrift, PDF-Text und Textfelder aller Notizen
    /// durchsucht. Hat sich der Suchtext inzwischen geändert, wird das
    /// Ergebnis verworfen. Ist der Inhalt eines Dokuments noch nicht geladen,
    /// zählt es vorerst nur mit seinem Titel; das Ergebnis gilt dann als
    /// unvollständig, und ein erneuter Versuch sucht noch einmal (SW-78).
    func runSearch() async {
        let query = searchText
        let terms = NoteSearch.terms(query)
        guard !terms.isEmpty else {
            searchHits = nil
            isSearchIndexing = false
            isSearchIncomplete = false
            return
        }
        let notes = snapshot.notes
        let result = await run { store -> (hits: [UUID: SearchHit], isComplete: Bool) in
            var found: [UUID: SearchHit] = [:]
            var isComplete = true
            for note in notes {
                var hit: SearchHit?
                do {
                    hit = try note.kind.isBoard
                        ? NoteSearch.boardHit(
                            for: terms, in: note, texts: store.boardSearchTexts(note.id), readings: store.boardSearchReadings(note.id)
                        )
                        : NoteSearch.hit(for: terms, in: note, pages: note.kind.hasPages ? store.searchTexts(of: note) : [])
                } catch {
                    // Der einzige Fehler dieses Lesens: noch nicht geladen. „Kein Treffer“ wäre hier eine Aussage über
                    // einen Inhalt, den das Gerät noch gar nicht kennt.
                    isComplete = false
                    hit = note.kind.isBoard ? NoteSearch.boardHit(for: terms, in: note, texts: []) : NoteSearch.hit(for: terms, in: note, pages: [])
                }
                if let hit {
                    found[note.id] = hit
                }
            }
            return (found, isComplete)
        }
        if let result, query == searchText {
            searchHits = result.hits
            isSearchIncomplete = !result.isComplete
            if isSearchIncomplete {
                scheduleRetry()
            }
        }
        if isIndexingDeferred, PowerState.shared.isLowPower(), !isSearchIndexing {
            // Im Stromsparmodus wird Text erst erkannt, wenn jemand sucht.
            isSearchIndexing = true
            startIndexing()
        }
    }

    /// Text der Fundstelle einer Notiz für die Anzeige.
    ///
    /// - Parameter noteID: Kennung der Notiz.
    /// - Returns: „S. 3: … Ausschnitt …“, auf einem Whiteboard nur der Ausschnitt; `nil`, wenn nur der Titel passt.
    func hitText(for noteID: UUID) -> String? {
        guard let hit = searchHits?[noteID] else {
            return nil
        }
        guard let number = hit.pageNumber else {
            return hit.snippet.isEmpty ? nil : hit.snippet
        }
        return String(localized: "S. \(String(number)): \(hit.snippet)")
    }

    /// Ziel beim Öffnen einer Notiz aus dem Raster.
    ///
    /// - Parameter noteID: Kennung der Notiz.
    /// - Returns: Ziel mit der Seite der Fundstelle und dem Suchtext, wenn die Suche im Inhalt fündig wurde; sonst nur die Notiz.
    func route(for noteID: UUID) -> NoteRoute {
        guard let hit = searchHits?[noteID], hit.pageID != nil || !hit.snippet.isEmpty else {
            return NoteRoute(noteID: noteID, pageID: nil)
        }
        return NoteRoute(noteID: noteID, pageID: hit.pageID, searchQuery: searchText)
    }

    /// Zeichnet im Hintergrund fehlende Vorschaubilder nach und erkennt den Text aller Seiten, für die noch keiner abgelegt ist.
    ///
    /// Vorschaubilder: Die Karte einer losen Notiz zeigt ihre erste Seite; fehlt deren Vorschaubild
    /// oder ist es älter als die Seite, wird es hier gezeichnet – auch wenn die Notiz auf diesem Gerät
    /// nie geöffnet war. Kam Text hinzu, wird eine laufende Suche danach wiederholt, damit neue
    /// Fundstellen erscheinen.
    ///
    /// Während geschrieben wird, ruht beides. Im Stromsparmodus entsteht nur, was gerade gebraucht wird:
    /// Vorschaubilder, solange die Bibliothek zu sehen ist, und Text, solange gesucht wird (SW-65).
    func startIndexing() {
        let notes = snapshot.notes.filter { !$0.isTrashed }
        let service = service
        let isLowPower = PowerState.shared.isLowPower()
        let needsText = !isLowPower || !NoteSearch.terms(searchText).isEmpty
        isIndexingDeferred = isLowPower
        indexTask?.cancel()
        rereadTask?.cancel()
        indexTask = Task {
            await WritingActivity.shared.waitForPause()
            var redrawn = 0
            guard !isLowPower || isVisible else {
                return
            }
            for note in notes where note.kind == .looseNote {
                if Task.isCancelled {
                    return
                }
                redrawn += await PreviewRefresher.refresh(note, service: service, limit: 1)
            }
            if redrawn > 0 {
                previewStamp = now()
            }
            guard needsText else {
                return
            }
            var recognized = 0
            // Ein PDF-Dokument wird in der Bibliothek nach dem Titel gefunden; seinen Text durchsucht erst die geöffnete Datei.
            for note in notes where note.kind != .pdf {
                await WritingActivity.shared.waitForPause()
                if Task.isCancelled {
                    return
                }
                if note.kind.isBoard {
                    recognized += await SearchIndexer.indexMissingTiles(of: note.id, service: service)
                    recognized += await SearchIndexer.indexMissingNodes(of: note.id, service: service)
                } else {
                    recognized += await SearchIndexer.indexMissingPages(of: note, service: service)
                }
            }
            if recognized > 0, !Task.isCancelled {
                await runSearch()
            }
            guard !Task.isCancelled else {
                return
            }
            startRereading(notes.filter { $0.kind != .pdf })
        }
    }

    /// Einheiten, die ein Durchgang mit einer besseren Erkennung nachliest.
    static let rereadLimit = 6
    /// Pause zwischen zwei Durchgängen; Tests kürzen sie.
    var rereadPause: Duration = .seconds(120)

    /// Beginnt das Nachlesen des Bestands neben allem Übrigen.
    ///
    /// - Parameter notes: Dokumente außerhalb des Papierkorbs.
    private func startRereading(_ notes: [NoteMetadata]) {
        rereadTask = Task { [weak self] in
            await self?.rereadStock(notes)
        }
    }

    /// Liest vorhandene Handschrift nach und nach mit der besseren Erkennung dieses Geräts neu (SW-41).
    ///
    /// Verarbeitung: je Durchgang wenige Seiten, Kacheln oder Knoten, dann eine Pause; nur in Schreibpausen und nie
    /// im Stromsparmodus. Was in einem Dokument schon erledigt ist, merkt sich das Gerät bis zur nächsten Änderung.
    ///
    /// - Parameter notes: Dokumente außerhalb des Papierkorbs.
    private func rereadStock(_ notes: [NoteMetadata]) async {
        let engine = StrokeReader.engine
        guard engine != .image else {
            return
        }
        var checked = (defaults.dictionary(forKey: Self.rereadKey) as? [String: String] ?? [:]).filter { entry in
            notes.contains { $0.id.uuidString == entry.key }
        }
        var left = Self.rereadLimit
        for note in notes {
            let mark = "\(engine.name) \(engine.version) \(Int(note.modifiedAt.timeIntervalSince1970))"
            var isMore = checked[note.id.uuidString] != mark
            while isMore {
                guard !Task.isCancelled, !PowerState.shared.isLowPower() else {
                    return
                }
                let result = await SearchIndexer.reread(note, limit: left, service: service)
                left -= result.done
                isMore = result.isMore
                if !isMore {
                    checked[note.id.uuidString] = mark
                    defaults.set(checked, forKey: Self.rereadKey)
                } else if result.done == 0 {
                    // Noch nicht geladen oder unterbrochen: Der nächste Anstoß holt es nach.
                    break
                }
                if left <= 0 {
                    try? await Task.sleep(for: rereadPause)
                    left = Self.rereadLimit
                }
            }
        }
    }

    /// Wartet, bis das Nachlesen des Bestands beendet ist (für Tests).
    func waitForReread() async {
        await indexTask?.value
        await rereadTask?.value
    }

    /// Wartet, bis die laufende Texterkennung abgeschlossen ist.
    func waitForIndexing() async {
        await indexTask?.value
    }

    // MARK: - Notizen

    /// Bereinigt einen eingegebenen Titel; ein leerer Titel wird durch einen freien Vorschlag ersetzt.
    ///
    /// - Parameters:
    ///   - title: Eingabe.
    ///   - kind: Art der Notiz (für den Vorschlag).
    /// - Returns: Titel ohne Leerraum am Rand oder ein freier Standardtitel.
    func resolvedTitle(_ title: String, kind: NoteKind) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty else {
            return trimmed
        }
        return snapshot.uniqueTitle(base: kind.displayName)
    }

    /// Legt eine Notiz an.
    ///
    /// - Parameters:
    ///   - kind: Notizbuch, lose Notiz oder Whiteboard; ein Whiteboard übernimmt vom Papier nur den Hintergrund.
    ///   - title: Titel; leer = freier Standardtitel.
    ///   - coverColorHex: Einbandfarbe als Hex-Text.
    ///   - paper: Papier.
    ///   - folderID: Ordner oder `nil`.
    /// - Returns: neue Notiz oder `nil` bei einem Fehler.
    @discardableResult
    func createNote(
        kind: NoteKind, title: String, coverColorHex: String, paper: PaperSettings, folderID: UUID?, cover: Data? = nil
    ) async -> NoteMetadata? {
        let finalTitle = resolvedTitle(title, kind: kind)
        let time = now()
        let note = await run { store in
            if kind == .mindmap {
                return try store.createMindmap(
                    title: finalTitle, coverColorHex: coverColorHex, background: paper.style.boardStyle, folderID: folderID, now: time
                )
            }
            if kind.isBoard {
                return try store.createBoard(
                    kind: kind, title: finalTitle, coverColorHex: coverColorHex, background: paper.style.boardStyle, folderID: folderID, now: time
                )
            }
            let note = try store.createNote(kind: kind, title: finalTitle, coverColorHex: coverColorHex, paper: paper, folderID: folderID, now: time)
            // Das Einbandbild liegt schon da, wenn die Karte zum ersten Mal erscheint.
            if let cover {
                try store.saveCoverImage(cover, noteID: note.id)
            }
            return note
        }
        if let note {
            snapshot.upsert(note)
        }
        return note
    }

    /// Legt das Einbandbild eines Notizbuchs ab, ersetzt oder entfernt es (SW-28).
    ///
    /// - Parameters:
    ///   - data: Bilddaten (JPEG, schon verkleinert); `nil` entfernt das Bild.
    ///   - id: Kennung des Notizbuchs.
    func setCover(_ data: Data?, for id: UUID) async {
        let done: Bool? = await run { store in
            if let data {
                try store.saveCoverImage(data, noteID: id)
            } else {
                try store.removeCoverImage(noteID: id)
            }
            return true
        }
        if done == true {
            coverRevision += 1
        }
    }

    /// Ändert Titel, Einbandfarbe, Papier für neue Seiten und Ordner einer Notiz.
    ///
    /// - Parameters:
    ///   - id: Kennung der Notiz.
    ///   - title: neuer Titel; leer = bisheriger Titel bleibt.
    ///   - coverColorHex: neue Einbandfarbe.
    ///   - paper: Papier für neue Seiten.
    ///   - folderID: neuer Ordner oder `nil`.
    func updateNote(_ id: UUID, title: String, coverColorHex: String, paper: PaperSettings, folderID: UUID?) async {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let time = now()
        let note = await run { store in
            try store.updateNote(id, now: time) { note in
                if !trimmed.isEmpty {
                    note.title = trimmed
                }
                note.coverColorHex = coverColorHex
                note.defaultPaper = paper
                note.folderID = folderID
            }
        }
        if let note {
            snapshot.upsert(note)
        }
    }

    /// Verschiebt eine Notiz in einen Ordner.
    ///
    /// - Parameters:
    ///   - id: Kennung der Notiz.
    ///   - folderID: Zielordner oder `nil` für „ohne Ordner“.
    func move(_ id: UUID, toFolder folderID: UUID?) async {
        let time = now()
        let note = await run { store in
            try store.updateNote(id, now: time) { $0.folderID = folderID }
        }
        if let note {
            snapshot.upsert(note)
        }
    }

    // MARK: - PDF-Dokumente

    /// Fügt eine PDF-Datei als Dokument hinzu (SW-64); der Fortschritt steht in `pdfs.work`.
    ///
    /// - Parameters:
    ///   - url: gewählte Datei.
    ///   - title: Titel; leer = Dateiname.
    ///   - coverColorHex: Farbe der Karte als Hex-Text.
    ///   - folderID: Ordner oder `nil`.
    /// - Returns: neues Dokument; `nil`, wenn abgebrochen wurde oder es scheiterte (dann steht die Meldung bereit).
    @discardableResult
    func addPDF(_ url: URL, title: String, coverColorHex: String, folderID: UUID?) async -> NoteMetadata? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = trimmed.isEmpty ? resolvedTitle(url.deletingPathExtension().lastPathComponent, kind: .pdf) : trimmed
        return await takePDF { [now] in
            try await self.pdfs.add(url, title: finalTitle, coverColorHex: coverColorHex, folderID: folderID, now: now())
        }
    }

    /// Nimmt ein entstandenes PDF-Dokument in den Stand auf.
    ///
    /// - Parameter work: lässt das Dokument entstehen.
    /// - Returns: Dokument oder `nil`.
    private func takePDF(_ work: () async throws -> NoteMetadata?) async -> NoteMetadata? {
        do {
            let note = try await work()
            if let note {
                snapshot.upsert(note)
            }
            return note
        } catch {
            errorMessage = ErrorText.message(for: error)
            return nil
        }
    }

    /// Legt eine Notiz in den Papierkorb oder holt sie zurück.
    ///
    /// - Parameters:
    ///   - id: Kennung der Notiz.
    ///   - trashed: `true` = Papierkorb, `false` = wiederherstellen.
    func setTrashed(_ id: UUID, trashed: Bool) async {
        let time = now()
        let note = await run { store in
            try store.setTrashed(id, trashed: trashed, now: time)
        }
        if let note {
            snapshot.upsert(note)
        }
    }

    /// Löscht eine Notiz endgültig.
    ///
    /// - Parameter id: Kennung der Notiz.
    func deletePermanently(_ id: UUID) async {
        let done: Bool? = await run { store in
            try store.deleteNote(id)
            return true
        }
        if done == true {
            snapshot.removeNote(id)
            defaults.removeObject(forKey: PageMemory.key(for: id))
            pdfs.files.cache.remove(id)
        }
    }

    /// Löscht alle Notizen im Papierkorb endgültig.
    func emptyTrash() async {
        for note in snapshot.notes(in: .trash) {
            await deletePermanently(note.id)
        }
    }

    /// Dupliziert eine Notiz; die Kopie bekommt einen freien Titel.
    ///
    /// - Parameter id: Kennung der Vorlage.
    /// - Returns: Kopie oder `nil` bei einem Fehler.
    @discardableResult
    func duplicate(_ id: UUID) async -> NoteMetadata? {
        guard let source = snapshot.note(id) else {
            return nil
        }
        let title = snapshot.uniqueTitle(base: String(localized: "\(source.title) Kopie"))
        let time = now()
        if source.kind == .pdf {
            // Die Datei ist groß: Sie wird mit Fortschritt neben den übrigen Zugriffen kopiert.
            return await takePDF { try await self.pdfs.duplicate(source, title: title, now: time) }
        }
        let copy = await run { store in
            try store.duplicateNote(id, title: title, now: time)
        }
        if let copy {
            snapshot.upsert(copy)
        }
        return copy
    }

    // MARK: - Notiz einem Notizbuch hinzufügen

    /// Notizbücher, denen sich eine Notiz hinzufügen lässt, nach Titel geordnet.
    ///
    /// - Parameter id: Kennung der Notiz.
    /// - Returns: Notizbücher außerhalb des Papierkorbs; leer, wenn die Notiz keine lose Notiz ist.
    func appendTargets(for id: UUID) -> [NoteMetadata] {
        guard let source = snapshot.note(id) else {
            return []
        }
        return snapshot.notes(in: .all, sortedBy: .title).filter { LibraryStore.canAppend(source, to: $0) }
    }

    /// Prüft, ob sich eine Notiz einem Notizbuch hinzufügen lässt (für das Ablegen beim Ziehen).
    ///
    /// - Parameters:
    ///   - id: Kennung der gezogenen Notiz.
    ///   - notebookID: Kennung des Notizbuchs unter dem Finger.
    /// - Returns: `true` für eine lose Notiz und ein Notizbuch, beide nicht im Papierkorb.
    func canAppend(_ id: UUID, to notebookID: UUID) -> Bool {
        guard let source = snapshot.note(id), let notebook = snapshot.note(notebookID) else {
            return false
        }
        return LibraryStore.canAppend(source, to: notebook)
    }

    /// Fügt eine lose Notiz einem Notizbuch hinzu: Ihre Seiten kommen ans Ende; beim Verschieben kommt sie selbst in den Papierkorb, beim Kopieren bleibt sie.
    ///
    /// Danach steht der Hinweis mit „Rückgängig“ bereit; er verschwindet von selbst. Ist die Notiz oder das Notizbuch
    /// nicht vollständig geladen, wird nichts geschrieben und die Meldung sagt es.
    ///
    /// - Parameters:
    ///   - id: Kennung der losen Notiz.
    ///   - notebookID: Kennung des Notizbuchs.
    ///   - isMove: `true` verschiebt, `false` kopiert.
    /// - Returns: `true`, wenn die Notiz hinzugefügt ist.
    @discardableResult
    func append(_ id: UUID, to notebookID: UUID, isMove: Bool = true) async -> Bool {
        let time = now()
        let done = await run { store in
            let record = try store.appendNote(id, to: notebookID, isMove: isMove, now: time)
            return AppendResult(record: record, notebook: try store.loadNote(notebookID), source: try store.loadNote(id))
        }
        guard let done else {
            return false
        }
        snapshot.upsert(done.notebook)
        snapshot.upsert(done.source)
        showAppendNotice(AppendNotice(record: done.record, notebookTitle: done.notebook.title))
        startIndexing()
        return true
    }

    /// Nimmt das zuletzt gemeldete Hinzufügen zurück: Die Seiten verschwinden aus dem Notizbuch, die Notiz kommt wieder.
    ///
    /// Der Hinweis verschwindet erst, wenn das Zurücknehmen gelungen ist (SW-77). Scheitert es – etwa weil etwas noch
    /// nicht geladen ist –, erscheint die Meldung, und der Hinweis bleibt für einen erneuten Versuch stehen. Solange
    /// ein Versuch läuft, löst ein weiterer Tipp nichts aus.
    func undoAppend() async {
        guard let notice = appendNotice, !isUndoingAppend else {
            return
        }
        isUndoingAppend = true
        defer { isUndoingAppend = false }
        // Solange der Versuch läuft, verschwindet der Hinweis nicht von selbst.
        appendNoticeTask?.cancel()
        let time = now()
        let done = await run { store in
            try store.undoAppend(notice.record, now: time)
            return [try store.loadNote(notice.record.notebookID), try store.loadNote(notice.record.sourceID)]
        }
        guard let done else {
            if appendNotice == notice {
                showAppendNotice(notice)
            }
            return
        }
        if appendNotice == notice {
            dismissAppendNotice()
        }
        for note in done {
            snapshot.upsert(note)
        }
    }

    /// Zeigt den Hinweis und lässt ihn nach einigen Sekunden verschwinden.
    ///
    /// - Parameter notice: Hinweis.
    private func showAppendNotice(_ notice: AppendNotice) {
        appendNoticeTask?.cancel()
        appendNotice = notice
        appendNoticeTask = Task { [weak self] in
            try? await Task.sleep(for: self?.timing.notice ?? .zero)
            if !Task.isCancelled, self?.appendNotice == notice {
                self?.appendNotice = nil
            }
        }
    }

    /// Blendet den Hinweis aus; „Rückgängig“ steht danach nicht mehr bereit.
    func dismissAppendNotice() {
        appendNoticeTask?.cancel()
        appendNoticeTask = nil
        appendNotice = nil
    }

    /// Nimmt eine Notiz aus dem Stand, die an anderer Stelle gelöscht wurde (z. B. „Rückgängig“ im Editor).
    ///
    /// - Parameter id: Kennung der Notiz.
    func forget(_ id: UUID) {
        snapshot.removeNote(id)
        defaults.removeObject(forKey: PageMemory.key(for: id))
    }

    /// Übernimmt eine Notiz, die an anderer Stelle geändert wurde (z. B. im Editor), in den Stand.
    ///
    /// - Parameter note: geänderte Notiz.
    func adopt(_ note: NoteMetadata) {
        snapshot.upsert(note)
        startIndexing()
    }

    // MARK: - Ordner

    /// Legt einen Ordner an.
    ///
    /// - Parameters:
    ///   - name: Name; leer = freier Standardname.
    ///   - colorHex: Kennfarbe als Hex-Text.
    /// - Returns: neuer Ordner oder `nil` bei einem Fehler.
    @discardableResult
    func createFolder(name: String, colorHex: String) async -> LibraryFolder? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? snapshot.uniqueFolderName(base: String(localized: "Neuer Ordner")) : trimmed
        let time = now()
        let folder = LibraryFolder(name: finalName, colorHex: colorHex, createdAt: time, modifiedAt: time)
        let saved: LibraryFolder? = await run { store in
            try store.saveFolder(folder)
            return folder
        }
        if let saved {
            snapshot.upsert(saved)
        }
        return saved
    }

    /// Ändert Name und Kennfarbe eines Ordners.
    ///
    /// - Parameters:
    ///   - id: Kennung des Ordners.
    ///   - name: neuer Name; leer = bisheriger Name bleibt.
    ///   - colorHex: neue Kennfarbe.
    func updateFolder(_ id: UUID, name: String, colorHex: String) async {
        guard var folder = snapshot.folder(id) else {
            return
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            folder.name = trimmed
        }
        folder.colorHex = colorHex
        folder.modifiedAt = now()
        let changed = folder
        let saved: LibraryFolder? = await run { store in
            try store.saveFolder(changed)
            return changed
        }
        if let saved {
            snapshot.upsert(saved)
        }
    }

    /// Löscht einen Ordner; seine Notizen bleiben ohne Ordner erhalten.
    ///
    /// - Parameter id: Kennung des Ordners.
    func deleteFolder(_ id: UUID) async {
        let time = now()
        let done: Bool? = await run { store in
            try store.deleteFolder(id, now: time)
            return true
        }
        if done == true {
            snapshot.removeFolder(id)
            if section == .folder(id) {
                selectedSection = .all
            }
        }
    }
}
