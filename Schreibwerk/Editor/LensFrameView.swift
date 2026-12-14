//
//  LensFrameView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 14.12.2026 (v0.1.6)
//
//  Zweck: Rahmen der Lupe auf dem Blatt. Er umschließt den Bereich, den
//  der Schreibstreifen vergrößert zeigt. Am Rand lässt er sich
//  verschieben, am Griff unten rechts in der Größe ändern; sein Inneres
//  lässt alle Berührungen durch, damit auf dem Blatt weiter geschrieben
//  werden kann.
//
//  Abgrenzung: Die Ansicht meldet nur die Bewegung; Grenzen und
//  Seitenverhältnis rechnet der Kern (`Lens`), die Umrechnung in
//  Seitenkoordinaten macht `PageCanvasView`.
//
//  Abhängigkeiten: UIKit.
//

import UIKit

/// Rahmen der Lupe auf dem Blatt.
final class LensFrameView: UIView {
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
        addGestureRecognizer(panRecognizer)
        isAccessibilityElement = true
        accessibilityIdentifier = "lens.frame"
        accessibilityLabel = String(localized: "Rahmen der Lupe")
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
        drag(at: recognizer.location(in: self), translation: recognizer.translation(in: superview), state: recognizer.state)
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
