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
//  - `AssignmentBookLayout`: Lage auf dem Papier des Notizbuchs – je
//    Auftrag eine Schreibzeile auf der Lineatur (SW-67), rechts sieben
//    Spalten für die Wochentage (SW-55) – und die Tippflächen.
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

    /// Schreibzeilen, die die Zeile einnimmt: eine je Auftrag; die Überschrift trägt darüber die der Spalten.
    public var lineCount: Int {
        switch self {
        case .heading: return 2
        case .entry: return 1
        case .hint: return 5
        }
    }

    /// `true` für einen eigenen Auftrag: Nur er hat Spalten für die Wochentage.
    public var hasColumns: Bool {
        if case .entry(let entry) = self {
            return entry.assignment.kind == .own
        }
        return self == .heading(.own)
    }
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
    /// Eine Überschrift steht nie als letzte Zeile einer Seite; sie rückt mit ihrem ersten Eintrag auf die nächste.
    /// Geht ein Abschnitt über das Seitenende, beginnt die nächste Seite wieder mit seiner Überschrift – sonst fehlten
    /// dort die Wochentage über den Spalten.
    ///
    /// - Parameters:
    ///   - entries: alle Aufträge der Notiz.
    ///   - linesPerPage: Schreibzeilen je Seite; gerechnet wird mit mindestens drei (Überschrift und ein Eintrag).
    /// - Returns: Zeilen je Listenseite; immer mindestens eine Seite.
    public static func pages(_ entries: [AssignmentEntry], linesPerPage: Int) -> [[AssignmentBookRow]] {
        let capacity = max(linesPerPage, 3)
        var pages: [[AssignmentBookRow]] = []
        var current: [AssignmentBookRow] = []
        var used = 0
        for row in rows(entries) {
            var needed = row.lineCount
            if case .heading = row {
                needed += 1
            }
            if used + needed > capacity, !current.isEmpty {
                pages.append(current)
                current = []
                used = 0
                if case .entry(let entry) = row {
                    current = [.heading(entry.assignment.kind)]
                    used = current[0].lineCount
                }
            }
            current.append(row)
            used += row.lineCount
        }
        pages.append(current)
        return pages
    }

    /// Erste Schreibzeile jeder Zeile einer Listenseite.
    ///
    /// - Parameter rows: Zeilen der Listenseite.
    /// - Returns: je Zeile ihre Position auf der Seite in Schreibzeilen, ab 0.
    public static func firstLines(of rows: [AssignmentBookRow]) -> [Int] {
        var next = 0
        return rows.map { row in
            defer { next += row.lineCount }
            return next
        }
    }
}

/// Lage der Auftragsliste auf einer Seite.
public struct AssignmentBookLayout: Equatable, Sendable {
    /// Seitlicher Rand der Liste in Punkt.
    public static let margin: CGFloat = 28
    /// Abstand zwischen Zeichen und Text in Punkt.
    public static let signGap: CGFloat = 12
    /// Rand rechts von den Spalten der Wochentage in Punkt.
    public static let columnEdge: CGFloat = 12
    /// Abstand zwischen Text und Spalten in Punkt.
    public static let columnGap: CGFloat = 6
    /// Größte Breite einer Spalte in Punkt.
    public static let maximumColumnWidth: CGFloat = 30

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

    /// Grundlinie des Seitentitels.
    public var titleBaseline: CGFloat {
        origin + pitch
    }

    /// Schreibzeilen, die auf die Seite passen; mindestens drei (Überschrift und ein Eintrag).
    public var linesPerPage: Int {
        let available = pageSize.height - PaperRuling.bottomMargin - lineFrame(0).minY
        return max(Int((available / pitch).rounded(.down)), 3)
    }

    /// Rahmen einer Schreibzeile über die ganze Breite der Seite; ihr unterer Rand ist die Grundlinie.
    ///
    /// - Parameter line: Position auf der Seite, ab 0.
    /// - Returns: Rahmen in Seitenkoordinaten.
    public func lineFrame(_ line: Int) -> CGRect {
        CGRect(x: 0, y: origin + 2 * pitch + CGFloat(line) * pitch, width: pageSize.width, height: pitch)
    }

    /// Grundlinie einer Schreibzeile; sie liegt auf einer Linie des Papiers.
    ///
    /// - Parameter line: Position auf der Seite, ab 0.
    /// - Returns: Höhe in Seitenkoordinaten.
    public func baseline(_ line: Int) -> CGFloat {
        lineFrame(line).maxY
    }

    /// Rahmen des Zeichens eines Eintrags.
    ///
    /// - Parameter line: Schreibzeile des Eintrags.
    /// - Returns: Quadrat in der Größe der Zeichen auf den Seiten, senkrecht in der Mitte der Zeile.
    public func signFrame(_ line: Int) -> CGRect {
        let size = CGFloat(AssignmentLayout.signSize)
        return CGRect(x: margin, y: lineFrame(line).midY - size / 2, width: size, height: size)
    }

    /// Linker Rand des Texts.
    public var textMinX: CGFloat {
        margin + CGFloat(AssignmentLayout.signSize) + Self.signGap
    }

    /// Breite einer Spalte: so breit wie möglich, solange für den Text die halbe Seite bleibt.
    public var columnWidth: CGFloat {
        let free = pageSize.width / 2 - textMinX - Self.columnGap - Self.columnEdge
        return min(max(free / CGFloat(PlanWeekday.allCases.count), 0), Self.maximumColumnWidth)
    }

    /// Linker Rand der ersten Spalte.
    public var columnsMinX: CGFloat {
        pageSize.width - Self.columnEdge - CGFloat(PlanWeekday.allCases.count) * columnWidth
    }

    /// Rechter Rand des Texts.
    ///
    /// - Parameter hasColumns: `true` für Zeilen mit den Spalten der Wochentage.
    /// - Returns: Lage in Seitenkoordinaten.
    public func textMaxX(hasColumns: Bool) -> CGFloat {
        hasColumns ? columnsMinX - Self.columnGap : pageSize.width - margin
    }

    /// Zelle eines Wochentags; zugleich ihre Tippfläche.
    ///
    /// - Parameters:
    ///   - weekday: Wochentag.
    ///   - line: Schreibzeile.
    /// - Returns: Rahmen in Seitenkoordinaten.
    public func cell(_ weekday: PlanWeekday, line: Int) -> CGRect {
        let frame = lineFrame(line)
        return CGRect(x: columnsMinX + CGFloat(weekday.column) * columnWidth, y: frame.minY, width: columnWidth, height: frame.height)
    }

    /// Tippfläche eines Eintrags: vom linken Blattrand bis zu den Spalten, ohne Spalten bis zum rechten Blattrand.
    ///
    /// - Parameters:
    ///   - line: Schreibzeile des Eintrags.
    ///   - hasColumns: `true` für Zeilen mit den Spalten der Wochentage.
    /// - Returns: Rahmen in Seitenkoordinaten; ein Tipp öffnet das Fenster des Auftrags.
    public func entryZone(line: Int, hasColumns: Bool) -> CGRect {
        let frame = lineFrame(line)
        return CGRect(x: 0, y: frame.minY, width: hasColumns ? columnsMinX : pageSize.width, height: frame.height)
    }
}
