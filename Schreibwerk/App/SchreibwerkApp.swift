//
//  SchreibwerkApp.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Einstiegspunkt der App. Hält den App-Zustand und öffnet das
//  Hauptfenster mit der Startansicht.
//
//  Abhängigkeiten: SwiftUI, AppModel, RootView.
//

import SwiftUI

/// Einstiegspunkt von Schreibwerk.
@main
struct SchreibwerkApp: App {
    /// Zustand der App für die ganze Laufzeit.
    @State private var app = AppModel()

    /// Hauptfenster mit der Startansicht.
    var body: some Scene {
        WindowGroup {
            RootView(app: app)
        }
    }
}
