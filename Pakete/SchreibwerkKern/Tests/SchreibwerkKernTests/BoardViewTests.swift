//
//  BoardViewTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//
//  Zweck: Prüft Verzeichnis der Kacheln (belegter Bereich, Kacheln für
//  einen Ausschnitt), Ausschnitt (sichtbares Rechteck, „Alles zeigen“,
//  Grenzen, Lade- und Haltebereich) und die kleine Übersicht.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Fläche: belegter Bereich, Ausschnitt und Übersicht")
struct BoardViewTests {
    /// Angaben zu einer Kachel mit einem Rahmen.
    private func summary(_ x: Double, _ y: Double, _ width: Double, _ height: Double, count: Int = 1) -> TileSummary {
        TileSummary(bounds: PageFrame(x: x, y: y, width: width, height: height), strokeCount: count)
    }

    /// Ansicht eines iPad im Querformat.
    private let view = CGSize(width: 1200, height: 800)

    @Test("Verzeichnis: eintragen, entfernen, Reichweite, belegter Bereich mit Textfeldern und Bildern")
    func index() {
        var index = BoardIndex()
        #expect(index.inkBounds == nil)
        #expect(index.occupied(elements: []) == nil)
        #expect(index.strokeCount == 0)
        #expect(index.reach(of: TileID(x: 0, y: 0)) == nil)

        index.set(TileID(x: 0, y: 0), summary(100, 100, 300, 200, count: 4))
        index.set(TileID(x: -2, y: 1), summary(-2000, 1100, 1500, 50, count: 2))
        #expect(index.tiles.count == 2)
        #expect(index.strokeCount == 6)
        #expect(index.reach(of: TileID(x: 0, y: 0)) == CGRect(x: 100, y: 100, width: 300, height: 200))
        #expect(index.inkBounds == CGRect(x: -2000, y: 100, width: 2400, height: 1050))
        #expect(index.occupied(elements: []) == index.inkBounds)
        let withElements = index.occupied(elements: [PageFrame(x: 900, y: -300, width: 200, height: 100), PageFrame(x: 0, y: 0, width: 0, height: 50)])
        #expect(withElements == CGRect(x: -2000, y: -300, width: 3100, height: 1450), "ein Rahmen ohne Ausdehnung zählt nicht")
        #expect(BoardIndex().occupied(elements: [PageFrame(x: 5, y: 6, width: 70, height: 80)]) == CGRect(x: 5, y: 6, width: 70, height: 80))

        index.set(TileID(x: 0, y: 0), summary(100, 100, 50, 50))
        #expect(index.strokeCount == 3)
        index.remove(TileID(x: 0, y: 0))
        index.remove(TileID(x: 9, y: 9))
        #expect(index.tiles.count == 1)
        #expect(index.inkBounds == CGRect(x: -2000, y: 1100, width: 1500, height: 50))
        #expect(index == BoardIndex(tiles: [TileID(x: -2, y: 1): summary(-2000, 1100, 1500, 50, count: 2)]))
    }

