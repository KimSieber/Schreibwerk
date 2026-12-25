//
//  HeldInk.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1)
//
//  Zweck: Hält je Gerät eigene Handschrift zurück, die noch nicht in der
//  Ablage steht und dort im Augenblick nicht stehen darf: Die abgelegte
//  Handschrift der Einheit lässt sich auf diesem Gerät nicht lesen
//  (SW-74). Nicht Lesbares wird nie überschrieben und nie mit einem leeren
//  Stand zusammengeführt; was der Nutzer hier geschrieben hat, darf dabei
//  nicht verloren gehen. Es liegt deshalb hier, bis die Einheit wieder
//  lesbar ist, wird dann mit ihrem Stand zusammengeführt, geschrieben und
//  freigegeben.
//
//  Der Kern wertet Zeichnungen nicht aus; er verwahrt die Daten, wie die
//  App sie bildet, je Dokument (Notiz oder Fläche) und Einheit (Seite,
//  Kachel, Knoten, Notizzettel – Namen wie in `RemovalLedger`).
//
//  Ablage: je Einheit eine Datei in einem Ordner des Geräts, nicht in der
//  Ablage des Nutzers – dort entsteht keine neue Datei. Zurückgehaltenes
//  verfällt nicht: Es ist Handschrift des Nutzers. Es wird verworfen, wenn
//  es geschrieben ist oder das Dokument endgültig gelöscht wird.
//
//  Abgrenzung: Wann zurückgehalten und wann zusammengeführt wird → App
//  (NoteEditorModel, BoardModel, SlipBoard, MindModel).
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Eigene Handschrift, die auf diesem Gerät zurückgehalten wird, solange die Einheit nicht lesbar ist.
public final class HeldInk: @unchecked Sendable {
    /// Endung der Dateien.
    private static let suffix = ".data"

    /// Ordner des Zurückgehaltenen auf diesem Gerät.
    private let directory: URL
    /// Schützt die Zugriffe auf den Ordner.
    private let lock = NSLock()

    /// Legt den Zugang an.
    ///
    /// - Parameter directory: Ordner des Geräts; er wird bei Bedarf angelegt.
    public init(directory: URL) {
        self.directory = directory
    }

    /// Ordner eines Dokuments.
    ///
    /// - Parameter document: Kennung der Notiz oder Fläche.
    /// - Returns: Ordner.
    private func folder(_ document: UUID) -> URL {
        directory.appendingPathComponent(document.uuidString, isDirectory: true)
    }

    /// Datei einer Einheit.
    ///
    /// - Parameters:
    ///   - document: Kennung der Notiz oder Fläche.
    ///   - unit: Name der Einheit.
    /// - Returns: Datei.
    private func file(_ document: UUID, _ unit: String) -> URL {
        folder(document).appendingPathComponent(unit + Self.suffix)
    }

    /// Hält Handschrift einer Einheit zurück; ein früherer Stand wird ersetzt.
    ///
    /// - Parameters:
    ///   - data: Daten der Handschrift; `nil` gibt die Einheit frei.
    ///   - document: Kennung der Notiz oder Fläche.
    ///   - unit: Name der Einheit.
    /// - Returns: `true`, wenn die Daten sicher liegen (oder freigegeben sind).
    @discardableResult
    public func hold(_ data: Data?, document: UUID, unit: String) -> Bool {
        guard let data else {
            release(document: document, unit: unit)
            return true
        }
        lock.lock()
        defer { lock.unlock() }
        do {
            try FileManager.default.createDirectory(at: folder(document), withIntermediateDirectories: true)
            try data.write(to: file(document, unit), options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /// Zurückgehaltene Handschrift einer Einheit.
    ///
    /// - Parameters:
    ///   - document: Kennung der Notiz oder Fläche.
    ///   - unit: Name der Einheit.
    /// - Returns: Daten oder `nil`, wenn nichts zurückgehalten ist.
    public func held(document: UUID, unit: String) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return try? Data(contentsOf: file(document, unit))
    }

    /// Einheiten eines Dokuments, für die etwas zurückgehalten ist.
    ///
    /// - Parameter document: Kennung der Notiz oder Fläche.
    /// - Returns: Namen der Einheiten, alphabetisch.
    public func units(document: UUID) -> [String] {
        lock.lock()
        defer { lock.unlock() }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder(document).path)) ?? []
        return names.filter { $0.hasSuffix(Self.suffix) }.map { String($0.dropLast(Self.suffix.count)) }.sorted()
    }

    /// Gibt eine Einheit frei: Ihre Handschrift steht in der Ablage.
    ///
    /// - Parameters:
    ///   - document: Kennung der Notiz oder Fläche.
    ///   - unit: Name der Einheit.
    public func release(document: UUID, unit: String) {
        lock.lock()
        defer { lock.unlock() }
        try? FileManager.default.removeItem(at: file(document, unit))
        if ((try? FileManager.default.contentsOfDirectory(atPath: folder(document).path)) ?? []).isEmpty {
            try? FileManager.default.removeItem(at: folder(document))
        }
    }

    /// Verwirft alles Zurückgehaltene eines Dokuments – wenn es endgültig gelöscht wurde.
    ///
    /// - Parameter document: Kennung der Notiz oder Fläche.
    public func forget(document: UUID) {
        lock.lock()
        defer { lock.unlock() }
        try? FileManager.default.removeItem(at: folder(document))
    }
}
