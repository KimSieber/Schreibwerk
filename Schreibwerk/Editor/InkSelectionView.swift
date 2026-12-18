//
//  InkSelectionView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.4)
//
//  Zweck: Ansichten der eigenen Auswahl von Handschrift (SW-39) – der
//  Rahmen mit vier Eckgriffen um die ausgewählten Striche, die kleine
//  Leiste mit den Handlungen (Duplizieren, Kopieren, Ausschneiden,
//  Löschen, Einfügen) und die Auswahllinie, solange sie gezeichnet wird.
//
//  Der Rahmen liegt wie der Rahmen der Lupe als Unteransicht auf der
//  PencilKit-Fläche und behält seine Griffgröße bei jeder Zoomstufe.
//  Während des Ziehens zeigt er ein Bild der Auswahl, das mitwandert und
//  mitwächst; die Striche selbst werden erst am Ende geändert.
//
//  Abgrenzung: Die Ansichten melden nur Gesten und Tipps. Was dabei mit
//  den Strichen geschieht, entscheidet `InkSelectionController`; die
//  Geometrie rechnet der Kern (`SelectionFrame`).
//
//  Abhängigkeiten: UIKit, SchreibwerkKern.
//

import SchreibwerkKern
import UIKit

/// Rahmen um die ausgewählten Striche.
final class InkSelectionFrameView: UIView {
    /// Breite des Streifens um die Rahmenlinie, in dem Griffe und Rahmen noch gegriffen werden, in Punkt.
    static let band: CGFloat = 16
    /// Durchmesser eines gezeichneten Griffs in Punkt.
    static let handleSize: CGFloat = 14
    /// Abstand von einer Ecke, bis zu dem der Griff als getroffen gilt, in Punkt.
    static let handleReach: CGFloat = 22
    /// Strichstärke der Rahmenlinie in Punkt.
    static let lineWidth: CGFloat = 1.5

    /// Art, wie die Auswahl gerade gezogen wird.
    enum DragMode: Equatable {
        /// Verschieben.
        case move
        /// Größe ändern an einer Ecke.
        case resize(SelectionCorner)
    }

    /// Wird beim Ziehen aufgerufen: Art, zurückgelegter Weg in der übergeordneten Ansicht, Abschnitt der Geste.
    var onDrag: ((DragMode, CGPoint, UIGestureRecognizer.State) -> Void)?
    /// Wird von den Bedienungshilfen aufgerufen: `1` vergrößert, `-1` verkleinert die Auswahl.
    var onAdjust: ((Int) -> Void)?
    /// Wird für eine Handlung der Tastatur aufgerufen (Kopieren, Ausschneiden, Einfügen, Löschen, Duplizieren).
    var onAction: ((InkSelectionBar.Action) -> Void)?
    /// Geste zum Ziehen.
    let panRecognizer = UIPanGestureRecognizer()
    /// Bild der Auswahl, solange gezogen wird.
    let preview = UIImageView()
    /// Art der laufenden Geste.
    private(set) var dragMode: DragMode?
    /// Stelle, an der die laufende Berührung aufgesetzt hat.
    private var touchDown: TouchDown?

    /// Stelle des Aufsetzens in der Ansicht selbst und in der übergeordneten Ansicht.
    private struct TouchDown {
        /// Stelle in der Ansicht.
        let local: CGPoint
        /// Stelle in der übergeordneten Ansicht.
        let outer: CGPoint
    }

