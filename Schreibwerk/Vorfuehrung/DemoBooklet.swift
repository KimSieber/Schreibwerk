//
//  DemoBooklet.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 28.12.2026 (v0.6.2)
//
//  Zweck: Zeichnet das PDF-Dokument der Vorführinhalte – eine kleine
//  „Kräuterfibel“ mit Titelblatt und fünf Seiten, je eine für ein Kraut.
//  Die App erzeugt die Datei selbst: Flächen, eigene Zeichnungen und
//  getippter Text mit Textebene, damit die Suche im Dokument Treffer
//  findet. Keine Datei und kein Bild Dritter. Nur in Debug-Bauten
//  enthalten.
//
//  Abgrenzung: Ablegen als Dokument der Bibliothek → DemoContent;
//  Kräutertopf des Titelblatts → DemoPicture.
//
//  Abhängigkeiten: UIKit, DemoPicture, InkMapping.
//

#if DEBUG
import UIKit

/// PDF-Dokument der Vorführinhalte.
nonisolated enum DemoBooklet {
    /// Ein Kraut mit allem, was auf seiner Seite steht.
    struct Herb {
        /// Name.
        let name: String
        /// Standort in wenigen Worten.
        let place: String
        /// Erntezeit.
        let harvest: String
        /// Hinweise zur Pflege.
        let care: String
        /// Bedarf an Sonne und Wasser und Winterhärte, je 1 bis 5.
        let levels: [Int]
        /// Farbe der Seite.
        let hex: String
    }

    /// Größe einer Seite in Punkt (A4 hoch).
    static let pageSize = CGSize(width: 595, height: 842)
    /// Rand links und rechts.
    private static let margin: CGFloat = 56
    /// Farbe des Fließtexts.
    private static let textHex = "#2B2B28"
    /// Farbe der Beschriftungen.
    private static let labelHex = "#77736A"
    /// Farbe des Papiers auf dem Titelblatt und der hellen Flächen.
    private static let paperHex = "#F4EFE1"

    /// Titel des Dokuments.
    ///
    /// - Parameter isGerman: `true` für die deutsche Fassung.
    /// - Returns: Titel.
    static func title(isGerman: Bool) -> String {
        isGerman ? "Kräuterfibel" : "Herb guide"
    }

    /// Die fünf Kräuter der Fibel.
    ///
    /// - Parameter isGerman: `true` für die deutsche Fassung.
    /// - Returns: Kräuter in der Reihenfolge der Seiten.
    static func herbs(isGerman: Bool) -> [Herb] {
        isGerman ? [
            Herb(
                name: "Thymian", place: "Volle Sonne, magerer und durchlässiger Boden", harvest: "Mai bis Oktober",
                care: "Selten gießen und Staunässe meiden. Nach der Blüte um ein Drittel zurückschneiden, dann bleibt der Strauch dicht und treibt neu aus.",
                levels: [5, 1, 4], hex: "#6F8F3A"
            ),
            Herb(
                name: "Salbei", place: "Sonnig und eher trocken", harvest: "April bis September",
                care: "Im Frühjahr kräftig schneiden, aber nicht ins alte Holz. Die Blätter schmecken vor der Blüte am besten und lassen sich gut trocknen.",
                levels: [4, 2, 3], hex: "#5F8F86"
            ),
            Herb(
                name: "Minze", place: "Halbschatten, feuchte und nahrhafte Erde", harvest: "Juni bis September",
                care: "Minze breitet sich stark aus. Am besten wächst sie im Topf oder mit einer Wurzelsperre im Beet. Regelmäßig gießen und alle zwei Jahre teilen.",
                levels: [3, 5, 5], hex: "#2F8F5B"
            ),
            Herb(
                name: "Rosmarin", place: "Warm, sonnig und geschützt", harvest: "ganzjährig, junge Triebe",
                care: "Im Winter vor Frost und Nässe schützen, im Topf an einen hellen und kühlen Platz stellen. Nur mäßig gießen, die Erde darf abtrocknen.",
                levels: [5, 2, 2], hex: "#4F6FA5"
            ),
            Herb(
                name: "Schnittlauch", place: "Sonne oder Halbschatten, feuchte Erde", harvest: "März bis Oktober",
                care: "Regelmäßig zwei Finger breit über dem Boden schneiden, dann treibt er immer wieder aus. Die Blüten sind essbar und locken Bienen an.",
                levels: [3, 4, 5], hex: "#8F6FB5"
            ),
        ] : [
            Herb(
                name: "Thyme", place: "Full sun, poor and well-drained soil", harvest: "May to October",
                care: "Water rarely and avoid wet feet. Cut it back by a third after flowering, and the shrub stays dense and sprouts again.",
                levels: [5, 1, 4], hex: "#6F8F3A"
            ),
            Herb(
                name: "Sage", place: "Sunny and rather dry", harvest: "April to September",
                care: "Prune hard in spring, but never into old wood. The leaves taste best before flowering and are easy to dry.",
                levels: [4, 2, 3], hex: "#5F8F86"
            ),
            Herb(
                name: "Mint", place: "Partial shade, moist and rich soil", harvest: "June to September",
                care: "Mint spreads quickly. It grows best in a pot or behind a root barrier in the bed. Water regularly and divide it every two years.",
                levels: [3, 5, 5], hex: "#2F8F5B"
            ),
            Herb(
                name: "Rosemary", place: "Warm, sunny and sheltered", harvest: "all year, young shoots",
                care: "Protect it from frost and wet in winter, and move a pot to a bright, cool place. Water sparingly and let the soil dry out.",
                levels: [5, 2, 2], hex: "#4F6FA5"
            ),
            Herb(
                name: "Chives", place: "Sun or partial shade, moist soil", harvest: "March to October",
                care: "Cut regularly two fingers above the ground, and it keeps sprouting. The flowers are edible and attract bees.",
                levels: [3, 4, 5], hex: "#8F6FB5"
            ),
        ]
    }

    /// Zeichnet das Dokument.
    ///
    /// - Parameter isGerman: `true` für die deutsche Fassung.
    /// - Returns: PDF-Daten: Titelblatt und je Kraut eine Seite, mit Textebene.
    static func data(isGerman: Bool) -> Data {
        let herbs = Self.herbs(isGerman: isGerman), title = Self.title(isGerman: isGerman)
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: title, kCGPDFContextCreator as String: "Schreibwerk"]
        return UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize), format: format).pdfData { context in
            context.beginPage()
            drawCover(title: title, herbs: herbs, isGerman: isGerman)
            for (index, herb) in herbs.enumerated() {
                context.beginPage()
                drawPage(herb, number: index + 2, count: herbs.count + 1, title: title, isGerman: isGerman)
            }
        }
    }

    /// Schreibt Text in einen Rahmen.
    ///
    /// - Parameters:
    ///   - text: Text.
    ///   - rect: Rahmen; der Text bricht an seiner Breite um.
    ///   - size: Schriftgröße.
    ///   - weight: Schriftstärke.
    ///   - hex: Farbe.
    ///   - alignment: Ausrichtung.
    private static func write(
        _ text: String, in rect: CGRect, size: CGFloat, weight: UIFont.Weight = .regular, hex: String = textHex, alignment: NSTextAlignment = .left
    ) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineSpacing = size * 0.35
        (text as NSString).draw(in: rect, withAttributes: [
            .font: UIFont.systemFont(ofSize: size, weight: weight), .foregroundColor: InkMapping.color(hex: hex), .paragraphStyle: paragraph,
        ])
    }

    /// Füllt ein Rechteck.
    ///
    /// - Parameters:
    ///   - rect: Rechteck.
    ///   - hex: Farbe.
    ///   - radius: Rundung der Ecken.
    private static func fill(_ rect: CGRect, _ hex: String, radius: CGFloat = 0) {
        InkMapping.color(hex: hex).setFill()
        UIBezierPath(roundedRect: rect, cornerRadius: radius).fill()
    }

    /// Zeichnet einen Zweig mit Blättern, aus dem Stiel nach oben wachsend.
    ///
    /// - Parameters:
    ///   - foot: unteres Ende des Stiels.
    ///   - height: Höhe des Zweigs.
    ///   - angle: Neigung im Bogenmaß; 0 = senkrecht.
    ///   - hex: Farbe.
    private static func sprig(from foot: CGPoint, height: CGFloat, angle: CGFloat, _ hex: String) {
        let direction = CGPoint(x: sin(angle), y: -cos(angle))
        let color = InkMapping.color(hex: hex)
        let stem = UIBezierPath()
        stem.move(to: foot)
        stem.addLine(to: CGPoint(x: foot.x + direction.x * height, y: foot.y + direction.y * height))
        stem.lineWidth = height * 0.035
        stem.lineCapStyle = .round
        color.setStroke()
        stem.stroke()
        color.setFill()
        for part in stride(from: 0.3, through: 1.0, by: 0.175) {
            let spot = CGPoint(x: foot.x + direction.x * height * part, y: foot.y + direction.y * height * part)
            for side in [-1.0, 1.0] {
                let turn = angle + side * 0.95
                let leaf = UIBezierPath(ovalIn: CGRect(x: -height * 0.045, y: -height * 0.11, width: height * 0.09, height: height * 0.22))
                leaf.apply(CGAffineTransform(translationX: spot.x + sin(turn) * height * 0.1, y: spot.y - cos(turn) * height * 0.1).rotated(by: turn))
                leaf.fill()
            }
        }
    }

    /// Zeichnet das Titelblatt: Titel, Untertitel, Kräutertopf und die Namen der Kräuter.
    ///
    /// - Parameters:
    ///   - title: Titel.
    ///   - herbs: Kräuter der Fibel.
    ///   - isGerman: `true` für die deutsche Fassung.
    private static func drawCover(title: String, herbs: [Herb], isGerman: Bool) {
        fill(CGRect(origin: .zero, size: pageSize), paperHex)
        fill(CGRect(x: 0, y: 0, width: pageSize.width, height: 18), herbs[2].hex)
        write(title, in: CGRect(x: margin, y: 96, width: pageSize.width - 2 * margin, height: 70), size: 54, weight: .bold, hex: herbs[2].hex, alignment: .center)
        write(
            isGerman ? "Fünf Küchenkräuter für Beet und Balkon" : "Five kitchen herbs for bed and balcony",
            in: CGRect(x: margin, y: 176, width: pageSize.width - 2 * margin, height: 30), size: 20, hex: labelHex, alignment: .center
        )
        UIImage(data: DemoPicture.herbs())?.draw(in: CGRect(x: 137.5, y: 250, width: 320, height: 320))
        let width = (pageSize.width - 2 * margin) / CGFloat(herbs.count)
        for (index, herb) in herbs.enumerated() {
            let left = margin + CGFloat(index) * width
            fill(CGRect(x: left + 6, y: 640, width: width - 12, height: 6), herb.hex, radius: 3)
            write(herb.name, in: CGRect(x: left, y: 654, width: width, height: 22), size: 13, weight: .medium, alignment: .center)
        }
        write(
            isGerman ? "Standort · Ernte · Pflege" : "Location · Harvest · Care",
            in: CGRect(x: margin, y: 760, width: pageSize.width - 2 * margin, height: 22), size: 13, hex: labelHex, alignment: .center
        )
    }

    /// Zeichnet die Seite eines Krauts: Kopf, Zweig, Standort, Ernte, Bedarf und Pflege.
    ///
    /// - Parameters:
    ///   - herb: Kraut.
    ///   - number: Seitenzahl ab 1.
    ///   - count: Zahl der Seiten.
    ///   - title: Titel des Dokuments für die Fußzeile.
    ///   - isGerman: `true` für die deutsche Fassung.
    private static func drawPage(_ herb: Herb, number: Int, count: Int, title: String, isGerman: Bool) {
        let width = pageSize.width - 2 * margin
        fill(CGRect(x: 0, y: 0, width: pageSize.width, height: 132), herb.hex)
        write(herb.name, in: CGRect(x: margin, y: 52, width: width, height: 60), size: 44, weight: .bold, hex: "#FFFFFF")

        // Zweig im Kreis rechts.
        InkMapping.color(hex: paperHex).setFill()
        UIBezierPath(ovalIn: CGRect(x: 364, y: 176, width: 176, height: 176)).fill()
        for (angle, height) in [(-0.5, 96.0), (0.5, 96), (0, 132)] {
            sprig(from: CGPoint(x: 452, y: 336), height: height, angle: angle, herb.hex)
        }

        let labels = isGerman ? ["Standort", "Ernte", "Sonne", "Wasser", "Winterhart", "Pflege"] : ["Location", "Harvest", "Sun", "Water", "Hardy", "Care"]
        write(labels[0].uppercased(), in: CGRect(x: margin, y: 176, width: 290, height: 18), size: 11, weight: .semibold, hex: labelHex)
        write(herb.place, in: CGRect(x: margin, y: 196, width: 290, height: 56), size: 17, weight: .medium)
        write(labels[1].uppercased(), in: CGRect(x: margin, y: 264, width: 290, height: 18), size: 11, weight: .semibold, hex: labelHex)
        write(herb.harvest, in: CGRect(x: margin, y: 284, width: 290, height: 28), size: 17, weight: .medium)

        // Bedarf als Reihen von fünf Punkten; hoch genug, dass sie auf dem iPad im Querformat ganz zu sehen sind.
        for (row, level) in herb.levels.enumerated() {
            let y = 344 + CGFloat(row) * 32
            write(labels[2 + row], in: CGRect(x: margin, y: y, width: 120, height: 22), size: 15)
            for dot in 0 ..< 5 {
                InkMapping.color(hex: dot < level ? herb.hex : "#DDD8CB").setFill()
                UIBezierPath(ovalIn: CGRect(x: margin + 130 + CGFloat(dot) * 28, y: y + 1, width: 18, height: 18)).fill()
            }
        }

        fill(CGRect(x: margin, y: 484, width: width, height: 150), paperHex, radius: 14)
        write(labels[5], in: CGRect(x: margin + 22, y: 502, width: width - 44, height: 26), size: 19, weight: .bold, hex: herb.hex)
        write(herb.care, in: CGRect(x: margin + 22, y: 534, width: width - 44, height: 92), size: 15)

        fill(CGRect(x: margin, y: 780, width: width, height: 1), "#DDD8CB")
        write(title, in: CGRect(x: margin, y: 790, width: width / 2, height: 18), size: 11, hex: labelHex)
        write("\(number) / \(count)", in: CGRect(x: margin + width / 2, y: 790, width: width / 2, height: 18), size: 11, hex: labelHex, alignment: .right)
    }
}
#endif
