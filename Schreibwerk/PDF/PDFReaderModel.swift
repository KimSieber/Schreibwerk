//
//  PDFReaderModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//
//  Zweck: Zustand eines geöffneten PDF-Dokuments: Holen der Datei mit
//  Fortschritt und Abbruch, gezeigte Seite, Suche im Text der Datei und
//  der Abgleich mit der Ablage. Geschrieben wird nichts.
//
//  Der Abgleich liest in Abständen nur die Beschreibung des Dokuments,
//  nie die PDF-Datei; die Abstände sind dieselben wie bei der Notiz.
//
//  Abgrenzung: Ansicht → `PDFReaderView`; Zugriff auf die Seiten → `PDFSource`.
//
//  Abhängigkeiten: Observation, UIKit, SchreibwerkKern, PDFFiles,
//  PDFSource, SearchHighlight, StorageCheck.
//

import Observation
import SchreibwerkKern
import SwiftUI
import UIKit

/// Zustand eines geöffneten PDF-Dokuments.
@Observable
final class PDFReaderModel: PagedDocument, SearchableDocument {
    /// Abschnitt des Öffnens.
    enum Phase: Equatable {
        /// Die Datei wird geholt; Fortschritt (0…1) oder `nil`, solange er nicht bekannt ist.
        case loading(Double?)
        /// Die Seiten sind zu sehen.
        case ready
        /// Die Datei lässt sich nicht zeigen; Meldung.
        case failed(String)
    }

    /// Kennung des Dokuments.
    let documentID: UUID
    /// Zugang zu den Dateien.
    @ObservationIgnored let files: PDFFiles
    /// Einstellungen des Geräts.
    @ObservationIgnored private let defaults: UserDefaults
    /// Prüfung der Ablage nach dem Öffnen und bei der Rückkehr in die App (SW-83).
    @ObservationIgnored private let check: StorageCheck
    /// Steuerung des laufenden Holens.
    @ObservationIgnored private var control: TransferControl?
    /// Laufende Zählung der Fundstellen.
    @ObservationIgnored private var searchTask: Task<Void, Never>?
    /// Miniaturen der Seitenübersicht; das System leert sie bei Speichermangel.
    @ObservationIgnored private let thumbnails = NSCache<NSNumber, UIImage>()

    /// Beschreibung des Dokuments.
    private(set) var note: NoteMetadata?
    /// Abschnitt des Öffnens.
    private(set) var phase = Phase.loading(nil)
    /// Geöffnete Datei.
    private(set) var source: PDFSource?
    /// Pfad der Kopie auf dem Gerät (zum Teilen).
    private(set) var localFile: URL?
    /// Position der gezeigten Seite.
    private(set) var pageIndex = 0
    /// Größe der gezeigten Seite in Punkt.
    private(set) var pageSize = CGSize.zero
    /// Suche in der Datei.
    let search: SearchHighlight
    /// `true`, wenn das Dokument auf einem anderen Gerät gelöscht oder in den Papierkorb gelegt wurde.
    private(set) var isGone = false
    /// `true`, wenn das nach dem Start wieder geöffnete Dokument fehlt; die Ansicht schließt sich ohne Meldung.
    private(set) var isResumeMissing = false
    /// `true`, wenn die App dieses Dokument nach dem Start von selbst wieder geöffnet hat.
    @ObservationIgnored var isResumed = false

    /// Legt den Zustand an.
    ///
    /// - Parameters:
    ///   - documentID: Kennung des Dokuments.
    ///   - files: Zugang zu den Dateien.
    ///   - defaults: Einstellungen des Geräts.
    ///   - timing: Zeitwerte.
    init(documentID: UUID, files: PDFFiles, defaults: UserDefaults = .standard, timing: StorageTiming = .standard) {
        check = StorageCheck(timing: timing)
        self.documentID = documentID
        self.files = files
        self.defaults = defaults
        search = SearchHighlight()
    }

    // MARK: - Öffnen und Schließen

    /// Holt die Datei, falls sie noch nicht auf dem Gerät liegt, und zeigt die zuletzt gezeigte Seite.
    func open() async {
        guard source == nil, control == nil else {
            return
        }
        phase = .loading(nil)
        let control = TransferControl { [weak self] value in
            Task { @MainActor [weak self] in self?.report(value) }
        }
        self.control = control
        defer { self.control = nil }
        let id = documentID
        do {
            note = try await files.service.perform { try $0.loadNote(id) }
            let url = try await files.localFile(id, control: control)
            let opened = try await Task.detached { try PDFSource(url: url) }.value
            guard !control.isCancelled else {
                return
            }
            localFile = url
            source = opened
            await show(startIndex(count: opened.pageCount))
            phase = .ready
        } catch is CancellationError {
            return
        } catch StorageError.notFound where isResumed {
            isResumeMissing = true
        } catch {
            phase = .failed(ErrorText.message(for: error))
        }
    }

    /// Übernimmt den Fortschritt des Holens.
    ///
    /// - Parameter value: Fortschritt (0…1).
    private func report(_ value: Double) {
        if case .loading = phase, control != nil {
            phase = .loading(value)
        }
    }

