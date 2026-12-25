//
//  LockModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.2)
//
//  Zweck: Zustand der optionalen App-Sperre auf diesem Gerät – ob sie
//  eingeschaltet ist, mit welcher Verzögerung sie greift, ob die App
//  gerade gesperrt ist – und das Entsperren.
//
//  - Die Einstellung liegt in den Einstellungen des Geräts, nicht in der
//    Ablage: Jedes Gerät entscheidet für sich.
//  - Ein- und Ausschalten verlangen, dass sich der Nutzer ausweist. So
//    lässt sich die Sperre weder versehentlich einschalten, ohne dass das
//    Entsperren funktioniert, noch von jemandem ausschalten, der nur das
//    entsperrte Gerät in der Hand hat.
//  - Die Dauer im Hintergrund misst eine Uhr, die auch im Ruhezustand des
//    Geräts weiterläuft und sich nicht verstellen lässt.
//  - Schlägt das Entsperren fehl oder wird es abgebrochen, bleibt die App
//    gesperrt; es gibt keinen Weg an der Sperre vorbei.
//
//  Abgrenzung: Die Regeln stehen im Kern (`LockState`), die Abdeckung der
//  Fenster in `LockCover`.
//
//  Abhängigkeiten: Foundation, Observation, SchreibwerkKern,
//  DeviceAuthenticator, StorageLocation (Startargument der Oberflächentests),
//  TestArguments.
//

import Foundation
import Observation
import SchreibwerkKern

/// Zustand der App-Sperre.
@Observable
final class LockModel {
    /// Schlüssel der Einstellung „Sperre eingeschaltet“.
    nonisolated static let enabledKey = "lock.enabled"
    /// Schlüssel der Einstellung „Verzögerung“.
    nonisolated static let delayKey = "lock.delay"

    /// Regeln und aktueller Zustand.
    private(set) var state: LockState
    /// `true`, solange Face ID oder Gerätecode abgefragt werden.
    private(set) var isAuthenticating = false
    /// `true`, wenn der letzte Versuch zu entsperren fehlschlug oder abgebrochen wurde.
    private(set) var hasFailed = false

    /// Ausweisen am Gerät.
    @ObservationIgnored private let authenticator: DeviceAuthenticating
    /// Einstellungen des Geräts.
    @ObservationIgnored private let defaults: UserDefaults
    /// Liefert den aktuellen Zeitpunkt einer durchlaufenden Uhr.
    @ObservationIgnored private let now: () -> ContinuousClock.Instant
    /// Zeitpunkt des Wechsels in den Hintergrund.
    @ObservationIgnored private var backgroundedAt: ContinuousClock.Instant?
    /// `true`, wenn beim nächsten Aktivwerden von selbst nach dem Ausweis gefragt wird.
    @ObservationIgnored private var promptsOnActivation: Bool

    /// Liest die Einstellung und sperrt, wenn die Sperre eingeschaltet ist.
    ///
    /// - Parameters:
    ///   - defaults: Einstellungen des Geräts.
    ///   - arguments: Startargumente, soweit sie wirken dürfen; Oberflächentests mit leerer Ablage
    ///     beginnen ohne Sperre und können das Ausweisen vorgeben.
    ///   - authenticator: Ausweisen am Gerät; `nil` wählt das System oder die Vorgabe der Startargumente.
    ///   - now: liefert den aktuellen Zeitpunkt.
    init(
        defaults: UserDefaults = .standard,
        arguments: TestArguments = .current,
        authenticator: DeviceAuthenticating? = nil,
        now: @escaping () -> ContinuousClock.Instant = { ContinuousClock.now }
    ) {
        if arguments.contains(StorageLocationResolver.uiTestArgument), arguments.value(of: StorageLocationResolver.uiTestArgument) != "keep" {
            defaults.removeObject(forKey: Self.enabledKey)
            defaults.removeObject(forKey: Self.delayKey)
        }
        self.defaults = defaults
        self.authenticator = authenticator ?? Self.scriptedAuthenticator(arguments) ?? SystemAuthenticator()
        self.now = now
        let delay = defaults.string(forKey: Self.delayKey).flatMap(LockDelay.init(rawValue:)) ?? .immediately
        let initial = LockState(isEnabled: defaults.bool(forKey: Self.enabledKey), delay: delay)
        state = initial
        promptsOnActivation = initial.isLocked
    }

