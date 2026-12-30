//
//  AssignmentBoard.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//
//  Zweck: Zustand der Aufträge einer Notiz für die Oberfläche – die
//  Aufträge der gezeigten Seite, Anlegen, Ändern, Erledigen, Wiederöffnen
//  und Entfernen, die Einträge der ganzen Notiz für die Listen und die
//  früher eingegebenen Empfänger. Änderungen gelten sofort im Speicher
//  und werden nacheinander in die Ablage geschrieben.
//
//  Abgrenzung: Lage der Zeichen, Sortierung und Filter der Listen liegen
//  im Kern (`AssignmentLayout`, `AssignmentList`). Ohne gezeigte Seite
//  (Liste aus der Bibliothek) führt der Zustand nur die Einträge der Notiz.
//
//  Abhängigkeiten: Foundation, Observation, SchreibwerkKern,
//  LibraryService, ErrorText.
//

import Foundation
import Observation
import SchreibwerkKern

/// Aufträge einer Notiz, wie die Oberfläche sie zeigt und ändert.
@Observable
final class AssignmentBoard {
    /// Kennung der Notiz.
    let noteID: UUID
    /// Zugriff auf die Ablage.
    let service: LibraryService
    /// Kennung der gezeigten Seite oder `nil`.
    private(set) var pageID: UUID?
    /// Aufträge der gezeigten Seite, von oben nach unten.
    private(set) var items: [Assignment] = []
    /// Stand der Aufträge der gezeigten Seite; steigt mit jeder Änderung.
    private(set) var version = 0
    /// Stand der Aufträge der ganzen Notiz; steigt mit jeder Änderung auf irgendeiner Seite.
    private(set) var listVersion = 0
    /// Früher in dieser Ablage eingegebene Empfänger, alphabetisch.
    private(set) var recipients: [String] = []
    /// Auftrag, dessen Zeichen in den sichtbaren Ausschnitt gebracht und hervorgehoben werden soll.
    private(set) var highlightID: UUID?
    /// Stand der Anforderung zum Hervorheben; steigt mit jeder Anforderung.
    private(set) var highlightVersion = 0

    /// Wird mit dem Text eines Fehlers beim Schreiben aufgerufen.
    @ObservationIgnored var onError: (String) -> Void = { _ in }
    /// Wird nach jeder eigenen Änderung mit der Kennung der betroffenen Seite aufgerufen.
    @ObservationIgnored var onChange: (UUID) -> Void = { _ in }
    /// Liefert `false`, solange nicht in die Ablage geschrieben werden darf (Notiz fehlt dort gerade).
    @ObservationIgnored var canWrite: () -> Bool = { true }
    /// Liefert den aktuellen Zeitpunkt.
    @ObservationIgnored private let now: () -> Date
    /// Kennung des Notizmodells, in dessen Namen geschrieben wird.
    @ObservationIgnored private let writer: UUID
    /// Letzter geplanter Schreibvorgang; jeder weitere wartet auf ihn.
    @ObservationIgnored private var writeTask: Task<Void, Never>?
    /// Zählt eigene Änderungen, damit ein währenddessen gelesener Stand der Ablage verworfen wird.
    @ObservationIgnored private var changeCount = 0
    /// Zuletzt selbst gespeicherter Stand je Auftrag (siehe `latest`).
    @ObservationIgnored private var saved: [UUID: Assignment] = [:]

    /// Wartezeit vor einem erneuten Schreiben.
    @ObservationIgnored private let retryInterval: Duration

    /// Legt den Zustand an.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - service: Zugriff auf die Ablage.
    ///   - writer: Kennung des Notizmodells, in dessen Namen geschrieben wird.
    ///   - retryInterval: Wartezeit, bevor ein Schreiben an „noch nicht geladen“ erneut versucht wird.
    ///   - now: liefert den aktuellen Zeitpunkt.
    init(
        noteID: UUID, service: LibraryService, writer: UUID = UUID(), retryInterval: Duration = StorageTiming.standard.retry,
        now: @escaping () -> Date = Date.init
    ) {
        self.retryInterval = retryInterval
        self.noteID = noteID
        self.service = service
        self.writer = writer
        self.now = now
    }

    // MARK: - Gezeigte Seite

