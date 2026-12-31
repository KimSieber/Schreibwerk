//
//  PageCanvas.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 13.12.2026 (v0.1.1: Übernahme fremder Striche)
//  Geändert: 14.12.2026 (v0.1.6: Rahmen der Lupe)
//  Geändert: 15.12.2026 (v0.2.1: laufende Eingabe melden; beim Wechsel der Seite endet sie;
//  v0.2.4: Der Zugang gilt für Blatt und Fläche – `CanvasSurface`)
//  Geändert: 15.12.2026 (v0.2.6: Symbole aus „Zeichnen lernen“ einfügen)
//  Geändert: 16.12.2026 (v0.3.1: Eingabe beenden, Auswahl behalten – `endTyping`); 17.12.2026 (v0.3.3: Höhe der Leisten)
//  Geändert: 18.12.2026 (v0.3.4: Symbol einfügen wartet auf einen Tipp – `beginPlacing`, `cancelPlacing`, `isPlacingSymbol`)
//  Geändert: 22.12.2026 (v0.5.2: Ausschnitt merken und nach dem Start wiederherstellen, SW-56); 25.12.2026 (v0.6.1: Zoomen und Blättern mit dem Finger, SW-71, SW-70; Seite mit nicht lesbarer Handschrift ist für den Stift gesperrt, SW-74)
//
//  Zweck: Bindet die Zeichenfläche (`PageCanvasView`) in SwiftUI ein.
//  - `CanvasSurface`: was Stiftleiste, Stiftpalette und Leisten von einer
//    Zeichenfläche brauchen – das Blatt einer Seite und die Fläche eines
//    Whiteboards erfüllen es beide.
//  - `CanvasProxy`: Zugang der Oberfläche zur Zeichenfläche (Rückgängig,
//    Wiederherstellen, Stiftpalette) samt beobachtbarem Zustand.
//  - `PageCanvas`: übergibt Seiteninhalt und Werkzeug an die Fläche und
//    meldet Änderungen an das Modell der Notiz.
//
//  Abhängigkeiten: SwiftUI, Observation, PencilKit, SchreibwerkKern,
//  PageCanvasView, NoteEditorModel, ToolboxStore, LensStore.
//

import Observation
import PencilKit
import SchreibwerkKern
import SwiftUI

/// Was sich zurücknehmen und wiederherstellen lässt: eine Zeichenfläche oder das Zeichenfeld beim Üben.
protocol InkUndoing: AnyObject {
    /// `true`, wenn sich ein Schritt zurücknehmen lässt.
    var canUndo: Bool { get }
    /// `true`, wenn sich ein Schritt wiederherstellen lässt.
    var canRedo: Bool { get }

    /// Nimmt den letzten Schritt zurück.
    func undo()

    /// Stellt den zuletzt zurückgenommenen Schritt wieder her.
    func redo()
}

/// Zeichenfläche, wie Stiftleiste, Stiftpalette und Leisten sie ansprechen: das Blatt einer Seite oder die Fläche eines Whiteboards.
protocol CanvasSurface: InkUndoing {
    /// Textfelder und Bilder der Fläche.
    var elementsView: PageElementsView { get }

    /// Fügt in der Mitte des sichtbaren Ausschnitts ein leeres Textfeld ein und beginnt die Eingabe.
    func insertText()

    /// Fügt in der Mitte des sichtbaren Ausschnitts ein Bild ein.
    ///
    /// - Parameters:
    ///   - image: Bild.
    ///   - attachment: Dateiname des Bilds im Anhangsordner.
    func insertImage(_ image: UIImage, attachment: String)

    /// Wartet mit einer Vorlage auf einen Tipp und fügt sie dort als echte Striche ein – ein Schritt der Rückgängig-Folge.
    ///
    /// - Parameters:
    ///   - template: Vorlage aus „Zeichnen lernen“.
    ///   - pen: Stift, dessen Art, Farbe und Stärke die Striche bekommen.
    ///   - done: wird aufgerufen, wenn das Warten endet – `true` nach dem Einfügen, `false` nach dem Abbrechen.
    func beginPlacing(_ template: SketchTemplate, pen: PenPreset, done: @escaping (Bool) -> Void)

