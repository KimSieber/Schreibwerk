//
//  Lens.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 14.12.2026 (v0.1.6)
//  Geändert: 22.12.2026 (v0.5.2: Codable für das Fortsetzen nach dem Start, SW-56)
//
//  Zweck: Rechenwerk der Lupenleiste. Ein Rahmen auf dem Blatt (das
//  „Fenster“) wird im Schreibstreifen am unteren Bildschirmrand
//  vergrößert gezeigt; hier stehen die Umrechnung zwischen Streifen und
//  Blatt, die Größe des Fensters mit festem Seitenverhältnis und ihren
//  Grenzen, das Verschieben, die Ränder, der Zeilenschritt und das
//  fließende Weiterschreiben (Feld, Vorrücken, Zeilenwechsel, Seitenende).
//
//  Abgrenzung: Gezeichnet und bedient wird in der App; der Kern kennt
//  weder Striche noch Ansichten, nur Rechtecke in Seiten- und
//  Streifenkoordinaten.
//
//  Abhängigkeiten: Foundation, CoreGraphics, Paper (PaperStyle, PaperRuling).
//

import CoreGraphics
import Foundation

/// Waagerechte Lineatur, an der sich die Lupe ausrichtet.
public struct LensRuling: Equatable, Sendable {
    /// Höhe der ersten Linie in Seitenkoordinaten.
    public let first: CGFloat
    /// Abstand der Linien in Punkt.
    public let spacing: CGFloat

    /// Legt eine Lineatur an.
    ///
    /// - Parameters:
    ///   - first: Höhe der ersten Linie.
    ///   - spacing: Abstand der Linien; muss größer als 0 sein.
    public init(first: CGFloat, spacing: CGFloat) {
        self.first = first
        self.spacing = spacing
    }

    /// Lineatur eines Papiers.
    ///
    /// - Parameter style: Lineatur der Seite.
    /// - Returns: Schreiblinien bzw. Zeilen des Rasters; `nil` bei blankem Papier.
    public static func of(_ style: PaperStyle) -> LensRuling? {
        switch style {
        case .blank:
            return nil
        case .lined:
            return LensRuling(first: PaperRuling.topMargin, spacing: PaperRuling.lineSpacing)
        case .squared, .dotted:
            return LensRuling(first: PaperRuling.gridSpacing, spacing: PaperRuling.gridSpacing)
        }
    }

    /// Nächste Linienhöhe an oder unter einer Höhe.
    ///
    /// Das Raster der Linien wird dafür nach oben bis zur Blattkante fortgesetzt,
    /// damit auch die Zeile über der ersten Linie erreichbar ist.
    ///
    /// - Parameter y: Höhe in Seitenkoordinaten.
    /// - Returns: kleinste Linienhöhe, die nicht über `y` liegt.
    public func aligned(atOrBelow y: CGFloat) -> CGFloat {
        first + ((y - first) / spacing - 0.001).rounded(.up) * spacing
    }

    /// Nächste Linienhöhe an oder über einer Höhe.
    ///
    /// - Parameter y: Höhe in Seitenkoordinaten.
    /// - Returns: größte Linienhöhe, die nicht unter `y` liegt.
    public func aligned(atOrAbove y: CGFloat) -> CGFloat {
        first + ((y - first) / spacing + 0.001).rounded(.down) * spacing
    }
}

/// Art, wie das Fenster der Lupe beim Weiterschreiben versetzt wird.
public enum LensContinuationKind: Equatable, Sendable {
    /// In derselben Zeile nach rechts.
    case advance
    /// An den Anfang der nächsten Zeile.
    case newLine
}

/// Nächstes Fenster der Lupe beim fließenden Weiterschreiben.
public struct LensContinuation: Equatable, Sendable {
    /// Vorrücken oder Zeilenwechsel.
    public let kind: LensContinuationKind
    /// Nächstes Fenster in Seitenkoordinaten.
    public let window: CGRect
}

