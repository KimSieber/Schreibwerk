//
//  TouchGuardTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.3, SW-54, SW-62)
//
//  Zweck: Tests zum Regelwerk der Berührungen: Reihenfolge von Hand und
//  Stift, wachsende Auflagefläche, alle drei Stufen, zwei Finger, alle
//  Schwellen des Blätterns, Höhe eines Auftragszeichens.
//
//  Abhängigkeiten: Testing, SchreibwerkKern.
//

import CoreGraphics
import Foundation
import Testing
@testable import SchreibwerkKern

/// Tests zum Handballenschutz.
@Suite("Handballenschutz")
struct TouchGuardTests {
    @Test("Die Startwerte der drei Stufen")
    func values() {
        #expect(PalmProtection.normal.lockTime == 0.8 && PalmProtection.normal.palmRadius == 35 && PalmProtection.normal.rewindTime == 0.3)
        #expect(PalmProtection.strong.lockTime == 3 && PalmProtection.strong.palmRadius == 28 && PalmProtection.strong.rewindTime == 0.6)
        #expect(PalmProtection.off.lockTime == 0 && PalmProtection.off.palmRadius == nil && PalmProtection.off.rewindTime == 0)
        #expect(PalmProtection.allCases.map(\.id) == ["normal", "strong", "off"])
        #expect(TouchGuard().protection == .normal)
    }

    @Test("Ohne Stift wirkt ein Finger, eine große Auflagefläche nie", arguments: [PalmProtection.normal, .strong])
    func radius(protection: PalmProtection) throws {
        let limit = try #require(protection.palmRadius)
        var hand = TouchGuard(protection: protection)
        #expect(hand.fingerBegan(1, radius: limit - 0.1, at: 1) == nil)
        #expect(hand.hasOnlyAccepted && hand.radius(of: 1) == limit - 0.1)
        #expect(hand.fingerBegan(1, radius: 99, at: 1) == nil, "derselbe Finger zählt nur einmal")
        hand.fingerEnded(1)
        #expect(!hand.hasOnlyAccepted && hand.radius(of: 1) == nil)
        #expect(hand.fingerBegan(2, radius: limit, at: 2) == .palm)
        #expect(hand.rejection(of: 2) == .palm && !hand.hasOnlyAccepted)
        #expect(hand.fingerMoved(2, radius: 60) == nil, "schon verworfen")
        #expect(hand.fingerMoved(7, radius: 60) == nil, "unbekannte Berührung")
    }

    @Test("Wächst eine Berührung über die Schwelle, wird sie rückwirkend verworfen – und bleibt es")
    func growing() {
        var hand = TouchGuard()
        hand.fingerBegan(1, radius: 20, at: 1)
        #expect(hand.fingerMoved(1, radius: 34) == nil)
        #expect(hand.fingerMoved(1, radius: 36) == .grown)
        #expect(hand.fingerMoved(1, radius: 10) == nil)
        #expect(hand.rejection(of: 1) == .grown && hand.radius(of: 1) == 36)
        // Auch eine Berührung in der Sperre gilt als Hand, sobald sie wächst: Ein zweiter Finger macht sie nicht wieder gültig.
        _ = hand.penBegan(9, at: 2)
        hand.fingerEnded(1)
        hand.penEnded(9, at: 3)
        #expect(hand.fingerBegan(2, radius: 20, at: 3.1) == .lifted)
        #expect(hand.fingerMoved(2, radius: 40) == .grown)
        #expect(hand.fingerBegan(3, radius: 20, at: 3.2) == .lifted)
    }

