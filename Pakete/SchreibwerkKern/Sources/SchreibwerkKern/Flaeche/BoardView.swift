//
//  BoardView.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//
//  Zweck: Rechenregeln für das, was von der Fläche eines Whiteboards zu
//  sehen und zu laden ist.
//  - `TileSummary`: was die Ablage je Kachel über deren Inhalt festhält
//    (Rahmen der Striche, Anzahl) – daran erkennt die App, welche Kacheln
//    in den Ausschnitt hineinreichen, ohne ihre Zeichnungen zu lesen.
//  - `BoardIndex`: Verzeichnis der Kacheln einer Fläche; belegter Bereich
//    und die Kacheln, die für einen Ausschnitt zu laden sind.
//  - `BoardCamera`: Ausschnitt (Mitte und Zoom), sichtbares Rechteck,
//    „Alles zeigen“, „Zum Anfang“, Bereich zum Laden und zum Behalten.
//  - `BoardMinimap`: kleine Übersicht mit belegtem Bereich und Ausschnitt;
//    rechnet Orte der Übersicht in Orte der Fläche um.
//  - `BoardPattern`: Abstand und Lage des Hintergrundmusters im Ausschnitt.
//  - `BoardEdges`: von Leisten bedeckte Ränder; „Alles zeigen“ rechnet
//    damit, sodass der Inhalt neben den Leisten liegt.
//
//  Abgrenzung: Die Ansichten selbst und das Laden der Dateien → App
//  (BoardModel, BoardCanvasView). Kachelrechnung → BoardGrid.
//
//  Abhängigkeiten: Foundation, CoreGraphics, BoardGrid, PageFrame, Paper.
//

import CoreGraphics
import Foundation

/// Angaben der Ablage zum Inhalt einer Kachel.
public struct TileSummary: Codable, Equatable, Sendable {
    /// Rahmen aller Striche der Kachel in Flächenkoordinaten; er kann über die Kachel hinausreichen.
    public var bounds: PageFrame
    /// Anzahl der Striche.
    public var strokeCount: Int

    /// Legt die Angaben an.
    ///
    /// - Parameters:
    ///   - bounds: Rahmen aller Striche.
    ///   - strokeCount: Anzahl der Striche.
    public init(bounds: PageFrame, strokeCount: Int) {
        self.bounds = bounds
        self.strokeCount = strokeCount
    }
}

/// Verzeichnis der Kacheln einer Fläche.
public struct BoardIndex: Equatable, Sendable {
    /// Kacheln mit Zeichnung; `nil` steht für eine Kachel, deren Angaben fehlen oder nicht lesbar sind.
    public private(set) var tiles: [TileID: TileSummary?]

    /// Legt ein Verzeichnis an.
    ///
    /// - Parameter tiles: Kacheln mit ihren Angaben; `nil` für fehlende Angaben.
    public init(tiles: [TileID: TileSummary?] = [:]) {
        self.tiles = tiles
    }

    /// Trägt eine Kachel ein oder ersetzt ihre Angaben.
    ///
    /// - Parameters:
    ///   - tile: Kachel.
    ///   - summary: Angaben oder `nil`, wenn sie nicht bekannt sind.
    public mutating func set(_ tile: TileID, _ summary: TileSummary?) {
        tiles[tile] = .some(summary)
    }

    /// Nimmt eine Kachel aus dem Verzeichnis (sie hat keine Striche mehr).
    ///
    /// - Parameter tile: Kachel.
    public mutating func remove(_ tile: TileID) {
        tiles[tile] = nil
    }

    /// Bereich, in den der Inhalt einer Kachel reicht.
    ///
    /// Fehlen die Angaben, wird vorsichtig gerechnet: die Kachel samt einer
    /// Kachelbreite ringsum. So wird sie eher zu oft geladen als zu selten.
    ///
    /// - Parameter tile: Kachel des Verzeichnisses.
    /// - Returns: Rahmen der Striche; ohne Eintrag `nil`.
    public func reach(of tile: TileID) -> CGRect? {
        guard let entry = tiles[tile] else {
            return nil
        }
        if let summary = entry, summary.bounds.width.isFinite, summary.bounds.height.isFinite {
            return summary.bounds.cgRect.standardized
        }
        return BoardGrid.frame(of: tile).insetBy(dx: -BoardGrid.tileSize, dy: -BoardGrid.tileSize)
    }

