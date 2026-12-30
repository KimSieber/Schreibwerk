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
//    die Zeile öffnet das Fenster des Auftrags (SW-67); von dort geht es
//    zur Stelle in den Notizen. Ein Tipp in eine der Spalten Mo bis So
//    öffnet das Menü für die Priorität (SW-55).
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
    /// - Returns: Blatt mit Schatten; über jedem Eintrag liegen seine Tippflächen.
    private func sheet(rows: [AssignmentBookRow], layout: AssignmentBookLayout, number: Int, count: Int, width: CGFloat) -> some View {
        let scale = width / max(layout.pageSize.width, 1)
        let lines = AssignmentBook.firstLines(of: rows)
        return AssignmentBookSheet(rows: rows, layout: layout, style: model.listPaper.style, pageNumber: number, pageCount: count)
            .frame(width: width)
            .shadow(color: .black.opacity(0.16), radius: 6, y: 2)
            .overlay(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    if rows == [.hint] {
                        Color.clear
                            .frame(width: width, height: layout.pitch * CGFloat(AssignmentBookRow.hint.lineCount) * scale)
                            .offset(y: layout.lineFrame(0).minY * scale)
                            .accessibilityElement()
                            .accessibilityLabel(Text("Noch keine Aufträge."))
                            .accessibilityIdentifier("list.empty")
                    }
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        if case .entry(let entry) = row {
                            let number = Self.entryNumber(at: index, in: rows)
                            entryButton(for: entry, number: number, zone: layout.entryZone(line: lines[index], hasColumns: row.hasColumns), scale: scale)
                            if row.hasColumns {
                                ForEach(PlanWeekday.allCases, id: \.self) { weekday in
                                    planCell(for: entry, weekday: weekday, number: number, zone: layout.cell(weekday, line: lines[index]), scale: scale)
                                }
                            }
                        }
                    }
                }
            }
    }

    /// Tippfläche einer Zeile; sie öffnet das Fenster des Auftrags.
    ///
    /// - Parameters:
    ///   - entry: Eintrag.
    ///   - number: Nummer des Eintrags auf der Listenseite, ab 1.
    ///   - zone: Tippfläche in Seitenpunkten.
    ///   - scale: Faktor von Seitenpunkten auf die Ansicht.
    /// - Returns: unsichtbarer Knopf an der Stelle des Eintrags.
    private func entryButton(for entry: AssignmentEntry, number: Int, zone: CGRect, scale: CGFloat) -> some View {
        Button {
            openedID = entry.assignment.id
        } label: {
            area(zone, scale: scale)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: AssignmentBookPainter.spokenText(for: entry.assignment)))
        .accessibilityHint(Text("Öffnet das Fenster des Auftrags"))
        .accessibilityIdentifier("list.entry.\(number)")
        // Dialog: editor.fenster.auftrag
        .popover(isPresented: openedBinding(entry.assignment.id)) {
            AssignmentWindow(
                board: model.assignments, pageID: entry.pageID, assignment: entry.assignment, isNew: false,
                place: AssignmentPlace(pageNumber: entry.pageNumber) {
                    Task { await model.showAssignment(entry) }
                }
            )
        }
        .offset(x: zone.minX * scale, y: zone.minY * scale)
    }

    /// Zelle eines Wochentags; sie öffnet das Menü mit den Prioritäten.
    ///
    /// - Parameters:
    ///   - entry: Eintrag.
    ///   - weekday: Wochentag.
    ///   - number: Nummer des Eintrags auf der Listenseite, ab 1.
    ///   - zone: Tippfläche in Seitenpunkten.
    ///   - scale: Faktor von Seitenpunkten auf die Ansicht.
    /// - Returns: unsichtbarer Menüknopf an der Stelle der Zelle.
    private func planCell(for entry: AssignmentEntry, weekday: PlanWeekday, number: Int, zone: CGRect, scale: CGFloat) -> some View {
        let current = entry.assignment.weekPlan[weekday]
        // Dialog: auftragsliste.menue.prioritaet
        return Menu {
            Section(AssignmentBookPainter.name(of: weekday)) {
                ForEach(PlanPriority.allCases, id: \.self) { priority in
                    planButton(priority, title: String(priority.rawValue), isChosen: priority == current, for: entry, weekday: weekday)
                }
                planButton(nil, title: String(localized: "Leer"), isChosen: current == nil, for: entry, weekday: weekday)
            }
        } label: {
            area(zone, scale: scale)
        }
        .menuOrder(.fixed)
        .accessibilityLabel(Text(verbatim: AssignmentBookPainter.title(of: entry.assignment) + ", " + AssignmentBookPainter.name(of: weekday)))
        .accessibilityValue(Text(verbatim: current.map { String(localized: "Priorität \(String($0.rawValue))") } ?? String(localized: "Leer")))
        .accessibilityIdentifier("list.plan.\(number).\(weekday.rawValue)")
        .offset(x: zone.minX * scale, y: zone.minY * scale)
    }

    /// Eintrag im Menü einer Zelle.
    ///
    /// - Parameters:
    ///   - priority: Priorität oder `nil` für „Leer“.
    ///   - title: Beschriftung.
    ///   - isChosen: `true` für den geltenden Stand; er trägt einen Haken.
    ///   - entry: Eintrag.
    ///   - weekday: Wochentag.
    /// - Returns: Knopf.
    private func planButton(_ priority: PlanPriority?, title: String, isChosen: Bool, for entry: AssignmentEntry, weekday: PlanWeekday) -> some View {
        Button {
            model.assignments.plan(priority, on: weekday, for: entry.assignment, pageID: entry.pageID)
        } label: {
            if isChosen {
                Label(title, systemImage: "checkmark")
            } else {
                Text(verbatim: title)
            }
        }
        // Ohne Kennung: Einträge unter der Überschrift eines Menüs gibt das System ohne sie weiter.
        // Oberflächentests sprechen sie über die Beschriftung an.
    }

    /// Unsichtbare Fläche in der Größe einer Tippfläche.
    ///
    /// - Parameters:
    ///   - zone: Tippfläche in Seitenpunkten.
    ///   - scale: Faktor von Seitenpunkten auf die Ansicht.
    /// - Returns: Fläche, die Tipps annimmt.
    private func area(_ zone: CGRect, scale: CGFloat) -> some View {
        Color.clear
            .frame(width: zone.width * scale, height: zone.height * scale)
            .contentShape(Rectangle())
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
