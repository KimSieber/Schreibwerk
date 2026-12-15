//
//  LockTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.2)
//
//  Zweck: Prüft die App-Sperre – Einstellung je Gerät, Ein- und Ausschalten
//  nur mit Ausweis, Sperren beim Start und nach der Verzögerung im
//  Hintergrund, Entsperren mit Fehlschlag und neuem Versuch – sowie die
//  Abdeckung der Fenster. Face ID und Gerätecode ersetzt ein Ausweis mit
//  vorgegebenen Ergebnissen.
//
//  Abhängigkeiten: Testing, Foundation, LocalAuthentication, SwiftUI,
//  UIKit, SchreibwerkKern, Schreibwerk.
//

import Foundation
import LocalAuthentication
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

/// Uhr für Tests der Sperre: läuft nur weiter, wenn der Test sie stellt.
final class LockClock {
    /// Aktueller Zeitpunkt.
    var instant = ContinuousClock.now

    /// Stellt die Uhr vor.
    ///
    /// - Parameter seconds: Sekunden; negativ stellt sie zurück.
    func advance(_ seconds: Double) {
        instant = instant.advanced(by: .milliseconds(Int(seconds * 1000)))
    }
}

@Suite("App-Sperre auf dem Gerät")
struct LockModelTests {
    /// Modell mit eigener Einstellung, vorgegebenem Ausweis und stellbarer Uhr.
    private func makeModel(
        results: [Bool] = [true], capability: LockCapability = .faceID, defaults: UserDefaults = Support.defaults()
    ) -> (model: LockModel, authenticator: ScriptedAuthenticator, clock: LockClock, defaults: UserDefaults) {
        let authenticator = ScriptedAuthenticator(capability: capability, results: results)
        let clock = LockClock()
        let model = LockModel(defaults: defaults, arguments: [], authenticator: authenticator, now: { clock.instant })
        return (model, authenticator, clock, defaults)
    }

    @Test("Standard: ausgeschaltet, sofort, nicht gesperrt")
    func defaults() {
        let (model, _, _, _) = makeModel()
        #expect(!model.isEnabled)
        #expect(!model.isLocked)
        #expect(model.delay == .immediately)
        #expect(model.capability == .faceID)
        #expect(!model.hasFailed)
        #expect(!model.isAuthenticating)
    }

    @Test("Einschalten und Ausschalten nur mit Ausweis; die Einstellung bleibt auf dem Gerät")
    func switching() async {
        let (model, authenticator, _, defaults) = makeModel(results: [false, true, false, true])
        #expect(await model.setEnabled(false))
        #expect(authenticator.reasons.isEmpty)
        let refused = await model.setEnabled(true)
        #expect(!refused)
        #expect(!model.isEnabled)
        let enabled = await model.setEnabled(true)
        #expect(enabled)
        #expect(model.isEnabled)
        #expect(!model.isLocked)
        #expect(defaults.bool(forKey: LockModel.enabledKey))
        model.setDelay(.fiveMinutes)
        #expect(defaults.string(forKey: LockModel.delayKey) == LockDelay.fiveMinutes.rawValue)

        let restarted = LockModel(defaults: defaults, arguments: [], authenticator: authenticator, now: { ContinuousClock.now })
        #expect(restarted.isEnabled)
        #expect(restarted.isLocked)
        #expect(restarted.delay == .fiveMinutes)

        let keptOn = await model.setEnabled(false)
        #expect(!keptOn)
        #expect(model.isEnabled)
        let disabled = await model.setEnabled(false)
        #expect(disabled)
        #expect(!model.isEnabled)
        #expect(!defaults.bool(forKey: LockModel.enabledKey))
        #expect(authenticator.reasons.count == 4)
    }

    @Test("Ohne Biometrie und Code lässt sich die Sperre nicht einschalten")
    func unavailable() async {
        let (model, authenticator, _, _) = makeModel(capability: .unavailable)
        let enabled = await model.setEnabled(true)
        #expect(!enabled)
        #expect(!model.isEnabled)
        #expect(authenticator.reasons.isEmpty)
    }

