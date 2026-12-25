//
//  AttachmentNameTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1, SW-75)
//
//  Zweck: Prüft die beiden Sicherungen an der Grenze zwischen gespeichertem
//  Text und Dateipfaden: Namen von Anhängen sind einfache Dateinamen
//  (`AttachmentName`), und der Dateizugriff der Ablage bleibt im
//  Ablageordner (`FileAccess`). Für Notiz und Whiteboard: Lesen, Anfügen,
//  Zurücknehmen und Herauslösen mit unzulässigen Namen ändern nichts an der
//  Ablage; gewöhnliche Dateinamen, die Schreibwerk nicht selbst erzeugt
//  hat, bleiben sichtbar; kopierte Anhänge bekommen neu erzeugte Namen.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, TestSupport.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Namen von Anhängen und Grenze der Ablage")
struct AttachmentNameTests {
    /// Namen, die kein einfacher Dateiname sind.
    static let badNames = ["../notiz.json", "../../../Notizen", "a/b.jpg", "/tmp/x", "..", ".", "", ".versteckt", "x\u{0}.jpg"]
    /// Gewöhnliche Dateinamen, wie Schreibwerk sie nicht selbst erzeugt.
    static let plainNames = ["Urlaub 2025 (1).JPG", "scan-ä.pdf", "bild", "a.b.c.png", "2025-12-24 Notiz.heic", "bild..jpg~", "a\\b.png"]

    /// Ablage in einem eigenen Ordner; daneben liegt ein Ordner „Aussen“, der nicht zur Ablage gehört.
    final class Place {
        /// Ordner, der Ablage und Nachbarordner enthält.
        let parent: URL
        /// Ablage.
        let store: LibraryStore
        /// Ordner neben der Ablage.
        let outside: URL

        /// Legt Ablage und Nachbarordner an.
        init() throws {
            parent = FileManager.default.temporaryDirectory.appendingPathComponent("SchreibwerkGrenze-" + UUID().uuidString, isDirectory: true)
            outside = parent.appendingPathComponent("Aussen", isDirectory: true)
            try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
            try Data("fremd".utf8).write(to: outside.appendingPathComponent("fremd.txt"))
            store = LibraryStore(root: parent.appendingPathComponent("Ablage", isDirectory: true))
            try store.prepare(now: T.at(0))
        }

        deinit {
            try? FileManager.default.removeItem(at: parent)
        }

        /// Alle Dateien unter dem gemeinsamen Ordner mit ihrem Inhalt – Ablage und Nachbarordner.
        ///
        /// - Returns: Pfad relativ zum gemeinsamen Ordner → Inhalt.
        func snapshot() -> [String: Data] {
            let base = parent.resolvingSymlinksInPath().path
            var result: [String: Data] = [:]
            let enumerator = FileManager.default.enumerator(at: parent, includingPropertiesForKeys: [.isRegularFileKey])
            while let url = enumerator?.nextObject() as? URL {
                if (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true, let data = try? Data(contentsOf: url) {
                    result[String(url.resolvingSymlinksInPath().path.dropFirst(base.count + 1))] = data
                }
            }
            return result
        }
    }

    /// Notizbuch und lose Notiz; die Seite der losen Notiz verweist auf einen Anhang mit dem genannten Namen.
    ///
    /// - Parameters:
    ///   - store: Ablage.
    ///   - name: Name des Anhangs, wie er in `seite.json` steht.
    ///   - asBackground: `true` = als PDF-Hintergrund, sonst als Bild.
    /// - Returns: Notizbuch und lose Notiz.
    private func documents(in store: LibraryStore, attachment name: String, asBackground: Bool = false) throws -> (notebook: NoteMetadata, loose: NoteMetadata) {
        let paper = PaperSettings(style: .lined, format: .a4Portrait)
        let notebook = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", paper: paper, now: T.at(1))
        let loose = try store.createNote(kind: .looseNote, title: "Zettel", coverColorHex: "#1D9E75", paper: paper, now: T.at(2))
        for note in [notebook, loose] {
            var page = try store.loadPage(noteID: note.id, pageID: note.pageIDs[0])
            if asBackground {
                page.background = PageBackground(attachment: name, pageIndex: 0)
            } else {
                page.elements = [.image(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), attachment: name)]
            }
            try store.savePage(page, noteID: note.id)
            try store.saveDrawing(Data("Striche".utf8), noteID: note.id, pageID: note.pageIDs[0])
            // Der Anhangsordner besteht – wie bei jeder Notiz, die schon ein Bild hatte. Erst dann führt „..“ irgendwohin.
            try store.files.createDirectory(store.paths.attachments(note.id))
        }
        return (notebook, loose)
    }

