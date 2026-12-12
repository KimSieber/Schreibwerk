//
//  AppInfo.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Angaben zur App an einer Stelle – Version, Build-Nummer und
//  Adresse des Quelltexts – für „Über Schreibwerk“.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Angaben zur App.
nonisolated enum AppInfo {
    /// Platzhalter, wenn eine Angabe im Bundle fehlt.
    static let unknown = "–"

    /// Adresse des Quelltexts.
    static let repositoryURL = URL(string: "https://github.com/KimSieber/Schreibwerk")

    /// Version der laufenden App, z. B. „0.1.0“.
    static var version: String {
        version(from: Bundle.main.infoDictionary)
    }

    /// Build-Nummer der laufenden App.
    static var build: String {
        build(from: Bundle.main.infoDictionary)
    }

    /// Liest die Version aus den Bundle-Angaben.
    ///
    /// - Parameter info: Info-Wörterbuch eines Bundles.
    /// - Returns: `CFBundleShortVersionString` oder „–“, wenn sie fehlt.
    static func version(from info: [String: Any]?) -> String {
        info?["CFBundleShortVersionString"] as? String ?? unknown
    }

    /// Liest die Build-Nummer aus den Bundle-Angaben.
    ///
    /// - Parameter info: Info-Wörterbuch eines Bundles.
    /// - Returns: `CFBundleVersion` oder „–“, wenn sie fehlt.
    static func build(from info: [String: Any]?) -> String {
        info?["CFBundleVersion"] as? String ?? unknown
    }
}
