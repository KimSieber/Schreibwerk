//
//  SidebarState.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.4)
//
//  Zweck: Sichtbarkeit der Seitenleiste der Bibliothek als beobachtbarer
//  Zustand, den Bibliothek und Editor gemeinsam lesen und setzen. Der
//  Editor blendet die Seitenleiste aus, wenn die Leiste der
//  Seitenübersicht erscheint, und nimmt seine Leiste zurück, solange die
//  Seitenleiste zu sehen ist.
//
//  Abgrenzung: Eine durchgereichte Bindung genügt nicht – im Ziel einer
//  Navigation liefert sie den Stand, der beim Öffnen galt.
//
//  Abhängigkeiten: SwiftUI, Observation.
//

import Observation
import SwiftUI

/// Sichtbarkeit der Seitenleiste der Bibliothek.
@Observable
final class SidebarState {
    /// Spalten, die die zweispaltige Ansicht zeigt.
    var visibility = NavigationSplitViewVisibility.automatic

    /// `true`, wenn nur die rechte Spalte zu sehen ist.
    var isHidden: Bool {
        Self.isHidden(visibility)
    }

    /// Legt den Zustand an.
    ///
    /// - Parameter isHidden: `true`, wenn schon beim Start ein Dokument offen ist; sonst entscheidet die Ansicht selbst über ihre Spalten.
    init(isHidden: Bool = false) {
        visibility = isHidden ? .detailOnly : .automatic
    }

    /// Entscheidet, ob bei einer Sichtbarkeit nur die rechte Spalte zu sehen ist.
    ///
    /// - Parameter visibility: Spalten der zweispaltigen Ansicht.
    /// - Returns: `true` nur bei „nur Inhalt“; die Vorgabe des Systems zählt nicht dazu.
    static func isHidden(_ visibility: NavigationSplitViewVisibility) -> Bool {
        // Ließe sich eine Sichtbarkeit nicht in ihre gespeicherte Form bringen, gilt sie nicht als „ausgeblendet“:
        // Zwei fehlende Formen sind nicht gleich.
        code(of: visibility).flatMap { shown in code(of: .detailOnly).map { $0 == shown } } ?? false
    }

    /// Gespeicherte Form einer Sichtbarkeit.
    ///
    /// Der Vergleich zweier Sichtbarkeiten mit `==` taugt hier nicht: Die
    /// Vorgabe des Systems (`automatic`) gleicht dabei je nach Umgebung
    /// „nur Inhalt“ oder „alle Spalten“. Die gespeicherte Form nennt den
    /// gesetzten Wert selbst.
    ///
    /// - Parameter visibility: Spalten der zweispaltigen Ansicht.
    /// - Returns: Wert, wie das System ihn zum Wiederherstellen ablegt, mit Feldern in fester Reihenfolge; `nil`,
    ///   wenn er sich nicht bilden lässt.
    static func code(of visibility: NavigationSplitViewVisibility) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try? encoder.encode(visibility)
    }

    /// Blendet die Seitenleiste aus.
    func hide() {
        visibility = .detailOnly
    }
}
