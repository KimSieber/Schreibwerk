//
//  DiskBackend.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//  Geändert: 22.12.2026 (v0.5.2: laufende Zugriffe lassen sich abbrechen, SW-56)
//
//  Zweck: Zugriff auf das Dateisystem des Geräts über die Dateikoordination
//  des Systems, mit den Stufen des Auffrischens für Ordner bei einem
//  Dateianbieter:
//  1. koordinierter Lesezugriff auf den Ordner, darin Auflisten über die
//     Adresse mit Ressourcenwerten;
//  2. zusätzlich ein angemeldeter Beobachter auf dem Ordner (`FolderHints`)
//     – laut Apple der Hinweis an den Anbieter, dass die App den Ordner
//     zeigt;
//  3. zusätzlich ausdrückliches Anfordern für Ordner und Platzhalter;
//  4. zusätzlich den Zugriff auf den gewählten Ordner neu beginnen und die
//     Werte zugesagter Einträge abfragen.
//  Koordinierte Lesezugriffe haben eine Frist: Antwortet der Anbieter nicht
//  (kein Netz, abgemeldet), endet der Zugriff mit „noch nicht geladen“.
//
//  Abgrenzung: Regeln des Lesewegs → FileAccess; Nachbildung für Tests →
//  ProviderDouble.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Verzeichnis der laufenden koordinierten Zugriffe.
///
/// Läuft im Hintergrund die Frist des Systems ab, darf kein Zugriff mehr offen sein: Das System beendet eine App,
/// die es mitten in einem koordinierten Zugriff anhält (SW-56). `cancelAll` bricht ab, was noch wartet; ein schon
/// begonnenes Lesen oder Schreiben läuft zu Ende.
public final class ActiveCoordinations: @unchecked Sendable {
    /// Verzeichnis der App.
    public static let shared = ActiveCoordinations()

    /// Sperre für das Verzeichnis.
    private let lock = NSLock()
    /// Koordinatoren der laufenden Zugriffe.
    private var coordinators: [ObjectIdentifier: NSFileCoordinator] = [:]
    /// Laufende Übertragungen großer Dateien; ihr Kopieren endet beim Abbrechen nach dem laufenden Stück.
    private var transfers: [ObjectIdentifier: TransferControl] = [:]

    /// Legt ein leeres Verzeichnis an.
    public init() {}

    /// Zahl der laufenden Zugriffe.
    public var count: Int {
        lock.withLock { coordinators.count }
    }

    /// Nimmt einen Zugriff auf.
    ///
    /// - Parameters:
    ///   - coordinator: Koordinator des Zugriffs.
    ///   - transfer: Steuerung, wenn eine große Datei übertragen wird.
    func begin(_ coordinator: NSFileCoordinator, transfer: TransferControl? = nil) {
        lock.withLock {
            coordinators[ObjectIdentifier(coordinator)] = coordinator
            transfers[ObjectIdentifier(coordinator)] = transfer
        }
    }

    /// Streicht einen beendeten Zugriff.
    ///
    /// - Parameter coordinator: Koordinator des Zugriffs.
    func end(_ coordinator: NSFileCoordinator) {
        lock.withLock {
            coordinators[ObjectIdentifier(coordinator)] = nil
            transfers[ObjectIdentifier(coordinator)] = nil
        }
    }

    /// Bricht alle laufenden Zugriffe ab; wer wartet, bekommt „noch nicht geladen“ und versucht es später erneut.
    public func cancelAll() {
        let (running, copying) = lock.withLock { (Array(coordinators.values), Array(transfers.values)) }
        copying.forEach { $0.interrupt() }
        running.forEach { $0.cancel() }
    }
}

/// Zugriff auf das Dateisystem des Geräts.
public struct DiskBackend: FileBackend {
    /// Angemeldete Beobachter der Ordner (Stufe 2).
    public let hints: FolderHints
    /// Beginnt den Zugriff auf den gewählten Ordner neu (Stufe 4); `nil`, wenn es keinen gewählten Ordner gibt.
    private let reopen: (@Sendable () -> Void)?
    /// Verzeichnis der laufenden Zugriffe.
    private let active: ActiveCoordinations

