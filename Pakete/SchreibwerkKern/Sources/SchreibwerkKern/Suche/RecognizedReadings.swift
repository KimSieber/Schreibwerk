//
//  RecognizedReadings.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.6, SW-41)
//
//  Zweck: Weitere Lesarten der Handschrift und der Vermerk, womit erkannt
//  wurde – eine Datei neben dem erkannten Text (`lesarten.json` bei Seite
//  und Kachel, `<UUID>.lesarten` beim Knoten der Mindmap). Dazu:
//  - Zusammensetzen eines Ergebnisses aus Text, Lesarten und Fundstellen
//    der Strich-Erkennung (`StrokeReading`),
//  - gemeinsames Ablegen für Seite, Kachel und Knoten mit der Regel, dass
//    eine ältere Erkennung kein Ergebnis einer neueren überschreibt,
//  - Bestand, der mit einer besseren Erkennung noch einmal zu lesen ist.
//
//  Fehlt die Datei, stammt der Text von der Erkennung aus dem Bild (Vision).
//  Die Lesarten dienen nur der Suche; das Blatt „Erkannter Text“ zeigt sie
//  nicht. Ältere Versionen übergehen die Datei.
//
//  Abgrenzung: Erkennen selbst → App (`StrokeReader`, `TextRecognizer`).
//
//  Abhängigkeiten: Foundation, RecognizedLayout, LibraryStore, StoragePaths.
//

import Foundation

/// Erkennung, von der ein Text stammt, mit ihrer Version.
public struct RecognitionEngine: Codable, Equatable, Hashable, Sendable {
    /// Name der Erkennung in der Datei.
    public let name: String
    /// Version der Erkennung.
    public let version: Int

    /// Legt die Angabe an.
    ///
    /// - Parameters:
    ///   - name: Name der Erkennung.
    ///   - version: Version der Erkennung.
    public init(name: String, version: Int) {
        self.name = name
        self.version = version
    }

    /// Erkennung aus dem Bild der Handschrift (Vision); sie wird nicht eigens vermerkt.
    public static let image = RecognitionEngine(name: "bild", version: 1)

    /// Erkennung aus den Strichen (PencilKit, ab iOS und iPadOS 27).
    ///
    /// - Parameter version: Version, die das System nennt.
    /// - Returns: Angabe.
    public static func strokes(version: Int) -> RecognitionEngine {
        RecognitionEngine(name: "striche", version: version)
    }

    /// Prüft, ob ein Ergebnis dieser Erkennung einem anderen vorgeht.
    ///
    /// - Parameter other: andere Erkennung.
    /// - Returns: `true`, wenn diese die bessere ist: Striche vor Bild, sonst die höhere Version. Eine unbekannte,
    ///   also neuere Erkennung geht beiden vor.
    public func outranks(_ other: RecognitionEngine) -> Bool {
        (rank, version) > (other.rank, other.version)
    }

    /// Rang der Erkennung.
    private var rank: Int {
        switch name {
        case "bild": 0
        case "striche": 1
        default: 2
        }
    }
}

/// Weitere Lesarten eines Worts.
public struct RecognizedReading: Codable, Equatable, Sendable {
    /// Wahrscheinlichste Lesart, wie sie im erkannten Text steht; leer, wenn dort nichts an dieser Stelle steht.
    public var word: String
    /// Weitere Lesarten.
    public var others: [String]
    /// Rahmen in Koordinaten der Seite oder Fläche.
    public var frame: PageFrame

    /// Legt die Lesarten eines Worts an.
    ///
    /// - Parameters:
    ///   - word: wahrscheinlichste Lesart oder leer.
    ///   - others: weitere Lesarten.
    ///   - frame: Rahmen.
    public init(word: String, others: [String], frame: PageFrame) {
        self.word = word
        self.others = others
        self.frame = frame
    }

    /// Prüft, ob eine der weiteren Lesarten ein Suchwort enthält.
    ///
    /// - Parameter term: vereinheitlichtes Suchwort.
    /// - Returns: `true`, wenn es vorkommt.
    public func contains(_ term: String) -> Bool {
        others.contains { NoteSearch.normalize($0).contains(term) }
    }
}

