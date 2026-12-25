//
//  SettingsView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 13.12.2026 (v0.1.2: Hinweis zu Cloud-Anbietern, App-Sperre)
//  Geändert: 17.12.2026 (v0.3.2: Abschnitt „Abgleich“ mit Protokoll und Abgleichprüfung)
//  Geändert: 22.12.2026 (v0.5.2: Abschnitt „Bildschirm“, SW-56)
//
//  Zweck: Einstellungen – zeigt, wo die Notizen liegen, lässt einen
//  eigenen Ordner wählen (auch bei einem Cloud-Anbieter der Dateien-App)
//  oder zurück in die App wechseln, schaltet die App-Sperre, belegt die
//  Gesten am Apple Pencil (iPad) und führt zu „Über Schreibwerk“.
//
//  - `StorageFolderPicker`: Baustein mit der Ordnerwahl des Systems; auch
//    vom Hinweis „Ordner nicht erreichbar“ genutzt. Vor der ersten Wahl
//    erklärt er, wo Cloud-Anbieter eingeschaltet werden.
//  - `CloudProviderHint`: der Hinweis „Dein Cloud-Anbieter fehlt?“. Die
//    Ordnerwahl des Systems zeigt nur Anbieter, die in der Dateien-App
//    unter „Speicherorte“ eingeschaltet sind.
//
//  Abhängigkeiten: SwiftUI, UniformTypeIdentifiers, SchreibwerkKern,
//  WerkDesign, AppModel, LockModel, StorageLocation, ToolboxStore,
//  InkMapping, ScreenAwake, AboutView.
//

import SchreibwerkKern
import SwiftUI
import UniformTypeIdentifiers
import WerkDesign

/// Hinweis, wo ein fehlender Cloud-Anbieter eingeschaltet wird.
struct CloudProviderHint: View {
    /// Kleiner Text mit Symbol; „Speicherorte“ heißt der Abschnitt in der Dateien-App.
    var body: some View {
        Label {
            Text("Dein Cloud-Anbieter fehlt? Schalte ihn in der Dateien-App unter „Speicherorte“ ein.")
        } icon: {
            Image(systemName: "questionmark.folder")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("storage.cloudHint")
    }
}

/// Knopf, der die Ordnerwahl des Systems öffnet und den gewählten Ordner übernimmt.
struct StorageFolderPicker: View {
    /// Zustand der App.
    let app: AppModel
    /// Beschriftung des Knopfs.
    let title: LocalizedStringKey

    /// `true`, solange die Ordnerwahl offen ist.
    @State private var isPickerShown = false
    /// `true`, solange die Erklärung vor der ersten Ordnerwahl offen ist.
    @State private var isIntroductionShown = false

    /// Knopf mit angehängter Ordnerwahl; vor der ersten Wahl mit Erklärung.
    var body: some View {
        Button {
            if app.isFirstFolderChoice {
                isIntroductionShown = true
            } else {
                isPickerShown = true
            }
        } label: {
            Label(title, systemImage: "folder.badge.gearshape")
        }
        .accessibilityIdentifier("storage.choose")
        // Dialog: einstellungen.hinweis.ersteOrdnerwahl
        .alert("Ordner für deine Notizen", isPresented: $isIntroductionShown) {
            Button("Weiter") {
                isPickerShown = true
            }
            .accessibilityIdentifier("storage.introduction.continue")
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Wähle im nächsten Schritt einen Ordner, zum Beispiel bei deinem Cloud-Anbieter. Dein Cloud-Anbieter fehlt? Schalte ihn in der Dateien-App unter „Speicherorte“ ein.")
        }
        // Dialog: einstellungen.ordnerwahl
        .fileImporter(isPresented: $isPickerShown, allowedContentTypes: [.folder]) { result in
            if case .success(let url) = result {
                Task { await app.useFolder(url) }
            }
        }
    }
}

/// Blatt „Einstellungen“.
struct SettingsView: View {
    /// Zustand der App.
    @Bindable var app: AppModel
    /// Schließt das Blatt.
    @Environment(\.dismiss) private var dismiss
    /// Zustand der Stiftleiste (Belegung der Gesten am Apple Pencil).
    @State private var toolbox = ToolboxStore()
    /// Stufe des Handballenschutzes auf diesem Gerät.
    @AppStorage(HandGuard.key) private var protection = PalmProtection.normal

