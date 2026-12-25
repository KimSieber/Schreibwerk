//
//  StrokeRecognitionTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.6, SW-41)
//
//  Zweck: Tests zur Erkennung aus den Strichen: Wahl der Erkennung,
//  Vergleich mit der Erkennung aus dem Bild auf denselben Strichen (Schrift
//  der Vorführinhalte), Vermerk und Lesarten in der Ablage, Nachlesen des
//  Bestands. Die Schrift ist erzeugt: Der Vergleich belegt den Weg, nicht
//  die Güte bei echter Handschrift.
//
//  Abhängigkeiten: Testing, PencilKit, SchreibwerkKern, Schreibwerk.
//

import PencilKit
import SchreibwerkKern
import Testing
@testable import Schreibwerk

/// Tests zur Erkennung aus den Strichen.
@Suite("Handschrift aus den Strichen lesen", .serialized)
struct StrokeRecognitionTests {
    /// Geschriebene Zeilen, je Eintrag ein Blatt.
    private static let sheets = [
        ["Einkauf", "Brot und Käse", "Tomaten", "Kaffee", "Blumenerde", "Mo: Optik", "Mi: Aufgaben 1 bis 8"],
        ["Fr: Wiederholung", "Karte und Kompass", "Regenjacke", "Trinkflasche", "Bretter zuschneiden lassen", "Folie innen antackern", "Im Januar umsetzen"],
        ["Laub untermischen", "Erde und Kies liefern", "Setzlinge abholen", "Über die Brücke", "Größe messen", "Potting soil", "Turn it in January"],
    ]

    /// Schreibt Zeilen mit der Schrift der Vorführinhalte.
    ///
    /// - Parameters:
    ///   - lines: Zeilen.
    ///   - seed: Beginn der Zufallsfolge.
    /// - Returns: Zeichnung.
    private func written(_ lines: [String], seed: UInt64 = 3) -> PKDrawing {
        var hand = DemoHand(seed: seed, start: Date(timeIntervalSince1970: 1_780_000_000))
        var pen = ToolboxState.standard().selectedPen
        pen.width = 0.3
        for (row, line) in lines.enumerated() {
            hand.write(line, at: CGPoint(x: 54, y: 90 + CGFloat(row) * 58), height: 24, pen: pen)
        }
        return hand.drawing
    }

    /// `true`, wenn das System aus den Strichen liest.
    private var readsStrokes: Bool {
        StrokeReader.systemEngine != .image
    }

