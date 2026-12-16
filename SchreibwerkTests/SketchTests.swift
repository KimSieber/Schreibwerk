//
//  SketchTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.6)
//
//  Zweck: Prüft den Bereich „Zeichnen lernen“ in der App: die Vorlagen
//  aus den Ressourcen (vollständig, im Zeichenfeld, beide Sprachen), die
//  Umrechnung in echte Striche, den Zustand (Suche, Übungsstand, Ablegen
//  als lose Notiz), den Ablauf einer Übung, das Einfügen eines Symbols in
//  Blatt und Fläche als ein Schritt der Rückgängig-Folge und den Aufbau
//  der Ansichten.
//
//  Abhängigkeiten: Testing, SwiftUI, PencilKit, SchreibwerkKern,
//  Schreibwerk, TestSupport, BoardSupport.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
@testable import Schreibwerk

@Suite("Zeichnen lernen: Vorlagen, Üben, Symbole")
@MainActor
struct SketchTests {
    /// Vorlage aus den Ressourcen.
    ///
    /// - Parameter id: Kennung.
    /// - Returns: Vorlage.
    /// - Throws: Fehler der Prüfung, wenn es die Vorlage nicht gibt.
    private func template(_ id: String) throws -> SketchTemplate {
        try #require(SketchResources.catalog.template(id))
    }

    /// Strich im Zeichenfeld.
    ///
    /// - Parameter y: Höhe des Strichs.
    /// - Returns: waagerechter Strich.
    private func line(_ y: CGFloat) -> PKStroke {
        Support.stroke([CGPoint(x: 20, y: y), CGPoint(x: 120, y: y), CGPoint(x: 220, y: y)])
    }

    @Test("Die Vorlagen der App: mindestens 60, mindestens 8 je Gruppe, vollständig, im Zeichenfeld, beide Sprachen")
    func resources() {
        let catalog = SketchResources.catalog
        #expect(SketchCheck.issues(of: catalog).isEmpty)
        #expect(catalog.templates.count >= 60)
        for group in SketchGroup.allCases {
            #expect(catalog.templates(in: group).count >= 8, "\(group.rawValue)")
            #expect(!group.title.isEmpty && group.testIdentifier == "sketch.group." + group.rawValue)
        }
        #expect(Set(SketchGroup.allCases.map(\.title)).count == 6)
        #expect(SketchResources.load(from: Bundle(for: Clock.self)).templates.isEmpty, "ohne Vorlagendatei bleibt der Katalog leer")
        let text = SketchText(de: "Haus", en: "House")
        #expect(text.localized == text.text(for: SketchResources.languageCode))
    }

    @Test("Aus einer Vorlage werden echte Striche in Art, Farbe und Stärke des Stifts – für jede Größe")
    func ink() throws {
        let house = try template("haus")
        var pen = ToolboxState.standard().selectedPen
        pen.colorHex = "#D85A30"
        pen.width = 0.5
        let small = SketchInk.strokes(of: house, in: CGRect(x: 100, y: 200, width: 160, height: 160), pen: pen)
        #expect(small.count == house.strokes.count)
        for stroke in small {
            #expect(stroke.ink.inkType == InkMapping.inkType(for: pen.kind))
            #expect(InkMapping.hex(for: stroke.ink.color) == "#D85A30")
            #expect(abs((stroke.path.first?.size.width ?? 0) - InkMapping.width(for: pen)) < 0.01)
            #expect(CGRect(x: 100, y: 200, width: 160, height: 160).insetBy(dx: -6, dy: -6).contains(stroke.renderBounds))
        }
        let large = SketchInk.strokes(of: house, in: CGRect(x: 0, y: 0, width: 800, height: 400), pen: pen)
        let bounds = large.reduce(CGRect.null) { $0.union($1.renderBounds) }
        #expect(bounds.minX >= 200 - 6 && bounds.maxX <= 600 + 6, "mittig und unverzerrt im breiten Rahmen")
        #expect(bounds.width > 250)
        #expect(SketchInk.strokes(of: house, in: .zero, pen: pen).isEmpty)
        #expect(SketchInk.stroke(through: [CGPoint(x: 1, y: 2), CGPoint(x: 30, y: 40)], pen: pen).path.count == 2)

        // Eine Übungszeichnung wird in einen Rahmen eingepasst.
        let drawing = PKDrawing(strokes: [Support.stroke([CGPoint(x: 0, y: 150), CGPoint(x: 150, y: 150), CGPoint(x: 300, y: 150)])])
        let fitted = SketchInk.fitted(drawing, from: 300, into: CGRect(x: 100, y: 50, width: 600, height: 150))
        #expect(abs(fitted.bounds.midX - 400) < 4 && abs(fitted.bounds.midY - 125) < 4 && fitted.bounds.width < 160)
    }

