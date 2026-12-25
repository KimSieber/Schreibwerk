//
//  PDFReaderView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//
//  Zweck: Ansicht eines geöffneten PDF-Dokuments auf iPad und iPhone:
//  eine Seite zur Zeit, dieselbe Seitenleiste wie in der Notiz (ohne „Neue
//  Seite“), Seitenübersicht als Leiste oder Raster, Suche im Text der Datei,
//  Teilen über „Mehr“. Es gibt keine Stiftleiste und keine Aufträge.
//  - `PDFReaderView`: die Ansicht.
//  - `PDFOverview`: Seitenübersicht mit Miniaturen.
//  - `PDFLoadingCover`: Fortschritt beim Holen der Datei und Meldung.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, PDFReaderModel,
//  PDFPageView, EditorBars (PageBar), SearchHighlight (SearchMarkBar),
//  PageOverview (Anordnung), PageTurnHint, LibraryModel.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Ansicht eines geöffneten PDF-Dokuments.
struct PDFReaderView: View {
    /// Zustand der Bibliothek.
    let library: LibraryModel
    /// Zustand des Dokuments.
    @State private var model: PDFReaderModel
    /// Sichtbarkeit der Seitenleiste der Bibliothek.
    private let sidebar: SidebarState?
    /// Ausschnitt, mit dem nach dem Start fortgesetzt wird.
    private let startViewport: SheetViewport?
    /// Leiste der Seitenübersicht eingeblendet (iPad im Querformat); dieselbe Wahl wie in der Notiz.
    @AppStorage(PageOverview.stripKey) private var isStripShown = false
    /// Raster der Seitenübersicht eingeblendet.
    @State private var isGridShown = false
    /// Größe der Ansicht.
    @State private var areaSize = CGSize.zero
    /// Höhe der Leisten am oberen Rand.
    @State private var topBarHeight: CGFloat = 0
    /// Zielseite eines laufenden Zugs über den Rand.
    @State private var turnHint: PageTurnTarget?
    /// Datei, solange das Teilen-Blatt offen ist.
    @State private var sharedFile: ExportedFile?
    /// Breite der Darstellung.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Abschnitt der Szene.
    @Environment(\.scenePhase) private var scenePhase
    /// Schließt das Dokument.
    @Environment(\.dismiss) private var dismiss

    /// Legt die Ansicht an.
    ///
    /// - Parameters:
    ///   - documentID: Kennung des Dokuments.
    ///   - library: Zustand der Bibliothek.
    ///   - sidebar: Sichtbarkeit der Seitenleiste der Bibliothek.
    ///   - isResumed: `true`, wenn die App nach dem Start mit diesem Dokument fortsetzt.
    init(documentID: UUID, library: LibraryModel, sidebar: SidebarState? = nil, isResumed: Bool = false) {
        self.library = library
        self.sidebar = sidebar
        startViewport = isResumed ? library.resume.point?.viewport : nil
        let model = PDFReaderModel(documentID: documentID, files: library.pdfs.files)
        model.isResumed = isResumed
        _model = State(initialValue: model)
    }

    /// Titel des Dokuments.
    private var title: String {
        model.note?.title ?? library.snapshot.note(model.documentID)?.title ?? ""
    }

    /// Form der Seitenübersicht auf dieser Fläche.
    private var overviewLayout: PageOverviewLayout {
        PageOverview.layout(isPad: !PageCanvasView.hasBottomBar, size: areaSize, isCompact: horizontalSizeClass == .compact)
    }

    /// `true`, wenn die Leiste der Seitenübersicht zu sehen ist.
    private var isStripVisible: Bool {
        model.isLoaded && NoteEditorView.isStripVisible(isChosen: isStripShown, layout: overviewLayout, isSidebarHidden: sidebar?.isHidden ?? true)
    }

    /// `true`, wenn das Raster der Seitenübersicht die Seite verdeckt.
    private var isGridVisible: Bool {
        isGridShown && overviewLayout == .grid
    }

    /// Blendet die Seitenübersicht ein oder aus.
    private func toggleOverview() {
        withAnimation(WerkAnimation.standard) {
            switch overviewLayout {
            case .grid:
                isGridShown.toggle()
            case .strip:
                isStripShown = !isStripVisible
                if isStripShown {
                    sidebar?.hide()
                }
            }
        }
    }

    /// Reagiert auf einen Zug über den Rand.
    ///
    /// - Parameters:
    ///   - direction: Richtung oder `nil`.
    ///   - isReleased: `true` beim Loslassen.
    private func pull(_ direction: PageTurnDirection?, isReleased: Bool) {
        turnHint = isReleased ? nil : direction.flatMap { model.turnTarget($0) }
        if isReleased, let direction {
            Task { await model.turn(direction) }
        }
    }

