//
//  BoardMiniatureTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//
//  Zweck: Tests der Miniatur für die kleine Übersicht (SW-33): Auflösung,
//  Bild je Kachel, Zusammensetzen, nur Geändertes wird neu gezeichnet,
//  Ruhe während des Schreibens, Anbindung an das Modell der Fläche und an
//  die Ansicht.
//
//  Abgrenzung: Die große erzeugte Fläche misst `BoardEditorTests.largeBoard`.
//
//  Abhängigkeiten: Testing, PencilKit, UIKit, SwiftUI, SchreibwerkKern,
//  Schreibwerk.
//

import PencilKit
@testable import Schreibwerk
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit

/// Ablage aus dem Speicher für die Miniatur: Zeichnungen und ihre Stände je Kachel.
final class MiniatureStore {
    /// Zeichnungen je Kachel.
    var drawings: [TileID: Data] = [:]
    /// Stände je Kachel.
    var stamps: [TileID: FileStamp] = [:]
    /// Kacheln, deren Zeichnung gelesen wurde, in der Reihenfolge des Lesens.
    var read: [TileID] = []
    /// `true`, solange „geschrieben“ wird.
    var isBusy = false
    /// Kachel, nach deren Lesen „geschrieben“ wird.
    var busyAfter: TileID?

    /// Legt eine Kachel mit einem Strich an oder ändert sie.
    ///
    /// - Parameters:
    ///   - tile: Kachel.
    ///   - version: Stand; ein anderer Wert gilt als geänderte Datei.
    func set(_ tile: TileID, version: Int = 1) {
        let origin = BoardGrid.frame(of: tile).origin
        let strokes = (0..<version).map { BoardSupport.stroke(x: origin.x + 100, y: origin.y + 100 + CGFloat($0) * 200, length: 600) }
        drawings[tile] = PKDrawing(strokes: strokes).dataRepresentation()
        stamps[tile] = FileStamp(modified: Date(timeIntervalSinceReferenceDate: Double(version)), size: version)
    }

    /// Zugang für die Miniatur.
    var source: BoardMiniature.Source {
        BoardMiniature.Source(
            stamps: { tiles in self.stamps.filter { tiles.contains($0.key) } },
            drawing: { tile in
                self.read.append(tile)
                if tile == self.busyAfter {
                    self.isBusy = true
                }
                return self.drawings[tile]
            }
        )
    }
}

@Suite("Miniatur der kleinen Übersicht")
struct BoardMiniatureTests {
    /// Helligkeit eines Bildpunkts.
    ///
    /// - Parameters:
    ///   - image: Bild mit einem Bildpunkt je Punkt.
    ///   - x: Spalte.
    ///   - y: Zeile von oben.
    /// - Returns: Helligkeit zwischen 0 (schwarz) und 1 (weiß).
    private func brightness(_ image: UIImage, x: Int, y: Int) -> CGFloat {
        let pixel = AssignmentSupport.pixel(image, x: x, y: y)
        return (pixel.red + pixel.green + pixel.blue) / 3
    }

    @Test("Die Auflösung richtet sich nach dem belegten Bereich und ändert sich nur in Stufen")
    func scales() {
        let box = BoardMiniature.pixelBox
        #expect(box == CGSize(width: 320, height: 200))
        #expect(BoardMiniature.pixelScale(for: CGRect(x: 0, y: 0, width: 3200, height: 1000)) == 0.1)
        #expect(BoardMiniature.pixelScale(for: CGRect(x: 0, y: 0, width: 1000, height: 4000)) == 0.05)
        #expect(BoardMiniature.pixelScale(for: .zero) == 200, "ein Punkt ohne Ausdehnung teilt nicht durch null")
        // Die nächste Zweierpotenz über dem Bedarf; ein wenig Wachstum ändert die Stufe nicht.
        #expect(BoardMiniature.inkScale(for: CGRect(x: 0, y: 0, width: 3200, height: 1000)) == 0.125)
        #expect(BoardMiniature.inkScale(for: CGRect(x: 0, y: 0, width: 3600, height: 1000)) == 0.125)
        #expect(BoardMiniature.inkScale(for: CGRect(x: 0, y: 0, width: 6000, height: 1000)) == 0.0625)
        // Grenzen: eine winzige Fläche wird nicht größer als halbe Auflösung gezeichnet, eine riesige nicht feiner als 1/64.
        #expect(BoardMiniature.inkScale(for: CGRect(x: 0, y: 0, width: 50, height: 50)) == 0.5)
        #expect(BoardMiniature.inkScale(for: CGRect(x: 0, y: 0, width: 500_000, height: 500_000)) == 1.0 / 64)
    }

