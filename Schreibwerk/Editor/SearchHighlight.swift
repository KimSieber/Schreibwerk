//
//  SearchHighlight.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.3)
//  Geändert: 15.12.2026 (v0.2.3: Suche in der geöffneten Notiz – Suchfeld
//  in der Leiste, Zähler und Wechsel über alle Seiten)
//
//  Zweck: Suche und hervorgehobene Fundstellen in der geöffneten Notiz.
//  - `SearchHighlight`: Zustand – Suchtext (aus der Suche der Bibliothek
//    mitgebracht oder in der Notiz eingegeben), Fundstellen der gezeigten
//    Seite, aktuelle Fundstelle, Zahl der Fundstellen je Seite der Notiz.
//    Die Suche endet beim Weiterschreiben, nach einem Tipp auf die Seite
//    oder über „Schließen“; dann sind auch die Markierungen fort.
//  - `SearchMarksView`: zeichnet die Fundstellen über der Seite.
//  - `SearchMarkBar`: Leiste mit Suchfeld, Zähler „Treffer 2 von 5“,
//    Wechsel und Schließen.
//
//  Ablauf: Das Modell der Notiz zählt die Fundstellen je Seite
//  (`setMatches`), liefert für die gezeigte Seite die Fundstellen in
//  Handschrift und PDF-Text (aus `rahmen.json`) und die Stellen in den
//  Textfeldern (`setInput`). Die Zeichenfläche rechnet die Stellen der
//  Textfelder in Rahmen um, ordnet alles in Lesereihenfolge und meldet
//  das Ergebnis (`show`). Der Wechsel zu einer Fundstelle auf einer
//  anderen Seite läuft über das Modell (`stepSearch`), das blättert.
//
//  Abhängigkeiten: SwiftUI, UIKit, Observation, SchreibwerkKern,
//  WerkDesign, NoteEditorModel (Leiste).
//

import Observation
import SchreibwerkKern
import SwiftUI
import UIKit
import WerkDesign

/// Suche und hervorgehobene Fundstellen der geöffneten Notiz.
@Observable
final class SearchHighlight {
    /// Herkunft des Suchtexts; sie bestimmt, wann die Notiz als Treffer gilt.
    enum Scope: Equatable {
        /// Aus der Suche der Bibliothek mitgebracht: Die Notiz ist Treffer (dort zählt auch der Titel).
        case library
        /// In der Notiz eingegeben: Alle Suchwörter müssen auf den Seiten stehen.
        case note
    }

    /// Vereinheitlichte Suchwörter; leer, wenn nichts hervorgehoben wird.
    private(set) var terms: [String]
    /// Text im Suchfeld.
    private(set) var query: String
    /// `true`, solange die Suchleiste zu sehen ist.
    private(set) var isOpen: Bool
    /// Herkunft des Suchtexts.
    private(set) var scope: Scope
    /// `true`, wenn die Notiz zum Suchtext Treffer ist; `nil`, solange noch nicht gezählt wurde.
    private(set) var isHit: Bool?
    /// Zahl der Fundstellen je Seite der Notiz, in Seitenreihenfolge; leer, solange nicht gezählt wurde.
    private(set) var pageMatches: [PageMatches] = []
    /// Seite, zu der die Fundstellen gehören.
    private(set) var pageID: UUID?
    /// Fundstellen in Handschrift und PDF-Text der gezeigten Seite.
    private(set) var layoutMarks: [SearchMark] = []
    /// Stellen in den Textfeldern der gezeigten Seite nach Kennung des Textfelds.
    private(set) var elementRanges: [UUID: [NSRange]] = [:]
    /// Zählt neue Eingaben (`setInput`); die Zeichenfläche rechnet dann neu.
    private(set) var inputVersion = 0
    /// Fundstellen der gezeigten Seite in Lesereihenfolge.
    private(set) var marks: [SearchMark] = []
    /// Position der aktuellen Fundstelle.
    private(set) var currentIndex = 0
    /// Zählt Änderungen an Fundstellen und aktueller Fundstelle; die Zeichenfläche zeichnet dann neu.
    private(set) var displayVersion = 0
    /// Zählt Wünsche, die aktuelle Fundstelle in den sichtbaren Ausschnitt zu bringen.
    private(set) var revealVersion = 0
    /// Zählt Wünsche, das Suchfeld zu verlassen (die Tastatur geht).
    private(set) var blurVersion = 0
    /// `true`, solange im Suchfeld geschrieben wird.
    var isEditing = false
    /// Fundstelle, die auf ihrer Seite aktuell sein soll – auch nach erneutem Anordnen.
    private var wanted: SearchWalk.Stop?

