//
//  WerkSurfaces.swift
//  WerkDesign
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Bausteine, mit denen Ansichten die Flächen des
//  Erscheinungsbilds übernehmen:
//  - `werkBackground()` blendet den Systemhintergrund von Listen,
//    Formularen und Scrollbereichen aus und legt die getönte Fläche
//    darunter;
//  - `werkCardRowBackground(…)` färbt Listenzeilen als Karte, ausgewählte
//    Zeilen leicht getönt, die geöffnete Zeile hellblau;
//  - `werkCard()` setzt beliebigen Inhalt auf eine Karte mit Rundung.
//
//  Abhängigkeiten: SwiftUI, WerkTheme, WerkMetrics.
//

import SwiftUI

/// Hintergrund einer Listenzeile: Kartenfarbe, ausgewählt leicht getönt.
public struct WerkCardRowBackground: View {
    /// Die Zeile ist ausgewählt (Auswahlmodus).
    public var isSelected: Bool
    /// Die Zeile ist das geöffnete Element (Spaltenlayout).
    public var isOpened: Bool

    /// Deckkraft der Akzentfarbe für das geöffnete Element.
    public static let openedOpacity = 0.16

    /// Legt den Zeilenhintergrund an.
    ///
    /// - Parameters:
    ///   - isSelected: Zeile ist ausgewählt.
    ///   - isOpened: Zeile ist das geöffnete Element.
    public init(isSelected: Bool = false, isOpened: Bool = false) {
        self.isSelected = isSelected
        self.isOpened = isOpened
    }

    /// Kartenfarbe, bei Auswahl mit der Füllfarbe des Systems, beim
    /// geöffneten Element mit hellem Akzentblau darüber.
    public var body: some View {
        WerkTheme.card
            .overlay {
                if isSelected {
                    Rectangle().fill(.fill)
                } else if isOpened {
                    Rectangle().fill(WerkTheme.accent.opacity(Self.openedOpacity))
                }
            }
    }
}

public extension View {
    /// Getönte Fläche hinter der Ansicht.
    ///
    /// Verarbeitung: blendet den Systemhintergrund von Listen, Formularen
    /// und Scrollbereichen aus und legt die Fläche bis unter die Ränder
    /// (Statusleiste, Symbolleisten) darunter.
    ///
    /// - Returns: Ansicht mit getönter Fläche.
    func werkBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(WerkTheme.background.ignoresSafeArea())
    }

    /// Kartenfarbe für Listenzeilen bzw. alle Zeilen eines Abschnitts.
    ///
    /// - Parameters:
    ///   - isSelected: Zeile ist ausgewählt (leicht getönt).
    ///   - isOpened: Zeile ist das geöffnete Element (hellblau).
    /// - Returns: Zeile(n) mit Kartenhintergrund.
    func werkCardRowBackground(isSelected: Bool = false, isOpened: Bool = false) -> some View {
        listRowBackground(WerkCardRowBackground(isSelected: isSelected, isOpened: isOpened))
    }

    /// Setzt den Inhalt auf eine Karte mit Innenabstand und Rundung.
    ///
    /// - Parameters:
    ///   - padding: Innenabstand der Karte.
    ///   - cornerRadius: Eckenradius der Karte.
    /// - Returns: Inhalt auf Kartenfläche.
    func werkCard(
        padding: CGFloat = WerkSpacing.large,
        cornerRadius: CGFloat = WerkCornerRadius.large
    ) -> some View {
        self.padding(padding)
            .background(WerkTheme.card, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