    @Test("Laden: Eine Kachel zählt, wenn ihr Inhalt in den Ausschnitt reicht – auch aus der Nachbarkachel heraus")
    func tilesForViewport() {
        let size = BoardGrid.tileSize
        var index = BoardIndex()
        // Langer Strich: beginnt in (0,0) und reicht bis in (2,0).
        index.set(TileID(x: 0, y: 0), summary(900, 300, 1500, 40))
        index.set(TileID(x: 1, y: 0), summary(size + 100, 700, 60, 60))
        index.set(TileID(x: 5, y: 5), summary(5 * size + 10, 5 * size + 10, 20, 20))

        let inThird = CGRect(x: 2 * size + 100, y: 250, width: 200, height: 200)
        #expect(index.tiles(reaching: inThird) == [TileID(x: 0, y: 0)], "der Strich aus (0,0) ist im Ausschnitt über (2,0) zu sehen")
        #expect(index.tiles(reaching: CGRect(x: size, y: 0, width: size, height: size)) == [TileID(x: 0, y: 0), TileID(x: 1, y: 0)])
        #expect(index.tiles(reaching: CGRect(x: -500, y: -500, width: 100, height: 100)).isEmpty)
        #expect(index.tiles(reaching: CGRect(x: -1e6, y: -1e6, width: 2e6, height: 2e6)).count == 3)
        #expect(index.tiles(reaching: .zero).isEmpty)
        #expect(index.tiles(reaching: .null).isEmpty)

        // Fehlen die Angaben einer Kachel, wird sie vorsichtshalber samt einer Kachelbreite ringsum gerechnet.
        index.set(TileID(x: -3, y: -3), nil)
        #expect(index.tiles[TileID(x: -3, y: -3)] != nil, "die Kachel steht im Verzeichnis")
        #expect(index.reach(of: TileID(x: -3, y: -3)) == CGRect(x: -4 * size, y: -4 * size, width: 3 * size, height: 3 * size))
        #expect(index.tiles(reaching: CGRect(x: -1.5 * size, y: -1.5 * size, width: 10, height: 10)) == [TileID(x: -3, y: -3)])
        #expect(index.strokeCount == 3)
        let left = Double(index.inkBounds?.minX ?? 0)
        #expect(left == -4 * size)
        // Unbrauchbare Angaben gelten wie fehlende.
        index.set(TileID(x: 8, y: 8), summary(.infinity, 0, .nan, 10))
        #expect(index.reach(of: TileID(x: 8, y: 8)) == CGRect(x: 7 * size, y: 7 * size, width: 3 * size, height: 3 * size))
    }

    @Test("Ausschnitt: sichtbares Rechteck, Lade- und Haltebereich")
    func camera() {
        let camera = BoardCamera(center: CGPoint(x: 500, y: -200), zoom: 2)
        #expect(camera.visibleRect(viewSize: view) == CGRect(x: 200, y: -400, width: 600, height: 400))
        #expect(BoardCamera.home.visibleRect(viewSize: view) == CGRect(x: -600, y: -400, width: 1200, height: 800))
        #expect(camera.loadRect(viewSize: view) == CGRect(x: -100, y: -600, width: 1200, height: 800), "eine halbe Ansicht ringsum")
        #expect(camera.keepRect(viewSize: view) == CGRect(x: -700, y: -1000, width: 2400, height: 1600))
        #expect(camera.keepRect(viewSize: view).contains(camera.loadRect(viewSize: view)))
        let widest = Double(BoardCamera(center: .zero, zoom: 0).visibleRect(viewSize: view).width)
        #expect(abs(widest - 1200 / BoardCamera.lowestZoom) < 1e-6, "ein Zoom von null rechnet mit dem kleinsten Zoom")
        #expect(camera.centered(on: CGRect(x: 1000, y: 1000, width: 200, height: 100)) == BoardCamera(center: CGPoint(x: 1100, y: 1050), zoom: 2))
    }