/// Lage der Lupe auf einer Seite, wie sie für die Dauer der Sitzung gemerkt wird.
public struct LensPlacement: Codable, Equatable, Sendable {
    /// Linke obere Ecke des Fensters in Seitenkoordinaten.
    public var origin: CGPoint
    /// Linker Rand: Hier beginnt die nächste Zeile.
    public var leftMargin: CGFloat
    /// Von Hand gesetzter rechter Rand oder `nil` für die Vorgabe (Blattkante abzüglich `Lens.rightInset`).
    public var rightMargin: CGFloat?

    /// Legt eine Lage an.
    ///
    /// - Parameters:
    ///   - origin: linke obere Ecke des Fensters.
    ///   - leftMargin: linker Rand.
    ///   - rightMargin: gesetzter rechter Rand oder `nil`.
    public init(origin: CGPoint, leftMargin: CGFloat, rightMargin: CGFloat? = nil) {
        self.origin = origin
        self.leftMargin = leftMargin
        self.rightMargin = rightMargin
    }
}

/// Zustand der Lupenleiste für eine Seite.
///
/// Bezeichnungen: *Fenster* ist der Bereich des Blatts, den der Rahmen
/// umschließt, *b* seine Breite. Die *Schreibfläche* ist der Teil des
/// Streifens, in dem geschrieben wird.
public struct Lens: Equatable, Sendable {
    /// Kleinste Vergrößerung.
    public static let minimumMagnification: CGFloat = 1.5
    /// Größte Vergrößerung.
    public static let maximumMagnification: CGFloat = 5
    /// Vergrößerung, solange noch keine Größe gewählt wurde.
    public static let defaultMagnification: CGFloat = 2.5
    /// Abstand des rechten Rands von der rechten Blattkante in Punkt, solange keiner gesetzt ist.
    public static let rightInset: CGFloat = 24
    /// Abstand von der linken Blattkante, in dem der Rahmen beim ersten Einschalten steht, in Punkt.
    public static let leftInset: CGFloat = 24
    /// Rechengenauigkeit in Punkt.
    static let epsilon: CGFloat = 0.01

    /// Größe der Seite in Punkt.
    public let pageSize: CGSize
    /// Lineatur der Seite oder `nil` bei blankem Papier.
    public let ruling: LensRuling?
    /// Größe der Schreibfläche in Punkt am Bildschirm.
    public private(set) var stripSize: CGSize
    /// Fenster in Seitenkoordinaten.
    public private(set) var window: CGRect
    /// Linker Rand: linke Kante des Rahmens, wie er zuletzt von Hand gesetzt wurde.
    public private(set) var leftMargin: CGFloat
    /// Von Hand gesetzter rechter Rand oder `nil`.
    public private(set) var customRightMargin: CGFloat?
    /// `true`, sobald ein Strich in das rechte Drittel des Fensters gereicht hat und das Feld nicht ausgeblendet wurde.
    public private(set) var isFieldRequested = false

    /// Stellt die Lupe auf eine Seite.
    ///
    /// Verarbeitung: Die Breite wird auf den zulässigen Bereich begrenzt;
    /// die Höhe folgt aus dem Seitenverhältnis der Schreibfläche. Ohne
    /// gemerkte Lage steht das Fenster oben links im sichtbaren Ausschnitt,
    /// an der Lineatur ausgerichtet und mit kleinem Abstand zur linken Blattkante.
    ///
    /// - Parameters:
    ///   - pageSize: Größe der Seite in Punkt.
    ///   - ruling: Lineatur der Seite oder `nil`.
    ///   - stripSize: Größe der Schreibfläche in Punkt.
    ///   - width: zuletzt benutzte Breite des Fensters oder `nil` für die Vorgabe.
    ///   - placement: auf dieser Seite gemerkte Lage oder `nil`.
    ///   - visibleRect: sichtbarer Ausschnitt des Blatts in Seitenkoordinaten.
    public init(pageSize: CGSize, ruling: LensRuling?, stripSize: CGSize, width: CGFloat? = nil, placement: LensPlacement? = nil, visibleRect: CGRect) {
        self.pageSize = pageSize
        self.ruling = ruling
        self.stripSize = stripSize
        window = .zero
        leftMargin = 0
        let limited = Self.limitedWidth(width ?? stripSize.width / Self.defaultMagnification, stripSize: stripSize, pageSize: pageSize)
        let size = CGSize(width: limited, height: Self.height(forWidth: limited, stripSize: stripSize))
        if let placement {
            window = CGRect(origin: clampedOrigin(placement.origin, size: size), size: size)
            leftMargin = min(max(placement.leftMargin, 0), window.minX)
            customRightMargin = placement.rightMargin
        } else {
            window = CGRect(origin: initialOrigin(size: size, visibleRect: visibleRect), size: size)
            leftMargin = window.minX
        }
    }

