//
//  EditorBars.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.3: Knöpfe zur ersten und zur letzten Seite,
//  Auftragsliste des Notizbuchs vor der ersten Seite; Textfelder nutzen
//  den ganzen Farbspeicher der Stifte, ein langer Druck ersetzt eine Farbe)
//  Geändert: 16.12.2026 (v0.3.1: Farbauswahl am Textfeld beendet die Eingabe)
//  Geändert: 18.12.2026 (v0.3.4: Hinweis, solange ein Symbol auf den Tipp
//  wartet, der seinen Ort bestimmt – SW-38)
//  Geändert: 25.12.2026 (v0.6.1: Hinweis auf nicht lesbare Handschrift, SW-74)
//
//  Zweck: Leisten am unteren Rand des Editors und der Hinweis am oberen Rand.
//  - `PageBar`: zur ersten Seite (im Notizbuch die Auftragsliste), vorige
//    und nächste Seite, zur letzten Seite, Seitenzahl (öffnet die
//    Übersicht) und neue Seite.
//  - `ElementBar`: Einstellungen des gewählten Textfelds (Schriftgröße,
//    Farbe) und Löschen des gewählten Elements.
//  - `PlacementHint`: sagt, dass ein gewähltes Symbol auf einen Tipp
//    wartet, und bietet „Abbrechen“.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, NoteEditorModel,
//  PageCanvas (CanvasProxy), PenToolbar (ColorDots), InkMapping.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Seitenleiste: Seitenübersicht, blättern, Seitenzahl, neue Seite.
struct PageBar: View {
    /// Geöffnetes Dokument mit Seiten: Notiz oder PDF.
    let model: any PagedDocument
    /// Handballenschutz des Dokuments: Die aufgelegte Hand löst keinen Knopf aus (SW-62).
    var hand = HandGuard()
    /// `true`, solange die Seitenübersicht zu sehen ist.
    let isOverviewShown: Bool
    /// Blendet die Seitenübersicht ein oder aus.
    let toggleOverview: () -> Void

    /// Breite der Darstellung (schmal auf dem iPhone und in geteilter Ansicht).
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// Kantenlänge eines Knopfs: schmaler, wenn wenig Platz ist.
    private var buttonWidth: CGFloat {
        horizontalSizeClass == .compact ? 31 : 36
    }

    /// Text der Seitenanzeige.
    ///
    /// - Parameters:
    ///   - listPage: gezeigte Listenseite der Auftragsliste ab 0 oder `nil`.
    ///   - listCount: Anzahl der Listenseiten.
    ///   - pageIndex: Position der gezeigten Seite.
    ///   - pageCount: Anzahl der Seiten.
    /// - Returns: „3 / 12“; auf der Auftragsliste „Aufträge“, bei mehreren Listenseiten mit Zähler.
    static func positionText(listPage: Int?, listCount: Int, pageIndex: Int, pageCount: Int) -> String {
        guard let listPage else {
            return "\(pageCount == 0 ? 0 : pageIndex + 1) / \(pageCount)"
        }
        let name = String(localized: "Aufträge")
        return listCount > 1 ? "\(name) \(listPage + 1)/\(listCount)" : name
    }

