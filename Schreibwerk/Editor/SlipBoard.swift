//
//  SlipBoard.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.9, SW-60)
//
//  Geändert: 25.12.2026 (v0.6.1: Zustand „nicht lesbar“ je Zettel – nie überschreiben, nie entfernen, eigene Striche zurückhalten, SW-74)
//
//  Zweck: Notizzettel der gezeigten Seite: Stand im Speicher, Änderungen
//  mit ihren Schritten für „Rückgängig“, Speichern, Zusammenführen mit
//  anderen Geräten und Wechsel auf eine andere Seite.
//  - `Slip`: Beschreibung und Handschrift eines Zettels.
//  - `SlipStep`: Schritt der Rückgängig-Folge; die Folge selbst führt das
//    Blatt, gemeinsam mit seiner Handschrift.
//  - `SlipBoard`: der Zustand.
//
//  Beschreibungen werden sofort geschrieben, Handschrift nach einer Pause
//  (`SaveDelay`) und beim Sichern der Notiz. Geschrieben wird Handschrift
//  nur über den bekannten Stand; sonst wird strichweise zusammengeführt.
//  Was der Nutzer hier entfernt hat, kommt dabei nicht zurück (`RemovalLedger`).
//
//  Abgrenzung: Ansicht und Gesten → `SlipsView`; Schreiben mit dem Stift →
//  `SlipPen`; Dateien → Kern (`StickyNote`).
//
//  Abhängigkeiten: Observation, PencilKit, SchreibwerkKern, LibraryService,
//  DrawingMerger.
//

import Observation
import PencilKit
import SchreibwerkKern

/// Notizzettel mit seiner Handschrift.
struct Slip: Identifiable {
    /// Lage, Größe und Farbe.
    var note: StickyNote
    /// Handschrift in Koordinaten des Zettels; Ursprung ist seine linke obere Ecke.
    var drawing: PKDrawing
    /// `true`, wenn sich die abgelegte Handschrift auf diesem Gerät nicht lesen lässt (SW-74): Sie wird nie geschrieben und nie entfernt;
    /// `drawing` führt dann nur eigene Striche, die das Gerät zurückhält. Lage, Größe und Farbe bleiben änderbar.
    var isInkUnreadable = false

    /// Kennung.
    var id: UUID {
        note.id
    }

    /// Prüft, ob zwei Stände desselben Zettels gleich sind, vom Zeitpunkt der Änderung abgesehen.
    ///
    /// - Parameter other: anderer Stand.
    /// - Returns: `true` bei gleicher Lage, Größe, Farbe und Handschrift.
    func isSame(as other: Slip) -> Bool {
        id == other.id && note.frame == other.note.frame && note.colorName == other.note.colorName
            && isInkUnreadable == other.isInkUnreadable && DrawingMerger.isSame(drawing, other.drawing)
    }
}

/// Schritt der Rückgängig-Folge: ein Zettel davor und danach; `nil` = es gab ihn nicht.
struct SlipStep {
    /// Stand davor.
    let before: Slip?
    /// Stand danach.
    let after: Slip?

    /// Kennung des Zettels.
    var id: UUID? {
        (after ?? before)?.id
    }
}

/// Vermerk eines Wechsels auf eine andere Seite, für „Rückgängig“ im Hinweis.
struct SlipMove: Equatable {
    /// Kennung des Zettels.
    let id: UUID
    /// Rahmen auf der alten Seite.
    let frame: PageFrame
    /// Alte Seite.
    let source: UUID
    /// Neue Seite.
    let target: UUID
    /// Nummer der neuen Seite.
    let pageNumber: Int
}

/// Notizzettel der gezeigten Seite.
@Observable
final class SlipBoard {
    /// Kennung der Notiz.
    let noteID: UUID
    /// Zugriff auf die Ablage.
    @ObservationIgnored let service: LibraryService
    /// Kennung des Notizmodells, in dessen Namen geschrieben wird.
    @ObservationIgnored private let writer: UUID
    /// Liefert den aktuellen Zeitpunkt.
    @ObservationIgnored private let now: () -> Date

