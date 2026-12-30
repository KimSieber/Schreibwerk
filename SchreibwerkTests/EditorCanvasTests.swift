//
//  EditorCanvasTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 14.12.2026 (v0.1.6: Aufzeichnung der Meldungen zur Lupe)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst; v0.3.3: Leisten als Rand der Anzeige)
//  Geändert: 18.12.2026 (v0.3.4: Das Lasso ist kein Werkzeug von PencilKit mehr)
//
//  Zweck: Prüft die Bausteine des Editors unterhalb der Oberfläche –
//  Übersetzung der Stiftleiste in PencilKit-Werkzeuge, Speicherung der
//  Stiftleiste, Zeichenfläche (Laden, Werkzeug, Formenerkennung,
//  Rückgängig), Textfelder und Bilder, Seitenzeichner, PDF-Hilfen und die
//  Vermittlung zwischen Fläche und Modell.
//
//  Abhängigkeiten: Testing, Foundation, PDFKit, PencilKit, UIKit,
//  SchreibwerkKern, Schreibwerk.
//

import Foundation
import PDFKit
import PencilKit
import PhotosUI
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

/// Zeichnet die Ereignisse einer Zeichenfläche auf.
final class CanvasRecorder: PageCanvasViewDelegate {
    /// Anzahl gemeldeter Änderungen der Zeichnung.
    var drawingChanges = 0
    /// Gemeldete Pencil-Gesten.
    var gestures: [PencilGestureKind] = []
    /// Zuletzt gemeldete Elemente.
    var elements: [PageElement] = []
    /// Anzahl gemeldeter Änderungen der Elemente.
    var elementChanges = 0
    /// Zuletzt gemeldete Auswahl.
    var selection: PageElement?
    /// Anzahl gemeldeter Tipps auf die Seite.
    var taps = 0
    /// Gemeldete Wünsche, den Rahmen der Lupe zu verschieben.
    var lensMoves: [CGPoint] = []
    /// Gemeldete Wünsche, die Breite des Rahmens der Lupe zu ändern.
    var lensWidths: [CGFloat] = []
    /// Gemeldete neue Striche.
    var addedStrokes: [CGRect] = []
    /// Anzahl gemeldeter Änderungen des Ausschnitts.
    var moves = 0

    /// Gemeldete Stellen, an die das Fenster der Lupe soll.
    var aims: [CGPoint] = []
    /// Gemeldete neue Höhen von Auftragszeichen.
    var signMoves: [(id: UUID, y: Double)] = []
    /// Gemeldete Züge über den Rand.
    var pulls: [(direction: PageTurnDirection?, isReleased: Bool)] = []

    /// Merkt die Stelle eines Fingertipps.
    func pageCanvas(_ view: PageCanvasView, didAimLensAt point: CGPoint) {
        aims.append(point)
    }

    /// Merkt die neue Höhe eines Zeichens.
    func pageCanvas(_ view: PageCanvasView, didMoveAssignment id: UUID, to y: Double) {
        signMoves.append((id, y))
    }

    /// Merkt einen Zug über den Rand.
    func pageCanvas(_ view: PageCanvasView, didPull direction: PageTurnDirection?, isReleased: Bool) {
        pulls.append((direction, isReleased))
    }

    /// Anzahl gemeldeter Änderungen an Notizzetteln.
    var slipChanges = 0

    /// Zählt Änderungen an Notizzetteln.
    func pageCanvasDidChangeSlips(_ view: PageCanvasView) {
        slipChanges += 1
    }

    /// Zählt Rollen und Zoomen.
    func pageCanvasDidMove(_ view: PageCanvasView) {
        moves += 1
    }

    /// Merkt den Wunsch, den Rahmen der Lupe zu verschieben.
    func pageCanvas(_ view: PageCanvasView, didMoveLensTo origin: CGPoint) {
        lensMoves.append(origin)
    }

    /// Merkt den Wunsch, die Breite des Rahmens der Lupe zu ändern.
    func pageCanvas(_ view: PageCanvasView, didResizeLensToWidth width: CGFloat) {
        lensWidths.append(width)
    }

    /// Merkt einen gemeldeten neuen Strich.
    func pageCanvas(_ view: PageCanvasView, didAddStrokeWith bounds: CGRect) {
        addedStrokes.append(bounds)
    }

    /// Zählt gemeldete Änderungen der Zeichnung.
    func pageCanvasDrawingDidChange(_ view: PageCanvasView) {
        drawingChanges += 1
    }

    /// Merkt die gemeldete Geste am Apple Pencil.
    func pageCanvas(_ view: PageCanvasView, didReceive gesture: PencilGestureKind) {
        gestures.append(gesture)
    }

    /// Merkt die gemeldeten Elemente der Seite.
    func pageCanvas(_ view: PageCanvasView, didChange elements: [PageElement]) {
        self.elements = elements
        elementChanges += 1
    }

    /// Merkt das gemeldete gewählte Element.
    func pageCanvas(_ view: PageCanvasView, didSelect element: PageElement?) {
        selection = element
    }

    /// Zählt gemeldete Tipps auf die Seite.
    func pageCanvasDidTap(_ view: PageCanvasView) {
        taps += 1
    }

    /// Gemeldete lange Drücke: Stelle auf der Seite und in der Fläche.
    var longPresses: [(page: CGPoint, anchor: CGPoint)] = []
    /// Gemeldete Tipps auf Auftragszeichen.
    var assignmentTaps: [UUID] = []

    /// Merkt einen gemeldeten langen Druck.
    func pageCanvas(_ view: PageCanvasView, didLongPressAt pagePoint: CGPoint, anchor: CGPoint) {
        longPresses.append((pagePoint, anchor))
    }

    /// Gemeldete lange Drücke auf Notizzettel.
    var slipPresses: [CGPoint] = []

    /// Merkt einen gemeldeten langen Druck auf einen Notizzettel.
    func pageCanvas(_ view: PageCanvasView, didLongPressSlipAt anchor: CGPoint) {
        slipPresses.append(anchor)
    }

    /// Merkt den gemeldeten Tipp auf ein Auftragszeichen.
    func pageCanvas(_ view: PageCanvasView, didTapAssignment id: UUID) {
        assignmentTaps.append(id)
    }
}

/// Zeichnet die Ereignisse der Elemente einer Seite auf.
final class ElementsRecorder: PageElementsViewDelegate {
    /// Anzahl gemeldeter Änderungen.
    var changes = 0
    /// Anzahl gemeldeter Auswahlwechsel.
    var selections = 0

    /// Zählt gemeldete Änderungen der Elemente.
    func elementsViewDidChange(_ view: PageElementsView) {
        changes += 1
    }

    /// Zählt gemeldete Änderungen der Auswahl.
    func elementsViewDidChangeSelection(_ view: PageElementsView) {
        selections += 1
    }
}

