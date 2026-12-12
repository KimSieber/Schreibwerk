//
//  NoteEditorModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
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
//  Abhängigkeiten: Foundation, Observation, PencilKit, UIKit,
//  SchreibwerkKern, LibraryService, PageRenderer, ErrorText.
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
    /// Pause nach der letzten Änderung, bevor gespeichert wird.
    static let saveDelay: Duration = .milliseconds(900)

    /// Kennung der Notiz.
    let noteID: UUID
    /// Zugriff auf die Ablage.
    let service: LibraryService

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
    /// Meldung der zuletzt fehlgeschlagenen Aktion.
    var errorMessage: String?

    /// Meldet eine geänderte Notiz an die Bibliothek.
    private let onNoteChange: (NoteMetadata) -> Void
    /// Liefert den aktuellen Zeitpunkt.
    private let now: () -> Date
    /// Einstellungen des Geräts (zuletzt gezeigte Seite).
    private let defaults: UserDefaults
    /// Seite, die beim Öffnen zuerst gezeigt wird, oder `nil` für die zuletzt gezeigte.
    private let initialPageID: UUID?
    /// Handschrift wurde geändert und noch nicht gespeichert.
    private var hasUnsavedDrawing = false
    /// Die gezeigte Seite wurde seit der letzten Vorschau geändert.
    private var isPageDirty = false
    /// Seit dem Öffnen wurde etwas geändert.
    private var hasChanges = false
    /// Laufende verzögerte Speicherung.
    private var saveTask: Task<Void, Never>?
    /// Die Beschreibung der gezeigten Seite wartet auf das Schreiben.
    private var needsPageSave = false
    /// Laufendes Schreiben der Seitenbeschreibung.
    private var pageSaveTask: Task<Void, Never>?

    /// Legt das Modell an.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - service: Zugriff auf die Ablage.
    ///   - defaults: Einstellungen des Geräts.
    ///   - initialPageID: Seite, die zuerst gezeigt wird, oder `nil` für die zuletzt gezeigte.
    ///   - now: liefert den aktuellen Zeitpunkt.
    ///   - onNoteChange: wird mit der geänderten Notiz aufgerufen.
    init(
        noteID: UUID,
        service: LibraryService,
        defaults: UserDefaults = .standard,
        initialPageID: UUID? = nil,
        now: @escaping () -> Date = Date.init,
        onNoteChange: @escaping (NoteMetadata) -> Void = { _ in }
    ) {
        self.noteID = noteID
        self.service = service
        self.defaults = defaults
        self.initialPageID = initialPageID
        self.now = now
        self.onNoteChange = onNoteChange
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
        "editor.lastPage." + noteID.uuidString
    }

    /// Inhalt der gezeigten Seite für Vorschau, Texterkennung und Export.
    var renderInput: PageRenderInput? {
        page.map { PageRenderInput(page: $0, drawing: drawing, background: background, images: images) }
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

    /// Übernimmt eine geänderte Notiz und die Liste ihrer vorhandenen Seiten.
    ///
    /// - Parameters:
    ///   - note: geänderte Notiz.
    ///   - existing: vorhandene Seiten in ihrer Reihenfolge.
    private func adopt(_ note: NoteMetadata, existing: [UUID]) {
        self.note = note
        pageIDs = existing
        hasChanges = true
        onNoteChange(note)
    }

    // MARK: - Öffnen und Schließen

    /// Lädt die Notiz und zeigt die zuletzt gezeigte Seite.
    func open() async {
        guard !isLoaded else {
            return
        }
        let id = noteID
        let time = now()
        let loaded = await run { store -> NoteState in
            var note = try store.reconcilePages(noteID: id, now: time)
            if store.existingPageIDs(of: note).isEmpty {
                note = try store.addPage(to: id, now: time).note
            }
            return NoteState(note: note, existing: store.existingPageIDs(of: note))
        }
        guard let loaded else {
            return
        }
        note = loaded.note
        pageIDs = loaded.existing
        let remembered = initialPageID ?? defaults.string(forKey: lastPageKey).flatMap { UUID(uuidString: $0) }
        pageIndex = remembered.flatMap { pageIDs.firstIndex(of: $0) } ?? 0
        await loadCurrentPage()
        isLoaded = true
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

    /// Inhalt einer Seite als Ergebnis eines Zugriffs.
    private struct PageContent: Sendable {
        /// Beschreibung der Seite.
        let page: PageMetadata
        /// Daten der Handschrift.
        let drawing: Data?
        /// Anhänge der Seite nach Dateiname (PDF-Hintergrund, Bilder).
        let attachments: [String: Data]
    }

    /// Lädt Beschreibung, Handschrift und Anhänge der gezeigten Seite.
    private func loadCurrentPage() async {
        guard let pageID = currentPageID else {
            return
        }
        let id = noteID
        let content = await run { store -> PageContent in
            let page = try store.loadPage(noteID: id, pageID: pageID)
            var attachments: [String: Data] = [:]
            for name in page.referencedAttachments {
                attachments[name] = try? store.loadAttachment(name, noteID: id)
            }
            return PageContent(page: page, drawing: try store.loadDrawing(noteID: id, pageID: pageID), attachments: attachments)
        }
        guard let content else {
            return
        }
        page = content.page
        drawing = content.drawing.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
        background = content.page.background.flatMap { reference in
            content.attachments[reference.attachment].flatMap { PDFSupport.image(of: $0, pageIndex: reference.pageIndex) }
        }
        var loadedImages: [String: UIImage] = [:]
        for element in content.page.elements where element.kind == .image {
            if let name = element.attachment, let data = content.attachments[name], let image = UIImage(data: data) {
                loadedImages[name] = image
            }
        }
        images = loadedImages
        hasUnsavedDrawing = false
        isPageDirty = false
        defaults.set(pageID.uuidString, forKey: lastPageKey)
        contentVersion += 1
    }

    /// Speichert alles Offene und vermerkt die Änderung an der Notiz.
    func close() async {
        await flush()
        guard hasChanges else {
            return
        }
        hasChanges = false
        let id = noteID
        let time = now()
        if let note = await run({ store in try store.updateNote(id, now: time) { _ in } }) {
            self.note = note
            onNoteChange(note)
        }
    }

    // MARK: - Speichern

    /// Übernimmt die geänderte Handschrift von der Zeichenfläche und plant das Speichern.
    ///
    /// - Parameter drawing: aktuelle Handschrift.
    func drawingChanged(_ drawing: PKDrawing) {
        self.drawing = drawing
        hasUnsavedDrawing = true
        isPageDirty = true
        hasChanges = true
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: Self.saveDelay)
            if !Task.isCancelled {
                await self?.saveDrawing()
            }
        }
    }

    /// Schreibt die Handschrift der gezeigten Seite, falls sie geändert wurde.
    private func saveDrawing() async {
        guard hasUnsavedDrawing, let pageID = currentPageID else {
            return
        }
        hasUnsavedDrawing = false
        let id = noteID
        let data = drawing.dataRepresentation()
        let saved: Bool? = await run { store in
            try store.saveDrawing(data, noteID: id, pageID: pageID)
            try store.removeRecognizedText(noteID: id, pageID: pageID)
            return true
        }
        if saved != true {
            hasUnsavedDrawing = true
        }
    }

    /// Speichert sofort: Handschrift und – wenn die Seite geändert wurde – ihr Vorschaubild.
    func flush() async {
        saveTask?.cancel()
        saveTask = nil
        await saveDrawing()
        await pageSaveTask?.value
        guard isPageDirty, let pageID = currentPageID, let input = renderInput else {
            return
        }
        isPageDirty = false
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

    /// Zeigt eine andere Seite; die bisherige wird vorher gespeichert.
    ///
    /// - Parameter index: Position der Seite.
    func goToPage(_ index: Int) async {
        guard pageIDs.indices.contains(index), index != pageIndex else {
            return
        }
        await flush()
        pageIndex = index
        await loadCurrentPage()
    }

    /// Fügt hinter der gezeigten Seite eine neue Seite ein und zeigt sie.
    func addPage() async {
        await flush()
        let id = noteID
        let time = now()
        let current = currentPageID
        let paper = page?.background == nil ? page?.paper : nil
        let state = await run { store -> NoteState in
            let note = try store.loadNote(id)
            let position = current.flatMap { note.pageIDs.firstIndex(of: $0) }.map { $0 + 1 }
            let result = try store.addPage(to: id, at: position, paper: paper, now: time)
            return NoteState(note: result.note, existing: store.existingPageIDs(of: result.note), created: result.page.id)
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
            return NoteState(note: result.note, existing: store.existingPageIDs(of: result.note), created: result.page.id)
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
            return NoteState(note: note, existing: store.existingPageIDs(of: note))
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
        let neighbor = pageIDs[from + offset]
        let id = noteID
        let time = now()
        let shown = currentPageID
        let state = await run { store -> NoteState in
            let note = try store.loadNote(id)
            guard let target = note.pageIDs.firstIndex(of: neighbor) else {
                throw StorageError.notFound(neighbor.uuidString)
            }
            let moved = try store.movePage(noteID: id, pageID: pageID, to: target, now: time)
            return NoteState(note: moved, existing: store.existingPageIDs(of: moved))
        }
        guard let state else {
            return
        }
        adopt(state.note, existing: state.existing)
        if let shown, let index = pageIDs.firstIndex(of: shown) {
            pageIndex = index
        }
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
            await loadCurrentPage()
        }
    }

    /// Ändert das Papier der gezeigten Seite.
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
        await savePage(changed)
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
        changed.elements = elements
        applyPage(changed, refreshesCanvas: false)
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
        needsPageSave = true
        if pageSaveTask == nil {
            pageSaveTask = Task { [weak self] in
                await self?.persistPage()
            }
        }
    }

    /// Schreibt die Beschreibung der gezeigten Seite, bis kein neuerer Stand mehr wartet.
    private func persistPage() async {
        while needsPageSave, let snapshot = page {
            needsPageSave = false
            let id = noteID
            let saved: Bool? = await run { store in
                try store.savePage(snapshot, noteID: id)
                return true
            }
            if saved != true {
                break
            }
        }
        pageSaveTask = nil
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
        let sizes = PDFSupport.pageSizes(of: data)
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
            return NoteState(note: note, existing: store.existingPageIDs(of: note), created: first)
        }
        await show(state)
        return state == nil ? 0 : sizes.count
    }

    /// Inhalt einer Seite für den Export als Ergebnis eines Zugriffs.
    private struct ExportPage: Sendable {
        /// Beschreibung der Seite.
        let page: PageMetadata
        /// Daten der Handschrift.
        let drawing: Data?
    }

    /// Alle Seiten der Notiz samt Anhängen als Ergebnis eines Zugriffs.
    private struct ExportContent: Sendable {
        /// Seiten in ihrer Reihenfolge.
        let pages: [ExportPage]
        /// Anhänge nach Dateiname.
        let attachments: [String: Data]
    }

    /// Schreibt die ganze Notiz als PDF-Datei.
    ///
    /// - Returns: Adresse der Datei im temporären Ordner oder `nil` bei einem Fehler.
    func exportPDF() async -> URL? {
        await flush()
        let id = noteID
        let ids = pageIDs
        let content = await run { store -> ExportContent in
            var pages: [ExportPage] = []
            var attachments: [String: Data] = [:]
            for pageID in ids {
                let page = try store.loadPage(noteID: id, pageID: pageID)
                for name in page.referencedAttachments where attachments[name] == nil {
                    attachments[name] = try? store.loadAttachment(name, noteID: id)
                }
                pages.append(ExportPage(page: page, drawing: try store.loadDrawing(noteID: id, pageID: pageID)))
            }
            return ExportContent(pages: pages, attachments: attachments)
        }
        guard let content else {
            return nil
        }
        var documents: [String: PDFDocument] = [:]
        var loadedImages: [String: UIImage] = [:]
        let inputs = content.pages.map { item -> PageRenderInput in
            for element in item.page.elements where element.kind == .image {
                if let name = element.attachment, loadedImages[name] == nil, let data = content.attachments[name] {
                    loadedImages[name] = UIImage(data: data)
                }
            }
            var input = PageRenderInput(
                page: item.page, drawing: item.drawing.flatMap { try? PKDrawing(data: $0) }, images: loadedImages
            )
            if let reference = item.page.background, let data = content.attachments[reference.attachment] {
                let document = documents[reference.attachment] ?? PDFDocument(data: data)
                documents[reference.attachment] = document
                input.pdfPage = document?.page(at: reference.pageIndex)
            }
            return input
        }
        do {
            return try PDFExporter.write(inputs, title: note?.title ?? "")
        } catch {
            errorMessage = ErrorText.message(for: error)
            return nil
        }
    }
}