    @Test("Die Handschrift einer Kachel wird klein gezeichnet; eine leere oder unlesbare Zeichnung ergibt kein Bild")
    func render() async throws {
        let drawing = PKDrawing(strokes: [BoardSupport.stroke(x: 100, y: 200, length: 800)])
        let made = try #require(await BoardMiniature.render(drawing.dataRepresentation(), scale: 0.25))
        #expect(made.bounds == drawing.bounds)
        #expect(abs(made.image.size.width * made.image.scale - drawing.bounds.width * 0.25) <= 2)
        #expect(await BoardMiniature.render(PKDrawing().dataRepresentation(), scale: 0.25) == nil)
        #expect(await BoardMiniature.render(Data("kaputt".utf8), scale: 0.25) == nil)
    }

    @Test("Das Bild zeigt Striche und Textfelder an ihrem Ort auf weißem Grund")
    func compose() async throws {
        let occupied = CGRect(x: 1000, y: 2000, width: 1600, height: 1000)
        let drawing = PKDrawing(strokes: [BoardSupport.stroke(x: 1200, y: 2500, length: 1200)].map {
            var stroke = $0
            stroke.path = PKStrokePath(
                controlPoints: stroke.path.map { PKStrokePoint(location: $0.location, timeOffset: $0.timeOffset, size: CGSize(width: 60, height: 60), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2) },
                creationDate: stroke.path.creationDate
            )
            return stroke
        })
        let ink = try #require(await BoardMiniature.render(drawing.dataRepresentation(), scale: 0.25))
        let piece = BoardMiniature.Piece(stamp: nil, scale: 0.25, bounds: ink.bounds, image: ink.image)
        let empty = BoardMiniature.Piece(stamp: nil, scale: 0.25, bounds: nil, image: nil)
        let image = BoardMiniature.compose(occupied: occupied, pieces: [piece, empty], overlay: BoardMiniature.Overlay())
        // 1600 × 1000 passt mit dem Faktor 0,2 in 320 × 200.
        #expect(image.size == CGSize(width: 320, height: 200))
        #expect(brightness(image, x: 160, y: 100) < 0.5, "der Strich liegt in der Mitte")
        #expect(brightness(image, x: 160, y: 30) > 0.95, "daneben ist das Blatt weiß")
        #expect(brightness(image, x: 10, y: 100) > 0.95, "links vom Strich ist das Blatt weiß")

        // Ein Textfeld außerhalb des Bereichs wird übergangen, eines darin gezeichnet.
        var inside = PageElement.text(frame: PageFrame(x: 1100, y: 2050, width: 1400, height: 500), text: "MMMM")
        inside.fontSize = 400
        let outside = PageElement.text(frame: PageFrame(x: 9000, y: 9000, width: 1400, height: 500), text: "MMMM")
        let withText = BoardMiniature.compose(occupied: occupied, pieces: [], overlay: BoardMiniature.Overlay(elements: [inside, outside]))
        let dark = (20..<300).contains { brightness(withText, x: $0, y: 50) < 0.6 }
        #expect(dark, "das Textfeld steht im Bild")
        // Ein Bereich ohne Ausdehnung ergibt ein Bild von einem Bildpunkt.
        #expect(BoardMiniature.compose(occupied: .zero, pieces: [], overlay: BoardMiniature.Overlay()).size.width >= 1)
    }

