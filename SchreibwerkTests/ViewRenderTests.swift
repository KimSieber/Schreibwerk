//
//  ViewRenderTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Baut Ansichten ohne laufende Oberfläche einmal vollständig auf
//  (hell und dunkel, breit und schmal) und prüft die Zeichenroutine des
//  Papiers. Die Bedienung selbst prüfen die Oberflächentests.
//
//  Abhängigkeiten: Testing, SwiftUI, UIKit, SchreibwerkKern, Schreibwerk.
//

import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

@Suite("Aufbau der Ansichten")
struct ViewRenderTests {
    @Test("Papier wird für jede Lineatur gezeichnet")
    func paperPainter() {
        for style in PaperStyle.allCases {
            let size = CGSize(width: 200, height: 280)
            let image = UIGraphicsImageRenderer(size: size).image { context in
                PaperPainter.draw(in: context.cgContext, style: style, pageSize: PaperFormat.a4Portrait.size, scale: 200.0 / 595.0)
            }
            #expect(image.size == size)
            Support.render(PaperView(style: style, pageSize: PaperFormat.a5Portrait.size), size: CGSize(width: 300, height: 400))
        }
    }

    @Test("Bibliothek, Blätter und Einstellungen lassen sich aufbauen")
    func libraryViews() async throws {
        let app = AppModel(arguments: ["-UITestStorage", "fresh"], defaults: Support.defaults())
        Support.render(RootView(app: app))
        await app.start()
        let library = try #require(app.library)
        let folder = await library.createFolder(name: "Studium", colorHex: "#7F77DD")
        let notebook = await library.createNote(kind: .notebook, title: "Biologie", coverColorHex: "#EF9F27", paper: .standard, folderID: folder?.id)
        let loose = await library.createNote(kind: .looseNote, title: "Einkauf", coverColorHex: "#378ADD", paper: PaperSettings(style: .dotted, format: .square), folderID: nil)
        let trashed = await library.createNote(kind: .notebook, title: "Alt", coverColorHex: "#000000", paper: .standard, folderID: nil)
        if let trashed {
            await library.setTrashed(trashed.id, trashed: true)
        }
        if let loose {
            library.setSearchHits([loose.id: "… Milch …"])
        }
        Support.render(RootView(app: app))
        Support.render(LibraryView(model: library, app: app), size: CGSize(width: 1180, height: 820))
        Support.render(LibraryView(model: library, app: app).environment(\.colorScheme, .dark), size: CGSize(width: 390, height: 844))
        library.selectedSection = .trash
        Support.render(NavigationStack { NoteGridView(model: library, sheet: .constant(nil)) { _ in } })
        library.selectedSection = .folder(UUID())
        Support.render(NavigationStack { NoteGridView(model: library, sheet: .constant(nil)) { _ in } })
        library.searchText = "nichts"
        Support.render(NavigationStack { NoteGridView(model: library, sheet: .constant(nil)) { _ in } })
        library.searchText = ""
        library.selectedSection = .all
        library.errorMessage = "Fehler"
        Support.render(LibraryView(model: library, app: app))
        library.errorMessage = nil

        Support.render(NoteFormSheet(model: library, mode: .create(.notebook)))
        Support.render(NoteFormSheet(model: library, mode: .create(.looseNote)))
        if let notebook {
            Support.render(NoteFormSheet(model: library, mode: .edit(notebook)))
            Support.render(NavigationStack { NoteEditorView(noteID: notebook.id, library: library) })
        }
        Support.render(FolderFormSheet(model: library, folder: nil))
        Support.render(FolderFormSheet(model: library, folder: folder))
        Support.render(SettingsView(app: app))
        app.notice = "Hinweis"
        Support.render(SettingsView(app: app))
        Support.render(NavigationStack { AboutView() })
        Support.render(StorageUnavailableView(app: app))
        #expect(app.phase == .ready)
    }

    @Test("Vorschaubild einer Seite wird geladen, wenn es vorliegt")
    func previewLoading() async throws {
        let (model, root) = Support.library()
        await model.reload()
        let created = await model.createNote(kind: .looseNote, title: "N", coverColorHex: "#378ADD", paper: .standard, folderID: nil)
        let note = try #require(created)
        let pageID = try #require(note.pageIDs.first)
        #expect(await PagePreview.load(noteID: note.id, pageID: pageID, service: model.service) == nil)
        #expect(await PagePreview.load(noteID: note.id, pageID: nil, service: model.service) == nil)
        let image = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 20, height: 20))
        }
        try LibraryStore(root: root).savePreview(try #require(image.jpegData(compressionQuality: 0.8)), noteID: note.id, pageID: pageID)
        #expect(await PagePreview.load(noteID: note.id, pageID: pageID, service: model.service) != nil)
        Support.render(NoteCard(note: note, hit: nil, service: model.service), size: CGSize(width: 200, height: 300))
    }
}
