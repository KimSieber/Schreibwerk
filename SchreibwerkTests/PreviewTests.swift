//
//  PreviewTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.2)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Prüft die Vorschaubilder der Seiten – dass fehlende und
//  veraltete nachgezeichnet werden, auch ohne dass die Seite auf diesem
//  Gerät geöffnet war (Befund SW-27), dass Miniatur und Blatt dasselbe
//  Papier zeigen (Befund SW-26) und dass die Rückfrage beim Löschen die
//  Seite nennt (Befund SW-24).
//
//  Abhängigkeiten: Testing, Foundation, PencilKit, UIKit, SchreibwerkKern,
//  Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

@Suite("Vorschaubilder der Seiten")
struct PreviewTests {
    /// Änderungszeitpunkt des Vorschaubilds einer Seite.
    ///
    /// - Parameters:
    ///   - store: Ablage.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Zeitpunkt oder `nil`, wenn kein Vorschaubild vorliegt.
    private func previewDate(_ store: LibraryStore, _ noteID: UUID, _ pageID: UUID) -> Date? {
        store.files.modificationDate(store.paths.pageItem(StoragePaths.previewFile, noteID, pageID))
    }

    /// Anteil dunkler Bildpunkte in einem Bild – grobes Maß dafür, wie viel Lineatur oder Handschrift es zeigt.
    ///
    /// - Parameter data: JPEG-Daten.
    /// - Returns: Anteil der Bildpunkte, die deutlich dunkler als weiß sind (0…1).
    private func inkShare(_ data: Data?) throws -> Double {
        let image = try #require(data.flatMap { UIImage(data: $0) }?.cgImage)
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try #require(CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        var dark = 0
        for index in stride(from: 0, to: pixels.count, by: 4) where Int(pixels[index]) + Int(pixels[index + 1]) + Int(pixels[index + 2]) < 690 {
            dark += 1
        }
        return Double(dark) / Double(width * height)
    }

    @Test("Notiz mit drei Seiten: Die fehlende Vorschau wird nachgezeichnet, aktuelle bleiben unberührt")
    func missingPreviewIsDrawn() async throws {
        let fixture = try EditorFixture()
        let store = fixture.store
        let noteID = fixture.note.id
        _ = try store.addPage(to: noteID, now: Date())
        let note = try store.addPage(to: noteID, now: Date()).note
        let ids = note.pageIDs
        #expect(ids.count == 3)
        let service = LibraryService(store: store)
        try store.saveDrawing(EditorFixture.sketch.dataRepresentation(), noteID: noteID, pageID: ids[1])

        // So liegt die Notiz auf einem Gerät, das sie nie geöffnet hat: keine einzige Vorschau.
        #expect(store.pagesNeedingPreview(of: note) == ids)
        #expect(await PreviewRefresher.refresh(note, service: service) == 3)
        #expect(store.pagesNeedingPreview(of: note).isEmpty)
        let first = try #require(previewDate(store, noteID, ids[0]))
        let third = try #require(previewDate(store, noteID, ids[2]))
        #expect(try inkShare(try store.loadPreview(noteID: noteID, pageID: ids[1])) > inkShare(try store.loadPreview(noteID: noteID, pageID: ids[0])),
                "die Vorschau zeigt die Handschrift der Seite")

