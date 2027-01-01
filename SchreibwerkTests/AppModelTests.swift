//
//  AppModelTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.4: Bereich „Whiteboards“)
//
//  Zweck: Prüft die Wahl des Ablageordners (Lesezeichen, Testordner,
//  nicht erreichbarer Ordner), den Ordnerwechsel im App-Zustand, die
//  Fehlertexte, das Zusammenführen von Zeichnungen und die Anzeigenamen.
//
//  Abhängigkeiten: Testing, Foundation, PencilKit, SchreibwerkKern,
//  WerkDesign, Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
import WerkDesign
@testable import Schreibwerk

@Suite("Ablageort")
struct StorageLocationTests {
    @Test("Ohne Wahl gilt der Dokumentenordner der App")
    func appDocuments() {
        let resolution = StorageLocationResolver.resolve(arguments: [], defaults: Support.defaults())
        #expect(resolution == .ready(StorageLocation(root: StorageLocationResolver.documentsDirectory(), kind: .appDocuments)))
    }

    @Test("Testordner: leer oder beibehalten")
    func uiTestDirectory() throws {
        let defaults = Support.defaults()
        let fresh = StorageLocationResolver.resolve(arguments: ["-UITestStorage", "fresh"], defaults: defaults)
        guard case .ready(let location) = fresh else {
            Issue.record("Testordner fehlt")
            return
        }
        #expect(location.kind == .uiTest)
        let marker = location.root.appendingPathComponent("bleibt.txt")
        try Data("x".utf8).write(to: marker)
        _ = StorageLocationResolver.resolve(arguments: ["-UITestStorage", "keep"], defaults: defaults)
        #expect(FileManager.default.fileExists(atPath: marker.path))
        _ = StorageLocationResolver.resolve(arguments: ["-UITestStorage"], defaults: defaults)
        #expect(!FileManager.default.fileExists(atPath: marker.path))
    }

    @Test("Gewählter Ordner wird über das Lesezeichen wiedergefunden; fehlt er, wird das gemeldet")
    func bookmark() throws {
        let defaults = Support.defaults()
        let folder = Support.emptyDirectory()
        StorageLocationResolver.remember(try StorageLocationResolver.bookmark(for: folder), defaults: defaults)
        guard case .ready(let location) = StorageLocationResolver.resolve(arguments: [], defaults: defaults) else {
            Issue.record("Ordner nicht gefunden")
            return
        }
        #expect(location.kind == .custom)
        #expect(location.root.standardizedFileURL.path == folder.standardizedFileURL.path)
        try FileManager.default.removeItem(at: folder)
        #expect(StorageLocationResolver.resolve(arguments: [], defaults: defaults) == .unavailable)
        defaults.set(Data("kein Lesezeichen".utf8), forKey: StorageLocationResolver.bookmarkKey)
        #expect(StorageLocationResolver.resolve(arguments: [], defaults: defaults) == .unavailable)
        StorageLocationResolver.clearBookmark(defaults: defaults)
        #expect(defaults.data(forKey: StorageLocationResolver.bookmarkKey) == nil)
    }
}

