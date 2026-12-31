//
//  LibraryService.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 22.12.2026 (v0.5.2: im Hintergrund beginnt kein Zugriff, SW-56)
//  Geändert: 29.12.2026 (v0.7: einziger Zugang zur Ablage, auch für Übertragungen und Protokoll, SW-84)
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
///
/// Die Ablage selbst ist außerhalb nicht erreichbar (seit 0.7, SW-84): Wer liest oder schreibt, übergibt den Zugriff an
/// `perform` oder `transfer`. Ohne den Akteur zu nennen sind nur die Angaben, die keine Datei der Ablage berühren.
actor LibraryService {
    /// Ablage, auf die zugegriffen wird.
    private let store: LibraryStore
    /// Tor vor der Ablage: Geschlossen (im Hintergrund) beginnt kein Zugriff.
    nonisolated let gate = StorageGate()
    /// Pfade der Ablage; sie werden nur gerechnet.
    nonisolated let paths: StoragePaths
    /// Abgleichprotokoll; Vorgänge bleiben im Speicher, bis dieser Dienst sie schreibt.
    nonisolated let log: SyncLog?
    /// Was das Gerät außerhalb der Ablage an eigenen Strichen zurückhält.
    nonisolated let heldInk: HeldInk?
    /// Vermerk der hier entfernten Striche, außerhalb der Ablage.
    nonisolated let removalLedger: RemovalLedger?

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
        paths = store.paths
        log = store.files.log
        heldInk = store.heldInk
        removalLedger = store.removalLedger
        log?.writeVia { [weak self] write in
            Task { await self?.writeLog(write) }
        }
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

    /// Führt eine lange Übertragung neben den übrigen Zugriffen auf die Ablage aus.
    ///
    /// Verarbeitung: Ist die App im Hintergrund, wartet die Übertragung; wird sie dabei unterbrochen, beginnt sie
    /// nach der Rückkehr von vorn.
    ///
    /// - Parameter work: Übertragung; erhält die Ablage.
    /// - Returns: Ergebnis.
    /// - Throws: Fehler der Übertragung.
    nonisolated func transfer<T: Sendable>(_ work: @escaping @Sendable (LibraryStore) throws -> T) async throws -> T {
        let store = store
        while true {
            while !gate.isOpen {
                await gate.waitUntilOpen()
            }
            let closings = gate.closings
            do {
                return try await Task.detached(priority: .userInitiated) { try work(store) }.value
            } catch where StorageError.isNotLoaded(error) && gate.closings != closings {
                continue
            }
        }
    }

    // MARK: - Protokoll und eigener Stand

    /// Schreibt aufgenommene Vorgänge des Abgleichprotokolls, sobald das Tor offen ist.
    ///
    /// - Parameter write: Schreiben.
    private func writeLog(_ write: @Sendable () -> Void) async {
        while !gate.isOpen {
            await gate.waitUntilOpen()
        }
        write()
    }

    /// Schreibt das Abgleichprotokoll sofort: beim Ausschalten und als Letztes vor dem Hintergrund, wenn das Tor schon geschlossen ist.
    func flushLog() {
        log?.flush()
    }

    /// Räumt alte Protokolle dieses Geräts ab.
    func cleanUpLog() async {
        await writeLog { [log] in _ = log?.cleanUp() }
    }

    /// Hält im Abgleichprotokoll fest, dass eine Arbeit im Hintergrund gescheitert ist (SW-78).
    ///
    /// - Parameters:
    ///   - what: was nicht gelang.
    ///   - error: Fehler.
    ///   - url: betroffene Datei oder betroffener Ordner.
    nonisolated func logFailure(_ what: String, _ error: Error, at url: URL) {
        log?.failure(what, error, at: url)
    }

    /// Kehrt zurück, sobald kein Zugriff mehr läuft.
    ///
    /// Zugriffe laufen nacheinander und ohne Unterbrechung; kommt dieser Aufruf an die Reihe, ist der letzte beendet.
    func settle() {}
}
