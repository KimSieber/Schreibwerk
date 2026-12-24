//
//  ResumeTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.2, SW-56)
//
//  Zweck: Tests zum Fortsetzen an derselben Stelle und zum geordneten
//  Wechsel in den Hintergrund: Merker auf dem Gerät, Ziel beim Start,
//  Ausschnitt des Blatts, offene Lupenleiste, fehlende Dokumente ohne
//  Fehlermeldung, Sichern in einer Hintergrundaufgabe, Tor vor der Ablage,
//  Ablauf der Frist, „Bildschirm anlassen“.
//
//  Abhängigkeiten: Testing, PencilKit, SwiftUI, SchreibwerkKern, Schreibwerk.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

/// Hintergrundaufgaben, die nur mitschreiben.
private final class RecordedTasks: BackgroundTasking {
    /// Offene Aufgaben mit dem Aufruf beim Ablauf der Frist.
    var open: [Int: () -> Void] = [:]
    /// Zahl aller begonnenen Aufgaben.
    var begun = 0

    /// Vermerkt eine Aufgabe.
    func begin(_ name: String, onExpiration: @escaping () -> Void) -> Int {
        begun += 1
        open[begun] = onExpiration
        return begun
    }

    /// Streicht eine Aufgabe.
    func end(_ id: Int) {
        open[id] = nil
    }
}

/// Tests zum Fortsetzen nach dem Start und zum Hintergrund.
@Suite("Fortsetzen und Hintergrund", .serialized)
struct ResumeTests {
    @Test("Der Merker: öffnen, Ausschnitt und Lupe gebündelt, schließen, Bereich")
    func store() async throws {
        let defaults = Support.defaults()
        let store = ResumeStore(defaults: defaults)
        #expect(store.point == nil && store.section == nil)
        let id = UUID(), page = UUID()
        store.opened(id, kind: .notebook)
        #expect(ResumeStore(defaults: defaults).point == ResumePoint(documentID: id, kind: .notebook), "beim Öffnen sofort")

        let viewport = SheetViewport(pageID: page, origin: CGPoint(x: 1, y: 2), zoom: 2, viewWidth: 800)
        let lens = ResumeLens(pageID: page, placement: LensPlacement(origin: CGPoint(x: 5, y: 6), leftMargin: 7))
        store.note(viewport, of: UUID())
        #expect(store.point?.viewport == nil, "ein anderes Dokument ändert den Merker nicht")
        store.note(viewport, of: id)
        store.note(viewport, of: id)
        store.note(lens, of: id)
        store.note(lens, of: UUID())
        #expect(ResumeStore(defaults: defaults).point?.viewport == nil, "noch nicht geschrieben")
        try await Task.sleep(for: .milliseconds(900))
        #expect(ResumeStore(defaults: defaults).point == ResumePoint(documentID: id, kind: .notebook, viewport: viewport, lens: lens))
        store.opened(id, kind: .notebook)
        #expect(store.point?.viewport == viewport, "dasselbe Dokument behält seinen Ausschnitt")
        store.note(nil as ResumeLens?, of: id)
        store.save()
        #expect(ResumeStore(defaults: defaults).point?.lens == nil)
        store.closed()
        #expect(ResumeStore(defaults: defaults).point == nil)

        store.section = .notebooks
        store.section = nil
        #expect(ResumeStore(defaults: defaults).section == .notebooks, "ohne Wahl bleibt der letzte Bereich gemerkt")
    }

    @Test("Ziel beim Start: offenes Dokument mit seiner Art; Papierkorb und Gelöschtes führen in die Bibliothek")
    func route() async throws {
        let defaults = Support.defaults()
        let fixture = Support.library().model
        let library = LibraryModel(service: fixture.service, defaults: defaults)
        await library.reload()
        let board = try #require(await library.createNote(kind: .whiteboard, title: "Tafel", coverColorHex: "#000000", paper: .standard, folderID: nil))
        #expect(library.resumeRoute() == nil)
        library.noteOpened(NoteRoute(noteID: board.id, pageID: nil))

        let next = LibraryModel(service: fixture.service, defaults: defaults)
        #expect(next.resumeRoute() == nil, "ein leerer, aber vollständiger Stand kennt das Dokument nicht")
        await next.reload()
        let route = try #require(next.resumeRoute())
        #expect(route.noteID == board.id && route.kind == .whiteboard && route.isResumed)
        await next.setTrashed(board.id, trashed: true)
        #expect(next.resumeRoute() == nil)
        await next.deletePermanently(board.id)
        #expect(next.resumeRoute() == nil)
        next.noteOpened(NoteRoute(noteID: UUID(), pageID: nil, kind: .mindmap))
        #expect(next.resume.point?.kind == .mindmap, "ohne Eintrag in der Bibliothek zählt die Art des Ziels")
        next.noteOpened(nil)
        #expect(next.resume.point == nil)
    }