@Suite("App-Zustand")
struct AppModelTests {
    @Test("Start im Testordner, Wechsel in einen gewählten Ordner nimmt die Notizen mit")
    func switchFolder() async throws {
        let defaults = Support.defaults()
        let app = AppModel(arguments: ["-UITestStorage", "fresh"], defaults: defaults)
        #expect(app.phase == .loading)
        await app.start()
        #expect(app.phase == .ready)
        #expect(app.location?.kind == .uiTest)
        let library = try #require(app.library)
        await library.createNote(kind: .notebook, title: "Mitgenommen", coverColorHex: "#378ADD", paper: .standard, folderID: nil)

        let target = Support.emptyDirectory()
        #expect(app.isFirstFolderChoice)
        #expect(!app.lock.isEnabled)
        // Schmale Geräte zeigen die Seitenleiste ohne gewählten Bereich; das bleibt beim Ordnerwechsel so.
        library.selectedSection = nil
        library.sortOrder = .title
        await app.useFolder(target)
        #expect(app.library !== library)
        #expect(app.library?.selectedSection == nil, "der Ordnerwechsel wählt keinen Bereich (sonst schließt das iPhone die Einstellungen)")
        #expect(app.library?.sortOrder == .title)
        #expect(!app.isFirstFolderChoice)
        #expect(app.location?.kind == .custom)
        #expect(app.library?.snapshot.notes.map(\.title) == ["Mitgenommen"])
        #expect(app.notice == String(localized: "Der Ordner ist eingerichtet. Deine bisherigen Notizen wurden dorthin kopiert."))

        let folder = await app.library?.createFolder(name: "Schule", colorHex: "#378ADD")
        let folderID = try #require(folder).id
        app.library?.selectedSection = .folder(folderID)
        await app.useFolder(target)
        #expect(app.notice == String(localized: "Der Ordner ist eingerichtet."))
        #expect(app.library?.selectedSection == .folder(folderID), "ein Ordner, den es weiter gibt, bleibt gewählt")

        let restarted = AppModel(arguments: [], defaults: defaults)
        await restarted.start()
        #expect(restarted.location?.kind == .custom)
        #expect(restarted.library?.snapshot.notes.count == 1)

        try await Support.remove(target)
        let broken = AppModel(arguments: [], defaults: defaults)
        await broken.start()
        #expect(broken.phase == .storageUnavailable)
        #expect(broken.library == nil)
        await broken.useAppDocuments()
        #expect(broken.phase == .ready)
        #expect(broken.location?.kind == .appDocuments)
        #expect(defaults.data(forKey: StorageLocationResolver.bookmarkKey) == nil)
    }

    @Test("Ordner aus neuerer Version wird beim Wechsel abgelehnt; der bisherige Ordner bleibt, auch nach einem Neustart")
    func switchToNewerFolder() async throws {
        let defaults = Support.defaults()
        let app = AppModel(arguments: ["-UITestStorage", "fresh"], defaults: defaults)
        await app.start()
        let target = Support.emptyDirectory()
        let store = LibraryStore(root: target)
        try store.files.write(Data("{\"formatVersion\":99,\"createdAt\":\"2026-01-01T00:00:00Z\"}".utf8), to: store.paths.marker)
        await app.useFolder(target)
        let notice = try #require(app.notice)
        #expect(notice.contains(ErrorText.message(for: StorageError.newerFormat(99))), "die Meldung nennt den Grund")
        #expect(notice.contains("bisherigen Ordner"), "und sagt, dass der bisherige Ordner bleibt")
        #expect(app.location?.kind == .uiTest)
        #expect(defaults.data(forKey: StorageLocationResolver.bookmarkKey) == nil, "der abgelehnte Ordner ist nicht gemerkt (SW-76)")
        #expect(app.isFirstFolderChoice)
    }

