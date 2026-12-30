//
//  SlipsView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.9, SW-60)
//
//  Geändert: 25.12.2026 (v0.6.1: Zeichen am Zettel mit nicht lesbarer Handschrift, keine Schreibfläche dort, SW-74)
//
//  Zweck: Notizzettel auf dem Blatt.
//  - `SlipPainter`: zeichnet einen Zettel für Vorschaubild, PDF und den
//    Schreibstreifen der Lupe.
//  - `SlipView`: ein Zettel auf dem Blatt – Papier, Klebestreifen, Bild
//    seiner Handschrift, Rahmen und Griff, solange er gewählt ist.
//  - `SlipsView`: alle Zettel der Seite mit ihren Gesten.
//  - `SlipPen`: die eine PencilKit-Fläche, mit der auf Zettel geschrieben
//    wird. Sie liegt immer auf dem Zettel, der zuletzt berührt wurde; die
//    übrigen zeigen ein Bild. So schreibt der Stift sofort, ohne den Zettel
//    vorher zu öffnen.
//
//  Berührungen: Ein Zettel liegt über dem Blatt und nimmt an, was auf ihm
//  beginnt; das Blatt bekommt davon nichts. Verschoben wird am
//  Klebestreifen mit Finger oder Stift, im Inneren mit dem Finger, solange
//  er nicht zeichnet. Ein Fingertipp wählt.
//
//  Abhängigkeiten: PencilKit, UIKit, SchreibwerkKern, SlipBoard,
//  LensStripView (LensPane), ShapeHold, HandGuard, InkMapping.
//

import PencilKit
import SchreibwerkKern
import UIKit

/// Zeichnet Notizzettel.
enum SlipPainter {
    /// Zeichnet einen Zettel in Seitenkoordinaten in den aktuellen Kontext.
    ///
    /// - Parameters:
    ///   - slip: Zettel.
    ///   - context: Kontext in Seitenkoordinaten.
    ///   - inkScale: Auflösung der Handschrift in Bildpunkten je Seitenpunkt.
    static func draw(_ slip: Slip, in context: CGContext, inkScale: CGFloat) {
        let rect = slip.note.frame.cgRect
        context.saveGState()
        context.clip(to: rect)
        context.setFillColor(InkMapping.color(hex: slip.note.color.paperHex).cgColor)
        context.fill(rect)
        context.setFillColor(InkMapping.color(hex: slip.note.color.stripHex).cgColor)
        context.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: StickyRule.stripHeight))
        if let image = image(of: slip, scale: inkScale) {
            UIGraphicsPushContext(context)
            image.draw(in: rect)
            UIGraphicsPopContext()
        }
        context.restoreGState()
        context.setStrokeColor(UIColor.black.withAlphaComponent(0.12).cgColor)
        context.setLineWidth(0.5)
        context.stroke(rect)
    }

    /// Bild der Handschrift eines Zettels in seinem ganzen Rahmen.
    ///
    /// - Parameters:
    ///   - slip: Zettel.
    ///   - scale: Bildpunkte je Seitenpunkt.
    /// - Returns: Bild mit durchsichtigem Grund oder `nil` ohne Handschrift.
    static func image(of slip: Slip, scale: CGFloat) -> UIImage? {
        guard !slip.drawing.strokes.isEmpty else {
            return nil
        }
        var image: UIImage?
        // Das Papier ist immer hell; im dunklen Modus färbte das System die Tinten sonst um.
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = slip.drawing.image(from: CGRect(x: 0, y: 0, width: slip.note.frame.width, height: slip.note.frame.height), scale: scale)
        }
        return image
    }
}

/// Ein Notizzettel auf dem Blatt.
final class SlipView: UIView {
    /// Kantenlänge des Griffs in Punkt der Anzeige.
    static let gripSize: CGFloat = 26

