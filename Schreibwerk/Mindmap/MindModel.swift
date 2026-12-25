//
//  MindModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//  Geändert: 17.12.2026 (v0.3.2: Knoten anderer Geräte übernehmen; Schreiben nur, wenn es die Mindmap noch gibt)
//  Geändert: 18.12.2026 (v0.3.5: Bild im Knoten als zusätzliche Datei – laden, setzen, entfernen, Rückgängig, Abgleich, SW-37)
//  Geändert: 19.12.2026 (v0.4.1: vermerkt entfernte Striche der Handschrift eines Knotens, SW-47)
//  Geändert: 25.12.2026 (v0.6.1: Zustand „nicht lesbar“ je Knoten – nie überschreiben, nie entfernen, eigene Striche zurückhalten, SW-74)
//
//  Zweck: Zustand der Knoten einer geöffneten Mindmap – Baum, Anordnung,
//  Auswahl, Texteingabe, Verschieben und Umhängen, Handschrift der
//  Knoten – und das Speichern jeder Änderung in die Datei des Knotens.
//
//  - `MindStep`: Schritt der Rückgängig-Folge (Stand der Knoten und ihrer
//    Handschrift davor und danach).
//  - `MindModel`: der Zustand. Jede Änderung läuft über den Baum des
//    Kerns (`MindTree`), wird ein Schritt der Rückgängig-Folge der
//    Zeichenfläche und sofort gespeichert.
//
//  Die Rückgängig-Folge selbst führt die Zeichenfläche (`BoardCanvasView`)
//  – eine Folge für Handschrift und Knoten; das Modell meldet seine
//  Schritte über `record` und `replaceLast` dorthin.
//
//  Abgrenzung: Regeln des Baums, Anordnung, gegliederter Text → Kern;
//  Zeichnen → MindPainter; Knotenebene der Zeichenfläche → MindSheetView;
//  freie Handschrift, Textfelder, Bilder, Ausschnitt → BoardModel.
//
//  Abhängigkeiten: Foundation, Observation, PencilKit, UIKit,
//  SchreibwerkKern, LibraryService, MindPainter, ErrorText.
//

import Foundation
import Observation
import PencilKit
import SchreibwerkKern
import UIKit

/// Schritt der Rückgängig-Folge einer Mindmap.
struct MindStep {
    /// Handschrift eines Knotens vor und nach dem Schritt.
    struct InkChange {
        /// Zeichnung davor; `nil` = keine Handschrift.
        let before: PKDrawing?
        /// Zeichnung danach; `nil` = keine Handschrift.
        let after: PKDrawing?
    }

    /// Bild eines Knotens vor und nach dem Schritt.
    struct ImageChange: Equatable {
        /// Bilddaten davor; `nil` = kein Bild.
        let before: Data?
        /// Bilddaten danach; `nil` = kein Bild.
        let after: Data?
    }

    /// Kennung des Schritts – so erkennt die Zeichenfläche, ob er noch der jüngste ist.
    let id: UUID
    /// Stand der Knoten davor und danach.
    var change: MindChange
    /// Handschrift der Knoten davor und danach, soweit der Schritt sie ändert.
    var inks: [UUID: InkChange]
    /// Bilder der Knoten davor und danach, soweit der Schritt sie ändert.
    var images: [UUID: ImageChange]

    /// Legt einen Schritt an.
    ///
    /// - Parameters:
    ///   - id: Kennung des Schritts.
    ///   - change: Stand der Knoten davor und danach.
    ///   - inks: Handschrift der Knoten davor und danach.
    ///   - images: Bilder der Knoten davor und danach.
    init(id: UUID = UUID(), change: MindChange, inks: [UUID: InkChange] = [:], images: [UUID: ImageChange] = [:]) {
        self.id = id
        self.change = change
        self.inks = inks
        self.images = images
    }
}

/// Zustand der Knoten einer geöffneten Mindmap.
@Observable
final class MindModel {
    /// Was beim Öffnen aus der Ablage gelesen wird.
    struct Loaded: Sendable {
        /// Knoten, wie sie in der Ablage liegen.
        let nodes: [MindNode]
        /// Daten der Handschrift je Knoten.
        let inks: [UUID: Data]
        /// Erkannter Text der Handschrift je Knoten.
        let inkTexts: [UUID: String]
        /// Knoten, in denen ein Suchwort vorkommt.
        let matches: [UUID]
        /// Bilddaten je Knoten mit Bild.
        var images: [UUID: Data] = [:]
    }

    /// Laufendes Verschieben eines Knotens.
    struct Drag: Equatable {
        /// Knoten, der gezogen wird.
        let id: UUID
        /// Der Knoten und sein Ast: Sie bewegen sich mit.
        let moved: Set<UUID>
        /// Abstand des Fingers von der Mitte des Knotens beim Aufnehmen.
        let grip: CGSize
        /// Verschiebung gegenüber der angeordneten Lage.
        var translation = CGSize.zero
        /// Knoten unter dem Finger, an den sich der Ast hängen lässt.
        var targetID: UUID?
    }

    /// Was noch in die Ablage zu schreiben ist.
    private struct Pending {
        /// Geänderte und gelöschte Knoten.
        let change: MindChange
        /// Handschrift je Knoten; `nil` als Wert entfernt sie.
        let inks: [UUID: Data?]
        /// Bild je Knoten; `nil` als Wert entfernt es.
        let images: [UUID: Data?]
    }

    /// Kleinste Bewegung in Bildschirmpunkten, ab der eine Berührung den Knoten verschiebt.
    static let dragDistance: CGFloat = 8
    /// Rand um einen Knoten, in dem ein Tipp noch trifft.
    static let hitMargin = 4.0

    /// Kennung der Fläche.
    let boardID: UUID
    /// Zugang zur Ablage.
    @ObservationIgnored let service: LibraryService
    /// Kennung des Flächenmodells, in dessen Namen geschrieben wird.
    @ObservationIgnored private let writer: UUID
    /// Liefert den aktuellen Zeitpunkt.
    @ObservationIgnored private let now: () -> Date

