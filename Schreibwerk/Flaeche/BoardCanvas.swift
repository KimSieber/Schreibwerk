//
//  BoardCanvas.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 15.12.2026 (v0.2.5: Knotenebene der Mindmap)
//  Geändert: 17.12.2026 (v0.3.2: übernimmt zusammengeführte Kacheln anderer Geräte in einer Schreibpause)
//  Geändert: 18.12.2026 (v0.3.5: meldet dem Modell, ob geschrieben wird)
//  Geändert: 19.12.2026 (v0.4.1: meldet dem Modell entfernte Striche; übernimmt zusammengeführte Stände ohne sie, SW-47)
//
//  Zweck: Bindet die Zeichenfläche eines Whiteboards (`BoardCanvasView`)
//  in SwiftUI ein: übergibt Hintergrund, Elemente, Fundstellen, Werkzeug
//  und angeforderte Ausschnitte an die Fläche und meldet Änderungen an das
//  Modell. Kacheln, die das Modell lädt oder entlädt, erreichen die Fläche
//  in Schreibpausen.
//
//  Abhängigkeiten: SwiftUI, PencilKit, SchreibwerkKern, BoardCanvasView,
//  BoardModel, ToolboxStore, PageCanvas (CanvasProxy), DrawingMerger.
//

import PencilKit
import SchreibwerkKern
import SwiftUI

/// Wünsche der Oberfläche an den Ausschnitt der Fläche.
@Observable
final class BoardNavigator {
    /// Wunsch an den Ausschnitt.
    enum Request: Equatable {
        /// Belegten Bereich in den Bildschirm einpassen.
        case showAll
        /// Zur Mitte der Fläche in natürlicher Größe.
        case home
        /// Ausschnitt um einen Ort der Fläche legen, ohne die Zoomstufe zu ändern.
        case center(CGPoint)
    }

    /// Zuletzt geäußerter Wunsch.
    private(set) var request: Request?
    /// Zähler: steigt mit jedem Wunsch.
    private(set) var version = 0

    /// Äußert einen Wunsch an den Ausschnitt.
    ///
    /// - Parameter request: Wunsch.
    func go(_ request: Request) {
        self.request = request
        version += 1
    }
}

/// Zeichenfläche des geöffneten Whiteboards.
struct BoardCanvas: UIViewRepresentable {
    /// Zustand des Whiteboards.
    let model: BoardModel
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Zugang der Oberfläche zur Fläche.
    let proxy: CanvasProxy
    /// Wünsche an den Ausschnitt.
    let navigator: BoardNavigator
    /// Lineal eingeblendet.
    let isRulerOn: Bool
    /// `true` sperrt das Zeichnen (iPhone).
    let isReadOnly: Bool
    /// Rahmen der kleinen Übersicht, wenn sie über der Fläche liegt; Leisten auf der Fläche weichen ihm aus.
    var coveredCorner = CGRect.null

    /// Legt den Vermittler zwischen Fläche und Modell an.
    func makeCoordinator() -> Coordinator {
        Coordinator(model: model, toolbox: toolbox, proxy: proxy)
    }

    /// Baut die Zeichenfläche auf.
    func makeUIView(context: Context) -> BoardCanvasView {
        let view = BoardCanvasView(frame: .zero, hand: proxy.hand)
        view.delegate = context.coordinator
        proxy.surface = view
        context.coordinator.connect(view)
        return view
    }

