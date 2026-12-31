//
//  PageOverview.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.4; ersetzt das Blatt PageOverviewSheet)
//  Geändert: 15.12.2026 (v0.2.2: Rückfrage zum Löschen hängt an der
//  betroffenen Miniatur und nennt die Seite; fehlende Vorschaubilder
//  werden beim Einblenden nachgezeichnet; v0.2.3: Auftragsliste des
//  Notizbuchs als erste Miniatur)
//
//  Zweck: Seitenübersicht der geöffneten Notiz, die man ein- und
//  ausblendet.
//  - iPad im Querformat: Leiste am linken Rand mit den Miniaturen
//    untereinander; rechts bleibt das Blatt. Ein Tipp auf eine Miniatur
//    zeigt die Seite, die Übersicht bleibt stehen.
//  - iPad im Hochformat, schmale Fenster und iPhone: Raster aus
//    Miniaturen in zwei oder drei Spalten anstelle des Blatts. Ein Tipp
//    öffnet die Seite und blendet die Übersicht aus.
//  - In beiden Formen: Seiten durch Ziehen auf eine andere Seite
//    verschieben, über das Kontextmenü duplizieren, verschieben und (mit
//    Rückfrage) löschen; neue Seite hinter der aktuellen (Knopf „+“) oder
//    hinter einer beliebigen Seite (Kontextmenü) einfügen. Die aktuelle
//    Seite ist hervorgehoben; gezeigt werden die abgelegten Vorschaubilder,
//    ohne Vorschaubild das Papier der Seite selbst.
//  - Notizbücher: Die erste Miniatur ist die erzeugte Auftragsliste – mit
//    eigenem Kennzeichen, ohne Seitenzahl, ohne Kontextmenü, nicht
//    verschiebbar. Ein Tipp schlägt sie auf.
//  - Löschen: Die Rückfrage hängt an der Miniatur der Seite, die gelöscht
//    wird, und nennt ihre Nummer; die Miniatur ist solange rot markiert.
//
//  Gezogene Seiten gelten nur innerhalb der App (`DraggedPage`); in
//  andere Apps lässt sich keine Seite ziehen.
//
//  Abhängigkeiten: SwiftUI, CoreTransferable, SchreibwerkKern, WerkDesign,
//  NoteEditorModel, PagePreview (NoteCard).
//

import CoreTransferable
import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Seite, die in der Übersicht gezogen wird; nur innerhalb der App gültig.
struct DraggedPage: Transferable, Equatable {
    /// Kennung der Seite.
    let id: UUID

    /// Übergibt die Kennung als Text; andere Apps bekommen die gezogene Seite nicht zu sehen.
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: { (page: DraggedPage) in page.id.uuidString }, importing: { text in try DraggedPage(text: text) })
            .visibility(.ownProcess)
    }

    /// Legt die gezogene Seite an.
    ///
    /// - Parameter id: Kennung der Seite.
    init(id: UUID) {
        self.id = id
    }

    /// Liest die gezogene Seite aus dem übergebenen Text.
    ///
    /// - Parameter text: Kennung der Seite als Text.
    /// - Throws: `CocoaError(.coderInvalidValue)`, wenn der Text keine Kennung ist.
    init(text: String) throws {
        guard let id = UUID(uuidString: text) else {
            throw CocoaError(.coderInvalidValue)
        }
        self.id = id
    }
}

/// Form der Seitenübersicht.
enum PageOverviewLayout: Equatable {
    /// Leiste am linken Rand neben dem Blatt.
    case strip
    /// Raster anstelle des Blatts.
    case grid
}

/// Seitenübersicht der geöffneten Notiz.
struct PageOverview: View {
    /// Schlüssel der Einstellung „Leiste eingeblendet“ (je Gerät).
    nonisolated static let stripKey = "editor.pageStrip"
    /// Breite der Leiste am linken Rand in Punkt.
    static let stripWidth: CGFloat = 164
    /// Breite, ab der das Raster drei statt zwei Spalten hat.
    static let wideGridWidth: CGFloat = 520
    /// Freiraum am unteren Rand des Rasters: auf dem iPhone für die Seitenleiste.
    static let gridBottomSpace: CGFloat = PageCanvasView.hasBottomBar ? 96 : 24

    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel
    /// Form der Übersicht.
    let layout: PageOverviewLayout
    /// Breite der Fläche, die das Raster füllt.
    var width: CGFloat = 0
    /// Blendet die Übersicht aus.
    let onClose: () -> Void

    /// Seite, deren Löschen bestätigt werden soll.
    @State private var pageToDelete: UUID?
    /// Seite, über der gerade eine gezogene Seite schwebt.
    @State private var dropTarget: UUID?

