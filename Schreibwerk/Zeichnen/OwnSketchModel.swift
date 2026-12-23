//
//  OwnSketchModel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.6)
//  Geändert: 20.12.2026 (v0.4.4: eigene Stiftleiste beim Üben, SW-45)
//  Geändert: 22.12.2026 (v0.5.2: im Hintergrund beginnt kein Zugriff auf den Ordner, SW-56)
//
//  Zweck: Zustand der eigenen Vorlagen von „Zeichnen lernen“ (SW-35): der
//  gewählte Ordner, die gefundenen Rubriken und Vorlagen, die
//  Vorschaubilder und das Bild zum Üben. Gelesen wird über den Leseweg der
//  Ablage; was noch nicht geladen ist, zeigt „Wird geladen …“ und wird
//  erneut versucht. Dazu der Ablauf einer Übung mit einem eigenen Bild.
//
//  Abgrenzung: Lesezeichen und Zwischenspeicher → `OwnTemplateFolder`;
//  Übungsstand und Ablegen als Notiz → `SketchModel`; aus dem Ordner wird
//  nie geschrieben.
//
//  Abhängigkeiten: Observation, PencilKit, UIKit, SchreibwerkKern,
//  OwnTemplateFolder, SyncSetup, BackgroundKeeper (StorageGate),
//  LimitedWork.
//

import Observation
import PencilKit
import SchreibwerkKern
import UIKit

/// Zustand der eigenen Vorlagen.
@Observable
final class OwnSketchModel {
    /// Stand des Ordners.
    enum Phase: Equatable {
        /// Es ist kein Ordner gewählt.
        case none
        /// Der Ordner ist auf diesem Gerät noch nicht (ganz) geladen.
        case loading
        /// Der Ordner ist gelesen.
        case ready
        /// Der gewählte Ordner ist nicht erreichbar.
        case unreachable
    }

    /// Ergebnis beim Laden eines Bilds.
    enum ImageOutcome: Equatable {
        /// Das Bild liegt vor.
        case ready(UIImage)
        /// Das Bild ist auf diesem Gerät noch nicht geladen; später erneut versuchen.
        case pending
        /// Das Bild fehlt oder lässt sich nicht lesen.
        case failed
    }

    /// Stand des Ordners.
    private(set) var phase = Phase.none
    /// Gefundene Rubriken und Vorlagen.
    private(set) var catalog = OwnTemplateCatalog()
    /// Name des gewählten Ordners.
    private(set) var folderName: String?
    /// Vorschaubilder je Schlüssel (Kennung und Stand der Bilddatei).
    private(set) var thumbnails: [String: UIImage] = [:]
    /// Schlüssel der Vorschaubilder, die sich nicht erzeugen lassen.
    private(set) var brokenThumbnails: Set<String> = []
    /// Meldung, wenn sich der gewählte Ordner nicht merken lässt.
    var errorMessage: String?

    /// Lädt Bilder, höchstens drei zugleich: Der Anbieter kann langsam sein, und eine Rubrik zeigt viele Kacheln.
    private nonisolated static let imageWork = LimitedWork(limit: 3)

    /// Tor vor dem Ordner: Geschlossen (im Hintergrund) beginnt kein Zugriff (SW-56).
    @ObservationIgnored let gate = StorageGate()
    /// Einstellungen des Geräts mit dem Lesezeichen.
    @ObservationIgnored private let defaults: UserDefaults
    /// Zwischenspeicher der Vorschaubilder.
    @ObservationIgnored let cache: OwnThumbnailCache
    /// Baut den Dateizugriff für einen Ordner.
    @ObservationIgnored private let makeFiles: (URL) -> FileAccess
    /// Ordner, zu dem `files` und `catalog` gehören.
    @ObservationIgnored private var root: URL?
    /// Dateizugriff auf den Ordner; er merkt sich, was schon aufgefrischt ist.
    @ObservationIgnored private var files: FileAccess?
    /// Geplanter erneuter Versuch, den Ordner zu lesen.
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    /// Abstand, in dem nach „noch nicht geladen“ erneut versucht wird.
    static var retryInterval: Duration = .seconds(2)

