//
//  SyncStateTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//  Geändert: 19.12.2026 (v0.4.1: Ablage mit Vermerk entfernter Striche)
//
//  Zweck: Prüft, was die App aus dem neuen Leseweg macht: „Wird geladen …“
//  statt leerer Inhalte, kein Schreiben auf unvollständigem Stand, erneute
//  Versuche, die Prüfung der Bibliothek bei der Rückkehr sowie
//  Abgleichprotokoll und Abgleichprüfung.
//  Den Dateianbieter stellt die Nachbildung aus dem Kern (`ProviderDouble`).
//

import Foundation
import PencilKit
import SchreibwerkKern
import SchreibwerkKernTestSupport
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

/// Eine Ablage hinter der Nachbildung eines Dateianbieters.
@MainActor
final class ProviderFixture {
    /// Wurzelordner der lokalen Kopie.
    let root = Support.emptyDirectory()
    /// Nachbildung des Anbieters.
    let double: ProviderDouble
    /// Einstellungen des Lesewegs: kurze Fristen, kein Zwischenspeichern.
    let settings = RefreshSettings(level: .coordinated, directoryDeadline: 0.2, fileDeadline: 0.2, maxAge: 0)
    /// Abgleichprotokoll dieses Geräts.
    let log: SyncLog
    /// Ablage über der Nachbildung.
    let store: LibraryStore
    /// Zugang zur Ablage.
    let service: LibraryService
    /// Einstellungen des Geräts.
    let defaults = Support.defaults()
    /// Uhr der Modelle.
    let clock = Clock()

    /// Legt die Ablage an und richtet sie ein.
    init() throws {
        double = ProviderDouble(root: root)
        log = SyncLog(root: root, device: SyncDevice(id: "iPad-TEST0001", model: "iPad", system: "27.2", version: "0.3.2", build: "11"), isEnabled: true)
        store = LibraryStore(
            root: root, files: FileAccess(backend: double, settings: settings, log: log),
            removalLedger: RemovalLedger(directory: Support.emptyDirectory())
        )
        service = LibraryService(store: store)
        try store.prepare(now: Date(timeIntervalSince1970: 1_767_225_600))
    }

    /// Ablage, wie ein anderes Gerät sie schreibt: unmittelbar in den Ordner, an der Nachbildung vorbei.
    var other: LibraryStore {
        LibraryStore(root: root)
    }

    /// Pfad relativ zur Wurzel.
    ///
    /// - Parameter url: Datei unter der Wurzel.
    /// - Returns: Pfad ohne führenden Schrägstrich.
    func relative(_ url: URL) -> String {
        String(url.standardizedFileURL.path.dropFirst(root.standardizedFileURL.path.count + 1))
    }

    /// Macht aus einer vorhandenen Datei einen Platzhalter, wie ihn der Anbieter für noch nicht geladene Dateien zeigt.
    ///
    /// - Parameter url: Datei unter der Wurzel.
    func makePlaceholder(_ url: URL) throws {
        let data = try Data(contentsOf: url)
        try FileManager.default.removeItem(at: url)
        double.remoteWrite(data, at: relative(url), isPlaceholder: true)
        double.deliverAll()
    }

    /// Wartet, bis eine Bedingung gilt.
    ///
    /// - Parameters:
    ///   - seconds: längste Wartezeit.
    ///   - condition: Bedingung.
    /// - Returns: `true`, wenn die Bedingung innerhalb der Zeit eintrat.
    @discardableResult
    func wait(_ seconds: Double = 5, until condition: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while !condition() {
            if Date() > deadline {
                return false
            }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return true
    }
}

/// Zeitpunkt, den ein Test von Hand weiterstellt.
final class ManualClock {
    /// Aktueller Zeitpunkt.
    var date = Date(timeIntervalSince1970: 1_767_225_600)

