//
//  InkSelectionController.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.4)
//
//  Zweck: Die eigene Auswahl von Handschrift (SW-39) und das Einfügen
//  eines Symbols an der getippten Stelle (SW-38) – für das Blatt einer
//  Notiz, das Whiteboard und die freie Handschrift der Mindmap.
//
//  Verarbeitung:
//  - Mit dem Lasso zeichnet der Nutzer eine Auswahllinie; ausgewählt sind
//    die Striche, die überwiegend darin liegen (Regel im Kern). Ein Tipp
//    auf einen Strich wählt diesen einen.
//  - Um die Auswahl liegt ein Rahmen: Ziehen verschiebt, ein Eckgriff
//    ändert die Größe bei festem Seitenverhältnis. Geändert wird die
//    Abbildung der Striche, nicht ihre Punkte – so ändert sich die
//    Strichstärke im selben Verhältnis, und ein Strich bleibt für den
//    Abgleich derselbe.
//  - Während des Ziehens wandert ein Bild der Auswahl; die Zeichnung wird
//    erst am Ende geändert. Jede Handlung ist genau ein Schritt für
//    „Rückgängig“ – ihn führt die Fläche (`commitInk`).
//  - Kopien (Duplizieren, Einfügen) bekommen eine neue Entstehungszeit,
//    sonst hielte der Abgleich sie für den Ursprungsstrich.
//  - Ein Symbol wartet auf einen Tipp; es erscheint dort ausgewählt.
//
//  Abgrenzung: Aussehen von Rahmen, Leiste und Auswahllinie →
//  InkSelectionView. Regeln und Geometrie → Kern (`InkSelection`,
//  `SelectionFrame`). Textfelder und Bilder behalten ihre eigenen Griffe
//  (`PageElementsView`).
//
//  Abhängigkeiten: PencilKit, UIKit, UniformTypeIdentifiers, SchreibwerkKern.
//

import PencilKit
import SchreibwerkKern
import UIKit
import UniformTypeIdentifiers

/// Fläche, auf der die Auswahl arbeitet: das Blatt einer Seite oder die Fläche eines Whiteboards.
protocol InkSelectionHost: AnyObject {
    /// PencilKit-Fläche; Rahmen, Leiste und Auswahllinie liegen als Unteransichten darauf.
    var inkCanvas: PKCanvasView { get }
    /// Alle Striche der Fläche in den Koordinaten der PencilKit-Fläche – ohne eine laufende Vorschau.
    var inkStrokes: [PKStroke] { get }
    /// Bereich in den Koordinaten der PencilKit-Fläche, in dem eine Auswahl bleiben muss.
    var inkLimits: CGRect { get }
    /// Höhe am oberen Rand der Fläche, die Leisten verdecken.
    var inkCoveredTop: CGFloat { get }
    /// Verdeckter Bereich in der Ansicht, dem die Leiste ausweicht, oder `.null`.
    var inkCoveredCorner: CGRect { get }

    /// Zeigt während des Ziehens vorübergehend andere Striche – ohne Schritt für „Rückgängig“ und ohne Meldung.
    ///
    /// - Parameter strokes: Striche in den Koordinaten der PencilKit-Fläche; `nil` zeigt wieder den wirklichen Stand.
    func previewInk(_ strokes: [PKStroke]?)

    /// Ersetzt alle Striche der Fläche – genau ein Schritt für „Rückgängig“.
    ///
    /// - Parameter strokes: neue Striche in den Koordinaten der PencilKit-Fläche.
    func commitInk(_ strokes: [PKStroke])

    /// Auswahl oder Warten auf einen Tipp haben sich geändert: Die Fläche ordnet ihre Ebenen und sperrt oder erlaubt das Zeichnen.
    func inkSelectionDidChange()
}

