//
//  ProviderTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//
//  Zweck: Prüft den Leseweg der Ablage gegen die Nachbildung eines
//  Dateianbieters. Zu jedem Fall, der auf echten Geräten gemessen wurde,
//  zeigt ein Test zuerst den Fehler des alten Lesewegs (Stufe „wie
//  bisher“) und dann das Verhalten mit Auffrischen. Dazu: kein Schreiben
//  bei unvollständigem Stand, geschütztes Schreiben gegen einen veralteten
//  lokalen Stand, `prepare` bei veralteter Wurzel, leere Fläche gegen noch
//  nicht geladene Fläche, Mindmap ohne geladene Knoten.
//
//  Abhängigkeiten: Foundation, Testing, SchreibwerkKern, TestSupport.
//

import Foundation
import Testing
@testable import SchreibwerkKern
import SchreibwerkKernTestSupport

/// Ein Gerät hinter der Nachbildung eines Dateianbieters und ein zweites Gerät, das „woanders“ schreibt.
final class ProviderStorage {
    /// Lokale Kopie des Geräts.
    let local = TempStorage()
    /// Ablage des anderen Geräts (steht für den Stand beim Anbieter).
    let remote = TempStorage()
    /// Nachbildung des Anbieters über der lokalen Kopie.
    let double: ProviderDouble
    /// Einstellungen des Lesewegs dieses Geräts.
    let settings = RefreshSettings(level: .coordinated, directoryDeadline: 1, fileDeadline: 1, maxAge: 0)
    /// Was vom anderen Gerät schon vorgemerkt wurde (Pfad → Inhalt).
    private var sent: [String: Data] = [:]

    /// Legt beide Geräte an.
    init() {
        double = ProviderDouble(root: local.root)
    }

    /// Ablage des Geräts mit der gewählten Stufe.
    ///
    /// - Parameter level: Stufe des Auffrischens; `nil` = laut Einstellungen.
    /// - Returns: Zugriff auf die lokale Kopie über die Nachbildung.
    func store(_ level: RefreshLevel? = nil) -> LibraryStore {
        if let level {
            settings.level = level
        }
        return LibraryStore(root: local.root, files: FileAccess(backend: double, settings: settings))
    }

    /// Ablage des anderen Geräts.
    var other: LibraryStore {
        remote.store
    }

    /// Merkt alles vor, was das andere Gerät seit dem letzten Aufruf geschrieben oder gelöscht hat.
    ///
    /// - Parameter isPlaceholder: `true`, wenn neue Dateien zunächst als Platzhalter erscheinen.
    func sync(isPlaceholder: Bool = false) {
        var current: [String: Data] = [:]
        let base = remote.root.standardizedFileURL.path
        let enumerator = FileManager.default.enumerator(at: remote.root, includingPropertiesForKeys: [.isRegularFileKey])
        while let url = enumerator?.nextObject() as? URL {
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true, let data = try? Data(contentsOf: url) {
                current[String(url.standardizedFileURL.path.dropFirst(base.count + 1))] = data
            }
        }
        for (path, data) in current.sorted(by: { $0.key < $1.key }) where sent[path] != data {
            double.remoteWrite(data, at: path, isPlaceholder: isPlaceholder)
        }
        for path in sent.keys.sorted() where current[path] == nil {
            double.remoteRemove(path)
        }
        sent = current
    }
}

@Suite("Leseweg gegen die Nachbildung eines Dateianbieters")
struct ProviderTests {
    /// Erwartet „noch nicht geladen“.
    ///
    /// - Parameter work: Zugriff, der scheitern muss.
    private func expectNotLoaded(_ work: () throws -> Void, _ comment: Comment? = nil) {
        do {
            try work()
            Issue.record("kein Fehler – erwartet war „noch nicht geladen“")
        } catch {
            #expect(StorageError.isNotLoaded(error), comment)
        }
    }

    @Test("Fall 1 – neues Notizbuch in einem bekannten Ordner: bisher unsichtbar, nach dem Auffrischen da")
    func newEntryInKnownFolder() throws {
        let both = ProviderStorage()
        try both.store().prepare(now: T.at(0))
        try both.other.prepare(now: T.at(0))
        let note = try both.other.createNote(kind: .notebook, title: "Vom iPhone", coverColorHex: "#378ADD", now: T.at(1))
        both.sync()
        #expect(try both.store(.plain).loadLibrary().notes.isEmpty, "der alte Leseweg zeigt die Notiz nicht – der gemessene Fehler")
        let before = try both.store(.plain).librarySweep().stamps
        #expect(before.isEmpty)
        #expect(try both.store(.coordinated).librarySweep().stamps.keys.sorted() == ["Notizen/" + note.id.uuidString], "die Prüfung bemerkt die neue Notiz")
        #expect(try both.store(.coordinated).loadLibrary().notes == [note])
        try both.store().saveFolder(LibraryFolder(name: "Ordner", colorHex: "#378ADD", createdAt: T.at(2), modifiedAt: T.at(2)))
        try both.store().files.createDirectory(both.store().paths.note(UUID()))
        let stamps = try both.store().librarySweep().stamps
        #expect(stamps.count == 3 && stamps.values.contains(FileStamp(modified: .distantPast, size: 0)), "ein Ordner ohne Beschreibung zählt mit")
    }

    @Test("Fall 2 – Inhalt in noch nie gelesenen Unterordnern: bisher leere Fläche, jetzt vollständig")
    func contentInUnreadFolders() throws {
        let both = ProviderStorage()
        try both.store().prepare(now: T.at(0))
        try both.other.prepare(now: T.at(0))
        let board = try both.other.createBoard(title: "Tafel", coverColorHex: "#378ADD", now: T.at(1))
        let tile = TileID(x: 0, y: 0)
        let summary = TileSummary(bounds: PageFrame(x: 1, y: 2, width: 30, height: 40), strokeCount: 3)
        try both.other.saveTile(Data([1, 2, 3]), summary: summary, boardID: board.id, tile: tile)
        both.sync()
        #expect(try both.store(.coordinated).loadLibrary().notes == [board], "die Fläche selbst ist bekannt")
        #expect(try both.store(.plain).boardTileIDs(board.id).isEmpty, "der alte Leseweg zeigt eine leere Fläche – der gemessene Fehler")
        let store = both.store(.coordinated)
        #expect(try store.boardTileIDs(board.id) == [tile])
        #expect(try store.loadBoardIndex(board.id).tiles == [tile: summary])
        #expect(try store.loadTileDrawing(boardID: board.id, tile: tile) == Data([1, 2, 3]))
    }

    @Test("Fall 3 – geänderte, schon geladene Datei: bisher der alte Stand, jetzt der neue")
    func changedLoadedFile() throws {
        let both = ProviderStorage()
        try both.other.prepare(now: T.at(0))
        let note = try both.other.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        let page = note.pageIDs[0]
        try both.other.saveDrawing(Data([1]), noteID: note.id, pageID: page)
        both.sync()
        both.double.deliverAll()
        #expect(try both.store(.coordinated).loadDrawing(noteID: note.id, pageID: page) == Data([1]))
        try both.other.saveDrawing(Data([1, 2]), noteID: note.id, pageID: page)
        both.sync()
        #expect(try both.store(.plain).loadDrawing(noteID: note.id, pageID: page) == Data([1]), "der alte Leseweg bleibt beim alten Stand")
        #expect(try both.store(.plain).noteStamps(note.id) == both.store(.plain).noteStamps(note.id))
        let before = try both.store(.plain).noteStamps(note.id)
        let store = both.store(.coordinated)
        #expect(try store.noteStamps(note.id) != before, "die Prüfung in Abständen bemerkt die Änderung")
        #expect(try store.loadDrawing(noteID: note.id, pageID: page) == Data([1, 2]))
    }