    // MARK: - Größe

    /// Höhe des Fensters zu einer Breite: dasselbe Seitenverhältnis wie die Schreibfläche.
    ///
    /// - Parameters:
    ///   - width: Breite des Fensters.
    ///   - stripSize: Größe der Schreibfläche.
    /// - Returns: Höhe des Fensters; 0 bei leerer Schreibfläche.
    public static func height(forWidth width: CGFloat, stripSize: CGSize) -> CGFloat {
        guard stripSize.width > 0 else {
            return 0
        }
        return width * stripSize.height / stripSize.width
    }

    /// Zulässige Breiten des Fensters.
    ///
    /// Verarbeitung: Die Vergrößerung (Breite der Schreibfläche ÷ Breite
    /// des Fensters) liegt zwischen `minimumMagnification` und
    /// `maximumMagnification`. Darüber hinaus ist das Fenster höchstens so
    /// groß wie die Seite; ist die Seite schmaler als das kleinste Fenster,
    /// gilt das kleinste Fenster.
    ///
    /// - Parameters:
    ///   - stripSize: Größe der Schreibfläche.
    ///   - pageSize: Größe der Seite.
    /// - Returns: kleinste und größte Breite in Punkt.
    public static func widthLimits(stripSize: CGSize, pageSize: CGSize) -> ClosedRange<CGFloat> {
        let lower = stripSize.width / maximumMagnification
        var upper = stripSize.width / minimumMagnification
        upper = min(upper, pageSize.width)
        if stripSize.height > 0 {
            upper = min(upper, pageSize.height * stripSize.width / stripSize.height)
        }
        return lower...max(lower, upper)
    }

    /// Begrenzt eine Breite auf den zulässigen Bereich.
    ///
    /// - Parameters:
    ///   - width: gewünschte Breite.
    ///   - stripSize: Größe der Schreibfläche.
    ///   - pageSize: Größe der Seite.
    /// - Returns: zulässige Breite.
    static func limitedWidth(_ width: CGFloat, stripSize: CGSize, pageSize: CGSize) -> CGFloat {
        let limits = widthLimits(stripSize: stripSize, pageSize: pageSize)
        return min(max(width, limits.lowerBound), limits.upperBound)
    }

    /// Vergrößerung: Breite der Schreibfläche ÷ Breite des Fensters.
    public var magnification: CGFloat {
        window.width > 0 ? stripSize.width / window.width : 1
    }

    /// Ändert die Größe des Fensters von Hand; die linke obere Ecke bleibt stehen.
    ///
    /// Verarbeitung: Die Breite wird auf den zulässigen Bereich und auf den
    /// Platz bis zur rechten und unteren Blattkante begrenzt; das
    /// Seitenverhältnis bleibt erhalten. Reicht der Platz nicht einmal für
    /// das kleinste Fenster, rückt es so weit nach links oben, wie nötig.
    /// Das Feld zum Weiterschreiben wird ausgeblendet.
    ///
    /// - Parameter width: gewünschte Breite in Punkt.
    public mutating func resize(toWidth width: CGFloat) {
        let limits = Self.widthLimits(stripSize: stripSize, pageSize: pageSize)
        var limited = min(max(width, limits.lowerBound), limits.upperBound)
        limited = min(limited, max(pageSize.width - window.minX, limits.lowerBound))
        if stripSize.height > 0 {
            limited = min(limited, max((pageSize.height - window.minY) * stripSize.width / stripSize.height, limits.lowerBound))
        }
        let size = CGSize(width: limited, height: Self.height(forWidth: limited, stripSize: stripSize))
        let origin = clampedOrigin(window.origin, size: size)
        if origin.x != window.minX {
            leftMargin = origin.x
        }
        window = CGRect(origin: origin, size: size)
        isFieldRequested = false
    }

