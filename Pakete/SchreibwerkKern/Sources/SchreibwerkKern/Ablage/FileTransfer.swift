//
//  FileTransfer.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//
//  Zweck: Übertragen großer Dateien (PDF).
//  - `TransferControl`: Fortschritt, Abbruch durch den Nutzer und
//    Unterbrechung durch das System; kopiert Stück für Stück.
//  - `LocalFileCache`: Kopien auf dem Gerät, aus denen gezeigt wird; die
//    Größe ist begrenzt, geleert wird vom Ältesten her.
//
//  Abgrenzung: Koordinierter Zugriff → `DiskBackend.fetch`; Ablage der
//  PDF-Dokumente → `PDFStore`.
//
//  Abhängigkeiten: Foundation.
//

import Darwin
import Foundation

/// Steuert die Übertragung einer großen Datei.
public final class TransferControl: @unchecked Sendable {
    /// Zustand der Übertragung.
    private enum State {
        /// Läuft oder hat noch nicht begonnen.
        case running
        /// Vom Nutzer abgebrochen.
        case cancelled
        /// Vom System unterbrochen (Hintergrund, Ablauf der Frist): Ein neuer Versuch ist sinnvoll.
        case interrupted
    }

    /// Größe eines Stücks beim Kopieren in Byte.
    static let chunk = 1 << 20

    /// Sperre für den Zustand.
    private let lock = NSLock()
    /// Zustand.
    private var state = State.running
    /// Größe der Datei in Byte; 0, solange sie nicht bekannt ist.
    private var total = 0
    /// Beendet das Warten auf den laufenden Zugriff.
    private var stop: (@Sendable () -> Void)?
    /// Meldet den Fortschritt (0…1).
    private let onProgress: @Sendable (Double) -> Void

    /// Legt die Steuerung an.
    ///
    /// - Parameter onProgress: erhält den Fortschritt (0…1); kommt auf einem beliebigen Thread.
    public init(onProgress: @escaping @Sendable (Double) -> Void = { _ in }) {
        self.onProgress = onProgress
    }

    /// `true`, wenn der Nutzer abgebrochen hat.
    public var isCancelled: Bool {
        lock.withLock { state == .cancelled }
    }

    /// Bricht die Übertragung ab.
    public func cancel() {
        end(as: .cancelled)
    }

    /// Unterbricht die Übertragung; sie endet mit „noch nicht geladen“.
    func interrupt() {
        end(as: .interrupted)
    }

    /// Beendet die Übertragung.
    ///
    /// - Parameter new: Grund; ein Abbruch durch den Nutzer bleibt bestehen.
    private func end(as new: State) {
        let stop = lock.withLock { () -> (@Sendable () -> Void)? in
            if state != .cancelled {
                state = new
            }
            return self.stop
        }
        stop?()
    }

    /// Beginnt eine Übertragung; nach einer Unterbrechung läuft sie von vorn.
    ///
    /// - Parameter total: Größe der Datei in Byte; 0, wenn unbekannt.
    func begin(total: Int) {
        lock.withLock {
            self.total = total
            if state == .interrupted {
                state = .running
            }
        }
    }

    /// Nennt, was ein Abbruch zusätzlich beenden muss.
    ///
    /// - Parameter action: beendet das Warten auf die Koordination; `nil`, wenn nichts mehr wartet.
    func onStop(_ action: (@Sendable () -> Void)?) {
        let isOver = lock.withLock { () -> Bool in
            stop = action
            return state != .running
        }
        if isOver {
            action?()
        }
    }

    /// Prüft, ob es weitergehen darf. Öffentlich, weil auch ein Dateizugriff außerhalb des Kerns (die Nachbildung eines
    /// Anbieters in den Tests) beim Warten auf Abbruch und Unterbrechung achten muss.
    ///
    /// - Parameter name: Dateiname für die Meldung.
    /// - Throws: `CancellationError` nach einem Abbruch; `StorageError.notLoaded` nach einer Unterbrechung.
    public func check(_ name: String) throws {
        switch lock.withLock({ state }) {
        case .running: break
        case .cancelled: throw CancellationError()
        case .interrupted: throw StorageError.notLoaded(name)
        }
    }

