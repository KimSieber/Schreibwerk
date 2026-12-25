//
//  StorageLocation.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.1: Oberflächentests beginnen auch ohne
//  gewählten Ordner)
//  Geändert: 21.12.2026 (SW-10: Wert `demo` des Startarguments beschrieben)
//  Geändert: 17.12.2026 (v0.3.2: meldet, ob ein Dateianbieter beteiligt ist; Ordner neu öffnen)
//  Geändert: 25.12.2026 (v0.6.1: Lesezeichen anlegen und merken getrennt, SW-76;
//  höchstens ein offener Zugriff auf einen gewählten Ordner, SW-79;
//  Startargumente nur noch über `TestArguments`, SW-82)
//
//  Zweck: Bestimmt den Ordner der Ablage beim Start.
//  - Ohne eigene Wahl ist es der Dokumentenordner der App (in der
//    Dateien-App sichtbar).
//  - Hat der Nutzer einen Ordner gewählt (auch bei einem Cloud-Anbieter),
//    wird er über ein gespeichertes Lesezeichen wiedergefunden; der
//    Zugriff bleibt offen, solange dieser Ordner die Ablage ist und dort
//    gearbeitet wird (`StorageAccess`) – nach einem Wechsel endet er.
//  - Ist der gewählte Ordner nicht erreichbar, wird das gemeldet und
//    nicht stillschweigend auf den lokalen Ordner gewechselt – sonst
//    sähe es aus, als wären die Notizen verschwunden.
//  - Oberflächentests bekommen über das Startargument `-UITestStorage`
//    einen eigenen Ordner im temporären Verzeichnis; mit `fresh` beginnen
//    auch die Einstellungen des Geräts im Ausgangszustand (Stiftleiste,
//    Seitenübersicht, Lupe, gewählter Ordner, Ordner für eigene Vorlagen).
//
//  Abhängigkeiten: Foundation, TestArguments.
//

import Foundation

/// Ordner der Ablage und seine Herkunft.
nonisolated struct StorageLocation: Equatable, Sendable {
    /// Herkunft des Ordners.
    enum Kind: Equatable, Sendable {
        /// Dokumentenordner der App.
        case appDocuments
        /// Vom Nutzer gewählter Ordner.
        case custom
        /// Ordner für Oberflächentests.
        case uiTest
    }

    /// Wurzelordner der Ablage.
    let root: URL
    /// Herkunft des Ordners.
    let kind: Kind
}

/// Ergebnis der Suche nach dem Ablageordner.
nonisolated enum StorageResolution: Equatable, Sendable {
    /// Ordner steht bereit.
    case ready(StorageLocation)
    /// Der gewählte Ordner ist nicht erreichbar.
    case unavailable
}

