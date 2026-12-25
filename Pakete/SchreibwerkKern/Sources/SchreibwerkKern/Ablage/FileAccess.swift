//
//  FileAccess.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.2: Änderungszeitpunkt einer Datei setzen);
//  17.12.2026 (v0.3.2: neuer Leseweg – Ordner werden vor dem Auflisten
//  aufgefrischt, die Prüfung „vorhanden“ vor dem Lesen entfällt, drei
//  Zustände statt zwei, Abgleichprotokoll)
//  Geändert: 25.12.2026 (v0.6.1: kein Zugriff außerhalb des Ablageordners, SW-75)
//
//  Zweck: Dateizugriffe der Ablage und die Regeln des Lesewegs.
//  - Ein Ordner wird aufgefrischt, bevor er aufgelistet wird (Stufe laut
//    `RefreshSettings`); davor die Ordner darüber bis zur Wurzel der
//    Ablage. Ein aufgefrischter Ordner gilt für kurze Zeit als aktuell.
//  - „Fehlt“ heißt: Der aufgefrischte Ordner nennt den Eintrag nicht.
//    Lässt sich ein Ordner nicht auffrischen oder eine Datei nicht laden,
//    ist das „noch nicht geladen“ (`StorageError.notLoaded`) – kein Fehler
//    der Datei und kein leeres Ergebnis.
//  - Gelesen wird koordiniert, ohne vorherige Prüfung am Gerät; ein
//    Platzhalter des Anbieters wird dabei geladen.
//  - Geschrieben wird immer vollständig über eine Zwischendatei.
//  - Was beim Auffrischen und Lesen zu sehen war, geht an das
//    Abgleichprotokoll, sofern eines angeschlossen und eingeschaltet ist.
//
//  Abgrenzung: Ansprechen des Dateisystems → FileBackend (DiskBackend,
//  ProviderDouble); Protokolldatei → SyncLog.
//
//  Abhängigkeiten: Foundation, FileBackend, SyncLog.
//

import Foundation

/// Stand einer Datei: Änderungszeitpunkt und Größe. Ändert sich eines von
/// beiden, gilt die Datei als geändert.
public struct FileStamp: Equatable, Hashable, Sendable {
    /// Zeitpunkt der letzten Änderung.
    public let modified: Date
    /// Größe in Byte.
    public let size: Int

    /// Legt einen Stand an.
    ///
    /// - Parameters:
    ///   - modified: Zeitpunkt der letzten Änderung.
    ///   - size: Größe in Byte.
    public init(modified: Date, size: Int) {
        self.modified = modified
        self.size = size
    }
}

/// Dateizugriffe der Ablage mit den Regeln des Lesewegs.
public struct FileAccess: Sendable {
    /// Gedächtnis des Lesewegs: wann welcher Ordner aufgefrischt wurde und was zuletzt im Protokoll stand.
    final class Memory: @unchecked Sendable {
        /// Sperre für den Zustand.
        private let lock = NSLock()
        /// Zeitpunkt des letzten Auffrischens je Ordner.
        private var refreshed: [String: Date] = [:]
        /// Zuletzt protokollierte Einträge je Ordner.
        private var logged: [String: [FileEntry]?] = [:]
        /// Zeitpunkt des letzten Protokolleintrags je Ordner.
        private var loggedAt: [String: Date] = [:]
        /// Zuletzt protokollierter Stand je gelesener Datei.
        private var read: [String: FileStamp?] = [:]
        /// Letztes eigenes Schreiben einer Datei.
        private struct Written {
            /// Stand der Datei danach; `nil` heißt „selbst gelöscht“.
            let stamp: FileStamp?
            /// Wer geschrieben hat (`FileAccess.writer`).
            let writer: UUID?
        }

        /// Letztes eigenes Schreiben je Datei.
        private var written: [String: Written] = [:]
        /// Ordner, die mit ihrem ganzen Inhalt selbst gelöscht wurden, und wer es war.
        private var removedFolders: [String: UUID?] = [:]

        /// Vermerkt eigenes Schreiben.
        ///
        /// - Parameters:
        ///   - stamp: Stand der Datei danach.
        ///   - path: Pfad der Datei.
        func noteWritten(_ stamp: FileStamp?, at path: String) {
            lock.withLock { written[path] = Written(stamp: stamp, writer: FileAccess.writer) }
        }

        /// Vermerkt eigenes Löschen einer Datei oder eines Ordners.
        ///
        /// Löscht ein anderer Teil der App, was ein geöffnetes Dokument geschrieben hat, bleibt dessen Vermerk stehen:
        /// Es findet seine Datei dann nicht mehr vor und liest nach.
        ///
        /// - Parameters:
        ///   - path: Pfad.
        ///   - isDirectory: `true` für einen Ordner; er zählt mit seinem ganzen Inhalt.
        func noteRemoved(_ path: String, isDirectory: Bool) {
            lock.withLock {
                let writer = FileAccess.writer
                if written[path].map({ $0.writer == nil || $0.writer == writer }) ?? true {
                    written[path] = Written(stamp: nil, writer: writer)
                }
                if isDirectory {
                    removedFolders[path] = .some(writer)
                    written = written.filter { !$0.key.hasPrefix(path + "/") || ($0.value.writer != nil && $0.value.writer != writer) }
                }
            }
        }

        /// Dateien unter einem Ordner, die jemand geschrieben und seither niemand in der App gelöscht hat.
        ///
        /// - Parameters:
        ///   - base: Pfad des Ordners mit „/“ am Ende.
        ///   - writer: wer geschrieben hat.
        /// - Returns: Pfade relativ zum Ordner.
        func filesWritten(under base: String, by writer: UUID) -> [String] {
            lock.withLock {
                written.compactMap { $0.key.hasPrefix(base) && $0.value.writer == writer && $0.value.stamp != nil ? String($0.key.dropFirst(base.count)) : nil }
            }
        }

