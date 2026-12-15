//
//  AssignmentBook.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.3)
//
//  Zweck: Auftragsliste als erste Seite eines Notizbuchs. Die Seite wird
//  aus den Aufträgen der Notiz erzeugt und nicht gespeichert; hier liegen
//  die Regeln dafür, ohne Oberfläche prüfbar:
//  - `AssignmentBook`: Reihenfolge der Zeilen (Abschnitte „Aufträge“ und
//    „Delegationen“; Offene nach Datum, ohne Datum in Seitenfolge;
//    Erledigte darunter) und Umbruch auf mehrere Listenseiten.
//  - `AssignmentBookLayout`: Lage der Zeilen auf dem Papier des
//    Notizbuchs – jede Schreibzeile sitzt auf der Lineatur – und die
//    Tippflächen für Zeichen und Text einer Zeile.
//
//  Abgrenzung: Die Listen mit Filter und Gruppierung (Fenster der
//  Aufträge) → AssignmentList. Das Zeichnen der Seite → App
//  (AssignmentBookPainter).
//
//  Abhängigkeiten: Foundation, CoreGraphics, Assignment, AssignmentList,
//  Paper.
//

import CoreGraphics
import Foundation

/// Zeile der Auftragsliste im Notizbuch.
public enum AssignmentBookRow: Equatable, Sendable {
    /// Überschrift eines Abschnitts.
    case heading(AssignmentKind)
    /// Ein Auftrag oder eine Delegation.
    case entry(AssignmentEntry)
    /// Hinweis, wie man einen Auftrag erfasst; steht allein auf der leeren Liste.
    case hint
}

/// Inhalt der Auftragsliste im Notizbuch.
public enum AssignmentBook {
    /// Einträge einer Art in der Reihenfolge der Liste.
    ///
    /// Verarbeitung: Offene zuerst – nach Datum, ohne Datum danach in
    /// Seitenfolge (`AssignmentList.ordered`). Erledigte darunter, die
    /// zuletzt erledigten zuerst.
    ///
    /// - Parameters:
    ///   - entries: alle Aufträge der Notiz.
    ///   - kind: Art.
    /// - Returns: Einträge der Art in Anzeigereihenfolge.
    public static func ordered(_ entries: [AssignmentEntry], kind: AssignmentKind) -> [AssignmentEntry] {
        let own = entries.filter { $0.assignment.kind == kind }
        let open = AssignmentList.ordered(own.filter { !$0.assignment.isDone })
        let done = AssignmentList.ordered(own.filter { $0.assignment.isDone }).enumerated().sorted { first, second in
            let a = first.element.assignment.completedAt ?? .distantPast
            let b = second.element.assignment.completedAt ?? .distantPast
            return a != b ? a > b : first.offset < second.offset
        }
        return open + done.map(\.element)
    }

    /// Alle Zeilen der Liste.
    ///
    /// - Parameter entries: alle Aufträge der Notiz.
    /// - Returns: je Art mit Einträgen eine Überschrift und ihre Einträge, erst Aufträge, dann
    ///   Delegationen; ohne Einträge allein der Hinweis.
    public static func rows(_ entries: [AssignmentEntry]) -> [AssignmentBookRow] {
        var rows: [AssignmentBookRow] = []
        for kind in [AssignmentKind.own, .delegation] {
            let members = ordered(entries, kind: kind)
            if !members.isEmpty {
                rows.append(.heading(kind))
                rows.append(contentsOf: members.map { .entry($0) })
            }
        }
        return rows.isEmpty ? [.hint] : rows
    }

    /// Verteilt die Zeilen auf Listenseiten.
    ///
    /// Verarbeitung: Jede Seite fasst `rowsPerPage` Zeilen, mindestens
    /// zwei. Eine Überschrift steht nie als letzte Zeile einer Seite; sie
    /// rückt mit ihrem ersten Eintrag auf die nächste.
    ///
    /// - Parameters:
    ///   - entries: alle Aufträge der Notiz.
    ///   - rowsPerPage: Zeilen je Seite.
    /// - Returns: Zeilen je Listenseite; immer mindestens eine Seite.
    public static func pages(_ entries: [AssignmentEntry], rowsPerPage: Int) -> [[AssignmentBookRow]] {
        let capacity = max(rowsPerPage, 2)
        var pages: [[AssignmentBookRow]] = []
        var current: [AssignmentBookRow] = []
        for row in rows(entries) {
            var isFull = current.count >= capacity
            if case .heading = row, current.count == capacity - 1 {
                isFull = true
            }
            if isFull {
                pages.append(current)
                current = []
            }
            current.append(row)
        }
        pages.append(current)
        return pages
    }
}

