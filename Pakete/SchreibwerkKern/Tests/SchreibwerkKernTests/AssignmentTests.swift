//
//  AssignmentTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Prüft die Aufträge – Kalendertag, Datei mit unbekannten
//  Feldern, Erledigen und Wiederöffnen, Anordnung der Zeichen am Rand,
//  Listenabfrage, Ablage (lesen, schreiben, entfernen, Seite kopieren und
//  löschen, Empfänger), Konfliktkopien und Suche.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Aufträge: Modell")
struct AssignmentModelTests {
    @Test("Kalendertag: Schreibweise, Reihenfolge, Umrechnung")
    func calendarDay() throws {
        let day = CalendarDay(year: 2026, month: 12, day: 24)
        #expect(day.text == "2026-12-24")
        #expect(CalendarDay("2026-12-24") == day)
        #expect(CalendarDay(year: 987, month: 1, day: 5).text == "0987-01-05")
        for wrong in ["", "2026-12", "2026-13-01", "2026-00-10", "2026-12-32", "2026-12-00", "26-12-24", "2026-1-24", "2026-12-2x", "2026/12/24"] {
            #expect(CalendarDay(wrong) == nil)
        }
        #expect(CalendarDay(year: 2026, month: 12, day: 24) < CalendarDay(year: 2026, month: 12, day: 25))
        #expect(CalendarDay(year: 2026, month: 11, day: 30) < CalendarDay(year: 2026, month: 12, day: 1))
        #expect(CalendarDay(year: 2025, month: 12, day: 31) < CalendarDay(year: 2026, month: 1, day: 1))
        #expect(!(day < day))

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        let noon = try #require(day.date(in: calendar))
        #expect(CalendarDay(noon, calendar: calendar) == day)
        var far = Calendar(identifier: .gregorian)
        far.timeZone = try #require(TimeZone(identifier: "Pacific/Auckland"))
        #expect(CalendarDay(try #require(day.date(in: far)), calendar: far) == day)

        let data = try StorageCoding.encode([day])
        #expect(String(decoding: data, as: UTF8.self).contains("\"2026-12-24\""))
        #expect(try StorageCoding.decode([CalendarDay].self, from: data, name: "t") == [day])
        #expect(throws: StorageError.unreadable("t")) {
            try StorageCoding.decode([CalendarDay].self, from: Data("[\"morgen\"]".utf8), name: "t")
        }
    }

    @Test("Beliebige JSON-Werte bleiben beim Lesen und Schreiben erhalten")
    func jsonValue() throws {
        let text = #"{"a":null,"b":true,"c":3,"d":1.5,"e":"x","f":[1,"zwei",{"g":false}],"h":{"i":[]}}"#
        let value = try StorageCoding.decode(JSONValue.self, from: Data(text.utf8), name: "t")
        #expect(value == .object([
            "a": .null, "b": .bool(true), "c": .integer(3), "d": .number(1.5), "e": .string("x"),
            "f": .array([.integer(1), .string("zwei"), .object(["g": .bool(false)])]),
            "h": .object(["i": .array([])])
        ]))
        let again = try StorageCoding.decode(JSONValue.self, from: try StorageCoding.encode(value), name: "t")
        #expect(again == value)
        #expect(AnyCodingKey(intValue: 3) == nil)
        #expect(AnyCodingKey(stringValue: "x") == AnyCodingKey("x"))
        #expect(AnyCodingKey("x").intValue == nil)
    }

    @Test("Datei eines Auftrags: alle Felder, Vorgaben für fehlende, unbekannte Felder bleiben erhalten")
    func coding() throws {
        var assignment = Assignment(kind: .delegation, y: 312.5, createdAt: T.at(10), dueDay: CalendarDay(year: 2026, month: 12, day: 24), note: "Angebot einholen", recipient: "Frau Maier")
        assignment.complete(note: "erledigt per Mail", now: T.at(50))
        let data = try StorageCoding.encode(assignment)
        let text = String(decoding: data, as: UTF8.self)
        for part in ["\"kind\" : \"delegation\"", "\"dueDay\" : \"2026-12-24\"", "\"recipient\" : \"Frau Maier\"", "\"completionNote\" : \"erledigt per Mail\"", "\"formatVersion\" : 1", "\"y\" : 312.5"] {
            #expect(text.contains(part), "fehlt: \(part)")
        }
        #expect(try StorageCoding.decode(Assignment.self, from: data, name: "t") == assignment)

        let id = UUID()
        let minimal = #"{"id":"\#(id.uuidString)","kind":"own","y":40,"createdAt":"2026-01-01T00:00:10Z"}"#
        let read = try StorageCoding.decode(Assignment.self, from: Data(minimal.utf8), name: "t")
        #expect(read.id == id && read.kind == .own && read.y == 40)
        #expect(read.createdAt == T.at(10) && read.modifiedAt == T.at(10))
        #expect(read.dueDay == nil && read.note.isEmpty && read.recipient.isEmpty && read.completedAt == nil && read.completionNote.isEmpty)
        #expect(read.formatVersion == 1 && read.unknownFields.isEmpty && !read.isDone)

        let future = #"{"id":"\#(id.uuidString)","kind":"own","y":40,"createdAt":"2026-01-01T00:00:10Z","modifiedAt":"2026-01-01T00:00:20Z","plannedDay":"2026-12-22","week":{"slot":3},"note":"Bericht"}"#
        var kept = try StorageCoding.decode(Assignment.self, from: Data(future.utf8), name: "t")
        #expect(kept.unknownFields == ["plannedDay": .string("2026-12-22"), "week": .object(["slot": .integer(3)])])
        kept.note = "Bericht schreiben"
        let written = String(decoding: try StorageCoding.encode(kept), as: UTF8.self)
        #expect(written.contains("\"plannedDay\" : \"2026-12-22\"") && written.contains("\"slot\" : 3"))
        #expect(written.contains("\"note\" : \"Bericht schreiben\""))
        #expect(try StorageCoding.decode(Assignment.self, from: Data(written.utf8), name: "t") == kept)

        kept.unknownFields["note"] = .string("darf das bekannte Feld nicht überschreiben")
        let guarded = try StorageCoding.decode(Assignment.self, from: try StorageCoding.encode(kept), name: "t")
        #expect(guarded.note == "Bericht schreiben" && guarded.unknownFields["note"] == nil)

        for broken in [#"{"kind":"own","y":1,"createdAt":"2026-01-01T00:00:10Z"}"#, #"{"id":"\#(id.uuidString)","kind":"anders","y":1,"createdAt":"2026-01-01T00:00:10Z"}"#, "[]"] {
            #expect(throws: StorageError.unreadable("t")) {
                try StorageCoding.decode(Assignment.self, from: Data(broken.utf8), name: "t")
            }
        }
    }

    @Test("Erledigen, Wiederöffnen, Suchtext und neue Kennung")
    func completion() {
        var assignment = Assignment(kind: .own, y: 100, createdAt: T.at(0), note: " Bericht ", recipient: "wird bei eigenen nicht gesucht")
        #expect(!assignment.isDone && assignment.shownCompletionNote.isEmpty)
        #expect(assignment.searchText == "Bericht")
        assignment.complete(note: " abgegeben ", now: T.at(30))
        #expect(assignment.isDone && assignment.completedAt == T.at(30) && assignment.modifiedAt == T.at(30))
        #expect(assignment.shownCompletionNote == "abgegeben")
        #expect(assignment.searchText == "Bericht\nabgegeben")
        assignment.complete(note: "abgegeben am Montag", now: T.at(40))
        #expect(assignment.completedAt == T.at(30) && assignment.modifiedAt == T.at(40))
        assignment.reopen(now: T.at(60))
        #expect(!assignment.isDone && assignment.modifiedAt == T.at(60))
        #expect(assignment.completionNote == "abgegeben am Montag" && assignment.shownCompletionNote.isEmpty)
        #expect(assignment.searchText == "Bericht")

        var delegation = Assignment(kind: .delegation, y: 5, createdAt: T.at(0), note: "", recipient: "Herr Öz")
        delegation.unknownFields = ["x": .integer(1)]
        delegation.complete(note: "", now: T.at(5))
        #expect(delegation.searchText == "Herr Öz")
        let newID = UUID()
        let copy = delegation.with(id: newID, now: T.at(90))
        #expect(copy.id == newID && copy.modifiedAt == T.at(90) && copy.createdAt == T.at(0))
        #expect(copy.kind == .delegation && copy.recipient == "Herr Öz" && copy.completedAt == T.at(5) && copy.unknownFields == ["x": .integer(1)])
        #expect(delegation.with(id: newID).modifiedAt == T.at(5))
    }

    @Test("Zeitpunkte gelten auf ganze Sekunden, wie die Ablage sie schreibt")
    func wholeSeconds() throws {
        var assignment = Assignment(kind: .own, y: 1, createdAt: T.at(10.9))
        #expect(assignment.createdAt == T.at(10) && assignment.modifiedAt == T.at(10))
        assignment.complete(note: "", now: T.at(20.999))
        #expect(assignment.completedAt == T.at(20) && assignment.modifiedAt == T.at(20))
        assignment.modifiedAt = T.at(30.5)
        assignment.createdAt = T.at(11.7)
        #expect(assignment.modifiedAt == T.at(30) && assignment.createdAt == T.at(11))
        assignment.reopen(now: T.at(40.2))
        #expect(assignment.completedAt == nil && assignment.modifiedAt == T.at(40))
        #expect(assignment.with(id: UUID(), now: T.at(50.6)).modifiedAt == T.at(50))
        #expect(try StorageCoding.decode(Assignment.self, from: try StorageCoding.encode(assignment), name: "t") == assignment)
        #expect(T.at(-0.5).wholeSeconds == T.at(-1))
    }
}

