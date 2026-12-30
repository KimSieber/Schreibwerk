//
//  AssignmentWindow.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//  Geändert: 18.12.2026 (v0.3.5: Zeichen mit der Kennung des Auftrags, SW-36)
//
//  Zweck: Kleines Fenster eines Auftrags – Datum (wählbar, nicht
//  Pflicht), Notiz, bei Delegationen der Empfänger mit Vorschlägen aus
//  früher eingegebenen Empfängern; bei vorhandenen Aufträgen außerdem
//  Erledigen mit Erledigungsvermerk, Wiederöffnen und Entfernen.
//
//  Verhalten: „Fertig“ und das Schließen ohne Knopf übernehmen die
//  Eingaben. „Abbrechen“ verwirft sie – und einen gerade angelegten
//  Auftrag ganz.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, AssignmentBoard
//  (AssignmentDraft), AssignmentPainter (AssignmentSign).
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Stelle eines Auftrags in den Notizen, wenn sein Fenster aus der Auftragsliste geöffnet wurde (SW-67).
struct AssignmentPlace {
    /// Seitenzahl ab 1.
    let pageNumber: Int
    /// Springt zur Stelle.
    let show: () -> Void
}

/// Fenster eines Auftrags.
struct AssignmentWindow: View {
    /// Aufträge der Notiz.
    let board: AssignmentBoard
    /// Kennung der Seite des Auftrags.
    let pageID: UUID
    /// Auftrag beim Öffnen des Fensters.
    let assignment: Assignment
    /// `true`, wenn der Auftrag gerade angelegt wurde.
    let isNew: Bool
    /// Stelle in den Notizen; `nil`, wenn das Fenster schon dort steht.
    let place: AssignmentPlace?

    /// Eingaben.
    @State private var draft: AssignmentDraft
    /// `true`, sobald das Fenster über „Abbrechen“ oder „Entfernen“ verlassen wird.
    @State private var isDiscarded = false
    /// Rückfrage vor dem Entfernen offen.
    @State private var isRemovalAsked = false
    /// Schließt das Fenster.
    @Environment(\.dismiss) private var dismiss

    /// Legt das Fenster an.
    ///
    /// - Parameters:
    ///   - board: Aufträge der Notiz.
    ///   - pageID: Kennung der Seite des Auftrags.
    ///   - assignment: Auftrag.
    ///   - isNew: `true`, wenn der Auftrag gerade angelegt wurde.
    ///   - place: Stelle in den Notizen; `nil`, wenn das Fenster schon dort steht.
    init(board: AssignmentBoard, pageID: UUID, assignment: Assignment, isNew: Bool, place: AssignmentPlace? = nil) {
        self.place = place
        self.board = board
        self.pageID = pageID
        self.assignment = assignment
        self.isNew = isNew
        _draft = State(initialValue: AssignmentDraft(assignment))
    }

    /// Titel des Fensters.
    private var title: String {
        assignment.kind == .own ? String(localized: "Auftrag") : String(localized: "Delegation")
    }

    /// Vorschläge für den Empfänger zur bisherigen Eingabe.
    private var suggestions: [String] {
        AssignmentList.suggestions(from: board.recipients, for: draft.recipient, limit: 6)
    }

