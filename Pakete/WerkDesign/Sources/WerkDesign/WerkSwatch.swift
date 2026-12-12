//
//  WerkSwatch.swift
//  WerkDesign
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Feste Palette aus zwölf Kennfarben, mit der die Apps Dinge
//  farblich markieren (in Mailwerk Postfächer, in Schreibwerk Einbände
//  und Ordner). Gespeichert wird der Hex-Wert (`rawValue`).
//
//  Abgrenzung: Anzeigenamen der Farben gehören in die jeweilige App
//  (das Paket enthält keine Texte).
//
//  Abhängigkeiten: Foundation, WerkPalette.
//

import Foundation

/// Vordefinierte Kennfarben. Der `rawValue` ist der gespeicherte Hex-Text.
public enum WerkSwatch: String, CaseIterable, Identifiable, Codable, Sendable {
    case blue = "#378ADD"
    case teal = "#1D9E75"
    case green = "#639922"
    case coral = "#D85A30"
    case red = "#E24B4A"
    case pink = "#D4537E"
    case purple = "#7F77DD"
    case amber = "#EF9F27"
    case brown = "#8B6914"
    case slate = "#5F5E5A"
    case navy = "#185FA5"
    case magenta = "#993556"

    /// Kennung für Listen: der Hex-Text.
    public var id: String { rawValue }

    /// Farbwert 0xRRGGBB.
    public var rgb: UInt32 {
        WerkPalette.value(fromHex: rawValue) ?? 0
    }

    /// Sucht die Kennfarbe zu einem gespeicherten Hex-Text.
    ///
    /// - Parameter hex: gespeicherter Hex-Text, z. B. „#378ADD“.
    /// - Returns: Passende Kennfarbe oder `nil`, wenn der Text fehlt oder
    ///   keiner Kennfarbe entspricht.
    public static func from(hex: String?) -> WerkSwatch? {
        guard let hex else { return nil }
        return WerkSwatch(rawValue: hex.uppercased())
    }
}
