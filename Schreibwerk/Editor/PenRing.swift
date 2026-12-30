//
//  PenRing.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.3: neues Erscheinungsbild – schwebende,
//  durchscheinende Flächen mit Schatten, Bahnen für Stifte und Farben,
//  Aufspringen; Anordnung und Kennungen unverändert, Tippflächen 44 pt)
//  Geändert: 15.12.2026 (v0.2.4: ohne Einträge für Aufträge nutzbar – Whiteboard)
//  Geändert: 29.12.2026 (v0.7: Notizzettel, Formen und Radierer, SW-88;
//  auf Notizzetteln, SW-89; schließt nach jeder Auswahl, SW-91)
//
//  Zweck: Runde Stiftpalette – die eigenen Stifte im inneren Ring, der
//  Farbspeicher im äußeren, in der Mitte Rückgängig, Wiederherstellen und
//  der Radierer, darunter die Stärke, darüber die Einträge, die es am Ort
//  gibt (`RingPlace`). Sie schließt nach jeder Auswahl, bei der Stärke mit
//  dem Loslassen.
//  Erscheint über einen langen Druck auf die Seite (dann mit dem
//  Mittelpunkt an dieser Stelle), über eine Geste am Apple Pencil oder
//  über die Stiftleiste; ein Tipp daneben schließt sie.
//
//  Erscheinungsbild: Die Palette schwebt über der Seite – Flächen,
//  Schatten und das Aufspringen kommen aus WerkDesign (`werkFloating`,
//  `werkPop`). Die Seite bleibt darunter sichtbar und wird nur leicht
//  abgedunkelt.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, ToolboxStore,
//  PageCanvas (CanvasProxy), RingPlace (CanvasInsertion), InkMapping,
//  AssignmentChoice (AssignmentEntryButton).
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Runde Stiftpalette.
struct PenRing: View {
    /// Radius des Stiftrings in Punkt.
    static let penRadius: CGFloat = 86
    /// Radius des Farbrings in Punkt.
    static let colorRadius: CGFloat = 140

    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Zugang zur Zeichenfläche.
    let proxy: CanvasProxy
    /// Worüber die Palette liegt; danach richten sich die Einträge über der Scheibe.
    let place: RingPlace
    /// Legt an der Stelle der Palette einen Auftrag der gewählten Art an.
    var onAssign: (AssignmentKind) -> Void = { _ in }

    /// Höhe einer Zeile mit Einträgen in Punkt.
    static let entryHeight: CGFloat = 46
    /// Breite der Tippfläche eines Eintrags ohne Beschriftung in Punkt.
    static let entryWidth: CGFloat = 60
    /// Höhe des Stärkereglers in Punkt.
    static let sliderHeight: CGFloat = 54
    /// Abstand der Palette zum Rand der Fläche in Punkt.
    static let edge: CGFloat = 8
    /// Durchmesser der Scheibe mit den Ringen in Punkt.
    static var diskSize: CGFloat {
        2 * colorRadius + 56
    }
    /// Kantenlänge der Tippfläche eines Stifts und einer Farbe in Punkt.
    static let tapSize: CGFloat = 44
    /// Grund unter den Stiften: hell wie das Blatt, in heller und dunkler Darstellung.
    static let paper = Color(white: 0.98)
    /// Breite der Bahn, auf der die Stifte liegen, in Punkt.
    static let trackWidth: CGFloat = 52
    /// Durchmesser der Nabe mit Rückgängig und Wiederholen in Punkt.
    static var hubSize: CGFloat {
        2 * penRadius - trackWidth - 12
    }
    /// Deckkraft, mit der die Seite hinter der Palette abgedunkelt wird.
    static let scrimOpacity = 0.12
    /// Versatz der Knöpfe in der Nabe: zwei oben, einer unten, jeder mit voller Tippfläche und ohne Überschneidung.
    static let hubOffset = CGSize(width: 22, height: 22)

    /// `true`, sobald die Palette aufgesprungen ist.
    @State private var isShown = false

    /// Abstand zwischen Einträgen, Scheibe und Stärkeregler.
    static let spacing = WerkSpacing.xLarge
    /// Abstand zwischen zwei Zeilen mit Einträgen.
    static let rowSpacing = WerkSpacing.regular

