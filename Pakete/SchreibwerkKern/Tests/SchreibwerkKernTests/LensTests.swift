//
//  LensTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 14.12.2026 (v0.1.6)
//  Geändert: 14.12.2026 (v0.2) – zwei Vergleiche ohne Compiler-Warnung geschrieben
//
//  Zweck: Prüft das Rechenwerk der Lupenleiste – Umrechnung zwischen
//  Streifen und Blatt in beide Richtungen, Größenänderung mit festem
//  Seitenverhältnis und Grenzen, Lage beim Einschalten, Ränder,
//  Zeilenschritt, Bedingung für das Feld, Vorrücken, Zeilenwechsel und
//  Seitenende.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

/// Hilfen für die Tests der Lupe.
enum LensSupport {
    /// Seite A4 hochkant.
    static let page = CGSize(width: 595, height: 842)
    /// Schreibfläche: 1000 × 220 Punkt.
    static let strip = CGSize(width: 1000, height: 220)

    /// Lupe auf einer A4-Seite.
    ///
    /// - Parameters:
    ///   - style: Lineatur.
    ///   - width: Breite des Fensters oder `nil` für die Vorgabe.
    ///   - placement: gemerkte Lage oder `nil`.
    ///   - visible: sichtbarer Ausschnitt.
    /// - Returns: Lupe.
    static func lens(
        style: PaperStyle = .lined,
        width: CGFloat? = 300,
        placement: LensPlacement? = nil,
        visible: CGRect = CGRect(x: 0, y: 0, width: 595, height: 400)
    ) -> Lens {
        Lens(pageSize: page, ruling: LensRuling.of(style), stripSize: strip, width: width, placement: placement, visibleRect: visible)
    }

    /// Vergleicht zwei Zahlen mit kleiner Toleranz.
    ///
    /// - Parameters:
    ///   - a: erste Zahl.
    ///   - b: zweite Zahl.
    /// - Returns: `true`, wenn sie sich um höchstens 0,001 unterscheiden.
    static func near(_ a: CGFloat, _ b: CGFloat) -> Bool {
        abs(a - b) <= 0.001
    }
}

@Suite("Lupe: Größe und Lage")
struct LensGeometryTests {
    @Test("Vorgabe: 2,5-fach, Seitenverhältnis der Schreibfläche, oben links an der Lineatur")
    func defaults() {
        let lens = LensSupport.lens(width: nil)
        #expect(LensSupport.near(lens.window.width, 400))
        #expect(LensSupport.near(lens.window.height, 88))
        #expect(LensSupport.near(lens.magnification, 2.5))
        #expect(lens.window.origin == CGPoint(x: 24, y: 0))
        #expect(lens.leftMargin == 24)
        #expect(lens.rightMargin == 571)
        #expect(lens.customRightMargin == nil)
        #expect(lens.field == nil)
    }

    @Test("Lineatur: Linien, Raster, blankes Papier")
    func ruling() throws {
        #expect(LensRuling.of(.blank) == nil)
        let lined = try #require(LensRuling.of(.lined))
        #expect(lined == LensRuling(first: 48, spacing: 24))
        #expect(LensRuling.of(.squared) == LensRuling.of(.dotted))
        #expect(LensSupport.near(try #require(LensRuling.of(.squared)).spacing, 14.173))
        #expect(lined.aligned(atOrBelow: 0) == 0)
        #expect(lined.aligned(atOrBelow: 1) == 24)
        #expect(lined.aligned(atOrBelow: 24) == 24)
        #expect(lined.aligned(atOrBelow: 100) == 120)
        #expect(lined.aligned(atOrAbove: 100) == 96)
        #expect(lined.aligned(atOrAbove: 96) == 96)
        #expect(lined.aligned(atOrAbove: 23) == 0)
    }

