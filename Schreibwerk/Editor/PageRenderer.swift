//
//  PageRenderer.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Geändert: 25.12.2026 (v0.6.1: Vermerk „Handschrift nicht lesbar“ an der Eingabe, SW-74)
//
//  Zweck: Zeichnet eine ganze Seite – Papier, PDF-Hintergrund, Bilder,
//  Textfelder und Handschrift – in einen Grafikkontext. Dieselbe Routine
//  erzeugt das Vorschaubild, die Vorlage für die Texterkennung und die
//  Seiten des PDF-Exports, damit alle drei dasselbe zeigen wie der Editor.
//
//  Die Handschrift wird immer mit hellem Erscheinungsbild gezeichnet,
//  damit Tinten auf dem weißen Papier nicht umgefärbt werden.
//
//  Abhängigkeiten: PDFKit, PencilKit, UIKit, SchreibwerkKern, PaperView
//  (PaperPainter), InkMapping.
//

import PDFKit
import PencilKit
import SchreibwerkKern
import UIKit

/// Alles, was zum Zeichnen einer Seite nötig ist.
struct PageRenderInput {
    /// Beschreibung der Seite.
    let page: PageMetadata
    /// Handschrift oder `nil`.
    let drawing: PKDrawing?
    /// Bild der PDF-Seite, die den Hintergrund bildet, oder `nil`.
    let background: UIImage?
    /// Geladene Bilder der Bildelemente nach Dateiname.
    let images: [String: UIImage]
    /// PDF-Seite des Hintergrunds für den Export (wird als Vektor gezeichnet) oder `nil`.
    var pdfPage: PDFPage?
    /// Aufträge der Seite; ihre Zeichen erscheinen am linken Rand über der Handschrift.
    var assignments: [Assignment] = []
    /// Notizzettel der Seite, der unterste zuerst; sie verdecken, was unter ihnen liegt.
    var slips: [Slip] = []
    /// `true`, wenn Handschrift der Seite oder eines ihrer Zettel auf diesem Gerät nicht lesbar ist und deshalb im Bild fehlt (SW-74).
    var isInkUnreadable = false

    /// Legt die Eingabe an.
    ///
    /// - Parameters:
    ///   - page: Beschreibung der Seite.
    ///   - drawing: Handschrift oder `nil`.
    ///   - background: Hintergrundbild oder `nil`.
    ///   - images: Bilder der Bildelemente nach Dateiname.
    init(page: PageMetadata, drawing: PKDrawing?, background: UIImage? = nil, images: [String: UIImage] = [:]) {
        self.page = page
        self.drawing = drawing
        self.background = background
        self.images = images
    }
}

/// Zeichnet Seiten.
enum PageRenderer {
    /// Breite des Vorschaubilds in Pixel.
    static let previewWidth: CGFloat = 480
    /// Güte des Vorschaubilds (JPEG).
    static let previewQuality: CGFloat = 0.75

    /// Zeichnet eine Seite in einen Kontext.
    ///
    /// - Parameters:
    ///   - input: Inhalt der Seite.
    ///   - context: Grafikkontext, Ursprung oben links.
    ///   - scale: Faktor von Seitenpunkten auf Kontextkoordinaten.
    ///   - inkScale: Auflösung der Handschrift in Pixel je Seitenpunkt.
    static func draw(_ input: PageRenderInput, in context: CGContext, scale: CGFloat, inkScale: CGFloat) {
        let rect = CGRect(origin: .zero, size: input.page.size.cgSize)
        context.saveGState()
        context.scaleBy(x: scale, y: scale)
        let hasBackground = input.background != nil || input.pdfPage != nil
        PaperPainter.draw(in: context, style: hasBackground ? .blank : input.page.paper.style, pageSize: rect.size, scale: 1)
        UIGraphicsPushContext(context)
        if let pdfPage = input.pdfPage {
            context.saveGState()
            context.translateBy(x: 0, y: rect.height)
            context.scaleBy(x: 1, y: -1)
            pdfPage.draw(with: .cropBox, to: context)
            context.restoreGState()
        } else {
            input.background?.draw(in: rect)
        }
        for element in input.page.elements {
            draw(element, images: input.images)
        }
        if let drawing = input.drawing, !drawing.strokes.isEmpty {
            var ink: UIImage?
            UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
                ink = drawing.image(from: rect, scale: inkScale)
            }
            ink?.draw(in: rect)
        }
        for slip in input.slips {
            SlipPainter.draw(slip, in: context, inkScale: inkScale)
        }
        if !input.assignments.isEmpty {
            AssignmentPainter.draw(input.assignments, placements: AssignmentLayout.placements(for: input.assignments, pageSize: input.page.size))
        }
        UIGraphicsPopContext()
        context.restoreGState()
    }

    /// Zeichnet ein Element der Seite in den aktuellen Kontext.
    ///
    /// - Parameters:
    ///   - element: Textfeld oder Bild.
    ///   - images: Bilder der Bildelemente nach Dateiname.
    static func draw(_ element: PageElement, images: [String: UIImage]) {
        let frame = element.frame.cgRect
        switch element.kind {
        case .shape:
            // Als Pfad gezeichnet: Im PDF bleibt die Form ein Vektor.
            guard let style = element.shape, let context = UIGraphicsGetCurrentContext() else {
                return
            }
            context.saveGState()
            let path = style.path(in: frame)
            if let hex = style.fillHex {
                context.addPath(path)
                context.setFillColor(InkMapping.color(hex: hex).withAlphaComponent(style.fillOpacity).cgColor)
                context.fillPath()
            }
            if let hex = style.lineHex {
                context.addPath(path)
                context.setStrokeColor(InkMapping.color(hex: hex).cgColor)
                context.setLineWidth(style.lineWidth)
                context.strokePath()
            }
            context.restoreGState()
        case .image:
            if let name = element.attachment, let image = images[name] {
                image.draw(in: frame)
            }
        case .text:
            let attributes = textAttributes(for: element)
            (element.text ?? "").draw(
                with: frame.insetBy(dx: textInset, dy: textInset),
                options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                attributes: attributes, context: nil
            )
        }
    }

    /// Innenabstand des Texts in einem Textfeld in Punkt (wie im Editor).
    static let textInset: CGFloat = 6

    /// Schrift und Farbe eines Textfelds.
    ///
    /// - Parameter element: Textfeld.
    /// - Returns: Attribute für das Zeichnen des Texts.
    static func textAttributes(for element: PageElement) -> [NSAttributedString.Key: Any] {
        let size = CGFloat(element.fontSize ?? PageElement.defaultFontSize)
        let color = InkMapping.color(hex: element.colorHex ?? PageElement.defaultColorHex)
        return [.font: UIFont.systemFont(ofSize: size), .foregroundColor: color]
    }

    /// Bild einer Seite.
    ///
    /// - Parameters:
    ///   - input: Inhalt der Seite.
    ///   - width: Breite des Bilds in Pixel.
    /// - Returns: Bild im Seitenverhältnis der Seite.
    static func image(_ input: PageRenderInput, width: CGFloat) -> UIImage {
        let pageSize = input.page.size.cgSize
        let scale = width / max(pageSize.width, 1)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        let size = CGSize(width: width, height: (pageSize.height * scale).rounded())
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            draw(input, in: context.cgContext, scale: scale, inkScale: max(scale, 1))
        }
    }

    /// Vorschaubild einer Seite als JPEG.
    ///
    /// - Parameter input: Inhalt der Seite.
    /// - Returns: JPEG-Daten oder `nil`, wenn sich das Bild nicht kodieren lässt.
    static func previewData(_ input: PageRenderInput) -> Data? {
        image(input, width: previewWidth).jpegData(compressionQuality: previewQuality)
    }
}