    /// Legt den Zugriff an.
    ///
    /// - Parameters:
    ///   - hints: angemeldete Beobachter der Ordner.
    ///   - active: Verzeichnis der laufenden Zugriffe; im Hintergrund lassen sie sich darüber abbrechen.
    ///   - reopen: beginnt den Zugriff auf den gewählten Ordner neu.
    public init(hints: FolderHints = .shared, active: ActiveCoordinations = .shared, reopen: (@Sendable () -> Void)? = nil) {
        self.hints = hints
        self.active = active
        self.reopen = reopen
    }

    /// Ressourcenwerte, die beim Auflisten mit angefordert werden.
    static let listedKeys: [URLResourceKey] = [.isDirectoryKey, .contentModificationDateKey, .fileSizeKey]

    /// Ergebnis eines Zugriffs mit Frist.
    enum Timed<T: Sendable>: Sendable {
        /// Der Zugriff ist in der Frist beendet.
        case finished(Result<T, Error>)
        /// Die Frist ist abgelaufen.
        case timedOut
    }

    /// Ablage für das Ergebnis eines Zugriffs, der auf einem anderen Thread läuft.
    private final class Box<T: Sendable>: @unchecked Sendable {
        /// Sperre für das Ergebnis.
        private let lock = NSLock()
        /// Ergebnis, sobald es vorliegt.
        private var value: Result<T, Error>?

        /// Legt das Ergebnis ab.
        ///
        /// - Parameter result: Ergebnis des Zugriffs.
        func set(_ result: Result<T, Error>) {
            lock.withLock { value = result }
        }

        /// Liest das Ergebnis.
        ///
        /// - Returns: Ergebnis oder `nil`, solange keines vorliegt.
        func get() -> Result<T, Error>? {
            lock.withLock { value }
        }
    }

    /// Hülle, die den Koordinator an einen anderen Thread reicht.
    private struct Carrier: @unchecked Sendable {
        /// Koordinator des Zugriffs.
        let coordinator: NSFileCoordinator
    }

    /// Startet einen Zugriff auf einem eigenen Thread.
    ///
    /// Nicht aus dem gemeinsamen Vorrat des Systems: Warten dort schon viele Aufgaben auf Dateien, bekommt der Zugriff
    /// keinen Thread, läuft ungestartet in seine Frist und hält damit alle anderen auf.
    ///
    /// - Parameter work: Zugriff.
    private static func onOwnThread(_ work: @escaping @Sendable () -> Void) {
        let thread = Thread {
            autoreleasepool { work() }
        }
        thread.name = "Schreibwerk.Ablage"
        thread.qualityOfService = .userInitiated
        thread.start()
    }

    /// Führt einen koordinierten Lesezugriff mit Frist aus.
    ///
    /// Verarbeitung: Der Zugriff läuft auf einem eigenen Thread. Läuft die
    /// Frist ab, wird er abgebrochen; sein Ergebnis zählt dann nicht mehr.
    ///
    /// - Parameters:
    ///   - url: Datei oder Ordner.
    ///   - presenter: Beobachter, in dessen Namen gelesen wird, oder `nil`.
    ///   - active: Verzeichnis der laufenden Zugriffe.
    ///   - deadline: Frist in Sekunden.
    ///   - transfer: Steuerung, wenn eine große Datei übertragen wird; ein Abbruch durch den Nutzer beendet auch das Warten.
    ///   - body: Zugriff auf die vom System freigegebene Adresse.
    /// - Returns: Ergebnis des Zugriffs oder der Ablauf der Frist.
    static func coordinatedRead<T: Sendable>(
        _ url: URL, presenter: NSFilePresenter? = nil, active: ActiveCoordinations = .shared, deadline: TimeInterval,
        transfer: TransferControl? = nil,
        _ body: @escaping @Sendable (URL) throws -> T
    ) -> Timed<T> {
        let carrier = Carrier(coordinator: NSFileCoordinator(filePresenter: presenter))
        let box = Box<T>()
        let done = DispatchSemaphore(value: 0)
        active.begin(carrier.coordinator, transfer: transfer)
        defer { active.end(carrier.coordinator) }
        transfer?.onStop { carrier.coordinator.cancel() }
        defer { transfer?.onStop(nil) }
        Self.onOwnThread {
            var coordinationError: NSError?
            carrier.coordinator.coordinate(readingItemAt: url, options: [], error: &coordinationError) { granted in
                box.set(Result { try body(granted) })
            }
            if box.get() == nil {
                box.set(.failure(coordinationError ?? StorageError.unreadable(url.lastPathComponent)))
            }
            done.signal()
        }
        guard done.wait(timeout: .now() + deadline) == .success, let result = box.get() else {
            carrier.coordinator.cancel()
            return .timedOut
        }
        return .finished(result)
    }

