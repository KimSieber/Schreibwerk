//
//  MindSheetTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//
//  Zweck: Prüft die Knotenebene der Mindmap auf der Zeichenfläche:
//  Ansichten der Knoten, Verbindungen und Zähler, Berührungen (Tipp,
//  Verschieben, Umhängen), Tasten, Eingabefeld, die gemeinsame
//  Rückgängig-Folge mit der Handschrift und das Zusammenspiel mit der
//  Fläche (Ebenen, Bedienungshilfen, langer Druck, Ausschnitt).
//
//  Abhängigkeiten: Testing, Foundation, UIKit, PencilKit,
//  SchreibwerkKern, Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

/// Eine geöffnete Mindmap auf einer Zeichenfläche im Fenster.
@MainActor
struct MindStage {
    /// Mindmap in eigener Ablage.
    let fixture: MindFixture
    /// Zustand der Fläche.
    let board: BoardModel
    /// Zustand der Knoten.
    let mind: MindModel
    /// Zeichenfläche.
    let view: BoardCanvasView
    /// Knotenebene.
    let sheet: MindSheetView
    /// Aufzeichnung der Ereignisse der Fläche.
    let recorder: BoardRecorder
    /// Fenster; es muss für die Dauer des Tests gehalten werden.
    let window: UIWindow

    /// Öffnet eine neue Mindmap und legt ihre Knotenebene auf eine Zeichenfläche.
    ///
    /// Die Schritte der Knoten gehen – wie in der App – in die Rückgängig-Folge der Fläche.
    init() async throws {
        fixture = try await MindFixture()
        (board, mind) = try await fixture.open()
        (view, recorder, window) = BoardSupport.canvas()
        view.apply(ToolboxStore(defaults: Support.defaults()).state, isRulerOn: false, isReadOnly: false)
        view.attachMind(mind)
        mind.record = { [weak view] step in
            view?.recordMindStep(step)
        }
        mind.replaceLast = { [weak view] id, step in
            view?.replaceLastMindStep(id, with: step) ?? false
        }
        sheet = try #require(view.mindView)
    }

    /// Kennung des Themas.
    var root: UUID {
        fixture.boardID
    }

    /// Legt einen Knoten mit Text an und zeigt ihn.
    ///
    /// - Parameters:
    ///   - text: Text des Knotens.
    ///   - parent: Elternknoten.
    /// - Returns: Kennung des neuen Knotens.
    func add(_ text: String, under parent: UUID) throws -> UUID {
        let id = try fixture.add(text, under: parent, in: mind)
        sheet.refresh()
        return id
    }

    /// Mitte eines Knotens.
    ///
    /// - Parameter id: Kennung des Knotens.
    /// - Returns: Mitte in Flächenkoordinaten.
    func center(of id: UUID) throws -> CGPoint {
        try fixture.center(of: id, in: mind)
    }

    /// Tippt auf einen Ort der Fläche.
    ///
    /// - Parameter point: Ort in Flächenkoordinaten.
    /// - Returns: `true`, wenn die Knotenebene die Berührung annahm.
    @discardableResult
    func tap(_ point: CGPoint) -> Bool {
        let taken = sheet.touchBegan(at: point)
        if taken {
            sheet.touchEnded(at: point)
        }
        return taken
    }
}