        /// Prüft, ob der Stand einer Datei vom eigenen Schreiben oder Löschen stammt.
        ///
        /// - Parameters:
        ///   - stamp: jetziger Stand; `nil`, wenn die Datei fehlt.
        ///   - path: Pfad der Datei.
        ///   - writer: nur was dieser geschrieben hat; `nil` = gleich, wer in der App.
        /// - Returns: `true`, wenn er genau dem Stand nach dem letzten eigenen Zugriff entspricht.
        func isOwn(_ stamp: FileStamp?, at path: String, by writer: UUID?) -> Bool {
            lock.withLock {
                if let known = written[path] {
                    return known.stamp == stamp && (writer == nil || known.writer == writer)
                }
                return stamp == nil && removedFolders.contains { path.hasPrefix($0.key + "/") && (writer == nil || $0.value == writer) }
            }
        }

        /// `true`, wenn der Ordner vor höchstens `maxAge` Sekunden aufgefrischt wurde.
        ///
        /// - Parameters:
        ///   - path: Pfad des Ordners.
        ///   - maxAge: Höchstalter in Sekunden.
        ///   - now: aktueller Zeitpunkt.
        /// - Returns: `true`, wenn der Ordner als aktuell gilt.
        func isFresh(_ path: String, maxAge: TimeInterval, now: Date) -> Bool {
            lock.withLock {
                guard maxAge > 0, let last = refreshed[path] else {
                    return false
                }
                return now.timeIntervalSince(last) <= maxAge
            }
        }

        /// Vermerkt, dass der Ordner aufgefrischt wurde.
        ///
        /// - Parameters:
        ///   - path: Pfad des Ordners.
        ///   - now: aktueller Zeitpunkt.
        func markFresh(_ path: String, now: Date) {
            lock.withLock { refreshed[path] = now }
        }

        /// Vergisst, wann Ordner aufgefrischt wurden (alle oder einen).
        ///
        /// - Parameter path: Pfad eines Ordners; `nil` = alle.
        func invalidate(_ path: String? = nil) {
            lock.withLock {
                if let path {
                    refreshed[path] = nil
                } else {
                    refreshed = [:]
                }
            }
        }

        /// Vermerkt die Einträge eines Ordners und sagt, ob das Auffrischen ins Protokoll gehört.
        ///
        /// Unverändertes wird nicht bei jedem Durchgang wiederholt, aber je Ordner einmal je `interval`
        /// festgehalten – so zeigt das Protokoll auch, dass aufgefrischt wurde und nichts Neues kam.
        ///
        /// - Parameters:
        ///   - entries: Einträge nach dem Auffrischen.
        ///   - path: Pfad des Ordners.
        ///   - now: aktueller Zeitpunkt.
        ///   - interval: Abstand in Sekunden, nach dem auch Unverändertes wieder festgehalten wird.
        /// - Returns: `true` beim ersten Mal, bei einer Änderung und nach Ablauf des Abstands.
        func noteListing(_ entries: [FileEntry]?, at path: String, now: Date, interval: TimeInterval) -> Bool {
            lock.withLock {
                if let known = logged[path], known == entries, let last = loggedAt[path], now.timeIntervalSince(last) < interval {
                    return false
                }
                logged[path] = .some(entries)
                loggedAt[path] = now
                return true
            }
        }

        /// Vermerkt den Stand einer gelesenen Datei und sagt, ob er sich seit dem letzten Protokolleintrag geändert hat.
        ///
        /// - Parameters:
        ///   - stamp: Stand der Datei.
        ///   - path: Pfad der Datei.
        /// - Returns: `true` beim ersten Mal und bei einer Änderung.
        func noteRead(_ stamp: FileStamp?, at path: String) -> Bool {
            lock.withLock {
                if let known = read[path], known == stamp {
                    return false
                }
                read[path] = .some(stamp)
                return true
            }
        }
    }

    /// Zugriff auf das Dateisystem.
    public let backend: any FileBackend
    /// Einstellungen des Lesewegs.
    public let settings: RefreshSettings
    /// Abgleichprotokoll oder `nil`.
    public let log: SyncLog?
    /// Wurzel der Ablage; bis dorthin werden die Ordner über einem Ordner aufgefrischt, und außerhalb davon wird
    /// kein Zugriff ausgeführt (SW-75). `nil` = nur der Ordner selbst, keine Grenze.
    public let root: URL?
    /// Schreibweisen der Wurzel als bereinigte Pfade: wie angegeben, mit aufgelösten Verweisen und je mit und ohne
    /// „/private“. Leer ohne Wurzel.
    private let rootSpellings: [String]
    /// Gedächtnis des Lesewegs.
    let memory: Memory
    /// Liefert den aktuellen Zeitpunkt.
    private let now: @Sendable () -> Date

    /// Abstand in Sekunden, nach dem das Protokoll ein Auffrischen ohne Änderung für denselben Ordner wieder festhält.
    public static let unchangedLogInterval: TimeInterval = 60

    /// Legt den Dateizugriff an.
    ///
    /// - Parameters:
    ///   - backend: Zugriff auf das Dateisystem.
    ///   - settings: Einstellungen des Lesewegs.
    ///   - log: Abgleichprotokoll oder `nil`.
    ///   - root: Wurzel der Ablage oder `nil`.
    ///   - now: liefert den aktuellen Zeitpunkt.
    public init(
        backend: any FileBackend = DiskBackend(), settings: RefreshSettings = RefreshSettings(), log: SyncLog? = nil,
        root: URL? = nil, now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.backend = backend
        self.settings = settings
        self.log = log
        self.root = root?.standardizedFileURL
        self.now = now
        memory = Memory()
        rootSpellings = root.map(Self.spellings(of:)) ?? []
    }

    // MARK: - Grenze der Ablage

