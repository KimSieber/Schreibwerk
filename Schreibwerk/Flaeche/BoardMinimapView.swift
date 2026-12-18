//
//  BoardMinimapView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//
//  Geändert: 18.12.2026 (v0.3.5: zeigt den Inhalt verkleinert, SW-33)
//
//  Zweck: Kleine Übersicht eines Whiteboards – zeigt den Inhalt des
//  belegten Bereichs verkleinert (`BoardMiniature`; bis das Bild da ist,
//  eine getönte Fläche) und den sichtbaren Ausschnitt; Tippen oder Ziehen darin versetzt den
//  Ausschnitt. Die Lage rechnet der Kern (`BoardMinimap`).
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Kleine Übersicht mit belegtem Bereich und Ausschnitt.
struct BoardMinimapView: View {
    /// Größe der Übersicht in Punkt.
    static let size = CGSize(width: 172, height: 112)

    /// Belegter Bereich in Flächenkoordinaten oder `nil` auf einer leeren Fläche.
    let occupied: CGRect?
    /// Sichtbarer Ausschnitt in Flächenkoordinaten.
    let visible: CGRect
    /// Verkleinertes Bild des belegten Bereichs; `nil`, solange keines gezeichnet ist.
    var miniature: UIImage?
    /// Bereich der Fläche, den das Bild zeigt.
    var miniatureArea: CGRect?
    /// Versetzt den Ausschnitt: Seine Mitte kommt an diesen Ort der Fläche.
    let onMove: (CGPoint) -> Void

    /// Rechenwerk der Übersicht.
    private var map: BoardMinimap {
        BoardMinimap(occupied: occupied, visible: visible, size: Self.size)
    }

    /// Text für Bedienungshilfen: Lage des Ausschnitts zum belegten Bereich.
    ///
    /// - Parameters:
    ///   - occupied: belegter Bereich oder `nil`.
    ///   - visible: sichtbarer Ausschnitt.
    /// - Returns: „Leer“, „Ausschnitt im belegten Bereich“ oder „Ausschnitt neben dem belegten Bereich“.
    static func valueText(occupied: CGRect?, visible: CGRect) -> String {
        guard let occupied else {
            return String(localized: "Leer")
        }
        return occupied.intersects(visible)
            ? String(localized: "Ausschnitt im belegten Bereich")
            : String(localized: "Ausschnitt neben dem belegten Bereich")
    }

    /// Karte mit belegtem Bereich (Fläche) und Ausschnitt (Rahmen).
    var body: some View {
        let map = map
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: WerkCornerRadius.small)
                .fill(WerkTheme.card)
            if let miniature, let miniatureArea {
                // Das Bild liegt dort, wo sein Bereich in der Übersicht liegt – auch wenn der belegte Bereich inzwischen gewachsen ist.
                let frame = map.frame(of: miniatureArea)
                Image(uiImage: miniature)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: max(frame.width, 3), height: max(frame.height, 3))
                    .overlay(Rectangle().stroke(Color.primary.opacity(0.16), lineWidth: 0.5))
                    .offset(x: frame.minX, y: frame.minY)
                    .accessibilityHidden(true)
            } else if let frame = map.occupiedFrame {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.primary.opacity(0.16))
                    .frame(width: max(frame.width, 3), height: max(frame.height, 3))
                    .offset(x: frame.minX, y: frame.minY)
            }
            RoundedRectangle(cornerRadius: 2)
                .stroke(WerkTheme.accent, lineWidth: 1.5)
                .frame(width: max(map.visibleFrame.width, 4), height: max(map.visibleFrame.height, 4))
                .offset(x: map.visibleFrame.minX, y: map.visibleFrame.minY)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.small))
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    onMove(map.boardPoint(at: value.location))
                }
        )
        .accessibilityElement()
        .accessibilityLabel(Text("Übersicht"))
        .accessibilityValue(Text(verbatim: Self.valueText(occupied: occupied, visible: visible)))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("board.minimapView")
    }
}
