//
//  NoteEditorView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Geöffnete Notiz. In Version 0.0.3 zeigt die Ansicht die Seiten
//  der Notiz mit ihrem Papier untereinander; das Schreiben folgt in der
//  nächsten Version.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, LibraryModel,
//  NoteCard (PagePreview).
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Geöffnete Notiz mit ihren Seiten.
struct NoteEditorView: View {
    /// Kennung der Notiz.
    let noteID: UUID
    /// Zustand der Bibliothek.
    let library: LibraryModel

    /// Seiten der Notiz untereinander.
    var body: some View {
        let note = library.snapshot.note(noteID)
        ScrollView {
            LazyVStack(spacing: WerkSpacing.xLarge) {
                ForEach(note?.pageIDs ?? [], id: \.self) { pageID in
                    PagePreview(
                        noteID: noteID, pageID: pageID, paper: note?.defaultPaper ?? .standard,
                        stamp: note?.modifiedAt ?? .distantPast, service: library.service
                    )
                    .shadow(color: .black.opacity(0.16), radius: 4, y: 2)
                    .frame(maxWidth: 700)
                }
            }
            .padding(WerkSpacing.xLarge)
            .frame(maxWidth: .infinity)
        }
        .werkBackground()
        .navigationTitle(Text(verbatim: note?.title ?? ""))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("editor")
    }
}
