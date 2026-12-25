//
//  StickyNote.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.9, SW-60)
//
//  Geändert: 25.12.2026 (v0.6.1: das Zusammenführen der Handschrift darf scheitern – nicht Lesbares wird nicht ersetzt, SW-74)
//
//  Zweck: Notizzettel – Klebezettel auf einer Seite mit eigener Handschrift.
//  - `StickyNote`: Beschreibung (Lage, Größe, Farbe); unbekannte Felder
//    bleiben erhalten.
//  - `StickyColor`: die fünf Farben mit Papier und Klebestreifen.
//  - `StickyRule`: Maße, Grenzen beim Verschieben und Ändern der Größe und
//    die Regel, wo ein Strich am Rand des Zettels endet.
//  - Ablage im Ordner der Seite: `Zettel/<UUID>.json`, daneben `.data`
//    (Handschrift in Koordinaten des Zettels), `.txt` (erkannter Text),
//    `.rahmen` (Lage der Wörter) und `.lesarten`. Dazu Kopieren mit neuen
//    Kennungen, Wechsel der Seite und Konfliktkopien.
//
//  Ältere Versionen übergehen den Ordner.
//
//  Abhängigkeiten: Foundation, CoreGraphics, PageMetadata, LibraryStore,
//  RecognizedReadings, ConflictResolver, JSONValue.
//

import CoreGraphics
import Foundation

/// Farbe eines Notizzettels.
public enum StickyColor: String, CaseIterable, Sendable {
    /// Gelb, Rosa, Blau, Grün, Orange.
    case yellow, pink, blue, green, orange

    /// Farbe des Papiers als Hex-Text.
    public var paperHex: String {
        switch self {
        case .yellow: "#FFF2A8"
        case .pink: "#FFD0DE"
        case .blue: "#CBE4FF"
        case .green: "#D2F0C4"
        case .orange: "#FFDDB3"
        }
    }

    /// Farbe des Klebestreifens als Hex-Text, etwas dunkler als das Papier.
    public var stripHex: String {
        switch self {
        case .yellow: "#F3DC6B"
        case .pink: "#F7A9C1"
        case .blue: "#9DC8F5"
        case .green: "#A9DD92"
        case .orange: "#F8BE7C"
        }
    }
}

/// Beschreibung eines Notizzettels.
public struct StickyNote: Codable, Equatable, Identifiable, Sendable {
    /// Namen der Felder, die diese Version kennt.
    enum Field: String, CaseIterable {
        case formatVersion, id, frame, color, createdAt, modifiedAt

        /// Schlüssel des Felds.
        var key: AnyCodingKey {
            AnyCodingKey(rawValue)
        }
    }

    /// Kennung; zugleich Name der Dateien.
    public let id: UUID
    /// Lage und Größe auf der Seite.
    public var frame: PageFrame
    /// Name der Farbe in der Datei; ein unbekannter bleibt erhalten und erscheint gelb.
    public var colorName: String
    /// Zeitpunkt des Einfügens, auf ganze Sekunden; der neuere Zettel liegt oben.
    public let createdAt: Date
    /// Zeitpunkt der letzten Änderung, auf ganze Sekunden; bei Konflikten gewinnt der jüngere Stand.
    public var modifiedAt: Date {
        didSet { modifiedAt = modifiedAt.wholeSeconds }
    }
    /// Felder der Datei, die diese Version nicht kennt.
    var unknownFields: [String: JSONValue] = [:]

    /// Farbe.
    public var color: StickyColor {
        get { StickyColor(rawValue: colorName) ?? .yellow }
        set { colorName = newValue.rawValue }
    }

    /// Legt einen Zettel an.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - frame: Lage und Größe.
    ///   - color: Farbe.
    ///   - createdAt: Zeitpunkt des Einfügens; gilt auch als letzte Änderung.
    public init(id: UUID = UUID(), frame: PageFrame, color: StickyColor, createdAt: Date) {
        self.id = id
        self.frame = frame
        colorName = color.rawValue
        self.createdAt = createdAt.wholeSeconds
        modifiedAt = createdAt.wholeSeconds
    }

    /// Derselbe Zettel mit einer anderen Kennung.
    ///
    /// - Parameter id: neue Kennung.
    /// - Returns: Zettel.
    func withID(_ id: UUID) -> StickyNote {
        var copy = StickyNote(id: id, frame: frame, color: color, createdAt: createdAt)
        copy.colorName = colorName
        copy.modifiedAt = modifiedAt
        copy.unknownFields = unknownFields
        return copy
    }

