//
//  TouchGuardTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.3, SW-54, SW-62)
//
//  Geändert: 25.12.2026 (v0.6.1: Zoomen und Blättern mit dem Finger, SW-71, SW-70)
//
//  Geändert: 01.01.2027 (v0.7.1: zwei Finger mit großer Auflagefläche sind eine Geste, SW-86)
//
//  Zweck: Tests zum Regelwerk der Berührungen: Reihenfolge von Hand und
//  Stift, wachsende Auflagefläche, alle drei Stufen, zwei Finger – auch
//  flach aufliegend, mit am Gerät gemessenen Werten –, alle Schwellen des
//  Blätterns, Höhe eines Auftragszeichens.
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
        #expect(hand.penBegan(8, at: 5 + protection.rewindTime - 0.01) == TouchGuard.PenArrival(rejected: [1], rewinds: true, since: 5))
        #expect(hand.rejection(of: 1) == .beforePen)
        #expect(hand.penBegan(8, at: 5 + protection.rewindTime - 0.01) == TouchGuard.PenArrival(rejected: [], rewinds: false), "derselbe Stift zählt nur einmal")

        var late = TouchGuard(protection: protection)
        late.fingerBegan(1, radius: 10, at: 5)
        #expect(late.penBegan(8, at: 5 + protection.rewindTime + 0.01) == TouchGuard.PenArrival(rejected: [1], rewinds: false))

        var gone = TouchGuard(protection: protection)
        gone.fingerBegan(1, radius: 10, at: 5)
        gone.fingerEnded(1)
        #expect(gone.penBegan(8, at: 5.1) == TouchGuard.PenArrival(rejected: [], rewinds: true, since: 5), "auch wenn der Finger schon wieder abgehoben hat")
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

/// Tests zu den Regeln aus 0.6.1: gewollte Gesten, neu vergebene Kennungen, Leeren des Zustands (SW-70, SW-71).
@Suite("Handballenschutz: gewollte Gesten und hängende Zustände")
struct TouchGestureTests {
    @Test("SW-71: Zwei zugelassene Finger zoomen; wächst die Auflagefläche, bleibt die Geste", arguments: [PalmProtection.normal, .strong])
    func pinchGrows(protection: PalmProtection) throws {
        let limit = try #require(protection.palmRadius)
        var hand = TouchGuard(protection: protection)
        hand.fingerBegan(1, radius: 20, at: 1)
        hand.fingerBegan(2, radius: 22, at: 1 + TouchGuard.pairTime)
        #expect(!hand.isSpared(1))
        #expect(hand.fingerMoved(1, radius: limit + 1) == nil)
        #expect(hand.fingerMoved(2, radius: limit + 20) == nil)
        #expect(hand.hasOnlyAccepted && hand.isSpared(1) && hand.isSpared(2) && !hand.isSpared(7))
        #expect(hand.radius(of: 2) == limit + 20, "die Größe wird weiter vermerkt")
        // Hebt ein Finger ab, bleibt der andere Teil der Geste.
        hand.fingerEnded(2)
        #expect(hand.fingerMoved(1, radius: 90) == nil && hand.rejection(of: 1) == nil)
    }

    @Test("Setzt der zweite Finger erst spät auf, beginnt die Geste mit der Bewegung")
    func latePair() {
        var hand = TouchGuard()
        // Der Daumen der haltenden Hand ruht am Rand; die Schreibhand legt sich später auf und wächst, ohne zu wandern.
        hand.fingerBegan(1, radius: 20, at: 1, location: CGPoint(x: 10, y: 500))
        hand.fingerBegan(2, radius: 20, at: 1 + TouchGuard.pairTime + 0.01, location: CGPoint(x: 600, y: 700))
        #expect(hand.fingerMoved(2, radius: 30, location: CGPoint(x: 604, y: 703)) == nil)
        #expect(hand.fingerMoved(2, radius: 50, location: CGPoint(x: 606, y: 704)) == .grown, "die Hand wächst, bevor sie wandert")
        #expect(hand.rejection(of: 1) == nil)

        // Zwei Finger, nacheinander aufgesetzt, die sich bewegen: Zoomen.
        var pinch = TouchGuard()
        pinch.fingerBegan(1, radius: 20, at: 1, location: CGPoint(x: 300, y: 500))
        pinch.fingerBegan(2, radius: 20, at: 3, location: CGPoint(x: 400, y: 500))
        #expect(pinch.fingerMoved(1, radius: 24, location: CGPoint(x: 300 - TouchGuard.pairTravel, y: 500)) == nil)
        #expect(pinch.fingerMoved(2, radius: 60, location: CGPoint(x: 401, y: 500)) == nil, "auch der Finger, der noch ruht, gehört zur Geste")
        #expect(pinch.fingerMoved(1, radius: 60, location: CGPoint(x: 280, y: 500)) == nil)
        #expect(pinch.hasOnlyAccepted)
    }

