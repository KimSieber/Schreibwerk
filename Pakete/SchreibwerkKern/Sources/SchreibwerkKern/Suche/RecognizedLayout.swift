//
//  RecognizedLayout.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.3)
//  Geändert: 15.12.2026 (v0.2.5: Fundstelle in einem Knoten der Mindmap)
//
//  Zweck: Lage der erkannten Wörter einer Seite und die Fundstellen
//  einer Suche auf der Seite.
//  - `RecognizedLayout`: Wörter aus der Texterkennung (Handschrift) und
//    aus dem Text der PDF-Seite mit ihren Rahmen in Seitenkoordinaten.
//    Liegt als `rahmen.json` neben dem erkannten Text (`text.txt`).
//    Die Datei nennt, zu welcher Handschrift sie gehört (Größe und
//    Prüfwert); passt sie nicht mehr, gilt die Seite als nicht erkannt.
//  - `SearchMark`: Rahmen einer Fundstelle auf der Seite.
//  - Erweiterung von `NoteSearch`: Fundstellen in den erkannten Wörtern,
//    Fundstellen in einem getippten Text, Lesereihenfolge.
//  - Erweiterung von `LibraryStore`: Lesen und Schreiben der Datei.
//
//  Abgrenzung: Die Suche selbst (welche Notiz passt) arbeitet weiter
//  auf `text.txt`; diese Datei dient nur dem Hervorheben.
//
//  Abhängigkeiten: Foundation, CoreGraphics.
//

import CoreGraphics
import Foundation

/// Herkunft eines erkannten Worts.
public struct RecognizedSource: RawRepresentable, Codable, Equatable, Hashable, Sendable {
    /// Wert in der Datei.
    public let rawValue: String

    /// Legt eine Herkunft aus dem Wert der Datei an; unbekannte Werte bleiben erhalten.
    ///
    /// - Parameter rawValue: Wert in der Datei.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// Handschrift, von der Texterkennung gelesen.
    public static let handwriting = RecognizedSource(rawValue: "ink")
    /// Text der PDF-Seite im Hintergrund.
    public static let pdf = RecognizedSource(rawValue: "pdf")
}

/// Erkanntes Wort mit seinem Rahmen auf der Seite.
public struct RecognizedWord: Codable, Equatable, Sendable {
    /// Text des Worts.
    public var text: String
    /// Rahmen in Seitenkoordinaten.
    public var frame: PageFrame
    /// Weitere Lesarten für die Suche; sie stehen in einer eigenen Datei (`RecognizedReadings`).
    public var readings: [String] = []

    /// Namen der Felder in der Datei.
    private enum CodingKeys: String, CodingKey {
        case text, frame
    }

    /// Legt ein erkanntes Wort an.
    ///
    /// - Parameters:
    ///   - text: Text des Worts.
    ///   - frame: Rahmen in Seitenkoordinaten.
    public init(text: String, frame: PageFrame) {
        self.text = text
        self.frame = frame
    }
}

/// Erkannte Zeile: Wörter gleicher Herkunft in Leserichtung.
public struct RecognizedLine: Codable, Equatable, Sendable {
    /// Herkunft der Zeile.
    public var source: RecognizedSource
    /// Wörter der Zeile.
    public var words: [RecognizedWord]

    /// Legt eine erkannte Zeile an.
    ///
    /// - Parameters:
    ///   - source: Herkunft.
    ///   - words: Wörter in Leserichtung.
    public init(source: RecognizedSource, words: [RecognizedWord]) {
        self.source = source
        self.words = words
    }
}

/// Lage der erkannten Wörter einer Seite.
public struct RecognizedLayout: Codable, Equatable, Sendable {
    /// Größe der Handschriftdatei in Byte, zu der die Rahmen gehören; 0 ohne Handschrift.
    public var drawingSize: Int
    /// Prüfwert der Handschriftdatei, zu der die Rahmen gehören; leer ohne Handschrift.
    public var drawingDigest: String
    /// Erkannte Zeilen.
    public var lines: [RecognizedLine]