@Suite("Stiftleiste und Tinten")
struct InkMappingTests {
    @Test("Jede Stiftart hat Tinte, Namen, vorhandenes Symbol und zulässige Breite")
    func kinds() {
        #expect(Set(PenKind.allCases.map { InkMapping.inkType(for: $0).rawValue }).count == PenKind.allCases.count)
        #expect(Set(PenKind.allCases.map(\.displayName)).count == PenKind.allCases.count)
        for kind in PenKind.allCases {
            #expect(UIImage(systemName: kind.systemImage) != nil, "Symbol fehlt: \(kind.systemImage)")
            let range = InkMapping.inkType(for: kind).validWidthRange
            #expect(InkMapping.width(for: PenPreset(kind: kind, width: 0)) == range.lowerBound)
            #expect(InkMapping.width(for: PenPreset(kind: kind, width: 1)) == range.upperBound)
            let tool = InkMapping.inkingTool(for: PenPreset(kind: kind))
            #expect(tool.inkType == InkMapping.inkType(for: kind))
        }
        for name in PaperStyle.allCases.map(\.systemImage) + ["lasso", "eraser", "ruler", "square.on.circle", "hand.draw",
            "circle.hexagongrid", "textformat", "character.textbox", "plus.rectangle.on.rectangle", "doc.richtext",
            "textformat.size.smaller", "textformat.size.larger", "lineweight", "line.3.horizontal", "folder.badge.gearshape",
            "trash.slash", "book.closed", "doc.badge.plus", "externaldrive.badge.exclamationmark", "internaldrive",
            "pencil.and.scribble", "folder.badge.plus", "arrow.up.forward.square", "plus.square.on.square"] {
            #expect(UIImage(systemName: name) != nil, "Symbol fehlt: \(name)")
        }
        #expect(Set(EraserMode.allCases.map(\.displayName)).count == 2)
        #expect(Set(PencilGestureAction.allCases.map(\.displayName)).count == 5)
    }

    @Test("Farben und Radiererbreite")
    func colorsAndEraser() {
        #expect(InkMapping.hex(for: InkMapping.color(hex: "#3A6FE8")) == "#3A6FE8")
        #expect(InkMapping.hex(for: InkMapping.color(hex: "unsinn")) == "#000000")
        #expect(InkMapping.hex(for: UIColor(red: 2, green: -1, blue: 0.5, alpha: 1)) == "#FF0080")
        #expect(InkMapping.eraserWidth(0) == InkMapping.minimumEraserWidth)
        #expect(InkMapping.eraserWidth(5) == InkMapping.maximumEraserWidth)
    }

    @Test("Werkzeug zum Zustand der Stiftleiste")
    func tools() {
        var state = ToolboxState.standard()
        #expect(InkMapping.tool(for: state) is PKInkingTool)
        state.select(.elements)
        #expect(InkMapping.tool(for: state) is PKInkingTool)
        state.select(.lasso)
        #expect(InkMapping.tool(for: state) is PKInkingTool, "die Auswahllinie zeichnet Schreibwerk selbst")
        state.select(.eraser)
        #expect((InkMapping.tool(for: state) as? PKEraserTool)?.eraserType == .vector)
        state.eraserMode = .pixel
        #expect((InkMapping.tool(for: state) as? PKEraserTool)?.eraserType == .fixedWidthBitmap)
    }

    @Test("Stiftleiste wird je Gerät gespeichert")
    func toolboxStore() {
        let defaults = Support.defaults()
        let store = ToolboxStore(defaults: defaults)
        #expect(store.state == ToolboxState.decode(nil).self || store.state.pens.count == 4)
        store.update { $0.select(.pen) }
        #expect(defaults.data(forKey: ToolboxStore.key) == nil)
        store.update { $0.addPen(kind: .crayon) }
        store.update { $0.isShapeAssistOn = false }
        let again = ToolboxStore(defaults: defaults)
        #expect(again.state == store.state)
        #expect(again.state.pens.count == 5)
        #expect(!again.state.isShapeAssistOn)
    }
}

@Suite("Zeichenfläche")
struct PageCanvasViewTests {
    /// Zeichenfläche in einem Fenster mit Aufzeichnung ihrer Ereignisse.
    private func makeCanvas() -> (view: PageCanvasView, recorder: CanvasRecorder, window: UIWindow) {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        let recorder = CanvasRecorder()
        view.delegate = recorder
        let window = Support.host(view)
        return (view, recorder, window)
    }

    @Test("Seite laden: Größe, Papier, Einpassen in die Breite")
    func load() {
        let (view, _, window) = makeCanvas()
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .squared, background: nil, drawing: EditorFixture.sketch)
        #expect(view.pageSize == PaperFormat.a4Portrait.size)
        #expect(view.underlay.paperStyle == .squared)
        #expect(view.canvas.drawing.strokes.count == 1)
        #expect(abs(view.canvas.zoomScale - (800 - 2 * PageCanvasView.margin) / 595) < 0.01)
        #expect(abs(view.canvas.contentSize.width - 760) < 1)
        #expect(view.underlay.bounds.size == PaperFormat.a4Portrait.size)
        #expect(view.elementsView.bounds.size == PaperFormat.a4Portrait.size)
        view.underlay.setNeedsDisplay()
        view.underlay.layer.displayIfNeeded()

