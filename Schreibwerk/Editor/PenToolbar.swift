//
//  PenToolbar.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 17.12.2026 (v0.3.3: neue Reihenfolge, Kürzen von rechts ins
//  Menü „Mehr“, Stifte durch Halten und Verschieben umordnen);
//  29.12.2026 (v0.7: Tipp, Halten und Rollen auf einem Stift entscheidet
//  der Kern, auch für eine rutschende Stiftspitze, SW-90)
//
//  Zweck: Stiftleiste über der Zeichenfläche – die eigenen Stifte,
//  Radierer, Lasso, Textfelder und Bilder, Lineal, Formenerkennung,
//  Fingerzeichnen, die Lupenleiste und der Zugang zur runden
//  Stiftpalette. Ein Tipp auf den gewählten Stift bzw. Radierer öffnet
//  dessen Einstellungen.
//
//  - `PenToolbar`: die Leiste. Welche Knöpfe Platz haben, rechnet der Kern
//    (`ToolbarLayout`); `PenToolbar.layout` ist die eine Stelle dafür.
//  - `PenToolbarOverflow`: die Einträge des Menüs „Mehr“ für alles, was in
//    der Leiste keinen Platz hat.
//  - `PenMove`: verschiebt einen Stift in der Reihenfolge.
//  - `PenRow`: Plätze der Stifte und Lage des Fingers.
//  - `PenTap`: Tipp auf einen Stift.
//  - `PenEditor`: Einstellungen des gewählten Stifts (Art, Farbe, Stärke).
//  - `EraserEditor`: Einstellungen des Radierers.
//  - `ColorDots`: Farbspeicher als Reihe farbiger Kreise.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, ToolboxStore,
//  PageCanvas (CanvasProxy), PenPressGesture, InkMapping.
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
    /// Welche Knöpfe in der Leiste stehen; was fehlt, steht im Menü „Mehr“ (`PenToolbarOverflow`).
    var layout: ToolbarLayout = PenToolbar.layout(penCount: 0, width: .infinity, hasLens: false)
    /// Zustand der Lupenleiste.
    var isLensOn = false
    /// Schaltet die Lupenleiste um.
    var toggleLens: () -> Void = {}

    /// SF-Symbol der Lupenleiste: vergrößerte Schrift, deutlich anders als die Lupe der Suche.
    static let lensImage = "character.magnify"
    /// Kantenlänge eines Knopfs der Leiste.
    static let buttonSize: CGFloat = 40
    /// Maße der Leiste für die Platzrechnung im Kern.
    static let metrics = ToolbarMetrics(
        button: buttonSize, gap: WerkSpacing.xSmall, separator: 1 + 2 * WerkSpacing.xSmall, margins: 4 * WerkSpacing.large
    )
    /// Größte Breite der Leiste in Punkt: so breit, dass sie mit der Höchstzahl an Stiften alle Knöpfe zeigt.
    static let maxWidth: CGFloat = ToolbarLayout.width(
        penCount: ToolboxState.maximumPens, items: PenBarItem.allCases, metrics: metrics
    ) - 2 * WerkSpacing.large
    /// Name des Koordinatenraums der Reihe der Stifte.
    static let penSpace = "pen.row"

    /// Die eine Stelle für die Rechnung „was hat Platz“: teilt die Knöpfe auf Leiste und Menü „Mehr“ auf.
    ///
    /// - Parameters:
    ///   - penCount: Anzahl der eigenen Stifte.
    ///   - width: Breite der Fläche des Editors.
    ///   - hasLens: `true`, wenn es die Lupenleiste hier gibt.
    /// - Returns: Aufteilung nach der Regel des Kerns (`ToolbarLayout`).
    static func layout(penCount: Int, width: CGFloat, hasLens: Bool) -> ToolbarLayout {
        ToolbarLayout.fit(penCount: penCount, width: min(width, widthLimit ?? width), hasLens: hasLens, metrics: metrics)
    }

    /// Dieselbe Rechnung für eine Leiste mit einer Auswahl von Knöpfen (Stiftleiste des Übens, SW-45).
    ///
    /// - Parameters:
    ///   - penCount: Anzahl der eigenen Stifte.
    ///   - width: Breite der Fläche.
    ///   - items: Knöpfe, die es in dieser Leiste gibt.
    /// - Returns: Aufteilung nach der Regel des Kerns (`ToolbarLayout`).
    static func layout(penCount: Int, width: CGFloat, items: [PenBarItem]) -> ToolbarLayout {
        ToolbarLayout.fit(penCount: penCount, width: min(width, widthLimit ?? width), items: items, metrics: metrics)
    }

    /// Breite, auf die ein Oberflächentest die Rechnung begrenzt, oder `nil`.
    static let widthLimit = testWidthLimit(.current)

    /// Liest die Begrenzung der Breite aus den Startargumenten (`-UITestToolbarWidth <Punkt>`).
    ///
    /// Der Prüflauf nutzt ein großes iPad, auf dem die Leiste immer Platz hat; so belegt er auch das Menü „Mehr“.
    /// Wie alle Vorgaben der Oberflächentests gilt das nur im Debug-Bau (`TestArguments`).
    ///
    /// - Parameter arguments: Startargumente, soweit sie wirken dürfen.
    /// - Returns: Breite in Punkt oder `nil`.
    static func testWidthLimit(_ arguments: TestArguments) -> CGFloat? {
        arguments.value(of: "-UITestToolbarWidth").flatMap { Double($0) }.map { CGFloat($0) }
    }

    /// `true`, solange die Einstellungen des gewählten Stifts offen sind.
    @State private var isPenEditorShown = false
    /// `true`, solange die Einstellungen des Radierers offen sind.
    @State private var isEraserEditorShown = false
    /// Stift, der gerade gehalten und verschoben wird.
    @State private var draggedPen: UUID?
    /// Versatz des gehaltenen Stifts gegenüber seinem Platz.
    @State private var dragOffset: CGFloat = 0
    /// Abstand des Fingers von der Mitte des gehaltenen Stifts beim Anheben.
    @State private var dragGrip: CGFloat?

    /// Kantenlänge eines Knopfs der Leiste.
    private let buttonSize = PenToolbar.buttonSize

    /// Leiste als Karte; bei wenig Platz waagerecht verschiebbar.
    var body: some View {
        let state = toolbox.state
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: WerkSpacing.xSmall) {
                HStack(spacing: WerkSpacing.xSmall) {
                    ForEach(Array(state.pens.enumerated()), id: \.element.id) { index, pen in
                        penButton(pen, index: index, state: state)
                    }
                }
                .coordinateSpace(.named(Self.penSpace))
                addPenMenu(state)
                ForEach(1...3, id: \.self) { group in
                    let items = layout.visible.filter { $0.group == group }
                    if !items.isEmpty {
                        separator
                        ForEach(items, id: \.self) { item in
                            itemButton(item, state: state)
                        }
                    }
                }
            }
            .padding(.horizontal, WerkSpacing.large)
            .padding(.vertical, WerkSpacing.small)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .scrollDisabled(draggedPen != nil)
        .background(WerkTheme.card, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .frame(maxWidth: Self.maxWidth)
        .padding(.horizontal, WerkSpacing.large)
    }

    /// Knopf eines Werkzeugs oder einer Einstellung hinter den Stiften.
    ///
    /// - Parameters:
    ///   - item: Knopf.
    ///   - state: Zustand der Stiftleiste.
    /// - Returns: Knopf in der Gestalt der Leiste.
    @ViewBuilder
    private func itemButton(_ item: PenBarItem, state: ToolboxState) -> some View {
        switch item {
        case .lens:
            toggleButton(title: "Lupe", systemImage: Self.lensImage, isOn: isLensOn, identifier: "editor.lens", action: toggleLens)
        case .eraser:
            eraserButton(state)
        case .lasso:
            toolButton(.lasso, title: "Lasso", systemImage: "lasso", state: state)
        case .elements:
            toolButton(.elements, title: "Textfelder, Bilder und Formen", systemImage: "textformat", state: state)
        case .shapes:
            toggleButton(title: "Formenerkennung", systemImage: "square.on.circle", isOn: state.isShapeAssistOn, identifier: "tool.shapes") {
                toolbox.toggleShapeAssist()
            }
        case .finger:
            toggleButton(title: "Mit dem Finger zeichnen", systemImage: "hand.draw", isOn: state.isFingerDrawingOn, identifier: "tool.finger") {
                toolbox.update { $0.isFingerDrawingOn.toggle() }
            }
        case .ruler:
            toggleButton(title: "Lineal", systemImage: "ruler", isOn: isRulerOn, identifier: "tool.ruler") {
                isRulerOn.toggle()
            }
        case .ring:
            toggleButton(title: "Stiftpalette", systemImage: "circle.hexagongrid", isOn: proxy.isRingShown, identifier: "tool.ring") {
                proxy.toggleRing()
            }
        }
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
    /// Halten und Verschieben ändert die Reihenfolge der Stifte (SW-29);
    /// für Bedienungshilfen gibt es dafür die Aktionen „Nach links“ und
    /// „Nach rechts“.
    ///
    /// - Parameters:
    ///   - pen: Stift.
    ///   - index: Position in der Leiste.
    ///   - state: Zustand der Stiftleiste.
    /// - Returns: Knopf; ein Tipp wählt, ein weiterer öffnet die Einstellungen.
    private func penButton(_ pen: PenPreset, index: Int, state: ToolboxState) -> some View {
        let isSelected = state.activeTool == .pen && state.selectedPenID == pen.id
        let isDragged = draggedPen == pen.id
        let tap = PenTap(toolbox: toolbox, penID: pen.id, isEditorShown: $isPenEditorShown)
        return VStack(spacing: 3) {
            Image(systemName: pen.kind.systemImage)
                .font(.system(size: 17, weight: .medium))
            Capsule()
                .fill(Color(uiColor: InkMapping.color(hex: pen.colorHex)))
                .frame(width: 22, height: 2 + 4 * pen.width)
                .overlay(Capsule().stroke(Color.primary.opacity(0.15), lineWidth: 0.5))
        }
        .frame(width: buttonSize, height: buttonSize)
        .background(highlight(isSelected || isDragged))
        .contentShape(Rectangle())
        .scaleEffect(isDragged ? 1.15 : 1)
        .offset(x: isDragged ? dragOffset : 0)
        .zIndex(isDragged ? 1 : 0)
        // Kein Knopf von SwiftUI: Der bekäme neben dem Halten den Tipp nicht verlässlich (SW-90). Ob die Berührung ein
        // Tipp, ein Halten oder ein Rollen ist, entscheidet der Kern (`PenPress`).
        .gesture(PenPressGesture(
            space: Self.penSpace, tapped: tap.perform, dragged: { dragPen(pen.id, fingerX: $0, isMoved: $1) }, dropped: endPenDrag
        ))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: pen.kind.displayName))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("pen.\(index)")
        .accessibilityAction(.default, tap.perform)
        .accessibilityAction(named: Text("Nach links"), PenMove(toolbox: toolbox, penID: pen.id, step: -1).perform)
        .accessibilityAction(named: Text("Nach rechts"), PenMove(toolbox: toolbox, penID: pen.id, step: 1).perform)
        // Dialog: stiftleiste.fenster.stift
        .popover(isPresented: isSelected ? $isPenEditorShown : .constant(false)) {
            PenEditor(toolbox: toolbox)
        }
    }

    /// Führt den gehaltenen Stift mit dem Finger: Er wandert auf den Platz, über dem der Finger liegt.
    ///
    /// Maßgeblich ist die Lage des Fingers in der Reihe der Stifte, nicht der Weg seit dem Anheben: Wird das
    /// Halten verspätet erkannt, während der Finger schon unterwegs ist, kommt der Stift trotzdem dort an.
    ///
    /// - Parameters:
    ///   - penID: gehaltener Stift.
    ///   - fingerX: Lage des Fingers in der Reihe der Stifte.
    ///   - isMoved: `true`, sobald der Stift den Platz wechseln darf; ein kleines Rutschen ordnet nicht um (SW-90).
    private func dragPen(_ penID: UUID, fingerX: CGFloat, isMoved: Bool) {
        if draggedPen != penID {
            draggedPen = penID
            dragGrip = nil
        }
        guard let index = toolbox.state.pens.firstIndex(where: { $0.id == penID }) else {
            return
        }
        let row = PenRow(button: buttonSize, gap: WerkSpacing.xSmall, count: toolbox.state.pens.count)
        let grip = dragGrip ?? row.grip(of: fingerX, at: index)
        dragGrip = grip
        let target = isMoved ? row.slot(at: fingerX) : index
        var place = index
        if target != index {
            let done = withAnimation(WerkAnimation.standard) {
                PenMove(toolbox: toolbox, penID: penID, step: target - index).performCounting()
            }
            place = index + done
        }
        dragOffset = fingerX - grip - row.center(of: place)
    }

    /// Lässt den gehaltenen Stift auf seinem neuen Platz los; ohne gehaltenen Stift (nach einem Tipp) ändert sich nichts.
    private func endPenDrag() {
        guard draggedPen != nil else {
            return
        }
        withAnimation(WerkAnimation.standard) {
            draggedPen = nil
            dragOffset = 0
        }
        dragGrip = nil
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
    /// Ersetzt die Farbe eines Platzes durch eine andere (langer Druck); `nil`, wenn das hier nicht geht.
    var replace: ((Int) -> Void)?

    /// Sechs Kreise je Zeile.
    private let columns = Array(repeating: GridItem(.flexible(), spacing: WerkSpacing.regular), count: 6)

    /// Kreise; die gewählte Farbe trägt einen Ring.
    var body: some View {
        LazyVGrid(columns: columns, spacing: WerkSpacing.regular) {
            ForEach(Array(colors.enumerated()), id: \.offset) { index, hex in
                ColorSpot(
                    hex: hex, size: 30, isSelected: hex.uppercased() == selected.uppercased(), identifier: "color.\(index)",
                    choose: { choose(hex) },
                    replace: replace.map { action in { action(index) } }
                )
            }
        }
    }
}