    // MARK: - Notiz

    @Test("Lesen: Ein Name, der kein einfacher Dateiname ist, wird abgewiesen – wie ein fehlendes Bild", arguments: badNames)
    func load(name: String) throws {
        let place = try Place()
        let made = try documents(in: place.store, attachment: name)
        let before = place.snapshot()
        #expect(throws: StorageError.self) {
            try place.store.loadAttachment(name, noteID: made.loose.id)
        }
        // Die Seite nennt den Namen weiter; die gespeicherte Datei bleibt, wie sie ist.
        #expect(try place.store.loadPage(noteID: made.loose.id, pageID: made.loose.pageIDs[0]).elements.first?.attachment == name)
        #expect(place.snapshot() == before)
    }

    @Test("Anfügen und Zurücknehmen: Ein unzulässiger Name bricht ab, bevor etwas geschrieben ist", arguments: badNames)
    func append(name: String) throws {
        let place = try Place()
        let store = place.store
        let made = try documents(in: store, attachment: name)
        let before = place.snapshot()
        #expect(throws: StorageError.invalid(StoragePaths.attachmentsDirectory)) {
            try store.appendNote(made.loose.id, to: made.notebook.id, now: T.at(5))
        }
        #expect(place.snapshot() == before)
        #expect(try store.loadNote(made.loose.id).trashedAt == nil)

        // Ein Vermerk mit einem solchen Namen nimmt nichts weg, was der Vorgang nicht selbst angelegt hat.
        let record = NoteAppendRecord(sourceID: made.loose.id, notebookID: made.notebook.id, pageIDs: [], attachments: [name], isMove: false)
        try store.undoAppend(record, now: T.at(6))
        #expect(place.snapshot() == before)
    }

    @Test("Herauslösen: Ein unzulässiger Name bricht ab, bevor etwas geschrieben ist", arguments: badNames)
    func extract(name: String) throws {
        let place = try Place()
        let store = place.store
        let made = try documents(in: store, attachment: name, asBackground: true)
        let before = place.snapshot()
        for isMove in [true, false] {
            #expect(throws: StorageError.invalid(StoragePaths.attachmentsDirectory)) {
                try store.extractPage(made.notebook.pageIDs[0], from: made.notebook.id, title: "Seite", isMove: isMove, now: T.at(5))
            }
        }
        #expect(place.snapshot() == before)
    }

    @Test("Ein Name, der aus dem Anhangsordner herausführt, erreicht keine andere Datei der Ablage")
    func traversal() throws {
        let place = try Place()
        let store = place.store
        let made = try documents(in: store, attachment: "bild.jpg")
        // Der Name zeigt auf die Handschrift der eigenen Seite – eine Datei, die es gibt.
        let name = "../Seiten/\(made.loose.pageIDs[0].uuidString)/zeichnung.data"
        var page = try store.loadPage(noteID: made.loose.id, pageID: made.loose.pageIDs[0])
        page.elements = [.image(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), attachment: name)]
        try store.savePage(page, noteID: made.loose.id)
        let before = place.snapshot()
        #expect(throws: StorageError.invalid(StoragePaths.attachmentsDirectory)) {
            try store.loadAttachment(name, noteID: made.loose.id)
        }
        #expect(throws: StorageError.invalid(StoragePaths.attachmentsDirectory)) {
            try store.appendNote(made.loose.id, to: made.notebook.id, isMove: false, now: T.at(5))
        }
        #expect(place.snapshot() == before, "nichts ist außerhalb des Anhangsordners entstanden")
    }

    @Test("Gewöhnliche Dateinamen bleiben sichtbar; kopiert bekommen sie einen neu erzeugten Namen", arguments: plainNames)
    func plain(name: String) throws {
        let place = try Place()
        let store = place.store
        let made = try documents(in: store, attachment: name)
        let content = Data("Bild \(name)".utf8)
        for note in [made.notebook, made.loose] {
            try content.write(to: store.paths.attachments(note.id).appendingPathComponent(name), options: .atomic)
        }
        store.files.invalidate()
        #expect(try store.loadAttachment(name, noteID: made.loose.id) == content)
        #expect(try store.removeUnusedAttachments(noteID: made.loose.id).isEmpty)

        // Anfügen: Der Name im Notizbuch hängt nicht vom gespeicherten Text ab – auch nicht, wenn es dort denselben schon gibt.
        let record = try store.appendNote(made.loose.id, to: made.notebook.id, isMove: false, now: T.at(5))
        let copied = try #require(record.attachments.first)
        #expect(record.attachments.count == 1 && copied != name)
        #expect(UUID(uuidString: String(copied.prefix(36))) != nil)
        let fileExtension = (name as NSString).pathExtension
        let isPlainExtension = !fileExtension.isEmpty && fileExtension.count <= 8 && fileExtension.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
        #expect(copied.dropFirst(36) == (isPlainExtension ? "." + fileExtension.lowercased() : ""))
        #expect(try store.loadAttachment(copied, noteID: made.notebook.id) == content)
        #expect(try store.loadAttachment(name, noteID: made.notebook.id) == content, "der vorhandene Anhang gleichen Namens bleibt")
        let appended = try store.loadPage(noteID: made.notebook.id, pageID: record.pageIDs[0])
        #expect(appended.elements.first?.attachment == copied)

        // Zurücknehmen entfernt nur, was der Vorgang angelegt hat.
        try store.undoAppend(record, now: T.at(6))
        #expect(try store.loadAttachment(name, noteID: made.notebook.id) == content)
        #expect(!store.files.exists(store.paths.attachments(made.notebook.id).appendingPathComponent(copied)))

        // Herauslösen: auch dort ein neu erzeugter Name.
        let extracted = try store.extractPage(made.notebook.pageIDs[0], from: made.notebook.id, title: "Seite", isMove: false, now: T.at(7))
        let page = try store.loadPage(noteID: extracted.note.id, pageID: extracted.note.pageIDs[0])
        let moved = try #require(page.elements.first?.attachment)
        #expect(moved != name && UUID(uuidString: String(moved.prefix(36))) != nil)
        #expect(try store.loadAttachment(moved, noteID: extracted.note.id) == content)
    }

    @Test("Der geprüfte Name: einfache Dateinamen ja, alles andere nein; erzeugte Namen mit schlichter Endung")
    func name() throws {
        for text in Self.plainNames + ["0C1F9E8A-3B6D-4C55-9A0E-2F1D7B6C5A40.jpg"] {
            #expect(AttachmentName(text)?.value == text)
            #expect(try AttachmentName(checking: text).description == text)
        }
        for text in Self.badNames + ["ordner/", "../", "a/../b"] {
            #expect(AttachmentName(text) == nil, "\(text.debugDescription)")
            #expect(throws: StorageError.invalid(StoragePaths.attachmentsDirectory)) {
                try AttachmentName(checking: text)
            }
        }
        let made = AttachmentName.generated(fileExtension: "JPG")
        #expect(made.value.hasSuffix(".jpg") && UUID(uuidString: String(made.value.prefix(36))) != nil)
        #expect(AttachmentName.generated(fileExtension: "").value.count == 36)
        #expect(AttachmentName.generated(fileExtension: "../x").value.count == 36)
        #expect(AttachmentName.generated(fileExtension: "tar.gz").value.count == 36)
        #expect(AttachmentName.generated(fileExtension: "sehrlangeendung").value.count == 36)
        #expect(made != AttachmentName.generated(fileExtension: "jpg"))
        #expect(try AttachmentName(checking: "Scan 1.PDF").fileExtension == "pdf")
        #expect(try AttachmentName(checking: "ohne").fileExtension.isEmpty)
    }

    @Test("Neue Anhänge: Die Endung kommt nie ungeprüft in den Namen")
    func added() throws {
        let place = try Place()
        let store = place.store
        let note = try store.createNote(kind: .looseNote, title: "Zettel", coverColorHex: "#1D9E75", now: T.at(1))
        let board = try store.createNote(kind: .whiteboard, title: "Tafel", coverColorHex: "#1D9E75", now: T.at(1))
        let before = Set(place.snapshot().keys)
        let first = try store.addAttachment(Data("a".utf8), fileExtension: "../../x", noteID: note.id)
        let source = place.outside.appendingPathComponent("fremd.txt")
        let second = try store.importAttachment(from: source, noteID: note.id)
        let third = try store.addBoardAttachment(Data("c".utf8), fileExtension: "a/b", boardID: board.id)
        #expect(first.count == 36 && second.hasSuffix(".txt") && third.count == 36)
        #expect(try store.loadAttachment(second, noteID: note.id) == Data("fremd".utf8))
        let new = Set(place.snapshot().keys).subtracting(before)
        #expect(new == [
            "Ablage/Notizen/\(note.id.uuidString)/Anhaenge/\(first)", "Ablage/Notizen/\(note.id.uuidString)/Anhaenge/\(second)",
            "Ablage/Flaechen/\(board.id.uuidString)/Anhaenge/\(third)",
        ])
    }

    // MARK: - Whiteboard

    @Test("Whiteboard: Ein unzulässiger Name wird beim Lesen abgewiesen; gewöhnliche Namen bleiben sichtbar")
    func board() throws {
        let place = try Place()
        let store = place.store
        let board = try store.createNote(kind: .whiteboard, title: "Tafel", coverColorHex: "#1D9E75", now: T.at(1))
        let content = Data("Tafelbild".utf8)
        for name in Self.plainNames {
            try FileManager.default.createDirectory(at: store.paths.boardAttachments(board.id), withIntermediateDirectories: true)
            try content.write(to: store.paths.boardAttachments(board.id).appendingPathComponent(name), options: .atomic)
            let element = BoardElement(element: .image(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), attachment: name), modifiedAt: T.at(2))
            try store.saveBoardElement(element, boardID: board.id)
        }
        let bad = BoardElement(element: .image(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), attachment: "../flaeche.json"), modifiedAt: T.at(2))
        try store.saveBoardElement(bad, boardID: board.id)
        store.files.invalidate()
        let before = place.snapshot()
        for name in Self.plainNames {
            #expect(try store.loadBoardAttachment(name, boardID: board.id) == content)
        }
        for name in Self.badNames + ["../flaeche.json"] {
            #expect(throws: StorageError.invalid(StoragePaths.attachmentsDirectory)) {
                try store.loadBoardAttachment(name, boardID: board.id)
            }
        }
        #expect(try store.removeUnusedBoardAttachments(board.id).isEmpty)
        #expect(try store.loadBoardElements(board.id).contains { $0.element.attachment == "../flaeche.json" }, "das Element bleibt, wie es ist")
        #expect(place.snapshot() == before)
    }

    // MARK: - Grenze der Ablage

    @Test("Der Dateizugriff der Ablage weist Lesen, Schreiben, Kopieren und Entfernen außerhalb des Ablageordners ab")
    func boundary() throws {
        let place = try Place()
        let files = place.store.files
        let root = place.store.paths.root
        let inside = root.appendingPathComponent("Notizen/probe.txt")
        try files.write(Data("innen".utf8), to: inside)
        let foreign = place.outside.appendingPathComponent("fremd.txt")
        let before = place.snapshot()
        // Derselbe Ort auf vier Wegen: geradeaus, über „..“ aus der Ablage heraus, mit und ohne „/private“.
        let climbing = root.appendingPathComponent("Notizen/../../Aussen/fremd.txt")
        let ways = [foreign, climbing, foreign.resolvingSymlinksInPath(), URL(fileURLWithPath: "/private" + foreign.resolvingSymlinksInPath().path)]
        for url in ways + [root.deletingLastPathComponent(), URL(fileURLWithPath: root.path + "-daneben/x")] {
            #expect(throws: StorageError.invalid(StoragePaths.outside)) { try files.read(url) }
            #expect(throws: StorageError.invalid(StoragePaths.outside)) { try files.readIfPresent(url) }
            #expect(throws: StorageError.invalid(StoragePaths.outside)) { try files.write(Data("x".utf8), to: url) }
            #expect(throws: StorageError.invalid(StoragePaths.outside)) { try files.remove(url) }
            #expect(throws: StorageError.invalid(StoragePaths.outside)) { try files.createDirectory(url) }
            #expect(throws: StorageError.invalid(StoragePaths.outside)) { try files.copy(from: url, to: root.appendingPathComponent("Notizen/kopie.txt")) }
            #expect(throws: StorageError.invalid(StoragePaths.outside)) { try files.copy(from: inside, to: url) }
            #expect(throws: StorageError.invalid(StoragePaths.outside)) { try files.importFile(from: inside, to: url) }
            #expect(throws: StorageError.invalid(StoragePaths.outside)) { try files.setModificationDate(T.at(1), of: url) }
            #expect(throws: StorageError.invalid(StoragePaths.outside)) { try files.listing(of: url) }
            #expect(throws: StorageError.invalid(StoragePaths.outside)) { try files.entry(url) }
            #expect(throws: StorageError.invalid(StoragePaths.outside)) { try files.fetch(url) }
            #expect(!files.exists(url) && files.stamp(url) == nil)
            #expect(files.readAll([url, inside]).map { try? $0.get() } == [nil, Data("innen".utf8)])
        }
        #expect(place.snapshot() == before)

        // Innen geht alles weiter – auch die Wurzel selbst und Wege, die über „..“ in der Ablage bleiben.
        #expect(try files.read(root.appendingPathComponent("Ordner/../Notizen/probe.txt")) == Data("innen".utf8))
        #expect(try files.listing(of: root) != nil)
        try files.copy(from: inside, to: root.appendingPathComponent("Notizen/kopie.txt"))
        try files.remove(root.appendingPathComponent("Notizen/kopie.txt"))

        // Von außen übernehmen und nach außen holen sind eigene, benannte Wege.
        try files.importFile(from: foreign, to: root.appendingPathComponent("Notizen/geholt.txt"))
        #expect(try files.read(root.appendingPathComponent("Notizen/geholt.txt")) == Data("fremd".utf8))
        let local = place.outside.appendingPathComponent("lokal.txt")
        try files.fetch(inside, to: local)
        #expect(try Data(contentsOf: local) == Data("innen".utf8))
        #expect(throws: StorageError.notFound("fehlt.txt")) { try files.importFile(from: place.outside.appendingPathComponent("fehlt.txt"), to: inside) }

        // Ein Zugriff ohne Wurzel (eigene Vorlagen, Abgleichprüfung) kennt keine Grenze.
        #expect(try FileAccess().read(foreign) == Data("fremd".utf8))
    }

    @Test("Der Ablageordner ist über einen symbolischen Verweis erreichbar: Beide Schreibweisen gelten als innen")
    func symlink() throws {
        let place = try Place()
        // Wie „/var“ und „/private/var“: Ein Ordner über der Ablage ist ein Verweis.
        let real = place.parent.appendingPathComponent("Echt", isDirectory: true)
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        let link = place.parent.appendingPathComponent("Verweis")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        let store = LibraryStore(root: link.appendingPathComponent("Ablage", isDirectory: true))
        try store.prepare(now: T.at(0))
        let note = try store.createNote(kind: .looseNote, title: "Zettel", coverColorHex: "#1D9E75", now: T.at(1))
        #expect(try store.loadNote(note.id).title == "Zettel")
        let viaLink = store.paths.noteFile(note.id)
        let viaReal = StoragePaths(root: real.resolvingSymlinksInPath().appendingPathComponent("Ablage", isDirectory: true)).noteFile(note.id)
        #expect(viaLink.path != viaReal.path)
        #expect(try store.files.read(viaLink) == store.files.read(viaReal))
        #expect(store.files.isInside(viaReal))
        // „/private“ davor ist nur derselbe Ort, wo das System den Ordner selbst so führt (auf dem Mac der Ordner für Temporäres).
        let hasTwin = viaReal.path.hasPrefix("/var/") || viaReal.path.hasPrefix("/tmp/")
        #expect(store.files.isInside(URL(fileURLWithPath: "/private" + viaReal.path)) == hasTwin)
        #expect(throws: StorageError.invalid(StoragePaths.outside)) {
            try store.files.read(place.outside.appendingPathComponent("fremd.txt"))
        }
        #expect(throws: StorageError.invalid(StoragePaths.outside)) {
            try store.files.read(real.appendingPathComponent("daneben.txt"))
        }
        // Zwei Ablagen: Eine kopiert in die andere, ohne dass eine von beiden ihre Grenze aufgibt.
        let other = LibraryStore(root: place.parent.appendingPathComponent("Zweite", isDirectory: true))
        #expect(try store.copyLibrary(to: other, now: T.at(2)) == 1)
        #expect(try other.loadNote(note.id).title == "Zettel")
    }

    @Test("Schreibweisen der Wurzel und bereinigte Pfade")
    func spellings() {
        #expect(FileAccess.cleaned("/a//b/./c/../d/") == "/a/b/d")
        #expect(FileAccess.cleaned("/../a") == "/a")
        #expect(FileAccess.cleaned("/") == "/")
        #expect(FileAccess.spellings(of: URL(fileURLWithPath: "/private/var/nirgends/Ablage")) == ["/private/var/nirgends/Ablage", "/var/nirgends/Ablage"])
        #expect(FileAccess.spellings(of: URL(fileURLWithPath: "/var/nirgends/Ablage")) == ["/var/nirgends/Ablage", "/private/var/nirgends/Ablage"])
        // Nur was das System selbst unter „/private“ führt, hat eine zweite Schreibweise; sonst ist „/private/x“ ein anderer Ort.
        #expect(FileAccess.spellings(of: URL(fileURLWithPath: "/nirgends/Ablage")) == ["/nirgends/Ablage"])
        #expect(FileAccess.spellings(of: URL(fileURLWithPath: "/private/nirgends/Ablage")) == ["/private/nirgends/Ablage"])
        #expect(FileAccess.twin(of: "/tmp/x") == "/private/tmp/x" && FileAccess.twin(of: "/private/etc/x") == "/etc/x")
        #expect(FileAccess.twin(of: "/private") == nil && FileAccess.twin(of: "/") == nil && FileAccess.twin(of: "/variabel/x") == nil)
        let files = FileAccess().rooted(at: URL(fileURLWithPath: "/nirgends/Ablage"))
        #expect(files.isInside(URL(fileURLWithPath: "/nirgends/Ablage")))
        #expect(!files.isInside(URL(fileURLWithPath: "/private/nirgends/Ablage/Notizen/x")))
        let system = FileAccess().rooted(at: URL(fileURLWithPath: "/var/nirgends/Ablage"))
        #expect(system.isInside(URL(fileURLWithPath: "/private/var/nirgends/Ablage/Notizen/x")))
        #expect(!files.isInside(URL(fileURLWithPath: "/nirgends/Ablage2/x")))
        #expect(!files.isInside(URL(fileURLWithPath: "/nirgends/Ablage/../x")))
        #expect(!files.isInside(URL(fileURLWithPath: "/nirgends")))
        #expect(FileAccess().isInside(URL(fileURLWithPath: "/irgendwo")))
    }
}
