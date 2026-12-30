//
//  ListPageTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.3)
//
//  Zweck: Prüft die Auftragsliste als erste Seite des Notizbuchs – Texte
//  und Zeichnung der Listenseite, Blättern (Liste, Listenseiten, erste und
//  letzte Seite), Tipp auf einen Eintrag, neue Seite aus der Liste,
//  Seitenanzeige, Miniatur der Übersicht und den PDF-Export mit und ohne
//  Liste.
//
//  Abhängigkeiten: Testing, Foundation, PDFKit, SwiftUI, UIKit,
//  SchreibwerkKern, Schreibwerk.
//

import Foundation
import PDFKit
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

@Suite("Auftragsliste als erste Seite des Notizbuchs")
struct ListPageTests {
    /// Notizbuch mit zwei Seiten und drei Aufträgen: ein offener auf Seite 1, eine Delegation und ein erledigter auf Seite 2.
    ///
    /// - Parameter kind: Art der Notiz.
    /// - Returns: Editor und die angelegten Aufträge.
    private func sample(kind: NoteKind = .notebook) throws -> (fixture: EditorFixture, items: [Assignment], pages: [UUID]) {
        let fixture = try EditorFixture(kind: kind)
        let first = fixture.note.pageIDs[0]
        let second = try fixture.store.addPage(to: fixture.note.id, at: nil, paper: nil, now: AssignmentSupport.at(1)).page.id
        let open = Assignment(
            kind: .own, y: 200, createdAt: AssignmentSupport.at(2), dueDay: CalendarDay(year: 2026, month: 12, day: 1), note: "Angebot schreiben"
        )
        let delegation = Assignment(kind: .delegation, y: 300, createdAt: AssignmentSupport.at(3), note: "Zaun streichen", recipient: "Bert")
        var done = Assignment(kind: .own, y: 400, createdAt: AssignmentSupport.at(4), note: "Rechnung prüfen")
        done.complete(note: "per Mail", now: AssignmentSupport.at(5))
        try fixture.store.saveAssignment(open, noteID: fixture.note.id, pageID: first)
        try fixture.store.saveAssignment(delegation, noteID: fixture.note.id, pageID: second)
        try fixture.store.saveAssignment(done, noteID: fixture.note.id, pageID: second)
        return (fixture, [open, delegation, done], [first, second])
    }

    /// `true` für rötliche Pixel (Zeichen eines Auftrags) – auch an geglätteten Kanten.
    private static let isReddish: (CGFloat, CGFloat, CGFloat, CGFloat) -> Bool = { red, green, blue, alpha in
        alpha > 0.8 && red > green + 0.25 && red > blue + 0.25
    }
    /// `true` für grünliche Pixel (Haken, Vermerk) – auch blass gezeichnet.
    private static let isGreenish: (CGFloat, CGFloat, CGFloat, CGFloat) -> Bool = { red, green, blue, alpha in
        alpha > 0.8 && green > red + 0.12 && green > blue + 0.08
    }
    /// `true` für die dunkle Schrift der Liste.
    private static let isInk: (CGFloat, CGFloat, CGFloat, CGFloat) -> Bool = { red, green, blue, alpha in
        alpha > 0.8 && red < 0.55 && green < 0.55 && blue < 0.7
    }

    /// Zählt die passenden Pixel in einem Ausschnitt eines Bilds mit einem Pixel je Punkt.
    ///
    /// - Parameters:
    ///   - image: Bild.
    ///   - rect: Ausschnitt in Punkt.
    ///   - matches: Bedingung an Rot, Grün, Blau und Deckkraft.
    /// - Returns: Anzahl der passenden Pixel.
    private func count(_ image: UIImage, _ rect: CGRect, _ matches: (CGFloat, CGFloat, CGFloat, CGFloat) -> Bool) -> Int {
        guard let part = image.cgImage?.cropping(to: rect.integral) else {
            return 0
        }
        return AssignmentSupport.count(in: UIImage(cgImage: part), where: matches)
    }

    /// Einträge einer Listenseite.
    ///
    /// - Parameter rows: Zeilen der Listenseite.
    /// - Returns: Einträge ohne Überschriften.
    private func entries(_ rows: [AssignmentBookRow]) -> [AssignmentEntry] {
        rows.compactMap { row in
            if case .entry(let entry) = row {
                return entry
            }
            return nil
        }
    }

