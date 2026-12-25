//
//  LibraryService.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 22.12.2026 (v0.5.2: im Hintergrund beginnt kein Zugriff, SW-56)
//
//  Zweck: Führt Zugriffe auf die Ablage abseits des Hauptthreads und
//  nacheinander aus. Die Oberfläche bleibt dadurch auch bei großen
//  Dateien oder einem langsamen Cloud-Ordner bedienbar, und zwei
//  Zugriffe können sich nicht überschneiden.
//
//  Abhängigkeiten: Foundation, SchreibwerkKern, BackgroundKeeper
//  (StorageGate).
//

import Foundation
import SchreibwerkKern

/// Reiht Zugriffe auf die Ablage ein und führt sie im Hintergrund aus.
actor LibraryService {
    /// Ablage, auf die zugegriffen wird.
    let store: LibraryStore
    /// Tor vor der Ablage: Geschlossen (im Hintergrund) beginnt kein Zugriff.
    nonisolated let gate = StorageGate()

    /// Zugriff auf einen vom Nutzer gewählten Ordner. Der Dienst hält ihn fest, solange es ihn gibt: Erst wenn
    /// niemand mehr über diesen Dienst arbeitet, endet der Zugriff auf einen früher gewählten Ordner (SW-79).
    private let lease: StorageAccess.Lease?

    /// Legt den Dienst an.
    ///
    /// - Parameters:
    ///   - store: Ablage.
    ///   - lease: offener Zugriff auf den Ordner der Ablage, wenn der Nutzer ihn gewählt hat.
    init(store: LibraryStore, lease: StorageAccess.Lease? = nil) {
        self.store = store
        self.lease = lease
    }

    /// Führt einen Zugriff auf die Ablage aus; ist die App im Hintergrund, erst nach der Rückkehr.
    ///
    /// - Parameter work: Zugriff; erhält die Ablage.
    /// - Returns: Ergebnis des Zugriffs.
    /// - Throws: Fehler des Zugriffs.
    func perform<T: Sendable>(_ work: @Sendable (LibraryStore) throws -> T) async throws -> T {
        while !gate.isOpen {
            await gate.waitUntilOpen()
        }
        return try work(store)
    }

    /// Führt einen Zugriff im Namen eines geöffneten Dokuments aus: Der Abgleich erkennt daran, was es selbst geschrieben hat (SW-65).
    ///
    /// - Parameters:
    ///   - writer: Kennung des Dokumentmodells.
    ///   - work: Zugriff; erhält die Ablage.
    /// - Returns: Ergebnis des Zugriffs.
    /// - Throws: Fehler des Zugriffs.
    func perform<T: Sendable>(as writer: UUID, _ work: @Sendable (LibraryStore) throws -> T) async throws -> T {
        try await perform { store in
            try FileAccess.$writer.withValue(writer) {
                try work(store)
            }
        }
    }

    /// Kehrt zurück, sobald kein Zugriff mehr läuft.
    ///
    /// Zugriffe laufen nacheinander und ohne Unterbrechung; kommt dieser Aufruf an die Reihe, ist der letzte beendet.
    func settle() {}
}
