//
//  PageTurnTransition.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-69)
//
//  Zweck: Weicher Übergang beim Blättern mit dem Finger: Die alte Seite
//  schiebt sich in Zugrichtung hinaus, die neue fährt von der anderen
//  Seite ein.
//
//  Verarbeitung: Es bleibt bei einer PencilKit-Fläche; bewegt werden nur
//  Bilder. Beim Loslassen verdeckt ein Bild des jetzigen Zustands die
//  Fläche – darunter federt das Blatt zurück und die neue Seite wird
//  geladen, ohne dass etwas zuckt. Liegt sie bereit, fahren beide Bilder;
//  die Fläche steht dabei schon mit der neuen Seite an ihrem Platz und
//  nimmt Berührungen an. Setzt der Stift währenddessen auf, endet der
//  Übergang sofort, und der Strich steht auf der neuen Seite.
//
//  Abgrenzung: Wann geblättert wird → PageTurn (Kern), PageCanvasView;
//  Speichern und Laden → NoteEditorModel, unverändert.
//
//  Abhängigkeiten: UIKit, SwiftUI (Farbe), WerkDesign, SchreibwerkKern.
//

import SchreibwerkKern
import SwiftUI
import UIKit
import WerkDesign

/// Übergang zwischen zwei Seiten, über der Zeichenfläche.
final class PageTurnTransition {
    /// Dauer der Bewegung in Sekunden.
    static let duration: TimeInterval = 0.28

    /// Breite des Bilds der neuen Seite in Pixel: so breit wie das Blatt in der Ansicht, höchstens aber wie die Ansicht.
    ///
    /// Ein vergrößertes Blatt ist bis zu viermal so breit wie die Ansicht; in voller Auflösung belegte sein Bild
    /// mehrere hundert Megabyte. Für die kurze Fahrt genügt die Auflösung der Ansicht.
    ///
    /// - Parameters:
    ///   - sheetWidth: Breite des Blatts in der Ansicht in Punkt.
    ///   - viewWidth: Breite der Ansicht in Punkt.
    ///   - scale: Pixel je Punkt.
    /// - Returns: Breite in Pixel, mindestens 1.
    static func imageWidth(sheetWidth: CGFloat, viewWidth: CGFloat, scale: CGFloat) -> CGFloat {
        max((min(sheetWidth, viewWidth) * scale).rounded(), 1)
    }

    /// Abschnitt des Übergangs.
    enum Phase: Equatable {
        /// Kein Übergang.
        case idle
        /// Das Bild der alten Seite steht; die neue wird geladen.
        case waiting
        /// Beide Bilder bewegen sich.
        case sliding
    }

    /// Abschnitt des Übergangs.
    private(set) var phase = Phase.idle
    /// Verdeckt die Zeichenfläche, solange der Übergang läuft.
    private let cover = UIView()
    /// Bild der alten Seite.
    private var old: UIView?
    /// Richtung des Blätterns.
    private var direction = PageTurnDirection.next
    /// Laufende Bewegung.
    private var animator: UIViewPropertyAnimator?

    /// Legt den Übergang an.
    init() {
        cover.backgroundColor = UIColor(WerkTheme.background)
        cover.clipsToBounds = true
        cover.isAccessibilityElement = false
        cover.accessibilityElementsHidden = true
    }

    /// Hält das jetzige Bild der Fläche fest; ein noch laufender Übergang endet.
    ///
    /// Bis die neue Seite geladen ist, nimmt die Abdeckung Berührungen an: Ein Strich, der jetzt begänne, gehörte noch
    /// zur alten Seite, die schon gespeichert ist, und ginge verloren.
    ///
    /// - Parameters:
    ///   - direction: Richtung des Blätterns.
    ///   - host: Ansicht mit der Zeichenfläche.
    func begin(_ direction: PageTurnDirection, on host: UIView) {
        end()
        guard let picture = host.snapshotView(afterScreenUpdates: false) else {
            return
        }
        self.direction = direction
        cover.frame = host.bounds
        cover.isUserInteractionEnabled = true
        picture.frame = cover.bounds
        cover.addSubview(picture)
        old = picture
        host.addSubview(cover)
        phase = .waiting
    }

    /// Die neue Seite liegt auf der Fläche: Beide Bilder fahren. Ohne begonnenen Übergang geschieht nichts.
    ///
    /// - Parameters:
    ///   - image: Bild der neuen Seite.
    ///   - frame: Rahmen des Blatts in der Ansicht.
    func slide(to image: UIImage, frame: CGRect) {
        guard phase == .waiting else {
            return
        }
        phase = .sliding
        // Die Fläche darunter zeigt die neue Seite; ab jetzt gehören ihr die Berührungen.
        cover.isUserInteractionEnabled = false
        let sheet = UIImageView(image: image)
        sheet.frame = frame
        cover.addSubview(sheet)
        // Vorwärts schiebt der Finger nach links: Die alte Seite geht nach links, die neue kommt von rechts.
        let way = cover.bounds.width * (direction == .next ? -1 : 1)
        sheet.transform = CGAffineTransform(translationX: -way, y: 0)
        let animator = UIViewPropertyAnimator(duration: Self.duration, curve: .easeOut) { [old] in
            old?.transform = CGAffineTransform(translationX: way, y: 0)
            sheet.transform = .identity
        }
        animator.addCompletion { [weak self] _ in
            self?.end()
        }
        self.animator = animator
        animator.startAnimation()
    }

    /// Beendet den Übergang sofort; die Fläche ist frei.
    func end() {
        guard phase != .idle else {
            return
        }
        phase = .idle
        let running = animator
        animator = nil
        if running?.state == .active {
            running?.stopAnimation(true)
        }
        cover.subviews.forEach { $0.removeFromSuperview() }
        cover.removeFromSuperview()
        old = nil
    }
}