    @Test("Das Kopieren beim Ordnerwechsel scheitert: Der bisherige Ordner bleibt, auch nach einem Neustart; ein erneuter Versuch baut auf dem Kopierten auf (SW-76)")
    func switchFails() async throws {
        let defaults = Support.defaults()
        let app = AppModel(arguments: ["-UITestStorage", "fresh"], defaults: defaults)
        await app.start()
        // Ein erster gewählter Ordner ist in Kraft und gemerkt.
        let old = Support.emptyDirectory()
        await app.useFolder(old)
        let library = try #require(app.library)
        let note = try #require(await library.createNote(kind: .notebook, title: "Bleibt", coverColorHex: "#378ADD", paper: .standard, folderID: nil))
        let folder = try #require(await library.createFolder(name: "Schule", colorHex: "#378ADD"))
        app.notice = nil

        // Im neuen Ordner lassen sich keine Notizen ablegen: Ordner der Bibliothek kommen an, die Notiz nicht.
        let target = Support.emptyDirectory()
        let paths = StoragePaths(root: target)
        try FileManager.default.createDirectory(at: paths.notes, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: paths.notes.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: paths.notes.path) }
        await app.useFolder(target)
        let notice = try #require(app.notice)
        #expect(notice.contains("bisherigen Ordner"), "die Meldung sagt, dass der bisherige Ordner bleibt: \(notice)")
        #expect(app.library === library && app.location?.root.standardizedFileURL == old.standardizedFileURL)
        #expect(library.snapshot.notes.map(\.title) == ["Bleibt"])
        // Das halb gefüllte Ziel bleibt liegen – ohne halbe Notiz.
        #expect(FileManager.default.fileExists(atPath: paths.folderFile(folder.id).path), "was schon kopiert ist, bleibt")
        #expect(try FileManager.default.contentsOfDirectory(atPath: paths.notes.path).filter { !$0.hasPrefix(".") }.isEmpty, "keine halbe Notiz im Ziel")

        // Nach einem Neustart gilt weiter der bisherige Ordner.
        let restarted = AppModel(arguments: [], defaults: defaults)
        await restarted.start()
        #expect(restarted.phase == .ready && restarted.location?.root.standardizedFileURL == old.standardizedFileURL)
        #expect(restarted.library?.snapshot.notes.map(\.title) == ["Bleibt"])
        // Der Test hält hier zwei Apps zugleich auf demselben Ordner, was es im Gebrauch nicht gibt. Die zweite erkennt
        // im Hintergrund Text und schreibt ihn; erst wenn sie damit fertig ist, kopiert die erste. Sonst trifft das
        // Kopieren auf die Zwischendatei eines Schreibens, die gleich darauf fort ist.
        await restarted.library?.waitForIndexing()

        // Erneuter Versuch, nachdem das Hindernis fort ist: Er baut auf dem Kopierten auf, nichts ist doppelt.
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: paths.notes.path)
        app.notice = nil
        await app.useFolder(target)
        #expect(app.notice == String(localized: "Der Ordner ist eingerichtet. Deine bisherigen Notizen wurden dorthin kopiert."))
        #expect(app.location?.root.standardizedFileURL == target.standardizedFileURL)
        #expect(app.library?.snapshot.notes.map(\.id) == [note.id] && app.library?.snapshot.folders.map(\.id) == [folder.id])
        #expect(try FileManager.default.contentsOfDirectory(atPath: paths.notes.path).filter { !$0.hasPrefix(".") } == [note.id.uuidString])
        #expect(try FileManager.default.contentsOfDirectory(atPath: paths.folders.path).filter { !$0.hasPrefix(".") } == [folder.id.uuidString + ".json"])
        let again = AppModel(arguments: [], defaults: defaults)
        await again.start()
        #expect(again.location?.root.standardizedFileURL == target.standardizedFileURL)

        // Zwei Wahlen zugleich: Die zweite beginnt nicht neben der ersten.
        let third = Support.emptyDirectory()
        async let one: Void = app.useFolder(third)
        async let two: Void = app.useFolder(old)
        _ = await (one, two)
        #expect([third.standardizedFileURL, old.standardizedFileURL].contains(app.location?.root.standardizedFileURL))
        try? await Support.remove(third)
    }
}

@Suite("Texte und Zusammenführen")
struct TextAndMergeTests {
    @Test("Fehlertexte")
    func errorTexts() {
        #expect(ErrorText.message(for: StorageError.notFound("a.json")).contains("a.json"))
        #expect(ErrorText.message(for: StorageError.unreadable("b.json")).contains("b.json"))
        #expect(!ErrorText.message(for: StorageError.newerFormat(2)).isEmpty)
        #expect(!ErrorText.message(for: StorageError.invalid("index")).isEmpty)
        let foreign = NSError(domain: "Test", code: 1, userInfo: [NSLocalizedDescriptionKey: "Fremd"])
        #expect(ErrorText.message(for: foreign) == "Fremd")
    }

