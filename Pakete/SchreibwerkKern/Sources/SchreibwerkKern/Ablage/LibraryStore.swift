//
//  LibraryStore.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.2: Ein geschriebenes Vorschaubild ist nie
//  älter als die Seite; v0.2.4: Flächen – Whiteboards – stehen neben den
//  Notizen in der Bibliothek, ihr Inhalt → BoardStore); 17.12.2026 (v0.3.2:
//  drei Zustände – „noch nicht geladen“ ist weder „fehlt“ noch „unlesbar“;
//  `prepare` frischt zuerst die Wurzel auf; v0.3.3: Vermerk gezeichneter Vorschaubilder)
//  Geändert: 19.12.2026 (v0.4.1: führt den Vermerk entfernter Striche des Geräts und verwirft ihn mit der Notiz, SW-47)
//  Geändert: 25.12.2026 (v0.6.1: Zugang zu zurückgehaltener Handschrift (`heldInk`), SW-74; Namen von Anhängen geprüft, SW-75)
//
//  Zweck: Liest und schreibt die Ablage – Ordner der Bibliothek, Notizen,
//  Seiten, Handschrift, erkannten Text, Vorschaubilder und Anhänge.
//  Enthält auch die zusammengesetzten Aktionen (Notiz anlegen, duplizieren,
//  Seite hinzufügen, entfernen, verschieben), damit deren Regeln an einer
//  Stelle liegen und ohne Oberfläche prüfbar sind.
//
//  Alle Funktionen arbeiten synchron und halten keinen Zustand; die App
//  ruft sie abseits des Hauptthreads auf. Zeitpunkte werden hereingereicht
//  (`now`), damit das Verhalten in Tests festliegt.
//
//  Abgrenzung: Aufbau der Pfade → StoragePaths; Dateizugriffe → FileAccess;
//  Konfliktkopien → ConflictResolver.
//
//  Abhängigkeiten: Foundation, StoragePaths, FileAccess, Modell.
//

import Foundation

/// Inhalt der Bibliothek, wie er aus der Ablage gelesen wurde.
public struct LibraryContents: Equatable, Sendable {
    /// Lesbare Notizen.
    public var notes: [NoteMetadata]
    /// Lesbare Ordner.
    public var folders: [LibraryFolder]
    /// Namen der Einträge, die sich nicht lesen ließen.
    public var unreadable: [String]
    /// Notizen und Flächen, deren Beschreibung noch nicht geladen ist.
    public var pending: [PendingEntry]

    /// Legt einen Bibliotheksinhalt an.
    ///
    /// - Parameters:
    ///   - notes: Notizen.
    ///   - folders: Ordner.
    ///   - unreadable: Namen nicht lesbarer Einträge.
    ///   - pending: Einträge, deren Beschreibung noch nicht geladen ist.
    public init(
        notes: [NoteMetadata] = [], folders: [LibraryFolder] = [], unreadable: [String] = [], pending: [PendingEntry] = []
    ) {
        self.notes = notes
        self.folders = folders
        self.unreadable = unreadable
        self.pending = pending
    }
}

/// Eine Notiz oder Fläche, deren Ordner in der Ablage liegt, deren Beschreibung aber noch nicht geladen ist.
public struct PendingEntry: Equatable, Hashable, Identifiable, Sendable {
    /// Kennung der Notiz oder Fläche.
    public let id: UUID
    /// `true` für eine Fläche (Whiteboard, Mindmap).
    public let isBoard: Bool

    /// Legt den Eintrag an.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - isBoard: `true` für eine Fläche.
    public init(id: UUID, isBoard: Bool) {
        self.id = id
        self.isBoard = isBoard
    }
}

/// Zugriff auf eine Ablage.
public struct LibraryStore: Sendable {
    /// Pfade der Ablage.
    public let paths: StoragePaths
    /// Dateizugriffe.
    public let files: FileAccess
    /// Vermerk des Geräts, aus welchem Stand jedes Vorschaubild gezeichnet wurde; ohne ihn werden Zeiten verglichen.
    public let previewLedger: PreviewLedger?
    /// Vermerk des Geräts, welche Striche der Nutzer hier entfernt hat; ohne ihn gilt beim Zusammenführen nichts als entfernt.
    public let removalLedger: RemovalLedger?
    /// Eigene Handschrift, die das Gerät zurückhält, solange die Einheit in der Ablage nicht lesbar ist (SW-74); ohne ihn bleibt sie nur im Speicher.
    public let heldInk: HeldInk?

