//
//  InkSelectionViewTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.4)
//
//  Zweck: Prüft die eigene Auswahl von Handschrift (SW-39) und das
//  Einfügen eines Symbols an der getippten Stelle (SW-38): Auswahllinie
//  und Tipp, Rahmen mit Griffen, Verschieben und Größe ändern samt
//  Strichstärke, Duplizieren, Löschen, Kopieren, Ausschneiden, Einfügen,
//  je ein Schritt für „Rückgängig“ – auf dem Blatt, auf dem Whiteboard
//  über Kachelgrenzen und in der Mindmap.
//
//  Abhängigkeiten: Testing, PencilKit, UIKit, SchreibwerkKern,
//  Schreibwerk, TestSupport, AssignmentSupport, BoardSupport, MindStage.
//

import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

/// Ein Blatt im Fenster mit drei Strichen und dem Lasso als Werkzeug.
@MainActor
struct SelectionStage {
    /// Zeichenfläche.
    let view: PageCanvasView
    /// Fenster; es muss für die Dauer des Tests gehalten werden.
    let window: UIWindow
    /// Eigene Zwischenablage des Tests.
    let pasteboard = UIPasteboard.withUniqueName()

    /// Baut das Blatt auf.
    ///
    /// - Parameter tool: Werkzeug der Stiftleiste.
    init(tool: ActiveTool = .lasso) {
        view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        window = Support.host(view)
        let strokes = [100, 300, 700].map { Self.line(CGFloat($0)) }
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing(strokes: strokes))
        var state = ToolboxState.standard()
        state.isFingerDrawingOn = true
        state.select(tool)
        view.apply(state, isRulerOn: false, isReadOnly: false)
        view.selection.pasteboard = pasteboard
    }

    /// Waagerechter Strich von x = 20 bis 220.
    ///
    /// - Parameter y: Höhe.
    /// - Returns: Strich.
    static func line(_ y: CGFloat) -> PKStroke {
        Support.stroke([CGPoint(x: 20, y: y), CGPoint(x: 120, y: y), CGPoint(x: 220, y: y)])
    }

    /// Auswahl der Fläche.
    var selection: InkSelectionController {
        view.selection
    }

    /// Striche auf dem Blatt.
    var strokes: [PKStroke] {
        view.canvas.drawing.strokes
    }

    /// Ort in der PencilKit-Fläche zu einem Ort der Seite.
    ///
    /// - Parameter point: Ort in Seitenkoordinaten.
    /// - Returns: Ort in Inhaltskoordinaten.
    func content(_ point: CGPoint) -> CGPoint {
        let zoom = view.canvas.zoomScale
        return CGPoint(x: point.x * zoom, y: point.y * zoom)
    }

    /// Zeichnet eine rechteckige Auswahllinie.
    ///
    /// - Parameter rect: Rechteck in Seitenkoordinaten.
    func lasso(_ rect: CGRect) {
        let corners = [
            CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.maxY),
        ]
        selection.trace(at: content(corners[0]), state: .began)
        for corner in corners.dropFirst() {
            selection.trace(at: content(corner), state: .changed)
        }
        selection.trace(at: content(corners[3]), state: .ended)
    }

    /// Zieht in einem Zug an der Auswahl.
    ///
    /// - Parameters:
    ///   - mode: Verschieben oder Größe ändern.
    ///   - way: Weg in Seitenkoordinaten.
    func drag(_ mode: InkSelectionFrameView.DragMode, by way: CGPoint) {
        let zoom = view.canvas.zoomScale
        let translation = CGPoint(x: way.x * zoom, y: way.y * zoom)
        selection.drag(mode, translation: .zero, state: .began)
        selection.drag(mode, translation: CGPoint(x: translation.x / 2, y: translation.y / 2), state: .changed)
        selection.drag(mode, translation: translation, state: .ended)
    }

    /// Lässt die Hauptschleife kurz laufen, damit der nächste Schritt eine eigene Gruppe der Rückgängig-Folge wird.
    func settle() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }
}

@Suite("Auswahl von Handschrift: Ansichten, Blatt, Fläche")
@MainActor
struct InkSelectionViewTests {
    /// Vorlage aus den Ressourcen.
    ///
    /// - Parameter id: Kennung.
    /// - Returns: Vorlage.
    private func template(_ id: String) throws -> SketchTemplate {
        try #require(SketchResources.catalog.template(id))
    }

    /// Vergleicht zwei Zahlen mit Spielraum.
    ///
    /// - Parameters:
    ///   - first: erste Zahl.
    ///   - second: zweite Zahl.
    ///   - tolerance: zulässiger Abstand.
    /// - Returns: `true`, wenn die Zahlen höchstens um den Spielraum auseinanderliegen.
    private func near(_ first: CGFloat, _ second: CGFloat, tolerance: CGFloat = 0.6) -> Bool {
        abs(first - second) <= tolerance
    }

    @Test("Striche: Rahmen, Abbilden samt Strichstärke, Kopie mit neuer Entstehungszeit, Bild")
    func strokeHelpers() {
        let line = SelectionStage.line(100)
        let other = SelectionStage.line(300)
        #expect(InkStrokes.bounds(of: []) == nil)
        let box = InkStrokes.bounds(of: [line, other])
        #expect(box.map { $0.minY < 100 && $0.maxY > 300 && $0.minX < 20.5 && $0.maxX > 219.5 } == true)

        let double = CGAffineTransform(scaleX: 2, y: 2)
        let scaled = InkStrokes.transformed([line], by: double)[0]
        #expect(scaled.path.first?.location == line.path.first?.location, "die Punkte bleiben unberührt")
        #expect(near(scaled.renderBounds.width, line.renderBounds.width * 2, tolerance: 1.5))
        #expect(near(scaled.renderBounds.height, line.renderBounds.height * 2, tolerance: 1.5), "die Strichstärke ändert sich im selben Verhältnis")
        #expect(BoardInk.mark(scaled) != BoardInk.mark(line) && BoardInk.mark(scaled).isSameStroke(as: BoardInk.mark(line)))

        let later = Date().addingTimeInterval(60)
        let copy = InkStrokes.copies(of: [scaled], date: later)[0]
        #expect(copy.path.creationDate == later && copy.path.count == scaled.path.count)
        #expect(copy.transform == scaled.transform && copy.ink.inkType == scaled.ink.inkType)
        #expect(!BoardInk.mark(copy).isSameStroke(as: BoardInk.mark(scaled)), "eine Kopie ist für Abgleich und Kacheln ein eigener Strich")

        let image = InkStrokes.image(of: [line], in: line.renderBounds, scale: 2)
        #expect(image.size.width > 150 && image.scale == 2)
        let huge = InkStrokes.image(of: [line], in: CGRect(x: 0, y: 0, width: 30_000, height: 100), scale: 2)
        #expect(huge.size.width * huge.scale <= InkStrokes.maximumImageSide + 1, "ein großes Bild wird gröber, nicht größer")
    }