    /// Übergibt Hintergrund, Elemente, Fundstellen, Werkzeug und gewünschte Ausschnitte an die Fläche.
    func updateUIView(_ view: BoardCanvasView, context: Context) {
        let coordinator = context.coordinator
        if view.paperStyle != model.background {
            view.setPaper(model.background)
        }
        if coordinator.shownElements != model.elementsVersion {
            coordinator.shownElements = model.elementsVersion
            view.showElements(model.elements.map(\.element), images: model.images)
        }
        if coordinator.shownMarks != model.marksVersion {
            coordinator.shownMarks = model.marksVersion
            view.showSearchMarks(model.marks, currentIndex: model.marks.isEmpty ? nil : 0)
        }
        view.setMinimumZoom(CGFloat(model.minimumZoom(covered: view.coveredEdges)))
        view.coveredCorner = coveredCorner
        if coordinator.shownStart != model.startVersion {
            coordinator.shownStart = model.startVersion
            if let camera = model.startCamera {
                view.show(camera, animated: false)
            }
        }
        if coordinator.shownRequest != navigator.version {
            coordinator.shownRequest = navigator.version
            switch navigator.request {
            case .showAll:
                view.showAll(model.occupied, animated: true)
            case .home:
                view.showAll(nil, animated: true)
            case .center(let point):
                view.show(BoardCamera(center: point, zoom: view.camera.zoom), animated: false)
            case nil:
                break
            }
        }
        view.apply(toolbox.state, isRulerOn: isRulerOn, isReadOnly: isReadOnly)
        if let mind = model.mind {
            if view.mindView == nil {
                view.attachMind(mind)
                coordinator.connect(mind, to: view)
            }
            if coordinator.shownMind != mind.version {
                coordinator.shownMind = mind.version
                view.mindView?.refresh()
            }
        }
    }

    /// Vermittelt Ereignisse der Zeichenfläche an Modell und Stiftleiste.
    final class Coordinator: BoardCanvasViewDelegate {
        /// Zustand des Whiteboards.
        let model: BoardModel
        /// Zustand der Stiftleiste.
        let toolbox: ToolboxStore
        /// Zugang der Oberfläche zur Fläche.
        let proxy: CanvasProxy
        /// Stand der Elemente, den die Fläche zeigt.
        var shownElements = -1
        /// Stand der Fundstellen, den die Fläche zeigt.
        var shownMarks = -1
        /// Stand des Ausschnitts nach dem Öffnen, den die Fläche gezeigt hat.
        var shownStart = 0
        /// Wunsch an den Ausschnitt, den die Fläche zuletzt erfüllt hat.
        var shownRequest = 0
        /// Stand der Knoten einer Mindmap, den die Fläche zeigt.
        var shownMind = -1

        /// Legt den Vermittler an.
        ///
        /// - Parameters:
        ///   - model: Zustand des Whiteboards.
        ///   - toolbox: Zustand der Stiftleiste.
        ///   - proxy: Zugang der Oberfläche zur Fläche.
        init(model: BoardModel, toolbox: ToolboxStore, proxy: CanvasProxy) {
            self.model = model
            self.toolbox = toolbox
            self.proxy = proxy
        }

        /// Verbindet Modell und Fläche: Kacheln, die das Modell lädt, entlädt oder zusammenführt, erreichen die Fläche in Schreibpausen.
        ///
        /// - Parameter view: Zeichenfläche.
        func connect(_ view: BoardCanvasView) {
            let model = model
            let proxy = proxy
            model.strokesOfTile = { [weak view] tile in
                view?.strokes(of: tile) ?? []
            }
            model.pinnedTiles = { [weak view] in
                view?.pinnedTiles ?? []
            }
            model.isWriting = { [weak view] in
                view?.isIdle == false
            }
            model.showTile = { [weak view, weak model] tile, strokes in
                view?.whenIdle {
                    guard let model, model.tiles[tile] != nil else {
                        return
                    }
                    view?.addTile(strokes)
                    model.tileShown(tile)
                }
            }
            model.batchTiles = { [weak view] changes in
                if let view {
                    view.batch(changes)
                } else {
                    changes()
                }
            }
            model.hideTiles = { [weak view, weak model] tiles in
                view?.whenIdle {
                    guard let model else {
                        return
                    }
                    view?.dropTiles(tiles.filter { model.canHide($0) })
                }
            }
            model.mergeTile = { [weak view, weak model] tile, captured, merged in
                view?.whenIdle {
                    guard let view, let model, model.commitIncoming(tile) else {
                        return
                    }
                    Self.adoptMerged(tile, captured: captured, merged: merged, on: view, model: model)
                    proxy.refresh()
                }
            }
            model.isElementSelected = { [weak view] in
                view?.elementsView.selectedID != nil
            }
            model.commitPendingInput = { [weak view] in
                view?.elementsView.commitTyping()
            }
        }

