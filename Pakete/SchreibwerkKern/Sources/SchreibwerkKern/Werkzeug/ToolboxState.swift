//
//  ToolboxState.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Zustand der Stiftleiste – die eigenen Stifte („Meine Stifte“)
//  mit Art, Farbe und Stärke, das gewählte Werkzeug, Radierer,
//  Farbspeicher, Formenerkennung, Fingerzeichnen und die Belegung der
//  Gesten am Apple Pencil. Der Zustand wird je Gerät gespeichert (JSON)
//  und beim Lesen repariert, falls er unvollständig ist.
//
//  Stärken sind Anteile von 0 bis 1; die App rechnet sie auf den
//  zulässigen Bereich der jeweiligen Tinte um.
//
//  Abhängigkeiten: Foundation.
//

import CoreGraphics
import Foundation

/// Art eines Stifts.
public enum PenKind: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Füller.
    case fountainPen
    /// Fineliner mit gleichmäßiger Linie.
    case fineliner
    /// Kugelschreiber.
    case ballpoint
    /// Bleistift.
    case pencil
    /// Buntstift.
    case crayon
    /// Aquarell.
    case watercolor
    /// Textmarker.
    case highlighter
    /// Kalligrafiefeder.
    case calligraphy

    /// Kennung für Listen.
    public var id: String { rawValue }

    /// Stärke eines neuen Stifts dieser Art (Anteil 0 bis 1).
    public var defaultWidth: Double {
        switch self {
        case .fountainPen, .ballpoint, .pencil: return 0.25
        case .fineliner: return 0.2
        case .crayon, .watercolor, .calligraphy: return 0.4
        case .highlighter: return 0.6
        }
    }

    /// Farbe eines neuen Stifts dieser Art.
    public var defaultColorHex: String {
        switch self {
        case .fountainPen: return "#185FA5"
        case .fineliner, .ballpoint: return "#111111"
        case .pencil: return "#5F5E5A"
        case .crayon: return "#E24B4A"
        case .watercolor: return "#378ADD"
        case .highlighter: return "#F5D90A"
        case .calligraphy: return "#1C2438"
        }
    }
}

/// Eigener Stift: Art, Farbe und Stärke.
public struct PenPreset: Codable, Equatable, Identifiable, Sendable {
    /// Kennung.
    public let id: UUID
    /// Art des Stifts.
    public var kind: PenKind
    /// Farbe als Hex-Text.
    public var colorHex: String
    /// Stärke als Anteil von 0 bis 1.
    public var width: Double

    /// Legt einen Stift an.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - kind: Art.
    ///   - colorHex: Farbe; ohne Angabe die Standardfarbe der Art.
    ///   - width: Stärke 0 bis 1; ohne Angabe die Standardstärke der Art.
    public init(id: UUID = UUID(), kind: PenKind, colorHex: String? = nil, width: Double? = nil) {
        self.id = id
        self.kind = kind
        self.colorHex = colorHex ?? kind.defaultColorHex
        self.width = min(max(width ?? kind.defaultWidth, 0), 1)
    }
}

/// Werkzeug, das gerade aktiv ist.
public enum ActiveTool: String, Codable, CaseIterable, Sendable {
    /// Der gewählte Stift.
    case pen
    /// Radierer.
    case eraser
    /// Lasso zum Auswählen und Verschieben von Strichen.
    case lasso
    /// Textfelder und Bilder bearbeiten.
    case elements
}

/// Arbeitsweise des Radierers.
public enum EraserMode: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Entfernt ganze Striche.
    case stroke
    /// Radiert punktgenau.
    case pixel

    /// Kennung für Listen.
    public var id: String { rawValue }
}

/// Aktion, die eine Geste am Apple Pencil auslöst.
public enum PencilGestureAction: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Runde Stiftpalette zeigen.
    case showPalette
    /// Zwischen Stift und Radierer wechseln.
    case switchEraser
    /// Zum vorigen Werkzeug wechseln.
    case switchPrevious
    /// Letzten Schritt zurücknehmen.
    case undo
    /// Nichts tun.
    case none

    /// Kennung für Listen.
    public var id: String { rawValue }
}

