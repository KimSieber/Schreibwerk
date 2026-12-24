//
//  SketchPracticeView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.6)
//  Geändert: 17.12.2026 (v0.3.2: Anzeige „Wird geladen …“ für den Übungsstand)
//  Geändert: 20.12.2026 (v0.4.4: eigene Stiftleiste beim Üben, SW-45)
//  Geändert: 24.12.2026 (v0.5.6: ein Zug mit dem Finger schließt das Üben nicht mehr)
//
//  Zweck: Üben einer Vorlage des Bereichs „Zeichnen lernen“ in drei
//  Arten: Schritt für Schritt (die Vorlage entsteht Strich für Strich –
//  vor, zurück, von selbst ablaufen lassen, Hinweis zum Schritt),
//  Durchpausen (Vorlage blass, nächster Strich hervorgehoben, darüber
//  zeichnen) und Frei üben (leeres Feld neben der Vorlage). Es wird nicht
//  bewertet; „Geübt“ setzt der Nutzer selbst. Die Zeichnung lässt sich
//  als lose Notiz ablegen; sonst wird sie nicht aufbewahrt.
//
//  Das Zeichenfeld (`SketchPad`) ist eine PencilKit-Fläche. Womit
//  gezeichnet wird, bestimmt die Stiftleiste des Übens (`PracticePens`):
//  Stift oder Radierer, Lineal, Stift allein oder auch der Finger – auf
//  dem iPhone immer der Finger. Sie ist immer hell, sonst färbt das
//  System Tinten um.
//
//  Abhängigkeiten: SwiftUI, PencilKit, SchreibwerkKern, WerkDesign,
//  SketchModel, SketchSupport, PracticePens, InkMapping, LibraryModel,
//  ContentPopHold.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import WerkDesign

/// PencilKit-Fläche des Zeichenfelds: Ihre eigene Rückgängig-Folge wird verworfen; zurückgenommen wird über
/// `PracticePens`.
final class SketchCanvasView: PKCanvasView {
    /// Folge, in die PencilKit seine Schritte schreibt; sie wird nicht benutzt.
    let discardedUndo = UndoManager()

    /// Rückgängig-Folge dieser Fläche: die verworfene.
    override var undoManager: UndoManager? {
        discardedUndo
    }

    /// Gibt die Zurück-Geste der Navigation wieder frei, wenn das Zeichenfeld das Fenster verlässt.
    ///
    /// - Parameter newWindow: Fenster, in das das Feld kommt, oder `nil` beim Entfernen.
    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            setContentPopGesture(enabled: true)
        }
    }

    /// Hält die Zurück-Geste über der Inhaltsfläche an, sobald das Zeichenfeld in einem Fenster liegt: Zeichnet der
    /// Finger nicht, schlösse ein waagerechter Zug sonst das Üben, und die Zeichnung wäre verloren.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            setContentPopGesture(enabled: false)
        }
    }
}

/// Zeichenfeld zum Üben.
struct SketchPad: UIViewRepresentable {
    /// Zeichnung der gewählten Art des Übens, in den Koordinaten des Felds.
    let drawing: PKDrawing
    /// Zustand der Stiftleiste des Übens: Stift oder Radierer, Fingerzeichnen.
    let state: ToolboxState
    /// Lineal eingeblendet.
    let isRulerOn: Bool
    /// Stifte und Rückgängig-Folge der Übung; nimmt jede Änderung des Nutzers als Schritt auf.
    let pens: PracticePens

    /// Hält die Verbindung zur Übung.
    final class Coordinator: NSObject, PKCanvasViewDelegate, UIPencilInteractionDelegate {
        /// Stifte und Rückgängig-Folge der Übung.
        var pens: PracticePens
        /// `true`, solange die Ansicht die Zeichnung selbst setzt.
        var isSetting = false
        /// `true`, solange PencilKit ein Werkzeug führt.
        private(set) var isUsingTool = false
        /// `true`, wenn sich die Zeichnung geändert hat, während ein Werkzeug geführt wurde.
        private(set) var hasPendingChange = false