    /// Wartet mit einer Form auf einen Tipp und fügt sie dort ein.
    ///
    /// - Parameters:
    ///   - style: Aussehen der Form.
    ///   - done: wird aufgerufen, wenn das Warten endet – `true` nach dem Einfügen, `false` nach dem Abbrechen.
    func beginPlacing(_ style: ShapeLook, done: @escaping (Bool) -> Void)

    /// Fügt eine Form an einer Stelle ein, ohne das Werkzeug zu wechseln.
    ///
    /// - Parameters:
    ///   - style: Aussehen der Form.
    ///   - point: Mitte in den Koordinaten der Zeichenfläche.
    func insert(_ style: ShapeLook, at point: CGPoint)

    /// Beendet das Warten auf einen Tipp, ohne etwas einzufügen.
    func cancelPlacing()
}

extension PageCanvasView: CanvasSurface {}

/// Zugang der Oberfläche zur Zeichenfläche.
@Observable
final class CanvasProxy {
    /// Blatt einer Seite, sobald es aufgebaut ist; `nil` auf einer Fläche.
    @ObservationIgnored weak var view: PageCanvasView? {
        didSet {
            surface = view
        }
    }
    /// Zeichenfläche, sobald sie aufgebaut ist: das Blatt oder die Fläche eines Whiteboards.
    @ObservationIgnored weak var surface: (any CanvasSurface)? {
        didSet {
            undoing = surface
        }
    }
    /// Wer „Rückgängig“ und „Wiederholen“ ausführt: die Zeichenfläche – oder beim Üben in „Zeichnen lernen“ das Zeichenfeld.
    @ObservationIgnored weak var undoing: (any InkUndoing)?
    /// `true`, wenn sich ein Schritt zurücknehmen lässt.
    private(set) var canUndo = false
    /// `true`, wenn sich ein Schritt wiederherstellen lässt.
    private(set) var canRedo = false
    /// `true`, solange die runde Stiftpalette zu sehen ist.
    var isRingShown = false
    /// Gewähltes Textfeld oder Bild.
    var selectedElement: PageElement?
    /// Stelle des langen Drucks, über den die Stiftpalette geöffnet wurde; `nil`, wenn sie anders geöffnet wurde.
    private(set) var ringAnchor: RingAnchor?
    /// Auftrag, dessen Fenster offen ist.
    var openedAssignment: OpenedAssignment?
    /// Was auf den Tipp wartet, der seinen Ort bestimmt.
    enum Placing: Equatable {
        /// Symbol aus „Zeichnen lernen“.
        case symbol
        /// Form mit Füllung.
        case shape
        /// Notizzettel.
        case slip
    }

    /// Was gerade auf einen Tipp wartet, oder `nil`.
    private(set) var placing: Placing?

    /// `true`, solange etwas auf den Tipp wartet, der seinen Ort bestimmt.
    var isPlacingSymbol: Bool {
        placing != nil
    }
    /// Handballenschutz des Dokuments, gemeinsam für Zeichenfläche, Schreibstreifen und Leisten (SW-62).
    @ObservationIgnored let hand: HandGuard
    /// Zielseite, die das Loslassen gerade aufschlägt; `nil`, solange der Finger das Blatt nicht weit genug zieht.
    var turnHint: PageTurnTarget?
    /// Ausschnitt, den das Blatt nach dem Start zeigen soll; er wird genau einmal verbraucht.
    @ObservationIgnored var startViewport: SheetViewport?
    /// Nimmt den gezeigten Ausschnitt entgegen, sobald gerollt oder gezoomt wurde.
    @ObservationIgnored var onViewport: ((SheetViewport) -> Void)?

    /// Legt den Zugang an.
    ///
    /// - Parameter hand: Handballenschutz des Dokuments.
    init(hand: HandGuard = HandGuard()) {
        self.hand = hand
    }

