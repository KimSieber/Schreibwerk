//
//  MetricSummary.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.5, SW-56, SW-65)
//
//  Zweck: Macht aus den täglichen Berichten des Systems (MetricKit, als
//  JSON) kurze Einträge für das Abgleichprotokoll: Gründe für das Beenden
//  der App, Prozessorzeit, Laufzeiten, Speicher und Schreibvolumen,
//  Absturz- und Hängeberichte mit den ersten Stellen des Aufrufwegs.
//  Notizinhalte kommen in diesen Berichten nicht vor.
//
//  Die Berichte werden nicht Feld für Feld übersetzt, sondern abschnittsweise
//  übernommen: Nennt eine neuere Systemversion weitere Gründe, stehen auch
//  sie im Protokoll.
//
//  Abgrenzung: Empfang der Berichte → App (`MetricLog`); Auswertung →
//  `Werkzeuge/Pruefung/protokolle_pruefen.py`.
//
//  Abhängigkeiten: Foundation, SyncLog (SyncEvent).
//

import Foundation

/// Kurzfassung eines Berichts von MetricKit.
public enum MetricSummary {
    /// Art der Einträge im Protokoll.
    public static let kind = "metrik"
    /// Abschnitte der Tageswerte, die ins Protokoll kommen, mit der Bezeichnung des Eintrags.
    static let sections: [(key: String, name: String)] = [
        ("applicationExitMetrics", "Beendigungsgründe"), ("cpuMetrics", "Prozessorzeit"), ("applicationTimeMetrics", "Laufzeit"),
        ("memoryMetrics", "Speicher"), ("diskIOMetrics", "Schreibvolumen"),
    ]
    /// Abschnitte der Fehlerberichte mit der Bezeichnung des Eintrags.
    static let diagnostics: [(key: String, name: String)] = [
        ("crashDiagnostics", "Absturz"), ("hangDiagnostics", "Hänger"), ("cpuExceptionDiagnostics", "Prozessorlast"),
        ("diskWriteExceptionDiagnostics", "Schreiblast"), ("appLaunchDiagnostics", "langsamer Start"),
    ]
    /// Zahl der Stellen des Aufrufwegs, die ein Fehlerbericht nennt.
    static let frameLimit = 24

    /// Einträge zu den Werten eines Tages.
    ///
    /// - Parameter json: Bericht als JSON.
    /// - Returns: je Abschnitt ein Eintrag mit allen Werten, die nicht null sind; leer bei unlesbarem Bericht.
    public static func metrics(from json: Data) -> [SyncEvent] {
        guard let report = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else {
            return []
        }
        return sections.compactMap { section in
            guard let content = report[section.key] else {
                return nil
            }
            var values: [String: String] = [:]
            flatten(content, prefix: "", into: &values)
            // Beendigungsgründe stehen immer da: Auch „keiner“ ist eine Auskunft.
            guard !values.isEmpty || section.key == "applicationExitMetrics" else {
                return nil
            }
            return SyncEvent(kind: kind, result: section.name, detail: period(of: report), values: values)
        }
    }

    /// Einträge zu Absturz- und Hängeberichten.
    ///
    /// - Parameter json: Bericht als JSON.
    /// - Returns: je Fehlerbericht ein Eintrag; leer, wenn es keinen gibt.
    public static func diagnostics(from json: Data) -> [SyncEvent] {
        guard let report = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else {
            return []
        }
        return diagnostics.flatMap { section in
            (report[section.key] as? [[String: Any]] ?? []).map { item in
                var values: [String: String] = [:]
                flatten(item["diagnosticMetaData"] ?? [:], prefix: "", into: &values)
                let frames = frames(in: item["callStackTree"])
                return SyncEvent(
                    kind: kind, after: frames.isEmpty ? nil : frames, result: section.name, detail: period(of: report), values: values
                )
            }
        }
    }

    /// Zeitraum eines Berichts.
    ///
    /// - Parameter report: Bericht.
    /// - Returns: „von – bis“ oder `nil`, wenn er fehlt.
    private static func period(of report: [String: Any]) -> String? {
        guard let begin = report["timeStampBegin"] as? String, let end = report["timeStampEnd"] as? String else {
            return nil
        }
        return begin + " – " + end
    }

    /// Schreibt verschachtelte Werte flach auf; Nullwerte und Verteilungen (Histogramme) entfallen.
    ///
    /// - Parameters:
    ///   - value: Wert, Liste oder Verzeichnis.
    ///   - prefix: Pfad bis hierher.
    ///   - values: gesammelte Werte.
    private static func flatten(_ value: Any, prefix: String, into values: inout [String: String]) {
        switch value {
        case let fields as [String: Any]:
            for (key, inner) in fields where !key.lowercased().contains("histogram") {
                flatten(inner, prefix: prefix.isEmpty ? key : prefix + "." + key, into: &values)
            }
        case let number as NSNumber where number.doubleValue != 0:
            values[prefix] = number.stringValue
        case let text as String where !text.isEmpty && !text.hasPrefix("0 "):
            values[prefix] = text
        default:
            break
        }
    }

    /// Erste Stellen des Aufrufwegs, an dem ein Fehler auftrat: Programmteil und Versatz.
    ///
    /// - Parameter tree: Aufrufbaum des Berichts.
    /// - Returns: „Programmteil + Versatz“, die innerste Stelle zuerst; leer, wenn der Baum fehlt.
    private static func frames(in tree: Any?) -> [String] {
        let stacks = (tree as? [String: Any])?["callStacks"] as? [[String: Any]] ?? []
        guard let stack = stacks.first(where: { $0["threadAttributed"] as? Bool == true }) ?? stacks.first else {
            return []
        }
        var result: [String] = []
        var next = (stack["callStackRootFrames"] as? [[String: Any]])?.first
        while let frame = next, result.count < frameLimit {
            let binary = frame["binaryName"] as? String ?? "?"
            let offset = (frame["offsetIntoBinaryTextSegment"] as? NSNumber)?.stringValue ?? "?"
            result.append(binary + " + " + offset)
            next = (frame["subFrames"] as? [[String: Any]])?.first
        }
        return result
    }
}
