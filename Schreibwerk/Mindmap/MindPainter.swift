//
//  MindPainter.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//  Geändert: 18.12.2026 (v0.3.5: Bild im Knoten über dem Text, SW-37)
//
//  Zweck: Misst und zeichnet die Knoten und Verbindungen einer Mindmap.
//  Derselbe Zeichner dient der Zeichenfläche, dem Vorschaubild und dem
//  PDF – so sieht die Mindmap überall gleich aus.
//
//  - `MindRenderInput`: Baum, Anordnung und Handschrift zum Zeichnen.
//  - `MindPainter`: Farben der Hauptäste, Größe eines Knotens aus Text
//    und Handschrift, Zeichnen von Knoten, Verbindung und Zähler.
//
//  Abgrenzung: Anordnung der Knoten und Verlauf der Verbindungen →
//  Kern (`MindLayout`, `MindConnector`); Knotenebene der Zeichenfläche →
//  MindSheetView.
//
//  Abhängigkeiten: UIKit, PencilKit, SchreibwerkKern, WerkDesign
//  (Kennfarben).
//

import PencilKit
import SchreibwerkKern
import UIKit
import WerkDesign

/// Was zum Zeichnen einer Mindmap nötig ist.
struct MindRenderInput {
    /// Baum der Knoten.
    let tree: MindTree
    /// Anordnung der sichtbaren Knoten.
    let layout: MindLayout
    /// Bilder der Handschrift je Knoten.
    let inkImages: [UUID: UIImage]
    /// Bilder der Knoten (SW-37).
    var images: [UUID: UIImage] = [:]
}

/// Misst und zeichnet Knoten und Verbindungen.
enum MindPainter {
    /// Farben der Hauptäste in der Reihenfolge, in der sie vergeben werden (Kennfarben der „…werk“-Familie).
    static let branchPalette: [String] = [
        WerkSwatch.blue, .coral, .teal, .purple, .amber, .pink, .green, .red, .navy, .magenta, .brown, .slate
    ].map(\.rawValue)
    /// Farbe des Themas, solange keine gewählt ist.
    static let topicHex = WerkSwatch.navy.rawValue
    /// Farbe eines Knotens, dessen Ast keine Farbe hat.
    static let neutralHex = WerkSwatch.slate.rawValue
    /// Größte Breite des Texts in einem Knoten; längerer Text bricht um.
    static let maximumTextWidth: CGFloat = 240
    /// Größte Fläche, die die Handschrift in einem Knoten einnimmt; größere wird verkleinert.
    static let maximumInkSize = CGSize(width: 280, height: 140)
    /// Kleinste Größe eines Knotens (Tippfläche).
    static let minimumSize = CGSize(width: 64, height: 40)
    /// Abstand zwischen Handschrift und Text in einem Knoten.
    static let inkTextGap: CGFloat = 4
    /// Größte Fläche, die das Bild eines Knotens einnimmt.
    static let maximumImageSize = CGSize(width: 160, height: 200)
    /// Abstand zwischen dem Bild und dem, was darunter steht.
    static let imageGap: CGFloat = 6
    /// Rundung der Ecken des Bilds.
    static let imageCornerRadius: CGFloat = 6
    /// Halbmesser des Zählers an einem eingeklappten Knoten.
    static let badgeRadius: CGFloat = 12
    /// Abstand des Zählers vom Knoten.
    static let badgeGap: CGFloat = 5
    /// Farbe des Texts auf hellem Grund.
    static let textColor = UIColor(white: 0.11, alpha: 1)
    /// Auflösung, in der die Handschrift eines Knotens gezeichnet wird.
    static let inkScale: CGFloat = 3

    /// Platzhalter eines Knotens ohne Text und Handschrift.
    static var placeholder: String {
        String(localized: "Neuer Punkt")
    }

    // MARK: - Farben

