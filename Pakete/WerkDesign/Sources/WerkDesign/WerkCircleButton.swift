//
//  WerkCircleButton.swift
//  WerkDesign
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Einheitliche Kreisknöpfe (32 × 32 pt) mit Symbol – grau mit
//  Symbol in Textfarbe (Abbrechen, Zurück, Zusatzaktionen) oder in der
//  Akzentfarbe mit weißem Symbol (Hauptaktion). Während einer Aktion
//  zeigt der Knopf einen Kreisel. Jeder Knopf trägt Tooltip und
//  VoiceOver-Beschriftung.
//
//  - `WerkCircleLabel`: das Aussehen allein, auch als Beschriftung eines
//    Menüs verwendbar.
//  - `WerkCircleButton`: Knopf mit Aktion.
//
//  Abhängigkeiten: SwiftUI, WerkTheme.
//

import SwiftUI

/// Aussehen eines Kreisknopfs.
public enum WerkCircleStyle: Sendable {
    /// Grauer Kreis, Symbol in Textfarbe.
    case plain
    /// Kreis in der Akzentfarbe, Symbol weiß.
    case accent
}

/// Maße der Kreisknöpfe – an einer Stelle, damit alle Leisten gleich wirken.
public enum WerkCircleMetrics {
    /// Durchmesser eines Kreisknopfs in Punkt.
    public static let diameter: CGFloat = 32
    /// Schriftgröße des Symbols in Punkt.
    public static let symbolSize: CGFloat = 14
    /// Deckkraft der Textfarbe für den grauen Kreis.
    public static let plainOpacity: Double = 0.09
}

/// Aussehen eines Kreisknopfs: Kreis mit Symbol bzw. Kreisel.
public struct WerkCircleLabel: View {
    /// SF-Symbol.
    public let systemImage: String
    /// Grau oder Akzentfarbe.
    public var style: WerkCircleStyle
    /// `true` = Kreisel statt Symbol.
    public var isBusy: Bool

    /// Legt das Aussehen an.
    ///
    /// - Parameters:
    ///   - systemImage: Name des SF-Symbols.
    ///   - style: grau oder Akzentfarbe.
    ///   - isBusy: `true` zeigt einen Kreisel statt des Symbols.
    public init(systemImage: String, style: WerkCircleStyle = .plain, isBusy: Bool = false) {
        self.systemImage = systemImage
        self.style = style
        self.isBusy = isBusy
    }

    /// Kreis mit Symbol bzw. Kreisel.
    public var body: some View {
        ZStack {
            Circle().fill(fill)
            if isBusy {
                ProgressView()
                    .controlSize(.small)
                    .tint(foreground)
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: WerkCircleMetrics.symbolSize, weight: .semibold))
                    .foregroundStyle(foreground)
            }
        }
        .frame(width: WerkCircleMetrics.diameter, height: WerkCircleMetrics.diameter)
        .contentShape(Circle())
    }

    /// Füllung des Kreises je nach Stil.
    private var fill: Color {
        style == .accent ? WerkTheme.accent : Color.primary.opacity(WerkCircleMetrics.plainOpacity)
    }

    /// Farbe von Symbol bzw. Kreisel je nach Stil.
    private var foreground: Color {
        style == .accent ? Color.white : Color.primary
    }
}

/// Kreisknopf mit Aktion, Tooltip und VoiceOver-Beschriftung.
public struct WerkCircleButton: View {
    /// Bereits übersetzte Beschriftung für Tooltip und VoiceOver.
    public let title: String
    /// SF-Symbol.
    public let systemImage: String
    /// Grau oder Akzentfarbe.
    public var style: WerkCircleStyle
    /// `true` = Kreisel statt Symbol, Knopf gesperrt.
    public var isBusy: Bool
    /// Aktion beim Tippen.
    public let action: () -> Void

    /// Legt den Knopf an.
    ///
    /// - Parameters:
    ///   - title: bereits übersetzte Beschriftung (Tooltip, VoiceOver).
    ///   - systemImage: Name des SF-Symbols.
    ///   - style: grau oder Akzentfarbe.
    ///   - isBusy: `true` zeigt einen Kreisel und sperrt den Knopf.
    ///   - action: Aktion beim Tippen.
    public init(
        _ title: String,
        systemImage: String,
        style: WerkCircleStyle = .plain,
        isBusy: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.style = style
        self.isBusy = isBusy
        self.action = action
    }

    /// Knopf im Kreis-Aussehen.
    public var body: some View {
        Button(action: action) {
            WerkCircleLabel(systemImage: systemImage, style: style, isBusy: isBusy)
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .help(Text(verbatim: title))
        .accessibilityLabel(Text(verbatim: title))
    }
}