    /// Legt die Lage der erkannten Wörter an.
    ///
    /// - Parameters:
    ///   - drawing: Daten der Handschrift, zu der die Rahmen gehören, oder `nil`.
    ///   - lines: erkannte Zeilen.
    public init(drawing: Data?, lines: [RecognizedLine]) {
        drawingSize = drawing?.count ?? 0
        drawingDigest = drawing.map(Self.digest) ?? ""
        self.lines = lines
    }

    /// Prüfwert von Daten (FNV-1a, 64 Bit) als Hexadezimalzahl.
    ///
    /// Dient nur dem Wiedererkennen derselben Handschrift, nicht der Sicherheit.
    ///
    /// - Parameter data: Daten.
    /// - Returns: 16 Hexadezimalziffern.
    public static func digest(_ data: Data) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        data.withUnsafeBytes { bytes in
            for byte in bytes {
                hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01b3
            }
        }
        let digits = String(hash, radix: 16)
        return String(repeating: "0", count: 16 - digits.count) + digits
    }

    /// Prüft, ob die Rahmen zu einer Handschrift gehören.
    ///
    /// - Parameter drawing: Daten der Handschrift, wie sie jetzt vorliegt, oder `nil`.
    /// - Returns: `true`, wenn Größe und Prüfwert übereinstimmen.
    public func matches(drawing: Data?) -> Bool {
        let size = drawing?.count ?? 0
        guard size == drawingSize else {
            return false
        }
        return (drawing.map(Self.digest) ?? "") == drawingDigest
    }
}

/// Rahmen einer Fundstelle auf der Seite.
public struct SearchMark: Equatable, Sendable {
    /// Wo die Fundstelle liegt.
    public enum Origin: Equatable, Sendable {
        /// In der Handschrift.
        case handwriting
        /// Im Text der PDF-Seite.
        case pdf
        /// In einem Textfeld.
        case element(UUID)
        /// In Notiz, Empfänger oder Erledigungsvermerk eines Auftrags; markiert wird das Zeichen.
        case assignment(UUID)
        /// In Text oder erkannter Handschrift eines Knotens der Mindmap; markiert wird der Knoten.
        case node(UUID)
    }

    /// Rahmen in Seitenkoordinaten.
    public let frame: PageFrame
    /// Wo die Fundstelle liegt.
    public let origin: Origin

    /// Legt eine Fundstelle an.
    ///
    /// - Parameters:
    ///   - frame: Rahmen in Seitenkoordinaten.
    ///   - origin: Handschrift, PDF-Text oder Textfeld.
    public init(frame: PageFrame, origin: Origin) {
        self.frame = frame
        self.origin = origin
    }
}

public extension NoteSearch {
    /// Fundstellen der Suchwörter in den erkannten Wörtern einer Seite.
    ///
    /// Ein Wort ist Fundstelle, wenn sein vereinheitlichter Text oder eine
    /// weitere Lesart eines der Suchwörter enthält; markiert wird das ganze Wort.
    ///
    /// - Parameters:
    ///   - queryTerms: vereinheitlichte Suchwörter (siehe `terms`).
    ///   - layout: Lage der erkannten Wörter.
    /// - Returns: Fundstellen in der Reihenfolge der Datei; leer ohne Suchwörter.
    static func marks(for queryTerms: [String], in layout: RecognizedLayout) -> [SearchMark] {
        guard !queryTerms.isEmpty else {
            return []
        }
        var found: [SearchMark] = []
        for line in layout.lines {
            let origin: SearchMark.Origin = line.source == .pdf ? .pdf : .handwriting
            for word in line.words {
                let texts = [normalize(word.text)] + word.readings.map(normalize)
                if queryTerms.contains(where: { term in texts.contains { $0.contains(term) } }) {
                    found.append(SearchMark(frame: word.frame, origin: origin))
                }
            }
        }
        return found
    }

