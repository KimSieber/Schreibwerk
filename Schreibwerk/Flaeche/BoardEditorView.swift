//
//  BoardEditorView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.4)
//  Geändert: bis 25.12.2026 (v0.2.5 bis v0.6.1: Mindmap, Symbole, „Wird geladen …“, Menü „Mehr“, erkannter Text,
//  Miniatur, Fortsetzen, Meldung vor dem Teilen; Einzelheiten in den Entwicklungsdokumentationen)
//  Geändert: 29.12.2026 (v0.7: Bedienzeile und Übersicht auf dem iPad oben, SW-87)
//
//  Zweck: Ansicht eines geöffneten Whiteboards – Zeichenfläche mit
//  derselben Stiftleiste und derselben runden Stiftpalette wie auf dem
//  Blatt, Knöpfe „Zum Anfang“ und „Alles zeigen“, kleine Übersicht,
//  Einfügen von Textfeldern und Bildern, Hintergrund, Export als PDF.
//
//  - `BoardEditorView`: die Ansicht.
//  - `BoardBar`: Bedienzeile, auf dem iPad oben, auf dem iPhone unten.
//  - `BoardInsertion`: legt Bilder als Anhang ab und fügt sie ein.
//
//  Nicht auf dem Whiteboard: Lupenleiste, Aufträge, PDF-Seiten,
//  Seitenübersicht. Auf dem iPhone: ansehen, verschieben, zoomen,
//  Textfelder und Bilder anlegen und bearbeiten – keine Stifteingabe.
//
//  Abhängigkeiten: SwiftUI, PhotosUI, UniformTypeIdentifiers,
//  SchreibwerkKern, WerkDesign, BoardModel, BoardCanvas, BoardMinimapView,
//  PenToolbar, PenRing, EditorBars (ElementBar), EditorInsertion,
//  NoteEditorView (ActivityView, ExportedFile), LibraryModel.
//

import PhotosUI
import SchreibwerkKern
import SwiftUI
import UniformTypeIdentifiers
import WerkDesign

/// Legt Bilder als Anhang eines Whiteboards ab und fügt sie auf der Fläche ein.
struct BoardInsertion {
    /// Zustand des Whiteboards.
    let model: BoardModel
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Zugang zur Zeichenfläche.
    let proxy: CanvasProxy

    /// Legt Bilddaten als Anhang ab und fügt das Bild in der Mitte des Ausschnitts ein.
    ///
    /// Auf dem iPad wechselt die Stiftleiste dabei in den Modus „Textfelder und Bilder“.
    ///
    /// - Parameter data: Bilddaten.
    /// - Returns: `true`, wenn das Bild eingefügt wurde.
    @discardableResult
    func insertImage(_ data: Data) async -> Bool {
        guard let stored = await model.addImage(data) else {
            return false
        }
        toolbox.update { $0.select(.elements) }
        proxy.insertImage(stored.image, attachment: stored.name)
        return true
    }

    /// Fügt ein in der Bildauswahl gewähltes Bild ein.
    ///
    /// - Parameter item: gewähltes Bild.
    /// - Returns: `true`, wenn das Bild eingefügt wurde.
    @discardableResult
    func insertPhoto(_ item: PhotosPickerItem) async -> Bool {
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            // Ein Bild, das sich nicht laden lässt, bleibt nicht stumm (SW-78).
            model.errorMessage = PickedImage.photoFailureText
            return false
        }
        return await insertImage(data)
    }

    /// Übernimmt das Ergebnis der Dateiauswahl: fügt das Bild ein oder meldet, dass die Auswahl gescheitert ist.
    ///
    /// - Parameter result: gewählte Datei oder der Fehler der Auswahl.
    func filePicked(_ result: Result<URL, Error>) async {
        switch result {
        case .success(let url):
            await importFile(url)
        case .failure(let error):
            if let text = PickedImage.fileFailureText(error) {
                model.errorMessage = text
            }
        }
    }

    /// Fügt ein Bild aus einer gewählten Datei ein.
    ///
    /// - Parameter url: gewählte Datei.
    /// - Returns: `true`, wenn das Bild eingefügt wurde.
    @discardableResult
    func importFile(_ url: URL) async -> Bool {
        guard let data = EditorInsertion.read(url) else {
            model.errorMessage = String(localized: "Die Datei lässt sich nicht lesen.")
            return false
        }
        return await insertImage(data)
    }
}

