//
//  NoteFormSheet.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.4: Whiteboard – Farbe und Hintergrund statt
//  Einband und Papier)
//  Geändert: 15.12.2026 (v0.2.5: Mindmap anlegen und bearbeiten)
//  Geändert: 18.12.2026 (v0.3.5: Einbandbild wählen und entfernen, SW-28)
//
//  Zweck: Blatt zum Anlegen und Bearbeiten einer Notiz – Titel,
//  Einbandfarbe und Einbandbild (nur Notizbuch), Papier und Ordner.
//  Beim Bearbeiten gilt das Papier für neue Seiten; bestehende Seiten
//  behalten ihres. Ein Whiteboard hat stattdessen eine Farbe für seine
//  Karte und einen Hintergrund (blank, Punkte, Karos).
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, LibraryModel,
//  SwatchGrid, DisplayNames.
//

import SchreibwerkKern
import SwiftUI
import UIKit
import WerkDesign

/// Blatt zum Anlegen oder Bearbeiten einer Notiz.
struct NoteFormSheet: View {
    /// Anlegen oder Bearbeiten.
    enum Mode {
        /// Neue Notiz der angegebenen Art.
        case create(NoteKind)
        /// Gewählte PDF-Datei als Dokument hinzufügen.
        case addPDF(URL)
        /// Bestehende Notiz bearbeiten.
        case edit(NoteMetadata)
    }

    /// Zustand der Bibliothek.
    let model: LibraryModel
    /// Anlegen oder Bearbeiten.
    let mode: Mode

    /// Schließt das Blatt.
    @Environment(\.dismiss) private var dismiss
    /// Titel.
    @State private var title: String
    /// Einbandfarbe.
    @State private var swatch: WerkSwatch
    /// Lineatur.
    @State private var style: PaperStyle
    /// Format.
    @State private var format: PaperFormat
    /// Ordner oder `nil`.
    @State private var folderID: UUID?
    /// `true`, solange gespeichert wird.
    @State private var isSaving = false
    /// Was mit dem Einbandbild geschehen soll.
    @State private var cover = CoverChoice.unchanged
    /// Einbandbild, wie es das Formular zeigt.
    @State private var coverImage: UIImage?
    /// `true` öffnet die Bildauswahl.
    @State private var isPhotoPickerShown = false
    /// `true` öffnet die Dateiauswahl.
    @State private var isFileImporterShown = false
    /// `true`, solange der Hinweis zu einem unlesbaren Bild offen ist.
    @State private var isCoverErrorShown = false

    /// Änderung am Einbandbild, die beim Sichern gilt.
    enum CoverChoice: Equatable {
        /// Das Bild bleibt, wie es ist.
        case unchanged
        /// Neues Bild (JPEG, schon verkleinert).
        case chosen(Data)
        /// Das Bild wird entfernt.
        case removed
    }

    /// Legt das Blatt an und füllt die Felder vor.
    ///
    /// Beim Anlegen: zufällige Einbandfarbe, Standardpapier und der Ordner
    /// des gerade gewählten Bereichs. Beim Bearbeiten: die Werte der Notiz.
    ///
    /// - Parameters:
    ///   - model: Zustand der Bibliothek.
    ///   - mode: Anlegen oder Bearbeiten.
    init(model: LibraryModel, mode: Mode) {
        self.model = model
        self.mode = mode
        switch mode {
        case .create, .addPDF:
            var folder: UUID?
            if case .folder(let id) = model.section {
                folder = id
            }
            var name = ""
            if case .addPDF(let url) = mode {
                name = url.deletingPathExtension().lastPathComponent
            }
            _title = State(initialValue: name)
            _swatch = State(initialValue: WerkSwatch.allCases.randomElement() ?? .blue)
            _style = State(initialValue: Self.initialStyle(for: mode))
            _format = State(initialValue: PaperSettings.standard.format)
            _folderID = State(initialValue: folder)
        case .edit(let note):
            _title = State(initialValue: note.title)
            _swatch = State(initialValue: WerkSwatch.from(hex: note.coverColorHex) ?? .blue)
            _style = State(initialValue: note.defaultPaper.style)
            _format = State(initialValue: note.defaultPaper.format)
            _folderID = State(initialValue: note.folderID)
        }
    }