@Suite("Mindmap: Knotenebene der Zeichenfläche")
@MainActor
struct MindSheetTests {
    @Test("Knoten, Verbindungen und Zähler erscheinen als Ansichten; Bedienungshilfen nennen Text, Zustand und Auswahl")
    func views() async throws {
        let stage = try await MindStage()
        defer { stage.window.isHidden = true }
        let sheet = stage.sheet, mind = stage.mind
        #expect(sheet.model === mind && sheet.nodeViews.count == 1 && sheet.links.isEmpty && sheet.badgeViews.isEmpty)
        let first = try stage.add("Strand", under: stage.root)
        let inner = try stage.add("", under: first)
        let third = try stage.add("", under: stage.root)
        mind.setInk(MindFixture.drawing(), of: third)
        mind.select(nil)
        sheet.refresh()
        #expect(sheet.nodeViews.count == 4 && sheet.links.count == 3)
        let frame = try #require(mind.frame(of: first))
        let nodeView = try #require(sheet.nodeViews[first])
        #expect(nodeView.frame == MindSheetView.viewFrame(for: frame) && nodeView.frame.width == frame.width + 2 * MindNodeView.margin)
        #expect(nodeView.nodeID == first && nodeView.accessibilityIdentifier == "mind.node" && nodeView.isAccessibilityElement)
        #expect(nodeView.accessibilityLabel == "Strand" && nodeView.accessibilityValue == nil && nodeView.accessibilityTraits == .button)
        #expect(sheet.nodeViews[inner]?.accessibilityLabel == MindPainter.placeholder)
        #expect(sheet.nodeViews[third]?.accessibilityLabel == String(localized: "Handschrift"))
        #expect(sheet.links[first]?.path != nil && sheet.links[stage.root] == nil)
        #expect(sheet.accessibleViews.map { ($0 as? MindNodeView)?.nodeID } == mind.layout.order)
        #expect(stage.view.accessibilityElements?.count == 1 + 4, "Zeichenfläche und Knoten")
        #expect(!sheet.point(inside: try stage.center(of: first), with: nil), "die Ebene selbst nimmt keine Berührung an")
        #expect(sheet.canBecomeFirstResponder)
        #expect(sheet.inputView != nil, "eine leere Eingabefläche: Bei gewähltem Knoten ruft kein Menü die Bildschirmtastatur")

        // Gezeichnet wird mit dem Zeichner der Mindmap: gefüllter Hauptast, Auswahl mit Rahmen in der Akzentfarbe.
        let plain = AssignmentSupport.image(size: nodeView.bounds.size) {
            nodeView.draw(nodeView.bounds)
        }
        #expect(AssignmentSupport.pixel(plain, x: Int(plain.size.width / 2), y: 9).alpha == 1)
        #expect(AssignmentSupport.pixel(plain, x: Int(plain.size.width / 2), y: 1).alpha == 0, "ohne Auswahl bleibt der Rand frei")
        mind.select(first)
        sheet.refresh()
        #expect(nodeView.accessibilityTraits == [.button, .selected] && nodeView.content.isSelected)
        let selected = AssignmentSupport.image(size: nodeView.bounds.size) {
            nodeView.draw(nodeView.bounds)
        }
        #expect(AssignmentSupport.pixel(selected, x: Int(selected.size.width / 2), y: 2).alpha > 0.5, "die Auswahl hat einen Rahmen")

        // Einklappen: Zähler neben dem Knoten, verborgene Knoten ohne Ansicht.
        mind.toggleCollapsed()
        sheet.refresh()
        #expect(sheet.nodeViews[inner] == nil && sheet.links[inner] == nil && sheet.badgeViews.count == 1)
        let badge = try #require(sheet.badgeViews[first])
        let center = MindPainter.badgeCenter(beside: frame, side: mind.layout.sides[first] ?? .right)
        #expect(badge.center == center && badge.count == 1 && badge.colorHex == MindPainter.branchPalette[0])
        #expect(nodeView.accessibilityValue == String(localized: "eingeklappt, \(String(1)) verborgen"))
        let drawn = AssignmentSupport.image(size: badge.bounds.size) {
            badge.draw(badge.bounds)
        }
        #expect(AssignmentSupport.pixel(drawn, x: 12, y: 4).alpha == 1)
        badge.show(count: 1, colorHex: MindPainter.branchPalette[0])
        mind.toggleCollapsed()
        sheet.refresh()
        #expect(sheet.badgeViews.isEmpty && sheet.nodeViews[inner] != nil)

        // Auflösung folgt der Zoomstufe; ohne neue Fassung des Modells wird nicht neu gezeigt.
        sheet.setContentScale(3)
        #expect(nodeView.contentScaleFactor == 3 && sheet.links[first]?.contentsScale == 3)
        nodeView.frame = .zero
        sheet.refresh()
        #expect(nodeView.frame == .zero)
        sheet.refresh(force: true)
        #expect(nodeView.frame == MindSheetView.viewFrame(for: frame))
        #expect(MindNodeView(coder: NSCoder()) == nil && MindBadgeView(coder: NSCoder()) == nil && MindSheetView(coder: NSCoder()) == nil)
        MindSheetView(frame: .zero).refresh()
        #expect(MindSheetView(frame: .zero).editingFrame == nil && MindSheetView(frame: .zero).accessibleViews.isEmpty)
    }