    @Test("Stufen: Der Anbieter reagiert erst ab seiner Stufe; darunter bleibt die Sicht veraltet")
    func levels() throws {
        let both = ProviderStorage()
        try both.store().prepare(now: T.at(0))
        try both.other.prepare(now: T.at(0))
        both.double.respondsFrom = .requested
        _ = try both.other.createNote(kind: .notebook, title: "A", coverColorHex: "#378ADD", now: T.at(1))
        both.sync()
        for level in [RefreshLevel.plain, .coordinated, .presented] {
            #expect(try both.store(level).loadLibrary().notes.isEmpty)
        }
        #expect(try both.store(.requested).loadLibrary().notes.count == 1)
        #expect(RefreshLevel.highest == .reopened)
        #expect(RefreshLevel.plain < .coordinated)
        #expect(both.double.respondsFrom == .requested)
    }

    @Test("Auffrischen bleibt aus oder überschreitet die Frist: noch nicht geladen statt leer")
    func refreshMissing() throws {
        let both = ProviderStorage()
        try both.store().prepare(now: T.at(0))
        let store = both.store()
        both.double.refreshArrives = false
        #expect(!both.double.refreshArrives)
        expectNotLoaded({ _ = try store.loadLibrary() }, "eine Bibliothek, die sich nicht auffrischen lässt, ist nicht leer")
        expectNotLoaded { _ = try store.prepare(now: T.at(1)) }
        #expect(store.files.state(store.paths.marker) == .pending)
        both.double.refreshArrives = true
        both.double.refreshDelay = 5
        #expect(both.double.refreshDelay == 5)
        expectNotLoaded { _ = try store.loadLibrary() }
        both.double.refreshDelay = 0.5
        #expect(try store.loadLibrary().notes.isEmpty, "innerhalb der Frist gilt die Antwort")
        #expect(store.files.state(store.paths.marker) == .present)
        #expect(store.files.state(store.paths.root.appendingPathComponent("gibt-es-nicht")) == .missing)
    }

    @Test("prepare bei veralteter Wurzel: bisher eine zweite Kennzeichnung, jetzt die vorhandene")
    func prepareWithStaleRoot() throws {
        let both = ProviderStorage()
        let marker = try both.other.prepare(now: T.at(0))
        both.sync()
        let old = ProviderStorage()
        try old.other.prepare(now: T.at(0))
        old.sync()
        #expect(try old.store(.plain).prepare(now: T.at(50)).createdAt == T.at(50), "der alte Leseweg legt eine eigene Kennzeichnung an")
        #expect(try both.store(.coordinated).prepare(now: T.at(50)) == marker)
        #expect(both.store().isInitialized)
        let unreachable = ProviderStorage()
        unreachable.double.refreshArrives = false
        expectNotLoaded { _ = try unreachable.store().prepare(now: T.at(1)) }
        #expect((try? FileManager.default.contentsOfDirectory(atPath: unreachable.local.root.path)) == [], "nichts angelegt")
        #expect(!unreachable.store().isInitialized)
    }