    @Test("Gewählt wird die Strich-Erkennung nur, wenn sie Deutsch kennt")
    func choice() {
        #expect(StrokeReader.engine(languages: ["de", "en"], version: 9) == .strokes(version: 9))
        #expect(StrokeReader.engine(languages: ["en", "fr"], version: 9) == .image)
        if #available(iOS 27.0, *) {
            print("VERGLEICH Sprachen: \(PKStrokeRecognizer.supportedLanguages.map(\.minimalIdentifier).sorted()), Version \(PKStrokeRecognizer.recognitionVersion)")
        }
    }

    @Test("Vergleich auf denselben Strichen: Die Strich-Erkennung liest nicht weniger Wörter richtig als die aus dem Bild", .enabled(if: StrokeReader.systemEngine != .image, "braucht die Erkennung aus den Strichen"))
    func comparison() async throws {
        let page = PageMetadata(paper: .standard, createdAt: Date(), modifiedAt: Date())
        var right = (strokes: 0, image: 0, readings: 0), total = 0
        for (index, lines) in Self.sheets.enumerated() {
            let drawing = written(lines, seed: UInt64(index + 3)).dataRepresentation()
            let words = lines.joined(separator: " ").split(separator: " ").map(String.init)
            let new = try #require(await SearchIndexer.recognition(of: page, drawing: drawing, pdf: nil))
            let old = try #require(await StrokeReader.$engine.withValue(.image) { await SearchIndexer.recognition(of: page, drawing: drawing, pdf: nil) })
            #expect(old.readings == nil && new.readings?.engine == StrokeReader.systemEngine)
            /// Zählt die richtig gelesenen Wörter eines Texts.
            ///
            /// - Parameter text: Text.
            /// - Returns: Zahl der Wörter, die genau so darin stehen.
            func count(_ text: String) -> Int {
                var left = text.split(whereSeparator: \.isWhitespace).map(String.init)
                return words.filter { word in
                    left.firstIndex(of: word).map { left.remove(at: $0) } != nil
                }.count
            }
            let others = new.readings?.readings.flatMap(\.others).joined(separator: " ") ?? ""
            total += words.count
            right.strokes += count(new.text)
            right.image += count(old.text)
            right.readings += count(new.text + " " + others)
            print("VERGLEICH geschrieben: \(lines.joined(separator: " | "))")
            print("VERGLEICH aus Strichen: \(new.text.replacingOccurrences(of: "\n", with: " | "))")
            print("VERGLEICH aus dem Bild: \(old.text.replacingOccurrences(of: "\n", with: " | "))")
            #expect(new.layout.lines.flatMap(\.words).count >= new.text.split(whereSeparator: \.isWhitespace).count - 1, "fast jedes Wort hat eine Lage")
        }
        print("VERGLEICH richtige Wörter von \(total): aus Strichen \(right.strokes), mit Lesarten \(right.readings), aus dem Bild \(right.image)")
        #expect(right.strokes >= right.image)
    }

    @Test("Seite: Text, Lage und Lesarten liegen in der Ablage; ein Gerät mit der alten Erkennung überschreibt sie nicht", .enabled(if: StrokeReader.systemEngine != .image, "braucht die Erkennung aus den Strichen"))
    func page() async throws {
        let fixture = try EditorFixture()
        let id = fixture.note.id, page = fixture.note.pageIDs[0], unit = RecognitionUnit.page(note: id, page: page)
        let service = fixture.model.service
        try fixture.store.saveDrawing(written(["Einkauf", "Tomaten"]).dataRepresentation(), noteID: id, pageID: page)
        #expect(await SearchIndexer.indexPage(page, noteID: id, service: service))
        #expect(try fixture.store.loadRecognizedText(noteID: id, pageID: page)?.contains("Tomaten") == true)
        #expect(try fixture.store.recognitionEngine(of: unit) == StrokeReader.systemEngine)
        let layout = try #require(fixture.store.loadRecognizedLayout(noteID: id, pageID: page))
        let mark = try #require(NoteSearch.marks(for: ["tomaten"], in: layout).first)
        #expect(mark.frame.y > 100 && mark.frame.y < 160 && mark.frame.x < 70)
        let isWritten = await StrokeReader.$engine.withValue(.image) { await SearchIndexer.indexPage(page, noteID: id, service: service) }
        #expect(!isWritten)
        #expect(try fixture.store.recognitionEngine(of: unit) == StrokeReader.systemEngine)
    }

    @Test("Ein besseres abgelegtes Ergebnis bleibt stehen – auch auf einem Gerät ohne Erkennung aus den Strichen; neue Handschrift wird wieder gelesen")
    func keepsBetterResult() async throws {
        let fixture = try EditorFixture()
        let id = fixture.note.id, page = fixture.note.pageIDs[0], unit = RecognitionUnit.page(note: id, page: page)
        let service = fixture.model.service
        let drawing = written(["Einkauf"]).dataRepresentation()
        try fixture.store.saveDrawing(drawing, noteID: id, pageID: page)
        // Ein anderes Gerät hat mit einer besseren Erkennung gelesen, als es sie hier gibt (die Version nennt kein System).
        let better = RecognitionEngine.strokes(version: 999)
        let stored = RecognitionOutcome(
            text: "Einkauf", layout: nil, readings: RecognizedReadings(engine: better, drawing: drawing, text: "Einkauf", readings: [])
        )
        #expect(try fixture.store.saveRecognition(stored, for: unit))
        #expect(better.outranks(StrokeReader.systemEngine) && better.outranks(.image))

        let fromImage = await StrokeReader.$engine.withValue(.image) { await SearchIndexer.indexPage(page, noteID: id, service: service) }
        #expect(!fromImage, "die Erkennung aus dem Bild überschreibt nicht")
        let fromSystem = await SearchIndexer.indexPage(page, noteID: id, service: service)
        #expect(!fromSystem, "die Erkennung dieses Geräts überschreibt nicht")
        #expect(try fixture.store.recognitionEngine(of: unit) == better)
        #expect(try fixture.store.loadRecognizedText(noteID: id, pageID: page) == "Einkauf")

        // Neue Handschrift: Das abgelegte Ergebnis gehört nicht mehr dazu, jede Erkennung darf schreiben.
        try fixture.store.saveDrawing(written(["Tomaten"]).dataRepresentation(), noteID: id, pageID: page)
        #expect(try fixture.store.recognitionEngine(of: unit) == .image)
        let again = await StrokeReader.$engine.withValue(.image) { await SearchIndexer.indexPage(page, noteID: id, service: service) }
        #expect(again)
        #expect(try fixture.store.recognitionEngine(of: unit) == .image)
        await fixture.model.close()
    }

    @Test("Zeichnung ohne Schrift: Der Vermerk steht trotzdem da, sonst würde sie immer wieder gelesen")
    func sketch() async throws {
        let drawing = EditorFixture.sketch.dataRepresentation()
        let result = try #require(await SearchIndexer.tileRecognition(drawing: drawing))
        #expect((result.readings != nil) == readsStrokes)
        let empty = try #require(await SearchIndexer.tileRecognition(drawing: PKDrawing().dataRepresentation()))
        #expect((empty.readings != nil) == readsStrokes)
        #expect(await SearchIndexer.tileRecognition(drawing: Data([1])) == nil, "nicht lesbare Daten bekommen keinen Vermerk")
    }

    @Test("Bestand: Seiten, Kacheln und Knoten werden nachgelesen, wenige je Durchgang – im Stromsparmodus nichts", .enabled(if: StrokeReader.systemEngine != .image, "braucht die Erkennung aus den Strichen"))
    func stock() async throws {
        let root = Support.emptyDirectory(), defaults = Support.defaults()
        let store = LibraryStore(root: root), time = Date(timeIntervalSince1970: 1_790_000_000)
        try store.prepare(now: time)
        var note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: time)
        for _ in 0..<LibraryModel.rereadLimit {
            note = try store.addPage(to: note.id, now: time).note
        }
        let drawing = written(["Tomaten"]).dataRepresentation()
        for page in note.pageIDs {
            try store.saveDrawing(drawing, noteID: note.id, pageID: page)
            try store.saveRecognition(text: "alt", layout: RecognizedLayout(drawing: drawing, lines: []), noteID: note.id, pageID: page)
        }
        let map = try store.createNote(kind: .mindmap, title: "Plan", coverColorHex: "#378ADD", now: time)
        let node = UUID(), tile = TileID(x: 0, y: 0)
        try store.saveMindNode(MindNode(id: node, parentID: map.id, text: "", modifiedAt: time), boardID: map.id)
        try store.saveMindInk(drawing, nodeID: node, boardID: map.id)
        try store.saveMindInkText("alt", nodeID: node, boardID: map.id)
        try store.saveTile(drawing, summary: TileSummary(bounds: PageFrame(x: 0, y: 0, width: 90, height: 90), strokeCount: 7), boardID: map.id, tile: tile)
        try store.saveTileText("alt", layout: nil, boardID: map.id, tile: tile)
        let engine = StrokeReader.engine
        /// Zahl der Einheiten, die noch von der alten Erkennung stammen.
        ///
        /// - Returns: Zahl.
        func left() throws -> Int {
            try store.unitsToReread(of: note, with: engine).count + store.unitsToReread(of: map, with: engine).count
        }
        #expect(try left() == LibraryModel.rereadLimit + 3)

        let model = LibraryModel(service: LibraryService(store: store), defaults: defaults)
        model.rereadPause = .milliseconds(10)
        let power = PowerState.shared.isLowPower
        defer { PowerState.shared.isLowPower = power }
        PowerState.shared.isLowPower = { true }
        await model.reload()
        await model.waitForReread()
        #expect(try left() == LibraryModel.rereadLimit + 3, "im Stromsparmodus wird nichts nachgelesen")
        #expect(await SearchIndexer.reread(note, limit: 3, service: model.service) == (0, true))

        PowerState.shared.isLowPower = { false }
        #expect(await SearchIndexer.reread(note, limit: 1, service: model.service) == (1, true))
        model.startIndexing()
        await model.waitForReread()
        #expect(try left() == 0)
        #expect(try store.loadRecognizedText(noteID: note.id, pageID: note.pageIDs[0]) == "Tomaten")
        #expect(try store.loadMindInkText(nodeID: node, boardID: map.id) == "Tomaten")
        #expect(try store.loadTileText(boardID: map.id, tile: tile) == "Tomaten")
        #expect((defaults.dictionary(forKey: LibraryModel.rereadKey) ?? [:]).count == 2, "beide Dokumente sind durchgesehen")
        #expect(await SearchIndexer.indexTile(TileID(x: 5, y: 5), boardID: map.id, service: model.service) == false)
        #expect(await SearchIndexer.indexNode(UUID(), boardID: map.id, service: model.service) == false)
        try await Support.remove(root)
    }
}