@Suite("Aufträge: Zeichen am Seitenrand")
struct AssignmentLayoutTests {
    /// Seite im Format A4 hochkant.
    let page = PageSize(width: 595, height: 842)

    @Test("Ein Zeichen steht in festem Abstand zur Blattkante auf der Höhe der Stelle")
    func single() {
        let assignment = Assignment(kind: .own, y: 300, createdAt: T.at(0))
        let placed = AssignmentLayout.placements(for: [assignment], pageSize: page)
        #expect(placed.count == 1)
        #expect(placed[0].id == assignment.id)
        #expect(placed[0].sign == PageFrame(x: 6, y: 289, width: 22, height: 22))
        #expect(placed[0].note == nil && placed[0].bounds == placed[0].sign)
        #expect(AssignmentLayout.placements(for: [], pageSize: page).isEmpty)
    }

    @Test("Zeichen auf gleicher Höhe rücken nebeneinander, entfernte teilen sich die erste Spalte")
    func columns() {
        let first = Assignment(kind: .own, y: 300, createdAt: T.at(0))
        let second = Assignment(kind: .delegation, y: 300, createdAt: T.at(1))
        let third = Assignment(kind: .own, y: 310, createdAt: T.at(2))
        let below = Assignment(kind: .own, y: 330, createdAt: T.at(3))
        let placed = AssignmentLayout.placements(for: [below, third, second, first], pageSize: page)
        #expect(placed.map(\.id) == [first.id, second.id, third.id, below.id])
        #expect(placed[0].sign.x == 6 && placed[1].sign.x == 32 && placed[2].sign.x == 58)
        #expect(placed[2].sign.y == 299)
        #expect(placed[3].sign.x == 6 && placed[3].sign.y == 319)
        let near = Assignment(kind: .own, y: 325, createdAt: T.at(4))
        #expect(AssignmentLayout.placements(for: [first, near], pageSize: page)[1].sign.x == 32)
        let clear = Assignment(kind: .own, y: 326, createdAt: T.at(4))
        #expect(AssignmentLayout.placements(for: [first, clear], pageSize: page)[1].sign.x == 6)
    }