    @Test("Linienzug einer Vorlage: alle Striche, ein Ausschnitt der Folge, nichts außerhalb der Folge")
    func shape() throws {
        let house = try template("haus")
        let rect = CGRect(x: 0, y: 0, width: 200, height: 200)
        let all = SketchShape(template: house).path(in: rect)
        let first = SketchShape(template: house, count: 1).path(in: rect)
        let second = SketchShape(template: house, first: 1, count: 1).path(in: rect)
        #expect(!all.isEmpty && !first.isEmpty && !second.isEmpty)
        #expect(all.boundingRect.contains(first.boundingRect) && first.boundingRect != second.boundingRect)
        #expect(SketchShape(template: house, count: 0).path(in: rect).isEmpty)
        #expect(SketchShape(template: house, first: 99, count: 1).path(in: rect).isEmpty)
        #expect(SketchShape(template: house, first: -3, count: 99).path(in: rect).boundingRect == all.boundingRect)
    }

    @Test("Zustand: Suche nach Namen, Übungsstand markieren und zurücksetzen, Stand je Gruppe, Fehler der Ablage")
    func model() async throws {
        let (library, root) = Support.library()
        await library.reload()
        let clock = Clock()
        let sketches = SketchModel(service: library.service, now: clock.next)
        #expect(sketches.groups == SketchGroup.allCases && !sketches.isSearching && sketches.results.count == sketches.catalog.templates.count)
        sketches.searchText = "  pfeil "
        #expect(sketches.isSearching && sketches.results.count >= 5 && sketches.results.allSatisfy { $0.name.de.lowercased().contains("pfeil") })
        sketches.searchText = "gibtesnicht"
        #expect(sketches.results.isEmpty)

        await sketches.reload()
        #expect(sketches.practice.isEmpty && sketches.count("haus") == 0 && sketches.practicedCount(in: .objects) == 0)
        await sketches.markPracticed("haus")
        await sketches.markPracticed("haus")
        await sketches.markPracticed("uhr")
        #expect(sketches.count("haus") == 2 && sketches.count("uhr") == 1 && sketches.practicedCount(in: .objects) == 2)
        #expect(SketchModel.statusText(0) == "Noch nicht geübt" && SketchModel.statusText(2) == "2-mal geübt")

        // Ein zweiter Zustand über derselben Ablage liest denselben Stand.
        let other = SketchModel(service: library.service, catalog: SketchCatalog(templates: []), now: clock.next)
        await other.reload()
        #expect(other.count("haus") == 2 && other.groups.isEmpty)
        await sketches.clearPractice("haus")
        #expect(sketches.count("haus") == 0 && sketches.practicedCount(in: .objects) == 1)

        // Eine Kennung, die nicht als Dateiname taugt, meldet die Ablage als Fehler.
        await sketches.markPracticed("../x")
        #expect(sketches.errorMessage != nil && sketches.count("../x") == 0)
        sketches.errorMessage = nil
        await sketches.clearPractice("")
        #expect(sketches.errorMessage != nil)
        try await Support.remove(root)
        sketches.errorMessage = nil
    }