    /// Kapsel mit den Knöpfen.
    var body: some View {
        let position = model.positionText
        HStack(spacing: horizontalSizeClass == .compact ? 0 : WerkSpacing.xSmall) {
            button("Seitenübersicht", systemImage: "square.grid.2x2", identifier: "page.overview", isDisabled: !model.isLoaded, action: toggleOverview)
                .foregroundStyle(isOverviewShown ? WerkTheme.accent : Color.primary)
                .accessibilityAddTraits(isOverviewShown ? .isSelected : [])
            Divider()
                .frame(height: 22)
            button(
                model.hasList ? LocalizedStringKey("Zur Auftragsliste") : LocalizedStringKey("Erste Seite"),
                systemImage: "chevron.backward.to.line", identifier: "page.first",
                isDisabled: !model.isLoaded || model.isAtFirst
            ) {
                Task { await model.goToFirst() }
            }
            button("Vorige Seite", systemImage: "chevron.left", identifier: "page.previous", isDisabled: !model.canGoBack) {
                Task { await model.goBack() }
            }
            Button {
                hand.press(toggleOverview)
            } label: {
                Text(verbatim: position)
                    .font(.subheadline.monospacedDigit().weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(minWidth: 60, minHeight: Self.height)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Seite"))
            .accessibilityValue(Text(verbatim: position))
            .accessibilityIdentifier("page.indicator")
            button("Nächste Seite", systemImage: "chevron.right", identifier: "page.next", isDisabled: !model.canGoForward) {
                Task { await model.goForward() }
            }
            button("Letzte Seite", systemImage: "chevron.forward.to.line", identifier: "page.last", isDisabled: !model.isLoaded || model.isAtLast) {
                Task { await model.goToLast() }
            }
            if let addPage = model.addsPage {
                Divider()
                    .frame(height: 22)
                button("Neue Seite", systemImage: "plus", identifier: "page.add", isDisabled: !model.isLoaded) {
                    Task { await addPage() }
                }
            }
        }
        .padding(.horizontal, WerkSpacing.regular)
        .padding(.vertical, PageCanvasView.hasBottomBar ? WerkSpacing.xSmall : 0)
        .background(WerkTheme.card, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("page.bar")
    }

    /// Höhe eines Knopfs: auf dem iPad flacher, weil die Leiste dort über dem Blatt Platz nimmt (SW-62).
    static let height: CGFloat = PageCanvasView.hasBottomBar ? 36 : 32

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
        Button {
            hand.press(action)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: buttonWidth, height: Self.height)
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
    /// Zustand der Stiftleiste mit dem gemeinsamen Farbspeicher.
    let toolbox: ToolboxStore

    /// Platz des Farbspeichers, dessen Farbe gerade ersetzt wird.
    @State private var replacedSlot: PaletteSlot?

    /// Farbe eines Textfelds, wenn sie nicht im Farbspeicher steht.
    ///
    /// - Parameters:
    ///   - colorHex: gespeicherte Farbe des Textfelds oder `nil`.
    ///   - palette: Farbspeicher.
    /// - Returns: die Farbe, wenn sie im Farbspeicher fehlt; sie bleibt dem Textfeld erhalten und wird vor dem Speicher gezeigt.
    static func ownColor(_ colorHex: String?, in palette: [String]) -> String? {
        guard let colorHex, !palette.contains(where: { $0.uppercased() == colorHex.uppercased() }) else {
            return nil
        }
        return colorHex
    }

    /// Breite, die die Farben nebeneinander brauchen.
    ///
    /// - Parameter count: Anzahl der Farben.
    /// - Returns: Breite in Punkt.
    static func colorsWidth(count: Int) -> CGFloat {
        CGFloat(count) * 30 + CGFloat(max(count - 1, 0)) * WerkSpacing.small
    }

    /// Neue Schriftgröße nach einem Schritt, begrenzt auf den zulässigen Bereich.
    ///
    /// - Parameters:
    ///   - size: bisherige Schriftgröße.
    ///   - direction: `1` = größer, `-1` = kleiner.
    /// - Returns: neue Schriftgröße.
    static func steppedFontSize(_ size: Double, direction: Double) -> Double {
        min(max(size + direction * fontStep, minimumFontSize), maximumFontSize)
    }

    /// Leiste passend zum gewählten Element.
    var body: some View {
        if let style = proxy.selectedElement?.shape {
            ShapeBar(proxy: proxy, colors: toolbox.state.colors, style: style)
        } else {
            plainBar
        }
    }

    /// Kapsel mit Schriftgröße und Farben (nur Textfelder) und dem Löschknopf.
    private var plainBar: some View {
        let element = proxy.selectedElement
        return HStack(spacing: WerkSpacing.regular) {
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
                colorRow(selected: element?.colorHex)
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
        .padding(.horizontal, WerkSpacing.large)
        .paletteColorChooser(slot: $replacedSlot, colors: toolbox.state.colors) { index, hex in
            replaceColor(at: index, with: hex)
        }
    }

    /// Farben des gemeinsamen Farbspeichers; davor die eigene Farbe des Textfelds, wenn sie dort nicht steht.
    ///
    /// - Parameter selected: Farbe des gewählten Textfelds.
    /// - Returns: Reihe farbiger Kreise, bei wenig Platz waagerecht verschiebbar.
    private func colorRow(selected: String?) -> some View {
        let colors = toolbox.state.colors
        let own = Self.ownColor(selected, in: colors)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: WerkSpacing.small) {
                if let own {
                    ColorSpot(hex: own, size: 24, isSelected: true, identifier: "element.color.own")
                }
                ForEach(Array(colors.enumerated()), id: \.offset) { index, hex in
                    ColorSpot(
                        hex: hex, size: 24, isSelected: hex.uppercased() == selected?.uppercased(), identifier: "element.color.\(index)",
                        choose: { proxy.updateSelectedElement { $0.colorHex = hex } },
                        replace: {
                            // Die Tastatur würde die Farbauswahl auf kleineren iPads verdecken.
                            proxy.endTyping()
                            replacedSlot = PaletteSlot(index: index)
                        }
                    )
                }
            }
            .padding(.vertical, 1)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .frame(maxWidth: Self.colorsWidth(count: colors.count + (own == nil ? 0 : 1)))
    }

    /// Ersetzt eine Farbe des Farbspeichers und gibt sie dem gewählten Textfeld.
    ///
    /// - Parameters:
    ///   - index: Platz im Farbspeicher.
    ///   - hex: gewählte Farbe.
    private func replaceColor(at index: Int, with hex: String) {
        var chosen: String?
        toolbox.update { chosen = $0.replaceColor(at: index, with: hex) }
        if let chosen {
            proxy.updateSelectedElement { $0.colorHex = chosen }
        }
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

/// Hinweis am oberen Rand, solange ein Symbol, eine Form oder ein Notizzettel auf den Tipp wartet, der den Ort bestimmt.
struct PlacementHint: View {
    /// Zugang zur Zeichenfläche.
    let proxy: CanvasProxy

    /// Hinweistext passend zu dem, was wartet.
    private var hint: String {
        switch proxy.placing {
        case .shape: String(localized: "Tippe auf die Stelle, an der die Form liegen soll.")
        case .slip: String(localized: "Tippe auf die Stelle, an der der Notizzettel liegen soll.")
        default: String(localized: "Tippe auf die Stelle, an der das Symbol liegen soll.")
        }
    }

    /// Hinweistext und „Abbrechen“.
    var body: some View {
        HStack(spacing: WerkSpacing.regular) {
            Image(systemName: "hand.tap")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(verbatim: hint)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("symbol.hint")
            Button("Abbrechen") {
                proxy.cancelPlacing()
            }
            .font(.subheadline.weight(.semibold))
            .accessibilityIdentifier("symbol.cancel")
        }
        .padding(.horizontal, WerkSpacing.large)
        .padding(.vertical, WerkSpacing.small)
        .background(WerkTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .padding(.horizontal, WerkSpacing.large)
    }
}

/// Einmaliger Hinweis am unteren Rand, wie die Formenerkennung bedient wird (SW-44).
///
/// Der Hinweis nimmt keine Berührung an und unterbricht das Schreiben nicht; er verschwindet von selbst.
struct ShapeHint: View {
    /// Zeichen und Hinweistext.
    var body: some View {
        HStack(spacing: WerkSpacing.regular) {
            Image(systemName: "square.on.circle")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("Form zeichnen und den Stift am Ende kurz ruhen lassen")
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, WerkSpacing.large)
        .padding(.vertical, WerkSpacing.small)
        .background(WerkTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .padding(.horizontal, WerkSpacing.large)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("shape.hint")
        .allowsHitTesting(false)
        .transition(.opacity)
    }
}

/// Hinweis auf einer Seite, deren abgelegte Handschrift dieses Gerät nicht lesen kann (SW-74): Sie bleibt erhalten, der Stift schreibt hier nicht.
/// Er nimmt keine Berührung an.
struct UnreadableHint: View {
    /// Zeichen und Hinweistext.
    var body: some View {
        HStack(spacing: WerkSpacing.regular) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("Handschrift auf diesem Gerät nicht lesbar – sie bleibt unverändert, der Stift schreibt hier nicht")
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, WerkSpacing.large)
        .padding(.vertical, WerkSpacing.small)
        .background(WerkTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .padding(.horizontal, WerkSpacing.large)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("unreadable.hint")
        .allowsHitTesting(false)
    }
}
