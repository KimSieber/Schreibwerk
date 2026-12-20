//
//  NoteAppendViews.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 19.12.2026 (v0.4.2)
//
//  Zweck: Oberfläche zum Hinzufügen einer losen Notiz zu einem Notizbuch
//  (SW-43): das, was beim Ziehen einer Notiz unterwegs ist
//  (`NoteDragItem`), die Auswahl des Notizbuchs für den Weg über das
//  Kontextmenü (`NotebookChooserSheet`) und der Hinweis mit „Rückgängig“,
//  der nach dem Hinzufügen erscheint und von selbst verschwindet
//  (`AppendNoticeBar`).
//
//  Abgrenzung: Regeln und Schreibschritte → Kern (`NoteAppend`); Zustand
//  des Hinweises → LibraryModel.
//
//  Abhängigkeiten: SwiftUI, UniformTypeIdentifiers, SchreibwerkKern,
//  WerkDesign, LibraryModel.
//

import SchreibwerkKern
import SwiftUI
import UniformTypeIdentifiers
import WerkDesign

extension UTType {
    /// Eine Notiz, die innerhalb der App gezogen wird (erklärt in der Info.plist).
    static let schreibwerkNote = UTType(exportedAs: "de.sieber-bw.schreibwerk.notiz")
}

/// Was beim Ziehen einer Notiz unterwegs ist: nur ihre Kennung.
struct NoteDragItem: Codable, Transferable {
    /// Kennung der gezogenen Notiz.
    let noteID: UUID

    /// Übertragung als eigene Art – andere Apps können damit nichts anfangen und nehmen sie nicht an.
    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .schreibwerkNote)
    }
}

/// Auswahl des Notizbuchs, dem eine lose Notiz hinzugefügt wird.
struct NotebookChooserSheet: View {
    /// Zustand der Bibliothek.
    let model: LibraryModel
    /// Lose Notiz.
    let note: NoteMetadata

    /// Schließt das Blatt.
    @Environment(\.dismiss) private var dismiss

    /// Liste der Notizbücher mit „Abbrechen“; ohne Notizbuch ein Hinweis.
    var body: some View {
        let targets = model.appendTargets(for: note.id)
        NavigationStack {
            Group {
                if targets.isEmpty {
                    ContentUnavailableView {
                        Label("Noch kein Notizbuch", systemImage: "book.closed")
                    } description: {
                        Text("Lege zuerst ein Notizbuch an.")
                    }
                    .accessibilityIdentifier("append.empty")
                } else {
                    List(targets) { notebook in
                        Button {
                            dismiss()
                            Task { await model.append(note.id, to: notebook.id) }
                        } label: {
                            HStack(spacing: WerkSpacing.regular) {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(WerkTheme.color(WerkPalette.value(fromHex: notebook.coverColorHex) ?? WerkSwatch.blue.rgb))
                                    .frame(width: 18, height: 24)
                                    .accessibilityHidden(true)
                                Text(verbatim: notebook.title)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text("Seiten: \(String(notebook.pageIDs.count))")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityIdentifier("append.target." + notebook.title)
                    }
                }
            }
            .navigationTitle(Text("Zu Notizbuch hinzufügen"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") {
                        dismiss()
                    }
                    .accessibilityIdentifier("append.cancel")
                }
            }
        }
    }
}

/// Hinweis nach dem Hinzufügen: „Zu „…“ hinzugefügt“ mit „Rückgängig“. Er liegt über dem unteren Rand des Rasters,
/// nimmt nur auf seiner eigenen Fläche Berührungen an und verschwindet von selbst.
struct AppendNoticeBar: View {
    /// Zustand der Bibliothek.
    let model: LibraryModel

    /// Leiste mit Text und Knopf; ohne Hinweis leer.
    var body: some View {
        Group {
            if let notice = model.appendNotice {
                HStack(spacing: WerkSpacing.large) {
                    Label {
                        Text("Zu „\(notice.notebookTitle)“ hinzugefügt")
                            .lineLimit(2)
                    } icon: {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(WerkTheme.accent)
                            .accessibilityHidden(true)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("append.notice")
                    Button("Rückgängig") {
                        Task { await model.undoAppend() }
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("append.undo")
                }
                .font(.subheadline)
                .padding(.horizontal, WerkSpacing.xLarge)
                .padding(.vertical, WerkSpacing.large)
                .background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                .padding(WerkSpacing.xLarge)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .onAppear {
                    UIAccessibility.post(
                        notification: .announcement, argument: String(localized: "Zu „\(notice.notebookTitle)“ hinzugefügt")
                    )
                }
            }
        }
        .animation(WerkAnimation.standard, value: model.appendNotice)
    }
}