    /// Farbe zu einem gespeicherten Hex-Text.
    ///
    /// - Parameter hex: Hex-Text, z. B. „#378ADD“.
    /// - Returns: Farbe; die neutrale Farbe, wenn der Text fehlt oder keine Farbe bezeichnet.
    static func color(hex: String?) -> UIColor {
        let value = hex.flatMap(WerkPalette.value(fromHex:)) ?? WerkPalette.value(fromHex: neutralHex) ?? 0
        let parts = WerkPalette.components(value)
        return UIColor(red: parts.red, green: parts.green, blue: parts.blue, alpha: 1)
    }

    /// Farbe, in der ein Knoten gezeichnet wird.
    ///
    /// - Parameters:
    ///   - id: Kennung des Knotens.
    ///   - tree: Baum.
    /// - Returns: Hex-Text: die eigene Farbe, sonst die des Asts; für das Thema die Themenfarbe, sonst die neutrale Farbe.
    static func colorHex(of id: UUID, in tree: MindTree) -> String {
        tree.colorHex(of: id) ?? (id == tree.rootID ? topicHex : neutralHex)
    }

    /// Farbe des Texts auf einer gefüllten Fläche.
    ///
    /// - Parameter hex: Farbe der Fläche.
    /// - Returns: Weiß auf dunklen, fast Schwarz auf hellen Farben.
    static func textColor(on hex: String) -> UIColor {
        WerkPalette.luminance(WerkPalette.value(fromHex: hex) ?? 0) > 0.55 ? textColor : .white
    }

    // MARK: - Maße

    /// Schrift eines Knotens.
    ///
    /// - Parameter depth: Ebene des Knotens (0 = Thema).
    /// - Returns: Schrift: das Thema am größten, Hauptäste hervorgehoben.
    static func font(depth: Int) -> UIFont {
        switch depth {
        case 0: return .systemFont(ofSize: 20, weight: .semibold)
        case 1: return .systemFont(ofSize: 17, weight: .medium)
        default: return .systemFont(ofSize: 16, weight: .regular)
        }
    }

    /// Innenabstand eines Knotens.
    ///
    /// - Parameter depth: Ebene des Knotens (0 = Thema).
    /// - Returns: Abstand links und rechts (`width`), oben und unten (`height`).
    static func padding(depth: Int) -> CGSize {
        depth == 0 ? CGSize(width: 20, height: 13) : CGSize(width: 14, height: 9)
    }

    /// Rundung der Ecken eines Knotens.
    ///
    /// - Parameter depth: Ebene des Knotens (0 = Thema).
    /// - Returns: Halbmesser.
    static func cornerRadius(depth: Int) -> CGFloat {
        depth == 0 ? 18 : (depth == 1 ? 13 : 11)
    }

