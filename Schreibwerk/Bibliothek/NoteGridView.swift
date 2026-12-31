//
//  NoteGridView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.4: „Neues Whiteboard“; Aufträge nur bei Notizen)
//  Geändert: 15.12.2026 (v0.2.5: „Neue Mindmap“)
//  Geändert: 17.12.2026 (v0.3.2: Platzhalter für Einträge, die noch geladen werden; „Wird geladen …“ statt leerer Bibliothek)
//  Geändert: 19.12.2026 (v0.4.2: lose Notiz auf ein Notizbuch ziehen, „Zu Notizbuch hinzufügen …“, Hinweis mit „Rückgängig“ – SW-43)
//
//  Zweck: Raster der Notizen des gewählten Bereichs mit Suche,
//  Sortierung, Anlegen und den Aktionen je Notiz (bearbeiten, in Ordner
//  bewegen, duplizieren, Papierkorb, wiederherstellen, endgültig löschen).
//  Ein Tipp öffnet die Notiz; im Papierkorb fragt er, ob sie
//  wiederhergestellt oder endgültig gelöscht werden soll.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, LibraryModel,
//  LibraryView (LibrarySheet), NoteCard, DisplayNames, NoteAppendViews.
//

import SchreibwerkKern
import SwiftUI
import UniformTypeIdentifiers
import WerkDesign

/// Raster der Notizen eines Bereichs.
struct NoteGridView: View {
    /// Zustand der Bibliothek.
    @Bindable var model: LibraryModel
    /// Offenes Blatt der Bibliothek.
    @Binding var sheet: LibrarySheet?
    /// Öffnet eine Notiz.
    let open: (UUID) -> Void

    /// Notiz im Papierkorb, zu der die Rückfrage offen ist.
    @State private var trashedNote: NoteMetadata?
    /// Notiz, deren endgültiges Löschen bestätigt werden soll.
    @State private var noteToDelete: NoteMetadata?
    /// `true`, solange die Rückfrage „Papierkorb leeren“ offen ist.
    @State private var isEmptyTrashShown = false
    /// Notizbuch, über dem gerade eine gezogene Notiz schwebt.
    @State private var dropTarget: UUID?

    /// `true`, solange die Dateiauswahl für ein PDF offen ist.
    @State private var isPDFPickerShown = false

    /// Spalten des Rasters: so viele Karten, wie in die Breite passen.
    private let columns = [
        GridItem(.adaptive(minimum: 140, maximum: 190), spacing: WerkSpacing.xxLarge, alignment: .top),
    ]

