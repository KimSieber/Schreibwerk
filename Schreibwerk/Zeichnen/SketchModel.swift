//
//  SketchModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.6)
//  Geändert: 17.12.2026 (v0.3.2: Übungsstand „Wird geladen …“ und erneuter Versuch)
//  Geändert: 20.12.2026 (v0.4.4: eigene Stiftleiste beim Üben, SW-45)
//
//  Zweck: Zustand des Bereichs „Zeichnen lernen“: die Vorlagen, die Suche
//  nach Namen und der Übungsstand aus der Ablage (ob und wie oft eine
//  Vorlage als geübt markiert wurde). Legt eine Übungszeichnung als lose
//  Notiz ab.
//
//  Abgrenzung: Der Ablauf einer Übung (Schritte, Durchpausen) →
//  `SketchSession`; Lesen und Schreiben der Dateien → Kern.
//
//  Abhängigkeiten: Observation, PencilKit, SchreibwerkKern,
//  LibraryService, LibraryModel, SketchSupport, ErrorText.
//

import Observation
import PencilKit
import SchreibwerkKern
import SwiftUI

/// Zustand des Bereichs „Zeichnen lernen“.
@Observable
final class SketchModel {
    /// Alle Vorlagen.
    let catalog: SketchCatalog
    /// Zugang zur Ablage.
    @ObservationIgnored let service: LibraryService
    /// Liefert den aktuellen Zeitpunkt.
    @ObservationIgnored private let now: () -> Date

    /// Übungsstand je Kennung der Vorlage.
    private(set) var practice: [String: SketchPractice] = [:]
    /// `false`, solange der Übungsstand auf diesem Gerät noch nicht geladen ist; dann wird er nicht geändert.
    private(set) var isPracticeLoaded = true
    /// Geplanter erneuter Versuch, den Übungsstand zu lesen.
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    /// Abstand, in dem nach „noch nicht geladen“ erneut versucht wird.
    static var retryInterval: Duration = .seconds(2)
    /// Suchtext der Übersicht.
    var searchText = ""
    /// Fehlermeldung der Ablage.
    var errorMessage: String?

