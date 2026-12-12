//
//  RootView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 12.12.2026 (v0.0.3: Bibliothek statt leerem Zustand)
//
//  Zweck: Startansicht der App. Zeigt je nach Abschnitt des Starts den
//  Ladezustand, die Bibliothek oder den Hinweis, dass der gewählte
//  Ablageordner nicht erreichbar ist.
//
//  Abhängigkeiten: SwiftUI, WerkDesign, AppModel, LibraryView,
//  StorageUnavailableView.
//

import SwiftUI
import WerkDesign

/// Startansicht: Laden, Bibliothek oder Hinweis auf fehlenden Ablageordner.
struct RootView: View {
    /// Zustand der App.
    let app: AppModel
    /// Abschnitt der Szene (aktiv, im Hintergrund).
    @Environment(\.scenePhase) private var scenePhase

    /// Ansicht zum aktuellen Abschnitt des Starts.
    var body: some View {
        Group {
            switch app.phase {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .werkBackground()
            case .storageUnavailable:
                StorageUnavailableView(app: app)
            case .ready:
                if let library = app.library {
                    LibraryView(model: library, app: app)
                }
            }
        }
        .task {
            await app.start()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, let library = app.library {
                Task { await library.reload() }
            }
        }
    }
}