/// Lage der Auftragsliste auf einer Seite.
public struct AssignmentBookLayout: Equatable, Sendable {
    /// Seitlicher Rand der Liste in Punkt.
    public static let margin: CGFloat = 28
    /// Abstand zwischen Zeichen und Text in Punkt.
    public static let signGap: CGFloat = 12

    /// Größe der Seite in Punkt.
    public let pageSize: CGSize
    /// Abstand zweier Schreibzeilen: der Linienabstand, auf Karos und Punkten zwei Kästchen.
    public let pitch: CGFloat
    /// Höhe, ab der die Schreibzeilen gezählt werden (Kopfbereich des Papiers).
    public let origin: CGFloat

    /// Berechnet die Lage für ein Papier.
    ///
    /// - Parameters:
    ///   - style: Lineatur des Notizbuchs.
    ///   - pageSize: Größe der Seite in Punkt.
    public init(style: PaperStyle, pageSize: CGSize) {
        self.pageSize = pageSize
        switch style {
        case .blank, .lined:
            pitch = PaperRuling.lineSpacing
            origin = PaperRuling.topMargin
        case .squared, .dotted:
            pitch = 2 * PaperRuling.gridSpacing
            origin = 2 * PaperRuling.gridSpacing
        }
    }

    /// Seitlicher Rand der Liste in Punkt.
    public var margin: CGFloat {
        Self.margin
    }

    /// Höhe einer Zeile: zwei Schreibzeilen.
    public var rowHeight: CGFloat {
        2 * pitch
    }

    /// Grundlinie des Seitentitels.
    public var titleBaseline: CGFloat {
        origin + pitch
    }

    /// Zeilen, die auf die Seite passen; mindestens zwei (Überschrift und ein Eintrag).
    public var rowsPerPage: Int {
        let available = pageSize.height - PaperRuling.bottomMargin - (origin + 2 * pitch)
        return max(Int((available / rowHeight).rounded(.down)), 2)
    }

    /// Rahmen einer Zeile über die ganze Breite der Seite.
    ///
    /// - Parameter row: Position der Zeile auf der Seite, ab 0.
    /// - Returns: Rahmen in Seitenkoordinaten.
    public func rowFrame(_ row: Int) -> CGRect {
        CGRect(x: 0, y: origin + 2 * pitch + CGFloat(row) * rowHeight, width: pageSize.width, height: rowHeight)
    }

    /// Grundlinie einer Schreibzeile innerhalb einer Zeile.
    ///
    /// - Parameters:
    ///   - row: Position der Zeile auf der Seite, ab 0.
    ///   - line: `0` = obere Schreibzeile (Notiz bzw. Empfänger), `1` = untere (Datum, Seite, Vermerk).
    /// - Returns: Höhe der Grundlinie; sie liegt auf einer Linie des Papiers.
    public func baseline(row: Int, line: Int) -> CGFloat {
        rowFrame(row).minY + CGFloat(line + 1) * pitch
    }

    /// Rahmen des Zeichens einer Zeile.
    ///
    /// - Parameter row: Position der Zeile auf der Seite, ab 0.
    /// - Returns: Quadrat in der Größe der Zeichen auf den Seiten, senkrecht in der Mitte der Zeile.
    public func signFrame(row: Int) -> CGRect {
        let size = CGFloat(AssignmentLayout.signSize)
        return CGRect(x: margin, y: rowFrame(row).midY - size / 2, width: size, height: size)
    }

    /// Linker Rand des Texts.
    public var textMinX: CGFloat {
        margin + CGFloat(AssignmentLayout.signSize) + Self.signGap
    }

    /// Rechter Rand des Texts.
    public var textMaxX: CGFloat {
        pageSize.width - margin
    }

    /// Tippfläche des Zeichens einer Zeile: vom Blattrand bis zum Text, über die ganze Höhe der Zeile.
    ///
    /// - Parameter row: Position der Zeile auf der Seite, ab 0.
    /// - Returns: Rahmen in Seitenkoordinaten; ein Tipp öffnet das Fenster des Auftrags.
    public func signZone(row: Int) -> CGRect {
        let frame = rowFrame(row)
        return CGRect(x: 0, y: frame.minY, width: textMinX, height: frame.height)
    }

    /// Tippfläche des Texts einer Zeile: vom Text bis zum rechten Blattrand.
    ///
    /// - Parameter row: Position der Zeile auf der Seite, ab 0.
    /// - Returns: Rahmen in Seitenkoordinaten; ein Tipp öffnet die Seite des Auftrags.
    public func textZone(row: Int) -> CGRect {
        let frame = rowFrame(row)
        return CGRect(x: textMinX, y: frame.minY, width: pageSize.width - textMinX, height: frame.height)
    }
}