    /// Kacheln, deren Inhalt in ein Rechteck reicht.
    ///
    /// Gebraucht für das Laden: Ein langer Strich gehört zur Kachel seines
    /// ersten Punkts, ist aber auch im Ausschnitt daneben zu sehen.
    ///
    /// - Parameter rect: Rechteck in Flächenkoordinaten.
    /// - Returns: Kacheln zeilenweise.
    public func tiles(reaching rect: CGRect) -> [TileID] {
        let area = rect.standardized
        guard !area.isNull, area.width > 0, area.height > 0 else {
            return []
        }
        return tiles.keys.filter { tile in
            reach(of: tile).map { $0.intersects(area) } ?? false
        }
        .sorted()
    }

    /// Rahmen aller Striche der Fläche.
    public var inkBounds: CGRect? {
        var result: CGRect?
        for tile in tiles.keys {
            guard let reach = reach(of: tile), !reach.isNull, !reach.isEmpty else {
                continue
            }
            result = result.map { $0.union(reach) } ?? reach
        }
        return result
    }

    /// Anzahl der Striche der Fläche, soweit bekannt.
    public var strokeCount: Int {
        tiles.values.reduce(0) { $0 + ($1?.strokeCount ?? 0) }
    }

    /// Belegter Bereich: Striche, Textfelder und Bilder.
    ///
    /// - Parameter elements: Rahmen der Textfelder und Bilder.
    /// - Returns: gemeinsamer Rahmen oder `nil` für eine leere Fläche.
    public func occupied(elements: [PageFrame]) -> CGRect? {
        var result = inkBounds
        for frame in elements where frame.width > 0 && frame.height > 0 {
            let rect = frame.cgRect.standardized
            result = result.map { $0.union(rect) } ?? rect
        }
        return result
    }
}

/// Ausschnitt der Fläche: Ort in der Mitte der Ansicht und Zoom.
public struct BoardCamera: Equatable, Sendable {
    /// Ort der Fläche in der Mitte der Ansicht.
    public var center: CGPoint
    /// Zoom: Bildschirmpunkte je Flächenpunkt.
    public var zoom: Double

    /// Stärkste Vergrößerung (Detailansicht).
    public static let maximumZoom: Double = 4
    /// Kleinster Zoom überhaupt.
    public static let lowestZoom: Double = 0.02
    /// Zoom, bis zu dem sich immer verkleinern lässt, auch wenn wenig belegt ist.
    public static let overviewZoom: Double = 0.25
    /// Anteil von „Alles zeigen“, bis zu dem sich eine große Fläche weiter verkleinern lässt.
    public static let limitShare: Double = 0.75
    /// Rand um den belegten Bereich bei „Alles zeigen“ in Bildschirmpunkten.
    public static let fitPadding: Double = 48
    /// Ausschnitt nach dem Anlegen und bei „Zum Anfang“: der Anfang der Fläche in natürlicher Größe.
    public static let home = BoardCamera(center: .zero, zoom: 1)

    /// Legt einen Ausschnitt an.
    ///
    /// - Parameters:
    ///   - center: Ort der Fläche in der Mitte der Ansicht.
    ///   - zoom: Bildschirmpunkte je Flächenpunkt.
    public init(center: CGPoint, zoom: Double) {
        self.center = center
        self.zoom = zoom
    }

    /// Sichtbares Rechteck der Fläche.
    ///
    /// - Parameter viewSize: Größe der Ansicht in Bildschirmpunkten.
    /// - Returns: Rechteck in Flächenkoordinaten.
    public func visibleRect(viewSize: CGSize) -> CGRect {
        let scale = max(zoom, Self.lowestZoom)
        let width = Double(viewSize.width) / scale, height = Double(viewSize.height) / scale
        return CGRect(x: Double(center.x) - width / 2, y: Double(center.y) - height / 2, width: width, height: height)
    }

    /// Zoom, mit dem ein Rechteck samt Rand in die Ansicht passt.
    ///
    /// - Parameters:
    ///   - rect: Rechteck in Flächenkoordinaten.
    ///   - viewSize: Größe der Ansicht.
    /// - Returns: Zoom; `nil`, wenn Rechteck oder Ansicht keine Ausdehnung haben.
    static func fitZoom(for rect: CGRect, viewSize: CGSize) -> Double? {
        let area = rect.standardized
        let width = Double(viewSize.width) - 2 * fitPadding, height = Double(viewSize.height) - 2 * fitPadding
        guard !area.isNull, !area.isInfinite, width > 0, height > 0, area.width > 0 || area.height > 0 else {
            return nil
        }
        return min(width / max(Double(area.width), 1), height / max(Double(area.height), 1))
    }

