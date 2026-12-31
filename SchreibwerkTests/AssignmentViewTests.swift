//
//  AssignmentViewTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.5)
//  Geändert: 17.12.2026 (v0.3.2: an den Leseweg von 0.3.2 angepasst)
//
//  Zweck: Prüft die Aufträge in der App – Zustand (anlegen, ändern,
//  erledigen, entfernen, Listen, Empfänger), Eingaben des Fensters,
//  Zeichnung und Ansicht der Zeichen, langer Druck auf der Zeichenfläche,
//  Lage der Stiftpalette, Einbindung in das Modell des Editors (Laden,
//  Abgleich, Vorschau, Export, Suche) und die Ansichten.
//
//  Abhängigkeiten: Testing, Foundation, PencilKit, SwiftUI, UIKit,
//  SchreibwerkKern, Schreibwerk.
//

import Foundation
import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

/// Hilfen für die Tests der Aufträge.
enum AssignmentSupport {
    /// Fester Zeitpunkt.
    ///
    /// - Parameter seconds: Sekunden nach dem Bezugszeitpunkt.
    /// - Returns: Zeitpunkt.
    static func at(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSince1970: 1_767_225_600 + seconds)
    }

    /// Zeichnet in ein Bild mit einem Pixel je Punkt.
    ///
    /// - Parameters:
    ///   - size: Größe des Bilds.
    ///   - draw: Zeichnung im aktuellen Kontext.
    /// - Returns: Bild mit durchsichtigem Grund.
    static func image(size: CGSize, _ draw: () -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in draw() }
    }

    /// Farbe eines Pixels.
    ///
    /// - Parameters:
    ///   - image: Bild mit einem Pixel je Punkt.
    ///   - x: Spalte.
    ///   - y: Zeile von oben.
    /// - Returns: Anteile für Rot, Grün, Blau und Deckkraft zwischen 0 und 1.
    static func pixel(_ image: UIImage, x: Int, y: Int) -> (red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        var bytes = [UInt8](repeating: 0, count: 4)
        guard let cgImage = image.cgImage, let context = CGContext(
            data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return (0, 0, 0, 0)
        }
        context.draw(cgImage, in: CGRect(x: -CGFloat(x), y: CGFloat(y) - CGFloat(cgImage.height) + 1, width: CGFloat(cgImage.width), height: CGFloat(cgImage.height)))
        return (CGFloat(bytes[0]) / 255, CGFloat(bytes[1]) / 255, CGFloat(bytes[2]) / 255, CGFloat(bytes[3]) / 255)
    }

    /// Zählt die Pixel eines Bilds, die eine Bedingung erfüllen.
    ///
    /// - Parameters:
    ///   - image: Bild mit einem Pixel je Punkt.
    ///   - matches: Bedingung an Rot, Grün, Blau und Deckkraft.
    /// - Returns: Anzahl der passenden Pixel.
    static func count(in image: UIImage, where matches: (CGFloat, CGFloat, CGFloat, CGFloat) -> Bool) -> Int {
        guard let cgImage = image.cgImage else {
            return 0
        }
        let width = cgImage.width, height = cgImage.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return 0
        }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        var found = 0
        for index in stride(from: 0, to: bytes.count, by: 4)
        where matches(CGFloat(bytes[index]) / 255, CGFloat(bytes[index + 1]) / 255, CGFloat(bytes[index + 2]) / 255, CGFloat(bytes[index + 3]) / 255) {
            found += 1
        }
        return found
    }

    // Die Zeichen sind gemalt: Fasern unterschiedlicher Deckkraft auf hellem Grund. Erkannt wird deshalb die Farbe,
    // die überwiegt, nicht nur der satte Ton der vollen Deckkraft.

    /// `true` für erkennbares Grün (Haken, Vermerk).
    static let isGreen: (CGFloat, CGFloat, CGFloat, CGFloat) -> Bool = { red, green, blue, alpha in
        alpha > 0.8 && green > red + 0.2 && green > blue + 0.1
    }
    /// `true` für erkennbares Rot (eigener Auftrag).
    static let isRed: (CGFloat, CGFloat, CGFloat, CGFloat) -> Bool = { red, green, blue, alpha in
        alpha > 0.8 && red > green + 0.25 && red > blue + 0.25
    }
    /// `true` für erkennbares Blau (Delegation).
    static let isBlue: (CGFloat, CGFloat, CGFloat, CGFloat) -> Bool = { red, green, blue, alpha in
        alpha > 0.8 && blue > red + 0.25 && blue > green + 0.15
    }
}

@Suite("Aufträge: Zustand")
struct AssignmentBoardTests {
    @Test("Anlegen, Ändern, Erledigen, Wiederöffnen und Entfernen gelten sofort und stehen danach in der Ablage")
    func changes() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        let board = fixture.model.assignments
        let pageID = try #require(fixture.model.currentPageID)
        #expect(board.pageID == pageID && board.items.isEmpty)
        var changedPages: [UUID] = []
        let forward = board.onChange
        board.onChange = { page in
            changedPages.append(page)
            forward(page)
        }
        let version = board.version
        let listVersion = board.listVersion

        let added = try #require(board.add(kind: .own, y: 320))
        #expect(board.items == [added] && board.version == version + 1 && board.listVersion == listVersion + 1)
        #expect(changedPages == [pageID])
        let upper = try #require(board.add(kind: .delegation, y: 100))
        #expect(board.items.map(\.id) == [upper.id, added.id])
        await board.waitForWrites()
        #expect(try fixture.store.loadAssignments(noteID: fixture.note.id, pageID: pageID).map(\.id) == [upper.id, added.id])

        var edited = added
        edited.note = "Bericht schreiben"
        board.save(edited, pageID: pageID)
        let saved = try #require(board.item(added.id))
        #expect(saved.note == "Bericht schreiben" && saved.modifiedAt >= added.modifiedAt)

        board.setDone(saved, pageID: pageID, isDone: true, note: "abgegeben")
        let done = try #require(board.item(added.id))
        #expect(done.isDone && done.completionNote == "abgegeben")
        let before = board.version
        board.setDone(done, pageID: pageID, isDone: true)
        board.setDone(done, pageID: pageID, isDone: true, note: "abgegeben")
        #expect(board.version == before)
        board.setDone(done, pageID: pageID, isDone: true, note: "abgegeben am Montag")
        #expect(board.item(added.id)?.completionNote == "abgegeben am Montag")
        board.setDone(try #require(board.item(added.id)), pageID: pageID, isDone: false)
        let reopened = try #require(board.item(added.id))
        #expect(!reopened.isDone && reopened.completionNote == "abgegeben am Montag")
        board.setDone(reopened, pageID: pageID, isDone: true)
        #expect(board.item(added.id)?.completionNote == "abgegeben am Montag")
        await board.waitForWrites()
        #expect(try fixture.store.loadAssignments(noteID: fixture.note.id, pageID: pageID) == board.items)

        board.remove(upper.id, pageID: pageID)
        #expect(board.items.map(\.id) == [added.id])
        await board.waitForWrites()
        await board.waitForWrites()
        #expect(try fixture.store.loadAssignments(noteID: fixture.note.id, pageID: pageID).map(\.id) == [added.id])
        #expect(board.item(upper.id) == nil)
        await fixture.model.close()
    }

    @Test("Aufträge anderer Seiten, Listen der Notiz, Empfänger und Hervorheben")
    func otherPages() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        await fixture.model.addPage()
        let model = fixture.model
        let board = model.assignments
        let first = model.pageIDs[0], second = model.pageIDs[1]
        #expect(model.currentPageID == second)
        let here = try #require(board.add(kind: .delegation, y: 50))
        var named = here
        named.recipient = " Zoe "
        board.save(named, pageID: second)
        #expect(board.recipients == ["Zoe"])

