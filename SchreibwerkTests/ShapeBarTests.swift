//
//  ShapeBarTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.8, SW-61)
//
//  Zweck: Tests zu Formen mit Füllung in der App: einfügen per Tipp auf
//  Blatt und Fläche, Griffe, Leiste, gemerktes Aussehen, Reihenfolge,
//  Rückgängig und Wiederholen, Zeichnen in Vorschau und PDF, Speichern und
//  Abgleich.
//
//  Abhängigkeiten: Testing, PDFKit, PencilKit, SwiftUI, SchreibwerkKern,
//  Schreibwerk.
//

import PDFKit
import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

/// Tests zu Formen mit Füllung.
@Suite("Formen mit Füllung auf Blatt und Fläche", .serialized)
struct ShapeBarTests {
    /// Aussehen für die Tests: kräftige blaue Füllung, schwarze Linie.
    private let style = ShapeLook(outline: .rectangle, fillHex: "#0000FF", fillOpacity: 1, lineHex: "#000000", lineWidth: 6)

    @Test("Neue Formen: 25 % in der Farbe des Stifts mit mittlerer Linie; danach die zuletzt benutzten Werte")
    func memory() {
        let defaults = Support.defaults()
        let first = ShapeMemory.style(.ellipse, penHex: "#E24B4A", defaults: defaults)
        #expect(first.outline == .ellipse && first.fillHex == "#E24B4A" && first.lineHex == "#E24B4A" && first.fillOpacity == 0.25 && first.lineWidth == 3)
        ShapeMemory.remember(style, defaults: defaults)
        let next = ShapeMemory.style(.ellipse, penHex: "#E24B4A", defaults: defaults)
        #expect(next.outline == .ellipse && next.fillHex == "#0000FF" && next.fillOpacity == 1 && next.lineWidth == 6)
        let names = ShapeLook.lineWidths.map { ShapeBar.lineName($0) }
        #expect(Set(names).count == names.count)
        #expect(ShapeLook.Outline.allCases.allSatisfy { !$0.displayName.isEmpty && UIImage(systemName: $0.systemImage) != nil })
    }