    /// Kleinster Zoom für eine Fläche: weit genug, dass der belegte Bereich samt Rand zwischen den Leisten zu sehen ist – und noch etwas darunter.
    ///
    /// Die Grenze liegt mit Absicht unter „Alles zeigen“: Lägen beide aufeinander, bewirkte ein Zusammenziehen der Finger
    /// dort nichts, und es sähe aus, als würde die Geste nicht angenommen (SW-86).
    ///
    /// - Parameters:
    ///   - occupied: belegter Bereich oder `nil`.
    ///   - viewSize: Größe der Ansicht.
    ///   - covered: von Leisten bedeckte Ränder.
    /// - Returns: Zoom zwischen dem kleinsten überhaupt und der Übersichtsstufe.
    public static func minimumZoom(occupied: CGRect?, viewSize: CGSize, covered: BoardEdges = .none) -> Double {
        let whole = showingAll(occupied, viewSize: viewSize, covered: covered).zoom
        return max(lowestZoom, min(overviewZoom, whole * limitShare))
    }

    /// „Alles zeigen“: Der belegte Bereich passt samt Rand in die Ansicht.
    ///
    /// Vergrößert wird dabei nicht über die natürliche Größe hinaus – ein
    /// einzelnes Wort füllt nicht den Bildschirm.
    ///
    /// - Parameters:
    ///   - occupied: belegter Bereich oder `nil` für eine leere Fläche.
    ///   - viewSize: Größe der Ansicht.
    /// - Returns: Ausschnitt; für eine leere Fläche der Anfang.
    public static func showingAll(_ occupied: CGRect?, viewSize: CGSize) -> BoardCamera {
        guard let occupied, let fit = fitZoom(for: occupied, viewSize: viewSize) else {
            return home
        }
        let area = occupied.standardized
        return BoardCamera(center: CGPoint(x: area.midX, y: area.midY), zoom: min(max(fit, lowestZoom), 1))
    }

    /// Ausschnitt, der einen Ort in die Mitte nimmt (Sprung zu einer Fundstelle), ohne den Zoom zu ändern.
    ///
    /// - Parameter rect: Rechteck, das zu sehen sein soll.
    /// - Returns: Ausschnitt mit der Mitte des Rechtecks und dem bisherigen Zoom.
    public func centered(on rect: CGRect) -> BoardCamera {
        let area = rect.standardized
        return BoardCamera(center: CGPoint(x: area.midX, y: area.midY), zoom: zoom).limited(minimumZoom: Self.lowestZoom)
    }

    /// Hält Zoom und Mitte in den zulässigen Grenzen.
    ///
    /// - Parameter minimumZoom: kleinster Zoom dieser Fläche.
    /// - Returns: Ausschnitt innerhalb der Grenzen.
    public func limited(minimumZoom: Double) -> BoardCamera {
        let lower = max(Self.lowestZoom, min(minimumZoom, Self.maximumZoom))
        let safeZoom = zoom.isFinite ? zoom : 1
        return BoardCamera(center: BoardGrid.clamped(center), zoom: min(max(safeZoom, lower), Self.maximumZoom))
    }

    /// Bereich, dessen Kacheln geladen werden: der Ausschnitt und knapp daneben (eine halbe Ansicht ringsum).
    ///
    /// - Parameter viewSize: Größe der Ansicht.
    /// - Returns: Rechteck in Flächenkoordinaten.
    public func loadRect(viewSize: CGSize) -> CGRect {
        let visible = visibleRect(viewSize: viewSize)
        return visible.insetBy(dx: -visible.width / 2, dy: -visible.height / 2)
    }

    /// Bereich, dessen Kacheln geladen bleiben: größer als der Ladebereich, damit beim Hin- und Herschieben nicht ständig geladen und entladen wird.
    ///
    /// - Parameter viewSize: Größe der Ansicht.
    /// - Returns: Rechteck in Flächenkoordinaten.
    public func keepRect(viewSize: CGSize) -> CGRect {
        let visible = visibleRect(viewSize: viewSize)
        return visible.insetBy(dx: -1.5 * visible.width, dy: -1.5 * visible.height)
    }
}

/// Kleine Übersicht der Fläche: belegter Bereich und sichtbarer Ausschnitt.
public struct BoardMinimap: Equatable, Sendable {
    /// Bereich der Fläche, den die Übersicht zeigt: belegter Bereich und Ausschnitt zusammen.
    public let content: CGRect
    /// Größe der Übersicht in Bildschirmpunkten.
    public let size: CGSize
    /// Belegter Bereich in Flächenkoordinaten oder `nil` für eine leere Fläche.
    public let occupied: CGRect?
    /// Sichtbarer Ausschnitt in Flächenkoordinaten.
    public let visible: CGRect

    /// Innerer Rand der Übersicht in Bildschirmpunkten.
    public static let inset: Double = 6