    /// Stelle eines langen Drucks.
    struct RingAnchor: Equatable {
        /// Stelle in den Koordinaten der Zeichenfläche; dort liegt der Mittelpunkt der Stiftpalette.
        let point: CGPoint
        /// Höhe der Stelle in Seitenkoordinaten; dort wird ein Auftrag erfasst.
        let pageY: CGFloat
        /// `true`, wenn auf einen Notizzettel gedrückt wurde (SW-89).
        var isOnSlip = false
    }

    /// Auftrag, dessen Fenster gezeigt wird.
    struct OpenedAssignment: Identifiable, Equatable {
        /// Kennung des Auftrags.
        let id: UUID
        /// `true`, wenn der Auftrag gerade angelegt wurde: „Abbrechen“ verwirft ihn dann.
        let isNew: Bool
    }

    /// Öffnet die Stiftpalette an der Stelle eines langen Drucks.
    ///
    /// - Parameter anchor: Stelle des langen Drucks.
    func openRing(at anchor: RingAnchor) {
        surface?.elementsView.endEditing(true)
        ringAnchor = anchor
        isRingShown = true
    }

    /// Öffnet oder schließt die Stiftpalette ohne Bezug zu einer Stelle der Seite (Stiftleiste, Geste am Stift).
    func toggleRing() {
        ringAnchor = nil
        isRingShown.toggle()
    }

    /// Schließt die Stiftpalette.
    func closeRing() {
        isRingShown = false
        ringAnchor = nil
    }

    /// Höhe, auf der ein über die Stiftpalette gewählter Auftrag erfasst wird.
    ///
    /// - Returns: Höhe des langen Drucks; ohne ihn die Höhe des zuletzt geschriebenen Strichs der
    ///   Seite, ersatzweise die Mitte des sichtbaren Ausschnitts, in Seitenkoordinaten.
    func newAssignmentY() -> CGFloat {
        ringAnchor?.pageY ?? view?.fallbackAssignmentY() ?? 0
    }

    /// Rahmen in der Zeichenfläche, an dem das Zeichen eines Auftrags zu sehen ist.
    ///
    /// - Parameters:
    ///   - id: Kennung des Auftrags.
    ///   - assignments: Aufträge der gezeigten Seite.
    /// - Returns: Rahmen in den Koordinaten der Zeichenfläche oder `nil`, wenn die Seite den Auftrag nicht hat.
    func signFrame(of id: UUID, in assignments: [Assignment]) -> CGRect? {
        guard let view else {
            return nil
        }
        let placements = AssignmentLayout.placements(for: assignments, pageSize: PageSize(view.pageSize))
        return placements.first { $0.id == id }.map { view.viewRect(forPageRect: $0.sign.cgRect) }
    }

    /// Liest neu, ob sich Schritte zurücknehmen und wiederherstellen lassen.
    func refresh() {
        canUndo = undoing?.canUndo ?? false
        canRedo = undoing?.canRedo ?? false
    }

    /// Nimmt den letzten Schritt zurück.
    func undo() {
        undoing?.undo()
        refresh()
    }

    /// Stellt den zuletzt zurückgenommenen Schritt wieder her.
    func redo() {
        undoing?.redo()
        refresh()
    }

    /// Fügt ein leeres Textfeld ein und beginnt die Eingabe.
    func insertText() {
        surface?.insertText()
    }

    /// Fügt ein Bild ein.
    ///
    /// - Parameters:
    ///   - image: Bild.
    ///   - attachment: Dateiname des Bilds im Anhangsordner.
    func insertImage(_ image: UIImage, attachment: String) {
        surface?.insertImage(image, attachment: attachment)
    }

    /// Wartet mit einer Vorlage aus „Zeichnen lernen“ auf einen Tipp; dort wird sie als Striche eingefügt (SW-38).
    ///
    /// - Parameters:
    ///   - template: Vorlage.
    ///   - pen: Stift, dessen Art, Farbe und Stärke die Striche bekommen.
    func beginPlacing(_ template: SketchTemplate, pen: PenPreset) {
        guard let surface else {
            return
        }
        closeRing()
        surface.beginPlacing(template, pen: pen) { [weak self] _ in
            self?.placing = nil
            self?.refresh()
        }
        placing = .symbol
    }