    @Test("Blatt: Ein Tipp setzt die Form, gewählt und mit acht Griffen; ändern, duplizieren, löschen – je ein Schritt für „Rückgängig“")
    func page() throws {
        let stage = SelectionStage(tool: .pen)
        defer { stage.window.isHidden = true }
        let view = stage.view, elements = stage.view.elementsView, proxy = CanvasProxy()
        proxy.beginPlacing(style) {}
        #expect(proxy.placing == nil, "ohne Fläche wartet nichts")
        proxy.view = view
        var placed = 0
        proxy.beginPlacing(style) { placed += 1 }
        #expect(proxy.placing == .shape)
        proxy.cancelPlacing()
        #expect(proxy.placing == nil && placed == 0 && elements.elements.isEmpty)

        proxy.beginPlacing(style) { placed += 1 }
        view.track(.began, at: stage.content(CGPoint(x: 300, y: 500)), time: 20)
        view.track(.ended, at: stage.content(CGPoint(x: 300, y: 500)), time: 20.1)
        let shape = try #require(elements.elements.first)
        #expect(placed == 1 && proxy.placing == nil && shape.kind == .shape && elements.selectedID == shape.id)
        #expect(abs(shape.frame.cgRect.midX - 300) < 1 && abs(shape.frame.cgRect.midY - 500) < 1)
        #expect(stage.strokes.count == 3, "eine Form ist keine Handschrift")
        let item = try #require(elements.itemView(for: shape.id))
        item.layoutIfNeeded()
        #expect(item.shapeHandles.values.filter { !$0.isHidden }.count == 8 && item.deleteButton.isHidden && item.resizeHandle.isHidden)
        #expect(elements.accessibleViews.count == 9)
        // Ein Griff ist auch knapp daneben zu fassen, auch außerhalb des Rahmens.
        let corner = CGPoint(x: item.bounds.maxX + 12, y: item.bounds.maxY + 12)
        #expect(item.point(inside: corner, with: nil) && item.hitTest(corner, with: nil) === item.shapeHandles[.bottomRight])
        // An einer kleinen Form liegen die Griffe dicht: Es zählt der nächste.
        let full = item.frame
        item.frame.size = CGSize(width: 12, height: 12)
        item.layoutIfNeeded()
        #expect(item.hitTest(CGPoint(x: 11, y: 10), with: nil) === item.shapeHandles[.bottomRight])
        #expect(item.hitTest(CGPoint(x: 1, y: 2), with: nil) === item.shapeHandles[.topLeft])
        item.frame = full
        item.layoutIfNeeded()
        #expect(ShapeContentView(coder: NSCoder()) == nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))

        // Rechter Griff: nur die Breite. Unten links: beides, die Gegenseite bleibt stehen.
        elements.dragHandle(.right, of: shape.id, translation: .zero, state: .began)
        elements.dragHandle(.right, of: shape.id, translation: CGPoint(x: 40, y: 30), state: .ended)
        #expect(abs(elements.elements[0].frame.width - shape.frame.width - 40) < 0.01 && abs(elements.elements[0].frame.height - shape.frame.height) < 0.01)
        elements.dragHandle(.right, of: UUID(), translation: .zero, state: .began)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        proxy.updateSelectedElement { $0.shape?.fillOpacity = 0.5 }
        #expect(item.shapeView?.style.fillOpacity == 0.5)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        proxy.duplicateSelectedShape()
        #expect(elements.elements.count == 2 && elements.selectedID == elements.elements[1].id, "die Kopie liegt oben und ist gewählt")
        #expect(elements.elements[1].frame.x == elements.elements[0].frame.x + 20)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        elements.delete(try #require(elements.selectedID))
        #expect(elements.elements.count == 1)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))

        // Zurück und wieder vor.
        proxy.refresh()
        #expect(proxy.canUndo)
        proxy.undo()
        #expect(elements.elements.count == 2, "das Löschen")
        proxy.undo()
        #expect(elements.elements.count == 1, "das Duplizieren")
        proxy.undo()
        #expect(elements.elements[0].shape?.fillOpacity == 1)
        proxy.undo()
        #expect(elements.elements == [shape], "die Größe")
        proxy.undo()
        #expect(elements.elements.isEmpty && !view.canUndo, "das Einfügen")
        for _ in 0..<5 {
            proxy.redo()
        }
        #expect(elements.elements.count == 1 && elements.elements[0].shape?.fillOpacity == 0.5 && !view.canRedo)
        #expect(abs(elements.elements[0].frame.width - shape.frame.width - 40) < 0.01)
    }

    @Test("Reihenfolge und Bedienung: unter Textfeldern und Bildern; der Stift schreibt und drückt darüber wie auf freiem Papier")
    func layers() throws {
        let stage = SelectionStage(tool: .pen)
        defer { stage.window.isHidden = true }
        let view = stage.view, elements = stage.view.elementsView
        let text = PageElement.text(frame: PageFrame(x: 250, y: 480, width: 120, height: 40), text: "Text")
        elements.add(text, image: nil, editing: false)
        elements.addShape(style, at: CGPoint(x: 300, y: 500))
        elements.addShape(style, at: CGPoint(x: 310, y: 510))
        let ids = elements.elements.map(\.id)
        #expect(elements.elements.map(\.kind) == [.shape, .shape, .text])
        #expect(try #require(elements.elements[1].shape).createdAt > (try #require(elements.elements[0].shape)).createdAt, "die neuere liegt oben")
        elements.tap(at: CGPoint(x: 300, y: 500))
        #expect(elements.selectedID == text.id, "das Textfeld liegt über den Formen")
        elements.tap(at: CGPoint(x: 5, y: 5))
        let order = elements.subviews.compactMap { ($0 as? ElementItemView)?.elementID }
        #expect(order == ids, "ohne Auswahl liegt alles an seinem Platz")
        elements.delete(text.id)
        #expect(view.canLongPress(at: stage.content(CGPoint(x: 300, y: 500))))
        // Am Rand rückt eine Form ganz auf das Blatt.
        elements.addShape(style, at: .zero)
        #expect(elements.elements.last?.frame.x == 0 && elements.elements.last?.frame.y == 0)
        elements.select(nil)
        elements.duplicateSelectedShape()
        #expect(elements.elements.count == 3)
    }

