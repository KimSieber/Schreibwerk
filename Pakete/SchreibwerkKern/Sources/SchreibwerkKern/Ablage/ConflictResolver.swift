//
//  ConflictResolver.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.4: Konfliktkopien der Flächen – Kacheln strichweise, Elemente je Element)
//  Geändert: 15.12.2026 (v0.2.5: Konfliktkopien der Knoten einer Mindmap)
//  Geändert: 15.12.2026 (v0.2.6: Übungsstände des Bereichs „Zeichnen lernen“)
//  Geändert: 17.12.2026 (v0.3.2: liest über den aufgefrischten Leseweg)
//  Geändert: 18.12.2026 (v0.3.5: Bild am Knoten – Konfliktkopien nach jüngerem Stand)
//  Geändert: 18.12.2026 (v0.3.7: Seiten – bleibt vom eigenen Stand nichts, gilt der fremde samt Zeitpunkt)
//  Geändert: 19.12.2026 (v0.4.1: Handschrift – was dieses Gerät entfernt hat, bringt eine Konfliktkopie nicht zurück, SW-47)
//
//  Zweck: Erkennt Konfliktkopien, die ein Cloud-Anbieter beim Abgleich
//  anlegt, und führt sie mit der eigentlichen Datei zusammen.
//
//  Erkennung: Die Ablage kennt für jede Datei den genauen Namen. Liegt im
//  selben Ordner eine weitere Datei mit gleicher Endung, deren Name mit
//  dem erwarteten Stamm beginnt und danach mit Leerzeichen, Bindestrich,
//  Unterstrich, Klammer oder Punkt weitergeht („notiz (Konfliktkopie).json“,
//  „zeichnung-iPad.data“), gilt sie als Konfliktkopie – unabhängig vom
//  Anbieter und von dessen Sprache.
//
//  Auflösung (nichts geht stillschweigend verloren):
//  - Beschreibungen: der jüngere Stand gewinnt; Seiten bzw. Elemente, die
//    nur der ältere Stand kennt, werden ergänzt.
//  - Handschrift: Die App führt beide Zeichnungen strichweise zusammen
//    (hereingereichte Funktion, der Kern wertet Zeichnungen nicht aus).
//    Sie erfährt dabei, welche Striche der Nutzer auf diesem Gerät
//    entfernt hat (`RemovalLedger`); die kommen durch die Kopie nicht
//    zurück.
//  - Abgeleitete Dateien (erkannter Text, Vorschau): Kopien werden
//    gelöscht; nach zusammengeführter Handschrift auch die Hauptdateien,
//    damit die App sie neu erzeugt.
//  - Kopien, die sich nicht lesen oder zusammenführen lassen, bleiben
//    liegen und werden als ungelöst gezählt.
//
//  Abhängigkeiten: Foundation, LibraryStore, Modell.
//

import Foundation

/// Erkennung von Konfliktkopien am Dateinamen.
public enum ConflictNaming {
    /// Zeichen, mit denen ein Anbieter den Zusatz an den Dateistamm hängt.
    static let separators: Set<Character> = [" ", "-", "_", "(", "."]

    /// Sucht die Konfliktkopien einer erwarteten Datei.
    ///
    /// - Parameters:
    ///   - expected: erwarteter Dateiname, z. B. „notiz.json“.
    ///   - names: Namen aller Einträge des Ordners.
    /// - Returns: Namen der Konfliktkopien, alphabetisch.
    public static func conflictCopies(of expected: String, in names: [String]) -> [String] {
        let expectedExtension = (expected as NSString).pathExtension.lowercased()
        let stem = (expected as NSString).deletingPathExtension
        return names.filter { name in
            guard name != expected else {
                return false
            }
            let candidate = name as NSString
            guard candidate.pathExtension.lowercased() == expectedExtension else {
                return false
            }
            let candidateStem = candidate.deletingPathExtension
            guard candidateStem.count > stem.count, candidateStem.hasPrefix(stem) else {
                return false
            }
            let next = candidateStem[candidateStem.index(candidateStem.startIndex, offsetBy: stem.count)]
            return separators.contains(next)
        }
        .sorted()
    }
}