    /// Kennung des Zettels.
    let slipID: UUID
    /// Klebestreifen.
    let strip = UIView()
    /// Papier unter dem Streifen, auf dem geschrieben wird; es schneidet ab, was über den Rand reicht.
    let body = UIView()
    /// Bild der Handschrift.
    let inkView = UIImageView()
    /// Griff zum Ändern der Größe.
    let grip = UIImageView(image: UIImage(systemName: "arrow.up.left.and.arrow.down.right"))
    /// Zeichen auf einem Zettel, dessen Handschrift dieses Gerät nicht lesen kann (SW-74).
    let unreadableMark = UIImageView(image: UIImage(systemName: "exclamationmark.triangle"))
    /// Gezeigter Stand.
    private(set) var slip: Slip
    /// Bildpunkte je Seitenpunkt, mit denen die Handschrift gezeichnet ist.
    private var drawnScale: CGFloat = 0
    /// `true`, solange die Schreibfläche auf dem Zettel liegt und die Handschrift selbst zeigt.
    var hasPen = false {
        didSet { inkView.isHidden = hasPen }
    }

    /// `true`, solange der Zettel gewählt ist.
    var isSelected = false {
        didSet {
            layer.borderWidth = isSelected ? 2 : 0.5
            layer.borderColor = (isSelected ? tintColor : UIColor.black.withAlphaComponent(0.12)).cgColor
            grip.isHidden = !isSelected
        }
    }

    /// Legt die Ansicht an.
    ///
    /// - Parameter slip: Zettel.
    init(slip: Slip) {
        slipID = slip.id
        self.slip = slip
        super.init(frame: .zero)
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.22
        layer.shadowRadius = 4
        layer.shadowOffset = CGSize(width: 0, height: 2)
        body.clipsToBounds = true
        addSubview(body)
        body.addSubview(inkView)
        unreadableMark.tintColor = UIColor.black.withAlphaComponent(0.45)
        unreadableMark.contentMode = .center
        unreadableMark.isHidden = true
        body.addSubview(unreadableMark)
        addSubview(strip)
        grip.tintColor = .white
        grip.backgroundColor = tintColor
        grip.contentMode = .center
        grip.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        grip.layer.cornerRadius = Self.gripSize / 2
        grip.isUserInteractionEnabled = true
        grip.isAccessibilityElement = true
        grip.accessibilityIdentifier = "slip.grip"
        grip.accessibilityLabel = String(localized: "Größe ändern")
        addSubview(grip)
        strip.isAccessibilityElement = true
        strip.accessibilityIdentifier = "slip.strip"
        strip.accessibilityTraits = .button
        body.isAccessibilityElement = true
        body.accessibilityIdentifier = "slip"
        body.accessibilityTraits = .image
        isSelected = false
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Zeigt einen Stand zur aktuellen Zoomstufe des Blatts.
    ///
    /// - Parameters:
    ///   - slip: Zettel.
    ///   - zoom: Bildschirmpunkte je Seitenpunkt.
    ///   - inkScale: Bildpunkte je Seitenpunkt für die Handschrift; `nil` behält das vorhandene Bild (während gezoomt wird).
    func show(_ slip: Slip, zoom: CGFloat, inkScale: CGFloat?) {
        let isInkChanged = !DrawingMerger.isSame(slip.drawing, self.slip.drawing) || slip.note.frame.width != self.slip.note.frame.width
            || slip.note.frame.height != self.slip.note.frame.height
        self.slip = slip
        backgroundColor = InkMapping.color(hex: slip.note.color.paperHex)
        strip.backgroundColor = InkMapping.color(hex: slip.note.color.stripHex)
        let rect = slip.note.frame.cgRect
        frame = CGRect(x: rect.minX * zoom, y: rect.minY * zoom, width: rect.width * zoom, height: rect.height * zoom)
        let stripHeight = StickyRule.stripHeight * zoom
        strip.frame = CGRect(x: 0, y: 0, width: bounds.width, height: stripHeight)
        body.frame = CGRect(x: 0, y: stripHeight, width: bounds.width, height: max(bounds.height - stripHeight, 0))
        inkView.frame = CGRect(x: 0, y: -stripHeight, width: bounds.width, height: bounds.height)
        grip.frame = CGRect(x: bounds.maxX - Self.gripSize * 0.7, y: bounds.maxY - Self.gripSize * 0.7, width: Self.gripSize, height: Self.gripSize)
        layer.shadowPath = UIBezierPath(rect: bounds).cgPath
        let scale = inkScale ?? drawnScale
        if isInkChanged || scale != drawnScale || (inkView.image == nil && !slip.drawing.strokes.isEmpty) {
            drawnScale = scale
            inkView.image = scale > 0 ? SlipPainter.image(of: slip, scale: scale) : nil
        }
        unreadableMark.isHidden = !slip.isInkUnreadable
        unreadableMark.frame = CGRect(x: 4, y: 4, width: 24, height: 24)
        let name = String(localized: "Notizzettel, \(slip.note.color.displayName)")
        strip.accessibilityLabel = name
        body.accessibilityLabel = name
        body.accessibilityValue = slip.isInkUnreadable ? String(localized: "Handschrift auf diesem Gerät nicht lesbar") : nil
    }

    /// Der Griff ragt über die Ecke und ist trotzdem zu fassen.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.contains(point) || isOnGrip(point)
    }

