//
//  ErrorText.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 17.12.2026 (v0.3.2: Text für „noch nicht geladen“)
//
//  Zweck: Übersetzt Fehler der Ablage in verständliche Meldungen für die
//  Oberfläche.
//
//  Abhängigkeiten: Foundation, SchreibwerkKern.
//

import Foundation
import SchreibwerkKern

/// Meldungstexte zu Fehlern.
nonisolated enum ErrorText {
    /// Liefert die Meldung zu einem Fehler.
    ///
    /// - Parameter error: aufgetretener Fehler.
    /// - Returns: Meldung in der Sprache der Oberfläche; für fremde Fehler
    ///   deren eigene Beschreibung.
    static func message(for error: Error) -> String {
        guard let storageError = error as? StorageError else {
            return error.localizedDescription
        }
        switch storageError {
        case .notFound(let name):
            return String(localized: "„\(name)“ wurde nicht gefunden.")
        case .unreadable(let name):
            return String(localized: "„\(name)“ lässt sich nicht lesen.")
        case .newerFormat:
            return String(localized: "Diese Daten stammen aus einer neueren Version von Schreibwerk. Bitte aktualisiere die App.")
        case .invalid:
            return String(localized: "Diese Aktion ist hier nicht möglich.")
        case .notLoaded:
            return String(localized: "Die Daten sind auf diesem Gerät noch nicht geladen. Bitte versuche es gleich noch einmal.")
        }
    }
}
