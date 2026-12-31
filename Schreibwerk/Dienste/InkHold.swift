//
//  InkHold.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1, SW-74)
//
//  Zweck: Gemeinsame Handgriffe zum Zustand „nicht lesbar“: Abgelegte
//  Handschrift, die sich auf diesem Gerät nicht lesen lässt, wird nie
//  überschrieben. Eigene Striche, die deshalb noch nicht in die Ablage
//  dürfen, liegen so lange auf dem Gerät (`HeldInk` im Kern). Hier werden
//  sie aus Zeichnungsdaten gelesen und dorthin geschrieben – für Seite,
//  Kachel, Notizzettel und Knoten gleich.
//
//  Abgrenzung: Wann eine Einheit als nicht lesbar gilt und wann
//  zusammengeführt wird → NoteEditorModel, BoardModel, SlipBoard,
//  MindModel. Das Zusammenführen selbst → DrawingMerger.
//
//  Abhängigkeiten: PencilKit, SchreibwerkKern.
//

import Foundation
import PencilKit
import SchreibwerkKern

/// Zurückgehaltene eigene Striche einer Einheit, deren abgelegte Handschrift nicht lesbar ist.
nonisolated enum InkHold {
    /// Kennung, mit der jede von PencilKit geschriebene Zeichnung beginnt („wrd“).
    static let signature = Data([0x77, 0x72, 0x64])

    /// Liest eine Zeichnung aus Daten der Ablage – streng: Was nicht sicher eine Zeichnung ist, gilt als nicht lesbar.
    ///
    /// PencilKit liest manche fremden Bytes ohne Fehler als leere Zeichnung, etwa eine Datei nur aus
    /// Nullen. Eine Zeichnung ohne Striche gilt deshalb nur dann als gelesen, wenn die Daten mit der
    /// Kennung von PencilKit beginnen; sonst würde beim nächsten Schreiben überschrieben, was dort liegt.
    ///
    /// - Parameter data: Daten aus der Ablage.
    /// - Returns: Zeichnung oder `nil`, wenn sich die Daten nicht lesen lassen – auch bei einer leeren Datei.
    static func drawing(_ data: Data) -> PKDrawing? {
        guard let drawing = try? PKDrawing(data: data) else {
            return nil
        }
        return drawing.strokes.isEmpty && !data.starts(with: signature) ? nil : drawing
    }

    /// Prüft, ob Daten eine Zeichnung sind, die dieses Gerät lesen kann.
    ///
    /// - Parameter data: Daten aus der Ablage.
    /// - Returns: `false`, wenn sie sich nicht lesen lassen – auch bei einer leeren Datei.
    static func isReadable(_ data: Data) -> Bool {
        drawing(data) != nil
    }

    /// Liest die zurückgehaltenen Striche einer Einheit.
    ///
    /// - Parameters:
    ///   - heldInk: Zurückgehaltenes des Geräts; `nil`, wenn die Ablage keines führt.
    ///   - document: Kennung der Notiz oder Fläche.
    ///   - unit: Name der Einheit (`RemovalLedger.unit`).
    /// - Returns: Striche; leer, wenn nichts zurückgehalten ist.
    static func strokes(_ heldInk: HeldInk?, document: UUID, unit: String) -> [PKStroke] {
        guard let data = heldInk?.held(document: document, unit: unit), let drawing = try? PKDrawing(data: data) else {
            return []
        }
        return drawing.strokes
    }

    /// Hält die eigenen Striche einer Einheit auf dem Gerät zurück; ohne Striche wird die Einheit freigegeben.
    ///
    /// - Parameters:
    ///   - strokes: eigene Striche, die noch nicht in der Ablage stehen.
    ///   - heldInk: Zurückgehaltenes des Geräts; `nil`, wenn die Ablage keines führt.
    ///   - document: Kennung der Notiz oder Fläche.
    ///   - unit: Name der Einheit.
    /// - Returns: `true`, wenn die Striche sicher liegen.
    @discardableResult
    static func keep(_ strokes: [PKStroke], _ heldInk: HeldInk?, document: UUID, unit: String) -> Bool {
        guard let heldInk else {
            return strokes.isEmpty
        }
        return heldInk.hold(strokes.isEmpty ? nil : PKDrawing(strokes: strokes).dataRepresentation(), document: document, unit: unit)
    }

    /// Gibt eine Einheit frei: Ihre Striche stehen in der Ablage.
    ///
    /// - Parameters:
    ///   - heldInk: Zurückgehaltenes des Geräts; `nil`, wenn die Ablage keines führt.
    ///   - document: Kennung der Notiz oder Fläche.
    ///   - unit: Name der Einheit.
    static func release(_ heldInk: HeldInk?, document: UUID, unit: String) {
        heldInk?.release(document: document, unit: unit)
    }

    /// Führt zurückgehaltene eigene Striche mit einem lesbaren Stand der Ablage zusammen.
    ///
    /// - Parameters:
    ///   - held: zurückgehaltene Striche.
    ///   - stored: Stand der Ablage.
    ///   - removed: Merkmale der Striche, die dieses Gerät entfernt hat.
    /// - Returns: Stand der Ablage mit den eigenen Strichen obenauf.
    static func merged(_ held: [PKStroke], into stored: PKDrawing, removed: Set<String>) -> PKDrawing {
        held.isEmpty ? stored : DrawingMerger.merge(base: PKDrawing(), local: PKDrawing(strokes: held), remote: stored, removed: removed)
    }
}
