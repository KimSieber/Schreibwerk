//
//  MindSheetView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//  Geändert: 18.12.2026 (v0.3.5: Bild im Knoten, SW-37)
//  Geändert: 30.12.2026 (v0.7: keine Bildschirmtastatur bei gewähltem Knoten)
//
//  Zweck: Knotenebene der Zeichenfläche einer Mindmap. Sie liegt über der
//  Handschrift, zeigt Verbindungen, Knoten und Zähler eingeklappter Äste,
//  trägt das Eingabefeld für den Text eines Knotens und übersetzt
//  Berührungen und Tasten in Aufrufe des Modells.
//
//  - `MindNodeView`: ein Knoten, gezeichnet von `MindPainter`.
//  - `MindBadgeView`: Zähler der verborgenen Unterpunkte.
//  - `MindTextView`: Eingabefeld; fängt die Tabulatortaste ab.
//  - `MindTouchRecognizer`: Berührungen auf Knoten. Er liegt auf der
//    PencilKit-Fläche und geht allen anderen Gesten vor: Trifft eine
//    Berührung einen Knoten, wird weder gezeichnet noch verschoben;
//    trifft sie keinen, gibt er sie sofort frei.
//  - `MindSheetView`: die Ebene.
//
//  Die Ebene selbst nimmt keine Berührungen an (außer im Eingabefeld);
//  so bleibt freies Schreiben neben den Knoten möglich.
//
//  Abhängigkeiten: UIKit, SchreibwerkKern, WerkDesign (Akzentfarbe),
//  MindModel, MindPainter.
//

import SchreibwerkKern
import UIKit
import WerkDesign

/// Ansicht eines Knotens.
final class MindNodeView: UIView {
    /// Was die Ansicht zeigt.
    struct Content: Equatable {
        /// Text des Knotens.
        var text = ""
        /// Ebene des Knotens (0 = Thema).
        var depth = 0
        /// Farbe des Knotens.
        var colorHex = MindPainter.neutralHex
        /// Größe, in der die Handschrift gezeigt wird, oder `nil`.
        var inkSize: CGSize?
        /// Größe, in der das Bild gezeigt wird, oder `nil`.
        var imageSize: CGSize?
        /// `true`, wenn der Knoten gewählt ist.
        var isSelected = false
        /// `true`, wenn sich der gezogene Ast an diesen Knoten hängen lässt.
        var isTarget = false
        /// `false`, solange das Eingabefeld den Text zeigt.
        var showsText = true
    }

    /// Rand um den Knoten für die Umrandung von Auswahl und Ziel.
    static let margin: CGFloat = 6
    /// Farbe der Umrandung von Auswahl und Ziel (Akzentfarbe, helle Fassung – die Fläche ist immer hell).
    static let accent: UIColor = {
        let parts = WerkPalette.components(WerkPalette.accent.light)
        return UIColor(red: parts.red, green: parts.green, blue: parts.blue, alpha: 1)
    }()

    /// Kennung des Knotens.
    let nodeID: UUID
    /// Gezeigter Inhalt.
    private(set) var content = Content()
    /// Bild der Handschrift.
    private(set) var inkImage: UIImage?
    /// Bild des Knotens oder `nil`.
    private(set) var image: UIImage?