    /// Legt den Zustand an.
    ///
    /// - Parameter query: Suchtext, mit dem die Notiz geöffnet wurde, oder `nil`.
    init(query: String? = nil) {
        let words = query.map(NoteSearch.terms) ?? []
        terms = words
        self.query = words.isEmpty ? "" : (query ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        isOpen = !words.isEmpty
        scope = .library
        isHit = words.isEmpty ? nil : true
    }

    /// `true`, solange Fundstellen hervorgehoben werden sollen.
    var isActive: Bool {
        !terms.isEmpty
    }

    /// `true`, solange Fundstellen gezeigt werden dürfen: Es gibt Suchwörter, und die Notiz ist nicht als Fehltreffer bestimmt.
    var allowsMarks: Bool {
        isActive && isHit != false
    }

    /// Aktuelle Fundstelle.
    var current: SearchMark? {
        marks.indices.contains(currentIndex) ? marks[currentIndex] : nil
    }

    /// Zahl aller Fundstellen: über die Notiz, wenn gezählt wurde, sonst die der gezeigten Seite.
    var total: Int {
        pageMatches.isEmpty ? marks.count : SearchWalk.total(pageMatches)
    }

    /// Laufende Nummer der aktuellen Fundstelle über alle Seiten; `nil`, wenn die gezeigte Seite keine hat.
    var position: Int? {
        guard !marks.isEmpty else {
            return nil
        }
        guard let pageID, !pageMatches.isEmpty else {
            return currentIndex + 1
        }
        return SearchWalk.position(page: pageID, index: currentIndex, in: pageMatches)
    }

    /// `true`, wenn es eine Fundstelle gibt, zu der gewechselt werden kann.
    var canStep: Bool {
        total > 1 || (total == 1 && marks.isEmpty)
    }

    /// Blendet die Suchleiste ein.
    func open() {
        isOpen = true
    }

    /// Übernimmt den Text des Suchfelds.
    ///
    /// Ändern sich die Suchwörter, verfallen Fundstellen und Zählung; gesucht wird dann nach der Regel der Notiz.
    ///
    /// - Parameter text: Text des Suchfelds.
    /// - Returns: `true`, wenn sich die Suchwörter geändert haben und neu gezählt werden muss.
    @discardableResult
    func setQuery(_ text: String) -> Bool {
        query = text
        let changed = NoteSearch.terms(text)
        guard changed != terms else {
            return false
        }
        terms = changed
        scope = .note
        isHit = nil
        pageMatches = []
        layoutMarks = []
        elementRanges = [:]
        // Zu den neuen Suchwörtern ist noch keine Seite angeordnet: Die Zählung wird erst mit deren Fundstellen abgeglichen.
        pageID = nil
        marks = []
        currentIndex = 0
        wanted = nil
        inputVersion += 1
        displayVersion += 1
        return true
    }

    /// Übernimmt die Zählung der Fundstellen über die Notiz.
    ///
    /// - Parameters:
    ///   - matches: Zahl der Fundstellen je Seite, in Seitenreihenfolge.
    ///   - isHit: `true`, wenn die Notiz zum Suchtext Treffer ist.
    func setMatches(_ matches: [PageMatches], isHit: Bool) {
        guard isActive else {
            return
        }
        self.isHit = isHit
        pageMatches = matches
        syncCount()
    }

    /// Übernimmt die Fundstellen einer neu gezeigten Seite, bevor die Zeichenfläche sie anordnet.
    ///
    /// Die bisher gezeigten Fundstellen verfallen sofort – sie gehören zur vorigen Seite
    /// oder zu einem älteren Stand der Erkennung.
    ///
    /// - Parameters:
    ///   - layoutMarks: Fundstellen in Handschrift und PDF-Text.
    ///   - elementRanges: Stellen in den Textfeldern nach Kennung des Textfelds.
    ///   - pageID: Kennung der Seite, zu der die Fundstellen gehören.
    func setInput(layoutMarks: [SearchMark], elementRanges: [UUID: [NSRange]], pageID: UUID? = nil) {
        guard isActive else {
            return
        }
        self.layoutMarks = layoutMarks
        self.elementRanges = elementRanges
        self.pageID = pageID
        inputVersion += 1
        if !marks.isEmpty {
            marks = []
            currentIndex = 0
            displayVersion += 1
        }
    }

    /// Zeigt die angeordneten Fundstellen und bringt die aktuelle in den sichtbaren Ausschnitt.
    ///
    /// Aktuell wird die Fundstelle, zu der gewechselt wurde, sonst die erste. Bleiben die Fundstellen
    /// gleich (z. B. nach erneutem Anordnen), bleibt auch die aktuelle stehen.
    ///
    /// - Parameter marks: Fundstellen in Lesereihenfolge.
    func show(_ marks: [SearchMark]) {
        guard isActive else {
            return
        }
        guard marks != self.marks else {
            // Nichts Neues zu zeigen – auch nicht, wenn die Seite keine Fundstelle hat: Die Zählung folgt dem, was zu sehen ist.
            syncCount()
            return
        }
        self.marks = marks
        if let wanted, wanted.pageID == pageID, !marks.isEmpty {
            currentIndex = min(max(wanted.index, 0), marks.count - 1)
        } else {
            currentIndex = 0
        }
        syncCount()
        displayVersion += 1
        if !marks.isEmpty {
            revealVersion += 1
        }
    }

    /// Gleicht die Zählung der gezeigten Seite an das an, was auf ihr markiert ist.
    private func syncCount() {
        guard let pageID, inputVersion > 0, let at = pageMatches.firstIndex(where: { $0.pageID == pageID }),
              pageMatches[at].count != marks.count, isShowing else {
            return
        }
        pageMatches[at].count = marks.count
    }

    /// `true`, wenn die Zeichenfläche die Fundstellen der gezeigten Seite schon angeordnet hat.
    private var isShowing: Bool {
        !marks.isEmpty || (layoutMarks.isEmpty && elementRanges.isEmpty)
    }

    /// Merkt die Fundstelle vor, die nach dem Blättern aktuell sein soll.
    ///
    /// - Parameter stop: Seite und Position der Fundstelle.
    func aim(at stop: SearchWalk.Stop) {
        wanted = stop
    }

    /// Macht eine Fundstelle der gezeigten Seite zur aktuellen.
    ///
    /// - Parameter index: Position unter den Fundstellen der Seite.
    func select(_ index: Int) {
        guard marks.indices.contains(index) else {
            return
        }
        currentIndex = index
        wanted = pageID.map { SearchWalk.Stop(pageID: $0, index: index) }
        displayVersion += 1
        revealVersion += 1
    }

    /// Wechselt zur nächsten Fundstelle der gezeigten Seite; nach der letzten folgt die erste.
    func next() {
        step(1)
    }

    /// Wechselt zur vorigen Fundstelle der gezeigten Seite; vor der ersten liegt die letzte.
    func previous() {
        step(-1)
    }

    /// Wechselt auf der gezeigten Seite um eine Fundstelle weiter oder zurück.
    ///
    /// - Parameter offset: `1` oder `-1`.
    private func step(_ offset: Int) {
        guard !marks.isEmpty else {
            return
        }
        select((currentIndex + offset + marks.count) % marks.count)
    }

    /// Verlässt das Suchfeld; die Suche bleibt offen.
    func endEditing() {
        blurVersion += 1
    }

    /// Beendet die Suche: Die Leiste verschwindet, die Markierungen sind fort.
    func clear() {
        guard isActive || isOpen else {
            return
        }
        isOpen = false
        isEditing = false
        query = ""
        terms = []
        isHit = nil
        pageMatches = []
        layoutMarks = []
        elementRanges = [:]
        marks = []
        currentIndex = 0
        wanted = nil
        inputVersion += 1
        displayVersion += 1
    }
}

/// Zeichnet Fundstellen über der Seite; liegt in Seitenkoordinaten über Blatt und Handschrift.
final class SearchMarksView: UIView {
    /// Füllfarbe aller Fundstellen (die Seite ist immer hell).
    static let markColor = UIColor(red: 1.0, green: 0.84, blue: 0.0, alpha: 0.38)
    /// Füllfarbe der aktuellen Fundstelle.
    static let currentColor = UIColor(red: 1.0, green: 0.55, blue: 0.0, alpha: 0.42)
    /// Randfarbe der aktuellen Fundstelle.
    static let currentBorder = UIColor(red: 0.85, green: 0.38, blue: 0.0, alpha: 0.95)
    /// Überstand der Markierung um den Rahmen der Fundstelle in Punkt.
    static let padding: CGFloat = 2

