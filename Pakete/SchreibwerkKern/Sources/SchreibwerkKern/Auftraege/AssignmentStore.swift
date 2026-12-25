//
//  AssignmentStore.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//  Geändert: 17.12.2026 (v0.3.2: liest über den aufgefrischten Leseweg)
//
//  Zweck: Aufträge in der Ablage – lesen, schreiben, entfernen, alle
//  Aufträge einer Notiz, früher eingegebene Empfänger, neue Kennungen für
//  die Aufträge einer kopierten Seite, Konfliktkopien (der jüngere Stand
//  gewinnt je Auftrag) und Fundstellen der Suche an den Zeichen.
//
//  Abgrenzung: Dateien, die sich nicht lesen lassen oder aus einer
//  neueren Version stammen, werden übergangen und nie verändert.
//
//  Abhängigkeiten: Foundation, LibraryStore, StoragePaths, Assignment,
//  AssignmentList, AssignmentLayout, ConflictResolver, NoteSearch.
//

import Foundation

public extension StoragePaths {
    /// Ordner mit den Aufträgen einer Seite.
    static let assignmentsDirectory = "Auftraege"

    /// Ordner mit den Aufträgen einer Seite.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Pfad des Ordners.
    func assignments(_ noteID: UUID, _ pageID: UUID) -> URL {
        page(noteID, pageID).appendingPathComponent(Self.assignmentsDirectory, isDirectory: true)
    }

    /// Datei eines Auftrags.
    ///
    /// - Parameters:
    ///   - id: Kennung des Auftrags.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Pfad der Datei.
    func assignmentFile(_ id: UUID, _ noteID: UUID, _ pageID: UUID) -> URL {
        assignments(noteID, pageID).appendingPathComponent(Self.assignmentFileName(id), isDirectory: false)
    }

    /// Dateiname eines Auftrags.
    ///
    /// - Parameter id: Kennung des Auftrags.
    /// - Returns: `<Kennung>.json`.
    static func assignmentFileName(_ id: UUID) -> String {
        id.uuidString + ".json"
    }

    /// Kennung des Auftrags, zu dem ein Dateiname gehört.
    ///
    /// - Parameter name: Dateiname im Ordner der Aufträge.
    /// - Returns: Kennung und ob der Name eine Konfliktkopie bezeichnet; `nil`, wenn der Name
    ///   keine JSON-Datei mit einer Kennung am Anfang ist.
    static func assignmentID(ofFile name: String) -> (id: UUID, isCopy: Bool)? {
        let file = name as NSString
        guard file.pathExtension.lowercased() == "json" else {
            return nil
        }
        let stem = file.deletingPathExtension
        guard stem.count >= 36, let id = UUID(uuidString: String(stem.prefix(36))) else {
            return nil
        }
        if stem.count == 36 {
            return (id, false)
        }
        let next = stem[stem.index(stem.startIndex, offsetBy: 36)]
        return ConflictNaming.separators.contains(next) ? (id, true) : nil
    }
}

public extension LibraryStore {
    /// Liest die Datei eines Auftrags.
    ///
    /// - Parameters:
    ///   - url: Datei.
    ///   - id: Kennung aus dem Dateinamen; sie gilt, auch wenn in der Datei eine andere steht.
    /// - Returns: Auftrag oder `nil`, wenn die Datei fehlt, beschädigt ist oder aus einer neueren Version stammt.
    func readAssignment(at url: URL, id: UUID) -> Assignment? {
        (try? files.read(url)).flatMap { Self.assignment(from: $0, name: url.lastPathComponent, id: id) }
    }

    /// Liest einen Auftrag aus dem Inhalt seiner Datei.
    ///
    /// - Parameters:
    ///   - data: Inhalt der Datei.
    ///   - name: Name der Datei, für die Fehlermeldung.
    ///   - id: Kennung aus dem Dateinamen; sie gilt, auch wenn in der Datei eine andere steht.
    /// - Returns: Auftrag oder `nil`, wenn die Datei beschädigt ist oder aus einer neueren Version stammt.
    internal static func assignment(from data: Data, name: String, id: UUID) -> Assignment? {
        guard let read = try? StorageCoding.decode(Assignment.self, from: data, name: name),
              read.formatVersion <= StorageFormat.current else {
            return nil
        }
        return read.id == id ? read : read.with(id: id)
    }

