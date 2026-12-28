//
//  DemoContentTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 21.12.2026 (SW-10)
//  Geändert: 28.12.2026 (v0.6.2: Form mit Füllung, Notizzettel, PDF-Dokument)
//
//  Zweck: Tests zu den Vorführinhalten der Bildschirmfotos: Startargument,
//  Schreibschrift, Bilder, das selbst gezeichnete PDF-Dokument und die
//  vollständige Ablage in beiden Sprachen samt echter Texterkennung.
//
//  Abhängigkeiten: Testing, PDFKit, PencilKit, UIKit, SchreibwerkKern,
//  Schreibwerk; Hilfen aus TestSupport.
//

import PDFKit
import PencilKit
@testable import Schreibwerk
import SchreibwerkKern
import Testing
import UIKit

@Suite("Vorführinhalte", .serialized)
@MainActor
struct DemoContentTests {
    /// Füllt eine leere Ablage mit Vorführinhalten.
    ///
    /// - Parameters:
    ///   - isGerman: Sprache der Inhalte.
    ///   - isPhone: Anordnung für das iPhone.
    /// - Returns: Ablage, Einstellungen und Wurzelordner.
    /// - Throws: Fehler des Dateisystems.
    private func filled(isGerman: Bool, isPhone: Bool) async throws -> (store: LibraryStore, defaults: UserDefaults, root: URL) {
        let root = Support.emptyDirectory(), defaults = Support.defaults()
        let store = LibraryStore(root: root)
        try await DemoContent(service: LibraryService(store: store), defaults: defaults, isGerman: isGerman, phoneWidth: isPhone ? 402 : nil, now: Date()).fill()
        return (store, defaults, root)
    }

    @Test("Nur „-UITestStorage demo“ verlangt Vorführinhalte")
    func arguments() {
        #expect(DemoContent.isRequested(["-UITestStorage", "demo"]))
        #expect(!DemoContent.isRequested(["-UITestStorage", "fresh"]))
        #expect(!DemoContent.isRequested(["-UITestStorage"]))
        #expect(!DemoContent.isRequested(["demo"]))
    }

    @Test("Die Schreibschrift kennt Umlaute, ß und ×; dieselbe Eingabe ergibt dieselben Striche")
    func handwriting() {
        #expect("ÄÖÜäöüß×0123456789".allSatisfy { DemoHand.glyphs[$0]?.strokes.isEmpty == false })
        #expect(DemoHand.width(of: "Garten", height: 20) == 2 * DemoHand.width(of: "Garten", height: 10))
        #expect(DemoHand.width(of: "☃", height: 20) == 0)
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let drawings = (0 ..< 2).map { _ in
            var hand = DemoHand(seed: 1, start: start)
            hand.write("Gießen", at: CGPoint(x: 20, y: 60), height: 24, pen: DemoContent.Pens.title)
            hand.symbol("sonne", in: CGRect(x: 0, y: 100, width: 80, height: 80), pen: DemoContent.Pens.amber)
            hand.symbol("gibt es nicht", in: CGRect(x: 0, y: 0, width: 80, height: 80), pen: DemoContent.Pens.amber)
            hand.rectangle(CGRect(x: 100, y: 100, width: 60, height: 40), pen: DemoContent.Pens.marker)
            return hand.drawing
        }
        #expect(drawings[0].strokes.count > 10)
        #expect(drawings[0].bounds == drawings[1].bounds)
        #expect(drawings[0].strokes.map { $0.path.count } == drawings[1].strokes.map { $0.path.count })
    }

    @Test("Die Bilder haben die erwartete Größe")
    func pictures() throws {
        #expect(try #require(UIImage(data: DemoPicture.mountains())).size == CGSize(width: 960, height: 640))
        #expect(try #require(UIImage(data: DemoPicture.herbs())).size == CGSize(width: 720, height: 720))
    }

    @Test("Das PDF-Dokument zeichnet die App selbst: sechs Seiten A4 mit Textebene, in beiden Sprachen")
    func booklet() throws {
        for isGerman in [true, false] {
            let document = try #require(PDFDocument(data: DemoBooklet.data(isGerman: isGerman)))
            let herbs = DemoBooklet.herbs(isGerman: isGerman)
            #expect(document.pageCount == herbs.count + 1)
            #expect(document.page(at: 0)?.bounds(for: .mediaBox).size == DemoBooklet.pageSize)
            #expect(document.page(at: 0)?.string?.contains(DemoBooklet.title(isGerman: isGerman)) == true)
            for (index, herb) in herbs.enumerated() {
                let text = document.page(at: index + 1)?.string ?? ""
                #expect(text.contains(herb.name) && text.contains("\(index + 2) / 6"), "Seite \(index + 2): \(text)")
            }
            #expect(isGerman == (document.string ?? "").contains { "äöüßÄÖÜ".contains($0) }, "nur die deutsche Fassung hat Umlaute")
        }
    }