/// Zusammenführen zweier Stände einer Beschreibung.
public enum ConflictMerge {
    /// Führt zwei Stände einer Notiz zusammen.
    ///
    /// - Parameters:
    ///   - primary: Stand der eigentlichen Datei.
    ///   - other: Stand der Konfliktkopie.
    ///   - exists: ob es eine Seite in der Ablage gibt.
    /// - Returns: jüngerer Stand, ergänzt um Seiten, die nur der ältere kennt und die es noch gibt – eine gelöschte Seite
    ///   käme sonst als Verweis ins Leere zurück (SW-83).
    public static func notes(_ primary: NoteMetadata, _ other: NoteMetadata, exists: (UUID) -> Bool = { _ in true }) -> NoteMetadata {
        let otherWins = other.modifiedAt > primary.modifiedAt
        var winner = otherWins ? other : primary
        let loser = otherWins ? primary : other
        let known = Set(winner.pageIDs)
        winner.pageIDs.append(contentsOf: loser.pageIDs.filter { !known.contains($0) && exists($0) })
        return winner
    }

    /// Führt zwei Stände einer Seite zusammen.
    ///
    /// - Parameters:
    ///   - primary: Stand der eigentlichen Datei.
    ///   - other: Stand der Konfliktkopie.
    /// - Returns: jüngerer Stand, ergänzt um Elemente, die nur der ältere kennt.
    public static func pages(_ primary: PageMetadata, _ other: PageMetadata) -> PageMetadata {
        let otherWins = other.modifiedAt > primary.modifiedAt
        var winner = otherWins ? other : primary
        let loser = otherWins ? primary : other
        let known = Set(winner.elements.map(\.id))
        winner.elements.append(contentsOf: loser.elements.filter { !known.contains($0.id) })
        return winner
    }