    /// Legt die Ansicht eines Knotens an.
    ///
    /// - Parameter nodeID: Kennung des Knotens.
    init(nodeID: UUID) {
        self.nodeID = nodeID
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        accessibilityIdentifier = "mind.node"
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Zeigt einen Inhalt; gezeichnet wird nur neu, wenn er sich geändert hat.
    ///
    /// - Parameters:
    ///   - content: Inhalt.
    ///   - inkImage: Bild der Handschrift oder `nil`.
    ///   - image: Bild des Knotens oder `nil`.
    func show(_ content: Content, inkImage: UIImage?, image: UIImage? = nil) {
        guard content != self.content || inkImage !== self.inkImage || image !== self.image else {
            return
        }
        self.content = content
        self.inkImage = inkImage
        self.image = image
        setNeedsDisplay()
    }

    /// Zeichnet den Knoten und – wenn er gewählt oder Ziel ist – die Umrandung.
    ///
    /// - Parameter rect: neu zu zeichnender Bereich.
    override func draw(_ rect: CGRect) {
        let frame = bounds.insetBy(dx: Self.margin, dy: Self.margin)
        MindPainter.drawNode(
            text: content.text, depth: content.depth, colorHex: content.colorHex, inkImage: inkImage, inkSize: content.inkSize,
            frame: frame, showsText: content.showsText, image: image, imageSize: content.imageSize
        )
        guard content.isSelected || content.isTarget else {
            return
        }
        let outline = UIBezierPath(
            roundedRect: frame.insetBy(dx: -3.5, dy: -3.5), cornerRadius: MindPainter.cornerRadius(depth: content.depth) + 3.5
        )
        if content.isTarget {
            Self.accent.withAlphaComponent(0.18).setFill()
            outline.fill()
        }
        Self.accent.setStroke()
        outline.lineWidth = content.isTarget ? 3.5 : 2.5
        outline.stroke()
    }
}

/// Zähler der verborgenen Unterpunkte an einem eingeklappten Knoten.
final class MindBadgeView: UIView {
    /// Zahl der verborgenen Knoten.
    private(set) var count = 0
    /// Farbe des Asts.
    private(set) var colorHex = MindPainter.neutralHex

    /// Legt den Zähler an.
    ///
    /// - Parameter frame: Rahmen der Ansicht.
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Zeigt eine Zahl in einer Farbe.
    ///
    /// - Parameters:
    ///   - count: Zahl der verborgenen Knoten.
    ///   - colorHex: Farbe des Asts.
    func show(count: Int, colorHex: String) {
        guard count != self.count || colorHex != self.colorHex else {
            return
        }
        self.count = count
        self.colorHex = colorHex
        setNeedsDisplay()
    }

    /// Zeichnet den Zähler.
    ///
    /// - Parameter rect: neu zu zeichnender Bereich.
    override func draw(_ rect: CGRect) {
        MindPainter.drawBadge(count: count, center: CGPoint(x: bounds.midX, y: bounds.midY), colorHex: colorHex)
    }
}

/// Eingabefeld für den Text eines Knotens.
final class MindTextView: UITextView {
    /// Wird mit der Tabulatortaste aufgerufen.
    var onTab: () -> Void = {}

    /// Die Tabulatortaste legt einen Unterpunkt an, statt zum nächsten Bedienelement zu springen.
    override var keyCommands: [UIKeyCommand]? {
        let tab = UIKeyCommand(input: "\t", modifierFlags: [], action: #selector(tabKey))
        tab.wantsPriorityOverSystemBehavior = true
        return [tab]
    }

    /// Die Tabulatortaste wurde gedrückt.
    @objc func tabKey() {
        onTab()
    }
}

/// Erkennt Berührungen auf Knoten und geht dabei allen anderen Gesten der Fläche vor.
final class MindTouchRecognizer: UIGestureRecognizer, UIGestureRecognizerDelegate {
    /// Knotenebene, an die die Berührungen gehen.
    weak var sheet: MindSheetView?
    /// Prüft, ob eine Berührung jemand anderem gehört (Textfeld oder Bild im Bearbeitungsmodus).
    var isForeign: (UITouch) -> Bool = { _ in false }
    /// Zoomstufe der Fläche – die Schwelle des Verschiebens gilt in Bildschirmpunkten.
    var zoom: () -> CGFloat = { 1 }
    /// Handballenschutz des Dokuments; eine verworfene Berührung wählt und verschiebt keinen Knoten (SW-62).
    weak var hand: HandGuard?
    /// Berührung, die verfolgt wird.
    private weak var tracked: UITouch?

