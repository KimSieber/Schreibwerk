//
//  NoteEditorView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 12.12.2026 bis 18.12.2026 (v0.0.4 bis v0.3.5: siehe Entwicklungsdokumentationen)
//  Geändert: 22.12.2026 (v0.5.2: setzt nach dem Start an derselben Stelle fort, Sichern in einer Hintergrundaufgabe, SW-56)
//  Geändert: 25.12.2026 (v0.6.1: Hinweis auf nicht lesbare Handschrift, Meldung vor dem Teilen des PDF, SW-74)
//
//  Zweck: Geöffnete Notiz – Zeichenfläche der gezeigten Seite, darüber
//  die Stiftleiste (iPad), darunter die Seitenleiste; in der Leiste oben
//  Rückgängig und Wiederherstellen, Einfügen (Textfeld, Foto, Bild, PDF,
//  Seite), Papier der Seite und Export als PDF.
//
//  Seitenübersicht: auf dem iPad im Querformat eine Leiste links neben
//  dem Blatt (die Seitenleiste der Bibliothek ist währenddessen
//  ausgeblendet; ob die Leiste eingeblendet ist, merkt sich das Gerät),
//  sonst ein Raster anstelle des Blatts.
//
//  Auf dem iPhone wird nicht gezeichnet: Die Stiftleiste entfällt,
//  Textfelder und Bilder lassen sich dort immer bearbeiten.
//
//  Abhängigkeiten: SwiftUI, PhotosUI, UniformTypeIdentifiers,
//  SchreibwerkKern, WerkDesign, LibraryModel, NoteEditorModel,
//  ToolboxStore, PageCanvas, PenToolbar, PenRing, EditorBars,
//  PageOverview, SearchHighlight (SearchMarkBar), SidebarState,
//  LensStore, LensPanel.
//

import PhotosUI
import SchreibwerkKern
import SwiftUI
import UniformTypeIdentifiers
import WerkDesign

/// Geöffnete Notiz mit Zeichenfläche und Leisten.
struct NoteEditorView: View {
    /// Zustand der Bibliothek (für den Titel, solange die Notiz lädt).
    let library: LibraryModel

    /// Zustand der geöffneten Notiz.
    @State private var model: NoteEditorModel
    /// Zustand der Stiftleiste.
    @State private var toolbox = ToolboxStore()
    /// Zugang zur Zeichenfläche.
    @State private var proxy = CanvasProxy()
    /// Lineal eingeblendet.
    @State private var isRulerOn = false
    /// Leiste der Seitenübersicht eingeblendet (iPad im Querformat); das Gerät merkt sich die Wahl.
    @AppStorage(PageOverview.stripKey) private var isStripShown = false
    /// Raster der Seitenübersicht eingeblendet (Hochformat, schmale Fenster, iPhone).
    @State private var isGridShown = false
    /// Größe der Fläche des Editors.
    @State private var areaSize = CGSize.zero
    /// Höhe von Stiftleiste und Trefferleiste am oberen Rand der Fläche.
    @State private var topBarHeight: CGFloat = 0
    /// Sichtbarkeit der Seitenleiste der Bibliothek oder `nil`, wenn es keine gibt.
    private let sidebar: SidebarState?
    /// Breite der Darstellung (schmal in geteilter Ansicht und auf dem iPhone).
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Fotoauswahl offen.
    @State private var isPhotoPickerShown = false
    /// `true`, solange die Auswahl eines Symbols aus „Zeichnen lernen“ offen ist.
    @State private var isSymbolPickerShown = false
    /// Gewähltes Foto.
    @State private var pickedPhoto: PhotosPickerItem?
    /// `true`, solange das Blatt „Erkannter Text“ offen ist.
    @State private var isRecognizedTextShown = false
    /// Dateiauswahl offen.
    @State private var isFileImporterShown = false
    /// Art der Datei, die gerade gewählt wird.
    @State private var importKind = EditorInsertion.FileKind.image
    /// Adresse der exportierten PDF-Datei, solange das Teilen-Blatt offen ist.
    @State private var exportedFile: ExportedFile?
    /// Exportierte Datei, deren Teilen-Blatt wartet, bis die Meldung zum Export geschlossen ist (SW-74).
    @State private var heldExport: ExportedFile?
    /// `true`, solange exportiert wird.
    @State private var isExporting = false
    /// Listen der Aufträge offen.
    @State private var isAssignmentListShown = false
    /// Auftragsliste des Notizbuchs im PDF voranstellen; das Gerät merkt sich die Wahl.
    @AppStorage(NoteEditorView.exportListKey) private var exportsList = true
    /// Zustand der Lupe; beim Öffnen einer Notiz ist sie aus, beim Fortsetzen nach dem Start wie zuletzt.
    @State private var lens: LensStore
    /// `true`, wenn die App nach dem Start mit dieser Notiz fortsetzt.
    private let isResumed: Bool
    /// Ausschnitt, mit dem nach dem Start fortgesetzt wird, oder `nil`.
    private let startViewport: SheetViewport?
    /// Anmeldung zum Sichern beim Wechsel in den Hintergrund.
    @State private var saver: UUID?
    /// `true`, solange die Bildschirmtastatur zu sehen ist.
    @State private var isKeyboardShown = false
    /// Abschnitt der Szene (aktiv, im Hintergrund).
    @Environment(\.scenePhase) private var scenePhase
    /// Schließt die Notiz.
    @Environment(\.dismiss) private var dismiss

