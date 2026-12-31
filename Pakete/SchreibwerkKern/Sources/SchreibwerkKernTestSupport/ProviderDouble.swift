//
//  ProviderDouble.swift
//  SchreibwerkKernTestSupport
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//  Geändert: 29.12.2026 (v0.7: eigenes Ziel für Tests, nicht mehr im ausgelieferten Kern)
//
//  Zweck: Nachbildung eines Dateianbieters für Tests. Sie zeigt das
//  Verhalten, das auf echten Geräten gemessen wurde und das der Simulator
//  nicht nachstellen kann:
//  - Ordnerlisten bleiben veraltet, bis das Auffrischen angefordert wird;
//    neue Einträge erscheinen erst danach – und je Auffrischen nur eine
//    Ebene: Ein neuer Ordner erscheint zunächst leer, sein Inhalt erst,
//    wenn er selbst aufgefrischt wird.
//  - Dateien können Platzhalter sein, die erst beim koordinierten Lesen
//    Inhalt bekommen, auch verzögert oder gar nicht.
//  - Geänderte Dateien liefern bis zum Auffrischen den alten Stand.
//  - Das Auffrischen kann ausbleiben oder die Frist überschreiten.
//
//  Aufbau: Die „lokale Kopie“ ist ein echter Ordner, auf den ein
//  `DiskBackend` zugreift. Was ein anderes Gerät geändert hat, wird mit
//  `remoteWrite` und `remoteRemove` vorgemerkt und beim Auffrischen des
//  betroffenen Ordners in die lokale Kopie übernommen.
//
//  Abhängigkeiten: Foundation, SchreibwerkKern (FileBackend, DiskBackend).
//

import Foundation
import SchreibwerkKern

/// Nachbildung eines Dateianbieters.
public final class ProviderDouble: FileBackend, @unchecked Sendable {
    /// Eine vorgemerkte Änderung eines anderen Geräts.
    private struct Staged {
        /// Pfad relativ zur Wurzel.
        let path: String
        /// Inhalt; `nil` = löschen.
        let data: Data?
        /// `true`, wenn die Datei zunächst als Platzhalter erscheint.
        let isPlaceholder: Bool
    }

    /// Wurzel der lokalen Kopie.
    public let root: URL
    /// Zugriff auf die lokale Kopie.
    private let disk = DiskBackend(hints: FolderHints(limit: 4))
    /// Sperre für den Zustand.
    private let lock = NSLock()
    /// Vorgemerkte Änderungen in der Reihenfolge ihres Eintreffens.
    private var staged: [Staged] = []
    /// Inhalt der Platzhalter nach Pfad relativ zur Wurzel.
    private var placeholders: [String: Data] = [:]
    /// Niedrigste Stufe, ab der der Anbieter auf das Auffrischen reagiert.
    private var storedRespondsFrom = RefreshLevel.coordinated
    /// `false`, wenn das Auffrischen ausbleibt.
    private var storedArrives = true
    /// Dauer, die das Auffrischen braucht.
    private var storedRefreshDelay: TimeInterval = 0
    /// Dauer, die das Laden eines Platzhalters braucht.
    private var storedDownloadDelay: TimeInterval = 0
    /// `true`, wenn jedes Schreiben abgebrochen wird.
    private var storedWriteInterrupted = false
    /// Zahl der angeforderten Auffrischungen je Pfad relativ zur Wurzel.
    private var requests: [String: Int] = [:]

    /// Legt die Nachbildung über einem vorhandenen Ordner an.
    ///
    /// - Parameter root: Wurzel der lokalen Kopie.
    public init(root: URL) {
        self.root = root.standardizedFileURL
    }

    /// Niedrigste Stufe, ab der der Anbieter auf das Auffrischen reagiert.
    public var respondsFrom: RefreshLevel {
        get { lock.withLock { storedRespondsFrom } }
        set { lock.withLock { storedRespondsFrom = newValue } }
    }

    /// `false`, wenn das Auffrischen ausbleibt (kein Netz, Anbieter abgemeldet).
    public var refreshArrives: Bool {
        get { lock.withLock { storedArrives } }
        set { lock.withLock { storedArrives = newValue } }
    }