    /// Führt einen koordinierten Schreibzugriff aus.
    ///
    /// - Parameters:
    ///   - url: Datei oder Ordner.
    ///   - options: Art des Schreibens.
    ///   - active: Verzeichnis der laufenden Zugriffe.
    ///   - body: Zugriff auf die vom System freigegebene Adresse.
    /// - Throws: Fehler der Koordination oder des Zugriffs.
    static func coordinatedWrite(
        _ url: URL, options: NSFileCoordinator.WritingOptions, active: ActiveCoordinations = .shared, _ body: (URL) throws -> Void
    ) throws {
        var outcome: Result<Void, Error>?
        var coordinationError: NSError?
        let coordinator = NSFileCoordinator(filePresenter: nil)
        active.begin(coordinator)
        defer { active.end(coordinator) }
        coordinator.coordinate(writingItemAt: url, options: options, error: &coordinationError) { granted in
            outcome = Result { try body(granted) }
        }
        guard let outcome else {
            if let coordinationError, isCancelled(coordinationError) {
                throw StorageError.notLoaded(url.lastPathComponent)
            }
            throw coordinationError ?? StorageError.unreadable(url.lastPathComponent)
        }
        try outcome.get()
    }

    /// `true`, wenn der Fehler bedeutet, dass die Datei oder der Ordner nicht da ist.
    ///
    /// - Parameter error: Fehler des Dateisystems.
    /// - Returns: `true` für „nicht vorhanden“.
    static func isMissing(_ error: Error) -> Bool {
        let cocoa = error as NSError
        if cocoa.domain == NSCocoaErrorDomain {
            return cocoa.code == NSFileReadNoSuchFileError || cocoa.code == NSFileNoSuchFileError
        }
        return cocoa.domain == NSPOSIXErrorDomain && cocoa.code == Int(ENOENT)
    }

    /// `true`, wenn der Zugriff abgebrochen wurde (`ActiveCoordinations.cancelAll`).
    ///
    /// - Parameter error: Fehler der Koordination.
    /// - Returns: `true` für „vom Aufrufer abgebrochen“.
    static func isCancelled(_ error: Error) -> Bool {
        let cocoa = error as NSError
        return cocoa.domain == NSCocoaErrorDomain && cocoa.code == NSUserCancelledError
    }

    /// `true`, wenn der Inhalt der Datei noch nicht auf dem Gerät liegt.
    ///
    /// - Parameter path: Pfad der Datei.
    /// - Returns: `true` für einen Platzhalter des Dateianbieters.
    static func isDataless(_ path: String) -> Bool {
        var info = stat()
        guard lstat(path, &info) == 0 else {
            return false
        }
        // SF_DATALESS: Kennzeichen des Systems für Dateien ohne lokalen Inhalt.
        return info.st_flags & 0x4000_0000 != 0
    }