        var elsewhere = Assignment(kind: .delegation, y: 200, createdAt: AssignmentSupport.at(5), recipient: "anna")
        let version = board.version
        board.save(elsewhere, pageID: first)
        #expect(board.version == version && board.items.count == 1)
        #expect(board.recipients == ["anna", "Zoe"])
        elsewhere.recipient = "Anna"
        board.save(elsewhere, pageID: first)
        #expect(board.recipients == ["Anna", "Zoe"])
        board.save(Assignment(kind: .own, y: 10, createdAt: AssignmentSupport.at(6), recipient: "zählt nicht"), pageID: first)
        #expect(board.recipients == ["Anna", "Zoe"])

        let note = try #require(model.note)
        let entries = await board.entries(of: note)
        #expect(entries.map(\.pageNumber) == [1, 1, 2])
        #expect(entries.last?.assignment.recipient == " Zoe ")
        board.setDone(elsewhere, pageID: first, isDone: true)
        board.remove(entries[0].assignment.id, pageID: first)
        let after = await board.entries(of: note)
        #expect(after.count == 2 && after[0].assignment.isDone)

        await board.loadRecipients()
        #expect(board.recipients == ["Anna", "Zoe"])
        #expect(board.highlightID == nil)
        board.requestHighlight(here.id)
        #expect(board.highlightID == here.id && board.highlightVersion == 1)
        await model.close()
    }

    @Test("Ohne gezeigte Seite wird nichts angelegt; ohne Schreiberlaubnis bleibt die Ablage unberührt; Zurückschreiben holt es nach")
    func limits() async throws {
        let fixture = try EditorFixture()
        let pageID = fixture.note.pageIDs[0]
        let board = AssignmentBoard(noteID: fixture.note.id, service: LibraryService(store: fixture.store))
        #expect(board.add(kind: .own, y: 10) == nil)
        await board.reload()
        board.rewriteItems()
        #expect(board.items.isEmpty)

        var allowed = false
        board.canWrite = { allowed }
        board.adopt(pageID: pageID, items: [])
        let added = try #require(board.add(kind: .own, y: 10))
        await board.waitForWrites()
        #expect(try fixture.store.loadAssignments(noteID: fixture.note.id, pageID: pageID).isEmpty)
        allowed = true
        board.rewriteItems()
        await board.waitForWrites()
        #expect(try fixture.store.loadAssignments(noteID: fixture.note.id, pageID: pageID) == [added])

        var messages: [String] = []
        board.onError = { messages.append($0) }
        board.save(added, pageID: UUID())
        await board.waitForWrites()
        #expect(messages.isEmpty, "eine woanders gelöschte Seite meldet der Abgleich, nicht das Schreiben")
        try FileManager.default.removeItem(at: fixture.store.paths.note(fixture.note.id))
        board.rewriteItems()
        await board.waitForWrites()
        #expect(messages.count == 1)
    }

    @Test("Neu lesen übernimmt Änderungen anderer Geräte, aber nicht mitten in eigenen Änderungen")
    func reload() async throws {
        let fixture = try EditorFixture()
        await fixture.model.open()
        let board = fixture.model.assignments
        let pageID = try #require(fixture.model.currentPageID)
        let foreign = Assignment(kind: .own, y: 40, createdAt: AssignmentSupport.at(3), note: "vom anderen Gerät")
        try fixture.store.saveAssignment(foreign, noteID: fixture.note.id, pageID: pageID)
        let version = board.version
        await board.reload()
        #expect(board.items == [foreign] && board.version == version + 1)
        await board.reload()
        #expect(board.version == version + 1)

        try fixture.store.removeAssignment(foreign.id, noteID: fixture.note.id, pageID: pageID)
        async let pending: Bool = board.reload()
        let mine = try #require(board.add(kind: .own, y: 90))
        _ = await pending
        #expect(board.items.contains(mine))
        await board.reload()
        #expect(board.items == [mine])
        await fixture.model.close()
    }

    @Test("Eingaben des Fensters: nur Geändertes wird übernommen")
    func draft() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        let today = try #require(CalendarDay(year: 2026, month: 12, day: 13).date(in: calendar))
        let own = Assignment(kind: .own, y: 10, createdAt: AssignmentSupport.at(0), note: "Bericht", recipient: "bleibt")
        var draft = AssignmentDraft(own, today: today, calendar: calendar)
        #expect(!draft.hasDueDay && draft.dueDate == today && draft.note == "Bericht" && !draft.isDone)
        #expect(draft.applied(to: own, now: AssignmentSupport.at(9), calendar: calendar) == nil)
        draft.note = "  Bericht  "
        #expect(draft.applied(to: own, now: AssignmentSupport.at(9), calendar: calendar) == nil)

        draft.hasDueDay = true
        draft.dueDate = try #require(CalendarDay(year: 2026, month: 12, day: 24).date(in: calendar))
        draft.note = " Bericht schreiben "
        draft.recipient = "wird bei eigenen Aufträgen nicht übernommen"
        let dated = try #require(draft.applied(to: own, now: AssignmentSupport.at(9), calendar: calendar))
        #expect(dated.dueDay == CalendarDay(year: 2026, month: 12, day: 24) && dated.note == "Bericht schreiben")
        #expect(dated.recipient == "bleibt" && !dated.isDone && dated.modifiedAt == own.modifiedAt)
        #expect(AssignmentDraft(dated, today: today, calendar: calendar).hasDueDay)
        #expect(AssignmentDraft(dated, today: today, calendar: calendar).dueDate == draft.dueDate)

        draft.isDone = true
        draft.completionNote = " abgegeben "
        let done = try #require(draft.applied(to: dated, now: AssignmentSupport.at(20), calendar: calendar))
        #expect(done.completedAt == AssignmentSupport.at(20) && done.completionNote == "abgegeben")
        var again = AssignmentDraft(done, today: today, calendar: calendar)
        #expect(again.isDone && again.completionNote == "abgegeben")
        #expect(again.applied(to: done, now: AssignmentSupport.at(30), calendar: calendar) == nil)
        again.completionNote = "abgegeben am Montag"
        let renoted = try #require(again.applied(to: done, now: AssignmentSupport.at(30), calendar: calendar))
        #expect(renoted.completedAt == AssignmentSupport.at(20) && renoted.completionNote == "abgegeben am Montag")
        again.isDone = false
        again.hasDueDay = false
        let reopened = try #require(again.applied(to: renoted, now: AssignmentSupport.at(40), calendar: calendar))
        #expect(!reopened.isDone && reopened.dueDay == nil && reopened.completionNote == "abgegeben am Montag")

        let delegation = Assignment(kind: .delegation, y: 10, createdAt: AssignmentSupport.at(0))
        var named = AssignmentDraft(delegation, today: today, calendar: calendar)
        named.recipient = " Frau Maier "
        #expect(named.applied(to: delegation, calendar: calendar)?.recipient == "Frau Maier")
    }
}

