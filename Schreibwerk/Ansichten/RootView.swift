//
//  RootView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 12.12.2026 (v0.0.3: Bibliothek statt leerem Zustand);
//  13.12.2026 (v0.1.2: Abdeckung bei eingeschalteter App-Sperre)
//  Geändert: 22.12.2026 (v0.5.2: geordneter Wechsel in den Hintergrund, SW-56)
//  Geändert: 17.12.2026 (v0.3.2: Hinweise des Systems ruhen im Hintergrund; Abgleich beim Zurückkehren)
//
//  Zweck: Startansicht der App. Zeigt je nach Abschnitt des Starts den
//  Ladezustand, die Bibliothek oder den Hinweis, dass der gewählte
//  Ablageordner nicht erreichbar ist.
//
//  Bei eingeschalteter App-Sperre meldet die Ansicht ihre Szene an
//  `LockCoverController`, der den Inhalt mit einem eigenen Fenster abdeckt.
//
//  Abhängigkeiten: SwiftUI, WerkDesign, AppModel, LibraryView,
//  StorageUnavailableView, LockCover.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Startansicht: Laden, Bibliothek oder Hinweis auf fehlenden Ablageordner.
struct RootView: View {
    /// Zustand der App.
    let app: AppModel
    /// Abschnitt der Szene (aktiv, im Hintergrund).
    @Environment(\.scenePhase) private var scenePhase
    /// Verwaltung der Abdeckfenster der App-Sperre.
    @State private var lockCover = LockCoverController()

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
        .background(LockSceneAttacher(controller: lockCover, model: app.lock))
        .task {
            await app.start()
        }
        .onChange(of: scenePhase) { _, phase in
            guard let library = app.library else {
                return
            }
            switch phase {
            case .active:
                // Die Beobachter der Ordner wieder anmelden: Das wiederholt den Hinweis an den Dateianbieter.
                FolderHints.shared.resume()
                app.ownTemplates.gate.open()
                library.enterForeground()
                app.awake.setForeground(true)
            case .background:
                app.awake.setForeground(false)
                app.ownTemplates.gate.close()
                library.enterBackground()
                FolderHints.shared.suspend()
            default:
                break
            }
        }
    }
}
