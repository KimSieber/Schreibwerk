//
//  WerkPalette.swift
//  WerkDesign
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Farbwerte des Erscheinungsbilds als reine Daten (0xRRGGBB, je
//  für hell und dunkel) samt Umrechnung in Anteile und Hex-Text. Ohne
//  Oberfläche prüfbar.
//
//  Herkunft: aus dem Erscheinungsbild von Mailwerk abgeleitet (getönte
//  Fläche Nebelblau/Nachtblau, Karten weiß bzw. helle Nachtblau-Stufe,
//  Akzentblau).
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Farbe für hellen und dunklen Modus.
public struct WerkColorPair: Equatable, Sendable {
    /// Wert im hellen Modus (0xRRGGBB).
    public let light: UInt32
    /// Wert im dunklen Modus (0xRRGGBB).
    public let dark: UInt32

    /// Legt ein Farbpaar an.
    ///
    /// - Parameters:
    ///   - light: Wert im hellen Modus (0xRRGGBB).
    ///   - dark: Wert im dunklen Modus (0xRRGGBB).
    public init(light: UInt32, dark: UInt32) {
        self.light = light
        self.dark = dark
    }
}

/// Farbwerte des Erscheinungsbilds und ihre Umrechnungen.
public enum WerkPalette {
    /// Getönte Fläche hinter Listen, Rastern und Ansichten.
    public static let background = WerkColorPair(light: 0xDFE5F5, dark: 0x121827)
    /// Karten auf der Fläche: Zeilen, Abschnitte, Kacheln.
    public static let card = WerkColorPair(light: 0xFFFFFF, dark: 0x1C2438)
    /// Akzentfarbe für Auswahl, Hauptaktionen und Markierungen.
    public static let accent = WerkColorPair(light: 0x3A6FE8, dark: 0x5B8AF0)

    /// Zerlegt einen Farbwert in seine Anteile.
    ///
    /// - Parameter rgb: Farbwert 0xRRGGBB.
    /// - Returns: Rot, Grün und Blau jeweils von 0 bis 1.
    public static func components(_ rgb: UInt32) -> (red: Double, green: Double, blue: Double) {
        (
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }

    /// Farbwert als Text „#RRGGBB“.
    ///
    /// - Parameter rgb: Farbwert 0xRRGGBB.
    /// - Returns: Text in Großbuchstaben mit führendem „#“.
    public static func hex(_ rgb: UInt32) -> String {
        String(format: "#%06X", rgb & 0xFFFFFF)
    }

    /// Liest einen Farbwert aus einem Hex-Text.
    ///
    /// - Parameter text: „#RRGGBB“ oder „RRGGBB“, Groß-/Kleinschreibung egal.
    /// - Returns: Farbwert 0xRRGGBB oder `nil`, wenn der Text kein
    ///   sechsstelliger Hex-Wert ist.
    public static func value(fromHex text: String) -> UInt32? {
        var digits = text.trimmingCharacters(in: .whitespaces)
        if digits.hasPrefix("#") {
            digits.removeFirst()
        }
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else {
            return nil
        }
        return value
    }

    /// Wahrgenommene Helligkeit eines Farbwerts (0 = schwarz, 1 = weiß).
    ///
    /// Dient dazu, auf farbigen Flächen (z. B. Einbänden) zwischen heller
    /// und dunkler Schrift zu wählen.
    ///
    /// - Parameter rgb: Farbwert 0xRRGGBB.
    /// - Returns: Gewichtete Helligkeit nach Rec. 709.
    public static func luminance(_ rgb: UInt32) -> Double {
        let parts = components(rgb)
        return 0.2126 * parts.red + 0.7152 * parts.green + 0.0722 * parts.blue
    }
}
