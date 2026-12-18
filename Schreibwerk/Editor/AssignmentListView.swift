//
//  AssignmentListView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//  Geändert: 18.12.2026 (v0.3.5: Zeichen mit der Kennung des Auftrags, SW-36)
//
//  Zweck: Listen der Aufträge einer Notiz – „Aufträge“ und
//  „Delegationen“ in einer Ansicht mit Umschalter, Filter offen (Vorgabe),
//  erledigt, alle; Delegationen wahlweise nach Empfänger gruppiert.
//  Erledigen und Wiederöffnen aus der Liste; ein Tipp auf einen Eintrag
//  öffnet seine Seite.
//
//  Abgrenzung: Auswahl, Sortierung und Gruppierung sind eine Abfrage im
//  Kern (`AssignmentList.sections`); die Ansicht zeigt nur ihr Ergebnis.
//  Eine Liste über mehrere Notizen gibt es nicht.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, AssignmentBoard,
//  AssignmentPainter (AssignmentSign).
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Listen der Aufträge einer Notiz, aus der Bibliothek geöffnet: führt dafür einen eigenen Zustand der Aufträge.
struct NoteAssignmentsSheet: View {
    /// Notiz.
    let note: NoteMetadata
    /// Öffnet die Notiz an der Seite eines Eintrags.
    let onOpen: (AssignmentEntry) -> Void
    /// Aufträge der Notiz.
    @State private var board: AssignmentBoard

    /// Legt die Ansicht an.
    ///
    /// - Parameters:
    ///   - note: Notiz.
    ///   - service: Zugriff auf die Ablage.
    ///   - onOpen: öffnet die Notiz an der Seite eines Eintrags.
    init(note: NoteMetadata, service: LibraryService, onOpen: @escaping (AssignmentEntry) -> Void) {
        self.note = note
        self.onOpen = onOpen
        _board = State(initialValue: AssignmentBoard(noteID: note.id, service: service))
    }

    /// Listen der Notiz.
    var body: some View {
        AssignmentListView(board: board, note: note, onOpen: onOpen)
    }
}

/// Listen der Aufträge und Delegationen einer Notiz.
struct AssignmentListView: View {
    /// Schlüssel, unter dem das Gerät merkt, ob Delegationen nach Empfänger gruppiert werden.
    nonisolated static let groupingKey = "assignments.groupedByRecipient"

    /// Aufträge der Notiz.
    let board: AssignmentBoard
    /// Notiz mit der aktuellen Seitenreihenfolge.
    let note: NoteMetadata
    /// Öffnet die Seite eines Eintrags und hebt sein Zeichen hervor.
    let onOpen: (AssignmentEntry) -> Void

    /// Alle Aufträge der Notiz.
    @State private var entries: [AssignmentEntry] = []
    /// `true`, sobald die Einträge einmal gelesen wurden.
    @State private var isLoaded = false
    /// Gezeigte Art.
    @State private var kind = AssignmentKind.own
    /// Gewählter Filter.
    @State private var filter = AssignmentFilter.open
    /// Delegationen nach Empfänger gruppieren; das Gerät merkt sich die Wahl.
    @AppStorage(AssignmentListView.groupingKey) private var isGrouped = false
    /// Schließt die Ansicht.
    @Environment(\.dismiss) private var dismiss

    /// Abfrage zur aktuellen Auswahl.
    private var query: AssignmentQuery {
        AssignmentQuery(kind: kind, filter: filter, grouping: kind == .delegation && isGrouped ? .recipient : .none)
    }

