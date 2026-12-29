//
//  BoardCanvasView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: 15.12.2026 (v0.2.5: Knotenebene der Mindmap über der Handschrift; eine
//  Rückgängig-Folge für Handschrift und Knoten)
//  Geändert: 15.12.2026 (v0.2.6: Symbole aus „Zeichnen lernen“ als Striche einfügen)
//  Geändert: 16.12.2026 (v0.3.1: neues Textfeld oder Bild liegt nie deckungsgleich auf einem vorhandenen)
//  Geändert: 18.12.2026 (v0.3.4: eigene Auswahl von Handschrift mit Rahmen und Griffen, auch über Kachelgrenzen; ein Symbol wartet auf den Tipp, der seinen Ort bestimmt)
//  Geändert: 20.12.2026 (v0.4.3: Formenerkennung noch vor dem Abheben, die Form folgt dem Stift – SW-44)
//  Geändert: 25.12.2026 (v0.6.1: Zoomen mit zwei Fingern nach dem neuen Regelwerk, SW-71)
//
//  Zweck: Zeichenfläche eines Whiteboards – eine Fläche ohne Seitengrenzen.
//  Verbindet die PencilKit-Fläche (Schreiben, Radieren, Lasso, Lineal,
//  Verschieben mit zwei Fingern, Zoomen) mit dem durchgehenden Hintergrund,
//  den Textfeldern und Bildern, der Formenerkennung und den Gesten am
//  Apple Pencil.
//
//  - `BoardUndoManager`: leitet „Rückgängig“ und „Wiederherstellen“ des
//    Systems (Gesten, Tastatur) auf die eigene Schrittfolge der Fläche um.
//  - `BoardInkView`: PencilKit-Fläche mit dieser Rückgängig-Verwaltung.
//  - `BoardBackdropView`: weißer Hintergrund mit Punkten oder Karos, nur
//    für den sichtbaren Ausschnitt gezeichnet.
//  - `BoardCanvasView`: die Zeichenfläche selbst.
//
//  Kacheln: Die Fläche zeigt nur die Striche der Kacheln, die im Ausschnitt
//  und knapp daneben liegen. Das Modell lädt und entlädt Kacheln; die
//  Fläche nimmt ihre Striche auf (`addTile`) und gibt sie ab
//  (`dropTiles`) – nie, während geschrieben wird.
//
//  Rückgängig: Weil Kacheln kommen und gehen, führt die Fläche eine eigene
//  Folge von Schritten (`InkStep`: hinzugekommene und weggefallene
//  Striche) statt der Folge von PencilKit. Kacheln, auf die sich ein
//  gemerkter Schritt bezieht, bleiben geladen (`pinnedTiles`).
//
//  Abhängigkeiten: PencilKit, UIKit, SchreibwerkKern (BoardGrid,
//  BoardCamera, BoardPattern, StepHistory, HoldTracker), BoardInk,
//  PageElementsView, SearchHighlight (SearchMarksView), PaperView
//  (PaperPainter), InkMapping, ShapeAssist, PageCanvasView (TouchObserver,
//  Zurück-Geste).
//

import PencilKit
import SchreibwerkKern
import UIKit

/// Empfänger der Ereignisse einer Fläche.
protocol BoardCanvasViewDelegate: AnyObject {
    /// Der Ausschnitt hat sich geändert (verschoben, gezoomt, Größe der Ansicht).
    ///
    /// - Parameter view: Fläche.
    func boardCanvasDidMove(_ view: BoardCanvasView)

    /// Striche haben sich geändert.
    ///
    /// - Parameters:
    ///   - view: Fläche.
    ///   - tiles: Kacheln, deren Inhalt sich geändert hat.
    func boardCanvas(_ view: BoardCanvasView, didChangeStrokesIn tiles: Set<TileID>)

    /// Am Apple Pencil wurde eine Geste ausgeführt.
    ///
    /// - Parameters:
    ///   - view: Fläche.
    ///   - gesture: Doppeltippen oder Drücken.
    func boardCanvas(_ view: BoardCanvasView, didReceive gesture: PencilGestureKind)

    /// Textfelder oder Bilder wurden geändert.
    ///
    /// - Parameters:
    ///   - view: Fläche.
    ///   - elements: alle Elemente der Fläche.
    func boardCanvas(_ view: BoardCanvasView, didChange elements: [PageElement])

    /// Die Auswahl eines Textfelds oder Bilds hat sich geändert.
    ///
    /// - Parameters:
    ///   - view: Fläche.
    ///   - element: gewähltes Element oder `nil`.
    func boardCanvas(_ view: BoardCanvasView, didSelect element: PageElement?)

    /// Die Fläche wurde angetippt.
    ///
    /// - Parameter view: Fläche.
    func boardCanvasDidTap(_ view: BoardCanvasView)

    /// Auf der Fläche wurde lange gedrückt.
    ///
    /// - Parameters:
    ///   - view: Fläche.
    ///   - anchor: Stelle in den Koordinaten der Ansicht.
    func boardCanvas(_ view: BoardCanvasView, didLongPressAt anchor: CGPoint)
}

/// Rückgängig-Verwaltung, die Anfragen des Systems auf die Schrittfolge der Fläche umleitet.
///
/// PencilKit meldet hier seine eigenen Schritte an; sie werden nie ausgeführt und regelmäßig verworfen.
final class BoardUndoManager: UndoManager {
    /// Fläche, deren Schrittfolge gilt.
    weak var board: BoardCanvasView?

    /// `true`, wenn die Fläche einen Schritt zurücknehmen kann.
    override var canUndo: Bool {
        board?.canUndo ?? false
    }

    /// `true`, wenn die Fläche einen Schritt wiederherstellen kann.
    override var canRedo: Bool {
        board?.canRedo ?? false
    }

    /// Nimmt den letzten Schritt der Fläche zurück.
    override func undo() {
        board?.undo()
    }

    /// Stellt den zuletzt zurückgenommenen Schritt der Fläche wieder her.
    override func redo() {
        board?.redo()
    }
}

/// PencilKit-Fläche eines Whiteboards.
final class BoardInkView: PKCanvasView {
    /// Rückgängig-Verwaltung der Fläche.
    let boardUndoManager = BoardUndoManager()

    /// Gibt die Rückgängig-Verwaltung der Fläche anstelle der des Fensters heraus.
    override var undoManager: UndoManager? {
        boardUndoManager
    }
}

/// Hintergrund einer Fläche: weiß, mit Punkten oder Karos für den sichtbaren Ausschnitt.
///
/// Das Muster wird für einen Bereich gezeichnet, der ringsum eine Musterbreite größer ist als die
/// Ansicht; beim Verschieben wandert nur dieser Bereich, neu gezeichnet wird erst beim Zoomen.
final class BoardBackdropView: UIView {
    /// Ansicht, die das Muster trägt.
    private let patternView = BoardPatternView()
    /// Gezeigter Hintergrund.
    private(set) var style = PaperStyle.blank
    /// Abstand des Musters auf dem Bildschirm in Punkt; 0 ohne Muster.
    private(set) var screenStep: CGFloat = 0

    /// Legt den Hintergrund an.
    ///
    /// - Parameter frame: Rahmen der Ansicht.
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .white
        isUserInteractionEnabled = false
        clipsToBounds = true
        addSubview(patternView)
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Lage, an der das Muster liegt.
    var patternFrame: CGRect {
        patternView.frame
    }