    @Test("Einschalten: Ausschnitt mitten im Blatt, am Blattende, blankes Papier")
    func initialPlacement() {
        let middle = LensSupport.lens(visible: CGRect(x: 100, y: 130, width: 300, height: 300))
        #expect(middle.window.origin == CGPoint(x: 100, y: 144))
        #expect(middle.leftMargin == 100)

        let right = LensSupport.lens(visible: CGRect(x: 500, y: 0, width: 95, height: 300))
        #expect(right.window.minX == 295)

        let bottom = LensSupport.lens(visible: CGRect(x: 0, y: 800, width: 595, height: 42))
        #expect(bottom.window.maxY <= 842)
        #expect(bottom.window.minY == 768)

        let blank = LensSupport.lens(style: .blank, visible: CGRect(x: 0, y: 130.5, width: 595, height: 300))
        #expect(blank.window.minY == 130.5)
        let blankBottom = LensSupport.lens(style: .blank, visible: CGRect(x: 0, y: 830, width: 595, height: 300))
        #expect(LensSupport.near(blankBottom.window.maxY, 842))

        let above = LensSupport.lens(visible: CGRect(x: -40, y: -60, width: 595, height: 300))
        #expect(above.window.origin == CGPoint(x: 24, y: 0))
    }

    @Test("Gemerkte Lage: Fenster, Ränder, Begrenzung auf die Seite")
    func placement() {
        let kept = LensSupport.lens(placement: LensPlacement(origin: CGPoint(x: 150, y: 200), leftMargin: 60, rightMargin: 500))
        #expect(kept.window.origin == CGPoint(x: 150, y: 200))
        #expect(kept.leftMargin == 60)
        #expect(kept.rightMargin == 500)
        #expect(kept.placement == LensPlacement(origin: CGPoint(x: 150, y: 200), leftMargin: 60, rightMargin: 500))

        let outside = LensSupport.lens(placement: LensPlacement(origin: CGPoint(x: 900, y: 900), leftMargin: 700))
        #expect(outside.window.maxX == 595)
        #expect(LensSupport.near(outside.window.maxY, 842))
        #expect(outside.leftMargin == 295)
        #expect(outside.rightMargin == 571)
    }

    @Test("Grenzen der Breite: Vergrößerung 1,5 bis 5, höchstens die Seite")
    func limits() {
        let limits = Lens.widthLimits(stripSize: LensSupport.strip, pageSize: LensSupport.page)
        #expect(limits.lowerBound == 200)
        #expect(limits.upperBound == 595)
        let wide = Lens.widthLimits(stripSize: LensSupport.strip, pageSize: CGSize(width: 2000, height: 2000))
        #expect(LensSupport.near(wide.upperBound, 1000 / 1.5))
        let flat = Lens.widthLimits(stripSize: LensSupport.strip, pageSize: CGSize(width: 2000, height: 110))
        #expect(LensSupport.near(flat.upperBound, 500))
        let tiny = Lens.widthLimits(stripSize: LensSupport.strip, pageSize: CGSize(width: 150, height: 150))
        #expect(tiny == 200...200)
        #expect(Lens.height(forWidth: 300, stripSize: .zero) == 0)

        #expect(LensSupport.lens(width: 50).window.width == 200)
        #expect(LensSupport.near(LensSupport.lens(width: 50).magnification, 5))
        #expect(LensSupport.lens(width: 5000).window.width == 595)
        let small = Lens(pageSize: CGSize(width: 150, height: 150), ruling: nil, stripSize: LensSupport.strip, visibleRect: .zero)
        #expect(small.window == CGRect(x: 0, y: 0, width: 200, height: 44))
        var empty = Lens(pageSize: LensSupport.page, ruling: nil, stripSize: .zero, visibleRect: .zero)
        #expect(empty.magnification == 1)
        empty.resize(toWidth: 100)
        #expect(empty.window.size == .zero)
    }