/// Einstellungen des gewählten Stifts: Art, Farbe und Stärke.
struct PenEditor: View {
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore

    /// Platz des Farbspeichers, dessen Farbe gerade ersetzt wird.
    @State private var replacedSlot: PaletteSlot?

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
            ColorDots(
                colors: toolbox.state.colors, selected: pen.colorHex,
                choose: { hex in toolbox.update { $0.updateSelectedPen(colorHex: hex) } },
                replace: { index in replacedSlot = PaletteSlot(index: index) }
            )
            .paletteColorChooser(slot: $replacedSlot, colors: toolbox.state.colors) { index, hex in
                toolbox.update { state in
                    if let chosen = state.replaceColor(at: index, with: hex) {
                        state.updateSelectedPen(colorHex: chosen)
                    }
                }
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

/// Verschiebt einen Stift in der Reihenfolge der Stiftleiste (Halten und Verschieben, Bedienungshilfen, runde Stiftpalette).
struct PenMove {
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Stift, der wandert.
    let penID: UUID
    /// Plätze nach rechts (positiv) oder links (negativ).
    let step: Int

    /// Verschiebt den Stift, soweit die Leiste reicht.
    ///
    /// - Returns: Plätze, um die er tatsächlich gewandert ist.
    @discardableResult
    func performCounting() -> Int {
        let pens = toolbox.state.pens
        guard let index = pens.firstIndex(where: { $0.id == penID }) else {
            return 0
        }
        let target = min(max(index + step, 0), pens.count - 1)
        guard target != index else {
            return 0
        }
        toolbox.update { $0.movePen(from: index, to: target) }
        return target - index
    }

    /// Verschiebt den Stift (Aktion der Bedienungshilfen).
    func perform() {
        performCounting()
    }
}

/// Reihe der Stifte in der Leiste: rechnet zwischen der Lage des Fingers und den Plätzen um.
struct PenRow {
    /// Breite eines Knopfs.
    let button: CGFloat
    /// Abstand zweier Knöpfe.
    let gap: CGFloat
    /// Zahl der Stifte.
    let count: Int

    /// Platz, über dem der Finger liegt.
    ///
    /// - Parameter x: Lage des Fingers, gemessen vom Anfang der Reihe.
    /// - Returns: Platz; die Lücke zwischen zwei Knöpfen teilen sich die Nachbarn, außerhalb der Reihe gilt ihr Ende.
    func slot(at x: CGFloat) -> Int {
        let slot = Int(((x + gap / 2) / (button + gap)).rounded(.down))
        return min(max(slot, 0), max(count - 1, 0))
    }

    /// Mitte eines Platzes.
    ///
    /// - Parameter slot: Platz.
    /// - Returns: Lage der Mitte, gemessen vom Anfang der Reihe.
    func center(of slot: Int) -> CGFloat {
        CGFloat(slot) * (button + gap) + button / 2
    }

    /// Abstand des Fingers von der Mitte des gehaltenen Stifts.
    ///
    /// - Parameters:
    ///   - x: Lage des Fingers.
    ///   - slot: Platz des gehaltenen Stifts.
    /// - Returns: Abstand, höchstens eine halbe Knopfbreite – der Finger lag beim Halten auf dem Knopf.
    func grip(of x: CGFloat, at slot: Int) -> CGFloat {
        min(max(x - center(of: slot), -button / 2), button / 2)
    }
}

/// Tipp auf einen Stift der Leiste, für die Geste und die Bedienungshilfen derselbe.
struct PenTap {
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Getippter Stift.
    let penID: UUID
    /// Einstellungen des gewählten Stifts geöffnet.
    let isEditorShown: Binding<Bool>

    /// Wählt den Stift; ist er schon gewählt, öffnen sich seine Einstellungen.
    func perform() {
        guard toolbox.state.pens.contains(where: { $0.id == penID }) else {
            return
        }
        let state = toolbox.state
        if state.activeTool == .pen && state.selectedPenID == penID {
            isEditorShown.wrappedValue = true
        } else {
            toolbox.update { $0.selectPen(penID) }
        }
    }
}

/// Einträge des Menüs „Mehr“ für die Knöpfe, die in der Stiftleiste keinen Platz haben – in der Reihenfolge der Leiste.
struct PenToolbarOverflow: View {
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Zugang zur Zeichenfläche.
    let proxy: CanvasProxy
    /// Lineal eingeblendet.
    @Binding var isRulerOn: Bool
    /// Knöpfe, die im Menü stehen.
    let items: [PenBarItem]
    /// Zustand der Lupenleiste.
    var isLensOn = false
    /// `true`, solange sich die Lupe nicht einschalten lässt (Blatt verdeckt).
    var isLensDisabled = false
    /// Schaltet die Lupenleiste um.
    var toggleLens: () -> Void = {}

    /// Ein Schalter je Knopf; was eingeschaltet ist, trägt den Haken.
    var body: some View {
        ForEach(items, id: \.self) { item in
            switch item {
            case .lens:
                entry("Lupe", PenToolbar.lensImage, "editor.lens", isOn: isLensOn, toggle: toggleLens)
                    .disabled(isLensDisabled)
            case .eraser:
                // Der Radierer verlässt die Leiste nie.
                EmptyView()
            case .lasso:
                entry("Lasso", "lasso", "tool.lasso", isOn: toolbox.state.activeTool == .lasso, toggle: Self.chooser(.lasso, toolbox))
            case .elements:
                entry(
                    "Textfelder, Bilder und Formen", "textformat", "tool.elements",
                    isOn: toolbox.state.activeTool == .elements, toggle: Self.chooser(.elements, toolbox)
                )
            case .shapes:
                entry("Formenerkennung", "square.on.circle", "tool.shapes", isOn: toolbox.state.isShapeAssistOn) {
                    toolbox.toggleShapeAssist()
                }
            case .finger:
                entry("Mit dem Finger zeichnen", "hand.draw", "tool.finger", isOn: toolbox.state.isFingerDrawingOn) {
                    toolbox.update { $0.isFingerDrawingOn.toggle() }
                }
            case .ruler:
                entry("Lineal", "ruler", "tool.ruler", isOn: isRulerOn) {
                    isRulerOn.toggle()
                }
            case .ring:
                entry("Stiftpalette", "circle.hexagongrid", "tool.ring", isOn: proxy.isRingShown) {
                    proxy.toggleRing()
                }
            }
        }
    }

    /// Wählt ein Werkzeug; ein zweites Mal gewählt, kehrt die Leiste zum Stift zurück.
    ///
    /// - Parameters:
    ///   - tool: Werkzeug.
    ///   - toolbox: Zustand der Stiftleiste.
    /// - Returns: Umschalter.
    static func chooser(_ tool: ActiveTool, _ toolbox: ToolboxStore) -> () -> Void {
        {
            toolbox.update { $0.select($0.activeTool == tool ? .pen : tool) }
        }
    }

    /// Eintrag des Menüs.
    ///
    /// - Parameters:
    ///   - title: Beschriftung.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests – dieselbe wie in der Leiste.
    ///   - isOn: eingeschaltet bzw. gewählt.
    ///   - toggle: schaltet um.
    /// - Returns: Schalter mit Haken.
    private func entry(
        _ title: LocalizedStringKey, _ systemImage: String, _ identifier: String, isOn: Bool, toggle: @escaping () -> Void
    ) -> some View {
        Toggle(isOn: Binding(get: { isOn }, set: { _ in toggle() })) {
            Label(title, systemImage: systemImage)
        }
        .accessibilityIdentifier(identifier)
    }
}