    /// Schicht mit allen Fundstellen außer der aktuellen.
    private let othersLayer = CAShapeLayer()
    /// Schicht mit der aktuellen Fundstelle.
    private let currentLayer = CAShapeLayer()
    /// Gezeigte Fundstellen.
    private(set) var marks: [SearchMark] = []
    /// Position der aktuellen Fundstelle oder `nil`.
    private(set) var currentIndex: Int?

    /// Legt die Ansicht an.
    ///
    /// - Parameter frame: Rahmen der Ansicht.
    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isOpaque = false
        backgroundColor = .clear
        othersLayer.fillColor = Self.markColor.cgColor
        currentLayer.fillColor = Self.currentColor.cgColor
        currentLayer.strokeColor = Self.currentBorder.cgColor
        currentLayer.lineWidth = 1.5
        layer.addSublayer(othersLayer)
        layer.addSublayer(currentLayer)
        isHidden = true
    }

    /// Laden aus einem Archiv wird nicht unterstützt.
    ///
    /// - Parameter coder: Archiv.
    required init?(coder: NSCoder) {
        nil
    }

    /// Zeigt Fundstellen.
    ///
    /// - Parameters:
    ///   - marks: Fundstellen in Seitenkoordinaten.
    ///   - currentIndex: Position der aktuellen Fundstelle oder `nil`.
    func show(_ marks: [SearchMark], currentIndex: Int?) {
        self.marks = marks
        self.currentIndex = currentIndex.flatMap { marks.indices.contains($0) ? $0 : nil }
        let others = UIBezierPath()
        let current = UIBezierPath()
        for (index, mark) in marks.enumerated() {
            let path = Self.path(for: mark)
            if index == self.currentIndex {
                current.append(path)
            } else {
                others.append(path)
            }
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        othersLayer.path = others.cgPath
        currentLayer.path = current.cgPath
        CATransaction.commit()
        isHidden = marks.isEmpty
    }

    /// Umriss der Markierung einer Fundstelle.
    ///
    /// - Parameter mark: Fundstelle.
    /// - Returns: abgerundetes Rechteck, etwas größer als der Rahmen der Fundstelle.
    static func path(for mark: SearchMark) -> UIBezierPath {
        let rect = mark.frame.cgRect.insetBy(dx: -padding, dy: -padding)
        return UIBezierPath(roundedRect: rect, cornerRadius: min(4, rect.height / 3))
    }
}

/// Suchleiste der geöffneten Notiz: Suchfeld, Zähler, Wechsel zwischen den Fundstellen und Schließen.
struct SearchMarkBar: View {
    /// Zustand der geöffneten Notiz; er blättert zur Seite einer Fundstelle.
    let model: NoteEditorModel

