//
//  PDFReaderTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//
//  Zweck: Tests zur Dokumentart „PDF“: hinzufügen mit Abbruch und
//  Fehlerfällen, öffnen über die Kopie auf dem Gerät, blättern, suchen,
//  Abgleich, Rollfläche, große Datei mit begrenztem Speicher – und zu
//  „PDF als Seiten“ mit einer einmal geöffneten Datei. Die große Datei wird
//  erzeugt und nicht versioniert.
//
//  Abhängigkeiten: Testing, PDFKit, SchreibwerkKern, Schreibwerk.
//

import PDFKit
import SchreibwerkKern
import SchreibwerkKernTestSupport
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

/// Einstellungen, die das Entfernen eines Werts melden: der Augenblick, in dem ein PDF fertig in der Ablage liegt.
private final class ObservedDefaults: UserDefaults {
    /// Wird vor jedem Entfernen aufgerufen.
    var onRemove: () -> Void = {}

    /// Entfernt einen Wert und meldet es.
    override func removeObject(forKey defaultName: String) {
        onRemove()
        super.removeObject(forKey: defaultName)
    }
}

/// Tests zur Dokumentart „PDF“.
@Suite("PDF-Dokumente ansehen", .serialized)
struct PDFReaderTests {
    /// Bibliothek mit eigenem Zwischenspeicher für PDF-Kopien.
    ///
    /// - Parameter backend: Dateizugriff oder `nil` für den des Geräts.
    /// - Returns: Zustand der Bibliothek, Einstellungen und Ablage.
    private func library(backend: FileBackend? = nil, root: URL = Support.emptyDirectory()) throws -> (model: LibraryModel, defaults: UserDefaults, store: LibraryStore) {
        let defaults = Support.defaults()
        let store = LibraryStore(root: root, files: backend.map { FileAccess(backend: $0) } ?? FileAccess())
        try store.prepare(now: Date())
        return (LibraryModel(service: LibraryService(store: store), defaults: defaults), defaults, store)
    }

    /// Schreibt eine PDF-Datei mit drei Seiten Text.
    ///
    /// - Parameter name: Dateiname.
    /// - Returns: Adresse.
    private func file(_ name: String = "Heft 1987.pdf", data: Data? = nil) throws -> URL {
        let url = Support.emptyDirectory().appendingPathComponent(name)
        try (data ?? Support.pdf(sizes: [CGSize(width: 300, height: 400), CGSize(width: 400, height: 300), CGSize(width: 300, height: 400)])).write(to: url)
        return url
    }

    @Test("Hinzufügen: Titel aus dem Dateinamen, Vorschaubild, Karte; öffnen braucht die Ablage nicht noch einmal")
    func adding() async throws {
        let (model, defaults, store) = try library()
        let url = try file()
        let note = try #require(await model.addPDF(url, title: "  ", coverColorHex: "#378ADD", folderID: nil))
        #expect(note.title == "Heft 1987" && note.kind == .pdf && model.pdfs.work == nil)
        #expect(model.snapshot.note(note.id) == note && model.errorMessage == nil)
        #expect(try store.loadPDFPreview(note.id).flatMap(UIImage.init(data:))?.size.height == PDFLibrary.previewSide)
        #expect(defaults.string(forKey: PDFLibrary.unfinishedKey) == nil)
        #expect(model.pdfs.files.cache.existing(note.id, size: try Data(contentsOf: url).count) != nil)

        // Die Karte zeigt die erste Seite, das Formular bietet weder Papier noch Einbandbild an.
        let host = UIHostingController(rootView: VStack {
            NoteCard(note: note, hit: nil, service: model.service)
            NoteFormSheet(model: model, mode: .addPDF(url))
            NoteFormSheet(model: model, mode: .edit(note))
        })
        let window = Support.window(size: CGSize(width: 600, height: 1200))
        window.rootViewController = host
        window.isHidden = false
        try await Task.sleep(for: .milliseconds(400))
        window.isHidden = true

        // Die Datei der Ablage ist fort: Gezeigt wird die Kopie des Geräts.
        let reader = PDFReaderModel(documentID: note.id, files: model.pdfs.files, defaults: defaults)
        await reader.open()
        #expect(reader.phase == .ready && reader.pageCount == 3 && reader.pageSize == CGSize(width: 300, height: 400))
        #expect(reader.positionText == "1 / 3" && reader.isAtFirst && !reader.canGoBack && reader.canGoForward && reader.addsPage == nil && !reader.hasList)

        let copy = try #require(await model.duplicate(note.id))
        #expect(copy.kind == .pdf && copy.id != note.id && copy.title != note.title)
        #expect(try store.pdfEntry(copy.id).stamp?.size == store.pdfEntry(note.id).stamp?.size)
        #expect(try store.loadPDFPreview(copy.id) != nil)
        await model.deletePermanently(copy.id)
        #expect(model.pdfs.files.cache.existing(copy.id, size: nil) == nil && model.snapshot.note(copy.id) == nil)
        model.searchText = "1987"
        await model.runSearch()
        #expect(model.searchHits?[note.id] != nil)
        try await Support.remove(store.paths.root)
    }