    @Test("Texte: Notiz bzw. Empfänger in einer Zeile, gesprochen mit Art und Erledigt; Wochentage")
    func texts() {
        let open = Assignment(kind: .own, y: 1, createdAt: AssignmentSupport.at(0), note: " Angebot\neinholen ")
        #expect(AssignmentBookPainter.title(of: open) == "Angebot einholen")
        #expect(AssignmentBookPainter.spokenText(for: open) == "Auftrag, Angebot einholen")
        let delegation = Assignment(kind: .delegation, y: 1, createdAt: AssignmentSupport.at(0), note: "Zaun", recipient: "Bert")
        #expect(AssignmentBookPainter.title(of: delegation) == "Bert – Zaun")
        #expect(AssignmentBookPainter.title(of: Assignment(kind: .delegation, y: 1, createdAt: AssignmentSupport.at(0), recipient: "Bert")) == "Bert")
        var done = delegation
        done.complete(note: "per Mail", now: AssignmentSupport.at(1))
        #expect(AssignmentBookPainter.spokenText(for: done) == "Delegation, Bert – Zaun, Erledigt")

        #expect(AssignmentBookPainter.heading(for: .own) == "Aufträge" && AssignmentBookPainter.heading(for: .delegation) == "Delegationen")
        let shortNames = PlanWeekday.allCases.map { AssignmentBookPainter.shortName(of: $0) }
        #expect(shortNames == ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"])
        let german = Locale(identifier: "de_DE")
        #expect(AssignmentBookPainter.name(of: .monday, locale: german) == "Montag" && AssignmentBookPainter.name(of: .sunday, locale: german) == "Sonntag")
        #expect(AssignmentBookPainter.font(size: 15).pointSize == 15 && AssignmentBookPainter.font(size: 16, isBold: true).pointSize == 16)
    }

    @Test("Zeichnung: Papier, Zeichen, Prioritäten in ihrer Spalte, Erledigtes blasser, Überschriften, Seitenzähler")
    func drawing() throws {
        let size = PaperFormat.a4Portrait.size
        let layout = AssignmentBookLayout(style: .lined, pageSize: size)
        let page = UUID()
        var open = Assignment(kind: .own, y: 1, createdAt: AssignmentSupport.at(0), note: "Angebot")
        open.weekPlan[.tuesday] = .first
        var done = open.with(id: UUID())
        done.complete(note: "", now: AssignmentSupport.at(2))
        let delegation = Assignment(kind: .delegation, y: 1, createdAt: AssignmentSupport.at(0), note: "Zaun", recipient: "Bert")
        let rows: [AssignmentBookRow] = [.heading(.own)] + [open, done].map { .entry(AssignmentEntry(assignment: $0, pageID: page, pageNumber: 1)) }
            + [.heading(.delegation), .entry(AssignmentEntry(assignment: delegation, pageID: page, pageNumber: 1))]
        let image = AssignmentSupport.image(size: size) {
            let context = UIGraphicsGetCurrentContext()
            context.map { AssignmentBookPainter.draw(rows, layout: layout, style: .blank, pageNumber: 2, pageCount: 3, in: $0) }
        }
        // Papier: unter der Liste ist das Blatt weiß und deckend.
        let paper = AssignmentSupport.pixel(image, x: Int(size.width / 2), y: Int(size.height) - 6)
        #expect(paper.alpha == 1 && paper.red > 0.95 && paper.green > 0.95 && paper.blue > 0.95)
        // Schreibzeilen: Überschrift 0 und 1, offen 2, erledigt 3, Überschrift 4 und 5, Delegation 6.
        #expect(count(image, layout.signFrame(2), Self.isReddish) > 20)
        #expect(count(image, layout.signFrame(3), Self.isGreenish) > 5)
        // Dunkle Schrift nur in der Zelle mit Eintrag; der Rand der Zelle mit der Trennlinie bleibt außen vor.
        let inner = { (weekday: PlanWeekday, line: Int) in layout.cell(weekday, line: line).insetBy(dx: 3, dy: 2) }
        #expect(count(image, inner(.tuesday, 2), Self.isInk) > 5)
        #expect(count(image, inner(.monday, 2), Self.isInk) == 0 && count(image, inner(.wednesday, 2), Self.isInk) == 0)
        #expect(count(image, inner(.tuesday, 3), Self.isInk) < count(image, inner(.tuesday, 2), Self.isInk), "Erledigtes zeigt seinen Eintrag blasser")
        #expect(count(image, inner(.tuesday, 6), Self.isInk) == 0, "Delegationen haben keine Spalten")
        #expect(count(image, inner(.monday, 1), Self.isInk) > 3 && count(image, inner(.monday, 5), Self.isInk) == 0, "Wochentage stehen nur über den Aufträgen")
        // Seitenzähler „2 / 3“ rechts oben, Titel links.
        let right = layout.textMaxX(hasColumns: false)
        #expect(count(image, CGRect(x: right - 40, y: layout.titleBaseline - 16, width: 40, height: 16), Self.isInk) > 3)
        #expect(count(image, CGRect(x: layout.margin, y: layout.titleBaseline - 22, width: 150, height: 22), Self.isInk) > 40)

        // Leere Liste: Hinweis in mehreren Schreibzeilen, kein Zeichen.
        let empty = AssignmentSupport.image(size: size) {
            let context = UIGraphicsGetCurrentContext()
            context.map { AssignmentBookPainter.draw([.hint], layout: layout, style: .squared, pageNumber: 1, pageCount: 1, in: $0) }
        }
        let hint = CGRect(x: layout.margin, y: layout.lineFrame(0).minY, width: size.width - 2 * layout.margin, height: layout.pitch * 4)
        #expect(count(empty, hint, Self.isInk) > 40)
        #expect(count(empty, CGRect(origin: .zero, size: size), Self.isReddish) == 0)
        // Zu schmaler Platz: Es wird nichts gezeichnet, der rechte Rand bleibt der linke.
        #expect(AssignmentBookPainter.drawLine("Text", font: AssignmentBookPainter.font(size: 12), color: .black, x: 50, baseline: 20, maxX: 50) == 50)
        #expect(AssignmentBookPainter.drawLine("", font: AssignmentBookPainter.font(size: 12), color: .black, x: 50, baseline: 20, maxX: 90) == 50)
    }

