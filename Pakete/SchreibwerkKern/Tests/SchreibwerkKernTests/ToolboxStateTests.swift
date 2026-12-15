//
//  ToolboxStateTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Prüft den Zustand der Stiftleiste und die Erkennung des ruhig
//  gehaltenen Stifts.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Stiftleiste")
struct ToolboxStateTests {
    @Test("Ausgangszustand und Standardwerte der Stiftarten")
    func standard() {
        let state = ToolboxState.standard()
        #expect(state.pens.map(\.kind) == [.fountainPen, .fineliner, .pencil, .highlighter])
        #expect(state.selectedPen.kind == .fountainPen)
        #expect(state.activeTool == .pen)
        #expect(state.colors == ToolboxState.defaultColors)
        for kind in PenKind.allCases {
            #expect((0...1).contains(kind.defaultWidth))
            #expect(kind.defaultColorHex.hasPrefix("#"))
            #expect(kind.id == kind.rawValue)
        }
        #expect(PenPreset(kind: .pencil, width: 7).width == 1)
        #expect(PenPreset(kind: .pencil, width: -1).width == 0)
        #expect(PenPreset(kind: .pencil, colorHex: "#FFFFFF").colorHex == "#FFFFFF")
        #expect(EraserMode.allCases.map(\.id) == ["stroke", "pixel"])
        #expect(PencilGestureAction.allCases.count == 5)
        #expect(PencilGestureAction.undo.id == "undo")
    }

    @Test("Werkzeug wählen, voriges Werkzeug, Radierer umschalten")
    func tools() {
        var state = ToolboxState.standard()
        state.select(.pen)
        #expect(state.previousTool == .eraser)
        state.select(.lasso)
        #expect(state.activeTool == .lasso)
        #expect(state.previousTool == .pen)
        state.switchToPrevious()
        #expect(state.activeTool == .pen)
        state.toggleEraser()
        #expect(state.activeTool == .eraser)
        state.toggleEraser()
        #expect(state.activeTool == .pen)
        state.select(.elements)
        state.toggleEraser()
        #expect(state.activeTool == .eraser)
        state.selectPen(state.pens[2].id)
        #expect(state.activeTool == .pen)
        #expect(state.selectedPen.kind == .pencil)
        state.selectPen(UUID())
        #expect(state.selectedPen.kind == .pencil)
    }

    @Test("Aktionen der Pencil-Gesten")
    func gestures() {
        var state = ToolboxState.standard()
        let erased = state.perform(.switchEraser)
        #expect(erased)
        #expect(state.activeTool == .eraser)
        let switched = state.perform(.switchPrevious)
        #expect(switched)
        #expect(state.activeTool == .pen)
        let palette = state.perform(.showPalette)
        let undo = state.perform(.undo)
        let nothing = state.perform(.none)
        #expect(!palette && !undo && !nothing)
        #expect(state.activeTool == .pen)
    }

    @Test("Stifte hinzufügen, ändern, verschieben, entfernen")
    func pens() {
        var state = ToolboxState.standard()
        let added = state.addPen(kind: .watercolor)
        #expect(added?.kind == .watercolor)
        #expect(state.selectedPenID == added?.id)
        state.updateSelectedPen(kind: .crayon, colorHex: "#abcdef", width: 2)
        #expect(state.selectedPen.kind == .crayon)
        #expect(state.selectedPen.colorHex == "#abcdef")
        #expect(state.selectedPen.width == 1)
        #expect(state.colors.first == "#ABCDEF")
        #expect(state.colors.count == ToolboxState.maximumColors)
        state.updateSelectedPen()
        #expect(state.selectedPen.kind == .crayon)

        state.movePen(from: 4, to: 0)
        #expect(state.pens[0].id == added?.id)
        state.movePen(from: 0, to: 0)
        state.movePen(from: 9, to: 0)
        state.movePen(from: 0, to: 9)
        #expect(state.pens[0].id == added?.id)

        state.removePen(UUID())
        #expect(state.pens.count == 5)
        if let id = added?.id {
            state.removePen(id)
        }
        #expect(state.pens.count == 4)
        #expect(state.selectedPen.kind == .fountainPen)
        let last = state.pens[3].id
        state.selectPen(last)
        state.removePen(last)
        #expect(state.selectedPenID == state.pens[2].id)
        state.removePen(state.pens[0].id)
        state.removePen(state.pens[0].id)
        #expect(state.pens.count == 1)
        state.removePen(state.pens[0].id)
        #expect(state.pens.count == 1)

        for _ in 0..<20 {
            state.addPen(kind: .ballpoint)
        }
        #expect(state.pens.count == ToolboxState.maximumPens)
        var orphan = state
        orphan.selectedPenID = UUID()
        orphan.updateSelectedPen(width: 0.5)
        #expect(orphan.selectedPen == orphan.pens[0])
    }