    /// Eigenschaften, mit denen der Text eines Knotens gesetzt wird.
    ///
    /// - Parameters:
    ///   - depth: Ebene des Knotens.
    ///   - color: Farbe des Texts.
    /// - Returns: Schrift, Farbe und mittige Ausrichtung.
    static func attributes(depth: Int, color: UIColor) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping
        return [.font: font(depth: depth), .foregroundColor: color, .paragraphStyle: paragraph]
    }

    /// Platz, den ein Text in einem Knoten braucht.
    ///
    /// - Parameters:
    ///   - text: Text.
    ///   - depth: Ebene des Knotens.
    /// - Returns: Größe, auf ganze Punkte aufgerundet; breiter als `maximumTextWidth` wird der Text nicht.
    static func textSize(_ text: String, depth: Int) -> CGSize {
        let bounds = (text as NSString).boundingRect(
            with: CGSize(width: maximumTextWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attributes(depth: depth, color: textColor), context: nil
        )
        return CGSize(width: bounds.width.rounded(.up), height: bounds.height.rounded(.up))
    }

    /// Größe, in der die Handschrift eines Knotens gezeigt wird.
    ///
    /// - Parameter drawn: Größe der Zeichnung, wie sie geschrieben wurde.
    /// - Returns: dieselbe Größe, solange sie in `maximumInkSize` passt; sonst im Seitenverhältnis verkleinert.
    static func inkDisplaySize(for drawn: CGSize) -> CGSize {
        let factor = min(1, maximumInkSize.width / max(drawn.width, 1), maximumInkSize.height / max(drawn.height, 1))
        return CGSize(width: max((drawn.width * factor).rounded(.up), 1), height: max((drawn.height * factor).rounded(.up), 1))
    }

    /// Größe, in der das Bild eines Knotens gezeigt wird: höchstens 160 Punkt breit und 200 Punkt hoch, nie vergrößert.
    ///
    /// - Parameter image: Größe des Bilds in Bildpunkten.
    /// - Returns: Größe im Knoten, Seitenverhältnis erhalten.
    static func imageDisplaySize(for image: CGSize) -> CGSize {
        let factor = min(1, maximumImageSize.width / max(image.width, 1), maximumImageSize.height / max(image.height, 1))
        return CGSize(width: max((image.width * factor).rounded(.up), 1), height: max((image.height * factor).rounded(.up), 1))
    }

    /// Größen, in denen die Bilder der Knoten gezeigt werden.
    ///
    /// - Parameter images: Bilder je Knoten.
    /// - Returns: Größe im Knoten je Knoten.
    static func imageSizes(of images: [UUID: UIImage]) -> [UUID: CGSize] {
        images.mapValues { displaySize(of: $0) }
    }

    /// Größe, in der ein Bild im Knoten gezeigt wird.
    ///
    /// - Parameter image: Bild des Knotens.
    /// - Returns: Größe im Knoten.
    static func displaySize(of image: UIImage) -> CGSize {
        imageDisplaySize(for: CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale))
    }

    /// Text, für den im Knoten Platz bleibt.
    ///
    /// - Parameters:
    ///   - text: Text des Knotens.
    ///   - hasOther: `true`, wenn der Knoten Handschrift oder ein Bild hat – dann braucht er keinen Platzhalter.
    ///   - isEditing: `true`, solange der Text getippt wird: Auch ohne Text bleibt eine Zeile frei.
    /// - Returns: Text und ob er ein Platzhalter ist; `nil`, wenn kein Platz für Text gebraucht wird.
    static func placedText(_ text: String, hasOther: Bool, isEditing: Bool) -> (text: String, isPlaceholder: Bool)? {
        shownText(text, hasInk: hasOther) ?? (isEditing ? (" ", true) : nil)
    }

    /// Abstand vom oberen Innenrand eines Knotens bis zu seinem Text: Platz für Bild und Handschrift darüber.
    ///
    /// - Parameters:
    ///   - inkSize: Größe, in der die Handschrift gezeigt wird, oder `nil`.
    ///   - imageSize: Größe, in der das Bild gezeigt wird, oder `nil`.
    /// - Returns: Abstand in Punkt; 0 für einen Knoten nur mit Text.
    static func textOffset(inkSize: CGSize?, imageSize: CGSize?) -> CGFloat {
        (imageSize.map { $0.height + imageGap } ?? 0) + (inkSize.map { $0.height + inkTextGap } ?? 0)
    }

    /// Text, den ein Knoten zeigt.
    ///
    /// - Parameters:
    ///   - text: Text des Knotens.
    ///   - hasInk: `true`, wenn der Knoten Handschrift oder ein Bild trägt.
    /// - Returns: der Text ohne Leerraum am Rand; der Platzhalter, wenn der Knoten weder Text noch Handschrift noch Bild hat; `nil`, wenn kein Text zu zeigen ist.
    static func shownText(_ text: String, hasInk: Bool) -> (text: String, isPlaceholder: Bool)? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return (trimmed, false)
        }
        return hasInk ? nil : (placeholder, true)
    }

    /// Größe eines Knotens: Er wächst mit seinem Inhalt.
    ///
    /// - Parameters:
    ///   - text: Text des Knotens.
    ///   - depth: Ebene des Knotens.
    ///   - inkSize: Größe, in der die Handschrift gezeigt wird, oder `nil`.
    ///   - imageSize: Größe, in der das Bild gezeigt wird, oder `nil`.
    ///   - isEditing: `true`, solange der Text getippt wird: Dann bleibt immer eine Zeile für das Eingabefeld frei.
    /// - Returns: Größe mit Innenabstand, mindestens `minimumSize`.
    static func size(text: String, depth: Int, inkSize: CGSize?, imageSize: CGSize? = nil, isEditing: Bool = false) -> CGSize {
        var content = inkSize ?? .zero
        if let shown = placedText(text, hasOther: inkSize != nil || imageSize != nil, isEditing: isEditing) {
            let needed = textSize(shown.text, depth: depth)
            content.width = max(content.width, needed.width)
            content.height += (inkSize == nil ? 0 : inkTextGap) + needed.height
        }
        if let imageSize {
            content.width = max(content.width, imageSize.width)
            content.height += imageSize.height + (content.height > 0 ? imageGap : 0)
        }
        let padding = padding(depth: depth)
        return CGSize(
            width: max(content.width + 2 * padding.width, minimumSize.width),
            height: max(content.height + 2 * padding.height, minimumSize.height)
        )
    }

    /// Größen aller Knoten eines Baums.
    ///
    /// - Parameters:
    ///   - tree: Baum.
    ///   - draft: Knoten, dessen Text gerade getippt wird, mit dem getippten Text; `nil` ohne Eingabe.
    ///   - imageSizes: Größe, in der das Bild gezeigt wird, je Knoten mit Bild.
    /// - Returns: Größe je Knoten.
    static func sizes(of tree: MindTree, draft: (id: UUID, text: String)? = nil, imageSizes: [UUID: CGSize] = [:]) -> [UUID: CGSize] {
        var result: [UUID: CGSize] = [:]
        for node in tree.nodes.values {
            let text = draft?.id == node.id ? (draft?.text ?? "") : node.text
            result[node.id] = size(
                text: text, depth: tree.depth(of: node.id), inkSize: node.inkSize?.cgSize, imageSize: imageSizes[node.id],
                isEditing: draft?.id == node.id
            )
        }
        return result
    }

    /// Mitte des Zählers an einem eingeklappten Knoten.
    ///
    /// - Parameters:
    ///   - frame: Rahmen des Knotens.
    ///   - side: Seite, nach der der Ast wächst.
    /// - Returns: Ort neben dem Knoten, auf der Seite seiner verborgenen Unterpunkte.
    static func badgeCenter(beside frame: CGRect, side: MindSide) -> CGPoint {
        let distance = frame.width / 2 + badgeGap + badgeRadius
        return CGPoint(x: frame.midX + CGFloat(side.sign) * distance, y: frame.midY)
    }

    // MARK: - Zeichnen

    /// Bild der Handschrift eines Knotens.
    ///
    /// - Parameter drawing: Zeichnung.
    /// - Returns: Bild der Zeichnung in ihren Grenzen auf durchsichtigem Grund; `nil` ohne Striche.
    static func inkImage(of drawing: PKDrawing) -> UIImage? {
        guard !drawing.strokes.isEmpty, drawing.bounds.width > 0, drawing.bounds.height > 0 else {
            return nil
        }
        var image: UIImage?
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = drawing.image(from: drawing.bounds, scale: inkScale)
        }
        return image
    }

    /// Zeichnet einen Knoten in den aktuellen Grafikkontext.
    ///
    /// - Parameters:
    ///   - text: Text des Knotens.
    ///   - depth: Ebene des Knotens (0 = Thema).
    ///   - colorHex: Farbe des Knotens.
    ///   - inkImage: Bild der Handschrift oder `nil`.
    ///   - inkSize: Größe, in der die Handschrift gezeigt wird, oder `nil`.
    ///   - frame: Rahmen des Knotens.
    ///   - showsText: `false` lässt den Text weg – solange er getippt wird, zeigt ihn das Eingabefeld.
    ///   - image: Bild des Knotens oder `nil`.
    ///   - imageSize: Größe, in der das Bild gezeigt wird, oder `nil`.
    static func drawNode(
        text: String, depth: Int, colorHex: String, inkImage: UIImage?, inkSize: CGSize?, frame: CGRect, showsText: Bool = true,
        image: UIImage? = nil, imageSize: CGSize? = nil
    ) {
        let color = color(hex: colorHex)
        let lineWidth: CGFloat = depth == 1 ? 2 : 1.5
        let path = UIBezierPath(
            roundedRect: frame.insetBy(dx: lineWidth / 2, dy: lineWidth / 2), cornerRadius: cornerRadius(depth: depth)
        )
        switch depth {
        case 0:
            color.setFill()
            path.fill()
        case 1:
            UIColor.white.setFill()
            path.fill()
            color.withAlphaComponent(0.16).setFill()
            path.fill()
        default:
            UIColor.white.setFill()
            path.fill()
        }
        if depth > 0 {
            color.setStroke()
            path.lineWidth = lineWidth
            path.stroke()
        }

        // Beim Tippen zeigt das Eingabefeld den Text; sein Platz bleibt frei, damit Bild und Handschrift nicht springen.
        let placed = placedText(text, hasOther: inkSize != nil || imageSize != nil, isEditing: !showsText)
        let shown = showsText ? placed : nil
        let needed = placed.map { textSize($0.text, depth: depth) } ?? .zero
        let inkHeight = inkSize?.height ?? 0
        let gap = inkSize != nil && placed != nil ? inkTextGap : 0
        let below = inkHeight + gap + needed.height
        let imageHeight = imageSize.map { $0.height + (below > 0 ? imageGap : 0) } ?? 0
        var top = frame.midY - (imageHeight + below) / 2
        if let imageSize {
            let spot = CGRect(x: frame.midX - imageSize.width / 2, y: top, width: imageSize.width, height: imageSize.height)
            if let context = UIGraphicsGetCurrentContext() {
                context.saveGState()
                UIBezierPath(roundedRect: spot, cornerRadius: imageCornerRadius).addClip()
                image?.draw(in: spot)
                context.restoreGState()
            }
            top += imageHeight
        }
        if let inkSize {
            inkImage?.draw(in: CGRect(x: frame.midX - inkSize.width / 2, y: top, width: inkSize.width, height: inkSize.height))
            top += inkSize.height + gap
        }
        if let shown {
            let base = depth == 0 ? textColor(on: colorHex) : textColor
            let ink = shown.isPlaceholder ? base.withAlphaComponent(0.45) : base
            (shown.text as NSString).draw(
                with: CGRect(x: frame.midX - maximumTextWidth / 2, y: top, width: maximumTextWidth, height: needed.height),
                options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attributes(depth: depth, color: ink), context: nil
            )
        }
    }

    /// Weg einer Verbindung.
    ///
    /// - Parameter connector: Verbindung zwischen Eltern- und Kindknoten.
    /// - Returns: geschwungene Linie vom Rand des Elternknotens zum Rand des Kindknotens.
    static func path(of connector: MindConnector) -> UIBezierPath {
        let path = UIBezierPath()
        path.move(to: connector.start)
        path.addCurve(to: connector.end, controlPoint1: connector.control1, controlPoint2: connector.control2)
        return path
    }

    /// Strichstärke einer Verbindung.
    ///
    /// - Parameter depth: Ebene des Kindknotens.
    /// - Returns: Verbindungen zu den Hauptästen sind kräftiger.
    static func connectorWidth(depth: Int) -> CGFloat {
        depth <= 1 ? 3 : 2
    }

    /// Zeichnet eine Verbindung in den aktuellen Grafikkontext.
    ///
    /// - Parameters:
    ///   - connector: Verbindung.
    ///   - colorHex: Farbe des Asts.
    ///   - depth: Ebene des Kindknotens.
    static func drawConnector(_ connector: MindConnector, colorHex: String, depth: Int) {
        let path = path(of: connector)
        path.lineWidth = connectorWidth(depth: depth)
        path.lineCapStyle = .round
        color(hex: colorHex).setStroke()
        path.stroke()
    }

    /// Zeichnet den Zähler der verborgenen Unterpunkte in den aktuellen Grafikkontext.
    ///
    /// - Parameters:
    ///   - count: Zahl der verborgenen Knoten.
    ///   - center: Mitte des Zählers.
    ///   - colorHex: Farbe des Asts.
    static func drawBadge(count: Int, center: CGPoint, colorHex: String) {
        let color = color(hex: colorHex)
        let circle = CGRect(x: center.x - badgeRadius, y: center.y - badgeRadius, width: 2 * badgeRadius, height: 2 * badgeRadius)
        let path = UIBezierPath(ovalIn: circle.insetBy(dx: 0.75, dy: 0.75))
        UIColor.white.setFill()
        path.fill()
        color.setStroke()
        path.lineWidth = 1.5
        path.stroke()
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let text = count > 99 ? "99+" : "\(count)"
        let font = UIFont.systemFont(ofSize: count > 99 ? 9 : 11.5, weight: .semibold)
        let height = font.lineHeight
        (text as NSString).draw(
            in: CGRect(x: circle.minX, y: center.y - height / 2, width: circle.width, height: height),
            withAttributes: [.font: font, .foregroundColor: textColor, .paragraphStyle: paragraph]
        )
    }

    /// Zeichnet die ganze Mindmap in den aktuellen Grafikkontext – für Vorschaubild und PDF.
    ///
    /// - Parameter input: Baum, Anordnung und Handschrift.
    static func draw(_ input: MindRenderInput) {
        let tree = input.tree
        for connector in input.layout.connectors(tree: tree) {
            drawConnector(connector, colorHex: colorHex(of: connector.childID, in: tree), depth: tree.depth(of: connector.childID))
        }
        for id in input.layout.order {
            guard let node = tree.node(id), let frame = input.layout.frames[id] else {
                continue
            }
            let image = input.images[id]
            drawNode(
                text: node.text, depth: tree.depth(of: id), colorHex: colorHex(of: id, in: tree),
                inkImage: input.inkImages[id], inkSize: node.inkSize?.cgSize, frame: frame,
                image: image, imageSize: image.map { displaySize(of: $0) }
            )
            let hidden = tree.hiddenCount(of: id)
            if hidden > 0 {
                drawBadge(
                    count: hidden, center: badgeCenter(beside: frame, side: input.layout.sides[id] ?? .right),
                    colorHex: colorHex(of: id, in: tree)
                )
            }
        }
    }

    /// Bereich, den die Mindmap belegt: alle sichtbaren Knoten samt Zählern.
    ///
    /// - Parameters:
    ///   - layout: Anordnung.
    ///   - tree: Baum.
    /// - Returns: Bereich in Flächenkoordinaten; `nil`, wenn kein Knoten angeordnet ist.
    static func bounds(of layout: MindLayout, tree: MindTree) -> CGRect? {
        guard var result = layout.bounds else {
            return nil
        }
        for id in layout.order where tree.hiddenCount(of: id) > 0 {
            if let frame = layout.frames[id] {
                let center = badgeCenter(beside: frame, side: layout.sides[id] ?? .right)
                result = result.union(CGRect(x: center.x - badgeRadius, y: center.y - badgeRadius, width: 2 * badgeRadius, height: 2 * badgeRadius))
            }
        }
        return result
    }
}