    @Test("Zwischenablage: Zeichnung und Bild hinein, Striche heraus")
    func clipboard() {
        let pasteboard = UIPasteboard.withUniqueName()
        #expect(!InkClipboard.hasStrokes(in: pasteboard))
        #expect(InkClipboard.strokes(from: pasteboard).isEmpty)
        InkClipboard.write([SelectionStage.line(100), SelectionStage.line(300)], to: pasteboard)
        #expect(InkClipboard.hasStrokes(in: pasteboard))
        #expect(InkClipboard.strokes(from: pasteboard).count == 2)
        #expect(pasteboard.contains(pasteboardTypes: ["public.png"]), "andere Apps bekommen ein Bild")
        pasteboard.setData(Data([1, 2, 3]), forPasteboardType: InkClipboard.drawingType)
        #expect(InkClipboard.strokes(from: pasteboard).isEmpty, "Unlesbares ergibt keine Striche")
    }

    @Test("Rahmen: Griffe, Verschieben, Bedienungshilfen, Befehle der Tastatur")
    func frameView() {
        let frame = InkSelectionFrameView(frame: CGRect(x: 0, y: 0, width: 232, height: 132))
        let window = Support.host(frame, size: CGSize(width: 232, height: 132))
        defer { window.isHidden = true }
        frame.layoutIfNeeded()
        let band = InkSelectionFrameView.band
        #expect(frame.borderRect == CGRect(x: band, y: band, width: 200, height: 100))
        #expect(frame.preview.frame == frame.borderRect && frame.preview.isHidden)
        #expect(frame.mode(at: CGPoint(x: band + 2, y: band + 3)) == .resize(.topLeft))
        #expect(frame.mode(at: CGPoint(x: 232 - band, y: band)) == .resize(.topRight))
        #expect(frame.mode(at: CGPoint(x: band, y: 132 - band)) == .resize(.bottomLeft))
        #expect(frame.mode(at: CGPoint(x: 230, y: 130)) == .resize(.bottomRight))
        #expect(frame.mode(at: CGPoint(x: 116, y: 66)) == .move)
        #expect(frame.mode(at: CGPoint(x: 300, y: 66)) == nil)
        #expect(frame.point(inside: CGPoint(x: 116, y: 66), with: nil))
        #expect(!frame.point(inside: CGPoint(x: -5, y: 66), with: nil))
        // Eine kleine Auswahl (5 × 5) bleibt verschiebbar: Nur schräg neben den Ecken wird die Größe geändert.
        let small = InkSelectionFrameView(frame: CGRect(x: 0, y: 0, width: 2 * band + 5, height: 2 * band + 5))
        #expect(small.mode(at: CGPoint(x: band + 2.5, y: band + 2.5)) == .move)
        #expect(small.mode(at: CGPoint(x: band + 2, y: 4)) == .move, "im Streifen neben einer Kante wird verschoben")
        #expect(small.mode(at: CGPoint(x: 2, y: 2)) == .resize(.topLeft))
        #expect(small.mode(at: CGPoint(x: band + 9, y: band + 9)) == .resize(.bottomRight))
        #expect(small.mode(at: CGPoint(x: 3, y: band + 9)) == .resize(.bottomLeft))
        // Eine flache Auswahl (gerader Strich, 240 × 6): An den Enden wird die Größe geändert – auch genau auf der Ecke –, dazwischen verschoben.
        let flat = InkSelectionFrameView(frame: CGRect(x: 0, y: 0, width: 2 * band + 240, height: 2 * band + 6))
        #expect(flat.mode(at: CGPoint(x: band + 240, y: band + 6)) == .resize(.bottomRight))
        #expect(flat.mode(at: CGPoint(x: band + 239.6, y: band + 5.6)) == .resize(.bottomRight), "eine Rundung nach innen ändert nichts")
        #expect(flat.mode(at: CGPoint(x: band + 10, y: band + 1)) == .resize(.topLeft))
        #expect(flat.mode(at: CGPoint(x: band + 10, y: band + 3)) == .move, "die Mitte der kurzen Seite verschiebt")
        #expect(flat.mode(at: CGPoint(x: band + 120, y: band + 1)) == .move)
        #expect(flat.mode(at: CGPoint(x: band + 120, y: 3)) == .move)
        // Bei einer großen reicht der Griff auch nach innen – aber nicht weiter als seine Reichweite.
        #expect(frame.mode(at: CGPoint(x: band + 30, y: band + 30)) == .move)
        frame.isHidden = true
        #expect(!frame.point(inside: CGPoint(x: 116, y: 66), with: nil))
        frame.isHidden = false
        #expect(frame.gestureRecognizerShouldBegin(frame.panRecognizer))
        #expect(!frame.gestureRecognizerShouldBegin(UIPanGestureRecognizer()), "auf dem Rahmen wird weder gezeichnet noch verschoben")

        var drags: [(InkSelectionFrameView.DragMode, CGPoint, UIGestureRecognizer.State)] = []
        frame.onDrag = { drags.append(($0, $1, $2)) }
        frame.drag(at: CGPoint(x: 116, y: 66), translation: CGPoint(x: 9, y: 9), state: .changed)
        #expect(drags.isEmpty, "ohne Beginn kein Ziehen")
        frame.drag(at: CGPoint(x: 230, y: 130), translation: .zero, state: .began)
        frame.drag(at: CGPoint(x: 116, y: 66), translation: CGPoint(x: 5, y: 6), state: .changed)
        #expect(frame.dragMode == .resize(.bottomRight), "die Art steht beim Beginn fest")
        frame.drag(at: CGPoint(x: 116, y: 66), translation: CGPoint(x: 7, y: 8), state: .ended)
        #expect(drags.count == 3 && drags.allSatisfy { $0.0 == .resize(.bottomRight) } && drags[2].1 == CGPoint(x: 7, y: 8))
        #expect(frame.dragMode == nil)
        frame.drag(at: CGPoint(x: 900, y: 900), translation: .zero, state: .began)
        #expect(drags.last?.0 == .move, "außerhalb der Griffe wird verschoben")
        frame.drag(at: .zero, translation: .zero, state: .cancelled)
        #expect(frame.dragMode == nil)

        var steps: [Int] = []
        frame.onAdjust = { steps.append($0) }
        frame.accessibilityIncrement()
        frame.accessibilityDecrement()
        #expect(steps == [1, -1])
        #expect(frame.accessibilityIdentifier == "selection.frame" && frame.accessibilityTraits.contains(.adjustable))
        #expect(near(frame.accessibilityFrame.width, 200, tolerance: 1), "Bedienungshilfen sehen die Rahmenlinie, nicht den Greifstreifen")
        frame.accessibilityFrame = .zero
        #expect(near(frame.accessibilityFrame.width, 200, tolerance: 1))

        var actions: [InkSelectionBar.Action] = []
        frame.onAction = { actions.append($0) }
        #expect(frame.canBecomeFirstResponder)
        #expect(frame.canPerformAction(#selector(UIResponderStandardEditActions.copy(_:)), withSender: nil))
        #expect(frame.canPerformAction(#selector(UIResponderStandardEditActions.duplicate(_:)), withSender: nil))
        #expect(!frame.canPerformAction(#selector(UIResponderStandardEditActions.selectAll(_:)), withSender: nil))
        frame.copy(nil)
        frame.cut(nil)
        frame.paste(nil)
        frame.delete(nil)
        frame.duplicate(nil)
        #expect(actions == [.copy, .cut, .paste, .delete, .duplicate])

        // Zeichnen: mit Fläche Linie und Griffe, ohne Fläche nichts.
        frame.tintColor = .systemRed
        let drawn = AssignmentSupport.image(size: frame.bounds.size) { frame.draw(frame.bounds) }
        #expect(AssignmentSupport.count(in: drawn) { _, _, _, alpha in alpha > 0.5 } > 100)
        frame.frame = CGRect(x: 0, y: 0, width: 2 * band, height: 2 * band)
        let empty = AssignmentSupport.image(size: frame.bounds.size) { frame.draw(frame.bounds) }
        #expect(AssignmentSupport.count(in: empty) { _, _, _, alpha in alpha > 0.5 } == 0)
    }

