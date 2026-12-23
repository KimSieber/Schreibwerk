//
//  OwnSketchViews.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.6)
//  Geändert: 20.12.2026 (v0.4.4: eigene Stiftleiste beim Üben, SW-45)
//
//  Zweck: Ansichten der eigenen Vorlagen von „Zeichnen lernen“ (SW-35):
//  Wahl und Entfernen des Ordners (in „Zeichnen lernen“ und in den
//  Einstellungen), die eigenen Rubriken unter den eingebauten, das Raster
//  einer Rubrik mit Vorschaubildern und das Üben mit einem eigenen Bild
//  (Durchpausen mit einstellbarer Deckkraft, Frei üben).
//
//  Abgrenzung: Zustand und Laden → `OwnSketchModel`; Übungsstand, „Geübt“
//  und das Ablegen als Notiz → `SketchModel` und `SketchPracticeBar`.
//  Eigene Vorlagen lassen sich nicht als Symbol einfügen.
//
//  Abhängigkeiten: SwiftUI, PencilKit, UniformTypeIdentifiers,
//  SchreibwerkKern, WerkDesign, OwnSketchModel, SketchModel,
//  SketchPracticeView (Zeichenfeld), ToolboxStore, LibraryModel.
//

import PencilKit
import SchreibwerkKern
import SwiftUI
import UniformTypeIdentifiers
import WerkDesign

/// Knöpfe „Ordner für eigene Vorlagen wählen“ und „Ordner entfernen“ mit der Ordnerwahl des Systems.
struct OwnFolderControls: View {
    /// Zustand der eigenen Vorlagen.
    let own: OwnSketchModel

    /// `true`, solange die Ordnerwahl offen ist.
    @State private var isPickerShown = false

    /// Beide Knöpfe untereinander; „Ordner entfernen“ nur, wenn ein Ordner gewählt ist.
    var body: some View {
        Button {
            isPickerShown = true
        } label: {
            Label("Ordner für eigene Vorlagen wählen", systemImage: "folder.badge.plus")
        }
        .accessibilityIdentifier("sketch.own.choose")
        // Dialog: zeichnen.eigene.ordnerwahl
        .fileImporter(isPresented: $isPickerShown, allowedContentTypes: [.folder]) { result in
            if case .success(let url) = result {
                Task { await own.choose(url) }
            }
        }
        if own.hasFolder {
            Button(role: .destructive) {
                own.remove()
            } label: {
                Label("Ordner entfernen", systemImage: "folder.badge.minus")
            }
            .accessibilityIdentifier("sketch.own.remove")
        }
        if let message = own.errorMessage {
            Text(verbatim: message)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("sketch.own.error")
        }
    }
}

/// Stand des Ordners für eigene Vorlagen als Text.
enum OwnFolderText {
    /// Bezeichnung des Ordners für die Einstellungen.
    ///
    /// - Parameters:
    ///   - phase: Stand des Ordners.
    ///   - name: Name des gewählten Ordners.
    /// - Returns: Name des Ordners, „Kein Ordner gewählt“ oder der Hinweis, dass er nicht erreichbar ist.
    static func location(phase: OwnSketchModel.Phase, name: String?) -> String {
        let folder = name ?? ""
        switch phase {
        case .none:
            return String(localized: "Kein Ordner gewählt")
        case .unreachable:
            return String(localized: "„\(folder)“ – nicht erreichbar")
        case .loading, .ready:
            return folder
        }
    }

    /// Meldung unter den eingebauten Vorlagen, wenn der Ordner nichts zeigt.
    ///
    /// - Parameters:
    ///   - phase: Stand des Ordners.
    ///   - name: Name des gewählten Ordners.
    ///   - isEmpty: `true`, wenn der Ordner keine Bilder enthält.
    /// - Returns: Meldung oder `nil`, wenn Rubriken zu zeigen sind.
    static func notice(phase: OwnSketchModel.Phase, name: String?, isEmpty: Bool) -> String? {
        let folder = name ?? ""
        switch phase {
        case .none:
            return String(localized: "Wähle einen Ordner mit Bildern. Jeder Unterordner wird eine Rubrik, jedes Bild darin eine Vorlage zum Durchpausen und freien Üben.")
        case .unreachable:
            return String(localized: "Der Ordner „\(folder)“ ist nicht erreichbar. Die eingebauten Vorlagen kannst du weiter nutzen.")
        case .loading:
            return isEmpty ? String(localized: "Wird geladen …") : nil
        case .ready:
            return isEmpty ? String(localized: "Der Ordner „\(folder)“ enthält keine Bilder.") : nil
        }
    }
}

