//
//  FolderFormSheet.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Blatt zum Anlegen und Bearbeiten eines Ordners – Name und
//  Kennfarbe.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, LibraryModel,
//  SwatchGrid.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Blatt zum Anlegen oder Bearbeiten eines Ordners.
struct FolderFormSheet: View {
    /// Zustand der Bibliothek.
    let model: LibraryModel
    /// Zu bearbeitender Ordner; `nil` = neuer Ordner.
    let folder: LibraryFolder?

    /// Schließt das Blatt.
    @Environment(\.dismiss) private var dismiss
    /// Name.
    @State private var name: String
    /// Kennfarbe.
    @State private var swatch: WerkSwatch
    /// `true`, solange gespeichert wird.
    @State private var isSaving = false

    /// Legt das Blatt an und füllt die Felder vor.
    ///
    /// - Parameters:
    ///   - model: Zustand der Bibliothek.
    ///   - folder: zu bearbeitender Ordner oder `nil` für einen neuen.
    init(model: LibraryModel, folder: LibraryFolder?) {
        self.model = model
        self.folder = folder
        _name = State(initialValue: folder?.name ?? "")
        _swatch = State(initialValue: WerkSwatch.from(hex: folder?.colorHex) ?? .blue)
    }

    /// Formular mit Abbrechen und Sichern.
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name, prompt: Text(verbatim: model.snapshot.uniqueFolderName(base: String(localized: "Neuer Ordner"))))
                        .accessibilityIdentifier("folder.form.name")
                }
                .werkCardRowBackground()
                Section("Farbe") {
                    SwatchGrid(selection: $swatch)
                }
                .werkCardRowBackground()
            }
            .werkBackground()
            .navigationTitle(folder == nil ? Text("Neuer Ordner") : Text("Ordner bearbeiten"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") {
                        dismiss()
                    }
                    .accessibilityIdentifier("form.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(folder == nil ? "Anlegen" : "Sichern") {
                        save()
                    }
                    .disabled(isSaving)
                    .accessibilityIdentifier("form.save")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    /// Legt den Ordner an bzw. übernimmt die Änderungen und schließt das Blatt.
    private func save() {
        isSaving = true
        Task {
            if let folder {
                await model.updateFolder(folder.id, name: name, colorHex: swatch.rawValue)
            } else {
                await model.createFolder(name: name, colorHex: swatch.rawValue)
            }
            dismiss()
        }
    }
}