    @Test("SW-70: Ein einzelner Finger, der schon ein Stück gezogen hat, wird nicht mehr wegen wachsender Auflagefläche verworfen")
    func singleFingerTravels() {
        var hand = TouchGuard()
        hand.fingerBegan(1, radius: 20, at: 1, location: CGPoint(x: 100, y: 100))
        #expect(hand.fingerMoved(1, radius: 30, location: CGPoint(x: 100 + TouchGuard.deliberateTravel, y: 100)) == nil)
        #expect(hand.fingerMoved(1, radius: 44, location: CGPoint(x: 180, y: 110)) == nil)
        #expect(hand.rejection(of: 1) == nil && hand.isSpared(1))
        // Zurück am Ausgangsort bleibt die Bewegung gewollt.
        #expect(hand.fingerMoved(1, radius: 50, location: CGPoint(x: 100, y: 100)) == nil)

        // Ohne Weg bleibt es bei der Regel aus SW-62: Die Hand wächst an ihrem Ort.
        var palm = TouchGuard()
        palm.fingerBegan(1, radius: 20, at: 1, location: CGPoint(x: 100, y: 100))
        #expect(palm.fingerMoved(1, radius: 44, location: CGPoint(x: 100 + TouchGuard.deliberateTravel - 1, y: 100)) == .grown)
        #expect(palm.fingerMoved(1, radius: 44, location: CGPoint(x: 300, y: 100)) == nil && palm.rejection(of: 1) == .grown, "verworfen bleibt verworfen")
        // Ohne Ort gibt es keinen Weg.
        var blind = TouchGuard()
        blind.fingerBegan(1, radius: 20, at: 1)
        #expect(blind.fingerMoved(1, radius: 20, location: CGPoint(x: 900, y: 900)) == nil)
        #expect(blind.fingerMoved(1, radius: 44, location: CGPoint(x: 900, y: 900)) == .grown)
    }

    @Test("Der Schutz aus SW-62 bleibt: große Auflagefläche von Anfang an, liegende Hand, Stift auf einer laufenden Geste")
    func protectionStays() {
        var hand = TouchGuard()
        // Von Anfang an groß und schon länger liegend: nie eine Geste, auch nicht mit einem zweiten Finger. Seit 0.7.1
        // kommt der zweite hier später als `pairTime` – kurz nacheinander wären die beiden eine Geste (SW-86).
        #expect(hand.fingerBegan(1, radius: 40, at: 1) == .palm)
        #expect(hand.fingerBegan(2, radius: 20, at: 1.6) == nil)
        #expect(hand.fingerMoved(2, radius: 40) == .grown, "neben einer liegenden Hand gibt es keine Zwei-Finger-Geste")
        #expect(hand.rejection(of: 1) == .palm)

        // Der Stift beendet auch eine gewollte Geste.
        var pinch = TouchGuard()
        pinch.fingerBegan(1, radius: 20, at: 5)
        pinch.fingerBegan(2, radius: 20, at: 5.1)
        #expect(pinch.fingerMoved(1, radius: 50) == nil)
        #expect(pinch.penBegan(9, at: 5.2) == TouchGuard.PenArrival(rejected: [1, 2], rewinds: true, since: 5))
        #expect(pinch.rejection(of: 1) == .beforePen && pinch.rejection(of: 2) == .beforePen)

        // Stufe „Aus“: nichts wird verworfen, nichts vermerkt.
        var off = TouchGuard(protection: .off)
        off.fingerBegan(1, radius: 20, at: 1)
        off.fingerBegan(2, radius: 20, at: 1.1)
        #expect(off.fingerMoved(1, radius: 90) == nil && !off.isSpared(1))
    }

