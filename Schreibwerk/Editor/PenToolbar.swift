//
//  PenToolbar.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Stiftleiste über der Zeichenfläche – die eigenen Stifte,
//  Radierer, Lasso, Textfelder und Bilder, Lineal, Formenerkennung,
//  Fingerzeichnen und der Zugang zur runden Stiftpalette. Ein Tipp auf
//  den gewählten Stift bzw. Radierer öffnet dessen Einstellungen.
//
//  - `PenToolbar`: die Leiste.
//  - `PenEditor`: Einstellungen des gewählten Stifts (Art, Farbe, Stärke).
//  - `EraserEditor`: Einstellungen des Radierers.
//  - `ColorDots`: Farbspeicher als Reihe farbiger Kreise.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, ToolboxStore,
//  PageCanvas (CanvasProxy), InkMapping.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Stiftleiste über der Zeichenfläche.
struct PenToolbar: View {
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Zugang zur Zeichenfläche.
    let proxy: CanvasProxy
    /// Lineal eingeblendet.
    @Binding var isRulerOn: Bool

    /// `true`, solange die Einstellungen des gewählten Stifts offen sind.
    @State private var isPenEditorShown = false
    /// `true`, solange die Einstellungen des Radierers offen sind.
    @State private var isEraserEditorShown = false

    /// Kantenlänge eines Knopfs der Leiste.
    private let buttonSize: CGFloat = 40

    /// Leiste als Karte; bei wenig Platz waagerecht verschiebbar.
    var body: some View {
        let state = toolbox.state
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: WerkSpacing.xSmall) {
                ForEach(Array(state.pens.enumerated()), id: \.element.id) { index, pen in
                    penButton(pen, index: index, state: state)
                }
                addPenMenu(state)
                separator
                eraserButton(state)
                toolButton(.lasso, title: "Lasso", systemImage: "lasso", state: state)
                toolButton(.elements, title: "Textfelder und Bilder", systemImage: "textformat", state: state)
                separator
                toggleButton(title: "Lineal", systemImage: "ruler", isOn: isRulerOn, identifier: "tool.ruler") {
                    isRulerOn.toggle()
                }
                toggleButton(title: "Formenerkennung", systemImage: "square.on.circle", isOn: state.isShapeAssistOn, identifier: "tool.shapes") {
                    toolbox.update { $0.isShapeAssistOn.toggle() }
                }
                toggleButton(title: "Mit dem Finger zeichnen", systemImage: "hand.draw", isOn: state.isFingerDrawingOn, identifier: "tool.finger") {
                    toolbox.update { $0.isFingerDrawingOn.toggle() }
                }
                separator
                toggleButton(title: "Stiftpalette", systemImage: "circle.hexagongrid", isOn: proxy.isRingShown, identifier: "tool.ring") {
                    proxy.toggleRing()
                }
            }
            .padding(.horizontal, WerkSpacing.large)
            .padding(.vertical, WerkSpacing.small)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .background(WerkTheme.card, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .frame(maxWidth: 760)
        .padding(.horizontal, WerkSpacing.large)
    }

    /// Trennstrich zwischen Gruppen.
    private var separator: some View {
        Divider()
            .frame(height: 26)
            .padding(.horizontal, WerkSpacing.xSmall)
    }

    /// Hintergrund eines Knopfs: getönt, wenn gewählt.
    ///
    /// - Parameter isSelected: Knopf ist gewählt bzw. eingeschaltet.
    /// - Returns: Hintergrundform.
    private func highlight(_ isSelected: Bool) -> some View {
        RoundedRectangle(cornerRadius: WerkCornerRadius.medium, style: .continuous)
            .fill(isSelected ? WerkTheme.accent.opacity(0.18) : Color.clear)
    }