        view.load(pageSize: CGSize(width: 300, height: 200), paperStyle: .lined, background: Support.picture().image, drawing: PKDrawing())
        #expect(view.underlay.paperStyle == .blank)
        #expect(view.underlay.backgroundImage != nil)
        view.underlay.layer.displayIfNeeded()
        view.updatePaper(pageSize: CGSize(width: 300, height: 200), paperStyle: .dotted)
        #expect(view.underlay.paperStyle == .blank)

        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        view.updatePaper(pageSize: PaperFormat.a5Portrait.size, paperStyle: .dotted)
        #expect(view.underlay.paperStyle == .dotted)
        #expect(view.pageSize == PaperFormat.a5Portrait.size)
        view.canvas.zoomScale = 2
        view.scrollViewDidZoom(view.canvas)
        view.scrollViewDidEndZooming(view.canvas, with: nil, atScale: 2)
        #expect(abs(view.canvas.contentSize.width - 840) < 1)
        #expect(view.visibleCenter.x >= 0)
        #expect(PageCanvasView(coder: NSCoder()) == nil)
        window.isHidden = true
    }

    @Test("SW-31: Die Leisten zählen als Rand der Anzeige – das Blatt liegt nach dem Einpassen unter der Stiftleiste und lässt sich ganz hervorschieben")
    func barsAreEdges() {
        let (view, _, window) = makeCanvas()
        view.topCover = 64
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        let canvas = view.canvas
        // Nach dem Öffnen und nach „Einpassen“: oberer Rand des Blatts sichtbar unter der Leiste.
        for _ in 0..<2 {
            let sheetTop = -canvas.contentOffset.y
            #expect(sheetTop >= 64 + PageCanvasView.margin - 0.5, "oberer Rand unter der Leiste")
            #expect(abs(canvas.contentOffset.y + canvas.adjustedContentInset.top) < 0.5, "das ist eine Ruhelage: nichts federt zurück")
            view.fitToWidth()
        }
        // Am unteren Anschlag liegt der untere Rand des Blatts über der Leiste am unteren Rand.
        let lowest = canvas.contentSize.height + canvas.adjustedContentInset.bottom - canvas.bounds.height
        #expect(canvas.contentSize.height - lowest <= canvas.bounds.height - PageCanvasView.bottomSpace + 0.5)

        // Gezoomt und verschoben: Eine höhere Leiste (Trefferleiste) lässt Zoom und Ausschnitt stehen.
        canvas.zoomScale *= 1.5
        canvas.contentOffset.y = 300
        let zoom = canvas.zoomScale
        view.topCover = 120
        #expect(canvas.zoomScale == zoom)
        #expect(canvas.contentOffset.y == 300)
        #expect(canvas.adjustedContentInset.top >= 120 + PageCanvasView.margin - 0.5)
        // Am oberen Anschlag bleibt das Blatt am Anschlag, wenn die Leiste niedriger wird.
        canvas.contentOffset.y = -canvas.adjustedContentInset.top
        view.topCover = 64
        #expect(abs(canvas.contentOffset.y + canvas.adjustedContentInset.top) < 0.5)
        #expect(-canvas.contentOffset.y >= 64 + PageCanvasView.margin - 0.5)
        view.topCover = 64.2
        #expect(view.topCover == 64.2, "kleinste Schwankungen ändern nichts an der Lage")

        // Ein kleines Blatt steht mittig im freien Bereich zwischen den Leisten.
        view.topCover = 64
        view.load(pageSize: CGSize(width: 760, height: 200), paperStyle: .blank, background: nil, drawing: PKDrawing())
        let free = canvas.bounds.height - view.safeAreaInsets.top - view.safeAreaInsets.bottom - 64
        #expect(abs(canvas.adjustedContentInset.top - view.safeAreaInsets.top - 64 - (free - canvas.contentSize.height) / 2) < 1)
        window.isHidden = true
    }

    @Test("Werkzeug, Eingabeart, Lineal und Bearbeiten von Elementen folgen der Stiftleiste")
    func applyTools() {
        let (view, _, window) = makeCanvas()
        var state = ToolboxState.standard()
        view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(view.canvas.tool is PKInkingTool)
        #expect(view.canvas.drawingPolicy == .anyInput)
        #expect(view.canvas.drawingGestureRecognizer.isEnabled)
        #expect(!view.elementsView.isEditingEnabled)
        #expect(view.isShapeAssistOn)
        view.apply(state, isRulerOn: true, isReadOnly: false)
        #expect(view.canvas.isRulerActive)
        state.isFingerDrawingOn = false
        state.isShapeAssistOn = false
        state.select(.eraser)
        view.apply(state, isRulerOn: true, isReadOnly: false)
        #expect(view.canvas.tool is PKEraserTool)
        #expect(view.canvas.drawingPolicy == .pencilOnly)
        #expect(!view.canvas.isRulerActive)
        #expect(!view.isShapeAssistOn)
        state.select(.lasso)
        view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(view.canvas.tool is PKInkingTool && !view.canvas.drawingGestureRecognizer.isEnabled && view.selection.isLassoOn)
        state.select(.elements)
        view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(!view.canvas.drawingGestureRecognizer.isEnabled)
        #expect(view.elementsView.isEditingEnabled)
        state.select(.pen)
        view.apply(state, isRulerOn: false, isReadOnly: true)
        #expect(!view.canvas.drawingGestureRecognizer.isEnabled)
        #expect(view.elementsView.isEditingEnabled)
        view.apply(state, isRulerOn: false, isReadOnly: true)
        window.isHidden = true
    }

    @Test("Formenerkennung ersetzt den gehaltenen Strich; Rückgängig bringt ihn zurück")
    func shapeAssist() async throws {
        let (view, recorder, window) = makeCanvas()
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing())
        view.apply(ToolboxState.standard(), isRulerOn: false, isReadOnly: false)
        let circle = Support.stroke(Support.circlePoints(center: CGPoint(x: 200, y: 200), radius: 80))
        let handDrawn = PKDrawing(strokes: [circle])

        view.track(.began, at: CGPoint(x: 280, y: 200), time: 0)
        view.track(.moved, at: CGPoint(x: 120, y: 200), time: 0.2)
        view.track(.ended, at: CGPoint(x: 280, y: 200), time: 1.0)
        #expect(view.touch.endedWithHold)
        view.canvas.drawing = handDrawn
        if view.touch.endedWithHold {
            view.canvasViewDrawingDidChange(view.canvas)
        }
        #expect(!view.touch.endedWithHold)
        try await Task.sleep(for: .milliseconds(200))
        let replaced = view.canvas.drawing
        #expect(replaced.strokes.count == 1)
        #expect(replaced.strokes[0].path.count != circle.path.count)
        #expect(recorder.drawingChanges >= 2)
        #expect(view.canUndo)
        view.undo()
        #expect(view.canvas.drawing.strokes[0].path.count == circle.path.count)
        #expect(view.canRedo)
        view.redo()
        #expect(view.canvas.drawing.strokes[0].path.count == replaced.strokes[0].path.count)

        let scribble = Support.stroke([CGPoint(x: 0, y: 0), CGPoint(x: 40, y: 60), CGPoint(x: 80, y: 0), CGPoint(x: 120, y: 60), CGPoint(x: 160, y: 0)])
        view.setDrawing(PKDrawing(strokes: [scribble]), undoingTo: replaced)
        #expect(!view.replaceLastStrokeWithShape())
        view.setDrawing(PKDrawing(), undoingTo: replaced)
        #expect(!view.replaceLastStrokeWithShape())

        view.track(.began, at: .zero, time: 5)
        view.track(.ended, at: .zero, time: 5.1)
        #expect(!view.touch.endedWithHold)
        #expect(view.gestureRecognizer(UITapGestureRecognizer(), shouldRecognizeSimultaneouslyWith: UITapGestureRecognizer()))
        window.isHidden = true
    }

    @Test("Die Zurück-Geste über dem Inhalt ruht, solange die Zeichenfläche zu sehen ist")
    func contentPopGesture() {
        let navigation = UINavigationController(rootViewController: UIViewController())
        let window = Support.window(size: CGSize(width: 800, height: 1000))
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        let gesture = navigation.interactiveContentPopGestureRecognizer
        navigation.view.layoutIfNeeded()
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        navigation.topViewController?.view.addSubview(view)
        view.setContentPopGesture(enabled: false)
        if let gesture {
            #expect(!gesture.isEnabled)
        }
        view.setContentPopGesture(enabled: true)
        view.didMoveToWindow()
        view.removeFromSuperview()
        if let gesture {
            #expect(gesture.isEnabled)
        }
        window.isHidden = true
    }

    @Test("Saubere Striche übernehmen Tinte und Stärke der Vorlage")
    func shapeStrokes() {
        let template = Support.stroke([CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0)], ink: .marker)
        let strokes = ShapeAssist.strokes(for: .arrow(from: .zero, to: CGPoint(x: 100, y: 0)), like: template)
        #expect(strokes.count == 2)
        #expect(strokes.allSatisfy { $0.ink.inkType == .marker })
        #expect(ShapeAssist.points(of: template).count > 10)
        let line = PKDrawing(strokes: [Support.stroke((0...20).map { CGPoint(x: 10 + CGFloat($0) * 10, y: 50) })])
        #expect(ShapeAssist.replacingLastStroke(in: line)?.strokes.count == 1)
        #expect(ShapeAssist.replacingLastStroke(in: PKDrawing()) == nil)
    }

    @Test("Ein eingefügtes Textfeld bekommt nach kurzer Pause die Tastatur")
    func insertedTextGetsKeyboard() async throws {
        let (view, recorder, window) = makeCanvas()
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing())
        var state = ToolboxState.standard()
        state.select(.elements)
        view.apply(state, isRulerOn: false, isReadOnly: false)
        view.insertText()
        let id = try #require(recorder.elements.first?.id)
        try await Task.sleep(for: .milliseconds(1300))
        let textView = try #require(view.elementsView.itemView(for: id)?.textView)
        #expect(textView.isEditable)
        #expect(textView.isFirstResponder)
        #expect(textView.window != nil)
        window.isHidden = true
    }

    @Test("Ein gewähltes Textfeld bleibt sichtbar, wenn die Fläche niedriger wird")
    func selectedElementStaysVisible() throws {
        let (view, _, window) = makeCanvas()
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing())
        view.layoutIfNeeded()
        let zoom = view.canvas.zoomScale
        view.canvas.contentOffset.y = 300
        view.showElements([.text(frame: PageFrame(x: 100, y: 700, width: 200, height: 60), text: "Unten")], images: [:])
        var state = ToolboxState.standard()
        state.select(.elements)
        view.apply(state, isRulerOn: false, isReadOnly: false)
        let id = try #require(view.elementsView.elements.first?.id)
        view.elementsView.select(id)
        view.frame.size.height = 400
        view.layoutIfNeeded()
        #expect(view.canvas.zoomScale == zoom)
        let bottom = 760 * zoom - view.canvas.contentOffset.y
        #expect(bottom <= 400 - view.safeAreaInsets.bottom - PageCanvasView.elementBarSpace + 1)
        let offset = view.canvas.contentOffset.y
        view.revealSelectedElement(animated: false)
        #expect(view.canvas.contentOffset.y == offset)

        view.elementsView.select(nil)
        view.revealSelectedElement(animated: false)
        #expect(view.canvas.contentOffset.y == offset)
        view.canvas.contentOffset.y = 5000
        view.elementsView.select(id)
        #expect(700 * zoom - view.canvas.contentOffset.y >= view.safeAreaInsets.top)
        window.isHidden = true
    }

    @Test("Bild und PDF aus Dateien einfügen; unlesbare Dateien melden einen Fehler")
    func insertion() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        let toolbox = ToolboxStore(defaults: fixture.defaults)
        let proxy = CanvasProxy()
        let (view, recorder, window) = makeCanvas()
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing())
        proxy.view = view
        let insertion = EditorInsertion(model: fixture.model, toolbox: toolbox, proxy: proxy)
        let folder = Support.emptyDirectory()
        proxy.commitTyping()
        #expect(recorder.elements.isEmpty, "ohne laufende Eingabe meldet die Fläche nichts")

        let picture = folder.appendingPathComponent("bild.png")
        try Support.picture().data.write(to: picture)
        #expect(EditorInsertion.read(picture) != nil)
        await insertion.importFile(picture, as: .image)
        #expect(recorder.elements.count == 1)
        #expect(recorder.elements.first?.kind == .image)
        #expect(toolbox.state.activeTool == .elements)

        #expect(await insertion.insertImage(Data("kein Bild".utf8)) == false)
        #expect(recorder.elements.count == 1)
        // Ein Eintrag der Bildauswahl, der sich nicht laden lässt, fügt nichts ein.
        fixture.model.errorMessage = nil
        #expect(await insertion.insertPhoto(PhotosPickerItem(itemIdentifier: "gibt-es-nicht")) == false)
        #expect(recorder.elements.count == 1)
        #expect(fixture.model.errorMessage == PickedImage.photoFailureText, "das Scheitern wird gemeldet (SW-78)")
        // Dateiauswahl: Abbrechen meldet nichts, ein Fehler der Auswahl schon; eine gewählte Datei wird eingefügt.
        fixture.model.errorMessage = nil
        await insertion.filePicked(.failure(CocoaError(.userCancelled)), as: .image)
        #expect(fixture.model.errorMessage == nil)
        await insertion.filePicked(.failure(CocoaError(.fileReadNoPermission)), as: .image)
        #expect(fixture.model.errorMessage == PickedImage.fileFailureText(CocoaError(.fileReadNoPermission)))
        fixture.model.errorMessage = nil
        await insertion.filePicked(.success(picture), as: .image)
        #expect(recorder.elements.count == 2 && fixture.model.errorMessage == nil)

        let pdf = folder.appendingPathComponent("blatt.pdf")
        try Support.pdf(sizes: [CGSize(width: 300, height: 400), CGSize(width: 400, height: 300)]).write(to: pdf)
        let before = fixture.model.pageCount
        await insertion.importFile(pdf, as: .pdf)
        #expect(fixture.model.pageCount == before + 2)

        fixture.model.errorMessage = nil
        let missing = folder.appendingPathComponent("fehlt.pdf")
        #expect(EditorInsertion.read(missing) == nil)
        await insertion.importFile(missing, as: .pdf)
        #expect(fixture.model.errorMessage == ErrorText.message(for: StorageError.unreadable("fehlt.pdf")))
        window.isHidden = true
    }

    @Test("Abgebrochene Berührungen beenden die Verfolgung des Stifts")
    func cancelledTouches() {
        let observer = TouchObserver(target: nil, action: nil)
        var phases: [TouchObserver.Phase] = []
        observer.handler = { phase, _, _ in phases.append(phase) }
        observer.touchesCancelled([], with: UIEvent())
        #expect(phases.isEmpty)
    }

    @Test("Ein zweites Textfeld und ein Bild liegen nicht deckungsgleich auf dem ersten")
    func insertStaggered() {
        let (view, recorder, window) = makeCanvas()
        defer { window.isHidden = true }
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing())
        view.insertText()
        view.elementsView.updateSelected { $0.text = "eins" }
        view.elementsView.commitTyping()
        view.insertText()
        view.elementsView.updateSelected { $0.text = "zwei" }
        view.elementsView.commitTyping()
        #expect(recorder.elements.count == 2)
        let first = recorder.elements.first?.frame ?? PageFrame(x: 0, y: 0, width: 0, height: 0)
        let second = recorder.elements.last?.frame ?? first
        #expect(abs(second.x - first.x - 28) < 0.5)
        #expect(abs(second.y - first.y - 28) < 0.5)
        let size = PageElementsView.newTextSize
        view.insertImage(Support.picture(size: size).image, attachment: "gleich.jpg")
        let third = recorder.elements.last?.frame ?? first
        #expect(recorder.elements.count == 3)
        #expect(abs(third.x - first.x - 56) < 0.5)
    }

    @Test("Textfeld und Bild über die Zeichenfläche einfügen")
    func insertElements() {
        let (view, recorder, window) = makeCanvas()
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing())
        view.insertText()
        #expect(recorder.elements.count == 1)
        #expect(recorder.elements.first?.kind == .text)
        #expect(recorder.selection?.id == recorder.elements.first?.id)
        view.elementsView.updateSelected { $0.text = "Bleibt" }
        view.insertImage(Support.picture(size: CGSize(width: 1000, height: 500)).image, attachment: "bild.jpg")
        #expect(recorder.elements.count == 2)
        #expect(recorder.elements.last?.frame.width == Double(PageElementsView.newImageSide))
        #expect(recorder.elements.last?.frame.height == Double(PageElementsView.newImageSide) / 2)
        view.insertImage(Support.picture().image, attachment: "klein.jpg")
        #expect(recorder.elements.count == 3)
        #expect(recorder.elements.last?.frame.width == 40)
        view.insertText()
        view.insertImage(Support.picture().image, attachment: "noch.jpg")
        #expect(recorder.elements.count == 4)
        #expect(recorder.elements.filter { $0.kind == .text }.count == 1)
        #expect(view.accessibilityElements?.count == 2 + view.elementsView.accessibleViews.count, "Blatt, Fläche und die Elemente")
        #expect(view.elementsView.accessibleViews.count == 4 + 2)
        view.accessibilityElements = nil
        view.showElements([], images: [:])
        #expect(view.elementsView.elements.isEmpty)
        #expect(view.accessibilityElements?.count == 2)
        window.isHidden = true
    }
}