/// Hilfen für Striche: Abtasten, Rahmen, Abbilden, Kopieren, Bild.
nonisolated enum InkStrokes {
    /// Größte Kantenlänge des Bilds einer Auswahl in Pixel.
    static let maximumImageSide: CGFloat = 3072

    /// Gemeinsamer Rahmen von Strichen.
    ///
    /// - Parameter strokes: Striche.
    /// - Returns: Rahmen einschließlich der Strichstärke; `nil` ohne Striche.
    static func bounds(of strokes: [PKStroke]) -> CGRect? {
        let boxes = strokes.map(\.renderBounds).filter { !$0.isNull && !$0.isInfinite }
        guard let first = boxes.first else {
            return nil
        }
        return boxes.dropFirst().reduce(first) { $0.union($1) }
    }

    /// Bildet Striche ab, ohne ihre Punkte anzufassen.
    ///
    /// - Parameters:
    ///   - strokes: Striche.
    ///   - transform: Abbildung in den Koordinaten der Fläche.
    /// - Returns: verschobene oder skalierte Striche; die Strichstärke folgt der Abbildung.
    static func transformed(_ strokes: [PKStroke], by transform: CGAffineTransform) -> [PKStroke] {
        strokes.map { stroke in
            var copy = stroke
            copy.transform = stroke.transform.concatenating(transform)
            return copy
        }
    }

    /// Kopien von Strichen mit neuer Entstehungszeit.
    ///
    /// Grund: Abgleich und Kacheln erkennen einen Strich an Entstehungszeit, Punktzahl und Anfang wieder;
    /// eine Kopie mit denselben Merkmalen gälte als der Ursprungsstrich und ginge verloren.
    ///
    /// - Parameters:
    ///   - strokes: Striche.
    ///   - date: Entstehungszeit der Kopien.
    /// - Returns: Kopien mit gleicher Tinte, gleichen Punkten, gleicher Abbildung und gleicher Maske.
    static func copies(of strokes: [PKStroke], date: Date = Date()) -> [PKStroke] {
        strokes.map { stroke in
            let path = PKStrokePath(controlPoints: Array(stroke.path), creationDate: date)
            return PKStroke(ink: stroke.ink, path: path, transform: stroke.transform, mask: stroke.mask)
        }
    }

    /// Bild von Strichen.
    ///
    /// - Parameters:
    ///   - strokes: Striche.
    ///   - rect: Ausschnitt in den Koordinaten der Striche.
    ///   - scale: gewünschte Auflösung in Pixel je Punkt; sie wird begrenzt, damit das Bild nicht zu groß wird.
    /// - Returns: Bild auf durchsichtigem Grund, in hellen Farben wie auf der Fläche.
    static func image(of strokes: [PKStroke], in rect: CGRect, scale: CGFloat) -> UIImage {
        let longest = max(rect.width, rect.height, 1)
        let applied = max(min(scale, maximumImageSide / longest), 0.05)
        var image = UIImage()
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = PKDrawing(strokes: strokes).image(from: rect, scale: applied)
        }
        return image
    }
}

/// Zwischenablage für Handschrift.
nonisolated enum InkClipboard {
    /// Art, unter der PencilKit Zeichnungen in die Zwischenablage legt.
    static let drawingType = PKAppleDrawingTypeIdentifier as String

    /// Legt Striche in die Zwischenablage – als Zeichnung für Schreibwerk und andere PencilKit-Apps und als Bild für alle anderen.
    ///
    /// - Parameters:
    ///   - strokes: Striche.
    ///   - pasteboard: Zwischenablage.
    static func write(_ strokes: [PKStroke], to pasteboard: UIPasteboard) {
        var item: [String: Any] = [drawingType: PKDrawing(strokes: strokes).dataRepresentation()]
        if let rect = InkStrokes.bounds(of: strokes), let png = InkStrokes.image(of: strokes, in: rect, scale: 2).pngData() {
            item[UTType.png.identifier] = png
        }
        pasteboard.setItems([item])
    }

    /// Prüft, ob die Zwischenablage Handschrift enthält – ohne den Inhalt zu lesen.
    ///
    /// - Parameter pasteboard: Zwischenablage.
    /// - Returns: `true`, wenn eine Zeichnung darin liegt.
    static func hasStrokes(in pasteboard: UIPasteboard) -> Bool {
        pasteboard.contains(pasteboardTypes: [drawingType])
    }

    /// Liest die Handschrift aus der Zwischenablage.
    ///
    /// - Parameter pasteboard: Zwischenablage.
    /// - Returns: Striche; leer, wenn keine lesbare Zeichnung darin liegt.
    static func strokes(from pasteboard: UIPasteboard) -> [PKStroke] {
        guard let data = pasteboard.data(forPasteboardType: drawingType), let drawing = try? PKDrawing(data: data) else {
            return []
        }
        return drawing.strokes
    }
}

/// Steuert Auswahl und Einfügen an der getippten Stelle auf einer Zeichenfläche.
final class InkSelectionController: NSObject {
    /// Versatz einer duplizierten Auswahl gegenüber dem Original in Punkt der Fläche.
    static let duplicateOffset: CGFloat = 24
    /// Abstand vom Tipp, bis zu dem ein Strich als getroffen gilt, in Punkt der Anzeige.
    static let tapReach: CGFloat = 12
    /// Abstand der Leiste vom Rahmen in Punkt der Anzeige.
    static let barGap: CGFloat = 8
    /// Verhältnis, um das die Bedienungshilfen die Auswahl je Schritt vergrößern.
    static let adjustFactor: CGFloat = 1.1