    /// Legt den Zustand an.
    ///
    /// - Parameters:
    ///   - defaults: Einstellungen des Geräts.
    ///   - cache: Zwischenspeicher der Vorschaubilder.
    ///   - makeFiles: baut den Dateizugriff für einen Ordner; Vorgabe ist der Leseweg der Ablage ohne Protokoll.
    init(defaults: UserDefaults = .standard, cache: OwnThumbnailCache = .standard, makeFiles: ((URL) -> FileAccess)? = nil) {
        self.defaults = defaults
        self.cache = cache
        self.makeFiles = makeFiles ?? { _ in
            FileAccess(backend: DiskBackend(), settings: RefreshSettings(level: .highest))
        }
    }

    /// `true`, wenn ein Ordner gewählt ist – auch wenn er gerade nicht erreichbar ist.
    var hasFolder: Bool {
        phase != .none
    }

    /// Liest den Ordner neu: beim Öffnen von „Zeichnen lernen“ und beim Ziehen nach unten.
    ///
    /// Verarbeitung: Der Ordner wird über sein Lesezeichen gesucht und über den
    /// Leseweg der Ablage aufgelistet (vorher aufgefrischt). Ist er noch nicht
    /// geladen, bleibt der bisherige Stand stehen, die Ansicht zeigt „Wird
    /// geladen …“, und es wird selbsttätig erneut versucht. Ist er nicht
    /// erreichbar, wird das gemeldet; die eingebauten Vorlagen berührt das nicht.
    func reload() async {
        retryTask?.cancel()
        retryTask = nil
        switch OwnTemplateFolder.resolve(defaults: defaults) {
        case .none:
            forget()
            folderName = nil
            phase = .none
        case .unreachable(let name):
            forget()
            folderName = name
            phase = .unreachable
        case .ready(let url):
            await read(url)
        }
    }

    /// Verwirft alles, was zum bisherigen Ordner gehört.
    private func forget() {
        root = nil
        files = nil
        catalog = OwnTemplateCatalog()
        thumbnails = [:]
        brokenThumbnails = []
    }

    /// Liest Rubriken und Vorlagen eines Ordners.
    ///
    /// - Parameter url: der gewählte Ordner.
    private func read(_ url: URL) async {
        if root != url {
            forget()
            root = url
            files = makeFiles(url)
        }
        folderName = url.lastPathComponent
        if phase != .ready {
            phase = .loading
        }
        guard let files else {
            return
        }
        await gate.waitUntilOpen()
        let result = await Task.detached { Result { try OwnTemplateReader.read(root: url, files: files) } }.value
        guard root == url else {
            // Inzwischen wurde ein anderer Ordner gewählt oder der Ordner entfernt.
            return
        }
        switch result {
        case .success(let found):
            adopt(found)
            phase = .ready
        case .failure(let error) where StorageError.isNotLoaded(error):
            phase = .loading
            scheduleRetry()
        case .failure:
            catalog = OwnTemplateCatalog()
            phase = .unreachable
        }
    }

    /// Übernimmt einen gelesenen Katalog; Vorschaubilder geänderter oder entfernter Bilder entfallen.
    ///
    /// - Parameter found: gelesener Katalog.
    private func adopt(_ found: OwnTemplateCatalog) {
        guard found != catalog || phase != .ready else {
            return
        }
        catalog = found
        let keys = Set(found.templates.map(OwnThumbnailCache.key(for:)))
        thumbnails = thumbnails.filter { keys.contains($0.key) }
        brokenThumbnails = brokenThumbnails.intersection(keys)
        let cache = cache
        Task.detached(priority: .utility) {
            cache.prune(keeping: keys)
        }
    }

    /// Plant das erneute Lesen des Ordners.
    private func scheduleRetry() {
        retryTask = Task { [weak self] in
            try? await Task.sleep(for: Self.retryInterval)
            guard !Task.isCancelled, let model = self else {
                return
            }
            model.retryTask = nil
            await model.reload()
        }
    }

    /// Wartet einen geplanten erneuten Versuch ab (für Tests).
    func waitForRetry() async {
        await retryTask?.value
    }

