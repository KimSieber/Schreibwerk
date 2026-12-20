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
    /// Schlüssel der Stiftleiste des Übens in „Zeichnen lernen“.
    nonisolated static let practiceKey = "toolbox.practice"

    /// Schlüssel des Merkers, dass der Hinweis zur Formenerkennung auf diesem Gerät gezeigt wurde.
    nonisolated static let shapeHintKey = "shapeHint.shown"
    /// Zeit, nach der der Hinweis zur Formenerkennung von selbst verschwindet.
    nonisolated(unsafe) static var shapeHintDuration: Duration = .seconds(6)

    /// `true`, solange der Hinweis zur Formenerkennung zu sehen ist.
    private(set) var isShapeHintVisible = false
    /// Wartet auf das Verschwinden des Hinweises.
    @ObservationIgnored private var shapeHintTask: Task<Void, Never>?
    /// Aktueller Zustand.
    private(set) var state: ToolboxState
    /// Einstellungen, in denen der Zustand liegt.
    private let defaults: UserDefaults

    /// Schlüssel, unter dem dieser Speicher seinen Zustand ablegt.
    private let storageKey: String

    /// Liest den gespeicherten Zustand.
    ///
    /// - Parameters:
    ///   - defaults: Einstellungen des Geräts.
    ///   - key: Schlüssel des Zustands; ohne Angabe die Stiftleiste der Notizen.
    init(defaults: UserDefaults = .standard, key: String = ToolboxStore.key) {
        self.defaults = defaults
        storageKey = key
        state = ToolboxState.decode(defaults.data(forKey: key))
    }

    /// Stiftleiste des Übens in „Zeichnen lernen“ (SW-45): ein eigener Speicher je Gerät, getrennt von den Notizen.
    ///
    /// Beim ersten Öffnen beginnt sie mit einer Kopie der Stiftleiste der Notizen und wird sofort abgelegt; danach
    /// ist sie unabhängig.
    ///
    /// - Parameter defaults: Einstellungen des Geräts.
    /// - Returns: Speicher der Stiftleiste des Übens.
    static func practice(defaults: UserDefaults = .standard) -> ToolboxStore {
        if defaults.data(forKey: practiceKey) == nil {
            let copy = ToolboxState.decode(defaults.data(forKey: key)).practiceCopy()
            defaults.set(copy.encoded(), forKey: practiceKey)
        }
        return ToolboxStore(defaults: defaults, key: practiceKey)
    }

    /// Schaltet die Formenerkennung um. Beim ersten Einschalten auf diesem Gerät erscheint einmal der Hinweis, wie sie
    /// bedient wird (SW-44); er verschwindet von selbst und kommt nie wieder.
    func toggleShapeAssist() {
        update { $0.isShapeAssistOn.toggle() }
        guard state.isShapeAssistOn, !defaults.bool(forKey: Self.shapeHintKey) else {
            if !state.isShapeAssistOn {
                hideShapeHint()
            }
            return
        }
        defaults.set(true, forKey: Self.shapeHintKey)
        isShapeHintVisible = true
        shapeHintTask?.cancel()
        shapeHintTask = Task { [weak self] in
            try? await Task.sleep(for: Self.shapeHintDuration)
            guard !Task.isCancelled else {
                return
            }
            self?.isShapeHintVisible = false
        }
    }

    /// Blendet den Hinweis zur Formenerkennung aus.
    func hideShapeHint() {
        shapeHintTask?.cancel()
        shapeHintTask = nil
        isShapeHintVisible = false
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
        defaults.set(copy.encoded(), forKey: storageKey)
    }
}
