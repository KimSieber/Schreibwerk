//
//  SwatchGrid.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Auswahl einer der zwölf Kennfarben als Raster farbiger Kreise;
//  die gewählte Farbe trägt ein Häkchen.
//
//  Abhängigkeiten: SwiftUI, WerkDesign, DisplayNames.
//

import SwiftUI
import WerkDesign

/// Raster zur Wahl einer Kennfarbe.
struct SwatchGrid: View {
    /// Gewählte Kennfarbe.
    @Binding var selection: WerkSwatch

    /// Sechs Spalten gleich breiter Kreise.
    private let columns = Array(repeating: GridItem(.flexible(), spacing: WerkSpacing.regular), count: 6)

    /// Kreise aller Kennfarben; ein Tipp wählt.
    var body: some View {
        LazyVGrid(columns: columns, spacing: WerkSpacing.large) {
            ForEach(WerkSwatch.allCases) { swatch in
                Button {
                    selection = swatch
                } label: {
                    Circle()
                        .fill(swatch.color)
                        .frame(width: 34, height: 34)
                        .overlay {
                            if swatch == selection {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(WerkTheme.readableForeground(on: swatch.rgb))
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: swatch.displayName))
                .accessibilityAddTraits(swatch == selection ? .isSelected : [])
                .accessibilityIdentifier("swatch." + swatch.rawValue)
            }
        }
        .padding(.vertical, WerkSpacing.xSmall)
    }
}