    /// Prüft, ob eine Stelle auf dem Griff liegt.
    ///
    /// - Parameter point: Stelle in der Ansicht.
    /// - Returns: `true` auf dem Griff eines gewählten Zettels und knapp daneben.
    func isOnGrip(_ point: CGPoint) -> Bool {
        isSelected && grip.frame.insetBy(dx: -8, dy: -8).contains(point)
    }
}

/// Alle Notizzettel einer Seite; liegt in den Inhaltskoordinaten der PencilKit-Fläche über Blatt und Handschrift.
final class SlipsView: UIView, UIGestureRecognizerDelegate {
    /// Zustand der Zettel.
    private(set) weak var board: SlipBoard?
    /// Schreibfläche für den Zettel, der zuletzt berührt wurde.
    let pen = SlipPen()
    /// Ansichten nach Kennung.
    private(set) var views: [UUID: SlipView] = [:]
    /// Größe der Seite.
    private(set) var pageSize = CGSize.zero
    /// Zoomstufe des Blatts.
    private var zoom: CGFloat = 1
    /// Auflösung der Handschrift in Bildpunkten je Seitenpunkt.
    private var inkScale: CGFloat = 2
    /// Handballenschutz des Dokuments.
    weak var hand: HandGuard?
    /// Prüft, ob an einer Stelle etwas liegt, das vorgeht (Zeichen eines Auftrags).
    var isForeign: ((CGPoint) -> Bool)?
    /// Ein langer Druck auf einen Zettel, auf dem geschrieben werden darf (SW-89). Ort in dieser Ansicht.
    var onLongPress: ((CGPoint) -> Void)?
    /// Fingertipp.
    let tapRecognizer = UITapGestureRecognizer()
    /// Ziehen im Inneren, nur mit dem Finger.
    let bodyRecognizer = UIPanGestureRecognizer()
    /// Ziehen am Klebestreifen oder am Griff, mit Finger oder Stift.
    let edgeRecognizer = UIPanGestureRecognizer()
    /// `true`, wenn mit dem Stift auf Zettel geschrieben werden darf: Stift oder Radierer gewählt, nicht auf dem iPhone.
    private var canWrite = false
    /// `true`, wenn auch der Finger schreibt.
    private var fingerWrites = false
    /// Laufendes Ziehen: Zettel, Rahmen beim Beginn, Größe statt Lage.
    private(set) var drag: (id: UUID, start: PageFrame, isResizing: Bool)?
    /// Rahmen, der während des Ziehens gezeigt wird.
    private var draggedFrame: PageFrame?
    /// Stelle, an der die Berührung aufsetzte.
    private var grabPoint = CGPoint.zero