    /// Legt den Zugriff auf eine Ablage an.
    ///
    /// - Parameters:
    ///   - root: Wurzelordner der Ablage.
    ///   - files: Dateizugriffe.
    ///   - previewLedger: Vermerk des Geräts über gezeichnete Vorschaubilder oder `nil`.
    ///   - removalLedger: Vermerk des Geräts über hier entfernte Striche oder `nil`.
    ///   - heldInk: auf dem Gerät zurückgehaltene Handschrift oder `nil`.
    public init(
        root: URL, files: FileAccess = FileAccess(), previewLedger: PreviewLedger? = nil, removalLedger: RemovalLedger? = nil,
        heldInk: HeldInk? = nil
    ) {
        self.paths = StoragePaths(root: root)
        self.files = files.rooted(at: root)
        self.previewLedger = previewLedger
        self.removalLedger = removalLedger
        self.heldInk = heldInk
    }

    // MARK: - Ablage

    /// Bereitet die Ablage vor: legt fehlende Ordner und die Kennzeichnung an.
    ///
    /// Verarbeitung: Zuerst wird die Wurzel aufgefrischt. Angelegt wird
    /// nur, was danach sicher fehlt; lässt sich die Wurzel nicht
    /// auffrischen, wird nichts angelegt.
    ///
    /// - Parameter now: aktueller Zeitpunkt für eine neue Kennzeichnung.
    /// - Returns: vorhandene oder neu angelegte Kennzeichnung.
    /// - Throws: `StorageError.newerFormat`, wenn die Ablage aus einer neueren
    ///   Version stammt; `StorageError.unreadable` bei beschädigter Kennzeichnung;
    ///   `StorageError.notLoaded`, wenn die Wurzel noch nicht geladen ist;
    ///   sonst Fehler des Dateisystems.
    @discardableResult
    public func prepare(now: Date) throws -> StorageMarker {
        let present = Set((try files.listing(of: paths.root, maxAge: 0) ?? []).map(\.name))
        for directory in [paths.notes, paths.folders, paths.boards, paths.directory(.documents)] where !present.contains(directory.lastPathComponent) {
            try files.createDirectory(directory)
        }
        if present.contains(StoragePaths.markerName) {
            let marker = try StorageCoding.decode(StorageMarker.self, from: try files.read(paths.marker), name: StoragePaths.markerName)
            try StorageCoding.checkVersion(marker.formatVersion)
            return marker
        }
        let marker = StorageMarker(createdAt: now)
        try files.write(try StorageCoding.encode(marker), to: paths.marker)
        return marker
    }

    /// Liest alle Ordner und Notizbeschreibungen.
    ///
    /// Verarbeitung: Einträge, die sich nicht lesen lassen (beschädigt,
    /// neueres Format), brechen das Laden nicht ab, sondern werden mit
    /// Namen gemeldet. Einträge, deren Beschreibung noch nicht geladen ist
    /// oder in einem schon vorhandenen Ordner noch fehlt, stehen unter
    /// `pending` – es gibt sie, sie sind nur noch nicht angekommen.
    ///
    /// - Returns: Notizen, Ordner, nicht lesbare und noch nicht geladene Einträge.
    /// - Throws: `StorageError.notLoaded`, wenn sich ein Ordner der Bibliothek nicht auffrischen lässt;
    ///   sonst Fehler des Dateisystems beim Auflisten.
    public func loadLibrary() throws -> LibraryContents {
        var contents = LibraryContents()
        for name in try files.entryNames(in: paths.folders) {
            guard name.hasSuffix(".json"), let id = UUID(uuidString: String(name.dropLast(5))) else {
                continue
            }
            do {
                contents.folders.append(try loadFolder(id))
            } catch {
                contents.unreadable.append(name)
            }
        }
        for place in DocumentPlace.allCases {
            for name in try files.entryNames(in: paths.directory(place)) {
                guard let id = UUID(uuidString: name) else {
                    continue
                }
                do {
                    let note = try loadNote(id)
                    // Eine Art darf nur in ihrem Ordner vorkommen.
                    if note.kind.place == place {
                        contents.notes.append(note)
                    } else {
                        contents.unreadable.append(name)
                    }
                } catch StorageError.notLoaded, StorageError.notFound {
                    contents.pending.append(PendingEntry(id: id, isBoard: place == .boards))
                } catch {
                    contents.unreadable.append(name)
                }
            }
        }
        return contents
    }

