//
//  DeviceAuthenticator.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.2)
//  Geändert: 15.12.2026 (v0.2.1: Zugang zum System lässt sich für Tests
//  vorgeben)
//
//  Zweck: Weist den Nutzer für die App-Sperre aus – mit Face ID, Touch ID
//  oder Optic ID, ersatzweise mit dem Gerätecode – und sagt, was das Gerät
//  davon eingerichtet hat.
//
//  - `DeviceAuthenticating`: Schnittstelle, damit Tests ohne Face ID und
//    Gerätecode auskommen.
//  - `SystemAuthenticator`: Anbindung an LocalAuthentication. Den Zugang
//    zum System (`LAContext`) legt eine Fabrik an; Tests geben dort einen
//    eigenen Zugang vor und prüfen so beide Wege ohne Face ID.
//  - `ScriptedAuthenticator`: liefert vorgegebene Ergebnisse; für Einzel-
//    und Oberflächentests (Startargument `-UITestAuthentication`). Nur in
//    Debug-Bauten vorhanden (seit 0.6.1, SW-82).
//
//  Abhängigkeiten: Foundation, LocalAuthentication, TestArguments.
//

import Foundation
import LocalAuthentication

/// Womit sich der Nutzer auf diesem Gerät ausweisen kann.
nonisolated enum LockCapability: Equatable, Sendable {
    /// Face ID, ersatzweise Gerätecode.
    case faceID
    /// Touch ID, ersatzweise Gerätecode.
    case touchID
    /// Optic ID, ersatzweise Gerätecode.
    case opticID
    /// Nur Gerätecode.
    case passcode
    /// Weder Biometrie noch Gerätecode eingerichtet.
    case unavailable
}

/// Ausweisen des Nutzers am Gerät.
nonisolated protocol DeviceAuthenticating: Sendable {
    /// Stellt fest, womit sich der Nutzer ausweisen kann.
    ///
    /// - Returns: eingerichtetes Verfahren oder `unavailable`.
    func capability() -> LockCapability

    /// Fragt Biometrie oder Gerätecode ab.
    ///
    /// - Parameter reason: Begründung, die das System anzeigt.
    /// - Returns: `true`, wenn sich der Nutzer ausgewiesen hat; `false` bei Fehlschlag oder Abbruch.
    func authenticate(reason: String) async -> Bool
}

/// Ausweisen über LocalAuthentication.
nonisolated struct SystemAuthenticator: DeviceAuthenticating {
    /// Legt für jede Abfrage einen frischen Zugang zum System an.
    let makeContext: @Sendable () -> LAContext

    /// Legt den Ausweis über das System an.
    ///
    /// - Parameter makeContext: Fabrik für den Zugang zum System; Tests geben einen eigenen vor.
    init(makeContext: @escaping @Sendable () -> LAContext = { LAContext() }) {
        self.makeContext = makeContext
    }

    /// Stellt über das System fest, womit sich der Nutzer ausweisen kann.
    ///
    /// - Returns: eingerichtetes Verfahren oder `unavailable`.
    func capability() -> LockCapability {
        let context = makeContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            return .unavailable
        }
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else {
            return .passcode
        }
        return Self.capability(for: context.biometryType)
    }

    /// Übersetzt die Biometrie des Geräts.
    ///
    /// - Parameter type: Biometrie laut System.
    /// - Returns: passendes Verfahren; ohne Biometrie der Gerätecode.
    static func capability(for type: LABiometryType) -> LockCapability {
        switch type {
        case .faceID: return .faceID
        case .touchID: return .touchID
        case .opticID: return .opticID
        default: return .passcode
        }
    }

    /// Fragt Biometrie ab, ersatzweise den Gerätecode.
    ///
    /// - Parameter reason: Begründung, die das System anzeigt.
    /// - Returns: `true`, wenn sich der Nutzer ausgewiesen hat.
    func authenticate(reason: String) async -> Bool {
        let context = makeContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            return false
        }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}

#if DEBUG
/// Ausweisen mit vorgegebenen Ergebnissen, für Tests. Im Release-Bau gibt es diesen Typ nicht.
nonisolated final class ScriptedAuthenticator: DeviceAuthenticating, @unchecked Sendable {
    /// Startargument für Oberflächentests; der folgende Wert ist eine Folge wie `ok,fail,ok`.
    static let argument = "-UITestAuthentication"

    /// Verfahren, das der Test vorgibt.
    private let fixedCapability: LockCapability
    /// Schützt die Folge der Ergebnisse.
    private let lock = NSLock()
    /// Ausstehende Ergebnisse; das letzte gilt für alle weiteren Abfragen.
    private var results: [Bool]
    /// Begründungen der bisherigen Abfragen.
    private var askedReasons: [String] = []

    /// Legt die Vorgaben fest.
    ///
    /// - Parameters:
    ///   - capability: Verfahren, das gemeldet wird.
    ///   - results: Ergebnisse der Abfragen in ihrer Reihenfolge; das letzte wiederholt sich.
    init(capability: LockCapability = .faceID, results: [Bool] = [true]) {
        fixedCapability = capability
        self.results = results
    }

    /// Liest die Vorgaben aus den Startargumenten.
    ///
    /// - Parameter arguments: Startargumente, soweit sie wirken dürfen.
    /// - Returns: Ausweis mit der Folge hinter `-UITestAuthentication` oder `nil`, wenn das Argument fehlt.
    static func fromArguments(_ arguments: TestArguments) -> ScriptedAuthenticator? {
        guard let value = arguments.value(of: argument) else {
            return nil
        }
        if value == "unavailable" {
            return ScriptedAuthenticator(capability: .unavailable, results: [false])
        }
        return ScriptedAuthenticator(results: value.split(separator: ",").map { $0 == "ok" })
    }

    /// Begründungen der bisherigen Abfragen.
    var reasons: [String] {
        lock.lock()
        defer { lock.unlock() }
        return askedReasons
    }

    /// Meldet das vorgegebene Verfahren.
    ///
    /// - Returns: Verfahren aus den Vorgaben.
    func capability() -> LockCapability {
        fixedCapability
    }

    /// Liefert das nächste vorgegebene Ergebnis.
    ///
    /// - Parameter reason: Begründung; wird gemerkt.
    /// - Returns: nächstes Ergebnis der Folge; ohne Vorgaben `false`.
    func authenticate(reason: String) async -> Bool {
        lock.withLock {
            askedReasons.append(reason)
            guard let next = results.first else {
                return false
            }
            if results.count > 1 {
                results.removeFirst()
            }
            return next
        }
    }
}
#endif