    /// Legt die Ansicht an.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - initialPageID: Seite, die zuerst gezeigt wird (z. B. die Fundstelle einer Suche), oder `nil`.
    ///   - initialAssignmentID: Auftrag, dessen Zeichen nach dem Öffnen hervorgehoben wird, oder `nil`.
    ///   - searchQuery: Suchtext, dessen Fundstellen hervorgehoben werden, oder `nil`.
    ///   - library: Zustand der Bibliothek; geänderte Notizen werden dorthin gemeldet.
    ///   - sidebar: Sichtbarkeit der Seitenleiste der Bibliothek; sie weicht der Leiste der Seitenübersicht.
    ///   - isResumed: `true`, wenn die App nach dem Start an derselben Stelle fortsetzt: Ausschnitt und Lupe wie zuletzt.
    init(
        noteID: UUID, initialPageID: UUID? = nil, initialAssignmentID: UUID? = nil, searchQuery: String? = nil,
        library: LibraryModel, sidebar: SidebarState? = nil, isResumed: Bool = false
    ) {
        self.library = library
        self.sidebar = sidebar
        self.isResumed = isResumed
        let point = isResumed ? library.resume.point : nil
        _lens = State(initialValue: LensStore(resumed: point?.lens))
        startViewport = point?.viewport
        _model = State(initialValue: NoteEditorModel(
            noteID: noteID, service: library.service, initialPageID: initialPageID,
            initialAssignmentID: initialAssignmentID, searchQuery: searchQuery,
            onNoteChange: { [weak library] note in
                library?.adopt(note)
            }
        ))
    }

    /// Schlüssel der Einstellung „Auftragsliste im PDF“ (je Gerät).
    nonisolated static let exportListKey = "editor.exportAssignmentList"

    /// `true` auf dem iPhone: ansehen und ergänzen, aber nicht zeichnen.
    private var isReadOnly: Bool {
        UIDevice.current.userInterfaceIdiom == .phone
    }

    /// Titel der Notiz.
    private var title: String {
        model.note?.title ?? library.snapshot.note(model.noteID)?.title ?? ""
    }

    /// Form, in der die Seitenübersicht auf dieser Fläche erscheint.
    private var overviewLayout: PageOverviewLayout {
        PageOverview.layout(isPad: !isReadOnly, size: areaSize, isCompact: horizontalSizeClass == .compact)
    }

    /// `true`, wenn die Leiste der Seitenübersicht zu sehen ist: gewählt, Querformat, Seitenleiste der Bibliothek ausgeblendet.
    private var isStripVisible: Bool {
        Self.isStripVisible(isChosen: isStripShown, layout: overviewLayout, isSidebarHidden: sidebar?.isHidden ?? true)
    }

    /// Entscheidet, ob die Leiste der Seitenübersicht zu sehen ist.
    ///
    /// - Parameters:
    ///   - isChosen: Der Nutzer hat die Leiste eingeblendet.
    ///   - layout: Form der Übersicht auf dieser Fläche.
    ///   - isSidebarHidden: Die Seitenleiste der Bibliothek ist ausgeblendet (oder es gibt keine).
    /// - Returns: `true` nur bei gewählter Leiste, Leistenform und ausgeblendeter Seitenleiste der Bibliothek.
    static func isStripVisible(isChosen: Bool, layout: PageOverviewLayout, isSidebarHidden: Bool) -> Bool {
        isChosen && layout == .strip && isSidebarHidden
    }

    /// `true`, wenn das Raster der Seitenübersicht das Blatt verdeckt.
    private var isGridVisible: Bool {
        isGridShown && overviewLayout == .grid
    }

