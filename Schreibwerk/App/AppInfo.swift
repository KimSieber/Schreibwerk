//
//  AppInfo.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 13.12.2026 (v0.1.2: Copyright, Kontakt, Webseite)
//
//  Zweck: Angaben zur App an einer Stelle – Version, Build-Nummer,
//  Copyright, Kontaktadresse, Webseite und Adresse des Quelltexts – für
//  „Über Schreibwerk“. Adressen stehen nur hier, nicht verstreut im Code.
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

    /// Inhaber des Urheberrechts.
    static let copyrightHolder = "Kim Sieber"
    /// Jahr der ersten Veröffentlichung.
    static let firstCopyrightYear = 2026
    /// Kontaktadresse.
    static let contactAddress = "schreibwerk@sieber-bw.de"
    /// Adresse der Webseite.
    static let websiteURL = URL(string: "https://schreibwerk.sieber-bw.de")

    /// Adresse, die ein neues E-Mail an die Kontaktadresse öffnet.
    static var contactURL: URL? {
        URL(string: "mailto:" + contactAddress)
    }

    /// Webseite ohne Protokoll, für die Anzeige.
    static var websiteName: String {
        websiteURL?.host() ?? unknown
    }

    /// Copyright-Vermerk zum heutigen Tag.
    static var copyright: String {
        copyright(year: Calendar(identifier: .gregorian).component(.year, from: Date()))
    }

    /// Baut den Copyright-Vermerk.
    ///
    /// - Parameter year: laufendes Jahr.
    /// - Returns: „© 2026 Name“; in späteren Jahren „© 2026–Jahr Name“.
    static func copyright(year: Int) -> String {
        let years = year > firstCopyrightYear ? "\(firstCopyrightYear)–\(year)" : "\(firstCopyrightYear)"
        return "© \(years) \(copyrightHolder)"
    }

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