    /// Liest einen Zettel; unbekannte Felder werden aufbewahrt.
    ///
    /// - Parameter decoder: Dekodierer.
    /// - Throws: `DecodingError`, wenn Kennung, Rahmen oder Zeitpunkt fehlen oder nicht passen.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: AnyCodingKey.self)
        id = try container.decode(UUID.self, forKey: Field.id.key)
        frame = try container.decode(PageFrame.self, forKey: Field.frame.key)
        colorName = try container.decodeIfPresent(String.self, forKey: Field.color.key) ?? StickyColor.yellow.rawValue
        createdAt = try container.decode(Date.self, forKey: Field.createdAt.key)
        modifiedAt = try container.decodeIfPresent(Date.self, forKey: Field.modifiedAt.key) ?? createdAt
        let known = Set(Field.allCases.map(\.rawValue))
        for key in container.allKeys where !known.contains(key.stringValue) {
            unknownFields[key.stringValue] = try container.decode(JSONValue.self, forKey: key)
        }
    }

    /// Schreibt den Zettel samt der aufbewahrten unbekannten Felder.
    ///
    /// - Parameter encoder: Kodierer.
    /// - Throws: Fehler des Kodierers.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: AnyCodingKey.self)
        for (name, value) in unknownFields {
            try container.encode(value, forKey: AnyCodingKey(name))
        }
        try container.encode(StorageFormat.current, forKey: Field.formatVersion.key)
        try container.encode(id, forKey: Field.id.key)
        try container.encode(frame, forKey: Field.frame.key)
        try container.encode(colorName, forKey: Field.color.key)
        try container.encode(createdAt, forKey: Field.createdAt.key)
        try container.encode(modifiedAt, forKey: Field.modifiedAt.key)
    }

    /// Reihenfolge, in der Zettel übereinanderliegen.
    ///
    /// - Parameters:
    ///   - first: ein Zettel.
    ///   - second: anderer Zettel.
    /// - Returns: `true`, wenn der erste unter dem zweiten liegt.
    public static func isBelow(_ first: StickyNote, _ second: StickyNote) -> Bool {
        first.createdAt != second.createdAt ? first.createdAt < second.createdAt : first.id.uuidString < second.id.uuidString
    }

    /// Führt zwei Stände desselben Zettels zusammen.
    ///
    /// - Parameters:
    ///   - primary: Stand der eigentlichen Datei.
    ///   - other: Stand der Konfliktkopie.
    /// - Returns: der jüngere Stand; bei gleichem Zeitpunkt der der eigentlichen Datei.
    static func merged(_ primary: StickyNote, _ other: StickyNote) -> StickyNote {
        other.modifiedAt > primary.modifiedAt ? other : primary
    }
}

/// Maße und Regeln für Notizzettel.
public enum StickyRule {
    /// Kantenlänge eines neuen Zettels in Punkt.
    public static let side: Double = 160
    /// Kleinste Kantenlänge in Punkt.
    public static let minimumSide: Double = 60
    /// Höhe des Klebestreifens in Punkt.
    public static let stripHeight: Double = 18

    /// Rahmen eines neuen Zettels mit der Mitte an einer Stelle, ganz auf dem Blatt.
    ///
    /// - Parameters:
    ///   - point: Mitte.
    ///   - page: Größe der Seite.
    /// - Returns: Rahmen.
    public static func frame(at point: CGPoint, on page: PageSize) -> PageFrame {
        PageFrame(x: point.x - side / 2, y: point.y - side / 2, width: side, height: side).clamped(to: page, minimum: minimumSide)
    }

    /// Verschiebt einen Rahmen; er bleibt ganz auf dem Blatt.
    ///
    /// - Parameters:
    ///   - frame: Rahmen beim Beginn.
    ///   - translation: Weg.
    ///   - page: Größe der Seite.
    /// - Returns: Rahmen gleicher Größe.
    public static func moved(_ frame: PageFrame, by translation: CGPoint, on page: PageSize) -> PageFrame {
        PageFrame(x: frame.x + translation.x, y: frame.y + translation.y, width: frame.width, height: frame.height).clamped(to: page, minimum: minimumSide)
    }

