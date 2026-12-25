//
//  PageCanvasView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 13.12.2026 bis 20.12.2026 (v0.1.1 bis v0.4.3: siehe Entwicklungsdokumentationen)
//  Geändert: 22.12.2026 (v0.5.2: Ausschnitt melden und wiederherstellen, SW-56)
//  Geändert: 25.12.2026 (v0.6.1: Zoomen und Blättern mit dem Finger, SW-71, SW-70; Sperre für Stift und Auswahllinie bei nicht lesbarer Handschrift, SW-74)
//
//  Zweck: Zeichenfläche einer Seite. Verbindet die PencilKit-Fläche
//  (Schreiben, Radieren, Lasso, Lineal, Zoomen und Verschieben) mit dem
//  Blatt darunter (Papier, PDF-Hintergrund, Textfelder und Bilder), der
//  Formenerkennung und den Gesten am Apple Pencil.
//
//  - `PageUnderlayView`: das Blatt unter den Strichen. Es hat die Größe
//    der Seite in Punkt und wird mit der Zoomstufe skaliert, sodass
//    Elemente in Seitenkoordinaten liegen.
//  - `TouchObserver`: beobachtet Berührungen, ohne sie zu verbrauchen,
//    damit erkannt wird, ob ein Strich mit ruhig gehaltenem Stift endet.
//  - `PageCanvasView`: die Zeichenfläche selbst.
//
//  Striche eines anderen Geräts werden nur übernommen, wenn gerade kein
//  eigener Strich in Arbeit ist (`whenIdle`, `adoptExternalDrawing`) –
//  das Ersetzen der Zeichnung würde ihn sonst abbrechen.
//
//  Zeichnungen liegen in Seitenkoordinaten: Zoomstufe 1 heißt 1 Punkt auf
//  dem Bildschirm je Seitenpunkt. Die Fläche wird immer hell dargestellt,
//  damit Tinten auf dem weißen Papier nicht umgefärbt werden.
//
//  Lupe: Das Blatt zeigt den Rahmen (`LensFrameView`) und meldet sein
//  Verschieben und Vergrößern. Was im Schreibstreifen geschrieben wird,
//  kommt über `applyMirroredDrawing` auf das Blatt und in dessen
//  Rückgängig-Folge; jede Zeichnung, die das Blatt zeigt, geht an den
//  Streifen zurück (`PageDrawingMirror`).
//
//  Abhängigkeiten: PencilKit, UIKit, SchreibwerkKern, PaperView
//  (PaperPainter), PageElementsView, SearchHighlight (SearchMarksView),
//  InkMapping, ShapeAssist, LensFrameView.
//

import PencilKit
import SchreibwerkKern
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Geste am Apple Pencil.
enum PencilGestureKind {
    /// Doppeltippen.
    case doubleTap
    /// Drücken.
    case squeeze
}

/// Empfänger der Ereignisse einer Zeichenfläche.
protocol PageCanvasViewDelegate: AnyObject {
    /// Die Zeichnung hat sich durch den Nutzer geändert.
    ///
    /// - Parameter view: Zeichenfläche.
    func pageCanvasDrawingDidChange(_ view: PageCanvasView)

    /// Am Apple Pencil wurde eine Geste ausgeführt.
    ///
    /// - Parameters:
    ///   - view: Zeichenfläche.
    ///   - gesture: Art der Geste.
    func pageCanvas(_ view: PageCanvasView, didReceive gesture: PencilGestureKind)

    /// Textfelder oder Bilder der Seite wurden geändert.
    ///
    /// - Parameters:
    ///   - view: Zeichenfläche.
    ///   - elements: Elemente in Zeichenreihenfolge.
    func pageCanvas(_ view: PageCanvasView, didChange elements: [PageElement])

    /// Ein Notizzettel wurde geändert – ein Schritt der Rückgängig-Folge.
    ///
    /// - Parameter view: Zeichenfläche.
    func pageCanvasDidChangeSlips(_ view: PageCanvasView)

    /// Die Auswahl eines Textfelds oder Bilds hat sich geändert.
    ///
    /// - Parameters:
    ///   - view: Zeichenfläche.
    ///   - element: gewähltes Element oder `nil`.
    func pageCanvas(_ view: PageCanvasView, didSelect element: PageElement?)

    /// Die Seite wurde kurz angetippt (ohne Strich, ohne Verschieben).
    ///
    /// - Parameter view: Zeichenfläche.
    func pageCanvasDidTap(_ view: PageCanvasView)

    /// Stift oder Finger lag 0,5 s still auf der Seite (langer Druck).
    ///
    /// - Parameters:
    ///   - view: Zeichenfläche.
    ///   - pagePoint: Stelle in Seitenkoordinaten.
    ///   - anchor: dieselbe Stelle in den Koordinaten der Zeichenfläche.
    func pageCanvas(_ view: PageCanvasView, didLongPressAt pagePoint: CGPoint, anchor: CGPoint)

    /// Das Zeichen eines Auftrags wurde angetippt.
    ///
    /// - Parameters:
    ///   - view: Zeichenfläche.
    ///   - id: Kennung des Auftrags.
    func pageCanvas(_ view: PageCanvasView, didTapAssignment id: UUID)

    /// Der Rahmen der Lupe wurde am Rand gezogen.
    ///
    /// - Parameters:
    ///   - view: Zeichenfläche.
    ///   - origin: gewünschte linke obere Ecke des Rahmens in Seitenkoordinaten.
    func pageCanvas(_ view: PageCanvasView, didMoveLensTo origin: CGPoint)

    /// Der Rahmen der Lupe wurde am Griff gezogen.
    ///
    /// - Parameters:
    ///   - view: Zeichenfläche.
    ///   - width: gewünschte Breite des Rahmens in Seitenpunkten.
    func pageCanvas(_ view: PageCanvasView, didResizeLensToWidth width: CGFloat)

    /// Ein Strich wurde abgeschlossen, auf dem Blatt oder im Schreibstreifen.
    ///
    /// - Parameters:
    ///   - view: Zeichenfläche.
    ///   - bounds: Rahmen des Strichs in Seitenkoordinaten.
    func pageCanvas(_ view: PageCanvasView, didAddStrokeWith bounds: CGRect)

    /// Der sichtbare Ausschnitt hat sich geändert: gerollt oder gezoomt.
    ///
    /// - Parameter view: Zeichenfläche.
    func pageCanvasDidMove(_ view: PageCanvasView)

    /// Ein Finger hat auf das Blatt getippt, während die Lupe offen ist: Das Fenster soll dorthin (SW-57).
    ///
    /// - Parameters:
    ///   - view: Zeichenfläche.
    ///   - point: Stelle in Seitenkoordinaten.
    func pageCanvas(_ view: PageCanvasView, didAimLensAt point: CGPoint)

    /// Das Zeichen eines Auftrags wurde mit dem Finger verschoben (SW-59).
    ///
    /// - Parameters:
    ///   - view: Zeichenfläche.
    ///   - id: Kennung des Auftrags.
    ///   - y: neue Höhe in Seitenkoordinaten.
    func pageCanvas(_ view: PageCanvasView, didMoveAssignment id: UUID, to y: Double)

    /// Ein Finger zieht das Blatt über seinen Rand (SW-54).
    ///
    /// - Parameters:
    ///   - view: Zeichenfläche.
    ///   - direction: was das Loslassen jetzt bewirkt; `nil`, wenn das Blatt zurückfedert.
    ///   - isReleased: `true`, wenn der Finger gerade losgelassen hat.
    func pageCanvas(_ view: PageCanvasView, didPull direction: PageTurnDirection?, isReleased: Bool)
}

/// Empfänger der Handschrift des Blatts: der Schreibstreifen der Lupe.
protocol PageDrawingMirror: AnyObject {
    /// `true`, solange im Empfänger geschrieben wird.
    var isBusy: Bool { get }

    /// Das Blatt zeigt eine neue Zeichnung.
    ///
    /// - Parameter drawing: Zeichnung in Seitenkoordinaten.
    func sheetDidShow(_ drawing: PKDrawing)
}

/// Blatt unter den Strichen: Papier und optional ein Hintergrundbild (PDF-Seite).
final class PageUnderlayView: UIView {
    /// Lineatur des Papiers.
    var paperStyle: PaperStyle = .blank {
        didSet {
            if paperStyle != oldValue {
                setNeedsDisplay()
            }
        }
    }

    /// Bild der PDF-Seite, die den Hintergrund bildet, oder `nil`.
    var backgroundImage: UIImage? {
        didSet {
            if backgroundImage !== oldValue {
                setNeedsDisplay()
            }
        }
    }

    /// Zeichnet Papier und Hintergrundbild in Seitenkoordinaten.
    ///
    /// - Parameter rect: neu zu zeichnender Bereich.
    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else {
            return
        }
        PaperPainter.draw(in: context, style: paperStyle, pageSize: bounds.size, scale: 1)
        backgroundImage?.draw(in: bounds)
    }
}

/// Beobachtet Berührungen, ohne sie zu verbrauchen.
///
/// Berührungen, die der Handballenschutz verwirft, meldet er nicht: Eine aufgelegte Hand zählt weder als zweite
/// Berührung noch als Tipp oder langer Druck.
final class TouchObserver: UIGestureRecognizer {
    /// Abschnitt einer Berührung.
    enum Phase {
        /// Berührung beginnt.
        case began
        /// Berührung bewegt sich.
        case moved
        /// Berührung endet oder wird abgebrochen.
        case ended
        /// Die Berührung gilt nicht mehr: Der Handballenschutz hat sie nachträglich verworfen.
        case discarded
    }

    /// Wird für jeden Abschnitt mit Ort (in der Ansicht) und Zeitpunkt aufgerufen.
    var handler: ((Phase, CGPoint, TimeInterval) -> Void)?
    /// Handballenschutz oder `nil`, wenn alle Berührungen zählen.
    weak var hand: HandGuard?
    /// Berührungen, die zählen.
    private var active: Set<Int> = []
    /// Art der zuletzt begonnenen Berührung (Finger oder Stift).
    private(set) var lastTouchType = UITouch.TouchType.direct

    /// Anzahl der Berührungen, die gerade auf der Ansicht liegen und zählen.
    var activeTouchCount: Int {
        active.count
    }

    /// Meldet den Abschnitt der ersten Berührung.
    ///
    /// - Parameters:
    ///   - touches: Berührungen des Ereignisses.
    ///   - phase: Abschnitt.
    private func report(_ touches: Set<UITouch>, _ phase: Phase) {
        guard let touch = touches.first else {
            return
        }
        handler?(phase, touch.location(in: view), touch.timestamp)
    }

    /// Nimmt Berührungen heraus, die der Handballenschutz inzwischen verworfen hat, und meldet es, wenn keine übrig bleibt.
    func dropRejected() {
        guard let hand else {
            return
        }
        let kept = active.filter { hand.rules.rejection(of: $0) == nil }
        guard kept.count != active.count else {
            return
        }
        active = kept
        if kept.isEmpty {
            handler?(.discarded, .zero, 0)
        }
    }