@Suite("Aufträge: Zeichen")
struct AssignmentSignTests {
    @Test("Eigener Auftrag: rotes A im Kreis; Delegation: blaues A im Quadrat; erledigt: grüner Haken darüber")
    func painter() {
        let rect = CGRect(x: 10, y: 10, width: 44, height: 44)
        let size = CGSize(width: 64, height: 64)
        let own = AssignmentSupport.image(size: size) { AssignmentPainter.drawSign(kind: .own, isDone: false, in: rect) }
        let delegation = AssignmentSupport.image(size: size) { AssignmentPainter.drawSign(kind: .delegation, isDone: false, in: rect) }
        let done = AssignmentSupport.image(size: size) { AssignmentPainter.drawSign(kind: .own, isDone: true, in: rect) }
        #expect(AssignmentSupport.count(in: own, where: AssignmentSupport.isRed) > 150)
        #expect(AssignmentSupport.count(in: own, where: AssignmentSupport.isBlue) == 0)
        #expect(AssignmentSupport.count(in: own, where: AssignmentSupport.isGreen) == 0)
        #expect(AssignmentSupport.count(in: delegation, where: AssignmentSupport.isBlue) > 150)
        #expect(AssignmentSupport.count(in: delegation, where: AssignmentSupport.isRed) == 0)
        #expect(AssignmentSupport.count(in: done, where: AssignmentSupport.isGreen) > 120)
        #expect(AssignmentSupport.pixel(own, x: 12, y: 12).alpha < 0.1, "die Ecke des Kreises bleibt frei")
        #expect(AssignmentSupport.pixel(delegation, x: 14, y: 14).alpha > 0.8, "die Ecke des Quadrats ist gefüllt")
        #expect(AssignmentSupport.pixel(own, x: 2, y: 2).alpha == 0)

        #expect(AssignmentPainter.color(for: .own) == AssignmentPainter.ownColor)
        #expect(AssignmentPainter.color(for: .delegation) == AssignmentPainter.delegationColor)
        #expect(AssignmentPainter.lineWidth(for: CGRect(x: 0, y: 0, width: 4, height: 4)) == 1)
        let check = AssignmentPainter.checkPath(in: rect).bounds
        #expect(check.maxX > rect.maxX && check.minY < rect.minY, "der Haken überragt das Zeichen")
    }

    @Test("Zeichen samt Erledigungsvermerk an ihren Stellen; Aufträge ohne Lage werden übergangen")
    func placements() {
        let page = PageSize(width: 300, height: 200)
        var done = Assignment(kind: .delegation, y: 60, createdAt: AssignmentSupport.at(0))
        done.complete(note: "geliefert und geprüft, Rechnung folgt nächste Woche", now: AssignmentSupport.at(5))
        let open = Assignment(kind: .own, y: 150, createdAt: AssignmentSupport.at(1))
        let all = [done, open]
        let placed = AssignmentLayout.placements(for: all, pageSize: page)
        let image = AssignmentSupport.image(size: page.cgSize) {
            AssignmentPainter.draw(all + [Assignment(kind: .own, y: 5, createdAt: AssignmentSupport.at(2))], placements: placed)
            AssignmentPainter.draw([open], placements: placed)
        }
        let noteFrame = try? #require(placed[0].note).cgRect
        let greenInNote = AssignmentSupport.count(in: image) { red, green, blue, alpha in
            AssignmentSupport.isGreen(red, green, blue, alpha)
        }
        #expect(greenInNote > 60)
        #expect(noteFrame != nil)
        #expect(AssignmentSupport.count(in: image, where: AssignmentSupport.isRed) > 40)
        #expect(AssignmentSupport.count(in: image, where: AssignmentSupport.isBlue) > 40)
        #expect(AssignmentSupport.pixel(image, x: 200, y: 100).alpha == 0)
        let drawn = AssignmentPainter.drawnFrame(of: placed[0])
        #expect(drawn.contains(placed[0].bounds.cgRect) && drawn.minX < placed[0].bounds.cgRect.minX)
        #expect(AssignmentPainter.noteAttributes[.font] != nil)
        Support.render(AssignmentSign(kind: .own, isDone: true, size: 30), size: CGSize(width: 80, height: 80))
    }

