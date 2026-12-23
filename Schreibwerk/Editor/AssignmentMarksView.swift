//
//  AssignmentMarksView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//
//  Zweck: Zeigt die Zeichen der Aufträge am linken Rand der Seite, über
//  Blatt, Elementen und Handschrift. Die Zeichen sind keine Striche und
//  keine Textfelder: Radierer und Lasso erfassen sie nicht. Ein Tipp auf
//  ein Zeichen wird gemeldet und zeichnet nichts; alle anderen
//  Berührungen gehen an die Flächen darunter.
//
//  Abgrenzung: Die Lage bestimmt `AssignmentLayout`, die Zeichnung
//  `AssignmentPainter`. Diese Ansicht liegt in Seitenkoordinaten und wird
//  mit dem Blatt gezoomt.
//
//  Abhängigkeiten: UIKit, SchreibwerkKern, AssignmentPainter.
//

import SchreibwerkKern
import UIKit

/// Empfänger der Tipps auf Auftragszeichen.
protocol AssignmentMarksViewDelegate: AnyObject {
    /// Ein Zeichen wurde angetippt.
    ///
    /// - Parameters:
    ///   - view: Ansicht der Zeichen.
    ///   - id: Kennung des Auftrags.
    func assignmentMarks(_ view: AssignmentMarksView, didTap id: UUID)

    /// Ein Zeichen wurde mit dem Finger nach oben oder unten verschoben (SW-59).
    ///
    /// - Parameters:
    ///   - view: Ansicht der Zeichen.
    ///   - id: Kennung des Auftrags.
    ///   - y: neue Höhe der Mitte des Zeichens in Seitenkoordinaten.
    func assignmentMarks(_ view: AssignmentMarksView, didMove id: UUID, to y: Double)
}

/// Ein Auftragszeichen samt Erledigungsvermerk.
final class AssignmentSignView: UIView {
    /// Auftrag.
    private(set) var assignment: Assignment
    /// Lage in Seitenkoordinaten.
    private(set) var placement: AssignmentPlacement
    /// Verschiebt das Zeichen über die Bedienungshilfen: `-1` nach oben, `1` nach unten.
    var onNudge: ((Int) -> Void)?
    /// Löst das Zeichen über die Bedienungshilfen aus.
    var onActivate: (() -> Void)?

    /// Legt das Zeichen an.
    ///
    /// - Parameters:
    ///   - assignment: Auftrag.
    ///   - placement: Lage in Seitenkoordinaten.
    ///   - index: Position auf der Seite, von oben gezählt ab 1 (für Bedienungshilfen und Tests).
    init(assignment: Assignment, placement: AssignmentPlacement, index: Int) {
        self.assignment = assignment
        self.placement = placement
        super.init(frame: AssignmentPainter.drawnFrame(of: placement))
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        contentMode = .redraw
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityIdentifier = "assignment.sign.\(index)"
        accessibilityLabel = Self.label(for: assignment)
        accessibilityValue = Self.value(for: assignment)
        accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: String(localized: "Nach oben verschieben")) { [weak self] _ in
                self?.onNudge?(-1)
                return self?.onNudge != nil
            },
            UIAccessibilityCustomAction(name: String(localized: "Nach unten verschieben")) { [weak self] _ in
                self?.onNudge?(1)
                return self?.onNudge != nil
            },
        ]
    }

    /// Bedienungshilfen: Auslösen öffnet das Fenster des Auftrags.
    override func accessibilityActivate() -> Bool {
        onActivate?()
        return onActivate != nil
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Beschriftung für Bedienungshilfen.
    ///
    /// - Parameter assignment: Auftrag.
    /// - Returns: „Auftrag“ oder „Delegation“.
    static func label(for assignment: Assignment) -> String {
        assignment.kind == .own ? String(localized: "Auftrag") : String(localized: "Delegation")
    }

    /// Zustand und Inhalt für Bedienungshilfen.
    ///
    /// - Parameter assignment: Auftrag.
    /// - Returns: „Offen“ oder „Erledigt“, danach Empfänger, Notiz und Erledigungsvermerk, soweit vorhanden.
    static func value(for assignment: Assignment) -> String {
        let state = assignment.isDone ? String(localized: "Erledigt") : String(localized: "Offen")
        let parts = [state, assignment.kind == .delegation ? assignment.recipient : "", assignment.note, assignment.shownCompletionNote]
        return parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// Rahmen für Bedienungshilfen: das Zeichen selbst, ohne den Vermerk darunter –
    /// dort liegt auch der Punkt, an dem Bedienungshilfen das Zeichen auslösen.
    override var accessibilityFrame: CGRect {
        get {
            UIAccessibility.convertToScreenCoordinates(placement.sign.cgRect.offsetBy(dx: -frame.minX, dy: -frame.minY), in: self)
        }
        set {}
    }

    /// Zeichnet Zeichen, Haken und Vermerk.
    ///
    /// - Parameter rect: neu zu zeichnender Bereich.
    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else {
            return
        }
        context.translateBy(x: -frame.minX, y: -frame.minY)
        AssignmentPainter.draw(assignment, placement: placement)
    }
}

