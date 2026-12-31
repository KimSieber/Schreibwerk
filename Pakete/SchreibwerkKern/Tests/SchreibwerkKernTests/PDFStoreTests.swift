//
//  PDFStoreTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//
//  Zweck: Tests zur Dokumentart „PDF“ in der Ablage und zum Übertragen
//  großer Dateien: Anlegen ohne halbe Stände, eigener Ordner je Art,
//  langsamer Anbieter, Abbruch und Unterbrechung, begrenzter
//  Zwischenspeicher, Konfliktkopien.
//
//  Abhängigkeiten: Testing, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern
import SchreibwerkKernTestSupport

/// Tests zur Dokumentart „PDF“.
@Suite("PDF-Dokumente: Ablage und Übertragung")
struct PDFStoreTests {
    /// Schreibt eine Datei neben die Ablage.
    ///
    /// - Parameters:
    ///   - storage: Test-Ablage.
    ///   - bytes: Größe.
    /// - Returns: Pfad und Inhalt.
    private func source(_ storage: TempStorage, bytes: Int = 3_500_000) throws -> (url: URL, data: Data) {
        let data = Data((0..<bytes).map { UInt8(truncatingIfNeeded: $0 &* 31) })
        let url = storage.root.appendingPathComponent("quelle.bin")
        try data.write(to: url)
        return (url, data)
    }

    /// Sammelt gemeldeten Fortschritt.
    private final class Meter: @unchecked Sendable {
        /// Sperre für die Werte.
        private let lock = NSLock()
        /// Gemeldete Werte.
        private var stored: [Double] = []

        /// Gemeldete Werte in der Reihenfolge ihres Eintreffens.
        var values: [Double] {
            lock.withLock { stored }
        }

        /// Nimmt einen Wert auf.
        ///
        /// - Parameter value: Fortschritt.
        func add(_ value: Double) {
            lock.withLock { stored.append(value) }
        }
    }

    @Test("Anlegen, Bibliothek, Papierkorb, Duplizieren, Umzug und Löschen; die Art gibt es nur im eigenen Ordner")
    func lifecycle() throws {
        let storage = TempStorage(), store = storage.store
        try store.prepare(now: T.at(0))
        let file = try source(storage)
        let note = try store.createPDF(from: file.url, preview: Data("bild".utf8), title: "Altes Heft", coverColorHex: "#378ADD", now: T.at(1))
        #expect(note.kind.place == .documents && !note.kind.isBoard && !note.kind.hasPages)
        #expect(store.place(of: note.id) == .documents && store.place(of: UUID()) == .notes)
        #expect(try store.loadLibrary().notes == [note])
        #expect(try store.loadPDFPreview(note.id) == Data("bild".utf8))
        #expect(try store.pdfEntry(note.id).stamp?.size == file.data.count)
        #expect(LibrarySnapshot(notes: [note]).notes(in: .pdfs) == [note])
        #expect(LibrarySnapshot(notes: [note]).notes(in: .looseNotes).isEmpty)
        #expect(LibrarySection(storageText: LibrarySection.pdfs.storageText) == .pdfs)
        #expect(try store.librarySweep().stamps["Dokumente/" + note.id.uuidString] != nil)

        let moved = try store.updateNote(note.id, now: T.at(2)) { $0.title = "Heft 1987" }
        #expect(try store.loadNote(note.id) == moved && moved.title == "Heft 1987")
        #expect(try store.setTrashed(note.id, trashed: true, now: T.at(3)).isTrashed)
        let copy = try store.duplicateNote(note.id, title: "Kopie", now: T.at(4))
        #expect(store.place(of: copy.id) == .documents && !copy.isTrashed)
        #expect(try Data(contentsOf: store.paths.documentItem(StoragePaths.pdfFile, copy.id)) == file.data)

        let target = TempStorage()
        #expect(try store.copyLibrary(to: target.store, now: T.at(5)) == 2)
        #expect(try target.store.loadLibrary().notes.count == 2)

        // Dieselbe Beschreibung im Ordner der Notizen gilt nicht.
        let stray = UUID()
        try store.files.write(
            try StorageCoding.encode(NoteMetadata(id: stray, kind: .pdf, title: "Irrläufer", coverColorHex: "#378ADD", createdAt: T.at(1), modifiedAt: T.at(1))),
            to: store.paths.noteFile(stray)
        )
        #expect(try store.loadLibrary().unreadable == [stray.uuidString])

        try store.deleteNote(copy.id)
        #expect(try !store.files.isPresent(store.paths.folder(copy.id, in: .documents)))
        #expect(throws: StorageError.notFound(StoragePaths.pdfFile)) { try store.pdfEntry(copy.id) }
    }