    /// Liefert den Zeitpunkt.
    ///
    /// - Returns: aktueller Zeitpunkt.
    func now() -> Date {
        date
    }
}

@Suite("Leseweg in der App: Bibliothek", .serialized)
@MainActor
struct LibrarySyncTests {
    @Test("Ein Eintrag ohne Beschreibung erscheint als „Wird geladen …“ und gilt erst nach einer Minute als unlesbar")
    func pendingEntries() async throws {
        let fixture = try ProviderFixture()
        let clock = ManualClock()
        let model = LibraryModel(service: fixture.service, now: clock.now, defaults: fixture.defaults)
        let note = try fixture.other.createNote(kind: .notebook, title: "Biologie", coverColorHex: "#1D9E75", now: clock.date)
        let pendingID = UUID()
        try FileManager.default.createDirectory(at: fixture.store.paths.note(pendingID), withIntermediateDirectories: true)
        await model.reload()
        #expect(model.snapshot.notes.map(\.id) == [note.id])
        #expect(model.pendingEntries.map(\.id) == [pendingID])
        #expect(model.visiblePending.count == 1)
        #expect(model.unreadableCount == 0 && !model.isIncomplete && model.errorMessage == nil)
        Support.render(NavigationStack { NoteGridView(model: model, sheet: .constant(nil)) { _ in } })
        model.searchText = "Bio"
        #expect(model.visiblePending.isEmpty, "bei einer Suche stehen keine Platzhalter im Raster")
        model.searchText = ""
        model.selectedSection = .notebooks
        #expect(model.visiblePending.isEmpty, "die Art des Eintrags ist noch nicht bekannt")
        model.selectedSection = .all

        clock.date += 30
        await model.refreshIfChanged()
        #expect(model.pendingEntries.count == 1, "nach einer halben Minute wird weiter gewartet")
        clock.date += LibraryModel.pendingPatience
        await model.reload()
        #expect(model.pendingEntries.isEmpty && model.unreadableCount == 1)

        // Kommt die Beschreibung an, erscheint die Notiz.
        let late = NoteMetadata(id: pendingID, kind: .looseNote, title: "Chemie", coverColorHex: "#378ADD", createdAt: clock.date, modifiedAt: clock.date)
        try fixture.other.saveNote(late)
        await model.reload()
        #expect(Set(model.snapshot.notes.map(\.title)) == ["Biologie", "Chemie"])
        #expect(model.unreadableCount == 0)
        Support.render(NavigationStack { NoteGridView(model: model, sheet: .constant(nil)) { _ in } })
        try await Support.remove(fixture.root)
    }

