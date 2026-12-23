//
//  LensFrameView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 14.12.2026 (v0.1.6)
//  Geändert: 20.12.2026 (v0.4.3: Mit dem Finger auch im Inneren verschieben, wenn der Finger nicht zeichnet – SW-46;
//  die Art des Ziehens richtet sich nach der Stelle, an der die Berührung aufgesetzt hat)
//
//  Zweck: Rahmen der Lupe auf dem Blatt. Er umschließt den Bereich, den
//  der Schreibstreifen vergrößert zeigt. Am Rand lässt er sich
//  verschieben, am Griff unten rechts in der Größe ändern; sein Inneres
//  lässt alle Berührungen durch, damit auf dem Blatt weiter geschrieben
//  werden kann. Ist „Mit dem Finger zeichnen“ aus, verschiebt der Finger
//  das Fenster auch im Inneren (eigene Geste, die nur Finger annimmt);
//  der Stift schreibt dort wie zuvor.
//
//  Abgrenzung: Die Ansicht meldet nur die Bewegung; Grenzen und
//  Seitenverhältnis rechnet der Kern (`Lens`), die Umrechnung in
//  Seitenkoordinaten macht `PageCanvasView`.
//
//  Abhängigkeiten: UIKit.
//

import UIKit

/// Rahmen der Lupe auf dem Blatt.
final class LensFrameView: UIView, UIGestureRecognizerDelegate {
    /// Breite des Streifens beiderseits der Rahmenlinie, in dem der Rahmen gegriffen werden kann, in Punkt.
    static let band: CGFloat = 14
    /// Seitenlänge des Griffs unten rechts in Punkt.
    static let handleSize: CGFloat = 34
    /// Strichstärke der Rahmenlinie in Punkt.
    static let lineWidth: CGFloat = 2

    /// Art, wie der Rahmen gerade gezogen wird.
    enum DragMode: Equatable {
        /// Verschieben am Rand.
        case move
        /// Größe ändern am Griff.
        case resize
    }

    /// Wird beim Ziehen aufgerufen: Art, zurückgelegter Weg in der übergeordneten Ansicht, Abschnitt der Geste.
    var onDrag: ((DragMode, CGPoint, UIGestureRecognizer.State) -> Void)?
    /// Wird von den Bedienungshilfen aufgerufen: `1` vergrößert, `-1` verkleinert den Rahmen.
    var onAdjust: ((Int) -> Void)?
    /// Geste zum Ziehen.
    let panRecognizer = UIPanGestureRecognizer()
    /// Geste, mit der ein Finger das Fenster im Inneren fasst und verschiebt (SW-46). Sie gehört auf die Ansicht, die
    /// die Berührungen im Inneren bekommt – die Zeichenfläche –, und nimmt nur Finger an.
    let interiorRecognizer = UIPanGestureRecognizer()
    /// `true`, wenn der Finger das Fenster im Inneren verschieben darf: „Mit dem Finger zeichnen“ ist aus.
    var allowsInteriorDrag = false
    /// Sagt, ob eine getroffene Ansicht die Berührung für sich braucht (Textfeld, Zeichen eines Auftrags, Auswahl).
    var isForeign: ((UIView?) -> Bool)?
    /// Sagt, ob gerade mit dem Stift geschrieben wird. Dann fasst eine weitere Berührung – die aufgelegte Hand – das
    /// Fenster nicht.
    var isWriting: (() -> Bool)?
    /// Wird von den Bedienungshilfen aufgerufen: verschiebt das Fenster um einen Schritt in die Richtung (−1, 0 oder 1 je Achse).
    var onNudge: ((CGPoint) -> Void)?
    /// Handballenschutz des Dokuments; eine verworfene Berührung fasst das Fenster nicht (SW-62).
    weak var hand: HandGuard?
    /// Stelle, an der die Berührung für die Geste am Rahmen aufgesetzt hat. Die Geste selbst meldet ihren Beginn erst
    /// nach einigen Punkt Weg – beim Vergrößern vom Griff nach außen läge diese Stelle schon neben dem Griff.
    private(set) var grabPoint: CGPoint?
    /// Art der laufenden Geste.
    private(set) var dragMode: DragMode?

