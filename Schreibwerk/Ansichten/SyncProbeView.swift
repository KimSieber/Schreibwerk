//
//  SyncProbeView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//
//  Zweck: Die Einstellungen zum Abgleich: der Abschnitt „Abgleich“ der
//  Einstellungen (Schalter „Abgleichprotokoll“, Weg zur Abgleichprüfung)
//  und die Seite „Abgleichprüfung“ mit „Probe schreiben“, „Proben suchen“,
//  der Ergebnisanzeige und der Stufe des Auffrischens im Betrieb. Die Seite
//  misst, was dieses Gerät von den Proben eines anderen sieht; sie ist das
//  Werkzeug des Testabends und bleibt für spätere Fehlersuche erhalten.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, WerkDesign, SyncProbeModel.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Abschnitt „Abgleich“ der Einstellungen.
struct SyncSettingsSection: View {
    /// Zustand von Abgleichprotokoll und Abgleichprüfung.
    let sync: SyncProbeModel

    /// Schalter „Abgleichprotokoll“ und Weg zur Abgleichprüfung.
    var body: some View {
        Section {
            Toggle(isOn: Binding(get: { sync.isLogEnabled }, set: { sync.setLogEnabled($0) })) {
                Label("Abgleichprotokoll", systemImage: "list.bullet.rectangle")
            }
            .accessibilityIdentifier("sync.log")
            NavigationLink {
                SyncProbeView(sync: sync)
            } label: {
                Label("Abgleichprüfung", systemImage: "arrow.triangle.2.circlepath")
            }
            .accessibilityIdentifier("sync.probe.open")
        } header: {
            Text("Abgleich")
        } footer: {
            Text("Das Protokoll hält fest, wann welche Datei aufgefrischt und gelesen wurde. Es liegt im gewählten Ordner unter „Protokoll“ und enthält Dateinamen der Ablage, aber keine Inhalte. Protokolle, die älter als 14 Tage sind, löscht dieses Gerät.")
        }
        .werkCardRowBackground()
    }
}

/// Seite „Abgleichprüfung“.
struct SyncProbeView: View {
    /// Zustand von Abgleichprotokoll und Abgleichprüfung.
    let sync: SyncProbeModel

    /// Erklärung, die beiden Knöpfe, Ergebnisanzeige und Stufe des Auffrischens.
    var body: some View {
        Form {
            Section {
                Button {
                    Task { await sync.write() }
                } label: {
                    Label("Probe schreiben", systemImage: "square.and.pencil")
                }
                .disabled(sync.isBusy)
                .accessibilityIdentifier("sync.probe.write")
                if let counter = sync.writtenCounter {
                    Text("Probe \(String(counter)) geschrieben")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("sync.probe.written")
                }
                Button {
                    Task { await sync.search() }
                } label: {
                    Label("Proben suchen", systemImage: "magnifyingglass")
                }
                .disabled(sync.isBusy)
                .accessibilityIdentifier("sync.probe.search")
                if sync.isBusy {
                    ProgressView()
                        .accessibilityIdentifier("sync.probe.busy")
                }
                if let failure = sync.failure {
                    Text(verbatim: failure)
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("sync.probe.failure")
                }
            } footer: {
                VStack(alignment: .leading, spacing: WerkSpacing.regular) {
                    Text("Schreibe auf einem Gerät eine Probe und suche sie auf dem anderen. Die Suche geht die Stufen des Auffrischens nacheinander durch und nennt, ab welcher die Probe zu sehen war. Die Prüfung schaltet das Abgleichprotokoll für 24 Stunden ein.")
                    if !sync.isProviderInvolved {
                        Text("Die Ablage liegt im Dokumentenordner der App. An dieser Prüfung ist kein Cloud-Anbieter beteiligt.")
                            .accessibilityIdentifier("sync.probe.local")
                    }
                }
            }
            .werkCardRowBackground()
            if let findings = sync.findings {
                Section {
                    if findings.isEmpty {
                        Text("Keine Probe eines anderen Geräts gesehen")
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("sync.probe.none")
                    }
                    ForEach(findings) { finding in
                        VStack(alignment: .leading, spacing: WerkSpacing.xSmall) {
                            Text("\(finding.device), Probe \(String(finding.counter))")
                                .font(.headline)
                            SyncProbeView.row(Text("Neuer Ordner"), finding.folder)
                            SyncProbeView.row(Text("Datei im neuen Ordner"), finding.file)
                            SyncProbeView.row(Text("Datei im tiefen Unterordner"), finding.deep)
                            SyncProbeView.row(Text("Geänderte Datei"), finding.changed)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("sync.probe.finding." + finding.device)
                    }
                } header: {
                    Text("Ergebnis")
                }
                .werkCardRowBackground()
            }
            Section {
                Picker("Auffrischen", selection: Binding(get: { sync.level }, set: { sync.setLevel($0) })) {
                    ForEach(RefreshLevel.allCases, id: \.self) { level in
                        Text(verbatim: SyncProbeModel.name(of: level)).tag(level)
                    }
                }
                .accessibilityIdentifier("sync.level")
            } header: {
                Text("Im Betrieb")
            } footer: {
                Text("Legt fest, wie dieses Gerät Ordner auffrischt, bevor es sie liest. Ausgangswert ist Stufe 4.")
            }
            .werkCardRowBackground()
        }
        .werkBackground()
        .navigationTitle("Abgleichprüfung")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Zeile der Ergebnisanzeige: Fall und erste Stufe, nach der die Probe zu sehen war.
    ///
    /// - Parameters:
    ///   - title: Fall.
    ///   - level: erste Stufe oder `nil`.
    /// - Returns: Zeile.
    static func row(_ title: Text, _ level: RefreshLevel?) -> some View {
        LabeledContent {
            Text(verbatim: SyncProbeModel.text(for: level))
        } label: {
            title
        }
        .font(.footnote)
    }
}