    @Test("SW-70: Eine neu vergebene Kennung erbt keine alte Entscheidung – weder die eines Fingers noch die eines Stifts")
    func reusedIdentifier() {
        var hand = TouchGuard()
        #expect(hand.fingerBegan(1, radius: 50, at: 1) == .palm)
        #expect(hand.fingerBegan(1, radius: 10, at: 1) == .palm, "dieselbe Berührung, von einem zweiten Beobachter gemeldet")
        // Das Abheben wurde nie gemeldet; das System vergibt die Kennung neu.
        #expect(hand.fingerBegan(1, radius: 10, at: 30) == nil)
        #expect(hand.began(of: 1) == 30 && hand.radius(of: 1) == 10 && hand.began(of: 2) == nil)

        // Ein stehen gebliebener Stift: Seine Kennung gehört jetzt einem Finger.
        var pen = TouchGuard()
        _ = pen.penBegan(5, at: 1)
        #expect(pen.isPenDown)
        #expect(pen.fingerBegan(5, radius: 10, at: 30) == nil)
        #expect(!pen.isPenDown)

        // Ein stehen gebliebener Finger: Seine Kennung gehört jetzt dem Stift.
        var finger = TouchGuard()
        finger.fingerBegan(5, radius: 10, at: 1)
        #expect(finger.penBegan(5, at: 30) == TouchGuard.PenArrival(rejected: [], rewinds: false))
        #expect(finger.isPenDown && finger.radius(of: 5) == nil)

        // Derselbe Stift mit neuem Zeitpunkt ist ein neuer Strich: Liegende Finger werden verworfen.
        var again = TouchGuard()
        _ = again.penBegan(5, at: 1)
        again.penEnded(7, at: 1.5)
        again.fingerEnded(5)
        var stale = again
        stale.reset()
        stale.fingerBegan(1, radius: 10, at: 40)
        _ = stale.penBegan(5, at: 41)
        #expect(stale.penBegan(5, at: 41) == TouchGuard.PenArrival(rejected: [], rewinds: false))
        stale.fingerEnded(1)
        stale.fingerBegan(2, radius: 10, at: 50)
        #expect(stale.rejection(of: 2) == .writing)
    }

    @Test("SW-70: Leeren vergisst Stifte, Finger und Zeitpunkte; die Stufe bleibt")
    func reset() {
        var hand = TouchGuard(protection: .strong)
        _ = hand.penBegan(9, at: 1)
        hand.fingerBegan(1, radius: 10, at: 1.1)
        #expect(hand.isPenDown && hand.rejection(of: 1) == .writing && hand.earliestFingerBegan == 1.1)
        hand.reset()
        #expect(!hand.isPenDown && hand.radius(of: 1) == nil && hand.earliestFingerBegan == nil && hand.protection == .strong)
        #expect(hand.fingerBegan(2, radius: 10, at: 1.2) == nil, "auch die Sperre nach dem Abheben beginnt neu")
        #expect(hand == {
            var fresh = TouchGuard(protection: .strong)
            fresh.fingerBegan(2, radius: 10, at: 1.2)
            return fresh
        }())
    }

    @Test("Die Rückkehr nennt, seit wann: die früheste der betroffenen Berührungen")
    func since() {
        var hand = TouchGuard()
        hand.fingerBegan(1, radius: 10, at: 5)
        hand.fingerBegan(2, radius: 10, at: 5.2)
        #expect(hand.earliestFingerBegan == 5)
        #expect(hand.penBegan(8, at: 5.3).since == 5, "beide Finger liegen noch")
        var gone = TouchGuard()
        gone.fingerBegan(1, radius: 10, at: 5)
        gone.fingerEnded(1)
        #expect(gone.penBegan(8, at: 5.1).since == 5)
        var late = TouchGuard()
        late.fingerBegan(1, radius: 10, at: 5)
        #expect(late.penBegan(8, at: 9).since == nil, "ohne Rückkehr kein Zeitpunkt")
    }
}

/// Tests zur Regel aus 0.7.1: Zwei Finger, die kurz nacheinander aufsetzen, sind eine Geste – auch flach aufliegend (SW-86).
///
/// Die Auflageflächen sind am iPad gemessen (Abgleichprotokoll vom 01.01.2027): Gespreizte Finger setzen mit 42, 52,
/// 63 und 73 Punkt Halbmesser auf; die Schwelle der Stufe „Normal“ liegt bei 35 Punkt.
@Suite("Handballenschutz: zwei Finger sind eine Geste (SW-86)")
struct TouchPairTests {
    /// Am Gerät gemessene Halbmesser gespreizter Finger in Punkt.
    static let measured: [Double] = [42, 52, 63, 73]
    /// Paare aus Halbmessern: beide groß in jeder Reihenfolge, dazu je ein kleiner Finger vor und nach einem großen.
    static let pairs: [[Double]] = measured.flatMap { first in measured.map { [first, $0] } } + measured.flatMap { [[20, $0], [$0, 20]] }

