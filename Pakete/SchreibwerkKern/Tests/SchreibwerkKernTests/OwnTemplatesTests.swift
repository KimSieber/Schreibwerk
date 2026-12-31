//
//  OwnTemplatesTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.6)
//
//  Zweck: Tests zu den eigenen Vorlagen aus einem Ordner (SW-35): Rubriken
//  und Vorlagen, Kennung aus Rubrik und Dateiname, Suche, Leseweg mit
//  Auffrischen und „noch nicht geladen“.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, TestSupport.
//

import Foundation
@testable import SchreibwerkKern
import SchreibwerkKernTestSupport
import Testing

@Suite("Zeichnen lernen: eigene Vorlagen aus einem Ordner")
struct OwnTemplatesTests {
    @Test("Bilder: JPEG, PNG und HEIC zählen, anderes und Verstecktes nicht; der Name ist der Dateiname ohne Endung")
    func images() {
        #expect(OwnTemplateReader.isImage("Katze.png") && OwnTemplateReader.isImage("Hund.JPG") && OwnTemplateReader.isImage("a.b.jpeg"))
        #expect(OwnTemplateReader.isImage("Foto.HEIC"))
        #expect(!OwnTemplateReader.isImage("Notiz.txt") && !OwnTemplateReader.isImage("Bild.gif") && !OwnTemplateReader.isImage("png"))
        #expect(!OwnTemplateReader.isImage(".versteckt.png") && !OwnTemplateReader.isImage(".png"))
        #expect(OwnTemplateReader.title(of: "Katze.png") == "Katze")
        #expect(OwnTemplateReader.title(of: "a.b.jpeg") == "a.b")
        #expect(OwnTemplateReader.title(of: "ohne") == "ohne" && OwnTemplateReader.title(of: ".png") == ".png")
    }

    @Test("Kennung: aus Rubrik und Name, als Dateiname des Übungsstands gültig, auf jedem Gerät gleich")
    func identifiers() {
        let id = OwnTemplateReader.id(category: "Tiere", fileName: "Katze.png")
        #expect(id.hasPrefix(OwnTemplateReader.idPrefix) && id.count == 37)
        #expect(SketchTemplate.isValidID(id), "taugt als Dateiname unter Zeichnen/")
        #expect(OwnTemplateReader.id(category: "Tiere", fileName: "Katze.png") == id)
        #expect(OwnTemplateReader.id(category: "Tiere", fileName: "Katze.jpg") == id, "dasselbe Bild in anderem Format behält seinen Übungsstand")
        #expect(OwnTemplateReader.id(category: "Tiere", fileName: "Kater.png") != id)
        #expect(OwnTemplateReader.id(category: "Haustiere", fileName: "Katze.png") != id)
        // Umlaute: zerlegt (wie manche Dateisysteme sie liefern) und zusammengesetzt ergeben dieselbe Kennung.
        let composed = "B\u{00E4}r.png", decomposed = "Ba\u{0308}r.png"
        #expect(OwnTemplateReader.id(category: "Tiere", fileName: composed) == OwnTemplateReader.id(category: "Tiere", fileName: decomposed))
        #expect(SketchTemplate.isValidID(OwnTemplateReader.id(category: "", fileName: "")))
    }

