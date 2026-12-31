//
//  MindImageTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//
//  Zweck: Tests zum Bild im Knoten einer Mindmap (SW-37): Größe und
//  Zeichnen des Knotens, Setzen und Entfernen als Schritt der
//  Rückgängig-Folge, Ablage als zusätzliche Datei, Löschen des Knotens,
//  Übernahme vom anderen Gerät, gegliederter Text, Vorschaubild und PDF,
//  Knotenebene und Bedienungshilfen, Leiste am Knoten.
//
//  Abhängigkeiten: Testing, UIKit, SwiftUI, PDFKit, SchreibwerkKern,
//  Schreibwerk; Hilfen aus MindModelTests, MindSheetTests und
//  AssignmentViewTests.
//

import PDFKit
@testable import Schreibwerk
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit

@Suite("Mindmap: Bild im Knoten")
@MainActor
struct MindImageTests {
    /// Einfarbiges Bild als JPEG.
    ///
    /// - Parameters:
    ///   - size: Größe in Bildpunkten.
    ///   - color: Farbe.
    /// - Returns: JPEG-Daten.
    static func picture(_ size: CGSize = CGSize(width: 800, height: 400), color: UIColor = .red) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            color.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        .jpegData(compressionQuality: 0.9) ?? Data()
    }

    /// Anzahl der kräftig roten Bildpunkte.
    ///
    /// - Parameter image: Bild.
    /// - Returns: Anzahl.
    private func redPixels(in image: UIImage) -> Int {
        AssignmentSupport.count(in: image) { red, green, blue, alpha in
            alpha > 0.9 && red > 0.8 && green < 0.3 && blue < 0.3
        }
    }

    @Test("Der Knoten wächst mit dem Bild: höchstens 160 Punkt breit, nie vergrößert; beim Tippen bleibt eine Zeile frei")
    func sizes() {
        #expect(MindPainter.imageDisplaySize(for: CGSize(width: 800, height: 400)) == CGSize(width: 160, height: 80))
        #expect(MindPainter.imageDisplaySize(for: CGSize(width: 100, height: 50)) == CGSize(width: 100, height: 50), "ein kleines Bild wird nicht vergrößert")
        #expect(MindPainter.imageDisplaySize(for: CGSize(width: 300, height: 900)) == CGSize(width: 67, height: 200), "ein hohes Bild ist höchstens 200 Punkt hoch")
        #expect(MindPainter.imageDisplaySize(for: .zero) == CGSize(width: 1, height: 1))
        let picture = CGSize(width: 160, height: 80)
        let padding = MindPainter.padding(depth: 2)
        // Nur Bild: kein Platzhalter für fehlenden Text.
        #expect(MindPainter.size(text: "", depth: 2, inkSize: nil, imageSize: picture) == CGSize(width: 160 + 2 * padding.width, height: 80 + 2 * padding.height))
        // Bild über dem Text.
        let text = MindPainter.textSize("Meer", depth: 2)
        let both = MindPainter.size(text: "Meer", depth: 2, inkSize: nil, imageSize: picture)
        #expect(both.height == 80 + MindPainter.imageGap + text.height + 2 * padding.height)
        // Bild, Handschrift und Text.
        let ink = CGSize(width: 200, height: 60)
        let all = MindPainter.size(text: "Meer", depth: 2, inkSize: ink, imageSize: picture)
        #expect(all.width == 200 + 2 * padding.width)
        #expect(all.height == 80 + MindPainter.imageGap + 60 + MindPainter.inkTextGap + text.height + 2 * padding.height)
        // Beim Tippen bleibt auch ohne Text eine Zeile frei.
        #expect(MindPainter.size(text: "", depth: 2, inkSize: nil, imageSize: picture, isEditing: true).height > 80 + 2 * padding.height + 10)
        #expect(MindPainter.placedText("", hasOther: true, isEditing: false) == nil)
        #expect(MindPainter.placedText("", hasOther: true, isEditing: true)?.isPlaceholder == true)
        #expect(MindPainter.placedText(" Meer ", hasOther: true, isEditing: true)?.text == "Meer")
        #expect(MindPainter.placedText("", hasOther: false, isEditing: false)?.text == MindPainter.placeholder)
        #expect(MindPainter.textOffset(inkSize: nil, imageSize: nil) == 0)
        #expect(MindPainter.textOffset(inkSize: ink, imageSize: picture) == 80 + MindPainter.imageGap + 60 + MindPainter.inkTextGap)
        let image = UIImage(data: Self.picture()) ?? UIImage()
        #expect(MindPainter.displaySize(of: image) == picture)
        let id = UUID()
        #expect(MindPainter.imageSizes(of: [id: image]) == [id: picture])
    }

    @Test("Das Bild steht im Knoten über dem Text – auch solange der Text getippt wird, an derselben Stelle")
    func drawing() throws {
        let image = try #require(UIImage(data: Self.picture()))
        let picture = MindPainter.displaySize(of: image)
        let size = MindPainter.size(text: "Meer", depth: 2, inkSize: nil, imageSize: picture)
        let frame = CGRect(origin: CGPoint(x: 6, y: 6), size: size)
        let canvas = CGSize(width: size.width + 12, height: size.height + 12)
        let shown = AssignmentSupport.image(size: canvas) {
            MindPainter.drawNode(text: "Meer", depth: 2, colorHex: "#185FA5", inkImage: nil, inkSize: nil, frame: frame, image: image, imageSize: picture)
        }
        #expect(redPixels(in: shown) > Int(picture.width * picture.height * 0.9))
        let top = Int(frame.minY + MindPainter.padding(depth: 2).height) + 4
        let pixel = AssignmentSupport.pixel(shown, x: Int(frame.midX), y: top)
        #expect(pixel.red > 0.8 && pixel.green < 0.3, "das Bild beginnt am oberen Innenrand")
        let below = AssignmentSupport.pixel(shown, x: Int(frame.minX) + 5, y: Int(frame.maxY) - 12)
        #expect(below.red > 0.9 && below.green > 0.9, "unter dem Bild ist der Knoten weiß")
        // Beim Tippen fehlt nur der Text; das Bild bleibt, wo es ist.
        let typing = AssignmentSupport.image(size: canvas) {
            MindPainter.drawNode(
                text: "Meer", depth: 2, colorHex: "#185FA5", inkImage: nil, inkSize: nil, frame: frame, showsText: false, image: image, imageSize: picture
            )
        }
        let same = AssignmentSupport.pixel(typing, x: Int(frame.midX), y: top)
        #expect(same.red > 0.8 && same.green < 0.3)
        #expect(MindFixture.darkPixels(in: typing) < MindFixture.darkPixels(in: shown), "der Text fehlt, solange er getippt wird")
        // Ohne Grafikkontext wird nichts gezeichnet – und nichts stürzt ab.
        MindPainter.drawNode(text: "", depth: 2, colorHex: "#185FA5", inkImage: nil, inkSize: nil, frame: frame, image: image, imageSize: picture)
    }

    @Test("Bild setzen, ersetzen und entfernen: je ein Schritt der Rückgängig-Folge, abgelegt als zusätzliche Datei neben dem Knoten")
    func setAndUndo() async throws {
        let fixture = try await MindFixture()
        let (board, mind) = try await fixture.open()
        let id = fixture.boardID
        let first = try fixture.add("Hafen", under: id, in: mind)
        await board.flush()
        let plain = try #require(mind.frame(of: first))
        let description = try Data(contentsOf: fixture.paths.mindNode(first, StoragePaths.nodeSuffix, id))
        let steps = fixture.steps.count
        mind.select(first)
        #expect(!mind.selectedHasImage)

        // Gewähltes Bild: verkleinert auf höchstens 512 Bildpunkte, im Knoten höchstens 160 Punkt breit.
        mind.imagePicked(Self.picture(CGSize(width: 2000, height: 1000)))
        #expect(mind.selectedHasImage && fixture.steps.count == steps + 1)
        #expect(fixture.steps.last?.change.isEmpty == true && fixture.steps.last?.images[first]?.before == nil)
        let image = try #require(mind.images[first])
        #expect(image.size.width * image.scale == 512 && image.size.height * image.scale == 256)
        let grown = try #require(mind.frame(of: first))
        #expect(grown.height > plain.height + 80 && grown.width == 160 + 2 * MindPainter.padding(depth: 1).width)
        await board.flush()
        let stored = try await fixture.service.perform { try $0.loadMindImage(nodeID: first, boardID: id) }
        #expect(stored == mind.imageData[first] && stored != nil)
        #expect(fixture.nodeFiles().contains(first.uuidString + ".jpg"))
        #expect(try Data(contentsOf: fixture.paths.mindNode(first, StoragePaths.nodeSuffix, id)) == description, "die Beschreibung des Knotens bleibt unverändert")

        // Dasselbe Bild noch einmal, ein unbekannter Knoten, nichts gewählt: kein Schritt.
        mind.setImage(mind.imageData[first], of: first)
        mind.setImage(Self.picture(), of: UUID())
        #expect(fixture.steps.count == steps + 1)

        // Was sich nicht lesen lässt, wird gemeldet und ändert nichts.
        mind.imagePicked(Data("kein Bild".utf8))
        #expect(board.errorMessage == String(localized: "Diese Datei ist kein Bild, das Schreibwerk lesen kann."))
        board.errorMessage = nil
        mind.imagePicked(nil)
        #expect(board.errorMessage != nil && fixture.steps.count == steps + 1)
        board.errorMessage = nil

        // Gegliederter Text, Vorschaubild und PDF berücksichtigen das Bild.
        #expect(mind.outline == "Urlaub\n\t[Bild] Hafen")
        #expect(mind.renderInput.images[first] === image)
        let input = try #require(await board.renderInput())
        let preview = BoardRenderer.image(input, width: 600)
        #expect(redPixels(in: preview) > 500, "das Bild steht im Vorschaubild")
        let pdf = try #require(PDFDocument(data: BoardRenderer.pdfData(input)))
        let page = try #require(pdf.page(at: 0))
        #expect(redPixels(in: page.thumbnail(of: CGSize(width: 600, height: 600), for: .mediaBox)) > 500, "das Bild steht im PDF")

        // Entfernen, Rückgängig, Wiederholen.
        mind.removeImage()
        #expect(!mind.selectedHasImage && mind.images[first] == nil && fixture.steps.count == steps + 2)
        #expect(try #require(mind.frame(of: first)).height == plain.height)
        await board.flush()
        #expect(!fixture.nodeFiles().contains(first.uuidString + ".jpg"), "„Bild entfernen“ löscht die Datei")
        let removal = try #require(fixture.steps.last)
        mind.apply(removal, isUndo: true)
        #expect(mind.images[first] != nil)
        await board.flush()
        #expect(fixture.nodeFiles().contains(first.uuidString + ".jpg"), "„Rückgängig“ schreibt das Bild zurück")
        mind.apply(removal, isUndo: false)
        await board.flush()
        #expect(mind.images[first] == nil && !fixture.nodeFiles().contains(first.uuidString + ".jpg"))
        mind.apply(removal, isUndo: true)

        // Ohne gewählten Knoten geschieht nichts.
        mind.select(nil)
        mind.imagePicked(Self.picture())
        mind.removeImage()
        #expect(!mind.selectedHasImage && mind.images[first] != nil && board.errorMessage == nil)

        // Löschen des Knotens entfernt das Bild; „Rückgängig“ bringt beide zurück.
        mind.delete(first)
        #expect(mind.images[first] == nil && mind.imageData[first] == nil)
        await board.flush()
        #expect(fixture.nodeFiles().allSatisfy { !$0.hasPrefix(first.uuidString) })
        let deletion = try #require(fixture.steps.last)
        #expect(deletion.images[first]?.before != nil && deletion.images[first]?.after == nil)
        mind.apply(deletion, isUndo: true)
        await board.flush()
        #expect(mind.tree.node(first) != nil && mind.images[first] != nil)
        #expect(fixture.nodeFiles().contains(first.uuidString + ".jpg") && fixture.nodeFiles().contains(first.uuidString + ".json"))
        // Wiederholen des Löschens: Der Schritt nennt ein Bild für einen Knoten, den es danach nicht mehr gibt.
        mind.apply(deletion, isUndo: false)
        await board.flush()
        #expect(mind.images[first] == nil && fixture.nodeFiles().allSatisfy { !$0.hasPrefix(first.uuidString) })
        await board.close()
        try await Support.remove(fixture.root)
    }

    @Test("Ein Bild vom anderen Gerät erscheint beim Abgleich – auch wenn sich kein Knoten geändert hat; beim Öffnen wird es mitgelesen")
    func otherDevice() async throws {
        let fixture = try await MindFixture()
        let (board, mind) = try await fixture.open()
        let id = fixture.boardID
        let first = try fixture.add("Hafen", under: id, in: mind)
        await board.flush()
        let foreign = Self.picture(CGSize(width: 400, height: 400), color: .blue)
        try await fixture.service.perform { store in
            try store.saveMindImage(foreign, nodeID: first, boardID: id)
            // Ein Bild ohne Knoten und eines, das sich nicht lesen lässt, werden übergangen.
            try store.saveMindImage(foreign, nodeID: UUID(), boardID: id)
            try store.saveMindImage(Data("kaputt".utf8), nodeID: id, boardID: id)
        }
        let version = mind.version
        await board.syncFromStorage()
        #expect(mind.images[first] != nil && mind.imageData[first] == foreign && mind.version > version)
        #expect(mind.images.count == 1 && mind.imageData.count == 1)
        #expect(try #require(mind.frame(of: first)).height > 160)
        let again = mind.version
        await board.syncFromStorage()
        #expect(mind.version == again, "ohne Änderung in der Ablage bleibt alles stehen")
        // Das andere Gerät entfernt das Bild wieder.
        try await fixture.service.perform { try $0.saveMindImage(nil, nodeID: first, boardID: id) }
        await board.syncFromStorage()
        #expect(mind.images[first] == nil)
        try await fixture.service.perform { try $0.saveMindImage(foreign, nodeID: first, boardID: id) }
        await board.close()

        // Neu geöffnet: Das Bild ist da und bestimmt die Größe des Knotens.
        let (reopened, second) = try await fixture.open()
        #expect(second.imageData[first] == foreign && second.images[first] != nil)
        #expect(try #require(second.frame(of: first)).height > 160)
        // Woanders gelöscht, hier geändert: Alles wird erneut geschrieben – samt Bild.
        try await fixture.service.perform { try $0.saveMindImage(nil, nodeID: first, boardID: id) }
        second.rewriteAll()
        await second.flush()
        #expect(fixture.nodeFiles().contains(first.uuidString + ".jpg"))
        await reopened.close()
        try await Support.remove(fixture.root)
    }

    @Test("Knotenebene: Die Ansicht des Knotens zeigt das Bild, Bedienungshilfen nennen es, das Eingabefeld beginnt unter dem Bild")
    func sheet() async throws {
        let stage = try await MindStage()
        defer { stage.window.isHidden = true }
        let sheet = stage.sheet, mind = stage.mind
        let first = try stage.add("Hafen", under: stage.root)
        let second = try stage.add("", under: stage.root)
        mind.setImage(Self.picture(), of: first)
        mind.setImage(Self.picture(), of: second)
        mind.select(nil)
        sheet.refresh()
        let view = try #require(sheet.nodeViews[first])
        #expect(view.image === mind.images[first] && view.content.imageSize == CGSize(width: 160, height: 80))
        #expect(view.accessibilityLabel == "Hafen" && view.accessibilityValue == String(localized: "mit Bild"))
        #expect(sheet.nodeViews[second]?.accessibilityLabel == String(localized: "Bild") && sheet.nodeViews[second]?.accessibilityValue == nil)
        let drawn = AssignmentSupport.image(size: view.bounds.size) {
            view.draw(view.bounds)
        }
        #expect(redPixels(in: drawn) > 10_000)
        // Derselbe Inhalt mit anderem Bild zeichnet neu; ohne Bild verschwindet es.
        view.show(view.content, inkImage: nil, image: nil)
        #expect(view.image == nil)
        sheet.refresh(force: true)
        #expect(view.image != nil)

        // Tippen: Das Eingabefeld beginnt unter dem Bild.
        mind.beginEditing(first)
        sheet.refresh()
        let editor = try #require(sheet.editor)
        let padding = MindPainter.padding(depth: 1)
        #expect(editor.textContainerInset.top == padding.height + 80 + MindPainter.imageGap)
        mind.endEditing()
        sheet.refresh()
        // Ein Knoten ohne Bild behält den bisherigen Rand.
        let third = try stage.add("Berge", under: stage.root)
        mind.beginEditing(third)
        sheet.refresh()
        #expect(sheet.editor?.textContainerInset.top == padding.height)
        mind.endEditing()
        sheet.refresh()
        await stage.board.close()
        try await Support.remove(stage.fixture.root)
    }

    @Test("Leiste am Knoten: Die Auswahl „Bild“ bietet „Bild entfernen“ nur bei einem Knoten mit Bild; der Tipp, der sie schließt, lässt den Knoten gewählt")
    func bar() async throws {
        let fixture = try await MindFixture()
        let (board, mind) = try await fixture.open()
        let first = try fixture.add("Hafen", under: fixture.boardID, in: mind)
        mind.select(first)
        Support.render(MindBar(mind: mind, canWrite: true), size: CGSize(width: 700, height: 120))
        mind.setImage(Self.picture(), of: first)
        Support.render(MindBar(mind: mind, canWrite: false), size: CGSize(width: 700, height: 120))
        #expect(mind.selectedHasImage)
        Support.render(MindImagePanel(canRemove: false) { _ in }, size: CGSize(width: 260, height: 160))
        Support.render(MindImagePanel(canRemove: true) { _ in }, size: CGSize(width: 260, height: 200))

        // Offen und kurz nach dem Schließen gilt ein Tipp auf die Fläche als der schließende Tipp.
        #expect(!mind.isImageChoiceShown && !mind.isClosingColorChoice(at: 50))
        mind.setImageChoiceShown(true, at: 100)
        #expect(mind.isImageChoiceShown && mind.isClosingColorChoice(at: 500))
        mind.setImageChoiceShown(false, at: 100)
        #expect(!mind.isImageChoiceShown)
        #expect(mind.isClosingColorChoice(at: 100.3) && !mind.isClosingColorChoice(at: 101))
        await board.close()
        try await Support.remove(fixture.root)
    }
}