    /// Legt den Erkenner an.
    ///
    /// - Parameter sheet: Knotenebene.
    init(sheet: MindSheetView) {
        self.sheet = sheet
        super.init(target: nil, action: nil)
        cancelsTouchesInView = true
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    /// Eine Berührung beginnt: Trifft sie einen Knoten, wird sie verfolgt; sonst gibt der Erkenner sie sofort frei.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        let accepted = touches.filter { hand?.accepts($0) ?? true }
        // Eine aufgelegte Hand zählt nicht mit: Der Stift bedient die Knoten auch neben ihr.
        let lying = event.allTouches?.filter { hand?.accepts($0) ?? true }.count ?? 1
        guard !accepted.isEmpty else {
            if tracked == nil {
                state = .failed
            }
            return
        }
        guard tracked == nil, accepted.count == 1, lying == 1, let touch = accepted.first, let sheet else {
            if tracked != nil {
                sheet?.touchCancelled()
            }
            tracked = nil
            state = state == .possible ? .failed : .cancelled
            return
        }
        if isForeign(touch) {
            sheet.touchMissed()
            state = .failed
        } else if sheet.touchBegan(at: touch.location(in: sheet)) {
            tracked = touch
        } else {
            state = .failed
        }
    }

    /// Die Berührung bewegt sich: Ab der Schwelle wird der Knoten verschoben.
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = tracked, touches.contains(touch), let sheet else {
            return
        }
        if sheet.touchMoved(to: touch.location(in: sheet), zoom: zoom()) {
            state = state == .possible ? .began : .changed
        }
    }

    /// Die Berührung endet: Tipp oder Ende des Verschiebens.
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = tracked, touches.contains(touch), let sheet else {
            return
        }
        tracked = nil
        sheet.touchEnded(at: touch.location(in: sheet))
        state = .ended
    }

    /// Die Berührung wurde abgebrochen.
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        tracked = nil
        sheet?.touchCancelled()
        state = state == .possible ? .failed : .cancelled
    }

    /// Vergisst die verfolgte Berührung.
    override func reset() {
        super.reset()
        tracked = nil
    }

    /// Bricht ab, was ein Finger an einem Knoten tut: Die Berührung war die Hand. Der Stift bleibt unberührt.
    func cancelFinger() {
        guard let tracked, tracked.type == .direct else {
            return
        }
        self.tracked = nil
        sheet?.touchCancelled()
        cancelCurrent()
    }

    /// Alle anderen Gesten warten, bis feststeht, dass die Berührung keinen Knoten trifft – außer dem Beobachter der Fläche, der immer mitläuft.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        !Self.isObserver(otherGestureRecognizer)
    }

    /// Prüft, ob eine Geste nur beobachtet und deshalb immer mitläuft.
    ///
    /// - Parameter recognizer: andere Geste.
    /// - Returns: `true` für die Beobachter der Fläche und des Handballenschutzes.
    private static func isObserver(_ recognizer: UIGestureRecognizer) -> Bool {
        recognizer is TouchObserver || recognizer is HandObserver || recognizer is HandBlocker
    }

    /// Der Beobachter der Fläche läuft neben diesem Erkenner mit.
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        Self.isObserver(otherGestureRecognizer)
    }
}

/// Knotenebene der Zeichenfläche einer Mindmap.
final class MindSheetView: UIView, UITextViewDelegate {
    /// Laufende Berührung auf einem Knoten.
    private struct Touch {
        /// Ort des Beginns in Flächenkoordinaten.
        let start: CGPoint
        /// Knoten unter dem Beginn.
        let nodeID: UUID?
        /// `true`, sobald die Berührung den Knoten verschiebt.
        var isDragging = false
        /// `true` für die Berührung neben den Knoten, die nur die Texteingabe beendet.
        var endsEditingOnly = false
    }

