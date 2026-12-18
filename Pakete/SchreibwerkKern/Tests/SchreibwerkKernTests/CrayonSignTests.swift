//
//  CrayonSignTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//
//  Zweck: Prüft die gemalte Gestalt der Auftragszeichen (SW-36): Sie ist
//  aus der Kennung abgeleitet und bleibt bei jedem Zeichnen gleich, sie
//  unterscheidet sich von Auftrag zu Auftrag, bleibt im Rahmen des
//  Zeichens (der Haken im erlaubten Überstand), ist unregelmäßig und
//  besteht aus mehreren Fasern unterschiedlicher Deckkraft.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Auftragszeichen in gemalter Form")
struct CrayonSignTests {
    /// Rahmen eines Zeichens auf dem Blatt.
    private let rect = CGRect(x: 40, y: 100, width: 22, height: 22)
    /// Feste Kennung eines Auftrags.
    private let first = UUID(uuidString: "11111111-2222-3333-4444-555555555555") ?? UUID()
    /// Feste Kennung eines zweiten Auftrags.
    private let second = UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE") ?? UUID()

    @Test("Zahlengenerator: gleiche Kennung, gleicher Verlauf; Werte im Bereich")
    func random() {
        var one = CrayonRandom(id: first)
        var same = CrayonRandom(id: first)
        var other = CrayonRandom(id: second)
        let values = (0..<200).map { _ in one.next() }
        let again = (0..<200).map { _ in same.next() }
        let different = (0..<200).map { _ in other.next() }
        #expect(values == again)
        #expect(values != different)
        #expect(values.allSatisfy { $0 >= 0 && $0 < 1 })
        #expect(Set(values).count > 190, "die Werte wiederholen sich nicht")
        let mean = values.reduce(0, +) / 200
        #expect(mean > 0.4 && mean < 0.6)
        let around = (0..<200).map { _ in one.around(0.5) }
        #expect(around.allSatisfy { $0 >= -0.5 && $0 <= 0.5 } && around.contains { $0 < 0 } && around.contains { $0 > 0 })
    }

    @Test("Die Gestalt hängt an der Kennung: gleich bei jedem Zeichnen, verschieden je Auftrag")
    func stable() {
        let one = CrayonSign.fibres(kind: .own, isDone: false, in: rect, id: first)
        #expect(one == CrayonSign.fibres(kind: .own, isDone: false, in: rect, id: first))
        #expect(one != CrayonSign.fibres(kind: .own, isDone: false, in: rect, id: second))
        // „Erledigt“ ändert Umriss und Buchstaben nicht; der Haken kommt hinzu.
        let done = CrayonSign.fibres(kind: .own, isDone: true, in: rect, id: first)
        #expect(Array(done.prefix(one.count)) == one)
        #expect(done.count == one.count + CrayonSign.fibreCount)
        #expect(done.suffix(CrayonSign.fibreCount).allSatisfy { $0.part == .check })
        #expect(!one.contains { $0.part == .check })
    }

    @Test("Größe: Die Miniatur ist das verkleinerte Zeichen")
    func scaled() {
        let big = CrayonSign.fibres(kind: .delegation, isDone: true, in: CGRect(x: 0, y: 0, width: 100, height: 100), id: first)
        let small = CrayonSign.fibres(kind: .delegation, isDone: true, in: CGRect(x: 10, y: 20, width: 10, height: 10), id: first)
        #expect(big.count == small.count)
        for (large, little) in zip(big, small) {
            #expect(abs(large.width / 10 - little.width) < 0.0001 && large.opacity == little.opacity)
            for (far, near) in zip(large.points, little.points) {
                #expect(abs(far.x / 10 + 10 - near.x) < 0.0001 && abs(far.y / 10 + 20 - near.y) < 0.0001)
            }
        }
    }

    @Test("Teile: Umriss, drei Striche des Buchstabens, Haken – je fünf Fasern unterschiedlicher Deckkraft")
    func parts() {
        for kind in AssignmentKind.allCases {
            let fibres = CrayonSign.fibres(kind: kind, isDone: true, in: rect, id: first)
            #expect(fibres.filter { $0.part == .outline }.count == CrayonSign.fibreCount)
            #expect(fibres.filter { $0.part == .letter }.count == 3 * CrayonSign.fibreCount)
            #expect(fibres.filter { $0.part == .check }.count == CrayonSign.fibreCount)
            #expect(fibres.allSatisfy { $0.points.count > 1 && $0.width > 0 && $0.opacity >= 0.55 && $0.opacity <= 0.95 })
            #expect(Set(fibres.map(\.opacity)).count > fibres.count / 2, "sichtbare Strichstruktur: Die Fasern decken verschieden")
        }
        var random = CrayonRandom(id: first)
        let single = CrayonSign.fibres(of: [CGPoint(x: 0.5, y: 0.5)], part: .outline, width: 0.1, random: &random)
        #expect(single.isEmpty, "ein einzelner Punkt ist kein Strich")
    }