    @Test("Beim Start gesperrt: Abfrage von selbst, Fehlschlag, neuer Versuch")
    func unlockAtStart() async {
        let defaults = Support.defaults()
        defaults.set(true, forKey: LockModel.enabledKey)
        let (model, authenticator, _, _) = makeModel(results: [false, true], defaults: defaults)
        #expect(model.isLocked)
        model.didActivate()
        #expect(await SyncSupport.wait { model.hasFailed })
        #expect(model.isLocked)
        model.didActivate()
        try? await Task.sleep(for: .milliseconds(200))
        #expect(authenticator.reasons.count == 1)
        await model.unlock()
        #expect(!model.isLocked)
        #expect(!model.hasFailed)
        await model.unlock()
        #expect(authenticator.reasons.count == 2)
    }

    @Test("Hintergrund: gesperrt wird erst nach Ablauf der Verzögerung")
    func background() async {
        let defaults = Support.defaults()
        defaults.set(true, forKey: LockModel.enabledKey)
        defaults.set(LockDelay.oneMinute.rawValue, forKey: LockModel.delayKey)
        let (model, authenticator, clock, _) = makeModel(defaults: defaults)
        await model.unlock()
        #expect(!model.isLocked)
        model.willEnterForeground()
        #expect(!model.isLocked)

        model.didEnterBackground()
        clock.advance(59)
        model.willEnterForeground()
        #expect(!model.isLocked)
        model.didActivate()

        model.didEnterBackground()
        clock.advance(61)
        model.willEnterForeground()
        #expect(model.isLocked)
        model.didActivate()
        #expect(await SyncSupport.wait { !model.isLocked })
        #expect(authenticator.reasons.count == 2)

        model.didEnterBackground()
        clock.advance(-10)
        model.willEnterForeground()
        #expect(model.isLocked)
    }

    @Test("Oberflächentests: leere Ablage beginnt ohne Sperre; Vorgaben aus den Startargumenten")
    func arguments() async {
        let defaults = Support.defaults()
        defaults.set(true, forKey: LockModel.enabledKey)
        defaults.set(LockDelay.oneMinute.rawValue, forKey: LockModel.delayKey)
        let kept = LockModel(defaults: defaults, arguments: ["-UITestStorage", "keep"])
        #expect(kept.isEnabled)
        let fresh = LockModel(defaults: defaults, arguments: ["-UITestStorage", "fresh", "-UITestAuthentication", "fail,ok"])
        #expect(!fresh.isEnabled)
        #expect(fresh.delay == .immediately)
        #expect(fresh.capability == .faceID)
        let first = await fresh.setEnabled(true)
        let second = await fresh.setEnabled(true)
        #expect(!first)
        #expect(second)
        let bare = LockModel(defaults: defaults, arguments: ["-UITestStorage"])
        #expect(!bare.isEnabled)

        #expect(ScriptedAuthenticator.fromArguments([]) == nil)
        #expect(ScriptedAuthenticator.fromArguments(["-UITestAuthentication"]) == nil)
        #expect(ScriptedAuthenticator.fromArguments(["-UITestAuthentication", "unavailable"])?.capability() == .unavailable)
        let empty = ScriptedAuthenticator(results: [])
        #expect(await empty.authenticate(reason: "x") == false)
        let repeating = ScriptedAuthenticator(results: [false, true])
        #expect(await repeating.authenticate(reason: "a") == false)
        #expect(await repeating.authenticate(reason: "b"))
        #expect(await repeating.authenticate(reason: "c"))
        #expect(repeating.reasons == ["a", "b", "c"])
    }