    /// Übernimmt eine neue Größe der Schreibfläche (Drehen des Geräts, geänderte Fensterbreite).
    ///
    /// Verarbeitung: Das Fenster behält seine Breite, soweit sie zulässig
    /// bleibt; die Höhe folgt dem neuen Seitenverhältnis.
    ///
    /// - Parameter size: neue Größe der Schreibfläche.
    public mutating func setStripSize(_ size: CGSize) {
        guard size != stripSize else {
            return
        }
        stripSize = size
        let limited = Self.limitedWidth(window.width, stripSize: size, pageSize: pageSize)
        let newSize = CGSize(width: limited, height: Self.height(forWidth: limited, stripSize: size))
        window = CGRect(origin: clampedOrigin(window.origin, size: newSize), size: newSize)
        leftMargin = min(leftMargin, window.minX)
    }

    // MARK: - Lage

    /// Hält eine linke obere Ecke so, dass das Fenster auf der Seite liegt.
    ///
    /// - Parameters:
    ///   - origin: gewünschte Ecke.
    ///   - size: Größe des Fensters.
    /// - Returns: Ecke innerhalb der Seite; ist das Fenster größer als die Seite, die Blattkante.
    func clampedOrigin(_ origin: CGPoint, size: CGSize) -> CGPoint {
        CGPoint(
            x: min(max(origin.x, 0), max(pageSize.width - size.width, 0)),
            y: min(max(origin.y, 0), max(pageSize.height - size.height, 0))
        )
    }

    /// Lage des Fensters beim ersten Einschalten auf einer Seite.
    ///
    /// - Parameters:
    ///   - size: Größe des Fensters.
    ///   - visibleRect: sichtbarer Ausschnitt in Seitenkoordinaten.
    /// - Returns: linke obere Ecke: oben links im Ausschnitt, an der Lineatur ausgerichtet.
    func initialOrigin(size: CGSize, visibleRect: CGRect) -> CGPoint {
        let x = max(visibleRect.minX, Self.leftInset)
        var y = max(visibleRect.minY, 0)
        let lowest = max(pageSize.height - size.height, 0)
        if let ruling {
            y = ruling.aligned(atOrBelow: y)
            if y > lowest {
                y = max(ruling.aligned(atOrAbove: lowest), 0)
            }
        }
        return clampedOrigin(CGPoint(x: x, y: y), size: size)
    }

    /// Verschiebt das Fenster von Hand.
    ///
    /// Die linke Kante wird zum linken Rand; das Feld zum Weiterschreiben wird ausgeblendet.
    ///
    /// - Parameter origin: gewünschte linke obere Ecke in Seitenkoordinaten.
    public mutating func move(to origin: CGPoint) {
        window.origin = clampedOrigin(origin, size: window.size)
        leftMargin = window.minX
        isFieldRequested = false
    }

    /// Setzt das Fenster mit seiner Mitte an eine Stelle, am Blattrand begrenzt; Größe und Vergrößerung bleiben (SW-57).
    ///
    /// - Parameter point: Stelle in Seitenkoordinaten.
    public mutating func center(at point: CGPoint) {
        move(to: CGPoint(x: point.x - window.width / 2, y: point.y - window.height / 2))
    }

    /// Lage, wie sie für die Seite gemerkt wird.
    public var placement: LensPlacement {
        LensPlacement(origin: window.origin, leftMargin: leftMargin, rightMargin: customRightMargin)
    }

    // MARK: - Umrechnung

    /// Stelle des Blatts zu einer Stelle der Schreibfläche.
    ///
    /// - Parameter point: Stelle in der Schreibfläche (Punkt am Bildschirm, Ursprung oben links).
    /// - Returns: Stelle in Seitenkoordinaten.
    public func pagePoint(forStrip point: CGPoint) -> CGPoint {
        let scale = magnification
        return CGPoint(x: window.minX + point.x / scale, y: window.minY + point.y / scale)
    }