    @Test("Berührungen: Tipp wählt, der zweite Tipp öffnet das Eingabefeld; Ziehen verschiebt den Ast oder hängt ihn um")
    func touches() async throws {
        let stage = try await MindStage()
        defer { stage.window.isHidden = true }
        let sheet = stage.sheet, mind = stage.mind
        let first = try stage.add("Strand", under: stage.root)
        let inner = try stage.add("Sand", under: first)
        let second = try stage.add("Berge", under: stage.root)
        mind.select(nil)
        sheet.refresh()
        let empty = CGPoint(x: 0, y: 3000)
        #expect(!stage.tap(empty) && !sheet.lastTouchHit)
        #expect(!sheet.touchMoved(to: empty, zoom: 1))
        sheet.touchEnded(at: empty)
        #expect(mind.selectedID == nil)
        #expect(!MindSheetView(frame: .zero).touchBegan(at: .zero))

        let place = try stage.center(of: first)
        #expect(stage.tap(place) && sheet.lastTouchHit && mind.selectedID == first && sheet.editor == nil)
        #expect(sheet.isFirstResponder, "bei gewähltem Knoten nimmt die Ebene Tasten an")
        #expect(stage.tap(place) && mind.editingID == first)
        let editor = try #require(sheet.editor)
        #expect(editor.frame == mind.frame(of: first) && editor.text == "Strand" && editor.accessibilityIdentifier == "mind.editor")
        #expect(editor.isFirstResponder && sheet.editingFrame == editor.frame)
        #expect(sheet.nodeViews[first]?.content.showsText == false, "beim Tippen zeigt das Eingabefeld den Text")
        #expect(sheet.point(inside: place, with: nil), "im Eingabefeld nimmt die Ebene Berührungen an")
        #expect(sheet.accessibleViews.last === editor)
        #expect(!sheet.touchBegan(at: place) && sheet.lastTouchHit, "eine Berührung im Eingabefeld gehört dem Feld")

        // Tippen lässt den Knoten wachsen; eine Berührung daneben schließt die Eingabe ab – und sonst nichts: Der Knoten bleibt gewählt.
        let narrow = editor.frame.width
        editor.text = "Strand und Meer und Wind"
        sheet.textViewDidChange(editor)
        #expect(editor.frame.width > narrow && editor.frame == mind.frame(of: first))
        #expect(sheet.touchBegan(at: empty) && sheet.lastTouchHit, "die Berührung gehört der Ebene: Sie zeichnet nicht")
        #expect(!sheet.touchMoved(to: CGPoint(x: empty.x + 60, y: empty.y), zoom: 1))
        sheet.touchEnded(at: empty)
        #expect(sheet.editor == nil && mind.tree.node(first)?.text == "Strand und Meer und Wind" && mind.selectedID == first)
        #expect(sheet.nodeViews[first]?.content.showsText == true)
        #expect(!stage.tap(empty) && !sheet.lastTouchHit, "ohne laufende Eingabe gehört die Berührung daneben der Fläche")

        // Eine Berührung auf einem Textfeld oder Bild beendet die Eingabe und zählt nicht als Treffer.
        stage.tap(try stage.center(of: first))
        stage.tap(try stage.center(of: first))
        #expect(sheet.editor != nil)
        sheet.touchMissed()
        #expect(sheet.editor == nil && !sheet.lastTouchHit)
        sheet.touchMissed()

        // Ziehen: unter der Schwelle noch nicht, darüber folgt der Ast; Abbrechen stellt zurück.
        let start = try stage.center(of: first)
        let innerStart = try stage.center(of: inner)
        #expect(sheet.touchBegan(at: start))
        #expect(!sheet.touchMoved(to: CGPoint(x: start.x + 3, y: start.y), zoom: 1) && mind.drag == nil)
        #expect(sheet.touchMoved(to: CGPoint(x: start.x + 3, y: start.y), zoom: 4), "die Schwelle gilt in Bildschirmpunkten")
        #expect(sheet.touchMoved(to: CGPoint(x: start.x + 40, y: start.y + 300), zoom: 1))
        #expect(sheet.nodeViews[first]?.frame == MindSheetView.viewFrame(for: try #require(mind.frame(of: first))))
        #expect(try stage.center(of: inner) == CGPoint(x: innerStart.x + 40, y: innerStart.y + 300))
        sheet.touchCancelled()
        #expect(try stage.center(of: first) == start)
        #expect(mind.drag == nil)
        #expect(sheet.touchBegan(at: start))
        #expect(sheet.touchMoved(to: CGPoint(x: start.x + 40, y: start.y + 300), zoom: 1))
        sheet.touchEnded(at: CGPoint(x: start.x + 60, y: start.y + 320))
        #expect(try stage.center(of: first) == CGPoint(x: start.x + 60, y: start.y + 320))
        #expect(mind.tree.node(first)?.position != nil)

        // Umhängen: Das Ziel ist hervorgehoben; nach dem Loslassen hängt der Knoten dort.
        let target = try stage.center(of: second)
        #expect(sheet.touchBegan(at: try stage.center(of: inner)))
        #expect(sheet.touchMoved(to: target, zoom: 1))
        #expect(sheet.nodeViews[second]?.content.isTarget == true)
        let highlighted = try #require(sheet.nodeViews[second])
        let image = AssignmentSupport.image(size: highlighted.bounds.size) {
            highlighted.draw(highlighted.bounds)
        }
        #expect(AssignmentSupport.pixel(image, x: Int(image.size.width / 2), y: 2).alpha > 0.5, "das Ziel hat einen Rahmen")
        #expect(sheet.subviews.last === sheet.nodeViews[inner], "der gezogene Knoten liegt über den anderen")
        sheet.touchEnded(at: target)
        #expect(mind.tree.node(inner)?.parentID == second && sheet.nodeViews[second]?.content.isTarget == false)

        // Zähler: Ein Tipp klappt aus.
        mind.select(second)
        mind.toggleCollapsed()
        sheet.refresh()
        let badge = try #require(sheet.badgeViews[second])
        #expect(stage.tap(badge.center) && sheet.badgeViews.isEmpty && mind.selectedID == second)
    }