    @Test("Lässt sich die Ablage nicht auffrischen, bleibt der bekannte Stand stehen – ohne Fehlermeldung")
    func incompleteLibrary() async throws {
        let fixture = try ProviderFixture()
        let model = LibraryModel(service: fixture.service, now: fixture.clock.next, defaults: fixture.defaults)
        _ = await model.createNote(kind: .looseNote, title: "Einkauf", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        #expect(model.snapshot.notes.count == 1)

        fixture.double.refreshArrives = false
        await model.reload()
        #expect(model.isIncomplete && model.errorMessage == nil)
        #expect(model.snapshot.notes.count == 1, "der zuletzt bekannte Stand bleibt sichtbar")
        Support.render(NavigationStack { NoteGridView(model: model, sheet: .constant(nil)) { _ in } })
        Support.render(LibraryNotices(model: model))

        fixture.double.refreshArrives = true
        await model.refreshIfChanged()
        #expect(!model.isIncomplete)

        // Ohne Änderung wird nicht neu geladen; scheitert die Prüfung, gilt der Stand als unvollständig.
        await model.refreshIfChanged()
        #expect(!model.isIncomplete && !model.isLoading)
        fixture.double.refreshArrives = false
        await model.refreshIfChanged()
        #expect(model.isIncomplete)
        fixture.double.refreshArrives = true
        try await Support.remove(fixture.root)
    }

    @Test("Eine leere, noch nicht aufgefrischte Bibliothek zeigt „Wird geladen …“ statt „Noch keine Notizen“")
    func emptyIncomplete() async throws {
        let fixture = try ProviderFixture()
        let model = LibraryModel(service: fixture.service, now: fixture.clock.next, defaults: fixture.defaults)
        fixture.double.refreshArrives = false
        await model.reload()
        #expect(model.isIncomplete && model.snapshot.notes.isEmpty)
        Support.render(NavigationStack { NoteGridView(model: model, sheet: .constant(nil)) { _ in } })
        Support.render(LoadingCover())
        Support.render(PendingCard())
        try await Support.remove(fixture.root)
    }

    @Test("Geprüft wird bei der Rückkehr und zweimal danach; der Anbieter darf verzögert liefern, danach ruht die Ablage (SW-83)")
    func returning() async throws {
        let fixture = try ProviderFixture()
        let model = LibraryModel(
            service: fixture.service, now: fixture.clock.next, defaults: fixture.defaults,
            timing: Support.timing(followUps: [.milliseconds(200), .milliseconds(200)])
        )
        await model.reload()
        await model.waitForCheck()

        // Das andere Gerät legt eine Notiz an; beim Anbieter liegt sie, lokal noch nicht. Ohne Anlass geschieht nichts.
        let note = NoteMetadata(kind: .looseNote, title: "Vom iPhone", coverColorHex: "#378ADD", createdAt: Date(), modifiedAt: Date())
        fixture.double.remoteWrite(try StorageCoding.encode(note), at: "Notizen/\(note.id.uuidString)/notiz.json")
        try await Task.sleep(for: .milliseconds(300))
        #expect(model.snapshot.note(note.id) == nil, "eine Bibliothek, die nur dasteht, fragt nicht nach")
        model.checkStorage()
        #expect(await fixture.wait { model.snapshot.note(note.id) != nil })

        // Was der Anbieter erst nach der ersten Prüfung liefert, findet die Nachschau.
        let late = NoteMetadata(kind: .looseNote, title: "Später", coverColorHex: "#378ADD", createdAt: Date(), modifiedAt: Date())
        model.checkStorage()
        try await Task.sleep(for: .milliseconds(100))
        await fixture.service.settle()
        fixture.double.remoteWrite(try StorageCoding.encode(late), at: "Notizen/\(late.id.uuidString)/notiz.json")
        #expect(await fixture.wait { model.snapshot.note(late.id) != nil })
        await model.waitForCheck()

        // Solange ein Dokument geöffnet ist, ruht die Nachschau. Geprüft wird, sobald das Dokument geschlossen und sein
        // letztes Sichern beendet ist – nicht schon, wenn die Bibliothek wieder erscheint, und nicht, solange ein anderes offen ist.
        model.isVisible = false
        let second = NoteMetadata(kind: .looseNote, title: "Zweite", coverColorHex: "#378ADD", createdAt: Date(), modifiedAt: Date())
        fixture.double.remoteWrite(try StorageCoding.encode(second), at: "Notizen/\(second.id.uuidString)/notiz.json")
        try await Task.sleep(for: .milliseconds(300))
        #expect(model.snapshot.note(second.id) == nil)
        model.documentClosed()
        await model.waitForCheck()
        #expect(model.snapshot.note(second.id) == nil, "ein anderes Dokument ist geöffnet")
        model.isVisible = true
        try await Task.sleep(for: .milliseconds(300))
        #expect(model.snapshot.note(second.id) == nil, "das Erscheinen der Bibliothek allein prüft nicht")
        model.documentClosed()
        #expect(await fixture.wait { model.snapshot.note(second.id) != nil })
        model.stopListening()
        try await Support.remove(fixture.root)
    }

    @Test("Scheitert die Prüfung an „noch nicht geladen“, wird im Abstand der Bibliothek erneut versucht, bis es gelingt – dann nicht mehr")
    func retries() async throws {
        let fixture = try ProviderFixture()
        let model = LibraryModel(
            service: fixture.service, now: fixture.clock.next, defaults: fixture.defaults, timing: Support.timing(libraryRetry: .milliseconds(80))
        )
        fixture.double.refreshArrives = false
        await model.reload()
        #expect(model.isIncomplete)
        fixture.double.refreshArrives = true
        #expect(await fixture.wait { !model.isIncomplete }, "der erneute Versuch bringt den vollständigen Stand")
        await model.waitForRetry()
        model.stopListening()
        try await Support.remove(fixture.root)
    }
}

@Suite("Leseweg in der App: Notiz, Übungsstand und Miniaturen", .serialized)
@MainActor
struct DocumentLoadingTests {
    @Test("Eine Seite, deren Handschrift noch nicht geladen ist, zeigt „Wird geladen …“; nichts wird geschrieben, dann wird nachgeholt")
    func pagePending() async throws {
        let fixture = try ProviderFixture()
        let note = try fixture.store.createNote(kind: .notebook, title: "Bio", coverColorHex: "#1D9E75", now: Date(timeIntervalSince1970: 1_767_225_600))
        let pageID = note.pageIDs[0]
        let drawing = fixture.store.paths.pageItem(StoragePaths.drawingFile, note.id, pageID)
        try fixture.store.saveDrawing(EditorFixture.sketch.dataRepresentation(), noteID: note.id, pageID: pageID)
        try fixture.makePlaceholder(drawing)
        fixture.double.downloadDelay = 5

        let model = NoteEditorModel(noteID: note.id, service: fixture.service, defaults: fixture.defaults, timing: Support.timing())
        await model.open()
        #expect(model.isLoaded && model.isWaitingForStorage && !model.isPageLoaded)
        #expect(model.errorMessage == nil)
        // In diesem Zustand wird keine Zeichnung übernommen und nichts geschrieben.
        model.drawingChanged(PKDrawing())
        await model.flush()
        await model.syncFromStorage()
        #expect(try Data(contentsOf: drawing).isEmpty, "der Platzhalter ist unberührt")
        Support.render(NavigationStack { NoteEditorView(noteID: note.id, library: LibraryModel(service: fixture.service), sidebar: SidebarState()) })

        fixture.double.downloadDelay = 0
        #expect(await fixture.wait { model.isPageLoaded })
        #expect(!model.isWaitingForStorage)
        #expect(model.drawing.strokes.count == EditorFixture.sketch.strokes.count)
        await model.close()
        await model.retryPending()
        #expect(try PKDrawing(data: Data(contentsOf: drawing)).strokes.count == 1)
        fixture.log.flush()
        try await Support.remove(fixture.root)
    }