    /// Kennung der gezeigten Seite.
    private(set) var pageID: UUID?
    /// Zettel, der unterste zuerst.
    private(set) var items: [Slip] = []
    /// Stand der Zettel; steigt mit jeder Änderung.
    private(set) var version = 0
    /// Gewählter Zettel.
    private(set) var selectedID: UUID?
    /// Hinweis nach dem Wechsel auf eine andere Seite; verschwindet von selbst.
    private(set) var moveNotice: SlipMove?
    /// `true`, solange „Rückgängig“ des Hinweises läuft.
    @ObservationIgnored private var isUndoingMove = false

    /// Meldet einen Schritt für die gemeinsame Rückgängig-Folge des Blatts.
    @ObservationIgnored var onStep: (SlipStep) -> Void = { _ in }
    /// Wird nach jeder eigenen Änderung mit den betroffenen Seiten aufgerufen.
    @ObservationIgnored var onChange: ([UUID]) -> Void = { _ in }
    /// Wird mit dem Text eines Fehlers aufgerufen.
    @ObservationIgnored var onError: (String) -> Void = { _ in }
    /// Liefert `false`, solange nicht geschrieben werden darf (Notiz fehlt gerade).
    @ObservationIgnored var canWrite: () -> Bool = { true }
    /// Liefert `true`, solange auf einem Zettel geschrieben oder an ihm gezogen wird.
    @ObservationIgnored var isBusy: () -> Bool = { false }
    /// Wird aufgerufen, wenn sich die Handschrift eines Zettels auf diesem Gerät nicht lesen lässt; das Notizmodell meldet es einmal je Dokument.
    @ObservationIgnored var onUnreadable: () -> Void = {}

    /// Handschrift je Zettel, wie sie zuletzt gelesen oder geschrieben wurde.
    @ObservationIgnored private var knownInk: [UUID: Data] = [:]
    /// Zettel mit ungespeicherter Handschrift.
    @ObservationIgnored private var dirtyInk: Set<UUID> = []
    /// Zettel, für die das Gerät eigene Striche zurückhält (SW-74).
    @ObservationIgnored private var heldInk: Set<UUID> = []
    /// Zettel, die auf eine andere Seite gebracht wurden: Frühere Schritte der Rückgängig-Folge holen sie nicht zurück.
    @ObservationIgnored private var movedAway: Set<UUID> = []
    /// Zählt eigene Änderungen.
    @ObservationIgnored private var changeCount = 0
    /// Geplantes Speichern der Handschrift.
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    /// Wartezeit bis zum Speichern.
    @ObservationIgnored private var saveDelay = SaveDelay()
    /// Letzter eingereihter Zugriff auf die Ablage.
    @ObservationIgnored private var writeTask: Task<Void, Never>?
    /// Wartet auf das Verschwinden des Hinweises.
    @ObservationIgnored private var noticeTask: Task<Void, Never>?
    /// Zeitwerte.
    @ObservationIgnored private let timing: StorageTiming

    /// Legt den Zustand an.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - service: Zugriff auf die Ablage.
    ///   - writer: Kennung des Notizmodells.
    ///   - timing: Zeitwerte.
    ///   - now: liefert den aktuellen Zeitpunkt.
    init(
        noteID: UUID, service: LibraryService, writer: UUID = UUID(), timing: StorageTiming = .standard, now: @escaping () -> Date = Date.init
    ) {
        self.timing = timing
        self.noteID = noteID
        self.service = service
        self.writer = writer
        self.now = now
    }

    /// Zettel mit einer Kennung.
    ///
    /// - Parameter id: Kennung.
    /// - Returns: Zettel oder `nil`.
    func item(_ id: UUID?) -> Slip? {
        items.first { $0.id == id }
    }

    /// Gewählter Zettel.
    var selected: Slip? {
        item(selectedID)
    }

    /// Wählt einen Zettel oder hebt die Auswahl auf.
    ///
    /// - Parameter id: Kennung oder `nil`.
    func select(_ id: UUID?) {
        let target = item(id)?.id
        if target != selectedID {
            selectedID = target
            version += 1
        }
    }

    // MARK: - Laden und Abgleich

