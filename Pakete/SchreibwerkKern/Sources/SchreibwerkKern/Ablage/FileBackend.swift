//
//  FileBackend.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//
//  Zweck: Grundlage des Lesewegs der Ablage.
//  - `RefreshLevel`: Stufen, mit denen ein Ordner vor dem Auflisten
//    aufgefrischt wird (einzeln schaltbar, damit die Abgleichprüfung sie
//    messen kann).
//  - `ItemState`: die drei Zustände einer Datei oder eines Ordners –
//    vorhanden, fehlt, noch nicht geladen.
//  - `FileEntry`: ein Eintrag eines Ordners, wie ihn das Gerät gerade sieht.
//  - `FileBackend`: die Stelle, an der das Dateisystem angesprochen wird.
//    Im Betrieb ist das `DiskBackend`; Tests setzen `ProviderDouble` ein,
//    die Nachbildung eines Dateianbieters.
//  - `RefreshSettings`: Stufe, Fristen und Höchstalter je Gerät.
//
//  Abgrenzung: Regeln des Lesewegs (wann aufgefrischt wird, was „fehlt“
//  heißt) → FileAccess.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Stufe des Auffrischens. Jede Stufe schließt die niedrigeren ein.
public enum RefreshLevel: Int, CaseIterable, Comparable, Codable, Sendable {
    /// Wie bis Version 0.3: Ordner und Dateistände ohne Koordination lesen.
    case plain = 0
    /// Koordinierter Lesezugriff auf den Ordner, darin Auflisten über die Adresse mit Ressourcenwerten.
    case coordinated = 1
    /// Zusätzlich ein angemeldeter Beobachter (`NSFilePresenter`) auf dem Ordner.
    case presented = 2
    /// Zusätzlich ausdrückliches Anfordern (`startDownloadingUbiquitousItem`) für Ordner und Platzhalter.
    case requested = 3
    /// Zusätzlich: Zugriff auf den gewählten Ordner neu beginnen (Lesezeichen neu auflösen) und
    /// die Werte zugesagter Einträge abfragen (`promisedItemResourceValues`).
    case reopened = 4

    /// Höchste Stufe: alle Wege zusammen.
    public static let highest = RefreshLevel.reopened