    /// Bereinigt einen Pfad rein rechnerisch: ohne `.`, mit aufgelöstem `..`, ohne doppelte Schrägstriche.
    ///
    /// Kostet keinen Dateizugriff. Verweise im Dateisystem werden nicht verfolgt.
    ///
    /// - Parameter path: absoluter Pfad.
    /// - Returns: bereinigter absoluter Pfad ohne Schrägstrich am Ende.
    static func cleaned(_ path: String) -> String {
        var parts: [Substring] = []
        for part in path.split(separator: "/", omittingEmptySubsequences: true) where part != "." {
            if part == ".." {
                parts = parts.dropLast()
            } else {
                parts.append(part)
            }
        }
        return "/" + parts.joined(separator: "/")
    }

    /// Schreibweisen, unter denen der Ablageordner erreichbar ist.
    ///
    /// Der Ordner kann über einen symbolischen Verweis erreichbar sein (etwa `/var` und `/private/var`).
    /// Deshalb gelten der angegebene Pfad und der Pfad mit aufgelösten Verweisen, jeweils auch in der zweiten
    /// Schreibweise des Systems (`twin`).
    /// Die Verweise werden einmal aufgelöst, wenn der Dateizugriff angelegt wird – nicht je Zugriff. Gibt es den
    /// Ordner noch nicht, wird der tiefste vorhandene Ordner darüber aufgelöst.
    ///
    /// - Parameter root: Wurzel der Ablage.
    /// - Returns: bereinigte Pfade ohne Wiederholung.
    static func spellings(of root: URL) -> [String] {
        var existing = root.standardizedFileURL
        var missing: [String] = []
        while existing.path != "/", !FileManager.default.fileExists(atPath: existing.path) {
            missing.insert(existing.lastPathComponent, at: 0)
            existing = existing.deletingLastPathComponent()
        }
        let resolved = ([existing.resolvingSymlinksInPath().path] + missing).joined(separator: "/")
        var result: [String] = []
        for path in [cleaned(root.path), cleaned(resolved)] {
            for spelling in [path, twin(of: path)].compactMap({ $0 }) where !result.contains(spelling) {
                result.append(spelling)
            }
        }
        return result
    }

    /// Ordner, die das System unter „/private“ führt und über einen Verweis auch ohne diesen Anfang nennt.
    static let systemLinks: Set<Substring> = ["var", "tmp", "etc"]

    /// Zweite Schreibweise desselben Orts: mit „/private“ davor oder ohne.
    ///
    /// Sie gibt es nur für die Ordner, die das System selbst so führt. Ein beliebiger Pfad hat keine:
    /// „/private/x“ ist sonst ein anderer Ort als „/x“.
    ///
    /// - Parameter path: bereinigter absoluter Pfad.
    /// - Returns: zweite Schreibweise oder `nil`, wenn es keine gibt.
    static func twin(of path: String) -> String? {
        let parts = path.split(separator: "/")
        if parts.count >= 2, parts[0] == "private", systemLinks.contains(parts[1]) {
            return String(path.dropFirst("/private".count))
        }
        if let first = parts.first, systemLinks.contains(first) {
            return "/private" + path
        }
        return nil
    }

    /// Prüft, ob ein Pfad im Ablageordner liegt.
    ///
    /// Verglichen werden bereinigte Pfade; das kostet keinen Dateizugriff. Ohne Wurzel gibt es keine Grenze.
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Returns: `true` für die Wurzel selbst und alles darunter.
    public func isInside(_ url: URL) -> Bool {
        guard !rootSpellings.isEmpty else {
            return true
        }
        let path = Self.cleaned(url.path)
        return rootSpellings.contains { path == $0 || path.hasPrefix($0 + "/") }
    }

    /// Weist einen Pfad außerhalb des Ablageordners ab.
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Throws: `StorageError.invalid`, wenn der Pfad nicht im Ablageordner liegt.
    public func ensureInside(_ url: URL) throws {
        guard isInside(url) else {
            throw StorageError.invalid(StoragePaths.outside)
        }
    }

    /// Derselbe Dateizugriff mit einer Wurzel der Ablage.
    ///
    /// - Parameter root: Wurzel der Ablage.
    /// - Returns: Dateizugriff, der Ordner bis zu dieser Wurzel auffrischt.
    public func rooted(at root: URL) -> FileAccess {
        FileAccess(backend: backend, settings: settings, log: log, root: root, now: now)
    }

    /// Derselbe Dateizugriff mit eigenen Einstellungen (für die Abgleichprüfung).
    ///
    /// - Parameter settings: Einstellungen des Lesewegs.
    /// - Returns: Dateizugriff mit eigenem Gedächtnis.
    public func with(settings: RefreshSettings) -> FileAccess {
        FileAccess(backend: backend, settings: settings, log: log, root: root, now: now)
    }

    /// Vergisst, wann Ordner aufgefrischt wurden; der nächste Zugriff frischt neu auf.
    public func invalidate() {
        memory.invalidate()
    }

    // MARK: - Ordner

    /// Frischt einen Ordner auf und listet ihn auf.
    ///
    /// Verarbeitung: Zuerst die Ordner darüber bis zur Wurzel der Ablage;
    /// nennt einer davon den nächsten nicht, fehlt der Ordner. Dann wird der
    /// Ordner selbst aufgefrischt und aufgelistet. Ein Ordner, der vor
    /// höchstens `maxAge` Sekunden aufgefrischt wurde, gilt als aktuell.
    ///
    /// - Parameters:
    ///   - directory: Ordner.
    ///   - maxAge: Höchstalter in Sekunden; `nil` = laut Einstellungen; 0 = immer auffrischen.
    /// - Returns: Einträge nach Namen sortiert, versteckte ausgenommen; `nil`, wenn der Ordner fehlt.
    /// - Throws: `StorageError.notLoaded`, wenn sich der Ordner oder einer darüber nicht auffrischen lässt.
    public func listing(of directory: URL, maxAge: TimeInterval? = nil) throws -> [FileEntry]? {
        try ensureInside(directory)
        let directory = directory.standardizedFileURL
        guard settings.level > .plain else {
            return backend.entries(in: directory)
        }
        guard try freshen(directory, maxAge: maxAge) else {
            return nil
        }
        return backend.entries(in: directory)
    }