/// Zustand der Stiftleiste.
public struct ToolboxState: Codable, Equatable, Sendable {
    /// Höchstzahl eigener Stifte.
    public static let maximumPens = 12
    /// Größe des Farbspeichers.
    public static let maximumColors = 12
    /// Farben, mit denen der Farbspeicher beginnt.
    public static let defaultColors = [
        "#111111", "#1C2438", "#185FA5", "#378ADD", "#1D9E75", "#639922",
        "#F5D90A", "#EF9F27", "#D85A30", "#E24B4A", "#D4537E", "#7F77DD",
    ]

    /// Eigene Stifte in der Reihenfolge der Leiste.
    public var pens: [PenPreset]
    /// Gewählter Stift.
    public var selectedPenID: UUID
    /// Aktives Werkzeug.
    public var activeTool: ActiveTool
    /// Zuvor aktives Werkzeug.
    public var previousTool: ActiveTool
    /// Arbeitsweise des Radierers.
    public var eraserMode: EraserMode
    /// Breite des punktgenauen Radierers (Anteil 0 bis 1).
    public var eraserWidth: Double
    /// Farbspeicher, zuletzt benutzte Farbe zuerst.
    public var colors: [String]
    /// Formenerkennung eingeschaltet.
    public var isShapeAssistOn: Bool
    /// Zeichnen mit dem Finger erlaubt (sonst nur Apple Pencil).
    public var isFingerDrawingOn: Bool
    /// Aktion beim Doppeltippen am Apple Pencil.
    public var doubleTapAction: PencilGestureAction
    /// Aktion beim Drücken des Apple Pencil.
    public var squeezeAction: PencilGestureAction

    /// Ausgangszustand: Füller, Fineliner, Bleistift und Textmarker.
    ///
    /// - Returns: Zustand mit vier Stiften; der Füller ist gewählt.
    public static func standard() -> ToolboxState {
        let pens = [
            PenPreset(kind: .fountainPen), PenPreset(kind: .fineliner),
            PenPreset(kind: .pencil), PenPreset(kind: .highlighter),
        ]
        return ToolboxState(
            pens: pens, selectedPenID: pens[0].id, activeTool: .pen, previousTool: .eraser,
            eraserMode: .stroke, eraserWidth: 0.3, colors: defaultColors, isShapeAssistOn: true,
            isFingerDrawingOn: true, doubleTapAction: .switchEraser, squeezeAction: .showPalette
        )
    }

    /// Der gewählte Stift.
    public var selectedPen: PenPreset {
        pens.first { $0.id == selectedPenID } ?? pens[0]
    }

    /// Kopie für die Stiftleiste des Übens in „Zeichnen lernen“ (SW-45).
    ///
    /// Stifte, Reihenfolge, gewählter Stift, Farbspeicher und Radierer bleiben. Beim Üben gibt es nur Stift und
    /// Radierer; der Finger zeichnet zu Beginn, wie es beim Üben bisher immer war.
    ///
    /// - Returns: Zustand, mit dem die Stiftleiste des Übens beginnt.
    public func practiceCopy() -> ToolboxState {
        var copy = self
        copy.activeTool = activeTool == .eraser ? .eraser : .pen
        copy.previousTool = copy.activeTool == .eraser ? .pen : .eraser
        copy.isFingerDrawingOn = true
        return copy
    }

    /// Wählt ein Werkzeug und merkt sich das vorige.
    ///
    /// - Parameter tool: neues Werkzeug.
    public mutating func select(_ tool: ActiveTool) {
        guard tool != activeTool else {
            return
        }
        previousTool = activeTool
        activeTool = tool
    }

    /// Wählt einen Stift und macht ihn zum aktiven Werkzeug.
    ///
    /// - Parameter id: Kennung des Stifts; unbekannte Kennungen werden übergangen.
    public mutating func selectPen(_ id: UUID) {
        guard pens.contains(where: { $0.id == id }) else {
            return
        }
        selectedPenID = id
        select(.pen)
    }

    /// Wechselt zum vorigen Werkzeug.
    public mutating func switchToPrevious() {
        select(previousTool)
    }

    /// Wechselt zwischen Radierer und Stift.
    public mutating func toggleEraser() {
        select(activeTool == .eraser ? .pen : .eraser)
    }

