//
//  ForeignPreviewTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.3)
//
//  Zweck: Belegt SW-27 – die Miniaturen eines Notizbuchs, dessen Seiten
//  ein anderes Gerät geschrieben hat. Das Notizbuch mit drei beschriebenen
//  Seiten wurde auf dem iPad-Simulator mit dem Editor erzeugt und liegt
//  als `Vorlagen/ipad_notizbuch.json` bei den Tests (jede Datei der Notiz
//  mit ihrem Inhalt); die Tests legen es in eine leere Ablage und prüfen,
//  was ein Gerät daraus zeichnet, das die Seiten nie geöffnet hat. Sie
//  laufen auf beiden Simulatoren; gemeint ist der Lauf auf dem iPhone.
//
//  - `ipadNotebookTemplate`: erzeugt die Vorlage neu (nur mit der
//    Umgebungsvariable `SCHREIBWERK_VORLAGE`, auf dem iPad-Simulator).
//
//  Abhängigkeiten: Testing, Foundation, PencilKit, UIKit, SchreibwerkKern,
//  Schreibwerk (PreviewRefresher, PagePreview, NoteEditorModel).
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

/// Notizbuch vom iPad-Simulator als Datei bei den Tests.
struct ForeignNotebook: Codable {
    /// Gerät, auf dem die Vorlage entstand.
    let device: String
    /// Kennung der Notiz.
    let noteID: UUID
    /// Inhalt jeder Datei der Notiz, benannt relativ zum Ordner der Notiz.
    let files: [String: Data]

    /// `true`, wenn dieser Lauf die Vorlage neu erzeugen soll (Umgebungsvariable `SCHREIBWERK_VORLAGE`).
    nonisolated static var isTemplateRun: Bool {
        ProcessInfo.processInfo.environment["SCHREIBWERK_VORLAGE"] != nil
    }

    /// Ort der Vorlage im Quelltext (die Tests laufen im Simulator auf demselben Rechner).
    ///
    /// - Parameter path: Pfad dieser Quelldatei.
    /// - Returns: Adresse der Vorlage.
    static func location(_ path: String = #filePath) -> URL {
        URL(fileURLWithPath: path).deletingLastPathComponent().appendingPathComponent("Vorlagen/ipad_notizbuch.json")
    }

    /// Sammelt alle Dateien eines Ordners mit ihrem Inhalt.
    ///
    /// - Parameter base: Ordner der Notiz.
    /// - Returns: Inhalt je Datei, benannt relativ zum Ordner.
    /// - Throws: Fehler beim Lesen.
    static func collect(under base: URL) throws -> [String: Data] {
        var files: [String: Data] = [:]
        let prefix = base.standardizedFileURL.path.count + 1
        let walker = FileManager.default.enumerator(at: base, includingPropertiesForKeys: [.isRegularFileKey])
        while let url = walker?.nextObject() as? URL {
            if try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true {
                files[String(url.standardizedFileURL.path.dropFirst(prefix))] = try Data(contentsOf: url)
            }
        }
        return files
    }

    /// Liest die Vorlage.
    ///
    /// - Returns: Notizbuch.
    /// - Throws: Fehler beim Lesen.
    static func load() throws -> ForeignNotebook {
        try JSONDecoder().decode(ForeignNotebook.self, from: Data(contentsOf: location()))
    }

    /// Legt das Notizbuch in eine leere Ablage, wie der Anbieter es auf ein anderes Gerät bringt.
    ///
    /// - Parameter skipping: Dateinamen, die (noch) nicht ankommen.
    /// - Returns: Ablage mit eigenem, leerem Vermerk des Geräts, und die Notiz.
    /// - Throws: Fehler der Ablage.
    func unpack(skipping: Set<String> = []) throws -> (store: LibraryStore, note: NoteMetadata) {
        let store = LibraryStore(root: Support.emptyDirectory(), previewLedger: PreviewLedger(directory: Support.emptyDirectory()))
        try store.prepare(now: Date())
        try deliver(to: store) { !skipping.contains(URL(fileURLWithPath: $0).lastPathComponent) }
        return (store, try store.loadNote(noteID))
    }

