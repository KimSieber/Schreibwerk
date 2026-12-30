//
//  BoardCompatTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 15.12.2026 (v0.2.5: Mindmap in der Ablage der Gegenprobe)
//  Geändert: 15.12.2026 (v0.2.6: Übungsstand des Bereichs „Zeichnen lernen“ in der Ablage der Gegenprobe)
//  Geändert: 17.12.2026 (v0.3.2: Abgleichprotokoll und Proben in der Ablage der Gegenprobe; Gegenprobe auch mit der Marke v0.3)
//  Geändert: 18.12.2026 (v0.3.5: Einbandbild und Bild eines Knotens in der Ablage der Gegenprobe)
//
//  Zweck: Beleg, wie eine ältere Version eine Ablage mit den Dokumentarten
//  von 0.3 und den zusätzlichen Dateien von 0.4 (`Protokoll/`) behandelt (Auftrag 0.3, Abschnitt 1, Dateiformat). Die Tests
//  sind die beiden Enden der Gegenprobe:
//  1. `writeStorage` legt eine Ablage mit Notizbuch, Ordner, Whiteboard und
//     Mindmap an (samt je einer Konfliktkopie in den Flächen).
//  2. Der Kern der Marke `v0.2` arbeitet mit dieser Ablage
//     (`Werkzeuge/Pruefung/Altversion/AltablageTests.swift`).
//  3. `readStorageAfterwards` liest sie mit dem aktuellen Kern wieder.
//  Den Ablauf steuert `Werkzeuge/Pruefung/altversion_pruefen.sh` über die
//  Umgebungsvariable `SCHREIBWERK_ALTABLAGE`. Ohne die Variable laufen
//  beide Schritte hintereinander in einem temporären Ordner – dann ohne
//  die alte Version dazwischen.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, TestSupport.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Fläche: Ablage für die Gegenprobe mit einer älteren Version", .serialized)
struct BoardCompatTests {
    /// Feste Kennungen, damit beide Enden der Gegenprobe dieselben Dokumente meinen.
    enum Fixture {
        /// Notizbuch.
        static let note = UUID(uuidString: "11111111-1111-4111-8111-111111111111")!
        /// Ordner, in dem Notizbuch und Whiteboard liegen.
        static let folder = UUID(uuidString: "22222222-2222-4222-8222-222222222222")!
        /// Whiteboard.
        static let board = UUID(uuidString: "33333333-3333-4333-8333-333333333333")!
        /// Textfeld auf dem Whiteboard.
        static let element = UUID(uuidString: "44444444-4444-4444-8444-444444444444")!
        /// Beschriebene Kachel.
        static let tile = TileID(x: -1, y: 0)
        /// Mindmap; ihr Thema trägt dieselbe Kennung.
        static let mindmap = UUID(uuidString: "55555555-5555-4555-8555-555555555555")!
        /// Knoten der Mindmap mit Handschrift.
        static let node = UUID(uuidString: "66666666-6666-4666-8666-666666666666")!
        /// Form auf einer Seite und auf dem Whiteboard (seit 0.5.8).
        static let shape = PageElement.shape(
            id: UUID(uuidString: "88888888-8888-4888-8888-888888888888")!, frame: PageFrame(x: 40, y: 50, width: 160, height: 90),
            style: ShapeLook(outline: .ellipse, fillHex: "#1D9E75", fillOpacity: 0.5, lineHex: nil, createdAt: T.at(3))
        )
        /// Notizzettel auf einer Seite (seit 0.5.9).
        static let slip = StickyNote(
            id: UUID(uuidString: "99999999-9999-4999-8999-999999999999")!, frame: PageFrame(x: 40, y: 50, width: 160, height: 160),
            color: .green, createdAt: T.at(3)
        )
        /// Auftrag mit geplanten Wochentagen (seit 0.7).
        static let assignment = UUID(uuidString: "AAAAAAAA-AAAA-4AAA-8AAA-AAAAAAAAAAAA")!
        /// PDF-Dokument (seit 0.5.7).
        static let pdf = UUID(uuidString: "77777777-7777-4777-8777-777777777777")!
        /// Erkennung, von der die Texte der Gegenprobe stammen.
        static let engine = RecognitionEngine.strokes(version: 9)

