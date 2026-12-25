//
//  NoteSyncModelTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.1)
//
//  Geändert: 25.12.2026 (v0.6.1: nicht lesbarer fremder Stand sperrt die Seite, SW-74)
//
//  Zweck: Prüft, dass eine geöffnete Notiz Änderungen übernimmt, die ein
//  anderes Gerät in die Ablage geschrieben hat – Titel, Seitenfolge,
//  Handschrift, Elemente –, dass eigene ungespeicherte Änderungen dabei
//  erhalten bleiben und dass Löschen und Papierkorb gemeldet werden. Das
//  andere Gerät ist in den Tests ein zweiter Zugriff auf denselben Ordner.
//  Außerdem: Zusammenführen dreier Zeichnungsstände, Beobachter der
//  Notizdateien, Übernahme auf der Zeichenfläche.
//
//  Abhängigkeiten: Testing, Foundation, PencilKit, UIKit, SchreibwerkKern,
//  Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import Testing
import UIKit
@testable import Schreibwerk

/// Hilfen für die Tests des Abgleichs.
enum SyncSupport {
    /// Strich, der an der angegebenen Höhe beginnt – je Höhe ein anderer Strich.
    ///
    /// - Parameter y: Höhe des Strichs.
    /// - Returns: kurzer waagerechter Strich.
    static func stroke(_ y: CGFloat) -> PKStroke {
        Support.stroke([CGPoint(x: 30, y: y), CGPoint(x: 120, y: y + 4), CGPoint(x: 220, y: y)])
    }

    /// Höhen der Anfangspunkte aller Striche einer Zeichnung, aufsteigend.
    ///
    /// - Parameter drawing: Zeichnung.
    /// - Returns: gerundete Höhen.
    static func heights(_ drawing: PKDrawing) -> [Int] {
        drawing.strokes.map { Int(($0.path.first?.location.y ?? 0).rounded()) }.sorted()
    }

    /// Liest die Handschrift einer Seite aus der Ablage.
    ///
    /// - Parameters:
    ///   - store: Ablage.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Zeichnung; leer, wenn keine Datei vorhanden ist.
    static func drawing(in store: LibraryStore, _ noteID: UUID, _ pageID: UUID) throws -> PKDrawing {
        try store.loadDrawing(noteID: noteID, pageID: pageID).map { try PKDrawing(data: $0) } ?? PKDrawing()
    }

    /// Schreibt eine Handschrift so in die Ablage, wie es ein anderes Gerät täte.
    ///
    /// - Parameters:
    ///   - heights: Höhen der Striche.
    ///   - store: Ablage.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: geschriebene Zeichnung.
    @discardableResult
    static func write(_ strokes: [PKStroke], to store: LibraryStore, _ noteID: UUID, _ pageID: UUID) throws -> PKDrawing {
        let drawing = PKDrawing(strokes: strokes)
        try store.saveDrawing(drawing.dataRepresentation(), noteID: noteID, pageID: pageID)
        return drawing
    }

    /// Wartet, bis eine Bedingung gilt.
    ///
    /// - Parameters:
    ///   - seconds: längste Wartezeit.
    ///   - condition: Bedingung.
    /// - Returns: `true`, wenn die Bedingung innerhalb der Wartezeit eintrat.
    static func wait(seconds: Double = 8, until condition: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if condition() {
                return true
            }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return condition()
    }
}

@Suite("Zeichnungen dreier Stände zusammenführen")
struct DrawingThreeWayTests {
    @Test("Eigene und fremde neue Striche bleiben; gemeinsame erscheinen einmal")
    func additions() {
        let shared = SyncSupport.stroke(100)
        let mine = SyncSupport.stroke(200)
        let theirs = SyncSupport.stroke(300)
        let base = PKDrawing(strokes: [shared])
        let merged = DrawingMerger.merge(
            base: base, local: PKDrawing(strokes: [shared, mine]), remote: PKDrawing(strokes: [shared, theirs])
        )
        #expect(SyncSupport.heights(merged) == [100, 200, 300])
        #expect(DrawingMerger.key(merged.strokes[2]) == DrawingMerger.key(mine))
        let unchanged = DrawingMerger.merge(base: base, local: base, remote: base)
        #expect(DrawingMerger.isSame(unchanged, base))
        // Derselbe Strich doppelt (etwa nach Kopieren an dieselbe Stelle) bringt das Zusammenführen nicht aus dem Tritt.
        let doubled = PKDrawing(strokes: [shared, shared])
        let kept = DrawingMerger.merge(base: doubled, local: PKDrawing(strokes: [shared, shared, mine]), remote: doubled)
        #expect(SyncSupport.heights(kept) == [100, 100, 200])
        #expect(!DrawingMerger.isSame(merged, base))
        #expect(!DrawingMerger.isSame(PKDrawing(strokes: [mine]), PKDrawing(strokes: [theirs])))
    }