    /// Was auf einen Tipp wartet.
    struct Placement {
        /// Gegenstand, der an der getippten Stelle erscheint.
        enum Subject {
            /// Symbol: Vorlage aus „Zeichnen lernen“ und Stift, dessen Art, Farbe und Stärke die Striche bekommen.
            case symbol(SketchTemplate, PenPreset)
            /// Etwas anderes als Handschrift (Form, Notizzettel): erhält die Stelle in den Inhaltskoordinaten der PencilKit-Fläche.
            case spot((CGPoint) -> Void)
        }

        /// Gegenstand.
        let subject: Subject
        /// Wird aufgerufen, wenn das Warten endet: `true` nach dem Einfügen, `false` nach dem Abbrechen.
        let done: (Bool) -> Void
    }

    /// Fläche, auf der die Auswahl arbeitet.
    private(set) weak var host: InkSelectionHost?
    /// Rahmen um die Auswahl.
    let frameView = InkSelectionFrameView(frame: .zero)
    /// Leiste mit den Handlungen.
    // Dialog: auswahl.leiste
    let bar = InkSelectionBar(frame: .zero)
    /// Auswahllinie, solange sie gezeichnet wird.
    let traceView = LassoTraceView(frame: .zero)
    /// Geste, mit der die Auswahllinie gezeichnet wird.
    let lassoRecognizer = UIPanGestureRecognizer()
    /// Zwischenablage; in Tests eine eigene.
    var pasteboard = UIPasteboard.general
    /// Prüft, ob eine Ansicht der Fläche Berührungen für sich beansprucht (Zeichen eines Auftrags, Rahmen der Lupe, bedienbare Textfelder und Bilder); dort beginnt keine Auswahllinie.
    var isForeign: ((UIView?) -> Bool)?

    /// Ausgewählte Striche, wie sie auf der Fläche liegen.
    private(set) var selected: [PKStroke] = []
    /// Rahmen der Auswahl in den Koordinaten der PencilKit-Fläche; `nil` ohne Auswahl.
    private(set) var frame: CGRect?
    /// Rahmen beim Beginn des Ziehens; `nil`, solange nicht gezogen wird.
    private(set) var dragStart: CGRect?
    /// Symbol, das auf einen Tipp wartet.
    private(set) var placement: Placement?
    /// Stelle in den Koordinaten der PencilKit-Fläche, an der „Einfügen“ angeboten wird.
    private(set) var pastePoint: CGPoint?
    /// Punkte der Auswahllinie in den Koordinaten der PencilKit-Fläche, solange sie gezeichnet wird.
    private(set) var trace: [CGPoint] = []

    /// `true`, solange das Lasso gewählt ist und auf der Fläche gezeichnet werden darf.
    var isLassoOn = false {
        didSet {
            guard isLassoOn != oldValue else {
                return
            }
            lassoRecognizer.isEnabled = isLassoOn
            if !isLassoOn {
                endTrace()
                hidePaste()
            }
        }
    }

    /// `true`, wenn auch der Finger die Auswahllinie zeichnet; sonst nur der Stift.
    var allowsFingers = true {
        didSet {
            let pencil = NSNumber(value: UITouch.TouchType.pencil.rawValue)
            let direct = NSNumber(value: UITouch.TouchType.direct.rawValue)
            lassoRecognizer.allowedTouchTypes = allowsFingers ? [direct, pencil] : [pencil]
        }
    }

    /// `true`, solange an der Auswahl gezogen wird.
    var isDragging: Bool {
        dragStart != nil
    }

    /// `true`, solange ein Symbol auf einen Tipp wartet.
    var isPlacing: Bool {
        placement != nil
    }

    /// `true`, wenn gerade Striche ausgewählt sind.
    var hasSelection: Bool {
        frame != nil
    }

    /// Ansichten der Auswahl, die über allen Ebenen der Fläche liegen, von unten nach oben.
    var overlays: [UIView] {
        [traceView, frameView, bar]
    }

    /// Ansichten, die Bedienungshilfen gerade ansprechen können.
    var accessibleViews: [UIView] {
        (frameView.isHidden ? [] : [frameView]) + (bar.isHidden ? [] : bar.buttons)
    }