/// Bedienzeile eines Whiteboards, auf dem iPad unter der Stiftleiste, auf dem iPhone am unteren Rand: Zum Anfang, Alles zeigen, Zoomstufe, Übersicht.
struct BoardBar: View {
    /// Handballenschutz des Dokuments: Die aufgelegte Hand löst keinen Knopf aus (SW-62).
    var hand = HandGuard()
    /// Zoomstufe des Ausschnitts.
    let zoom: Double
    /// `true`, wenn die kleine Übersicht zu sehen ist.
    let isMinimapShown: Bool
    /// `true`, solange die Fläche lädt.
    let isDisabled: Bool
    /// Zeigt die Mitte der Fläche.
    let goHome: () -> Void
    /// Passt den belegten Bereich in den Bildschirm ein.
    let showAll: () -> Void
    /// Blendet die kleine Übersicht ein oder aus.
    let toggleMinimap: () -> Void

    /// Zoomstufe als Text.
    ///
    /// - Parameter zoom: Zoomstufe (1 = natürliche Größe).
    /// - Returns: z. B. „100 %“; unter 10 % mit einer Nachkommastelle.
    static func zoomText(_ zoom: Double) -> String {
        let percent = zoom * 100
        return percent < 10 ? percent.formatted(.number.precision(.fractionLength(1))) + " %" : "\(Int(percent.rounded())) %"
    }

    /// Kapsel mit den Knöpfen.
    var body: some View {
        HStack(spacing: WerkSpacing.xSmall) {
            button("Zum Anfang", systemImage: "scope", identifier: "board.home", action: goHome)
            button("Alles zeigen", systemImage: "arrow.down.right.and.arrow.up.left.rectangle", identifier: "board.showAll", action: showAll)
            Divider()
                .frame(height: 22)
            Text(verbatim: Self.zoomText(zoom))
                .font(.subheadline.monospacedDigit().weight(.medium))
                .lineLimit(1)
                .frame(minWidth: 58, minHeight: 36)
                .accessibilityLabel(Text("Zoom"))
                .accessibilityValue(Text(verbatim: Self.zoomText(zoom)))
                .accessibilityIdentifier("board.zoom")
            Divider()
                .frame(height: 22)
            button("Übersicht", systemImage: "map", identifier: "board.minimap", action: toggleMinimap)
                .foregroundStyle(isMinimapShown ? WerkTheme.accent : Color.primary)
                .accessibilityAddTraits(isMinimapShown ? .isSelected : [])
        }
        .padding(.horizontal, WerkSpacing.regular)
        .padding(.vertical, WerkSpacing.xSmall)
        .background(WerkTheme.card, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }

    /// Knopf der Leiste.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - action: Aktion beim Tippen.
    /// - Returns: Knopf.
    private func button(_ title: LocalizedStringKey, systemImage: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button {
            hand.press(action)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 40, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.35 : 1)
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(identifier)
    }
}

/// Ansicht eines geöffneten Whiteboards.
struct BoardEditorView: View {
    /// Schlüssel der Einstellung „kleine Übersicht zeigen“ (je Gerät).
    nonisolated static let minimapKey = "board.minimapShown"

    /// Zustand der Bibliothek (für den Titel, solange die Fläche lädt).
    let library: LibraryModel
    /// Zustand des Whiteboards.
    @State private var model: BoardModel
    /// Zustand der Stiftleiste.
    @State private var toolbox = ToolboxStore()
    /// Zugang zur Zeichenfläche.
    @State private var proxy = CanvasProxy()
    /// Wünsche an den Ausschnitt.
    @State private var navigator = BoardNavigator()
    /// Lineal eingeblendet.
    @State private var isRulerOn = false
    /// `true`, wenn die App nach dem Start mit diesem Dokument fortsetzt.
    private let isResumed: Bool
    /// Anmeldung zum Sichern beim Wechsel in den Hintergrund.
    @State private var saver: UUID?
    /// Kleine Übersicht eingeblendet; das Gerät merkt sich die Wahl.
    @AppStorage(BoardEditorView.minimapKey) private var isMinimapShown = true
    /// Rahmen der Übersicht über der Fläche, solange sie oben liegt; sonst leer.
    @State private var minimapFrame = CGRect.null
    /// Name des Koordinatenraums der Ansicht.
    private static let space = "board.editor"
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
    /// Adresse der exportierten PDF-Datei, solange das Teilen-Blatt offen ist.
    @State private var exportedFile: ExportedFile?
    /// Exportierte Datei, deren Teilen-Blatt wartet, bis die Meldung zum Export geschlossen ist (SW-74).
    @State private var heldExport: ExportedFile?
    /// Abschnitt der Szene (aktiv, im Hintergrund).
    @Environment(\.scenePhase) private var scenePhase
    /// Schließt die Ansicht, wenn das Dokument auf einem anderen Gerät gelöscht wurde.
    @Environment(\.dismiss) private var dismiss