/// Inhalt der Datei mit den Lesarten einer Handschrift.
public struct RecognizedReadings: Codable, Equatable, Sendable {
    /// Womit erkannt wurde.
    public var engine: RecognitionEngine
    /// Prüfwert der Handschrift, zu der die Lesarten gehören.
    public var drawingDigest: String
    /// Prüfwert des erkannten Texts, zu dem die Lesarten gehören.
    public var textDigest: String
    /// Wörter mit weiteren Lesarten.
    public var readings: [RecognizedReading]

    /// Legt den Inhalt an.
    ///
    /// - Parameters:
    ///   - engine: Erkennung.
    ///   - drawing: Daten der Handschrift.
    ///   - text: erkannter Text.
    ///   - readings: Wörter mit weiteren Lesarten.
    public init(engine: RecognitionEngine, drawing: Data, text: String, readings: [RecognizedReading]) {
        self.engine = engine
        drawingDigest = RecognizedLayout.digest(drawing)
        textDigest = Self.digest(of: text)
        self.readings = readings
    }

    /// Prüfwert eines Texts.
    ///
    /// - Parameter text: Text.
    /// - Returns: Prüfwert.
    static func digest(of text: String) -> String {
        RecognizedLayout.digest(Data(text.utf8))
    }

    /// Prüft, ob die Datei zum abgelegten Text gehört.
    ///
    /// - Parameter text: abgelegter Text.
    /// - Returns: `false`, wenn eine ältere Version den Text inzwischen selbst neu erkannt hat.
    public func belongs(to text: String) -> Bool {
        textDigest == Self.digest(of: text)
    }
}

/// Setzt ein Ergebnis der Strich-Erkennung zusammen.
public enum StrokeReading {
    /// Zusammengesetztes Ergebnis.
    public struct Result: Equatable, Sendable {
        /// Wahrscheinlichster Text, Zeile für Zeile.
        public var text: String
        /// Zeilen mit der Lage ihrer Wörter.
        public var lines: [RecognizedLine]
        /// Wörter mit weiteren Lesarten.
        public var readings: [RecognizedReading]
        /// `true`, wenn die Lage jedes Worts bekannt ist.
        public var isComplete: Bool
    }

    /// Wörter, deren Lage gebraucht wird, jedes einmal.
    ///
    /// - Parameters:
    ///   - text: wahrscheinlichster Text.
    ///   - alternatives: Text mit allen Lesarten.
    /// - Returns: Wörter des Texts, danach die übrigen Lesarten; einzelne Zeichen nur aus dem Text.
    public static func words(text: String, alternatives: String) -> [String] {
        var seen = Set<String>()
        let main = tokens(text)
        return (main + tokens(alternatives).filter { $0.count > 1 }).filter { seen.insert($0).inserted }
    }

    /// Setzt Text, Lage der Wörter und Lesarten zusammen.
    ///
    /// Verarbeitung: Die Wörter des Texts bekommen in Leserichtung je eine
    /// Fundstelle. Die Erkennung hängt Zeilen manchmal aneinander; beginnt
    /// ein Wort unter dem vorigen, beginnt deshalb auch im Text eine neue
    /// Zeile. Eine weitere Lesart gehört zu dem Wort, das an ihrer Stelle
    /// steht; unterscheidet sie sich für die Suche nicht von ihm, entfällt sie.
    ///
    /// - Parameters:
    ///   - text: wahrscheinlichster Text.
    ///   - alternatives: Text mit allen Lesarten.
    ///   - frames: Fundstellen je Wort (siehe `words`).
    /// - Returns: Ergebnis.
    public static func assemble(text: String, alternatives: String, frames: [String: [PageFrame]]) -> Result {
        var used: [PageFrame] = []
        var lines: [RecognizedLine] = []
        var rows: [[String]] = []
        var isComplete = true
        for line in text.split(whereSeparator: \.isNewline) {
            var row: [String] = [], placed: [RecognizedWord] = []
            for token in tokens(String(line)) {
                let frame = (frames[token] ?? []).sorted { ($0.y, $0.x) < ($1.y, $1.x) }.first { !used.contains($0) }
                if let frame, let previous = placed.last?.frame, frame.y + frame.height / 2 > previous.y + previous.height, frame.x < previous.x {
                    rows.append(row)
                    lines.append(RecognizedLine(source: .handwriting, words: placed))
                    (row, placed) = ([], [])
                }
                row.append(token)
                if let frame {
                    used.append(frame)
                    placed.append(RecognizedWord(text: token, frame: frame))
                } else {
                    isComplete = false
                }
            }
            rows.append(row)
            lines.append(RecognizedLine(source: .handwriting, words: placed))
        }
        lines.removeAll { $0.words.isEmpty }
        let readings = others(alternatives, frames: frames, words: lines.flatMap(\.words))
        let joined = rows.filter { !$0.isEmpty }.map { $0.joined(separator: " ") }.joined(separator: "\n")
        return Result(text: joined, lines: lines, readings: readings, isComplete: isComplete)
    }