    @Test("Geschütztes Schreiben gegen einen veralteten lokalen Stand: bisher überschrieben, jetzt erkannt")
    func guardedWriteAgainstStaleCopy() throws {
        /// Stellt her: Beide Geräte kennen Stand 1, das andere hat inzwischen Stand 2 geschrieben.
        func prepared() throws -> (ProviderStorage, NoteMetadata, UUID, PageMetadata) {
            let both = ProviderStorage()
            try both.other.prepare(now: T.at(0))
            let note = try both.other.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
            let page = try both.other.loadPage(noteID: note.id, pageID: note.pageIDs[0])
            try both.other.saveDrawing(Data([1]), noteID: note.id, pageID: page.id)
            both.sync()
            both.double.deliverAll()
            try both.other.saveDrawing(Data([2, 2]), noteID: note.id, pageID: page.id)
            var changed = page
            changed.modifiedAt = T.at(9)
            try both.other.savePage(changed, noteID: note.id)
            both.sync()
            return (both, note, page.id, page)
        }
        let (old, oldNote, oldPage, oldMeta) = try prepared()
        let stale = old.store(.plain)
        let stamp = stale.files.stamp(stale.paths.pageItem(StoragePaths.drawingFile, oldNote.id, oldPage))
        let overwritten = try stale.saveDrawing(Data([3]), replacing: Data([1]), knownStamp: stamp, noteID: oldNote.id, pageID: oldPage)
        if case .written = overwritten {} else {
            Issue.record("der alte Leseweg hätte den fremden Stand überschrieben")
        }
        #expect(try stale.savePage(oldMeta, replacing: oldMeta, noteID: oldNote.id) == .written)

        let (both, note, page, meta) = try prepared()
        let store = both.store(.coordinated)
        let known = store.files.stamp(store.paths.pageItem(StoragePaths.drawingFile, note.id, page))
        #expect(try store.saveDrawing(Data([3]), replacing: Data([1]), knownStamp: known, noteID: note.id, pageID: page)
            == .changedElsewhere(Data([2, 2])))
        var remote = meta
        remote.modifiedAt = T.at(9)
        #expect(try store.savePage(meta, replacing: meta, noteID: note.id) == .changedElsewhere(remote))
    }

    @Test("Kein Schreiben bei unvollständigem Stand: Notiz ohne angekommene Seiten bekommt keine neue Seite")
    func noWriteOnIncompleteNote() throws {
        let both = ProviderStorage()
        try both.other.prepare(now: T.at(0))
        let note = try both.other.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        both.double.remoteWrite(try Data(contentsOf: both.other.paths.noteFile(note.id)), at: "Notizen/\(note.id.uuidString)/notiz.json")
        let store = both.store()
        #expect(try store.loadNote(note.id) == note)
        #expect(try store.existingPageIDs(of: note).isEmpty)
        expectNotLoaded({ _ = try store.loadedPageIDs(of: note) }, "die Notiz nennt eine Seite, die noch nicht da ist")
        both.sync()
        both.double.downloadDelay = 9
        #expect(both.double.downloadDelay == 9)
        both.double.remoteWrite(Data([7]), at: "Notizen/\(note.id.uuidString)/Seiten/\(note.pageIDs[0].uuidString)/zeichnung.data", isPlaceholder: true)
        #expect(try store.loadedPageIDs(of: note) == note.pageIDs)
        let drawing = store.paths.pageItem(StoragePaths.drawingFile, note.id, note.pageIDs[0])
        expectNotLoaded { _ = try store.loadDrawing(noteID: note.id, pageID: note.pageIDs[0]) }
        #expect(store.files.state(drawing) == .pending, "ein Platzhalter ist noch nicht geladen")
        expectNotLoaded { _ = try store.diskState(noteID: note.id, pageID: note.pageIDs[0]) }
        expectNotLoaded { _ = try store.needsPreview(noteID: note.id, pageID: note.pageIDs[0]) }
        #expect(store.pagesNeedingPreview(of: note).isEmpty, "für eine nicht geladene Seite wird kein Vorschaubild gezeichnet")
        expectNotLoaded { _ = try store.duplicatePage(noteID: note.id, pageID: note.pageIDs[0], now: T.at(5)) }
        expectNotLoaded { _ = try store.duplicateNote(note.id, title: "Kopie", now: T.at(5)) }
        both.double.downloadDelay = 0
        #expect(try store.loadDrawing(noteID: note.id, pageID: note.pageIDs[0]) == Data([7]), "beim koordinierten Lesen kommt der Inhalt")
        #expect(store.files.state(drawing) == .present)
        #expect(try store.pagesNeedingRecognition(of: note) == note.pageIDs)
    }

    @Test("Bibliothek: Eintrag mit noch nicht geladener Beschreibung steht als „noch nicht geladen“, nicht als unlesbar")
    func pendingLibraryEntries() throws {
        let both = ProviderStorage()
        try both.store().prepare(now: T.at(0))
        try both.other.prepare(now: T.at(0))
        let note = try both.other.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        let board = try both.other.createBoard(title: "Tafel", coverColorHex: "#378ADD", now: T.at(1))
        both.sync(isPlaceholder: true)
        both.double.downloadDelay = 9
        let store = both.store()
        let contents = try store.loadLibrary()
        #expect(contents.notes.isEmpty)
        #expect(contents.unreadable.isEmpty)
        #expect(Set(contents.pending) == [PendingEntry(id: note.id, isBoard: false), PendingEntry(id: board.id, isBoard: true)])
        #expect(contents.pending.first.map { $0.id == note.id || $0.id == board.id } == true)
        #expect(store.isBoard(board.id))
        both.double.downloadDelay = 0
        #expect(Set(try store.loadLibrary().notes.map(\.id)) == [note.id, board.id])
    }

    @Test("Leere Fläche gegen noch nicht geladene Fläche; Mindmap ohne geladene Knoten")
    func emptyAgainstPendingBoard() throws {
        let both = ProviderStorage()
        try both.store().prepare(now: T.at(0))
        try both.other.prepare(now: T.at(0))
        let empty = try both.other.createBoard(title: "Leer", coverColorHex: "#378ADD", now: T.at(1))
        let map = try both.other.createMindmap(title: "Thema", coverColorHex: "#378ADD", now: T.at(1))
        let child = MindNode(parentID: map.id, text: "Ast", modifiedAt: T.at(2))
        try both.other.saveMindNode(child, boardID: map.id)
        let element = BoardElement(element: .text(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), text: "Hallo"), modifiedAt: T.at(2))
        try both.other.saveBoardElement(element, boardID: map.id)
        try both.other.saveTile(Data([1]), summary: TileSummary(bounds: PageFrame(x: 0, y: 0, width: 1, height: 1), strokeCount: 1), boardID: map.id, tile: TileID(x: 0, y: 0))
        both.sync()
        let store = both.store()
        #expect(try store.loadLibrary().notes.count == 2)
        #expect(try store.loadBoardIndex(empty.id).tiles.isEmpty, "eine wirklich leere Fläche ist leer")
        #expect(try store.loadBoardElements(empty.id).isEmpty)
        #expect(try both.store(.plain).loadMindNodes(map.id).isEmpty, "der alte Leseweg sähe eine Mindmap ohne Knoten")
        #expect(try both.store(.coordinated).loadMindTree(map, now: T.at(3)).nodes.count == 2)

        both.double.refreshArrives = false
        expectNotLoaded({ _ = try store.loadBoardIndex(map.id) }, "nicht auffrischbar heißt nicht leer")
        expectNotLoaded { _ = try store.loadMindTree(map, now: T.at(3)) }
        expectNotLoaded { _ = try store.loadBoardElements(map.id) }
        expectNotLoaded { _ = try store.tilesNeedingText(map.id) }
        both.double.refreshArrives = true

        var changed = child
        changed.text = "Ast, geändert"
        changed.modifiedAt = T.at(4)
        try both.other.saveMindNode(changed, boardID: map.id)
        var moved = element
        moved.modifiedAt = T.at(4)
        try both.other.saveBoardElement(moved, boardID: map.id)
        try both.other.saveTile(Data([1, 1]), summary: TileSummary(bounds: PageFrame(x: 0, y: 0, width: 2, height: 2), strokeCount: 2), boardID: map.id, tile: TileID(x: 0, y: 0))
        both.sync(isPlaceholder: true)
        both.double.downloadDelay = 9
        expectNotLoaded({ _ = try store.loadMindTree(map, now: T.at(5)) }, "Knoten als Platzhalter: nicht der alte und nicht kein Stand")
        expectNotLoaded { _ = try store.loadBoardElements(map.id) }
        expectNotLoaded { _ = try store.loadBoardIndex(map.id) }
        #expect(store.loadTileSummary(boardID: map.id, tile: TileID(x: 0, y: 0)) == nil)
        both.double.downloadDelay = 0
        #expect(try store.loadMindTree(map, now: T.at(5)).node(child.id)?.text == "Ast, geändert")
        #expect(try store.loadBoardElements(map.id) == [moved])
        #expect(try store.tilesNeedingText(map.id) == [TileID(x: 0, y: 0)])
    }

    @Test("Übungsstand und Konfliktkopien: Noch nicht Geladenes wird nicht überschrieben")
    func practiceAndConflicts() throws {
        let both = ProviderStorage()
        try both.store().prepare(now: T.at(0))
        try both.other.prepare(now: T.at(0))
        _ = try both.other.markPracticed("kreis", now: T.at(1))
        let note = try both.other.createNote(kind: .notebook, title: "Fern", coverColorHex: "#378ADD", now: T.at(1))
        both.sync(isPlaceholder: true)
        both.double.downloadDelay = 9
        let store = both.store()
        expectNotLoaded { _ = try store.loadPractice() }
        expectNotLoaded({ _ = try store.markPracticed("kreis", now: T.at(2)) }, "sonst ginge der Stand des anderen Geräts verloren")
        #expect(store.loadPractice("kreis") == SketchPractice(templateID: "kreis"))
        var copy = note
        copy.title = "Kopie"
        let copyURL = store.paths.note(note.id).appendingPathComponent("notiz (Konfliktkopie).json")
        _ = try store.loadLibrary()
        try store.files.write(try StorageCoding.encode(copy), to: copyURL)
        let resolver = ConflictResolver(store: store) { primary, _ in primary }
        expectNotLoaded({ _ = try resolver.resolveCopies(of: note.id) }, "die Kopie darf den nicht geladenen Stand nicht ersetzen")
        #expect(store.files.exists(copyURL))
        both.double.downloadDelay = 0
        #expect(try store.loadPractice()["kreis"]?.isPracticed == true)
        #expect(try store.markPracticed("kreis", now: T.at(3)).isPracticed)
        #expect(try resolver.resolveCopies(of: note.id).resolved == 1)
        #expect(try store.storedPractice("stern") == nil)
    }

    @Test("Ordnerwechsel kopiert nur vollständig Geladenes")
    func copyLibraryNeedsLoadedSource() throws {
        let both = ProviderStorage()
        try both.store().prepare(now: T.at(0))
        try both.other.prepare(now: T.at(0))
        let note = try both.other.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        both.sync(isPlaceholder: true)
        both.double.downloadDelay = 9
        let target = TempStorage()
        expectNotLoaded { _ = try both.store().copyLibrary(to: target.store, now: T.at(2)) }
        #expect(try target.store.loadLibrary().notes.isEmpty)
        both.double.downloadDelay = 0
        #expect(try both.store().copyLibrary(to: target.store, now: T.at(2)) == 1)
        #expect(try target.store.loadLibrary().notes == [note])
        #expect(try target.store.loadedPageIDs(of: note) == note.pageIDs)
    }

    @Test("Woanders Gelöschtes verschwindet nach dem Auffrischen; lokales Schreiben hebt einen Platzhalter auf")
    func removalAndLocalWrite() throws {
        let both = ProviderStorage()
        try both.store().prepare(now: T.at(0))
        try both.other.prepare(now: T.at(0))
        let note = try both.other.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        both.sync(isPlaceholder: true)
        let store = both.store()
        _ = try store.loadLibrary()
        try store.saveNote(note)
        #expect(store.files.state(store.paths.noteFile(note.id)) == .present)
        try both.other.deleteNote(note.id)
        both.sync()
        #expect(try store.loadLibrary().pending == [PendingEntry(id: note.id, isBoard: false)], "der leere Ordner ist noch da")
        both.double.remoteRemove("Notizen/\(note.id.uuidString)")
        #expect(try store.loadLibrary().pending.isEmpty)
        #expect(try store.loadLibrary().notes.isEmpty)
        #expect(both.double.refreshCount("Notizen") >= 2)
        #expect(both.double.refreshCount("gibt-es-nicht") == 0)
    }
}

