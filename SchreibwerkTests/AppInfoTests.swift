//
//  AppInfoTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Prüft die App-Angaben (Version, Build-Nummer, Quelltext-Adresse).
//
//  Abhängigkeiten: Testing, Foundation, Schreibwerk.
//

import Foundation
import Testing
@testable import Schreibwerk

@Suite("AppInfo")
struct AppInfoTests {
    @Test("Version und Build aus den Bundle-Angaben")
    func readsBundleValues() {
        let info: [String: Any] = ["CFBundleShortVersionString": "1.2.3", "CFBundleVersion": "45"]
        #expect(AppInfo.version(from: info) == "1.2.3")
        #expect(AppInfo.build(from: info) == "45")
    }

    @Test("Fehlende Angaben ergeben den Platzhalter")
    func missingValues() {
        #expect(AppInfo.version(from: nil) == AppInfo.unknown)
        #expect(AppInfo.build(from: [:]) == AppInfo.unknown)
        #expect(AppInfo.version(from: ["CFBundleShortVersionString": 7]) == AppInfo.unknown)
    }

    @Test("Laufende App liefert echte Werte")
    func runningApp() {
        #expect(AppInfo.version != AppInfo.unknown)
        #expect(AppInfo.build != AppInfo.unknown)
        #expect(AppInfo.repositoryURL?.host() == "github.com")
    }

    @Test("Copyright, Kontakt und Webseite stehen an einer Stelle")
    func contact() {
        #expect(AppInfo.copyright(year: 2026) == "© 2026 Kim Sieber")
        #expect(AppInfo.copyright(year: 2025) == "© 2026 Kim Sieber")
        #expect(AppInfo.copyright(year: 2028) == "© 2026–2028 Kim Sieber")
        #expect(AppInfo.copyright.hasPrefix("© 2026"))
        #expect(AppInfo.copyright.hasSuffix(AppInfo.copyrightHolder))
        #expect(AppInfo.contactURL?.scheme == "mailto")
        #expect(AppInfo.contactURL?.absoluteString == "mailto:" + AppInfo.contactAddress)
        #expect(AppInfo.websiteURL?.scheme == "https")
        #expect(AppInfo.websiteName == "schreibwerk.sieber-bw.de")
    }
}