    /// Art der Notiz, die angelegt oder bearbeitet wird.
    private var kind: NoteKind {
        switch mode {
        case .create(let kind): return kind
        case .addPDF: return .pdf
        case .edit(let note): return note.kind
        }
    }

    /// `true` beim Bearbeiten einer bestehenden Notiz.
    private var isEditing: Bool {
        if case .edit = mode {
            return true
        }
        return false
    }

    /// Überschrift des Blatts.
    private var heading: String {
        switch (isEditing, kind) {
        case (true, .whiteboard): return String(localized: "Whiteboard bearbeiten")
        case (true, .mindmap): return String(localized: "Mindmap bearbeiten")
        case (true, .pdf): return String(localized: "PDF bearbeiten")
        case (true, _): return String(localized: "Notiz bearbeiten")
        case (false, .notebook): return String(localized: "Neues Notizbuch")
        case (false, .looseNote): return String(localized: "Neue Notiz")
        case (false, .whiteboard): return String(localized: "Neues Whiteboard")
        case (false, .mindmap): return String(localized: "Neue Mindmap")
        case (false, .pdf): return String(localized: "PDF hinzufügen")
        }
    }

    /// Lineatur, mit der das Formular beim Anlegen beginnt.
    ///
    /// - Parameter mode: Anlegen oder Bearbeiten.
    /// - Returns: Standardpapier; für ein Whiteboard der blanke Hintergrund.
    static func initialStyle(for mode: Mode) -> PaperStyle {
        if case .create(let kind) = mode, kind.isBoard {
            return .blank
        }
        return PaperSettings.standard.style
    }