    /// Liefert Dateien der Notiz nach – mit der Änderungszeit des Geräts, das sie geschrieben hat (eine Stunde früher).
    ///
    /// - Parameters:
    ///   - store: Ablage.
    ///   - wanted: wählt die Dateien nach ihrem Pfad relativ zum Ordner der Notiz aus.
    /// - Throws: Fehler des Dateisystems.
    func deliver(to store: LibraryStore, where wanted: (String) -> Bool) throws {
        let base = store.paths.note(noteID)
        for (name, data) in files where wanted(name) {
            let url = base.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
            try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-3600)], ofItemAtPath: url.path)
        }
    }
}

@Suite("SW-27: Miniaturen von Seiten, die ein anderes Gerät geschrieben hat")
@MainActor
struct ForeignPreviewTests {
    /// Anteil dunkler Bildpunkte in einem Bild – grobes Maß dafür, wie viel Handschrift es zeigt.
    ///
    /// - Parameter image: Bild.
    /// - Returns: Anteil der Bildpunkte, die deutlich dunkler als weiß sind (0…1).
    private func inkShare(_ image: UIImage?) throws -> Double {
        let image = try #require(image?.cgImage)
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try #require(CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        var dark = 0
        for index in stride(from: 0, to: pixels.count, by: 4) where Int(pixels[index]) + Int(pixels[index + 1]) + Int(pixels[index + 2]) < 690 {
            dark += 1
        }
        return Double(dark) / Double(width * height)
    }

    /// Anteil dunkler Bildpunkte in der Miniatur, wie die Seitenübersicht sie lädt.
    ///
    /// - Parameters:
    ///   - pageID: Seite.
    ///   - note: Notiz.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Anteil 0…1.
    private func shownInk(_ pageID: UUID, _ note: NoteMetadata, _ service: LibraryService) async throws -> Double {
        let shown = await PagePreview.read(noteID: note.id, pageID: pageID, service: service)
        #expect(!shown.isPending)
        return try inkShare(shown.image)
    }

    /// Handschrift einer Seite der Vorlage: einige kräftige Linien, je Seite anders.
    ///
    /// - Parameter page: Nummer der Seite ab 0.
    /// - Returns: Zeichnung.
    private func writing(_ page: Int) -> PKDrawing {
        PKDrawing(strokes: (0..<(6 + 3 * page)).map { line in
            let y = CGFloat(80 + 60 * line)
            return Support.stroke([CGPoint(x: 60, y: y), CGPoint(x: 300, y: y + 25), CGPoint(x: 520, y: y)])
        })
    }

    @Test("Vorlage erzeugen: Notizbuch mit drei Seiten, geschrieben mit dem Editor auf dem iPad-Simulator", .enabled(if: ForeignNotebook.isTemplateRun))
    func ipadNotebookTemplate() async throws {
        try #require(UIDevice.current.userInterfaceIdiom == .pad, "die Vorlage entsteht auf dem iPad-Simulator")
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        for page in 0..<3 {
            if page > 0 {
                await model.addPage()
            }
            model.drawingChanged(writing(page))
            await model.flush()
        }
        await model.close()
        let base = fixture.store.paths.note(fixture.note.id)
        let files = try ForeignNotebook.collect(under: base)
        #expect(files.keys.filter { $0.hasSuffix(StoragePaths.previewFile) }.count == 3)
        #expect(files.keys.filter { $0.hasSuffix(StoragePaths.drawingFile) }.count == 3)
        let device = "\(UIDevice.current.name), Maßstab \(Int(UITraitCollection.current.displayScale))"
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        try encoder.encode(ForeignNotebook(device: device, noteID: fixture.note.id, files: files)).write(to: ForeignNotebook.location())
    }