    /// Stände der Beschreibungen aller Ordner, Notizen und Flächen, an denen die App erkennt, ob sich in der Bibliothek
    /// etwas geändert hat.
    ///
    /// Verarbeitung: Die Ordner der Bibliothek werden bei jedem Aufruf aufgefrischt, die der einzelnen Dokumente in
    /// Gruppen (`RefreshSettings.rotation`), damit andere Zugriffe dazwischen an die Reihe kommen. Der Aufrufer
    /// wiederholt, bis alle an der Reihe waren; als aufgefrischt gilt, was höchstens `restAge` Sekunden zurückliegt.
    ///
    /// - Parameter restAge: Höchstalter der Ordner der einzelnen Dokumente in Sekunden; `nil` = laut Einstellungen.
    /// - Returns: Stand je Beschreibung, benannt mit dem Pfad relativ zur Ablage (ein Eintrag ohne Beschreibung steht
    ///   mit leerem Stand darin), und ob alle Ordner aufgefrischt sind.
    /// - Throws: `StorageError.notLoaded`, wenn sich ein Ordner der Bibliothek nicht auffrischen lässt.
    public func librarySweep(restAge: TimeInterval? = nil) throws -> (stamps: [String: FileStamp], isComplete: Bool) {
        var result: [String: FileStamp] = [:]
        for (name, stamp) in try files.stamps(under: paths.folders) {
            result[StoragePaths.foldersDirectory + "/" + name] = stamp
        }
        var left = files.settings.rotation
        for place in DocumentPlace.allCases {
            let directory = paths.directory(place), prefix = place.directoryName, file = place.fileName
            for name in try files.entryNames(in: directory) where UUID(uuidString: name) != nil {
                // Fehlt die Beschreibung am Gerät, wird ihr Ordner sofort aufgefrischt.
                files.rotate(directory.appendingPathComponent(name, isDirectory: true), left: &left, restAge: restAge)
                let stamp = try files.freshStamp(directory.appendingPathComponent(name).appendingPathComponent(file))
                result[prefix + "/" + name] = stamp ?? FileStamp(modified: .distantPast, size: 0)
            }
        }
        return (result, left > 0)
    }

    /// `true`, wenn der Ordner bereits eine Schreibwerk-Ablage enthält (soweit das Gerät ihn kennt).
    public var isInitialized: Bool {
        (try? files.isPresent(paths.marker)) ?? files.exists(paths.marker)
    }

    /// Kopiert Ordner und Notizen in eine andere Ablage.
    ///
    /// Verarbeitung: Die Zielablage wird vorbereitet; Einträge, die dort
    /// schon vorhanden sind, bleiben unberührt. Die Quelle bleibt erhalten.
    /// Kopiert wird nur, was vollständig geladen ist: Ist ein Eintrag der
    /// Quelle oder ein Ordner des Ziels noch nicht geladen, bricht das
    /// Kopieren ab, statt Unvollständiges zu übernehmen.
    ///
    /// - Parameters:
    ///   - destination: Zielablage.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Anzahl kopierter Einträge (Ordner und Notizen).
    /// - Throws: `StorageError`, wenn die Zielablage aus einer neueren Version stammt oder etwas
    ///   noch nicht geladen ist; sonst Fehler des Dateisystems.
    @discardableResult
    public func copyLibrary(to destination: LibraryStore, now: Date) throws -> Int {
        try destination.prepare(now: now)
        var copied = 0
        let pairs = [
            (paths.folders, destination.paths.folders), (paths.notes, destination.paths.notes),
            (paths.boards, destination.paths.boards), (paths.directory(.documents), destination.paths.directory(.documents)),
        ]
        for (sourceDirectory, targetDirectory) in pairs {
            for name in try files.entryNames(in: sourceDirectory) {
                let target = targetDirectory.appendingPathComponent(name)
                guard try !destination.files.isPresent(target) else {
                    continue
                }
                let source = sourceDirectory.appendingPathComponent(name)
                if try files.entry(source)?.isDirectory == true {
                    try files.ensureLoaded(source)
                }
                // Die Zielablage nimmt den Eintrag von außen auf; jede der beiden Ablagen prüft ihre eigene Grenze.
                // Ganz oder gar nicht: Bricht das Kopieren ab, steht im Ziel kein halber Eintrag, den ein erneuter
                // Versuch für vollständig hielte (SW-76).
                try files.ensureInside(source)
                try destination.files.importFile(from: source, to: target, whole: true)
                copied += 1
            }
        }
        return copied
    }

    // MARK: - Ordner

    /// Liest einen Ordner der Bibliothek.
    ///
    /// - Parameter id: Kennung des Ordners.
    /// - Returns: Beschreibung des Ordners.
    /// - Throws: `StorageError`, wenn die Datei fehlt, beschädigt oder zu neu ist.
    public func loadFolder(_ id: UUID) throws -> LibraryFolder {
        let url = paths.folderFile(id)
        let folder = try StorageCoding.decode(LibraryFolder.self, from: try files.read(url), name: url.lastPathComponent)
        try StorageCoding.checkVersion(folder.formatVersion)
        return folder
    }

    /// Schreibt einen Ordner der Bibliothek.
    ///
    /// - Parameter folder: Beschreibung des Ordners.
    /// - Throws: Fehler des Dateisystems.
    public func saveFolder(_ folder: LibraryFolder) throws {
        try files.write(try StorageCoding.encode(folder), to: paths.folderFile(folder.id))
    }