/// Hält den Zugriff auf den vom Nutzer gewählten Ablageordner (seit 0.6.1, SW-79).
///
/// Der Halter führt höchstens einen Zugriff. Wer einen anderen Ordner übernimmt, gibt den vorigen ab – er endet aber
/// erst, wenn auch niemand sonst ihn mehr hält: Der Dienst vor der Ablage (`LibraryService`) hält den Zugriff auf
/// seinen Ordner, solange es ihn gibt. So endet der Zugriff auf einen früher gewählten Ordner beim Wechsel, aber erst,
/// wenn dort keine Arbeit mehr läuft (ein geöffnetes Dokument speichert noch zu Ende).
///
/// Vorher kam mit jedem Ordnerwechsel, jedem Zurück zum Ordner der App und jedem „Erneut versuchen“ ein weiterer
/// offener Zugriff hinzu, der bis zum Ende der App bestand.
nonisolated final class StorageAccess: @unchecked Sendable {
    /// Ein offener Zugriff auf einen Ordner; er endet, sobald niemand ihn mehr hält.
    final class Lease: @unchecked Sendable {
        /// Ordner, auf den der Zugriff offen ist.
        let folder: URL
        /// Gibt den Zugriff ab.
        private let stop: @Sendable (URL) -> Void

        /// Übernimmt einen schon geöffneten Zugriff.
        ///
        /// - Parameters:
        ///   - folder: Ordner, auf den der Zugriff offen ist.
        ///   - stop: gibt den Zugriff ab.
        init(folder: URL, stop: @escaping @Sendable (URL) -> Void) {
            self.folder = folder
            self.stop = stop
        }

        deinit {
            stop(folder)
        }
    }

    /// Zugriff der App.
    static let shared = StorageAccess(start: StorageAccess.systemStart, stop: StorageAccess.systemStop)

    /// Sperre für den Zugriff.
    private let lock = NSLock()
    /// Zugriff auf den Ordner, der gerade die Ablage ist.
    private var held: Lease?
    /// Öffnet den Zugriff; `false`, wenn das System keinen gewährt hat.
    private let start: @Sendable (URL) -> Bool
    /// Gibt einen geöffneten Zugriff ab.
    private let stop: @Sendable (URL) -> Void

    /// Legt den Halter an.
    ///
    /// - Parameters:
    ///   - start: öffnet den Zugriff auf einen Ordner; für Tests austauschbar.
    ///   - stop: gibt den Zugriff auf einen Ordner ab.
    init(start: @escaping @Sendable (URL) -> Bool, stop: @escaping @Sendable (URL) -> Void) {
        self.start = start
        self.stop = stop
    }

    /// Zugriff auf den Ordner, der gerade die Ablage ist; wer auf dem Ordner arbeitet, hält ihn fest.
    var lease: Lease? {
        lock.withLock { held }
    }

    /// Ordner, auf den der Halter gerade einen Zugriff führt.
    var folder: URL? {
        lease?.folder
    }

    /// Übernimmt einen Ordner: Der Zugriff auf diesen beginnt, der Halter gibt den auf den vorigen ab.
    ///
    /// Derselbe Ordner noch einmal ändert nichts – es kommt kein zweiter Zugriff hinzu.
    ///
    /// - Parameter url: Ordner; `nil` gibt nur den Zugriff ab, den der Halter führt.
    func hold(_ url: URL?) {
        let previous: Lease? = lock.withLock {
            guard held?.folder != url else {
                return nil
            }
            let replaced = held
            held = nil
            if let url, start(url) {
                held = Lease(folder: url, stop: stop)
            }
            return replaced
        }
        // Der vorige Zugriff wird erst hier losgelassen: außerhalb der Sperre und nachdem der neue begonnen hat.
        withExtendedLifetime(previous) {}
    }

    /// Öffnet den Zugriff des Systems auf einen Ordner außerhalb des Bereichs der App.
    ///
    /// - Parameter url: Ordner.
    /// - Returns: `true`, wenn das System einen Zugriff gewährt hat, der wieder abzugeben ist.
    static func systemStart(_ url: URL) -> Bool {
        url.startAccessingSecurityScopedResource()
    }

    /// Gibt den Zugriff des Systems auf einen Ordner ab.
    ///
    /// - Parameter url: Ordner.
    static func systemStop(_ url: URL) {
        url.stopAccessingSecurityScopedResource()
    }
}

