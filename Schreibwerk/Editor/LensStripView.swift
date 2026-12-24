//
//  LensStripView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 14.12.2026 (v0.1.6)
//  Geändert: 18.12.2026 (v0.3.4: Mit dem Lasso wird im Schreibstreifen nicht geschrieben)
//  Geändert: 20.12.2026 (v0.4.3: Formenerkennung noch vor dem Abheben auch im Streifen, SW-44)
//  Geändert: 19.12.2026 (v0.4.1: Die Flächen bekommen neu aufgebaute Zeichnungen – zurückgenommene Striche kamen sonst zurück, SW-47)
//
//  Zweck: Schreibfläche der Lupenleiste. Sie zeigt das Fenster der Lupe
//  vergrößert – Papier, PDF-Hintergrund, Textfelder, Bilder und Zeichen
//  der Aufträge als Untergrund, darüber die Handschrift in einer eigenen
//  PencilKit-Fläche – und nimmt dort alle Werkzeuge an. Was hier
//  geschrieben wird, liegt in Seitenkoordinaten und geht Strich für
//  Strich an das Blatt.
//
//  - `LensCanvasView`: PencilKit-Fläche mit eigener Rückgängig-Folge, die
//    nicht benutzt wird. Rückgängig gibt es nur auf dem Blatt.
//  - `LensUnderlayView`: Untergrund in der Auflösung des Streifens.
//  - `LensPane`: eine Fläche samt Untergrund, auf ein Fenster eingestellt.
//  - `LensStripView`: zwei Flächen. Eine zeigt das aktuelle Fenster. Die
//    andere liegt als „Feld“ über dem linken Drittel und zeigt schon das
//    nächste Fenster; setzt der Stift dort an, schreibt er von Anfang an
//    in dieser Fläche, sie wird auf die volle Breite aufgedeckt, und der
//    Strich läuft ohne Sprung weiter.
//
//  Abgrenzung: Wann das Feld erscheint und wohin das Fenster rückt,
//  rechnet der Kern (`Lens`); der Zustand liegt in `LensStore`.
//
//  Abhängigkeiten: PencilKit, UIKit, SchreibwerkKern, PageCanvasView
//  (TouchObserver, PageDrawingMirror), PageRenderer, InkMapping.
//

import PencilKit
import SchreibwerkKern
import UIKit

/// PencilKit-Fläche des Schreibstreifens.
///
/// Ihre Rückgängig-Folge wird verworfen: Jeder Schritt aus dem Streifen
/// wird ein Schritt der Folge des Blatts, damit es nur eine gibt.
final class LensCanvasView: PKCanvasView {
    /// Folge, in die PencilKit seine Schritte schreibt; sie wird nach jeder Änderung geleert.
    let discardedUndo = UndoManager()

    /// Rückgängig-Folge dieser Fläche: die verworfene.
    override var undoManager: UndoManager? {
        discardedUndo
    }

    /// Leere Eingabefläche.
    private let emptyInput = UIView(frame: .zero)

    /// Statt der Bildschirmtastatur: nichts. PencilKit nimmt nach einer Berührung die Texteingabe an sich; ohne dies
    /// erschiene die Tastatur, sobald sich danach ein Menü öffnet.
    override var inputView: UIView? {
        emptyInput
    }
}

/// Untergrund einer Schreibfläche: der Ausschnitt der Seite ohne Handschrift.
final class LensUnderlayView: UIView {
    /// Farbe neben dem Blatt.
    static let deskColor = UIColor(white: 0.84, alpha: 1)

    /// Inhalt der Seite ohne Handschrift.
    var input: PageRenderInput? {
        didSet { setNeedsDisplay() }
    }

    /// Gezeigtes Fenster in Seitenkoordinaten.
    var shownWindow = CGRect.zero {
        didSet {
            // Jede Änderung der Bedienoberfläche nennt das Fenster erneut; gezeichnet wird nur, wenn es ein anderes ist (SW-65).
            if shownWindow != oldValue {
                setNeedsDisplay()
            }
        }
    }