    /// Ändert die Größe am Griff unten rechts; die Ecke oben links bleibt stehen.
    ///
    /// - Parameters:
    ///   - frame: Rahmen beim Beginn.
    ///   - translation: Weg des Griffs.
    ///   - page: Größe der Seite.
    /// - Returns: Rahmen, nicht kleiner als `minimumSide` und nicht über den Blattrand hinaus.
    public static func resized(_ frame: PageFrame, by translation: CGPoint, on page: PageSize) -> PageFrame {
        PageFrame(
            x: frame.x, y: frame.y, width: max(min(frame.width + translation.x, page.width - frame.x), minimumSide),
            height: max(min(frame.height + translation.y, page.height - frame.y), minimumSide)
        )
    }

    /// Zahl der Punkte eines Strichs, die noch zum Zettel gehören: bis er ihn zum ersten Mal verlässt, samt dem ersten Punkt draußen.
    ///
    /// So reicht der Strich genau bis an den Rand; was danach käme, liegt nicht mehr auf dem Zettel.
    ///
    /// - Parameters:
    ///   - points: Punkte in Koordinaten des Zettels.
    ///   - size: Größe des Zettels.
    /// - Returns: Zahl der Punkte vom Anfang; alle, wenn der Strich nie hinausführt.
    public static func pointsInside(_ points: [CGPoint], size: CGSize) -> Int {
        let area = CGRect(origin: .zero, size: size)
        guard let leaving = points.firstIndex(where: { !area.contains($0) }) else {
            return points.count
        }
        return min(leaving + 1, points.count)
    }
}

/// Zettel mit seiner Handschrift, wie er in der Ablage liegt.
public struct StoredSlip: Equatable, Sendable {
    /// Beschreibung.
    public var note: StickyNote
    /// Daten der Handschrift oder `nil`.
    public var ink: Data?

    /// Legt den Stand an.
    ///
    /// - Parameters:
    ///   - note: Beschreibung.
    ///   - ink: Daten der Handschrift oder `nil`.
    public init(note: StickyNote, ink: Data?) {
        self.note = note
        self.ink = ink
    }
}

extension StoragePaths {
    /// Ordner mit den Notizzetteln einer Seite (seit 0.6; ältere Versionen übergehen ihn).
    public static let slipsDirectory = "Zettel"
    /// Endungen der Dateien eines Zettels: Beschreibung, Handschrift, erkannter Text, Lage der Wörter, Lesarten.
    static let slipSuffixes = [".json", nodeInkSuffix, nodeTextSuffix, slipLayoutSuffix, nodeReadingsSuffix]
    /// Endung der Lage der Wörter eines Zettels.
    static let slipLayoutSuffix = ".rahmen"

    /// Ordner mit den Zetteln einer Seite.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Pfad des Ordners.
    func slips(_ noteID: UUID, _ pageID: UUID) -> URL {
        page(noteID, pageID).appendingPathComponent(Self.slipsDirectory, isDirectory: true)
    }

    /// Datei eines Zettels.
    ///
    /// - Parameters:
    ///   - id: Kennung des Zettels.
    ///   - suffix: Endung.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Pfad der Datei.
    func slip(_ id: UUID, _ suffix: String, _ noteID: UUID, _ pageID: UUID) -> URL {
        slips(noteID, pageID).appendingPathComponent(id.uuidString + suffix, isDirectory: false)
    }

    /// Prüft, ob eine Datei aus der Handschrift eines Zettels abgeleitet ist.
    ///
    /// - Parameter path: Pfad mit dem Ordner `Zettel/`.
    /// - Returns: `true` für erkannten Text, Lage der Wörter und Lesarten.
    static func isDerivedSlipFile(_ path: String) -> Bool {
        path.contains(slipsDirectory + "/") && [nodeTextSuffix, slipLayoutSuffix, nodeReadingsSuffix].contains { path.hasSuffix($0) }
    }
}

extension RemovalLedger {
    /// Einheit der Handschrift eines Notizzettels.
    ///
    /// - Parameter slipID: Kennung des Zettels.
    /// - Returns: Name der Einheit.
    public static func unit(slip slipID: UUID) -> String {
        "Zettel " + slipID.uuidString
    }
}

public extension LibraryStore {
    /// Kennungen der Zettel einer Seite.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Kennungen der Dateien mit Beschreibung; Konfliktkopien zählen nicht.
    /// - Throws: `StorageError.notLoaded`, wenn sich der Ordner nicht auffrischen lässt.
    internal func slipIDs(noteID: UUID, pageID: UUID) throws -> [UUID] {
        try files.entryNames(in: paths.slips(noteID, pageID)).compactMap { name in
            name.hasSuffix(".json") ? UUID(uuidString: String(name.dropLast(5))) : nil
        }
    }

