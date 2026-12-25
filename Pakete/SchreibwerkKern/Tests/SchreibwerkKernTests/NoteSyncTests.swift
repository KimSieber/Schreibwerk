//
//  NoteSyncTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.1)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Prüft den Abgleich einer geöffneten Notiz mit der Ablage –
//  Stände der Dateien, Stand der Notiz in der Ablage, geschütztes
//  Schreiben, Wiederherstellen und das Zusammenführen dreier Stände einer
//  Seitenbeschreibung.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern.
//

import Foundation
import Testing
@testable import SchreibwerkKern

@Suite("Abgleich der geöffneten Notiz")
struct NoteSyncTests {
    /// Legt eine Notiz mit einer Seite an.
    ///
    /// - Parameter temp: Test-Ablage.
    /// - Returns: Notiz und Kennung ihrer ersten Seite.
    private func note(in temp: TempStorage) throws -> (note: NoteMetadata, pageID: UUID) {
        try temp.store.prepare(now: T.at(0))
        let note = try temp.store.createNote(kind: .notebook, title: "Bio", coverColorHex: "#378ADD", now: T.at(1))
        return (note, note.pageIDs[0])
    }

    @Test("Stände der Dateien: Änderung, neue Datei, Anhänge und Verstecktes bleiben außen vor")
    func stamps() throws {
        let temp = TempStorage()
        let (note, pageID) = try note(in: temp)
        let first = try temp.store.noteStamps(note.id)
        #expect(Set(first.keys) == ["notiz.json", "Seiten/\(pageID.uuidString)/seite.json"])
        #expect(try temp.store.noteStamps(note.id) == first)
        #expect(try temp.store.noteStamps(UUID()).isEmpty)

        _ = try temp.store.addAttachment(Data("bild".utf8), fileExtension: "jpg", noteID: note.id)
        try temp.writeRaw("x", to: temp.store.paths.note(note.id).appendingPathComponent(".versteckt"))
        try temp.writeRaw("x", to: temp.store.paths.note(note.id).appendingPathComponent(".ordner/datei.txt"))
        #expect(try temp.store.noteStamps(note.id) == first)

        try temp.store.saveDrawing(Data("abc".utf8), noteID: note.id, pageID: pageID)
        let second = try temp.store.noteStamps(note.id)
        #expect(second.count == 3)
        #expect(second["Seiten/\(pageID.uuidString)/zeichnung.data"]?.size == 3)
        try temp.store.saveDrawing(Data("abcdef".utf8), noteID: note.id, pageID: pageID)
        #expect(try temp.store.noteStamps(note.id) != second)

        let file = temp.store.paths.pageItem(StoragePaths.drawingFile, note.id, pageID)
        #expect(temp.store.files.stamp(file)?.size == 6)
        #expect(temp.store.files.stamp(temp.root.appendingPathComponent("fehlt")) == nil)
        #expect(FileAccess.stamp(from: [:]) == nil)
        #expect(FileAccess.stamp(from: [.modificationDate: T.at(5)]) == FileStamp(modified: T.at(5), size: 0))
    }

    @Test("Stand in der Ablage: Notiz, vorhandene Seiten, Inhalt der gefragten Seite")
    func diskState() throws {
        let temp = TempStorage()
        let (note, pageID) = try note(in: temp)
        let second = try temp.store.addPage(to: note.id, now: T.at(2))
        try temp.store.saveDrawing(Data("abc".utf8), noteID: note.id, pageID: pageID)

        let state = try temp.store.diskState(noteID: note.id, pageID: pageID)
        #expect(state.note == second.note)
        #expect(state.existingPageIDs == [pageID, second.page.id])
        #expect(state.page?.id == pageID)
        #expect(state.drawing == Data("abc".utf8))
        #expect(try state.stamps == temp.store.noteStamps(note.id))

        let plain = try temp.store.diskState(noteID: note.id, pageID: nil)
        #expect(plain.page == nil)
        #expect(plain.drawing == nil)
        let unknown = try temp.store.diskState(noteID: note.id, pageID: UUID())
        #expect(unknown.note != nil)
        #expect(unknown.page == nil)

        try temp.store.files.remove(temp.store.paths.noteFile(note.id))
        let gone = try temp.store.diskState(noteID: note.id, pageID: pageID)
        #expect(gone.note == nil)
        #expect(gone.existingPageIDs.isEmpty)
        #expect(!gone.stamps.isEmpty)
        #expect(try temp.store.diskState(noteID: UUID(), pageID: nil) == NoteDiskState())

        try temp.writeRaw("kaputt", to: temp.store.paths.noteFile(note.id))
        #expect(throws: StorageError.unreadable("notiz.json")) { try temp.store.diskState(noteID: note.id, pageID: pageID) }
    }