    /// Zeichnet den Ausschnitt der Seite in der Vergrößerung des Streifens.
    ///
    /// - Parameter rect: neu zu zeichnender Bereich.
    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else {
            return
        }
        context.setFillColor(Self.deskColor.cgColor)
        context.fill(bounds)
        guard let input, shownWindow.width > 0 else {
            return
        }
        let scale = bounds.width / shownWindow.width
        context.saveGState()
        context.translateBy(x: -shownWindow.minX * scale, y: -shownWindow.minY * scale)
        PageRenderer.draw(input, in: context, scale: scale, inkScale: 1)
        context.restoreGState()
    }
}

/// Notizzettel über der Handschrift im Schreibstreifen: Sie sind zu sehen, aber dort nicht beschreibbar (SW-60).
final class LensSlipCover: UIView {
    /// Zettel der Seite.
    var slips: [Slip] = [] {
        didSet { setNeedsDisplay() }
    }

    /// Gezeigtes Fenster in Seitenkoordinaten.
    var shownWindow = CGRect.zero {
        didSet {
            if shownWindow != oldValue {
                setNeedsDisplay()
            }
        }
    }

    /// Bildpunkte der Ansicht je Seitenpunkt.
    private var scale: CGFloat {
        shownWindow.width > 0 ? bounds.width / shownWindow.width : 0
    }

    /// Nimmt Berührungen auf Zetteln an und verwirft sie damit: Der Streifen schreibt auf das Blatt.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard scale > 0 else {
            return false
        }
        let onPage = CGPoint(x: shownWindow.minX + point.x / scale, y: shownWindow.minY + point.y / scale)
        return slips.contains { $0.note.frame.cgRect.contains(onPage) }
    }

    /// Zeichnet die Zettel, die im Fenster liegen.
    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext(), scale > 0 else {
            return
        }
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -shownWindow.minX, y: -shownWindow.minY)
        for slip in slips where slip.note.frame.cgRect.intersects(shownWindow) {
            SlipPainter.draw(slip, in: context, inkScale: scale * max(contentScaleFactor, 1))
        }
    }
}

/// Eine Schreibfläche samt Untergrund, auf ein Fenster der Seite eingestellt.
final class LensPane: UIView, UIGestureRecognizerDelegate {
    /// Untergrund: Papier, Hintergrund, Elemente.
    let underlay = LensUnderlayView()
    /// PencilKit-Fläche mit der Handschrift.
    let canvas = LensCanvasView()
    /// Notizzettel über der Handschrift.
    let slipCover = LensSlipCover()
    /// Beobachter der Berührungen.
    let observer = TouchObserver(target: nil, action: nil)
    /// Gezeigtes Fenster in Seitenkoordinaten.
    private(set) var shownWindow: CGRect?
    /// Größe der Schreibfläche, für die die Fläche eingestellt ist.
    private(set) var stripSize = CGSize.zero
    /// Verfolgt, ob der Stift am Strichende stillsteht.
    var holdTracker = HoldTracker()
    /// Wandelt den laufenden Strich beim Ruhen des Stifts in eine Form um und führt sie am Stift (SW-44).
    let shapeHold = ShapeHoldController()
    /// `true`, wenn die letzte Berührung mit ruhig gehaltenem Stift endete.
    var endedWithHold = false
    /// Anzahl der Striche nach der letzten bekannten Änderung.
    private(set) var knownStrokeCount = 0
    /// `true`, solange PencilKit ein Werkzeug führt.
    var isUsingTool = false
    /// `true`, wenn sich die Zeichnung geändert hat, während ein Werkzeug geführt wurde.
    var hasPendingChange = false
    /// `true`, solange die Zeichnung vom Programm gesetzt wird.
    private(set) var isSettingDrawing = false
    /// `true`, wenn die Fläche ausgeblendet eine Änderung der Zeichnung versäumt hat.
    var isStale = false