    /// Merkt einen gewählten Ordner und liest ihn.
    ///
    /// - Parameter url: der in der Ordnerwahl gewählte Ordner.
    func choose(_ url: URL) async {
        do {
            try OwnTemplateFolder.save(url, defaults: defaults)
        } catch {
            errorMessage = String(localized: "Dieser Ordner lässt sich nicht merken. Bitte wähle einen anderen.")
            return
        }
        await reload()
    }

    /// Vergisst den Ordner. Der Ordner und seine Bilder bleiben unberührt; der Übungsstand bleibt in der Ablage.
    func remove() {
        retryTask?.cancel()
        retryTask = nil
        OwnTemplateFolder.clear(defaults: defaults)
        forget()
        folderName = nil
        phase = .none
        let cache = cache
        Task.detached(priority: .utility) {
            cache.clear()
        }
    }

    /// Vorlagen, deren Name oder Rubrik zum Suchtext passt.
    ///
    /// - Parameter query: Suchtext.
    /// - Returns: passende eigene Vorlagen.
    func results(_ query: String) -> [OwnTemplate] {
        catalog.search(query)
    }

    /// Zahl der Vorlagen einer Rubrik, die mindestens einmal geübt wurden.
    ///
    /// - Parameters:
    ///   - category: Rubrik.
    ///   - count: liefert die Zahl der Markierungen je Kennung.
    /// - Returns: Anzahl.
    static func practicedCount(in category: OwnCategory, count: (String) -> Int) -> Int {
        category.templates.reduce(0) { $0 + (count($1.id) > 0 ? 1 : 0) }
    }

    /// Vorschaubild einer Vorlage, soweit schon geladen.
    ///
    /// - Parameter template: Vorlage.
    /// - Returns: Vorschaubild oder `nil`.
    func thumbnail(of template: OwnTemplate) -> UIImage? {
        thumbnails[OwnThumbnailCache.key(for: template)]
    }

    /// `true`, wenn sich zu einer Vorlage kein Vorschaubild erzeugen lässt.
    ///
    /// - Parameter template: Vorlage.
    /// - Returns: `true` für eine Datei, die kein lesbares Bild ist.
    func isBroken(_ template: OwnTemplate) -> Bool {
        brokenThumbnails.contains(OwnThumbnailCache.key(for: template))
    }

    /// Lädt das Vorschaubild einer Vorlage: aus dem Zwischenspeicher oder verkleinert aus dem Bild.
    ///
    /// - Parameter template: Vorlage.
    /// - Returns: `true`, wenn nichts mehr zu tun ist (Bild liegt vor oder lässt sich nicht erzeugen); `false`, solange das Bild noch nicht geladen ist.
    @discardableResult
    func loadThumbnail(_ template: OwnTemplate) async -> Bool {
        let key = OwnThumbnailCache.key(for: template)
        if thumbnails[key] != nil || brokenThumbnails.contains(key) {
            return true
        }
        guard let root, let files else {
            return true
        }
        let cache = cache
        await gate.waitUntilOpen()
        let outcome = await Self.imageWork.run(ifCancelled: ImageOutcome.pending) {
            if let stored = cache.load(key), let image = UIImage(data: stored) {
                return .ready(image)
            }
            do {
                let data = try OwnTemplateReader.imageData(of: template, root: root, files: files)
                guard let small = OwnTemplateImage.thumbnailData(data), let image = UIImage(data: small) else {
                    return .failed
                }
                cache.store(small, key: key)
                return .ready(image)
            } catch where StorageError.isNotLoaded(error) {
                return .pending
            } catch {
                return .failed
            }
        }
        guard self.root == root else {
            return true
        }
        switch outcome {
        case .ready(let image):
            thumbnails[key] = image
            return true
        case .failed:
            brokenThumbnails.insert(key)
            return true
        case .pending:
            return false
        }
    }

    /// Lädt das Bild einer Vorlage zum Üben, verkleinert auf eine Größe, die jedes Gerät zeigen kann.
    ///
    /// - Parameter template: Vorlage.
    /// - Returns: Bild, „noch nicht geladen“ oder „nicht lesbar“.
    func loadImage(_ template: OwnTemplate) async -> ImageOutcome {
        guard let root, let files else {
            return .failed
        }
        await gate.waitUntilOpen()
        return await Self.imageWork.run(ifCancelled: ImageOutcome.pending) {
            do {
                let data = try OwnTemplateReader.imageData(of: template, root: root, files: files)
                guard let image = OwnTemplateImage.downsampled(data, side: OwnTemplateImage.practiceSide) else {
                    return .failed
                }
                return .ready(image)
            } catch where StorageError.isNotLoaded(error) {
                return .pending
            } catch {
                return .failed
            }
        }
    }
}

