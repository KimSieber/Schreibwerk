//
//  NoteSync.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.1)
//  Geändert: 17.12.2026 (v0.3.2: Stände über den aufgefrischten Leseweg, gezeigte Seite im Blick)
//
//  Zweck: Abgleich einer geöffneten Notiz mit der Ablage, wenn ein anderes
//  Gerät dieselbe Notiz ändert.
//  - `noteStamps`: Stände aller Dateien der Notiz – eine billige Abfrage,
//    an der die App erkennt, ob sich überhaupt etwas geändert hat.
//  - `diskState`: Notiz, vorhandene Seiten und Inhalt der gezeigten Seite,
//    wie sie gerade in der Ablage liegen.
//  - Geschütztes Schreiben: Handschrift und Seitenbeschreibung werden nur
//    geschrieben, wenn in der Ablage noch der Stand liegt, den die App
//    kennt. Sonst erhält die App den fremden Stand zurück und führt ihn
//    mit dem eigenen zusammen, statt ihn zu überschreiben.
//  - Wiederherstellen: Eine Seite oder Notiz, die woanders gelöscht wurde,
//    während hier noch ungespeicherte Änderungen vorlagen, lässt sich
//    zurückschreiben.
//
//  Abgrenzung: Das Zusammenführen selbst → ConflictMerge (Beschreibungen)
//  und die App (Handschrift).
//
//  Abhängigkeiten: Foundation, LibraryStore, FileAccess, Modell.
//

import Foundation

/// Stand einer Notiz in der Ablage.
public struct NoteDiskState: Equatable, Sendable {
    /// Stände aller Dateien der Notiz (siehe `LibraryStore.noteStamps`).
    public var stamps: [String: FileStamp]
    /// `true`, wenn sich seit dem bekannten Stand nur durch eigenes Schreiben etwas geändert hat; mehr als die Stände ist dann nicht gelesen.
    public var isOwn = false
    /// Beschreibung der Notiz; `nil`, wenn ihre Datei fehlt.
    public var note: NoteMetadata?
    /// Vorhandene Seiten in der Reihenfolge der Notiz.
    public var existingPageIDs: [UUID]
    /// Beschreibung der gefragten Seite; `nil`, wenn sie fehlt oder sich nicht lesen lässt.
    public var page: PageMetadata?
    /// Handschrift der gefragten Seite; `nil`, wenn keine abgelegt ist.
    public var drawing: Data?

    /// Legt einen Stand an.
    ///
    /// - Parameters:
    ///   - stamps: Stände der Dateien.
    ///   - note: Beschreibung der Notiz oder `nil`.
    ///   - existingPageIDs: vorhandene Seiten.
    ///   - page: Beschreibung der gefragten Seite oder `nil`.
    ///   - drawing: Handschrift der gefragten Seite oder `nil`.
    ///   - isOwn: `true`, wenn nur eigenes Schreiben etwas geändert hat.
    public init(
        stamps: [String: FileStamp] = [:],
        note: NoteMetadata? = nil,
        existingPageIDs: [UUID] = [],
        page: PageMetadata? = nil,
        drawing: Data? = nil,
        isOwn: Bool = false
    ) {
        self.isOwn = isOwn
        self.stamps = stamps
        self.note = note
        self.existingPageIDs = existingPageIDs
        self.page = page
        self.drawing = drawing
    }
}

/// Ergebnis des geschützten Schreibens einer Handschrift.
public enum DrawingSaveResult: Equatable, Sendable {
    /// Geschrieben; der Wert ist der neue Stand der Datei.
    case written(FileStamp?)
    /// Nicht geschrieben: In der Ablage liegt ein anderer Stand als erwartet
    /// (`nil` = die Datei fehlt inzwischen).
    case changedElsewhere(Data?)
}

/// Ergebnis des geschützten Schreibens einer Seitenbeschreibung.
public enum PageSaveResult: Equatable, Sendable {
    /// Geschrieben.
    case written
    /// Nicht geschrieben: In der Ablage liegt ein anderer Stand als erwartet
    /// (`nil` = die Datei fehlt inzwischen).
    case changedElsewhere(PageMetadata?)
}

