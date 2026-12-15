//
//  StepHistory.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 15.12.2026 (v0.2.5: jüngsten Schritt ersetzen oder herausnehmen)
//
//  Zweck: Rückgängig-Folge einer Fläche. Eine Fläche lädt und entlädt
//  Kacheln, während geschrieben wird; die Folge führt deshalb eigene
//  Schritte (was kam hinzu, was fiel weg) statt ganzer Zustände. Was ein
//  Schritt enthält, bestimmt die App – der Kern verwaltet nur die Folge.
//
//  Abhängigkeiten: keine.
//

/// Folge von Schritten, die sich zurücknehmen und wiederherstellen lassen.
public struct StepHistory<Step> {
    /// Größte Zahl gemerkter Schritte; ältere fallen weg.
    public let limit: Int
    /// Schritte, die sich zurücknehmen lassen; der jüngste steht am Ende.
    public private(set) var undoSteps: [Step] = []
    /// Zurückgenommene Schritte, die sich wiederherstellen lassen; der zuletzt zurückgenommene steht am Ende.
    public private(set) var redoSteps: [Step] = []

    /// Legt eine leere Folge an.
    ///
    /// - Parameter limit: größte Zahl gemerkter Schritte (mindestens 1).
    public init(limit: Int = 100) {
        self.limit = max(limit, 1)
    }

    /// `true`, wenn sich ein Schritt zurücknehmen lässt.
    public var canUndo: Bool {
        !undoSteps.isEmpty
    }

    /// `true`, wenn sich ein Schritt wiederherstellen lässt.
    public var canRedo: Bool {
        !redoSteps.isEmpty
    }

    /// Alle Schritte der Folge – für alles, was an gemerkten Schritten hängt (z. B. Kacheln, die geladen bleiben müssen).
    public var allSteps: [Step] {
        undoSteps + redoSteps
    }

    /// Merkt einen neuen Schritt. Was zurückgenommen war, lässt sich danach nicht mehr wiederherstellen.
    ///
    /// - Parameter step: Schritt.
    public mutating func record(_ step: Step) {
        undoSteps.append(step)
        if undoSteps.count > limit {
            undoSteps.removeFirst(undoSteps.count - limit)
        }
        redoSteps.removeAll()
    }

    /// Nimmt den jüngsten Schritt aus der Folge, um ihn zurückzunehmen.
    ///
    /// - Returns: Schritt oder `nil`, wenn es keinen gibt.
    public mutating func undo() -> Step? {
        guard let step = undoSteps.popLast() else {
            return nil
        }
        redoSteps.append(step)
        return step
    }

    /// Nimmt den zuletzt zurückgenommenen Schritt, um ihn wiederherzustellen.
    ///
    /// - Returns: Schritt oder `nil`, wenn es keinen gibt.
    public mutating func redo() -> Step? {
        guard let step = redoSteps.popLast() else {
            return nil
        }
        undoSteps.append(step)
        return step
    }

    /// Ersetzt den jüngsten Schritt, der sich zurücknehmen lässt, oder nimmt ihn aus der Folge –
    /// für eine Änderung, die mit der vorigen zusammen ein Schritt sein soll oder sie aufhebt.
    ///
    /// - Parameter step: Schritt, der an die Stelle des jüngsten tritt; `nil` nimmt den jüngsten heraus.
    /// - Returns: `true`, wenn es einen jüngsten Schritt gab.
    @discardableResult
    public mutating func replaceLast(_ step: Step?) -> Bool {
        guard !undoSteps.isEmpty else {
            return false
        }
        undoSteps.removeLast()
        if let step {
            undoSteps.append(step)
        }
        return true
    }

    /// Verwirft alle Schritte.
    public mutating func clear() {
        undoSteps.removeAll()
        redoSteps.removeAll()
    }
}

extension StepHistory: Sendable where Step: Sendable {}
extension StepHistory: Equatable where Step: Equatable {}