    @Test("„Alles zeigen“ und „Zum Anfang“: belegter Bereich passt mit Rand, kleine Inhalte werden nicht vergrößert")
    func showingAll() {
        #expect(BoardCamera.showingAll(nil, viewSize: view) == .home, "leere Fläche: der Anfang")
        #expect(BoardCamera.home == BoardCamera(center: .zero, zoom: 1))

        let wide = CGRect(x: -3000, y: 200, width: 8000, height: 1000)
        let all = BoardCamera.showingAll(wide, viewSize: view)
        #expect(all.center == CGPoint(x: 1000, y: 700))
        #expect(abs(all.zoom - (1200 - 96) / 8000) < 1e-9)
        let visible = all.visibleRect(viewSize: view)
        #expect(visible.contains(wide), "der belegte Bereich ist ganz zu sehen")
        #expect(abs((visible.width - wide.width) * all.zoom - 96) < 1e-6, "links und rechts je 48 Punkt Rand")

        let tall = CGRect(x: 0, y: 0, width: 100, height: 5000)
        #expect(abs(BoardCamera.showingAll(tall, viewSize: view).zoom - (800 - 96) / 5000) < 1e-9)
        let small = CGRect(x: 4000, y: 4000, width: 80, height: 30)
        #expect(BoardCamera.showingAll(small, viewSize: view) == BoardCamera(center: CGPoint(x: 4040, y: 4015), zoom: 1), "nicht über die natürliche Größe hinaus")
        let line = CGRect(x: 0, y: 0, width: 4000, height: 0)
        #expect(BoardCamera.showingAll(line, viewSize: view).zoom < 1, "ein waagerechter Strich hat nur Breite")
        #expect(BoardCamera.showingAll(CGRect(x: 7, y: 7, width: 0, height: 0), viewSize: view) == .home)
        #expect(BoardCamera.showingAll(wide, viewSize: CGSize(width: 90, height: 90)) == .home, "ohne Platz für den Rand bleibt der Anfang")
        let huge = BoardGrid.bounds
        #expect(BoardCamera.showingAll(huge, viewSize: view).zoom == BoardCamera.lowestZoom)
    }

    @Test("Grenzen des Zooms: von der Gesamtansicht bis zur Detailansicht")
    func zoomLimits() {
        #expect(BoardCamera.minimumZoom(occupied: nil, viewSize: view) == BoardCamera.overviewZoom)
        #expect(BoardCamera.minimumZoom(occupied: CGRect(x: 0, y: 0, width: 500, height: 300), viewSize: view) == BoardCamera.overviewZoom, "auch bei wenig Inhalt lässt sich verkleinern")
        let wide = CGRect(x: 0, y: 0, width: 20_000, height: 1000)
        let minimum = BoardCamera.minimumZoom(occupied: wide, viewSize: view)
        #expect(abs(minimum - 0.75 * (1200 - 96) / 20_000) < 1e-9, "tiefer, als „Alles zeigen“ es braucht")
        #expect(minimum < BoardCamera.showingAll(wide, viewSize: view).zoom)
        // Leisten verdecken einen Teil der Ansicht: Auch dann liegt „Alles zeigen“ über der Grenze (SW-86).
        let tall = CGRect(x: 0, y: 0, width: 800, height: 9000), covered = BoardEdges(top: 180, left: 0, bottom: 90, right: 0)
        let limit = BoardCamera.minimumZoom(occupied: tall, viewSize: view, covered: covered)
        #expect(abs(limit - 0.75 * BoardCamera.showingAll(tall, viewSize: view, covered: covered).zoom) < 1e-9)
        #expect(limit < BoardCamera.minimumZoom(occupied: tall, viewSize: view))
        #expect(BoardCamera.minimumZoom(occupied: BoardGrid.bounds, viewSize: view) == BoardCamera.lowestZoom)

        #expect(BoardCamera(center: .zero, zoom: 9).limited(minimumZoom: minimum).zoom == BoardCamera.maximumZoom)
        #expect(BoardCamera(center: .zero, zoom: 0.001).limited(minimumZoom: minimum).zoom == minimum)
        #expect(BoardCamera(center: .zero, zoom: 0.001).limited(minimumZoom: 0).zoom == BoardCamera.lowestZoom)
        #expect(BoardCamera(center: .zero, zoom: .nan).limited(minimumZoom: 0.25).zoom == 1)
        #expect(BoardCamera(center: .zero, zoom: 2).limited(minimumZoom: 99).zoom == BoardCamera.maximumZoom)
        let far = BoardCamera(center: CGPoint(x: 1e8, y: -1e8), zoom: 1).limited(minimumZoom: 0.25)
        #expect(far.center == CGPoint(x: 65_535, y: -65_536), "die Mitte bleibt auf der Fläche")
        #expect(BoardCamera(center: CGPoint(x: 10, y: 20), zoom: 1.5).limited(minimumZoom: 0.25) == BoardCamera(center: CGPoint(x: 10, y: 20), zoom: 1.5))
    }

