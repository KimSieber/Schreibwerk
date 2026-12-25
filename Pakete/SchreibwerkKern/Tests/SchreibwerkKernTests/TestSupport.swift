//
//  TestSupport.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Hilfen für die Tests des Kerns – ein eigener, leerer
//  Ablageordner je Test und feste Zeitpunkte.
//
//  Abhängigkeiten: Foundation, SchreibwerkKern.
//

import Foundation
@testable import SchreibwerkKern

/// Leerer Ablageordner im temporären Verzeichnis; wird beim Freigeben gelöscht.
final class TempStorage {
    /// Wurzelordner der Test-Ablage.
    let root: URL
    /// Zugriff auf die Test-Ablage.
    let store: LibraryStore

    /// Legt einen neuen, leeren Ordner an.
    ///
    /// Lässt sich der Ordner nicht anlegen, endet der Testlauf hier – mit dem Grund, statt später an einer Erwartung,
    /// die damit nichts zu tun hat.
    init() {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("SchreibwerkKernTests-" + UUID().uuidString, isDirectory: true)
        try! FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        store = LibraryStore(root: root)
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    /// Schreibt eine Datei ohne Umweg über die Ablage (für vorbereitete Zustände).
    ///
    /// - Parameters:
    ///   - text: Inhalt.
    ///   - url: Zieldatei.
    /// - Throws: Fehler des Dateisystems – ein vorbereiteter Zustand, der nicht entsteht, lässt den Test scheitern.
    func writeRaw(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }
}

/// Feste Zeitpunkte für Tests.
enum T {
    /// Zeitpunkt in ganzen Sekunden seit dem Bezugsdatum.
    ///
    /// - Parameter seconds: Sekunden nach dem 1.1.2026 (UTC).
    /// - Returns: Zeitpunkt.
    static func at(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSince1970: 1_767_225_600 + seconds)
    }
}