    @Test("Sind Aufträge noch nicht geladen, heißt das nicht „es gibt keine“: Die Auftragsliste wird nachgelesen und erscheint")
    func listPending() async throws {
        let fixture = try ProviderFixture()
        let note = try fixture.store.createNote(kind: .notebook, title: "Bio", coverColorHex: "#1D9E75", now: Date(timeIntervalSince1970: 1_767_225_600))
        let pageID = note.pageIDs[0]
        let item = Assignment(kind: .own, y: 200, createdAt: Date(timeIntervalSince1970: 1_767_225_700), note: "Angebot")
        try fixture.store.saveAssignment(item, noteID: note.id, pageID: pageID)
        try fixture.makePlaceholder(fixture.store.paths.assignments(note.id, pageID).appendingPathComponent("\(item.id.uuidString).json"))
        fixture.double.downloadDelay = 60

        let model = NoteEditorModel(noteID: note.id, service: fixture.service, defaults: fixture.defaults, timing: Support.timing())
        await model.open()
        await model.reloadList()
        #expect(!model.hasEntries, "noch ist kein Auftrag angekommen")
        await model.waitForListRetry()
        #expect(!model.hasEntries)
        fixture.double.downloadDelay = 0
        #expect(await fixture.wait(15) { model.hasEntries }, "sobald der Auftrag da ist, gibt es die Liste")
        await model.close()
        try await Support.remove(fixture.root)
    }

    @Test("Was die geöffnete Notiz von einem anderen Gerät übernimmt, steht mit der Datei im Protokoll")
    func decisionsAreLogged() async throws {
        let fixture = try ProviderFixture()
        let note = try fixture.store.createNote(kind: .notebook, title: "Bio", coverColorHex: "#1D9E75", now: Date(timeIntervalSince1970: 1_767_225_600))
        let pageID = note.pageIDs[0]
        let model = NoteEditorModel(noteID: note.id, service: fixture.service, defaults: fixture.defaults, timing: Support.timing())
        await model.open()
        try fixture.other.saveDrawing(EditorFixture.sketch.dataRepresentation(), noteID: note.id, pageID: pageID)
        await model.syncFromStorage()
        #expect(model.drawing.strokes.count == EditorFixture.sketch.strokes.count)
        await model.close()
        fixture.log.flush()
        let events = try FileManager.default.contentsOfDirectory(at: fixture.log.deviceDirectory, includingPropertiesForKeys: nil)
            .flatMap { SyncLog.read($0).events }
        let decision = try #require(events.first { $0.kind == "entscheidung" && $0.result == "übernommen" })
        #expect(decision.path?.hasSuffix(StoragePaths.drawingFile) == true, "die Entscheidung nennt die Datei der Seite")
        try await Support.remove(fixture.root)
    }

