//
//  RootView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Startansicht der App. In Version 0.0.1 zeigt sie den leeren
//  Zustand der Bibliothek und den Zugang zu „Über Schreibwerk“; die
//  Bibliothek selbst folgt in den nächsten Versionen.
//
//  Abhängigkeiten: SwiftUI, WerkDesign, AboutView.
//

import SwiftUI
import WerkDesign

/// Startansicht mit leerem Zustand und Zugang zu „Über Schreibwerk“.
struct RootView: View {
    /// `true`, solange „Über Schreibwerk“ offen ist.
    @State private var isAboutShown = false

    /// Leerer Zustand auf getönter Fläche, Info-Knopf in der Leiste.
    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label("Noch keine Notizen", systemImage: "pencil.and.scribble")
            } description: {
                Text("Hier erscheinen deine Notizbücher und losen Notizen.")
            }
            .accessibilityIdentifier("library.empty")
            .werkBackground()
            .navigationTitle(Text(verbatim: "Schreibwerk"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isAboutShown = true
                    } label: {
                        Label("Über Schreibwerk", systemImage: "info.circle")
                    }
                    .accessibilityIdentifier("about.open")
                }
            }
            .sheet(isPresented: $isAboutShown) {
                AboutView()
            }
        }
    }
}