    /// Ordnet die weiteren Lesarten den Wörtern zu.
    ///
    /// - Parameters:
    ///   - alternatives: Text mit allen Lesarten.
    ///   - frames: Fundstellen je Wort.
    ///   - words: Wörter des Texts mit ihrer Lage.
    /// - Returns: Wörter mit weiteren Lesarten.
    private static func others(_ alternatives: String, frames: [String: [PageFrame]], words: [RecognizedWord]) -> [RecognizedReading] {
        var result: [RecognizedReading] = []
        for token in self.words(text: "", alternatives: alternatives) {
            let plain = NoteSearch.normalize(token)
            for frame in frames[token] ?? [] {
                let word = words.first { $0.frame == frame }
                guard !NoteSearch.normalize(word?.text ?? "").contains(plain) else {
                    continue
                }
                if let index = result.firstIndex(where: { $0.frame == frame }) {
                    if !result[index].others.contains(where: { NoteSearch.normalize($0) == plain }) {
                        result[index].others.append(token)
                    }
                } else {
                    result.append(RecognizedReading(word: word?.text ?? "", others: [token], frame: frame))
                }
            }
        }
        return result
    }

    /// Zerlegt einen Text an Leerraum.
    ///
    /// - Parameter text: Text.
    /// - Returns: Wörter in Leserichtung.
    private static func tokens(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// Ergänzt Wörter, deren Lage fehlt, aus einer zweiten Erkennung.
    ///
    /// - Parameters:
    ///   - lines: Zeilen mit bekannter Lage.
    ///   - fallback: Zeilen der zweiten Erkennung.
    /// - Returns: `lines` und jene Wörter von `fallback`, an deren Stelle noch keines steht.
    public static func supplement(_ lines: [RecognizedLine], with fallback: [RecognizedLine]) -> [RecognizedLine] {
        let known = lines.flatMap(\.words).map(\.frame.cgRect)
        return lines + fallback.compactMap { line in
            let free = line.words.filter { word in
                let middle = CGPoint(x: word.frame.cgRect.midX, y: word.frame.cgRect.midY)
                return !known.contains { $0.contains(middle) }
            }
            return free.isEmpty ? nil : RecognizedLine(source: line.source, words: free)
        }
    }
}

/// Kleinste Einheit, deren Handschrift erkannt wird.
public enum RecognitionUnit: Equatable, Hashable, Sendable {
    /// Seite einer Notiz.
    case page(note: UUID, page: UUID)
    /// Kachel einer Fläche.
    case tile(board: UUID, tile: TileID)
    /// Knoten einer Mindmap.
    case node(board: UUID, node: UUID)
    /// Notizzettel auf einer Seite.
    case slip(note: UUID, page: UUID, slip: UUID)
}

/// Ergebnis einer Erkennung, bereit zum Ablegen.
public struct RecognitionOutcome: Equatable, Sendable {
    /// Durchsuchbarer Text; leer, wenn nichts erkannt wurde.
    public var text: String
    /// Lage der Wörter; `nil`, wenn sie nicht abgelegt wird (Knoten).
    public var layout: RecognizedLayout?
    /// Lesarten mit dem Vermerk der Erkennung; `nil` = aus dem Bild erkannt.
    public var readings: RecognizedReadings?

