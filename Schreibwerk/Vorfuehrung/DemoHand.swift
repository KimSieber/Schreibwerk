//
//  DemoHand.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 21.12.2026 (SW-10)
//
//  Zweck: Schreibt und zeichnet die Handschrift der Vorführinhalte –
//  echte Striche von PencilKit aus einer einstrichigen Schreibschrift, mit
//  leichtem Zittern, wechselndem Druck und kleinen Unterschieden von
//  Buchstabe zu Buchstabe. Dieselbe Eingabe ergibt immer dasselbe Bild.
//  Nur in Debug-Bauten enthalten.
//
//  Abgrenzung: Schriftdaten → DemoFont; was geschrieben wird →
//  DemoContent.
//
//  Abhängigkeiten: PencilKit, SchreibwerkKern, DemoFont, InkMapping,
//  SketchResources.
//

#if DEBUG
import PencilKit
import SchreibwerkKern

/// Schreibt Text und zeichnet Vorlagen als Striche eines Stifts.
nonisolated struct DemoHand {
    /// Ein Zeichen der Schrift: Punkte relativ zu linkem Rand und Grundlinie.
    struct Glyph {
        /// Breite einschließlich der Abstände.
        let width: CGFloat
        /// Striche des Zeichens.
        let strokes: [[CGPoint]]
    }

    /// Folge von Zufallszahlen, die bei gleichem Beginn immer gleich abläuft.
    struct Dice {
        /// Zustand der Folge.
        var state: UInt64

        /// Nächste Zahl der Folge.
        ///
        /// - Parameter range: größter Betrag.
        /// - Returns: Zahl zwischen `-range` und `range`.
        mutating func next(_ range: CGFloat) -> CGFloat {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return (CGFloat((state >> 33) & 0xFFFF) / 0xFFFF * 2 - 1) * range
        }
    }

    /// Höhe der Großbuchstaben in Einheiten der Schrift.
    static let capHeight: CGFloat = 21
    /// Größter Abstand zweier Punkte eines Strichs.
    static let step = 1.4
    /// Neigung, mit der die aufrechten Ziffern zur Schreibschrift passen.
    static let digitSlant: CGFloat = 0.22

    /// Alle Zeichen, die sich schreiben lassen.
    static let glyphs = makeGlyphs()

    /// Geschriebene Striche in der Reihenfolge des Schreibens.
    private(set) var strokes: [PKStroke] = []
    /// Verschiebung aller folgenden Striche.
    var offset = CGPoint.zero
    /// Unterschiede zwischen den Strichen.
    private var dice: Dice
    /// Zeitpunkt des ersten Strichs; jeder weitere liegt eine Sekunde später.
    private let start: Date

    /// Beginnt ein leeres Blatt.
    ///
    /// - Parameters:
    ///   - seed: Beginn der Zufallsfolge; verschiedene Blätter bekommen verschiedene Werte.
    ///   - start: Zeitpunkt des ersten Strichs.
    init(seed: UInt64, start: Date) {
        dice = Dice(state: seed &* 0x9E37_79B9_7F4A_7C15 | 1)
        self.start = start
    }

    /// Das Geschriebene als Zeichnung.
    var drawing: PKDrawing {
        PKDrawing(strokes: strokes)
    }

    // MARK: - Schrift

    /// Liest die Schriftdaten und ergänzt Umlaute, „ß“ und „×“.
    ///
    /// - Returns: Zeichen nach Buchstabe.
    private static func makeGlyphs() -> [Character: Glyph] {
        var result: [Character: Glyph] = [:]
        let lines = DemoFont.data.split(separator: "\n", omittingEmptySubsequences: false)
        for (index, line) in lines.enumerated() {
            guard let scalar = Unicode.Scalar(DemoFont.firstCode + index) else {
                continue
            }
            result[Character(scalar)] = glyph(from: Array(line.utf8), isDigit: ("0"..."9").contains(Character(scalar)))
        }
        for (letter, base, dots) in [("ä", "a", 0.0), ("ö", "o", -1.0), ("ü", "u", 1.0), ("Ä", "A", 3.0), ("Ö", "O", 2.0), ("Ü", "U", 3.0)] {
            guard let plain = result[Character(base)] else {
                continue
            }
            let top: CGFloat = base == base.uppercased() ? -25.5 : -19
            let middle = plain.width / 2 + CGFloat(dots)
            let marks = [-2.6, 2.9].map { [CGPoint(x: middle + $0 + 0.5, y: top), CGPoint(x: middle + $0, y: top + 2.2)] }
            result[Character(letter)] = Glyph(width: plain.width, strokes: plain.strokes + marks)
        }
        result["ß"] = Glyph(width: 15, strokes: [[
            CGPoint(x: 0, y: -3), CGPoint(x: 3.5, y: -8), CGPoint(x: 6.5, y: -15), CGPoint(x: 9.5, y: -20), CGPoint(x: 12.5, y: -20.5),
            CGPoint(x: 13.5, y: -17.5), CGPoint(x: 11.5, y: -13.5), CGPoint(x: 8.8, y: -11.8), CGPoint(x: 11.8, y: -9.5), CGPoint(x: 12.6, y: -5),
            CGPoint(x: 10.5, y: -1), CGPoint(x: 7.5, y: -0.4),
        ], [CGPoint(x: 6.5, y: -15), CGPoint(x: 4.6, y: -7), CGPoint(x: 2.6, y: 0.5), CGPoint(x: 0.8, y: 7)]])
        result["×"] = Glyph(width: 16, strokes: [
            [CGPoint(x: 3, y: -11), CGPoint(x: 12, y: -2)], [CGPoint(x: 12.5, y: -11.5), CGPoint(x: 2.5, y: -1.5)],
        ])
        return result
    }

    /// Liest eine Zeile der Schriftdaten.
    ///
    /// - Parameters:
    ///   - codes: Zeichencodes der Zeile.
    ///   - isDigit: `true` für Ziffern; sie werden geneigt.
    /// - Returns: Zeichen.
    private static func glyph(from codes: [UInt8], isDigit: Bool) -> Glyph {
        let origin = CGFloat(UInt8(ascii: "R"))
        let pairs = stride(from: 0, to: codes.count - 1, by: 2).map { (codes[$0], codes[$0 + 1]) }
        let left = CGFloat(pairs[0].0) - origin
        var strokes: [[CGPoint]] = [[]]
        for (x, y) in pairs.dropFirst() {
            if x == UInt8(ascii: " ") {
                strokes.append([])
            } else {
                let height = CGFloat(y) - origin - 9
                let shift = isDigit ? -height * digitSlant - 2 : 0
                strokes[strokes.count - 1].append(CGPoint(x: CGFloat(x) - origin - left + shift, y: height))
            }
        }
        return Glyph(width: CGFloat(pairs[0].1) - origin - left, strokes: strokes.filter { !$0.isEmpty })
    }

    /// Breite eines Textes.
    ///
    /// - Parameters:
    ///   - text: Text.
    ///   - height: Höhe der Großbuchstaben.
    /// - Returns: Breite in Punkt.
    static func width(of text: String, height: CGFloat) -> CGFloat {
        text.reduce(0) { $0 + advance(of: $1) } * height / capHeight
    }

    /// Vorschub eines Zeichens in Einheiten der Schrift; Leerzeichen sind schmaler als in der Vorlage.
    ///
    /// - Parameter character: Zeichen.
    /// - Returns: Vorschub; `0` für ein unbekanntes Zeichen.
    private static func advance(of character: Character) -> CGFloat {
        character == " " ? 11 : glyphs[character]?.width ?? 0
    }

    // MARK: - Schreiben und Zeichnen

    /// Schreibt eine Zeile.
    ///
    /// - Parameters:
    ///   - text: Text.
    ///   - origin: Anfang der Grundlinie.
    ///   - height: Höhe der Großbuchstaben.
    ///   - pen: Stift.
    mutating func write(_ text: String, at origin: CGPoint, height: CGFloat, pen: PenPreset) {
        let scale = height / Self.capHeight
        var x = origin.x
        // Eine Zeile steigt oder fällt ein wenig, die Buchstaben tanzen leicht um sie herum.
        let slope = dice.next(0.006)
        for character in text {
            let lift = dice.next(0.35) * scale, size = scale * (1 + dice.next(0.035)), lean = dice.next(0.03)
            for points in Self.glyphs[character]?.strokes ?? [] {
                let placed = points.map { point in
                    CGPoint(x: x + (point.x - point.y * lean) * size, y: origin.y + point.y * size + lift + (x - origin.x) * slope)
                }
                add(SketchGeometry.smooth(placed, step: Self.step), pen: pen, wobble: 0.16 * scale)
            }
            x += Self.advance(of: character) * scale
        }
    }

    /// Zeichnet eine Vorlage aus „Zeichnen lernen“.
    ///
    /// - Parameters:
    ///   - id: Kennung der Vorlage.
    ///   - rect: Rahmen des Zeichenfelds.
    ///   - pen: Stift.
    mutating func symbol(_ id: String, in rect: CGRect, pen: PenPreset) {
        guard let template = SketchResources.catalog.template(id) else {
            return
        }
        for points in SketchGeometry.strokes(of: template, in: rect, spacing: CGFloat(Self.step)) where points.count > 1 {
            add(points, pen: pen, wobble: 0.12)
        }
    }

    /// Zeichnet einen geraden Linienzug, so wie ihn die Formenerkennung hinterlässt.
    ///
    /// - Parameters:
    ///   - points: Ecken.
    ///   - pen: Stift.
    mutating func line(_ points: [CGPoint], pen: PenPreset) {
        add(SketchGeometry.densified(points, step: Self.step), pen: pen, wobble: 0, isEven: true)
    }

    /// Zeichnet ein Rechteck, so wie es die Formenerkennung hinterlässt.
    ///
    /// - Parameters:
    ///   - rect: Rechteck.
    ///   - pen: Stift.
    mutating func rectangle(_ rect: CGRect, pen: PenPreset) {
        line([
            rect.origin, CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.maxY), rect.origin,
        ], pen: pen)
    }

    /// Größe der Strichpunkte eines Stifts.
    ///
    /// PencilKit zeichnet Punkte bis 2 Punkt Größe gar nicht und darüber rasch breiter: 2,6 ergibt gut 1 Punkt, 3 etwa 2 Punkt.
    /// Der Textmarker folgt dieser Regel nicht; seine Größe ist etwa die halbe Breite.
    ///
    /// - Parameter pen: Stift.
    /// - Returns: Größe in Punkt.
    static func pointSize(for pen: PenPreset) -> CGFloat {
        pen.kind == .highlighter ? 20 * CGFloat(pen.width) : 2.2 + 4 * CGFloat(pen.width)
    }

    /// Setzt einen Strich.
    ///
    /// - Parameters:
    ///   - points: dichte Punktfolge.
    ///   - pen: Stift.
    ///   - wobble: Zittern in Punkt.
    ///   - isEven: `true` für gleichmäßigen Druck (Formen).
    private mutating func add(_ points: [CGPoint], pen: PenPreset, wobble: CGFloat, isEven: Bool = false) {
        let ink = PKInk(InkMapping.inkType(for: pen.kind), color: InkMapping.color(hex: pen.colorHex))
        let size = Self.pointSize(for: pen)
        let phase = dice.next(.pi), pace = 0.09 + abs(dice.next(0.05))
        let controlPoints = points.enumerated().map { index, point in
            let swing = sin(CGFloat(index) * pace + phase)
            let pressure = isEven ? 1 : 1 + swing * 0.05
            return PKStrokePoint(
                location: CGPoint(x: offset.x + point.x + swing * wobble, y: offset.y + point.y + cos(CGFloat(index) * pace * 1.3 + phase) * wobble),
                timeOffset: TimeInterval(index) * 0.006, size: CGSize(width: size * pressure, height: size * pressure),
                opacity: pen.kind == .highlighter ? 0.6 : 1, force: pressure, azimuth: .pi / 4, altitude: .pi / 3
            )
        }
        let created = start.addingTimeInterval(TimeInterval(strokes.count))
        strokes.append(PKStroke(ink: ink, path: PKStrokePath(controlPoints: controlPoints, creationDate: created)))
    }
}
#endif
