//
//  AltablageSchreiben.swift
//  Schreibwerk – Prüfwerkzeug, gehört zu keinem Ziel des Projekts
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-83)
//
//  Zweck: Schreibt mit dem Kern einer älteren Marke eine kleine Ablage mit
//  echter Handschrift. `altablage_erzeugen.sh` kopiert die Datei dafür in
//  die Tests des Kerns dieser Marke; sie benutzt deshalb nur, was es in
//  0.6.2 schon gab. Das Ergebnis liegt versioniert unter
//  `Werkzeuge/Pruefung/Altablage/<Marke>`; `OldStorageTests` öffnet es mit
//  der aktuellen App.
//
//  Abhängigkeiten: Testing, PencilKit, PDF-Zeichnen (CoreGraphics),
//  SchreibwerkKern (Stand der Marke).
//

import CoreGraphics
import Foundation
import PencilKit
import Testing
@testable import SchreibwerkKern

@Suite("Ablage einer älteren Version schreiben")
struct AltablageSchreiben {
    /// Feste Kennung, damit die Tests ihre Dokumente wiederfinden.
    ///
    /// - Parameter digit: Ziffer, aus der die Kennung besteht.
    /// - Returns: Kennung.
    private static func id(_ digit: Int) -> UUID {
        let part = { (count: Int) in String(repeating: String(digit), count: count) }
        return UUID(uuidString: "\(part(8))-\(part(4))-4\(part(3))-8\(part(3))-\(part(12))")!
    }

    /// Fester Zeitpunkt.
    ///
    /// - Parameter minutes: Minuten nach dem Beginn.
    /// - Returns: Zeitpunkt.
    private static func at(_ minutes: Double) -> Date {
        Date(timeIntervalSince1970: 1_798_500_000 + minutes * 60)
    }

    /// Handschrift aus waagerechten Strichen.
    ///
    /// - Parameters:
    ///   - lines: Zahl der Striche.
    ///   - origin: Anfang des ersten Strichs.
    ///   - length: Länge der Striche.
    /// - Returns: Daten der Zeichnung.
    private static func ink(_ lines: Int, at origin: CGPoint, length: CGFloat = 120) -> Data {
        let strokes = (0..<lines).map { line in
            let points = (0...8).map { step in
                PKStrokePoint(
                    location: CGPoint(x: origin.x + length * CGFloat(step) / 8, y: origin.y + CGFloat(line) * 24), timeOffset: Double(step) * 0.01,
                    size: CGSize(width: 3, height: 3), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2
                )
            }
            return PKStroke(ink: PKInk(.pen, color: .blue), path: PKStrokePath(controlPoints: points, creationDate: at(Double(line))))
        }
        return PKDrawing(strokes: strokes).dataRepresentation()
    }