    @Test("Eine Übungszeichnung wird als lose Notiz abgelegt: Name der Vorlage, leeres Blatt, Zeichnung im oberen Teil der Seite")
    func adopt() async throws {
        let (library, root) = Support.library()
        await library.reload()
        let sketches = SketchModel(service: library.service)
        let house = try template("haus")
        let nothing = await sketches.adopt(PKDrawing(), side: 300, template: house, into: library)
        #expect(nothing == nil && library.snapshot.notes.isEmpty)

        let drawing = PKDrawing(strokes: [line(40), line(260)])
        let note = try #require(await sketches.adopt(drawing, side: 300, template: house, into: library))
        #expect(note.kind == .looseNote && note.title == house.name.localized && note.defaultPaper.style == .blank)
        #expect(library.snapshot.notes(in: .looseNotes).map(\.id) == [note.id])
        let noteID = note.id
        let pageID = try #require(note.pageIDs.first)
        let data = try #require(try await library.service.perform { try $0.loadDrawing(noteID: noteID, pageID: pageID) })
        let stored = try PKDrawing(data: data)
        let page = PaperSettings.standard.format.size
        #expect(stored.strokes.count == 2 && CGRect(origin: .zero, size: page).contains(stored.bounds))
        // Die Striche reichen im Zeichenfeld (300) von 20 bis 220: Ihre Mitte liegt 30 Punkt links der Mitte des Felds.
        #expect(abs(stored.bounds.midX - (page.width / 2 - 30)) < 6 && stored.bounds.maxY < page.height / 2 + 60)

        // Der zweite Versuch bekommt einen eigenen Titel.
        let second = try #require(await sketches.adopt(drawing, side: 300, template: house, into: library))
        #expect(second.title != note.title && second.title.hasPrefix(house.name.localized))

        let placed = SketchModel.placement(on: CGSize(width: 595, height: 842), side: 300)
        #expect(placed.minX == 147.5 && abs(placed.minY - 101.04) < 0.001 && placed.size == CGSize(width: 300, height: 300))
        #expect(SketchModel.placement(on: CGSize(width: 420, height: 595), side: 900).width == 336)
        #expect(SketchModel.placement(on: CGSize(width: 200, height: 200), side: 0).width == 1)
        await library.waitForIndexing()
        try await Support.remove(root)
    }

    @Test("Ist die Ablage nicht erreichbar, entsteht keine Notiz und der Fehler wird gemeldet")
    func adoptFails() async throws {
        let (library, root) = Support.library()
        await library.reload()
        try await Support.remove(root)
        try Data("x".utf8).write(to: root)
        let sketches = SketchModel(service: library.service)
        let note = await sketches.adopt(PKDrawing(strokes: [line(40)]), side: 300, template: try template("haus"), into: library)
        #expect(note == nil && sketches.errorMessage != nil)
        await sketches.reload()
        try FileManager.default.removeItem(at: root)
    }