    /// Formular mit Abbrechen und Sichern.
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Titel", text: $title, prompt: Text(verbatim: model.resolvedTitle("", kind: kind)))
                        .accessibilityIdentifier("note.form.title")
                }
                .werkCardRowBackground()
                if kind == .notebook {
                    Section("Einband") {
                        SwatchGrid(selection: $swatch)
                        coverRows
                    }
                    .werkCardRowBackground()
                }
                if !kind.hasPages {
                    Section("Farbe") {
                        SwatchGrid(selection: $swatch)
                    }
                    .werkCardRowBackground()
                }
                if kind.isBoard {
                    Section {
                        Picker("Hintergrund", selection: $style) {
                            ForEach(PaperStyle.boardStyles) { style in
                                Label(style.displayName, systemImage: style.systemImage).tag(style)
                            }
                        }
                        .accessibilityIdentifier("note.form.background")
                    }
                    .werkCardRowBackground()
                } else if kind.hasPages {
                    paperSection
                }
                Section {
                    Picker("Ordner", selection: $folderID) {
                        Text("Ohne Ordner").tag(UUID?.none)
                        ForEach(model.snapshot.sortedFolders) { folder in
                            Text(verbatim: folder.name).tag(UUID?.some(folder.id))
                        }
                    }
                    .accessibilityIdentifier("note.form.folder")
                }
                .werkCardRowBackground()
            }
            .werkBackground()
            .imageSource(isPhotoPickerShown: $isPhotoPickerShown, isFileImporterShown: $isFileImporterShown, onPick: coverPicked)
            // Dialog: formular.hinweis.einbandbild
            .alert("Hinweis", isPresented: $isCoverErrorShown) {
                Button("OK", role: .cancel) {}
                    .accessibilityIdentifier("note.form.cover.error.ok")
            } message: {
                Text("Diese Datei ist kein Bild, das Schreibwerk lesen kann.")
            }
            .task {
                if case .edit(let note) = mode, note.kind == .notebook {
                    coverImage = await NotebookCover.load(note.id, service: model.service)
                }
            }
            .navigationTitle(Text(verbatim: heading))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") {
                        dismiss()
                    }
                    .accessibilityIdentifier("form.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "Sichern" : kind == .pdf ? "Hinzufügen" : "Anlegen") {
                        save()
                    }
                    .disabled(isSaving)
                    .accessibilityIdentifier("form.save")
                }
            }
        }
    }

    /// Zeilen zum Einbandbild: Vorschau des Einbands, „Bild wählen“ (Fotos oder Dateien) und „Bild entfernen“.
    @ViewBuilder private var coverRows: some View {
        if let coverImage {
            NotebookCover(note: previewNote, preview: coverImage)
                .frame(height: 150)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("note.form.cover.preview")
        }
        // Dialog: formular.menue.einbandbild
        Menu {
            Button {
                isPhotoPickerShown = true
            } label: {
                Label("Foto", systemImage: "photo")
            }
            .accessibilityIdentifier("note.form.cover.photo")
            Button {
                isFileImporterShown = true
            } label: {
                Label("Bild aus Dateien", systemImage: "folder")
            }
            .accessibilityIdentifier("note.form.cover.file")
        } label: {
            // Die ganze Zeile öffnet das Menü, nicht nur die Beschriftung.
            Label("Bild wählen", systemImage: "photo.badge.plus")
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .accessibilityIdentifier("note.form.cover.choose")
        if coverImage != nil {
            Button(role: .destructive) {
                cover = .removed
                coverImage = nil
            } label: {
                Label("Bild entfernen", systemImage: "trash")
            }
            .accessibilityIdentifier("note.form.cover.remove")
        }
    }

    /// Notizbuch mit den Angaben des Formulars – für die Vorschau des Einbands.
    private var previewNote: NoteMetadata {
        var note: NoteMetadata
        switch mode {
        case .edit(let existing):
            note = existing
        case .create, .addPDF:
            note = NoteMetadata(kind: kind, title: "", coverColorHex: swatch.rawValue, createdAt: Date(), modifiedAt: Date())
        }
        note.coverColorHex = swatch.rawValue
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        note.title = trimmed.isEmpty ? model.resolvedTitle(note.title, kind: kind) : trimmed
        return note
    }

    /// Übernimmt ein gewähltes Bild als Einbandbild: verkleinert auf höchstens 1024 Bildpunkte an der langen Seite.
    ///
    /// - Parameter data: gewählte Bilddaten oder `nil`, wenn sich das Gewählte nicht lesen ließ.
    private func coverPicked(_ data: Data?) {
        guard let data, let prepared = PickedImage.prepared(data, longestSide: PickedImage.coverSide), let image = UIImage(data: prepared) else {
            isCoverErrorShown = true
            return
        }
        cover = .chosen(prepared)
        coverImage = image
    }

    /// Abschnitt „Papier“ mit Lineatur und Format (Notizbuch und lose Notiz).
    private var paperSection: some View {
        Section {
            Picker("Lineatur", selection: $style) {
                ForEach(PaperStyle.allCases) { style in
                    Label(style.displayName, systemImage: style.systemImage).tag(style)
                }
            }
            .accessibilityIdentifier("note.form.style")
            Picker("Format", selection: $format) {
                ForEach(PaperFormat.allCases) { format in
                    Text(verbatim: format.displayName).tag(format)
                }
            }
            .accessibilityIdentifier("note.form.format")
        } header: {
            Text("Papier")
        } footer: {
            if isEditing {
                Text("Gilt für neue Seiten. Bestehende Seiten behalten ihr Papier.")
            }
        }
        .werkCardRowBackground()
    }

    /// Legt die Notiz an bzw. übernimmt die Änderungen und schließt das Blatt.
    private func save() {
        isSaving = true
        let paper = PaperSettings(style: style, format: format)
        Task {
            switch mode {
            case .addPDF(let url):
                // Das Blatt schließt sich sofort; der Fortschritt steht in der Bibliothek, die bedienbar bleibt.
                Task { await model.addPDF(url, title: title, coverColorHex: swatch.rawValue, folderID: folderID) }
            case .create(let kind):
                var picked: Data?
                if case .chosen(let data) = cover, kind == .notebook {
                    picked = data
                }
                await model.createNote(kind: kind, title: title, coverColorHex: swatch.rawValue, paper: paper, folderID: folderID, cover: picked)
            case .edit(let note):
                // Erst das Bild, dann die Beschreibung: Mit deren neuem Stand laden die Karten – auch auf anderen Geräten – das Bild neu.
                switch cover {
                case .chosen(let data): await model.setCover(data, for: note.id)
                case .removed: await model.setCover(nil, for: note.id)
                case .unchanged: break
                }
                await model.updateNote(note.id, title: title, coverColorHex: swatch.rawValue, paper: paper, folderID: folderID)
            }
            dismiss()
        }
    }
}
