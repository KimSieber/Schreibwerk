//
//  PageElementsView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 13.12.2026 (v0.1.1: Element in Arbeit bleibt bei Übernahme fremder Stände stehen)
//  Geändert: 15.12.2026 (v0.2.1: Text, der gerade getippt wird, lässt sich vor dem Speichern
//  melden; beim Wechsel der Seite endet die Eingabe, ohne auf die neue Seite zu wandern;
//  v0.2.4: Die Ansicht trägt auch die Elemente einer Fläche, deren Koordinaten um die Mitte liegen)
//
//  Geändert: 23.12.2026 (v0.5.8: Formen mit Füllung, acht Griffe, SW-61)
//
//  Zweck: Textfelder, Bilder und Formen einer Seite als Ansichten in
//  Seitenkoordinaten. Im Modus „Textfelder und Bilder“ lassen sie sich
//  auswählen, verschieben, in der Größe ändern, löschen und – Textfelder –
//  bearbeiten; sonst werden sie nur gezeigt.
//
//  - `ElementItemView`: ein Element mit Rahmen und Griffen
//    (Verschieben, Größe, Löschen), solange es gewählt ist.
//  - `PageElementsView`: alle Elemente der Seite, Auswahl und Änderungen.
//
//  Bedienung: Tipp wählt ein Element, ein weiterer Tipp auf ein gewähltes
//  Textfeld beginnt die Eingabe. Bilder verschiebt man am Bild selbst,
//  Textfelder am Griff über dem Feld. Ein leeres Textfeld verschwindet
//  nach der Eingabe. Jede abgeschlossene Änderung wird gemeldet.
//
//  Abhängigkeiten: UIKit, SchreibwerkKern, PageRenderer (Textattribute),
//  InkMapping.
//

import SchreibwerkKern
import UIKit

/// Empfänger der Ereignisse der Elemente einer Seite.
protocol PageElementsViewDelegate: AnyObject {
    /// Die Elemente wurden geändert (verschoben, bearbeitet, gelöscht, hinzugefügt).
    ///
    /// - Parameter view: Ansicht der Elemente.
    func elementsViewDidChange(_ view: PageElementsView)

    /// Die Auswahl hat sich geändert.
    ///
    /// - Parameter view: Ansicht der Elemente.
    func elementsViewDidChangeSelection(_ view: PageElementsView)
}

/// Zeichnet eine Form (Rechteck oder Ellipse) in ihrem Rahmen.
final class ShapeContentView: UIView {
    /// Fläche der Form.
    private let fill = CAShapeLayer()
    /// Linie der Form.
    private let line = CAShapeLayer()
    /// Aussehen.
    var style: ShapeLook {
        didSet { update() }
    }

    /// Legt die Ansicht an.
    ///
    /// - Parameter style: Aussehen.
    init(style: ShapeLook) {
        self.style = style
        super.init(frame: .zero)
        line.fillColor = nil
        layer.addSublayer(fill)
        layer.addSublayer(line)
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        accessibilityTraits = .image
        accessibilityIdentifier = "element.shape"
        update()
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Der Umriss folgt dem Rahmen.
    override func layoutSubviews() {
        super.layoutSubviews()
        update()
    }

    /// Übernimmt Umriss, Farben und Linienstärke, ohne überzublenden.
    private func update() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let path = style.path(in: bounds)
        fill.path = path
        fill.fillColor = style.fillHex.map { InkMapping.color(hex: $0).withAlphaComponent(style.fillOpacity).cgColor }
        line.path = path
        line.strokeColor = style.lineHex.map { InkMapping.color(hex: $0).cgColor }
        line.lineWidth = style.lineWidth
        CATransaction.commit()
        accessibilityLabel = style.outline.displayName
    }
}

/// Ein Element der Seite mit Rahmen und Griffen.
final class ElementItemView: UIView {
    /// Kantenlänge der Griffe in Seitenpunkten.
    static let handleSize: CGFloat = 26
    /// Höhe des Verschiebegriffs über Textfeldern.
    static let gripHeight: CGFloat = 20