    /// Listet die Einträge eines Ordners, wie das Gerät sie gerade sieht – ohne Auffrischen.
    ///
    /// - Parameter directory: Ordner.
    /// - Returns: Einträge nach Namen sortiert, ohne versteckte; `nil`, wenn der Ordner am Gerät fehlt.
    public func entries(in directory: URL) -> [FileEntry]? {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else {
            return nil
        }
        return names.filter { !$0.hasPrefix(".") }.sorted().compactMap { entry(directory.appendingPathComponent($0)) }
    }

    /// Beschreibt eine Datei oder einen Ordner, wie das Gerät sie gerade sieht – ohne Auffrischen.
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Returns: Eintrag oder `nil`, wenn am Gerät nichts liegt.
    public func entry(_ url: URL) -> FileEntry? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            return nil
        }
        let isDirectory = attributes[.type] as? FileAttributeType == .typeDirectory
        return FileEntry(
            name: url.lastPathComponent, isDirectory: isDirectory, stamp: isDirectory ? nil : FileAccess.stamp(from: attributes),
            isPlaceholder: !isDirectory && Self.isDataless(url.path)
        )
    }

    /// Fordert das Auffrischen eines Ordners an.
    ///
    /// - Parameters:
    ///   - directory: Ordner.
    ///   - level: Stufe des Auffrischens.
    ///   - deadline: Frist in Sekunden.
    /// - Returns: `.done`, wenn der Ordner danach als aktuell gelten darf; `.pending`, wenn das Auffrischen ausblieb oder die Frist überschritt.
    public func refresh(_ directory: URL, level: RefreshLevel, deadline: TimeInterval) -> RefreshOutcome {
        guard level >= .coordinated else {
            return .done
        }
        if level >= .reopened {
            reopen?()
        }
        let presenter = level >= .presented ? hints.present(directory) : nil
        let requests = level >= .requested
        let promised = level >= .reopened
        let outcome = Self.coordinatedRead(directory, presenter: presenter, active: active, deadline: deadline) { granted -> Bool in
            let manager = FileManager.default
            if requests {
                try? manager.startDownloadingUbiquitousItem(at: granted)
            }
            let listed = try manager.contentsOfDirectory(at: granted, includingPropertiesForKeys: Self.listedKeys, options: [])
            for item in listed {
                if requests, Self.isDataless(item.path) {
                    try? manager.startDownloadingUbiquitousItem(at: item)
                }
                if promised {
                    _ = try? (item as NSURL).promisedItemResourceValues(forKeys: Self.listedKeys)
                }
            }
            return true
        }
        switch outcome {
        case .timedOut:
            return .pending("Frist überschritten")
        case .finished(.failure(let error)) where !Self.isMissing(error):
            return .pending(String(describing: error))
        case .finished:
            return .done
        }
    }

    /// Liest eine Datei koordiniert; ein Platzhalter wird dabei geladen.
    ///
    /// - Parameters:
    ///   - url: Datei.
    ///   - deadline: Frist in Sekunden.
    /// - Returns: Inhalt der Datei.
    /// - Throws: `StorageError.notFound`, wenn die Datei fehlt; `StorageError.notLoaded`, wenn sie innerhalb der Frist nicht geladen ist; sonst Fehler des Dateisystems.
    public func read(_ url: URL, deadline: TimeInterval) throws -> Data {
        switch Self.coordinatedRead(url, active: active, deadline: deadline, { try Data(contentsOf: $0) }) {
        case .timedOut:
            throw StorageError.notLoaded(url.lastPathComponent)
        case .finished(.success(let data)):
            return data
        case .finished(.failure(let error)):
            if Self.isMissing(error) {
                throw StorageError.notFound(url.lastPathComponent)
            }
            if Self.isCancelled(error) || Self.isDataless(url.path) {
                throw StorageError.notLoaded(url.lastPathComponent)
            }
            throw error
        }
    }

    /// Liest mehrere Dateien koordiniert in einem Zug.
    ///
    /// Verarbeitung: Die Koordination wird für alle Dateien gemeinsam
    /// vorbereitet; danach kostet der Zugriff auf die einzelne Datei kaum
    /// noch etwas. Bei vielen kleinen Dateien (Angaben zu den Kacheln einer
    /// Fläche) ist das um ein Mehrfaches schneller als einzelne Zugriffe.
    /// Läuft die Frist ab, gilt keine der Dateien als geladen.
    ///
    /// - Parameters:
    ///   - urls: Dateien.
    ///   - deadline: Frist in Sekunden für den ganzen Zug.
    /// - Returns: je Datei der Inhalt oder der Fehler wie bei `read(_:deadline:)`, in der Reihenfolge der Dateien.
    public func readAll(_ urls: [URL], deadline: TimeInterval) -> [Result<Data, Error>] {
        let carrier = Carrier(coordinator: NSFileCoordinator(filePresenter: nil))
        let box = Box<[Result<Data, Error>]>()
        let done = DispatchSemaphore(value: 0)
        active.begin(carrier.coordinator)
        defer { active.end(carrier.coordinator) }
        Self.onOwnThread {
            var preparationError: NSError?
            carrier.coordinator.prepare(
                forReadingItemsAt: urls, options: [], writingItemsAt: [], options: [], error: &preparationError
            ) { finish in
                var results: [Result<Data, Error>] = []
                for url in urls {
                    results.append(Self.readPrepared(url, with: carrier.coordinator))
                }
                box.set(.success(results))
                finish()
            }
            if box.get() == nil {
                box.set(.failure(preparationError ?? StorageError.unreadable("")))
            }
            done.signal()
        }
        guard done.wait(timeout: .now() + deadline) == .success, let outcome = box.get() else {
            carrier.coordinator.cancel()
            return Array(repeating: .failure(StorageError.notLoaded("")), count: urls.count)
        }
        switch outcome {
        case .success(let results):
            return results
        case .failure(let error):
            return Array(repeating: .failure(Self.isCancelled(error) ? StorageError.notLoaded("") : error), count: urls.count)
        }
    }

    /// Liest eine Datei innerhalb einer vorbereiteten Koordination.
    ///
    /// - Parameters:
    ///   - url: Datei.
    ///   - coordinator: Koordinator, der den Zug vorbereitet hat.
    /// - Returns: Inhalt oder der Fehler wie bei `read(_:deadline:)`.
    private static func readPrepared(_ url: URL, with coordinator: NSFileCoordinator) -> Result<Data, Error> {
        var coordinationError: NSError?
        var result: Result<Data, Error>?
        coordinator.coordinate(readingItemAt: url, options: [], error: &coordinationError) { granted in
            result = Result { try Data(contentsOf: granted) }
        }
        switch result ?? .failure(coordinationError ?? StorageError.unreadable(url.lastPathComponent)) {
        case .success(let data):
            return .success(data)
        case .failure(let error):
            if isMissing(error) {
                return .failure(StorageError.notFound(url.lastPathComponent))
            }
            if isCancelled(error) || isDataless(url.path) {
                return .failure(StorageError.notLoaded(url.lastPathComponent))
            }
            return .failure(error)
        }
    }

    /// Schreibt eine Datei koordiniert und in einem Zug.
    ///
    /// - Parameters:
    ///   - data: Inhalt.
    ///   - url: Datei.
    /// - Throws: Fehler des Dateisystems.
    public func write(_ data: Data, to url: URL) throws {
        try Self.coordinatedWrite(url, options: .forReplacing, active: active) { granted in
            try data.write(to: granted, options: .atomic)
        }
    }

    /// Legt einen Ordner samt fehlender Elternordner an.
    ///
    /// - Parameter url: Ordner.
    /// - Throws: Fehler des Dateisystems.
    public func createDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    /// Löscht eine Datei oder einen Ordner samt Inhalt.
    ///
    /// - Parameter url: Datei oder Ordner.
    /// - Throws: Fehler des Dateisystems.
    public func remove(_ url: URL) throws {
        try Self.coordinatedWrite(url, options: .forDeleting, active: active) { granted in
            try FileManager.default.removeItem(at: granted)
        }
    }

    /// Kopiert eine Datei oder einen Ordner samt Inhalt.
    ///
    /// - Parameters:
    ///   - source: Quelle.
    ///   - destination: Ziel; darf noch nicht vorhanden sein.
    /// - Throws: Fehler des Dateisystems.
    public func copy(from source: URL, to destination: URL) throws {
        try copy(from: source, to: destination) { try FileManager.default.copyItem(at: $0, to: destination) }
    }

    /// Kopiert eine Datei oder einen Ordner ganz oder gar nicht (SW-76).
    ///
    /// Kopiert wird zuerst in einen Zwischenordner des Systems auf demselben Datenträger – außerhalb der Ablage –
    /// und von dort an das Ziel verschoben. Bricht das Kopieren ab, auch weil die App beendet wird, steht am Ziel
    /// nichts Halbes. Gibt es keinen Zwischenordner oder gelingt das Verschieben nicht, wird unmittelbar kopiert;
    /// scheitert das, wird der unfertige Rest am Ziel wieder entfernt.
    ///
    /// - Parameters:
    ///   - source: Quelle.
    ///   - destination: Ziel; darf noch nicht vorhanden sein.
    /// - Throws: Fehler des Dateisystems.
    public func copyWhole(from source: URL, to destination: URL) throws {
        try copy(from: source, to: destination) { try Self.copyWhole(from: $0, to: destination, staging: Self.stagingDirectory(for: destination)) }
    }

    /// Führt eine Kopie unter koordiniertem Lesen der Quelle aus.
    ///
    /// - Parameters:
    ///   - source: Quelle.
    ///   - destination: Ziel (für die Meldung).
    ///   - work: Kopie; bekommt die Quelle, wie die Koordination sie nennt.
    /// - Throws: `StorageError.notLoaded`, wenn die Quelle nicht rechtzeitig bereitsteht; sonst Fehler des Dateisystems.
    private func copy(from source: URL, to destination: URL, _ work: @escaping @Sendable (URL) throws -> Void) throws {
        let result = Self.coordinatedRead(source, active: active, deadline: 120) { granted in
            try work(granted)
            return true
        }
        guard case .finished(let outcome) = result else {
            throw StorageError.notLoaded(source.lastPathComponent)
        }
        if case .failure(let error) = outcome, Self.isCancelled(error) {
            throw StorageError.notLoaded(source.lastPathComponent)
        }
        _ = try outcome.get()
    }

    /// Zwischenordner des Systems für eine Kopie an ein Ziel: auf demselben Datenträger, außerhalb der Ablage.
    ///
    /// - Parameter destination: Ziel der Kopie.
    /// - Returns: neu angelegter Ordner oder `nil`, wenn das System keinen bereitstellt.
    static func stagingDirectory(for destination: URL) -> URL? {
        try? FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: destination, create: true)
    }

    /// Kopiert ganz oder gar nicht: über den Zwischenordner, sonst unmittelbar mit Aufräumen nach einem Fehlschlag.
    ///
    /// - Parameters:
    ///   - source: Quelle.
    ///   - destination: Ziel; darf noch nicht vorhanden sein.
    ///   - staging: Zwischenordner oder `nil`; er wird am Ende entfernt.
    /// - Throws: Fehler des Dateisystems.
    static func copyWhole(from source: URL, to destination: URL, staging: URL?) throws {
        let manager = FileManager.default
        defer {
            if let staging {
                try? manager.removeItem(at: staging)
            }
        }
        guard !manager.fileExists(atPath: destination.path) else {
            // Ein vorhandenes Ziel bleibt, wie es ist; den Fehler meldet das Dateisystem.
            try manager.copyItem(at: source, to: destination)
            return
        }
        if let staging {
            let staged = staging.appendingPathComponent(destination.lastPathComponent)
            try manager.copyItem(at: source, to: staged)
            if (try? manager.moveItem(at: staged, to: destination)) != nil {
                return
            }
        }
        do {
            try manager.copyItem(at: source, to: destination)
        } catch {
            try? manager.removeItem(at: destination)
            throw error
        }
    }

    /// Holt eine große Datei als Datei: als Klon, wenn beide auf demselben Datenträger liegen, sonst Stück für Stück.
    ///
    /// - Parameters:
    ///   - url: Datei.
    ///   - local: Ziel auf dem Gerät; `nil` lädt die Datei nur.
    ///   - deadline: Frist in Sekunden.
    ///   - control: Fortschritt und Abbruch.
    /// - Throws: `CancellationError`, wenn der Nutzer abbricht; `StorageError`; sonst Fehler des Dateisystems.
    public func fetch(_ url: URL, to local: URL?, deadline: TimeInterval, control: TransferControl) throws {
        let result = Self.coordinatedRead(url, active: active, deadline: deadline, transfer: control) { granted -> Bool in
            if let local {
                try control.copy(from: granted, to: local)
            }
            return true
        }
        switch result {
        case .timedOut:
            control.interrupt()
            try control.check(url.lastPathComponent)
        case .finished(.success):
            break
        case .finished(.failure(let error)):
            try control.check(url.lastPathComponent)
            if Self.isMissing(error) {
                throw StorageError.notFound(url.lastPathComponent)
            }
            if Self.isCancelled(error) || Self.isDataless(url.path) {
                throw StorageError.notLoaded(url.lastPathComponent)
            }
            throw error
        }
    }

    /// Setzt den Änderungszeitpunkt einer Datei.
    ///
    /// - Parameters:
    ///   - date: neuer Zeitpunkt.
    ///   - url: Datei.
    /// - Throws: Fehler des Dateisystems.
    public func setModificationDate(_ date: Date, of url: URL) throws {
        try Self.coordinatedWrite(url, options: .contentIndependentMetadataOnly, active: active) { granted in
            try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: granted.path)
        }
    }
}