    @Test("Leiste: Knöpfe je Handlung mit Beschriftung und Kennung; ein Tipp meldet die Handlung")
    func bar() {
        let bar = InkSelectionBar(frame: .zero)
        #expect(bar.isHidden && bar.buttons.isEmpty)
        var actions: [InkSelectionBar.Action] = []
        bar.onAction = { actions.append($0) }
        bar.show([.duplicate, .copy, .cut, .delete])
        #expect(!bar.isHidden && bar.buttons.count == 4)
        #expect(bar.bounds.size == InkSelectionBar.size(for: 4) && bar.bounds.width == 168)
        #expect(bar.buttons.map(\.accessibilityIdentifier) == ["selection.duplicate", "selection.copy", "selection.cut", "selection.delete"])
        #expect(bar.buttons.map(\.accessibilityLabel) == ["Duplizieren", "Kopieren", "Ausschneiden", "Löschen"])
        bar.buttons.forEach { $0.sendActions(for: .touchUpInside) }
        #expect(actions == [.duplicate, .copy, .cut, .delete])
        let before = bar.buttons
        bar.show([.duplicate, .copy, .cut, .delete])
        #expect(bar.buttons == before, "unveränderte Handlungen bauen nichts neu")
        bar.show([.paste])
        #expect(bar.buttons.count == 1 && bar.buttons[0].accessibilityLabel == "Einfügen" && bar.actions == [.paste])
        #expect(before.allSatisfy { $0.superview == nil })
        bar.show([])
        #expect(bar.isHidden)
        #expect(Set(InkSelectionBar.Action.allCases.map(\.symbolName)).count == 5)
        #expect(InkSelectionBar.Action.allCases.allSatisfy { UIImage(systemName: $0.symbolName) != nil })
        let own = UITapGestureRecognizer()
        bar.addGestureRecognizer(own)
        #expect(bar.gestureRecognizerShouldBegin(own))
        #expect(!bar.gestureRecognizerShouldBegin(UIPanGestureRecognizer()))
        let foreign = UIPanGestureRecognizer()
        UIView().addGestureRecognizer(foreign)
        #expect(!bar.gestureRecognizerShouldBegin(foreign), "auf der Leiste beginnt keine Geste der Fläche")
    }

    @Test("Auswahllinie: gezeichnet durch die Punkte, ohne Punkte verschwunden")
    func traceView() {
        let trace = LassoTraceView(frame: .zero)
        #expect(trace.shapeLayer.path == nil && !trace.isUserInteractionEnabled)
        trace.show([CGPoint(x: 0, y: 0), CGPoint(x: 50, y: 0), CGPoint(x: 50, y: 40)])
        #expect(trace.shapeLayer.path?.boundingBox == CGRect(x: 0, y: 0, width: 50, height: 40))
        trace.tintColor = .systemGreen
        #expect(trace.shapeLayer.strokeColor == UIColor.systemGreen.cgColor)
        trace.show([])
        #expect(trace.shapeLayer.path == nil)
    }

    @Test("Auswahllinie auf dem Blatt: erfasst, was überwiegend darin liegt; Rahmen und Leiste erscheinen")
    func lassoOnPage() {
        let stage = SelectionStage()
        defer { stage.window.isHidden = true }
        let selection = stage.selection
        #expect(selection.isLassoOn && !stage.view.canvas.drawingGestureRecognizer.isEnabled, "mit dem Lasso zeichnet PencilKit nicht")
        #expect(selection.lassoRecognizer.isEnabled && selection.frameView.isHidden && selection.bar.isHidden)
        #expect(selection.accessibleViews.isEmpty)

        selection.trace(at: stage.content(CGPoint(x: 0, y: 80)), state: .began)
        selection.trace(at: stage.content(CGPoint(x: 240, y: 80)), state: .changed)
        #expect(selection.trace.count == 2 && selection.traceView.shapeLayer.path != nil)
        selection.trace(at: .zero, state: .cancelled)
        #expect(selection.trace.isEmpty && selection.traceView.shapeLayer.path == nil && !selection.hasSelection)

        stage.lasso(CGRect(x: 0, y: 80, width: 240, height: 40))
        #expect(selection.selected.count == 1 && selection.hasSelection)
        #expect(selection.indices(in: stage.view.inkStrokes) == [0])
        let frame = selection.frame
        #expect(frame.map { near($0.midY, 100) && $0.minX < 21 && $0.maxX > 219 } == true)
        #expect(!selection.frameView.isHidden && selection.bar.actions == [.duplicate, .copy, .cut, .delete])
        #expect(selection.accessibleViews.count == 5)
        #expect(stage.view.accessibilityElements?.contains { ($0 as? UIView) === selection.frameView } == true)
        let zoom = stage.view.canvas.zoomScale
        #expect(near(selection.frameView.borderRect.width, (frame?.width ?? 0) * zoom, tolerance: 1))
        #expect(selection.bar.frame.maxY < selection.frameView.frame.minY || selection.bar.frame.minY > selection.frameView.frame.maxY)
        #expect(stage.view.canvas.subviews.last === selection.bar, "Rahmen und Leiste liegen über allem auf der Seite")

        // Halb umfahren reicht nicht; zwei Striche auf einmal.
        stage.lasso(CGRect(x: 150, y: 280, width: 300, height: 40))
        #expect(!selection.hasSelection && selection.frameView.isHidden && selection.bar.isHidden)
        stage.lasso(CGRect(x: 0, y: 80, width: 240, height: 250))
        #expect(selection.selected.count == 2)
        stage.lasso(CGRect(x: 300, y: 300, width: 3, height: 3))
        #expect(!selection.hasSelection, "eine Linie ohne Fläche wählt nichts")

        // Ein zweiter Finger bricht die Linie ab; ohne Lasso geschieht nichts.
        selection.trace(at: stage.content(CGPoint(x: 0, y: 80)), state: .began)
        selection.cancelTrace()
        #expect(selection.trace.isEmpty && selection.lassoRecognizer.isEnabled)
        stage.view.track(.began, at: .zero, time: 1, touchCount: 2)
        stage.view.track(.ended, at: .zero, time: 1.1, touchCount: 0)
        var state = ToolboxState.standard()
        stage.lasso(CGRect(x: 0, y: 80, width: 240, height: 40))
        stage.view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(!selection.hasSelection && !selection.isLassoOn, "ein anderes Werkzeug beendet die Auswahl")
        #expect(stage.view.canvas.drawingGestureRecognizer.isEnabled)
        selection.cancelTrace()
        state.isFingerDrawingOn = false
        state.select(.lasso)
        stage.view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(selection.lassoRecognizer.allowedTouchTypes == [NSNumber(value: UITouch.TouchType.pencil.rawValue)], "ohne „Mit dem Finger zeichnen“ wählt nur der Stift")
        stage.view.apply(state, isRulerOn: false, isReadOnly: true)
        #expect(!selection.isLassoOn, "beim Ansehen gibt es kein Lasso")
    }

