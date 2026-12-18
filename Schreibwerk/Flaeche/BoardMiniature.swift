//
//  BoardMiniature.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//
//  Zweck: Verkleinertes Bild des belegten Bereichs für die kleine
//  Übersicht (SW-33): Striche, Textfelder, Bilder, in der Mindmap Knoten
//  und Verbindungen.
//
//  Damit auch eine große Fläche nicht bremst, wird je Kachel ein kleines
//  Bild der Handschrift gemerkt und nur neu gezeichnet, wenn sich die
//  Datei der Kachel geändert hat; gelesen und gezeichnet wird abseits des
//  Hauptthreads. Während geschrieben wird, ruht die Arbeit.
//
//  Abgrenzung: Wann neu gezeichnet wird, bestimmt `BoardModel`; die Lage
//  in der Übersicht rechnet der Kern (`BoardMinimap`).
//
//  Abhängigkeiten: Observation, PencilKit, UIKit, SchreibwerkKern,
//  PageRenderer, MindPainter.
//

import Observation
import PencilKit
import SchreibwerkKern
import UIKit

/// Verkleinertes Bild einer Fläche für die kleine Übersicht.
@Observable
final class BoardMiniature {
    /// Kleines Bild der Handschrift einer Kachel.
    struct Piece {
        /// Stand der Datei, aus der das Bild stammt.
        let stamp: FileStamp?
        /// Auflösung in Bildpunkten je Flächenpunkt.
        let scale: CGFloat
        /// Bereich der Striche in Flächenkoordinaten; `nil`, wenn die Kachel keine Striche hat.
        let bounds: CGRect?
        /// Bild der Striche; `nil`, wenn die Kachel keine Striche hat.
        let image: UIImage?
    }

    /// Was außer der Handschrift ins Bild kommt.
    struct Overlay {
        /// Textfelder und Bilder in Zeichenreihenfolge.
        var elements: [PageElement] = []
        /// Geladene Bilder der Bildelemente nach Dateiname.
        var images: [String: UIImage] = [:]
        /// Knoten und Verbindungen einer Mindmap.
        var mind: MindRenderInput?
    }

    /// Zugang zu den Kacheln in der Ablage.
    struct Source {
        /// Stände der Zeichnungen der genannten Kacheln.
        let stamps: ([TileID]) async -> [TileID: FileStamp]
        /// Daten der Zeichnung einer Kachel; `nil`, wenn sie fehlt oder noch nicht geladen ist.
        let drawing: (TileID) async -> Data?
    }

    /// Ergebnis eines Durchgangs.
    enum Outcome: Equatable {
        /// Das Bild ist auf dem Stand der Ablage.
        case done
        /// Es wird geschrieben oder der Durchgang wurde abgelöst: später erneut versuchen.
        case postponed
    }

    /// Größe des Bilds in Bildpunkten: die Übersicht ohne ihren Rand, doppelt aufgelöst.
    static let pixelBox = CGSize(
        width: (BoardMinimapView.size.width - 2 * BoardMinimap.inset) * 2, height: (BoardMinimapView.size.height - 2 * BoardMinimap.inset) * 2
    )
    /// Gröbste und feinste Auflösung der Bilder je Kachel.
    static let scaleRange: ClosedRange<CGFloat> = (1.0 / 64)...0.5

    /// Bild des belegten Bereichs oder `nil`, solange keines gezeichnet ist.
    private(set) var image: UIImage?
    /// Bereich der Fläche, den das Bild zeigt.
    private(set) var area: CGRect?
    /// Bilder je Kachel.
    @ObservationIgnored private(set) var pieces: [TileID: Piece] = [:]
    /// Anzahl der Kacheln, die seit dem Anlegen gezeichnet wurden (für Tests und Messungen).
    @ObservationIgnored private(set) var renderCount = 0

    /// Legt eine leere Miniatur an.
    init() {}

    /// Bildpunkte je Flächenpunkt, mit denen der belegte Bereich in die Übersicht passt.
    ///
    /// - Parameter occupied: belegter Bereich.
    /// - Returns: Faktor von Flächenpunkten auf Bildpunkte.
    static func pixelScale(for occupied: CGRect) -> CGFloat {
        min(pixelBox.width / max(occupied.width, 1), pixelBox.height / max(occupied.height, 1))
    }

    /// Auflösung der Bilder je Kachel: die nächste Zweierpotenz über dem Bedarf, damit ein wachsender Bereich nicht bei jeder Änderung alle Kacheln neu zeichnet.
    ///
    /// - Parameter occupied: belegter Bereich.
    /// - Returns: Bildpunkte je Flächenpunkt.
    static func inkScale(for occupied: CGRect) -> CGFloat {
        let wanted = pow(2, log2(pixelScale(for: occupied)).rounded(.up))
        return min(max(wanted, scaleRange.lowerBound), scaleRange.upperBound)
    }

