//
//  SnapshotHistory.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 20.12.2026 (v0.4.4)
//
//  Zweck: Rückgängig-Folge aus ganzen Ständen. Vor jeder Änderung wird der
//  bisherige Stand abgelegt; „Rückgängig“ gibt ihn zurück und merkt sich
//  den jetzigen für „Wiederholen“. Gebraucht für das Zeichenfeld beim Üben
//  in „Zeichnen lernen“ (SW-45): Dort wird die Zeichnung auch vom Programm
//  gesetzt („Leeren“, Wechsel der Übungsart), und die Folge von PencilKit
//  brächte danach Zurückgenommenes wieder (vgl. SW-47).
//
//  Abgrenzung: Rückgängig-Folge der Fläche mit Kacheln → StepHistory.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Rückgängig-Folge aus ganzen Ständen eines Werts.
public struct SnapshotHistory<Value: Equatable>: Equatable {
    /// Höchstzahl der Schritte, die sich zurücknehmen lassen; ältere fallen weg.
    public static var limit: Int { 100 }

    /// Stände, zu denen „Rückgängig“ zurückkehrt; der jüngste steht hinten.
    public private(set) var undoValues: [Value] = []
    /// Stände, zu denen „Wiederholen“ zurückkehrt; der nächste steht hinten.
    public private(set) var redoValues: [Value] = []

    /// Legt eine leere Folge an.
    public init() {}

    /// `true`, wenn sich ein Schritt zurücknehmen lässt.
    public var canUndo: Bool {
        !undoValues.isEmpty
    }

    /// `true`, wenn sich ein Schritt wiederherstellen lässt.
    public var canRedo: Bool {
        !redoValues.isEmpty
    }

    /// Merkt den Stand vor einer Änderung des Nutzers. Was sich wiederherstellen ließ, verfällt.
    ///
    /// - Parameter previous: Stand vor der Änderung.
    public mutating func record(_ previous: Value) {
        undoValues.append(previous)
        if undoValues.count > Self.limit {
            undoValues.removeFirst(undoValues.count - Self.limit)
        }
        redoValues.removeAll()
    }

    /// Nimmt den letzten Schritt zurück.
    ///
    /// - Parameter current: jetziger Stand; er lässt sich danach wiederherstellen.
    /// - Returns: Stand vor dem letzten Schritt oder `nil`, wenn es keinen gibt.
    public mutating func undo(from current: Value) -> Value? {
        guard let previous = undoValues.popLast() else {
            return nil
        }
        redoValues.append(current)
        return previous
    }

    /// Stellt den zuletzt zurückgenommenen Schritt wieder her.
    ///
    /// - Parameter current: jetziger Stand; er lässt sich danach wieder zurücknehmen.
    /// - Returns: wiederhergestellter Stand oder `nil`, wenn es keinen gibt.
    public mutating func redo(from current: Value) -> Value? {
        guard let next = redoValues.popLast() else {
            return nil
        }
        undoValues.append(current)
        return next
    }
}

extension SnapshotHistory: Sendable where Value: Sendable {}