    @Test("Tasten: Tabulator legt einen Unterpunkt an, die Eingabetaste einen Nachbarpunkt, die Löschtaste löscht – im Eingabefeld und bei gewähltem Knoten")
    func keys() async throws {
        let stage = try await MindStage()
        defer { stage.window.isHidden = true }
        let sheet = stage.sheet, mind = stage.mind
        #expect(sheet.keyCommands == nil, "ohne Auswahl keine Tasten")
        sheet.tabKey()
        sheet.returnKey()
        sheet.deleteKey()
        #expect(mind.tree.nodes.count == 1)

        mind.select(stage.root)
        sheet.refresh()
        #expect(sheet.keyCommands?.map(\.input) == ["\t", "\r", "\u{8}", UIKeyCommand.inputDelete])
        sheet.tabKey()
        let first = try #require(mind.editingID)
        var editor = try #require(sheet.editor)
        #expect(sheet.keyCommands == nil && editor.isFirstResponder && editor.text.isEmpty)
        #expect(editor.keyCommands?.map(\.input) == ["\t"])
        #expect(sheet.textView(editor, shouldChangeTextIn: NSRange(location: 0, length: 0), replacementText: "S"))
        editor.text = "Strand"
        sheet.textViewDidChange(editor)

        // Eingabetaste im Feld: Nachbarpunkt; das Feld wechselt zum neuen Knoten.
        #expect(!sheet.textView(editor, shouldChangeTextIn: NSRange(location: 6, length: 0), replacementText: "\n"))
        let second = try #require(mind.editingID)
        #expect(second != first && mind.tree.node(first)?.text == "Strand" && mind.tree.node(second)?.parentID == stage.root)
        editor = try #require(sheet.editor)
        #expect(editor.frame == mind.frame(of: second) && editor.text.isEmpty)
        editor.text = "Berge"
        sheet.textViewDidChange(editor)
        // Tabulator im Feld: Unterpunkt – als Zeichen und als Taste einer angeschlossenen Tastatur.
        #expect(!sheet.textView(editor, shouldChangeTextIn: NSRange(location: 5, length: 0), replacementText: "\t"))
        let third = try #require(mind.editingID)
        #expect(mind.tree.node(third)?.parentID == second)
        editor = try #require(sheet.editor)
        editor.text = "Gipfel"
        sheet.textViewDidChange(editor)
        editor.tabKey()
        let fourth = try #require(mind.editingID)
        #expect(mind.tree.node(fourth)?.parentID == third && mind.tree.node(third)?.text == "Gipfel")
        // Eingabetaste im leeren neuen Knoten: Die Reihe endet, der Knoten verschwindet.
        editor = try #require(sheet.editor)
        #expect(!sheet.textView(editor, shouldChangeTextIn: NSRange(location: 0, length: 0), replacementText: "\n"))
        #expect(mind.tree.node(fourth) == nil && sheet.editor == nil && mind.selectedID == third)
        #expect(sheet.isFirstResponder)

        // Die Tastatur schließt sich: Der Text gilt. Ein fremdes Feld zählt nicht.
        stage.tap(try stage.center(of: third))
        editor = try #require(sheet.editor)
        editor.text = "Gipfelkreuz"
        sheet.textViewDidChange(editor)
        sheet.textViewDidEndEditing(UITextView())
        #expect(mind.editingID == third)
        sheet.textViewDidEndEditing(editor)
        #expect(mind.editingID == nil && mind.tree.node(third)?.text == "Gipfelkreuz" && sheet.editor == nil)

        // Bei gewähltem Knoten: Eingabetaste = Nachbarpunkt, Löschtaste = löschen (mit Rückfrage bei Unterpunkten).
        mind.select(third)
        sheet.refresh()
        sheet.returnKey()
        let sibling = try #require(mind.editingID)
        #expect(mind.tree.childIDs(of: second) == [third, sibling] && sheet.editor != nil)
        mind.endEditing()
        mind.select(third)
        sheet.refresh()
        #expect(sheet.editor == nil)
        sheet.deleteKey()
        #expect(mind.tree.node(third) == nil && sheet.nodeViews[third] == nil && mind.selectedID == second)
        sheet.deleteKey()
        #expect(mind.deletionID == second && mind.tree.node(second) != nil)
        mind.confirmDelete()
        sheet.refresh()
        #expect(sheet.nodeViews.count == 2)
        mind.select(nil)
        sheet.refresh()
        #expect(!sheet.isFirstResponder, "ohne Auswahl gibt die Ebene die Tasten ab")
    }

