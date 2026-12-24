//
//  PDFWorkBar.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//
//  Zweck: Zeigt über dem unteren Rand der Bibliothek, dass gerade ein PDF
//  hinzugefügt oder dupliziert wird – mit Fortschritt und „Abbrechen“. Der
//  Rest der App bleibt dabei bedienbar.
//
//  Abhängigkeiten: SwiftUI, WerkDesign, PDFFiles (PDFLibrary).
//

import SwiftUI
import WerkDesign

/// Fortschritt beim Hinzufügen und Duplizieren eines PDF-Dokuments.
struct PDFWorkBar: View {
    /// Vorgänge mit PDF-Dokumenten.
    let pdfs: PDFLibrary

    /// Kapsel mit Titel, Fortschritt und Knopf; ohne Vorgang leer.
    var body: some View {
        Group {
            if let work = pdfs.work {
                HStack(spacing: WerkSpacing.large) {
                    VStack(alignment: .leading, spacing: WerkSpacing.xSmall) {
                        Text("„\(work.title)“ wird hinzugefügt …")
                            .lineLimit(1)
                        ProgressView(value: work.progress ?? 0)
                            .frame(width: 180)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("pdf.work")
                    Button("Abbrechen", action: pdfs.cancel)
                        .fontWeight(.semibold)
                        .accessibilityIdentifier("pdf.work.cancel")
                }
                .font(.subheadline)
                .padding(.horizontal, WerkSpacing.xLarge)
                .padding(.vertical, WerkSpacing.large)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: WerkCornerRadius.large, style: .continuous))
                .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                .padding(WerkSpacing.regular)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(WerkAnimation.standard, value: pdfs.work != nil)
    }
}
