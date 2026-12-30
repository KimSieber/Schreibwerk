//
//  AssignmentBookPainter.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.3)
//  Geändert: 18.12.2026 (v0.3.5: Zeichen mit der Kennung des Auftrags, SW-36)
//  Geändert: 29.12.2026 (v0.7: eine Zeile je Auftrag, Wochentage, SW-67, SW-55)
//
//  Zweck: Zeichnet eine Seite der Auftragsliste, die im Notizbuch vor der
//  ersten Seite steht – auf dem Papier des Notizbuchs, die Schrift auf
//  der Lineatur, mit handschriftlichem Charakter und denselben Zeichen
//  wie auf den Seiten. Dieselbe Zeichnung dient dem Blatt im Editor, der
//  Miniatur in der Seitenübersicht und dem PDF-Export.
//
//  Die Seite ist wie jedes Blatt immer hell.
//
//  Abgrenzung: Inhalt, Umbruch und Lage der Zeilen → Kern
//  (AssignmentBook, AssignmentBookLayout). Die Bedienung → AssignmentBookView.
//
//  Abhängigkeiten: UIKit, SchreibwerkKern, AssignmentPainter, PaperPainter,
//  AssignmentListView (Titel eines Auftrags).
//

import SchreibwerkKern
import UIKit

/// Zeichnet Seiten der Auftragsliste.
enum AssignmentBookPainter {
    /// Schriftfarbe: dunkles Tintenblau.
    static let inkColor = UIColor(red: 0.11, green: 0.15, blue: 0.27, alpha: 1)
    /// Farbe der Nebenangaben (Seitenzähler, Überschriften der Spalten).
    static let fadedColor = UIColor(red: 0.36, green: 0.40, blue: 0.50, alpha: 1)
    /// Farbe der Linien zwischen den Spalten.
    static let gridColor = UIColor(red: 0.36, green: 0.40, blue: 0.50, alpha: 0.35)
    /// Deckkraft erledigter Einträge.
    static let doneAlpha: CGFloat = 0.5
    /// Abstand der Schrift über der Linie in Punkt.
    static let lift: CGFloat = 3

    /// Schrift mit handschriftlichem Charakter.
    ///
    /// - Parameters:
    ///   - size: Größe in Punkt.
    ///   - isBold: fette Schrift für Überschriften.
    /// - Returns: Schrift „Noteworthy“; fehlt sie, die kursive Systemschrift.
    static func font(size: CGFloat, isBold: Bool = false) -> UIFont {
        UIFont(name: isBold ? "Noteworthy-Bold" : "Noteworthy-Light", size: size)
            ?? (isBold ? UIFont.boldSystemFont(ofSize: size) : UIFont.italicSystemFont(ofSize: size))
    }

    /// Überschrift eines Abschnitts.
    ///
    /// - Parameter kind: Art der Einträge.
    /// - Returns: „Aufträge“ oder „Delegationen“.
    static func heading(for kind: AssignmentKind) -> String {
        kind == .own ? String(localized: "Aufträge") : String(localized: "Delegationen")
    }

    /// Text eines Eintrags: die Notiz, bei Delegationen Empfänger und Notiz, in einer Zeile.
    ///
    /// - Parameter assignment: Auftrag.
    /// - Returns: Text ohne Zeilenumbrüche.
    static func title(of assignment: Assignment) -> String {
        let note = assignment.note.trimmingCharacters(in: .whitespacesAndNewlines)
        var title = AssignmentListView.title(of: assignment)
        if assignment.kind == .delegation, !note.isEmpty {
            title += " – " + note
        }
        return title.split(whereSeparator: \.isNewline).joined(separator: " ")
    }

    /// Text, den Bedienungshilfen zu einem Eintrag vorlesen.
    ///
    /// - Parameter assignment: Auftrag.
    /// - Returns: Art, Text und ob er erledigt ist.
    static func spokenText(for assignment: Assignment) -> String {
        [
            assignment.kind == .own ? String(localized: "Auftrag") : String(localized: "Delegation"), title(of: assignment),
            assignment.isDone ? String(localized: "Erledigt") : "",
        ]
        .filter { !$0.isEmpty }
        .joined(separator: ", ")
    }

    /// Überschrift einer Spalte.
    ///
    /// - Parameter weekday: Wochentag.
    /// - Returns: „Mo“ bis „So“.
    static func shortName(of weekday: PlanWeekday) -> String {
        switch weekday {
        case .monday: return String(localized: "Mo")
        case .tuesday: return String(localized: "Di")
        case .wednesday: return String(localized: "Mi")
        case .thursday: return String(localized: "Do")
        case .friday: return String(localized: "Fr")
        case .saturday: return String(localized: "Sa")
        case .sunday: return String(localized: "So")
        }
    }

