//
//  SketchTemplateTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.6)
//
//  Zweck: Prüft die Vorlagen des Bereichs „Zeichnen lernen“: Lesen und
//  Schreiben der Daten, Texte in beiden Sprachen, Suche nach Namen, die
//  Prüfung der Daten (vollständig, im Zeichenfeld, Umfang) und die
//  Umrechnung der Grundformen in Punktfolgen für jede Größe.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Zeichnen lernen: Vorlagen und ihre Striche")
struct SketchTemplateTests {
    /// Hinweis in beiden Sprachen.
    private static let hint = SketchText(de: "Zieh den Strich.", en: "Draw the stroke.")

    /// Strich mit dem Hinweis der Tests.
    ///
    /// - Parameter path: Grundform.
    /// - Returns: Strich.
    private static func stroke(_ path: SketchPath) -> SketchStroke {
        SketchStroke(hint: hint, path: path)
    }

    /// Vorlage aus einem Quadrat.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - group: Gruppe.
    /// - Returns: Vorlage.
    private static func square(_ id: String, _ group: SketchGroup = .shapes) -> SketchTemplate {
        SketchTemplate(
            id: id, group: group, name: SketchText(de: "Quadrat \(id)", en: "Square \(id)"),
            strokes: [stroke(.rect(frame: CGRect(x: 20, y: 20, width: 60, height: 60), corner: 0))]
        )
    }

    /// Größter Abstand aufeinanderfolgender Punkte.
    ///
    /// - Parameter points: Punktfolge.
    /// - Returns: größter Abstand; 0 bei weniger als zwei Punkten.
    private static func widestGap(_ points: [CGPoint]) -> CGFloat {
        zip(points, points.dropFirst()).map { hypot($1.x - $0.x, $1.y - $0.y) }.max() ?? 0
    }

    @Test("Texte: Sprache der Oberfläche, vollständig nur mit beiden Sprachen")
    func texts() {
        let text = SketchText(de: "Haus", en: "House")
        #expect(text.text(for: "de") == "Haus" && text.text(for: "de-CH") == "Haus" && text.text(for: "DE") == "Haus")
        #expect(text.text(for: "en") == "House" && text.text(for: "fr") == "House" && text.text(for: nil) == "House")
        #expect(text.isComplete)
        #expect(!SketchText(de: "Haus", en: " ").isComplete && !SketchText(de: "", en: "House").isComplete)
    }

    @Test("Kennungen: Kleinbuchstaben und Ziffern – ohne Trennzeichen, an denen Konfliktkopien erkannt werden")
    func ids() {
        #expect(SketchTemplate.isValidID("haus") && SketchTemplate.isValidID("pfeil2") && SketchTemplate.isValidID("a"))
        for bad in ["", "Haus", "pfeil-rechts", "pfeil rechts", "größe", "a.b", "a_b", "a/b", String(repeating: "a", count: 41)] {
            #expect(!SketchTemplate.isValidID(bad), "\(bad)")
        }
        #expect(SketchTemplate.isValidID(String(repeating: "a", count: 40)))
        #expect(SketchTemplate.isIDCharacter("z") && SketchTemplate.isIDCharacter("0") && !SketchTemplate.isIDCharacter("é") && !SketchTemplate.isIDCharacter(" "))
    }

