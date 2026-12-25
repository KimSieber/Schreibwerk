//
//  MindBar.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.5)
//  Geändert: 18.12.2026 (v0.3.5: Menü „Bild“ am Knoten, SW-37)
//  Geändert: 25.12.2026 (v0.6.1: Schreibfeld nur bei lesbarer Handschrift, SW-74)
//
//  Zweck: Bedienelemente der Mindmap über der Zeichenfläche.
//
//  - `MindBar`: Leiste am gewählten Knoten – Unterpunkt, Nachbarpunkt,
//    Text bearbeiten, Handschrift (iPad), Bild (Fotos oder Dateien, Bild
//    entfernen), Farbe, ein-/ausklappen, löschen.
//  - `MindColorPanel`: Farbwahl eines Knotens (Kennfarben, zurücksetzen).
//  - `MindInkPad`: Schreibfeld für die Handschrift eines Knotens.
//  - `MindInkCanvas`: PencilKit-Fläche des Schreibfelds.
//
//  Abhängigkeiten: SwiftUI, PencilKit, SchreibwerkKern, WerkDesign,
//  MindModel, MindPainter, SwatchGrid, ToolboxStore, InkMapping.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Leiste mit den Aktionen am gewählten Knoten einer Mindmap.
struct MindBar: View {
    /// Zustand der Knoten.
    let mind: MindModel
    /// `true`, wenn Knoten Handschrift bekommen können (iPad).
    let canWrite: Bool

    /// `true` öffnet die Bildauswahl für das Bild des Knotens.
    @State private var isPhotoPickerShown = false
    /// `true` öffnet die Dateiauswahl für das Bild des Knotens.
    @State private var isFileImporterShown = false

    /// In der Auswahl „Bild“ Gewähltes, bis sie geschlossen ist.
    @State private var pendingImageChoice: MindImagePanel.Choice?

    /// Auswahl „Bild“ offen; der Zustand liegt wie bei der Farbwahl beim Modell.
    private var isImageChoiceShown: Binding<Bool> {
        Binding(get: { mind.isImageChoiceShown }, set: { mind.setImageChoiceShown($0) })
    }

    /// Farbwahl offen; der Zustand liegt beim Modell, damit die Fläche den Tipp erkennt, der sie schließt.
    private var isColorShown: Binding<Bool> {
        Binding(get: { mind.isColorShown }, set: { mind.setColorShown($0) })
    }