    /// Zettel aus dem gelesenen Stand, ohne die Striche, die der Nutzer hier entfernt hat.
    ///
    /// - Parameter stored: gelesener Stand.
    /// - Returns: Zettel.
    ///
    /// Verarbeitung: Lässt sich die Handschrift nicht lesen, gilt sie nicht als
    /// leer – der Zettel wird als nicht lesbar geführt (SW-74). Eigene Striche,
    /// die das Gerät dazu zurückhält, kommen bei lesbarem Stand hinzu und
    /// werden dann geschrieben.
    private func slip(from stored: StoredSlip) -> Slip {
        let id = stored.note.id
        let held = InkHold.strokes(service.heldInk, document: noteID, unit: RemovalLedger.unit(slip: id))
        if held.isEmpty {
            heldInk.remove(id)
        } else {
            heldInk.insert(id)
        }
        if let ink = stored.ink, !InkHold.isReadable(ink) {
            noteUnreadable(id, held: held.count)
            return Slip(note: stored.note, drawing: PKDrawing(strokes: held), isInkUnreadable: true)
        }
        let read = stored.ink.flatMap { InkHold.drawing($0) } ?? PKDrawing()
        let cleaned = DrawingMerger.dropping(removedKeys(id), from: read) ?? read
        let merged = InkHold.merged(held, into: cleaned, removed: removedKeys(id))
        if !held.isEmpty {
            if DrawingMerger.isSame(merged, cleaned) {
                releaseHeld(id)
            } else {
                dirtyInk.insert(id)
            }
        }
        return Slip(note: stored.note, drawing: merged)
    }

    /// Vermerkt im Abgleichprotokoll, dass die Handschrift eines Zettels nicht lesbar ist, und lässt es melden.
    ///
    /// - Parameters:
    ///   - id: Kennung des Zettels.
    ///   - held: Anzahl der eigenen Striche, die das Gerät zurückhält.
    private func noteUnreadable(_ id: UUID, held: Int) {
        if let pageID, let log = service.log, log.isEnabled {
            let url = service.paths.pageItem(StoragePaths.slipsDirectory, noteID, pageID)
                .appendingPathComponent(id.uuidString + StoragePaths.nodeInkSuffix)
            log.decision("nicht lesbar", at: url, detail: "zurückgehaltene eigene Striche: \(held)")
        }
        onUnreadable()
    }

    /// Gibt die zurückgehaltenen Striche eines Zettels frei: Sie stehen in der Ablage.
    ///
    /// - Parameter id: Kennung des Zettels.
    private func releaseHeld(_ id: UUID) {
        InkHold.release(service.heldInk, document: noteID, unit: RemovalLedger.unit(slip: id))
        heldInk.remove(id)
    }

    /// Führt einen Zettel als nicht lesbar: Die abgelegte Handschrift bleibt, die eigenen Striche hält das Gerät zurück.
    ///
    /// - Parameters:
    ///   - slip: Zettel im eigenen Stand.
    ///   - base: Handschrift, wie sie zuletzt gelesen oder geschrieben wurde.
    /// - Returns: Zettel, der nur noch die eigenen Striche zeigt.
    private func locked(_ slip: Slip, base: PKDrawing) -> Slip {
        var result = slip
        let own = slip.isInkUnreadable ? slip.drawing.strokes : DrawingMerger.own(of: slip.drawing.strokes, beyond: base.strokes)
        InkHold.keep(own, service.heldInk, document: noteID, unit: RemovalLedger.unit(slip: slip.id))
        if own.isEmpty {
            heldInk.remove(slip.id)
        } else {
            heldInk.insert(slip.id)
        }
        result.drawing = PKDrawing(strokes: own)
        result.isInkUnreadable = true
        dirtyInk.remove(slip.id)
        noteUnreadable(slip.id, held: own.count)
        return result
    }