    @Test("Ansicht der Zeichen: zeigt, trifft, meldet Tipps, hebt hervor")
    func marksView() throws {
        let view = AssignmentMarksView(frame: CGRect(x: 0, y: 0, width: 595, height: 842))
        let window = Support.host(view, size: CGSize(width: 595, height: 842))
        var done = Assignment(kind: .delegation, y: 400, createdAt: AssignmentSupport.at(1), note: "Angebot", recipient: "Frau Maier")
        done.complete(note: "geliefert", now: AssignmentSupport.at(4))
        let open = Assignment(kind: .own, y: 100, createdAt: AssignmentSupport.at(0))
        view.show([done, open], pageSize: CGSize(width: 595, height: 842))
        #expect(view.signViews.map(\.assignment.id) == [open.id, done.id])
        #expect(view.signViews.map(\.accessibilityIdentifier) == ["assignment.sign.1", "assignment.sign.2"])
        #expect(view.signViews[0].accessibilityLabel == "Auftrag" && view.signViews[0].accessibilityValue == "Offen")
        #expect(view.signViews[1].accessibilityLabel == "Delegation")
        #expect(view.signViews[1].accessibilityValue == "Erledigt, Frau Maier, Angebot, geliefert")
        #expect(view.signViews[1].frame.height > view.signViews[0].frame.height)
        let named = view.signViews[1].accessibilityFrame
        #expect(abs(named.width - 22) < 0.5 && abs(named.height - 22) < 0.5, "Bedienungshilfen treffen das Zeichen, nicht den Vermerk")
        view.signViews[1].accessibilityFrame = .zero
        #expect(abs(view.signViews[1].accessibilityFrame.width - 22) < 0.5)
        #expect(view.frame(of: open.id) == CGRect(x: 6, y: 89, width: 22, height: 22))
        #expect(view.frame(of: UUID()) == nil)

        #expect(view.assignmentID(at: CGPoint(x: 17, y: 100)) == open.id)
        #expect(view.assignmentID(at: CGPoint(x: 2, y: 84)) == open.id, "der Rand um das Zeichen zählt mit")
        #expect(view.assignmentID(at: CGPoint(x: 60, y: 100)) == nil)
        #expect(view.assignmentID(at: CGPoint(x: 17, y: 250)) == nil)
        let near = Assignment(kind: .own, y: 124, createdAt: AssignmentSupport.at(2))
        view.show([open, near], pageSize: CGSize(width: 595, height: 842))
        let upper = try #require(view.frame(of: open.id)), lower = try #require(view.frame(of: near.id))
        // Das zweite Zeichen weicht in die nächste Spalte aus; die Ränder beider Zeichen überlappen.
        let inset = AssignmentMarksView.touchInset
        let shared = upper.insetBy(dx: -inset, dy: -inset).intersection(lower.insetBy(dx: -inset, dy: -inset))
        #expect(!shared.isEmpty && shared.width > 4 && shared.height > 4, "es gibt Orte in Reichweite beider Zeichen")
        let above = CGPoint(x: shared.midX - 1, y: shared.midY - 1), below = CGPoint(x: shared.midX + 1, y: shared.midY + 1)
        #expect(view.assignmentID(at: above) == open.id, "in Reichweite zweier Zeichen zählt das nähere")
        #expect(view.assignmentID(at: below) == near.id)
        view.show([done, open], pageSize: CGSize(width: 595, height: 842))
        // Der Stift schreibt auf dem Zeichen wie auf freiem Papier: Die Ansicht nimmt keine Berührung an, nur Finger erreichen die Gesten (SW-58).
        #expect(!view.isUserInteractionEnabled)
        #expect(view.tapRecognizer.allowedTouchTypes == [0] && view.moveRecognizer.allowedTouchTypes == [0])
        #expect(view.grab(at: CGPoint(x: 17, y: 400)) && !view.grab(at: CGPoint(x: 300, y: 400)))
        view.isHidden = true
        #expect(!view.grab(at: CGPoint(x: 17, y: 400)))
        view.isHidden = false

        /// Merkt die gemeldeten Tipps.
        final class Taps: AssignmentMarksViewDelegate {
            /// Kennungen der angetippten Aufträge.
            var ids: [UUID] = []
            /// Merkt den gemeldeten Tipp auf ein Zeichen.
            func assignmentMarks(_ view: AssignmentMarksView, didTap id: UUID) {
                ids.append(id)
            }
            /// Gemeldete neue Höhen.
            var moves: [(id: UUID, y: Double)] = []
            /// Merkt die gemeldete neue Höhe eines Zeichens.
            func assignmentMarks(_ view: AssignmentMarksView, didMove id: UUID, to y: Double) {
                moves.append((id, y))
            }
        }
        let taps = Taps()
        view.delegate = taps
        view.tap(at: CGPoint(x: 17, y: 400))
        view.tap(at: CGPoint(x: 300, y: 400))
        #expect(taps.ids == [done.id])

        // Ziehen mit dem Finger (SW-59): nur senkrecht, auf dem Blatt, gemeldet beim Loslassen.
        #expect(view.grab(at: CGPoint(x: 17, y: 400)))
        let sign = try #require(view.signViews.first { $0.assignment.id == done.id })
        let start = Double(try #require(view.frame(of: done.id)).midY)
        view.move(by: 60, state: .began)
        #expect(view.moving?.id == done.id && abs(sign.transform.ty - 60) < 0.01 && sign.transform.tx == 0)
        view.move(by: 5000, state: .changed)
        #expect(abs(Double(sign.transform.ty) - (831 - start)) < 0.01, "das Zeichen bleibt auf dem Blatt")
        view.move(by: 80, state: .ended)
        #expect(taps.moves.count == 1 && taps.moves[0].id == done.id && abs(taps.moves[0].y - (start + 80)) < 0.01 && view.moving == nil)
        view.show([done, open], pageSize: CGSize(width: 595, height: 842))
        _ = view.grab(at: CGPoint(x: 17, y: 400))
        view.move(by: 40, state: .began)
        view.cancelMove()
        #expect(view.moving == nil && view.signViews.allSatisfy { $0.transform == .identity }, "abgebrochen kehrt es zurück")
        view.cancelMove()
        view.move(by: 0.2, state: .began)
        view.move(by: 0.2, state: .ended)
        #expect(taps.moves.count == 1, "ohne Weg keine Änderung")
        _ = view.grab(at: CGPoint(x: 300, y: 400))
        view.move(by: 40, state: .began)
        #expect(view.moving == nil)
        // Bedienungshilfen: auslösen öffnet das Fenster, zwei Aktionen verschieben um einen Schritt.
        let first = try #require(view.signViews.first { $0.assignment.id == done.id })
        #expect(first.accessibilityActivate() && taps.ids == [done.id, done.id])
        let actions = try #require(first.accessibilityCustomActions)
        #expect(actions.map(\.name) == ["Nach oben verschieben", "Nach unten verschieben"].map { NSLocalizedString($0, comment: "") })
        #expect(actions[0].actionHandler?(actions[0]) == true && actions[1].actionHandler?(actions[1]) == true)
        #expect(taps.moves.count == 3 && taps.moves[1].y < start && taps.moves[2].y > start)
        let lone = AssignmentSignView(assignment: open, placement: first.placement, index: 1)
        #expect(!lone.accessibilityActivate() && lone.accessibilityCustomActions?.contains { $0.actionHandler?($0) == true } == false)
        // Tippt oder zieht ein Finger ein Zeichen, gibt die Fläche die Berührung ab.
        var takeovers = 0
        view.onTakeOver = { takeovers += 1 }
        #expect(view.gestureRecognizerShouldBegin(view.moveRecognizer) && view.gestureRecognizerShouldBegin(view.tapRecognizer) && takeovers == 2)
        #expect(view.gestureRecognizerShouldBegin(UIPanGestureRecognizer()) && takeovers == 2)
        // Fasst ein Finger ein Zeichen, warten die anderen Gesten – nur die Beobachter laufen mit.
        #expect(view.gestureRecognizer(view.tapRecognizer, shouldBeRequiredToFailBy: UIPanGestureRecognizer()))
        #expect(!view.gestureRecognizer(view.tapRecognizer, shouldBeRequiredToFailBy: view.moveRecognizer))
        #expect(!view.gestureRecognizer(view.moveRecognizer, shouldBeRequiredToFailBy: TouchObserver(target: nil, action: nil)))

        view.setContentScale(3)
        #expect(view.signViews.allSatisfy { $0.contentScaleFactor == 3 })
        view.setContentScale(3)
        let picture = UIGraphicsImageRenderer(bounds: view.bounds).image { context in
            view.layer.render(in: context.cgContext)
        }
        #expect(picture.size.width == 595)
        view.signViews[1].draw(view.signViews[1].bounds)

        #expect(!view.pulse(UUID()))
        #expect(view.pulse(done.id) && view.pulsingID == done.id)
        #expect(view.pulse(open.id) && view.pulsingID == open.id)
        view.show([done], pageSize: CGSize(width: 595, height: 842))
        #expect(view.pulsingID == nil, "das hervorgehobene Zeichen gibt es nicht mehr")
        #expect(view.pulse(done.id))
        view.show([done], pageSize: CGSize(width: 595, height: 842))
        #expect(view.pulsingID == done.id)
        view.stopPulse()
        #expect(view.pulsingID == nil)
        #expect(AssignmentSignView(coder: NSKeyedArchiver(requiringSecureCoding: false)) == nil)
        #expect(AssignmentMarksView(coder: NSKeyedArchiver(requiringSecureCoding: false)) == nil)
        window.isHidden = true
    }

    @Test("Die Hervorhebung endet von selbst")
    func pulseEnds() async throws {
        let view = AssignmentMarksView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        let window = Support.host(view, size: CGSize(width: 300, height: 300))
        let open = Assignment(kind: .own, y: 100, createdAt: AssignmentSupport.at(0))
        view.show([open], pageSize: CGSize(width: 300, height: 300))
        #expect(view.pulse(open.id))
        try await Task.sleep(for: .milliseconds(Int(AssignmentMarksView.pulseDuration * Double(AssignmentMarksView.pulseCount) * 1000) + 400))
        #expect(view.pulsingID == nil)
        window.isHidden = true
    }
}

@Suite("Aufträge: Zeichenfläche")
struct AssignmentCanvasTests {
    /// Baut eine Zeichenfläche mit einer leeren A4-Seite und dem Stift als Werkzeug.
    ///
    /// - Returns: Fläche, Aufzeichnung ihrer Ereignisse und Fenster.
    private func makeCanvas() -> (view: PageCanvasView, recorder: CanvasRecorder, window: UIWindow) {
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        let recorder = CanvasRecorder()
        view.delegate = recorder
        let window = Support.host(view)
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        view.apply(ToolboxState.standard(), isRulerOn: false, isReadOnly: false)
        view.layoutIfNeeded()
        return (view, recorder, window)
    }

    /// Ort in der Fläche zu einer Stelle der Seite.
    ///
    /// - Parameters:
    ///   - page: Stelle in Seitenkoordinaten.
    ///   - view: Zeichenfläche.
    /// - Returns: Ort in den Inhaltskoordinaten der PencilKit-Fläche.
    private func canvasPoint(_ page: CGPoint, in view: PageCanvasView) -> CGPoint {
        CGPoint(x: page.x * view.canvas.zoomScale, y: page.y * view.canvas.zoomScale)
    }

