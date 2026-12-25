//
//  NoteAppendTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 19.12.2026 (v0.4.2)
//
//  Zweck: Prüft das Hinzufügen einer losen Notiz zu einem Notizbuch
//  (SW-43) in der Ablage: mehrere Seiten mit eigenem Papier und allem
//  Inhalt, namensgleiche Anhänge, Aufträge, Papierkorb, „Rückgängig“,
//  Wiederherstellen, Reihenfolge der Schreibschritte, Abbruch dazwischen
//  und nicht geladener Stand hinter der Nachbildung eines Dateianbieters.
//
//  Abhängigkeiten: Testing, Foundation, SchreibwerkKern, TestSupport,
//  ProviderTests (ProviderStorage).
//

import Foundation
import Testing
@testable import SchreibwerkKern

/// Fehler, mit dem ein Test einen Schreibschritt abbricht.
struct AppendAbort: Error {}

@Suite("Lose Notiz einem Notizbuch hinzufügen")
struct NoteAppendTests {
    /// Notizbuch und lose Notiz mit zwei Seiten, Handschrift, Text, Auftrag und Anhängen.
    struct Sample {
        /// Notizbuch (eine Seite, ein Anhang).
        let notebook: NoteMetadata
        /// Lose Notiz (zwei Seiten).
        let loose: NoteMetadata
        /// Name des Anhangs, den es in beiden Dokumenten gibt.
        let sharedName = "bild.jpg"
        /// Name des Anhangs, den nur die lose Notiz hat.
        let ownName = "skript.pdf"
    }

    /// Legt die Beispieldokumente an.
    ///
    /// - Parameter store: Ablage.
    /// - Returns: Notizbuch und lose Notiz.
    func sample(in store: LibraryStore) throws -> Sample {
        try store.prepare(now: T.at(0))
        let notebook = try store.createNote(
            kind: .notebook, title: "Heft", coverColorHex: "#378ADD", paper: PaperSettings(style: .lined, format: .a4Portrait), now: T.at(1)
        )
        var loose = try store.createNote(
            kind: .looseNote, title: "Zettel", coverColorHex: "#1D9E75", paper: PaperSettings(style: .squared, format: .a5Portrait), now: T.at(2)
        )
        let sample = Sample(notebook: notebook, loose: loose)
        // Das Notizbuch hat schon einen Anhang mit demselben Namen, aber anderem Inhalt.
        try store.files.write(Data("Heftbild".utf8), to: store.paths.attachment(try AttachmentName(checking: sample.sharedName), notebook.id))
        var notebookPage = try store.loadPage(noteID: notebook.id, pageID: notebook.pageIDs[0])
        notebookPage.elements = [.image(frame: PageFrame(x: 0, y: 0, width: 10, height: 10), attachment: sample.sharedName)]
        try store.savePage(notebookPage, noteID: notebook.id)

        // Erste Seite der Notiz: Handschrift, Bild, erkannter Text, Lage der Wörter, Vorschaubild, Auftrag.
        let first = loose.pageIDs[0]
        try store.files.write(Data("Zettelbild".utf8), to: store.paths.attachment(try AttachmentName(checking: sample.sharedName), loose.id))
        try store.files.write(Data("PDF".utf8), to: store.paths.attachment(try AttachmentName(checking: sample.ownName), loose.id))
        var firstPage = try store.loadPage(noteID: loose.id, pageID: first)
        firstPage.elements = [
            .image(frame: PageFrame(x: 5, y: 5, width: 50, height: 50), attachment: sample.sharedName),
            .text(frame: PageFrame(x: 0, y: 80, width: 100, height: 20), text: "Einkauf"),
        ]
        try store.savePage(firstPage, noteID: loose.id)
        try store.saveDrawing(Data("Striche 1".utf8), noteID: loose.id, pageID: first)
        try store.saveRecognizedText("Milch Brot", noteID: loose.id, pageID: first)
        try store.files.write(Data("{}".utf8), to: store.paths.pageItem(StoragePaths.layoutFile, loose.id, first))
        try store.files.write(Data("JPEG".utf8), to: store.paths.pageItem(StoragePaths.previewFile, loose.id, first))
        try store.saveAssignment(Assignment(kind: .own, y: 120, createdAt: T.at(3), note: "Besorgen"), noteID: loose.id, pageID: first)

        // Zweite Seite: anderes Papier, PDF als Hintergrund.
        let added = try store.addPage(
            to: loose.id, paper: PaperSettings(style: .dotted, format: .a4Landscape),
            background: PageBackground(attachment: sample.ownName, pageIndex: 2), now: T.at(4)
        )
        loose = added.note
        try store.saveDrawing(Data("Striche 2".utf8), noteID: loose.id, pageID: added.page.id)
        return Sample(notebook: try store.loadNote(notebook.id), loose: loose)
    }