/// Zeichen der Aufträge einer Seite.
final class AssignmentMarksView: UIView {
    /// Rand um ein Zeichen, in dem ein Tipp noch als Tipp auf das Zeichen gilt, in Seitenpunkt.
    static let touchInset: CGFloat = 7
    /// Dauer einer Welle der Hervorhebung in Sekunden.
    static let pulseDuration: CFTimeInterval = 0.7
    /// Anzahl der Wellen der Hervorhebung.
    static let pulseCount: Float = 3

    /// Empfänger der Tipps.
    weak var delegate: AssignmentMarksViewDelegate?
    /// Erkennt den Tipp eines Fingers auf ein Zeichen. Die Geste liegt auf der Zeichenfläche; der Stift erreicht sie nie (SW-58).
    let tapRecognizer = UITapGestureRecognizer()
    /// Erkennt das Ziehen eines Fingers an einem Zeichen; sie liegt ebenfalls auf der Zeichenfläche.
    let moveRecognizer = UIPanGestureRecognizer()
    /// Handballenschutz des Dokuments.
    weak var hand: HandGuard?
    /// Bricht Zeichnen und Rollen der Fläche für die liegende Berührung ab: Sie gehört jetzt dem Zeichen.
    var onTakeOver: () -> Void = {}
    /// Größe der gezeigten Seite.
    private var pageSize = CGSize.zero
    /// Zeichen, das gerade gezogen wird, mit seiner Höhe beim Beginn.
    private(set) var moving: (id: UUID, y: Double)?
    /// Zeichen unter dem Finger, der gerade aufgesetzt hat.
    private var grabbedID: UUID?
    /// Höhe, in der der Finger aufgesetzt hat, in Seitenkoordinaten.
    private var grabbedY: CGFloat = 0
    /// Zeichen der Seite, von oben nach unten.
    private(set) var signViews: [AssignmentSignView] = []
    /// Auflösung der Zeichen in Pixel je Seitenpunkt.
    private var contentScale: CGFloat = 2
    /// Zeichen, das gerade hervorgehoben wird.
    private(set) var pulsingID: UUID?
    /// Ring der Hervorhebung.
    private var pulseLayer: CAShapeLayer?