    /// Bricht das Holen der Datei ab.
    func cancelLoading() {
        control?.cancel()
    }

    /// Schließt das Dokument.
    func close() {
        cancelLoading()
        searchTask?.cancel()
        stopChecking()
        thumbnails.removeAllObjects()
    }

    /// Seite, die beim Öffnen erscheint: die zuletzt gezeigte, sonst die erste.
    ///
    /// - Parameter count: Zahl der Seiten.
    /// - Returns: Position ab 0.
    private func startIndex(count: Int) -> Int {
        guard let text = defaults.string(forKey: PageMemory.key(for: documentID)), case .page(_, let index?) = RememberedPage(text: text) else {
            return 0
        }
        return min(index, count - 1)
    }

    // MARK: - Abgleich

    /// Sieht nach, ob ein anderes Gerät die Beschreibung geändert oder das Dokument gelöscht hat: nach dem Öffnen und bei der Rückkehr in die App.
    func checkStorage() {
        check.start { [weak self] in
            await self?.syncFromStorage()
        }
    }

    /// Beendet die Nachschau.
    func stopChecking() {
        check.stop()
    }

    /// Wartet Prüfung und Nachschau ab (für Tests).
    func waitForCheck() async {
        await check.wait()
    }

    /// Liest die Beschreibung nach: Titel und Farbe können sich geändert haben, das Dokument kann fort sein.
    func syncFromStorage() async {
        guard phase == .ready, !isGone else {
            return
        }
        let id = documentID
        do {
            let current = try await files.service.perform { store in
                try store.files.refresh(store.paths.folder(id, in: .documents))
                return try store.loadNote(id)
            }
            if current != note {
                note = current
            }
            isGone = current.isTrashed
        } catch StorageError.notFound {
            isGone = true
        } catch {
            // Gerade nicht erreichbar: Gezeigt wird weiter die Kopie auf dem Gerät.
        }
    }

    // MARK: - Seiten

    /// Zahl der Seiten.
    var pageCount: Int {
        source?.pageCount ?? 0
    }

    /// Kennung der gezeigten Seite.
    var pageID: UUID {
        PDFPageID.id(pageIndex)
    }

    /// `true`, sobald die Seiten zu sehen sind.
    var isLoaded: Bool {
        phase == .ready
    }

    /// Ein PDF hat keine Auftragsliste.
    var hasList: Bool {
        false
    }

    /// `true`, wenn die erste Seite gezeigt wird.
    var isAtFirst: Bool {
        pageIndex == 0
    }

    /// `true`, wenn die letzte Seite gezeigt wird.
    var isAtLast: Bool {
        pageIndex >= pageCount - 1
    }

    /// `true`, wenn es eine vorige Seite gibt.
    var canGoBack: Bool {
        isLoaded && !isAtFirst
    }

    /// `true`, wenn es eine nächste Seite gibt.
    var canGoForward: Bool {
        isLoaded && !isAtLast
    }

    /// Seitenanzeige, z. B. „3 / 120“.
    var positionText: String {
        PageBar.positionText(listPage: nil, listCount: 0, pageIndex: pageIndex, pageCount: pageCount)
    }

    /// Ein PDF bekommt keine neuen Seiten.
    var addsPage: (() async -> Void)? {
        nil
    }

    /// Zeigt die erste Seite.
    func goToFirst() async {
        await goToPage(0)
    }

    /// Zeigt die vorige Seite.
    func goBack() async {
        await goToPage(pageIndex - 1)
    }

    /// Zeigt die nächste Seite.
    func goForward() async {
        await goToPage(pageIndex + 1)
    }

    /// Zeigt die letzte Seite.
    func goToLast() async {
        await goToPage(pageCount - 1)
    }

    /// Zeigt eine Seite und merkt sie auf dem Gerät.
    ///
    /// - Parameter index: Position ab 0; außerhalb der Datei geschieht nichts.
    func goToPage(_ index: Int) async {
        guard index != pageIndex, index >= 0, index < pageCount else {
            return
        }
        await show(index)
    }

    /// Zeigt eine Seite.
    ///
    /// - Parameter index: Position ab 0.
    private func show(_ index: Int) async {
        guard let source else {
            return
        }
        let size = await source.pageSize(index)
        pageSize = size
        pageIndex = index
        defaults.set(RememberedPage.page(id: PDFPageID.id(index), index: index).text, forKey: PageMemory.key(for: documentID))
        await refreshMarks()
    }

    /// Zielseite eines Zugs über den Rand.
    ///
    /// - Parameter direction: Richtung des Blätterns.
    /// - Returns: Richtung und Bezeichnung der Zielseite; `nil`, wenn dort nichts mehr kommt.
    func turnTarget(_ direction: PageTurnDirection) -> PageTurnTarget? {
        guard direction == .next ? canGoForward : canGoBack else {
            return nil
        }
        return PageTurnTarget(direction: direction, label: String(localized: "Seite \(String(pageIndex + (direction == .next ? 2 : 0)))"))
    }