public extension LibraryStore {
    /// Stände aller Dateien einer Notiz außer den Anhängen.
    ///
    /// Anhänge ändern sich nach dem Anlegen nicht mehr und werden deshalb
    /// nicht mitgezählt.
    ///
    /// Aufgefrischt werden dabei der Ordner der Notiz, `Seiten/` und der
    /// Ordner der gezeigten Seite; die Ordner der übrigen Seiten kommen
    /// reihum an die Reihe (siehe `FileAccess.stamps`).
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: gezeigte Seite, deren Ordner bei jedem Aufruf aufgefrischt wird, oder `nil`.
    ///   - restAge: Höchstalter der Ordner der übrigen Seiten in Sekunden; `nil` = laut Einstellungen.
    /// - Returns: Stand je Datei, benannt mit dem Pfad relativ zum Notizordner; leer, wenn der Ordner fehlt.
    /// - Throws: `StorageError.notLoaded`, wenn sich ein Ordner, der aufgefrischt sein muss, nicht auffrischen lässt.
    func noteStamps(_ noteID: UUID, focus pageID: UUID? = nil, restAge: TimeInterval? = nil) throws -> [String: FileStamp] {
        try files.stamps(
            under: paths.note(noteID), skipping: [StoragePaths.attachmentsDirectory], focus: pageID.map { [paths.page(noteID, $0)] } ?? [],
            restAge: restAge
        )
    }

    /// Liest, was von einer Notiz gerade in der Ablage liegt.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Seite, deren Inhalt mitgelesen wird, oder `nil`.
    /// - Returns: Stände, Notiz, vorhandene Seiten und Inhalt der Seite.
    /// - Throws: `StorageError`, wenn sich die Beschreibung der Notiz nicht lesen lässt
    ///   oder zu neu ist; Fehler des Dateisystems.
    func diskState(noteID: UUID, pageID: UUID?) throws -> NoteDiskState {
        var state = NoteDiskState(stamps: try noteStamps(noteID, focus: pageID))
        guard try files.isPresent(paths.noteFile(noteID)) else {
            return state
        }
        let note = try loadNote(noteID)
        state.note = note
        state.existingPageIDs = try existingPageIDs(of: note)
        if let pageID {
            do {
                state.page = try loadPage(noteID: noteID, pageID: pageID)
            } catch where StorageError.isNotLoaded(error) {
                throw error
            } catch {
                state.page = nil
            }
            state.drawing = try loadDrawing(noteID: noteID, pageID: pageID)
        }
        return state
    }

    /// Schreibt die Handschrift einer Seite, sofern in der Ablage noch der bekannte Stand liegt.
    ///
    /// Verarbeitung: Stimmt der Stand der Datei mit dem bekannten überein,
    /// wird ohne weiteres Lesen geschrieben. Sonst wird der Inhalt gelesen
    /// und verglichen; weicht er ab, wird nichts geschrieben und der fremde
    /// Inhalt zurückgegeben. Der Ordner wird dafür nicht eigens aufgefrischt
    /// (seit 0.7): Verglichen wird mit dem, was das Gerät kennt.
    ///
    /// - Parameters:
    ///   - data: neue Zeichnungsdaten.
    ///   - known: Inhalt, den die App zuletzt gelesen oder geschrieben hat (`nil` = keine Datei).
    ///   - knownStamp: Stand der Datei nach dem letzten eigenen Lesen oder Schreiben, falls bekannt.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: `written` mit dem neuen Stand oder `changedElsewhere` mit dem fremden Inhalt.
    /// - Throws: Fehler des Dateisystems.
    func saveDrawing(
        _ data: Data, replacing known: Data?, knownStamp: FileStamp? = nil, noteID: UUID, pageID: UUID
    ) throws -> DrawingSaveResult {
        let url = paths.pageItem(StoragePaths.drawingFile, noteID, pageID)
        let currentStamp = try files.freshStamp(url)
        if knownStamp == nil || currentStamp != knownStamp {
            let current = try files.readIfPresent(url)
            if current != known {
                return .changedElsewhere(current)
            }
        }
        try files.write(data, to: url)
        return .written(files.stamp(url))
    }