    /// Zeigt den Hintergrund für einen Ausschnitt.
    ///
    /// - Parameters:
    ///   - style: blank, Punkte oder Karos; jede andere Lineatur gilt als blank.
    ///   - visible: sichtbarer Ausschnitt in Flächenkoordinaten.
    ///   - zoom: Zoomstufe.
    func show(style: PaperStyle, visible: CGRect, zoom: CGFloat) {
        let shown: PaperStyle = style == .dotted || style == .squared ? style : .blank
        self.style = shown
        guard shown != .blank, zoom > 0, bounds.width > 0, bounds.height > 0 else {
            screenStep = 0
            patternView.isHidden = true
            return
        }
        let step = CGFloat(BoardPattern.step(zoom: Double(zoom))) * zoom
        screenStep = step
        patternView.isHidden = false
        let size = CGSize(width: bounds.width + 2 * step, height: bounds.height + 2 * step)
        let scale = max(window?.screen.scale ?? traitCollection.displayScale, 1)
        let origin = CGPoint(
            x: ((-step - Self.remainder(visible.minX * zoom, step)) * scale).rounded() / scale,
            y: ((-step - Self.remainder(visible.minY * zoom, step)) * scale).rounded() / scale
        )
        if patternView.style != shown || abs(patternView.step - step) > 0.001 || patternView.bounds.size != size || abs(patternView.zoom - zoom) > 0.001 {
            patternView.style = shown
            patternView.step = step
            patternView.zoom = zoom
            patternView.bounds = CGRect(origin: .zero, size: size)
            patternView.setNeedsDisplay()
        }
        patternView.frame.origin = origin
    }

    /// Rest einer Teilung, immer im Bereich von 0 bis unter dem Teiler.
    ///
    /// - Parameters:
    ///   - value: Wert.
    ///   - step: Teiler, größer als 0.
    /// - Returns: nicht negativer Rest.
    static func remainder(_ value: CGFloat, _ step: CGFloat) -> CGFloat {
        let rest = value.truncatingRemainder(dividingBy: step)
        return rest < 0 ? rest + step : rest
    }
}

/// Zeichnet das Muster eines Hintergrunds: Linien oder Punkte im festen Abstand, beginnend am eigenen Ursprung.
final class BoardPatternView: UIView {
    /// Punkte oder Karos.
    var style = PaperStyle.dotted
    /// Abstand auf dem Bildschirm in Punkt.
    var step: CGFloat = 0
    /// Zoomstufe; bestimmt Strichstärke und Punktgröße.
    var zoom: CGFloat = 1

    /// Legt die Ansicht an.
    ///
    /// - Parameter frame: Rahmen der Ansicht.
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        contentMode = .redraw
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Zeichnet Linien oder Punkte über die ganze Ansicht.
    ///
    /// - Parameter rect: neu zu zeichnender Bereich.
    override func draw(_ rect: CGRect) {
        guard step >= 4, let context = UIGraphicsGetCurrentContext() else {
            return
        }
        context.setStrokeColor(PaperPainter.lineColor)
        context.setFillColor(PaperPainter.lineColor)
        let columns = Int((bounds.width / step).rounded(.down))
        let rows = Int((bounds.height / step).rounded(.down))
        if style == .squared {
            context.setLineWidth(min(max(PaperPainter.lineWidth * zoom, 0.5), 1.2))
            for column in 0...columns {
                context.move(to: CGPoint(x: CGFloat(column) * step, y: 0))
                context.addLine(to: CGPoint(x: CGFloat(column) * step, y: bounds.height))
            }
            for row in 0...rows {
                context.move(to: CGPoint(x: 0, y: CGFloat(row) * step))
                context.addLine(to: CGPoint(x: bounds.width, y: CGFloat(row) * step))
            }
            context.strokePath()
        } else {
            let radius = min(max(PaperPainter.dotRadius * zoom, 0.7), 1.6)
            for column in 0...columns {
                for row in 0...rows {
                    context.addEllipse(in: CGRect(x: CGFloat(column) * step - radius, y: CGFloat(row) * step - radius, width: 2 * radius, height: 2 * radius))
                }
            }
            context.fillPath()
        }
    }
}

/// Schritt der Rückgängig-Folge einer Fläche: Handschrift, Formen oder – in einer Mindmap – Knoten.
enum BoardStep {
    /// Hinzugekommene und weggefallene Striche.
    case ink(InkStep)
    /// Änderung an den Knoten einer Mindmap.
    case mind(MindStep)
    /// Änderung an den Formen.
    case shapes(ShapeStep)

    /// Kacheln, auf die sich der Schritt bezieht.
    var tiles: Set<TileID> {
        if case .ink(let step) = self {
            return step.tiles
        }
        return []
    }
}