    /// Blättert nach einem Zug über den Rand.
    ///
    /// - Parameter direction: Richtung des Blätterns.
    func turn(_ direction: PageTurnDirection) async {
        await goToPage(pageIndex + (direction == .next ? 1 : -1))
    }

    /// Miniatur einer Seite für die Seitenübersicht.
    ///
    /// - Parameter index: Position ab 0.
    /// - Returns: Bild; `nil`, wenn die Aufgabe abgebrochen ist.
    func thumbnail(_ index: Int) async -> UIImage? {
        if let known = thumbnails.object(forKey: NSNumber(value: index)) {
            return known
        }
        guard let source else {
            return nil
        }
        let size = await source.pageSize(index)
        guard let image = await source.image(index, scale: 300 / max(size.width, 1)) else {
            return nil
        }
        thumbnails.setObject(image, forKey: NSNumber(value: index))
        return image
    }

    // MARK: - Suche

    /// Text im leeren Suchfeld.
    var searchPrompt: LocalizedStringKey {
        "In der PDF-Datei suchen"
    }

    /// Laufende Nummer der aktuellen Fundstelle.
    var searchPosition: Int? {
        search.position
    }

    /// `true`, wenn „Voriger“ und „Nächster“ etwas bewirken.
    var canStepSearch: Bool {
        search.canStep
    }

    /// Übernimmt den Text des Suchfelds und zählt die Fundstellen über alle Seiten.
    ///
    /// - Parameter text: Text des Suchfelds.
    func setSearchText(_ text: String) {
        guard search.setQuery(text) else {
            return
        }
        searchTask?.cancel()
        searchTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            await self?.countMatches()
        }
    }

    /// Zählt die Fundstellen und zeigt die der gezeigten Seite.
    private func countMatches() async {
        let terms = search.terms
        guard !Task.isCancelled, !terms.isEmpty, let source, let found = await source.matches(for: terms), search.terms == terms else {
            return
        }
        search.setMatches(found.pages, isHit: found.isHit)
        await refreshMarks()
    }

    /// Bestimmt die Fundstellen der gezeigten Seite.
    private func refreshMarks() async {
        guard search.isActive, let source else {
            return
        }
        let index = pageIndex, terms = search.terms
        let marks = search.isHit == true ? await source.marks(for: terms, on: index) : []
        guard index == pageIndex, terms == search.terms else {
            return
        }
        search.setInput(layoutMarks: marks, elementRanges: [:], pageID: PDFPageID.id(index))
        search.show(marks)
    }

    /// Wartet die laufende Zählung ab (für Tests).
    func waitForSearch() async {
        await searchTask?.value
    }

    /// Zeigt die erste Fundstelle ab der gezeigten Seite.
    func showFirstMatch() async {
        await searchTask?.value
        search.endEditing()
        if search.isActive, let stop = SearchWalk.first(from: pageID, in: search.pageMatches), stop.pageID != pageID {
            await show(stop)
        }
    }

    /// Wechselt zur nächsten oder vorigen Fundstelle der Datei; nach der letzten folgt die erste.
    ///
    /// - Parameter offset: `1` = weiter, `-1` = zurück.
    func stepSearch(by offset: Int) async {
        search.endEditing()
        if search.isActive, let stop = SearchWalk.step(from: pageID, index: search.currentIndex, by: offset, in: search.pageMatches) {
            await show(stop)
        }
    }

    /// Macht eine Fundstelle zur aktuellen und blättert, wenn nötig, auf ihre Seite.
    ///
    /// - Parameter stop: Seite und Position der Fundstelle.
    private func show(_ stop: SearchWalk.Stop) async {
        search.aim(at: stop)
        if stop.pageID == pageID {
            search.select(stop.index)
        } else if let index = search.pageMatches.firstIndex(where: { $0.pageID == stop.pageID }) {
            await goToPage(index)
        }
    }

    /// Beendet die Suche.
    func closeSearch() {
        searchTask?.cancel()
        search.clear()
    }

    // MARK: - Teilen

    /// Stellt die PDF-Datei unter ihrem Titel zum Teilen bereit.
    ///
    /// - Returns: Adresse einer Kopie, die nach dem Dokument benannt ist (ein Klon, der keinen Platz belegt).
    /// - Throws: `StorageError.notLoaded`, solange die Datei nicht auf dem Gerät liegt; sonst der Fehler des
    ///   Dateisystems – wer „PDF teilen“ wählt, erfährt, dass und warum es nicht ging (SW-78).
    func shareFile() throws -> URL {
        guard let localFile else {
            throw StorageError.notLoaded(StoragePaths.pdfFile)
        }
        let folder = FileManager.default.temporaryDirectory.appending(path: "Teilen", directoryHint: .isDirectory)
        let target = folder.appending(path: PDFExporter.fileName(for: note?.title ?? ""))
        // Der Ordner vom letzten Teilen wird ersetzt; gibt es ihn nicht, ist nichts zu entfernen.
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try TransferControl().copy(from: localFile, to: target)
        return target
    }
}