    /// Text eines Datums für eine Zeile.
    ///
    /// - Parameters:
    ///   - day: Datum des Auftrags oder `nil`.
    ///   - calendar: Kalender des Nutzers.
    /// - Returns: Datum in kurzer Schreibweise oder „Ohne Datum“.
    static func dateText(_ day: CalendarDay?, calendar: Calendar = .current) -> String {
        guard let date = day?.date(in: calendar) else {
            return String(localized: "Ohne Datum")
        }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    /// Prüft, ob ein offener Auftrag überfällig ist.
    ///
    /// - Parameters:
    ///   - assignment: Auftrag.
    ///   - today: heutiger Tag.
    ///   - calendar: Kalender des Nutzers.
    /// - Returns: `true`, wenn der Auftrag offen ist und sein Datum vor heute liegt.
    static func isOverdue(_ assignment: Assignment, today: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard !assignment.isDone, let day = assignment.dueDay else {
            return false
        }
        return day < CalendarDay(today, calendar: calendar)
    }

    /// Haupttext einer Zeile: die Notiz, bei Delegationen der Empfänger.
    ///
    /// - Parameter assignment: Auftrag.
    /// - Returns: Text; für fehlende Angaben ein Platzhalter.
    static func title(of assignment: Assignment) -> String {
        let note = assignment.note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard assignment.kind == .delegation else {
            return note.isEmpty ? String(localized: "Ohne Notiz") : note
        }
        let recipient = assignment.recipient.trimmingCharacters(in: .whitespacesAndNewlines)
        return recipient.isEmpty ? String(localized: "Ohne Empfänger") : recipient
    }

    /// Umschalter, Filter und Liste.
    var body: some View {
        NavigationStack {
            let sections = AssignmentList.sections(entries, query: query)
            List {
                ForEach(sections) { section in
                    Section {
                        ForEach(section.entries) { entry in
                            row(entry, number: position(of: entry, in: sections))
                        }
                    } header: {
                        if query.grouping == .recipient {
                            Text(verbatim: section.recipient ?? String(localized: "Ohne Empfänger"))
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .overlay {
                if isLoaded, sections.isEmpty {
                    ContentUnavailableView {
                        Label("Keine Einträge", systemImage: "checklist")
                    } description: {
                        Text("Aufträge entstehen in der Notiz: lange auf die Seite drücken und „Auftrag“ oder „Delegation“ wählen.")
                    }
                    .accessibilityIdentifier("assignments.empty")
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                controls
            }
            .navigationTitle(Text(verbatim: note.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        dismiss()
                    }
                    .accessibilityIdentifier("assignments.close")
                }
            }
        }
        .task(id: board.listVersion) {
            entries = await board.entries(of: note)
            isLoaded = true
        }
    }

    /// Umschalter der Art, Filter und – bei Delegationen – die Gruppierung.
    private var controls: some View {
        VStack(spacing: WerkSpacing.regular) {
            Picker("Art", selection: $kind) {
                Text("Aufträge").tag(AssignmentKind.own)
                Text("Delegationen").tag(AssignmentKind.delegation)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("assignments.kind")
            Picker("Filter", selection: $filter) {
                Text("Offen").tag(AssignmentFilter.open)
                Text("Erledigt").tag(AssignmentFilter.done)
                Text("Alle").tag(AssignmentFilter.all)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("assignments.filter")
            if kind == .delegation {
                Picker("Sortierung", selection: $isGrouped) {
                    Text("Nach Datum").tag(false)
                    Text("Nach Empfänger").tag(true)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("assignments.grouping")
            }
        }
        .padding(.horizontal, WerkSpacing.xLarge)
        .padding(.vertical, WerkSpacing.regular)
        .background(.bar)
    }

    /// Position eines Eintrags in der gezeigten Liste, ab 1 gezählt.
    ///
    /// - Parameters:
    ///   - entry: Eintrag.
    ///   - sections: gezeigte Abschnitte.
    /// - Returns: Position über alle Abschnitte hinweg.
    private func position(of entry: AssignmentEntry, in sections: [AssignmentSection]) -> Int {
        (sections.flatMap(\.entries).firstIndex { $0.id == entry.id } ?? 0) + 1
    }

    /// Zeile eines Eintrags: Zeichen, Notiz bzw. Empfänger, Datum, Seite, Vermerk und der Knopf zum Erledigen.
    ///
    /// - Parameters:
    ///   - entry: Eintrag.
    ///   - number: Position in der Liste (für Oberflächentests).
    /// - Returns: Zeile.
    private func row(_ entry: AssignmentEntry, number: Int) -> some View {
        let assignment = entry.assignment
        let note = assignment.note.trimmingCharacters(in: .whitespacesAndNewlines)
        return HStack(spacing: WerkSpacing.large) {
            Button {
                dismiss()
                onOpen(entry)
            } label: {
                HStack(spacing: WerkSpacing.large) {
                    AssignmentSign(kind: assignment.kind, isDone: assignment.isDone, size: 24, id: assignment.id)
                    VStack(alignment: .leading, spacing: WerkSpacing.tiny) {
                        Text(verbatim: Self.title(of: assignment))
                            .font(.body)
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                        if assignment.kind == .delegation, !note.isEmpty {
                            Text(verbatim: note)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        HStack(spacing: WerkSpacing.regular) {
                            Text(verbatim: Self.dateText(assignment.dueDay))
                                .foregroundStyle(Self.isOverdue(assignment) ? Color.red : Color.secondary)
                            Text("Seite \(String(entry.pageNumber))")
                                .foregroundStyle(.secondary)
                        }
                        .font(.caption)
                        if !assignment.shownCompletionNote.isEmpty {
                            Text(verbatim: assignment.shownCompletionNote)
                                .font(.caption)
                                .foregroundStyle(Color(uiColor: AssignmentPainter.doneColor))
                                .lineLimit(3)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("assignments.entry.\(number)")
            Button {
                board.setDone(assignment, pageID: entry.pageID, isDone: !assignment.isDone)
            } label: {
                Group {
                    if assignment.isDone {
                        Label("Wieder öffnen", systemImage: "arrow.uturn.backward.circle")
                    } else {
                        Label("Erledigen", systemImage: "checkmark.circle")
                    }
                }
                .labelStyle(.iconOnly)
                .font(.title2)
                .frame(width: 40, height: 40)
            }
            .buttonStyle(.borderless)
            .tint(assignment.isDone ? Color.secondary : Color(uiColor: AssignmentPainter.doneColor))
            .accessibilityIdentifier("assignments.toggle.\(number)")
        }
    }
}