    /// Löscht einen Ordner der Bibliothek. Seine Notizen bleiben erhalten
    /// und stehen danach ohne Ordner in der Bibliothek.
    ///
    /// - Parameters:
    ///   - id: Kennung des Ordners.
    ///   - now: aktueller Zeitpunkt.
    /// - Throws: Fehler des Dateisystems.
    public func deleteFolder(_ id: UUID, now: Date) throws {
        for note in try loadLibrary().notes where note.folderID == id {
            try updateNote(note.id, now: now) { $0.folderID = nil }
        }
        try files.remove(paths.folderFile(id))
    }

    // MARK: - Notizen

    /// Liest die Beschreibung einer Notiz.
    ///
    /// - Parameter id: Kennung der Notiz.
    /// - Returns: Beschreibung der Notiz.
    /// - Throws: `StorageError`, wenn die Datei fehlt, beschädigt oder zu neu ist.
    public func loadNote(_ id: UUID) throws -> NoteMetadata {
        let place = place(of: id)
        let note = try StorageCoding.decode(NoteMetadata.self, from: try files.read(paths.descriptionFile(id, in: place)), name: place.fileName)
        try StorageCoding.checkVersion(note.formatVersion)
        return note
    }

    /// `true`, wenn die Kennung zu einer Fläche gehört (ihr Ordner liegt unter `Flaechen/`).
    ///
    /// - Parameter id: Kennung einer Notiz oder Fläche.
    /// - Returns: `true` für eine Fläche.
    public func isBoard(_ id: UUID) -> Bool {
        place(of: id) == .boards
    }

    /// Gruppe, zu der ein Dokument gehört: der Ordner der Ablage, in dem es liegt.
    ///
    /// - Parameter id: Kennung des Dokuments.
    /// - Returns: Gruppe; `notes`, wenn es weder unter `Flaechen/` noch unter `Dokumente/` liegt.
    public func place(of id: UUID) -> DocumentPlace {
        for place in [DocumentPlace.boards, .documents] {
            let folder = paths.folder(id, in: place)
            if (try? files.isPresent(folder)) ?? files.exists(folder) {
                return place
            }
        }
        return .notes
    }

    /// Ordner eines Dokuments.
    ///
    /// - Parameter id: Kennung des Dokuments.
    /// - Returns: Pfad des Ordners.
    func documentFolder(_ id: UUID) -> URL {
        paths.folder(id, in: place(of: id))
    }

    /// Schreibt die Beschreibung einer Notiz.
    ///
    /// - Parameter note: Beschreibung der Notiz.
    /// - Throws: Fehler des Dateisystems.
    public func saveNote(_ note: NoteMetadata) throws {
        try files.write(try StorageCoding.encode(note), to: paths.descriptionFile(note.id, in: note.kind.place))
    }

    /// Ändert die Beschreibung einer Notiz und setzt ihren Änderungszeitpunkt.
    ///
    /// - Parameters:
    ///   - id: Kennung der Notiz.
    ///   - now: aktueller Zeitpunkt.
    ///   - change: Änderung an der Beschreibung.
    /// - Returns: geänderte Beschreibung.
    /// - Throws: `StorageError` beim Lesen; Fehler des Dateisystems beim Schreiben.
    @discardableResult
    public func updateNote(_ id: UUID, now: Date, _ change: (inout NoteMetadata) -> Void) throws -> NoteMetadata {
        var note = try loadNote(id)
        change(&note)
        note.modifiedAt = now
        try saveNote(note)
        return note
    }

    /// Legt eine Notiz mit einer ersten Seite an.
    ///
    /// - Parameters:
    ///   - kind: Notizbuch oder lose Notiz.
    ///   - title: Titel.
    ///   - coverColorHex: Einbandfarbe als Hex-Text.
    ///   - paper: Papier der ersten und aller neuen Seiten.
    ///   - folderID: Ordner oder `nil`.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Beschreibung der neuen Notiz.
    /// - Throws: Fehler des Dateisystems.
    public func createNote(
        kind: NoteKind,
        title: String,
        coverColorHex: String,
        paper: PaperSettings = .standard,
        folderID: UUID? = nil,
        now: Date
    ) throws -> NoteMetadata {
        let page = PageMetadata(paper: paper, createdAt: now, modifiedAt: now)
        let note = NoteMetadata(
            kind: kind, title: title, coverColorHex: coverColorHex, folderID: folderID,
            createdAt: now, modifiedAt: now, pageIDs: [page.id], defaultPaper: paper
        )
        try savePage(page, noteID: note.id)
        try saveNote(note)
        return note
    }