        /// Legt die Verbindung an.
        ///
        /// - Parameter pens: Stifte und Rückgängig-Folge der Übung.
        init(pens: PracticePens) {
            self.pens = pens
        }

        /// PencilKit beginnt, ein Werkzeug zu führen.
        ///
        /// - Parameter canvasView: Zeichenfeld.
        func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) {
            isUsingTool = true
        }

        /// PencilKit hat das Werkzeug abgesetzt: Was sich währenddessen geändert hat, wird jetzt ein Schritt.
        ///
        /// - Parameter canvasView: Zeichenfeld.
        func canvasViewDidEndUsingTool(_ canvasView: PKCanvasView) {
            isUsingTool = false
            if hasPendingChange {
                commit(canvasView)
            }
        }

        /// Nimmt eine Änderung des Nutzers auf. Solange ein Werkzeug geführt wird (Radieren ändert die Zeichnung
        /// mehrfach), wird gewartet; so wird aus einer Geste ein Schritt für „Rückgängig“.
        ///
        /// - Parameter canvasView: Zeichenfeld.
        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            SketchPad.describe(canvasView)
            guard !isSetting else {
                return
            }
            if isUsingTool {
                hasPendingChange = true
            } else {
                commit(canvasView)
            }
        }

        /// Gibt den Stand des Zeichenfelds als einen Schritt an die Übung.
        ///
        /// - Parameter canvasView: Zeichenfeld.
        private func commit(_ canvasView: PKCanvasView) {
            hasPendingChange = false
            pens.commit(canvasView.drawing)
        }

        /// Doppeltippen am Apple Pencil.
        func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap) {
            pens.perform(.doubleTap)
        }

        /// Drücken des Apple Pencil; ausgeführt wird am Ende der Geste.
        func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
            if squeeze.phase == .ended {
                pens.perform(.squeeze)
            }
        }
    }

    /// Nennt den Bedienungshilfen und den Oberflächentests die Zahl der Striche.
    ///
    /// - Parameter canvas: Zeichenfeld.
    static func describe(_ canvas: PKCanvasView) {
        canvas.accessibilityValue = String(localized: "\(String(canvas.drawing.strokes.count)) Striche")
    }

    /// Legt die Verbindung zur Übung an.
    ///
    /// - Returns: Verbindung.
    func makeCoordinator() -> Coordinator {
        Coordinator(pens: pens)
    }

    /// Baut das Zeichenfeld: durchsichtig, hell, ohne Verschieben.
    ///
    /// - Parameter context: Umgebung der Ansicht.
    /// - Returns: Zeichenfeld.
    func makeUIView(context: Context) -> SketchCanvasView {
        let canvas = SketchCanvasView()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.overrideUserInterfaceStyle = .light
        canvas.isScrollEnabled = false
        canvas.delegate = context.coordinator
        canvas.addInteraction(UIPencilInteraction(delegate: context.coordinator))
        canvas.isAccessibilityElement = true
        canvas.accessibilityIdentifier = "sketch.pad"
        canvas.accessibilityLabel = String(localized: "Zeichenfeld")
        Self.describe(canvas)
        return canvas
    }

    /// Hält Werkzeug, Lineal, Eingabeart und Zeichnung des Felds auf dem Stand der Übung.
    ///
    /// Die Zeichnung wird nicht gesetzt, solange ein Werkzeug geführt wird oder eine Änderung noch nicht als Schritt
    /// aufgenommen ist – sonst ginge verloren, was gerade gezeichnet oder radiert wird.
    ///
    /// - Parameters:
    ///   - canvas: Zeichenfeld.
    ///   - context: Umgebung der Ansicht.
    func updateUIView(_ canvas: SketchCanvasView, context: Context) {
        let coordinator = context.coordinator
        coordinator.pens = pens
        canvas.tool = InkMapping.tool(for: state)
        canvas.drawingPolicy = pens.isFingerOnly || state.isFingerDrawingOn ? .anyInput : .pencilOnly
        canvas.isRulerActive = isRulerOn && state.activeTool == .pen
        if !coordinator.isUsingTool, !coordinator.hasPendingChange, canvas.drawing != drawing {
            coordinator.isSetting = true
            canvas.drawing = drawing
            coordinator.isSetting = false
            Self.describe(canvas)
        }
    }
}

