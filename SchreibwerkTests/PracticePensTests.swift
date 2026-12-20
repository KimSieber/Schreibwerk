//
//  PracticePensTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 20.12.2026 (v0.4.4)
//
//  Zweck: Prüft die Stiftauswahl beim Üben in „Zeichnen lernen“ (SW-45):
//  eigener Speicher je Gerät, der mit einer Kopie der Stiftleiste der
//  Notizen beginnt und danach unabhängig ist – in beide Richtungen;
//  Aufteilung der Leiste; Rückgängig-Folge je Übungsart samt „Leeren“;
//  Gesten am Apple Pencil; Bausteine der Oberfläche.
//
//  Abhängigkeiten: Testing, SwiftUI, PencilKit, SchreibwerkKern, Schreibwerk
//  (TestSupport).
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
@testable import Schreibwerk

/// Übung für Tests: zwei Übungsarten mit je einer Zeichnung.
@MainActor
final class PracticeFake: PracticeSession {
    /// Gewählte Übungsart.
    var mode = "a"
    /// Zeichnungen je Übungsart.
    var drawings: [String: PKDrawing] = [:]

    /// Zeichnung der gewählten Übungsart.
    var drawing: PKDrawing {
        get { drawings[mode] ?? PKDrawing() }
        set { drawings[mode] = newValue }
    }

    /// Kennung der gewählten Übungsart.
    var historyKey: String {
        mode
    }
}

@Suite("Stiftleiste beim Üben")
@MainActor
struct PracticePensTests {
    /// Waagerechter Strich.
    ///
    /// - Parameter y: Höhe des Strichs.
    /// - Returns: Strich von links nach rechts.
    private func line(_ y: CGFloat) -> PKStroke {
        Support.stroke([CGPoint(x: 10, y: y), CGPoint(x: 100, y: y)])
    }

    @Test("Erstes Öffnen: Kopie der Stiftleiste der Notizen; danach ändert keine Seite die andere – Stifte, Reihenfolge, Auswahl, Farben")
    func separateStores() {
        let defaults = Support.defaults()
        let notes = ToolboxStore(defaults: defaults)
        notes.update { state in
            _ = state.addPen(kind: .crayon)
            state.rememberColor("#123456")
            state.isFingerDrawingOn = false
            state.select(.lasso)
        }
        #expect(defaults.data(forKey: ToolboxStore.practiceKey) == nil)
        let practice = ToolboxStore.practice(defaults: defaults)
        #expect(defaults.data(forKey: ToolboxStore.practiceKey) != nil, "die Kopie wird sofort abgelegt")
        #expect(practice.state.pens == notes.state.pens && practice.state.selectedPenID == notes.state.selectedPenID)
        #expect(practice.state.colors == notes.state.colors)
        #expect(practice.state.activeTool == .pen && practice.state.isFingerDrawingOn)

        // Änderungen beim Üben: Die Notizen bleiben.
        let before = notes.state
        practice.update { state in
            _ = state.addPen(kind: .highlighter)
            state.movePen(from: 0, to: 2)
            state.updateSelectedPen(colorHex: "#FF00FF", width: 0.9)
            state.rememberColor("#FF00FF")
            state.select(.eraser)
        }
        #expect(ToolboxStore(defaults: defaults).state == before, "Üben verändert die Stiftleiste der Notizen nicht")
        #expect(notes.state == before)

        // Änderungen in den Notizen: Das Üben bleibt.
        let practised = practice.state
        notes.update { state in
            state.removePen(state.pens[0].id)
            state.rememberColor("#00FF00")
            state.selectPen(state.pens[0].id)
        }
        #expect(ToolboxStore.practice(defaults: defaults).state == practised, "die Notizen verändern die Stiftleiste des Übens nicht")
        #expect(practised.pens.count == before.pens.count + 1 && practised.colors.contains("#FF00FF") && !practised.colors.contains("#00FF00"))
        #expect(!ToolboxStore(defaults: defaults).state.colors.contains("#FF00FF"))

        // Der Hinweis zur Formenerkennung gehört zum Gerät, nicht zu einer Leiste; ein frischer Teststart vergisst das Üben.
        _ = StorageLocationResolver.resolve(arguments: ["-UITestStorage", "fresh"], defaults: defaults)
        #expect(defaults.data(forKey: ToolboxStore.practiceKey) == nil)
    }

    @Test("Aufteilung: Radierer, Finger, Lineal, Schnellauswahl; auf dem iPhone ohne „Mit dem Finger zeichnen“, dort zeichnet immer der Finger")
    func layout() {
        let pad = PracticePens(defaults: Support.defaults(), isFingerOnly: false)
        #expect(pad.items == [.eraser, .finger, .ruler, .ring])
        #expect(pad.layout.visible == pad.items && pad.layout.overflow.isEmpty)
        pad.width = 200
        #expect(pad.layout.visible == [.eraser] && pad.layout.overflow == [.finger, .ruler, .ring])
        #expect(pad.allowsFinger)
        pad.toolbox.update { $0.isFingerDrawingOn = false }
        #expect(!pad.allowsFinger)

        let phone = PracticePens(defaults: Support.defaults(), isFingerOnly: true)
        #expect(phone.items == [.eraser, .ruler, .ring])
        phone.toolbox.update { $0.isFingerDrawingOn = false }
        #expect(phone.allowsFinger)
        #expect(PenToolbar.layout(penCount: 3, width: 2000, items: [.eraser, .ring]).visible == [.eraser, .ring])
    }