/// Angemeldete Beobachter für Ordner der Ablage (Stufe 2 des Auffrischens).
///
/// Ein Beobachter auf einem Ordner sagt dem System, dass die App diesen
/// Ordner zeigt; ein Dateianbieter bekommt das gemeldet und kann seinen
/// Stand auffrischen. Gehalten werden höchstens `limit` Beobachter; der am
/// längsten nicht gebrauchte geht zuerst. Im Hintergrund werden alle
/// abgemeldet (Vorgabe des Systems), im Vordergrund wieder angemeldet –
/// das wiederholt den Hinweis an den Anbieter.
public final class FolderHints: @unchecked Sendable {
    /// Gemeinsame Beobachter der App.
    public static let shared = FolderHints()

    /// Beobachter eines Ordners.
    final class Presenter: NSObject, NSFilePresenter, @unchecked Sendable {
        let presentedItemURL: URL?
        let presentedItemOperationQueue: OperationQueue
        /// Meldet eine Änderung im Ordner.
        private let onChange: @Sendable (URL) -> Void

        /// Legt den Beobachter an.
        ///
        /// - Parameters:
        ///   - directory: beobachteter Ordner.
        ///   - queue: Warteschlange für die Meldungen des Systems.
        ///   - onChange: wird bei einer Änderung im Ordner aufgerufen.
        init(directory: URL, queue: OperationQueue, onChange: @escaping @Sendable (URL) -> Void) {
            presentedItemURL = directory
            presentedItemOperationQueue = queue
            self.onChange = onChange
            super.init()
        }