    /// Stelle der Schreibfläche zu einer Stelle des Blatts.
    ///
    /// - Parameter point: Stelle in Seitenkoordinaten.
    /// - Returns: Stelle in der Schreibfläche.
    public func stripPoint(forPage point: CGPoint) -> CGPoint {
        let scale = magnification
        return CGPoint(x: (point.x - window.minX) * scale, y: (point.y - window.minY) * scale)
    }

    /// Bereich des Blatts zu einem Bereich der Schreibfläche.
    ///
    /// - Parameter rect: Bereich in der Schreibfläche.
    /// - Returns: Bereich in Seitenkoordinaten.
    public func pageRect(forStrip rect: CGRect) -> CGRect {
        let scale = magnification
        return CGRect(origin: pagePoint(forStrip: rect.origin), size: CGSize(width: rect.width / scale, height: rect.height / scale))
    }

    /// Bereich der Schreibfläche zu einem Bereich des Blatts.
    ///
    /// - Parameter rect: Bereich in Seitenkoordinaten.
    /// - Returns: Bereich in der Schreibfläche.
    public func stripRect(forPage rect: CGRect) -> CGRect {
        let scale = magnification
        return CGRect(origin: stripPoint(forPage: rect.origin), size: CGSize(width: rect.width * scale, height: rect.height * scale))
    }

    /// Strichstärke auf dem Blatt zu einer im Streifen sichtbaren Stärke.
    ///
    /// - Parameter width: Stärke in der Schreibfläche.
    /// - Returns: Stärke in Seitenkoordinaten.
    public func pageLength(forStrip width: CGFloat) -> CGFloat {
        width / magnification
    }

    // MARK: - Ränder und Zeilen

    /// Rechter Rand: der gesetzte, sonst die rechte Blattkante abzüglich `rightInset`.
    public var rightMargin: CGFloat {
        customRightMargin ?? pageSize.width - Self.rightInset
    }

    /// Zeilenschritt: die Höhe des Fensters, auf ein ganzes Vielfaches des Linienabstands gerundet (mindestens einer); bei blankem Papier die Höhe.
    public var lineStep: CGFloat {
        guard let ruling else {
            return window.height
        }
        return max((window.height / ruling.spacing).rounded(), 1) * ruling.spacing
    }

    /// Setzt den linken Rand an die linke Kante des Fensters.
    public mutating func setLeftMargin() {
        leftMargin = max(window.minX, 0)
    }

    /// Setzt den rechten Rand an die rechte Kante des Fensters (höchstens die Blattkante).
    public mutating func setRightMargin() {
        customRightMargin = min(window.maxX, pageSize.width)
    }

    /// Fenster am Anfang der nächsten Zeile.
    ///
    /// - Returns: Fenster am linken Rand, einen Zeilenschritt tiefer; `nil`, wenn keine weitere Zeile auf die Seite passt.
    public var nextLineWindow: CGRect? {
        let y = window.minY + lineStep
        guard y + window.height <= pageSize.height + Self.epsilon else {
            return nil
        }
        let x = min(leftMargin, max(pageSize.width - window.width, 0))
        return CGRect(origin: CGPoint(x: x, y: y), size: window.size)
    }

    // MARK: - Fließendes Weiterschreiben

    /// Rechtes Drittel des Fensters in Seitenkoordinaten.
    public var rightThird: CGRect {
        CGRect(x: window.minX + window.width * 2 / 3, y: window.minY, width: window.width / 3, height: window.height)
    }

    /// Bereich der Schreibfläche, über dem das Feld zum Weiterschreiben liegt: ihr linkes Drittel.
    public var fieldStripRect: CGRect {
        CGRect(x: 0, y: 0, width: stripSize.width / 3, height: stripSize.height)
    }

