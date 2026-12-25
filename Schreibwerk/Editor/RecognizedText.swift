//
//  RecognizedText.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//
//  Zweck: „Erkannter Text“ (SW-32) – ein Blatt zeigt den Text, den die
//  Erkennung aus der Handschrift gelesen hat: zur Kontrolle, zum Auswählen
//  und Kopieren. In der Notiz für die gezeigte Seite oder Seite für Seite
//  für die ganze Notiz, auf dem Whiteboard für die ganze Fläche.
//
//  - `RecognizedTextReader`: liest den abgelegten Text und stößt die
//    Erkennung an.
//  - `RecognizedTextSource`: was das Blatt von Notiz oder Fläche braucht.
//  - `RecognizedTextModel`: Zustand des Blatts.
//  - `RecognizedTextSheet`: das Blatt.
//
//  Abgrenzung: Die Erkennung selbst → `SearchIndexer`, `TextRecognizer`.
//  Der Text wird nicht dauerhaft auf Seite oder Fläche gezeigt.
//
//  Abhängigkeiten: SwiftUI, UIKit, Observation, SchreibwerkKern,
//  WerkDesign, LibraryService, SearchIndexer.
//

import Observation
import SchreibwerkKern
import SwiftUI
import UIKit
import WerkDesign

/// Ein Abschnitt des erkannten Texts: eine Seite oder die Fläche.
struct RecognizedEntry: Equatable, Identifiable, Sendable {
    /// Kennung des Abschnitts.
    let id: String
    /// Seitennummer oder `nil`, wenn der Abschnitt keine Überschrift braucht.
    let pageNumber: Int?
    /// Erkannter Text; leer, wenn nichts erkannt wurde; `nil`, solange noch nichts erkannt ist.
    let text: String?
}

/// Liest den abgelegten erkannten Text und stößt die Erkennung an.
enum RecognizedTextReader {
    /// Erkannter Text von Seiten einer Notiz.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pages: Seiten mit ihrer Seitennummer.
    ///   - showsNumbers: `true` gibt jedem Abschnitt seine Seitennummer mit.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: ein Abschnitt je Seite, in der Reihenfolge der Seiten.
    static func pageEntries(noteID: UUID, pages: [(id: UUID, number: Int)], showsNumbers: Bool, service: LibraryService) async -> [RecognizedEntry] {
        let ids = pages.map(\.id)
        let texts = (try? await service.perform { store in
            // Auf die Handschrift der Seite folgt die ihrer Notizzettel. Was noch nicht geladen ist oder sich nicht lesen
            // lässt, steht als „noch nicht erkannt“ da; neu erkannt wird es deshalb nicht (siehe `recognizePages`).
            ids.map { id -> String? in
                guard let text = try? store.loadRecognizedText(noteID: noteID, pageID: id),
                      let slips = try? store.slipTexts(noteID: noteID, pageID: id) else {
                    return nil
                }
                return ([text] + slips.map(\.text)).filter { !$0.isEmpty }.joined(separator: "\n")
            }
        }) ?? []
        return pages.enumerated().map { index, page in
            RecognizedEntry(id: page.id.uuidString, pageNumber: showsNumbers ? page.number : nil, text: index < texts.count ? texts[index] : nil)
        }
    }

    /// Erkennt den Text von Seiten einer Notiz und legt ihn ab.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageIDs: Seiten.
    ///   - again: `true` erkennt auch Seiten neu, für die schon Text abgelegt ist.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Anzahl der Seiten, deren Text abgelegt wurde.
    @discardableResult
    static func recognizePages(noteID: UUID, pageIDs: [UUID], again: Bool, service: LibraryService) async -> Int {
        var done = 0
        for pageID in pageIDs {
            for slip in (try? await service.perform({ try $0.loadSlipNotes(noteID: noteID, pageID: pageID) })) ?? [] {
                let isKnown = try? await service.perform { try $0.hasSlipText(slip.id, noteID: noteID, pageID: pageID) }
                if again || isKnown == false {
                    await SearchIndexer.indexSlip(slip.id, noteID: noteID, pageID: pageID, service: service)
                }
            }
            if !again {
                // Nur wenn feststeht, dass kein Text abgelegt ist, wird erkannt. Lässt sich das gerade nicht sagen – der
                // Text eines anderen Geräts ist etwa noch nicht angekommen –, bleibt die Seite, wie sie ist (SW-78).
                let isKnown = try? await service.perform { try $0.loadRecognizedText(noteID: noteID, pageID: pageID) != nil }
                if isKnown != false {
                    continue
                }
            }
            if await SearchIndexer.indexPage(pageID, noteID: noteID, service: service) {
                done += 1
            }
        }
        return done
    }

