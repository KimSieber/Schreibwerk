//
//  EditorBars.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Leisten am unteren Rand des Editors.
//  - `PageBar`: vorige und nächste Seite, Seitenzahl (öffnet die
//    Übersicht) und neue Seite.
//  - `ElementBar`: Einstellungen des gewählten Textfelds (Schriftgröße,
//    Farbe) und Löschen des gewählten Elements.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, NoteEditorModel,
//  PageCanvas (CanvasProxy), PenToolbar (ColorDots), InkMapping.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Seitenleiste: Seitenübersicht, blättern, Seitenzahl, neue Seite.
struct PageBar: View {
    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel
    /// `true`, solange die Seitenübersicht zu sehen ist.
    let isOverviewShown: Bool
    /// Blendet die Seitenübersicht ein oder aus.
    let toggleOverview: () -> Void

    /// Kapsel mit den Knöpfen.
    var body: some View {
        HStack(spacing: WerkSpacing.xSmall) {
            button("Seitenübersicht", systemImage: "square.grid.2x2", identifier: "page.overview", isDisabled: !model.isLoaded, action: toggleOverview)
                .foregroundStyle(isOverviewShown ? WerkTheme.accent : Color.primary)
                .accessibilityAddTraits(isOverviewShown ? .isSelected : [])
            Divider()
                .frame(height: 22)
            button("Vorige Seite", systemImage: "chevron.left", identifier: "page.previous", isDisabled: model.pageIndex <= 0) {
                Task { await model.goToPage(model.pageIndex - 1) }
            }
            Button {
                toggleOverview()
            } label: {
                Text(verbatim: "\(model.pageCount == 0 ? 0 : model.pageIndex + 1) / \(model.pageCount)")
                    .font(.subheadline.monospacedDigit().weight(.medium))
                    .frame(minWidth: 64, minHeight: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Seite"))
            .accessibilityValue(Text(verbatim: "\(model.pageIndex + 1) / \(model.pageCount)"))
            .accessibilityIdentifier("page.indicator")
            button("Nächste Seite", systemImage: "chevron.right", identifier: "page.next", isDisabled: model.pageIndex >= model.pageCount - 1) {
                Task { await model.goToPage(model.pageIndex + 1) }
            }
            Divider()
                .frame(height: 22)
            button("Neue Seite", systemImage: "plus", identifier: "page.add", isDisabled: !model.isLoaded) {
                Task { await model.addPage() }
            }
        }
        .padding(.horizontal, WerkSpacing.regular)
        .padding(.vertical, WerkSpacing.xSmall)
        .background(WerkTheme.card, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }

    /// Knopf der Seitenleiste.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - isDisabled: Knopf gesperrt.
    ///   - action: Aktion beim Tippen.
    /// - Returns: Knopf.
    private func button(
        _ title: LocalizedStringKey, systemImage: String, identifier: String, isDisabled: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.35 : 1)
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(identifier)
    }
}

/// Leiste zum gewählten Textfeld oder Bild.
struct ElementBar: View {
    /// Kleinste Schriftgröße eines Textfelds in Punkt.
    static let minimumFontSize: Double = 8
    /// Größte Schriftgröße eines Textfelds in Punkt.
    static let maximumFontSize: Double = 72
    /// Schritt beim Ändern der Schriftgröße.
    static let fontStep: Double = 2

    /// Zugang zur Zeichenfläche.
    let proxy: CanvasProxy
    /// Farbspeicher der Stiftleiste.
    let colors: [String]

    /// Neue Schriftgröße nach einem Schritt, begrenzt auf den zulässigen Bereich.
    ///
    /// - Parameters:
    ///   - size: bisherige Schriftgröße.
    ///   - direction: `1` = größer, `-1` = kleiner.
    /// - Returns: neue Schriftgröße.
    static func steppedFontSize(_ size: Double, direction: Double) -> Double {
        min(max(size + direction * fontStep, minimumFontSize), maximumFontSize)
    }

    /// Kapsel mit Schriftgröße und Farben (nur Textfelder) und dem Löschknopf.
    var body: some View {
        let element = proxy.selectedElement
        HStack(spacing: WerkSpacing.regular) {
            if element?.kind == .text {
                barButton("Schrift kleiner", systemImage: "textformat.size.smaller", identifier: "element.smaller") {
                    changeFontSize(-1)
                }
                Text(verbatim: "\(Int(element?.fontSize ?? PageElement.defaultFontSize))")
                    .font(.subheadline.monospacedDigit())
                    .frame(minWidth: 24)
                barButton("Schrift größer", systemImage: "textformat.size.larger", identifier: "element.larger") {
                    changeFontSize(1)
                }
                Divider()
                    .frame(height: 22)
                ForEach(Array(colors.prefix(6).enumerated()), id: \.offset) { index, hex in
                    Button {
                        proxy.updateSelectedElement { $0.colorHex = hex }
                    } label: {
                        Circle()
                            .fill(Color(uiColor: InkMapping.color(hex: hex)))
                            .frame(width: 24, height: 24)
                            .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 0.5))
                            .padding(2)
                            .overlay(Circle().stroke(WerkTheme.accent, lineWidth: hex.uppercased() == element?.colorHex?.uppercased() ? 2 : 0))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: hex))
                    .accessibilityIdentifier("element.color.\(index)")
                }
                Divider()
                    .frame(height: 22)
            }
            barButton("Löschen", systemImage: "trash", identifier: "element.remove") {
                proxy.deleteSelectedElement()
            }
            .foregroundStyle(.red)
        }
        .padding(.horizontal, WerkSpacing.large)
        .padding(.vertical, WerkSpacing.small)
        .background(WerkTheme.card, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }

    /// Ändert die Schriftgröße des gewählten Textfelds um einen Schritt.
    ///
    /// - Parameter direction: `1` = größer, `-1` = kleiner.
    private func changeFontSize(_ direction: Double) {
        proxy.updateSelectedElement { element in
            element.fontSize = Self.steppedFontSize(element.fontSize ?? PageElement.defaultFontSize, direction: direction)
        }
    }

    /// Knopf der Leiste.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - action: Aktion beim Tippen.
    /// - Returns: Knopf.
    private func barButton(_ title: LocalizedStringKey, systemImage: String, identifier: String, action: @escaping () -> Void) -> some View {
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
