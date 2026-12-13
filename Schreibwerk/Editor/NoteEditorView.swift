//
//  NoteEditorView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 12.12.2026 (v0.0.4: Zeichenfläche, Stiftleiste, Seiten;
//  v0.0.5: Textfelder, Bilder, PDF, Export); 13.12.2026 (v0.1.1:
//  Rückfragen, wenn ein anderes Gerät die Notiz löscht oder in den
//  Papierkorb legt)
//
//  Zweck: Geöffnete Notiz – Zeichenfläche der gezeigten Seite, darüber
//  die Stiftleiste (iPad), darunter die Seitenleiste; in der Leiste oben
//  Rückgängig und Wiederherstellen, Einfügen (Textfeld, Foto, Bild, PDF,
//  Seite), Papier der Seite und Export als PDF.
//
//  Auf dem iPhone wird nicht gezeichnet: Die Stiftleiste entfällt,
//  Textfelder und Bilder lassen sich dort immer bearbeiten.
//
//  Abhängigkeiten: SwiftUI, PhotosUI, UniformTypeIdentifiers,
//  SchreibwerkKern, WerkDesign, LibraryModel, NoteEditorModel,
//  ToolboxStore, PageCanvas, PenToolbar, PenRing, EditorBars,
//  PageOverviewSheet.
//

import PhotosUI
import SchreibwerkKern
import SwiftUI
import UniformTypeIdentifiers
import WerkDesign

/// Geöffnete Notiz mit Zeichenfläche und Leisten.
struct NoteEditorView: View {
    /// Zustand der Bibliothek (für den Titel, solange die Notiz lädt).
    let library: LibraryModel

    /// Zustand der geöffneten Notiz.
    @State private var model: NoteEditorModel
    /// Zustand der Stiftleiste.
    @State private var toolbox = ToolboxStore()
    /// Zugang zur Zeichenfläche.
    @State private var proxy = CanvasProxy()
    /// Lineal eingeblendet.
    @State private var isRulerOn = false
    /// Seitenübersicht offen.
    @State private var isOverviewShown = false
    /// Fotoauswahl offen.
    @State private var isPhotoPickerShown = false
    /// Gewähltes Foto.
    @State private var pickedPhoto: PhotosPickerItem?
    /// Dateiauswahl offen.
    @State private var isFileImporterShown = false
    /// Art der Datei, die gerade gewählt wird.
    @State private var importKind = EditorInsertion.FileKind.image
    /// Adresse der exportierten PDF-Datei, solange das Teilen-Blatt offen ist.
    @State private var exportedFile: ExportedFile?
    /// `true`, solange exportiert wird.
    @State private var isExporting = false
    /// Abschnitt der Szene (aktiv, im Hintergrund).
    @Environment(\.scenePhase) private var scenePhase
    /// Schließt die Notiz.
    @Environment(\.dismiss) private var dismiss

    /// Legt die Ansicht an.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - initialPageID: Seite, die zuerst gezeigt wird (z. B. die Fundstelle einer Suche), oder `nil`.
    ///   - searchQuery: Suchtext, dessen Fundstellen hervorgehoben werden, oder `nil`.
    ///   - library: Zustand der Bibliothek; geänderte Notizen werden dorthin gemeldet.
    init(noteID: UUID, initialPageID: UUID? = nil, searchQuery: String? = nil, library: LibraryModel) {
        self.library = library
        _model = State(initialValue: NoteEditorModel(
            noteID: noteID, service: library.service, initialPageID: initialPageID, searchQuery: searchQuery,
            onNoteChange: { [weak library] note in
                library?.adopt(note)
            }
        ))
    }

    /// `true` auf dem iPhone: ansehen und ergänzen, aber nicht zeichnen.
    private var isReadOnly: Bool {
        UIDevice.current.userInterfaceIdiom == .phone
    }

    /// Titel der Notiz.
    private var title: String {
        model.note?.title ?? library.snapshot.note(model.noteID)?.title ?? ""
    }

