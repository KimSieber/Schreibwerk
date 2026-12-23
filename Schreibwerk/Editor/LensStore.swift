//
//  LensStore.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 14.12.2026 (v0.1.6)
//  Geändert: 22.12.2026 (v0.5.2: offene Lupenleiste nach dem Start, SW-56)
//
//  Zweck: Zustand der Lupenleiste für die Oberfläche einer geöffneten
//  Notiz – ein- und ausgeschaltet, Fenster auf der gezeigten Seite,
//  gemerkte Lage je Seite für die Dauer der Sitzung und die zuletzt
//  benutzte Breite des Rahmens je Gerät.
//
//  Abgrenzung: Gerechnet wird im Kern (`Lens`); gezeichnet und bedient
//  wird in `LensFrameView` (Rahmen auf dem Blatt) und `LensStripView`
//  (Schreibstreifen).
//
//  Abhängigkeiten: Foundation, CoreGraphics, Observation, SchreibwerkKern (Lens, Paper).
//

import CoreGraphics
import Foundation
import Observation
import SchreibwerkKern

/// Zustand der Lupenleiste einer geöffneten Notiz.
@Observable
final class LensStore {
    /// Schlüssel in den Einstellungen des Geräts: zuletzt benutzte Breite des Rahmens in Seitenpunkten.
    nonisolated static let widthKey = "lens.frameWidth"
    /// Höhe der Schreibfläche in Punkt.
    static let stripHeight: CGFloat = 220
    /// Höhe der Leiste mit den Knöpfen über der Schreibfläche in Punkt.
    static let barHeight: CGFloat = 44

    /// Seite, auf der die Lupe steht.
    struct PageInfo: Equatable {
        /// Kennung der Seite.
        let id: UUID
        /// Größe der Seite in Punkt.
        let size: CGSize
        /// Lineatur; blank, wenn eine PDF-Seite den Hintergrund bildet.
        let style: PaperStyle
    }

    /// `true`, solange die Lupe eingeschaltet ist.
    private(set) var isOn = false
    /// Rechenwerk für die gezeigte Seite; `nil`, solange die Lupe aus ist oder Seite und Schreibfläche noch nicht bekannt sind.
    private(set) var lens: Lens?
    /// Steigt, wenn das Fenster versetzt wurde und das Blatt ihm folgen soll.
    private(set) var revealVersion = 0
    /// Gezeigte Seite.
    @ObservationIgnored private(set) var page: PageInfo?
    /// Größe der Schreibfläche.
    @ObservationIgnored private(set) var stripSize = CGSize.zero
    /// Lage der Lupe je Seite, für die Dauer der Sitzung.
    @ObservationIgnored private var placements: [UUID: LensPlacement] = [:]
    /// Einstellungen des Geräts.
    @ObservationIgnored private let defaults: UserDefaults
    /// Liefert den sichtbaren Ausschnitt des Blatts in Seitenkoordinaten; dort erscheint der Rahmen beim ersten Einschalten.
    @ObservationIgnored var visibleRect: () -> CGRect? = { nil }

    /// Legt den Zustand an; die Lupe ist aus – außer die App setzt nach dem Start mit offener Lupenleiste fort (SW-56).
    ///
    /// - Parameters:
    ///   - resumed: Lupenleiste, die beim letzten Mal offen war, oder `nil`.
    ///   - defaults: Einstellungen des Geräts.
    init(resumed: ResumeLens? = nil, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let resumed {
            placements[resumed.pageID] = resumed.placement
            isOn = true
        }
    }

    /// Eingeschaltete Lupe mit ihrer Lage zum Merken für den nächsten Start; `nil`, wenn sie aus ist oder noch nicht steht.
    var resumePoint: ResumeLens? {
        guard isOn, let page, let lens else {
            return nil
        }
        return ResumeLens(pageID: page.id, placement: lens.placement)
    }

    /// Zuletzt benutzte Breite des Rahmens oder `nil`, wenn noch keine gewählt wurde.
    var storedWidth: CGFloat? {
        let width = defaults.double(forKey: Self.widthKey)
        return width > 0 ? CGFloat(width) : nil
    }

    // MARK: - Ein und aus

    /// Schaltet die Lupe ein oder aus.
    func toggle() {
        if isOn {
            turnOff()
        } else {
            isOn = true
            rebuild(visible: visibleRect())
        }
    }

    /// Schaltet die Lupe aus; die Lage je Seite bleibt für die Sitzung gemerkt.
    func turnOff() {
        isOn = false
        lens = nil
    }

    /// Übernimmt die gezeigte Seite: nach dem Blättern und nach einer Änderung von Format oder Lineatur.
    ///
    /// - Parameter page: Seite oder `nil`, solange keine geladen ist.
    func show(_ page: PageInfo?) {
        guard page != self.page else {
            return
        }
        self.page = page
        rebuild(visible: nil)
    }