    @Test("Wochentage eintragen: zwei schnelle Einträge hintereinander bleiben beide; „Leer“ nimmt weg; das Fenster lässt sie stehen (SW-55)")
    func plan() async throws {
        let (fixture, items, pages) = try sample()
        let model = fixture.model
        await model.open()
        await model.showList()
        // Die Liste zeigt noch den Stand vor dem ersten Eintrag.
        let shown = try #require(entries(model.listPages[0]).first { $0.assignment.id == items[0].id }).assignment
        model.assignments.plan(.first, on: .monday, for: shown, pageID: pages[0])
        model.assignments.plan(.third, on: .thursday, for: shown, pageID: pages[0])
        await model.assignments.waitForWrites()
        /// Abgelegter Stand des Auftrags.
        ///
        /// - Returns: Auftrag der ersten Seite.
        func stored() throws -> Assignment? {
            try fixture.store.loadAssignments(noteID: fixture.note.id, pageID: pages[0]).first
        }
        #expect(try stored()?.weekPlan[.monday] == .first && stored()?.weekPlan[.thursday] == .third)
        model.assignments.plan(nil, on: .monday, for: shown, pageID: pages[0])
        let version = model.assignments.listVersion
        model.assignments.plan(nil, on: .monday, for: shown, pageID: pages[0])
        #expect(model.assignments.listVersion == version, "ohne Änderung wird nichts geschrieben")
        await model.assignments.waitForWrites()
        #expect(try stored()?.weekPlan[.monday] == nil && stored()?.weekPlan[.thursday] == .third)
        await model.reloadList()
        #expect(entries(model.listPages[0]).first?.assignment.weekPlan[.thursday] == .third)
        // Ein jüngerer Stand von einem anderen Gerät geht dem eigenen vor.
        var newer = try #require(try stored())
        newer.note = "Von woanders"
        newer.modifiedAt = Date().addingTimeInterval(3600)
        #expect(model.assignments.latest(newer).note == "Von woanders")
        await model.close()
    }

