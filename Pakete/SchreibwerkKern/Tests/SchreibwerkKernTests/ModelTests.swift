//
//  ModelTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Prüft das Datenmodell und seine JSON-Kodierung.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Datenmodell")
struct ModelTests {
    @Test("Notiz übersteht Schreiben und Lesen unverändert")
    func noteRoundTrip() throws {
        let note = NoteMetadata(
            kind: .notebook, title: "Biologie", coverColorHex: "#1D9E75", folderID: UUID(),
            createdAt: T.at(0), modifiedAt: T.at(60), trashedAt: T.at(120),
            pageIDs: [UUID(), UUID()], defaultPaper: PaperSettings(style: .squared, format: .a5Portrait)
        )
        let data = try StorageCoding.encode(note)
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains("\"title\" : \"Biologie\""))
        #expect(text.contains("2026-01-01T00:01:00Z"))
        #expect(try StorageCoding.decode(NoteMetadata.self, from: data, name: "notiz.json") == note)
        #expect(note.isTrashed)
        #expect(note.formatVersion == StorageFormat.current)
    }

    @Test("Unbekannte Schlüssel werden übergangen, beschädigte Daten gemeldet")
    func decodingTolerance() throws {
        let json = """
        {"formatVersion":1,"id":"\(UUID().uuidString)","name":"Privat","colorHex":"#378ADD",
         "createdAt":"2026-01-01T00:00:00Z","modifiedAt":"2026-01-01T00:00:00Z","spaeter":"x"}
        """
        let folder = try StorageCoding.decode(LibraryFolder.self, from: Data(json.utf8), name: "a.json")
        #expect(folder.name == "Privat")
        #expect(throws: StorageError.unreadable("kaputt.json")) {
            try StorageCoding.decode(LibraryFolder.self, from: Data("{".utf8), name: "kaputt.json")
        }
    }

    @Test("Formatversion: gleiche und ältere gehen, neuere nicht")
    func versionCheck() throws {
        try StorageCoding.checkVersion(StorageFormat.current)
        try StorageCoding.checkVersion(0)
        #expect(throws: StorageError.newerFormat(StorageFormat.current + 1)) {
            try StorageCoding.checkVersion(StorageFormat.current + 1)
        }
    }

    @Test("Seite: Größe aus dem Papierformat, Verweise und Text")
    func pageBasics() throws {
        var page = PageMetadata(paper: .standard, createdAt: T.at(0), modifiedAt: T.at(0))
        #expect(page.size == PageSize(width: 595, height: 842))
        #expect(page.referencedAttachments.isEmpty)
        #expect(page.typedText.isEmpty)
        page.background = PageBackground(attachment: "a.pdf", pageIndex: 2)
        page.elements = [
            .text(frame: PageFrame(x: 10, y: 10, width: 100, height: 40), text: "Zelle"),
            .image(frame: PageFrame(x: 0, y: 0, width: 50, height: 50), attachment: "b.jpg"),
            .text(frame: PageFrame(x: 10, y: 60, width: 100, height: 40), text: ""),
            .text(frame: PageFrame(x: 10, y: 90, width: 100, height: 40), text: "Kern", fontSize: 20, colorHex: "#E24B4A"),
        ]
        #expect(page.referencedAttachments == ["a.pdf", "b.jpg"])
        #expect(page.typedText == "Zelle\nKern")
        #expect(page.elements[0].fontSize == PageElement.defaultFontSize)
        #expect(page.elements[0].colorHex == PageElement.defaultColorHex)
        #expect(page.elements[1].kind == .image)
        let data = try StorageCoding.encode(page)
        #expect(try StorageCoding.decode(PageMetadata.self, from: data, name: "seite.json") == page)
        let custom = PageMetadata(paper: .standard, size: PageSize(width: 300, height: 200), createdAt: T.at(0), modifiedAt: T.at(0))
        #expect(custom.size.cgSize == CGSize(width: 300, height: 200))
    }

    @Test("Rahmen: Umrechnung und Begrenzung auf die Seite")
    func frames() {
        let frame = PageFrame(CGRect(x: 1, y: 2, width: 3, height: 4))
        #expect(frame == PageFrame(x: 1, y: 2, width: 3, height: 4))
        #expect(frame.cgRect == CGRect(x: 1, y: 2, width: 3, height: 4))
        #expect(PageSize(CGSize(width: 5, height: 6)) == PageSize(width: 5, height: 6))
        let page = PageSize(width: 200, height: 100)
        #expect(PageFrame(x: -20, y: 90, width: 50, height: 50).clamped(to: page)
            == PageFrame(x: 0, y: 50, width: 50, height: 50))
        #expect(PageFrame(x: 180, y: -5, width: 500, height: 5).clamped(to: page)
            == PageFrame(x: 0, y: 0, width: 200, height: 24))
        #expect(PageFrame(x: 10, y: 10, width: 30, height: 30).clamped(to: page)
            == PageFrame(x: 10, y: 10, width: 30, height: 30))
    }

    @Test("Rahmen: Ein neuer Rahmen rückt von der Ecke vorhandener Rahmen ab")
    func staggeredFrames() {
        let wanted = PageFrame(x: 100, y: 200, width: 260, height: 48)
        #expect(wanted.staggered(past: []) == wanted)
        #expect(wanted.staggered(past: [PageFrame(x: 300, y: 200, width: 10, height: 10)]) == wanted)
        let first = PageFrame(x: 100.4, y: 199.7, width: 80, height: 80)
        #expect(wanted.staggered(past: [first]) == PageFrame(x: 128, y: 228, width: 260, height: 48))
        let second = PageFrame(x: 128, y: 228, width: 260, height: 48)
        #expect(wanted.staggered(past: [second, first], step: 10) == PageFrame(x: 110, y: 210, width: 260, height: 48))
        #expect(wanted.staggered(past: [first, second]) == PageFrame(x: 156, y: 256, width: 260, height: 48))
        let row = (0..<20).map { PageFrame(x: 100 + Double($0) * 28, y: 200 + Double($0) * 28, width: 5, height: 5) }
        #expect(wanted.staggered(past: row, tries: 3) == PageFrame(x: 184, y: 284, width: 260, height: 48))
    }

    @Test("Kennzeichnung der Ablage")
    func marker() throws {
        let marker = StorageMarker(createdAt: T.at(5))
        #expect(marker.formatVersion == StorageFormat.current)
        let data = try StorageCoding.encode(marker)
        #expect(try StorageCoding.decode(StorageMarker.self, from: data, name: "m") == marker)
    }

    @Test("Pfade der Ablage")
    func paths() throws {
        let root = URL(fileURLWithPath: "/tmp/ablage", isDirectory: true)
        let paths = StoragePaths(root: root)
        let note = UUID(), page = UUID(), folder = UUID()
        #expect(paths.marker.path == "/tmp/ablage/schreibwerk.json")
        #expect(paths.folderFile(folder).path == "/tmp/ablage/Ordner/\(folder.uuidString).json")
        #expect(paths.noteFile(note).path == "/tmp/ablage/Notizen/\(note.uuidString)/notiz.json")
        #expect(paths.pageItem(StoragePaths.drawingFile, note, page).path
            == "/tmp/ablage/Notizen/\(note.uuidString)/Seiten/\(page.uuidString)/zeichnung.data")
        #expect(try paths.attachment(AttachmentName(checking: "x.pdf"), note).path == "/tmp/ablage/Notizen/\(note.uuidString)/Anhaenge/x.pdf")
    }
}