/// Erzeugt PDF-Dateien aus Seiten.
enum PDFExporter {
    /// Auflösung der Handschrift im PDF in Pixel je Seitenpunkt.
    static let inkScale: CGFloat = 3

    /// Dateiname für den Export einer Notiz.
    ///
    /// - Parameter title: Titel der Notiz.
    /// - Returns: Titel ohne Zeichen, die in Dateinamen stören, mit der Endung „.pdf“; ohne brauchbaren Titel „Schreibwerk.pdf“.
    static func fileName(for title: String) -> String {
        let forbidden = CharacterSet(charactersIn: "/\\:*?\"<>|\n\r\t")
        let cleaned = title.components(separatedBy: forbidden).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        return (cleaned.isEmpty ? "Schreibwerk" : String(cleaned.prefix(80))) + ".pdf"
    }

    /// Blatt, das vor den Seiten einer Notiz im PDF steht (Auftragsliste des Notizbuchs).
    struct LeadingSheet {
        /// Größe des Blatts in Punkt.
        let size: CGSize
        /// Zeichnet das Blatt in Seitenkoordinaten; der Kontext ist der aktuelle Kontext von UIKit.
        let draw: (CGContext) -> Void
    }

    /// Schreibt Seiten als PDF.
    ///
    /// - Parameters:
    ///   - inputs: Inhalt der Seiten in ihrer Reihenfolge.
    ///   - leading: Blätter, die vor den Seiten stehen.
    /// - Returns: PDF-Daten; jede Seite in ihrer eigenen Größe.
    static func data(for inputs: [PageRenderInput], leading: [LeadingSheet] = []) -> Data {
        let firstSize = leading.first?.size ?? inputs.first?.page.size.cgSize ?? PaperFormat.a4Portrait.size
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: firstSize))
        return renderer.pdfData { context in
            for sheet in leading {
                context.beginPage(withBounds: CGRect(origin: .zero, size: sheet.size), pageInfo: [:])
                sheet.draw(context.cgContext)
            }
            for input in inputs {
                context.beginPage(withBounds: CGRect(origin: .zero, size: input.page.size.cgSize), pageInfo: [:])
                PageRenderer.draw(input, in: context.cgContext, scale: 1, inkScale: inkScale)
            }
        }
    }

    /// Schreibt Seiten als PDF-Datei in den temporären Ordner.
    ///
    /// - Parameters:
    ///   - inputs: Inhalt der Seiten in ihrer Reihenfolge.
    ///   - leading: Blätter, die vor den Seiten stehen.
    ///   - title: Titel der Notiz (für den Dateinamen).
    /// - Returns: Adresse der Datei.
    /// - Throws: Fehler des Dateisystems.
    static func write(_ inputs: [PageRenderInput], leading: [LeadingSheet] = [], title: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("Export-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(fileName(for: title))
        try data(for: inputs, leading: leading).write(to: url, options: .atomic)
        return url
    }
}