    @Test("Eine eigene Änderung der Seitenbeschreibung wird einmal geschrieben; der Abgleich danach schreibt und meldet nichts (Testabend: Schleife)")
    func ownPageChangeSettles() async throws {
        let fixture = try ProviderFixture()
        let note = try fixture.store.createNote(kind: .notebook, title: "Bio", coverColorHex: "#1D9E75", now: Date(timeIntervalSince1970: 1_767_225_600))
        let pageID = note.pageIDs[0]
        // Die Uhr des Geräts läuft mit Sekundenbruchteilen; die Ablage hält ganze Sekunden.
        let model = NoteEditorModel(
            noteID: note.id, service: fixture.service, defaults: fixture.defaults, now: { Date(timeIntervalSince1970: 1_767_225_700.4) }
        )
        await model.open()
        let typed = PageElement.text(frame: PageFrame(x: 40, y: 40, width: 200, height: 40), text: "getippt")
        model.updateElements([typed])
        await model.flush()
        let file = fixture.store.paths.pageItem(StoragePaths.pageFile, note.id, pageID)
        #expect(try fixture.store.loadPage(noteID: note.id, pageID: pageID).elements == [typed])
        // Den Stand der Datei kenntlich machen: Jedes weitere Schreiben setzt die Änderungszeit neu.
        let marked = Date(timeIntervalSince1970: 1_767_000_000)
        try FileManager.default.setAttributes([.modificationDate: marked], ofItemAtPath: file.path)
        for _ in 0..<4 {
            await model.syncFromStorage()
            await model.flush()
        }
        let modified = try #require(try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date)
        #expect(modified == marked, "der eigene Stand wird nicht noch einmal geschrieben")
        #expect(model.page?.elements == [typed])
        await model.close()
        fixture.log.flush()
        let events = try FileManager.default.contentsOfDirectory(at: fixture.log.deviceDirectory, includingPropertiesForKeys: nil)
            .flatMap { SyncLog.read($0).events }
        let decisions = events.filter { $0.kind == "entscheidung" && $0.path?.hasSuffix(StoragePaths.pageFile) == true }
        #expect(decisions.isEmpty, "der eigene Stand gilt nicht als Stand eines anderen Geräts: \(decisions.map(\.result))")
        try await Support.remove(fixture.root)
    }

    @Test("Der Übungsstand zeigt „Wird geladen …“, solange er nicht gelesen werden kann, und wird dann nachgeholt")
    func practicePending() async throws {
        let fixture = try ProviderFixture()
        try fixture.other.markPracticed("stern", now: Date())
        let sketches = SketchModel(service: fixture.service, timing: Support.timing(), now: fixture.clock.next)
        fixture.double.refreshArrives = false
        await sketches.reload()
        await sketches.reload()
        #expect(!sketches.isPracticeLoaded && sketches.errorMessage == nil)
        #expect(SketchModel.statusText(0, isLoaded: false) == String(localized: "Wird geladen …"))
        await sketches.markPracticed("stern")
        await sketches.clearPractice("stern")
        #expect(fixture.other.loadPractice("stern").count == 1, "auf unbekanntem Stand wird nichts geändert")
        fixture.double.refreshArrives = true
        await sketches.waitForRetry()
        #expect(sketches.isPracticeLoaded && sketches.count("stern") == 1)
        await sketches.waitForRetry()
        try await Support.remove(fixture.root)
    }

    @Test("Miniatur: Datei, Platzhalter und „noch nicht geladen“ werden unterschieden und im Protokoll festgehalten")
    func previewSources() async throws {
        let fixture = try ProviderFixture()
        let note = try fixture.store.createNote(kind: .notebook, title: "Bio", coverColorHex: "#1D9E75", now: Date(timeIntervalSince1970: 1_767_225_600))
        let pageID = note.pageIDs[0]
        let none = await PagePreview.read(noteID: note.id, pageID: pageID, service: fixture.service)
        #expect(none.image == nil && !none.isPending)
        #expect(await PagePreview.read(noteID: note.id, pageID: nil, service: fixture.service).image == nil)

        let picture = Support.picture(size: CGSize(width: 40, height: 20))
        let data = try #require(picture.image.jpegData(compressionQuality: 0.8))
        try fixture.store.savePreview(data, noteID: note.id, pageID: pageID)
        let stored = await PagePreview.read(noteID: note.id, pageID: pageID, service: fixture.service)
        #expect(stored.image != nil && !stored.isPending)
        #expect(await PagePreview.load(noteID: note.id, pageID: pageID, service: fixture.service) != nil)

        let url = fixture.store.paths.pageItem(StoragePaths.previewFile, note.id, pageID)
        try fixture.makePlaceholder(url)
        fixture.double.downloadDelay = 5
        let pending = await PagePreview.read(noteID: note.id, pageID: pageID, service: fixture.service)
        #expect(pending.image == nil && pending.isPending)
        await Support.renderAndWait(
            PagePreview(noteID: note.id, pageID: pageID, paper: .standard, stamp: Date(), service: fixture.service, retryInterval: .milliseconds(50))
                .frame(width: 120, height: 160),
            milliseconds: 300
        )
        fixture.double.downloadDelay = 0

        // Der Vorschauzeichner hält fest, was er neu zeichnet.
        try fixture.store.saveDrawing(EditorFixture.sketch.dataRepresentation(), noteID: note.id, pageID: pageID)
        try FileManager.default.removeItem(at: url)
        #expect(await PreviewRefresher.refresh(note, service: fixture.service) == 1)

        #expect(PagePreview.describe(nil, bytes: nil) == "kein Vorschaubild")
        #expect(PagePreview.describe(nil, bytes: 12) == "12 Byte, nicht lesbar")
        #expect(PagePreview.describe(picture.image, bytes: 99).contains("99 Byte"))
        fixture.log.flush()
        let lines = try FileManager.default.contentsOfDirectory(at: fixture.log.deviceDirectory, includingPropertiesForKeys: nil)
            .flatMap { SyncLog.read($0).events }
        let sources = lines.filter { $0.kind == "miniatur" }.compactMap(\.result)
        #expect(Set(sources) == ["Platzhalter", "Datei", "noch nicht geladen", "neu gezeichnet"])
        try await Support.remove(fixture.root)
    }

