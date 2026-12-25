//
//  PDFPageView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//
//  Geändert: 25.12.2026 (v0.6.1: Zoomen und Blättern mit dem Finger, SW-71, SW-70)
//
//  Zweck: Zeigt eine Seite einer PDF-Datei zum Rollen, Zoomen und Blättern.
//  - `PDFPageView`: Rollfläche mit dem Bild der ganzen Seite, darüber –
//    vergrößert – ein scharfes Bild des sichtbaren Ausschnitts und die
//    Fundstellen der Suche. Gezeichnet wird abseits des Hauptthreads; im
//    Speicher stehen nur diese beiden Bilder.
//  - `PDFPageCanvas`: Anbindung an SwiftUI.
//
//  Blättern mit dem Finger folgt den Regeln des Blatts (`PageTurn`); wie
//  dort ruht dabei die Zurück-Geste über der Inhaltsfläche.
//
//  Abhängigkeiten: SwiftUI, UIKit, SchreibwerkKern, PDFSource,
//  PDFReaderModel, SearchHighlight (SearchMarksView), PageTurnHint,
//  ContentPopHold.
//

import SchreibwerkKern
import SwiftUI
import UIKit

/// Rollfläche mit einer PDF-Seite.
final class PDFPageView: UIView, UIScrollViewDelegate {
    /// Rand um die Seite in Punkt.
    static let margin: CGFloat = 12
    /// Größte Vergrößerung gegenüber der eingepassten Seite.
    static let maximumZoom: CGFloat = 6
    /// Vergrößerung, ab der der sichtbare Ausschnitt eigens gezeichnet wird.
    static let detailZoom: CGFloat = 1.25
    /// Pause nach dem Rollen oder Zoomen, bis der Ausschnitt gezeichnet wird.
    static let detailDelay: Duration = .milliseconds(120)

    /// Rollfläche.
    let scrollView = UIScrollView()
    /// Seite in Seitenkoordinaten.
    let sheet = UIView()
    /// Bild der ganzen Seite.
    let baseView = UIImageView()
    /// Scharfes Bild des sichtbaren Ausschnitts.
    let detailView = UIImageView()
    /// Fundstellen der Suche.
    let marksView = SearchMarksView(frame: .zero)

    /// Geöffnete Datei.
    private var source: PDFSource?
    /// Position der gezeigten Seite; `-1`, solange keine gezeigt wird.
    private(set) var pageIndex = -1
    /// Größe der Seite in Punkt.
    private var pageSize = CGSize.zero
    /// Größe der Ansicht, für die die Seite eingepasst ist.
    private var fittedSize = CGSize.zero
    /// Höhe der Leisten am oberen Rand.
    var topCover: CGFloat = 0 {
        didSet {
            if topCover != oldValue {
                updateInsets()
            }
        }
    }
    /// Höhe der Leisten am unteren Rand.
    var bottomCover: CGFloat = 0 {
        didSet {
            if bottomCover != oldValue {
                updateInsets()
            }
        }
    }
    /// Zeichnen der ganzen Seite.
    private var baseTask: Task<Void, Never>?
    /// Zeichnen des Ausschnitts.
    private var detailTask: Task<Void, Never>?
    /// Ausschnitt, mit dem nach dem Start fortgesetzt wird.
    private var restored: SheetViewport?
    /// Lage der Seite beim Beginn eines Zugs; `nil`, wenn er nicht blättern darf.
    private var pullEdges: SheetEdges?
    /// Waagerechter Versatz, bevor ein Finger die Seite bewegt.
    private var restingOffset: CGFloat = 0
    /// Zuletzt gemeldete Richtung.
    private(set) var pulled: PageTurnDirection?

    /// Meldet, was das Loslassen bewirkt (`isReleased` ist beim Loslassen `true`).
    var onPull: (PageTurnDirection?, _ isReleased: Bool) -> Void = { _, _ in }
    /// Liefert, ob VoiceOver läuft; für Tests austauschbar.
    var isVoiceOverRunning: () -> Bool = { UIAccessibility.isVoiceOverRunning }
    /// Meldet den gezeigten Ausschnitt.
    var onViewport: (SheetViewport) -> Void = { _ in }

