//
//  SyncLog.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//
//  Zweck: Abgleichprotokoll. Hält je Vorgang fest, was die App beim
//  Auffrischen, Lesen und Übernehmen gesehen und entschieden hat, damit
//  sich der Abgleich zwischen Geräten ohne Zutun des Nutzers auswerten
//  lässt.
//
//  Ort: in der Ablage unter `Protokoll/<Gerätekennung>/`, eine Datei je
//  Tag (`JJJJ-MM-TT.log`). Jedes Gerät schreibt nur in seinen eigenen
//  Ordner; so entstehen keine Konflikte. Die erste Zeile jeder Datei ist
//  der Kopf (Gerät, System, Version und Build der App), jede weitere Zeile
//  ein Vorgang als JSON-Objekt. Das Protokoll enthält Dateinamen der
//  Ablage, aber keine Inhalte.
//
//  Ältere Versionen kennen den Ordner `Protokoll/` nicht und übergehen ihn.
//
//  Abhängigkeiten: Foundation, FileBackend.
//

import Foundation

/// Angaben zum Gerät für den Kopf einer Protokolldatei.
public struct SyncDevice: Codable, Equatable, Sendable {
    /// Kennung der Installation; zugleich Name des Protokollordners.
    public var id: String
    /// Gerätetyp, z. B. „iPad“.
    public var model: String
    /// Systemversion.
    public var system: String
    /// Version der App.
    public var version: String
    /// Build der App.
    public var build: String

    /// Legt die Angaben an.
    ///
    /// - Parameters:
    ///   - id: Kennung der Installation.
    ///   - model: Gerätetyp.
    ///   - system: Systemversion.
    ///   - version: Version der App.
    ///   - build: Build der App.
    public init(id: String, model: String, system: String, version: String, build: String) {
        self.id = id
        self.model = model
        self.system = system
        self.version = version
        self.build = build
    }
}

/// Ein Vorgang im Abgleichprotokoll. Die Feldnamen sind deutsch, weil das Protokoll gelesen wird.
public struct SyncEvent: Codable, Equatable, Sendable {
    enum CodingKeys: String, CodingKey {
        case time = "zeit"
        case kind = "art"
        case path = "pfad"
        case level = "stufe"
        case before = "vorher"
        case after = "nachher"
        case milliseconds = "dauer_ms"
        case result = "ergebnis"
        case detail = "angabe"
        case values = "werte"
    }

    /// Zeitpunkt (ISO 8601 mit Tausendstelsekunden); setzt das Protokoll beim Aufnehmen.
    public var time: String?
    /// Art des Vorgangs, z. B. „auffrischen“, „lesen“, „entscheidung“, „probe-schreiben“, „proben-suchen“, „miniatur“.
    public var kind: String
    /// Ordner oder Datei relativ zur Ablage.
    public var path: String?
    /// Stufe des Auffrischens.
    public var level: Int?
    /// Einträge vor dem Vorgang (Name, Zustand, Änderungszeit, Größe).
    public var before: [String]?
    /// Einträge nach dem Vorgang.
    public var after: [String]?
    /// Dauer in Tausendstelsekunden.
    public var milliseconds: Int?
    /// Ergebnis in einem Wort oder kurzen Satz.
    public var result: String?
    /// Weitere Angabe, z. B. ein Fehler im Wortlaut.
    public var detail: String?
    /// Messwerte nach Bezeichnung (tägliche Werte des Systems).
    public var values: [String: String]?

    /// Legt einen Vorgang an.
    ///
    /// - Parameters:
    ///   - kind: Art des Vorgangs.
    ///   - path: Ordner oder Datei relativ zur Ablage.
    ///   - level: Stufe des Auffrischens.
    ///   - before: Einträge vorher.
    ///   - after: Einträge nachher.
    ///   - milliseconds: Dauer in Tausendstelsekunden.
    ///   - result: Ergebnis.
    ///   - detail: weitere Angabe.
    ///   - values: Messwerte nach Bezeichnung.
    public init(
        kind: String, path: String? = nil, level: Int? = nil, before: [String]? = nil, after: [String]? = nil,
        milliseconds: Int? = nil, result: String? = nil, detail: String? = nil, values: [String: String]? = nil
    ) {
        self.values = values
        self.kind = kind
        self.path = path
        self.level = level
        self.before = before
        self.after = after
        self.milliseconds = milliseconds
        self.result = result
        self.detail = detail
    }

