//
//  PDFSupport.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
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
enum PDFSupport {
    /// Auflösung des Hintergrundbilds in Pixel je Seitenpunkt.
    static let backgroundScale: CGFloat = 2.5

    /// Größen aller Seiten einer PDF-Datei.
    ///
    /// - Parameter data: Inhalt der PDF-Datei.
    /// - Returns: Größe je Seite in Punkt; leer, wenn sich die Datei nicht lesen lässt.
    static func pageSizes(of data: Data) -> [PageSize] {
        guard let document = PDFDocument(data: data) else {
            return []
        }
        return (0..<document.pageCount).compactMap { index in
            document.page(at: index).map { PageSize($0.bounds(for: .cropBox).size) }
        }
    }

    /// Bild einer PDF-Seite.
    ///
    /// - Parameters:
    ///   - data: Inhalt der PDF-Datei.
    ///   - pageIndex: Seite, gezählt ab 0.
    /// - Returns: Bild der Seite auf weißem Grund oder `nil`, wenn die Seite fehlt.
    static func image(of data: Data, pageIndex: Int) -> UIImage? {
        guard let document = PDFDocument(data: data), let page = document.page(at: pageIndex) else {
            return nil
        }
        let bounds = page.bounds(for: .cropBox)
        let format = UIGraphicsImageRendererFormat()
        format.scale = backgroundScale
        format.opaque = true
        return UIGraphicsImageRenderer(size: bounds.size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: bounds.size))
            context.cgContext.translateBy(x: 0, y: bounds.height)
            context.cgContext.scaleBy(x: 1, y: -1)
            page.draw(with: .cropBox, to: context.cgContext)
        }
    }

    /// Text einer PDF-Seite.
    ///
    /// - Parameters:
    ///   - data: Inhalt der PDF-Datei.
    ///   - pageIndex: Seite, gezählt ab 0.
    /// - Returns: Text der Seite; leer, wenn die Seite fehlt oder keinen Text trägt.
    static func text(of data: Data, pageIndex: Int) -> String {
        PDFDocument(data: data)?.page(at: pageIndex)?.string ?? ""
    }

    /// Wörter einer PDF-Seite mit ihrer Lage auf der Seite der Notiz.
    ///
    /// Verarbeitung: Der Text der Seite wird zeilenweise an Leerraum in
    /// Wörter zerlegt; den Rahmen jedes Worts liefert die PDF-Datei. Die
    /// Rahmen werden vom Ausschnitt der PDF-Seite (Ursprung unten links)
    /// auf die Seite der Notiz (Ursprung oben links) umgerechnet.
    ///
    /// - Parameters:
    ///   - data: Inhalt der PDF-Datei.
    ///   - pageIndex: Seite, gezählt ab 0.
    ///   - pageSize: Größe der Seite der Notiz in Punkt.
    /// - Returns: Zeilen mit Wörtern; leer, wenn die Seite fehlt oder keinen Text trägt.
    static func lines(of data: Data, pageIndex: Int, pageSize: CGSize) -> [RecognizedLine] {
        guard let document = PDFDocument(data: data), let page = document.page(at: pageIndex), let string = page.string else {
            return []
        }
        let box = page.bounds(for: .cropBox)
        guard box.width > 0, box.height > 0 else {
            return []
        }
        let scaleX = pageSize.width / box.width
        let scaleY = pageSize.height / box.height
        let text = string as NSString
        var lines: [RecognizedLine] = []
        text.enumerateSubstrings(in: NSRange(location: 0, length: text.length), options: [.byLines, .substringNotRequired]) { _, lineRange, _, _ in
            var words: [RecognizedWord] = []
            let line = text.substring(with: lineRange)
            for range in TextRecognizer.wordRanges(in: line) {
                var wordRange = NSRange(range, in: line)
                wordRange.location += lineRange.location
                guard let bounds = page.selection(for: wordRange)?.bounds(for: page), bounds.width > 0, bounds.height > 0 else {
                    continue
                }
                words.append(RecognizedWord(text: String(line[range]), frame: PageFrame(
                    x: (bounds.minX - box.minX) * scaleX, y: (box.maxY - bounds.maxY) * scaleY,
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