    /// Vergleicht zwei Stufen nach ihrer Nummer.
    ///
    /// - Parameters:
    ///   - lhs: erste Stufe.
    ///   - rhs: zweite Stufe.
    /// - Returns: `true`, wenn die erste Stufe niedriger ist.
    public static func < (lhs: RefreshLevel, rhs: RefreshLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// Zustand einer Datei oder eines Ordners aus Sicht des Geräts.
public enum ItemState: String, Equatable, Sendable {
    /// Vorhanden.
    case present
    /// Fehlt – der Ordner darüber ist aufgefrischt und nennt den Eintrag nicht.
    case missing
    /// Noch nicht geladen – Platzhalter, Ordner nicht aufgefrischt oder Auffrischen nicht möglich.
    case pending
}

/// Ein Eintrag eines Ordners.
public struct FileEntry: Equatable, Sendable {
    /// Name des Eintrags.
    public var name: String
    /// `true` für einen Ordner.
    public var isDirectory: Bool
    /// Stand (Änderungszeit, Größe) oder `nil`, wenn er sich nicht bestimmen lässt.
    public var stamp: FileStamp?
    /// `true`, wenn der Inhalt noch nicht auf dem Gerät liegt (Platzhalter).
    public var isPlaceholder: Bool

    /// Legt einen Eintrag an.
    ///
    /// - Parameters:
    ///   - name: Name.
    ///   - isDirectory: `true` für einen Ordner.
    ///   - stamp: Stand oder `nil`.
    ///   - isPlaceholder: `true` für einen Platzhalter.
    public init(name: String, isDirectory: Bool = false, stamp: FileStamp? = nil, isPlaceholder: Bool = false) {
        self.name = name
        self.isDirectory = isDirectory
        self.stamp = stamp
        self.isPlaceholder = isPlaceholder
    }
}

/// Ergebnis des Auffrischens eines Ordners.
public enum RefreshOutcome: Equatable, Sendable {
    /// Die Anforderung ist durchgelaufen (was danach zu sehen ist, zeigt das Auflisten).
    case done
    /// Das Auffrischen war nicht möglich oder hat die Frist überschritten; Grund im Wortlaut.
    case pending(String)
}

/// Zugriff auf das Dateisystem. Alle Funktionen arbeiten synchron.
public protocol FileBackend: Sendable {
    /// Einträge eines Ordners, wie sie das Gerät gerade sieht – ohne Auffrischen, versteckte ausgenommen.
    ///
    /// - Parameter directory: Ordner.
    /// - Returns: Einträge nach Namen sortiert oder `nil`, wenn der Ordner auf dem Gerät fehlt.
    func entries(in directory: URL) -> [FileEntry]?

    /// Eintrag einer Datei oder eines Ordners, wie ihn das Gerät gerade sieht.
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Returns: Eintrag oder `nil`, wenn er auf dem Gerät fehlt.
    func entry(_ url: URL) -> FileEntry?

    /// Fordert das Auffrischen eines Ordners an.
    ///
    /// - Parameters:
    ///   - directory: Ordner.
    ///   - level: Stufe des Auffrischens.
    ///   - deadline: Frist in Sekunden.
    /// - Returns: Ergebnis der Anforderung.
    func refresh(_ directory: URL, level: RefreshLevel, deadline: TimeInterval) -> RefreshOutcome

    /// Liest eine Datei koordiniert; ein Platzhalter wird dabei geladen.
    ///
    /// - Parameters:
    ///   - url: Datei.
    ///   - deadline: Frist in Sekunden.
    /// - Returns: Inhalt.
    /// - Throws: `StorageError.notFound`, wenn die Datei fehlt; `StorageError.notLoaded`, wenn sie
    ///   sich in der Frist nicht laden lässt; sonst Fehler des Dateisystems.
    func read(_ url: URL, deadline: TimeInterval) throws -> Data

    /// Liest mehrere Dateien koordiniert in einem Zug – für viele kleine Dateien, deren einzelne Koordination sich summiert.
    ///
    /// - Parameters:
    ///   - urls: Dateien.
    ///   - deadline: Frist in Sekunden für den ganzen Zug.
    /// - Returns: je Datei der Inhalt oder der Fehler wie bei `read(_:deadline:)`, in der Reihenfolge der Dateien.
    func readAll(_ urls: [URL], deadline: TimeInterval) -> [Result<Data, Error>]

    /// Schreibt eine Datei vollständig über eine Zwischendatei.
    ///
    /// - Parameters:
    ///   - data: Inhalt.
    ///   - url: Zieldatei; der Ordner ist vorhanden.
    /// - Throws: Fehler des Dateisystems.
    func write(_ data: Data, to url: URL) throws

    /// Legt einen Ordner samt fehlender Elternordner an.
    ///
    /// - Parameter url: Ordner.
    /// - Throws: Fehler des Dateisystems.
    func createDirectory(_ url: URL) throws

    /// Löscht eine Datei oder einen Ordner samt Inhalt.
    ///
    /// - Parameter url: Datei oder Ordner; vorhanden.
    /// - Throws: Fehler des Dateisystems.
    func remove(_ url: URL) throws

    /// Kopiert eine Datei oder einen Ordner samt Inhalt.
    ///
    /// - Parameters:
    ///   - source: Quelle; vorhanden.
    ///   - destination: Ziel; noch nicht vorhanden, der Ordner darüber ist vorhanden.
    /// - Throws: Fehler des Dateisystems.
    func copy(from source: URL, to destination: URL) throws

    /// Kopiert eine Datei oder einen Ordner ganz oder gar nicht: Am Ziel erscheint nichts Halbes, auch wenn das
    /// Kopieren abbricht (seit 0.6.1, für den Wechsel des Ablageordners).
    ///
    /// - Parameters:
    ///   - source: Quelle; vorhanden.
    ///   - destination: Ziel; noch nicht vorhanden, der Ordner darüber ist vorhanden.
    /// - Throws: Fehler des Dateisystems.
    func copyWhole(from source: URL, to destination: URL) throws

    /// Setzt den Änderungszeitpunkt einer Datei.
    ///
    /// - Parameters:
    ///   - date: neuer Änderungszeitpunkt.
    ///   - url: vorhandene Datei.
    /// - Throws: Fehler des Dateisystems.
    func setModificationDate(_ date: Date, of url: URL) throws

    /// Holt eine große Datei als Datei – nie über den Arbeitsspeicher; ein Platzhalter wird dabei geladen (seit 0.6).
    ///
    /// - Parameters:
    ///   - url: Datei.
    ///   - local: Ziel auf dem Gerät, noch nicht vorhanden; `nil` lädt die Datei nur.
    ///   - deadline: Frist in Sekunden.
    ///   - control: Fortschritt und Abbruch.
    /// - Throws: `CancellationError`, wenn der Nutzer abbricht; `StorageError.notLoaded` nach Ablauf der Frist; sonst Fehler des Dateisystems.
    func fetch(_ url: URL, to local: URL?, deadline: TimeInterval, control: TransferControl) throws
}

public extension FileBackend {
    /// Liest mehrere Dateien nacheinander – Ausgangsfassung für Zugriffe ohne gebündelte Koordination.
    ///
    /// - Parameters:
    ///   - urls: Dateien.
    ///   - deadline: Frist in Sekunden je Datei.
    /// - Returns: je Datei der Inhalt oder der Fehler, in der Reihenfolge der Dateien.
    func readAll(_ urls: [URL], deadline: TimeInterval) -> [Result<Data, Error>] {
        var results: [Result<Data, Error>] = []
        for url in urls {
            results.append(Result { try read(url, deadline: deadline) })
        }
        return results
    }
}

/// Einstellungen des Lesewegs je Gerät. Die Werte lassen sich im Betrieb ändern
/// (Abgleichprüfung, Einstellungen); alle Zugriffe sind gegeneinander gesichert.
public final class RefreshSettings: @unchecked Sendable {
    /// Sperre für die Werte.
    private let lock = NSLock()
    /// Stufe des Auffrischens.
    private var storedLevel: RefreshLevel
    /// Frist für das Auffrischen eines Ordners.
    private var storedDirectoryDeadline: TimeInterval
    /// Frist für das Laden einer Datei.
    private var storedFileDeadline: TimeInterval
    /// Höchstalter, bis zu dem ein aufgefrischter Ordner als aktuell gilt.
    private var storedMaxAge: TimeInterval
    /// Höchstalter in Sekunden für Unterordner, die gerade nicht gezeigt werden (Auffrischen reihum).
    private var storedRestAge: TimeInterval
    /// Zahl der Unterordner, die eine Prüfung in Abständen reihum auffrischt.
    private var storedRotation: Int

    /// Legt Einstellungen an.
    ///
    /// - Parameters:
    ///   - level: Stufe des Auffrischens; Ausgangswert ist die höchste (alle Wege zusammen).
    ///   - directoryDeadline: Frist für das Auffrischen eines Ordners in Sekunden.
    ///   - fileDeadline: Frist für das Laden einer Datei in Sekunden.
    ///   - maxAge: Höchstalter eines aufgefrischten Ordners in Sekunden.
    ///   - restAge: Höchstalter für Unterordner, die gerade nicht gezeigt werden, in Sekunden.
    ///   - rotation: Zahl der Unterordner, die eine Prüfung in Abständen reihum auffrischt.
    public init(
        level: RefreshLevel = .highest, directoryDeadline: TimeInterval = 5, fileDeadline: TimeInterval = 20,
        maxAge: TimeInterval = 2, restAge: TimeInterval = 30, rotation: Int = 8
    ) {
        storedRestAge = restAge
        storedRotation = rotation
        storedLevel = level
        storedDirectoryDeadline = directoryDeadline
        storedFileDeadline = fileDeadline
        storedMaxAge = maxAge
    }

    /// Stufe des Auffrischens.
    public var level: RefreshLevel {
        get { lock.withLock { storedLevel } }
        set { lock.withLock { storedLevel = newValue } }
    }

    /// Frist für das Auffrischen eines Ordners in Sekunden.
    public var directoryDeadline: TimeInterval {
        get { lock.withLock { storedDirectoryDeadline } }
        set { lock.withLock { storedDirectoryDeadline = newValue } }
    }

    /// Frist für das Laden einer Datei in Sekunden.
    public var fileDeadline: TimeInterval {
        get { lock.withLock { storedFileDeadline } }
        set { lock.withLock { storedFileDeadline = newValue } }
    }

    /// Höchstalter eines aufgefrischten Ordners in Sekunden.
    public var maxAge: TimeInterval {
        get { lock.withLock { storedMaxAge } }
        set { lock.withLock { storedMaxAge = newValue } }
    }

    /// Höchstalter in Sekunden für Unterordner, die gerade nicht gezeigt werden; sie werden reihum aufgefrischt.
    public var restAge: TimeInterval {
        get { lock.withLock { storedRestAge } }
        set { lock.withLock { storedRestAge = newValue } }
    }

    /// Zahl der Unterordner, die eine Prüfung in Abständen reihum auffrischt.
    public var rotation: Int {
        get { lock.withLock { storedRotation } }
        set { lock.withLock { storedRotation = newValue } }
    }
}
