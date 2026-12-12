//
//  ToolboxStore.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Hält den Zustand der Stiftleiste für die Oberfläche und
//  speichert jede Änderung in den Einstellungen des Geräts.
//
//  Abhängigkeiten: Foundation, Observation, SchreibwerkKern.
//

import Foundation
import Observation
import SchreibwerkKern

/// Zustand der Stiftleiste mit Speicherung je Gerät.
@Observable
final class ToolboxStore {
    /// Schlüssel in den Einstellungen; ohne Bindung an den Hauptakteur, damit ihn auch die Ablage-Auflösung lesen kann.
    nonisolated static let key = "toolbox.state"

    /// Aktueller Zustand.
    private(set) var state: ToolboxState
    /// Einstellungen, in denen der Zustand liegt.
    private let defaults: UserDefaults

    /// Liest den gespeicherten Zustand.
    ///
    /// - Parameter defaults: Einstellungen des Geräts.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        state = ToolboxState.decode(defaults.data(forKey: Self.key))
    }

    /// Ändert den Zustand und speichert ihn.
    ///
    /// - Parameter change: Änderung am Zustand.
    func update(_ change: (inout ToolboxState) -> Void) {
        var copy = state
        change(&copy)
        guard copy != state else {
            return
        }
        state = copy
        defaults.set(copy.encoded(), forKey: Self.key)
    }
}