    @Test("Ein Bild der Seite, das noch nicht geladen ist, verhindert das Vorschaubild statt darin zu fehlen")
    func previewWaitsForAttachment() async throws {
        let fixture = try ProviderFixture()
        let note = try fixture.store.createNote(kind: .notebook, title: "Bio", coverColorHex: "#1D9E75", now: Date(timeIntervalSince1970: 1_767_225_600))
        let pageID = note.pageIDs[0]
        let name = try fixture.store.addAttachment(Support.picture().data, fileExtension: "jpg", noteID: note.id)
        var page = try fixture.store.loadPage(noteID: note.id, pageID: pageID)
        page.elements = [.image(frame: PageFrame(x: 10, y: 10, width: 80, height: 40), attachment: name)]
        try fixture.store.savePage(page, noteID: note.id)
        try fixture.makePlaceholder(fixture.store.paths.attachment(try AttachmentName(checking: name), note.id))
        fixture.double.downloadDelay = 5
        #expect(await PreviewRefresher.refresh(note, service: fixture.service) == 0)
        #expect(!FileManager.default.fileExists(atPath: fixture.store.paths.pageItem(StoragePaths.previewFile, note.id, pageID).path))
        fixture.double.downloadDelay = 0
        #expect(await PreviewRefresher.refresh(note, service: fixture.service) == 1)
        try await Support.remove(fixture.root)
    }
}

@Suite("Abgleichprotokoll und Abgleichprüfung", .serialized)
@MainActor
struct SyncProbeTests {
    /// Legt Zugriff, Protokoll und Zustand für ein Gerät an.
    ///
    /// - Parameters:
    ///   - root: Wurzel der Ablage.
    ///   - device: Kennung des Geräts.
    ///   - defaults: Einstellungen des Geräts.
    ///   - clock: Uhr.
    ///   - isProviderInvolved: `true` für einen gewählten Ordner.
    /// - Returns: Zustand der Abgleichprüfung.
    static func model(
        root: URL, device: String, defaults: UserDefaults, clock: ManualClock, isProviderInvolved: Bool = true, followUpSecond: Duration = .seconds(1)
    ) -> SyncProbeModel {
        let log = SyncLog(
            root: root, device: SyncDevice(id: device, model: "iPad", system: "27.2", version: "0.3.2", build: "11"),
            isEnabled: SyncSetup.isLogEnabled(defaults: defaults, now: clock.date)
        )
        let files = FileAccess(settings: RefreshSettings(level: .highest), log: log).rooted(at: root)
        return SyncProbeModel(
            service: LibraryService(store: LibraryStore(root: root, files: files)), log: log, isProviderInvolved: isProviderInvolved, defaults: defaults,
            now: clock.now, followUpSecond: followUpSecond
        )
    }

    /// Wartet, bis eine Bedingung gilt.
    ///
    /// - Parameters:
    ///   - seconds: längste Wartezeit.
    ///   - condition: Bedingung.
    /// - Returns: `true`, wenn die Bedingung innerhalb der Zeit eintrat.
    static func wait(_ seconds: Double = 5, until condition: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while !condition() {
            if Date() > deadline {
                return false
            }
            try? await Task.sleep(for: .milliseconds(5))
        }
        return true
    }