    @Test("Die Vorlage stammt vom iPad und hat drei beschriebene Seiten mit Vorschaubild")
    func template() throws {
        let book = try ForeignNotebook.load()
        #expect(book.device.contains("iPad"))
        let (store, note) = try book.unpack()
        #expect(note.pageIDs.count == 3)
        for pageID in note.pageIDs {
            let drawing = try PreviewRefresher.drawing(from: try #require(try store.loadDrawing(noteID: note.id, pageID: pageID)))
            #expect(drawing.strokes.count >= 6)
            #expect(try inkShare(UIImage(data: try #require(try store.loadPreview(noteID: note.id, pageID: pageID)))) > 0.002)
        }
    }

    @Test("Die Handschrift kommt nach der Beschreibung an: Die zuerst leer gezeichneten Miniaturen werden neu gezeichnet")
    func drawingArrivesLate() async throws {
        let book = try ForeignNotebook.load()
        // Der Anbieter hat erst die Beschreibungen geliefert; Handschrift und Vorschaubilder fehlen noch.
        let (store, note) = try book.unpack(skipping: [StoragePaths.drawingFile, StoragePaths.previewFile])
        let service = LibraryService(store: store)
        let ids = note.pageIDs
        #expect(await PreviewRefresher.refresh(note, service: service) == 3)
        var paper: [UUID: Double] = [:]
        for pageID in ids {
            paper[pageID] = try await shownInk(pageID, note, service)
        }

        // Jetzt kommt die Handschrift – mit der älteren Änderungszeit des iPads.
        try book.deliver(to: store) { $0.hasSuffix(StoragePaths.drawingFile) }
        #expect(store.pagesNeedingPreview(of: note) == ids, "mit dem Vergleich der Zeiten blieben die leeren Miniaturen für immer stehen")
        #expect(await PreviewRefresher.refresh(note, service: service) == 3)
        for pageID in ids {
            let ink = try await shownInk(pageID, note, service)
            #expect(ink > (paper[pageID] ?? 1) + 0.002, "die Miniatur zeigt die Handschrift")
        }
        #expect(await PreviewRefresher.refresh(note, service: service) == 0, "danach ist Ruhe")
    }

    @Test("Vollständig angekommenes Notizbuch: einmal selbst gezeichnet, danach bleibt ein fremdes Vorschaubild stehen")
    func completeNotebook() async throws {
        let book = try ForeignNotebook.load()
        let (store, note) = try book.unpack()
        let service = LibraryService(store: store)
        let ids = note.pageIDs
        var foreign: [UUID: Double] = [:]
        for pageID in ids {
            foreign[pageID] = try await shownInk(pageID, note, service)
        }
        #expect(await PreviewRefresher.refresh(note, service: service) == 3, "dieses Gerät hat die Seiten noch nie gezeichnet")
        for pageID in ids {
            let own = try await shownInk(pageID, note, service)
            #expect(own > (foreign[pageID] ?? 1) * 0.5, "das eigene Bild zeigt dieselbe Handschrift wie das vom iPad")
        }
        // Das iPad liefert sein Vorschaubild erneut; die Seiten selbst sind unverändert.
        try book.deliver(to: store) { $0.hasSuffix(StoragePaths.previewFile) }
        #expect(await PreviewRefresher.refresh(note, service: service) == 0, "sonst brächten sich zwei Geräte gegenseitig zum Zeichnen")

        // Die Übersicht des Editors zeigt die Miniaturen dieses Standes.
        let model = NoteEditorModel(noteID: note.id, service: service, defaults: Support.defaults())
        await model.open()
        #expect(model.pageCount == 3)
        await model.refreshPreviews()
        await Support.renderAndWait(PageOverview(model: model, layout: .grid, width: 390) {}, size: CGSize(width: 390, height: 700), milliseconds: 300)
        await model.close()
    }

    @Test("Unlesbare Handschrift: Es entsteht kein leeres Vorschaubild; der Export bleibt möglich")
    func unreadableDrawing() async throws {
        let book = try ForeignNotebook.load()
        let (store, note) = try book.unpack(skipping: [StoragePaths.previewFile])
        let service = LibraryService(store: store)
        let ids = note.pageIDs
        // Die Handschrift von Seite 2 ist erst zum Teil angekommen.
        try Data("PK-halb".utf8).write(to: store.paths.pageItem(StoragePaths.drawingFile, note.id, ids[1]))
        #expect(await PreviewRefresher.refresh(note, service: service) == 2)
        #expect(try store.loadPreview(noteID: note.id, pageID: ids[1]) == nil)
        #expect(throws: StorageError.self) {
            _ = try PreviewRefresher.drawing(from: Data("PK-halb".utf8))
        }
        let inputs = try await PreviewRefresher.renderInputs(for: ids, noteID: note.id, service: service)
        #expect(inputs.count == 3)
        #expect(inputs[1].drawing == nil)
        #expect(inputs[0].drawing?.strokes.isEmpty == false)

        // Kommt sie ganz an, wird gezeichnet.
        try book.deliver(to: store) { $0.hasSuffix(ids[1].uuidString + "/" + StoragePaths.drawingFile) }
        #expect(await PreviewRefresher.refresh(note, service: service) == 1)
        #expect(try store.loadPreview(noteID: note.id, pageID: ids[1]) != nil)
    }
}