@Suite("Dateizugriff: Regeln des Lesewegs")
struct ReadPathTests {
    @Test("Auflisten, Zustände, Stände und Höchstalter")
    func listingAndStamps() throws {
        let temp = TempStorage()
        let double = ProviderDouble(root: temp.root)
        let settings = RefreshSettings(level: .coordinated, maxAge: 60)
        let files = FileAccess(backend: double, settings: settings).rooted(at: temp.root)
        let directory = temp.root.appendingPathComponent("a/b", isDirectory: true)
        #expect(try files.listing(of: directory) == nil, "ein Ordner, den der Ordner darüber nicht nennt, fehlt")
        #expect(try files.entryNames(in: directory).isEmpty)
        try files.write(Data([1, 2]), to: directory.appendingPathComponent("x.txt"))
        try files.write(Data([3]), to: directory.appendingPathComponent("tief/y.txt"))
        try temp.writeRaw("v", to: directory.appendingPathComponent(".versteckt"))
        #expect(try files.entryNames(in: directory) == ["tief", "x.txt"])
        #expect(try files.isPresent(directory.appendingPathComponent("x.txt")))
        #expect(try !files.isPresent(directory.appendingPathComponent("z.txt")))
        #expect(try files.entry(directory.appendingPathComponent("tief"))?.isDirectory == true)
        #expect(try files.stamps(under: temp.root.appendingPathComponent("a")).keys.sorted() == ["b/tief/y.txt", "b/x.txt"])
        #expect(try files.stamps(under: directory, skipping: ["tief"]).keys.sorted() == ["x.txt"])
        #expect(try files.stamps(under: temp.root.appendingPathComponent("fehlt")).isEmpty)
        #expect(try files.freshStamp(directory.appendingPathComponent("x.txt"))?.size == 2)
        #expect(files.stamp(directory.appendingPathComponent("x.txt"))?.size == 2)
        #expect(files.modificationDate(directory.appendingPathComponent("x.txt")) != nil)
        #expect(files.modificationDate(directory.appendingPathComponent("z.txt")) == nil)
        #expect(try files.readIfPresent(directory.appendingPathComponent("z.txt")) == nil)
        #expect(throws: StorageError.notFound("z.txt")) { try files.read(directory.appendingPathComponent("z.txt")) }
        try files.ensureLoaded(temp.root)

        let count = double.refreshCount("a/b")
        _ = try files.listing(of: directory)
        #expect(double.refreshCount("a/b") == count, "innerhalb des Höchstalters wird nicht erneut aufgefrischt")
        _ = try files.listing(of: directory, maxAge: 0)
        #expect(double.refreshCount("a/b") == count + 1)
        files.invalidate()
        _ = try files.listing(of: directory)
        #expect(double.refreshCount("a/b") == count + 2)
        settings.maxAge = 0
        #expect(settings.maxAge == 0)
        _ = try files.listing(of: directory)
        #expect(double.refreshCount("a/b") == count + 3)

        try files.copy(from: directory, to: temp.root.appendingPathComponent("c/kopie"))
        #expect(try files.entryNames(in: temp.root.appendingPathComponent("c/kopie")) == ["tief", "x.txt"])
        #expect(throws: StorageError.notFound("nichts")) { try files.copy(from: temp.root.appendingPathComponent("nichts"), to: directory) }
        try files.setModificationDate(T.at(5), of: directory.appendingPathComponent("x.txt"))
        #expect(files.stamp(directory.appendingPathComponent("x.txt"))?.modified == T.at(5))
        try files.remove(directory)
        try files.remove(directory)
        #expect(!files.exists(directory))
        let outside = FileAccess(backend: double, settings: settings)
        #expect(try outside.listing(of: temp.root.appendingPathComponent("c"))?.map(\.name) == ["kopie"], "ohne Wurzel nur der Ordner selbst")
        settings.directoryDeadline = 3
        settings.fileDeadline = 4
        #expect(settings.directoryDeadline == 3 && settings.fileDeadline == 4)
    }

    @Test("Echtes Dateisystem: alle Stufen, Fristen, fehlende und vorhandene Einträge")
    func diskBackend() throws {
        let temp = TempStorage()
        let reopened = Counter()
        let hints = FolderHints(limit: 2)
        let backend = DiskBackend(hints: hints) { reopened.add() }
        try temp.writeRaw("eins", to: temp.root.appendingPathComponent("ordner/a.txt"))
        let directory = temp.root.appendingPathComponent("ordner", isDirectory: true)
        for level in RefreshLevel.allCases {
            #expect(backend.refresh(directory, level: level, deadline: 5) == .done)
            let files = FileAccess(backend: backend, settings: RefreshSettings(level: level, maxAge: 0)).rooted(at: temp.root)
            #expect(try files.entryNames(in: directory) == ["a.txt"])
            #expect(try files.read(directory.appendingPathComponent("a.txt")) == Data("eins".utf8))
            #expect(try files.readIfPresent(directory.appendingPathComponent("b.txt")) == nil)
        }
        #expect(reopened.value >= 1, "Stufe 4 beginnt den Zugriff auf den Ordner neu")
        #expect(backend.refresh(temp.root.appendingPathComponent("fehlt"), level: .highest, deadline: 5) == .done)
        #expect(backend.entries(in: temp.root.appendingPathComponent("fehlt")) == nil)
        #expect(backend.entry(temp.root.appendingPathComponent("fehlt")) == nil)
        #expect(backend.entry(directory.appendingPathComponent("a.txt"))?.isPlaceholder == false)
        #expect(!DiskBackend.isDataless(temp.root.appendingPathComponent("fehlt").path))
        #expect(throws: StorageError.notFound("b.txt")) { try backend.read(directory.appendingPathComponent("b.txt"), deadline: 5) }
        #expect(throws: (any Error).self) { try backend.read(directory, deadline: 5) }
        #expect(DiskBackend.isMissing(NSError(domain: NSPOSIXErrorDomain, code: Int(ENOENT))))
        #expect(!DiskBackend.isMissing(NSError(domain: NSPOSIXErrorDomain, code: Int(EIO))))
        #expect(!DiskBackend.isMissing(NSError(domain: NSCocoaErrorDomain, code: NSFileReadCorruptFileError)))

        let slow = DiskBackend.coordinatedRead(directory, deadline: 0.05) { _ -> Bool in
            Thread.sleep(forTimeInterval: 0.4)
            return true
        }
        if case .timedOut = slow {} else {
            Issue.record("ein Zugriff über der Frist endet mit dem Ablauf der Frist")
        }
        #expect(throws: (any Error).self) {
            try DiskBackend.coordinatedWrite(directory.appendingPathComponent("a.txt"), options: []) { _ in throw StorageError.invalid("x") }
        }
        try backend.copy(from: directory, to: temp.root.appendingPathComponent("kopie"))
        #expect(backend.entries(in: temp.root.appendingPathComponent("kopie"))?.map(\.name) == ["a.txt"])
        #expect(throws: (any Error).self) { try backend.copy(from: directory, to: temp.root.appendingPathComponent("kopie")) }
    }

    @Test("Beobachter der Ordner: Höchstzahl, Hintergrund und Vordergrund")
    func folderHints() throws {
        let temp = TempStorage()
        let hints = FolderHints(limit: 2)
        let first = temp.root.appendingPathComponent("eins", isDirectory: true)
        let second = temp.root.appendingPathComponent("zwei", isDirectory: true)
        let third = temp.root.appendingPathComponent("drei", isDirectory: true)
        for directory in [first, second, third] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let presenter = try #require(hints.present(first) as? FolderHints.Presenter)
        #expect(hints.present(first) === presenter, "derselbe Ordner behält seinen Beobachter")
        #expect(hints.present(second) != nil)
        #expect(hints.present(third) != nil)
        #expect(hints.count == 2, "der am längsten nicht gebrauchte Beobachter geht")
        hints.suspend()
        #expect(hints.present(first) == nil, "im Hintergrund wird kein Beobachter angemeldet")
        hints.resume()
        hints.resume()
        #expect(hints.present(first) != nil)
        #expect(FolderHints.shared.limit == 48)
    }
}

/// Zähler, der von mehreren Threads aus erhöht werden kann.
final class Counter: @unchecked Sendable {
    /// Sperre für den Stand.
    private let lock = NSLock()
    /// Stand.
    private var count = 0

    /// Erhöht den Zähler um eins.
    func add() {
        lock.withLock { count += 1 }
    }

    /// Stand des Zählers.
    var value: Int {
        lock.withLock { count }
    }
}

/// Uhr, die sich in Tests stellen lässt.
final class TestClock: @unchecked Sendable {
    /// Sperre für die Zeit.
    private let lock = NSLock()
    /// Aktuelle Zeit.
    private var current: Date

    /// Legt die Uhr an.
    ///
    /// - Parameter start: Anfangszeit.
    init(_ start: Date) {
        current = start
    }