    @Test("Der Schalter gilt sofort und steht in den Einstellungen des Geräts; die Stufe ist fest die höchste")
    func settings() async throws {
        let root = Support.emptyDirectory()
        let defaults = Support.defaults()
        let clock = ManualClock()
        let model = Self.model(root: root, device: "iPad-AAAA0001", defaults: defaults, clock: clock)
        let level = try await model.service.perform { $0.files.settings.level }
        #expect(!model.isLogEnabled && level == .highest)
        model.setLogEnabled(true)
        #expect(model.isLogEnabled && model.log.isEnabled && defaults.bool(forKey: SyncSetup.logKey))
        #expect(SyncSetup.isLogEnabled(defaults: defaults, now: clock.date))
        model.setLogEnabled(false)
        #expect(!model.isLogEnabled && !model.log.isEnabled && !SyncSetup.isLogEnabled(defaults: defaults, now: clock.date))
        #expect(SyncProbeModel.text(for: nil) == String(localized: "nicht gesehen"))
        #expect(SyncProbeModel.text(for: nil, wait: 15).contains("15"), "was erst die Nachschau zeigt, steht mit der Wartezeit da")
        #expect(SyncProbeModel.text(for: .coordinated, wait: 15).contains("1"), "die Stufe geht vor")
        #expect(SyncProbeModel.text(for: .plain) == String(localized: "ohne Auffrischen"))
        #expect(SyncProbeModel.text(for: .presented).contains("2"))
        try await Support.remove(root)
    }

    @Test("Probe schreiben und Proben suchen: Ergebnis je Gerät, Protokoll für 24 Stunden")
    func probe() async throws {
        let root = Support.emptyDirectory()
        let clock = ManualClock()
        let padDefaults = Support.defaults()
        let pad = Self.model(root: root, device: "iPad-AAAA0001", defaults: padDefaults, clock: clock, followUpSecond: .milliseconds(20))
        let phone = Self.model(
            root: root, device: "iPhone-BBBB0002", defaults: Support.defaults(), clock: clock, isProviderInvolved: false, followUpSecond: .milliseconds(20)
        )

        // Die erste Suche sieht nichts; die Probe kommt, während die Suche auf ihre Nachschau wartet.
        let searching = Task { await pad.search() }
        #expect(await Self.wait { pad.findings == [] && pad.followUpIn != nil }, "das Ergebnis des Durchgangs steht sofort da, die Nachschau ist angekündigt")
        Support.render(NavigationStack { SyncProbeView(sync: pad) })
        await pad.search()
        #expect(pad.isBusy, "eine zweite Suche beginnt nicht, solange die erste läuft")
        let phoneLog = phone.log, written = clock.date
        _ = try await phone.service.perform { try SyncProbe(files: $0.files, log: phoneLog).write(now: written) }
        await searching.value
        #expect(!pad.isBusy && pad.followUpIn == nil && pad.failure == nil)
        let late = try #require(pad.findings?.first)
        #expect(late.counter == 1 && late.folder == nil && late.folderWait != nil && late.fileWait != nil && late.deepWait != nil && late.changedWait != nil)
        Support.render(NavigationStack { SyncProbeView(sync: pad) })
        #expect(pad.isLogEnabled, "die Prüfung schaltet das Protokoll ein")
        #expect(SyncSetup.isLogEnabled(defaults: padDefaults, now: clock.date.addingTimeInterval(23 * 3600)))
        #expect(!SyncSetup.isLogEnabled(defaults: padDefaults, now: clock.date.addingTimeInterval(25 * 3600)), "nach 24 Stunden endet es von selbst")
        #expect(!padDefaults.bool(forKey: SyncSetup.logKey), "der Schalter selbst bleibt aus")

        await phone.write()
        await phone.write()
        #expect(phone.writtenCounter == 3 && phone.failure == nil && !phone.isBusy)
        await pad.search()
        let finding = try #require(pad.findings?.first)
        #expect(pad.findings?.count == 1 && finding.device == "iPhone-BBBB0002" && finding.counter == 3)
        #expect(finding.folderWait == nil && finding.changedWait == nil, "was der Durchgang schon zeigt, bekommt keine Wartezeit")
        #expect(finding.folder == .plain && finding.file == .plain && finding.deep == .plain && finding.changed == .plain, "ohne Anbieter ist alles sofort da")

        Support.render(NavigationStack { SyncProbeView(sync: pad) })
        Support.render(NavigationStack { SyncProbeView(sync: phone) })
        Support.render(Form { SyncSettingsSection(sync: pad) })

        // Ausschalten beendet auch die Frist der Prüfung.
        pad.setLogEnabled(false)
        #expect(!SyncSetup.isLogEnabled(defaults: padDefaults, now: clock.date))
        let logs = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Protokoll/iPad-AAAA0001").path)
        #expect(logs.count == 1 && logs[0].hasSuffix(".log"))
        try await Support.remove(root)
    }

