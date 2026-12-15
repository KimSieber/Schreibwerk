//
//  WerkDesignTests.swift
//  WerkDesignTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//
//  Zweck: Prüft Farbwerte, Umrechnungen, Kennfarben, Stufen und die
//  Bausteine des Pakets WerkDesign. Bausteine werden dazu in einen
//  Hosting-Controller gesetzt und einmal aufgebaut.
//
//  Abhängigkeiten: Testing, SwiftUI, UIKit, WerkDesign.
//

import SwiftUI
import Testing
@testable import WerkDesign
#if canImport(UIKit)
import UIKit
#endif

@Suite("WerkPalette")
struct WerkPaletteTests {
    @Test("Farbwerte entsprechen dem Mailwerk-Erscheinungsbild")
    func paletteValues() {
        #expect(WerkPalette.background == WerkColorPair(light: 0xDFE5F5, dark: 0x121827))
        #expect(WerkPalette.card == WerkColorPair(light: 0xFFFFFF, dark: 0x1C2438))
        #expect(WerkPalette.accent == WerkColorPair(light: 0x3A6FE8, dark: 0x5B8AF0))
    }

    @Test("Zerlegung in Anteile")
    func components() {
        let parts = WerkPalette.components(0xFF8000)
        #expect(parts.red == 1)
        #expect(abs(parts.green - 128.0 / 255.0) < 0.0001)
        #expect(parts.blue == 0)
    }

    @Test("Hex-Text schreiben und lesen")
    func hexRoundTrip() {
        #expect(WerkPalette.hex(0x3A6FE8) == "#3A6FE8")
        #expect(WerkPalette.hex(0x00000A) == "#00000A")
        #expect(WerkPalette.value(fromHex: "#3a6fe8") == 0x3A6FE8)
        #expect(WerkPalette.value(fromHex: " 3A6FE8 ") == 0x3A6FE8)
        #expect(WerkPalette.value(fromHex: "#12345") == nil)
        #expect(WerkPalette.value(fromHex: "#GGGGGG") == nil)
        #expect(WerkPalette.value(fromHex: "") == nil)
    }

    @Test("Helligkeit")
    func luminance() {
        #expect(WerkPalette.luminance(0x000000) == 0)
        #expect(abs(WerkPalette.luminance(0xFFFFFF) - 1) < 0.0001)
        #expect(WerkPalette.luminance(0xEF9F27) > WerkPalette.luminance(0x185FA5))
    }
}

@Suite("WerkSwatch")
struct WerkSwatchTests {
    @Test("Zwölf Kennfarben mit gültigen Werten")
    func allSwatches() {
        #expect(WerkSwatch.allCases.count == 12)
        for swatch in WerkSwatch.allCases {
            #expect(swatch.id == swatch.rawValue)
            #expect(WerkPalette.hex(swatch.rgb) == swatch.rawValue)
            _ = swatch.color
        }
    }

    @Test("Kennfarbe aus gespeichertem Text")
    func fromHex() {
        #expect(WerkSwatch.from(hex: "#378ADD") == .blue)
        #expect(WerkSwatch.from(hex: "#378add") == .blue)
        #expect(WerkSwatch.from(hex: nil) == nil)
        #expect(WerkSwatch.from(hex: "#000000") == nil)
    }
}

@Suite("WerkMetrics")
struct WerkMetricsTests {
    @Test("Abstände steigen stufenweise")
    func spacingOrder() {
        let steps = [
            WerkSpacing.tiny, WerkSpacing.xSmall, WerkSpacing.small, WerkSpacing.regular,
            WerkSpacing.medium, WerkSpacing.large, WerkSpacing.xLarge, WerkSpacing.xxLarge,
            WerkSpacing.section,
        ]
        #expect(steps == steps.sorted())
        #expect(Set(steps).count == steps.count)
    }

    @Test("Rundungen steigen stufenweise")
    func radiusOrder() {
        let steps = [
            WerkCornerRadius.small, WerkCornerRadius.regular,
            WerkCornerRadius.medium, WerkCornerRadius.large,
        ]
        #expect(steps == steps.sorted())
    }

    @Test("Bewegungen sind definiert")
    func animations() {
        #expect(WerkAnimation.standard != WerkAnimation.quick)
        #expect(WerkAnimation.drawer != WerkAnimation.quick)
        #expect(WerkAnimation.pop != WerkAnimation.standard)
    }