    /// Übernimmt die Zettel einer neu gezeigten Seite.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite oder `nil`.
    ///   - stored: Zettel der Seite.
    func adopt(pageID: UUID?, stored: [StoredSlip]) {
        self.pageID = pageID
        dirtyInk = []
        heldInk = []
        items = stored.map(slip)
        knownInk = Dictionary(uniqueKeysWithValues: stored.compactMap { slip in slip.ink.map { (slip.note.id, $0) } })
        movedAway = []
        selectedID = nil
        changeCount += 1
        version += 1
        if !dirtyInk.isEmpty {
            scheduleSave()
        }
    }

    /// Liest die Zettel der gezeigten Seite nach und führt sie mit dem eigenen Stand zusammen.
    ///
    /// Verarbeitung: Beschreibungen gelten nach jüngerem Stand, Handschrift
    /// wird strichweise zusammengeführt; eigene ungespeicherte Striche
    /// bleiben. Solange geschrieben oder gezogen wird, wird gewartet. Ändert
    /// sich währenddessen selbst etwas, wird erneut gelesen. Sind die Zettel
    /// noch nicht geladen, bleibt der gezeigte Stand stehen (SW-78); ein
    /// anderer Fehler steht im Abgleichprotokoll – gemeldet wird er nicht,
    /// weil dieses Lesen im Hintergrund läuft und beim Schreiben nicht stören soll.
    ///
    /// - Returns: `false`, wenn die Zettel noch nicht geladen sind und der Aufrufer es erneut versuchen soll.
    @discardableResult
    func reload() async -> Bool {
        for _ in 0..<20 {
            guard let pageID else {
                return true
            }
            await waitForWrites()
            let count = changeCount, id = noteID
            let stored: [StoredSlip]
            do {
                stored = try await service.perform { try $0.loadSlips(noteID: id, pageID: pageID) }
            } catch where StorageError.isNotLoaded(error) {
                return false
            } catch {
                service.logFailure("Zettel nicht gelesen", error, at: service.paths.page(id, pageID))
                return true
            }
            if pageID != self.pageID {
                return true
            }
            if count == changeCount, !isBusy() {
                merge(stored)
                return true
            }
            try? await Task.sleep(for: .milliseconds(300))
        }
        return true
    }

    /// Führt einen gelesenen Stand mit dem eigenen zusammen.
    ///
    /// - Parameter stored: Zettel der Ablage.
    private func merge(_ stored: [StoredSlip]) {
        var merged: [Slip] = []
        for remote in stored where !movedAway.contains(remote.note.id) {
            let id = remote.note.id
            guard let local = item(id) else {
                merged.append(slip(from: remote))
                knownInk[id] = remote.ink
                continue
            }
            var result = local
            if remote.note.modifiedAt >= local.note.modifiedAt {
                result.note = remote.note
            }
            if remote.ink != knownInk[id] {
                let base = knownInk[id].flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
                if let ink = remote.ink, !InkHold.isReadable(ink) {
                    // Der fremde Stand ist nicht lesbar: Er bleibt, wie er ist; eigene ungespeicherte Striche hält das Gerät zurück.
                    let noteState = result.note
                    result = locked(local, base: base)
                    result.note = noteState
                } else {
                    let theirs = remote.ink.flatMap { InkHold.drawing($0) } ?? PKDrawing()
                    if local.isInkUnreadable {
                        // Wieder lesbar (oder entfernt): Die zurückgehaltenen eigenen Striche kommen dazu.
                        result.drawing = InkHold.merged(local.drawing.strokes, into: theirs, removed: removedKeys(id))
                        result.isInkUnreadable = false
                    } else {
                        result.drawing = DrawingMerger.merge(base: base, local: local.drawing, remote: theirs, removed: removedKeys(id))
                    }
                    if !DrawingMerger.isSame(result.drawing, theirs) {
                        dirtyInk.insert(id)
                    } else if heldInk.contains(id) {
                        releaseHeld(id)
                    }
                }
                knownInk[id] = remote.ink
            }
            merged.append(result)
        }
        // Eigenes mit ungespeicherter Handschrift bleibt, auch wenn ein anderes Gerät den Zettel gerade gelöscht hat.
        let kept = items.filter { slip in dirtyInk.contains(slip.id) && !merged.contains { $0.id == slip.id } }
        for slip in kept {
            knownInk[slip.id] = nil
            enqueueNote(slip.note)
        }
        merged = (merged + kept).sorted { StickyNote.isBelow($0.note, $1.note) }
        let isUnchanged = merged.count == items.count && zip(merged, items).allSatisfy { $0.isSame(as: $1) }
        items = merged
        if !dirtyInk.isEmpty {
            scheduleSave()
        }
        guard !isUnchanged else {
            return
        }
        if item(selectedID) == nil {
            selectedID = nil
        }
        version += 1
    }