    /// Wartet mit einer Form auf einen Tipp; dort erscheint sie, gewählt und mit Griffen (SW-61).
    ///
    /// - Parameters:
    ///   - style: Aussehen.
    ///   - onPlace: wird nach dem Einfügen aufgerufen.
    func beginPlacing(_ style: ShapeLook, onPlace: @escaping () -> Void) {
        guard let surface else {
            return
        }
        closeRing()
        surface.beginPlacing(style) { [weak self] isPlaced in
            self?.placing = nil
            if isPlaced {
                onPlace()
            }
            self?.refresh()
        }
        placing = .shape
    }

    /// Wartet mit einem Notizzettel auf einen Tipp; dort erscheint er und ist gewählt (SW-60).
    ///
    /// - Parameters:
    ///   - color: Farbe.
    ///   - onPlace: wird nach dem Einfügen aufgerufen.
    func beginPlacing(_ color: StickyColor, onPlace: @escaping () -> Void) {
        guard let view else {
            return
        }
        closeRing()
        view.beginPlacing(color) { [weak self] isPlaced in
            self?.placing = nil
            if isPlaced {
                onPlace()
            }
            self?.refresh()
        }
        placing = .slip
    }

    /// Fügt eine Form an der Stelle ein, an der die Stiftpalette geöffnet wurde, und schließt sie (SW-88).
    ///
    /// - Parameters:
    ///   - style: Aussehen.
    ///   - point: Stelle in den Koordinaten der Zeichenfläche.
    func insert(_ style: ShapeLook, at point: CGPoint) {
        closeRing()
        surface?.insert(style, at: point)
        refresh()
    }

    /// Fügt einen Notizzettel an der Stelle ein, an der die Stiftpalette geöffnet wurde, und schließt sie (SW-88).
    ///
    /// - Parameters:
    ///   - color: Farbe.
    ///   - point: Stelle in den Koordinaten der Zeichenfläche.
    func insert(_ color: StickyColor, at point: CGPoint) {
        closeRing()
        view?.insert(color, at: point)
        refresh()
    }

    /// Dupliziert die gewählte Form.
    func duplicateSelectedShape() {
        surface?.elementsView.duplicateSelectedShape()
    }

    /// Beendet das Warten auf einen Tipp, ohne etwas einzufügen.
    func cancelPlacing() {
        surface?.cancelPlacing()
    }

    /// Ändert das gewählte Element.
    ///
    /// - Parameter change: Änderung am Element.
    func updateSelectedElement(_ change: (inout PageElement) -> Void) {
        surface?.elementsView.updateSelected(change)
    }

    /// Gibt den Text, der gerade in ein Textfeld getippt wird, an das Modell weiter; die Eingabe läuft weiter.
    func commitTyping() {
        surface?.elementsView.commitTyping()
    }

    /// Beendet die Eingabe im gewählten Textfeld und blendet die Tastatur aus; die Auswahl bleibt.
    ///
    /// Grund: Ein Fenster, das an der Leiste des Textfelds hängt (Farbauswahl), läge auf kleineren
    /// iPads sonst unter der Bildschirmtastatur.
    func endTyping() {
        surface?.elementsView.endEditing(true)
    }

    /// Beendet Eingabe und Auswahl eines Textfelds oder Bilds und schließt die runde Stiftpalette.
    func endSelection() {
        surface?.elementsView.endEditing(true)
        surface?.elementsView.select(nil)
        closeRing()
    }

    /// Löscht das gewählte Element.
    func deleteSelectedElement() {
        if let id = selectedElement?.id {
            surface?.elementsView.delete(id)
        }
    }
}

/// Zeichenfläche der gezeigten Seite.
struct PageCanvas: UIViewRepresentable {
    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Zugang der Oberfläche zur Fläche.
    let proxy: CanvasProxy
    /// Lineal eingeblendet.
    let isRulerOn: Bool
    /// `true` sperrt das Zeichnen (iPhone).
    let isReadOnly: Bool
    /// `true`, solange das Raster der Seitenübersicht die Fläche verdeckt: keine Eingabe, für Bedienungshilfen unsichtbar.
    var isCovered = false
    /// Höhe, die Stiftleiste und Trefferleiste am oberen Rand verdecken.
    var topCover: CGFloat = 0
    /// Zustand der Lupe oder `nil`, wenn es auf dieser Fläche keine gibt.
    var lens: LensStore?