    @Test("Scheitert das Schreiben der Probe, steht die Meldung auf der Seite")
    func probeFailure() async throws {
        let root = Support.emptyDirectory()
        let blocked = root.appendingPathComponent("Protokoll")
        try Data("x".utf8).write(to: blocked)
        let model = Self.model(root: root, device: "iPad-AAAA0001", defaults: Support.defaults(), clock: ManualClock())
        await model.write()
        #expect(model.failure != nil && model.writtenCounter == nil)
        Support.render(NavigationStack { SyncProbeView(sync: model) })
        try await Support.remove(root)
    }

    @Test("Gerätekennung, Protokollschalter und Dateizugriff je Gerät")
    func setup() async throws {
        let defaults = Support.defaults()
        let id = SyncSetup.deviceID(defaults: defaults, model: "iPad")
        #expect(id.hasPrefix("iPad-") && id.count == 13)
        #expect(SyncSetup.deviceID(defaults: defaults, model: "iPhone") == id, "die Kennung bleibt je Installation gleich")
        #expect(["iPad", "iPhone", "Mac"].contains(SyncSetup.model()))
        let device = SyncSetup.device(defaults: defaults)
        #expect(device.id == id && device.version == AppInfo.version && device.build == AppInfo.build)

        let now = Date(timeIntervalSince1970: 1_767_225_600)
        #expect(!SyncSetup.isLogEnabled(defaults: defaults, now: now))
        defaults.set(now.addingTimeInterval(60), forKey: SyncSetup.logUntilKey)
        #expect(SyncSetup.isLogEnabled(defaults: defaults, now: now))
        #expect(!SyncSetup.isLogEnabled(defaults: defaults, now: now.addingTimeInterval(61)))
        // Die im Testbuild 0.3.2 wählbare Stufe gilt nicht mehr; ihr Eintrag wird abgeräumt.
        defaults.set(1, forKey: SyncSetup.retiredLevelKey)

        let root = Support.emptyDirectory()
        for kind in [StorageLocation.Kind.appDocuments, .custom] {
            let files = SyncSetup.files(for: StorageLocation(root: root, kind: kind), defaults: defaults, now: now)
            #expect(files.log?.isEnabled == true && files.settings.level == .highest)
            #expect(defaults.object(forKey: SyncSetup.retiredLevelKey) == nil)
            #expect(try files.listing(of: root) != nil)
        }
        // Das Lesezeichen wird höchstens alle 30 Sekunden neu aufgelöst; ohne Lesezeichen gar nicht.
        let later = Date().addingTimeInterval(100_000)
        #expect(!StorageLocationResolver.reopen(defaults: defaults, now: later))
        defaults.set(try root.bookmarkData(), forKey: StorageLocationResolver.bookmarkKey)
        #expect(StorageLocationResolver.reopen(defaults: defaults, now: later.addingTimeInterval(1000)))
        #expect(!StorageLocationResolver.reopen(defaults: defaults, now: later.addingTimeInterval(1010)))
        defaults.set(Data("kein Lesezeichen".utf8), forKey: StorageLocationResolver.bookmarkKey)
        #expect(!StorageLocationResolver.reopen(defaults: defaults, now: later.addingTimeInterval(2000)))
        try await Support.remove(root)
    }

    @Test("Die App richtet Protokoll und Abgleichprüfung mit der Ablage ein")
    func appModel() async throws {
        let defaults = Support.defaults()
        let app = AppModel(arguments: ["Schreibwerk", "-UITestStorage", "fresh"], defaults: defaults)
        await app.start()
        let sync = try #require(app.sync)
        #expect(!sync.isLogEnabled && !sync.isProviderInvolved)
        Support.render(SettingsView(app: app))
    }
}