    /// Seitenleiste ohne „Neue Seite“.
    private var pageBar: some View {
        PageBar(model: model, isOverviewShown: isStripVisible || isGridVisible, toggleOverview: toggleOverview)
    }

    /// Seite mit Leisten, daneben oder darüber die Seitenübersicht.
    var body: some View {
        HStack(spacing: 0) {
            if isStripVisible {
                PDFOverview(model: model, layout: .strip, width: PageOverview.stripWidth) {
                    withAnimation(WerkAnimation.standard) {
                        isStripShown = false
                    }
                }
                .frame(width: PageOverview.stripWidth)
                .transition(.move(edge: .leading))
                Divider()
                    .ignoresSafeArea(.container, edges: .bottom)
            }
            pageArea
        }
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { size in
            areaSize = size
        }
        .werkBackground()
        .navigationTitle(Text(verbatim: title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            toolbarContent
        }
        .task {
            await model.open()
            model.startWatching()
        }
        .onDisappear {
            model.close()
        }
        .onChange(of: model.isResumeMissing) { _, isMissing in
            if isMissing {
                dismiss()
            }
        }
        .onChange(of: model.isGone) { _, isGone in
            if isGone {
                library.errorMessage = String(localized: "Dieses PDF wurde auf einem anderen Gerät gelöscht oder in den Papierkorb gelegt.")
                dismiss()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.startWatching()
                Task { await model.syncFromStorage() }
            } else {
                model.stopWatching()
            }
        }
        // Dialog: pdf.blatt.teilen
        .sheet(item: $sharedFile) { file in
            ActivityView(items: [file.url])
        }
    }

    /// Seite mit Leisten und Übersicht im Raster.
    private var pageArea: some View {
        ZStack {
            PDFPageCanvas(
                model: model, topCover: topBarHeight, bottomCover: PageCanvasView.hasBottomBar ? 72 : 0, startViewport: startViewport,
                onViewport: { [library, model] in library.resume.note($0, of: model.documentID) },
                onPull: { pull($0, isReleased: $1) }
            )
            .ignoresSafeArea(.container, edges: .bottom)
            .accessibilityHidden(isGridVisible || !model.isLoaded)
            if isGridVisible, model.isLoaded {
                PDFOverview(model: model, layout: .grid, width: areaSize.width) {
                    withAnimation(WerkAnimation.standard) {
                        isGridShown = false
                    }
                }
                .padding(.top, PageCanvasView.hasBottomBar ? 0 : topBarHeight)
                .ignoresSafeArea(.container, edges: .bottom)
                .transition(.opacity)
            } else {
                PageTurnHint(target: turnHint)
            }
            VStack(spacing: WerkSpacing.regular) {
                VStack(spacing: WerkSpacing.small) {
                    if !PageCanvasView.hasBottomBar {
                        pageBar
                    }
                    if model.search.isOpen, !isGridVisible {
                        SearchMarkBar(model: model)
                    }
                }
                .padding(.vertical, PageCanvasView.hasBottomBar && !model.search.isOpen ? 0 : WerkSpacing.small)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { height in
                    topBarHeight = height
                }
                Spacer(minLength: 0)
                if PageCanvasView.hasBottomBar {
                    pageBar
                        .padding(.bottom, WerkSpacing.large)
                }
            }
            if !model.isLoaded {
                // Beim Schließen bricht das Modell das Holen ab.
                PDFLoadingCover(phase: model.phase, cancel: dismiss.callAsFunction) {
                    Task { await model.open() }
                }
            }
        }
    }

    /// Stellt die PDF-Datei zum Teilen bereit und öffnet das Teilen-Blatt; scheitert das, erscheint die Meldung.
    private func share() {
        do {
            sharedFile = ExportedFile(url: try model.shareFile())
        } catch {
            library.errorMessage = ErrorText.message(for: error)
        }
    }

    /// Leiste: Suche und „Mehr“ mit Teilen.
    @ToolbarContentBuilder private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                model.search.isOpen ? model.closeSearch() : model.search.open()
            } label: {
                Label("In der PDF-Datei suchen", systemImage: "magnifyingglass")
            }
            .disabled(!model.isLoaded || isGridVisible)
            .accessibilityAddTraits(model.search.isOpen ? .isSelected : [])
            .accessibilityIdentifier("pdf.search")
        }
        ToolbarItem(placement: .topBarTrailing) {
            // Dialog: pdf.menue.mehr
            Menu {
                Button(action: share) {
                    Label("PDF teilen", systemImage: "square.and.arrow.up")
                }
                .disabled(!model.isLoaded)
                .accessibilityIdentifier("pdf.share")
            } label: {
                Label("Mehr", systemImage: "ellipsis.circle")
            }
            .accessibilityIdentifier("pdf.more")
        }
    }
}

