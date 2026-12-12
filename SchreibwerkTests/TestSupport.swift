//
//  TestSupport.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Hilfen für die Tests der App – leere Ablageordner, eigene
//  Einstellungen je Test, eine Uhr mit festem Gang und der Aufbau von
//  Ansichten ohne laufende Oberfläche.
//
//  Abhängigkeiten: Foundation, SwiftUI, UIKit, SchreibwerkKern, Schreibwerk.
//

import Foundation
import SchreibwerkKern
import SwiftUI
import UIKit
@testable import Schreibwerk

/// Hilfen für die Tests der App.
enum Support {
    /// Legt einen neuen, leeren Ordner im temporären Verzeichnis an.
    ///
    /// - Returns: Adresse des Ordners.
    static func emptyDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("SchreibwerkTests-" + UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Eigene, leere Einstellungen für einen Test.
    ///
    /// - Returns: Einstellungen in einem eigenen Bereich.
    static func defaults() -> UserDefaults {
        let name = "SchreibwerkTests-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    /// Bibliotheksmodell auf einem leeren Ordner mit einer Uhr, die je Aufruf eine Sekunde weitergeht.
    ///
    /// - Returns: Modell und Wurzelordner seiner Ablage.
    static func library() -> (model: LibraryModel, root: URL) {
        let root = emptyDirectory()
        let clock = Clock()
        let model = LibraryModel(service: LibraryService(store: LibraryStore(root: root)), now: clock.next)
        return (model, root)
    }

    /// Baut eine Ansicht einmal vollständig in einem Fenster auf.
    ///
    /// - Parameters:
    ///   - view: Ansicht.
    ///   - size: Größe des Fensters.
    static func render(_ view: some View, size: CGSize = CGSize(width: 820, height: 1180)) {
        let controller = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        window.isHidden = true
    }
}

/// Uhr für Tests: beginnt am 1.1.2026 und geht je Abfrage eine Sekunde weiter.
final class Clock {
    /// Sekunden seit Beginn.
    private var seconds: TimeInterval = 0

    /// Liefert den nächsten Zeitpunkt.
    ///
    /// - Returns: Zeitpunkt, eine Sekunde nach dem vorigen.
    func next() -> Date {
        seconds += 1
        return Date(timeIntervalSince1970: 1_767_225_600 + seconds)
    }
}