    /// Beschreibt Einträge eines Ordners für das Protokoll.
    ///
    /// - Parameter entries: Einträge oder `nil`, wenn der Ordner fehlt.
    /// - Returns: je Eintrag „Name | Zustand | Änderungszeit | Größe“; `nil` für einen fehlenden Ordner.
    public static func describe(_ entries: [FileEntry]?) -> [String]? {
        entries?.map { entry in
            let state = entry.isDirectory ? "Ordner" : entry.isPlaceholder ? "Platzhalter" : "Datei"
            guard let stamp = entry.stamp else {
                return "\(entry.name) | \(state)"
            }
            return "\(entry.name) | \(state) | \(SyncLog.timeText(stamp.modified)) | \(stamp.size)"
        }
    }
}

/// Abgleichprotokoll eines Geräts.
public final class SyncLog: @unchecked Sendable {
    /// Name des Protokollordners in der Ablage.
    public static let directoryName = "Protokoll"
    /// Tage, die ein Protokoll aufbewahrt wird.
    public static let keptDays = 14
    /// Sekunden, nach denen aufgenommene Vorgänge spätestens geschrieben werden.
    public static let flushInterval: TimeInterval = 10

    /// Wurzelordner der Ablage.
    public let root: URL
    /// Angaben zum Gerät.
    public let device: SyncDevice
    /// Liefert den aktuellen Zeitpunkt.
    private let now: @Sendable () -> Date
    /// Sperre für den Zustand.
    private let lock = NSLock()
    /// `true`, solange das Protokoll eingeschaltet ist.
    private var enabled: Bool
    /// Aufgenommene, noch nicht geschriebene Zeilen je Tag.
    private var pending: [(day: String, line: String)] = []
    /// Zeitpunkt des letzten Schreibens.
    private var lastFlush: Date
    /// Reiht das Schreiben ein; ohne Angabe schreibt, wer den Vorgang aufnimmt.
    private var schedule: (@Sendable (@escaping @Sendable () -> Void) -> Void)?

    /// Legt das Protokoll an.
    ///
    /// - Parameters:
    ///   - root: Wurzelordner der Ablage.
    ///   - device: Angaben zum Gerät.
    ///   - isEnabled: `true`, wenn das Protokoll eingeschaltet ist.
    ///   - now: liefert den aktuellen Zeitpunkt.
    public init(root: URL, device: SyncDevice, isEnabled: Bool, now: @escaping @Sendable () -> Date = { Date() }) {
        self.root = root
        self.device = device
        self.now = now
        enabled = isEnabled
        lastFlush = now()
    }

    /// `true`, solange das Protokoll eingeschaltet ist.
    public var isEnabled: Bool {
        get { lock.withLock { enabled } }
        set { lock.withLock { enabled = newValue } }
    }

    /// Ordner der Protokolle aller Geräte.
    public var directory: URL {
        root.appendingPathComponent(Self.directoryName, isDirectory: true)
    }

    /// Protokollordner dieses Geräts.
    public var deviceDirectory: URL {
        directory.appendingPathComponent(device.id, isDirectory: true)
    }

    /// Zeitpunkt als Text mit Tausendstelsekunden (UTC).
    ///
    /// - Parameter date: Zeitpunkt.
    /// - Returns: Text nach ISO 8601.
    public static func timeText(_ date: Date) -> String {
        date.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
    }

    /// Tag eines Zeitpunkts als Dateiname ohne Endung (UTC).
    ///
    /// - Parameter date: Zeitpunkt.
    /// - Returns: Text der Form `JJJJ-MM-TT`.
    public static func dayText(_ date: Date) -> String {
        String(timeText(date).prefix(10))
    }