    /// Legt die Ansicht an.
    ///
    /// - Parameter frame: Rahmen der Ansicht.
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        // Die Zeichen nehmen selbst keine Berührung an: Ob Finger oder Stift, weiß erst die Geste.
        isUserInteractionEnabled = false
        tapRecognizer.addTarget(self, action: #selector(handleTap(_:)))
        moveRecognizer.addTarget(self, action: #selector(handleMove(_:)))
        moveRecognizer.maximumNumberOfTouches = 1
        for recognizer in [tapRecognizer, moveRecognizer] {
            recognizer.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
            recognizer.delegate = self
        }
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Zeigt die Aufträge einer Seite.
    ///
    /// - Parameters:
    ///   - assignments: Aufträge der Seite.
    ///   - pageSize: Größe der Seite.
    func show(_ assignments: [Assignment], pageSize: CGSize) {
        self.pageSize = pageSize
        moving = nil
        signViews.forEach { $0.removeFromSuperview() }
        let placements = AssignmentLayout.placements(for: assignments, pageSize: PageSize(pageSize))
        signViews = placements.enumerated().compactMap { index, placement in
            guard let assignment = assignments.first(where: { $0.id == placement.id }) else {
                return nil
            }
            let view = AssignmentSignView(assignment: assignment, placement: placement, index: index + 1)
            view.contentScaleFactor = contentScale
            view.onActivate = { [weak self] in
                guard let self else {
                    return
                }
                self.delegate?.assignmentMarks(self, didTap: assignment.id)
            }
            view.onNudge = { [weak self] direction in
                self?.nudge(assignment.id, direction)
            }
            addSubview(view)
            return view
        }
        if let pulsingID, frame(of: pulsingID) == nil {
            stopPulse()
        }
    }

    /// Setzt die Auflösung der Zeichen passend zur Zoomstufe.
    ///
    /// - Parameter scale: Pixel je Seitenpunkt.
    func setContentScale(_ scale: CGFloat) {
        contentScale = scale
        for view in signViews where view.contentScaleFactor != scale {
            view.contentScaleFactor = scale
            view.setNeedsDisplay()
        }
    }

    /// Rahmen des Zeichens eines Auftrags.
    ///
    /// - Parameter id: Kennung des Auftrags.
    /// - Returns: Rahmen in Seitenkoordinaten oder `nil`, wenn die Seite den Auftrag nicht zeigt.
    func frame(of id: UUID) -> CGRect? {
        signViews.first { $0.assignment.id == id }?.placement.sign.cgRect
    }

    /// Auftrag, dessen Zeichen an einem Ort liegt.
    ///
    /// - Parameter point: Ort in Seitenkoordinaten.
    /// - Returns: Kennung des nächstgelegenen Zeichens, dessen Rahmen samt Rand den Ort enthält; sonst `nil`.
    func assignmentID(at point: CGPoint) -> UUID? {
        signViews
            .filter { $0.placement.sign.cgRect.insetBy(dx: -Self.touchInset, dy: -Self.touchInset).contains(point) }
            .min { first, second in
                let a = first.placement.sign.cgRect, b = second.placement.sign.cgRect
                return hypot(a.midX - point.x, a.midY - point.y) < hypot(b.midX - point.x, b.midY - point.y)
            }?
            .assignment.id
    }

    /// Steht fest, dass ein Finger ein Zeichen tippt oder zieht, geben Zeichnen und Rollen die Berührung ab.
    ///
    /// Die Zeichengeste von PencilKit lässt andere Gesten ihrerseits auf sich warten. Zeichnet der Finger, warteten beide
    /// aufeinander; wer beim Abheben gewann, war Zufall, und mitunter entstand ein Strich, statt dass sich das Zeichen bewegte.
    ///
    /// - Parameter gestureRecognizer: Tipp- oder Ziehgeste.
    /// - Returns: Ergebnis der Oberklasse.
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === tapRecognizer || gestureRecognizer === moveRecognizer {
            onTakeOver()
        }
        return super.gestureRecognizerShouldBegin(gestureRecognizer)
    }

    /// Prüft, ob ein Finger an einem Ort ein Zeichen fasst, und merkt es.
    ///
    /// - Parameter point: Ort in Seitenkoordinaten.
    /// - Returns: `true` auf einem Zeichen und knapp daneben.
    func grab(at point: CGPoint) -> Bool {
        grabbedID = isHidden ? nil : assignmentID(at: point)
        grabbedY = point.y
        return grabbedID != nil
    }

    /// Verfolgt das Ziehen an einem Zeichen.
    ///
    /// - Parameter recognizer: Ziehgeste.
    @objc private func handleMove(_ recognizer: UIPanGestureRecognizer) {
        // Gerechnet ab dem Aufsetzen: Der Weg bis zum Beginn der Geste fehlte sonst, und das Zeichen hinge dem Finger nach.
        move(by: recognizer.location(in: self).y - grabbedY, state: recognizer.state)
    }

    /// Verarbeitet einen Abschnitt des Ziehens: Das Zeichen folgt dem Finger nur nach oben und unten und bleibt auf dem Blatt.
    ///
    /// Beim Loslassen wird die neue Höhe gemeldet; stehen Zeichen dann nebeneinander, ordnet sie das neue Zeigen.
    ///
    /// - Parameters:
    ///   - way: senkrechter Weg in Seitenpunkten.
    ///   - state: Abschnitt der Geste.
    func move(by way: CGFloat, state: UIGestureRecognizer.State) {
        if state == .began, let grabbedID, let view = signViews.first(where: { $0.assignment.id == grabbedID }) {
            moving = (grabbedID, Double(view.placement.sign.cgRect.midY))
            bringSubviewToFront(view)
        }
        guard let moving, let view = signViews.first(where: { $0.assignment.id == moving.id }) else {
            return
        }
        let y = AssignmentLayout.clampedY(moving.y + Double(way), pageSize: PageSize(pageSize))
        switch state {
        case .began, .changed:
            view.transform = CGAffineTransform(translationX: 0, y: CGFloat(y - moving.y))
        case .ended:
            self.moving = nil
            guard abs(y - moving.y) >= 0.5 else {
                view.transform = .identity
                return
            }
            delegate?.assignmentMarks(self, didMove: moving.id, to: y)
        default:
            self.moving = nil
            view.transform = .identity
        }
    }

    /// Bricht das Ziehen an einem Zeichen ab; es kehrt an seine Stelle zurück.
    func cancelMove() {
        guard moving != nil else {
            return
        }
        moveRecognizer.isEnabled = false
        moveRecognizer.isEnabled = true
        move(by: 0, state: .cancelled)
    }

    /// Bedienungshilfen: verschiebt ein Zeichen um einen Schritt.
    ///
    /// - Parameters:
    ///   - id: Kennung des Auftrags.
    ///   - direction: `-1` nach oben, `1` nach unten.
    private func nudge(_ id: UUID, _ direction: Int) {
        guard let frame = frame(of: id) else {
            return
        }
        let y = AssignmentLayout.clampedY(Double(frame.midY) + Double(direction) * AssignmentLayout.nudge, pageSize: PageSize(pageSize))
        delegate?.assignmentMarks(self, didMove: id, to: y)
    }

    /// Meldet den Tipp auf ein Zeichen.
    ///
    /// - Parameter recognizer: Tippgeste.
    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        tap(at: recognizer.location(in: self))
    }

