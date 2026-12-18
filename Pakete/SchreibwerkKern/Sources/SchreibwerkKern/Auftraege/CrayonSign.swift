//
//  CrayonSign.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//
//  Zweck: Gestalt der Auftragszeichen in gemalter Form (SW-36) – Kreis,
//  Quadrat, „A“ und Haken wie mit einem dicken Buntstift von Hand
//  gezogen: leicht unregelmäßige Linien, die aus mehreren dünnen Fasern
//  unterschiedlicher Deckkraft bestehen (sichtbare Strichstruktur).
//
//  - Die Gestalt ist aus der Kennung des Auftrags abgeleitet: Dasselbe
//    Zeichen sieht bei jedem Zeichnen, auf jedem Gerät und in jeder Größe
//    gleich aus. Dafür sorgt ein eigener Zahlengenerator (`CrayonRandom`);
//    der Zufall des Systems wechselt je Programmstart und taugt nicht.
//  - Gerechnet wird in einem Einheitsquadrat und danach in den Rahmen
//    gelegt; so ist die Miniatur das verkleinerte Blatt.
//
//  Abgrenzung: Farben und das Zeichnen selbst → App (`AssignmentPainter`).
//  Wo die Zeichen stehen → `AssignmentLayout`.
//
//  Abhängigkeiten: Foundation, CoreGraphics.
//

import CoreGraphics
import Foundation

/// Zahlengenerator mit festem Verlauf je Startwert (SplitMix64).
public struct CrayonRandom: Sendable {
    /// Zustand des Generators.
    private var state: UInt64

    /// Erstellt den Generator aus einer Kennung.
    ///
    /// - Parameter id: Kennung; gleiche Kennung, gleicher Verlauf.
    public init(id: UUID) {
        let bytes = id.uuid
        let all = [
            bytes.0, bytes.1, bytes.2, bytes.3, bytes.4, bytes.5, bytes.6, bytes.7,
            bytes.8, bytes.9, bytes.10, bytes.11, bytes.12, bytes.13, bytes.14, bytes.15
        ]
        var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
        for byte in all {
            seed = (seed ^ UInt64(byte)) &* 0x0000_0100_0000_01B3
        }
        state = seed
    }

    /// Nächste Zahl.
    ///
    /// - Returns: gleichverteilte Zahl von 0 bis unter 1.
    public mutating func next() -> Double {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        mixed ^= mixed >> 31
        return Double(mixed >> 11) / Double(1 << 53)
    }

    /// Nächste Zahl um null.
    ///
    /// - Parameter spread: größte Abweichung.
    /// - Returns: gleichverteilte Zahl von `-spread` bis `spread`.
    public mutating func around(_ spread: Double) -> Double {
        (next() * 2 - 1) * spread
    }
}

/// Eine Faser eines gemalten Strichs.
public struct CrayonFibre: Equatable, Sendable {
    /// Teil des Zeichens, zu dem eine Faser gehört.
    public enum Part: String, Sendable {
        /// Kreis oder Quadrat.
        case outline
        /// Der Buchstabe „A“.
        case letter
        /// Der Haken eines erledigten Auftrags.
        case check
    }

    /// Teil des Zeichens.
    public let part: Part
    /// Punkte des Linienzugs.
    public let points: [CGPoint]
    /// Linienstärke.
    public let width: CGFloat
    /// Deckkraft von 0 bis 1.
    public let opacity: Double

    /// Erstellt eine Faser.
    ///
    /// - Parameters:
    ///   - part: Teil des Zeichens.
    ///   - points: Punkte des Linienzugs.
    ///   - width: Linienstärke.
    ///   - opacity: Deckkraft.
    public init(part: Part, points: [CGPoint], width: CGFloat, opacity: Double) {
        self.part = part
        self.points = points
        self.width = width
        self.opacity = opacity
    }
}

/// Gestalt eines Auftragszeichens in gemalter Form.
public enum CrayonSign {
    /// Fasern je Strich.
    public static let fibreCount = 5
    /// Strichstärke des Umrisses als Anteil der Zeichengröße.
    public static let outlineWidth = 0.11
    /// Strichstärke des Buchstabens als Anteil der Zeichengröße.
    public static let letterWidth = 0.12
    /// Strichstärke des Hakens als Anteil der Zeichengröße.
    public static let checkWidth = 0.17
    /// Größte Abweichung eines Punkts vom gedachten Verlauf als Anteil der Zeichengröße.
    public static let wobble = 0.022
    /// Platz um das Zeichen, den der Haken überragen darf, als Anteil der Zeichengröße.
    public static let overflow = 0.18

