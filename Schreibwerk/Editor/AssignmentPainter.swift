//
//  AssignmentPainter.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//
//  Zweck: Zeichnet die Zeichen der Aufträge – eigener Auftrag als rotes
//  „A“ im Kreis, Delegation als blaues „A“ im Quadrat, bei Erledigten
//  ein großer grüner Haken darüber und darunter der Erledigungsvermerk
//  in kleiner grüner Schrift. Zeichenfläche, Vorschau, PDF-Export und die
//  Listen nutzen dieselbe Zeichnung.
//
//  Abgrenzung: Wo die Zeichen stehen, bestimmt `AssignmentLayout` im Kern.
//
//  Abhängigkeiten: UIKit, SwiftUI, SchreibwerkKern.
//

import SchreibwerkKern
import SwiftUI
import UIKit

/// Zeichnet Auftragszeichen in den aktuellen Grafikkontext.
enum AssignmentPainter {
    /// Farbe des eigenen Auftrags.
    static let ownColor = UIColor(red: 0.83, green: 0.16, blue: 0.14, alpha: 1)
    /// Farbe der Delegation.
    static let delegationColor = UIColor(red: 0.10, green: 0.39, blue: 0.84, alpha: 1)
    /// Farbe von Haken und Erledigungsvermerk.
    static let doneColor = UIColor(red: 0.09, green: 0.58, blue: 0.26, alpha: 1)
    /// Platz um das Zeichen, den der Haken überragen darf, als Anteil der Zeichengröße.
    static let overflow: CGFloat = 0.18

    /// Farbe eines Zeichens.
    ///
    /// - Parameter kind: eigener Auftrag oder Delegation.
    /// - Returns: Rot für den eigenen Auftrag, Blau für die Delegation.
    static func color(for kind: AssignmentKind) -> UIColor {
        kind == .own ? ownColor : delegationColor
    }

    /// Umriss eines Zeichens.
    ///
    /// - Parameters:
    ///   - kind: eigener Auftrag (Kreis) oder Delegation (Quadrat).
    ///   - rect: Rahmen des Zeichens.
    /// - Returns: Kreis oder Quadrat mit leicht gerundeten Ecken, um die halbe Linienstärke eingerückt.
    static func outline(for kind: AssignmentKind, in rect: CGRect) -> UIBezierPath {
        let line = lineWidth(for: rect)
        let inner = rect.insetBy(dx: line / 2, dy: line / 2)
        return kind == .own ? UIBezierPath(ovalIn: inner) : UIBezierPath(roundedRect: inner, cornerRadius: rect.width * 0.12)
    }

    /// Linienstärke des Umrisses.
    ///
    /// - Parameter rect: Rahmen des Zeichens.
    /// - Returns: Linienstärke passend zur Größe.
    static func lineWidth(for rect: CGRect) -> CGFloat {
        max(rect.width * 0.075, 1)
    }