    /// Nächstes Fenster beim Weiterschreiben.
    ///
    /// Verarbeitung: Bleibt rechts vom Fenster bis zum rechten Rand
    /// mindestens ein Drittel von *b*, rückt das Fenster um zwei Drittel
    /// von *b* nach rechts; sein linkes Drittel ist dann das bisherige
    /// rechte Drittel. Sonst folgt der Anfang der nächsten Zeile.
    ///
    /// - Returns: Vorrücken oder Zeilenwechsel; `nil` am Seitenende.
    public var continuation: LensContinuation? {
        let width = window.width
        if rightMargin - window.maxX >= width / 3 - Self.epsilon {
            return LensContinuation(kind: .advance, window: window.offsetBy(dx: width * 2 / 3, dy: 0))
        }
        return nextLineWindow.map { LensContinuation(kind: .newLine, window: $0) }
    }

    /// Feld zum Weiterschreiben, wie es über dem linken Drittel der Schreibfläche zu zeigen ist.
    ///
    /// - Returns: nächstes Fenster, wenn ein Strich in das rechte Drittel gereicht hat, das Feld nicht ausgeblendet wurde und die Seite nicht zu Ende ist.
    public var field: LensContinuation? {
        isFieldRequested ? continuation : nil
    }

    /// Meldet einen abgeschlossenen Strich.
    ///
    /// - Parameter bounds: Rahmen des Strichs in Seitenkoordinaten.
    /// - Returns: `true`, wenn der Strich in das rechte Drittel des Fensters reicht und das Feld deshalb angefordert ist.
    @discardableResult
    public mutating func noteStroke(bounds: CGRect) -> Bool {
        guard !bounds.isNull, bounds.intersects(rightThird) else {
            return false
        }
        isFieldRequested = true
        return true
    }

    /// Blendet das Feld aus, bis wieder ein Strich in das rechte Drittel reicht.
    public mutating func dismissField() {
        isFieldRequested = false
    }

    /// Der Stift setzt im Feld an: Das Fenster wird zum nächsten Fenster.
    ///
    /// - Returns: `true`, wenn das Fenster versetzt wurde; `false`, wenn kein Feld gezeigt wird.
    @discardableResult
    public mutating func acceptField() -> Bool {
        guard let field else {
            return false
        }
        window = field.window
        isFieldRequested = false
        return true
    }

    // MARK: - Knöpfe

    /// Weite, um die die Knöpfe das Fenster nach links oder rechts versetzen: ein Drittel von *b*.
    public var nudgeStep: CGFloat {
        window.width / 3
    }

    /// Fenster nach einem Schritt zur Seite.
    ///
    /// - Parameter direction: `-1` nach links, `1` nach rechts.
    /// - Returns: linke Kante nach dem Schritt, innerhalb der Seite.
    func nudgedX(_ direction: Int) -> CGFloat {
        let wanted = window.minX + CGFloat(direction) * nudgeStep
        return min(max(wanted, 0), max(pageSize.width - window.width, 0))
    }

    /// Prüft, ob das Fenster sich ein Stück zur Seite versetzen lässt.
    ///
    /// - Parameter direction: `-1` nach links, `1` nach rechts.
    /// - Returns: `true`, wenn der Schritt das Fenster bewegt.
    public func canNudge(_ direction: Int) -> Bool {
        abs(nudgedX(direction) - window.minX) > Self.epsilon
    }

    /// Versetzt das Fenster ein Stück nach links oder rechts, höchstens bis zur Blattkante.
    ///
    /// Die Ränder bleiben; das Feld zum Weiterschreiben wird ausgeblendet.
    ///
    /// - Parameter direction: `-1` nach links, `1` nach rechts.
    public mutating func nudge(_ direction: Int) {
        window.origin.x = nudgedX(direction)
        isFieldRequested = false
    }

    /// Beginnt eine neue Zeile: linker Rand, einen Zeilenschritt tiefer.
    ///
    /// - Returns: `true`, wenn das Fenster versetzt wurde; `false`, wenn keine weitere Zeile auf die Seite passt.
    @discardableResult
    public mutating func startNewLine() -> Bool {
        guard let next = nextLineWindow else {
            return false
        }
        window = next
        isFieldRequested = false
        return true
    }
}
