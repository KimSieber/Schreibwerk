//
//  LoadingCover.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//
//  Zweck: Abdeckung „Wird geladen …“ für ein Dokument, dessen Inhalt auf
//  diesem Gerät noch nicht vollständig angekommen ist (Notiz, Seite,
//  Whiteboard, Mindmap, Übungsstand). Sie steht an der Stelle des Inhalts
//  und nimmt alle Eingaben auf, damit nichts geändert wird, solange der
//  Stand nicht bekannt ist. „Leer“ und „noch nicht geladen“ sehen dadurch
//  verschieden aus.
//
//  Abhängigkeiten: SwiftUI, WerkDesign.
//

import SwiftUI
import WerkDesign

/// Abdeckung für Inhalte, die noch nicht geladen sind.
struct LoadingCover: View {
    /// Kennung für Bedienungshilfen und Tests.
    static let identifier = "loading.cover"

    /// Fortschrittsanzeige mit Erklärung über dem ganzen Bereich.
    var body: some View {
        VStack(spacing: WerkSpacing.medium) {
            ProgressView()
            Text("Wird geladen …")
                .font(.headline)
            Text("Der Inhalt ist auf diesem Gerät noch nicht angekommen. Es wird selbsttätig erneut versucht.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(WerkSpacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .werkBackground()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(Self.identifier)
    }
}