    /// Sorgt dafür, dass ein Ordner und alle Ordner über ihm bis zur Wurzel der Ablage aufgefrischt sind.
    ///
    /// Verarbeitung: Erst die Kette der Ordner darüber (ein neuer Ordner
    /// erscheint erst, wenn der darüber aufgefrischt wurde), dann der Ordner
    /// selbst – es sei denn, er wurde vor höchstens `maxAge` Sekunden
    /// aufgefrischt. Ob ein Ordner der Kette vorhanden ist, sagt nach dem
    /// Auffrischen ein einzelner Blick auf den Eintrag; die Ordner darüber
    /// werden dafür nicht jedes Mal ganz aufgelistet.
    ///
    /// - Parameters:
    ///   - directory: Ordner (vereinheitlichte Adresse).
    ///   - maxAge: Höchstalter in Sekunden; `nil` = laut Einstellungen. Für die Ordner darüber gilt mindestens das Alter der Einstellungen.
    /// - Returns: `false`, wenn der Ordner unterhalb der Wurzel sicher fehlt.
    /// - Throws: `StorageError.notLoaded`, wenn sich ein Ordner der Kette nicht auffrischen lässt.
    private func freshen(_ directory: URL, maxAge: TimeInterval?) throws -> Bool {
        let level = settings.level
        let path = directory.path
        if let root, path != root.path, path.hasPrefix(root.path + "/") {
            let parent = directory.deletingLastPathComponent()
            guard try freshen(parent, maxAge: maxAge.map { max($0, settings.maxAge) }), backend.entry(directory) != nil else {
                return false
            }
        }
        if memory.isFresh(path, maxAge: maxAge ?? settings.maxAge, now: now()) {
            return true
        }
        let isLogged = log.map { $0.isEnabled && !$0.isOwn(directory) } ?? false
        let before = isLogged ? backend.entries(in: directory) : nil
        let start = now()
        let outcome = backend.refresh(directory, level: level, deadline: settings.directoryDeadline)
        if isLogged, let log {
            let after = backend.entries(in: directory)
            let duration = now().timeIntervalSince(start)
            let isChanged = memory.noteListing(after, at: path, now: start, interval: Self.unchangedLogInterval)
            if isChanged || outcome != .done || duration >= 1 {
                var event = SyncEvent(
                    kind: "auffrischen", path: log.relativePath(directory), level: level.rawValue,
                    before: before == after ? nil : SyncEvent.describe(before), after: SyncEvent.describe(after),
                    milliseconds: Int(duration * 1000), result: after == nil ? "fehlt" : before == after ? "unverändert" : "geändert"
                )
                if case .pending(let reason) = outcome {
                    event.result = "noch nicht geladen"
                    event.detail = reason
                }
                log.record(event)
            }
        }
        if case .pending = outcome {
            throw StorageError.notLoaded(directory.lastPathComponent)
        }
        memory.markFresh(path, now: now())
        return true
    }

    /// Hält im Abgleichprotokoll fest, dass eine Arbeit im Hintergrund gescheitert ist; ohne Protokoll geschieht nichts.
    ///
    /// - Parameters:
    ///   - what: was nicht gelang.
    ///   - error: Fehler.
    ///   - url: betroffene Datei oder betroffener Ordner.
    public func logFailure(_ what: String, _ error: Error, at url: URL) {
        log?.failure(what, error, at: url)
    }

    /// Namen der Einträge eines Ordners, alphabetisch; versteckte Einträge ausgenommen.
    ///
    /// - Parameter directory: Ordner.
    /// - Returns: Namen der Einträge; leer, wenn der Ordner fehlt.
    /// - Throws: `StorageError.notLoaded`, wenn sich der Ordner nicht auffrischen lässt.
    public func entryNames(in directory: URL) throws -> [String] {
        try listing(of: directory)?.map(\.name) ?? []
    }

    /// Eintrag einer Datei oder eines Ordners im aufgefrischten Ordner darüber.
    ///
    /// - Parameters:
    ///   - url: Datei oder Ordner.
    ///   - maxAge: Höchstalter des Ordners in Sekunden; `nil` = laut Einstellungen.
    /// - Returns: Eintrag oder `nil`, wenn er fehlt.
    /// - Throws: `StorageError.notLoaded`, wenn sich der Ordner nicht auffrischen lässt.
    public func entry(_ url: URL, maxAge: TimeInterval? = nil) throws -> FileEntry? {
        try ensureInside(url)
        let url = url.standardizedFileURL
        guard !url.lastPathComponent.hasPrefix(".") else {
            return nil
        }
        guard settings.level > .plain else {
            return backend.entry(url)
        }
        // Ohne ausdrückliches Höchstalter: Was am Gerät liegt, gilt als vorhanden. Aufgefrischt wird,
        // wenn es fehlt – „lokal nicht da“ heißt nicht „gibt es nicht“.
        if maxAge == nil, settings.maxAge > 0, let local = backend.entry(url) {
            return local
        }
        // Der Ordner wird aufgefrischt; danach genügt der Blick auf den einen Eintrag.
        return try freshen(url.deletingLastPathComponent(), maxAge: maxAge) ? backend.entry(url) : nil
    }

    /// Frischt einen Ordner samt den Ordnern über ihm auf – für das, was gerade gezeigt oder gleich geschrieben wird.
    ///
    /// - Parameters:
    ///   - directory: Ordner.
    ///   - maxAge: Höchstalter in Sekunden; `nil` = laut Einstellungen.
    /// - Throws: `StorageError.notLoaded`, wenn sich ein Ordner nicht auffrischen lässt.
    public func refresh(_ directory: URL, maxAge: TimeInterval? = nil) throws {
        try ensureInside(directory)
        guard settings.level > .plain else {
            return
        }
        _ = try freshen(directory.standardizedFileURL, maxAge: maxAge)
    }

