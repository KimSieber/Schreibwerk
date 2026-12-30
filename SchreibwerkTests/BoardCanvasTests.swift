//
//  BoardCanvasTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Prüft die Zeichenfläche eines Whiteboards unterhalb der
//  Oberfläche – Umrechnung und Merkmale der Striche, Schritte der
//  Rückgängig-Folge, Kacheln auf der Fläche, Ausschnitt im großen
//  Koordinatenraum, Hintergrund, Textfelder und Bilder, Berührungen
//  (Tipp, langer Druck, Schreibpause) und die Formenerkennung.
//
//  Abhängigkeiten: Testing, Foundation, PencilKit, UIKit, SchreibwerkKern,
//  Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

/// Zeichnet die Ereignisse der Zeichenfläche eines Whiteboards auf.
final class BoardRecorder: BoardCanvasViewDelegate {
    /// Anzahl gemeldeter Änderungen des Ausschnitts.
    var moves = 0
    /// Gemeldete Kacheln mit geänderten Strichen, je Meldung.
    var changedTiles: [Set<TileID>] = []
    /// Gemeldete Pencil-Gesten.
    var gestures: [PencilGestureKind] = []
    /// Zuletzt gemeldete Elemente.
    var elements: [PageElement] = []
    /// Zuletzt gemeldete Auswahl.
    var selection: PageElement?
    /// Anzahl gemeldeter Tipps.
    var taps = 0
    /// Gemeldete lange Drücke.
    var longPresses: [CGPoint] = []

    /// Zählt Änderungen des Ausschnitts.
    func boardCanvasDidMove(_ view: BoardCanvasView) {
        moves += 1
    }

    /// Merkt die Kacheln mit geänderten Strichen.
    func boardCanvas(_ view: BoardCanvasView, didChangeStrokesIn tiles: Set<TileID>) {
        changedTiles.append(tiles)
    }

    /// Merkt die Geste am Apple Pencil.
    func boardCanvas(_ view: BoardCanvasView, didReceive gesture: PencilGestureKind) {
        gestures.append(gesture)
    }

    /// Merkt die gemeldeten Elemente.
    func boardCanvas(_ view: BoardCanvasView, didChange elements: [PageElement]) {
        self.elements = elements
    }

    /// Merkt die gemeldete Auswahl.
    func boardCanvas(_ view: BoardCanvasView, didSelect element: PageElement?) {
        selection = element
    }

    /// Zählt Tipps auf die Fläche.
    func boardCanvasDidTap(_ view: BoardCanvasView) {
        taps += 1
    }

    /// Merkt die Stelle eines langen Drucks.
    func boardCanvas(_ view: BoardCanvasView, didLongPressAt anchor: CGPoint) {
        longPresses.append(anchor)
    }
}

/// Hilfen für die Tests des Whiteboards.
enum BoardSupport {
    /// Waagerechter Strich mit festem Entstehungszeitpunkt.
    ///
    /// - Parameters:
    ///   - x: Anfang, waagerecht (Flächenkoordinaten).
    ///   - y: Anfang, senkrecht.
    ///   - length: Länge.
    ///   - created: Sekunden nach einem festen Beginn.
    /// - Returns: Strich aus fünf Punkten.
    static func stroke(x: CGFloat, y: CGFloat, length: CGFloat = 80, created: TimeInterval = 0) -> PKStroke {
        let points = (0...4).map { step in
            PKStrokePoint(
                location: CGPoint(x: x + length * CGFloat(step) / 4, y: y), timeOffset: Double(step) * 0.01, size: CGSize(width: 3, height: 3),
                opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2
            )
        }
        let date = Date(timeIntervalSinceReferenceDate: 800_000_000 + created)
        return PKStroke(ink: PKInk(.pen, color: .black), path: PKStrokePath(controlPoints: points, creationDate: date))
    }

    /// Zeichenfläche in einem Fenster, mit aufgezeichneten Ereignissen.
    ///
    /// - Parameter size: Größe des Fensters.
    /// - Returns: Fläche, Aufzeichnung und Fenster; das Fenster muss für die Dauer des Tests gehalten werden.
    static func canvas(size: CGSize = CGSize(width: 800, height: 1000)) -> (view: BoardCanvasView, recorder: BoardRecorder, window: UIWindow) {
        let view = BoardCanvasView(frame: .zero)
        let recorder = BoardRecorder()
        view.delegate = recorder
        let window = Support.host(view, size: size)
        view.layoutIfNeeded()
        return (view, recorder, window)
    }

