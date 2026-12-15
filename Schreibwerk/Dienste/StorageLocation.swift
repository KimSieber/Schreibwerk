//
//  StorageLocation.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.1: Oberflächentests beginnen auch ohne
//  gewählten Ordner)
//
//  Zweck: Bestimmt den Ordner der Ablage beim Start.
//  - Ohne eigene Wahl ist es der Dokumentenordner der App (in der
//    Dateien-App sichtbar).
//  - Hat der Nutzer einen Ordner gewählt (auch bei einem Cloud-Anbieter),
//    wird er über ein gespeichertes Lesezeichen wiedergefunden; der
//    Zugriff bleibt für die Laufzeit der App offen.
//  - Ist der gewählte Ordner nicht erreichbar, wird das gemeldet und
//    nicht stillschweigend auf den lokalen Ordner gewechselt – sonst
//    sähe es aus, als wären die Notizen verschwunden.
//  - Oberflächentests bekommen über das Startargument `-UITestStorage`
//    einen eigenen Ordner im temporären Verzeichnis; mit `fresh` beginnen
//    auch die Einstellungen des Geräts im Ausgangszustand (Stiftleiste,
//    Seitenübersicht, Lupe, gewählter Ordner).
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Ordner der Ablage und seine Herkunft.
nonisolated struct StorageLocation: Equatable, Sendable {
    /// Herkunft des Ordners.
    enum Kind: Equatable, Sendable {
        /// Dokumentenordner der App.
        case appDocuments
        /// Vom Nutzer gewählter Ordner.
        case custom
        /// Ordner für Oberflächentests.
        case uiTest
    }

    /// Wurzelordner der Ablage.
    let root: URL
    /// Herkunft des Ordners.
    let kind: Kind
}

/// Ergebnis der Suche nach dem Ablageordner.
nonisolated enum StorageResolution: Equatable, Sendable {
    /// Ordner steht bereit.
    case ready(StorageLocation)
    /// Der gewählte Ordner ist nicht erreichbar.
    case unavailable
}

/// Bestimmt und merkt den Ablageordner.
nonisolated enum StorageLocationResolver {
    /// Schlüssel des gespeicherten Lesezeichens in den Einstellungen.
    static let bookmarkKey = "storage.bookmark"
    /// Startargument für Oberflächentests; der folgende Wert ist `fresh` (leerer Ordner) oder `keep`.
    static let uiTestArgument = "-UITestStorage"

    /// Bestimmt den Ablageordner.
    ///
    /// - Parameters:
    ///   - arguments: Startargumente der App.
    ///   - defaults: Einstellungen mit dem Lesezeichen.
    /// - Returns: bereitstehender Ordner oder die Meldung, dass der gewählte Ordner fehlt.
    static func resolve(arguments: [String], defaults: UserDefaults) -> StorageResolution {
        if let index = arguments.firstIndex(of: uiTestArgument) {
            let mode = arguments.indices.contains(index + 1) ? arguments[index + 1] : "fresh"
            if mode != "keep" {
                defaults.removeObject(forKey: ToolboxStore.key)
                defaults.removeObject(forKey: bookmarkKey)
                defaults.removeObject(forKey: AppModel.folderChosenKey)
                defaults.removeObject(forKey: PageOverview.stripKey)
                defaults.removeObject(forKey: AssignmentListView.groupingKey)
                defaults.removeObject(forKey: LensStore.widthKey)
            }
            return .ready(StorageLocation(root: uiTestDirectory(reset: mode != "keep"), kind: .uiTest))
        }
        guard let bookmark = defaults.data(forKey: bookmarkKey) else {
            return .ready(StorageLocation(root: documentsDirectory(), kind: .appDocuments))
        }
        guard let url = resolveBookmark(bookmark, defaults: defaults) else {
            return .unavailable
        }
        return .ready(StorageLocation(root: url, kind: .custom))
    }

    /// Findet den gewählten Ordner über sein Lesezeichen wieder und öffnet den Zugriff.
    ///
    /// - Parameters:
    ///   - bookmark: gespeichertes Lesezeichen.
    ///   - defaults: Einstellungen; ein veraltetes Lesezeichen wird dort erneuert.
    /// - Returns: Ordner oder `nil`, wenn er nicht (mehr) erreichbar ist.
    static func resolveBookmark(_ bookmark: Data, defaults: UserDefaults) -> URL? {
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale) else {
            return nil
        }
        _ = url.startAccessingSecurityScopedResource()
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return nil
        }
        if isStale, let fresh = try? url.bookmarkData() {
            defaults.set(fresh, forKey: bookmarkKey)
        }
        return url
    }

    /// Merkt einen vom Nutzer gewählten Ordner und öffnet den Zugriff darauf.
    ///
    /// - Parameters:
    ///   - url: gewählter Ordner.
    ///   - defaults: Einstellungen, in denen das Lesezeichen abgelegt wird.
    /// - Throws: Fehler, wenn sich kein Lesezeichen anlegen lässt.
    static func saveBookmark(for url: URL, defaults: UserDefaults) throws {
        _ = url.startAccessingSecurityScopedResource()
        defaults.set(try url.bookmarkData(), forKey: bookmarkKey)
    }

    /// Vergisst den gewählten Ordner; danach gilt wieder der Dokumentenordner der App.
    ///
    /// - Parameter defaults: Einstellungen mit dem Lesezeichen.
    static func clearBookmark(defaults: UserDefaults) {
        defaults.removeObject(forKey: bookmarkKey)
    }

    /// Dokumentenordner der App.
    ///
    /// - Returns: Ordner, der in der Dateien-App unter „Schreibwerk“ erscheint.
    static func documentsDirectory() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    /// Ordner für Oberflächentests im temporären Verzeichnis.
    ///
    /// - Parameter reset: `true` leert den Ordner vorher.
    /// - Returns: vorhandener Ordner.
    static func uiTestDirectory(reset: Bool) -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("SchreibwerkUITest", isDirectory: true)
        if reset {
            try? FileManager.default.removeItem(at: url)
        }
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