    @Test("Deutsche Inhalte: Bibliothek, Aufträge, Flächen; die Texterkennung findet die Suchwörter")
    func german() async throws {
        let (store, defaults, root) = try await filled(isGerman: true, isPhone: false)
        let contents = try store.loadLibrary()
        #expect(contents.notes.filter { $0.kind == .notebook }.count == 8)
        #expect(contents.notes.filter { $0.kind == .looseNote }.count == 3)
        #expect(contents.folders.count == 3 && contents.unreadable.isEmpty && contents.pending.isEmpty)

        let garden = try #require(contents.notes.first { $0.title == "Garten" })
        let entries = store.assignmentListing(of: garden).entries
        #expect(entries.count == 6 && entries.filter(\.assignment.isDone).count == 2)
        #expect(entries.filter { $0.assignment.kind == .delegation }.map(\.assignment.recipient).sorted() == ["Gärtnerei", "Schreinerei"])
        #expect(try SearchWalk.total(store.searchCounts(for: NoteSearch.terms("Regenfass"), in: garden)) == 2)
        #expect(defaults.string(forKey: PageMemory.key(for: garden.id))?.hasPrefix(garden.pageIDs[2].uuidString) == true)
        let bed = try store.loadPage(noteID: garden.id, pageID: garden.pageIDs[2])
        #expect(bed.elements.filter { $0.kind == .shape }.map(\.shape?.fillHex) == [DemoContent.Pens.mint.colorHex], "hinter dem Beet liegt eine Form mit Füllung")
        let slips = try store.loadSlips(noteID: garden.id, pageID: garden.pageIDs[2])
        #expect(slips.count == 1 && slips.first?.ink != nil, "auf der Seite klebt ein Notizzettel mit Handschrift")
        let memo = try store.slipTexts(noteID: garden.id, pageID: garden.pageIDs[2]).map(\.text).joined(separator: " ")
        #expect(memo.contains("Samstag"), "Die Texterkennung liest den Zettel: \(memo)")

        let guide = try #require(contents.notes.first { $0.kind == .pdf })
        #expect(guide.title == "Kräuterfibel" && guide.folderID == garden.folderID)
        #expect(try store.loadPDFPreview(guide.id) != nil)
        let stored = try #require(PDFDocument(url: store.paths.documentItem(StoragePaths.pdfFile, guide.id)))
        #expect(stored.pageCount == 6 && stored.page(at: 1)?.string?.contains("Thymian") == true)

        let trips = try #require(contents.notes.first { $0.title == "Reisen" })
        #expect(try store.loadCoverImage(noteID: trips.id) != nil)
        let board = try #require(contents.notes.first { $0.kind == .whiteboard })
        #expect(try store.boardSearchTexts(board.id).joined().contains("Regal"))
        let pieces = try store.loadBoardElements(board.id)
        #expect(pieces.map(\.element.kind).sorted { $0.rawValue < $1.rawValue } == [.shape, .text], "Textfeld und Form mit Füllung: \(pieces.map(\.element.kind))")
        #expect(try store.loadBoardPreview(board.id) != nil)
        let map = try #require(contents.notes.first { $0.kind == .mindmap })
        #expect(try store.loadMindNodes(map.id).count == 16)
        #expect(try store.mindImageIDs(map.id).count == 1 && store.mindInkTexts(map.id).values.first == "5 Etappen")
        #expect(try store.loadPractice().count == 6)
        try await Support.remove(root)
    }

    @Test("Englische Inhalte für das iPhone: keine deutschen Texte, Äste untereinander, kleine Übersicht aus")
    func english() async throws {
        let (store, defaults, root) = try await filled(isGerman: false, isPhone: true)
        let contents = try store.loadLibrary()
        let garden = try #require(contents.notes.first { $0.title == "Garden" })
        #expect(try SearchWalk.total(store.searchCounts(for: NoteSearch.terms("barrel"), in: garden)) == 2)
        let map = try #require(contents.notes.first { $0.kind == .mindmap })
        let nodes = try store.loadMindNodes(map.id)
        #expect(nodes.filter { $0.position != nil }.count == 5)
        let slips = try store.slipTexts(noteID: garden.id, pageID: garden.pageIDs[2]).map(\.text)
        #expect(slips.joined(separator: " ").localizedCaseInsensitiveContains("Saturday"), "Die Texterkennung liest den Zettel: \(slips)")
        #expect(contents.notes.first { $0.kind == .pdf }?.title == "Herb guide")
        let texts = contents.notes.map(\.title) + contents.folders.map(\.name) + nodes.map(\.text)
            + store.assignmentListing(of: garden).entries.map(\.assignment.searchText)
        #expect(!texts.joined().contains { "äöüßÄÖÜ".contains($0) })
        #expect(defaults.object(forKey: BoardEditorView.minimapKey) as? Bool == false)
        try await Support.remove(root)
    }

    @Test("Ohne das Startargument bleibt die Ablage leer; ein Fehler beim Füllen wird gemeldet")
    func request() async throws {
        let root = Support.emptyDirectory()
        let service = LibraryService(store: LibraryStore(root: root))
        #expect(await DemoContent.fillIfRequested(["-UITestStorage", "fresh"], service: service, defaults: Support.defaults()) == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
        try Data().write(to: root.appendingPathComponent("Ordner"))
        #expect(await DemoContent.fillIfRequested(["-UITestStorage", "demo"], service: service, defaults: Support.defaults()) != nil)
        try await Support.remove(root)
    }
}