    @Test("Übersicht: belegter Bereich und Ausschnitt maßstäblich, Tippen versetzt den Ausschnitt")
    func minimap() {
        let occupied = CGRect(x: -1000, y: -500, width: 4000, height: 2000)
        let visible = CGRect(x: 0, y: 0, width: 1200, height: 800)
        let map = BoardMinimap(occupied: occupied, visible: visible, size: CGSize(width: 172, height: 112))
        #expect(map.content == occupied, "der Ausschnitt liegt im belegten Bereich")
        #expect(abs(map.scale - 0.04) < 1e-9, "160 Punkt Breite für 4000 Punkt Fläche")
        #expect(map.occupiedFrame == CGRect(x: 6, y: 16, width: 160, height: 80), "mittig, mit Rand")
        let window = map.visibleFrame
        #expect(abs(window.minX - 46) < 1e-9 && abs(window.minY - 36) < 1e-9)
        #expect(abs(window.width - 48) < 1e-9 && abs(window.height - 32) < 1e-9)

        // Ort der Übersicht → Ort der Fläche, hin und zurück.
        let point = map.boardPoint(at: CGPoint(x: 86, y: 56))
        #expect(abs(point.x - 1000) < 1e-6 && abs(point.y - 500) < 1e-6, "Mitte der Übersicht = Mitte des gezeigten Bereichs")
        let back = map.frame(of: CGRect(origin: point, size: .zero)).origin
        #expect(abs(back.x - 86) < 1e-6 && abs(back.y - 56) < 1e-6)
        #expect(map.boardPoint(at: CGPoint(x: -50, y: 500)) == CGPoint(x: -1000, y: 1500), "außerhalb: der nächste Ort am Rand")

        // Der Ausschnitt liegt außerhalb des Belegten: Die Übersicht zeigt beides.
        let away = BoardMinimap(occupied: occupied, visible: CGRect(x: 5000, y: 0, width: 1200, height: 800), size: CGSize(width: 172, height: 112))
        #expect(away.content == CGRect(x: -1000, y: -500, width: 7200, height: 2000))
        #expect(away.visibleFrame.maxX <= 172 - 6 + 1e-9)
        #expect((away.occupiedFrame?.minX ?? 0) >= 6 - 1e-9)

        // Leere Fläche: nur der Ausschnitt.
        let empty = BoardMinimap(occupied: nil, visible: visible, size: CGSize(width: 172, height: 112))
        #expect(empty.occupiedFrame == nil)
        #expect(empty.content == visible)
        #expect(abs(empty.visibleFrame.height - 100) < 1e-9, "der Ausschnitt füllt die Übersicht in der Höhe")
        #expect(BoardMinimap(occupied: nil, visible: .zero, size: .zero).scale == 1)
        let flipped = BoardMinimap(occupied: CGRect(x: 100, y: 100, width: -50, height: -50), visible: visible, size: CGSize(width: 172, height: 112))
        #expect(flipped.occupied == CGRect(x: 50, y: 50, width: 50, height: 50))
    }

    @Test("Hintergrundmuster: durchgehend über die Fläche, beim Verkleinern gröber")
    func pattern() {
        let base = Double(PaperRuling.gridSpacing)
        #expect(BoardPattern.step(zoom: 1) == base, "in natürlicher Größe die Kästchen des Blatts")
        #expect(BoardPattern.step(zoom: 4) == base)
        #expect(BoardPattern.step(zoom: 0.5) == 2 * base)
        #expect(BoardPattern.step(zoom: 0.25) == 4 * base)
        #expect(BoardPattern.step(zoom: 0.02) * 0.02 >= BoardPattern.minimumScreenStep)
        #expect(BoardPattern.step(zoom: 0) == BoardPattern.step(zoom: BoardCamera.lowestZoom))
        #expect(BoardPattern.step(zoom: 1, base: 0) == base)
        #expect(BoardPattern.step(zoom: 1, base: 40) == 40)

        #expect(BoardPattern.positions(from: -25, to: 31, step: 10) == [-20, -10, 0, 10, 20, 30])
        #expect(BoardPattern.positions(from: 10, to: 30, step: 10) == [10, 20, 30], "die Ränder zählen mit")
        #expect(BoardPattern.positions(from: 1, to: 9, step: 10).isEmpty)
        #expect(BoardPattern.positions(from: 5, to: -5, step: 10).isEmpty)
        #expect(BoardPattern.positions(from: 0, to: 10, step: 0).isEmpty)
        #expect(BoardPattern.positions(from: -.infinity, to: 10, step: 1).isEmpty)
        // Dieselbe Linie liegt in zwei benachbarten Ausschnitten an derselben Stelle.
        let left = BoardPattern.positions(from: -100, to: 3, step: base)
        let right = BoardPattern.positions(from: -3, to: 100, step: base)
        #expect(left.last == 0 && right.first == 0)
    }

