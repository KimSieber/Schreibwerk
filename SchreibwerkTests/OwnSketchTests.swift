//
//  OwnSketchTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.6)
//
//  Zweck: Prüft die eigenen Vorlagen von „Zeichnen lernen“ (SW-35) in der
//  App: Lesezeichen des Ordners, Verkleinern und Zwischenspeichern der
//  Vorschaubilder, den Zustand (Ordner wählen, neu lesen, „Wird geladen …“,
//  nicht erreichbar, entfernen), den Ablauf einer Übung und den Aufbau der
//  Ansichten. Die Bilder werden im Test erzeugt.
//
//  Abhängigkeiten: Testing, SwiftUI, PencilKit, SchreibwerkKern,
//  Schreibwerk, TestSupport.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
@testable import Schreibwerk

/// Ordner mit erzeugten Bildern für einen Test.
@MainActor
final class OwnFolderFixture {
    /// Übergeordneter Ordner des Tests.
    let base = FileManager.default.temporaryDirectory.appendingPathComponent("Eigene-" + UUID().uuidString, isDirectory: true)
    /// Der Ordner für eigene Vorlagen.
    let root: URL
    /// Zwischenspeicher der Vorschaubilder.
    let cache: OwnThumbnailCache
    /// Einstellungen des Geräts.
    let defaults = Support.defaults()

    /// Legt den Ordner mit zwei Rubriken, einem Bild direkt im Ordner und einer Datei an, die kein Bild ist.
    ///
    /// - Throws: Fehler des Dateisystems.
    init() throws {
        root = base.appendingPathComponent("Meine Vorlagen", isDirectory: true)
        cache = OwnThumbnailCache(directory: base.appendingPathComponent("Cache", isDirectory: true))
        try write(Self.png(CGSize(width: 800, height: 400), color: .systemTeal), to: "Tiere/Katze.png")
        try write(Self.png(CGSize(width: 300, height: 600), color: .systemOrange), to: "Tiere/Hund.png")
        try write(Data("kein Bild".utf8), to: "Tiere/Kaputt.png")
        try write(Self.png(CGSize(width: 200, height: 200), color: .systemPink), to: "Blumen/Rose.png")
        try write(Self.png(CGSize(width: 120, height: 90), color: .systemIndigo), to: "Haus.png")
    }

    /// Erzeugt ein einfarbiges Bild mit einem dunklen Strich.
    ///
    /// - Parameters:
    ///   - size: Größe in Bildpunkten.
    ///   - color: Farbe der Fläche.
    /// - Returns: PNG-Daten.
    static func png(_ size: CGSize, color: UIColor) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).pngData { context in
            color.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor.black.setFill()
            context.fill(CGRect(x: size.width * 0.2, y: size.height * 0.45, width: size.width * 0.6, height: max(size.height * 0.1, 2)))
        }
    }

    /// Schreibt eine Datei in den Ordner.
    ///
    /// - Parameters:
    ///   - data: Inhalt.
    ///   - path: Pfad unterhalb des Ordners.
    /// - Throws: Fehler des Dateisystems.
    func write(_ data: Data, to path: String) throws {
        let url = root.appendingPathComponent(path, isDirectory: false)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    /// Zustand der eigenen Vorlagen über diesem Ordner.
    ///
    /// - Parameter makeFiles: Dateizugriff; Vorgabe ist der der App.
    /// - Returns: neuer Zustand mit eigenem Zwischenspeicher.
    func model(makeFiles: ((URL) -> FileAccess)? = nil) -> OwnSketchModel {
        OwnSketchModel(defaults: defaults, cache: cache, makeFiles: makeFiles)
    }

    /// Entfernt alles, was der Test angelegt hat.
    func cleanUp() {
        OwnTemplateFolder.clear(defaults: defaults)
        try? FileManager.default.removeItem(at: base)
    }
}

@Suite("Zeichnen lernen: eigene Vorlagen in der App", .serialized)
@MainActor
struct OwnSketchTests {
    /// Sucht eine Vorlage nach ihrem Namen.
    ///
    /// - Parameters:
    ///   - title: Name der Vorlage.
    ///   - own: Zustand der eigenen Vorlagen.
    /// - Returns: Vorlage.
    /// - Throws: Fehler der Prüfung, wenn es sie nicht gibt.
    private func template(_ title: String, in own: OwnSketchModel) throws -> OwnTemplate {
        try #require(own.catalog.templates.first { $0.title == title })
    }

