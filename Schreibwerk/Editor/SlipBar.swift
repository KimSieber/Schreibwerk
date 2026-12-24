//
//  SlipBar.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.9, SW-60)
//
//  Zweck: Bedienung der Notizzettel neben dem Blatt.
//  - `SlipBar`: Leiste des gewählten Zettels mit fünf Farben, „Auf andere
//    Seite“, Duplizieren und Löschen.
//  - `SlipPageSheet`: Auswahl der Seite, auf die der Zettel kommt.
//  - `SlipNoticeBar`: Hinweis nach dem Wechsel mit „Rückgängig“.
//  - `SlipMemory`: Farbe, mit der ein neuer Zettel beginnt.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, NoteEditorModel,
//  SlipBoard, CanvasProxy, PagePreview (NoteCard), UndoNotice.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Merkt je Gerät die Farbe, mit der ein neuer Notizzettel beginnt.
nonisolated enum SlipMemory {
    /// Schlüssel in den Einstellungen des Geräts.
    static let key = "slip.color"

    /// Zuletzt gewählte Farbe.
    ///
    /// - Parameter defaults: Einstellungen des Geräts.
    /// - Returns: Farbe; Gelb, solange nichts gemerkt ist.
    static func color(defaults: UserDefaults = .standard) -> StickyColor {
        defaults.string(forKey: key).flatMap(StickyColor.init(rawValue:)) ?? .yellow
    }

    /// Merkt eine Farbe.
    ///
    /// - Parameters:
    ///   - color: Farbe.
    ///   - defaults: Einstellungen des Geräts.
    static func remember(_ color: StickyColor, defaults: UserDefaults = .standard) {
        defaults.set(color.rawValue, forKey: key)
    }
}

/// Leiste des gewählten Notizzettels.
struct SlipBar: View {
    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel

    /// `true`, solange die Auswahl der Seite offen ist.
    @State private var isPageSheetShown = false

    /// Bringt den gewählten Zettel auf eine Seite in der Nachbarschaft.
    ///
    /// - Parameter offset: `-1` = vorige, `1` = nächste Seite.
    private func move(by offset: Int) {
        let index = model.pageIndex + offset
        guard model.pageIDs.indices.contains(index) else {
            return
        }
        Task { await model.slips.moveSelected(to: model.pageIDs[index], pageNumber: index + 1) }
    }

    /// Kapsel mit Farben und Knöpfen; auf schmalen Geräten lässt sie sich waagerecht verschieben.
    var body: some View {
        let slip = model.slips.selected
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: WerkSpacing.small) {
                ForEach(StickyColor.allCases, id: \.self) { color in
                    let isCurrent = slip?.note.color == color
                    Button {
                        SlipMemory.remember(color)
                        if let id = slip?.id {
                            model.slips.update(id) { $0.color = color }
                        }
                    } label: {
                        Circle()
                            .fill(Color(uiColor: InkMapping.color(hex: color.stripHex)))
                            .frame(width: 24, height: 24)
                            .overlay(Circle().stroke(Color.primary.opacity(0.18), lineWidth: 0.5))
                            .padding(3)
                            .overlay(Circle().stroke(WerkTheme.accent, lineWidth: isCurrent ? 2 : 0))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: color.displayName))
                    .accessibilityAddTraits(isCurrent ? .isSelected : [])
                    .accessibilityIdentifier("slip.color.\(color.rawValue)")
                }
                Divider()
                    .frame(height: 22)
                // Dialog: editor.menue.zettelSeite
                Menu {
                    Button {
                        move(by: -1)
                    } label: {
                        Label("Vorige Seite", systemImage: "chevron.left")
                    }
                    .disabled(model.pageIndex == 0)
                    .accessibilityIdentifier("slip.move.previous")
                    Button {
                        move(by: 1)
                    } label: {
                        Label("Nächste Seite", systemImage: "chevron.right")
                    }
                    .disabled(model.pageIndex >= model.pageCount - 1)
                    .accessibilityIdentifier("slip.move.next")
                    Button {
                        isPageSheetShown = true
                    } label: {
                        Label("Seite wählen …", systemImage: "square.grid.2x2")
                    }
                    .accessibilityIdentifier("slip.move.choose")
                } label: {
                    Image(systemName: "arrow.right.doc.on.clipboard")
                        .font(.system(size: 16, weight: .medium))
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .disabled(model.pageCount < 2)
                .accessibilityLabel(Text("Auf andere Seite"))
                .accessibilityIdentifier("slip.move")
                button("Duplizieren", systemImage: "plus.square.on.square", identifier: "slip.duplicate") {
                    if let size = model.page?.size {
                        model.slips.duplicateSelected(on: size)
                    }
                }
                button("Löschen", systemImage: "trash", identifier: "slip.delete") {
                    if let id = model.slips.selectedID {
                        model.slips.remove(id)
                    }
                }
                .foregroundStyle(.red)
            }
            .padding(.horizontal, WerkSpacing.large)
            .padding(.vertical, WerkSpacing.small)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 350)
        .background(WerkTheme.card, in: Capsule())
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .padding(.horizontal, WerkSpacing.large)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("slip.bar")
        // Dialog: editor.blatt.zettelSeite
        .sheet(isPresented: $isPageSheetShown) {
            SlipPageSheet(model: model)
        }
    }

    /// Knopf der Leiste.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - action: Aktion beim Tippen.
    /// - Returns: Knopf.
    private func button(_ title: LocalizedStringKey, systemImage: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .medium))
                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(identifier)
    }
}

/// Auswahl der Seite, auf die der gewählte Notizzettel kommt.
struct SlipPageSheet: View {
    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel
    /// Schließt das Blatt.
    @Environment(\.dismiss) private var dismiss

    /// Miniaturen aller Seiten; die gezeigte ist gesperrt – dort liegt der Zettel schon.
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110, maximum: 160), spacing: WerkSpacing.xLarge)], spacing: WerkSpacing.xLarge) {
                    ForEach(Array(model.pageIDs.enumerated()), id: \.element) { index, pageID in
                        Button {
                            dismiss()
                            Task { await model.slips.moveSelected(to: pageID, pageNumber: index + 1) }
                        } label: {
                            VStack(spacing: WerkSpacing.small) {
                                PagePreview(
                                    noteID: model.noteID, pageID: pageID, paper: model.note?.defaultPaper ?? .standard, stamp: model.previewStamp,
                                    service: model.service
                                )
                                .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous))
                                .shadow(color: .black.opacity(0.14), radius: 3, y: 1)
                                Text(verbatim: "\(index + 1)")
                                    .font(.caption.monospacedDigit())
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(index == model.pageIndex)
                        .opacity(index == model.pageIndex ? 0.4 : 1)
                        .accessibilityLabel(Text("Seite \(String(index + 1))"))
                        .accessibilityIdentifier("slip.page.\(index + 1)")
                    }
                }
                .padding(WerkSpacing.xLarge)
            }
            .werkBackground()
            .navigationTitle(Text("Auf andere Seite"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") {
                        dismiss()
                    }
                    .accessibilityIdentifier("slip.page.cancel")
                }
            }
        }
    }
}

/// Hinweis nach dem Wechsel eines Zettels auf eine andere Seite, mit „Rückgängig“.
struct SlipNoticeBar: View {
    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel

    /// Hinweis; ohne Vorgang leer.
    var body: some View {
        UndoNotice(text: model.slips.moveNotice.map { String(localized: "Der Notizzettel liegt jetzt auf Seite \(String($0.pageNumber))") }, identifier: "slip") {
            Task { await model.slips.undoMove() }
        }
    }
}
