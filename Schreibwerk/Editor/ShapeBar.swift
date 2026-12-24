//
//  ShapeBar.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.8, SW-61)
//
//  Zweck: Leiste der gewählten Form und Einfügen von Formen.
//  - `ShapeBar`: Füllfarbe, Deckkraft, Linienfarbe, Linienstärke,
//    Duplizieren und Löschen. Linie und Füllung können nicht beide fehlen.
//  - `ShapeColors`: Farben des gemeinsamen Farbspeichers mit „Keine“.
//  - `ShapeMemory`: Aussehen, mit dem eine neue Form beginnt – die zuletzt
//    benutzten Werte dieses Geräts.
//  - `ShapeMenu`: Untermenü „Form“ im Menü „Einfügen“.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, CanvasProxy,
//  ToolboxStore, ColorChooser (ColorSpot), InkMapping.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Merkt je Gerät, wie eine neue Form aussieht.
nonisolated enum ShapeMemory {
    /// Schlüssel in den Einstellungen des Geräts.
    static let key = "shape.style"

    /// Aussehen einer neuen Form.
    ///
    /// - Parameters:
    ///   - outline: Umriss.
    ///   - penHex: Farbe des gewählten Stifts; sie gilt, solange noch nichts gemerkt ist.
    ///   - defaults: Einstellungen des Geräts.
    /// - Returns: zuletzt benutzte Werte, sonst 25 % Füllung in der Farbe des Stifts mit mittlerer Linie.
    static func style(_ outline: ShapeLook.Outline, penHex: String, defaults: UserDefaults = .standard) -> ShapeLook {
        var style = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(ShapeLook.self, from: $0) }
            ?? ShapeLook(outline: outline, fillHex: penHex, lineHex: penHex)
        style.outline = outline
        return style
    }

    /// Merkt das Aussehen einer eingefügten oder geänderten Form.
    ///
    /// - Parameters:
    ///   - style: Aussehen.
    ///   - defaults: Einstellungen des Geräts.
    static func remember(_ style: ShapeLook, defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(style), forKey: key)
    }
}

/// Untermenü „Form“ mit Rechteck und Ellipse; ein Tipp auf das Blatt bestimmt danach die Stelle.
struct ShapeMenu: View {
    /// Zugang zur Zeichenfläche.
    let proxy: CanvasProxy
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore

    /// Zwei Einträge.
    var body: some View {
        // Dialog: editor.menue.form
        Menu {
            ForEach(ShapeLook.Outline.allCases, id: \.self) { outline in
                Button {
                    insert(outline)
                } label: {
                    Label(outline.displayName, systemImage: outline.systemImage)
                }
                .accessibilityIdentifier("insert.shape.\(outline.rawValue)")
            }
        } label: {
            Label("Form", systemImage: "square.on.circle")
        }
        .accessibilityIdentifier("insert.shape")
    }

    /// Wartet mit der Form auf den Tipp und wechselt danach in den Modus, in dem sie sich ändern lässt.
    ///
    /// - Parameter outline: Umriss.
    private func insert(_ outline: ShapeLook.Outline) {
        let style = ShapeMemory.style(outline, penHex: toolbox.state.selectedPen.colorHex)
        proxy.beginPlacing(style) {
            ShapeMemory.remember(style)
            toolbox.update { $0.select(.elements) }
        }
    }
}

/// Farben des Farbspeichers und „Keine“ für Füllung oder Linie.
struct ShapeColors: View {
    /// Überschrift.
    let title: LocalizedStringKey
    /// Farbspeicher.
    let colors: [String]
    /// Gewählte Farbe; `nil` = keine.
    let selected: String?
    /// `false`, wenn „Keine“ nicht geht, weil die Form sonst weder Linie noch Füllung hätte.
    let allowsNone: Bool
    /// Anfang der Kennungen für Oberflächentests.
    let identifier: String
    /// Wählt eine Farbe oder keine.
    let choose: (String?) -> Void

    /// Überschrift, Farbkreise und „Keine“.
    var body: some View {
        VStack(alignment: .leading, spacing: WerkSpacing.regular) {
            Text(title)
                .font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(38)), count: 6), spacing: WerkSpacing.regular) {
                ForEach(Array(colors.enumerated()), id: \.offset) { index, hex in
                    ColorSpot(
                        hex: hex, size: 28, isSelected: hex.uppercased() == selected?.uppercased(), identifier: "\(identifier).\(index)",
                        choose: { choose(hex) }
                    )
                }
            }
            Button {
                choose(nil)
            } label: {
                Label("Keine", systemImage: selected == nil ? "checkmark.circle.fill" : "circle.slash")
            }
            .disabled(!allowsNone)
            .accessibilityIdentifier("\(identifier).none")
        }
        .padding(WerkSpacing.large)
        .presentationCompactAdaptation(.popover)
    }
}

/// Leiste der gewählten Form.
struct ShapeBar: View {
    /// Zugang zur Zeichenfläche.
    let proxy: CanvasProxy
    /// Gemeinsamer Farbspeicher.
    let colors: [String]
    /// Aussehen der gewählten Form.
    let style: ShapeLook

    /// `true`, solange die Farben der Füllung zu sehen sind.
    @State private var isFillShown = false
    /// `true`, solange die Farben der Linie zu sehen sind.
    @State private var isLineShown = false

