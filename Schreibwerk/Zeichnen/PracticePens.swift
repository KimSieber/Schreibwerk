//
//  PracticePens.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 20.12.2026 (v0.4.4)
//
//  Zweck: Stiftauswahl beim Üben in „Zeichnen lernen“ (SW-45).
//  - `PracticePens`: Zustand einer Übung rund um die Stifte – die eigene
//    Stiftleiste des Übens (getrennt von der der Notizen, je Gerät), das
//    Lineal, die Aufteilung der Leiste und die Rückgängig-Folge des
//    Zeichenfelds je Übungsart.
//  - `PracticeSession`: was eine Übung dafür bereitstellt (Zeichnung der
//    gewählten Übungsart).
//  - `PracticePenHost`: stellt die Stiftleiste über die Übung und die
//    runde Stiftpalette darüber.
//  - `PracticeUndoButtons`: „Rückgängig“ und „Wiederholen“.
//
//  Die Rückgängig-Folge führt Schreibwerk hier selbst (`SnapshotHistory`
//  im Kern): Das Zeichenfeld wird auch vom Programm gesetzt („Leeren“,
//  Wechsel der Übungsart), und die Folge von PencilKit brächte danach
//  Zurückgenommenes wieder (vgl. SW-47).
//
//  Abgrenzung: Aussehen und Bedienung der Leiste → PenToolbar; runde
//  Stiftpalette → PenRing; Zeichenfeld → SketchPad.
//
//  Abhängigkeiten: SwiftUI, Observation, PencilKit, SchreibwerkKern,
//  WerkDesign, ToolboxStore, PenToolbar, PenRing, PageCanvas (CanvasProxy),
//  InkMapping.
//

import Observation
import PencilKit
import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Was eine Übung für Stiftleiste und Rückgängig bereitstellt.
protocol PracticeSession: AnyObject {
    /// Zeichnung der gewählten Übungsart, in den Koordinaten des Zeichenfelds.
    var drawing: PKDrawing { get set }
    /// Kennung der gewählten Übungsart; jede Übungsart hat ihre eigene Rückgängig-Folge.
    var historyKey: String { get }
}

/// Stifte, Lineal und Rückgängig-Folge einer Übung.
@Observable
final class PracticePens: InkUndoing {
    /// Stiftleiste des Übens: eigener Speicher je Gerät, getrennt von den Notizen.
    let toolbox: ToolboxStore
    /// Zugang für Stiftleiste und Stiftpalette: Zustand der Palette, Rückgängig und Wiederholen.
    let proxy = CanvasProxy()
    /// Lineal eingeblendet.
    var isRulerOn = false
    /// Breite, die der Stiftleiste zur Verfügung steht.
    var width: CGFloat = .infinity
    /// Übung, deren Zeichenfeld bedient wird.
    @ObservationIgnored weak var session: (any PracticeSession)?
    /// Rückgängig-Folgen je Übungsart.
    private var histories: [String: SnapshotHistory<PKDrawing>] = [:]
    /// Einstellungen des Geräts (Belegung der Gesten am Apple Pencil).
    @ObservationIgnored private let defaults: UserDefaults
    /// `true` auf einem Gerät ohne Stifteingabe (iPhone): Dort zeichnet immer der Finger.
    let isFingerOnly: Bool

    /// Legt den Zustand an.
    ///
    /// - Parameters:
    ///   - defaults: Einstellungen des Geräts.
    ///   - isFingerOnly: `true` auf einem Gerät ohne Stifteingabe.
    init(defaults: UserDefaults = .standard, isFingerOnly: Bool = UIDevice.current.userInterfaceIdiom == .phone) {
        self.defaults = defaults
        self.isFingerOnly = isFingerOnly
        toolbox = ToolboxStore.practice(defaults: defaults)
        proxy.undoing = self
    }

    /// Knöpfe der Stiftleiste des Übens hinter den Stiften; ohne Stifteingabe entfällt „Mit dem Finger zeichnen“.
    var items: [PenBarItem] {
        PenBarItem.practice.filter { !isFingerOnly || $0 != .finger }
    }

    /// Aufteilung der Stiftleiste für die verfügbare Breite: was in der Leiste steht und was im Menü „Mehr“.
    var layout: ToolbarLayout {
        PenToolbar.layout(penCount: toolbox.state.pens.count, width: width, items: items)
    }

    /// `true`, wenn der Finger im Zeichenfeld zeichnet.
    var allowsFinger: Bool {
        isFingerOnly || toolbox.state.isFingerDrawingOn
    }

    /// Rückgängig-Folge der gewählten Übungsart.
    private var history: SnapshotHistory<PKDrawing> {
        session.flatMap { histories[$0.historyKey] } ?? SnapshotHistory()
    }

