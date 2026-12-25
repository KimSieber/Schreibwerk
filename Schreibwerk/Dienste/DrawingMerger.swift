//
//  DrawingMerger.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Geändert: 13.12.2026 (v0.1.1: Zusammenführen mit gemeinsamem Ausgangsstand)
//  Geändert: 19.12.2026 (v0.4.1: Was dieses Gerät entfernt hat, kommt durch kein Zusammenführen zurück, SW-47)
//  Geändert: 25.12.2026 (v0.6.1: nennt die eigenen Striche jenseits des Ausgangsstands, SW-74)
//
//  Zweck: Führt Stände der Handschrift einer Seite strichweise zusammen.
//  - Zwei Stände (Konfliktkopie eines Cloud-Anbieters): Striche, die beide
//    kennen, erscheinen einmal; Striche, die nur einer kennt, bleiben
//    erhalten.
//  - Drei Stände (geöffnete Notiz, ein anderes Gerät hat gespeichert): Mit
//    dem gemeinsamen Ausgangsstand lässt sich unterscheiden, wer einen
//    Strich hinzugefügt, verschoben oder radiert hat. Eigene Änderungen
//    bleiben immer; fremde kommen hinzu.
//  - In beiden Fällen gilt: Ein Strich, den der Nutzer auf diesem Gerät
//    entfernt hat (zurückgenommen, radiert, über die Auswahl gelöscht),
//    bleibt entfernt, auch wenn ihn der andere Stand noch führt. Welche
//    das sind, vermerkt der Kern je Gerät (`RemovalLedger`); hier werden
//    die Merkmale der Striche gebildet (`key`) und angewandt.
//
//  Abhängigkeiten: PencilKit, UIKit.
//

import Foundation
import PencilKit
import UIKit