    /// Übernimmt die Aufträge einer neu gezeigten Seite.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite oder `nil`, wenn keine Seite gezeigt wird.
    ///   - items: Aufträge der Seite.
    func adopt(pageID: UUID?, items: [Assignment]) {
        self.pageID = pageID
        self.items = AssignmentLayout.ordered(items)
        changeCount += 1
        version += 1
    }

    /// Auftrag der gezeigten Seite.
    ///
    /// - Parameter id: Kennung des Auftrags.
    /// - Returns: Auftrag oder `nil`, wenn die gezeigte Seite ihn nicht hat.
    func item(_ id: UUID) -> Assignment? {
        items.first { $0.id == id }
    }

    /// Liest die Aufträge der gezeigten Seite neu aus der Ablage (Änderungen anderer Geräte).
    ///
    /// Wurde während des Lesens selbst geändert oder geblättert, wird das Gelesene verworfen. Sind die Aufträge noch
    /// nicht geladen, bleiben die gezeigten stehen (SW-78): „Noch nicht geladen“ ist nicht „keine“.
    ///
    /// - Returns: `false`, wenn die Aufträge noch nicht geladen sind und der Aufrufer es erneut versuchen soll.
    @discardableResult
    func reload() async -> Bool {
        guard let pageID else {
            return true
        }
        await waitForWrites()
        let count = changeCount
        let id = noteID
        // Der einzige Fehler dieses Lesens ist „noch nicht geladen“; eine beschädigte Datei bleibt im Kern außen vor.
        guard let loaded = try? await service.perform({ try $0.loadAssignments(noteID: id, pageID: pageID) }) else {
            return false
        }
        guard count == changeCount, pageID == self.pageID, loaded != items else {
            return true
        }
        items = loaded
        version += 1
        listVersion += 1
        return true
    }

    // MARK: - Ändern

    /// Jüngster bekannter Stand eines Auftrags.
    ///
    /// Eine Liste zeigt den Stand ihres letzten Lesens. Zwei schnelle Änderungen hintereinander – etwa zwei Wochentage –
    /// bauten sonst beide darauf auf, und die zweite nähme die erste zurück.
    ///
    /// - Parameter assignment: Auftrag, wie ihn die Oberfläche zeigt.
    /// - Returns: eigener zuletzt gespeicherter Stand, wenn er nicht älter ist; sonst der der gezeigten Seite oder der übergebene.
    func latest(_ assignment: Assignment) -> Assignment {
        let shown = item(assignment.id) ?? assignment
        guard let own = saved[assignment.id], own.modifiedAt >= shown.modifiedAt else {
            return shown
        }
        return own
    }

    /// Trägt für einen Wochentag eine Priorität ein oder nimmt sie weg (SW-55).
    ///
    /// - Parameters:
    ///   - priority: Priorität oder `nil`.
    ///   - weekday: Wochentag.
    ///   - assignment: Auftrag.
    ///   - pageID: Kennung seiner Seite.
    func plan(_ priority: PlanPriority?, on weekday: PlanWeekday, for assignment: Assignment, pageID: UUID) {
        var changed = latest(assignment)
        guard changed.weekPlan[weekday] != priority else {
            return
        }
        changed.weekPlan[weekday] = priority
        save(changed, pageID: pageID)
    }

    /// Legt auf der gezeigten Seite einen Auftrag an.
    ///
    /// - Parameters:
    ///   - kind: eigener Auftrag oder Delegation.
    ///   - y: Höhe der Erfassungsstelle in Seitenkoordinaten.
    /// - Returns: neuer Auftrag oder `nil`, wenn keine Seite gezeigt wird.
    @discardableResult
    func add(kind: AssignmentKind, y: Double) -> Assignment? {
        guard let pageID else {
            return nil
        }
        let assignment = Assignment(kind: kind, y: y, createdAt: now())
        store(assignment, pageID: pageID)
        return assignment
    }

    /// Übernimmt einen geänderten Auftrag; die Änderungszeit wird auf jetzt gesetzt.
    ///
    /// - Parameters:
    ///   - changed: Auftrag mit den neuen Angaben.
    ///   - pageID: Kennung seiner Seite.
    func save(_ changed: Assignment, pageID: UUID) {
        var assignment = changed
        assignment.modifiedAt = now()
        store(assignment, pageID: pageID)
    }

    /// Verschiebt das Zeichen eines Auftrags der gezeigten Seite nach oben oder unten; geändert wird nur seine Höhe (SW-59).
    ///
    /// - Parameters:
    ///   - id: Kennung des Auftrags.
    ///   - y: neue Höhe in Seitenkoordinaten.
    func move(_ id: UUID, to y: Double) {
        guard let pageID, var assignment = item(id), assignment.y != y else {
            return
        }
        assignment.y = y
        save(assignment, pageID: pageID)
    }