    @Test("Größe ändern: festes Seitenverhältnis, Grenzen, Platz auf der Seite")
    func resize() {
        var lens = LensSupport.lens(placement: LensPlacement(origin: CGPoint(x: 100, y: 96), leftMargin: 100))
        lens.noteStroke(bounds: CGRect(x: 350, y: 100, width: 20, height: 20))
        #expect(lens.field != nil)
        lens.resize(toWidth: 400)
        #expect(lens.window == CGRect(x: 100, y: 96, width: 400, height: 88))
        let ratio = lens.window.width / lens.window.height
        let stripRatio: CGFloat = 1000.0 / 220.0
        #expect(LensSupport.near(ratio, stripRatio))
        #expect(lens.field == nil)
        #expect(lens.leftMargin == 100)

        lens.resize(toWidth: 10)
        #expect(lens.window.width == 200)
        lens.resize(toWidth: 900)
        #expect(lens.window.width == 495)
        #expect(lens.window.maxX == 595)

        var low = LensSupport.lens(placement: LensPlacement(origin: CGPoint(x: 0, y: 776), leftMargin: 0))
        low.resize(toWidth: 500)
        #expect(LensSupport.near(low.window.width, 300))
        #expect(LensSupport.near(low.window.maxY, 842))

        var corner = LensSupport.lens(width: 200, placement: LensPlacement(origin: CGPoint(x: 395, y: 798), leftMargin: 395))
        #expect(corner.window.origin == CGPoint(x: 395, y: 798))
        corner.setStripSize(CGSize(width: 1500, height: 220))
        #expect(corner.window.width == 300)
        #expect(corner.window.minX == 295)
        #expect(corner.leftMargin == 295)
        corner.resize(toWidth: 300)
        #expect(corner.window.width == 300)
    }

    @Test("Größe ändern, wenn das Fenster über die Blattkante reicht: es rückt ein und nimmt den Rand mit")
    func resizeAtEdge() {
        var lens = LensSupport.lens(width: 240, placement: LensPlacement(origin: CGPoint(x: 251, y: 96), leftMargin: 30))
        lens.noteStroke(bounds: lens.rightThird)
        lens.acceptField()
        #expect(lens.window.minX == 411)
        lens.resize(toWidth: 230)
        #expect(lens.window.width == 200)
        #expect(lens.window.minX == 395)
        #expect(lens.leftMargin == 395)

        let narrow = Lens(pageSize: CGSize(width: 250, height: 400), ruling: nil, stripSize: LensSupport.strip, visibleRect: .zero)
        #expect(narrow.window.width == 250)
        #expect(narrow.window.minX == 0)
    }

    @Test("Drehen: Breite bleibt, Höhe folgt dem neuen Verhältnis")
    func rotate() {
        var lens = LensSupport.lens(placement: LensPlacement(origin: CGPoint(x: 100, y: 96), leftMargin: 40))
        lens.setStripSize(CGSize(width: 750, height: 220))
        #expect(lens.window.width == 300)
        #expect(LensSupport.near(lens.window.height, 88))
        #expect(LensSupport.near(lens.magnification, 2.5))
        #expect(lens.window.origin == CGPoint(x: 100, y: 96))
        #expect(lens.leftMargin == 40)
        let before = lens
        lens.setStripSize(CGSize(width: 750, height: 220))
        #expect(lens == before)

        lens.setStripSize(CGSize(width: 2000, height: 220))
        #expect(lens.window.width == 400)
        #expect(LensSupport.near(lens.window.height, 44))
        lens.setStripSize(CGSize(width: 500, height: 220))
        let third: CGFloat = 1000.0 / 3.0
        #expect(LensSupport.near(lens.window.width, third))
    }

    @Test("Verschieben von Hand: bleibt auf der Seite, setzt den linken Rand")
    func move() {
        var lens = LensSupport.lens()
        lens.noteStroke(bounds: CGRect(x: 300, y: 10, width: 10, height: 10))
        lens.move(to: CGPoint(x: 120, y: 300))
        #expect(lens.window.origin == CGPoint(x: 120, y: 300))
        #expect(lens.leftMargin == 120)
        #expect(lens.field == nil)
        lens.move(to: CGPoint(x: -50, y: -10))
        #expect(lens.window.origin == .zero)
        lens.move(to: CGPoint(x: 5000, y: 5000))
        #expect(lens.window.maxX == 595)
        #expect(LensSupport.near(lens.window.maxY, 842))
        #expect(lens.leftMargin == 295)
    }