    /// Zustand der Knoten.
    private(set) var model: MindModel?
    /// Ansichten der sichtbaren Knoten.
    private(set) var nodeViews: [UUID: MindNodeView] = [:]
    /// Zähler der eingeklappten Knoten.
    private(set) var badgeViews: [UUID: MindBadgeView] = [:]
    /// Verbindungen, nach dem Kindknoten.
    private(set) var links: [UUID: CAShapeLayer] = [:]
    /// Ebene der Verbindungen; sie liegt unter den Knoten.
    private let linkLayer = CALayer()
    /// Eingabefeld, solange ein Text getippt wird.
    private(set) var editor: MindTextView?
    /// Knoten, dessen Text das Eingabefeld zeigt.
    private var editorID: UUID?
    /// Stand des Modells, den die Ebene zeigt.
    private var shownVersion = -1
    /// Auflösung, in der Knoten und Verbindungen gezeichnet werden.
    private var contentScale: CGFloat = 2
    /// Laufende Berührung.
    private var touch: Touch?
    /// `true`, wenn die letzte Berührung einen Knoten oder Zähler traf.
    private(set) var lastTouchHit = false
    /// Knoten, der zuletzt in den sichtbaren Ausschnitt geholt wurde.
    private var revealedID: UUID?
    /// Holt einen Rahmen der Fläche in den sichtbaren Ausschnitt.
    var reveal: (CGRect) -> Void = { _ in }

    /// Legt die Ebene an.
    ///
    /// - Parameter frame: Rahmen der Ansicht.
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        layer.addSublayer(linkLayer)
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Verbindet die Ebene mit dem Zustand der Knoten und zeigt ihn.
    ///
    /// - Parameter model: Zustand der Knoten.
    func attach(_ model: MindModel) {
        self.model = model
        shownVersion = -1
        refresh()
    }

    // MARK: - Berührungen und Tasten