    /// Legt die Ansicht an.
    ///
    /// - Parameter frame: Rahmen.
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        let finger = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
        tapRecognizer.allowedTouchTypes = finger
        tapRecognizer.addTarget(self, action: #selector(handleTap(_:)))
        bodyRecognizer.allowedTouchTypes = finger
        for recognizer in [bodyRecognizer, edgeRecognizer] {
            recognizer.maximumNumberOfTouches = 1
            recognizer.addTarget(self, action: #selector(handlePan(_:)))
        }
        for recognizer in [tapRecognizer, bodyRecognizer, edgeRecognizer] {
            recognizer.delegate = self
            addGestureRecognizer(recognizer)
        }
        pen.onChange = { [weak self] drawing, id in
            self?.board?.setDrawing(drawing, of: id)
        }
        pen.onBegin = { [weak self] in
            self?.board?.select(nil)
        }
        pen.onLongPress = { [weak self] point in
            guard let self else {
                return
            }
            // Der Finger, der gedrückt hat, soll den Zettel danach weder verschieben noch wählen.
            [self.tapRecognizer, self.bodyRecognizer].forEach { $0.cancelCurrent() }
            self.cancelDrag()
            self.onLongPress?(self.convert(point, from: self.pen.pane.canvas))
        }
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// `true`, solange auf einem Zettel geschrieben oder an ihm gezogen wird.
    var isBusy: Bool {
        pen.isBusy || drag != nil
    }

    // MARK: - Anzeigen

    /// Zeigt die Zettel einer Seite.
    ///
    /// - Parameters:
    ///   - board: Zustand der Zettel.
    ///   - pageSize: Größe der Seite.
    func show(_ board: SlipBoard, pageSize: CGSize) {
        self.board = board
        self.pageSize = pageSize
        let wanted = Set(board.items.map(\.id))
        for (id, view) in views where !wanted.contains(id) {
            if pen.slipID == id {
                pen.leave()
            }
            view.removeFromSuperview()
            views[id] = nil
        }
        if let drag, !wanted.contains(drag.id) {
            cancelDrag()
        }
        for slip in board.items {
            let view = views[slip.id] ?? SlipView(slip: slip)
            if views[slip.id] == nil {
                views[slip.id] = view
            }
            addSubview(view)
            view.isSelected = slip.id == board.selectedID
        }
        if let id = board.selectedID, let view = views[id] {
            // Der gewählte Zettel liegt oben, damit sein Griff frei ist.
            bringSubviewToFront(view)
        }
        layoutSlips(refreshesInk: true)
        if let id = pen.slipID, let slip = board.item(id), !pen.isBusy {
            if slip.isInkUnreadable {
                // Die Handschrift ist inzwischen nicht mehr lesbar: Die Schreibfläche verlässt den Zettel (SW-74).
                pen.leave()
            } else {
                pen.show(slip)
            }
        }
    }

    /// Passt die Zettel an Zoomstufe und Auflösung des Blatts an.
    ///
    /// - Parameters:
    ///   - zoom: Bildschirmpunkte je Seitenpunkt.
    ///   - inkScale: Bildpunkte je Seitenpunkt; `nil`, solange gezoomt wird.
    func layout(zoom: CGFloat, inkScale: CGFloat?) {
        self.zoom = zoom
        if let inkScale {
            self.inkScale = inkScale
        }
        layoutSlips(refreshesInk: inkScale != nil)
    }

    /// Setzt Rahmen und Bilder aller Zettel.
    ///
    /// - Parameter refreshesInk: `true` zeichnet die Handschrift in der Auflösung des Blatts neu, wo sie nicht passt.
    private func layoutSlips(refreshesInk: Bool) {
        for slip in board?.items ?? [] {
            guard let view = views[slip.id] else {
                continue
            }
            var shown = slip
            if drag?.id == slip.id, let draggedFrame {
                shown.note.frame = draggedFrame
            }
            view.show(shown, zoom: zoom, inkScale: refreshesInk ? inkScale : nil)
            if pen.slipID == slip.id {
                pen.layout(shown, zoom: zoom)
            }
        }
    }

    /// Setzt Werkzeug und Eingabeart.
    ///
    /// - Parameters:
    ///   - state: Zustand der Stiftleiste.
    ///   - isReadOnly: `true` auf dem iPhone: nicht schreiben.
    func apply(_ state: ToolboxState, isReadOnly: Bool) {
        canWrite = !isReadOnly && (state.activeTool == .pen || state.activeTool == .eraser)
        fingerWrites = canWrite && state.isFingerDrawingOn
        pen.apply(state)
        if !canWrite {
            pen.leave()
        }
    }

    // MARK: - Berührungen

    /// Zettel an einer Stelle, der oberste zuerst.
    ///
    /// - Parameter point: Stelle in der Ansicht.
    /// - Returns: Ansicht des Zettels oder `nil`.
    func slipView(at point: CGPoint) -> SlipView? {
        subviews.reversed().compactMap { $0 as? SlipView }.first { $0.point(inside: convert(point, to: $0), with: nil) }
    }

    /// Prüft, ob an einer Stelle der Seite ein Zettel liegt.
    ///
    /// - Parameter point: Stelle in Seitenkoordinaten.
    /// - Returns: `true`, wenn dort einer liegt.
    func covers(_ point: CGPoint) -> Bool {
        board?.items.contains { $0.note.frame.cgRect.contains(point) } ?? false
    }

    /// Nimmt nur Berührungen auf Zetteln an; die übrigen gehören dem Blatt.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        slipView(at: point) != nil
    }

    /// Legt die Schreibfläche auf den berührten Zettel und gibt ihr die Berührung.
    ///
    /// Ob Finger oder Stift aufsetzt, steht hier noch nicht verlässlich fest. Die Schreibfläche bekommt deshalb jede
    /// Berührung im Inneren; ob sie schreibt, entscheidet PencilKit nach der Eingabeart, und ob sie zieht oder tippt,
    /// die Gesten dieser Ansicht, die nur Finger bekommen.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let view = slipView(at: point) else {
            return nil
        }
        let inside = convert(point, to: view)
        // Ein Zettel, dessen Handschrift dieses Gerät nicht lesen kann, bekommt die Schreibfläche nicht (SW-74).
        guard
            canWrite, !view.isOnGrip(inside), view.body.frame.contains(inside), let slip = board?.item(view.slipID), !slip.isInkUnreadable
        else {
            return view
        }
        if pen.slipID != view.slipID, !pen.isBusy {
            pen.enter(view, slip: slip, zoom: zoom)
        }
        guard pen.slipID == view.slipID else {
            return view
        }
        let canvas = pen.pane.canvas
        return canvas.hitTest(convert(point, to: canvas), with: event) ?? canvas
    }

    /// Verteilt Berührungen: am Streifen und am Griff zieht jede, im Inneren nur der Finger, der nicht schreibt; der Tipp gilt überall.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard hand?.accepts(touch) ?? true else {
            return false
        }
        return receives(gestureRecognizer, at: touch.location(in: self))
    }

    /// Entscheidet, ob eine Geste eine Berührung an einer Stelle bekommt.
    ///
    /// - Parameters:
    ///   - recognizer: Tipp, Ziehen im Inneren oder Ziehen am Rand.
    ///   - point: Stelle in der Ansicht.
    /// - Returns: `true`, wenn sie sie bekommt.
    func receives(_ recognizer: UIGestureRecognizer, at point: CGPoint) -> Bool {
        guard let view = slipView(at: point), isForeign?(point) != true else {
            return false
        }
        if drag == nil {
            grabPoint = point
        }
        let inside = convert(point, to: view)
        let isEdge = view.isOnGrip(inside) || view.strip.frame.contains(inside)
        switch recognizer {
        case tapRecognizer: return isEdge || !fingerWrites
        case edgeRecognizer: return isEdge
        default: return !isEdge && !fingerWrites
        }
    }

    /// Ein Fingertipp wählt den Zettel; ein zweiter hebt die Auswahl auf.
    ///
    /// - Parameter recognizer: Tippgeste.
    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        tap(at: recognizer.location(in: self))
    }

    /// Verarbeitet einen Fingertipp.
    ///
    /// - Parameter point: Stelle in der Ansicht.
    func tap(at point: CGPoint) {
        guard let view = slipView(at: point) else {
            return
        }
        board?.select(board?.selectedID == view.slipID ? nil : view.slipID)
    }

    /// Verfolgt das Ziehen an einem Zettel.
    ///
    /// - Parameter recognizer: Ziehgeste.
    @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
        // Gerechnet ab dem Aufsetzen: Der Weg bis zum Beginn der Geste fehlte sonst, und der Zettel hinge dem Finger nach.
        let point = recognizer.location(in: self)
        pan(recognizer.state, from: grabPoint, translation: CGPoint(x: point.x - grabPoint.x, y: point.y - grabPoint.y))
    }

    /// Verarbeitet einen Abschnitt des Ziehens: am Griff ändert es die Größe, sonst die Lage. Gemeldet wird beim Loslassen.
    ///
    /// - Parameters:
    ///   - state: Abschnitt der Geste.
    ///   - point: Stelle, an der die Berührung aufsetzte.
    ///   - translation: Weg seit dem Beginn in Punkt der Anzeige.
    func pan(_ state: UIGestureRecognizer.State, from point: CGPoint, translation: CGPoint) {
        if state == .began, let view = slipView(at: point), let slip = board?.item(view.slipID) {
            drag = (slip.id, slip.note.frame, view.isOnGrip(convert(point, to: view)))
            draggedFrame = slip.note.frame
            bringSubviewToFront(view)
        }
        guard let drag else {
            return
        }
        let way = CGPoint(x: translation.x / zoom, y: translation.y / zoom), page = PageSize(pageSize)
        let moved = drag.isResizing ? StickyRule.resized(drag.start, by: way, on: page) : StickyRule.moved(drag.start, by: way, on: page)
        switch state {
        case .began, .changed:
            draggedFrame = moved
            layoutSlips(refreshesInk: false)
        case .ended:
            self.drag = nil
            draggedFrame = nil
            board?.update(drag.id) { $0.frame = moved }
            layoutSlips(refreshesInk: true)
        default:
            cancelDrag()
        }
    }

    /// Bricht laufendes Ziehen ab; der Zettel kehrt an seine Stelle zurück.
    func cancelDrag() {
        guard drag != nil else {
            return
        }
        drag = nil
        draggedFrame = nil
        layoutSlips(refreshesInk: true)
    }

    // MARK: - Bedienungshilfen

    /// Ansichten, die den Bedienungshilfen genannt werden: je Zettel Papier und Streifen, am gewählten der Griff.
    var accessibleViews: [UIView] {
        subviews.compactMap { $0 as? SlipView }.flatMap { view -> [UIView] in
            view.strip.accessibilityCustomActions = actions(for: view.slipID)
            return [view.body, view.strip] + (view.isSelected ? [view.grip] : [])
        }
    }

    /// Aktionen der Bedienungshilfen zum Wählen und Verschieben.
    ///
    /// - Parameter id: Kennung des Zettels.
    /// - Returns: Aktionen.
    private func actions(for id: UUID) -> [UIAccessibilityCustomAction] {
        let moves: [(String, CGPoint)] = [
            (String(localized: "Nach oben verschieben"), CGPoint(x: 0, y: -24)), (String(localized: "Nach unten verschieben"), CGPoint(x: 0, y: 24)),
            (String(localized: "Nach links verschieben"), CGPoint(x: -24, y: 0)), (String(localized: "Nach rechts verschieben"), CGPoint(x: 24, y: 0)),
        ]
        return moves.map { name, way in
            UIAccessibilityCustomAction(name: name) { [weak self] _ in
                self?.nudge(id, by: way) ?? false
            }
        }
    }

    /// Verschiebt einen Zettel um einen Schritt.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - way: Weg in Seitenpunkten.
    /// - Returns: `true`, wenn es den Zettel gibt.
    @discardableResult
    func nudge(_ id: UUID, by way: CGPoint) -> Bool {
        guard board?.item(id) != nil else {
            return false
        }
        let page = PageSize(pageSize)
        board?.update(id) { $0.frame = StickyRule.moved($0.frame, by: way, on: page) }
        return true
    }
}