    @Test("Lesezeichen: kein Ordner, Ordner bereit, nicht erreichbar, vergessen")
    func folder() throws {
        let fixture = try OwnFolderFixture()
        let defaults = fixture.defaults
        #expect(OwnTemplateFolder.resolve(defaults: defaults) == .none)
        try OwnTemplateFolder.save(fixture.root, defaults: defaults)
        guard case .ready(let url) = OwnTemplateFolder.resolve(defaults: defaults) else {
            Issue.record("Der gemerkte Ordner wird nicht wiedergefunden")
            return
        }
        #expect(url.resolvingSymlinksInPath().path == fixture.root.resolvingSymlinksInPath().path)
        #expect(defaults.string(forKey: OwnTemplateFolder.nameKey) == "Meine Vorlagen")

        // Der Ordner ist weg: Die App nennt ihn beim Namen.
        try FileManager.default.removeItem(at: fixture.root)
        #expect(OwnTemplateFolder.resolve(defaults: defaults) == .unreachable("Meine Vorlagen"))
        defaults.set(Data("kein Lesezeichen".utf8), forKey: OwnTemplateFolder.bookmarkKey)
        #expect(OwnTemplateFolder.resolve(defaults: defaults) == .unreachable("Meine Vorlagen"))
        defaults.removeObject(forKey: OwnTemplateFolder.nameKey)
        #expect(OwnTemplateFolder.resolve(defaults: defaults) == .unreachable(""))

        OwnTemplateFolder.clear(defaults: defaults)
        #expect(OwnTemplateFolder.resolve(defaults: defaults) == .none)
        #expect(throws: (any Error).self) {
            try OwnTemplateFolder.save(fixture.base.appendingPathComponent("gibtesnicht", isDirectory: true), defaults: defaults)
        }
        fixture.cleanUp()
    }

    @Test("„-UITestStorage fresh“ vergisst auch den Ordner für eigene Vorlagen")
    func freshStart() throws {
        let fixture = try OwnFolderFixture()
        try OwnTemplateFolder.save(fixture.root, defaults: fixture.defaults)
        _ = StorageLocationResolver.resolve(arguments: [StorageLocationResolver.uiTestArgument, "fresh"], defaults: fixture.defaults)
        #expect(OwnTemplateFolder.resolve(defaults: fixture.defaults) == .none)
        fixture.cleanUp()
    }

    @Test("Bilder: verkleinert beim Entschlüsseln, Vorschaubild als JPEG; der Zwischenspeicher folgt dem Stand der Datei")
    func images() throws {
        let fixture = try OwnFolderFixture()
        let wide = OwnFolderFixture.png(CGSize(width: 800, height: 400), color: .systemTeal)
        let small = try #require(OwnTemplateImage.downsampled(wide, side: 360))
        #expect(small.size == CGSize(width: 360, height: 180))
        #expect(OwnTemplateImage.downsampled(Data("kein Bild".utf8), side: 360) == nil && OwnTemplateImage.downsampled(Data(), side: 360) == nil)
        let thumbnail = try #require(OwnTemplateImage.thumbnailData(wide))
        #expect(UIImage(data: thumbnail)?.size == CGSize(width: 360, height: 180) && thumbnail.count < wide.count * 4)
        #expect(OwnTemplateImage.thumbnailData(Data("kein Bild".utf8)) == nil)

        let plain = OwnTemplate(id: "eigenabc", title: "Katze", category: "Tiere", relativePath: "Tiere/Katze.png")
        let stamped = OwnTemplate(
            id: "eigenabc", title: "Katze", category: "Tiere", relativePath: "Tiere/Katze.png",
            stamp: FileStamp(modified: Date(timeIntervalSince1970: 1_800_000_000.25), size: 77)
        )
        #expect(OwnThumbnailCache.key(for: plain) == "eigenabc")
        #expect(OwnThumbnailCache.key(for: stamped) == "eigenabc-77-1800000000250")

        let cache = fixture.cache
        #expect(cache.load("a") == nil)
        cache.store(thumbnail, key: "a")
        cache.store(thumbnail, key: "b")
        #expect(cache.load("a") == thumbnail && cache.file("a").lastPathComponent == "a.jpg")
        cache.prune(keeping: ["b"])
        #expect(cache.load("a") == nil && cache.load("b") == thumbnail)
        cache.clear()
        #expect(cache.load("b") == nil)
        cache.prune(keeping: [])
        #expect(OwnThumbnailCache.standard.directory.lastPathComponent == "EigeneVorlagen")
        fixture.cleanUp()
    }

    @Test("Zustand: Ordner wählen, Rubriken und Vorlagen, Vorschaubilder, Suche, neu lesen, Ordner entfernen")
    func model() async throws {
        let fixture = try OwnFolderFixture()
        let own = fixture.model()
        await own.reload()
        #expect(own.phase == .none && !own.hasFolder && own.catalog.isEmpty && own.folderName == nil)

        await own.choose(fixture.root)
        #expect(own.phase == .ready && own.hasFolder && own.folderName == "Meine Vorlagen" && own.errorMessage == nil)
        #expect(own.catalog.categories.map(\.name) == ["Blumen", "Meine Vorlagen", "Tiere"])
        #expect(own.catalog.category("Tiere")?.templates.map(\.title) == ["Hund", "Kaputt", "Katze"])
        #expect(own.results("katze").map(\.title) == ["Katze"] && own.results("blumen").map(\.title) == ["Rose"])

        // Vorschaubilder: verkleinert, im Zwischenspeicher abgelegt; eine Datei, die kein Bild ist, bekommt keins.
        let cat = try template("Katze", in: own)
        let broken = try template("Kaputt", in: own)
        #expect(own.thumbnail(of: cat) == nil && !own.isBroken(cat))
        let loaded1 = await own.loadThumbnail(cat)
        #expect(loaded1)
        #expect(own.thumbnail(of: cat)?.size == CGSize(width: 360, height: 180))
        #expect(fixture.cache.load(OwnThumbnailCache.key(for: cat)) != nil)
        let loaded2 = await own.loadThumbnail(cat)
        #expect(loaded2, "ein vorhandenes Vorschaubild wird nicht neu gerechnet")
        let loaded3 = await own.loadThumbnail(broken)
        #expect(loaded3)
        #expect(own.isBroken(broken) && own.thumbnail(of: broken) == nil)
        let loaded4 = await own.loadThumbnail(broken)
        #expect(loaded4)
        if case .ready(let image) = await own.loadImage(cat) {
            #expect(image.size == CGSize(width: 800, height: 400), "zum Üben kommt das Bild in voller Größe")
        } else {
            Issue.record("Das Bild zum Üben fehlt")
        }
        let unreadable = await own.loadImage(broken)
        #expect(unreadable == .failed)

        // Ein zweiter Zustand nimmt das Vorschaubild aus dem Zwischenspeicher.
        let second = fixture.model()
        await second.reload()
        #expect(second.phase == .ready)
        let loaded5 = await second.loadThumbnail(try template("Katze", in: second))
        #expect(loaded5)
        #expect(second.thumbnail(of: try template("Katze", in: second)) != nil)

        // Übungsstand je Rubrik.
        let animals = try #require(own.catalog.category("Tiere"))
        #expect(OwnSketchModel.practicedCount(in: animals) { $0 == cat.id ? 2 : 0 } == 1)

        // Neu lesen: Ein entferntes Bild verschwindet samt Vorschaubild, ein neues erscheint.
        try FileManager.default.removeItem(at: fixture.root.appendingPathComponent("Tiere/Katze.png"))
        try fixture.write(OwnFolderFixture.png(CGSize(width: 100, height: 100), color: .systemGreen), to: "Tiere/Maus.png")
        await own.reload()
        #expect(own.catalog.category("Tiere")?.templates.map(\.title) == ["Hund", "Kaputt", "Maus"])
        #expect(own.thumbnail(of: cat) == nil && own.isBroken(broken))
        await own.reload()
        #expect(own.phase == .ready, "unverändert gelesen bleibt der Stand stehen")

        // Der Ordner ist weg: gemeldet, die Liste ist leer.
        try FileManager.default.removeItem(at: fixture.root)
        await own.reload()
        #expect(own.phase == .unreachable && own.catalog.isEmpty && own.folderName == "Meine Vorlagen" && own.hasFolder)
        let nothing = await own.loadThumbnail(cat)
        #expect(nothing, "ohne Ordner ist nichts zu laden")
        let missing = await own.loadImage(cat)
        #expect(missing == .failed)
        try fixture.write(OwnFolderFixture.png(CGSize(width: 300, height: 600), color: .systemOrange), to: "Tiere/Hund.png")
        await own.choose(fixture.root)
        #expect(own.phase == .ready && own.catalog.templates.map(\.title) == ["Hund"])

        // Ordner entfernen: Der Ordner selbst bleibt unberührt.
        own.remove()
        #expect(own.phase == .none && own.catalog.isEmpty && own.folderName == nil)
        #expect(FileManager.default.fileExists(atPath: fixture.root.appendingPathComponent("Tiere/Hund.png").path))
        #expect(OwnTemplateFolder.resolve(defaults: fixture.defaults) == .none)

        // Ein Ordner, der sich nicht merken lässt, wird gemeldet.
        await own.choose(fixture.base.appendingPathComponent("gibtesnicht", isDirectory: true))
        #expect(own.errorMessage != nil && own.phase == .none)
        fixture.cleanUp()
    }

    @Test("Leseweg: Solange der Ordner oder ein Bild noch nicht geladen ist, heißt es „Wird geladen …“; es wird erneut versucht")
    func loading() async throws {
        let fixture = try OwnFolderFixture()
        let double = ProviderDouble(root: fixture.base)
        let settings = RefreshSettings(level: .coordinated, directoryDeadline: 0.2, fileDeadline: 0.2, maxAge: 0)
        let own = fixture.model { _ in FileAccess(backend: double, settings: settings) }
        let interval = OwnSketchModel.retryInterval
        OwnSketchModel.retryInterval = .milliseconds(50)
        defer { OwnSketchModel.retryInterval = interval }

        // Der Anbieter antwortet nicht: nichts wird als leer gezeigt.
        double.refreshArrives = false
        await own.choose(fixture.root)
        #expect(own.phase == .loading && own.catalog.isEmpty)
        #expect(OwnFolderText.notice(phase: own.phase, name: own.folderName, isEmpty: own.catalog.isEmpty) == "Wird geladen …")
        double.refreshArrives = true
        await own.waitForRetry()
        #expect(own.phase == .ready && own.catalog.templates.count == 5)

        // Fällt der Anbieter später aus, bleibt der gelesene Stand stehen.
        double.refreshArrives = false
        await own.reload()
        #expect(own.phase == .loading && own.catalog.templates.count == 5)
        #expect(OwnFolderText.notice(phase: own.phase, name: own.folderName, isEmpty: own.catalog.isEmpty) == nil)
        double.refreshArrives = true
        await own.waitForRetry()
        #expect(own.phase == .ready)

        // Ein Bild, das beim Anbieter liegt und hier noch nicht geladen ist.
        double.remoteWrite(OwnFolderFixture.png(CGSize(width: 64, height: 64), color: .systemRed), at: "Meine Vorlagen/Tiere/Igel.png", isPlaceholder: true)
        await own.reload()
        let hedgehog = try template("Igel", in: own)
        double.downloadDelay = 5
        let early = await own.loadThumbnail(hedgehog)
        #expect(!early)
        #expect(own.thumbnail(of: hedgehog) == nil && !own.isBroken(hedgehog))
        let pending = await own.loadImage(hedgehog)
        #expect(pending == .pending)

        // Der Ablauf der Übung versucht es selbst erneut, bis das Bild da ist.
        let pause = OwnSketchSession.retryInterval
        OwnSketchSession.retryInterval = .milliseconds(50)
        defer { OwnSketchSession.retryInterval = pause }
        let session = OwnSketchSession(template: hedgehog)
        let waiting = Task { await session.loadImage(from: own) }
        try await Task.sleep(for: .milliseconds(200))
        #expect(session.image == nil && !session.isImageMissing)
        double.downloadDelay = 0
        await waiting.value
        #expect(session.image?.size == CGSize(width: 64, height: 64))
        let loaded6 = await own.loadThumbnail(hedgehog)
        #expect(loaded6)
        #expect(own.thumbnail(of: hedgehog) != nil)

        // Wird inzwischen der Ordner entfernt, kommt ein spätes Ergebnis nicht mehr an.
        double.refreshArrives = false
        await own.reload()
        own.remove()
        await own.waitForRetry()
        #expect(own.phase == .none && own.catalog.isEmpty)
        fixture.cleanUp()
    }

    @Test("Ablauf der Übung: Durchpausen und Frei üben, Deckkraft, Leeren; ein unlesbares Bild wird gemeldet")
    func session() async throws {
        let fixture = try OwnFolderFixture()
        let own = fixture.model()
        await own.choose(fixture.root)
        let session = OwnSketchSession(template: try template("Katze", in: own))
        #expect(session.mode == .trace && session.opacity == OwnSketchSession.standardOpacity && session.drawing.strokes.isEmpty)
        #expect(OwnSketchSession.opacityRange.contains(session.opacity))
        #expect(OwnSketchMode.allCases.map(\.title) == ["Durchpausen", "Frei üben"] && OwnSketchMode.trace.id == "trace")
        let stroke = Support.stroke([CGPoint(x: 20, y: 40), CGPoint(x: 120, y: 40), CGPoint(x: 220, y: 40)])
        session.traceDrawing = PKDrawing(strokes: [stroke])
        #expect(session.drawing.strokes.count == 1 && session.hint.contains("Deckkraft"))
        session.mode = .free
        #expect(session.drawing.strokes.isEmpty && !session.hint.contains("Deckkraft"))
        session.freeDrawing = PKDrawing(strokes: [stroke, stroke])
        #expect(session.drawing.strokes.count == 2)
        session.clear()
        #expect(session.freeDrawing.strokes.isEmpty && session.traceDrawing.strokes.count == 1)
        session.mode = .trace
        session.clear()
        #expect(session.traceDrawing.strokes.isEmpty)

        await session.loadImage(from: own)
        #expect(session.image?.size == CGSize(width: 800, height: 400) && !session.isImageMissing)
        let broken = OwnSketchSession(template: try template("Kaputt", in: own))
        await broken.loadImage(from: own)
        #expect(broken.image == nil && broken.isImageMissing)
        fixture.cleanUp()
    }

    @Test("Eine Übung mit eigenem Bild wird als lose Notiz abgelegt und als geübt markiert – unter der Kennung aus Rubrik und Name")
    func practice() async throws {
        let fixture = try OwnFolderFixture()
        let own = fixture.model()
        await own.choose(fixture.root)
        let cat = try template("Katze", in: own)
        let (library, root) = Support.library()
        await library.reload()
        let sketches = SketchModel(service: library.service)
        await sketches.reload()
        await sketches.markPracticed(cat.id)
        #expect(sketches.count(cat.id) == 1 && sketches.errorMessage == nil)
        #expect(cat.id == OwnTemplateReader.id(category: "Tiere", fileName: "Katze.png"))
        let other = SketchModel(service: library.service)
        await other.reload()
        #expect(other.count(cat.id) == 1, "der Übungsstand liegt in der Ablage")

        let stroke = Support.stroke([CGPoint(x: 20, y: 40), CGPoint(x: 120, y: 40), CGPoint(x: 220, y: 40)])
        let nothing = await sketches.adopt(PKDrawing(), side: 300, title: cat.title, into: library)
        #expect(nothing == nil)
        let note = try #require(await sketches.adopt(PKDrawing(strokes: [stroke]), side: 300, title: cat.title, into: library))
        #expect(note.title == "Katze" && note.kind == .looseNote)
        #expect(SketchPracticeBar.statusLine(count: 1, isLoaded: true, adoptedTitle: nil) == "1-mal geübt")
        #expect(SketchPracticeBar.statusLine(count: 0, isLoaded: true, adoptedTitle: "Katze") == "Noch nicht geübt · Als lose Notiz „Katze“ abgelegt")
        #expect(SketchPracticeBar.statusLine(count: 0, isLoaded: false, adoptedTitle: nil) == "Wird geladen …")
        await library.waitForIndexing()
        try await Support.remove(root)
        fixture.cleanUp()
    }

    @Test("Texte zum Ordner: Einstellungen und Meldung unter den eingebauten Vorlagen")
    func texts() {
        #expect(OwnFolderText.location(phase: .none, name: nil) == "Kein Ordner gewählt")
        #expect(OwnFolderText.location(phase: .ready, name: "Bilder") == "Bilder" && OwnFolderText.location(phase: .loading, name: nil) == "")
        #expect(OwnFolderText.location(phase: .unreachable, name: "Bilder") == "„Bilder“ – nicht erreichbar")
        #expect(OwnFolderText.notice(phase: .none, name: nil, isEmpty: true)?.hasPrefix("Wähle einen Ordner mit Bildern.") == true)
        #expect(OwnFolderText.notice(phase: .unreachable, name: "Bilder", isEmpty: true)?.contains("„Bilder“ ist nicht erreichbar") == true)
        #expect(OwnFolderText.notice(phase: .ready, name: "Bilder", isEmpty: true) == "Der Ordner „Bilder“ enthält keine Bilder.")
        #expect(OwnFolderText.notice(phase: .ready, name: "Bilder", isEmpty: false) == nil)
    }

    @Test("Die Ansichten bauen sich auf: Abschnitt in jedem Stand, Rubrik, Suche, Üben in beiden Arten, Einstellungen")
    func views() async throws {
        let fixture = try OwnFolderFixture()
        let own = fixture.model()
        let (library, root) = Support.library()
        await library.reload()
        let sketches = SketchModel(service: library.service)
        var opened: [String] = []
        let phone = CGSize(width: 390, height: 800)

        // Kein Ordner gewählt.
        await Support.renderAndWait(NavigationStack { SketchBrowserView(library: library, sketches: sketches, own: own) }, milliseconds: 300)
        Support.render(OwnSketchSection(own: own, sketches: sketches) { opened.append($0.name) }, size: phone)
        Support.render(NavigationStack { OwnCategoryView(name: "Tiere", own: own, sketches: sketches, library: library) })

        await own.choose(fixture.root)
        let cat = try template("Katze", in: own)
        await sketches.markPracticed(cat.id)
        await Support.renderAndWait(NavigationStack { SketchBrowserView(library: library, sketches: sketches, own: own) }, milliseconds: 500)
        await Support.renderAndWait(OwnSketchSection(own: own, sketches: sketches) { opened.append($0.name) }, size: phone, milliseconds: 300)
        await Support.renderAndWait(NavigationStack { OwnCategoryView(name: "Tiere", own: own, sketches: sketches, library: library) }, milliseconds: 500)
        // Die Kacheln laden ihre Vorschaubilder im Hintergrund; unter Last dauert das länger als das Zeichnen der Ansicht.
        let broken = try template("Kaputt", in: own)
        for _ in 0 ..< 100 where own.thumbnail(of: cat) == nil || !own.isBroken(broken) {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(own.thumbnail(of: cat) != nil, "die Kachel lädt ihr Vorschaubild")
        #expect(own.isBroken(try template("Kaputt", in: own)))
        Support.render(OwnTile(template: cat, own: own, practiced: 2), size: CGSize(width: 160, height: 220))
        Support.render(OwnTile(template: try template("Kaputt", in: own), own: own, practiced: 0), size: CGSize(width: 160, height: 220))
        Support.render(OwnGrid(templates: own.catalog.templates, own: own, practiced: sketches.count) { opened.append($0.title) }, size: CGSize(width: 500, height: 500))
        #expect(opened.isEmpty)

        // Suche: eingebaute und eigene Vorlagen, nur eigene, nichts.
        for text in ["haus", "katze", "gibtesnicht"] {
            sketches.searchText = text
            await Support.renderAndWait(NavigationStack { SketchBrowserView(library: library, sketches: sketches, own: own) }, milliseconds: 300)
        }
        sketches.searchText = "haus"
        #expect(own.results("haus").map(\.title) == ["Haus"])
        #expect(!sketches.results.isEmpty)
        #expect(own.results("gibtesnicht").isEmpty)
        sketches.searchText = ""

        // Üben: beide Arten, breit und schmal; ein unlesbares Bild.
        for size in [CGSize(width: 820, height: 1180), phone] {
            await Support.renderAndWait(NavigationStack { OwnPracticeView(template: cat, own: own, sketches: sketches, library: library) }, size: size, milliseconds: 400)
        }
        await Support.renderAndWait(NavigationStack { OwnPracticeView(template: broken, own: own, sketches: sketches, library: library) }, milliseconds: 400)

        // Einstellungen: Ort des Ordners und die Knöpfe.
        let app = AppModel(arguments: [StorageLocationResolver.uiTestArgument, "keep"], defaults: fixture.defaults)
        await app.ownTemplates.reload()
        #expect(app.ownTemplates.phase == .ready && app.ownTemplates.folderName == "Meine Vorlagen")
        await Support.renderAndWait(SettingsView(app: app), milliseconds: 300)
        Support.render(Form { OwnFolderControls(own: own) }, size: phone)
        own.errorMessage = "Fehler"
        Support.render(Form { OwnFolderControls(own: own) }, size: phone)

        // Nicht erreichbar und leer.
        try FileManager.default.removeItem(at: fixture.root)
        await own.reload()
        #expect(own.phase == .unreachable)
        Support.render(OwnSketchSection(own: own, sketches: sketches) { opened.append($0.name) })
        let empty = fixture.base.appendingPathComponent("Leer", isDirectory: true)
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        await own.choose(empty)
        #expect(own.phase == .ready && own.catalog.isEmpty && own.folderName == "Leer")
        Support.render(OwnSketchSection(own: own, sketches: sketches) { opened.append($0.name) })
        own.remove()
        await library.waitForIndexing()
        try await Support.remove(root)
        fixture.cleanUp()
    }
}