    /// Legt die Ansicht an.
    ///
    /// - Parameters:
    ///   - boardID: Kennung des Whiteboards.
    ///   - searchQuery: Suchtext, dessen Fundstellen gezeigt werden, oder `nil`.
    ///   - library: Zustand der Bibliothek; die geänderte Beschreibung wird dorthin gemeldet.
    ///   - isResumed: `true`, wenn die App nach dem Start mit diesem Dokument fortsetzt.
    init(boardID: UUID, searchQuery: String? = nil, library: LibraryModel, isResumed: Bool = false) {
        self.library = library
        self.isResumed = isResumed
        _model = State(initialValue: BoardModel(
            boardID: boardID, service: library.service, searchQuery: searchQuery,
            onBoardChange: { [weak library] board in
                library?.adopt(board)
            }
        ))
    }

    /// `true` auf dem iPhone: ansehen und ergänzen, aber nicht zeichnen.
    private var isReadOnly: Bool {
        UIDevice.current.userInterfaceIdiom == .phone
    }

    /// Titel des Whiteboards.
    private var title: String {
        model.board?.title ?? library.snapshot.note(model.boardID)?.title ?? ""
    }

    /// Aufteilung der Stiftleiste für die Breite der Fläche: was in der Leiste steht und was im Menü „Mehr“.
    private var toolbarLayout: ToolbarLayout {
        PenToolbar.layout(penCount: toolbox.state.pens.count, width: model.viewSize.width, hasLens: false)
    }