    /// Kennung des Elements.
    let elementID: UUID
    /// Textansicht eines Textfelds.
    let textView: UITextView?
    /// Bildansicht eines Bilds.
    let imageView: UIImageView?
    /// Ansicht einer Form.
    let shapeView: ShapeContentView?
    /// Griffe einer Form an Ecken und Seitenmitten.
    private(set) var shapeHandles: [ShapeHandle: UIView] = [:]
    /// Kantenlänge der Griffe einer Form in Seitenpunkten.
    static let shapeHandleSize: CGFloat = 18
    /// Kürzeste Seite, an deren Mitte ein Griff Platz hat.
    static let middleHandleSide: CGFloat = 56
    /// Griff zum Verschieben (Textfelder).
    let moveGrip = UIImageView(image: UIImage(systemName: "line.3.horizontal"))
    /// Griff zum Ändern der Größe.
    let resizeHandle = UIView()
    /// Knopf zum Löschen.
    let deleteButton = UIButton(type: .system)
    /// Wird beim Tippen auf den Löschknopf aufgerufen.
    var onDelete: (() -> Void)?

    /// `true`, solange das Element gewählt ist (Rahmen und Griffe sichtbar).
    var isSelected = false {
        didSet { updateChrome() }
    }

    /// Legt die Ansicht eines Elements an.
    ///
    /// - Parameters:
    ///   - element: Element.
    ///   - image: Bild eines Bildelements oder `nil`.
    init(element: PageElement, image: UIImage?) {
        elementID = element.id
        if element.kind == .text {
            let view = UITextView()
            view.backgroundColor = .clear
            view.isScrollEnabled = false
            view.textContainerInset = UIEdgeInsets(
                top: PageRenderer.textInset, left: PageRenderer.textInset,
                bottom: PageRenderer.textInset, right: PageRenderer.textInset
            )
            view.textContainer.lineFragmentPadding = 0
            view.isEditable = false
            view.isSelectable = false
            view.isUserInteractionEnabled = false
            view.overrideUserInterfaceStyle = .light
            view.accessibilityIdentifier = "element.text"
            textView = view
            imageView = nil
            shapeView = nil
        } else if let style = element.shape {
            shapeView = ShapeContentView(style: style)
            textView = nil
            imageView = nil
        } else {
            let view = UIImageView(image: image)
            view.contentMode = .scaleToFill
            view.accessibilityIdentifier = "element.image"
            view.isAccessibilityElement = true
            imageView = view
            textView = nil
            shapeView = nil
        }
        super.init(frame: element.frame.cgRect)
        if let content = textView ?? imageView ?? shapeView {
            content.frame = bounds
            content.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            addSubview(content)
        }
        moveGrip.tintColor = .white
        moveGrip.backgroundColor = tintColor
        moveGrip.contentMode = .center
        moveGrip.layer.cornerRadius = Self.gripHeight / 2
        moveGrip.isUserInteractionEnabled = true
        moveGrip.accessibilityIdentifier = "element.move"
        moveGrip.isAccessibilityElement = true
        resizeHandle.backgroundColor = .white
        resizeHandle.layer.borderColor = tintColor.cgColor
        resizeHandle.layer.borderWidth = 2
        resizeHandle.layer.cornerRadius = Self.handleSize / 2
        resizeHandle.accessibilityIdentifier = "element.resize"
        resizeHandle.isAccessibilityElement = true
        deleteButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        deleteButton.tintColor = .systemRed
        deleteButton.backgroundColor = .white
        deleteButton.layer.cornerRadius = Self.handleSize / 2
        deleteButton.accessibilityIdentifier = "element.delete"
        deleteButton.addAction(UIAction { [weak self] _ in self?.onDelete?() }, for: .touchUpInside)
        for chrome in [moveGrip, resizeHandle, deleteButton] {
            addSubview(chrome)
        }
        if shapeView != nil {
            for handle in ShapeHandle.allCases {
                let view = UIView()
                view.backgroundColor = .white
                view.layer.borderColor = tintColor.cgColor
                view.layer.borderWidth = 2
                view.layer.cornerRadius = handle.isMiddle ? 4 : Self.shapeHandleSize / 2
                view.isAccessibilityElement = true
                view.accessibilityLabel = String(localized: "Größe ändern")
                view.accessibilityIdentifier = "element.handle.\(handle)"
                shapeHandles[handle] = view
                addSubview(view)
            }
        }
        layer.borderColor = tintColor.cgColor
        apply(element)
        updateChrome()
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Übernimmt Lage, Text, Schrift und Farbe eines Elements.
    ///
    /// - Parameter element: Element.
    func apply(_ element: PageElement) {
        frame = element.frame.cgRect
        if let style = element.shape {
            shapeView?.style = style
        }
        guard let textView else {
            return
        }
        let attributes = PageRenderer.textAttributes(for: element)
        textView.font = attributes[.font] as? UIFont
        textView.textColor = attributes[.foregroundColor] as? UIColor
        if textView.text != element.text {
            textView.text = element.text
        }
    }

    /// Blendet Rahmen und Griffe passend zur Auswahl ein oder aus.
    private func updateChrome() {
        layer.borderWidth = isSelected ? 1.5 : 0
        moveGrip.isHidden = !isSelected || textView == nil
        // Eine Form hat acht Griffe; gelöscht wird sie über ihre Leiste.
        resizeHandle.isHidden = !isSelected || shapeView != nil
        deleteButton.isHidden = !isSelected || shapeView != nil
        setNeedsLayout()
    }

    /// Setzt die Griffe an Ober- und Unterkante.
    override func layoutSubviews() {
        super.layoutSubviews()
        let size = Self.handleSize
        moveGrip.frame = CGRect(x: bounds.midX - 22, y: -Self.gripHeight - 4, width: 44, height: Self.gripHeight)
        resizeHandle.frame = CGRect(x: bounds.maxX - size / 2, y: bounds.maxY - size / 2, width: size, height: size)
        deleteButton.frame = CGRect(x: bounds.maxX - size / 2, y: -size / 2, width: size, height: size)
        let side = Self.shapeHandleSize
        for (handle, view) in shapeHandles {
            view.frame = CGRect(
                x: handle.anchor.x * bounds.width - side / 2, y: handle.anchor.y * bounds.height - side / 2, width: side, height: side
            )
            let hasRoom = handle.anchor.x == 0.5 ? bounds.width >= Self.middleHandleSide : bounds.height >= Self.middleHandleSide
            view.isHidden = !isSelected || (handle.isMiddle && !hasRoom)
        }
    }

    /// Griffe liegen teils außerhalb des Elements und müssen trotzdem treffbar sein.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        if bounds.contains(point) {
            return true
        }
        guard isSelected else {
            return false
        }
        return ([moveGrip, resizeHandle, deleteButton] + shapeHandles.values).contains { !$0.isHidden && $0.frame.insetBy(dx: -8, dy: -8).contains(point) }
    }

    /// Ein Griff ist auch knapp daneben zu fassen.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let near = shapeHandles.values.filter { !$0.isHidden && $0.frame.insetBy(dx: -10, dy: -10).contains(point) }
        let nearest = near.min { first, second in
            hypot(first.center.x - point.x, first.center.y - point.y) < hypot(second.center.x - point.x, second.center.y - point.y)
        }
        return isUserInteractionEnabled && isSelected ? nearest ?? super.hitTest(point, with: event) : super.hitTest(point, with: event)
    }
}