        // Eine Vorschau fehlt: Nur sie entsteht neu.
        try store.files.remove(store.paths.pageItem(StoragePaths.previewFile, noteID, ids[1]))
        #expect(store.pagesNeedingPreview(of: note) == [ids[1]])
        #expect(await PreviewRefresher.refresh(note, service: service) == 1)
        #expect(previewDate(store, noteID, ids[1]) != nil)
        #expect(previewDate(store, noteID, ids[0]) == first)
        #expect(previewDate(store, noteID, ids[2]) == third)
        #expect(await PreviewRefresher.refresh(note, service: service) == 0, "ein zweiter Lauf zeichnet nichts mehr")
    }

    @Test("Veraltete Vorschau wird neu gezeichnet; Grenze und Auslassen werden beachtet")
    func stalePreviewIsRedrawn() async throws {
        let fixture = try EditorFixture()
        let store = fixture.store
        let noteID = fixture.note.id
        let note = try store.addPage(to: noteID, now: Date()).note
        let ids = note.pageIDs
        let service = LibraryService(store: store)
        #expect(await PreviewRefresher.refresh(note, service: service, limit: 1) == 1, "nur die erste Seite")
        #expect(store.pagesNeedingPreview(of: note) == [ids[1]])
        #expect(await PreviewRefresher.refresh(note, service: service, skipping: [ids[1]]) == 0, "ausgelassene Seiten bleiben liegen")
        #expect(await PreviewRefresher.refresh(note, service: service) == 1)
        let empty = try inkShare(try store.loadPreview(noteID: noteID, pageID: ids[0]))

        // Ein anderes Gerät schreibt später Handschrift auf Seite 1.
        try store.saveDrawing(EditorFixture.sketch.dataRepresentation(), noteID: noteID, pageID: ids[0])
        let drawing = store.paths.pageItem(StoragePaths.drawingFile, noteID, ids[0])
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(30)], ofItemAtPath: drawing.path)
        #expect(store.pagesNeedingPreview(of: note) == [ids[0]])
        #expect(await PreviewRefresher.refresh(note, service: service) == 1)
        #expect(try inkShare(try store.loadPreview(noteID: noteID, pageID: ids[0])) > empty)
        #expect(store.pagesNeedingPreview(of: note).isEmpty)

        // Eine Seite, die sich nicht lesen lässt, hält die übrigen nicht auf.
        try Data("kaputt".utf8).write(to: store.paths.pageItem(StoragePaths.pageFile, noteID, ids[0]))
        try store.files.remove(store.paths.pageItem(StoragePaths.previewFile, noteID, ids[1]))
        #expect(await PreviewRefresher.refresh(note, service: service) == 1)
        #expect(previewDate(store, noteID, ids[1]) != nil)
        await #expect(throws: (any Error).self) {
            _ = try await PreviewRefresher.renderInputs(for: [ids[0]], noteID: noteID, service: service)
        }
    }

    @Test("Miniatur und Blatt zeigen dasselbe Papier: Seite mit eigenem Papier, nach Papierwechsel, PDF-Seite")
    func previewUsesPaperOfPage() async throws {
        let fixture = try EditorFixture()
        let store = fixture.store
        let noteID = fixture.note.id
        let service = LibraryService(store: store)
        let own = PaperSettings(style: .squared, format: .a5Portrait)
        let added = try store.addPage(to: noteID, paper: own, now: Date())
        let ids = added.note.pageIDs
        #expect(added.note.defaultPaper != own)

        let standard = await PagePreview.loadSheet(noteID: noteID, pageID: ids[0], service: service)
        #expect(standard == PagePreview.Sheet(style: added.note.defaultPaper.style, size: added.note.defaultPaper.format.size))
        let special = await PagePreview.loadSheet(noteID: noteID, pageID: ids[1], service: service)
        #expect(special == PagePreview.Sheet(style: .squared, size: PaperFormat.a5Portrait.size), "eigenes Papier der Seite, nicht das der Notiz")
        #expect(await PagePreview.loadSheet(noteID: noteID, pageID: nil, service: service) == nil)
        #expect(await PagePreview.loadSheet(noteID: noteID, pageID: UUID(), service: service) == nil)

        // Papierwechsel im Editor: Die Vorschau der Seite wird mit dem neuen Papier gezeichnet.
        let model = fixture.model
        await model.open()
        // Ohne gemerkte Seite öffnet sich die Notiz seit 0.2.3 auf der letzten Seite; geprüft wird die erste.
        await model.goToPage(0)
        await model.refreshPreviews()
        #expect(store.pagesNeedingPreview(of: added.note).isEmpty)
        let blankShare = try inkShare(try store.loadPreview(noteID: noteID, pageID: ids[0]))
        let stamp = model.previewStamp
        await model.setPaper(style: .squared)
        #expect(model.previewStamp > stamp, "die Vorschau entsteht sofort, nicht erst beim Verlassen der Seite")
        #expect(try !store.needsPreview(noteID: noteID, pageID: ids[0]))
        let afterChange = model.previewStamp
        await model.setPaper(style: .squared)
        #expect(model.previewStamp == afterChange, "ohne Änderung wird nichts neu gezeichnet")
        if added.note.defaultPaper.style != .squared {
            #expect(try inkShare(try store.loadPreview(noteID: noteID, pageID: ids[0])) != blankShare, "die Vorschau zeigt das neue Papier")
        }
        let changed = await PagePreview.loadSheet(noteID: noteID, pageID: ids[0], service: service)
        #expect(changed?.style == .squared)

        // PDF-Seite: ohne Vorschaubild ein blankes Blatt in der Größe der PDF-Seite, nie die Lineatur der Notiz.
        await model.importPDF(Support.pdf(sizes: [CGSize(width: 300, height: 400)]))
        let pdfPage = try #require(model.pageIDs.first { !ids.contains($0) }, "die PDF-Seite steht hinter der gezeigten Seite")
        let sheet = await PagePreview.loadSheet(noteID: noteID, pageID: pdfPage, service: service)
        #expect(sheet == PagePreview.Sheet(style: .blank, size: CGSize(width: 300, height: 400)))
        await model.close()
    }

    @Test("Editor: zeichnet beim Nachzeichnen nur, was fehlt; die gezeigte Seite mit ungespeicherten Änderungen bleibt dem Speichern überlassen")
    func editorRefresh() async throws {
        let fixture = try EditorFixture()
        let store = fixture.store
        let noteID = fixture.note.id
        _ = try store.addPage(to: noteID, now: Date())
        let model = fixture.model
        await model.refreshPreviews()
        #expect(model.previewStamp == .distantPast, "vor dem Öffnen geschieht nichts")
        await model.open()
        await model.goToPage(0)
        let ids = model.pageIDs
        #expect(ids.count == 2)
        model.drawingChanged(EditorFixture.sketch)
        await model.refreshPreviews()
        #expect(previewDate(store, noteID, ids[0]) == nil, "die gezeigte Seite ist noch nicht gespeichert")
        #expect(previewDate(store, noteID, ids[1]) != nil)
        let stamp = model.previewStamp
        #expect(stamp > .distantPast)
        await model.refreshPreviews()
        #expect(model.previewStamp == stamp, "nichts zu zeichnen, kein neuer Stand")
        await model.flush()
        #expect(previewDate(store, noteID, ids[0]) != nil)
        await model.close()
    }

    @Test("Bibliothek: Die Karte einer losen Notiz bekommt ihre Vorschau, ohne dass die Notiz geöffnet war")
    func libraryDrawsMissingPreviews() async throws {
        let (model, root) = Support.library()
        await model.reload()
        await model.waitForIndexing()
        let store = LibraryStore(root: root)
        let createdLoose = await model.createNote(kind: .looseNote, title: "Einkauf", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        let createdBook = await model.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        let loose = try #require(createdLoose), book = try #require(createdBook)
        await model.waitForIndexing()
        try store.files.remove(store.paths.pageItem(StoragePaths.previewFile, loose.id, loose.pageIDs[0]))
        let stamp = model.previewStamp
        await model.reload()
        await model.waitForIndexing()
        #expect(previewDate(store, loose.id, loose.pageIDs[0]) != nil)
        #expect(model.previewStamp > stamp, "die Karten laden ihre Vorschau neu")
        #expect(previewDate(store, book.id, book.pageIDs[0]) == nil, "Notizbücher zeigen den Einband; ihre Seiten zeichnet die Seitenübersicht")
        let again = model.previewStamp
        await model.reload()
        await model.waitForIndexing()
        #expect(model.previewStamp == again)
        Support.render(
            NoteCard(note: loose, hit: nil, service: model.service, previewStamp: model.previewStamp), size: CGSize(width: 200, height: 300)
        )
    }

    @Test("Neue Seite hinter einer nicht gezeigten Seite bekommt deren Papier und steht hinter ihr")
    func newPageFollowsChosenPage() async throws {
        let fixture = try EditorFixture()
        let store = fixture.store
        let noteID = fixture.note.id
        let model = fixture.model
        await model.open()
        await model.setPaper(style: .squared)
        await model.addPage()
        await model.setPaper(style: .dotted)
        let ids = model.pageIDs
        #expect(model.pageIndex == 1)

        // Gezeigt wird Seite 2 (gepunktet); eingefügt wird hinter Seite 1 (kariert).
        await model.addPage(after: ids[0])
        #expect(model.pageIDs.count == 3)
        #expect(model.pageIDs[0] == ids[0] && model.pageIDs[2] == ids[1], "die neue Seite steht hinter Seite 1")
        #expect(model.pageIndex == 1, "die neue Seite wird gezeigt")
        #expect(model.page?.paper.style == .squared, "Papier der Seite davor, nicht der zuvor gezeigten")
        #expect(try store.loadPage(noteID: noteID, pageID: ids[1]).paper.style == .dotted)

        // Duplizieren, Verschieben und Löschen treffen die genannte Seite, nicht die gezeigte.
        await model.goToPage(2)
        await model.duplicatePage(ids[0])
        #expect(model.pageIDs.count == 4 && model.pageIDs[0] == ids[0] && model.pageIndex == 1)
        let copy = model.pageIDs[1]
        #expect(model.page?.paper.style == .squared)
        await model.goToPage(3)
        await model.movePage(ids[0], by: 1)
        #expect(Array(model.pageIDs.prefix(2)) == [copy, ids[0]])
        #expect(model.currentPageID == ids[1], "die gezeigte Seite bleibt die gezeigte")
        await model.deletePage(copy)
        #expect(!model.pageIDs.contains(copy) && model.pageIDs.first == ids[0])
        #expect(model.currentPageID == ids[1])
        await model.close()
    }

    @Test("Rückfrage beim Löschen nennt die Seite")
    func deleteQuestion() {
        #expect(PageOverview.deleteQuestion(pageNumber: 1) == "Seite 1 löschen?")
        #expect(PageOverview.deleteQuestion(pageNumber: 12) == "Seite 12 löschen?")
    }
}
