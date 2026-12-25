//
//  StickyNoteTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.9, SW-60)
//
//  Zweck: Tests zu Notizzetteln: Farben, Maße und Rand, Ablage mit
//  unbekannten Feldern, Wechsel der Seite mit Abbruch, Kopieren, Erkennung
//  und Suche, Konfliktkopien und Vermerk entfernter Striche.
//
//  Abhängigkeiten: Testing, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

/// Tests zu Notizzetteln.
@Suite("Notizzettel")
struct StickyNoteTests {
    /// Notizbuch mit zwei Seiten, die zweite im Format A5.
    ///
    /// - Parameter store: Ablage.
    /// - Returns: Notiz.
    private func notebook(_ store: LibraryStore) throws -> NoteMetadata {
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(0))
        return try store.addPage(to: note.id, paper: PaperSettings(style: .blank, format: .a5Portrait), now: T.at(1)).note
    }

    /// Zettel mit festem Zeitpunkt.
    ///
    /// - Parameters:
    ///   - x: linke Kante.
    ///   - y: obere Kante.
    ///   - seconds: Zeitpunkt.
    /// - Returns: Zettel.
    private func slip(_ x: Double, _ y: Double, _ seconds: TimeInterval = 2) -> StickyNote {
        StickyNote(frame: PageFrame(x: x, y: y, width: 160, height: 160), color: .pink, createdAt: T.at(seconds))
    }

    @Test("Fünf Farben, der Streifen je etwas dunkler; Maße beim Einfügen, Verschieben und Ändern der Größe")
    func rules() {
        #expect(StickyColor.allCases.count == 5 && Set(StickyColor.allCases.map(\.paperHex) + StickyColor.allCases.map(\.stripHex)).count == 10)
        let page = PageSize(width: 595, height: 842)
        #expect(StickyRule.frame(at: CGPoint(x: 300, y: 400), on: page) == PageFrame(x: 220, y: 320, width: 160, height: 160))
        #expect(StickyRule.frame(at: .zero, on: page) == PageFrame(x: 0, y: 0, width: 160, height: 160))
        let frame = PageFrame(x: 100, y: 100, width: 160, height: 160)
        #expect(StickyRule.moved(frame, by: CGPoint(x: 1_000, y: -500), on: page) == PageFrame(x: 435, y: 0, width: 160, height: 160))
        #expect(StickyRule.resized(frame, by: CGPoint(x: -500, y: 40), on: page) == PageFrame(x: 100, y: 100, width: 60, height: 200))
        #expect(StickyRule.resized(frame, by: CGPoint(x: 5_000, y: 5_000), on: page) == PageFrame(x: 100, y: 100, width: 495, height: 742))
    }

    @Test("Ein Strich endet am Rand des Zettels: Er reicht bis zum ersten Punkt draußen")
    func edge() {
        let size = CGSize(width: 100, height: 100)
        let out = [CGPoint(x: 80, y: 50), CGPoint(x: 95, y: 50), CGPoint(x: 110, y: 50), CGPoint(x: 90, y: 50)]
        #expect(StickyRule.pointsInside(out, size: size) == 3, "was nach dem Verlassen zurückkommt, zählt nicht")
        #expect(StickyRule.pointsInside(Array(out.prefix(2)), size: size) == 2)
        #expect(StickyRule.pointsInside([CGPoint(x: -5, y: 0)], size: size) == 1 && StickyRule.pointsInside([], size: size) == 0)
    }

    @Test("Ablage: Reihenfolge, unbekannte Felder und Farben, Handschrift über bekanntem Stand, Entfernen")
    func storage() throws {
        let storage = TempStorage(), store = storage.store
        let note = try notebook(store), page = note.pageIDs[0]
        let first = slip(10, 10, 5), second = slip(50, 50, 3)
        try store.saveSlip(first, noteID: note.id, pageID: page)
        try store.saveSlip(second, noteID: note.id, pageID: page)
        #expect(try store.loadSlips(noteID: note.id, pageID: page) == [StoredSlip(note: second, ink: nil), StoredSlip(note: first, ink: nil)], "der neuere liegt oben")
        #expect(throws: StorageError.self) { try store.saveSlip(first, noteID: note.id, pageID: UUID()) }

        let url = store.paths.slip(first.id, ".json", note.id, page)
        var fields = try #require(try JSONSerialization.jsonObject(with: try Data(contentsOf: url)) as? [String: Any])
        fields["winkel"] = 3
        fields["color"] = "türkis"
        try JSONSerialization.data(withJSONObject: fields).write(to: url)
        var read = try #require(try store.loadSlipNotes(noteID: note.id, pageID: page).last)
        #expect(read.color == .yellow && read.colorName == "türkis")
        read.frame.x = 77
        try store.saveSlip(read, noteID: note.id, pageID: page)
        fields = try #require(try JSONSerialization.jsonObject(with: try Data(contentsOf: url)) as? [String: Any])
        #expect(fields["winkel"] as? Int == 3 && fields["color"] as? String == "türkis")

        #expect(try store.saveSlipInk(Data("a".utf8), replacing: nil, merge: { _ in nil }, id: first.id, noteID: note.id, pageID: page) == Data("a".utf8))
        // Ein anderes Gerät hat inzwischen geschrieben: Es wird zusammengeführt.
        let merged = try store.saveSlipInk(
            Data("b".utf8), replacing: Data("x".utf8), merge: { Data("b".utf8) + $0 }, id: first.id, noteID: note.id, pageID: page
        )
        #expect(merged == Data("ba".utf8))
        #expect(try store.saveSlipInk(nil, replacing: merged, merge: { $0 }, id: first.id, noteID: note.id, pageID: page) == nil)
        #expect(try store.loadSlipInk(first.id, noteID: note.id, pageID: page) == nil)
        try store.removeSlip(first.id, noteID: note.id, pageID: page)
        #expect(try store.loadSlipNotes(noteID: note.id, pageID: page) == [second])
        #expect(PreviewState.isSource("Zettel/\(first.id.uuidString).data") && PreviewState.isSource("Zettel/\(first.id.uuidString).json"))
        #expect(!PreviewState.isSource("Zettel/\(first.id.uuidString).txt") && !PreviewState.isSource("Zettel/x.json"))
    }

    @Test("Auf andere Seite: erst am Ziel, dann fort von der Quelle; nach einem Abbruch liegt er auf beiden; kleineres Format")
    func changingPage() throws {
        let storage = TempStorage(), store = storage.store
        let note = try notebook(store), source = note.pageIDs[0], target = note.pageIDs[1]
        let item = slip(430, 680)
        try store.saveSlip(item, noteID: note.id, pageID: source)
        try store.saveSlipInk(Data("schrift".utf8), replacing: nil, merge: { $0 }, id: item.id, noteID: note.id, pageID: source)
        let stored = try #require(try store.loadSlips(noteID: note.id, pageID: source).first)
        struct Stop: Error {}
        #expect(throws: Stop.self) { try store.moveSlip(stored, noteID: note.id, from: source, to: target, now: T.at(9)) { throw Stop() } }
        #expect(try store.loadSlips(noteID: note.id, pageID: source) == [stored] && store.loadSlips(noteID: note.id, pageID: target).count == 1)
        let moved = try store.moveSlip(stored, noteID: note.id, from: source, to: target, now: T.at(9))
        #expect(try store.loadSlips(noteID: note.id, pageID: source).isEmpty)
        #expect(try store.loadSlips(noteID: note.id, pageID: target) == [StoredSlip(note: moved, ink: stored.ink)])
        let size = PaperFormat.a5Portrait.size
        #expect(moved.frame.x + 160 <= size.width && moved.frame.y + 160 <= size.height && moved.frame.width == 160 && moved.id == item.id)
        #expect(throws: StorageError.self) { try store.moveSlip(stored, noteID: note.id, from: target, to: UUID(), now: T.at(9)) }
        #expect(try store.loadSlips(noteID: note.id, pageID: target).count == 1, "ohne Zielseite bleibt der Zettel, wo er ist")
    }

    @Test("Kopieren einer Seite: Zettel mit Handschrift und Text unter neuer Kennung, ohne Konfliktkopien")
    func copying() throws {
        let storage = TempStorage(), store = storage.store
        let note = try notebook(store), page = note.pageIDs[0], item = slip(10, 10)
        try store.saveSlip(item, noteID: note.id, pageID: page)
        try store.saveSlipInk(Data("schrift".utf8), replacing: nil, merge: { $0 }, id: item.id, noteID: note.id, pageID: page)
        try store.saveRecognition(RecognitionOutcome(text: "Milch", layout: nil), for: .slip(note: note.id, page: page, slip: item.id))
        try store.files.write(Data("kopie".utf8), to: store.paths.slips(note.id, page).appendingPathComponent(item.id.uuidString + " 2.data"))
        let copy = try store.duplicatePage(noteID: note.id, pageID: page, now: T.at(5)).page
        let extracted = try store.extractPage(page, from: note.id, title: "Zettel", isMove: false, now: T.at(6)).note
        for (id, pageID) in [(note.id, copy.id), (extracted.id, extracted.pageIDs[0])] {
            let found = try store.loadSlips(noteID: id, pageID: pageID)
            #expect(found.count == 1 && found[0].ink == Data("schrift".utf8) && found[0].note.id != item.id && found[0].note.frame == item.frame)
            #expect(try store.slipTexts(noteID: id, pageID: pageID).map(\.text) == ["Milch"])
            #expect(try store.files.entryNames(in: store.paths.slips(id, pageID)).count == 3)
        }
    }

    @Test("Erkennung und Suche: Text, Lesarten und Fundstellen in Seitenkoordinaten; Verdecktes zählt nicht")
    func searching() throws {
        let storage = TempStorage(), store = storage.store
        let note = try notebook(store), page = note.pageIDs[0], item = slip(100, 200)
        let unit = RecognitionUnit.slip(note: note.id, page: page, slip: item.id), ink = Data("schrift".utf8)
        try store.saveSlip(item, noteID: note.id, pageID: page)
        #expect(try store.slipsNeedingText(of: note).isEmpty, "ohne Handschrift gibt es nichts zu erkennen")
        try store.saveSlipInk(ink, replacing: nil, merge: { $0 }, id: item.id, noteID: note.id, pageID: page)
        #expect(try store.slipsNeedingText(of: note) == [unit])
        let words = [
            RecognizedWord(text: "Milch", frame: PageFrame(x: 10, y: 30, width: 50, height: 20)),
            RecognizedWord(text: "Milchreis", frame: PageFrame(x: 10, y: 300, width: 50, height: 20)),
        ]
        let engine = RecognitionEngine.strokes(version: 9)
        try store.saveRecognition(RecognitionOutcome(
            text: "Milch\nMilchreis", layout: RecognizedLayout(drawing: ink, lines: [RecognizedLine(source: .handwriting, words: words)]),
            readings: RecognizedReadings(engine: engine, drawing: ink, text: "Milch\nMilchreis", readings: [
                RecognizedReading(word: "Milch", others: ["Mulch"], frame: words[0].frame),
            ])
        ), for: unit)
        #expect(try store.slipsNeedingText(of: note).isEmpty && store.unitsToReread(of: note, with: engine).isEmpty)
        #expect(try store.unitsToReread(of: note, with: .strokes(version: 10)) == [unit])
        #expect(try NoteSearch.hit(for: ["milch"], in: note, pages: store.searchTexts(of: note))?.pageNumber == 1)
        #expect(try NoteSearch.hit(for: ["mulch"], in: note, pages: store.searchTexts(of: note))?.snippet.contains("Milch") == true)
        let marks = try store.slipMarks(for: ["milch"], noteID: note.id, pageID: page)
        #expect(marks.map(\.frame) == [PageFrame(x: 110, y: 230, width: 50, height: 20)], "das zweite Wort liegt unter dem Rand")
        #expect(try store.searchCounts(for: ["milch"], in: note).map(\.count) == [1, 0])
        // Neue Handschrift: Text und Lage gelten nicht mehr.
        try store.saveSlipInk(Data("neu".utf8), replacing: ink, merge: { $0 }, id: item.id, noteID: note.id, pageID: page)
        #expect(try store.slipTexts(noteID: note.id, pageID: page).isEmpty && store.slipMarks(for: ["milch"], noteID: note.id, pageID: page).isEmpty)
    }

    @Test("Konfliktkopien: jüngere Beschreibung, Handschrift strichweise, hier Entferntes kommt nicht zurück")
    func conflicts() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let ledger = RemovalLedger(directory: directory)
        let storage = TempStorage()
        let store = LibraryStore(root: storage.root, removalLedger: ledger)
        let note = try notebook(store), page = note.pageIDs[0], item = slip(10, 10)
        try store.saveSlip(item, noteID: note.id, pageID: page)
        try store.saveSlipInk(Data("a".utf8), replacing: nil, merge: { $0 }, id: item.id, noteID: note.id, pageID: page)
        try store.saveRecognition(RecognitionOutcome(text: "alt", layout: nil), for: .slip(note: note.id, page: page, slip: item.id))
        ledger.note(before: ["strich"], after: [], document: note.id, unit: RemovalLedger.unit(slip: item.id))
        var newer = item
        newer.color = .blue
        newer.modifiedAt = T.at(9)
        let folder = store.paths.slips(note.id, page)
        try store.files.write(try StorageCoding.encode(newer), to: folder.appendingPathComponent(item.id.uuidString + " 2.json"))
        try store.files.write(Data("b".utf8), to: folder.appendingPathComponent(item.id.uuidString + " 2.data"))
        try store.files.write(Data("c".utf8), to: folder.appendingPathComponent(item.id.uuidString + " 2.txt"))
        let resolver = ConflictResolver(store: store, mergeKnowingRemovals: { $0 + $1 + Data($2.joined().utf8) })
        #expect(try resolver.resolveAll(now: T.at(10)).resolved == 3)
        #expect(try store.loadSlips(noteID: note.id, pageID: page) == [StoredSlip(note: newer, ink: Data("abstrich".utf8))])
        #expect(try store.files.entryNames(in: folder).count == 2, "der alte Text ist verworfen")
    }
}