    /// Ort in der PencilKit-Fläche, an dem ein Ort der Fläche liegt.
    ///
    /// - Parameters:
    ///   - point: Ort in Flächenkoordinaten.
    ///   - view: Zeichenfläche.
    /// - Returns: Ort in den Inhaltskoordinaten der PencilKit-Fläche.
    static func contentPoint(_ point: CGPoint, in view: BoardCanvasView) -> CGPoint {
        let zoom = view.canvas.zoomScale
        return CGPoint(x: (point.x + BoardInk.shift) * zoom, y: (point.y + BoardInk.shift) * zoom)
    }

    /// Lässt die Hauptschleife kurz laufen.
    ///
    /// - Parameter seconds: Dauer.
    static func wait(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }
}

@Suite("Whiteboard: Zeichenfläche")
@MainActor
struct BoardCanvasTests {
    @Test("Striche wandern verlustfrei zwischen Ablage und Fläche")
    func inkConversion() {
        let first = BoardSupport.stroke(x: 10, y: 20)
        let second = BoardSupport.stroke(x: -5, y: 2100, created: 1)
        let onCanvas = BoardInk.toCanvas([first, second])
        #expect(onCanvas[0].transform.tx == BoardInk.shift)
        #expect(onCanvas[0].path.first?.location == CGPoint(x: 10, y: 20))
        let back = BoardInk.toBoard(onCanvas)
        #expect(back[0].transform == .identity)
        #expect(DrawingMerger.isSame(PKDrawing(strokes: back), PKDrawing(strokes: [first, second])))

        let mark = BoardInk.mark(first)
        #expect(mark.tileOnBoard == TileID(x: 0, y: 0))
        #expect(BoardInk.mark(second).tileOnBoard == TileID(x: -1, y: 2))
        #expect(BoardInk.mark(onCanvas[1]).tileOnCanvas == TileID(x: -1, y: 2))
        #expect(mark.count == 5)
        #expect(mark.mask.isEmpty)

        let moved = BoardInk.moved([first], by: 3000)[0]
        let movedMark = BoardInk.mark(moved)
        #expect(movedMark != mark)
        #expect(movedMark.isSameStroke(as: mark))
        #expect(!movedMark.isSameStroke(as: BoardInk.mark(second)))
        #expect(movedMark.tileOnBoard == TileID(x: 2, y: 2))
        #expect(mark.identity(in: TileID(x: 0, y: 0)) == movedMark.identity(in: TileID(x: 0, y: 0)))
        #expect(mark.identity(in: TileID(x: 0, y: 0)) != mark.identity(in: TileID(x: 1, y: 0)))
        #expect(Set([mark, BoardInk.mark(first), movedMark]).count == 2)

        // Ein teilweise radierter Strich trägt eine Maske; sie gehört zum Merkmal.
        var masked = first
        masked.mask = UIBezierPath(rect: CGRect(x: 0, y: 0, width: 20, height: 10))
        #expect(BoardInk.mark(masked).mask == [0, 0, 200, 100])
        #expect(BoardInk.mark(masked) != mark)

        let groups = BoardInk.byTile([first, second, moved])
        #expect(groups.count == 3)
        #expect(groups[TileID(x: 0, y: 0)]?.count == 1)

        #expect(BoardInk.summary(of: []) == nil)
        let summary = BoardInk.summary(of: [first, second])
        #expect(summary?.strokeCount == 2)
        let bounds = summary?.bounds.cgRect ?? .zero
        #expect(bounds.minX < -4 && bounds.maxX > 89 && bounds.minY < 20 && bounds.maxY > 2100)
    }