    /// Wählt die Form der Übersicht.
    ///
    /// - Parameters:
    ///   - isPad: `true` auf dem iPad.
    ///   - size: Größe der Fläche des Editors.
    ///   - isCompact: `true` bei schmaler Darstellung (geteilte Ansicht, iPhone).
    /// - Returns: Leiste auf dem iPad im Querformat bei voller Breite, sonst Raster.
    static func layout(isPad: Bool, size: CGSize, isCompact: Bool) -> PageOverviewLayout {
        isPad && !isCompact && size.width > size.height ? .strip : .grid
    }

    /// Anzahl der Spalten des Rasters.
    ///
    /// - Parameter width: Breite des Rasters in Punkt.
    /// - Returns: 2 bei schmaler, 3 bei breiter Fläche.
    static func columnCount(for width: CGFloat) -> Int {
        width < wideGridWidth ? 2 : 3
    }

    /// Position, an die eine gezogene Seite kommt, wenn sie auf einer anderen losgelassen wird.
    ///
    /// - Parameters:
    ///   - items: abgelegte Seiten; die erste ist die gezogene.
    ///   - target: Seite, auf der losgelassen wurde.
    ///   - pageIDs: Seiten der Notiz in ihrer Reihenfolge.
    /// - Returns: gezogene Seite, wenn sie zur Notiz gehört und nicht auf sich selbst losgelassen wurde; sonst `nil`.
    static func droppedPage(_ items: [DraggedPage], on target: UUID, in pageIDs: [UUID]) -> UUID? {
        guard let dragged = items.first?.id, dragged != target,
              pageIDs.contains(dragged), pageIDs.contains(target) else {
            return nil
        }
        return dragged
    }

