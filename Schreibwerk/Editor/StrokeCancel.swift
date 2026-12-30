//
//  StrokeCancel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-92)
//
//  Zweck: Der eine Weg, eine laufende Geste oder einen begonnenen Strich
//  abzubrechen, ohne dass etwas davon übrig bleibt – für Notizblatt,
//  Whiteboard, Mindmap, Schreibstreifen der Lupe, Notizzettel und die
//  Formenerkennung.
//
//  PencilKit nennt nur eine Zeichengeste (`drawingGestureRecognizer`),
//  führt auf derselben Ansicht aber eine zweite gleicher Art. Beide
//  bekommen die Berührung; wer nur die genannte abbricht, lässt die zweite
//  weiterzeichnen. Diese Annahme steht nur hier; StrokeCancelTests schlägt
//  an, wenn eine Systemversion sie ändert.
//
//  Abhängigkeiten: PencilKit, UIKit.
//

import PencilKit
import UIKit

extension UIGestureRecognizer {
    /// Bricht die laufende Geste ab; sie ist danach bereit für die nächste Berührung. Eine gesperrte Geste bleibt gesperrt.
    func cancelCurrent() {
        guard isEnabled else {
            return
        }
        // UIKit bricht eine Geste ab, sobald sie gesperrt wird.
        isEnabled = false
        isEnabled = true
    }
}

extension PKCanvasView {
    /// Alle Zeichengesten der Fläche: die von PencilKit genannte und jede weitere gleicher Art auf derselben Ansicht.
    var drawingRecognizers: [UIGestureRecognizer] {
        let known = drawingGestureRecognizer
        let others = known.view?.gestureRecognizers?.filter { $0 !== known && type(of: $0) == type(of: known) } ?? []
        return [known] + others
    }

    /// Bricht einen begonnenen Strich ab, ohne dass etwas davon übrig bleibt.
    func cancelDrawing() {
        drawingRecognizers.forEach { $0.cancelCurrent() }
    }

    /// Bricht einen begonnenen Strich und ein begonnenes Rollen ab.
    func cancelInput() {
        cancelDrawing()
        panGestureRecognizer.cancelCurrent()
    }
}