    /// Kapsel mit den Knöpfen.
    var body: some View {
        let node = mind.selected
        HStack(spacing: WerkSpacing.xSmall) {
            barButton("Unterpunkt", systemImage: "arrow.turn.down.right", identifier: "mind.addChild") {
                mind.addChild()
            }
            barButton("Nachbarpunkt", systemImage: "arrow.down.to.line", identifier: "mind.addSibling") {
                mind.addSibling()
            }
            Divider()
                .frame(height: 22)
            barButton("Text bearbeiten", systemImage: "character.cursor.ibeam", identifier: "mind.edit") {
                if let id = mind.selectedID {
                    mind.beginEditing(id)
                }
            }
            if canWrite {
                barButton("Handschrift", systemImage: "pencil.and.scribble", identifier: "mind.ink") {
                    mind.openInkPad()
                }
            }
            imageMenu
            barButton("Farbe", systemImage: "paintpalette", identifier: "mind.color") {
                mind.setColorShown(true)
            }
            // Dialog: mindmap.popover.farbe
            .popover(isPresented: isColorShown) {
                MindColorPanel(
                    selectedHex: mind.selectedID.map { MindPainter.colorHex(of: $0, in: mind.tree) },
                    canReset: node?.colorHex != nil
                ) { hex in
                    mind.setColor(hex)
                    mind.setColorShown(false)
                }
                .presentationCompactAdaptation(.popover)
            }
            barButton(
                node?.isCollapsed == true ? LocalizedStringKey("Ausklappen") : LocalizedStringKey("Einklappen"),
                systemImage: node?.isCollapsed == true ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left",
                identifier: "mind.collapse"
            ) {
                mind.toggleCollapsed()
            }
            .disabled(!mind.canCollapse)
            .opacity(mind.canCollapse ? 1 : 0.35)
            Divider()
                .frame(height: 22)
            barButton("Löschen", systemImage: "trash", identifier: "mind.delete") {
                mind.requestDelete()
            }
            .foregroundStyle(mind.isTopicSelected ? Color.secondary : Color.red)
            .disabled(mind.isTopicSelected)
            .opacity(mind.isTopicSelected ? 0.35 : 1)
        }
        .padding(.horizontal, WerkSpacing.regular)
        .padding(.vertical, WerkSpacing.xSmall)
        .background(WerkTheme.card, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .padding(.horizontal, WerkSpacing.regular)
        .imageSource(isPhotoPickerShown: $isPhotoPickerShown, isFileImporterShown: $isFileImporterShown, onPick: mind.imagePicked)
    }

    /// Knopf „Bild“ mit der Auswahl: Bild aus Fotos oder Dateien wählen, vorhandenes Bild entfernen.
    ///
    /// Die Auswahl ist ein Popover wie die Farbwahl, kein Menü des Systems: Ein Menü ließ auf kleineren iPads
    /// die Bildschirmtastatur erscheinen, sobald es sich über der Knotenebene öffnete.
    private var imageMenu: some View {
        barButton("Bild", systemImage: "photo", identifier: "mind.image") {
            mind.endEditing()
            mind.setImageChoiceShown(true)
        }
        // Dialog: mindmap.popover.bild
        .popover(isPresented: isImageChoiceShown) {
            MindImagePanel(canRemove: mind.selectedHasImage) { choice in
                pendingImageChoice = choice
                mind.setImageChoiceShown(false)
            }
            .onDisappear(perform: runImageChoice)
            .presentationCompactAdaptation(.popover)
        }
    }

    /// Führt aus, was in der Auswahl „Bild“ gewählt wurde – erst wenn sie geschlossen ist, damit sich die Auswahl des Systems darüber öffnen kann.
    private func runImageChoice() {
        guard let choice = pendingImageChoice else {
            return
        }
        pendingImageChoice = nil
        switch choice {
        case .photo:
            isPhotoPickerShown = true
        case .file:
            isFileImporterShown = true
        case .remove:
            mind.removeImage()
        }
    }

    /// Knopf der Leiste.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - action: Aktion beim Tippen.
    /// - Returns: Knopf.
    private func barButton(_ title: LocalizedStringKey, systemImage: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .medium))
                .frame(width: 40, height: 38)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(identifier)
    }
}

/// Auswahl „Bild“ eines Knotens: Foto, Bild aus Dateien und – bei einem Knoten mit Bild – „Bild entfernen“.
struct MindImagePanel: View {
    /// Was gewählt werden kann.
    enum Choice {
        /// Bild aus der Fotomediathek.
        case photo
        /// Bild aus einer Datei.
        case file
        /// Bild des Knotens entfernen.
        case remove
    }

    /// `true`, wenn der Knoten ein Bild hat, das sich entfernen lässt.
    let canRemove: Bool
    /// Übernimmt die Wahl.
    let choose: (Choice) -> Void

    /// Die Einträge untereinander.
    var body: some View {
        VStack(alignment: .leading, spacing: WerkSpacing.regular) {
            Button {
                choose(.photo)
            } label: {
                row("Foto", systemImage: "photo")
            }
            .accessibilityIdentifier("mind.image.photo")
            Button {
                choose(.file)
            } label: {
                row("Bild aus Dateien", systemImage: "folder")
            }
            .accessibilityIdentifier("mind.image.file")
            if canRemove {
                Button(role: .destructive) {
                    choose(.remove)
                } label: {
                    row("Bild entfernen", systemImage: "trash")
                }
                .accessibilityIdentifier("mind.image.remove")
            }
        }
        .padding(WerkSpacing.large)
        .frame(width: 260)
    }