    @Test("Rückgängig-Folge: je Übungsart eine eigene; „Leeren“ ist ein Schritt; zurückgeholt wird eine neu aufgebaute Zeichnung")
    func history() {
        let pens = PracticePens(defaults: Support.defaults(), isFingerOnly: false)
        #expect(!pens.canUndo && !pens.canRedo)
        pens.commit(PKDrawing(strokes: [line(10)]))
        pens.undo()
        pens.redo()
        pens.clear()
        #expect(!pens.canUndo, "ohne Übung geschieht nichts")

        let session = PracticeFake()
        pens.session = session
        #expect(pens.proxy.undoing === pens)
        pens.commit(PKDrawing(strokes: [line(10)]))
        pens.commit(PKDrawing(strokes: [line(10), line(20)]))
        pens.commit(session.drawing)
        #expect(session.drawing.strokes.count == 2 && pens.canUndo && pens.proxy.canUndo && !pens.canRedo)
        pens.clear()
        #expect(session.drawing.strokes.isEmpty)
        pens.undo()
        #expect(session.drawing.strokes.count == 2, "„Leeren“ lässt sich zurücknehmen")
        pens.proxy.undo()
        #expect(session.drawing.strokes.count == 1 && pens.proxy.canRedo)
        pens.proxy.redo()
        #expect(session.drawing.strokes.count == 2)
        pens.redo()
        #expect(session.drawing.strokes.isEmpty && !pens.canRedo)
        pens.redo()
        #expect(session.drawing.strokes.isEmpty)

        // Andere Übungsart: eigene Folge; die erste bleibt erhalten.
        session.mode = "b"
        pens.proxy.refresh()
        #expect(!pens.canUndo && !pens.proxy.canUndo)
        pens.commit(PKDrawing(strokes: [line(30)]))
        pens.undo()
        #expect(session.drawing.strokes.isEmpty && !pens.canUndo && pens.canRedo)
        pens.undo()
        session.mode = "a"
        #expect(pens.canUndo && session.drawing.strokes.isEmpty)
        pens.undo()
        #expect(session.drawing.strokes.count == 2)
    }

    @Test("Gesten am Apple Pencil: Belegung des Geräts; Radierer wechseln, Palette zeigen, Rückgängig")
    func pencilGestures() {
        let defaults = Support.defaults()
        let notes = ToolboxStore(defaults: defaults)
        notes.update { state in
            state.doubleTapAction = .switchEraser
            state.squeezeAction = .showPalette
        }
        let pens = PracticePens(defaults: defaults, isFingerOnly: false)
        let session = PracticeFake()
        pens.session = session
        pens.perform(.doubleTap)
        #expect(pens.toolbox.state.activeTool == .eraser && notes.state.activeTool == .pen, "gewechselt wird in der Leiste des Übens")
        pens.perform(.doubleTap)
        #expect(pens.toolbox.state.activeTool == .pen)
        pens.perform(.squeeze)
        #expect(pens.proxy.isRingShown)
        pens.perform(.squeeze)
        #expect(!pens.proxy.isRingShown)

        // Die Belegung wird später in den Einstellungen geändert: Sie gilt auch beim Üben.
        notes.update { state in
            state.doubleTapAction = .undo
            state.squeezeAction = .none
        }
        pens.commit(PKDrawing(strokes: [line(10)]))
        pens.perform(.doubleTap)
        #expect(session.drawing.strokes.isEmpty)
        pens.perform(.squeeze)
        #expect(!pens.proxy.isRingShown && pens.toolbox.state.activeTool == .pen)

        let coordinator = SketchPad.Coordinator(pens: pens)
        notes.update { $0.doubleTapAction = .switchPrevious }
        coordinator.pens.perform(.doubleTap)
        #expect(pens.toolbox.state.activeTool == .eraser, "das vorige Werkzeug ist beim Üben Stift oder Radierer")
    }

    @Test("Bausteine: Stiftleiste über der Übung, Stiftpalette, Rückgängig-Knöpfe, Einträge im Menü „Mehr“")
    func views() async throws {
        let pens = PracticePens(defaults: Support.defaults(), isFingerOnly: false)
        let session = PracticeFake()
        pens.session = session
        pens.commit(PKDrawing(strokes: [line(10)]))
        for width in [CGFloat(900), 360] {
            await Support.renderAndWait(
                PracticePenHost(pens: pens, modeKey: session.mode) {
                    VStack {
                        PracticeUndoButtons(pens: pens)
                        Menu("Mehr") {
                            PenToolbarOverflow(toolbox: pens.toolbox, proxy: pens.proxy, isRulerOn: Bindable(pens).isRulerOn, items: pens.layout.overflow)
                        }
                    }
                },
                size: CGSize(width: width, height: 700), milliseconds: 200
            )
        }
        #expect(pens.width <= 360, "die Leiste kennt ihre Breite")
        #expect(!pens.layout.overflow.isEmpty)
        pens.proxy.toggleRing()
        await Support.renderAndWait(PracticePenHost(pens: pens, modeKey: session.mode) { Color.clear }, size: CGSize(width: 900, height: 700), milliseconds: 200)
        #expect(pens.proxy.isRingShown)
    }
}