    @Test("Höhenstufen: Schwebende Flächen werfen den weiteren Schatten")
    func elevations() {
        #expect(WerkElevation.allCases == [.raised, .floating])
        for elevation in WerkElevation.allCases {
            #expect(elevation.ambient.radius > elevation.key.radius, "der weiche Schatten reicht weiter als der an der Kante")
            #expect(elevation.ambient.y > elevation.key.y)
            #expect(elevation.ambient.opacity > 0 && elevation.ambient.opacity < 0.3)
            #expect(elevation.key.opacity > 0 && elevation.key.opacity < 0.3)
        }
        #expect(WerkElevation.floating.ambient.radius > WerkElevation.raised.ambient.radius)
        #expect(WerkElevation.floating.ambient.y > WerkElevation.raised.ambient.y)
        #expect(WerkShadow(opacity: 0.1, radius: 4, y: 2) == WerkShadow(opacity: 0.1, radius: 4, y: 2))
    }

    @Test("Aufspringen: wächst aus leichter Verkleinerung, bei reduzierter Bewegung nicht")
    func pop() {
        #expect(WerkPop.scale(isShown: false, reducesMotion: false) == WerkPop.startScale)
        #expect(WerkPop.startScale < 1 && WerkPop.startScale > 0.7)
        #expect(WerkPop.scale(isShown: true, reducesMotion: false) == 1)
        #expect(WerkPop.scale(isShown: false, reducesMotion: true) == 1)
        #expect(WerkPop.scale(isShown: true, reducesMotion: true) == 1)
    }
}

#if canImport(UIKit)
@Suite("WerkTheme und Bausteine")
@MainActor
struct WerkThemeTests {
    /// Löst eine SwiftUI-Farbe für hell oder dunkel in einen Hex-Text auf.
    private func hex(_ color: Color, dark: Bool) -> String {
        let traits = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        let resolved = UIColor(color).resolvedColor(with: traits)
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let value = (UInt32((red * 255).rounded()) << 16)
            | (UInt32((green * 255).rounded()) << 8)
            | UInt32((blue * 255).rounded())
        return WerkPalette.hex(value)
    }

    /// Baut eine Ansicht einmal vollständig auf, indem sie in ein Bild gezeichnet wird.
    ///
    /// Die Tests des Pakets laufen ohne App und damit ohne Fenster-Szene;
    /// das Zeichnen in ein Bild durchläuft die Ansicht ebenso vollständig.
    private func render(_ view: some View) {
        let renderer = ImageRenderer(content: view.frame(width: 320, height: 480))
        renderer.scale = 1
        #expect(renderer.uiImage != nil)
    }

    @Test("Dynamische Farben wechseln mit hell/dunkel")
    func dynamicColors() {
        #expect(hex(WerkTheme.background, dark: false) == "#DFE5F5")
        #expect(hex(WerkTheme.background, dark: true) == "#121827")
        #expect(hex(WerkTheme.card, dark: false) == "#FFFFFF")
        #expect(hex(WerkTheme.card, dark: true) == "#1C2438")
        #expect(hex(WerkTheme.accent, dark: false) == "#3A6FE8")
        #expect(hex(WerkTheme.accent, dark: true) == "#5B8AF0")
    }

    @Test("Feste Farbe und lesbare Schriftfarbe")
    func fixedColors() {
        #expect(hex(WerkTheme.color(0x1D9E75), dark: false) == "#1D9E75")
        #expect(hex(WerkTheme.readableForeground(on: 0x185FA5), dark: false) == "#FFFFFF")
        #expect(hex(WerkTheme.readableForeground(on: 0xFFFFFF), dark: false) == "#000000")
    }

    @Test("Bausteine lassen sich aufbauen")
    func surfaces() {
        var taps = 0
        let button = WerkCircleButton("Fertig", systemImage: "checkmark", style: .accent) { taps += 1 }
        button.action()
        #expect(taps == 1)
        #expect(button.title == "Fertig")
        render(
            List {
                Text(verbatim: "A").werkCardRowBackground()
                Text(verbatim: "B").werkCardRowBackground(isSelected: true)
                Text(verbatim: "C").werkCardRowBackground(isOpened: true)
            }
            .werkBackground()
        )
        render(
            VStack {
                WerkCardRowBackground()
                WerkCardRowBackground(isSelected: true)
                WerkCardRowBackground(isOpened: true)
                button
                WerkCircleButton("Laden", systemImage: "arrow.down", isBusy: true) {}
                WerkCircleLabel(systemImage: "xmark")
                Text(verbatim: "Karte").werkCard()
                Text(verbatim: "Schwebend").padding().werkFloating(in: Capsule())
                Text(verbatim: "Leiste").padding().werkFloating(in: Circle(), elevation: .raised)
                WerkFloatingBackground(shape: RoundedRectangle(cornerRadius: WerkCornerRadius.large)).frame(height: 40)
                Text(verbatim: "Verborgen").werkPop(isShown: false)
                Text(verbatim: "Gezeigt").werkPop(isShown: true)
            }
        )
        #expect(WerkFloatingBackground<Circle>.tintOpacity > 0.4 && WerkFloatingBackground<Circle>.tintOpacity < 0.9)
        #expect(WerkCircleMetrics.diameter == 32)
    }
}
#endif