    /// Fasern eines Zeichens.
    ///
    /// Verarbeitung: Umriss, Buchstabe und – bei erledigten Aufträgen – der
    /// Haken entstehen als Mittellinien im Einheitsquadrat, mit kleinen
    /// Abweichungen aus der Kennung. Jede Mittellinie wird zu mehreren
    /// Fasern nebeneinander; zusammen füllen sie die Strichstärke.
    ///
    /// - Parameters:
    ///   - kind: eigener Auftrag (Kreis) oder Delegation (Quadrat).
    ///   - isDone: `true` ergänzt den Haken.
    ///   - rect: Rahmen des Zeichens.
    ///   - id: Kennung des Auftrags; sie legt die Gestalt fest.
    /// - Returns: Fasern in der Reihenfolge, in der sie gezeichnet werden.
    public static func fibres(kind: AssignmentKind, isDone: Bool, in rect: CGRect, id: UUID) -> [CrayonFibre] {
        var random = CrayonRandom(id: id)
        var result: [CrayonFibre] = []
        let outline = kind == .own ? circle(&random) : square(&random)
        result += fibres(of: outline, part: .outline, width: outlineWidth, random: &random)
        for line in letter(&random) {
            result += fibres(of: line, part: .letter, width: letterWidth, random: &random)
        }
        // Der Haken zieht seine Zahlen immer, auch wenn er nicht gezeichnet wird: Sonst änderte „Erledigt“ nichts an Umriss und Buchstabe,
        // aber jede spätere Erweiterung hinge an der Reihenfolge.
        let checkLine = check(&random)
        let checkFibres = fibres(of: checkLine, part: .check, width: checkWidth, random: &random)
        if isDone {
            result += checkFibres
        }
        return result.map { fibre in
            CrayonFibre(
                part: fibre.part,
                points: fibre.points.map { CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height) },
                width: fibre.width * min(rect.width, rect.height),
                opacity: fibre.opacity
            )
        }
    }

    /// Mittellinie eines von Hand gezogenen Kreises im Einheitsquadrat.
    ///
    /// - Parameter random: Zahlengenerator.
    /// - Returns: Linienzug; Anfang und Ende überlappen ein Stück, wie beim Zeichnen von Hand.
    static func circle(_ random: inout CrayonRandom) -> [CGPoint] {
        let radius = 0.5 - outlineWidth / 2 - wobble
        let start = random.next() * 2 * Double.pi
        let overlap = 0.25 + random.next() * 0.35
        let drift = random.around(0.035)
        let squeeze = 1 + random.around(0.05)
        let steps = 40
        return (0...steps).map { step in
            let part = Double(step) / Double(steps)
            let angle = start + part * (2 * Double.pi + overlap)
            // Der Radius wandert über den Umlauf: Das Ende trifft den Anfang nicht genau.
            let length = radius * (1 + drift * (part - 0.5) * 2) + random.around(wobble / 2)
            let x = 0.5 + cos(angle) * length * squeeze
            let y = 0.5 + sin(angle) * length / squeeze
            return clampedToUnit(CGPoint(x: x, y: y), inset: outlineWidth / 2)
        }
    }

    /// Mittellinie eines von Hand gezogenen Quadrats im Einheitsquadrat.
    ///
    /// - Parameter random: Zahlengenerator.
    /// - Returns: Linienzug über vier leicht gebogene Seiten; die letzte Seite überragt den Anfang ein wenig.
    static func square(_ random: inout CrayonRandom) -> [CGPoint] {
        let inset = outlineWidth / 2 + wobble
        var corners = [
            CGPoint(x: inset, y: inset), CGPoint(x: 1 - inset, y: inset), CGPoint(x: 1 - inset, y: 1 - inset), CGPoint(x: inset, y: 1 - inset)
        ]
        corners = corners.map { CGPoint(x: $0.x + random.around(wobble), y: $0.y + random.around(wobble)) }
        var points: [CGPoint] = []
        let steps = 8
        for side in 0..<4 {
            let from = corners[side]
            let to = corners[(side + 1) % 4]
            let bow = random.around(wobble * 1.5)
            // Die letzte Seite läuft etwas über den Anfang hinaus.
            let reach = side == 3 ? 1 + 0.04 + random.next() * 0.05 : 1
            for step in 0...steps where step > 0 || side == 0 {
                let part = Double(step) / Double(steps) * reach
                let across = sin(min(part, 1) * Double.pi) * bow
                let x = from.x + (to.x - from.x) * part + (side % 2 == 0 ? 0 : across) + random.around(wobble / 3)
                let y = from.y + (to.y - from.y) * part + (side % 2 == 0 ? across : 0) + random.around(wobble / 3)
                points.append(clampedToUnit(CGPoint(x: x, y: y), inset: outlineWidth / 2))
            }
        }
        return points
    }

    /// Mittellinien des Buchstabens „A“ im Einheitsquadrat.
    ///
    /// - Parameter random: Zahlengenerator.
    /// - Returns: drei Linienzüge – linker Schenkel, rechter Schenkel, Querstrich.
    static func letter(_ random: inout CrayonRandom) -> [[CGPoint]] {
        let top = CGPoint(x: 0.5 + random.around(0.02), y: 0.24 + random.around(0.015))
        let left = CGPoint(x: 0.31 + random.around(0.02), y: 0.76 + random.around(0.015))
        let right = CGPoint(x: 0.69 + random.around(0.02), y: 0.76 + random.around(0.015))
        let barY = 0.59 + random.around(0.02)
        let barLeft = CGPoint(x: 0.355 + random.around(0.015), y: barY + random.around(0.012))
        let barRight = CGPoint(x: 0.645 + random.around(0.015), y: barY + random.around(0.012))
        return [
            line(from: left, to: top, steps: 5, random: &random),
            line(from: top, to: right, steps: 5, random: &random),
            line(from: barLeft, to: barRight, steps: 3, random: &random)
        ]
    }

    /// Mittellinie des Hakens im Einheitsquadrat; er überragt das Zeichen oben rechts.
    ///
    /// - Parameter random: Zahlengenerator.
    /// - Returns: Linienzug aus kurzem Abstrich und langem Aufstrich.
    static func check(_ random: inout CrayonRandom) -> [CGPoint] {
        let start = CGPoint(x: 0.14 + random.around(0.02), y: 0.56 + random.around(0.02))
        let turn = CGPoint(x: 0.42 + random.around(0.02), y: 0.86 + random.around(0.015))
        let end = CGPoint(x: 1 + overflow * 0.6 + random.around(0.02), y: -overflow * 0.3 + random.around(0.02))
        let down = line(from: start, to: turn, steps: 3, random: &random)
        let up = line(from: turn, to: end, steps: 6, random: &random)
        return down + up.dropFirst()
    }

    /// Leicht unruhige Linie zwischen zwei Punkten.
    ///
    /// - Parameters:
    ///   - from: Anfang.
    ///   - to: Ende.
    ///   - steps: Abschnitte.
    ///   - random: Zahlengenerator.
    /// - Returns: Linienzug mit `steps + 1` Punkten; Anfang und Ende bleiben, wo sie sind.
    static func line(from: CGPoint, to: CGPoint, steps: Int, random: inout CrayonRandom) -> [CGPoint] {
        let bow = random.around(wobble)
        let length = max(hypot(to.x - from.x, to.y - from.y), 0.0001)
        let normal = CGPoint(x: -(to.y - from.y) / length, y: (to.x - from.x) / length)
        return (0...steps).map { step in
            // Anfang und Ende genau, nicht gerechnet: Linien, die sich treffen sollen, treffen sich.
            guard step > 0 else {
                return from
            }
            guard step < steps else {
                return to
            }
            let part = Double(step) / Double(steps)
            let off = sin(part * Double.pi) * bow + random.around(wobble / 3)
            return CGPoint(x: from.x + (to.x - from.x) * part + normal.x * off, y: from.y + (to.y - from.y) * part + normal.y * off)
        }
    }

    /// Zerlegt eine Mittellinie in Fasern nebeneinander.
    ///
    /// - Parameters:
    ///   - centre: Mittellinie im Einheitsquadrat.
    ///   - part: Teil des Zeichens.
    ///   - width: Strichstärke als Anteil der Zeichengröße.
    ///   - random: Zahlengenerator.
    /// - Returns: `fibreCount` Fasern; zusammen so breit wie der Strich, jede mit eigener Deckkraft und kleiner Unruhe.
    static func fibres(of centre: [CGPoint], part: CrayonFibre.Part, width: Double, random: inout CrayonRandom) -> [CrayonFibre] {
        guard centre.count > 1 else {
            return []
        }
        let fibreWidth = width / Double(fibreCount) * 1.35
        return (0..<fibreCount).map { index in
            let lane = (Double(index) + 0.5) / Double(fibreCount) - 0.5
            let offset = lane * (width - fibreWidth) + random.around(width * 0.03)
            let opacity = 0.55 + random.next() * 0.4
            let points = centre.indices.map { position -> CGPoint in
                let before = centre[max(position - 1, 0)]
                let after = centre[min(position + 1, centre.count - 1)]
                let length = max(hypot(after.x - before.x, after.y - before.y), 0.0001)
                let normal = CGPoint(x: -(after.y - before.y) / length, y: (after.x - before.x) / length)
                let shift = offset + random.around(width * 0.04)
                return CGPoint(x: centre[position].x + normal.x * shift, y: centre[position].y + normal.y * shift)
            }
            return CrayonFibre(part: part, points: points, width: fibreWidth, opacity: opacity)
        }
    }

    /// Hält einen Punkt im Einheitsquadrat.
    ///
    /// - Parameters:
    ///   - point: Punkt.
    ///   - inset: Abstand vom Rand, der frei bleibt.
    /// - Returns: Punkt, an den Rand gerückt, wenn er darüber hinausläge.
    static func clampedToUnit(_ point: CGPoint, inset: Double) -> CGPoint {
        CGPoint(x: min(max(point.x, inset), 1 - inset), y: min(max(point.y, inset), 1 - inset))
    }
}
