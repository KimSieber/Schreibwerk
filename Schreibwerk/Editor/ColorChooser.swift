//
//  ColorChooser.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.3)
//
//  Zweck: Gemeinsamer Farbspeicher für Stifte und Textfelder.
//  - `ColorSpot`: farbiger Kreis des Farbspeichers – ein Tipp wählt die
//    Farbe, ein langer Druck ersetzt sie durch eine andere.
//  - `ColorChooser`: Farbauswahl des Systems für einen Platz des
//    Farbspeichers.
//  - `PaletteSlot`: Platz, dessen Farbe gerade ersetzt wird.
//
//  Abgrenzung: Regeln des Farbspeichers → Kern (ToolboxState.replaceColor);
//  „Eigene Farbe“ des Stifts → PenEditor.
//
//  Abhängigkeiten: SwiftUI, UIKit, WerkDesign, InkMapping.
//

import SwiftUI
import UIKit
import WerkDesign

/// Platz des Farbspeichers, dessen Farbe ersetzt wird.
struct PaletteSlot: Identifiable, Equatable {
    /// Position im Farbspeicher.
    let index: Int

    /// Kennung für die Anzeige des Fensters.
    var id: Int {
        index
    }
}

/// Farbiger Kreis des Farbspeichers.
struct ColorSpot: View {
    /// Dauer des langen Drucks in Sekunden.
    static let pressDuration = 0.5

    /// Farbe als Hex-Text.
    let hex: String
    /// Durchmesser des Kreises in Punkt.
    let size: CGFloat
    /// `true`, wenn die Farbe gewählt ist.
    let isSelected: Bool
    /// Kennung für Oberflächentests.
    let identifier: String
    /// Wählt die Farbe; `nil`, wenn der Kreis nur anzeigt (eigene Farbe eines Textfelds).
    var choose: (() -> Void)?
    /// Ersetzt die Farbe durch eine andere; `nil`, wenn der Kreis zu keinem Platz des Farbspeichers gehört.
    var replace: (() -> Void)?

    /// Kreis; die gewählte Farbe trägt einen Ring.
    var body: some View {
        Circle()
            .fill(Color(uiColor: InkMapping.color(hex: hex)))
            .frame(width: size, height: size)
            .overlay(Circle().stroke(Color.primary.opacity(0.18), lineWidth: 0.5))
            .padding(3)
            .overlay(Circle().stroke(WerkTheme.accent, lineWidth: isSelected ? 2 : 0))
            .contentShape(Circle())
            .onTapGesture(perform: select)
            .onLongPressGesture(minimumDuration: Self.pressDuration, perform: requestReplace)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: hex))
            .accessibilityHint(replace == nil ? Text(verbatim: "") : Text("Ein langer Druck ersetzt die Farbe"))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction(named: Text("Farbe ersetzen"), requestReplace)
            .accessibilityIdentifier(identifier)
    }

    /// Wählt die Farbe, wenn der Kreis eine Wahl anbietet.
    private func select() {
        choose?()
    }

    /// Öffnet das Ersetzen der Farbe – nach langem Druck oder über die Bedienungshilfen.
    private func requestReplace() {
        replace?()
    }
}

/// Farbauswahl des Systems für einen Platz des Farbspeichers.
struct ColorChooser: UIViewControllerRepresentable {
    /// Bisherige Farbe als Hex-Text.
    let colorHex: String
    /// Meldet die gewählte Farbe als Hex-Text.
    let onPick: (String) -> Void

    /// Legt den Vermittler an.
    ///
    /// - Returns: Vermittler, der die Wahl weitergibt.
    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    /// Legt die Farbauswahl an.
    ///
    /// - Parameter context: Umgebung der Ansicht.
    /// - Returns: Farbauswahl ohne Deckkraft, mit der bisherigen Farbe.
    func makeUIViewController(context: Context) -> UIColorPickerViewController {
        // Dialog: farbspeicher.farbwahl
        let picker = UIColorPickerViewController()
        picker.supportsAlpha = false
        picker.selectedColor = InkMapping.color(hex: colorHex)
        picker.title = String(localized: "Farbe ersetzen")
        picker.delegate = context.coordinator
        return picker
    }

    /// Hält den Vermittler auf dem Stand der Ansicht.
    ///
    /// - Parameters:
    ///   - picker: Farbauswahl.
    ///   - context: Umgebung der Ansicht.
    func updateUIViewController(_ picker: UIColorPickerViewController, context: Context) {
        context.coordinator.onPick = onPick
    }

    /// Gibt die Wahl der Farbauswahl weiter.
    final class Coordinator: NSObject, UIColorPickerViewControllerDelegate {
        /// Meldet die gewählte Farbe als Hex-Text.
        var onPick: (String) -> Void

        /// Legt den Vermittler an.
        ///
        /// - Parameter onPick: meldet die gewählte Farbe.
        init(onPick: @escaping (String) -> Void) {
            self.onPick = onPick
        }

        /// Übernimmt eine gewählte Farbe; während des Ziehens über das Farbfeld noch nicht.
        ///
        /// - Parameters:
        ///   - viewController: Farbauswahl.
        ///   - color: gewählte Farbe.
        ///   - continuously: `true`, solange der Finger noch über das Farbfeld zieht.
        func colorPickerViewController(_ viewController: UIColorPickerViewController, didSelect color: UIColor, continuously: Bool) {
            guard !continuously else {
                return
            }
            onPick(InkMapping.hex(for: color))
        }
    }
}

extension View {
    /// Zeigt die Farbauswahl für einen Platz des Farbspeichers.
    ///
    /// - Parameters:
    ///   - slot: Platz, dessen Farbe ersetzt wird; `nil` schließt die Auswahl.
    ///   - colors: Farbspeicher.
    ///   - onPick: meldet Platz und gewählte Farbe.
    /// - Returns: Ansicht mit der Farbauswahl als Fenster (iPad) oder Blatt (iPhone).
    func paletteColorChooser(slot: Binding<PaletteSlot?>, colors: [String], onPick: @escaping (Int, String) -> Void) -> some View {
        // Dialog: farbspeicher.farbwahl
        popover(item: slot) { chosen in
            ColorChooser(colorHex: colors.indices.contains(chosen.index) ? colors[chosen.index] : "#000000") { hex in
                onPick(chosen.index, hex)
            }
            .frame(minWidth: 320, idealWidth: 340, minHeight: 480, idealHeight: 620)
            .presentationDetents([.medium, .large])
        }
    }
}
