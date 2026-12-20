//
//  ToolbarLayout.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.3)
//
//  Zweck: Die eine Stelle, an der entschieden wird, welche Knöpfe der
//  Stiftleiste bei einer gegebenen Breite in der Leiste stehen und welche
//  ins Menü „Mehr“ wandern (SW-21, SW-30).
//
//  Reihenfolge der Leiste: Stifte, „+“ | Lupe, Radierer, Lasso, Textfelder
//  und Bilder | Formenerkennung, Mit dem Finger zeichnen | Lineal,
//  Schnellauswahl (runde Stiftpalette).
//
//  Bei Platzmangel wird von rechts gekürzt: zuerst die Schnellauswahl,
//  dann das Lineal, dann der jeweils nächste Knopf von rechts bis
//  einschließlich Lasso. Stifte, „+“, Lupe und Radierer bleiben; reicht
//  der Platz auch dafür nicht, geht zuletzt die Lupe ins Menü. Was dann
//  noch übersteht, lässt sich in der Leiste verschieben.
//
//  Abgrenzung: Aussehen und Bedienung der Knöpfe → PenToolbar (App).
//
//  Abhängigkeiten: Foundation, CoreGraphics.
//

import CoreGraphics
import Foundation

/// Ein Knopf der Stiftleiste hinter den Stiften, in der Reihenfolge der Leiste.
public enum PenBarItem: String, CaseIterable, Sendable {
    /// Lupenleiste.
    case lens
    /// Radierer.
    case eraser
    /// Lasso.
    case lasso
    /// Textfelder und Bilder.
    case elements
    /// Formenerkennung.
    case shapes
    /// Mit dem Finger zeichnen.
    case finger
    /// Lineal.
    case ruler
    /// Schnellauswahl (runde Stiftpalette).
    case ring

    /// Knöpfe der Stiftleiste beim Üben in „Zeichnen lernen“ (SW-45): Lupe, Lasso, Textfelder und Bilder und
    /// Formenerkennung haben dort keinen Sinn.
    public static let practice: [PenBarItem] = [.eraser, .finger, .ruler, .ring]

    /// Gruppe des Knopfs; zwischen zwei Gruppen steht ein Trennstrich.
    public var group: Int {
        switch self {
        case .lens, .eraser, .lasso, .elements:
            return 1
        case .shapes, .finger:
            return 2
        case .ruler, .ring:
            return 3
        }
    }
}

/// Maße der Stiftleiste, wie die Oberfläche sie zeichnet.
public struct ToolbarMetrics: Equatable, Sendable {
    /// Breite eines Knopfs.
    public var button: CGFloat
    /// Abstand zwischen zwei Teilen der Leiste.
    public var gap: CGFloat
    /// Breite eines Trennstrichs samt seinem eigenen Rand.
    public var separator: CGFloat
    /// Innen- und Außenrand der Leiste zusammen, beide Seiten.
    public var margins: CGFloat

    /// Legt die Maße an.
    ///
    /// - Parameters:
    ///   - button: Breite eines Knopfs.
    ///   - gap: Abstand zwischen zwei Teilen.
    ///   - separator: Breite eines Trennstrichs samt Rand.
    ///   - margins: Ränder der Leiste zusammen.
    public init(button: CGFloat, gap: CGFloat, separator: CGFloat, margins: CGFloat) {
        self.button = button
        self.gap = gap
        self.separator = separator
        self.margins = margins
    }
}

/// Aufteilung der Knöpfe auf Stiftleiste und Menü „Mehr“.
public struct ToolbarLayout: Equatable, Sendable {
    /// Knöpfe in der Leiste, in ihrer Reihenfolge.
    public let visible: [PenBarItem]
    /// Knöpfe, die im Menü „Mehr“ stehen, in derselben Reihenfolge.
    public let overflow: [PenBarItem]

    /// Reihenfolge, in der Knöpfe die Leiste verlassen.
    public static let removalOrder: [PenBarItem] = [.ring, .ruler, .finger, .shapes, .elements, .lasso, .lens]

    /// Prüft, ob ein Knopf in der Leiste steht.
    ///
    /// - Parameter item: Knopf.
    /// - Returns: `true`, wenn er in der Leiste steht.
    public func shows(_ item: PenBarItem) -> Bool {
        visible.contains(item)
    }

    /// Breite, die die Leiste mit den genannten Knöpfen braucht.
    ///
    /// - Parameters:
    ///   - penCount: Anzahl der eigenen Stifte.
    ///   - items: Knöpfe hinter den Stiften.
    ///   - metrics: Maße der Leiste.
    /// - Returns: Breite in Punkt samt Rändern.
    public static func width(penCount: Int, items: [PenBarItem], metrics: ToolbarMetrics) -> CGFloat {
        // Stifte und „Stift hinzufügen“ stehen immer.
        let buttons = CGFloat(penCount + 1 + items.count)
        let separators = CGFloat(Set(items.map(\.group)).count)
        let parts = buttons + separators
        return buttons * metrics.button + separators * metrics.separator + (parts - 1) * metrics.gap + metrics.margins
    }

    /// Teilt die Knöpfe für eine Breite auf.
    ///
    /// - Parameters:
    ///   - penCount: Anzahl der eigenen Stifte.
    ///   - width: Breite, die der Leiste zur Verfügung steht.
    ///   - hasLens: `true`, wenn es die Lupenleiste hier gibt (Notiz auf dem iPad).
    ///   - metrics: Maße der Leiste.
    /// - Returns: Aufteilung; der Radierer steht immer in der Leiste.
    public static func fit(penCount: Int, width: CGFloat, hasLens: Bool, metrics: ToolbarMetrics) -> ToolbarLayout {
        fit(penCount: penCount, width: width, items: PenBarItem.allCases.filter { hasLens || $0 != .lens }, metrics: metrics)
    }

    /// Teilt eine Auswahl von Knöpfen für eine Breite auf.
    ///
    /// - Parameters:
    ///   - penCount: Anzahl der eigenen Stifte.
    ///   - width: Breite, die der Leiste zur Verfügung steht.
    ///   - items: Knöpfe, die es in dieser Leiste gibt, in der Reihenfolge der Leiste.
    ///   - metrics: Maße der Leiste.
    /// - Returns: Aufteilung; der Radierer steht immer in der Leiste.
    public static func fit(penCount: Int, width: CGFloat, items: [PenBarItem], metrics: ToolbarMetrics) -> ToolbarLayout {
        var visible = items
        for item in removalOrder where Self.width(penCount: penCount, items: visible, metrics: metrics) > width {
            visible.removeAll { $0 == item }
        }
        return ToolbarLayout(visible: visible, overflow: items.filter { !visible.contains($0) })
    }
}