    /// Knopf eines eigenen Stifts: Symbol der Art, darunter die Farbe.
    ///
    /// - Parameters:
    ///   - pen: Stift.
    ///   - index: Position in der Leiste.
    ///   - state: Zustand der Stiftleiste.
    /// - Returns: Knopf; ein Tipp wählt, ein weiterer öffnet die Einstellungen.
    private func penButton(_ pen: PenPreset, index: Int, state: ToolboxState) -> some View {
        let isSelected = state.activeTool == .pen && state.selectedPenID == pen.id
        return Button {
            if isSelected {
                isPenEditorShown = true
            } else {
                toolbox.update { $0.selectPen(pen.id) }
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: pen.kind.systemImage)
                    .font(.system(size: 17, weight: .medium))
                Capsule()
                    .fill(Color(uiColor: InkMapping.color(hex: pen.colorHex)))
                    .frame(width: 22, height: 2 + 4 * pen.width)
                    .overlay(Capsule().stroke(Color.primary.opacity(0.15), lineWidth: 0.5))
            }
            .frame(width: buttonSize, height: buttonSize)
            .background(highlight(isSelected))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: pen.kind.displayName))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("pen.\(index)")
        // Dialog: stiftleiste.fenster.stift
        .popover(isPresented: isSelected ? $isPenEditorShown : .constant(false)) {
            PenEditor(toolbox: toolbox)
        }
    }

    /// Menü zum Hinzufügen eines Stifts.
    ///
    /// - Parameter state: Zustand der Stiftleiste.
    /// - Returns: Menü mit allen Stiftarten; gesperrt, wenn die Höchstzahl erreicht ist.
    private func addPenMenu(_ state: ToolboxState) -> some View {
        // Dialog: stiftleiste.menue.stiftHinzufuegen
        Menu {
            ForEach(PenKind.allCases) { kind in
                Button {
                    toolbox.update { $0.addPen(kind: kind) }
                } label: {
                    Label(kind.displayName, systemImage: kind.systemImage)
                }
                .accessibilityIdentifier("pen.add." + kind.rawValue)
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 15, weight: .semibold))
                .frame(width: buttonSize - 8, height: buttonSize)
        }
        .disabled(state.pens.count >= ToolboxState.maximumPens)
        .accessibilityLabel(Text("Stift hinzufügen"))
        .accessibilityIdentifier("pen.add")
    }

    /// Knopf des Radierers; ein weiterer Tipp öffnet dessen Einstellungen.
    ///
    /// - Parameter state: Zustand der Stiftleiste.
    /// - Returns: Knopf.
    private func eraserButton(_ state: ToolboxState) -> some View {
        let isSelected = state.activeTool == .eraser
        return Button {
            if isSelected {
                isEraserEditorShown = true
            } else {
                toolbox.update { $0.select(.eraser) }
            }
        } label: {
            Image(systemName: "eraser")
                .font(.system(size: 17, weight: .medium))
                .frame(width: buttonSize, height: buttonSize)
                .background(highlight(isSelected))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Radierer"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("tool.eraser")
        // Dialog: stiftleiste.fenster.radierer
        .popover(isPresented: $isEraserEditorShown) {
            EraserEditor(toolbox: toolbox)
        }
    }

    /// Knopf, der ein Werkzeug wählt.
    ///
    /// - Parameters:
    ///   - tool: Werkzeug.
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - state: Zustand der Stiftleiste.
    /// - Returns: Knopf.
    private func toolButton(_ tool: ActiveTool, title: LocalizedStringKey, systemImage: String, state: ToolboxState) -> some View {
        let isSelected = state.activeTool == tool
        return Button {
            toolbox.update { $0.select(tool) }
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .medium))
                .frame(width: buttonSize, height: buttonSize)
                .background(highlight(isSelected))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("tool." + tool.rawValue)
    }

    /// Knopf, der eine Einstellung ein- und ausschaltet.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - isOn: Einstellung ist eingeschaltet.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - action: schaltet um.
    /// - Returns: Knopf.
    private func toggleButton(
        title: LocalizedStringKey, systemImage: String, isOn: Bool, identifier: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(isOn ? WerkTheme.accent : Color.primary)
                .frame(width: buttonSize, height: buttonSize)
                .background(highlight(isOn))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// Farbspeicher als Raster farbiger Kreise.
struct ColorDots: View {
    /// Farben als Hex-Text.
    let colors: [String]
    /// Gewählte Farbe.
    let selected: String
    /// Wählt eine Farbe.
    let choose: (String) -> Void

    /// Sechs Kreise je Zeile.
    private let columns = Array(repeating: GridItem(.flexible(), spacing: WerkSpacing.regular), count: 6)

    /// Kreise; die gewählte Farbe trägt einen Ring.
    var body: some View {
        LazyVGrid(columns: columns, spacing: WerkSpacing.regular) {
            ForEach(Array(colors.enumerated()), id: \.offset) { index, hex in
                Button {
                    choose(hex)
                } label: {
                    Circle()
                        .fill(Color(uiColor: InkMapping.color(hex: hex)))
                        .frame(width: 30, height: 30)
                        .overlay(Circle().stroke(Color.primary.opacity(0.15), lineWidth: 0.5))
                        .padding(3)
                        .overlay(Circle().stroke(WerkTheme.accent, lineWidth: hex.uppercased() == selected.uppercased() ? 2 : 0))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: hex))
                .accessibilityAddTraits(hex.uppercased() == selected.uppercased() ? .isSelected : [])
                .accessibilityIdentifier("color.\(index)")
            }
        }
    }
}

