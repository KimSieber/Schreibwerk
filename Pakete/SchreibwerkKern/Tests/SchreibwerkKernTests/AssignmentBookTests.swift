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
        // 9 Zeilen: Ü, 5 Aufträge, Ü, 2 Delegationen.
        #expect(AssignmentBook.pages(all, rowsPerPage: 20).count == 1)
        let split = AssignmentBook.pages(all, rowsPerPage: 7)
        #expect(split.count == 2)
        #expect(split[0] == [.heading(.own)] + own.map { .entry($0) }, "die Überschrift der Delegationen rückt auf die nächste Seite")
        #expect(split[1] == [.heading(.delegation)] + delegated.map { .entry($0) })
        let narrow = AssignmentBook.pages(all, rowsPerPage: 4)
        #expect(narrow.map(\.count) == [4, 4, 1], "hinter der Überschrift passt noch ein Eintrag")
        #expect(narrow.flatMap { $0 } == AssignmentBook.rows(all), "nichts geht verloren, nichts steht doppelt")
        #expect(AssignmentBook.pages([], rowsPerPage: 10) == [[.hint]], "auch die leere Liste hat eine Seite")
        #expect(AssignmentBook.pages(all, rowsPerPage: 0).flatMap { $0 } == AssignmentBook.rows(all), "eine unbrauchbare Seitengröße verliert nichts")
        #expect(AssignmentBook.pages(all, rowsPerPage: 1).allSatisfy { $0.count <= 2 })
    }

    @Test("Lage: Zeilen sitzen auf der Lineatur und bleiben auf der Seite")
    func layout() {
        let a4 = CGSize(width: 595, height: 842)
        let lined = AssignmentBookLayout(style: .lined, pageSize: a4)
        #expect(lined.pitch == PaperRuling.lineSpacing)
        #expect(lined.rowHeight == 2 * PaperRuling.lineSpacing)
        #expect(lined.rowsPerPage == 15)
        // Jede Schreibzeile einer Zeile liegt auf einer Linie des Papiers.
        let lines = Set(PaperRuling.pattern(style: .lined, size: a4).segments.map { $0.start.y })
        for row in 0..<lined.rowsPerPage {
            #expect(lines.contains(lined.baseline(row: row, line: 0)))
            #expect(lines.contains(lined.baseline(row: row, line: 1)))
        }
        #expect(lines.contains(lined.titleBaseline))
        #expect(lined.rowFrame(lined.rowsPerPage - 1).maxY <= a4.height - PaperRuling.bottomMargin)
        #expect(lined.rowFrame(0).minY >= lined.titleBaseline)
        #expect(lined.rowFrame(1).minY == lined.rowFrame(0).maxY)

        let squared = AssignmentBookLayout(style: .squared, pageSize: a4)
        #expect(abs(squared.pitch - 2 * PaperRuling.gridSpacing) < 0.001)
        #expect(squared.rowsPerPage == 12)
        let step = PaperRuling.gridSpacing
        for row in 0..<squared.rowsPerPage {
            let onGrid = squared.baseline(row: row, line: 1) / step
            #expect(abs(onGrid - onGrid.rounded()) < 0.001, "auf Karos und Punkten sitzt die Schrift auf dem Raster")
        }
        #expect(squared.rowFrame(squared.rowsPerPage - 1).maxY <= a4.height)
        #expect(AssignmentBookLayout(style: .dotted, pageSize: a4) == squared)
        #expect(AssignmentBookLayout(style: .blank, pageSize: a4).rowsPerPage == lined.rowsPerPage)

        let small = AssignmentBookLayout(style: .lined, pageSize: CGSize(width: 420, height: 595))
        #expect(small.rowsPerPage == 9)
        #expect(AssignmentBookLayout(style: .lined, pageSize: CGSize(width: 100, height: 60)).rowsPerPage == 2, "mindestens Überschrift und ein Eintrag")
        #expect(lined.signFrame(row: 2).maxX <= lined.textMinX)
        #expect(lined.signFrame(row: 2).midY == lined.rowFrame(2).midY)
        #expect(lined.textMaxX <= a4.width - lined.margin)
    }

    @Test("Tippflächen: Zeichen und Text teilen die Zeile ohne Lücke und ohne Überschneidung")
    func zones() {
        let layout = AssignmentBookLayout(style: .lined, pageSize: CGSize(width: 595, height: 842))
        let sign = layout.signZone(row: 1), text = layout.textZone(row: 1)
        #expect(sign.minX == 0, "die Tippfläche des Zeichens reicht bis zum Blattrand")
        #expect(sign.maxX == text.minX)
        #expect(text.maxX == 595)
        #expect(sign.union(text) == layout.rowFrame(1))
        #expect(sign.contains(layout.signFrame(row: 1)))
        #expect(sign.width >= 44 && sign.height >= 44, "groß genug für einen Finger")
        #expect(layout.signZone(row: 2).minY == sign.maxY)
    }
}