    @Test("Zeichen bleiben ganz auf dem Blatt")
    func clamped() {
        let top = Assignment(kind: .own, y: -40, createdAt: T.at(0))
        let bottom = Assignment(kind: .own, y: 2000, createdAt: T.at(1))
        let placed = AssignmentLayout.placements(for: [top, bottom], pageSize: page)
        #expect(placed[0].sign.y == 0 && placed[1].sign.y == 820)
        #expect(AssignmentLayout.placements(for: [bottom], pageSize: PageSize(width: 10, height: 10))[0].sign.y == 0)
    }

    @Test("Der Erledigungsvermerk bekommt zwei Zeilen unter dem Zeichen; Nachbarn weichen aus")
    func note() {
        var done = Assignment(kind: .own, y: 300, createdAt: T.at(0))
        done.complete(note: "abgegeben", now: T.at(5))
        var silent = Assignment(kind: .own, y: 500, createdAt: T.at(1))
        silent.complete(note: "  ", now: T.at(5))
        let under = Assignment(kind: .own, y: 330, createdAt: T.at(2))
        let placed = AssignmentLayout.placements(for: [done, silent, under], pageSize: page)
        #expect(placed[0].note == PageFrame(x: 6, y: 312, width: 74, height: 17))
        #expect(placed[0].bounds == PageFrame(x: 6, y: 289, width: 74, height: 40))
        #expect(placed[1].id == under.id && placed[1].sign.x == 84)
        #expect(placed[2].id == silent.id && placed[2].note == nil)
    }
}

@Suite("Aufträge: Listen")
struct AssignmentListTests {
    /// Baut einen Eintrag.
    ///
    /// - Parameters:
    ///   - kind: Art.
    ///   - page: Seitenzahl.
    ///   - y: Höhe auf der Seite.
    ///   - due: Datum als Text oder `nil`.
    ///   - recipient: Empfänger.
    ///   - done: erledigt.
    ///   - note: Notiz.
    /// - Returns: Eintrag.
    func entry(_ kind: AssignmentKind = .own, page: Int, y: Double = 100, due: String? = nil, recipient: String = "", done: Bool = false, note: String = "") -> AssignmentEntry {
        var assignment = Assignment(kind: kind, y: y, createdAt: T.at(y), dueDay: due.flatMap { CalendarDay($0) }, note: note, recipient: recipient)
        if done {
            assignment.complete(note: "", now: T.at(900))
        }
        return AssignmentEntry(assignment: assignment, pageID: UUID(), pageNumber: page)
    }

