//
//  PollTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.5, SW-65)
//
//  Zweck: Tests zum sparsamen Abgleich: Uhr der Prüfungen mit ihren
//  Abständen und den Wechseln dazwischen, keine Prüfung während des
//  Schreibens, eigenes Schreiben löst keinen vollen Durchgang aus,
//  Speichern spätestens nach 15 Sekunden, Hintergrundarbeit nur in Pausen
//  und im Stromsparmodus nur, was gebraucht wird – und die Obergrenze der
//  Zugriffe im Ruhezustand.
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
struct PollTests {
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

    @Test("Abstände: 15 s, nach einer fremden Änderung 3 s, nach zwei Minuten wieder 15 s, im Stromsparmodus immer 30 s")
    func intervals() {
        var time = ContinuousClock.now
        var isLow = false
        let clock = PollClock(.document, power: PowerState(isLowPower: { isLow }), now: { time })
        #expect(clock.interval == .seconds(15))
        clock.noteForeignChange()
        #expect(clock.interval == .seconds(3))
        isLow = true
        #expect(clock.interval == .seconds(30), "auch nach einer fremden Änderung")
        isLow = false
        time += .seconds(121)
        #expect(clock.interval == .seconds(15))
        let library = PollClock(.library, power: PowerState(isLowPower: { isLow }), now: { time })
        #expect(library.interval == .seconds(30))
        library.noteForeignChange()
        #expect(library.interval == .seconds(10))
        isLow = true
        #expect(library.interval == .seconds(60))
        #expect(!library.isRunning)
        library.stop()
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

    @Test("Die Uhr prüft im Takt, wartet beim Schreiben auf die Pause und reagiert sofort auf einen Wechsel des Abstands")
    func clock() async throws {
        let power = PowerState(isLowPower: { false })
        let clock = PollClock(.document, power: power)
        clock.fixedInterval = .milliseconds(80)
        var checks = 0, isBusy = false
        clock.start(isBusy: { isBusy }, check: { checks += 1 })
        clock.start(check: { checks += 100 })
        #expect(clock.isRunning)
        try await Task.sleep(for: .milliseconds(500))
        #expect(checks >= 3 && checks < 100)
        isBusy = true
        try await Task.sleep(for: .milliseconds(150))
        let before = checks
        try await Task.sleep(for: .milliseconds(500))
        #expect(checks == before, "während geschrieben wird, wird nicht geprüft")
        isBusy = false
        try await Task.sleep(for: .milliseconds(700))
        #expect(checks > before, "die Schreibpause holt es nach")
        clock.stop()
        let stopped = checks
        try await Task.sleep(for: .milliseconds(300))
        #expect(checks == stopped && !clock.isRunning)

        // Eine fremde Änderung und ein Wechsel des Stromsparmodus wecken die wartende Uhr.
        clock.fixedInterval = .seconds(600)
        clock.start(check: { checks += 1 })
        try await Task.sleep(for: .milliseconds(100))
        clock.fixedInterval = .milliseconds(50)
        clock.noteForeignChange()
        try await Task.sleep(for: .milliseconds(300))
        #expect(checks > stopped)
        clock.fixedInterval = .seconds(600)
        try await Task.sleep(for: .milliseconds(100))
        let waiting = checks
        clock.fixedInterval = .milliseconds(50)
        power.changed()
        try await Task.sleep(for: .milliseconds(300))
        #expect(checks > waiting)
        clock.stop()
    }

    /// Uhr des Dateizugriffs, die ein Test vorstellt.
    private nonisolated final class SteppedClock: @unchecked Sendable {
        /// Sperre für den Zeitpunkt.
        private let lock = NSLock()
        /// Zeitpunkt.
        private var date = Date(timeIntervalSince1970: 1_790_000_000)

        /// Jetziger Zeitpunkt.
        var now: Date {
            lock.withLock { date }
        }

        /// Stellt die Uhr vor.
        ///
        /// - Parameter seconds: Sekunden.
        func advance(_ seconds: TimeInterval) {
            lock.withLock { date += seconds }
        }
    }

    @Test("Offene, unberührte Notiz mit zwölf Seiten: höchstens ein Viertel der Zugriffe von 0.5.1")
    func idleAccesses() async throws {
        let backend = CountingBackend(), clock = SteppedClock()
        let root = Support.emptyDirectory()
        let store = LibraryStore(root: root, files: FileAccess(backend: backend, settings: RefreshSettings(level: .highest), now: { clock.now }))
        try store.prepare(now: clock.now)
        var note = try store.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", now: clock.now)
        for _ in 1..<12 {
            note = try store.addPage(to: note.id, now: clock.now).note
        }
        for page in note.pageIDs {
            try store.saveDrawing(EditorFixture.sketch.dataRepresentation(), noteID: note.id, pageID: page)
        }
        let id = note.id, shown = note.pageIDs[0]
        /// Zählt die Zugriffe von fünf gestellten Minuten.
        ///
        /// - Parameters:
        ///   - interval: Abstand der Prüfungen.
        ///   - restAge: Höchstalter der übrigen Seiten.
        /// - Returns: Zugriffe je Minute.
        func perMinute(every interval: TimeInterval, restAge: TimeInterval) throws -> Int {
            clock.advance(600)
            _ = try store.noteStamps(id, focus: shown, restAge: restAge)
            _ = backend.take()
            for _ in 0..<Int(300 / interval) {
                clock.advance(interval)
                _ = try store.noteStamps(id, focus: shown, restAge: restAge)
            }
            return backend.take().values.reduce(0, +) / 5
        }
        // 0.5.1: alle 3 Sekunden, übrige Seiten höchstens 30 Sekunden alt.
        let before = try perMinute(every: 3, restAge: 30)
        let after = try perMinute(
            every: PollPlan.interval(for: .document, sinceForeignChange: nil, isLowPower: false),
            restAge: PollPlan.restAge(sinceForeignChange: nil, isLowPower: false)
        )
        let lowPower = try perMinute(
            every: PollPlan.interval(for: .document, sinceForeignChange: nil, isLowPower: true),
            restAge: PollPlan.restAge(sinceForeignChange: nil, isLowPower: true)
        )
        print("Zugriffe je Minute im Ruhezustand: 0.5.1 \(before), jetzt \(after), Stromsparmodus \(lowPower)")
        #expect(after * 4 <= before, "je Minute \(after), vorher \(before)")
        #expect(lowPower < after)

        // Im Takt der Uhr: Ohne Anlass geschieht zwischen zwei Prüfungen nichts.
        let model = NoteEditorModel(noteID: id, service: LibraryService(store: store), defaults: Support.defaults())
        await model.open()
        try await Task.sleep(for: .seconds(1))
        _ = backend.take()
        try await Task.sleep(for: .seconds(4))
        #expect(backend.take().values.reduce(0, +) == 0, "in den ersten Sekunden wird nicht gefragt")
        await model.close()
        try await Support.remove(root)
    }

    @Test("Eigenes Schreiben löst keinen vollen Durchgang aus; fremdes schon und lässt rasch weiterfragen")
    func ownWriting() async throws {
        let (backend, service, note, root) = try counted()
        let model = NoteEditorModel(noteID: note.id, service: service, defaults: Support.defaults())
        await model.open()
        model.stopWatching()
        var drawing = model.drawing
        drawing.strokes.append(Support.stroke([CGPoint(x: 10, y: 300), CGPoint(x: 90, y: 330)]))
        model.drawingChanged(drawing)
        await model.flush()
        _ = backend.take()
        await model.syncFromStorage()
        #expect(backend.take()["lesen"] == nil, "der eigene Stand wird nicht zurückgelesen")
        #expect(model.poll.interval == .seconds(PollPlan.interval(for: .document, sinceForeignChange: nil, isLowPower: PowerState.shared.isLowPower())))

        let other = LibraryStore(root: root)
        let foreign = PKDrawing(strokes: drawing.strokes + [Support.stroke([CGPoint(x: 10, y: 500), CGPoint(x: 90, y: 530)])])
        try other.saveDrawing(foreign.dataRepresentation(), noteID: note.id, pageID: note.pageIDs[0])
        await model.syncFromStorage()
        #expect(model.drawing.strokes.count == 3)
        #expect(model.poll.interval <= .seconds(30) && (PowerState.shared.isLowPower() || model.poll.interval == .seconds(3)))
        await model.close()

        // Bibliothek: Eigenes wird nur nachgelesen, Fremdes lädt neu.
        let library = LibraryModel(service: service, defaults: Support.defaults())
        await library.reload()
        await library.waitForIndexing()
        let id = note.id
        try await service.perform { store in
            _ = try store.updateNote(id, now: Date()) { $0.title = "Umbenannt" }
            _ = try store.createBoard(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", background: .blank, folderID: nil, now: Date())
        }
        await library.refreshIfChanged()
        #expect(library.snapshot.note(id)?.title == "Umbenannt" && library.snapshot.notes.count == 2)
        #expect(library.poll.interval != .seconds(10))
        try await service.perform { try $0.deleteNote(id) }
        await library.refreshIfChanged()
        #expect(library.snapshot.notes.map(\.title) == ["Tafel"])
        _ = try other.createNote(kind: .looseNote, title: "Fremd", coverColorHex: "#378ADD", now: Date())
        await library.refreshIfChanged()
        #expect(library.snapshot.notes.count == 2)
        #expect(PowerState.shared.isLowPower() || library.poll.interval == .seconds(10))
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
        library.startWatching()
        library.startIndexing()
        await library.waitForIndexing()
        #expect(await !hasText())
        PowerState.shared.isLowPower = { false }
        PowerState.shared.changed()
        await library.waitForIndexing()
        #expect(await hasText())
        library.stopWatching()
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