    @Test("Verschieben: Vorschau beim Ziehen, ein Schritt für „Rückgängig“, das Blatt ist die Grenze")
    func moveOnPage() {
        let stage = SelectionStage()
        defer { stage.window.isHidden = true }
        let selection = stage.selection
        let view = stage.view
        stage.lasso(CGRect(x: 0, y: 280, width: 240, height: 40))
        let original = stage.strokes[1].renderBounds
        #expect(!view.canUndo)

        selection.drag(.move, translation: .zero, state: .began)
        #expect(selection.isDragging && stage.strokes.count == 2, "die gezogenen Striche sind von der Fläche genommen")
        #expect(view.inkStrokes.count == 3 && !view.isIdle)
        #expect(!selection.frameView.preview.isHidden && selection.frameView.preview.image != nil)
        #expect(selection.bar.isHidden, "beim Ziehen ist die Leiste weg")
        selection.perform(.delete)
        selection.adjust(1)
        selection.revalidate()
        #expect(view.inkStrokes.count == 3 && selection.isDragging, "während des Ziehens geschieht nichts anderes")
        selection.drag(.move, translation: stage.content(CGPoint(x: 30, y: 10)), state: .changed)
        #expect(near(selection.frame?.minX ?? 0, original.minX + 30) && !view.canUndo)
        selection.drag(.move, translation: .zero, state: .cancelled)
        #expect(!selection.isDragging && stage.strokes.count == 3 && !view.canUndo, "ein Abbruch lässt alles, wie es war")
        #expect(near(selection.frame?.minX ?? 0, original.minX) && selection.frameView.preview.isHidden)

        stage.drag(.move, by: .zero)
        #expect(!view.canUndo && stage.strokes.count == 3, "ohne Weg kein Schritt")
        stage.drag(.move, by: CGPoint(x: 50, y: 30))
        let moved = stage.strokes[1].renderBounds
        #expect(near(moved.minX, original.minX + 50) && near(moved.minY, original.minY + 30))
        #expect(near(moved.width, original.width) && stage.strokes.count == 3, "der Strich behält Platz in der Reihenfolge und Größe")
        #expect(stage.strokes[1].path.first?.location == CGPoint(x: 20, y: 300), "die Punkte bleiben, geändert ist die Abbildung")
        #expect(view.canUndo && selection.hasSelection && near(selection.frame?.minX ?? 0, moved.minX))
        stage.settle()
        view.undo()
        #expect(near(stage.strokes[1].renderBounds.minX, original.minX) && !view.canUndo)
        #expect(!selection.hasSelection, "nach „Rückgängig“ gibt es die ausgewählten Striche so nicht mehr")
        view.redo()
        #expect(near(stage.strokes[1].renderBounds.minX, original.minX + 50))

        // Über den Rand hinaus geht es nicht.
        stage.lasso(CGRect(x: 0, y: 80, width: 240, height: 40))
        stage.settle()
        stage.drag(.move, by: CGPoint(x: 5000, y: -5000))
        let page = CGRect(origin: .zero, size: view.pageSize)
        #expect(near(stage.strokes[0].renderBounds.maxX, page.maxX) && near(stage.strokes[0].renderBounds.minY, 0))
        // Ein Ziehen ohne Auswahl und eines, das mitten im Zug beginnt.
        selection.clear()
        selection.drag(.move, translation: CGPoint(x: 5, y: 5), state: .ended)
        stage.lasso(CGRect(x: 0, y: 680, width: 240, height: 40))
        selection.drag(.move, translation: CGPoint(x: 5, y: 5), state: .ended)
        #expect(!selection.isDragging, "ein Ende ohne Beginn zieht nichts")
    }

    @Test("Größe ändern: Seitenverhältnis bleibt, die Strichstärke ändert sich mit")
    func resizeOnPage() {
        let stage = SelectionStage()
        defer { stage.window.isHidden = true }
        let selection = stage.selection
        stage.lasso(CGRect(x: 0, y: 280, width: 240, height: 40))
        let original = selection.frame ?? .zero
        // Gezogen wird entlang der Diagonale; `renderBounds` schätzt PencilKit bei skalierten Strichen nur auf wenige Punkt genau.
        stage.drag(.resize(.bottomRight), by: CGPoint(x: original.width, y: original.height))
        let doubled = selection.frame ?? .zero
        #expect(near(doubled.width, original.width * 2) && near(doubled.height, original.height * 2))
        #expect(near(doubled.minX, original.minX) && near(doubled.minY, original.minY), "die gegenüberliegende Ecke steht")
        #expect(near(stage.strokes[1].renderBounds.width, doubled.width, tolerance: 3) && near(stage.strokes[1].renderBounds.midX, doubled.midX, tolerance: 1.5))
        #expect(near(stage.strokes[1].transform.a, 2, tolerance: 0.01), "die Strichstärke ändert sich im selben Verhältnis")
        #expect(stage.view.canUndo && selection.hasSelection)
        stage.settle()
        stage.drag(.resize(.topLeft), by: CGPoint(x: doubled.width / 2, y: doubled.height / 2))
        let halved = selection.frame ?? .zero
        #expect(near(halved.width, original.width, tolerance: 1.5) && near(halved.maxX, doubled.maxX) && near(halved.maxY, doubled.maxY))
        #expect(near(stage.strokes[1].transform.a, 1, tolerance: 0.01))
        stage.settle()
        stage.view.undo()
        #expect(near(stage.strokes[1].transform.a, 2, tolerance: 0.01), "jede Änderung ist ein eigener Schritt")

        // Bedienungshilfen: um die Mitte größer und kleiner.
        stage.lasso(CGRect(x: 0, y: 680, width: 240, height: 40))
        let third = selection.frame ?? .zero
        selection.frameView.accessibilityIncrement()
        #expect(near((selection.frame ?? .zero).width, third.width * 1.1) && near((selection.frame ?? .zero).midX, third.midX))
        #expect(near(stage.strokes[2].transform.a, 1.1, tolerance: 0.01))
        selection.adjust(-1)
        #expect(near((selection.frame ?? .zero).width, third.width) && near(stage.strokes[2].transform.a, 1, tolerance: 0.01))
        selection.clear()
        selection.adjust(1)
        selection.apply(CGAffineTransform(translationX: 5, y: 5))
        #expect(near(stage.strokes[2].transform.a, 1, tolerance: 0.01) && stage.strokes[2].transform.tx == 0, "ohne Auswahl ändert sich nichts")
    }