    /// Raster, leerer Zustand, Leiste und Rückfragen.
    var body: some View {
        let notes = model.visibleNotes
        ScrollView {
            LazyVGrid(columns: columns, spacing: WerkSpacing.section) {
                ForEach(notes) { note in
                    Button {
                        tap(note)
                    } label: {
                        NoteCard(
                            note: note, hit: model.hitText(for: note.id), service: model.service, previewStamp: model.previewStamp,
                            coverRevision: model.coverRevision
                        )
                    }
                    .buttonStyle(.plain)
                    .modifier(NoteAppendDragging(model: model, note: note, target: $dropTarget))
                    // Dialog: bibliothek.kontextmenue.notiz, bibliothek.kontextmenue.notizImPapierkorb
                    .contextMenu {
                        menu(for: note)
                    }
                    .accessibilityIdentifier("note." + note.title)
                }
                ForEach(model.visiblePending) { _ in
                    PendingCard()
                }
            }
            .padding(WerkSpacing.xxLarge)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            LibraryNotices(model: model)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: 0) {
                // Dialog: bibliothek.hinweis.pdfVorgang
                PDFWorkBar(pdfs: model.pdfs)
                // Dialog: bibliothek.hinweis.hinzugefuegt
                AppendNoticeBar(model: model)
            }
        }
        .overlay {
            if notes.isEmpty, model.visiblePending.isEmpty {
                if model.isIncomplete, model.searchText.isEmpty {
                    LoadingCover()
                } else {
                    emptyState
                }
            }
        }
        .werkBackground()
        .navigationTitle(Text(verbatim: model.section.title(in: model.snapshot)))
        .searchable(text: $model.searchText, prompt: Text("Suchen"))
        .task(id: model.searchText) {
            try? await Task.sleep(for: .milliseconds(250))
            if !Task.isCancelled {
                await model.runSearch()
            }
        }
        .refreshable {
            await model.refreshIfChanged(always: true)
        }
        .toolbar {
            toolbarContent
        }
        // Dialog: bibliothek.dateiauswahl.pdf
        .fileImporter(isPresented: $isPDFPickerShown, allowedContentTypes: [.pdf]) { result in
            if case .success(let url) = result {
                sheet = .newPDF(url)
            }
        }
        // Dialog: bibliothek.rueckfrage.notizImPapierkorb
        .confirmationDialog(
            Text(verbatim: trashedNote?.title ?? ""),
            isPresented: binding(for: $trashedNote),
            titleVisibility: .visible,
            presenting: trashedNote
        ) { note in
            Button("Wiederherstellen") {
                Task { await model.setTrashed(note.id, trashed: false) }
            }
            .accessibilityIdentifier("note.restore")
            Button("Endgültig löschen", role: .destructive) {
                noteToDelete = note
            }
            .accessibilityIdentifier("note.delete")
        }
        // Dialog: bibliothek.rueckfrage.notizLoeschen
        .confirmationDialog(
            Text("„\(pendingDeleteTitle)“ endgültig löschen?"),
            isPresented: binding(for: $noteToDelete),
            titleVisibility: .visible,
            presenting: noteToDelete
        ) { note in
            Button("Endgültig löschen", role: .destructive) {
                Task { await model.deletePermanently(note.id) }
            }
            .accessibilityIdentifier("note.delete.confirm")
        } message: { _ in
            Text("Das lässt sich nicht rückgängig machen.")
        }
        // Dialog: bibliothek.rueckfrage.papierkorbLeeren
        .confirmationDialog(
            Text("Papierkorb leeren?"),
            isPresented: $isEmptyTrashShown,
            titleVisibility: .visible
        ) {
            Button("Alle endgültig löschen", role: .destructive) {
                Task { await model.emptyTrash() }
            }
            .accessibilityIdentifier("trash.empty.confirm")
        } message: {
            Text("Das lässt sich nicht rückgängig machen.")
        }
    }

    /// Titel der Notiz, deren endgültiges Löschen gerade bestätigt werden soll.
    private var pendingDeleteTitle: String {
        noteToDelete?.title ?? ""
    }

    /// Bindung, die einen Dialog zeigt, solange ein Wert gesetzt ist.
    ///
    /// - Parameter value: Zustand mit dem Gegenstand des Dialogs.
    /// - Returns: Bindung; beim Schließen wird der Wert geleert.
    private func binding(for value: Binding<NoteMetadata?>) -> Binding<Bool> {
        Binding(
            get: { value.wrappedValue != nil },
            set: { isShown in
                if !isShown {
                    value.wrappedValue = nil
                }
            }
        )
    }

    /// Reaktion auf den Tipp auf eine Notiz.
    ///
    /// - Parameter note: angetippte Notiz.
    private func tap(_ note: NoteMetadata) {
        if note.isTrashed {
            trashedNote = note
        } else {
            open(note.id)
        }
    }

    /// Hinweis, wenn der Bereich keine Notizen zeigt.
    @ViewBuilder private var emptyState: some View {
        if !model.searchText.isEmpty {
            ContentUnavailableView.search(text: model.searchText)
        } else if model.section == .trash {
            ContentUnavailableView {
                Label("Der Papierkorb ist leer", systemImage: "trash")
            }
            .accessibilityIdentifier("library.empty")
        } else {
            ContentUnavailableView {
                Label("Noch keine Notizen", systemImage: "pencil.and.scribble")
            } description: {
                Text("Lege mit dem Plus ein Notizbuch oder eine lose Notiz an.")
            }
            .accessibilityIdentifier("library.empty")
        }
    }

    /// Leiste: Sortierung und Anlegen bzw. „Papierkorb leeren“.
    @ToolbarContentBuilder private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            // Dialog: bibliothek.menue.sortierung
            Menu {
                Picker("Sortierung", selection: $model.sortOrder) {
                    ForEach(NoteSortOrder.allCases) { order in
                        Text(verbatim: order.displayName).tag(order)
                    }
                }
            } label: {
                Label("Sortierung", systemImage: "arrow.up.arrow.down")
            }
            .accessibilityIdentifier("sort.menu")
        }
        ToolbarItem(placement: .topBarTrailing) {
            if model.section == .trash {
                Button {
                    isEmptyTrashShown = true
                } label: {
                    Label("Papierkorb leeren", systemImage: "trash.slash")
                }
                .disabled(model.snapshot.count(in: .trash) == 0)
                .accessibilityIdentifier("trash.empty")
            } else {
                // Dialog: bibliothek.menue.hinzufuegen
                Menu {
                    Button {
                        sheet = .newNote(.notebook)
                    } label: {
                        Label("Neues Notizbuch", systemImage: "book.closed")
                    }
                    .accessibilityIdentifier("note.add.notebook")
                    Button {
                        sheet = .newNote(.looseNote)
                    } label: {
                        Label("Neue Notiz", systemImage: "doc.badge.plus")
                    }
                    .accessibilityIdentifier("note.add.loose")
                    Button {
                        sheet = .newNote(.whiteboard)
                    } label: {
                        Label("Neues Whiteboard", systemImage: NoteKind.whiteboard.systemImage)
                    }
                    .accessibilityIdentifier("note.add.whiteboard")
                    Button {
                        sheet = .newNote(.mindmap)
                    } label: {
                        Label("Neue Mindmap", systemImage: NoteKind.mindmap.systemImage)
                    }
                    .accessibilityIdentifier("note.add.mindmap")
                    Divider()
                    Button {
                        isPDFPickerShown = true
                    } label: {
                        Label("PDF hinzufügen …", systemImage: NoteKind.pdf.systemImage)
                    }
                    .disabled(model.pdfs.work != nil)
                    .accessibilityIdentifier("note.add.pdf")
                } label: {
                    Label("Hinzufügen", systemImage: "plus")
                }
                .accessibilityIdentifier("note.add")
            }
        }
    }

    /// Kontextmenü einer Notiz.
    ///
    /// - Parameter note: Notiz.
    /// - Returns: Aktionen passend zum Zustand (Papierkorb oder nicht).
    @ViewBuilder private func menu(for note: NoteMetadata) -> some View {
        if note.isTrashed {
            Button {
                Task { await model.setTrashed(note.id, trashed: false) }
            } label: {
                Label("Wiederherstellen", systemImage: "arrow.uturn.backward")
            }
            Button(role: .destructive) {
                noteToDelete = note
            } label: {
                Label("Endgültig löschen", systemImage: "trash")
            }
        } else {
            Button {
                open(note.id)
            } label: {
                Label("Öffnen", systemImage: "arrow.up.forward.square")
            }
            Button {
                sheet = .editNote(note)
            } label: {
                Label("Bearbeiten", systemImage: "pencil")
            }
            if note.kind.hasPages {
                Button {
                    sheet = .assignments(note)
                } label: {
                    Label("Aufträge", systemImage: "a.circle")
                }
                .accessibilityIdentifier("note.assignments")
            }
            if note.kind == .looseNote {
                // Dialog: bibliothek.menue.zuNotizbuch
                Menu {
                    Button {
                        sheet = .addToNotebook(note, isMove: true)
                    } label: {
                        Label("Verschieben …", systemImage: "arrow.right.doc.on.clipboard")
                    }
                    .accessibilityIdentifier("note.append.move")
                    Button {
                        sheet = .addToNotebook(note, isMove: false)
                    } label: {
                        Label("Kopieren …", systemImage: "doc.on.doc")
                    }
                    .accessibilityIdentifier("note.append.copy")
                } label: {
                    Label("Zu Notizbuch hinzufügen", systemImage: "text.book.closed")
                }
                .accessibilityIdentifier("note.append")
            }
            // Dialog: bibliothek.menue.inOrdnerBewegen
            Menu {
                Button {
                    Task { await model.move(note.id, toFolder: nil) }
                } label: {
                    Label("Ohne Ordner", systemImage: "tray")
                }
                ForEach(model.snapshot.sortedFolders) { folder in
                    Button {
                        Task { await model.move(note.id, toFolder: folder.id) }
                    } label: {
                        Label {
                            Text(verbatim: folder.name)
                        } icon: {
                            Image(systemName: "folder")
                        }
                    }
                }
            } label: {
                Label("In Ordner bewegen", systemImage: "folder")
            }
            Button {
                Task { await model.duplicate(note.id) }
            } label: {
                Label("Duplizieren", systemImage: "plus.square.on.square")
            }
            Divider()
            Button(role: .destructive) {
                Task { await model.setTrashed(note.id, trashed: true) }
            } label: {
                Label("In den Papierkorb", systemImage: "trash")
            }
        }
    }
}

