//
//  MindModelTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Prüft den Zeichner der Mindmap (Maße, Farben, Zeichnen von
//  Knoten, Verbindung und Zähler) und den Zustand der Knoten: Öffnen,
//  Anlegen und Tippen, Auswahl, Farbe, Einklappen, Löschen, Verschieben
//  und Umhängen, Handschrift, Neu anordnen, Rückgängig, Speichern,
//  Fundstellen, Vorschau und Export.
//
//  Abhängigkeiten: Testing, Foundation, UIKit, PencilKit, PDFKit,
//  SchreibwerkKern, Schreibwerk.
//

import Foundation
import PDFKit
import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

/// Eine Mindmap in einer eigenen Ablage; die Rückgängig-Folge der Zeichenfläche vertritt eine Liste.
@MainActor
final class MindFixture {
    /// Bibliothek der Ablage.
    let library: LibraryModel
    /// Wurzelordner der Ablage.
    let root: URL
    /// Kennung der Mindmap; ihr Thema trägt dieselbe Kennung.
    let boardID: UUID
    /// Einstellungen des Geräts.
    let defaults = Support.defaults()
    /// Uhr der Modelle.
    let clock = Clock()
    /// Beschreibungen, die das Modell der Bibliothek gemeldet hat.
    var reported: [NoteMetadata] = []
    /// Schritte, die das Modell gemerkt hat – Stellvertreter der Rückgängig-Folge.
    var steps: [MindStep] = []
    /// `false` lässt das Ersetzen des jüngsten Schritts scheitern – wie nach einem Strich dazwischen.
    var allowsReplacing = true

    /// Legt Ablage und Mindmap an.
    ///
    /// - Parameter title: Titel der Mindmap und Text ihres Themas.
    init(title: String = "Urlaub") async throws {
        let made = Support.library()
        library = made.model
        root = made.root
        let board = await made.model.createNote(
            kind: .mindmap, title: title, coverColorHex: "#378ADD", paper: PaperSettings(style: .blank, format: .a4Portrait), folderID: nil
        )
        boardID = try #require(board).id
    }

    /// Zugang zur Ablage.
    var service: LibraryService {
        library.service
    }

    /// Pfade der Ablage.
    var paths: StoragePaths {
        StoragePaths(root: root)
    }

    /// Öffnet die Mindmap.
    ///
    /// - Parameter query: Suchtext oder `nil`.
    /// - Returns: Zustand der Fläche und der Knoten; die Schritte der Knoten landen in `steps`.
    func open(query: String? = nil) async throws -> (board: BoardModel, mind: MindModel) {
        let board = BoardModel(
            boardID: boardID, service: service, defaults: defaults, searchQuery: query, now: clock.next,
            onBoardChange: { [weak self] in self?.reported.append($0) }
        )
        await board.open()
        let mind = try #require(board.mind)
        mind.record = { [unowned self] step in
            steps.append(step)
        }
        mind.replaceLast = { [unowned self] id, step in
            guard allowsReplacing, steps.last?.id == id else {
                return false
            }
            steps.removeLast()
            if let step {
                steps.append(step)
            }
            return true
        }
        return (board, mind)
    }

    /// Liest die Knoten aus der Ablage.
    ///
    /// - Returns: Baum, wie ihn ein neu geöffnetes Modell sähe.
    func storedTree() async throws -> MindTree {
        let id = boardID
        return try await service.perform { store in
            try store.loadMindTree(try store.loadNote(id), now: Date(timeIntervalSince1970: 0))
        }
    }

    /// Namen der Dateien im Ordner der Knoten.
    ///
    /// - Returns: Dateinamen, alphabetisch.
    func nodeFiles() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: paths.mindNodes(boardID).path)) ?? []).sorted()
    }

    /// Mitte des Rahmens eines Knotens.
    ///
    /// - Parameters:
    ///   - id: Kennung des Knotens.
    ///   - mind: Zustand der Knoten.
    /// - Returns: Mitte in Flächenkoordinaten.
    func center(of id: UUID, in mind: MindModel) throws -> CGPoint {
        let frame = try #require(mind.frame(of: id))
        return CGPoint(x: frame.midX, y: frame.midY)
    }

    /// Legt einen Knoten mit Text an, ohne dass die Texteingabe offen bleibt.
    ///
    /// - Parameters:
    ///   - text: Text des Knotens.
    ///   - parent: Elternknoten.
    ///   - mind: Zustand der Knoten.
    /// - Returns: Kennung des neuen Knotens.
    func add(_ text: String, under parent: UUID, in mind: MindModel) throws -> UUID {
        let id = try #require(mind.addChild(of: parent))
        mind.updateDraft(text)
        mind.endEditing()
        return id
    }

    /// Wartet, bis eine Bedingung gilt.
    ///
    /// - Parameters:
    ///   - seconds: längste Wartezeit.
    ///   - condition: Bedingung.
    /// - Returns: `true`, wenn die Bedingung innerhalb der Zeit eintrat.
    func wait(_ seconds: Double = 5, until condition: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while !condition() {
            if Date() > deadline {
                return false
            }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return true
    }

    /// Zählt die dunklen, deckenden Pixel eines Bilds – die Schrift in dunkler Tinte.
    ///
    /// - Parameter image: Bild mit einem Pixel je Punkt.
    /// - Returns: Anzahl der Pixel.
    static func darkPixels(in image: UIImage) -> Int {
        AssignmentSupport.count(in: image) { red, green, blue, alpha in
            alpha > 0.9 && red < 0.3 && green < 0.3 && blue < 0.3
        }
    }

    /// Zeichnung mit einem waagerechten Strich.
    ///
    /// - Parameter length: Länge des Strichs.
    /// - Returns: Zeichnung.
    static func drawing(length: CGFloat = 120) -> PKDrawing {
        PKDrawing(strokes: [BoardSupport.stroke(x: 20, y: 30, length: length)])
    }
}