    @Test("Duplizieren, Löschen, Kopieren, Ausschneiden, Einfügen – je ein Schritt")
    func actionsOnPage() {
        let stage = SelectionStage()
        defer { stage.window.isHidden = true }
        let selection = stage.selection
        let view = stage.view
        selection.perform(.delete)
        selection.perform(.copy)
        selection.perform(.cut)
        selection.perform(.duplicate)
        #expect(stage.strokes.count == 3 && !view.canUndo && !InkClipboard.hasStrokes(in: stage.pasteboard), "ohne Auswahl geschieht nichts")

        stage.lasso(CGRect(x: 0, y: 80, width: 240, height: 40))
        let original = stage.strokes[0]
        selection.bar.buttons[0].sendActions(for: .touchUpInside)
        #expect(stage.strokes.count == 4, "Duplizieren legt eine Kopie an")
        let copy = stage.strokes[3]
        #expect(near(copy.renderBounds.minX, original.renderBounds.minX + InkSelectionController.duplicateOffset))
        #expect(near(copy.renderBounds.minY, original.renderBounds.minY + InkSelectionController.duplicateOffset))
        #expect(!BoardInk.mark(copy).isSameStroke(as: BoardInk.mark(original)))
        #expect(selection.indices(in: view.inkStrokes) == [3], "ausgewählt ist die Kopie")
        stage.settle()
        view.undo()
        #expect(stage.strokes.count == 3 && !selection.hasSelection)

        stage.lasso(CGRect(x: 0, y: 80, width: 240, height: 40))
        selection.perform(.copy)
        #expect(InkClipboard.strokes(from: stage.pasteboard).count == 1 && stage.strokes.count == 3 && selection.hasSelection)
        stage.settle()
        selection.frameView.delete(nil)
        #expect(stage.strokes.count == 2 && !selection.hasSelection && selection.frameView.isHidden && selection.bar.isHidden)
        stage.settle()
        view.undo()
        #expect(stage.strokes.count == 3, "Löschen ist ein Schritt")

        // Einfügen: Ein Tipp auf eine freie Stelle bietet es an; die Striche kommen mit der Mitte dorthin und sind ausgewählt.
        stage.settle()
        #expect(selection.tap(at: stage.content(CGPoint(x: 400, y: 500))))
        #expect(selection.pastePoint.map { near($0.x, 400) && near($0.y, 500) } == true)
        #expect(selection.bar.actions == [.paste] && !selection.bar.isHidden && selection.accessibleViews.count == 1)
        selection.bar.buttons[0].sendActions(for: .touchUpInside)
        #expect(stage.strokes.count == 4 && selection.hasSelection && selection.pastePoint == nil)
        #expect(near(stage.strokes[3].renderBounds.midX, 400) && near(stage.strokes[3].renderBounds.midY, 500))
        #expect(!BoardInk.mark(stage.strokes[3]).isSameStroke(as: BoardInk.mark(stage.strokes[0])))
        stage.settle()
        view.undo()
        #expect(stage.strokes.count == 3)

        // Ein zweiter Tipp nimmt das Angebot zurück; ohne Handschrift in der Zwischenablage gibt es keines.
        selection.tap(at: stage.content(CGPoint(x: 400, y: 500)))
        #expect(selection.pastePoint != nil)
        selection.tap(at: stage.content(CGPoint(x: 420, y: 520)))
        #expect(selection.pastePoint == nil && selection.bar.isHidden)
        stage.pasteboard.items = []
        selection.tap(at: stage.content(CGPoint(x: 400, y: 500)))
        #expect(selection.pastePoint == nil)
        selection.paste(at: CGPoint(x: 10, y: 10))
        #expect(stage.strokes.count == 3, "eine leere Zwischenablage fügt nichts ein")

        // Ausschneiden; Einfügen über die Tastatur kommt in die Mitte des Ausschnitts; Größeres wird auf das Blatt eingepasst.
        stage.lasso(CGRect(x: 0, y: 280, width: 240, height: 40))
        selection.perform(.cut)
        #expect(stage.strokes.count == 2 && InkClipboard.strokes(from: stage.pasteboard).count == 1)
        stage.settle()
        selection.frameView.paste(nil)
        #expect(stage.strokes.count == 3 && selection.hasSelection)
        let wide = Support.stroke([CGPoint(x: 0, y: 0), CGPoint(x: 2000, y: 0), CGPoint(x: 2000, y: 3000)])
        InkClipboard.write([wide], to: stage.pasteboard)
        selection.paste(at: CGPoint(x: 0, y: 0))
        let fitted = stage.strokes[3].renderBounds
        #expect(CGRect(origin: .zero, size: view.pageSize).insetBy(dx: -1, dy: -1).contains(fitted) && near(fitted.height, view.pageSize.height, tolerance: 1.5))
    }