/// Bild einer eigenen Vorlage auf weißer, quadratischer Fläche – oder der Platzhalter, solange es lädt.
struct OwnFigure: View {
    /// Vorlage.
    let template: OwnTemplate
    /// Zustand der eigenen Vorlagen.
    let own: OwnSketchModel

    /// Vorschaubild, eingepasst; lädt es noch, dreht sich die Anzeige, und ein unlesbares Bild trägt ein Zeichen.
    var body: some View {
        ZStack {
            Color.white
            if let image = own.thumbnail(of: template) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(4)
            } else if own.isBroken(template) {
                Image(systemName: "photo.badge.exclamationmark")
                    .font(.title2)
                    .foregroundStyle(Color.black.opacity(0.35))
            } else {
                ProgressView()
                    .tint(Color.black.opacity(0.45))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.primary.opacity(0.12), lineWidth: 0.5))
        .accessibilityHidden(true)
        .task(id: OwnThumbnailCache.key(for: template)) {
            while !(await own.loadThumbnail(template)), !Task.isCancelled {
                try? await Task.sleep(for: OwnSketchModel.retryInterval)
            }
        }
    }
}

/// Kachel einer eigenen Vorlage: Vorschaubild, Name und Übungsstand.
struct OwnTile: View {
    /// Vorlage.
    let template: OwnTemplate
    /// Zustand der eigenen Vorlagen.
    let own: OwnSketchModel
    /// Anzahl der Markierungen „Geübt“.
    let practiced: Int

    /// Bild über dem Namen; geübte Vorlagen tragen ein Zeichen mit der Anzahl.
    var body: some View {
        VStack(alignment: .leading, spacing: WerkSpacing.small) {
            OwnFigure(template: template, own: own)
                .overlay(alignment: .topTrailing) {
                    if practiced > 0 {
                        Label {
                            Text(verbatim: String(practiced))
                        } icon: {
                            Image(systemName: "checkmark.circle.fill")
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WerkTheme.accent)
                        .padding(WerkSpacing.small)
                    }
                }
            Text(verbatim: template.title)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: template.title))
        .accessibilityValue(Text(verbatim: SketchModel.statusText(practiced)))
        .accessibilityAddTraits(.isButton)
    }
}

/// Raster eigener Vorlagen; ein Tipp wählt eine aus.
struct OwnGrid: View {
    /// Gezeigte Vorlagen.
    let templates: [OwnTemplate]
    /// Zustand der eigenen Vorlagen.
    let own: OwnSketchModel
    /// Übungsstand je Vorlage.
    let practiced: (String) -> Int
    /// Wird mit der angetippten Vorlage aufgerufen.
    let choose: (OwnTemplate) -> Void

    /// Spalten des Rasters.
    private let columns = [GridItem(.adaptive(minimum: 104, maximum: 150), spacing: WerkSpacing.xLarge, alignment: .top)]

    /// Kacheln in gleich breiten Spalten.
    var body: some View {
        LazyVGrid(columns: columns, spacing: WerkSpacing.xLarge) {
            ForEach(templates) { template in
                Button {
                    choose(template)
                } label: {
                    OwnTile(template: template, own: own, practiced: practiced(template.id))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("sketch.own.template." + template.title)
            }
        }
    }
}

/// Eigene Rubriken unter den eingebauten: Überschrift, Karten, Meldungen und die Wahl des Ordners.
struct OwnSketchSection: View {
    /// Zustand der eigenen Vorlagen.
    let own: OwnSketchModel
    /// Zustand des Bereichs (Übungsstand).
    let sketches: SketchModel
    /// Wird mit der angetippten Rubrik aufgerufen.
    let open: (OwnCategory) -> Void

