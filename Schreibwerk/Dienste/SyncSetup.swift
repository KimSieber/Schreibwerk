//
//  SyncSetup.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//  Geändert: 18.12.2026 (v0.3.7: Die Stufe des Auffrischens ist nicht mehr wählbar – im Betrieb gilt fest die höchste)
//
//  Zweck: Einstellungen des Abgleichs je Gerät und der daraus gebaute
//  Dateizugriff der Ablage.
//  - Gerätekennung: je Installation einmal erzeugt; Name des
//    Protokollordners in der Ablage.
//  - Abgleichprotokoll: Schalter (aus im Auslieferungszustand); die
//    Abgleichprüfung schaltet es zusätzlich für 24 Stunden ein.
//  - Stufe des Auffrischens: fest die höchste (alle Wege zusammen). Mit
//    ihr lief der Testabend vom 18.12.2026; welche niedrigere genügt
//    hätte, ließ sich an den Protokollen nicht ablesen. Die einzelnen
//    Stufen gibt es nur noch in der Abgleichprüfung.
//  Die Werte liegen in den Einstellungen des Geräts, nicht in der Ablage.
//
//  Abhängigkeiten: Foundation, UIKit, SchreibwerkKern, StorageLocation, AppInfo.
//

import Foundation
import SchreibwerkKern
import UIKit

/// Einstellungen des Abgleichs je Gerät.
nonisolated enum SyncSetup {
    /// Schlüssel der Gerätekennung.
    static let deviceKey = "sync.deviceID"
    /// Schlüssel des Schalters „Abgleichprotokoll“.
    static let logKey = "sync.logEnabled"
    /// Schlüssel des Zeitpunkts, bis zu dem die Abgleichprüfung das Protokoll eingeschaltet hält.
    static let logUntilKey = "sync.logUntil"
    /// Schlüssel, unter dem der Testbuild 0.3.2 die gewählte Stufe des Auffrischens ablegte; der Wert wird nicht mehr gelesen.
    static let retiredLevelKey = "sync.refreshLevel"
    /// Dauer, für die die Abgleichprüfung das Protokoll einschaltet.
    static let probeLogDuration: TimeInterval = 24 * 3600

    /// Gerätetyp für Kennung und Kopf des Protokolls.
    ///
    /// - Returns: „iPad“, „iPhone“ oder „Mac“.
    @MainActor
    static func model() -> String {
        if ProcessInfo.processInfo.isiOSAppOnMac {
            return "Mac"
        }
        return UIDevice.current.userInterfaceIdiom == .phone ? "iPhone" : "iPad"
    }

    /// Kennung dieser Installation; wird beim ersten Aufruf erzeugt.
    ///
    /// - Parameters:
    ///   - defaults: Einstellungen des Geräts.
    ///   - model: Gerätetyp.
    /// - Returns: Kennung der Form „<Gerätetyp>-<acht Zeichen>“.
    static func deviceID(defaults: UserDefaults, model: String) -> String {
        if let known = defaults.string(forKey: deviceKey), !known.isEmpty {
            return known
        }
        let created = model + "-" + UUID().uuidString.prefix(8)
        defaults.set(created, forKey: deviceKey)
        return created
    }

    /// Angaben zum Gerät für das Protokoll.
    ///
    /// - Parameter defaults: Einstellungen des Geräts.
    /// - Returns: Kennung, Gerätetyp, System, Version und Build.
    @MainActor
    static func device(defaults: UserDefaults) -> SyncDevice {
        let model = model()
        return SyncDevice(
            id: deviceID(defaults: defaults, model: model), model: model, system: UIDevice.current.systemVersion,
            version: AppInfo.version, build: AppInfo.build
        )
    }

    /// `true`, wenn das Abgleichprotokoll gerade geschrieben wird.
    ///
    /// - Parameters:
    ///   - defaults: Einstellungen des Geräts.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: `true`, wenn der Schalter an ist oder die Frist der Abgleichprüfung läuft.
    static func isLogEnabled(defaults: UserDefaults, now: Date) -> Bool {
        if defaults.bool(forKey: logKey) {
            return true
        }
        return (defaults.object(forKey: logUntilKey) as? Date).map { now < $0 } ?? false
    }

    /// Baut den Dateizugriff einer Ablage samt Abgleichprotokoll.
    ///
    /// - Parameters:
    ///   - location: Ort der Ablage.
    ///   - defaults: Einstellungen des Geräts.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Dateizugriff mit Protokoll und Einstellungen des Lesewegs.
    @MainActor
    static func files(for location: StorageLocation, defaults: UserDefaults, now: Date) -> FileAccess {
        let log = SyncLog(root: location.root, device: device(defaults: defaults), isEnabled: isLogEnabled(defaults: defaults, now: now))
        var backend = DiskBackend()
        if location.kind == .custom {
            backend = DiskBackend { StorageLocationResolver.reopen() }
        }
        defaults.removeObject(forKey: retiredLevelKey)
        return FileAccess(backend: backend, settings: RefreshSettings(level: .highest), log: log)
    }
}
