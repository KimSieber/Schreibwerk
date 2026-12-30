//
//  ContentPopHoldTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 24.12.2026 (v0.5.6)
//
//  Zweck: Prüft, dass die Zurück-Geste über der Inhaltsfläche ruht, solange
//  das Zeichenfeld beim Üben oder eine PDF-Seite zu sehen ist, und erst mit der letzten Fläche
//  wieder frei wird.
//
//  Abhängigkeiten: Testing, UIKit, Schreibwerk.
//

import Testing
import UIKit
@testable import Schreibwerk

/// Tests zum Anhalten der Zurück-Geste.
@MainActor
@Suite("Zurück-Geste anhalten")
struct ContentPopHoldTests {
    @Test("Das Zeichenfeld beim Üben hält die Geste an; frei wird sie erst mit der letzten Fläche")
    func practicePad() throws {
        let controller = UIViewController()
        let navigation = UINavigationController(rootViewController: UIViewController())
        navigation.pushViewController(controller, animated: false)
        let window = Support.window(size: CGSize(width: 800, height: 1000))
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        navigation.view.layoutIfNeeded()
        let gesture = try #require(navigation.interactiveContentPopGestureRecognizer)

        // Wechsel der Übungsart: Das neue Feld kommt, bevor das alte geht.
        let old = SketchCanvasView(), new = SketchCanvasView()
        controller.view.addSubview(old)
        #expect(!gesture.isEnabled)
        controller.view.addSubview(new)
        old.removeFromSuperview()
        #expect(!gesture.isEnabled, "Das neue Feld hält die Geste weiter an")
        new.removeFromSuperview()
        #expect(gesture.isEnabled)

        // Die Seite eines PDF-Dokuments ebenso.
        let page = PDFPageView(frame: controller.view.bounds)
        controller.view.addSubview(page)
        #expect(!gesture.isEnabled)
        page.removeFromSuperview()
        #expect(gesture.isEnabled)

        // Freigeben ohne Anhalten ändert nichts.
        new.setContentPopGesture(enabled: true)
        #expect(gesture.isEnabled)
    }
}