    /// Dauer des Auffrischens in Sekunden; liegt sie über der Frist, endet es mit „noch nicht geladen“.
    public var refreshDelay: TimeInterval {
        get { lock.withLock { storedRefreshDelay } }
        set { lock.withLock { storedRefreshDelay = newValue } }
    }

    /// Dauer des Ladens eines Platzhalters in Sekunden; liegt sie über der Frist, endet das Lesen mit „noch nicht geladen“.
    public var downloadDelay: TimeInterval {
        get { lock.withLock { storedDownloadDelay } }
        set { lock.withLock { storedDownloadDelay = newValue } }
    }

    /// `true` bricht jedes Schreiben mit „noch nicht geladen“ ab – so endet ein Zugriff, den das System beim Wechsel der App in den Hintergrund abbricht.
    public var writeInterrupted: Bool {
        get { lock.withLock { storedWriteInterrupted } }
        set { lock.withLock { storedWriteInterrupted = newValue } }
    }

    /// Pfad relativ zur Wurzel.
    ///
    /// - Parameter url: Datei oder Ordner unter der Wurzel.
    /// - Returns: Pfad ohne führenden Schrägstrich; leer für die Wurzel.
    private func relative(_ url: URL) -> String {
        let path = url.standardizedFileURL.path
        return path == root.path ? "" : String(path.dropFirst(root.path.count + 1))
    }

    /// Zahl der Auffrischungen, die für einen Ordner angefordert wurden.
    ///
    /// - Parameter path: Pfad relativ zur Wurzel; leer für die Wurzel.
    /// - Returns: Zahl der Anforderungen.
    public func refreshCount(_ path: String) -> Int {
        lock.withLock { requests[path] ?? 0 }
    }

    /// Merkt vor, dass ein anderes Gerät eine Datei geschrieben hat.
    ///
    /// - Parameters:
    ///   - data: Inhalt.
    ///   - path: Pfad relativ zur Wurzel.
    ///   - isPlaceholder: `true`, wenn die Datei nach dem Auffrischen zunächst als Platzhalter erscheint.
    public func remoteWrite(_ data: Data, at path: String, isPlaceholder: Bool = false) {
        lock.withLock { staged.append(Staged(path: path, data: data, isPlaceholder: isPlaceholder)) }
    }

    /// Merkt vor, dass ein anderes Gerät eine Datei oder einen Ordner gelöscht hat.
    ///
    /// - Parameter path: Pfad relativ zur Wurzel.
    public func remoteRemove(_ path: String) {
        lock.withLock {
            // Was darunter noch vorgemerkt war, ist mit gelöscht.
            staged.removeAll { $0.path == path || $0.path.hasPrefix(path + "/") }
            staged.append(Staged(path: path, data: nil, isPlaceholder: false))
        }
    }

    /// Übernimmt alles Vorgemerkte sofort in die lokale Kopie – wie nach dem Auflisten durch die Dateien-App.
    public func deliverAll() {
        let all: [Staged] = lock.withLock {
            defer { staged = [] }
            return staged
        }
        all.forEach(apply)
    }

    /// Übernimmt eine vorgemerkte Änderung in die lokale Kopie.
    ///
    /// - Parameter change: Änderung.
    private func apply(_ change: Staged) {
        let url = root.appendingPathComponent(change.path)
        guard let data = change.data else {
            try? FileManager.default.removeItem(at: url)
            lock.withLock { placeholders[change.path] = nil }
            return
        }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if change.isPlaceholder {
            try? Data().write(to: url)
            lock.withLock { placeholders[change.path] = data }
        } else {
            try? data.write(to: url)
            lock.withLock { placeholders[change.path] = nil }
        }
    }

    /// Listet die Einträge eines Ordners, wie das Gerät sie gerade sieht – ohne Auffrischen. (Nachbildung: über der lokalen Kopie, mit dem vorgemerkten Stand des Anbieters.)
    ///
    /// - Parameter directory: Ordner.
    /// - Returns: Einträge nach Namen sortiert, ohne versteckte; `nil`, wenn der Ordner am Gerät fehlt.
    public func entries(in directory: URL) -> [FileEntry]? {
        disk.entries(in: directory)?.map { marked($0, in: directory) }
    }