    /// Merkt, ob eine Ansicht noch gezeigt wird.
    private final class Shown {
        /// `true`, solange die Ansicht gezeigt wird.
        var isShown = true
    }

    /// Zeigt eine Ansicht als Ziel einer Navigation und prüft, dass sie sich selbst schließt.
    ///
    /// - Parameter content: Ansicht.
    private func expectDismissal(_ content: @escaping () -> some View, line: Int = #line) async throws {
        let state = Shown()
        let binding = Binding(get: { state.isShown }, set: { state.isShown = $0 })
        await Support.renderAndWait(NavigationStack {
            Color.clear.navigationDestination(isPresented: binding, destination: content)
        }, milliseconds: 1500)
        #expect(!state.isShown, "Zeile \(line)")
    }

    @Test("Fehlt das Dokument beim Fortsetzen, schließt sich seine Ansicht von selbst")
    func missingViews() async throws {
        let library = Support.library().model
        try await expectDismissal { NoteEditorView(noteID: UUID(), library: library, isResumed: true) }
        try await expectDismissal { BoardEditorView(boardID: UUID(), library: library, isResumed: true) }
        try await expectDismissal { PDFReaderView(documentID: UUID(), library: library, isResumed: true) }
    }

    @Test("Gibt es das Dokument nicht mehr oder liegt es im Papierkorb, endet das Fortsetzen ohne Fehlermeldung")
    func missing() async throws {
        let fixture = Support.library().model
        let note = NoteEditorModel(noteID: UUID(), service: fixture.service, defaults: Support.defaults())
        note.isResumed = true
        await note.open()
        #expect(note.isResumeMissing && note.errorMessage == nil && !note.isLoaded)
        let board = BoardModel(boardID: UUID(), service: fixture.service, defaults: Support.defaults())
        board.isResumed = true
        await board.open()
        #expect(board.isResumeMissing && board.errorMessage == nil && !board.isLoaded)

        let time = Date()
        let trashed = try await fixture.service.perform { store in
            let made = try store.createNote(kind: .notebook, title: "A", coverColorHex: "#000000", paper: .standard, folderID: nil, now: time)
            return try store.setTrashed(made.id, trashed: true, now: time)
        }
        let model = NoteEditorModel(noteID: trashed.id, service: fixture.service, defaults: Support.defaults())
        model.isResumed = true
        await model.open()
        #expect(model.isResumeMissing && !model.isLoaded)
        // Ohne Fortsetzen bleibt ein fehlendes Dokument ein Fehler.
        let plain = NoteEditorModel(noteID: UUID(), service: fixture.service, defaults: Support.defaults())
        await plain.open()
        #expect(!plain.isResumeMissing && plain.errorMessage != nil)
    }