    @Test("Die Daten werden gelesen: alle Grundformen, Vorgaben für Ecke und Winkel, Reihenfolge der Striche")
    func reading() throws {
        let json = """
        {"formatVersion": 1, "templates": [
          {"id": "haus", "group": "objects", "name": {"de": "Haus", "en": "House"}, "strokes": [
            {"hint": {"de": "Wand", "en": "Wall"}, "kind": "rect", "frame": [22, 46, 56, 40]},
            {"hint": {"de": "Dach", "en": "Roof"}, "kind": "polygon", "points": [[14, 46], [50, 14], [86, 46]]},
            {"hint": {"de": "Tür", "en": "Door"}, "kind": "line", "points": [[44, 86], [44, 64], [56, 64], [56, 86]]},
            {"hint": {"de": "Fenster", "en": "Window"}, "kind": "ellipse", "center": [50, 34], "radius": [5, 4]},
            {"hint": {"de": "Rauch", "en": "Smoke"}, "kind": "curve", "points": [[70, 20], [74, 14], [70, 8]]},
            {"hint": {"de": "Schild", "en": "Sign"}, "kind": "rect", "frame": [60, 60, 12, 8], "corner": 2},
            {"hint": {"de": "Bogen", "en": "Arc"}, "kind": "ellipse", "center": [50, 86], "radius": [30, 6], "from": 180, "sweep": -180}
          ]}
        ]}
        """
        let catalog = try SketchCatalog(data: Data(json.utf8))
        let house = try #require(catalog.template("haus"))
        #expect(house.group == .objects && house.name == SketchText(de: "Haus", en: "House") && house.strokes.count == 7)
        #expect(house.strokes.map(\.path.kind) == ["rect", "polygon", "line", "ellipse", "curve", "rect", "ellipse"])
        #expect(house.strokes[0].path == .rect(frame: CGRect(x: 22, y: 46, width: 56, height: 40), corner: 0))
        #expect(house.strokes[1].path == .polygon(points: [CGPoint(x: 14, y: 46), CGPoint(x: 50, y: 14), CGPoint(x: 86, y: 46)]))
        #expect(house.strokes[3].path == .ellipse(center: CGPoint(x: 50, y: 34), radius: CGSize(width: 5, height: 4), from: 0, sweep: 360))
        #expect(house.strokes[5].path == .rect(frame: CGRect(x: 60, y: 60, width: 12, height: 8), corner: 2))
        #expect(house.strokes[6].path == .ellipse(center: CGPoint(x: 50, y: 86), radius: CGSize(width: 30, height: 6), from: 180, sweep: -180))
        #expect(house.strokes[2].hint == SketchText(de: "Tür", en: "Door"))
        #expect(catalog.template("fehlt") == nil)
        #expect(SketchCheck.issues(of: house).isEmpty)

        // Geschrieben und wieder gelesen bleibt alles gleich.
        let again = try SketchCatalog(data: try catalog.encoded())
        #expect(again == catalog)
    }

