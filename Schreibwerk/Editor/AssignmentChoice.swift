//
//  AssignmentChoice.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//
//  Zweck: Beschriftete Einträge „Auftrag“ und „Delegation“ mit ihren
//  Zeichen – als Knöpfe der runden Stiftpalette und, auf dem iPhone, als
//  kleine Auswahl an der Stelle des langen Fingerdrucks (dort gibt es
//  keine Stiftpalette).
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, AssignmentPainter
//  (AssignmentSign), PageCanvas (CanvasProxy).
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Beschrifteter Knopf, der einen Auftrag einer Art anlegt.
struct AssignmentEntryButton: View {
    /// Eigener Auftrag oder Delegation.
    let kind: AssignmentKind
    /// Beschriftung.
    let title: LocalizedStringKey
    /// Kennung für Oberflächentests.
    let identifier: String
    /// Legt den Auftrag an.
    let action: () -> Void

    /// Zeichen und Beschriftung in einer Kapsel.
    var body: some View {
        Button(action: action) {
            HStack(spacing: WerkSpacing.regular) {
                AssignmentSign(kind: kind, size: 22)
                Text(title)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .padding(.leading, WerkSpacing.regular)
            .padding(.trailing, WerkSpacing.xLarge)
            .frame(height: 44)
            .background(WerkTheme.card, in: Capsule())
            .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

/// Kleine Auswahl „Auftrag“ oder „Delegation“ an der Stelle eines langen Fingerdrucks (iPhone).
struct AssignmentChoice: View {
    /// Breite der Auswahl in Punkt.
    static let size = CGSize(width: 190, height: 104)
    /// Abstand der Auswahl zum Rand der Fläche in Punkt.
    static let edge: CGFloat = 8

    /// Zugang zur Zeichenfläche.
    let proxy: CanvasProxy
    /// Legt an der Stelle einen Auftrag der gewählten Art an.
    let onAssign: (AssignmentKind) -> Void

    /// Mittelpunkt der Auswahl.
    ///
    /// - Parameters:
    ///   - anchor: Stelle des langen Drucks in der Fläche oder `nil`.
    ///   - area: Größe der Fläche.
    /// - Returns: Mittelpunkt knapp über der Stelle, so verschoben, dass die Auswahl ganz auf der Fläche bleibt; ohne Stelle die Mitte.
    static func center(anchor: CGPoint?, in area: CGSize) -> CGPoint {
        let centered = CGPoint(x: area.width / 2, y: area.height / 2)
        guard let anchor else {
            return centered
        }
        let lowX = edge + size.width / 2, highX = area.width - edge - size.width / 2
        let lowY = edge + size.height / 2, highY = area.height - edge - size.height / 2
        let wanted = CGPoint(x: anchor.x, y: anchor.y - size.height / 2 - 24)
        return CGPoint(
            x: lowX <= highX ? min(max(wanted.x, lowX), highX) : centered.x,
            y: lowY <= highY ? min(max(wanted.y, lowY), highY) : centered.y
        )
    }

    /// Abgedunkelter Hintergrund und die beiden Einträge.
    var body: some View {
        ZStack {
            Color.black.opacity(0.18)
                .ignoresSafeArea()
                .onTapGesture {
                    proxy.closeRing()
                }
                .accessibilityIdentifier("ring.dismiss")
            GeometryReader { geometry in
                VStack(alignment: .leading, spacing: WerkSpacing.large) {
                    AssignmentEntryButton(kind: .own, title: "Auftrag", identifier: "ring.assignment") {
                        onAssign(.own)
                    }
                    AssignmentEntryButton(kind: .delegation, title: "Delegation", identifier: "ring.delegation") {
                        onAssign(.delegation)
                    }
                }
                .frame(width: Self.size.width, height: Self.size.height)
                .position(Self.center(anchor: proxy.ringAnchor?.point, in: geometry.size))
            }
        }
        .accessibilityAddTraits(.isModal)
    }
}