    /// Erkannter Text einer Fläche: die Kacheln von oben nach unten, in einer Reihe von links nach rechts.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: ein Abschnitt für die ganze Fläche; sein Text ist `nil`, solange für eine Kachel noch nichts erkannt ist.
    static func boardEntries(boardID: UUID, service: LibraryService) async -> [RecognizedEntry] {
        let texts = try? await service.perform { store -> [String?] in
            // Ein Text, der fehlt, noch nicht geladen ist oder sich nicht lesen lässt, lässt den Abschnitt als „noch nicht
            // erkannt“ stehen; ob neu erkannt wird, entscheidet `recognizeTiles` am aufgefrischten Stand.
            try store.boardTileIDs(boardID).sorted { ($0.y, $0.x) < ($1.y, $1.x) }.map { try? store.loadTileText(boardID: boardID, tile: $0) }
        }
        guard let texts else {
            return [RecognizedEntry(id: boardID.uuidString, pageNumber: nil, text: nil)]
        }
        let isComplete = !texts.contains { $0 == nil }
        let joined = texts.compactMap { $0 }.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: "\n")
        return [RecognizedEntry(id: boardID.uuidString, pageNumber: nil, text: isComplete ? joined : nil)]
    }

    /// Erkennt die Handschrift der Kacheln einer Fläche und legt den Text ab.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - again: `true` erkennt auch Kacheln neu, für die schon Text abgelegt ist.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: Anzahl der Kacheln, deren Text abgelegt wurde.
    @discardableResult
    static func recognizeTiles(boardID: UUID, again: Bool, service: LibraryService) async -> Int {
        guard again else {
            return await SearchIndexer.indexMissingTiles(of: boardID, service: service)
        }
        let tiles = (try? await service.perform { try $0.boardTileIDs(boardID) }) ?? []
        var done = 0
        for tile in tiles {
            if await SearchIndexer.indexTile(tile, boardID: boardID, service: service) {
                done += 1
            }
        }
        return done
    }
}

/// Was das Blatt „Erkannter Text“ von Notiz oder Fläche braucht.
struct RecognizedTextSource {
    /// Umfang des gezeigten Texts.
    enum Scope: String, CaseIterable {
        /// Die gezeigte Seite.
        case page
        /// Die ganze Notiz, Seite für Seite.
        case document
    }

    /// `true`, wenn zwischen Seite und ganzer Notiz gewählt werden kann.
    let hasScopes: Bool
    /// Schreibt den Stand des Editors in die Ablage, bevor gelesen wird.
    let prepare: () async -> Void
    /// Liest die Abschnitte im gewünschten Umfang.
    let entries: (Scope) async -> [RecognizedEntry]
    /// Erkennt den Text im gewünschten Umfang; `true` erkennt auch schon Erkanntes neu.
    let recognize: (Scope, Bool) async -> Void

    /// Quelle für eine Notiz.
    ///
    /// - Parameter model: Zustand des Editors.
    /// - Returns: Quelle mit der gezeigten Seite und der ganzen Notiz.
    static func note(_ model: NoteEditorModel) -> RecognizedTextSource {
        let pages: (Scope) -> [(id: UUID, number: Int)] = { scope in
            let all = model.pageIDs.enumerated().map { (id: $1, number: $0 + 1) }
            return scope == .document ? all : all.filter { $0.id == model.currentPageID }
        }
        return RecognizedTextSource(
            hasScopes: true,
            prepare: { await model.flush() },
            entries: { scope in
                await RecognizedTextReader.pageEntries(noteID: model.noteID, pages: pages(scope), showsNumbers: scope == .document, service: model.service)
            },
            recognize: { scope, again in
                await RecognizedTextReader.recognizePages(noteID: model.noteID, pageIDs: pages(scope).map(\.id), again: again, service: model.service)
            }
        )
    }

    /// Quelle für ein Whiteboard: immer die ganze Fläche.
    ///
    /// - Parameter model: Zustand der Fläche.
    /// - Returns: Quelle ohne Wahl des Umfangs.
    static func board(_ model: BoardModel) -> RecognizedTextSource {
        RecognizedTextSource(
            hasScopes: false,
            prepare: { await model.flush() },
            entries: { _ in await RecognizedTextReader.boardEntries(boardID: model.boardID, service: model.service) },
            recognize: { _, again in await RecognizedTextReader.recognizeTiles(boardID: model.boardID, again: again, service: model.service) }
        )
    }
}

/// Zustand des Blatts „Erkannter Text“.
@Observable
final class RecognizedTextModel {
    /// Quelle des Texts.
    @ObservationIgnored let source: RecognizedTextSource
    /// Gezeigter Umfang.
    var scope: RecognizedTextSource.Scope
    /// Gezeigte Abschnitte.
    private(set) var entries: [RecognizedEntry] = []
    /// `true`, solange gelesen oder erkannt wird.
    private(set) var isWorking = false
    /// `true`, nachdem der Text in die Zwischenablage gelegt wurde – bis sich der Text ändert.
    private(set) var isCopied = false

    /// Legt den Zustand an.
    ///
    /// - Parameters:
    ///   - source: Quelle des Texts.
    ///   - scope: Umfang, mit dem das Blatt beginnt.
    init(source: RecognizedTextSource, scope: RecognizedTextSource.Scope = .page) {
        self.source = source
        self.scope = scope
    }