    /// Schreibt die Beschreibung einer Seite, sofern in der Ablage noch der bekannte Stand liegt.
    ///
    /// - Parameters:
    ///   - page: neue Beschreibung.
    ///   - known: Beschreibung, die die App zuletzt gelesen oder geschrieben hat (`nil` = keine Datei).
    ///   - noteID: Kennung der Notiz.
    /// - Returns: `written` oder `changedElsewhere` mit der fremden Beschreibung.
    /// - Throws: `StorageError`, wenn sich die vorhandene Datei nicht lesen lässt; Fehler des Dateisystems.
    func savePage(_ page: PageMetadata, replacing known: PageMetadata?, noteID: UUID) throws -> PageSaveResult {
        let url = paths.pageItem(StoragePaths.pageFile, noteID, page.id)
        let current = try files.isPresent(url) ? try loadPage(noteID: noteID, pageID: page.id) : nil
        guard current == known else {
            return .changedElsewhere(current)
        }
        try savePage(page, noteID: noteID)
        // Gelöscht wird nur, was zum bekannten Stand gehörte: Eine Form, die ein anderes Gerät gerade eingefügt hat, bleibt.
        let kept = Set(page.elements.map(\.id))
        for shape in known?.elements ?? [] where shape.kind == .shape && !kept.contains(shape.id) {
            try removeShape(shape.id, in: paths.page(noteID, page.id))
        }
        return .written
    }

    /// Schreibt eine Seite zurück, die in der Notiz fehlt, und nimmt sie wieder in die Notiz auf.
    ///
    /// - Parameters:
    ///   - page: Beschreibung der Seite.
    ///   - drawing: Handschrift der Seite oder `nil`.
    ///   - noteID: Kennung der Notiz.
    ///   - index: Position, an der die Seite stand; außerhalb = ans Ende.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: geänderte Notiz.
    /// - Throws: `StorageError` beim Lesen der Notiz; Fehler des Dateisystems.
    @discardableResult
    func restorePage(_ page: PageMetadata, drawing: Data?, noteID: UUID, at index: Int, now: Date) throws -> NoteMetadata {
        var note = try loadNote(noteID)
        try savePage(page, noteID: noteID)
        if let drawing {
            try saveDrawing(drawing, noteID: noteID, pageID: page.id)
        }
        if !note.pageIDs.contains(page.id) {
            note.pageIDs.insert(page.id, at: min(max(index, 0), note.pageIDs.count))
            note.modifiedAt = now
            try saveNote(note)
        }
        return note
    }

    /// Schreibt eine Notiz zurück, deren Beschreibung in der Ablage fehlt.
    ///
    /// Verarbeitung: Die Notiz behält die Seiten, deren Beschreibung noch
    /// vorhanden ist, und zusätzlich die mitgegebene Seite. Sie liegt
    /// danach nicht im Papierkorb. Bleibt keine Seite übrig, entsteht eine
    /// leere.
    ///
    /// - Parameters:
    ///   - note: Beschreibung, wie die App sie zuletzt kannte.
    ///   - page: Seite, die die App noch im Speicher hält, oder `nil`.
    ///   - drawing: Handschrift dieser Seite oder `nil`.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: zurückgeschriebene Notiz.
    /// - Throws: Fehler des Dateisystems.
    @discardableResult
    func restoreNote(_ note: NoteMetadata, page: PageMetadata?, drawing: Data?, now: Date) throws -> NoteMetadata {
        var restored = note
        if let page {
            try savePage(page, noteID: note.id)
            if let drawing {
                try saveDrawing(drawing, noteID: note.id, pageID: page.id)
            }
            if !restored.pageIDs.contains(page.id) {
                restored.pageIDs.append(page.id)
            }
        }
        restored.pageIDs = try existingPageIDs(of: restored)
        if restored.pageIDs.isEmpty {
            let empty = PageMetadata(paper: restored.defaultPaper, createdAt: now, modifiedAt: now)
            try savePage(empty, noteID: note.id)
            restored.pageIDs = [empty.id]
        }
        restored.trashedAt = nil
        restored.modifiedAt = now
        try saveNote(restored)
        return restored
    }
}