    /// Breitenklasse: schmal auf dem iPhone und in geteilter Ansicht.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// Überschrift „Eigene Vorlagen“, darunter Rubriken oder Meldung und die Knöpfe zum Ordner.
    var body: some View {
        VStack(alignment: .leading, spacing: WerkSpacing.xLarge) {
            Label {
                Text("Eigene Vorlagen")
            } icon: {
                Image(systemName: "folder").accessibilityHidden(true)
            }
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("sketch.own.header")
            ForEach(own.catalog.categories) { category in
                Button {
                    open(category)
                } label: {
                    card(category)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("sketch.own.category." + category.name)
            }
            if let notice = OwnFolderText.notice(phase: own.phase, name: own.folderName, isEmpty: own.catalog.isEmpty) {
                Text(verbatim: notice)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("sketch.own.notice")
            }
            VStack(alignment: .leading, spacing: WerkSpacing.large) {
                OwnFolderControls(own: own)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Karte einer eigenen Rubrik: Ordnerzeichen, Name, Umfang, Übungsstand und die ersten Bilder.
    ///
    /// - Parameter category: Rubrik.
    /// - Returns: Karte über die ganze Breite.
    private func card(_ category: OwnCategory) -> some View {
        let practiced = OwnSketchModel.practicedCount(in: category, count: sketches.count)
        // In schmaler Darstellung (iPhone) zwei Bilder statt drei, damit der Name nicht in Silben zerfällt.
        let shown = horizontalSizeClass == .compact ? 2 : 3
        return HStack(spacing: WerkSpacing.xLarge) {
            VStack(alignment: .leading, spacing: WerkSpacing.xSmall) {
                Label {
                    Text(verbatim: category.name)
                } icon: {
                    Image(systemName: "folder").accessibilityHidden(true)
                }
                .font(.headline)
                Text(SketchBrowserView.summary(count: category.templates.count, practiced: practiced))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: WerkSpacing.regular)
            HStack(spacing: WerkSpacing.regular) {
                ForEach(category.templates.prefix(shown)) { template in
                    OwnFigure(template: template, own: own)
                        .frame(width: 52, height: 52)
                }
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .werkCard(padding: WerkSpacing.xLarge)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Eigene Rubrik „\(category.name)“"))
        .accessibilityValue(Text(SketchBrowserView.summary(count: category.templates.count, practiced: practiced)))
        .accessibilityAddTraits(.isButton)
    }
}

/// Vorlagen einer eigenen Rubrik als Raster.
struct OwnCategoryView: View {
    /// Name der gezeigten Rubrik.
    let name: String
    /// Zustand der eigenen Vorlagen.
    let own: OwnSketchModel
    /// Zustand des Bereichs (Übungsstand).
    let sketches: SketchModel
    /// Bibliothek.
    let library: LibraryModel

    /// Geöffnete Vorlage.
    @State private var opened: OwnTemplate?

    /// Raster der Vorlagen; nach dem Ziehen nach unten wird der Ordner neu gelesen.
    var body: some View {
        ScrollView {
            if let category = own.catalog.category(name) {
                OwnGrid(templates: category.templates, own: own, practiced: sketches.count) { template in
                    opened = template
                }
                .padding(WerkSpacing.xxLarge)
            } else {
                Text(verbatim: OwnFolderText.notice(phase: own.phase, name: own.folderName, isEmpty: true) ?? "")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(WerkSpacing.xxLarge)
                    .accessibilityIdentifier("sketch.own.notice")
            }
        }
        .werkBackground()
        .navigationTitle(Text(verbatim: name))
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await own.reload()
        }
        .navigationDestination(item: $opened) { template in
            OwnPracticeView(template: template, own: own, sketches: sketches, library: library)
        }
    }
}

/// Üben mit einem eigenen Bild: Durchpausen und Frei üben.
struct OwnPracticeView: View {
    /// Zustand der eigenen Vorlagen.
    let own: OwnSketchModel
    /// Zustand des Bereichs (Übungsstand).
    let sketches: SketchModel
    /// Bibliothek; nimmt die Notiz auf, die aus der Übung entsteht.
    let library: LibraryModel

    /// Ablauf der Übung.
    @State private var session: OwnSketchSession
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
    ///   - own: Zustand der eigenen Vorlagen.
    ///   - sketches: Zustand des Bereichs.
    ///   - library: Bibliothek.
    ///   - defaults: Einstellungen des Geräts mit der Stiftleiste des Übens.
    init(template: OwnTemplate, own: OwnSketchModel, sketches: SketchModel, library: LibraryModel, defaults: UserDefaults = .standard) {
        self.own = own
        self.sketches = sketches
        self.library = library
        let session = OwnSketchSession(template: template)
        let pens = PracticePens(defaults: defaults)
        pens.session = session
        _session = State(initialValue: session)
        _pens = State(initialValue: pens)
    }

    /// Auswahl der Art, Zeichenfeld, Hinweis und Bedienung.
    var body: some View {
        PracticePenHost(pens: pens, modeKey: session.historyKey) {
            practice
        }
        .werkBackground()
        .navigationTitle(Text(verbatim: session.template.title))
        .navigationBarTitleDisplayMode(.inline)
        .modifier(
            SketchPracticeBar(
                sketches: sketches, templateID: session.template.id, canAdopt: !session.drawing.strokes.isEmpty, pens: pens
            ) {
                if let note = await sketches.adopt(session.drawing, side: session.padSide, title: session.template.title, into: library) {
                    adoptedTitle = note.title
                }
            }
        )
        .task {
            await session.loadImage(from: own)
        }
    }

    /// Die Übung unter der Stiftleiste: Auswahl der Art, Zeichenfeld, Hinweis und Bedienung.
    private var practice: some View {
        VStack(spacing: WerkSpacing.xLarge) {
            Picker("Art des Übens", selection: Bindable(session).mode) {
                ForEach(OwnSketchMode.allCases) { mode in
                    Text(verbatim: mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("sketch.mode")
            field
            Text(verbatim: session.hint)
                .font(.body)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 520, minHeight: 44, alignment: .top)
                .accessibilityIdentifier("sketch.hint")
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

    /// Weißes, quadratisches Feld.
    private var sheet: some View {
        RoundedRectangle(cornerRadius: WerkCornerRadius.large, style: .continuous)
            .fill(Color.white)
            .overlay(RoundedRectangle(cornerRadius: WerkCornerRadius.large, style: .continuous).stroke(Color.primary.opacity(0.14), lineWidth: 0.5))
    }

    /// Bild der Vorlage, eingepasst – oder der Hinweis, dass es lädt oder sich nicht lesen lässt.
    @ViewBuilder private var picture: some View {
        if let image = session.image {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .accessibilityLabel(Text(verbatim: session.template.title))
                .accessibilityIdentifier("sketch.model")
        } else if session.isImageMissing {
            Text("Dieses Bild lässt sich nicht lesen.")
                .font(.footnote)
                .foregroundStyle(Color.black.opacity(0.55))
                .multilineTextAlignment(.center)
                .padding(WerkSpacing.large)
                .accessibilityIdentifier("sketch.own.missing")
        } else {
            VStack(spacing: WerkSpacing.small) {
                ProgressView()
                    .tint(Color.black.opacity(0.45))
                Text("Wird geladen …")
                    .font(.footnote)
                    .foregroundStyle(Color.black.opacity(0.55))
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("sketch.own.loading")
        }
    }

    /// Zeichenfeld der gewählten Art des Übens.
    @ViewBuilder private var field: some View {
        switch session.mode {
        case .trace:
            ZStack {
                sheet
                picture
                    .opacity(session.image == nil ? 1 : session.opacity)
                    .padding(WerkSpacing.regular)
                pad
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 520)
        case .free:
            let layout = sizeClass == .compact ? AnyLayout(VStackLayout(spacing: WerkSpacing.large)) : AnyLayout(HStackLayout(alignment: .top, spacing: WerkSpacing.xLarge))
            layout {
                ZStack {
                    sheet
                    picture
                        .padding(WerkSpacing.small)
                }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: sizeClass == .compact ? 130 : 240)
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

    /// Bedienung: beim Durchpausen der Regler für die Deckkraft des Bilds, immer „Leeren“.
    private var controls: some View {
        HStack(spacing: WerkSpacing.section) {
            if session.mode == .trace {
                HStack(spacing: WerkSpacing.regular) {
                    Image(systemName: "circle.lefthalf.filled")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Slider(value: Bindable(session).opacity, in: OwnSketchSession.opacityRange) {
                        Text("Deckkraft des Bilds")
                    }
                    .accessibilityIdentifier("sketch.own.opacity")
                }
                .frame(maxWidth: 260)
            }
            PracticeUndoButtons(pens: pens)
            Button {
                pens.proxy.hand.press(pens.clear)
            } label: {
                Label("Leeren", systemImage: "eraser")
                    .labelStyle(.titleAndIcon)
            }
            .disabled(session.drawing.strokes.isEmpty)
            .accessibilityIdentifier("sketch.clear")
        }
        .frame(minHeight: 44)
    }
}
