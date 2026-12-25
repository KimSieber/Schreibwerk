//
//  BoardRenderer.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 15.12.2026 (v0.2.5: Knoten und Verbindungen einer Mindmap über der Handschrift)
//  Geändert: 25.12.2026 (v0.6.1: nennt Kacheln mit nicht lesbarer Handschrift, SW-74)
//
//  Zweck: Zeichnet den belegten Bereich eines Whiteboards – als
//  Vorschaubild für die Bibliothek und als PDF auf einem Blatt in
//  passender Größe.
//
//  Die Handschrift wird Kachel für Kachel als Bild gezeichnet, in Stücken
//  begrenzter Größe; so bleibt der Speicherbedarf auch bei einer großen
//  Fläche klein. Die Auflösung richtet sich nach der Größe des Bereichs.
//
//  Abhängigkeiten: PencilKit, UIKit, SchreibwerkKern, PaperView
//  (PaperPainter), PageRenderer (Elemente, Dateiname).
//

import PencilKit
import SchreibwerkKern
import UIKit

/// Alles, was zum Zeichnen des belegten Bereichs einer Fläche nötig ist.
struct BoardRenderInput {
    /// Zeichnung einer Kachel.
    struct Tile: Sendable {
        /// Kachel.
        let tile: TileID
        /// Daten der Zeichnung (Flächenkoordinaten).
        let drawing: Data
    }

    /// Hintergrund der Fläche.
    let style: PaperStyle
    /// Belegter Bereich in Flächenkoordinaten.
    let occupied: CGRect
    /// Zeichnungen der Kacheln.
    let tiles: [Tile]
    /// Textfelder und Bilder in Zeichenreihenfolge.
    let elements: [PageElement]
    /// Geladene Bilder der Bildelemente nach Dateiname.
    let images: [String: UIImage]
    /// Knoten und Verbindungen einer Mindmap; `nil` auf einem Whiteboard.
    var mind: MindRenderInput?
}

/// Zeichnet Flächen.
enum BoardRenderer {
    /// Rand um den belegten Bereich in Punkt.
    static let margin: CGFloat = 36
    /// Größte Kantenlänge eines PDF-Blatts in Punkt (5,08 m – darüber zeigen PDF-Programme das Blatt nicht mehr zuverlässig).
    static let maximumSheetSide: CGFloat = 14_400
    /// Größte Zahl der Bildpunkte, die die Handschrift im PDF insgesamt belegen soll.
    static let pixelBudget: CGFloat = 60_000_000
    /// Kantenlänge der Stücke, in denen die Handschrift gezeichnet wird, in Flächenpunkten.
    static let pieceSide: CGFloat = 1024
    /// Größte Zahl der Punkte oder Linien des Hintergrundmusters je Richtung.
    static let patternLimit = 260

    /// Bereich, der gezeichnet wird: der belegte Bereich mit Rand.
    ///
    /// - Parameter occupied: belegter Bereich.
    /// - Returns: Bereich in Flächenkoordinaten.
    static func area(for occupied: CGRect) -> CGRect {
        occupied.standardized.insetBy(dx: -margin, dy: -margin)
    }

    /// Maßstab des PDF-Blatts.
    ///
    /// - Parameter area: Bereich, der gezeichnet wird.
    /// - Returns: 1, solange das Blatt in natürlicher Größe nicht länger als `maximumSheetSide` wird; sonst entsprechend kleiner.
    static func sheetScale(for area: CGRect) -> CGFloat {
        min(1, maximumSheetSide / max(area.width, area.height, 1))
    }

    /// Auflösung der Handschrift im PDF in Bildpunkten je Flächenpunkt.
    ///
    /// - Parameter area: Bereich, der gezeichnet wird.
    /// - Returns: 3 wie beim Export von Seiten, bei großen Flächen weniger, damit das Bild der Handschrift das Budget einhält; mindestens 0,5.
    static func inkScale(for area: CGRect) -> CGFloat {
        let fitting = (pixelBudget / max(area.width * area.height, 1)).squareRoot()
        return min(PDFExporter.inkScale, max(fitting, 0.5))
    }