    /// Dupliziert eine Notiz samt Seiten und Anhängen.
    ///
    /// - Parameters:
    ///   - id: Kennung der Vorlage.
    ///   - title: Titel der Kopie.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Beschreibung der Kopie (nie im Papierkorb).
    /// - Throws: `StorageError`, wenn die Vorlage fehlt; Fehler des Dateisystems.
    public func duplicateNote(_ id: UUID, title: String, now: Date) throws -> NoteMetadata {
        let source = try loadNote(id)
        let copy = NoteMetadata(
            kind: source.kind, title: title, coverColorHex: source.coverColorHex, folderID: source.folderID,
            createdAt: now, modifiedAt: now, pageIDs: source.pageIDs, defaultPaper: source.defaultPaper,
            occupied: source.occupied
        )
        try files.ensureLoaded(documentFolder(id))
        try files.copy(from: documentFolder(id), to: paths.folder(copy.id, in: source.kind.place))
        try saveNote(copy)
        return copy
    }

    /// Legt eine Notiz in den Papierkorb oder holt sie zurück.
    ///
    /// - Parameters:
    ///   - id: Kennung der Notiz.
    ///   - trashed: `true` = in den Papierkorb, `false` = wiederherstellen.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: geänderte Beschreibung.
    /// - Throws: `StorageError` beim Lesen; Fehler des Dateisystems beim Schreiben.
    @discardableResult
    public func setTrashed(_ id: UUID, trashed: Bool, now: Date) throws -> NoteMetadata {
        try updateNote(id, now: now) { $0.trashedAt = trashed ? now : nil }
    }

    /// Löscht eine Notiz endgültig samt Seiten und Anhängen.
    ///
    /// - Parameter id: Kennung der Notiz.
    /// - Throws: Fehler des Dateisystems.
    public func deleteNote(_ id: UUID) throws {
        for place in DocumentPlace.allCases {
            try files.remove(paths.folder(id, in: place))
        }
        removalLedger?.forget(document: id)
        heldInk?.forget(document: id)
    }

    // MARK: - Seiten

    /// Liest die Beschreibung einer Seite.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Beschreibung der Seite.
    /// - Throws: `StorageError`, wenn die Datei fehlt, beschädigt oder zu neu ist.
    public func loadPage(noteID: UUID, pageID: UUID) throws -> PageMetadata {
        let url = paths.pageItem(StoragePaths.pageFile, noteID, pageID)
        let page = try StorageCoding.decode(PageMetadata.self, from: try files.read(url), name: StoragePaths.pageFile)
        try StorageCoding.checkVersion(page.formatVersion)
        // Formen liegen in eigenen Dateien; im Speicher gehören sie zu den Elementen, unter Textfeldern und Bildern.
        var complete = page
        complete.elements = try loadShapes(in: paths.page(noteID, pageID)).map(\.element) + page.elements
        return complete
    }

    /// Schreibt die Beschreibung einer Seite; ihre Formen kommen in eigene Dateien.
    ///
    /// Geschrieben werden nur Formen, die sich geändert haben. Formen, die in der Ablage liegen, hier aber fehlen,
    /// bleiben stehen – was der Nutzer gelöscht hat, entfernt `savePage(_:replacing:noteID:)`.
    ///
    /// - Parameters:
    ///   - page: Beschreibung der Seite.
    ///   - noteID: Kennung der Notiz.
    /// - Throws: Fehler des Dateisystems.
    public func savePage(_ page: PageMetadata, noteID: UUID) throws {
        var plain = page
        plain.elements = page.elements.filter { $0.kind != .shape }
        let folder = paths.page(noteID, page.id)
        for shape in page.elements where shape.kind == .shape {
            try saveShape(shape, modifiedAt: page.modifiedAt, in: folder)
        }
        try files.write(try StorageCoding.encode(plain), to: paths.pageItem(StoragePaths.pageFile, noteID, page.id))
    }

    /// Frischt den Ordner einer Seite auf, bevor sie gezeigt oder gezeichnet wird.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Throws: `StorageError.notLoaded`, wenn sich der Ordner nicht auffrischen lässt.
    public func refreshPage(noteID: UUID, pageID: UUID) throws {
        try files.refresh(paths.page(noteID, pageID))
    }

    /// Seiten einer Notiz, deren Beschreibung in der Ablage vorhanden ist.
    ///
    /// Seiten, deren Ordner (noch) fehlt – etwa weil der Abgleich nicht
    /// abgeschlossen ist –, werden übergangen, aber nicht aus der Notiz entfernt.
    ///
    /// - Parameter note: Beschreibung der Notiz.
    /// - Returns: Kennungen der vorhandenen Seiten in ihrer Reihenfolge.
    /// - Throws: `StorageError.notLoaded`, wenn sich ein Ordner der Notiz nicht auffrischen lässt.
    public func existingPageIDs(of note: NoteMetadata) throws -> [UUID] {
        let listed = Set(try files.entryNames(in: paths.pages(note.id)))
        return try note.pageIDs.filter {
            try listed.contains($0.uuidString) && files.isPresent(paths.pageItem(StoragePaths.pageFile, note.id, $0))
        }
    }

