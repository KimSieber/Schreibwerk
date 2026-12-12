//
//  PaperTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Prüft Papierformate und die Berechnung der Papiermuster.
//
//  Abhängigkeiten: Testing, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Testing
@testable import SchreibwerkKern

@Suite("Papier")
struct PaperTests {
    @Test("Formate haben die erwarteten Maße")
    func formatSizes() {
        #expect(PaperFormat.a4Portrait.size == CGSize(width: 595, height: 842))
        #expect(PaperFormat.a4Landscape.size == CGSize(width: 842, height: 595))
        #expect(PaperFormat.a5Portrait.size == CGSize(width: 420, height: 595))
        #expect(PaperFormat.letterPortrait.size == CGSize(width: 612, height: 792))
        #expect(PaperFormat.square.size == CGSize(width: 700, height: 700))
        #expect(PaperFormat.allCases.map(\.id) == PaperFormat.allCases.map(\.rawValue))
        #expect(PaperStyle.allCases.map(\.id) == ["blank", "lined", "squared", "dotted"])
    }

    @Test("Blanko und leere Seite ergeben kein Muster")
    func emptyPatterns() {
        #expect(PaperRuling.pattern(style: .blank, size: PaperFormat.a4Portrait.size) == PaperPattern())
        #expect(PaperRuling.pattern(style: .lined, size: .zero) == PaperPattern())
        #expect(PaperRuling.pattern(style: .dotted, size: CGSize(width: -1, height: 10)) == PaperPattern())
    }

    @Test("Schreiblinien laufen zwischen Kopf- und Fußbereich über die ganze Breite")
    func linedPattern() {
        let size = PaperFormat.a4Portrait.size
        let pattern = PaperRuling.pattern(style: .lined, size: size)
        #expect(pattern.dots.isEmpty)
        #expect(pattern.segments.count == 33)
        #expect(pattern.segments.first == PaperSegment(
            start: CGPoint(x: 0, y: 48), end: CGPoint(x: 595, y: 48)))
        let last = pattern.segments.last
        #expect((last?.start.y ?? 0) <= size.height - PaperRuling.bottomMargin)
        #expect(last?.end.x == size.width)
    }

    @Test("Kästchen bestehen aus waagerechten und senkrechten Linien")
    func squaredPattern() {
        let size = CGSize(width: 100, height: 50)
        let pattern = PaperRuling.pattern(style: .squared, size: size)
        let horizontal = pattern.segments.filter { $0.start.y == $0.end.y }
        let vertical = pattern.segments.filter { $0.start.x == $0.end.x }
        #expect(horizontal.count == 3)
        #expect(vertical.count == 6)
        #expect(pattern.segments.count == 9)
    }

    @Test("Punktraster sitzt auf den inneren Kreuzungen")
    func dottedPattern() {
        let pattern = PaperRuling.pattern(style: .dotted, size: CGSize(width: 100, height: 50))
        #expect(pattern.segments.isEmpty)
        #expect(pattern.dots.count == 18)
        #expect(abs((pattern.dots.first?.x ?? 0) - PaperRuling.gridSpacing) < 0.001)
    }

    @Test("Positionen: Grenzfälle")
    func positions() {
        #expect(PaperRuling.positions(from: 0, to: 10, step: 5) == [0, 5, 10])
        #expect(PaperRuling.positions(from: 0, to: 9, step: 5) == [0, 5])
        #expect(PaperRuling.positions(from: 5, to: 4, step: 1).isEmpty)
        #expect(PaperRuling.positions(from: 0, to: 10, step: 0).isEmpty)
    }
}
