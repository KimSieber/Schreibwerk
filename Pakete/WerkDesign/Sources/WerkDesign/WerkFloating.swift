//
//  WerkFloating.swift
//  WerkDesign
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026
//
//  Zweck: Bausteine für schwebende Flächen – Paletten und Leisten, die
//  über dem Inhalt liegen:
//  - `WerkElevation` und `WerkShadow`: Höhenstufen mit je zwei Schatten
//    (weich und weit für die Höhe, kurz und dichter für die Kante);
//  - `WerkFloatingBackground`: durchscheinende Fläche in beliebiger Form
//    mit Kartenton, feiner Lichtkante und den Schatten der Höhenstufe;
//  - `werkFloating(in:elevation:)` setzt Inhalt auf eine solche Fläche;
//  - `werkPop(isShown:)` lässt eine schwebende Fläche weich aufspringen;
//    bei „Bewegung reduzieren“ wird nur eingeblendet.
//
//  Die Fläche passt sich hell und dunkel an.
//
//  Abhängigkeiten: SwiftUI, WerkTheme, WerkMetrics.
//

import SwiftUI

/// Ein Schatten: Deckkraft, Weichheit und Versatz nach unten.
public struct WerkShadow: Equatable, Sendable {
    /// Deckkraft des Schwarz, 0 bis 1.
    public let opacity: Double
    /// Weichheit in Punkt.
    public let radius: CGFloat
    /// Versatz nach unten in Punkt.
    public let y: CGFloat

    /// Legt den Schatten an.
    ///
    /// - Parameters:
    ///   - opacity: Deckkraft des Schwarz.
    ///   - radius: Weichheit in Punkt.
    ///   - y: Versatz nach unten in Punkt.
    public init(opacity: Double, radius: CGFloat, y: CGFloat) {
        self.opacity = opacity
        self.radius = radius
        self.y = y
    }
}

/// Höhenstufen schwebender Flächen.
public enum WerkElevation: CaseIterable, Sendable {
    /// Leisten und Knöpfe knapp über dem Inhalt.
    case raised
    /// Paletten, die frei über dem Inhalt schweben.
    case floating

    /// Weicher, weiter Schatten – er zeigt die Höhe.
    public var ambient: WerkShadow {
        switch self {
        case .raised:
            return WerkShadow(opacity: 0.10, radius: 10, y: 4)
        case .floating:
            return WerkShadow(opacity: 0.16, radius: 28, y: 14)
        }
    }

    /// Kurzer, dichterer Schatten – er zeichnet die Kante.
    public var key: WerkShadow {
        switch self {
        case .raised:
            return WerkShadow(opacity: 0.10, radius: 2, y: 1)
        case .floating:
            return WerkShadow(opacity: 0.12, radius: 4, y: 2)
        }
    }
}

/// Durchscheinende, schwebende Fläche in beliebiger Form.
public struct WerkFloatingBackground<Outline: Shape>: View {
    /// Deckkraft des Kartentons über dem durchscheinenden Grund.
    public nonisolated static var tintOpacity: Double {
        0.62
    }

    /// Form der Fläche.
    public let shape: Outline
    /// Höhenstufe.
    public let elevation: WerkElevation

    /// Legt die Fläche an.
    ///
    /// - Parameters:
    ///   - shape: Form der Fläche.
    ///   - elevation: Höhenstufe.
    public init(shape: Outline, elevation: WerkElevation = .floating) {
        self.shape = shape
        self.elevation = elevation
    }

    /// Durchscheinender Grund, Kartenton, Lichtkante und beide Schatten.
    public var body: some View {
        let ambient = elevation.ambient, key = elevation.key
        shape
            .fill(.ultraThinMaterial)
            .overlay(shape.fill(WerkTheme.card.opacity(Self.tintOpacity)))
            .overlay(
                shape.stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.55), Color.white.opacity(0.08), Color.black.opacity(0.10)],
                        startPoint: .top, endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            )
            .compositingGroup()
            .shadow(color: .black.opacity(key.opacity), radius: key.radius, y: key.y)
            .shadow(color: .black.opacity(ambient.opacity), radius: ambient.radius, y: ambient.y)
    }
}

/// Lässt eine Ansicht aufspringen: sie wächst aus leichter Verkleinerung und blendet ein.
public struct WerkPop: ViewModifier {
    /// Größe vor dem Aufspringen.
    public nonisolated static var startScale: CGFloat {
        0.88
    }

    /// `true`, sobald die Ansicht zu sehen sein soll.
    public let isShown: Bool
    /// „Bewegung reduzieren“ der Bedienungshilfen.
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    /// Legt den Baustein an.
    ///
    /// - Parameter isShown: `true`, sobald die Ansicht zu sehen sein soll.
    public init(isShown: Bool) {
        self.isShown = isShown
    }

    /// Größe der Ansicht.
    ///
    /// - Parameters:
    ///   - isShown: Ansicht ist zu sehen.
    ///   - reducesMotion: „Bewegung reduzieren“ ist eingeschaltet.
    /// - Returns: 1 im gezeigten Zustand und immer bei reduzierter Bewegung, sonst die Größe vor dem Aufspringen.
    public nonisolated static func scale(isShown: Bool, reducesMotion: Bool) -> CGFloat {
        isShown || reducesMotion ? 1 : startScale
    }

    /// Wendet Größe und Deckkraft an.
    ///
    /// - Parameter content: Ansicht.
    /// - Returns: Ansicht, die aufspringt, sobald `isShown` wechselt.
    public func body(content: Content) -> some View {
        content
            .scaleEffect(Self.scale(isShown: isShown, reducesMotion: reducesMotion))
            .opacity(isShown ? 1 : 0)
            .animation(reducesMotion ? WerkAnimation.quick : WerkAnimation.pop, value: isShown)
    }
}

public extension View {
    /// Setzt den Inhalt auf eine schwebende Fläche.
    ///
    /// - Parameters:
    ///   - shape: Form der Fläche.
    ///   - elevation: Höhenstufe.
    /// - Returns: Inhalt auf durchscheinender Fläche mit Lichtkante und Schatten.
    func werkFloating<Outline: Shape>(in shape: Outline, elevation: WerkElevation = .floating) -> some View {
        background(WerkFloatingBackground(shape: shape, elevation: elevation))
    }

    /// Lässt die Ansicht aufspringen, sobald sie zu sehen sein soll.
    ///
    /// - Parameter isShown: `true`, sobald die Ansicht zu sehen sein soll.
    /// - Returns: Ansicht mit der Bewegung; bei „Bewegung reduzieren“ wird nur eingeblendet.
    func werkPop(isShown: Bool) -> some View {
        modifier(WerkPop(isShown: isShown))
    }
}
