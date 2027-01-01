//
//  BoardStoreTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//
//  Zweck: Prüft die Ablage der Flächen (Whiteboards): Platz in der
//  Bibliothek, Dateien der Kacheln und Elemente, erkannter Text, Anhänge,
//  Vorschau und das Zusammenführen von Konfliktkopien.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, TestSupport.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Fläche: Ablage und Konfliktkopien")
struct BoardStoreTests {
    /// Angaben zu einer Kachel.
    private func summary(_ x: Double, _ y: Double, _ width: Double, _ height: Double, count: Int = 1) -> TileSummary {
        TileSummary(bounds: PageFrame(x: x, y: y, width: width, height: height), strokeCount: count)
    }

    /// Führt „Zeichnungen“ für die Tests zusammen: Zeilen beider Stände, jede einmal.
    private static let mergeLines: ConflictResolver.DrawingMerger = { primary, other in
        let first = String(decoding: primary, as: UTF8.self).split(separator: "\n").map(String.init)
        let second = String(decoding: other, as: UTF8.self).split(separator: "\n").map(String.init)
        guard !second.contains("kaputt") else {
            return nil
        }
        return Data((first + second.filter { !first.contains($0) }).joined(separator: "\n").utf8)
    }

    @Test("Eine Fläche liegt unter „Flaechen/“ und steht in der Bibliothek neben den Notizen")
    func boardInLibrary() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#111111", now: T.at(1))
        let folder = LibraryFolder(name: "Projekte", colorHex: "#222222", createdAt: T.at(1), modifiedAt: T.at(1))
        try store.saveFolder(folder)
        let board = try store.createBoard(title: "Skizze", coverColorHex: "#333333", background: .dotted, folderID: folder.id, now: T.at(2))
        #expect(board.kind == .whiteboard && board.kind.isBoard)
        #expect(!NoteKind.notebook.isBoard && !NoteKind.looseNote.isBoard)
        #expect(board.pageIDs.isEmpty && board.occupied == nil)
        #expect(board.defaultPaper.style == .dotted)
        #expect(store.isBoard(board.id) && !store.isBoard(note.id))

        // Ablage: eigener Ordner, nichts unter „Notizen/“.
        let files = FileManager.default
        #expect(files.fileExists(atPath: storage.root.appendingPathComponent("Flaechen/\(board.id.uuidString)/flaeche.json").path))
        #expect(!files.fileExists(atPath: storage.root.appendingPathComponent("Notizen/\(board.id.uuidString)").path))
        #expect(try files.contentsOfDirectory(atPath: storage.root.appendingPathComponent("Notizen").path) == [note.id.uuidString])

        let library = try store.loadLibrary()
        #expect(Set(library.notes.map(\.id)) == [note.id, board.id])
        #expect(library.unreadable.isEmpty)
        #expect(try store.loadNote(board.id) == board)

        // Titel, Farbe, Ordner, Papierkorb wie bei Notizen.
        let renamed = try store.updateNote(board.id, now: T.at(3)) {
            $0.title = "Entwurf"
            $0.coverColorHex = "#444444"
            $0.folderID = nil
            $0.occupied = PageFrame(x: -10, y: -20, width: 300, height: 200)
        }
        #expect(renamed.title == "Entwurf" && renamed.modifiedAt == T.at(3))
        #expect(try store.loadNote(board.id).occupied == PageFrame(x: -10, y: -20, width: 300, height: 200))
        #expect(try store.setTrashed(board.id, trashed: true, now: T.at(4)).isTrashed)
        #expect(try store.setTrashed(board.id, trashed: false, now: T.at(5)).trashedAt == nil)
        #expect(!files.fileExists(atPath: storage.root.appendingPathComponent("Notizen/\(board.id.uuidString)").path), "auch nach Änderungen entsteht kein Notizordner")

        // Die Beschreibung einer Notiz trägt das neue Feld nicht.
        let noteText = try String(contentsOf: store.paths.noteFile(note.id), encoding: .utf8)
        #expect(!noteText.contains("occupied"))

