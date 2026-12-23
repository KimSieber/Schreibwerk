//
//  AssignmentBookView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.3)
//
//  Zweck: Auftragsliste als erste Seite eines Notizbuchs.
//  - `AssignmentBookSheet`: eine Listenseite als Blatt in beliebiger
//    Breite (Editor, Miniatur der Seitenübersicht).
//  - `AssignmentBookView`: die Listenseite im Editor – eingepasst in die
//    Breite, verschiebbar, mit zwei Fingern vergrößerbar. Ein Tipp auf
//    die Zeile öffnet die Seite des Auftrags und hebt sein Zeichen
//    hervor; ein Tipp auf das Zeichen öffnet das Fenster des Auftrags.
//
//  Die Seite wird erzeugt, nicht gespeichert, und lässt sich nicht
//  beschreiben.
//
//  Abgrenzung: Inhalt und Lage der Zeilen → Kern (AssignmentBook); das
//  Zeichnen → AssignmentBookPainter; Blättern und Zustand →
//  NoteEditorModel.
//
//  Abhängigkeiten: SwiftUI, UIKit, SchreibwerkKern, WerkDesign,
//  NoteEditorModel, AssignmentBookPainter, AssignmentWindow.
//

import SchreibwerkKern
import SwiftUI
import UIKit
import WerkDesign

/// Eine Seite der Auftragsliste als Blatt.
struct AssignmentBookSheet: View {
    /// Zeilen dieser Listenseite.
    let rows: [AssignmentBookRow]
    /// Lage der Zeilen.
    let layout: AssignmentBookLayout
    /// Lineatur des Notizbuchs.
    let style: PaperStyle
    /// Nummer der Listenseite ab 1.
    var pageNumber = 1
    /// Anzahl der Listenseiten.
    var pageCount = 1