    /// Blendet die Seitenübersicht in der passenden Form ein oder aus.
    ///
    /// Mit der Leiste weicht die Seitenleiste der Bibliothek.
    private func toggleOverview() {
        if !isGridShown, !isStripVisible {
            // Die Übersicht zeigt gespeicherte Vorschaubilder; was gerade geschrieben wurde, soll darin schon stehen.
            Task { await model.flush() }
        }
        withAnimation(WerkAnimation.standard) {
            switch overviewLayout {
            case .grid:
                if !isGridShown {
                    proxy.endSelection()
                }
                isGridShown.toggle()
            case .strip:
                if isStripVisible {
                    isStripShown = false
                } else {
                    isStripShown = true
                    sidebar?.hide()
                }
            }
        }
    }

    /// Seite, auf der die Lupe steht: Kennung, Größe und Lineatur (blank auf einer PDF-Seite).
    private var lensPage: LensStore.PageInfo? {
        model.page.map { LensStore.PageInfo(id: $0.id, size: $0.size.cgSize, style: $0.background == nil ? $0.paper.style : .blank) }
    }

    /// `true`, wenn die Lupenleiste zu sehen ist: eingeschaltet, nur auf dem iPad, nicht unter dem Raster der Seitenübersicht
    /// und nicht, solange die Bildschirmtastatur den Platz braucht.
    private var isLensPanelVisible: Bool {
        lens.isOn && !isReadOnly && !isGridVisible && !isKeyboardShown && !model.isListShown && !model.isDrawingUnreadable
    }

    /// `true`, solange die Auftragsliste des Notizbuchs anstelle des Blatts zu sehen ist.
    private var isListVisible: Bool {
        model.isListShown && !isGridVisible
    }

    /// `true`, solange das Blatt verdeckt ist: vom Raster der Seitenübersicht oder von der Auftragsliste.
    private var isSheetCovered: Bool {
        isGridVisible || model.isListShown
    }

    /// Schaltet die Lupe ein oder aus.
    private func toggleLens() {
        proxy.endSelection()
        withAnimation(WerkAnimation.standard) {
            lens.toggle()
        }
    }

    /// Prüft, ob die Bildschirmtastatur einen nennenswerten Teil des Bildschirms bedeckt.
    ///
    /// - Parameters:
    ///   - frame: Rahmen der Tastatur am Ende der Bewegung in Bildschirmkoordinaten oder `nil`.
    ///   - screenHeight: Höhe des Bildschirms.
    /// - Returns: `true` ab 120 Punkt sichtbarer Höhe; die schmale Leiste einer angeschlossenen Tastatur zählt nicht.
    static func keyboardCovers(_ frame: CGRect?, screenHeight: CGFloat) -> Bool {
        guard let frame else {
            return false
        }
        return screenHeight - frame.minY >= 120
    }