    /// Überschrift eines Abschnitts.
    ///
    /// - Parameter entry: Abschnitt.
    /// - Returns: „Seite n“ oder `nil`, wenn der Abschnitt keine Überschrift braucht.
    static func heading(of entry: RecognizedEntry) -> String? {
        entry.pageNumber.map { String(localized: "Seite \(String($0))") }
    }

    /// Der ganze gezeigte Text, wie er kopiert wird: je Seite die Seitennummer, darunter ihr Text.
    var text: String {
        entries.compactMap { entry -> String? in
            let body = (entry.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard let heading = Self.heading(of: entry) else {
                return body.isEmpty ? nil : body
            }
            return body.isEmpty ? heading : heading + "\n" + body
        }
        .joined(separator: "\n\n")
    }

    /// `true`, wenn es nichts zu kopieren gibt.
    var isEmpty: Bool {
        !entries.contains { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    /// Liest den Text im gewählten Umfang; ist für einen Abschnitt noch nichts erkannt, wird die Erkennung angestoßen.
    func load() async {
        isWorking = true
        isCopied = false
        await source.prepare()
        var found = await source.entries(scope)
        entries = found
        if found.contains(where: { $0.text == nil }) {
            await source.recognize(scope, false)
            found = await source.entries(scope)
            entries = found
        }
        isWorking = false
    }

    /// Erkennt den Text im gewählten Umfang neu.
    func recognizeAgain() async {
        isWorking = true
        isCopied = false
        await source.prepare()
        await source.recognize(scope, true)
        entries = await source.entries(scope)
        isWorking = false
    }

    /// Legt den gezeigten Text in die Zwischenablage.
    ///
    /// - Parameter pasteboard: Zwischenablage.
    func copy(to pasteboard: UIPasteboard = .general) {
        pasteboard.string = text
        isCopied = true
    }
}

/// Blatt „Erkannter Text“: auswählbarer Text, „Kopieren“ und „Neu erkennen“.
struct RecognizedTextSheet: View {
    /// Zustand des Blatts.
    @State private var model: RecognizedTextModel
    /// Schließt das Blatt.
    @Environment(\.dismiss) private var dismiss

    /// Legt das Blatt an.
    ///
    /// - Parameter source: Quelle des Texts (Notiz oder Fläche).
    init(source: RecognizedTextSource) {
        _model = State(initialValue: RecognizedTextModel(source: source))
    }

    /// Umschalter, Text und die Knöpfe „Neu erkennen“ und „Kopieren“.
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: WerkSpacing.large) {
                    if model.source.hasScopes {
                        Picker("Umfang", selection: $model.scope) {
                            Text("Diese Seite").tag(RecognizedTextSource.Scope.page)
                            Text("Ganze Notiz").tag(RecognizedTextSource.Scope.document)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("recognized.scope")
                    }
                    if model.isWorking {
                        HStack(spacing: WerkSpacing.regular) {
                            ProgressView()
                            Text("Text wird erkannt …")
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("recognized.progress")
                    }
                    ForEach(model.entries) { entry in
                        section(for: entry)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(WerkSpacing.large)
            }
            .werkBackground()
            .navigationTitle(Text("Erkannter Text"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fertig") {
                        dismiss()
                    }
                    .accessibilityIdentifier("recognized.done")
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        Task { await model.recognizeAgain() }
                    } label: {
                        Label("Neu erkennen", systemImage: "arrow.clockwise")
                    }
                    .disabled(model.isWorking)
                    .accessibilityIdentifier("recognized.again")
                    Button {
                        model.copy()
                    } label: {
                        if model.isCopied {
                            Label("Kopiert", systemImage: "checkmark")
                        } else {
                            Label("Kopieren", systemImage: "doc.on.doc")
                        }
                    }
                    .disabled(model.isWorking || model.isEmpty)
                    .accessibilityIdentifier("recognized.copy")
                }
            }
            .task(id: model.scope) {
                await model.load()
            }
        }
    }

    /// Abschnitt einer Seite bzw. der Fläche.
    ///
    /// - Parameter entry: Abschnitt.
    /// - Returns: Überschrift (in der ganzen Notiz die Seitennummer) und der auswählbare Text oder ein Hinweis, dass nichts erkannt ist.
    @ViewBuilder
    private func section(for entry: RecognizedEntry) -> some View {
        let body = (entry.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        VStack(alignment: .leading, spacing: WerkSpacing.xSmall) {
            if let heading = RecognizedTextModel.heading(of: entry) {
                Text(verbatim: heading)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
            }
            if !body.isEmpty {
                Text(verbatim: body)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("recognized.text")
            } else if entry.text == nil, model.isWorking {
                Text("Wird erkannt …")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("recognized.pending")
            } else if entry.text == nil {
                Text("Für diese Handschrift liegt noch kein erkannter Text vor.")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("recognized.missing")
            } else {
                Text("Kein Text erkannt.")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("recognized.none")
            }
        }
    }
}