    @Test("Radierte Striche: hier radiert bleibt radiert, dort radiert verschwindet")
    func deletions() {
        let first = SyncSupport.stroke(100)
        let second = SyncSupport.stroke(200)
        let third = SyncSupport.stroke(300)
        let base = PKDrawing(strokes: [first, second, third])
        let merged = DrawingMerger.merge(
            base: base, local: PKDrawing(strokes: [second, third]), remote: PKDrawing(strokes: [first, second])
        )
        #expect(SyncSupport.heights(merged) == [200])
    }

    @Test("Hier verschobene oder umgefärbte Striche bleiben, auch wenn sie dort radiert wurden")
    func localChanges() {
        let original = SyncSupport.stroke(100)
        let other = SyncSupport.stroke(200)
        var moved = original
        moved.transform = CGAffineTransform(translationX: 40, y: 10)
        var recolored = other
        recolored.ink = PKInk(.pen, color: .red)
        let base = PKDrawing(strokes: [original, other])
        let keptMove = DrawingMerger.merge(base: base, local: PKDrawing(strokes: [moved, other]), remote: base)
        #expect(keptMove.strokes[0].transform.tx == 40)
        let keptBoth = DrawingMerger.merge(base: base, local: PKDrawing(strokes: [moved, recolored]), remote: PKDrawing())
        #expect(keptBoth.strokes.count == 2)
        #expect(DrawingMerger.mark(recolored) != DrawingMerger.mark(other))
        #expect(DrawingMerger.isUnchanged(original, since: original))
        #expect(!DrawingMerger.isUnchanged(moved, since: original))
        #expect(!DrawingMerger.isUnchanged(original, since: nil))
        let takenFromRemote = DrawingMerger.merge(base: base, local: base, remote: PKDrawing(strokes: [moved, other]))
        #expect(takenFromRemote.strokes[0].transform.tx == 40)
    }
}

@Suite("Beobachter der Notizdateien")
struct NoteWatcherTests {
    /// Zählt Meldungen des Beobachters.
    final class Counter {
        /// Anzahl der Meldungen.
        var count = 0
    }

    @Test("Mehrere Meldungen werden gebündelt; nach dem Abmelden kommt nichts mehr")
    func bundling() async throws {
        let directory = Support.emptyDirectory()
        let counter = Counter()
        let watcher = NoteWatcher(directory: directory) { counter.count += 1 }
        watcher.signal()
        try await Task.sleep(for: .milliseconds(500))
        #expect(counter.count == 0)
        watcher.start()
        watcher.start()
        watcher.presentedItemDidChange()
        watcher.presentedSubitemDidChange(at: directory)
        watcher.presentedSubitemDidAppear(at: directory)
        watcher.presentedSubitem(at: directory, didMoveTo: directory)
        watcher.presentedItemDidMove(to: directory)
        watcher.accommodatePresentedItemDeletion { _ in }
        watcher.accommodatePresentedSubitemDeletion(at: directory) { _ in }
        #expect(await SyncSupport.wait { counter.count == 1 })
        try await Task.sleep(for: .milliseconds(400))
        #expect(counter.count == 1)
        watcher.signal()
        watcher.stop()
        watcher.stop()
        try await Task.sleep(for: .milliseconds(500))
        #expect(counter.count == 1)
    }