    /// Merkmale der Striche, die der Nutzer hier von einem Zettel entfernt hat.
    ///
    /// - Parameter id: Kennung des Zettels.
    /// - Returns: Merkmale.
    private func removedKeys(_ id: UUID) -> Set<String> {
        service.removalLedger?.removed(document: noteID, unit: RemovalLedger.unit(slip: id)) ?? []
    }

    // MARK: - Ändern

    /// Fügt einen Zettel mit der Mitte an einer Stelle ein und wählt ihn.
    ///
    /// - Parameters:
    ///   - color: Farbe.
    ///   - point: Mitte in Seitenkoordinaten.
    ///   - page: Größe der Seite.
    /// - Returns: neuer Zettel oder `nil` ohne gezeigte Seite.
    @discardableResult
    func add(_ color: StickyColor, at point: CGPoint, on page: PageSize) -> Slip? {
        insert(Slip(note: StickyNote(frame: StickyRule.frame(at: point, on: page), color: color, createdAt: nextDate()), drawing: PKDrawing()))
    }

    /// Dupliziert den gewählten Zettel mit seiner Handschrift; die Kopie liegt etwas versetzt darüber und ist gewählt.
    ///
    /// - Parameter page: Größe der Seite.
    func duplicateSelected(on page: PageSize) {
        guard let source = selected else {
            return
        }
        let frame = StickyRule.moved(source.note.frame, by: CGPoint(x: 20, y: 20), on: page)
        insert(Slip(note: StickyNote(frame: frame, color: source.note.color, createdAt: nextDate()), drawing: source.drawing.rebuilt))
    }

    /// Zeitpunkt für einen neuen Zettel: jünger als alle vorhandenen, damit er oben liegt.
    ///
    /// - Returns: Zeitpunkt.
    private func nextDate() -> Date {
        let latest = items.map(\.note.createdAt).max()
        return max(now(), latest.map { $0.addingTimeInterval(1) } ?? .distantPast)
    }

    /// Nimmt einen neuen Zettel auf.
    ///
    /// - Parameter slip: Zettel.
    /// - Returns: Zettel oder `nil` ohne gezeigte Seite.
    @discardableResult
    private func insert(_ slip: Slip) -> Slip? {
        guard pageID != nil else {
            return nil
        }
        set(slip, of: slip.id)
        selectedID = slip.id
        onStep(SlipStep(before: nil, after: slip))
        return slip
    }

    /// Ändert Lage, Größe oder Farbe eines Zettels – ein Schritt für „Rückgängig“.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - change: Änderung an der Beschreibung.
    func update(_ id: UUID, _ change: (inout StickyNote) -> Void) {
        guard let before = item(id) else {
            return
        }
        var after = before
        change(&after.note)
        guard !after.isSame(as: before) else {
            return
        }
        set(after, of: id)
        onStep(SlipStep(before: before, after: after))
    }

    /// Übernimmt die geänderte Handschrift eines Zettels – ein Schritt für „Rückgängig“.
    ///
    /// - Parameters:
    ///   - drawing: Handschrift.
    ///   - id: Kennung.
    func setDrawing(_ drawing: PKDrawing, of id: UUID) {
        guard let before = item(id) else {
            return
        }
        if before.isInkUnreadable {
            // Der Zettel ist für den Stift gesperrt. Kommt dennoch ein Strich an, bleibt er auf dem Gerät.
            if let index = items.firstIndex(where: { $0.id == id }) {
                items[index].drawing = drawing
                _ = locked(items[index], base: PKDrawing())
                version += 1
            }
            return
        }
        // Dieselbe Handschrift ist kein Schritt: Ein abgebrochener Strich (langer Druck, SW-89) meldet sich ohne
        // Unterschied; als Schritt nähme er „Wiederholen“ alles, was gerade zurückgenommen wurde.
        guard !DrawingMerger.isSame(before.drawing, drawing) else {
            return
        }
        var after = before
        after.drawing = drawing
        set(after, of: id)
        onStep(SlipStep(before: before, after: after))
    }

