//
//  PageTurnHint.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.3, SW-54)
//
//  Zweck: Anzeige beim Blättern mit dem Finger: Zieht ein Finger das Blatt
//  weit genug über seinen Rand, zeigt der Rand einen Pfeil mit der
//  Zielseite – so ist klar, was das Loslassen bewirkt. Dazu die Geste für
//  Ansichten ohne PencilKit-Fläche (`PullToTurn`: Auftragsliste).
//
//  Abgrenzung: Regeln → Kern (`PageTurn`); Geste auf dem Blatt →
//  PageCanvasView; was vor und nach einer Seite kommt → NoteEditorModel.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, CanvasProxy.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Zielseite eines Zugs über den Rand.
struct PageTurnTarget: Equatable {
    /// Richtung des Blätterns.
    let direction: PageTurnDirection
    /// Bezeichnung der Zielseite, z. B. „Seite 4“ oder „Aufträge“.
    let label: String
    /// `true`, wenn die Auftragsliste aufgeschlagen wird.
    var isList = false
}

/// Pfeil mit der Zielseite am Rand, an dem sie erscheint.
struct PageTurnHint: View {
    /// Zielseite oder `nil`, wenn das Loslassen nichts bewirkt.
    let target: PageTurnTarget?

    /// Kapsel am linken (vorige Seite) oder rechten Rand (nächste Seite), senkrecht in der Mitte; nimmt keine Berührung an.
    var body: some View {
        ZStack {
            if let target {
                HStack(spacing: WerkSpacing.small) {
                    if target.direction == .previous {
                        Image(systemName: "chevron.left")
                    }
                    Text(verbatim: target.label)
                        .lineLimit(1)
                    if target.direction == .next {
                        Image(systemName: "chevron.right")
                    }
                }
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, WerkSpacing.large)
                .padding(.vertical, WerkSpacing.regular)
                .background(WerkTheme.accent, in: Capsule())
                .shadow(color: .black.opacity(0.2), radius: 6, y: 2)
                .padding(WerkSpacing.regular)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: target.direction == .next ? .trailing : .leading)
                .transition(.opacity)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("page.turn.hint")
            }
        }
        .allowsHitTesting(false)
        .animation(.easeOut(duration: 0.12), value: target)
    }
}

/// Blättern durch Ziehen über den Rand für Ansichten ohne PencilKit-Fläche.
struct PullToTurn: ViewModifier {
    /// Lage des Inhalts, waagerecht.
    let edges: SheetEdges
    /// Meldet, was das Loslassen bewirkt (`isReleased` ist beim Loslassen `true`).
    let onPull: (PageTurnDirection?, _ isReleased: Bool) -> Void

    /// Lage des Inhalts beim Beginn des laufenden Zugs.
    @State private var start: SheetEdges?

    /// Verfolgt einen Finger neben dem Rollen her.
    func body(content: Content) -> some View {
        content.simultaneousGesture(
            DragGesture(minimumDistance: 10, coordinateSpace: .global)
                .onChanged { value in
                    let begun = start ?? edges
                    start = begun
                    onPull(PageTurn.direction(translation: CGPoint(x: value.translation.width, y: value.translation.height), edges: begun), false)
                }
                .onEnded { value in
                    let begun = start ?? edges
                    start = nil
                    onPull(PageTurn.direction(translation: CGPoint(x: value.translation.width, y: value.translation.height), edges: begun), true)
                }
        )
    }
}
