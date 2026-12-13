//
//  PageCanvas.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 13.12.2026 (v0.1.1: Übernahme fremder Striche)
//
//  Zweck: Bindet die Zeichenfläche (`PageCanvasView`) in SwiftUI ein.
//  - `CanvasProxy`: Zugang der Oberfläche zur Zeichenfläche (Rückgängig,
//    Wiederherstellen, Stiftpalette) samt beobachtbarem Zustand.
//  - `PageCanvas`: übergibt Seiteninhalt und Werkzeug an die Fläche und
//    meldet Änderungen an das Modell der Notiz.
//
//  Abhängigkeiten: SwiftUI, Observation, PencilKit, SchreibwerkKern,
//  PageCanvasView, NoteEditorModel, ToolboxStore.
//

import Observation
import PencilKit
import SchreibwerkKern
import SwiftUI

/// Zugang der Oberfläche zur Zeichenfläche.
@Observable
final class CanvasProxy {
    /// Zeichenfläche, sobald sie aufgebaut ist.
    @ObservationIgnored weak var view: PageCanvasView?
    /// `true`, wenn sich ein Schritt zurücknehmen lässt.
    private(set) var canUndo = false
    /// `true`, wenn sich ein Schritt wiederherstellen lässt.
    private(set) var canRedo = false
    /// `true`, solange die runde Stiftpalette zu sehen ist.
    var isRingShown = false
    /// Gewähltes Textfeld oder Bild.
    var selectedElement: PageElement?

    /// Liest neu, ob sich Schritte zurücknehmen und wiederherstellen lassen.
    func refresh() {
        canUndo = view?.canUndo ?? false
        canRedo = view?.canRedo ?? false
    }

    /// Nimmt den letzten Schritt zurück.
    func undo() {
        view?.undo()
        refresh()
    }

    /// Stellt den zuletzt zurückgenommenen Schritt wieder her.
    func redo() {
        view?.redo()
        refresh()
    }

    /// Fügt ein leeres Textfeld ein und beginnt die Eingabe.
    func insertText() {
        view?.insertText()
    }

    /// Fügt ein Bild ein.
    ///
    /// - Parameters:
    ///   - image: Bild.
    ///   - attachment: Dateiname des Bilds im Anhangsordner.
    func insertImage(_ image: UIImage, attachment: String) {
        view?.insertImage(image, attachment: attachment)
    }

    /// Ändert das gewählte Element.
    ///
    /// - Parameter change: Änderung am Element.
    func updateSelectedElement(_ change: (inout PageElement) -> Void) {
        view?.elementsView.updateSelected(change)
    }

    /// Beendet Eingabe und Auswahl eines Textfelds oder Bilds und schließt die runde Stiftpalette.
    func endSelection() {
        view?.elementsView.endEditing(true)
        view?.elementsView.select(nil)
        isRingShown = false
    }

    /// Löscht das gewählte Element.
    func deleteSelectedElement() {
        if let id = selectedElement?.id {
            view?.elementsView.delete(id)
        }
    }
}

/// Zeichenfläche der gezeigten Seite.
struct PageCanvas: UIViewRepresentable {
    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Zugang der Oberfläche zur Fläche.
    let proxy: CanvasProxy
    /// Lineal eingeblendet.
    let isRulerOn: Bool
    /// `true` sperrt das Zeichnen (iPhone).
    let isReadOnly: Bool
    /// `true`, solange das Raster der Seitenübersicht die Fläche verdeckt: keine Eingabe, für Bedienungshilfen unsichtbar.
    var isCovered = false

    /// Legt den Vermittler zwischen Fläche und Modell an.
    func makeCoordinator() -> Coordinator {
        Coordinator(model: model, toolbox: toolbox, proxy: proxy)
    }

    /// Baut die Zeichenfläche auf.
    func makeUIView(context: Context) -> PageCanvasView {
        let view = PageCanvasView(frame: .zero)
        view.delegate = context.coordinator
        proxy.view = view
        context.coordinator.connect(view)
        return view
    }

    /// Übergibt neu geladenen Seiteninhalt, geändertes Papier und das Werkzeug an die Fläche.
    func updateUIView(_ view: PageCanvasView, context: Context) {
        let coordinator = context.coordinator
        if let page = model.page {
            if coordinator.shownContent != model.contentVersion {
                coordinator.shownContent = model.contentVersion
                coordinator.shownPage = model.pageVersion
                view.load(pageSize: page.size.cgSize, paperStyle: page.paper.style, background: model.background, drawing: model.drawing)
                view.showElements(page.elements, images: model.images)
                proxy.refresh()
            } else if coordinator.shownPage != model.pageVersion {
                coordinator.shownPage = model.pageVersion
                view.updatePaper(pageSize: page.size.cgSize, paperStyle: page.paper.style)
                view.showElements(page.elements, images: model.images)
            }
        }
        view.apply(toolbox.state, isRulerOn: isRulerOn, isReadOnly: isReadOnly)
        view.isUserInteractionEnabled = !isCovered
        view.accessibilityElementsHidden = isCovered
        coordinator.updateSearch(on: view)
    }