    /// Kopfzeile, Miniaturen und Rückfrage zum Löschen.
    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollViewReader { reader in
                ScrollView {
                    pages
                        .padding(layout == .strip ? WerkSpacing.regular : WerkSpacing.xLarge)
                        .padding(.bottom, layout == .grid ? Self.gridBottomSpace : 0)
                }
                .onAppear {
                    if !model.isListShown {
                        reader.scrollTo(model.currentPageID, anchor: .center)
                    }
                }
                .onChange(of: model.isListShown) { _, isShown in
                    if isShown {
                        withAnimation(WerkAnimation.standard) {
                            reader.scrollTo("overview.list", anchor: .top)
                        }
                    }
                }
                .onChange(of: model.currentPageID) { _, pageID in
                    withAnimation(WerkAnimation.standard) {
                        reader.scrollTo(pageID, anchor: .center)
                    }
                }
            }
        }
        .werkBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("overview.panel")
        .task(id: PreviewTrigger(pageIDs: model.pageIDs, isReady: model.isLoaded && !model.isSuspended)) {
            await model.reloadList()
            await model.refreshPreviews()
        }
    }

    /// Anlass, fehlende Vorschaubilder nachzuzeichnen: die Seitenfolge und ob die Notiz bereit ist.
    ///
    /// Grund: Auf dem iPad steht die Übersicht schon, während die Notiz noch lädt; die Seitenfolge
    /// allein löste das Nachzeichnen dann zu früh aus, und es geschah nichts.
    struct PreviewTrigger: Equatable {
        /// Seiten in ihrer Reihenfolge.
        let pageIDs: [UUID]
        /// `true`, sobald die Notiz geladen ist und der Zugriff auf die Ablage nicht ruht.
        let isReady: Bool
    }

    /// Frage vor dem Löschen einer Seite; nennt die Seite, um die es geht.
    ///
    /// - Parameter pageNumber: Nummer der Seite, gezählt ab 1.
    /// - Returns: Text der Rückfrage.
    static func deleteQuestion(pageNumber: Int) -> String {
        String(localized: "Seite \(String(pageNumber)) löschen?")
    }

    /// Kopfzeile: während der Auswahl deren Aktionen (SW-66), sonst neue Seite, Überschrift (im Raster) und Schließen.
    @ViewBuilder private var header: some View {
        if model.selection.isActive {
            PageSelectionBar(model: model, isNarrow: layout == .strip)
                .padding(.horizontal, WerkSpacing.regular)
        } else {
            plainHeader
        }
    }

    /// Kopfzeile außerhalb der Auswahl.
    private var plainHeader: some View {
        HStack(spacing: WerkSpacing.small) {
            headerButton("Neue Seite", systemImage: "plus", identifier: "overview.add") {
                Task { await model.addPage() }
            }
            Spacer(minLength: 0)
            if layout == .grid {
                Text("Seiten")
                    .font(.headline)
                Spacer(minLength: 0)
            }
            headerButton("Seitenübersicht schließen", systemImage: "xmark", identifier: "overview.close", action: onClose)
        }
        .padding(.horizontal, WerkSpacing.regular)
        .padding(.vertical, WerkSpacing.small)
    }

    /// Knopf der Kopfzeile.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - action: Aktion beim Tippen.
    /// - Returns: Knopf.
    private func headerButton(_ title: LocalizedStringKey, systemImage: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(identifier)
    }

    /// Miniaturen: untereinander in der Leiste, in Spalten im Raster.
    @ViewBuilder private var pages: some View {
        let cells = ForEach(Array(model.pageIDs.enumerated()), id: \.element) { index, pageID in
            cell(index: index, pageID: pageID)
                .id(pageID)
        }
        switch layout {
        case .strip:
            LazyVStack(spacing: WerkSpacing.large) {
                if model.hasList {
                    listCell
                }
                cells
            }
        case .grid:
            let columns = Array(
                repeating: GridItem(.flexible(), spacing: WerkSpacing.xLarge, alignment: .top),
                count: Self.columnCount(for: width)
            )
            LazyVGrid(columns: columns, spacing: WerkSpacing.xLarge) {
                if model.hasList {
                    listCell
                }
                cells
            }
        }
    }

    /// Zelle der Auftragsliste: erste Miniatur eines Notizbuchs, gekennzeichnet, ohne Kontextmenü und nicht verschiebbar.
    private var listCell: some View {
        let isCurrent = model.isListShown
        // Die Liste ist keine Seite der Ablage und nicht auswählbar.
        let isSelecting = model.selection.isActive
        return Button {
            Task {
                await model.showList()
                if layout == .grid {
                    onClose()
                }
            }
        } label: {
            VStack(spacing: WerkSpacing.small) {
                AssignmentBookSheet(
                    rows: model.listPages[0], layout: model.listLayout, style: model.listPaper.style, pageCount: model.listPages.count
                )
                .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous)
                        .stroke(WerkTheme.accent, lineWidth: isCurrent ? 2.5 : 0)
                )
                .shadow(color: .black.opacity(0.14), radius: 3, y: 1)
                Label("Aufträge", systemImage: "checklist")
                    .font(.caption.weight(isCurrent ? .semibold : .regular))
                    .foregroundStyle(isCurrent ? WerkTheme.accent : Color.secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Auftragsliste"))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityIdentifier("overview.list")
        .disabled(isSelecting)
        .opacity(isSelecting ? 0.45 : 1)
        .id("overview.list")
    }

    /// Bindung für die Rückfrage zum Löschen einer bestimmten Seite.
    ///
    /// - Parameter pageID: Kennung der Seite, an deren Miniatur die Rückfrage hängt.
    /// - Returns: Bindung, die genau für diese Seite offen ist.
    private func deleteBinding(for pageID: UUID) -> Binding<Bool> {
        Binding(
            get: { pageToDelete == pageID },
            set: { isShown in
                if !isShown, pageToDelete == pageID {
                    pageToDelete = nil
                }
            }
        )
    }

    /// Zeigt eine Seite; das Raster weicht danach dem Blatt.
    ///
    /// - Parameter index: Position der Seite.
    private func select(_ index: Int) {
        Task {
            await model.goToPage(index)
            if layout == .grid {
                onClose()
            }
        }
    }

    /// Setzt die gezogene Seite an die Stelle der Seite, auf der sie losgelassen wurde.
    ///
    /// - Parameters:
    ///   - items: abgelegte Seiten.
    ///   - target: Seite, auf der losgelassen wurde.
    /// - Returns: `true`, wenn die Seite verschoben wird.
    private func drop(_ items: [DraggedPage], on target: UUID) -> Bool {
        dropTarget = nil
        guard let dragged = Self.droppedPage(items, on: target, in: model.pageIDs) else {
            return false
        }
        Task { await model.movePage(dragged, onto: target) }
        return true
    }

    /// Einträge des Kontextmenüs einer Seite.
    ///
    /// - Parameters:
    ///   - index: Position der Seite.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Einträge.
    @ViewBuilder private func pageMenu(index: Int, pageID: UUID) -> some View {
        Button {
            model.selection.begin(with: pageID)
        } label: {
            Label("Auswählen", systemImage: "checkmark.circle")
        }
        .accessibilityIdentifier("overview.select")
        Button {
            Task { await model.addPage(after: pageID) }
        } label: {
            Label("Neue Seite dahinter", systemImage: "plus")
        }
        Button {
            Task { await model.duplicatePage(pageID) }
        } label: {
            Label("Seite duplizieren", systemImage: "plus.square.on.square")
        }
        Button {
            Task { await model.movePage(pageID, by: -1) }
        } label: {
            Label("Nach vorn", systemImage: layout == .strip ? "arrow.up" : "arrow.left")
        }
        .disabled(index == 0)
        Button {
            Task { await model.movePage(pageID, by: 1) }
        } label: {
            Label("Nach hinten", systemImage: layout == .strip ? "arrow.down" : "arrow.right")
        }
        .disabled(index >= model.pageCount - 1)
        if model.note?.kind == .notebook {
            // Dialog: uebersicht.menue.alsNotiz
            Menu {
                Button {
                    Task { await model.extractPage(pageID, isMove: true) }
                } label: {
                    Label("Verschieben", systemImage: "arrow.right.doc.on.clipboard")
                }
                .accessibilityIdentifier("overview.extract.move")
                Button {
                    Task { await model.extractPage(pageID, isMove: false) }
                } label: {
                    Label("Kopieren", systemImage: "doc.on.doc")
                }
                .accessibilityIdentifier("overview.extract.copy")
            } label: {
                Label("Als eigene Notiz", systemImage: "doc.badge.plus")
            }
        }
        Divider()
        Button(role: .destructive) {
            pageToDelete = pageID
        } label: {
            Label("Seite löschen", systemImage: "trash")
        }
    }

    /// Zelle einer Seite: Vorschau, Seitenzahl, Ziehen und Kontextmenü.
    ///
    /// - Parameters:
    ///   - index: Position der Seite.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Knopf, der die Seite zeigt.
    private func cell(index: Int, pageID: UUID) -> some View {
        let isCurrent = index == model.pageIndex && !model.isListShown
        let isTarget = dropTarget == pageID
        let isAsked = pageToDelete == pageID
        let isSelecting = model.selection.isActive, isChosen = model.selection.pageIDs.contains(pageID)
        return Button {
            if isSelecting {
                model.selection.toggle(pageID)
            } else {
                select(index)
            }
        } label: {
            VStack(spacing: WerkSpacing.small) {
                PagePreview(
                    noteID: model.noteID, pageID: pageID, paper: model.note?.defaultPaper ?? .standard,
                    stamp: model.previewStamp, service: model.service
                )
                .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous)
                        .stroke(WerkTheme.accent, lineWidth: isCurrent ? 2.5 : 0)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous)
                        .fill(WerkTheme.accent.opacity(isTarget ? 0.22 : 0))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous)
                        .fill(Color.red.opacity(isAsked ? 0.18 : 0))
                        .stroke(Color.red, lineWidth: isAsked ? 2.5 : 0)
                )
                .overlay(alignment: .topTrailing) {
                    if isSelecting {
                        Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(isChosen ? WerkTheme.accent : Color.secondary)
                            .background(Circle().fill(.white).padding(2))
                            .padding(WerkSpacing.small)
                            .accessibilityHidden(true)
                    }
                }
                .shadow(color: .black.opacity(0.14), radius: 3, y: 1)
                Text(verbatim: "\(index + 1)")
                    .font(.caption.monospacedDigit().weight(isCurrent ? .semibold : .regular))
                    .foregroundStyle(isCurrent ? WerkTheme.accent : Color.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Seite \(String(index + 1))"))
        .accessibilityValue(isAsked ? Text("Zum Löschen markiert") : isSelecting && isChosen ? Text("Gewählt") : Text(verbatim: ""))
        .accessibilityAddTraits((isSelecting ? isChosen : isCurrent) ? .isSelected : [])
        .accessibilityIdentifier("overview.page.\(index + 1)")
        .draggable(DraggedPage(id: pageID))
        .dropDestination(for: DraggedPage.self) { items, _ in
            drop(items, on: pageID)
        } isTargeted: { isOver in
            if isOver {
                dropTarget = pageID
            } else if dropTarget == pageID {
                dropTarget = nil
            }
        }
        // Dialog: uebersicht.kontextmenue.seite
        .contextMenu {
            if !isSelecting {
                pageMenu(index: index, pageID: pageID)
            }
        }
        // Die Rückfrage hängt an der Miniatur der Seite, die gelöscht wird, und nennt ihre Nummer.
        // Dialog: uebersicht.rueckfrage.seiteLoeschen
        .confirmationDialog(
            Text(verbatim: Self.deleteQuestion(pageNumber: index + 1)), isPresented: deleteBinding(for: pageID), titleVisibility: .visible
        ) {
            Button("Seite löschen", role: .destructive) {
                Task { await model.deletePage(pageID) }
            }
            .accessibilityIdentifier("overview.delete.confirm")
        } message: {
            Text("Das lässt sich nicht rückgängig machen.")
        }
    }
}