/// Bestimmt und merkt den Ablageordner.
nonisolated enum StorageLocationResolver {
    /// Schlüssel des gespeicherten Lesezeichens in den Einstellungen.
    static let bookmarkKey = "storage.bookmark"
    /// Startargument für Oberflächentests; der folgende Wert ist `fresh` (leerer Ordner), `keep`
    /// oder `demo` (leerer Ordner mit Vorführinhalten, siehe `DemoContent`; nur in Debug-Bauten).
    static let uiTestArgument = "-UITestStorage"

    /// Bestimmt den Ablageordner.
    ///
    /// - Parameters:
    ///   - arguments: Startargumente der App, soweit sie wirken dürfen – außerhalb von Debug-Bauten keine (SW-82).
    ///   - defaults: Einstellungen mit dem Lesezeichen.
    ///   - access: Halter des Zugriffs auf einen gewählten Ordner.
    /// - Returns: bereitstehender Ordner oder die Meldung, dass der gewählte Ordner fehlt.
    static func resolve(arguments: TestArguments, defaults: UserDefaults, access: StorageAccess = .shared) -> StorageResolution {
        if arguments.contains(uiTestArgument) {
            let mode = arguments.value(of: uiTestArgument) ?? "fresh"
            if mode != "keep" {
                defaults.removeObject(forKey: ToolboxStore.key)
                defaults.removeObject(forKey: ToolboxStore.shapeHintKey)
                defaults.removeObject(forKey: ToolboxStore.practiceKey)
                defaults.removeObject(forKey: InkGauge.key)
                defaults.removeObject(forKey: bookmarkKey)
                defaults.removeObject(forKey: AppModel.folderChosenKey)
                defaults.removeObject(forKey: PageOverview.stripKey)
                defaults.removeObject(forKey: AssignmentListView.groupingKey)
                defaults.removeObject(forKey: LensStore.widthKey)
                defaults.removeObject(forKey: ResumeStore.documentKey)
                defaults.removeObject(forKey: ResumeStore.sectionKey)
                defaults.removeObject(forKey: ScreenAwake.key)
                defaults.removeObject(forKey: HandGuard.key)
                defaults.removeObject(forKey: LibraryModel.rereadKey)
                defaults.removeObject(forKey: PDFLibrary.unfinishedKey)
                defaults.removeObject(forKey: UnfinishedExtract.key)
                defaults.removeObject(forKey: ShapeMemory.key)
                defaults.removeObject(forKey: SlipMemory.key)
                defaults.removeObject(forKey: SyncSetup.logKey)
                defaults.removeObject(forKey: SyncSetup.logUntilKey)
                defaults.removeObject(forKey: SyncSetup.retiredLevelKey)
                OwnTemplateFolder.clear(defaults: defaults)
            }
            return .ready(StorageLocation(root: uiTestDirectory(reset: mode != "keep"), kind: .uiTest))
        }
        guard let bookmark = defaults.data(forKey: bookmarkKey) else {
            return .ready(StorageLocation(root: documentsDirectory(), kind: .appDocuments))
        }
        guard let url = resolveBookmark(bookmark, defaults: defaults, access: access) else {
            return .unavailable
        }
        return .ready(StorageLocation(root: url, kind: .custom))
    }

    /// Findet den gewählten Ordner über sein Lesezeichen wieder und öffnet den Zugriff.
    ///
    /// Der Zugriff liegt beim Halter: Ein erneutes Auflösen („Erneut versuchen“) öffnet keinen weiteren. Ist der
    /// Ordner nicht erreichbar, wird der Zugriff wieder abgegeben; der nächste Versuch beginnt ihn neu.
    ///
    /// - Parameters:
    ///   - bookmark: gespeichertes Lesezeichen.
    ///   - defaults: Einstellungen; ein veraltetes Lesezeichen wird dort erneuert.
    ///   - access: Halter des Zugriffs.
    /// - Returns: Ordner oder `nil`, wenn er nicht (mehr) erreichbar ist.
    static func resolveBookmark(_ bookmark: Data, defaults: UserDefaults, access: StorageAccess = .shared) -> URL? {
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale) else {
            access.hold(nil)
            return nil
        }
        access.hold(url)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            access.hold(nil)
            return nil
        }
        if isStale, let fresh = try? url.bookmarkData() {
            defaults.set(fresh, forKey: bookmarkKey)
        }
        return url
    }

    /// Sperre und Zeitpunkt für `reopen`.
    private static let reopenState = ReopenState()

    /// Merkt, wann der Zugriff zuletzt neu begonnen wurde.
    private final class ReopenState: @unchecked Sendable {
        /// Sperre für den Zeitpunkt.
        private let lock = NSLock()
        /// Zeitpunkt des letzten Neubeginns.
        private var last = Date.distantPast

        /// Sagt, ob der Zugriff jetzt neu begonnen werden darf, und vermerkt es.
        ///
        /// - Parameters:
        ///   - now: aktueller Zeitpunkt.
        ///   - interval: Mindestabstand in Sekunden.
        /// - Returns: `true`, wenn der Mindestabstand verstrichen ist.
        func isDue(now: Date, interval: TimeInterval) -> Bool {
            lock.withLock {
                guard now.timeIntervalSince(last) >= interval else {
                    return false
                }
                last = now
                return true
            }
        }
    }

    /// Beginnt den Zugriff auf den gewählten Ordner neu: Das Lesezeichen wird erneut aufgelöst
    /// (Stufe 4 des Auffrischens – die erneute Wahl desselben Ordners hat im Test fehlende Einträge gebracht).
    ///
    /// Höchstens alle 30 Sekunden; dazwischen geschieht nichts.
    ///
    /// - Parameters:
    ///   - defaults: Einstellungen des Geräts.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: `true`, wenn das Lesezeichen neu aufgelöst wurde.
    @discardableResult
    static func reopen(defaults: UserDefaults = .standard, now: Date = Date()) -> Bool {
        guard reopenState.isDue(now: now, interval: 30), let bookmark = defaults.data(forKey: bookmarkKey) else {
            return false
        }
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale) else {
            return false
        }
        let started = url.startAccessingSecurityScopedResource()
        _ = try? url.checkResourceIsReachable()
        if started {
            // Der Zugriff aus dem Start der App bleibt offen; dieser zweite wird wieder abgegeben.
            url.stopAccessingSecurityScopedResource()
        }
        return true
    }

    /// Legt das Lesezeichen eines gewählten Ordners an, ohne es zu merken.
    ///
    /// Der Wechsel des Ablageordners merkt den neuen Ordner erst, wenn die Notizen vollständig dorthin kopiert sind
    /// (SW-76); bis dahin gilt beim nächsten Start der bisherige.
    ///
    /// - Parameter url: gewählter Ordner; der Zugriff darauf ist geöffnet.
    /// - Returns: Lesezeichen.
    /// - Throws: Fehler, wenn sich kein Lesezeichen anlegen lässt.
    static func bookmark(for url: URL) throws -> Data {
        try url.bookmarkData()
    }

    /// Merkt ein Lesezeichen als gewählten Ordner; er gilt ab dem nächsten Start.
    ///
    /// - Parameters:
    ///   - bookmark: Lesezeichen aus `bookmark(for:)`.
    ///   - defaults: Einstellungen, in denen das Lesezeichen abgelegt wird.
    static func remember(_ bookmark: Data, defaults: UserDefaults) {
        defaults.set(bookmark, forKey: bookmarkKey)
    }

    /// Vergisst den gewählten Ordner; danach gilt wieder der Dokumentenordner der App.
    ///
    /// Den Zugriff auf den bisherigen Ordner gibt der Halter ab (`StorageAccess.hold`); er endet, sobald dort keine
    /// Arbeit mehr läuft.
    ///
    /// - Parameter defaults: Einstellungen mit dem Lesezeichen.
    static func clearBookmark(defaults: UserDefaults) {
        defaults.removeObject(forKey: bookmarkKey)
    }

    /// Dokumentenordner der App.
    ///
    /// - Returns: Ordner, der in der Dateien-App unter „Schreibwerk“ erscheint.
    static func documentsDirectory() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    /// Ordner für Oberflächentests im temporären Verzeichnis.
    ///
    /// - Parameter reset: `true` leert den Ordner vorher.
    /// - Returns: vorhandener Ordner.
    static func uiTestDirectory(reset: Bool) -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("SchreibwerkUITest", isDirectory: true)
        if reset {
            try? FileManager.default.removeItem(at: url)
        }
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