    /// Zeichenfläche mit Leisten, Blättern und Meldungen.
    var body: some View {
        ZStack {
            PageCanvas(model: model, toolbox: toolbox, proxy: proxy, isRulerOn: isRulerOn, isReadOnly: isReadOnly)
                .ignoresSafeArea(.container, edges: .bottom)
            VStack(spacing: WerkSpacing.regular) {
                if !isReadOnly {
                    PenToolbar(toolbox: toolbox, proxy: proxy, isRulerOn: $isRulerOn)
                        .padding(.top, WerkSpacing.regular)
                }
                if !model.search.marks.isEmpty {
                    SearchMarkBar(search: model.search)
                        .padding(.top, isReadOnly ? WerkSpacing.regular : 0)
                }
                Spacer(minLength: 0)
                if proxy.selectedElement != nil {
                    ElementBar(proxy: proxy, colors: toolbox.state.colors)
                }
                PageBar(model: model, isOverviewShown: $isOverviewShown)
                    .padding(.bottom, WerkSpacing.large)
            }
            if proxy.isRingShown, !isReadOnly {
                PenRing(toolbox: toolbox, proxy: proxy)
            }
        }
        .werkBackground()
        .navigationTitle(Text(verbatim: title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            toolbarContent
        }
        .task {
            await model.open()
        }
        .onDisappear {
            Task { await model.close() }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                model.startWatching()
                Task { await model.syncFromStorage() }
            case .background:
                model.stopWatching()
                Task { await model.flush() }
            default:
                Task { await model.flush() }
            }
        }
        .sheet(isPresented: $isOverviewShown) {
            PageOverviewSheet(model: model)
        }
        .sheet(item: $exportedFile) { file in
            ActivityView(items: [file.url])
        }
        .photosPicker(isPresented: $isPhotoPickerShown, selection: $pickedPhoto, matching: .images)
        .onChange(of: pickedPhoto) { _, item in
            guard let item else {
                return
            }
            pickedPhoto = nil
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    await insertion.insertImage(data)
                }
            }
        }
        .fileImporter(isPresented: $isFileImporterShown, allowedContentTypes: importKind == .pdf ? [.pdf] : [.image]) { result in
            if case .success(let url) = result {
                let kind = importKind
                Task {
                    await insertion.importFile(url, as: kind)
                }
            }
        }
        .alert("Hinweis", isPresented: errorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(verbatim: model.errorMessage ?? "")
        }
        .alert("Notiz im Papierkorb", isPresented: noticeBinding(.trashed)) {
            Button("Wiederherstellen") {
                Task { await model.restoreFromTrash() }
            }
            Button("Notiz schließen", role: .cancel) {
                dismiss()
            }
        } message: {
            Text("Diese Notiz wurde auf einem anderen Gerät in den Papierkorb gelegt. Deine Änderungen sind gespeichert.")
        }
        .alert("Notiz gelöscht", isPresented: noticeBinding(.deleted)) {
            Button("Behalten") {
                Task { await model.keepDeletedNote() }
            }
            Button("Notiz schließen", role: .destructive) {
                dismiss()
                Task { await library.reload() }
            }
        } message: {
            Text("Diese Notiz wurde auf einem anderen Gerät gelöscht. Du kannst sie mit dem Stand behalten, der auf diesem Gerät noch vorliegt.")
        }
    }

    /// Bindung, die eine Rückfrage zu einer Änderung durch ein anderes Gerät zeigt.
    ///
    /// - Parameter notice: Art der Änderung.
    /// - Returns: Bindung; beim Schließen der Rückfrage wird sie im Modell zurückgesetzt.
    private func noticeBinding(_ notice: NoteEditorModel.ExternalNotice) -> Binding<Bool> {
        Binding(
            get: { model.externalNotice == notice },
            set: { isShown in
                if !isShown, model.externalNotice == notice {
                    model.dismissNotice()
                }
            }
        )
    }

    /// Bindung, die die Fehlermeldung zeigt und beim Schließen zurücksetzt.
    private var errorBinding: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { isShown in
                if !isShown {
                    model.errorMessage = nil
                }
            }
        )
    }

    /// Leiste oben: Rückgängig, Wiederherstellen, Einfügen und Mehr.
    @ToolbarContentBuilder private var toolbarContent: some ToolbarContent {
        if !isReadOnly {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    proxy.undo()
                } label: {
                    Label("Rückgängig", systemImage: "arrow.uturn.backward")
                }
                .disabled(!proxy.canUndo)
                .accessibilityIdentifier("editor.undo")
                Button {
                    proxy.redo()
                } label: {
                    Label("Wiederholen", systemImage: "arrow.uturn.forward")
                }
                .disabled(!proxy.canRedo)
                .accessibilityIdentifier("editor.redo")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button {
                    switchToElements()
                    proxy.insertText()
                } label: {
                    Label("Textfeld", systemImage: "character.textbox")
                }
                .accessibilityIdentifier("insert.text")
                Button {
                    isPhotoPickerShown = true
                } label: {
                    Label("Foto", systemImage: "photo")
                }
                .accessibilityIdentifier("insert.photo")
                Button {
                    importKind = .image
                    isFileImporterShown = true
                } label: {
                    Label("Bild aus Dateien", systemImage: "folder")
                }
                Button {
                    importKind = .pdf
                    isFileImporterShown = true
                } label: {
                    Label("PDF als Seiten", systemImage: "doc.richtext")
                }
                .accessibilityIdentifier("insert.pdf")
            } label: {
                Label("Einfügen", systemImage: "plus.rectangle.on.rectangle")
            }
            .accessibilityIdentifier("editor.insert")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker("Lineatur", selection: styleBinding) {
                    ForEach(PaperStyle.allCases) { style in
                        Label(style.displayName, systemImage: style.systemImage).tag(style)
                    }
                }
                .pickerStyle(.menu)
                Picker("Format", selection: formatBinding) {
                    ForEach(PaperFormat.allCases) { format in
                        Text(verbatim: format.displayName).tag(format)
                    }
                }
                .pickerStyle(.menu)
                .disabled(model.page?.background != nil)
                Divider()
                Button {
                    export()
                } label: {
                    Label("Als PDF exportieren", systemImage: "square.and.arrow.up")
                }
                .disabled(isExporting)
                .accessibilityIdentifier("editor.export")
            } label: {
                Label("Seite und Export", systemImage: "ellipsis.circle")
            }
            .accessibilityIdentifier("editor.more")
        }
    }

    /// Bindung für die Lineatur der gezeigten Seite.
    private var styleBinding: Binding<PaperStyle> {
        Binding(
            get: { model.page?.paper.style ?? .blank },
            set: { style in Task { await model.setPaper(style: style) } }
        )
    }

    /// Bindung für das Format der gezeigten Seite.
    private var formatBinding: Binding<PaperFormat> {
        Binding(
            get: { model.page?.paper.format ?? .a4Portrait },
            set: { format in Task { await model.setPaper(format: format) } }
        )
    }

    /// Wechselt auf dem iPad in den Modus „Textfelder und Bilder“.
    private func switchToElements() {
        toolbox.update { $0.select(.elements) }
    }

    /// Einfügen von Bildern und Dateien in diese Notiz.
    private var insertion: EditorInsertion {
        EditorInsertion(model: model, toolbox: toolbox, proxy: proxy)
    }

    /// Exportiert die Notiz als PDF und öffnet das Teilen-Blatt.
    private func export() {
        isExporting = true
        Task {
            if let url = await model.exportPDF() {
                exportedFile = ExportedFile(url: url)
            }
            isExporting = false
        }
    }
}

/// Exportierte Datei für das Teilen-Blatt.
struct ExportedFile: Identifiable {
    /// Adresse der Datei.
    let url: URL

    /// Kennung: der Pfad der Datei.
    var id: String {
        url.path
    }
}

/// Teilen-Blatt des Systems.
struct ActivityView: UIViewControllerRepresentable {
    /// Gegenstände, die geteilt werden.
    let items: [Any]

    /// Baut das Teilen-Blatt auf.
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    /// Das Teilen-Blatt braucht keine Aktualisierung.
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