        /// Der Ordner selbst hat sich geändert.
        func presentedItemDidChange() {
            presentedItemURL.map(onChange)
        }

        /// Ein Eintrag des Ordners hat sich geändert.
        ///
        /// - Parameter url: geänderter Eintrag.
        func presentedSubitemDidChange(at url: URL) {
            presentedItemURL.map(onChange)
        }

        /// Ein Eintrag ist im Ordner erschienen.
        ///
        /// - Parameter url: neuer Eintrag.
        func presentedSubitemDidAppear(at url: URL) {
            presentedItemURL.map(onChange)
        }
    }

    /// Höchstzahl gleichzeitig angemeldeter Beobachter.
    public let limit: Int
    /// Sperre für die Liste.
    private let lock = NSLock()
    /// Beobachter nach Pfad des Ordners.
    private var presenters: [String: Presenter] = [:]
    /// Pfade in der Reihenfolge des letzten Gebrauchs (ältester zuerst).
    private var order: [String] = []
    /// `true`, solange die Beobachter abgemeldet sind (App im Hintergrund).
    private var isSuspended = false
    /// Empfänger der Meldungen über Änderungen.
    private var listeners: [UUID: @Sendable (URL) -> Void] = [:]
    /// Warteschlange für die Meldungen des Systems.
    private let queue: OperationQueue