    /// Legt den Rahmen an.
    ///
    /// - Parameter frame: Rahmen der Ansicht; er ist um `band` größer als die Rahmenlinie.
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
        panRecognizer.addTarget(self, action: #selector(handlePan(_:)))
        panRecognizer.maximumNumberOfTouches = 1
        panRecognizer.delegate = self
        addGestureRecognizer(panRecognizer)
        interiorRecognizer.addTarget(self, action: #selector(handleInteriorPan(_:)))
        interiorRecognizer.maximumNumberOfTouches = 1
        interiorRecognizer.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
        interiorRecognizer.delegate = self
        isAccessibilityElement = true
        accessibilityIdentifier = "lens.frame"
        accessibilityLabel = String(localized: "Rahmen der Lupe")
        accessibilityTraits = .adjustable
        accessibilityCustomActions = [
            moveAction(String(localized: "Nach oben verschieben"), CGPoint(x: 0, y: -1)),
            moveAction(String(localized: "Nach unten verschieben"), CGPoint(x: 0, y: 1)),
            moveAction(String(localized: "Nach links verschieben"), CGPoint(x: -1, y: 0)),
            moveAction(String(localized: "Nach rechts verschieben"), CGPoint(x: 1, y: 0)),
        ]
    }

    /// Baut eine Aktion der Bedienungshilfen, die das Fenster um einen Schritt verschiebt.
    ///
    /// - Parameters:
    ///   - name: Name der Aktion.
    ///   - direction: Richtung je Achse (−1, 0 oder 1).
    /// - Returns: Aktion; sie meldet Erfolg, wenn jemand das Verschieben abnimmt.
    private func moveAction(_ name: String, _ direction: CGPoint) -> UIAccessibilityCustomAction {
        UIAccessibilityCustomAction(name: name) { [weak self] _ in
            self?.onNudge?(direction)
            return self?.onNudge != nil
        }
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

    /// Griff zum Ändern der Größe: die untere rechte Ecke.
    var handleRect: CGRect {
        let border = borderRect
        let side = min(Self.handleSize, border.width / 2, border.height)
        return CGRect(x: border.maxX - side + Self.band / 2, y: border.maxY - side + Self.band / 2, width: side, height: side)
    }

    /// Art, wie der Rahmen an einer Stelle gegriffen wird.
    ///
    /// - Parameter point: Stelle in der Ansicht.
    /// - Returns: Größe ändern am Griff, Verschieben auf dem Rand; `nil` im Inneren und außerhalb.
    func mode(at point: CGPoint) -> DragMode? {
        guard bounds.contains(point) else {
            return nil
        }
        if handleRect.contains(point) {
            return .resize
        }
        let inner = borderRect.insetBy(dx: Self.band, dy: Self.band)
        return inner.width > 0 && inner.height > 0 && inner.contains(point) ? nil : .move
    }

    /// Nimmt nur Berührungen auf dem Rand und dem Griff an.
    ///
    /// - Parameters:
    ///   - point: Stelle in der Ansicht.
    ///   - event: Ereignis.
    /// - Returns: `true` auf Rand oder Griff.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        mode(at: point) != nil
    }

    /// Zeichnet Rahmenlinie und Griff.
    ///
    /// - Parameter rect: neu zu zeichnender Bereich.
    override func draw(_ rect: CGRect) {
        let border = borderRect
        guard border.width > 0, border.height > 0 else {
            return
        }
        tintColor.setStroke()
        let line = UIBezierPath(roundedRect: border, cornerRadius: 3)
        line.lineWidth = Self.lineWidth
        line.stroke()
        let grip = UIBezierPath()
        grip.lineWidth = 1.5
        grip.lineCapStyle = .round
        let side = min(16, border.height / 2)
        for step in 1...3 {
            let length = side * CGFloat(step) / 3
            grip.move(to: CGPoint(x: border.maxX - 3 - length, y: border.maxY - 3))
            grip.addLine(to: CGPoint(x: border.maxX - 3, y: border.maxY - 3 - length))
        }
        grip.stroke()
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
        let point = recognizer.state == .began ? grabPoint ?? recognizer.location(in: self) : recognizer.location(in: self)
        drag(at: point, translation: recognizer.translation(in: superview), state: recognizer.state)
    }

    /// Prüft, ob eine Berührung das Fenster im Inneren fassen darf.
    ///
    /// - Parameters:
    ///   - touchType: Finger oder Stift.
    ///   - point: Stelle in der Ansicht.
    ///   - view: Ansicht, die die Berührung getroffen hat.
    /// - Returns: `true` nur für den Finger im Inneren des sichtbaren Rahmens, wenn der Finger nicht zeichnet, gerade
    ///   nicht geschrieben wird und die getroffene Ansicht die Berührung nicht selbst braucht. Der Stift schreibt im Inneren.
    func acceptsInterior(_ touchType: UITouch.TouchType, at point: CGPoint, view: UIView?) -> Bool {
        guard allowsInteriorDrag, !isHidden, touchType == .direct, bounds.contains(point), mode(at: point) == nil else {
            return false
        }
        return !(isForeign?(view) ?? false) && !(isWriting?() ?? false)
    }

    /// Die Geste für das Innere bekommt nur Berührungen, die das Fenster dort fassen dürfen; die Geste am Rahmen
    /// bekommt jede und merkt sich, wo sie aufgesetzt hat.
    ///
    /// - Parameters:
    ///   - gestureRecognizer: Geste am Rahmen oder für das Innere.
    ///   - touch: Berührung.
    /// - Returns: für das Innere das Ergebnis von `acceptsInterior`, am Rahmen `true`; `false` für eine verworfene Berührung.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        (hand?.accepts(touch) ?? true) && receives(gestureRecognizer, touch.type, at: touch.location(in: self), view: touch.view)
    }

