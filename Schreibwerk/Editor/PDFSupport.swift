//
//  PDFSupport.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 25.12.2026 (v0.6.1, SW-80: Grenze der Bildpunkte für jedes Bild einer PDF-Seite)
//
//  Zweck: Arbeit mit PDF-Dateien – Seitenzahl und Seitengrößen lesen, eine
//  Seite als Bild für den Hintergrund zeichnen, den Text einer Seite
//  für die Suche lesen und die Lage seiner Wörter für das Hervorheben
//  von Fundstellen bestimmen.
//
//  Abhängigkeiten: PDFKit, UIKit, SchreibwerkKern, TextRecognizer
//  (Zerlegen in Wörter).
//

import PDFKit
import SchreibwerkKern
import UIKit

/// Hilfen für PDF-Dateien.
nonisolated enum PDFSupport {
    /// Auflösung des Hintergrundbilds in Pixel je Seitenpunkt.
    static let backgroundScale: CGFloat = 2.5
    /// Höchstzahl der Bildpunkte eines gezeichneten Bilds (etwa 48 MB im Speicher).
    ///
    /// Die Größe einer PDF-Seite bestimmt die Datei, nicht Schreibwerk: Ein Plan oder ein Poster misst leicht mehrere
    /// tausend Punkt je Kante. Ohne Grenze verlangte ein einziges Hintergrundbild dann Hunderte Megabyte, und das
    /// System beendete die App (SW-80).
    static let pixelLimit: CGFloat = 12_000_000

    /// Auflösung, mit der eine Fläche höchstens `pixelLimit` Bildpunkte ergibt.
    ///
    /// - Parameters:
    ///   - scale: gewünschte Bildpunkte je Punkt.
    ///   - size: Größe der Fläche in Punkt.
    /// - Returns: die gewünschte Auflösung oder die größte, die die Grenze einhält.
    static func boundedScale(_ scale: CGFloat, for size: CGSize) -> CGFloat {
        guard size.width > 0, size.height > 0 else {
            return scale
        }
        return min(scale, (pixelLimit / (size.width * size.height)).squareRoot())
    }

    /// Größe einer Seite, wie sie zu sehen ist: Bei einer um 90 oder 270 Grad gedrehten Seite sind Breite und Höhe vertauscht.
    ///
    /// - Parameter page: Seite.
    /// - Returns: Größe in Punkt; `nil`, wenn die Seite keine brauchbare Größe nennt.
    static func shownSize(of page: PDFPage) -> CGSize? {
        let size = page.bounds(for: .cropBox).size
        guard size.width > 0, size.height > 0 else {
            return nil
        }
        return page.rotation % 180 == 0 ? size : CGSize(width: size.height, height: size.width)
    }

    /// Größen aller Seiten einer PDF-Datei.
    ///
    /// - Parameter document: PDF-Datei.
    /// - Returns: Größe je Seite in Punkt; leer ohne Seiten.
    static func pageSizes(of document: PDFDocument) -> [PageSize] {
        (0..<document.pageCount).compactMap { index in
            document.page(at: index).map { PageSize(shownSize(of: $0) ?? PaperFormat.a4Portrait.size) }
        }
    }

    /// Bild einer PDF-Seite in der Auflösung des Hintergrunds – bei sehr großen Seiten in geringerer (`pixelLimit`).
    ///
    /// - Parameters:
    ///   - document: PDF-Datei.
    ///   - pageIndex: Seite, gezählt ab 0.
    /// - Returns: Bild der Seite auf weißem Grund oder `nil`, wenn die Seite fehlt.
    static func image(of document: PDFDocument, pageIndex: Int) -> UIImage? {
        guard let page = document.page(at: pageIndex), let size = shownSize(of: page) else {
            return nil
        }
        return image(of: page, area: CGRect(origin: .zero, size: size), scale: backgroundScale)
    }

    /// Bild eines Ausschnitts einer PDF-Seite.
    ///
    /// Die Grenze der Bildpunkte gilt hier, an der einen Stelle, die zeichnet – für den Hintergrund einer Notizseite
    /// ebenso wie für die Dokumentart „PDF“.
    ///
    /// - Parameters:
    ///   - page: Seite.
    ///   - area: Ausschnitt in Punkt, Ursprung oben links.
    ///   - scale: Bildpunkte je Punkt; bei sehr großen Flächen weniger (`boundedScale`).
    /// - Returns: Bild auf weißem Grund.
    static func image(of page: PDFPage, area: CGRect, scale: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = boundedScale(scale, for: area.size)
        format.opaque = true
        let height = (shownSize(of: page) ?? area.size).height
        return UIGraphicsImageRenderer(size: area.size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: area.size))
            context.cgContext.translateBy(x: -area.minX, y: height - area.minY)
            context.cgContext.scaleBy(x: 1, y: -1)
            page.draw(with: .cropBox, to: context.cgContext)
        }
    }

    /// Text einer PDF-Seite.
    ///
    /// - Parameters:
    ///   - document: PDF-Datei.
    ///   - pageIndex: Seite, gezählt ab 0.
    /// - Returns: Text der Seite; leer, wenn die Seite fehlt oder keinen Text trägt.
    static func text(of document: PDFDocument, pageIndex: Int) -> String {
        document.page(at: pageIndex)?.string ?? ""
    }

    /// Wörter einer PDF-Seite mit ihrer Lage auf der Seite der Notiz.
    ///
    /// Verarbeitung: Der Text der Seite wird zeilenweise an Leerraum in
    /// Wörter zerlegt; den Rahmen jedes Worts liefert die PDF-Datei. Die
    /// Rahmen werden vom Ausschnitt der PDF-Seite (Ursprung unten links,
    /// vor dem Drehen) auf die gezeigte Seite (Ursprung oben links)
    /// umgerechnet.
    ///
    /// - Parameters:
    ///   - page: Seite.
    ///   - pageSize: Größe der gezeigten Seite in Punkt.
    /// - Returns: Zeilen mit Wörtern; leer, wenn die Seite keinen Text trägt.
    static func lines(of page: PDFPage, pageSize: CGSize) -> [RecognizedLine] {
        guard let string = page.string, let shown = shownSize(of: page) else {
            return []
        }
        let transform = page.transform(for: .cropBox)
        let scaleX = pageSize.width / shown.width
        let scaleY = pageSize.height / shown.height
        let text = string as NSString
        var lines: [RecognizedLine] = []
        text.enumerateSubstrings(in: NSRange(location: 0, length: text.length), options: [.byLines, .substringNotRequired]) { _, lineRange, _, _ in
            var words: [RecognizedWord] = []
            let line = text.substring(with: lineRange)
            for range in TextRecognizer.wordRanges(in: line) {
                var wordRange = NSRange(range, in: line)
                wordRange.location += lineRange.location
                guard let found = page.selection(for: wordRange)?.bounds(for: page), found.width > 0, found.height > 0 else {
                    continue
                }
                let bounds = found.applying(transform)
                words.append(RecognizedWord(text: String(line[range]), frame: PageFrame(
                    x: bounds.minX * scaleX, y: (shown.height - bounds.maxY) * scaleY,
                    width: bounds.width * scaleX, height: bounds.height * scaleY
                )))
            }
            if !words.isEmpty {
                lines.append(RecognizedLine(source: .pdf, words: words))
            }
        }
        return lines
    }
}