    @Test("Whiteboard: einfügen an der getippten Stelle, Rückgängig und Wiederholen in der Folge der Fläche")
    func board() throws {
        let (view, recorder, window) = BoardSupport.canvas()
        defer { window.isHidden = true }
        view.show(BoardCamera(center: CGPoint(x: 4_000, y: -3_000), zoom: 1), animated: false)
        let proxy = CanvasProxy()
        proxy.surface = view
        proxy.beginPlacing(style) {}
        let spot = view.elementsView.convert(CGPoint(x: 4_050, y: -2_950), to: view.canvas)
        view.selection.tap(at: spot)
        let shape = try #require(recorder.elements.first)
        #expect(abs(shape.frame.cgRect.midX - 4_050) < 1 && abs(shape.frame.cgRect.midY + 2_950) < 1)
        proxy.updateSelectedElement { $0.shape?.setLine(nil) }
        #expect(recorder.elements.first?.shape?.lineHex == nil)
        proxy.undo()
        #expect(recorder.elements.first?.shape?.lineHex != nil)
        proxy.undo()
        #expect(recorder.elements.isEmpty && !view.canUndo)
        proxy.redo()
        proxy.redo()
        #expect(recorder.elements.first?.shape?.lineHex == nil && !view.canRedo)
        proxy.beginPlacing(style) {}
        proxy.cancelPlacing()
        #expect(proxy.placing == nil)
    }