    /// Beginn einer Berührung.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        let accepted = touches.filter { hand?.accepts($0) ?? true }
        dropRejected()
        guard let first = accepted.first else {
            return
        }
        active.formUnion(accepted.map { ObjectIdentifier($0).hashValue })
        lastTouchType = first.type
        report(accepted, .began)
    }

    /// Bewegung einer Berührung.
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        if let hand {
            touches.forEach { hand.moved(HandTouch($0)) }
        }
        dropRejected()
        report(touches.filter { active.contains(ObjectIdentifier($0).hashValue) }, .moved)
    }

    /// Ende einer Berührung; der Beobachter gibt die Berührung frei.
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        finish(touches, event)
    }

    /// Abbruch einer Berührung; der Beobachter gibt die Berührung frei.
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        finish(touches, event)
    }

    /// Meldet das Ende der Berührungen, die zählen, und gibt sie frei, sobald keine mehr liegt.
    ///
    /// - Parameters:
    ///   - touches: beendete Berührungen.
    ///   - event: Ereignis.
    private func finish(_ touches: Set<UITouch>, _ event: UIEvent) {
        let counted = touches.filter { active.contains(ObjectIdentifier($0).hashValue) }
        active.subtract(counted.map { ObjectIdentifier($0).hashValue })
        if let hand {
            touches.forEach { hand.ended(HandTouch($0)) }
        }
        report(counted, .ended)
        // Solange eine andere Berührung liegt – die Hand neben dem Stift –, bleibt der Beobachter dran.
        let own = event.touches(for: self) ?? []
        if own.allSatisfy({ $0.phase == .ended || $0.phase == .cancelled }) {
            state = .failed
        }
    }

    /// Nach dem Ende einer Geste liegt keine Berührung mehr auf der Ansicht.
    override func reset() {
        super.reset()
        active = []
    }

    /// Der Beobachter hält keine andere Geste auf.
    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }

    /// Keine andere Geste beendet den Beobachter.
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }
}