    /// Legt den Zustand an.
    ///
    /// - Parameters:
    ///   - service: Zugang zur Ablage.
    ///   - catalog: Vorlagen; Vorgabe sind die Vorlagen aus den Ressourcen der App.
    ///   - now: liefert den aktuellen Zeitpunkt.
    init(service: LibraryService, catalog: SketchCatalog = SketchResources.catalog, now: @escaping () -> Date = Date.init) {
        self.service = service
        self.catalog = catalog
        self.now = now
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

    /// Liest den Übungsstand aller Vorlagen aus der Ablage.
    ///
    /// Ist er auf diesem Gerät noch nicht geladen, bleibt der bisherige Stand stehen, die Ansicht
    /// zeigt „Wird geladen …“, und es wird selbsttätig erneut versucht – ohne Meldung.
    func reload() async {
        do {
            practice = try await service.perform { try $0.loadPractice() }
            isPracticeLoaded = true
        } catch where StorageError.isNotLoaded(error) {
            isPracticeLoaded = false
            scheduleRetry()
        } catch {
            errorMessage = ErrorText.message(for: error)
        }
    }

    /// Plant das erneute Lesen des Übungsstands.
    private func scheduleRetry() {
        guard retryTask == nil else {
            return
        }
        retryTask = Task { [weak self] in
            try? await Task.sleep(for: Self.retryInterval)
            guard !Task.isCancelled, let model = self else {
                return
            }
            model.retryTask = nil
            await model.reload()
        }
    }

    /// Wartet einen geplanten erneuten Versuch ab (für Tests).
    func waitForRetry() async {
        await retryTask?.value
    }

    /// `true`, solange ein Suchtext eingegeben ist.
    var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Vorlagen, die zum Suchtext passen.
    var results: [SketchTemplate] {
        catalog.search(searchText)
    }

    /// Gruppen, die Vorlagen enthalten, in fester Reihenfolge.
    var groups: [SketchGroup] {
        SketchGroup.allCases.filter { !catalog.templates(in: $0).isEmpty }
    }

    /// Wie oft eine Vorlage als geübt markiert wurde.
    ///
    /// - Parameter templateID: Kennung der Vorlage.
    /// - Returns: Anzahl der Markierungen.
    func count(_ templateID: String) -> Int {
        practice[templateID]?.count ?? 0
    }

    /// Zahl der Vorlagen einer Gruppe, die mindestens einmal geübt wurden.
    ///
    /// - Parameter group: Gruppe.
    /// - Returns: Anzahl.
    func practicedCount(in group: SketchGroup) -> Int {
        catalog.templates(in: group).reduce(0) { $0 + (count($1.id) > 0 ? 1 : 0) }
    }

    /// Text zum Übungsstand einer Vorlage.
    ///
    /// - Parameters:
    ///   - count: Anzahl der Markierungen.
    ///   - isLoaded: `false`, solange der Übungsstand noch nicht geladen ist.
    /// - Returns: „Noch nicht geübt“, „n-mal geübt“ oder „Wird geladen …“ in der Sprache der Oberfläche.
    static func statusText(_ count: Int, isLoaded: Bool = true) -> String {
        guard isLoaded else {
            return String(localized: "Wird geladen …")
        }
        return count > 0 ? String(localized: "\(String(count))-mal geübt") : String(localized: "Noch nicht geübt")
    }

    /// Markiert eine Vorlage als geübt.
    ///
    /// - Parameter templateID: Kennung der Vorlage.
    func markPracticed(_ templateID: String) async {
        guard isPracticeLoaded else {
            return
        }
        let time = now()
        if let changed = await run({ try $0.markPracticed(templateID, now: time) }) {
            practice[templateID] = changed
        }
    }

    /// Setzt den Übungsstand einer Vorlage zurück.
    ///
    /// - Parameter templateID: Kennung der Vorlage.
    func clearPractice(_ templateID: String) async {
        guard isPracticeLoaded else {
            return
        }
        let time = now()
        if let changed = await run({ try $0.clearPractice(templateID, now: time) }) {
            practice[templateID] = changed
        }
    }

    /// Legt eine Übungszeichnung als lose Notiz ab.
    ///
    /// Verarbeitung: Die Notiz bekommt den Namen der Vorlage und ein leeres
    /// Blatt; die Zeichnung liegt im oberen Teil der Seite, so groß wie
    /// gezeichnet oder – auf einem schmalen Blatt – eingepasst.
    ///
    /// - Parameters:
    ///   - drawing: Zeichnung in den Koordinaten des Zeichenfelds.
    ///   - side: Seitenlänge des Zeichenfelds, in dem gezeichnet wurde.
    ///   - template: Vorlage, zu der geübt wurde.
    ///   - library: Bibliothek, in der die Notiz erscheint.
    /// - Returns: neue Notiz oder `nil`, wenn nichts gezeichnet ist oder die Ablage den Zugriff verweigert.
    @discardableResult
    func adopt(_ drawing: PKDrawing, side: CGFloat, template: SketchTemplate, into library: LibraryModel) async -> NoteMetadata? {
        await adopt(drawing, side: side, title: template.name.localized, into: library)
    }

    /// Legt eine Übungszeichnung unter einem Namen als lose Notiz ab – auch für eigene Vorlagen.
    ///
    /// - Parameters:
    ///   - drawing: Zeichnung in den Koordinaten des Zeichenfelds.
    ///   - side: Seitenlänge des Zeichenfelds, in dem gezeichnet wurde.
    ///   - title: Name der Vorlage; die Notiz heißt danach.
    ///   - library: Bibliothek, in der die Notiz erscheint.
    /// - Returns: neue Notiz oder `nil`, wenn nichts gezeichnet ist oder die Ablage den Zugriff verweigert.
    @discardableResult
    func adopt(_ drawing: PKDrawing, side: CGFloat, title base: String, into library: LibraryModel) async -> NoteMetadata? {
        guard !drawing.strokes.isEmpty else {
            return nil
        }
        let paper = PaperSettings(style: .blank, format: PaperSettings.standard.format)
        let title = library.snapshot.uniqueTitle(base: base)
        guard let note = await library.createNote(kind: .looseNote, title: title, coverColorHex: Self.coverColorHex, paper: paper, folderID: nil),
              let pageID = note.pageIDs.first else {
            errorMessage = library.errorMessage
            return nil
        }
        let data = SketchInk.fitted(drawing, from: side, into: Self.placement(on: paper.format.size, side: side)).dataRepresentation()
        let noteID = note.id
        let saved: Bool? = await run { store in
            try store.saveDrawing(data, noteID: noteID, pageID: pageID)
            return true
        }
        guard saved == true else {
            return nil
        }
        library.adopt(note)
        return note
    }

    /// Einbandfarbe der Notizen, die aus einer Übung entstehen.
    static let coverColorHex = "#378ADD"

    /// Platz der Übungszeichnung auf dem Blatt.
    ///
    /// - Parameters:
    ///   - pageSize: Größe der Seite in Punkt.
    ///   - side: Seitenlänge des Zeichenfelds, in dem gezeichnet wurde.
    /// - Returns: quadratischer Rahmen im oberen Teil der Seite, höchstens 80 % der kürzeren Seite.
    static func placement(on pageSize: CGSize, side: CGFloat) -> CGRect {
        let fitted = min(max(side, 1), min(pageSize.width, pageSize.height) * 0.8)
        return CGRect(x: (pageSize.width - fitted) / 2, y: min(pageSize.height * 0.12, pageSize.height - fitted), width: fitted, height: fitted)
    }
}

/// Art des Übens.
enum SketchMode: String, CaseIterable, Identifiable {
    /// Schritt für Schritt: Die Vorlage entsteht Strich für Strich.
    case steps
    /// Durchpausen: Die Vorlage liegt blass unter dem Zeichenfeld.
    case trace
    /// Frei üben: leeres Zeichenfeld neben der Vorlage.
    case free