    /// Die Ebene nimmt nur im Eingabefeld Berührungen an; alles andere erreicht die Zeichenfläche.
    ///
    /// - Parameters:
    ///   - point: Ort in der Ebene.
    ///   - event: Ereignis.
    /// - Returns: `true` im Eingabefeld.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        editor?.frame.contains(point) ?? false
    }

    /// Die Ebene nimmt Tasten an, solange ein Knoten gewählt ist.
    override var canBecomeFirstResponder: Bool {
        true
    }

    /// Leere Eingabefläche.
    private let emptyInput = UIView(frame: .zero)

    /// Statt der Bildschirmtastatur: nichts. Die Ebene nimmt bei gewähltem Knoten nur Tasten einer angeschlossenen
    /// Tastatur an; ohne dies erschiene die Bildschirmtastatur, sobald sich ein Menü öffnet (wie `LensCanvasView`).
    override var inputView: UIView? {
        emptyInput
    }

    /// Tasten bei gewähltem Knoten: Tabulator = Unterpunkt, Eingabe = Nachbarpunkt, Löschen = Knoten löschen.
    override var keyCommands: [UIKeyCommand]? {
        guard model?.selectedID != nil, editor == nil else {
            return nil
        }
        let tab = UIKeyCommand(input: "\t", modifierFlags: [], action: #selector(tabKey))
        tab.wantsPriorityOverSystemBehavior = true
        return [
            tab,
            UIKeyCommand(input: "\r", modifierFlags: [], action: #selector(returnKey)),
            UIKeyCommand(input: "\u{8}", modifierFlags: [], action: #selector(deleteKey)),
            UIKeyCommand(input: UIKeyCommand.inputDelete, modifierFlags: [], action: #selector(deleteKey))
        ]
    }

    /// Die Tabulatortaste: Unterpunkt.
    @objc func tabKey() {
        model?.tabPressed()
        refresh()
    }

    /// Die Eingabetaste: Nachbarpunkt.
    @objc func returnKey() {
        model?.returnPressed()
        refresh()
    }

    /// Die Löschtaste: gewählten Knoten löschen (mit Rückfrage, wenn er Unterpunkte hat).
    @objc func deleteKey() {
        model?.requestDelete()
        refresh()
    }

    /// Eine Berührung beginnt.
    ///
    /// Verarbeitung: Läuft eine Texteingabe, beendet die Berührung sie. Liegt
    /// sie dabei neben den Knoten, tut sie nichts weiter – sie zeichnet nicht
    /// und verschiebt die Fläche nicht, und der eben getippte Knoten bleibt
    /// gewählt: Wer neben das Eingabefeld tippt, will die Eingabe abschließen.
    ///
    /// - Parameter point: Ort in Flächenkoordinaten.
    /// - Returns: `true`, wenn die Ebene die Berührung verfolgt (Knoten, Zähler oder das Ende einer Texteingabe); im Eingabefeld und sonst daneben `false`.
    func touchBegan(at point: CGPoint) -> Bool {
        guard let model else {
            return false
        }
        if let editor, editor.frame.contains(point) {
            lastTouchHit = true
            return false
        }
        let wasEditing = model.editingID != nil
        if wasEditing {
            model.endEditing()
            refresh()
        }
        let nodeID = model.node(at: point)
        let isHit = nodeID != nil || model.badge(at: point) != nil
        lastTouchHit = isHit || wasEditing
        touch = lastTouchHit ? Touch(start: point, nodeID: nodeID, endsEditingOnly: !isHit) : nil
        return lastTouchHit
    }

    /// Eine Berührung gilt etwas anderem (einem Textfeld oder Bild): Die Texteingabe endet, die Berührung zählt nicht als Treffer.
    func touchMissed() {
        lastTouchHit = false
        touch = nil
        if model?.editingID != nil {
            model?.endEditing()
            refresh()
        }
    }

    /// Die Berührung bewegt sich.
    ///
    /// - Parameters:
    ///   - point: Ort in Flächenkoordinaten.
    ///   - zoom: Zoomstufe der Fläche.
    /// - Returns: `true`, sobald die Berührung den Knoten verschiebt.
    func touchMoved(to point: CGPoint, zoom: CGFloat) -> Bool {
        guard let model, var current = touch, let nodeID = current.nodeID else {
            return false
        }
        if !current.isDragging {
            let distance = hypot(point.x - current.start.x, point.y - current.start.y) * max(zoom, 0.0001)
            guard distance > MindModel.dragDistance else {
                return false
            }
            current.isDragging = true
            touch = current
            model.beginDrag(nodeID, at: current.start)
        }
        model.dragMoved(to: point)
        refresh()
        return true
    }

    /// Die Berührung endet: Ohne Bewegung war sie ein Tipp, sonst liegt der Knoten jetzt an seinem neuen Ort.
    ///
    /// - Parameter point: Ort in Flächenkoordinaten.
    func touchEnded(at point: CGPoint) {
        guard let model, let current = touch else {
            return
        }
        touch = nil
        if current.isDragging {
            model.dragMoved(to: point)
            model.endDrag()
        } else if !current.endsEditingOnly {
            model.tap(at: current.start)
        }
        refresh()
    }

    /// Die Berührung wurde abgebrochen: Ein gezogener Knoten kehrt zurück.
    func touchCancelled() {
        touch = nil
        model?.cancelDrag()
        refresh()
    }

    // MARK: - Anzeige

    /// Rahmen der Ansicht eines Knotens zu seinem Rahmen auf der Fläche.
    ///
    /// - Parameter frame: Rahmen des Knotens.
    /// - Returns: Rahmen mit dem Rand für die Umrandung.
    static func viewFrame(for frame: CGRect) -> CGRect {
        frame.insetBy(dx: -MindNodeView.margin, dy: -MindNodeView.margin)
    }

    /// Bringt die Ebene auf den Stand des Modells: Knoten, Verbindungen, Zähler, Eingabefeld.
    ///
    /// - Parameter force: `true` zeigt auch dann neu, wenn sich der Stand nicht geändert hat.
    func refresh(force: Bool = false) {
        guard let model, force || model.version != shownVersion else {
            return
        }
        shownVersion = model.version
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        showNodes(model)
        showLinks(model)
        showBadges(model)
        CATransaction.commit()
        syncEditor(model)
        syncFocus(model)
    }

    /// Zeigt die sichtbaren Knoten.
    ///
    /// - Parameter model: Zustand der Knoten.
    private func showNodes(_ model: MindModel) {
        let tree = model.tree
        var unused = Set(nodeViews.keys)
        for id in model.layout.order {
            guard let node = tree.node(id), let frame = model.frame(of: id) else {
                continue
            }
            unused.remove(id)
            let view = nodeViews[id] ?? makeNodeView(id)
            view.frame = Self.viewFrame(for: frame)
            view.show(
                MindNodeView.Content(
                    text: node.text, depth: tree.depth(of: id), colorHex: MindPainter.colorHex(of: id, in: tree),
                    inkSize: node.inkSize?.cgSize, imageSize: model.images[id].map { MindPainter.displaySize(of: $0) },
                    isSelected: id == model.selectedID, isTarget: id == model.drag?.targetID,
                    showsText: id != model.editingID
                ),
                inkImage: model.inkImages[id], image: model.images[id]
            )
            describe(view, node: node, model: model)
        }
        for id in unused {
            nodeViews.removeValue(forKey: id)?.removeFromSuperview()
        }
        if let drag = model.drag {
            for id in model.layout.order where drag.moved.contains(id) {
                if let view = nodeViews[id] {
                    bringSubviewToFront(view)
                }
            }
        }
    }

    /// Legt die Ansicht eines Knotens an.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: Ansicht, schon in die Ebene eingehängt.
    private func makeNodeView(_ id: UUID) -> MindNodeView {
        let view = MindNodeView(nodeID: id)
        view.contentScaleFactor = contentScale
        nodeViews[id] = view
        addSubview(view)
        return view
    }

    /// Beschreibt einen Knoten für Bedienungshilfen.
    ///
    /// - Parameters:
    ///   - view: Ansicht des Knotens.
    ///   - node: Knoten.
    ///   - model: Zustand der Knoten.
    private func describe(_ view: MindNodeView, node: MindNode, model: MindModel) {
        let text = node.trimmedText
        let hasImage = model.images[node.id] != nil
        if !text.isEmpty {
            view.accessibilityLabel = text
        } else if node.hasInk {
            view.accessibilityLabel = model.inkTexts[node.id] ?? String(localized: "Handschrift")
        } else if hasImage {
            view.accessibilityLabel = String(localized: "Bild")
        } else {
            view.accessibilityLabel = MindPainter.placeholder
        }
        let hidden = model.tree.hiddenCount(of: node.id)
        let parts = [
            hasImage && view.accessibilityLabel != String(localized: "Bild") ? String(localized: "mit Bild") : nil,
            hidden > 0 ? String(localized: "eingeklappt, \(String(hidden)) verborgen") : nil
        ].compactMap { $0 }
        view.accessibilityValue = parts.isEmpty ? nil : parts.joined(separator: ", ")
        view.accessibilityTraits = node.id == model.selectedID ? [.button, .selected] : .button
    }

    /// Zeigt die Verbindungen zwischen den sichtbaren Knoten.
    ///
    /// - Parameter model: Zustand der Knoten.
    private func showLinks(_ model: MindModel) {
        let tree = model.tree
        var unused = Set(links.keys)
        for id in model.layout.order {
            guard let parentID = tree.node(id)?.parentID, let from = model.frame(of: parentID), let to = model.frame(of: id) else {
                continue
            }
            unused.remove(id)
            let link = links[id] ?? makeLink(id)
            let depth = tree.depth(of: id)
            link.path = MindPainter.path(of: MindConnector(parentID: parentID, childID: id, from: from, to: to)).cgPath
            link.strokeColor = MindPainter.color(hex: MindPainter.colorHex(of: id, in: tree)).cgColor
            link.lineWidth = MindPainter.connectorWidth(depth: depth)
        }
        for id in unused {
            links.removeValue(forKey: id)?.removeFromSuperlayer()
        }
    }

    /// Legt die Ebene einer Verbindung an.
    ///
    /// - Parameter id: Kennung des Kindknotens.
    /// - Returns: Ebene, schon eingehängt.
    private func makeLink(_ id: UUID) -> CAShapeLayer {
        let link = CAShapeLayer()
        link.fillColor = nil
        link.lineCap = .round
        link.contentsScale = contentScale
        links[id] = link
        linkLayer.addSublayer(link)
        return link
    }

    /// Zeigt die Zähler der eingeklappten Knoten.
    ///
    /// - Parameter model: Zustand der Knoten.
    private func showBadges(_ model: MindModel) {
        let tree = model.tree
        var unused = Set(badgeViews.keys)
        let radius = MindPainter.badgeRadius
        for id in model.layout.order {
            let hidden = tree.hiddenCount(of: id)
            guard hidden > 0, let frame = model.frame(of: id) else {
                continue
            }
            unused.remove(id)
            let badge = badgeViews[id] ?? makeBadge(id)
            let center = MindPainter.badgeCenter(beside: frame, side: model.layout.sides[id] ?? .right)
            badge.frame = CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)
            badge.show(count: hidden, colorHex: MindPainter.colorHex(of: id, in: tree))
        }
        for id in unused {
            badgeViews.removeValue(forKey: id)?.removeFromSuperview()
        }
    }

    /// Legt einen Zähler an.
    ///
    /// - Parameter id: Kennung des eingeklappten Knotens.
    /// - Returns: Zähler, schon in die Ebene eingehängt.
    private func makeBadge(_ id: UUID) -> MindBadgeView {
        let badge = MindBadgeView(frame: .zero)
        badge.contentScaleFactor = contentScale
        badgeViews[id] = badge
        addSubview(badge)
        return badge
    }

    /// Zeichnet Knoten, Zähler und Verbindungen in der zur Zoomstufe passenden Auflösung.
    ///
    /// - Parameter scale: Bildpunkte je Flächenpunkt.
    func setContentScale(_ scale: CGFloat) {
        contentScale = scale
        let views: [UIView] = Array(nodeViews.values) + Array(badgeViews.values) + [editor].compactMap({ $0 })
        for view in views {
            view.contentScaleFactor = scale
        }
        for link in links.values {
            link.contentsScale = scale
        }
    }

    /// Ansichten für Bedienungshilfen: die Knoten in der Reihenfolge des Baums, beim Tippen dazu das Eingabefeld.
    var accessibleViews: [UIView] {
        let nodes = (model?.layout.order ?? []).compactMap { nodeViews[$0] as UIView? }
        return nodes + [editor].compactMap { $0 }
    }

    /// Rahmen des Knotens, dessen Text gerade getippt wird.
    var editingFrame: CGRect? {
        model?.editingID.flatMap { model?.frame(of: $0) }
    }

    // MARK: - Eingabefeld

    /// Zeigt oder entfernt das Eingabefeld passend zum Modell.
    ///
    /// - Parameter model: Zustand der Knoten.
    private func syncEditor(_ model: MindModel) {
        guard let id = model.editingID, let frame = model.frame(of: id) else {
            removeEditor()
            revealSelection(model)
            return
        }
        if editorID != id {
            removeEditor()
            let depth = model.tree.depth(of: id)
            let padding = MindPainter.padding(depth: depth)
            let field = MindTextView(frame: frame)
            field.backgroundColor = .clear
            field.isScrollEnabled = false
            field.textContainer.lineFragmentPadding = 0
            // Bild und Handschrift stehen über dem Text: Das Eingabefeld beginnt darunter.
            let above = MindPainter.textOffset(
                inkSize: model.tree.node(id)?.inkSize?.cgSize, imageSize: model.images[id].map { MindPainter.displaySize(of: $0) }
            )
            field.textContainerInset = UIEdgeInsets(
                top: padding.height + above, left: padding.width - 3, bottom: padding.height, right: padding.width - 3
            )
            field.font = MindPainter.font(depth: depth)
            field.textAlignment = .center
            let colorHex = MindPainter.colorHex(of: id, in: model.tree)
            field.textColor = depth == 0 ? MindPainter.textColor(on: colorHex) : MindPainter.textColor
            field.tintColor = depth == 0 ? MindPainter.textColor(on: colorHex) : MindNodeView.accent
            field.overrideUserInterfaceStyle = .light
            field.returnKeyType = .next
            field.text = model.draft
            field.delegate = self
            field.contentScaleFactor = contentScale
            field.accessibilityIdentifier = "mind.editor"
            field.onTab = { [weak self] in
                self?.model?.tabPressed()
                self?.refresh()
            }
            addSubview(field)
            editor = field
            editorID = id
            field.becomeFirstResponder()
            field.selectedRange = NSRange(location: (field.text as NSString).length, length: 0)
        }
        editor?.frame = frame
        reveal(frame.insetBy(dx: -24, dy: -24))
        revealedID = id
    }

    /// Entfernt das Eingabefeld.
    private func removeEditor() {
        guard let field = editor else {
            return
        }
        editor = nil
        editorID = nil
        field.delegate = nil
        field.resignFirstResponder()
        field.removeFromSuperview()
    }

    /// Holt einen neu gewählten Knoten in den sichtbaren Ausschnitt.
    ///
    /// - Parameter model: Zustand der Knoten.
    private func revealSelection(_ model: MindModel) {
        guard model.drag == nil, model.selectedID != revealedID else {
            return
        }
        revealedID = model.selectedID
        if let id = model.selectedID, let frame = model.frame(of: id) {
            reveal(frame.insetBy(dx: -24, dy: -24))
        }
    }

    /// Nimmt Tasten an, solange ein Knoten gewählt ist und kein Text getippt wird.
    ///
    /// - Parameter model: Zustand der Knoten.
    private func syncFocus(_ model: MindModel) {
        guard window != nil, editor == nil else {
            return
        }
        if model.selectedID != nil, !isFirstResponder {
            becomeFirstResponder()
        } else if model.selectedID == nil, isFirstResponder {
            resignFirstResponder()
        }
    }

    /// Der Text im Eingabefeld hat sich geändert: Der Knoten wächst mit.
    ///
    /// - Parameter textView: Eingabefeld.
    func textViewDidChange(_ textView: UITextView) {
        model?.updateDraft(textView.text)
        refresh()
    }

    /// Fängt Eingabe- und Tabulatortaste ab: Nachbarpunkt und Unterpunkt.
    ///
    /// - Parameters:
    ///   - textView: Eingabefeld.
    ///   - range: Bereich, der ersetzt wird.
    ///   - text: eingegebener Text.
    /// - Returns: `false` für die beiden Tasten, sonst `true`.
    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        if text == "\n" {
            model?.returnPressed()
            refresh()
            return false
        }
        if text == "\t" {
            model?.tabPressed()
            refresh()
            return false
        }
        return true
    }

    /// Das Eingabefeld hat die Eingabe abgegeben (Tastatur geschlossen): Der Text gilt.
    ///
    /// - Parameter textView: Eingabefeld.
    func textViewDidEndEditing(_ textView: UITextView) {
        guard textView === editor else {
            return
        }
        model?.endEditing()
        refresh()
    }
}
