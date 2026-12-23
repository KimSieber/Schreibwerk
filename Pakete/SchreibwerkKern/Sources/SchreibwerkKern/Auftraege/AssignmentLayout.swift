//
//  AssignmentLayout.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//
//  Zweck: Ordnet die Zeichen der Aufträge am linken Seitenrand an – in
//  festem Abstand zur Blattkante, auf der Höhe der Stelle, an der der
//  Auftrag erfasst wurde. Zeichen auf gleicher Höhe rücken nebeneinander.
//  Unter einem erledigten Auftrag mit Vermerk ist Platz für zwei kleine
//  Textzeilen.
//
//  Abgrenzung: Gezeichnet wird in der App (Zeichenfläche, Vorschau,
//  PDF-Export); hier steht nur die Lage, damit alle drei dieselbe nutzen.
//
//  Abhängigkeiten: Foundation, Assignment, PageMetadata (PageFrame, PageSize).
//

import Foundation

/// Lage eines Auftragszeichens auf der Seite.
public struct AssignmentPlacement: Equatable, Identifiable, Sendable {
    /// Kennung des Auftrags.
    public let id: UUID
    /// Rahmen des Zeichens (Kreis oder Quadrat) in Seitenkoordinaten.
    public let sign: PageFrame
    /// Rahmen des Erledigungsvermerks unter dem Zeichen oder `nil`, wenn keiner gezeigt wird.
    public let note: PageFrame?

    /// Legt die Lage an.
    ///
    /// - Parameters:
    ///   - id: Kennung des Auftrags.
    ///   - sign: Rahmen des Zeichens.
    ///   - note: Rahmen des Vermerks oder `nil`.
    public init(id: UUID, sign: PageFrame, note: PageFrame?) {
        self.id = id
        self.sign = sign
        self.note = note
    }

    /// Fläche, die Zeichen und Vermerk zusammen einnehmen.
    public var bounds: PageFrame {
        guard let note else {
            return sign
        }
        let left = min(sign.x, note.x)
        let top = min(sign.y, note.y)
        let right = max(sign.x + sign.width, note.x + note.width)
        let bottom = max(sign.y + sign.height, note.y + note.height)
        return PageFrame(x: left, y: top, width: right - left, height: bottom - top)
    }
}

/// Anordnung der Auftragszeichen am linken Seitenrand.
public enum AssignmentLayout {
    /// Durchmesser bzw. Kantenlänge des Zeichens in Punkt.
    public static let signSize: Double = 22
    /// Abstand des ersten Zeichens zur linken Blattkante in Punkt.
    public static let edgeInset: Double = 6
    /// Abstand zwischen Zeichen in Punkt.
    public static let gap: Double = 4
    /// Schriftgröße des Erledigungsvermerks in Punkt.
    public static let noteFontSize: Double = 7
    /// Höhe einer Zeile des Erledigungsvermerks in Punkt.
    public static let noteLineHeight: Double = 8.5
    /// Größte Anzahl der Zeilen des Erledigungsvermerks.
    public static let noteLineLimit = 2
    /// Breite des Erledigungsvermerks in Punkt.
    public static let noteWidth: Double = 74

    /// Bestimmt die Lage der Zeichen einer Seite.
    ///
    /// Verarbeitung: Die Aufträge werden von oben nach unten (bei gleicher
    /// Höhe nach Erfassungszeit) gesetzt. Jedes Zeichen kommt in die erste
    /// Spalte von links, in der es weder ein anderes Zeichen noch dessen
    /// Vermerk berührt. Die Höhe wird so begrenzt, dass das Zeichen ganz
    /// auf dem Blatt liegt.
    ///
    /// - Parameters:
    ///   - assignments: Aufträge der Seite.
    ///   - pageSize: Größe der Seite.
    /// - Returns: Lage je Auftrag, von oben nach unten.
    public static func placements(for assignments: [Assignment], pageSize: PageSize) -> [AssignmentPlacement] {
        var placed: [AssignmentPlacement] = []
        for assignment in ordered(assignments) {
            let center = clampedY(assignment.y, pageSize: pageSize)
            var column = 0
            while true {
                let candidate = placement(of: assignment, centerY: center, column: column)
                if !placed.contains(where: { touches($0.bounds, candidate.bounds) }) {
                    placed.append(candidate)
                    break
                }
                column += 1
            }
        }
        return placed
    }

    /// Schrittweite in Punkt, um die die Bedienungshilfen ein Zeichen verschieben.
    public static let nudge: Double = 24

    /// Höhe eines Auftrags, begrenzt auf das Blatt: Das Zeichen liegt ganz darauf (SW-59).
    ///
    /// - Parameters:
    ///   - y: gewünschte Höhe der Mitte des Zeichens in Seitenkoordinaten.
    ///   - pageSize: Größe der Seite.
    /// - Returns: zulässige Höhe.
    public static func clampedY(_ y: Double, pageSize: PageSize) -> Double {
        let half = signSize / 2
        return min(max(y, half), max(pageSize.height - half, half))
    }

    /// Aufträge in der Reihenfolge, in der sie gesetzt werden: von oben nach unten, dann nach Erfassungszeit.
    ///
    /// - Parameter assignments: Aufträge der Seite.
    /// - Returns: sortierte Aufträge.
    public static func ordered(_ assignments: [Assignment]) -> [Assignment] {
        assignments.sorted { first, second in
            if first.y != second.y {
                return first.y < second.y
            }
            if first.createdAt != second.createdAt {
                return first.createdAt < second.createdAt
            }
            return first.id.uuidString < second.id.uuidString
        }
    }

    /// Lage eines Zeichens in einer Spalte.
    ///
    /// - Parameters:
    ///   - assignment: Auftrag.
    ///   - centerY: Höhe der Mitte des Zeichens.
    ///   - column: Spalte, von links gezählt ab 0.
    /// - Returns: Lage von Zeichen und Vermerk.
    static func placement(of assignment: Assignment, centerY: Double, column: Int) -> AssignmentPlacement {
        let x = edgeInset + Double(column) * (signSize + gap)
        let sign = PageFrame(x: x, y: centerY - signSize / 2, width: signSize, height: signSize)
        var note: PageFrame?
        if !assignment.shownCompletionNote.isEmpty {
            note = PageFrame(x: x, y: sign.y + signSize + 1, width: noteWidth, height: Double(noteLineLimit) * noteLineHeight)
        }
        return AssignmentPlacement(id: assignment.id, sign: sign, note: note)
    }

    /// Prüft, ob sich zwei Flächen berühren oder näher kommen als der Abstand zwischen Zeichen.
    ///
    /// - Parameters:
    ///   - first: erste Fläche.
    ///   - second: zweite Fläche.
    /// - Returns: `true`, wenn zwischen den Flächen weniger als `gap` frei bleibt.
    static func touches(_ first: PageFrame, _ second: PageFrame) -> Bool {
        first.x < second.x + second.width + gap && second.x < first.x + first.width + gap
            && first.y < second.y + second.height + gap && second.y < first.y + first.height + gap
    }
}