    @Test("Ausweis über das System: Verfahren zur Biometrie; im Simulator ohne Code nicht verfügbar")
    func systemAuthenticator() async {
        #expect(SystemAuthenticator.capability(for: .faceID) == .faceID)
        #expect(SystemAuthenticator.capability(for: .touchID) == .touchID)
        #expect(SystemAuthenticator.capability(for: .opticID) == .opticID)
        #expect(SystemAuthenticator.capability(for: .none) == .passcode)
        let system = SystemAuthenticator()
        if system.capability() == .unavailable {
            #expect(await system.authenticate(reason: "Test") == false)
        }
    }

    @Test("Ausweis über das System: Verfahren, Erfolg, Abbruch und fehlender Gerätecode mit vorgegebenem Zugang")
    func systemAuthenticatorWithContext() async {
        let nothing = ScriptedContext(policies: [], biometry: .none, outcome: true)
        let unavailable = SystemAuthenticator { nothing }
        #expect(unavailable.capability() == .unavailable)
        #expect(await unavailable.authenticate(reason: "Test") == false)
        #expect(nothing.reasons.isEmpty, "ohne Gerätecode wird das System nicht gefragt")

        let code = ScriptedContext(policies: [.deviceOwnerAuthentication], biometry: .none, outcome: true)
        let passcode = SystemAuthenticator { code }
        #expect(passcode.capability() == .passcode)
        #expect(await passcode.authenticate(reason: "Schreibwerk entsperren"))
        #expect(code.reasons == ["Schreibwerk entsperren"])

        let face = ScriptedContext(
            policies: [.deviceOwnerAuthentication, .deviceOwnerAuthenticationWithBiometrics], biometry: .faceID, outcome: false
        )
        let faceID = SystemAuthenticator { face }
        #expect(faceID.capability() == .faceID)
        #expect(await faceID.authenticate(reason: "a") == false, "ein Fehlschlag weist nicht aus")

        let cancelled = ScriptedContext(policies: [.deviceOwnerAuthentication], biometry: .touchID, outcome: nil)
        #expect(await SystemAuthenticator { cancelled }.authenticate(reason: "b") == false, "ein Abbruch weist nicht aus")
        #expect(cancelled.reasons == ["b"])
    }
}

/// Zugang zum System mit vorgegebenen Antworten: ersetzt Face ID und Gerätecode in Tests.
nonisolated final class ScriptedContext: LAContext, @unchecked Sendable {
    /// Verfahren, die das Gerät eingerichtet hat.
    private let policies: Set<Int>
    /// Biometrie des Geräts.
    private let biometry: LABiometryType
    /// Ergebnis der Abfrage; `nil` bricht mit einem Fehler ab.
    private let outcome: Bool?
    /// Begründungen der Abfragen in ihrer Reihenfolge.
    private(set) var reasons: [String] = []

    /// Legt den Zugang an.
    ///
    /// - Parameters:
    ///   - policies: eingerichtete Verfahren.
    ///   - biometry: Biometrie des Geräts.
    ///   - outcome: Ergebnis der Abfrage; `nil` für einen Abbruch.
    init(policies: [LAPolicy], biometry: LABiometryType, outcome: Bool?) {
        self.policies = Set(policies.map(\.rawValue))
        self.biometry = biometry
        self.outcome = outcome
        super.init()
    }

    /// Biometrie des Geräts.
    override var biometryType: LABiometryType {
        biometry
    }

    /// Sagt, ob ein Verfahren eingerichtet ist.
    ///
    /// - Parameters:
    ///   - policy: Verfahren.
    ///   - error: bleibt unberührt.
    /// - Returns: `true` für die vorgegebenen Verfahren.
    override func canEvaluatePolicy(_ policy: LAPolicy, error: NSErrorPointer) -> Bool {
        policies.contains(policy.rawValue)
    }

    /// Beantwortet die Abfrage mit dem vorgegebenen Ergebnis.
    ///
    /// - Parameters:
    ///   - policy: Verfahren.
    ///   - localizedReason: Begründung.
    ///   - reply: bekommt das Ergebnis oder den Abbruch.
    override func evaluatePolicy(_ policy: LAPolicy, localizedReason: String, reply: @escaping (Bool, Error?) -> Void) {
        reasons.append(localizedReason)
        if let outcome {
            reply(outcome, nil)
        } else {
            reply(false, LAError(.userCancel))
        }
    }
}