    /// Seiten einer Notiz für das Öffnen: wie `existingPageIDs`, aber eine Notiz, die Seiten nennt,
    /// von denen keine da ist, gilt als noch nicht geladen.
    ///
    /// So wird einer Notiz, deren Seiten nur noch nicht angekommen sind, keine neue leere Seite angehängt.
    ///
    /// - Parameter note: Beschreibung der Notiz.
    /// - Returns: Kennungen der vorhandenen Seiten in ihrer Reihenfolge; leer nur, wenn die Notiz keine Seite nennt.
    /// - Throws: `StorageError.notLoaded`, wenn die Seiten noch nicht geladen sind.
    public func loadedPageIDs(of note: NoteMetadata) throws -> [UUID] {
        let existing = try existingPageIDs(of: note)
        guard !existing.isEmpty || note.pageIDs.isEmpty else {
            throw StorageError.notLoaded(StoragePaths.pagesDirectory)
        }
        return existing
    }

    /// Fügt einer Notiz eine Seite hinzu.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - index: Position der neuen Seite; `nil` oder außerhalb = ans Ende.
    ///   - paper: Papier; `nil` = Papier der Notiz.
    ///   - size: Größe; `nil` = Größe des Papierformats.
    ///   - background: PDF-Hintergrund oder `nil`.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: geänderte Notiz und neue Seite.
    /// - Throws: `StorageError` beim Lesen; Fehler des Dateisystems beim Schreiben.
    public func addPage(
        to noteID: UUID,
        at index: Int? = nil,
        paper: PaperSettings? = nil,
        size: PageSize? = nil,
        background: PageBackground? = nil,
        now: Date
    ) throws -> (note: NoteMetadata, page: PageMetadata) {
        var note = try loadNote(noteID)
        let page = PageMetadata(
            paper: paper ?? note.defaultPaper, size: size, background: background,
            createdAt: now, modifiedAt: now
        )
        try savePage(page, noteID: noteID)
        if let index, index >= 0, index < note.pageIDs.count {
            note.pageIDs.insert(page.id, at: index)
        } else {
            note.pageIDs.append(page.id)
        }
        note.modifiedAt = now
        try saveNote(note)
        return (note, page)
    }

    /// Entfernt eine Seite. Eine Notiz behält immer mindestens eine Seite:
    /// Wird die letzte entfernt, entsteht eine neue leere Seite.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: geänderte Notiz.
    /// - Throws: `StorageError.notFound`, wenn die Seite nicht zur Notiz gehört;
    ///   sonst Fehler beim Lesen oder Schreiben.
    @discardableResult
    public func removePage(noteID: UUID, pageID: UUID, now: Date) throws -> NoteMetadata {
        var note = try loadNote(noteID)
        guard note.pageIDs.contains(pageID) else {
            throw StorageError.notFound(pageID.uuidString)
        }
        note.pageIDs.removeAll { $0 == pageID }
        if try existingPageIDs(of: note).isEmpty {
            let page = PageMetadata(paper: note.defaultPaper, createdAt: now, modifiedAt: now)
            try savePage(page, noteID: noteID)
            note.pageIDs.append(page.id)
        }
        note.modifiedAt = now
        try saveNote(note)
        try files.remove(paths.page(noteID, pageID))
        try removeUnusedAttachments(noteID: noteID)
        return note
    }

    /// Verschiebt eine Seite innerhalb der Notiz.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    ///   - index: neue Position (0 = erste Seite).
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: geänderte Notiz.
    /// - Throws: `StorageError.notFound`, wenn die Seite fehlt;
    ///   `StorageError.invalid`, wenn die Position außerhalb liegt.
    @discardableResult
    public func movePage(noteID: UUID, pageID: UUID, to index: Int, now: Date) throws -> NoteMetadata {
        var note = try loadNote(noteID)
        guard let current = note.pageIDs.firstIndex(of: pageID) else {
            throw StorageError.notFound(pageID.uuidString)
        }
        guard index >= 0, index < note.pageIDs.count else {
            throw StorageError.invalid("index")
        }
        note.pageIDs.remove(at: current)
        note.pageIDs.insert(pageID, at: index)
        note.modifiedAt = now
        try saveNote(note)
        return note
    }