    /// Legt die Fläche an.
    ///
    /// - Parameter frame: Rahmen der Ansicht.
    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        underlay.isUserInteractionEnabled = false
        underlay.isOpaque = true
        underlay.contentMode = .redraw
        addSubview(underlay)
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.overrideUserInterfaceStyle = .light
        canvas.isScrollEnabled = false
        canvas.bounces = false
        canvas.bouncesZoom = false
        canvas.pinchGestureRecognizer?.isEnabled = false
        canvas.showsVerticalScrollIndicator = false
        canvas.showsHorizontalScrollIndicator = false
        canvas.contentInsetAdjustmentBehavior = .never
        addSubview(canvas)
        slipCover.backgroundColor = .clear
        slipCover.isOpaque = false
        slipCover.contentMode = .redraw
        slipCover.isHidden = true
        addSubview(slipCover)
        observer.cancelsTouchesInView = false
        observer.delaysTouchesBegan = false
        observer.delaysTouchesEnded = false
        observer.delegate = self
        canvas.addGestureRecognizer(observer)
        shapeHold.attach(to: canvas)
    }

    /// Der Beobachter läuft neben allen anderen Gesten mit. Sonst endete er, sobald eine andere Geste anschlägt –
    /// etwa nachdem die Formenerkennung den laufenden Strich abgebrochen hat – und das Abheben bliebe unbemerkt.
    ///
    /// - Parameters:
    ///   - gestureRecognizer: Beobachter.
    ///   - otherGestureRecognizer: andere Geste.
    /// - Returns: immer `true`.
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Stellt die Fläche auf ein Fenster der Seite.
    ///
    /// Verarbeitung: Die Zoomstufe ist die Vergrößerung; der Ausschnitt
    /// beginnt an der linken oberen Ecke des Fensters. Die Fläche selbst
    /// behält Lage und Größe – auch als Feld, das nur zu einem Drittel zu
    /// sehen ist –, damit ein laufender Strich seine Koordinaten behält.
    /// Die Fläche rundet ihren Ausschnitt auf ganze Bildpunkte; der
    /// Untergrund richtet sich nach dem tatsächlichen Ausschnitt, damit
    /// Lineatur und Handschrift genau aufeinander liegen.
    ///
    /// - Parameters:
    ///   - window: Fenster in Seitenkoordinaten.
    ///   - pageSize: Größe der Seite.
    ///   - stripSize: Größe der Schreibfläche.
    func show(window: CGRect, pageSize: CGSize, stripSize: CGSize) {
        guard window.width > 0, stripSize.width > 0 else {
            return
        }
        shownWindow = window
        self.stripSize = stripSize
        let area = CGRect(origin: .zero, size: stripSize)
        underlay.frame = area
        slipCover.frame = area
        canvas.frame = area
        let scale = stripSize.width / window.width
        canvas.minimumZoomScale = min(canvas.minimumZoomScale, scale)
        canvas.maximumZoomScale = max(canvas.maximumZoomScale, scale)
        canvas.zoomScale = scale
        canvas.minimumZoomScale = scale
        canvas.maximumZoomScale = scale
        canvas.contentSize = CGSize(width: pageSize.width * scale, height: pageSize.height * scale)
        canvas.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: stripSize.height, right: stripSize.width)
        canvas.contentOffset = CGPoint(x: window.minX * scale, y: window.minY * scale)
        underlay.shownWindow = CGRect(
            x: canvas.contentOffset.x / scale, y: canvas.contentOffset.y / scale,
            width: window.width, height: window.height
        )
        slipCover.shownWindow = underlay.shownWindow
    }

    /// Setzt die Zeichnung vom Programm aus.
    ///
    /// Die Fläche bekommt die Striche als neu aufgebaute Zeichnung: Nach
    /// „Rückgängig“ auf dem Blatt ist der neue Stand ein früherer Stand der
    /// Zeichnung, die diese Fläche selbst weitergeschrieben hat – PencilKit
    /// brächte die zurückgenommenen Striche mit dem nächsten Strich zurück
    /// (`PKDrawing.rebuilt`).
    ///
    /// - Parameter drawing: Zeichnung in Seitenkoordinaten.
    func setDrawing(_ drawing: PKDrawing) {
        isSettingDrawing = true
        canvas.drawing = drawing.rebuilt
        isSettingDrawing = false
        knownStrokeCount = drawing.strokes.count
        isStale = false
        hasPendingChange = false
        canvas.discardedUndo.removeAllActions()
    }

    /// Übernimmt die vom Nutzer geänderte Zeichnung als bekannten Stand.
    ///
    /// - Returns: Zeichnung und der Rahmen des neuen Strichs, wenn genau einer hinzukam.
    func takeChange() -> (drawing: PKDrawing, added: CGRect?) {
        let drawing = canvas.drawing
        let count = drawing.strokes.count
        let added = count == knownStrokeCount + 1 ? drawing.strokes.last?.renderBounds : nil
        knownStrokeCount = count
        hasPendingChange = false
        canvas.discardedUndo.removeAllActions()
        return (drawing, added)
    }
}