        /// Verbindet die Knoten einer Mindmap mit der Rückgängig-Folge der Fläche.
        ///
        /// - Parameters:
        ///   - mind: Zustand der Knoten.
        ///   - view: Zeichenfläche.
        func connect(_ mind: MindModel, to view: BoardCanvasView) {
            let proxy = proxy
            mind.record = { [weak view] step in
                view?.recordMindStep(step)
                proxy.refresh()
            }
            mind.replaceLast = { [weak view] id, step in
                view?.replaceLastMindStep(id, with: step) ?? false
            }
        }

        /// Bringt den zusammengeführten Stand einer Kachel auf die Fläche.
        ///
        /// Verarbeitung: Wurde seit dem Speichern weitergeschrieben, bleibt
        /// das erhalten – der gezeigte Stand wird mit dem zusammengeführten
        /// noch einmal strichweise zusammengeführt; die Kachel gilt dann
        /// wieder als geändert.
        ///
        /// - Parameters:
        ///   - tile: Kachel.
        ///   - captured: Striche der Fläche beim Speichern.
        ///   - merged: zusammengeführte Striche, wie sie in der Datei stehen.
        ///   - view: Zeichenfläche.
        ///   - model: Zustand des Whiteboards.
        static func adoptMerged(_ tile: TileID, captured: [PKStroke], merged: [PKStroke], on view: BoardCanvasView, model: BoardModel) {
            let current = PKDrawing(strokes: view.strokes(of: tile))
            let written = PKDrawing(strokes: merged)
            let result = DrawingMerger.merge(
                base: PKDrawing(strokes: captured), local: current, remote: written, removed: model.removedStrokeKeys(in: tile)
            )
            view.replaceTile(tile, with: result.strokes)
            model.tileShown(tile)
            if !DrawingMerger.isSame(result, written) {
                model.strokesChanged(in: [tile])
            }
        }

        /// Gibt den Ausschnitt an das Modell weiter.
        func boardCanvasDidMove(_ view: BoardCanvasView) {
            model.viewportChanged(view.camera, viewSize: view.canvas.bounds.size)
        }

        /// Gibt geänderte Striche an das Modell weiter.
        func boardCanvas(_ view: BoardCanvasView, didChangeStrokesIn tiles: Set<TileID>) {
            model.noteRemovals(in: tiles)
            model.strokesChanged(in: tiles)
            DispatchQueue.main.async { [proxy] in
                proxy.refresh()
            }
        }

        /// Führt die Aktion aus, mit der die Geste am Apple Pencil belegt ist.
        func boardCanvas(_ view: BoardCanvasView, didReceive gesture: PencilGestureKind) {
            let action = gesture == .doubleTap ? toolbox.state.doubleTapAction : toolbox.state.squeezeAction
            var handled = false
            toolbox.update { handled = $0.perform(action) }
            guard !handled else {
                return
            }
            switch action {
            case .showPalette:
                proxy.toggleRing()
            case .undo:
                proxy.undo()
            default:
                break
            }
        }

        /// Gibt geänderte Elemente an das Modell weiter.
        func boardCanvas(_ view: BoardCanvasView, didChange elements: [PageElement]) {
            model.updateElements(elements)
            proxy.refresh()
        }

        /// Merkt das gewählte Element für die Oberfläche.
        func boardCanvas(_ view: BoardCanvasView, didSelect element: PageElement?) {
            proxy.selectedElement = element
            if element == nil {
                model.adoptPending()
            }
        }

        /// Ein Tipp auf die Fläche entfernt die Fundstellen der Suche; neben den Knoten einer Mindmap hebt er deren Auswahl auf.
        func boardCanvasDidTap(_ view: BoardCanvasView) {
            model.clearMarks()
            if let sheet = view.mindView, !sheet.lastTouchHit, sheet.model?.isClosingColorChoice() != true {
                sheet.model?.select(nil)
                sheet.refresh()
            }
        }

        /// Ein langer Druck öffnet die Stiftpalette an dieser Stelle.
        func boardCanvas(_ view: BoardCanvasView, didLongPressAt anchor: CGPoint) {
            proxy.openRing(at: CanvasProxy.RingAnchor(point: anchor, pageY: 0))
        }
    }
}