    /// Zeichnet die Handschrift einer Kachel klein – abseits des Hauptthreads.
    ///
    /// - Parameters:
    ///   - data: Daten der Zeichnung.
    ///   - scale: Bildpunkte je Flächenpunkt.
    /// - Returns: Bereich der Striche und ihr Bild; `nil`, wenn die Zeichnung leer oder nicht lesbar ist.
    nonisolated static func render(_ data: Data, scale: CGFloat) async -> (bounds: CGRect, image: UIImage)? {
        guard let drawing = try? PKDrawing(data: data), !drawing.strokes.isEmpty else {
            return nil
        }
        let bounds = drawing.bounds
        var image: UIImage?
        // Die Fläche ist immer hell; im dunklen Modus färbte das System die Tinten sonst um.
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = drawing.image(from: bounds, scale: scale)
        }
        return image.map { (bounds, $0) }
    }

    /// Setzt das Bild des belegten Bereichs zusammen.
    ///
    /// - Parameters:
    ///   - occupied: belegter Bereich in Flächenkoordinaten.
    ///   - pieces: Bilder der Handschrift je Kachel.
    ///   - overlay: Textfelder, Bilder und Knoten.
    /// - Returns: Bild auf weißem Grund – die Fläche ist immer hell.
    static func compose(occupied: CGRect, pieces: [Piece], overlay: Overlay) -> UIImage {
        let scale = pixelScale(for: occupied)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        let size = CGSize(width: max((occupied.width * scale).rounded(), 1), height: max((occupied.height * scale).rounded(), 1))
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let context = renderer.cgContext
            context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            context.fill(CGRect(origin: .zero, size: size))
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -occupied.minX, y: -occupied.minY)
            for element in overlay.elements where element.frame.cgRect.intersects(occupied) {
                PageRenderer.draw(element, images: overlay.images)
            }
            for piece in pieces {
                if let image = piece.image, let bounds = piece.bounds {
                    image.draw(in: bounds)
                }
            }
            if let mind = overlay.mind {
                MindPainter.draw(mind)
            }
        }
    }

    /// Verwirft Bild und gemerkte Kacheln: Die Fläche ist leer.
    func clear() {
        pieces = [:]
        image = nil
        area = nil
    }

    /// Bringt das Bild auf den Stand der Ablage.
    ///
    /// Verarbeitung: Gezeichnet werden nur Kacheln, deren Datei sich seit
    /// dem letzten Durchgang geändert hat oder deren Bild eine andere
    /// Auflösung braucht. Vor jeder Kachel wird geprüft, ob geschrieben
    /// wird oder der Durchgang abgelöst wurde; dann endet er, und das
    /// bisherige Bild bleibt stehen.
    ///
    /// - Parameters:
    ///   - occupied: belegter Bereich in Flächenkoordinaten.
    ///   - tiles: Kacheln der Fläche.
    ///   - overlay: liefert Textfelder, Bilder und Knoten zum Zeitpunkt des Zusammensetzens.
    ///   - source: Zugang zu den Kacheln in der Ablage.
    ///   - isBusy: `true`, solange geschrieben wird.
    /// - Returns: ob das Bild auf dem Stand ist oder der Durchgang aufgeschoben wurde.
    func refresh(occupied: CGRect, tiles: [TileID], overlay: () -> Overlay, source: Source, isBusy: () -> Bool) async -> Outcome {
        guard !isBusy() else {
            return .postponed
        }
        let scale = Self.inkScale(for: occupied)
        let stamps = await source.stamps(tiles)
        let listed = Set(tiles)
        for tile in pieces.keys where !listed.contains(tile) {
            pieces[tile] = nil
        }
        for tile in tiles {
            let stamp = stamps[tile]
            if let known = pieces[tile], known.stamp == stamp, known.scale == scale {
                continue
            }
            if isBusy() || Task.isCancelled {
                return .postponed
            }
            let rendered: (bounds: CGRect, image: UIImage)?
            if let data = await source.drawing(tile) {
                rendered = await Self.render(data, scale: scale)
            } else {
                rendered = nil
            }
            pieces[tile] = Piece(stamp: stamp, scale: scale, bounds: rendered?.bounds, image: rendered?.image)
            renderCount += 1
        }
        if isBusy() || Task.isCancelled {
            return .postponed
        }
        image = Self.compose(occupied: occupied, pieces: tiles.compactMap { pieces[$0] }, overlay: overlay())
        area = occupied
        return .done
    }
}