    @Test("Langer Druck: 0,5 s still auf der Seite meldet die Stelle; kein Tipp, keine Formenerkennung")
    func longPress() throws {
        let (view, recorder, window) = makeCanvas()
        let page = CGPoint(x: 200, y: 300)
        let point = canvasPoint(page, in: view)
        view.track(.began, at: point, time: 10)
        view.track(.moved, at: CGPoint(x: point.x + 3, y: point.y + 2), time: 10.2)
        #expect(!view.touch.didLongPress)
        view.touch.longPressTimerFired()
        #expect(view.touch.didLongPress)
        let pressed = try #require(recorder.longPresses.first)
        #expect(abs(pressed.page.x - 200) < 0.01 && abs(pressed.page.y - 300) < 0.01)
        #expect(pressed.anchor == view.canvas.convert(point, to: view))
        #expect(view.canvas.drawingGestureRecognizer.isEnabled && view.canvas.panGestureRecognizer.isEnabled)
        view.track(.ended, at: point, time: 10.3)
        #expect(recorder.taps == 0 && !view.touch.endedWithHold)
        #expect(view.canvas.drawing.strokes.isEmpty && !view.canUndo)

        view.track(.began, at: point, time: 20)
        view.track(.ended, at: point, time: 20.1)
        #expect(recorder.taps == 1 && recorder.longPresses.count == 1 && !view.touch.didLongPress)
        view.touch.longPressTimerFired()
        #expect(recorder.longPresses.count == 1, "ohne liegende Berührung gibt es keinen langen Druck")
        #expect(abs(view.pagePoint(for: point).x - 200) < 0.01)
        let rect = view.viewRect(forPageRect: CGRect(x: 200, y: 300, width: 10, height: 20))
        #expect(abs(rect.width - 10 * view.canvas.zoomScale) < 0.01)
        #expect(rect.origin == view.canvas.convert(point, to: view))
        window.isHidden = true
    }

    @Test("Langer Druck von selbst nach 0,5 s")
    func longPressTimer() async throws {
        let (view, recorder, window) = makeCanvas()
        let point = canvasPoint(CGPoint(x: 150, y: 200), in: view)
        view.track(.began, at: point, time: 0)
        try await Task.sleep(for: .milliseconds(300))
        #expect(recorder.longPresses.isEmpty)
        try await Task.sleep(for: .milliseconds(500))
        #expect(recorder.longPresses.count == 1)
        view.track(.ended, at: point, time: 1)

        view.track(.began, at: point, time: 2)
        view.track(.ended, at: point, time: 2.2)
        try await Task.sleep(for: .milliseconds(700))
        #expect(recorder.longPresses.count == 1, "kurzes Aufsetzen ist kein langer Druck")
        window.isHidden = true
    }

    @Test("Kein langer Druck nach einer Strecke, mit zwei Fingern, mit Lasso oder im Modus Textfelder und Bilder")
    func noLongPress() {
        let (view, recorder, window) = makeCanvas()
        let point = canvasPoint(CGPoint(x: 200, y: 300), in: view)

        view.track(.began, at: point, time: 0)
        view.track(.moved, at: CGPoint(x: point.x + 20, y: point.y), time: 0.1)
        view.track(.moved, at: point, time: 0.2)
        view.touch.longPressTimerFired()
        #expect(recorder.longPresses.isEmpty, "wer eine Strecke zurückgelegt hat, schreibt")
        view.track(.ended, at: point, time: 0.3)

        view.track(.began, at: point, time: 1)
        view.track(.began, at: CGPoint(x: point.x + 80, y: point.y), time: 1.1, touchCount: 2)
        view.touch.longPressTimerFired()
        #expect(recorder.longPresses.isEmpty, "zwei Finger zoomen")
        view.track(.ended, at: point, time: 1.2, touchCount: 1)
        #expect(!view.isIdle)
        view.track(.ended, at: point, time: 1.3, touchCount: 0)
        #expect(recorder.taps == 0)

        view.track(.began, at: point, time: 2)
        view.track(.moved, at: point, time: 2.1, touchCount: 2)
        view.touch.longPressTimerFired()
        view.track(.ended, at: point, time: 2.2)
        #expect(recorder.longPresses.isEmpty)

        var state = ToolboxState.standard()
        for tool in [ActiveTool.lasso, .elements] {
            state.select(tool)
            view.apply(state, isRulerOn: false, isReadOnly: false)
            #expect(!view.canLongPress(at: point))
            view.track(.began, at: point, time: 3)
            view.touch.longPressTimerFired()
            view.track(.ended, at: point, time: 3.6)
        }
        #expect(recorder.longPresses.isEmpty)

        state.select(.eraser)
        view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(view.canLongPress(at: point))
        state.select(.elements)
        view.apply(state, isRulerOn: false, isReadOnly: true)
        #expect(view.canLongPress(at: point), "auf dem iPhone gilt der lange Fingerdruck immer")
        #expect(!PageCanvasView(frame: .zero).canLongPress(at: .zero))
        window.isHidden = true
    }

    @Test("Kein langer Druck neben dem Blatt, auf einem Textfeld oder Bild und auf einem Zeichen")
    func longPressPlaces() {
        let (view, recorder, window) = makeCanvas()
        let element = PageElement.text(frame: PageFrame(x: 100, y: 500, width: 200, height: 60), text: "Text")
        view.showElements([element], images: [:])
        let assignment = Assignment(kind: .own, y: 300, createdAt: AssignmentSupport.at(0))
        view.showAssignments([assignment])
        #expect(!view.canLongPress(at: canvasPoint(CGPoint(x: 150, y: 520), in: view)))
        #expect(!view.canLongPress(at: canvasPoint(CGPoint(x: 17, y: 300), in: view)))
        #expect(!view.canLongPress(at: canvasPoint(CGPoint(x: -5, y: 300), in: view)))
        #expect(!view.canLongPress(at: canvasPoint(CGPoint(x: 200, y: 900), in: view)))
        #expect(view.canLongPress(at: canvasPoint(CGPoint(x: 200, y: 300), in: view)))
        let onElement = canvasPoint(CGPoint(x: 150, y: 520), in: view)
        view.track(.began, at: onElement, time: 0)
        view.touch.longPressTimerFired()
        view.track(.ended, at: onElement, time: 0.8)
        #expect(recorder.longPresses.isEmpty)
        window.isHidden = true
    }

    @Test("Zeichen auf der Fläche: gezeigt, für Bedienungshilfen benannt, antippbar, sichtbar gemacht")
    func signs() throws {
        let (view, recorder, window) = makeCanvas()
        let top = Assignment(kind: .own, y: 60, createdAt: AssignmentSupport.at(0))
        let bottom = Assignment(kind: .delegation, y: 800, createdAt: AssignmentSupport.at(1))
        view.showAssignments([top, bottom])
        #expect(view.assignmentsView.signViews.count == 2)
        #expect(view.assignmentsView.superview === view.canvas)
        let subviews = view.layers
        let signIndex = try #require(subviews.firstIndex(of: view.assignmentsView))
        #expect(signIndex == subviews.count - 2 && subviews.last === view.marksView, "über der Handschrift, unter den Fundstellen")
        #expect(view.assignmentsView.bounds.size == view.pageSize)
        #expect(view.assignmentsView.transform.a == view.canvas.zoomScale)
        let named = try #require(view.accessibilityElements)
        #expect(named.contains { ($0 as? AssignmentSignView)?.assignment.id == bottom.id })

        view.assignmentsView.tap(at: CGPoint(x: 17, y: 800))
        #expect(recorder.assignmentTaps == [bottom.id])

        #expect(!view.revealAssignment(UUID()))
        view.canvas.contentOffset = CGPoint(x: 0, y: -view.canvas.adjustedContentInset.top)
        #expect(view.revealAssignment(bottom.id))
        let signFrame = try #require(view.assignmentsView.frame(of: bottom.id))
        #expect(view.revealedFrame == PageFrame(signFrame))
        let offset = view.revealOffset(for: PageFrame(signFrame))
        #expect(offset.y > -view.canvas.adjustedContentInset.top, "die Seite rollt zum Zeichen am unteren Rand")
        #expect(signFrame.maxY * view.canvas.zoomScale - offset.y <= view.bounds.height - PageCanvasView.bottomSpace + 1)
        #expect(view.assignmentsView.pulsingID == bottom.id)

        var state = ToolboxState.standard()
        state.select(.elements)
        view.apply(state, isRulerOn: false, isReadOnly: false)
        #expect(view.layers.last === view.marksView)
        #expect(view.layers.firstIndex(of: view.assignmentsView) == view.layers.count - 2)

        view.updatePaper(pageSize: PaperFormat.a4Landscape.size, paperStyle: .lined)
        #expect(view.assignmentsView.bounds.size == PaperFormat.a4Landscape.size)
        #expect(view.assignmentsView.frame(of: bottom.id)?.maxY == PaperFormat.a4Landscape.size.height, "das Zeichen bleibt auf dem Blatt")
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing())
        #expect(view.assignmentsView.signViews.isEmpty)
        window.isHidden = true
    }

