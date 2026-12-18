//
//  AssignmentBookPainter.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.3)
//  Geändert: 18.12.2026 (v0.3.5: Zeichen mit der Kennung des Auftrags, SW-36)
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
//  AssignmentListView (Texte für Datum und Überfälligkeit).
//

import SchreibwerkKern
import UIKit

/// Zeichnet Seiten der Auftragsliste.
enum AssignmentBookPainter {
    /// Schriftfarbe: dunkles Tintenblau.
    static let inkColor = UIColor(red: 0.11, green: 0.15, blue: 0.27, alpha: 1)
    /// Farbe der Nebenangaben (Seitennummer, Seitenzähler).
    static let fadedColor = UIColor(red: 0.36, green: 0.40, blue: 0.50, alpha: 1)
    /// Farbe eines überfälligen Datums.
    static let overdueColor = UIColor(red: 0.83, green: 0.16, blue: 0.14, alpha: 1)
    /// Deckkraft erledigter Einträge.
    static let doneAlpha: CGFloat = 0.5
    /// Abstand der Schrift über der Linie in Punkt.
    static let lift: CGFloat = 3

    /// Texte eines Eintrags.
    struct EntryText: Equatable {
        /// Obere Schreibzeile: Notiz, bei Delegationen Empfänger und Notiz.
        let title: String
        /// Datum.
        let date: String
        /// Seitennummer.
        let page: String
        /// Erledigungsvermerk; leer bei offenen Einträgen.
        let remark: String
        /// `true`, wenn der Eintrag offen und sein Datum überschritten ist.
        let isOverdue: Bool
    }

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

    /// Texte eines Eintrags.
    ///
    /// - Parameters:
    ///   - entry: Eintrag.
    ///   - today: heutiger Tag.
    ///   - calendar: Kalender des Nutzers.
    /// - Returns: Titel, Datum, Seite, Vermerk und ob der Eintrag überfällig ist.
    static func text(for entry: AssignmentEntry, today: Date = Date(), calendar: Calendar = .current) -> EntryText {
        let assignment = entry.assignment
        let note = assignment.note.trimmingCharacters(in: .whitespacesAndNewlines)
        var title = AssignmentListView.title(of: assignment)
        if assignment.kind == .delegation, !note.isEmpty {
            title += " – " + note
        }
        return EntryText(
            title: title,
            date: AssignmentListView.dateText(assignment.dueDay, calendar: calendar),
            page: String(localized: "S. \(String(entry.pageNumber))"),
            remark: assignment.isDone ? remark(of: assignment) : "",
            isOverdue: AssignmentListView.isOverdue(assignment, today: today, calendar: calendar)
        )
    }

    /// Vermerk eines erledigten Eintrags.
    ///
    /// - Parameter assignment: erledigter Auftrag.
    /// - Returns: „Erledigt“, mit dem Erledigungsvermerk dahinter, wenn einer eingetragen ist.
    static func remark(of assignment: Assignment) -> String {
        let note = assignment.shownCompletionNote
        return note.isEmpty ? String(localized: "Erledigt") : String(localized: "Erledigt: \(note)")
    }

    /// Text, den Bedienungshilfen zu einem Eintrag vorlesen.
    ///
    /// - Parameter entry: Eintrag.
    /// - Returns: Titel, Datum, Seite und Vermerk in einem Satz.
    static func spokenText(for entry: AssignmentEntry) -> String {
        let text = text(for: entry)
        return [text.title, text.date, String(localized: "Seite \(String(entry.pageNumber))"), text.remark]
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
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
        for (index, row) in rows.enumerated() {
            switch row {
            case .heading(let kind):
                drawHeading(heading(for: kind), row: index, layout: layout)
            case .entry(let entry):
                context.saveGState()
                context.setAlpha(entry.assignment.isDone ? doneAlpha : 1)
                drawEntry(entry, row: index, layout: layout)
                context.restoreGState()
            case .hint:
                drawHint(row: index, layout: layout)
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
        var right = layout.textMaxX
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
    ///   - row: Position der Zeile auf der Seite.
    ///   - layout: Lage der Zeilen.
    private static func drawHeading(_ text: String, row: Int, layout: AssignmentBookLayout) {
        let baseline = layout.baseline(row: row, line: 1)
        let end = drawLine(text, font: font(size: 16, isBold: true), color: inkColor, x: layout.margin, baseline: baseline, maxX: layout.textMaxX)
        let underline = UIBezierPath()
        underline.move(to: CGPoint(x: layout.margin, y: baseline + 1.5))
        underline.addQuadCurve(to: CGPoint(x: end + 6, y: baseline + 1), controlPoint: CGPoint(x: (layout.margin + end) / 2, y: baseline + 3))
        underline.lineWidth = 1.2
        underline.lineCapStyle = .round
        inkColor.setStroke()
        underline.stroke()
    }

    /// Zeichnet einen Eintrag: Zeichen, darüber die Notiz, darunter Datum, Seite und Vermerk.
    ///
    /// - Parameters:
    ///   - entry: Eintrag.
    ///   - row: Position der Zeile auf der Seite.
    ///   - layout: Lage der Zeilen.
    private static func drawEntry(_ entry: AssignmentEntry, row: Int, layout: AssignmentBookLayout) {
        let text = text(for: entry)
        AssignmentPainter.drawSign(kind: entry.assignment.kind, isDone: entry.assignment.isDone, in: layout.signFrame(row: row), id: entry.assignment.id)
        drawLine(text.title, font: font(size: 15), color: inkColor, x: layout.textMinX, baseline: layout.baseline(row: row, line: 0), maxX: layout.textMaxX)
        let detail = font(size: 11.5)
        let baseline = layout.baseline(row: row, line: 1)
        var x = drawLine(text.date, font: detail, color: text.isOverdue ? overdueColor : fadedColor, x: layout.textMinX, baseline: baseline, maxX: layout.textMaxX)
        x = drawLine(text.page, font: detail, color: fadedColor, x: x + 14, baseline: baseline, maxX: layout.textMaxX)
        drawLine(text.remark, font: detail, color: AssignmentPainter.doneColor, x: x + 14, baseline: baseline, maxX: layout.textMaxX)
    }

    /// Zeichnet den Hinweis der leeren Liste über mehrere Schreibzeilen.
    ///
    /// - Parameters:
    ///   - row: Position der Zeile auf der Seite.
    ///   - layout: Lage der Zeilen.
    private static func drawHint(row: Int, layout: AssignmentBookLayout) {
        let font = font(size: 15)
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = layout.pitch
        paragraph.maximumLineHeight = layout.pitch
        paragraph.lineBreakMode = .byWordWrapping
        let text = String(localized: "Noch keine Aufträge.") + " "
            + String(localized: "Aufträge entstehen in der Notiz: lange auf die Seite drücken und „Auftrag“ oder „Delegation“ wählen.")
        // Bei fester Zeilenhöhe sitzt die Grundlinie am unteren Rand der Zeile, abzüglich der Unterlänge.
        let top = layout.baseline(row: row, line: 0) - layout.pitch + font.descender - lift
        let rect = CGRect(x: layout.margin, y: top, width: layout.textMaxX - layout.margin, height: layout.pitch * 5)
        (text as NSString).draw(
            with: rect, options: [.usesLineFragmentOrigin],
            attributes: [.font: font, .foregroundColor: fadedColor, .paragraphStyle: paragraph], context: nil
        )
    }
}