    /// Zeile der Auswahl: über die ganze Breite antippbar.
    ///
    /// - Parameters:
    ///   - title: Beschriftung.
    ///   - systemImage: SF-Symbol.
    /// - Returns: Zeile.
    private func row(_ title: LocalizedStringKey, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
            .contentShape(Rectangle())
    }
}

/// Farbwahl eines Knotens: die Kennfarben und „Farbe zurücksetzen“.
struct MindColorPanel: View {
    /// Farbe, in der der Knoten gerade gezeichnet wird.
    let selectedHex: String?
    /// `true`, wenn der Knoten eine eigene Farbe trägt, die sich zurücksetzen lässt.
    let canReset: Bool
    /// Übernimmt die Wahl: Hex-Text oder `nil` für „zurücksetzen“.
    let choose: (String?) -> Void

    /// Bindung der Kennfarben an die Wahl.
    private var selection: Binding<WerkSwatch> {
        Binding(
            get: { WerkSwatch.from(hex: selectedHex) ?? .slate },
            set: { choose($0.rawValue) }
        )
    }

    /// Raster der Kennfarben und der Knopf zum Zurücksetzen.
    var body: some View {
        VStack(alignment: .leading, spacing: WerkSpacing.regular) {
            SwatchGrid(selection: selection)
            Button {
                choose(nil)
            } label: {
                Label("Farbe zurücksetzen", systemImage: "arrow.uturn.backward.circle")
            }
            .disabled(!canReset)
            .accessibilityIdentifier("mind.color.reset")
        }
        .padding(WerkSpacing.large)
        .frame(width: 320)
    }
}

/// Hält die Zeichnung des Schreibfelds, solange es offen ist.
@Observable
final class MindInkDraft {
    /// Zeichnung.
    var drawing = PKDrawing()
    /// Zähler: steigt, wenn die Fläche die Zeichnung neu übernehmen soll (Leeren).
    private(set) var resetVersion = 0
    /// Zähler: steigt, wenn die Fläche den letzten Strich zurücknehmen soll.
    private(set) var undoVersion = 0

    /// Legt die Zeichnung an.
    ///
    /// - Parameter drawing: vorhandene Handschrift des Knotens oder eine leere Zeichnung.
    init(drawing: PKDrawing = PKDrawing()) {
        self.drawing = drawing
    }

    /// Entfernt alle Striche.
    func clear() {
        drawing = PKDrawing()
        resetVersion += 1
    }

    /// Nimmt den zuletzt geschriebenen Strich zurück.
    func undoLastStroke() {
        guard !drawing.strokes.isEmpty else {
            return
        }
        drawing = PKDrawing(strokes: Array(drawing.strokes.dropLast()))
        undoVersion += 1
    }
}

/// PencilKit-Fläche des Schreibfelds.
struct MindInkCanvas: UIViewRepresentable {
    /// Zeichnung des Schreibfelds.
    let draft: MindInkDraft
    /// Werkzeug, mit dem geschrieben wird.
    let tool: PKTool

    /// Stift, mit dem geschrieben wird, wenn die Stiftleiste gerade kein Schreibwerkzeug führt.
    static let fallbackTool = PKInkingTool(.pen, color: .black, width: 4)

    /// Werkzeug des Schreibfelds zum Zustand der Stiftleiste.
    ///
    /// - Parameter state: Zustand der Stiftleiste.
    /// - Returns: der gewählte Stift; ist ein anderes Werkzeug gewählt, ein schwarzer Stift.
    static func tool(for state: ToolboxState) -> PKTool {
        state.activeTool == .pen ? InkMapping.tool(for: state) : fallbackTool
    }

    /// Legt den Vermittler an, der Änderungen der Zeichnung weitergibt.
    func makeCoordinator() -> Coordinator {
        Coordinator(draft: draft)
    }

