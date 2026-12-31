//
//  AppModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.1: Bereich und Sortierung bleiben beim
//  Ordnerwechsel stehen); 17.12.2026 (v0.3.2: Dateizugriff mit Leseweg
//  und Abgleichprotokoll je Gerät; v0.3.3: Vermerk gezeichneter Vorschaubilder)
//  Geändert: 19.12.2026 (v0.4.1: Ablage mit Vermerk entfernter Striche in einem Ordner des Geräts, SW-47)
//  Geändert: 22.12.2026 (v0.5.2: gewählter Bereich nach dem Start, „Bildschirm anlassen“, SW-56)
//  Geändert: 21.12.2026 (SW-10: Vorführinhalte für Bildschirmfotos, nur in Debug-Bauten)
//  Geändert: 25.12.2026 (v0.6.1: Ablage mit Zugang zu zurückgehaltener Handschrift, SW-74)
//
//  Zweck: Zustand der App als Ganzes – findet beim Start den Ordner der
//  Ablage, öffnet die Bibliothek und wechselt den Ordner, wenn der Nutzer
//  einen anderen wählt.
//
//  Ordnerwechsel: Die Notizen der bisherigen Ablage werden in den neuen
//  Ordner kopiert; was dort schon liegt, bleibt unberührt. So kommen die
//  Notizen eines Geräts in den gemeinsamen Ordner, ohne dass dort etwas
//  überschrieben wird, und die bisherige Ablage bleibt als Sicherung
//  bestehen.
//
//  Abhängigkeiten: Foundation, Observation, SchreibwerkKern,
//  StorageLocation, LibraryService, LibraryModel, LockModel, ErrorText;
//  in Debug-Bauten DemoContent.
//

import Foundation
import Observation
import SchreibwerkKern

/// Zustand der App.
@Observable
final class AppModel {
    /// Abschnitt des Starts.
    enum Phase: Equatable {
        /// Ablage wird gesucht und geladen.
        case loading
        /// Bibliothek steht bereit.
        case ready
        /// Der gewählte Ordner ist nicht erreichbar.
        case storageUnavailable
    }

    /// Abschnitt des Starts.
    private(set) var phase: Phase = .loading
    /// Ordner der Ablage, sobald er feststeht.
    private(set) var location: StorageLocation?
    /// Bibliothek, sobald sie geöffnet ist.
    private(set) var library: LibraryModel?
    /// Abgleichprotokoll und Abgleichprüfung der geöffneten Ablage.
    private(set) var sync: SyncProbeModel?
    /// Meldung nach einem Ordnerwechsel oder einem Fehler dabei.
    var notice: String?
    /// Führt den Zugriff auf einen gewählten Ablageordner; nach einem Wechsel endet der auf den vorigen.
    @ObservationIgnored private let access: StorageAccess
    /// `true`, solange ein Ordnerwechsel läuft; eine zweite Wahl beginnt nicht daneben.
    @ObservationIgnored private var isChangingFolder = false
    /// Zustand der App-Sperre auf diesem Gerät.
    let lock: LockModel
    /// Eigene Vorlagen von „Zeichnen lernen“: der Ordner dieses Geräts und sein Inhalt.
    let ownTemplates: OwnSketchModel
    /// Schreibt die täglichen Werte des Systems in das Abgleichprotokoll.
    private let metrics: MetricLog
    /// Einstellung „Bildschirm anlassen“ dieses Geräts.
    let awake: ScreenAwake

    /// Schlüssel der Einstellung „Es wurde schon einmal ein Ordner gewählt“.
    nonisolated static let folderChosenKey = "storage.folderChosen"

    /// Startargumente der App, soweit sie wirken dürfen (im Release-Bau keine).
    private let arguments: TestArguments
    /// Einstellungen mit dem Lesezeichen des gewählten Ordners.
    private let defaults: UserDefaults

    /// Legt den App-Zustand an.
    ///
    /// - Parameters:
    ///   - arguments: Startargumente, soweit sie wirken dürfen.
    ///   - defaults: Einstellungen.
    ///   - access: Halter des Zugriffs auf einen gewählten Ablageordner.
    init(arguments: TestArguments = .current, defaults: UserDefaults = .standard, access: StorageAccess = .shared) {
        self.arguments = arguments
        self.defaults = defaults
        self.access = access
        lock = LockModel(defaults: defaults, arguments: arguments)
        ownTemplates = OwnSketchModel(defaults: defaults)
        awake = ScreenAwake(defaults: defaults)
        metrics = MetricLog(defaults: defaults)
    }

    /// `true`, solange auf diesem Gerät noch nie ein eigener Ordner gewählt wurde;
    /// vor der ersten Wahl erklärt die App, wo Cloud-Anbieter eingeschaltet werden.
    var isFirstFolderChoice: Bool {
        !defaults.bool(forKey: Self.folderChosenKey) && defaults.data(forKey: StorageLocationResolver.bookmarkKey) == nil
    }

    /// Ordner des Geräts für den Vermerk, aus welchem Stand jedes Vorschaubild gezeichnet wurde (nicht in der Ablage).
    static var previewLedgerDirectory: URL {
        URL.applicationSupportDirectory.appendingPathComponent("Vorschaustand", isDirectory: true)
    }

    /// Ordner des Geräts für den Vermerk, welche Striche der Nutzer hier entfernt hat (nicht in der Ablage).
    static var removalLedgerDirectory: URL {
        URL.applicationSupportDirectory.appendingPathComponent("Entfernt", isDirectory: true)
    }