/// Zeichenfläche einer Seite.
final class PageCanvasView: UIView, PKCanvasViewDelegate, UIPencilInteractionDelegate, UIGestureRecognizerDelegate, PageElementsViewDelegate,
    AssignmentMarksViewDelegate {
    /// Rand um das Blatt in Punkt.
    static let margin: CGFloat = 20
    /// `true` auf dem iPhone: Dort liegt die Seitenleiste unten, auf dem iPad unter der Stiftleiste (SW-62).
    static let hasBottomBar = UIDevice.current.userInterfaceIdiom == .phone
    /// Freiraum unter dem Blatt: auf dem iPhone für die Seitenleiste, auf dem iPad nur, damit die letzte Zeile frei steht.
    static let bottomSpace: CGFloat = hasBottomBar ? 72 : 12
    /// Freiraum am unteren Rand, solange ein Element gewählt ist: seine Leiste, auf dem iPhone dazu die Seitenleiste.
    static let elementBarSpace: CGFloat = hasBottomBar ? 136 : 76
    /// Größte Auflösung des Blatts in Pixel je Seitenpunkt.
    static let maximumContentScale: CGFloat = 4

    /// PencilKit-Fläche.
    let canvas = PKCanvasView()
    /// Blatt unter den Strichen.
    let underlay = PageUnderlayView()
    /// Textfelder und Bilder der Seite.
    let elementsView = PageElementsView(frame: .zero)
    /// Elemente nach der letzten Änderung; der Vergleich ergibt den Schritt der Rückgängig-Folge (SW-61).
    private var knownElements: [PageElement] = []
    /// `true`, solange „Rückgängig“ oder „Wiederholen“ einen Schritt anwendet.
    private var isApplyingStep = false
    /// Notizzettel, über Blatt, Elementen und Handschrift (SW-60).
    let slipsView = SlipsView(frame: .zero)
    /// Hervorgehobene Fundstellen der Suche, über Blatt, Elementen und Handschrift.
    let marksView = SearchMarksView(frame: .zero)
    /// Zeichen der Aufträge am linken Seitenrand, über Blatt, Elementen und Handschrift.
    let assignmentsView = AssignmentMarksView(frame: .zero)
    /// Rahmen der Lupe auf dem Blatt; ausgeblendet, solange die Lupe aus ist.
    let lensFrameView = LensFrameView(frame: .zero)
    /// Empfänger der Ereignisse.
    weak var delegate: PageCanvasViewDelegate?
    /// Schreibstreifen der Lupe; er zeigt dieselbe Handschrift.
    weak var mirror: PageDrawingMirror?
    /// Fenster der Lupe in Seitenkoordinaten oder `nil`.
    private(set) var lensWindow: CGRect?
    /// Fenster der Lupe beim Beginn des Ziehens.
    private var lensDragStart: CGRect?
    /// Eigene Auswahl von Handschrift und Einfügen eines Symbols an der getippten Stelle.
    let selection = InkSelectionController()
    /// Wirklicher Stand der Zeichnung, solange die Fläche beim Ziehen an einer Auswahl eine Vorschau zeigt.
    private var previewBase: PKDrawing?
    /// `true`, wenn beim letzten Blick ein Symbol auf einen Tipp wartete.
    private var wasPlacing = false

    /// Höhe, die Stiftleiste und Trefferleiste am oberen Rand der Fläche verdecken.
    ///
    /// Ändert sie sich, bleiben Zoom und Ausschnitt stehen; nur ein Blatt, das am oberen Anschlag liegt, bleibt dort.
    var topCover: CGFloat = 0 {
        didSet {
            guard abs(topCover - oldValue) > 0.5 else {
                return
            }
            let wasAtTop = canvas.contentOffset.y <= -canvas.adjustedContentInset.top + 0.5
            updateLayout()
            if restored != nil {
                applyRestoredViewport()
            } else if wasAtTop {
                canvas.contentOffset.y = -canvas.adjustedContentInset.top
            }
        }
    }

    /// Ausschnitt, der nach dem Start wiederhergestellt wird; er gilt, bis die Leisten stehen und der Nutzer die Fläche berührt.
    private var restored: SheetViewport?

    /// Größe der Seite in Punkt.
    private(set) var pageSize = PaperFormat.a4Portrait.size
    /// Formenerkennung eingeschaltet.
    private(set) var isShapeAssistOn = true
    /// Verfolgt, ob der Stift am Strichende stillsteht.
    private var holdTracker = HoldTracker()
    /// Wandelt den laufenden Strich beim Ruhen des Stifts in eine Form um und führt sie am Stift (SW-44).
    let shapeHold = ShapeHoldController()
    /// `true`, wenn die letzte Berührung mit ruhig gehaltenem Stift endete.
    private(set) var endedWithHold = false
    /// Anzahl der Striche nach der letzten bekannten Änderung.
    private var knownStrokeCount = 0
    /// `true`, solange die Zeichnung vom Programm gesetzt wird.
    private var isSettingDrawing = false
    /// Größe, für die das Blatt zuletzt eingepasst wurde.
    private var fittedSize = CGSize.zero
    /// Zuletzt angewandte Werkzeugeinstellung.
    private var appliedTool: AppliedTool?
    /// Ruhezeit nach der letzten Eingabe, bevor die Fläche als unbenutzt gilt.
    static let quietTime: TimeInterval = 0.35
    /// `true`, solange eine Berührung auf der Fläche liegt.
    private var hasActiveTouch = false
    /// `true`, solange PencilKit ein Werkzeug führt (Strich, Radieren, Lasso).
    private var isUsingTool = false
    /// Zeitpunkt der letzten Eingabe (Betriebszeit in Sekunden).
    private var lastActivity: TimeInterval = 0
    /// Aktion, die auf eine Schreibpause wartet.
    private var idleAction: (() -> Void)?
    /// Prüft regelmäßig, ob die Schreibpause erreicht ist; endet mit der Fläche (`IdlePoll`).
    private(set) var idleTimer: Timer?
    /// Längste Dauer einer Berührung, die noch als Tipp gilt, in Sekunden.
    static let tapDuration: TimeInterval = 0.35
    /// Weitester Weg einer Berührung, die noch als Tipp gilt, in Punkt.
    static let tapDistance: CGFloat = 10
    /// Ort und Zeitpunkt, an dem die laufende Berührung begann.
    private var touchStart: (point: CGPoint, time: TimeInterval)?
    /// Weitester Abstand der laufenden Berührung von ihrem Anfang.
    private var touchTravel: CGFloat = 0
    /// Freiraum am oberen Rand für Stiftleiste und Trefferleiste, wenn eine Fundstelle sichtbar gemacht wird.
    static let topBarSpace: CGFloat = 124
    /// Rahmen, der zuletzt sichtbar gemacht wurde; nach neuem Einpassen des Blatts wird er wieder gezeigt.
    private(set) var revealedFrame: PageFrame?
    /// Dauer, die Stift oder Finger still liegen muss, damit die Berührung als langer Druck gilt, in Sekunden.
    static let longPressDuration: TimeInterval = 0.5
    /// Weitester Weg, den Stift oder Finger während eines langen Drucks zurücklegen darf, in Punkt.
    static let longPressTolerance: CGFloat = 6
    /// Wartet auf das Erreichen der Dauer eines langen Drucks.
    private var longPressTimer: Timer?
    /// `true`, wenn die laufende Berührung als langer Druck gemeldet wurde.
    private(set) var didLongPress = false
    /// `true`, solange die laufende Berührung noch ein langer Druck werden kann: eine einzelne Berührung ohne zurückgelegte Strecke.
    private var isLongPressPending = false
    /// Beobachter der Berührungen auf der Fläche.
    private var touchObserver: TouchObserver?
    /// Handballenschutz des Dokuments (SW-62).
    let hand: HandGuard
    /// Beobachter aller Berührungen des Fensters für den Handballenschutz.
    private let handObserver: HandObserver
    /// Hält Rollen und Zoomen auf, solange eine Berührung nicht wirken darf.
    let handBlocker: HandBlocker
    /// Ausschnitt beim Aufsetzen des ersten Fingers und der Zeitpunkt dieser Berührung; dorthin kehrt das Blatt zurück,
    /// wenn die Berührung eine Hand war.
    private var restingPlace: (offset: CGPoint, zoom: CGFloat, time: TimeInterval)?
    /// Lage des Blatts beim Beginn des laufenden Zugs mit einem Finger; `nil`, wenn der Zug nicht blättern kann.
    private var pullEdges: SheetEdges?
    /// Was das Loslassen gerade bewirkt.
    private(set) var pulled: PageTurnDirection?
    /// Aufträge, deren Zeichen die Fläche zeigt.
    private var shownAssignments: [Assignment] = []

    /// `true`, solange sich die abgelegte Handschrift der Seite nicht lesen lässt: Stift, Radierer und Auswahllinie ruhen (SW-74).
    /// Textfelder, Bilder, Formen, Notizzettel und Aufträge bleiben bedienbar.
    var isInkLocked = false {
        didSet {
            if isInkLocked != oldValue {
                selection.clear()
                updateInput()
            }
        }
    }

    /// Werkzeugeinstellung, wie sie zuletzt auf die Fläche gesetzt wurde.
    private struct AppliedTool: Equatable {
        /// Zustand der Stiftleiste.
        let state: ToolboxState
        /// Lineal eingeblendet.
        let isRulerOn: Bool
        /// Fläche nur zum Ansehen.
        let isReadOnly: Bool
    }

    /// Legt die Zeichenfläche an.
    ///
    /// - Parameters:
    ///   - frame: Rahmen der Ansicht.
    ///   - hand: Handballenschutz des Dokuments.
    init(frame: CGRect, hand: HandGuard = HandGuard()) {
        self.hand = hand
        handObserver = HandObserver(hand: hand)
        handBlocker = HandBlocker(hand: hand)
        super.init(frame: frame)
        setUp()
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Baut Fläche, Blatt, Beobachter und Pencil-Gesten auf.
    private func setUp() {
        backgroundColor = .clear
        canvas.frame = bounds
        canvas.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.overrideUserInterfaceStyle = .light
        canvas.delegate = self
        canvas.alwaysBounceVertical = true
        canvas.accessibilityIdentifier = "editor.canvas"
        // Das Blatt selbst ist für Bedienungshilfen und Oberflächentests als eigenes Element zu finden.
        underlay.isAccessibilityElement = true
        underlay.accessibilityLabel = String(localized: "Blatt")
        underlay.accessibilityTraits = .image
        underlay.accessibilityIdentifier = "editor.sheet"
        addSubview(canvas)

        underlay.isUserInteractionEnabled = false
        underlay.isOpaque = true
        underlay.layer.shadowColor = UIColor.black.cgColor
        underlay.layer.shadowOpacity = 0.18
        underlay.layer.shadowRadius = 5
        underlay.layer.shadowOffset = CGSize(width: 0, height: 2)
        canvas.insertSubview(underlay, at: 0)
        elementsView.delegate = self
        canvas.insertSubview(elementsView, aboveSubview: underlay)
        lensFrameView.isHidden = true
        lensFrameView.onDrag = { [weak self] mode, translation, state in
            self?.dragLens(mode, translation: translation, state: state)
        }
        lensFrameView.onAdjust = { [weak self] direction in
            self?.adjustLens(direction)
        }
        lensFrameView.onNudge = { [weak self] direction in
            self?.nudgeLens(direction)
        }
        lensFrameView.isForeign = { [weak self] view in
            guard let self, let view else {
                return false
            }
            return self.selection.owns(view) || view.isDescendant(of: self.slipsView)
                || (view !== self.elementsView && view.isDescendant(of: self.elementsView))
        }
        lensFrameView.isWriting = { [weak self] in
            self?.isUsingTool ?? false
        }
        lensFrameView.hand = hand
        canvas.addSubview(lensFrameView)
        canvas.panGestureRecognizer.require(toFail: lensFrameView.panRecognizer)
        // Der Finger fasst das Fenster auch im Inneren (SW-46); das Blatt rollt dann nicht.
        canvas.addGestureRecognizer(lensFrameView.interiorRecognizer)
        canvas.panGestureRecognizer.require(toFail: lensFrameView.interiorRecognizer)
        slipsView.hand = hand
        slipsView.pen.hand = hand
        slipsView.isForeign = { [weak self] point in
            guard let self else {
                return false
            }
            return self.assignmentsView.assignmentID(at: self.pagePoint(for: point)) != nil
        }
        canvas.addSubview(slipsView)
        // Wer einen Zettel zieht, rollt das Blatt nicht.
        for recognizer in [slipsView.bodyRecognizer, slipsView.edgeRecognizer] {
            canvas.panGestureRecognizer.require(toFail: recognizer)
        }
        assignmentsView.delegate = self
        canvas.addSubview(assignmentsView)
        connectSigns()
        canvas.addSubview(marksView)
        selection.attach(to: self)
        selection.isForeign = { [weak self] view in
            self?.claimsTouch(view) ?? false
        }

        shapeHold.attach(to: canvas)
        shapeHold.isAllowed = { [weak self] in
            guard let self else {
                return false
            }
            return self.isUsingTool && self.isShapeAssistOn && !self.didLongPress
        }
        shapeHold.onCommit = { [weak self] original, shape in
            self?.commitShape(original: original, shape: shape)
        }

        let observer = TouchObserver(target: nil, action: nil)
        observer.cancelsTouchesInView = false
        observer.delaysTouchesBegan = false
        observer.delaysTouchesEnded = false
        observer.delegate = self
        observer.hand = hand
        observer.handler = { [weak self, weak observer] phase, point, time in
            self?.track(phase, at: point, time: time, touchCount: observer?.activeTouchCount)
        }
        canvas.addGestureRecognizer(observer)
        touchObserver = observer
        handBlocker.guardScrolling(of: canvas)
        handBlocker.onFirstTouch = { [weak self] time in
            self?.rememberRestingPlace(at: time)
        }
        hand.add(self)
        canvas.panGestureRecognizer.addTarget(self, action: #selector(handlePull(_:)))
        NotificationCenter.default.addObserver(self, selector: #selector(appDidEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)

        addInteraction(UIPencilInteraction(delegate: self))
    }

    /// Verbindet die Gesten der Auftragszeichen mit der Fläche.
    ///
    /// Die Zeichen selbst nehmen keine Berührung an: Der Stift schreibt und radiert auf ihnen wie auf freiem Papier
    /// (SW-58). Tippen und Ziehen erkennen eigene Gesten an der Fläche, die nur Finger bekommen; zeichnen, rollen und
    /// auswählen kann derselbe Finger erst, wenn sie gescheitert sind.
    private func connectSigns() {
        assignmentsView.hand = hand
        assignmentsView.onTakeOver = { [weak self] in
            self?.cancelInput()
        }
        for recognizer in [assignmentsView.tapRecognizer, assignmentsView.moveRecognizer] {
            canvas.addGestureRecognizer(recognizer)
        }
    }

    // MARK: - Hand und Finger

    /// Merkt den Ausschnitt, bevor ein Finger ihn verändert.
    ///
    /// - Parameter time: Zeitpunkt, zu dem der Finger aufsetzte.
    private func rememberRestingPlace(at time: TimeInterval) {
        restingPlace = (canvas.contentOffset, canvas.zoomScale, time)
    }

    /// Die App geht in den Hintergrund: Liegende Berührungen enden dort, ohne dass es immer gemeldet wird.
    @objc private func appDidEnterBackground() {
        forgetTouches()
    }

    /// Vergisst liegende Berührungen und einen laufenden Zug: Seitenwechsel, Wechsel in den Hintergrund, Entfernen aus
    /// dem Fenster (SW-70).
    ///
    /// Dort kann das Ende einer Berührung ausbleiben. Bliebe ein Finger oder Stift im Handballenschutz stehen, verwürfe
    /// er alles Folgende; ein alter Ausschnitt gälte als Stelle, an die das Blatt zurückkehrt.
    func forgetTouches() {
        hand.reset()
        restingPlace = nil
        pullEdges = nil
        showPull(nil)
    }

    // MARK: - Blättern mit dem Finger

    /// `true`, wenn ein Finger blättern darf: beim Ansehen (iPhone) immer, sonst nur, wenn der Finger nicht zeichnet.
    private var allowsPulling: Bool {
        appliedTool.map { $0.isReadOnly || !$0.state.isFingerDrawingOn } ?? false
    }

    /// Verfolgt das Rollen mit dem Finger, um das Ziehen über den Rand zu erkennen.
    ///
    /// - Parameter recognizer: Rollgeste der PencilKit-Fläche.
    @objc private func handlePull(_ recognizer: UIPanGestureRecognizer) {
        pull(recognizer.state, translation: recognizer.translation(in: self), touches: recognizer.numberOfTouches)
    }

    /// Verarbeitet einen Abschnitt des Rollens: Ab der Schwelle zeigt der Rand, was das Loslassen bewirkt.
    ///
    /// Der Zug zählt nur mit einem Finger von Anfang bis Ende und nur, wenn das Blatt beim Beginn schon am Rand lag.
    ///
    /// - Parameters:
    ///   - state: Abschnitt der Geste.
    ///   - translation: Weg des Fingers seit dem Beginn.
    ///   - touches: Zahl der Finger.
    func pull(_ state: UIGestureRecognizer.State, translation: CGPoint, touches: Int) {
        switch state {
        case .began:
            let inset = canvas.adjustedContentInset
            // Es zählt die Lage beim Aufsetzen des Fingers; beim Beginn der Geste ist das Blatt schon ein Stück gefolgt.
            let start = restingPlace?.offset.x ?? canvas.contentOffset.x
            // Der Rand des Blatts gilt als erreicht, solange er im Bild liegt (SW-70): Nach leichtem Zoomen liegt das
            // Blatt sonst wenige Punkt daneben und blättert nicht.
            pullEdges = allowsPulling && touches == 1 && elementsView.draggedID == nil && !slipsView.isBusy ? SheetEdges(
                offset: start, lowest: -inset.left, highest: canvas.contentSize.width + inset.right - canvas.bounds.width,
                margin: min(inset.left, inset.right)
            ) : nil
            showPull(nil)
        case .changed:
            if touches > 1 {
                pullEdges = nil
            }
            showPull(pullEdges.flatMap { PageTurn.direction(translation: translation, edges: $0) })
        case .ended:
            let direction = pullEdges.flatMap { PageTurn.direction(translation: translation, edges: $0) }
            pullEdges = nil
            pulled = nil
            delegate?.pageCanvas(self, didPull: direction, isReleased: true)
        default:
            pullEdges = nil
            showPull(nil)
        }
    }

    /// Meldet, was das Loslassen bewirkt, sobald es sich ändert.
    ///
    /// - Parameter direction: Richtung oder `nil`.
    private func showPull(_ direction: PageTurnDirection?) {
        guard direction != pulled else {
            return
        }
        pulled = direction
        delegate?.pageCanvas(self, didPull: direction, isReleased: false)
    }

    // MARK: - Bedienungshilfen

    /// Elemente für Bedienungshilfen: die Zeichenfläche und die Textfelder und Bilder der Seite.
    ///
    /// Die PencilKit-Fläche gibt ihre Unteransichten nicht an die
    /// Bedienungshilfen weiter; deshalb nennt diese Ansicht sie selbst.
    override var accessibilityElements: [Any]? {
        get {
            [underlay, canvas] + elementsView.accessibleViews + slipsView.accessibleViews + assignmentsView.signViews + (lensFrameView.isHidden ? [] : [lensFrameView])
                + selection.accessibleViews
        }
        set {}
    }

    // MARK: - Zurück-Geste

    /// Name der Eigenschaft, unter der die Navigation ihre Zurück-Geste über der ganzen Inhaltsfläche führt.
    static let contentPopGestureKey = "interactiveContentPopGestureRecognizer"

    /// Schaltet die Zurück-Geste der Navigation ab, solange die Zeichenfläche zu sehen ist.
    ///
    /// Grund: Ein waagerechter Strich über die Seite würde sonst als
    /// „Zurück“ gedeutet und die Notiz schließen. Das Wischen vom linken
    /// Bildschirmrand und der Zurück-Knopf bleiben erhalten.
    ///
    /// - Parameter newWindow: Fenster, in das die Fläche kommt, oder `nil` beim Entfernen.
    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            setContentPopGesture(enabled: true)
            forgetTouches()
            // Ein langer Druck, der noch wartet, löst außerhalb des Fensters nichts mehr aus.
            cancelLongPress()
        }
    }

    /// Schaltet die Zurück-Geste ab, sobald die Fläche in einem Fenster liegt.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        handObserver.attach(to: window)
        if window != nil {
            setContentPopGesture(enabled: false)
        }
    }

    /// Zurück-Geste über der Inhaltsfläche einer Navigation.
    ///
    /// - Parameter object: Navigation (oder ein anderes Objekt).
    /// - Returns: Geste oder `nil`, wenn das Objekt keine solche Geste führt.
    static func contentPopGesture(of object: NSObject) -> UIGestureRecognizer? {
        guard object.responds(to: NSSelectorFromString(contentPopGestureKey)) else {
            return nil
        }
        return object.value(forKey: contentPopGestureKey) as? UIGestureRecognizer
    }

    // MARK: - Inhalt

    /// Zeigt eine Seite.
    ///
    /// - Parameters:
    ///   - pageSize: Größe der Seite in Punkt.
    ///   - paperStyle: Lineatur; bei einem Hintergrundbild wird kein Muster gezeichnet.
    ///   - background: Bild der PDF-Seite oder `nil`.
    ///   - drawing: Handschrift der Seite.
    func load(pageSize: CGSize, paperStyle: PaperStyle, background: UIImage?, drawing: PKDrawing) {
        self.pageSize = pageSize
        underlay.bounds = CGRect(origin: .zero, size: pageSize)
        elementsView.bounds = CGRect(origin: .zero, size: pageSize)
        marksView.bounds = CGRect(origin: .zero, size: pageSize)
        marksView.show([], currentIndex: nil)
        assignmentsView.bounds = CGRect(origin: .zero, size: pageSize)
        showAssignments([])
        cancelLongPress()
        revealedFrame = nil
        underlay.paperStyle = background == nil ? paperStyle : .blank
        underlay.backgroundImage = background
        previewBase = nil
        restored = nil
        selection.reset()
        isSettingDrawing = true
        // Neu aufgebaut: Die Fläche darf nichts aus einem Stand ergänzen, den sie selbst gezeichnet hatte (SW-47).
        canvas.drawing = drawing.rebuilt
        isSettingDrawing = false
        knownStrokeCount = drawing.strokes.count
        endedWithHold = false
        canvas.undoManager?.removeAllActions()
        mirror?.sheetDidShow(drawing)
        fittedSize = .zero
        fitToWidth()
    }

    /// Ändert Papier und Größe der gezeigten Seite, ohne die Handschrift anzufassen.
    ///
    /// - Parameters:
    ///   - pageSize: neue Größe der Seite.
    ///   - paperStyle: neue Lineatur.
    func updatePaper(pageSize: CGSize, paperStyle: PaperStyle) {
        let sizeChanged = pageSize != self.pageSize
        self.pageSize = pageSize
        underlay.bounds = CGRect(origin: .zero, size: pageSize)
        elementsView.bounds = CGRect(origin: .zero, size: pageSize)
        marksView.bounds = CGRect(origin: .zero, size: pageSize)
        assignmentsView.bounds = CGRect(origin: .zero, size: pageSize)
        if underlay.backgroundImage == nil {
            underlay.paperStyle = paperStyle
        }
        // Papier und PDF-Seite werden nur neu gezeichnet, wenn sie sich geändert haben – nicht bei jedem Textfeld (SW-65).
        if sizeChanged {
            underlay.setNeedsDisplay()
            showAssignments(shownAssignments)
            fittedSize = .zero
            fitToWidth()
        }
    }

    /// Setzt Werkzeug, Eingabeart und Lineal nach dem Zustand der Stiftleiste.
    ///
    /// - Parameters:
    ///   - state: Zustand der Stiftleiste.
    ///   - isRulerOn: Lineal einblenden (nur mit Stift).
    ///   - isReadOnly: `true` sperrt das Zeichnen (iPhone).
    func apply(_ state: ToolboxState, isRulerOn: Bool, isReadOnly: Bool) {
        let setting = AppliedTool(state: state, isRulerOn: isRulerOn, isReadOnly: isReadOnly)
        guard setting != appliedTool else {
            return
        }
        appliedTool = setting
        isShapeAssistOn = state.isShapeAssistOn
        canvas.tool = InkMapping.tool(for: state)
        // Beim Ansehen (iPhone) zeichnet der Finger nie: Mit „anyInput“ gehörte ein Finger PencilKit, und das Blatt rollte erst mit zweien.
        canvas.drawingPolicy = state.isFingerDrawingOn && !isReadOnly ? .anyInput : .pencilOnly
        lensFrameView.allowsInteriorDrag = !state.isFingerDrawingOn && !isReadOnly
        slipsView.apply(state, isReadOnly: isReadOnly)
        hand.isActive = !state.isFingerDrawingOn && !isReadOnly
        // Ein Finger zieht das Blatt auch dann über den Rand, wenn es ganz in die Breite passt.
        canvas.alwaysBounceHorizontal = isReadOnly || !state.isFingerDrawingOn
        canvas.isDirectionalLockEnabled = canvas.alwaysBounceHorizontal
        canvas.isRulerActive = isRulerOn && state.activeTool == .pen && !isReadOnly
        // Ein anderes Werkzeug beendet die Auswahl; ein wartendes Symbol wartet weiter.
        selection.clear()
        updateInput()
    }

    /// Sperrt oder erlaubt Zeichnen, Auswahllinie und das Bearbeiten von Textfeldern und Bildern nach Werkzeug und Zustand der Auswahl.
    ///
    /// Verarbeitung: Gezeichnet wird mit Stift und Radierer. Mit dem Lasso
    /// zeichnet die eigene Auswahllinie. Solange ein Symbol auf einen Tipp
    /// wartet, wird weder gezeichnet noch ein Element bedient – der Tipp
    /// setzt nur das Symbol.
    private func updateInput() {
        guard let tool = appliedTool else {
            return
        }
        let active = tool.state.activeTool
        let isPlacing = selection.isPlacing
        canvas.drawingGestureRecognizer.isEnabled = !tool.isReadOnly && !isInkLocked && active != .elements && active != .lasso && !isPlacing
        selection.allowsFingers = tool.state.isFingerDrawingOn
        selection.isLassoOn = !tool.isReadOnly && !isInkLocked && active == .lasso && !isPlacing
        let editsElements = (tool.isReadOnly || active == .elements) && !isPlacing
        if elementsView.isEditingEnabled != editsElements {
            elementsView.isEditingEnabled = editsElements
        }
        if editsElements {
            canvas.bringSubviewToFront(elementsView)
        } else {
            canvas.insertSubview(elementsView, aboveSubview: underlay)
        }
        raiseOverlays()
    }

    /// Legt die Zeichen der Aufträge, darüber die Fundstellen der Suche, – solange er zu sehen ist – den Rahmen der Lupe und zuoberst die Auswahl über alles andere auf der Seite.
    private func raiseOverlays() {
        canvas.bringSubviewToFront(slipsView)
        canvas.bringSubviewToFront(assignmentsView)
        canvas.bringSubviewToFront(marksView)
        if !lensFrameView.isHidden {
            canvas.bringSubviewToFront(lensFrameView)
        }
        selection.overlays.forEach(canvas.bringSubviewToFront)
    }

    /// Prüft, ob eine Ansicht der Seite Berührungen für sich beansprucht, sodass dort keine Auswahllinie beginnt.
    ///
    /// - Parameter view: Ansicht, die die Berührung trifft.
    /// - Returns: `true` für den Rahmen der Lupe. Auf dem Zeichen eines Auftrags wählt der Stift aus wie auf freiem Papier.
    func claimsTouch(_ view: UIView?) -> Bool {
        view.map { $0.isDescendant(of: lensFrameView) || $0.isDescendant(of: slipsView) } ?? false
    }

    // MARK: - Textfelder und Bilder

    /// Zeigt die Textfelder und Bilder der Seite.
    ///
    /// - Parameters:
    ///   - elements: Elemente in Zeichenreihenfolge.
    ///   - images: Bilder der Bildelemente nach Dateiname.
    func showElements(_ elements: [PageElement], images: [String: UIImage]) {
        elementsView.show(elements, images: images)
        knownElements = elementsView.elements
    }

    /// Mitte des sichtbaren Ausschnitts in Seitenkoordinaten.
    var visibleCenter: CGPoint {
        let zoom = max(canvas.zoomScale, 0.01)
        let center = CGPoint(x: canvas.contentOffset.x + canvas.bounds.width / 2, y: canvas.contentOffset.y + canvas.bounds.height / 2)
        return CGPoint(
            x: min(max(center.x / zoom, 0), pageSize.width),
            y: min(max(center.y / zoom, 0), pageSize.height)
        )
    }

    /// Macht Textfelder und Bilder bedienbar und legt sie über die Handschrift.
    private func enableElementEditing() {
        elementsView.isEditingEnabled = true
        canvas.bringSubviewToFront(elementsView)
        raiseOverlays()
    }

    // MARK: - Fundstellen der Suche

    /// Ordnet die Fundstellen der Seite: rechnet die Stellen in Textfeldern in Rahmen um und bringt alles in Lesereihenfolge.
    ///
    /// - Parameters:
    ///   - layoutMarks: Fundstellen in Handschrift und PDF-Text.
    ///   - elementRanges: Stellen in den Textfeldern nach Kennung des Textfelds.
    /// - Returns: alle Fundstellen in Lesereihenfolge.
    func resolveSearchMarks(layoutMarks: [SearchMark], elementRanges: [UUID: [NSRange]]) -> [SearchMark] {
        var marks = layoutMarks
        for (id, ranges) in elementRanges {
            marks += elementsView.textRects(for: id, ranges: ranges).map { SearchMark(frame: PageFrame($0), origin: .element(id)) }
        }
        return NoteSearch.ordered(marks)
    }

    /// Zeigt die Fundstellen über der Seite.
    ///
    /// - Parameters:
    ///   - marks: Fundstellen in Lesereihenfolge.
    ///   - currentIndex: Position der aktuellen Fundstelle oder `nil`.
    func showSearchMarks(_ marks: [SearchMark], currentIndex: Int?) {
        marksView.show(marks, currentIndex: currentIndex)
        raiseOverlays()
        if marks.isEmpty {
            revealedFrame = nil
        }
    }

    /// Rollt die Seite so, dass ein Rahmen zwischen den Leisten am oberen und unteren Rand zu sehen ist.
    ///
    /// Liegt der Rahmen schon im freien Bereich, bleibt die Seite stehen; der Zoom ändert sich nie.
    /// Hat die Fläche noch keine Größe oder wird das Blatt danach neu eingepasst
    /// (die Seitenleiste weicht der geöffneten Notiz), wird der Rahmen dann gezeigt.
    ///
    /// - Parameters:
    ///   - frame: Rahmen in Seitenkoordinaten, z. B. einer Fundstelle.
    ///   - animated: `true` rollt weich.
    func reveal(_ frame: PageFrame, animated: Bool) {
        revealedFrame = frame
        guard canvas.bounds.width > 0, canvas.bounds.height > 0 else {
            return
        }
        canvas.setContentOffset(revealOffset(for: frame), animated: animated)
    }

    /// Lage des Ausschnitts, in der ein Rahmen im freien Bereich zu sehen ist.
    ///
    /// - Parameter frame: Rahmen in Seitenkoordinaten.
    /// - Returns: Versatz der Fläche; der aktuelle, wenn der Rahmen schon zu sehen ist.
    func revealOffset(for frame: PageFrame) -> CGPoint {
        let zoom = canvas.zoomScale
        let rect = CGRect(x: frame.x * zoom, y: frame.y * zoom, width: frame.width * zoom, height: frame.height * zoom)
            .insetBy(dx: -Self.margin, dy: -Self.margin)
        let inset = canvas.adjustedContentInset
        var offset = canvas.contentOffset
        let freeTop = safeAreaInsets.top + max(Self.topBarSpace, topCover + Self.margin)
        let freeBottom = max(canvas.bounds.height - safeAreaInsets.bottom - Self.bottomSpace, freeTop + 1)
        if rect.maxY - offset.y > freeBottom {
            offset.y = rect.maxY - freeBottom
        }
        if rect.minY - offset.y < freeTop {
            offset.y = rect.minY - freeTop
        }
        if rect.maxX - offset.x > canvas.bounds.width {
            offset.x = rect.maxX - canvas.bounds.width
        }
        if rect.minX - offset.x < 0 {
            offset.x = rect.minX
        }
        let lowestY = -inset.top
        let highestY = max(canvas.contentSize.height + inset.bottom - canvas.bounds.height, lowestY)
        let lowestX = -inset.left
        let highestX = max(canvas.contentSize.width + inset.right - canvas.bounds.width, lowestX)
        return CGPoint(x: min(max(offset.x, lowestX), highestX), y: min(max(offset.y, lowestY), highestY))
    }

    /// Wartezeit, bevor die Eingabe in einem neuen Textfeld beginnt. Das Menü, aus dem das
    /// Textfeld eingefügt wurde, schließt sich erst und nimmt der Eingabe dabei die Tastatur;
    /// deshalb wird nach der doppelten Zeit noch einmal geprüft und die Eingabe nötigenfalls neu begonnen.
    static let editingDelay: TimeInterval = 0.5

    /// Fügt in der Mitte des sichtbaren Ausschnitts ein leeres Textfeld ein und beginnt die Eingabe.
    func insertText() {
        enableElementEditing()
        let size = PageElementsView.newTextSize
        let center = visibleCenter
        let frame = PageFrame(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
            .staggered(past: elementsView.elements.map(\.frame))
            .clamped(to: PageSize(pageSize))
        let element = PageElement.text(frame: frame, text: "")
        elementsView.add(element, image: nil, editing: false)
        for attempt in 1...2 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.editingDelay * Double(attempt)) { [weak self] in
                guard let elements = self?.elementsView, elements.selectedID == element.id, !elements.isEditing(element.id) else {
                    return
                }
                elements.beginEditing(element.id)
            }
        }
    }

    /// Fügt in der Mitte des sichtbaren Ausschnitts ein Bild ein.
    ///
    /// - Parameters:
    ///   - image: Bild.
    ///   - attachment: Dateiname des Bilds im Anhangsordner.
    func insertImage(_ image: UIImage, attachment: String) {
        enableElementEditing()
        let longest = max(image.size.width, image.size.height, 1)
        let scale = min(PageElementsView.newImageSide / longest, 1)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let center = visibleCenter
        let frame = PageFrame(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
            .staggered(past: elementsView.elements.map(\.frame))
            .clamped(to: PageSize(pageSize))
        elementsView.add(.image(frame: frame, attachment: attachment), image: image, editing: false)
    }

    /// Wartet mit einem Symbol auf einen Tipp; der Tipp setzt seine Mitte (SW-38).
    ///
    /// Verarbeitung: Solange gewartet wird, wird nicht gezeichnet. Das Symbol
    /// kommt als echte Striche in einem Schritt hinzu – „Rückgängig“ nimmt
    /// es ganz zurück – und erscheint ausgewählt im Rahmen, sodass sich Lage
    /// und Größe sofort ändern lassen.
    ///
    /// - Parameters:
    ///   - template: Vorlage aus „Zeichnen lernen“.
    ///   - pen: Stift, dessen Art, Farbe und Stärke die Striche bekommen.
    ///   - done: wird aufgerufen, wenn das Warten endet – `true` nach dem Einfügen, `false` nach dem Abbrechen.
    func beginPlacing(_ template: SketchTemplate, pen: PenPreset, done: @escaping (Bool) -> Void) {
        elementsView.endEditing(true)
        elementsView.select(nil)
        selection.beginPlacing(template, pen: pen, done: done)
    }

    /// Wartet mit einer Form auf einen Tipp; dort erscheint sie, gewählt und mit Griffen (SW-61).
    ///
    /// - Parameters:
    ///   - style: Aussehen.
    ///   - done: wird aufgerufen, wenn das Warten endet – `true` nach dem Einfügen, `false` nach dem Abbrechen.
    func beginPlacing(_ style: ShapeLook, done: @escaping (Bool) -> Void) {
        elementsView.endEditing(true)
        elementsView.select(nil)
        selection.beginPlacing({ [weak self] point in
            guard let self else {
                return
            }
            self.enableElementEditing()
            self.elementsView.addShape(style, at: self.pagePoint(for: point))
        }, done: done)
    }

    // MARK: - Notizzettel

    /// Zeigt die Notizzettel der Seite und nimmt ihre Schritte in die Rückgängig-Folge des Blatts auf.
    ///
    /// - Parameter board: Zustand der Zettel.
    func showSlips(_ board: SlipBoard) {
        if slipsView.board !== board {
            board.onStep = { [weak self, weak board] step in
                guard let self, let board else {
                    return
                }
                self.recordSlipStep(step, on: board)
            }
            board.isBusy = { [weak self] in
                self?.slipsView.isBusy ?? false
            }
        }
        let wasSelected = hasSelectedSlip
        slipsView.show(board, pageSize: pageSize)
        if wasSelected != hasSelectedSlip {
            updateLayout()
        }
    }

    /// `true`, solange ein Notizzettel gewählt ist.
    private var hasSelectedSlip: Bool {
        slipsView.board?.selectedID != nil
    }

    /// Merkt einen Schritt an einem Zettel; jeder steht für sich, auch wenn mehrere im selben Augenblick entstehen (Originalstrich und Form).
    ///
    /// - Parameters:
    ///   - step: Schritt.
    ///   - board: Zustand der Zettel.
    private func recordSlipStep(_ step: SlipStep, on board: SlipBoard) {
        lastActivity = uptime
        let manager = canvas.undoManager
        guard let manager, manager.groupingLevel == 0 else {
            registerSlipStep(step, on: board, isUndo: true)
            delegate?.pageCanvasDidChangeSlips(self)
            return
        }
        let grouped = manager.groupsByEvent
        manager.groupsByEvent = false
        manager.beginUndoGrouping()
        registerSlipStep(step, on: board, isUndo: true)
        manager.endUndoGrouping()
        manager.groupsByEvent = grouped
        delegate?.pageCanvasDidChangeSlips(self)
    }

    /// Meldet einen Schritt bei der Rückgängig-Folge des Blatts an; beim Anwenden entsteht der Gegenschritt.
    ///
    /// - Parameters:
    ///   - step: Schritt.
    ///   - board: Zustand der Zettel.
    ///   - isUndo: Richtung, in die er angewandt wird.
    private func registerSlipStep(_ step: SlipStep, on board: SlipBoard, isUndo: Bool) {
        canvas.undoManager?.registerUndo(withTarget: self) { [weak board] target in
            guard let board else {
                return
            }
            target.registerSlipStep(step, on: board, isUndo: !isUndo)
            board.apply(step, isUndo: isUndo)
        }
    }

    /// Wartet mit einem Notizzettel auf einen Tipp; dort entsteht er und ist gewählt.
    ///
    /// - Parameters:
    ///   - color: Farbe.
    ///   - done: wird aufgerufen, wenn das Warten endet – `true` nach dem Einfügen, `false` nach dem Abbrechen.
    func beginPlacing(_ color: StickyColor, done: @escaping (Bool) -> Void) {
        elementsView.endEditing(true)
        elementsView.select(nil)
        selection.beginPlacing({ [weak self] point in
            guard let self, let board = self.slipsView.board else {
                return
            }
            board.add(color, at: self.pagePoint(for: point), on: PageSize(self.pageSize))
        }, done: done)
    }

    /// Merkt eine Änderung an den Formen als Schritt der Rückgängig-Folge des Blatts.
    ///
    /// - Parameters:
    ///   - step: Schritt.
    ///   - isUndo: Richtung, in die „Rückgängig“ ihn anwendet.
    private func registerShapeStep(_ step: ShapeStep, isUndo: Bool) {
        canvas.undoManager?.registerUndo(withTarget: self) { target in
            // Beim Zurücknehmen angemeldet, landet der Gegenschritt in der Folge von „Wiederholen“.
            target.registerShapeStep(step, isUndo: !isUndo)
            target.isApplyingStep = true
            target.elementsView.replace(step.applied(to: target.elementsView.elements, isUndo: isUndo))
            target.isApplyingStep = false
        }
    }

    /// Beendet das Warten auf einen Tipp, ohne ein Symbol einzufügen.
    func cancelPlacing() {
        selection.cancelPlacing()
    }

    /// Gibt geänderte Elemente weiter.
    func elementsViewDidChange(_ view: PageElementsView) {
        if !isApplyingStep, let step = ShapeStep(from: knownElements, to: view.elements) {
            registerShapeStep(step, isUndo: true)
        }
        knownElements = view.elements
        delegate?.pageCanvas(self, didChange: view.elements)
        if let id = view.selectedID, view.isEditing(id) {
            revealSelectedElement(animated: false)
        }
    }

    /// Gibt die geänderte Auswahl weiter.
    func elementsViewDidChangeSelection(_ view: PageElementsView) {
        delegate?.pageCanvas(self, didSelect: view.selectedElement)
        updateLayout()
        revealSelectedElement(animated: true)
    }

    /// Rollt die Seite so, dass das gewählte Element über den Leisten am unteren Rand (und der Tastatur) zu sehen ist.
    ///
    /// Liegt das Element schon ganz im freien Bereich, bleibt die Seite stehen.
    ///
    /// - Parameter animated: `true` rollt weich.
    func revealSelectedElement(animated: Bool) {
        guard let frame = elementsView.selectedElement?.frame, canvas.bounds.height > 0 else {
            return
        }
        let zoom = canvas.zoomScale
        let top = CGFloat(frame.y) * zoom
        let bottom = CGFloat(frame.y + frame.height) * zoom
        let freeTop = safeAreaInsets.top + Self.margin
        let freeBottom = canvas.bounds.height - safeAreaInsets.bottom - Self.elementBarSpace
        var offset = canvas.contentOffset
        if bottom - offset.y > freeBottom {
            offset.y = bottom - freeBottom
        }
        if top - offset.y < freeTop {
            offset.y = top - freeTop
        }
        let inset = canvas.adjustedContentInset
        let lowest = -inset.top
        let highest = max(canvas.contentSize.height + inset.bottom - canvas.bounds.height, lowest)
        offset.y = min(max(offset.y, lowest), highest)
        if abs(offset.y - canvas.contentOffset.y) > 0.5 {
            canvas.setContentOffset(offset, animated: animated)
        }
    }

    // MARK: - Zoom und Lage

    /// Passt das Blatt beim ersten Aufbau und nach Änderungen der Breite (Drehen, geteilte Ansicht) neu ein.
    ///
    /// Ändert sich nur die Höhe (Tastatur, Lupenleiste), bleiben Zoom und Ausschnitt erhalten; ein gewähltes Element
    /// und sonst der Rahmen der Lupe werden sichtbar gehalten.
    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.width != fittedSize.width {
            fitToWidth()
        } else if bounds.height != fittedSize.height {
            fittedSize = bounds.size
            updateLayout()
            guard restored == nil else {
                applyRestoredViewport()
                return
            }
            revealSelectedElement(animated: false)
            if elementsView.selectedID == nil {
                revealLens(animated: false)
            }
        }
    }

    /// Zoomt so, dass das Blatt die Breite der Ansicht füllt, und springt an den Seitenanfang.
    func fitToWidth() {
        guard bounds.width > 2 * Self.margin, bounds.height > 2 * Self.margin, pageSize.width > 0, pageSize.height > 0 else {
            return
        }
        fittedSize = bounds.size
        let widthScale = (bounds.width - 2 * Self.margin) / pageSize.width
        let heightScale = (bounds.height - 2 * Self.margin) / pageSize.height
        canvas.minimumZoomScale = min(widthScale, heightScale) * 0.8
        canvas.maximumZoomScale = max(widthScale * 4, 4)
        canvas.zoomScale = widthScale
        updateLayout()
        canvas.contentOffset = CGPoint(x: -canvas.adjustedContentInset.left, y: -canvas.adjustedContentInset.top)
        if restored != nil {
            applyRestoredViewport()
        } else if let revealedFrame {
            canvas.contentOffset = revealOffset(for: revealedFrame)
        } else if let lensWindow {
            canvas.contentOffset = revealOffset(for: PageFrame(lensWindow))
        }
        refreshContentScale()
    }

    // MARK: - Ausschnitt merken und wiederherstellen

    /// Zeit nach dem Start, in der sich Leisten und Lupenleiste noch einrichten; danach gehört der Ausschnitt dem Nutzer.
    static let restoreTime: Duration = .milliseconds(1500)

    /// Gezeigter Ausschnitt der Seite.
    ///
    /// - Parameter pageID: Kennung der gezeigten Seite.
    /// - Returns: Ausschnitt; `nil`, solange die Fläche keine Größe hat oder ein gemerkter Ausschnitt noch eingerichtet wird.
    func viewport(of pageID: UUID) -> SheetViewport? {
        guard restored == nil, canvas.bounds.width > 0, canvas.zoomScale > 0 else {
            return nil
        }
        let zoom = canvas.zoomScale
        return SheetViewport(
            pageID: pageID, origin: CGPoint(x: canvas.contentOffset.x / zoom, y: canvas.contentOffset.y / zoom),
            zoom: Double(zoom), viewWidth: Double(canvas.bounds.width)
        )
    }

    /// Zeigt nach dem Start denselben Ausschnitt wie zuletzt.
    ///
    /// Die Leisten und die Lupenleiste erscheinen erst nach dem Blatt und ändern dabei seinen Rand und seine Höhe;
    /// solange sie sich einrichten, wird der Ausschnitt jedes Mal neu gesetzt. Die erste Berührung beendet das.
    ///
    /// - Parameter viewport: gemerkter Ausschnitt der gezeigten Seite.
    func restore(_ viewport: SheetViewport) {
        restored = viewport
        applyRestoredViewport()
        Task { [weak self] in
            try? await Task.sleep(for: Self.restoreTime)
            self?.finishRestoring()
        }
    }

    /// Ab jetzt gehört der Ausschnitt dem Nutzer.
    func finishRestoring() {
        guard restored != nil else {
            return
        }
        restored = nil
        delegate?.pageCanvasDidMove(self)
    }

    /// Setzt Zoom und Lage des gemerkten Ausschnitts, soweit die Fläche schon eine Größe hat.
    private func applyRestoredViewport() {
        guard let restored, bounds.width > 2 * Self.margin, let zoom = restored.zoom(forWidth: Double(bounds.width)) else {
            return
        }
        canvas.zoomScale = min(max(CGFloat(zoom), canvas.minimumZoomScale), canvas.maximumZoomScale)
        updateLayout()
        let inset = canvas.adjustedContentInset
        let scale = canvas.zoomScale
        let lowest = CGPoint(x: -inset.left, y: -inset.top)
        let highest = CGPoint(
            x: max(canvas.contentSize.width + inset.right - canvas.bounds.width, lowest.x),
            y: max(canvas.contentSize.height + inset.bottom - canvas.bounds.height, lowest.y)
        )
        canvas.contentOffset = CGPoint(
            x: min(max(restored.origin.x * scale, lowest.x), highest.x), y: min(max(restored.origin.y * scale, lowest.y), highest.y)
        )
        refreshContentScale()
    }

    /// Meldet Rollen und Zoomen.
    ///
    /// - Parameter scrollView: PencilKit-Fläche.
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if restored == nil {
            delegate?.pageCanvasDidMove(self)
        }
    }

    /// Legt Blatt, Inhaltsgröße und Ränder zur aktuellen Zoomstufe fest.
    private func updateLayout() {
        let zoom = canvas.zoomScale
        let content = CGSize(width: pageSize.width * zoom, height: pageSize.height * zoom)
        canvas.contentSize = content
        for sheet in [underlay, elementsView, assignmentsView, marksView] {
            sheet.transform = CGAffineTransform(scaleX: zoom, y: zoom)
            sheet.center = CGPoint(x: content.width / 2, y: content.height / 2)
        }
        let horizontal = max((bounds.width - content.width) / 2, Self.margin)
        // Die Leisten zählen als Rand der Anzeige: Das Blatt lässt sich ganz unter ihnen hervorschieben (SW-31).
        slipsView.frame = CGRect(origin: .zero, size: content)
        slipsView.layout(zoom: zoom, inkScale: nil)
        let bottomCover = elementsView.selectedID == nil && !hasSelectedSlip ? Self.bottomSpace : Self.elementBarSpace
        let visibleHeight = bounds.height - safeAreaInsets.top - safeAreaInsets.bottom - topCover
        let vertical = max((visibleHeight - content.height) / 2, Self.margin)
        canvas.contentInset = UIEdgeInsets(top: vertical + topCover, left: horizontal, bottom: vertical + bottomCover, right: horizontal)
        layoutLensFrame()
        selection.layout()
    }

    /// Zeichnet das Blatt in der zur Zoomstufe passenden Auflösung neu.
    private func refreshContentScale() {
        let screenScale = window?.screen.scale ?? traitCollection.displayScale
        let scale = min(max(screenScale, 1) * canvas.zoomScale, Self.maximumContentScale)
        underlay.contentScaleFactor = scale
        underlay.setNeedsDisplay()
        elementsView.setContentScale(scale)
        slipsView.layout(zoom: canvas.zoomScale, inkScale: scale)
        assignmentsView.setContentScale(scale)
    }

    /// Hält Blatt und Ränder beim Zoomen passend.
    ///
    /// - Parameter scrollView: PencilKit-Fläche.
    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        updateLayout()
    }

    /// Schärft das Blatt nach dem Zoomen.
    ///
    /// - Parameters:
    ///   - scrollView: PencilKit-Fläche.
    ///   - view: gezoomte Ansicht.
    ///   - scale: erreichte Zoomstufe.
    func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
        refreshContentScale()
    }

    // MARK: - Schreibpausen

    /// Aktuelle Betriebszeit in Sekunden (dieselbe Uhr wie die Zeitpunkte der Berührungen).
    private var uptime: TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }

    /// `true`, wenn gerade keine Eingabe läuft und die letzte lange genug zurückliegt.
    var isIdle: Bool {
        !hasActiveTouch && !isUsingTool && !slipsView.isBusy && !selection.isDragging && mirror?.isBusy != true && uptime - lastActivity >= Self.quietTime
    }

    /// Führt eine Aktion aus, sobald auf der Fläche nicht geschrieben wird.
    ///
    /// Verarbeitung: In einer Schreibpause sofort; sonst wird gewartet und
    /// in kurzen Abständen neu geprüft. Eine frühere wartende Aktion wird ersetzt.
    ///
    /// - Parameter action: Aktion, z. B. das Übernehmen fremder Striche.
    func whenIdle(_ action: @escaping () -> Void) {
        guard !isIdle else {
            idleAction = nil
            action()
            return
        }
        idleAction = action
        guard idleTimer == nil else {
            return
        }
        idleTimer = IdlePoll.start(for: self) { $0.runIdleActionIfPossible() }
    }

    /// Führt die wartende Aktion aus, wenn die Schreibpause erreicht ist.
    func runIdleActionIfPossible() {
        guard isIdle else {
            return
        }
        idleTimer?.invalidate()
        idleTimer = nil
        let action = idleAction
        idleAction = nil
        action?()
    }

    /// Zeigt eine Zeichnung, in die Striche eines anderen Geräts eingeflossen sind.
    ///
    /// Zoom und Ausschnitt bleiben stehen. Die Rückgängig-Folge wird geleert:
    /// Ihre Schritte beziehen sich auf den Stand vor der Übernahme und
    /// würden die fremden Striche sonst wieder entfernen.
    ///
    /// - Parameter drawing: zusammengeführte Zeichnung.
    func adoptExternalDrawing(_ drawing: PKDrawing) {
        isSettingDrawing = true
        // Neu aufgebaut: Die Fläche darf nichts aus einem Stand ergänzen, den sie selbst gezeichnet hatte (SW-47).
        canvas.drawing = drawing.rebuilt
        isSettingDrawing = false
        knownStrokeCount = drawing.strokes.count
        endedWithHold = false
        canvas.undoManager?.removeAllActions()
        mirror?.sheetDidShow(drawing)
        selection.revalidate()
    }

    /// PencilKit beginnt, ein Werkzeug zu führen.
    ///
    /// - Parameter canvasView: PencilKit-Fläche.
    func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) {
        isUsingTool = true
        WritingActivity.shared.note()
    }

    /// PencilKit hat das Werkzeug abgesetzt.
    ///
    /// - Parameter canvasView: PencilKit-Fläche.
    func canvasViewDidEndUsingTool(_ canvasView: PKCanvasView) {
        isUsingTool = false
        WritingActivity.shared.note()
        lastActivity = uptime
    }

    // MARK: - Änderungen der Zeichnung

    /// Verfolgt eine Berührung für die Erkennung des ruhig gehaltenen Stifts, des langen Drucks und der Schreibpausen.
    ///
    /// - Parameters:
    ///   - phase: Abschnitt der Berührung.
    ///   - point: Ort in der Fläche.
    ///   - time: Zeitpunkt in Sekunden.
    ///   - touchCount: Anzahl der Berührungen, die nach diesem Abschnitt auf der Fläche liegen;
    ///     `nil` steht für eine einzelne Berührung.
    func track(_ phase: TouchObserver.Phase, at point: CGPoint, time: TimeInterval, touchCount: Int? = nil) {
        let touchCount = touchCount ?? (phase == .ended ? 0 : 1)
        switch phase {
        case .began:
            finishRestoring()
            hasActiveTouch = true
            endedWithHold = false
            holdTracker.began(at: point, time: time)
            cancelLongPress()
            didLongPress = false
            guard touchCount <= 1 else {
                touchStart = nil
                // Zwei Finger verschieben die Fläche; eine begonnene Auswahllinie endet, eine Form am Stift steht fest.
                selection.cancelTrace()
                shapeHold.interrupt()
                return
            }
            shapeHold.began(at: point, time: time)
            touchStart = (point, time)
            touchTravel = 0
            if canLongPress(at: point) {
                isLongPressPending = true
                startLongPressTimer()
            }
        case .moved:
            holdTracker.moved(to: point, time: time)
            if touchCount > 1 {
                shapeHold.interrupt()
            } else {
                shapeHold.moved(to: point, time: time)
            }
            if let start = touchStart {
                touchTravel = max(touchTravel, hypot(point.x - start.point.x, point.y - start.point.y))
            }
            if touchTravel > Self.longPressTolerance || touchCount > 1 {
                cancelLongPress()
            }
        case .ended:
            cancelLongPress()
            hasActiveTouch = touchCount > 0
            lastActivity = uptime
            if shapeHold.ended(time: time) {
                // Die Form ist schon umgewandelt und übergeben: kein zweites Erkennen, kein Tipp.
                _ = holdTracker.ended(time: time)
                endedWithHold = false
                touchStart = nil
                return
            }
            endedWithHold = holdTracker.ended(time: time) && !didLongPress
            if let start = touchStart, !didLongPress, time - start.time <= Self.tapDuration,
               max(touchTravel, hypot(point.x - start.point.x, point.y - start.point.y)) <= Self.tapDistance {
                let isTaken = selection.tap(at: point) || slipsView.covers(pagePoint(for: point))
                if !isTaken {
                    slipsView.board?.select(nil)
                }
                delegate?.pageCanvasDidTap(self)
                if !isTaken {
                    aimLens(at: point, touchType: touchObserver?.lastTouchType ?? .direct)
                }
            }
            touchStart = nil
        case .discarded:
            // Die Hand, nicht der Finger: kein Tipp, kein langer Druck, keine Form.
            cancelLongPress()
            shapeHold.interrupt()
            _ = holdTracker.ended(time: time)
            endedWithHold = false
            hasActiveTouch = false
            touchStart = nil
        }
    }

    /// Setzt das Fenster der Lupe an die Stelle eines Fingertipps (SW-57).
    ///
    /// Nur, wenn die Lupe offen ist und der Finger nicht zeichnet; ein Tipp im Fenster, auf ein Auftragszeichen, ein
    /// Textfeld oder ein Bild und neben das Blatt ändert nichts.
    ///
    /// - Parameters:
    ///   - point: Ort in der Fläche.
    ///   - touchType: Finger oder Stift.
    func aimLens(at point: CGPoint, touchType: UITouch.TouchType) {
        guard let lensWindow, touchType == .direct, let tool = appliedTool, !tool.isReadOnly, !tool.state.isFingerDrawingOn, !selection.isPlacing else {
            return
        }
        let onPage = pagePoint(for: point)
        guard CGRect(origin: .zero, size: pageSize).contains(onPage), !lensWindow.contains(onPage),
              lensFrameView.mode(at: canvas.convert(point, to: lensFrameView)) == nil,
              assignmentsView.assignmentID(at: onPage) == nil,
              !elementsView.elements.contains(where: { $0.kind != .shape && $0.frame.cgRect.contains(onPage) }) else {
            return
        }
        delegate?.pageCanvas(self, didAimLensAt: onPage)
    }

    // MARK: - Langer Druck

    /// Stelle der Seite, an der ein Ort der Fläche liegt.
    ///
    /// - Parameter point: Ort in der Fläche (Inhaltskoordinaten der PencilKit-Fläche).
    /// - Returns: Ort in Seitenkoordinaten.
    func pagePoint(for point: CGPoint) -> CGPoint {
        let zoom = max(canvas.zoomScale, 0.01)
        return CGPoint(x: point.x / zoom, y: point.y / zoom)
    }

    /// Rahmen in der Zeichenfläche, an dem ein Rahmen der Seite gerade zu sehen ist.
    ///
    /// - Parameter rect: Rahmen in Seitenkoordinaten.
    /// - Returns: Rahmen in den Koordinaten dieser Ansicht.
    func viewRect(forPageRect rect: CGRect) -> CGRect {
        let zoom = canvas.zoomScale
        let content = CGRect(x: rect.minX * zoom, y: rect.minY * zoom, width: rect.width * zoom, height: rect.height * zoom)
        return canvas.convert(content, to: self)
    }

    /// Prüft, ob eine Berührung an einem Ort ein langer Druck werden kann.
    ///
    /// Der lange Druck gilt mit den Stiften und dem Radierer und beim Ansehen
    /// (iPhone), nicht mit dem Lasso und nicht im Modus „Textfelder und Bilder“;
    /// nur auf dem Blatt, nicht auf einem Textfeld oder Bild, nicht auf dem Zeichen eines Auftrags,
    /// nicht auf dem Rand des Rahmens der Lupe, nicht auf einer Auswahl und nicht, solange ein Symbol auf einen Tipp wartet.
    ///
    /// - Parameter point: Ort in der Fläche.
    /// - Returns: `true`, wenn dort ein langer Druck möglich ist.
    func canLongPress(at point: CGPoint) -> Bool {
        guard let tool = appliedTool else {
            return false
        }
        guard tool.isReadOnly || tool.state.activeTool == .pen || tool.state.activeTool == .eraser else {
            return false
        }
        guard !selection.isPlacing, !selection.covers(point) else {
            return false
        }
        let onPage = pagePoint(for: point)
        guard CGRect(origin: .zero, size: pageSize).contains(onPage) else {
            return false
        }
        // Über einer Form schreibt und drückt der Stift wie auf freiem Papier.
        // Auf einem Notizzettel gilt die Berührung ihm.
        if slipsView.covers(onPage) {
            return false
        }
        if elementsView.elements.contains(where: { ($0.kind != .shape || tool.isReadOnly) && $0.frame.cgRect.contains(onPage) }) {
            return false
        }
        if !lensFrameView.isHidden, lensFrameView.mode(at: canvas.convert(point, to: lensFrameView)) != nil {
            return false
        }
        // Fasst der Finger das Fenster der Lupe im Inneren, wird daraus kein langer Druck (SW-46).
        if lensFrameView.acceptsInterior(touchObserver?.lastTouchType ?? .pencil, at: canvas.convert(point, to: lensFrameView), view: nil) {
            return false
        }
        // Der Stift schreibt und drückt auf einem Auftragszeichen wie auf freiem Papier; der Finger öffnet oder verschiebt es.
        return touchObserver?.lastTouchType == .pencil || assignmentsView.assignmentID(at: onPage) == nil
    }

    /// Beginnt zu warten, ob die Berührung zum langen Druck wird.
    private func startLongPressTimer() {
        let timer = Timer(timeInterval: Self.longPressDuration, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.longPressTimerFired()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        longPressTimer = timer
    }

    /// Beendet das Warten auf einen langen Druck.
    func cancelLongPress() {
        longPressTimer?.invalidate()
        longPressTimer = nil
        isLongPressPending = false
    }

    /// Die Dauer des langen Drucks ist erreicht: verwirft den begonnenen Strich und meldet die Stelle.
    ///
    /// Verarbeitung: Gilt nur, wenn die Berührung noch liegt und sich seit dem
    /// Aufsetzen nicht weiter als `longPressTolerance` bewegt hat. Der bis
    /// dahin entstandene Punkt wird nicht gespeichert und erscheint nicht in
    /// „Rückgängig“: Die Zeichengeste wird abgebrochen, bevor PencilKit den
    /// Strich übernimmt.
    func longPressTimerFired() {
        longPressTimer = nil
        guard isLongPressPending, let start = touchStart, hasActiveTouch, canLongPress(at: start.point) else {
            return
        }
        isLongPressPending = false
        didLongPress = true
        shapeHold.interrupt()
        cancelInput()
        delegate?.pageCanvas(self, didLongPressAt: pagePoint(for: start.point), anchor: canvas.convert(start.point, to: self))
    }

    /// Alle Zeichengesten der Fläche.
    ///
    /// PencilKit nennt nur eine (`drawingGestureRecognizer`), führt auf derselben Ansicht aber eine zweite gleicher Art. Beide
    /// bekommen die Berührung; wer nur die erste abbricht, lässt die zweite weiterzeichnen.
    var drawingRecognizers: [UIGestureRecognizer] {
        let known = canvas.drawingGestureRecognizer
        let others = known.view?.gestureRecognizers?.filter { $0 !== known && type(of: $0) == type(of: known) } ?? []
        return [known] + others
    }

    /// Bricht einen begonnenen Strich und ein begonnenes Rollen ab, ohne dass etwas davon übrig bleibt.
    func cancelInput() {
        for recognizer in drawingRecognizers + [canvas.panGestureRecognizer] where recognizer.isEnabled {
            recognizer.isEnabled = false
            recognizer.isEnabled = true
        }
    }

    // MARK: - Aufträge

    /// Zeigt die Zeichen der Aufträge der Seite.
    ///
    /// - Parameter assignments: Aufträge der Seite.
    func showAssignments(_ assignments: [Assignment]) {
        shownAssignments = assignments
        assignmentsView.show(assignments, pageSize: pageSize)
    }

    /// Gibt den Tipp auf ein Zeichen weiter.
    ///
    /// - Parameters:
    ///   - view: Ansicht der Zeichen.
    ///   - id: Kennung des Auftrags.
    func assignmentMarks(_ view: AssignmentMarksView, didTap id: UUID) {
        delegate?.pageCanvas(self, didTapAssignment: id)
    }

    /// Gibt die neue Höhe eines verschobenen Zeichens weiter.
    ///
    /// - Parameters:
    ///   - view: Ansicht der Zeichen.
    ///   - id: Kennung des Auftrags.
    ///   - y: neue Höhe in Seitenkoordinaten.
    func assignmentMarks(_ view: AssignmentMarksView, didMove id: UUID, to y: Double) {
        delegate?.pageCanvas(self, didMoveAssignment: id, to: y)
    }

    /// Bringt das Zeichen eines Auftrags in den sichtbaren Ausschnitt und hebt es kurz hervor.
    ///
    /// - Parameter id: Kennung des Auftrags.
    /// - Returns: `true`, wenn die Seite den Auftrag zeigt.
    @discardableResult
    func revealAssignment(_ id: UUID) -> Bool {
        guard let frame = assignmentsView.frame(of: id) else {
            return false
        }
        reveal(PageFrame(frame), animated: window != nil)
        assignmentsView.pulse(id)
        return true
    }

    /// Höhe, auf der ein Auftrag erfasst wird, wenn die Stiftpalette nicht über einen langen Druck geöffnet wurde.
    ///
    /// - Returns: Höhe des zuletzt geschriebenen Strichs der Seite, ersatzweise die Mitte des sichtbaren Ausschnitts, in Seitenkoordinaten.
    func fallbackAssignmentY() -> CGFloat {
        guard let last = canvas.drawing.strokes.last, !last.renderBounds.isNull, !last.renderBounds.isEmpty else {
            return visibleCenter.y
        }
        return min(max(last.renderBounds.midY, 0), pageSize.height)
    }

    /// Reagiert auf eine Änderung der Zeichnung durch den Nutzer.
    ///
    /// Verarbeitung: Kam genau ein Strich hinzu und endete er mit ruhig
    /// gehaltenem Stift, wird er – bei eingeschalteter Formenerkennung –
    /// durch die erkannte Form ersetzt. Danach wird die Änderung gemeldet.
    ///
    /// - Parameter canvasView: PencilKit-Fläche.
    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        guard !isSettingDrawing else {
            return
        }
        lastActivity = uptime
        // Wer schreibt oder radiert, arbeitet nicht mehr an der Auswahl.
        selection.clear()
        let count = canvasView.drawing.strokes.count
        let strokeAdded = count == knownStrokeCount + 1
        knownStrokeCount = count
        let held = endedWithHold
        endedWithHold = false
        if strokeAdded, held, isShapeAssistOn, canvasView.tool is PKInkingTool {
            DispatchQueue.main.async { [weak self] in
                self?.replaceLastStrokeWithShape()
            }
        }
        mirror?.sheetDidShow(canvasView.drawing)
        delegate?.pageCanvasDrawingDidChange(self)
        if strokeAdded, let stroke = canvasView.drawing.strokes.last {
            delegate?.pageCanvas(self, didAddStrokeWith: stroke.renderBounds)
        }
    }

    /// Ersetzt den zuletzt gezeichneten Strich durch die darin erkannte Form.
    ///
    /// - Returns: `true`, wenn eine Form erkannt und eingesetzt wurde.
    @discardableResult
    func replaceLastStrokeWithShape() -> Bool {
        guard let replaced = ShapeAssist.replacingLastStroke(in: canvas.drawing) else {
            return false
        }
        setDrawing(replaced, undoingTo: canvas.drawing)
        return true
    }

    /// Übernimmt eine Form, die noch vor dem Abheben aus dem laufenden Strich entstanden ist (SW-44).
    ///
    /// Verarbeitung: Erst kommt der Originalstrich auf das Blatt, dann ersetzt ihn die Form – zwei Schritte der
    /// Rückgängig-Folge wie beim Umwandeln nach dem Abheben: Einmal „Rückgängig“ bringt den Originalstrich zurück.
    /// Die Rückgängig-Folge fasst sonst alles zusammen, was in einem Durchlauf der Ereignisschleife geschieht; für die
    /// beiden Schritte wird das kurz abgestellt.
    ///
    /// - Parameters:
    ///   - original: Originalstrich in Seitenkoordinaten.
    ///   - shape: Striche der Form in Seitenkoordinaten.
    func commitShape(original: PKStroke, shape: [PKStroke]) {
        guard !shape.isEmpty else {
            return
        }
        lastActivity = uptime
        selection.clear()
        let before = canvas.drawing
        var withOriginal = before
        withOriginal.strokes.append(original)
        var withShape = before
        withShape.strokes.append(contentsOf: shape)
        let manager = canvas.undoManager
        let grouped = manager?.groupsByEvent ?? false
        let isFree = manager?.groupingLevel == 0
        if isFree {
            manager?.groupsByEvent = false
        }
        for (drawing, previous) in [(withOriginal, before), (withShape, withOriginal)] {
            if isFree {
                manager?.beginUndoGrouping()
            }
            setDrawing(drawing, undoingTo: previous)
            if isFree {
                manager?.endUndoGrouping()
            }
        }
        if isFree {
            manager?.groupsByEvent = grouped
        }
        let bounds = shape.reduce(CGRect.null) { $0.union($1.renderBounds) }
        delegate?.pageCanvas(self, didAddStrokeWith: bounds)
    }

    /// Setzt die Zeichnung vom Programm aus, so dass sich der Schritt zurücknehmen lässt.
    ///
    /// - Parameters:
    ///   - drawing: neue Zeichnung.
    ///   - previous: Zeichnung, zu der „Rückgängig“ zurückkehrt.
    func setDrawing(_ drawing: PKDrawing, undoingTo previous: PKDrawing) {
        // Wird während des Ziehens an einer Auswahl etwas zurückgenommen, endet das Ziehen zuerst; sonst stünde die Vorschau als Stand da.
        selection.interrupt()
        canvas.undoManager?.registerUndo(withTarget: self) { target in
            target.setDrawing(previous, undoingTo: drawing)
        }
        isSettingDrawing = true
        canvas.drawing = drawing
        isSettingDrawing = false
        knownStrokeCount = drawing.strokes.count
        mirror?.sheetDidShow(drawing)
        selection.revalidate()
        delegate?.pageCanvasDrawingDidChange(self)
    }

    // MARK: - Lupe

    /// Sichtbarer Ausschnitt des Blatts in Seitenkoordinaten.
    ///
    /// - Returns: Teil der Seite, der in der Fläche liegt; die ganze Seite, solange nichts von ihr zu sehen ist.
    var visiblePageRect: CGRect {
        let zoom = max(canvas.zoomScale, 0.01)
        let visible = CGRect(
            x: canvas.contentOffset.x / zoom, y: canvas.contentOffset.y / zoom,
            width: canvas.bounds.width / zoom, height: canvas.bounds.height / zoom
        )
        let page = CGRect(origin: .zero, size: pageSize)
        let onPage = visible.intersection(page)
        return onPage.isNull || onPage.isEmpty ? page : onPage
    }

    /// Zeigt den Rahmen der Lupe oder blendet ihn aus.
    ///
    /// - Parameters:
    ///   - window: Fenster der Lupe in Seitenkoordinaten oder `nil`.
    ///   - valueText: Vergrößerung als Text für Bedienungshilfen.
    func showLens(_ window: CGRect?, valueText: String? = nil) {
        lensWindow = window
        lensFrameView.isHidden = window == nil
        lensFrameView.accessibilityValue = valueText
        layoutLensFrame()
        raiseOverlays()
    }

    /// Legt den Rahmen der Lupe zur aktuellen Zoomstufe auf das Blatt.
    private func layoutLensFrame() {
        guard let lensWindow else {
            return
        }
        let zoom = canvas.zoomScale
        lensFrameView.frame = CGRect(x: lensWindow.minX * zoom, y: lensWindow.minY * zoom, width: lensWindow.width * zoom, height: lensWindow.height * zoom)
            .insetBy(dx: -LensFrameView.band, dy: -LensFrameView.band)
    }

    /// Rollt das Blatt so, dass der Rahmen der Lupe zwischen den Leisten zu sehen ist.
    ///
    /// - Parameter animated: `true` rollt weich.
    func revealLens(animated: Bool) {
        guard restored == nil, let lensWindow, canvas.bounds.width > 0, canvas.bounds.height > 0 else {
            return
        }
        let offset = revealOffset(for: PageFrame(lensWindow))
        if hypot(offset.x - canvas.contentOffset.x, offset.y - canvas.contentOffset.y) > 0.5 {
            canvas.setContentOffset(offset, animated: animated)
        }
    }

    /// Rechnet das Ziehen am Rahmen der Lupe in Seitenkoordinaten um und meldet es.
    ///
    /// Beim Ändern der Größe zählt die größere der beiden Richtungen; das Seitenverhältnis hält der Kern.
    ///
    /// - Parameters:
    ///   - mode: Verschieben oder Größe ändern.
    ///   - translation: zurückgelegter Weg in der Fläche.
    ///   - state: Abschnitt der Geste.
    func dragLens(_ mode: LensFrameView.DragMode, translation: CGPoint, state: UIGestureRecognizer.State) {
        if state == .began || lensDragStart == nil {
            lensDragStart = lensWindow
        }
        guard let start = lensDragStart else {
            return
        }
        let zoom = max(canvas.zoomScale, 0.01)
        let moved = CGPoint(x: translation.x / zoom, y: translation.y / zoom)
        switch mode {
        case .move:
            delegate?.pageCanvas(self, didMoveLensTo: CGPoint(x: start.minX + moved.x, y: start.minY + moved.y))
        case .resize:
            let aspect = start.height > 0 ? start.width / start.height : 1
            let change = abs(moved.x) >= abs(moved.y * aspect) ? moved.x : moved.y * aspect
            delegate?.pageCanvas(self, didResizeLensToWidth: start.width + change)
        }
        if state == .ended || state == .cancelled || state == .failed {
            lensDragStart = nil
        }
    }

    /// Bedienungshilfen: vergrößert oder verkleinert den Rahmen der Lupe um ein Zehntel.
    ///
    /// - Parameter direction: `1` vergrößert, `-1` verkleinert.
    func adjustLens(_ direction: Int) {
        guard let lensWindow else {
            return
        }
        delegate?.pageCanvas(self, didResizeLensToWidth: lensWindow.width * (direction > 0 ? 1.1 : 1 / 1.1))
    }

    /// Schrittweite in Punkt der Seite, um die die Bedienungshilfen das Fenster der Lupe verschieben.
    static let lensNudge: CGFloat = 24

    /// Bedienungshilfen: verschiebt das Fenster der Lupe um einen Schritt.
    ///
    /// - Parameter direction: Richtung je Achse (−1, 0 oder 1).
    func nudgeLens(_ direction: CGPoint) {
        guard let lensWindow else {
            return
        }
        delegate?.pageCanvas(
            self, didMoveLensTo: CGPoint(x: lensWindow.minX + direction.x * Self.lensNudge, y: lensWindow.minY + direction.y * Self.lensNudge)
        )
    }

    /// Übernimmt eine Zeichnung, die im Schreibstreifen der Lupe geändert wurde.
    ///
    /// Verarbeitung: Die Zeichnung erscheint sofort auf dem Blatt und wird
    /// ein Schritt seiner Rückgängig-Folge – es gibt nur diese eine. Ein neuer
    /// Strich wird gemeldet; endete er mit ruhig gehaltenem Stift, ersetzt
    /// ihn die Formenerkennung wie auf dem Blatt.
    ///
    /// - Parameters:
    ///   - drawing: Zeichnung aus dem Streifen.
    ///   - bounds: Rahmen des neuen Strichs oder `nil`, wenn kein Strich hinzukam (Radieren, Lasso).
    ///   - held: `true`, wenn der Strich mit ruhig gehaltenem Stift endete.
    func applyMirroredDrawing(_ drawing: PKDrawing, addedStroke bounds: CGRect?, endedWithHold held: Bool) {
        lastActivity = uptime
        WritingActivity.shared.note()
        setDrawing(drawing, undoingTo: canvas.drawing)
        guard let bounds else {
            return
        }
        delegate?.pageCanvas(self, didAddStrokeWith: bounds)
        if held, isShapeAssistOn, canvas.tool is PKInkingTool {
            DispatchQueue.main.async { [weak self] in
                self?.replaceLastStrokeWithShape()
            }
        }
    }

    /// Nimmt den letzten Schritt zurück.
    func undo() {
        canvas.undoManager?.undo()
    }

    /// Stellt den zuletzt zurückgenommenen Schritt wieder her.
    func redo() {
        canvas.undoManager?.redo()
    }

    /// `true`, wenn sich ein Schritt zurücknehmen lässt.
    var canUndo: Bool {
        canvas.undoManager?.canUndo ?? false
    }

    /// `true`, wenn sich ein Schritt wiederherstellen lässt.
    var canRedo: Bool {
        canvas.undoManager?.canRedo ?? false
    }

    // MARK: - Gesten

    /// Der Beobachter läuft neben allen anderen Gesten mit.
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }

    /// Doppeltippen am Apple Pencil.
    func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap) {
        reportPencil(.doubleTap, isEnded: true)
    }

    /// Drücken des Apple Pencil; gemeldet wird das Ende der Geste.
    func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
        reportPencil(.squeeze, isEnded: squeeze.phase == .ended)
    }

    /// Gibt eine Geste am Apple Pencil weiter, sobald sie abgeschlossen ist.
    ///
    /// - Parameters:
    ///   - gesture: Doppeltippen oder Drücken.
    ///   - isEnded: `true`, wenn die Geste abgeschlossen ist.
    func reportPencil(_ gesture: PencilGestureKind, isEnded: Bool) {
        if isEnded {
            delegate?.pageCanvas(self, didReceive: gesture)
        }
    }
}