    /// Legt den Rahmen an.
    ///
    /// - Parameter frame: Rahmen der Ansicht; er ist um `band` größer als die Rahmenlinie.
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
        preview.contentMode = .scaleToFill
        preview.isHidden = true
        addSubview(preview)
        panRecognizer.addTarget(self, action: #selector(handlePan(_:)))
        panRecognizer.maximumNumberOfTouches = 1
        addGestureRecognizer(panRecognizer)
        isAccessibilityElement = true
        accessibilityIdentifier = "selection.frame"
        accessibilityLabel = String(localized: "Auswahl")
        accessibilityTraits = .adjustable
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Rahmenlinie in den Koordinaten der Ansicht.
    var borderRect: CGRect {
        bounds.insetBy(dx: Self.band, dy: Self.band)
    }

    /// Hält das Bild der Auswahl deckungsgleich mit der Rahmenlinie.
    override func layoutSubviews() {
        super.layoutSubviews()
        preview.frame = borderRect
    }

    /// Art, wie die Auswahl an einer Stelle gegriffen wird.
    ///
    /// Verarbeitung: Jede Ecke hat ein Feld, in dem die Größe geändert
    /// wird. Nach außen reicht es durch den ganzen Streifen um den Rahmen,
    /// nach innen so weit wie der Griff – je Richtung aber höchstens ein
    /// Drittel der Seite. So bleibt in der Mitte jeder Seite Platz zum
    /// Verschieben, auch bei einer kleinen oder flachen Auswahl (ein
    /// Punkt, ein gerader Strich), und die Ecke selbst ändert immer die
    /// Größe.
    ///
    /// - Parameter point: Stelle in der Ansicht.
    /// - Returns: Größe ändern an einem Eckgriff, sonst Verschieben; `nil` außerhalb.
    func mode(at point: CGPoint) -> DragMode? {
        guard bounds.contains(point) else {
            return nil
        }
        let border = borderRect
        let isLeft = point.x < border.midX
        let isTop = point.y < border.midY
        let corner: SelectionCorner = isTop ? (isLeft ? .topLeft : .topRight) : (isLeft ? .bottomLeft : .bottomRight)
        // Abstand von der Ecke nach innen; null oder kleiner heißt: auf der Kante oder außerhalb davon.
        let inwardX = isLeft ? point.x - border.minX : border.maxX - point.x
        let inwardY = isTop ? point.y - border.minY : border.maxY - point.y
        let reachX = min(Self.handleReach, border.width / 3)
        let reachY = min(Self.handleReach, border.height / 3)
        return inwardX <= reachX && inwardY <= reachY ? .resize(corner) : .move
    }

    /// Nimmt Berührungen im Rahmen und auf den Griffen an.
    ///
    /// - Parameters:
    ///   - point: Stelle in der Ansicht.
    ///   - event: Ereignis.
    /// - Returns: `true` im Rahmen samt Streifen.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        !isHidden && mode(at: point) != nil
    }