/// Schreibfläche für Notizzettel: eine einzige für alle.
final class SlipPen: NSObject, PKCanvasViewDelegate {
    /// PencilKit-Fläche mit Beobachter und Formenerkennung, wie im Schreibstreifen der Lupe.
    let pane = LensPane(frame: .zero)
    /// Zettel, auf dem die Fläche liegt.
    private(set) var slipID: UUID?
    /// Größe dieses Zettels in Seitenpunkten.
    private var size = CGSize.zero
    /// Handschrift, die die Fläche zeigt.
    private var shown = PKDrawing()
    /// Ansicht des Zettels.
    private weak var view: SlipView?
    /// Formenerkennung eingeschaltet.
    private var isShapeAssistOn = true
    /// Handschrift eines Zettels hat sich geändert.
    var onChange: ((PKDrawing, UUID) -> Void)?
    /// Auf einem Zettel beginnt ein Strich.
    var onBegin: (() -> Void)?
    /// Ein langer Druck auf den Zettel; der begonnene Strich ist verworfen. Ort in der PencilKit-Fläche des Zettels.
    var onLongPress: ((CGPoint) -> Void)?
    /// Handballenschutz des Dokuments.
    weak var hand: HandGuard? {
        didSet { pane.observer.hand = hand }
    }

    /// Legt die Fläche an.
    override init() {
        super.init()
        pane.backgroundColor = .clear
        pane.underlay.isHidden = true
        pane.canvas.delegate = self
        pane.canvas.accessibilityIdentifier = "slip.canvas"
        pane.shapeHold.isAllowed = { [weak self] in
            self?.pane.isUsingTool == true && self?.isShapeAssistOn == true && self?.pane.touch.didLongPress == false
        }
        pane.touch.canLongPress = { [weak self] _ in
            self?.slipID != nil
        }
        pane.touch.onLongPress = { [weak self] point in
            self?.onLongPress?(point)
        }
        pane.shapeHold.onCommit = { [weak self] original, shape in
            self?.commitShape(original: original, shape: shape)
        }
        pane.observer.handler = { [weak self] phase, point, time in
            self?.pane.touch.track(phase, at: point, time: time)
        }
    }