    /// Aktuelle Zeit.
    var now: Date {
        lock.withLock { current }
    }

    /// Stellt die Uhr vor.
    ///
    /// - Parameter seconds: Sekunden.
    func advance(_ seconds: TimeInterval) {
        lock.withLock { current = current.addingTimeInterval(seconds) }
    }
}

@Suite("Abgleichprotokoll und Abgleichprüfung")
struct SyncLogTests {
    /// Angaben zu einem Testgerät.
    ///
    /// - Parameter id: Kennung.
    /// - Returns: Angaben mit festen Werten.
    private func device(_ id: String) -> SyncDevice {
        SyncDevice(id: id, model: "iPad", system: "27.2", version: "0.3", build: "11")
    }

    @Test("Protokoll: eine Datei je Tag mit Kopf, ausgeschaltet bleibt es leer, Altes wird abgeräumt")
    func logFiles() throws {
        let temp = TempStorage()
        let clock = TestClock(T.at(0))
        let log = SyncLog(root: temp.root, device: device("iPad-A"), isEnabled: false) { clock.now }
        log.record(SyncEvent(kind: "auffrischen", path: "Notizen"))
        log.flush()
        #expect(!FileManager.default.fileExists(atPath: log.directory.path), "ausgeschaltet wird nichts geschrieben")
        log.isEnabled = true
        #expect(log.isEnabled)
        log.record(SyncEvent(kind: "auffrischen", path: "Notizen", level: 3, before: ["a"], after: ["a", "b"], milliseconds: 12, result: "geändert"))
        log.decision("zusammengeführt", at: temp.root.appendingPathComponent("Notizen/x/zeichnung.data"), detail: "3 Striche")
        #expect(!FileManager.default.fileExists(atPath: log.deviceDirectory.path), "geschrieben wird gebündelt")
        clock.advance(86400)
        log.record(SyncEvent(kind: "lesen", path: "Notizen/x/notiz.json", result: "gelesen"))
        let days = try FileManager.default.contentsOfDirectory(atPath: log.deviceDirectory.path).sorted()
        #expect(days == ["2026-01-01.log", "2026-01-02.log"], "nach der Frist schreibt das Aufnehmen selbst")
        let first = SyncLog.read(log.deviceDirectory.appendingPathComponent(days[0]))
        #expect(first.device == device("iPad-A"))
        #expect(first.events.map(\.kind) == ["auffrischen", "entscheidung"])
        #expect(first.events[0].after == ["a", "b"] && first.events[0].level == 3 && first.events[0].milliseconds == 12)
        #expect(first.events[0].time == "2026-01-01T00:00:00.000Z")
        #expect(first.events[1].path == "Notizen/x/zeichnung.data" && first.events[1].result == "zusammengeführt")
        log.record(SyncEvent(kind: "lesen", path: "y"))
        log.flush()
        #expect(SyncLog.read(log.deviceDirectory.appendingPathComponent(days[1])).events.count == 2, "angehängt, nicht ersetzt")
        #expect(SyncLog.read(temp.root.appendingPathComponent("fehlt.log")).events.isEmpty)

        #expect(log.relativePath(temp.root) == ".")
        #expect(log.relativePath(URL(fileURLWithPath: "/anderswo/datei.txt")) == "datei.txt")
        #expect(log.isOwn(log.deviceDirectory) && log.isOwn(log.deviceDirectory.appendingPathComponent("x.log")))
        #expect(!log.isOwn(log.directory.appendingPathComponent("Proben")))
        clock.advance(Double(SyncLog.keptDays) * 86400)
        #expect(log.cleanUp() == ["2026-01-01.log"])
        #expect(log.cleanUp().isEmpty)
        #expect(SyncEvent.describe(nil) == nil)
        #expect(SyncEvent.describe([
            FileEntry(name: "o", isDirectory: true), FileEntry(name: "p", stamp: FileStamp(modified: T.at(0), size: 0), isPlaceholder: true),
            FileEntry(name: "d", stamp: FileStamp(modified: T.at(0), size: 7)),
        ]) == ["o | Ordner", "p | Platzhalter | 2026-01-01T00:00:00.000Z | 0", "d | Datei | 2026-01-01T00:00:00.000Z | 7"])
    }

    @Test("Der Leseweg hält fest, was er beim Auffrischen und Lesen gesehen hat")
    func accessIsLogged() throws {
        let both = ProviderStorage()
        let log = SyncLog(root: both.local.root, device: device("iPhone-B"), isEnabled: true)
        let clock = TestClock(T.at(0))
        let files = FileAccess(backend: both.double, settings: both.settings, log: log, now: { clock.now })
        let store = LibraryStore(root: both.local.root, files: files)
        try store.prepare(now: T.at(0))
        try both.other.prepare(now: T.at(0))
        let note = try both.other.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: T.at(1))
        both.sync(isPlaceholder: true)
        _ = try store.loadLibrary()
        clock.advance(5)
        _ = try store.loadLibrary()
        clock.advance(5)
        _ = try store.loadLibrary()
        clock.advance(FileAccess.unchangedLogInterval)
        _ = try store.loadLibrary()
        both.double.refreshArrives = false
        _ = try? store.loadLibrary()
        both.double.refreshArrives = true
        both.double.downloadDelay = 9
        both.double.remoteWrite(Data([1]), at: "Notizen/\(note.id.uuidString)/Seiten/\(note.pageIDs[0].uuidString)/zeichnung.data", isPlaceholder: true)
        _ = try? store.loadDrawing(noteID: note.id, pageID: note.pageIDs[0])
        log.flush()
        let file = try #require(try FileManager.default.contentsOfDirectory(atPath: log.deviceDirectory.path).first)
        let events = SyncLog.read(log.deviceDirectory.appendingPathComponent(file)).events
        let refreshed = events.filter { $0.kind == "auffrischen" && $0.path == "Notizen" }
        #expect(refreshed.contains { $0.result == "geändert" && $0.after?.count == 1 && $0.level == 1 }, "die neue Notiz steht mit vorher und nachher im Protokoll")
        #expect(refreshed.filter { $0.result == "unverändert" }.count == 1, "Unverändertes wird nicht bei jedem Durchgang wiederholt, aber einmal je Minute festgehalten")
        #expect(events.contains { $0.kind == "auffrischen" && $0.result == "noch nicht geladen" && $0.detail != nil })
        #expect(events.contains { $0.kind == "lesen" && $0.path == "Notizen/\(note.id.uuidString)/notiz.json" && $0.result == "gelesen" })
        #expect(events.contains { $0.kind == "lesen" && $0.result == "noch nicht geladen" && ($0.path ?? "").hasSuffix("zeichnung.data") })
        #expect(!events.contains { ($0.path ?? "").hasPrefix("Protokoll/iPhone-B") }, "das Protokoll hält sich nicht selbst fest")
    }

    @Test("Abgleichprüfung: Probe schreiben, Proben des anderen Geräts suchen, erste Stufe je Fall")
    func probe() throws {
        let both = ProviderStorage()
        both.double.respondsFrom = .presented
        let ownLog = SyncLog(root: both.local.root, device: device("iPad-A"), isEnabled: true)
        let own = SyncProbe(files: FileAccess(backend: both.double, settings: both.settings).rooted(at: both.local.root), log: ownLog)
        let otherLog = SyncLog(root: both.remote.root, device: device("iPhone-B"), isEnabled: true)
        let other = SyncProbe(files: FileAccess().rooted(at: both.remote.root), log: otherLog)
        #expect(own.search().isEmpty, "ohne Proben gibt es nichts zu finden")
        #expect(try own.write(now: T.at(1)) == 1)
        #expect(try other.write(now: T.at(2)) == 1)
        both.sync()
        let first = own.search()
        #expect(first == [ProbeFinding(device: "iPhone-B", counter: 1, folder: .presented, file: .presented, deep: .presented, changed: .presented)])
        #expect(first.first?.id == "iPhone-B")
        #expect(try other.write(now: T.at(3)) == 2)
        both.sync()
        both.double.respondsFrom = .coordinated
        #expect(own.search() == [ProbeFinding(device: "iPhone-B", counter: 2, folder: .coordinated, file: .coordinated, deep: .coordinated, changed: .coordinated)])
        #expect(own.search(levels: [.plain]) == [ProbeFinding(device: "iPhone-B", counter: 2, folder: .plain, file: .plain, deep: .plain, changed: .plain)])
        #expect(try own.write(now: T.at(4)) == 2, "der eigene Zähler zählt weiter")
        #expect(SyncProbe.counter(in: nil) == 0 && SyncProbe.counter(in: Data("x".utf8)) == 0)

        try other.write(now: T.at(5))
        both.sync()
        both.double.refreshArrives = false
        #expect(own.search() == [ProbeFinding(device: "iPhone-B", counter: 2, folder: .plain, file: .plain, deep: .plain, changed: .plain)], "nur der alte Stand ist zu sehen")
        let file = try #require(try FileManager.default.contentsOfDirectory(atPath: ownLog.deviceDirectory.path).first)
        let events = SyncLog.read(ownLog.deviceDirectory.appendingPathComponent(file)).events
        #expect(events.contains { $0.kind == "probe-schreiben" && $0.detail == "Zähler 1" })
        #expect(events.filter { $0.kind == "proben-suchen" }.count >= RefreshLevel.allCases.count)
        #expect(events.contains { $0.kind == "proben-ergebnis" && ($0.detail ?? "").contains("neuer Ordner: Stufe 2") })
        #expect(events.contains { $0.kind == "proben-suchen" && $0.result == "nichts gesehen" })
    }

    @Test("Abgleichprüfung: Was ein Auffrischen erst verzögert bringt, zeigt die Nachschau mit der Wartezeit (Testabend)")
    func probeFollowUp() throws {
        let both = ProviderStorage()
        both.double.respondsFrom = .coordinated
        let ownLog = SyncLog(root: both.local.root, device: device("iPad-A"), isEnabled: true)
        let own = SyncProbe(files: FileAccess(backend: both.double, settings: both.settings).rooted(at: both.local.root), log: ownLog)
        let other = SyncProbe(
            files: FileAccess().rooted(at: both.remote.root), log: SyncLog(root: both.remote.root, device: device("iPhone-B"), isEnabled: true)
        )
        // Der Durchgang durch die Stufen sieht nichts: Der Anbieter liefert in diesem Augenblick nicht.
        try other.write(now: T.at(1))
        both.sync()
        both.double.refreshArrives = false
        var findings = own.search()
        #expect(findings.isEmpty)
        findings = ProbeFinding.merged(findings, with: own.look(waited: 5), waited: 5)
        #expect(findings.isEmpty, "auch die erste Nachschau sieht noch nichts")
        // Später ist die Probe da: Das Ergebnis nennt die Wartezeit statt einer Stufe.
        both.double.refreshArrives = true
        let sights = own.look(waited: 15)
        #expect(sights == [ProbeSight(device: "iPhone-B", counter: 1, hasFolder: true, hasFile: true, hasDeep: true, hasChanged: true)])
        findings = ProbeFinding.merged(findings, with: sights, waited: 15)
        var expected = ProbeFinding(device: "iPhone-B", counter: 1)
        expected.folderWait = 15
        expected.fileWait = 15
        expected.deepWait = 15
        expected.changedWait = 15
        #expect(findings == [expected])
        #expect(ProbeFinding.merged(findings, with: own.look(waited: 30), waited: 30) == [expected], "eine spätere Nachschau ändert die Wartezeit nicht")

        // Eine jüngere Probe, die erst die Nachschau zeigt, ersetzt das Ergebnis der älteren.
        let old = ProbeFinding(device: "iPhone-B", counter: 1, folder: .plain, file: .plain, deep: .plain, changed: .plain)
        let newer = old.adding(ProbeSight(device: "iPhone-B", counter: 2, hasFolder: true, hasFile: false, hasDeep: false, hasChanged: true), waited: 5)
        #expect(newer.counter == 2 && newer.folder == nil && newer.folderWait == 5 && newer.fileWait == nil && newer.changedWait == 5)
        let complete = newer.adding(ProbeSight(device: "iPhone-B", counter: 2, hasFolder: true, hasFile: true, hasDeep: true, hasChanged: true), waited: 15)
        #expect(complete.folderWait == 5 && complete.fileWait == 15 && complete.deepWait == 15)
        // Ein älterer Blick (der Anbieter zeigt kurz wieder weniger) ändert nichts; was schon in einer Stufe gesehen war, bekommt keine Wartezeit.
        #expect(complete.adding(ProbeSight(device: "iPhone-B", counter: 1, hasFolder: true), waited: 30) == complete)
        #expect(old.adding(ProbeSight(device: "iPhone-B", counter: 1, hasFolder: true, hasFile: true, hasDeep: true, hasChanged: true), waited: 5) == old)

        // Mehrere Geräte: Ein neu gesehenes kommt hinzu, die Liste bleibt nach Kennung sortiert, ein doppelter Eintrag zählt einmal.
        let several = ProbeFinding.merged([old, old], with: [ProbeSight(device: "iPad-A", counter: 1, hasFolder: true)], waited: 5)
        #expect(several.map(\.device) == ["iPad-A", "iPhone-B"])
        #expect(several.first?.folderWait == 5)

        own.record(findings)
        let file = try #require(try FileManager.default.contentsOfDirectory(atPath: ownLog.deviceDirectory.path).first)
        let events = SyncLog.read(ownLog.deviceDirectory.appendingPathComponent(file)).events
        #expect(events.filter { $0.kind == "proben-nachschau" }.count == 3)
        #expect(events.contains { $0.kind == "proben-nachschau" && $0.result == "nichts gesehen" && $0.detail == "nach 5 s Wartezeit" })
        #expect(events.contains { $0.kind == "proben-ergebnis" && ($0.detail ?? "").contains("neuer Ordner: nach 15 s") })
        var partly = old
        partly.deep = nil
        own.record([partly])
        let later = SyncLog.read(ownLog.deviceDirectory.appendingPathComponent(file)).events
        #expect(later.contains { ($0.detail ?? "").contains("neuer Ordner: Stufe 0") && ($0.detail ?? "").contains("tiefer Unterordner: nicht gesehen") })
    }
}

