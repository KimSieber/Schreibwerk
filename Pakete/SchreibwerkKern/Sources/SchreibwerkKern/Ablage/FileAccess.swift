//
//  FileAccess.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.2: Änderungszeitpunkt einer Datei setzen;
//  der Leseweg ist unverändert)
//
//  Zweck: Dateizugriffe der Ablage. Lesen, Schreiben und Löschen laufen
//  über die Dateikoordination des Systems, damit sie sich mit dem Abgleich
//  eines Cloud-Anbieters der Dateien-App vertragen (noch nicht geladene
//  Dateien werden vor dem Lesen geholt, Schreibvorgänge überschneiden sich
//  nicht mit dem Abgleich). Geschrieben wird immer vollständig über eine
//  Zwischendatei, sodass nie eine halbe Datei entsteht.
//
//  Reine Abfragen des Verzeichnisses (vorhanden, Namen, Änderungszeit,
//  Größe) laufen ohne Koordination, weil sie keinen Inhalt lesen.
//
//  Abhängigkeiten: Foundation.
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

/// Koordinierte Dateizugriffe.
public struct FileAccess: Sendable {
    /// Legt den Dateizugriff an.
    public init() {}

    /// Führt einen koordinierten Zugriff aus und reicht dessen Ergebnis durch.
    ///
    /// - Parameters:
    ///   - url: Datei oder Ordner.
    ///   - writing: Schreiboptionen; `nil` = lesender Zugriff.
    ///   - body: Zugriff auf die vom System freigegebene Adresse.
    /// - Returns: Ergebnis des Zugriffs.
    /// - Throws: Fehler der Koordination oder des Zugriffs.
    private func coordinate<T>(
        _ url: URL,
        writing: NSFileCoordinator.WritingOptions?,
        _ body: (URL) throws -> T
    ) throws -> T {
        var outcome: Result<T, Error>?
        var coordinationError: NSError?
        let coordinator = NSFileCoordinator(filePresenter: nil)
        if let writing {
            coordinator.coordinate(writingItemAt: url, options: writing, error: &coordinationError) { granted in
                outcome = Result { try body(granted) }
            }
        } else {
            coordinator.coordinate(readingItemAt: url, options: [], error: &coordinationError) { granted in
                outcome = Result { try body(granted) }
            }
        }
        guard let outcome else {
            throw coordinationError ?? StorageError.unreadable(url.lastPathComponent)
        }
        return try outcome.get()
    }

    /// Prüft, ob eine Datei oder ein Ordner vorhanden ist.
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Returns: `true`, wenn vorhanden.
    public func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    /// Legt einen Ordner samt fehlender Elternordner an.
    ///
    /// - Parameter url: Ordner.
    /// - Throws: Fehler des Dateisystems.
    public func createDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    /// Liest eine Datei.
    ///
    /// - Parameter url: Datei.
    /// - Returns: Inhalt der Datei.
    /// - Throws: `StorageError.notFound`, wenn die Datei fehlt; sonst Fehler des Dateisystems.
    public func read(_ url: URL) throws -> Data {
        guard exists(url) else {
            throw StorageError.notFound(url.lastPathComponent)
        }
        return try coordinate(url, writing: nil) { granted in
            try Data(contentsOf: granted)
        }
    }

    /// Liest eine Datei, falls sie vorhanden ist.
    ///
    /// - Parameter url: Datei.
    /// - Returns: Inhalt oder `nil`, wenn die Datei fehlt.
    /// - Throws: Fehler des Dateisystems.
    public func readIfPresent(_ url: URL) throws -> Data? {
        exists(url) ? try read(url) : nil
    }

    /// Schreibt eine Datei vollständig; fehlende Elternordner werden angelegt.
    ///
    /// - Parameters:
    ///   - data: Inhalt.
    ///   - url: Zieldatei.
    /// - Throws: Fehler des Dateisystems.
    public func write(_ data: Data, to url: URL) throws {
        try createDirectory(url.deletingLastPathComponent())
        try coordinate(url, writing: .forReplacing) { granted in
            try data.write(to: granted, options: .atomic)
        }
    }