    /// Markiert einen Auftrag als erledigt oder öffnet ihn wieder.
    ///
    /// - Parameters:
    ///   - assignment: Auftrag.
    ///   - pageID: Kennung seiner Seite.
    ///   - isDone: `true` erledigt, `false` öffnet wieder.
    ///   - note: Erledigungsremark; `nil` behält den vorhandenen.
    func setDone(_ assignment: Assignment, pageID: UUID, isDone: Bool, note: String? = nil) {
        guard isDone != assignment.isDone || (isDone && note != nil && note != assignment.completionNote) else {
            return
        }
        var changed = assignment
        if isDone {
            changed.complete(note: note ?? assignment.completionNote, now: now())
        } else {
            changed.reopen(now: now())
        }
        store(changed, pageID: pageID)
    }

    /// Entfernt einen Auftrag; seine Datei wird gelöscht.
    ///
    /// - Parameters:
    ///   - id: Kennung des Auftrags.
    ///   - pageID: Kennung seiner Seite.
    func remove(_ id: UUID, pageID: UUID) {
        saved[id] = nil
        if pageID == self.pageID {
            items.removeAll { $0.id == id }
            version += 1
        }
        let noteID = noteID
        changed(on: pageID)
        enqueue { store in
            try store.removeAssignment(id, noteID: noteID, pageID: pageID)
        }
    }

    /// Schreibt alle Aufträge der gezeigten Seite noch einmal (nachdem die Seite zurückgeschrieben wurde).
    func rewriteItems() {
        guard let pageID else {
            return
        }
        let noteID = noteID
        let kept = items
        enqueue { store in
            for assignment in kept {
                try store.saveAssignment(assignment, noteID: noteID, pageID: pageID)
            }
        }
    }

    /// Setzt einen Auftrag im Speicher und plant das Schreiben.
    ///
    /// - Parameters:
    ///   - assignment: Auftrag, wie er gelten soll.
    ///   - pageID: Kennung seiner Seite.
    private func store(_ assignment: Assignment, pageID: UUID) {
        saved[assignment.id] = assignment
        if pageID == self.pageID {
            items = AssignmentLayout.ordered(items.filter { $0.id != assignment.id } + [assignment])
            version += 1
        }
        remember(recipientOf: assignment)
        let noteID = noteID
        changed(on: pageID)
        enqueue { store in
            do {
                try store.saveAssignment(assignment, noteID: noteID, pageID: pageID)
            } catch StorageError.notFound {
                // Die Seite ist inzwischen woanders gelöscht worden; das meldet der Abgleich der Notiz.
            }
        }
    }

    /// Vermerkt eine eigene Änderung.
    ///
    /// - Parameter pageID: Kennung der betroffenen Seite.
    private func changed(on pageID: UUID) {
        changeCount += 1
        listVersion += 1
        onChange(pageID)
    }

    /// Höchstzahl der Versuche, einen Auftrag zu schreiben, solange die Ablage noch nicht geladen ist.
    static let maximumAttempts = 5

    /// Reiht einen Schreibvorgang hinter die laufenden ein.
    ///
    /// - Parameter work: Zugriff auf die Ablage.
    private func enqueue(_ work: @escaping @Sendable (LibraryStore) throws -> Void) {
        guard canWrite() else {
            return
        }
        let previous = writeTask
        let service = service
        let writer = writer
        let retryInterval = retryInterval
        writeTask = Task { [weak self] in
            await previous?.value
            for attempt in 1...Self.maximumAttempts {
                do {
                    try await service.perform(as: writer, work)
                    return
                } catch where StorageError.isNotLoaded(error) && attempt < Self.maximumAttempts {
                    // Der Ordner ist gerade nicht erreichbar, oder der Zugriff wurde im Hintergrund abgebrochen: erneut versuchen.
                    try? await Task.sleep(for: retryInterval)
                } catch {
                    self?.onError(ErrorText.message(for: error))
                    return
                }
            }
        }
    }

    /// Wartet, bis alle geplanten Schreibvorgänge abgeschlossen sind.
    func waitForWrites() async {
        while let task = writeTask {
            await task.value
            if task == writeTask {
                writeTask = nil
            }
        }
    }