@Suite("Leseweg: bei Bedarf, im Blick und reihum")
struct RefreshPolicyTests {
    /// Legt Dateizugriff und Nachbildung über einem leeren Ordner an.
    ///
    /// - Parameters:
    ///   - rotation: Zahl der Unterordner je Durchgang.
    ///   - clock: Uhr des Lesewegs.
    /// - Returns: Ablage, Nachbildung, Einstellungen und Dateizugriff.
    static func make(rotation: Int = 3, clock: TestClock = TestClock(T.at(0))) -> (temp: TempStorage, double: ProviderDouble, settings: RefreshSettings, files: FileAccess) {
        let temp = TempStorage()
        let double = ProviderDouble(root: temp.root)
        let settings = RefreshSettings(level: .coordinated, directoryDeadline: 1, fileDeadline: 1, maxAge: 2, restAge: 30, rotation: rotation)
        let files = FileAccess(backend: double, settings: settings, now: { clock.now }).rooted(at: temp.root)
        return (temp, double, settings, files)
    }

    @Test("Was am Gerät liegt, wird ohne Auffrischen gelesen; was fehlt, erst nach dem Auffrischen für fehlend erklärt")
    func lazyEntries() throws {
        let made = Self.make()
        let directory = made.temp.root.appendingPathComponent("a", isDirectory: true)
        try made.files.write(Data([1]), to: directory.appendingPathComponent("da.txt"))
        made.files.invalidate()
        let before = made.double.refreshCount("a")
        #expect(try made.files.isPresent(directory.appendingPathComponent("da.txt")))
        #expect(try made.files.read(directory.appendingPathComponent("da.txt")) == Data([1]))
        #expect(made.double.refreshCount("a") == before, "vorhandene Dateien brauchen kein Auffrischen")

        // Das andere Gerät hat eine Datei geschrieben; lokal ist sie noch nicht zu sehen.
        made.double.remoteWrite(Data([2]), at: "a/neu.txt")
        #expect(!made.files.exists(directory.appendingPathComponent("neu.txt")))
        #expect(try made.files.read(directory.appendingPathComponent("neu.txt")) == Data([2]), "fehlt sie lokal, wird aufgefrischt – und sie ist da")
        #expect(made.double.refreshCount("a") == before + 1)
        #expect(try !made.files.isPresent(directory.appendingPathComponent("nie.txt")))

        // Ausdrückliches Höchstalter erzwingt das Auffrischen auch für Vorhandenes; versteckte Namen gibt es nicht.
        let count = made.double.refreshCount("a")
        #expect(try made.files.isPresent(directory.appendingPathComponent("da.txt"), maxAge: 0))
        #expect(made.double.refreshCount("a") == count + 1)
        #expect(try made.files.entry(directory.appendingPathComponent(".versteckt")) == nil)

        // Ohne Koordination („wie bisher“) zählt allein der lokale Stand.
        made.settings.level = .plain
        made.double.remoteWrite(Data([3]), at: "a/spaet.txt")
        #expect(try made.files.entry(directory.appendingPathComponent("spaet.txt")) == nil)
        try made.files.refresh(directory)
        #expect(try made.files.entry(directory.appendingPathComponent("spaet.txt")) == nil)
        made.settings.level = .coordinated
        try made.files.refresh(directory, maxAge: 0)
        #expect(made.files.exists(directory.appendingPathComponent("spaet.txt")))
        made.double.refreshArrives = false
        #expect(throws: StorageError.self) { try made.files.refresh(directory, maxAge: 0) }
    }