    /// Legt die Übersicht an.
    ///
    /// - Parameters:
    ///   - occupied: belegter Bereich oder `nil`.
    ///   - visible: sichtbarer Ausschnitt.
    ///   - size: Größe der Übersicht.
    public init(occupied: CGRect?, visible: CGRect, size: CGSize) {
        let window = visible.standardized
        self.occupied = occupied?.standardized
        self.visible = window
        self.size = size
        self.content = occupied.map { $0.standardized.union(window) } ?? window
    }

    /// Maßstab: Bildschirmpunkte der Übersicht je Flächenpunkt.
    public var scale: Double {
        let width = max(Double(size.width) - 2 * Self.inset, 1), height = max(Double(size.height) - 2 * Self.inset, 1)
        return min(width / max(Double(content.width), 1), height / max(Double(content.height), 1))
    }

    /// Linke obere Ecke des gezeigten Bereichs in der Übersicht (er steht mittig).
    private var origin: CGPoint {
        CGPoint(
            x: (Double(size.width) - Double(content.width) * scale) / 2,
            y: (Double(size.height) - Double(content.height) * scale) / 2
        )
    }

    /// Rechnet ein Rechteck der Fläche in die Übersicht um.
    ///
    /// - Parameter rect: Rechteck in Flächenkoordinaten.
    /// - Returns: Rechteck in Koordinaten der Übersicht.
    public func frame(of rect: CGRect) -> CGRect {
        let area = rect.standardized
        return CGRect(
            x: Double(origin.x) + (Double(area.minX) - Double(content.minX)) * scale,
            y: Double(origin.y) + (Double(area.minY) - Double(content.minY)) * scale,
            width: Double(area.width) * scale,
            height: Double(area.height) * scale
        )
    }

    /// Rahmen des belegten Bereichs in der Übersicht.
    public var occupiedFrame: CGRect? {
        occupied.map { frame(of: $0) }
    }

    /// Rahmen des sichtbaren Ausschnitts in der Übersicht.
    public var visibleFrame: CGRect {
        frame(of: visible)
    }

    /// Ort der Fläche zu einem Ort der Übersicht (Tippen oder Ziehen versetzt den Ausschnitt dorthin).
    ///
    /// - Parameter point: Ort in Koordinaten der Übersicht.
    /// - Returns: Ort in Flächenkoordinaten, innerhalb des gezeigten Bereichs.
    public func boardPoint(at point: CGPoint) -> CGPoint {
        let x = Double(content.minX) + (Double(point.x) - Double(origin.x)) / scale
        let y = Double(content.minY) + (Double(point.y) - Double(origin.y)) / scale
        return CGPoint(
            x: min(max(x, Double(content.minX)), Double(content.maxX)),
            y: min(max(y, Double(content.minY)), Double(content.maxY))
        )
    }
}

/// Hintergrundmuster einer Fläche (Punkte, Karos) für den sichtbaren Ausschnitt.
///
/// Das Muster läuft über die ganze Fläche durch; gezeichnet wird nur, was im
/// Ausschnitt liegt. Beim Verkleinern wird es gröber, damit es nicht zuläuft.
public enum BoardPattern {
    /// Kleinster Abstand der Linien oder Punkte auf dem Bildschirm in Punkt.
    public static let minimumScreenStep = 10.0

    /// Abstand der Linien oder Punkte in Flächenkoordinaten.
    ///
    /// - Parameters:
    ///   - zoom: Zoomstufe des Ausschnitts.
    ///   - base: Abstand in natürlicher Größe (Vorgabe: Kästchen von 5 mm wie auf dem Blatt).
    /// - Returns: der Grundabstand, so oft verdoppelt, bis er auf dem Bildschirm mindestens `minimumScreenStep` misst.
    public static func step(zoom: Double, base: Double = Double(PaperRuling.gridSpacing)) -> Double {
        let scale = zoom.isFinite && zoom > 0 ? zoom : BoardCamera.lowestZoom
        var step = base > 0 ? base : Double(PaperRuling.gridSpacing)
        while step * scale < minimumScreenStep {
            step *= 2
        }
        return step
    }

    /// Lagen der Linien oder Punktreihen in einem Abschnitt einer Achse.
    ///
    /// - Parameters:
    ///   - lower: Anfang des Abschnitts in Flächenkoordinaten.
    ///   - upper: Ende des Abschnitts.
    ///   - step: Abstand (siehe `step(zoom:base:)`).
    /// - Returns: alle Vielfachen des Abstands im Abschnitt, aufsteigend; leer bei verkehrtem Abschnitt oder Abstand.
    public static func positions(from lower: Double, to upper: Double, step: Double) -> [Double] {
        guard step > 0, lower.isFinite, upper.isFinite, upper >= lower else {
            return []
        }
        let first = (lower / step).rounded(.up)
        let last = (upper / step).rounded(.down)
        guard last >= first else {
            return []
        }
        return (Int(first)...Int(last)).map { Double($0) * step }
    }
}

