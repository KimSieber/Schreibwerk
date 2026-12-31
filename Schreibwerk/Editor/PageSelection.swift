//
//  PageSelection.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-66)
//
//  Zweck: Mehrere Seiten in der Seitenübersicht auswählen:
//  - `PageSelection`: welche Seiten gewählt sind, gemeinsam für Leiste und
//    Raster;
//  - `PageSelectionBar`: Kopf der Übersicht während der Auswahl mit der
//    Zahl der Seiten, den gemeinsamen Aktionen und „Fertig“;
//  - `RemovedPages`: Ordner auf dem Gerät mit dem Inhalt gelöschter
//    Seiten, solange sich das Löschen zurücknehmen lässt.
//
//  Abgrenzung: Löschen und Herauslösen selbst → NoteEditorModel und Kern
//  (PageRemoval, PageTransfer).
//
//  Abhängigkeiten: SwiftUI, WerkDesign, NoteEditorModel.
//

import SwiftUI
import WerkDesign

/// Auswahl von Seiten in der Seitenübersicht.
@Observable
final class PageSelection {
    /// `true`, solange ausgewählt wird.
    private(set) var isActive = false
    /// Gewählte Seiten.
    private(set) var pageIDs: Set<UUID> = []

    /// Beginnt die Auswahl mit einer Seite.
    ///
    /// - Parameter pageID: Seite, auf deren Kontextmenü „Auswählen“ getippt wurde.
    func begin(with pageID: UUID) {
        isActive = true
        pageIDs = [pageID]
    }

    /// Wählt eine Seite dazu oder ab.
    ///
    /// - Parameter pageID: Kennung der Seite.
    func toggle(_ pageID: UUID) {
        if pageIDs.remove(pageID) == nil {
            pageIDs.insert(pageID)
        }
    }

    /// Beendet die Auswahl.
    func end() {
        isActive = false
        pageIDs = []
    }

    /// Lässt aus, was es nicht mehr gibt – etwa eine woanders gelöschte Seite.
    ///
    /// - Parameter existing: vorhandene Seiten.
    func keep(_ existing: [UUID]) {
        pageIDs.formIntersection(existing)
    }
}

/// Inhalt gelöschter Seiten auf dem Gerät, bis der Hinweis mit „Rückgängig“ verschwindet.
nonisolated enum RemovedPages {
    /// Ordner aller Vorgänge.
    static var root: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Geloeschte-Seiten", isDirectory: true)
    }

    /// Ordner für einen neuen Vorgang; angelegt wird er beim ersten Schreiben.
    static func newDirectory() -> URL {
        root.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    /// Entfernt den Ordner eines Vorgangs, der nicht mehr zurückgenommen wird.
    ///
    /// - Parameter directory: Ordner des Vorgangs.
    static func discard(_ directory: URL) {
        // Scheitert das Entfernen, räumt der nächste Start auf; das System leert den temporären Ordner auch selbst.
        try? FileManager.default.removeItem(at: directory)
    }

    /// Räumt beim Start weg, was ein beendeter Lauf zurückgelassen hat.
    static func cleanUp() {
        discard(root)
    }
}

/// Kopf der Seitenübersicht während der Auswahl.
struct PageSelectionBar: View {
    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel
    /// `true` in der schmalen Leiste: Zahl und „Fertig“ stehen über den Aktionen.
    let isNarrow: Bool

    /// `true`, solange nach dem Löschen gefragt wird.
    @State private var isDeletionAsked = false

    /// Frage vor dem Löschen.
    ///
    /// - Parameter count: Zahl der Seiten.
    /// - Returns: Text der Rückfrage.
    static func deleteQuestion(count: Int) -> String {
        count == 1 ? String(localized: "1 Seite löschen?") : String(localized: "\(String(count)) Seiten löschen?")
    }

    /// Zahl der gewählten Seiten als Text.
    ///
    /// - Parameter count: Zahl der Seiten.
    /// - Returns: „3 gewählt“.
    static func countText(_ count: Int) -> String {
        String(localized: "\(String(count)) gewählt")
    }

    /// Zahl, Aktionen und „Fertig“.
    var body: some View {
        let layout = isNarrow ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: WerkSpacing.small))
        layout {
            HStack(spacing: WerkSpacing.small) {
                Text(verbatim: Self.countText(model.selection.pageIDs.count))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("overview.selection.count")
                Spacer(minLength: 0)
                if isNarrow {
                    doneButton
                }
            }
            HStack(spacing: WerkSpacing.small) {
                if model.note?.kind == .notebook {
                    actionButton("In neues Notizbuch kopieren", systemImage: "doc.on.doc", identifier: "overview.selection.copy") {
                        await model.extractPages(Array(model.selection.pageIDs), isMove: false)
                    }
                    actionButton("In neues Notizbuch verschieben", systemImage: "arrow.right.doc.on.clipboard", identifier: "overview.selection.move") {
                        await model.extractPages(Array(model.selection.pageIDs), isMove: true)
                    }
                }
                Button(role: .destructive) {
                    isDeletionAsked = true
                } label: {
                    icon("trash")
                }
                .accessibilityLabel(Text("Löschen"))
                .accessibilityIdentifier("overview.selection.delete")
                // Dialog: uebersicht.rueckfrage.seitenLoeschen
                .confirmationDialog(
                    Text(verbatim: Self.deleteQuestion(count: model.selection.pageIDs.count)), isPresented: $isDeletionAsked, titleVisibility: .visible
                ) {
                    Button("Löschen", role: .destructive) {
                        Task { await model.deletePages(Array(model.selection.pageIDs)) }
                    }
                    .accessibilityIdentifier("overview.selection.delete.confirm")
                } message: {
                    Text("Über den Hinweis danach lässt es sich noch zurücknehmen.")
                }
            }
            .disabled(model.selection.pageIDs.isEmpty)
            if !isNarrow {
                doneButton
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(WerkTheme.accent)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("overview.selection")
    }

    /// „Fertig“ beendet die Auswahl.
    private var doneButton: some View {
        Button("Fertig") {
            model.selection.end()
        }
        .font(.subheadline.weight(.semibold))
        .frame(minHeight: 44)
        .accessibilityIdentifier("overview.selection.done")
    }

    /// Symbol eines Knopfs mit voller Tippfläche.
    ///
    /// - Parameter systemImage: SF-Symbol.
    /// - Returns: Symbol.
    private func icon(_ systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 17, weight: .medium))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    /// Knopf für eine Aktion an allen gewählten Seiten.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - action: Aktion.
    /// - Returns: Knopf.
    private func actionButton(_ title: LocalizedStringKey, systemImage: String, identifier: String, action: @escaping () async -> Void) -> some View {
        Button {
            Task { await action() }
        } label: {
            icon(systemImage)
        }
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(identifier)
    }
}