    @Test("Eine geschriebene Datei im Ordner wird gemeldet")
    func fileChange() async throws {
        let directory = Support.emptyDirectory()
        let counter = Counter()
        let watcher = NoteWatcher(directory: directory) { counter.count += 1 }
        watcher.start()
        try await Task.sleep(for: .milliseconds(300))
        try FileAccess().write(Data("neu".utf8), to: directory.appendingPathComponent("notiz.json"))
        #expect(await SyncSupport.wait { counter.count >= 1 })
        watcher.stop()
    }
}

@Suite("Geöffnete Notiz übernimmt Änderungen anderer Geräte")
struct NoteSyncModelTests {
    @Test("Titel, Papier und neue Seiten erscheinen sofort; ohne Änderung geschieht nichts")
    func noteAndPages() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.syncFromStorage()
        await model.open()
        let shown = try #require(model.currentPageID)
        let version = model.contentVersion
        await model.syncFromStorage()
        #expect(fixture.recorder.notes.isEmpty)

        let renamed = try fixture.store.updateNote(fixture.note.id, now: Date()) {
            $0.title = "Biologie: Der Zellkern"
            $0.defaultPaper.style = .squared
        }
        let added = try fixture.store.addPage(to: fixture.note.id, now: Date())
        try fixture.store.savePreview(Data([1, 2, 3]), noteID: fixture.note.id, pageID: added.page.id)
        let stamp = model.previewStamp
        await model.syncFromStorage()
        #expect(model.note?.title == renamed.title)
        #expect(model.note?.defaultPaper.style == .squared)
        #expect(model.pageCount == 2)
        #expect(model.currentPageID == shown)
        #expect(model.contentVersion == version)
        #expect(model.previewStamp != stamp)
        #expect(fixture.recorder.notes.last?.title == renamed.title)
        #expect(model.externalNotice == nil)
        #expect(model.errorMessage == nil)