    /// Platz über und unter dem Mittelpunkt der Scheibe, den die Palette braucht.
    ///
    /// - Parameter rows: Zahl der Zeilen mit Einträgen über der Scheibe.
    /// - Returns: Platz bis zum oberen und bis zum unteren Ende der Palette.
    static func reach(rows: Int) -> (above: CGFloat, below: CGFloat) {
        let entries = rows > 0 ? CGFloat(rows) * entryHeight + CGFloat(rows - 1) * rowSpacing + spacing : 0
        return (entries + diskSize / 2, diskSize / 2 + spacing + sliderHeight)
    }

    /// Mittelpunkt der Scheibe mit den Ringen.
    ///
    /// Verarbeitung: Nach einem langen Druck liegt der Mittelpunkt an dessen
    /// Stelle – so weit zum Rand hin verschoben, dass die Palette samt
    /// Einträgen und Stärkeregler ganz auf der Fläche bleibt. Ohne Stelle
    /// (Stiftleiste, Geste am Stift) oder auf einer zu kleinen Fläche steht
    /// die Palette in der Mitte.
    ///
    /// - Parameters:
    ///   - anchor: Stelle des langen Drucks in der Fläche oder `nil`.
    ///   - size: Größe der Fläche.
    ///   - rows: Zahl der Zeilen mit Einträgen über der Scheibe.
    /// - Returns: Mittelpunkt der Scheibe in der Fläche.
    static func diskCenter(anchor: CGPoint?, in size: CGSize, rows: Int) -> CGPoint {
        let (above, below) = reach(rows: rows)
        let centered = CGPoint(x: size.width / 2, y: size.height / 2 + (above - below) / 2)
        guard let anchor else {
            return centered
        }
        let lowX = edge + diskSize / 2, highX = size.width - edge - diskSize / 2
        let lowY = edge + above, highY = size.height - edge - below
        return CGPoint(
            x: lowX <= highX ? min(max(anchor.x, lowX), highX) : centered.x,
            y: lowY <= highY ? min(max(anchor.y, lowY), highY) : centered.y
        )
    }

    /// Mittelpunkt der ganzen Palette (Einträge, Scheibe, Stärkeregler) zu einem Mittelpunkt der Scheibe.
    ///
    /// - Parameters:
    ///   - diskCenter: Mittelpunkt der Scheibe.
    ///   - rows: Zahl der Zeilen mit Einträgen über der Scheibe.
    /// - Returns: Mittelpunkt des Stapels aus Einträgen, Scheibe und Stärkeregler.
    static func stackCenter(diskCenter: CGPoint, rows: Int) -> CGPoint {
        let (above, below) = reach(rows: rows)
        return CGPoint(x: diskCenter.x, y: diskCenter.y + (below - above) / 2)
    }

    /// Ort eines Eintrags auf einem Ring.
    ///
    /// - Parameters:
    ///   - index: Position des Eintrags.
    ///   - count: Anzahl der Einträge.
    ///   - radius: Radius des Rings.
    /// - Returns: Versatz vom Mittelpunkt; der erste Eintrag steht oben, weitere folgen im Uhrzeigersinn.
    static func offset(index: Int, count: Int, radius: CGFloat) -> CGSize {
        let angle = 2 * Double.pi * Double(index) / Double(max(count, 1)) - Double.pi / 2
        return CGSize(width: radius * CGFloat(cos(angle)), height: radius * CGFloat(sin(angle)))
    }

    /// Abgedunkelter Hintergrund, Einträge für Aufträge, Ringe und Stärkeregler.
    var body: some View {
        let state = toolbox.state
        ZStack {
            Color.black.opacity(isShown ? Self.scrimOpacity : 0)
                .ignoresSafeArea()
                .animation(WerkAnimation.standard, value: isShown)
                .onTapGesture {
                    proxy.closeRing()
                }
                .accessibilityIdentifier("ring.dismiss")
            GeometryReader { geometry in
                palette(state: state)
                    .werkPop(isShown: isShown)
                    .position(Self.stackCenter(
                        diskCenter: Self.diskCenter(anchor: proxy.ringAnchor?.point, in: geometry.size, rows: place.rowCount), rows: place.rowCount
                    ))
            }
        }
        .accessibilityAddTraits(.isModal)
        .onAppear {
            isShown = true
        }
    }