    @Test("Solange der Stift aufliegt, wirkt kein Finger; danach erst nach der Sperre", arguments: [PalmProtection.normal, .strong])
    func writing(protection: PalmProtection) {
        var hand = TouchGuard(protection: protection)
        #expect(hand.penBegan(1, at: 10) == TouchGuard.PenArrival(rejected: [], rewinds: false))
        #expect(hand.isPenDown && hand.rejection(radius: 5, at: 11) == .writing)
        #expect(hand.fingerBegan(2, radius: 5, at: 11) == .writing)
        #expect(hand.fingerBegan(3, radius: 5, at: 11) == .writing, "auch zwei Finger nicht")
        hand.penEnded(1, at: 12)
        hand.penEnded(1, at: 99)
        #expect(!hand.isPenDown)
        #expect(hand.rejection(of: 2) == .writing, "was während des Schreibens lag, bleibt verworfen")
        hand.fingerEnded(2)
        hand.fingerEnded(3)
        #expect(hand.rejection(radius: 5, at: 12 + protection.lockTime - 0.01) == .lifted)
        #expect(hand.rejection(radius: 5, at: 12 + protection.lockTime + 0.01) == nil)
    }

    @Test("Hand vor dem Stift: Die Berührung wird verworfen; folgt der Stift rasch, kehrt das Blatt zurück", arguments: [PalmProtection.normal, .strong])
    func handFirst(protection: PalmProtection) {
        var hand = TouchGuard(protection: protection)
        hand.fingerBegan(1, radius: 10, at: 5)
        #expect(hand.penBegan(8, at: 5 + protection.rewindTime - 0.01) == TouchGuard.PenArrival(rejected: [1], rewinds: true))
        #expect(hand.rejection(of: 1) == .beforePen)
        #expect(hand.penBegan(8, at: 6) == TouchGuard.PenArrival(rejected: [], rewinds: false), "derselbe Stift zählt nur einmal")

        var late = TouchGuard(protection: protection)
        late.fingerBegan(1, radius: 10, at: 5)
        #expect(late.penBegan(8, at: 5 + protection.rewindTime + 0.01) == TouchGuard.PenArrival(rejected: [1], rewinds: false))

        var gone = TouchGuard(protection: protection)
        gone.fingerBegan(1, radius: 10, at: 5)
        gone.fingerEnded(1)
        #expect(gone.penBegan(8, at: 5.1) == TouchGuard.PenArrival(rejected: [], rewinds: true), "auch wenn der Finger schon wieder abgehoben hat")
        gone.penEnded(8, at: 5.2)
        #expect(gone.penBegan(8, at: 5.25).rewinds == false, "der nächste Strich setzt nichts mehr zurück")
    }

    @Test("Zwei Finger, die beide nach dem Abheben kommen, dürfen rollen und zoomen; ein einzelner und ein dritter nicht")
    func twoFingers() {
        var hand = TouchGuard()
        _ = hand.penBegan(9, at: 1)
        hand.penEnded(9, at: 2)
        #expect(hand.fingerBegan(1, radius: 8, at: 2.2) == .lifted)
        #expect(hand.isWaitingForSecondFinger)
        #expect(hand.fingerBegan(2, radius: 8, at: 2.3) == nil)
        #expect(hand.rejection(of: 1) == nil && hand.hasOnlyAccepted && !hand.isWaitingForSecondFinger)
        #expect(hand.fingerBegan(3, radius: 8, at: 2.35) == .lifted)

        // Lag die Hand schon beim Schreiben, macht ein zweiter Finger sie nicht wieder gültig.
        var resting = TouchGuard()
        _ = resting.penBegan(9, at: 1)
        resting.fingerBegan(1, radius: 8, at: 1.5)
        resting.penEnded(9, at: 2)
        #expect(!resting.isWaitingForSecondFinger)
        #expect(resting.fingerBegan(2, radius: 8, at: 2.1) == .lifted)
        #expect(resting.rejection(of: 1) == .writing)
        // Eine große Auflagefläche als zweite Berührung zählt nicht als Finger.
        var palm = TouchGuard()
        _ = palm.penBegan(9, at: 1)
        palm.penEnded(9, at: 2)
        palm.fingerBegan(1, radius: 8, at: 2.1)
        #expect(palm.fingerBegan(2, radius: 50, at: 2.2) == .palm)
        #expect(palm.rejection(of: 1) == .lifted)
    }