    @Test("Neu gezeichnet wird nur, was sich geändert hat; während des Schreibens ruht die Arbeit")
    func refresh() async {
        let store = MiniatureStore()
        let tiles = [TileID(x: 0, y: 0), TileID(x: 1, y: 0), TileID(x: 0, y: 1)]
        tiles.forEach { store.set($0) }
        let occupied = CGRect(x: 0, y: 0, width: 2048, height: 2048)
        let miniature = BoardMiniature()
        #expect(miniature.image == nil)

        // Erster Durchgang: alle Kacheln.
        var outcome = await miniature.refresh(occupied: occupied, tiles: tiles, overlay: { BoardMiniature.Overlay() }, source: store.source, isBusy: { store.isBusy })
        #expect(outcome == .done)
        #expect(miniature.renderCount == 3)
        #expect(miniature.area == occupied)
        let first = miniature.image
        #expect(first != nil)

        // Nichts geändert: nichts gelesen, nichts gezeichnet.
        store.read = []
        outcome = await miniature.refresh(occupied: occupied, tiles: tiles, overlay: { BoardMiniature.Overlay() }, source: store.source, isBusy: { store.isBusy })
        #expect(outcome == .done)
        #expect(store.read.isEmpty)
        #expect(miniature.renderCount == 3)

        // Eine Kachel geändert: nur sie.
        store.set(tiles[1], version: 2)
        outcome = await miniature.refresh(occupied: occupied, tiles: tiles, overlay: { BoardMiniature.Overlay() }, source: store.source, isBusy: { store.isBusy })
        #expect(store.read == [tiles[1]])
        #expect(miniature.renderCount == 4)

        // Während geschrieben wird: nichts, das Bild bleibt.
        store.isBusy = true
        store.set(tiles[0], version: 2)
        store.read = []
        let before = miniature.image
        outcome = await miniature.refresh(occupied: occupied, tiles: tiles, overlay: { BoardMiniature.Overlay() }, source: store.source, isBusy: { store.isBusy })
        #expect(outcome == .postponed)
        #expect(store.read.isEmpty)
        #expect(miniature.image === before)

        // Beginnt das Schreiben mitten im Durchgang, endet er vor der nächsten Kachel.
        store.isBusy = false
        store.set(tiles[2], version: 2)
        store.busyAfter = tiles[0]
        outcome = await miniature.refresh(occupied: occupied, tiles: tiles, overlay: { BoardMiniature.Overlay() }, source: store.source, isBusy: { store.isBusy })
        #expect(outcome == .postponed)
        #expect(store.read == [tiles[0]])
        #expect(miniature.image === before)
        // Beginnt es nach der letzten Kachel, wird nicht mehr zusammengesetzt.
        store.isBusy = false
        store.busyAfter = tiles[2]
        outcome = await miniature.refresh(occupied: occupied, tiles: tiles, overlay: { BoardMiniature.Overlay() }, source: store.source, isBusy: { store.isBusy })
        #expect(outcome == .postponed)
        #expect(miniature.image === before)
        store.isBusy = false
        store.busyAfter = nil
        outcome = await miniature.refresh(occupied: occupied, tiles: tiles, overlay: { BoardMiniature.Overlay() }, source: store.source, isBusy: { store.isBusy })
        #expect(outcome == .done)
        #expect(miniature.image !== before)

        // Eine entfernte Kachel wird vergessen; eine Kachel ohne Datei gilt als leer.
        store.drawings[tiles[2]] = nil
        store.stamps[tiles[2]] = nil
        outcome = await miniature.refresh(occupied: occupied, tiles: [tiles[0], tiles[2]], overlay: { BoardMiniature.Overlay() }, source: store.source, isBusy: { false })
        #expect(miniature.pieces[tiles[1]] == nil)
        #expect(miniature.pieces[tiles[2]]?.image == nil)
        #expect(miniature.pieces[tiles[0]]?.image != nil)

        // Ein viel größerer Bereich braucht eine gröbere Auflösung: alles wird neu gezeichnet.
        let count = miniature.renderCount
        let wide = CGRect(x: 0, y: 0, width: 40_000, height: 2048)
        outcome = await miniature.refresh(occupied: wide, tiles: [tiles[0]], overlay: { BoardMiniature.Overlay() }, source: store.source, isBusy: { false })
        #expect(miniature.renderCount == count + 1)
        #expect(miniature.pieces[tiles[0]]?.scale == BoardMiniature.inkScale(for: wide))
        #expect(miniature.area == wide)

        // Ein abgelöster Durchgang endet, ohne das Bild zu ändern.
        store.set(tiles[0], version: 3)
        let held = miniature.image
        let task = Task { await miniature.refresh(occupied: wide, tiles: [tiles[0]], overlay: { BoardMiniature.Overlay() }, source: store.source, isBusy: { false }) }
        task.cancel()
        #expect(await task.value == .postponed)
        #expect(miniature.image === held)

        miniature.clear()
        #expect(miniature.image == nil)
        #expect(miniature.area == nil)
        #expect(miniature.pieces.isEmpty)
    }