    /// Legt den Vermittler zwischen Fläche und Modell an.
    func makeCoordinator() -> Coordinator {
        Coordinator(model: model, toolbox: toolbox, proxy: proxy, lens: lens)
    }

    /// Baut die Zeichenfläche auf.
    func makeUIView(context: Context) -> PageCanvasView {
        let view = PageCanvasView(frame: .zero, hand: proxy.hand)
        view.delegate = context.coordinator
        proxy.view = view
        context.coordinator.connect(view)
        return view
    }

    /// Übergibt neu geladenen Seiteninhalt, geändertes Papier und das Werkzeug an die Fläche.
    func updateUIView(_ view: PageCanvasView, context: Context) {
        let coordinator = context.coordinator
        var isNewPage = false
        if let page = model.page {
            if coordinator.shownContent != model.contentVersion {
                coordinator.shownContent = model.contentVersion
                coordinator.shownPage = model.pageVersion
                if coordinator.shownPageID != page.id {
                    // Andere Seite: Eine laufende Eingabe gehört zur verlassenen Seite und ist dort schon gespeichert.
                    coordinator.shownPageID = page.id
                    isNewPage = true
                    view.elementsView.leavePage()
                    // Berührungen der verlassenen Seite gelten nicht weiter (SW-70).
                    view.forgetTouches()
                }
                view.load(pageSize: page.size.cgSize, paperStyle: page.paper.style, background: model.background, drawing: model.drawing)
                view.showElements(page.elements, images: model.images)
                coordinator.shownAssignments = -1
                if let start = proxy.startViewport {
                    proxy.startViewport = nil
                    if start.pageID == page.id {
                        view.restore(start)
                    }
                }
                proxy.refresh()
            } else if coordinator.shownPage != model.pageVersion {
                coordinator.shownPage = model.pageVersion
                view.updatePaper(pageSize: page.size.cgSize, paperStyle: page.paper.style)
                view.showElements(page.elements, images: model.images)
            }
        }
        view.apply(toolbox.state, isRulerOn: isRulerOn, isReadOnly: isReadOnly)
        view.isInkLocked = model.isDrawingUnreadable
        view.topCover = topCover
        view.isUserInteractionEnabled = !isCovered
        view.accessibilityElementsHidden = isCovered
        if model.page != nil, coordinator.shownSlips != model.slips.version || coordinator.shownSlipContent != model.contentVersion {
            coordinator.shownSlips = model.slips.version
            coordinator.shownSlipContent = model.contentVersion
            view.showSlips(model.slips)
        }
        coordinator.updateAssignments(on: view)
        coordinator.updateSearch(on: view)
        coordinator.updateLens(on: view)
        if isNewPage {
            coordinator.slideIn(on: view)
        }
    }

    /// Vermittelt Ereignisse der Zeichenfläche an Modell und Stiftleiste.
    final class Coordinator: PageCanvasViewDelegate {
        /// Zustand der geöffneten Notiz.
        let model: NoteEditorModel
        /// Zustand der Stiftleiste.
        let toolbox: ToolboxStore
        /// Zugang der Oberfläche zur Fläche.
        let proxy: CanvasProxy
        /// Stand des Seiteninhalts, den die Fläche zeigt.
        var shownContent = -1
        /// Seite, die die Fläche zeigt.
        var shownPageID: UUID?
        /// Stand der Notizzettel, den die Fläche zeigt.
        var shownSlips = -1
        /// Stand des Seiteninhalts, zu dem die gezeigten Notizzettel gehören.
        var shownSlipContent = -1
        /// Stand von Papier und Elementen, den die Fläche zeigt.
        var shownPage = -1
        /// Stand der Fundstellen, den die Fläche zuletzt angeordnet hat.
        var resolvedSearch = -1
        /// Stand der Fundstellen, den die Fläche zeigt.
        var shownSearch = -1
        /// Stand, zu dem die aktuelle Fundstelle zuletzt sichtbar gemacht wurde.
        var revealedSearch = 0
        /// Stand der Aufträge, den die Fläche zeigt.
        var shownAssignments = -1
        /// Stand der Anforderung zum Hervorheben eines Auftrags, der zuletzt erfüllt wurde.
        var shownHighlight = 0
        /// Zustand der Lupe oder `nil`.
        let lens: LensStore?
        /// Stand, zu dem das Blatt dem Rahmen der Lupe zuletzt gefolgt ist.
        var revealedLens = 0

