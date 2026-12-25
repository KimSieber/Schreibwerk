//
//  AttachmentBoundaryTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1, SW-75)
//
//  Zweck: Tests zu Namen von Anhängen in Editor und Whiteboard: Ein Bild,
//  dessen gespeicherter Name kein einfacher Dateiname ist, erscheint wie
//  ein fehlendes Bild – ohne Fehlermeldung, und ohne dass die Seite, das
//  Element oder eine Datei der Ablage sich ändert. Ein Bild mit
//  gewöhnlichem Namen, den Schreibwerk nicht selbst erzeugt hat, bleibt
//  sichtbar.
//
//  Abgrenzung: Regeln des Namens und Grenze der Ablage → Kern,
//  `AttachmentNameTests`.
//
//  Abhängigkeiten: Testing, SchreibwerkKern, Schreibwerk.
//

import Foundation
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

@Suite("Namen von Anhängen in Editor und Whiteboard (SW-75)")
@MainActor
struct AttachmentBoundaryTests {
    /// Gewöhnlicher Name, wie Schreibwerk ihn nicht selbst erzeugt.
    static let plain = "Urlaub 2025 (1).JPG"
    /// Name, der aus dem Anhangsordner herausführt – zu einem Bild, das es gibt.
    static let climbing = "../bild.jpg"

    /// Alle Dateien unter einem Ordner mit ihrem Inhalt.
    ///
    /// - Parameter root: Ordner.
    /// - Returns: Pfad relativ zum Ordner → Inhalt.
    static func snapshot(_ root: URL) -> [String: Data] {
        let base = root.resolvingSymlinksInPath().path
        var result: [String: Data] = [:]
        let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey])
        while let url = enumerator?.nextObject() as? URL {
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true, let data = try? Data(contentsOf: url) {
                result[String(url.resolvingSymlinksInPath().path.dropFirst(base.count + 1))] = data
            }
        }
        return result
    }

    @Test("Notiz: Ein Bild mit unzulässigem Namen erscheint wie ein fehlendes Bild, eines mit gewöhnlichem Namen bleibt sichtbar")
    func page() async throws {
        let fixture = try EditorFixture()
        let store = fixture.store
        let noteID = fixture.note.id, pageID = fixture.note.pageIDs[0]
        let picture = Support.picture().data
        // Ein Bild im Anhangsordner unter gewöhnlichem Namen, eines daneben – außerhalb des Anhangsordners.
        try FileManager.default.createDirectory(at: store.paths.attachments(noteID), withIntermediateDirectories: true)
        try picture.write(to: store.paths.attachments(noteID).appendingPathComponent(Self.plain))
        try picture.write(to: store.paths.note(noteID).appendingPathComponent("bild.jpg"))
        var page = try store.loadPage(noteID: noteID, pageID: pageID)
        let seen = PageElement.image(frame: PageFrame(x: 10, y: 10, width: 40, height: 20), attachment: Self.plain)
        let hidden = PageElement.image(frame: PageFrame(x: 10, y: 60, width: 40, height: 20), attachment: Self.climbing)
        page.elements = [seen, hidden]
        try store.savePage(page, noteID: noteID)
        let before = Self.snapshot(store.paths.root)

        await fixture.model.open()
        #expect(fixture.model.errorMessage == nil)
        #expect(fixture.model.page?.elements == [seen, hidden], "das Element bleibt, wie es gespeichert ist")
        #expect(fixture.model.images[Self.plain] != nil)
        #expect(fixture.model.images[Self.climbing] == nil)

        // Vorschaubild und PDF entstehen ohne das Bild und ohne Fehler.
        await fixture.model.refreshPreviews()
        #expect(await fixture.model.exportPDF() != nil)
        #expect(fixture.model.errorMessage == nil)

        // Nach einer Änderung an der Seite nennt `seite.json` beide Elemente weiter; das Bild daneben ist unberührt.
        var moved = seen
        moved.frame.x = 30
        fixture.model.updateElements([moved, hidden])
        await fixture.model.close()
        let stored = try store.loadPage(noteID: noteID, pageID: pageID)
        #expect(stored.elements == [moved, hidden])
        let after = Self.snapshot(store.paths.root)
        let notePath = "Notizen/\(noteID.uuidString)/"
        #expect(after[notePath + "bild.jpg"] == picture)
        #expect(after[notePath + "Anhaenge/" + Self.plain] == picture)
        #expect(Set(after.keys).subtracting(before.keys).allSatisfy { $0.hasSuffix("vorschau.jpg") }, "nichts Neues außer Vorschaubildern")
        #expect(Set(before.keys).subtracting(after.keys).isEmpty, "nichts ist entfernt")
    }

    @Test("Whiteboard: Ein Bild mit unzulässigem Namen erscheint wie ein fehlendes Bild, eines mit gewöhnlichem Namen bleibt sichtbar")
    func board() async throws {
        let fixture = try await BoardFixture()
        let id = fixture.boardID
        let picture = Support.picture().data
        try FileManager.default.createDirectory(at: fixture.paths.boardAttachments(id), withIntermediateDirectories: true)
        try picture.write(to: fixture.paths.boardAttachments(id).appendingPathComponent(Self.plain))
        try picture.write(to: fixture.paths.board(id).appendingPathComponent("bild.jpg"))
        let seen = PageElement.image(frame: PageFrame(x: 10, y: 10, width: 40, height: 20), attachment: Self.plain)
        let hidden = PageElement.image(frame: PageFrame(x: 10, y: 60, width: 40, height: 20), attachment: Self.climbing)
        try await fixture.service.perform { store in
            for element in [seen, hidden] {
                try store.saveBoardElement(BoardElement(element: element, modifiedAt: Date(timeIntervalSince1970: 1_767_225_600)), boardID: id)
            }
        }

        let (model, _) = fixture.model()
        await model.open()
        #expect(model.errorMessage == nil)
        #expect(Set(model.elements.map(\.id)) == [seen.id, hidden.id], "das Element bleibt, wie es gespeichert ist")
        #expect(model.images[Self.plain] != nil)
        #expect(model.images[Self.climbing] == nil)
        #expect(await model.renderInput() != nil)

        // Schließen räumt unbenutzte Bilder ab – nie etwas außerhalb des Anhangsordners.
        await model.close()
        #expect(model.errorMessage == nil)
        let stored = try await fixture.service.perform { try $0.loadBoardElements(id) }
        #expect(stored.map(\.element).sorted { $0.frame.y < $1.frame.y } == [seen, hidden])
        #expect(try Data(contentsOf: fixture.paths.board(id).appendingPathComponent("bild.jpg")) == picture)
        #expect(try Data(contentsOf: fixture.paths.boardAttachments(id).appendingPathComponent(Self.plain)) == picture)
        try await Support.remove(fixture.root)
    }
}
