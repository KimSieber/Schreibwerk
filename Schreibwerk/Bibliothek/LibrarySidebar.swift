//
//  LibrarySidebar.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.4: Bereich „Whiteboards“)
//  Geändert: 15.12.2026 (v0.2.5: Bereich „Mindmaps“)
//  Geändert: 15.12.2026 (v0.2.6: Eintrag „Zeichnen lernen“)
//  Geändert: 22.12.2026 (v0.5.2: gemerkter Bereich bleibt beim Start gewählt, SW-56)
//
//  Zweck: Seitenleiste der Bibliothek – feste Bereiche (alle Notizen,
//  Notizbücher, lose Notizen), die Ordner mit Kennfarbe und Zähler, der
//  Papierkorb und der Zugang zu den Einstellungen. Ordner lassen sich
//  hier anlegen, bearbeiten und löschen.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, LibraryModel,
//  LibraryView (LibrarySheet), DisplayNames.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Seitenleiste mit Bereichen, Ordnern und Papierkorb.
struct LibrarySidebar: View {
    /// Zustand der Bibliothek.
    @Bindable var model: LibraryModel
    /// Offenes Blatt der Bibliothek.
    @Binding var sheet: LibrarySheet?

    /// Breitenklasse; schmal = iPhone bzw. geteiltes iPad.
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// `true`, sobald die Seitenleiste einmal aufgebaut war.
    @State private var hasAppeared = false
    /// Ordner, dessen Löschen bestätigt werden soll.
    @State private var folderToDelete: LibraryFolder?

    /// Liste der Bereiche mit Auswahl.
    var body: some View {
        List(selection: $model.selectedSection) {
            Section {
                row(.all)
                row(.notebooks)
                row(.looseNotes)
                row(.whiteboards)
                row(.mindmaps)
                row(.pdfs)
            }
            Section("Ordner") {
                ForEach(model.snapshot.sortedFolders) { folder in
                    folderRow(folder)
                }
                Button {
                    sheet = .newFolder
                } label: {
                    Label("Neuer Ordner", systemImage: "folder.badge.plus")
                }
                .accessibilityIdentifier("folder.new")
            }
            Section {
                row(.sketching)
            }
            Section {
                row(.trash)
            }
        }
        .listStyle(.sidebar)
        .werkBackground()
        .navigationTitle(Text(verbatim: "Schreibwerk"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    sheet = .settings
                } label: {
                    Label("Einstellungen", systemImage: "gearshape")
                }
                .accessibilityIdentifier("settings.open")
            }
        }
        // Dialog: bibliothek.rueckfrage.ordnerLoeschen
        .confirmationDialog(
            Text("Ordner „\(pendingFolderName)“ löschen?"),
            isPresented: deleteBinding,
            titleVisibility: .visible,
            presenting: folderToDelete
        ) { folder in
            Button("Ordner löschen", role: .destructive) {
                Task { await model.deleteFolder(folder.id) }
            }
            .accessibilityIdentifier("folder.delete.confirm")
        } message: { _ in
            Text("Die Notizen des Ordners bleiben erhalten.")
        }
        .onAppear {
            // Auf schmalen Geräten baut das System die Seitenleiste schon beim Start unter der Notizliste auf. Erst wenn
            // der Nutzer zu ihr zurückkehrt, ist kein Bereich mehr gewählt – sonst ginge der gemerkte Bereich verloren
            // und das wieder geöffnete Dokument schlösse sich (SW-56).
            if sizeClass == .compact, hasAppeared {
                model.selectedSection = nil
            }
            hasAppeared = true
        }
    }

    /// Name des Ordners, dessen Löschen gerade bestätigt werden soll.
    private var pendingFolderName: String {
        folderToDelete?.name ?? ""
    }

    /// Bindung für den Bestätigungsdialog zum Löschen eines Ordners.
    private var deleteBinding: Binding<Bool> {
        Binding(
            get: { folderToDelete != nil },
            set: { isShown in
                if !isShown {
                    folderToDelete = nil
                }
            }
        )
    }

    /// Zeile eines festen Bereichs mit Symbol und Zähler.
    ///
    /// - Parameter section: Bereich.
    /// - Returns: auswählbare Zeile.
    private func row(_ section: LibrarySection) -> some View {
        Label(section.title(in: model.snapshot), systemImage: section.systemImage)
            .badge(model.snapshot.count(in: section))
            .tag(section)
            .accessibilityIdentifier(section.testIdentifier)
    }

    /// Zeile eines Ordners mit Kennfarbe, Zähler und Aktionen.
    ///
    /// - Parameter folder: Ordner.
    /// - Returns: auswählbare Zeile mit Kontextmenü und Wischaktionen.
    private func folderRow(_ folder: LibraryFolder) -> some View {
        Label {
            Text(verbatim: folder.name)
        } icon: {
            Image(systemName: "folder.fill")
                .foregroundStyle(WerkTheme.color(WerkPalette.value(fromHex: folder.colorHex) ?? WerkSwatch.blue.rgb))
        }
        .badge(model.snapshot.count(in: .folder(folder.id)))
        .tag(LibrarySection.folder(folder.id))
        .accessibilityIdentifier("folder." + folder.name)
        // Dialog: bibliothek.kontextmenue.ordner
        .contextMenu {
            Button {
                sheet = .editFolder(folder)
            } label: {
                Label("Ordner bearbeiten", systemImage: "pencil")
            }
            Button(role: .destructive) {
                folderToDelete = folder
            } label: {
                Label("Ordner löschen", systemImage: "trash")
            }
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                folderToDelete = folder
            } label: {
                Label("Ordner löschen", systemImage: "trash")
            }
            Button {
                sheet = .editFolder(folder)
            } label: {
                Label("Ordner bearbeiten", systemImage: "pencil")
            }
            .tint(WerkTheme.accent)
        }
    }
}