    @Test("Ein Schritt hält fest, was wegfiel und was hinzukam, und lässt sich in beide Richtungen anwenden")
    func inkSteps() {
        let first = BoardInk.toCanvas([BoardSupport.stroke(x: 10, y: 10)])[0]
        let second = BoardInk.toCanvas([BoardSupport.stroke(x: 10, y: 50, created: 1)])[0]
        let third = BoardInk.toCanvas([BoardSupport.stroke(x: 10, y: 90, created: 2)])[0]
        let old = [first, second]
        let oldMarks = old.map(BoardInk.mark)

        let same = InkStep.difference(from: old, oldMarks, to: old, oldMarks)
        #expect(same.isEmpty)
        #expect(same.tiles.isEmpty)

        let written = [first, second, third]
        let added = InkStep.difference(from: old, oldMarks, to: written, written.map(BoardInk.mark))
        #expect(added.isSingleNewStroke)
        #expect(added.added.first?.index == 2)
        #expect(added.tiles == [TileID(x: 0, y: 0)])

        let moved = BoardInk.moved([first], by: 5000)[0]
        let shifted = [moved, second]
        let move = InkStep.difference(from: old, oldMarks, to: shifted, shifted.map(BoardInk.mark))
        #expect(move.removed.count == 1 && move.added.count == 1)
        #expect(!move.isSingleNewStroke)
        #expect(move.tiles == [TileID(x: 0, y: 0), TileID(x: 4, y: 4)])

        let erased = [second]
        let erase = InkStep.difference(from: old, oldMarks, to: erased, erased.map(BoardInk.mark))
        #expect(erase.removed.first?.index == 0)
        #expect(erase.added.isEmpty)

        var strokes = erased
        var marks = erased.map(BoardInk.mark)
        InkStep.apply(&strokes, &marks, taking: erase.added, placing: erase.removed)
        #expect(marks == oldMarks)
        InkStep.apply(&strokes, &marks, taking: erase.removed, placing: erase.added)
        #expect(marks == erased.map(BoardInk.mark))
        #expect(strokes.count == 1)

        var few: [PKStroke] = []
        var fewMarks: [BoardInk.Mark] = []
        InkStep.apply(&few, &fewMarks, taking: [], placing: added.added)
        #expect(fewMarks == [BoardInk.mark(third)])

        // Mehrere Striche kommen an ihre Stellen zurück, gleich in welcher Reihenfolge sie genannt sind.
        var both: [PKStroke] = []
        var bothMarks: [BoardInk.Mark] = []
        let placed = [
            InkStep.Placed(index: 1, stroke: old[1], mark: oldMarks[1]),
            InkStep.Placed(index: 0, stroke: old[0], mark: oldMarks[0])
        ]
        InkStep.apply(&both, &bothMarks, taking: [], placing: placed)
        #expect(bothMarks == Array(oldMarks.prefix(2)))
    }

    @Test("Kacheln kommen auf die Fläche, ohne Striche zu verdoppeln, und gehen wieder")
    func tilesOnCanvas() {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        let near = [BoardSupport.stroke(x: 10, y: 10, created: 5), BoardSupport.stroke(x: 10, y: 60, created: 9)]
        let far = [BoardSupport.stroke(x: 3000, y: -2000, created: 1), BoardSupport.stroke(x: 3010, y: -1990, created: 7)]
        view.addTile(near)
        view.addTile(far)
        #expect(view.canvas.drawing.strokes.count == 4)
        #expect(view.knownMarks.map(\.created) == view.knownMarks.map(\.created).sorted())
        #expect(view.shownTiles == [TileID(x: 0, y: 0), TileID(x: 2, y: -2)])
        #expect(view.canvas.drawing.bounds.maxX > BoardInk.shift + 3000)

        view.addTile(near)
        #expect(view.knownStrokes.count == 4)

        let shown = view.strokes(of: TileID(x: 2, y: -2))
        #expect(shown.count == 2)
        #expect(DrawingMerger.isSame(PKDrawing(strokes: shown), PKDrawing(strokes: far)))
        #expect(view.strokes(of: TileID(x: 9, y: 9)).isEmpty)

        view.dropTiles([TileID(x: 9, y: 9)])
        #expect(view.knownStrokes.count == 4)
        view.replaceTile(TileID(x: 9, y: 9), with: [])
        #expect(view.knownStrokes.count == 4, "die Striche der übrigen Kacheln bleiben")
        view.dropTiles([TileID(x: 0, y: 0)])
        #expect(view.shownTiles == [TileID(x: 2, y: -2)])
        #expect(view.canvas.drawing.strokes.count == 2)

        let merged = far + [BoardSupport.stroke(x: 2990, y: -2040, created: 3)]
        view.replaceTile(TileID(x: 2, y: -2), with: merged)
        #expect(view.strokes(of: TileID(x: 2, y: -2)).count == 3)
        view.replaceTile(TileID(x: 2, y: -2), with: [])
        #expect(view.knownStrokes.isEmpty)
        #expect(view.canvas.drawing.strokes.isEmpty)
        view.replaceTile(TileID(x: 0, y: 0), with: [])
        #expect(view.shownTiles.isEmpty)

        #expect(!view.canUndo)
        #expect(recorder.changedTiles.isEmpty)
        #expect(view.pinnedTiles.isEmpty)
    }