/// Leiste einer Übung: „Geübt“, das Menü „Mehr“ („In eine Notiz übernehmen“, „Übungsstand zurücksetzen“) und
/// die Fehlermeldung der Ablage – für eingebaute und eigene Vorlagen dieselbe.
struct SketchPracticeBar: ViewModifier {
    /// Zustand des Bereichs (Übungsstand).
    let sketches: SketchModel
    /// Kennung der Vorlage, zu der geübt wird.
    let templateID: String
    /// `true`, wenn etwas gezeichnet ist, das sich als Notiz ablegen lässt.
    let canAdopt: Bool
    /// Stifte der Übung; was in ihrer Stiftleiste keinen Platz hat, steht im Menü „Mehr“.
    let pens: PracticePens
    /// Legt die Zeichnung als lose Notiz ab.
    let adopt: () async -> Void

    /// Hängt Knöpfe und Hinweis an die Ansicht.
    ///
    /// - Parameter content: Ansicht der Übung.
    /// - Returns: Ansicht mit Leiste und Hinweis.
    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await sketches.markPracticed(templateID) }
                    } label: {
                        Label("Geübt", systemImage: "checkmark.circle")
                            .labelStyle(.titleAndIcon)
                    }
                    .disabled(!sketches.isPracticeLoaded)
                    .accessibilityIdentifier("sketch.practiced")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    // Dialog: zeichnen.menue.mehr
                    Menu {
                        if !pens.layout.overflow.isEmpty {
                            PenToolbarOverflow(
                                toolbox: pens.toolbox, proxy: pens.proxy, isRulerOn: Bindable(pens).isRulerOn, items: pens.layout.overflow
                            )
                            Divider()
                        }
                        Button {
                            Task { await adopt() }
                        } label: {
                            Label("In eine Notiz übernehmen", systemImage: "doc.badge.plus")
                        }
                        .disabled(!canAdopt)
                        .accessibilityIdentifier("sketch.adopt")
                        Button(role: .destructive) {
                            Task { await sketches.clearPractice(templateID) }
                        } label: {
                            Label("Übungsstand zurücksetzen", systemImage: "arrow.counterclockwise")
                        }
                        .disabled(sketches.count(templateID) == 0 || !sketches.isPracticeLoaded)
                        .accessibilityIdentifier("sketch.reset")
                    } label: {
                        Label("Mehr", systemImage: "ellipsis.circle")
                    }
                    .accessibilityIdentifier("sketch.more")
                }
            }
            // Dialog: zeichnen.hinweis.fehler
            .alert("Hinweis", isPresented: errorBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(verbatim: sketches.errorMessage ?? "")
            }
    }

    /// Bindung, die die Fehlermeldung zeigt und beim Schließen zurücksetzt.
    private var errorBinding: Binding<Bool> {
        Binding(
            get: { sketches.errorMessage != nil },
            set: { isShown in
                if !isShown {
                    sketches.errorMessage = nil
                }
            }
        )
    }

    /// Übungsstand und – nach dem Ablegen – der Name der entstandenen Notiz.
    ///
    /// - Parameters:
    ///   - count: Anzahl der Markierungen „Geübt“.
    ///   - isLoaded: `false`, solange der Übungsstand noch nicht geladen ist.
    ///   - adoptedTitle: Titel der Notiz, die zuletzt aus der Übung entstanden ist.
    /// - Returns: Zeile unter dem Zeichenfeld.
    static func statusLine(count: Int, isLoaded: Bool, adoptedTitle: String?) -> String {
        let status = SketchModel.statusText(count, isLoaded: isLoaded)
        guard let adoptedTitle else {
            return status
        }
        return status + " · " + String(localized: "Als lose Notiz „\(adoptedTitle)“ abgelegt")
    }
}