    @Test("Stufe „Aus“: Finger wirken immer, auch neben dem Stift")
    func off() {
        var hand = TouchGuard(protection: .off)
        hand.fingerBegan(1, radius: 90, at: 1)
        #expect(hand.penBegan(9, at: 1.1) == TouchGuard.PenArrival(rejected: [], rewinds: false))
        #expect(hand.fingerBegan(2, radius: 90, at: 1.2) == nil)
        #expect(hand.fingerMoved(2, radius: 200) == nil)
        hand.penEnded(9, at: 1.3)
        #expect(hand.rejection(radius: 90, at: 1.31) == nil && hand.hasOnlyAccepted)
    }
}

/// Tests zum Blättern mit dem Finger und zur Höhe eines Auftragszeichens.
@Suite("Blättern mit dem Finger")
struct PageTurnTests {
    /// Blatt, das ganz in den Ausschnitt passt: beide Ränder sind zu sehen.
    private let both = SheetEdges(offset: -20, lowest: -20, highest: -20)

    @Test("Lage des Blatts: am linken Rand, am rechten Rand, dazwischen")
    func edges() {
        #expect(both.isAtLeft && both.isAtRight)
        let middle = SheetEdges(offset: 100, lowest: -20, highest: 300)
        #expect(!middle.isAtLeft && !middle.isAtRight)
        #expect(SheetEdges(offset: -18, lowest: -20, highest: 300).isAtLeft)
        #expect(!SheetEdges(offset: -17, lowest: -20, highest: 300).isAtLeft)
        #expect(SheetEdges(offset: 298, lowest: -20, highest: 300).isAtRight)
        #expect(!SheetEdges(offset: 297, lowest: -20, highest: 300).isAtRight)
        #expect(SheetEdges(offset: -20, lowest: -20, highest: -60).isAtRight, "ein schmales Blatt liegt an beiden Rändern")
    }

    @Test("Ab 90 Punkt und doppelt so weit waagerecht wie senkrecht wird geblättert")
    func thresholds() {
        #expect(PageTurn.direction(translation: CGPoint(x: -90, y: 0), edges: both) == .next)
        #expect(PageTurn.direction(translation: CGPoint(x: 90, y: 0), edges: both) == .previous)
        #expect(PageTurn.direction(translation: CGPoint(x: -89.9, y: 0), edges: both) == nil)
        #expect(PageTurn.direction(translation: CGPoint(x: 89.9, y: 0), edges: both) == nil)
        #expect(PageTurn.direction(translation: CGPoint(x: -100, y: 50), edges: both) == .next)
        #expect(PageTurn.direction(translation: CGPoint(x: -100, y: -50.1), edges: both) == nil)
        #expect(PageTurn.direction(translation: CGPoint(x: 0, y: 300), edges: both) == nil)
    }

    @Test("Ein vergrößertes Blatt muss schon am Rand liegen, und zwar am richtigen")
    func startsAtEdge() {
        let left = SheetEdges(offset: 0, lowest: 0, highest: 500), right = SheetEdges(offset: 500, lowest: 0, highest: 500)
        let middle = SheetEdges(offset: 250, lowest: 0, highest: 500)
        for x in [CGFloat(-400), 400] {
            #expect(PageTurn.direction(translation: CGPoint(x: x, y: 0), edges: middle) == nil)
        }
        #expect(PageTurn.direction(translation: CGPoint(x: 200, y: 0), edges: left) == .previous)
        #expect(PageTurn.direction(translation: CGPoint(x: -200, y: 0), edges: left) == nil)
        #expect(PageTurn.direction(translation: CGPoint(x: -200, y: 0), edges: right) == .next)
        #expect(PageTurn.direction(translation: CGPoint(x: 200, y: 0), edges: right) == nil)
    }

    @Test("Ein Auftragszeichen bleibt ganz auf dem Blatt")
    func signHeight() {
        let page = PageSize(width: 595, height: 842)
        #expect(AssignmentLayout.clampedY(300, pageSize: page) == 300)
        #expect(AssignmentLayout.clampedY(-50, pageSize: page) == 11)
        #expect(AssignmentLayout.clampedY(2000, pageSize: page) == 831)
        #expect(AssignmentLayout.clampedY(5, pageSize: PageSize(width: 10, height: 4)) == 11)
    }
}