    /// Einträge, Scheibe mit den Ringen und Stärkeregler.
    ///
    /// - Parameter state: Zustand der Stiftleiste.
    /// - Returns: Stapel in fester Höhe, damit sich sein Mittelpunkt berechnen lässt.
    private func palette(state: ToolboxState) -> some View {
        VStack(spacing: Self.spacing) {
            if place.rowCount > 0 {
                VStack(spacing: Self.rowSpacing) {
                    if place.hasSheetEntries {
                        assignmentRow
                    }
                    if place.hasShapes {
                        insertionRow
                    }
                }
            }
            ZStack {
                disk
                ForEach(Array(state.colors.enumerated()), id: \.offset) { index, hex in
                    colorButton(hex, index: index, state: state)
                        .offset(Self.offset(index: index, count: state.colors.count, radius: Self.colorRadius))
                }
                ForEach(Array(state.pens.enumerated()), id: \.element.id) { index, pen in
                    penButton(pen, index: index, state: state)
                        .offset(Self.offset(index: index, count: state.pens.count, radius: Self.penRadius))
                }
                hub(state: state)
            }
            .frame(width: Self.diskSize, height: Self.diskSize)
            HStack(spacing: WerkSpacing.large) {
                Image(systemName: "lineweight")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Slider(value: widthBinding, in: 0...1) { isEditing in
                    // Die Stärke steht fest, sobald Finger oder Stift abheben (SW-91).
                    if !isEditing {
                        proxy.closeRing()
                    }
                }
                .accessibilityLabel(Text("Stärke"))
                .accessibilityIdentifier("ring.width")
            }
            .padding(.horizontal, WerkSpacing.xLarge)
            .frame(width: 2 * Self.colorRadius, height: Self.sliderHeight)
            .werkFloating(in: Capsule())
        }
    }

    /// Zeile mit den Einträgen „Auftrag“ und „Delegation“.
    private var assignmentRow: some View {
        HStack(spacing: WerkSpacing.large) {
            AssignmentEntryButton(kind: .own, title: "Auftrag", identifier: "ring.assignment") {
                onAssign(.own)
            }
            AssignmentEntryButton(kind: .delegation, title: "Delegation", identifier: "ring.delegation") {
                onAssign(.delegation)
            }
        }
        .frame(height: Self.entryHeight)
    }

    /// Zeile mit Notizzettel (nur auf dem Blatt), Rechteck und Ellipse.
    private var insertionRow: some View {
        let insertion = CanvasInsertion(proxy: proxy, toolbox: toolbox)
        return HStack(spacing: WerkSpacing.large) {
            if place.hasSheetEntries {
                entryButton(Text("Notizzettel"), systemImage: "note.text", identifier: "ring.slip") {
                    insertion.insertSlip()
                }
            }
            ForEach(ShapeLook.Outline.allCases, id: \.self) { outline in
                entryButton(Text(verbatim: outline.displayName), systemImage: outline.systemImage, identifier: "ring.shape.\(outline.rawValue)") {
                    insertion.insertShape(outline)
                }
            }
        }
        .frame(height: Self.entryHeight)
    }

