//
//  PenRing.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Runde Stiftpalette – die eigenen Stifte im inneren Ring, der
//  Farbspeicher im äußeren, in der Mitte Rückgängig und Wiederherstellen,
//  darunter die Stärke, darüber die Einträge „Auftrag“ und „Delegation“.
//  Erscheint über einen langen Druck auf die Seite (dann mit dem
//  Mittelpunkt an dieser Stelle), über eine Geste am Apple Pencil oder
//  über die Stiftleiste; ein Tipp daneben schließt sie.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, ToolboxStore,
//  PageCanvas (CanvasProxy), InkMapping, AssignmentChoice
//  (AssignmentEntryButton).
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
    /// Legt an der Stelle der Palette einen Auftrag der gewählten Art an.
    var onAssign: (AssignmentKind) -> Void = { _ in }

    /// Höhe der Zeile mit den Einträgen „Auftrag“ und „Delegation“ in Punkt.
    static let entryHeight: CGFloat = 46
    /// Höhe des Stärkereglers in Punkt.
    static let sliderHeight: CGFloat = 54
    /// Abstand der Palette zum Rand der Fläche in Punkt.
    static let edge: CGFloat = 8
    /// Durchmesser der Scheibe mit den Ringen in Punkt.
    static var diskSize: CGFloat {
        2 * colorRadius + 56
    }

    /// Mittelpunkt der Scheibe mit den Ringen.
    ///
    /// Verarbeitung: Nach einem langen Druck liegt der Mittelpunkt an dessen
    /// Stelle – so weit zum Rand hin verschoben, dass die Palette samt
    /// Einträgen und Stärkeregler ganz auf der Fläche bleibt. Ohne Stelle
    /// (Stiftleiste, Geste am Stift) oder auf einer zu kleinen Fläche steht
    /// die Palette in der Mitte.
    ///
    /// - Parameters:
    ///   - anchor: Stelle des langen Drucks in der Fläche oder `nil`.
    ///   - size: Größe der Fläche.
    ///   - spacing: Abstand zwischen Einträgen, Scheibe und Stärkeregler.
    /// - Returns: Mittelpunkt der Scheibe in der Fläche.
    static func diskCenter(anchor: CGPoint?, in size: CGSize, spacing: CGFloat) -> CGPoint {
        let above = entryHeight + spacing + diskSize / 2
        let below = diskSize / 2 + spacing + sliderHeight
        let centered = CGPoint(x: size.width / 2, y: size.height / 2 + (above - below) / 2)
        guard let anchor else {
            return centered
        }
        let lowX = edge + diskSize / 2, highX = size.width - edge - diskSize / 2
        let lowY = edge + above, highY = size.height - edge - below
        return CGPoint(
            x: lowX <= highX ? min(max(anchor.x, lowX), highX) : centered.x,
            y: lowY <= highY ? min(max(anchor.y, lowY), highY) : centered.y
        )
    }

    /// Mittelpunkt der ganzen Palette (Einträge, Scheibe, Stärkeregler) zu einem Mittelpunkt der Scheibe.
    ///
    /// - Parameter diskCenter: Mittelpunkt der Scheibe.
    /// - Returns: Mittelpunkt des Stapels aus Einträgen, Scheibe und Stärkeregler.
    static func stackCenter(diskCenter: CGPoint) -> CGPoint {
        CGPoint(x: diskCenter.x, y: diskCenter.y + (sliderHeight - entryHeight) / 2)
    }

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

    /// Abgedunkelter Hintergrund, Einträge für Aufträge, Ringe und Stärkeregler.
    var body: some View {
        let state = toolbox.state
        ZStack {
            Color.black.opacity(0.18)
                .ignoresSafeArea()
                .onTapGesture {
                    proxy.closeRing()
                }
                .accessibilityIdentifier("ring.dismiss")
            GeometryReader { geometry in
                palette(state: state)
                    .position(Self.stackCenter(
                        diskCenter: Self.diskCenter(anchor: proxy.ringAnchor?.point, in: geometry.size, spacing: WerkSpacing.xLarge)
                    ))
            }
        }
        .accessibilityAddTraits(.isModal)
    }

    /// Einträge für Aufträge, Scheibe mit den Ringen und Stärkeregler.
    ///
    /// - Parameter state: Zustand der Stiftleiste.
    /// - Returns: Stapel in fester Höhe, damit sich sein Mittelpunkt berechnen lässt.
    private func palette(state: ToolboxState) -> some View {
            VStack(spacing: WerkSpacing.xLarge) {
                HStack(spacing: WerkSpacing.large) {
                    AssignmentEntryButton(kind: .own, title: "Auftrag", identifier: "ring.assignment") {
                        onAssign(.own)
                    }
                    AssignmentEntryButton(kind: .delegation, title: "Delegation", identifier: "ring.delegation") {
                        onAssign(.delegation)
                    }
                }
                .frame(height: Self.entryHeight)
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
                .frame(width: 2 * Self.colorRadius, height: Self.sliderHeight)
                .background(WerkTheme.card, in: Capsule())
                .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
            }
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
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("ring.color.\(index)")
    }
}