    /// Text im Suchfeld.
    @State private var text = ""
    /// `true`, solange im Suchfeld geschrieben wird.
    @FocusState private var isFocused: Bool
    /// Schreibmarke oder Auswahl im Suchfeld.
    @State private var selection: TextSelection?

    /// Zustand der Suche.
    private var search: SearchHighlight {
        model.search
    }

    /// Text des Zählers.
    ///
    /// - Parameters:
    ///   - position: laufende Nummer der aktuellen Fundstelle oder `nil`, wenn die gezeigte Seite keine hat.
    ///   - total: Zahl aller Fundstellen.
    ///   - isSearching: `true`, solange gesucht wird, aber noch nicht gezählt ist.
    ///   - hasQuery: `true`, wenn Suchwörter eingegeben sind.
    /// - Returns: „Treffer 2 von 5“, „5 Treffer“, „Keine Treffer“ oder leer.
    static func countText(position: Int?, total: Int, isSearching: Bool, hasQuery: Bool) -> String {
        guard hasQuery, !isSearching || total > 0 else {
            return ""
        }
        guard total > 0 else {
            return String(localized: "Keine Treffer")
        }
        guard let position else {
            return String(localized: "\(String(total)) Treffer")
        }
        return String(localized: "Treffer \(String(position)) von \(String(total))")
    }

