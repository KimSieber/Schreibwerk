//
//  WerkTheme.swift
//  WerkDesign
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Farben des Erscheinungsbilds für SwiftUI. Die Farben passen
//  sich hell/dunkel selbst an, ohne dass Ansichten neu aufgebaut werden.
//
//  Abgrenzung: Farbwerte → WerkPalette; Bausteine, die die Farben
//  anwenden → WerkSurfaces, WerkCircleButton.
//
//  Abhängigkeiten: SwiftUI, UIKit (iOS) bzw. AppKit (macOS), WerkPalette.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Farben des Erscheinungsbilds; passen sich hell/dunkel selbst an.
public enum WerkTheme {
    /// Getönte Fläche hinter Listen, Rastern und Ansichten.
    public static let background = dynamicColor(WerkPalette.background)
    /// Kartenfarbe für Zeilen, Abschnitte und Kacheln.
    public static let card = dynamicColor(WerkPalette.card)
    /// Akzentfarbe für Auswahl und Hauptaktionen.
    public static let accent = dynamicColor(WerkPalette.accent)

    /// Farbe, die je nach Erscheinungsbild den hellen oder dunklen Wert zeigt.
    ///
    /// Verarbeitung: über die dynamische Systemfarbe der Plattform – so
    /// wechselt sie ohne Neuaufbau der Ansicht, wenn hell/dunkel umschaltet.
    ///
    /// - Parameter pair: Farbwerte für hell und dunkel.
    /// - Returns: Farbe für SwiftUI.
    public static func dynamicColor(_ pair: WerkColorPair) -> Color {
        #if canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? pair.dark : pair.light
            let parts = WerkPalette.components(rgb)
            return UIColor(red: parts.red, green: parts.green, blue: parts.blue, alpha: 1)
        })
        #else
        return Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let parts = WerkPalette.components(isDark ? pair.dark : pair.light)
            return NSColor(srgbRed: parts.red, green: parts.green, blue: parts.blue, alpha: 1)
        })
        #endif
    }

    /// Feste Farbe zu einem Farbwert (gleich in hell und dunkel).
    ///
    /// - Parameter rgb: Farbwert 0xRRGGBB.
    /// - Returns: Deckende Farbe im sRGB-Farbraum.
    public static func color(_ rgb: UInt32) -> Color {
        let parts = WerkPalette.components(rgb)
        return Color(.sRGB, red: parts.red, green: parts.green, blue: parts.blue, opacity: 1)
    }

    /// Schriftfarbe, die auf einer farbigen Fläche gut lesbar ist.
    ///
    /// - Parameter rgb: Farbwert der Fläche (0xRRGGBB).
    /// - Returns: Weiß auf dunklen, fast Schwarz auf hellen Flächen.
    public static func readableForeground(on rgb: UInt32) -> Color {
        WerkPalette.luminance(rgb) > 0.6 ? Color.black.opacity(0.85) : Color.white
    }
}

public extension WerkSwatch {
    /// SwiftUI-Farbe der Kennfarbe.
    var color: Color {
        WerkTheme.color(rgb)
    }
}