@Suite("Mindmap: Zeichner")
@MainActor
struct MindPainterTests {
    @Test("Ein Knoten wächst mit Text und Handschrift; langer Text bricht um, die kleinste Größe bleibt")
    func sizes() {
        let empty = MindPainter.size(text: "  ", depth: 2, inkSize: nil)
        let placeholder = MindPainter.textSize(MindPainter.placeholder, depth: 2)
        #expect(empty.width == max(placeholder.width + 28, MindPainter.minimumSize.width) && empty.height >= MindPainter.minimumSize.height)
        let short = MindPainter.size(text: "Meer", depth: 2, inkSize: nil)
        let longer = MindPainter.size(text: "Meer und Strand", depth: 2, inkSize: nil)
        #expect(longer.width > short.width && longer.height == short.height)
        let wrapped = MindPainter.size(text: String(repeating: "Wort ", count: 80), depth: 2, inkSize: nil)
        #expect(wrapped.width <= MindPainter.maximumTextWidth + 28 && wrapped.height > 3 * short.height)
        #expect(MindPainter.size(text: "i", depth: 2, inkSize: nil) == MindPainter.minimumSize)
        #expect(MindPainter.size(text: "Meer", depth: 0, inkSize: nil).height > short.height, "das Thema ist größer")

        let ink = CGSize(width: 200, height: 60)
        #expect(MindPainter.size(text: "", depth: 2, inkSize: ink) == CGSize(width: 228, height: 78))
        let both = MindPainter.size(text: "Meer", depth: 2, inkSize: ink)
        let line = MindPainter.textSize("Meer", depth: 2)
        #expect(both == CGSize(width: 228, height: 60 + MindPainter.inkTextGap + line.height + 18))

        #expect(MindPainter.inkDisplaySize(for: CGSize(width: 100, height: 50)) == CGSize(width: 100, height: 50))
        #expect(MindPainter.inkDisplaySize(for: CGSize(width: 560, height: 140)) == CGSize(width: 280, height: 70))
        #expect(MindPainter.inkDisplaySize(for: CGSize(width: 100, height: 280)) == CGSize(width: 50, height: 140))
        #expect(MindPainter.inkDisplaySize(for: .zero) == CGSize(width: 1, height: 1))

        #expect(MindPainter.shownText("  Meer \n", hasInk: false)?.text == "Meer")
        #expect(MindPainter.shownText("", hasInk: false)?.isPlaceholder == true)
        #expect(MindPainter.shownText(" ", hasInk: true) == nil)
        #expect(MindPainter.font(depth: 0).pointSize > MindPainter.font(depth: 1).pointSize)
        #expect(MindPainter.font(depth: 1).pointSize > MindPainter.font(depth: 5).pointSize)
        #expect(MindPainter.cornerRadius(depth: 0) > MindPainter.cornerRadius(depth: 1) && MindPainter.cornerRadius(depth: 1) > MindPainter.cornerRadius(depth: 2))
        #expect(MindPainter.connectorWidth(depth: 1) > MindPainter.connectorWidth(depth: 2))
        #expect(MindPainter.padding(depth: 0).width > MindPainter.padding(depth: 3).width)
    }

    @Test("Farben: Hex-Text, Farbe des Asts, Thema und neutrale Farbe, lesbarer Text")
    func colors() {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        MindPainter.color(hex: "#FF0000").getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        #expect(red == 1 && green == 0 && blue == 0 && alpha == 1)
        #expect(MindPainter.color(hex: nil) == MindPainter.color(hex: MindPainter.neutralHex))
        #expect(MindPainter.color(hex: "keine Farbe") == MindPainter.color(hex: MindPainter.neutralHex))
        #expect(MindPainter.textColor(on: "#FFFFFF") == MindPainter.textColor && MindPainter.textColor(on: MindPainter.topicHex) == .white)
        #expect(Set(MindPainter.branchPalette).count == 12)

        let root = MindSupportIDs.id(0), main = MindSupportIDs.id(1), sub = MindSupportIDs.id(2), bare = MindSupportIDs.id(3)
        let time = Date(timeIntervalSince1970: 1_800_000_000)
        let tree = MindTree(rootID: root, title: "T", nodes: [
            MindNode(id: root, parentID: nil, text: "T", modifiedAt: time),
            MindNode(id: main, parentID: root, order: 1, text: "A", colorHex: "#378ADD", modifiedAt: time),
            MindNode(id: sub, parentID: main, order: 1, text: "B", modifiedAt: time),
            MindNode(id: bare, parentID: root, order: 2, text: "C", modifiedAt: time)
        ], now: time)
        #expect(MindPainter.colorHex(of: root, in: tree) == MindPainter.topicHex)
        #expect(MindPainter.colorHex(of: sub, in: tree) == "#378ADD")
        #expect(MindPainter.colorHex(of: bare, in: tree) == MindPainter.neutralHex)
    }