    @Test("Rückgängig und Wiederherstellen arbeiten über die eigene Schrittfolge – auch über Kachelgrenzen")
    func undoAndRedo() {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        let first = BoardSupport.stroke(x: 10, y: 10)
        let second = BoardSupport.stroke(x: 1500, y: 10, created: 1)
        view.setStrokesAsUserChange([first])
        view.setStrokesAsUserChange([first, second])
        #expect(view.history.undoSteps.count == 2)
        #expect(recorder.changedTiles == [[TileID(x: 0, y: 0)], [TileID(x: 1, y: 0)]])
        #expect(view.pinnedTiles == [TileID(x: 0, y: 0), TileID(x: 1, y: 0)])
        #expect(view.canUndo && !view.canRedo)

        let manager = view.canvas.undoManager
        #expect(manager === view.canvas.boardUndoManager)
        #expect(manager?.canUndo == true)
        #expect(manager?.canRedo == false)
        manager?.undo()
        #expect(view.canvas.drawing.strokes.count == 1)
        #expect(view.strokes(of: TileID(x: 1, y: 0)).isEmpty)
        #expect(recorder.changedTiles.last == [TileID(x: 1, y: 0)])
        #expect(manager?.canRedo == true)

        view.undo()
        #expect(view.canvas.drawing.strokes.isEmpty)
        #expect(!view.canUndo)
        view.undo()
        #expect(recorder.changedTiles.count == 4)

        manager?.redo()
        view.redo()
        #expect(view.canvas.drawing.strokes.count == 2)
        #expect(!view.canRedo)
        view.redo()
        #expect(recorder.changedTiles.count == 6)

        // Verschieben über die Kachelgrenze: ein Schritt, beide Kacheln gemeldet; zurück liegt der Strich wieder in seiner Kachel.
        let moved = BoardInk.moved([first], by: 2048)[0]
        view.setStrokesAsUserChange([moved, second])
        #expect(recorder.changedTiles.last == [TileID(x: 0, y: 0), TileID(x: 2, y: 2)])
        #expect(view.strokes(of: TileID(x: 0, y: 0)).isEmpty)
        view.undo()
        #expect(view.strokes(of: TileID(x: 0, y: 0)).count == 1)
        #expect(view.strokes(of: TileID(x: 2, y: 2)).isEmpty)

        view.setStrokesAsUserChange([first, second])
        #expect(view.history.undoSteps.count == 2)

        let lonely = BoardUndoManager()
        #expect(!lonely.canUndo && !lonely.canRedo)
        lonely.undo()
        lonely.redo()
    }