    @Test("Sortierung: Datum aufsteigend, ohne Datum danach in Seitenreihenfolge")
    func ordering() {
        let late = entry(page: 1, due: "2026-12-30", note: "spät")
        let early = entry(page: 5, due: "2026-12-01", note: "früh")
        let sameDayLaterPage = entry(page: 6, due: "2026-12-01", note: "früh, Seite 6")
        let undatedPage3 = entry(page: 3, y: 50, note: "ohne, Seite 3")
        let undatedPage2Low = entry(page: 2, y: 400, note: "ohne, Seite 2 unten")
        let undatedPage2High = entry(page: 2, y: 20, note: "ohne, Seite 2 oben")
        let sorted = AssignmentList.ordered([undatedPage3, late, undatedPage2Low, sameDayLaterPage, early, undatedPage2High])
        #expect(sorted.map(\.assignment.note) == ["früh", "früh, Seite 6", "spät", "ohne, Seite 2 oben", "ohne, Seite 2 unten", "ohne, Seite 3"])

        let page = UUID()
        let first = AssignmentEntry(assignment: Assignment(kind: .own, y: 10, createdAt: T.at(1), note: "a"), pageID: page, pageNumber: 1)
        let second = AssignmentEntry(assignment: Assignment(kind: .own, y: 10, createdAt: T.at(2), note: "b"), pageID: page, pageNumber: 1)
        #expect(AssignmentList.ordered([second, first]).map(\.assignment.note) == ["a", "b"])
        let twin = AssignmentEntry(assignment: first.assignment.with(id: UUID()), pageID: page, pageNumber: 1)
        let pair = AssignmentList.ordered([twin, first])
        #expect(pair[0].id < pair[1].id)
        #expect(first.id == page.uuidString + "/" + first.assignment.id.uuidString)
    }

    @Test("Art und Filter: offen ist Vorgabe, erledigt, alle")
    func filter() {
        let open = entry(page: 1, note: "offen")
        let done = entry(page: 2, done: true, note: "erledigt")
        let delegation = entry(.delegation, page: 1, recipient: "Anna")
        let all = [open, done, delegation]
        #expect(AssignmentQuery(kind: .own) == AssignmentQuery(kind: .own, filter: .open, grouping: .none))
        #expect(AssignmentList.sections(all, query: AssignmentQuery(kind: .own)).map { $0.entries.map(\.assignment.note) } == [["offen"]])
        #expect(AssignmentList.sections(all, query: AssignmentQuery(kind: .own, filter: .done)).first?.entries == [done])
        #expect(AssignmentList.sections(all, query: AssignmentQuery(kind: .own, filter: .all)).first?.entries.count == 2)
        #expect(AssignmentList.sections(all, query: AssignmentQuery(kind: .own, filter: .all, grouping: .recipient)).count == 1)
        #expect(AssignmentList.sections(all, query: AssignmentQuery(kind: .delegation)).first?.entries == [delegation])
        #expect(AssignmentList.sections(all, query: AssignmentQuery(kind: .delegation)).first?.recipient == nil)
        #expect(AssignmentList.sections(all, query: AssignmentQuery(kind: .delegation, filter: .done)).isEmpty)
        #expect(AssignmentList.count(all, kind: .own, filter: .open) == 1)
        #expect(AssignmentList.count(all, kind: .own, filter: .all) == 2)
        #expect(AssignmentList.count(all, kind: .delegation, filter: .done) == 0)
        #expect(AssignmentFilter.allCases.count == 3 && AssignmentGrouping.allCases.count == 2)
    }

    @Test("Delegationen nach Empfänger gruppiert: alphabetisch, ohne Empfänger zuletzt, Schreibweisen zusammengefasst")
    func grouping() {
        let entries = [
            entry(.delegation, page: 1, due: "2026-12-20", recipient: "Zoe", note: "z1"),
            entry(.delegation, page: 1, recipient: "", note: "ohne"),
            entry(.delegation, page: 2, due: "2026-12-10", recipient: " anna ", note: "a2"),
            entry(.delegation, page: 3, due: "2026-12-05", recipient: "Anna", note: "a1"),
            entry(.delegation, page: 4, recipient: "Émile", note: "e1")
        ]
        let sections = AssignmentList.sections(entries, query: AssignmentQuery(kind: .delegation, grouping: .recipient))
        #expect(sections.map(\.recipient) == ["Anna", "Émile", "Zoe", nil])
        #expect(sections.map { $0.entries.map(\.assignment.note) } == [["a1", "a2"], ["e1"], ["z1"], ["ohne"]])
        #expect(sections.map(\.id) == ["anna", "emile", "zoe", ""])
        let flat = AssignmentList.sections(entries, query: AssignmentQuery(kind: .delegation))
        #expect(flat.count == 1 && flat[0].entries.map(\.assignment.note) == ["a1", "a2", "z1", "ohne", "e1"])
        #expect(AssignmentList.recipientKey("  ÄNNE ") == "anne")
    }