    /// Kennung für Listen.
    var id: String { rawValue }

    /// Name in der Oberfläche.
    var title: String {
        switch self {
        case .steps: return String(localized: "Schritt für Schritt")
        case .trace: return String(localized: "Durchpausen")
        case .free: return String(localized: "Frei üben")
        }
    }
}

/// Ablauf einer Übung zu einer Vorlage.
@Observable
final class SketchSession: PracticeSession {
    /// Zeit je Schritt beim selbsttätigen Ablauf in Sekunden.
    static let stepDuration: TimeInterval = 1.2

    /// Vorlage, zu der geübt wird.
    let template: SketchTemplate
    /// Art des Übens.
    var mode = SketchMode.steps {
        didSet {
            isPlaying = false
        }
    }
    /// Schritt für Schritt: Zahl der gezeigten Striche (1 … Zahl der Striche).
    private(set) var step = 1
    /// `true`, solange die Schritte von selbst ablaufen.
    private(set) var isPlaying = false
    /// Zeichnung beim Durchpausen, in den Koordinaten des Zeichenfelds.
    var traceDrawing = PKDrawing()
    /// Zeichnung beim freien Üben.
    var freeDrawing = PKDrawing()
    /// Seitenlänge des Zeichenfelds, in dem zuletzt gezeichnet wurde.
    var padSide: CGFloat = 300

    /// Legt den Ablauf an.
    ///
    /// - Parameter template: Vorlage.
    init(template: SketchTemplate) {
        self.template = template
    }

    /// Zahl der Striche der Vorlage.
    var strokeCount: Int {
        template.strokes.count
    }

    /// `true`, wenn es einen Schritt zurück gibt.
    var canStepBack: Bool {
        step > 1
    }

    /// `true`, wenn es einen weiteren Schritt gibt.
    var canStepForward: Bool {
        step < strokeCount
    }

    /// Geht einen Schritt weiter; der selbsttätige Ablauf endet.
    func stepForward() {
        isPlaying = false
        step = min(step + 1, max(strokeCount, 1))
    }

    /// Geht einen Schritt zurück; der selbsttätige Ablauf endet.
    func stepBack() {
        isPlaying = false
        step = max(step - 1, 1)
    }

    /// Startet oder hält den selbsttätigen Ablauf; am Ende beginnt er von vorn.
    func togglePlaying() {
        if isPlaying {
            isPlaying = false
            return
        }
        guard strokeCount > 1 else {
            return
        }
        if !canStepForward {
            step = 1
        }
        isPlaying = true
    }

    /// Takt des selbsttätigen Ablaufs: zeigt den nächsten Strich und hält am Ende an.
    func tick() {
        guard isPlaying else {
            return
        }
        step = min(step + 1, max(strokeCount, 1))
        if !canStepForward {
            isPlaying = false
        }
    }

    /// Strich, der beim Durchpausen als nächster hervorgehoben wird; `nil`, wenn alle gezeichnet sind.
    var nextTraceIndex: Int? {
        traceDrawing.strokes.count < strokeCount ? traceDrawing.strokes.count : nil
    }

    /// Hinweis zum gezeigten Schritt.
    var hint: String {
        switch mode {
        case .steps:
            return template.strokes.indices.contains(step - 1) ? template.strokes[step - 1].hint.localized : ""
        case .trace:
            guard let index = nextTraceIndex else {
                return String(localized: "Alle Striche sind gezeichnet. Leere das Feld, um zu wiederholen.")
            }
            return template.strokes[index].hint.localized
        case .free:
            return String(localized: "Zeichne die Vorlage aus dem Kopf nach – so oft du magst.")
        }
    }

    /// Stand der Schritte als Text, z. B. „Schritt 2 von 5“.
    var progressText: String {
        switch mode {
        case .steps:
            return String(localized: "Schritt \(String(step)) von \(String(strokeCount))")
        case .trace:
            let shown = min(traceDrawing.strokes.count + 1, strokeCount)
            return String(localized: "Strich \(String(shown)) von \(String(strokeCount))")
        case .free:
            return ""
        }
    }

    /// Zeichnung der gewählten Art des Übens; leer bei „Schritt für Schritt“.
    var drawing: PKDrawing {
        get {
            switch mode {
            case .steps: return PKDrawing()
            case .trace: return traceDrawing
            case .free: return freeDrawing
            }
        }
        set {
            switch mode {
            case .steps: break
            case .trace: traceDrawing = newValue
            case .free: freeDrawing = newValue
            }
        }
    }

    /// Kennung der gewählten Art des Übens; jede Art hat ihre eigene Rückgängig-Folge.
    var historyKey: String {
        mode.rawValue
    }

    /// Leert das Zeichenfeld der gewählten Art des Übens; bei „Schritt für Schritt“ beginnt die Folge von vorn.
    func clear() {
        isPlaying = false
        switch mode {
        case .steps: step = 1
        case .trace: traceDrawing = PKDrawing()
        case .free: freeDrawing = PKDrawing()
        }
    }
}
