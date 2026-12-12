//
//  DrawingMerger.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Führt zwei Stände der Handschrift einer Seite strichweise
//  zusammen, wenn ein Cloud-Anbieter eine Konfliktkopie angelegt hat.
//  Striche, die beide Stände kennen, erscheinen einmal; Striche, die nur
//  einer kennt, bleiben erhalten. Ein auf einem Gerät radierter Strich
//  kann dadurch wieder erscheinen – verloren geht aber nichts.
//
//  Abhängigkeiten: PencilKit.
//

import Foundation
import PencilKit

/// Strichweises Zusammenführen zweier Zeichnungen.
nonisolated enum DrawingMerger {
    /// Führt zwei Zeichnungen zusammen.
    ///
    /// - Parameters:
    ///   - primary: Daten der eigentlichen Zeichnung.
    ///   - other: Daten der Konfliktkopie.
    /// - Returns: Daten der zusammengeführten Zeichnung oder `nil`, wenn
    ///   sich einer der Stände nicht lesen lässt.
    static func merge(primary: Data, other: Data) -> Data? {
        guard let first = try? PKDrawing(data: primary), let second = try? PKDrawing(data: other) else {
            return nil
        }
        var known = Set(first.strokes.map(key))
        var merged = first
        merged.strokes.append(contentsOf: second.strokes.filter { known.insert(key($0)).inserted })
        return merged.dataRepresentation()
    }

    /// Merkmal, an dem derselbe Strich in zwei Ständen wiedererkannt wird.
    ///
    /// - Parameter stroke: Strich.
    /// - Returns: Text aus Entstehungszeit (auf Millisekunden), Punktzahl,
    ///   Anfangspunkt (auf Zehntelpunkt) und Tinte.
    static func key(_ stroke: PKStroke) -> String {
        let path = stroke.path
        let start = path.first?.location ?? .zero
        let created = (path.creationDate.timeIntervalSinceReferenceDate * 1000).rounded()
        let x = (start.x * 10).rounded()
        let y = (start.y * 10).rounded()
        return "\(created)|\(path.count)|\(x)|\(y)|\(stroke.ink.inkType.rawValue)"
    }
}
