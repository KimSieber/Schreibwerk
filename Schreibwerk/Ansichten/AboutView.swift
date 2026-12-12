//
//  AboutView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 12.12.2026 (v0.0.3: Seite innerhalb der Einstellungen)
//
//  Zweck: „Über Schreibwerk“ – Name, Version mit Build-Nummer, Lizenz und
//  Adresse des Quelltexts als Karte auf getönter Fläche. Wird aus den
//  Einstellungen heraus geöffnet.
//
//  Abhängigkeiten: SwiftUI, WerkDesign, AppInfo.
//

import SwiftUI
import WerkDesign

/// Seite „Über Schreibwerk“.
struct AboutView: View {
    /// Karte mit den App-Angaben.
    var body: some View {
        ScrollView {
            VStack(spacing: WerkSpacing.regular) {
                Image(systemName: "pencil.and.scribble")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(WerkTheme.accent)
                    .accessibilityHidden(true)
                Text(verbatim: "Schreibwerk")
                    .font(.title2.weight(.semibold))
                Text("Version \(AppInfo.version) (\(AppInfo.build))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("about.version")
                Divider()
                    .padding(.vertical, WerkSpacing.xSmall)
                Text("Notizen und Notizbücher für Stift und Tastatur.")
                    .multilineTextAlignment(.center)
                Text("Quelloffen unter der MIT-Lizenz.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let url = AppInfo.repositoryURL {
                    Link(destination: url) {
                        Label("Quelltext auf GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                    .font(.footnote)
                }
            }
            .frame(maxWidth: .infinity)
            .werkCard(padding: WerkSpacing.xxLarge)
            .padding(WerkSpacing.xLarge)
        }
        .werkBackground()
        .navigationTitle("Über Schreibwerk")
        .navigationBarTitleDisplayMode(.inline)
    }
}