/// Alle Textfelder, Bilder und Formen einer Seite.
final class PageElementsView: UIView, UITextViewDelegate {
    /// Kleinste Kantenlänge eines Elements in Seitenpunkten.
    static let minimumSide: CGFloat = 30
    /// Größe eines neuen Textfelds.
    static let newTextSize = CGSize(width: 240, height: 44)
    /// Längste Kante eines neu eingefügten Bilds.
    static let newImageSide: CGFloat = 280

    /// Empfänger der Ereignisse.
    weak var delegate: PageElementsViewDelegate?
    /// Elemente in Zeichenreihenfolge.
    private(set) var elements: [PageElement] = []
    /// Kennung des gewählten Elements.
    private(set) var selectedID: UUID?
    /// Ansichten der Elemente nach Kennung.
    private var items: [UUID: ElementItemView] = [:]
    /// Bilder der Bildelemente nach Dateiname.
    private var images: [String: UIImage] = [:]
    /// Rahmen des Elements zu Beginn einer Verschiebung oder Größenänderung.
    private var gestureStart = CGRect.zero
    /// Element, das gerade verschoben oder in der Größe geändert wird.
    private(set) var draggedID: UUID?
    /// `true`, während die Ansicht für eine andere Seite geleert wird; das Ende der Eingabe meldet dann nichts.
    private var isLeavingPage = false