/// Schreibfläche der Lupenleiste.
final class LensStripView: UIView, PKCanvasViewDelegate, PageDrawingMirror {
    /// Seitenlänge des Knopfs, der das Feld ausblendet, in Punkt.
    static let closeButtonSize: CGFloat = 32

    /// Die beiden Flächen; eine zeigt das aktuelle Fenster, die andere dient als Feld.
    let panes = [LensPane(frame: .zero), LensPane(frame: .zero)]
    /// Position der Fläche, die das aktuelle Fenster zeigt.
    private(set) var activeIndex = 0
    /// `true`, solange das Feld zum Weiterschreiben über dem linken Drittel liegt.
    private(set) var isFieldShown = false
    /// Tönung über dem Feld.
    let fieldTint = UIView()
    /// Zeichen im Feld, wenn es in die nächste Zeile führt.
    let fieldLineMark = UIImageView(image: UIImage(systemName: "return"))
    /// Knopf, der das Feld ausblendet.
    let fieldCloseButton = UIButton(type: .system)
    /// Gezeigter Stand der Lupe.
    private(set) var lens: Lens?
    /// Zuletzt bekannte Zeichnung der Seite.
    private(set) var latestDrawing = PKDrawing()
    /// Fläche, deren Änderung gerade an das Blatt geht.
    private var forwardingPane: LensPane?
    /// Zuletzt angewandter Zustand der Stiftleiste.
    private var appliedState: ToolboxState?

    /// Wird aufgerufen, wenn im Streifen die Zeichnung geändert wurde: Zeichnung, Rahmen eines neuen Strichs, Strichende mit ruhigem Stift.
    var onDraw: ((PKDrawing, CGRect?, Bool) -> Void)?
    /// Wird aufgerufen, wenn im Streifen noch vor dem Abheben eine Form entstanden ist: Originalstrich und Striche der Form
    /// in Seitenkoordinaten (SW-44).
    var onShape: ((PKStroke, [PKStroke]) -> Void)?
    /// Wird aufgerufen, wenn der Stift im Feld angesetzt hat.
    var onAcceptField: (() -> Void)?
    /// Wird aufgerufen, wenn das Feld über seinen Knopf ausgeblendet wurde.
    var onDismissField: (() -> Void)?

