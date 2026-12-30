//
//  AssignmentBookTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.3)
//
//  Zweck: Prüft die Auftragsliste als erste Seite eines Notizbuchs –
//  Reihenfolge der Zeilen, Umbruch auf mehrere Listenseiten, Lage der
//  Zeilen auf dem Papier und die Tippflächen einer Zeile.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Auftragsliste als erste Seite")
struct AssignmentBookTests {
    /// Baut einen Eintrag.
    ///
    /// - Parameters:
    ///   - kind: Art.
    ///   - page: Seitennummer.
    ///   - day: Tag im Januar 2027 oder `nil`.
    ///   - done: Sekunden nach dem Bezugsdatum, zu denen erledigt wurde, oder `nil`.
    ///   - note: Notiz.
    /// - Returns: Eintrag mit eigener Kennung.
    private func entry(_ kind: AssignmentKind, page: Int, day: Int? = nil, done: TimeInterval? = nil, note: String = "") -> AssignmentEntry {
        var assignment = Assignment(
            kind: kind, y: 100, createdAt: T.at(Double(page)),
            dueDay: day.map { CalendarDay(year: 2027, month: 1, day: $0) }, note: note
        )
        if let done {
            assignment.complete(note: "ok", now: T.at(done))
        }
        return AssignmentEntry(assignment: assignment, pageID: UUID(), pageNumber: page)
    }