    /// Ordner des Geräts für eigene Handschrift, die zurückgehalten wird, solange die Einheit in der Ablage nicht lesbar ist (nicht in der Ablage).
    static var heldInkDirectory: URL {
        URL.applicationSupportDirectory.appendingPathComponent("Zurueckgehalten", isDirectory: true)
    }

    /// Sucht den Ablageordner und öffnet die Bibliothek.
    func start() async {
        switch StorageLocationResolver.resolve(arguments: arguments, defaults: defaults, access: access) {
        case .ready(let location):
            await open(location)
        case .unavailable:
            library = nil
            sync = nil
            location = nil
            phase = .storageUnavailable
        }
    }

    /// Öffnet die Bibliothek in einem Ordner.
    ///
    /// - Parameter location: Ordner der Ablage.
    private func open(_ location: StorageLocation) async {
        let files = SyncSetup.files(for: location, defaults: defaults, now: Date())
        let store = LibraryStore(
            root: location.root, files: files,
            previewLedger: PreviewLedger(directory: Self.previewLedgerDirectory),
            removalLedger: RemovalLedger(directory: Self.removalLedgerDirectory),
            heldInk: HeldInk(directory: Self.heldInkDirectory)
        )
        // Der Dienst hält den Zugriff auf einen gewählten Ordner fest, solange über ihn gearbeitet wird (SW-79).
        let service = LibraryService(store: store, lease: location.kind == .custom ? access.lease : nil)
        await service.cleanUpLog()
        RemovedPages.cleanUp()
        let model = LibraryModel(service: service, defaults: defaults)
        if let library {
            model.adoptViewState(of: library)
        } else if let section = model.resume.section {
            // Start der App: der zuletzt gewählte Bereich. Einen Ordner, den es nicht mehr gibt, ersetzt das Laden durch „Alle Notizen“.
            model.selectedSection = section
        }
        #if DEBUG
        if location.kind == .uiTest {
            notice = await DemoContent.fillIfRequested(arguments, service: model.service, defaults: defaults) ?? notice
        }
        #endif
        await model.reload()
        model.checkStorage()
        self.location = location
        library = model
        sync = files.log.map { SyncProbeModel(service: service, log: $0, isProviderInvolved: location.kind == .custom, defaults: defaults) }
        sync?.onLogEnabled = { [metrics] in
            metrics.writePast()
        }
        metrics.start(log: files.log)
        phase = .ready
    }

    /// Wechselt in einen vom Nutzer gewählten Ordner und nimmt die bisherigen Notizen mit.
    ///
    /// Reihenfolge (SW-76): Der Zugriff auf den gewählten Ordner wird geöffnet, die Notizen werden kopiert, und erst
    /// danach wird der Ordner gemerkt und geöffnet. Scheitert das Kopieren, bleibt der bisherige Ordner in Kraft –
    /// auch nach einem Neustart –, und die Meldung sagt es. Was schon im neuen Ordner liegt, bleibt dort; ein
    /// erneuter Versuch kopiert nur, was noch fehlt.
    ///
    /// - Parameter url: gewählter Ordner.
    func useFolder(_ url: URL) async {
        guard !isChangingFolder else {
            return
        }
        isChangingFolder = true
        defer { isChangingFolder = false }
        // Der Zugriff muss schon beim Kopieren bestehen; gemerkt wird der Ordner erst danach. Dieser Zugriff gilt nur
        // für den Versuch: Gelingt er, beginnt der Halter einen eigenen, und in jedem Fall wird dieser hier wieder abgegeben.
        let isScoped = StorageAccess.systemStart(url)
        defer {
            if isScoped {
                StorageAccess.systemStop(url)
            }
        }
        do {
            let bookmark = try StorageLocationResolver.bookmark(for: url)
            let target = LibraryStore(
                root: url, files: SyncSetup.files(for: StorageLocation(root: url, kind: .custom), defaults: defaults, now: Date())
            )
            var copied = 0
            if let current = library?.service, location?.root.standardizedFileURL != url.standardizedFileURL {
                copied = try await current.perform { try $0.copyLibrary(to: target, now: Date()) }
            }
            StorageLocationResolver.remember(bookmark, defaults: defaults)
            // Der Halter führt ab jetzt den Zugriff auf den neuen Ordner. Der auf den bisherigen endet, sobald dort
            // keine Arbeit mehr läuft: Der bisherige Dienst hält ihn, bis es ihn nicht mehr gibt (SW-79).
            access.hold(url)
            await open(StorageLocation(root: url, kind: .custom))
            defaults.set(true, forKey: Self.folderChosenKey)
            notice = copied > 0
                ? String(localized: "Der Ordner ist eingerichtet. Deine bisherigen Notizen wurden dorthin kopiert.")
                : String(localized: "Der Ordner ist eingerichtet.")
        } catch {
            let reason = ErrorText.message(for: error)
            notice = library == nil
                ? reason
                : String(localized: "Der Ordner wurde nicht eingerichtet; Schreibwerk arbeitet weiter mit dem bisherigen Ordner. Was schon kopiert ist, bleibt dort, ein erneuter Versuch setzt das Kopieren fort. Grund: \(reason)")
        }
    }

    /// Wechselt zurück in den Dokumentenordner der App; der Zugriff auf den bisher gewählten Ordner endet, sobald
    /// dort keine Arbeit mehr läuft.
    func useAppDocuments() async {
        StorageLocationResolver.clearBookmark(defaults: defaults)
        access.hold(nil)
        await open(StorageLocation(root: StorageLocationResolver.documentsDirectory(), kind: .appDocuments))
    }
}