    @Test("Knoten, Verbindung und Zähler werden gezeichnet; der Platzhalter ist blasser, das Eingabefeld ersetzt den Text")
    func drawing() throws {
        let frame = CGRect(x: 20, y: 20, width: 160, height: 60)
        let topic = AssignmentSupport.image(size: CGSize(width: 200, height: 100)) {
            MindPainter.drawNode(text: "Thema", depth: 0, colorHex: "#185FA5", inkImage: nil, inkSize: nil, frame: frame)
        }
        let filled = AssignmentSupport.pixel(topic, x: 30, y: 50)
        #expect(filled.alpha == 1 && filled.blue > filled.red, "das Thema ist in seiner Farbe gefüllt")
        #expect(AssignmentSupport.pixel(topic, x: 5, y: 5).alpha == 0)
        let whitePixels = AssignmentSupport.count(in: topic) { red, green, blue, alpha in
            red > 0.95 && green > 0.95 && blue > 0.95 && alpha == 1
        }
        #expect(whitePixels > 20, "weißer Text")

        let main = AssignmentSupport.image(size: CGSize(width: 200, height: 100)) {
            MindPainter.drawNode(text: "Ast", depth: 1, colorHex: "#E24B4A", inkImage: nil, inkSize: nil, frame: frame)
        }
        let tinted = AssignmentSupport.pixel(main, x: 30, y: 50)
        #expect(tinted.red > tinted.blue && tinted.red > 0.9 && tinted.green > 0.8, "Hauptäste sind zart in ihrer Farbe gefüllt")
        let sub = AssignmentSupport.image(size: CGSize(width: 200, height: 100)) {
            MindPainter.drawNode(text: "Punkt", depth: 2, colorHex: "#E24B4A", inkImage: nil, inkSize: nil, frame: frame)
        }
        let white = AssignmentSupport.pixel(sub, x: 30, y: 50)
        #expect(white.red == 1 && white.green == 1 && white.blue == 1)
        #expect(MindFixture.darkPixels(in: sub) > 20)

        let hidden = AssignmentSupport.image(size: CGSize(width: 200, height: 100)) {
            MindPainter.drawNode(text: "Punkt", depth: 2, colorHex: "#E24B4A", inkImage: nil, inkSize: nil, frame: frame, showsText: false)
        }
        #expect(MindFixture.darkPixels(in: hidden) == 0)
        let placeholder = AssignmentSupport.image(size: CGSize(width: 200, height: 100)) {
            MindPainter.drawNode(text: "", depth: 2, colorHex: "#E24B4A", inkImage: nil, inkSize: nil, frame: frame)
        }
        #expect(MindFixture.darkPixels(in: placeholder) == 0, "der Platzhalter ist blass")
        let palePixels = AssignmentSupport.count(in: placeholder) { red, green, _, alpha in
            alpha == 1 && red < 0.8 && red == green
        }
        #expect(palePixels > 20)

        // Handschrift über dem Text.
        let ink = try #require(MindPainter.inkImage(of: MindFixture.drawing()))
        #expect(MindPainter.inkImage(of: PKDrawing()) == nil)
        let both = AssignmentSupport.image(size: CGSize(width: 200, height: 100)) {
            MindPainter.drawNode(text: "", depth: 2, colorHex: "#E24B4A", inkImage: ink, inkSize: CGSize(width: 120, height: 12), frame: frame)
        }
        #expect(MindFixture.darkPixels(in: both) > 20)

        // Verbindung und Zähler.
        let connector = MindConnector(
            parentID: UUID(), childID: UUID(), from: CGRect(x: 0, y: 40, width: 40, height: 20), to: CGRect(x: 140, y: 10, width: 40, height: 20)
        )
        let line = AssignmentSupport.image(size: CGSize(width: 200, height: 100)) {
            MindPainter.drawConnector(connector, colorHex: "#1D9E75", depth: 1)
        }
        let middle = connector.point(at: 0.5)
        let onLine = AssignmentSupport.pixel(line, x: Int(middle.x), y: Int(middle.y))
        #expect(onLine.alpha > 0.5 && onLine.green > onLine.red)
        #expect(MindPainter.path(of: connector).bounds.width == 100)

        let center = MindPainter.badgeCenter(beside: frame, side: .right)
        #expect(center == CGPoint(x: frame.maxX + MindPainter.badgeGap + MindPainter.badgeRadius, y: frame.midY))
        #expect(MindPainter.badgeCenter(beside: frame, side: .left).x == frame.minX - MindPainter.badgeGap - MindPainter.badgeRadius)
        for count in [3, 250] {
            let badge = AssignmentSupport.image(size: CGSize(width: 40, height: 40)) {
                MindPainter.drawBadge(count: count, center: CGPoint(x: 20, y: 20), colorHex: "#1D9E75")
            }
            #expect(AssignmentSupport.pixel(badge, x: 20, y: 10).alpha == 1 && AssignmentSupport.pixel(badge, x: 2, y: 2).alpha == 0)
            #expect(MindFixture.darkPixels(in: badge) > 4, "die Zahl steht im Zähler")
        }
    }
}

/// Kennungen aus Zahlen für die Tests der Mindmap in der App.
enum MindSupportIDs {
    /// Kennung aus einer Zahl.
    ///
    /// - Parameter number: Zahl von 0 bis 0xFFFF.
    /// - Returns: Kennung, deren letzte Stellen die Zahl tragen.
    static func id(_ number: Int) -> UUID {
        let hex = String(number, radix: 16, uppercase: true)
        return UUID(uuidString: "00000000-0000-0000-0000-" + String(repeating: "0", count: 12 - hex.count) + hex) ?? UUID()
    }
}