    /// Übernimmt die Größe der Schreibfläche.
    ///
    /// - Parameter size: Größe in Punkt.
    func setStripSize(_ size: CGSize) {
        guard size != stripSize else {
            return
        }
        stripSize = size
        if var current = lens, size.width > 0, size.height > 0 {
            current.setStripSize(size)
            adopt(current, reveal: true)
        } else {
            rebuild(visible: visibleRect())
        }
    }

    /// Stellt das Rechenwerk auf Seite und Schreibfläche.
    ///
    /// Verarbeitung: Auf einer Seite, auf der die Lupe in dieser Sitzung
    /// schon stand, erscheint der Rahmen an der gemerkten Stelle; sonst
    /// oben links im sichtbaren Ausschnitt (nach dem Blättern am Seitenanfang).
    ///
    /// - Parameter visible: sichtbarer Ausschnitt oder `nil` für den Seitenanfang.
    private func rebuild(visible: CGRect?) {
        guard isOn, let page, stripSize.width > 0, stripSize.height > 0 else {
            lens = nil
            return
        }
        lens = Lens(
            pageSize: page.size, ruling: LensRuling.of(page.style), stripSize: stripSize,
            width: lens?.window.width ?? storedWidth, placement: placements[page.id],
            visibleRect: visible ?? CGRect(origin: .zero, size: page.size)
        )
        remember()
        revealVersion += 1
    }

    /// Merkt die Lage der Lupe für die gezeigte Seite.
    private func remember() {
        if let page, let lens {
            placements[page.id] = lens.placement
        }
    }

    /// Übernimmt ein geändertes Rechenwerk.
    ///
    /// - Parameters:
    ///   - changed: neuer Stand.
    ///   - reveal: `true`, wenn das Blatt dem Fenster folgen soll.
    private func adopt(_ changed: Lens, reveal: Bool) {
        guard changed != lens else {
            return
        }
        lens = changed
        remember()
        if reveal {
            revealVersion += 1
        }
    }

    /// Ändert das Rechenwerk, falls die Lupe steht.
    ///
    /// - Parameters:
    ///   - reveal: `true`, wenn das Blatt dem Fenster folgen soll.
    ///   - change: Änderung.
    private func update(reveal: Bool, _ change: (inout Lens) -> Void) {
        guard var current = lens else {
            return
        }
        change(&current)
        adopt(current, reveal: reveal)
    }

    // MARK: - Rahmen auf dem Blatt

    /// Verschiebt den Rahmen von Hand.
    ///
    /// - Parameter origin: gewünschte linke obere Ecke in Seitenkoordinaten.
    func move(to origin: CGPoint) {
        update(reveal: false) { $0.move(to: origin) }
    }

    /// Setzt den Rahmen mit seiner Mitte an eine Stelle; das Blatt bewegt sich dabei nicht (SW-57).
    ///
    /// - Parameter point: Stelle in Seitenkoordinaten.
    func center(at point: CGPoint) {
        update(reveal: false) { $0.center(at: point) }
    }

    /// Ändert die Größe des Rahmens von Hand und merkt sie für das Gerät.
    ///
    /// - Parameter width: gewünschte Breite in Seitenpunkten.
    func resize(toWidth width: CGFloat) {
        update(reveal: false) { $0.resize(toWidth: width) }
        if let lens {
            defaults.set(Double(lens.window.width), forKey: Self.widthKey)
        }
    }

    // MARK: - Knöpfe des Streifens

    /// Versetzt das Fenster ein Stück nach links oder rechts.
    ///
    /// - Parameter direction: `-1` nach links, `1` nach rechts.
    func nudge(_ direction: Int) {
        update(reveal: true) { $0.nudge(direction) }
    }

    /// Beginnt eine neue Zeile.
    func startNewLine() {
        update(reveal: true) { $0.startNewLine() }
    }

    /// Setzt den linken Rand an die linke Kante des Rahmens.
    func setLeftMargin() {
        update(reveal: false) { $0.setLeftMargin() }
    }

    /// Setzt den rechten Rand an die rechte Kante des Rahmens.
    func setRightMargin() {
        update(reveal: false) { $0.setRightMargin() }
    }

    // MARK: - Fließendes Weiterschreiben

    /// Meldet einen abgeschlossenen Strich der gezeigten Seite.
    ///
    /// - Parameter bounds: Rahmen des Strichs in Seitenkoordinaten.
    func noteStroke(bounds: CGRect) {
        update(reveal: false) { $0.noteStroke(bounds: bounds) }
    }

    /// Blendet das Feld zum Weiterschreiben aus.
    func dismissField() {
        update(reveal: false) { $0.dismissField() }
    }

    /// Der Stift hat im Feld angesetzt: Das Fenster rückt vor oder in die nächste Zeile.
    func acceptField() {
        update(reveal: true) { $0.acceptField() }
    }
}