    /// Legt die Ansicht an.
    ///
    /// - Parameter frame: Rahmen.
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        scrollView.delegate = self
        scrollView.alwaysBounceHorizontal = true
        scrollView.alwaysBounceVertical = true
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.panGestureRecognizer.addTarget(self, action: #selector(handlePull))
        addSubview(scrollView)
        sheet.backgroundColor = .white
        sheet.layer.shadowOpacity = 0.14
        sheet.layer.shadowRadius = 4
        sheet.layer.shadowOffset = CGSize(width: 0, height: 1)
        for view in [baseView, detailView, marksView] {
            sheet.addSubview(view)
        }
        scrollView.addSubview(sheet)
        sheet.isAccessibilityElement = true
        sheet.accessibilityTraits = .image
        sheet.accessibilityIdentifier = "pdf.page"
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    // MARK: - Zurück-Geste

    /// Gibt die Zurück-Geste der Navigation wieder frei, wenn die Ansicht das Fenster verlässt.
    ///
    /// - Parameter newWindow: Fenster, in das die Ansicht kommt, oder `nil` beim Entfernen.
    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            setContentPopGesture(enabled: true)
        }
    }

    /// Hält die Zurück-Geste über der Inhaltsfläche an, sobald die Ansicht in einem Fenster liegt: Ein Zug nach rechts
    /// blättert zurück und darf das Dokument nicht schließen.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            setContentPopGesture(enabled: false)
        }
    }

    // MARK: - Seite

    /// Zeigt eine Seite; dieselbe Seite bleibt, wie sie ist.
    ///
    /// - Parameters:
    ///   - index: Position ab 0.
    ///   - size: Größe in Punkt.
    ///   - source: geöffnete Datei.
    ///   - viewport: Ausschnitt, mit dem nach dem Start fortgesetzt wird, oder `nil`.
    func show(_ index: Int, size: CGSize, source: PDFSource, viewport: SheetViewport? = nil) {
        guard index != pageIndex || source !== self.source, size.width > 0, size.height > 0 else {
            return
        }
        self.source = source
        pageIndex = index
        pageSize = size
        restored = viewport?.pageID == PDFPageID.id(index) ? viewport : nil
        baseTask?.cancel()
        detailTask?.cancel()
        baseView.image = nil
        clearDetail()
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = 1
        scrollView.zoomScale = 1
        sheet.frame = CGRect(origin: .zero, size: size)
        baseView.frame = sheet.bounds
        marksView.frame = sheet.bounds
        sheet.accessibilityLabel = String(localized: "Seite \(String(index + 1))")
        sheet.accessibilityValue = nil
        fittedSize = .zero
        setNeedsLayout()
        readText()
    }

    /// Nennt den Text der Seite den Bedienungshilfen, wenn die Datei Text enthält.
    private func readText() {
        guard isVoiceOverRunning(), let source else {
            return
        }
        let index = pageIndex
        Task { [weak self] in
            let lines = await source.lines(index)
            if self?.pageIndex == index {
                self?.sheet.accessibilityValue = lines.map { $0.words.map(\.text).joined(separator: " ") }.joined(separator: "\n")
            }
        }
    }

    /// Passt die Seite nach einer Änderung der Breite neu ein; Leisten und Tastatur lassen Zoom und Ausschnitt stehen.
    override func layoutSubviews() {
        super.layoutSubviews()
        scrollView.frame = bounds
        guard pageSize.width > 0, bounds.width > 2 * Self.margin, bounds.height > 2 * Self.margin else {
            return
        }
        if bounds.width != fittedSize.width {
            fit()
        } else if bounds.height != fittedSize.height {
            fittedSize = bounds.size
            updateInsets()
        }
    }

    /// Passt die Seite in die Breite ein oder stellt den gemerkten Ausschnitt wieder her.
    private func fit() {
        fittedSize = bounds.size
        let width = (bounds.width - 2 * Self.margin) / pageSize.width
        let height = (bounds.height - topCover - bottomCover - 2 * Self.margin) / pageSize.height
        // Kleinste Stufe: die ganze Seite; sie ist nie größer als in die Breite eingepasst.
        scrollView.minimumZoomScale = min(width, max(height, 0.05))
        scrollView.maximumZoomScale = width * Self.maximumZoom
        scrollView.zoomScale = restored?.zoom(forWidth: bounds.width).map { min(max($0, scrollView.minimumZoomScale), scrollView.maximumZoomScale) } ?? width
        updateInsets()
        let lowest = CGPoint(x: -scrollView.contentInset.left, y: -scrollView.contentInset.top)
        if let restored {
            let zoom = scrollView.zoomScale
            scrollView.contentOffset = CGPoint(x: max(restored.origin.x * zoom, lowest.x), y: max(restored.origin.y * zoom, lowest.y))
            self.restored = nil
        } else {
            scrollView.contentOffset = lowest
        }
        restingOffset = scrollView.contentOffset.x
        drawBase(zoom: width)
        scheduleDetail()
    }

    /// Hält die Seite in der Mitte und unter den Leisten.
    private func updateInsets() {
        let content = sheet.frame.size
        let free = bounds.height - topCover - bottomCover
        let horizontal = max((bounds.width - content.width) / 2, Self.margin)
        let vertical = max((free - content.height) / 2, Self.margin)
        let isAtTop = scrollView.contentOffset.y <= -scrollView.contentInset.top + 1
        scrollView.contentInset = UIEdgeInsets(top: topCover + vertical, left: horizontal, bottom: bottomCover + vertical, right: horizontal)
        if isAtTop, !scrollView.isDragging, !scrollView.isZooming {
            scrollView.contentOffset.y = -scrollView.contentInset.top
        }
    }

    /// Bildpunkte je Punkt des Bildschirms.
    private var screenScale: CGFloat {
        max(traitCollection.displayScale, 1)
    }

    /// Zeichnet die ganze Seite in der Auflösung der eingepassten Seite.
    ///
    /// - Parameter zoom: Zoomstufe der eingepassten Seite.
    private func drawBase(zoom: CGFloat) {
        guard let source else {
            return
        }
        let index = pageIndex, scale = zoom * screenScale
        baseTask?.cancel()
        baseTask = Task { [weak self] in
            let image = await source.image(index, scale: scale)
            if let self, !Task.isCancelled, self.pageIndex == index, let image {
                self.baseView.image = image
            }
        }
    }

    /// Wartet, bis die ganze Seite und der Ausschnitt gezeichnet sind (für Tests).
    func waitForImages() async {
        await baseTask?.value
        await detailTask?.value
    }

    // MARK: - Ausschnitt

    /// Sichtbarer Teil der Seite in Seitenkoordinaten.
    var visibleArea: CGRect {
        let zoom = max(scrollView.zoomScale, 0.001)
        let shown = CGRect(
            x: scrollView.contentOffset.x / zoom, y: scrollView.contentOffset.y / zoom,
            width: scrollView.bounds.width / zoom, height: scrollView.bounds.height / zoom
        )
        return shown.intersection(CGRect(origin: .zero, size: pageSize))
    }

    /// Entfernt das Bild des Ausschnitts.
    private func clearDetail() {
        detailView.image = nil
        detailView.isHidden = true
    }

    /// Zeichnet den sichtbaren Ausschnitt nach kurzer Ruhe scharf – nur, wenn die Seite vergrößert ist.
    private func scheduleDetail() {
        detailTask?.cancel()
        let fitted = (bounds.width - 2 * Self.margin) / max(pageSize.width, 1)
        guard let source, scrollView.zoomScale > fitted * Self.detailZoom else {
            clearDetail()
            return
        }
        let index = pageIndex
        detailTask = Task { [weak self] in
            try? await Task.sleep(for: Self.detailDelay)
            guard !Task.isCancelled, let self else {
                return
            }
            let area = self.visibleArea
            guard !area.isEmpty, let image = await source.image(index, scale: self.scrollView.zoomScale * self.screenScale, region: area),
                  !Task.isCancelled, self.pageIndex == index else {
                return
            }
            self.detailView.frame = area
            self.detailView.image = image
            self.detailView.isHidden = false
        }
    }

    /// Meldet den gezeigten Ausschnitt.
    private func reportViewport() {
        let zoom = scrollView.zoomScale
        guard pageIndex >= 0, fittedSize.width > 0, zoom > 0 else {
            return
        }
        onViewport(SheetViewport(
            pageID: PDFPageID.id(pageIndex), origin: CGPoint(x: scrollView.contentOffset.x / zoom, y: scrollView.contentOffset.y / zoom),
            zoom: Double(zoom), viewWidth: Double(bounds.width)
        ))
    }

    /// Bringt eine Fundstelle in den sichtbaren Ausschnitt.
    ///
    /// - Parameter frame: Rahmen in Seitenkoordinaten.
    func reveal(_ frame: CGRect) {
        layoutIfNeeded()
        let zoom = scrollView.zoomScale
        let target = CGRect(x: frame.minX * zoom, y: frame.minY * zoom, width: frame.width * zoom, height: frame.height * zoom)
        let seen = CGRect(origin: scrollView.contentOffset, size: scrollView.bounds.size)
            .inset(by: UIEdgeInsets(top: topCover + 8, left: 8, bottom: bottomCover + 8, right: 8))
        guard !seen.contains(target) else {
            return
        }
        let inset = scrollView.contentInset
        let highest = CGPoint(
            x: max(scrollView.contentSize.width + inset.right - bounds.width, -inset.left),
            y: max(scrollView.contentSize.height + inset.bottom - bounds.height, -inset.top)
        )
        scrollView.contentOffset = CGPoint(
            x: min(max(target.midX - bounds.width / 2, -inset.left), highest.x),
            y: min(max(target.midY - bounds.height / 2, -inset.top), highest.y)
        )
        scheduleDetail()
    }

    // MARK: - Rollen und Zoomen

    /// Vergrößert wird die Seite.
    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        sheet
    }

    /// Beim Zoomen bleibt die Seite in der Mitte.
    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        updateInsets()
    }

    /// Beim Rollen wird der Ausschnitt gemerkt und nach kurzer Ruhe scharf gezeichnet.
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if !scrollView.isTracking, !scrollView.isDecelerating {
            restingOffset = scrollView.contentOffset.x
        }
        reportViewport()
        scheduleDetail()
    }

    /// Das Ausrollen ist beendet: Von hier zählt der nächste Zug.
    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        restingOffset = scrollView.contentOffset.x
    }

    /// Verfolgt das Rollen, um das Ziehen über den Rand zu erkennen.
    ///
    /// - Parameter recognizer: Rollgeste.
    @objc private func handlePull(_ recognizer: UIPanGestureRecognizer) {
        pull(recognizer.state, translation: recognizer.translation(in: self), touches: recognizer.numberOfTouches)
    }

    /// Verarbeitet einen Abschnitt des Rollens nach denselben Regeln wie auf dem Blatt einer Notiz.
    ///
    /// - Parameters:
    ///   - state: Abschnitt der Geste.
    ///   - translation: Weg des Fingers seit dem Beginn.
    ///   - touches: Zahl der Finger.
    func pull(_ state: UIGestureRecognizer.State, translation: CGPoint, touches: Int) {
        switch state {
        case .began:
            let inset = scrollView.contentInset
            // Der Rand der Seite gilt als erreicht, solange er im Bild liegt – wie auf dem Blatt einer Notiz (SW-70).
            pullEdges = touches == 1 ? SheetEdges(
                offset: restingOffset, lowest: -inset.left, highest: scrollView.contentSize.width + inset.right - bounds.width,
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
            restingOffset = min(max(scrollView.contentOffset.x, -scrollView.contentInset.left), restingLimit)
            onPull(direction, true)
        default:
            pullEdges = nil
            showPull(nil)
        }
    }

    /// Größter waagerechter Versatz ohne Überziehen.
    private var restingLimit: CGFloat {
        max(scrollView.contentSize.width + scrollView.contentInset.right - bounds.width, -scrollView.contentInset.left)
    }

    /// Meldet, was das Loslassen bewirkt, sobald es sich ändert.
    ///
    /// - Parameter direction: Richtung oder `nil`.
    private func showPull(_ direction: PageTurnDirection?) {
        if direction != pulled {
            pulled = direction
            onPull(direction, false)
        }
    }

    /// Blättert mit der Rollgeste der Bedienungshilfen (drei Finger).
    override func accessibilityScroll(_ direction: UIAccessibilityScrollDirection) -> Bool {
        switch direction {
        case .left, .next: onPull(.next, true)
        case .right, .previous: onPull(.previous, true)
        default: return false
        }
        return true
    }
}

