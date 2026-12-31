//
//  StorageCheckTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.5, SW-65)
//  Geändert: 29.12.2026 (v0.7: keine regelmäßige Abfrage mehr, SW-83)
//
//  Zweck: Tests zum sparsamen Abgleich: Geprüft wird auf Anlass mit
//  begrenzter Nachschau, danach gibt es keinen Zugriff mehr (SW-83);
//  Speichern frischt nichts auf und geschieht spätestens nach 15
//  Sekunden; eigenes Schreiben löst keinen vollen Durchgang aus;
//  Hintergrundarbeit läuft nur in Pausen und im Stromsparmodus nur, was
//  gebraucht wird.
//
//  Abhängigkeiten: Testing, PencilKit, SchreibwerkKern, Schreibwerk,
//  EnergyMeasureTests (CountingBackend).
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
@testable import Schreibwerk

/// Tests zum sparsamen Abgleich.
@Suite("Sparsam prüfen und arbeiten", .serialized)
struct StorageCheckTests {
    /// Notizbuch in einer Ablage, die ihre Zugriffe zählt.
    ///
    /// - Returns: Zähler, Dienst, Kennung des Notizbuchs.
    private func counted() throws -> (backend: CountingBackend, service: LibraryService, note: NoteMetadata, root: URL) {
        let backend = CountingBackend()
        let root = Support.emptyDirectory()
        let store = LibraryStore(
            root: root, files: FileAccess(backend: backend, settings: RefreshSettings(level: .highest)),
            previewLedger: PreviewLedger(directory: Support.emptyDirectory()), removalLedger: RemovalLedger(directory: Support.emptyDirectory())
        )
        try store.prepare(now: Date())
        let note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: Date())
        try store.saveDrawing(EditorFixture.sketch.dataRepresentation(), noteID: note.id, pageID: note.pageIDs[0])
        try store.saveRecognizedText("Text", noteID: note.id, pageID: note.pageIDs[0])
        return (backend, LibraryService(store: store), note, root)
    }

    @Test("Den Wechsel des Stromsparmodus meldet das System; angemeldete Empfänger erfahren davon")
    func powerChange() {
        let power = PowerState(isLowPower: { true })
        var changes = 0
        let listener = power.addListener { changes += 1 }
        NotificationCenter.default.post(name: .NSProcessInfoPowerStateDidChange, object: nil)
        #expect(changes == 1)
        power.removeListener(listener)
        NotificationCenter.default.post(name: .NSProcessInfoPowerStateDidChange, object: nil)
        #expect(changes == 1)
    }

    @Test("Eine Prüfung: sofort, dann je Wartezeit einmal, danach nichts mehr; eine neue löst die laufende ab, „stop“ beendet sie")
    func check() async throws {
        let check = StorageCheck(timing: Support.timing(followUps: [.milliseconds(60), .milliseconds(60)]))
        var checks = 0
        check.start { checks += 1 }
        #expect(check.isRunning)
        await check.wait()
        #expect(checks == 3 && !check.isRunning)
        try await Task.sleep(for: .milliseconds(300))
        #expect(checks == 3, "danach fragt niemand mehr nach")
        check.start { checks += 100 }
        check.start { checks += 1 }
        await check.wait()
        #expect(checks < 210 && checks % 100 == 6, "von der abgelösten bleibt höchstens die schon laufende Prüfung")
        check.start { checks = 0 }
        check.stop()
        await check.wait()
        #expect(!check.isRunning)
        let timing = StorageTiming()
        #expect(timing.followUps == [.seconds(5), .seconds(10)] && timing.retry == .seconds(2) && timing.libraryRetry == .seconds(10))
        #expect(timing.deletionGrace == .seconds(4) && timing.notice == .seconds(8))
    }

    @Test("Ein erneuter Versuch: höchstens einer zugleich; er kann den nächsten planen; „cancel“ verwirft ihn")
    func retryLater() async throws {
        let retry = RetryLater(after: .milliseconds(60))
        var attempts = 0
        /// Ein Versuch, der bis zum dritten den nächsten plant.
        func attempt() {
            attempts += 1
            if attempts < 3 {
                retry.schedule { attempt() }
            }
        }
        retry.schedule { attempt() }
        retry.schedule { attempts += 100 }
        #expect(retry.isScheduled)
        #expect(await SyncSupport.wait { attempts == 3 })
        try await Task.sleep(for: .milliseconds(200))
        #expect(attempts == 3 && !retry.isScheduled)
        retry.schedule { attempts += 100 }
        retry.cancel()
        await retry.wait()
        try await Task.sleep(for: .milliseconds(150))
        #expect(attempts == 3)
    }

    /// Ablage hinter der Nachbildung eines Anbieters, die ihre Zugriffe zählt, mit einem Notizbuch mit zwölf beschriebenen Seiten.
    ///
    /// - Returns: Zähler, Ablage und Notizbuch.
    private func twelvePages() throws -> (backend: CountingBackend, store: LibraryStore, note: NoteMetadata) {
        let backend = CountingBackend()
        let store = LibraryStore(root: Support.emptyDirectory(), files: FileAccess(backend: backend, settings: RefreshSettings(level: .highest)))
        try store.prepare(now: Date())
        var note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: Date())
        for _ in 1..<12 {
            note = try store.addPage(to: note.id, now: Date()).note
        }
        for page in note.pageIDs {
            try store.saveDrawing(EditorFixture.sketch.dataRepresentation(), noteID: note.id, pageID: page)
        }
        return (backend, store, note)
    }

    @Test("Offene, unberührte Notiz: nach der Nachschau kein einziger Zugriff mehr; ebenso Whiteboard und Bibliothek (SW-83)")
    func idleAccesses() async throws {
        let (backend, store, note) = try twelvePages()
        let service = LibraryService(store: store)
        let timing = Support.timing(followUps: [.milliseconds(200), .milliseconds(200)])
        let model = NoteEditorModel(noteID: note.id, service: service, defaults: Support.defaults(), timing: timing)
        await model.open()
        await model.waitForCheck()
        try await Task.sleep(for: .seconds(1))
        _ = backend.take()
        try await Task.sleep(for: .seconds(5))
        #expect(backend.take() == [:], "Notiz")
        await model.close()

        let board = try store.createBoard(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", background: .blank, folderID: nil, now: Date())
        let surface = BoardModel(boardID: board.id, service: service, defaults: Support.defaults(), timing: timing)
        await surface.open()
        surface.checkStorage()
        await surface.waitForCheck()
        try await Task.sleep(for: .seconds(1))
        _ = backend.take()
        try await Task.sleep(for: .seconds(3))
        #expect(backend.take() == [:], "Whiteboard")
        await surface.close()

        let library = LibraryModel(service: service, defaults: Support.defaults(), timing: timing)
        library.startListening()
        await library.reload()
        library.checkStorage()
        await library.waitForCheck()
        await library.waitForIndexing()
        try await Task.sleep(for: .seconds(1))
        _ = backend.take()
        try await Task.sleep(for: .seconds(3))
        #expect(backend.take() == [:], "Bibliothek")
        library.stopListening()
        try await Support.remove(store.paths.root)
    }

    @Test("Speichern in der geöffneten Notiz frischt nichts auf: Gelesen und geschrieben werden nur die Dateien der Seite")
    func savingDoesNotRefresh() async throws {
        let (backend, store, note) = try twelvePages()
        let model = NoteEditorModel(noteID: note.id, service: LibraryService(store: store), defaults: Support.defaults(), timing: Support.timing())
        await model.open()
        await model.waitForCheck()
        store.files.invalidate()
        _ = backend.take()
        model.drawingChanged(PKDrawing(strokes: model.drawing.strokes + [Support.stroke([CGPoint(x: 10, y: 300), CGPoint(x: 90, y: 330)])]))
        await model.flush()
        let counts = backend.take()
        print("Zugriffe beim Speichern: \(counts)")
        #expect(counts["auffrischen"] == nil, "\(counts)")
        #expect((counts["schreiben"] ?? 0) >= 1)
        await model.close()
        try await Support.remove(store.paths.root)
    }

    @Test("Eigenes Schreiben löst keinen vollen Durchgang aus; fremdes schon")
    func ownWriting() async throws {
        let (backend, service, note, root) = try counted()
        let model = NoteEditorModel(noteID: note.id, service: service, defaults: Support.defaults(), timing: Support.timing())
        await model.open()
        await model.waitForCheck()
        var drawing = model.drawing
        drawing.strokes.append(Support.stroke([CGPoint(x: 10, y: 300), CGPoint(x: 90, y: 330)]))
        model.drawingChanged(drawing)
        await model.flush()
        _ = backend.take()
        await model.syncFromStorage()
        #expect(backend.take()["lesen"] == nil, "der eigene Stand wird nicht zurückgelesen")

        let other = LibraryStore(root: root)
        let foreign = PKDrawing(strokes: drawing.strokes + [Support.stroke([CGPoint(x: 10, y: 500), CGPoint(x: 90, y: 530)])])
        try other.saveDrawing(foreign.dataRepresentation(), noteID: note.id, pageID: note.pageIDs[0])
        await model.syncFromStorage()
        #expect(model.drawing.strokes.count == 3)
        await model.close()

        // Bibliothek: Eigenes wird nur nachgelesen, Fremdes lädt neu.
        let library = LibraryModel(service: service, defaults: Support.defaults(), timing: Support.timing())
        await library.reload()
        await library.waitForIndexing()
        let id = note.id
        try await service.perform { store in
            _ = try store.updateNote(id, now: Date()) { $0.title = "Umbenannt" }
            _ = try store.createBoard(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", background: .blank, folderID: nil, now: Date())
        }
        await library.refreshIfChanged()
        #expect(library.snapshot.note(id)?.title == "Umbenannt" && library.snapshot.notes.count == 2)
        try await service.perform { try $0.deleteNote(id) }
        await library.refreshIfChanged()
        #expect(library.snapshot.notes.map(\.title) == ["Tafel"])
        _ = try other.createNote(kind: .looseNote, title: "Fremd", coverColorHex: "#378ADD", now: Date())
        await library.refreshIfChanged()
        #expect(library.snapshot.notes.count == 2)
        try await service.perform { store in try store.saveFolder(LibraryFolder(name: "Neu", colorHex: "#378ADD", createdAt: Date(), modifiedAt: Date())) }
        await library.refreshIfChanged()
        #expect(library.snapshot.folders.count == 1)
        await library.waitForIndexing()
        try await Support.remove(root)
    }

    @Test("Schreibaktivität: Hintergrundarbeit wartet auf drei Sekunden Ruhe")
    func writingActivity() async {
        var time: TimeInterval = 10
        let activity = WritingActivity(uptime: { time })
        #expect(!activity.isWriting)
        activity.note()
        #expect(activity.isWriting)
        let waiting = Task { await activity.waitForPause() }
        try? await Task.sleep(for: .milliseconds(100))
        time += 3
        await waiting.value
        #expect(!activity.isWriting)
        activity.note()
        activity.reset()
        #expect(!activity.isWriting)
        await activity.waitForPause()
    }

    @Test("Stromsparmodus: Text wird erst erkannt, wenn jemand sucht, und nachgeholt, wenn der Modus endet")
    func lowPower() async throws {
        let usual = PowerState.shared.isLowPower
        defer { PowerState.shared.isLowPower = usual }
        let library = Support.library().model
        let note = try #require(await library.createNote(kind: .looseNote, title: "Zettel", coverColorHex: "#378ADD", paper: .standard, folderID: nil))
        let id = note.id, page = note.pageIDs[0]
        let ink = EditorFixture.sketch.dataRepresentation()
        try await library.service.perform { try $0.saveDrawing(ink, noteID: id, pageID: page) }
        PowerState.shared.isLowPower = { true }
        await library.reload()
        await library.waitForIndexing()
        /// Liest, ob zu der Seite schon Text abgelegt ist.
        func hasText() async -> Bool {
            (try? await library.service.perform { try $0.loadRecognizedText(noteID: id, pageID: page) }) != .some(nil)
        }
        #expect(await !hasText())
        library.searchText = "zettel"
        await library.runSearch()
        await library.waitForIndexing()
        #expect(await hasText(), "gesucht wird im Text, also wird er erkannt")

        // Ende des Stromsparmodus: Das Aufgeschobene wird nachgeholt.
        library.searchText = ""
        await library.runSearch()
        try await library.service.perform { store in
            try store.removeRecognizedText(noteID: id, pageID: page)
        }
        library.startListening()
        library.startIndexing()
        await library.waitForIndexing()
        #expect(await !hasText())
        PowerState.shared.isLowPower = { false }
        PowerState.shared.changed()
        await library.waitForIndexing()
        #expect(await hasText())
        library.stopListening()
        PowerState.shared.removeListener(nil)
    }

    @Test("Wird ohne Pause geschrieben, ist spätestens nach 15 Sekunden gespeichert")
    func latestSave() async throws {
        let (_, service, note, root) = try counted()
        let model = NoteEditorModel(noteID: note.id, service: service, defaults: Support.defaults())
        await model.open()
        let id = note.id, page = note.pageIDs[0]
        var drawing = model.drawing
        let start = ContinuousClock.now
        var savedAfter: Duration?
        while savedAfter == nil, ContinuousClock.now - start < .seconds(22) {
            drawing.strokes.append(Support.stroke([CGPoint(x: 10, y: 300), CGPoint(x: 90, y: 330)]))
            model.drawingChanged(drawing)
            try await Task.sleep(for: .milliseconds(400))
            let stored = try await service.perform { try $0.loadDrawing(noteID: id, pageID: page) }.flatMap { try? PKDrawing(data: $0) }
            if (stored?.strokes.count ?? 0) > 1 {
                savedAfter = ContinuousClock.now - start
            }
        }
        let after = try #require(savedAfter, "ohne Pause wurde nie gespeichert")
        #expect(after > .seconds(10) && after < .seconds(18), "\(after)")
        await model.close()
        try await Support.remove(root)
    }
}