    @Test("Notizbuch: Liste vor der ersten Seite, Blättern, erste und letzte Seite")
    func navigation() async throws {
        let (fixture, items, pages) = try sample()
        let model = fixture.model
        #expect(!model.hasList && !model.isListShown, "vor dem Öffnen ist die Art der Notiz nicht bekannt")
        await model.showList()
        #expect(!model.isListShown, "vor dem Laden lässt sich die Liste nicht aufschlagen")
        await model.open()
        #expect(model.hasList)
        #expect(model.currentPageID == pages[1], "ohne gemerkte Seite erscheint die letzte")
        #expect(model.isAtLast && !model.isAtFirst && model.canGoBack && !model.canGoForward)
        #expect(entries(model.listPages[0]).map(\.assignment.id) == [items[0].id, items[2].id, items[1].id], "Aufträge (offen, erledigt), dann Delegationen")
        #expect(model.listPages[0].first == .heading(.own))

        await model.goToFirst()
        #expect(model.isListShown && model.listPage == 0 && model.isAtFirst && !model.isAtLast)
        #expect(!model.canGoBack && model.canGoForward)
        #expect(model.currentPageID == pages[1], "die Seite darunter bleibt geladen")
        await model.goBack()
        #expect(model.listPage == 0)
        await model.goForward()
        #expect(!model.isListShown && model.pageIndex == 0, "nach der Liste folgt Seite 1")
        #expect(model.canGoBack && model.canGoForward && !model.isAtFirst)
        await model.goForward()
        #expect(model.pageIndex == 1 && model.isAtLast)
        await model.goBack()
        await model.goBack()
        #expect(model.isListShown, "vor Seite 1 steht die Liste")
        await model.goToLast()
        #expect(!model.isListShown && model.pageIndex == 1)
        await model.showList(page: 7)
        #expect(model.listPage == 0, "es gibt nur eine Listenseite")
        await model.goToPage(1)
        #expect(!model.isListShown, "eine Seite zu zeigen schlägt die Liste zu – auch die schon geladene")
        #expect(model.listPaper == fixture.note.defaultPaper)
        #expect(model.listLayout == AssignmentBookLayout(style: fixture.note.defaultPaper.style, pageSize: fixture.note.defaultPaper.format.size))
        await model.close()
    }

    @Test("Mehrere Listenseiten: Blättern innerhalb der Liste; die Liste folgt Änderungen")
    func severalPages() async throws {
        let fixture = try EditorFixture()
        let pageID = fixture.note.pageIDs[0]
        let model = fixture.model
        await model.open()
        #expect(model.listPages == [[.hint]] && !model.hasList, "ohne Aufträge gibt es keine Liste")
        await model.showList()
        #expect(!model.isListShown && !model.canGoBack)
        let capacity = model.listLayout.linesPerPage
        for index in 0..<capacity {
            try fixture.store.saveAssignment(
                Assignment(kind: .own, y: Double(40 + index * 30), createdAt: AssignmentSupport.at(Double(index)), note: "Auftrag \(index)"),
                noteID: fixture.note.id, pageID: pageID
            )
        }
        await model.showList(page: .max)
        #expect(model.listPages.count == 2)
        #expect(model.listPage == 1 && model.canGoBack && model.canGoForward)
        let version = model.listVersion
        await model.goBack()
        #expect(model.listPage == 0)
        await model.goForward()
        #expect(model.listPage == 1)
        await model.goForward()
        #expect(!model.isListShown && model.pageIndex == 0)

        // Aufträge verschwinden: Die zweite Listenseite gibt es nicht mehr, gezeigt wird die letzte vorhandene.
        await model.showList(page: 1)
        let kept = try #require(entries(model.listPages[0]).first)
        for entry in model.listPages.flatMap(entries) where entry.assignment.id != kept.assignment.id {
            model.assignments.remove(entry.assignment.id, pageID: pageID)
        }
        await model.assignments.waitForWrites()
        await model.waitForList()
        await model.reloadList()
        #expect(model.listPages.count == 1 && model.listPage == 0)
        #expect(model.listVersion > version)
        #expect(entries(model.listPages[0]).map(\.assignment.id) == [kept.assignment.id])

        // Mit dem letzten Auftrag verschwindet die Liste; stand sie offen, erscheint Seite 1 (SW-53).
        await model.addPage(after: pageID)
        await model.showList()
        #expect(model.isListShown && model.pageIndex == 1)
        model.assignments.remove(kept.assignment.id, pageID: pageID)
        await model.waitForList()
        #expect(!model.hasList && !model.isListShown && model.pageIndex == 0)
        #expect(model.isAtFirst && !model.canGoBack)

        // Mit dem ersten Auftrag kommt sie hinzu; die gezeigte Seite und die Seitenzahlen ändern sich nicht.
        await model.goToPage(1)
        _ = model.assignments.add(kind: .own, y: 80)
        await model.waitForList()
        #expect(model.hasList && !model.isListShown && model.pageIndex == 1 && model.pageCount == 2)
        await model.close()
    }