    /// Ausweisen mit den Vorgaben eines Oberflächentests.
    ///
    /// Die Vorgaben der Oberflächentests (Sperre zurücksetzen, Ausweis vorgeben) gelten nur in Debug-Bauten: Dort
    /// liefert `TestArguments` nichts, und den vorgegebenen Ausweis (`ScriptedAuthenticator`) gibt es im Release-Bau
    /// gar nicht. In der veröffentlichten App führt kein Startargument an der Sperre vorbei.
    ///
    /// - Parameter arguments: Startargumente, soweit sie wirken dürfen.
    /// - Returns: Ausweis mit vorgegebenen Ergebnissen; `nil` ohne Vorgabe und in jedem Release-Bau.
    nonisolated static func scriptedAuthenticator(_ arguments: TestArguments) -> DeviceAuthenticating? {
        #if DEBUG
        return ScriptedAuthenticator.fromArguments(arguments)
        #else
        return nil
        #endif
    }

    /// `true`, wenn die Sperre eingeschaltet ist.
    var isEnabled: Bool {
        state.isEnabled
    }

    /// `true`, solange die App gesperrt ist.
    var isLocked: Bool {
        state.isLocked
    }

    /// Gewählte Verzögerung.
    var delay: LockDelay {
        state.delay
    }

    /// Womit sich der Nutzer auf diesem Gerät ausweisen kann.
    var capability: LockCapability {
        authenticator.capability()
    }

    /// Schaltet die Sperre ein oder aus, nachdem sich der Nutzer ausgewiesen hat.
    ///
    /// - Parameter enabled: `true` zum Einschalten.
    /// - Returns: `true`, wenn die Einstellung jetzt dem Wunsch entspricht.
    @discardableResult
    func setEnabled(_ enabled: Bool) async -> Bool {
        guard enabled != state.isEnabled else {
            return true
        }
        guard !isAuthenticating, capability != .unavailable || !enabled else {
            return false
        }
        isAuthenticating = true
        let reason = enabled ? String(localized: "Sperre einschalten") : String(localized: "Sperre ausschalten")
        let confirmed = await authenticator.authenticate(reason: reason)
        isAuthenticating = false
        guard confirmed else {
            return false
        }
        state.setEnabled(enabled)
        defaults.set(enabled, forKey: Self.enabledKey)
        return true
    }

    /// Wählt die Verzögerung.
    ///
    /// - Parameter delay: neue Verzögerung.
    func setDelay(_ delay: LockDelay) {
        state.delay = delay
        defaults.set(delay.rawValue, forKey: Self.delayKey)
    }

    /// Merkt sich den Zeitpunkt, zu dem die App in den Hintergrund wechselt.
    func didEnterBackground() {
        backgroundedAt = now()
    }

    /// Sperrt bei der Rückkehr aus dem Hintergrund, wenn die Verzögerung abgelaufen ist.
    func willEnterForeground() {
        guard let since = backgroundedAt else {
            return
        }
        backgroundedAt = nil
        let elapsed = now() - since
        let wasLocked = state.isLocked
        state.returned(afterBackground: Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) * 1e-18)
        if state.isLocked, !wasLocked {
            hasFailed = false
            promptsOnActivation = true
        }
    }

    /// Fragt beim Aktivwerden einmal von selbst nach dem Ausweis, wenn die App gesperrt ist.
    ///
    /// Nur einmal je Sperrung: Die Abfrage des Systems lässt die App selbst
    /// kurz inaktiv und wieder aktiv werden; ohne diese Grenze folgte auf
    /// einen Abbruch sofort die nächste Abfrage.
    func didActivate() {
        guard state.isLocked, promptsOnActivation else {
            return
        }
        promptsOnActivation = false
        Task { await unlock() }
    }

    /// Fragt Face ID oder Gerätecode ab und hebt die Sperre auf, wenn sich der Nutzer ausweist.
    func unlock() async {
        guard state.isLocked, !isAuthenticating else {
            return
        }
        promptsOnActivation = false
        isAuthenticating = true
        hasFailed = false
        let confirmed = await authenticator.authenticate(reason: String(localized: "Schreibwerk entsperren"))
        isAuthenticating = false
        if confirmed {
            state.unlocked()
        } else {
            hasFailed = true
        }
    }
}