    @Test("Handschrift wird nur über den bekannten Stand geschrieben")
    func guardedDrawing() throws {
        let temp = TempStorage()
        let (note, pageID) = try note(in: temp)
        let one = Data("eins".utf8), two = Data("zwei!".utf8), foreign = Data("fremd".utf8)

        let first = try temp.store.saveDrawing(one, replacing: nil, noteID: note.id, pageID: pageID)
        guard case .written(let stamp) = first else {
            Issue.record("erstes Schreiben abgelehnt")
            return
        }
        #expect(stamp?.size == 4)
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: pageID) == one)

        // Bekannter Stand der Datei: ohne Lesen schreiben.
        let second = try temp.store.saveDrawing(two, replacing: one, knownStamp: stamp, noteID: note.id, pageID: pageID)
        #expect(second != .changedElsewhere(one))
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: pageID) == two)
        // Stand der Datei unbekannt oder veraltet, Inhalt aber der bekannte: schreiben.
        let third = try temp.store.saveDrawing(one, replacing: two, noteID: note.id, pageID: pageID)
        #expect(third != .changedElsewhere(two))
        let fourth = try temp.store.saveDrawing(two, replacing: one, knownStamp: stamp, noteID: note.id, pageID: pageID)
        #expect(fourth != .changedElsewhere(one))
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: pageID) == two)

        // Ein anderes Gerät hat geschrieben: nichts überschreiben, fremden Stand liefern.
        try temp.store.saveDrawing(foreign, noteID: note.id, pageID: pageID)
        let refused = try temp.store.saveDrawing(one, replacing: two, knownStamp: stamp, noteID: note.id, pageID: pageID)
        #expect(refused == .changedElsewhere(foreign))
        let refusedAgain = try temp.store.saveDrawing(one, replacing: nil, noteID: note.id, pageID: pageID)
        #expect(refusedAgain == .changedElsewhere(foreign))
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: pageID) == foreign)

        // Die Datei ist inzwischen verschwunden.
        try temp.store.files.remove(temp.store.paths.pageItem(StoragePaths.drawingFile, note.id, pageID))
        let vanished = try temp.store.saveDrawing(one, replacing: foreign, noteID: note.id, pageID: pageID)
        #expect(vanished == .changedElsewhere(nil))
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: pageID) == nil)
    }

    @Test("Seitenbeschreibung wird nur über den bekannten Stand geschrieben")
    func guardedPage() throws {
        let temp = TempStorage()
        let (note, pageID) = try note(in: temp)
        let known = try temp.store.loadPage(noteID: note.id, pageID: pageID)
        var mine = known
        mine.paper.style = .squared
        let first = try temp.store.savePage(mine, replacing: known, noteID: note.id)
        #expect(first == .written)
        #expect(try temp.store.loadPage(noteID: note.id, pageID: pageID) == mine)

        var theirs = mine
        theirs.paper.style = .dotted
        try temp.store.savePage(theirs, noteID: note.id)
        var next = mine
        next.modifiedAt = T.at(9)
        let refused = try temp.store.savePage(next, replacing: mine, noteID: note.id)
        #expect(refused == .changedElsewhere(theirs))
        #expect(try temp.store.loadPage(noteID: note.id, pageID: pageID) == theirs)

        try temp.store.files.remove(temp.store.paths.pageItem(StoragePaths.pageFile, note.id, pageID))
        let vanished = try temp.store.savePage(next, replacing: theirs, noteID: note.id)
        #expect(vanished == .changedElsewhere(nil))
        let fresh = try temp.store.savePage(next, replacing: nil, noteID: note.id)
        #expect(fresh == .written)
        try temp.writeRaw("kaputt", to: temp.store.paths.pageItem(StoragePaths.pageFile, note.id, pageID))
        #expect(throws: StorageError.unreadable("seite.json")) {
            _ = try temp.store.savePage(next, replacing: next, noteID: note.id)
        }
    }

    @Test("Woanders gelöschte Seite zurückschreiben")
    func restorePage() throws {
        let temp = TempStorage()
        let (note, pageID) = try note(in: temp)
        let second = try temp.store.addPage(to: note.id, now: T.at(2))
        let page = try temp.store.loadPage(noteID: note.id, pageID: pageID)
        try temp.store.removePage(noteID: note.id, pageID: pageID, now: T.at(3))
        #expect(try temp.store.loadNote(note.id).pageIDs == [second.page.id])

        let restored = try temp.store.restorePage(page, drawing: Data("abc".utf8), noteID: note.id, at: 0, now: T.at(4))
        #expect(restored.pageIDs == [pageID, second.page.id])
        #expect(restored.modifiedAt == T.at(4))
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: pageID) == Data("abc".utf8))
        // Schon enthalten: nur die Dateien werden geschrieben.
        let again = try temp.store.restorePage(page, drawing: nil, noteID: note.id, at: 5, now: T.at(5))
        #expect(again.pageIDs == [pageID, second.page.id])
        #expect(again.modifiedAt == T.at(4))

        try temp.store.removePage(noteID: note.id, pageID: pageID, now: T.at(6))
        let atEnd = try temp.store.restorePage(page, drawing: nil, noteID: note.id, at: 99, now: T.at(7))
        #expect(atEnd.pageIDs == [second.page.id, pageID])
        try temp.store.removePage(noteID: note.id, pageID: pageID, now: T.at(8))
        let atStart = try temp.store.restorePage(page, drawing: nil, noteID: note.id, at: -3, now: T.at(9))
        #expect(atStart.pageIDs == [pageID, second.page.id])
    }

    @Test("Woanders gelöschte Notiz zurückschreiben")
    func restoreNote() throws {
        let temp = TempStorage()
        let (created, pageID) = try note(in: temp)
        let second = try temp.store.addPage(to: created.id, now: T.at(2))
        var known = second.note
        known.trashedAt = T.at(3)
        let page = try temp.store.loadPage(noteID: created.id, pageID: pageID)

        // Die Notiz ist ganz verschwunden; die App hält nur noch die gezeigte Seite.
        try temp.store.deleteNote(created.id)
        let restored = try temp.store.restoreNote(known, page: page, drawing: Data("abc".utf8), now: T.at(4))
        #expect(restored.pageIDs == [pageID])
        #expect(!restored.isTrashed)
        #expect(restored.modifiedAt == T.at(4))
        #expect(try temp.store.loadNote(created.id) == restored)
        #expect(try temp.store.loadDrawing(noteID: created.id, pageID: pageID) == Data("abc".utf8))

        // Nur die Beschreibung fehlt; die Seiten liegen noch da.
        let other = try temp.store.createNote(kind: .looseNote, title: "Lose", coverColorHex: "#378ADD", now: T.at(5))
        try temp.store.files.remove(temp.store.paths.noteFile(other.id))
        let described = try temp.store.restoreNote(other, page: nil, drawing: nil, now: T.at(6))
        #expect(described.pageIDs == other.pageIDs)

        // Nichts ist mehr da: eine leere Seite entsteht.
        try temp.store.deleteNote(other.id)
        let empty = try temp.store.restoreNote(other, page: nil, drawing: nil, now: T.at(7))
        #expect(empty.pageIDs.count == 1)
        #expect(empty.pageIDs != other.pageIDs)
        #expect(try temp.store.loadPage(noteID: other.id, pageID: empty.pageIDs[0]).paper == other.defaultPaper)

        // Die gezeigte Seite stand nicht mehr in der Notiz: Sie kommt ans Ende.
        var shortened = restored
        shortened.pageIDs = []
        let appended = try temp.store.restoreNote(shortened, page: page, drawing: nil, now: T.at(8))
        #expect(appended.pageIDs == [pageID])
    }

    @Test("Drei Stände einer Seite: eigene Änderungen bleiben, fremde kommen hinzu")
    func threeWayPages() {
        let a = PageElement.text(frame: PageFrame(x: 0, y: 0, width: 100, height: 40), text: "A")
        let b = PageElement.text(frame: PageFrame(x: 0, y: 50, width: 100, height: 40), text: "B")
        let c = PageElement.text(frame: PageFrame(x: 0, y: 100, width: 100, height: 40), text: "C")
        let d = PageElement.text(frame: PageFrame(x: 0, y: 150, width: 100, height: 40), text: "D")
        let base = PageMetadata(paper: .standard, elements: [a, b, c, d], createdAt: T.at(0), modifiedAt: T.at(1))

        // Hier: A geändert, B gelöscht, E neu, Lineatur geändert.
        var aMine = a
        aMine.text = "A hier"
        let e = PageElement.text(frame: PageFrame(x: 0, y: 200, width: 100, height: 40), text: "E")
        var local = base
        local.elements = [aMine, c, d, e]
        local.paper.style = .squared
        local.modifiedAt = T.at(5)

        // Dort: A anders geändert, C geändert, D gelöscht, F neu, Format geändert.
        var aTheirs = a
        aTheirs.text = "A dort"
        var cTheirs = c
        cTheirs.text = "C dort"
        let f = PageElement.image(frame: PageFrame(x: 0, y: 250, width: 100, height: 40), attachment: "f.jpg")
        var remote = base
        remote.elements = [aTheirs, b, cTheirs, f]
        remote.paper.format = .a5Portrait
        remote.size = PageSize(PaperFormat.a5Portrait.size)
        remote.modifiedAt = T.at(4)

        let merged = ConflictMerge.pages(base: base, local: local, remote: remote)
        #expect(merged.elements == [aMine, cTheirs, f, e])
        #expect(merged.paper.style == .squared)
        #expect(merged.size == PageSize(PaperFormat.a5Portrait.size))
        #expect(merged.modifiedAt == T.at(5))

        // Ohne eigene Änderung gilt der fremde Stand.
        #expect(ConflictMerge.pages(base: base, local: base, remote: remote) == remote)
        // Auch dann, wenn der eigene Stand nur einen jüngeren Zeitpunkt trägt: Der fremde wird nicht bloß der Zeit wegen neu geschrieben.
        var touched = base
        touched.modifiedAt = T.at(9)
        #expect(ConflictMerge.pages(base: base, local: touched, remote: remote) == remote)
        // Eine doppelt geführte Kennung (beschädigte Datei) bricht das Zusammenführen nicht ab.
        var doubled = base
        doubled.elements = base.elements + [a]
        var doubledLocal = doubled
        doubledLocal.elements.append(e)
        #expect(ConflictMerge.pages(base: doubled, local: doubledLocal, remote: doubled).elements == doubled.elements + [e])
        // Ohne fremde Änderung gilt der eigene Stand.
        #expect(ConflictMerge.pages(base: base, local: local, remote: base) == local)

        // Hier geändert, dort gelöscht: das eigene Element bleibt.
        var dMine = d
        dMine.text = "D hier"
        var keep = base
        keep.elements = [a, b, c, dMine]
        #expect(ConflictMerge.pages(base: base, local: keep, remote: remote).elements == [aTheirs, b, cTheirs, f, dMine])

        // Eigene Größe und eigener Hintergrund gehen vor.
        var sized = base
        sized.size = PageSize(width: 300, height: 300)
        sized.background = PageBackground(attachment: "x.pdf", pageIndex: 2)
        let result = ConflictMerge.pages(base: base, local: sized, remote: remote)
        #expect(result.size == PageSize(width: 300, height: 300))
        #expect(result.background == PageBackground(attachment: "x.pdf", pageIndex: 2))
        #expect(result.paper.format == .a5Portrait)
    }

    @Test("Konfliktkopien einer Notiz auflösen, ohne verwaiste Seiten aufzunehmen")
    func resolveCopies() throws {
        let temp = TempStorage()
        let (note, pageID) = try note(in: temp)
        let resolver = ConflictResolver(store: temp.store) { primary, other in primary + other }
        let nothing = try resolver.resolveCopies(of: note.id)
        #expect(nothing.isEmpty)

        try temp.store.saveDrawing(Data("eins".utf8), noteID: note.id, pageID: pageID)
        try temp.writeRaw("zwei", to: temp.store.paths.page(note.id, pageID).appendingPathComponent("zeichnung (Konflikt).data"))
        var newer = note
        newer.title = "Biologie"
        newer.modifiedAt = T.at(9)
        try temp.writeRaw(
            String(decoding: try StorageCoding.encode(newer), as: UTF8.self),
            to: temp.store.paths.note(note.id).appendingPathComponent("notiz (Konflikt).json")
        )
        let orphan = PageMetadata(paper: .standard, createdAt: T.at(2), modifiedAt: T.at(2))
        try temp.store.savePage(orphan, noteID: note.id)

        let report = try resolver.resolveCopies(of: note.id)
        #expect(report.resolved == 2)
        #expect(report.unresolved == 0)
        #expect(try temp.store.loadDrawing(noteID: note.id, pageID: pageID) == Data("einszwei".utf8))
        let merged = try temp.store.loadNote(note.id)
        #expect(merged.title == "Biologie")
        #expect(merged.pageIDs == [pageID])
    }
}