    /// Ausgeschriebener Name eines Wochentags, für Bedienungshilfen und das Menü der Zelle.
    ///
    /// - Parameters:
    ///   - weekday: Wochentag.
    ///   - locale: Sprache.
    /// - Returns: „Montag“ bis „Sonntag“.
    static func name(of weekday: PlanWeekday, locale: Locale = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        // Die Namen des Kalenders beginnen mit Sonntag.
        return calendar.standaloneWeekdaySymbols[(weekday.column + 1) % 7]
    }

    /// Zeichnet eine Listenseite samt Papier in den aktuellen Kontext, in Seitenkoordinaten.
    ///
    /// - Parameters:
    ///   - rows: Zeilen dieser Listenseite.
    ///   - layout: Lage der Zeilen.
    ///   - style: Lineatur des Notizbuchs.
    ///   - pageNumber: Nummer der Listenseite ab 1.
    ///   - pageCount: Anzahl der Listenseiten.
    ///   - context: Grafikkontext, Ursprung oben links; er muss der aktuelle Kontext von UIKit sein.
    static func draw(
        _ rows: [AssignmentBookRow], layout: AssignmentBookLayout, style: PaperStyle, pageNumber: Int, pageCount: Int, in context: CGContext
    ) {
        PaperPainter.draw(in: context, style: style, pageSize: layout.pageSize, scale: 1)
        drawTitle(layout: layout, pageNumber: pageNumber, pageCount: pageCount)
        for (row, line) in zip(rows, AssignmentBook.firstLines(of: rows)) {
            switch row {
            case .heading(let kind):
                drawHeading(heading(for: kind), line: line + 1, layout: layout)
                if row.hasColumns {
                    drawColumnHeadings(line: line, layout: layout)
                }
            case .entry(let entry):
                if row.hasColumns {
                    drawGrid(line: line, layout: layout)
                }
                context.saveGState()
                context.setAlpha(entry.assignment.isDone ? doneAlpha : 1)
                drawEntry(entry.assignment, line: line, layout: layout)
                context.restoreGState()
            case .hint:
                drawHint(line: line, layout: layout)
            }
        }
    }