    /// Abstand des Hintergrundmusters für einen Bereich.
    ///
    /// - Parameters:
    ///   - area: Bereich, der gezeichnet wird.
    ///   - scale: Faktor von Flächenpunkten auf Kontextkoordinaten.
    /// - Returns: Abstand in Flächenpunkten: wie auf dem Bildschirm, aber so grob, dass je Richtung höchstens `patternLimit` Linien entstehen.
    static func patternStep(for area: CGRect, scale: CGFloat) -> CGFloat {
        var step = CGFloat(BoardPattern.step(zoom: Double(scale)))
        while max(area.width, area.height) / step > CGFloat(patternLimit) {
            step *= 2
        }
        return step
    }

    /// Kacheln, deren Handschrift sich auf diesem Gerät nicht lesen lässt; `draw` lässt sie aus (SW-74).
    ///
    /// - Parameter input: Inhalt der Fläche.
    /// - Returns: betroffene Kacheln.
    static func unreadableTiles(in input: BoardRenderInput) -> [TileID] {
        input.tiles.filter { !InkHold.isReadable($0.drawing) }.map(\.tile)
    }

    /// Zeichnet einen Bereich der Fläche in einen Kontext.
    ///
    /// - Parameters:
    ///   - input: Inhalt der Fläche.
    ///   - area: Bereich in Flächenkoordinaten; seine linke obere Ecke liegt im Ursprung des Kontexts.
    ///   - context: Grafikkontext, Ursprung oben links.
    ///   - scale: Faktor von Flächenpunkten auf Kontextkoordinaten.
    ///   - inkScale: Auflösung der Handschrift in Bildpunkten je Flächenpunkt.
    static func draw(_ input: BoardRenderInput, area: CGRect, in context: CGContext, scale: CGFloat, inkScale: CGFloat) {
        context.saveGState()
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: area.width * scale, height: area.height * scale))
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -area.minX, y: -area.minY)
        drawPattern(input.style, area: area, in: context, scale: scale)
        UIGraphicsPushContext(context)
        for element in input.elements where element.frame.cgRect.intersects(area) {
            PageRenderer.draw(element, images: input.images)
        }
        for tile in input.tiles {
            guard let drawing = try? PKDrawing(data: tile.drawing), !drawing.strokes.isEmpty else {
                continue
            }
            for piece in pieces(of: drawing.bounds.intersection(area)) {
                var ink: UIImage?
                UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
                    ink = drawing.image(from: piece, scale: inkScale)
                }
                ink?.draw(in: piece)
            }
        }
        if let mind = input.mind {
            MindPainter.draw(mind)
        }
        UIGraphicsPopContext()
        context.restoreGState()
    }

    /// Zeichnet Punkte oder Karos über einen Bereich.
    ///
    /// - Parameters:
    ///   - style: Hintergrund; nur Punkte und Karos haben ein Muster.
    ///   - area: Bereich in Flächenkoordinaten.
    ///   - context: Grafikkontext in Flächenkoordinaten.
    ///   - scale: Faktor von Flächenpunkten auf Kontextkoordinaten.
    static func drawPattern(_ style: PaperStyle, area: CGRect, in context: CGContext, scale: CGFloat) {
        guard style == .dotted || style == .squared else {
            return
        }
        let step = patternStep(for: area, scale: scale)
        let columns = BoardPattern.positions(from: Double(area.minX), to: Double(area.maxX), step: Double(step))
        let rows = BoardPattern.positions(from: Double(area.minY), to: Double(area.maxY), step: Double(step))
        context.setStrokeColor(PaperPainter.lineColor)
        context.setFillColor(PaperPainter.lineColor)
        if style == .squared {
            context.setLineWidth(max(PaperPainter.lineWidth, 0.35 / scale))
            for x in columns {
                context.move(to: CGPoint(x: x, y: Double(area.minY)))
                context.addLine(to: CGPoint(x: x, y: Double(area.maxY)))
            }
            for y in rows {
                context.move(to: CGPoint(x: Double(area.minX), y: y))
                context.addLine(to: CGPoint(x: Double(area.maxX), y: y))
            }
            context.strokePath()
        } else {
            let radius = max(Double(PaperPainter.dotRadius), 0.5 / Double(scale))
            for x in columns {
                for y in rows {
                    context.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
                }
            }
            context.fillPath()
        }
    }

    /// Teilt einen Bereich in Stücke begrenzter Größe.
    ///
    /// - Parameter rect: Bereich in Flächenkoordinaten.
    /// - Returns: Stücke, die den Bereich lückenlos bedecken; leer bei leerem Bereich.
    static func pieces(of rect: CGRect) -> [CGRect] {
        guard !rect.isNull, rect.width > 0, rect.height > 0 else {
            return []
        }
        var result: [CGRect] = []
        var y = rect.minY
        while y < rect.maxY {
            let height = min(pieceSide, rect.maxY - y)
            var x = rect.minX
            while x < rect.maxX {
                let width = min(pieceSide, rect.maxX - x)
                result.append(CGRect(x: x, y: y, width: width, height: height))
                x += width
            }
            y += height
        }
        return result
    }

    /// Bild des belegten Bereichs.
    ///
    /// - Parameters:
    ///   - input: Inhalt der Fläche.
    ///   - width: Breite des Bilds in Bildpunkten; ein sehr hoher Bereich wird so verkleinert, dass das Bild höchstens doppelt so hoch wie breit ist.
    /// - Returns: Bild des belegten Bereichs mit Rand.
    static func image(_ input: BoardRenderInput, width: CGFloat) -> UIImage {
        let area = area(for: input.occupied)
        let scale = min(width / area.width, 2 * width / area.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        let size = CGSize(width: max((area.width * scale).rounded(), 1), height: max((area.height * scale).rounded(), 1))
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            draw(input, area: area, in: context.cgContext, scale: scale, inkScale: min(max(scale, 0.05), 2))
        }
    }

    /// Vorschaubild für die Bibliothek als JPEG.
    ///
    /// - Parameter input: Inhalt der Fläche.
    /// - Returns: JPEG-Daten oder `nil`, wenn sich das Bild nicht kodieren lässt.
    static func previewData(_ input: BoardRenderInput) -> Data? {
        image(input, width: PageRenderer.previewWidth).jpegData(compressionQuality: PageRenderer.previewQuality)
    }

    /// Größe des PDF-Blatts für einen belegten Bereich.
    ///
    /// - Parameter occupied: belegter Bereich.
    /// - Returns: Größe in Punkt: der Bereich mit Rand, bei sehr großen Flächen verkleinert.
    static func sheetSize(for occupied: CGRect) -> CGSize {
        let area = area(for: occupied)
        let scale = sheetScale(for: area)
        return CGSize(width: (area.width * scale).rounded(.up), height: (area.height * scale).rounded(.up))
    }

    /// Schreibt den belegten Bereich als PDF: ein Blatt in passender Größe.
    ///
    /// - Parameter input: Inhalt der Fläche.
    /// - Returns: PDF-Daten.
    static func pdfData(_ input: BoardRenderInput) -> Data {
        let area = area(for: input.occupied)
        let bounds = CGRect(origin: .zero, size: sheetSize(for: input.occupied))
        return UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
            context.beginPage()
            draw(input, area: area, in: context.cgContext, scale: sheetScale(for: area), inkScale: inkScale(for: area))
        }
    }

    /// Schreibt den belegten Bereich als PDF-Datei in den temporären Ordner.
    ///
    /// - Parameters:
    ///   - input: Inhalt der Fläche.
    ///   - title: Titel des Whiteboards (für den Dateinamen).
    /// - Returns: Adresse der Datei.
    /// - Throws: Fehler des Dateisystems.
    static func write(_ input: BoardRenderInput, title: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("Export-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(PDFExporter.fileName(for: title))
        try pdfData(input).write(to: url, options: .atomic)
        return url
    }
}