    @Test("Tipp: wählt mit dem Lasso einen Strich, neben der Auswahl beendet er sie")
    func taps() {
        let stage = SelectionStage()
        defer { stage.window.isHidden = true }
        let selection = stage.selection
        let view = stage.view
        #expect(selection.tap(at: stage.content(CGPoint(x: 100, y: 303))))
        #expect(selection.indices(in: view.inkStrokes) == [1], "ein Tipp auf einen Strich wählt ihn")
        let inside = CGPoint(x: selection.frameView.frame.midX, y: selection.frameView.frame.midY)
        #expect(selection.covers(inside) && selection.tap(at: inside) && selection.hasSelection, "ein Tipp in den Rahmen ändert nichts")
        #expect(selection.covers(CGPoint(x: selection.bar.frame.midX, y: selection.bar.frame.midY)))
        #expect(!view.canLongPress(at: inside))
        #expect(selection.tap(at: stage.content(CGPoint(x: 400, y: 600))) && !selection.hasSelection, "ein Tipp daneben beendet die Auswahl")
        #expect(!selection.covers(inside))
        #expect(selection.tap(at: stage.content(CGPoint(x: 400, y: 600))) && !selection.hasSelection && selection.pastePoint == nil)

        // Der Tipp über die Fläche selbst: Beobachter der Berührungen.
        view.track(.began, at: stage.content(CGPoint(x: 100, y: 101)), time: 10)
        view.track(.ended, at: stage.content(CGPoint(x: 100, y: 101)), time: 10.1)
        #expect(selection.indices(in: view.inkStrokes) == [0])

        // Mit dem Stift gilt ein Tipp nicht der Auswahl – außer es gibt eine.
        view.apply(ToolboxState.standard(), isRulerOn: false, isReadOnly: false)
        #expect(!selection.tap(at: stage.content(CGPoint(x: 100, y: 303))) && !selection.hasSelection)
        selection.select([stage.strokes[2]])
        #expect(selection.hasSelection && selection.tap(at: stage.content(CGPoint(x: 400, y: 600))) && !selection.hasSelection)
        selection.select([])
        #expect(!selection.hasSelection)

        // Wer schreibt, arbeitet nicht mehr an der Auswahl; Striche von außen prüfen sie nur.
        selection.select([stage.strokes[2]])
        var drawing = view.canvas.drawing
        drawing.strokes.append(SelectionStage.line(500))
        view.adoptExternalDrawing(drawing)
        #expect(selection.hasSelection, "die ausgewählten Striche gibt es noch")
        view.canvasViewDrawingDidChange(view.canvas)
        #expect(!selection.hasSelection)
        selection.select([stage.strokes[2]])
        view.adoptExternalDrawing(PKDrawing(strokes: Array(stage.strokes.prefix(2))))
        #expect(!selection.hasSelection, "fällt ein ausgewählter Strich weg, endet die Auswahl")

        // Was Berührungen für sich beansprucht, beginnt keine Auswahllinie.
        #expect(selection.owns(selection.frameView) && selection.owns(selection.bar) && !selection.owns(view.canvas) && !selection.owns(nil))
        #expect(!view.claimsTouch(view.assignmentsView) && view.claimsTouch(view.lensFrameView) && !view.claimsTouch(view.canvas) && !view.claimsTouch(nil))
        #expect(selection.accepts(view.canvas) && !selection.accepts(view.lensFrameView) && !selection.accepts(selection.frameView))
        #expect(selection.gestureRecognizerShouldBegin(selection.lassoRecognizer))
        let loose = InkSelectionController()
        #expect(!loose.gestureRecognizerShouldBegin(loose.lassoRecognizer) && !loose.tap(at: .zero) && loose.accepts(nil))
        loose.layout()
        loose.revalidate()
        loose.perform(.delete)
        loose.paste(at: .zero)
        loose.adjust(1)
        loose.apply(.identity)
        loose.place(at: .zero)
        loose.drag(.move, translation: .zero, state: .began)
        #expect(loose.strokes(in: [.zero]).isEmpty && !loose.hasSelection)
    }

    @Test("Leiste der Auswahl: über dem Rahmen, unter den Leisten am oberen Rand darunter, immer im Ausschnitt")
    func barPlacement() {
        let stage = SelectionStage()
        defer { stage.window.isHidden = true }
        let selection = stage.selection
        stage.lasso(CGRect(x: 0, y: 680, width: 240, height: 40))
        #expect(selection.bar.frame.maxY <= selection.frameView.frame.minY, "mit Platz darüber steht die Leiste über dem Rahmen")
        stage.view.canvas.contentOffset.y = selection.frameView.frame.minY - 30
        selection.layout()
        #expect(selection.bar.frame.minY >= selection.frameView.frame.maxY, "sonst darunter")
        let visible = CGRect(origin: stage.view.canvas.contentOffset, size: stage.view.canvas.bounds.size)
        #expect(selection.bar.frame.minX >= visible.minX && selection.bar.frame.maxX <= visible.maxX)
        stage.view.canvas.zoomScale *= 2
        stage.view.scrollViewDidZoom(stage.view.canvas)
        let zoom = stage.view.canvas.zoomScale
        #expect(near(selection.frameView.borderRect.width, (selection.frame?.width ?? 0) * zoom, tolerance: 1), "der Rahmen folgt dem Zoom, die Griffe bleiben gleich groß")
    }

