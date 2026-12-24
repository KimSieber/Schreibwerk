//
//  SyncProbeView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 17.12.2026 (v0.3.2)
//  Geändert: 18.12.2026 (v0.3.7: keine Wahl der Stufe mehr; Anzeige der Nachschau und ihrer Wartezeit)
//
//  Zweck: Die Einstellungen zum Abgleich: der Abschnitt „Abgleich“ der
//  Einstellungen (Schalter „Abgleichprotokoll“, Weg zur Abgleichprüfung)
//  und die Seite „Abgleichprüfung“ mit „Probe schreiben“, „Proben suchen“,
//  und der Ergebnisanzeige. Die Seite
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
            Text("Das Protokoll hält fest, wann welche Datei aufgefrischt und gelesen wurde. Es liegt im gewählten Ordner unter „Protokoll“ und enthält Dateinamen der Ablage, aber keine Inhalte. Dazu kommen einmal täglich Werte des Systems: Gründe für das Beenden der App, Prozessorzeit, Schreibvolumen, Abstürze und Hänger. Übertragen wird nichts. Protokolle, die älter als 14 Tage sind, löscht dieses Gerät.")
        }
        .werkCardRowBackground()
    }
}

/// Seite „Abgleichprüfung“.
struct SyncProbeView: View {
    /// Zustand von Abgleichprotokoll und Abgleichprüfung.
    let sync: SyncProbeModel

    /// Erklärung, die beiden Knöpfe und die Ergebnisanzeige.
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
                    HStack(spacing: WerkSpacing.regular) {
                        ProgressView()
                        if let seconds = sync.followUpIn {
                            Text("Sieht in \(String(seconds)) Sekunden noch einmal nach")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("sync.probe.busy")
                }
                if let failure = sync.failure {
                    Text(verbatim: failure)
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("sync.probe.failure")
                }
            } footer: {
                VStack(alignment: .leading, spacing: WerkSpacing.regular) {
                    Text("Schreibe auf einem Gerät eine Probe und suche sie auf dem anderen. Die Suche geht die Stufen des Auffrischens nacheinander durch und nennt, ab welcher die Probe zu sehen war. Danach sieht sie eine halbe Minute lang mehrmals erneut nach, weil ein Cloud-Anbieter oft erst nach einigen Sekunden liefert. Die Prüfung schaltet das Abgleichprotokoll für 24 Stunden ein.")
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
                            SyncProbeView.row(Text("Neuer Ordner"), finding.folder, finding.folderWait)
                            SyncProbeView.row(Text("Datei im neuen Ordner"), finding.file, finding.fileWait)
                            SyncProbeView.row(Text("Datei im tiefen Unterordner"), finding.deep, finding.deepWait)
                            SyncProbeView.row(Text("Geänderte Datei"), finding.changed, finding.changedWait)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("sync.probe.finding." + finding.device)
                    }
                } header: {
                    Text("Ergebnis")
                }
                .werkCardRowBackground()
            }
        }
        .werkBackground()
        .navigationTitle("Abgleichprüfung")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Zeile der Ergebnisanzeige: Fall und erste Stufe, nach der die Probe zu sehen war, oder die Wartezeit der Nachschau.
    ///
    /// - Parameters:
    ///   - title: Fall.
    ///   - level: erste Stufe oder `nil`.
    ///   - wait: Wartezeit der Nachschau in Sekunden oder `nil`.
    /// - Returns: Zeile.
    static func row(_ title: Text, _ level: RefreshLevel?, _ wait: Int?) -> some View {
        LabeledContent {
            Text(verbatim: SyncProbeModel.text(for: level, wait: wait))
        } label: {
            title
        }
        .font(.footnote)
    }
}
