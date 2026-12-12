//
//  PageOverviewSheet.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Übersicht aller Seiten einer Notiz als Raster von Vorschauen.
//  Ein Tipp springt zur Seite; über das Kontextmenü lassen sich Seiten
//  duplizieren, nach vorn oder hinten schieben und löschen.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, NoteEditorModel,
//  NoteCard (PagePreview).
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Blatt mit der Übersicht aller Seiten.
struct PageOverviewSheet: View {
    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel

    /// Schließt das Blatt.
    @Environment(\.dismiss) private var dismiss
    /// Seite, deren Löschen bestätigt werden soll.
    @State private var pageToDelete: UUID?

    /// Spalten des Rasters.
    private let columns = [GridItem(.adaptive(minimum: 120, maximum: 170), spacing: WerkSpacing.xLarge, alignment: .top)]

    /// Raster der Seiten mit Leiste und Rückfrage.
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: WerkSpacing.xLarge) {
                    ForEach(Array(model.pageIDs.enumerated()), id: \.element) { index, pageID in
                        cell(index: index, pageID: pageID)
                    }
                }
                .padding(WerkSpacing.xLarge)
            }
            .werkBackground()
            .navigationTitle("Seiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Task { await model.addPage() }
                    } label: {
                        Label("Neue Seite", systemImage: "plus")
                    }
                    .accessibilityIdentifier("overview.add")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        dismiss()
                    }
                    .accessibilityIdentifier("overview.done")
                }
            }
            .confirmationDialog(Text("Seite löschen?"), isPresented: deleteBinding, titleVisibility: .visible) {
                Button("Seite löschen", role: .destructive) {
                    if let pageID = pageToDelete {
                        Task { await model.deletePage(pageID) }
                    }
                }
                .accessibilityIdentifier("overview.delete.confirm")
            } message: {
                Text("Das lässt sich nicht rückgängig machen.")
            }
        }
    }

    /// Bindung für die Rückfrage zum Löschen.
    private var deleteBinding: Binding<Bool> {
        Binding(
            get: { pageToDelete != nil },
            set: { isShown in
                if !isShown {
                    pageToDelete = nil
                }
            }
        )
    }

    /// Zelle einer Seite: Vorschau, Seitenzahl und Kontextmenü.
    ///
    /// - Parameters:
    ///   - index: Position der Seite.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Knopf, der zur Seite springt.
    private func cell(index: Int, pageID: UUID) -> some View {
        let isCurrent = index == model.pageIndex
        return Button {
            Task {
                await model.goToPage(index)
                dismiss()
            }
        } label: {
            VStack(spacing: WerkSpacing.small) {
                PagePreview(
                    noteID: model.noteID, pageID: pageID, paper: model.note?.defaultPaper ?? .standard,
                    stamp: model.previewStamp, service: model.service
                )
                .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous)
                        .stroke(WerkTheme.accent, lineWidth: isCurrent ? 2.5 : 0)
                )
                .shadow(color: .black.opacity(0.14), radius: 3, y: 1)
                Text(verbatim: "\(index + 1)")
                    .font(.caption.monospacedDigit().weight(isCurrent ? .semibold : .regular))
                    .foregroundStyle(isCurrent ? WerkTheme.accent : Color.secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("overview.page.\(index + 1)")
        .contextMenu {
            Button {
                Task { await model.duplicatePage(pageID) }
            } label: {
                Label("Seite duplizieren", systemImage: "plus.square.on.square")
            }
            Button {
                Task { await model.movePage(pageID, by: -1) }
            } label: {
                Label("Nach vorn", systemImage: "arrow.left")
            }
            .disabled(index == 0)
            Button {
                Task { await model.movePage(pageID, by: 1) }
            } label: {
                Label("Nach hinten", systemImage: "arrow.right")
            }
            .disabled(index >= model.pageCount - 1)
            Divider()
            Button(role: .destructive) {
                pageToDelete = pageID
            } label: {
                Label("Seite löschen", systemImage: "trash")
            }
        }
    }
}