    /// Beschreibt eine Datei oder einen Ordner, wie das Gerät sie gerade sieht – ohne Auffrischen. (Nachbildung: über der lokalen Kopie, mit dem vorgemerkten Stand des Anbieters.)
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Returns: Eintrag oder `nil`, wenn am Gerät nichts liegt.
    public func entry(_ url: URL) -> FileEntry? {
        disk.entry(url).map { marked($0, in: url.deletingLastPathComponent()) }
    }

    /// Kennzeichnet einen Eintrag als Platzhalter, wenn sein Inhalt noch aussteht.
    ///
    /// - Parameters:
    ///   - entry: Eintrag der lokalen Kopie.
    ///   - directory: Ordner des Eintrags.
    /// - Returns: Eintrag mit Kennzeichen.
    private func marked(_ entry: FileEntry, in directory: URL) -> FileEntry {
        var result = entry
        let path = relative(directory.appendingPathComponent(entry.name))
        result.isPlaceholder = lock.withLock { placeholders[path] != nil }
        return result
    }

    /// Fordert das Auffrischen eines Ordners an. (Nachbildung: über der lokalen Kopie, mit dem vorgemerkten Stand des Anbieters.)
    ///
    /// - Parameters:
    ///   - directory: Ordner.
    ///   - level: Stufe des Auffrischens.
    ///   - deadline: Frist in Sekunden.
    /// - Returns: `.done`, wenn der Ordner danach als aktuell gelten darf; `.pending`, wenn das Auffrischen ausblieb oder die Frist überschritt.
    public func refresh(_ directory: URL, level: RefreshLevel, deadline: TimeInterval) -> RefreshOutcome {
        let base = relative(directory)
        let ready: [Staged]? = lock.withLock {
            requests[base, default: 0] += 1
            guard level >= storedRespondsFrom else {
                return []
            }
            guard storedArrives, storedRefreshDelay <= deadline else {
                return nil
            }
            let prefix = base.isEmpty ? "" : base + "/"
            let direct = staged.filter { $0.path.hasPrefix(prefix) && !$0.path.dropFirst(prefix.count).contains("/") }
            staged.removeAll { item in direct.contains { $0.path == item.path } }
            return direct
        }
        guard let ready else {
            return .pending("Der Anbieter antwortet nicht")
        }
        ready.forEach(apply)
        guard level >= storedRespondsFrom else {
            return .done
        }
        // Tiefer Liegendes: Der Ordner der nächsten Ebene erscheint, sein Inhalt noch nicht.
        let prefix = base.isEmpty ? "" : base + "/"
        let deeper: [String] = lock.withLock {
            staged.filter { $0.data != nil && $0.path.hasPrefix(prefix) }.compactMap { item in
                item.path.dropFirst(prefix.count).split(separator: "/").first.map(String.init)
            }
        }
        for name in Set(deeper) {
            try? FileManager.default.createDirectory(at: directory.appendingPathComponent(name), withIntermediateDirectories: true)
        }
        return .done
    }

    /// Liest eine Datei koordiniert; ein Platzhalter wird dabei geladen. (Nachbildung: über der lokalen Kopie, mit dem vorgemerkten Stand des Anbieters.)
    ///
    /// - Parameters:
    ///   - url: Datei.
    ///   - deadline: Frist in Sekunden.
    /// - Returns: Inhalt der Datei.
    /// - Throws: `StorageError.notFound`, wenn die Datei fehlt; `StorageError.notLoaded`, wenn sie innerhalb der Frist nicht geladen ist; sonst Fehler des Dateisystems.
    public func read(_ url: URL, deadline: TimeInterval) throws -> Data {
        let path = relative(url)
        let waiting: (data: Data, delay: TimeInterval)? = lock.withLock {
            placeholders[path].map { ($0, storedDownloadDelay) }
        }
        if let waiting {
            guard waiting.delay <= deadline else {
                throw StorageError.notLoaded(url.lastPathComponent)
            }
            try waiting.data.write(to: url)
            lock.withLock { placeholders[path] = nil }
        }
        return try disk.read(url, deadline: deadline)
    }