    /// Zeichnet einen Text einzeilig auf eine Grundlinie; zu langer Text endet mit Auslassungszeichen.
    ///
    /// - Parameters:
    ///   - text: Text.
    ///   - font: Schrift.
    ///   - color: Farbe.
    ///   - x: linker Rand.
    ///   - baseline: Höhe der Grundlinie (Linie des Papiers).
    ///   - maxX: rechter Rand.
    /// - Returns: rechter Rand des gezeichneten Texts.
    @discardableResult
    static func drawLine(_ text: String, font: UIFont, color: UIColor, x: CGFloat, baseline: CGFloat, maxX: CGFloat) -> CGFloat {
        guard maxX > x, !text.isEmpty else {
            return x
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: paragraph]
        let width = min(ceil((text as NSString).size(withAttributes: attributes).width), maxX - x)
        let rect = CGRect(x: x, y: baseline - lift - font.ascender, width: width, height: font.lineHeight)
        (text as NSString).draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: attributes, context: nil)
        return x + width
    }

    /// Zeichnet den Titel der Seite und – bei mehreren Listenseiten – den Seitenzähler.
    ///
    /// - Parameters:
    ///   - layout: Lage der Zeilen.
    ///   - pageNumber: Nummer der Listenseite ab 1.
    ///   - pageCount: Anzahl der Listenseiten.
    private static func drawTitle(layout: AssignmentBookLayout, pageNumber: Int, pageCount: Int) {
        var right = layout.textMaxX(hasColumns: false)
        if pageCount > 1 {
            let counter = "\(pageNumber) / \(pageCount)"
            let font = font(size: 12)
            let width = ceil((counter as NSString).size(withAttributes: [.font: font]).width)
            drawLine(counter, font: font, color: fadedColor, x: right - width, baseline: layout.titleBaseline, maxX: right)
            right -= width + 12
        }
        drawLine(String(localized: "Auftragsliste"), font: font(size: 21, isBold: true), color: inkColor, x: layout.margin, baseline: layout.titleBaseline, maxX: right)
    }

    /// Zeichnet die Überschrift eines Abschnitts, unterstrichen wie von Hand.
    ///
    /// - Parameters:
    ///   - text: Überschrift.
    ///   - line: Schreibzeile der Überschrift.
    ///   - layout: Lage der Zeilen.
    private static func drawHeading(_ text: String, line: Int, layout: AssignmentBookLayout) {
        let baseline = layout.baseline(line)
        let end = drawLine(text, font: font(size: 16, isBold: true), color: inkColor, x: layout.margin, baseline: baseline, maxX: layout.textMaxX(hasColumns: true))
        let underline = UIBezierPath()
        underline.move(to: CGPoint(x: layout.margin, y: baseline + 1.5))
        underline.addQuadCurve(to: CGPoint(x: end + 6, y: baseline + 1), controlPoint: CGPoint(x: (layout.margin + end) / 2, y: baseline + 3))
        underline.lineWidth = 1.2
        underline.lineCapStyle = .round
        inkColor.setStroke()
        underline.stroke()
    }

    /// Zeichnet „Erledigen geplant (Prio)“ und darunter die Wochentage.
    ///
    /// - Parameters:
    ///   - line: obere der beiden Schreibzeilen.
    ///   - layout: Lage der Zeilen.
    private static func drawColumnHeadings(line: Int, layout: AssignmentBookLayout) {
        let first = layout.cell(.monday, line: line), last = layout.cell(.sunday, line: line)
        drawCentered(String(localized: "Erledigen geplant (Prio)"), font: font(size: 10), color: fadedColor, in: first.union(last))
        for weekday in PlanWeekday.allCases {
            drawCentered(shortName(of: weekday), font: font(size: 11.5, isBold: true), color: fadedColor, in: layout.cell(weekday, line: line + 1))
        }
    }

    /// Zeichnet einen Text einzeilig in der Mitte eines Rahmens; seine Grundlinie ist der untere Rand.
    ///
    /// - Parameters:
    ///   - text: Text.
    ///   - font: Schrift.
    ///   - color: Farbe.
    ///   - rect: Rahmen.
    private static func drawCentered(_ text: String, font: UIFont, color: UIColor, in rect: CGRect) {
        let width = ceil((text as NSString).size(withAttributes: [.font: font]).width)
        drawLine(text, font: font, color: color, x: max(rect.midX - width / 2, rect.minX), baseline: rect.maxY, maxX: rect.maxX)
    }

    /// Zeichnet die senkrechten Linien zwischen den Spalten einer Zeile.
    ///
    /// - Parameters:
    ///   - line: Schreibzeile.
    ///   - layout: Lage der Zeilen.
    private static func drawGrid(line: Int, layout: AssignmentBookLayout) {
        let grid = UIBezierPath()
        for weekday in PlanWeekday.allCases {
            let cell = layout.cell(weekday, line: line)
            grid.move(to: CGPoint(x: cell.minX, y: cell.minY))
            grid.addLine(to: CGPoint(x: cell.minX, y: cell.maxY))
        }
        grid.lineWidth = 0.6
        gridColor.setStroke()
        grid.stroke()
    }

    /// Zeichnet einen Eintrag in eine Schreibzeile: Zeichen, Text und bei eigenen Aufträgen die Prioritäten.
    ///
    /// - Parameters:
    ///   - assignment: Auftrag.
    ///   - line: Schreibzeile.
    ///   - layout: Lage der Zeilen.
    private static func drawEntry(_ assignment: Assignment, line: Int, layout: AssignmentBookLayout) {
        let isOwn = assignment.kind == .own
        AssignmentPainter.drawSign(kind: assignment.kind, isDone: assignment.isDone, in: layout.signFrame(line), id: assignment.id)
        drawLine(
            title(of: assignment), font: font(size: 15), color: inkColor, x: layout.textMinX, baseline: layout.baseline(line),
            maxX: layout.textMaxX(hasColumns: isOwn)
        )
        guard isOwn else {
            return
        }
        for weekday in PlanWeekday.allCases {
            if let priority = assignment.weekPlan[weekday] {
                drawCentered(String(priority.rawValue), font: font(size: 15, isBold: true), color: inkColor, in: layout.cell(weekday, line: line))
            }
        }
    }

    /// Zeichnet den Hinweis der leeren Liste über mehrere Schreibzeilen.
    ///
    /// - Parameters:
    ///   - line: erste Schreibzeile.
    ///   - layout: Lage der Zeilen.
    private static func drawHint(line: Int, layout: AssignmentBookLayout) {
        let font = font(size: 15)
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = layout.pitch
        paragraph.maximumLineHeight = layout.pitch
        paragraph.lineBreakMode = .byWordWrapping
        let text = String(localized: "Noch keine Aufträge.") + " "
            + String(localized: "Aufträge entstehen in der Notiz: lange auf die Seite drücken und „Auftrag“ oder „Delegation“ wählen.")
        // Bei fester Zeilenhöhe sitzt die Grundlinie am unteren Rand der Zeile, abzüglich der Unterlänge.
        let top = layout.lineFrame(line).minY + font.descender - lift
        let rect = CGRect(x: layout.margin, y: top, width: layout.textMaxX(hasColumns: false) - layout.margin, height: layout.pitch * 5)
        (text as NSString).draw(
            with: rect, options: [.usesLineFragmentOrigin],
            attributes: [.font: font, .foregroundColor: fadedColor, .paragraphStyle: paragraph], context: nil
        )
    }
}
