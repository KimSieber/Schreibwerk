//
//  SyncProbe.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//
//  Zweck: Abgleichprüfung. Misst auf dem Gerät, ab welcher Stufe des
//  Auffrischens die Änderungen eines anderen Geräts zu sehen sind.
//  - „Probe schreiben“ legt unter `Protokoll/Proben/` ab:
//        <Gerät>-<Zähler>/probe.txt        neuer Ordner mit einer Datei
//        <Gerät>-<Zähler>/tief/probe.txt   weiterer Unterordner (noch nie
//                                          gelesene Ebene)
//        <Gerät>.zaehler.txt               Zählerdatei des Geräts (geänderte,
//                                          schon geladene Datei)
//  - „Proben suchen“ geht die Stufen von „wie bisher ohne Koordination“
//    bis zur höchsten durch und hält nach jeder fest, was von den Proben
//    der anderen Geräte zu sehen und zu lesen ist.
//  Alles, was geschrieben und gesehen wurde, steht im Abgleichprotokoll.
//
//  Abhängigkeiten: Foundation, FileAccess, FileBackend, SyncLog.
//

import Foundation

/// Was von den Proben eines anderen Geräts zu sehen war.
public struct ProbeFinding: Equatable, Identifiable, Sendable {
    /// Kennung des anderen Geräts.
    public let device: String
    /// Höchster Zählerstand, der in irgendeiner Stufe zu sehen war.
    public var counter: Int
    /// Erste Stufe, nach der der neue Ordner der jüngsten Probe zu sehen war; `nil` = nicht gesehen.
    public var folder: RefreshLevel?
    /// Erste Stufe, nach der die Datei im neuen Ordner lesbar war.
    public var file: RefreshLevel?
    /// Erste Stufe, nach der die Datei im tiefen Unterordner lesbar war.
    public var deep: RefreshLevel?
    /// Erste Stufe, nach der die Zählerdatei den jüngsten Stand zeigte.
    public var changed: RefreshLevel?

    public var id: String {
        device
    }

    /// Legt ein Ergebnis an.
    ///
    /// - Parameters:
    ///   - device: Kennung des anderen Geräts.
    ///   - counter: höchster gesehener Zählerstand.
    ///   - folder: erste Stufe für den neuen Ordner.
    ///   - file: erste Stufe für die Datei darin.
    ///   - deep: erste Stufe für die Datei im tiefen Unterordner.
    ///   - changed: erste Stufe für die geänderte Zählerdatei.
    public init(
        device: String, counter: Int = 0, folder: RefreshLevel? = nil, file: RefreshLevel? = nil, deep: RefreshLevel? = nil,
        changed: RefreshLevel? = nil
    ) {
        self.device = device
        self.counter = counter
        self.folder = folder
        self.file = file
        self.deep = deep
        self.changed = changed
    }
}

/// Abgleichprüfung eines Geräts.
public struct SyncProbe: Sendable {
    /// Name des Probenordners unter `Protokoll/`.
    public static let directoryName = "Proben"
    /// Name der Probedatei.
    public static let fileName = "probe.txt"
    /// Name des tiefen Unterordners.
    public static let deepName = "tief"
    /// Endung der Zählerdatei.
    public static let counterSuffix = ".zaehler.txt"

    /// Dateizugriff der Ablage.
    public let files: FileAccess
    /// Abgleichprotokoll dieses Geräts.
    public let log: SyncLog

    /// Legt die Prüfung an.
    ///
    /// - Parameters:
    ///   - files: Dateizugriff der Ablage.
    ///   - log: Abgleichprotokoll dieses Geräts.
    public init(files: FileAccess, log: SyncLog) {
        self.files = files
        self.log = log
    }

    /// Ordner der Proben aller Geräte.
    public var directory: URL {
        log.directory.appendingPathComponent(Self.directoryName, isDirectory: true)
    }

    /// Zählerdatei eines Geräts.
    ///
    /// - Parameter device: Kennung des Geräts.
    /// - Returns: Pfad der Datei.
    func counterFile(_ device: String) -> URL {
        directory.appendingPathComponent(device + Self.counterSuffix)
    }

    /// Ordner einer Probe.
    ///
    /// - Parameters:
    ///   - device: Kennung des Geräts.
    ///   - counter: Zählerstand.
    /// - Returns: Pfad des Ordners.
    func probeDirectory(_ device: String, _ counter: Int) -> URL {
        directory.appendingPathComponent("\(device)-\(counter)", isDirectory: true)
    }

    /// Zählerstand aus dem Inhalt einer Zählerdatei.
    ///
    /// - Parameter data: Inhalt der Datei („<Zähler> <Zeitpunkt>“).
    /// - Returns: Zählerstand; 0, wenn er sich nicht lesen lässt.
    static func counter(in data: Data?) -> Int {
        data.flatMap { String(decoding: $0, as: UTF8.self).split(separator: " ").first }.flatMap { Int($0) } ?? 0
    }