    @Test("Stelle ohne langen Druck: Höhe des letzten Strichs, sonst die Mitte des sichtbaren Ausschnitts")
    func fallbackHeight() {
        let (view, _, window) = makeCanvas()
        #expect(view.fallbackAssignmentY() == view.visibleCenter.y)
        let first = Support.stroke([CGPoint(x: 50, y: 100), CGPoint(x: 150, y: 100)])
        let last = Support.stroke([CGPoint(x: 50, y: 600), CGPoint(x: 150, y: 640)])
        view.load(pageSize: PaperFormat.a4Portrait.size, paperStyle: .lined, background: nil, drawing: PKDrawing(strokes: [first, last]))
        #expect(abs(view.fallbackAssignmentY() - 620) < 12)
        let observer = TouchObserver(target: nil, action: nil)
        observer.reset()
        #expect(observer.activeTouchCount == 0)
        window.isHidden = true
    }

    @Test("Vermittler: langer Druck öffnet die Palette an der Stelle, Tipp auf ein Zeichen sein Fenster")
    func coordinator() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let toolbox = ToolboxStore(defaults: fixture.defaults)
        let proxy = CanvasProxy()
        let coordinator = PageCanvas.Coordinator(model: model, toolbox: toolbox, proxy: proxy)
        let view = PageCanvasView(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        view.delegate = coordinator
        let window = Support.host(view)
        proxy.view = view
        let page = try #require(model.page)
        view.load(pageSize: page.size.cgSize, paperStyle: .lined, background: nil, drawing: PKDrawing())
        view.apply(toolbox.state, isRulerOn: false, isReadOnly: false)
        view.layoutIfNeeded()

        #expect(abs(proxy.newAssignmentY() - view.visibleCenter.y) < 0.01)
        coordinator.pageCanvas(view, didLongPressAt: CGPoint(x: 200, y: 310), anchor: CGPoint(x: 290, y: 420))
        #expect(proxy.isRingShown && proxy.ringAnchor == CanvasProxy.RingAnchor(point: CGPoint(x: 290, y: 420), pageY: 310))
        #expect(proxy.newAssignmentY() == 310)
        proxy.toggleRing()
        #expect(!proxy.isRingShown && proxy.ringAnchor == nil)
        proxy.toggleRing()
        #expect(proxy.isRingShown && proxy.ringAnchor == nil)
        proxy.openRing(at: CanvasProxy.RingAnchor(point: .zero, pageY: 5))
        proxy.endSelection()
        #expect(!proxy.isRingShown && proxy.ringAnchor == nil)

        let added = try #require(model.assignments.add(kind: .own, y: 310))
        coordinator.updateAssignments(on: view)
        #expect(view.assignmentsView.signViews.map(\.assignment.id) == [added.id])
        let frame = try #require(proxy.signFrame(of: added.id, in: model.assignments.items))
        #expect(frame == view.viewRect(forPageRect: try #require(view.assignmentsView.frame(of: added.id))))
        #expect(proxy.signFrame(of: UUID(), in: model.assignments.items) == nil)
        #expect(CanvasProxy().signFrame(of: added.id, in: model.assignments.items) == nil)
        #expect(CanvasProxy().newAssignmentY() == 0)

        proxy.openRing(at: CanvasProxy.RingAnchor(point: .zero, pageY: 5))
        coordinator.pageCanvas(view, didTapAssignment: added.id)
        #expect(!proxy.isRingShown)
        #expect(proxy.openedAssignment == CanvasProxy.OpenedAssignment(id: added.id, isNew: false))

        model.assignments.requestHighlight(UUID())
        coordinator.updateAssignments(on: view)
        #expect(coordinator.shownHighlight == 0, "ein unbekannter Auftrag bleibt angefordert")
        model.assignments.requestHighlight(added.id)
        coordinator.updateAssignments(on: view)
        #expect(coordinator.shownHighlight == model.assignments.highlightVersion)
        #expect(view.assignmentsView.pulsingID == added.id)
        await model.close()
        window.isHidden = true
    }
}

