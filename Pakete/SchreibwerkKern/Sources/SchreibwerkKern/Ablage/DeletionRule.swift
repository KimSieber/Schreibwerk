//
//  DeletionRule.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, SW-83)
//
//  Zweck: Die eine Regel für Löschungen auf einem anderen Gerät: Eine
//  Löschung gilt, außer das Gelöschte wurde danach hier geändert.
//
//  Die übrigen Regeln für Konflikte: Je Datei gilt die letzte Änderung →
//  `ConflictMerge`, `merged` der einzelnen Typen; Handschrift wird
//  strichweise zusammengeführt → App (DrawingMerger); Konfliktkopien →
//  ConflictResolver, nach denselben Regeln.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Regel für Dokumente und Seiten, die ein anderes Gerät gelöscht hat.
public enum DeletionRule {
    /// Was mit dem Gelöschten geschieht.
    public enum Outcome: Equatable, Sendable {
        /// Die Löschung gilt.
        case deleted
        /// Es bleibt erhalten, mit dem eigenen Stand.
        case kept
    }

    /// Entscheidet, ob eine Löschung gilt.
    ///
    /// Verglichen wird in ganzen Sekunden, wie die Ablage sie schreibt; bei gleicher Sekunde bleibt es erhalten, denn
    /// damit geht nichts verloren.
    ///
    /// - Parameters:
    ///   - deletedAt: Zeitpunkt der Löschung (Papierkorb); `nil`, wenn er nicht bekannt ist, weil die Dateien fort sind.
    ///   - changedAt: Zeitpunkt der letzten Änderung auf diesem Gerät, die der Löschung gegenübersteht; `nil` ohne
    ///     Änderung. Ist der Zeitpunkt der Löschung nicht bekannt, zählt nur, was noch nicht geschrieben ist.
    /// - Returns: was gilt.
    public static func outcome(deletedAt: Date?, changedAt: Date?) -> Outcome {
        guard let changedAt else {
            return .deleted
        }
        guard let deletedAt else {
            return .kept
        }
        return changedAt.wholeSeconds >= deletedAt.wholeSeconds ? .kept : .deleted
    }
}
