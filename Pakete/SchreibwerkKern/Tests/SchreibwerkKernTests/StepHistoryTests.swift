//
//  StepHistoryTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//
//  Zweck: Prüft die Rückgängig-Folge der Flächen.
//
//  Abhängigkeiten: Testing, SchreibwerkKern.
//

import Testing
@testable import SchreibwerkKern

@Suite("Fläche: Rückgängig-Folge")
struct StepHistoryTests {
    @Test("Zurücknehmen und Wiederherstellen in der richtigen Reihenfolge")
    func undoRedo() {
        var history = StepHistory<String>()
        #expect(!history.canUndo && !history.canRedo)
        #expect(history.undo() == nil)
        #expect(history.redo() == nil)
        history.record("a")
        history.record("b")
        history.record("c")
        #expect(history.canUndo && !history.canRedo)
        let third = history.undo()
        let second = history.undo()
        #expect(third == "c" && second == "b")
        #expect(history.canRedo)
        #expect(history.allSteps == ["a", "c", "b"])
        let again = history.redo()
        #expect(again == "b", "der zuletzt zurückgenommene Schritt kommt zuerst wieder")
        #expect(history.undoSteps == ["a", "b"] && history.redoSteps == ["c"])
    }

    @Test("Ein neuer Schritt verwirft, was zurückgenommen war; die Folge ist begrenzt")
    func recordAndLimit() {
        var history = StepHistory<Int>(limit: 3)
        for step in 1...3 {
            history.record(step)
        }
        _ = history.undo()
        history.record(9)
        #expect(history.undoSteps == [1, 2, 9])
        #expect(!history.canRedo, "3 lässt sich nicht mehr wiederherstellen")
        history.record(10)
        history.record(11)
        #expect(history.undoSteps == [9, 10, 11], "die ältesten Schritte fallen weg")
        #expect(StepHistory<Int>(limit: 0).limit == 1)
        var other = history
        other.clear()
        #expect(!other.canUndo && !other.canRedo && other.allSteps.isEmpty)
        #expect(other != history)
    }

    @Test("Der jüngste Schritt lässt sich ersetzen oder herausnehmen; Zurückgenommenes bleibt")
    func replaceLast() {
        var history = StepHistory<String>()
        let nothing = history.replaceLast("x")
        #expect(!nothing && !history.canUndo)
        history.record("a")
        history.record("b")
        history.record("c")
        _ = history.undo()
        let replaced = history.replaceLast("b2")
        #expect(replaced && history.undoSteps == ["a", "b2"] && history.redoSteps == ["c"])
        let dropped = history.replaceLast(nil)
        #expect(dropped && history.undoSteps == ["a"] && history.redoSteps == ["c"])
    }
}