/// Einstellungen des gewählten Stifts: Art, Farbe und Stärke.
struct PenEditor: View {
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore

    /// Formular in einem schmalen Fenster.
    var body: some View {
        let pen = toolbox.state.selectedPen
        VStack(alignment: .leading, spacing: WerkSpacing.large) {
            Picker("Stiftart", selection: kindBinding) {
                ForEach(PenKind.allCases) { kind in
                    Label(kind.displayName, systemImage: kind.systemImage).tag(kind)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("pen.editor.kind")
            ColorDots(colors: toolbox.state.colors, selected: pen.colorHex) { hex in
                toolbox.update { $0.updateSelectedPen(colorHex: hex) }
            }
            // Dialog: stiftleiste.farbauswahl
            ColorPicker("Eigene Farbe", selection: colorBinding, supportsOpacity: false)
            VStack(alignment: .leading, spacing: WerkSpacing.xSmall) {
                Text("Stärke")
                    .font(.subheadline)
                Slider(value: widthBinding, in: 0...1)
                    .accessibilityIdentifier("pen.editor.width")
            }
            Button(role: .destructive) {
                toolbox.update { $0.removePen(pen.id) }
            } label: {
                Label("Stift entfernen", systemImage: "trash")
            }
            .disabled(toolbox.state.pens.count <= 1)
            .accessibilityIdentifier("pen.editor.remove")
        }
        .padding(WerkSpacing.xLarge)
        .frame(width: 300)
        .presentationCompactAdaptation(.popover)
    }

    /// Bindung für die Stiftart.
    private var kindBinding: Binding<PenKind> {
        Binding(
            get: { toolbox.state.selectedPen.kind },
            set: { kind in toolbox.update { $0.updateSelectedPen(kind: kind) } }
        )
    }

    /// Bindung für eine frei gewählte Farbe.
    private var colorBinding: Binding<Color> {
        Binding(
            get: { Color(uiColor: InkMapping.color(hex: toolbox.state.selectedPen.colorHex)) },
            set: { color in toolbox.update { $0.updateSelectedPen(colorHex: InkMapping.hex(for: UIColor(color))) } }
        )
    }

    /// Bindung für die Stärke.
    private var widthBinding: Binding<Double> {
        Binding(
            get: { toolbox.state.selectedPen.width },
            set: { width in toolbox.update { $0.updateSelectedPen(width: width) } }
        )
    }
}

/// Einstellungen des Radierers: Arbeitsweise und Breite.
struct EraserEditor: View {
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore

    /// Formular in einem schmalen Fenster.
    var body: some View {
        VStack(alignment: .leading, spacing: WerkSpacing.large) {
            Picker("Radierer", selection: modeBinding) {
                ForEach(EraserMode.allCases) { mode in
                    Text(verbatim: mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("eraser.mode")
            if toolbox.state.eraserMode == .pixel {
                VStack(alignment: .leading, spacing: WerkSpacing.xSmall) {
                    Text("Breite")
                        .font(.subheadline)
                    Slider(value: widthBinding, in: 0...1)
                        .accessibilityIdentifier("eraser.width")
                }
            }
        }
        .padding(WerkSpacing.xLarge)
        .frame(width: 300)
        .presentationCompactAdaptation(.popover)
    }

    /// Bindung für die Arbeitsweise.
    private var modeBinding: Binding<EraserMode> {
        Binding(
            get: { toolbox.state.eraserMode },
            set: { mode in toolbox.update { $0.eraserMode = mode } }
        )
    }

    /// Bindung für die Breite.
    private var widthBinding: Binding<Double> {
        Binding(
            get: { toolbox.state.eraserWidth },
            set: { width in toolbox.update { $0.eraserWidth = width } }
        )
    }
}