    /// Name einer Linienstärke.
    ///
    /// - Parameter width: Stärke in Punkt.
    /// - Returns: „Dünn“, „Mittel“ oder „Dick“.
    static func lineName(_ width: Double) -> String {
        switch width {
        case ..<2: String(localized: "Dünn")
        case ..<4.5: String(localized: "Mittel")
        default: String(localized: "Dick")
        }
    }

    /// Ändert das Aussehen der gewählten Form und merkt es für neue Formen.
    ///
    /// - Parameter change: Änderung.
    private func update(_ change: (inout ShapeLook) -> Void) {
        var changed = style
        change(&changed)
        guard changed != style else {
            return
        }
        ShapeMemory.remember(changed)
        proxy.updateSelectedElement { $0.shape = changed }
    }

    /// Kapsel mit den Knöpfen; auf schmalen Geräten lässt sie sich waagerecht verschieben.
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: WerkSpacing.regular) {
                swatch("Füllung", hex: style.fillHex, opacity: style.fillOpacity, isRing: false, identifier: "shape.fill") {
                    isFillShown = true
                }
                // Dialog: editor.fenster.formFuellung
                .popover(isPresented: $isFillShown) {
                    ShapeColors(title: "Füllung", colors: colors, selected: style.fillHex, allowsNone: style.lineHex != nil, identifier: "shape.fill") { hex in
                        update { $0.setFill(hex) }
                        isFillShown = false
                    }
                }
                // Dialog: editor.menue.formDeckkraft
                Menu {
                    Picker("Deckkraft der Füllung", selection: Binding(get: { style.fillOpacity }, set: { value in update { $0.fillOpacity = value } })) {
                        ForEach(ShapeLook.opacities, id: \.self) { value in
                            Text(verbatim: "\(Int(value * 100)) %").tag(value)
                        }
                    }
                } label: {
                    Text(verbatim: "\(Int(style.fillOpacity * 100)) %")
                        .font(.subheadline.monospacedDigit().weight(.medium))
                        .frame(minWidth: 48, minHeight: 34)
                }
                .disabled(style.fillHex == nil)
                .accessibilityLabel(Text("Deckkraft der Füllung"))
                .accessibilityValue(Text(verbatim: "\(Int(style.fillOpacity * 100)) %"))
                .accessibilityIdentifier("shape.opacity")
                Divider()
                    .frame(height: 22)
                swatch("Linie", hex: style.lineHex, opacity: 1, isRing: true, identifier: "shape.line") {
                    isLineShown = true
                }
                // Dialog: editor.fenster.formLinie
                .popover(isPresented: $isLineShown) {
                    ShapeColors(title: "Linie", colors: colors, selected: style.lineHex, allowsNone: style.fillHex != nil, identifier: "shape.line") { hex in
                        update { $0.setLine(hex) }
                        isLineShown = false
                    }
                }
                // Dialog: editor.menue.formStaerke
                Menu {
                    Picker("Linienstärke", selection: Binding(get: { style.lineWidth }, set: { value in update { $0.lineWidth = value } })) {
                        ForEach(ShapeLook.lineWidths, id: \.self) { value in
                            Text(verbatim: Self.lineName(value)).tag(value)
                        }
                    }
                } label: {
                    Image(systemName: "lineweight")
                        .font(.system(size: 16, weight: .medium))
                        .frame(width: 34, height: 34)
                }
                .disabled(style.lineHex == nil)
                .accessibilityLabel(Text("Linienstärke"))
                .accessibilityValue(Text(verbatim: Self.lineName(style.lineWidth)))
                .accessibilityIdentifier("shape.width")
                Divider()
                    .frame(height: 22)
                button("Duplizieren", systemImage: "plus.square.on.square", identifier: "shape.duplicate") {
                    proxy.duplicateSelectedShape()
                }
                button("Löschen", systemImage: "trash", identifier: "element.remove") {
                    proxy.deleteSelectedElement()
                }
                .foregroundStyle(.red)
            }
            .padding(.horizontal, WerkSpacing.large)
            .padding(.vertical, WerkSpacing.small)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 380)
        .background(WerkTheme.card, in: Capsule())
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .padding(.horizontal, WerkSpacing.large)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("shape.bar")
    }

    /// Knopf mit einer Farbe: gefüllter Kreis für die Füllung, Ring für die Linie, durchgestrichen ohne Farbe.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - hex: Farbe oder `nil`.
    ///   - opacity: Deckkraft.
    ///   - isRing: `true` zeichnet einen Ring.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - action: Aktion beim Tippen.
    /// - Returns: Knopf.
    private func swatch(_ title: LocalizedStringKey, hex: String?, opacity: Double, isRing: Bool, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if let hex {
                    let color = Color(uiColor: InkMapping.color(hex: hex))
                    if isRing {
                        Circle().strokeBorder(color, lineWidth: 5)
                    } else {
                        Circle().fill(color.opacity(opacity)).overlay(Circle().stroke(Color.primary.opacity(0.25), lineWidth: 0.5))
                    }
                } else {
                    Image(systemName: "circle.slash")
                        .resizable()
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 24, height: 24)
            .frame(width: 34, height: 34)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityValue(hex.map { Text(verbatim: $0) } ?? Text("Keine"))
        .accessibilityIdentifier(identifier)
    }

    /// Knopf der Leiste.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - action: Aktion beim Tippen.
    /// - Returns: Knopf.
    private func button(_ title: LocalizedStringKey, systemImage: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .medium))
                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(identifier)
    }
}