    @Test("Der Erkenner auf der Fläche nimmt nur Berührungen auf Knoten an und geht allen anderen Gesten vor")
    func recognizer() async throws {
        let stage = try await MindStage()
        defer { stage.window.isHidden = true }
        let sheet = stage.sheet
        let found = stage.view.canvas.gestureRecognizers?.compactMap { $0 as? MindTouchRecognizer }.first
        let recognizer = try #require(found)
        #expect(recognizer.sheet === sheet && recognizer.cancelsTouchesInView && recognizer.delegate === recognizer)
        #expect(recognizer.zoom() == stage.view.canvas.zoomScale)
        let pan = UIPanGestureRecognizer()
        let observer = TouchObserver(target: nil, action: nil)
        #expect(recognizer.gestureRecognizer(recognizer, shouldBeRequiredToFailBy: pan))
        #expect(!recognizer.gestureRecognizer(recognizer, shouldBeRequiredToFailBy: observer))
        #expect(recognizer.gestureRecognizer(recognizer, shouldRecognizeSimultaneouslyWith: observer))
        #expect(!recognizer.gestureRecognizer(recognizer, shouldRecognizeSimultaneouslyWith: pan))

        // Ohne Berührung, mit mehreren Fingern oder auf einem Textfeld gibt der Erkenner sofort frei.
        // (Den Zustand eines Erkenners setzt das System nur, während es ihm Berührungen zustellt; geprüft wird hier die Wirkung.)
        let free = MindTouchRecognizer(sheet: sheet)
        #expect(free.zoom() == 1 && !free.isForeign(UITouch()))
        stage.mind.select(stage.root)
        sheet.refresh()
        free.touchesBegan([], with: UIEvent())
        free.reset()
        free.touchesBegan([UITouch(), UITouch()], with: UIEvent())
        free.reset()
        #expect(stage.mind.selectedID == stage.root && stage.mind.drag == nil, "ohne Berührung und mit zwei Fingern geschieht an den Knoten nichts")
        stage.mind.beginEditing(stage.root)
        sheet.refresh()
        free.isForeign = { _ in true }
        free.touchesBegan([UITouch()], with: UIEvent())
        #expect(stage.mind.editingID == nil && !sheet.lastTouchHit, "eine Berührung auf einem Textfeld beendet nur die Eingabe")
        free.reset()
        free.touchesMoved([UITouch()], with: UIEvent())
        free.touchesEnded([UITouch()], with: UIEvent())
        free.touchesCancelled([], with: UIEvent())
        free.reset()
        #expect(stage.mind.selectedID == stage.root && stage.mind.drag == nil)
        let orphan = MindTouchRecognizer(sheet: MindSheetView(frame: .zero))
        orphan.touchesBegan([UITouch()], with: UIEvent())
        orphan.touchesCancelled([UITouch()], with: UIEvent())
        #expect(orphan.sheet == nil, "die Ebene hält der Erkenner nicht fest")

        // Textfelder und Bilder im Bearbeitungsmodus gehören nicht den Knoten.
        let text = PageElement.text(frame: PageFrame(x: 400, y: 400, width: 200, height: 60), text: "Notiz")
        stage.view.showElements([text], images: [:])
        let elementView = try #require(stage.view.elementsView.subviews.first)
        #expect(!stage.view.belongsToElement(elementView), "beim Schreiben liegen die Elemente unter der Handschrift")
        var state = ToolboxStore(defaults: Support.defaults()).state
        state.select(.elements)
        stage.view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(stage.view.belongsToElement(elementView))
        #expect(!stage.view.belongsToElement(stage.view.elementsView) && !stage.view.belongsToElement(nil) && !stage.view.belongsToElement(sheet))
        let order = stage.view.canvas.subviews
        #expect(try #require(order.firstIndex(of: stage.view.elementsView)) > (try #require(order.firstIndex(of: sheet))), "im Bearbeitungsmodus liegen die Elemente über den Knoten")
        state.select(.pen)
        stage.view.apply(state, isRulerOn: false, isReadOnly: false)
        let back = stage.view.canvas.subviews
        #expect(try #require(back.firstIndex(of: stage.view.elementsView)) < (try #require(back.firstIndex(of: sheet))), "sonst liegen die Knoten über Handschrift und Elementen")
    }