/// Zeichenfläche eines Whiteboards oder einer Mindmap.
final class BoardCanvasView: UIView, PKCanvasViewDelegate, UIPencilInteractionDelegate, UIGestureRecognizerDelegate, PageElementsViewDelegate,
    CanvasSurface {
    /// Höhe, die Stiftleiste und obere Leiste am oberen Rand bedecken.
    static let topBarSpace: CGFloat = 124
    /// Höhe, die die Knöpfe am unteren Rand bedecken.
    static let bottomSpace: CGFloat = 88
    /// Größte Auflösung, in der Textfelder und Bilder gezeichnet werden.
    static let maximumContentScale: CGFloat = 4
    /// Zeit ohne Eingabe, nach der eine Schreibpause gilt.
    static let quietTime: TimeInterval = 0.35
    /// Längste Dauer einer Berührung, die als Tipp gilt.
    static let tapDuration: TimeInterval = 0.35
    /// Größte Bewegung einer Berührung, die als Tipp gilt.
    static let tapDistance: CGFloat = 10
    /// Dauer eines langen Drucks.
    static let longPressDuration: TimeInterval = 0.5
    /// Größte Bewegung während eines langen Drucks.
    static let longPressTolerance: CGFloat = 6

    /// Hintergrund.
    let backdrop = BoardBackdropView(frame: .zero)
    /// PencilKit-Fläche.
    let canvas = BoardInkView()
    /// Textfelder und Bilder.
    let elementsView = PageElementsView(frame: .zero)
    /// Elemente nach der letzten Änderung; der Vergleich ergibt den Schritt der Rückgängig-Folge (SW-61).
    private var knownElements: [PageElement] = []
    /// `true`, solange „Rückgängig“ oder „Wiederholen“ einen Schritt anwendet.
    private var isApplyingStep = false
    /// Fundstellen der Suche.
    let marksView = SearchMarksView(frame: .zero)
    /// Knotenebene einer Mindmap; `nil` auf dem Whiteboard.
    private(set) var mindView: MindSheetView?
    /// Erkenner der Berührungen auf Knoten; `nil` auf dem Whiteboard.
    private weak var mindTouches: MindTouchRecognizer?
    /// Empfänger der Ereignisse.
    weak var delegate: BoardCanvasViewDelegate?

    /// Hintergrund der Fläche.
    private(set) var paperStyle = PaperStyle.blank
    /// Schrittfolge für „Rückgängig“ und „Wiederherstellen“.
    private(set) var history = StepHistory<BoardStep>()
    /// Striche, die die Fläche zeigt, in den Koordinaten der PencilKit-Fläche.
    private(set) var knownStrokes: [PKStroke] = []
    /// Merkmale dieser Striche.
    private(set) var knownMarks: [BoardInk.Mark] = []
    /// `true`, solange die Fläche selbst die Zeichnung setzt.
    private var isSettingDrawing = false
    /// Tiefe der laufenden Bündelung (`batch`); größer als null heißt: Die PencilKit-Fläche wird erst am Ende gesetzt.
    private var batchDepth = 0
    /// `true`, wenn während einer Bündelung Striche gesetzt wurden, die die PencilKit-Fläche noch nicht zeigt.
    private var needsCanvasUpdate = false
    /// Formenerkennung eingeschaltet.
    private(set) var isShapeAssistOn = true
    /// Erkennung des ruhig gehaltenen Stifts.
    private var holdTracker = HoldTracker()
    /// Wandelt den laufenden Strich beim Ruhen des Stifts in eine Form um und führt sie am Stift (SW-44).
    let shapeHold = ShapeHoldController()
    /// `true`, wenn der letzte Strich mit ruhig gehaltenem Stift endete.
    private(set) var endedWithHold = false
    /// Zuletzt gesetzte Werkzeugeinstellung.
    private var appliedTool: AppliedTool?
    /// `true`, solange eine Berührung auf der Fläche liegt.
    private var hasActiveTouch = false
    /// `true`, solange PencilKit ein Werkzeug führt.
    private var isUsingTool = false
    /// Zeitpunkt der letzten Eingabe mit einem Werkzeug.
    private var lastActivity: TimeInterval = 0
    /// Änderungen, die auf eine Schreibpause warten.
    private var pendingChanges: [() -> Void] = []
    /// Uhr, die auf die Schreibpause wartet; endet mit der Fläche (`IdlePoll`).
    private(set) var idleTimer: Timer?
    /// Beginn der laufenden Berührung.
    private var touchStart: (point: CGPoint, time: TimeInterval)?
    /// Weiteste Bewegung der laufenden Berührung.
    private var touchTravel: CGFloat = 0
    /// Uhr des langen Drucks.
    private var longPressTimer: Timer?
    /// `true`, wenn die laufende Berührung ein langer Druck war.
    private(set) var didLongPress = false
    /// `true`, solange auf einen langen Druck gewartet wird.
    private var isLongPressPending = false
    /// Beobachter der Berührungen.
    private var touchObserver: TouchObserver?
    /// Größe, für die der Ausschnitt zuletzt eingerichtet wurde.
    private var laidOutSize = CGSize.zero
    /// Ausschnitt, der gezeigt werden soll, sobald die Ansicht eine Größe hat.
    private var pendingCamera: BoardCamera?
    /// Kleinste Zoomstufe, die das Modell zulässt.
    private(set) var minimumZoom = CGFloat(BoardCamera.overviewZoom)
    /// Eigene Auswahl von Handschrift und Einfügen eines Symbols an der getippten Stelle.
    let selection = InkSelectionController()
    /// `true`, wenn beim letzten Blick ein Symbol auf einen Tipp wartete.
    private var wasPlacing = false

    /// Werkzeugeinstellung, wie sie zuletzt auf die Fläche gesetzt wurde.
    private struct AppliedTool: Equatable {
        /// Zustand der Stiftleiste.
        let state: ToolboxState
        /// Lineal eingeblendet.
        let isRulerOn: Bool
        /// Fläche nur zum Ansehen.
        let isReadOnly: Bool
    }

    /// Handballenschutz des Dokuments (SW-62).
    let hand: HandGuard
    /// Beobachter aller Berührungen des Fensters für den Handballenschutz.
    private let handObserver: HandObserver
    /// Hält Rollen und Zoomen auf, solange eine Berührung nicht wirken darf.
    let handBlocker: HandBlocker
    /// Ausschnitt beim Aufsetzen des ersten Fingers; dorthin kehrt die Fläche zurück, wenn die Berührung eine Hand war.
    private var restingPlace: (camera: BoardCamera, time: TimeInterval)?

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

    /// Baut Hintergrund, Fläche, Elemente, Beobachter und Pencil-Gesten auf.
    private func setUp() {
        backgroundColor = .white
        backdrop.frame = bounds
        backdrop.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(backdrop)

        canvas.frame = bounds
        canvas.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.overrideUserInterfaceStyle = .light
        canvas.delegate = self
        canvas.boardUndoManager.board = self
        canvas.contentInsetAdjustmentBehavior = .never
        canvas.showsVerticalScrollIndicator = false
        canvas.showsHorizontalScrollIndicator = false
        // An der Grenze federt die Fläche: Sonst sähe es aus, als käme die Geste nicht an (SW-86).
        canvas.bouncesZoom = true
        canvas.minimumZoomScale = minimumZoom
        canvas.maximumZoomScale = CGFloat(BoardCamera.maximumZoom)
        canvas.accessibilityIdentifier = "board.canvas"
        addSubview(canvas)

        let sheet = CGRect(x: -BoardInk.shift, y: -BoardInk.shift, width: BoardInk.extent, height: BoardInk.extent)
        elementsView.bounds = sheet
        elementsView.delegate = self
        canvas.insertSubview(elementsView, at: 0)
        marksView.bounds = sheet
        canvas.addSubview(marksView)
        selection.attach(to: self)
        selection.isForeign = { [weak self] view in
            self?.belongsToElement(view) ?? false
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
            self?.restingPlace = self.map { ($0.camera, time) }
        }
        hand.add(self)
        NotificationCenter.default.addObserver(self, selector: #selector(appDidEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)

        addInteraction(UIPencilInteraction(delegate: self))
        updateLayout()
    }

    // MARK: - Bedienungshilfen und Zurück-Geste

    /// Elemente für Bedienungshilfen: die Zeichenfläche, die Textfelder und Bilder und die Knoten einer Mindmap.
    override var accessibilityElements: [Any]? {
        get { [canvas] + elementsView.accessibleViews + (mindView?.accessibleViews ?? []) + selection.accessibleViews }
        set {}
    }

    // MARK: - Mindmap

    /// Legt die Knotenebene einer Mindmap über die Handschrift.
    ///
    /// Verarbeitung: Die Ebene folgt Zoom und Ausschnitt wie Textfelder und
    /// Fundstellen. Berührungen auf Knoten erkennt ein eigener Erkenner auf
    /// der PencilKit-Fläche, der allen anderen Gesten vorgeht – auf einem
    /// Knoten wird weder gezeichnet noch die Fläche verschoben.
    ///
    /// - Parameter model: Zustand der Knoten.
    func attachMind(_ model: MindModel) {
        guard mindView == nil else {
            return
        }
        let sheet = MindSheetView(frame: .zero)
        sheet.bounds = elementsView.bounds
        sheet.reveal = { [weak self] frame in
            self?.reveal(frame, animated: self?.window != nil)
        }
        canvas.addSubview(sheet)
        mindView = sheet
        let recognizer = MindTouchRecognizer(sheet: sheet)
        recognizer.hand = hand
        mindTouches = recognizer
        recognizer.zoom = { [weak self] in
            self?.canvas.zoomScale ?? 1
        }
        recognizer.isForeign = { [weak self] touch in
            self?.keepsFromNodes(touch.view) ?? false
        }
        canvas.addGestureRecognizer(recognizer)
        orderSheets()
        updateLayout()
        refreshContentScale()
        sheet.attach(model)
    }

    /// Prüft, ob eine Berührung einem Textfeld oder Bild gehört, das gerade bedienbar ist.
    ///
    /// - Parameter view: Ansicht, die die Berührung getroffen hat.
    /// - Returns: `true` für ein Element im Bearbeitungsmodus; die Ebene der Elemente selbst zählt nicht.
    func belongsToElement(_ view: UIView?) -> Bool {
        guard elementsView.isEditingEnabled, let view, view !== elementsView else {
            return false
        }
        return view.isDescendant(of: elementsView)
    }

    /// Prüft, ob eine Berührung nicht an die Knoten der Mindmap gehen darf.
    ///
    /// - Parameter view: Ansicht, die die Berührung getroffen hat.
    /// - Returns: `true` für ein bedienbares Textfeld oder Bild, für Rahmen und Leiste einer Auswahl und solange ein Symbol auf einen Tipp wartet.
    func keepsFromNodes(_ view: UIView?) -> Bool {
        belongsToElement(view) || selection.isPlacing || selection.owns(view)
    }

    /// Ordnet die Ebenen über der Handschrift: Knoten, darüber – im Bearbeitungsmodus – Textfelder und Bilder, dann die Fundstellen, zuoberst die Auswahl.
    private func orderSheets() {
        if let mindView {
            canvas.bringSubviewToFront(mindView)
            if elementsView.isEditingEnabled {
                canvas.bringSubviewToFront(elementsView)
            }
        }
        canvas.bringSubviewToFront(marksView)
        selection.overlays.forEach(canvas.bringSubviewToFront)
    }

    /// Merkt eine Änderung an den Knoten als Schritt der Rückgängig-Folge.
    ///
    /// - Parameter step: Schritt.
    func recordMindStep(_ step: MindStep) {
        history.record(.mind(step))
    }

    /// Ersetzt den jüngsten Schritt der Folge oder nimmt ihn heraus – nur, wenn er noch der Schritt der Mindmap mit dieser Kennung ist.
    ///
    /// - Parameters:
    ///   - id: Kennung des Schritts, der ersetzt werden soll.
    ///   - step: Schritt, der an seine Stelle tritt; `nil` nimmt ihn heraus.
    /// - Returns: `true`, wenn der Schritt ersetzt oder herausgenommen wurde.
    func replaceLastMindStep(_ id: UUID, with step: MindStep?) -> Bool {
        guard case .mind(let last)? = history.undoSteps.last, last.id == id else {
            return false
        }
        return history.replaceLast(step.map(BoardStep.mind))
    }

    /// Gibt die Zurück-Geste der Navigation wieder frei, wenn die Fläche das Fenster verlässt.
    ///
    /// - Parameter newWindow: Fenster, in das die Fläche kommt, oder `nil` beim Entfernen.
    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            setContentPopGesture(enabled: true)
            // Ein langer Druck, der noch wartet, löst außerhalb des Fensters nichts mehr aus.
            cancelLongPress()
        }
    }

    /// Schaltet die Zurück-Geste über der Inhaltsfläche ab, sobald die Fläche in einem Fenster liegt –
    /// ein waagerechter Strich würde das Whiteboard sonst schließen.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        handObserver.attach(to: window)
        if window != nil {
            setContentPopGesture(enabled: false)
        } else {
            forgetTouches()
        }
    }

    /// Die App geht in den Hintergrund: Liegende Berührungen enden dort, ohne dass es immer gemeldet wird.
    @objc private func appDidEnterBackground() {
        forgetTouches()
    }

    /// Vergisst liegende Berührungen: Wechsel in den Hintergrund, Entfernen aus dem Fenster (SW-70).
    ///
    /// Dort kann das Ende einer Berührung ausbleiben; ein stehen gebliebener Finger oder Stift verwürfe sonst alles Folgende.
    func forgetTouches() {
        hand.reset()
        restingPlace = nil
    }

    // MARK: - Ausschnitt

    /// Gezeigter Ausschnitt: Mitte der Ansicht in Flächenkoordinaten und Zoomstufe.
    var camera: BoardCamera {
        let zoom = max(canvas.zoomScale, 0.0001)
        return BoardCamera(
            center: CGPoint(
                x: (canvas.contentOffset.x + canvas.bounds.width / 2) / zoom - BoardInk.shift,
                y: (canvas.contentOffset.y + canvas.bounds.height / 2) / zoom - BoardInk.shift
            ),
            zoom: Double(zoom)
        )
    }

    /// Sichtbarer Ausschnitt in Flächenkoordinaten.
    var visibleRect: CGRect {
        camera.visibleRect(viewSize: canvas.bounds.size)
    }

    /// Von Leisten bedeckte Ränder der Ansicht.
    var coveredEdges: BoardEdges {
        BoardEdges(
            top: Double(safeAreaInsets.top + Self.topBarSpace - 44), left: Double(safeAreaInsets.left),
            bottom: Double(safeAreaInsets.bottom + Self.bottomSpace), right: Double(safeAreaInsets.right)
        )
    }

    /// Zeigt einen Ausschnitt.
    ///
    /// Hat die Ansicht noch keine Größe, wird der Ausschnitt gemerkt und beim ersten Aufbau gezeigt.
    ///
    /// - Parameters:
    ///   - camera: Mitte und Zoomstufe.
    ///   - animated: `true` fährt weich dorthin.
    func show(_ camera: BoardCamera, animated: Bool) {
        guard canvas.bounds.width > 0, canvas.bounds.height > 0 else {
            pendingCamera = camera
            return
        }
        pendingCamera = nil
        let target = camera.limited(minimumZoom: BoardCamera.lowestZoom)
        let zoom = CGFloat(target.zoom)
        let apply = { [self] in
            if abs(canvas.zoomScale - zoom) > 0.0001 {
                canvas.minimumZoomScale = min(canvas.minimumZoomScale, zoom)
                canvas.zoomScale = zoom
            }
            updateLayout()
            canvas.contentOffset = CGPoint(
                x: (target.center.x + BoardInk.shift) * zoom - canvas.bounds.width / 2,
                y: (target.center.y + BoardInk.shift) * zoom - canvas.bounds.height / 2
            )
        }
        if animated, window != nil {
            UIView.animate(withDuration: 0.3, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: apply) { [weak self] _ in
                self?.refreshContentScale()
                self?.reportMove()
            }
        } else {
            apply()
            refreshContentScale()
        }
        reportMove()
    }

    /// Zeigt einen Bereich der Fläche im freien Teil der Ansicht – „Alles zeigen“ und „Zum Anfang“.
    ///
    /// - Parameters:
    ///   - rect: Bereich in Flächenkoordinaten; `nil` zeigt den Anfang.
    ///   - animated: `true` fährt weich dorthin.
    func showAll(_ rect: CGRect?, animated: Bool) {
        show(BoardCamera.showingAll(rect, viewSize: canvas.bounds.size, covered: coveredEdges), animated: animated)
    }

    /// Bringt einen Rahmen in den freien Teil der Ansicht, ohne die Zoomstufe zu ändern; ist er schon zu sehen, bleibt der Ausschnitt stehen.
    ///
    /// - Parameters:
    ///   - frame: Rahmen in Flächenkoordinaten, z. B. einer Fundstelle.
    ///   - animated: `true` fährt weich dorthin.
    func reveal(_ frame: CGRect, animated: Bool) {
        let covered = coveredEdges
        let zoom = max(canvas.zoomScale, 0.0001)
        let visible = visibleRect
        let free = CGRect(
            x: visible.minX + covered.left / zoom, y: visible.minY + covered.top / zoom,
            width: visible.width - (covered.left + covered.right) / zoom, height: visible.height - (covered.top + covered.bottom) / zoom
        )
        guard !free.contains(frame) else {
            return
        }
        show(camera.centered(on: frame).movedBehind(covered), animated: animated)
    }

    /// Setzt die kleinste Zoomstufe, bis zu der sich die Fläche verkleinern lässt.
    ///
    /// - Parameter zoom: kleinste Zoomstufe.
    func setMinimumZoom(_ zoom: CGFloat) {
        minimumZoom = min(max(zoom, CGFloat(BoardCamera.lowestZoom)), 1)
        applyMinimumZoom()
    }

    /// Gibt der PencilKit-Fläche die kleinste Zoomstufe vor.
    ///
    /// Steht die Fläche tiefer (z. B. weil Inhalt entfernt wurde), gilt so lange die gezeigte Stufe; sie springt nicht.
    /// Während einer Zoomgeste und beim Zurückfedern bleibt die Grenze stehen: Sonst wanderte sie mit den Fingern nach
    /// unten, und die Fläche federte nie zurück.
    private func applyMinimumZoom() {
        guard !canvas.isZooming, !canvas.isZoomBouncing else {
            return
        }
        canvas.minimumZoomScale = min(minimumZoom, canvas.zoomScale)
    }

    /// Richtet den Ausschnitt beim ersten Aufbau ein und hält die Mitte fest, wenn sich die Größe der Ansicht ändert.
    override func layoutSubviews() {
        let previous = laidOutSize
        let center = previous == .zero ? nil : BoardCamera(
            center: CGPoint(
                x: (canvas.contentOffset.x + previous.width / 2) / max(canvas.zoomScale, 0.0001) - BoardInk.shift,
                y: (canvas.contentOffset.y + previous.height / 2) / max(canvas.zoomScale, 0.0001) - BoardInk.shift
            ),
            zoom: Double(canvas.zoomScale)
        )
        super.layoutSubviews()
        guard bounds.size != previous, bounds.width > 0, bounds.height > 0 else {
            return
        }
        laidOutSize = bounds.size
        canvas.frame = bounds
        if let pendingCamera {
            show(pendingCamera, animated: false)
        } else if let center {
            show(center, animated: false)
        } else {
            showAll(nil, animated: false)
        }
        if let frame = mindView?.editingFrame {
            reveal(frame.insetBy(dx: -24, dy: -24), animated: false)
        }
    }

    /// Legt Inhaltsgröße und die Lage der Elemente und Fundstellen zur aktuellen Zoomstufe fest.
    private func updateLayout() {
        let zoom = canvas.zoomScale
        let side = BoardInk.extent * zoom
        if canvas.contentSize.width != side {
            canvas.contentSize = CGSize(width: side, height: side)
        }
        for sheet in [elementsView, marksView, mindView].compactMap({ $0 }) as [UIView] {
            sheet.transform = CGAffineTransform(scaleX: zoom, y: zoom)
            sheet.center = CGPoint(x: side / 2, y: side / 2)
        }
        selection.layout()
        updateBackdrop()
    }

    /// Zeichnet den Hintergrund für den sichtbaren Ausschnitt.
    private func updateBackdrop() {
        backdrop.show(style: paperStyle, visible: visibleRect, zoom: canvas.zoomScale)
    }

    /// Zeichnet Textfelder und Bilder in der zur Zoomstufe passenden Auflösung.
    private func refreshContentScale() {
        let screenScale = window?.screen.scale ?? traitCollection.displayScale
        let scale = min(max(screenScale, 1) * max(canvas.zoomScale, 0.25), Self.maximumContentScale)
        elementsView.setContentScale(scale)
        mindView?.setContentScale(scale)
    }

    /// Meldet den geänderten Ausschnitt.
    private func reportMove() {
        updateBackdrop()
        delegate?.boardCanvasDidMove(self)
    }

    /// Die Fläche wurde verschoben.
    ///
    /// - Parameter scrollView: PencilKit-Fläche.
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        reportMove()
    }

    /// Die Fläche wurde gezoomt.
    ///
    /// - Parameter scrollView: PencilKit-Fläche.
    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        updateLayout()
        delegate?.boardCanvasDidMove(self)
    }

    /// Schärft Textfelder und Bilder nach dem Zoomen und gibt die kleinste Zoomstufe wieder frei.
    ///
    /// - Parameters:
    ///   - scrollView: PencilKit-Fläche.
    ///   - view: gezoomte Ansicht.
    ///   - scale: erreichte Zoomstufe.
    func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
        applyMinimumZoom()
        refreshContentScale()
    }

    // MARK: - Hintergrund und Werkzeug

    /// Setzt den Hintergrund der Fläche.
    ///
    /// - Parameter style: blank, Punkte oder Karos.
    func setPaper(_ style: PaperStyle) {
        paperStyle = style
        updateBackdrop()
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
        canvas.drawingPolicy = state.isFingerDrawingOn ? .anyInput : .pencilOnly
        hand.isActive = !state.isFingerDrawingOn && !isReadOnly
        canvas.isRulerActive = isRulerOn && state.activeTool == .pen && !isReadOnly
        // Ein anderes Werkzeug beendet die Auswahl; ein wartendes Symbol wartet weiter.
        selection.clear()
        updateInput()
    }

    /// Sperrt oder erlaubt Zeichnen, Auswahllinie und das Bearbeiten von Textfeldern und Bildern nach Werkzeug und Zustand der Auswahl.
    ///
    /// Solange ein Symbol auf einen Tipp wartet, wird weder gezeichnet noch ein Element bedient – der Tipp setzt nur das Symbol.
    private func updateInput() {
        guard let tool = appliedTool else {
            return
        }
        let active = tool.state.activeTool
        let isPlacing = selection.isPlacing
        canvas.drawingGestureRecognizer.isEnabled = !tool.isReadOnly && active != .elements && active != .lasso && !isPlacing
        selection.allowsFingers = tool.state.isFingerDrawingOn
        selection.isLassoOn = !tool.isReadOnly && active == .lasso && !isPlacing
        let editsElements = (tool.isReadOnly || active == .elements) && !isPlacing
        if elementsView.isEditingEnabled != editsElements {
            elementsView.isEditingEnabled = editsElements
        }
        if editsElements {
            canvas.bringSubviewToFront(elementsView)
        } else {
            canvas.insertSubview(elementsView, at: 0)
        }
        orderSheets()
    }

    // MARK: - Textfelder und Bilder

    /// Zeigt die Textfelder und Bilder der Fläche.
    ///
    /// - Parameters:
    ///   - elements: Elemente in Zeichenreihenfolge, Rahmen in Flächenkoordinaten.
    ///   - images: Bilder der Bildelemente nach Dateiname.
    func showElements(_ elements: [PageElement], images: [String: UIImage]) {
        elementsView.show(elements, images: images)
        knownElements = elementsView.elements
    }

    /// Macht Textfelder und Bilder bedienbar und legt sie über die Handschrift.
    private func enableElementEditing() {
        elementsView.isEditingEnabled = true
        canvas.bringSubviewToFront(elementsView)
        orderSheets()
    }

    /// Rahmen der gegebenen Größe um die Mitte des freien Teils der Ansicht.
    ///
    /// - Parameter size: Größe in Flächenkoordinaten.
    /// - Returns: Rahmen, begrenzt auf die Fläche.
    func centeredFrame(of size: CGSize) -> PageFrame {
        let covered = coveredEdges
        let zoom = Double(max(canvas.zoomScale, 0.0001))
        let center = camera.center
        let middle = CGPoint(x: Double(center.x) + (covered.left - covered.right) / 2 / zoom, y: Double(center.y) + (covered.top - covered.bottom) / 2 / zoom)
        return elementsView.limited(CGRect(x: middle.x - size.width / 2, y: middle.y - size.height / 2, width: size.width, height: size.height))
    }

    /// Fügt in der Mitte des sichtbaren Ausschnitts ein leeres Textfeld ein und beginnt die Eingabe.
    func insertText() {
        enableElementEditing()
        let wanted = centeredFrame(of: PageElementsView.newTextSize).staggered(past: elementsView.elements.map(\.frame))
        let element = PageElement.text(frame: elementsView.limited(wanted.cgRect), text: "")
        elementsView.add(element, image: nil, editing: false)
        for attempt in 1...2 {
            DispatchQueue.main.asyncAfter(deadline: .now() + PageCanvasView.editingDelay * Double(attempt)) { [weak self] in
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
        let wanted = centeredFrame(of: CGSize(width: image.size.width * scale, height: image.size.height * scale))
            .staggered(past: elementsView.elements.map(\.frame))
        let frame = elementsView.limited(wanted.cgRect)
        elementsView.add(.image(frame: frame, attachment: attachment), image: image, editing: false)
    }

    /// Wartet mit einem Symbol auf einen Tipp; der Tipp setzt seine Mitte (SW-38).
    ///
    /// Verarbeitung: Solange gewartet wird, wird nicht gezeichnet, und ein
    /// Tipp auf einen Knoten der Mindmap wählt ihn nicht aus. Das Symbol kommt
    /// wie vom Nutzer gezeichnet hinzu – ein Schritt der Rückgängig-Folge der
    /// Fläche – und erscheint ausgewählt im Rahmen.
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
            self.elementsView.addShape(style, at: self.canvas.convert(point, to: self.elementsView))
        }, done: done)
    }

    /// Wendet einen Schritt an den Formen an.
    ///
    /// - Parameters:
    ///   - step: Schritt.
    ///   - isUndo: `true` nimmt ihn zurück.
    private func apply(_ step: ShapeStep, isUndo: Bool) {
        isApplyingStep = true
        elementsView.replace(step.applied(to: elementsView.elements, isUndo: isUndo))
        isApplyingStep = false
    }

    /// Beendet das Warten auf einen Tipp, ohne ein Symbol einzufügen.
    func cancelPlacing() {
        selection.cancelPlacing()
    }

    /// Gibt geänderte Elemente weiter.
    func elementsViewDidChange(_ view: PageElementsView) {
        if !isApplyingStep, let step = ShapeStep(from: knownElements, to: view.elements) {
            history.record(.shapes(step))
        }
        knownElements = view.elements
        delegate?.boardCanvas(self, didChange: view.elements)
    }

    /// Gibt die geänderte Auswahl weiter und hält das gewählte Element sichtbar.
    func elementsViewDidChangeSelection(_ view: PageElementsView) {
        delegate?.boardCanvas(self, didSelect: view.selectedElement)
        if let frame = view.selectedElement?.frame {
            reveal(frame.cgRect.insetBy(dx: -12, dy: -28), animated: window != nil)
        }
    }

    // MARK: - Fundstellen

    /// Zeigt die Fundstellen der Suche.
    ///
    /// - Parameters:
    ///   - marks: Fundstellen in Flächenkoordinaten.
    ///   - currentIndex: Position der aktuellen Fundstelle oder `nil`.
    func showSearchMarks(_ marks: [SearchMark], currentIndex: Int?) {
        marksView.show(marks, currentIndex: currentIndex)
        canvas.bringSubviewToFront(marksView)
    }

    // MARK: - Kacheln

    /// Setzt die Striche der Fläche, ohne dass ein Schritt der Rückgängig-Folge entsteht.
    ///
    /// - Parameters:
    ///   - strokes: Striche in den Koordinaten der PencilKit-Fläche.
    ///   - marks: ihre Merkmale.
    private func setStrokes(_ strokes: [PKStroke], _ marks: [BoardInk.Mark]) {
        knownStrokes = strokes
        knownMarks = marks
        selection.interrupt()
        selection.revalidate()
        guard batchDepth == 0 else {
            needsCanvasUpdate = true
            return
        }
        showKnownStrokes()
    }

    /// Bringt den bekannten Stand auf die PencilKit-Fläche, ohne dass ein Schritt der Rückgängig-Folge entsteht.
    private func showKnownStrokes() {
        needsCanvasUpdate = false
        isSettingDrawing = true
        canvas.drawing = PKDrawing(strokes: knownStrokes)
        isSettingDrawing = false
        canvas.boardUndoManager.removeAllActions()
    }

    /// Fasst mehrere Änderungen an den gezeigten Kacheln zusammen.
    ///
    /// Verarbeitung: Jedes Setzen der Zeichnung kostet Zeit und Speicher
    /// im Verhältnis zu allen gezeigten Strichen. Kommen viele Kacheln
    /// auf einmal (Gesamtansicht), wird die PencilKit-Fläche deshalb erst
    /// am Ende einmal gesetzt; der bekannte Stand gilt sofort.
    ///
    /// - Parameter changes: Änderungen, z. B. das Aufnehmen mehrerer geladener Kacheln.
    func batch(_ changes: () -> Void) {
        batchDepth += 1
        changes()
        batchDepth -= 1
        if batchDepth == 0, needsCanvasUpdate {
            showKnownStrokes()
        }
    }

    /// Nimmt die Striche einer geladenen Kachel auf.
    ///
    /// Verarbeitung: Striche, die die Fläche schon zeigt (auch verschoben
    /// oder umgefärbt), kommen nicht doppelt. Die Reihenfolge folgt der
    /// Entstehungszeit, damit sich Striche verschiedener Kacheln so
    /// überdecken, wie sie geschrieben wurden.
    ///
    /// - Parameter strokes: Striche der Kachel in Flächenkoordinaten.
    func addTile(_ strokes: [PKStroke]) {
        let incoming = BoardInk.toCanvas(strokes)
        var allStrokes = knownStrokes
        var allMarks = knownMarks
        var newest = allMarks.last?.created ?? -.infinity
        var needsSorting = false
        var shown = Set(knownMarks.map { $0.identity(in: $0.tileOnCanvas) })
        for stroke in incoming {
            let mark = BoardInk.mark(stroke)
            guard shown.insert(mark.identity(in: mark.tileOnCanvas)).inserted else {
                continue
            }
            needsSorting = needsSorting || mark.created < newest
            newest = max(newest, mark.created)
            allStrokes.append(stroke)
            allMarks.append(mark)
        }
        guard allStrokes.count != knownStrokes.count else {
            return
        }
        if needsSorting {
            let order = allMarks.indices.sorted { (allMarks[$0].created, $0) < (allMarks[$1].created, $1) }
            allStrokes = order.map { allStrokes[$0] }
            allMarks = order.map { allMarks[$0] }
        }
        setStrokes(allStrokes, allMarks)
    }

    /// Gibt die Striche entladener Kacheln ab.
    ///
    /// - Parameter tiles: Kacheln, die nicht mehr gezeigt werden.
    func dropTiles(_ tiles: Set<TileID>) {
        let keep = knownMarks.indices.filter { !tiles.contains(knownMarks[$0].tileOnCanvas) }
        guard keep.count != knownMarks.count else {
            return
        }
        setStrokes(keep.map { knownStrokes[$0] }, keep.map { knownMarks[$0] })
    }

    /// Striche einer Kachel, wie die Fläche sie gerade zeigt.
    ///
    /// - Parameter tile: Kachel.
    /// - Returns: Striche in Flächenkoordinaten, in der Reihenfolge der Fläche.
    func strokes(of tile: TileID) -> [PKStroke] {
        BoardInk.toBoard(knownMarks.indices.filter { knownMarks[$0].tileOnCanvas == tile }.map { knownStrokes[$0] })
    }

    /// Ersetzt die Striche einer Kachel – nachdem das Modell sie mit dem Stand eines anderen Geräts zusammengeführt hat.
    ///
    /// - Parameters:
    ///   - tile: Kachel.
    ///   - strokes: neue Striche der Kachel in Flächenkoordinaten.
    func replaceTile(_ tile: TileID, with strokes: [PKStroke]) {
        let keep = knownMarks.indices.filter { knownMarks[$0].tileOnCanvas != tile }
        knownStrokes = keep.map { knownStrokes[$0] }
        knownMarks = keep.map { knownMarks[$0] }
        if strokes.isEmpty {
            setStrokes(knownStrokes, knownMarks)
        } else {
            let before = knownStrokes.count
            addTile(strokes)
            if knownStrokes.count == before {
                setStrokes(knownStrokes, knownMarks)
            }
        }
    }

    /// Kacheln, die geladen bleiben müssen, weil sich gemerkte Schritte auf sie beziehen.
    var pinnedTiles: Set<TileID> {
        history.allSteps.reduce(into: Set<TileID>()) { $0.formUnion($1.tiles) }
    }

    /// Kacheln, zu denen die Fläche gerade Striche zeigt.
    var shownTiles: Set<TileID> {
        Set(knownMarks.map(\.tileOnCanvas))
    }

    // MARK: - Schreibpausen

    /// Aktuelle Betriebszeit in Sekunden (dieselbe Uhr wie die Zeitpunkte der Berührungen).
    private var uptime: TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }

    /// `true`, wenn gerade nicht geschrieben wird: kein Werkzeug in Arbeit, und eine liegende Berührung verschiebt oder zoomt nur.
    var isIdle: Bool {
        let state = canvas.drawingGestureRecognizer.state
        let isDrawing = isUsingTool || state == .began || state == .changed
        let isMoving = canvas.isDragging || canvas.isZooming || canvas.isDecelerating
        return !isDrawing && !selection.isDragging && (!hasActiveTouch || isMoving) && uptime - lastActivity >= Self.quietTime
    }

    /// Führt eine Änderung aus, sobald nicht geschrieben wird – sie würde einen begonnenen Strich sonst abbrechen.
    ///
    /// - Parameter change: Änderung, z. B. das Aufnehmen einer geladenen Kachel.
    func whenIdle(_ change: @escaping () -> Void) {
        guard !isIdle || !pendingChanges.isEmpty else {
            change()
            return
        }
        pendingChanges.append(change)
        guard idleTimer == nil else {
            return
        }
        idleTimer = IdlePoll.start(for: self) { $0.runPendingChangesIfPossible() }
    }

    /// Führt die wartenden Änderungen aus, wenn die Schreibpause erreicht ist.
    func runPendingChangesIfPossible() {
        guard isIdle else {
            return
        }
        idleTimer?.invalidate()
        idleTimer = nil
        let changes = pendingChanges
        pendingChanges = []
        batch {
            changes.forEach { $0() }
        }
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

    // MARK: - Berührungen

    /// Verfolgt eine Berührung für die Erkennung des ruhig gehaltenen Stifts, des langen Drucks, des Tipps und der Schreibpausen.
    ///
    /// - Parameters:
    ///   - phase: Abschnitt der Berührung.
    ///   - point: Ort in der Fläche.
    ///   - time: Zeitpunkt in Sekunden.
    ///   - touchCount: Anzahl der Berührungen, die nach diesem Abschnitt auf der Fläche liegen; `nil` steht für eine einzelne.
    func track(_ phase: TouchObserver.Phase, at point: CGPoint, time: TimeInterval, touchCount: Int? = nil) {
        let touchCount = touchCount ?? (phase == .ended ? 0 : 1)
        switch phase {
        case .began:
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
                selection.tap(at: point)
                delegate?.boardCanvasDidTap(self)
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

    /// Ort der Fläche, an dem ein Ort der PencilKit-Fläche liegt.
    ///
    /// - Parameter point: Ort in den Inhaltskoordinaten der PencilKit-Fläche.
    /// - Returns: Ort in Flächenkoordinaten.
    func boardPoint(for point: CGPoint) -> CGPoint {
        let zoom = max(canvas.zoomScale, 0.0001)
        return CGPoint(x: point.x / zoom - BoardInk.shift, y: point.y / zoom - BoardInk.shift)
    }

    /// Rahmen in dieser Ansicht, an dem ein Rahmen der Fläche gerade zu sehen ist.
    ///
    /// - Parameter rect: Rahmen in Flächenkoordinaten.
    /// - Returns: Rahmen in den Koordinaten dieser Ansicht.
    func viewRect(forBoardRect rect: CGRect) -> CGRect {
        let zoom = canvas.zoomScale
        let content = CGRect(x: (rect.minX + BoardInk.shift) * zoom, y: (rect.minY + BoardInk.shift) * zoom, width: rect.width * zoom, height: rect.height * zoom)
        return canvas.convert(content, to: self)
    }

    /// Prüft, ob eine Berührung an einem Ort ein langer Druck werden kann: mit Stift oder Radierer, nicht auf einem Textfeld oder Bild.
    ///
    /// Beim Ansehen (iPhone) gibt es keinen langen Druck: Er öffnet die Stiftpalette, und Aufträge kennt die Fläche nicht.
    /// Auf einem Knoten der Mindmap gibt es ihn ebenfalls nicht.
    ///
    /// - Parameter point: Ort in der PencilKit-Fläche.
    /// - Returns: `true`, wenn dort ein langer Druck möglich ist.
    func canLongPress(at point: CGPoint) -> Bool {
        guard let tool = appliedTool, !tool.isReadOnly, tool.state.activeTool == .pen || tool.state.activeTool == .eraser else {
            return false
        }
        guard !selection.isPlacing, !selection.covers(point) else {
            return false
        }
        let onBoard = boardPoint(for: point)
        guard mindView?.model?.node(at: onBoard) == nil else {
            return false
        }
        return !elementsView.elements.contains { $0.frame.cgRect.contains(onBoard) }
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
    func longPressTimerFired() {
        longPressTimer = nil
        guard isLongPressPending, let start = touchStart, hasActiveTouch, canLongPress(at: start.point) else {
            return
        }
        isLongPressPending = false
        didLongPress = true
        shapeHold.interrupt()
        for recognizer in [canvas.drawingGestureRecognizer, canvas.panGestureRecognizer] where recognizer.isEnabled {
            recognizer.isEnabled = false
            recognizer.isEnabled = true
        }
        delegate?.boardCanvas(self, didLongPressAt: canvas.convert(start.point, to: self))
    }

    // MARK: - Änderungen der Zeichnung

    /// Die Zeichnung hat sich durch den Nutzer geändert.
    ///
    /// Verarbeitung: Aus dem Vergleich mit dem bekannten Stand entsteht ein
    /// Schritt der Rückgängig-Folge. Kam genau ein Strich hinzu und endete
    /// er mit ruhig gehaltenem Stift, wird er – bei eingeschalteter
    /// Formenerkennung – durch die erkannte Form ersetzt (ein eigener Schritt).
    ///
    /// - Parameter canvasView: PencilKit-Fläche.
    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        guard !isSettingDrawing else {
            return
        }
        lastActivity = uptime
        // Wer schreibt oder radiert, arbeitet nicht mehr an der Auswahl.
        selection.clear()
        let held = endedWithHold
        endedWithHold = false
        guard let step = adoptDrawing() else {
            return
        }
        if step.isSingleNewStroke, held, isShapeAssistOn, canvasView.tool is PKInkingTool {
            DispatchQueue.main.async { [weak self] in
                self?.replaceLastStrokeWithShape()
            }
        }
    }

    /// Übernimmt den Stand der PencilKit-Fläche als bekannten Stand und merkt die Änderung als Schritt.
    ///
    /// - Returns: Schritt oder `nil`, wenn sich nichts geändert hat.
    @discardableResult
    func adoptDrawing() -> InkStep? {
        let strokes = canvas.drawing.strokes
        let marks = strokes.map(BoardInk.mark)
        let step = InkStep.difference(from: knownStrokes, knownMarks, to: strokes, marks)
        knownStrokes = strokes
        knownMarks = marks
        canvas.boardUndoManager.removeAllActions()
        guard !step.isEmpty else {
            return nil
        }
        history.record(.ink(step))
        delegate?.boardCanvas(self, didChangeStrokesIn: step.tiles)
        return step
    }

    /// Ersetzt den zuletzt gezeichneten Strich durch die darin erkannte Form.
    ///
    /// - Returns: `true`, wenn eine Form erkannt und eingesetzt wurde.
    @discardableResult
    func replaceLastStrokeWithShape() -> Bool {
        guard let replaced = ShapeAssist.replacingLastStroke(in: canvas.drawing) else {
            return false
        }
        isSettingDrawing = true
        canvas.drawing = replaced
        isSettingDrawing = false
        return adoptDrawing() != nil
    }

    /// Übernimmt eine Form, die noch vor dem Abheben aus dem laufenden Strich entstanden ist (SW-44).
    ///
    /// Erst kommt der Originalstrich auf die Fläche, dann ersetzt ihn die Form – zwei Schritte der Rückgängig-Folge
    /// wie beim Umwandeln nach dem Abheben: Einmal „Rückgängig“ bringt den Originalstrich zurück.
    ///
    /// - Parameters:
    ///   - original: Originalstrich in den Koordinaten der PencilKit-Fläche.
    ///   - shape: Striche der Form in den Koordinaten der PencilKit-Fläche.
    func commitShape(original: PKStroke, shape: [PKStroke]) {
        guard !shape.isEmpty else {
            return
        }
        lastActivity = uptime
        selection.clear()
        let before = canvas.drawing.strokes
        commitInk(before + [original])
        commitInk(before + shape)
    }

    /// Setzt eine Zeichnung so, als hätte der Nutzer sie geändert: Der Unterschied wird ein Schritt der Rückgängig-Folge.
    ///
    /// - Parameter strokes: neue Striche in Flächenkoordinaten; ersetzt alle gezeigten.
    func setStrokesAsUserChange(_ strokes: [PKStroke]) {
        commitInk(BoardInk.toCanvas(strokes))
    }

    // MARK: - Rückgängig

    /// `true`, wenn sich ein Schritt zurücknehmen lässt.
    var canUndo: Bool {
        history.canUndo
    }

    /// `true`, wenn sich ein Schritt wiederherstellen lässt.
    var canRedo: Bool {
        history.canRedo
    }

    /// Nimmt den letzten Schritt zurück.
    func undo() {
        switch history.undo() {
        case .ink(let step):
            change(taking: step.added, placing: step.removed, tiles: step.tiles)
        case .mind(let step):
            mindView?.model?.apply(step, isUndo: true)
            mindView?.refresh()
        case .shapes(let step):
            apply(step, isUndo: true)
        case nil:
            break
        }
    }

    /// Stellt den zuletzt zurückgenommenen Schritt wieder her.
    func redo() {
        switch history.redo() {
        case .ink(let step):
            change(taking: step.removed, placing: step.added, tiles: step.tiles)
        case .mind(let step):
            mindView?.model?.apply(step, isUndo: false)
            mindView?.refresh()
        case .shapes(let step):
            apply(step, isUndo: false)
        case nil:
            break
        }
    }

    /// Wendet einen Schritt der Rückgängig-Folge an und meldet die betroffenen Kacheln.
    ///
    /// - Parameters:
    ///   - taking: Striche, die verschwinden.
    ///   - placing: Striche, die zurückkommen.
    ///   - tiles: Kacheln, deren Inhalt sich dadurch ändert.
    private func change(taking: [InkStep.Placed], placing: [InkStep.Placed], tiles: Set<TileID>) {
        var strokes = knownStrokes
        var marks = knownMarks
        InkStep.apply(&strokes, &marks, taking: taking, placing: placing)
        setStrokes(strokes, marks)
        delegate?.boardCanvas(self, didChangeStrokesIn: tiles)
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
            delegate?.boardCanvas(self, didReceive: gesture)
        }
    }
}

extension BoardCanvasView: InkSelectionHost {
    /// PencilKit-Fläche.
    var inkCanvas: PKCanvasView {
        canvas
    }

    /// Striche, die die Fläche zeigt; während einer Vorschau der wirkliche Stand.
    var inkStrokes: [PKStroke] {
        knownStrokes
    }

    /// Eine Auswahl bleibt auf der Fläche.
    var inkLimits: CGRect {
        CGRect(x: 0, y: 0, width: BoardInk.extent, height: BoardInk.extent)
    }

    /// Höhe, die die Stiftleiste am oberen Rand verdeckt.
    var inkCoveredTop: CGFloat {
        CGFloat(coveredEdges.top)
    }

    /// Zeigt während des Ziehens an einer Auswahl die Fläche ohne die gezogenen Striche – der bekannte Stand bleibt, es entsteht kein Schritt.
    ///
    /// - Parameter strokes: Striche der Vorschau; `nil` zeigt wieder den bekannten Stand.
    func previewInk(_ strokes: [PKStroke]?) {
        isSettingDrawing = true
        canvas.drawing = PKDrawing(strokes: strokes ?? knownStrokes)
        isSettingDrawing = false
        canvas.boardUndoManager.removeAllActions()
    }

    /// Ersetzt die gezeigten Striche so, als hätte der Nutzer sie geändert: Der Unterschied zum bekannten Stand wird ein Schritt der Rückgängig-Folge.
    ///
    /// - Parameter strokes: neue Striche in den Koordinaten der PencilKit-Fläche.
    func commitInk(_ strokes: [PKStroke]) {
        isSettingDrawing = true
        canvas.drawing = PKDrawing(strokes: strokes)
        isSettingDrawing = false
        adoptDrawing()
    }

    /// Auswahl oder Warten auf einen Tipp haben sich geändert.
    ///
    /// Zeichnen und Elemente werden nur neu gesperrt oder erlaubt, wenn das Warten auf einen Tipp beginnt oder endet.
    func inkSelectionDidChange() {
        if selection.isPlacing != wasPlacing {
            wasPlacing = selection.isPlacing
            updateInput()
        } else {
            orderSheets()
        }
    }
}

extension BoardCanvasView: HandGuardClient {
    /// Die Hand liegt auf: Laufendes Rollen, Zoomen und Ziehen an einem Knoten endet; war die Berührung eine Hand, kehrt die Fläche an die Stelle davor zurück.
    ///
    /// Zurückgekehrt wird nur an eine Stelle, die für diese Berührung gemerkt wurde (SW-71).
    ///
    /// - Parameter since: Aufsetzen der frühesten verworfenen Berührung, wenn die Fläche zurückkehrt; sonst `nil`.
    func handWasRejected(rewindsSince since: TimeInterval?) {
        touchObserver?.dropRejected()
        mindTouches?.cancelFinger()
        for recognizer in [canvas.panGestureRecognizer, canvas.pinchGestureRecognizer].compactMap({ $0 }) where recognizer.isEnabled {
            recognizer.isEnabled = false
            recognizer.isEnabled = true
        }
        if let since, let place = restingPlace, place.time >= since {
            restingPlace = nil
            show(place.camera, animated: false)
        }
    }
}