    /// Legt die Liste der Beobachter an.
    ///
    /// - Parameter limit: Höchstzahl gleichzeitig angemeldeter Beobachter.
    public init(limit: Int = 48) {
        self.limit = limit
        queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .utility
    }

    deinit {
        presenters.values.forEach(NSFileCoordinator.removeFilePresenter)
    }

    /// Zahl der gehaltenen Beobachter.
    public var count: Int {
        lock.withLock { presenters.count }
    }

    /// Meldet einen Empfänger für Änderungen an.
    ///
    /// - Parameter listener: wird mit dem Ordner aufgerufen, in dem sich etwas geändert hat.
    /// - Returns: Kennung zum Abmelden.
    @discardableResult
    public func addListener(_ listener: @escaping @Sendable (URL) -> Void) -> UUID {
        let id = UUID()
        lock.withLock { listeners[id] = listener }
        return id
    }

    /// Meldet einen Empfänger ab.
    ///
    /// - Parameter id: Kennung aus `addListener`.
    public func removeListener(_ id: UUID) {
        lock.withLock { listeners[id] = nil }
    }

    /// Gibt eine Änderung an alle Empfänger weiter.
    ///
    /// - Parameter directory: Ordner, in dem sich etwas geändert hat.
    public func report(_ directory: URL) {
        let current = lock.withLock { Array(listeners.values) }
        current.forEach { $0(directory) }
    }