/// Bindet die Rollfläche in SwiftUI ein.
struct PDFPageCanvas: UIViewRepresentable {
    /// Zustand des Dokuments.
    let model: PDFReaderModel
    /// Höhe der Leisten am oberen Rand.
    let topCover: CGFloat
    /// Höhe der Leisten am unteren Rand.
    let bottomCover: CGFloat
    /// Ausschnitt, mit dem nach dem Start fortgesetzt wird, oder `nil`.
    let startViewport: SheetViewport?
    /// Meldet den gezeigten Ausschnitt.
    let onViewport: (SheetViewport) -> Void
    /// Meldet, was das Loslassen eines Zugs bewirkt.
    let onPull: (PageTurnDirection?, Bool) -> Void

    /// Merkt, was die Ansicht schon zeigt.
    final class Coordinator {
        /// Stand der Fundstellen.
        var display = -1
        /// Stand der Wünsche, eine Fundstelle zu zeigen.
        var reveal = 0
    }

    /// Legt den Merker an.
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    /// Baut die Rollfläche auf.
    func makeUIView(context: Context) -> PDFPageView {
        let view = PDFPageView(frame: .zero)
        view.onViewport = onViewport
        return view
    }

    /// Zeigt Seite und Fundstellen.
    func updateUIView(_ view: PDFPageView, context: Context) {
        view.onPull = onPull
        view.topCover = topCover
        view.bottomCover = bottomCover
        guard let source = model.source, model.isLoaded else {
            return
        }
        view.show(model.pageIndex, size: model.pageSize, source: source, viewport: startViewport)
        let search = model.search
        if search.displayVersion != context.coordinator.display {
            context.coordinator.display = search.displayVersion
            view.marksView.show(search.marks, currentIndex: search.currentIndex)
        }
        if search.revealVersion != context.coordinator.reveal {
            context.coordinator.reveal = search.revealVersion
            if let current = search.current {
                view.reveal(current.frame.cgRect)
            }
        }
    }
}