    @Test("Das Blatt meldet seinen Ausschnitt und stellt ihn wieder her, auch wenn die Leisten erst danach erscheinen")
    func viewport() async throws {
        let page = UUID()
        let recorder = CanvasRecorder()
        let first = PageCanvasView(frame: .zero)
        first.delegate = recorder
        let window = Support.host(first, size: CGSize(width: 800, height: 900))
        first.topCover = 80
        first.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        first.canvas.zoomScale = first.canvas.zoomScale * 1.6
        first.scrollViewDidZoom(first.canvas)
        first.canvas.contentOffset = CGPoint(x: 120, y: 400)
        #expect(recorder.moves > 0, "Rollen wird gemeldet")
        let remembered = try #require(first.viewport(of: page))
        #expect(remembered.pageID == page && remembered.viewWidth == 800)

        let second = PageCanvasView(frame: .zero)
        let calls = CanvasRecorder()
        second.delegate = calls
        second.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        second.restore(remembered)
        #expect(second.viewport(of: page) == nil, "solange eingerichtet wird, gibt es nichts zu merken")
        let other = Support.host(second, size: CGSize(width: 800, height: 900))
        second.topCover = 80
        second.revealLens(animated: false)
        #expect(abs(second.canvas.zoomScale - first.canvas.zoomScale) < 0.01)
        #expect(abs(second.canvas.contentOffset.x - 120) < 2 && abs(second.canvas.contentOffset.y - 400) < 2, "\(second.canvas.contentOffset)")
        // Eine Änderung der Höhe (Lupenleiste) lässt den Ausschnitt stehen.
        second.frame = CGRect(x: 0, y: 0, width: 800, height: 640)
        second.layoutIfNeeded()
        #expect(abs(second.canvas.contentOffset.y - 400) < 2)
        // Die erste Berührung gibt den Ausschnitt frei.
        second.track(.began, at: CGPoint(x: 10, y: 10), time: 1)
        second.track(.ended, at: CGPoint(x: 10, y: 10), time: 1.1)
        #expect(second.viewport(of: page) != nil && calls.moves > 0)
        second.finishRestoring()

        window.isHidden = true
        other.isHidden = true

        // Ein Ausschnitt am Seitenanfang bleibt am Anfang, wenn die Leisten dazukommen.
        let top = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 900))
        top.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        top.restore(SheetViewport(pageID: page, origin: CGPoint(x: -20, y: -500), zoom: Double(top.canvas.zoomScale), viewWidth: 800))
        top.topCover = 90
        #expect(abs(top.canvas.contentOffset.y + top.canvas.adjustedContentInset.top) < 1)
        try await Task.sleep(for: PageCanvasView.restoreTime + .milliseconds(300))
        #expect(top.viewport(of: page) != nil, "nach kurzer Zeit gehört der Ausschnitt dem Nutzer")
    }

    @Test("Eine offene Lupenleiste steht nach dem Start wieder an derselben Stelle")
    func lens() throws {
        let page = LensStore.PageInfo(id: UUID(), size: PaperFormat.a4Portrait.size, style: .lined)
        let first = LensStore(defaults: Support.defaults())
        #expect(first.resumePoint == nil)
        first.toggle()
        first.show(page)
        first.setStripSize(CGSize(width: 1000, height: 220))
        first.move(to: CGPoint(x: 90, y: 300))
        let remembered = try #require(first.resumePoint)
        let second = LensStore(resumed: remembered, defaults: Support.defaults())
        #expect(second.isOn && second.lens == nil)
        second.show(page)
        second.setStripSize(CGSize(width: 1000, height: 220))
        #expect(second.lens?.window.origin == first.lens?.window.origin)
        #expect(second.resumePoint == remembered)
    }

    @Test("Im Hintergrund: erst sichern, dann ruht die Ablage; nach der Rückkehr laufen wartende Zugriffe weiter")
    func background() async throws {
        let fixture = Support.library().model
        let tasks = RecordedTasks()
        let active = ActiveCoordinations()
        let keeper = BackgroundKeeper(service: fixture.service, tasks: tasks, active: active)
        var steps: [String] = []
        let saver = keeper.register {
            _ = try? await fixture.service.perform { _ in true }
            steps.append("gesichert")
        }
        let closing = keeper.finish {
            try? await Task.sleep(for: .milliseconds(100))
            steps.append("geschlossen")
        }
        #expect(tasks.open.count == 1, "auch das Sichern beim Schließen läuft in einer Hintergrundaufgabe")
        keeper.enterBackground { steps.append("ruht") }
        #expect(tasks.open.count == 2 && fixture.service.gate.isOpen, "die Aufgabe beginnt sofort, das Tor schließt erst nach dem Sichern")
        await keeper.waitUntilSettled()
        await closing.value
        #expect(steps.last == "ruht" && Set(steps) == ["gesichert", "geschlossen", "ruht"])
        #expect(tasks.open.isEmpty && !fixture.service.gate.isOpen)

        let late = Task { try await fixture.service.perform { _ in 7 } }
        try await Task.sleep(for: .milliseconds(100))
        keeper.enterForeground()
        #expect(try await late.value == 7)

        // Kommt die App während des Sicherns zurück, schließt das Tor nicht mehr.
        keeper.unregister(saver)
        keeper.unregister(nil)
        let slow = keeper.register { try? await Task.sleep(for: .milliseconds(150)) }
        keeper.enterBackground()
        keeper.enterForeground()
        await keeper.waitUntilSettled()
        #expect(fixture.service.gate.isOpen && tasks.open.isEmpty)
        keeper.unregister(slow)
    }

    @Test("Läuft die Frist des Systems ab, beginnt kein Zugriff mehr und die Aufgabe endet genau einmal")
    func expiration() async throws {
        let fixture = Support.library().model
        let tasks = RecordedTasks()
        let keeper = BackgroundKeeper(service: fixture.service, tasks: tasks, active: ActiveCoordinations())
        var isSaved = false
        _ = keeper.register {
            try? await Task.sleep(for: .milliseconds(200))
            _ = try? await fixture.service.perform { _ in true }
            isSaved = true
        }
        keeper.enterBackground()
        let expire = try #require(tasks.open.values.first)
        expire()
        #expect(tasks.open.isEmpty && !fixture.service.gate.isOpen)
        try await Task.sleep(for: .milliseconds(400))
        #expect(!isSaved, "Ungesichertes wartet auf die Rückkehr")
        keeper.enterForeground()
        await keeper.waitUntilSettled()
        #expect(isSaved && fixture.service.gate.isOpen)
    }

    @Test("Die Aufgaben des Systems lassen sich beginnen und beenden")
    func systemTasks() {
        let tasks = SystemBackgroundTasks()
        let id = tasks.begin("Test") {}
        tasks.end(id)
        #expect(id != UIBackgroundTaskIdentifier.invalid.rawValue)
    }

    @Test("„Bildschirm anlassen“: nur mit offenem Dokument, nur im Vordergrund, bis zur gewählten Zeit nach der letzten Eingabe")
    func awake() async throws {
        let defaults = Support.defaults()
        var time = ContinuousClock.now
        var calls: [Bool] = []
        let awake = ScreenAwake(defaults: defaults, now: { time }, setIdleTimerDisabled: { calls.append($0) })
        #expect(awake.option == .off)
        awake.setDocumentOpen(true)
        #expect(!awake.isHolding && calls.isEmpty, "ab Werk aus")
        awake.option = .fiveMinutes
        #expect(awake.isHolding && calls == [true])
        time += .seconds(299)
        awake.update()
        #expect(awake.isHolding)
        awake.noteInput()
        time += .seconds(299)
        awake.update()
        #expect(awake.isHolding, "jede Eingabe beginnt die Zeit neu")
        time += .seconds(2)
        awake.update()
        #expect(!awake.isHolding && calls == [true, false], "danach gilt wieder das System")
        awake.noteInput()
        awake.setForeground(false)
        #expect(!awake.isHolding, "im Hintergrund immer aufgehoben")
        awake.setForeground(true)
        #expect(awake.isHolding)
        awake.setDocumentOpen(false)
        #expect(!awake.isHolding, "beim Schließen immer aufgehoben")
        #expect(ScreenAwake(defaults: defaults, setIdleTimerDisabled: { _ in }).option == .fiveMinutes, "gemerkt je Gerät")
        #expect(ScreenAwakeOption.tenMinutes.duration == .seconds(600) && ScreenAwakeOption.off.duration == nil)
        #expect(Set(ScreenAwakeOption.allCases.map(\.displayName)).count == 3 && ScreenAwakeOption.off.id == "off")
    }

    @Test("Jede Eingabe des Fensters zählt: Berührung und Tastatur")
    func watcher() {
        let window = Support.window(size: CGSize(width: 200, height: 200))
        let view = InputWatcher.WatcherView(frame: .zero)
        var inputs = 0
        view.onInput = { inputs += 1 }
        let before = window.gestureRecognizers?.count ?? 0
        window.rootViewController = UIViewController()
        window.rootViewController?.view.addSubview(view)
        window.makeKeyAndVisible()
        #expect((window.gestureRecognizers?.count ?? 0) == before + 1)
        let observer = window.gestureRecognizers?.compactMap { $0 as? TouchObserver }.last
        observer?.handler?(.began, .zero, 0)
        NotificationCenter.default.post(name: UITextView.textDidChangeNotification, object: nil)
        #expect(inputs == 2)
        view.removeFromSuperview()
        #expect((window.gestureRecognizers?.count ?? 0) == before)
        #expect(InputWatcher.WatcherView(coder: NSCoder()) == nil)
    }
}
