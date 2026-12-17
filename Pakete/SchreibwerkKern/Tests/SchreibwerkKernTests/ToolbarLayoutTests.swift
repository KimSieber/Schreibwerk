//
//  ToolbarLayoutTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.3)
//
//  Zweck: Prüft die Platzrechnung der Stiftleiste für alle Breiten und
//  Stiftzahlen: Reihenfolge, Kürzen von rechts, was immer bleibt und dass
//  alles Verschwundene im Menü „Mehr“ steht (SW-21, SW-30).
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Stiftleiste: was hat Platz")
struct ToolbarLayoutTests {
    /// Maße wie in der App.
    private let metrics = ToolbarMetrics(button: 40, gap: 4, separator: 9, margins: 48)

    @Test("Reihenfolge: Lupe vor dem Radierer, Lineal direkt vor der Schnellauswahl")
    func order() {
        #expect(PenBarItem.allCases == [.lens, .eraser, .lasso, .elements, .shapes, .finger, .ruler, .ring])
        #expect(PenBarItem.allCases.map(\.group) == [1, 1, 1, 1, 2, 2, 3, 3])
        let wide = ToolbarLayout.fit(penCount: 4, width: 2000, hasLens: true, metrics: metrics)
        #expect(wide.visible == PenBarItem.allCases)
        #expect(wide.overflow.isEmpty)
        #expect(wide.shows(.lens))
        let board = ToolbarLayout.fit(penCount: 4, width: 2000, hasLens: false, metrics: metrics)
        #expect(board.visible == [.eraser, .lasso, .elements, .shapes, .finger, .ruler, .ring], "ohne Lupenleiste gibt es den Knopf nirgends")
        #expect(board.overflow.isEmpty)
        #expect(!board.shows(.lens))
    }

    @Test("Breite: Knöpfe, Trennstriche je Gruppe, Abstände und Ränder")
    func width() {
        // 4 Stifte + „+“ + 8 Knöpfe = 13 Knöpfe, 3 Trennstriche, 15 Abstände.
        let full: CGFloat = 520 + 27 + 60 + 48
        #expect(ToolbarLayout.width(penCount: 4, items: PenBarItem.allCases, metrics: metrics) == full)
        // Nur noch Lupe und Radierer: fünf Knöpfe, eine Gruppe, ein Trennstrich, fünf Abstände.
        let short: CGFloat = 200 + 9 + 20 + 48
        #expect(ToolbarLayout.width(penCount: 2, items: [.lens, .eraser], metrics: metrics) == short)
        let bare: CGFloat = 80 + 4 + 48
        #expect(ToolbarLayout.width(penCount: 1, items: [], metrics: metrics) == bare)
    }

    @Test("Bei Platzmangel wird von rechts gekürzt: Schnellauswahl, Lineal, dann weiter bis Lasso, zuletzt die Lupe")
    func shortening() {
        let full = ToolbarLayout.width(penCount: 4, items: PenBarItem.allCases, metrics: metrics)
        #expect(ToolbarLayout.fit(penCount: 4, width: full, hasLens: true, metrics: metrics).overflow.isEmpty, "genau passend heißt: passt")
        var expected: [[PenBarItem]] = []
        var seen: [PenBarItem] = []
        for item in ToolbarLayout.removalOrder {
            seen.append(item)
            expected.append(seen)
        }
        var found: [[PenBarItem]] = []
        var width = full - 1
        while width > 0 {
            let layout = ToolbarLayout.fit(penCount: 4, width: width, hasLens: true, metrics: metrics)
            let gone = ToolbarLayout.removalOrder.filter { layout.overflow.contains($0) }
            if found.last != gone {
                found.append(gone)
            }
            width -= 1
        }
        #expect(found == expected, "jede Stufe kommt vor, in dieser Reihenfolge, und keine andere")
    }

    @Test("Für alle Breiten und Stiftzahlen: nichts geht verloren, die Leiste passt oder ist ganz gekürzt")
    func allWidths() {
        for hasLens in [true, false] {
            let all = PenBarItem.allCases.filter { hasLens || $0 != .lens }
            for penCount in 1...ToolboxState.maximumPens {
                for width in stride(from: CGFloat(200), through: 1400, by: 1) {
                    let layout = ToolbarLayout.fit(penCount: penCount, width: width, hasLens: hasLens, metrics: metrics)
                    let merged = all.filter { layout.visible.contains($0) || layout.overflow.contains($0) }
                    guard merged == all, Set(layout.visible).isDisjoint(with: layout.overflow), layout.shows(.eraser) else {
                        Issue.record("unvollständig bei \(penCount) Stiften, Breite \(width)")
                        return
                    }
                    guard layout.overflow == all.filter({ layout.overflow.contains($0) }) else {
                        Issue.record("Menü nicht in der Reihenfolge der Leiste bei \(penCount) Stiften, Breite \(width)")
                        return
                    }
                    let needed = ToolbarLayout.width(penCount: penCount, items: layout.visible, metrics: metrics)
                    guard needed <= width || layout.visible == [.eraser] else {
                        Issue.record("passt nicht bei \(penCount) Stiften, Breite \(width)")
                        return
                    }
                    // Gekürzt wird nur, wenn der nächste Knopf wirklich nicht mehr passt.
                    if let back = ToolbarLayout.removalOrder.last(where: { layout.overflow.contains($0) }) {
                        let with = all.filter { layout.visible.contains($0) || $0 == back }
                        guard ToolbarLayout.width(penCount: penCount, items: with, metrics: metrics) > width else {
                            Issue.record("zu früh gekürzt bei \(penCount) Stiften, Breite \(width)")
                            return
                        }
                    }
                }
            }
        }
    }
}