    /// Zeichenfläche mit Leisten, Übersicht und Meldungen.
    var body: some View {
        ZStack {
            BoardCanvas(model: model, toolbox: toolbox, proxy: proxy, navigator: navigator, isRulerOn: isRulerOn, isReadOnly: isReadOnly, coveredCorner: minimapFrame)
                .ignoresSafeArea(.container, edges: .bottom)
            VStack(spacing: WerkSpacing.regular) {
                if hasTopBar {
                    PenToolbar(toolbox: toolbox, proxy: proxy, isRulerOn: $isRulerOn, layout: toolbarLayout)
                        .padding(.top, WerkSpacing.regular)
                    upperRow
                } else if proxy.isPlacingSymbol {
                    // Dialog: hinweis.symbol
                    PlacementHint(proxy: proxy)
                        .padding(.top, WerkSpacing.regular)
                }
                Spacer(minLength: 0)
                if !hasTopBar, isMinimapVisible {
                    HStack {
                        Spacer(minLength: 0)
                        minimap
                            .padding(.trailing, WerkSpacing.large)
                    }
                    .transition(.opacity)
                }
                Group {
                    if toolbox.isShapeHintVisible, !isReadOnly {
                        ShapeHint()
                    }
                }
                .animation(.easeInOut(duration: 0.25), value: toolbox.isShapeHintVisible)
                if proxy.selectedElement != nil {
                    ElementBar(proxy: proxy, toolbox: toolbox)
                        .padding(.bottom, hasTopBar ? WerkSpacing.large : 0)
                }
                if let mind = model.mind, mind.selectedID != nil {
                    MindBar(mind: mind, canWrite: !isReadOnly)
                        .padding(.bottom, hasTopBar ? WerkSpacing.large : 0)
                }
                if !hasTopBar {
                    boardBar
                        .padding(.bottom, WerkSpacing.large)
                }
            }
            if proxy.isRingShown, !isReadOnly {
                // Dialog: flaeche.stiftpalette
                PenRing(toolbox: toolbox, proxy: proxy, place: model.mind == nil ? .board : .mindmap)
            }
            if model.isWaitingForStorage {
                LoadingCover()
            }
        }
        .coordinateSpace(.named(Self.space))
        .onChange(of: isMinimapVisible) { _, isVisible in
            if !isVisible {
                minimapFrame = .null
            }
        }
        .werkBackground()
        .navigationTitle(Text(verbatim: title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            toolbarContent
        }
        .task {
            if saver == nil {
                proxy.hand.record(in: library.service.store.files.log)
                model.isResumed = isResumed
                saver = library.keeper.register { [model] in
                    await model.flush()
                }
            }
            await model.open()
            model.startWatching()
        }
        .onChange(of: model.isResumeMissing) { _, isMissing in
            if isMissing {
                dismiss()
            }
        }
        .onChange(of: model.isLoaded) { _, _ in
            model.startWatching()
        }
        .onDisappear {
            proxy.commitTyping()
            library.keeper.unregister(saver)
            library.keeper.finish { [model] in await model.close() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                // Gesichert wird über die Anmeldung beim Wächter der Bibliothek, in einer Hintergrundaufgabe des Systems.
                model.stopWatching()
            } else if phase != .active {
                model.stopWatching()
                library.keeper.finish { [model] in await model.flush() }
            } else {
                model.startWatching()
                Task { await model.syncFromStorage() }
            }
        }
        // Dialog: mindmap.blatt.handschrift
        .sheet(isPresented: inkPadBinding) {
            if let mind = model.mind, let id = mind.inkPadID {
                MindInkPad(drawing: mind.inks[id], tool: MindInkCanvas.tool(for: toolbox.state)) { drawing in
                    if let drawing {
                        mind.setInk(drawing, of: id)
                    }
                    mind.inkPadID = nil
                }
            }
        }
        // Dialog: mindmap.rueckfrage.loeschen
        .alert("Punkt mit Unterpunkten löschen?", isPresented: deletionBinding) {
            Button("Löschen", role: .destructive) {
                model.mind?.confirmDelete()
            }
            Button("Abbrechen", role: .cancel) {
                model.mind?.deletionID = nil
            }
        } message: {
            Text("Unterpunkte, die mit gelöscht werden: \(String(hiddenByDeletion))")
        }
        // Dialog: flaeche.blatt.teilen
        .sheet(item: $exportedFile) { file in
            ActivityView(items: [file.url])
                // Die exportierte Datei wird nach dem Teilen nicht mehr gebraucht (SW-79).
                .onDisappear { ExportFiles.discard(file.url) }
        }
        // Dialog: flaeche.blatt.erkannterText
        .sheet(isPresented: $isRecognizedTextShown) {
            RecognizedTextSheet(source: .board(model))
        }
        // Dialog: flaeche.bildauswahl
        .photosPicker(isPresented: $isPhotoPickerShown, selection: $pickedPhoto, matching: .images)
        // Dialog: flaeche.blatt.symbol
        .sheet(isPresented: $isSymbolPickerShown) {
            SketchPickerSheet(choose: insertSymbol)
        }
        .onChange(of: pickedPhoto, photoPicked)
        // Dialog: flaeche.dateiauswahl
        .fileImporter(isPresented: $isFileImporterShown, allowedContentTypes: [.image], onCompletion: filePicked)
        // Dialog: flaeche.hinweis
        .alert("Hinweis", isPresented: errorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(verbatim: model.errorMessage ?? "")
        }
    }

    /// `true` auf dem iPad: Bedienzeile und Übersicht liegen oben unter der Stiftleiste, fern der aufgelegten Hand (SW-87).
    private var hasTopBar: Bool {
        !isReadOnly
    }

    /// `true`, wenn die kleine Übersicht zu sehen ist.
    private var isMinimapVisible: Bool {
        isMinimapShown && model.isLoaded
    }

    /// Bedienzeile: Zum Anfang, Alles zeigen, Zoomstufe, Übersicht.
    private var boardBar: some View {
        BoardBar(
            hand: proxy.hand, zoom: model.camera.zoom, isMinimapShown: isMinimapShown, isDisabled: !model.isLoaded,
            goHome: { navigator.go(.home) },
            showAll: { navigator.go(.showAll) },
            toggleMinimap: {
                withAnimation(WerkAnimation.standard) {
                    isMinimapShown.toggle()
                }
            }
        )
    }

    /// Kleine Übersicht; Tippen und Ziehen versetzen den Ausschnitt.
    private var minimap: some View {
        BoardMinimapView(
            occupied: model.occupied, visible: model.camera.visibleRect(viewSize: model.viewSize),
            miniature: model.miniature.image, miniatureArea: model.miniature.area
        ) { point in
            proxy.hand.press { navigator.go(.center(point)) }
        }
    }

    /// Zeile unter der Stiftleiste auf dem iPad: in der Mitte die Bedienzeile, daneben oder darunter der Hinweis beim Einfügen, rechts die Übersicht.
    ///
    /// Der Hinweis bekommt höchstens die Breite, die links und rechts neben der Übersicht frei ist; im Hochformat steht
    /// er unter der Bedienzeile und bricht um, statt unter die Übersicht zu geraten.
    private var upperRow: some View {
        let side = isMinimapVisible ? BoardMinimapView.size.width + 2 * WerkSpacing.large : 0
        let width = model.viewSize.width
        let isWide = width - 2 * side >= NoteEditorView.wideRow
        let layout = isWide ? AnyLayout(HStackLayout(spacing: WerkSpacing.regular)) : AnyLayout(VStackLayout(spacing: WerkSpacing.small))
        return ZStack(alignment: .top) {
            layout {
                boardBar
                if proxy.isPlacingSymbol {
                    // Dialog: hinweis.symbol
                    PlacementHint(proxy: proxy)
                }
            }
            .frame(maxWidth: max(width - 2 * side, 0))
            if isMinimapVisible {
                HStack {
                    Spacer(minLength: 0)
                    minimap
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { frame in
                            minimapFrame = frame
                        }
                        .padding(.trailing, WerkSpacing.large)
                }
                .transition(.opacity)
            }
        }
    }

    /// Bindung, die die Meldung zeigt und beim Schließen zurücksetzt.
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
                    if model.isGone {
                        dismiss()
                    }
                }
            }
        )
    }

    /// Bindung, die das Schreibfeld für die Handschrift eines Knotens zeigt.
    private var inkPadBinding: Binding<Bool> {
        Binding(
            get: { model.mind?.inkPadID != nil },
            set: { isShown in
                if !isShown {
                    model.mind?.inkPadID = nil
                }
            }
        )
    }

    /// Bindung, die die Rückfrage vor dem Löschen eines Knotens mit Unterpunkten zeigt.
    private var deletionBinding: Binding<Bool> {
        Binding(
            get: { model.mind?.deletionID != nil },
            set: { isShown in
                if !isShown {
                    model.mind?.deletionID = nil
                }
            }
        )
    }

    /// Zahl der Unterpunkte, die mit dem Knoten gelöscht würden, für den gerade gefragt wird.
    private var hiddenByDeletion: Int {
        guard let mind = model.mind, let id = mind.deletionID else {
            return 0
        }
        return mind.tree.descendantCount(of: id)
    }

    /// Legt die Mindmap als gegliederten Text in die Zwischenablage und sagt es.
    private func copyOutline() {
        guard let mind = model.mind else {
            return
        }
        UIPasteboard.general.string = mind.outline
        model.errorMessage = String(localized: "Die Mindmap liegt als gegliederter Text in der Zwischenablage.")
    }

    /// Einfügen von Bildern in dieses Whiteboard.
    private var insertion: BoardInsertion {
        BoardInsertion(model: model, toolbox: toolbox, proxy: proxy)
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

    /// Übernimmt eine in der Dateiauswahl gewählte Bilddatei.
    ///
    /// - Parameter result: gewählte Datei oder der Fehler der Auswahl.
    private func filePicked(_ result: Result<URL, Error>) {
        Task { await insertion.filePicked(result) }
    }

    /// Exportiert den belegten Bereich als PDF und öffnet das Teilen-Blatt.
    private func export() {
        Task {
            if let url = await model.exportPDF() {
                if model.errorMessage == nil {
                    exportedFile = ExportedFile(url: url)
                } else {
                    heldExport = ExportedFile(url: url)
                }
            }
        }
    }

    /// Wartet mit einem Symbol aus „Zeichnen lernen“ auf den Tipp, der seinen Ort bestimmt; es bekommt Farbe und Stärke des gewählten Stifts.
    ///
    /// - Parameter template: gewählte Vorlage.
    private func insertSymbol(_ template: SketchTemplate) {
        proxy.beginPlacing(template, pen: toolbox.state.selectedPen)
    }

    /// Bindung für den Hintergrund der Fläche.
    private var backgroundBinding: Binding<PaperStyle> {
        Binding(
            get: { model.background },
            set: { style in Task { await model.setBackground(style) } }
        )
    }

    /// Leiste oben: Rückgängig, Wiederherstellen, Einfügen und Mehr.
    @ToolbarContentBuilder private var toolbarContent: some ToolbarContent {
        // Auch auf dem iPhone: Knoten einer Mindmap und eingefügte Symbole lassen sich dort nur so zurücknehmen.
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                proxy.undo()
            } label: {
                Label("Rückgängig", systemImage: "arrow.uturn.backward")
            }
            .disabled(!proxy.canUndo)
            .accessibilityIdentifier("editor.undo")
            Button {
                proxy.redo()
            } label: {
                Label("Wiederholen", systemImage: "arrow.uturn.forward")
            }
            .disabled(!proxy.canRedo)
            .accessibilityIdentifier("editor.redo")
        }
        ToolbarItem(placement: .topBarTrailing) {
            // Dialog: flaeche.menue.einfuegen
            Menu {
                Button {
                    toolbox.update { $0.select(.elements) }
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
                    isFileImporterShown = true
                } label: {
                    Label("Bild aus Dateien", systemImage: "folder")
                }
                .accessibilityIdentifier("insert.file")
                Button {
                    isSymbolPickerShown = true
                } label: {
                    Label("Symbol", systemImage: "pencil.and.scribble")
                }
                .accessibilityIdentifier("insert.symbol")
                ShapeMenu(proxy: proxy, toolbox: toolbox)
            } label: {
                Label("Einfügen", systemImage: "plus.rectangle.on.rectangle")
            }
            .disabled(!model.isLoaded)
            .accessibilityIdentifier("editor.insert")
        }
        ToolbarItem(placement: .topBarTrailing) {
            // Dialog: flaeche.menue.mehr
            Menu {
                if !isReadOnly, !toolbarLayout.overflow.isEmpty {
                    PenToolbarOverflow(toolbox: toolbox, proxy: proxy, isRulerOn: $isRulerOn, items: toolbarLayout.overflow)
                    Divider()
                }
                Picker("Hintergrund", selection: backgroundBinding) {
                    ForEach(PaperStyle.boardStyles) { style in
                        Label(style.displayName, systemImage: style.systemImage).tag(style)
                    }
                }
                .pickerStyle(.menu)
                Divider()
                if let mind = model.mind {
                    Button {
                        mind.rearrangeAll()
                    } label: {
                        Label("Neu anordnen", systemImage: "wand.and.stars")
                    }
                    .accessibilityIdentifier("mind.rearrange")
                    Button {
                        mind.rearrangeBranch()
                    } label: {
                        Label("Ast neu anordnen", systemImage: "arrow.triangle.branch")
                    }
                    .disabled(mind.selectedID == nil || mind.isTopicSelected)
                    .accessibilityIdentifier("mind.rearrangeBranch")
                    Button {
                        copyOutline()
                    } label: {
                        Label("Als Text kopieren", systemImage: "list.bullet.indent")
                    }
                    .accessibilityIdentifier("mind.copy")
                    Divider()
                } else {
                    // Die Mindmap hat ihren gegliederten Text; erkannten Text der Handschrift zeigt nur das Whiteboard.
                    Button {
                        isRecognizedTextShown = true
                    } label: {
                        Label("Erkannter Text", systemImage: "text.viewfinder")
                    }
                    .accessibilityIdentifier("board.recognized")
                }
                Button {
                    export()
                } label: {
                    Label("Als PDF exportieren", systemImage: "square.and.arrow.up")
                }
                .disabled(model.isExporting)
                .accessibilityIdentifier("editor.export")
            } label: {
                Label(
                    model.mind == nil ? LocalizedStringKey("Hintergrund und Export") : LocalizedStringKey("Anordnung, Hintergrund und Export"),
                    systemImage: "ellipsis.circle"
                )
            }
            .disabled(!model.isLoaded)
            .accessibilityIdentifier("editor.more")
        }
    }
}