    @Test("Unbrauchbare Daten werden abgelehnt: unbekannte Grundform, halbe Punkte, falsche Zahl von Angaben, neuere Version")
    func unreadable() {
        let head = #"{"formatVersion": 1, "templates": [{"id": "x", "group": "shapes", "name": {"de": "X", "en": "X"}, "strokes": [{"hint": {"de": "a", "en": "b"}, "#
        let broken = [
            #""kind": "spiral", "points": [[1, 2], [3, 4]]"#,
            #""kind": "line", "points": [[1, 2], [3]]"#,
            #""kind": "rect", "frame": [1, 2, 3]"#,
            #""kind": "ellipse", "center": [1, 2, 3], "radius": [4, 4]"#,
            #""kind": "ellipse", "center": [1, 2]"#,
            #""kind": "curve""#
        ]
        for part in broken {
            #expect(throws: StorageError.unreadable("vorlagen.json")) {
                _ = try SketchCatalog(data: Data((head + part + "}]}]}").utf8))
            }
        }
        #expect(throws: StorageError.unreadable("vorlagen.json")) {
            _ = try SketchCatalog(data: Data(#"{"formatVersion": 1, "templates": [{"id": "x", "group": "tiere", "name": {"de": "X", "en": "X"}, "strokes": []}]}"#.utf8))
        }
        #expect(throws: StorageError.newerFormat(2)) {
            _ = try SketchCatalog(data: Data(#"{"formatVersion": 2, "templates": []}"#.utf8))
        }
    }

    @Test("Gruppen und Suche: Reihenfolge der Datei, alle Suchwörter, beide Sprachen, ohne Groß-/Kleinschreibung und Akzente")
    func groupsAndSearch() {
        let catalog = SketchCatalog(templates: [
            SketchTemplate(id: "gluehbirne", group: .objects, name: SketchText(de: "Glühbirne", en: "Light bulb"), strokes: []),
            SketchTemplate(id: "pfeilrechts", group: .arrows, name: SketchText(de: "Pfeil nach rechts", en: "Arrow right"), strokes: []),
            SketchTemplate(id: "pfeillinks", group: .arrows, name: SketchText(de: "Pfeil nach links", en: "Arrow left"), strokes: []),
            SketchTemplate(id: "cafe", group: .objects, name: SketchText(de: "Café-Tasse", en: "Coffee cup"), strokes: [])
        ])
        #expect(catalog.templates(in: .arrows).map(\.id) == ["pfeilrechts", "pfeillinks"])
        #expect(catalog.templates(in: .figures).isEmpty)
        #expect(catalog.search("").count == 4 && catalog.search("   ").count == 4)
        #expect(catalog.search("pfeil").map(\.id) == ["pfeilrechts", "pfeillinks"])
        #expect(catalog.search("PFEIL links").map(\.id) == ["pfeillinks"])
        #expect(catalog.search("arrow").count == 2 && catalog.search("bulb").map(\.id) == ["gluehbirne"])
        #expect(catalog.search("gluhbirne").map(\.id) == ["gluehbirne"] && catalog.search("cafe").map(\.id) == ["cafe"])
        #expect(catalog.search("pfeil oben").isEmpty)
        #expect(SketchGroup.allCases.count == 6)
    }

    @Test("Prüfung einer Vorlage: Kennung, Name, Hinweise, Striche ohne Ausdehnung, Striche außerhalb des Zeichenfelds")
    func checkTemplate() {
        #expect(SketchCheck.issues(of: Self.square("quadrat")).isEmpty)
        let bad = SketchTemplate(
            id: "Mein Bild", group: .shapes, name: SketchText(de: "Bild", en: ""),
            strokes: [
                SketchStroke(hint: SketchText(de: "", en: "x"), path: .line(points: [CGPoint(x: 10, y: 10), CGPoint(x: 90, y: 90)])),
                Self.stroke(.line(points: [CGPoint(x: 50, y: 50)])),
                Self.stroke(.line(points: [CGPoint(x: 50, y: 50), CGPoint(x: 50.5, y: 50)])),
                Self.stroke(.line(points: [CGPoint(x: 2, y: 50), CGPoint(x: 60, y: 50)])),
                Self.stroke(.ellipse(center: CGPoint(x: 50, y: 50), radius: CGSize(width: 48, height: 20), from: 0, sweep: 360)),
                Self.stroke(.line(points: [CGPoint(x: 10, y: 10), CGPoint(x: CGFloat.infinity, y: 20)])),
                Self.stroke(.rect(frame: CGRect(x: 4, y: 4, width: 92, height: 92), corner: 6)),
                Self.stroke(.curve(points: [CGPoint(x: 10, y: 90), CGPoint(x: 50, y: 99), CGPoint(x: 90, y: 90)]))
            ]
        )
        #expect(SketchCheck.issues(of: bad) == [
            .invalidID("Mein Bild"), .missingName("Mein Bild"), .missingHint("Mein Bild", 1), .degenerate("Mein Bild", 2),
            .degenerate("Mein Bild", 3), .outOfField("Mein Bild", 4), .outOfField("Mein Bild", 5), .degenerate("Mein Bild", 6),
            .outOfField("Mein Bild", 8)
        ])
        let empty = SketchTemplate(id: "leer", group: .frames, name: SketchText(de: "Leer", en: "Empty"), strokes: [])
        #expect(SketchCheck.issues(of: empty) == [.noStrokes("leer")])
    }

    @Test("Prüfung des Katalogs: doppelte Kennungen, mindestens 8 je Gruppe und 60 insgesamt")
    func checkCatalog() {
        var templates: [SketchTemplate] = []
        for group in SketchGroup.allCases {
            for number in 0 ..< 10 {
                templates.append(Self.square("\(group.rawValue)\(number)", group))
            }
        }
        #expect(SketchCheck.issues(of: SketchCatalog(templates: templates)).isEmpty)

        var few = templates.filter { $0.group != .figures || $0.id.hasSuffix("0") }
        few.append(Self.square("shapes3"))
        let issues = SketchCheck.issues(of: SketchCatalog(templates: few))
        #expect(issues == [.duplicateID("shapes3"), .tooFewInGroup(.figures, 1), .tooFew(52)])
        #expect(SketchCheck.issues(of: SketchCatalog(templates: [])).count == 7)
    }

    @Test("Linienzüge werden verdichtet, Ecken bleiben; die Länge stimmt")
    func densify() {
        let corners = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0), CGPoint(x: 10, y: 4)]
        let dense = SketchGeometry.densified(corners, step: 3)
        #expect(dense.count == 7 && dense.contains(CGPoint(x: 10, y: 0)) && dense.first == corners.first && dense.last == corners.last)
        #expect(Self.widestGap(dense) <= 3.0001)
        #expect(abs(SketchGeometry.length(of: dense) - 14) < 0.0001 && SketchGeometry.length(of: corners) == 14)
        #expect(SketchGeometry.length(of: []) == 0 && SketchGeometry.length(of: [CGPoint(x: 1, y: 1)]) == 0)
        #expect(SketchGeometry.densified([], step: 3).isEmpty)
        #expect(SketchGeometry.densified(corners, step: 0) == corners)
        #expect(SketchGeometry.densified([CGPoint(x: 1, y: 1), CGPoint(x: 1, y: 1)], step: 2).count == 2)
        // Unbrauchbare Zahlen und riesige Strecken bringen die Rechnung nicht zu Fall.
        #expect(SketchGeometry.parts(for: .infinity, step: 1, minimum: 3) == 3 && SketchGeometry.parts(for: .nan, step: 1, minimum: 1) == 1)
        #expect(SketchGeometry.parts(for: 1e12, step: 1, minimum: 1) == SketchGeometry.maximumParts && SketchGeometry.parts(for: 10, step: 0, minimum: 1) == SketchGeometry.maximumParts)
        #expect(SketchGeometry.parts(for: 10, step: 4, minimum: 1) == 3 && SketchGeometry.parts(for: 0, step: 4, minimum: 8) == 8)
        #expect(SketchGeometry.densified([CGPoint(x: 0, y: 0), CGPoint(x: CGFloat.infinity, y: 0)], step: 1).count == 2)
    }

    @Test("Bögen: Anfang, Richtung im Uhrzeigersinn, Vollkreis schließt sich, Oval")
    func arcs() throws {
        let center = CGPoint(x: 50, y: 50)
        let quarter = SketchGeometry.arc(center: center, radius: CGSize(width: 20, height: 20), from: 0, sweep: 90, step: 1)
        let start = try #require(quarter.first)
        let end = try #require(quarter.last)
        #expect(abs(start.x - 70) < 0.0001 && abs(start.y - 50) < 0.0001, "0° zeigt nach rechts")
        #expect(abs(end.x - 50) < 0.0001 && abs(end.y - 70) < 0.0001, "90° zeigt nach unten: im Uhrzeigersinn")
        #expect(quarter.allSatisfy { abs(hypot($0.x - 50, $0.y - 50) - 20) < 0.0001 } && Self.widestGap(quarter) <= 1.0001)

        let back = SketchGeometry.arc(center: center, radius: CGSize(width: 20, height: 20), from: 0, sweep: -90, step: 1)
        #expect(abs((back.last?.y ?? 0) - 30) < 0.0001, "negativ läuft gegen den Uhrzeigersinn")

        let full = SketchGeometry.arc(center: center, radius: CGSize(width: 30, height: 10), from: -90, sweep: 360, step: 2)
        #expect(abs((full.first?.x ?? 0) - (full.last?.x ?? 1)) < 0.0001 && abs((full.first?.y ?? 0) - (full.last?.y ?? 1)) < 0.0001)
        #expect(full.map(\.x).max().map { abs($0 - 80) < 0.01 } == true && full.map(\.y).min().map { abs($0 - 40) < 0.01 } == true)
        #expect(SketchGeometry.arc(center: center, radius: CGSize(width: 0.5, height: 0.5), from: 0, sweep: 360, step: 5).count == 9, "auch der kleinste Kreis bleibt rund")
    }

    @Test("Weiche Kurven laufen durch ihre Punkte; zwei Punkte ergeben eine Strecke")
    func curves() {
        let through = [CGPoint(x: 10, y: 50), CGPoint(x: 30, y: 20), CGPoint(x: 60, y: 60), CGPoint(x: 90, y: 30)]
        let curve = SketchGeometry.smooth(through, step: 2)
        for point in through {
            #expect(curve.contains { hypot($0.x - point.x, $0.y - point.y) < 0.0001 })
        }
        #expect(curve.first == through.first && Self.widestGap(curve) < 3.5)
        #expect(SketchGeometry.smooth(Array(through.prefix(2)), step: 5) == SketchGeometry.densified(Array(through.prefix(2)), step: 5))
    }

    @Test("Rechtecke: Ecken bleiben Ecken, runde Ecken bleiben im Rahmen, der Halbmesser ist begrenzt")
    func rectangles() {
        let frame = CGRect(x: 20, y: 30, width: 60, height: 40)
        let sharp = SketchGeometry.rectangle(frame, corner: 0, step: 4)
        for corner in [CGPoint(x: 20, y: 30), CGPoint(x: 80, y: 30), CGPoint(x: 80, y: 70), CGPoint(x: 20, y: 70)] {
            #expect(sharp.contains(corner))
        }
        #expect(sharp.first == sharp.last && abs(SketchGeometry.length(of: sharp) - 200) < 0.0001)

        let round = SketchGeometry.rectangle(frame, corner: 10, step: 2)
        #expect(!round.contains(CGPoint(x: 20, y: 30)) && round.first == round.last)
        #expect(round.allSatisfy { frame.insetBy(dx: -0.0001, dy: -0.0001).contains($0) })
        #expect(abs(SketchGeometry.length(of: round) - (200 - 80 + 2 * .pi * 10)) < 0.5)

        // Mehr als die halbe kürzere Seite geht nicht: Die Enden werden Halbkreise.
        let pill = SketchGeometry.rectangle(frame, corner: 99, step: 2)
        #expect(pill.allSatisfy { frame.insetBy(dx: -0.0001, dy: -0.0001).contains($0) })
        #expect(SketchGeometry.rectangle(frame, corner: -5, step: 4) == sharp)
    }

    @Test("Grundformen im Zeichenfeld: Vieleck schließt sich, jede Form liefert ihre Punktfolge")
    func paths() {
        let triangle = SketchGeometry.points(of: .polygon(points: [CGPoint(x: 10, y: 80), CGPoint(x: 50, y: 20), CGPoint(x: 90, y: 80)]), step: 5)
        #expect(triangle.first == triangle.last && triangle.contains(CGPoint(x: 50, y: 20)))
        #expect(SketchGeometry.points(of: .polygon(points: []), step: 5).isEmpty)
        #expect(SketchGeometry.points(of: .line(points: [CGPoint(x: 0, y: 0), CGPoint(x: 9, y: 0)]), step: 3).count == 4)
        #expect(SketchGeometry.points(of: .rect(frame: CGRect(x: 0, y: 0, width: 10, height: 10), corner: 0), step: 10).count == 5)
        #expect(SketchGeometry.points(of: .ellipse(center: .zero, radius: CGSize(width: 10, height: 10), from: 0, sweep: 180), step: 1).count > 30)
        #expect(SketchGeometry.points(of: .curve(points: [CGPoint(x: 0, y: 0), CGPoint(x: 5, y: 5), CGPoint(x: 10, y: 0)]), step: 1).count > 10)
    }

    @Test("Umrechnung für jede Größe: mittig, unverzerrt, gleich dichte Punkte – ob klein oder groß")
    func scaling() {
        let template = SketchTemplate(
            id: "probe", group: .shapes, name: SketchText(de: "Probe", en: "Sample"),
            strokes: [
                Self.stroke(.rect(frame: CGRect(x: 10, y: 10, width: 80, height: 80), corner: 0)),
                Self.stroke(.ellipse(center: CGPoint(x: 50, y: 50), radius: CGSize(width: 30, height: 30), from: 0, sweep: 360)),
                Self.stroke(.line(points: [CGPoint(x: 10, y: 50), CGPoint(x: 90, y: 50)]))
            ]
        )
        #expect(SketchGeometry.fieldFrame(in: CGRect(x: 100, y: 0, width: 400, height: 200)) == CGRect(x: 200, y: 0, width: 200, height: 200))
        #expect(SketchGeometry.fieldFrame(in: CGRect(x: 0, y: 50, width: 60, height: 300)) == CGRect(x: 0, y: 170, width: 60, height: 60))

        for (rect, spacing) in [(CGRect(x: 0, y: 0, width: 40, height: 40), CGFloat(3)), (CGRect(x: 100, y: 0, width: 400, height: 200), 3), (CGRect(x: -500, y: 300, width: 2400, height: 3000), 6)] {
            let field = SketchGeometry.fieldFrame(in: rect)
            let strokes = SketchGeometry.strokes(of: template, in: rect, spacing: spacing)
            #expect(strokes.count == 3)
            for points in strokes {
                #expect(points.count >= 2 && Self.widestGap(points) <= spacing + 0.001, "dicht genug in \(rect)")
                #expect(points.allSatisfy { field.insetBy(dx: -0.001, dy: -0.001).contains($0) })
            }
            let square = strokes[0]
            let width = (square.map(\.x).max() ?? 0) - (square.map(\.x).min() ?? 0)
            let height = (square.map(\.y).max() ?? 0) - (square.map(\.y).min() ?? 0)
            #expect(abs(width - field.width * 0.8) < 0.001 && abs(height - width) < 0.001, "unverzerrt")
            #expect(abs((square.map(\.x).min() ?? 0) - (field.minX + field.width * 0.1)) < 0.001)
        }
        // Ein großes Ziel bekommt mehr Punkte, nicht größere Abstände.
        let small = SketchGeometry.points(of: template.strokes[1], in: CGRect(x: 0, y: 0, width: 50, height: 50))
        let large = SketchGeometry.points(of: template.strokes[1], in: CGRect(x: 0, y: 0, width: 1000, height: 1000))
        #expect(large.count > 10 * small.count)
        #expect(SketchGeometry.points(of: template.strokes[0], in: .zero).isEmpty)
        #expect(SketchGeometry.points(of: template.strokes[0], in: CGRect(x: 0, y: 0, width: 100, height: 100), spacing: 0).count > 100, "ohne Abstand gilt der kleinste")
    }

    @Test("Schritt für Schritt: die ersten Striche einer Vorlage; der Rahmen aller Striche")
    func steps() {
        let template = SketchTemplate(
            id: "probe", group: .shapes, name: SketchText(de: "Probe", en: "Sample"),
            strokes: [
                Self.stroke(.line(points: [CGPoint(x: 20, y: 30), CGPoint(x: 80, y: 30)])),
                Self.stroke(.line(points: [CGPoint(x: 50, y: 30), CGPoint(x: 50, y: 90)]))
            ]
        )
        let rect = CGRect(x: 0, y: 0, width: 200, height: 200)
        #expect(SketchGeometry.strokes(of: template, in: rect, count: 0).isEmpty)
        #expect(SketchGeometry.strokes(of: template, in: rect, count: 1).count == 1)
        #expect(SketchGeometry.strokes(of: template, in: rect, count: 2).count == 2)
        #expect(SketchGeometry.strokes(of: template, in: rect, count: 9).count == 2 && SketchGeometry.strokes(of: template, in: rect, count: -1).isEmpty)
        #expect(SketchGeometry.strokes(of: template, in: rect, count: 1).first?.first == CGPoint(x: 40, y: 60))
        #expect(SketchGeometry.bounds(of: template) == CGRect(x: 20, y: 30, width: 60, height: 60))
        #expect(SketchGeometry.bounds(of: SketchTemplate(id: "leer", group: .shapes, name: SketchText(de: "a", en: "b"), strokes: [])) == nil)
    }

    @Test("Freier Platz für ein Symbol: der gewünschte, sonst darunter, darüber, daneben – nie auf einem Hindernis")
    func freePlace() {
        let wanted = CGRect(x: -80, y: -80, width: 160, height: 160)
        #expect(SketchGeometry.freePlace(for: wanted, avoiding: []) == wanted)
        #expect(SketchGeometry.freePlace(for: wanted, avoiding: [CGRect(x: 400, y: 0, width: 50, height: 50), .null, .zero]) == wanted)

        // Ein Knoten in der Mitte: Das Symbol rückt darunter.
        let node = CGRect(x: -60, y: -20, width: 120, height: 40)
        let below = SketchGeometry.freePlace(for: wanted, avoiding: [node])
        #expect(below == wanted.offsetBy(dx: 0, dy: 176) && !below.intersects(node.insetBy(dx: -16, dy: -16)))

        // Darunter steht schon etwas: Es rückt darüber, dann nach rechts.
        let lower = CGRect(x: -60, y: 120, width: 120, height: 40)
        #expect(SketchGeometry.freePlace(for: wanted, avoiding: [node, lower]) == wanted.offsetBy(dx: 0, dy: -176))
        let upper = CGRect(x: -60, y: -200, width: 120, height: 40)
        #expect(SketchGeometry.freePlace(for: wanted, avoiding: [node, lower, upper]) == wanted.offsetBy(dx: 176, dy: 0))

        // Alles belegt: Der gewünschte Rahmen bleibt.
        let everything = CGRect(x: -5000, y: -5000, width: 10000, height: 10000)
        #expect(SketchGeometry.freePlace(for: wanted, avoiding: [everything]) == wanted)
        #expect(SketchGeometry.freePlace(for: wanted, avoiding: [node], rings: 0) == wanted)
        #expect(SketchGeometry.freePlace(for: wanted, avoiding: [node], gap: 0) == wanted.offsetBy(dx: 0, dy: 160))
    }
}