@Suite("Mindmap: Zustand der Knoten")
@MainActor
struct MindModelTests {
    @Test("Öffnen: Das Thema trägt den Titel und liegt in der Mitte; die Knoten zählen zum belegten Bereich; ein Vorschaubild entsteht schon beim ersten Schließen")
    func open() async throws {
        let fixture = try await MindFixture()
        #expect(fixture.library.snapshot.notes.first { $0.id == fixture.boardID }?.kind == .mindmap)
        #expect(fixture.nodeFiles() == [fixture.boardID.uuidString + ".json"])
        let (board, mind) = try await fixture.open()
        #expect(mind.tree.rootID == fixture.boardID && mind.tree.root.text == "Urlaub" && mind.tree.nodes.count == 1)
        let frame = try #require(mind.frame(of: fixture.boardID))
        #expect(frame.midX == 0 && frame.midY == 0)
        #expect(board.occupied == mind.bounds && board.occupied == frame)
        #expect(mind.selected == nil && !mind.isTopicSelected && !mind.canCollapse)
        #expect(mind.text(of: fixture.boardID) == "Urlaub" && mind.text(of: UUID()).isEmpty)
        #expect(mind.frame(of: UUID()) == nil)

        let preview = fixture.paths.boardItem(StoragePaths.previewFile, fixture.boardID)
        #expect(!FileManager.default.fileExists(atPath: preview.path))
        await board.close()
        #expect(FileManager.default.fileExists(atPath: preview.path), "eine Mindmap ist nie leer")

        // Ein Whiteboard hat keine Knoten.
        let other = try await BoardFixture()
        let plain = other.model().model
        await plain.open()
        #expect(plain.mind == nil && plain.occupied == nil)
    }

    @Test("Anlegen und Tippen: Unterpunkt, Nachbarpunkt, Eingabe- und Tabulatortaste; der Text gehört zum Schritt des Anlegens")
    func addAndType() async throws {
        let fixture = try await MindFixture()
        let (board, mind) = try await fixture.open()
        let root = fixture.boardID
        #expect(mind.addChild() == nil && mind.addSibling() == nil, "ohne gewählten Knoten")
        mind.tabPressed()
        #expect(mind.tree.nodes.count == 1)

        mind.select(root)
        #expect(mind.isTopicSelected && mind.selected?.id == root)
        let first = try #require(mind.addChild())
        #expect(mind.editingID == first && mind.selectedID == first && fixture.steps.count == 1)
        let narrow = try #require(mind.frame(of: first)).width
        mind.updateDraft("Strand und Meer und Wind")
        mind.updateDraft("Strand und Meer und Wind")
        #expect(try #require(mind.frame(of: first)).width > narrow, "der Knoten wächst beim Tippen")
        #expect(mind.text(of: first) == "Strand und Meer und Wind" && mind.draft == "Strand und Meer und Wind")
        #expect(mind.tree.node(first)?.text.isEmpty == true, "der Baum ändert sich erst mit dem Abschluss")

        mind.returnPressed()
        let second = try #require(mind.editingID)
        #expect(second != first && mind.tree.node(first)?.text == "Strand und Meer und Wind")
        #expect(mind.tree.childIDs(of: root) == [first, second])
        #expect(fixture.steps.count == 2, "Anlegen und Text des ersten Knotens sind ein Schritt")
        #expect(fixture.steps[0].change.entries.first?.before == nil && fixture.steps[0].change.entries.first?.after?.text == "Strand und Meer und Wind")

        mind.updateDraft(" Berge ")
        mind.tabPressed()
        let third = try #require(mind.editingID)
        #expect(mind.tree.node(second)?.text == "Berge" && mind.tree.node(third)?.parentID == second && fixture.steps.count == 3)
        mind.updateDraft("   ")
        mind.returnPressed()
        #expect(mind.tree.node(third) == nil && mind.editingID == nil && mind.selectedID == second, "ein leerer neuer Knoten beendet die Reihe")
        #expect(fixture.steps.count == 2)
        #expect(mind.tree.node(first)?.colorHex == MindPainter.branchPalette[0] && mind.tree.node(second)?.colorHex == MindPainter.branchPalette[1])

        // Vorhandenen Text ändern: ein eigener Schritt; ohne Änderung keiner.
        mind.beginEditing(first)
        mind.beginEditing(first)
        mind.updateDraft("Strand")
        mind.endEditing()
        #expect(mind.tree.node(first)?.text == "Strand" && fixture.steps.count == 3)
        mind.beginEditing(first)
        mind.endEditing()
        mind.endEditing()
        mind.updateDraft("ohne Eingabe")
        #expect(fixture.steps.count == 3 && mind.draft.isEmpty)
        mind.beginEditing(UUID())
        #expect(mind.editingID == nil)

        // Ohne laufende Eingabe: Eingabetaste = Nachbarpunkt, Tabulator = Unterpunkt des gewählten Knotens.
        mind.select(first)
        mind.returnPressed()
        let sibling = try #require(mind.editingID)
        #expect(mind.tree.childIDs(of: root) == [first, sibling, second])
        mind.updateDraft("See")
        mind.endEditing()
        mind.select(sibling)
        mind.tabPressed()
        let child = try #require(mind.editingID)
        #expect(mind.tree.node(child)?.parentID == sibling)
        mind.updateDraft("Boot")
        await board.flush()
        #expect(mind.editingID == nil, "Speichern schließt die Eingabe ab")

        let stored = try await fixture.storedTree()
        #expect(stored.nodes.count == 5 && stored.repairedIDs.isEmpty)
        #expect(stored.node(first)?.text == "Strand" && stored.node(child)?.text == "Boot" && stored.node(third) == nil)
        #expect(fixture.nodeFiles().count == 5)
        #expect(mind.outline == "Urlaub\n\tStrand\n\tSee\n\t\tBoot\n\tBerge")
        #expect(board.hasChanges)
    }