        /// Legt den Vermittler an.
        ///
        /// - Parameters:
        ///   - model: Zustand der geöffneten Notiz.
        ///   - toolbox: Zustand der Stiftleiste.
        ///   - proxy: Zugang der Oberfläche zur Fläche.
        ///   - lens: Zustand der Lupe oder `nil`.
        init(model: NoteEditorModel, toolbox: ToolboxStore, proxy: CanvasProxy, lens: LensStore? = nil) {
            self.model = model
            self.toolbox = toolbox
            self.proxy = proxy
            self.lens = lens
        }

        /// Verbindet Modell und Fläche für Striche, die ein anderes Gerät gespeichert hat.
        ///
        /// Das Modell meldet wartende fremde Striche; zusammengeführt wird
        /// in der nächsten Schreibpause, und die Fläche zeigt das Ergebnis.
        ///
        /// - Parameter view: Zeichenfläche.
        func connect(_ view: PageCanvasView) {
            let model = model
            let proxy = proxy
            model.isCanvasIdle = { [weak view] in
                view?.isIdle ?? true
            }
            model.onRemoteDrawingPending = { [weak view, weak model] in
                guard let view else {
                    model?.mergeRemoteDrawing()
                    return
                }
                view.whenIdle {
                    model?.mergeRemoteDrawing()
                }
            }
            model.onDrawingMerged = { [weak view] drawing in
                view?.adoptExternalDrawing(drawing)
                proxy.refresh()
            }
            lens?.visibleRect = { [weak view] in
                view?.visiblePageRect
            }
        }

        /// Vergrößerung der Lupe als Text für Bedienungshilfen.
        ///
        /// - Parameter lens: Stand der Lupe.
        /// - Returns: z. B. „2,5-fach“.
        static func magnificationText(_ lens: Lens) -> String {
            let number = Double(lens.magnification).formatted(.number.precision(.fractionLength(1)))
            return String(localized: "\(number)-fach")
        }

        /// Bringt den Rahmen der Lupe auf das Blatt und lässt das Blatt ihm folgen, wenn er versetzt wurde.
        ///
        /// - Parameter view: Zeichenfläche.
        func updateLens(on view: PageCanvasView) {
            guard let lens else {
                return
            }
            let current = lens.lens
            let text = current.map { Self.magnificationText($0) }
            if current?.window != view.lensWindow || text != view.lensFrameView.accessibilityValue {
                view.showLens(current?.window, valueText: text)
            }
            if revealedLens != lens.revealVersion {
                revealedLens = lens.revealVersion
                if current != nil {
                    view.layoutIfNeeded()
                    view.revealLens(animated: view.window != nil)
                }
            }
        }

        /// Der Rahmen der Lupe wurde verschoben.
        func pageCanvas(_ view: PageCanvasView, didMoveLensTo origin: CGPoint) {
            lens?.move(to: origin)
            updateLens(on: view)
        }

        /// Die Größe des Rahmens der Lupe wurde geändert.
        func pageCanvas(_ view: PageCanvasView, didResizeLensToWidth width: CGFloat) {
            lens?.resize(toWidth: width)
            updateLens(on: view)
        }

        /// Ein Fingertipp setzt das Fenster der Lupe mit seiner Mitte an die Stelle.
        func pageCanvas(_ view: PageCanvasView, didAimLensAt point: CGPoint) {
            lens?.center(at: point)
            updateLens(on: view)
        }