        let moved = try fixture.store.movePage(noteID: fixture.note.id, pageID: added.page.id, to: 0, now: Date())
        await model.syncFromStorage()
        #expect(moved.pageIDs.first == added.page.id)
        #expect(model.currentPageID == shown)
        #expect(model.pageIndex == 1)
    }

    @Test("Beobachter und regelmäßige Prüfung übernehmen Änderungen ohne Zutun")
    func automatic() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        fixture.model.startWatching()
        _ = try fixture.store.updateNote(fixture.note.id, now: Date()) { $0.title = "Von nebenan" }
        #expect(await SyncSupport.wait { fixture.model.note?.title == "Von nebenan" })
        fixture.model.stopWatching()
        _ = try fixture.store.updateNote(fixture.note.id, now: Date()) { $0.title = "Unbeobachtet" }
        try await Task.sleep(for: .milliseconds(800))
        #expect(fixture.model.note?.title == "Von nebenan")
        fixture.model.startWatching()
        #expect(await SyncSupport.wait { fixture.model.note?.title == "Unbeobachtet" })
        await fixture.model.close()
    }

    @Test("Fremde Striche kommen zur gezeigten Seite hinzu; eigene ungespeicherte bleiben")
    func drawingMerge() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        let noteID = fixture.note.id

        try SyncSupport.write([SyncSupport.stroke(100)], to: fixture.store, noteID, pageID)
        await model.syncFromStorage()
        #expect(SyncSupport.heights(model.drawing) == [100])
        let untouched = try fixture.store.loadDrawing(noteID: noteID, pageID: pageID)
        await model.flush()
        #expect(try fixture.store.loadDrawing(noteID: noteID, pageID: pageID) == untouched)

        model.drawingChanged(PKDrawing(strokes: model.drawing.strokes + [SyncSupport.stroke(200)]))
        try SyncSupport.write([SyncSupport.stroke(100), SyncSupport.stroke(300)], to: fixture.store, noteID, pageID)
        await model.syncFromStorage()
        #expect(model.drawing.strokes.count == 3)
        await model.flush()
        #expect(try SyncSupport.drawing(in: fixture.store, noteID, pageID).strokes.count == 3)

        let kept = model.drawing.strokes
        model.drawingChanged(PKDrawing(strokes: Array(kept.dropFirst())))
        try SyncSupport.write(kept + [SyncSupport.stroke(400)], to: fixture.store, noteID, pageID)
        await model.syncFromStorage()
        #expect(model.drawing.strokes.count == 3)
        #expect(SyncSupport.heights(model.drawing).contains(400))
        await model.flush()
        #expect(try SyncSupport.drawing(in: fixture.store, noteID, pageID).strokes.count == 3)

        try SyncSupport.write([], to: fixture.store, noteID, pageID)
        await model.syncFromStorage()
        #expect(model.drawing.strokes.isEmpty)
    }

    @Test("Speichern überschreibt keinen fremden Stand, sondern führt erst zusammen")
    func guardedSave() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        let noteID = fixture.note.id
        model.drawingChanged(PKDrawing(strokes: [SyncSupport.stroke(100)]))
        try SyncSupport.write([SyncSupport.stroke(500)], to: fixture.store, noteID, pageID)
        await model.flush()
        #expect(SyncSupport.heights(model.drawing) == [100, 500])
        #expect(SyncSupport.heights(try SyncSupport.drawing(in: fixture.store, noteID, pageID)) == [100, 500])

        model.drawingChanged(PKDrawing(strokes: model.drawing.strokes + [SyncSupport.stroke(200)]))
        try fixture.store.files.write(Data("kaputt".utf8), to: fixture.store.paths.pageItem(StoragePaths.drawingFile, noteID, pageID))
        await model.flush()
        // Der fremde Stand ist nicht lesbar (SW-74): Er bleibt, wie er ist. Die Seite ist gesperrt und zeigt nur den eigenen
        // Strich, den das Gerät zurückhält.
        #expect(model.isDrawingUnreadable)
        #expect(SyncSupport.heights(model.drawing) == [200])
        #expect(model.errorMessage?.contains("nicht gelesen werden") == true)
        #expect(try fixture.store.loadDrawing(noteID: noteID, pageID: pageID) == Data("kaputt".utf8))
        await model.syncFromStorage()
        #expect(SyncSupport.heights(model.drawing) == [200])
        #expect(try fixture.store.loadDrawing(noteID: noteID, pageID: pageID) == Data("kaputt".utf8))
    }

    @Test("Während des Schreibens wartet das Zusammenführen auf eine Schreibpause")
    func waitsForIdleCanvas() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        let noteID = fixture.note.id
        var isIdle = false
        var pending = 0
        var shown: [PKDrawing] = []
        model.isCanvasIdle = { isIdle }
        model.onRemoteDrawingPending = { pending += 1 }
        model.onDrawingMerged = { shown.append($0) }

        try SyncSupport.write([SyncSupport.stroke(100)], to: fixture.store, noteID, pageID)
        await model.syncFromStorage()
        #expect(pending == 1)
        #expect(model.drawing.strokes.isEmpty)
        model.drawingChanged(PKDrawing(strokes: [SyncSupport.stroke(200)]))
        try await Task.sleep(for: .milliseconds(1300))
        #expect(SyncSupport.heights(try SyncSupport.drawing(in: fixture.store, noteID, pageID)) == [100])
        isIdle = true
        model.mergeRemoteDrawing()
        model.mergeRemoteDrawing()
        #expect(shown.count == 1)
        #expect(SyncSupport.heights(model.drawing) == [100, 200])
        #expect(await SyncSupport.wait { (try? SyncSupport.drawing(in: fixture.store, noteID, pageID).strokes.count) == 2 })

        isIdle = false
        model.drawingChanged(PKDrawing(strokes: model.drawing.strokes + [SyncSupport.stroke(300)]))
        try SyncSupport.write(model.drawing.strokes.dropLast() + [SyncSupport.stroke(400)], to: fixture.store, noteID, pageID)
        try await Task.sleep(for: .milliseconds(1300))
        #expect(pending == 2)
        #expect(model.drawing.strokes.count == 3)
        await model.flush()
        #expect(model.drawing.strokes.count == 4)
        #expect(shown.count == 2)
        #expect(try SyncSupport.drawing(in: fixture.store, noteID, pageID).strokes.count == 4)
    }

    @Test("Konfliktkopie der Handschrift wird bei geöffneter Notiz aufgelöst und übernommen")
    func conflictCopy() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        let noteID = fixture.note.id
        model.drawingChanged(PKDrawing(strokes: [SyncSupport.stroke(100)]))
        await model.flush()
        let copy = fixture.store.paths.page(noteID, pageID).appendingPathComponent("zeichnung (Konflikt).data")
        try fixture.store.files.write(PKDrawing(strokes: [SyncSupport.stroke(600)]).dataRepresentation(), to: copy)
        await model.syncFromStorage()
        #expect(SyncSupport.heights(model.drawing) == [100, 600])
        #expect(!fixture.store.files.exists(copy))
    }

    @Test("Elemente der gezeigten Seite: fremde kommen hinzu, eigene bleiben")
    func pageElements() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        let noteID = fixture.note.id
        let picture = Support.picture()
        let attachment = try fixture.store.addAttachment(picture.data, fileExtension: "png", noteID: noteID)
        var remote = try fixture.store.loadPage(noteID: noteID, pageID: pageID)
        let theirs = PageElement.text(frame: PageFrame(x: 40, y: 40, width: 200, height: 40), text: "Vom iPhone")
        let image = PageElement.image(frame: PageFrame(x: 40, y: 200, width: 80, height: 40), attachment: attachment)
        remote.elements = [theirs, image]
        remote.paper.style = .dotted
        remote.modifiedAt = Date().addingTimeInterval(5)
        try fixture.store.savePage(remote, noteID: noteID)
        let written = try fixture.store.loadPage(noteID: noteID, pageID: pageID)
        let version = model.pageVersion
        await model.syncFromStorage()
        #expect(model.page?.elements == [theirs, image])
        #expect(model.page?.paper.style == .dotted)
        #expect(model.images[attachment] != nil)
        #expect(model.pageVersion > version)
        await model.flush()
        #expect(try fixture.store.loadPage(noteID: noteID, pageID: pageID) == written)
        #expect(model.page == written)

        var second = remote
        let later = PageElement.text(frame: PageFrame(x: 40, y: 400, width: 200, height: 40), text: "Noch eins")
        second.elements.append(later)
        second.modifiedAt = Date().addingTimeInterval(10)
        try fixture.store.savePage(second, noteID: noteID)
        let mine = PageElement.text(frame: PageFrame(x: 300, y: 40, width: 200, height: 40), text: "Vom iPad")
        model.updateElements([theirs, image, mine])
        await model.flush()
        let stored = try fixture.store.loadPage(noteID: noteID, pageID: pageID)
        #expect(Set(stored.elements.map(\.id)) == Set([theirs.id, image.id, later.id, mine.id]))
        #expect(model.page?.elements.count == 4)
        await model.syncFromStorage()
        #expect(model.page == stored)
    }

    @Test("Notiz im Papierkorb eines anderen Geräts: Hinweis, Wiederherstellen")
    func trashedElsewhere() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        _ = try fixture.store.setTrashed(fixture.note.id, trashed: true, now: Date())
        await model.syncFromStorage()
        #expect(model.externalNotice == .trashed)
        #expect(model.note?.isTrashed == true)
        await model.restoreFromTrash()
        #expect(model.externalNotice == nil)
        #expect(try !fixture.store.loadNote(fixture.note.id).isTrashed)
        #expect(model.note?.isTrashed == false)

        _ = try fixture.store.setTrashed(fixture.note.id, trashed: true, now: Date())
        await model.syncFromStorage()
        #expect(model.externalNotice == .trashed)
        _ = try fixture.store.setTrashed(fixture.note.id, trashed: false, now: Date())
        await model.syncFromStorage()
        #expect(model.externalNotice == nil)
        _ = try fixture.store.setTrashed(fixture.note.id, trashed: true, now: Date())
        await model.syncFromStorage()
        model.dismissNotice()
        #expect(model.externalNotice == nil)
    }

    @Test("Woanders gelöschte Notiz: nichts wird geschrieben, bis der Nutzer sie behält")
    func deletedElsewhere() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        model.deletionGrace = .zero
        await model.open()
        let pageID = try #require(model.currentPageID)
        let noteID = fixture.note.id
        await model.keepDeletedNote()
        model.drawingChanged(PKDrawing(strokes: [SyncSupport.stroke(100)]))
        try fixture.store.deleteNote(noteID)
        await model.syncFromStorage()
        #expect(model.externalNotice == .deleted)
        #expect(model.isSuspended)
        await model.flush()
        await model.syncFromStorage()
        #expect(!fixture.store.files.exists(fixture.store.paths.note(noteID)))

        await model.keepDeletedNote()
        #expect(model.externalNotice == nil)
        #expect(!model.isSuspended)
        let restored = try fixture.store.loadNote(noteID)
        #expect(restored.pageIDs == [pageID])
        #expect(restored.title == fixture.note.title)
        #expect(try SyncSupport.drawing(in: fixture.store, noteID, pageID).strokes.count == 1)
        #expect(model.currentPageID == pageID)
        model.drawingChanged(PKDrawing(strokes: model.drawing.strokes + [SyncSupport.stroke(200)]))
        await model.flush()
        #expect(try SyncSupport.drawing(in: fixture.store, noteID, pageID).strokes.count == 2)
        await model.syncFromStorage()
        #expect(model.externalNotice == nil)
    }

    @Test("Fehlt die Notiz nur kurz, geht es ohne Rückfrage weiter; Schließen sichert Ungespeichertes")
    func brieflyMissing() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        model.deletionGrace = .seconds(60)
        await model.open()
        let pageID = try #require(model.currentPageID)
        let noteID = fixture.note.id
        let noteFile = fixture.store.paths.noteFile(noteID)
        let content = try fixture.store.files.read(noteFile)
        try fixture.store.files.remove(noteFile)
        await model.syncFromStorage()
        #expect(model.isSuspended)
        #expect(model.externalNotice == nil)
        model.drawingChanged(PKDrawing(strokes: [SyncSupport.stroke(100)]))
        model.updateElements([PageElement.text(frame: PageFrame(x: 40, y: 40, width: 200, height: 40), text: "Wartet")])
        await model.flush()
        #expect(try fixture.store.loadDrawing(noteID: noteID, pageID: pageID) == nil)
        try fixture.store.files.write(content, to: noteFile)
        await model.syncFromStorage()
        #expect(!model.isSuspended)
        await model.flush()
        #expect(try SyncSupport.drawing(in: fixture.store, noteID, pageID).strokes.count == 1)
        #expect(try fixture.store.loadPage(noteID: noteID, pageID: pageID).elements.count == 1)

        try fixture.store.files.remove(noteFile)
        await model.syncFromStorage()
        #expect(model.isSuspended)
        model.drawingChanged(PKDrawing(strokes: model.drawing.strokes + [SyncSupport.stroke(200)]))
        await model.close()
        #expect(!model.isSuspended)
        #expect(try fixture.store.loadNote(noteID).pageIDs == [pageID])
        #expect(try SyncSupport.drawing(in: fixture.store, noteID, pageID).strokes.count == 2)

        let untouched = try EditorFixture()
        untouched.model.deletionGrace = .seconds(60)
        await untouched.model.open()
        try untouched.store.deleteNote(untouched.note.id)
        await untouched.model.syncFromStorage()
        await untouched.model.close()
        #expect(untouched.model.externalNotice == .deleted)
        #expect(!untouched.store.files.exists(untouched.store.paths.note(untouched.note.id)))
    }

    @Test("Gezeigte Seite woanders gelöscht: ohne eigene Änderung erscheint die Nachbarseite")
    func pageDeletedElsewhere() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        model.deletionGrace = .zero
        await model.open()
        await model.addPage()
        let first = fixture.note.pageIDs[0]
        let second = try #require(model.currentPageID)
        #expect(second != first)
        _ = try fixture.store.removePage(noteID: fixture.note.id, pageID: second, now: Date())
        await model.syncFromStorage()
        #expect(model.currentPageID == first)
        #expect(model.pageCount == 1)
        #expect(model.errorMessage != nil)
    }

    @Test("Gezeigte Seite woanders gelöscht: mit eigener Änderung bleibt sie erhalten")
    func pageDeletedWhileEditing() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        model.deletionGrace = .zero
        await model.open()
        await model.addPage()
        let noteID = fixture.note.id
        let second = try #require(model.currentPageID)
        model.drawingChanged(PKDrawing(strokes: [SyncSupport.stroke(100)]))
        _ = try fixture.store.removePage(noteID: noteID, pageID: second, now: Date())
        await model.syncFromStorage()
        #expect(model.currentPageID == second)
        #expect(model.pageCount == 2)
        #expect(model.pageIndex == 1)
        #expect(model.errorMessage != nil)
        #expect(try fixture.store.loadNote(noteID).pageIDs.last == second)
        #expect(try SyncSupport.drawing(in: fixture.store, noteID, second).strokes.count == 1)
        model.errorMessage = nil
        await model.flush()
        await model.syncFromStorage()
        #expect(model.errorMessage == nil)

        let single = try EditorFixture()
        single.model.deletionGrace = .zero
        await single.model.open()
        let only = try #require(single.model.currentPageID)
        try single.store.files.remove(single.store.paths.page(single.note.id, only))
        _ = try single.store.updateNote(single.note.id, now: Date()) { $0.pageIDs = [] }
        await single.model.syncFromStorage()
        #expect(single.model.currentPageID == only)
        #expect(single.model.errorMessage == nil)
        #expect(try single.store.loadNote(single.note.id).pageIDs == [only])
    }

    @Test("Seite fehlt in der Notiz, ist aber vorhanden: Sie bleibt und kommt nach der Wartezeit zurück in die Notiz")
    func pageUnlisted() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        model.deletionGrace = .seconds(60)
        await model.open()
        await model.addPage()
        let noteID = fixture.note.id
        let first = fixture.note.pageIDs[0]
        let second = try #require(model.currentPageID)
        _ = try fixture.store.updateNote(noteID, now: Date()) { $0.pageIDs = [first] }
        await model.syncFromStorage()
        #expect(model.currentPageID == second)
        #expect(model.pageCount == 2)
        #expect(try fixture.store.loadNote(noteID).pageIDs == [first])
        model.deletionGrace = .zero
        await model.syncFromStorage()
        #expect(model.currentPageID == second)
        #expect(try fixture.store.loadNote(noteID).pageIDs == [first, second])
        #expect(model.errorMessage == nil)
    }

    @Test("Seite steht noch in der Notiz, ihre Datei fehlt: Sie bleibt; die Handschrift wird neu geschrieben")
    func pageFileMissing() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        model.deletionGrace = .zero
        await model.open()
        await model.addPage()
        let noteID = fixture.note.id
        let second = try #require(model.currentPageID)
        model.drawingChanged(PKDrawing(strokes: [SyncSupport.stroke(100)]))
        await model.flush()
        try fixture.store.files.remove(fixture.store.paths.page(noteID, second))
        await model.syncFromStorage()
        #expect(model.currentPageID == second)
        #expect(model.pageCount == 2)
        #expect(await SyncSupport.wait { (try? SyncSupport.drawing(in: fixture.store, noteID, second).strokes.count) == 1 })
        _ = try fixture.store.updateNote(noteID, now: Date()) { $0.pageIDs.removeAll { $0 == second } }
        await model.syncFromStorage()
        #expect(model.currentPageID == second)
        #expect(try fixture.store.loadNote(noteID).pageIDs.contains(second))
        #expect(try fixture.store.loadPage(noteID: noteID, pageID: second).id == second)

        model.drawingChanged(PKDrawing(strokes: model.drawing.strokes + [SyncSupport.stroke(200)]))
        try fixture.store.files.remove(fixture.store.paths.pageItem(StoragePaths.drawingFile, noteID, second))
        await model.flush()
        #expect(try SyncSupport.drawing(in: fixture.store, noteID, second).strokes.count == 2)
    }
}