    @Test("Lässt sich der Schritt des Anlegens nicht mehr ersetzen, werden Text und Verwerfen eigene Schritte")
    func withoutMerging() async throws {
        let fixture = try await MindFixture()
        let (_, mind) = try await fixture.open()
        fixture.allowsReplacing = false
        let first = try #require(mind.addChild(of: fixture.boardID))
        mind.updateDraft("Text")
        mind.endEditing()
        #expect(fixture.steps.count == 2)
        let empty = try #require(mind.addSibling(of: first))
        mind.returnPressed()
        #expect(mind.tree.node(empty) == nil && fixture.steps.count == 4, "Anlegen und Löschen stehen beide in der Folge")
        // Ohne Texteingabe angelegt.
        let quiet = try #require(mind.addChild(of: first, edits: false))
        #expect(mind.editingID == nil && mind.selectedID == quiet)
        let quietSibling = try #require(mind.addSibling(of: quiet, edits: false))
        #expect(mind.tree.childIDs(of: first) == [quiet, quietSibling])
        #expect(mind.addChild(of: UUID()) == nil)
    }

    @Test("Auswahl und Tipp: wählen, beim zweiten Tipp tippen, daneben abwählen; verborgene Knoten lassen sich nicht wählen")
    func selection() async throws {
        let fixture = try await MindFixture()
        let (_, mind) = try await fixture.open()
        let root = fixture.boardID
        let first = try fixture.add("Strand", under: root, in: mind)
        let inner = try fixture.add("Sand", under: first, in: mind)
        mind.select(nil)
        let version = mind.version
        mind.select(nil)
        #expect(mind.version == version, "ohne Änderung wird nicht neu gezeigt")

        let center = try fixture.center(of: first, in: mind)
        #expect(mind.node(at: center) == first && mind.node(at: CGPoint(x: 0, y: 4000)) == nil)
        let hit = mind.tap(at: center)
        #expect(hit && mind.selectedID == first && mind.editingID == nil)
        let again = mind.tap(at: center)
        #expect(again && mind.editingID == first, "ein Tipp auf den gewählten Knoten beginnt die Eingabe")
        mind.updateDraft("Strandbad")
        let other = mind.tap(at: try fixture.center(of: root, in: mind))
        #expect(other && mind.selectedID == root && mind.tree.node(first)?.text == "Strandbad", "ein anderer Knoten schließt die Eingabe ab")
        let missed = mind.tap(at: CGPoint(x: 0, y: 4000))
        #expect(!missed && mind.selectedID == nil)

        // Einklappen: Der Zähler zeigt die verborgenen Knoten; ein Tipp darauf klappt aus.
        mind.select(first)
        #expect(mind.canCollapse)
        mind.toggleCollapsed()
        #expect(mind.tree.hiddenCount(of: first) == 1 && mind.frame(of: inner) == nil)
        mind.select(inner)
        #expect(mind.selectedID == nil, "ein verborgener Knoten lässt sich nicht wählen")
        let frame = try #require(mind.frame(of: first))
        let badge = MindPainter.badgeCenter(beside: frame, side: mind.layout.sides[first] ?? .right)
        #expect(mind.badge(at: badge) == first && mind.badge(at: CGPoint(x: 0, y: 4000)) == nil)
        #expect(try #require(mind.bounds).contains(badge), "der Zähler zählt zum belegten Bereich")
        let opened = mind.tap(at: badge)
        #expect(opened && mind.tree.hiddenCount(of: first) == 0 && mind.selectedID == first)
        mind.select(inner)
        #expect(!mind.canCollapse)
        let steps = fixture.steps.count
        mind.toggleCollapsed()
        #expect(fixture.steps.count == steps, "ein Blatt lässt sich nicht einklappen")
        mind.select(nil)
        mind.toggleCollapsed()
        mind.setColor("#000000")
        mind.rearrangeBranch()
        mind.requestDelete()
        #expect(fixture.steps.count == steps, "ohne Auswahl geschieht nichts")
    }

    @Test("Farbe, Löschen mit Rückfrage, Rückgängig und Wiederherstellen – samt Handschrift")
    func colorDeleteUndo() async throws {
        let fixture = try await MindFixture()
        let (board, mind) = try await fixture.open()
        let root = fixture.boardID
        let first = try fixture.add("Strand", under: root, in: mind)
        let inner = try fixture.add("Sand", under: first, in: mind)
        let leaf = try fixture.add("Muschel", under: root, in: mind)

        mind.select(inner)
        #expect(MindPainter.colorHex(of: inner, in: mind.tree) == MindPainter.branchPalette[0])
        mind.setColor("#E24B4A")
        #expect(mind.tree.node(inner)?.colorHex == "#E24B4A")
        mind.setColor(nil)
        #expect(mind.tree.node(inner)?.colorHex == nil)
        mind.setInk(MindFixture.drawing(), of: inner)
        #expect(mind.inks[inner] != nil && mind.inkImages[inner] != nil && mind.tree.node(inner)?.hasInk == true)
        await board.flush()
        #expect(fixture.nodeFiles().contains(inner.uuidString + ".data"))

        // Thema: nicht löschbar. Blatt: sofort. Knoten mit Unterpunkten: erst nach Bestätigung.
        mind.select(root)
        mind.requestDelete()
        #expect(mind.deletionID == nil && mind.tree.nodes.count == 4)
        mind.select(leaf)
        mind.requestDelete()
        #expect(mind.tree.node(leaf) == nil && mind.selectedID == root && mind.deletionID == nil)
        mind.select(first)
        mind.requestDelete()
        #expect(mind.deletionID == first && mind.tree.node(first) != nil, "erst die Rückfrage")
        mind.deletionID = nil
        mind.confirmDelete()
        #expect(mind.tree.node(first) != nil)
        mind.requestDelete()
        let before = fixture.steps.count
        mind.confirmDelete()
        #expect(mind.deletionID == nil && mind.tree.nodes.count == 1 && mind.selectedID == root)
        #expect(mind.inks[inner] == nil && mind.inkImages[inner] == nil)
        #expect(fixture.steps.count == before + 1)
        mind.delete(UUID())
        mind.delete(root)
        #expect(fixture.steps.count == before + 1)
        await board.flush()
        #expect(fixture.nodeFiles() == [root.uuidString + ".json"], "Dateien der Knoten und ihre Handschrift sind gelöscht")

        // Rückgängig: Der Ast kommt samt Handschrift zurück – auch in der Ablage.
        let removal = try #require(fixture.steps.last)
        mind.apply(removal, isUndo: true)
        #expect(mind.tree.node(inner)?.parentID == first && mind.inks[inner] != nil && mind.inkImages[inner] != nil)
        await board.flush()
        #expect(fixture.nodeFiles().contains(inner.uuidString + ".data") && fixture.nodeFiles().count == 4)
        #expect(try await fixture.storedTree().nodes.count == 3)
        // Wiederherstellen: wieder gelöscht; der gewählte Knoten verschwindet aus der Auswahl.
        mind.select(inner)
        mind.apply(removal, isUndo: false)
        #expect(mind.tree.nodes.count == 1 && mind.selectedID == nil && mind.inks[inner] == nil)
        await board.flush()
        #expect(fixture.nodeFiles() == [root.uuidString + ".json"])
    }