    @Test("Ablauf: Schritte vor und zurück, selbsttätiger Ablauf bis zum Ende, Durchpausen Strich für Strich, Leeren")
    func session() throws {
        let house = try template("haus")
        let session = SketchSession(template: house)
        #expect(session.mode == .steps && session.step == 1 && session.strokeCount == 4 && !session.canStepBack && session.canStepForward)
        #expect(session.hint == house.strokes[0].hint.localized && session.progressText == "Schritt 1 von 4")
        session.stepBack()
        #expect(session.step == 1)
        session.stepForward()
        session.stepForward()
        #expect(session.step == 3 && session.hint == house.strokes[2].hint.localized && session.canStepBack)
        session.stepBack()
        #expect(session.step == 2 && session.drawing.strokes.isEmpty)

        // Von selbst ablaufen: bis zum letzten Strich, dann Halt; am Ende beginnt es von vorn.
        session.tick()
        #expect(session.step == 2, "ohne Ablauf wirkt der Takt nicht")
        session.togglePlaying()
        #expect(session.isPlaying)
        session.tick()
        #expect(session.step == 3 && session.isPlaying)
        session.tick()
        #expect(session.step == 4 && !session.isPlaying && !session.canStepForward)
        session.stepForward()
        #expect(session.step == 4)
        session.togglePlaying()
        #expect(session.step == 1 && session.isPlaying)
        session.togglePlaying()
        #expect(!session.isPlaying)
        session.togglePlaying()
        session.stepForward()
        #expect(!session.isPlaying && session.step == 2, "ein Schritt von Hand beendet den Ablauf")
        session.togglePlaying()
        session.stepBack()
        #expect(!session.isPlaying && session.step == 1)
        session.stepForward()
        session.clear()
        #expect(session.step == 1)

        // Durchpausen: Jeder gezeichnete Strich rückt den hervorgehobenen weiter.
        session.togglePlaying()
        session.mode = .trace
        #expect(!session.isPlaying && session.nextTraceIndex == 0 && session.progressText == "Strich 1 von 4")
        session.traceDrawing = PKDrawing(strokes: [line(30), line(60)])
        #expect(session.nextTraceIndex == 2 && session.hint == house.strokes[2].hint.localized && session.progressText == "Strich 3 von 4")
        #expect(session.drawing.strokes.count == 2)
        session.traceDrawing = PKDrawing(strokes: [line(30), line(60), line(90), line(120), line(150)])
        #expect(session.nextTraceIndex == nil && session.hint.contains("Alle Striche") && session.progressText == "Strich 4 von 4")
        session.clear()
        #expect(session.traceDrawing.strokes.isEmpty && session.nextTraceIndex == 0)

        // Frei üben: eigenes Feld; das Durchgepauste bleibt davon unberührt.
        session.traceDrawing = PKDrawing(strokes: [line(30)])
        session.mode = .free
        #expect(session.drawing.strokes.isEmpty && session.progressText.isEmpty && !session.hint.isEmpty)
        session.freeDrawing = PKDrawing(strokes: [line(30), line(60)])
        #expect(session.drawing.strokes.count == 2)
        session.clear()
        #expect(session.freeDrawing.strokes.isEmpty && session.traceDrawing.strokes.count == 1)
        #expect(SketchMode.allCases.map(\.id) == ["steps", "trace", "free"] && Set(SketchMode.allCases.map(\.title)).count == 3)

        // Eine Vorlage aus einem Strich läuft nicht ab.
        let single = SketchSession(template: try template("kreis"))
        single.togglePlaying()
        #expect(!single.isPlaying && !single.canStepForward && single.step == 1)
        single.stepForward()
        #expect(single.step == 1)
    }

    @Test("Symbol auf dem Blatt: echte Striche in der Mitte des Ausschnitts, ein Schritt der Rückgängig-Folge")
    func insertOnPage() throws {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        let window = Support.host(view)
        defer { window.isHidden = true }
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing(strokes: [line(700)]))
        let pen = ToolboxState.standard().selectedPen
        let house = try template("haus")
        let proxy = CanvasProxy()
        proxy.view = view
        proxy.insertSketch(house, pen: pen)
        #expect(view.canvas.drawing.strokes.count == 1 + house.strokes.count)
        let added = view.canvas.drawing.strokes.suffix(house.strokes.count).reduce(CGRect.null) { $0.union($1.renderBounds) }
        let center = view.visibleCenter
        #expect(abs(added.midX - center.x) < SketchInk.symbolSide / 2 && abs(added.midY - center.y) < SketchInk.symbolSide / 2)
        #expect(added.width <= SketchInk.symbolSide + 12 && CGRect(origin: .zero, size: view.pageSize).insetBy(dx: -6, dy: -6).contains(added))
        #expect(proxy.canUndo)
        proxy.undo()
        #expect(view.canvas.drawing.strokes.count == 1, "Rückgängig nimmt das ganze Symbol zurück")
        proxy.redo()
        #expect(view.canvas.drawing.strokes.count == 1 + house.strokes.count)