        /// Ergebnis der Strich-Erkennung mit einer weiteren Lesart (seit 0.5.6).
        ///
        /// - Parameters:
        ///   - text: erkannter Text.
        ///   - drawing: Handschrift.
        /// - Returns: Ergebnis mit der Lesart „Lesart“.
        static func outcome(_ text: String, drawing: String) -> RecognitionOutcome {
            let frame = PageFrame(x: 0, y: 0, width: 80, height: 20), drawing = Data(drawing.utf8)
            return RecognitionOutcome(
                text: text, layout: RecognizedLayout(drawing: drawing, lines: []),
                readings: RecognizedReadings(
                    engine: engine, drawing: drawing, text: text, readings: [RecognizedReading(word: text, others: ["Lesart"], frame: frame)]
                )
            )
        }
    }

    /// Ordner aus der Umgebungsvariable der Gegenprobe oder `nil`.
    /// Marke der älteren Version, die zwischen den beiden Schritten mit der Ablage gearbeitet hat; `nil` ohne Gegenprobe.
    private static var olderTag: String? {
        ProcessInfo.processInfo.environment["SCHREIBWERK_ALTMARKE"]
    }

    /// Gerät, dessen Abgleichprotokoll in der Ablage der Gegenprobe liegt.
    static let logDevice = SyncDevice(id: "iPad-GEGEN001", model: "iPad", system: "27.2", version: "0.3.2", build: "11")

