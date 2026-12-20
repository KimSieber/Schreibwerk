//
//  SnapshotHistoryTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 20.12.2026 (v0.4.4)
//
//  Zweck: Prüft die Rückgängig-Folge aus ganzen Ständen (Zeichenfeld beim
//  Üben, SW-45) und die Aufteilung der Stiftleiste des Übens.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Rückgängig-Folge aus Ständen")
struct SnapshotHistoryTests {
    @Test("Zurücknehmen und Wiederherstellen in der Reihenfolge der Änderungen")
    func undoRedo() {
        var history = SnapshotHistory<String>()
        #expect(!history.canUndo && !history.canRedo)
        #expect(history.undo(from: "a") == nil && history.redo(from: "a") == nil)
        history.record("")
        history.record("a")
        #expect(history.canUndo && history.undoValues == ["", "a"])
        let first = history.undo(from: "ab")
        #expect(first == "a" && history.canRedo && history.redoValues == ["ab"])
        let second = history.undo(from: "a")
        #expect(second == "" && !history.canUndo)
        let again = history.redo(from: "")
        #expect(again == "a" && history.canUndo && history.canRedo)
        let last = history.redo(from: "a")
        #expect(last == "ab" && !history.canRedo && history.undoValues == ["", "a"])
    }

    @Test("Eine neue Änderung verwirft, was sich wiederherstellen ließ; die Folge ist begrenzt")
    func recordClearsRedo() {
        var history = SnapshotHistory<Int>()
        history.record(1)
        _ = history.undo(from: 2)
        #expect(history.canRedo)
        history.record(1)
        #expect(!history.canRedo && history.undoValues == [1])
        for value in 0..<(SnapshotHistory<Int>.limit + 20) {
            history.record(value)
        }
        #expect(history.undoValues.count == SnapshotHistory<Int>.limit)
        #expect(history.undoValues.last == SnapshotHistory<Int>.limit + 19, "die jüngsten Schritte bleiben")
        #expect(history == history)
    }

    @Test("Stiftleiste des Übens: nur Radierer, Finger, Lineal und Schnellauswahl; gekürzt wird von rechts")
    func practiceLayout() {
        let metrics = ToolbarMetrics(button: 40, gap: 4, separator: 9, margins: 64)
        #expect(PenBarItem.practice == [.eraser, .finger, .ruler, .ring])
        let wide = ToolbarLayout.fit(penCount: 3, width: 2000, items: PenBarItem.practice, metrics: metrics)
        #expect(wide.visible == [.eraser, .finger, .ruler, .ring] && wide.overflow.isEmpty)
        let needed = ToolbarLayout.width(penCount: 3, items: PenBarItem.practice, metrics: metrics)
        let narrower = ToolbarLayout.fit(penCount: 3, width: needed - 1, items: PenBarItem.practice, metrics: metrics)
        #expect(narrower.visible == [.eraser, .finger, .ruler] && narrower.overflow == [.ring])
        let narrow = ToolbarLayout.fit(penCount: 3, width: 100, items: PenBarItem.practice, metrics: metrics)
        #expect(narrow.visible == [.eraser], "der Radierer verlässt die Leiste nie")
        #expect(narrow.overflow == [.finger, .ruler, .ring])
        // Ohne Stift am Gerät (iPhone) entfällt „Mit dem Finger zeichnen“.
        let phone = ToolbarLayout.fit(penCount: 3, width: 2000, items: PenBarItem.practice.filter { $0 != .finger }, metrics: metrics)
        #expect(phone.visible == [.eraser, .ruler, .ring])
        // Die Leiste der Notizen bleibt, wie sie war.
        let notes = ToolbarLayout.fit(penCount: 3, width: 2000, hasLens: true, metrics: metrics)
        #expect(notes.visible == PenBarItem.allCases)
        #expect(ToolbarLayout.fit(penCount: 3, width: 2000, hasLens: false, metrics: metrics).visible.contains(.lens) == false)
    }

    @Test("Kopie der Stiftleiste für das Üben: Stifte, Auswahl und Farben bleiben; es gibt nur Stift und Radierer, der Finger zeichnet")
    func practiceCopy() {
        var notes = ToolboxState.standard()
        _ = notes.addPen(kind: .crayon)
        notes.rememberColor("#123456")
        notes.isFingerDrawingOn = false
        notes.select(.lasso)
        let copy = notes.practiceCopy()
        #expect(copy.pens == notes.pens && copy.selectedPenID == notes.selectedPenID && copy.colors == notes.colors)
        #expect(copy.activeTool == .pen && copy.previousTool == .eraser)
        #expect(copy.isFingerDrawingOn)
        #expect(copy.eraserMode == notes.eraserMode && copy.eraserWidth == notes.eraserWidth)

        notes.select(.eraser)
        let erasing = notes.practiceCopy()
        #expect(erasing.activeTool == .eraser && erasing.previousTool == .pen)
        notes.select(.elements)
        #expect(notes.practiceCopy().activeTool == .pen)
    }
}