    /// Stellen in einem getippten Text, an denen eines der Suchwörter steht.
    ///
    /// - Parameters:
    ///   - queryTerms: vereinheitlichte Suchwörter (siehe `terms`).
    ///   - text: Text, z. B. eines Textfelds.
    /// - Returns: Bereiche in Leserichtung; überlappende und aneinanderstoßende Bereiche sind zusammengefasst.
    static func ranges(of queryTerms: [String], in text: String) -> [Range<String.Index>] {
        var found: [Range<String.Index>] = []
        for term in queryTerms where !term.isEmpty {
            var start = text.startIndex
            while start < text.endIndex,
                  let range = text.range(
                      of: term, options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], range: start..<text.endIndex
                  ), !range.isEmpty {
                found.append(range)
                start = range.upperBound
            }
        }
        found.sort { $0.lowerBound < $1.lowerBound }
        var merged: [Range<String.Index>] = []
        for range in found {
            if let last = merged.last, range.lowerBound <= last.upperBound {
                merged[merged.count - 1] = last.lowerBound..<max(last.upperBound, range.upperBound)
            } else {
                merged.append(range)
            }
        }
        return merged
    }

    /// Ordnet Fundstellen in Lesereihenfolge: Zeile für Zeile von oben nach unten, in der Zeile von links nach rechts.
    ///
    /// Verarbeitung: Eine Fundstelle gehört zur laufenden Zeile, wenn ihre
    /// Mitte in der Höhe der bisherigen Fundstellen dieser Zeile liegt –
    /// so bleibt auch eine schief geschriebene Zeile zusammen.
    ///
    /// - Parameter marks: Fundstellen in beliebiger Reihenfolge.
    /// - Returns: dieselben Fundstellen in Lesereihenfolge.
    static func ordered(_ marks: [SearchMark]) -> [SearchMark] {
        let byTop = marks.sorted { ($0.frame.y, $0.frame.x) < ($1.frame.y, $1.frame.x) }
        var rows: [[SearchMark]] = []
        var rowBottom = 0.0
        for mark in byTop {
            let middle = mark.frame.y + mark.frame.height / 2
            if !rows.isEmpty, middle <= rowBottom {
                rows[rows.count - 1].append(mark)
                rowBottom = max(rowBottom, mark.frame.y + mark.frame.height)
            } else {
                rows.append([mark])
                rowBottom = mark.frame.y + mark.frame.height
            }
        }
        return rows.flatMap { row in row.sorted { $0.frame.x < $1.frame.x } }
    }
}

public extension LibraryStore {
    /// Liest die Lage der erkannten Wörter einer Seite.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Lage der Wörter mit ihren weiteren Lesarten; `nil`, wenn die Datei fehlt oder sich nicht lesen lässt.
    func loadRecognizedLayout(noteID: UUID, pageID: UUID) -> RecognizedLayout? {
        guard let data = try? files.readIfPresent(paths.pageItem(StoragePaths.layoutFile, noteID, pageID)) else {
            return nil
        }
        return (try? JSONDecoder().decode(RecognizedLayout.self, from: data)).map { withReadings($0, of: .page(note: noteID, page: pageID)) }
    }

    /// Schreibt den erkannten Text einer Seite und die Lage seiner Wörter.
    ///
    /// Die Lage wird zuerst geschrieben: Eine Seite gilt erst als erkannt,
    /// wenn beide Dateien vorliegen. Ein besseres Ergebnis bleibt stehen.
    ///
    /// - Parameters:
    ///   - text: erkannter Text (für die Suche).
    ///   - layout: Lage der erkannten Wörter (für das Hervorheben).
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Throws: Fehler des Dateisystems.
    func saveRecognition(text: String, layout: RecognizedLayout, noteID: UUID, pageID: UUID) throws {
        try saveRecognition(RecognitionOutcome(text: text, layout: layout), for: .page(note: noteID, page: pageID))
    }
}