    /// Führt drei Stände einer Seite zusammen: den gemeinsamen Ausgangsstand,
    /// den eigenen und den eines anderen Geräts.
    ///
    /// Verarbeitung: Was hier gegenüber dem Ausgangsstand geändert wurde
    /// (Papier, Größe, Hintergrund, einzelne Elemente), bleibt; alles
    /// Übrige kommt vom anderen Gerät. Ein Element, das hier gelöscht
    /// wurde, bleibt gelöscht; ein dort gelöschtes verschwindet nur, wenn
    /// es hier nicht geändert wurde. Neue Elemente beider Seiten bleiben.
    ///
    /// - Parameters:
    ///   - base: gemeinsamer Ausgangsstand.
    ///   - local: eigener Stand, ggf. mit noch nicht gespeicherten Änderungen.
    ///   - remote: Stand des anderen Geräts.
    /// - Returns: zusammengeführter Stand mit dem jüngeren Änderungszeitpunkt; der fremde Stand unverändert, wenn vom eigenen nichts zu übernehmen ist.
    public static func pages(base: PageMetadata, local: PageMetadata, remote: PageMetadata) -> PageMetadata {
        var result = remote
        if local.paper != base.paper {
            result.paper = local.paper
        }
        if local.size != base.size {
            result.size = local.size
        }
        if local.background != base.background {
            result.background = local.background
        }
        let baseByID = Dictionary(base.elements.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let localByID = Dictionary(local.elements.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let remoteIDs = Set(remote.elements.map(\.id))
        var elements: [PageElement] = []
        for element in remote.elements {
            if let mine = localByID[element.id] {
                elements.append(mine != baseByID[element.id] ? mine : element)
            } else if baseByID[element.id] == nil {
                elements.append(element)
            }
        }
        for element in local.elements where !remoteIDs.contains(element.id) {
            if let old = baseByID[element.id], old == element {
                continue
            }
            elements.append(element)
        }
        result.elements = PageElement.layered(elements)
        // Bleibt vom eigenen Stand nichts übrig, gilt der fremde unverändert – samt seinem Zeitpunkt; sonst würde er nur wegen der Zeit neu geschrieben.
        guard result != remote else {
            return remote
        }
        result.modifiedAt = max(local.modifiedAt, remote.modifiedAt)
        return result
    }

    /// Führt zwei Stände eines Ordners zusammen.
    ///
    /// - Parameters:
    ///   - primary: Stand der eigentlichen Datei.
    ///   - other: Stand der Konfliktkopie.
    /// - Returns: jüngerer Stand.
    public static func folders(_ primary: LibraryFolder, _ other: LibraryFolder) -> LibraryFolder {
        other.modifiedAt > primary.modifiedAt ? other : primary
    }
}

/// Löst Konfliktkopien in einer Ablage auf.
public struct ConflictResolver: Sendable {
    /// Führt zwei Zeichnungen zusammen; `nil`, wenn das nicht möglich ist.
    public typealias DrawingMerger = @Sendable (_ primary: Data, _ other: Data) -> Data?
    /// Führt zwei Zeichnungen zusammen und lässt aus, was dieses Gerät entfernt hat (Merkmale der Striche); `nil`, wenn das nicht möglich ist.
    public typealias RemovalAwareMerger = @Sendable (_ primary: Data, _ other: Data, _ removed: Set<String>) -> Data?

    /// Ergebnis eines Durchlaufs.
    public struct Report: Equatable, Sendable {
        /// Anzahl zusammengeführter oder bereinigter Konfliktkopien.
        public var resolved = 0
        /// Anzahl der Kopien, die liegen bleiben mussten.
        public var unresolved = 0

        /// Legt ein leeres Ergebnis an.
        public init() {}

        /// `true`, wenn keine Konfliktkopie gefunden wurde.
        public var isEmpty: Bool {
            resolved == 0 && unresolved == 0
        }
    }

    /// Ablage, in der aufgelöst wird.
    public let store: LibraryStore
    /// Zusammenführen zweier Zeichnungen, in Kenntnis der hier entfernten Striche.
    public let mergeDrawings: RemovalAwareMerger

    /// Legt den Auflöser an.
    ///
    /// - Parameters:
    ///   - store: Ablage.
    ///   - mergeDrawings: Zusammenführen zweier Zeichnungen (aus der App).
    public init(store: LibraryStore, mergeDrawings: @escaping DrawingMerger) {
        self.store = store
        self.mergeDrawings = { primary, other, _ in mergeDrawings(primary, other) }
    }

    /// Legt den Auflöser an; das Zusammenführen erfährt, welche Striche dieses Gerät entfernt hat.
    ///
    /// - Parameters:
    ///   - store: Ablage; ihr Vermerk (`removalLedger`) nennt die entfernten Striche.
    ///   - mergeKnowingRemovals: Zusammenführen zweier Zeichnungen (aus der App).
    public init(store: LibraryStore, mergeKnowingRemovals: @escaping RemovalAwareMerger) {
        self.store = store
        self.mergeDrawings = mergeKnowingRemovals
    }

    /// Löst alle Konfliktkopien der Ablage auf.
    ///
    /// - Parameter now: aktueller Zeitpunkt.
    /// - Returns: Anzahl aufgelöster und liegen gebliebener Kopien.
    /// - Throws: Fehler des Dateisystems.
    public func resolveAll(now: Date) throws -> Report {
        var report = Report()
        try resolveFolders(&report)
        for name in try store.files.entryNames(in: store.paths.notes) {
            if let noteID = UUID(uuidString: name) {
                try resolveNote(noteID, now: now, &report)
            }
        }
        for name in try store.files.entryNames(in: store.paths.boards) {
            if let boardID = UUID(uuidString: name) {
                try resolveBoard(boardID, &report)
            }
        }
        for name in try store.files.entryNames(in: store.paths.directory(.documents)) {
            if let id = UUID(uuidString: name) {
                try resolveDocument(id, &report)
            }
        }
        try resolvePractice(&report)
        return report
    }

    /// Löst die Konfliktkopien der Übungsstände des Bereichs „Zeichnen lernen“ auf.
    ///
    /// Verarbeitung: Je Vorlage werden die Stände zusammengeführt – die
    /// Markierungen beider Geräte bleiben erhalten (siehe `SketchPractice.merged`).
    ///
    /// - Parameter report: Zähler, der fortgeschrieben wird.
    /// - Throws: Fehler des Dateisystems.
    public func resolvePractice(_ report: inout Report) throws {
        let directory = store.paths.practice
        let names = try store.files.entryNames(in: directory)
        let ids = Set(names.map { String($0.prefix(while: SketchTemplate.isIDCharacter)) }.filter(SketchTemplate.isValidID))
        for id in ids.sorted() {
            try resolveDescription(
                SketchPractice.self, expected: id + StoragePaths.practiceSuffix, in: directory, &report,
                merge: SketchPractice.merged
            )
        }
    }

    /// Löst die Konfliktkopien eines PDF-Dokuments auf: Beschreibung nach jüngerem Stand; Kopien von Vorschaubild und PDF-Datei
    /// entfallen, solange es die eigentliche Datei gibt – sie wird nach dem Hinzufügen nie geändert. Gelesen wird die PDF-Datei nicht.
    ///
    /// - Parameters:
    ///   - id: Kennung des Dokuments.
    ///   - report: Zähler, der fortgeschrieben wird.
    /// - Throws: Fehler des Dateisystems.
    func resolveDocument(_ id: UUID, _ report: inout Report) throws {
        let directory = store.paths.folder(id, in: .documents)
        try resolveDescription(
            NoteMetadata.self, expected: StoragePaths.documentFile, in: directory, &report, merge: { ConflictMerge.notes($0, $1) }
        )
        let names = try store.files.entryNames(in: directory)
        for file in [StoragePaths.previewFile, StoragePaths.pdfFile] {
            for copyName in ConflictNaming.conflictCopies(of: file, in: names) {
                guard names.contains(file) else {
                    report.unresolved += 1
                    continue
                }
                try store.files.remove(directory.appendingPathComponent(copyName))
                report.resolved += 1
            }
        }
    }

    /// Löst die Konfliktkopien einer Fläche auf: Beschreibung nach jüngerem Stand, Zeichnungen
    /// der Kacheln strichweise, Textfelder und Bilder je Element nach jüngerem Stand.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - report: Zähler, der fortgeschrieben wird.
    /// - Throws: Fehler des Dateisystems.
    public func resolveBoard(_ boardID: UUID, _ report: inout Report) throws {
        let directory = store.paths.board(boardID)
        try resolveDescription(
            NoteMetadata.self, expected: StoragePaths.boardFile, in: directory, &report,
            merge: { ConflictMerge.notes($0, $1) }
        )
        for copyName in ConflictNaming.conflictCopies(of: StoragePaths.previewFile, in: try store.files.entryNames(in: directory)) {
            try store.files.remove(directory.appendingPathComponent(copyName))
            report.resolved += 1
        }
        for name in try store.files.entryNames(in: store.paths.tiles(boardID)) {
            if let tile = TileID(name: name) {
                try resolveTile(boardID: boardID, tile: tile, &report)
            }
        }
        let elements = store.paths.boardElements(boardID)
        let ids = Set(try store.files.entryNames(in: elements).compactMap { UUID(uuidString: String($0.prefix(36))) })
        for id in ids.sorted(by: { $0.uuidString < $1.uuidString }) {
            try resolveDescription(
                BoardElement.self, expected: id.uuidString + ".json", in: elements, &report,
                merge: BoardElement.merged
            )
        }
        try resolveShapes(in: directory, &report)
        try resolveMindNodes(boardID, &report)
    }

    /// Löst die Konfliktkopien der Knoten einer Mindmap auf.
    ///
    /// Verarbeitung: Knoten je Datei nach jüngerem Stand; die Handschrift eines
    /// Knotens strichweise; das Bild eines Knotens nach jüngerem Stand der Datei. Der erkannte Text ist aus der Handschrift abgeleitet:
    /// Kopien davon werden gelöscht, und nach einer Zusammenführung der
    /// Handschrift entsteht er neu.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - report: Zähler, der fortgeschrieben wird.
    /// - Throws: Fehler des Dateisystems.
    func resolveMindNodes(_ boardID: UUID, _ report: inout Report) throws {
        let directory = store.paths.mindNodes(boardID)
        let names = try store.files.entryNames(in: directory)
        let ids = Set(names.compactMap { UUID(uuidString: String($0.prefix(36))) })
        for id in ids.sorted(by: { $0.uuidString < $1.uuidString }) {
            try resolveDescription(
                MindNode.self, expected: id.uuidString + StoragePaths.nodeSuffix, in: directory, &report,
                merge: MindNode.merged
            )
            let text = id.uuidString + StoragePaths.nodeTextSuffix
            let inkChanged = try mergeDrawingCopies(
                in: directory, names: names, file: id.uuidString + StoragePaths.nodeInkSuffix,
                document: boardID, unit: RemovalLedger.unit(node: id), &report
            )
            for derived in [text, id.uuidString + StoragePaths.nodeReadingsSuffix] {
                for copyName in ConflictNaming.conflictCopies(of: derived, in: names) {
                    try store.files.remove(directory.appendingPathComponent(copyName))
                    report.resolved += 1
                }
                if inkChanged {
                    try store.files.remove(directory.appendingPathComponent(derived))
                }
            }
            try keepNewestCopy(of: id.uuidString + StoragePaths.nodeImageSuffix, in: directory, names: names, &report)
        }
    }

    /// Löst die Konfliktkopien einer Datei auf, die sich nicht zusammenführen lässt (ein Bild): Es bleibt der jüngste Stand.
    ///
    /// Verarbeitung: Ist eine Kopie jünger als die eigentliche Datei – oder
    /// fehlt diese –, tritt ihr Inhalt an deren Stelle. Danach werden die
    /// Kopien gelöscht. Ist eine Kopie noch nicht geladen, endet der
    /// Durchgang mit `StorageError.notLoaded`; der nächste holt es nach.
    ///
    /// - Parameters:
    ///   - file: Name der eigentlichen Datei.
    ///   - directory: Ordner.
    ///   - names: Namen der Einträge des Ordners.
    ///   - report: Zähler, der fortgeschrieben wird.
    /// - Throws: Fehler des Dateisystems.
    func keepNewestCopy(of file: String, in directory: URL, names: [String], _ report: inout Report) throws {
        let target = directory.appendingPathComponent(file)
        for copyName in ConflictNaming.conflictCopies(of: file, in: names).sorted() {
            let copy = directory.appendingPathComponent(copyName)
            if let data = try store.files.readIfPresent(copy), let copied = store.files.stamp(copy) {
                let current = store.files.stamp(target)
                if current.map({ copied.modified > $0.modified }) ?? true {
                    try store.files.write(data, to: target)
                }
            }
            try store.files.remove(copy)
            report.resolved += 1
        }
    }

    /// Löst Konfliktkopien im Ordner einer Kachel auf.
    ///
    /// Verarbeitung: Zeichnungen werden strichweise zusammengeführt. Was aus
    /// der Zeichnung abgeleitet ist – Angaben zum Inhalt, erkannter Text, Lage
    /// der Wörter –, wird nach einer Zusammenführung entfernt und entsteht
    /// neu; Kopien davon werden gelöscht.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    ///   - report: Zähler, der fortgeschrieben wird.
    /// - Throws: Fehler des Dateisystems.
    func resolveTile(boardID: UUID, tile: TileID, _ report: inout Report) throws {
        let directory = store.paths.tile(boardID, tile)
        let names = try store.files.entryNames(in: directory)
        let drawingChanged = try mergeDrawingCopies(in: directory, names: names, document: boardID, unit: RemovalLedger.unit(tile: tile), &report)
        for derived in [StoragePaths.tileFile, StoragePaths.textFile, StoragePaths.layoutFile, StoragePaths.readingsFile] {
            for copyName in ConflictNaming.conflictCopies(of: derived, in: names) {
                try store.files.remove(directory.appendingPathComponent(copyName))
                report.resolved += 1
            }
            if drawingChanged {
                try store.files.remove(directory.appendingPathComponent(derived))
            }
        }
    }

    /// Führt die Konfliktkopien einer Zeichnungsdatei strichweise mit ihr zusammen.
    ///
    /// Was der Nutzer auf diesem Gerät aus der Einheit entfernt hat, kommt dabei nicht zurück.
    ///
    /// - Parameters:
    ///   - directory: Ordner der Seite, der Kachel oder der Knoten.
    ///   - names: Namen der Einträge des Ordners.
    ///   - file: Name der Zeichnungsdatei.
    ///   - document: Kennung der Notiz oder Fläche.
    ///   - unit: Einheit im Vermerk der entfernten Striche (Seite, Kachel, Knoten).
    ///   - report: Zähler, der fortgeschrieben wird.
    /// - Returns: `true`, wenn die Zeichnung dabei geändert wurde.
    /// - Throws: Fehler des Dateisystems.
    func mergeDrawingCopies(
        in directory: URL, names: [String], file: String = StoragePaths.drawingFile,
        document: UUID, unit: String, _ report: inout Report
    ) throws -> Bool {
        let drawing = directory.appendingPathComponent(file)
        var drawingChanged = false
        let copies = ConflictNaming.conflictCopies(of: file, in: names)
        let removed = copies.isEmpty ? [] : store.removalLedger?.removed(document: document, unit: unit) ?? []
        for copyName in copies {
            let copy = directory.appendingPathComponent(copyName)
            guard let other = try? store.files.read(copy) else {
                report.unresolved += 1
                continue
            }
            if let primary = try store.files.readIfPresent(drawing) {
                guard let merged = mergeDrawings(primary, other, removed) else {
                    report.unresolved += 1
                    continue
                }
                try store.files.write(merged, to: drawing)
            } else {
                try store.files.write(other, to: drawing)
            }
            try store.files.remove(copy)
            report.resolved += 1
            drawingChanged = true
        }
        return drawingChanged
    }

    /// Löst Konfliktkopien der Ordnerbeschreibungen auf.
    ///
    /// - Parameter report: Zähler, der fortgeschrieben wird.
    /// - Throws: Fehler des Dateisystems.
    func resolveFolders(_ report: inout Report) throws {
        let directory = store.paths.folders
        let names = try store.files.entryNames(in: directory)
        let ids = Set(names.compactMap { UUID(uuidString: String($0.prefix(36))) })
        for id in ids.sorted(by: { $0.uuidString < $1.uuidString }) {
            try resolveDescription(
                LibraryFolder.self, expected: id.uuidString + ".json", in: directory, &report,
                merge: ConflictMerge.folders
            )
        }
    }

    /// Löst Konfliktkopien einer Notiz und ihrer Seiten auf und nimmt
    /// verwaiste Seitenordner in die Notiz auf.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - now: aktueller Zeitpunkt.
    ///   - report: Zähler, der fortgeschrieben wird.
    /// - Throws: Fehler des Dateisystems.
    public func resolveNote(_ noteID: UUID, now: Date, _ report: inout Report) throws {
        let names = try store.files.entryNames(in: store.paths.pages(noteID)), existing = Set(names.compactMap { UUID(uuidString: $0) })
        try resolveDescription(
            NoteMetadata.self, expected: StoragePaths.noteFile, in: store.paths.note(noteID), &report,
            merge: { ConflictMerge.notes($0, $1, exists: existing.contains) }
        )
        for name in names {
            if let pageID = UUID(uuidString: name) {
                try resolvePage(noteID: noteID, pageID: pageID, &report)
            }
        }
        if try store.files.isPresent(store.paths.noteFile(noteID)) {
            do {
                _ = try store.reconcilePages(noteID: noteID, now: now)
            } catch {
                // Eine Notiz, deren Seiten sich gerade nicht abgleichen lassen, hält den Durchgang für die übrigen nicht
                // auf. Der nächste Durchgang versucht es erneut; im Abgleichprotokoll steht, dass und warum es nicht gelang.
                store.files.logFailure("Seiten nicht abgeglichen", error, at: store.paths.note(noteID))
            }
        }
    }

    /// Löst nur die Konfliktkopien einer Notiz und ihrer Seiten auf, ohne
    /// verwaiste Seitenordner aufzunehmen – für die geöffnete Notiz, deren
    /// Seitenliste vom anderen Gerät gleich nachkommt.
    ///
    /// - Parameter noteID: Kennung der Notiz.
    /// - Returns: Anzahl aufgelöster und liegen gebliebener Kopien.
    /// - Throws: Fehler des Dateisystems.
    public func resolveCopies(of noteID: UUID) throws -> Report {
        var report = Report()
        let names = try store.files.entryNames(in: store.paths.pages(noteID)), existing = Set(names.compactMap { UUID(uuidString: $0) })
        try resolveDescription(
            NoteMetadata.self, expected: StoragePaths.noteFile, in: store.paths.note(noteID), &report,
            merge: { ConflictMerge.notes($0, $1, exists: existing.contains) }
        )
        for name in names {
            if let pageID = UUID(uuidString: name) {
                try resolvePage(noteID: noteID, pageID: pageID, &report)
            }
        }
        return report
    }

    /// Löst Konfliktkopien im Ordner einer Seite auf.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    ///   - report: Zähler, der fortgeschrieben wird.
    /// - Throws: Fehler des Dateisystems.
    func resolvePage(noteID: UUID, pageID: UUID, _ report: inout Report) throws {
        let directory = store.paths.page(noteID, pageID)
        try resolveDescription(
            PageMetadata.self, expected: StoragePaths.pageFile, in: directory, &report,
            merge: ConflictMerge.pages
        )
        let names = try store.files.entryNames(in: directory)
        let drawingChanged = try mergeDrawingCopies(in: directory, names: names, document: noteID, unit: RemovalLedger.unit(page: pageID), &report)
        for derived in [StoragePaths.textFile, StoragePaths.layoutFile, StoragePaths.readingsFile, StoragePaths.previewFile] {
            for copyName in ConflictNaming.conflictCopies(of: derived, in: names) {
                try store.files.remove(directory.appendingPathComponent(copyName))
                report.resolved += 1
            }
            if drawingChanged {
                try store.files.remove(directory.appendingPathComponent(derived))
            }
        }
        try resolveShapes(in: directory, &report)
        try resolveSlips(noteID: noteID, pageID: pageID, &report)
        try resolveAssignments(noteID: noteID, pageID: pageID, &report)
    }

    /// Löst die Konfliktkopien einer Beschreibungsdatei auf.
    ///
    /// Verarbeitung: Lässt sich die Kopie lesen, wird sie mit der
    /// eigentlichen Datei zusammengeführt (fehlt diese oder ist sie
    /// beschädigt, tritt die Kopie an ihre Stelle) und danach gelöscht.
    ///
    /// - Parameters:
    ///   - type: Typ der Beschreibung.
    ///   - expected: erwarteter Dateiname.
    ///   - directory: Ordner der Datei.
    ///   - report: Zähler, der fortgeschrieben wird.
    ///   - merge: Zusammenführen zweier Stände.
    /// - Throws: Fehler des Dateisystems.
    func resolveDescription<T: Codable>(
        _ type: T.Type,
        expected: String,
        in directory: URL,
        _ report: inout Report,
        merge: (T, T) -> T
    ) throws {
        let names = try store.files.entryNames(in: directory)
        let primaryURL = directory.appendingPathComponent(expected)
        for copyName in ConflictNaming.conflictCopies(of: expected, in: names) {
            let copyURL = directory.appendingPathComponent(copyName)
            guard
                let copyData = try? store.files.read(copyURL),
                let other = try? StorageCoding.decode(type, from: copyData, name: copyName)
            else {
                report.unresolved += 1
                continue
            }
            // Ist der eigentliche Stand noch nicht geladen, bricht das Auflösen hier ab – sonst überschriebe ihn die Kopie.
            let primary = try store.files.readIfPresent(primaryURL)
                .flatMap { try? StorageCoding.decode(type, from: $0, name: expected) }
            let result = primary.map { merge($0, other) } ?? other
            try store.files.write(try StorageCoding.encode(result), to: primaryURL)
            try store.files.remove(copyURL)
            report.resolved += 1
        }
    }
}