@Suite("Aufträge: Editor")
struct AssignmentEditorTests {
    @Test("Ein Fehler beim Schreiben eines Auftrags erscheint als Meldung des Editors")
    func writeErrorReachesEditor() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        #expect(model.errorMessage == nil)
        let added = try #require(model.assignments.add(kind: .own, y: 120))
        await model.assignments.waitForWrites()
        #expect(model.errorMessage == nil)
        try FileManager.default.removeItem(at: fixture.store.paths.note(fixture.note.id))
        var changed = added
        changed.note = "Bericht"
        model.assignments.save(changed, pageID: fixture.note.pageIDs[0])
        model.assignments.rewriteItems()
        await model.assignments.waitForWrites()
        #expect(model.errorMessage != nil, "der Fehler geht nicht verloren")
        await model.close()
    }

    @Test("Aufträge werden mit der Seite geladen und erscheinen in Vorschau und Export")
    func loading() async throws {
        let fixture = try EditorFixture()
        let pageID = fixture.note.pageIDs[0]
        var done = Assignment(kind: .own, y: 200, createdAt: AssignmentSupport.at(0), note: "Bericht")
        done.complete(note: "abgegeben", now: AssignmentSupport.at(3))
        try fixture.store.saveAssignment(done, noteID: fixture.note.id, pageID: pageID)
        let model = fixture.model
        await model.open()
        #expect(model.assignments.items == [done] && model.assignments.pageID == pageID)
        let input = try #require(model.renderInput)
        #expect(input.assignments == [done])

        let page = try #require(model.page)
        let image = AssignmentSupport.image(size: page.size.cgSize) {
            guard let context = UIGraphicsGetCurrentContext() else {
                return
            }
            PageRenderer.draw(input, in: context, scale: 1, inkScale: 1)
        }
        #expect(AssignmentSupport.count(in: image, where: AssignmentSupport.isRed) > 30)
        #expect(AssignmentSupport.count(in: image, where: AssignmentSupport.isGreen) > 30)
        var plain = input
        plain.assignments = []
        let empty = AssignmentSupport.image(size: page.size.cgSize) {
            guard let context = UIGraphicsGetCurrentContext() else {
                return
            }
            PageRenderer.draw(plain, in: context, scale: 1, inkScale: 1)
        }
        #expect(AssignmentSupport.count(in: empty, where: AssignmentSupport.isRed) == 0)

        let url = try #require(await model.exportPDF())
        #expect((try Data(contentsOf: url)).count > 1000)
        await model.close()
    }

    @Test("Eine Änderung zeichnet das Vorschaubild neu – auch das einer anderen Seite")
    func previews() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        await model.addPage()
        let first = model.pageIDs[0], second = model.pageIDs[1]
        await model.flush()
        let previewURL = { (page: UUID) in fixture.store.paths.pageItem(StoragePaths.previewFile, fixture.note.id, page) }
        #expect(!FileManager.default.fileExists(atPath: previewURL(second).path))

        let added = try #require(model.assignments.add(kind: .own, y: 200))
        await model.flush()
        #expect(FileManager.default.fileExists(atPath: previewURL(second).path), "die gezeigte Seite bekommt ihr Vorschaubild mit Zeichen")
        #expect(try fixture.store.loadAssignments(noteID: fixture.note.id, pageID: second) == [added])

        let before = model.previewStamp
        let elsewhere = Assignment(kind: .delegation, y: 100, createdAt: AssignmentSupport.at(0), recipient: "Anna")
        model.assignments.save(elsewhere, pageID: first)
        await model.flush()
        #expect(FileManager.default.fileExists(atPath: previewURL(first).path))
        #expect(model.previewStamp > before)
        let firstPreview = try #require(UIImage(data: try Data(contentsOf: previewURL(first))))
        let pageWidth = try #require(model.page).size.cgSize.width
        let factor = CGFloat(try #require(firstPreview.cgImage).width) / pageWidth
        let signArea = CGRect(x: 0, y: 84 * factor, width: 34 * factor, height: 32 * factor).integral
        let sign = UIImage(cgImage: try #require(firstPreview.cgImage?.cropping(to: signArea)))
        let bluish = AssignmentSupport.count(in: sign) { red, _, blue, _ in blue > red + 0.25 }
        #expect(bluish > 15, "das Vorschaubild der anderen Seite zeigt das blaue Zeichen am Rand")
        model.assignments.save(elsewhere, pageID: UUID())
        await model.flush()
        await model.close()
    }

    @Test("Seite duplizieren nimmt die Aufträge mit; Blättern zeigt die der neuen Seite")
    func pages() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let first = try #require(model.currentPageID)
        let added = try #require(model.assignments.add(kind: .delegation, y: 200))
        await model.duplicatePage(first)
        #expect(model.pageCount == 2)
        let copyPage = model.pageIDs[1]
        await model.goToPage(1)
        #expect(model.assignments.pageID == copyPage)
        #expect(model.assignments.items.count == 1 && model.assignments.items[0].id != added.id)
        #expect(model.renderInput?.assignments.count == 1)
        await model.goToPage(0)
        #expect(model.assignments.items == [added])

        let note = try #require(model.note)
        let entries = await model.assignments.entries(of: note)
        #expect(entries.count == 2)
        await model.showAssignment(entries[1])
        #expect(model.pageIndex == 1 && model.assignments.highlightID == entries[1].assignment.id)
        let version = model.assignments.highlightVersion
        await model.showAssignment(entries[1])
        #expect(model.pageIndex == 1 && model.assignments.highlightVersion == version + 1)
        await model.close()
    }

    @Test("Aus einer Liste geöffnet: Seite und Zeichen des Auftrags")
    func initialAssignment() async throws {
        let fixture = try EditorFixture()
        let second = try fixture.store.addPage(to: fixture.note.id, at: nil, paper: nil, now: AssignmentSupport.at(1)).page
        let target = Assignment(kind: .own, y: 300, createdAt: AssignmentSupport.at(2))
        try fixture.store.saveAssignment(target, noteID: fixture.note.id, pageID: second.id)
        let model = NoteEditorModel(
            noteID: fixture.note.id, service: LibraryService(store: fixture.store), defaults: fixture.defaults,
            initialPageID: second.id, initialAssignmentID: target.id
        )
        await model.open()
        #expect(model.currentPageID == second.id && model.assignments.highlightID == target.id && model.assignments.highlightVersion == 1)
        await model.close()
    }

    @Test("Abgleich: Aufträge, die ein anderes Gerät ändert, erscheinen auf der geöffneten Seite")
    func sync() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        let mine = try #require(model.assignments.add(kind: .own, y: 100))
        await model.flush()
        await model.syncFromStorage()
        #expect(model.assignments.items == [mine])

        let foreign = Assignment(kind: .delegation, y: 400, createdAt: AssignmentSupport.at(0), recipient: "Bert")
        try fixture.store.saveAssignment(foreign, noteID: fixture.note.id, pageID: pageID)
        await model.syncFromStorage()
        #expect(model.assignments.items == [mine, foreign])

        var theirs = mine
        theirs.note = "vom anderen Gerät ergänzt"
        theirs.modifiedAt = Date().addingTimeInterval(60)
        let copy = fixture.store.paths.assignments(fixture.note.id, pageID).appendingPathComponent(mine.id.uuidString + " 2.json")
        try fixture.store.files.write(try StorageCoding.encode(theirs), to: copy)
        await model.syncFromStorage()
        #expect(model.assignments.item(mine.id)?.note == "vom anderen Gerät ergänzt", "die Konfliktkopie mit dem jüngeren Stand gewinnt")
        #expect(!FileManager.default.fileExists(atPath: copy.path))

        try fixture.store.removeAssignment(foreign.id, noteID: fixture.note.id, pageID: pageID)
        await model.syncFromStorage()
        #expect(model.assignments.items.map(\.id) == [mine.id])
        let prefix = "Seiten/\(pageID.uuidString)/Auftraege/"
        let stamps = try fixture.store.noteStamps(fixture.note.id)
        #expect(NoteEditorModel.assignmentStamps(stamps, of: pageID).keys.allSatisfy { $0.hasPrefix(prefix) })
        #expect(NoteEditorModel.assignmentStamps(stamps, of: pageID).count == 1)
        #expect(NoteEditorModel.assignmentStamps(stamps, of: UUID()).isEmpty)
        await model.close()
    }

    @Test("Die Suche markiert das Zeichen eines Auftrags, dessen Text passt")
    func search() async throws {
        let fixture = try EditorFixture()
        let pageID = fixture.note.pageIDs[0]
        let hit = Assignment(kind: .delegation, y: 300, createdAt: AssignmentSupport.at(0), note: "Angebot", recipient: "Frau Schäfer")
        try fixture.store.saveAssignment(hit, noteID: fixture.note.id, pageID: pageID)
        try fixture.store.saveAssignment(Assignment(kind: .own, y: 500, createdAt: AssignmentSupport.at(1), note: "anderes"), noteID: fixture.note.id, pageID: pageID)
        let model = NoteEditorModel(
            noteID: fixture.note.id, service: LibraryService(store: fixture.store), defaults: fixture.defaults, searchQuery: "schafer"
        )
        await model.open()
        #expect(model.search.layoutMarks.map(\.origin) == [.assignment(hit.id)])
        #expect(model.search.layoutMarks.first?.frame == PageFrame(x: 6, y: 289, width: 22, height: 22))

        let other = try #require(model.assignments.item(model.assignments.items[1].id))
        var renamed = other
        renamed.note = "Schäfer anrufen"
        model.assignments.save(renamed, pageID: pageID)
        #expect(await SyncSupport.wait { model.search.layoutMarks.count == 2 })
        await model.close()
    }

    @Test("Eine woanders gelöschte Notiz behalten: die Aufträge der gezeigten Seite werden zurückgeschrieben")
    func keepDeleted() async throws {
        let fixture = try EditorFixture(timing: Support.timing(grace: .zero))
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        let added = try #require(model.assignments.add(kind: .own, y: 100))
        await model.flush()
        try FileManager.default.removeItem(at: fixture.store.paths.note(fixture.note.id))
        await model.syncFromStorage()
        await model.syncFromStorage()
        #expect(model.isSuspended)
        var noted = added
        noted.note = "bleibt erhalten"
        model.assignments.save(noted, pageID: pageID)
        await model.assignments.waitForWrites()
        #expect(model.errorMessage == nil)
        await model.keepDeletedNote()
        #expect(!model.isSuspended)
        await model.flush()
        #expect(try fixture.store.loadAssignments(noteID: fixture.note.id, pageID: pageID).map(\.note) == ["bleibt erhalten"])
        await model.close()
    }
}