    @Test("„Alles zeigen“ neben den Leisten: Der belegte Bereich liegt im freien Teil der Ansicht")
    func showingAllBesideBars() {
        let covered = BoardEdges(top: 120, left: 0, bottom: 80, right: 0)
        let occupied = CGRect(x: 0, y: 0, width: 400, height: 2000)
        let camera = BoardCamera.showingAll(occupied, viewSize: view, covered: covered)
        #expect(abs(camera.zoom - (600 - 96) / 2000.0) < 1e-9, "eingepasst in 600 Punkt freie Höhe")
        let visible = camera.visibleRect(viewSize: view)
        let freeTop = Double(visible.minY) + 120 / camera.zoom
        let freeBottom = Double(visible.maxY) - 80 / camera.zoom
        #expect(freeTop <= 0 && freeBottom >= 2000, "oben und unten bleibt der Bereich frei von den Leisten")
        #expect(abs((0 - freeTop) - (freeBottom - 2000)) < 1e-6, "mittig im freien Teil")
        #expect(BoardCamera.showingAll(occupied, viewSize: view, covered: .none) == BoardCamera.showingAll(occupied, viewSize: view))
        #expect(BoardCamera.showingAll(nil, viewSize: view, covered: covered) == BoardCamera(center: CGPoint(x: 0, y: -20), zoom: 1), "der Anfang liegt mittig zwischen den Leisten")
        let tight = BoardEdges(top: 500, left: 0, bottom: 400, right: 0)
        #expect(BoardCamera.showingAll(occupied, viewSize: view, covered: tight) == BoardCamera.showingAll(occupied, viewSize: view))
        #expect(BoardEdges(top: -5, left: 1, bottom: 2, right: 3) == BoardEdges(top: 0, left: 1, bottom: 2, right: 3))
        #expect(BoardCamera(center: .zero, zoom: 2).movedBehind(BoardEdges(top: 0, left: 100, bottom: 0, right: 20)).center == CGPoint(x: -20, y: 0))
        #expect(BoardCamera(center: .zero, zoom: 0).movedBehind(covered).center == CGPoint(x: 0, y: -20))
    }

    @Test("Gemerkter Ausschnitt: hin und zurück, Unbrauchbares wird abgewiesen")
    func rememberedCamera() {
        let camera = BoardCamera(center: CGPoint(x: -1234.5, y: 678.25), zoom: 0.75)
        #expect(BoardCamera(text: camera.text) == camera)
        #expect(camera.text.hasPrefix("flaeche;"))
        #expect(BoardCamera(text: "flaeche;1e9;0;99")?.zoom == BoardCamera.maximumZoom, "auf zulässige Grenzen begrenzt")
        #expect(BoardCamera(text: "flaeche;1e9;0;99")?.center.x == 65_535)
        for text in ["", "seite;1;2;3", "flaeche;1;2", "flaeche;a;2;1", "flaeche;1;2;0", "flaeche;nan;2;1", "flaeche;1;2;-1", "liste"] {
            #expect(BoardCamera(text: text) == nil, "\(text)")
        }
    }
}