    @Test("Umrechnung zwischen Streifen und Blatt in beide Richtungen")
    func conversion() {
        let lens = LensSupport.lens(width: 250, placement: LensPlacement(origin: CGPoint(x: 100, y: 200), leftMargin: 100))
        #expect(LensSupport.near(lens.magnification, 4))
        #expect(lens.pagePoint(forStrip: .zero) == CGPoint(x: 100, y: 200))
        #expect(lens.pagePoint(forStrip: CGPoint(x: 1000, y: 220)) == CGPoint(x: 350, y: 255))
        #expect(lens.stripPoint(forPage: CGPoint(x: 350, y: 255)) == CGPoint(x: 1000, y: 220))
        #expect(lens.stripPoint(forPage: CGPoint(x: 90, y: 190)) == CGPoint(x: -40, y: -40))
        let point = CGPoint(x: 333, y: 77)
        let back = lens.stripPoint(forPage: lens.pagePoint(forStrip: point))
        #expect(LensSupport.near(back.x, 333))
        #expect(LensSupport.near(back.y, 77))
        #expect(lens.pageRect(forStrip: CGRect(x: 400, y: 40, width: 200, height: 80)) == CGRect(x: 200, y: 210, width: 50, height: 20))
        #expect(lens.stripRect(forPage: CGRect(x: 200, y: 210, width: 50, height: 20)) == CGRect(x: 400, y: 40, width: 200, height: 80))
        #expect(lens.pageRect(forStrip: CGRect(origin: .zero, size: lens.stripSize)) == lens.window)
        #expect(lens.pageLength(forStrip: 8) == 2)
    }
}

@Suite("Lupe: Weiterschreiben")
struct LensFlowTests {
    @Test("Zeilenschritt: Vielfaches des Linienabstands, mindestens einer; blank die Höhe")
    func lineStep() {
        #expect(LensSupport.lens(width: 400).lineStep == 96)
        #expect(LensSupport.lens(width: 300).lineStep == 72)
        #expect(LensSupport.lens(width: 200).lineStep == 48)
        let flat = Lens(pageSize: LensSupport.page, ruling: LensRuling.of(.lined), stripSize: CGSize(width: 1000, height: 40), width: 200, visibleRect: .zero)
        #expect(flat.window.height == 8)
        #expect(flat.lineStep == 24)
        #expect(LensSupport.near(LensSupport.lens(style: .blank, width: 300).lineStep, 66))
        let squared = LensSupport.lens(style: .squared, width: 300)
        #expect(LensSupport.near(squared.lineStep, 5 * PaperRuling.gridSpacing))
    }

    @Test("Feld erscheint erst, wenn ein Strich in das rechte Drittel reicht")
    func fieldCondition() {
        var lens = LensSupport.lens(width: 240, placement: LensPlacement(origin: CGPoint(x: 30, y: 96), leftMargin: 30))
        #expect(lens.rightThird == CGRect(x: 190, y: 96, width: 80, height: lens.window.height))
        #expect(lens.fieldStripRect == CGRect(x: 0, y: 0, width: 1000.0 / 3.0, height: 220))
        #expect(lens.field == nil)
        let result1 = lens.noteStroke(bounds: CGRect(x: 40, y: 100, width: 140, height: 20))
        #expect(!result1)
        #expect(lens.field == nil)
        let result2 = lens.noteStroke(bounds: CGRect(x: 200, y: 10, width: 30, height: 30))
        #expect(!result2)
        let result3 = lens.noteStroke(bounds: CGRect(x: 300, y: 100, width: 30, height: 30))
        #expect(!result3)
        let result4 = lens.noteStroke(bounds: .null)
        #expect(!result4)
        let result5 = lens.acceptField()
        #expect(!result5)
        let result6 = lens.noteStroke(bounds: CGRect(x: 150, y: 100, width: 50, height: 20))
        #expect(result6)
        #expect(lens.isFieldRequested)
        #expect(lens.field?.kind == .advance)
    }

    @Test("Vorrücken: zwei Drittel der Breite; das linke Drittel des neuen Fensters ist das alte rechte")
    func advance() throws {
        var lens = LensSupport.lens(width: 240, placement: LensPlacement(origin: CGPoint(x: 30, y: 96), leftMargin: 30))
        lens.noteStroke(bounds: CGRect(x: 200, y: 100, width: 20, height: 20))
        let field = try #require(lens.field)
        #expect(field.kind == .advance)
        #expect(field.window == CGRect(x: 190, y: 96, width: 240, height: lens.window.height))
        let oldThird = lens.rightThird
        let stroke = CGPoint(x: 210, y: 110)
        var next = lens
        let result7 = next.acceptField()
        #expect(result7)
        #expect(next.window == field.window)
        #expect(next.field == nil)
        #expect(!next.isFieldRequested)
        #expect(next.leftMargin == 30)
        let shown = next.pageRect(forStrip: next.fieldStripRect)
        #expect(LensSupport.near(shown.minX, oldThird.minX))
        #expect(LensSupport.near(shown.maxX, oldThird.maxX))
        #expect(LensSupport.near(shown.minY, oldThird.minY))
        #expect(LensSupport.near(shown.height, oldThird.height))
        let inField = next.stripPoint(forPage: stroke)
        #expect(next.fieldStripRect.contains(inField))
        #expect(LensSupport.near(inField.x, lens.stripPoint(forPage: stroke).x - 2000.0 / 3.0))
    }

