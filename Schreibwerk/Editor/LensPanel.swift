//
//  LensPanel.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 14.12.2026 (v0.1.6)
//
//  Zweck: Lupenleiste am unteren Rand des Editors – eine schmale Leiste
//  mit den Knöpfen für Korrekturen (Ränder setzen, Fenster nach links und
//  rechts, neue Zeile, schließen) und darunter die Schreibfläche.
//
//  - `LensPanel`: Leiste und Schreibfläche.
//  - `LensStrip`: bindet `LensStripView` an Notiz, Stiftleiste, Blatt und
//    Zustand der Lupe.
//
//  Abgrenzung: Der Rahmen auf dem Blatt gehört zur Zeichenfläche
//  (`PageCanvas`, `LensFrameView`).
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, NoteEditorModel,
//  ToolboxStore, PageCanvas (CanvasProxy), LensStore, LensStripView.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Lupenleiste: Knöpfe und Schreibfläche.
struct LensPanel: View {
    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Zugang zur Zeichenfläche des Blatts.
    let proxy: CanvasProxy
    /// Zustand der Lupe.
    let lens: LensStore

    /// Leiste mit den Knöpfen, darunter die Schreibfläche in fester Höhe.
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: WerkSpacing.small) {
                barButton("Linken Rand hier setzen", systemImage: "arrow.left.to.line", identifier: "lens.marginLeft") {
                    lens.setLeftMargin()
                }
                barButton("Rechten Rand hier setzen", systemImage: "arrow.right.to.line", identifier: "lens.marginRight") {
                    lens.setRightMargin()
                }
                Spacer(minLength: 0)
                barButton("Fenster nach links", systemImage: "arrow.left.square", identifier: "lens.left", isDisabled: lens.lens?.canNudge(-1) != true) {
                    lens.nudge(-1)
                }
                barButton("Fenster nach rechts", systemImage: "arrow.right.square", identifier: "lens.right", isDisabled: lens.lens?.canNudge(1) != true) {
                    lens.nudge(1)
                }
                barButton("Neue Zeile", systemImage: "return", identifier: "lens.newLine", isDisabled: lens.lens?.nextLineWindow == nil) {
                    lens.startNewLine()
                }
                barButton("Lupe schließen", systemImage: "xmark", identifier: "lens.close") {
                    lens.turnOff()
                }
            }
            .padding(.horizontal, WerkSpacing.regular)
            .frame(height: LensStore.barHeight)
            Divider()
            LensStrip(model: model, toolbox: toolbox, proxy: proxy, lens: lens)
                .frame(height: LensStore.stripHeight)
                .onGeometryChange(for: CGSize.self) { geometry in
                    geometry.size
                } action: { size in
                    lens.setStripSize(size)
                }
        }
        .background(WerkTheme.card)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("lens.panel")
    }

    /// Knopf der Leiste.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - isDisabled: Knopf gesperrt.
    ///   - action: Aktion beim Tippen.
    /// - Returns: Knopf.
    private func barButton(
        _ title: LocalizedStringKey, systemImage: String, identifier: String, isDisabled: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button {
            proxy.hand.press(action)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 40, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(WerkTheme.accent)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.35 : 1)
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(identifier)
    }
}

/// Schreibfläche der Lupe.
struct LensStrip: UIViewRepresentable {
    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Zugang zur Zeichenfläche des Blatts.
    let proxy: CanvasProxy
    /// Zustand der Lupe.
    let lens: LensStore

    /// Legt den Vermittler an.
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    /// Baut die Schreibfläche auf und verbindet sie mit dem Blatt.
    func makeUIView(context: Context) -> LensStripView {
        let view = LensStripView(frame: .zero)
        view.hand = proxy.hand
        let proxy = proxy
        let lens = lens
        view.onDraw = { drawing, added, held in
            proxy.view?.applyMirroredDrawing(drawing, addedStroke: added, endedWithHold: held)
        }
        view.onShape = { original, shape in
            proxy.view?.commitShape(original: original, shape: shape)
        }
        view.onAcceptField = {
            lens.acceptField()
        }
        view.onDismissField = {
            lens.dismissField()
        }
        view.sheetDidShow(proxy.view?.canvas.drawing ?? model.drawing)
        return view
    }

    /// Übergibt Seiteninhalt, Werkzeug und Stand der Lupe an die Schreibfläche.
    func updateUIView(_ view: LensStripView, context: Context) {
        if proxy.view?.mirror !== view {
            proxy.view?.mirror = view
        }
        let coordinator = context.coordinator
        let shown = Coordinator.Shown(
            page: model.page, content: model.contentVersion, images: model.images.count,
            assignments: model.assignments.pageID == model.currentPageID ? model.assignments.version : -1, slips: model.slips.version
        )
        if shown != coordinator.shown {
            coordinator.shown = shown
            view.showPage(model.renderInput)
        }
        view.apply(toolbox.state)
        view.show(lens.lens)
    }

    /// Merkt, welchen Stand der Seite die Schreibfläche zeigt.
    final class Coordinator {
        /// Stand des Untergrunds.
        struct Shown: Equatable {
            /// Beschreibung der Seite samt Textfeldern und Bildern.
            let page: PageMetadata?
            /// Stand des geladenen Seiteninhalts.
            let content: Int
            /// Anzahl der geladenen Bilder.
            let images: Int
            /// Stand der Aufträge der Seite.
            let assignments: Int
            /// Stand der Notizzettel.
            let slips: Int
        }

        /// Stand, den die Schreibfläche zeigt.
        var shown: Shown?
    }
}
