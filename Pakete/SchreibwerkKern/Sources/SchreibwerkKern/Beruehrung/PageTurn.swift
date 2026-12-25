//
//  PageTurn.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.3, SW-54)
//
//  Geändert: 25.12.2026 (v0.6.1: das Blättern setzt früher ein, der Rand gilt als erreicht, solange er zu sehen ist, SW-70)
//
//  Zweck: Regeln für das Blättern mit dem Finger: Ein Finger zieht das
//  Blatt über seinen Rand hinaus; beim Loslassen jenseits der Schwelle
//  wird geblättert. Das Blatt muss beim Beginn der Geste schon am Rand
//  liegen – ein Schwung aus der Mitte eines vergrößerten Blatts blättert
//  nicht.
//
//  Seit 0.6.1 (SW-70): „Am Rand“ heißt, dass der Rand des Blatts im Bild
//  liegt – nach leichtem Zoomen liegt das Blatt sonst wenige Punkt daneben
//  und blättert nicht, obwohl der Rand zu sehen ist. Es genügt, dass der
//  Zug überwiegend waagerecht verläuft; ein Daumen zieht im Bogen.
//
//  Abgrenzung: Geste und Anzeige → App (PageCanvasView, AssignmentBookView,
//  PageTurnHint); was vor und nach einer Seite kommt → NoteEditorModel.
//
//  Abhängigkeiten: CoreGraphics.
//

import CoreGraphics

/// Richtung des Blätterns.
public enum PageTurnDirection: Equatable, Sendable {
    /// Zur vorigen Seite: Das Blatt wird nach rechts gezogen.
    case previous
    /// Zur nächsten Seite: Das Blatt wird nach links gezogen.
    case next
}

/// Lage eines Blatts in seinem Ausschnitt, waagerecht.
public struct SheetEdges: Equatable, Sendable {
    /// `true`, wenn der linke Rand des Blatts zu sehen ist und nicht weiter nach rechts gerollt werden kann.
    public let isAtLeft: Bool
    /// `true`, wenn der rechte Rand des Blatts zu sehen ist und nicht weiter nach links gerollt werden kann.
    public let isAtRight: Bool
    /// Abweichung in Punkt, die noch als „am Rand“ gilt.
    public static let tolerance: CGFloat = 2

    /// Bestimmt die Lage.
    ///
    /// - Parameters:
    ///   - offset: waagerechter Versatz des Ausschnitts.
    ///   - lowest: kleinster Versatz ohne Überziehen.
    ///   - highest: größter Versatz ohne Überziehen.
    ///   - margin: Breite des freien Rands neben dem Blatt, wenn es am Ende liegt. Solange das Blatt höchstens so weit
    ///     vom Ende entfernt liegt, ist sein Rand im Bild und gilt als erreicht.
    public init(offset: CGFloat, lowest: CGFloat, highest: CGFloat, margin: CGFloat = 0) {
        let reach = max(Self.tolerance, margin)
        isAtLeft = offset <= lowest + reach
        isAtRight = offset >= max(highest, lowest) - reach
    }
}

/// Regel, ob ein Zug blättert.
public enum PageTurn {
    /// Fingerweg über den Rand in Punkt, ab dem das Loslassen blättert.
    public static let threshold: CGFloat = 90
    /// So viel größer als der senkrechte muss der waagerechte Anteil des Wegs mindestens sein: Er muss überwiegen.
    public static let dominance: CGFloat = 1

    /// Bestimmt, was das Loslassen bewirkt.
    ///
    /// - Parameters:
    ///   - translation: Weg des Fingers seit dem Beginn der Geste.
    ///   - edges: Lage des Blatts beim Beginn der Geste.
    /// - Returns: Richtung oder `nil`, wenn das Blatt zurückfedert.
    public static func direction(translation: CGPoint, edges: SheetEdges) -> PageTurnDirection? {
        guard abs(translation.x) >= threshold, abs(translation.x) >= dominance * abs(translation.y) else {
            return nil
        }
        if translation.x < 0 {
            return edges.isAtRight ? .next : nil
        }
        return edges.isAtLeft ? .previous : nil
    }
}