    /// Baum der Knoten.
    private(set) var tree: MindTree
    /// Anordnung der sichtbaren Knoten.
    private(set) var layout: MindLayout
    /// Zähler: steigt mit allem, was die Knotenebene neu zeigen muss.
    private(set) var version = 0
    /// Gewählter Knoten.
    private(set) var selectedID: UUID?
    /// Knoten, dessen Text gerade getippt wird.
    private(set) var editingID: UUID?
    /// Laufendes Verschieben.
    private(set) var drag: Drag?
    /// Knoten, dessen Löschen samt Unterpunkten auf die Bestätigung wartet.
    var deletionID: UUID?
    /// Knoten, dessen Handschrift gerade geschrieben wird (Schreibfeld offen).
    var inkPadID: UUID?
    /// Farbwahl des gewählten Knotens offen.
    private(set) var isColorShown = false
    /// Auswahl „Bild“ des gewählten Knotens offen.
    private(set) var isImageChoiceShown = false
    /// Betriebszeit, zu der die Farbwahl oder die Auswahl „Bild“ zuletzt geschlossen wurde.
    @ObservationIgnored private var colorClosedAt: TimeInterval = -.infinity
    /// Zeit nach dem Schließen der Farbwahl, in der ein Tipp auf die Fläche noch als der schließende Tipp gilt.
    static let colorCloseGrace: TimeInterval = 0.6

    /// Getippter Text des Knotens, der bearbeitet wird.
    @ObservationIgnored private(set) var draft = ""
    /// Zeichnungen der Handschrift je Knoten.
    @ObservationIgnored private(set) var inks: [UUID: PKDrawing] = [:]
    /// Bilder der Handschrift je Knoten.
    @ObservationIgnored private(set) var inkImages: [UUID: UIImage] = [:]
    /// Knoten, deren abgelegte Handschrift dieses Gerät nicht lesen kann (SW-74): Sie wird nie geschrieben und nie entfernt;
    /// `inks` führt für sie nur eigene Striche, die das Gerät zurückhält.
    @ObservationIgnored private(set) var unreadableInks: Set<UUID> = []
    /// Knoten, für die das Gerät eigene Handschrift zurückhält.
    @ObservationIgnored private var heldInks: Set<UUID> = []
    /// Erkannter Text der Handschrift je Knoten.
    @ObservationIgnored private(set) var inkTexts: [UUID: String] = [:]
    /// Bilder der Knoten.
    @ObservationIgnored private(set) var images: [UUID: UIImage] = [:]
    /// Daten der Bilder, wie sie in der Ablage liegen – für Speichern, Rückgängig und den Vergleich beim Abgleich.
    @ObservationIgnored private(set) var imageData: [UUID: Data] = [:]
    /// Knoten, in denen beim Öffnen ein Suchwort vorkam.
    @ObservationIgnored private(set) var matches: [UUID] = []
    /// Eben angelegter Knoten, dessen erste Eingabe noch läuft, mit dem Schritt seines Anlegens.
    @ObservationIgnored private var fresh: (id: UUID, step: MindStep)?
    /// Was noch zu schreiben ist, in der Reihenfolge der Änderungen.
    @ObservationIgnored private var pending: [Pending] = []
    /// Laufendes Speichern; das nächste reiht sich dahinter ein.
    @ObservationIgnored private var saving: Task<Void, Never>?

    /// Merkt einen Schritt in der Rückgängig-Folge der Zeichenfläche.
    @ObservationIgnored var record: (MindStep) -> Void = { _ in }
    /// Ersetzt den jüngsten Schritt der Folge (oder nimmt ihn heraus), wenn er noch der mit dieser Kennung ist; meldet, ob das gelang.
    @ObservationIgnored var replaceLast: (UUID, MindStep?) -> Bool = { _, _ in false }
    /// Wird nach jeder Änderung der Knoten aufgerufen (belegter Bereich, Vorschaubild).
    @ObservationIgnored var onChange: () -> Void = {}
    /// Wird aufgerufen, wenn sich der Text des Themas ändert: bisheriger und neuer Text.
    @ObservationIgnored var onTopicChange: (String, String) -> Void = { _, _ in }
    /// Nimmt die Meldung zu einem Fehler der Ablage entgegen.
    @ObservationIgnored var onError: (String) -> Void = { _ in }
    /// Wird aufgerufen, wenn ein Zugriff am noch nicht geladenen Stand der Ablage scheiterte und zu wiederholen ist.
    @ObservationIgnored var onRetryNeeded: () -> Void = {}
    /// Fragt vor dem Schreiben, ob es die Mindmap in der Ablage noch gibt; `false` lässt die Änderungen stehen.
    @ObservationIgnored var canSave: () async -> Bool = { true }
    /// Wird aufgerufen, nachdem der Stand eines anderen Geräts übernommen wurde (nichts ist zu schreiben).
    @ObservationIgnored var onAdopt: () -> Void = {}
    /// Wird aufgerufen, wenn sich die Handschrift eines Knotens auf diesem Gerät nicht lesen lässt; die Fläche meldet es einmal je Dokument.
    @ObservationIgnored var onUnreadable: () -> Void = {}

    /// Legt den Zustand aus dem gelesenen Stand an.
    ///
    /// - Parameters:
    ///   - board: Beschreibung der Mindmap.
    ///   - loaded: Knoten, Handschrift und erkannter Text aus der Ablage.
    ///   - service: Zugang zur Ablage.
    ///   - writer: Kennung des Flächenmodells, in dessen Namen geschrieben wird.
    ///   - now: liefert den aktuellen Zeitpunkt.
    init(board: NoteMetadata, loaded: Loaded, service: LibraryService, writer: UUID = UUID(), now: @escaping () -> Date = Date.init) {
        boardID = board.id
        self.service = service
        self.writer = writer
        self.now = now
        let tree = MindTree(rootID: board.id, title: board.title, nodes: loaded.nodes, now: now())
        self.tree = tree
        let pictures = Self.pictures(loaded.images, in: tree)
        layout = MindLayout(tree: tree, sizes: MindPainter.sizes(of: tree, imageSizes: MindPainter.imageSizes(of: pictures.images)))
        images = pictures.images
        imageData = pictures.data
        inkTexts = loaded.inkTexts
        matches = loaded.matches
        adoptInks(loaded.inks)
    }

    /// Meldung, wenn eine Bedienung an nicht lesbarer Handschrift eines Knotens scheitert.
    static var unreadableText: String {
        String(localized: "Die Handschrift dieses Knotens kann auf diesem Gerät nicht gelesen werden. Deshalb lässt sie sich hier nicht ändern und der Knoten nicht löschen.")
    }

