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
        _ = await library.createNote(kind: .looseNote, title: "Einkauf", coverColorHex: "#378ADD", paper: PaperSettings(style: .dotted, format: .square), folderID: nil)
        let trashed = await library.createNote(kind: .notebook, title: "Alt", coverColorHex: "#000000", paper: .standard, folderID: nil)
        if let trashed {
            await library.setTrashed(trashed.id, trashed: true)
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
        Support.render(StorageUnavailableView(app: app), size: CGSize(width: 390, height: 844))
        Support.render(CloudProviderHint(), size: CGSize(width: 390, height: 120))
        Support.render(StorageFolderPicker(app: app, title: "Ordner wählen …"), size: CGSize(width: 390, height: 120))
        #expect(app.phase == .ready)
    }

    @Test("Einstellungen der Sperre: Schalter, Verzögerung und Erklärung je Gerät")
    func lockSettings() async {
        let defaults = Support.defaults()
        let app = AppModel(arguments: ["-UITestStorage", "fresh", "-UITestAuthentication", "ok"], defaults: defaults)
        await app.start()
        Support.render(SettingsView(app: app))
        let enabled = await app.lock.setEnabled(true)
        #expect(enabled)
        Support.render(SettingsView(app: app))
        Support.render(SettingsView(app: app), size: CGSize(width: 390, height: 844))
        let unavailable = AppModel(arguments: ["-UITestStorage", "keep", "-UITestAuthentication", "unavailable"], defaults: Support.defaults())
        Support.render(SettingsView(app: unavailable))
        #expect(unavailable.lock.capability == .unavailable)

        let names = LockDelay.allCases.map(SettingsView.delayName)
        #expect(names[0] != names[1] && names[1] != names[2] && names[0] != names[2])
        let capabilities: [LockCapability] = [.faceID, .touchID, .opticID, .passcode, .unavailable]
        let texts = capabilities.map(SettingsView.lockExplanation)
        for first in texts.indices {
            for second in texts.indices where second > first {
                #expect(texts[first] != texts[second])
            }
        }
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
        Support.render(NoteCard(note: note, hit: "S. 2: … Milch …", service: model.service), size: CGSize(width: 200, height: 300))
    }

    @Test("Editor und seine Leisten lassen sich aufbauen")
    func editorViews() async throws {
        let (library, _) = Support.library()
        await library.reload()
        let created = await library.createNote(kind: .notebook, title: "Biologie", coverColorHex: "#1D9E75", paper: .standard, folderID: nil)
        let note = try #require(created)
        await Support.renderAndWait(NavigationStack { NoteEditorView(noteID: note.id, library: library) }, size: CGSize(width: 1180, height: 820))
        await Support.renderAndWait(NavigationStack { NoteEditorView(noteID: note.id, library: library) }, size: CGSize(width: 390, height: 844), milliseconds: 300)

        let defaults = Support.defaults()
        let toolbox = ToolboxStore(defaults: defaults)
        let proxy = CanvasProxy()
        Support.render(PenToolbar(toolbox: toolbox, proxy: proxy, isRulerOn: .constant(true)), size: CGSize(width: 900, height: 200))
        toolbox.update { $0.select(.eraser) }
        toolbox.update { $0.eraserMode = .pixel }
        Support.render(PenToolbar(toolbox: toolbox, proxy: proxy, isRulerOn: .constant(false)), size: CGSize(width: 320, height: 200))
        Support.render(PenEditor(toolbox: toolbox), size: CGSize(width: 340, height: 500))
        Support.render(EraserEditor(toolbox: toolbox), size: CGSize(width: 340, height: 300))
        toolbox.update { $0.eraserMode = .stroke }
        Support.render(EraserEditor(toolbox: toolbox), size: CGSize(width: 340, height: 300))
        Support.render(PenRing(toolbox: toolbox, proxy: proxy), size: CGSize(width: 820, height: 900))
        Support.render(ColorDots(colors: toolbox.state.colors, selected: "#111111") { _ in }, size: CGSize(width: 300, height: 200))
        #expect(PenRing.offset(index: 0, count: 4, radius: 100).height == -100)
        #expect(abs(PenRing.offset(index: 1, count: 4, radius: 100).width - 100) < 0.001)
        #expect(PenRing.offset(index: 0, count: 0, radius: 10).height == -10)

        proxy.selectedElement = .text(frame: PageFrame(x: 0, y: 0, width: 100, height: 40), text: "A")
        Support.render(ElementBar(proxy: proxy, colors: toolbox.state.colors), size: CGSize(width: 600, height: 120))
        proxy.selectedElement = .image(frame: PageFrame(x: 0, y: 0, width: 100, height: 40), attachment: "a.jpg")
        Support.render(ElementBar(proxy: proxy, colors: toolbox.state.colors), size: CGSize(width: 600, height: 120))
        #expect(ElementBar.steppedFontSize(16, direction: 1) == 18)
        #expect(ElementBar.steppedFontSize(8, direction: -1) == 8)
        #expect(ElementBar.steppedFontSize(72, direction: 1) == 72)

        let model = NoteEditorModel(noteID: note.id, service: library.service, defaults: defaults)
        await model.open()
        await model.addPage()
        var toggles = 0
        Support.render(PageBar(model: model, isOverviewShown: false, toggleOverview: { toggles += 1 }), size: CGSize(width: 460, height: 120))
        Support.render(PageBar(model: model, isOverviewShown: true, toggleOverview: { toggles += 1 }), size: CGSize(width: 460, height: 120))
        #expect(toggles == 0)
        await Support.renderAndWait(PageOverview(model: model, layout: .grid, width: 820, onClose: {}), milliseconds: 300)
        await Support.renderAndWait(PageOverview(model: model, layout: .grid, width: 390, onClose: {}), size: CGSize(width: 390, height: 800), milliseconds: 300)
        await Support.renderAndWait(
            PageOverview(model: model, layout: .strip, onClose: {}), size: CGSize(width: PageOverview.stripWidth, height: 900), milliseconds: 300
        )
        Support.render(SettingsView(app: AppModel(arguments: ["-UITestStorage", "keep"], defaults: defaults)))
        #expect(ExportedFile(url: URL(fileURLWithPath: "/tmp/a.pdf")).id == "/tmp/a.pdf")
        #expect(model.pageCount == 2)
    }
}