    /// Prüft im aufgefrischten Ordner, ob eine Datei oder ein Ordner vorhanden ist.
    ///
    /// - Parameters:
    ///   - url: Datei oder Ordner.
    ///   - maxAge: Höchstalter des Ordners in Sekunden; `nil` = laut Einstellungen.
    /// - Returns: `true`, wenn vorhanden; `false`, wenn der Eintrag fehlt.
    /// - Throws: `StorageError.notLoaded`, wenn sich der Ordner nicht auffrischen lässt.
    public func isPresent(_ url: URL, maxAge: TimeInterval? = nil) throws -> Bool {
        try entry(url, maxAge: maxAge) != nil
    }

    /// Zustand einer Datei oder eines Ordners.
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Returns: vorhanden, fehlt oder noch nicht geladen.
    public func state(_ url: URL) -> ItemState {
        guard isInside(url) else {
            return .missing
        }
        do {
            guard let found = try entry(url) else {
                return .missing
            }
            return found.isPlaceholder ? .pending : .present
        } catch {
            return .pending
        }
    }

    /// Stellt sicher, dass ein Ordner samt allen Unterordnern aufgefrischt ist und keine Platzhalter enthält.
    ///
    /// - Parameter directory: Ordner.
    /// - Throws: `StorageError.notLoaded`, wenn ein Ordner sich nicht auffrischen lässt oder eine Datei
    ///   noch nicht auf dem Gerät liegt.
    public func ensureLoaded(_ directory: URL) throws {
        for entry in try listing(of: directory) ?? [] {
            let url = directory.appendingPathComponent(entry.name)
            if entry.isDirectory {
                try ensureLoaded(url)
            } else if entry.isPlaceholder {
                try fetch(url)
            }
        }
    }

    /// Prüft am Gerät, ob eine Datei oder ein Ordner vorhanden ist – ohne Auffrischen.
    ///
    /// Sagt nur, was das Gerät gerade sieht; für die Frage, ob es etwas
    /// gibt, dient `isPresent`.
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Returns: `true`, wenn am Gerät vorhanden.
    public func exists(_ url: URL) -> Bool {
        isInside(url) && backend.entry(url) != nil
    }

    /// Legt einen Ordner samt fehlender Elternordner an.
    ///
    /// - Parameter url: Ordner.
    /// - Throws: Fehler des Dateisystems.
    public func createDirectory(_ url: URL) throws {
        try ensureInside(url)
        try backend.createDirectory(url)
    }

    // MARK: - Dateien

    /// Liest eine Datei.
    ///
    /// Verarbeitung: Der Ordner der Datei wird aufgefrischt; nennt er die
    /// Datei nicht, fehlt sie. Sonst wird koordiniert gelesen.
    ///
    /// - Parameters:
    ///   - url: Datei.
    ///   - maxAge: Höchstalter des Ordners in Sekunden; `nil` = laut Einstellungen.
    /// - Returns: Inhalt der Datei.
    /// - Throws: `StorageError.notFound`, wenn die Datei fehlt; `StorageError.notLoaded`, wenn sie
    ///   oder ihr Ordner noch nicht geladen ist; sonst Fehler des Dateisystems.
    public func read(_ url: URL, maxAge: TimeInterval? = nil) throws -> Data {
        guard let found = try entry(url, maxAge: maxAge) else {
            throw StorageError.notFound(url.lastPathComponent)
        }
        let start = now()
        let result = Result { try backend.read(url, deadline: Self.deadline(settings.fileDeadline, bytes: found.stamp?.size ?? 0)) }
        logRead(url, found: found, start: start, result: result)
        return try result.get()
    }

    /// Langsamste Übertragung in Byte je Sekunde, mit der noch gerechnet wird.
    static let slowestTransfer = 200_000.0

    /// Frist zum Laden einer Datei; sie richtet sich nach deren Größe.
    ///
    /// - Parameters:
    ///   - base: Frist für kleine Dateien in Sekunden.
    ///   - bytes: Größe in Byte.
    /// - Returns: Frist in Sekunden; für 60 MB gut fünf Minuten.
    public static func deadline(_ base: TimeInterval, bytes: Int) -> TimeInterval {
        base + Double(bytes) / slowestTransfer
    }

    /// Holt eine große Datei als Datei auf das Gerät – nie über den Arbeitsspeicher.
    ///
    /// - Parameters:
    ///   - url: Datei der Ablage.
    ///   - local: Ziel auf dem Gerät, noch nicht vorhanden; `nil` lädt die Datei nur.
    ///   - control: Fortschritt und Abbruch.
    /// - Throws: `CancellationError`, wenn der Nutzer abbricht; `StorageError.notFound`, wenn die Datei fehlt;
    ///   `StorageError.notLoaded`, wenn sie sich nicht rechtzeitig laden lässt; sonst Fehler des Dateisystems.
    public func fetch(_ url: URL, to local: URL? = nil, control: TransferControl = TransferControl()) throws {
        guard let found = try entry(url) else {
            throw StorageError.notFound(url.lastPathComponent)
        }
        control.begin(total: found.stamp?.size ?? 0)
        try backend.fetch(url, to: local, deadline: Self.deadline(settings.fileDeadline, bytes: found.stamp?.size ?? 0), control: control)
    }

    /// Liest mehrere Dateien in einem Zug – für viele kleine Dateien eines Dokuments.
    ///
    /// Verarbeitung: Je Datei gilt dasselbe wie bei `read(_:maxAge:)` – was am
    /// Gerät liegt, gilt als vorhanden; was fehlt, erst nach dem Auffrischen
    /// seines Ordners. Die vorhandenen Dateien werden gemeinsam koordiniert
    /// gelesen.
    ///
    /// - Parameter urls: Dateien.
    /// - Returns: je Datei der Inhalt oder der Fehler (`StorageError.notFound`, `StorageError.notLoaded`
    ///   oder ein Fehler des Dateisystems), in der Reihenfolge der Dateien.
    public func readAll(_ urls: [URL]) -> [Result<Data, Error>] {
        var results = [Result<Data, Error>](repeating: .failure(StorageError.notFound("")), count: urls.count)
        var present: [(index: Int, url: URL, found: FileEntry)] = []
        for (index, url) in urls.enumerated() {
            do {
                if let found = try entry(url) {
                    present.append((index, url, found))
                } else {
                    results[index] = .failure(StorageError.notFound(url.lastPathComponent))
                }
            } catch {
                results[index] = .failure(error)
            }
        }
        var wanted: [URL] = []
        for item in present {
            wanted.append(item.url)
        }
        let start = now()
        let read = backend.readAll(wanted, deadline: settings.fileDeadline)
        for (item, result) in zip(present, read) {
            results[item.index] = result
            logRead(item.url, found: item.found, start: start, result: result)
        }
        return results
    }