    /// Gezeichnetes Blatt im Seitenverhältnis des Papiers.
    var body: some View {
        Canvas { context, size in
            let scale = size.width / max(layout.pageSize.width, 1)
            context.withCGContext { cgContext in
                cgContext.scaleBy(x: scale, y: scale)
                UIGraphicsPushContext(cgContext)
                AssignmentBookPainter.draw(rows, layout: layout, style: style, pageNumber: pageNumber, pageCount: pageCount, in: cgContext)
                UIGraphicsPopContext()
            }
        }
        .aspectRatio(layout.pageSize.width / max(layout.pageSize.height, 1), contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Auftragsliste im Editor.
struct AssignmentBookView: View {
    /// Kleinste und größte Vergrößerung gegenüber der eingepassten Breite.
    static let zoomRange: ClosedRange<CGFloat> = 1...3
    /// Rand um das Blatt in Punkt.
    static let edge: CGFloat = 16
    /// Platz unter dem Blatt in Punkt: auf dem iPhone für die Seitenleiste.
    static let bottomSpace: CGFloat = PageCanvasView.hasBottomBar ? 84 : 24

    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel
    /// Zugang zur Zeichenfläche; dort steht, was ein Zug über den Rand aufschlägt.
    var proxy: CanvasProxy?

    /// Vergrößerung gegenüber der eingepassten Breite.
    @State private var zoom: CGFloat = 1
    /// Lage des Blatts, waagerecht; beim Einpassen liegt es an beiden Rändern.
    @State private var edges = SheetEdges(offset: 0, lowest: 0, highest: 0)
    /// Vergrößerung zu Beginn der laufenden Geste.
    @State private var zoomAtStart: CGFloat?
    /// Auftrag, dessen Fenster offen ist.
    @State private var openedID: UUID?

    /// Breite des Blatts ohne Vergrößerung: so breit wie die Fläche, höchstens das Anderthalbfache der Seite.
    ///
    /// - Parameters:
    ///   - width: Breite der Fläche.
    ///   - pageWidth: Breite der Seite in Punkt.
    /// - Returns: Breite des Blatts in Punkt, mindestens 120.
    static func fittedWidth(in width: CGFloat, pageWidth: CGFloat) -> CGFloat {
        max(min(width - 2 * edge, pageWidth * 1.5), 120)
    }

    /// Begrenzt eine Vergrößerung auf den zulässigen Bereich.
    ///
    /// - Parameters:
    ///   - start: Vergrößerung zu Beginn der Geste.
    ///   - magnification: Faktor der Geste.
    /// - Returns: neue Vergrößerung.
    static func zoomed(from start: CGFloat, by magnification: CGFloat) -> CGFloat {
        min(max(start * magnification, zoomRange.lowerBound), zoomRange.upperBound)
    }

    /// Nummer eines Eintrags unter den Einträgen der Listenseite, ab 1.
    ///
    /// - Parameters:
    ///   - index: Position der Zeile auf der Listenseite.
    ///   - rows: Zeilen der Listenseite.
    /// - Returns: Nummer für Kennungen der Oberflächentests.
    static func entryNumber(at index: Int, in rows: [AssignmentBookRow]) -> Int {
        rows.prefix(index + 1).filter { row in
            if case .entry = row {
                return true
            }
            return false
        }.count
    }

    /// Blatt auf getönter Fläche, verschiebbar und vergrößerbar.
    var body: some View {
        let layout = model.listLayout
        let pages = model.listPages
        let shown = min(model.listPage ?? 0, pages.count - 1)
        GeometryReader { geometry in
            let width = Self.fittedWidth(in: geometry.size.width, pageWidth: layout.pageSize.width) * zoom
            ScrollView([.vertical, .horizontal]) {
                sheet(rows: pages[shown], layout: layout, number: shown + 1, count: pages.count, width: width)
                    .padding(.horizontal, Self.edge)
                    .padding(.top, Self.edge)
                    .padding(.bottom, Self.bottomSpace)
                    .frame(minWidth: geometry.size.width, minHeight: geometry.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
            .onScrollGeometryChange(for: SheetEdges.self) { scroll in
                SheetEdges(
                    offset: scroll.contentOffset.x, lowest: -scroll.contentInsets.leading,
                    highest: scroll.contentSize.width + scroll.contentInsets.trailing - scroll.containerSize.width
                )
            } action: { _, changed in
                edges = changed
            }
            .modifier(PullToTurn(edges: edges, onPull: pull))
        }
        .background(WerkTheme.background)
        .simultaneousGesture(
            MagnifyGesture()
                .onChanged { value in
                    let start = zoomAtStart ?? zoom
                    zoomAtStart = start
                    zoom = Self.zoomed(from: start, by: value.magnification)
                }
                .onEnded { _ in
                    zoomAtStart = nil
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("list.page")
        .accessibilityLabel(Text("Auftragsliste"))
        .task(id: model.assignments.listVersion) {
            await model.reloadList()
        }
    }

    /// Verarbeitet einen Zug über den Rand der Liste: Der Rand nennt die Zielseite, das Loslassen blättert (SW-54).
    ///
    /// - Parameters:
    ///   - direction: Richtung oder `nil`.
    ///   - isReleased: `true` beim Loslassen.
    func pull(_ direction: PageTurnDirection?, isReleased: Bool) {
        let target = direction.flatMap { model.turnTarget($0) }
        let hint = isReleased ? nil : target
        if proxy?.turnHint != hint {
            proxy?.turnHint = hint
        }
        if isReleased, let direction, target != nil {
            Task { await model.turn(direction) }
        }
    }

    /// Blatt mit den Tippflächen der Einträge.
    ///
    /// - Parameters:
    ///   - rows: Zeilen der Listenseite.
    ///   - layout: Lage der Zeilen.
    ///   - number: Nummer der Listenseite ab 1.
    ///   - count: Anzahl der Listenseiten.
    ///   - width: Breite des Blatts in Punkt.
    /// - Returns: Blatt mit Schatten; über jedem Eintrag liegen die Tippflächen für Zeichen und Text.
    private func sheet(rows: [AssignmentBookRow], layout: AssignmentBookLayout, number: Int, count: Int, width: CGFloat) -> some View {
        let scale = width / max(layout.pageSize.width, 1)
        return AssignmentBookSheet(rows: rows, layout: layout, style: model.listPaper.style, pageNumber: number, pageCount: count)
            .frame(width: width)
            .shadow(color: .black.opacity(0.16), radius: 6, y: 2)
            .overlay(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    if rows == [.hint] {
                        Color.clear
                            .frame(width: width, height: layout.rowHeight * 3 * scale)
                            .offset(y: layout.rowFrame(0).minY * scale)
                            .accessibilityElement()
                            .accessibilityLabel(Text("Noch keine Aufträge."))
                            .accessibilityIdentifier("list.empty")
                    }
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        if case .entry(let entry) = row {
                            zones(for: entry, row: index, number: Self.entryNumber(at: index, in: rows), layout: layout, scale: scale)
                        }
                    }
                }
            }
    }

    /// Tippflächen eines Eintrags: links das Zeichen, rechts der Text.
    ///
    /// - Parameters:
    ///   - entry: Eintrag.
    ///   - row: Position der Zeile auf der Listenseite.
    ///   - number: Nummer des Eintrags auf der Listenseite, ab 1.
    ///   - layout: Lage der Zeilen.
    ///   - scale: Faktor von Seitenpunkten auf die Ansicht.
    /// - Returns: zwei unsichtbare Knöpfe an der Stelle des Eintrags.
    @ViewBuilder
    private func zones(for entry: AssignmentEntry, row: Int, number: Int, layout: AssignmentBookLayout, scale: CGFloat) -> some View {
        let sign = layout.signZone(row: row), text = layout.textZone(row: row)
        Button {
            openedID = entry.assignment.id
        } label: {
            Color.clear
                .frame(width: sign.width * scale, height: sign.height * scale)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(x: sign.minX * scale, y: sign.minY * scale)
        .accessibilityLabel(Text(entry.assignment.kind == .own ? "Auftrag" : "Delegation"))
        .accessibilityHint(Text("Öffnet das Fenster des Auftrags"))
        .accessibilityIdentifier("list.sign.\(number)")
        // Dialog: editor.fenster.auftrag
        .popover(isPresented: openedBinding(entry.assignment.id)) {
            AssignmentWindow(board: model.assignments, pageID: entry.pageID, assignment: entry.assignment, isNew: false)
        }
        Button {
            Task { await model.showAssignment(entry) }
        } label: {
            Color.clear
                .frame(width: text.width * scale, height: text.height * scale)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(x: text.minX * scale, y: text.minY * scale)
        .accessibilityLabel(Text(verbatim: AssignmentBookPainter.spokenText(for: entry)))
        .accessibilityHint(Text("Öffnet die Seite des Auftrags"))
        .accessibilityIdentifier("list.entry.\(number)")
    }

    /// Bindung für das Fenster eines Auftrags.
    ///
    /// - Parameter id: Kennung des Auftrags.
    /// - Returns: Bindung, die genau für diesen Auftrag offen ist.
    private func openedBinding(_ id: UUID) -> Binding<Bool> {
        Binding(
            get: { openedID == id },
            set: { isShown in
                if !isShown, openedID == id {
                    openedID = nil
                }
            }
        )
    }
}