    /// Suchfeld, Zähler, „Voriger“, „Nächster“ und „Schließen“.
    var body: some View {
        let count = Self.countText(
            position: model.searchPosition, total: search.total, isSearching: search.isHit == nil, hasQuery: search.isActive
        )
        HStack(spacing: WerkSpacing.small) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("In der Notiz suchen", text: $text, selection: $selection)
                .textFieldStyle(.plain)
                .font(.subheadline)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($isFocused)
                .frame(minWidth: 90, maxWidth: 220)
                .onSubmit {
                    Task { await model.showFirstMatch() }
                }
                .accessibilityIdentifier("search.marks.field")
            if !count.isEmpty {
                Text(verbatim: count)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(search.total == 0 ? Color.secondary : Color.primary)
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityIdentifier("search.marks.count")
            }
            barButton("Voriger Treffer", systemImage: "chevron.up", identifier: "search.marks.previous") {
                Task { await model.stepSearch(by: -1) }
            }
            .disabled(!model.canStepSearch)
            barButton("Nächster Treffer", systemImage: "chevron.down", identifier: "search.marks.next") {
                Task { await model.stepSearch(by: 1) }
            }
            .disabled(!model.canStepSearch)
            Divider()
                .frame(height: 22)
            barButton("Suche schließen", systemImage: "xmark", identifier: "search.marks.close") {
                model.closeSearch()
            }
        }
        .padding(.leading, WerkSpacing.large)
        .padding(.trailing, WerkSpacing.regular)
        .padding(.vertical, WerkSpacing.xSmall)
        .background(WerkTheme.card, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .padding(.horizontal, WerkSpacing.large)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("search.marks.bar")
        .onAppear {
            text = search.query
            // Ohne Suchtext geöffnet: gleich schreiben können.
            isFocused = search.query.isEmpty
        }
        .onChange(of: text) { _, changed in
            model.setSearchText(changed)
        }
        .onChange(of: isFocused) { _, focused in
            search.isEditing = focused
            if focused {
                // Wer das Feld wieder antippt, schreibt am Suchwort weiter: Die Schreibmarke steht am Ende, nichts ist ausgewählt.
                selection = TextSelection(insertionPoint: text.endIndex)
            }
        }
        .onChange(of: search.blurVersion) { _, _ in
            isFocused = false
        }
    }

    /// Knopf der Leiste.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - action: Aktion beim Tippen.
    /// - Returns: Knopf.
    private func barButton(_ title: LocalizedStringKey, systemImage: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .medium))
                .frame(width: 34, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(identifier)
    }
}