    @Test("Eine Rückgängig-Folge für Knoten und Handschrift; der Text eines neuen Knotens gehört zum Schritt des Anlegens")
    func history() async throws {
        let stage = try await MindStage()
        defer { stage.window.isHidden = true }
        let sheet = stage.sheet, mind = stage.mind, view = stage.view
        view.attachMind(mind)
        #expect(view.mindView === sheet, "die Ebene wird nur einmal angelegt")
        #expect(!view.canUndo)

        let first = try stage.add("Strand", under: stage.root)
        #expect(view.history.undoSteps.count == 1, "Anlegen und Text sind ein Schritt")
        view.setStrokesAsUserChange([BoardSupport.stroke(x: 600, y: 600)])
        let second = try #require(mind.addChild(of: stage.root))
        view.setStrokesAsUserChange([BoardSupport.stroke(x: 600, y: 600), BoardSupport.stroke(x: 600, y: 700, created: 1)])
        mind.updateDraft("Berge")
        mind.endEditing()
        sheet.refresh()
        #expect(view.history.undoSteps.count == 5, "nach einem Strich dazwischen ist der Text ein eigener Schritt")
        #expect(!view.replaceLastMindStep(UUID(), with: nil))

        view.undo()
        #expect(mind.tree.node(second)?.text.isEmpty == true && sheet.nodeViews[second] != nil)
        view.undo()
        #expect(view.canvas.drawing.strokes.count == 1 && mind.tree.node(second) != nil)
        view.undo()
        #expect(mind.tree.node(second) == nil && sheet.nodeViews[second] == nil)
        view.undo()
        #expect(view.canvas.drawing.strokes.isEmpty && mind.tree.node(first) != nil)
        view.undo()
        #expect(mind.tree.nodes.count == 1 && sheet.nodeViews.count == 1 && !view.canUndo)
        view.undo()

        view.redo()
        #expect(mind.tree.node(first)?.text == "Strand" && sheet.nodeViews[first] != nil)
        view.redo()
        view.redo()
        view.redo()
        view.redo()
        #expect(mind.tree.node(second)?.text == "Berge" && view.canvas.drawing.strokes.count == 2 && !view.canRedo)
        view.redo()
        await stage.board.flush()
        let stored = try await stage.fixture.storedTree()
        #expect(stored.nodes.count == 3 && stored.node(second)?.text == "Berge")

        // Über die Rückgängig-Verwaltung des Systems (Tastatur, Schütteln) läuft dieselbe Folge.
        view.canvas.undoManager?.undo()
        #expect(mind.tree.node(second)?.text.isEmpty == true)
        view.canvas.undoManager?.redo()
        #expect(mind.tree.node(second)?.text == "Berge")
    }