    @Test("Verschieben und Umhängen: Der Ast folgt; das Ziel ist nie ein Knoten des eigenen Asts; Abbrechen stellt zurück")
    func dragging() async throws {
        let fixture = try await MindFixture()
        let (_, mind) = try await fixture.open()
        let root = fixture.boardID
        let first = try fixture.add("Strand", under: root, in: mind)
        let inner = try fixture.add("Sand", under: first, in: mind)
        let second = try fixture.add("Berge", under: root, in: mind)
        mind.select(nil)
        mind.dragMoved(to: .zero)
        mind.endDrag()
        mind.cancelDrag()
        mind.beginDrag(UUID(), at: .zero)
        #expect(mind.drag == nil)

        let start = try fixture.center(of: first, in: mind)
        let innerStart = try fixture.center(of: inner, in: mind)
        let steps = fixture.steps.count
        mind.beginDrag(first, at: CGPoint(x: start.x + 5, y: start.y + 5))
        #expect(mind.selectedID == first && mind.drag?.moved == [first, inner])
        mind.dragMoved(to: CGPoint(x: start.x + 105, y: start.y + 205))
        #expect(try fixture.center(of: first, in: mind) == CGPoint(x: start.x + 100, y: start.y + 200))
        #expect(try fixture.center(of: inner, in: mind) == CGPoint(x: innerStart.x + 100, y: innerStart.y + 200), "der Ast bewegt sich mit")
        #expect(mind.drag?.targetID == nil)
        // Über einem Knoten des eigenen Asts: kein Ziel.
        mind.dragMoved(to: innerStart)
        #expect(mind.drag?.targetID == nil)
        mind.cancelDrag()
        #expect(try fixture.center(of: first, in: mind) == start && fixture.steps.count == steps)

        // An neuer Stelle loslassen: Die Lage ist von Hand gesetzt.
        mind.beginDrag(first, at: start)
        mind.dragMoved(to: CGPoint(x: start.x + 60, y: start.y + 300))
        mind.endDrag()
        #expect(mind.drag == nil && fixture.steps.count == steps + 1)
        #expect(mind.tree.node(first)?.position == MindVector(x: Double(start.x + 60), y: Double(start.y + 300)))
        #expect(try fixture.center(of: first, in: mind) == CGPoint(x: start.x + 60, y: start.y + 300))
        // Ohne Bewegung losgelassen: nichts geändert.
        let placed = try fixture.center(of: first, in: mind)
        mind.beginDrag(first, at: placed)
        mind.dragMoved(to: placed)
        mind.endDrag()
        #expect(fixture.steps.count == steps + 1)

        // Auf einen anderen Knoten ziehen: umhängen.
        let target = try fixture.center(of: second, in: mind)
        mind.beginDrag(inner, at: try fixture.center(of: inner, in: mind))
        mind.dragMoved(to: target)
        #expect(mind.drag?.targetID == second)
        mind.endDrag()
        #expect(mind.tree.node(inner)?.parentID == second && fixture.steps.count == steps + 2)
        #expect(MindPainter.colorHex(of: inner, in: mind.tree) == MindPainter.branchPalette[1], "der Knoten trägt die Farbe des neuen Asts")
        // Auf den eigenen Elternknoten: kein Ziel (er hängt dort schon).
        mind.beginDrag(inner, at: try fixture.center(of: inner, in: mind))
        mind.dragMoved(to: try fixture.center(of: second, in: mind))
        #expect(mind.drag?.targetID == nil)
        mind.cancelDrag()

        // Das Thema ziehen: Die ganze Mindmap zieht mit.
        mind.beginDrag(root, at: .zero)
        mind.dragMoved(to: CGPoint(x: 400, y: -200))
        #expect(mind.drag?.moved.count == 4)
        mind.endDrag()
        #expect(mind.tree.root.position == MindVector(x: 400, y: -200))
        #expect(try fixture.center(of: root, in: mind) == CGPoint(x: 400, y: -200))
        #expect(try fixture.center(of: first, in: mind) == CGPoint(x: placed.x + 400, y: placed.y - 200))

        // Neu anordnen: der Ast, dann alles; das Thema bleibt an seinem Ort.
        mind.select(first)
        mind.rearrangeBranch()
        #expect(mind.tree.node(first)?.position == nil)
        let count = fixture.steps.count
        mind.rearrangeBranch()
        mind.rearrangeAll()
        #expect(fixture.steps.count == count, "nichts mehr von Hand gesetzt")
        #expect(mind.tree.root.position == MindVector(x: 400, y: -200))
    }

