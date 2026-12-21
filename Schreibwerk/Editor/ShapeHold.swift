//
//  ShapeHold.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 20.12.2026 (v0.4.3)
//  Geändert: 20.12.2026 (v0.5.1: Form und Originalstrich im Maß echter Striche des Stifts – SW-48, SW-49)
//
//  Zweck: Formenerkennung, solange der Stift noch aufliegt (SW-44). Der
//  Baustein verfolgt die Berührung einer PencilKit-Fläche mit. Ruht der
//  Stift 0,45 s und ergibt der bisherige Strich eine Form, bricht er den
//  laufenden Strich von PencilKit ab und zeigt an seiner Stelle die
//  saubere Form – mit kurzem Aufleuchten. Bewegt sich der Stift weiter,
//  folgt ihm die Form (Regeln: `ShapeFollow` im Kern); mit dem Abheben
//  gehen Originalstrich und Form an die Fläche, die daraus zwei Schritte
//  für „Rückgängig“ macht: Einmal zurück bringt den Originalstrich.
//
//  Der Baustein dient dem Blatt, der Fläche (Whiteboard, Mindmap) und den
//  beiden Flächen des Schreibstreifens der Lupe. Er rechnet in den
//  Koordinaten der Zeichnung der jeweiligen PencilKit-Fläche.
//
//  Grenze: PencilKit gibt den laufenden Strich nicht heraus. Der
//  Originalstrich für „Rückgängig“ entsteht deshalb aus den mitverfolgten
//  Berührungen – in der Tinte des Stifts, ohne den Druckverlauf. Größe und
//  Deckkraft seiner Punkte folgen dem letzten echten Strich dieses Stifts
//  (`InkGauge`); der Baustein meldet dazu jeden Strich, den PencilKit
//  ohne Umwandeln abgelegt hat.
//
//  Abhängigkeiten: UIKit, PencilKit, SchreibwerkKern (HoldTracker,
//  ShapeFollow, ShapeRecognizer), ShapeAssist, InkGauge.
//

import PencilKit
import SchreibwerkKern
import UIKit

/// Zeigt die Form, solange der Stift noch aufliegt; liegt über den Strichen der PencilKit-Fläche und nimmt keine Berührung an.
final class ShapeOverlayView: UIView {
    /// Dauer des Aufleuchtens beim Umwandeln in Sekunden.
    static let flashDuration: TimeInterval = 0.4

    /// Linie der Form.
    private let line = CAShapeLayer()
    /// Schein um die Linie, der beim Umwandeln kurz aufleuchtet.
    private let glow = CAShapeLayer()

    /// Legt die Ansicht an.
    ///
    /// - Parameter frame: Rahmen; die Form wird auch außerhalb gezeichnet.
    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isHidden = true
        clipsToBounds = false
        accessibilityIdentifier = "shape.preview"
        for layer in [glow, line] {
            layer.fillColor = nil
            layer.lineCap = .round
            layer.lineJoin = .round
            self.layer.addSublayer(layer)
        }
        glow.opacity = 0
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Zeigt Linienzüge.
    ///
    /// - Parameters:
    ///   - outline: Linienzüge in den Koordinaten der Zeichnung.
    ///   - scale: Vergrößerung der Fläche (Punkt der Ansicht je Punkt der Zeichnung).
    ///   - color: Farbe der Tinte.
    ///   - width: Strichstärke in Punkt der Zeichnung.
    func show(_ outline: [[CGPoint]], scale: CGFloat, color: UIColor, width: CGFloat) {
        let path = UIBezierPath()
        for points in outline {
            guard let first = points.first else {
                continue
            }
            path.move(to: CGPoint(x: first.x * scale, y: first.y * scale))
            for point in points.dropFirst() {
                path.addLine(to: CGPoint(x: point.x * scale, y: point.y * scale))
            }
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        line.path = path.cgPath
        line.strokeColor = color.cgColor
        line.lineWidth = max(width * scale, 1)
        glow.path = path.cgPath
        glow.strokeColor = tintColor.cgColor
        glow.lineWidth = max(width * scale, 1) + 8
        CATransaction.commit()
        isHidden = false
    }

    /// Lässt die Form kurz aufleuchten.
    func flash() {
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = 0.45
        animation.toValue = 0
        animation.duration = Self.flashDuration
        animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
        glow.add(animation, forKey: "flash")
    }

    /// `true`, solange das Aufleuchten läuft.
    var isFlashing: Bool {
        glow.animation(forKey: "flash") != nil
    }

    /// Blendet die Form aus.
    func clear() {
        glow.removeAllAnimations()
        line.path = nil
        glow.path = nil
        isHidden = true
    }

    /// Breite der Linie der gezeigten Form in Punkt der Ansicht.
    var shownLineWidth: CGFloat {
        line.lineWidth
    }

    /// Umriss der gezeigten Form in den Koordinaten der Ansicht; leer, solange nichts gezeigt wird.
    var shownBounds: CGRect {
        isHidden ? .null : (line.path?.boundingBoxOfPath ?? .null)
    }
}

/// Wandelt den laufenden Strich beim Ruhen des Stifts in eine Form um und führt sie am Stift.
final class ShapeHoldController {
    /// PencilKit-Fläche, auf der geschrieben wird.
    private weak var canvas: PKCanvasView?
    /// Ansicht der Form über den Strichen.
    let overlay = ShapeOverlayView(frame: .zero)
    /// Sagt, ob gerade umgewandelt werden darf: Formenerkennung an, ein Stift wird geführt, kein langer Druck.
    var isAllowed: () -> Bool = { false }
    /// Bricht den laufenden Strich von PencilKit ab, ohne dass etwas davon bleibt.
    var cancelStroke: () -> Void = {}
    /// Übergibt beim Abheben den Originalstrich und die Striche der Form, in den Koordinaten der Zeichnung.
    var onCommit: ((_ original: PKStroke, _ shape: [PKStroke]) -> Void)?
    /// Liefert die Betriebszeit in Sekunden (dieselbe Uhr wie die Zeitpunkte der Berührungen).
    var now: () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }

    /// Verfolgt das Ruhen des Stifts (in Punkt der Ansicht).
    private var tracker = HoldTracker()
    /// Mitverfolgte Stellen der Berührung in den Koordinaten der Zeichnung, mit Zeitpunkt.
    private var samples: [(point: CGPoint, time: TimeInterval)] = []
    /// Wartet auf das Ruhen des Stifts.
    private var timer: Timer?
    /// Form am Stift; `nil`, solange nicht umgewandelt ist.
    private(set) var follow: ShapeFollow?
    /// Aus der Berührung nachgebauter Originalstrich.
    private var original: PKStroke?
    /// Letzte Lage des Stifts in den Koordinaten der Zeichnung.
    private var pen = CGPoint.zero
    /// Stift und Beginn der laufenden Berührung.
    private var current: (tool: PKInkingTool, date: Date)?
    /// Stift und Beginn eines ohne Umwandeln beendeten Strichs, dessen Maß noch zu merken ist.
    private var pending: (tool: PKInkingTool, date: Date)?
    /// Einstellungen des Geräts, in denen die Maße der Stifte liegen.
    var defaults = UserDefaults.standard

    /// `true`, solange eine Form am Stift hängt.
    var isShaping: Bool {
        follow != nil
    }

    /// Verbindet den Baustein mit einer PencilKit-Fläche.
    ///
    /// - Parameter canvas: Fläche; die Ansicht der Form wird ihr Kind und liegt damit in ihren Inhaltskoordinaten.
    func attach(to canvas: PKCanvasView) {
        self.canvas = canvas
        overlay.tintColor = canvas.tintColor
        canvas.addSubview(overlay)
        cancelStroke = { [weak canvas] in
            guard let recognizer = canvas?.drawingGestureRecognizer, recognizer.isEnabled else {
                return
            }
            recognizer.isEnabled = false
            recognizer.isEnabled = true
        }
    }

    /// Vergrößerung der Fläche.
    private var scale: CGFloat {
        max(canvas?.zoomScale ?? 1, 0.01)
    }