@Suite("Textfelder und Bilder")
struct PageElementsViewTests {
    /// Ansicht der Elemente einer A4-Seite mit Aufzeichnung.
    private func makeView() -> (view: PageElementsView, recorder: ElementsRecorder, window: UIWindow) {
        let view = PageElementsView(frame: CGRect(x: 0, y: 0, width: 595, height: 842))
        let recorder = ElementsRecorder()
        view.delegate = recorder
        view.isEditingEnabled = true
        let window = Support.host(view, size: CGSize(width: 595, height: 842))
        return (view, recorder, window)
    }

    @Test("Auswählen, Eingabe beginnen, Text übernehmen, leeres Feld verschwindet")
    func textEditing() throws {
        let (view, recorder, window) = makeView()
        let element = PageElement.text(frame: PageFrame(x: 50, y: 50, width: 200, height: 40), text: "Hallo")
        view.add(element, image: nil, editing: false)
        #expect(view.elements == [element])
        #expect(view.selectedElement == element)
        #expect(recorder.changes == 1)
        view.tap(at: CGPoint(x: 400, y: 700))
        #expect(view.selectedID == nil)
        view.tap(at: CGPoint(x: 60, y: 60))
        #expect(view.selectedID == element.id)
        let item = try #require(view.itemView(for: element.id))
        let textView = try #require(item.textView)
        #expect(!textView.isEditable)
        #expect(item.isSelected)
        view.tap(at: CGPoint(x: 60, y: 60))
        #expect(textView.isEditable)

        textView.text = "Erste Zeile\nZweite Zeile\nDritte Zeile\nVierte Zeile"
        view.textViewDidChange(textView)
        #expect(view.elements[0].text == textView.text)
        #expect(view.elements[0].frame.height > 40)
        // Vor dem Wechsel in den Hintergrund: Der getippte Text wird gemeldet, die Eingabe bleibt offen.
        #expect(recorder.changes == 1, "bis hierher kennt nur die Ansicht den getippten Text")
        let reported = view.commitTyping()
        #expect(reported && recorder.changes == 2)
        #expect(textView.isEditable, "die Eingabe läuft weiter")
        if textView.isFirstResponder {
            textView.resignFirstResponder()
        } else {
            view.textViewDidEndEditing(textView)
        }
        #expect(!textView.isEditable)
        #expect(recorder.changes == 3)
        let idle = view.commitTyping()
        #expect(!idle && recorder.changes == 3, "ohne laufende Eingabe gibt es nichts zu melden")

        view.updateSelected { $0.fontSize = 30 }
        #expect(view.elements[0].fontSize == 30)
        #expect(textView.font?.pointSize == 30)
        view.updateSelected { $0.colorHex = "#E24B4A" }
        #expect(recorder.changes == 5)

        view.beginEditing(element.id)
        textView.text = "  "
        view.textViewDidChange(textView)
        let blank = view.commitTyping()
        #expect(!blank, "ein leeres Textfeld wird nicht gemeldet")
        view.textViewDidEndEditing(textView)
        #expect(view.elements.count == 1)
        #expect(!view.isEditing(element.id))
        view.select(nil)
        #expect(view.elements.isEmpty)
        #expect(view.selectedID == nil)
        let nothing = view.commitTyping()
        #expect(!nothing)
        view.updateSelected { $0.fontSize = 10 }
        view.delete(UUID())
        view.beginEditing(UUID())
        view.textViewDidChange(UITextView())
        view.textViewDidEndEditing(UITextView())
        #expect(recorder.changes == 6)

        // Seite verlassen: Eingabe und Auswahl enden, ohne dass etwas gemeldet wird – auch nicht mit dem Ende der Eingabe.
        let other = PageElement.text(frame: PageFrame(x: 40, y: 40, width: 200, height: 40), text: "bleibt auf seiner Seite")
        view.add(other, image: nil, editing: true)
        let changes = recorder.changes, selections = recorder.selections
        let typed = try #require(view.itemView(for: other.id)?.textView)
        view.leavePage()
        #expect(view.elements.isEmpty && view.selectedID == nil && view.itemView(for: other.id) == nil)
        #expect(recorder.changes == changes, "das verlassene Textfeld wird nicht noch einmal gemeldet")
        #expect(recorder.selections == selections + 1, "die Leiste des Textfelds verschwindet")
        view.textViewDidEndEditing(typed)
        #expect(recorder.changes == changes)
        view.leavePage()
        #expect(recorder.selections == selections + 1, "ohne Auswahl gibt es nichts zu melden")
        #expect(PageElementsView(coder: NSCoder()) == nil)
        window.isHidden = true
    }