    @Test("Vorschläge für Empfänger: Anfang zuerst, ohne die Eingabe selbst, begrenzt")
    func suggestions() {
        let known = ["Anna", "Hanna", "Annette", "Bert", "Zoe"]
        #expect(AssignmentList.suggestions(from: known, for: "") == known)
        #expect(AssignmentList.suggestions(from: known, for: "", limit: 2) == ["Anna", "Hanna"])
        #expect(AssignmentList.suggestions(from: known, for: "ann") == ["Anna", "Annette", "Hanna"])
        #expect(AssignmentList.suggestions(from: known, for: " ANNA ") == ["Hanna"])
        #expect(AssignmentList.suggestions(from: known, for: "x").isEmpty)
    }
}

@Suite("Aufträge: Ablage")
struct AssignmentStoreTests {
    /// Legt eine Ablage mit einer Notiz und zwei Seiten an.
    ///
    /// - Returns: Test-Ablage, Notiz und Kennungen der beiden Seiten.
    func fixture() throws -> (temp: TempStorage, note: NoteMetadata, pages: [UUID]) {
        let temp = TempStorage()
        try temp.store.prepare(now: T.at(0))
        let created = try temp.store.createNote(kind: .notebook, title: "Besprechung", coverColorHex: "#1D9E75", now: T.at(0))
        let added = try temp.store.addPage(to: created.id, at: nil, paper: nil, now: T.at(1))
        return (temp, added.note, added.note.pageIDs)
    }

    @Test("Pfade und Dateinamen")
    func paths() {
        let id = UUID()
        #expect(StoragePaths.assignmentFileName(id) == id.uuidString + ".json")
        #expect(StoragePaths.assignmentID(ofFile: id.uuidString + ".json")?.id == id)
        #expect(StoragePaths.assignmentID(ofFile: id.uuidString + ".json")?.isCopy == false)
        #expect(StoragePaths.assignmentID(ofFile: id.uuidString + ".JSON")?.isCopy == false)
        for copy in [" 2.json", " (Konfliktkopie).json", "-conflict.json", "_1.json", ".sync-conflict.json"] {
            let found = StoragePaths.assignmentID(ofFile: id.uuidString + copy)
            #expect(found?.id == id && found?.isCopy == true, "nicht als Kopie erkannt: \(copy)")
        }
        for other in [id.uuidString + ".txt", "notiz.json", id.uuidString + "x.json", String(id.uuidString.dropLast()) + ".json"] {
            #expect(StoragePaths.assignmentID(ofFile: other) == nil)
        }
        let paths = StoragePaths(root: URL(fileURLWithPath: "/a"))
        let note = UUID(), page = UUID()
        #expect(paths.assignmentFile(id, note, page).path == "/a/Notizen/\(note.uuidString)/Seiten/\(page.uuidString)/Auftraege/\(id.uuidString).json")
    }

