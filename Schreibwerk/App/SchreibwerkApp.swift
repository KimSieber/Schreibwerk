//
//  SchreibwerkApp.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Einstiegspunkt der App. Öffnet das Hauptfenster mit der
//  Startansicht.
//
//  Abhängigkeiten: SwiftUI, RootView.
//

import SwiftUI

/// Einstiegspunkt von Schreibwerk.
@main
struct SchreibwerkApp: App {
    /// Hauptfenster mit der Startansicht.
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