    /// Reaktion auf einen Tipp an einem Ort der Seite.
    ///
    /// - Parameter point: Ort in Seitenkoordinaten.
    func tap(at point: CGPoint) {
        if let id = assignmentID(at: point) {
            delegate?.assignmentMarks(self, didTap: id)
        }
    }

    /// Hebt ein Zeichen kurz hervor: Ringe laufen vom Zeichen nach außen.
    ///
    /// - Parameter id: Kennung des Auftrags.
    /// - Returns: `true`, wenn die Seite den Auftrag zeigt.
    @discardableResult
    func pulse(_ id: UUID) -> Bool {
        stopPulse()
        guard let view = signViews.first(where: { $0.assignment.id == id }) else {
            return false
        }
        let sign = view.placement.sign.cgRect
        let ring = CAShapeLayer()
        ring.frame = sign
        ring.path = UIBezierPath(ovalIn: CGRect(origin: .zero, size: sign.size)).cgPath
        ring.fillColor = UIColor.clear.cgColor
        ring.strokeColor = AssignmentPainter.color(for: view.assignment.kind).cgColor
        ring.lineWidth = 2
        ring.opacity = 0
        layer.addSublayer(ring)
        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = 1
        grow.toValue = 2.6
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.9
        fade.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [grow, fade]
        group.duration = Self.pulseDuration
        group.repeatCount = Self.pulseCount
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        ring.add(group, forKey: "pulse")
        pulseLayer = ring
        pulsingID = id
        let total = Self.pulseDuration * CFTimeInterval(Self.pulseCount)
        DispatchQueue.main.asyncAfter(deadline: .now() + total) { [weak self, weak ring] in
            if let ring, self?.pulseLayer === ring {
                self?.stopPulse()
            }
        }
        return true
    }

    /// Beendet die Hervorhebung.
    func stopPulse() {
        pulseLayer?.removeAllAnimations()
        pulseLayer?.removeFromSuperlayer()
        pulseLayer = nil
        pulsingID = nil
    }
}

extension AssignmentMarksView: UIGestureRecognizerDelegate {
    /// Die Gesten bekommen nur Finger, die auf einem Zeichen aufsetzen und wirken dürfen; alles andere geht sofort an die Zeichenfläche.
    ///
    /// - Parameters:
    ///   - gestureRecognizer: Tipp- oder Ziehgeste.
    ///   - touch: Berührung.
    /// - Returns: `true` auf einem Zeichen.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        (hand?.accepts(touch) ?? true) && grab(at: touch.location(in: self))
    }

    /// Hat ein Finger ein Zeichen gefasst, warten alle anderen Gesten der Fläche: Zeichnen, Rollen, Auswählen, Textfelder und die Lupe.
    ///
    /// - Parameters:
    ///   - gestureRecognizer: Tipp- oder Ziehgeste.
    ///   - otherGestureRecognizer: andere Geste.
    /// - Returns: `false` nur für die beiden Gesten untereinander und für die Beobachter.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        !(otherGestureRecognizer === tapRecognizer || otherGestureRecognizer === moveRecognizer || otherGestureRecognizer is TouchObserver
            || otherGestureRecognizer is HandObserver || otherGestureRecognizer is HandBlocker)
    }
}
