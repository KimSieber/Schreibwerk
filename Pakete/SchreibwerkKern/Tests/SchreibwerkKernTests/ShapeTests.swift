//
//  ShapeTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.8, SW-61)
//
//  Zweck: Tests zu Formen mit Füllung: Aussehen und seine Regeln, Griffe,
//  Reihenfolge, Ablage in eigenen Dateien auf Seite und Fläche, unbekannte
//  Felder, Kopieren, Zusammenführen und Konfliktkopien.
//
//  Abhängigkeiten: Testing, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

/// Tests zu Formen mit Füllung.
@Suite("Formen mit Füllung")
struct ShapeTests {
    /// Form mit festem Zeitpunkt.
    ///
    /// - Parameters:
    ///   - seconds: Zeitpunkt des Einfügens.
    ///   - outline: Umriss.
    /// - Returns: Form.
    private func shape(_ seconds: TimeInterval, _ outline: ShapeLook.Outline = .rectangle) -> PageElement {
        .shape(
            frame: PageFrame(x: 10, y: 20, width: 100, height: 60),
            style: ShapeLook(outline: outline, fillHex: "#378ADD", lineHex: "#1C2438", createdAt: T.at(seconds))
        )
    }

    @Test("Linie und Füllung fehlen nie beide; der Umriss liegt mit seiner Linie im Rahmen")
    func style() {
        var style = ShapeLook(outline: .rectangle, fillHex: nil, lineHex: nil)
        #expect(style.lineHex == PageElement.defaultColorHex && style.fillOpacity == 0.25 && style.lineWidth == 3)
        let losesLine = style.setLine(nil)
        #expect(!losesLine && style.lineHex != nil)
        let fills = style.setFill("#378ADD"), bare = style.setLine(nil)
        #expect(fills && bare && style.lineHex == nil)
        let losesFill = style.setFill(nil)
        #expect(!losesFill && style.fillHex == "#378ADD")
        let frame = CGRect(x: 10, y: 10, width: 100, height: 50)
        #expect(style.path(in: frame).boundingBox == frame, "ohne Linie füllt die Form den Rahmen")
        style.setLine("#000000")
        #expect(style.path(in: frame).boundingBox == frame.insetBy(dx: 1.5, dy: 1.5))
        style.outline = .ellipse
        #expect(!style.path(in: frame).contains(CGPoint(x: 13, y: 13)) && style.path(in: frame).contains(CGPoint(x: 60, y: 35)))
        #expect(style.inserted(at: T.at(5.7)).createdAt == T.at(5))
    }

    @Test("Griffe: Ecken ändern beides, Seitenmitten nur eine Richtung; die Gegenseite steht, Mindestgröße und Grenzen gelten")
    func handles() {
        let start = CGRect(x: 100, y: 100, width: 100, height: 60), limits = CGRect(x: 0, y: 0, width: 300, height: 300)
        /// Rahmen nach dem Ziehen an einem Griff.
        ///
        /// - Parameters:
        ///   - handle: Griff.
        ///   - x: Weg nach rechts.
        ///   - y: Weg nach unten.
        /// - Returns: Rahmen.
        func dragged(_ handle: ShapeHandle, _ x: CGFloat, _ y: CGFloat) -> CGRect {
            handle.frame(from: start, translation: CGPoint(x: x, y: y), minimum: 30, limits: limits)
        }
        #expect(dragged(.bottomRight, 20, 30) == CGRect(x: 100, y: 100, width: 120, height: 90))
        #expect(dragged(.topLeft, -20, -30) == CGRect(x: 80, y: 70, width: 120, height: 90))
        #expect(dragged(.right, 20, 30) == CGRect(x: 100, y: 100, width: 120, height: 60))
        #expect(dragged(.top, 20, -30) == CGRect(x: 100, y: 70, width: 100, height: 90))
        #expect(dragged(.left, 500, 0) == CGRect(x: 170, y: 100, width: 30, height: 60), "nicht schmaler als 30 Punkt")
        #expect(dragged(.bottomLeft, -500, 500) == CGRect(x: 0, y: 100, width: 200, height: 200), "nicht über den Rand")
        #expect(dragged(.topRight, -500, 500) == CGRect(x: 100, y: 130, width: 30, height: 30))
        #expect(dragged(.bottom, 0, -500).height == 30)
        #expect(ShapeHandle.allCases.filter(\.isMiddle).count == 4 && Set(ShapeHandle.allCases.map { "\($0.anchor)" }).count == 8)
    }