    /// Liest die Zettel einer Seite ohne ihre Handschrift.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: lesbare Zettel, der unterste zuerst.
    /// - Throws: `StorageError.notLoaded`, wenn einer noch nicht geladen ist.
    func loadSlipNotes(noteID: UUID, pageID: UUID) throws -> [StickyNote] {
        try slipIDs(noteID: noteID, pageID: pageID).compactMap { id -> StickyNote? in
            guard let data = try loaded(paths.slip(id, ".json", noteID, pageID)),
                  let note = try? StorageCoding.decode(StickyNote.self, from: data, name: id.uuidString), note.id == id else {
                return nil
            }
            return note
        }
        .sorted(by: StickyNote.isBelow)
    }

    /// Liest die Zettel einer Seite mit ihrer Handschrift.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: lesbare Zettel, der unterste zuerst.
    /// - Throws: `StorageError.notLoaded`, wenn etwas noch nicht geladen ist.
    func loadSlips(noteID: UUID, pageID: UUID) throws -> [StoredSlip] {
        try loadSlipNotes(noteID: noteID, pageID: pageID).map {
            StoredSlip(note: $0, ink: try loadSlipInk($0.id, noteID: noteID, pageID: pageID))
        }
    }

    /// Liest die Handschrift eines Zettels.
    ///
    /// - Parameters:
    ///   - id: Kennung des Zettels.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Daten oder `nil`, wenn er keine hat.
    /// - Throws: Fehler des Dateisystems.
    func loadSlipInk(_ id: UUID, noteID: UUID, pageID: UUID) throws -> Data? {
        try files.readIfPresent(paths.slip(id, StoragePaths.nodeInkSuffix, noteID, pageID))
    }

    /// Schreibt die Beschreibung eines Zettels.
    ///
    /// - Parameters:
    ///   - note: Beschreibung.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Throws: `StorageError.notFound`, wenn es die Seite nicht (mehr) gibt; sonst Fehler des Dateisystems.
    func saveSlip(_ note: StickyNote, noteID: UUID, pageID: UUID) throws {
        guard try files.isPresent(paths.pageItem(StoragePaths.pageFile, noteID, pageID)) else {
            throw StorageError.notFound(pageID.uuidString)
        }
        try files.write(try StorageCoding.encode(note), to: paths.slip(note.id, ".json", noteID, pageID))
    }

    /// Schreibt die Handschrift eines Zettels, sofern dort noch der bekannte Stand liegt. Der erkannte Text gilt danach nicht mehr.
    ///
    /// - Parameters:
    ///   - data: neue Daten; `nil` entfernt die Handschrift.
    ///   - known: Daten, die die App zuletzt gelesen oder geschrieben hat.
    ///   - merge: führt den eigenen Stand mit einem abweichenden zusammen und liefert, was geschrieben wird; wirft es, wird nichts geschrieben
    ///     und nichts entfernt – etwa weil sich der abweichende Stand nicht lesen lässt (SW-74).
    ///   - id: Kennung des Zettels.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: geschriebene Daten.
    /// - Throws: Fehler des Dateisystems oder der Fehler aus `merge`.
    @discardableResult
    func saveSlipInk(_ data: Data?, replacing known: Data?, merge: (Data) throws -> Data?, id: UUID, noteID: UUID, pageID: UUID) throws -> Data? {
        let current = try loadSlipInk(id, noteID: noteID, pageID: pageID)
        var written = data
        if let current, current != known {
            written = try merge(current)
        }
        let url = paths.slip(id, StoragePaths.nodeInkSuffix, noteID, pageID)
        if let written {
            try files.write(written, to: url)
        } else {
            try files.remove(url)
        }
        for suffix in [StoragePaths.nodeTextSuffix, StoragePaths.slipLayoutSuffix, StoragePaths.nodeReadingsSuffix] {
            try files.remove(paths.slip(id, suffix, noteID, pageID))
        }
        return written
    }

    /// Entfernt einen Zettel mit allen Dateien.
    ///
    /// - Parameters:
    ///   - id: Kennung des Zettels.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Throws: Fehler des Dateisystems.
    func removeSlip(_ id: UUID, noteID: UUID, pageID: UUID) throws {
        // Die Beschreibung zuerst: Ohne sie ist der Zettel fort, auch wenn hier etwas abbricht.
        for suffix in StoragePaths.slipSuffixes {
            try files.remove(paths.slip(id, suffix, noteID, pageID))
        }
    }