    @Test("Zusammenspiel mit der Fläche: kein langer Druck auf Knoten, die Ebene folgt dem Zoom, ein neu gewählter Knoten kommt in den Ausschnitt")
    func canvas() async throws {
        let stage = try await MindStage()
        defer { stage.window.isHidden = true }
        let sheet = stage.sheet, mind = stage.mind, view = stage.view
        let first = try stage.add("Strand", under: stage.root)
        mind.select(nil)
        sheet.refresh()
        let onNode = BoardSupport.contentPoint(try stage.center(of: first), in: view)
        #expect(!view.canLongPress(at: onNode), "auf einem Knoten öffnet sich die Stiftpalette nicht")
        #expect(view.canLongPress(at: BoardSupport.contentPoint(CGPoint(x: 0, y: 300), in: view)))

        view.show(BoardCamera(center: .zero, zoom: 2), animated: false)
        view.layoutIfNeeded()
        #expect(sheet.transform == CGAffineTransform(scaleX: 2, y: 2))
        let shown = view.viewRect(forBoardRect: try #require(mind.frame(of: first)))
        let converted = sheet.convert(try #require(mind.frame(of: first)), to: view)
        #expect(abs(shown.minX - converted.minX) < 0.5 && abs(shown.width - converted.width) < 0.5, "Flächenkoordinaten gelten in der Ebene")
        #expect(sheet.nodeViews[first]?.contentScaleFactor ?? 0 >= 2)

        // Ein weit entfernter Knoten kommt beim Wählen und beim Tippen in den Ausschnitt.
        mind.beginDrag(first, at: try stage.center(of: first))
        mind.dragMoved(to: CGPoint(x: 5000, y: 4000))
        mind.endDrag()
        mind.select(nil)
        sheet.refresh()
        view.show(BoardCamera(center: .zero, zoom: 1), animated: false)
        #expect(!view.visibleRect.contains(try stage.center(of: first)))
        mind.select(first)
        sheet.refresh()
        #expect(view.visibleRect.contains(try #require(mind.frame(of: first))))
        view.show(BoardCamera(center: .zero, zoom: 1), animated: false)
        sheet.refresh(force: true)
        #expect(!view.visibleRect.contains(try stage.center(of: first)), "derselbe Knoten holt den Ausschnitt nicht noch einmal")
        mind.beginEditing(first)
        sheet.refresh()
        #expect(view.visibleRect.contains(try #require(mind.frame(of: first))))
        view.show(BoardCamera(center: .zero, zoom: 1), animated: false)
        view.setNeedsLayout()
        view.bounds.size.width -= 100
        view.layoutIfNeeded()
        #expect(view.visibleRect.contains(try stage.center(of: first)), "ändert sich die Größe (Tastatur), bleibt der getippte Knoten zu sehen")
        mind.endEditing()
        sheet.refresh()
    }

    @Test("Der Vermittler der Ansicht verbindet Knoten und Rückgängig-Folge; ein Tipp neben die Knoten hebt die Auswahl auf")
    func coordinator() async throws {
        let fixture = try await MindFixture()
        let model = BoardModel(boardID: fixture.boardID, service: fixture.service, defaults: fixture.defaults, now: fixture.clock.next)
        await model.open()
        let mind = try #require(model.mind)
        let proxy = CanvasProxy()
        let coordinator = BoardCanvas.Coordinator(model: model, toolbox: ToolboxStore(defaults: Support.defaults()), proxy: proxy)
        let view = BoardCanvasView(frame: .zero)
        view.delegate = coordinator
        proxy.surface = view
        coordinator.connect(view)
        let window = Support.host(view)
        defer { window.isHidden = true }
        view.layoutIfNeeded()
        view.attachMind(mind)
        coordinator.connect(mind, to: view)
        let sheet = try #require(view.mindView)

        let first = try #require(mind.addChild(of: fixture.boardID))
        mind.updateDraft("Strand")
        mind.endEditing()
        sheet.refresh()
        #expect(view.history.undoSteps.count == 1 && proxy.canUndo)
        proxy.undo()
        #expect(mind.tree.node(first) == nil && proxy.canRedo)
        proxy.redo()
        #expect(mind.tree.node(first)?.text == "Strand")

        // Tipp auf einen Knoten: Die Auswahl bleibt. Tipp daneben: Sie ist aufgehoben.
        let place = try fixture.center(of: first, in: mind)
        _ = sheet.touchBegan(at: place)
        sheet.touchEnded(at: place)
        coordinator.boardCanvasDidTap(view)
        #expect(mind.selectedID == first)

        // Der Tipp, der die Farbwahl schließt, lässt die Auswahl stehen – auch kurz nach dem Schließen.
        mind.setColorShown(true, at: 100)
        #expect(mind.isColorShown && mind.isClosingColorChoice(at: 500))
        mind.setColorShown(false, at: 100)
        #expect(!mind.isColorShown)
        #expect(mind.isClosingColorChoice(at: 100.3) && !mind.isClosingColorChoice(at: 101))
        mind.setColorShown(true)
        _ = sheet.touchBegan(at: CGPoint(x: 0, y: 3000))
        mind.setColorShown(false)
        coordinator.boardCanvasDidTap(view)
        #expect(mind.selectedID == first)
        try await Task.sleep(for: .milliseconds(Int(MindModel.colorCloseGrace * 1000) + 200))

        _ = sheet.touchBegan(at: CGPoint(x: 0, y: 3000))
        coordinator.boardCanvasDidTap(view)
        #expect(mind.selectedID == nil && sheet.nodeViews[first]?.content.isSelected == false)
        await model.close()
    }
}