    @Test("Aufträge, die noch nicht geladen sind, gelten nicht als fehlend; ein Auftrag von einem anderen Gerät bringt die Liste")
    func pendingAndRemote() async throws {
        let fixture = try EditorFixture()
        let pageID = fixture.note.pageIDs[0]
        let model = fixture.model
        await model.open()
        #expect(!model.hasList)
        // Ein anderes Gerät legt auf einer Seite einen Auftrag an.
        let other = LibraryStore(root: fixture.store.paths.root)
        let task = Assignment(kind: .own, y: 90, createdAt: AssignmentSupport.at(1), note: "Von woanders")
        try other.saveAssignment(task, noteID: fixture.note.id, pageID: pageID)
        await model.syncFromStorage()
        #expect(model.hasList, "die Liste erscheint, sobald der Auftrag da ist")
        // Und erledigt es: Die Liste bleibt, denn auch Erledigtes zählt.
        var done = task
        done.complete(note: "", now: AssignmentSupport.at(5))
        try other.saveAssignment(done, noteID: fixture.note.id, pageID: pageID)
        await model.syncFromStorage()
        #expect(model.hasList)
        try other.removeAssignment(task.id, noteID: fixture.note.id, pageID: pageID)
        await model.syncFromStorage()
        #expect(!model.hasList)
        await model.close()
    }

    @Test("Tipp auf einen Eintrag zeigt seine Seite und hebt das Zeichen hervor; neue Seite aus der Liste wird Seite 1")
    func entryAndNewPage() async throws {
        let (fixture, items, pages) = try sample()
        let model = fixture.model
        await model.open()
        await model.showList()
        let first = try #require(entries(model.listPages[0]).first { $0.assignment.id == items[0].id })
        await model.showAssignment(first)
        #expect(!model.isListShown && model.currentPageID == pages[0] && model.assignments.highlightID == items[0].id)
        // Auftrag auf der schon geladenen Seite: Die Liste weicht trotzdem dem Blatt.
        await model.showList()
        await model.showAssignment(first)
        #expect(!model.isListShown && model.currentPageID == pages[0])

        await model.showList()
        await model.addPage()
        #expect(!model.isListShown && model.pageIndex == 0 && model.pageCount == 3)
        #expect(model.pageIDs[1] == pages[0], "die bisherige erste Seite folgt der neuen")
        #expect(entries(model.listPages[0]).first { $0.assignment.id == items[0].id }?.pageNumber == 2, "die Liste nennt die neue Seitennummer")
        await model.close()
    }

    @Test("Lose Notizen haben keine Auftragsliste")
    func looseNote() async throws {
        let (fixture, _, pages) = try sample(kind: .looseNote)
        let model = fixture.model
        await model.open()
        #expect(!model.hasList)
        await model.showList()
        await model.reloadList()
        #expect(!model.isListShown && model.listPages == [[.hint]])
        await model.goToFirst()
        #expect(model.currentPageID == pages[0] && model.isAtFirst && !model.canGoBack)
        await model.goBack()
        #expect(model.pageIndex == 0 && !model.isListShown)
        let url = try #require(await model.exportPDF(includesList: true))
        #expect(PDFDocument(url: url)?.pageCount == 2, "ohne Liste auch kein Listenblatt")
        await model.close()
    }

