//
//  PenRing.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Runde Stiftpalette – die eigenen Stifte im inneren Ring, der
//  Farbspeicher im äußeren, in der Mitte Rückgängig und Wiederherstellen,
//  darunter die Stärke. Erscheint über eine Geste am Apple Pencil oder
//  über die Stiftleiste; ein Tipp daneben schließt sie.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, ToolboxStore,
//  PageCanvas (CanvasProxy), InkMapping.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Runde Stiftpalette.
struct PenRing: View {
    /// Radius des Stiftrings in Punkt.
    static let penRadius: CGFloat = 86
    /// Radius des Farbrings in Punkt.
    static let colorRadius: CGFloat = 140

    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Zugang zur Zeichenfläche.
    let proxy: CanvasProxy

    /// Ort eines Eintrags auf einem Ring.
    ///
    /// - Parameters:
    ///   - index: Position des Eintrags.
    ///   - count: Anzahl der Einträge.
    ///   - radius: Radius des Rings.
    /// - Returns: Versatz vom Mittelpunkt; der erste Eintrag steht oben, weitere folgen im Uhrzeigersinn.
    static func offset(index: Int, count: Int, radius: CGFloat) -> CGSize {
        let angle = 2 * Double.pi * Double(index) / Double(max(count, 1)) - Double.pi / 2
        return CGSize(width: radius * CGFloat(cos(angle)), height: radius * CGFloat(sin(angle)))
    }

    /// Abgedunkelter Hintergrund, Ringe und Stärkeregler.
    var body: some View {
        let state = toolbox.state
        ZStack {
            Color.black.opacity(0.18)
                .ignoresSafeArea()
                .onTapGesture {
                    proxy.isRingShown = false
                }
                .accessibilityIdentifier("ring.dismiss")
            VStack(spacing: WerkSpacing.xLarge) {
                ZStack {
                    Circle()
                        .fill(WerkTheme.card)
                        .frame(width: 2 * Self.colorRadius + 56, height: 2 * Self.colorRadius + 56)
                        .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
                    ForEach(Array(state.colors.enumerated()), id: \.offset) { index, hex in
                        colorButton(hex, index: index, state: state)
                            .offset(Self.offset(index: index, count: state.colors.count, radius: Self.colorRadius))
                    }
                    ForEach(Array(state.pens.enumerated()), id: \.element.id) { index, pen in
                        penButton(pen, index: index, state: state)
                            .offset(Self.offset(index: index, count: state.pens.count, radius: Self.penRadius))
                    }
                    HStack(spacing: WerkSpacing.small) {
                        WerkCircleButton(String(localized: "Rückgängig"), systemImage: "arrow.uturn.backward") {
                            proxy.undo()
                        }
                        .disabled(!proxy.canUndo)
                        .accessibilityIdentifier("ring.undo")
                        WerkCircleButton(String(localized: "Wiederholen"), systemImage: "arrow.uturn.forward") {
                            proxy.redo()
                        }
                        .disabled(!proxy.canRedo)
                        .accessibilityIdentifier("ring.redo")
                    }
                }
                HStack(spacing: WerkSpacing.large) {
                    Image(systemName: "lineweight")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Slider(value: widthBinding, in: 0...1)
                        .accessibilityLabel(Text("Stärke"))
                        .accessibilityIdentifier("ring.width")
                }
                .padding(.horizontal, WerkSpacing.xLarge)
                .padding(.vertical, WerkSpacing.large)
                .frame(width: 2 * Self.colorRadius)
                .background(WerkTheme.card, in: Capsule())
                .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
            }
        }
        .accessibilityAddTraits(.isModal)
    }

    /// Bindung für die Stärke des gewählten Stifts.
    private var widthBinding: Binding<Double> {
        Binding(
            get: { toolbox.state.selectedPen.width },
            set: { width in toolbox.update { $0.updateSelectedPen(width: width) } }
        )
    }

    /// Knopf eines Stifts im inneren Ring.
    ///
    /// - Parameters:
    ///   - pen: Stift.
    ///   - index: Position im Ring.
    ///   - state: Zustand der Stiftleiste.
    /// - Returns: Knopf, der den Stift wählt.
    private func penButton(_ pen: PenPreset, index: Int, state: ToolboxState) -> some View {
        let isSelected = state.activeTool == .pen && state.selectedPenID == pen.id
        return Button {
            toolbox.update { $0.selectPen(pen.id) }
        } label: {
            Image(systemName: pen.kind.systemImage)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Color(uiColor: InkMapping.color(hex: pen.colorHex)))
                .frame(width: 42, height: 42)
                .background(Circle().fill(isSelected ? WerkTheme.accent.opacity(0.2) : Color.primary.opacity(0.06)))
                .overlay(Circle().stroke(WerkTheme.accent, lineWidth: isSelected ? 2 : 0))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: pen.kind.displayName))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("ring.pen.\(index)")
    }

    /// Knopf einer Farbe im äußeren Ring.
    ///
    /// - Parameters:
    ///   - hex: Farbe als Hex-Text.
    ///   - index: Position im Ring.
    ///   - state: Zustand der Stiftleiste.
    /// - Returns: Knopf, der dem gewählten Stift die Farbe gibt.
    private func colorButton(_ hex: String, index: Int, state: ToolboxState) -> some View {
        let isSelected = hex.uppercased() == state.selectedPen.colorHex.uppercased()
        return Button {
            toolbox.update { $0.updateSelectedPen(colorHex: hex) }
        } label: {
            Circle()
                .fill(Color(uiColor: InkMapping.color(hex: hex)))
                .frame(width: 30, height: 30)
                .overlay(Circle().stroke(Color.primary.opacity(0.15), lineWidth: 0.5))
                .padding(3)
                .overlay(Circle().stroke(WerkTheme.accent, lineWidth: isSelected ? 2 : 0))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: hex))
        .accessibilityIdentifier("ring.color.\(index)")
    }
}
