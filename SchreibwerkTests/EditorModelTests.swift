//
//  EditorModelTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst; v0.3.3: Ablage mit Vermerk der Vorschaubilder)
//  Geändert: 19.12.2026 (v0.4.1: Ablage mit Vermerk entfernter Striche)
//  Geändert: 25.12.2026 (v0.6.1: Ablage der Tests mit Zugang zu zurückgehaltener Handschrift, SW-74)
//
//  Zweck: Prüft das Modell der geöffneten Notiz – Öffnen, Speichern,
//  Seitenaktionen, Papier, Bilder, PDF-Seiten und Export – gegen eine
//  echte Ablage in einem leeren Testordner.
//
//  Abhängigkeiten: Testing, Foundation, PDFKit, PencilKit, UIKit,
//  SchreibwerkKern, Schreibwerk.
//

import Foundation
import PDFKit
import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

/// Sammelt die Notizen, die ein Editor an die Bibliothek meldet.
final class NoteRecorder {
    /// Gemeldete Notizen in ihrer Reihenfolge.
    var notes: [NoteMetadata] = []
}

/// Editor auf einer frisch angelegten Notiz in einem leeren Testordner.
struct EditorFixture {
    /// Modell des Editors.
    let model: NoteEditorModel
    /// Ablage des Testordners.
    let store: LibraryStore
    /// Angelegte Notiz.
    let note: NoteMetadata
    /// Gemeldete Notizen.
    let recorder: NoteRecorder
    /// Einstellungen des Tests.
    let defaults: UserDefaults

    /// Legt Notiz und Editor an.
    ///
    /// - Parameters:
    ///   - kind: Art der Notiz.
    ///   - timing: Zeitwerte.
    init(kind: NoteKind = .notebook, timing: StorageTiming = Support.timing()) throws {
        let root = Support.emptyDirectory()
        let store = LibraryStore(
            root: root, previewLedger: PreviewLedger(directory: Support.emptyDirectory()),
            removalLedger: RemovalLedger(directory: Support.emptyDirectory()), heldInk: HeldInk(directory: Support.emptyDirectory())
        )
        try store.prepare(now: Date())
        let note = try store.createNote(kind: kind, title: "Biologie: Die Zelle", coverColorHex: "#1D9E75", now: Date(timeIntervalSince1970: 1_767_225_600))
        let recorder = NoteRecorder()
        let defaults = Support.defaults()
        self.store = store
        self.note = note
        self.recorder = recorder
        self.defaults = defaults
        model = NoteEditorModel(
            noteID: note.id, service: LibraryService(store: store), defaults: defaults, timing: timing, onNoteChange: { recorder.notes.append($0) }
        )
    }

    /// Zeichnung mit einem kurzen Strich.
    static var sketch: PKDrawing {
        PKDrawing(strokes: [Support.stroke([CGPoint(x: 20, y: 20), CGPoint(x: 120, y: 60), CGPoint(x: 200, y: 40)])])
    }
}

