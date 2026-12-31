//
//  NotLoadedTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1)
//
//  Zweck: Tests zu SW-78 – „noch nicht geladen“ wird nie als „leer“
//  gelesen: Aufträge, Notizzettel, Texte der Suche in Notiz, Whiteboard und
//  Mindmap geben den Zustand weiter; gescheiterte Hintergrundarbeit steht
//  im Abgleichprotokoll; ein unterbrochenes Herauslösen lässt sich wegräumen.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern (ProviderDouble,
//  SyncLog), TestSupport, ProviderStorage.
//

import Foundation
import Testing
@testable import SchreibwerkKern
import SchreibwerkKernTestSupport

@Suite("Noch nicht geladen ist nie leer; Scheitern im Hintergrund steht im Protokoll (SW-78)")
struct NotLoadedTests {
    /// Erwartet, dass ein Zugriff mit „noch nicht geladen“ endet.
    ///
    /// - Parameters:
    ///   - comment: Erläuterung für den Fehlschlag.
    ///   - work: Zugriff.
    private func expectNotLoaded(_ comment: Comment? = nil, _ work: () throws -> Void) {
        do {
            try work()
            Issue.record("kein Fehler – erwartet war „noch nicht geladen“ \(comment?.rawValue ?? "")")
        } catch {
            #expect(StorageError.isNotLoaded(error), comment)
        }
    }

    /// Zwei Geräte mit vorbereiteter Ablage.
    ///
    /// - Returns: beide Geräte und die Ablage des Geräts hinter dem Anbieter.
    private func devices() throws -> (both: ProviderStorage, store: LibraryStore) {
        let both = ProviderStorage()
        let store = both.store()
        try store.prepare(now: T.at(0))
        try both.other.prepare(now: T.at(0))
        return (both, store)
    }

    /// Ablage eines Geräts mit eingeschaltetem Abgleichprotokoll.
    ///
    /// - Returns: Test-Ablage, Ablage mit Protokoll und das Protokoll.
    private func logged() throws -> (temp: TempStorage, store: LibraryStore, log: SyncLog) {
        let temp = TempStorage()
        let device = SyncDevice(id: "iPad-A", model: "iPad", system: "27.2", version: "0.6.1", build: "16")
        let log = SyncLog(root: temp.root, device: device, isEnabled: true)
        let store = LibraryStore(root: temp.root, files: FileAccess(log: log).rooted(at: temp.root))
        try store.prepare(now: T.at(0))
        return (temp, store, log)
    }

    /// Einträge „fehler“ des Protokolls.
    ///
    /// - Parameter log: Protokoll.
    /// - Returns: festgehaltene Fehler.
    private func failures(_ log: SyncLog) throws -> [SyncEvent] {
        log.flush()
        let names = try FileManager.default.contentsOfDirectory(atPath: log.deviceDirectory.path)
        return names.flatMap { SyncLog.read(log.deviceDirectory.appendingPathComponent($0)).events }.filter { $0.kind == "fehler" }
    }