    // MARK: - Listen und Empfänger

    /// Alle Aufträge der Notiz mit ihren Seiten, auf dem geschriebenen Stand.
    ///
    /// - Parameter note: Notiz mit der aktuellen Seitenreihenfolge.
    /// - Returns: Einträge in Seitenreihenfolge; leer, wenn die Ablage nicht erreichbar ist.
    func entries(of note: NoteMetadata) async -> [AssignmentEntry] {
        await listing(of: note).entries
    }

    /// Alle Aufträge der Notiz und ob das schon alle sind.
    ///
    /// - Parameter note: Notiz mit der aktuellen Seitenreihenfolge.
    /// - Returns: Einträge in Seitenreihenfolge und `true`, wenn alles geladen ist.
    func listing(of note: NoteMetadata) async -> (entries: [AssignmentEntry], isComplete: Bool) {
        await waitForWrites()
        return (try? await service.perform { $0.assignmentListing(of: note) }) ?? ([], false)
    }

    /// Liest die früher eingegebenen Empfänger der Ablage.
    func loadRecipients() async {
        await waitForWrites()
        if let known = try? await service.perform({ $0.knownRecipients() }) {
            recipients = known
        }
    }

    /// Nimmt den Empfänger einer Delegation sofort in die Vorschläge auf.
    ///
    /// - Parameter assignment: gespeicherter Auftrag.
    private func remember(recipientOf assignment: Assignment) {
        let name = assignment.recipient.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = AssignmentList.recipientKey(name)
        guard assignment.kind == .delegation, !key.isEmpty else {
            return
        }
        recipients = (recipients.filter { AssignmentList.recipientKey($0) != key } + [name])
            .sorted { AssignmentList.recipientKey($0) < AssignmentList.recipientKey($1) }
    }

    // MARK: - Hervorheben

    /// Fordert an, das Zeichen eines Auftrags in den sichtbaren Ausschnitt zu bringen und kurz hervorzuheben.
    ///
    /// - Parameter id: Kennung des Auftrags.
    func requestHighlight(_ id: UUID) {
        highlightID = id
        highlightVersion += 1
    }
}

/// Eingaben im Fenster eines Auftrags.
struct AssignmentDraft: Equatable {
    /// `true`, wenn der Auftrag ein Datum hat.
    var hasDueDay: Bool
    /// Gewähltes Datum (gilt nur mit `hasDueDay`).
    var dueDate: Date
    /// Notiz.
    var note: String
    /// Empfänger (nur Delegation).
    var recipient: String
    /// Erledigt.
    var isDone: Bool
    /// Erledigungsremark.
    var completionNote: String

    /// Übernimmt die Angaben eines Auftrags.
    ///
    /// - Parameters:
    ///   - assignment: Auftrag.
    ///   - today: heutiger Tag; Vorgabe für das Datum, solange keines gesetzt ist.
    ///   - calendar: Kalender des Nutzers.
    init(_ assignment: Assignment, today: Date = Date(), calendar: Calendar = .current) {
        hasDueDay = assignment.dueDay != nil
        dueDate = assignment.dueDay?.date(in: calendar) ?? today
        note = assignment.note
        recipient = assignment.recipient
        isDone = assignment.isDone
        completionNote = assignment.completionNote
    }

    /// Überträgt die Eingaben auf einen Auftrag.
    ///
    /// - Parameters:
    ///   - assignment: Auftrag vor der Änderung.
    ///   - now: aktueller Zeitpunkt (Erledigt-Zeitpunkt).
    ///   - calendar: Kalender des Nutzers.
    /// - Returns: geänderter Auftrag oder `nil`, wenn die Eingaben nichts ändern.
    func applied(to assignment: Assignment, now: Date = Date(), calendar: Calendar = .current) -> Assignment? {
        var changed = assignment
        changed.dueDay = hasDueDay ? CalendarDay(dueDate, calendar: calendar) : nil
        changed.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if assignment.kind == .delegation {
            changed.recipient = recipient.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let remark = completionNote.trimmingCharacters(in: .whitespacesAndNewlines)
        if isDone {
            if !assignment.isDone || remark != assignment.completionNote {
                changed.complete(note: remark, now: now)
            }
        } else if assignment.isDone {
            changed.reopen(now: now)
        }
        changed.modifiedAt = assignment.modifiedAt
        return changed == assignment ? nil : changed
    }
}
