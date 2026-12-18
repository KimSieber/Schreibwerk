//
//  SketchBrowserView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.6)
//  Geändert: 18.12.2026 (v0.3.6: eigene Rubriken unter den eingebauten, Suche findet auch eigene Vorlagen)
//
//  Zweck: Übersicht des Bereichs „Zeichnen lernen“: die Gruppen der
//  Vorlagen, darin die Vorlagen als Raster mit Namen und Übungsstand, und
//  die Suche nach Namen über alle Gruppen. Dieselbe Kachel dient der
//  Auswahl eines Symbols beim Einfügen (`SketchPickerSheet`).
//
//  Abgrenzung: Üben → `SketchPracticeView`.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, SketchModel,
//  SketchSupport, LibraryModel.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Kachel einer Vorlage: Bild, Name und – in der Übersicht – der Übungsstand.
struct SketchTile: View {
    /// Vorlage.
    let template: SketchTemplate
    /// Anzahl der Markierungen „Geübt“; `nil` blendet den Übungsstand aus (Auswahl eines Symbols).
    let practiced: Int?

    /// Bild über dem Namen; geübte Vorlagen tragen ein Zeichen mit der Anzahl.
    var body: some View {
        VStack(alignment: .leading, spacing: WerkSpacing.small) {
            SketchFigure(template: template)
                .overlay(alignment: .topTrailing) {
                    if let practiced, practiced > 0 {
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
            Text(verbatim: template.name.localized)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: template.name.localized))
        .accessibilityValue(Text(verbatim: practiced.map { SketchModel.statusText($0) } ?? ""))
        .accessibilityAddTraits(.isButton)
    }
}

/// Raster von Vorlagen; ein Tipp wählt eine aus.
struct SketchGrid: View {
    /// Gezeigte Vorlagen.
    let templates: [SketchTemplate]
    /// Übungsstand je Vorlage; `nil` blendet ihn aus.
    let practiced: ((String) -> Int)?
    /// Anfang der Kennung einer Kachel für Oberflächentests.
    let identifierPrefix: String
    /// Wird mit der angetippten Vorlage aufgerufen.
    let choose: (SketchTemplate) -> Void

    /// Spalten des Rasters.
    private let columns = [GridItem(.adaptive(minimum: 104, maximum: 150), spacing: WerkSpacing.xLarge, alignment: .top)]

    /// Kacheln in gleich breiten Spalten.
    var body: some View {
        LazyVGrid(columns: columns, spacing: WerkSpacing.xLarge) {
            ForEach(templates) { template in
                Button {
                    choose(template)
                } label: {
                    SketchTile(template: template, practiced: practiced?(template.id))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(identifierPrefix + template.id)
            }
        }
    }
}

/// Übersicht des Bereichs „Zeichnen lernen“.
struct SketchBrowserView: View {
    /// Breitenklasse: schmal auf dem iPhone und in geteilter Ansicht.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Bibliothek; nimmt Notizen auf, die aus einer Übung entstehen.
    let library: LibraryModel

    /// Zustand des Bereichs.
    @State private var sketches: SketchModel
    /// Eigene Vorlagen aus dem Ordner dieses Geräts.
    @State private var own: OwnSketchModel
    /// Geöffnete Gruppe.
    @State private var openedGroup: SketchGroup?
    /// Kennung der Vorlage, die aus der Suche geöffnet wurde.
    @State private var openedTemplate: String?
    /// Geöffnete eigene Rubrik.
    @State private var openedCategory: OwnCategory?
    /// Eigene Vorlage, die aus der Suche geöffnet wurde.
    @State private var openedOwn: OwnTemplate?

    /// Legt die Übersicht an.
    ///
    /// - Parameters:
    ///   - library: Bibliothek.
    ///   - sketches: Zustand des Bereichs; Vorgabe ist ein neuer über der Ablage der Bibliothek.
    ///   - own: eigene Vorlagen; Vorgabe ist ein neuer Zustand über den Einstellungen des Geräts.
    init(library: LibraryModel, sketches: SketchModel? = nil, own: OwnSketchModel? = nil) {
        self.library = library
        _sketches = State(initialValue: sketches ?? SketchModel(service: library.service))
        _own = State(initialValue: own ?? OwnSketchModel())
    }