    @Test("Reihenfolge: Formen unter Textfeldern und Bildern, die neuere über der älteren")
    func layers() {
        let text = PageElement.text(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), text: "a")
        let old = shape(1), new = shape(2)
        #expect(PageElement.layered([new, text, old]) == [old, new, text])
        #expect(PageElement.layered([text]) == [text])
    }

    @Test("Rückgängig: Es zählt der Unterschied; eine inzwischen fremd eingefügte Form bleibt")
    func steps() throws {
        let text = PageElement.text(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), text: "a")
        let first = shape(1), foreign = shape(5)
        var moved = first
        moved.frame.x = 77
        #expect(ShapeStep(from: [first, text], to: [first]) == nil, "Textfelder zählen nicht")
        let insert = try #require(ShapeStep(from: [text], to: [first, text]))
        #expect(insert.applied(to: [first, foreign, text], isUndo: true) == [foreign, text])
        #expect(insert.applied(to: [foreign, text], isUndo: false) == [first, foreign, text])
        let move = try #require(ShapeStep(from: [first], to: [moved]))
        #expect(move.applied(to: [moved, foreign], isUndo: true) == [first, foreign])
        #expect(move.applied(to: [first, foreign], isUndo: false) == [moved, foreign])
    }

    @Test("Seite: eigene Datei je Form, seite.json kennt sie nicht; unbekannte Felder und Gelöschtes")
    func page() throws {
        let storage = TempStorage(), store = storage.store
        let note = try store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(0))
        let pageID = note.pageIDs[0], folder = store.paths.page(note.id, pageID)
        var page = try store.loadPage(noteID: note.id, pageID: pageID)
        let base = page
        let text = PageElement.text(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), text: "a")
        let first = shape(1), second = shape(2, .ellipse)
        page.elements = [first, second, text]
        page.modifiedAt = T.at(3)
        #expect(try store.savePage(page, replacing: base, noteID: note.id) == .written)
        #expect(try store.loadPage(noteID: note.id, pageID: pageID) == page)
        let raw = try #require(String(data: try Data(contentsOf: store.paths.pageItem(StoragePaths.pageFile, note.id, pageID)), encoding: .utf8))
        #expect(!raw.contains("shape") && !raw.contains(first.id.uuidString) && raw.contains(text.id.uuidString))

        // Ein Feld einer späteren Version übersteht das Ändern.
        let url = store.shapeFile(first.id, in: folder)
        var fields = try #require(try JSONSerialization.jsonObject(with: try Data(contentsOf: url)) as? [String: Any])
        fields["cornerRadius"] = 12
        try JSONSerialization.data(withJSONObject: fields).write(to: url)
        var changed = page
        changed.elements[0].frame.x = 99
        changed.modifiedAt = T.at(4)
        #expect(try store.savePage(changed, replacing: page, noteID: note.id) == .written)
        fields = try #require(try JSONSerialization.jsonObject(with: try Data(contentsOf: url)) as? [String: Any])
        #expect(fields["cornerRadius"] as? Int == 12)

        // Eine Form, deren Umriss erst eine spätere Version kennt, erscheint nicht und bleibt liegen.
        let later = UUID()
        fields["id"] = later.uuidString
        fields["outline"] = "stern"
        try JSONSerialization.data(withJSONObject: fields).write(to: store.shapeFile(later, in: folder))
        #expect(try store.loadPage(noteID: note.id, pageID: pageID).elements.map(\.id) == [first.id, second.id, text.id])

        // Gelöscht wird nur, was zum bekannten Stand gehörte.
        var fewer = changed
        fewer.elements.removeFirst()
        #expect(try store.savePage(fewer, replacing: changed, noteID: note.id) == .written)
        #expect(try !store.files.isPresent(url) && store.files.isPresent(store.shapeFile(second.id, in: folder)))
        #expect(try store.files.isPresent(store.shapeFile(later, in: folder)))
        // Ein anderes Gerät fügte eine Form ein: Der eigene Stand wird nicht darübergeschrieben.
        try store.saveShape(shape(7), modifiedAt: T.at(7), in: folder)
        guard case .changedElsewhere(let foreign?) = try store.savePage(changed, replacing: fewer, noteID: note.id) else {
            Issue.record("fremde Form übersehen")
            return
        }
        #expect(foreign.elements.count == 3)
        let merged = ConflictMerge.pages(base: fewer, local: changed, remote: foreign)
        #expect(merged.elements.count == 4 && merged.elements.last == text)
        #expect(PreviewState.isSource("Formen/\(first.id.uuidString).json") && !PreviewState.isSource("Formen/x.json"))
    }

    @Test("Kopieren: Seite duplizieren, herauslösen, hinzufügen, Notiz duplizieren – die Formen kommen mit, auf Seiten mit eigener Kennung")
    func copying() throws {
        let storage = TempStorage(), store = storage.store
        let note = try store.createNote(kind: .notebook, title: "N", coverColorHex: "#378ADD", now: T.at(0))
        let pageID = note.pageIDs[0]
        var page = try store.loadPage(noteID: note.id, pageID: pageID)
        page.elements = [shape(1)]
        try store.savePage(page, noteID: note.id)
        // Eine Konfliktkopie der Vorlage kommt nicht mit.
        let folder = store.shapesFolder(in: store.paths.page(note.id, pageID))
        try store.files.write(Data("{}".utf8), to: folder.appendingPathComponent(page.elements[0].id.uuidString + " 2.json"))

        let copied = try store.duplicatePage(noteID: note.id, pageID: pageID, now: T.at(2)).page
        let extracted = try store.extractPage(pageID, from: note.id, title: "Zettel", isMove: false, now: T.at(3)).note
        let single = try store.loadPage(noteID: extracted.id, pageID: extracted.pageIDs[0])
        _ = try store.appendNote(extracted.id, to: note.id, isMove: false, now: T.at(4))
        let last = try #require(try store.loadNote(note.id).pageIDs.last)
        let appended = try store.loadPage(noteID: note.id, pageID: last)
        for other in [copied, single, appended] {
            #expect(other.elements.count == 1 && other.elements[0].shape == page.elements[0].shape && other.elements[0].frame == page.elements[0].frame)
            #expect(other.elements[0].id != page.elements[0].id)
        }
        let twin = try store.duplicateNote(note.id, title: "K", now: T.at(5))
        #expect(try store.loadPage(noteID: twin.id, pageID: pageID).elements == page.elements)
    }

    @Test("Whiteboard: Formen unter den übrigen Elementen in eigenen Dateien; Konfliktkopien je Form nach jüngerem Stand")
    func board() throws {
        let storage = TempStorage(), store = storage.store
        let board = try store.createBoard(title: "T", coverColorHex: "#378ADD", now: T.at(0))
        let text = BoardElement(element: .text(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), text: "a"), modifiedAt: T.at(1))
        let first = BoardElement(element: shape(5), modifiedAt: T.at(5))
        try store.saveBoardElement(text, boardID: board.id)
        try store.saveBoardElement(first, boardID: board.id)
        #expect(try store.loadBoardElements(board.id) == [first, text])
        #expect(try store.files.entryNames(in: store.paths.boardElements(board.id)) == [text.id.uuidString + ".json"])

        var newer = first.element
        newer.frame.width = 300
        let folder = store.shapesFolder(in: store.paths.board(board.id))
        try store.files.write(
            try StorageCoding.encode(ShapeFile(element: newer, modifiedAt: T.at(9))), to: folder.appendingPathComponent(first.id.uuidString + " 2.json")
        )
        let resolver = ConflictResolver(store: store) { one, _ in one }
        #expect(try resolver.resolveAll(now: T.at(10)).resolved == 1)
        #expect(try store.loadBoardElements(board.id).first?.element == newer)
        try store.files.write(
            try StorageCoding.encode(ShapeFile(element: first.element, modifiedAt: T.at(2))), to: folder.appendingPathComponent(first.id.uuidString + " 2.json")
        )
        #expect(try resolver.resolveAll(now: T.at(11)).resolved == 1)
        #expect(try store.loadBoardElements(board.id).first?.element == newer, "der ältere Stand verliert")
        try store.removeBoardElement(first.id, boardID: board.id)
        #expect(try store.loadBoardElements(board.id) == [text])
        #expect(throws: (any Error).self) { try StorageCoding.encode(ShapeFile(element: text.element, modifiedAt: T.at(1))) }
    }
}