@Suite("Zeichenfläche übernimmt fremde Striche")
struct CanvasSyncTests {
    @Test("In einer Schreibpause sofort, sonst nach dem Absetzen; Rückgängig wird geleert")
    func idle() async throws {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        let recorder = CanvasRecorder()
        view.delegate = recorder
        let window = Support.host(view)
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .blank, background: nil, drawing: PKDrawing())
        try await Task.sleep(for: .milliseconds(450))
        #expect(view.isIdle)
        var runs = 0
        view.whenIdle { runs += 1 }
        #expect(runs == 1)

        view.track(.began, at: CGPoint(x: 10, y: 10), time: 0)
        #expect(!view.isIdle)
        view.whenIdle { runs += 10 }
        view.whenIdle { runs += 1 }
        view.runIdleActionIfPossible()
        #expect(runs == 1)
        view.track(.ended, at: CGPoint(x: 10, y: 10), time: 0.1)
        #expect(!view.isIdle)
        #expect(await SyncSupport.wait { runs == 2 })
        view.runIdleActionIfPossible()
        #expect(runs == 2)

        view.canvasViewDidBeginUsingTool(view.canvas)
        #expect(!view.isIdle)
        view.canvasViewDidEndUsingTool(view.canvas)
        #expect(!view.isIdle)

