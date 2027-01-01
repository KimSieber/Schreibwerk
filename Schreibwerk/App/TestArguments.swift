//
//  TestArguments.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1, SW-82)
//  Geändert: 01.01.2027 (v0.7.1: `HandTouch` als weiterer Nutzer genannt, SW-86)
//
//  Zweck: Startargumente der App, soweit sie wirken dürfen. Dieser Typ ist
//  die einzige Stelle, die die Startargumente liest; wer einen Testschalter
//  auswertet, bekommt sie nur von hier. Außerhalb von Debug-Bauten liefert
//  er nichts: In der veröffentlichten App ändert kein Startargument etwas –
//  nicht den Ablageordner, nicht die Sperre, keine Einstellung.
//
//  Vorher wurden die Schalter an fünf Stellen gelesen, jede mit ihrem
//  eigenen Ausschluss für Release-Bauten; eine hatte keinen.
//
//  Abgrenzung: Was ein Schalter bewirkt, steht bei dem, der ihn auswertet
//  (`StorageLocationResolver`, `LockModel`, `LibraryModel`, `PenToolbar`,
//  `DemoContent`; seit 0.7.1 `HandTouch` für die Auflagefläche der Finger
//  im Simulator). Ein Test (`TestArgumentsTests`) hält fest, dass keine
//  andere Datei der App die Startargumente liest.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Startargumente, die wirken dürfen: im Debug-Bau alle, sonst keine.
nonisolated struct TestArguments: Equatable, Sendable, ExpressibleByArrayLiteral {
    /// Argumente in ihrer Reihenfolge; außerhalb von Debug-Bauten leer.
    let values: [String]

    /// `true` in Debug-Bauten.
    static var isDebugBuild: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    /// Startargumente des laufenden Vorgangs.
    static let current = TestArguments(ProcessInfo.processInfo.arguments)

    /// Übernimmt Startargumente, soweit der Bau sie zulässt.
    ///
    /// - Parameters:
    ///   - arguments: Startargumente der App.
    ///   - isDebugBuild: ob der Bau Testschalter zulässt; für den Test des Release-Wegs vorgebbar.
    init(_ arguments: [String], isDebugBuild: Bool = TestArguments.isDebugBuild) {
        values = isDebugBuild ? arguments : []
    }

    /// Übernimmt Startargumente aus einer Aufzählung im Quelltext (Tests).
    ///
    /// - Parameter elements: Startargumente.
    init(arrayLiteral elements: String...) {
        self.init(elements)
    }

    /// Sagt, ob ein Schalter gesetzt ist.
    ///
    /// - Parameter name: Name des Schalters, zum Beispiel `-UITestStorage`.
    /// - Returns: `true`, wenn das Argument vorkommt.
    func contains(_ name: String) -> Bool {
        values.contains(name)
    }

    /// Wert eines Schalters: das Argument, das auf seinen Namen folgt.
    ///
    /// - Parameter name: Name des Schalters.
    /// - Returns: Wert; `nil`, wenn der Schalter fehlt oder nichts auf ihn folgt.
    func value(of name: String) -> String? {
        guard let index = values.firstIndex(of: name), values.indices.contains(index + 1) else {
            return nil
        }
        return values[index + 1]
    }
}