    /// Übernimmt die gelesene Handschrift der Knoten.
    ///
    /// Verarbeitung: Daten, die sich nicht lesen lassen, gelten nicht als
    /// „keine Handschrift“ – der Knoten wird als nicht lesbar geführt (SW-74).
    /// Eigene Handschrift, die das Gerät für einen Knoten zurückhält, wird
    /// gezeigt und bei lesbarem Stand strichweise dazugenommen und geschrieben.
    ///
    /// - Parameter data: Daten der Handschrift je Knoten.
    private func adoptInks(_ data: [UUID: Data]) {
        inks = [:]
        inkImages = [:]
        unreadableInks = []
        let store = service.store
        heldInks = Set((store.heldInk?.units(document: boardID) ?? []).compactMap(RemovalLedger.node(ofUnit:)).filter { tree.node($0) != nil })
        var rewritten: [UUID: PKDrawing] = [:]
        for id in Set(data.keys.filter { tree.node($0)?.hasInk == true }).union(heldInks) {
            let held = heldInks.contains(id) ? InkHold.strokes(store, document: boardID, unit: RemovalLedger.unit(node: id)) : []
            let stored = (tree.node(id)?.hasInk == true ? data[id] : nil).map { InkHold.drawing($0) }
            var drawing: PKDrawing?
            if case .some(.none) = stored {
                unreadableInks.insert(id)
                if let log = store.files.log, log.isEnabled {
                    log.decision(
                        "nicht lesbar", at: store.paths.mindNode(id, StoragePaths.nodeInkSuffix, boardID),
                        detail: "zurückgehaltene eigene Striche: \(held.count)"
                    )
                }
                drawing = held.isEmpty ? nil : PKDrawing(strokes: held)
            } else {
                let read = (stored ?? nil) ?? PKDrawing()
                let merged = InkHold.merged(held, into: read, removed: [])
                if !held.isEmpty {
                    if DrawingMerger.isSame(merged, read) {
                        InkHold.release(store, document: boardID, unit: RemovalLedger.unit(node: id))
                        heldInks.remove(id)
                    } else {
                        rewritten[id] = merged
                    }
                }
                drawing = merged.strokes.isEmpty ? nil : merged
            }
            if let drawing {
                inks[id] = drawing
                inkImages[id] = MindPainter.inkImage(of: drawing)
            }
        }
        if !unreadableInks.isEmpty {
            onUnreadable()
        }
        // Zurückgehaltenes steht noch nicht in der Ablage: Es wird jetzt geschrieben.
        for (id, drawing) in rewritten {
            let size = MindVector(MindPainter.inkDisplaySize(for: drawing.bounds.size))
            let change = tree.setInkSize(size, of: id, now: now()) ?? MindChange()
            enqueue(change, inks: [id: drawing.dataRepresentation()])
        }
        if !rewritten.isEmpty {
            relayout()
        }
    }

    /// Liest Knoten, Handschrift und erkannten Text einer Mindmap.
    ///
    /// - Parameters:
    ///   - store: Ablage.
    ///   - boardID: Kennung der Fläche.
    ///   - terms: vereinheitlichte Suchwörter, deren Fundstellen beim Öffnen gezeigt werden.
    /// - Returns: gelesener Stand.
    /// - Throws: `StorageError.notLoaded`, wenn Knoten oder Handschrift auf diesem Gerät noch nicht geladen sind;
    ///   eine Mindmap ohne Knoten ist etwas anderes als eine, deren Knoten noch fehlen. Jeder andere Fehler beim
    ///   Lesen der Knoten wird weitergegeben: Die Mindmap öffnet nicht mit dem Thema allein, obwohl es Knoten gibt (SW-74).
    ///   Lässt sich die Datei einer einzelnen Handschrift oder eines Bilds nicht lesen, fehlt nur sie; das Abgleichprotokoll nennt sie.
    nonisolated static func read(_ store: LibraryStore, boardID: UUID, terms: [String] = []) throws -> Loaded {
        let nodes = try store.loadMindNodes(boardID)
        var inks: [UUID: Data] = [:]
        for node in nodes where node.hasInk {
            do {
                inks[node.id] = try store.loadMindInk(nodeID: node.id, boardID: boardID)
            } catch where StorageError.isNotLoaded(error) {
                throw error
            } catch {
                // Eine Datei, die da ist, sich aber nicht lesen lässt, ist nicht „keine Handschrift“: Leere Daten gelten als nicht lesbar.
                store.files.log?.decision("nicht lesbar", at: store.paths.mindNode(node.id, StoragePaths.nodeInkSuffix, boardID), detail: "\(error)")
                inks[node.id] = Data()
            }
        }
        var images: [UUID: Data] = [:]
        let known = Set(nodes.map(\.id)).union([boardID])
        for id in ((try? store.mindImageIDs(boardID)) ?? []) where known.contains(id) {
            do {
                images[id] = try store.loadMindImage(nodeID: id, boardID: boardID)
            } catch where StorageError.isNotLoaded(error) {
                throw error
            } catch {
                store.files.log?.decision("nicht lesbar", at: store.paths.mindNode(id, StoragePaths.nodeImageSuffix, boardID), detail: "\(error)")
                continue
            }
        }
        let texts = store.mindInkTexts(boardID)
        return Loaded(
            nodes: nodes, inks: inks, inkTexts: texts, matches: NoteSearch.nodeMatches(
                for: terms, nodes: nodes, inkTexts: texts, readings: terms.isEmpty ? [:] : store.mindInkReadings(texts, boardID: boardID)
            ), images: images
        )
    }

    /// Liest die Bilder der Knoten eines Baums aus ihren Daten.
    ///
    /// - Parameters:
    ///   - data: Bilddaten je Knoten.
    ///   - tree: Baum; Bilder zu unbekannten Knoten und unlesbare Daten werden übergangen.
    /// - Returns: Bilder und ihre Daten je Knoten.
    private static func pictures(_ data: [UUID: Data], in tree: MindTree) -> (images: [UUID: UIImage], data: [UUID: Data]) {
        var images: [UUID: UIImage] = [:]
        var kept: [UUID: Data] = [:]
        for (id, bytes) in data where tree.node(id) != nil {
            if let image = UIImage(data: bytes) {
                images[id] = image
                kept[id] = bytes
            }
        }
        return (images, kept)
    }

    // MARK: - Abfragen

    /// Öffnet oder schließt die Farbwahl.
    ///
    /// - Parameters:
    ///   - shown: `true` öffnet sie.
    ///   - time: Betriebszeit in Sekunden.
    func setColorShown(_ shown: Bool, at time: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        if isColorShown, !shown {
            colorClosedAt = time
        }
        isColorShown = shown
    }

