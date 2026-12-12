//
//  SettingsView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Einstellungen – zeigt, wo die Notizen liegen, lässt einen
//  eigenen Ordner wählen (auch bei einem Cloud-Anbieter der Dateien-App)
//  oder zurück in die App wechseln, belegt die Gesten am Apple Pencil
//  (iPad) und führt zu „Über Schreibwerk“.
//
//  - `StorageFolderPicker`: Baustein mit der Ordnerwahl des Systems; auch
//    vom Hinweis „Ordner nicht erreichbar“ genutzt.
//
//  Abhängigkeiten: SwiftUI, UniformTypeIdentifiers, SchreibwerkKern,
//  WerkDesign, AppModel, StorageLocation, ToolboxStore, InkMapping, AboutView.
//

import SchreibwerkKern
import SwiftUI
import UniformTypeIdentifiers
import WerkDesign

/// Knopf, der die Ordnerwahl des Systems öffnet und den gewählten Ordner übernimmt.
struct StorageFolderPicker: View {
    /// Zustand der App.
    let app: AppModel
    /// Beschriftung des Knopfs.
    let title: LocalizedStringKey

    /// `true`, solange die Ordnerwahl offen ist.
    @State private var isPickerShown = false

    /// Knopf mit angehängter Ordnerwahl.
    var body: some View {
        Button {
            isPickerShown = true
        } label: {
            Label(title, systemImage: "folder.badge.gearshape")
        }
        .accessibilityIdentifier("storage.choose")
        .fileImporter(isPresented: $isPickerShown, allowedContentTypes: [.folder]) { result in
            if case .success(let url) = result {
                Task { await app.useFolder(url) }
            }
        }
    }
}

/// Blatt „Einstellungen“.
struct SettingsView: View {
    /// Zustand der App.
    @Bindable var app: AppModel
    /// Schließt das Blatt.
    @Environment(\.dismiss) private var dismiss
    /// Zustand der Stiftleiste (Belegung der Gesten am Apple Pencil).
    @State private var toolbox = ToolboxStore()

    /// Formular mit Ablage, Apple Pencil und „Über Schreibwerk“.
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Ort") {
                        Text(verbatim: SettingsView.locationName(app.location))
                    }
                    .accessibilityIdentifier("storage.location")
                    StorageFolderPicker(app: app, title: "Ordner wählen …")
                    if app.location?.kind == .custom {
                        Button {
                            Task { await app.useAppDocuments() }
                        } label: {
                            Label("Wieder in der App speichern", systemImage: "internaldrive")
                        }
                        .accessibilityIdentifier("storage.local")
                    }
                } header: {
                    Text("Ablage")
                } footer: {
                    Text("Wähle einen Ordner bei deinem Cloud-Anbieter in der Dateien-App, um die Notizen auf mehreren Geräten zu nutzen. Deine bisherigen Notizen werden in den neuen Ordner kopiert.")
                }
                .werkCardRowBackground()
                if UIDevice.current.userInterfaceIdiom == .pad {
                    Section {
                        Picker("Doppeltippen", selection: gestureBinding(\.doubleTapAction)) {
                            ForEach(PencilGestureAction.allCases) { action in
                                Text(verbatim: action.displayName).tag(action)
                            }
                        }
                        .accessibilityIdentifier("pencil.doubleTap")
                        Picker("Drücken", selection: gestureBinding(\.squeezeAction)) {
                            ForEach(PencilGestureAction.allCases) { action in
                                Text(verbatim: action.displayName).tag(action)
                            }
                        }
                        .accessibilityIdentifier("pencil.squeeze")
                    } header: {
                        Text("Apple Pencil")
                    } footer: {
                        Text("Lege fest, was Doppeltippen und Drücken am Apple Pencil beim Schreiben tun.")
                    }
                    .werkCardRowBackground()
                }
                Section {
                    NavigationLink {
                        AboutView()
                    } label: {
                        Label("Über Schreibwerk", systemImage: "info.circle")
                    }
                    .accessibilityIdentifier("about.open")
                }
                .werkCardRowBackground()
            }
            .werkBackground()
            .navigationTitle("Einstellungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        dismiss()
                    }
                    .accessibilityIdentifier("settings.done")
                }
            }
            .alert("Ablage", isPresented: noticeBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(verbatim: app.notice ?? "")
            }
        }
    }

    /// Bindung, die die Meldung zum Ordnerwechsel zeigt und beim Schließen zurücksetzt.
    private var noticeBinding: Binding<Bool> {
        Binding(
            get: { app.notice != nil },
            set: { isShown in
                if !isShown {
                    app.notice = nil
                }
            }
        )
    }

    /// Bindung für die Belegung einer Geste am Apple Pencil.
    ///
    /// - Parameter keyPath: Doppeltippen oder Drücken im Zustand der Stiftleiste.
    /// - Returns: Bindung, die Änderungen sofort speichert.
    private func gestureBinding(_ keyPath: WritableKeyPath<ToolboxState, PencilGestureAction>) -> Binding<PencilGestureAction> {
        Binding(
            get: { toolbox.state[keyPath: keyPath] },
            set: { action in toolbox.update { $0[keyPath: keyPath] = action } }
        )
    }

    /// Bezeichnung des Ablageorts für die Anzeige.
    ///
    /// - Parameter location: Ablageort oder `nil`.
    /// - Returns: „In der App“, der Name des gewählten Ordners oder ein Strich.
    static func locationName(_ location: StorageLocation?) -> String {
        guard let location else {
            return "–"
        }
        switch location.kind {
        case .appDocuments: return String(localized: "In der App")
        case .custom: return location.root.lastPathComponent
        case .uiTest: return String(localized: "Testordner")
        }
    }
}

/// Hinweis, dass der gewählte Ablageordner nicht erreichbar ist, mit Auswegen.
struct StorageUnavailableView: View {
    /// Zustand der App.
    let app: AppModel

    /// Hinweis mit „Erneut versuchen“, Ordnerwahl und Wechsel in die App.
    var body: some View {
        ContentUnavailableView {
            Label("Ordner nicht erreichbar", systemImage: "externaldrive.badge.exclamationmark")
        } description: {
            Text("Der gewählte Ordner für deine Notizen lässt sich gerade nicht öffnen. Deine Notizen sind dort weiterhin gespeichert.")
        } actions: {
            Button {
                Task { await app.start() }
            } label: {
                Label("Erneut versuchen", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("storage.retry")
            StorageFolderPicker(app: app, title: "Anderen Ordner wählen …")
            Button {
                Task { await app.useAppDocuments() }
            } label: {
                Label("In der App speichern", systemImage: "internaldrive")
            }
            .accessibilityIdentifier("storage.local")
        }
        .werkBackground()
    }
}