    @Test("Handschrift eines Knotens: Größe, Bild, Datei; dieselbe Zeichnung ist keine Änderung; leer entfernt sie")
    func ink() async throws {
        let fixture = try await MindFixture()
        let (board, mind) = try await fixture.open()
        let first = try fixture.add("", under: fixture.boardID, in: mind)
        let plain = try #require(mind.frame(of: first))
        let steps = fixture.steps.count
        let drawing = MindFixture.drawing(length: 600)
        mind.setInk(drawing, of: first)
        let size = try #require(mind.tree.node(first)?.inkSize?.cgSize)
        #expect(abs(size.width - MindPainter.maximumInkSize.width) < 0.01, "breite Handschrift wird verkleinert")
        #expect(try #require(mind.frame(of: first)).width > plain.width)
        #expect(fixture.steps.count == steps + 1 && fixture.steps.last?.inks[first]?.before == nil)
        mind.setInk(drawing, of: first)
        mind.setInk(MindFixture.drawing(), of: UUID())
        #expect(fixture.steps.count == steps + 1)
        await board.flush()
        let id = fixture.boardID
        let stored = try await fixture.service.perform { try $0.loadMindInk(nodeID: first, boardID: id) }
        #expect(stored == drawing.dataRepresentation())

        // Gleich große, andere Zeichnung: Der Baum bleibt, die Handschrift ändert sich.
        let other = PKDrawing(strokes: [BoardSupport.stroke(x: 20, y: 30, length: 600, created: 5)])
        mind.setInk(other, of: first)
        #expect(fixture.steps.count == steps + 2 && fixture.steps.last?.change.isEmpty == true)
        mind.apply(try #require(fixture.steps.last), isUndo: true)
        #expect(mind.inks[first]?.dataRepresentation() == drawing.dataRepresentation())

        mind.setInk(PKDrawing(), of: first)
        #expect(mind.tree.node(first)?.hasInk == false && mind.inks[first] == nil && mind.inkImages[first] == nil)
        await board.flush()
        #expect(!fixture.nodeFiles().contains(first.uuidString + ".data"))
        mind.apply(try #require(fixture.steps.last), isUndo: true)
        #expect(mind.tree.node(first)?.hasInk == true && mind.inks[first] != nil)

        // Erkennung im Hintergrund: einmal je Handschrift.
        await board.flush()
        #expect(await SearchIndexer.indexMissingNodes(of: id, service: fixture.service) == 1)
        #expect(await SearchIndexer.indexMissingNodes(of: id, service: fixture.service) == 0)
        #expect(await SearchIndexer.indexMissingNodes(of: UUID(), service: fixture.service) == 0)
    }

    @Test("Suche: Die Bibliothek findet Knotentext und erkannte Handschrift; der Treffer öffnet die Mindmap am Knoten")
    func search() async throws {
        let fixture = try await MindFixture()
        let id = fixture.boardID
        var (board, mind) = try await fixture.open()
        let first = try fixture.add("Strand", under: id, in: mind)
        let inner = try fixture.add("Sandburg", under: first, in: mind)
        let second = try fixture.add("", under: id, in: mind)
        mind.setInk(MindFixture.drawing(), of: second)
        mind.select(first)
        mind.toggleCollapsed()
        await board.close()
        try await fixture.service.perform { try $0.saveMindInkText("Gipfelkreuz", nodeID: second, boardID: id) }

        let library = fixture.library
        library.searchText = "sandburg"
        await library.runSearch()
        #expect(library.hitText(for: id)?.contains("Sandburg") == true)
        (board, mind) = try await fixture.open(query: library.route(for: id).searchQuery)
        let collapsed = try #require(mind.frame(of: first))
        #expect(board.marks == [SearchMark(frame: PageFrame(collapsed), origin: .node(first))], "im eingeklappten Ast zeigt der sichtbare Elternknoten die Fundstelle")
        #expect(board.startCamera?.center == CGPoint(x: collapsed.midX, y: collapsed.midY))
        #expect(mind.matches == [inner])

        library.searchText = "GIPFEL"
        await library.runSearch()
        #expect(library.hitText(for: id)?.contains("Gipfelkreuz") == true)
        (board, mind) = try await fixture.open(query: "gipfel strand")
        #expect(board.marks.count == 2 && board.marks.contains { $0.origin == .node(first) } && board.marks.contains { $0.origin == .node(second) })
        #expect(mind.inkTexts[second] == "Gipfelkreuz" && mind.outline.contains("\tGipfelkreuz"))
        (board, mind) = try await fixture.open(query: "nirgends")
        #expect(board.marks.isEmpty && mind.searchMarks().isEmpty)
    }

    @Test("Der Titel folgt dem Thema, solange beide gleich lauteten")
    func topicAndTitle() async throws {
        let fixture = try await MindFixture()
        let (board, mind) = try await fixture.open()
        mind.beginEditing(fixture.boardID)
        mind.updateDraft("Sommer")
        mind.endEditing()
        let followed = await fixture.wait { board.board?.title == "Sommer" }
        #expect(followed && fixture.reported.last?.title == "Sommer")
        let stored = try await fixture.service.perform { [id = fixture.boardID] in try $0.loadNote(id) }
        #expect(stored.title == "Sommer")
        await board.close()

        // Trägt die Mindmap einen eigenen Titel, bleibt er.
        await fixture.library.updateNote(
            fixture.boardID, title: "Reiseplanung", coverColorHex: "#378ADD", paper: PaperSettings(style: .blank, format: .a4Portrait), folderID: nil
        )
        let (again, other) = try await fixture.open()
        other.beginEditing(fixture.boardID)
        other.updateDraft("Winter")
        other.endEditing()
        await again.flush()
        try? await Task.sleep(for: .milliseconds(200))
        #expect(again.board?.title == "Reiseplanung")
        again.topicChanged(from: "Reiseplanung", to: "")
        again.topicChanged(from: "Reiseplanung", to: "Reiseplanung")
        try? await Task.sleep(for: .milliseconds(100))
        #expect(again.board?.title == "Reiseplanung")
    }

    @Test("Vorschaubild und PDF zeigen Knoten und Verbindungen; der belegte Bereich umfasst Knoten und freie Handschrift")
    func previewAndExport() async throws {
        let fixture = try await MindFixture()
        let (board, mind) = try await fixture.open()
        let first = try fixture.add("Strand", under: fixture.boardID, in: mind)
        _ = try fixture.add("Sandburg", under: first, in: mind)
        mind.select(first)
        mind.toggleCollapsed()
        let nodes = try #require(mind.bounds)
        #expect(board.occupied == nodes)

        let input = try #require(await board.renderInput())
        #expect(input.mind?.tree.nodes.count == 3 && input.mind?.layout.frames.count == 2)
        let pdf = try #require(PDFDocument(data: BoardRenderer.pdfData(input)))
        let text = pdf.string ?? ""
        #expect(text.contains("Urlaub") && text.contains("Strand") && !text.contains("Sandburg"), "eingeklappte Äste stehen nicht im PDF")
        #expect(text.contains("1"), "der Zähler steht im PDF")
        let image = BoardRenderer.image(input, width: 400)
        let topicPixels = AssignmentSupport.count(in: image) { red, _, blue, _ in
            blue > red + 0.2
        }
        #expect(topicPixels > 200, "das Thema ist in seiner Farbe gefüllt")
        let url = try #require(await board.exportPDF())
        #expect(FileManager.default.fileExists(atPath: url.path))

        // Freie Handschrift neben den Knoten zählt mit.
        let far = BoardSupport.stroke(x: 2000, y: 2000)
        let surface = BoardSurfaceFake()
        surface.connect(board)
        surface.strokes[TileID(x: 1, y: 1)] = [far]
        board.strokesChanged(in: [TileID(x: 1, y: 1)])
        #expect(try #require(board.occupied).contains(CGPoint(x: 2040, y: 2000)) && (try #require(board.occupied)).contains(nodes))
        await board.close()
        let stored = try await fixture.service.perform { [id = fixture.boardID] in try $0.loadNote(id) }
        #expect(stored.occupied.map(\.cgRect)?.contains(nodes) == true)
    }

    @Test("Prüfung der Ablage: Je Knoten gilt der jüngere Stand; beim Tippen und Verschieben bleibt der eigene")
    func reload() async throws {
        let fixture = try await MindFixture()
        let (board, mind) = try await fixture.open()
        let id = fixture.boardID
        let first = try fixture.add("Strand", under: id, in: mind)
        mind.select(first)
        await board.flush()

        // Ein anderes Gerät: neuer Knoten mit Handschrift, geänderter Text, gelöschter Knoten.
        let foreign = UUID()
        let late = Date(timeIntervalSince1970: 1_900_000_000)
        let drawing = MindFixture.drawing()
        try await fixture.service.perform { store in
            var added = MindNode(id: foreign, parentID: id, order: 9, text: "vom iPhone", modifiedAt: late)
            added.inkSize = MindVector(x: 120, y: 12)
            try store.saveMindNode(added, boardID: id)
            try store.saveMindInk(drawing.dataRepresentation(), nodeID: foreign, boardID: id)
            try store.saveMindInkText("Hafen", nodeID: foreign, boardID: id)
            try store.removeMindNode(first, boardID: id)
        }

        mind.beginEditing(id)
        await board.syncFromStorage()
        #expect(mind.tree.node(foreign) == nil, "beim Tippen bleibt der eigene Stand")
        mind.endEditing()
        mind.select(first)
        await board.syncFromStorage()
        #expect(await SyncSupport.wait { mind.tree.node(foreign) != nil }, "nach dem Tippen kommt der Stand der Ablage")
        #expect(mind.tree.node(foreign)?.text == "vom iPhone" && mind.inks[foreign] != nil && mind.inkTexts[foreign] == "Hafen")
        #expect(mind.tree.node(first) == nil && mind.selectedID == nil, "der dort gelöschte Knoten ist weg")
        #expect(mind.frame(of: foreign) != nil)
        let version = mind.version
        await board.syncFromStorage()
        #expect(mind.version == version, "ohne Änderung in der Ablage bleibt alles stehen")
    }

    @Test("Ein Fehler der Ablage wird gemeldet; die Änderung bleibt für den nächsten Versuch stehen")
    func storageError() async throws {
        let fixture = try await MindFixture()
        let (board, mind) = try await fixture.open()
        let directory = fixture.paths.mindNodes(fixture.boardID)
        // Eine Datei an der Stelle des Ordners der Knoten: Schreiben scheitert.
        try FileManager.default.removeItem(at: directory)
        try Data("x".utf8).write(to: directory)
        let first = try fixture.add("Strand", under: fixture.boardID, in: mind)
        await mind.flush()
        #expect(board.errorMessage != nil)
        // Auch das beim Ändern angestoßene Speichern abwarten; es meldet denselben Fehler.
        await mind.flush()
        board.errorMessage = nil
        try FileManager.default.removeItem(at: directory)
        await mind.flush()
        #expect(board.errorMessage == nil)
        #expect(fixture.nodeFiles() == [first.uuidString + ".json"], "beim nächsten Speichern nachgeholt")
    }
}