    /// Aufträge einer Seite.
    ///
    /// „Noch nicht geladen“ ist nicht „keine“ (SW-78): Lässt sich der Ordner nicht auffrischen oder ist die Datei eines
    /// Auftrags noch nicht geladen, endet der Aufruf mit `StorageError.notLoaded`. Eine beschädigte Datei bleibt außen vor.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: lesbare Aufträge, von oben nach unten; leer, wenn die Seite keine hat.
    /// - Throws: `StorageError.notLoaded`, wenn der Ordner oder ein Auftrag noch nicht geladen ist.
    func loadAssignments(noteID: UUID, pageID: UUID) throws -> [Assignment] {
        let directory = paths.assignments(noteID, pageID)
        let found = try files.entryNames(in: directory).compactMap { name -> Assignment? in
            guard let file = StoragePaths.assignmentID(ofFile: name), !file.isCopy,
                  let data = try loaded(directory.appendingPathComponent(name)) else {
                return nil
            }
            return Self.assignment(from: data, name: name, id: file.id)
        }
        return AssignmentLayout.ordered(found)
    }

    /// Schreibt einen Auftrag.
    ///
    /// - Parameters:
    ///   - assignment: Auftrag.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Throws: `StorageError.notFound`, wenn es die Seite nicht (mehr) gibt; sonst Fehler des Dateisystems.
    func saveAssignment(_ assignment: Assignment, noteID: UUID, pageID: UUID) throws {
        guard try files.isPresent(paths.pageItem(StoragePaths.pageFile, noteID, pageID)) else {
            throw StorageError.notFound(pageID.uuidString)
        }
        try files.write(try StorageCoding.encode(assignment), to: paths.assignmentFile(assignment.id, noteID, pageID))
    }

    /// Entfernt einen Auftrag samt seiner Konfliktkopien.
    ///
    /// - Parameters:
    ///   - id: Kennung des Auftrags.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Throws: Fehler des Dateisystems.
    func removeAssignment(_ id: UUID, noteID: UUID, pageID: UUID) throws {
        let directory = paths.assignments(noteID, pageID)
        for name in try files.entryNames(in: directory) where StoragePaths.assignmentID(ofFile: name)?.id == id {
            try files.remove(directory.appendingPathComponent(name))
        }
    }

    /// Alle Aufträge einer Notiz mit ihren Seiten und ob das schon alle sind.
    ///
    /// Solange ein Ordner nicht aufgefrischt oder ein Auftrag nicht geladen ist, heißt „keiner gefunden“ nicht „es gibt keinen“.
    ///
    /// - Parameter note: Notiz.
    /// - Returns: Einträge in Seitenreihenfolge, je Seite von oben nach unten – von den Seiten, deren Aufträge geladen
    ///   sind –, und `true`, wenn alles geladen ist.
    func assignmentListing(of note: NoteMetadata) -> (entries: [AssignmentEntry], isComplete: Bool) {
        var isComplete = true
        var entries: [AssignmentEntry] = []
        for (index, pageID) in note.pageIDs.enumerated() {
            guard let found = try? loadAssignments(noteID: note.id, pageID: pageID) else {
                // Der einzige Fehler dieses Aufrufs: noch nicht geladen. Die Seite kommt mit dem nächsten Versuch.
                isComplete = false
                continue
            }
            entries += found.map { AssignmentEntry(assignment: $0, pageID: pageID, pageNumber: index + 1) }
        }
        return (entries, isComplete)
    }

    /// Empfänger, die in den Delegationen dieser Ablage stehen.
    ///
    /// Verarbeitung: Durchsucht werden die Aufträge aller Notizen, auch der
    /// erledigten und der im Papierkorb. Gleiche Empfänger in anderer
    /// Groß-/Kleinschreibung zählen einmal, in der zuletzt geänderten
    /// Schreibweise.
    ///
    /// - Returns: Empfänger, alphabetisch.
    func knownRecipients() -> [String] {
        var latest: [String: (name: String, modified: Date)] = [:]
        let notes = (try? files.entryNames(in: paths.root.appendingPathComponent(StoragePaths.notesDirectory, isDirectory: true))) ?? []
        for noteName in notes {
            guard let noteID = UUID(uuidString: noteName) else {
                continue
            }
            let pages = (try? files.entryNames(in: paths.pages(noteID))) ?? []
            for pageName in pages {
                guard let pageID = UUID(uuidString: pageName) else {
                    continue
                }
                // Vorschläge für die Eingabe: Was noch nicht geladen ist, fehlt hier nur, bis es da ist.
                for assignment in (try? loadAssignments(noteID: noteID, pageID: pageID)) ?? [] where assignment.kind == .delegation {
                    let name = assignment.recipient.trimmingCharacters(in: .whitespacesAndNewlines)
                    let key = AssignmentList.recipientKey(name)
                    guard !key.isEmpty else {
                        continue
                    }
                    if let known = latest[key], known.modified >= assignment.modifiedAt {
                        continue
                    }
                    latest[key] = (name, assignment.modifiedAt)
                }
            }
        }
        return latest.sorted { $0.key < $1.key }.map(\.value.name)
    }