    /// Legt die Schreibfläche an.
    ///
    /// - Parameter frame: Rahmen der Ansicht.
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = LensUnderlayView.deskColor
        clipsToBounds = true
        for pane in panes {
            pane.canvas.delegate = self
            pane.isHidden = true
            pane.shapeHold.isAllowed = { [weak self, weak pane] in
                pane?.isUsingTool == true && self?.appliedState?.isShapeAssistOn == true
            }
            pane.shapeHold.onCommit = { [weak self, weak pane] original, shape in
                guard let self, let pane else {
                    return
                }
                self.commitShape(original: original, shape: shape, from: pane)
            }
            pane.observer.handler = { [weak self, weak pane] phase, point, time in
                guard let self, let pane else {
                    return
                }
                self.track(phase, in: pane, at: point, time: time, touchType: pane.observer.lastTouchType)
            }
            addSubview(pane)
        }
        fieldTint.isUserInteractionEnabled = false
        fieldTint.layer.borderWidth = 1.5
        fieldTint.isHidden = true
        addSubview(fieldTint)
        fieldLineMark.contentMode = .scaleAspectFit
        fieldLineMark.isHidden = true
        addSubview(fieldLineMark)
        fieldCloseButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        fieldCloseButton.tintColor = UIColor(white: 0.45, alpha: 0.9)
        fieldCloseButton.accessibilityIdentifier = "lens.field.close"
        fieldCloseButton.accessibilityLabel = String(localized: "Feld ausblenden")
        fieldCloseButton.addTarget(self, action: #selector(closeField), for: .touchUpInside)
        fieldCloseButton.isHidden = true
        addSubview(fieldCloseButton)
        tintColorDidChange()
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Färbt das Feld in der Akzentfarbe der App.
    override func tintColorDidChange() {
        super.tintColorDidChange()
        fieldTint.backgroundColor = tintColor.withAlphaComponent(0.12)
        fieldTint.layer.borderColor = tintColor.withAlphaComponent(0.7).cgColor
        fieldLineMark.tintColor = tintColor.withAlphaComponent(0.7)
    }

    /// Fläche, die das aktuelle Fenster zeigt.
    var activePane: LensPane {
        panes[activeIndex]
    }

    /// Fläche, die als Feld das nächste Fenster zeigt (oder bereitsteht).
    var fieldPane: LensPane {
        panes[1 - activeIndex]
    }

    // MARK: - Inhalt

    /// Zeigt den Inhalt der Seite unter der Handschrift.
    ///
    /// - Parameter input: Seite, Hintergrund, Bilder und Aufträge; die Handschrift darin wird nicht benutzt.
    func showPage(_ input: PageRenderInput?) {
        var underlay = input.map { PageRenderInput(page: $0.page, drawing: nil, background: $0.background, images: $0.images) }
        underlay?.assignments = input?.assignments ?? []
        for pane in panes {
            pane.underlay.input = underlay
            pane.slipCover.slips = input?.slips ?? []
            pane.slipCover.isHidden = input?.slips.isEmpty ?? true
        }
    }

    /// Setzt Werkzeug und Eingabeart nach dem Zustand der Stiftleiste.
    ///
    /// - Parameter state: Zustand der Stiftleiste.
    func apply(_ state: ToolboxState) {
        guard state != appliedState else {
            return
        }
        appliedState = state
        for pane in panes {
            pane.canvas.tool = InkMapping.tool(for: state)
            pane.canvas.drawingPolicy = state.isFingerDrawingOn ? .anyInput : .pencilOnly
            // Mit dem Lasso wird auf dem Blatt ausgewählt, nicht im Streifen.
            pane.canvas.drawingGestureRecognizer.isEnabled = state.activeTool != .elements && state.activeTool != .lasso
        }
    }

    /// Handballenschutz des Dokuments; verworfene Berührungen zählen im Streifen nicht (SW-62).
    weak var hand: HandGuard? {
        didSet {
            for pane in [activePane, fieldPane] {
                pane.observer.hand = hand
            }
        }
    }

    /// Prüft, ob eine Berührung im Streifen schreibt.
    ///
    /// - Parameter touchType: Finger oder Stift.
    /// - Returns: `true` für den Stift; für den Finger nur, wenn das Schreiben mit dem Finger eingeschaltet ist. Nie im Modus „Textfelder und Bilder“ und nie mit dem Lasso.
    func canDraw(with touchType: UITouch.TouchType) -> Bool {
        guard let state = appliedState, state.activeTool != .elements, state.activeTool != .lasso else {
            return false
        }
        return touchType == .pencil || state.isFingerDrawingOn
    }

    // MARK: - Fenster und Feld

    /// Zeigt den Stand der Lupe: das Fenster in voller Breite und gegebenenfalls das Feld zum Weiterschreiben.
    ///
    /// Eine Fläche, die ihr Fenster schon zeigt, wird nicht angefasst – ein laufender Strich bleibt ungestört.
    ///
    /// - Parameter lens: Stand der Lupe oder `nil`.
    func show(_ lens: Lens?) {
        self.lens = lens
        guard let lens, lens.stripSize.width > 0, lens.window.width > 0 else {
            hideField()
            return
        }
        let size = lens.stripSize
        let active = activePane
        active.frame = CGRect(origin: .zero, size: size)
        active.isHidden = false
        prepare(active, for: lens.window, in: lens)
        guard let field = lens.field else {
            hideField()
            updateAccessibility()
            return
        }
        let other = fieldPane
        prepare(other, for: field.window, in: lens)
        let area = lens.fieldStripRect
        other.frame = area
        other.isHidden = false
        bringSubviewToFront(other)
        fieldTint.frame = area
        fieldTint.isHidden = false
        bringSubviewToFront(fieldTint)
        fieldLineMark.frame = CGRect(x: area.minX + 8, y: area.minY + 8, width: 20, height: 20)
        fieldLineMark.isHidden = field.kind != .newLine
        bringSubviewToFront(fieldLineMark)
        let side = Self.closeButtonSize
        fieldCloseButton.frame = CGRect(x: area.maxX - side - 4, y: area.minY + 4, width: side, height: side)
        fieldCloseButton.isHidden = false
        bringSubviewToFront(fieldCloseButton)
        isFieldShown = true
        updateAccessibility()
    }

    /// Stellt eine Fläche auf ein Fenster und bringt ihre Zeichnung auf den Stand.
    ///
    /// - Parameters:
    ///   - pane: Fläche.
    ///   - window: Fenster in Seitenkoordinaten.
    ///   - lens: Stand der Lupe.
    private func prepare(_ pane: LensPane, for window: CGRect, in lens: Lens) {
        if pane.shownWindow != window || pane.stripSize != lens.stripSize {
            pane.show(window: window, pageSize: lens.pageSize, stripSize: lens.stripSize)
        }
        if pane.isStale {
            pane.setDrawing(latestDrawing)
        }
    }

    /// Blendet das Feld und seine Fläche aus.
    private func hideField() {
        isFieldShown = false
        fieldPane.isHidden = true
        fieldTint.isHidden = true
        fieldLineMark.isHidden = true
        fieldCloseButton.isHidden = true
    }

    /// Benennt die Flächen für Bedienungshilfen und Oberflächentests.
    private func updateAccessibility() {
        activePane.canvas.accessibilityIdentifier = "lens.strip"
        activePane.canvas.accessibilityLabel = String(localized: "Schreibstreifen")
        fieldPane.canvas.accessibilityIdentifier = "lens.field"
        fieldPane.canvas.accessibilityLabel = String(localized: "Feld zum Weiterschreiben")
    }

    /// Der Knopf am Feld blendet es aus.
    @objc func closeField() {
        hideField()
        onDismissField?()
    }

    /// Der Stift setzt im Feld an: Die Fläche des Felds wird zur Schreibfläche.
    ///
    /// Verarbeitung: Die Fläche des Felds zeigt das nächste Fenster schon
    /// lagegleich; sie wird nur auf die volle Breite aufgedeckt. An ihr
    /// selbst ändert sich nichts, deshalb läuft der begonnene Strich ohne
    /// Sprung weiter.
    func acceptField() {
        guard isFieldShown, let lens else {
            return
        }
        let previous = activePane
        let accepted = fieldPane
        accepted.frame = CGRect(origin: .zero, size: lens.stripSize)
        activeIndex = 1 - activeIndex
        previous.isHidden = true
        isFieldShown = false
        fieldTint.isHidden = true
        fieldLineMark.isHidden = true
        fieldCloseButton.isHidden = true
        updateAccessibility()
        onAcceptField?()
    }

    // MARK: - Berührungen

    /// Verfolgt eine Berührung: Ansetzen im Feld und ruhig gehaltener Stift am Strichende.
    ///
    /// - Parameters:
    ///   - phase: Abschnitt der Berührung.
    ///   - pane: Fläche, auf der sie liegt.
    ///   - point: Ort in der Fläche.
    ///   - time: Zeitpunkt in Sekunden.
    ///   - touchType: Finger oder Stift.
    func track(_ phase: TouchObserver.Phase, in pane: LensPane, at point: CGPoint, time: TimeInterval, touchType: UITouch.TouchType) {
        switch phase {
        case .began:
            pane.endedWithHold = false
            pane.holdTracker.began(at: point, time: time)
            pane.shapeHold.began(at: point, time: time)
            if isFieldShown, pane === fieldPane, canDraw(with: touchType) {
                acceptField()
            }
        case .moved:
            pane.holdTracker.moved(to: point, time: time)
            pane.shapeHold.moved(to: point, time: time)
        case .ended:
            let held = pane.holdTracker.ended(time: time)
            // Ist die Form schon umgewandelt und übergeben, wird nach dem Abheben nicht noch einmal erkannt.
            pane.endedWithHold = pane.shapeHold.ended(time: time) ? false : held
        case .discarded:
            // Die Hand auf dem Streifen: Sie ist kein Strich, eine Form am Stift bleibt davon unberührt.
            _ = pane.holdTracker.ended(time: time)
            pane.endedWithHold = false
        }
    }

    /// Gibt eine Form, die im Streifen noch vor dem Abheben entstanden ist, an das Blatt.
    ///
    /// Eine Form, die ganz neben dem Blatt liegt, wird verworfen – wie ein Strich dort.
    ///
    /// - Parameters:
    ///   - original: Originalstrich in Seitenkoordinaten.
    ///   - shape: Striche der Form in Seitenkoordinaten.
    ///   - pane: Fläche, in der geschrieben wurde.
    private func commitShape(original: PKStroke, shape: [PKStroke], from pane: LensPane) {
        let bounds = shape.reduce(CGRect.null) { $0.union($1.renderBounds) }
        if let lens, !bounds.intersects(CGRect(origin: .zero, size: lens.pageSize)) {
            return
        }
        forwardingPane = pane
        onShape?(original, shape)
        forwardingPane = nil
        // Das Blatt hat die Form übernommen; die schreibende Fläche zeigt jetzt denselben Stand.
        pane.setDrawing(latestDrawing)
    }

    // MARK: - Zeichnung

    /// Fläche zu einer PencilKit-Fläche.
    ///
    /// - Parameter canvasView: PencilKit-Fläche.
    /// - Returns: Fläche des Streifens oder `nil`, wenn sie nicht dazugehört.
    private func pane(of canvasView: PKCanvasView) -> LensPane? {
        panes.first { $0.canvas === canvasView }
    }

    /// `true`, solange im Streifen ein Werkzeug geführt wird.
    var isBusy: Bool {
        panes.contains { $0.isUsingTool }
    }

    /// Das Blatt zeigt eine neue Zeichnung: Die sichtbaren Flächen übernehmen sie, ausgeblendete beim nächsten Einblenden.
    ///
    /// - Parameter drawing: Zeichnung in Seitenkoordinaten.
    func sheetDidShow(_ drawing: PKDrawing) {
        latestDrawing = drawing
        for pane in panes where pane !== forwardingPane {
            if pane.isHidden {
                pane.isStale = true
            } else {
                pane.setDrawing(drawing)
            }
        }
    }

    /// PencilKit beginnt, ein Werkzeug zu führen.
    ///
    /// - Parameter canvasView: PencilKit-Fläche.
    func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) {
        pane(of: canvasView)?.isUsingTool = true
    }

