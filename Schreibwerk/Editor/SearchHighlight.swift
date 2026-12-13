//
//  SearchHighlight.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.3)
//
//  Zweck: Hervorgehobene Fundstellen in der geöffneten Notiz.
//  - `SearchHighlight`: Zustand – Suchwörter, mit denen die Notiz aus der
//    Suche geöffnet wurde, Fundstellen der gezeigten Seite, aktuelle
//    Fundstelle. Wechsel zur nächsten und vorigen Fundstelle; die
//    Markierung endet beim Weiterschreiben, nach einem Tipp auf die
//    Seite oder über „Schließen“.
//  - `SearchMarksView`: zeichnet die Fundstellen über der Seite.
//  - `SearchMarkBar`: kleine Leiste „Treffer 2 von 5“ mit Wechsel und
//    Schließen.
//
//  Ablauf: Das Modell der Notiz liefert die Fundstellen in Handschrift und
//  PDF-Text (aus `rahmen.json`) und die Stellen in den Textfeldern
//  (`setInput`). Die Zeichenfläche rechnet die Stellen der Textfelder in
//  Rahmen um, ordnet alles in Lesereihenfolge und meldet das Ergebnis
//  (`show`).
//
//  Abhängigkeiten: SwiftUI, UIKit, Observation, SchreibwerkKern,
//  WerkDesign.
//

import Observation
import SchreibwerkKern
import SwiftUI
import UIKit
import WerkDesign

/// Hervorgehobene Fundstellen der gezeigten Seite.
@Observable
final class SearchHighlight {
    /// Vereinheitlichte Suchwörter; leer, wenn nichts hervorgehoben wird.
    private(set) var terms: [String]
    /// Fundstellen in Handschrift und PDF-Text der gezeigten Seite.
    private(set) var layoutMarks: [SearchMark] = []
    /// Stellen in den Textfeldern der gezeigten Seite nach Kennung des Textfelds.
    private(set) var elementRanges: [UUID: [NSRange]] = [:]
    /// Zählt neue Eingaben (`setInput`); die Zeichenfläche rechnet dann neu.
    private(set) var inputVersion = 0
    /// Fundstellen der gezeigten Seite in Lesereihenfolge.
    private(set) var marks: [SearchMark] = []
    /// Position der aktuellen Fundstelle.
    private(set) var currentIndex = 0
    /// Zählt Änderungen an Fundstellen und aktueller Fundstelle; die Zeichenfläche zeichnet dann neu.
    private(set) var displayVersion = 0
    /// Zählt Wünsche, die aktuelle Fundstelle in den sichtbaren Ausschnitt zu bringen.
    private(set) var revealVersion = 0

    /// Legt den Zustand an.
    ///
    /// - Parameter query: Suchtext, mit dem die Notiz geöffnet wurde, oder `nil`.
    init(query: String? = nil) {
        terms = query.map(NoteSearch.terms) ?? []
    }

    /// `true`, solange Fundstellen hervorgehoben werden sollen.
    var isActive: Bool {
        !terms.isEmpty
    }

    /// Aktuelle Fundstelle.
    var current: SearchMark? {
        marks.indices.contains(currentIndex) ? marks[currentIndex] : nil
    }

    /// Übernimmt die Fundstellen einer neu gezeigten Seite, bevor die Zeichenfläche sie anordnet.
    ///
    /// Die bisher gezeigten Fundstellen verfallen sofort – sie gehören zur vorigen Seite
    /// oder zu einem älteren Stand der Erkennung.
    ///
    /// - Parameters:
    ///   - layoutMarks: Fundstellen in Handschrift und PDF-Text.
    ///   - elementRanges: Stellen in den Textfeldern nach Kennung des Textfelds.
    func setInput(layoutMarks: [SearchMark], elementRanges: [UUID: [NSRange]]) {
        guard isActive else {
            return
        }
        self.layoutMarks = layoutMarks
        self.elementRanges = elementRanges
        inputVersion += 1
        if !marks.isEmpty {
            marks = []
            currentIndex = 0
            displayVersion += 1
        }
    }

    /// Zeigt die angeordneten Fundstellen und bringt die erste in den sichtbaren Ausschnitt.
    ///
    /// Bleiben die Fundstellen gleich (z. B. nach erneutem Anordnen), bleibt auch die aktuelle stehen.
    ///
    /// - Parameter marks: Fundstellen in Lesereihenfolge.
    func show(_ marks: [SearchMark]) {
        guard isActive, marks != self.marks else {
            return
        }
        self.marks = marks
        currentIndex = 0
        displayVersion += 1
        if !marks.isEmpty {
            revealVersion += 1
        }
    }

    /// Wechselt zur nächsten Fundstelle; nach der letzten folgt die erste.
    func next() {
        step(1)
    }

    /// Wechselt zur vorigen Fundstelle; vor der ersten liegt die letzte.
    func previous() {
        step(-1)
    }