    /// Schreibt eine neue Probe und erhöht die Zählerdatei dieses Geräts.
    ///
    /// - Parameter now: aktueller Zeitpunkt.
    /// - Returns: neuer Zählerstand.
    /// - Throws: Fehler des Dateisystems.
    @discardableResult
    public func write(now: Date) throws -> Int {
        let device = log.device.id
        let plain = files.with(settings: RefreshSettings(level: .plain))
        let counter = Self.counter(in: try? plain.readIfPresent(counterFile(device))) + 1
        let text = Data("\(counter) \(SyncLog.timeText(now))".utf8)
        let folder = probeDirectory(device, counter)
        let deep = folder.appendingPathComponent(Self.deepName, isDirectory: true)
        try files.write(text, to: folder.appendingPathComponent(Self.fileName))
        try files.write(text, to: deep.appendingPathComponent(Self.fileName))
        try files.write(text, to: counterFile(device))
        log.record(SyncEvent(
            kind: "probe-schreiben", path: log.relativePath(folder),
            after: [Self.fileName, Self.deepName + "/" + Self.fileName, device + Self.counterSuffix], result: "geschrieben",
            detail: "Zähler \(counter)"
        ))
        log.flush()
        return counter
    }

    /// Sucht die Proben der anderen Geräte, Stufe für Stufe.
    ///
    /// Verarbeitung: Je Stufe wird der Probenordner aufgelistet; für jedes
    /// andere Gerät werden die Zählerdatei und die jüngste sichtbare Probe
    /// gelesen. Maßgeblich ist am Ende der höchste Zählerstand, den
    /// irgendeine Stufe gezeigt hat: Für ihn nennt das Ergebnis je Fall die
    /// erste Stufe, nach der er zu sehen und zu lesen war.
    ///
    /// - Parameter levels: Stufen in der Reihenfolge der Prüfung.
    /// - Returns: Ergebnis je anderem Gerät, nach Kennung sortiert.
    public func search(levels: [RefreshLevel] = RefreshLevel.allCases) -> [ProbeFinding] {
        /// Was eine Stufe von einem Gerät gezeigt hat.
        struct Seen {
            var counterValue = 0
            var folders: Set<Int> = []
            var files: Set<Int> = []
            var deep: Set<Int> = []
        }
        let own = log.device.id
        var seen: [RefreshLevel: [String: Seen]] = [:]
        for level in levels {
            let access = files.with(settings: RefreshSettings(
                level: level, directoryDeadline: files.settings.directoryDeadline, fileDeadline: files.settings.fileDeadline, maxAge: 0
            ))
            var found: [String: Seen] = [:]
            var summary: [String] = []
            let names = (try? access.entryNames(in: directory)) ?? []
            for name in names {
                if name.hasSuffix(Self.counterSuffix) {
                    let device = String(name.dropLast(Self.counterSuffix.count))
                    guard device != own else {
                        continue
                    }
                    let value = Self.counter(in: try? access.readIfPresent(directory.appendingPathComponent(name)))
                    found[device, default: Seen()].counterValue = value
                    summary.append("\(name) = \(value)")
                } else if let split = name.lastIndex(of: "-"), let counter = Int(name[name.index(after: split)...]) {
                    let device = String(name[..<split])
                    guard device != own else {
                        continue
                    }
                    let folder = directory.appendingPathComponent(name, isDirectory: true)
                    found[device, default: Seen()].folders.insert(counter)
                    var parts = ["Ordner"]
                    if Self.counter(in: try? access.readIfPresent(folder.appendingPathComponent(Self.fileName))) == counter {
                        found[device, default: Seen()].files.insert(counter)
                        parts.append("Datei")
                    }
                    let deepFile = folder.appendingPathComponent(Self.deepName).appendingPathComponent(Self.fileName)
                    if Self.counter(in: try? access.readIfPresent(deepFile)) == counter {
                        found[device, default: Seen()].deep.insert(counter)
                        parts.append("tief")
                    }
                    summary.append("\(name): " + parts.joined(separator: ", "))
                }
            }
            seen[level] = found
            log.record(SyncEvent(
                kind: "proben-suchen", path: log.relativePath(directory), level: level.rawValue, after: summary.sorted(),
                result: summary.isEmpty ? "nichts gesehen" : "gesehen"
            ))
        }
        let devices = Set(seen.values.flatMap(\.keys)).sorted()
        let findings = devices.map { device -> ProbeFinding in
            let all = levels.compactMap { seen[$0]?[device] }
            let latest = all.map { max($0.counterValue, $0.folders.max() ?? 0) }.max() ?? 0
            /// Erste Stufe, deren Sicht die Bedingung erfüllt.
            func first(_ test: (Seen) -> Bool) -> RefreshLevel? {
                levels.first { level in seen[level]?[device].map(test) ?? false }
            }
            return ProbeFinding(
                device: device, counter: latest, folder: first { $0.folders.contains(latest) }, file: first { $0.files.contains(latest) },
                deep: first { $0.deep.contains(latest) }, changed: first { $0.counterValue == latest }
            )
        }
        for finding in findings {
            /// Stufe als Text für das Protokoll.
            func text(_ level: RefreshLevel?) -> String {
                level.map { "Stufe \($0.rawValue)" } ?? "nicht gesehen"
            }
            log.record(SyncEvent(
                kind: "proben-ergebnis", path: finding.device, result: "Zähler \(finding.counter)",
                detail: "neuer Ordner: \(text(finding.folder)); Datei darin: \(text(finding.file)); "
                    + "tiefer Unterordner: \(text(finding.deep)); geänderte Datei: \(text(finding.changed))"
            ))
        }
        log.flush()
        return findings
    }
}