    /// `true`, solange auf einem Zettel geschrieben oder radiert wird.
    var isBusy: Bool {
        pane.isUsingTool
    }

    /// Setzt Werkzeug und Eingabeart.
    ///
    /// - Parameter state: Zustand der Stiftleiste.
    func apply(_ state: ToolboxState) {
        pane.canvas.tool = InkMapping.tool(for: state)
        pane.canvas.drawingPolicy = state.isFingerDrawingOn ? .anyInput : .pencilOnly
        isShapeAssistOn = state.isShapeAssistOn
    }

    /// Legt die Fläche auf einen Zettel.
    ///
    /// - Parameters:
    ///   - view: Ansicht des Zettels.
    ///   - slip: Zettel.
    ///   - zoom: Zoomstufe des Blatts.
    func enter(_ view: SlipView, slip: Slip, zoom: CGFloat) {
        leave()
        self.view = view
        slipID = slip.id
        view.body.addSubview(pane)
        layout(slip, zoom: zoom)
        shown = slip.drawing
        // Neu aufgebaut: Die Fläche hat zuvor auf einem anderen Zettel geschrieben (SW-47).
        pane.setDrawing(slip.drawing)
        view.hasPen = true
    }

    /// Nimmt die Fläche vom Zettel; er zeigt wieder ein Bild seiner Handschrift.
    func leave() {
        guard slipID != nil else {
            return
        }
        slipID = nil
        view?.hasPen = false
        view = nil
        pane.isUsingTool = false
        pane.removeFromSuperview()
    }