    @Test("Symbol an der getippten Stelle: warten, setzen, ausgewählt im Rahmen, ein Schritt für „Rückgängig“")
    func placeOnPage() throws {
        let stage = SelectionStage(tool: .pen)
        defer { stage.window.isHidden = true }
        let selection = stage.selection
        let view = stage.view
        let house = try template("haus")
        let pen = ToolboxState.standard().selectedPen
        let proxy = CanvasProxy()
        proxy.beginPlacing(house, pen: pen)
        proxy.cancelPlacing()
        #expect(!proxy.isPlacingSymbol, "ohne Fläche wartet nichts")
        proxy.view = view

        proxy.beginPlacing(house, pen: pen)
        #expect(proxy.isPlacingSymbol && selection.isPlacing)
        #expect(!view.canvas.drawingGestureRecognizer.isEnabled, "während des Wartens wird nicht gezeichnet")
        #expect(!view.canLongPress(at: stage.content(CGPoint(x: 300, y: 500))))
        proxy.cancelPlacing()
        #expect(!proxy.isPlacingSymbol && !selection.isPlacing && stage.strokes.count == 3 && !view.canUndo)
        #expect(view.canvas.drawingGestureRecognizer.isEnabled)

        // Eine zweite Wahl ersetzt die erste; der Tipp setzt die Mitte.
        proxy.beginPlacing(try template("kreis"), pen: pen)
        proxy.beginPlacing(house, pen: pen)
        #expect(proxy.isPlacingSymbol)
        view.track(.began, at: stage.content(CGPoint(x: 300, y: 500)), time: 20)
        view.track(.ended, at: stage.content(CGPoint(x: 300, y: 500)), time: 20.1)
        #expect(!proxy.isPlacingSymbol && !selection.isPlacing)
        #expect(stage.strokes.count == 3 + house.strokes.count)
        let added = try #require(InkStrokes.bounds(of: Array(stage.strokes.suffix(house.strokes.count))))
        #expect(abs(added.midX - 300) < SketchInk.symbolSide / 4 && abs(added.midY - 500) < SketchInk.symbolSide / 4)
        #expect(added.width <= SketchInk.symbolSide + 12)
        #expect(selection.hasSelection && selection.selected.count == house.strokes.count, "das Symbol erscheint ausgewählt")
        #expect(!selection.frameView.isHidden && view.canvas.drawingGestureRecognizer.isEnabled)
        #expect(proxy.canUndo)

        // Lage und Größe lassen sich sofort ändern – je ein weiterer Schritt.
        stage.settle()
        let symbolFrame = selection.frame ?? .zero
        stage.drag(.resize(.bottomRight), by: CGPoint(x: symbolFrame.width, y: symbolFrame.height))
        let grown = try #require(InkStrokes.bounds(of: Array(stage.strokes.suffix(house.strokes.count))))
        #expect(near(grown.width, added.width * 2, tolerance: 3))
        stage.settle()
        proxy.undo()
        proxy.undo()
        #expect(stage.strokes.count == 3 && !proxy.canUndo, "„Rückgängig“ nimmt das ganze Symbol in einem Schritt zurück")

        // Am Rand rückt das Symbol ganz auf das Blatt; eine Vorlage ohne Striche fügt nichts ein.
        var results: [Bool] = []
        view.beginPlacing(house, pen: pen) { results.append($0) }
        selection.place(at: CGPoint(x: -500, y: 5000))
        let corner = try #require(InkStrokes.bounds(of: Array(stage.strokes.suffix(house.strokes.count))))
        #expect(CGRect(origin: .zero, size: view.pageSize).insetBy(dx: -6, dy: -6).contains(corner))
        view.beginPlacing(SketchTemplate(id: "leer", group: .shapes, name: SketchText(de: "a", en: "b"), strokes: []), pen: pen) { results.append($0) }
        selection.place(at: CGPoint(x: 100, y: 100))
        #expect(results == [true, false] && !selection.isPlacing)

        // Eine andere Seite beendet das Warten und die Auswahl.
        view.beginPlacing(house, pen: pen) { results.append($0) }
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing())
        #expect(results == [true, false, false] && !selection.isPlacing && !selection.hasSelection)
        view.cancelPlacing()
    }

    @Test("Beim Ansehen (iPhone): Symbol setzen und im Rahmen ändern, obwohl nicht gezeichnet wird")
    func placeReadOnly() throws {
        let stage = SelectionStage(tool: .pen)
        defer { stage.window.isHidden = true }
        let view = stage.view
        view.apply(ToolboxState.standard(), isRulerOn: false, isReadOnly: true)
        view.showElements([.text(frame: PageFrame(x: 250, y: 450, width: 120, height: 60), text: "Hallo")], images: [:])
        #expect(view.elementsView.isEditingEnabled)
        var placed = false
        view.beginPlacing(try template("stern"), pen: ToolboxState.standard().selectedPen) { placed = $0 }
        #expect(!view.elementsView.isEditingEnabled, "während des Wartens wählt der Tipp kein Textfeld")
        stage.selection.tap(at: stage.content(CGPoint(x: 300, y: 480)))
        #expect(placed && stage.selection.hasSelection && view.elementsView.isEditingEnabled)
        #expect(view.canvas.subviews.last === stage.selection.bar, "der Rahmen liegt über den Textfeldern")
        let before = try #require(stage.selection.frame)
        stage.settle()
        stage.drag(.move, by: CGPoint(x: 40, y: 40))
        #expect(near(stage.selection.frame?.minX ?? 0, before.minX + 40, tolerance: 1) && view.canUndo)
        #expect(!view.canvas.drawingGestureRecognizer.isEnabled && !stage.selection.isLassoOn)
    }

    @Test("„Rückgängig“ während des Ziehens beendet das Ziehen; die Vorschau wird nicht zum Stand")
    func undoWhileDragging() {
        let stage = SelectionStage()
        defer { stage.window.isHidden = true }
        let selection = stage.selection
        let view = stage.view
        stage.lasso(CGRect(x: 0, y: 280, width: 240, height: 40))
        let original = stage.strokes[1].renderBounds
        stage.drag(.move, by: CGPoint(x: 50, y: 30))
        stage.settle()
        stage.lasso(CGRect(x: 0, y: 80, width: 240, height: 40))
        selection.drag(.move, translation: .zero, state: .began)
        selection.drag(.move, translation: stage.content(CGPoint(x: 10, y: 10)), state: .changed)
        #expect(selection.isDragging && stage.strokes.count == 2)
        view.undo()
        #expect(!selection.isDragging && !selection.hasSelection && selection.frameView.preview.isHidden)
        #expect(stage.strokes.count == 3 && near(stage.strokes[1].renderBounds.minX, original.minX), "alle Striche sind da, der erste Schritt ist zurückgenommen")
        // Der Zug läuft weiter, hat aber keine Auswahl mehr.
        selection.drag(.move, translation: stage.content(CGPoint(x: 40, y: 40)), state: .ended)
        #expect(stage.strokes.count == 3 && near(stage.strokes[0].renderBounds.minY, SelectionStage.line(100).renderBounds.minY))
        selection.interrupt()
        #expect(stage.strokes.count == 3)
    }

    @Test("Whiteboard: Auswahl über Kachelgrenzen – der Strich bleibt ganz und gehört zur Kachel seines ersten Punkts")
    func moveOnBoard() {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        var state = ToolboxState.standard()
        state.select(.lasso)
        view.apply(state, isRulerOn: false, isReadOnly: false)
        view.addTile([BoardSupport.stroke(x: 900, y: 100), BoardSupport.stroke(x: 100, y: 300, created: 1)])
        let selection = view.selection
        let home = BoardGrid.tile(containing: CGPoint(x: 900, y: 100))
        #expect(view.shownTiles == [home] && selection.isLassoOn && !view.canvas.drawingGestureRecognizer.isEnabled)

        // Auswahllinie um den ersten Strich (Flächenkoordinaten 900…980).
        let corners = [CGPoint(x: 880, y: 80), CGPoint(x: 1000, y: 80), CGPoint(x: 1000, y: 120), CGPoint(x: 880, y: 120)]
        selection.trace(at: BoardSupport.contentPoint(corners[0], in: view), state: .began)
        corners.dropFirst().forEach { selection.trace(at: BoardSupport.contentPoint($0, in: view), state: .changed) }
        selection.trace(at: BoardSupport.contentPoint(corners[3], in: view), state: .ended)
        #expect(selection.indices(in: view.inkStrokes) == [0] && view.history.undoSteps.isEmpty)
        #expect(view.accessibilityElements?.contains { ($0 as? UIView) === selection.frameView } == true)

        // Über die Kachelgrenze bei 1024 schieben.
        let zoom = view.canvas.zoomScale
        selection.drag(.move, translation: .zero, state: .began)
        #expect(view.canvas.drawing.strokes.count == 1 && view.knownStrokes.count == 2 && !view.isIdle, "Vorschau: der bekannte Stand bleibt")
        selection.drag(.move, translation: CGPoint(x: 200 * zoom, y: 0), state: .ended)
        let neighbour = BoardGrid.tile(containing: CGPoint(x: 1100, y: 100))
        #expect(neighbour != home && view.shownTiles == [home, neighbour])
        #expect(view.strokes(of: neighbour).count == 1 && view.strokes(of: home).count == 1)
        #expect(abs(view.strokes(of: neighbour)[0].renderBounds.minX - 1100) < 3, "der Strich ist ganz in der neuen Kachel")
        #expect(view.history.undoSteps.count == 1 && recorder.changedTiles.last == [home, neighbour], "ein Schritt; beide Kacheln sind geändert")
        #expect(selection.hasSelection)

        // Die Leiste der Auswahl weicht der kleinen Übersicht aus: links daneben, sonst darunter (SW-87).
        let place = { selection.bar.frame.offsetBy(dx: -view.canvas.contentOffset.x, dy: -view.canvas.contentOffset.y) }
        let bar = place()
        view.coveredCorner = CGRect(x: bar.midX, y: bar.minY - 4, width: 172, height: 112)
        #expect(!place().intersects(view.coveredCorner) && place().minY == bar.minY && place().minX < bar.minX)
        view.coveredCorner = CGRect(x: 4, y: bar.minY - 4, width: view.bounds.width - 8, height: 60)
        #expect(!place().intersects(view.coveredCorner) && place().minY >= view.coveredCorner.maxY)
        view.coveredCorner = .null
        #expect(place() == bar)

        // Größe ändern und duplizieren – je ein Schritt.
        let before = view.strokes(of: neighbour)[0].renderBounds
        selection.drag(.resize(.bottomRight), translation: .zero, state: .began)
        selection.drag(.resize(.bottomRight), translation: CGPoint(x: before.width * zoom, y: before.height * zoom), state: .ended)
        let grown = view.strokes(of: neighbour)[0].renderBounds
        #expect(abs(grown.width - before.width * 2) < 4 && abs(grown.height - before.height * 2) < 4 && view.history.undoSteps.count == 2)
        selection.perform(.duplicate)
        #expect(view.knownStrokes.count == 3 && view.history.undoSteps.count == 3 && selection.indices(in: view.inkStrokes) == [2])
        view.undo()
        #expect(view.knownStrokes.count == 2 && !selection.hasSelection)
        view.undo()
        view.undo()
        #expect(view.strokes(of: home).count == 2 && view.strokes(of: neighbour).isEmpty && !view.canUndo, "„Rückgängig“ bringt den Strich in seine Kachel zurück")

        // Abbruch beim Ziehen; Kacheln, die gehen, beenden die Auswahl.
        selection.select([view.knownStrokes[0]])
        selection.drag(.move, translation: .zero, state: .began)
        selection.drag(.move, translation: .zero, state: .failed)
        #expect(view.canvas.drawing.strokes.count == 2 && view.history.undoSteps.isEmpty)
        view.dropTiles([home])
        #expect(!selection.hasSelection && view.knownStrokes.isEmpty)
        #expect(view.inkLimits.width == BoardInk.extent && view.inkCoveredTop >= 0 && view.inkCanvas === view.canvas)
    }

    @Test("Whiteboard: Symbol an der getippten Stelle, Einfügen aus der Zwischenablage")
    func placeOnBoard() throws {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        view.apply(ToolboxState.standard(), isRulerOn: false, isReadOnly: false)
        let selection = view.selection
        selection.pasteboard = UIPasteboard.withUniqueName()
        let house = try template("haus")
        let pen = ToolboxState.standard().selectedPen
        var results: [Bool] = []
        view.beginPlacing(house, pen: pen) { results.append($0) }
        #expect(selection.isPlacing && !view.canvas.drawingGestureRecognizer.isEnabled)
        #expect(!view.canLongPress(at: BoardSupport.contentPoint(CGPoint(x: 50, y: 50), in: view)))
        view.cancelPlacing()
        #expect(results == [false] && view.canvas.drawingGestureRecognizer.isEnabled && view.history.undoSteps.isEmpty)

        view.beginPlacing(house, pen: pen) { results.append($0) }
        let spot = CGPoint(x: 240, y: -130)
        view.track(.began, at: BoardSupport.contentPoint(spot, in: view), time: 5)
        view.track(.ended, at: BoardSupport.contentPoint(spot, in: view), time: 5.1)
        #expect(results == [false, true] && recorder.taps == 1)
        #expect(view.knownStrokes.count == house.strokes.count && view.history.undoSteps.count == 1 && !recorder.changedTiles.isEmpty)
        let bounds = try #require(InkStrokes.bounds(of: BoardInk.toBoard(view.knownStrokes)))
        #expect(abs(bounds.midX - spot.x) < SketchInk.symbolSide / 4 && abs(bounds.midY - spot.y) < SketchInk.symbolSide / 4)
        #expect(selection.hasSelection && selection.selected.count == house.strokes.count)
        #expect(!view.canLongPress(at: CGPoint(x: selection.frameView.frame.midX, y: selection.frameView.frame.midY)))

        // Kopieren, an anderer Stelle einfügen.
        selection.perform(.copy)
        selection.paste(at: CGPoint(x: BoardInk.shift + 2000, y: BoardInk.shift + 2000))
        #expect(view.knownStrokes.count == 2 * house.strokes.count && view.history.undoSteps.count == 2)
        #expect(view.shownTiles.contains(BoardGrid.tile(containing: CGPoint(x: 2000, y: 2000))) || view.shownTiles.count > 1)
        view.undo()
        view.undo()
        #expect(view.knownStrokes.isEmpty && !selection.hasSelection)

        // Die alte Schnittstelle der Fläche bleibt: Striche wie vom Nutzer gesetzt.
        view.setStrokesAsUserChange([BoardSupport.stroke(x: 10, y: 10)])
        #expect(view.knownStrokes.count == 1 && view.history.undoSteps.count == 1)
    }

    @Test("Mindmap: Während ein Symbol wartet, gehen Tipps nicht an die Knoten; das Symbol liegt, wo getippt wurde")
    func placeInMindmap() async throws {
        let stage = try await MindStage()
        defer { stage.window.isHidden = true }
        let view = stage.view
        let topic = try #require(stage.mind.frame(of: stage.root))
        #expect(!view.keepsFromNodes(view.canvas) && !view.keepsFromNodes(nil))
        view.beginPlacing(try template("haus"), pen: ToolboxState.standard().selectedPen) { _ in }
        #expect(view.keepsFromNodes(view.canvas), "der Tipp gilt dem Symbol, auch auf einem Knoten")
        let spot = CGPoint(x: topic.midX, y: topic.maxY + 200)
        view.selection.tap(at: BoardSupport.contentPoint(spot, in: view))
        let bounds = try #require(InkStrokes.bounds(of: BoardInk.toBoard(view.knownStrokes)))
        #expect(abs(bounds.midX - spot.x) < SketchInk.symbolSide / 4 && abs(bounds.midY - spot.y) < SketchInk.symbolSide / 4)
        #expect(!view.keepsFromNodes(view.canvas) && view.keepsFromNodes(view.selection.frameView), "der Rahmen der Auswahl gehört nicht den Knoten")
        #expect(view.canvas.subviews.last === view.selection.bar)
        #expect(view.selection.isForeign?(view.canvas) == false, "die Fläche selbst ist kein Textfeld und kein Bild")
        #expect(view.canUndo)
        view.undo()
        #expect(view.knownStrokes.isEmpty)
    }

    @Test("Lupenstreifen: Mit dem Lasso wird auf dem Blatt ausgewählt, nicht im Streifen")
    func lensStrip() {
        let strip = LensStripView(frame: CGRect(x: 0, y: 0, width: 600, height: 200))
        var state = ToolboxState.standard()
        strip.apply(state)
        #expect(strip.canDraw(with: .pencil))
        state.select(.lasso)
        strip.apply(state)
        #expect(!strip.canDraw(with: .pencil) && !strip.canDraw(with: .direct))
    }

    @Test("Rahmen, Leiste und Lassospur lassen sich nicht aus einem Archiv laden")
    func archive() {
        #expect(InkSelectionFrameView(coder: NSCoder()) == nil)
        #expect(InkSelectionBar(coder: NSCoder()) == nil)
        #expect(LassoTraceView(coder: NSCoder()) == nil)
    }
}

extension PageCanvasView {
    /// Ansichten über dem Blatt ohne die der Auswahl – die liegen immer zuoberst.
    var layers: [UIView] {
        canvas.subviews.filter { view in !selection.overlays.contains { $0 === view } }
    }
}