    @Test("Zwei Finger kurz nacheinander dürfen rollen und zoomen, auch mit großer Auflagefläche und in jeder Reihenfolge", arguments: pairs)
    func pair(radii: [Double]) {
        var hand = TouchGuard()
        hand.fingerBegan(1, radius: radii[0], at: 10, location: CGPoint(x: 200, y: 700))
        let second = hand.fingerBegan(2, radius: radii[1], at: 10.2, location: CGPoint(x: 700, y: 200))
        #expect(second == nil, "zweiter Finger mit \(radii[1]) pt nach einem mit \(radii[0]) pt")
        #expect(hand.rejection(of: 1) == nil && hand.rejection(of: 2) == nil && hand.hasOnlyAccepted, "\(radii)")
        // Beim Zusammenziehen liegen die Finger noch flacher auf: Die Geste bleibt.
        let first = hand.fingerMoved(1, radius: 80, location: CGPoint(x: 260, y: 640))
        let other = hand.fingerMoved(2, radius: 80, location: CGPoint(x: 640, y: 260))
        #expect(first == nil && other == nil && hand.hasOnlyAccepted, "wachsende Auflagefläche verwirft das Paar nicht")
    }

    @Test("Beide Finger im selben Augenblick: Auch dann ist es eine Geste", arguments: [PalmProtection.normal, .strong])
    func together(protection: PalmProtection) {
        var hand = TouchGuard(protection: protection)
        hand.fingerBegan(1, radius: 63, at: 4)
        #expect(hand.fingerBegan(2, radius: 52, at: 4) == nil)
        #expect(hand.hasOnlyAccepted)
    }

    @Test("Solange der Stift aufliegt, bewirkt kein Finger etwas – auch nicht zu zweit")
    func penDown() {
        var hand = TouchGuard()
        _ = hand.penBegan(9, at: 1)
        #expect(hand.fingerBegan(1, radius: 52, at: 2) == .writing)
        #expect(hand.fingerBegan(2, radius: 63, at: 2.1) == .writing)
        #expect(hand.rejection(of: 1) == .writing)
        var small = TouchGuard()
        _ = small.penBegan(9, at: 1)
        #expect(small.fingerBegan(1, radius: 10, at: 2) == .writing)
        #expect(small.fingerBegan(2, radius: 10, at: 2.1) == .writing)
        // Die Hand liegt noch vom Schreiben: Ein neuer Kontakt daneben macht sie nicht zur Geste.
        small.penEnded(9, at: 3)
        #expect(small.fingerBegan(3, radius: 52, at: 5) == .palm)
        #expect(small.fingerBegan(4, radius: 52, at: 5.1) == .palm)
    }

    @Test("Ein einzelner Kontakt mit großer Auflagefläche bewirkt nichts", arguments: measured)
    func single(radius: Double) {
        var hand = TouchGuard()
        #expect(hand.fingerBegan(1, radius: radius, at: 1, location: CGPoint(x: 100, y: 100)) == .palm)
        #expect(hand.fingerMoved(1, radius: radius, location: CGPoint(x: 400, y: 100)) == nil, "verworfen bleibt verworfen")
        #expect(hand.rejection(of: 1) == .palm && !hand.hasOnlyAccepted)
    }

    @Test("Kommt der zweite Finger später als die Frist, bleibt der große Kontakt verworfen")
    func late() {
        var hand = TouchGuard()
        #expect(hand.fingerBegan(1, radius: 52, at: 1) == .palm)
        #expect(hand.fingerBegan(2, radius: 63, at: 1 + TouchGuard.pairTime + 0.1) == .palm)
        #expect(hand.rejection(of: 1) == .palm)
        var mixed = TouchGuard()
        #expect(mixed.fingerBegan(1, radius: 52, at: 1) == .palm)
        #expect(mixed.fingerBegan(2, radius: 20, at: 1 + TouchGuard.pairTime + 0.1) == nil, "ein kleiner Finger wirkt für sich")
        #expect(mixed.rejection(of: 1) == .palm, "die liegende Hand bleibt verworfen")
        #expect(mixed.fingerMoved(2, radius: 40) == .grown, "neben einer liegenden Hand gibt es keine Geste")
        // Genau an der Frist gilt das Paar noch.
        var edge = TouchGuard()
        edge.fingerBegan(1, radius: 52, at: 1)
        #expect(edge.fingerBegan(2, radius: 63, at: 1 + TouchGuard.pairTime) == nil)
    }

    @Test("Ein dritter großer Kontakt gehört nicht zur Geste; die beiden Finger arbeiten weiter")
    func third() {
        var hand = TouchGuard()
        hand.fingerBegan(1, radius: 52, at: 1)
        hand.fingerBegan(2, radius: 42, at: 1.1)
        #expect(hand.fingerBegan(3, radius: 73, at: 1.2) == .palm)
        #expect(hand.rejection(of: 1) == nil && hand.rejection(of: 2) == nil)
        #expect(hand.fingerMoved(1, radius: 80) == nil)
    }