    /// Hält einen Lesezugriff im Abgleichprotokoll fest: das erste Lesen eines Stands, Platzhalter und jeden Fehlschlag.
    ///
    /// - Parameters:
    ///   - url: gelesene Datei.
    ///   - found: Eintrag der Datei vor dem Lesen.
    ///   - start: Beginn des Zugriffs.
    ///   - result: Inhalt oder Fehler.
    private func logRead(_ url: URL, found: FileEntry, start: Date, result: Result<Data, Error>) {
        guard let log, log.isEnabled, !log.isOwn(url) else {
            return
        }
        var event = SyncEvent(
            kind: "lesen", path: log.relativePath(url), level: settings.level.rawValue,
            before: SyncEvent.describe([found]), milliseconds: Int(now().timeIntervalSince(start) * 1000)
        )
        switch result {
        case .success(let data):
            guard memory.noteRead(found.stamp, at: url.standardizedFileURL.path) || found.isPlaceholder else {
                return
            }
            event.result = "gelesen"
            event.detail = "\(data.count) Byte"
        case .failure(let error):
            event.result = StorageError.isNotLoaded(error) ? "noch nicht geladen" : "Fehler"
            event.detail = String(describing: error)
        }
        log.record(event)
    }

    /// Liest eine Datei, falls sie vorhanden ist.
    ///
    /// - Parameters:
    ///   - url: Datei.
    ///   - maxAge: Höchstalter des Ordners in Sekunden; `nil` = laut Einstellungen.
    /// - Returns: Inhalt oder `nil`, wenn die Datei fehlt.
    /// - Throws: `StorageError.notLoaded`, wenn sie oder ihr Ordner noch nicht geladen ist; sonst Fehler des Dateisystems.
    public func readIfPresent(_ url: URL, maxAge: TimeInterval? = nil) throws -> Data? {
        do {
            return try read(url, maxAge: maxAge)
        } catch StorageError.notFound {
            return nil
        }
    }

    /// Schreibt eine Datei vollständig; fehlende Elternordner werden angelegt.
    ///
    /// - Parameters:
    ///   - data: Inhalt.
    ///   - url: Zieldatei.
    /// - Throws: Fehler des Dateisystems.
    public func write(_ data: Data, to url: URL) throws {
        try ensureInside(url)
        try createDirectory(url.deletingLastPathComponent())
        try backend.write(data, to: url)
        noteWritten(url)
    }

    /// Vermerkt den Stand einer Datei nach dem eigenen Schreiben: Der Abgleich erkennt ihn wieder und liest nicht zurück, was hier entstanden ist.
    ///
    /// - Parameter url: geschriebene Datei.
    private func noteWritten(_ url: URL) {
        memory.noteWritten(backend.entry(url)?.stamp, at: url.standardizedFileURL.path)
    }

    /// Prüft, ob der Stand einer Datei vom eigenen Schreiben oder Löschen stammt.
    ///
    /// - Parameters:
    ///   - stamp: jetziger Stand; `nil`, wenn die Datei fehlt.
    ///   - url: Datei.
    /// - Returns: `true`, wenn er genau dem Stand nach dem letzten eigenen Zugriff entspricht.
    public func isOwnStamp(_ stamp: FileStamp?, of url: URL) -> Bool {
        memory.isOwn(stamp, at: url.standardizedFileURL.path, by: nil)
    }

    /// Wer gerade schreibt: das Modell eines geöffneten Dokuments. Es erkennt daran seine eigenen Stände wieder; was
    /// ein anderer Teil der App in dasselbe Dokument schreibt, muss es lesen wie die Änderung eines anderen Geräts.
    @TaskLocal public static var writer: UUID?

    /// Prüft, ob alle Unterschiede zwischen zwei Ständen eines Ordners vom eigenen Schreiben stammen (SW-65).
    ///
    /// - Parameters:
    ///   - known: bekannte Stände, je Datei mit Pfad relativ zum Ordner.
    ///   - current: jetzige Stände.
    ///   - directory: Ordner.
    ///   - writer: wer geschrieben haben muss. Erkannter Text und Lage der Wörter zählen von jedem Teil der App: Sie
    ///     entstehen im Hintergrund und ändern nichts am Gezeigten.
    /// - Returns: `true`, wenn kein anderes Gerät und kein anderer Teil der App beteiligt war.
    public func isOwnChange(from known: [String: FileStamp], to current: [String: FileStamp], in directory: URL, by writer: UUID) -> Bool {
        let base = directory.standardizedFileURL.path + "/"
        // Was der Schreiber selbst angelegt hat, muss noch da sein: Ein anderes Gerät kann es gelöscht haben, bevor es je in den bekannten Ständen stand.
        let isGone = memory.filesWritten(under: base, by: writer).contains {
            current[$0] == nil && !$0.hasPrefix(StoragePaths.attachmentsDirectory + "/")
        }
        guard !isGone else {
            return false
        }
        return Set(known.keys).union(current.keys).allSatisfy { name in
            guard known[name] != current[name] else {
                return true
            }
            let isDerived = [StoragePaths.textFile, StoragePaths.layoutFile, StoragePaths.readingsFile].contains { name.hasSuffix("/" + $0) }
                || StoragePaths.isDerivedSlipFile(name)
            return memory.isOwn(current[name], at: base + name, by: isDerived ? nil : writer)
        }
    }