    /// Legt ein Ergebnis an.
    ///
    /// - Parameters:
    ///   - text: Text.
    ///   - layout: Lage der Wörter oder `nil`.
    ///   - readings: Lesarten oder `nil`.
    public init(text: String, layout: RecognizedLayout?, readings: RecognizedReadings? = nil) {
        self.text = text
        self.layout = layout
        self.readings = readings
    }
}

public extension LibraryStore {
    /// Dateien einer Einheit.
    ///
    /// - Parameter unit: Einheit.
    /// - Returns: Handschrift, erkannter Text, Lage der Wörter (beim Knoten `nil`) und Lesarten.
    internal func recognitionFiles(_ unit: RecognitionUnit) -> (drawing: URL, text: URL, layout: URL?, readings: URL) {
        switch unit {
        case .page(let note, let page):
            let item = { paths.pageItem($0, note, page) }
            return (item(StoragePaths.drawingFile), item(StoragePaths.textFile), item(StoragePaths.layoutFile), item(StoragePaths.readingsFile))
        case .tile(let board, let tile):
            let item = { paths.tileItem($0, board, tile) }
            return (item(StoragePaths.drawingFile), item(StoragePaths.textFile), item(StoragePaths.layoutFile), item(StoragePaths.readingsFile))
        case .node(let board, let node):
            let item = { paths.mindNode(node, $0, board) }
            return (item(StoragePaths.nodeInkSuffix), item(StoragePaths.nodeTextSuffix), nil, item(StoragePaths.nodeReadingsSuffix))
        case .slip(let note, let page, let slip):
            let item = { paths.slip(slip, $0, note, page) }
            return (
                item(StoragePaths.nodeInkSuffix), item(StoragePaths.nodeTextSuffix), item(StoragePaths.slipLayoutSuffix),
                item(StoragePaths.nodeReadingsSuffix)
            )
        }
    }

    /// Liest die Lesarten einer Einheit.
    ///
    /// - Parameter unit: Einheit.
    /// - Returns: Inhalt der Datei; `nil`, wenn sie fehlt oder sich nicht lesen lässt.
    func loadReadings(_ unit: RecognitionUnit) -> RecognizedReadings? {
        guard let data = try? files.readIfPresent(recognitionFiles(unit).readings) else {
            return nil
        }
        return try? JSONDecoder().decode(RecognizedReadings.self, from: data)
    }

    /// Womit der abgelegte Text einer Einheit erkannt wurde.
    ///
    /// - Parameter unit: Einheit.
    /// - Returns: vermerkte Erkennung, wenn der Vermerk zu Text und Handschrift gehört; sonst die aus dem Bild. `nil` ohne Text.
    /// - Throws: `StorageError.notLoaded`, wenn eine Datei noch nicht geladen ist.
    func recognitionEngine(of unit: RecognitionUnit) throws -> RecognitionEngine? {
        let urls = recognitionFiles(unit)
        guard let text = try files.readIfPresent(urls.text) else {
            return nil
        }
        guard let data = try files.readIfPresent(urls.readings), let note = try? JSONDecoder().decode(RecognizedReadings.self, from: data),
              note.belongs(to: String(decoding: text, as: UTF8.self)),
              let drawing = try files.readIfPresent(urls.drawing), RecognizedLayout.digest(drawing) == note.drawingDigest else {
            return .image
        }
        return note.engine
    }