    @Test("Der Ausschnitt lässt sich über die ganze Fläche und von der Gesamtansicht bis zum Detail setzen")
    func cameraOnLargeSurface() {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        #expect(view.canvas.contentSize.width == BoardInk.extent)
        #expect(view.camera.zoom == 1)
        #expect(view.visibleRect.contains(CGPoint.zero))
        #expect(recorder.moves > 0)
        let home = view.viewRect(forBoardRect: CGRect(x: -1, y: -1, width: 2, height: 2))
        #expect(abs(home.midX - 400) < 2)
        // Die Mitte der Fläche liegt in der Mitte dessen, was Ränder und Leisten frei lassen. Die Ränder hängen vom
        // Simulator ab (Vollbild oder Modus „Fenster-Apps“), die Leisten vom Gerät (auf dem iPad liegt die Bedienzeile
        // oben, SW-87); deshalb wird gegen die bedeckten Ränder gerechnet, nicht gegen eine feste Zahl.
        let edges = view.coveredEdges
        #expect(abs(Double(home.midY) - (500 + (edges.top - edges.bottom) / 2)) < 2)

        view.show(BoardCamera(center: CGPoint(x: 50_000, y: -60_000), zoom: 2), animated: false)
        #expect(abs(view.camera.center.x - 50_000) < 1 && abs(view.camera.center.y + 60_000) < 1)
        #expect(view.camera.zoom == 2)
        #expect(view.canvas.contentSize.width == BoardInk.extent * 2)
        #expect(view.boardPoint(for: BoardSupport.contentPoint(CGPoint(x: 12, y: -7), in: view)) == CGPoint(x: 12, y: -7))

        view.show(BoardCamera(center: .zero, zoom: 9), animated: false)
        #expect(view.camera.zoom == BoardCamera.maximumZoom)
        #expect(view.canvas.contentSize.width == BoardInk.extent * 4)
        view.show(BoardCamera(center: .zero, zoom: 0.001), animated: false)
        #expect(abs(view.camera.zoom - BoardCamera.lowestZoom) < 0.0001)

        let area = CGRect(x: -3000, y: -1000, width: 9000, height: 5000)
        view.showAll(area, animated: false)
        #expect(view.visibleRect.contains(area))
        #expect(view.camera.zoom < 0.2)
        let onScreen = view.viewRect(forBoardRect: area)
        #expect(onScreen.minY >= CGFloat(view.coveredEdges.top) - 1)
        #expect(onScreen.maxY <= 1000 - CGFloat(view.coveredEdges.bottom) + 1)

        view.showAll(nil, animated: false)
        #expect(view.camera.zoom == 1)
        let target = CGRect(x: 7000, y: 7000, width: 200, height: 40)
        view.reveal(target, animated: false)
        #expect(view.visibleRect.contains(target))
        let settled = view.camera
        view.reveal(target, animated: false)
        #expect(view.camera == settled)

        view.setMinimumZoom(0.5)
        #expect(view.canvas.bouncesZoom, "an der Grenze federt die Fläche (SW-86)")
        #expect(view.minimumZoom == 0.5)
        #expect(view.canvas.minimumZoomScale == 0.5)
        view.setMinimumZoom(0.0001)
        #expect(view.minimumZoom == CGFloat(BoardCamera.lowestZoom))
        view.scrollViewDidEndZooming(view.canvas, with: nil, atScale: 1)
        #expect(view.canvas.minimumZoomScale == CGFloat(BoardCamera.lowestZoom))

        view.show(BoardCamera(center: CGPoint(x: 100, y: 100), zoom: 1), animated: true)
        BoardSupport.wait(0.5)
        #expect(abs(view.camera.center.x - 100) < 1)

        window.frame = CGRect(x: 0, y: 0, width: 600, height: 700)
        window.rootViewController?.view.layoutIfNeeded()
        view.layoutIfNeeded()
        #expect(view.canvas.bounds.width == 600)
        #expect(abs(view.camera.center.x - 100) < 1 && abs(view.camera.center.y - 100) < 1)
    }

    @Test("Ein Ausschnitt, der vor dem Aufbau verlangt wird, steht nach dem Aufbau")
    func cameraBeforeLayout() {
        let view = BoardCanvasView(frame: .zero)
        view.show(BoardCamera(center: CGPoint(x: -900, y: 400), zoom: 0.5), animated: false)
        #expect(view.camera.zoom == 1)
        let window = Support.host(view)
        defer { window.isHidden = true }
        view.layoutIfNeeded()
        #expect(view.camera.zoom == 0.5)
        #expect(abs(view.camera.center.x + 900) < 1 && abs(view.camera.center.y - 400) < 1)
        #expect(view.accessibilityElements?.count == 1)
        view.accessibilityElements = []
        #expect(view.accessibilityElements?.count == 1)
    }