    @Test("Anzeigenamen sind vollständig und verschieden")
    func displayNames() {
        #expect(Set(WerkSwatch.allCases.map(\.displayName)).count == WerkSwatch.allCases.count)
        #expect(Set(PaperStyle.allCases.map(\.displayName)).count == PaperStyle.allCases.count)
        #expect(Set(PaperStyle.allCases.map(\.systemImage)).count == PaperStyle.allCases.count)
        #expect(Set(PaperFormat.allCases.map(\.displayName)).count == PaperFormat.allCases.count)
        #expect(Set(NoteSortOrder.allCases.map(\.displayName)).count == NoteSortOrder.allCases.count)
        let folder = LibraryFolder(name: "Privat", colorHex: "#378ADD", createdAt: Date(), modifiedAt: Date())
        let snapshot = LibrarySnapshot(folders: [folder])
        let sections: [LibrarySection] = [.all, .notebooks, .looseNotes, .whiteboards, .folder(folder.id), .trash]
        #expect(Set(sections.map { $0.title(in: snapshot) }).count == 6)
        #expect(LibrarySection.folder(folder.id).title(in: snapshot) == "Privat")
        #expect(!LibrarySection.folder(UUID()).title(in: snapshot).isEmpty)
        #expect(Set(sections.map(\.systemImage)).count == 6)
        #expect(Set(sections.map(\.testIdentifier)).count == 6)
        #expect(SettingsView.locationName(nil) == "–")
        #expect(SettingsView.locationName(StorageLocation(root: URL(fileURLWithPath: "/tmp/Meine Notizen"), kind: .custom)) == "Meine Notizen")
        #expect(!SettingsView.locationName(StorageLocation(root: URL(fileURLWithPath: "/tmp"), kind: .appDocuments)).isEmpty)
        #expect(!SettingsView.locationName(StorageLocation(root: URL(fileURLWithPath: "/tmp"), kind: .uiTest)).isEmpty)
    }

    /// Legt einen Strich mit festem Entstehungszeitpunkt an.
    private func stroke(at x: CGFloat, created: TimeInterval, ink: PKInkingTool.InkType = .pen) -> PKStroke {
        let points = [0, 10, 20].map { offset in
            PKStrokePoint(
                location: CGPoint(x: x + CGFloat(offset), y: 50), timeOffset: Double(offset) / 100,
                size: CGSize(width: 3, height: 3), opacity: 1, force: 1, azimuth: 0, altitude: 0
            )
        }
        let path = PKStrokePath(controlPoints: points, creationDate: Date(timeIntervalSinceReferenceDate: created))
        return PKStroke(ink: PKInk(ink, color: .black), path: path)
    }

    @Test("Zeichnungen werden strichweise vereinigt")
    func mergeDrawings() throws {
        let shared = stroke(at: 10, created: 100)
        let onlyFirst = stroke(at: 100, created: 200)
        let onlySecond = stroke(at: 200, created: 300, ink: .marker)
        let first = PKDrawing(strokes: [shared, onlyFirst]).dataRepresentation()
        let second = PKDrawing(strokes: [shared, onlySecond]).dataRepresentation()
        let merged = try #require(DrawingMerger.merge(primary: first, other: second))
        #expect(try PKDrawing(data: merged).strokes.count == 3)
        let again = try #require(DrawingMerger.merge(primary: merged, other: second))
        #expect(try PKDrawing(data: again).strokes.count == 3)
        #expect(DrawingMerger.merge(primary: Data("kaputt".utf8), other: second) == nil)
        #expect(DrawingMerger.merge(primary: first, other: Data([1, 2])) == nil)
        #expect(DrawingMerger.key(shared) != DrawingMerger.key(onlyFirst))
    }
}