    /// PencilKit hat das Werkzeug abgesetzt: Eine währenddessen entstandene Änderung geht jetzt an das Blatt.
    ///
    /// - Parameter canvasView: PencilKit-Fläche.
    func canvasViewDidEndUsingTool(_ canvasView: PKCanvasView) {
        guard let pane = pane(of: canvasView) else {
            return
        }
        pane.isUsingTool = false
        if pane.hasPendingChange {
            forward(from: pane)
        }
    }

    /// Reagiert auf eine Änderung der Zeichnung durch den Nutzer.
    ///
    /// Verarbeitung: Solange ein Werkzeug geführt wird (Radieren ändert die
    /// Zeichnung mehrfach), wird gewartet; so wird aus einer Geste ein
    /// Schritt für „Rückgängig“.
    ///
    /// - Parameter canvasView: PencilKit-Fläche.
    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        guard let pane = pane(of: canvasView), !pane.isSettingDrawing else {
            return
        }
        if pane.isUsingTool {
            pane.hasPendingChange = true
        } else {
            forward(from: pane)
        }
    }

    /// Gibt die geänderte Zeichnung einer Fläche an das Blatt.
    ///
    /// Ein neuer Strich, der ganz neben dem Blatt liegt (das Fenster darf
    /// über die Blattkante reichen), wird verworfen: Auf dem Blatt wäre er
    /// nie zu sehen, läge aber in den Daten.
    ///
    /// - Parameter pane: Fläche, in der geschrieben wurde.
    private func forward(from pane: LensPane) {
        let change = pane.takeChange()
        let held = pane.endedWithHold
        pane.endedWithHold = false
        if let lens, let added = change.added, !added.intersects(CGRect(origin: .zero, size: lens.pageSize)) {
            var kept = change.drawing
            kept.strokes.removeLast()
            pane.setDrawing(kept)
            return
        }
        latestDrawing = change.drawing
        forwardingPane = pane
        onDraw?(change.drawing, change.added, held)
        forwardingPane = nil
    }
}