/// Ziehen und Ablegen für „Notiz einem Notizbuch hinzufügen“ (SW-43): Eine lose Notiz lässt sich ziehen, ein Notizbuch
/// nimmt sie an und zeigt das beim Darüberziehen. Alle anderen Karten bleiben, wie sie sind.
struct NoteAppendDragging: ViewModifier {
    /// Zustand der Bibliothek.
    let model: LibraryModel
    /// Notiz der Karte.
    let note: NoteMetadata
    /// Notizbuch, über dem gerade eine gezogene Notiz schwebt.
    @Binding var target: UUID?

    /// Karte, je nach Art mit Ziehen oder mit Annahme.
    ///
    /// - Parameter content: Karte der Notiz.
    /// - Returns: Karte mit Ziehen (lose Notiz), mit Annahme (Notizbuch) oder unverändert.
    @ViewBuilder
    func body(content: Content) -> some View {
        if note.isTrashed {
            content
        } else if note.kind == .looseNote {
            content.draggable(NoteDragItem(noteID: note.id))
        } else if note.kind == .notebook {
            content
                .overlay {
                    if target == note.id {
                        RoundedRectangle(cornerRadius: WerkCornerRadius.large, style: .continuous)
                            .strokeBorder(WerkTheme.accent, lineWidth: 3)
                            .background(WerkTheme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: WerkCornerRadius.large, style: .continuous))
                            .padding(-WerkSpacing.regular)
                            .allowsHitTesting(false)
                            .accessibilityIdentifier("note.dropTarget")
                    }
                }
                .scaleEffect(target == note.id ? 1.04 : 1)
                .animation(WerkAnimation.standard, value: target)
                .dropDestination(for: NoteDragItem.self) { items, _ in
                    Self.drop(items, on: note.id, model: model)
                } isTargeted: { isOver in
                    target = Self.target(isOver: isOver, notebookID: note.id, current: target)
                }
        } else {
            content
        }
    }

    /// Nimmt abgelegte Notizen an.
    ///
    /// - Parameters:
    ///   - items: abgelegte Notizen.
    ///   - notebookID: Notizbuch, auf dem abgelegt wurde.
    ///   - model: Zustand der Bibliothek.
    /// - Returns: `true`, wenn eine lose Notiz dabei ist, die das Notizbuch annimmt.
    static func drop(_ items: [NoteDragItem], on notebookID: UUID, model: LibraryModel) -> Bool {
        guard let item = items.first(where: { model.canAppend($0.noteID, to: notebookID) }) else {
            return false
        }
        Task { await model.append(item.noteID, to: notebookID) }
        return true
    }

    /// Bestimmt, welches Notizbuch hervorgehoben ist, wenn eine gezogene Notiz eine Karte betritt oder verlässt.
    ///
    /// - Parameters:
    ///   - isOver: `true`, wenn die Notiz jetzt über der Karte schwebt.
    ///   - notebookID: Notizbuch der Karte.
    ///   - current: bisher hervorgehobenes Notizbuch.
    /// - Returns: hervorgehobenes Notizbuch; das Verlassen einer Karte löscht nur deren eigene Hervorhebung.
    static func target(isOver: Bool, notebookID: UUID, current: UUID?) -> UUID? {
        if isOver {
            return notebookID
        }
        return current == notebookID ? nil : current
    }
}