    @Test("Aufträge, Zettel und Texte einer Notiz: Als Platzhalter sind sie „noch nicht geladen“, nie „keine“")
    func note() throws {
        let (both, store) = try devices()
        let note = try both.other.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        let page = note.pageIDs[0]
        both.sync()
        #expect(try store.loadAssignments(noteID: note.id, pageID: page).isEmpty, "eine Seite ohne Aufträge hat wirklich keine")
        #expect(try store.slipTexts(noteID: note.id, pageID: page).isEmpty && store.slipMarks(for: ["milch"], noteID: note.id, pageID: page).isEmpty)
        #expect(try store.searchTexts(of: note).map(\.text) == [""])
        #expect(try store.searchCounts(for: ["milch"], in: note).map(\.count) == [0])

        // Das andere Gerät legt einen Auftrag an; hier erscheint er zuerst als Platzhalter.
        let assignment = Assignment(kind: .delegation, y: 100, createdAt: T.at(2), note: "Milch holen", recipient: "Anna")
        try both.other.saveAssignment(assignment, noteID: note.id, pageID: page)
        both.sync(isPlaceholder: true)
        both.double.downloadDelay = 9
        expectNotLoaded("ein Auftrag als Platzhalter") { _ = try store.loadAssignments(noteID: note.id, pageID: page) }
        let partial = store.assignmentListing(of: note)
        #expect(partial.entries.isEmpty && !partial.isComplete, "die Liste sagt, dass sie nicht vollständig ist")
        expectNotLoaded("die Suche liest keinen halben Stand") { _ = try store.searchTexts(of: note) }
        expectNotLoaded { _ = try store.pagesContainAll(["milch"], in: note) }
        expectNotLoaded { _ = try store.searchCounts(for: ["milch"], in: note) }
        expectNotLoaded { _ = try store.searchCounts(for: ["milch"], in: note, requiresAll: false) }
        #expect(store.knownRecipients().isEmpty, "Vorschläge warten nicht: Was fehlt, kommt nach")
        both.double.downloadDelay = 0
        #expect(try store.loadAssignments(noteID: note.id, pageID: page) == [assignment])
        let listing = store.assignmentListing(of: note)
        #expect(listing.isComplete && listing.entries == [AssignmentEntry(assignment: assignment, pageID: page, pageNumber: 1)])
        #expect(try store.searchCounts(for: ["milch"], in: note).map(\.count) == [1])
        #expect(store.knownRecipients() == ["Anna"])

        // Lässt sich der Ordner der Aufträge nicht auffrischen, gilt dasselbe.
        both.double.refreshArrives = false
        expectNotLoaded("der Ordner lässt sich nicht auffrischen") { _ = try store.loadAssignments(noteID: note.id, pageID: page) }
        #expect(!store.assignmentListing(of: note).isComplete)
        both.double.refreshArrives = true

        // Ein Zettel mit erkanntem Text kommt als Platzhalter an.
        let slip = StickyNote(frame: PageFrame(x: 10, y: 10, width: 160, height: 160), color: .yellow, createdAt: T.at(3))
        let ink = Data("schrift".utf8)
        try both.other.saveSlip(slip, noteID: note.id, pageID: page)
        try both.other.saveSlipInk(ink, replacing: nil, merge: { $0 }, id: slip.id, noteID: note.id, pageID: page)
        let word = RecognizedWord(text: "Milch", frame: PageFrame(x: 10, y: 30, width: 50, height: 20))
        try both.other.saveRecognition(RecognitionOutcome(
            text: "Milch", layout: RecognizedLayout(drawing: ink, lines: [RecognizedLine(source: .handwriting, words: [word])])
        ), for: .slip(note: note.id, page: page, slip: slip.id))
        both.sync(isPlaceholder: true)
        both.double.downloadDelay = 9
        expectNotLoaded("Zettel als Platzhalter") { _ = try store.slipTexts(noteID: note.id, pageID: page) }
        expectNotLoaded { _ = try store.slipMarks(for: ["milch"], noteID: note.id, pageID: page) }
        expectNotLoaded { _ = try store.searchTexts(of: note) }
        both.double.downloadDelay = 0
        #expect(try store.slipTexts(noteID: note.id, pageID: page).map(\.text) == ["Milch"])
        #expect(try store.slipMarks(for: ["milch"], noteID: note.id, pageID: page).count == 1)
        #expect(try store.searchCounts(for: ["milch"], in: note).map(\.count) == [2], "Auftrag und Zettel")

        // Eine Datei, die da ist, sich aber nicht lesen lässt, bleibt wie bisher außen vor – das ändert Warten nicht.
        try Data("kaputt".utf8).write(to: store.paths.assignmentFile(assignment.id, note.id, page))
        try Data("kaputt".utf8).write(to: store.paths.pageItem(StoragePaths.pageFile, note.id, page))
        store.files.invalidate()
        #expect(try store.loadAssignments(noteID: note.id, pageID: page).isEmpty)
        #expect(try store.searchCounts(for: ["milch"], in: note, requiresAll: false).map(\.count) == [1], "die unlesbare Seite zählt nur mit dem Zettel")
    }