/// Strichweises Zusammenführen zweier Zeichnungen.
nonisolated enum DrawingMerger {
    /// Führt zwei Zeichnungen zusammen.
    ///
    /// Ohne gemeinsamen Ausgangsstand bleibt jeder Strich beider Stände –
    /// außer denen, die der Nutzer auf diesem Gerät entfernt hat: Die bringt
    /// auch die Kopie nicht zurück.
    ///
    /// - Parameters:
    ///   - primary: Daten der eigentlichen Zeichnung.
    ///   - other: Daten der Konfliktkopie.
    ///   - removed: Merkmale der Striche, die dieses Gerät entfernt hat.
    /// - Returns: Daten der zusammengeführten Zeichnung oder `nil`, wenn
    ///   sich einer der Stände nicht lesen lässt.
    static func merge(primary: Data, other: Data, removed: Set<String> = []) -> Data? {
        guard let first = InkHold.drawing(primary), let second = InkHold.drawing(other) else {
            return nil
        }
        var known = Set(first.strokes.map(key))
        var merged = first
        merged.strokes.append(contentsOf: second.strokes.filter { known.insert(key($0)).inserted })
        return (dropping(removed, from: merged) ?? merged).dataRepresentation()
    }

    /// Merkmale aller Striche einer Zeichnung.
    ///
    /// - Parameter drawing: Zeichnung.
    /// - Returns: Menge der Merkmale (`key`); gleiche Striche (Duplikate) zählen einmal.
    static func keys(_ drawing: PKDrawing) -> Set<String> {
        Set(drawing.strokes.map(key))
    }

    /// Merkmale einer Liste von Strichen.
    ///
    /// - Parameter strokes: Striche.
    /// - Returns: Menge der Merkmale (`key`).
    static func keys(_ strokes: [PKStroke]) -> Set<String> {
        Set(strokes.map(key))
    }

    /// Nimmt aus einer Zeichnung heraus, was der Nutzer auf diesem Gerät entfernt hat.
    ///
    /// - Parameters:
    ///   - removed: Merkmale der hier entfernten Striche (`RemovalLedger`).
    ///   - drawing: Zeichnung, etwa aus der Ablage gelesen.
    /// - Returns: Zeichnung ohne diese Striche oder `nil`, wenn keiner davon vorkommt.
    static func dropping(_ removed: Set<String>, from drawing: PKDrawing) -> PKDrawing? {
        guard !removed.isEmpty else {
            return nil
        }
        let kept = drawing.strokes.filter { !removed.contains(key($0)) }
        return kept.count == drawing.strokes.count ? nil : PKDrawing(strokes: kept)
    }

    /// Nimmt aus einer Liste von Strichen heraus, was der Nutzer auf diesem Gerät entfernt hat.
    ///
    /// - Parameters:
    ///   - removed: Merkmale der hier entfernten Striche (`RemovalLedger`).
    ///   - strokes: Striche, etwa aus der Ablage gelesen.
    /// - Returns: Striche ohne die entfernten.
    static func dropping(_ removed: Set<String>, from strokes: [PKStroke]) -> [PKStroke] {
        removed.isEmpty ? strokes : strokes.filter { !removed.contains(key($0)) }
    }

    /// Striche des eigenen Stands, die der Ausgangsstand nicht führt oder die hier geändert wurden – was noch nicht in der Ablage steht.
    ///
    /// - Parameters:
    ///   - local: eigener Stand.
    ///   - base: Ausgangsstand (zuletzt gelesen oder selbst gespeichert).
    /// - Returns: eigene neue und geänderte Striche in ihrer Reihenfolge.
    static func own(of local: [PKStroke], beyond base: [PKStroke]) -> [PKStroke] {
        let baseByKey = Dictionary(base.map { (key($0), $0) }, uniquingKeysWith: { first, _ in first })
        return local.filter { !isUnchanged($0, since: baseByKey[key($0)]) }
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

    /// Führt den eigenen Stand einer Zeichnung mit dem eines anderen Geräts zusammen.
    ///
    /// Verarbeitung je Strich:
    /// - Hier neu oder hier geändert (verschoben, umgefärbt): der eigene Strich bleibt.
    /// - Hier radiert: bleibt radiert, auch wenn das andere Gerät ihn noch führt.
    /// - Dort neu: kommt hinzu – es sei denn, der Nutzer hat genau diesen Strich
    ///   auf diesem Gerät entfernt (`removed`). Dann führt ihn der fremde Stand
    ///   nur noch, weil er veraltet ist, und er bleibt entfernt.
    /// - Dort radiert und hier unverändert: verschwindet.
    /// Die Reihenfolge folgt dem fremden Stand; eigene neue Striche liegen obenauf.
    ///
    /// - Parameters:
    ///   - base: gemeinsamer Ausgangsstand (zuletzt gelesen oder selbst gespeichert).
    ///   - local: eigener Stand, ggf. mit noch nicht gespeicherten Strichen.
    ///   - remote: Stand, den das andere Gerät gespeichert hat.
    ///   - removed: Merkmale der Striche, die dieses Gerät entfernt hat.
    /// - Returns: zusammengeführte Zeichnung.
    static func merge(base: PKDrawing, local: PKDrawing, remote: PKDrawing, removed: Set<String> = []) -> PKDrawing {
        let baseByKey = Dictionary(base.strokes.map { (key($0), $0) }, uniquingKeysWith: { first, _ in first })
        let localByKey = Dictionary(local.strokes.map { (key($0), $0) }, uniquingKeysWith: { first, _ in first })
        let remoteKeys = Set(remote.strokes.map(key))
        var strokes: [PKStroke] = []
        for stroke in remote.strokes {
            let strokeKey = key(stroke)
            if let mine = localByKey[strokeKey] {
                strokes.append(isUnchanged(mine, since: baseByKey[strokeKey]) ? stroke : mine)
            } else if baseByKey[strokeKey] == nil, !removed.contains(strokeKey) {
                strokes.append(stroke)
            }
        }
        for stroke in local.strokes where !remoteKeys.contains(key(stroke)) {
            if isUnchanged(stroke, since: baseByKey[key(stroke)]) {
                continue
            }
            strokes.append(stroke)
        }
        return PKDrawing(strokes: strokes)
    }

    /// Prüft, ob ein Strich gegenüber dem Ausgangsstand unverändert ist.
    ///
    /// - Parameters:
    ///   - stroke: Strich im eigenen Stand.
    ///   - original: derselbe Strich im Ausgangsstand oder `nil`, wenn es ihn dort nicht gab.
    /// - Returns: `true`, wenn es den Strich schon gab und Lage und Tinte gleich sind.
    static func isUnchanged(_ stroke: PKStroke, since original: PKStroke?) -> Bool {
        guard let original else {
            return false
        }
        return mark(stroke) == mark(original)
    }

    /// Merkmal eines Strichs samt Lage und Farbe – ändert sich, wenn der Strich verschoben oder umgefärbt wird.
    ///
    /// - Parameter stroke: Strich.
    /// - Returns: Text aus dem Wiedererkennungsmerkmal, der Verschiebung und der Farbe.
    static func mark(_ stroke: PKStroke) -> String {
        let transform = stroke.transform
        let values = [transform.a, transform.b, transform.c, transform.d, transform.tx, transform.ty]
            .map { String(($0 * 100).rounded()) }
            .joined(separator: ",")
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        stroke.ink.color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let color = [red, green, blue, alpha].map { String(($0 * 255).rounded()) }.joined(separator: ",")
        return key(stroke) + "|" + values + "|" + color
    }

    /// Prüft, ob zwei Zeichnungen dieselben Striche in derselben Reihenfolge führen.
    ///
    /// Verglichen werden die Merkmale der Striche, nicht die gespeicherten
    /// Bytes – dieselbe Zeichnung kann verschieden kodiert sein.
    ///
    /// - Parameters:
    ///   - first: eine Zeichnung.
    ///   - second: andere Zeichnung.
    /// - Returns: `true`, wenn beide gleich sind.
    static func isSame(_ first: PKDrawing, _ second: PKDrawing) -> Bool {
        first.strokes.count == second.strokes.count && first.strokes.map(mark) == second.strokes.map(mark)
    }
}