    /// Eintrag ohne Beschriftung über der Scheibe.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - action: Aktion beim Tippen; sie schließt die Palette.
    /// - Returns: Knopf.
    private func entryButton(_ title: Text, systemImage: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 19, weight: .medium))
                .frame(width: Self.entryWidth, height: Self.entryHeight)
                .werkFloating(in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier(identifier)
    }

    /// Nabe: „Rückgängig“ und „Wiederholen“, darunter der Radierer.
    ///
    /// - Parameter state: Zustand der Stiftleiste.
    /// - Returns: drei Knöpfe.
    private func hub(state: ToolboxState) -> some View {
        let isErasing = state.activeTool == .eraser
        return ZStack {
            hubButton("Rückgängig", systemImage: "arrow.uturn.backward", identifier: "ring.undo", isDisabled: !proxy.canUndo, action: proxy.undo)
                .offset(x: -Self.hubOffset.width, y: -Self.hubOffset.height)
            hubButton("Wiederholen", systemImage: "arrow.uturn.forward", identifier: "ring.redo", isDisabled: !proxy.canRedo, action: proxy.redo)
                .offset(x: Self.hubOffset.width, y: -Self.hubOffset.height)
            hubButton("Radierer", systemImage: "eraser", identifier: "ring.eraser", isDisabled: false) {
                toolbox.update { $0.select(.eraser) }
            }
            .foregroundStyle(isErasing ? WerkTheme.accent : Color.primary)
            .accessibilityAddTraits(isErasing ? .isSelected : [])
            .offset(y: Self.hubOffset.height)
        }
    }

    /// Scheibe der Palette: schwebende Fläche, darauf die Bahn der Stifte und die Nabe in der Mitte.
    private var disk: some View {
        ZStack {
            WerkFloatingBackground(shape: Circle())
            // Bahn der Stifte: eine flache Rinne, die den inneren Ring zusammenhält.
            Circle()
                .strokeBorder(Color.primary.opacity(0.055), lineWidth: Self.trackWidth)
                .frame(width: 2 * Self.penRadius + Self.trackWidth, height: 2 * Self.penRadius + Self.trackWidth)
            // Nabe: kleine erhabene Scheibe für Rückgängig und Wiederholen.
            WerkFloatingBackground(shape: Circle(), elevation: .raised)
                .frame(width: Self.hubSize, height: Self.hubSize)
        }
        .accessibilityHidden(true)
    }

    /// Knopf der Nabe.
    ///
    /// - Parameters:
    ///   - title: Beschriftung für VoiceOver.
    ///   - systemImage: SF-Symbol.
    ///   - identifier: Kennung für Oberflächentests.
    ///   - isDisabled: Knopf gesperrt.
    ///   - action: Aktion beim Tippen; danach schließt die Palette (SW-91).
    /// - Returns: Knopf mit einer Tippfläche von 44 Punkt.
    private func hubButton(
        _ title: LocalizedStringKey, systemImage: String, identifier: String, isDisabled: Bool, action: @escaping () -> Void
    ) -> some View {
        Button {
            action()
            proxy.closeRing()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .opacity(isDisabled ? 0.3 : 1)
                .frame(width: Self.tapSize, height: Self.tapSize)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(identifier)
    }

    /// Bindung für die Stärke des gewählten Stifts.
    private var widthBinding: Binding<Double> {
        Binding(
            get: { toolbox.state.selectedPen.width },
            set: { width in toolbox.update { $0.updateSelectedPen(width: width) } }
        )
    }

    /// Knopf eines Stifts im inneren Ring.
    ///
    /// - Parameters:
    ///   - pen: Stift.
    ///   - index: Position im Ring.
    ///   - state: Zustand der Stiftleiste.
    /// - Returns: Knopf, der den Stift wählt.
    private func penButton(_ pen: PenPreset, index: Int, state: ToolboxState) -> some View {
        let isSelected = state.activeTool == .pen && state.selectedPenID == pen.id
        return Button {
            toolbox.update { $0.selectPen(pen.id) }
            proxy.closeRing()
        } label: {
            Image(systemName: pen.kind.systemImage)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Color(uiColor: InkMapping.color(hex: pen.colorHex)))
                .frame(width: Self.tapSize, height: Self.tapSize)
                .background {
                    // Jeder Stift liegt auf einer Scheibe in der Farbe des Blatts: So bleibt die Tinte auch in der dunklen
                    // Darstellung erkennbar. Die Scheibe des gewählten Stifts ist größer und erhaben.
                    Circle()
                        .fill(Self.paper)
                        .padding(isSelected ? 0 : 5)
                        .shadow(color: .black.opacity(isSelected ? 0.18 : 0.08), radius: isSelected ? 5 : 2, y: isSelected ? 2 : 1)
                }
                .overlay(Circle().strokeBorder(WerkTheme.accent, lineWidth: isSelected ? 2 : 0))
                .scaleEffect(isSelected ? 1.08 : 1)
                .animation(WerkAnimation.quick, value: isSelected)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: pen.kind.displayName))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("ring.pen.\(index)")
    }

    /// Knopf einer Farbe im äußeren Ring.
    ///
    /// - Parameters:
    ///   - hex: Farbe als Hex-Text.
    ///   - index: Position im Ring.
    ///   - state: Zustand der Stiftleiste.
    /// - Returns: Knopf, der dem gewählten Stift die Farbe gibt.
    private func colorButton(_ hex: String, index: Int, state: ToolboxState) -> some View {
        let isSelected = hex.uppercased() == state.selectedPen.colorHex.uppercased()
        return Button {
            toolbox.update { $0.updateSelectedPen(colorHex: hex) }
            proxy.closeRing()
        } label: {
            Circle()
                .fill(Color(uiColor: InkMapping.color(hex: hex)))
                .frame(width: 30, height: 30)
                .overlay(Circle().strokeBorder(Color.white.opacity(0.7), lineWidth: 1.5))
                .shadow(color: .black.opacity(0.22), radius: isSelected ? 4 : 2, y: 1)
                .padding(4)
                .overlay(Circle().strokeBorder(WerkTheme.accent, lineWidth: isSelected ? 2 : 0))
                .scaleEffect(isSelected ? 1.12 : 1)
                .animation(WerkAnimation.quick, value: isSelected)
                .frame(width: Self.tapSize, height: Self.tapSize)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: hex))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("ring.color.\(index)")
    }
}