    @Test("Ausblenden mit X: Feld bleibt weg, bis wieder ein Strich im rechten Drittel liegt")
    func dismiss() {
        var lens = LensSupport.lens(width: 240, placement: LensPlacement(origin: CGPoint(x: 30, y: 96), leftMargin: 30))
        lens.noteStroke(bounds: CGRect(x: 200, y: 100, width: 20, height: 20))
        lens.dismissField()
        #expect(lens.field == nil)
        #expect(lens.window.minX == 30)
        lens.noteStroke(bounds: CGRect(x: 40, y: 100, width: 20, height: 20))
        #expect(lens.field == nil)
        lens.noteStroke(bounds: CGRect(x: 220, y: 100, width: 20, height: 20))
        #expect(lens.field != nil)
    }

    @Test("Zeilenende: weniger als ein Drittel bis zum rechten Rand führt in die nächste Zeile")
    func lineEnd() throws {
        var lens = LensSupport.lens(width: 240, placement: LensPlacement(origin: CGPoint(x: 30, y: 96), leftMargin: 30))
        lens.noteStroke(bounds: CGRect(x: 200, y: 100, width: 20, height: 20))
        lens.acceptField()
        #expect(lens.window.minX == 190)
        #expect(lens.continuation?.kind == .advance)
        lens.noteStroke(bounds: CGRect(x: 400, y: 100, width: 20, height: 20))
        lens.acceptField()
        #expect(lens.window.minX == 350)
        #expect(lens.window.maxX == 590)
        #expect(lens.field == nil)
        lens.noteStroke(bounds: CGRect(x: 540, y: 100, width: 20, height: 20))
        let field = try #require(lens.field)
        #expect(field.kind == .newLine)
        #expect(field.window.origin == CGPoint(x: 30, y: 96 + lens.lineStep))
        #expect(field.window.size == lens.window.size)
        lens.acceptField()
        #expect(lens.window.origin == CGPoint(x: 30, y: 144))
        #expect(lens.continuation?.kind == .advance)
    }

    @Test("Genau ein Drittel Platz reicht zum Vorrücken; das Fenster darf dabei über den Rand reichen")
    func advanceAtMargin() {
        var lens = LensSupport.lens(width: 240, placement: LensPlacement(origin: CGPoint(x: 251, y: 96), leftMargin: 30))
        #expect(lens.continuation?.kind == .advance)
        lens.noteStroke(bounds: lens.rightThird)
        lens.acceptField()
        #expect(lens.window.minX == 411)
        #expect(lens.window.maxX > 595)
        #expect(lens.continuation?.kind == .newLine)
        var near = LensSupport.lens(width: 240, placement: LensPlacement(origin: CGPoint(x: 252, y: 96), leftMargin: 30))
        #expect(near.continuation?.kind == .newLine)
        near.setRightMargin()
        #expect(near.rightMargin == 492)
    }

    @Test("Ränder: linker und rechter Rand an der Rahmenkante")
    func margins() {
        var lens = LensSupport.lens(width: 240, placement: LensPlacement(origin: CGPoint(x: 30, y: 96), leftMargin: 30))
        lens.nudge(1)
        #expect(lens.window.minX == 110)
        #expect(lens.leftMargin == 30)
        lens.setLeftMargin()
        #expect(lens.leftMargin == 110)
        #expect(lens.continuation?.kind == .advance)
        lens.setRightMargin()
        #expect(lens.customRightMargin == 350)
        #expect(lens.continuation?.kind == .newLine)
        #expect(lens.continuation?.window.minX == 110)
        #expect(lens.placement == LensPlacement(origin: CGPoint(x: 110, y: 96), leftMargin: 110, rightMargin: 350))
        lens.move(to: CGPoint(x: 10, y: 96))
        #expect(lens.leftMargin == 10)
        #expect(lens.rightMargin == 350)
        #expect(lens.continuation?.kind == .advance)
        #expect(lens.continuation?.window.minX == 170)
    }