    /// `true`, wenn Elemente ausgewählt und bearbeitet werden dürfen.
    var isEditingEnabled = false {
        didSet {
            guard isEditingEnabled != oldValue else {
                return
            }
            isUserInteractionEnabled = isEditingEnabled
            if !isEditingEnabled {
                endEditing(true)
                select(nil)
            }
        }
    }

    /// Legt die Ansicht an.
    ///
    /// - Parameter frame: Rahmen in Seitenkoordinaten.
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap(_:))))
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Das gewählte Element.
    var selectedElement: PageElement? {
        elements.first { $0.id == selectedID }
    }

    /// Ansicht eines Elements.
    ///
    /// - Parameter id: Kennung des Elements.
    /// - Returns: Ansicht oder `nil`, wenn das Element nicht gezeigt wird.
    func itemView(for id: UUID) -> ElementItemView? {
        items[id]
    }

    /// Rahmen von Textstellen eines Textfelds in Seitenkoordinaten.
    ///
    /// Verarbeitung: Je Stelle wird der Rahmen aus dem gesetzten Text des
    /// Felds bestimmt (über mehrere Zeilen: der umschließende Rahmen).
    /// Lässt er sich nicht bestimmen, steht der Rahmen des ganzen Felds.
    ///
    /// - Parameters:
    ///   - id: Kennung des Textfelds.
    ///   - ranges: Stellen im Text des Felds.
    /// - Returns: ein Rahmen je Stelle; leer, wenn es das Textfeld nicht gibt.
    func textRects(for id: UUID, ranges: [NSRange]) -> [CGRect] {
        guard let item = items[id], let textView = item.textView else {
            return []
        }
        layoutIfNeeded()
        textView.layoutIfNeeded()
        return ranges.map { range in
            guard let start = textView.position(from: textView.beginningOfDocument, offset: range.location),
                  let end = textView.position(from: start, offset: range.length),
                  let textRange = textView.textRange(from: start, to: end) else {
                return item.frame
            }
            let rects = textView.selectionRects(for: textRange).map(\.rect).filter { $0.width > 0 && $0.height > 0 }
            guard let first = rects.first else {
                return item.frame
            }
            return textView.convert(rects.dropFirst().reduce(first) { $0.union($1) }, to: self)
        }
    }

    /// Ansichten, die den Bedienungshilfen genannt werden: Inhalt jedes Elements in
    /// Zeichenreihenfolge, beim gewählten Element zusätzlich seine Griffe.
    var accessibleViews: [UIView] {
        elements.compactMap { items[$0.id] }.flatMap { item -> [UIView] in
            let content: [UIView] = [item.textView ?? item.imageView ?? item.shapeView].compactMap { $0 }
            let grips = ShapeHandle.allCases.compactMap { item.shapeHandles[$0] }
            let chrome: [UIView] = ([item.moveGrip, item.resizeHandle, item.deleteButton] + grips).filter { !$0.isHidden }
            return content + chrome
        }
    }

    // MARK: - Anzeigen

    /// Zeigt die Elemente einer Seite.
    ///
    /// - Parameters:
    ///   - elements: Elemente in Zeichenreihenfolge.
    ///   - images: Bilder der Bildelemente nach Dateiname.
    func show(_ shown: [PageElement], images: [String: UIImage]) {
        self.images.merge(images) { _, new in new }
        let elements = keepingActiveElement(in: shown)
        guard elements != self.elements || items.count != elements.count else {
            return
        }
        self.elements = elements
        let wanted = Set(elements.map(\.id))
        for (id, item) in items where !wanted.contains(id) {
            item.removeFromSuperview()
            items[id] = nil
        }
        for element in elements {
            if let item = items[element.id] {
                item.apply(element)
            } else {
                addItem(for: element)
            }
        }
        restack()
        if let selectedID, !wanted.contains(selectedID) {
            select(nil)
        }
    }

    /// Kennung des Elements, an dem gerade gearbeitet wird (Eingabe oder Ziehen).
    var activeID: UUID? {
        draggedID ?? items.first { $0.value.textView?.isFirstResponder == true }?.key
    }

    /// Setzt in eine von außen kommende Liste das Element ein, an dem gerade gearbeitet wird.
    ///
    /// Grund: Der Stand in dieser Ansicht ist für dieses Element der
    /// jüngste (getippter Text, laufendes Verschieben); ein von einem
    /// anderen Gerät übernommener Stand darf ihn nicht überschreiben.
    ///
    /// - Parameter shown: Elemente, die gezeigt werden sollen.
    /// - Returns: dieselben Elemente, das Element in Arbeit im eigenen Stand.
    func keepingActiveElement(in shown: [PageElement]) -> [PageElement] {
        guard let activeID, let mine = elements.first(where: { $0.id == activeID }) else {
            return shown
        }
        var result = shown
        if let index = result.firstIndex(where: { $0.id == activeID }) {
            result[index] = mine
        } else {
            result.append(mine)
        }
        return result
    }

    /// Legt die Ansicht eines Elements samt Gesten an.
    ///
    /// - Parameter element: Element.
    /// - Returns: neue Ansicht.
    @discardableResult
    private func addItem(for element: PageElement) -> ElementItemView {
        let item = ElementItemView(element: element, image: element.attachment.flatMap { images[$0] })
        item.textView?.delegate = self
        item.onDelete = { [weak self] in
            self?.delete(element.id)
        }
        let move = UIPanGestureRecognizer(target: self, action: #selector(handleMove(_:)))
        (item.textView == nil ? item : item.moveGrip).addGestureRecognizer(move)
        item.resizeHandle.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(handleResize(_:))))
        for view in item.shapeHandles.values {
            view.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(handleShape(_:))))
        }
        items[element.id] = item
        addSubview(item)
        return item
    }

    /// Legt die Ansichten in Zeichenreihenfolge übereinander; das gewählte Element liegt oben, damit seine Griffe frei sind.
    private func restack() {
        for element in elements {
            if let item = items[element.id] {
                bringSubviewToFront(item)
            }
        }
        if let selectedID, let item = items[selectedID] {
            bringSubviewToFront(item)
        }
    }

    // MARK: - Auswahl

    /// Wählt ein Element oder hebt die Auswahl auf.
    ///
    /// - Parameter id: Kennung des Elements oder `nil`.
    func select(_ id: UUID?) {
        guard id != selectedID else {
            return
        }
        let previous = selectedID
        if let previous, let item = items[previous] {
            item.isSelected = false
            item.textView?.resignFirstResponder()
        }
        selectedID = id
        if let id, let item = items[id] {
            item.isSelected = true
        }
        restack()
        delegate?.elementsViewDidChangeSelection(self)
        if let previous, let element = elements.first(where: { $0.id == previous }), element.kind == .text,
           (element.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            delete(previous)
        }
    }

    /// Tipp: wählt das getroffene Element; ein Tipp auf ein gewähltes Textfeld beginnt die Eingabe.
    ///
    /// - Parameter recognizer: Tippgeste.
    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        tap(at: recognizer.location(in: self))
    }

    /// Reaktion auf einen Tipp an einem Ort der Seite.
    ///
    /// - Parameter point: Ort in Seitenkoordinaten.
    func tap(at point: CGPoint) {
        guard let hit = elements.last(where: { $0.frame.cgRect.contains(point) }) else {
            endEditing(true)
            select(nil)
            return
        }
        if hit.id == selectedID {
            beginEditing(hit.id)
        } else {
            select(hit.id)
        }
    }

    /// Beginnt die Eingabe in einem Textfeld.
    ///
    /// - Parameter id: Kennung des Textfelds.
    func beginEditing(_ id: UUID) {
        guard let textView = items[id]?.textView else {
            return
        }
        textView.isEditable = true
        textView.isSelectable = true
        textView.isUserInteractionEnabled = true
        textView.becomeFirstResponder()
    }

    // MARK: - Ändern

    /// Meldet die geänderten Elemente.
    private func commit() {
        delegate?.elementsViewDidChange(self)
    }

    /// Meldet den Text, der gerade getippt wird, ohne die Eingabe zu beenden.
    ///
    /// Grund: Der getippte Text steht bis zum Ende der Eingabe nur in dieser
    /// Ansicht. Vor jedem Speichern – Wechsel der App in den Hintergrund,
    /// Blättern, Schließen der Notiz – muss ihn das Modell kennen, sonst
    /// ginge er verloren.
    ///
    /// - Returns: `true`, wenn ein Text gemeldet wurde; `false` ohne laufende Eingabe oder bei leerem Textfeld.
    @discardableResult
    func commitTyping() -> Bool {
        guard let selectedID, let textView = items[selectedID]?.textView, textView.isEditable,
              !textView.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        commit()
        return true
    }

    /// Verwirft Eingabe, Auswahl und Elemente, ohne etwas zu melden: Die Fläche zeigt gleich eine andere Seite.
    ///
    /// Was getippt wurde, hat das Modell vor dem Wechsel schon übernommen
    /// (`commitTyping`). Ohne diesen Schritt bliebe das Textfeld in Arbeit
    /// stehen und käme mit dem Ende der Eingabe auf die neue Seite.
    func leavePage() {
        isLeavingPage = true
        endEditing(true)
        isLeavingPage = false
        draggedID = nil
        for item in items.values {
            item.removeFromSuperview()
        }
        items = [:]
        elements = []
        if selectedID != nil {
            selectedID = nil
            delegate?.elementsViewDidChangeSelection(self)
        }
    }

    /// Fügt ein Element hinzu und wählt es.
    ///
    /// - Parameters:
    ///   - element: neues Element.
    ///   - image: Bild eines Bildelements oder `nil`.
    ///   - editing: `true` beginnt sofort die Eingabe (Textfelder).
    func add(_ element: PageElement, image: UIImage?, editing: Bool) {
        if let image, let name = element.attachment {
            images[name] = image
        }
        elements = PageElement.layered(elements + [element])
        addItem(for: element)
        select(element.id)
        commit()
        if editing {
            beginEditing(element.id)
        }
    }

    /// Zeitpunkt des Einfügens für eine neue Form: jünger als alle vorhandenen, damit sie oben liegt.
    ///
    /// - Parameter now: jetziger Zeitpunkt.
    /// - Returns: Zeitpunkt.
    func nextShapeDate(now: Date = Date()) -> Date {
        let latest = elements.compactMap { $0.shape?.createdAt }.max()
        return max(now, latest.map { $0.addingTimeInterval(1) } ?? .distantPast)
    }

    /// Fügt eine Form mit ihrer Mitte an einer Stelle ein und wählt sie.
    ///
    /// - Parameters:
    ///   - style: Aussehen.
    ///   - point: Mitte in den Koordinaten der Ansicht; am Rand rückt die Form ganz auf die Fläche.
    func addShape(_ style: ShapeLook, at point: CGPoint) {
        let size = PageElement.newShapeSize
        let frame = limited(CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height))
        add(.shape(frame: frame, style: style.inserted(at: nextShapeDate())), image: nil, editing: false)
    }

    /// Dupliziert die gewählte Form; die Kopie liegt etwas versetzt darüber und ist gewählt.
    func duplicateSelectedShape() {
        guard let source = selectedElement, let style = source.shape else {
            return
        }
        let frame = limited(source.frame.cgRect.offsetBy(dx: 20, dy: 20))
        add(.shape(frame: frame, style: style.inserted(at: nextShapeDate())), image: nil, editing: false)
    }

    /// Setzt die Elemente nach einem Schritt der Rückgängig-Folge und meldet sie.
    ///
    /// - Parameter changed: Elemente in Zeichenreihenfolge.
    func replace(_ changed: [PageElement]) {
        endEditing(true)
        show(changed, images: images)
        commit()
    }

    /// Löscht ein Element.
    ///
    /// - Parameter id: Kennung des Elements.
    func delete(_ id: UUID) {
        guard elements.contains(where: { $0.id == id }) else {
            return
        }
        if selectedID == id {
            select(nil)
        }
        elements.removeAll { $0.id == id }
        items[id]?.removeFromSuperview()
        items[id] = nil
        commit()
    }

    /// Ändert das gewählte Element.
    ///
    /// - Parameter change: Änderung am Element.
    func updateSelected(_ change: (inout PageElement) -> Void) {
        guard let index = elements.firstIndex(where: { $0.id == selectedID }) else {
            return
        }
        change(&elements[index])
        items[elements[index].id]?.apply(elements[index])
        fitHeight(of: elements[index].id)
        commit()
        delegate?.elementsViewDidChangeSelection(self)
    }

    /// Begrenzt einen Rahmen auf die Fläche dieser Ansicht – die Seite oder, mit dem Ursprung in der Mitte, die Fläche eines Whiteboards.
    ///
    /// - Parameter rect: gewünschter Rahmen in den Koordinaten der Ansicht.
    /// - Returns: Rahmen mit zulässiger Größe, ganz innerhalb der Fläche.
    func limited(_ rect: CGRect) -> PageFrame {
        let origin = bounds.origin
        let moved = PageFrame(rect.offsetBy(dx: -origin.x, dy: -origin.y))
            .clamped(to: PageSize(bounds.size), minimum: Double(Self.minimumSide))
        return PageFrame(x: moved.x + Double(origin.x), y: moved.y + Double(origin.y), width: moved.width, height: moved.height)
    }

    /// Setzt den Rahmen eines Elements, begrenzt auf die Seite.
    ///
    /// - Parameters:
    ///   - rect: gewünschter Rahmen.
    ///   - id: Kennung des Elements.
    func setFrame(_ rect: CGRect, of id: UUID) {
        guard let index = elements.firstIndex(where: { $0.id == id }) else {
            return
        }
        let clamped = limited(rect)
        elements[index].frame = clamped
        items[id]?.frame = clamped.cgRect
    }

    /// Verschiebt das Element, an dem gezogen wird.
    ///
    /// - Parameter recognizer: Ziehgeste am Element bzw. an seinem Griff.
    @objc private func handleMove(_ recognizer: UIPanGestureRecognizer) {
        guard let item = recognizer.view as? ElementItemView ?? recognizer.view?.superview as? ElementItemView else {
            return
        }
        drag(item.elementID, translation: recognizer.translation(in: self), state: recognizer.state, resizing: false)
    }

    /// Ändert die Größe des Elements, an dessen Griff gezogen wird.
    ///
    /// - Parameter recognizer: Ziehgeste am Größengriff.
    @objc private func handleResize(_ recognizer: UIPanGestureRecognizer) {
        guard let item = recognizer.view?.superview as? ElementItemView else {
            return
        }
        drag(item.elementID, translation: recognizer.translation(in: self), state: recognizer.state, resizing: true)
    }

    /// Ändert die Größe der Form, an deren Griff gezogen wird.
    ///
    /// - Parameter recognizer: Ziehgeste an einem der acht Griffe.
    @objc private func handleShape(_ recognizer: UIPanGestureRecognizer) {
        guard let view = recognizer.view, let item = view.superview as? ElementItemView,
              let handle = item.shapeHandles.first(where: { $0.value === view })?.key else {
            return
        }
        dragHandle(handle, of: item.elementID, translation: recognizer.translation(in: self), state: recognizer.state)
    }

    /// Ändert die Größe einer Form im Verlauf einer Ziehgeste; die gegenüberliegende Seite bleibt stehen.
    ///
    /// - Parameters:
    ///   - handle: Griff.
    ///   - id: Kennung der Form.
    ///   - translation: Weg seit Beginn der Geste in Seitenpunkten.
    ///   - state: Abschnitt der Geste.
    func dragHandle(_ handle: ShapeHandle, of id: UUID, translation: CGPoint, state: UIGestureRecognizer.State) {
        guard id == selectedID, let element = elements.first(where: { $0.id == id }) else {
            return
        }
        if state == .began {
            gestureStart = element.frame.cgRect
            draggedID = id
        }
        setFrame(handle.frame(from: gestureStart, translation: translation, minimum: Self.minimumSide, limits: bounds), of: id)
        if state == .ended || state == .cancelled {
            draggedID = nil
            commit()
        }
    }

    /// Verschiebt ein Element oder ändert seine Größe im Verlauf einer Ziehgeste.
    ///
    /// Verarbeitung: Nur gewählte Elemente reagieren. Bilder behalten beim
    /// Ändern der Größe ihr Seitenverhältnis. Am Ende der Geste wird die
    /// Änderung gemeldet.
    ///
    /// - Parameters:
    ///   - id: Kennung des Elements.
    ///   - translation: Weg seit Beginn der Geste in Seitenpunkten.
    ///   - state: Abschnitt der Geste.
    ///   - resizing: `true` = Größe ändern, `false` = verschieben.
    func drag(_ id: UUID, translation: CGPoint, state: UIGestureRecognizer.State, resizing: Bool) {
        guard id == selectedID, let element = elements.first(where: { $0.id == id }) else {
            return
        }
        if state == .began {
            gestureStart = element.frame.cgRect
            draggedID = id
        }
        var rect = gestureStart
        if resizing {
            rect.size.width = max(gestureStart.width + translation.x, Self.minimumSide)
            if element.kind == .image, gestureStart.width > 0 {
                rect.size.height = rect.size.width * gestureStart.height / gestureStart.width
            } else {
                rect.size.height = max(gestureStart.height + translation.y, Self.minimumSide)
            }
        } else {
            rect.origin.x += translation.x
            rect.origin.y += translation.y
        }
        setFrame(rect, of: id)
        if state == .ended || state == .cancelled {
            draggedID = nil
            commit()
        }
    }

    /// Lässt ein Textfeld so hoch werden, dass sein Text hineinpasst.
    ///
    /// - Parameter id: Kennung des Textfelds.
    private func fitHeight(of id: UUID) {
        guard let item = items[id], let textView = item.textView else {
            return
        }
        let needed = textView.sizeThatFits(CGSize(width: item.bounds.width, height: .greatestFiniteMagnitude)).height
        if needed > item.frame.height {
            var rect = item.frame
            rect.size.height = needed
            setFrame(rect, of: id)
        }
    }

    // MARK: - Texteingabe

    /// Übernimmt den getippten Text laufend und lässt das Feld mitwachsen.
    func textViewDidChange(_ textView: UITextView) {
        guard let item = textView.superview as? ElementItemView,
              let index = elements.firstIndex(where: { $0.id == item.elementID }) else {
            return
        }
        elements[index].text = textView.text
        fitHeight(of: item.elementID)
    }

    /// Schließt die Eingabe ab und meldet den geänderten Text. Ein leer gebliebenes
    /// Textfeld bleibt gewählt stehen und verschwindet erst, wenn die Auswahl wechselt.
    func textViewDidEndEditing(_ textView: UITextView) {
        textView.isEditable = false
        textView.isSelectable = false
        textView.isUserInteractionEnabled = false
        // Nur Textfelder dieser Seite melden: nicht beim Verlassen der Seite und nicht danach.
        guard let item = textView.superview as? ElementItemView, items[item.elementID] === item, !isLeavingPage else {
            return
        }
        if !textView.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            commit()
        }
    }

    /// `true`, wenn im Element gerade getippt wird.
    ///
    /// - Parameter id: Kennung des Elements.
    /// - Returns: `true`, wenn sein Textfeld die Tastatur hat.
    func isEditing(_ id: UUID) -> Bool {
        items[id]?.textView?.isFirstResponder ?? false
    }

    /// Setzt die Auflösung aller Elemente passend zur Zoomstufe.
    ///
    /// - Parameter scale: Pixel je Seitenpunkt.
    func setContentScale(_ scale: CGFloat) {
        for item in items.values {
            for view in [item, item.textView, item.imageView, item.shapeView].compactMap({ $0 }) {
                view.contentScaleFactor = scale
                view.layer.contentsScale = scale
                view.setNeedsDisplay()
            }
        }
    }
}