    /// Lässt auf dem Rahmen nur das eigene Ziehen zu: Hier wird weder gezeichnet noch die Fläche verschoben oder eine Auswahllinie begonnen.
    ///
    /// - Parameter gestureRecognizer: Geste, die beginnen will.
    /// - Returns: `true` nur für die Geste des Rahmens.
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        gestureRecognizer === panRecognizer
    }

    /// Zeichnet Rahmenlinie und Griffe.
    ///
    /// - Parameter rect: neu zu zeichnender Bereich.
    override func draw(_ rect: CGRect) {
        let border = borderRect
        guard border.width > 0, border.height > 0 else {
            return
        }
        tintColor.setStroke()
        let line = UIBezierPath(rect: border)
        line.lineWidth = Self.lineWidth
        line.setLineDash([6, 4], count: 2, phase: 0)
        line.stroke()
        let frame = SelectionFrame(rect: border)
        for corner in SelectionCorner.allCases {
            let center = frame.point(corner)
            let half = Self.handleSize / 2
            let handle = UIBezierPath(ovalIn: CGRect(x: center.x - half, y: center.y - half, width: Self.handleSize, height: Self.handleSize))
            UIColor.white.setFill()
            handle.fill()
            handle.lineWidth = Self.lineWidth
            handle.stroke()
        }
    }

    /// Zeichnet den Rahmen neu, wenn sich die Akzentfarbe ändert.
    override func tintColorDidChange() {
        super.tintColorDidChange()
        setNeedsDisplay()
    }

    /// Verfolgt das Ziehen mit Finger oder Stift.
    ///
    /// - Parameter recognizer: Geste.
    @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
        // Der Weg zählt ab dem Aufsetzen, nicht ab dem Erkennen der Geste: Sonst bliebe die Auswahl um das Stück
        // hinter dem Finger zurück, das er bis zum Erkennen schon zurückgelegt hat.
        let now = recognizer.location(in: superview)
        let start = touchDown ?? TouchDown(local: recognizer.location(in: self), outer: now)
        if recognizer.state == .began {
            touchDown = start
        }
        drag(at: start.local, translation: CGPoint(x: now.x - start.outer.x, y: now.y - start.outer.y), state: recognizer.state)
        if recognizer.state == .ended || recognizer.state == .cancelled || recognizer.state == .failed {
            touchDown = nil
        }
    }

    /// Merkt die Stelle, an der Finger oder Stift aufsetzen.
    ///
    /// - Parameters:
    ///   - touches: neue Berührungen.
    ///   - event: Ereignis.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        if let touch = touches.first, panRecognizer.state == .possible {
            touchDown = TouchDown(local: touch.location(in: self), outer: touch.location(in: superview))
        }
    }

    /// Verarbeitet einen Abschnitt des Ziehens.
    ///
    /// - Parameters:
    ///   - point: Stelle in der Ansicht, an der die Geste liegt (zählt beim Beginn).
    ///   - translation: zurückgelegter Weg in der übergeordneten Ansicht.
    ///   - state: Abschnitt der Geste.
    func drag(at point: CGPoint, translation: CGPoint, state: UIGestureRecognizer.State) {
        if state == .began {
            dragMode = mode(at: point) ?? .move
        }
        guard let mode = dragMode else {
            return
        }
        onDrag?(mode, translation, state)
        if state == .ended || state == .cancelled || state == .failed {
            dragMode = nil
        }
    }

    // MARK: - Bedienungshilfen und Tastatur

    /// Rahmen für Bedienungshilfen: die Rahmenlinie, ohne den Streifen zum Greifen.
    override var accessibilityFrame: CGRect {
        get { UIAccessibility.convertToScreenCoordinates(borderRect, in: self) }
        set {}
    }

    /// Bedienungshilfen: vergrößert die Auswahl.
    override func accessibilityIncrement() {
        onAdjust?(1)
    }

    /// Bedienungshilfen: verkleinert die Auswahl.
    override func accessibilityDecrement() {
        onAdjust?(-1)
    }

    /// Der Rahmen nimmt die Befehle der Tastatur für die Auswahl entgegen.
    override var canBecomeFirstResponder: Bool {
        true
    }

    /// Bietet die Befehle an, die für eine Auswahl gelten.
    ///
    /// - Parameters:
    ///   - action: Befehl.
    ///   - sender: Auslöser.
    /// - Returns: `true` für Kopieren, Ausschneiden, Einfügen, Löschen und Duplizieren.
    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        let own = [
            #selector(copy(_:)), #selector(cut(_:)), #selector(paste(_:)), #selector(delete(_:)), #selector(duplicate(_:)),
        ]
        return own.contains(action)
    }

    /// Tastatur: kopiert die Auswahl.
    ///
    /// - Parameter sender: Auslöser.
    override func copy(_ sender: Any?) {
        onAction?(.copy)
    }

    /// Tastatur: schneidet die Auswahl aus.
    ///
    /// - Parameter sender: Auslöser.
    override func cut(_ sender: Any?) {
        onAction?(.cut)
    }

    /// Tastatur: fügt den Inhalt der Zwischenablage ein.
    ///
    /// - Parameter sender: Auslöser.
    override func paste(_ sender: Any?) {
        onAction?(.paste)
    }

    /// Tastatur: löscht die Auswahl.
    ///
    /// - Parameter sender: Auslöser.
    override func delete(_ sender: Any?) {
        onAction?(.delete)
    }

    /// Tastatur: dupliziert die Auswahl.
    ///
    /// - Parameter sender: Auslöser.
    override func duplicate(_ sender: Any?) {
        onAction?(.duplicate)
    }
}

/// Leiste mit den Handlungen an einer Auswahl oder – ohne Auswahl – mit „Einfügen“.
final class InkSelectionBar: UIView {
    /// Handlung an der Auswahl.
    enum Action: String, CaseIterable {
        /// Kopie daneben legen und auswählen.
        case duplicate
        /// In die Zwischenablage legen.
        case copy
        /// In die Zwischenablage legen und entfernen.
        case cut
        /// Entfernen.
        case delete
        /// Inhalt der Zwischenablage einfügen.
        case paste

        /// Name des Bildzeichens.
        var symbolName: String {
            switch self {
            case .duplicate:
                return "plus.square.on.square"
            case .copy:
                return "doc.on.doc"
            case .cut:
                return "scissors"
            case .delete:
                return "trash"
            case .paste:
                return "doc.on.clipboard"
            }
        }

        /// Beschriftung für Bedienungshilfen.
        var title: String {
            switch self {
            case .duplicate:
                return String(localized: "Duplizieren")
            case .copy:
                return String(localized: "Kopieren")
            case .cut:
                return String(localized: "Ausschneiden")
            case .delete:
                return String(localized: "Löschen")
            case .paste:
                return String(localized: "Einfügen")
            }
        }

        /// Kennung für Oberflächentests.
        var testIdentifier: String {
            "selection." + rawValue
        }
    }