        /// Ein Finger zieht das Blatt über seinen Rand: Ab der Schwelle nennt der Rand die Zielseite, das Loslassen blättert (SW-54).
        func pageCanvas(_ view: PageCanvasView, didPull direction: PageTurnDirection?, isReleased: Bool) {
            proxy.turnHint = isReleased ? nil : direction.flatMap { model.turnTarget($0) }
            guard isReleased, let direction, let target = model.turnTarget(direction) else {
                return
            }
            // Zur Auftragsliste und von ihr weg wird wie bisher ohne Übergang geblättert: Sie ist eine eigene Ansicht über dem Blatt.
            if !target.isList, !model.isListShown, !UIAccessibility.isReduceMotionEnabled {
                view.turnTransition.begin(direction, on: view)
            }
            let left = model.currentPageID
            Task { [weak view] in
                await model.turn(direction)
                if model.page == nil || model.isWaitingForStorage || model.currentPageID == left {
                    // Die Seite ist noch nicht geladen: Statt des Übergangs erscheint „Wird geladen …“. Wurde gar nicht
                    // geblättert, etwa nach einem Fehler beim Speichern, gibt es nichts einzufahren – die Abdeckung
                    // bliebe sonst liegen und nähme die nächste Berührung weg.
                    view?.turnTransition.end()
                }
            }
        }

        /// Lässt die neue Seite einfahren, sobald sie auf der Fläche liegt (SW-69).
        ///
        /// - Parameter view: Zeichenfläche.
        func slideIn(on view: PageCanvasView) {
            guard view.turnTransition.phase == .waiting else {
                return
            }
            guard let input = model.renderInput else {
                view.turnTransition.end()
                return
            }
            view.layoutIfNeeded()
            let frame = view.viewRect(forPageRect: CGRect(origin: .zero, size: view.pageSize))
            let scale = view.window?.screen.scale ?? view.traitCollection.displayScale
            let width = PageTurnTransition.imageWidth(sheetWidth: frame.width, viewWidth: view.bounds.width, scale: scale)
            view.turnTransition.slide(to: PageRenderer.image(input, width: width), frame: frame)
        }

        /// Die neue Höhe eines verschobenen Zeichens geht an das Modell und wird gespeichert wie jede andere Änderung.
        func pageCanvas(_ view: PageCanvasView, didMoveAssignment id: UUID, to y: Double) {
            model.assignments.move(id, to: y)
            updateAssignments(on: view)
        }

        /// Ein abgeschlossener Strich kann das Feld zum Weiterschreiben einblenden.
        func pageCanvas(_ view: PageCanvasView, didAddStrokeWith bounds: CGRect) {
            lens?.noteStroke(bounds: bounds)
        }

        /// Bringt die Fundstellen der Suche auf die Fläche.
        ///
        /// Verarbeitung: Neue Fundstellen des Modells werden auf der Fläche
        /// angeordnet (Textfelder brauchen dafür ihren gesetzten Text) und
        /// dem Zustand gemeldet; geänderte Fundstellen werden gezeichnet;
        /// die aktuelle Fundstelle wird in den sichtbaren Ausschnitt gebracht.
        ///
        /// - Parameter view: Zeichenfläche.
        func updateSearch(on view: PageCanvasView) {
            let search = model.search
            if resolvedSearch != search.inputVersion {
                resolvedSearch = search.inputVersion
                let marks = view.resolveSearchMarks(layoutMarks: search.layoutMarks, elementRanges: search.elementRanges)
                DispatchQueue.main.async {
                    search.show(marks)
                }
            }
            if shownSearch != search.displayVersion {
                shownSearch = search.displayVersion
                view.showSearchMarks(search.marks, currentIndex: search.marks.isEmpty ? nil : search.currentIndex)
            }
            if revealedSearch != search.revealVersion {
                revealedSearch = search.revealVersion
                if let mark = search.current {
                    view.layoutIfNeeded()
                    view.reveal(mark.frame, animated: view.window != nil)
                }
            }
        }