    /// Setzt den Änderungszeitpunkt einer Datei.
    ///
    /// - Parameters:
    ///   - date: neuer Änderungszeitpunkt.
    ///   - url: vorhandene Datei.
    /// - Throws: Fehler des Dateisystems.
    public func setModificationDate(_ date: Date, of url: URL) throws {
        try ensureInside(url)
        try backend.setModificationDate(date, of: url)
        noteWritten(url)
    }

    /// Löscht eine Datei oder einen Ordner samt Inhalt; Fehlendes wird übergangen.
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Throws: Fehler des Dateisystems.
    public func remove(_ url: URL) throws {
        try ensureInside(url)
        guard let found = backend.entry(url) else {
            return
        }
        try backend.remove(url)
        memory.noteRemoved(url.standardizedFileURL.path, isDirectory: found.isDirectory)
    }

    /// Kopiert eine Datei oder einen Ordner samt Inhalt innerhalb der Ablage.
    ///
    /// - Parameters:
    ///   - source: Quelle in der Ablage.
    ///   - destination: Ziel in der Ablage; darf noch nicht vorhanden sein.
    /// - Throws: `StorageError.invalid`, wenn Quelle oder Ziel außerhalb des Ablageordners liegen;
    ///   `StorageError.notFound`, wenn die Quelle fehlt; sonst Fehler des Dateisystems.
    public func copy(from source: URL, to destination: URL) throws {
        try ensureInside(source)
        try importFile(from: source, to: destination)
    }

    /// Übernimmt eine Datei oder einen Ordner von außen in die Ablage – der einzige Weg, auf dem eine Quelle
    /// außerhalb des Ablageordners gelesen wird (gewählte Datei, Datei auf dem Gerät, eine andere Ablage).
    ///
    /// - Parameters:
    ///   - source: Quelle; darf außerhalb der Ablage liegen.
    ///   - destination: Ziel in der Ablage; darf noch nicht vorhanden sein.
    ///   - whole: `true` = ganz oder gar nicht (`FileBackend.copyWhole`): Am Ziel erscheint nichts Halbes, auch wenn
    ///     das Kopieren abbricht. Für den Wechsel des Ablageordners (SW-76).
    /// - Throws: `StorageError.invalid`, wenn das Ziel außerhalb des Ablageordners liegt;
    ///   `StorageError.notFound`, wenn die Quelle fehlt; sonst Fehler des Dateisystems.
    public func importFile(from source: URL, to destination: URL, whole: Bool = false) throws {
        try ensureInside(destination)
        guard backend.entry(source) != nil else {
            throw StorageError.notFound(source.lastPathComponent)
        }
        try createDirectory(destination.deletingLastPathComponent())
        if whole {
            try backend.copyWhole(from: source, to: destination)
        } else {
            try backend.copy(from: source, to: destination)
        }
    }

    // MARK: - Stände

    /// Zeitpunkt der letzten Änderung einer Datei, wie ihn das Gerät gerade sieht.
    ///
    /// - Parameter url: Datei.
    /// - Returns: Änderungszeitpunkt oder `nil`, wenn er sich nicht bestimmen lässt.
    public func modificationDate(_ url: URL) -> Date? {
        stamp(url)?.modified
    }

    /// Stand einer Datei, wie ihn das Gerät gerade sieht – ohne Auffrischen (etwa direkt nach dem eigenen Schreiben).
    ///
    /// - Parameter url: Datei.
    /// - Returns: Änderungszeitpunkt und Größe oder `nil`, wenn die Datei am Gerät fehlt.
    public func stamp(_ url: URL) -> FileStamp? {
        isInside(url) ? backend.entry(url)?.stamp : nil
    }

    /// Stand einer Datei im aufgefrischten Ordner.
    ///
    /// - Parameters:
    ///   - url: Datei.
    ///   - maxAge: Höchstalter des Ordners in Sekunden; `nil` = laut Einstellungen.
    /// - Returns: Änderungszeitpunkt und Größe oder `nil`, wenn die Datei fehlt.
    /// - Throws: `StorageError.notLoaded`, wenn sich der Ordner nicht auffrischen lässt.
    public func freshStamp(_ url: URL, maxAge: TimeInterval? = nil) throws -> FileStamp? {
        try entry(url, maxAge: maxAge)?.stamp
    }

    /// Liest den Stand aus den Eigenschaften einer Datei.
    ///
    /// - Parameter attributes: Eigenschaften, wie sie das Dateisystem liefert.
    /// - Returns: Stand oder `nil`, wenn der Änderungszeitpunkt fehlt.
    static func stamp(from attributes: [FileAttributeKey: Any]) -> FileStamp? {
        guard let modified = attributes[.modificationDate] as? Date else {
            return nil
        }
        return FileStamp(modified: modified, size: (attributes[.size] as? NSNumber)?.intValue ?? 0)
    }