/// Üben einer Vorlage.
struct SketchPracticeView: View {
    /// Zustand des Bereichs (Übungsstand).
    let sketches: SketchModel
    /// Bibliothek; nimmt die Notiz auf, die aus der Übung entsteht.
    let library: LibraryModel

    /// Ablauf der Übung.
    @State private var session: SketchSession
    /// Stiftleiste des Übens, Lineal und Rückgängig-Folge des Zeichenfelds.
    @State private var pens: PracticePens
    /// Titel der Notiz, die zuletzt aus der Übung entstanden ist.
    @State private var adoptedTitle: String?
    /// Breitenklasse; schmal = iPhone bzw. geteiltes iPad.
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// Legt die Ansicht an.
    ///
    /// - Parameters:
    ///   - template: Vorlage, zu der geübt wird.
    ///   - sketches: Zustand des Bereichs.
    ///   - library: Bibliothek.
    ///   - defaults: Einstellungen des Geräts mit der Stiftleiste des Übens.
    init(template: SketchTemplate, sketches: SketchModel, library: LibraryModel, defaults: UserDefaults = .standard) {
        self.sketches = sketches
        self.library = library
        let session = SketchSession(template: template)
        let pens = PracticePens(defaults: defaults)
        pens.session = session
        _session = State(initialValue: session)
        _pens = State(initialValue: pens)
    }