    /// Führt die Aktion einer Pencil-Geste aus, soweit sie die Stiftleiste betrifft.
    ///
    /// - Parameter action: belegte Aktion.
    /// - Returns: `true`, wenn die Leiste die Aktion erledigt hat; `false`,
    ///   wenn die Oberfläche sie ausführen muss (Palette, Rückgängig) oder nichts zu tun ist.
    public mutating func perform(_ action: PencilGestureAction) -> Bool {
        switch action {
        case .switchEraser:
            toggleEraser()
            return true
        case .switchPrevious:
            switchToPrevious()
            return true
        case .showPalette, .undo, .none:
            return false
        }
    }

    /// Fügt einen Stift hinzu und wählt ihn.
    ///
    /// - Parameter kind: Art des neuen Stifts.
    /// - Returns: neuer Stift oder `nil`, wenn die Höchstzahl erreicht ist.
    @discardableResult
    public mutating func addPen(kind: PenKind) -> PenPreset? {
        guard pens.count < Self.maximumPens else {
            return nil
        }
        let pen = PenPreset(kind: kind)
        pens.append(pen)
        selectPen(pen.id)
        return pen
    }

    /// Entfernt einen Stift; der letzte Stift bleibt immer erhalten.
    ///
    /// - Parameter id: Kennung des Stifts.
    public mutating func removePen(_ id: UUID) {
        guard pens.count > 1, let index = pens.firstIndex(where: { $0.id == id }) else {
            return
        }
        pens.remove(at: index)
        if selectedPenID == id {
            selectedPenID = pens[min(index, pens.count - 1)].id
        }
    }

    /// Verschiebt einen Stift in der Leiste.
    ///
    /// - Parameters:
    ///   - source: bisherige Position.
    ///   - destination: neue Position.
    public mutating func movePen(from source: Int, to destination: Int) {
        guard pens.indices.contains(source), pens.indices.contains(destination), source != destination else {
            return
        }
        let pen = pens.remove(at: source)
        pens.insert(pen, at: destination)
    }

    /// Ändert den gewählten Stift.
    ///
    /// - Parameters:
    ///   - kind: neue Art oder `nil`.
    ///   - colorHex: neue Farbe oder `nil`; wird auch im Farbspeicher vermerkt.
    ///   - width: neue Stärke 0 bis 1 oder `nil`.
    public mutating func updateSelectedPen(kind: PenKind? = nil, colorHex: String? = nil, width: Double? = nil) {
        guard let index = pens.firstIndex(where: { $0.id == selectedPenID }) else {
            return
        }
        if let kind {
            pens[index].kind = kind
        }
        if let colorHex {
            pens[index].colorHex = colorHex
            rememberColor(colorHex)
        }
        if let width {
            pens[index].width = min(max(width, 0), 1)
        }
    }

    /// Vermerkt eine Farbe im Farbspeicher.
    ///
    /// Verarbeitung: Eine neue Farbe rückt an den Anfang; ist der Speicher
    /// voll, fällt die letzte heraus. Eine vorhandene Farbe behält ihren Platz.
    ///
    /// - Parameter colorHex: Farbe als Hex-Text.
    public mutating func rememberColor(_ colorHex: String) {
        let normalized = colorHex.uppercased()
        guard !colors.contains(where: { $0.uppercased() == normalized }) else {
            return
        }
        colors.insert(normalized, at: 0)
        if colors.count > Self.maximumColors {
            colors.removeLast(colors.count - Self.maximumColors)
        }
    }

    /// Ersetzt eine Farbe des Farbspeichers durch eine andere.
    ///
    /// Verarbeitung: Der Platz bekommt die neue Farbe. Steht sie schon an
    /// anderer Stelle im Speicher, bleibt er unverändert – keine Farbe
    /// steht doppelt. Stifte und Textfelder behalten die Farbe, die sie
    /// tragen, auch wenn sie danach nicht mehr im Speicher steht.
    ///
    /// - Parameters:
    ///   - index: Platz im Farbspeicher.
    ///   - colorHex: neue Farbe als Hex-Text.
    /// - Returns: die Farbe in der Schreibweise des Speichers; `nil`, wenn es den Platz nicht gibt.
    @discardableResult
    public mutating func replaceColor(at index: Int, with colorHex: String) -> String? {
        guard colors.indices.contains(index) else {
            return nil
        }
        let normalized = colorHex.uppercased()
        if let known = colors.first(where: { $0.uppercased() == normalized }) {
            return known
        }
        colors[index] = normalized
        return normalized
    }