    /// Prüft anhand der Meldung des Systems, ob die Bildschirmtastatur einen nennenswerten Teil des Bildschirms bedeckt.
    ///
    /// Der Bildschirm steht in der Meldung selbst; fehlt er dort, gilt der Bildschirm der ersten Szene der App.
    ///
    /// - Parameter notification: Meldung über den künftigen Rahmen der Tastatur.
    /// - Returns: `true`, wenn die Tastatur ab 120 Punkt Höhe zu sehen sein wird.
    static func keyboardCovers(_ notification: Notification) -> Bool {
        let screen = (notification.object as? UIScreen)
            ?? UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.screen }.first
        guard let screen else {
            return false
        }
        let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
        return keyboardCovers(frame, screenHeight: screen.bounds.height)
    }

    /// Blatt mit Leisten und darunter die Lupenleiste.
    private var sheetColumn: some View {
        VStack(spacing: 0) {
            sheetArea
            if isLensPanelVisible {
                LensPanel(model: model, toolbox: toolbox, proxy: proxy, lens: lens)
                    .transition(.move(edge: .bottom))
            }
        }
        .ignoresSafeArea(.container, edges: isLensPanelVisible ? .bottom : [])
        .overlay {
            if model.isWaitingForStorage {
                LoadingCover()
            }
        }
    }

    /// Zeichenfläche mit Leisten, Blättern und Meldungen, daneben oder darüber die Seitenübersicht.
    var body: some View {
        HStack(spacing: 0) {
            if isStripVisible {
                PageOverview(model: model, layout: .strip) {
                    withAnimation(WerkAnimation.standard) {
                        isStripShown = false
                    }
                }
                .frame(width: PageOverview.stripWidth)
                .transition(.move(edge: .leading))
                Divider()
                    .ignoresSafeArea(.container, edges: .bottom)
            }
            sheetColumn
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
            connectPendingInput()
            connectResume()
            await model.open()
        }
        .onDisappear {
            // Erst die laufende Eingabe übernehmen – die Zeichenfläche gibt es beim Schließen womöglich schon nicht mehr.
            proxy.commitTyping()
            library.keeper.unregister(saver)
            library.keeper.finish { [model] in await model.close() }
        }
        .onChange(of: lens.resumePoint) { _, point in
            library.resume.note(point, of: model.noteID)
        }
        .onChange(of: model.isResumeMissing) { _, isMissing in
            if isMissing {
                dismiss()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                model.startWatching()
                Task { await model.syncFromStorage() }
            case .background:
                // Gesichert wird über die Anmeldung beim Wächter der Bibliothek, in einer Hintergrundaufgabe des Systems.
                model.stopWatching()
            default:
                library.keeper.finish { [model] in await model.flush() }
            }
        }
        // Dialog: editor.blatt.teilen
        .sheet(item: $exportedFile) { file in
            ActivityView(items: [file.url])
                // Die exportierte Datei wird nach dem Teilen nicht mehr gebraucht (SW-79).
                .onDisappear { ExportFiles.discard(file.url) }
        }
        // Dialog: editor.blatt.erkannterText
        .sheet(isPresented: $isRecognizedTextShown) {
            RecognizedTextSheet(source: .note(model))
        }
        .onChange(of: isSheetCovered) { _, isCovered in
            // Unter der Seitenübersicht oder der Auftragsliste lässt sich kein Ort antippen.
            if isCovered {
                proxy.cancelPlacing()
            }
        }
        .onChange(of: model.currentPageID) { _, _ in
            proxy.openedAssignment = nil
            proxy.closeRing()
        }
        .onChange(of: model.isListShown) { _, isShown in
            if isShown {
                proxy.endSelection()
                proxy.openedAssignment = nil
                proxy.closeRing()
            }
        }
        .onChange(of: lensPage, initial: true) { _, page in
            lens.show(page)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { notification in
            isKeyboardShown = Self.keyboardCovers(notification)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardShown = false
        }
        // Dialog: editor.blatt.auftraege
        .sheet(isPresented: $isAssignmentListShown) {
            if let note = model.note {
                AssignmentListView(board: model.assignments, note: note) { entry in
                    isGridShown = false
                    Task { await model.showAssignment(entry) }
                }
            }
        }
        // Dialog: editor.bildauswahl
        .photosPicker(isPresented: $isPhotoPickerShown, selection: $pickedPhoto, matching: .images)
        // Dialog: editor.blatt.symbol
        .sheet(isPresented: $isSymbolPickerShown) {
            SketchPickerSheet(choose: insertSymbol)
        }
        .onChange(of: pickedPhoto, photoPicked)
        // Dialog: editor.dateiauswahl
        .fileImporter(isPresented: $isFileImporterShown, allowedContentTypes: importKind == .pdf ? [.pdf] : [.image]) { result in
            let kind = importKind
            Task {
                await insertion.filePicked(result, as: kind)
            }
        }
        // Dialog: editor.hinweis.fehler
        .alert("Hinweis", isPresented: errorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(verbatim: model.errorMessage ?? "")
        }
        // Dialog: editor.hinweis.imPapierkorb
        .alert("Notiz im Papierkorb", isPresented: noticeBinding(.trashed)) {
            Button("Wiederherstellen") {
                Task { await model.restoreFromTrash() }
            }
            Button("Notiz schließen", role: .cancel) {
                dismiss()
            }
        } message: {
            Text("Diese Notiz wurde auf einem anderen Gerät in den Papierkorb gelegt. Deine Änderungen sind gespeichert.")
        }
        // Dialog: editor.hinweis.geloescht
        .alert("Notiz gelöscht", isPresented: noticeBinding(.deleted)) {
            Button("Behalten") {
                Task { await model.keepDeletedNote() }
            }
            Button("Notiz schließen", role: .destructive) {
                dismiss()
                Task { await library.reload() }
            }
        } message: {
            Text("Diese Notiz wurde auf einem anderen Gerät gelöscht. Du kannst sie mit dem Stand behalten, der auf diesem Gerät noch vorliegt.")
        }
    }

    /// Blatt mit Leisten; im Hochformat und auf dem iPhone liegt das Raster der Seitenübersicht darüber.
    private var sheetArea: some View {
        ZStack {
            PageCanvas(
                model: model, toolbox: toolbox, proxy: proxy, isRulerOn: isRulerOn, isReadOnly: isReadOnly,
                isCovered: isSheetCovered, topCover: topBarHeight, lens: lens
            )
                // Dialog: editor.fenster.auftrag
                .popover(item: Bindable(proxy).openedAssignment, attachmentAnchor: .rect(.rect(openedSignFrame)), arrowEdge: .leading) { opened in
                    assignmentWindow(opened)
                }
                .ignoresSafeArea(.container, edges: .bottom)
            if isListVisible {
                AssignmentBookView(model: model, proxy: proxy)
                    .padding(.top, PageCanvasView.hasBottomBar ? 0 : topBarHeight)
                    .ignoresSafeArea(.container, edges: .bottom)
                    .transition(.opacity)
            }
            if isGridVisible {
                PageOverview(model: model, layout: .grid, width: areaSize.width) {
                    withAnimation(WerkAnimation.standard) {
                        isGridShown = false
                    }
                }
                .padding(.top, PageCanvasView.hasBottomBar ? 0 : topBarHeight)
                .ignoresSafeArea(.container, edges: .bottom)
                .transition(.opacity)
            }
            if !isGridVisible {
                PageTurnHint(target: proxy.turnHint)
            }
            VStack(spacing: WerkSpacing.regular) {
                VStack(spacing: WerkSpacing.regular) {
                    if !isReadOnly, !isSheetCovered {
                        PenToolbar(
                            toolbox: toolbox, proxy: proxy, isRulerOn: $isRulerOn,
                            layout: toolbarLayout, isLensOn: lens.isOn, toggleLens: toggleLens
                        )
                        .padding(.top, WerkSpacing.regular)
                    }
                    upperRow
                }
                // Die Leisten am oberen Rand zählen als Rand der Anzeige: Das Blatt beginnt darunter (SW-31).
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { height in
                    topBarHeight = height
                }
                Spacer(minLength: 0)
                Group {
                    if toolbox.isShapeHintVisible, !isReadOnly, !isSheetCovered {
                        ShapeHint()
                    }
                }
                .animation(.easeInOut(duration: 0.25), value: toolbox.isShapeHintVisible)
                if model.isDrawingUnreadable, !isSheetCovered, !model.isListShown {
                    UnreadableHint()
                }
                if proxy.selectedElement != nil, !isSheetCovered {
                    ElementBar(proxy: proxy, toolbox: toolbox)
                        .padding(.bottom, PageCanvasView.hasBottomBar ? 0 : WerkSpacing.large)
                }
                if model.slips.selectedID != nil, !isSheetCovered {
                    SlipBar(model: model)
                        .padding(.bottom, PageCanvasView.hasBottomBar ? 0 : WerkSpacing.large)
                }
                // Dialog: editor.hinweis.zettelSeite
                SlipNoticeBar(model: model)
                    .padding(.bottom, PageCanvasView.hasBottomBar ? 0 : WerkSpacing.xLarge)
                // Dialog: editor.hinweis.alsNotiz
                ExtractNoticeBar(model: model)
                    .padding(.bottom, PageCanvasView.hasBottomBar ? 0 : WerkSpacing.xLarge)
                if PageCanvasView.hasBottomBar {
                    pageBar
                        .padding(.bottom, WerkSpacing.large)
                }
            }
            if proxy.isRingShown, !isSheetCovered {
                if isReadOnly {
                    // Dialog: editor.auswahl.auftrag
                    AssignmentChoice(proxy: proxy, onAssign: addAssignment)
                } else {
                    // Dialog: editor.stiftpalette
                    PenRing(toolbox: toolbox, proxy: proxy, onAssign: addAssignment)
                }
            }
        }
    }

    /// Seitenleiste.
    private var pageBar: some View {
        PageBar(model: model, hand: proxy.hand, isOverviewShown: isStripVisible || isGridVisible, toggleOverview: toggleOverview)
    }

    /// Breite, ab der Trefferleiste und Hinweis neben der Seitenleiste Platz haben.
    static let wideRow: CGFloat = 900

    /// Zeile unter der Stiftleiste: auf dem iPad die Seitenleiste – fern der Hand (SW-62) –, daneben oder darunter Trefferleiste und Hinweis.
    private var upperRow: some View {
        let isSearching = model.search.isOpen && !isGridVisible
        let isPlacing = proxy.isPlacingSymbol && !isSheetCovered
        let width = areaSize.width - (isStripVisible ? PageOverview.stripWidth : 0)
        // Ein Wechsel der Anordnung darf das Suchfeld nicht neu aufbauen: Es verlöre die Tastatur.
        let layout = width >= Self.wideRow && !PageCanvasView.hasBottomBar
            ? AnyLayout(HStackLayout(spacing: WerkSpacing.regular)) : AnyLayout(VStackLayout(spacing: WerkSpacing.small))
        return layout {
            if !PageCanvasView.hasBottomBar {
                pageBar
            }
            upperHints(isSearching: isSearching, isPlacing: isPlacing)
        }
        .padding(.top, isReadOnly ? (isSearching || isPlacing ? WerkSpacing.regular : 0) : (isSheetCovered ? WerkSpacing.regular : 0))
    }

    /// Trefferleiste der Suche und Hinweis beim Einfügen.
    ///
    /// - Parameters:
    ///   - isSearching: Trefferleiste zeigen.
    ///   - isPlacing: Hinweis zeigen, dass auf einen Tipp gewartet wird.
    /// - Returns: die gezeigten Leisten.
    @ViewBuilder
    private func upperHints(isSearching: Bool, isPlacing: Bool) -> some View {
        if isSearching {
            SearchMarkBar(model: model)
        }
        if isPlacing {
            // Dialog: hinweis.symbol
            PlacementHint(proxy: proxy)
        }
    }

    /// Rahmen des Zeichens, dessen Fenster offen ist, in der Zeichenfläche; dort setzt das Fenster an.
    private var openedSignFrame: CGRect {
        proxy.openedAssignment.flatMap { proxy.signFrame(of: $0.id, in: model.assignments.items) }
            ?? CGRect(x: PageCanvasView.margin, y: PageCanvasView.topBarSpace, width: 22, height: 22)
    }

    /// Fenster eines Auftrags der gezeigten Seite.
    ///
    /// - Parameter opened: Auftrag, dessen Fenster offen ist.
    /// - Returns: Fenster; leer, wenn die Seite den Auftrag nicht mehr hat.
    @ViewBuilder
    private func assignmentWindow(_ opened: CanvasProxy.OpenedAssignment) -> some View {
        if let pageID = model.assignments.pageID, let assignment = model.assignments.item(opened.id) {
            AssignmentWindow(board: model.assignments, pageID: pageID, assignment: assignment, isNew: opened.isNew)
        }
    }

    /// Setzt an der Stelle der Stiftpalette das Zeichen eines Auftrags und öffnet sein Fenster.
    ///
    /// - Parameter kind: eigener Auftrag oder Delegation.
    private func addAssignment(_ kind: AssignmentKind) {
        let y = proxy.newAssignmentY()
        proxy.closeRing()
        guard let added = model.assignments.add(kind: kind, y: Double(y)) else {
            return
        }
        proxy.openedAssignment = CanvasProxy.OpenedAssignment(id: added.id, isNew: true)
    }

    /// Zeigt die Listen der Aufträge dieser Notiz.
    private func showAssignmentList() {
        proxy.endSelection()
        isAssignmentListShown = true
    }

    /// Bindung, die eine Rückfrage zu einer Änderung durch ein anderes Gerät zeigt.
    ///
    /// - Parameter notice: Art der Änderung.
    /// - Returns: Bindung; beim Schließen der Rückfrage wird sie im Modell zurückgesetzt.
    private func noticeBinding(_ notice: NoteEditorModel.ExternalNotice) -> Binding<Bool> {
        Binding(
            get: { model.externalNotice == notice },
            set: { isShown in
                if !isShown, model.externalNotice == notice {
                    model.dismissNotice()
                }
            }
        )
    }

    /// Bindung, die die Fehlermeldung zeigt und beim Schließen zurücksetzt.
    private var errorBinding: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { isShown in
                if !isShown {
                    model.errorMessage = nil
                    if let heldExport {
                        self.heldExport = nil
                        exportedFile = heldExport
                    }
                }
            }
        )
    }

    /// Knopf, der die Listen der Aufträge öffnet.
    private var assignmentListButton: some View {
        Button {
            showAssignmentList()
        } label: {
            Label("Aufträge", systemImage: "a.circle")
        }
        .accessibilityIdentifier("editor.assignments")
    }

    /// Knopf, der die Suche in der Notiz öffnet und wieder schließt.
    private var searchButton: some View {
        Button {
            if model.search.isOpen {
                model.closeSearch()
            } else {
                proxy.endSelection()
                model.openSearch()
            }
        } label: {
            Label("In der Notiz suchen", systemImage: "magnifyingglass")
        }
        .disabled(!model.isLoaded || isGridVisible)
        .accessibilityAddTraits(model.search.isOpen ? .isSelected : [])
        .accessibilityIdentifier("editor.search")
    }

    /// Wartet mit einem Symbol aus „Zeichnen lernen“ auf den Tipp, der seinen Ort bestimmt; es bekommt Farbe und Stärke des gewählten Stifts.
    ///
    /// - Parameter template: gewählte Vorlage.
    private func insertSymbol(_ template: SketchTemplate) {
        proxy.beginPlacing(template, pen: toolbox.state.selectedPen)
    }

    /// Aufteilung der Stiftleiste für die Breite des Editors: was in der Leiste steht und was im Menü „Mehr“.
    private var toolbarLayout: ToolbarLayout {
        PenToolbar.layout(penCount: toolbox.state.pens.count, width: areaSize.width, hasLens: true)
    }

    /// Verbindet das Modell mit der Zeichenfläche: Vor jedem sofortigen Speichern holt es den Text,
    /// der gerade in ein Textfeld getippt wird.
    private func connectPendingInput() {
        model.commitPendingInput = { [weak proxy] in
            proxy?.commitTyping()
        }
    }

    /// Verbindet die Notiz mit dem Merker für das Fortsetzen und mit dem Sichern beim Wechsel in den Hintergrund.
    private func connectResume() {
        guard saver == nil else {
            return
        }
        let resume = library.resume
        let id = model.noteID
        model.isResumed = isResumed
        proxy.hand.record(in: library.service.store.files.log)
        model.onNoteRemoved = { [weak library] id in
            library?.forget(id)
        }
        proxy.startViewport = startViewport
        proxy.onViewport = { viewport in
            resume.note(viewport, of: id)
        }
        saver = library.keeper.register { [model] in
            await model.flush()
        }
    }

    /// Übernimmt ein in der Bildauswahl gewähltes Bild.
    ///
    /// - Parameters:
    ///   - previous: bisherige Auswahl.
    ///   - item: gewähltes Bild; `nil`, nachdem die Auswahl zurückgesetzt wurde.
    private func photoPicked(_ previous: PhotosPickerItem?, _ item: PhotosPickerItem?) {
        guard let item else {
            return
        }
        pickedPhoto = nil
        Task { await insertion.insertPhoto(item) }
    }

    /// Leiste oben: Rückgängig, Wiederherstellen, Einfügen, Suche, Aufträge und Mehr.
    ///
    /// In schmaler Darstellung (iPhone, geteilte Ansicht) stehen „Suchen“ und „Aufträge“ im Menü „Mehr“;
    /// „Lupe“ steht dort, wenn die Stiftleiste keinen Platz für den Knopf hat.
    @ToolbarContentBuilder private var toolbarContent: some ToolbarContent {
        // Auch auf dem iPhone: Ein eingefügtes Symbol lässt sich dort nur über „Rückgängig“ wieder wegnehmen.
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                proxy.undo()
            } label: {
                Label("Rückgängig", systemImage: "arrow.uturn.backward")
            }
            .disabled(!proxy.canUndo || isSheetCovered)
            .accessibilityIdentifier("editor.undo")
            Button {
                proxy.redo()
            } label: {
                Label("Wiederholen", systemImage: "arrow.uturn.forward")
            }
            .disabled(!proxy.canRedo || isSheetCovered)
            .accessibilityIdentifier("editor.redo")
        }
        ToolbarItem(placement: .topBarTrailing) {
            // Dialog: editor.menue.einfuegen
            Menu {
                Button {
                    switchToElements()
                    proxy.insertText()
                } label: {
                    Label("Textfeld", systemImage: "character.textbox")
                }
                .accessibilityIdentifier("insert.text")
                Button {
                    isPhotoPickerShown = true
                } label: {
                    Label("Foto", systemImage: "photo")
                }
                .accessibilityIdentifier("insert.photo")
                Button {
                    importKind = .image
                    isFileImporterShown = true
                } label: {
                    Label("Bild aus Dateien", systemImage: "folder")
                }
                .accessibilityIdentifier("insert.file")
                Button {
                    importKind = .pdf
                    isFileImporterShown = true
                } label: {
                    Label("PDF als Seiten", systemImage: "doc.richtext")
                }
                .accessibilityIdentifier("insert.pdf")
                Button {
                    isSymbolPickerShown = true
                } label: {
                    Label("Symbol", systemImage: "pencil.and.scribble")
                }
                .accessibilityIdentifier("insert.symbol")
                ShapeMenu(proxy: proxy, toolbox: toolbox)
                Button {
                    insertSlip()
                } label: {
                    Label("Notizzettel", systemImage: "note.text")
                }
                .accessibilityIdentifier("insert.slip")
            } label: {
                Label("Einfügen", systemImage: "plus.rectangle.on.rectangle")
            }
            .disabled(isSheetCovered)
            .accessibilityIdentifier("editor.insert")
        }
        if horizontalSizeClass != .compact {
            ToolbarItem(placement: .topBarTrailing) {
                searchButton
            }
            ToolbarItem(placement: .topBarTrailing) {
                assignmentListButton
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            // Dialog: editor.menue.mehr
            Menu {
                if horizontalSizeClass == .compact {
                    searchButton
                    assignmentListButton
                }
                if !isReadOnly, !toolbarLayout.overflow.isEmpty {
                    PenToolbarOverflow(
                        toolbox: toolbox, proxy: proxy, isRulerOn: $isRulerOn, items: toolbarLayout.overflow,
                        isLensOn: lens.isOn, isLensDisabled: isSheetCovered, toggleLens: toggleLens
                    )
                }
                if horizontalSizeClass == .compact || (!isReadOnly && !toolbarLayout.overflow.isEmpty) {
                    Divider()
                }
                Picker("Lineatur", selection: styleBinding) {
                    ForEach(PaperStyle.allCases) { style in
                        Label(style.displayName, systemImage: style.systemImage).tag(style)
                    }
                }
                .pickerStyle(.menu)
                .disabled(model.isListShown)
                Picker("Format", selection: formatBinding) {
                    ForEach(PaperFormat.allCases) { format in
                        Text(verbatim: format.displayName).tag(format)
                    }
                }
                .pickerStyle(.menu)
                .disabled(model.page?.background != nil || model.isListShown)
                Divider()
                Button {
                    isRecognizedTextShown = true
                } label: {
                    Label("Erkannter Text", systemImage: "text.viewfinder")
                }
                .disabled(model.isListShown || model.currentPageID == nil)
                .accessibilityIdentifier("editor.recognized")
                if model.hasList {
                    Toggle(isOn: $exportsList) {
                        Label("Auftragsliste im PDF", systemImage: "checklist")
                    }
                    .accessibilityIdentifier("editor.export.list")
                }
                Button {
                    export()
                } label: {
                    Label("Als PDF exportieren", systemImage: "square.and.arrow.up")
                }
                .disabled(isExporting)
                .accessibilityIdentifier("editor.export")
            } label: {
                Label("Seite und Export", systemImage: "ellipsis.circle")
            }
            .accessibilityIdentifier("editor.more")
        }
    }

    /// Bindung für die Lineatur der gezeigten Seite.
    private var styleBinding: Binding<PaperStyle> {
        Binding(
            get: { model.page?.paper.style ?? .blank },
            set: { style in Task { await model.setPaper(style: style) } }
        )
    }

    /// Bindung für das Format der gezeigten Seite.
    private var formatBinding: Binding<PaperFormat> {
        Binding(
            get: { model.page?.paper.format ?? .a4Portrait },
            set: { format in Task { await model.setPaper(format: format) } }
        )
    }

    /// Wartet mit einem Notizzettel auf den Tipp, der seine Stelle bestimmt.
    ///
    /// Danach kann der Stift gleich darauf schreiben; war der Modus für Textfelder, Bilder und Formen gewählt, kommt der Stift zurück.
    private func insertSlip() {
        proxy.beginPlacing(SlipMemory.color()) {
            if !isReadOnly, toolbox.state.activeTool != .pen {
                toolbox.update { $0.select(.pen) }
            }
        }
    }

    /// Wechselt auf dem iPad in den Modus „Textfelder und Bilder“.
    private func switchToElements() {
        toolbox.update { $0.select(.elements) }
    }

    /// Einfügen von Bildern und Dateien in diese Notiz.
    private var insertion: EditorInsertion {
        EditorInsertion(model: model, toolbox: toolbox, proxy: proxy)
    }

    /// Exportiert die Notiz als PDF und öffnet das Teilen-Blatt – nach der Meldung, wenn im PDF etwas fehlt.
    private func export() {
        isExporting = true
        Task {
            if let url = await model.exportPDF(includesList: exportsList) {
                if model.errorMessage == nil {
                    exportedFile = ExportedFile(url: url)
                } else {
                    heldExport = ExportedFile(url: url)
                }
            }
            isExporting = false
        }
    }
}

/// Exportierte Datei für das Teilen-Blatt.
struct ExportedFile: Identifiable {
    /// Adresse der Datei.
    let url: URL

    /// Kennung: der Pfad der Datei.
    var id: String {
        url.path
    }
}

/// Teilen-Blatt des Systems.
struct ActivityView: UIViewControllerRepresentable {
    /// Gegenstände, die geteilt werden.
    let items: [Any]

    /// Baut das Teilen-Blatt auf.
    func makeUIViewController(context: Context) -> UIActivityViewController {
        // Dialog: editor.blatt.teilen
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    /// Das Teilen-Blatt braucht keine Aktualisierung.
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