    /// Formular mit Ablage, Sperre, Apple Pencil, Abgleich und „Über Schreibwerk“.
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Ort") {
                        Text(verbatim: SettingsView.locationName(app.location))
                    }
                    .accessibilityIdentifier("storage.location")
                    StorageFolderPicker(app: app, title: "Ordner wählen …")
                    CloudProviderHint()
                    if app.location?.kind == .custom {
                        Button {
                            Task { await app.useAppDocuments() }
                        } label: {
                            Label("Wieder in der App speichern", systemImage: "internaldrive")
                        }
                        .accessibilityIdentifier("storage.local")
                    }
                } header: {
                    Text("Ablage")
                } footer: {
                    Text("Wähle einen Ordner bei deinem Cloud-Anbieter in der Dateien-App, um die Notizen auf mehreren Geräten zu nutzen. Deine bisherigen Notizen werden in den neuen Ordner kopiert.")
                }
                .werkCardRowBackground()
                Section {
                    Toggle(isOn: lockBinding) {
                        Label("Schreibwerk sperren", systemImage: "lock")
                    }
                    .disabled(app.lock.capability == .unavailable || app.lock.isAuthenticating)
                    .accessibilityIdentifier("lock.toggle")
                    if app.lock.isEnabled {
                        Picker("Automatisch sperren", selection: delayBinding) {
                            ForEach(LockDelay.allCases) { delay in
                                Text(verbatim: SettingsView.delayName(delay)).tag(delay)
                            }
                        }
                        .accessibilityIdentifier("lock.delay")
                    }
                } header: {
                    Text("Sperre")
                } footer: {
                    VStack(alignment: .leading, spacing: WerkSpacing.small) {
                        Text(verbatim: SettingsView.lockExplanation(app.lock.capability))
                            .accessibilityIdentifier("lock.explanation")
                        // Was die Sperre nicht leistet, steht dort, wo sie eingeschaltet wird (SW-81).
                        Text("Die Sperre schützt den Blick in die App. Die Dateien im Ablageordner bleiben in der Dateien-App lesbar.")
                            .accessibilityIdentifier("lock.scope")
                    }
                }
                .werkCardRowBackground()
                if UIDevice.current.userInterfaceIdiom == .pad {
                    Section {
                        Picker("Doppeltippen", selection: gestureBinding(\.doubleTapAction)) {
                            ForEach(PencilGestureAction.allCases) { action in
                                Text(verbatim: action.displayName).tag(action)
                            }
                        }
                        .accessibilityIdentifier("pencil.doubleTap")
                        Picker("Drücken", selection: gestureBinding(\.squeezeAction)) {
                            ForEach(PencilGestureAction.allCases) { action in
                                Text(verbatim: action.displayName).tag(action)
                            }
                        }
                        .accessibilityIdentifier("pencil.squeeze")
                        Picker("Handballenschutz", selection: $protection) {
                            ForEach(PalmProtection.allCases) { level in
                                Text(verbatim: level.displayName).tag(level)
                            }
                        }
                        .accessibilityIdentifier("pencil.palm")
                    } header: {
                        Text("Apple Pencil")
                    } footer: {
                        Text("Lege fest, was Doppeltippen und Drücken am Apple Pencil beim Schreiben tun. Der Handballenschutz sorgt dafür, dass die aufgelegte Hand beim Schreiben nichts verschiebt oder umblättert; „Stark“ wartet nach dem Abheben des Stifts länger. Er gilt ab dem nächsten Öffnen einer Notiz.")
                    }
                    .werkCardRowBackground()
                }
                Section {
                    LabeledContent("Eigene Vorlagen") {
                        Text(verbatim: OwnFolderText.location(phase: app.ownTemplates.phase, name: app.ownTemplates.folderName))
                    }
                    .accessibilityIdentifier("sketch.own.location")
                    OwnFolderControls(own: app.ownTemplates)
                } header: {
                    Text("Zeichnen lernen")
                } footer: {
                    Text("Wähle einen Ordner mit Bildern. Jeder Unterordner wird eine Rubrik, jedes Bild darin eine Vorlage zum Durchpausen und freien Üben. Der Ordner gilt nur für dieses Gerät; Schreibwerk liest daraus und ändert nichts.")
                }
                .werkCardRowBackground()
                Section {
                    Picker("Bildschirm anlassen", selection: Bindable(app.awake).option) {
                        ForEach(ScreenAwakeOption.allCases) { option in
                            Text(verbatim: option.displayName).tag(option)
                        }
                    }
                    .accessibilityIdentifier("screen.awake")
                } header: {
                    Text("Bildschirm")
                } footer: {
                    Text("Solange ein Dokument offen ist, sperrt sich der Bildschirm erst nach der gewählten Zeit ohne Eingabe. Das kostet Akku. Gilt nur für dieses Gerät.")
                }
                .werkCardRowBackground()
                if let sync = app.sync {
                    SyncSettingsSection(sync: sync)
                }
                Section {
                    NavigationLink {
                        AboutView()
                    } label: {
                        Label("Über Schreibwerk", systemImage: "info.circle")
                    }
                    .accessibilityIdentifier("about.open")
                }
                .werkCardRowBackground()
            }
            .werkBackground()
            .task {
                await app.ownTemplates.reload()
            }
            .navigationTitle("Einstellungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        dismiss()
                    }
                    .accessibilityIdentifier("settings.done")
                }
            }
            // Dialog: einstellungen.hinweis.ablage
            .alert("Ablage", isPresented: noticeBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(verbatim: app.notice ?? "")
            }
        }
    }

    /// Bindung, die die Meldung zum Ordnerwechsel zeigt und beim Schließen zurücksetzt.
    private var noticeBinding: Binding<Bool> {
        Binding(
            get: { app.notice != nil },
            set: { isShown in
                if !isShown {
                    app.notice = nil
                }
            }
        )
    }

    /// Bindung für den Schalter der App-Sperre; umgeschaltet wird erst, wenn sich der Nutzer ausgewiesen hat.
    private var lockBinding: Binding<Bool> {
        Binding(
            get: { app.lock.isEnabled },
            set: { isOn in
                Task { await app.lock.setEnabled(isOn) }
            }
        )
    }

    /// Bindung für die Verzögerung der App-Sperre.
    private var delayBinding: Binding<LockDelay> {
        Binding(
            get: { app.lock.delay },
            set: { app.lock.setDelay($0) }
        )
    }

    /// Bezeichnung einer Verzögerung der App-Sperre.
    ///
    /// - Parameter delay: Verzögerung.
    /// - Returns: Text für die Auswahl.
    static func delayName(_ delay: LockDelay) -> String {
        switch delay {
        case .immediately: return String(localized: "Sofort")
        case .oneMinute: return String(localized: "Nach 1 Minute")
        case .fiveMinutes: return String(localized: "Nach 5 Minuten")
        }
    }

    /// Erklärung unter dem Schalter der App-Sperre.
    ///
    /// - Parameter capability: womit sich der Nutzer auf diesem Gerät ausweisen kann.
    /// - Returns: Erklärung; ohne Biometrie und Code der Grund, warum der Schalter nicht bedienbar ist.
    static func lockExplanation(_ capability: LockCapability) -> String {
        switch capability {
        case .faceID:
            return String(localized: "Beim Öffnen fragt Schreibwerk nach Face ID, ersatzweise nach dem Gerätecode. Gilt nur für dieses Gerät.")
        case .touchID:
            return String(localized: "Beim Öffnen fragt Schreibwerk nach Touch ID, ersatzweise nach dem Gerätecode. Gilt nur für dieses Gerät.")
        case .opticID:
            return String(localized: "Beim Öffnen fragt Schreibwerk nach Optic ID, ersatzweise nach dem Gerätecode. Gilt nur für dieses Gerät.")
        case .passcode:
            return String(localized: "Beim Öffnen fragt Schreibwerk nach dem Gerätecode. Gilt nur für dieses Gerät.")
        case .unavailable:
            return String(localized: "Auf diesem Gerät ist weder Face ID oder Touch ID noch ein Code eingerichtet. Richte eines davon in den Einstellungen des Geräts ein, um Schreibwerk sperren zu können.")
        }
    }

    /// Bindung für die Belegung einer Geste am Apple Pencil.
    ///
    /// - Parameter keyPath: Doppeltippen oder Drücken im Zustand der Stiftleiste.
    /// - Returns: Bindung, die Änderungen sofort speichert.
    private func gestureBinding(_ keyPath: WritableKeyPath<ToolboxState, PencilGestureAction>) -> Binding<PencilGestureAction> {
        Binding(
            get: { toolbox.state[keyPath: keyPath] },
            set: { action in toolbox.update { $0[keyPath: keyPath] = action } }
        )
    }

    /// Bezeichnung des Ablageorts für die Anzeige.
    ///
    /// - Parameter location: Ablageort oder `nil`.
    /// - Returns: „In der App“, der Name des gewählten Ordners oder ein Strich.
    static func locationName(_ location: StorageLocation?) -> String {
        guard let location else {
            return "–"
        }
        switch location.kind {
        case .appDocuments: return String(localized: "In der App")
        case .custom: return location.root.lastPathComponent
        case .uiTest: return String(localized: "Testordner")
        }
    }
}

/// Hinweis, dass der gewählte Ablageordner nicht erreichbar ist, mit Auswegen.
struct StorageUnavailableView: View {
    /// Zustand der App.
    let app: AppModel

    /// Hinweis mit „Erneut versuchen“, Ordnerwahl, Wechsel in die App und dem Hinweis zu Cloud-Anbietern.
    var body: some View {
        ContentUnavailableView {
            Label("Ordner nicht erreichbar", systemImage: "externaldrive.badge.exclamationmark")
        } description: {
            VStack(spacing: WerkSpacing.regular) {
                Text("Der gewählte Ordner für deine Notizen lässt sich gerade nicht öffnen. Deine Notizen sind dort weiterhin gespeichert.")
                CloudProviderHint()
            }
        } actions: {
            Button {
                Task { await app.start() }
            } label: {
                Label("Erneut versuchen", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("storage.retry")
            StorageFolderPicker(app: app, title: "Anderen Ordner wählen …")
            Button {
                Task { await app.useAppDocuments() }
            } label: {
                Label("In der App speichern", systemImage: "internaldrive")
            }
            .accessibilityIdentifier("storage.local")
        }
        .werkBackground()
    }
}