    @Test("Ordner lesen: Unterordner sind Rubriken, Bilder direkt im Ordner eine Rubrik mit dessen Namen; tiefere Ebenen nicht")
    func read() throws {
        let temp = TempStorage()
        let root = temp.root.appendingPathComponent("Meine Vorlagen", isDirectory: true)
        let files = FileAccess()
        #expect(throws: StorageError.notFound("Meine Vorlagen")) { try OwnTemplateReader.read(root: root, files: files) }
        try files.createDirectory(root)
        #expect(try OwnTemplateReader.read(root: root, files: files).isEmpty)

        for path in [
            "Tiere/Katze.png", "Tiere/Hund.JPG", "Tiere/Hund.png", "Tiere/liesmich.txt", "Tiere/.versteckt.png", "Tiere/Tief/Maus.png",
            "Blumen/Rose 10.jpeg", "Blumen/Rose 2.jpeg", "Leer/notiz.txt", ".Verborgen/Bild.png", "Haus.heic", "allein.png", "text.md"
        ] {
            try temp.writeRaw("bild", to: root.appendingPathComponent(path))
        }
        let catalog = try OwnTemplateReader.read(root: root, files: files)
        #expect(catalog.categories.map(\.name) == ["Blumen", "Meine Vorlagen", "Tiere"], "nach Namen sortiert; leere und versteckte Ordner fehlen")
        #expect(catalog.category("Blumen")?.templates.map(\.title) == ["Rose 2", "Rose 10"], "Zahlen im Namen zählen als Zahlen")
        #expect(catalog.category("Tiere")?.templates.map(\.title) == ["Hund", "Katze"], "zwei Formate desselben Bilds sind eine Vorlage")
        #expect(catalog.category("Tiere")?.templates.first?.relativePath == "Tiere/Hund.JPG")
        #expect(catalog.category("Meine Vorlagen")?.templates.map(\.relativePath) == ["allein.png", "Haus.heic"])
        #expect(catalog.category("Leer") == nil && catalog.category("Tief") == nil)
        #expect(catalog.templates.count == 6 && !catalog.isEmpty)
        #expect(Set(catalog.templates.map(\.id)).count == 6)
        let cat = try #require(catalog.category("Tiere")?.templates.last)
        #expect(cat.id == OwnTemplateReader.id(category: "Tiere", fileName: "Katze.png") && catalog.template(cat.id) == cat)
        #expect(cat.stamp?.size == 4 && catalog.template("fehlt") == nil)
        #expect(try OwnTemplateReader.imageData(of: cat, root: root, files: files) == Data("bild".utf8))
        #expect(catalog.category("Tiere")?.id == "Tiere")

        // Ein Unterordner mit dem Namen des Ordners: Beide bilden eine Rubrik.
        try temp.writeRaw("bild", to: root.appendingPathComponent("Meine Vorlagen/Baum.png"))
        try temp.writeRaw("bild", to: root.appendingPathComponent("Meine Vorlagen/allein.jpg"))
        let merged = try OwnTemplateReader.read(root: root, files: files)
        #expect(merged.category("Meine Vorlagen")?.templates.map(\.title) == ["allein", "Haus", "Baum"], "gleichnamiges Bild im Unterordner kommt nicht doppelt")

        // Suche: Name oder Rubrik, ohne Rücksicht auf Groß- und Kleinschreibung und Akzente.
        #expect(catalog.search("katze").map(\.title) == ["Katze"])
        #expect(catalog.search("ROSE blumen").map(\.title) == ["Rose 2", "Rose 10"])
        #expect(catalog.search("tiere").count == 2 && catalog.search("gibtsnicht").isEmpty)
        #expect(catalog.search("  ").count == 6)
    }

    @Test("Leseweg: Der Ordner wird aufgefrischt; was noch nicht geladen ist, heißt „noch nicht geladen“ – nie „leer“")
    func readPath() throws {
        let temp = TempStorage()
        let double = ProviderDouble(root: temp.root)
        let settings = RefreshSettings(level: .coordinated, directoryDeadline: 1, fileDeadline: 1, maxAge: 0)
        let files = FileAccess(backend: double, settings: settings)
        let root = temp.root.appendingPathComponent("Vorlagen", isDirectory: true)
        try files.write(Data("a".utf8), to: root.appendingPathComponent("Tiere/Katze.png"))
        #expect(try OwnTemplateReader.read(root: root, files: files).templates.map(\.title) == ["Katze"])
        #expect(double.refreshCount("Vorlagen") >= 1 && double.refreshCount("Vorlagen/Tiere") >= 1, "aufgelistet wird erst nach dem Auffrischen")

        // Der Anbieter hat ein neues Bild, das hier noch nicht angekommen ist: Nach dem Auffrischen steht es in der Liste.
        double.remoteWrite(Data("b".utf8), at: "Vorlagen/Tiere/Hund.png", isPlaceholder: true)
        let listed = try OwnTemplateReader.read(root: root, files: files)
        #expect(listed.templates.map(\.title) == ["Hund", "Katze"])
        let dog = try #require(listed.template(OwnTemplateReader.id(category: "Tiere", fileName: "Hund.png")))
        #expect(try OwnTemplateReader.imageData(of: dog, root: root, files: files) == Data("b".utf8), "das Lesen lädt das Bild")
        #expect(throws: StorageError.self) {
            try OwnTemplateReader.imageData(of: OwnTemplate(id: "x", title: "x", category: "Tiere", relativePath: "Tiere/fehlt.png"), root: root, files: files)
        }
    }
}