    @Test("Stände: Ordner und Unterordner immer, Tieferes im Blick immer, der Rest reihum")
    func focusAndRotation() throws {
        let clock = TestClock(T.at(0))
        let made = Self.make(rotation: 3, clock: clock)
        let document = made.temp.root.appendingPathComponent("doc", isDirectory: true)
        let pages = (1...8).map { "p\($0)" }
        for page in pages {
            try made.files.write(Data([1]), to: document.appendingPathComponent("Seiten/\(page)/seite.json"))
            try made.files.write(Data([1]), to: document.appendingPathComponent("Seiten/\(page)/Auftraege/a.json"))
        }
        try made.files.write(Data([1]), to: document.appendingPathComponent("Anhaenge/bild.jpg"))
        made.files.invalidate()
        /// Zahl der Auffrischungen je Seitenordner.
        func counts() -> [Int] {
            pages.map { made.double.refreshCount("doc/Seiten/\($0)") }
        }
        let start = counts()
        let focus = [document.appendingPathComponent("Seiten/p5", isDirectory: true)]
        let stamps = try made.files.stamps(under: document, skipping: ["Anhaenge"], focus: focus)
        #expect(stamps.count == 16 && stamps["Seiten/p8/Auftraege/a.json"] != nil && stamps["Anhaenge/bild.jpg"] == nil)
        var after = counts()
        #expect(zip(after, start).map { $0 - $1 } == [1, 1, 0, 0, 1, 0, 0, 0], "p5 ist im Blick; reihum waren p1, sein Unterordner und p2 dran")
        #expect(made.double.refreshCount("doc/Seiten/p5/Auftraege") >= 1, "was unter dem Ordner im Blick liegt, gehört dazu")

        // Jeder weitere Durchgang nimmt die nächsten; nach restAge sind die ersten wieder an der Reihe.
        for _ in 0..<12 {
            clock.advance(3)
            _ = try made.files.stamps(under: document, skipping: ["Anhaenge"], focus: focus)
        }
        after = counts()
        #expect(after.enumerated().allSatisfy { $0.offset == 4 || $0.element - start[$0.offset] >= 1 }, "alle Seiten kamen an die Reihe: \(after)")
        #expect(after[4] - start[4] == 13, "die Seite im Blick wird bei jedem Durchgang aufgefrischt")
        #expect(after[0] - start[0] == 2 && after[7] - start[7] == 1, "die erste nach 30 Sekunden ein zweites Mal: \(after)")

        // Scheitert das Auffrischen reihum, bleibt es still; scheitert es im Blick, ist der Stand noch nicht geladen.
        clock.advance(60)
        made.double.refreshArrives = false
        var left = 2
        made.files.rotate(document.appendingPathComponent("Seiten/p2", isDirectory: true), left: &left)
        #expect(left == 1)
        made.files.rotate(document.appendingPathComponent("Seiten/p2", isDirectory: true), left: &left)
        made.files.rotate(document.appendingPathComponent("Seiten/p3", isDirectory: true), left: &left)
        #expect(left == 0, "ohne Vorrat wird nicht mehr aufgefrischt")
        #expect(throws: StorageError.self) { try made.files.stamps(under: document, focus: focus) }
        #expect(made.files.localStamps(under: document).count == 17, "die Sicht des Geräts braucht kein Auffrischen")
        #expect(made.files.localStamps(under: document.appendingPathComponent("fehlt")).isEmpty)
        #expect(made.settings.restAge == 30 && made.settings.rotation == 3)
        made.settings.restAge = 10
        made.settings.rotation = 1
        #expect(made.settings.restAge == 10 && made.settings.rotation == 1)
    }

    @Test("Bibliothek: Die Ordner der Dokumente werden in Gruppen aufgefrischt; ein Durchlauf ist fertig, wenn alle an der Reihe waren")
    func libraryRotation() throws {
        let both = ProviderStorage()
        both.settings.maxAge = 2
        both.settings.rotation = 2
        let store = both.store()
        try store.prepare(now: T.at(0))
        let notes = try (1...5).map { try store.createNote(kind: .looseNote, title: "N\($0)", coverColorHex: "#378ADD", now: T.at(Double($0))) }
        let board = try store.createBoard(title: "Tafel", coverColorHex: "#378ADD", now: T.at(9))
        store.files.invalidate()
        /// Zahl der Auffrischungen über alle Dokumentordner.
        func total() -> Int {
            notes.reduce(0) { $0 + both.double.refreshCount("Notizen/" + $1.id.uuidString) } + both.double.refreshCount("Flaechen/" + board.id.uuidString)
        }
        let start = total()
        let first = try store.librarySweep(restAge: 60)
        #expect(first.stamps.count == 6 && !first.isComplete)
        #expect(total() - start == 2)
        let second = try store.librarySweep(restAge: 60)
        #expect(second.stamps == first.stamps && !second.isComplete)
        #expect(total() - start == 4)
        var last = try store.librarySweep(restAge: 60)
        #expect(total() - start == 6)
        if !last.isComplete {
            // Die letzte Gruppe war genau voll; ob noch etwas fehlt, zeigt erst der nächste Aufruf.
            last = try store.librarySweep(restAge: 60)
        }
        #expect(last.isComplete && total() - start == 6, "jeder Ordner genau einmal")
    }