extension PageCanvasView: HandGuardClient {
    /// Die Hand liegt auf: Laufendes Rollen, Zoomen und Ziehen endet; war die Berührung eine Hand, kehrt das Blatt an die Stelle davor zurück.
    ///
    /// Zurückgekehrt wird nur an eine Stelle, die für diese Berührung gemerkt wurde (SW-71): Legt sich die Hand neben
    /// das Blatt – auf eine Leiste oder den Schreibstreifen der Lupe –, stammt die gemerkte Stelle von einer früheren
    /// Berührung des Blatts, und das Blatt spränge auf einen alten Zoom zurück.
    ///
    /// - Parameter since: Aufsetzen der frühesten verworfenen Berührung, wenn das Blatt zurückkehrt; sonst `nil`.
    func handWasRejected(rewindsSince since: TimeInterval?) {
        touchObserver?.dropRejected()
        for recognizer in [canvas.panGestureRecognizer, canvas.pinchGestureRecognizer].compactMap({ $0 }) where recognizer.isEnabled {
            recognizer.isEnabled = false
            recognizer.isEnabled = true
        }
        let lensStart = lensDragStart
        lensFrameView.cancelDrag()
        assignmentsView.cancelMove()
        slipsView.cancelDrag()
        guard let since else {
            return
        }
        if let lensStart {
            delegate?.pageCanvas(self, didMoveLensTo: lensStart.origin)
        }
        guard let place = restingPlace, place.time >= since else {
            return
        }
        restingPlace = nil
        if canvas.zoomScale != place.zoom {
            canvas.zoomScale = place.zoom
            updateLayout()
            refreshContentScale()
        }
        canvas.setContentOffset(place.offset, animated: false)
    }
}