@Suite("Zeitpunkte der Beschreibungen")
struct StoredDateTests {
    @Test("Beschreibungen führen ganze Sekunden: Der Stand im Speicher gleicht dem nach Schreiben und Lesen (Testabend: Schleife beim Zusammenführen)")
    func wholeSeconds() throws {
        let fraction = Date(timeIntervalSince1970: 1_767_225_700.6)
        let whole = Date(timeIntervalSince1970: 1_767_225_700)

        var page = PageMetadata(paper: .standard, createdAt: fraction, modifiedAt: fraction)
        #expect(page.createdAt == whole && page.modifiedAt == whole)
        page.modifiedAt = fraction.addingTimeInterval(10)
        page.createdAt = fraction.addingTimeInterval(1)
        #expect(page.modifiedAt == whole.addingTimeInterval(10) && page.createdAt == whole.addingTimeInterval(1))
        #expect(try StorageCoding.decode(PageMetadata.self, from: StorageCoding.encode(page), name: "seite.json") == page)

        var note = NoteMetadata(kind: .notebook, title: "Bio", coverColorHex: "#1D9E75", createdAt: fraction, modifiedAt: fraction, trashedAt: fraction)
        #expect(note.createdAt == whole && note.modifiedAt == whole && note.trashedAt == whole)
        note.modifiedAt = fraction.addingTimeInterval(10)
        note.createdAt = fraction.addingTimeInterval(1)
        note.trashedAt = fraction.addingTimeInterval(20)
        #expect(note.modifiedAt == whole.addingTimeInterval(10) && note.createdAt == whole.addingTimeInterval(1) && note.trashedAt == whole.addingTimeInterval(20))
        #expect(try StorageCoding.decode(NoteMetadata.self, from: StorageCoding.encode(note), name: "notiz.json") == note)
        note.trashedAt = nil
        #expect(note.trashedAt == nil)

        var folder = LibraryFolder(name: "Schule", colorHex: "#1D9E75", createdAt: fraction, modifiedAt: fraction)
        #expect(folder.createdAt == whole && folder.modifiedAt == whole)
        folder.modifiedAt = fraction.addingTimeInterval(10)
        folder.createdAt = fraction.addingTimeInterval(1)
        #expect(folder.modifiedAt == whole.addingTimeInterval(10) && folder.createdAt == whole.addingTimeInterval(1))
        #expect(try StorageCoding.decode(LibraryFolder.self, from: StorageCoding.encode(folder), name: "ordner.json") == folder)

        var element = BoardElement(element: .text(frame: PageFrame(x: 0, y: 0, width: 100, height: 40), text: "A"), modifiedAt: fraction)
        #expect(element.modifiedAt == whole)
        element.modifiedAt = fraction.addingTimeInterval(10)
        #expect(element.modifiedAt == whole.addingTimeInterval(10))
        #expect(try StorageCoding.decode(BoardElement.self, from: StorageCoding.encode(element), name: "element.json") == element)
    }
}