    /// Dupliziert eine Seite samt Handschrift und Aufträgen; die Kopie folgt direkt auf die Vorlage.
    ///
    /// Die Aufträge der Kopie bekommen neue Kennungen.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Vorlage.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: geänderte Notiz und kopierte Seite.
    /// - Throws: `StorageError.notFound`, wenn die Seite fehlt; sonst Fehler beim Lesen oder Schreiben.
    public func duplicatePage(noteID: UUID, pageID: UUID, now: Date) throws -> (note: NoteMetadata, page: PageMetadata) {
        var note = try loadNote(noteID)
        guard let current = note.pageIDs.firstIndex(of: pageID) else {
            throw StorageError.notFound(pageID.uuidString)
        }
        let source = try loadPage(noteID: noteID, pageID: pageID)
        // Die Formen kommen mit dem Ordner; sie bekommen eigene Kennungen wie die Aufträge.
        let copy = PageMetadata(
            paper: source.paper, size: source.size, background: source.background,
            elements: source.elements.filter { $0.kind != .shape }, createdAt: now, modifiedAt: now
        )
        try files.ensureLoaded(paths.page(noteID, pageID))
        try files.copy(from: paths.page(noteID, pageID), to: paths.page(noteID, copy.id))
        try savePage(copy, noteID: noteID)
        try renewShapeIDs(in: paths.page(noteID, copy.id))
        try renewSlipIDs(noteID: noteID, pageID: copy.id)
        try renewAssignmentIDs(noteID: noteID, pageID: copy.id, now: now)
        note.pageIDs.insert(copy.id, at: current + 1)
        note.modifiedAt = now
        try saveNote(note)
        return (note, try loadPage(noteID: noteID, pageID: copy.id))
    }

    /// Nimmt Seitenordner, die in der Ablage liegen, aber in der Notiz
    /// fehlen, ans Ende der Notiz auf – so geht keine Seite verloren, die
    /// ein anderes Gerät angelegt hat.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - now: aktueller Zeitpunkt.
    /// - Returns: Notiz, ggf. mit ergänzten Seiten.
    /// - Throws: `StorageError` beim Lesen; Fehler des Dateisystems.
    @discardableResult
    public func reconcilePages(noteID: UUID, now: Date) throws -> NoteMetadata {
        var note = try loadNote(noteID)
        let known = Set(note.pageIDs)
        let orphans = try files.entryNames(in: paths.pages(noteID))
            .compactMap { UUID(uuidString: $0) }
            .filter { try !known.contains($0) && files.isPresent(paths.pageItem(StoragePaths.pageFile, noteID, $0)) }
        guard !orphans.isEmpty else {
            return note
        }
        note.pageIDs.append(contentsOf: orphans)
        note.modifiedAt = now
        try saveNote(note)
        return note
    }

    // MARK: - Inhalte einer Seite

    /// Liest die Handschrift einer Seite.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Zeichnungsdaten oder `nil`, wenn die Seite keine Handschrift hat.
    /// - Throws: Fehler des Dateisystems.
    public func loadDrawing(noteID: UUID, pageID: UUID) throws -> Data? {
        try files.readIfPresent(paths.pageItem(StoragePaths.drawingFile, noteID, pageID))
    }

    /// Schreibt die Handschrift einer Seite.
    ///
    /// - Parameters:
    ///   - data: Zeichnungsdaten.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Throws: Fehler des Dateisystems.
    public func saveDrawing(_ data: Data, noteID: UUID, pageID: UUID) throws {
        try files.write(data, to: paths.pageItem(StoragePaths.drawingFile, noteID, pageID))
    }

    /// Liest den erkannten Text einer Seite.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Text oder `nil`, wenn noch keiner erkannt wurde.
    /// - Throws: Fehler des Dateisystems.
    public func loadRecognizedText(noteID: UUID, pageID: UUID) throws -> String? {
        try files.readIfPresent(paths.pageItem(StoragePaths.textFile, noteID, pageID))
            .map { String(decoding: $0, as: UTF8.self) }
    }

    /// Schreibt den erkannten Text einer Seite.
    ///
    /// - Parameters:
    ///   - text: erkannter Text.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Throws: Fehler des Dateisystems.
    public func saveRecognizedText(_ text: String, noteID: UUID, pageID: UUID) throws {
        try files.write(Data(text.utf8), to: paths.pageItem(StoragePaths.textFile, noteID, pageID))
    }

    /// Löscht den erkannten Text einer Seite und die Lage seiner Wörter, damit neu erkannt wird.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Throws: Fehler des Dateisystems.
    public func removeRecognizedText(noteID: UUID, pageID: UUID) throws {
        try files.remove(paths.pageItem(StoragePaths.textFile, noteID, pageID))
        try files.remove(paths.pageItem(StoragePaths.layoutFile, noteID, pageID))
        try files.remove(paths.pageItem(StoragePaths.readingsFile, noteID, pageID))
    }

    /// Liest das Vorschaubild einer Seite.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: JPEG-Daten oder `nil`, wenn noch keine Vorschau vorliegt.
    /// - Throws: Fehler des Dateisystems.
    public func loadPreview(noteID: UUID, pageID: UUID) throws -> Data? {
        try files.readIfPresent(paths.pageItem(StoragePaths.previewFile, noteID, pageID))
    }