    @Test("Scheitert das Anlegen, bleibt nichts Halbes; ein unterbrochenes Dokument wird weggeräumt, ein fertiges nicht")
    func unfinished() throws {
        let storage = TempStorage(), store = storage.store
        try store.prepare(now: T.at(0))
        let missing = storage.root.appendingPathComponent("fehlt.pdf")
        #expect(throws: (any Error).self) { try store.createPDF(from: missing, preview: nil, title: "x", coverColorHex: "#378ADD", now: T.at(1)) }
        #expect(try store.files.entryNames(in: store.paths.directory(.documents)).isEmpty)

        let broken = UUID()
        try store.files.write(Data("halb".utf8), to: store.paths.documentItem(StoragePaths.pdfFile, broken))
        #expect(try store.loadLibrary().pending.map(\.id) == [broken])
        #expect(try store.removeUnfinishedPDF(broken))
        #expect(try store.loadLibrary().pending.isEmpty)
        #expect(try !store.removeUnfinishedPDF(broken))
        let done = try store.createPDF(from: try source(storage, bytes: 10).url, preview: nil, title: "x", coverColorHex: "#378ADD", now: T.at(1))
        #expect(try !store.removeUnfinishedPDF(done.id))
        #expect(try store.loadPDFPreview(done.id) == nil)
    }

    @Test("Kopieren Stück für Stück meldet den Fortschritt; Abbruch und Unterbrechung lassen nichts liegen")
    func copying() throws {
        let storage = TempStorage()
        let file = try source(storage)
        let target = storage.root.appendingPathComponent("ziel.bin")
        let meter = Meter()
        try TransferControl(onProgress: { meter.add($0) }).copy(from: file.url, to: target, allowsClone: false)
        #expect(try Data(contentsOf: target) == file.data)
        #expect(meter.values.count == 4 && meter.values.last == 1 && meter.values == meter.values.sorted())
        try FileManager.default.removeItem(at: target)
        try TransferControl().copy(from: file.url, to: target)
        #expect(try Data(contentsOf: target) == file.data)
        try FileManager.default.removeItem(at: target)

        let holder = Meter()
        nonisolated(unsafe) var control: TransferControl?
        control = TransferControl(onProgress: { value in
            holder.add(value)
            control?.cancel()
        })
        #expect(throws: CancellationError.self) { try control?.copy(from: file.url, to: target, allowsClone: false) }
        #expect(holder.values.count == 1 && control?.isCancelled == true)
        #expect(!FileManager.default.fileExists(atPath: target.path))

        let interrupted = TransferControl()
        interrupted.interrupt()
        #expect(throws: StorageError.notLoaded("quelle.bin")) { try interrupted.copy(from: file.url, to: target) }
        // Nach einer Unterbrechung beginnt der nächste Versuch von vorn; ein Abbruch durch den Nutzer bleibt.
        interrupted.begin(total: 1)
        try interrupted.copy(from: file.url, to: target)
        control?.begin(total: 1)
        #expect(throws: CancellationError.self) { try control?.check("x") }
    }

    @Test("Langsamer Anbieter: Die Frist richtet sich nach der Größe; der Abbruch wirkt schon beim Warten")
    func slowProvider() throws {
        #expect(FileAccess.deadline(20, bytes: 60_000_000) == 320 && FileAccess.deadline(20, bytes: 0) == 20)
        let storage = TempStorage()
        let double = ProviderDouble(root: storage.root)
        let files = FileAccess(backend: double, settings: RefreshSettings(fileDeadline: 0.3))
        let store = LibraryStore(root: storage.root, files: files)
        try store.prepare(now: T.at(0))
        let id = UUID(), content = Data(repeating: 7, count: 400_000)
        double.remoteWrite(content, at: "Dokumente/\(id.uuidString)/datei.pdf", isPlaceholder: true)
        store.files.invalidate()
        #expect(try store.pdfEntry(id).isPlaceholder)
        let target = storage.root.appendingPathComponent("ziel.pdf")

        double.downloadDelay = 60
        #expect(throws: StorageError.notLoaded(StoragePaths.pdfFile)) { try store.fetchPDF(id, to: target, control: TransferControl()) }
        let control = TransferControl()
        store.files.settings.fileDeadline = 30
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.06) { control.cancel() }
        #expect(throws: CancellationError.self) { try store.fetchPDF(id, to: target, control: control) }
        #expect(!FileManager.default.fileExists(atPath: target.path))