    @Test("Verschieben und Größe ändern: begrenzt auf die Seite, Bilder behalten ihr Seitenverhältnis")
    func dragging() throws {
        let (view, recorder, window) = makeView()
        let image = PageElement.image(frame: PageFrame(x: 100, y: 100, width: 200, height: 100), attachment: "a.jpg")
        let text = PageElement.text(frame: PageFrame(x: 100, y: 300, width: 200, height: 40), text: "Text")
        view.show([image, text], images: ["a.jpg": Support.picture().image])
        #expect(view.itemView(for: image.id)?.imageView?.image != nil)
        view.show([image, text], images: ["a.jpg": Support.picture().image])
        #expect(view.itemView(for: image.id)?.imageView?.image != nil, "ein erneut geliefertes Bild stört die Anzeige nicht")
        view.drag(image.id, translation: CGPoint(x: 10, y: 10), state: .began, resizing: false)
        #expect(view.elements[0].frame == image.frame)

        view.select(image.id)
        view.drag(image.id, translation: .zero, state: .began, resizing: false)
        view.drag(image.id, translation: CGPoint(x: 30, y: -20), state: .changed, resizing: false)
        #expect(view.elements[0].frame == PageFrame(x: 130, y: 80, width: 200, height: 100))
        view.drag(image.id, translation: CGPoint(x: 900, y: 900), state: .ended, resizing: false)
        #expect(view.elements[0].frame == PageFrame(x: 395, y: 742, width: 200, height: 100))
        #expect(recorder.changes == 1)

        view.drag(image.id, translation: .zero, state: .began, resizing: true)
        view.drag(image.id, translation: CGPoint(x: -100, y: 500), state: .ended, resizing: true)
        #expect(view.elements[0].frame.width == 100)
        #expect(view.elements[0].frame.height == 50)

        view.select(text.id)
        view.drag(text.id, translation: .zero, state: .began, resizing: true)
        view.drag(text.id, translation: CGPoint(x: 50, y: 60), state: .ended, resizing: true)
        #expect(view.elements[1].frame == PageFrame(x: 100, y: 300, width: 250, height: 100))
        view.drag(text.id, translation: .zero, state: .began, resizing: true)
        view.drag(text.id, translation: CGPoint(x: -900, y: -900), state: .cancelled, resizing: true)
        #expect(view.elements[1].frame.width == Double(PageElementsView.minimumSide))
        view.setFrame(.zero, of: UUID())
        view.setContentScale(3)
        #expect(view.itemView(for: text.id)?.contentScaleFactor == 3)
        window.isHidden = true
    }