/// Seitenübersicht eines PDF-Dokuments: Ein Tipp zeigt die Seite.
struct PDFOverview: View {
    /// Zustand des Dokuments.
    let model: PDFReaderModel
    /// Leiste oder Raster.
    let layout: PageOverviewLayout
    /// Breite der Übersicht.
    let width: CGFloat
    /// Blendet die Übersicht aus.
    let onClose: () -> Void

    /// Kopfzeile und Miniaturen.
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if layout == .grid {
                    Text("Seiten")
                        .font(.headline)
                }
                Spacer(minLength: 0)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Seitenübersicht schließen"))
                .accessibilityIdentifier("pdf.overview.close")
            }
            .padding(.horizontal, WerkSpacing.regular)
            .padding(.vertical, WerkSpacing.small)
            Divider()
            ScrollViewReader { reader in
                ScrollView {
                    LazyVGrid(columns: columns, spacing: WerkSpacing.large) {
                        ForEach(0..<model.pageCount, id: \.self) { index in
                            cell(index)
                                .id(index)
                        }
                    }
                    .padding(layout == .strip ? WerkSpacing.regular : WerkSpacing.xLarge)
                    .padding(.bottom, layout == .grid ? PageOverview.gridBottomSpace : 0)
                }
                .onAppear {
                    reader.scrollTo(model.pageIndex, anchor: .center)
                }
                .onChange(of: model.pageIndex) { _, index in
                    withAnimation(WerkAnimation.standard) {
                        reader.scrollTo(index, anchor: .center)
                    }
                }
            }
        }
        .werkBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pdf.overview")
    }

    /// Spalten: eine in der Leiste, zwei oder drei im Raster.
    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: WerkSpacing.xLarge, alignment: .top),
            count: layout == .strip ? 1 : PageOverview.columnCount(for: width)
        )
    }

    /// Miniatur einer Seite mit ihrer Nummer.
    ///
    /// - Parameter index: Position ab 0.
    /// - Returns: Knopf, der die Seite zeigt.
    private func cell(_ index: Int) -> some View {
        let isCurrent = index == model.pageIndex
        return Button {
            Task {
                await model.goToPage(index)
                if layout == .grid {
                    onClose()
                }
            }
        } label: {
            VStack(spacing: WerkSpacing.small) {
                PDFThumbnail(model: model, index: index)
                    .overlay(
                        RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous)
                            .stroke(WerkTheme.accent, lineWidth: isCurrent ? 2.5 : 0)
                    )
                    .shadow(color: .black.opacity(0.14), radius: 3, y: 1)
                Text(verbatim: "\(index + 1)")
                    .font(.caption.monospacedDigit().weight(isCurrent ? .semibold : .regular))
                    .foregroundStyle(isCurrent ? WerkTheme.accent : Color.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Seite \(String(index + 1))"))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityIdentifier("pdf.overview.page.\(index + 1)")
    }
}

/// Miniatur einer PDF-Seite; sie entsteht, wenn sie zu sehen ist.
struct PDFThumbnail: View {
    /// Zustand des Dokuments.
    let model: PDFReaderModel
    /// Position der Seite.
    let index: Int

    /// Gezeichnetes Bild.
    @State private var image: UIImage?

    /// Bild oder ein weißes Blatt, solange es entsteht.
    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                Color.white
                    .aspectRatio(max(model.pageSize.width, 1) / max(model.pageSize.height, 1), contentMode: .fit)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.small, style: .continuous))
        .task {
            image = await model.thumbnail(index)
        }
    }
}

/// Abdeckung, solange die Datei geholt wird oder wenn sie sich nicht zeigen lässt.
struct PDFLoadingCover: View {
    /// Abschnitt des Öffnens.
    let phase: PDFReaderModel.Phase
    /// Bricht ab und schließt das Dokument.
    let cancel: () -> Void
    /// Versucht es noch einmal.
    let retry: () -> Void

    /// Fortschritt mit „Abbrechen“ oder Meldung mit „Erneut versuchen“.
    var body: some View {
        VStack(spacing: WerkSpacing.large) {
            if case .failed(let message) = phase {
                Image(systemName: "exclamationmark.triangle")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(verbatim: message)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("pdf.failure")
                Button("Erneut versuchen", action: retry)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("pdf.retry")
            } else {
                if case .loading(let value?) = phase {
                    ProgressView(value: value)
                        .frame(maxWidth: 260)
                } else {
                    ProgressView()
                }
                Text("Wird geladen …")
                    .font(.headline)
                Text("Das geschieht nur beim ersten Öffnen auf diesem Gerät.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Abbrechen", action: cancel)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("pdf.loading.cancel")
            }
        }
        .padding(WerkSpacing.xLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .werkBackground()
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pdf.loading")
    }
}
