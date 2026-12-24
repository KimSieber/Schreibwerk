//
//  StrokeReader.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.6, SW-41)
//
//  Zweck: Liest Handschrift aus den Strichen selbst (PencilKit, ab iOS und
//  iPadOS 27): wahrscheinlichster Text, weitere Lesarten für die Suche und
//  die Lage der Wörter; alles läuft auf dem Gerät. Auf älteren Systemen und
//  auf Geräten, deren Erkennung kein Deutsch kennt, bleibt es bei der
//  Erkennung aus dem Bild (`TextRecognizer`).
//
//  Je Zeichnung entsteht ein eigener Erkenner; ihn für eine andere
//  Zeichnung weiterzuverwenden, führt nach Berichten anderer Entwickler
//  zu Fehlern.
//
//  Abgrenzung: Zusammensetzen und Ablegen → Kern (`StrokeReading`,
//  `RecognizedReadings`); wann erkannt wird → `SearchIndexer`.
//
//  Abhängigkeiten: PencilKit, SchreibwerkKern.
//

import PencilKit
import SchreibwerkKern

/// Liest Handschrift aus den Strichen.
nonisolated enum StrokeReader {
    /// Sprachen, in denen erkannt wird; Deutsch muss dabei sein.
    static let languages = ["de", "en"]

    /// Beste Erkennung dieses Geräts.
    static let systemEngine: RecognitionEngine = {
        guard #available(iOS 27.0, *) else {
            return .image
        }
        return engine(languages: Set(PKStrokeRecognizer.supportedLanguages.map(\.minimalIdentifier)), version: PKStrokeRecognizer.recognitionVersion)
    }()

    /// Erkennung, die gilt; Tests können die aus dem Bild erzwingen.
    @TaskLocal static var engine = systemEngine

    /// Wählt die Erkennung nach dem, was das System kann.
    ///
    /// - Parameters:
    ///   - languages: Sprachen der Strich-Erkennung.
    ///   - version: Version der Strich-Erkennung.
    /// - Returns: Strich-Erkennung, wenn sie Deutsch kennt; sonst die aus dem Bild.
    static func engine(languages: Set<String>, version: Int) -> RecognitionEngine {
        languages.contains("de") ? .strokes(version: version) : .image
    }

    /// Liest eine Zeichnung.
    ///
    /// Verarbeitung: Nach dem Text werden alle Wörter und Lesarten einzeln
    /// in der Zeichnung gesucht; das liefert ihre Rahmen (für 60 Wörter
    /// etwa eine Zehntelsekunde).
    ///
    /// - Parameter drawing: Zeichnung.
    /// - Returns: Text, Lage der Wörter und Lesarten; `nil`, wenn das System nichts gelesen hat oder die Erkennung nicht kennt.
    static func read(_ drawing: PKDrawing) async -> StrokeReading.Result? {
        guard #available(iOS 27.0, *), engine != .image else {
            return nil
        }
        let recognizer = PKStrokeRecognizer(preferredLanguages: languages.map { Locale.Language(identifier: $0) })
        await recognizer.updateDrawing(drawing)
        guard let text = await recognizer.recognizedText(), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        let alternatives = await recognizer.indexableContent ?? ""
        var frames: [String: [PageFrame]] = [:]
        for word in StrokeReading.words(text: text, alternatives: alternatives) {
            if Task.isCancelled {
                return nil
            }
            frames[word] = await recognizer.search(word, fullWordsOnly: true).map { found in
                PageFrame(x: found.bounds.minX, y: found.bounds.minY, width: found.bounds.width, height: found.bounds.height)
            }
        }
        return StrokeReading.assemble(text: text, alternatives: alternatives, frames: frames)
    }
}