    @Test("Whiteboard und Mindmap: Texte von Kacheln, Textfeldern und Knoten als Platzhalter sind „noch nicht geladen“")
    func board() throws {
        let (both, store) = try devices()
        let map = try both.other.createBoard(kind: .mindmap, title: "Urlaub", coverColorHex: "#378ADD", now: T.at(1))
        both.sync()
        #expect(try store.boardSearchReadings(map.id).isEmpty && store.mindInkTexts(map.id).isEmpty)
        #expect(try !store.boardSearchTexts(map.id).contains("Strand") && !store.mindSearchTexts(map.id).contains("Strand"))
        #expect(try store.boardMarks(for: ["strand"], boardID: map.id).isEmpty && store.mindMatches(for: ["strand"], boardID: map.id).isEmpty)

        // Ein Knoten mit erkannter Handschrift kommt als Platzhalter an.
        let node = MindNode(parentID: map.id, text: "Meer", modifiedAt: T.at(2))
        try both.other.saveMindNode(node, boardID: map.id)
        try both.other.saveMindInk(Data([1]), nodeID: node.id, boardID: map.id)
        try both.other.saveMindInkText("Strand", nodeID: node.id, boardID: map.id)
        both.sync(isPlaceholder: true)
        both.double.downloadDelay = 9
        expectNotLoaded("Text eines Knotens als Platzhalter") { _ = try store.mindInkTexts(map.id) }
        expectNotLoaded { _ = try store.loadMindInkText(nodeID: node.id, boardID: map.id) }
        expectNotLoaded { _ = try store.mindSearchTexts(map.id) }
        expectNotLoaded { _ = try store.mindMatches(for: ["strand"], boardID: map.id) }
        expectNotLoaded { _ = try store.boardSearchTexts(map.id) }
        expectNotLoaded { _ = try store.boardSearchReadings(map.id) }
        expectNotLoaded { _ = try store.boardMarks(for: ["strand"], boardID: map.id) }
        both.double.downloadDelay = 0
        #expect(try store.mindInkTexts(map.id) == [node.id: "Strand"])
        #expect(try Set(store.mindSearchTexts(map.id)).isSuperset(of: ["Meer", "Strand"]))
        #expect(try store.mindMatches(for: ["strand"], boardID: map.id) == [node.id])

        // Der Text einer Kachel und ein Textfeld kommen als Platzhalter an.
        let tile = TileID(x: 0, y: 0)
        try both.other.saveTile(Data([1]), summary: TileSummary(bounds: PageFrame(x: 0, y: 0, width: 1, height: 1), strokeCount: 1), boardID: map.id, tile: tile)
        both.sync()
        try both.other.saveTileText("Gebirge", layout: nil, boardID: map.id, tile: tile)
        both.sync(isPlaceholder: true)
        both.double.downloadDelay = 9
        expectNotLoaded("Text einer Kachel als Platzhalter") { _ = try store.boardSearchTexts(map.id) }
        expectNotLoaded { _ = try store.boardSearchReadings(map.id) }
        expectNotLoaded { _ = try store.boardMarks(for: ["gebirge"], boardID: map.id) }
        both.double.downloadDelay = 0
        #expect(try Set(store.boardSearchTexts(map.id)).isSuperset(of: ["Gebirge", "Meer", "Strand"]))
        let element = BoardElement(element: .text(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), text: "Gebirge im Winter"), modifiedAt: T.at(4))
        try both.other.saveBoardElement(element, boardID: map.id)
        both.sync(isPlaceholder: true)
        both.double.downloadDelay = 9
        expectNotLoaded("Textfeld als Platzhalter") { _ = try store.boardSearchTexts(map.id) }
        expectNotLoaded { _ = try store.boardMarks(for: ["gebirge"], boardID: map.id) }
        both.double.downloadDelay = 0
        #expect(try store.boardMarks(for: ["winter"], boardID: map.id).map(\.origin) == [.element(element.id)])

