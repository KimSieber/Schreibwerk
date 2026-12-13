//
//  AboutView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 12.12.2026 (v0.0.3: Seite innerhalb der Einstellungen);
//  13.12.2026 (v0.1.2: Copyright, Kontakt, Webseite)
//
//  Zweck: „Über Schreibwerk“ – Name, Version mit Build-Nummer, Lizenz,
//  Adresse des Quelltexts, Kontaktadresse, Webseite und Copyright als
//  Karte auf getönter Fläche. Wird aus den Einstellungen heraus geöffnet.
//  Die Adressen kommen aus `AppInfo`.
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
                Divider()
                    .padding(.vertical, WerkSpacing.xSmall)
                if let url = AppInfo.contactURL {
                    Link(destination: url) {
                        Label {
                            Text(verbatim: AppInfo.contactAddress)
                        } icon: {
                            Image(systemName: "envelope")
                        }
                    }
                    .accessibilityIdentifier("about.contact")
                }
                if let url = AppInfo.websiteURL {
                    Link(destination: url) {
                        Label {
                            Text(verbatim: AppInfo.websiteName)
                        } icon: {
                            Image(systemName: "globe")
                        }
                    }
                    .accessibilityIdentifier("about.website")
                }
                Text(verbatim: AppInfo.copyright)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("about.copyright")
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