    /// Stände aller Dateien unterhalb eines Ordners.
    ///
    /// Verarbeitung: Der Ordner selbst und seine unmittelbaren Unterordner
    /// werden vorher aufgefrischt – dort erscheinen neue Seiten, Kacheln,
    /// Elemente und Knoten. Tiefere Unterordner werden aufgefrischt, wenn sie
    /// „im Blick“ sind (`focus`: die gezeigte Seite, die geladenen Kacheln);
    /// die übrigen kommen reihum an die Reihe, je Aufruf höchstens so viele,
    /// wie die Einstellungen nennen, und jeder höchstens alle `restAge`
    /// Sekunden. Was nicht aufgefrischt wird, wird am Gerät aufgelistet. So
    /// bleibt eine Prüfung in Abständen auch bei Hunderten von Seiten oder
    /// Kacheln billig. Versteckte Einträge und die genannten Unterordner der
    /// obersten Ebene werden samt Inhalt übergangen; Ordner selbst tragen
    /// keinen Stand bei.
    ///
    /// - Parameters:
    ///   - directory: Ordner.
    ///   - skipping: Namen von Unterordnern der obersten Ebene, die übergangen werden.
    ///   - maxAge: Höchstalter der aufgefrischten Ordner in Sekunden; `nil` = laut Einstellungen.
    ///   - focus: tiefere Unterordner, die bei jedem Aufruf aufgefrischt werden.
    ///   - restAge: Höchstalter der übrigen Unterordner in Sekunden; `nil` = laut Einstellungen.
    /// - Returns: Stand je Datei, benannt mit dem Pfad relativ zum Ordner; leer, wenn der Ordner fehlt.
    /// - Throws: `StorageError.notLoaded`, wenn sich der Ordner, ein unmittelbarer Unterordner oder einer im Blick nicht auffrischen lässt.
    public func stamps(
        under directory: URL, skipping: Set<String> = [], maxAge: TimeInterval? = nil, focus: [URL] = [], restAge: TimeInterval? = nil
    ) throws -> [String: FileStamp] {
        try ensureInside(directory)
        var result: [String: FileStamp] = [:]
        var walk = Walk(focus: Set(focus.map(\.standardizedFileURL.path)), left: settings.rotation, maxAge: maxAge, restAge: restAge)
        try collectStamps(in: directory.standardizedFileURL, prefix: "", depth: 0, skipping: skipping, walk: &walk, into: &result)
        return result
    }

    /// Stände aller Dateien unterhalb eines Ordners, wie das Gerät sie gerade sieht – ohne Auffrischen.
    ///
    /// Für Vorauswahlen über viele Ordner; was daraus folgt, wird vor dem Schreiben am einzelnen Ordner geprüft.
    ///
    /// - Parameter directory: Ordner.
    /// - Returns: Stand je Datei, benannt mit dem Pfad relativ zum Ordner.
    public func localStamps(under directory: URL) -> [String: FileStamp] {
        var result: [String: FileStamp] = [:]
        if isInside(directory) {
            collectLocalStamps(in: directory, prefix: "", into: &result)
        }
        return result
    }

    /// Sammelt die Stände eines Ordners und seiner Unterordner ohne Auffrischen.
    ///
    /// - Parameters:
    ///   - directory: Ordner.
    ///   - prefix: Pfad des Ordners relativ zum Ausgangsordner, mit „/“ am Ende.
    ///   - result: gesammelte Stände.
    private func collectLocalStamps(in directory: URL, prefix: String, into result: inout [String: FileStamp]) {
        for entry in backend.entries(in: directory) ?? [] {
            if entry.isDirectory {
                collectLocalStamps(in: directory.appendingPathComponent(entry.name, isDirectory: true), prefix: prefix + entry.name + "/", into: &result)
            } else if let stamp = entry.stamp {
                result[prefix + entry.name] = stamp
            }
        }
    }

    /// Frischt einen Unterordner auf, wenn er reihum an der Reihe ist: länger als `restAge` nicht aufgefrischt und noch Vorrat da.
    ///
    /// Scheitert das Auffrischen, bleibt es still dabei – der Ordner ist nicht im Blick und kommt wieder an die Reihe.
    ///
    /// - Parameters:
    ///   - directory: Unterordner.
    ///   - left: Zahl der Ordner, die dieser Durchgang noch auffrischen darf; wird heruntergezählt.
    ///   - restAge: Höchstalter in Sekunden; `nil` = laut Einstellungen.
    public func rotate(_ directory: URL, left: inout Int, restAge: TimeInterval? = nil) {
        let directory = directory.standardizedFileURL
        let age = restAge ?? settings.restAge
        guard isInside(directory), settings.level > .plain, left > 0, !memory.isFresh(directory.path, maxAge: age, now: now()) else {
            return
        }
        left -= 1
        _ = try? freshen(directory, maxAge: age)
    }

    /// Zustand eines Durchgangs durch die Unterordner.
    private struct Walk {
        /// Pfade der Unterordner im Blick.
        let focus: Set<String>
        /// Zahl der Ordner, die noch reihum aufgefrischt werden dürfen.
        var left: Int
        /// Höchstalter der aufgefrischten Ordner.
        let maxAge: TimeInterval?
        /// Höchstalter der übrigen Unterordner.
        let restAge: TimeInterval?
    }

    /// Sammelt die Stände eines Ordners und seiner Unterordner.
    ///
    /// - Parameters:
    ///   - directory: Ordner (vereinheitlichte Adresse).
    ///   - prefix: Pfad des Ordners relativ zum Ausgangsordner, mit „/“ am Ende; leer für den Ausgangsordner.
    ///   - depth: Tiefe unter dem Ausgangsordner.
    ///   - skipping: Namen von Unterordnern dieser Ebene, die übergangen werden.
    ///   - walk: Zustand des Durchgangs.
    ///   - result: gesammelte Stände.
    /// - Throws: `StorageError.notLoaded`, wenn sich ein Ordner, der aufgefrischt sein muss, nicht auffrischen lässt.
    private func collectStamps(
        in directory: URL, prefix: String, depth: Int, skipping: Set<String>, walk: inout Walk, into result: inout [String: FileStamp]
    ) throws {
        let entries: [FileEntry]?
        if depth <= 1 || walk.focus.contains(directory.path) || walk.focus.contains(directory.deletingLastPathComponent().path) {
            entries = try listing(of: directory, maxAge: walk.maxAge)
        } else {
            rotate(directory, left: &walk.left, restAge: walk.restAge)
            entries = backend.entries(in: directory)
        }
        for entry in entries ?? [] {
            if entry.isDirectory {
                if !skipping.contains(entry.name) {
                    try collectStamps(
                        in: directory.appendingPathComponent(entry.name, isDirectory: true), prefix: prefix + entry.name + "/",
                        depth: depth + 1, skipping: [], walk: &walk, into: &result
                    )
                }
            } else if let stamp = entry.stamp {
                result[prefix + entry.name] = stamp
            }
        }
    }
}