    /// Verbindet die Auswahl mit einer Fläche.
    ///
    /// Verarbeitung: Rahmen, Leiste und Auswahllinie kommen auf die
    /// PencilKit-Fläche. Das Verschieben der Fläche wartet, bis feststeht,
    /// dass weder am Rahmen gezogen noch eine Auswahllinie gezeichnet wird.
    ///
    /// - Parameter host: Blatt oder Fläche.
    func attach(to host: InkSelectionHost) {
        self.host = host
        let canvas = host.inkCanvas
        frameView.isHidden = true
        frameView.onDrag = { [weak self] mode, translation, state in
            self?.drag(mode, translation: translation, state: state)
        }
        frameView.onAdjust = { [weak self] direction in
            self?.adjust(direction)
        }
        frameView.onAction = { [weak self] action in
            self?.perform(action)
        }
        bar.onAction = { [weak self] action in
            self?.perform(action)
        }
        overlays.forEach(canvas.addSubview)
        lassoRecognizer.addTarget(self, action: #selector(handleLasso(_:)))
        lassoRecognizer.maximumNumberOfTouches = 1
        lassoRecognizer.isEnabled = false
        lassoRecognizer.delegate = self
        canvas.addGestureRecognizer(lassoRecognizer)
        canvas.panGestureRecognizer.require(toFail: frameView.panRecognizer)
        canvas.panGestureRecognizer.require(toFail: lassoRecognizer)
    }

    // MARK: - Koordinaten

    /// Zoomstufe der Fläche.
    private var zoom: CGFloat {
        max(host?.inkCanvas.zoomScale ?? 1, 0.0001)
    }

    /// Ort der Fläche, an dem ein Ort der Anzeige liegt.
    ///
    /// - Parameter point: Ort in den Inhaltskoordinaten der PencilKit-Fläche.
    /// - Returns: Ort in den Koordinaten der Striche.
    func inkPoint(for point: CGPoint) -> CGPoint {
        CGPoint(x: point.x / zoom, y: point.y / zoom)
    }

    /// Rahmen der Anzeige, an dem ein Rahmen der Fläche liegt.
    ///
    /// - Parameter rect: Rahmen in den Koordinaten der Striche.
    /// - Returns: Rahmen in den Inhaltskoordinaten der PencilKit-Fläche.
    func contentRect(for rect: CGRect) -> CGRect {
        CGRect(x: rect.minX * zoom, y: rect.minY * zoom, width: rect.width * zoom, height: rect.height * zoom)
    }

    // MARK: - Anzeige

    /// Legt Rahmen und Leiste zur aktuellen Zoomstufe auf die Fläche.
    func layout() {
        guard let host else {
            return
        }
        if let frame {
            let content = contentRect(for: frame)
            frameView.frame = content.insetBy(dx: -InkSelectionFrameView.band, dy: -InkSelectionFrameView.band)
            frameView.isHidden = false
            frameView.setNeedsDisplay()
            bar.show(isDragging ? [] : [.duplicate, .copy, .cut, .delete])
            placeBar(around: frameView.frame, on: host.inkCanvas, coveredTop: host.inkCoveredTop, corner: host.inkCoveredCorner)
        } else {
            frameView.isHidden = true
            if let pastePoint {
                bar.show([.paste])
                let at = contentRect(for: CGRect(origin: pastePoint, size: .zero))
                placeBar(around: at, on: host.inkCanvas, coveredTop: host.inkCoveredTop, corner: host.inkCoveredCorner)
            } else {
                bar.show([])
            }
        }
    }

    /// Setzt die Leiste über einen Rahmen – oder darunter, wenn darüber kein Platz ist – und hält sie im sichtbaren Ausschnitt.
    ///
    /// - Parameters:
    ///   - rect: Rahmen in den Inhaltskoordinaten der PencilKit-Fläche.
    ///   - canvas: PencilKit-Fläche.
    ///   - coveredTop: Höhe, die Leisten am oberen Rand verdecken.
    ///   - corner: verdeckter Bereich im sichtbaren Ausschnitt oder `.null`.
    private func placeBar(around rect: CGRect, on canvas: UIScrollView, coveredTop: CGFloat, corner: CGRect) {
        let size = bar.bounds.size
        let visible = CGRect(origin: canvas.contentOffset, size: canvas.bounds.size)
        var origin = CGPoint(x: rect.midX - size.width / 2, y: rect.minY - Self.barGap - size.height)
        if origin.y < visible.minY + coveredTop + Self.barGap {
            origin.y = rect.maxY + Self.barGap
        }
        if visible.width > size.width + 2 * Self.barGap {
            origin.x = min(max(origin.x, visible.minX + Self.barGap), visible.maxX - Self.barGap - size.width)
        }
        let covered = corner.offsetBy(dx: visible.minX, dy: visible.minY).insetBy(dx: -Self.barGap, dy: -Self.barGap)
        if covered.intersects(CGRect(origin: origin, size: size)) {
            // Links daneben, sonst darunter.
            if covered.minX - size.width >= visible.minX + Self.barGap {
                origin.x = covered.minX - size.width
            } else {
                origin.y = covered.maxY
            }
        }
        bar.frame = CGRect(origin: origin, size: size)
    }

    /// Meldet der Fläche eine Änderung und ordnet die Anzeige neu.
    private func refresh() {
        layout()
        host?.inkSelectionDidChange()
    }

    // MARK: - Auswahl

    /// Wählt Striche aus und zeigt den Rahmen.
    ///
    /// - Parameter strokes: Striche, wie sie auf der Fläche liegen; ohne Striche endet die Auswahl.
    func select(_ strokes: [PKStroke]) {
        hidePaste()
        selected = strokes
        frame = InkStrokes.bounds(of: strokes)
        if frame == nil {
            selected = []
        }
        refresh()
    }

    /// Beendet die Auswahl; die Striche bleiben, wie sie sind.
    func clear() {
        guard hasSelection || pastePoint != nil else {
            return
        }
        if isDragging {
            dragStart = nil
            frameView.preview.isHidden = true
            host?.previewInk(nil)
        }
        pastePoint = nil
        selected = []
        frame = nil
        refresh()
    }

    /// Beendet ein laufendes Ziehen samt Auswahl, wenn die Zeichnung währenddessen von anderer Seite ersetzt wird
    /// („Rückgängig“ mit einem zweiten Finger, anderes Gerät); die Striche bleiben, wie sie vor dem Ziehen waren.
    func interrupt() {
        if isDragging {
            clear()
        }
    }

    /// Setzt alles zurück, wenn die Fläche einen anderen Inhalt zeigt (andere Seite): Auswahl, Auswahllinie und ein wartendes Symbol.
    func reset() {
        endTrace()
        clear()
        cancelPlacing()
    }

    /// Stellen der ausgewählten Striche in der Reihenfolge der Fläche.
    ///
    /// - Parameter all: alle Striche der Fläche.
    /// - Returns: Stellen in aufsteigender Folge; `nil`, wenn nicht mehr jeder ausgewählte Strich unverändert auf der Fläche liegt.
    func indices(in all: [PKStroke]) -> [Int]? {
        var wanted: [BoardInk.Mark: Int] = [:]
        for stroke in selected {
            wanted[BoardInk.mark(stroke), default: 0] += 1
        }
        var found: [Int] = []
        for (index, stroke) in all.enumerated() where found.count < selected.count {
            let mark = BoardInk.mark(stroke)
            if let count = wanted[mark], count > 0 {
                wanted[mark] = count - 1
                found.append(index)
            }
        }
        return found.count == selected.count ? found : nil
    }

    /// Prüft nach einer Änderung der Fläche von anderer Seite (Rückgängig, anderes Gerät, Kacheln), ob die Auswahl noch besteht, und beendet sie sonst.
    func revalidate() {
        guard hasSelection, !isDragging, let host else {
            return
        }
        if indices(in: host.inkStrokes) == nil {
            clear()
        }
    }

    // MARK: - Auswahllinie

    /// Verfolgt die Geste der Auswahllinie.
    ///
    /// - Parameter recognizer: Geste.
    @objc private func handleLasso(_ recognizer: UIPanGestureRecognizer) {
        trace(at: recognizer.location(in: host?.inkCanvas), state: recognizer.state)
    }

    /// Verarbeitet einen Abschnitt der Auswahllinie.
    ///
    /// - Parameters:
    ///   - point: Ort in den Inhaltskoordinaten der PencilKit-Fläche.
    ///   - state: Abschnitt der Geste.
    func trace(at point: CGPoint, state: UIGestureRecognizer.State) {
        switch state {
        case .began:
            clear()
            trace = [inkPoint(for: point)]
        case .changed:
            trace.append(inkPoint(for: point))
            traceView.show(trace.map { CGPoint(x: $0.x * zoom, y: $0.y * zoom) })
        case .ended:
            trace.append(inkPoint(for: point))
            let outline = trace
            endTrace()
            select(strokes(in: outline))
        default:
            endTrace()
        }
    }

    /// Verwirft eine begonnene Auswahllinie.
    func endTrace() {
        trace = []
        traceView.show([])
    }

    /// Bricht eine begonnene Auswahllinie ab – etwa wenn ein zweiter Finger aufsetzt und die Fläche verschoben wird.
    func cancelTrace() {
        guard lassoRecognizer.isEnabled else {
            return
        }
        lassoRecognizer.cancelCurrent()
        endTrace()
    }

    /// Striche, die eine Auswahllinie erfasst.
    ///
    /// - Parameter outline: Punkte der Linie in den Koordinaten der Striche.
    /// - Returns: Striche, die überwiegend in der Linie liegen.
    func strokes(in outline: [CGPoint]) -> [PKStroke] {
        guard let host, let box = InkSelection.bounds(of: outline) else {
            return []
        }
        let all = host.inkStrokes
        // Abgetastet wird nur, was in der Nähe der Linie liegt; alles andere kann nicht überwiegend darin liegen.
        let points = all.map { $0.renderBounds.intersects(box) ? ShapeAssist.points(of: $0) : [] }
        return InkSelection.selected(points, outline: outline).map { all[$0] }
    }

    // MARK: - Tipp

    /// Verarbeitet einen Tipp auf die Fläche.
    ///
    /// Verarbeitung: Wartet ein Symbol, setzt der Tipp es. Ein Tipp neben
    /// eine Auswahl beendet sie. Mit dem Lasso wählt ein Tipp auf einen
    /// Strich diesen aus; ein Tipp auf eine freie Stelle bietet „Einfügen“
    /// an, wenn Handschrift in der Zwischenablage liegt.
    ///
    /// - Parameter point: Ort in den Inhaltskoordinaten der PencilKit-Fläche.
    /// - Returns: `true`, wenn der Tipp der Auswahl galt.
    @discardableResult
    func tap(at point: CGPoint) -> Bool {
        guard let host else {
            return false
        }
        if isPlacing {
            place(at: point)
            return true
        }
        if covers(point) {
            return true
        }
        if hasSelection {
            clear()
            return true
        }
        guard isLassoOn else {
            return false
        }
        let all = host.inkStrokes
        let onInk = inkPoint(for: point)
        let reach = Self.tapReach / zoom
        let near = CGRect(x: onInk.x - reach, y: onInk.y - reach, width: 2 * reach, height: 2 * reach)
        let points = all.map { $0.renderBounds.intersects(near) ? ShapeAssist.points(of: $0) : [] }
        if let index = InkSelection.hit(onInk, in: points, reach: reach) {
            select([all[index]])
        } else if pastePoint == nil, InkClipboard.hasStrokes(in: pasteboard) {
            pastePoint = onInk
            refresh()
        } else {
            hidePaste()
        }
        return true
    }

    /// Prüft, ob ein Ort auf dem Rahmen oder der Leiste liegt.
    ///
    /// - Parameter point: Ort in den Inhaltskoordinaten der PencilKit-Fläche.
    /// - Returns: `true` auf einer sichtbaren Ansicht der Auswahl.
    func covers(_ point: CGPoint) -> Bool {
        (!frameView.isHidden && frameView.frame.contains(point)) || (!bar.isHidden && bar.frame.contains(point))
    }

    /// Prüft, ob eine Berührung einer Ansicht der Auswahl gehört.
    ///
    /// - Parameter view: Ansicht, die die Berührung getroffen hat.
    /// - Returns: `true` für Rahmen, Leiste und ihre Knöpfe.
    func owns(_ view: UIView?) -> Bool {
        guard let view else {
            return false
        }
        return view.isDescendant(of: frameView) || view.isDescendant(of: bar)
    }

    /// Prüft, ob an einer Ansicht eine Auswahllinie beginnen darf.
    ///
    /// - Parameter view: Ansicht, die die Berührung trifft.
    /// - Returns: `false` auf Rahmen und Leiste der Auswahl und auf Ansichten, die die Fläche für sich beansprucht.
    func accepts(_ view: UIView?) -> Bool {
        !owns(view) && !(isForeign?(view) ?? false)
    }

    /// Nimmt das Angebot „Einfügen“ zurück.
    private func hidePaste() {
        guard pastePoint != nil else {
            return
        }
        pastePoint = nil
        refresh()
    }

    // MARK: - Ziehen

    /// Verarbeitet das Ziehen am Rahmen.
    ///
    /// Verarbeitung: Beim Beginn verschwinden die ausgewählten Striche von
    /// der Fläche, und der Rahmen zeigt ihr Bild. Am Ende kommen sie an
    /// neuer Stelle und in neuer Größe zurück – ein Schritt für
    /// „Rückgängig“. Ohne Weg oder nach einem Abbruch bleibt alles, wie es war.
    ///
    /// - Parameters:
    ///   - mode: Verschieben oder Größe ändern.
    ///   - translation: zurückgelegter Weg in den Inhaltskoordinaten der PencilKit-Fläche.
    ///   - state: Abschnitt der Geste.
    func drag(_ mode: InkSelectionFrameView.DragMode, translation: CGPoint, state: UIGestureRecognizer.State) {
        guard let host, let current = frame else {
            return
        }
        if dragStart == nil {
            guard state == .began || state == .changed, let found = indices(in: host.inkStrokes) else {
                return
            }
            dragStart = current
            let screenScale = host.inkCanvas.window?.screen.scale ?? host.inkCanvas.traitCollection.displayScale
            frameView.preview.image = InkStrokes.image(of: selected, in: current, scale: max(screenScale, 1) * zoom)
            frameView.preview.isHidden = false
            let lifted = Set(found)
            let all = host.inkStrokes
            host.previewInk(all.indices.filter { !lifted.contains($0) }.map { all[$0] })
        }
        guard let start = dragStart else {
            return
        }
        let moved = CGSize(width: translation.x / zoom, height: translation.y / zoom)
        let origin = SelectionFrame(rect: start)
        let target: SelectionFrame
        switch mode {
        case .move:
            target = origin.moved(by: moved, within: host.inkLimits)
        case .resize(let corner):
            let grip = origin.point(corner)
            target = origin.resized(dragging: corner, to: CGPoint(x: grip.x + moved.width, y: grip.y + moved.height), within: host.inkLimits)
        }
        frame = target.rect
        switch state {
        case .ended:
            dragStart = nil
            frameView.preview.isHidden = true
            frame = start
            apply(origin.transform(to: target))
        case .cancelled, .failed:
            dragStart = nil
            frameView.preview.isHidden = true
            frame = start
            host.previewInk(nil)
            refresh()
        default:
            layout()
        }
    }

    /// Wendet eine Abbildung auf die ausgewählten Striche an – ein Schritt für „Rückgängig“.
    ///
    /// - Parameter transform: Abbildung in den Koordinaten der Striche; die Einheitsabbildung ändert nichts.
    func apply(_ transform: CGAffineTransform) {
        guard let host else {
            return
        }
        var all = host.inkStrokes
        guard !transform.isIdentity, let found = indices(in: all) else {
            host.previewInk(nil)
            refresh()
            return
        }
        let changed = InkStrokes.transformed(found.map { all[$0] }, by: transform)
        for (position, index) in found.enumerated() {
            all[index] = changed[position]
        }
        selected = changed
        frame = InkStrokes.bounds(of: changed)
        host.commitInk(all)
        refresh()
    }

    /// Bedienungshilfen: vergrößert oder verkleinert die Auswahl um ihre Mitte.
    ///
    /// - Parameter direction: `1` vergrößert, `-1` verkleinert.
    func adjust(_ direction: Int) {
        guard let host, let current = frame, !isDragging else {
            return
        }
        let origin = SelectionFrame(rect: current)
        let target = origin.scaled(by: direction > 0 ? Self.adjustFactor : 1 / Self.adjustFactor, within: host.inkLimits)
        apply(origin.transform(to: target))
    }

    // MARK: - Handlungen

    /// Führt eine Handlung der Leiste aus.
    ///
    /// - Parameter action: Handlung.
    func perform(_ action: InkSelectionBar.Action) {
        guard let host, !isDragging else {
            return
        }
        switch action {
        case .copy:
            if hasSelection {
                InkClipboard.write(selected, to: pasteboard)
            }
        case .cut:
            if hasSelection {
                InkClipboard.write(selected, to: pasteboard)
                remove()
            }
        case .delete:
            remove()
        case .duplicate:
            guard hasSelection, let current = frame, indices(in: host.inkStrokes) != nil else {
                return
            }
            let origin = SelectionFrame(rect: current)
            let offset = CGSize(width: Self.duplicateOffset, height: Self.duplicateOffset)
            let target = origin.moved(by: offset, within: host.inkLimits)
            add(InkStrokes.transformed(InkStrokes.copies(of: selected), by: origin.transform(to: target)))
        case .paste:
            let canvas = host.inkCanvas
            let middle = CGPoint(x: canvas.contentOffset.x + canvas.bounds.width / 2, y: canvas.contentOffset.y + canvas.bounds.height / 2)
            paste(at: pastePoint ?? inkPoint(for: middle))
        }
    }

    /// Entfernt die ausgewählten Striche – ein Schritt für „Rückgängig“.
    private func remove() {
        guard let host, hasSelection, let found = indices(in: host.inkStrokes), !found.isEmpty else {
            return
        }
        let gone = Set(found)
        let all = host.inkStrokes
        selected = []
        frame = nil
        host.commitInk(all.indices.filter { !gone.contains($0) }.map { all[$0] })
        refresh()
    }

    /// Fügt Striche hinzu und wählt sie aus – ein Schritt für „Rückgängig“.
    ///
    /// - Parameter strokes: neue Striche in den Koordinaten der PencilKit-Fläche.
    private func add(_ strokes: [PKStroke]) {
        guard let host, !strokes.isEmpty else {
            return
        }
        pastePoint = nil
        selected = strokes
        frame = InkStrokes.bounds(of: strokes)
        host.commitInk(host.inkStrokes + strokes)
        refresh()
    }

    /// Fügt die Handschrift der Zwischenablage ein und wählt sie aus.
    ///
    /// Verarbeitung: Die Striche kommen mit ihrer Mitte an die gegebene
    /// Stelle; was größer ist als das Blatt, wird eingepasst. Sie bekommen
    /// eine neue Entstehungszeit.
    ///
    /// - Parameter point: Mitte in den Koordinaten der Striche.
    func paste(at point: CGPoint) {
        guard let host else {
            return
        }
        let strokes = InkStrokes.copies(of: InkClipboard.strokes(from: pasteboard))
        guard let box = InkStrokes.bounds(of: strokes), box.width > 0, box.height > 0 else {
            hidePaste()
            return
        }
        let limits = host.inkLimits
        let fit = min(1, limits.width / box.width, limits.height / box.height)
        let size = CGSize(width: box.width * fit, height: box.height * fit)
        let wanted = CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height)
        let target = SelectionFrame(rect: wanted).moved(by: .zero, within: limits)
        add(InkStrokes.transformed(strokes, by: SelectionFrame(rect: box).transform(to: target)))
    }