    /// Gibt den Aufträgen einer kopierten Seite neue Kennungen.
    ///
    /// Verarbeitung: Jeder lesbare Auftrag wird unter neuer Kennung
    /// geschrieben und die mitkopierte Datei entfernt; mitkopierte
    /// Konfliktkopien werden entfernt. Dateien, die sich nicht lesen
    /// lassen, bleiben unberührt.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der kopierten Seite.
    ///   - now: aktueller Zeitpunkt; gilt als letzte Änderung der Kopien.
    /// - Throws: Fehler des Dateisystems.
    func renewAssignmentIDs(noteID: UUID, pageID: UUID, now: Date) throws {
        let directory = paths.assignments(noteID, pageID)
        for name in try files.entryNames(in: directory) {
            guard let file = StoragePaths.assignmentID(ofFile: name) else {
                continue
            }
            let url = directory.appendingPathComponent(name)
            if file.isCopy {
                try files.remove(url)
            } else if let assignment = readAssignment(at: url, id: file.id) {
                try saveAssignment(assignment.with(id: UUID(), now: now), noteID: noteID, pageID: pageID)
                try files.remove(url)
            }
        }
    }
}

public extension ConflictMerge {
    /// Führt zwei Stände eines Auftrags zusammen: Der jünger geänderte gewinnt ganz.
    ///
    /// - Parameters:
    ///   - primary: Stand der eigentlichen Datei.
    ///   - other: Stand der Konfliktkopie.
    /// - Returns: der jüngere Stand; bei gleicher Änderungszeit der der eigentlichen Datei.
    static func assignment(_ primary: Assignment, _ other: Assignment) -> Assignment {
        other.modifiedAt > primary.modifiedAt ? other : primary
    }
}

extension ConflictResolver {
    /// Löst Konfliktkopien der Aufträge einer Seite auf.
    ///
    /// Verarbeitung: Je Auftrag gewinnt der jünger geänderte lesbare Stand
    /// und wird unter dem eigentlichen Namen geschrieben; die Kopien werden
    /// gelöscht. Eine Kopie ohne eigentliche Datei tritt an deren Stelle.
    /// Kopien, die sich nicht lesen lassen, bleiben liegen und zählen als
    /// ungelöst.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    ///   - report: Zähler, der fortgeschrieben wird.
    /// - Throws: Fehler des Dateisystems.
    func resolveAssignments(noteID: UUID, pageID: UUID, _ report: inout Report) throws {
        let directory = store.paths.assignments(noteID, pageID)
        var copies: [UUID: [String]] = [:]
        for name in try store.files.entryNames(in: directory) {
            if let file = StoragePaths.assignmentID(ofFile: name), file.isCopy {
                copies[file.id, default: []].append(name)
            }
        }
        for (id, names) in copies {
            let primaryURL = store.paths.assignmentFile(id, noteID, pageID)
            var winner = store.readAssignment(at: primaryURL, id: id)
            let hadPrimary = try store.files.isPresent(primaryURL)
            var changed = false
            for name in names.sorted() {
                let url = directory.appendingPathComponent(name)
                guard let other = store.readAssignment(at: url, id: id) else {
                    report.unresolved += 1
                    continue
                }
                if hadPrimary, winner == nil {
                    report.unresolved += 1
                    continue
                }
                let merged = winner.map { ConflictMerge.assignment($0, other) } ?? other
                changed = changed || merged != winner
                winner = merged
                try store.files.remove(url)
                report.resolved += 1
            }
            if changed, let winner {
                try store.files.write(try StorageCoding.encode(winner), to: primaryURL)
            }
        }
    }
}

public extension NoteSearch {
    /// Fundstellen an den Zeichen der Aufträge, deren Notiz, Empfänger oder Erledigungsvermerk ein Suchwort enthält.
    ///
    /// - Parameters:
    ///   - queryTerms: vereinheitlichte Suchwörter (siehe `terms`).
    ///   - assignments: Aufträge der Seite.
    ///   - placements: Lage ihrer Zeichen.
    /// - Returns: je passendem Auftrag eine Fundstelle am Zeichen, in der Reihenfolge der Lage.
    static func marks(for queryTerms: [String], in assignments: [Assignment], placements: [AssignmentPlacement]) -> [SearchMark] {
        guard !queryTerms.isEmpty else {
            return []
        }
        let matching = Set(assignments.filter { assignment in
            let text = normalize(assignment.searchText)
            return queryTerms.contains { text.contains($0) }
        }.map(\.id))
        return placements.filter { matching.contains($0.id) }.map { SearchMark(frame: $0.sign, origin: .assignment($0.id)) }
    }
}