    /// Erwartet „noch nicht geladen“.
    ///
    /// - Parameter work: Zugriff, der scheitern muss.
    func expectNotLoaded(_ work: () throws -> Void) {
        do {
            try work()
            Issue.record("kein Fehler – erwartet war „noch nicht geladen“")
        } catch {
            #expect(StorageError.isNotLoaded(error))
        }
    }

    /// Alle Dateien eines Dokuments mit Inhalt (Pfad ab dem Ordner des Dokuments).
    ///
    /// - Parameters:
    ///   - store: Ablage.
    ///   - id: Kennung der Notiz.
    /// - Returns: Pfad → Inhalt.
    func files(of store: LibraryStore, _ id: UUID) -> [String: Data] {
        let root = store.paths.note(id).standardizedFileURL
        var result: [String: Data] = [:]
        let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey])
        while let url = enumerator?.nextObject() as? URL {
            if let data = try? Data(contentsOf: url), (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true {
                result[String(url.standardizedFileURL.path.dropFirst(root.path.count + 1))] = data
            }
        }
        return result
    }

    @Test("Alle Seiten kommen ans Ende – mit neuen Kennungen, eigenem Papier und allem Inhalt; die Notiz liegt im Papierkorb")
    func appends() throws {
        let temp = TempStorage()
        let store = temp.store
        let made = try sample(in: store)
        let sourceBefore = files(of: store, made.loose.id)

        let record = try store.appendNote(made.loose.id, to: made.notebook.id, now: T.at(10))
        let notebook = try store.loadNote(made.notebook.id)
        #expect(notebook.pageIDs == made.notebook.pageIDs + record.pageIDs)
        #expect(record.pageIDs.count == 2 && Set(record.pageIDs).isDisjoint(with: made.loose.pageIDs), "keine Seitenkennung gibt es zweimal")
        #expect(notebook.modifiedAt == T.at(10))
        #expect(record.sourceID == made.loose.id && record.notebookID == made.notebook.id)

        // Erste Seite: Papier der Notiz, nicht des Notizbuchs; Inhalt vollständig.
        let first = try store.loadPage(noteID: notebook.id, pageID: record.pageIDs[0])
        #expect(first.paper == PaperSettings(style: .squared, format: .a5Portrait))
        #expect(first.elements.count == 2 && first.elements[1].text == "Einkauf")
        #expect(try store.loadDrawing(noteID: notebook.id, pageID: first.id) == Data("Striche 1".utf8))
        #expect(try store.loadRecognizedText(noteID: notebook.id, pageID: first.id) == "Milch Brot")
        #expect(store.files.exists(store.paths.pageItem(StoragePaths.layoutFile, notebook.id, first.id)))
        #expect(try store.loadPreview(noteID: notebook.id, pageID: first.id) == Data("JPEG".utf8))

        // Der namensgleiche Anhang ist umbenannt, der Verweis folgt; der Anhang des Notizbuchs bleibt, was er war.
        let renamed = try #require(first.elements[0].attachment)
        #expect(renamed != made.sharedName && renamed.hasSuffix(".jpg"))
        #expect(try store.loadAttachment(renamed, noteID: notebook.id) == Data("Zettelbild".utf8))
        #expect(try store.loadAttachment(made.sharedName, noteID: notebook.id) == Data("Heftbild".utf8))

        // Zweite Seite: eigenes Papier, PDF-Hintergrund – auch er unter einem neu erzeugten Namen (SW-75).
        let second = try store.loadPage(noteID: notebook.id, pageID: record.pageIDs[1])
        #expect(second.paper == PaperSettings(style: .dotted, format: .a4Landscape))
        let script = try #require(second.background?.attachment)
        #expect(script != made.ownName && script.hasSuffix(".pdf") && second.background?.pageIndex == 2)
        #expect(try store.loadAttachment(script, noteID: notebook.id) == Data("PDF".utf8))
        #expect(!store.files.exists(store.paths.attachment(try AttachmentName(checking: made.ownName), notebook.id)))
        #expect(try store.loadDrawing(noteID: notebook.id, pageID: second.id) == Data("Striche 2".utf8))
        #expect(Set(record.attachments) == [renamed, script])

        // Der Auftrag erscheint im Notizbuch, mit neuer Kennung.
        let assignments = try store.loadAssignments(noteID: notebook.id, pageID: first.id)
        let original = try store.loadAssignments(noteID: made.loose.id, pageID: made.loose.pageIDs[0])
        #expect(assignments.count == 1 && assignments.first?.note == "Besorgen")
        #expect(assignments.first?.id != original.first?.id)

        // Die lose Notiz liegt im Papierkorb, ihr Inhalt ist unberührt.
        let source = try store.loadNote(made.loose.id)
        #expect(source.isTrashed && source.pageIDs == made.loose.pageIDs)
        var sourceAfter = files(of: store, made.loose.id)
        sourceAfter[StoragePaths.noteFile] = sourceBefore[StoragePaths.noteFile]
        #expect(sourceAfter == sourceBefore)

        // Später aus dem Papierkorb geholt: wieder eine eigene Notiz; die Seiten im Notizbuch bleiben.
        try store.setTrashed(made.loose.id, trashed: false, now: T.at(20))
        #expect(try !store.loadNote(made.loose.id).isTrashed)
        #expect(try store.loadNote(made.notebook.id).pageIDs.count == 3)
        #expect(try store.loadLibrary().notes.count == 2)
    }

    @Test("Rückgängig: Die angefügten Seiten und Anhänge verschwinden, die Notiz kommt aus dem Papierkorb")
    func undo() throws {
        let temp = TempStorage()
        let store = temp.store
        let made = try sample(in: store)
        let notebookBefore = files(of: store, made.notebook.id)
        let record = try store.appendNote(made.loose.id, to: made.notebook.id, now: T.at(10))
        try store.undoAppend(record, now: T.at(11))

        let notebook = try store.loadNote(made.notebook.id)
        #expect(notebook.pageIDs == made.notebook.pageIDs)
        var notebookAfter = files(of: store, made.notebook.id)
        notebookAfter[StoragePaths.noteFile] = notebookBefore[StoragePaths.noteFile]
        #expect(notebookAfter == notebookBefore, "im Notizbuch liegt wieder genau, was vorher da war")
        let source = try store.loadNote(made.loose.id)
        #expect(!source.isTrashed && source.pageIDs == made.loose.pageIDs)

        // Ein Anhang, auf den inzwischen eine andere Seite des Notizbuchs verweist, bleibt.
        let again = try store.appendNote(made.loose.id, to: made.notebook.id, now: T.at(12))
        var page = try store.loadPage(noteID: notebook.id, pageID: notebook.pageIDs[0])
        let kept = try #require(again.attachments.first { $0.hasSuffix(".pdf") })
        page.elements.append(.image(frame: PageFrame(x: 0, y: 0, width: 5, height: 5), attachment: kept))
        try store.savePage(page, noteID: notebook.id)
        try store.undoAppend(again, now: T.at(13))
        #expect(store.files.exists(store.paths.attachment(try AttachmentName(checking: kept), notebook.id)))
        #expect(try again.attachments.filter { store.files.exists(store.paths.attachment(try AttachmentName(checking: $0), notebook.id)) } == [kept])

        // Zweimal zurückgenommen schadet nicht.
        try store.undoAppend(again, now: T.at(14))
        #expect(try store.loadNote(made.notebook.id).pageIDs == made.notebook.pageIDs)
    }

    @Test("Nur lose Notizen, nur in Notizbücher, nichts aus dem Papierkorb")
    func rules() throws {
        let temp = TempStorage()
        let store = temp.store
        let made = try sample(in: store)
        let board = try store.createNote(kind: .whiteboard, title: "Tafel", coverColorHex: "#378ADD", now: T.at(5))
        let map = try store.createNote(kind: .mindmap, title: "Karte", coverColorHex: "#378ADD", now: T.at(5))
        let otherBook = try store.createNote(kind: .notebook, title: "Zweites", coverColorHex: "#378ADD", now: T.at(5))
        let otherLoose = try store.createNote(kind: .looseNote, title: "Noch ein Zettel", coverColorHex: "#378ADD", now: T.at(5))
        #expect(LibraryStore.canAppend(made.loose, to: made.notebook))
        for (source, target) in [
            (otherBook, made.notebook), (board, made.notebook), (map, made.notebook), (made.loose, otherLoose), (made.loose, board),
            (made.loose, made.loose), (made.notebook, made.notebook),
        ] {
            #expect(!LibraryStore.canAppend(source, to: target))
            #expect(throws: StorageError.invalid("append")) {
                _ = try store.appendNote(source.id, to: target.id, now: T.at(6))
            }
        }
        let trashedLoose = try store.setTrashed(otherLoose.id, trashed: true, now: T.at(7))
        #expect(!LibraryStore.canAppend(trashedLoose, to: made.notebook))
        let trashedBook = try store.setTrashed(otherBook.id, trashed: true, now: T.at(7))
        #expect(!LibraryStore.canAppend(made.loose, to: trashedBook))
        #expect(try store.loadNote(made.notebook.id) == made.notebook, "nichts ist geschrieben")
    }

    @Test("Reihenfolge der Schreibschritte und Abbruch dazwischen: nichts geht verloren, nichts bleibt halb stehen")
    func abort() throws {
        let temp = TempStorage()
        let store = temp.store
        let made = try sample(in: store)
        let notebookBefore = files(of: store, made.notebook.id)
        let sourceBefore = files(of: store, made.loose.id)

        // Erst Seiten und Anhänge, dann die Seitenfolge, zuletzt der Papierkorb.
        var seen: [NoteAppendStage] = []
        let record = try store.appendNote(made.loose.id, to: made.notebook.id, now: T.at(10)) { stage in
            seen.append(stage)
            let notebook = try store.loadNote(made.notebook.id)
            let source = try store.loadNote(made.loose.id)
            #expect(!source.isTrashed, "die Notiz bleibt, bis alles andere geschrieben ist")
            switch stage {
            case .pageCopied:
                #expect(notebook.pageIDs == made.notebook.pageIDs, "die Seitenfolge wird erst ergänzt, wenn alle Seiten liegen")
            case .orderExtended:
                #expect(notebook.pageIDs.count == 3)
                #expect(try store.existingPageIDs(of: notebook).count == 3, "jede genannte Seite ist schon da")
            }
        }
        #expect(seen == [.pageCopied(0), .pageCopied(1), .orderExtended])
        try store.undoAppend(record, now: T.at(11))

        // Abbruch nach jedem Schritt: Notizbuch wie zuvor, Notiz unberührt und nicht im Papierkorb.
        for stop in [NoteAppendStage.pageCopied(0), .pageCopied(1), .orderExtended] {
            #expect(throws: AppendAbort.self) {
                _ = try store.appendNote(made.loose.id, to: made.notebook.id, now: T.at(12)) { stage in
                    if stage == stop {
                        throw AppendAbort()
                    }
                }
            }
            var notebookAfter = files(of: store, made.notebook.id)
            #expect(try store.loadNote(made.notebook.id).pageIDs == made.notebook.pageIDs, "Abbruch bei \(stop)")
            notebookAfter[StoragePaths.noteFile] = notebookBefore[StoragePaths.noteFile]
            #expect(notebookAfter == notebookBefore, "Abbruch bei \(stop): keine Seite und kein Anhang bleibt zurück")
            var sourceAfter = files(of: store, made.loose.id)
            #expect(try !store.loadNote(made.loose.id).isTrashed)
            sourceAfter[StoragePaths.noteFile] = sourceBefore[StoragePaths.noteFile]
            #expect(sourceAfter == sourceBefore)
        }

        // Bricht die App selbst ab, bevor die Seitenfolge ergänzt ist, liegen die Kopien als Seitenordner da:
        // Das Notizbuch nimmt sie beim nächsten Öffnen auf, die Notiz gibt es weiter – doppelt, nichts fehlt.
        let orphan = PageMetadata(paper: .standard, createdAt: T.at(13), modifiedAt: T.at(13))
        try store.savePage(orphan, noteID: made.notebook.id)
        #expect(try store.reconcilePages(noteID: made.notebook.id, now: T.at(14)).pageIDs == made.notebook.pageIDs + [orphan.id])
    }

    @Test("Eine Notiz, die eine Seite nennt, die nicht da ist, gilt als unvollständig: nichts wird geschrieben")
    func missingPage() throws {
        let temp = TempStorage()
        let store = temp.store
        let made = try sample(in: store)
        let notebookBefore = files(of: store, made.notebook.id)
        try store.files.remove(store.paths.page(made.loose.id, made.loose.pageIDs[1]))
        expectNotLoaded { _ = try store.appendNote(made.loose.id, to: made.notebook.id, now: T.at(10)) }
        #expect(files(of: store, made.notebook.id) == notebookBefore)
        #expect(try !store.loadNote(made.loose.id).isTrashed)
    }

    @Test("Hinter einem Dateianbieter: Ist Notiz oder Notizbuch nicht vollständig geladen, wird nichts geschrieben; später gelingt es")
    func notLoaded() throws {
        let both = ProviderStorage()
        let made = try sample(in: both.other)
        both.sync()
        let store = both.store()
        both.double.deliverAll()
        #expect(try store.loadLibrary().notes.count == 2)

        // Die Handschrift der zweiten Seite liegt nur als Platzhalter da und lässt sich nicht rechtzeitig laden.
        let drawing = "Notizen/\(made.loose.id.uuidString)/Seiten/\(made.loose.pageIDs[1].uuidString)/zeichnung.data"
        both.double.downloadDelay = 9
        both.double.remoteWrite(Data("Striche 2".utf8), at: drawing, isPlaceholder: true)
        both.double.deliverAll()
        let localNotebook = LibraryStore(root: both.local.root)
        let notebookBefore = files(of: localNotebook, made.notebook.id)
        expectNotLoaded { _ = try store.appendNote(made.loose.id, to: made.notebook.id, now: T.at(10)) }
        #expect(files(of: localNotebook, made.notebook.id) == notebookBefore, "nichts ist geschrieben")
        #expect(try !store.loadNote(made.loose.id).isTrashed)

        // Das Notizbuch nennt eine Seite, die noch nicht angekommen ist.
        both.double.downloadDelay = 0
        let lonely = try both.other.createNote(kind: .notebook, title: "Neu", coverColorHex: "#378ADD", now: T.at(11))
        both.double.remoteWrite(try Data(contentsOf: both.other.paths.noteFile(lonely.id)), at: "Notizen/\(lonely.id.uuidString)/notiz.json")
        both.double.deliverAll()
        expectNotLoaded { _ = try store.appendNote(made.loose.id, to: lonely.id, now: T.at(12)) }
        #expect(try !store.loadNote(made.loose.id).isTrashed)

        // Ist alles da, gelingt es – und „Rückgängig“ ebenso.
        let record = try store.appendNote(made.loose.id, to: made.notebook.id, now: T.at(13))
        #expect(try store.loadNote(made.notebook.id).pageIDs.count == 3)
        #expect(try store.loadDrawing(noteID: made.notebook.id, pageID: record.pageIDs[1]) == Data("Striche 2".utf8))
        try store.undoAppend(record, now: T.at(14))
        #expect(try store.loadNote(made.notebook.id).pageIDs.count == 1)
    }

    @Test("Kopieren: Die Seiten kommen ans Ende, die lose Notiz bleibt, wo sie ist; „Rückgängig“ nimmt nur die Kopien")
    func copies() throws {
        let temp = TempStorage()
        let store = temp.store
        let made = try sample(in: store)
        let sourceBefore = files(of: store, made.loose.id)
        let notebookBefore = files(of: store, made.notebook.id)
        let record = try store.appendNote(made.loose.id, to: made.notebook.id, isMove: false, now: T.at(10))
        #expect(!record.isMove && record.pageIDs.count == 2)
        #expect(files(of: store, made.loose.id) == sourceBefore, "an der losen Notiz ändert sich nichts")
        #expect(try store.loadNote(made.notebook.id).pageIDs.count == 3)
        let copied = try store.loadAssignments(noteID: made.notebook.id, pageID: record.pageIDs[0])
        let kept = try store.loadAssignments(noteID: made.loose.id, pageID: made.loose.pageIDs[0])
        #expect(copied.map(\.note) == ["Besorgen"] && copied[0].id != kept[0].id, "Aufträge werden mitkopiert, mit neuer Kennung")
        try store.undoAppend(record, now: T.at(11))
        var after = files(of: store, made.notebook.id)
        after[StoragePaths.noteFile] = notebookBefore[StoragePaths.noteFile]
        #expect(after == notebookBefore)
        #expect(files(of: store, made.loose.id) == sourceBefore)
    }
}