    /// Löscht einen Zettel.
    ///
    /// - Parameter id: Kennung.
    func remove(_ id: UUID) {
        guard let before = item(id) else {
            return
        }
        guard !before.isInkUnreadable else {
            // Nicht Lesbares wird nie entfernt (SW-74).
            onError(String(localized: "Die Handschrift dieses Notizzettels kann auf diesem Gerät nicht gelesen werden. Deshalb lässt er sich hier nicht löschen."))
            return
        }
        set(nil, of: id)
        onStep(SlipStep(before: before, after: nil))
    }

    /// Wendet einen Schritt der Rückgängig-Folge an.
    ///
    /// - Parameters:
    ///   - step: Schritt.
    ///   - isUndo: `true` nimmt ihn zurück.
    func apply(_ step: SlipStep, isUndo: Bool) {
        guard let id = step.id, !movedAway.contains(id) else {
            return
        }
        var target = isUndo ? step.before : step.after
        // Neu aufgebaut: Die Fläche darf nichts aus einem Stand ergänzen, den sie selbst gezeichnet hatte (SW-47).
        if let drawing = target?.drawing {
            target?.drawing = drawing.rebuilt
        }
        set(target, of: id)
    }

    /// Setzt einen Zettel im Speicher, vermerkt entfernte Striche und plant das Schreiben.
    ///
    /// - Parameters:
    ///   - slip: neuer Stand; `nil` entfernt den Zettel.
    ///   - id: Kennung.
    private func set(_ slip: Slip?, of id: UUID) {
        guard let pageID else {
            return
        }
        let before = item(id)
        var slip = slip
        if let before, before.isInkUnreadable {
            // Nicht lesbare Handschrift bleibt, wie sie ist: Kein Schritt der Rückgängig-Folge entfernt oder ersetzt sie.
            guard slip != nil else {
                return
            }
            slip?.drawing = before.drawing
            slip?.isInkUnreadable = true
        }
        changeCount += 1
        version += 1
        guard var slip else {
            items.removeAll { $0.id == id }
            dirtyInk.remove(id)
            knownInk[id] = nil
            if selectedID == id {
                selectedID = nil
            }
            enqueue { [noteID] in try $0.removeSlip(id, noteID: noteID, pageID: pageID) }
            onChange([pageID])
            return
        }
        slip.note.modifiedAt = now()
        let isNew = before == nil
        items = (items.filter { $0.id != id } + [slip]).sorted { StickyNote.isBelow($0.note, $1.note) }
        if isNew || before?.note.frame != slip.note.frame || before?.note.colorName != slip.note.colorName {
            enqueueNote(slip.note)
        }
        if isNew ? !slip.drawing.strokes.isEmpty : !DrawingMerger.isSame(before?.drawing ?? PKDrawing(), slip.drawing) {
            service.removalLedger?.note(
                before: before.map { DrawingMerger.keys($0.drawing) } ?? [], after: DrawingMerger.keys(slip.drawing), document: noteID,
                unit: RemovalLedger.unit(slip: id)
            )
            dirtyInk.insert(id)
            scheduleSave()
        }
        onChange([pageID])
    }

    // MARK: - Schreiben

    /// Reiht das Schreiben einer Beschreibung ein.
    ///
    /// - Parameter note: Beschreibung.
    private func enqueueNote(_ note: StickyNote) {
        guard let pageID else {
            return
        }
        enqueue { [noteID] store in
            do {
                try store.saveSlip(note, noteID: noteID, pageID: pageID)
            } catch StorageError.notFound {
                // Die Seite ist inzwischen woanders gelöscht worden; das meldet der Abgleich der Notiz.
            }
        }
    }