        view.setDrawing(PKDrawing(strokes: [SyncSupport.stroke(100)]), undoingTo: PKDrawing())
        try await Task.sleep(for: .milliseconds(100))
        #expect(view.canUndo)
        let changes = recorder.drawingChanges
        view.adoptExternalDrawing(PKDrawing(strokes: [SyncSupport.stroke(100), SyncSupport.stroke(200)]))
        #expect(view.canvas.drawing.strokes.count == 2)
        #expect(recorder.drawingChanges == changes)
        #expect(!view.canUndo)
        window.isHidden = true
    }

    @Test("Vermittler: fremde Striche erscheinen auf der Fläche, ohne als eigene Änderung zu gelten")
    func coordinator() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        let proxy = CanvasProxy()
        let coordinator = PageCanvas.Coordinator(model: model, toolbox: ToolboxStore(defaults: fixture.defaults), proxy: proxy)
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        view.delegate = coordinator
        let window = Support.host(view)
        proxy.view = view
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        coordinator.connect(view)
        try await Task.sleep(for: .milliseconds(450))
        #expect(model.isCanvasIdle?() == true)

        try SyncSupport.write([SyncSupport.stroke(100)], to: fixture.store, fixture.note.id, pageID)
        await model.syncFromStorage()
        #expect(view.canvas.drawing.strokes.count == 1)
        #expect(model.drawing.strokes.count == 1)

        view.track(.began, at: CGPoint(x: 10, y: 10), time: 0)
        try SyncSupport.write([SyncSupport.stroke(100), SyncSupport.stroke(200)], to: fixture.store, fixture.note.id, pageID)
        await model.syncFromStorage()
        #expect(view.canvas.drawing.strokes.count == 1)
        view.track(.ended, at: CGPoint(x: 10, y: 10), time: 0.1)
        #expect(await SyncSupport.wait { view.canvas.drawing.strokes.count == 2 })
        #expect(model.drawing.strokes.count == 2)
        window.isHidden = true
    }

    @Test("Ein Element in Arbeit behält seinen Stand, wenn von außen ein anderer kommt")
    func activeElement() throws {
        let view = PageElementsView(frame: CGRect(x: 0, y: 0, width: 595, height: 842))
        view.isEditingEnabled = true
        let window = Support.host(view, size: CGSize(width: 595, height: 842))
        let image = PageElement.image(frame: PageFrame(x: 100, y: 100, width: 200, height: 100), attachment: "a.jpg")
        let text = PageElement.text(frame: PageFrame(x: 100, y: 300, width: 200, height: 40), text: "Text")
        view.show([image, text], images: [:])
        #expect(view.activeID == nil)
        #expect(view.keepingActiveElement(in: [text]) == [text])
        view.select(image.id)
        view.drag(image.id, translation: .zero, state: .began, resizing: false)
        view.drag(image.id, translation: CGPoint(x: 30, y: 0), state: .changed, resizing: false)
        #expect(view.activeID == image.id)
        var foreign = image
        foreign.frame = PageFrame(x: 0, y: 0, width: 50, height: 25)
        var changedText = text
        changedText.text = "Von nebenan"
        view.show([foreign, changedText], images: [:])
        #expect(view.elements.first { $0.id == image.id }?.frame.x == 130)
        #expect(view.elements.first { $0.id == text.id }?.text == "Von nebenan")
        view.show([changedText], images: [:])
        #expect(view.elements.count == 2)
        view.drag(image.id, translation: CGPoint(x: 30, y: 0), state: .ended, resizing: false)
        #expect(view.activeID == nil)
        view.show([changedText], images: [:])
        #expect(view.elements == [changedText])
        window.isHidden = true
    }
}
