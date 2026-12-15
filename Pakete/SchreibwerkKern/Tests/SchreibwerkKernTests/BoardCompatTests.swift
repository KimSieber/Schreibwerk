//
//  BoardCompatTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//
//  Zweck: Beleg, wie eine ältere Version eine Ablage mit den Dokumentarten
//  von 0.3 behandelt (Auftrag 0.3, Abschnitt 1, Dateiformat). Die Tests
//  sind die beiden Enden der Gegenprobe:
//  1. `writeStorage` legt eine Ablage mit Notizbuch, Ordner und Whiteboard
//     an (samt einer Konfliktkopie in der Fläche).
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
    }

    /// Ordner aus der Umgebungsvariable der Gegenprobe oder `nil`.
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
        try store.saveTileText("Tafelbild", layout: nil, boardID: board.id, tile: Fixture.tile)
        let element = PageElement.text(id: Fixture.element, frame: PageFrame(x: 0, y: 200, width: 200, height: 40), text: "Stichwort")
        try store.saveBoardElement(BoardElement(element: element, modifiedAt: T.at(5)), boardID: board.id)
        _ = try store.addBoardAttachment(Data("bild".utf8), fileExtension: "png", boardID: board.id)
        try store.saveBoardPreview(Data("vorschau".utf8), boardID: board.id)
        // Konfliktkopie des Cloud-Anbieters in der Fläche: Eine ältere Version darf sie nicht anfassen.
        try store.files.write(Data("kopie".utf8), to: store.paths.tile(board.id, Fixture.tile).appendingPathComponent("zeichnung 2.data"))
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
        let board = try #require(library.notes.first { $0.id == Fixture.board })
        #expect(board.kind == .whiteboard && board.title == "Tafel" && !board.isTrashed)
        #expect(board.defaultPaper.style == .dotted)
        #expect(board.occupied == PageFrame(x: -900, y: 100, width: 1100, height: 300))
        #expect(LibrarySnapshot(notes: library.notes, folders: library.folders).notes(in: .whiteboards).map(\.id) == [Fixture.board])
        #expect(try store.boardTileIDs(board.id) == [Fixture.tile])
        #expect(try store.loadTileDrawing(boardID: board.id, tile: Fixture.tile) == Data("kachel".utf8))
        #expect(store.loadTileSummary(boardID: board.id, tile: Fixture.tile)?.strokeCount == 2)
        #expect(try store.loadTileText(boardID: board.id, tile: Fixture.tile) == "Tafelbild")
        let elements = try store.loadBoardElements(board.id)
        #expect(elements.map(\.id) == [Fixture.element] && elements.first?.element.text == "Stichwort")
        #expect(try store.files.entryNames(in: store.paths.boardAttachments(board.id)).count == 1)
        #expect(try store.loadBoardPreview(board.id) == Data("vorschau".utf8))
        let copy = store.paths.tile(board.id, Fixture.tile).appendingPathComponent("zeichnung 2.data")
        #expect(try store.files.readIfPresent(copy) == Data("kopie".utf8), "die Konfliktkopie liegt noch da")

        // Die aktuelle Version führt die Kopie zusammen; nichts geht verloren.
        let resolver = ConflictResolver(store: store) { primary, other in primary + Data("+".utf8) + other }
        let report = try resolver.resolveAll(now: T.at(101))
        #expect(report.resolved == 1 && report.unresolved == 0)
        #expect(try store.loadTileDrawing(boardID: board.id, tile: Fixture.tile) == Data("kachel+kopie".utf8))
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