    /// Pfad relativ zur Ablage.
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Returns: Pfad ab der Wurzel der Ablage; „.“ für die Wurzel selbst; der Name allein für Fremdes.
    public func relativePath(_ url: URL) -> String {
        let base = root.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        if path == base {
            return "."
        }
        return path.hasPrefix(base + "/") ? String(path.dropFirst(base.count + 1)) : url.lastPathComponent
    }

    /// `true`, wenn die Adresse im Protokollordner dieses Geräts liegt (das Protokoll hält sich nicht selbst fest).
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Returns: `true` für die eigenen Protokolldateien und ihren Ordner.
    public func isOwn(_ url: URL) -> Bool {
        let path = relativePath(url)
        let own = Self.directoryName + "/" + device.id
        return path == own || path.hasPrefix(own + "/")
    }

    /// Legt fest, wer das Schreiben ausführt: in der App der Dienst vor der Ablage, abseits des Hauptthreads (SW-84).
    ///
    /// - Parameter schedule: bekommt das Schreiben und führt es aus, sobald die Ablage zugänglich ist.
    public func writeVia(_ schedule: @escaping @Sendable (@escaping @Sendable () -> Void) -> Void) {
        lock.withLock { self.schedule = schedule }
    }

    /// Nimmt einen Vorgang auf. Ist das Protokoll ausgeschaltet, geschieht nichts.
    ///
    /// Verarbeitung: Der Vorgang bekommt den aktuellen Zeitpunkt und bleibt
    /// zunächst im Speicher. Liegt das letzte Schreiben länger als
    /// `flushInterval` zurück, wird das Schreiben eingereiht (`writeVia`).
    ///
    /// - Parameter event: Vorgang.
    public func record(_ event: SyncEvent) {
        let time = now()
        var stamped = event
        stamped.time = Self.timeText(time)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(stamped) else {
            return
        }
        let (isDue, schedule) = lock.withLock { () -> (Bool, (@Sendable (@escaping @Sendable () -> Void) -> Void)?) in
            guard enabled else {
                return (false, nil)
            }
            pending.append((Self.dayText(time), String(decoding: data, as: UTF8.self)))
            guard time.timeIntervalSince(lastFlush) >= Self.flushInterval else {
                return (false, nil)
            }
            // Bis geschrieben ist, reiht kein weiterer Vorgang das Schreiben noch einmal ein.
            lastFlush = time
            return (true, self.schedule)
        }
        guard isDue else {
            return
        }
        if let schedule {
            schedule { [weak self] in self?.flush() }
        } else {
            flush()
        }
    }

    /// Nimmt auf, woher das Bild einer Miniatur stammt und wie groß es ist.
    ///
    /// - Parameters:
    ///   - source: „Datei“, „neu gezeichnet“, „Platzhalter“ oder „noch nicht geladen“.
    ///   - url: Vorschaubild der Seite.
    ///   - detail: Größe des Bilds und der Datei.
    public func preview(_ source: String, at url: URL, detail: String? = nil) {
        record(SyncEvent(kind: "miniatur", path: relativePath(url), result: source, detail: detail))
    }

    /// Nimmt eine Entscheidung beim Übernehmen auf.
    ///
    /// - Parameters:
    ///   - result: „übernommen“, „zusammengeführt“, „verworfen“ oder „eigener Stand geschrieben“.
    ///   - url: betroffene Datei oder betroffener Ordner.
    ///   - detail: weitere Angabe.
    public func decision(_ result: String, at url: URL, detail: String? = nil) {
        record(SyncEvent(kind: "entscheidung", path: relativePath(url), result: result, detail: detail))
    }