    /// Ein PDF-Dokument mit zwei leeren Seiten.
    ///
    /// - Returns: Daten der Datei.
    private static func pdf() -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 300, height: 400)
        let context = CGContext(consumer: CGDataConsumer(data: data)!, mediaBox: &box, nil)!
        for _ in 0..<2 {
            context.beginPDFPage(nil)
            context.fill(CGRect(x: 40, y: 40, width: 80, height: 20))
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }

    @Test("Ablage schreiben")
    func write() throws {
        let path = try #require(ProcessInfo.processInfo.environment["SCHREIBWERK_ZIEL"], "nur über altablage_erzeugen.sh")
        let root = URL(fileURLWithPath: path, isDirectory: true)
        let store = LibraryStore(root: root)
        try store.prepare(now: Self.at(0))
        try store.saveFolder(LibraryFolder(id: Self.id(2), name: "Schule", colorHex: "#378ADD", createdAt: Self.at(1), modifiedAt: Self.at(1)))

        // Notizbuch: zwei Seiten mit Handschrift, Textfeld, Form, Notizzettel und zwei Aufträgen.
        try store.saveNote(NoteMetadata(
            id: Self.id(1), kind: .notebook, title: "Heft", coverColorHex: "#1D9E75", folderID: Self.id(2), createdAt: Self.at(2), modifiedAt: Self.at(2)
        ))
        var first = try store.addPage(to: Self.id(1), now: Self.at(3)).page
        try store.saveDrawing(Self.ink(3, at: CGPoint(x: 80, y: 120)), noteID: Self.id(1), pageID: first.id)
        first.elements = [
            .shape(
                id: Self.id(8), frame: PageFrame(x: 300, y: 300, width: 160, height: 90),
                style: ShapeLook(outline: .ellipse, fillHex: "#1D9E75", fillOpacity: 0.5, lineHex: nil, createdAt: Self.at(3))
            ),
            .text(id: Self.id(4), frame: PageFrame(x: 80, y: 500, width: 200, height: 40), text: "Getippt in 0.6.2"),
        ]
        try store.savePage(first, noteID: Self.id(1))
        let slip = StickyNote(id: Self.id(9), frame: PageFrame(x: 320, y: 480, width: 160, height: 160), color: .green, createdAt: Self.at(4))
        try store.saveSlip(slip, noteID: Self.id(1), pageID: first.id)
        try store.saveSlipInk(
            Self.ink(1, at: CGPoint(x: 20, y: 40), length: 80), replacing: nil, merge: { $0 }, id: slip.id, noteID: Self.id(1), pageID: first.id
        )
        try store.saveAssignment(
            Assignment(kind: .own, y: 130, createdAt: Self.at(5), dueDay: CalendarDay(year: 2027, month: 1, day: 15), note: "Formeln lernen"),
            noteID: Self.id(1), pageID: first.id
        )
        try store.saveAssignment(
            Assignment(kind: .delegation, y: 260, createdAt: Self.at(6), note: "Buch mitbringen", recipient: "Bert"), noteID: Self.id(1), pageID: first.id
        )
        let second = try store.addPage(to: Self.id(1), now: Self.at(7)).page
        try store.saveDrawing(Self.ink(1, at: CGPoint(x: 80, y: 200)), noteID: Self.id(1), pageID: second.id)

        // Whiteboard mit zwei Kacheln und einem Textfeld.
        try store.saveNote(NoteMetadata(
            id: Self.id(3), kind: .whiteboard, title: "Tafel", coverColorHex: "#1D9E75", folderID: nil, createdAt: Self.at(8), modifiedAt: Self.at(8),
            defaultPaper: PaperSettings(style: .dotted, format: .a4Portrait), occupied: PageFrame(x: -900, y: 98, width: 1200, height: 50)
        ))
        for (column, x) in [(-1, -900.0), (0, 100.0)] {
            try store.saveTile(
                Self.ink(2, at: CGPoint(x: x, y: 100)), summary: TileSummary(bounds: PageFrame(x: x - 2, y: 98, width: 124, height: 28), strokeCount: 2),
                boardID: Self.id(3), tile: TileID(x: column, y: 0)
            )
        }
        try store.saveBoardElement(
            BoardElement(element: .text(id: Self.id(7), frame: PageFrame(x: 0, y: 200, width: 200, height: 40), text: "Stichwort"), modifiedAt: Self.at(9)),
            boardID: Self.id(3)
        )

        // Mindmap mit einem getippten und einem geschriebenen Knoten.
        try store.saveNote(NoteMetadata(
            id: Self.id(5), kind: .mindmap, title: "Plan", coverColorHex: "#7F77DD", folderID: nil, createdAt: Self.at(10), modifiedAt: Self.at(10),
            defaultPaper: PaperSettings(style: .blank, format: .a4Portrait)
        ))
        try store.saveMindNode(MindNode(id: Self.id(5), parentID: nil, text: "Plan", modifiedAt: Self.at(10)), boardID: Self.id(5))
        var node = MindNode(id: Self.id(6), parentID: Self.id(5), order: 1, colorHex: "#378ADD", modifiedAt: Self.at(11))
        node.inkSize = MindVector(x: 100, y: 30)
        try store.saveMindNode(node, boardID: Self.id(5))
        try store.saveMindInk(Self.ink(1, at: CGPoint(x: 10, y: 15), length: 80), nodeID: node.id, boardID: Self.id(5))

        // PDF-Dokument.
        let file = root.appendingPathComponent("quelle.pdf")
        try Self.pdf().write(to: file)
        _ = try store.createPDF(id: Self.id(7), from: file, preview: nil, title: "Skript", coverColorHex: "#378ADD", now: Self.at(12))
        try FileManager.default.removeItem(at: file)
        #expect(try store.loadLibrary().notes.count == 4)
    }
}