    /// Seitenlänge eines Knopfs in Punkt.
    static let buttonSize: CGFloat = 40
    /// Innenabstand der Leiste in Punkt.
    static let padding: CGFloat = 4

    /// Wird beim Tippen auf einen Knopf aufgerufen.
    var onAction: ((Action) -> Void)?
    /// Handlungen, die die Leiste gerade anbietet.
    private(set) var actions: [Action] = []
    /// Knöpfe der Leiste in ihrer Reihenfolge.
    private(set) var buttons: [UIButton] = []

    /// Legt die Leiste an.
    ///
    /// - Parameter frame: Rahmen der Ansicht.
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .white
        layer.cornerRadius = 12
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.22
        layer.shadowRadius = 6
        layer.shadowOffset = CGSize(width: 0, height: 2)
        isHidden = true
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Größe der Leiste für eine Anzahl von Knöpfen.
    ///
    /// - Parameter count: Anzahl der Knöpfe.
    /// - Returns: Größe in Punkt.
    static func size(for count: Int) -> CGSize {
        CGSize(width: CGFloat(count) * buttonSize + 2 * padding, height: buttonSize + 2 * padding)
    }

    /// Zeigt die Knöpfe für die gegebenen Handlungen; ohne Handlung verschwindet die Leiste.
    ///
    /// - Parameter actions: Handlungen in der Reihenfolge der Leiste.
    func show(_ actions: [Action]) {
        isHidden = actions.isEmpty
        guard actions != self.actions else {
            return
        }
        self.actions = actions
        buttons.forEach { $0.removeFromSuperview() }
        buttons = actions.enumerated().map { index, action in
            let button = UIButton(type: .system)
            button.setImage(UIImage(systemName: action.symbolName), for: .normal)
            button.tintColor = action == .delete ? .systemRed : tintColor
            button.accessibilityLabel = action.title
            button.accessibilityIdentifier = action.testIdentifier
            button.frame = CGRect(
                x: Self.padding + CGFloat(index) * Self.buttonSize, y: Self.padding, width: Self.buttonSize, height: Self.buttonSize
            )
            button.addAction(UIAction { [weak self] _ in self?.onAction?(action) }, for: .touchUpInside)
            addSubview(button)
            return button
        }
        bounds.size = Self.size(for: actions.count)
    }

    /// Auf der Leiste beginnt keine Geste der Fläche: kein Strich, keine Auswahllinie, kein Verschieben.
    ///
    /// - Parameter gestureRecognizer: Geste, die beginnen will.
    /// - Returns: `true` nur für Gesten der Leiste selbst und ihrer Knöpfe.
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        gestureRecognizer.view?.isDescendant(of: self) ?? false
    }
}

/// Auswahllinie, solange sie gezeichnet wird.
final class LassoTraceView: UIView {
    /// Die Ansicht zeichnet über eine Formebene.
    override class var layerClass: AnyClass {
        CAShapeLayer.self
    }

    /// Formebene der Linie.
    var shapeLayer: CAShapeLayer {
        // Die Ebene ist nach `layerClass` immer eine Formebene.
        layer as? CAShapeLayer ?? CAShapeLayer()
    }

    /// Legt die Ansicht an.
    ///
    /// - Parameter frame: Rahmen der Ansicht; die Linie darf darüber hinausreichen.
    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        shapeLayer.lineWidth = 1.5
        shapeLayer.lineDashPattern = [6, 4]
        shapeLayer.lineJoin = .round
        applyColors()
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Setzt Linie und Füllung in der Akzentfarbe.
    private func applyColors() {
        shapeLayer.strokeColor = tintColor.cgColor
        shapeLayer.fillColor = tintColor.withAlphaComponent(0.06).cgColor
    }

    /// Färbt die Linie neu, wenn sich die Akzentfarbe ändert.
    override func tintColorDidChange() {
        super.tintColorDidChange()
        applyColors()
    }

    /// Zeigt die Linie durch die gegebenen Punkte; ohne Punkte verschwindet sie.
    ///
    /// - Parameter points: Punkte in den Koordinaten der übergeordneten Ansicht.
    func show(_ points: [CGPoint]) {
        guard let first = points.first else {
            shapeLayer.path = nil
            return
        }
        let path = UIBezierPath()
        path.move(to: first)
        points.dropFirst().forEach { path.addLine(to: $0) }
        path.close()
        shapeLayer.path = path.cgPath
    }
}