    /// Baut die Fläche auf: immer hell, Schreiben mit Stift und Finger.
    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.overrideUserInterfaceStyle = .light
        canvas.backgroundColor = .white
        canvas.drawingPolicy = .anyInput
        canvas.isScrollEnabled = false
        canvas.drawing = draft.drawing
        canvas.tool = tool
        canvas.delegate = context.coordinator
        canvas.accessibilityIdentifier = "mind.ink.canvas"
        return canvas
    }

    /// Übernimmt Werkzeug und – nach „Leeren“ oder „Rückgängig“ – die Zeichnung.
    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        canvas.tool = tool
        let coordinator = context.coordinator
        if coordinator.shownReset != draft.resetVersion || coordinator.shownUndo != draft.undoVersion {
            coordinator.shownReset = draft.resetVersion
            coordinator.shownUndo = draft.undoVersion
            canvas.drawing = draft.drawing
        }
    }

    /// Gibt Änderungen der Zeichnung an das Schreibfeld weiter.
    final class Coordinator: NSObject, PKCanvasViewDelegate {
        /// Zeichnung des Schreibfelds.
        let draft: MindInkDraft
        /// Stand von „Leeren“, den die Fläche zeigt.
        var shownReset = 0
        /// Stand von „Rückgängig“, den die Fläche zeigt.
        var shownUndo = 0

        /// Legt den Vermittler an.
        ///
        /// - Parameter draft: Zeichnung des Schreibfelds.
        init(draft: MindInkDraft) {
            self.draft = draft
        }

        /// Die Zeichnung hat sich geändert.
        ///
        /// - Parameter canvasView: PencilKit-Fläche.
        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            if canvasView.drawing.dataRepresentation() != draft.drawing.dataRepresentation() {
                draft.drawing = canvasView.drawing
            }
        }
    }
}

/// Schreibfeld für die Handschrift eines Knotens.
struct MindInkPad: View {
    /// Zeichnung des Schreibfelds.
    @State private var draft: MindInkDraft
    /// Werkzeug, mit dem geschrieben wird.
    let tool: PKTool
    /// Übernimmt die Zeichnung; `nil` schließt ohne Änderung.
    let finish: (PKDrawing?) -> Void

    /// Legt das Schreibfeld an.
    ///
    /// - Parameters:
    ///   - drawing: vorhandene Handschrift des Knotens oder `nil`.
    ///   - tool: Werkzeug, mit dem geschrieben wird.
    ///   - finish: übernimmt die Zeichnung; `nil` schließt ohne Änderung.
    init(drawing: PKDrawing?, tool: PKTool, finish: @escaping (PKDrawing?) -> Void) {
        _draft = State(initialValue: MindInkDraft(drawing: drawing ?? PKDrawing()))
        self.tool = tool
        self.finish = finish
    }

    /// Schreibfläche mit Abbrechen, Rückgängig, Leeren und Fertig.
    var body: some View {
        NavigationStack {
            MindInkCanvas(draft: draft, tool: tool)
                .ignoresSafeArea(.container, edges: .bottom)
                .navigationTitle(Text("Handschrift"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Abbrechen") {
                            finish(nil)
                        }
                        .accessibilityIdentifier("mind.ink.cancel")
                    }
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button {
                            draft.undoLastStroke()
                        } label: {
                            Label("Rückgängig", systemImage: "arrow.uturn.backward")
                        }
                        .disabled(draft.drawing.strokes.isEmpty)
                        .accessibilityIdentifier("mind.ink.undo")
                        Button {
                            draft.clear()
                        } label: {
                            Label("Leeren", systemImage: "eraser")
                        }
                        .disabled(draft.drawing.strokes.isEmpty)
                        .accessibilityIdentifier("mind.ink.clear")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Fertig") {
                            finish(draft.drawing)
                        }
                        .accessibilityIdentifier("mind.ink.done")
                    }
                }
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled()
    }
}