    /// Haken über einem erledigten Zeichen.
    ///
    /// - Parameter rect: Rahmen des Zeichens.
    /// - Returns: Linienzug des Hakens; er überragt das Zeichen oben rechts leicht.
    static func checkPath(in rect: CGRect) -> UIBezierPath {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.14, y: rect.minY + rect.height * 0.56))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.42, y: rect.minY + rect.height * 0.86))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * (1 + overflow * 0.6), y: rect.minY - rect.height * overflow * 0.3))
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        return path
    }

    /// Zeichnet ein Zeichen in den aktuellen Kontext.
    ///
    /// - Parameters:
    ///   - kind: eigener Auftrag oder Delegation.
    ///   - isDone: `true` zeichnet den Haken darüber.
    ///   - rect: Rahmen des Zeichens.
    static func drawSign(kind: AssignmentKind, isDone: Bool, in rect: CGRect) {
        let color = color(for: kind)
        let outline = outline(for: kind, in: rect)
        UIColor.white.withAlphaComponent(0.94).setFill()
        outline.fill()
        color.setStroke()
        outline.lineWidth = lineWidth(for: rect)
        outline.stroke()
        let font = UIFont.systemFont(ofSize: rect.height * 0.64, weight: .bold)
        let letter = NSAttributedString(string: "A", attributes: [.font: font, .foregroundColor: color])
        let size = letter.size()
        letter.draw(at: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2))
        guard isDone else {
            return
        }
        let check = checkPath(in: rect)
        UIColor.white.withAlphaComponent(0.9).setStroke()
        check.lineWidth = rect.width * 0.26
        check.stroke()
        doneColor.setStroke()
        check.lineWidth = rect.width * 0.16
        check.stroke()
    }

    /// Schriftmerkmale des Erledigungsvermerks.
    static var noteAttributes: [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        paragraph.minimumLineHeight = AssignmentLayout.noteLineHeight
        paragraph.maximumLineHeight = AssignmentLayout.noteLineHeight
        return [
            .font: UIFont.systemFont(ofSize: AssignmentLayout.noteFontSize, weight: .semibold),
            .foregroundColor: doneColor,
            .paragraphStyle: paragraph
        ]
    }

    /// Zeichnet den Erledigungsvermerk in höchstens zwei Zeilen.
    ///
    /// - Parameters:
    ///   - text: Vermerk.
    ///   - rect: Rahmen unter dem Zeichen.
    static func drawNote(_ text: String, in rect: CGRect) {
        (text as NSString).draw(
            with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: noteAttributes, context: nil
        )
    }

    /// Zeichnet die Aufträge einer Seite an ihre Stellen.
    ///
    /// - Parameters:
    ///   - assignments: Aufträge der Seite.
    ///   - placements: Lage der Zeichen in Seitenkoordinaten.
    static func draw(_ assignments: [Assignment], placements: [AssignmentPlacement]) {
        for placement in placements {
            guard let assignment = assignments.first(where: { $0.id == placement.id }) else {
                continue
            }
            draw(assignment, placement: placement)
        }
    }

    /// Zeichnet einen Auftrag an seine Stelle.
    ///
    /// - Parameters:
    ///   - assignment: Auftrag.
    ///   - placement: Lage von Zeichen und Vermerk.
    static func draw(_ assignment: Assignment, placement: AssignmentPlacement) {
        drawSign(kind: assignment.kind, isDone: assignment.isDone, in: placement.sign.cgRect)
        if let note = placement.note {
            drawNote(assignment.shownCompletionNote, in: note.cgRect)
        }
    }

    /// Fläche, die ein Auftrag beim Zeichnen braucht: Zeichen, Vermerk und der Überstand des Hakens.
    ///
    /// - Parameter placement: Lage von Zeichen und Vermerk.
    /// - Returns: Rahmen in Seitenkoordinaten.
    static func drawnFrame(of placement: AssignmentPlacement) -> CGRect {
        let margin = CGFloat(AssignmentLayout.signSize) * overflow
        return placement.bounds.cgRect.insetBy(dx: -margin, dy: -margin)
    }
}

/// Auftragszeichen für Listen, Knöpfe und Fenster.
struct AssignmentSign: View {
    /// Eigener Auftrag oder Delegation.
    let kind: AssignmentKind
    /// `true` zeichnet den Haken darüber.
    var isDone = false
    /// Durchmesser bzw. Kantenlänge in Punkt.
    var size: CGFloat = 22

    /// Zeichen in der gewünschten Größe mit Platz für den Haken.
    var body: some View {
        let margin = size * AssignmentPainter.overflow
        Canvas { context, _ in
            context.withCGContext { cgContext in
                UIGraphicsPushContext(cgContext)
                AssignmentPainter.drawSign(kind: kind, isDone: isDone, in: CGRect(x: margin, y: margin, width: size, height: size))
                UIGraphicsPopContext()
            }
        }
        .frame(width: size + 2 * margin, height: size + 2 * margin)
        .accessibilityHidden(true)
    }
}