    @Test("Seiten und Kacheln: Vorauswahl am Gerät, genaue Prüfung am aufgefrischten Ordner")
    func preselection() throws {
        let both = ProviderStorage()
        both.settings.maxAge = 2
        let store = both.store()
        try store.prepare(now: T.at(0))
        let note = try store.createNote(kind: .notebook, title: "Bio", coverColorHex: "#378ADD", now: T.at(1))
        let pageID = note.pageIDs[0]
        let pagePath = "Notizen/\(note.id.uuidString)/Seiten/\(pageID.uuidString)"
        #expect(store.pagesNeedingPreview(of: note) == [pageID])
        #expect(try store.pagesNeedingRecognition(of: note) == [pageID])
        try store.savePreview(Data([1, 2, 3]), noteID: note.id, pageID: pageID)
        try store.saveRecognition(text: "Zelle", layout: RecognizedLayout(drawing: nil, lines: []), noteID: note.id, pageID: pageID)
        store.files.invalidate()
        let count = both.double.refreshCount(pagePath)
        #expect(store.pagesNeedingPreview(of: note).isEmpty)
        #expect(try store.pagesNeedingRecognition(of: note).isEmpty)
        #expect(both.double.refreshCount(pagePath) == count, "liegt am Gerät alles vor, wird kein Seitenordner aufgefrischt")
        try store.refreshPage(noteID: note.id, pageID: pageID)
        #expect(both.double.refreshCount(pagePath) == count + 1)
        #expect(try store.noteStamps(note.id, focus: pageID).keys.contains("Seiten/\(pageID.uuidString)/vorschau.jpg"))

        let board = try store.createBoard(title: "Tafel", coverColorHex: "#378ADD", now: T.at(2))
        let tile = TileID(x: 0, y: 0)
        let other = TileID(x: 3, y: 0)
        #expect(store.isBoardPreviewMissing(board.id))
        try store.saveBoardPreview(Data([1]), boardID: board.id)
        #expect(!store.isBoardPreviewMissing(board.id))
        let summary = TileSummary(bounds: PageFrame(x: 0, y: 0, width: 10, height: 10), strokeCount: 1)
        try store.saveTile(Data([1]), summary: summary, boardID: board.id, tile: tile)
        try store.saveTile(Data([2]), summary: summary, boardID: board.id, tile: other)
        #expect(try store.tilesNeedingText(board.id) == [tile, other])
        #expect(try store.needsTileText(boardID: board.id, tile: tile))
        try store.saveTileText("Text", layout: nil, boardID: board.id, tile: tile)
        #expect(try store.tilesNeedingText(board.id) == [other])
        #expect(try !store.needsTileText(boardID: board.id, tile: tile))
        #expect(try !store.needsTileText(boardID: board.id, tile: TileID(x: 9, y: 9)), "ohne Zeichnung ist nichts zu erkennen")
        store.files.invalidate()
        let tilePath = "Flaechen/\(board.id.uuidString)/Kacheln/\(tile.name)"
        let otherPath = "Flaechen/\(board.id.uuidString)/Kacheln/\(other.name)"
        both.settings.rotation = 0
        let tiles = both.double.refreshCount(tilePath)
        let others = both.double.refreshCount(otherPath)
        let boardStamps = try store.boardStamps(board.id, focus: [tile])
        #expect(boardStamps.count == 7 && boardStamps["Kacheln/0_0/text.txt"] != nil && boardStamps["Kacheln/3_0/zeichnung.data"] != nil)
        #expect(both.double.refreshCount(tilePath) == tiles + 1 && both.double.refreshCount(otherPath) == others, "nur die geladene Kachel ist im Blick")
        try store.refreshTile(boardID: board.id, tile: other)
        #expect(both.double.refreshCount(otherPath) == others + 1)

        // Ein Vorschaubild, das noch nicht geladen ist, fehlt nicht.
        both.double.refreshArrives = false
        store.files.invalidate()
        #expect(!store.isBoardPreviewMissing(board.id))
    }

    @Test("Mehrere Dateien in einem Zug: je Datei Inhalt, „fehlt“ oder „noch nicht geladen“ – in der Reihenfolge der Dateien")
    func batchedRead() throws {
        let made = Self.make()
        let directory = made.temp.root.appendingPathComponent("a", isDirectory: true)
        let first = directory.appendingPathComponent("eins.txt")
        let second = directory.appendingPathComponent("zwei.txt")
        let missing = directory.appendingPathComponent("nie.txt")
        let pending = directory.appendingPathComponent("spaeter.txt")
        try made.files.write(Data([1]), to: first)
        try made.files.write(Data([2, 2]), to: second)
        made.double.remoteWrite(Data([3, 3, 3]), at: "a/spaeter.txt", isPlaceholder: true)
        made.double.deliverAll()
        made.double.downloadDelay = 5
        let results = made.files.readAll([second, missing, pending, first])
        #expect(try results[0].get() == Data([2, 2]) && results[3].get() == Data([1]))
        #expect(throws: StorageError.notFound("nie.txt")) { try results[1].get() }
        #expect(throws: StorageError.notLoaded("spaeter.txt")) { try results[2].get() }
        made.double.downloadDelay = 0
        #expect(try made.files.readAll([pending])[0].get() == Data([3, 3, 3]))
        #expect(made.files.readAll([]).isEmpty)

        // Lässt sich der Ordner einer fehlenden Datei nicht auffrischen, ist sie „noch nicht geladen“, nicht „fehlt“.
        made.files.invalidate()
        made.double.refreshArrives = false
        let unknown = made.files.readAll([first, missing])
        #expect(try unknown[0].get() == Data([1]))
        #expect(throws: StorageError.notLoaded(made.temp.root.lastPathComponent)) { try unknown[1].get() }

        // Derselbe Zug über das Dateisystem des Geräts: eine gemeinsam vorbereitete Koordination.
        let disk = FileAccess(backend: DiskBackend()).rooted(at: made.temp.root)
        let direct = disk.readAll([second, missing, first])
        #expect(try direct[0].get() == Data([2, 2]) && direct[2].get() == Data([1]))
        #expect(throws: StorageError.notFound("nie.txt")) { try direct[1].get() }
        // Verschwindet eine Datei zwischen dem Blick auf den Eintrag und dem Lesen, fehlt sie.
        let raw = DiskBackend().readAll([first, missing], deadline: 5)
        #expect(try raw[0].get() == Data([1]))
        #expect(throws: StorageError.notFound("nie.txt")) { try raw[1].get() }
    }

    @Test("Das Verzeichnis der Kacheln liest die Angaben in einem Zug; beschädigte Angaben zählen als unbekannt, nicht geladene halten auf")
    func boardIndexBatch() throws {
        let temp = TempStorage()
        let double = ProviderDouble(root: temp.root)
        let settings = RefreshSettings(level: .coordinated, directoryDeadline: 1, fileDeadline: 1, maxAge: 2)
        let store = LibraryStore(root: temp.root, files: FileAccess(backend: double, settings: settings))
        try store.prepare(now: T.at(0))
        let board = try store.createBoard(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", now: T.at(0))
        let summary = TileSummary(bounds: PageFrame(x: 0, y: 0, width: 10, height: 10), strokeCount: 1)
        let tiles = [TileID(x: 0, y: 0), TileID(x: 1, y: 0), TileID(x: 2, y: 0)]
        for tile in tiles {
            try store.saveTile(Data([1]), summary: summary, boardID: board.id, tile: tile)
        }
        #expect(try store.loadBoardIndex(board.id).tiles.count == 3)
        let broken = store.paths.tileItem(StoragePaths.tileFile, board.id, tiles[1])
        try Data("kein JSON".utf8).write(to: broken)
        let index = try store.loadBoardIndex(board.id)
        #expect(index.tiles[tiles[0]] == summary && index.tiles[tiles[2]] == summary)
        #expect(index.tiles[tiles[1]] == .some(nil), "die Kachel ist bekannt, ihre Angaben nicht")

        let late = store.paths.tileItem(StoragePaths.tileFile, board.id, tiles[2])
        let data = try Data(contentsOf: late)
        try FileManager.default.removeItem(at: late)
        double.remoteWrite(data, at: String(late.standardizedFileURL.path.dropFirst(temp.root.standardizedFileURL.path.count + 1)), isPlaceholder: true)
        double.deliverAll()
        double.downloadDelay = 5
        #expect(throws: StorageError.self) { try store.loadBoardIndex(board.id) }
        double.downloadDelay = 0
        #expect(try store.loadBoardIndex(board.id).tiles[tiles[2]] == summary)
    }

    @Test("Das Protokoll hält fest, woher eine Miniatur stammt")
    func previewLog() throws {
        let temp = TempStorage()
        let log = SyncLog(root: temp.root, device: SyncDevice(id: "iPad-AAAA0001", model: "iPad", system: "27.2", version: "0.3.2", build: "11"), isEnabled: true)
        log.preview("Datei", at: temp.root.appendingPathComponent("Notizen/x/Seiten/y/vorschau.jpg"), detail: "40×20 Bildpunkte")
        log.flush()
        let file = try #require(try FileManager.default.contentsOfDirectory(at: log.deviceDirectory, includingPropertiesForKeys: nil).first)
        let event = try #require(SyncLog.read(file).events.first)
        #expect(event.kind == "miniatur" && event.result == "Datei" && event.path == "Notizen/x/Seiten/y/vorschau.jpg" && event.detail == "40×20 Bildpunkte")
    }
}