/// Art des Übens mit einem eigenen Bild. „Schritt für Schritt“ gibt es nicht – ein Bild hat keine Striche.
enum OwnSketchMode: String, CaseIterable, Identifiable {
    /// Durchpausen: Das Bild liegt blass unter dem Zeichenfeld.
    case trace
    /// Frei üben: leeres Zeichenfeld neben dem Bild.
    case free

    /// Kennung für Listen.
    var id: String { rawValue }

    /// Name in der Oberfläche.
    var title: String {
        switch self {
        case .trace: return String(localized: "Durchpausen")
        case .free: return String(localized: "Frei üben")
        }
    }
}

/// Ablauf einer Übung mit einem eigenen Bild.
@Observable
final class OwnSketchSession: PracticeSession {
    /// Bereich der einstellbaren Deckkraft des Bilds beim Durchpausen.
    static let opacityRange: ClosedRange<Double> = 0.1 ... 0.8
    /// Deckkraft des Bilds beim Durchpausen, solange nichts eingestellt ist.
    static let standardOpacity = 0.3

    /// Vorlage, zu der geübt wird.
    let template: OwnTemplate
    /// Art des Übens.
    var mode = OwnSketchMode.trace
    /// Deckkraft des Bilds beim Durchpausen.
    var opacity = OwnSketchSession.standardOpacity
    /// Zeichnung beim Durchpausen, in den Koordinaten des Zeichenfelds.
    var traceDrawing = PKDrawing()
    /// Zeichnung beim freien Üben.
    var freeDrawing = PKDrawing()
    /// Seitenlänge des Zeichenfelds, in dem zuletzt gezeichnet wurde.
    var padSide: CGFloat = 300
    /// Bild der Vorlage; `nil`, solange es lädt oder wenn es sich nicht lesen lässt.
    private(set) var image: UIImage?
    /// `true`, wenn das Bild fehlt oder sich nicht lesen lässt.
    private(set) var isImageMissing = false
    /// Abstand, in dem nach „noch nicht geladen“ erneut versucht wird.
    static var retryInterval: Duration = .seconds(2)

    /// Legt den Ablauf an.
    ///
    /// - Parameter template: Vorlage.
    init(template: OwnTemplate) {
        self.template = template
    }

    /// Lädt das Bild der Vorlage; solange es auf diesem Gerät noch nicht geladen ist, wird erneut versucht.
    ///
    /// - Parameter own: Zustand der eigenen Vorlagen.
    func loadImage(from own: OwnSketchModel) async {
        while image == nil, !isImageMissing, !Task.isCancelled {
            switch await own.loadImage(template) {
            case .ready(let loaded):
                image = loaded
            case .failed:
                isImageMissing = true
            case .pending:
                try? await Task.sleep(for: Self.retryInterval)
            }
        }
    }

    /// Zeichnung der gewählten Art des Übens.
    var drawing: PKDrawing {
        get {
            switch mode {
            case .trace: return traceDrawing
            case .free: return freeDrawing
            }
        }
        set {
            switch mode {
            case .trace: traceDrawing = newValue
            case .free: freeDrawing = newValue
            }
        }
    }

    /// Kennung der gewählten Art des Übens; jede Art hat ihre eigene Rückgängig-Folge.
    var historyKey: String {
        mode.rawValue
    }

    /// Hinweis zur gewählten Art des Übens.
    var hint: String {
        switch mode {
        case .trace: return String(localized: "Zeichne die Linien des Bilds nach. Die Deckkraft des Bilds stellst du mit dem Regler ein.")
        case .free: return String(localized: "Zeichne das Bild nach – so oft du magst.")
        }
    }

    /// Leert das Zeichenfeld der gewählten Art des Übens, um zu wiederholen.
    func clear() {
        switch mode {
        case .trace: traceDrawing = PKDrawing()
        case .free: freeDrawing = PKDrawing()
        }
    }
}