    /// Entscheidet, ob eine Geste eine Berührung bekommt.
    ///
    /// - Parameters:
    ///   - recognizer: Geste am Rahmen oder für das Innere.
    ///   - touchType: Finger oder Stift.
    ///   - point: Stelle in der Ansicht.
    ///   - view: Ansicht, die die Berührung getroffen hat.
    /// - Returns: für das Innere das Ergebnis von `acceptsInterior`, am Rahmen immer `true`.
    func receives(_ recognizer: UIGestureRecognizer, _ touchType: UITouch.TouchType, at point: CGPoint, view: UIView?) -> Bool {
        guard recognizer === interiorRecognizer else {
            grabPoint = point
            return true
        }
        return acceptsInterior(touchType, at: point, view: view)
    }

    /// Verfolgt das Ziehen mit dem Finger im Inneren.
    ///
    /// - Parameter recognizer: Geste für das Innere.
    @objc private func handleInteriorPan(_ recognizer: UIPanGestureRecognizer) {
        dragInterior(translation: recognizer.translation(in: superview), state: recognizer.state)
    }

    /// Verarbeitet einen Abschnitt des Ziehens im Inneren: Das Fenster wird verschoben, nie in der Größe geändert.
    ///
    /// - Parameters:
    ///   - translation: zurückgelegter Weg in der übergeordneten Ansicht.
    ///   - state: Abschnitt der Geste.
    func dragInterior(translation: CGPoint, state: UIGestureRecognizer.State) {
        if state == .began {
            dragMode = .move
        }
        guard dragMode == .move else {
            return
        }
        onDrag?(.move, translation, state)
        if state == .ended || state == .cancelled || state == .failed {
            dragMode = nil
        }
    }

    /// Bricht laufendes Ziehen ab: Die Berührung war die Hand.
    func cancelDrag() {
        for recognizer in [panRecognizer, interiorRecognizer] where dragMode != nil {
            recognizer.isEnabled = false
            recognizer.isEnabled = true
        }
        dragMode = nil
    }

    /// Verarbeitet einen Abschnitt des Ziehens.
    ///
    /// - Parameters:
    ///   - point: Stelle in der Ansicht, an der die Geste liegt.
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

    /// Rahmen für Bedienungshilfen: die Rahmenlinie, ohne den Streifen zum Greifen.
    override var accessibilityFrame: CGRect {
        get { UIAccessibility.convertToScreenCoordinates(borderRect, in: self) }
        set {}
    }

    /// Bedienungshilfen: vergrößert den Rahmen.
    override func accessibilityIncrement() {
        onAdjust?(1)
    }

    /// Bedienungshilfen: verkleinert den Rahmen.
    override func accessibilityDecrement() {
        onAdjust?(-1)
    }
}