        /// Bringt die Zeichen der Aufträge auf die Fläche und hebt ein angefordertes Zeichen hervor.
        ///
        /// Verarbeitung: Die Zeichen werden gezeigt, sobald die Aufträge zur
        /// gezeigten Seite gehören. Eine Anforderung zum Hervorheben gilt als
        /// erfüllt, wenn die Seite das Zeichen zeigt; bis dahin (die Seite
        /// lädt noch) bleibt sie offen.
        ///
        /// - Parameter view: Zeichenfläche.
        func updateAssignments(on view: PageCanvasView) {
            let board = model.assignments
            let isCurrent = board.pageID == model.currentPageID && model.page != nil
            if shownAssignments != board.version, isCurrent {
                shownAssignments = board.version
                view.showAssignments(board.items)
            }
            if shownHighlight != board.highlightVersion, isCurrent, let id = board.highlightID, board.item(id) != nil {
                view.layoutIfNeeded()
                if view.revealAssignment(id) {
                    shownHighlight = board.highlightVersion
                }
            }
        }

        /// Gibt den gezeigten Ausschnitt weiter; daran setzt die App nach einem Neustart fort.
        func pageCanvasDidMove(_ view: PageCanvasView) {
            guard let onViewport = proxy.onViewport, let pageID = shownPageID, let viewport = view.viewport(of: pageID) else {
                return
            }
            onViewport(viewport)
        }

        /// Ein langer Druck öffnet die Stiftpalette an dieser Stelle.
        func pageCanvas(_ view: PageCanvasView, didLongPressAt pagePoint: CGPoint, anchor: CGPoint) {
            proxy.openRing(at: CanvasProxy.RingAnchor(point: anchor, pageY: pagePoint.y))
        }

        /// Ein langer Druck auf einen Notizzettel öffnet die Stiftpalette dort, ohne die Einträge, die zur Seite gehören (SW-89).
        func pageCanvas(_ view: PageCanvasView, didLongPressSlipAt anchor: CGPoint) {
            proxy.openRing(at: CanvasProxy.RingAnchor(point: anchor, pageY: 0, isOnSlip: true))
        }

        /// Ein Tipp auf das Zeichen eines Auftrags öffnet sein Fenster.
        func pageCanvas(_ view: PageCanvasView, didTapAssignment id: UUID) {
            view.elementsView.endEditing(true)
            proxy.closeRing()
            proxy.openedAssignment = CanvasProxy.OpenedAssignment(id: id, isNew: false)
        }

        /// Ein Tipp auf die Seite beendet die Suche samt Markierungen; wird im Suchfeld geschrieben, geht nur die Tastatur.
        func pageCanvasDidTap(_ view: PageCanvasView) {
            if model.search.isEditing {
                model.search.endEditing()
            } else {
                model.closeSearch()
            }
        }

        /// Gibt die geänderte Handschrift an das Modell weiter.
        func pageCanvasDrawingDidChange(_ view: PageCanvasView) {
            model.drawingChanged(view.canvas.drawing)
            DispatchQueue.main.async { [proxy] in
                proxy.refresh()
            }
        }

        /// Führt die Aktion aus, mit der die Geste am Apple Pencil belegt ist.
        func pageCanvas(_ view: PageCanvasView, didReceive gesture: PencilGestureKind) {
            let action = gesture == .doubleTap ? toolbox.state.doubleTapAction : toolbox.state.squeezeAction
            var handled = false
            toolbox.update { handled = $0.perform(action) }
            guard !handled else {
                return
            }
            switch action {
            case .showPalette:
                proxy.toggleRing()
            case .undo:
                proxy.undo()
            default:
                break
            }
        }

        /// Gibt geänderte Elemente der Seite an das Modell weiter.
        func pageCanvas(_ view: PageCanvasView, didChange elements: [PageElement]) {
            model.updateElements(elements)
            proxy.refresh()
        }

        /// Ein Notizzettel wurde geändert: Die Knöpfe für „Rückgängig“ folgen.
        func pageCanvasDidChangeSlips(_ view: PageCanvasView) {
            model.search.clear()
            proxy.refresh()
        }

        /// Merkt das gewählte Element für die Oberfläche.
        func pageCanvas(_ view: PageCanvasView, didSelect element: PageElement?) {
            proxy.selectedElement = element
        }
    }
}