    @Test("Griffe, Löschknopf und Anzeigen geänderter Elemente")
    func chromeAndShow() throws {
        let (view, recorder, window) = makeView()
        let text = PageElement.text(frame: PageFrame(x: 100, y: 100, width: 200, height: 40), text: "A")
        let image = PageElement.image(frame: PageFrame(x: 100, y: 200, width: 100, height: 100), attachment: "fehlt.jpg")
        view.show([text, image], images: [:])
        let item = try #require(view.itemView(for: text.id))
        item.layoutIfNeeded()
        #expect(item.point(inside: CGPoint(x: 10, y: 10), with: nil))
        #expect(!item.point(inside: CGPoint(x: 200, y: -10), with: nil))
        view.select(text.id)
        item.layoutIfNeeded()
        #expect(!item.moveGrip.isHidden)
        #expect(item.point(inside: CGPoint(x: 200, y: -8), with: nil))
        #expect(!item.point(inside: CGPoint(x: 500, y: 500), with: nil))
        let imageItem = try #require(view.itemView(for: image.id))
        view.select(image.id)
        #expect(imageItem.moveGrip.isHidden)
        #expect(!imageItem.resizeHandle.isHidden)
        #expect(!item.isSelected)

        var moved = text
        moved.frame = PageFrame(x: 10, y: 10, width: 200, height: 40)
        moved.text = "B"
        view.show([moved], images: [:])
        #expect(view.elements == [moved])
        #expect(view.itemView(for: image.id) == nil)
        #expect(view.selectedID == nil)
        #expect(item.frame.origin == CGPoint(x: 10, y: 10))
        #expect(item.textView?.text == "B")
        view.show([moved], images: [:])

        view.select(text.id)
        item.deleteButton.sendActions(for: .touchUpInside)
        #expect(view.elements.isEmpty)
        #expect(recorder.changes == 1)
        view.isEditingEnabled = false
        view.isEditingEnabled = false
        #expect(!view.isUserInteractionEnabled)
        #expect(ElementItemView(coder: NSCoder()) == nil)
        window.isHidden = true
    }
}