/// Ränder der Ansicht, die von Leisten bedeckt sind (Stiftleiste oben, Knöpfe unten).
public struct BoardEdges: Equatable, Sendable {
    /// Bedeckte Höhe am oberen Rand in Punkt.
    public var top: Double
    /// Bedeckte Breite am linken Rand.
    public var left: Double
    /// Bedeckte Höhe am unteren Rand.
    public var bottom: Double
    /// Bedeckte Breite am rechten Rand.
    public var right: Double

    /// Keine bedeckten Ränder.
    public static let none = BoardEdges(top: 0, left: 0, bottom: 0, right: 0)

    /// Legt die bedeckten Ränder an.
    ///
    /// - Parameters:
    ///   - top: oben.
    ///   - left: links.
    ///   - bottom: unten.
    ///   - right: rechts.
    public init(top: Double, left: Double, bottom: Double, right: Double) {
        self.top = max(top, 0)
        self.left = max(left, 0)
        self.bottom = max(bottom, 0)
        self.right = max(right, 0)
    }
}

public extension BoardCamera {
    /// Ausschnitt, der den belegten Bereich im freien Teil der Ansicht zeigt – neben den Leisten, nicht darunter.
    ///
    /// - Parameters:
    ///   - occupied: belegter Bereich oder `nil`.
    ///   - viewSize: Größe der ganzen Ansicht.
    ///   - covered: von Leisten bedeckte Ränder.
    /// - Returns: wie `showingAll(_:viewSize:)` für den freien Teil, mit dessen Mitte als Mitte des Bereichs;
    ///   ohne freien Teil der Ausschnitt für die ganze Ansicht.
    static func showingAll(_ occupied: CGRect?, viewSize: CGSize, covered: BoardEdges) -> BoardCamera {
        let free = CGSize(width: Double(viewSize.width) - covered.left - covered.right, height: Double(viewSize.height) - covered.top - covered.bottom)
        guard free.width > 0, free.height > 0 else {
            return showingAll(occupied, viewSize: viewSize)
        }
        let fitted = showingAll(occupied, viewSize: free)
        return fitted.movedBehind(covered)
    }

    /// Verschiebt den Ausschnitt so, dass seine Mitte in der Mitte des freien Teils der Ansicht liegt.
    ///
    /// - Parameter covered: von Leisten bedeckte Ränder.
    /// - Returns: Ausschnitt mit derselben Zoomstufe; die bisherige Mitte liegt danach mittig zwischen den Leisten.
    func movedBehind(_ covered: BoardEdges) -> BoardCamera {
        let scale = zoom > 0 ? zoom : 1
        return BoardCamera(
            center: CGPoint(x: Double(center.x) - (covered.left - covered.right) / 2 / scale, y: Double(center.y) - (covered.top - covered.bottom) / 2 / scale),
            zoom: zoom
        )
    }
}

public extension BoardCamera {
    /// Kennzeichen, mit dem der gemerkte Ausschnitt einer Fläche in den Einstellungen des Geräts beginnt.
    static let memoryPrefix = "flaeche"

    /// Ausschnitt als Text – so merkt sich das Gerät, wo eine Fläche zuletzt gezeigt wurde
    /// (unter demselben Schlüssel wie die zuletzt gezeigte Seite einer Notiz, `PageMemory.key`).
    var text: String {
        "\(Self.memoryPrefix);\(Double(center.x));\(Double(center.y));\(zoom)"
    }

    /// Liest einen gemerkten Ausschnitt.
    ///
    /// - Parameter text: Text aus den Einstellungen des Geräts.
    /// - Returns: Ausschnitt in zulässigen Grenzen; `nil`, wenn der Text keiner ist.
    init?(text: String) {
        let parts = text.split(separator: ";", omittingEmptySubsequences: false)
        guard parts.count == 4, parts[0] == Self.memoryPrefix,
              let x = Double(parts[1]), let y = Double(parts[2]), let zoom = Double(parts[3]),
              x.isFinite, y.isFinite, zoom.isFinite, zoom > 0 else {
            return nil
        }
        self = BoardCamera(center: CGPoint(x: x, y: y), zoom: zoom).limited(minimumZoom: Self.lowestZoom)
    }
}
