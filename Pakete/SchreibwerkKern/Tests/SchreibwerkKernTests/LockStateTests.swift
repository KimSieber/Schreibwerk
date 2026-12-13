//
//  LockStateTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.2)
//
//  Zweck: Prüft die Regeln der App-Sperre – gesperrt beim Start, nach
//  Ablauf der Verzögerung im Hintergrund, Abdeckung im App-Umschalter.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("App-Sperre")
struct LockStateTests {
    @Test("Ausgeschaltet: nie gesperrt, nie abgedeckt")
    func disabled() {
        var state = LockState()
        #expect(!state.isEnabled)
        #expect(!state.isLocked)
        #expect(state.delay == .immediately)
        state.returned(afterBackground: 10_000)
        #expect(!state.isLocked)
        #expect(!state.needsCover(isActive: false))
        #expect(!state.needsCover(isActive: true))
    }

    @Test("Eingeschaltet: beim Start gesperrt, nach dem Entsperren offen")
    func lockedAtStart() {
        var state = LockState(isEnabled: true, delay: .oneMinute)
        #expect(state.isLocked)
        #expect(state.needsCover(isActive: true))
        state.unlocked()
        #expect(!state.isLocked)
        #expect(!state.needsCover(isActive: true))
        #expect(state.needsCover(isActive: false))
    }

    @Test("Verzögerung: sofort, nach einer und nach fünf Minuten")
    func delays() {
        #expect(LockDelay.allCases.map(\.seconds) == [0, 60, 300])
        #expect(Set(LockDelay.allCases.map(\.id)).count == 3)
        for (delay, short, long) in [(LockDelay.immediately, 0.0, 1.0), (.oneMinute, 59.0, 60.0), (.fiveMinutes, 299.0, 300.0)] {
            var state = LockState(isEnabled: true, delay: delay)
            state.unlocked()
            if delay != .immediately {
                state.returned(afterBackground: short)
                #expect(!state.isLocked)
            }
            state.returned(afterBackground: long)
            #expect(state.isLocked)
        }
        var state = LockState(isEnabled: true, delay: .fiveMinutes)
        state.unlocked()
        state.returned(afterBackground: -5)
        #expect(state.isLocked)
    }

    @Test("Einschalten sperrt nicht sofort; Ausschalten hebt die Sperre auf")
    func switching() {
        var state = LockState()
        state.setEnabled(true)
        #expect(state.isEnabled)
        #expect(!state.isLocked)
        state.returned(afterBackground: 0)
        #expect(state.isLocked)
        state.setEnabled(false)
        #expect(!state.isLocked)
        #expect(!state.isEnabled)
        state.delay = .fiveMinutes
        #expect(state.delay == .fiveMinutes)
    }
}