    /// Kopfzeile und Formular.
    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            Form {
                if let place {
                    Section {
                        LabeledContent("Seite") {
                            Text(verbatim: String(place.pageNumber))
                        }
                        .accessibilityIdentifier("assignment.page")
                        Button("Zur Stelle in den Notizen") {
                            commit()
                            dismiss()
                            place.show()
                        }
                        .accessibilityIdentifier("assignment.show")
                    }
                }
                Section {
                    Toggle("Datum", isOn: $draft.hasDueDay.animation(WerkAnimation.quick))
                        .accessibilityIdentifier("assignment.hasDate")
                    if draft.hasDueDay {
                        DatePicker("Fällig am", selection: $draft.dueDate, displayedComponents: .date)
                            .accessibilityIdentifier("assignment.date")
                    }
                }
                Section {
                    TextField("Notiz", text: $draft.note, axis: .vertical)
                        .lineLimit(1...4)
                        .accessibilityIdentifier("assignment.note")
                    if assignment.kind == .delegation {
                        TextField("Empfänger", text: $draft.recipient)
                            .textContentType(.name)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("assignment.recipient")
                        if !suggestions.isEmpty {
                            suggestionRow
                        }
                    }
                }
                if !isNew {
                    Section {
                        Toggle("Erledigt", isOn: $draft.isDone.animation(WerkAnimation.quick))
                            .accessibilityIdentifier("assignment.done")
                        if draft.isDone {
                            TextField("Erledigungsvermerk", text: $draft.completionNote, axis: .vertical)
                                .lineLimit(1...6)
                                .accessibilityIdentifier("assignment.completionNote")
                        }
                    }
                    Section {
                        Button("Entfernen", role: .destructive) {
                            isRemovalAsked = true
                        }
                        .accessibilityIdentifier("assignment.remove")
                    }
                }
            }
        }
        // Über der Bildschirmtastatur bleiben im Querformat nur rund 300 Punkt. Eine größere Mindesthöhe schöbe die Kopfzeile
        // mit „Fertig“ aus dem Fenster; so rollt stattdessen das Formular.
        .frame(minWidth: 340, idealWidth: 380, minHeight: 200, idealHeight: isNew ? 400 : 540)
        .presentationDetents([.medium, .large])
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("assignment.window")
        .task {
            await board.loadRecipients()
        }
        .onDisappear {
            commit()
        }
        // Dialog: auftrag.rueckfrage.entfernen
        .confirmationDialog("Diesen Eintrag entfernen?", isPresented: $isRemovalAsked, titleVisibility: .visible) {
            Button("Entfernen", role: .destructive) {
                isDiscarded = true
                board.remove(assignment.id, pageID: pageID)
                dismiss()
            }
            .accessibilityIdentifier("assignment.remove.confirm")
            Button("Abbrechen", role: .cancel) {}
        }
    }

    /// Kopfzeile: „Abbrechen“, Zeichen mit Titel, „Fertig“.
    private var header: some View {
        HStack {
            Button("Abbrechen") {
                isDiscarded = true
                if isNew {
                    board.remove(assignment.id, pageID: pageID)
                }
                dismiss()
            }
            .accessibilityIdentifier("assignment.cancel")
            Spacer()
            HStack(spacing: WerkSpacing.regular) {
                AssignmentSign(kind: assignment.kind, isDone: draft.isDone, size: 20, id: assignment.id)
                Text(verbatim: title)
                    .font(.headline)
            }
            Spacer()
            Button("Fertig") {
                dismiss()
            }
            .fontWeight(.semibold)
            .accessibilityIdentifier("assignment.finish")
        }
        .padding(.horizontal, WerkSpacing.xLarge)
        .padding(.vertical, WerkSpacing.large)
    }

    /// Vorschläge für den Empfänger als antippbare Namen.
    private var suggestionRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: WerkSpacing.regular) {
                ForEach(Array(suggestions.enumerated()), id: \.element) { index, name in
                    Button {
                        draft.recipient = name
                    } label: {
                        Text(verbatim: name)
                            .font(.callout)
                            .padding(.horizontal, WerkSpacing.large)
                            .padding(.vertical, WerkSpacing.small)
                            .background(WerkTheme.accent.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("assignment.suggestion.\(index)")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("assignment.suggestions")
    }

    /// Übernimmt die Eingaben, wenn das Fenster nicht über „Abbrechen“ oder „Entfernen“ verlassen wurde.
    ///
    /// Geändert wird der Stand, den der Auftrag jetzt hat – hat ihn inzwischen
    /// ein anderes Gerät geändert, bleiben dessen übrige Angaben erhalten.
    private func commit() {
        guard !isDiscarded else {
            return
        }
        isDiscarded = true
        guard draft.applied(to: assignment) != nil else {
            return
        }
        let latest = board.latest(assignment)
        if let changed = draft.applied(to: latest) {
            board.save(changed, pageID: pageID)
        }
    }
}