    /// Legt ein Ergebnis ab, wenn dort kein besseres liegt.
    ///
    /// Verarbeitung: Gehört der abgelegte Text zur jetzigen Handschrift und
    /// stammt er von einer besseren Erkennung, bleibt er stehen – so
    /// überschreibt ein Gerät mit iPadOS 26 nichts, was eines mit iPadOS 27
    /// gelesen hat. Der Text wird zuletzt geschrieben: Erst mit ihm gilt die
    /// Einheit als erkannt.
    ///
    /// - Parameters:
    ///   - outcome: Ergebnis.
    ///   - unit: Einheit.
    /// - Returns: `false`, wenn ein besseres Ergebnis stehen blieb.
    /// - Throws: Fehler des Dateisystems.
    @discardableResult
    func saveRecognition(_ outcome: RecognitionOutcome, for unit: RecognitionUnit) throws -> Bool {
        let urls = recognitionFiles(unit)
        if let known = try recognitionEngine(of: unit), known.outranks(outcome.readings?.engine ?? .image) {
            return false
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        if let layoutURL = urls.layout {
            if let layout = outcome.layout {
                try files.write(try encoder.encode(layout), to: layoutURL)
            } else {
                try files.remove(layoutURL)
            }
        }
        if let readings = outcome.readings {
            try files.write(try encoder.encode(readings), to: urls.readings)
        } else {
            try files.remove(urls.readings)
        }
        try files.write(Data(outcome.text.utf8), to: urls.text)
        return true
    }

    /// Einheiten eines Dokuments, deren Text von einer schlechteren Erkennung stammt.
    ///
    /// - Parameters:
    ///   - note: Notiz, Whiteboard oder Mindmap.
    ///   - engine: Erkennung dieses Geräts.
    /// - Returns: Einheiten mit Handschrift und abgelegtem Text; was gar nicht erkannt ist, holt der gewöhnliche Durchgang.
    /// - Throws: `StorageError.notLoaded`, wenn das Dokument noch nicht geladen ist.
    func unitsToReread(of note: NoteMetadata, with engine: RecognitionEngine) throws -> [RecognitionUnit] {
        let units: [RecognitionUnit]
        if note.kind.isBoard {
            let names = Set(try files.entryNames(in: paths.mindNodes(note.id)))
            let nodes = names.sorted().filter { $0.hasSuffix(StoragePaths.nodeInkSuffix) }
                .compactMap { UUID(uuidString: String($0.dropLast(StoragePaths.nodeInkSuffix.count))) }
            units = try boardTileIDs(note.id).map { .tile(board: note.id, tile: $0) } + nodes.map { .node(board: note.id, node: $0) }
        } else {
            units = try existingPageIDs(of: note).map { .page(note: note.id, page: $0) } + slipUnits(of: note)
        }
        return try units.filter { unit in
            let urls = recognitionFiles(unit)
            guard files.exists(urls.drawing), files.exists(urls.text) else {
                return false
            }
            // Ohne Datei daneben stammt der Text aus dem Bild; nur sonst muss gelesen werden.
            let known = files.exists(urls.readings) ? try recognitionEngine(of: unit) : .image
            return known.map(engine.outranks) ?? false
        }
    }

    /// Lesarten einer Einheit für die Suche.
    ///
    /// - Parameters:
    ///   - unit: Einheit.
    ///   - text: ihr abgelegter Text oder `nil`.
    /// - Returns: Wörter mit weiteren Lesarten; leer, wenn die Datei fehlt oder nicht zum Text gehört.
    internal func searchReadings(_ unit: RecognitionUnit, text: String?) -> [RecognizedReading] {
        guard let text, let note = loadReadings(unit), note.belongs(to: text) else {
            return []
        }
        return note.readings
    }

    /// Ergänzt die Lage der Wörter um ihre weiteren Lesarten.
    ///
    /// - Parameters:
    ///   - layout: Lage der Wörter.
    ///   - unit: Einheit.
    /// - Returns: Lage mit den Lesarten, sofern sie zur selben Handschrift gehören.
    internal func withReadings(_ layout: RecognizedLayout, of unit: RecognitionUnit) -> RecognizedLayout {
        guard !layout.drawingDigest.isEmpty, let note = loadReadings(unit), note.drawingDigest == layout.drawingDigest else {
            return layout
        }
        var result = layout
        var rest = note.readings
        for line in result.lines.indices where result.lines[line].source == .handwriting {
            for word in result.lines[line].words.indices {
                if let index = rest.firstIndex(where: { $0.frame == result.lines[line].words[word].frame }) {
                    result.lines[line].words[word].readings = rest.remove(at: index).others
                }
            }
        }
        if !rest.isEmpty {
            result.lines.append(RecognizedLine(source: .handwriting, words: rest.map { reading in
                var word = RecognizedWord(text: reading.word, frame: reading.frame)
                word.readings = reading.others
                return word
            }))
        }
        return result
    }
}