extension PageCanvasView: InkSelectionHost {
    /// PencilKit-Fläche des Blatts.
    var inkCanvas: PKCanvasView {
        canvas
    }

    /// Striche der Seite; während einer Vorschau der wirkliche Stand.
    var inkStrokes: [PKStroke] {
        (previewBase ?? canvas.drawing).strokes
    }

    /// Eine Auswahl bleibt auf dem Blatt.
    var inkLimits: CGRect {
        CGRect(origin: .zero, size: pageSize)
    }

    /// Höhe, die Stiftleiste und Trefferleiste am oberen Rand verdecken.
    var inkCoveredTop: CGFloat {
        topCover + safeAreaInsets.top
    }

    /// Zeigt während des Ziehens an einer Auswahl die Seite ohne die gezogenen Striche – ohne Schritt für „Rückgängig“ und ohne Meldung.
    ///
    /// - Parameter strokes: Striche der Vorschau; `nil` zeigt wieder den wirklichen Stand.
    func previewInk(_ strokes: [PKStroke]?) {
        let shown: PKDrawing
        if let strokes {
            previewBase = previewBase ?? canvas.drawing
            shown = PKDrawing(strokes: strokes)
        } else if let base = previewBase {
            previewBase = nil
            shown = base
        } else {
            return
        }
        isSettingDrawing = true
        canvas.drawing = shown
        isSettingDrawing = false
    }

    /// Ersetzt die Striche der Seite nach einer Handlung an der Auswahl – ein Schritt für „Rückgängig“.
    ///
    /// - Parameter strokes: neue Striche.
    func commitInk(_ strokes: [PKStroke]) {
        let previous = previewBase ?? canvas.drawing
        previewBase = nil
        setDrawing(PKDrawing(strokes: strokes), undoingTo: previous)
    }

    /// Auswahl oder Warten auf einen Tipp haben sich geändert.
    ///
    /// Zeichnen und Elemente werden nur neu gesperrt oder erlaubt, wenn das Warten auf einen Tipp beginnt oder endet;
    /// sonst bleibt ein gerade eingefügtes Textfeld bedienbar.
    func inkSelectionDidChange() {
        if selection.isPlacing != wasPlacing {
            wasPlacing = selection.isPlacing
            updateInput()
        } else {
            raiseOverlays()
        }
    }
}
