//
//  SketchPracticeView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.6)
//  Geändert: 17.12.2026 (v0.3.2: Anzeige „Wird geladen …“ für den Übungsstand)
//
//  Zweck: Üben einer Vorlage des Bereichs „Zeichnen lernen“ in drei
//  Arten: Schritt für Schritt (die Vorlage entsteht Strich für Strich –
//  vor, zurück, von selbst ablaufen lassen, Hinweis zum Schritt),
//  Durchpausen (Vorlage blass, nächster Strich hervorgehoben, darüber
//  zeichnen) und Frei üben (leeres Feld neben der Vorlage). Es wird nicht
//  bewertet; „Geübt“ setzt der Nutzer selbst. Die Zeichnung lässt sich
//  als lose Notiz ablegen; sonst wird sie nicht aufbewahrt.
//
//  Das Zeichenfeld (`SketchPad`) ist eine PencilKit-Fläche, die mit Stift
//  und Finger zeichnet – so lässt sich auch auf dem iPhone üben. Sie ist
//  immer hell, sonst färbt das System Tinten um.
//
//  Abhängigkeiten: SwiftUI, PencilKit, SchreibwerkKern, WerkDesign,
//  SketchModel, SketchSupport, ToolboxStore, InkMapping, LibraryModel.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Zeichenfeld zum Üben.
struct SketchPad: UIViewRepresentable {
    /// Zeichnung in den Koordinaten des Felds.
    @Binding var drawing: PKDrawing
    /// Stift, mit dem gezeichnet wird.
    let pen: PenPreset

    /// Hält die Verbindung zur Zeichnung.
    final class Coordinator: NSObject, PKCanvasViewDelegate {
        /// Zeichnung der Ansicht.
        var drawing: Binding<PKDrawing>
        /// `true`, solange die Ansicht die Zeichnung selbst setzt.
        var isSetting = false

        /// Legt die Verbindung an.
        ///
        /// - Parameter drawing: Zeichnung der Ansicht.
        init(drawing: Binding<PKDrawing>) {
            self.drawing = drawing
        }

        /// Gibt eine geänderte Zeichnung weiter.
        ///
        /// - Parameter canvasView: Zeichenfeld.
        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            SketchPad.describe(canvasView)
            guard !isSetting, drawing.wrappedValue != canvasView.drawing else {
                return
            }
            drawing.wrappedValue = canvasView.drawing
        }
    }

    /// Nennt den Bedienungshilfen und den Oberflächentests die Zahl der Striche.
    ///
    /// - Parameter canvas: Zeichenfeld.
    static func describe(_ canvas: PKCanvasView) {
        canvas.accessibilityValue = String(localized: "\(String(canvas.drawing.strokes.count)) Striche")
    }

    /// Legt die Verbindung zur Zeichnung an.
    ///
    /// - Returns: Verbindung.
    func makeCoordinator() -> Coordinator {
        Coordinator(drawing: $drawing)
    }

    /// Baut das Zeichenfeld: durchsichtig, hell, ohne Verschieben, für Stift und Finger.
    ///
    /// - Parameter context: Umgebung der Ansicht.
    /// - Returns: Zeichenfeld.
    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.overrideUserInterfaceStyle = .light
        canvas.drawingPolicy = .anyInput
        canvas.isScrollEnabled = false
        canvas.delegate = context.coordinator
        canvas.isAccessibilityElement = true
        canvas.accessibilityIdentifier = "sketch.pad"
        canvas.accessibilityLabel = String(localized: "Zeichenfeld")
        Self.describe(canvas)
        return canvas
    }

    /// Hält Stift und Zeichnung des Felds auf dem Stand der Ansicht.
    ///
    /// - Parameters:
    ///   - canvas: Zeichenfeld.
    ///   - context: Umgebung der Ansicht.
    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        context.coordinator.drawing = $drawing
        canvas.tool = InkMapping.inkingTool(for: pen)
        if canvas.drawing != drawing {
            context.coordinator.isSetting = true
            canvas.drawing = drawing
            context.coordinator.isSetting = false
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
    /// Stifte des Geräts; gezeichnet wird mit dem gewählten Stift.
    @State private var toolbox = ToolboxStore()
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
    init(template: SketchTemplate, sketches: SketchModel, library: LibraryModel) {
        self.sketches = sketches
        self.library = library
        _session = State(initialValue: SketchSession(template: template))
    }

    /// Farbe des hervorgehobenen Strichs.
    private static let highlight = Color(red: 0.85, green: 0.35, blue: 0.19)
    /// Stil der gezeichneten Vorlage.
    private static let line = StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)

    /// Auswahl der Art, Zeichenfeld, Hinweis und Bedienung.
    var body: some View {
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
        .werkBackground()
        .navigationTitle(Text(verbatim: session.template.name.localized))
        .navigationBarTitleDisplayMode(.inline)
        .modifier(
            SketchPracticeBar(sketches: sketches, templateID: session.template.id, canAdopt: !session.drawing.strokes.isEmpty) {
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
                pad(Bindable(session).traceDrawing)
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
                    pad(Bindable(session).freeDrawing)
                }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 520)
            }
        }
    }

    /// Zeichenfläche über dem Feld; merkt sich die Seitenlänge, in der gezeichnet wird.
    ///
    /// - Parameter drawing: Zeichnung der gewählten Art des Übens.
    /// - Returns: Zeichenfläche in der Größe des Felds.
    private func pad(_ drawing: Binding<PKDrawing>) -> some View {
        GeometryReader { geometry in
            SketchPad(drawing: drawing, pen: toolbox.state.selectedPen)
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
                Button {
                    session.clear()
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