@Suite("Abdeckung der gesperrten App")
struct LockCoverTests {
    /// Modell mit eingeschalteter Sperre und vorgegebenem Ausweis.
    private func lockedModel(results: [Bool]) -> LockModel {
        let defaults = Support.defaults()
        defaults.set(true, forKey: LockModel.enabledKey)
        return LockModel(defaults: defaults, arguments: [], authenticator: ScriptedAuthenticator(results: results))
    }

    @Test("Gesperrt: Fenster liegt über allem; nach dem Entsperren verschwindet es")
    func lockedCover() async throws {
        let model = lockedModel(results: [false, true])
        let host = Support.window(size: CGSize(width: 400, height: 600))
        host.rootViewController = UIViewController()
        host.makeKeyAndVisible()
        let scene = try #require(host.windowScene)
        let controller = LockCoverController()
        #expect(controller.coverWindow(for: scene) == nil)
        controller.update()
        controller.attach(scene, model: model)
        controller.attach(scene, model: model)
        let cover = try #require(controller.coverWindow(for: scene))
        #expect(!cover.isHidden)
        #expect(cover.windowLevel > UIWindow.Level.alert)
        #expect(cover.isKeyWindow)

        controller.sceneChanged(scene, isActive: true)
        #expect(await SyncSupport.wait { model.hasFailed })
        #expect(!cover.isHidden)
        await model.unlock()
        #expect(await SyncSupport.wait { cover.isHidden })
        #expect(!cover.isKeyWindow)

        controller.sceneChanged(scene, isActive: false)
        #expect(!cover.isHidden)
        controller.sceneChanged(scene, isActive: true)
        #expect(cover.isHidden)
        controller.sceneChanged(nil, isActive: false)
        #expect(cover.isHidden)

        NotificationCenter.default.post(name: UIScene.willDeactivateNotification, object: scene)
        #expect(!cover.isHidden)
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        #expect(model.isLocked)
        NotificationCenter.default.post(name: UIScene.didActivateNotification, object: scene)
        #expect(await SyncSupport.wait { cover.isHidden })
        host.isHidden = true
    }

    @Test("Ausgeschaltete Sperre deckt nichts ab")
    func disabledCover() throws {
        let model = LockModel(defaults: Support.defaults(), arguments: [], authenticator: ScriptedAuthenticator())
        let host = Support.window(size: CGSize(width: 400, height: 600))
        let scene = try #require(host.windowScene)
        let controller = LockCoverController()
        controller.attach(scene, model: model)
        let cover = try #require(controller.coverWindow(for: scene))
        #expect(cover.isHidden)
        controller.sceneChanged(scene, isActive: false)
        #expect(cover.isHidden)
    }

    @Test("Ansichten: gesperrt, fehlgeschlagen, nur abgedeckt; die Szene wird gemeldet")
    func views() async {
        let locked = lockedModel(results: [false])
        Support.render(LockView(model: locked), size: CGSize(width: 400, height: 600))
        await locked.unlock()
        #expect(locked.hasFailed)
        Support.render(LockView(model: locked), size: CGSize(width: 400, height: 600))
        let open = LockModel(defaults: Support.defaults(), arguments: [], authenticator: ScriptedAuthenticator())
        Support.render(LockView(model: open), size: CGSize(width: 400, height: 600))
        let controller = LockCoverController()
        Support.render(
            Color.clear.background(LockSceneAttacher(controller: controller, model: open)),
            size: CGSize(width: 200, height: 200)
        )
        #expect(controller.model === open)
    }
}
