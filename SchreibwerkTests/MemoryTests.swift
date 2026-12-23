//
//  MemoryTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.2, SW-56)
//
//  Zweck: Der Speicherverbrauch wächst nicht mit jedem Schritt: eine Notiz
//  mit 50 Seiten durchblättern, die Lupenleiste öffnen und schließen, ein
//  Whiteboard öffnen und schließen. Gemessen wird der Verbrauch, nach dem
//  das System eine App beendet (`phys_footprint`). Die erste Runde füllt
//  Zwischenspeicher des Systems; verglichen werden die Runden danach.
//
//  Abhängigkeiten: Testing, PencilKit, SwiftUI, SchreibwerkKern, Schreibwerk.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
@testable import Schreibwerk

/// Tests zum Speicherverbrauch.
@Suite("Speicherverbrauch", .serialized)
struct MemoryTests {
    /// Speicherverbrauch des Prozesses, wie ihn das System zählt.
    ///
    /// - Returns: Verbrauch in Megabyte.
    static func footprint() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }

    /// Zeichnung mit einigen Zeilen Handschrift.
    ///
    /// - Parameter seed: ändert die Lage der Striche.
    /// - Returns: Zeichnungsdaten.
    static func writing(_ seed: Int) -> Data {
        let strokes = (0..<60).map { index in
            Support.stroke((0..<12).map { step in
                CGPoint(x: 40 + CGFloat(step * 40), y: 40 + CGFloat(index * 12) + CGFloat((step * 7 + seed) % 9))
            })
        }
        return PKDrawing(strokes: strokes).dataRepresentation()
    }

    /// Führt Runden aus und misst nach jeder.
    ///
    /// - Parameters:
    ///   - rounds: Zahl der Runden.
    ///   - work: eine Runde.
    /// - Returns: Verbrauch nach jeder Runde in Megabyte.
    static func measure(rounds: Int, _ work: () async -> Void) async -> [Double] {
        var values: [Double] = []
        for _ in 0..<rounds {
            await work()
            try? await Task.sleep(for: .milliseconds(400))
            values.append(footprint())
        }
        return values
    }

    @Test("50 Seiten durchblättern und die Lupe öffnen und schließen: Der Verbrauch wächst nicht mit jeder Runde")
    func pages() async throws {
        let fixture = Support.library()
        let service = fixture.model.service
        let time = Date()
        let sheets = (0..<50).map(Self.writing)
        let noteID = try await service.perform { store -> UUID in
            var note = try store.createNote(kind: .notebook, title: "Dick", coverColorHex: "#000000", paper: .standard, folderID: nil, now: time)
            for _ in 1..<50 {
                note = try store.addPage(to: note.id, now: time).note
            }
            for (index, page) in note.pageIDs.enumerated() {
                try store.saveDrawing(sheets[index], noteID: note.id, pageID: page)
            }
            return note.id
        }
        let model = NoteEditorModel(noteID: noteID, service: service, defaults: Support.defaults())
        await model.open()
        #expect(model.pageCount == 50)
        let toolbox = ToolboxStore(defaults: Support.defaults()), proxy = CanvasProxy(), lens = LensStore(defaults: Support.defaults())
        let host = UIHostingController(rootView: PageCanvas(
            model: model, toolbox: toolbox, proxy: proxy, isRulerOn: false, isReadOnly: false, lens: lens
        ))
        let window = Support.window(size: CGSize(width: 1000, height: 1200))
        window.rootViewController = host
        window.makeKeyAndVisible()
        let flipped = await Self.measure(rounds: 4) {
            for index in 0..<50 {
                await model.goToPage(index)
                host.view.layoutIfNeeded()
                try? await Task.sleep(for: .milliseconds(15))
            }
        }
        lens.setStripSize(CGSize(width: 1000, height: 220))
        lens.show(model.page.map { LensStore.PageInfo(id: $0.id, size: $0.size.cgSize, style: $0.paper.style) })
        let toggled = await Self.measure(rounds: 4) {
            for _ in 0..<20 {
                lens.toggle()
                host.view.layoutIfNeeded()
                try? await Task.sleep(for: .milliseconds(15))
            }
        }
        await model.close()
        window.isHidden = true
        print("Speicher in MB – blättern: \(flipped.map { Int($0) }), Lupe: \(toggled.map { Int($0) })")
        #expect(flipped[3] - flipped[1] < 40, "blättern: \(flipped)")
        #expect(toggled[3] - toggled[1] < 20, "Lupe: \(toggled)")
    }

    @Test("Ein Whiteboard immer wieder öffnen und schließen: Der Verbrauch wächst nicht mit jeder Runde")
    func boards() async throws {
        let fixture = Support.library()
        let library = fixture.model
        let board = try #require(await library.createNote(kind: .whiteboard, title: "Tafel", coverColorHex: "#000000", paper: .standard, folderID: nil))
        let sheets = (0..<12).map(Self.writing)
        try await library.service.perform { store in
            for (index, data) in sheets.enumerated() {
                let bounds = try PKDrawing(data: data).bounds
                try store.saveTile(
                    data, summary: TileSummary(bounds: PageFrame(bounds), strokeCount: 60), boardID: board.id, tile: TileID(x: index % 4, y: index / 4)
                )
            }
        }
        let opened = await Self.measure(rounds: 4) {
            for _ in 0..<4 {
                await Support.renderAndWait(
                    NavigationStack { BoardEditorView(boardID: board.id, library: library) }, size: CGSize(width: 1100, height: 800), milliseconds: 350
                )
            }
        }
        print("Speicher in MB – Whiteboard: \(opened.map { Int($0) })")
        #expect(opened[3] - opened[1] < 60, "Whiteboard: \(opened)")
    }
}
