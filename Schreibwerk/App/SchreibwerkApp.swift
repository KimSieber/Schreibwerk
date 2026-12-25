//
//  SchreibwerkApp.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Geändert: 25.12.2026 (v0.6.1, SW-79: räumt beim Start exportierte Dateien früherer Sitzungen auf)
//
//  Zweck: Einstiegspunkt der App. Hält den App-Zustand und öffnet das
//  Hauptfenster mit der Startansicht.
//
//  Abhängigkeiten: SwiftUI, AppModel, RootView, ExportFiles.
//

import SwiftUI

/// Einstiegspunkt von Schreibwerk.
@main
struct SchreibwerkApp: App {
    /// Zustand der App für die ganze Laufzeit.
    @State private var app = AppModel()

    /// Beginnt die Sitzung: Was ein früherer Export im temporären Verzeichnis zurückgelassen hat, wird entfernt.
    init() {
        ExportFiles.clearAll()
    }

    /// Hauptfenster mit der Startansicht.
    var body: some Scene {
        WindowGroup {
            RootView(app: app)
        }
    }
}