@Suite("Seitenzeichner und PDF")
struct PageRendererTests {
    /// Farbe eines Pixels als Anteile von 0 bis 1.
    private func pixel(_ image: UIImage, x: Int, y: Int) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
        var bytes = [UInt8](repeating: 0, count: 4)
        guard let cgImage = image.cgImage, let context = CGContext(
            data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return (0, 0, 0)
        }
        context.draw(cgImage, in: CGRect(x: -CGFloat(x), y: CGFloat(y) - CGFloat(cgImage.height) + 1, width: CGFloat(cgImage.width), height: CGFloat(cgImage.height)))
        return (CGFloat(bytes[0]) / 255, CGFloat(bytes[1]) / 255, CGFloat(bytes[2]) / 255)
    }

    @Test("Seite mit Bild, Text und Handschrift wird gezeichnet")
    func rendersPage() {
        var page = PageMetadata(paper: PaperSettings(style: .blank, format: .a4Portrait), createdAt: Date(), modifiedAt: Date())
        page.elements = [
            .image(frame: PageFrame(x: 0, y: 0, width: 100, height: 100), attachment: "rot.png"),
            .image(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), attachment: "fehlt.png"),
            .text(frame: PageFrame(x: 100, y: 300, width: 300, height: 60), text: "Zelle"),
        ]
        let drawing = PKDrawing(strokes: [Support.stroke((0...20).map { CGPoint(x: 300 + CGFloat($0) * 10, y: 600) })])
        let input = PageRenderInput(page: page, drawing: drawing, images: ["rot.png": Support.picture().image])
        let image = PageRenderer.image(input, width: 595)
        #expect(image.size == CGSize(width: 595, height: 842))
        let red = pixel(image, x: 50, y: 50)
        #expect(red.red > 0.8 && red.green < 0.5)
        let paper = pixel(image, x: 550, y: 800)
        #expect(paper.red > 0.95 && paper.green > 0.95 && paper.blue > 0.95)
        let ink = pixel(image, x: 400, y: 600)
        #expect(ink.red < 0.6)
        #expect(PageRenderer.previewData(input) != nil)
        #expect(PageRenderer.image(input, width: PageRenderer.previewWidth).size.width == PageRenderer.previewWidth)
        let empty = PageRenderInput(page: page, drawing: nil, background: Support.picture().image)
        #expect(pixel(PageRenderer.image(empty, width: 595), x: 550, y: 800).green < 0.5)
    }

    @Test("PDF-Hilfen: Seitengrößen, Bild und Text einer Seite")
    func pdfSupport() throws {
        let data = Support.pdf(sizes: [CGSize(width: 300, height: 400), CGSize(width: 500, height: 200)])
        let file = try #require(PDFDocument(data: data))
        #expect(PDFSupport.pageSizes(of: file) == [PageSize(width: 300, height: 400), PageSize(width: 500, height: 200)])
        #expect(PDFSupport.pageSizes(of: PDFDocument()).isEmpty)
        #expect(PDFSupport.image(of: file, pageIndex: 1)?.size == CGSize(width: 500, height: 200))
        #expect(PDFSupport.image(of: file, pageIndex: 5) == nil)
        #expect(PDFSupport.text(of: file, pageIndex: 1).contains("Seite 2"))
        #expect(PDFSupport.text(of: file, pageIndex: 9).isEmpty)
    }

    @Test("SW-80: Eine sehr große PDF-Seite wird mit begrenzter Zahl der Bildpunkte gezeichnet, eine gewöhnliche in voller Auflösung")
    func hugePDFPage() throws {
        let side: CGFloat = 5000
        let file = try #require(PDFDocument(data: Support.pdf(sizes: [CGSize(width: side, height: side), CGSize(width: 300, height: 400)])))
        // Ohne Grenze wären es 5000 · 5000 · 2,5² = 156 Millionen Bildpunkte, rund 625 MB.
        let huge = try #require(PDFSupport.image(of: file, pageIndex: 0))
        // Die Zahl der Bildpunkte je Kante ist ganz; die Größe in Punkt weicht deshalb um weniger als einen Bildpunkt ab.
        #expect(abs(huge.size.width - side) < 2 && abs(huge.size.height - side) < 2, "die Seite behält ihre Größe in Punkt")
        #expect(huge.scale < PDFSupport.backgroundScale)
        #expect(huge.size.width * huge.scale * huge.size.height * huge.scale <= PDFSupport.pixelLimit + 10_000)
        #expect(try #require(huge.cgImage).width <= 3500)
        // Der Inhalt ist gezeichnet: Der Text der Seite steht dunkel auf weißem Grund.
        #expect(Self.darkest(huge, in: CGRect(x: 15, y: 15, width: 80, height: 30)) < 0.6)

        let plain = try #require(PDFSupport.image(of: file, pageIndex: 1))
        #expect(plain.scale == PDFSupport.backgroundScale)
        #expect(PDFSupport.boundedScale(2.5, for: CGSize(width: 300, height: 400)) == 2.5)
        #expect(abs(PDFSupport.boundedScale(2.5, for: CGSize(width: 4000, height: 3000)) - 1) < 0.0001)
        #expect(PDFSupport.boundedScale(2.5, for: .zero) == 2.5, "ohne Fläche gibt es nichts zu begrenzen")
    }

    @Test("Gedrehte PDF-Seite: Größe, Bild und Lage der Wörter gelten für die Seite, wie sie zu sehen ist")
    func rotatedPDF() throws {
        let file = try #require(PDFDocument(data: Support.pdf(sizes: [CGSize(width: 300, height: 400)])))
        let page = try #require(file.page(at: 0))
        for rotation in [0, 90, 180, 270] {
            page.rotation = rotation
            let size = rotation % 180 == 0 ? CGSize(width: 300, height: 400) : CGSize(width: 400, height: 300)
            #expect(PDFSupport.shownSize(of: page) == size)
            let word = try #require(PDFSupport.lines(of: page, pageSize: size).first?.words.first)
            #expect(word.text == "Seite")
            // Dunkles liegt dort, wo das Wort gemeldet wird: Bild und Lage passen zusammen.
            let image = PDFSupport.image(of: page, area: CGRect(origin: .zero, size: size), scale: 1)
            #expect(image.size == size)
            let area = word.frame.cgRect.insetBy(dx: -2, dy: -2).integral
            #expect(Self.darkest(image, in: area) < 0.5, "Drehung \(rotation): \(area)")
            let beside = CGRect(x: size.width - area.maxX, y: size.height - area.maxY, width: area.width, height: area.height)
            #expect(Self.darkest(image, in: beside) > 0.9, "Drehung \(rotation): gegenüber ist nichts")
        }
    }

    /// Dunkelster Bildpunkt eines Bereichs.
    ///
    /// - Parameters:
    ///   - image: Bild mit einem Bildpunkt je Punkt.
    ///   - area: Bereich.
    /// - Returns: Helligkeit von 0 bis 1.
    private static func darkest(_ image: UIImage, in area: CGRect) -> Double {
        guard let part = image.cgImage?.cropping(to: area) else {
            return 1
        }
        var pixels = [UInt8](repeating: 255, count: part.width * part.height)
        pixels.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress, width: part.width, height: part.height, bitsPerComponent: 8, bytesPerRow: part.width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
            )
            context?.draw(part, in: CGRect(x: 0, y: 0, width: part.width, height: part.height))
        }
        return Double(pixels.min() ?? 255) / 255
    }

    @Test("Export: Dateiname, Seiten in eigener Größe, PDF-Seite als Hintergrund")
    func exporter() throws {
        #expect(PDFExporter.fileName(for: "Mathe 7b") == "Mathe 7b.pdf")
        #expect(PDFExporter.fileName(for: "a/b:c") == "a b c.pdf")
        #expect(PDFExporter.fileName(for: " ") == "Schreibwerk.pdf")
        #expect(PDFExporter.fileName(for: String(repeating: "x", count: 200)).count == 84)
        let source = try #require(PDFDocument(data: Support.pdf(sizes: [CGSize(width: 300, height: 400)])))
        let plain = PageMetadata(paper: .standard, createdAt: Date(), modifiedAt: Date())
        var withPDF = PageRenderInput(
            page: PageMetadata(paper: .standard, size: PageSize(width: 300, height: 400), createdAt: Date(), modifiedAt: Date()),
            drawing: nil
        )
        withPDF.pdfPage = source.page(at: 0)
        let url = try PDFExporter.write([PageRenderInput(page: plain, drawing: EditorFixture.sketch), withPDF], title: "Test")
        let document = try #require(PDFDocument(url: url))
        #expect(document.pageCount == 2)
        #expect(document.page(at: 1)?.string?.contains("Seite 1") == true)
        #expect(!PDFExporter.data(for: []).isEmpty)
    }
}

