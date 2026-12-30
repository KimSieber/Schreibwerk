//
//  WeekPlanTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-55)
//
//  Zweck: Tests zu den geplanten Wochentagen eines Auftrags – eintragen,
//  ändern, Schreibweise in der Datei, Unbekanntes – und zum gemeinsamen
//  Erhalten unbekannter Felder (M2-38aa7e14).
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, TestSupport.
//

import Foundation
import Testing
@testable import SchreibwerkKern

/// Tests zu den geplanten Wochentagen.
@Suite("Geplante Wochentage eines Auftrags")
struct WeekPlanTests {
    @Test("Mehrere Tage, ändern, wegnehmen; Montag ist die erste Spalte")
    func days() {
        var plan = WeekPlan()
        #expect(plan.isEmpty && plan[.monday] == nil)
        plan[.monday] = .second
        plan[.friday] = .first
        plan[.monday] = .third
        #expect(plan[.monday] == .third && plan[.friday] == .first && !plan.isEmpty)
        plan[.monday] = nil
        plan[.friday] = nil
        #expect(plan.isEmpty)
        #expect(PlanWeekday.allCases.map(\.column) == Array(0...6) && PlanWeekday.monday.column == 0)
        #expect(PlanPriority.allCases.map(\.rawValue) == [1, 2, 3])
    }

    @Test("Datei: ein Objekt Wochentag → Priorität; ohne Eintrag fehlt das Feld; eine Kopie des Auftrags behält ihn")
    func file() throws {
        var task = Assignment(kind: .own, y: 1, createdAt: T.at(1), note: "A")
        let plain = try #require(try JSONSerialization.jsonObject(with: StorageCoding.encode(task)) as? [String: Any])
        #expect(plain["weekPlan"] == nil)
        task.weekPlan[.wednesday] = .second
        let data = try StorageCoding.encode(task)
        let fields = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(fields["weekPlan"] as? [String: Int] == ["wednesday": 2])
        let read = try StorageCoding.decode(Assignment.self, from: data, name: "a.json")
        #expect(read == task && read.unknownFields.isEmpty)
        #expect(read.with(id: UUID()).weekPlan == task.weekPlan)
    }

    @Test("Unbekannte Tage und Prioritäten bleiben erhalten; ein eigener Eintrag ersetzt sie")
    func unknown() throws {
        let text = #"{"monday": 1, "tuesday": 9, "someday": {"a": true}}"#
        var plan = try JSONDecoder().decode(WeekPlan.self, from: Data(text.utf8))
        #expect(plan[.monday] == .first && plan[.tuesday] == nil && !plan.isEmpty)
        /// Schreibt die Zuordnung und liest sie als Felder.
        ///
        /// - Parameter plan: Zuordnung.
        /// - Returns: Felder der Datei.
        func written(_ plan: WeekPlan) throws -> [String: JSONValue] {
            try JSONDecoder().decode([String: JSONValue].self, from: JSONEncoder().encode(plan))
        }
        #expect(try written(plan) == ["monday": .integer(1), "tuesday": .integer(9), "someday": .object(["a": .bool(true)])])
        plan[.tuesday] = .second
        #expect(try written(plan)["tuesday"] == .integer(2))
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(WeekPlan.self, from: Data("[1]".utf8)) }
    }
}