    /// Wechselt um eine Fundstelle weiter oder zurück.
    ///
    /// - Parameter offset: `1` oder `-1`.
    private func step(_ offset: Int) {
        guard !marks.isEmpty else {
            return
        }
        currentIndex = (currentIndex + offset + marks.count) % marks.count
        displayVersion += 1
        revealVersion += 1
    }

    /// Beendet das Hervorheben.
    func clear() {
        guard isActive else {
            return
        }
        terms = []
        layoutMarks = []
        elementRanges = [:]
        marks = []
        currentIndex = 0
        inputVersion += 1
        displayVersion += 1
    }
}

/// Zeichnet Fundstellen über der Seite; liegt in Seitenkoordinaten über Blatt und Handschrift.
final class SearchMarksView: UIView {
    /// Füllfarbe aller Fundstellen (die Seite ist immer hell).
    static let markColor = UIColor(red: 1.0, green: 0.84, blue: 0.0, alpha: 0.38)
    /// Füllfarbe der aktuellen Fundstelle.
    static let currentColor = UIColor(red: 1.0, green: 0.55, blue: 0.0, alpha: 0.42)
    /// Randfarbe der aktuellen Fundstelle.
    static let currentBorder = UIColor(red: 0.85, green: 0.38, blue: 0.0, alpha: 0.95)
    /// Überstand der Markierung um den Rahmen der Fundstelle in Punkt.
    static let padding: CGFloat = 2

    /// Schicht mit allen Fundstellen außer der aktuellen.
    private let othersLayer = CAShapeLayer()
    /// Schicht mit der aktuellen Fundstelle.
    private let currentLayer = CAShapeLayer()
    /// Gezeigte Fundstellen.
    private(set) var marks: [SearchMark] = []
    /// Position der aktuellen Fundstelle oder `nil`.
    private(set) var currentIndex: Int?

    /// Legt die Ansicht an.
    ///
    /// - Parameter frame: Rahmen der Ansicht.
    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isOpaque = false
        backgroundColor = .clear
        othersLayer.fillColor = Self.markColor.cgColor
        currentLayer.fillColor = Self.currentColor.cgColor
        currentLayer.strokeColor = Self.currentBorder.cgColor
        currentLayer.lineWidth = 1.5
        layer.addSublayer(othersLayer)
        layer.addSublayer(currentLayer)
        isHidden = true
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Zeigt Fundstellen.
    ///
    /// - Parameters:
    ///   - marks: Fundstellen in Seitenkoordinaten.
    ///   - currentIndex: Position der aktuellen Fundstelle oder `nil`.
    func show(_ marks: [SearchMark], currentIndex: Int?) {
        self.marks = marks
        self.currentIndex = currentIndex.flatMap { marks.indices.contains($0) ? $0 : nil }
        let others = UIBezierPath()
        let current = UIBezierPath()
        for (index, mark) in marks.enumerated() {
            let path = Self.path(for: mark)
            if index == self.currentIndex {
                current.append(path)
            } else {
                others.append(path)
            }
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        othersLayer.path = others.cgPath
        currentLayer.path = current.cgPath
        CATransaction.commit()
        isHidden = marks.isEmpty
    }

    /// Umriss der Markierung einer Fundstelle.
    ///
    /// - Parameter mark: Fundstelle.
    /// - Returns: abgerundetes Rechteck, etwas größer als der Rahmen der Fundstelle.
    static func path(for mark: SearchMark) -> UIBezierPath {
        let rect = mark.frame.cgRect.insetBy(dx: -padding, dy: -padding)
        return UIBezierPath(roundedRect: rect, cornerRadius: min(4, rect.height / 3))
    }
}

/// Leiste zum Wechsel zwischen den Fundstellen der gezeigten Seite.
struct SearchMarkBar: View {
    /// Zustand der Fundstellen.
    let search: SearchHighlight

    /// Text „Treffer 2 von 5“.
    private var countText: String {
        String(localized: "Treffer \(String(search.currentIndex + 1)) von \(String(search.marks.count))")
    }

    /// Knöpfe „Voriger“, Zähler, „Nächster“ und „Schließen“.
    var body: some View {
        HStack(spacing: WerkSpacing.small) {
            barButton("Voriger Treffer", systemImage: "chevron.up", identifier: "search.marks.previous") {
                search.previous()
            }
            .disabled(search.marks.count < 2)
            Text(verbatim: countText)
                .font(.subheadline.monospacedDigit())
                .accessibilityIdentifier("search.marks.count")
            barButton("Nächster Treffer", systemImage: "chevron.down", identifier: "search.marks.next") {
                search.next()
            }
            .disabled(search.marks.count < 2)
            Divider()
                .frame(height: 22)
            barButton("Markierung schließen", systemImage: "xmark", identifier: "search.marks.close") {
                search.clear()
            }
        }
        .padding(.horizontal, WerkSpacing.large)
        .padding(.vertical, WerkSpacing.small)
        .background(WerkTheme.card, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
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