    @Test("Schreiben, Lesen, Ändern und Entfernen; eine Datei je Auftrag")
    func roundTrip() throws {
        let (temp, note, pages) = try fixture()
        let store = temp.store
        #expect(try store.loadAssignments(noteID: note.id, pageID: pages[0]).isEmpty)
        var lower = Assignment(kind: .own, y: 400, createdAt: T.at(5), note: "unten")
        let upper = Assignment(kind: .delegation, y: 100, createdAt: T.at(6), recipient: "Anna")
        try store.saveAssignment(lower, noteID: note.id, pageID: pages[0])
        try store.saveAssignment(upper, noteID: note.id, pageID: pages[0])
        #expect(try store.loadAssignments(noteID: note.id, pageID: pages[0]) == [upper, lower])
        #expect(try store.loadAssignments(noteID: note.id, pageID: pages[1]).isEmpty)
        #expect(try store.files.entryNames(in: store.paths.assignments(note.id, pages[0])).sorted() == [lower.id, upper.id].map { $0.uuidString + ".json" }.sorted())

        lower.complete(note: "fertig", now: T.at(20))
        try store.saveAssignment(lower, noteID: note.id, pageID: pages[0])
        #expect(try store.loadAssignments(noteID: note.id, pageID: pages[0])[1] == lower)
        #expect(try store.noteStamps(note.id).keys.contains("Seiten/\(pages[0].uuidString)/Auftraege/\(lower.id.uuidString).json"))

        try temp.writeRaw("x", to: store.paths.assignments(note.id, pages[0]).appendingPathComponent(lower.id.uuidString + " 2.json"))
        try store.removeAssignment(lower.id, noteID: note.id, pageID: pages[0])
        #expect(try store.loadAssignments(noteID: note.id, pageID: pages[0]) == [upper])
        #expect(try store.files.entryNames(in: store.paths.assignments(note.id, pages[0])) == [upper.id.uuidString + ".json"])
        try store.removeAssignment(UUID(), noteID: note.id, pageID: pages[1])

        #expect(throws: StorageError.notFound(note.id.uuidString)) {
            try store.saveAssignment(upper, noteID: note.id, pageID: note.id)
        }
        #expect(!store.files.exists(store.paths.page(note.id, note.id)))
    }

    @Test("Unlesbare, neuere und fremde Dateien werden übergangen und nicht verändert; die Kennung des Dateinamens gilt")
    func tolerant() throws {
        let (temp, note, pages) = try fixture()
        let store = temp.store
        let directory = store.paths.assignments(note.id, pages[0])
        let good = Assignment(kind: .own, y: 10, createdAt: T.at(5), note: "gut")
        try store.saveAssignment(good, noteID: note.id, pageID: pages[0])
        let brokenID = UUID(), newerID = UUID(), renamedID = UUID()
        try temp.writeRaw("kein JSON", to: directory.appendingPathComponent(brokenID.uuidString + ".json"))
        let newer = #"{"formatVersion":2,"id":"\#(newerID.uuidString)","kind":"own","y":5,"createdAt":"2026-01-01T00:00:10Z","neu":true}"#
        try temp.writeRaw(newer, to: directory.appendingPathComponent(newerID.uuidString + ".json"))
        try temp.writeRaw("x", to: directory.appendingPathComponent("liesmich.txt"))
        let renamed = String(decoding: try StorageCoding.encode(Assignment(kind: .own, y: 50, createdAt: T.at(7), note: "umbenannt")), as: UTF8.self)
        try temp.writeRaw(renamed, to: directory.appendingPathComponent(renamedID.uuidString + ".json"))

        let loaded = try store.loadAssignments(noteID: note.id, pageID: pages[0])
        #expect(loaded.map(\.note) == ["gut", "umbenannt"])
        #expect(loaded[1].id == renamedID)
        #expect(String(decoding: try store.files.read(directory.appendingPathComponent(newerID.uuidString + ".json")), as: UTF8.self) == newer)
        #expect(store.readAssignment(at: directory.appendingPathComponent("fehlt.json"), id: UUID()) == nil)
    }

    @Test("Alle Aufträge einer Notiz mit Seitenzahlen; Löschen der Seite entfernt ihre Aufträge")
    func entries() throws {
        let (temp, note, pages) = try fixture()
        let store = temp.store
        let onFirst = Assignment(kind: .own, y: 10, createdAt: T.at(5), note: "erste Seite")
        let onSecond = Assignment(kind: .delegation, y: 20, createdAt: T.at(6), recipient: "Bert")
        try store.saveAssignment(onFirst, noteID: note.id, pageID: pages[0])
        try store.saveAssignment(onSecond, noteID: note.id, pageID: pages[1])
        let entries = store.assignmentListing(of: note).entries
        #expect(entries == [
            AssignmentEntry(assignment: onFirst, pageID: pages[0], pageNumber: 1),
            AssignmentEntry(assignment: onSecond, pageID: pages[1], pageNumber: 2)
        ])
        let after = try store.removePage(noteID: note.id, pageID: pages[0], now: T.at(9))
        #expect(store.assignmentListing(of: after).entries == [AssignmentEntry(assignment: onSecond, pageID: pages[1], pageNumber: 1)])
        #expect(!store.files.exists(store.paths.assignments(note.id, pages[0])))
    }

    @Test("Duplizieren einer Seite nimmt die Aufträge mit neuen Kennungen mit")
    func duplicate() throws {
        let (temp, note, pages) = try fixture()
        let store = temp.store
        var first = Assignment(kind: .own, y: 10, createdAt: T.at(5), dueDay: CalendarDay(year: 2026, month: 12, day: 24), note: "Bericht")
        first.unknownFields = ["plannedDay": .string("2026-12-22")]
        var second = Assignment(kind: .delegation, y: 90, createdAt: T.at(6), recipient: "Anna")
        second.complete(note: "geliefert", now: T.at(8))
        try store.saveAssignment(first, noteID: note.id, pageID: pages[0])
        try store.saveAssignment(second, noteID: note.id, pageID: pages[0])
        let directory = store.paths.assignments(note.id, pages[0])
        try temp.writeRaw("x", to: directory.appendingPathComponent(first.id.uuidString + " 2.json"))
        try temp.writeRaw("kaputt", to: directory.appendingPathComponent(UUID().uuidString + ".json"))

        let result = try store.duplicatePage(noteID: note.id, pageID: pages[0], now: T.at(50))
        let copies = try store.loadAssignments(noteID: note.id, pageID: result.page.id)
        #expect(copies.count == 2)
        #expect(Set(copies.map(\.id)).isDisjoint(with: [first.id, second.id]))
        #expect(copies[0].note == "Bericht" && copies[0].dueDay == first.dueDay && copies[0].unknownFields == first.unknownFields)
        #expect(copies[0].createdAt == T.at(5) && copies[0].modifiedAt == T.at(50))
        #expect(copies[1].recipient == "Anna" && copies[1].isDone && copies[1].completionNote == "geliefert")
        let names = try store.files.entryNames(in: store.paths.assignments(note.id, result.page.id))
        #expect(names.count == 3, "zwei neue Dateien und die unlesbare, keine Konfliktkopie")
        #expect(try store.loadAssignments(noteID: note.id, pageID: pages[0]) == [first, second])

        let plain = try store.duplicatePage(noteID: note.id, pageID: pages[1], now: T.at(60))
        #expect(try store.loadAssignments(noteID: note.id, pageID: plain.page.id).isEmpty)
    }

    @Test("Früher eingegebene Empfänger der ganzen Ablage")
    func recipients() throws {
        let (temp, note, pages) = try fixture()
        let store = temp.store
        #expect(store.knownRecipients().isEmpty)
        let other = try store.createNote(kind: .looseNote, title: "Lose", coverColorHex: "#1D9E75", now: T.at(2))
        var old = Assignment(kind: .delegation, y: 1, createdAt: T.at(5), recipient: "anna")
        old.modifiedAt = T.at(5)
        var recent = Assignment(kind: .delegation, y: 2, createdAt: T.at(6), recipient: " Anna ")
        recent.modifiedAt = T.at(30)
        var done = Assignment(kind: .delegation, y: 3, createdAt: T.at(7), recipient: "Zoe")
        done.complete(note: "", now: T.at(8))
        try store.saveAssignment(recent, noteID: note.id, pageID: pages[0])
        try store.saveAssignment(old, noteID: note.id, pageID: pages[1])
        try store.saveAssignment(done, noteID: other.id, pageID: other.pageIDs[0])
        try store.saveAssignment(Assignment(kind: .delegation, y: 4, createdAt: T.at(9), recipient: "  "), noteID: note.id, pageID: pages[0])
        try store.saveAssignment(Assignment(kind: .own, y: 5, createdAt: T.at(9), recipient: "zählt nicht"), noteID: note.id, pageID: pages[0])
        try store.saveAssignment(Assignment(kind: .delegation, y: 6, createdAt: T.at(9), recipient: "Bert"), noteID: other.id, pageID: other.pageIDs[0])
        try temp.writeRaw("x", to: store.paths.root.appendingPathComponent("Notizen/kein-ordner-einer-notiz/x.txt"))
        try temp.writeRaw("x", to: store.paths.pages(note.id).appendingPathComponent("keine-seite/x.txt"))
        #expect(store.knownRecipients() == ["Anna", "Bert", "Zoe"])
    }

    @Test("Die Suche findet Notiz, Empfänger und Erledigungsvermerk; Fundstellen liegen am Zeichen")
    func search() throws {
        let (temp, note, pages) = try fixture()
        let store = temp.store
        var task = Assignment(kind: .own, y: 100, createdAt: T.at(5), note: "Angebot für Flügel einholen")
        task.complete(note: "Rückruf vom Klavierhaus", now: T.at(9))
        let delegation = Assignment(kind: .delegation, y: 300, createdAt: T.at(6), note: "", recipient: "Frau Schäfer")
        try store.saveAssignment(task, noteID: note.id, pageID: pages[1])
        try store.saveAssignment(delegation, noteID: note.id, pageID: pages[1])
        let texts = try store.searchTexts(of: note)
        #expect(texts[0].text.isEmpty)
        #expect(texts[1].text == "Angebot für Flügel einholen\nRückruf vom Klavierhaus\nFrau Schäfer")
        for query in ["flugel", "klavierhaus", "schafer", "angebot schäfer"] {
            let hit = NoteSearch.hit(for: NoteSearch.terms(query), in: note, pages: texts)
            #expect(hit?.pageID == pages[1] && hit?.pageNumber == 2, "nicht gefunden: \(query)")
        }
        #expect(NoteSearch.hit(for: NoteSearch.terms("geige"), in: note, pages: texts) == nil)

        let all = [task, delegation]
        let placed = AssignmentLayout.placements(for: all, pageSize: PageSize(width: 595, height: 842))
        let marks = NoteSearch.marks(for: NoteSearch.terms("schäfer"), in: all, placements: placed)
        #expect(marks == [SearchMark(frame: placed[1].sign, origin: .assignment(delegation.id))])
        #expect(NoteSearch.marks(for: NoteSearch.terms("klavierhaus frau"), in: all, placements: placed).count == 2)
        #expect(NoteSearch.marks(for: [], in: all, placements: placed).isEmpty)
        #expect(NoteSearch.marks(for: NoteSearch.terms("geige"), in: all, placements: placed).isEmpty)
    }
}