    @Test("Farbspeicher: neue Farbe nach vorn, vorhandene bleibt, Größe begrenzt")
    func colors() {
        var state = ToolboxState.standard()
        state.rememberColor("#111111")
        #expect(state.colors == ToolboxState.defaultColors)
        state.rememberColor("#123456")
        #expect(state.colors.first == "#123456")
        #expect(state.colors.count == ToolboxState.maximumColors)
        #expect(!state.colors.contains("#7F77DD"))
    }

    @Test("Farbspeicher: eine Farbe durch eine andere ersetzen; Stifte behalten ihre Farbe")
    func replaceColor() {
        var state = ToolboxState.standard()
        let pen = state.selectedPen
        let penSlot = state.colors.firstIndex(of: pen.colorHex.uppercased())
        let replaced = state.replaceColor(at: 2, with: "#abcdef")
        #expect(replaced == "#ABCDEF")
        #expect(state.colors[2] == "#ABCDEF")
        #expect(state.colors.count == ToolboxState.defaultColors.count, "der Speicher wächst nicht")
        #expect(state.selectedPen.colorHex == pen.colorHex, "ein Stift behält seine Farbe, auch wenn sie nicht mehr im Speicher steht")
        #expect(penSlot == 2, "der gewählte Füller trägt die dritte Farbe des Speichers")

        // Steht die neue Farbe schon im Speicher, bleibt er, wie er ist.
        let before = state.colors
        let known = state.replaceColor(at: 5, with: before[0].lowercased())
        #expect(known == before[0])
        #expect(state.colors == before)
        // Dieselbe Farbe am selben Platz ändert nichts; ein Platz außerhalb auch nicht.
        #expect(state.replaceColor(at: 2, with: "#ABCDEF") == "#ABCDEF")
        #expect(state.replaceColor(at: 99, with: "#000001") == nil)
        #expect(state.replaceColor(at: -1, with: "#000001") == nil)
        #expect(state.colors == before)
    }

    @Test("Speichern und Lesen, Reparatur unvollständiger Daten")
    func persistence() throws {
        var state = ToolboxState.standard()
        state.addPen(kind: .calligraphy)
        state.isShapeAssistOn = false
        state.doubleTapAction = .undo
        #expect(ToolboxState.decode(state.encoded()) == state)
        #expect(ToolboxState.decode(nil).pens.count == 4)
        #expect(ToolboxState.decode(Data("kaputt".utf8)).pens.count == 4)

        var broken = state
        broken.pens = []
        broken.colors = []
        broken.eraserWidth = 9
        let repaired = ToolboxState.decode(broken.encoded())
        #expect(repaired.pens.count == 4)
        #expect(repaired.selectedPenID == repaired.pens[0].id)
        #expect(repaired.colors == ToolboxState.defaultColors)
        #expect(repaired.eraserWidth == 1)

        var crowded = state
        crowded.pens = (0..<20).map { _ in PenPreset(kind: .pencil) }
        let trimmed = ToolboxState.decode(crowded.encoded())
        #expect(trimmed.pens.count == ToolboxState.maximumPens)
        #expect(trimmed.selectedPenID == trimmed.pens[0].id)
    }

    @Test("Ruhig gehaltener Stift am Strichende")
    func holdTracker() {
        var tracker = HoldTracker()
        let withoutTouch = tracker.ended(time: 5)
        #expect(!withoutTouch)
        tracker.began(at: .zero, time: 0)
        tracker.moved(to: CGPoint(x: 50, y: 0), time: 0.2)
        tracker.moved(to: CGPoint(x: 51, y: 1), time: 0.5)
        let held = tracker.ended(time: 0.2 + HoldTracker.requiredHold)
        #expect(held)
        tracker.began(at: .zero, time: 1)
        tracker.moved(to: CGPoint(x: 50, y: 0), time: 1.2)
        let quick = tracker.ended(time: 1.3)
        #expect(!quick)
        var fresh = HoldTracker()
        fresh.moved(to: CGPoint(x: 5, y: 5), time: 2)
        let late = fresh.ended(time: 3)
        #expect(late)
        #expect(HoldTracker() == HoldTracker())
    }
}