    @Test("Der Hintergrund zeichnet Punkte und Karos nur für den Ausschnitt")
    func backdrop() {
        let (view, _, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        #expect(view.backdrop.screenStep == 0)
        view.setPaper(.dotted)
        #expect(view.paperStyle == .dotted)
        #expect(view.backdrop.style == .dotted)
        let step = view.backdrop.screenStep
        #expect(step >= CGFloat(BoardPattern.minimumScreenStep))
        #expect(view.backdrop.patternFrame.width == 800 + 2 * step)
        #expect(view.backdrop.patternFrame.minX <= 0 && view.backdrop.patternFrame.minX >= -2 * step)

        view.show(BoardCamera(center: CGPoint(x: 333, y: 777), zoom: 1), animated: false)
        let point = view.viewRect(forBoardRect: CGRect(x: 0, y: 0, width: 0, height: 0)).origin
        let offset = BoardBackdropView.remainder(point.x - view.backdrop.patternFrame.minX, step)
        #expect(min(offset, step - offset) < 0.6)

        view.show(BoardCamera(center: .zero, zoom: 0.1), animated: false)
        #expect(view.backdrop.screenStep >= CGFloat(BoardPattern.minimumScreenStep))
        view.setPaper(.lined)
        #expect(view.backdrop.style == .blank)
        #expect(view.backdrop.screenStep == 0)
        #expect(BoardBackdropView.remainder(-3, 10) == 7)
        #expect(BoardBackdropView.remainder(13, 10) == 3)

        for style in [PaperStyle.dotted, .squared] {
            let pattern = BoardPatternView(frame: CGRect(x: 0, y: 0, width: 60, height: 60))
            pattern.style = style
            pattern.step = 20
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let image = UIGraphicsImageRenderer(size: pattern.bounds.size, format: format).image { _ in
                pattern.draw(pattern.bounds)
            }
            #expect(Self.alpha(of: image, at: CGPoint(x: 20, y: 20)) > 0)
            #expect(Self.alpha(of: image, at: CGPoint(x: 10, y: 10)) == 0)
            pattern.step = 0
            let empty = UIGraphicsImageRenderer(size: pattern.bounds.size, format: format).image { _ in
                pattern.draw(pattern.bounds)
            }
            #expect(Self.alpha(of: empty, at: CGPoint(x: 20, y: 20)) == 0)
        }
        #expect(BoardBackdropView(coder: NSCoder()) == nil)
        #expect(BoardPatternView(coder: NSCoder()) == nil)
        #expect(BoardCanvasView(coder: NSCoder()) == nil)
    }

    /// Deckkraft eines Bildpunkts.
    ///
    /// - Parameters:
    ///   - image: Bild im Maßstab 1.
    ///   - point: Bildpunkt.
    /// - Returns: Deckkraft von 0 bis 255.
    static func alpha(of image: UIImage, at point: CGPoint) -> UInt8 {
        guard let cgImage = image.cgImage else {
            return 0
        }
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        context?.draw(cgImage, in: CGRect(x: -point.x, y: point.y - CGFloat(cgImage.height) + 1, width: CGFloat(cgImage.width), height: CGFloat(cgImage.height)))
        return pixel[3]
    }

    @Test("Ein zweites Textfeld und ein Bild liegen auf der Fläche nicht deckungsgleich auf dem ersten")
    func elementsStaggered() {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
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
        view.insertImage(Support.picture(size: PageElementsView.newTextSize).image, attachment: "gleich.jpg")
        let third = recorder.elements.last?.frame ?? first
        #expect(recorder.elements.count == 3)
        #expect(abs(third.x - first.x - 56) < 0.5)
    }

    @Test("Textfelder und Bilder entstehen in der Mitte des freien Ausschnitts, an beliebiger Stelle der Fläche")
    func elements() {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        let state = ToolboxStore(defaults: Support.defaults()).state
        view.apply(state, isRulerOn: true, isReadOnly: false)
        #expect(view.canvas.isRulerActive)
        #expect(!view.elementsView.isEditingEnabled)
        view.apply(state, isRulerOn: true, isReadOnly: false)

        view.show(BoardCamera(center: CGPoint(x: -20_000, y: 30_000), zoom: 1), animated: false)
        let middle = view.centeredFrame(of: CGSize(width: 100, height: 40)).cgRect
        let covered = view.coveredEdges
        #expect(abs(middle.midX + 20_000) < 1)
        #expect(abs(Double(middle.midY) - (30_000 + (covered.top - covered.bottom) / 2)) < 1)

        view.insertText()
        #expect(view.elementsView.isEditingEnabled)
        #expect(recorder.elements.count == 1)
        #expect(recorder.selection?.id == recorder.elements.first?.id)
        let frame = recorder.elements.first?.frame.cgRect ?? .zero
        #expect(view.visibleRect.contains(frame))
        BoardSupport.wait(PageCanvasView.editingDelay * 2 + 0.3)
        view.elementsView.updateSelected { $0.text = "Bleibt" }
        view.elementsView.commitTyping()
        view.elementsView.select(nil)
        #expect(recorder.selection == nil)

        let picture = Support.picture(size: CGSize(width: 560, height: 280))
        view.insertImage(picture.image, attachment: "bild.jpg")
        #expect(recorder.elements.count == 2)
        #expect(recorder.elements.last?.frame.width == Double(PageElementsView.newImageSide))
        #expect(view.accessibilityElements?.count == 1 + view.elementsView.accessibleViews.count)
        #expect(view.elementsView.accessibleViews.count >= 2)

        view.showElements([], images: [:])
        #expect(view.elementsView.elements.isEmpty)
        let far = PageElement.text(frame: PageFrame(x: 60_000, y: -60_000, width: 200, height: 40), text: "Rand")
        view.showElements([far], images: [:])
        view.elementsView.select(far.id)
        #expect(view.visibleRect.intersects(far.frame.cgRect))

        var elementsState = state
        elementsState.select(.elements)
        view.apply(elementsState, isRulerOn: true, isReadOnly: false)
        #expect(!view.canvas.isRulerActive)
        #expect(!view.canvas.drawingGestureRecognizer.isEnabled)
        view.apply(state, isRulerOn: false, isReadOnly: true)
        #expect(view.elementsView.isEditingEnabled)
        #expect(!view.canvas.drawingGestureRecognizer.isEnabled)

        let mark = SearchMark(frame: PageFrame(x: 0, y: 0, width: 50, height: 20), origin: .handwriting)
        view.showSearchMarks([mark], currentIndex: 0)
        #expect(view.marksView.marks == [mark])
        #expect(view.canvas.subviews.last === view.marksView)
    }

    @Test("Tipp, langer Druck und Schreibpause werden an den Berührungen erkannt")
    func touches() {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        let state = ToolboxStore(defaults: Support.defaults()).state
        let point = BoardSupport.contentPoint(CGPoint(x: 40, y: 40), in: view)
        #expect(!view.canLongPress(at: point))
        view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(view.canLongPress(at: point))

        view.track(.began, at: point, time: 10)
        view.track(.ended, at: point, time: 10.1)
        #expect(recorder.taps == 1)
        view.track(.began, at: point, time: 20)
        view.track(.moved, at: CGPoint(x: point.x + 40, y: point.y), time: 20.05)
        view.track(.ended, at: CGPoint(x: point.x + 40, y: point.y), time: 20.1)
        #expect(recorder.taps == 1)
        view.track(.began, at: point, time: 30, touchCount: 2)
        view.track(.moved, at: point, time: 30.05, touchCount: 2)
        view.track(.ended, at: point, time: 30.1, touchCount: 1)
        #expect(recorder.taps == 1)
        #expect(!view.isIdle)
        view.track(.ended, at: point, time: 30.2, touchCount: 0)
        #expect(view.isIdle)

        view.track(.began, at: point, time: 40)
        view.touch.longPressTimerFired()
        #expect(view.touch.didLongPress)
        #expect(recorder.longPresses.count == 1)
        view.touch.longPressTimerFired()
        view.track(.ended, at: point, time: 40.7)
        #expect(recorder.taps == 1)
        #expect(!view.touch.endedWithHold)
        view.touch.longPressTimerFired()
        #expect(recorder.longPresses.count == 1)

        view.track(.began, at: point, time: 50)
        BoardSupport.wait(StrokeTracker.longPressDuration + 0.2)
        #expect(recorder.longPresses.count == 2)
        view.track(.ended, at: point, time: 51)

        view.track(.began, at: point, time: 60)
        view.track(.moved, at: CGPoint(x: point.x + 30, y: point.y), time: 60.1)
        view.touch.longPressTimerFired()
        view.track(.ended, at: point, time: 60.2)
        #expect(recorder.longPresses.count == 2)

        let text = PageElement.text(frame: PageFrame(x: 0, y: 0, width: 200, height: 100), text: "Text")
        view.showElements([text], images: [:])
        #expect(!view.canLongPress(at: point))
        var elementsState = state
        elementsState.select(.elements)
        view.apply(elementsState, isRulerOn: false, isReadOnly: false)
        #expect(!view.canLongPress(at: BoardSupport.contentPoint(CGPoint(x: 900, y: 900), in: view)))
        view.apply(state, isRulerOn: false, isReadOnly: true)
        #expect(!view.canLongPress(at: BoardSupport.contentPoint(CGPoint(x: 900, y: 900), in: view)), "beim Ansehen gibt es keine Stiftpalette")
        view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(view.canLongPress(at: BoardSupport.contentPoint(CGPoint(x: 900, y: 900), in: view)))

        view.reportPencil(.doubleTap, isEnded: true)
        view.reportPencil(.squeeze, isEnded: false)
        view.reportPencil(.squeeze, isEnded: true)
        #expect(recorder.gestures == [.doubleTap, .squeeze])
        #expect(view.gestureRecognizer(UITapGestureRecognizer(), shouldRecognizeSimultaneouslyWith: UIPanGestureRecognizer()))
    }

    @Test("SW-88: Über einer Form öffnet der lange Druck die Stiftpalette wie auf freier Fläche, über einem Textfeld nicht")
    func longPressOverShape() {
        let (view, _, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        view.apply(ToolboxStore(defaults: Support.defaults()).state, isRulerOn: false, isReadOnly: false)
        let style = ShapeLook(outline: .rectangle, fillHex: "#0000FF", fillOpacity: 1, lineHex: "#000000", lineWidth: 6)
        let shape = PageElement.shape(frame: PageFrame(x: 0, y: 0, width: 200, height: 100), style: style)
        view.showElements([shape], images: [:])
        let point = BoardSupport.contentPoint(CGPoint(x: 40, y: 40), in: view)
        #expect(view.canLongPress(at: point), "die Form liegt hinter der Handschrift; der Stift drückt darauf wie auf freier Fläche")
        let text = PageElement.text(frame: PageFrame(x: 0, y: 0, width: 200, height: 100), text: "Text")
        view.showElements([shape, text], images: [:])
        #expect(!view.canLongPress(at: point))
    }

    @Test("Änderungen der Fläche warten auf die Schreibpause")
    func idleChanges() {
        let (view, _, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        var ran: [Int] = []
        view.whenIdle { ran.append(1) }
        #expect(ran == [1])

        let point = BoardSupport.contentPoint(CGPoint(x: 40, y: 40), in: view)
        view.track(.began, at: point, time: 10)
        view.whenIdle { ran.append(2) }
        view.whenIdle { ran.append(3) }
        view.runPendingChangesIfPossible()
        #expect(ran == [1])
        view.track(.ended, at: point, time: 10.1)
        BoardSupport.wait(0.3)
        #expect(ran == [1, 2, 3])

        view.canvasViewDidBeginUsingTool(view.canvas)
        #expect(!view.isIdle)
        view.canvasViewDidEndUsingTool(view.canvas)
        #expect(!view.isIdle)
        view.whenIdle { ran.append(4) }
        #expect(ran.count == 3)
        BoardSupport.wait(BoardCanvasView.quietTime + 0.3)
        #expect(ran == [1, 2, 3, 4])
        #expect(view.isIdle)
    }

    @Test("Ein Strich mit ruhig gehaltenem Stift wird zur Form – als eigener Schritt")
    func shapeAssist() async throws {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        let state = ToolboxStore(defaults: Support.defaults()).state
        view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(view.isShapeAssistOn)
        let circle = Support.stroke(Support.circlePoints(center: CGPoint(x: 300, y: 300), radius: 80))
        let point = BoardSupport.contentPoint(CGPoint(x: 380, y: 300), in: view)
        view.track(.began, at: point, time: 100)
        view.track(.ended, at: point, time: 101)
        #expect(view.touch.endedWithHold)
        view.canvas.drawing = PKDrawing(strokes: BoardInk.toCanvas([circle]))
        view.canvasViewDrawingDidChange(view.canvas)
        #expect(!view.touch.endedWithHold)
        try await Task.sleep(for: .milliseconds(300))
        #expect(view.history.undoSteps.count == 2)
        #expect(view.canvas.drawing.strokes.count == 1)
        #expect(recorder.changedTiles.count == 2)
        view.undo()
        #expect(BoardInk.mark(view.canvas.drawing.strokes[0]).isSameStroke(as: BoardInk.mark(BoardInk.toCanvas([circle])[0])))
        view.undo()
        #expect(view.canvas.drawing.strokes.isEmpty)

        // Ohne ruhig gehaltenen Stift bleibt der Strich, wie er ist; eine Linie ohne Form ebenfalls.
        view.canvas.drawing = PKDrawing(strokes: BoardInk.toCanvas([circle]))
        view.canvasViewDrawingDidChange(view.canvas)
        BoardSupport.wait(0.2)
        #expect(view.history.undoSteps.count == 1)
        view.setStrokesAsUserChange([])
        #expect(!view.replaceLastStrokeWithShape())
    }

    @Test("Über der Fläche ruht die Zurück-Geste der Navigation")
    func popGesture() {
        let view = BoardCanvasView(frame: .zero)
        let controller = UIViewController()
        let navigation = UINavigationController(rootViewController: UIViewController())
        navigation.pushViewController(controller, animated: false)
        let window = Support.window(size: CGSize(width: 800, height: 1000))
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        controller.view.addSubview(view)
        view.frame = controller.view.bounds
        navigation.view.layoutIfNeeded()
        let gesture = navigation.interactiveContentPopGestureRecognizer
        if let gesture {
            #expect(!gesture.isEnabled)
            view.removeFromSuperview()
            #expect(gesture.isEnabled)
        }
        view.setContentPopGesture(enabled: true)
    }
}