    // MARK: - Symbol an der getippten Stelle

    /// Wartet mit einem Symbol auf einen Tipp.
    ///
    /// - Parameters:
    ///   - template: Vorlage aus „Zeichnen lernen“.
    ///   - pen: Stift, dessen Art, Farbe und Stärke die Striche bekommen.
    ///   - done: wird aufgerufen, wenn das Warten endet – `true` nach dem Einfügen, `false` nach dem Abbrechen.
    func beginPlacing(_ template: SketchTemplate, pen: PenPreset, done: @escaping (Bool) -> Void) {
        wait(for: .symbol(template, pen), done: done)
    }

    /// Wartet auf einen Tipp, an dessen Stelle etwas anderes als Handschrift erscheint.
    ///
    /// - Parameters:
    ///   - action: erhält die Stelle in den Inhaltskoordinaten der PencilKit-Fläche.
    ///   - done: wird aufgerufen, wenn das Warten endet – `true` nach dem Einfügen, `false` nach dem Abbrechen.
    func beginPlacing(_ action: @escaping (CGPoint) -> Void, done: @escaping (Bool) -> Void) {
        wait(for: .spot(action), done: done)
    }

    /// Beginnt das Warten; ein früheres endet damit.
    ///
    /// - Parameters:
    ///   - subject: Gegenstand.
    ///   - done: wird aufgerufen, wenn das Warten endet.
    private func wait(for subject: Placement.Subject, done: @escaping (Bool) -> Void) {
        cancelPlacing()
        endTrace()
        clear()
        placement = Placement(subject: subject, done: done)
        refresh()
    }