        // Eine Vorlage ohne Striche fügt nichts ein; ohne Fläche geschieht nichts.
        view.insertSketch(SketchTemplate(id: "leer", group: .shapes, name: SketchText(de: "a", en: "b"), strokes: []), pen: pen)
        #expect(view.canvas.drawing.strokes.count == 1 + house.strokes.count)
        CanvasProxy().insertSketch(house, pen: pen)
    }

    @Test("Symbol auf der Fläche (Whiteboard, Mindmap): Striche in der Mitte des Ausschnitts, ein Schritt der Rückgängig-Folge")
    func insertOnBoard() throws {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        let pen = ToolboxState.standard().selectedPen
        let house = try template("haus")
        view.insertSketch(house, pen: pen)
        #expect(view.canvas.drawing.strokes.count == house.strokes.count)
        #expect(view.history.undoSteps.count == 1 && !recorder.changedTiles.isEmpty)
        let bounds = BoardInk.toBoard(view.canvas.drawing.strokes).reduce(CGRect.null) { $0.union($1.renderBounds) }
        #expect(abs(bounds.midX - view.camera.center.x) < SketchInk.symbolSide / 2 && abs(bounds.midY - view.camera.center.y) < SketchInk.symbolSide / 2)
        view.insertSketch(try template("kreis"), pen: pen)
        #expect(view.canvas.drawing.strokes.count == house.strokes.count + 1 && view.history.undoSteps.count == 2)
        view.undo()
        #expect(view.canvas.drawing.strokes.count == house.strokes.count)
        view.undo()
        #expect(view.canvas.drawing.strokes.isEmpty)
        view.insertSketch(SketchTemplate(id: "leer", group: .shapes, name: SketchText(de: "a", en: "b"), strokes: []), pen: pen)
        #expect(view.history.undoSteps.isEmpty)
    }

    @Test("Symbol in der Mindmap: Es rückt neben die Knoten, statt unter dem Thema zu verschwinden")
    func insertBesideNodes() async throws {
        let stage = try await MindStage()
        defer { stage.window.isHidden = true }
        let view = stage.view
        let topic = try #require(stage.mind.frame(of: stage.root))
        #expect(topic.contains(view.camera.center), "das Thema steht in der Mitte des Ausschnitts")
        view.insertSketch(try template("haus"), pen: ToolboxState.standard().selectedPen)
        let bounds = BoardInk.toBoard(view.canvas.drawing.strokes).reduce(CGRect.null) { $0.union($1.renderBounds) }
        #expect(!bounds.isNull && !bounds.intersects(topic), "das Symbol liegt nicht auf dem Thema")
        #expect(bounds.minY > topic.maxY && abs(bounds.midX - topic.midX) < SketchInk.symbolSide / 2, "es steht darunter")
        #expect(view.canUndo)
        view.undo()
        #expect(view.canvas.drawing.strokes.isEmpty)
    }

    @Test("Zeichenfeld: Die Zeichnung folgt dem Feld und das Feld der Zeichnung; die Zahl der Striche wird genannt")
    func pad() throws {
        var stored = PKDrawing()
        let binding = Binding(get: { stored }, set: { stored = $0 })
        let coordinator = SketchPad.Coordinator(drawing: binding)
        let canvas = PKCanvasView()
        canvas.drawing = PKDrawing(strokes: [line(30), line(60)])
        coordinator.canvasViewDrawingDidChange(canvas)
        #expect(stored.strokes.count == 2 && canvas.accessibilityValue == "2 Striche")
        coordinator.canvasViewDrawingDidChange(canvas)
        coordinator.isSetting = true
        canvas.drawing = PKDrawing()
        coordinator.canvasViewDrawingDidChange(canvas)
        #expect(stored.strokes.count == 2 && canvas.accessibilityValue == "0 Striche", "was die Ansicht selbst setzt, schreibt sie nicht zurück")

        var shown = PKDrawing(strokes: [line(30)])
        let pen = ToolboxState.standard().selectedPen
        let host = UIHostingController(rootView: SketchPad(drawing: Binding(get: { shown }, set: { shown = $0 }), pen: pen).frame(width: 300, height: 300))
        let window = Support.window(size: CGSize(width: 320, height: 320))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let pad = try #require(Self.find(PKCanvasView.self, in: host.view))
        #expect(pad.drawing.strokes.count == 1 && pad.accessibilityIdentifier == "sketch.pad" && pad.accessibilityValue == "1 Striche")
        #expect(pad.drawingPolicy == .anyInput && !pad.isScrollEnabled && pad.tool is PKInkingTool)
        window.isHidden = true
    }

    /// Sucht die erste Unteransicht einer Art.
    ///
    /// - Parameters:
    ///   - type: gesuchte Art.
    ///   - view: Ansicht, in der gesucht wird.
    /// - Returns: gefundene Ansicht oder `nil`.
    private static func find<T: UIView>(_ type: T.Type, in view: UIView) -> T? {
        if let match = view as? T {
            return match
        }
        for child in view.subviews {
            if let match = find(type, in: child) {
                return match
            }
        }
        return nil
    }

    @Test("Die Ansichten bauen sich auf: Übersicht, Suche, Gruppe, Üben in allen drei Arten, Auswahl eines Symbols, Seitenleiste")
    func views() async throws {
        let (library, root) = Support.library()
        await library.reload()
        let sketches = SketchModel(service: library.service)
        await sketches.markPracticed("haus")
        let house = try template("haus")
        await Support.renderAndWait(NavigationStack { SketchBrowserView(library: library, sketches: sketches) }, milliseconds: 300)
        await Support.renderAndWait(NavigationStack { SketchBrowserView(library: library) }, size: CGSize(width: 390, height: 800), milliseconds: 300)
        sketches.searchText = "haus"
        await Support.renderAndWait(NavigationStack { SketchBrowserView(library: library, sketches: sketches) }, milliseconds: 300)
        sketches.searchText = "gibtesnicht"
        await Support.renderAndWait(NavigationStack { SketchBrowserView(library: library, sketches: sketches) }, milliseconds: 300)
        sketches.searchText = ""
        Support.render(NavigationStack { SketchGroupView(group: .objects, sketches: sketches, library: library) })
        Support.render(SketchTile(template: house, practiced: 3), size: CGSize(width: 160, height: 220))
        Support.render(SketchTile(template: house, practiced: nil), size: CGSize(width: 160, height: 220))
        Support.render(SketchFigure(template: house), size: CGSize(width: 160, height: 160))
        var picked: [String] = []
        Support.render(SketchGrid(templates: [house], practiced: nil, identifierPrefix: "x.") { picked.append($0.id) }, size: CGSize(width: 300, height: 300))
        Support.render(SketchPickerSheet { picked.append($0.id) })
        Support.render(SketchPickerSheet(catalog: SketchCatalog(templates: [])) { picked.append($0.id) }, size: CGSize(width: 390, height: 700))
        #expect(picked.isEmpty)
        #expect(SketchBrowserView.summary(count: 16, practiced: 3) == "16 Vorlagen, 3 geübt")

        for size in [CGSize(width: 820, height: 1180), CGSize(width: 390, height: 800)] {
            await Support.renderAndWait(NavigationStack { SketchPracticeView(template: house, sketches: sketches, library: library) }, size: size, milliseconds: 300)
        }
        sketches.errorMessage = "Fehler"
        await Support.renderAndWait(NavigationStack { SketchPracticeView(template: house, sketches: sketches, library: library) }, milliseconds: 300)
        sketches.errorMessage = nil

        library.selectedSection = .sketching
        #expect(LibrarySection.sketching.title(in: library.snapshot) == "Zeichnen lernen" && LibrarySection.sketching.testIdentifier == "section.sketching")
        #expect(!LibrarySection.sketching.systemImage.isEmpty && library.snapshot.count(in: .sketching) == 0 && library.visibleNotes.isEmpty)
        await library.waitForIndexing()
        try await Support.remove(root)
    }
}
