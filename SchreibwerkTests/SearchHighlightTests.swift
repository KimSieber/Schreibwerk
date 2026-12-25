//
//  SearchHighlightTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.3)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Prüft das Hervorheben von Suchtreffern – Lage der erkannten
//  Wörter (Bild und PDF), Ablegen und Nacherkennen, Fundstellen im Modell
//  der geöffneten Notiz, Anordnen, Zeichnen und Sichtbarmachen auf der
//  Zeichenfläche, Wechsel zwischen den Fundstellen und das Ende der
//  Markierung.
//
//  Abhängigkeiten: Testing, Foundation, PencilKit, SwiftUI, UIKit,
//  SchreibwerkKern, Schreibwerk.
//

import Foundation
import PDFKit
import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

@Suite("Fundstellen der Suche im Editor")
struct SearchHighlightTests {
    /// Fundstelle in der Handschrift mit Rahmen.
    private func mark(_ x: Double, _ y: Double, width: Double = 40, height: Double = 20) -> SearchMark {
        SearchMark(frame: PageFrame(x: x, y: y, width: width, height: height), origin: .handwriting)
    }

    /// Editor, der mit einem Suchtext geöffnet wird.
    private func searchModel(_ fixture: EditorFixture, query: String?, pageID: UUID? = nil) -> NoteEditorModel {
        NoteEditorModel(
            noteID: fixture.note.id, service: LibraryService(store: fixture.store), defaults: fixture.defaults,
            initialPageID: pageID, searchQuery: query
        )
    }

    @Test("Zustand: Eingabe, Anzeigen, Wechsel im Kreis, Beenden")
    func state() {
        let idle = SearchHighlight()
        #expect(!idle.isActive)
        idle.setInput(layoutMarks: [mark(0, 0)], elementRanges: [:])
        idle.show([mark(0, 0)])
        idle.next()
        idle.clear()
        #expect(idle.marks.isEmpty && idle.inputVersion == 0 && idle.displayVersion == 0 && idle.current == nil)
        #expect(!SearchHighlight(query: "   ").isActive)

        let search = SearchHighlight(query: "Zell  KERN")
        #expect(search.isActive)
        #expect(search.terms == ["zell", "kern"])
        let id = UUID()
        search.setInput(layoutMarks: [mark(10, 10)], elementRanges: [id: [NSRange(location: 2, length: 4)]])
        #expect(search.inputVersion == 1)
        #expect(search.layoutMarks == [mark(10, 10)])
        #expect(search.elementRanges[id] == [NSRange(location: 2, length: 4)])

        search.show([])
        #expect(search.displayVersion == 0 && search.revealVersion == 0)
        search.next()
        search.previous()
        #expect(search.displayVersion == 0)

        let marks = [mark(10, 10), mark(80, 10), mark(10, 60)]
        search.show(marks)
        #expect(search.marks == marks)
        #expect(search.currentIndex == 0 && search.current == marks[0])
        #expect(search.displayVersion == 1 && search.revealVersion == 1)
        search.show(marks)
        #expect(search.displayVersion == 1 && search.revealVersion == 1)
        search.next()
        #expect(search.currentIndex == 1 && search.revealVersion == 2)
        search.next()
        search.next()
        #expect(search.currentIndex == 0)
        search.previous()
        #expect(search.currentIndex == 2 && search.current == marks[2])

        let shownVersion = search.displayVersion
        search.setInput(layoutMarks: marks, elementRanges: [:])
        #expect(search.marks.isEmpty && search.currentIndex == 0)
        #expect(search.displayVersion == shownVersion + 1 && search.inputVersion == 2)
        search.show(marks)
        #expect(search.marks == marks && search.currentIndex == 0)

        search.clear()
        #expect(!search.isActive)
        #expect(search.marks.isEmpty && search.layoutMarks.isEmpty && search.elementRanges.isEmpty)
        #expect(search.currentIndex == 0 && search.current == nil)
        let version = search.displayVersion
        search.clear()
        #expect(search.displayVersion == version)
    }

    @Test("Zerlegen einer Zeile in Wörter")
    func wordRanges() {
        let text = "  Der  Zellkern\tenthält DNA "
        #expect(TextRecognizer.wordRanges(in: text).map { String(text[$0]) } == ["Der", "Zellkern", "enthält", "DNA"])
        #expect(TextRecognizer.wordRanges(in: "Wort").map { String("Wort"[$0]) } == ["Wort"])
        #expect(TextRecognizer.wordRanges(in: "").isEmpty)
        #expect(TextRecognizer.wordRanges(in: "   ").isEmpty)
    }