    /// Beendet das Warten, ohne etwas einzufügen.
    func cancelPlacing() {
        guard let waiting = placement else {
            return
        }
        placement = nil
        refresh()
        waiting.done(false)
    }

    /// Fügt das Wartende mit seiner Mitte an einer Stelle ein und wählt es aus – ein Schritt für „Rückgängig“.
    ///
    /// - Parameter spot: Mitte in den Inhaltskoordinaten der PencilKit-Fläche; am Rand rückt ein Symbol ganz auf das Blatt.
    func place(at spot: CGPoint) {
        guard let host, let waiting = placement else {
            return
        }
        placement = nil
        guard case .symbol(let template, let pen) = waiting.subject else {
            refresh()
            if case .spot(let action) = waiting.subject {
                action(spot)
            }
            waiting.done(true)
            return
        }
        let point = inkPoint(for: spot)
        let limits = host.inkLimits
        let side = min(SketchInk.symbolSide, limits.width, limits.height)
        let wanted = CGRect(x: point.x - side / 2, y: point.y - side / 2, width: side, height: side)
        let rect = SelectionFrame(rect: wanted).moved(by: .zero, within: limits).rect
        let strokes = SketchInk.strokes(of: template, in: rect, pen: pen)
        if strokes.isEmpty {
            refresh()
        } else {
            add(strokes)
        }
        waiting.done(!strokes.isEmpty)
    }
}

extension InkSelectionController: UIGestureRecognizerDelegate {
    /// Die Auswahllinie beginnt nur auf freier Fläche – nicht auf dem Rahmen einer Auswahl, dem Zeichen eines Auftrags oder dem Rahmen der Lupe.
    ///
    /// - Parameter gestureRecognizer: Geste der Auswahllinie.
    /// - Returns: `true`, wenn an ihrem Ort keine andere Ansicht die Berührung beansprucht.
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let canvas = host?.inkCanvas else {
            return false
        }
        return accepts(canvas.hitTest(gestureRecognizer.location(in: canvas), with: nil))
    }
}