    @Test("Rahmen: Umriss und Buchstabe bleiben im Zeichen, der Haken im erlaubten Überstand")
    func bounds() {
        let margin = rect.width * CrayonSign.overflow
        let outer = rect.insetBy(dx: -margin, dy: -margin)
        for id in [first, second] + (0..<40).map({ _ in UUID() }) {
            for kind in AssignmentKind.allCases {
                let fibres = CrayonSign.fibres(kind: kind, isDone: true, in: rect, id: id)
                for fibre in fibres {
                    let reach = fibre.width / 2
                    let limit = (fibre.part == .check ? outer : rect).insetBy(dx: -0.75, dy: -0.75)
                    for point in fibre.points {
                        #expect(limit.insetBy(dx: reach, dy: reach).contains(point), "\(fibre.part) verlässt den Rahmen: \(point)")
                    }
                }
            }
        }
    }

    @Test("Kreis und Quadrat: von Hand gezogen, aber erkennbar")
    func outlines() {
        var random = CrayonRandom(id: first)
        let circle = CrayonSign.circle(&random)
        let radii = circle.map { hypot($0.x - 0.5, $0.y - 0.5) }
        #expect((radii.min() ?? 0) > 0.34 && (radii.max() ?? 1) < 0.5, "alle Punkte liegen nahe am Kreis")
        #expect((radii.max() ?? 0) - (radii.min() ?? 0) > 0.004, "der Kreis ist nicht vollkommen")
        let turned = atan2(circle[circle.count - 1].y - 0.5, circle[circle.count - 1].x - 0.5) - atan2(circle[0].y - 0.5, circle[0].x - 0.5)
        #expect(abs(sin(turned / 2)) > 0.1, "Anfang und Ende überlappen, statt genau zu schließen")

        let square = CrayonSign.square(&random)
        let nearEdge = square.filter { min($0.x, $0.y, 1 - $0.x, 1 - $0.y) < 0.14 }
        #expect(nearEdge.count == square.count, "alle Punkte liegen nahe an einer Kante")
        for corner in [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)] {
            #expect(square.contains { hypot($0.x - corner.x, $0.y - corner.y) < 0.2 }, "Ecke \(corner) fehlt")
        }
        #expect(CrayonSign.circle(&random) != circle)
    }

    @Test("Buchstabe und Haken: Linien behalten Anfang und Ende und sind dazwischen unruhig")
    func lines() {
        var random = CrayonRandom(id: second)
        let from = CGPoint(x: 0.1, y: 0.2)
        let to = CGPoint(x: 0.9, y: 0.7)
        let line = CrayonSign.line(from: from, to: to, steps: 6, random: &random)
        #expect(line.count == 7 && line.first == from && line.last == to)
        let straight = (1..<6).map { step -> CGFloat in
            let part = CGFloat(step) / 6
            return hypot(line[step].x - (from.x + (to.x - from.x) * part), line[step].y - (from.y + (to.y - from.y) * part))
        }
        #expect(straight.contains { $0 > 0.0005 } && straight.allSatisfy { $0 < 0.04 })
        let letter = CrayonSign.letter(&random)
        #expect(letter.count == 3 && letter[0].last == letter[1].first, "die Schenkel treffen sich in der Spitze")
        #expect(letter[2].allSatisfy { $0.y > 0.5 && $0.y < 0.68 }, "der Querstrich liegt in der unteren Hälfte")
        let check = CrayonSign.check(&random)
        let lowest = check.max { $0.y < $1.y }
        #expect((lowest?.y ?? 0) > 0.8 && (check.last?.x ?? 0) > 1 && (check.last?.y ?? 1) < 0, "der Haken überragt das Zeichen oben rechts")
        #expect(CrayonSign.clampedToUnit(CGPoint(x: -1, y: 2), inset: 0.1) == CGPoint(x: 0.1, y: 0.9))
    }
}