    @Test("Knöpfe: ein Stück nach links und rechts, höchstens bis zur Blattkante")
    func nudge() {
        var lens = LensSupport.lens(width: 240, placement: LensPlacement(origin: CGPoint(x: 30, y: 96), leftMargin: 30))
        #expect(lens.nudgeStep == 80)
        #expect(lens.canNudge(-1))
        lens.noteStroke(bounds: lens.rightThird)
        lens.nudge(-1)
        #expect(lens.window.minX == 0)
        #expect(lens.field == nil)
        #expect(!lens.canNudge(-1))
        lens.nudge(-1)
        #expect(lens.window.minX == 0)
        for _ in 0..<5 {
            lens.nudge(1)
        }
        #expect(lens.window.minX == 355)
        #expect(!lens.canNudge(1))
        #expect(lens.canNudge(-1))
        #expect(lens.leftMargin == 30)
    }

    @Test("Neue Zeile über den Knopf und Seitenende")
    func newLineAndPageEnd() {
        var lens = LensSupport.lens(width: 300, placement: LensPlacement(origin: CGPoint(x: 200, y: 600), leftMargin: 40))
        #expect(lens.lineStep == 72)
        let result8 = lens.startNewLine()
        #expect(result8)
        #expect(lens.window.origin == CGPoint(x: 40, y: 672))
        let result9 = lens.startNewLine()
        #expect(result9)
        #expect(lens.window.minY == 744)
        #expect(lens.nextLineWindow == nil)
        let result10 = lens.startNewLine()
        #expect(!result10)
        #expect(lens.window.minY == 744)

        lens.move(to: CGPoint(x: 290, y: 744))
        #expect(lens.continuation == nil)
        lens.noteStroke(bounds: lens.rightThird)
        #expect(lens.isFieldRequested)
        #expect(lens.field == nil)
        let result11 = lens.acceptField()
        #expect(!result11)

        var exact = LensSupport.lens(style: .blank, width: 300, placement: LensPlacement(origin: CGPoint(x: 0, y: 842 - 132), leftMargin: 0))
        let result12 = exact.startNewLine()
        #expect(result12)
        #expect(LensSupport.near(exact.window.maxY, 842))
        let result13 = exact.startNewLine()
        #expect(!result13)
    }

    @Test("Linker Rand passt nach größerem Fenster nicht mehr: die neue Zeile bleibt auf der Seite")
    func marginBeyondPage() {
        var lens = LensSupport.lens(width: 200, placement: LensPlacement(origin: CGPoint(x: 395, y: 96), leftMargin: 395))
        lens.nudge(-1)
        lens.resize(toWidth: 300)
        #expect(lens.leftMargin == 395)
        #expect(LensSupport.near(lens.window.maxX, 595))
        let next = lens.nextLineWindow
        #expect(next != nil)
        #expect(LensSupport.near(next?.maxX ?? 0, 595))
        #expect((next?.minX ?? 0) < 395)
    }

    @Test("Ein Tipp setzt das Fenster mit seiner Mitte an die Stelle, am Blattrand begrenzt (SW-57)")
    func centering() {
        let page = CGSize(width: 595, height: 842)
        var lens = Lens(pageSize: page, ruling: nil, stripSize: CGSize(width: 1000, height: 220), visibleRect: CGRect(origin: .zero, size: page))
        let size = lens.window.size, magnification = lens.magnification
        lens.center(at: CGPoint(x: 300, y: 500))
        #expect(abs(lens.window.midX - 300) < 0.01 && abs(lens.window.midY - 500) < 0.01)
        #expect(lens.window.size == size && lens.magnification == magnification)
        lens.center(at: CGPoint(x: 2, y: 840))
        #expect(lens.window.minX >= 0 && lens.window.maxY <= page.height + 0.01)
    }
}