    /// Schreibt das Vorschaubild einer Seite.
    ///
    /// Das Vorschaubild ist danach nie älter als die Seite: Liegt deren
    /// Änderungszeitpunkt in der Zukunft (vorgehende Uhr eines anderen
    /// Geräts), bekommt das Vorschaubild denselben Zeitpunkt – sonst gälte
    /// es sofort wieder als veraltet (siehe `PreviewState`).
    /// Das Gerät vermerkt außerdem, aus welchem Stand es gezeichnet hat.
    /// Verglichen wird mit dem Stand, den das Gerät sieht: Das Speichern
    /// frischt die Ablage nicht eigens auf (seit 0.7, SW-83).
    ///
    /// - Parameters:
    ///   - data: JPEG-Daten.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    ///   - sources: Stand der Seite, aus dem gezeichnet wurde (vor dem Laden gelesen); `nil` = der Stand nach dem Schreiben.
    /// - Throws: Fehler des Dateisystems.
    public func savePreview(_ data: Data, noteID: UUID, pageID: UUID, sources: [String: FileStamp]? = nil) throws {
        let url = paths.pageItem(StoragePaths.previewFile, noteID, pageID)
        try files.write(data, to: url)
        let stamps = files.localStamps(under: paths.page(noteID, pageID))
        if let newest = PreviewState.newestSource(stamps), let written = stamps[StoragePaths.previewFile], written.modified < newest {
            // Eine Tausendstelsekunde Abstand: Das Dateisystem darf den Zeitpunkt beim Setzen runden.
            try files.setModificationDate(newest.addingTimeInterval(0.001), of: url)
        }
        previewLedger?.record(sources ?? PreviewState.sources(stamps), noteID: noteID, pageID: pageID)
    }

    // MARK: - Anhänge

    /// Legt einen Anhang aus Daten an.
    ///
    /// - Parameters:
    ///   - data: Inhalt des Anhangs.
    ///   - fileExtension: Dateiendung ohne Punkt, z. B. „jpg“ oder „pdf“.
    ///   - noteID: Kennung der Notiz.
    /// - Returns: Dateiname des Anhangs im Anhangsordner – neu erzeugt; die Endung wird nur übernommen, wenn sie schlicht ist.
    /// - Throws: Fehler des Dateisystems.
    public func addAttachment(_ data: Data, fileExtension: String, noteID: UUID) throws -> String {
        let name = AttachmentName.generated(fileExtension: fileExtension)
        try files.write(data, to: paths.attachment(name, noteID))
        return name.value
    }

    /// Übernimmt eine Datei als Anhang.
    ///
    /// - Parameters:
    ///   - source: Datei, die kopiert wird.
    ///   - noteID: Kennung der Notiz.
    /// - Returns: Dateiname des Anhangs im Anhangsordner.
    /// - Throws: `StorageError.notFound`, wenn die Quelle fehlt; Fehler des Dateisystems.
    public func importAttachment(from source: URL, noteID: UUID) throws -> String {
        let name = AttachmentName.generated(fileExtension: source.pathExtension.isEmpty ? "dat" : source.pathExtension)
        try files.importFile(from: source, to: paths.attachment(name, noteID))
        return name.value
    }

    /// Liest einen Anhang.
    ///
    /// - Parameters:
    ///   - name: Dateiname im Anhangsordner, wie er gespeichert ist.
    ///   - noteID: Kennung der Notiz.
    /// - Returns: Inhalt des Anhangs.
    /// - Throws: `StorageError.invalid`, wenn der Name kein einfacher Dateiname ist – das Element erscheint dann wie
    ///   ein fehlendes Bild (SW-75); `StorageError.notFound`, wenn der Anhang fehlt; Fehler des Dateisystems.
    public func loadAttachment(_ name: String, noteID: UUID) throws -> Data {
        try files.read(paths.attachment(AttachmentName(checking: name), noteID))
    }

    /// Löscht Anhänge, auf die keine Seite der Notiz mehr verweist.
    ///
    /// Sicherheit: Lässt sich auch nur eine Seite der Notiz nicht lesen,
    /// wird nichts gelöscht – ihre Verweise sind dann unbekannt.
    ///
    /// - Parameter noteID: Kennung der Notiz.
    /// - Returns: Namen der gelöschten Anhänge.
    /// - Throws: `StorageError` beim Lesen der Notiz; Fehler des Dateisystems.
    @discardableResult
    public func removeUnusedAttachments(noteID: UUID) throws -> [String] {
        let note = try loadNote(noteID)
        var referenced = Set<String>()
        for pageID in note.pageIDs {
            guard let page = try? loadPage(noteID: noteID, pageID: pageID) else {
                return []
            }
            referenced.formUnion(page.referencedAttachments)
        }
        // Namen aus dem Ordner selbst sind einfache Dateinamen; was es dennoch nicht ist, bleibt liegen.
        let unused = try files.entryNames(in: paths.attachments(noteID)).filter { !referenced.contains($0) }.compactMap(AttachmentName.init)
        for name in unused {
            try files.remove(paths.attachment(name, noteID))
        }
        return unused.map(\.value)
    }
}