    /// Bringt einen Zettel auf eine andere Seite derselben Notiz.
    ///
    /// Verarbeitung: Erst entsteht er am Ziel – die Handschrift vor der
    /// Beschreibung –, dann verschwindet er an der Quelle. Bricht es
    /// dazwischen ab, liegt er auf beiden Seiten; verloren geht nichts.
    ///
    /// - Parameters:
    ///   - slip: Zettel, wie er jetzt gilt.
    ///   - noteID: Kennung der Notiz.
    ///   - source: Kennung der bisherigen Seite.
    ///   - target: Kennung der neuen Seite.
    ///   - now: aktueller Zeitpunkt.
    ///   - checkpoint: wird nach dem Schreiben am Ziel aufgerufen (für Tests).
    /// - Returns: Zettel am Ziel; auf einer kleineren Seite ist er ganz auf das Blatt gerückt.
    /// - Throws: `StorageError.notFound`, wenn es die Zielseite nicht gibt; sonst Fehler des Dateisystems.
    @discardableResult
    func moveSlip(
        _ slip: StoredSlip, noteID: UUID, from source: UUID, to target: UUID, now: Date, checkpoint: () throws -> Void = {}
    ) throws -> StickyNote {
        let page = try loadPage(noteID: noteID, pageID: target)
        var note = slip.note
        note.frame = note.frame.clamped(to: page.size, minimum: StickyRule.minimumSide)
        note.modifiedAt = now
        if let ink = slip.ink {
            try files.write(ink, to: paths.slip(note.id, StoragePaths.nodeInkSuffix, noteID, target))
        }
        try saveSlip(note, noteID: noteID, pageID: target)
        try checkpoint()
        try removeSlip(note.id, noteID: noteID, pageID: source)
        return note
    }

    /// Gibt den Zetteln einer kopierten Seite neue Kennungen; Konfliktkopien der Vorlage entfallen.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der kopierten Seite.
    /// - Throws: Fehler des Dateisystems.
    internal func renewSlipIDs(noteID: UUID, pageID: UUID) throws {
        let folder = paths.slips(noteID, pageID)
        let names = try files.entryNames(in: folder)
        var kept = Set<String>()
        for note in try loadSlipNotes(noteID: noteID, pageID: pageID) {
            let copy = note.withID(UUID())
            for suffix in StoragePaths.slipSuffixes.dropFirst() {
                if let data = try files.readIfPresent(paths.slip(note.id, suffix, noteID, pageID)) {
                    try files.write(data, to: paths.slip(copy.id, suffix, noteID, pageID))
                }
            }
            try files.write(try StorageCoding.encode(copy), to: paths.slip(copy.id, ".json", noteID, pageID))
            kept.insert(copy.id.uuidString)
        }
        for name in names where !kept.contains(String(name.prefix(36))) {
            try files.remove(folder.appendingPathComponent(name))
        }
    }

    // MARK: - Erkannter Text

    /// Zettel einer Notiz, deren Handschrift noch nicht erkannt ist.
    ///
    /// - Parameter note: Notiz.
    /// - Returns: Einheiten mit Handschrift, aber ohne abgelegten Text.
    /// - Throws: `StorageError.notLoaded`, wenn ein Ordner noch nicht geladen ist.
    func slipsNeedingText(of note: NoteMetadata) throws -> [RecognitionUnit] {
        try slipUnits(of: note).filter { unit in
            let urls = recognitionFiles(unit)
            return !files.exists(urls.text) || urls.layout.map(files.exists) == false
        }
    }

    /// Zettel einer Notiz mit Handschrift.
    ///
    /// - Parameter note: Notiz.
    /// - Returns: Einheiten in Seitenreihenfolge.
    /// - Throws: `StorageError.notLoaded`, wenn ein Ordner noch nicht geladen ist.
    internal func slipUnits(of note: NoteMetadata) throws -> [RecognitionUnit] {
        var units: [RecognitionUnit] = []
        for pageID in note.pageIDs {
            let names = Set(try files.entryNames(in: paths.slips(note.id, pageID)))
            for name in names.sorted() where name.hasSuffix(".json") {
                if let id = UUID(uuidString: String(name.dropLast(5))), names.contains(id.uuidString + StoragePaths.nodeInkSuffix) {
                    units.append(.slip(note: note.id, page: pageID, slip: id))
                }
            }
        }
        return units
    }