    @Test("Zeichnen: Füllung und Linie im Bild, unter der Handschrift, im PDF als Vektor")
    func rendering() throws {
        var page = PageMetadata(paper: PaperSettings(style: .blank, format: .a4Portrait), createdAt: Date(), modifiedAt: Date())
        var ellipse = style
        ellipse.outline = .ellipse
        page.elements = [
            .shape(frame: PageFrame(x: 100, y: 100, width: 200, height: 100), style: style),
            .shape(frame: PageFrame(x: 100, y: 300, width: 200, height: 100), style: ellipse),
        ]
        let ink = PKDrawing(strokes: [Support.stroke([CGPoint(x: 150, y: 150), CGPoint(x: 250, y: 150)])])
        let input = PageRenderInput(page: page, drawing: ink)
        let image = PageRenderer.image(input, width: 595)
        let picture = try #require(image.cgImage)
        /// Farbe eines Punkts der Seite.
        ///
        /// - Parameters:
        ///   - x: Punkt von links.
        ///   - y: Punkt von oben.
        /// - Returns: Rot, Grün und Blau von 0 bis 255.
        func color(_ x: Int, _ y: Int) -> [UInt8] {
            var bytes = [UInt8](repeating: 0, count: 4)
            let scale = CGFloat(picture.width) / 595
            let one = picture.cropping(to: CGRect(x: CGFloat(x) * scale, y: CGFloat(y) * scale, width: 1, height: 1))
            let context = CGContext(
                data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
            one.map { context?.draw($0, in: CGRect(x: 0, y: 0, width: 1, height: 1)) }
            return Array(bytes.prefix(3))
        }
        #expect(color(120, 180)[2] > 200 && color(120, 180)[0] < 60, "Füllung")
        #expect(color(102, 150).allSatisfy { $0 < 60 }, "Linie am Rand, innerhalb des Rahmens")
        #expect(color(90, 150).allSatisfy { $0 > 240 }, "neben der Form ist Papier")
        #expect(color(104, 304).allSatisfy { $0 > 240 } && color(200, 350)[2] > 200, "die Ecke einer Ellipse ist frei")

        let pdf = PDFExporter.data(for: [input])
        #expect(PDFDocument(data: pdf)?.pageCount == 1)
        page.elements = []
        let without = PDFExporter.data(for: [PageRenderInput(page: page, drawing: nil)])
        let onlyShapes = PDFExporter.data(for: [PageRenderInput(page: input.page, drawing: nil)])
        // Zwei Pfade, kein Bild: Die Datei wächst kaum und nennt keines.
        #expect(onlyShapes.count - without.count < 6_000, "\(onlyShapes.count - without.count) Byte")
        #expect(!String(decoding: onlyShapes, as: UTF8.self).contains("/Subtype /Image"))
    }

    @Test("Speichern und Abgleich: eigene Datei; die Form eines anderen Geräts kommt hinzu, die eigene bleibt")
    func syncing() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model, store = fixture.store, id = fixture.note.id, page = fixture.note.pageIDs[0]
        await model.open()
        let own = PageElement.shape(frame: PageFrame(x: 10, y: 10, width: 80, height: 50), style: style.inserted(at: Date(timeIntervalSince1970: 1_790_000_000)))
        model.updateElements([own])
        await model.flush()
        #expect(try store.loadPage(noteID: id, pageID: page).elements == [own])
        // Ein anderes Gerät fügt eine Form ein.
        let foreign = PageElement.shape(frame: PageFrame(x: 200, y: 10, width: 80, height: 50), style: style.inserted(at: Date(timeIntervalSince1970: 1_790_000_100)))
        let other = LibraryStore(root: store.paths.root)
        var remote = try other.loadPage(noteID: id, pageID: page)
        remote.elements.append(foreign)
        remote.modifiedAt = Date().addingTimeInterval(5)
        try other.savePage(remote, noteID: id)
        await model.syncFromStorage()
        #expect(model.page?.elements == [own, foreign])
        // Die eigene löschen: Die fremde bleibt.
        model.updateElements([foreign])
        await model.flush()
        #expect(try store.loadPage(noteID: id, pageID: page).elements == [foreign])
        await model.close()
    }

    @Test("Leiste und Farbfenster bauen sich für alle Zustände auf")
    func views() async throws {
        let stage = SelectionStage(tool: .pen)
        defer { stage.window.isHidden = true }
        let proxy = CanvasProxy(), toolbox = ToolboxStore(defaults: Support.defaults())
        proxy.view = stage.view
        var bare = style
        bare.setFill(nil)
        var plain = style
        plain.setLine(nil)
        var chosen: [String?] = []
        let window = Support.window(size: CGSize(width: 900, height: 1200))
        proxy.selectedElement = .shape(frame: PageFrame(x: 0, y: 0, width: 50, height: 50), style: style)
        window.rootViewController = UIHostingController(rootView: VStack {
            ForEach([style, bare, plain], id: \.self) { ShapeBar(proxy: proxy, colors: toolbox.state.colors, style: $0) }
            ElementBar(proxy: proxy, toolbox: toolbox)
            ShapeColors(title: "Füllung", colors: toolbox.state.colors, selected: nil, allowsNone: false, identifier: "a") { chosen.append($0) }
            ShapeColors(title: "Linie", colors: toolbox.state.colors, selected: toolbox.state.colors[0], allowsNone: true, identifier: "b") { chosen.append($0) }
            ShapeMenu(proxy: proxy, toolbox: toolbox)
            PlacementHint(proxy: proxy)
        })
        window.isHidden = false
        try await Task.sleep(for: .milliseconds(400))
        window.isHidden = true
        #expect(chosen.isEmpty)
    }
}