    /// Meldet einen Beobachter für den Ordner an oder nennt den vorhandenen.
    ///
    /// - Parameter directory: Ordner.
    /// - Returns: Beobachter des Ordners; `nil`, solange die App im Hintergrund ist.
    func present(_ directory: URL) -> NSFilePresenter? {
        let path = directory.standardizedFileURL.path
        var added: Presenter?
        var removed: Presenter?
        let result: Presenter? = lock.withLock {
            guard !isSuspended else {
                return nil
            }
            order.removeAll { $0 == path }
            order.append(path)
            if let known = presenters[path] {
                return known
            }
            let created = Presenter(directory: directory, queue: queue) { [weak self] in self?.report($0) }
            presenters[path] = created
            added = created
            if order.count > limit {
                removed = presenters.removeValue(forKey: order.removeFirst())
            }
            return created
        }
        removed.map(NSFileCoordinator.removeFilePresenter)
        added.map(NSFileCoordinator.addFilePresenter)
        return result
    }

    /// Meldet alle Beobachter ab (App geht in den Hintergrund).
    public func suspend() {
        let current: [Presenter] = lock.withLock {
            isSuspended = true
            return Array(presenters.values)
        }
        current.forEach(NSFileCoordinator.removeFilePresenter)
    }

    /// Meldet alle Beobachter wieder an (App kommt nach vorn); das wiederholt den Hinweis an den Anbieter.
    public func resume() {
        let current: [Presenter] = lock.withLock {
            guard isSuspended else {
                return []
            }
            isSuspended = false
            return Array(presenters.values)
        }
        current.forEach(NSFileCoordinator.addFilePresenter)
    }
}