    /// Erkannter Text und Lesarten der Zettel einer Seite, für Suche und Anzeige.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Text je Zettel, der unterste zuerst; ohne leere.
    /// - Throws: `StorageError.notLoaded`, wenn die Zettel oder ein Text noch nicht geladen sind – „noch nicht
    ///   geladen“ ist nicht „kein Text“ (SW-78).
    func slipTexts(noteID: UUID, pageID: UUID) throws -> [PageText] {
        try loadSlipNotes(noteID: noteID, pageID: pageID).compactMap { slip in
            let unit = RecognitionUnit.slip(note: noteID, page: pageID, slip: slip.id)
            guard let data = try loadedIfPresent(recognitionFiles(unit).text) else {
                return nil
            }
            let text = String(decoding: data, as: UTF8.self)
            return text.isEmpty ? nil : PageText(pageID: pageID, text: text, readings: searchReadings(unit, text: text))
        }
    }

    /// Prüft, ob für die Handschrift eines Zettels schon Text abgelegt ist.
    ///
    /// - Parameters:
    ///   - id: Kennung des Zettels.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: `true`, wenn Text abgelegt ist (auch leerer).
    /// - Throws: Fehler des Dateisystems.
    func hasSlipText(_ id: UUID, noteID: UUID, pageID: UUID) throws -> Bool {
        try files.isPresent(paths.slip(id, StoragePaths.nodeTextSuffix, noteID, pageID))
    }

    /// Fundstellen der Suchwörter auf den Zetteln einer Seite, in Seitenkoordinaten; was über den Rand eines Zettels reicht, ist verdeckt und zählt nicht.
    ///
    /// - Parameters:
    ///   - queryTerms: vereinheitlichte Suchwörter.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Fundstellen.
    /// - Throws: `StorageError.notLoaded`, wenn die Zettel oder die Lage ihrer Wörter noch nicht geladen sind.
    func slipMarks(for queryTerms: [String], noteID: UUID, pageID: UUID) throws -> [SearchMark] {
        try loadSlipNotes(noteID: noteID, pageID: pageID).flatMap { slip -> [SearchMark] in
            let unit = RecognitionUnit.slip(note: noteID, page: pageID, slip: slip.id)
            guard let url = recognitionFiles(unit).layout, let data = try loadedIfPresent(url),
                  let layout = try? JSONDecoder().decode(RecognizedLayout.self, from: data),
                  layout.matches(drawing: (try? loadSlipInk(slip.id, noteID: noteID, pageID: pageID)) ?? nil) else {
                return []
            }
            let area = CGRect(x: 0, y: 0, width: slip.frame.width, height: slip.frame.height)
            return NoteSearch.marks(for: queryTerms, in: withReadings(layout, of: unit)).compactMap { mark in
                let shown = mark.frame.cgRect.intersection(area)
                guard !shown.isNull, !shown.isEmpty else {
                    return nil
                }
                return SearchMark(frame: PageFrame(shown.offsetBy(dx: slip.frame.x, dy: slip.frame.y)), origin: .handwriting)
            }
        }
    }
}

extension ConflictResolver {
    /// Löst die Konfliktkopien der Zettel einer Seite auf: Beschreibung nach jüngerem Stand, Handschrift strichweise; Abgeleitetes entsteht neu.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    ///   - report: Zähler, der fortgeschrieben wird.
    /// - Throws: Fehler des Dateisystems.
    func resolveSlips(noteID: UUID, pageID: UUID, _ report: inout Report) throws {
        let folder = store.paths.slips(noteID, pageID)
        let names = try store.files.entryNames(in: folder)
        for id in Set(names.compactMap { UUID(uuidString: String($0.prefix(36))) }).sorted(by: { $0.uuidString < $1.uuidString }) {
            try resolveDescription(StickyNote.self, expected: id.uuidString + ".json", in: folder, &report, merge: StickyNote.merged)
            let isChanged = try mergeDrawingCopies(
                in: folder, names: names, file: id.uuidString + StoragePaths.nodeInkSuffix, document: noteID, unit: RemovalLedger.unit(slip: id), &report
            )
            for suffix in [StoragePaths.nodeTextSuffix, StoragePaths.slipLayoutSuffix, StoragePaths.nodeReadingsSuffix] {
                for copyName in ConflictNaming.conflictCopies(of: id.uuidString + suffix, in: names) {
                    try store.files.remove(folder.appendingPathComponent(copyName))
                    report.resolved += 1
                }
                if isChanged {
                    try store.files.remove(folder.appendingPathComponent(id.uuidString + suffix))
                }
            }
        }
    }
}