    /// Zustand als JSON.
    ///
    /// - Returns: JSON-Daten oder `nil`, wenn sich der Zustand nicht kodieren lässt.
    public func encoded() -> Data? {
        try? JSONEncoder().encode(self)
    }

    /// Liest einen gespeicherten Zustand und repariert ihn bei Bedarf.
    ///
    /// - Parameter data: gespeicherte JSON-Daten oder `nil`.
    /// - Returns: gelesener Zustand; ohne oder mit unlesbaren Daten der Ausgangszustand.
    public static func decode(_ data: Data?) -> ToolboxState {
        guard let data, var state = try? JSONDecoder().decode(ToolboxState.self, from: data) else {
            return standard()
        }
        if state.pens.isEmpty {
            state.pens = standard().pens
        }
        if state.pens.count > maximumPens {
            state.pens.removeLast(state.pens.count - maximumPens)
        }
        if !state.pens.contains(where: { $0.id == state.selectedPenID }) {
            state.selectedPenID = state.pens[0].id
        }
        if state.colors.isEmpty {
            state.colors = defaultColors
        }
        state.eraserWidth = min(max(state.eraserWidth, 0), 1)
        return state
    }
}

/// Erkennt, ob ein Strich mit ruhig gehaltenem Stift endet.
///
/// Die Formenerkennung springt nur an, wenn der Stift am Ende des Strichs
/// kurz stillsteht. Dazu werden die Berührungen mitverfolgt: Jede Bewegung
/// über die Schwelle hinaus setzt den Zeitpunkt der letzten Bewegung neu.
public struct HoldTracker: Equatable, Sendable {
    /// Bewegung in Punkt, ab der der Stift als bewegt gilt.
    public static let movementThreshold = 4.0
    /// Dauer in Sekunden, die der Stift stillstehen muss.
    public static let requiredHold = 0.45

    /// Ort, von dem aus die Bewegung gemessen wird.
    private var anchor: CGPoint?
    /// Zeitpunkt der letzten Bewegung.
    private var lastMovement: TimeInterval = 0

    /// Legt einen leeren Verfolger an.
    public init() {}

    /// Beginn einer Berührung.
    ///
    /// - Parameters:
    ///   - point: Ort.
    ///   - time: Zeitpunkt in Sekunden.
    public mutating func began(at point: CGPoint, time: TimeInterval) {
        anchor = point
        lastMovement = time
    }

    /// Bewegung einer Berührung.
    ///
    /// - Parameters:
    ///   - point: neuer Ort.
    ///   - time: Zeitpunkt in Sekunden.
    public mutating func moved(to point: CGPoint, time: TimeInterval) {
        guard let anchor else {
            began(at: point, time: time)
            return
        }
        let distance = Double(hypot(point.x - anchor.x, point.y - anchor.y))
        if distance > Self.movementThreshold {
            self.anchor = point
            lastMovement = time
        }
    }

    /// Zeitpunkt, zu dem der Stift lange genug stillgestanden haben wird, wenn er sich nicht mehr bewegt.
    ///
    /// Danach richtet sich, wann während des Strichs nach einer Form gesehen wird (SW-44).
    public var holdTime: TimeInterval? {
        anchor == nil ? nil : lastMovement + Self.requiredHold
    }

    /// Prüft während der Berührung, ob der Stift gerade lange genug stillsteht.
    ///
    /// - Parameter time: Zeitpunkt in Sekunden.
    /// - Returns: `true`, wenn eine Berührung liegt und die letzte Bewegung mindestens `requiredHold` zurückliegt.
    public func isHolding(at time: TimeInterval) -> Bool {
        guard let holdTime else {
            return false
        }
        return time >= holdTime
    }

    /// Ende einer Berührung.
    ///
    /// - Parameter time: Zeitpunkt in Sekunden.
    /// - Returns: `true`, wenn der Stift zuletzt lange genug stillstand.
    public mutating func ended(time: TimeInterval) -> Bool {
        defer { anchor = nil }
        guard anchor != nil else {
            return false
        }
        return time - lastMovement >= Self.requiredHold
    }
}