@Suite("Aufträge: Ansichten")
struct AssignmentScreenTests {
    @Test("Stiftpalette: Mittelpunkt an der Stelle des langen Drucks, am Rand eingerückt")
    func ringPlacement() {
        let area = CGSize(width: 1000, height: 900)
        #expect(PenRing.diskSize == 336)
        #expect(RingPlace.sheet.rowCount == 2 && RingPlace.board.rowCount == 1)
        #expect([RingPlace.slip, .mindmap, .practice].allSatisfy { $0.rowCount == 0 && !$0.hasShapes && !$0.hasSheetEntries })
        for rows in 0...2 {
            let (above, below) = PenRing.reach(rows: rows)
            #expect(PenRing.diskCenter(anchor: CGPoint(x: 500, y: 450), in: area, rows: rows) == CGPoint(x: 500, y: 450))
            let centered = PenRing.diskCenter(anchor: nil, in: area, rows: rows)
            #expect(centered == CGPoint(x: 500, y: 450 + (above - below) / 2))
            #expect(PenRing.stackCenter(diskCenter: centered, rows: rows) == CGPoint(x: 500, y: 450), "ohne Stelle steht die Palette in der Mitte")
            #expect(PenRing.diskCenter(anchor: CGPoint(x: 10, y: 20), in: area, rows: rows)
                == CGPoint(x: PenRing.edge + PenRing.diskSize / 2, y: PenRing.edge + above))
            #expect(PenRing.diskCenter(anchor: CGPoint(x: 990, y: 890), in: area, rows: rows)
                == CGPoint(x: 1000 - PenRing.edge - PenRing.diskSize / 2, y: 900 - PenRing.edge - below))
            let small = CGSize(width: 300, height: 300)
            #expect(PenRing.diskCenter(anchor: CGPoint(x: 10, y: 20), in: small, rows: rows) == PenRing.diskCenter(anchor: nil, in: small, rows: rows))
        }
        // Die drei Knöpfe der Nabe überschneiden sich nicht und bleiben in ihr.
        let hub = PenRing.hubOffset, reach = hypot(hub.width, hub.height)
        #expect(2 * hub.width >= PenRing.tapSize && hypot(hub.width, 2 * hub.height) >= PenRing.tapSize && reach + PenRing.tapSize / 2 <= PenRing.hubSize / 2)

        let phone = CGSize(width: 402, height: 700)
        #expect(AssignmentChoice.center(anchor: nil, in: phone) == CGPoint(x: 201, y: 350))
        #expect(AssignmentChoice.center(anchor: CGPoint(x: 200, y: 400), in: phone) == CGPoint(x: 200, y: 400 - 52 - 24))
        #expect(AssignmentChoice.center(anchor: CGPoint(x: 5, y: 10), in: phone)
            == CGPoint(x: AssignmentChoice.edge + 95, y: AssignmentChoice.edge + 52))
        #expect(AssignmentChoice.center(anchor: CGPoint(x: 400, y: 10), in: phone).x == 402 - AssignmentChoice.edge - 95)
        #expect(AssignmentChoice.center(anchor: CGPoint(x: 5, y: 10), in: CGSize(width: 100, height: 50)) == CGPoint(x: 50, y: 25))
    }

    @Test("Palette, Auswahl und Fenster lassen sich darstellen; die Einträge legen Aufträge an")
    func rendering() async throws {
        let fixture = try EditorFixture()
        let model = fixture.model
        await model.open()
        let pageID = try #require(model.currentPageID)
        let toolbox = ToolboxStore(defaults: fixture.defaults)
        let proxy = CanvasProxy()
        var chosen: [AssignmentKind] = []
        proxy.openRing(at: CanvasProxy.RingAnchor(point: CGPoint(x: 100, y: 100), pageY: 80))
        Support.render(PenRing(toolbox: toolbox, proxy: proxy, place: .sheet) { chosen.append($0) }, size: CGSize(width: 820, height: 900))
        Support.render(AssignmentChoice(proxy: proxy) { chosen.append($0) }, size: CGSize(width: 402, height: 700))
        Support.render(AssignmentEntryButton(kind: .own, title: "Auftrag", identifier: "x") { chosen.append(.own) }, size: CGSize(width: 300, height: 100))
        #expect(chosen.isEmpty)

        let own = try #require(model.assignments.add(kind: .own, y: 100))
        var delegation = try #require(model.assignments.add(kind: .delegation, y: 300))
        delegation.recipient = "Frau Maier"
        delegation.dueDay = CalendarDay(year: 2026, month: 12, day: 24)
        model.assignments.save(delegation, pageID: pageID)
        model.assignments.setDone(try #require(model.assignments.item(delegation.id)), pageID: pageID, isDone: true, note: "geliefert")
        await Support.renderAndWait(
            AssignmentWindow(board: model.assignments, pageID: pageID, assignment: own, isNew: true), size: CGSize(width: 400, height: 500)
        )
        await Support.renderAndWait(
            AssignmentWindow(board: model.assignments, pageID: pageID, assignment: try #require(model.assignments.item(delegation.id)), isNew: false),
            size: CGSize(width: 400, height: 640)
        )
        #expect(model.assignments.recipients == ["Frau Maier"])
        await model.close()
    }

    @Test("Listen: Texte der Zeilen und Darstellung mit Einträgen und ohne")
    func lists() async throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        let today = try #require(CalendarDay(year: 2026, month: 12, day: 13).date(in: calendar))
        var due = Assignment(kind: .own, y: 10, createdAt: AssignmentSupport.at(0), dueDay: CalendarDay(year: 2026, month: 12, day: 1), note: " Bericht ")
        #expect(AssignmentListView.isOverdue(due, today: today, calendar: calendar))
        #expect(AssignmentListView.title(of: due) == "Bericht")
        #expect(AssignmentListView.dateText(due.dueDay, calendar: calendar).contains("2026"))
        #expect(AssignmentListView.dateText(nil) == "Ohne Datum")
        due.complete(note: "", now: AssignmentSupport.at(5))
        #expect(!AssignmentListView.isOverdue(due, today: today, calendar: calendar))
        let later = Assignment(kind: .own, y: 10, createdAt: AssignmentSupport.at(0), dueDay: CalendarDay(year: 2026, month: 12, day: 13))
        #expect(!AssignmentListView.isOverdue(later, today: today, calendar: calendar))
        #expect(!AssignmentListView.isOverdue(Assignment(kind: .own, y: 1, createdAt: AssignmentSupport.at(0)), today: today, calendar: calendar))
        #expect(AssignmentListView.title(of: later) == "Ohne Notiz")
        let delegation = Assignment(kind: .delegation, y: 10, createdAt: AssignmentSupport.at(0), note: "Angebot", recipient: " Frau Maier ")
        #expect(AssignmentListView.title(of: delegation) == "Frau Maier")
        #expect(AssignmentListView.title(of: Assignment(kind: .delegation, y: 1, createdAt: AssignmentSupport.at(0), note: "Angebot")) == "Ohne Empfänger")

        let fixture = try EditorFixture()
        let pageID = fixture.note.pageIDs[0]
        var opened: [AssignmentEntry] = []
        await Support.renderAndWait(
            NoteAssignmentsSheet(note: fixture.note, service: LibraryService(store: fixture.store)) { opened.append($0) },
            size: CGSize(width: 600, height: 800)
        )
        try fixture.store.saveAssignment(due, noteID: fixture.note.id, pageID: pageID)
        try fixture.store.saveAssignment(later, noteID: fixture.note.id, pageID: pageID)
        try fixture.store.saveAssignment(delegation, noteID: fixture.note.id, pageID: pageID)
        let board = AssignmentBoard(noteID: fixture.note.id, service: LibraryService(store: fixture.store))
        await Support.renderAndWait(AssignmentListView(board: board, note: fixture.note) { opened.append($0) }, size: CGSize(width: 600, height: 800))
        #expect(opened.isEmpty)
        #expect(await board.entries(of: fixture.note).count == 3)
    }
}