    @Test("Das Modell zeichnet die Miniatur nach dem Öffnen und nach dem Speichern – nicht, solange geschrieben wird")
    func model() async throws {
        let fixture = try await BoardFixture()
        let id = fixture.boardID
        let delay = BoardModel.miniatureDelay
        BoardModel.miniatureDelay = .milliseconds(30)
        defer { BoardModel.miniatureDelay = delay }
        let model = BoardModel(boardID: id, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next)
        // Vor dem Öffnen gibt es nichts zu zeichnen.
        #expect(await model.refreshMiniature() == .done)
        await model.open()
        await model.waitForMiniature()
        #expect(model.miniature.image == nil, "eine leere Fläche hat keine Miniatur")

        // Ein anderes Gerät schreibt eine Kachel: Nach dem Abgleich steht sie in der Miniatur.
        let tile = TileID(x: 0, y: 0)
        let strokes = [BoardSupport.stroke(x: 100, y: 100, length: 500)]
        let summary = try #require(BoardInk.summary(of: strokes))
        try await fixture.service.perform { store in
            try store.saveTile(PKDrawing(strokes: strokes).dataRepresentation(), summary: summary, boardID: id, tile: tile)
        }
        await model.syncFromStorage()
        #expect(model.occupied != nil)
        var isWriting = true
        model.isWriting = { isWriting }
        #expect(await model.refreshMiniature() == .postponed)
        #expect(model.miniature.image == nil, "während des Schreibens wird nicht gezeichnet")
        // Der geplante Durchgang versucht es in Abständen erneut und zeichnet in der ersten Schreibpause.
        model.scheduleMiniature()
        await model.waitForMiniature()
        #expect(model.miniature.image == nil)
        isWriting = false
        #expect(await fixture.wait(5) { model.miniature.image != nil })
        #expect(model.miniature.area == model.occupied)
        #expect(model.miniature.renderCount == 1)

        // Wird die Fläche leer, verschwindet die Miniatur.
        try await fixture.service.perform { store in try store.removeTile(boardID: id, tile: tile) }
        await model.syncFromStorage()
        #expect(model.occupied == nil)
        #expect(await model.refreshMiniature() == .done)
        #expect(model.miniature.image == nil)

        // Nach dem Schließen wird nichts mehr geplant.
        await model.close()
        model.scheduleMiniature()
        await model.waitForMiniature()
        #expect(model.miniature.image == nil)
        try await Support.remove(fixture.root)
    }

    @Test("Die Übersicht zeigt die Miniatur dort, wo ihr Bereich liegt")
    func view() {
        let occupied = CGRect(x: 0, y: 0, width: 2000, height: 1000)
        let image = BoardMiniature.compose(occupied: occupied, pieces: [], overlay: BoardMiniature.Overlay())
        Support.render(
            BoardMinimapView(occupied: occupied, visible: CGRect(x: 0, y: 0, width: 800, height: 600), miniature: image, miniatureArea: occupied) { _ in },
            size: CGSize(width: 200, height: 140)
        )
        // Ohne Bereich zum Bild bleibt es bei der getönten Fläche.
        Support.render(
            BoardMinimapView(occupied: occupied, visible: CGRect(x: 0, y: 0, width: 800, height: 600), miniature: image, miniatureArea: nil) { _ in },
            size: CGSize(width: 200, height: 140)
        )
    }
}