        // Lässt sich nichts auffrischen, gilt dasselbe.
        both.double.refreshArrives = false
        expectNotLoaded("der Ordner lässt sich nicht auffrischen") { _ = try store.boardSearchTexts(map.id) }
        expectNotLoaded { _ = try store.mindInkTexts(map.id) }
        both.double.refreshArrives = true
    }

    @Test("Konfliktkopien: Eine Notiz, deren Seiten sich nicht abgleichen lassen, hält die übrigen nicht auf und steht im Protokoll")
    func reconcile() throws {
        let (_, store, log) = try logged()
        let broken = try store.createNote(kind: .notebook, title: "Kaputt", coverColorHex: "#378ADD", now: T.at(1))
        let good = try store.createNote(kind: .notebook, title: "Heil", coverColorHex: "#378ADD", now: T.at(1))
        // Eine Konfliktkopie der heilen Notiz wartet auf das Zusammenführen.
        var newer = good
        newer.title = "Heil, neuer"
        newer.modifiedAt = T.at(9)
        let copy = store.paths.note(good.id).appendingPathComponent("notiz (Konfliktkopie von iPad 2026-12-12).json")
        try StorageCoding.encode(newer).write(to: copy)
        try Data("kaputt".utf8).write(to: store.paths.noteFile(broken.id))
        store.files.invalidate()
        let resolver = ConflictResolver(store: store) { primary, _, _ in primary }
        let report = try resolver.resolveAll(now: T.at(10))
        #expect(report.resolved == 1, "die Kopie der heilen Notiz ist zusammengeführt")
        #expect(try store.loadNote(good.id).title == "Heil, neuer")
        let found = try failures(log)
        #expect(found.contains { $0.result == "Seiten nicht abgeglichen" && $0.path == "Notizen/\(broken.id.uuidString)" && $0.detail != nil })
        #expect(!found.contains { $0.path == "Notizen/\(good.id.uuidString)" })
    }

    @Test("Zurücknehmen scheitert: Gemeldet wird der eigentliche Fehler, das Liegengebliebene steht im Protokoll")
    func rollback() throws {
        let (_, store, log) = try logged()
        let notebook = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        let loose = try store.createNote(kind: .looseNote, title: "Zettel", coverColorHex: "#378ADD", now: T.at(1))
        struct Stop: Error {}

        // Anfügen: Nach der ersten kopierten Seite ist die Beschreibung des Notizbuchs nicht mehr lesbar.
        let file = store.paths.noteFile(notebook.id)
        let good = try Data(contentsOf: file)
        #expect(throws: Stop.self) {
            try store.appendNote(loose.id, to: notebook.id, isMove: true, now: T.at(2)) { stage in
                if case .pageCopied = stage {
                    try Data("kaputt".utf8).write(to: file)
                    throw Stop()
                }
            }
        }
        try good.write(to: file)
        #expect(try store.files.entryNames(in: store.paths.pages(notebook.id)).count == 2, "die Kopie liegt noch im Notizbuch")
        #expect(try store.loadNote(notebook.id).pageIDs == notebook.pageIDs, "in der Seitenfolge steht sie nicht")
        #expect(try failures(log).contains { $0.result == "Angefügte Seiten nicht wieder entfernt" && $0.path == "Notizen/\(notebook.id.uuidString)" })
        #expect(try store.loadNote(loose.id).isTrashed == false, "die lose Notiz ist unberührt")

        // Herauslösen: Der halbe Ordner der neuen Notiz lässt sich nicht entfernen.
        let newID = UUID()
        let notes = store.paths.notes
        #expect(throws: Stop.self) {
            try store.extractPage(notebook.pageIDs[0], from: notebook.id, title: "Seite 1", isMove: true, now: T.at(3), noteID: newID) { stage in
                if stage == .pageCopied {
                    try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: notes.path)
                    throw Stop()
                }
            }
        }
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: notes.path)
        #expect(try failures(log).contains { $0.result == "Unfertige Notiz nicht entfernt" && $0.path == "Notizen/\(newID.uuidString)" })
        #expect(FileManager.default.fileExists(atPath: store.paths.note(newID).path), "der halbe Ordner liegt noch da")
        #expect(try store.loadNote(notebook.id).pageIDs == notebook.pageIDs, "die Seite steht noch im Notizbuch")

        // Wer die Kennung vorgegeben hat, räumt ihn weg; eine fertige Notiz und ein fehlender Ordner bleiben, wie sie sind.
        store.files.invalidate()
        #expect(try store.removeUnfinishedNote(newID))
        #expect(!FileManager.default.fileExists(atPath: store.paths.note(newID).path))
        #expect(try !store.removeUnfinishedNote(newID) && !store.removeUnfinishedNote(notebook.id))
        #expect(try store.loadNote(notebook.id).pageIDs == notebook.pageIDs)
        let done = try store.extractPage(notebook.pageIDs[0], from: notebook.id, title: "Seite 1", isMove: false, now: T.at(4), noteID: newID)
        #expect(done.note.id == newID)
        #expect(try !store.removeUnfinishedNote(newID), "eine fertige Notiz wird nicht weggeräumt")
        #expect(try store.loadNote(newID).title == "Seite 1")
    }

    @Test("Protokoll: Ein Fehler steht mit Art, Ort und Grund da; ohne Protokoll geschieht nichts")
    func failureEntry() throws {
        let (_, store, log) = try logged()
        store.files.logFailure("Abgleich nicht gelesen", StorageError.unreadable("notiz.json"), at: store.paths.notes)
        let found = try failures(log)
        #expect(found.count == 1 && found[0].result == "Abgleich nicht gelesen" && found[0].path == "Notizen")
        #expect(found[0].detail?.contains("notiz.json") == true)
        let plain = TempStorage()
        plain.store.files.logFailure("ohne Protokoll", StorageError.unreadable("x"), at: plain.root)
        #expect(plain.store.files.log == nil)
    }
}