    /// Kopiert eine Datei: als Klon, wenn das Dateisystem es kann, sonst Stück für Stück mit Fortschritt.
    ///
    /// - Parameters:
    ///   - source: vorhandene Datei.
    ///   - target: Ziel; noch nicht vorhanden. Nach einem Abbruch oder Fehler bleibt dort nichts liegen.
    ///   - allowsClone: `false` kopiert immer Stück für Stück (für Tests).
    /// - Throws: `CancellationError`, `StorageError.notLoaded` oder Fehler des Dateisystems.
    public func copy(from source: URL, to target: URL, allowsClone: Bool = true) throws {
        try check(source.lastPathComponent)
        if allowsClone, clonefile(source.path, target.path, 0) == 0 {
            onProgress(1)
            return
        }
        let reader = try FileHandle(forReadingFrom: source)
        defer { try? reader.close() }
        let size = max(Int(try reader.seekToEnd()), 1)
        try reader.seek(toOffset: 0)
        guard FileManager.default.createFile(atPath: target.path, contents: nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        do {
            let writer = try FileHandle(forWritingTo: target)
            defer { try? writer.close() }
            var done = 0
            while true {
                try check(source.lastPathComponent)
                let count = try autoreleasepool { () -> Int in
                    let piece = try reader.read(upToCount: Self.chunk) ?? Data()
                    try writer.write(contentsOf: piece)
                    return piece.count
                }
                guard count > 0 else {
                    break
                }
                done += count
                onProgress(min(Double(done) / Double(size), 1))
            }
        } catch {
            try? FileManager.default.removeItem(at: target)
            throw error
        }
    }
}

/// Kopien großer Dateien auf dem Gerät, benannt nach der Kennung des Dokuments.
public struct LocalFileCache: Sendable {
    /// Ordner der Kopien.
    public let directory: URL
    /// Höchstgröße aller Kopien zusammen in Byte; die gerade gezeigte bleibt immer.
    public let limit: Int

    /// Legt den Zwischenspeicher an.
    ///
    /// - Parameters:
    ///   - directory: Ordner; er entsteht bei Bedarf.
    ///   - limit: Höchstgröße in Byte.
    public init(directory: URL, limit: Int = 500_000_000) {
        self.directory = directory
        self.limit = limit
    }

    /// Pfad der Kopie eines Dokuments.
    ///
    /// - Parameter id: Kennung.
    /// - Returns: Pfad.
    func url(_ id: UUID) -> URL {
        directory.appendingPathComponent(id.uuidString + ".pdf", isDirectory: false)
    }

    /// Vorhandene Kopie; sie gilt damit als zuletzt gebraucht.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - size: Größe der Datei in der Ablage; `nil`, wenn sie dort noch nicht geladen und ihre Größe unbekannt ist.
    /// - Returns: Pfad oder `nil`, wenn es keine Kopie dieser Größe gibt.
    public func existing(_ id: UUID, size: Int?) -> URL? {
        let url = url(id)
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path), let found = attributes[.size] as? Int, found > 0,
              size == nil || size == found else {
            return nil
        }
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path)
        return url
    }

    /// Freier Pfad, an dem eine Kopie entsteht.
    ///
    /// - Returns: Pfad; der Ordner ist vorhanden.
    /// - Throws: Fehler des Dateisystems.
    public func partial() throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent(UUID().uuidString + ".teil", isDirectory: false)
    }

    /// Nimmt eine fertige Kopie auf und leert bei Bedarf vom Ältesten her.
    ///
    /// - Parameters:
    ///   - file: fertige Kopie (siehe `partial`); sie wird verschoben.
    ///   - id: Kennung.
    /// - Returns: Pfad der Kopie.
    /// - Throws: Fehler des Dateisystems.
    public func adopt(_ file: URL, as id: UUID) throws -> URL {
        let target = url(id)
        try? FileManager.default.removeItem(at: target)
        try FileManager.default.moveItem(at: file, to: target)
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: target.path)
        trim(keeping: target)
        return target
    }

    /// Löscht die Kopie eines Dokuments.
    ///
    /// - Parameter id: Kennung.
    public func remove(_ id: UUID) {
        try? FileManager.default.removeItem(at: url(id))
    }

    /// Leert vom Ältesten her, bis die Höchstgröße eingehalten ist; liegen gebliebene Teilkopien verschwinden nach einem Tag.
    ///
    /// - Parameter kept: Kopie, die bleibt.
    func trim(keeping kept: URL) {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys))) ?? []
        var copies: [(url: URL, date: Date, size: Int)] = []
        for file in files {
            let values = try? file.resourceValues(forKeys: keys)
            let date = values?.contentModificationDate ?? .distantPast
            if file.pathExtension == "teil" {
                if date < Date().addingTimeInterval(-86_400) {
                    try? FileManager.default.removeItem(at: file)
                }
            } else {
                copies.append((file, date, values?.fileSize ?? 0))
            }
        }
        var sum = copies.reduce(0) { $0 + $1.size }
        for copy in copies.sorted(by: { $0.date < $1.date }) where sum > limit && copy.url.lastPathComponent != kept.lastPathComponent {
            try? FileManager.default.removeItem(at: copy.url)
            sum -= copy.size
        }
    }
}