    /// Farbe des hervorgehobenen Strichs.
    private static let highlight = Color(red: 0.85, green: 0.35, blue: 0.19)
    /// Stil der gezeichneten Vorlage.
    private static let line = StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)

    /// Auswahl der Art, Zeichenfeld, Hinweis und Bedienung.
    var body: some View {
        PracticePenHost(pens: pens, modeKey: session.historyKey) {
            practice
        }
        .werkBackground()
        .navigationTitle(Text(verbatim: session.template.name.localized))
        .navigationBarTitleDisplayMode(.inline)
        .modifier(
            SketchPracticeBar(
                sketches: sketches, templateID: session.template.id, canAdopt: !session.drawing.strokes.isEmpty, pens: pens
            ) {
                await adopt()
            }
        )
        .task(id: session.isPlaying) {
            while session.isPlaying {
                try? await Task.sleep(for: .seconds(SketchSession.stepDuration))
                session.tick()
            }
        }
    }

    /// Die Übung unter der Stiftleiste: Auswahl der Art, Zeichenfeld, Hinweis und Bedienung.
    private var practice: some View {
        VStack(spacing: WerkSpacing.xLarge) {
            Picker("Art des Übens", selection: Bindable(session).mode) {
                ForEach(SketchMode.allCases) { mode in
                    Text(verbatim: mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("sketch.mode")
            field
            VStack(spacing: WerkSpacing.xSmall) {
                Text(verbatim: session.progressText)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("sketch.progress")
                Text(verbatim: session.hint)
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520, minHeight: 44, alignment: .top)
                    .accessibilityIdentifier("sketch.hint")
            }
            controls
            Text(verbatim: statusLine)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("sketch.status")
        }
        .padding(WerkSpacing.xxLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// Übungsstand und – nach dem Ablegen – der Name der entstandenen Notiz.
    private var statusLine: String {
        SketchPracticeBar.statusLine(
            count: sketches.count(session.template.id), isLoaded: sketches.isPracticeLoaded, adoptedTitle: adoptedTitle
        )
    }

    /// Legt die Zeichnung als lose Notiz ab und nennt ihren Titel.
    private func adopt() async {
        if let note = await sketches.adopt(session.drawing, side: session.padSide, template: session.template, into: library) {
            adoptedTitle = note.title
        }
    }

    /// Weißes, quadratisches Feld.
    private var sheet: some View {
        RoundedRectangle(cornerRadius: WerkCornerRadius.large, style: .continuous)
            .fill(Color.white)
            .overlay(RoundedRectangle(cornerRadius: WerkCornerRadius.large, style: .continuous).stroke(Color.primary.opacity(0.14), lineWidth: 0.5))
    }

    /// Zeichenfeld der gewählten Art des Übens.
    @ViewBuilder private var field: some View {
        switch session.mode {
        case .steps:
            ZStack {
                sheet
                SketchShape(template: session.template, count: session.step - 1)
                    .stroke(Color.black.opacity(0.85), style: Self.line)
                SketchShape(template: session.template, first: session.step - 1, count: 1)
                    .stroke(Self.highlight, style: Self.line)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 520)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: session.template.name.localized))
            .accessibilityValue(Text(verbatim: session.progressText))
            .accessibilityIdentifier("sketch.steps")
        case .trace:
            ZStack {
                sheet
                SketchShape(template: session.template)
                    .stroke(Color.black.opacity(0.16), style: Self.line)
                if let next = session.nextTraceIndex {
                    SketchShape(template: session.template, first: next, count: 1)
                        .stroke(Self.highlight.opacity(0.55), style: Self.line)
                }
                pad
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 520)
        case .free:
            let layout = sizeClass == .compact ? AnyLayout(VStackLayout(spacing: WerkSpacing.large)) : AnyLayout(HStackLayout(alignment: .top, spacing: WerkSpacing.xLarge))
            layout {
                SketchFigure(template: session.template, lineWidth: 2.5)
                    .frame(maxWidth: sizeClass == .compact ? 110 : 200)
                    .accessibilityIdentifier("sketch.model")
                ZStack {
                    sheet
                    pad
                }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 520)
            }
        }
    }

    /// Zeichenfläche über dem Feld; merkt sich die Seitenlänge, in der gezeichnet wird.
    private var pad: some View {
        GeometryReader { geometry in
            SketchPad(drawing: session.drawing, state: pens.toolbox.state, isRulerOn: pens.isRulerOn, pens: pens)
                .onChange(of: geometry.size.width, initial: true) { _, width in
                    session.padSide = max(width, 1)
                }
        }
        .clipShape(RoundedRectangle(cornerRadius: WerkCornerRadius.large, style: .continuous))
    }

    /// Bedienung der gewählten Art: Schritte vor und zurück und der selbsttätige Ablauf, sonst „Leeren“.
    @ViewBuilder private var controls: some View {
        HStack(spacing: WerkSpacing.section) {
            if session.mode == .steps {
                Button {
                    session.stepBack()
                } label: {
                    Label("Schritt zurück", systemImage: "chevron.backward.circle")
                }
                .disabled(!session.canStepBack)
                .accessibilityIdentifier("sketch.back")
                Button {
                    session.togglePlaying()
                } label: {
                    Label(
                        session.isPlaying ? LocalizedStringKey("Anhalten") : LocalizedStringKey("Ablaufen lassen"),
                        systemImage: session.isPlaying ? "pause.circle" : "play.circle"
                    )
                }
                .disabled(session.strokeCount < 2)
                .accessibilityIdentifier("sketch.play")
                Button {
                    session.stepForward()
                } label: {
                    Label("Schritt vor", systemImage: "chevron.forward.circle")
                }
                .disabled(!session.canStepForward)
                .accessibilityIdentifier("sketch.forward")
            } else {
                PracticeUndoButtons(pens: pens)
                Button {
                    pens.proxy.hand.press(pens.clear)
                } label: {
                    Label("Leeren", systemImage: "eraser")
                        .labelStyle(.titleAndIcon)
                        .font(.body)
                }
                .disabled(session.drawing.strokes.isEmpty)
                .accessibilityIdentifier("sketch.clear")
            }
        }
        .labelStyle(.iconOnly)
        .font(.title)
        .frame(minHeight: 44)
    }
}