    /// Setzt den Änderungszeitpunkt einer Datei.
    ///
    /// - Parameters:
    ///   - date: neuer Änderungszeitpunkt.
    ///   - url: vorhandene Datei.
    /// - Throws: Fehler des Dateisystems.
    public func setModificationDate(_ date: Date, of url: URL) throws {
        try coordinate(url, writing: .contentIndependentMetadataOnly) { granted in
            try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: granted.path)
        }
    }

    /// Löscht eine Datei oder einen Ordner samt Inhalt; Fehlendes wird übergangen.
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Throws: Fehler des Dateisystems.
    public func remove(_ url: URL) throws {
        guard exists(url) else {
            return
        }
        try coordinate(url, writing: .forDeleting) { granted in
            try FileManager.default.removeItem(at: granted)
        }
    }

    /// Kopiert eine Datei oder einen Ordner samt Inhalt.
    ///
    /// - Parameters:
    ///   - source: Quelle.
    ///   - destination: Ziel; darf noch nicht vorhanden sein.
    /// - Throws: `StorageError.notFound`, wenn die Quelle fehlt; sonst Fehler des Dateisystems.
    public func copy(from source: URL, to destination: URL) throws {
        guard exists(source) else {
            throw StorageError.notFound(source.lastPathComponent)
        }
        try createDirectory(destination.deletingLastPathComponent())
        try coordinate(source, writing: nil) { granted in
            try FileManager.default.copyItem(at: granted, to: destination)
        }
    }

    /// Namen der Einträge eines Ordners, alphabetisch; versteckte Einträge ausgenommen.
    ///
    /// - Parameter directory: Ordner.
    /// - Returns: Namen der Einträge; leer, wenn der Ordner fehlt.
    /// - Throws: Fehler des Dateisystems.
    public func entryNames(in directory: URL) throws -> [String] {
        guard exists(directory) else {
            return []
        }
        return try FileManager.default.contentsOfDirectory(atPath: directory.path)
            .filter { !$0.hasPrefix(".") }
            .sorted()
    }

    /// Zeitpunkt der letzten Änderung einer Datei.
    ///
    /// - Parameter url: Datei.
    /// - Returns: Änderungszeitpunkt oder `nil`, wenn er sich nicht bestimmen lässt.
    public func modificationDate(_ url: URL) -> Date? {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        return attributes?[.modificationDate] as? Date
    }

    /// Stand einer Datei.
    ///
    /// - Parameter url: Datei.
    /// - Returns: Änderungszeitpunkt und Größe oder `nil`, wenn die Datei fehlt.
    public func stamp(_ url: URL) -> FileStamp? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            return nil
        }
        return Self.stamp(from: attributes)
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
    /// Verarbeitung: Versteckte Einträge und die genannten Unterordner der
    /// obersten Ebene werden samt Inhalt übergangen; Ordner selbst tragen
    /// keinen Stand bei.
    ///
    /// - Parameters:
    ///   - directory: Ordner.
    ///   - skipping: Namen von Unterordnern der obersten Ebene, die übergangen werden.
    /// - Returns: Stand je Datei, benannt mit dem Pfad relativ zum Ordner; leer, wenn der Ordner fehlt.
    public func stamps(under directory: URL, skipping: Set<String> = []) -> [String: FileStamp] {
        guard let enumerator = FileManager.default.enumerator(atPath: directory.path) else {
            return [:]
        }
        var result: [String: FileStamp] = [:]
        while let path = enumerator.nextObject() as? String {
            let name = (path as NSString).lastPathComponent
            let attributes = enumerator.fileAttributes ?? [:]
            let isDirectory = attributes[.type] as? FileAttributeType == .typeDirectory
            if name.hasPrefix(".") || (isDirectory && skipping.contains(path)) {
                if isDirectory {
                    enumerator.skipDescendants()
                }
                continue
            }
            if !isDirectory, let stamp = Self.stamp(from: attributes) {
                result[path] = stamp
            }
        }
        return result
    }
}