    /// Gruppen als Karten oder – bei einem Suchtext – die passenden Vorlagen.
    var body: some View {
        ScrollView {
            if sketches.isSearching {
                searchResults
            } else {
                groupList
            }
        }
        .werkBackground()
        .navigationTitle("Zeichnen lernen")
        .searchable(text: Bindable(sketches).searchText, prompt: Text("Vorlagen suchen"))
        .navigationDestination(item: $openedGroup) { group in
            SketchGroupView(group: group, sketches: sketches, library: library)
        }
        .navigationDestination(item: $openedTemplate) { id in
            if let template = sketches.catalog.template(id) {
                SketchPracticeView(template: template, sketches: sketches, library: library)
            }
        }
        .navigationDestination(item: $openedCategory) { category in
            OwnCategoryView(name: category.name, own: own, sketches: sketches, library: library)
        }
        .navigationDestination(item: $openedOwn) { template in
            OwnPracticeView(template: template, own: own, sketches: sketches, library: library)
        }
        .refreshable {
            await own.reload()
            await sketches.reload()
        }
        .task {
            await sketches.reload()
            await own.reload()
        }
    }

    /// Karten der Gruppen untereinander, darunter die eigenen Rubriken.
    private var groupList: some View {
        LazyVStack(spacing: WerkSpacing.xLarge) {
            ForEach(sketches.groups, id: \.self) { group in
                Button {
                    openedGroup = group
                } label: {
                    groupCard(group)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(group.testIdentifier)
            }
            OwnSketchSection(own: own, sketches: sketches) { category in
                openedCategory = category
            }
            .padding(.top, WerkSpacing.large)
        }
        .padding(WerkSpacing.xxLarge)
    }

    /// Karte einer Gruppe: Titel, Umfang, Übungsstand und die ersten Vorlagen als Bild.
    ///
    /// - Parameter group: Gruppe.
    /// - Returns: Karte über die ganze Breite.
    private func groupCard(_ group: SketchGroup) -> some View {
        let templates = sketches.catalog.templates(in: group)
        // In schmaler Darstellung (iPhone) zwei Bilder statt drei, damit der Titel nicht in Silben zerfällt.
        let shown = horizontalSizeClass == .compact ? 2 : 3
        return HStack(spacing: WerkSpacing.xLarge) {
            VStack(alignment: .leading, spacing: WerkSpacing.xSmall) {
                Text(verbatim: group.title)
                    .font(.headline)
                Text(Self.summary(count: templates.count, practiced: sketches.practicedCount(in: group)))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: WerkSpacing.regular)
            HStack(spacing: WerkSpacing.regular) {
                ForEach(templates.prefix(shown)) { template in
                    SketchFigure(template: template, lineWidth: 1.5)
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
        .accessibilityLabel(Text(verbatim: group.title))
        .accessibilityValue(Text(Self.summary(count: templates.count, practiced: sketches.practicedCount(in: group))))
        .accessibilityAddTraits(.isButton)
    }

    /// Umfang und Übungsstand einer Gruppe als Text.
    ///
    /// - Parameters:
    ///   - count: Zahl der Vorlagen.
    ///   - practiced: Zahl der geübten Vorlagen.
    /// - Returns: z. B. „16 Vorlagen, 3 geübt“; bei einer einzigen Vorlage „1 Vorlage, 0 geübt“.
    static func summary(count: Int, practiced: Int) -> String {
        if count == 1 {
            return String(localized: "1 Vorlage, \(String(practiced)) geübt")
        }
        return String(localized: "\(String(count)) Vorlagen, \(String(practiced)) geübt")
    }

    /// Vorlagen, die zum Suchtext passen – eingebaute und darunter eigene –, oder der Hinweis, dass es keine gibt.
    @ViewBuilder private var searchResults: some View {
        let results = sketches.results
        let ownResults = own.results(sketches.searchText)
        if results.isEmpty && ownResults.isEmpty {
            ContentUnavailableView("Keine Vorlage gefunden", systemImage: "magnifyingglass")
                .padding(.top, 60)
                .accessibilityIdentifier("sketch.search.empty")
        } else {
            LazyVStack(alignment: .leading, spacing: WerkSpacing.xLarge) {
                if !results.isEmpty {
                    SketchGrid(templates: results, practiced: sketches.count, identifierPrefix: "sketch.template.") { template in
                        openedTemplate = template.id
                    }
                }
                if !ownResults.isEmpty {
                    Label {
                        Text("Eigene Vorlagen")
                    } icon: {
                        Image(systemName: "folder").accessibilityHidden(true)
                    }
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("sketch.own.header")
                    OwnGrid(templates: ownResults, own: own, practiced: sketches.count) { template in
                        openedOwn = template
                    }
                }
            }
            .padding(WerkSpacing.xxLarge)
        }
    }
}

/// Vorlagen einer Gruppe als Raster.
struct SketchGroupView: View {
    /// Gezeigte Gruppe.
    let group: SketchGroup
    /// Zustand des Bereichs.
    let sketches: SketchModel
    /// Bibliothek.
    let library: LibraryModel

    /// Kennung der geöffneten Vorlage.
    @State private var openedTemplate: String?

    /// Raster der Vorlagen mit Namen und Übungsstand.
    var body: some View {
        ScrollView {
            SketchGrid(templates: sketches.catalog.templates(in: group), practiced: sketches.count, identifierPrefix: "sketch.template.") { template in
                openedTemplate = template.id
            }
            .padding(WerkSpacing.xxLarge)
        }
        .werkBackground()
        .navigationTitle(Text(verbatim: group.title))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $openedTemplate) { id in
            if let template = sketches.catalog.template(id) {
                SketchPracticeView(template: template, sketches: sketches, library: library)
            }
        }
    }
}

/// Auswahl eines Symbols, das als Striche in eine Notiz, ein Whiteboard oder eine Mindmap eingefügt wird.
struct SketchPickerSheet: View {
    /// Vorlagen zur Auswahl.
    var catalog = SketchResources.catalog
    /// Wird mit der gewählten Vorlage aufgerufen; das Blatt schließt sich danach.
    let choose: (SketchTemplate) -> Void

    /// Schließt das Blatt.
    @Environment(\.dismiss) private var dismiss
    /// Suchtext.
    @State private var searchText = ""

    /// Vorlagen nach Gruppen; mit Suchtext nur die passenden.
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: WerkSpacing.xLarge) {
                    let found = catalog.search(searchText)
                    if found.isEmpty {
                        ContentUnavailableView("Keine Vorlage gefunden", systemImage: "magnifyingglass")
                            .padding(.top, 60)
                            .accessibilityIdentifier("sketch.search.empty")
                    }
                    ForEach(SketchGroup.allCases, id: \.self) { group in
                        let templates = found.filter { $0.group == group }
                        if !templates.isEmpty {
                            Text(verbatim: group.title)
                                .font(.headline)
                            SketchGrid(templates: templates, practiced: nil, identifierPrefix: "sketch.pick.", choose: pick)
                        }
                    }
                }
                .padding(WerkSpacing.xxLarge)
            }
            .werkBackground()
            .navigationTitle("Symbol einfügen")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Vorlagen suchen"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") {
                        dismiss()
                    }
                    .accessibilityIdentifier("sketch.pick.cancel")
                }
            }
        }
    }

    /// Übergibt die gewählte Vorlage und schließt das Blatt.
    ///
    /// - Parameter template: gewählte Vorlage.
    private func pick(_ template: SketchTemplate) {
        choose(template)
        dismiss()
    }
}