    /// Passt die Fläche an Größe und Zoomstufe an.
    ///
    /// - Parameters:
    ///   - slip: Zettel, wie er gezeigt wird.
    ///   - zoom: Zoomstufe des Blatts.
    func layout(_ slip: Slip, zoom: CGFloat) {
        guard let view, slip.id == slipID else {
            return
        }
        size = CGSize(width: slip.note.frame.width, height: slip.note.frame.height)
        pane.frame = view.body.bounds
        let window = CGRect(x: 0, y: StickyRule.stripHeight, width: size.width, height: size.height - StickyRule.stripHeight)
        if pane.shownWindow != window || pane.stripSize != view.body.bounds.size {
            pane.show(window: window, pageSize: size, stripSize: view.body.bounds.size)
        }
    }

    /// Zeigt eine Handschrift, die nicht von dieser Fläche stammt (Rückgängig, anderes Gerät).
    ///
    /// - Parameter slip: Zettel.
    func show(_ slip: Slip) {
        guard slip.id == slipID, !DrawingMerger.isSame(slip.drawing, shown) else {
            return
        }
        shown = slip.drawing
        pane.setDrawing(slip.drawing)
    }

    // MARK: - Eingabe

    /// PencilKit beginnt, ein Werkzeug zu führen.
    func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) {
        pane.isUsingTool = true
        WritingActivity.shared.note()
        onBegin?()
    }

    /// PencilKit hat das Werkzeug abgesetzt: Eine währenddessen entstandene Änderung wird jetzt übernommen.
    func canvasViewDidEndUsingTool(_ canvasView: PKCanvasView) {
        pane.isUsingTool = false
        WritingActivity.shared.note()
        if pane.hasPendingChange {
            forward()
        }
    }

    /// Eine Geste des Nutzers – ein Strich, ein Zug mit dem Radierer – wird ein Schritt für „Rückgängig“.
    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        guard !pane.isSettingDrawing else {
            return
        }
        if pane.isUsingTool {
            pane.hasPendingChange = true
        } else {
            forward()
        }
    }

    /// Übernimmt die geänderte Handschrift; ein neuer Strich endet am Rand des Zettels.
    private func forward() {
        let change = pane.takeChange()
        let held = pane.touch.takeHold()
        guard let slipID else {
            return
        }
        var drawing = change.drawing
        if change.added != nil, let last = drawing.strokes.last {
            let cut = Self.cut(last, to: size)
            if let cut {
                drawing.strokes[drawing.strokes.count - 1] = cut
            }
            shown = drawing
            onChange?(drawing, slipID)
            // Ruhte der Stift am Strichende, ohne dass die Form schon am Stift entstand, wird sie jetzt erkannt.
            if held, isShapeAssistOn, pane.canvas.tool is PKInkingTool, let shaped = ShapeAssist.replacingLastStroke(in: drawing) {
                shown = shaped
                onChange?(shaped, slipID)
                pane.setDrawing(shaped)
            } else if cut != nil {
                pane.setDrawing(drawing)
            }
            return
        }
        shown = drawing
        onChange?(drawing, slipID)
    }

    /// Übernimmt eine Form, die noch vor dem Abheben entstanden ist: erst der Originalstrich, dann die Form – zwei Schritte.
    ///
    /// - Parameters:
    ///   - original: Originalstrich.
    ///   - shape: Striche der Form.
    private func commitShape(original: PKStroke, shape: [PKStroke]) {
        guard let slipID, !shape.isEmpty else {
            return
        }
        var withOriginal = shown, withShape = shown
        withOriginal.strokes.append(Self.cut(original, to: size) ?? original)
        withShape.strokes.append(contentsOf: shape)
        onChange?(withOriginal, slipID)
        shown = withShape
        onChange?(withShape, slipID)
        pane.setDrawing(withShape)
    }

    /// Kürzt einen Strich, der über den Rand des Zettels hinausführt.
    ///
    /// - Parameters:
    ///   - stroke: Strich in Koordinaten des Zettels.
    ///   - size: Größe des Zettels.
    /// - Returns: gekürzter Strich; `nil`, wenn er ganz auf dem Zettel liegt.
    static func cut(_ stroke: PKStroke, to size: CGSize) -> PKStroke? {
        let points = stroke.path.map { $0.location.applying(stroke.transform) }
        let count = StickyRule.pointsInside(points, size: size)
        guard count < points.count, count > 0 else {
            return nil
        }
        let path = PKStrokePath(controlPoints: Array(stroke.path.prefix(count)), creationDate: stroke.path.creationDate)
        return PKStroke(ink: stroke.ink, path: path, transform: stroke.transform, mask: stroke.mask)
    }
}