        // Was unter „Flaechen/“ nicht als Fläche lesbar ist, wird gemeldet, nicht verworfen.
        let stray = UUID()
        try storage.writeRaw("kaputt", to: store.paths.boardFile(stray))
        var wrong = note
        wrong.title = "Notiz am falschen Ort"
        let misplaced = UUID()
        try storage.writeRaw(String(decoding: try StorageCoding.encode(wrong), as: UTF8.self), to: store.paths.boardFile(misplaced))
        try storage.writeRaw("x", to: store.paths.boards.appendingPathComponent("kein-Ordner-einer-Fläche/x.txt"))
        let mixed = try store.loadLibrary()
        #expect(Set(mixed.unreadable) == [stray.uuidString, misplaced.uuidString])
        #expect(mixed.notes.count == 2)
    }

    @Test("Duplizieren, Löschen und Kopieren der Ablage nehmen Kacheln, Elemente und Anhänge mit")
    func duplicateDeleteCopy() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        let board = try store.createBoard(title: "Tafel", coverColorHex: "#333333", background: .squared, now: T.at(1))
        let tile = TileID(x: -1, y: 2)
        try store.saveTile(Data("striche".utf8), summary: summary(-900, 2100, 300, 80, count: 3), boardID: board.id, tile: tile)
        let element = BoardElement(element: .text(frame: PageFrame(x: 10, y: 10, width: 200, height: 40), text: "Hallo"), modifiedAt: T.at(2))
        try store.saveBoardElement(element, boardID: board.id)
        let attachment = try store.addBoardAttachment(Data("bild".utf8), fileExtension: "PNG", boardID: board.id)
        try store.saveBoardPreview(Data("vorschau".utf8), boardID: board.id)

        let copy = try store.duplicateNote(board.id, title: "Tafel 2", now: T.at(9))
        #expect(copy.id != board.id && copy.kind == .whiteboard && copy.title == "Tafel 2")
        #expect(copy.defaultPaper.style == .squared && copy.createdAt == T.at(9))
        #expect(store.isBoard(copy.id))
        #expect(try store.loadTileDrawing(boardID: copy.id, tile: tile) == Data("striche".utf8))
        #expect(try store.loadBoardIndex(copy.id) == store.loadBoardIndex(board.id))
        #expect(try store.loadBoardElements(copy.id) == [element])
        #expect(try store.loadBoardAttachment(attachment, boardID: copy.id) == Data("bild".utf8))
        #expect(try store.loadBoardPreview(copy.id) == Data("vorschau".utf8))

        // Kopieren in eine andere Ablage.
        let target = TempStorage()
        let copied = try store.copyLibrary(to: target.store, now: T.at(10))
        #expect(copied == 2)
        #expect(Set(try target.store.loadLibrary().notes.map(\.id)) == [board.id, copy.id])
        #expect(try target.store.loadTileDrawing(boardID: board.id, tile: tile) == Data("striche".utf8))
        #expect(try store.copyLibrary(to: target.store, now: T.at(11)) == 0, "Vorhandenes bleibt unberührt")

        try store.deleteNote(board.id)
        #expect(!store.isBoard(board.id))
        #expect(try store.loadLibrary().notes.map(\.id) == [copy.id])
        #expect(try store.loadTileDrawing(boardID: board.id, tile: tile) == nil)
        #expect(throws: (any Error).self) { try store.loadNote(board.id) }
    }

    @Test("Kacheln: eine Zeichnungsdatei je Kachel mit Angaben zum Inhalt; Verzeichnis ohne Laden der Zeichnungen")
    func tiles() throws {
        let storage = TempStorage()
        let store = storage.store
        let board = try store.createBoard(title: "Tafel", coverColorHex: "#333333", now: T.at(1))
        #expect(try store.boardTileIDs(board.id).isEmpty)
        #expect(try store.loadBoardIndex(board.id) == BoardIndex())
        let first = TileID(x: 0, y: 0), second = TileID(x: -3, y: 12)
        #expect(try store.loadTileDrawing(boardID: board.id, tile: first) == nil)
        #expect(store.tileStamp(boardID: board.id, tile: first) == nil)
        #expect(store.loadTileSummary(boardID: board.id, tile: first) == nil)

        try store.saveTile(Data("eins".utf8), summary: summary(10, 10, 500, 200, count: 2), boardID: board.id, tile: first)
        try store.saveTile(Data("zwei".utf8), summary: summary(-3000, 12_300, 2500, 40), boardID: board.id, tile: second)
        let folder = storage.root.appendingPathComponent("Flaechen/\(board.id.uuidString)/Kacheln")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == ["-3_12", "0_0"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent("0_0").path).sorted() == ["kachel.json", "zeichnung.data"])
        #expect(try store.boardTileIDs(board.id) == [first, second])
        #expect(try store.loadTileDrawing(boardID: board.id, tile: second) == Data("zwei".utf8))
        let stamp = try #require(store.tileStamp(boardID: board.id, tile: first))
        #expect(stamp.size == 4)

        let index = try store.loadBoardIndex(board.id)
        #expect(index.tiles.count == 2 && index.strokeCount == 3)
        #expect(index.reach(of: second) == CGRect(x: -3000, y: 12_300, width: 2500, height: 40))
        #expect(index.tiles(reaching: CGRect(x: -1000, y: 12_000, width: 200, height: 400)) == [second], "der Strich reicht aus Spalte −3 bis Spalte −1")

        // Fremde Ordner, Kachel ohne Zeichnung, Kachel ohne oder mit beschädigten Angaben.
        try storage.writeRaw("x", to: store.paths.tiles(board.id).appendingPathComponent("Notizen/x.txt"))
        try storage.writeRaw("{}", to: store.paths.tileItem(StoragePaths.tileFile, board.id, TileID(x: 5, y: 5)))
        try storage.writeRaw("drei", to: store.paths.tileItem(StoragePaths.drawingFile, board.id, TileID(x: 7, y: 7)))
        try storage.writeRaw("vier", to: store.paths.tileItem(StoragePaths.drawingFile, board.id, TileID(x: 8, y: 8)))
        try storage.writeRaw("kein JSON", to: store.paths.tileItem(StoragePaths.tileFile, board.id, TileID(x: 8, y: 8)))
        let loose = try store.loadBoardIndex(board.id)
        #expect(Set(loose.tiles.keys) == [first, second, TileID(x: 7, y: 7), TileID(x: 8, y: 8)])
        #expect(loose.tiles[TileID(x: 7, y: 7)] == .some(nil), "ohne Angaben: bekannt, Reichweite vorsichtig")
        #expect(loose.tiles[TileID(x: 8, y: 8)] == .some(nil))
        let reach = Double(loose.reach(of: TileID(x: 7, y: 7))?.width ?? 0)
        #expect(reach == 3 * BoardGrid.tileSize)

        try store.removeTile(boardID: board.id, tile: first)
        #expect(try store.loadTileDrawing(boardID: board.id, tile: first) == nil)
        #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("0_0").path))
        try store.removeTile(boardID: board.id, tile: first)
        #expect(try store.boardTileIDs(board.id).count == 3)
    }

    @Test("Erkannter Text je Kachel: ablegen, lesen, verfällt mit der neuen Zeichnung")
    func tileText() throws {
        let storage = TempStorage()
        let store = storage.store
        let board = try store.createBoard(title: "Tafel", coverColorHex: "#333333", now: T.at(1))
        let tile = TileID(x: 1, y: -1), other = TileID(x: 2, y: 2)
        try store.saveTile(Data("a".utf8), summary: summary(1100, -900, 50, 50), boardID: board.id, tile: tile)
        try store.saveTile(Data("b".utf8), summary: summary(2100, 2100, 50, 50), boardID: board.id, tile: other)
        #expect(try store.tilesNeedingText(board.id) == [tile, other])
        #expect(try store.loadTileText(boardID: board.id, tile: tile) == nil)
        #expect(store.loadTileLayout(boardID: board.id, tile: tile) == nil)

        let line = RecognizedLine(source: .handwriting, words: [RecognizedWord(text: "Wort", frame: PageFrame(x: 1100, y: -900, width: 40, height: 20))])
        let layout = RecognizedLayout(drawing: Data("a".utf8), lines: [line])
        try store.saveTileText("Wort", layout: layout, boardID: board.id, tile: tile)
        try store.saveTileText("", layout: nil, boardID: board.id, tile: other)
        #expect(try store.loadTileText(boardID: board.id, tile: tile) == "Wort")
        #expect(store.loadTileLayout(boardID: board.id, tile: tile) == layout)
        #expect(try store.loadTileText(boardID: board.id, tile: other) == "", "nichts erkannt ist auch ein Ergebnis")
        #expect(store.loadTileLayout(boardID: board.id, tile: other) == nil)
        #expect(try store.tilesNeedingText(board.id).isEmpty)
        try store.saveTileText("Wort", layout: nil, boardID: board.id, tile: tile)
        #expect(store.loadTileLayout(boardID: board.id, tile: tile) == nil)
        try storage.writeRaw("kaputt", to: store.paths.tileItem(StoragePaths.layoutFile, board.id, tile))
        #expect(store.loadTileLayout(boardID: board.id, tile: tile) == nil)

        try store.saveTile(Data("a2".utf8), summary: summary(1100, -900, 80, 50, count: 2), boardID: board.id, tile: tile)
        #expect(try store.loadTileText(boardID: board.id, tile: tile) == nil, "neue Striche: der Text wird neu erkannt")
        #expect(try store.tilesNeedingText(board.id) == [tile])
    }

    @Test("Textfelder und Bilder: eine Datei je Element, jüngster Stand oben, Anhänge, Vorschau")
    func elements() throws {
        let storage = TempStorage()
        let store = storage.store
        let board = try store.createBoard(title: "Tafel", coverColorHex: "#333333", now: T.at(1))
        #expect(try store.loadBoardElements(board.id).isEmpty)
        let text = BoardElement(element: .text(frame: PageFrame(x: -400, y: 30, width: 200, height: 40), text: "Idee", colorHex: "#E24B4A"), modifiedAt: T.at(5))
        let name = try store.addBoardAttachment(Data("bild".utf8), fileExtension: "JPG", boardID: board.id)
        #expect(name.hasSuffix(".jpg"))
        let image = BoardElement(element: .image(frame: PageFrame(x: 900, y: 900, width: 300, height: 200), attachment: name), modifiedAt: T.at(3))
        try store.saveBoardElement(text, boardID: board.id)
        try store.saveBoardElement(image, boardID: board.id)
        let directory = storage.root.appendingPathComponent("Flaechen/\(board.id.uuidString)/Elemente")
        #expect(Set(try FileManager.default.contentsOfDirectory(atPath: directory.path)) == [text.id.uuidString + ".json", image.id.uuidString + ".json"])
        #expect(try store.loadBoardElements(board.id) == [image, text], "das zuletzt geänderte liegt oben")
        #expect(text.id == text.element.id)

        // In der Datei stehen die Felder des Elements und der Änderungszeitpunkt nebeneinander.
        let raw = try JSONSerialization.jsonObject(with: try Data(contentsOf: store.paths.boardElement(text.id, board.id))) as? [String: Any]
        #expect(raw?["text"] as? String == "Idee")
        #expect(raw?["kind"] as? String == "text")
        #expect(raw?["modifiedAt"] != nil)

        var moved = image
        moved.element.frame.x = 1500
        moved.modifiedAt = T.at(8)
        try store.saveBoardElement(moved, boardID: board.id)
        #expect(try store.loadBoardElements(board.id) == [text, moved])

        // Nicht lesbare und falsch benannte Dateien bleiben außen vor.
        let broken = store.paths.boardElement(UUID(), board.id), misnamed = store.paths.boardElement(UUID(), board.id)
        try storage.writeRaw("kaputt", to: broken)
        try storage.writeRaw("x", to: directory.appendingPathComponent("notiz.txt"))
        try storage.writeRaw(String(decoding: try StorageCoding.encode(text), as: UTF8.self), to: misnamed)
        #expect(try store.loadBoardElements(board.id) == [text, moved])

        // Anhänge: Solange sich ein Element nicht lesen lässt, sind seine Verweise unbekannt – nichts wird entfernt.
        let orphan = try store.addBoardAttachment(Data("alt".utf8), fileExtension: "png", boardID: board.id)
        #expect(try store.removeUnusedBoardAttachments(board.id).isEmpty, "ein nicht lesbares Element schützt alle Anhänge")
        #expect(try store.loadBoardAttachment(orphan, boardID: board.id) == Data("alt".utf8))
        try FileManager.default.removeItem(at: broken)
        store.files.invalidate()
        #expect(try store.removeUnusedBoardAttachments(board.id).isEmpty, "ebenso eine Datei, die nicht zu ihrem Namen passt")
        try FileManager.default.removeItem(at: misnamed)
        store.files.invalidate()
        // Was kein Bild mehr braucht, wird entfernt.
        #expect(try store.removeUnusedBoardAttachments(board.id) == [orphan])
        #expect(try store.loadBoardAttachment(name, boardID: board.id) == Data("bild".utf8))
        try store.removeBoardElement(moved.id, boardID: board.id)
        try store.removeBoardElement(UUID(), boardID: board.id)
        #expect(try store.loadBoardElements(board.id) == [text])
        #expect(try store.removeUnusedBoardAttachments(board.id) == [name])
        #expect(throws: (any Error).self) { try store.loadBoardAttachment(name, boardID: board.id) }

        #expect(try store.loadBoardPreview(board.id) == nil)
        try store.saveBoardPreview(Data("jpg".utf8), boardID: board.id)
        #expect(try store.loadBoardPreview(board.id) == Data("jpg".utf8))
        try store.removeBoardPreview(board.id)
        #expect(try store.loadBoardPreview(board.id) == nil)
        #expect(BoardElement.merged(text, moved) == moved && BoardElement.merged(moved, text) == moved)
        var same = text
        same.element.text = "anders"
        #expect(BoardElement.merged(text, same) == text, "bei gleichem Zeitpunkt bleibt die eigentliche Datei")
    }

    @Test("Konfliktkopien: Kacheln strichweise, Elemente und Beschreibung nach jüngerem Stand, Abgeleitetes entsteht neu")
    func conflicts() throws {
        let storage = TempStorage()
        let store = storage.store
        try store.prepare(now: T.at(0))
        let board = try store.createBoard(title: "Tafel", coverColorHex: "#333333", now: T.at(1))
        let resolver = ConflictResolver(store: store, mergeDrawings: Self.mergeLines)
        let tile = TileID(x: 0, y: 0), calm = TileID(x: 4, y: 4), fresh = TileID(x: -2, y: -2)
        try store.saveTile(Data("a\nb".utf8), summary: summary(0, 0, 100, 100, count: 2), boardID: board.id, tile: tile)
        try store.saveTileText("alt", layout: nil, boardID: board.id, tile: tile)
        try store.saveTile(Data("ruhig".utf8), summary: summary(4100, 4100, 10, 10), boardID: board.id, tile: calm)
        try store.saveTileText("ruhig", layout: nil, boardID: board.id, tile: calm)

        // Kachel mit Konfliktkopie der Zeichnung und der abgeleiteten Dateien.
        try storage.writeRaw("b\nc", to: store.paths.tile(board.id, tile).appendingPathComponent("zeichnung (Konfliktkopie).data"))
        try storage.writeRaw("{}", to: store.paths.tile(board.id, tile).appendingPathComponent("kachel 2.json"))
        try storage.writeRaw("neu", to: store.paths.tile(board.id, tile).appendingPathComponent("text-iPad.txt"))
        // Kachel, die es nur als Konfliktkopie gibt.
        try storage.writeRaw("nur", to: store.paths.tile(board.id, fresh).appendingPathComponent("zeichnung 2.data"))
        // Ruhige Kachel: nur eine Kopie des Texts.
        try storage.writeRaw("x", to: store.paths.tile(board.id, calm).appendingPathComponent("text 2.txt"))
        // Kopie, die sich nicht zusammenführen lässt.
        let stuck = TileID(x: 9, y: 9)
        try store.saveTile(Data("fest".utf8), summary: summary(9300, 9300, 10, 10), boardID: board.id, tile: stuck)
        try storage.writeRaw("kaputt", to: store.paths.tile(board.id, stuck).appendingPathComponent("zeichnung 2.data"))

        // Elemente: je Element der jüngere Stand.
        let old = BoardElement(element: .text(frame: PageFrame(x: 0, y: 0, width: 100, height: 40), text: "alt"), modifiedAt: T.at(2))
        var newer = old
        newer.element.text = "neu"
        newer.modifiedAt = T.at(7)
        try store.saveBoardElement(old, boardID: board.id)
        try storage.writeRaw(String(decoding: try StorageCoding.encode(newer), as: UTF8.self),
                         to: store.paths.boardElements(board.id).appendingPathComponent(old.id.uuidString + " 2.json"))
        let only = BoardElement(element: .text(frame: PageFrame(x: 50, y: 50, width: 100, height: 40), text: "nur als Kopie"), modifiedAt: T.at(3))
        try storage.writeRaw(String(decoding: try StorageCoding.encode(only), as: UTF8.self),
                         to: store.paths.boardElements(board.id).appendingPathComponent(only.id.uuidString + " (Konflikt).json"))
        try storage.writeRaw("kein JSON", to: store.paths.boardElements(board.id).appendingPathComponent(old.id.uuidString + " 3.json"))

        // Beschreibung und Vorschau.
        var renamed = board
        renamed.title = "Tafel vom iPad"
        renamed.modifiedAt = T.at(8)
        try storage.writeRaw(String(decoding: try StorageCoding.encode(renamed), as: UTF8.self),
                         to: store.paths.board(board.id).appendingPathComponent("flaeche 2.json"))
        try store.saveBoardPreview(Data("v".utf8), boardID: board.id)
        try storage.writeRaw("v2", to: store.paths.board(board.id).appendingPathComponent("vorschau 2.jpg"))

        let report = try resolver.resolveAll(now: T.at(20))
        #expect(report.unresolved == 2, "die kaputte Zeichnung und das unlesbare Element bleiben liegen")
        #expect(report.resolved == 9)

        #expect(try store.loadTileDrawing(boardID: board.id, tile: tile) == Data("a\nb\nc".utf8), "strichweise zusammengeführt")
        #expect(try store.loadTileText(boardID: board.id, tile: tile) == nil, "der Text der Kachel wird neu erkannt")
        #expect(store.loadTileSummary(boardID: board.id, tile: tile) == nil, "die Angaben entstehen beim nächsten Laden neu")
        #expect(try FileManager.default.contentsOfDirectory(atPath: store.paths.tile(board.id, tile).path) == ["zeichnung.data"])
        #expect(try store.loadTileDrawing(boardID: board.id, tile: fresh) == Data("nur".utf8), "die Kopie tritt an die Stelle der fehlenden Datei")
        #expect(try store.loadTileText(boardID: board.id, tile: calm) == "ruhig", "ohne geänderte Zeichnung bleibt der Text")
        #expect(store.loadTileSummary(boardID: board.id, tile: calm) != nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: store.paths.tile(board.id, calm).path).count == 3)
        #expect(try store.loadTileDrawing(boardID: board.id, tile: stuck) == Data("fest".utf8))
        #expect(FileManager.default.fileExists(atPath: store.paths.tile(board.id, stuck).appendingPathComponent("zeichnung 2.data").path))

        #expect(try store.loadBoardElements(board.id) == [only, newer])
        #expect(try store.loadNote(board.id).title == "Tafel vom iPad")
        #expect(try FileManager.default.contentsOfDirectory(atPath: store.paths.board(board.id).path).filter { $0.hasPrefix("vorschau") } == ["vorschau.jpg"])
        #expect(try store.loadBoardIndex(board.id).tiles.keys.sorted() == [fresh, tile, calm, stuck])

        // Ein zweiter Lauf findet außer den liegen gebliebenen Kopien nichts mehr.
        let again = try resolver.resolveAll(now: T.at(21))
        #expect(again.resolved == 0 && again.unresolved == 2)
    }
}