        double.downloadDelay = 0.05
        try store.fetchPDF(id, to: target, control: TransferControl())
        #expect(try Data(contentsOf: target) == content)
        #expect(throws: StorageError.notFound(StoragePaths.pdfFile)) { try store.fetchPDF(UUID(), to: target, control: TransferControl()) }
        // Vollständig laden (Duplizieren, Umzug) nimmt denselben Weg.
        let other = UUID()
        double.remoteWrite(content, at: "Dokumente/\(other.uuidString)/datei.pdf", isPlaceholder: true)
        store.files.invalidate()
        try store.files.ensureLoaded(store.paths.folder(other, in: .documents))
        #expect(try !store.pdfEntry(other).isPlaceholder)
    }

    @Test("Im Hintergrund abgebrochene Zugriffe beenden auch eine laufende Übertragung")
    func cancelAll() throws {
        let active = ActiveCoordinations(), coordinator = NSFileCoordinator(), control = TransferControl()
        active.begin(coordinator, transfer: control)
        active.cancelAll()
        #expect(throws: StorageError.notLoaded("x")) { try control.check("x") }
        active.end(coordinator)
        #expect(active.count == 0)
        // Wer sich erst nach dem Ende anmeldet, wird sofort beendet.
        let meter = Meter()
        control.onStop { meter.add(1) }
        #expect(meter.values == [1])
    }

    @Test("Zwischenspeicher: Kopie nach Größe, begrenzt, der Älteste geht zuerst, die gezeigte Kopie bleibt")
    func cache() throws {
        let storage = TempStorage()
        let cache = LocalFileCache(directory: storage.root.appendingPathComponent("PDF"), limit: 250)
        let ids = [UUID(), UUID(), UUID()]
        for (index, id) in ids.enumerated() {
            let part = try cache.partial()
            try Data(repeating: 1, count: 100).write(to: part)
            let url = try cache.adopt(part, as: id)
            try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: Double(1_000 + index))], ofItemAtPath: url.path)
        }
        #expect(cache.existing(ids[0], size: 100) == nil, "die älteste musste weichen")
        #expect(cache.existing(ids[1], size: 100) != nil && cache.existing(ids[1], size: nil) != nil)
        #expect(cache.existing(ids[1], size: 99) == nil, "andere Größe: andere Datei")
        let old = try cache.partial()
        try Data([1]).write(to: old)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 0)], ofItemAtPath: old.path)
        let big = try cache.partial()
        try Data(repeating: 1, count: 900).write(to: big)
        _ = try cache.adopt(big, as: ids[0])
        #expect(cache.existing(ids[0], size: 900) != nil && cache.existing(ids[1], size: nil) == nil && cache.existing(ids[2], size: nil) == nil)
        #expect(!FileManager.default.fileExists(atPath: old.path), "eine liegen gebliebene Teilkopie verschwindet")
        cache.remove(ids[0])
        #expect(cache.existing(ids[0], size: nil) == nil)
    }

    @Test("Konfliktkopien: jüngere Beschreibung gewinnt, Kopien der unveränderlichen Dateien entfallen")
    func conflicts() throws {
        let storage = TempStorage(), store = storage.store
        try store.prepare(now: T.at(0))
        var note = try store.createPDF(from: try source(storage, bytes: 10).url, preview: Data([1]), title: "alt", coverColorHex: "#378ADD", now: T.at(1))
        let folder = store.paths.folder(note.id, in: .documents)
        note.title = "neu"
        note.modifiedAt = T.at(9)
        try store.files.write(try StorageCoding.encode(note), to: folder.appendingPathComponent("dokument 2.json"))
        try store.files.write(Data([2]), to: folder.appendingPathComponent("vorschau 2.jpg"))
        try store.files.write(Data([3]), to: folder.appendingPathComponent("datei 2.pdf"))
        let resolver = ConflictResolver(store: store) { first, _ in first }
        #expect(try resolver.resolveAll(now: T.at(10)).resolved == 3)
        #expect(try store.loadNote(note.id).title == "neu")
        #expect(try store.files.entryNames(in: folder) == ["datei.pdf", "dokument.json", "vorschau.jpg"])
        try store.files.remove(folder.appendingPathComponent("datei.pdf"))
        try store.files.write(Data([3]), to: folder.appendingPathComponent("datei 2.pdf"))
        #expect(try resolver.resolveAll(now: T.at(11)).unresolved == 1, "die einzige Fassung der Datei bleibt liegen")
    }

    @Test("Kennungen der Seiten: fest, verschieden, auch für viele Seiten")
    func pageIDs() {
        #expect(PDFPageID.id(3) == PDFPageID.id(3))
        #expect(Set((0..<1_000).map(PDFPageID.id)).count == 1_000)
    }
}
