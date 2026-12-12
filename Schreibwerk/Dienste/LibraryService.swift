//
//  LibraryService.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Führt Zugriffe auf die Ablage abseits des Hauptthreads und
//  nacheinander aus. Die Oberfläche bleibt dadurch auch bei großen
//  Dateien oder einem langsamen Cloud-Ordner bedienbar, und zwei
//  Zugriffe können sich nicht überschneiden.
//
//  Abhängigkeiten: Foundation, SchreibwerkKern.
//

import Foundation
import SchreibwerkKern

/// Reiht Zugriffe auf die Ablage ein und führt sie im Hintergrund aus.
actor LibraryService {
    /// Ablage, auf die zugegriffen wird.
    let store: LibraryStore

    /// Legt den Dienst an.
    ///
    /// - Parameter store: Ablage.
    init(store: LibraryStore) {
        self.store = store
    }

    /// Führt einen Zugriff auf die Ablage aus.
    ///
    /// - Parameter work: Zugriff; erhält die Ablage.
    /// - Returns: Ergebnis des Zugriffs.
    /// - Throws: Fehler des Zugriffs.
    func perform<T: Sendable>(_ work: @Sendable (LibraryStore) throws -> T) throws -> T {
        try work(store)
    }
}