    /// Holt eine große Datei; ein Platzhalter erscheint nach und nach, der Abbruch wirkt schon beim Warten.
    ///
    /// - Parameters:
    ///   - url: Datei.
    ///   - local: Ziel auf dem Gerät; `nil` lädt die Datei nur.
    ///   - deadline: Frist in Sekunden.
    ///   - control: Fortschritt und Abbruch.
    /// - Throws: `CancellationError`, `StorageError`; sonst Fehler des Dateisystems.
    public func fetch(_ url: URL, to local: URL?, deadline: TimeInterval, control: TransferControl) throws {
        let path = relative(url)
        let waiting: (data: Data, delay: TimeInterval)? = lock.withLock {
            placeholders[path].map { ($0, storedDownloadDelay) }
        }
        if let waiting {
            let end = Date().addingTimeInterval(min(waiting.delay, deadline))
            while Date() < end {
                try control.check(url.lastPathComponent)
                Thread.sleep(forTimeInterval: 0.02)
            }
            guard waiting.delay <= deadline else {
                throw StorageError.notLoaded(url.lastPathComponent)
            }
            try waiting.data.write(to: url)
            lock.withLock { placeholders[path] = nil }
        }
        try disk.fetch(url, to: local, deadline: deadline, control: control)
    }

    /// Schreibt eine Datei koordiniert und in einem Zug. (Nachbildung: über der lokalen Kopie, mit dem vorgemerkten Stand des Anbieters.)
    ///
    /// - Parameters:
    ///   - data: Inhalt.
    ///   - url: Datei.
    /// - Throws: Fehler des Dateisystems.
    public func write(_ data: Data, to url: URL) throws {
        guard !writeInterrupted else {
            throw StorageError.notLoaded(url.lastPathComponent)
        }
        lock.withLock { placeholders[relative(url)] = nil }
        try disk.write(data, to: url)
    }

    /// Legt einen Ordner samt fehlender Elternordner an. (Nachbildung: über der lokalen Kopie, mit dem vorgemerkten Stand des Anbieters.)
    ///
    /// - Parameter url: Ordner.
    /// - Throws: Fehler des Dateisystems.
    public func createDirectory(_ url: URL) throws {
        try disk.createDirectory(url)
    }

    /// Löscht eine Datei oder einen Ordner samt Inhalt. (Nachbildung: über der lokalen Kopie, mit dem vorgemerkten Stand des Anbieters.)
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Throws: Fehler des Dateisystems.
    public func remove(_ url: URL) throws {
        try disk.remove(url)
    }

    /// Kopiert eine Datei oder einen Ordner samt Inhalt. (Nachbildung: über der lokalen Kopie, mit dem vorgemerkten Stand des Anbieters.)
    ///
    /// - Parameters:
    ///   - source: Quelle.
    ///   - destination: Ziel; darf noch nicht vorhanden sein.
    /// - Throws: Fehler des Dateisystems.
    public func copy(from source: URL, to destination: URL) throws {
        try disk.copy(from: source, to: destination)
    }

    /// Kopiert eine Datei oder einen Ordner ganz oder gar nicht. (Nachbildung: wie das Dateisystem.)
    ///
    /// - Parameters:
    ///   - source: Quelle.
    ///   - destination: Ziel; darf noch nicht vorhanden sein.
    /// - Throws: Fehler des Dateisystems.
    public func copyWhole(from source: URL, to destination: URL) throws {
        try disk.copyWhole(from: source, to: destination)
    }

    /// Setzt den Änderungszeitpunkt einer Datei. (Nachbildung: über der lokalen Kopie, mit dem vorgemerkten Stand des Anbieters.)
    ///
    /// - Parameters:
    ///   - date: neuer Zeitpunkt.
    ///   - url: Datei.
    /// - Throws: Fehler des Dateisystems.
    public func setModificationDate(_ date: Date, of url: URL) throws {
        try disk.setModificationDate(date, of: url)
    }
}