    @Test("Zeilen: Abschnitte Aufträge und Delegationen, Offene nach Datum, ohne Datum in Seitenfolge, Erledigte darunter")
    func rows() {
        let late = entry(.own, page: 1, day: 20, note: "spät")
        let early = entry(.own, page: 5, day: 3, note: "früh")
        let undatedLater = entry(.own, page: 4, note: "ohne Datum, Seite 4")
        let undatedFirst = entry(.own, page: 2, note: "ohne Datum, Seite 2")
        let doneOld = entry(.own, page: 1, day: 1, done: 100, note: "früher erledigt")
        let doneNew = entry(.own, page: 3, done: 200, note: "zuletzt erledigt")
        let delegated = entry(.delegation, page: 2, day: 9)
        let rows = AssignmentBook.rows([late, doneOld, undatedLater, delegated, early, doneNew, undatedFirst])
        #expect(rows == [
            .heading(.own), .entry(early), .entry(late), .entry(undatedFirst), .entry(undatedLater), .entry(doneNew), .entry(doneOld),
            .heading(.delegation), .entry(delegated),
        ])
        #expect(AssignmentBook.rows([delegated]) == [.heading(.delegation), .entry(delegated)], "ein Abschnitt ohne Einträge entfällt")
        #expect(AssignmentBook.rows([]) == [.hint], "ohne Aufträge steht der Hinweis")
    }

    @Test("Umbruch: weitere Listenseiten, eine Überschrift steht nie allein am Seitenende")
    func pages() {
        let own = (1...5).map { entry(.own, page: $0, day: $0) }
        let delegated = (1...2).map { entry(.delegation, page: $0, day: $0) }
        let all = own + delegated
        // Schreibzeilen: Überschrift 2, 5 Aufträge, Überschrift 2, 2 Delegationen – zusammen 11.
        #expect(AssignmentBook.pages(all, linesPerPage: 11).count == 1)
        let split = AssignmentBook.pages(all, linesPerPage: 9)
        #expect(split == [
            [.heading(.own)] + own.map { .entry($0) }, [.heading(.delegation)] + delegated.map { .entry($0) },
        ], "die Überschrift der Delegationen rückt auf die nächste Seite")
        // Ein Abschnitt über das Seitenende hinaus beginnt dort wieder mit seiner Überschrift.
        let narrow = AssignmentBook.pages(all, linesPerPage: 5)
        #expect(narrow == [
            [.heading(.own)] + own.prefix(3).map { .entry($0) }, [.heading(.own)] + own.suffix(2).map { .entry($0) },
            [.heading(.delegation)] + delegated.map { .entry($0) },
        ])
        #expect(narrow.allSatisfy { $0.map(\.lineCount).reduce(0, +) <= 5 })
        #expect(AssignmentBook.pages([], linesPerPage: 10) == [[.hint]], "auch die leere Liste hat eine Seite")
        let entries = AssignmentBook.pages(all, linesPerPage: 0).flatMap { $0 }.filter { $0.lineCount == 1 }
        #expect(entries == all.map { .entry($0) }, "eine unbrauchbare Seitengröße verliert nichts")
        #expect(AssignmentBook.firstLines(of: split[0]) == [0, 2, 3, 4, 5, 6])
        #expect(split[0].allSatisfy(\.hasColumns) && !split[1].contains(where: \.hasColumns) && !AssignmentBookRow.hint.hasColumns)
    }

    @Test("Lage: eine Schreibzeile je Auftrag, auf der Lineatur, innerhalb der Seite")
    func layout() {
        let a4 = CGSize(width: 595, height: 842)
        let lined = AssignmentBookLayout(style: .lined, pageSize: a4)
        #expect(lined.pitch == PaperRuling.lineSpacing && lined.linesPerPage == 30)
        let lines = Set(PaperRuling.pattern(style: .lined, size: a4).segments.map { $0.start.y })
        #expect((0..<lined.linesPerPage).allSatisfy { lines.contains(lined.baseline($0)) } && lines.contains(lined.titleBaseline))
        #expect(lined.lineFrame(lined.linesPerPage - 1).maxY <= a4.height - PaperRuling.bottomMargin)
        #expect(lined.lineFrame(0).minY >= lined.titleBaseline && lined.lineFrame(1).minY == lined.lineFrame(0).maxY)

        let squared = AssignmentBookLayout(style: .squared, pageSize: a4)
        #expect(abs(squared.pitch - 2 * PaperRuling.gridSpacing) < 0.001)
        for line in 0..<squared.linesPerPage {
            let onGrid = squared.baseline(line) / PaperRuling.gridSpacing
            #expect(abs(onGrid - onGrid.rounded()) < 0.001, "auf Karos und Punkten sitzt die Schrift auf dem Raster")
        }
        #expect(squared.lineFrame(squared.linesPerPage - 1).maxY <= a4.height)
        #expect(AssignmentBookLayout(style: .dotted, pageSize: a4) == squared)
        #expect(AssignmentBookLayout(style: .blank, pageSize: a4).linesPerPage == lined.linesPerPage)
        #expect(AssignmentBookLayout(style: .lined, pageSize: CGSize(width: 100, height: 60)).linesPerPage == 3, "mindestens Überschrift und ein Eintrag")
        #expect(lined.signFrame(2).maxX <= lined.textMinX && lined.signFrame(2).midY == lined.lineFrame(2).midY)
        #expect(lined.lineFrame(2).contains(lined.signFrame(2)))
    }

    @Test("Spalten Mo bis So: auf jedem Papier bleibt für den Text die halbe Breite; Tippflächen ohne Lücke und Überschneidung", arguments: PaperFormat.allCases)
    func columns(format: PaperFormat) {
        let layout = AssignmentBookLayout(style: .lined, pageSize: format.size)
        #expect(layout.textMaxX(hasColumns: true) - layout.textMinX >= format.size.width / 2 - 0.001)
        #expect(layout.columnWidth >= 18 && layout.columnWidth <= AssignmentBookLayout.maximumColumnWidth)
        let cells = PlanWeekday.allCases.map { layout.cell($0, line: 3) }
        #expect(cells.count == 7 && zip(cells, cells.dropFirst()).allSatisfy { abs($0.maxX - $1.minX) < 0.001 })
        let zone = layout.entryZone(line: 3, hasColumns: true)
        #expect(zone.minX == 0 && abs(zone.maxX - cells[0].minX) < 0.001 && zone.contains(layout.signFrame(3)))
        #expect(cells[6].maxX <= format.size.width)
        #expect(layout.entryZone(line: 3, hasColumns: false) == layout.lineFrame(3), "Delegationen haben keine Spalten")
        #expect(layout.textMaxX(hasColumns: false) == format.size.width - layout.margin)
        #expect(layout.entryZone(line: 4, hasColumns: true).minY == zone.maxY)
    }
}