    /// Inhalt aller Dateien unter einem Ordner, nach Pfad.
    ///
    /// - Parameter directory: Ordner.
    /// - Returns: Dateiinhalt je Pfad relativ zum Ordner.
    static func snapshot(of directory: URL) -> [String: Data] {
        var result: [String: Data] = [:]
        let base = directory.standardizedFileURL.path
        let walker = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: [.isRegularFileKey])
        while let url = walker?.nextObject() as? URL {
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true {
                result[String(url.standardizedFileURL.path.dropFirst(base.count))] = try? Data(contentsOf: url)
            }
        }
        return result
    }

    private static var sharedRoot: URL? {
        ProcessInfo.processInfo.environment["SCHREIBWERK_ALTABLAGE"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    /// Schreibt die Ablage der Gegenprobe.
    ///
    /// - Parameter root: Wurzelordner der Ablage.
    /// - Throws: Fehler des Dateisystems.
    static func write(to root: URL) throws {
        let store = LibraryStore(root: root)
        try store.prepare(now: T.at(0))
        try store.saveFolder(LibraryFolder(id: Fixture.folder, name: "Projekte", colorHex: "#378ADD", createdAt: T.at(1), modifiedAt: T.at(1)))
        let note = NoteMetadata(id: Fixture.note, kind: .notebook, title: "Heft", coverColorHex: "#378ADD", folderID: Fixture.folder, createdAt: T.at(2), modifiedAt: T.at(2))
        try store.saveNote(note)
        let page = try store.addPage(to: note.id, now: T.at(3)).page
        try store.saveDrawing(Data("seite".utf8), noteID: note.id, pageID: page.id)
        try store.saveRecognition(Fixture.outcome("Heftseite", drawing: "seite"), for: .page(note: note.id, page: page.id))
        // Form (seit 0.5.8): eigene Datei im Ordner der Seite, damit eine ältere Version die Seite weiter lesen kann.
        var shaped = page
        shaped.elements = [Fixture.shape]
        try store.savePage(shaped, noteID: note.id)
        // Notizzettel (seit 0.5.9): Beschreibung, Handschrift, erkannter Text und Lesarten im Ordner der Seite.
        try store.saveSlip(Fixture.slip, noteID: note.id, pageID: page.id)
        try store.saveSlipInk(Data("zettel".utf8), replacing: nil, merge: { $0 }, id: Fixture.slip.id, noteID: note.id, pageID: page.id)
        try store.saveRecognition(Fixture.outcome("Merker", drawing: "zettel"), for: .slip(note: note.id, page: page.id, slip: Fixture.slip.id))
        // Auftrag mit geplanten Wochentagen (seit 0.7): zusätzliches Feld, das eine ältere Version nicht kennt.
        var task = Assignment(id: Fixture.assignment, kind: .own, y: 120, createdAt: T.at(3), note: "Angebot")
        task.weekPlan[.monday] = .first
        task.weekPlan[.thursday] = .third
        try store.saveAssignment(task, noteID: note.id, pageID: page.id)
        // Einbandbild (seit 0.3.5): zusätzliche Datei im Ordner der Notiz.
        try store.saveCoverImage(Data("einband".utf8), noteID: note.id)

        let board = NoteMetadata(
            id: Fixture.board, kind: .whiteboard, title: "Tafel", coverColorHex: "#1D9E75", folderID: Fixture.folder,
            createdAt: T.at(4), modifiedAt: T.at(4), defaultPaper: PaperSettings(style: .dotted, format: .a4Portrait),
            occupied: PageFrame(x: -900, y: 100, width: 1100, height: 300)
        )
        try store.saveNote(board)
        try store.saveTile(
            Data("kachel".utf8), summary: TileSummary(bounds: PageFrame(x: -900, y: 100, width: 300, height: 80), strokeCount: 2),
            boardID: board.id, tile: Fixture.tile
        )
        // Seit 0.5.6: Lesarten und Vermerk der Erkennung neben dem Text – bei Kachel, Knoten und Seite.
        try store.saveRecognition(Fixture.outcome("Tafelbild", drawing: "kachel"), for: .tile(board: board.id, tile: Fixture.tile))
        let element = PageElement.text(id: Fixture.element, frame: PageFrame(x: 0, y: 200, width: 200, height: 40), text: "Stichwort")
        try store.saveBoardElement(BoardElement(element: element, modifiedAt: T.at(5)), boardID: board.id)
        try store.saveBoardElement(BoardElement(element: Fixture.shape, modifiedAt: T.at(5)), boardID: board.id)
        _ = try store.addBoardAttachment(Data("bild".utf8), fileExtension: "png", boardID: board.id)
        try store.saveBoardPreview(Data("vorschau".utf8), boardID: board.id)
        // Konfliktkopie des Cloud-Anbieters in der Fläche: Eine ältere Version darf sie nicht anfassen.
        try store.files.write(Data("kopie".utf8), to: store.paths.tile(board.id, Fixture.tile).appendingPathComponent("zeichnung 2.data"))

        // Mindmap: Fläche mit Knoten, Handschrift eines Knotens und der Konfliktkopie eines Knotens.
        let map = NoteMetadata(
            id: Fixture.mindmap, kind: .mindmap, title: "Plan", coverColorHex: "#7F77DD", folderID: Fixture.folder,
            createdAt: T.at(6), modifiedAt: T.at(6), defaultPaper: PaperSettings(style: .blank, format: .a4Portrait)
        )
        try store.saveNote(map)
        try store.saveMindNode(MindNode(id: Fixture.mindmap, parentID: nil, text: "Plan", modifiedAt: T.at(6)), boardID: map.id)
        var node = MindNode(id: Fixture.node, parentID: Fixture.mindmap, order: 1, text: "Erster Punkt", colorHex: "#378ADD", modifiedAt: T.at(6))
        node.inkSize = MindVector(x: 120, y: 40)
        try store.saveMindNode(node, boardID: map.id)
        try store.saveMindInk(Data("knotenschrift".utf8), nodeID: node.id, boardID: map.id)
        try store.saveRecognition(Fixture.outcome("Schrift", drawing: "knotenschrift"), for: .node(board: map.id, node: node.id))
        try store.saveMindImage(Data("knotenbild".utf8), nodeID: node.id, boardID: map.id)
        node.text = "Erster Punkt, geändert"
        node.modifiedAt = T.at(8)
        try store.files.write(
            try StorageCoding.encode(node), to: store.paths.mindNodes(map.id).appendingPathComponent(node.id.uuidString + " 2.json")
        )

        // PDF-Dokument (seit 0.5.7) in `Dokumente/`: Eine ältere Version kennt weder den Ordner noch die Art. Der Ordner der Bibliothek ist
        // absichtlich keiner – die Beschreibung bleibt sonst nicht unverändert.
        let file = root.appendingPathComponent("quelle.pdf")
        try Data("pdf".utf8).write(to: file)
        _ = try store.createPDF(id: Fixture.pdf, from: file, preview: Data("seite1".utf8), title: "Altes Heft", coverColorHex: "#378ADD", now: T.at(6))
        try FileManager.default.removeItem(at: file)

        // Zeichnen lernen: Übungsstand einer Vorlage und die Konfliktkopie eines zweiten Geräts.
        try store.markPracticed("haus", now: T.at(9))
        try store.files.write(
            try StorageCoding.encode(SketchPractice(templateID: "haus", sessions: [T.at(7)])),
            to: store.paths.practice.appendingPathComponent("haus 2.json")
        )

        // Abgleichprotokoll und Proben (seit 0.3.2): Tagesdatei eines Geräts, eine Probe und die Konfliktkopie einer Tagesdatei.
        let log = SyncLog(root: root, device: logDevice, isEnabled: true, now: { T.at(10) })
        log.decision("übernommen", at: store.paths.noteFile(note.id), detail: "Gegenprobe")
        #expect(try SyncProbe(files: store.files, log: log).write(now: T.at(10)) == 1)
        log.flush()
        let day = log.deviceDirectory.appendingPathComponent(SyncLog.dayText(T.at(10)) + ".log")
        try store.files.write(Data("kopie".utf8), to: log.deviceDirectory.appendingPathComponent(SyncLog.dayText(T.at(10)) + " 2.log"))
        #expect(FileManager.default.fileExists(atPath: day.path))
    }

    /// Liest die Ablage der Gegenprobe und prüft, dass das Whiteboard unversehrt ist.
    ///
    /// - Parameter root: Wurzelordner der Ablage.
    /// - Throws: Fehler des Dateisystems.
    static func check(_ root: URL) throws {
        let store = LibraryStore(root: root)
        #expect(try store.prepare(now: T.at(100)).formatVersion == StorageFormat.current)
        let library = try store.loadLibrary()
        #expect(library.unreadable.isEmpty)
        // Einbandbild: Die ältere Version hat das Notizbuch umbenannt und dupliziert; das Bild liegt unverändert da.
        #expect(try store.loadCoverImage(noteID: Fixture.note) == Data("einband".utf8))
        // PDF-Dokument: unversehrt, nur im eigenen Ordner.
        #expect(library.notes.first { $0.id == Fixture.pdf }?.title == "Altes Heft")
        #expect(try Data(contentsOf: store.paths.documentItem(StoragePaths.pdfFile, Fixture.pdf)) == Data("pdf".utf8))
        #expect(try store.loadPDFPreview(Fixture.pdf) == Data("seite1".utf8))
        // Lesarten und Vermerk der Erkennung (seit 0.5.6): bei Seite und Knoten unversehrt und gültig.
        let pages = try store.existingPageIDs(of: try store.loadNote(Fixture.note))
        let page = try #require(pages.first { store.loadReadings(.page(note: Fixture.note, page: $0)) != nil })
        for unit in [RecognitionUnit.page(note: Fixture.note, page: page), .node(board: Fixture.mindmap, node: Fixture.node)] {
            #expect(try store.recognitionEngine(of: unit) == Fixture.engine)
            #expect(store.loadReadings(unit)?.readings.first?.others == ["Lesart"])
        }
        // Geplante Wochentage (seit 0.7): Die ältere Version hat den Auftrag geändert und das Feld erhalten.
        let task = try #require(try store.loadAssignments(noteID: Fixture.note, pageID: page).first)
        #expect(task.id == Fixture.assignment && task.note == (olderTag == nil ? "Angebot" : "Angebot, geändert"))
        #expect(task.weekPlan[.monday] == .first && task.weekPlan[.thursday] == .third && task.weekPlan[.sunday] == nil)
        // Abgleichprotokoll: Tagesdatei, Probe und Konfliktkopie liegen unverändert da; die Bibliothek zeigt davon nichts.
        let logs = root.appendingPathComponent(SyncLog.directoryName, isDirectory: true)
        let logged = snapshot(of: logs)
        let dayName = "/\(logDevice.id)/\(SyncLog.dayText(T.at(10)))"
        #expect(logged.count == 5, "Tagesdatei, Konfliktkopie, zwei Probedateien, Zählerdatei: \(logged.keys.sorted())")
        #expect(logged[dayName + " 2.log"] == Data("kopie".utf8))
        let events = SyncLog.read(logs.appendingPathComponent(String(dayName.dropFirst()) + ".log"))
        #expect(events.device?.id == logDevice.id && events.events.contains { $0.kind == "probe-schreiben" })
        let probes = logs.appendingPathComponent(SyncProbe.directoryName, isDirectory: true)
        #expect(logged["/\(SyncProbe.directoryName)/\(logDevice.id)-1/\(SyncProbe.deepName)/\(SyncProbe.fileName)"] != nil)
        #expect(FileManager.default.fileExists(atPath: probes.appendingPathComponent(logDevice.id + SyncProbe.counterSuffix).path))
        // Eine ältere Version, die Flächen schon kennt (ab 0.3), hat deren Konfliktkopien selbst zusammengeführt.
        let isMerged = olderTag.map { $0 != "v0.2" } ?? false
        let board = try #require(library.notes.first { $0.id == Fixture.board })
        #expect(board.kind == .whiteboard && board.title == "Tafel" && !board.isTrashed)
        #expect(board.defaultPaper.style == .dotted)
        #expect(board.occupied == PageFrame(x: -900, y: 100, width: 1100, height: 300))
        #expect(LibrarySnapshot(notes: library.notes, folders: library.folders).notes(in: .whiteboards).map(\.id) == [Fixture.board])
        #expect(try store.boardTileIDs(board.id) == [Fixture.tile])
        #expect(try store.loadTileDrawing(boardID: board.id, tile: Fixture.tile) == Data((isMerged ? "kachel+kopie" : "kachel").utf8))
        if !isMerged {
            // Das Zusammenführen verwirft Reichweite und erkannten Text der Kachel; beides entsteht beim nächsten Öffnen neu.
            #expect(store.loadTileSummary(boardID: board.id, tile: Fixture.tile)?.strokeCount == 2)
            #expect(try store.loadTileText(boardID: board.id, tile: Fixture.tile) == "Tafelbild")
            #expect(try store.recognitionEngine(of: .tile(board: board.id, tile: Fixture.tile)) == Fixture.engine)
        }
        let elements = try store.loadBoardElements(board.id)
        #expect(elements.map(\.element) == [Fixture.shape] + elements.dropFirst().map(\.element), "die Form liegt unten und ist unversehrt")
        #expect(elements.map(\.id) == [Fixture.shape.id, Fixture.element] && elements.last?.element.text == "Stichwort")
        #expect(try store.loadPage(noteID: Fixture.note, pageID: page).elements == [Fixture.shape], "die Form der Seite ist unversehrt")
        #expect(try store.loadSlips(noteID: Fixture.note, pageID: page) == [StoredSlip(note: Fixture.slip, ink: Data("zettel".utf8))])
        #expect(try store.recognitionEngine(of: .slip(note: Fixture.note, page: page, slip: Fixture.slip.id)) == Fixture.engine)
        #expect(try store.files.entryNames(in: store.paths.boardAttachments(board.id)).count == 1)
        #expect(try store.loadBoardPreview(board.id) == Data("vorschau".utf8))
        let copy = store.paths.tile(board.id, Fixture.tile).appendingPathComponent("zeichnung 2.data")
        #expect(try store.files.readIfPresent(copy) == (isMerged ? nil : Data("kopie".utf8)), "die Konfliktkopie liegt noch da, solange keine Version sie zusammengeführt hat")

        // Mindmap: Knoten, Handschrift und Konfliktkopie sind unversehrt.
        let map = try #require(library.notes.first { $0.id == Fixture.mindmap })
        #expect(map.kind == .mindmap && map.title == "Plan" && !map.isTrashed)
        #expect(LibrarySnapshot(notes: library.notes, folders: library.folders).notes(in: .mindmaps).map(\.id) == [Fixture.mindmap])
        let before = try store.loadMindTree(map, now: T.at(100))
        #expect(before.nodes.count == 2 && before.repairedIDs.isEmpty && before.root.text == "Plan")
        #expect(before.node(Fixture.node)?.text == (isMerged ? "Erster Punkt, geändert" : "Erster Punkt") && before.node(Fixture.node)?.colorHex == "#378ADD")
        #expect(try store.loadMindInk(nodeID: Fixture.node, boardID: map.id) == Data("knotenschrift".utf8))
        #expect(try store.loadMindInkText(nodeID: Fixture.node, boardID: map.id) == "Schrift")
        #expect(try store.loadMindImage(nodeID: Fixture.node, boardID: map.id) == Data("knotenbild".utf8), "das Bild des Knotens ist unversehrt")
        #expect(try store.files.entryNames(in: store.paths.mindNodes(map.id)).count == (isMerged ? 6 : 7), "die Konfliktkopie des Knotens liegt noch da")

        // Zeichnen lernen: Übungsstand und Konfliktkopie sind unversehrt.
        #expect(try store.files.entryNames(in: store.paths.practice) == (isMerged ? ["haus.json"] : ["haus 2.json", "haus.json"]))
        #expect(store.loadPractice("haus").sessions == (isMerged ? [T.at(7), T.at(9)] : [T.at(9)]))

        // Die aktuelle Version führt die Kopie zusammen; nichts geht verloren.
        let resolver = ConflictResolver(store: store) { primary, other in primary + Data("+".utf8) + other }
        let report = try resolver.resolveAll(now: T.at(101))
        #expect(report.resolved == (isMerged ? 0 : 3) && report.unresolved == 0)
        #expect(snapshot(of: logs) == logged, "die Konfliktkopie im Protokoll bleibt liegen; das Protokoll ist kein Teil der Bibliothek")
        #expect(try store.recognitionEngine(of: .tile(board: board.id, tile: Fixture.tile)) == nil, "zur zusammengeführten Kachel gibt es noch keinen Text")
        #expect(store.loadPractice("haus").sessions == [T.at(7), T.at(9)], "die Markierungen beider Geräte bleiben")
        #expect(try store.loadTileDrawing(boardID: board.id, tile: Fixture.tile) == Data("kachel+kopie".utf8))
        #expect(try store.loadMindTree(map, now: T.at(102)).node(Fixture.node)?.text == "Erster Punkt, geändert", "je Knoten gilt der jüngere Stand")
        #expect(try store.loadMindInk(nodeID: Fixture.node, boardID: map.id) == Data("knotenschrift".utf8))
    }

    @Test("Ablage mit Whiteboard anlegen (erster Schritt der Gegenprobe)")
    func writeStorage() throws {
        guard let root = Self.sharedRoot else {
            let storage = TempStorage()
            try Self.write(to: storage.root)
            try Self.check(storage.root)
            return
        }
        guard !FileManager.default.fileExists(atPath: root.appendingPathComponent(StoragePaths.markerName).path) else {
            return
        }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Self.write(to: root)
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("Flaechen/\(Fixture.board.uuidString)/flaeche.json").path))
    }

    @Test("Ablage nach der Arbeit einer älteren Version lesen (letzter Schritt der Gegenprobe)")
    func readStorageAfterwards() throws {
        guard let root = Self.sharedRoot,
              FileManager.default.fileExists(atPath: root.appendingPathComponent("altversion-fertig").path) else {
            return
        }
        try Self.check(root)
    }
}
