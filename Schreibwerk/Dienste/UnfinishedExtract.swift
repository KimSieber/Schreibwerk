//
//  UnfinishedExtract.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1)
//
//  Zweck: Merkt je Gerät, welche Notiz beim Herauslösen einer Seite gerade
//  entsteht (SW-78). Wird der Vorgang unterbrochen – die App wird beendet,
//  oder der Ordner lässt sich nach einem Fehler nicht gleich entfernen –,
//  räumt das nächste Laden der Bibliothek den halben Ordner weg. Ohne das
//  bliebe er als Eintrag „Wird geladen …“ stehen.
//
//  Abgrenzung: Das Herauslösen selbst → `PageTransfer` im Kern. Der Merker
//  liegt in den Einstellungen des Geräts, nicht in der Ablage; dasselbe
//  Muster wie bei PDF-Dokumenten (`PDFLibrary.unfinishedKey`).
//
//  Abhängigkeiten: Foundation, SchreibwerkKern, LibraryService.
//

import Foundation
import SchreibwerkKern

/// Merker für Notizen, die beim Herauslösen einer Seite gerade entstehen.
enum UnfinishedExtract {
    /// Schlüssel der Kennungen in den Einstellungen des Geräts.
    nonisolated static let key = "extract.unfinished"
    /// Kennungen, deren Vorgang in dieser Sitzung noch läuft; sie räumt niemand weg.
    private static var running: Set<UUID> = []

    /// Vermerkt, dass eine Notiz entsteht.
    ///
    /// - Parameters:
    ///   - id: Kennung der neuen Notiz.
    ///   - defaults: Einstellungen des Geräts.
    static func begin(_ id: UUID, defaults: UserDefaults) {
        running.insert(id)
        defaults.set(remembered(defaults) + [id.uuidString], forKey: key)
    }

    /// Beendet den Vermerk: Die Notiz steht, oder ihr Rest wird jetzt weggeräumt.
    ///
    /// - Parameters:
    ///   - id: Kennung der neuen Notiz.
    ///   - isDone: `true`, wenn die Notiz vollständig entstanden ist.
    ///   - service: Zugang zur Ablage.
    ///   - defaults: Einstellungen des Geräts.
    static func end(_ id: UUID, isDone: Bool, service: LibraryService, defaults: UserDefaults) async {
        running.remove(id)
        if isDone {
            forget(id, defaults: defaults)
        } else {
            await cleanUp(service: service, defaults: defaults)
        }
    }

    /// Räumt weg, was von unterbrochenen Vorgängen liegen geblieben ist.
    ///
    /// Lässt sich der Stand gerade nicht feststellen oder der Ordner nicht entfernen, bleibt der Merker stehen, und
    /// das nächste Laden der Bibliothek versucht es erneut.
    ///
    /// - Parameters:
    ///   - service: Zugang zur Ablage.
    ///   - defaults: Einstellungen des Geräts.
    static func cleanUp(service: LibraryService, defaults: UserDefaults) async {
        for id in remembered(defaults).compactMap(UUID.init(uuidString:)) where !running.contains(id) {
            do {
                _ = try await service.perform { try $0.removeUnfinishedNote(id) }
                forget(id, defaults: defaults)
            } catch {
                let store = service.store
                store.files.logFailure("Unfertige Notiz nicht entfernt", error, at: store.paths.note(id))
            }
        }
    }

    /// Gemerkte Kennungen.
    ///
    /// - Parameter defaults: Einstellungen des Geräts.
    /// - Returns: Kennungen als Text.
    private static func remembered(_ defaults: UserDefaults) -> [String] {
        defaults.stringArray(forKey: key) ?? []
    }

    /// Streicht eine Kennung aus dem Merker.
    ///
    /// - Parameters:
    ///   - id: Kennung.
    ///   - defaults: Einstellungen des Geräts.
    private static func forget(_ id: UUID, defaults: UserDefaults) {
        let rest = remembered(defaults).filter { $0 != id.uuidString }
        if rest.isEmpty {
            defaults.removeObject(forKey: key)
        } else {
            defaults.set(rest, forKey: key)
        }
    }
}