    /// Nimmt auf, dass eine Arbeit im Hintergrund gescheitert ist (seit 0.6.1, SW-78).
    ///
    /// Abgleich, Auflösen von Konfliktkopien und Zurücknehmen halb fertiger Vorgänge melden ihr Scheitern nicht am
    /// Bildschirm – das würde beim Schreiben stören –, sondern hier.
    ///
    /// - Parameters:
    ///   - what: was nicht gelang, etwa „Konfliktkopien nicht aufgelöst“.
    ///   - error: Fehler.
    ///   - url: betroffene Datei oder betroffener Ordner.
    public func failure(_ what: String, _ error: Error, at url: URL) {
        record(SyncEvent(kind: "fehler", path: relativePath(url), result: what, detail: String(describing: error)))
    }

    /// Schreibt die aufgenommenen Vorgänge in die Dateien ihrer Tage.
    ///
    /// Fehler beim Schreiben werden übergangen: Das Protokoll darf die App nicht aufhalten.
    public func flush() {
        let lines: [(day: String, line: String)] = lock.withLock {
            lastFlush = now()
            defer { pending = [] }
            return pending
        }
        guard !lines.isEmpty else {
            return
        }
        for day in Set(lines.map(\.day)).sorted() {
            let text = lines.filter { $0.day == day }.map { $0.line + "\n" }.joined()
            try? append(text, day: day)
        }
    }

    /// Hängt Text an die Datei eines Tages an; eine neue Datei beginnt mit dem Kopf.
    ///
    /// - Parameters:
    ///   - text: Zeilen.
    ///   - day: Tag als Dateiname ohne Endung.
    /// - Throws: Fehler des Dateisystems.
    private func append(_ text: String, day: String) throws {
        let url = deviceDirectory.appendingPathComponent(day + ".log")
        try FileManager.default.createDirectory(at: deviceDirectory, withIntermediateDirectories: true)
        let head = (try? StorageCoding.encodeLine(device)).map { $0 + "\n" } ?? ""
        try DiskBackend.coordinatedWrite(url, options: []) { granted in
            if !FileManager.default.fileExists(atPath: granted.path) {
                try Data((head + text).utf8).write(to: granted)
                return
            }
            let handle = try FileHandle(forWritingTo: granted)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(text.utf8))
        }
    }

    /// Räumt Protokolle dieses Geräts ab, die älter als `keptDays` Tage sind.
    ///
    /// - Returns: Namen der gelöschten Dateien.
    @discardableResult
    public func cleanUp() -> [String] {
        let limit = Self.dayText(now().addingTimeInterval(-Double(Self.keptDays) * 86400))
        let names = (try? FileManager.default.contentsOfDirectory(atPath: deviceDirectory.path)) ?? []
        let old = names.filter { $0.hasSuffix(".log") && String($0.dropLast(4)) < limit }.sorted()
        for name in old {
            try? DiskBackend.coordinatedWrite(deviceDirectory.appendingPathComponent(name), options: .forDeleting) { granted in
                try FileManager.default.removeItem(at: granted)
            }
        }
        return old
    }

    /// Liest die Vorgänge einer Protokolldatei.
    ///
    /// - Parameter url: Protokolldatei.
    /// - Returns: Kopf und Vorgänge; Zeilen, die sich nicht lesen lassen, werden übergangen.
    public static func read(_ url: URL) -> (device: SyncDevice?, events: [SyncEvent]) {
        guard let data = try? Data(contentsOf: url) else {
            return (nil, [])
        }
        let decoder = JSONDecoder()
        let lines = String(decoding: data, as: UTF8.self).split(separator: "\n").map { Data($0.utf8) }
        let device = lines.first.flatMap { try? decoder.decode(SyncDevice.self, from: $0) }
        return (device, lines.dropFirst(device == nil ? 0 : 1).compactMap { try? decoder.decode(SyncEvent.self, from: $0) })
    }
}

extension StorageCoding {
    /// Wandelt einen Wert in eine einzelne JSON-Zeile.
    ///
    /// - Parameter value: Wert.
    /// - Returns: JSON ohne Zeilenumbruch.
    /// - Throws: Fehler der Kodierung.
    static func encodeLine<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }
}