@Suite("Aufträge: Konfliktkopien")
struct AssignmentConflictTests {
    @Test("Je Auftrag gewinnt der jünger geänderte Stand; Kopien verschwinden")
    func youngerWins() throws {
        let temp = TempStorage()
        let store = temp.store
        try store.prepare(now: T.at(0))
        let note = try store.createNote(kind: .notebook, title: "Besprechung", coverColorHex: "#1D9E75", now: T.at(0))
        let page = note.pageIDs[0]
        let directory = store.paths.assignments(note.id, page)

        var mine = Assignment(kind: .own, y: 10, createdAt: T.at(5), note: "hier")
        mine.modifiedAt = T.at(20)
        var theirs = mine
        theirs.note = "dort, jünger"
        theirs.unknownFields = ["plannedDay": .string("2026-12-22")]
        theirs.modifiedAt = T.at(40)
        var older = mine
        older.note = "dort, älter"
        older.modifiedAt = T.at(10)
        try store.saveAssignment(mine, noteID: note.id, pageID: page)
        try store.files.write(try StorageCoding.encode(theirs), to: directory.appendingPathComponent(mine.id.uuidString + " 2.json"))
        try store.files.write(try StorageCoding.encode(older), to: directory.appendingPathComponent(mine.id.uuidString + " (Konflikt).json"))

        var keeps = Assignment(kind: .delegation, y: 50, createdAt: T.at(6), recipient: "Anna")
        keeps.modifiedAt = T.at(30)
        var stale = keeps
        stale.recipient = "Anne"
        stale.modifiedAt = T.at(7)
        try store.saveAssignment(keeps, noteID: note.id, pageID: page)
        try store.files.write(try StorageCoding.encode(stale), to: directory.appendingPathComponent(keeps.id.uuidString + "-conflict.json"))

        let orphan = Assignment(kind: .own, y: 90, createdAt: T.at(8), note: "nur als Kopie")
        try store.files.write(try StorageCoding.encode(orphan), to: directory.appendingPathComponent(orphan.id.uuidString + " 2.json"))

        let unreadable = Assignment(kind: .own, y: 120, createdAt: T.at(9), note: "bleibt")
        try store.saveAssignment(unreadable, noteID: note.id, pageID: page)
        try temp.writeRaw("kaputt", to: directory.appendingPathComponent(unreadable.id.uuidString + " 2.json"))

        let damagedID = UUID()
        try temp.writeRaw("kaputt", to: directory.appendingPathComponent(damagedID.uuidString + ".json"))
        let rescue = Assignment(id: damagedID, kind: .own, y: 150, createdAt: T.at(9), note: "Kopie neben beschädigter Datei")
        try store.files.write(try StorageCoding.encode(rescue), to: directory.appendingPathComponent(damagedID.uuidString + " 2.json"))

        let resolver = ConflictResolver(store: store) { _, _ in nil }
        let report = try resolver.resolveCopies(of: note.id)
        #expect(report.resolved == 4)
        #expect(report.unresolved == 2)

        let loaded = try store.loadAssignments(noteID: note.id, pageID: page)
        #expect(loaded.map(\.note) == ["dort, jünger", "", "nur als Kopie", "bleibt"])
        #expect(loaded[0] == theirs)
        #expect(loaded[1] == keeps)
        let names = try store.files.entryNames(in: directory)
        #expect(names.sorted() == ([mine.id, keeps.id, orphan.id, unreadable.id, damagedID].map { $0.uuidString + ".json" }
            + [unreadable.id.uuidString + " 2.json", damagedID.uuidString + " 2.json"]).sorted())

        #expect(try resolver.resolveCopies(of: note.id).resolved == 0)
        #expect(ConflictMerge.assignment(mine, theirs) == theirs)
        #expect(ConflictMerge.assignment(mine, older) == mine)
        var tie = mine
        tie.note = "gleich alt"
        #expect(ConflictMerge.assignment(mine, tie) == mine)
    }
}