    /// Reiht einen Zugriff hinter die laufenden ein; ist die Ablage gerade nicht geladen, wird es erneut versucht.
    ///
    /// - Parameter work: Zugriff.
    private func enqueue(_ work: @escaping @Sendable (LibraryStore) throws -> Void) {
        guard canWrite() else {
            return
        }
        let previous = writeTask, service = service, writer = writer, retryInterval = timing.retry
        writeTask = Task { [weak self] in
            await previous?.value
            for attempt in 1...AssignmentBoard.maximumAttempts {
                do {
                    try await service.perform(as: writer, work)
                    return
                } catch where StorageError.isNotLoaded(error) && attempt < AssignmentBoard.maximumAttempts {
                    try? await Task.sleep(for: retryInterval)
                } catch {
                    self?.onError(ErrorText.message(for: error))
                    return
                }
            }
        }
    }

    /// Plant das Speichern der Handschrift nach kurzer Pause, spätestens nach der Höchstzeit.
    private func scheduleSave() {
        saveTask?.cancel()
        let delay = saveDelay.noteChange(at: ProcessInfo.processInfo.systemUptime)
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            if !Task.isCancelled {
                await self?.saveInk()
            }
        }
    }

    /// Schreibt die ungespeicherte Handschrift aller Zettel.
    ///
    /// Liegt dort inzwischen ein anderer Stand, wird er strichweise mit dem eigenen zusammengeführt und das Ergebnis übernommen.
    private func saveInk() async {
        guard canWrite(), let pageID, !dirtyInk.isEmpty else {
            return
        }
        await waitForWrites()
        saveDelay.noteSaved()
        for id in dirtyInk {
            guard let slip = item(id), pageID == self.pageID else {
                continue
            }
            dirtyInk.remove(id)
            guard !slip.isInkUnreadable else {
                continue
            }
            let known = knownInk[id], drawing = slip.drawing, removed = removedKeys(id), noteID = noteID
            let data = drawing.strokes.isEmpty ? nil : drawing.dataRepresentation()
            do {
                let written = try await service.perform(as: writer) { store in
                    try store.saveSlipInk(data, replacing: known, merge: { foreign in
                        guard let theirs = InkHold.drawing(foreign) else {
                            // Nicht Lesbares wird nicht durch den eigenen Stand ersetzt (SW-74).
                            throw StorageError.unreadable(id.uuidString + StoragePaths.nodeInkSuffix)
                        }
                        let base = known.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
                        return DrawingMerger.merge(base: base, local: drawing, remote: theirs, removed: removed).dataRepresentation()
                    }, id: id, noteID: noteID, pageID: pageID)
                }
                guard pageID == self.pageID else {
                    return
                }
                knownInk[id] = written
                if heldInk.contains(id), let current = item(id), DrawingMerger.isSame(current.drawing, drawing) {
                    releaseHeld(id)
                }
                if written != data, let written, let merged = try? PKDrawing(data: written), let index = items.firstIndex(where: { $0.id == id }) {
                    // Fremde Striche sind hinzugekommen; was inzwischen hier geschrieben wurde, bleibt.
                    items[index].drawing = DrawingMerger.merge(base: drawing, local: items[index].drawing, remote: merged, removed: removed)
                    version += 1
                }
            } catch where StorageError.isNotLoaded(error) {
                dirtyInk.insert(id)
                scheduleSave()
            } catch StorageError.unreadable {
                // Ein anderes Gerät hat inzwischen einen Stand abgelegt, der sich hier nicht lesen lässt: Er bleibt; das Eigene hält das Gerät zurück.
                if pageID == self.pageID, let index = items.firstIndex(where: { $0.id == id }) {
                    items[index] = locked(items[index], base: known.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing())
                    knownInk[id] = nil
                    version += 1
                }
            } catch {
                dirtyInk.insert(id)
                onError(ErrorText.message(for: error))
            }
        }
    }

    /// Schreibt sofort alles, was noch aussteht.
    func flush() async {
        saveTask?.cancel()
        saveTask = nil
        await saveInk()
        await waitForWrites()
    }

    /// Wartet, bis alle eingereihten Zugriffe beendet sind.
    func waitForWrites() async {
        while let task = writeTask {
            await task.value
            if task == writeTask {
                writeTask = nil
            }
        }
    }

    /// Schreibt alle Zettel der gezeigten Seite noch einmal (nachdem die Seite zurückgeschrieben wurde).
    func rewriteItems() {
        for slip in items {
            knownInk[slip.id] = nil
            enqueueNote(slip.note)
            if !slip.drawing.strokes.isEmpty {
                dirtyInk.insert(slip.id)
            }
        }
        if !dirtyInk.isEmpty {
            scheduleSave()
        }
    }

    // MARK: - Andere Seite

    /// Bringt den gewählten Zettel auf eine andere Seite; danach steht der Hinweis mit „Rückgängig“ bereit.
    ///
    /// - Parameters:
    ///   - target: Kennung der neuen Seite.
    ///   - pageNumber: ihre Nummer, für den Hinweis.
    func moveSelected(to target: UUID, pageNumber: Int) async {
        guard let slip = selected, let source = pageID, target != source, canWrite() else {
            return
        }
        await flush()
        guard await transfer(slip.id, from: source, to: target, frame: slip.note.frame) else {
            return
        }
        show(SlipMove(id: slip.id, frame: slip.note.frame, source: source, target: target, pageNumber: pageNumber))
    }

    /// Nimmt den Wechsel auf eine andere Seite zurück: Der Zettel liegt wieder an seiner alten Stelle, mit dem Inhalt, den er jetzt trägt.
    ///
    /// Der Hinweis verschwindet erst, wenn das Zurücknehmen gelungen ist (SW-77). Scheitert es, erscheint die Meldung,
    /// und der Hinweis bleibt für einen erneuten Versuch stehen. Solange ein Versuch läuft, löst ein weiterer Tipp nichts aus.
    func undoMove() async {
        guard let move = moveNotice, !isUndoingMove else {
            return
        }
        isUndoingMove = true
        defer { isUndoingMove = false }
        // Solange der Versuch läuft, verschwindet der Hinweis nicht von selbst.
        noticeTask?.cancel()
        await flush()
        let isDone = await transfer(move.id, from: move.target, to: move.source, frame: move.frame)
        guard moveNotice == move else {
            return
        }
        if isDone {
            dismissNotice()
        } else {
            show(move)
        }
    }

    /// Schreibt einen Zettel auf eine andere Seite und entfernt ihn von der bisherigen.
    ///
    /// - Parameters:
    ///   - id: Kennung des Zettels.
    ///   - source: bisherige Seite.
    ///   - target: neue Seite.
    ///   - frame: gewünschter Rahmen.
    /// - Returns: `true`, wenn der Zettel am Ziel liegt.
    private func transfer(_ id: UUID, from source: UUID, to target: UUID, frame: PageFrame) async -> Bool {
        let noteID = noteID, time = now()
        do {
            try await service.perform(as: writer) { store in
                guard var slip = try store.loadSlips(noteID: noteID, pageID: source).first(where: { $0.note.id == id }) else {
                    throw StorageError.notFound(id.uuidString)
                }
                slip.note.frame = frame
                try store.moveSlip(slip, noteID: noteID, from: source, to: target, now: time)
            }
        } catch {
            onError(ErrorText.message(for: error))
            return false
        }
        if pageID == source {
            movedAway.insert(id)
            items.removeAll { $0.id == id }
            knownInk[id] = nil
            selectedID = nil
            changeCount += 1
            version += 1
        } else if pageID == target {
            movedAway.remove(id)
            await reload()
        }
        onChange([source, target])
        return true
    }

    /// Zeigt den Hinweis und lässt ihn nach einigen Sekunden verschwinden.
    ///
    /// - Parameter move: Vermerk des Wechsels.
    private func show(_ move: SlipMove) {
        moveNotice = move
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: self?.timing.notice ?? .zero)
            if !Task.isCancelled {
                self?.moveNotice = nil
            }
        }
    }

    /// Blendet den Hinweis aus.
    func dismissNotice() {
        noticeTask?.cancel()
        moveNotice = nil
    }
}
