//
//  CoverLayoutTests.swift
//  SchreibwerkKernTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 19.12.2026 (v0.4.2)
//
//  Zweck: Prüft das Einpassen des Einbandbilds in sein Feld (SW-42) für
//  Bilder im Hoch-, Quer- und Quadratformat.
//
//  Abhängigkeiten: Testing, CoreGraphics, SchreibwerkKern.
//

import CoreGraphics
import Testing
@testable import SchreibwerkKern

@Suite("Einbandbild einpassen")
struct CoverLayoutTests {
    @Test("Hoch-, Quer- und Quadratformat: Das ganze Bild ist sichtbar, die längere Seite bestimmt die Größe")
    func fitted() {
        let field = CGSize(width: 120, height: 90)
        #expect(CoverLayout.fittedSize(image: CGSize(width: 300, height: 600), in: field) == CGSize(width: 45, height: 90))
        #expect(CoverLayout.fittedSize(image: CGSize(width: 800, height: 200), in: field) == CGSize(width: 120, height: 30))
        #expect(CoverLayout.fittedSize(image: CGSize(width: 500, height: 500), in: field) == CGSize(width: 90, height: 90))
        #expect(CoverLayout.fittedSize(image: CGSize(width: 40, height: 30), in: field) == field, "ein kleines Bild im Verhältnis des Felds füllt es")
    }

    @Test("Ohne Fläche gibt es nichts zu zeigen")
    func empty() {
        #expect(CoverLayout.fittedSize(image: .zero, in: CGSize(width: 10, height: 10)) == .zero)
        #expect(CoverLayout.fittedSize(image: CGSize(width: 10, height: 0), in: CGSize(width: 10, height: 10)) == .zero)
        #expect(CoverLayout.fittedSize(image: CGSize(width: 10, height: 10), in: CGSize(width: 0, height: 10)) == .zero)
        #expect(CoverLayout.fittedSize(image: CGSize(width: 10, height: 10), in: CGSize(width: 10, height: 0)) == .zero)
    }
}