    /// Stelle der Zeichnung zu einem Ort der Fläche.
    ///
    /// - Parameter point: Ort in den Inhaltskoordinaten der PencilKit-Fläche.
    /// - Returns: Ort in den Koordinaten der Zeichnung.
    private func drawingPoint(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x / scale, y: point.y / scale)
    }

    /// Eine Berührung beginnt.
    ///
    /// - Parameters:
    ///   - point: Ort in den Inhaltskoordinaten der PencilKit-Fläche.
    ///   - time: Zeitpunkt in Sekunden.
    func began(at point: CGPoint, time: TimeInterval) {
        reset()
        learnPending()
        current = (canvas?.tool as? PKInkingTool).map { ($0, Date()) }
        tracker.began(at: point, time: time)
        pen = drawingPoint(point)
        samples = [(pen, time)]
        schedule()
    }

    /// Die Berührung bewegt sich: vor dem Umwandeln wächst der Strich, danach folgt die Form dem Stift.
    ///
    /// - Parameters:
    ///   - point: Ort in den Inhaltskoordinaten der PencilKit-Fläche.
    ///   - time: Zeitpunkt in Sekunden.
    func moved(to point: CGPoint, time: TimeInterval) {
        guard tracker.holdTime != nil else {
            return
        }
        pen = drawingPoint(point)
        if follow != nil {
            showShape()
            return
        }
        let before = tracker.holdTime
        tracker.moved(to: point, time: time)
        samples.append((pen, time))
        if tracker.holdTime != before {
            schedule()
        }
    }

    /// Die Berührung endet: Eine Form am Stift steht jetzt fest und geht an die Fläche.
    ///
    /// - Parameter time: Zeitpunkt in Sekunden.
    /// - Returns: `true`, wenn eine Form übergeben wurde.
    @discardableResult
    func ended(time: TimeInterval) -> Bool {
        defer { reset() }
        guard let follow, let original else {
            // Ein gewöhnlicher Strich: PencilKit legt ihn gleich ab; sein Maß gilt künftig für Formen dieses Stifts.
            pending = current ?? pending
            return false
        }
        pending = nil
        let shape = ShapeAssist.strokes(forOutline: follow.outline(pen: pen), like: original)
        overlay.clear()
        onCommit?(original, shape)
        return true
    }

    /// Eine zweite Berührung oder ein langer Druck kommt dazwischen: Eine Form am Stift steht damit fest; sonst endet nur das Warten.
    func interrupt() {
        ended(time: now())
    }

    /// Merkt das Maß des zuletzt ohne Umwandeln gezeichneten Strichs, sobald PencilKit ihn abgelegt hat.
    ///
    /// Der Strich gilt als der gesuchte, wenn er der letzte der Zeichnung ist, nicht vor der Berührung begann und die
    /// Tinte des Stifts trägt. Liegt er noch nicht in der Zeichnung, wird beim nächsten Anlass erneut nachgesehen.
    func learnPending() {
        guard let pending, let last = canvas?.drawing.strokes.last else {
            return
        }
        guard last.path.creationDate >= pending.date.addingTimeInterval(-0.25), last.ink.inkType == pending.tool.inkType else {
            return
        }
        InkGauge.learn(last, tool: pending.tool, defaults: defaults)
        self.pending = nil
    }

    /// Wartet bis zu dem Zeitpunkt, an dem der Stift lange genug geruht haben wird.
    private func schedule() {
        timer?.invalidate()
        guard let holdTime = tracker.holdTime else {
            return
        }
        let timer = Timer(timeInterval: max(holdTime - now(), 0.01), repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.holdTimerFired()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Die Ruhezeit ist erreicht: Ergibt der Strich eine Form, wird er jetzt – noch vor dem Abheben – umgewandelt.
    ///
    /// Verarbeitung: Aus den mitverfolgten Stellen entsteht der Originalstrich in der Tinte des Stifts; seine Punkte gehen
    /// an die Formenerkennung des Kerns. Bei Erfolg wird der laufende Strich von PencilKit abgebrochen, die Form erscheint
    /// an seiner Stelle und leuchtet kurz auf. Sonst schreibt der Stift weiter, als wäre nichts gewesen.
    func holdTimerFired() {
        timer = nil
        guard follow == nil else {
            return
        }
        guard tracker.isHolding(at: now()) else {
            // Zu früh geweckt: weiter warten, solange eine Berührung liegt.
            schedule()
            return
        }
        // Am Lineal richtet PencilKit den Strich selbst aus; die mitverfolgten Stellen liegen daneben. Dort bleibt es
        // beim Umwandeln nach dem Abheben.
        guard isAllowed(), canvas?.isRulerActive == false, let tool = canvas?.tool as? PKInkingTool else {
            return
        }
        learnPending()
        let stroke = Self.stroke(through: samples, tool: tool, measure: InkGauge.measure(for: tool, defaults: defaults))
        guard let shape = ShapeRecognizer.recognize(ShapeAssist.points(of: stroke)) else {
            return
        }
        cancelStroke()
        original = stroke
        follow = ShapeFollow(shape: shape, anchor: pen)
        showShape()
        overlay.flash()
    }

    /// Zeichnet die Form für die jetzige Lage des Stifts.
    private func showShape() {
        guard let follow, let tool = canvas?.tool as? PKInkingTool else {
            return
        }
        let width = InkGauge.lineWidth(InkGauge.measure(for: tool, defaults: defaults))
        overlay.show(follow.outline(pen: pen), scale: scale, color: tool.color, width: width)
    }

    /// Vergisst die laufende Berührung.
    private func reset() {
        timer?.invalidate()
        timer = nil
        _ = tracker.ended(time: 0)
        samples = []
        follow = nil
        original = nil
        current = nil
        overlay.clear()
    }

    /// Baut aus mitverfolgten Stellen einen Strich in der Tinte eines Stifts.
    ///
    /// - Parameters:
    ///   - samples: Stellen in den Koordinaten der Zeichnung, mit Zeitpunkt.
    ///   - tool: Stift.
    ///   - measure: Größe und Deckkraft, mit der PencilKit Striche dieses Stifts zeichnet.
    /// - Returns: Strich gleichmäßiger Stärke durch die Stellen.
    static func stroke(through samples: [(point: CGPoint, time: TimeInterval)], tool: PKInkingTool, measure: InkMeasure) -> PKStroke {
        let start = samples.first?.time ?? 0
        let points = samples.map { sample in
            PKStrokePoint(
                location: sample.point, timeOffset: sample.time - start, size: measure.size, opacity: measure.opacity, force: 1,
                azimuth: 0, altitude: .pi / 2
            )
        }
        return PKStroke(ink: PKInk(tool.inkType, color: tool.color), path: PKStrokePath(controlPoints: points, creationDate: Date()))
    }
}