    /// Vermittelt Ereignisse der Zeichenfläche an Modell und Stiftleiste.
    final class Coordinator: PageCanvasViewDelegate {
        /// Zustand der geöffneten Notiz.
        let model: NoteEditorModel
        /// Zustand der Stiftleiste.
        let toolbox: ToolboxStore
        /// Zugang der Oberfläche zur Fläche.
        let proxy: CanvasProxy
        /// Stand des Seiteninhalts, den die Fläche zeigt.
        var shownContent = -1
        /// Stand von Papier und Elementen, den die Fläche zeigt.
        var shownPage = -1
        /// Stand der Fundstellen, den die Fläche zuletzt angeordnet hat.
        var resolvedSearch = -1
        /// Stand der Fundstellen, den die Fläche zeigt.
        var shownSearch = -1
        /// Stand, zu dem die aktuelle Fundstelle zuletzt sichtbar gemacht wurde.
        var revealedSearch = 0

        /// Legt den Vermittler an.
        ///
        /// - Parameters:
        ///   - model: Zustand der geöffneten Notiz.
        ///   - toolbox: Zustand der Stiftleiste.
        ///   - proxy: Zugang der Oberfläche zur Fläche.
        init(model: NoteEditorModel, toolbox: ToolboxStore, proxy: CanvasProxy) {
            self.model = model
            self.toolbox = toolbox
            self.proxy = proxy
        }

        /// Verbindet Modell und Fläche für Striche, die ein anderes Gerät gespeichert hat.
        ///
        /// Das Modell meldet wartende fremde Striche; zusammengeführt wird
        /// in der nächsten Schreibpause, und die Fläche zeigt das Ergebnis.
        ///
        /// - Parameter view: Zeichenfläche.
        func connect(_ view: PageCanvasView) {
            let model = model
            let proxy = proxy
            model.isCanvasIdle = { [weak view] in
                view?.isIdle ?? true
            }
            model.onRemoteDrawingPending = { [weak view, weak model] in
                guard let view else {
                    model?.mergeRemoteDrawing()
                    return
                }
                view.whenIdle {
                    model?.mergeRemoteDrawing()
                }
            }
            model.onDrawingMerged = { [weak view] drawing in
                view?.adoptExternalDrawing(drawing)
                proxy.refresh()
            }
        }

        /// Bringt die Fundstellen der Suche auf die Fläche.
        ///
        /// Verarbeitung: Neue Fundstellen des Modells werden auf der Fläche
        /// angeordnet (Textfelder brauchen dafür ihren gesetzten Text) und
        /// dem Zustand gemeldet; geänderte Fundstellen werden gezeichnet;
        /// die aktuelle Fundstelle wird in den sichtbaren Ausschnitt gebracht.
        ///
        /// - Parameter view: Zeichenfläche.
        func updateSearch(on view: PageCanvasView) {
            let search = model.search
            if resolvedSearch != search.inputVersion {
                resolvedSearch = search.inputVersion
                let marks = view.resolveSearchMarks(layoutMarks: search.layoutMarks, elementRanges: search.elementRanges)
                DispatchQueue.main.async {
                    search.show(marks)
                }
            }
            if shownSearch != search.displayVersion {
                shownSearch = search.displayVersion
                view.showSearchMarks(search.marks, currentIndex: search.marks.isEmpty ? nil : search.currentIndex)
            }
            if revealedSearch != search.revealVersion {
                revealedSearch = search.revealVersion
                if let mark = search.current {
                    view.layoutIfNeeded()
                    view.reveal(mark.frame, animated: view.window != nil)
                }
            }
        }

        /// Ein Tipp auf die Seite beendet das Hervorheben der Fundstellen.
        func pageCanvasDidTap(_ view: PageCanvasView) {
            model.search.clear()
        }

        /// Gibt die geänderte Handschrift an das Modell weiter.
        func pageCanvasDrawingDidChange(_ view: PageCanvasView) {
            model.drawingChanged(view.canvas.drawing)
            DispatchQueue.main.async { [proxy] in
                proxy.refresh()
            }
        }

        /// Führt die Aktion aus, mit der die Geste am Apple Pencil belegt ist.
        func pageCanvas(_ view: PageCanvasView, didReceive gesture: PencilGestureKind) {
            let action = gesture == .doubleTap ? toolbox.state.doubleTapAction : toolbox.state.squeezeAction
            var handled = false
            toolbox.update { handled = $0.perform(action) }
            guard !handled else {
                return
            }
            switch action {
            case .showPalette:
                proxy.isRingShown.toggle()
            case .undo:
                proxy.undo()
            default:
                break
            }
        }

        /// Gibt geänderte Elemente der Seite an das Modell weiter.
        func pageCanvas(_ view: PageCanvasView, didChange elements: [PageElement]) {
            model.updateElements(elements)
        }

        /// Merkt das gewählte Element für die Oberfläche.
        func pageCanvas(_ view: PageCanvasView, didSelect element: PageElement?) {
            proxy.selectedElement = element
        }
    }
}