    /// Öffnet oder schließt die Auswahl „Bild“.
    ///
    /// - Parameters:
    ///   - shown: `true` öffnet sie.
    ///   - time: Betriebszeit in Sekunden.
    func setImageChoiceShown(_ shown: Bool, at time: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        if isImageChoiceShown, !shown {
            colorClosedAt = time
        }
        isImageChoiceShown = shown
    }

    /// Prüft, ob ein Tipp auf die Fläche nur die Farbwahl oder die Auswahl „Bild“ schließt.
    ///
    /// Auf dem iPad erreicht der Tipp neben das Popover auch die Fläche.
    /// Er soll es schließen, die Auswahl des Knotens aber stehen
    /// lassen – sonst verschwände mit ihr die Leiste des Knotens.
    ///
    /// - Parameter time: Betriebszeit in Sekunden.
    /// - Returns: `true`, solange eines der beiden offen ist oder eben erst geschlossen wurde.
    func isClosingColorChoice(at time: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Bool {
        isColorShown || isImageChoiceShown || time - colorClosedAt < Self.colorCloseGrace
    }

    /// Gewählter Knoten.
    var selected: MindNode? {
        selectedID.flatMap(tree.node)
    }

    /// `true`, wenn der gewählte Knoten das Thema ist.
    var isTopicSelected: Bool {
        selectedID == tree.rootID
    }

    /// `true`, wenn sich der gewählte Knoten ein- oder ausklappen lässt.
    var canCollapse: Bool {
        selectedID.map { !tree.childIDs(of: $0).isEmpty } ?? false
    }

    /// Bereich, den die Knoten belegen.
    var bounds: CGRect? {
        MindPainter.bounds(of: layout, tree: tree)
    }

    /// Rahmen, in dem ein Knoten gerade zu sehen ist – beim Verschieben samt der Verschiebung.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: Rahmen in Flächenkoordinaten; `nil`, wenn der Knoten nicht sichtbar ist.
    func frame(of id: UUID) -> CGRect? {
        guard let frame = layout.frames[id] else {
            return nil
        }
        if let drag, drag.moved.contains(id) {
            return frame.offsetBy(dx: drag.translation.width, dy: drag.translation.height)
        }
        return frame
    }

    /// Text, den ein Knoten gerade zeigt: beim Tippen der getippte.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: Text.
    func text(of id: UUID) -> String {
        id == editingID ? draft : (tree.node(id)?.text ?? "")
    }

    /// Sichtbarer Knoten an einem Ort.
    ///
    /// - Parameter point: Ort in Flächenkoordinaten.
    /// - Returns: Kennung des Knotens oder `nil`.
    func node(at point: CGPoint) -> UUID? {
        layout.node(at: point, margin: Self.hitMargin)
    }

    /// Eingeklappter Knoten, dessen Zähler an einem Ort liegt.
    ///
    /// - Parameter point: Ort in Flächenkoordinaten.
    /// - Returns: Kennung des Knotens oder `nil`.
    func badge(at point: CGPoint) -> UUID? {
        layout.order.first { id in
            guard tree.hiddenCount(of: id) > 0, let frame = layout.frames[id] else {
                return false
            }
            let center = MindPainter.badgeCenter(beside: frame, side: layout.sides[id] ?? .right)
            return hypot(point.x - center.x, point.y - center.y) <= MindPainter.badgeRadius + CGFloat(Self.hitMargin)
        }
    }

    /// Fundstellen der Suche: die Knoten, in denen beim Öffnen ein Suchwort vorkam.
    ///
    /// - Returns: je Knoten sein Rahmen; liegt der Knoten in einem eingeklappten Ast, der des nächsten sichtbaren Elternknotens.
    func searchMarks() -> [SearchMark] {
        var seen: Set<UUID> = []
        var marks: [SearchMark] = []
        for id in matches {
            var shown = id
            while layout.frames[shown] == nil, let parent = tree.node(shown)?.parentID {
                shown = parent
            }
            if let frame = layout.frames[shown], seen.insert(shown).inserted {
                marks.append(SearchMark(frame: PageFrame(frame), origin: .node(shown)))
            }
        }
        return marks
    }

    /// Die Mindmap als gegliederter Text, je Ebene um einen Tabulator eingerückt.
    var outline: String {
        MindOutline.text(
            of: tree, inkText: inkTexts, placeholder: String(localized: "(Handschrift)"),
            imageIDs: Set(images.keys), imageMark: String(localized: "[Bild]")
        )
    }

    /// Was zum Zeichnen der Mindmap in Vorschaubild und PDF nötig ist.
    var renderInput: MindRenderInput {
        MindRenderInput(
            tree: tree, layout: MindLayout(tree: tree, sizes: MindPainter.sizes(of: tree, imageSizes: MindPainter.imageSizes(of: images))),
            inkImages: inkImages, images: images
        )
    }

    // MARK: - Speichern

    /// Führt einen Zugriff auf die Ablage aus und fängt Fehler als Meldung ab.
    ///
    /// - Parameter work: Zugriff auf die Ablage.
    /// - Returns: Ergebnis oder `nil`, wenn der Zugriff fehlschlug.
    private func run<T: Sendable>(_ work: @Sendable (LibraryStore) throws -> T) async -> T? {
        do {
            return try await service.perform(as: writer, work)
        } catch where StorageError.isNotLoaded(error) {
            // Kein Fehler: Der Stand der Ablage ist noch nicht geladen. Was zu schreiben ist, bleibt stehen.
            onRetryNeeded()
            return nil
        } catch {
            onError(ErrorText.message(for: error))
            return nil
        }
    }

    /// `true`, wenn Änderungen noch nicht in der Ablage stehen.
    var hasPending: Bool {
        !pending.isEmpty
    }

    /// Schreibt, was noch zu schreiben ist, ohne eine laufende Texteingabe zu beenden (erneuter Versuch).
    func retrySave() async {
        await save()
    }

    /// Reiht alle Knoten samt Handschrift und Bildern erneut zum Schreiben ein – gebraucht, wenn die Mindmap woanders gelöscht, hier aber gerade geändert wurde.
    func rewriteAll() {
        let entries = tree.nodes.values.sorted { $0.id.uuidString < $1.id.uuidString }.map { MindChange.Entry(id: $0.id, before: nil, after: $0) }
        enqueue(MindChange(entries: entries), inks: Self.data(of: inks.mapValues { Optional($0) }), images: imageData.mapValues { Optional($0) })
    }

    /// Reiht eine Änderung zum Schreiben ein und stößt das Speichern an.
    ///
    /// - Parameters:
    ///   - change: geänderte und gelöschte Knoten.
    ///   - inks: Handschrift je Knoten; `nil` als Wert entfernt sie.
    ///   - images: Bild je Knoten; `nil` als Wert entfernt es.
    private func enqueue(_ change: MindChange, inks: [UUID: Data?] = [:], images: [UUID: Data?] = [:]) {
        guard !change.isEmpty || !inks.isEmpty || !images.isEmpty else {
            return
        }
        pending.append(Pending(change: change, inks: inks, images: images))
        Task { await save() }
    }

    /// Schreibt, was noch zu schreiben ist; mehrere Aufrufe laufen nacheinander.
    private func save() async {
        let previous = saving
        let task = Task { [weak self] in
            await previous?.value
            await self?.performSave()
        }
        saving = task
        await task.value
    }

    /// Schreibt die wartenden Änderungen in ihrer Reihenfolge; was sich nicht schreiben lässt, bleibt für den nächsten Versuch stehen.
    private func performSave() async {
        guard !pending.isEmpty, await canSave() else {
            return
        }
        let id = boardID
        while let next = pending.first {
            let change = next.change
            let inks = next.inks
            let images = next.images
            let kept: Set<UUID>? = await run { store in
                // Nicht Lesbares wird nie überschrieben und nie entfernt (SW-74) – auch dann nicht, wenn ein anderes Gerät
                // den Stand erst abgelegt hat, nachdem dieser hier gelesen wurde.
                let unreadable = Set(change.removedIDs + Array(inks.keys)).filter { nodeID in
                    (try? store.loadMindInk(nodeID: nodeID, boardID: id)).flatMap { $0 }.map { !InkHold.isReadable($0) } ?? false
                }
                var allowed = change
                allowed.entries.removeAll { $0.after == nil && unreadable.contains($0.id) }
                try store.saveMindChange(allowed, boardID: id)
                for (nodeID, data) in inks where !unreadable.contains(nodeID) {
                    try store.saveMindInk(data, nodeID: nodeID, boardID: id)
                }
                for (nodeID, data) in images where !(data == nil && unreadable.contains(nodeID)) {
                    try store.saveMindImage(data, nodeID: nodeID, boardID: id)
                }
                return unreadable
            }
            guard let kept else {
                return
            }
            pending.removeFirst()
            for nodeID in inks.keys {
                if kept.contains(nodeID) {
                    // Die eigene Handschrift durfte nicht in die Ablage: Das Gerät hält sie zurück.
                    hold(inks[nodeID] ?? nil, of: nodeID)
                } else if heldInks.contains(nodeID) {
                    InkHold.release(service.store, document: id, unit: RemovalLedger.unit(node: nodeID))
                    heldInks.remove(nodeID)
                }
            }
            if !kept.isEmpty {
                unreadableInks.formUnion(kept)
                onUnreadable()
            }
        }
    }

    /// Hält die eigene Handschrift eines Knotens auf dem Gerät zurück, weil der Stand der Ablage nicht lesbar ist.
    ///
    /// - Parameters:
    ///   - data: Daten der eigenen Handschrift oder `nil`.
    ///   - id: Kennung des Knotens.
    private func hold(_ data: Data?, of id: UUID) {
        let strokes = data.flatMap { try? PKDrawing(data: $0) }?.strokes ?? []
        InkHold.keep(strokes, service.store, document: boardID, unit: RemovalLedger.unit(node: id))
        if strokes.isEmpty {
            heldInks.remove(id)
        } else {
            heldInks.insert(id)
        }
    }

    /// Beendet eine laufende Texteingabe und schreibt sofort, was noch nicht geschrieben ist.
    func flush() async {
        endEditing()
        await save()
    }

    /// Übernimmt den Stand der Ablage, wenn die App wieder nach vorn kommt: je Knoten gilt der jüngere Stand.
    ///
    /// Solange getippt oder verschoben wird, bleibt der eigene Stand unberührt.
    func reload() async {
        guard editingID == nil, drag == nil else {
            return
        }
        await save()
        let id = boardID
        guard pending.isEmpty, let loaded = await run({ store in try Self.read(store, boardID: id) }) else {
            return
        }
        adopt(loaded)
    }

    /// Übernimmt einen aus der Ablage gelesenen Stand: je Knoten gilt der jüngere; woanders gelöschte Knoten verschwinden.
    ///
    /// Solange getippt oder verschoben wird oder eigene Änderungen noch nicht geschrieben sind, bleibt der eigene Stand unberührt.
    ///
    /// - Parameter loaded: Knoten, Handschrift und erkannter Text aus der Ablage.
    /// - Returns: `true`, wenn sich der Baum geändert hat.
    @discardableResult
    func adopt(_ loaded: Loaded) -> Bool {
        guard pending.isEmpty, editingID == nil, drag == nil else {
            return false
        }
        let title = tree.root.text
        // Ein Bild ist eine eigene Datei: Es kann sich ändern, ohne dass sich ein Knoten ändert.
        let nodesChanged = tree.adopt(loaded.nodes, keeping: [], title: title, now: now())
        let pictures = Self.pictures(loaded.images, in: tree)
        guard nodesChanged || pictures.data != imageData else {
            return false
        }
        images = pictures.images
        imageData = pictures.data
        adoptInks(loaded.inks)
        inkTexts = loaded.inkTexts
        if let selectedID, tree.node(selectedID) == nil {
            self.selectedID = nil
        }
        relayout()
        onAdopt()
        return true
    }

    // MARK: - Anordnung und Schritte

    /// Ordnet die Knoten neu an und meldet der Knotenebene, dass sie neu zeigen muss.
    private func relayout() {
        let draft = editingID.map { (id: $0, text: self.draft) }
        layout = MindLayout(tree: tree, sizes: MindPainter.sizes(of: tree, draft: draft, imageSizes: MindPainter.imageSizes(of: images)))
        version += 1
    }

    /// Daten der Handschrift für die Ablage.
    ///
    /// - Parameter inks: Handschrift je Knoten.
    /// - Returns: Zeichnungsdaten je Knoten; `nil` als Wert entfernt die Handschrift.
    private static func data(of inks: [UUID: PKDrawing?]) -> [UUID: Data?] {
        inks.mapValues { $0?.dataRepresentation() }
    }

    /// Setzt die Handschrift eines Knotens im Speicher.
    ///
    /// - Parameters:
    ///   - drawing: Zeichnung oder `nil`.
    ///   - id: Kennung des Knotens.
    private func setInkLocally(_ drawing: PKDrawing?, of id: UUID) {
        // Vermerk je Gerät, welche Striche der Nutzer aus dem Knoten entfernt oder zurückgeholt hat (SW-47):
        // Eine Konfliktkopie der Handschrift bringt Entferntes dann nicht zurück.
        service.store.removalLedger?.note(
            before: inks[id].map(DrawingMerger.keys) ?? [], after: drawing.map(DrawingMerger.keys) ?? [],
            document: boardID, unit: RemovalLedger.unit(node: id)
        )
        inks[id] = drawing
        inkImages[id] = drawing.flatMap { MindPainter.inkImage(of: $0) }
        inkTexts[id] = nil
    }

    /// Schließt eine Änderung ab: neu anordnen, Schritt merken, speichern, melden.
    ///
    /// - Parameters:
    ///   - change: Änderung des Baums oder `nil`, wenn sich nichts geändert hat.
    ///   - inks: geänderte Handschrift je Knoten.
    /// - Returns: gemerkter Schritt oder `nil`, wenn sich nichts geändert hat.
    @discardableResult
    private func commit(_ change: MindChange?, inks: [UUID: MindStep.InkChange] = [:], images: [UUID: MindStep.ImageChange] = [:]) -> MindStep? {
        guard change != nil || !inks.isEmpty || !images.isEmpty else {
            return nil
        }
        let step = MindStep(change: change ?? MindChange(), inks: inks, images: images)
        for (id, ink) in inks {
            setInkLocally(ink.after, of: id)
        }
        for (id, image) in images {
            setImageLocally(image.after, of: id)
        }
        relayout()
        record(step)
        enqueue(step.change, inks: Self.data(of: inks.mapValues(\.after)), images: images.mapValues(\.after))
        onChange()
        return step
    }

    /// Nimmt einen Schritt zurück oder stellt ihn wieder her.
    ///
    /// - Parameters:
    ///   - step: Schritt der Rückgängig-Folge.
    ///   - isUndo: `true` nimmt ihn zurück, `false` stellt ihn wieder her.
    func apply(_ step: MindStep, isUndo: Bool) {
        endEditing()
        cancelDrag()
        let wanted = isUndo ? step.change.reversed : step.change
        guard unreadableInks.isDisjoint(with: wanted.removedIDs), unreadableInks.isDisjoint(with: step.inks.keys) else {
            // Der Schritt nähme nicht lesbare Handschrift weg oder ersetzte sie: Er wird nicht ausgeführt (SW-74).
            onError(Self.unreadableText)
            return
        }
        let applied = tree.apply(wanted, now: now())
        var changed: [UUID: PKDrawing?] = [:]
        for (id, ink) in step.inks {
            let drawing = isUndo ? ink.before : ink.after
            setInkLocally(drawing, of: id)
            if tree.node(id) != nil {
                changed[id] = drawing
            }
        }
        var pictures: [UUID: Data?] = [:]
        for (id, image) in step.images {
            let data = isUndo ? image.before : image.after
            setImageLocally(data, of: id)
            if tree.node(id) != nil {
                pictures[id] = data
            }
        }
        if let selectedID, tree.node(selectedID) == nil {
            self.selectedID = nil
        }
        relayout()
        enqueue(applied, inks: Self.data(of: changed), images: pictures)
        onChange()
    }

    // MARK: - Auswahl

    /// Wählt einen Knoten oder hebt die Auswahl auf; eine laufende Texteingabe endet.
    ///
    /// - Parameter id: Kennung des Knotens oder `nil`.
    func select(_ id: UUID?) {
        if editingID != nil, editingID != id {
            endEditing()
        }
        let target = id.flatMap { tree.isVisible($0) ? $0 : nil }
        guard target != selectedID else {
            return
        }
        selectedID = target
        version += 1
    }

    /// Ein Tipp auf die Fläche: wählt den Knoten an dieser Stelle, klappt über den Zähler aus oder hebt die Auswahl auf.
    ///
    /// - Parameter point: Ort in Flächenkoordinaten.
    /// - Returns: `true`, wenn der Tipp einen Knoten oder Zähler traf.
    @discardableResult
    func tap(at point: CGPoint) -> Bool {
        if let id = node(at: point) {
            if id == selectedID, editingID == nil {
                beginEditing(id)
            } else {
                select(id)
            }
            return true
        }
        if let id = badge(at: point) {
            select(id)
            toggleCollapsed()
            return true
        }
        select(nil)
        return false
    }

    // MARK: - Anlegen

    /// Legt einen Unterpunkt an, wählt ihn und beginnt die Texteingabe.
    ///
    /// - Parameters:
    ///   - parentID: Elternknoten; `nil` nimmt den gewählten Knoten.
    ///   - edits: `true` beginnt die Texteingabe im neuen Knoten.
    /// - Returns: Kennung des neuen Knotens oder `nil`, wenn kein Knoten gewählt ist.
    @discardableResult
    func addChild(of parentID: UUID? = nil, edits: Bool = true) -> UUID? {
        endEditing()
        guard let parent = parentID ?? selectedID else {
            return nil
        }
        let id = UUID()
        return added(id, tree.addChild(of: parent, id: id, palette: MindPainter.branchPalette, now: now()), edits: edits)
    }

    /// Legt einen Nachbarpunkt hinter dem Knoten an, wählt ihn und beginnt die Texteingabe. Am Thema entsteht ein Unterpunkt.
    ///
    /// - Parameters:
    ///   - siblingID: Knoten, neben dem der neue entsteht; `nil` nimmt den gewählten Knoten.
    ///   - edits: `true` beginnt die Texteingabe im neuen Knoten.
    /// - Returns: Kennung des neuen Knotens oder `nil`, wenn kein Knoten gewählt ist.
    @discardableResult
    func addSibling(of siblingID: UUID? = nil, edits: Bool = true) -> UUID? {
        endEditing()
        guard let sibling = siblingID ?? selectedID else {
            return nil
        }
        let id = UUID()
        return added(id, tree.addSibling(of: sibling, id: id, palette: MindPainter.branchPalette, now: now()), edits: edits)
    }

    /// Schließt das Anlegen eines Knotens ab.
    ///
    /// - Parameters:
    ///   - id: Kennung des neuen Knotens.
    ///   - change: Änderung des Baums oder `nil`, wenn der Knoten nicht entstand.
    ///   - edits: `true` beginnt die Texteingabe.
    /// - Returns: Kennung des neuen Knotens oder `nil`.
    private func added(_ id: UUID, _ change: MindChange?, edits: Bool) -> UUID? {
        guard let step = commit(change) else {
            return nil
        }
        selectedID = id
        version += 1
        if edits {
            beginEditing(id)
            fresh = (id, step)
        }
        return id
    }

    // MARK: - Texteingabe

    /// Beginnt die Texteingabe in einem Knoten.
    ///
    /// - Parameter id: Kennung des Knotens.
    func beginEditing(_ id: UUID) {
        guard editingID != id, let node = tree.node(id), tree.isVisible(id) else {
            return
        }
        endEditing()
        selectedID = id
        editingID = id
        draft = node.text
        relayout()
    }

    /// Übernimmt den getippten Text, solange getippt wird: Der Knoten wächst mit.
    ///
    /// - Parameter text: getippter Text.
    func updateDraft(_ text: String) {
        guard editingID != nil, text != draft else {
            return
        }
        draft = text
        relayout()
    }

    /// Beendet die Texteingabe und übernimmt den Text in den Knoten.
    ///
    /// Der Text eines eben angelegten Knotens gehört zum Schritt seines Anlegens: „Rückgängig“ nimmt beides zusammen zurück.
    func endEditing() {
        guard let id = editingID else {
            return
        }
        let created = fresh?.id == id ? fresh?.step : nil
        fresh = nil
        editingID = nil
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        draft = ""
        let old = tree.node(id)?.text ?? ""
        guard let change = tree.setText(text, of: id, now: now()) else {
            relayout()
            return
        }
        relayout()
        var merged = false
        if let created, let after = tree.node(id) {
            let entries = created.change.entries.map { $0.id == id ? MindChange.Entry(id: id, before: $0.before, after: after) : $0 }
            merged = replaceLast(created.id, MindStep(id: created.id, change: MindChange(entries: entries)))
        }
        if !merged {
            record(MindStep(change: change))
        }
        enqueue(change)
        if id == tree.rootID {
            onTopicChange(old, text)
        }
        onChange()
    }

    /// Die Eingabetaste: schließt die Eingabe ab und legt einen Nachbarpunkt an.
    ///
    /// In einem eben angelegten, noch leeren Knoten beendet sie stattdessen die Reihe: Der leere Knoten verschwindet wieder.
    func returnPressed() {
        guard let id = editingID else {
            addSibling()
            return
        }
        if let created = fresh, created.id == id, draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, tree.node(id)?.hasInk == false {
            discard(created)
            return
        }
        endEditing()
        addSibling(of: id)
    }

    /// Die Tabulatortaste: schließt die Eingabe ab und legt einen Unterpunkt an.
    func tabPressed() {
        guard let id = editingID ?? selectedID else {
            return
        }
        endEditing()
        addChild(of: id)
    }

    /// Nimmt einen eben angelegten, leer gebliebenen Knoten wieder heraus.
    ///
    /// - Parameter created: Knoten und der Schritt seines Anlegens.
    private func discard(_ created: (id: UUID, step: MindStep)) {
        fresh = nil
        editingID = nil
        draft = ""
        let parent = tree.node(created.id)?.parentID
        guard let change = tree.remove(created.id, now: now()) else {
            relayout()
            return
        }
        selectedID = parent
        relayout()
        if !replaceLast(created.step.id, nil) {
            record(MindStep(change: change))
        }
        enqueue(change)
        onChange()
    }

    // MARK: - Farbe, Einklappen, Löschen, Anordnen

    /// Setzt die Farbe des gewählten Knotens.
    ///
    /// - Parameter hex: Farbe als Hex-Text; `nil` übernimmt wieder die Farbe des Asts.
    func setColor(_ hex: String?) {
        guard let id = selectedID else {
            return
        }
        endEditing()
        commit(tree.setColor(hex, of: id, now: now()))
    }

    /// Klappt den gewählten Knoten ein oder aus.
    func toggleCollapsed() {
        guard let id = selectedID, let node = tree.node(id) else {
            return
        }
        endEditing()
        commit(tree.setCollapsed(!node.isCollapsed, of: id, now: now()))
    }

    /// Löscht den gewählten Knoten. Hat er Unterpunkte, wird erst gefragt (`deletionID`).
    func requestDelete() {
        guard let id = selectedID, id != tree.rootID else {
            return
        }
        endEditing()
        if tree.descendantCount(of: id) > 0, unreadableInks.isDisjoint(with: tree.subtreeIDs(of: id)) {
            deletionID = id
        } else {
            delete(id)
        }
    }

    /// Löscht den Knoten, für den gefragt wurde, samt seinen Unterpunkten.
    func confirmDelete() {
        guard let id = deletionID else {
            return
        }
        deletionID = nil
        delete(id)
    }

    /// Löscht einen Knoten samt Ast; gewählt ist danach sein Elternknoten.
    ///
    /// - Parameter id: Kennung des Knotens.
    func delete(_ id: UUID) {
        guard unreadableInks.isDisjoint(with: tree.subtreeIDs(of: id)) else {
            // Nicht Lesbares wird nie entfernt (SW-74).
            onError(Self.unreadableText)
            return
        }
        let parent = tree.node(id)?.parentID
        var removedInks: [UUID: MindStep.InkChange] = [:]
        for nodeID in tree.subtreeIDs(of: id) {
            if let drawing = inks[nodeID] {
                removedInks[nodeID] = MindStep.InkChange(before: drawing, after: nil)
            }
        }
        var removedImages: [UUID: MindStep.ImageChange] = [:]
        for nodeID in tree.subtreeIDs(of: id) {
            if let data = imageData[nodeID] {
                removedImages[nodeID] = MindStep.ImageChange(before: data, after: nil)
            }
        }
        guard let change = tree.remove(id, now: now()) else {
            return
        }
        for nodeID in removedInks.keys {
            setInkLocally(nil, of: nodeID)
        }
        // Die Datei des Bilds verschwindet in der Ablage mit dem Knoten; „Rückgängig“ schreibt sie aus dem Schritt zurück.
        for nodeID in removedImages.keys {
            setImageLocally(nil, of: nodeID)
        }
        selectedID = parent
        relayout()
        record(MindStep(change: change, inks: removedInks, images: removedImages))
        enqueue(change)
        onChange()
    }

    /// Ordnet die ganze Mindmap neu an: Von Hand gesetzte Lagen verfallen, das Thema bleibt an seinem Ort.
    func rearrangeAll() {
        endEditing()
        commit(tree.rearrange(now: now()))
    }

    /// Ordnet den Ast des gewählten Knotens neu an.
    func rearrangeBranch() {
        guard let id = selectedID else {
            return
        }
        endEditing()
        commit(tree.rearrange(id, now: now()))
    }

    // MARK: - Handschrift

    /// Öffnet das Schreibfeld für den gewählten Knoten – nicht, wenn sich seine abgelegte Handschrift hier nicht lesen lässt (SW-74).
    func openInkPad() {
        endEditing()
        guard let id = selectedID else {
            return
        }
        guard !unreadableInks.contains(id) else {
            onError(Self.unreadableText)
            return
        }
        inkPadID = id
    }

    /// Setzt die Handschrift eines Knotens.
    ///
    /// - Parameters:
    ///   - drawing: Zeichnung aus dem Schreibfeld; ohne Striche verliert der Knoten seine Handschrift.
    ///   - id: Kennung des Knotens.
    func setInk(_ drawing: PKDrawing, of id: UUID) {
        guard tree.node(id) != nil else {
            return
        }
        guard !unreadableInks.contains(id) else {
            // Nicht Lesbares wird nie überschrieben (SW-74).
            onError(Self.unreadableText)
            return
        }
        endEditing()
        let after = drawing.strokes.isEmpty ? nil : drawing
        let before = inks[id]
        guard before?.dataRepresentation() != after?.dataRepresentation() else {
            return
        }
        let size = after.map { MindVector(MindPainter.inkDisplaySize(for: $0.bounds.size)) }
        commit(tree.setInkSize(size, of: id, now: now()), inks: [id: MindStep.InkChange(before: before, after: after)])
    }

    // MARK: - Bild

    /// `true`, wenn der gewählte Knoten ein Bild trägt.
    var selectedHasImage: Bool {
        selectedID.map { imageData[$0] != nil } ?? false
    }

    /// Hält das Bild eines Knotens im Speicher fest, ohne zu schreiben.
    ///
    /// - Parameters:
    ///   - data: Bilddaten oder `nil` für „kein Bild“; unlesbare Daten gelten als kein Bild.
    ///   - id: Kennung des Knotens.
    private func setImageLocally(_ data: Data?, of id: UUID) {
        let image = data.flatMap { UIImage(data: $0) }
        images[id] = image
        imageData[id] = image == nil ? nil : data
    }

    /// Setzt oder entfernt das Bild eines Knotens – ein Schritt der Rückgängig-Folge.
    ///
    /// - Parameters:
    ///   - data: Bilddaten, schon verkleinert (JPEG); `nil` entfernt das Bild.
    ///   - id: Kennung des Knotens.
    func setImage(_ data: Data?, of id: UUID) {
        guard tree.node(id) != nil else {
            return
        }
        endEditing()
        let before = imageData[id]
        guard before != data else {
            return
        }
        commit(nil, images: [id: MindStep.ImageChange(before: before, after: data)])
    }

    /// Übernimmt ein in Fotos oder Dateien gewähltes Bild für den gewählten Knoten.
    ///
    /// Das Bild wird verkleinert (höchstens 512 Bildpunkte an der langen Seite) und nicht in Originalgröße abgelegt.
    ///
    /// - Parameter data: gewählte Bilddaten; `nil`, wenn sich das Gewählte nicht lesen ließ.
    func imagePicked(_ data: Data?) {
        guard let id = selectedID else {
            return
        }
        guard let data, let prepared = PickedImage.prepared(data, longestSide: PickedImage.nodeSide) else {
            onError(String(localized: "Diese Datei ist kein Bild, das Schreibwerk lesen kann."))
            return
        }
        setImage(prepared, of: id)
    }

    /// Entfernt das Bild des gewählten Knotens.
    func removeImage() {
        if let id = selectedID {
            setImage(nil, of: id)
        }
    }

    // MARK: - Verschieben und Umhängen

    /// Nimmt einen Knoten zum Verschieben auf.
    ///
    /// - Parameters:
    ///   - id: Kennung des Knotens.
    ///   - point: Ort des Fingers in Flächenkoordinaten.
    func beginDrag(_ id: UUID, at point: CGPoint) {
        guard let frame = layout.frames[id] else {
            return
        }
        endEditing()
        selectedID = id
        drag = Drag(id: id, moved: Set(tree.subtreeIDs(of: id)), grip: CGSize(width: point.x - frame.midX, height: point.y - frame.midY))
        version += 1
    }

    /// Der Finger hat sich bewegt: Der Knoten folgt samt Ast; liegt er über einem anderen Knoten, an den er sich hängen lässt, wird dieser das Ziel.
    ///
    /// - Parameter point: Ort des Fingers in Flächenkoordinaten.
    func dragMoved(to point: CGPoint) {
        guard var current = drag, let frame = layout.frames[current.id] else {
            return
        }
        current.translation = CGSize(width: point.x - current.grip.width - frame.midX, height: point.y - current.grip.height - frame.midY)
        let under = layout.node(at: point, excluding: current.moved)
        current.targetID = under.flatMap { tree.canReparent(current.id, under: $0) ? $0 : nil }
        drag = current
        version += 1
    }

    /// Der Finger hat losgelassen: Der Ast hängt am Ziel oder bleibt an der neuen Stelle liegen.
    func endDrag() {
        guard let current = drag, let frame = layout.frames[current.id] else {
            return
        }
        drag = nil
        let change: MindChange?
        if let target = current.targetID {
            change = tree.reparent(current.id, under: target, palette: MindPainter.branchPalette, now: now())
        } else {
            let center = CGPoint(x: frame.midX + current.translation.width, y: frame.midY + current.translation.height)
            change = tree.setPosition(layout.position(for: current.id, center: center, tree: tree), of: current.id, now: now())
        }
        if commit(change) == nil {
            version += 1
        }
    }

    /// Bricht das Verschieben ab; der Knoten kehrt an seinen Ort zurück.
    func cancelDrag() {
        guard drag != nil else {
            return
        }
        drag = nil
        version += 1
    }
}