    @Test("Gedruckter Text: jedes Wort mit seiner Lage im Bild")
    func recognizedWords() async throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1400, height: 320), format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1400, height: 320))
            ("Zellkern 2026" as NSString).draw(at: CGPoint(x: 60, y: 90), withAttributes: [
                .font: UIFont.systemFont(ofSize: 120, weight: .medium), .foregroundColor: UIColor.black,
            ])
        }
        let picture = try #require(image.cgImage)
        let lines = try #require(await TextRecognizer.recognizeLines(picture))
        let words = lines.flatMap(\.words)
        let first = try #require(words.first { $0.text.localizedCaseInsensitiveContains("Zellkern") })
        let second = try #require(words.first { $0.text.contains("2026") })
        #expect(first.box.minX > 0.01 && first.box.minX < 0.12)
        #expect(first.box.maxX < second.box.minX + 0.02)
        #expect(second.box.maxX > 0.45 && second.box.maxX <= 1)
        for word in [first, second] {
            #expect(word.box.minY > 0.1 && word.box.maxY < 0.9)
            #expect(word.box.height > 0.15)
        }
        #expect(await TextRecognizer.recognize(try #require(image.cgImage)) == lines.map(\.text).joined(separator: "\n"))
    }

    @Test("PDF-Seite: Wörter mit ihrer Lage auf der Seite der Notiz")
    func pdfLines() throws {
        let pdf = Support.pdf(sizes: [CGSize(width: 300, height: 400), CGSize(width: 300, height: 400)])
        let lines = Support.pdfLines(pdf, page: 1, size: CGSize(width: 300, height: 400))
        #expect(lines.count == 1)
        #expect(lines.first?.source == .pdf)
        #expect(lines.first?.words.map(\.text) == ["Seite", "2"])
        let word = try #require(lines.first?.words.first)
        let number = try #require(lines.first?.words.last)
        #expect(word.frame.x > 15 && word.frame.x < 25)
        #expect(word.frame.y > 14 && word.frame.y < 28)
        #expect(word.frame.height > 10 && word.frame.height < 30)
        #expect(word.frame.width > 30 && word.frame.width < 60)
        #expect(number.frame.x > word.frame.x + word.frame.width - 2)

        let doubled = Support.pdfLines(pdf, page: 0, size: CGSize(width: 600, height: 800))
        let wide = try #require(doubled.first?.words.first)
        #expect(abs(wide.frame.x - 2 * word.frame.x) < 1)
        #expect(abs(wide.frame.width - 2 * word.frame.width) < 1)
        #expect(abs(wide.frame.y - 2 * word.frame.y) < 1)

        #expect(Support.pdfLines(pdf, page: 9, size: CGSize(width: 300, height: 400)).isEmpty)
        #expect(Support.pdfLines(Data("kein PDF".utf8), page: 0, size: CGSize(width: 300, height: 400)).isEmpty)
    }

    @Test("Erkennung legt Text und Lage ab; ältere Ablagen werden nacherkannt; geänderte Handschrift wird nicht überschrieben")
    func indexing() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        await fixture.model.importPDF(Support.pdf(sizes: [CGSize(width: 300, height: 400)]))
        let note = try fixture.store.loadNote(fixture.note.id)
        let service = fixture.model.service
        let pdfPage = try #require(note.pageIDs.last)
        let firstPass = await SearchIndexer.indexMissingPages(of: note, service: service)
        #expect(firstPass == 2)
        let layout = try #require(fixture.store.loadRecognizedLayout(noteID: note.id, pageID: pdfPage))
        #expect(layout.lines.flatMap(\.words).map(\.text) == ["Seite", "1"])
        #expect(layout.matches(drawing: try fixture.store.loadDrawing(noteID: note.id, pageID: pdfPage)))
        #expect(fixture.store.loadRecognizedLayout(noteID: note.id, pageID: note.pageIDs[0])?.lines.isEmpty == true)
        let secondPass = await SearchIndexer.indexMissingPages(of: note, service: service)
        #expect(secondPass == 0)

        try fixture.store.files.remove(fixture.store.paths.pageItem(StoragePaths.layoutFile, note.id, pdfPage))
        #expect(try fixture.store.pagesNeedingRecognition(of: note) == [pdfPage])
        let thirdPass = await SearchIndexer.indexMissingPages(of: note, service: service)
        #expect(thirdPass == 1)
        #expect(fixture.store.loadRecognizedLayout(noteID: note.id, pageID: pdfPage) == layout)

        let single = await SearchIndexer.indexPage(pdfPage, noteID: note.id, service: service)
        #expect(single)
        let missing = await SearchIndexer.indexPage(UUID(), noteID: note.id, service: service)
        #expect(!missing)

        let page = try fixture.store.loadPage(noteID: note.id, pageID: pdfPage)
        let pdf = try fixture.store.loadAttachment(try #require(page.background).attachment, noteID: note.id)
        let recognition = try #require(await SearchIndexer.recognition(of: page, drawing: nil, pdf: PDFDocument(data: pdf)))
        #expect(recognition.text.contains("Seite 1"))
        #expect(recognition.layout.drawingSize == 0)
        #expect(recognition.layout.lines.first?.source == .pdf)
        let sketched = try #require(await SearchIndexer.recognition(of: page, drawing: EditorFixture.sketch.dataRepresentation(), pdf: nil))
        #expect(sketched.layout.drawingSize > 0)
        #expect(sketched.layout.lines.allSatisfy { $0.source == .handwriting })
    }

    @Test("Aus der Suche geöffnet: Fundstellen aus der abgelegten Lage der Wörter und aus Textfeldern")
    func marksFromStorage() async throws {
        let fixture = try EditorFixture()
        let pageID = fixture.note.pageIDs[0]
        let drawing = EditorFixture.sketch.dataRepresentation()
        try fixture.store.saveDrawing(drawing, noteID: fixture.note.id, pageID: pageID)
        var page = try fixture.store.loadPage(noteID: fixture.note.id, pageID: pageID)
        let field = PageElement.text(frame: PageFrame(x: 40, y: 300, width: 300, height: 60), text: "Die Zelle und der Zellkern")
        let other = PageElement.text(frame: PageFrame(x: 40, y: 400, width: 300, height: 60), text: "Nichts davon")
        page.elements = [field, other]
        try fixture.store.savePage(page, noteID: fixture.note.id)
        let layout = RecognizedLayout(drawing: drawing, lines: [
            RecognizedLine(source: .handwriting, words: [
                RecognizedWord(text: "Zellwand", frame: PageFrame(x: 50, y: 100, width: 90, height: 24)),
                RecognizedWord(text: "dick", frame: PageFrame(x: 150, y: 100, width: 40, height: 24)),
            ]),
        ])
        try fixture.store.saveRecognition(text: "Zellwand dick", layout: layout, noteID: fixture.note.id, pageID: pageID)

        let model = searchModel(fixture, query: "ZELL", pageID: pageID)
        await model.open()
        #expect(model.search.isActive)
        #expect(model.search.layoutMarks == [SearchMark(frame: PageFrame(x: 50, y: 100, width: 90, height: 24), origin: .handwriting)])
        #expect(model.search.elementRanges == [field.id: [NSRange(location: 4, length: 4), NSRange(location: 18, length: 4)]])
        // Seit 0.2.3 zählt das Öffnen die Fundstellen der ganzen Notiz; danach bleibt die Eingabe stehen – nacherkannt wird nichts.
        await model.waitForSearch()
        let settled = model.search.inputVersion
        #expect(settled >= 1)
        await model.waitForSearchLayout()
        #expect(model.search.inputVersion == settled)
        #expect(model.search.total == 3)
        await model.close()

        let plain = searchModel(fixture, query: nil, pageID: pageID)
        await plain.open()
        #expect(!plain.search.isActive)
        #expect(plain.search.inputVersion == 0)
        await plain.refreshSearchMarks()
        #expect(plain.search.inputVersion == 0)
        await plain.close()
    }

    @Test("Fehlt die Lage der Wörter oder gehört sie zu einer anderen Handschrift, wird einmal nacherkannt und dann markiert")
    func recognizesMissingLayout() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        await fixture.model.importPDF(Support.pdf(sizes: [CGSize(width: 300, height: 400)]))
        await fixture.model.close()
        let note = try fixture.store.loadNote(fixture.note.id)
        let pdfPage = try #require(note.pageIDs.last)
        try fixture.store.saveRecognizedText("Seite 1", noteID: note.id, pageID: pdfPage)
        #expect(fixture.store.loadRecognizedLayout(noteID: note.id, pageID: pdfPage) == nil)

        let model = searchModel(fixture, query: "seite", pageID: pdfPage)
        await model.open()
        await model.waitForSearchLayout()
        await model.waitForSearch()
        #expect(fixture.store.loadRecognizedLayout(noteID: note.id, pageID: pdfPage) != nil, "die Lage der Wörter ist nacherkannt und abgelegt")
        let settled = model.search.inputVersion
        await model.refreshSearchMarks()
        await model.waitForSearchLayout()
        #expect(model.search.inputVersion == settled + 1, "mit abgelegter Lage wird nicht noch einmal nacherkannt")
        #expect(model.search.layoutMarks.count == 1)
        #expect(model.search.layoutMarks.first?.origin == .pdf)
        #expect(fixture.store.loadRecognizedLayout(noteID: note.id, pageID: pdfPage) != nil)

        let stale = RecognizedLayout(drawing: Data("andere Handschrift".utf8), lines: [
            RecognizedLine(source: .handwriting, words: [RecognizedWord(text: "Seite", frame: PageFrame(x: 1, y: 1, width: 5, height: 5))]),
        ])
        try fixture.store.saveRecognition(text: "Seite", layout: stale, noteID: note.id, pageID: note.pageIDs[0])
        await model.goToPage(0)
        await model.waitForSearchLayout()
        #expect(model.search.layoutMarks.isEmpty)
        #expect(fixture.store.loadRecognizedLayout(noteID: note.id, pageID: note.pageIDs[0])?.lines.isEmpty == true)
        let version = model.search.inputVersion
        await model.refreshSearchMarks()
        await model.waitForSearchLayout()
        #expect(model.search.inputVersion == version + 1)
        await model.close()
    }

    @Test("Weiterschreiben und geänderte Elemente beenden die Markierung")
    func clearing() async throws {
        let fixture = try EditorFixture()
        let pageID = fixture.note.pageIDs[0]
        var page = try fixture.store.loadPage(noteID: fixture.note.id, pageID: pageID)
        let field = PageElement.text(frame: PageFrame(x: 40, y: 300, width: 300, height: 60), text: "Zelle")
        page.elements = [field]
        try fixture.store.savePage(page, noteID: fixture.note.id)
        try fixture.store.saveRecognition(text: "", layout: RecognizedLayout(drawing: nil, lines: []), noteID: fixture.note.id, pageID: pageID)

        let writing = searchModel(fixture, query: "zelle", pageID: pageID)
        await writing.open()
        #expect(writing.search.elementRanges.count == 1)
        writing.drawingChanged(EditorFixture.sketch)
        #expect(!writing.search.isActive)
        await writing.close()

        let editing = searchModel(fixture, query: "zelle", pageID: pageID)
        await editing.open()
        editing.updateElements([field])
        #expect(editing.search.isActive)
        var moved = field
        moved.frame.x = 80
        editing.updateElements([moved])
        #expect(!editing.search.isActive)
        await editing.close()
    }

    @Test("Zeichenfläche: Textstellen werden zu Rahmen; Fundstellen werden geordnet, gezeigt und sichtbar gemacht")
    func canvas() throws {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        let window = Support.host(view)
        let size = PaperFormat.a4Portrait.size
        view.load(pageSize: size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        let field = PageElement.text(frame: PageFrame(x: 60, y: 300, width: 320, height: 80), text: "Die Zelle und der Zellkern")
        view.showElements([field], images: [:])
        #expect(view.marksView.isHidden)
        #expect(view.marksView.bounds.size == size)
        #expect(view.marksView.transform.a == view.underlay.transform.a)

        let ranges = [NSRange(location: 4, length: 5), NSRange(location: 18, length: 8)]
        let rects = view.elementsView.textRects(for: field.id, ranges: ranges)
        #expect(rects.count == 2)
        for rect in rects {
            #expect(field.frame.cgRect.insetBy(dx: -2, dy: -2).contains(rect))
            #expect(rect.width > 10 && rect.height > 8 && rect.height < 60)
        }
        #expect(rects[0].minX < rects[1].minX || rects[0].minY < rects[1].minY)
        #expect(view.elementsView.textRects(for: UUID(), ranges: ranges).isEmpty)
        let wrapped = PageElement.text(
            frame: PageFrame(x: 60, y: 420, width: 120, height: 200), text: "Mitochondrien liefern der Zelle Energie für alle Vorgänge"
        )
        view.showElements([field, wrapped], images: [:])
        let whole = try #require(view.elementsView.textRects(for: wrapped.id, ranges: [NSRange(location: 0, length: 57)]).first)
        let word = try #require(view.elementsView.textRects(for: wrapped.id, ranges: [NSRange(location: 0, length: 5)]).first)
        #expect(whole.height > word.height * 1.8, "eine Stelle über mehrere Zeilen bekommt einen Rahmen um alle Zeilen")
        view.showElements([field], images: [:])
        #expect(SearchMarksView(coder: NSCoder()) == nil)
        #expect(view.elementsView.textRects(for: field.id, ranges: [NSRange(location: 400, length: 3)]) == [field.frame.cgRect])

        let ink = SearchMark(frame: PageFrame(x: 100, y: 700, width: 80, height: 24), origin: .handwriting)
        let top = SearchMark(frame: PageFrame(x: 300, y: 60, width: 80, height: 24), origin: .pdf)
        let marks = view.resolveSearchMarks(layoutMarks: [ink, top], elementRanges: [field.id: ranges])
        #expect(marks.count == 4)
        #expect(marks.first == top)
        #expect(marks.last == ink)
        #expect(marks[1].origin == .element(field.id) && marks[2].origin == .element(field.id))

        view.showSearchMarks(marks, currentIndex: 3)
        #expect(!view.marksView.isHidden)
        #expect(view.marksView.marks == marks)
        #expect(view.marksView.currentIndex == 3)
        #expect(view.layers.last === view.marksView)
        view.apply(ToolboxState.standard(), isRulerOn: false, isReadOnly: true)
        #expect(view.layers.last === view.marksView)
        view.marksView.show(marks, currentIndex: 9)
        #expect(view.marksView.currentIndex == nil)
        #expect(SearchMarksView.path(for: ink).bounds.insetBy(dx: 0.01, dy: 0.01).contains(ink.frame.cgRect))

        view.canvas.zoomScale = view.canvas.maximumZoomScale
        view.canvas.contentOffset = CGPoint(x: -view.canvas.adjustedContentInset.left, y: -view.canvas.adjustedContentInset.top)
        let zoom = view.canvas.zoomScale
        let far = PageFrame(x: size.width - 90, y: size.height - 60, width: 80, height: 24)
        view.reveal(far, animated: false)
        #expect(view.revealedFrame == far)
        let offset = view.canvas.contentOffset
        #expect(far.cgRect.maxY * zoom - offset.y <= view.canvas.bounds.height - PageCanvasView.bottomSpace + 1)
        #expect(far.cgRect.maxX * zoom - offset.x <= view.canvas.bounds.width + 1)
        #expect(far.cgRect.minX * zoom - offset.x >= -1)
        view.reveal(far, animated: false)
        #expect(view.canvas.contentOffset == offset)
        let near = PageFrame(x: 10, y: 200, width: 80, height: 24)
        view.reveal(near, animated: false)
        #expect(near.cgRect.minY * zoom - view.canvas.contentOffset.y >= PageCanvasView.topBarSpace - 1)
        #expect(near.cgRect.minX * zoom - view.canvas.contentOffset.x >= -1)

        view.frame.size.width = 600
        view.layoutIfNeeded()
        #expect(view.revealedFrame == near)
        let refitted = view.revealOffset(for: near)
        #expect(abs(view.canvas.contentOffset.x - refitted.x) < 1 && abs(view.canvas.contentOffset.y - refitted.y) < 1)
        #expect(view.canvas.zoomScale < 1)

        view.showSearchMarks([], currentIndex: nil)
        #expect(view.marksView.isHidden)
        #expect(view.revealedFrame == nil)

        let unsized = PageCanvasView(frame: .zero)
        unsized.reveal(near, animated: false)
        #expect(unsized.revealedFrame == near)
        unsized.load(pageSize: size, paperStyle: .blank, background: nil, drawing: PKDrawing())
        #expect(unsized.revealedFrame == nil)
        window.isHidden = true
    }

    @Test("Ein kurzer Tipp auf die Seite wird gemeldet; ein Strich und ein langes Halten nicht")
    func taps() {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        let recorder = CanvasRecorder()
        view.delegate = recorder
        view.track(.began, at: CGPoint(x: 100, y: 100), time: 10)
        view.track(.ended, at: CGPoint(x: 102, y: 101), time: 10.1)
        #expect(recorder.taps == 1)

        view.track(.began, at: CGPoint(x: 100, y: 100), time: 20)
        view.track(.moved, at: CGPoint(x: 160, y: 100), time: 20.05)
        view.track(.ended, at: CGPoint(x: 101, y: 100), time: 20.1)
        #expect(recorder.taps == 1)

        view.track(.began, at: CGPoint(x: 100, y: 100), time: 30)
        view.track(.moved, at: CGPoint(x: 101, y: 100), time: 30.2)
        view.track(.ended, at: CGPoint(x: 100, y: 100), time: 31)
        #expect(recorder.taps == 1)

        view.track(.ended, at: CGPoint(x: 100, y: 100), time: 31.1)
        view.track(.moved, at: CGPoint(x: 100, y: 100), time: 31.2)
        #expect(recorder.taps == 1)
    }

    @Test("Vermittler: Fundstellen kommen auf die Fläche, Wechsel macht sichtbar, ein Tipp beendet die Markierung")
    func coordinator() async throws {
        let fixture = try EditorFixture()
        let pageID = fixture.note.pageIDs[0]
        var page = try fixture.store.loadPage(noteID: fixture.note.id, pageID: pageID)
        let field = PageElement.text(frame: PageFrame(x: 60, y: 300, width: 320, height: 80), text: "Die Zelle")
        page.elements = [field]
        try fixture.store.savePage(page, noteID: fixture.note.id)
        let layout = RecognizedLayout(drawing: nil, lines: [
            RecognizedLine(source: .handwriting, words: [RecognizedWord(text: "Zellen", frame: PageFrame(x: 50, y: 100, width: 90, height: 24))]),
        ])
        try fixture.store.saveRecognition(text: "Zellen", layout: layout, noteID: fixture.note.id, pageID: pageID)
        let model = searchModel(fixture, query: "zelle", pageID: pageID)
        await model.open()

        let toolbox = ToolboxStore(defaults: fixture.defaults)
        let proxy = CanvasProxy()
        let canvas = PageCanvas(model: model, toolbox: toolbox, proxy: proxy, isRulerOn: false, isReadOnly: false)
        let coordinator = canvas.makeCoordinator()
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        view.delegate = coordinator
        let window = Support.host(view)
        let shown = try #require(model.page)
        view.load(pageSize: shown.size.cgSize, paperStyle: shown.paper.style, background: nil, drawing: model.drawing)
        view.showElements(shown.elements, images: [:])

        coordinator.updateSearch(on: view)
        #expect(await SyncSupport.wait { model.search.marks.count == 2 })
        #expect(model.search.marks.first?.origin == .handwriting)
        #expect(model.search.marks.last?.origin == .element(field.id))
        coordinator.updateSearch(on: view)
        #expect(view.marksView.marks.count == 2)
        #expect(view.marksView.currentIndex == 0)
        #expect(view.revealedFrame == model.search.marks.first?.frame)

        model.search.next()
        coordinator.updateSearch(on: view)
        #expect(view.marksView.currentIndex == 1)
        #expect(view.revealedFrame == model.search.marks.last?.frame)
        let resolved = coordinator.resolvedSearch
        coordinator.updateSearch(on: view)
        #expect(coordinator.resolvedSearch == resolved)

        coordinator.pageCanvasDidTap(view)
        #expect(!model.search.isActive)
        coordinator.updateSearch(on: view)
        #expect(view.marksView.isHidden)
        #expect(view.revealedFrame == nil)
        await model.close()
        window.isHidden = true
    }

    @Test("Trefferleiste wird gezeichnet")
    func bar() async throws {
        let fixture = try EditorFixture()
        let model = searchModel(fixture, query: "zelle")
        await model.open()
        let search = model.search
        search.show([mark(10, 10), mark(80, 10)])
        Support.render(SearchMarkBar(model: model), size: CGSize(width: 400, height: 120))
        search.next()
        Support.render(SearchMarkBar(model: model), size: CGSize(width: 400, height: 120))
        #expect(search.currentIndex == 1)
        await model.close()
    }
}