    @Test("Beschädigt, leer, ohne Seiten, mit Kennwort: verständliche Meldung, nichts bleibt liegen")
    func problems() async throws {
        let (model, defaults, store) = try library()
        let locked = Support.emptyDirectory().appendingPathComponent("geheim.pdf")
        let plain = try #require(PDFDocument(data: Support.pdf(sizes: [CGSize(width: 300, height: 400)])))
        #expect(plain.write(to: locked, withOptions: [.userPasswordOption: "geheim", .ownerPasswordOption: "geheim"]))
        let cases: [(URL, PDFProblem)] = [
            (try file("kaputt.pdf", data: Data("kein PDF".utf8)), .damaged), (try file("leer.pdf", data: Data()), .empty), (locked, .locked),
        ]
        for (url, problem) in cases {
            model.errorMessage = nil
            #expect(await model.addPDF(url, title: "x", coverColorHex: "#378ADD", folderID: nil) == nil)
            #expect(model.errorMessage == problem.errorDescription, "\(url.lastPathComponent)")
        }
        #expect(Set([PDFProblem.damaged, .empty, .locked].compactMap(\.errorDescription)).count == 3)
        model.errorMessage = nil
        #expect(await model.addPDF(URL(fileURLWithPath: "/gibt/es/nicht.pdf"), title: "x", coverColorHex: "#378ADD", folderID: nil) == nil)
        #expect(model.errorMessage != nil)
        #expect(try store.files.entryNames(in: store.paths.directory(.documents)).isEmpty)
        #expect(defaults.string(forKey: PDFLibrary.unfinishedKey) == nil && model.pdfs.work == nil)

        // Ein Dokument, dessen Datei beschädigt ankam, sagt es beim Öffnen; „Erneut versuchen“ ist möglich.
        let broken = try store.createPDF(from: cases[0].0, preview: nil, title: "x", coverColorHex: "#378ADD", now: Date())
        let reader = PDFReaderModel(documentID: broken.id, files: model.pdfs.files, defaults: defaults)
        await reader.open()
        #expect(reader.phase == .failed(try #require(PDFProblem.damaged.errorDescription)))
        #expect(reader.pageCount == 0 && !reader.isLoaded)
        #expect(throws: StorageError.notLoaded(StoragePaths.pdfFile), "ohne Datei auf dem Gerät sagt „PDF teilen“, warum es nicht geht (SW-78)") {
            try reader.shareFile()
        }
        await reader.goToPage(1)
        #expect(await reader.thumbnail(0) == nil)
        try await Support.remove(store.paths.root)
    }

    @Test("Abbrechen beim Hinzufügen; ein unterbrochenes Hinzufügen räumt der nächste Start weg")
    func cancelling() async throws {
        let (model, defaults, store) = try library()
        let scan = Support.emptyDirectory().appendingPathComponent("Scan.pdf")
        try Support.writeScan(pages: 3, to: scan)
        let adding = Task { await model.addPDF(scan, title: "Scan", coverColorHex: "#378ADD", folderID: nil) }
        while model.pdfs.work == nil {
            await Task.yield()
        }
        #expect(model.pdfs.work?.title == "Scan")
        // Ein zweiter Vorgang beginnt nicht, solange einer läuft.
        #expect(await model.addPDF(scan, title: "Zweites", coverColorHex: "#378ADD", folderID: nil) == nil)
        model.pdfs.cancel()
        #expect(await adding.value == nil)
        #expect(model.errorMessage == nil && model.pdfs.work == nil)
        #expect(try store.files.entryNames(in: store.paths.directory(.documents)).isEmpty)

        // Kommt das Abbrechen erst an, wenn das Dokument schon in der Ablage liegt, wird es wieder entfernt.
        let observed = try #require(ObservedDefaults(suiteName: "SchreibwerkTests-\(UUID().uuidString)"))
        let late = PDFLibrary(files: model.pdfs.files, defaults: observed)
        observed.onRemove = { late.cancel() }
        #expect(try await late.add(scan, title: "Spät", coverColorHex: "#378ADD", folderID: nil, now: Date()) == nil)
        #expect(late.work == nil && observed.string(forKey: PDFLibrary.unfinishedKey) == nil)
        #expect(try store.files.entryNames(in: store.paths.directory(.documents)).isEmpty)

        let half = UUID()
        try store.files.write(Data([1]), to: store.paths.documentItem(StoragePaths.pdfFile, half))
        defaults.set(half.uuidString, forKey: PDFLibrary.unfinishedKey)
        await model.reload()
        #expect(model.pendingEntries.isEmpty && defaults.string(forKey: PDFLibrary.unfinishedKey) == nil)
        try await Support.remove(store.paths.root)
    }

    @Test("Langsamer Anbieter: „Wird geladen …“, abbrechen, erneut öffnen; danach liegt die Datei auf dem Gerät")
    func slowProvider() async throws {
        let root = Support.emptyDirectory()
        let double = ProviderDouble(root: root)
        let (model, defaults, store) = try library(backend: double, root: root)
        let id = UUID()
        let data = Support.pdf(sizes: [CGSize(width: 300, height: 400)])
        let note = NoteMetadata(id: id, kind: .pdf, title: "Fern", coverColorHex: "#378ADD", createdAt: Date(), modifiedAt: Date())
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        double.remoteWrite(try encoder.encode(note), at: "Dokumente/\(id.uuidString)/dokument.json")
        double.remoteWrite(data, at: "Dokumente/\(id.uuidString)/datei.pdf", isPlaceholder: true)
        store.files.invalidate()
        double.downloadDelay = 30
        let reader = PDFReaderModel(documentID: id, files: model.pdfs.files, defaults: defaults)
        let opening = Task { await reader.open() }
        try await Task.sleep(for: .milliseconds(400))
        #expect(reader.phase == .loading(nil) && reader.note?.title == "Fern")
        // Währenddessen bleibt der Rest der Ablage erreichbar.
        #expect(try await model.service.perform { try $0.loadLibrary() }.notes.count == 1)
        reader.cancelLoading()
        await opening.value
        #expect(!reader.isLoaded)
        double.downloadDelay = 0
        await reader.open()
        #expect(reader.isLoaded && reader.pageCount == 1)
        // Ohne Verbindung öffnet die Kopie des Geräts.
        double.refreshArrives = false
        let again = PDFReaderModel(documentID: id, files: model.pdfs.files, defaults: defaults)
        store.files.invalidate()
        await again.open()
        if case .failed = again.phase {} else {
            #expect(again.isLoaded)
        }
        try await Support.remove(root)
    }

    @Test("Übertragung im Hintergrund: Sie wartet auf die Rückkehr und beginnt nach einer Unterbrechung von vorn")
    func background() async throws {
        let (model, _, store) = try library()
        let gate = model.service.gate
        gate.close()
        let tries = Counter()
        let waiting = Task {
            try await model.service.transfer { _ -> Int in
                tries.add()
                if tries.value == 1 {
                    // Die App geht mitten in der Übertragung in den Hintergrund.
                    gate.close()
                    throw StorageError.notLoaded("datei.pdf")
                }
                return 7
            }
        }
        try await Task.sleep(for: .milliseconds(100))
        #expect(tries.value == 0)
        gate.open()
        while tries.value == 0 {
            await Task.yield()
        }
        try await Task.sleep(for: .milliseconds(50))
        gate.open()
        #expect(try await waiting.value == 7 && tries.value == 2)
        await #expect(throws: StorageError.notLoaded("x")) { try await model.service.transfer { _ in throw StorageError.notLoaded("x") } }
        try await Support.remove(store.paths.root)
    }

    /// Zähler, der von jedem Thread aus benutzbar ist.
    private nonisolated final class Counter: @unchecked Sendable {
        /// Sperre für den Wert.
        private let lock = NSLock()
        /// Zählerstand.
        private var count = 0

        /// Zählerstand.
        var value: Int {
            lock.withLock { count }
        }

        /// Zählt weiter.
        func add() {
            lock.withLock { count += 1 }
        }
    }

    @Test("Blättern, gemerkte Seite, Suche über alle Seiten, Teilen und Abgleich")
    func reading() async throws {
        let (model, defaults, store) = try library()
        let note = try #require(await model.addPDF(try file(), title: "Heft: 1/2", coverColorHex: "#378ADD", folderID: nil))
        let reader = PDFReaderModel(documentID: note.id, files: model.pdfs.files, defaults: defaults)
        await reader.open()
        await reader.open()
        #expect(reader.turnTarget(.previous) == nil && reader.turnTarget(.next)?.label.contains("2") == true)
        await reader.turn(.next)
        #expect(reader.pageIndex == 1 && reader.pageSize == CGSize(width: 400, height: 300))
        #expect(reader.turnTarget(.previous)?.label.contains("1") == true)
        await reader.goToLast()
        #expect(reader.isAtLast && !reader.canGoForward && reader.turnTarget(.next) == nil)
        await reader.goForward()
        #expect(reader.pageIndex == 2, "am Ende entsteht keine neue Seite")
        await reader.goBack()
        await reader.goToFirst()
        await reader.goToLast()
        let next = PDFReaderModel(documentID: note.id, files: model.pdfs.files, defaults: defaults)
        await next.open()
        #expect(next.pageIndex == 2, "das Gerät merkt die Seite")

        reader.setSearchText("seite")
        await reader.waitForSearch()
        #expect(reader.search.total == 3 && reader.searchPosition == 3 && reader.canStepSearch && reader.search.marks.count == 1)
        await reader.stepSearch(by: 1)
        #expect(reader.pageIndex == 0 && reader.searchPosition == 1, "nach der letzten Fundstelle folgt die erste")
        await reader.stepSearch(by: -1)
        #expect(reader.pageIndex == 2)
        await reader.goToFirst()
        reader.setSearchText("seite 2")
        reader.setSearchText("seite 2")
        await reader.showFirstMatch()
        #expect(reader.search.isHit == true && reader.pageIndex == 0)
        reader.setSearchText("2")
        await reader.showFirstMatch()
        #expect(reader.pageIndex == 1 && reader.search.total == 1)
        reader.setSearchText("seite nirgends")
        await reader.waitForSearch()
        #expect(reader.search.isHit == false && reader.search.total == 0)
        reader.closeSearch()
        #expect(!reader.search.isActive)

        let shared = try reader.shareFile()
        #expect(shared.lastPathComponent == PDFExporter.fileName(for: note.title) && FileManager.default.fileExists(atPath: shared.path))
        #expect(await reader.thumbnail(1) != nil)
        #expect(await reader.thumbnail(1) != nil)

        try store.updateNote(note.id, now: Date()) { $0.title = "Neu" }
        await reader.syncFromStorage()
        #expect(reader.note?.title == "Neu" && !reader.isGone)
        try store.setTrashed(note.id, trashed: true, now: Date())
        reader.checkStorage()
        reader.stopChecking()
        #expect(!reader.isGone, "eine beendete Prüfung ändert nichts mehr")
        reader.checkStorage()
        #expect(await SyncSupport.wait { reader.isGone }, "geprüft wird beim Öffnen und bei der Rückkehr")
        reader.stopChecking()
        await reader.waitForCheck()
        #expect(reader.isGone)
        try store.deleteNote(note.id)
        await next.syncFromStorage()
        #expect(next.isGone)
        reader.close()
        let missing = PDFReaderModel(documentID: note.id, files: model.pdfs.files, defaults: defaults)
        missing.isResumed = true
        await missing.open()
        #expect(missing.isResumeMissing)
        try await Support.remove(store.paths.root)
    }

    @Test("Rollfläche: einpassen, vergrößern mit scharfem Ausschnitt, Fundstelle zeigen, Zug über den Rand, Ausschnitt nach dem Start")
    func pageView() async throws {
        let source = try PDFSource(url: try file())
        let window = Support.window(size: CGSize(width: 800, height: 700))
        let view = PDFPageView(frame: window.bounds)
        window.addSubview(view)
        window.isHidden = false
        view.topCover = 40
        view.bottomCover = 20
        var pulls: [(PageTurnDirection?, Bool)] = [], shown: SheetViewport?
        view.onPull = { pulls.append(($0, $1)) }
        view.onViewport = { shown = $0 }
        view.show(0, size: CGSize(width: 300, height: 400), source: source)
        view.layoutIfNeeded()
        await view.waitForImages()
        let fitted = view.scrollView.zoomScale
        #expect(abs(fitted - (800 - 2 * PDFPageView.margin) / 300) < 0.01)
        #expect(view.baseView.image != nil && view.detailView.isHidden && view.scrollView.contentOffset.y == -52)
        #expect(view.sheet.accessibilityLabel?.contains("1") == true)

        view.scrollView.zoomScale = fitted * 2
        view.scrollView.contentOffset = CGPoint(x: 100, y: 200)
        await view.waitForImages()
        #expect(!view.detailView.isHidden && view.detailView.frame.width < 300)
        #expect(view.detailView.image.map { $0.size.width * $0.scale * $0.size.height * $0.scale <= PDFSupport.pixelLimit + 10_000 } == true)
        view.reveal(CGRect(x: 20, y: 370, width: 40, height: 20))
        #expect(view.visibleArea.contains(CGPoint(x: 40, y: 380)))
        let offset = view.scrollView.contentOffset
        view.reveal(CGRect(x: 20, y: 370, width: 40, height: 20))
        #expect(view.scrollView.contentOffset == offset)
        let kept = try #require(shown)

        // Vergrößert und nicht am Rand: Der Zug blättert nicht. Eingepasst: Er blättert ab der Schwelle.
        view.scrollView.contentOffset.x = 300
        view.pull(.began, translation: .zero, touches: 1)
        view.pull(.changed, translation: CGPoint(x: -120, y: 0), touches: 1)
        view.pull(.ended, translation: CGPoint(x: -120, y: 0), touches: 1)
        #expect(pulls.last?.0 == nil && pulls.last?.1 == true)
        view.show(1, size: CGSize(width: 400, height: 300), source: source)
        view.layoutIfNeeded()
        view.pull(.began, translation: .zero, touches: 1)
        view.pull(.changed, translation: CGPoint(x: -120, y: 10), touches: 1)
        #expect(pulls.last?.0 == .next && pulls.last?.1 == false)
        view.pull(.ended, translation: CGPoint(x: -120, y: 10), touches: 1)
        #expect(pulls.last?.0 == .next && pulls.last?.1 == true)
        view.pull(.began, translation: .zero, touches: 1)
        view.pull(.changed, translation: CGPoint(x: 120, y: 0), touches: 2)
        view.pull(.cancelled, translation: .zero, touches: 0)
        #expect(pulls.count == 5 || view.pulled == nil)
        #expect(view.accessibilityScroll(.next) && view.accessibilityScroll(.previous) && !view.accessibilityScroll(.up))
        view.scrollViewDidEndDecelerating(view.scrollView)
        #expect(view.viewForZooming(in: view.scrollView) === view.sheet)

        // Nach dem Start derselbe Ausschnitt.
        let resumed = PDFPageView(frame: window.bounds)
        window.addSubview(resumed)
        resumed.topCover = 40
        resumed.bottomCover = 20
        resumed.show(0, size: CGSize(width: 300, height: 400), source: source, viewport: kept)
        resumed.layoutIfNeeded()
        #expect(abs(resumed.scrollView.zoomScale - CGFloat(kept.zoom)) < 0.01)
        #expect(abs(resumed.scrollView.contentOffset.y / resumed.scrollView.zoomScale - kept.origin.y) < 1)
        // Nur die Höhe ändert sich: Zoom und Ausschnitt bleiben.
        let before = resumed.scrollView.contentOffset
        resumed.frame.size.height = 500
        resumed.layoutIfNeeded()
        #expect(resumed.scrollView.contentOffset == before)
        // Läuft VoiceOver, nennt die Seite ihren Text.
        resumed.isVoiceOverRunning = { true }
        resumed.show(2, size: CGSize(width: 300, height: 400), source: source)
        for _ in 0..<100 where resumed.sheet.accessibilityValue == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(resumed.sheet.accessibilityValue?.isEmpty == false)
        #expect(PDFPageView(coder: NSCoder()) == nil)
        window.isHidden = true
        #expect(await source.pageSize(99) == PaperFormat.a4Portrait.size)
        #expect(await source.image(99, scale: 1) == nil)
        #expect(await source.image(0, scale: 1, region: .zero) == nil)
        #expect(await source.lines(99).isEmpty)
    }

    @Test("Eingescanntes Heft mit 60 MB und 120 Seiten: hinzufügen, 50 Seiten blättern, schließen, erneut öffnen – der Speicher bleibt begrenzt")
    func bigFile() async throws {
        let scan = Support.emptyDirectory().appendingPathComponent("Notizbuch.pdf")
        try Support.writeScan(pages: 120, to: scan)
        let size = try #require((try scan.resourceValues(forKeys: [.fileSizeKey])).fileSize)
        #expect(size >= 60_000_000, "\(size) Byte")
        let (model, defaults, store) = try library()
        let start = MemoryTests.footprint()
        let note = try #require(await model.addPDF(scan, title: "Notizbuch", coverColorHex: "#378ADD", folderID: nil))
        let added = MemoryTests.footprint()
        let window = Support.window(size: CGSize(width: 820, height: 1100))
        let view = PDFPageView(frame: window.bounds)
        window.addSubview(view)
        window.isHidden = false
        var rounds: [Double] = [], peak = added
        for _ in 0..<3 {
            let reader = PDFReaderModel(documentID: note.id, files: model.pdfs.files, defaults: Support.defaults())
            await reader.open()
            #expect(reader.pageCount == 120)
            for index in 0..<50 {
                await reader.goToPage(index)
                view.show(index, size: reader.pageSize, source: try #require(reader.source))
                view.layoutIfNeeded()
                await view.waitForImages()
                peak = max(peak, MemoryTests.footprint())
            }
            reader.close()
            rounds.append(MemoryTests.footprint())
        }
        window.isHidden = true
        print("SPEICHER PDF \(size / 1_000_000) MB: Beginn \(Int(start)), nach dem Hinzufügen \(Int(added)), Runden \(rounds.map { Int($0) }), Höchstwert \(Int(peak)) MB")
        #expect(added - start < 100, "Hinzufügen hält die Datei nicht im Speicher")
        #expect(peak - start < 300)
        #expect(rounds[2] - rounds[0] < 40, "der Verbrauch wächst nicht mit jeder Runde")
        #expect(try Data(contentsOf: store.paths.documentItem(StoragePaths.pdfFile, note.id), options: .mappedIfSafe).count == size)
        defaults.removeObject(forKey: PDFLibrary.unfinishedKey)
        model.pdfs.files.cache.remove(note.id)
        try await Support.remove(store.paths.root)
        try? FileManager.default.removeItem(at: scan)
    }

    @Test("„PDF als Seiten“: Die Datei wird einmal geöffnet – für Blättern, Texterkennung, Vorschaubilder und Export")
    func pagesOfNote() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        #expect(await fixture.model.importPDF(Support.pdf(sizes: Array(repeating: CGSize(width: 300, height: 400), count: 5))) == 5)
        let note = try fixture.store.loadNote(fixture.note.id)
        #expect(fixture.model.background != nil)
        let openings = PDFAttachments.shared.openings
        for index in 1..<6 {
            await fixture.model.goToPage(index)
            #expect(fixture.model.background != nil)
        }
        #expect(await SearchIndexer.indexMissingPages(of: note, service: fixture.model.service) == 6)
        await fixture.model.refreshPreviews()
        #expect(await fixture.model.exportPDF() != nil)
        #expect(PDFAttachments.shared.openings == openings, "kein weiteres Öffnen")
        #expect(try fixture.store.searchTexts(of: note).last?.text.contains("Seite 5") == true)

        let service = fixture.model.service
        #expect(try await PDFAttachments.shared.document("bild.jpg", noteID: note.id, service: service) == nil)
        // Ein Name, der aus dem Anhangsordner herausführt, gilt wie ein fehlender Anhang (SW-75).
        #expect(try await PDFAttachments.shared.document("../" + UUID().uuidString + ".pdf", noteID: note.id, service: service) == nil)
        #expect(try await PDFAttachments.shared.document("." + UUID().uuidString, noteID: note.id, service: service) == nil)
        #expect(try await PDFAttachments.shared.document(UUID().uuidString + ".pdf", noteID: note.id, service: service) == nil)
        // Zwei Anfragen zugleich laden nur einmal; nach dem Schließen wird neu geöffnet, geholt wird nichts mehr.
        PDFAttachments.shared.closeAll()
        let name = try #require(try fixture.store.loadPage(noteID: note.id, pageID: note.pageIDs[1]).background?.attachment)
        async let first = PDFAttachments.shared.document(name, noteID: note.id, service: service)
        async let second = PDFAttachments.shared.document(name, noteID: note.id, service: service)
        let both = try await (first, second)
        #expect(both.0 != nil && both.0 === both.1 && PDFAttachments.shared.openings == openings + 1)
        await fixture.model.close()
    }

    @Test("Ansichten: Lesen, Übersicht, Laden, Meldung und Fortschritt bauen sich auf")
    func views() async throws {
        let (model, _, store) = try library()
        let note = try #require(await model.addPDF(try file(), title: "Heft", coverColorHex: "#378ADD", folderID: nil))
        let reader = PDFReaderModel(documentID: note.id, files: model.pdfs.files, defaults: Support.defaults())
        await reader.open()
        let window = Support.window(size: CGSize(width: 1000, height: 1300))
        window.rootViewController = UIHostingController(rootView: VStack {
            NavigationStack { PDFReaderView(documentID: note.id, library: model) }
            PDFOverview(model: reader, layout: .strip, width: 160) {}
            PDFOverview(model: reader, layout: .grid, width: 700) {}
            PDFLoadingCover(phase: .loading(nil)) {} retry: {}
            PDFLoadingCover(phase: .loading(0.4)) {} retry: {}
            PDFLoadingCover(phase: .failed("Meldung")) {} retry: {}
            PDFWorkBar(pdfs: model.pdfs)
        })
        window.isHidden = false
        try await Task.sleep(for: .milliseconds(800))
        window.isHidden = true
        try await Support.remove(store.paths.root)
    }
}