@Suite("Vermittlung zwischen Fläche und Modell")
struct CanvasCoordinatorTests {
    @Test("Pencil-Gesten, Änderungen und Auswahl werden weitergegeben")
    func coordinator() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        let toolbox = ToolboxStore(defaults: fixture.defaults)
        let proxy = CanvasProxy()
        let coordinator = PageCanvas.Coordinator(model: fixture.model, toolbox: toolbox, proxy: proxy)
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        view.delegate = coordinator
        let window = Support.host(view)
        proxy.view = view
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())

        view.reportPencil(.doubleTap, isEnded: false)
        #expect(toolbox.state.activeTool != .eraser)
        view.reportPencil(.doubleTap, isEnded: true)
        #expect(toolbox.state.activeTool == .eraser)
        coordinator.pageCanvas(view, didReceive: .squeeze)
        #expect(proxy.isRingShown)
        toolbox.update { $0.doubleTapAction = .undo; $0.squeezeAction = .none }
        coordinator.pageCanvas(view, didReceive: .doubleTap)
        coordinator.pageCanvas(view, didReceive: .squeeze)
        #expect(toolbox.state.activeTool == .eraser)

        view.setDrawing(EditorFixture.sketch, undoingTo: PKDrawing())
        #expect(fixture.model.drawing.strokes.count == 1)
        try await Task.sleep(for: .milliseconds(100))
        #expect(proxy.canUndo)
        proxy.undo()
        #expect(fixture.model.drawing.strokes.isEmpty)
        #expect(proxy.canRedo)
        proxy.redo()
        #expect(fixture.model.drawing.strokes.count == 1)

        proxy.insertText()
        #expect(proxy.selectedElement?.kind == .text)
        proxy.updateSelectedElement { $0.text = "Notiz am Rand" }
        try await Task.sleep(for: .milliseconds(300))
        #expect(fixture.model.page?.elements.first?.text == "Notiz am Rand")
        let typed = proxy.selectedElement?.id
        if let typed {
            view.elementsView.beginEditing(typed)
        }
        proxy.endTyping()
        #expect(typed.map { view.elementsView.isEditing($0) } == false)
        #expect(proxy.selectedElement?.id == typed)
        proxy.insertImage(Support.picture().image, attachment: "b.jpg")
        #expect(view.elementsView.elements.count == 2)
        proxy.deleteSelectedElement()
        #expect(view.elementsView.elements.count == 1)
        #expect(proxy.selectedElement == nil)
        proxy.deleteSelectedElement()
        try await Task.sleep(for: .milliseconds(300))
        #expect(fixture.model.page?.elements.count == 1)

        let detached = CanvasProxy()
        detached.refresh()
        detached.undo()
        detached.redo()
        detached.insertText()
        detached.endTyping()
        #expect(!detached.canUndo && !detached.canRedo)
        window.isHidden = true
    }
}

@Suite("Texterkennung")
struct TextRecognitionTests {
    @Test("Gedruckter Text in einem Bild wird erkannt")
    func recognizesPrintedText() async throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1400, height: 320), format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1400, height: 320))
            ("Zellkern 2026" as NSString).draw(at: CGPoint(x: 60, y: 90), withAttributes: [
                .font: UIFont.systemFont(ofSize: 120, weight: .medium), .foregroundColor: UIColor.black,
            ])
        }
        let picture = try #require(image.cgImage)
        let text = try #require(await TextRecognizer.recognize(picture))
        #expect(text.localizedCaseInsensitiveContains("Zellkern"))
        #expect(text.contains("2026"))
    }

    @Test("Text einer Seite: PDF-Text und Handschrift; leere Seiten ergeben leeren Text")
    func pageText() async throws {
        let plain = PageMetadata(paper: .standard, createdAt: Date(), modifiedAt: Date())
        #expect(await SearchIndexer.text(of: plain, drawing: nil, pdf: nil) == "")
        #expect(await SearchIndexer.text(of: plain, drawing: PKDrawing().dataRepresentation(), pdf: nil) == "")
        #expect(await SearchIndexer.text(of: plain, drawing: Data("kaputt".utf8), pdf: nil) == nil, "nicht lesbar ist nicht leer (SW-78)")
        var withPDF = plain
        withPDF.background = PageBackground(attachment: "a.pdf", pageIndex: 1)
        let pdf = Support.pdf(sizes: [CGSize(width: 300, height: 400), CGSize(width: 300, height: 400)])
        let text = try #require(await SearchIndexer.text(of: withPDF, drawing: EditorFixture.sketch.dataRepresentation(), pdf: PDFDocument(data: pdf)))
        #expect(text.contains("Seite 2"))
        #expect(await SearchIndexer.text(of: plain, drawing: nil, pdf: PDFDocument(data: pdf)) == "")
    }

    @Test("Erkannte Zeilen der Handschrift: Rahmen der Wörter in Seitenkoordinaten")
    func handwritingLines() {
        let recognized = [
            TextRecognizer.Line(text: "Die Zelle", words: [
                TextRecognizer.Word(text: "Die", box: CGRect(x: 0.1, y: 0.2, width: 0.1, height: 0.05)),
                TextRecognizer.Word(text: "Zelle", box: CGRect(x: 0.25, y: 0.2, width: 0.2, height: 0.05)),
            ]),
            TextRecognizer.Line(text: "ohne Lage", words: []),
        ]
        let lines = SearchIndexer.handwritingLines(recognized, pageSize: PageSize(width: 600, height: 800))
        #expect(lines.count == 2)
        #expect(lines.allSatisfy { $0.source == .handwriting })
        #expect(lines[0].words.map(\.text) == ["Die", "Zelle"])
        #expect(lines[0].words[1].frame == PageFrame(x: 150, y: 160, width: 120, height: 40))
        #expect(lines[1].words.isEmpty)
        #expect(SearchIndexer.handwritingLines([], pageSize: PageSize(width: 600, height: 800)).isEmpty)
    }

    @Test("Seiten mit PDF-Text werden für die Suche erschlossen")
    func indexesImportedPDF() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        await fixture.model.importPDF(Support.pdf(sizes: [CGSize(width: 300, height: 400)]))
        let note = try fixture.store.loadNote(fixture.note.id)
        #expect(try fixture.store.pagesNeedingRecognition(of: note).count == 2)
        #expect(await SearchIndexer.indexMissingPages(of: note, service: fixture.model.service) == 2)
        let texts = try fixture.store.searchTexts(of: note)
        #expect(texts.count == 2)
        #expect(texts.last?.text.contains("Seite 1") == true)
        #expect(NoteSearch.hit(for: NoteSearch.terms("seite"), in: note, pages: texts)?.pageNumber == 2)
    }
}