    @Test("PDF-Export: Auftragsliste als erstes Blatt, abschaltbar")
    func export() async throws {
        let (fixture, _, _) = try sample()
        let model = fixture.model
        await model.open()
        let with = try #require(await model.exportPDF(includesList: true))
        let document = try #require(PDFDocument(url: with))
        #expect(document.pageCount == 3)
        #expect(document.page(at: 0)?.string?.contains("Auftragsliste") == true)
        #expect(document.page(at: 0)?.string?.contains("Angebot schreiben") == true)
        #expect(document.page(at: 0)?.bounds(for: .mediaBox).size == model.listLayout.pageSize)
        let without = try #require(await model.exportPDF())
        let plain = try #require(PDFDocument(url: without))
        #expect(plain.pageCount == 2)
        #expect(plain.page(at: 0)?.string?.contains("Auftragsliste") != true)
        #expect(NoteEditorView.exportListKey == "editor.exportAssignmentList")
        // Ein Blatt vorweg ohne Seiten dahinter bestimmt die Größe des Dokuments.
        let lone = PDFExporter.data(for: [], leading: [PDFExporter.LeadingSheet(size: CGSize(width: 200, height: 300)) { _ in }])
        #expect(PDFDocument(data: lone)?.page(at: 0)?.bounds(for: .mediaBox).size == CGSize(width: 200, height: 300))
        await model.close()
    }

    @Test("Seitenanzeige: Seitenzahl, auf der Liste „Aufträge“ mit Zähler der Listenseiten")
    func positionText() {
        #expect(PageBar.positionText(listPage: nil, listCount: 1, pageIndex: 2, pageCount: 12) == "3 / 12")
        #expect(PageBar.positionText(listPage: nil, listCount: 1, pageIndex: 0, pageCount: 0) == "0 / 0")
        #expect(PageBar.positionText(listPage: 0, listCount: 1, pageIndex: 2, pageCount: 12) == "Aufträge")
        #expect(PageBar.positionText(listPage: 1, listCount: 3, pageIndex: 2, pageCount: 12) == "Aufträge 2/3")
    }

    @Test("Ansichten: Blatt der Liste, Liste im Editor, Miniatur in der Übersicht, Seitenleiste")
    func views() async throws {
        let (fixture, _, _) = try sample()
        let model = fixture.model
        await model.open()
        await model.showList()
        let rows = model.listPages[0]
        #expect(AssignmentBookView.entryNumber(at: 1, in: rows) == 1, "die Überschrift zählt nicht")
        #expect(AssignmentBookView.entryNumber(at: 2, in: rows) == 2)
        #expect(AssignmentBookView.entryNumber(at: 0, in: rows) == 0)
        #expect(AssignmentBookView.fittedWidth(in: 400, pageWidth: 595) == 400 - 2 * AssignmentBookView.edge)
        #expect(AssignmentBookView.fittedWidth(in: 2000, pageWidth: 595) == 595 * 1.5, "auf breiter Fläche höchstens anderthalbfach")
        #expect(AssignmentBookView.fittedWidth(in: 100, pageWidth: 595) == 120)
        #expect(AssignmentBookView.zoomed(from: 1, by: 2) == 2)
        #expect(AssignmentBookView.zoomed(from: 2, by: 4) == 3)
        #expect(AssignmentBookView.zoomed(from: 1, by: 0.2) == 1)

        Support.render(AssignmentBookSheet(rows: rows, layout: model.listLayout, style: .lined, pageNumber: 1, pageCount: 2), size: CGSize(width: 300, height: 440))
        await Support.renderAndWait(AssignmentBookView(model: model), size: CGSize(width: 700, height: 900))
        await Support.renderAndWait(PageOverview(model: model, layout: .grid, width: 700) {}, size: CGSize(width: 700, height: 900))
        Support.render(PageOverview(model: model, layout: .strip) {}, size: CGSize(width: 164, height: 900))
        Support.render(PageBar(model: model, isOverviewShown: false) {}, size: CGSize(width: 500, height: 80))
        await model.goToLast()
        Support.render(PageBar(model: model, isOverviewShown: true) {}, size: CGSize(width: 320, height: 80))

        let empty = try EditorFixture()
        await empty.model.open()
        await empty.model.showList()
        await Support.renderAndWait(AssignmentBookView(model: empty.model), size: CGSize(width: 390, height: 700))
        await empty.model.close()
        await model.close()
    }
}