    @Test("Folgt der Stift den beiden Fingern rasch, kehrt das Blatt zurück; später enden nur Rollen und Zoomen", arguments: [PalmProtection.normal, .strong])
    func penFollows(protection: PalmProtection) {
        var hand = TouchGuard(protection: protection)
        hand.fingerBegan(1, radius: 52, at: 5)
        hand.fingerBegan(2, radius: 63, at: 5.1)
        let arrival = hand.penBegan(9, at: 5.1 + protection.rewindTime)
        #expect(arrival == TouchGuard.PenArrival(rejected: [1, 2], rewinds: true, since: 5))
        #expect(hand.rejection(of: 1) == .beforePen && hand.rejection(of: 2) == .beforePen)

        var calm = TouchGuard(protection: protection)
        calm.fingerBegan(1, radius: 52, at: 5)
        calm.fingerBegan(2, radius: 63, at: 5.1)
        #expect(calm.penBegan(9, at: 8) == TouchGuard.PenArrival(rejected: [1, 2], rewinds: false))
    }

    @Test("Stufe „Stark“: Die Schwelle liegt bei 28 Punkt; das Paar gilt auch dort, der einzelne Kontakt nicht")
    func strong() {
        var hand = TouchGuard(protection: .strong)
        #expect(hand.fingerBegan(1, radius: 30, at: 1) == .palm)
        #expect(hand.fingerBegan(2, radius: 30, at: 1.3) == nil)
        #expect(hand.hasOnlyAccepted)
        hand.fingerEnded(1)
        hand.fingerEnded(2)
        #expect(hand.fingerBegan(3, radius: 30, at: 9) == .palm)
        #expect(hand.fingerBegan(4, radius: 73, at: 10) == .palm, "später als die Frist")
    }

    @Test("Stufe „Aus“: Finger wirken immer, einzeln und zu zweit")
    func off() {
        var hand = TouchGuard(protection: .off)
        #expect(hand.fingerBegan(1, radius: 73, at: 1) == nil)
        #expect(hand.fingerBegan(2, radius: 73, at: 3) == nil)
        #expect(hand.fingerMoved(1, radius: 120) == nil && hand.hasOnlyAccepted)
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
        // SW-70: Nach leichtem Zoomen ragt das Blatt wenige Punkt über den Ausschnitt; sein Rand liegt im Bild.
        let slight = SheetEdges(offset: -8, lowest: -20, highest: -8, margin: 20)
        #expect(slight.isAtLeft && slight.isAtRight)
        #expect(SheetEdges(offset: 0, lowest: -20, highest: 300, margin: 20).isAtLeft, "der Blattrand liegt genau am Bildrand")
        #expect(!SheetEdges(offset: 0.5, lowest: -20, highest: 300, margin: 20).isAtLeft, "vergrößert und nicht am Rand")
        #expect(SheetEdges(offset: 280, lowest: -20, highest: 300, margin: 20).isAtRight)
        #expect(!SheetEdges(offset: 279, lowest: -20, highest: 300, margin: 20).isAtRight)
        #expect(SheetEdges(offset: -19, lowest: -20, highest: 300, margin: 1).isAtLeft, "mindestens die alte Abweichung")
    }

    @Test("Ab 90 Punkt und überwiegend waagerecht wird geblättert – auch im Bogen eines Daumens (SW-70)")
    func thresholds() {
        #expect(PageTurn.direction(translation: CGPoint(x: -90, y: 0), edges: both) == .next)
        #expect(PageTurn.direction(translation: CGPoint(x: 90, y: 0), edges: both) == .previous)
        #expect(PageTurn.direction(translation: CGPoint(x: -89.9, y: 0), edges: both) == nil)
        #expect(PageTurn.direction(translation: CGPoint(x: 89.9, y: 0), edges: both) == nil)
        #expect(PageTurn.direction(translation: CGPoint(x: -100, y: 50), edges: both) == .next)
        #expect(PageTurn.direction(translation: CGPoint(x: -100, y: -50.1), edges: both) == .next)
        #expect(PageTurn.direction(translation: CGPoint(x: 110, y: 70), edges: both) == .previous, "bogenförmiger Zug")
        #expect(PageTurn.direction(translation: CGPoint(x: 100, y: 100), edges: both) == .previous)
        #expect(PageTurn.direction(translation: CGPoint(x: -100, y: -100.1), edges: both) == nil, "überwiegend senkrecht rollt nur")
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