    /// `true`, wenn sich ein Schritt zurücknehmen lässt.
    var canUndo: Bool {
        history.canUndo
    }

    /// `true`, wenn sich ein Schritt wiederherstellen lässt.
    var canRedo: Bool {
        history.canRedo
    }

    /// Übernimmt eine Änderung des Nutzers aus dem Zeichenfeld als einen Schritt.
    ///
    /// - Parameter drawing: Zeichnung des Zeichenfelds nach der Änderung.
    func commit(_ drawing: PKDrawing) {
        guard let session, session.drawing != drawing else {
            return
        }
        histories[session.historyKey, default: SnapshotHistory()].record(session.drawing)
        session.drawing = drawing
        proxy.refresh()
    }

    /// Leert das Zeichenfeld der gewählten Übungsart – als Schritt, der sich zurücknehmen lässt.
    func clear() {
        commit(PKDrawing())
    }

    /// Nimmt den letzten Schritt im Zeichenfeld zurück.
    ///
    /// Das Zeichenfeld bekommt eine neu aufgebaute Zeichnung, damit zurückgenommene Striche mit dem nächsten Strich
    /// nicht wiederkommen (SW-47).
    func undo() {
        guard let session, let previous = histories[session.historyKey]?.undo(from: session.drawing) else {
            return
        }
        session.drawing = previous.rebuilt
        proxy.refresh()
    }

    /// Stellt den zuletzt zurückgenommenen Schritt wieder her.
    func redo() {
        guard let session, let next = histories[session.historyKey]?.redo(from: session.drawing) else {
            return
        }
        session.drawing = next.rebuilt
        proxy.refresh()
    }

    /// Führt die Aktion einer Geste am Apple Pencil aus. Die Belegung ist die des Geräts (Einstellungen), nicht die
    /// Kopie in der Stiftleiste des Übens.
    ///
    /// - Parameter gesture: Doppeltippen oder Drücken.
    func perform(_ gesture: PencilGestureKind) {
        let device = ToolboxState.decode(defaults.data(forKey: ToolboxStore.key))
        let action = gesture == .doubleTap ? device.doubleTapAction : device.squeezeAction
        var handled = false
        toolbox.update { handled = $0.perform(action) }
        guard !handled else {
            return
        }
        switch action {
        case .showPalette:
            proxy.toggleRing()
        case .undo:
            undo()
        default:
            break
        }
    }
}

/// Stellt die Stiftleiste des Übens über eine Übung und die runde Stiftpalette darüber.
struct PracticePenHost<Content: View>: View {
    /// Stifte, Lineal und Rückgängig-Folge der Übung.
    let pens: PracticePens
    /// Kennung der gewählten Übungsart; wechselt sie, gilt eine andere Rückgängig-Folge.
    let modeKey: String
    /// Inhalt der Übung.
    @ViewBuilder var content: Content

    /// Stiftleiste, darunter die Übung, darüber – solange sie offen ist – die Stiftpalette.
    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                PenToolbar(toolbox: pens.toolbox, proxy: pens.proxy, isRulerOn: Bindable(pens).isRulerOn, layout: pens.layout)
                    .padding(.top, WerkSpacing.regular)
                content
            }
            if pens.proxy.isRingShown {
                // Dialog: zeichnen.stiftpalette
                PenRing(toolbox: pens.toolbox, proxy: pens.proxy, hasAssignments: false)
            }
        }
        .background(HandWatcher(hand: pens.proxy.hand, isActive: !pens.allowsFinger).accessibilityHidden(true))
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width in
            pens.width = width
        }
        .onChange(of: modeKey) {
            pens.proxy.closeRing()
            pens.proxy.refresh()
        }
    }
}

/// „Rückgängig“ und „Wiederholen“ für das Zeichenfeld einer Übung.
struct PracticeUndoButtons: View {
    /// Stifte, Lineal und Rückgängig-Folge der Übung.
    let pens: PracticePens

    /// Zwei Knöpfe nebeneinander.
    var body: some View {
        HStack(spacing: WerkSpacing.large) {
            Button {
                pens.proxy.hand.press(pens.undo)
            } label: {
                Label("Rückgängig", systemImage: "arrow.uturn.backward")
            }
            .disabled(!pens.canUndo)
            .accessibilityIdentifier("sketch.undo")
            Button {
                pens.proxy.hand.press(pens.redo)
            } label: {
                Label("Wiederholen", systemImage: "arrow.uturn.forward")
            }
            .disabled(!pens.canRedo)
            .accessibilityIdentifier("sketch.redo")
        }
        .labelStyle(.iconOnly)
        .font(.title3)
    }
}