@Suite("Notiz im Editor")
struct EditorModelTests {
    @Test("Öffnen lädt Notiz und erste Seite; erneutes Öffnen ändert nichts")
    func open() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        #expect(model.pageCount == 0)
        #expect(model.currentPageID == nil)
        #expect(model.renderInput == nil)
        await model.open()
        #expect(model.isLoaded)
        #expect(model.note?.id == fixture.note.id)
        #expect(model.pageCount == 1)
        #expect(model.currentPageID == fixture.note.pageIDs[0])
        #expect(model.page?.id == fixture.note.pageIDs[0])
        #expect(model.drawing.strokes.isEmpty)
        #expect(model.contentVersion == 1)
        #expect(model.renderInput != nil)
        await model.open()
        #expect(model.contentVersion == 1)
        #expect(model.errorMessage == nil)
    }

    @Test("Fehlende Notiz wird gemeldet; fehlende Seiten werden ersetzt")
    func openFailures() async throws {
        let store = LibraryStore(root: Support.emptyDirectory())
        let missing = NoteEditorModel(noteID: UUID(), service: LibraryService(store: store), defaults: Support.defaults())
        await missing.open()
        #expect(!missing.isLoaded)
        #expect(missing.errorMessage != nil)
        await missing.flush()
        await missing.close()
        await missing.addPage()
        await missing.setPaper(style: .blank)

        // Eine Notiz, die Seiten nennt, von denen keine da ist, gilt als noch nicht geladen: Es wird nichts ersetzt und nichts geschrieben.
        let fixture = try EditorFixture()
        let pages = fixture.store.paths.pages(fixture.note.id)
        let parked = pages.deletingLastPathComponent().appendingPathComponent("geparkt")
        try FileManager.default.moveItem(at: pages, to: parked)
        let before = try fixture.store.files.read(fixture.store.paths.noteFile(fixture.note.id))
        await fixture.model.open()
        #expect(!fixture.model.isLoaded && fixture.model.isWaitingForStorage)
        #expect(fixture.model.errorMessage == nil, "noch nicht geladen ist kein Fehler")
        #expect(try fixture.store.files.read(fixture.store.paths.noteFile(fixture.note.id)) == before)
        #expect(!FileManager.default.fileExists(atPath: pages.path))
        // Kommen die Seiten an, öffnet der nächste Versuch die Notiz mit ihrer Seite.
        try FileManager.default.moveItem(at: parked, to: pages)
        await fixture.model.waitForRetry()
        #expect(fixture.model.isLoaded && !fixture.model.isWaitingForStorage)
        #expect(fixture.model.currentPageID == fixture.note.pageIDs[0])
        await fixture.model.close()
    }

    @Test("Geänderte Handschrift wird beim Sichern samt Vorschau geschrieben")
    func flushSavesDrawingAndPreview() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        try fixture.store.saveRecognizedText("alt", noteID: fixture.note.id, pageID: pageID)
        model.drawingChanged(EditorFixture.sketch)
        await model.flush()
        let data = try #require(try fixture.store.loadDrawing(noteID: fixture.note.id, pageID: pageID))
        #expect(try PKDrawing(data: data).strokes.count == 1)
        #expect(try fixture.store.loadPreview(noteID: fixture.note.id, pageID: pageID) != nil)
        #expect(try fixture.store.loadRecognizedText(noteID: fixture.note.id, pageID: pageID) == nil)
        #expect(model.previewStamp != .distantPast)
        let stamp = model.previewStamp
        await model.flush()
        #expect(model.previewStamp == stamp)
    }

    @Test("Ohne weiteres Zutun wird kurz nach der letzten Änderung gespeichert")
    func delayedSave() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        let pageID = try #require(fixture.model.currentPageID)
        fixture.model.drawingChanged(EditorFixture.sketch)
        fixture.model.drawingChanged(EditorFixture.sketch)
        #expect(try fixture.store.loadDrawing(noteID: fixture.note.id, pageID: pageID) == nil)
        try await Task.sleep(for: .milliseconds(1500))
        #expect(try fixture.store.loadDrawing(noteID: fixture.note.id, pageID: pageID) != nil)
    }

    @Test("Schließen meldet die geänderte Notiz; ohne Änderung bleibt sie unberührt")
    func close() async throws {
        let untouched = try EditorFixture()
        await untouched.model.open()
        await untouched.model.close()
        #expect(untouched.recorder.notes.isEmpty)
        #expect(try untouched.store.loadNote(untouched.note.id) == untouched.note)

        let fixture = try EditorFixture()
        await fixture.model.open()
        fixture.model.drawingChanged(EditorFixture.sketch)
        await fixture.model.close()
        #expect(fixture.recorder.notes.count == 1)
        #expect(try fixture.store.loadNote(fixture.note.id).modifiedAt > fixture.note.modifiedAt)
        await fixture.model.close()
        #expect(fixture.recorder.notes.count == 1)
    }

    @Test("Seiten hinzufügen, blättern, duplizieren, verschieben, löschen")
    func pages() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let first = try #require(model.currentPageID)
        model.drawingChanged(EditorFixture.sketch)

        await model.addPage()
        #expect(model.pageCount == 2)
        #expect(model.pageIndex == 1)
        #expect(model.drawing.strokes.isEmpty)
        let second = try #require(model.currentPageID)
        #expect(fixture.recorder.notes.last?.pageIDs == [first, second])

        await model.goToPage(0)
        #expect(model.currentPageID == first)
        #expect(model.drawing.strokes.count == 1)
        await model.goToPage(0)
        await model.goToPage(7)
        await model.goToPage(-1)
        #expect(model.pageIndex == 0)

        await model.duplicatePage(first)
        #expect(model.pageCount == 3)
        #expect(model.pageIndex == 1)
        let copy = try #require(model.currentPageID)
        #expect(model.drawing.strokes.count == 1)
        #expect(model.pageIDs == [first, copy, second])

        await model.movePage(copy, by: 1)
        #expect(model.pageIDs == [first, second, copy])
        #expect(model.pageIndex == 2)
        await model.movePage(copy, by: 1)
        await model.movePage(first, by: -1)
        await model.movePage(UUID(), by: 1)
        #expect(model.pageIDs == [first, second, copy])
        await model.movePage(first, by: 1)
        #expect(model.pageIDs == [second, first, copy])
        #expect(model.currentPageID == copy)

        await model.deletePage(second)
        #expect(model.pageIDs == [first, copy])
        #expect(model.currentPageID == copy)
        await model.deletePage(copy)
        #expect(model.pageIDs == [first])
        #expect(model.currentPageID == first)
        await model.deletePage(first)
        #expect(model.pageCount == 1)
        #expect(model.currentPageID != first)
        #expect(model.drawing.strokes.isEmpty)
        await model.deletePage(UUID())
        #expect(model.errorMessage != nil)
    }

    @Test("Die zuletzt gezeigte Seite wird beim nächsten Öffnen wieder gezeigt")
    func remembersPage() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        await fixture.model.addPage()
        let shown = fixture.model.currentPageID
        let again = NoteEditorModel(noteID: fixture.note.id, service: fixture.model.service, defaults: fixture.defaults)
        await again.open()
        #expect(again.pageIndex == 1)
        #expect(again.currentPageID == shown)
    }

    @Test("Papier der Seite ändern; neue Seiten übernehmen es")
    func paper() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let version = model.pageVersion
        await model.setPaper(style: .squared)
        #expect(model.page?.paper.style == .squared)
        #expect(model.pageVersion == version + 1)
        await model.setPaper(style: .squared)
        #expect(model.pageVersion == version + 1)
        await model.setPaper(format: .a5Portrait)
        #expect(model.page?.size == PageSize(width: 420, height: 595))
        let pageID = try #require(model.currentPageID)
        #expect(try fixture.store.loadPage(noteID: fixture.note.id, pageID: pageID).paper == PaperSettings(style: .squared, format: .a5Portrait))
        await model.addPage()
        #expect(model.page?.paper == PaperSettings(style: .squared, format: .a5Portrait))
    }

    @Test("Bild als Anhang ablegen; Unlesbares wird gemeldet")
    func images() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        let stored = try #require(await fixture.model.addImage(Support.picture().data))
        #expect(stored.name.hasSuffix(".jpg"))
        #expect(fixture.model.images[stored.name] != nil)
        #expect(try fixture.store.loadAttachment(stored.name, noteID: fixture.note.id).isEmpty == false)
        #expect(await fixture.model.addImage(Data("kein Bild".utf8)) == nil)
        #expect(fixture.model.errorMessage != nil)
    }

    @Test("PDF als Seiten einfügen; Format bleibt, Unlesbares wird gemeldet")
    func importPDF() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let first = try #require(model.currentPageID)
        let count = await model.importPDF(Support.pdf(sizes: [CGSize(width: 300, height: 400), CGSize(width: 500, height: 200)]))
        #expect(count == 2)
        #expect(model.pageCount == 3)
        #expect(model.pageIndex == 1)
        #expect(model.pageIDs.first == first)
        #expect(model.page?.size == PageSize(width: 300, height: 400))
        #expect(model.page?.background?.pageIndex == 0)
        #expect(model.background != nil)
        await model.setPaper(format: .a4Landscape)
        #expect(model.page?.size == PageSize(width: 300, height: 400))
        await model.goToPage(2)
        #expect(model.page?.size == PageSize(width: 500, height: 200))
        #expect(model.page?.background?.pageIndex == 1)
        await model.addPage()
        #expect(model.page?.background == nil)
        #expect(model.page?.paper == fixture.note.defaultPaper)
        #expect(await model.importPDF(Data("kein PDF".utf8)) == 0)
        #expect(model.errorMessage != nil)
    }

    @Test("Export als PDF enthält alle Seiten in ihrer Größe")
    func export() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let stored = try #require(await model.addImage(Support.picture().data))
        var page = try #require(model.page)
        page.elements = [
            .text(frame: PageFrame(x: 40, y: 60, width: 300, height: 60), text: "Zellkern und Mitochondrien"),
            .image(frame: PageFrame(x: 40, y: 140, width: 80, height: 40), attachment: stored.name),
        ]
        await model.savePage(page)
        await model.savePage(page)
        model.drawingChanged(EditorFixture.sketch)
        await model.importPDF(Support.pdf(sizes: [CGSize(width: 300, height: 400)]))
        let url = try #require(await model.exportPDF())
        #expect(url.lastPathComponent == "Biologie  Die Zelle.pdf")
        let document = try #require(PDFDocument(url: url))
        #expect(document.pageCount == 2)
        #expect(document.page(at: 0)?.bounds(for: .mediaBox).size == CGSize(width: 595, height: 842))
        #expect(document.page(at: 1)?.bounds(for: .mediaBox).size == CGSize(width: 300, height: 400))
        #expect(document.page(at: 0)?.string?.contains("Zellkern") == true)
        #expect(document.page(at: 1)?.string?.contains("Seite 1") == true)
        await model.goToPage(0)
        #expect(model.images[stored.name] != nil)
        #expect(model.page?.elements.count == 2)
    }

    @Test("Vor dem sofortigen Speichern wird die laufende Eingabe übernommen – auch beim Blättern")
    func pendingInput() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let first = try #require(model.currentPageID)
        let typed = PageElement.text(frame: PageFrame(x: 40, y: 40, width: 200, height: 40), text: "getippt")
        var calls = 0
        model.commitPendingInput = {
            calls += 1
            if model.currentPageID == first {
                model.updateElements([typed])
            }
        }
        await model.flush()
        #expect(calls == 1)
        #expect(try fixture.store.loadPage(noteID: fixture.note.id, pageID: first).elements == [typed])

        let later = PageElement.text(frame: PageFrame(x: 40, y: 140, width: 200, height: 40), text: "vor dem Blättern")
        model.commitPendingInput = {
            calls += 1
            if model.currentPageID == first {
                model.updateElements([typed, later])
            }
        }
        await model.addPage()
        #expect(calls >= 2 && model.pageIndex == 1)
        #expect(try fixture.store.loadPage(noteID: fixture.note.id, pageID: first).elements == [typed, later])
        #expect(model.page?.elements.isEmpty == true, "die neue Seite bekommt das Textfeld nicht")
        await model.close()
    }
}
