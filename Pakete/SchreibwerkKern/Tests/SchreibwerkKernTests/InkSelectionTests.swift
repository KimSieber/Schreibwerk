//
//  InkSelectionTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.4)
//
//  Zweck: Prüft die Regeln der eigenen Auswahl (SW-39): welche Striche
//  eine Auswahllinie erfasst, welchen Strich ein Tipp trifft, und die
//  Geometrie des Rahmens – Griffe, Verschieben, Größe ändern bei festem
//  Seitenverhältnis, Grenzen des Blatts, Abbildung für die Striche.
//
//  Abhängigkeiten: Testing, Foundation, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Auswahl von Handschrift")
struct InkSelectionTests {
    /// Quadratische Auswahllinie von 0 bis 100.
    private let square = [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 100, y: 100), CGPoint(x: 0, y: 100)]

    /// Waagerechter Strich mit Punkten im Abstand von 10.
    ///
    /// - Parameters:
    ///   - start: erste x-Koordinate.
    ///   - count: Anzahl der Punkte.
    ///   - y: Höhe.
    /// - Returns: Punkte des Strichs.
    private func line(from start: CGFloat, count: Int, y: CGFloat) -> [CGPoint] {
        (0..<count).map { CGPoint(x: start + CGFloat($0) * 10, y: y) }
    }

    @Test("Punkt in der Linie: innen, außen, zu wenige Punkte, sich schneidende Linie")
    func contains() {
        #expect(InkSelection.contains(CGPoint(x: 50, y: 50), in: square))
        #expect(!InkSelection.contains(CGPoint(x: 150, y: 50), in: square))
        #expect(!InkSelection.contains(CGPoint(x: 50, y: -1), in: square))
        #expect(!InkSelection.contains(CGPoint(x: 50, y: 50), in: Array(square.prefix(2))))
        // Eine Acht: Beide Schleifen zählen als innen, der Punkt daneben nicht.
        let eight = [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 100), CGPoint(x: 100, y: 0), CGPoint(x: 0, y: 100)]
        #expect(InkSelection.contains(CGPoint(x: 20, y: 50), in: eight))
        #expect(InkSelection.contains(CGPoint(x: 80, y: 50), in: eight))
        #expect(!InkSelection.contains(CGPoint(x: 50, y: 10), in: eight))
    }

    @Test("Eine Linie ohne Fläche wählt nichts")
    func usable() {
        #expect(InkSelection.isUsable(square))
        #expect(!InkSelection.isUsable([]))
        #expect(!InkSelection.isUsable([CGPoint(x: 0, y: 0), CGPoint(x: 3, y: 2), CGPoint(x: 1, y: 3)]), "ein Tipp")
        #expect(!InkSelection.isUsable([CGPoint(x: 0, y: 0), CGPoint(x: 50, y: 1), CGPoint(x: 100, y: 0)]), "ein gerader Strich")
        #expect(InkSelection.bounds(of: []) == nil)
        #expect(InkSelection.bounds(of: square) == CGRect(x: 0, y: 0, width: 100, height: 100))
    }

    @Test("Ausgewählt ist, was überwiegend in der Linie liegt")
    func mostlyInside() {
        #expect(InkSelection.selects(line(from: 10, count: 5, y: 50), outline: square), "ganz innen")
        #expect(InkSelection.selects(line(from: 65, count: 7, y: 50), outline: square), "vier von sieben Punkten innen")
        #expect(!InkSelection.selects(line(from: 75, count: 6, y: 50), outline: square), "genau die Hälfte reicht nicht")
        #expect(!InkSelection.selects(line(from: 85, count: 7, y: 50), outline: square), "überwiegend außen")
        #expect(!InkSelection.selects(line(from: 200, count: 5, y: 50), outline: square), "ganz außen")
        #expect(!InkSelection.selects([], outline: square))
        #expect(!InkSelection.selects(line(from: 10, count: 5, y: 50), outline: Array(square.prefix(2))))
    }

    @Test("Auswahl aus mehreren Strichen in ihrer Reihenfolge")
    func selectedStrokes() {
        let strokes = [
            line(from: 10, count: 5, y: 20), line(from: 200, count: 5, y: 20), line(from: 65, count: 7, y: 60),
            line(from: 85, count: 7, y: 80), [], line(from: 20, count: 3, y: 90),
        ]
        #expect(InkSelection.selected(strokes, outline: square) == [0, 2, 5])
        #expect(InkSelection.selected(strokes, outline: []).isEmpty)
        #expect(InkSelection.selected([], outline: square).isEmpty)
    }

    @Test("Ein Tipp trifft den obersten Strich in Reichweite")
    func hit() {
        let strokes = [line(from: 0, count: 11, y: 50), [CGPoint(x: 50, y: 0), CGPoint(x: 50, y: 100)], [CGPoint(x: 300, y: 300)], []]
        #expect(InkSelection.hit(CGPoint(x: 20, y: 54), in: strokes, reach: 6) == 0)
        #expect(InkSelection.hit(CGPoint(x: 50, y: 50), in: strokes, reach: 6) == 1, "der später gezeichnete liegt oben")
        #expect(InkSelection.hit(CGPoint(x: 20, y: 70), in: strokes, reach: 6) == nil)
        #expect(InkSelection.hit(CGPoint(x: 302, y: 301), in: strokes, reach: 6) == 2, "ein einzelner Punkt")
        #expect(InkSelection.hit(CGPoint(x: 400, y: 400), in: strokes, reach: 6) == nil)
        #expect(InkSelection.distance(from: CGPoint(x: 5, y: 5), toSegment: CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0)) == 5)
        #expect(InkSelection.distance(from: CGPoint(x: 13, y: 4), toSegment: CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0)) == 5)
        #expect(InkSelection.distance(from: CGPoint(x: 3, y: 4), toSegment: .zero, .zero) == 5)
    }

    @Test("Ecken: Lage, Gegenüber, Griff in Reichweite")
    func corners() {
        let frame = SelectionFrame(rect: CGRect(x: 10, y: 20, width: 100, height: 50))
        #expect(frame.point(.topLeft) == CGPoint(x: 10, y: 20))
        #expect(frame.point(.topRight) == CGPoint(x: 110, y: 20))
        #expect(frame.point(.bottomLeft) == CGPoint(x: 10, y: 70))
        #expect(frame.point(.bottomRight) == CGPoint(x: 110, y: 70))
        #expect(SelectionCorner.allCases.map(\.opposite) == [.bottomRight, .bottomLeft, .topRight, .topLeft])
        #expect(frame.corner(at: CGPoint(x: 112, y: 73), reach: 10) == .bottomRight)
        #expect(frame.corner(at: CGPoint(x: 60, y: 45), reach: 10) == nil)
        // Kleiner Rahmen: Liegen zwei Griffe in Reichweite, gilt der nähere.
        let small = SelectionFrame(rect: CGRect(x: 0, y: 0, width: 12, height: 12))
        #expect(small.corner(at: CGPoint(x: 9, y: 10), reach: 20) == .bottomRight)
    }

    @Test("Verschieben: frei auf der Fläche, auf dem Blatt bis an den Rand")
    func move() {
        let frame = SelectionFrame(rect: CGRect(x: 10, y: 20, width: 100, height: 50))
        #expect(frame.moved(by: CGSize(width: 5, height: -500)).rect == CGRect(x: 15, y: -480, width: 100, height: 50))
        let page = CGRect(x: 0, y: 0, width: 300, height: 400)
        #expect(frame.moved(by: CGSize(width: 500, height: 500), within: page).rect == CGRect(x: 200, y: 350, width: 100, height: 50))
        #expect(frame.moved(by: CGSize(width: -500, height: -500), within: page).rect == CGRect(x: 0, y: 0, width: 100, height: 50))
        // Größer als das Blatt: Der Rahmen bleibt am Anfang.
        let wide = SelectionFrame(rect: CGRect(x: 10, y: 20, width: 400, height: 50))
        #expect(wide.moved(by: CGSize(width: 50, height: 0), within: page).rect.minX == 0)
    }

    @Test("Größe ändern: Seitenverhältnis bleibt, die gegenüberliegende Ecke steht")
    func resize() {
        let frame = SelectionFrame(rect: CGRect(x: 100, y: 100, width: 100, height: 50))
        let grown = frame.resized(dragging: .bottomRight, to: CGPoint(x: 300, y: 200))
        #expect(grown.rect == CGRect(x: 100, y: 100, width: 200, height: 100))
        let byHeight = frame.resized(dragging: .bottomRight, to: CGPoint(x: 210, y: 250))
        #expect(byHeight.rect == CGRect(x: 100, y: 100, width: 148, height: 74), "es gilt der Weg entlang der Diagonale")
        let topLeft = frame.resized(dragging: .topLeft, to: CGPoint(x: 150, y: 125))
        #expect(topLeft.rect == CGRect(x: 150, y: 125, width: 50, height: 25))
        let topRight = frame.resized(dragging: .topRight, to: CGPoint(x: 150, y: 125))
        #expect(topRight.rect == CGRect(x: 100, y: 125, width: 50, height: 25))
        let bottomLeft = frame.resized(dragging: .bottomLeft, to: CGPoint(x: 0, y: 200))
        #expect(bottomLeft.rect == CGRect(x: 0, y: 100, width: 200, height: 100))
        let tiny = frame.resized(dragging: .bottomRight, to: CGPoint(x: 100, y: 100))
        #expect(tiny.rect == CGRect(x: 100, y: 100, width: 24, height: 12), "nie kleiner als die Mindestgröße")
        #expect(SelectionFrame(rect: .zero).resized(dragging: .topLeft, to: CGPoint(x: 5, y: 5)).rect == .zero)
    }

    @Test("Ein dünner Rahmen (gerader Strich) wird beim Ziehen nicht aufgeblasen und lässt sich kürzen")
    func thinFrame() {
        let thin = SelectionFrame(rect: CGRect(x: 20, y: 100, width: 200, height: 4))
        let doubled = thin.resized(dragging: .bottomRight, to: CGPoint(x: 420, y: 108))
        #expect(doubled.rect == CGRect(x: 20, y: 100, width: 400, height: 8))
        let smaller = thin.resized(dragging: .bottomRight, to: CGPoint(x: 120, y: 102))
        #expect(smaller.rect == CGRect(x: 20, y: 100, width: 100, height: 2), "auch ein gerader Strich lässt sich kürzen")
        let least = thin.resized(dragging: .bottomRight, to: CGPoint(x: 20, y: 100))
        #expect(abs(least.rect.width - 24) < 0.001, "die lange Seite bleibt greifbar")
        let dot = SelectionFrame(rect: CGRect(x: 0, y: 0, width: 6, height: 6))
        #expect(dot.resized(dragging: .bottomRight, to: .zero).rect == dot.rect, "ein Punkt wird nicht zwangsweise größer")
        let flat = SelectionFrame(rect: CGRect(x: 0, y: 0, width: 400, height: 30))
        let along = flat.resized(dragging: .bottomRight, to: CGPoint(x: 200, y: 30))
        #expect(abs(along.rect.width - 201.1) < 0.2 && abs(along.rect.height / along.rect.width - 0.075) < 0.0001, "Ziehen entlang der langen Seite verkleinert")
        #expect(thin.scaled(by: 1.5).rect.width == 300)
        #expect(thin.scaled(by: 0.5).rect.width == 100)
    }

    @Test("Größe ändern auf dem Blatt: nicht über den Rand")
    func resizeWithinLimits() {
        let page = CGRect(x: 0, y: 0, width: 300, height: 400)
        let frame = SelectionFrame(rect: CGRect(x: 100, y: 100, width: 100, height: 50))
        #expect(frame.resized(dragging: .bottomRight, to: CGPoint(x: 900, y: 900), within: page).rect == CGRect(x: 100, y: 100, width: 200, height: 100))
        #expect(frame.resized(dragging: .topLeft, to: CGPoint(x: -900, y: -900), within: page).rect == CGRect(x: 0, y: 50, width: 200, height: 100))
        #expect(frame.resized(dragging: .topRight, to: CGPoint(x: 900, y: -900), within: page).rect == CGRect(x: 100, y: 50, width: 200, height: 100))
        #expect(frame.resized(dragging: .bottomLeft, to: CGPoint(x: -900, y: 900), within: page).rect == CGRect(x: 0, y: 100, width: 200, height: 100))
    }

    @Test("Größe um die Mitte ändern (Bedienungshilfen)")
    func scale() {
        let frame = SelectionFrame(rect: CGRect(x: 100, y: 100, width: 100, height: 50))
        #expect(frame.scaled(by: 2).rect == CGRect(x: 50, y: 75, width: 200, height: 100))
        #expect(frame.scaled(by: 0.01).rect == CGRect(x: 138, y: 119, width: 24, height: 12))
        #expect(frame.scaled(by: 0).rect == frame.rect)
        #expect(SelectionFrame(rect: .zero).scaled(by: 2).rect == .zero)
        let page = CGRect(x: 0, y: 0, width: 300, height: 400)
        #expect(frame.scaled(by: 10, within: page).rect == CGRect(x: 0, y: 50, width: 300, height: 150))
        let corner = SelectionFrame(rect: CGRect(x: 0, y: 0, width: 100, height: 50))
        #expect(corner.scaled(by: 2, within: page).rect == CGRect(x: 0, y: 0, width: 200, height: 100), "bleibt auf dem Blatt")
    }

    @Test("Abbildung für die Striche und Verhältnis der Strichstärke")
    func transform() {
        let frame = SelectionFrame(rect: CGRect(x: 100, y: 100, width: 100, height: 50))
        let target = SelectionFrame(rect: CGRect(x: 20, y: 40, width: 200, height: 100))
        let map = frame.transform(to: target)
        #expect(CGPoint(x: 100, y: 100).applying(map) == CGPoint(x: 20, y: 40))
        #expect(CGPoint(x: 200, y: 150).applying(map) == CGPoint(x: 220, y: 140))
        #expect(CGPoint(x: 150, y: 125).applying(map) == CGPoint(x: 120, y: 90))
        #expect(frame.widthFactor(to: target) == 2)
        let moved = frame.moved(by: CGSize(width: 7, height: -3))
        #expect(frame.transform(to: moved) == CGAffineTransform(translationX: 7, y: -3))
        #expect(frame.widthFactor(to: moved) == 1)
        let empty = SelectionFrame(rect: CGRect(x: 5, y: 5, width: 0, height: 0))
        #expect(empty.transform(to: target) == CGAffineTransform(translationX: 15, y: 35))
        #expect(empty.widthFactor(to: target) == 1)
    }
}
