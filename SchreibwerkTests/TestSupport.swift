//
//  TestSupport.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 17.12.2026 (v0.3.3: Ablage mit Vermerk der Vorschaubilder)
//  Geändert: 19.12.2026 (v0.4.1: Ablage mit Vermerk entfernter Striche)
//  Geändert: 25.12.2026 (v0.6.1: Ablage der Tests mit Zugang zu zurückgehaltener Handschrift, SW-74)
//
//  Zweck: Hilfen für die Tests der App – leere Ablageordner, eigene
//  Einstellungen je Test, eine Uhr mit festem Gang und der Aufbau von
//  Ansichten ohne laufende Oberfläche.
//
//  Abhängigkeiten: Foundation, SwiftUI, UIKit, SchreibwerkKern, Schreibwerk.
//

import Foundation
import PDFKit
import PencilKit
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

    /// Entfernt einen Ordner eines Tests.
    ///
    /// Schreibt die App im Hintergrund noch hinein (Suchindex, Vorschau), scheitert das
    /// Entfernen für einen Augenblick; deshalb wird es kurz wiederholt.
    ///
    /// - Parameter url: Adresse des Ordners.
    /// - Throws: Fehler des Dateisystems, wenn sich der Ordner auch nach mehreren Versuchen nicht entfernen lässt.
    static func remove(_ url: URL) async throws {
        for _ in 0..<20 {
            if (try? FileManager.default.removeItem(at: url)) != nil || !FileManager.default.fileExists(atPath: url.path) {
                return
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        try FileManager.default.removeItem(at: url)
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

    /// Zeitwerte für Tests: ohne Nachschau, mit kurzem Abstand der erneuten Versuche.
    ///
    /// - Parameters:
    ///   - retry: Abstand nach „noch nicht geladen“.
    ///   - followUps: Wartezeiten vor den Nachschauen.
    ///   - grace: Wartezeit, bis Fehlendes als gelöscht gilt.
    ///   - libraryRetry: Abstand der erneuten Versuche der Bibliothek.
    ///   - notice: Dauer der Hinweise mit „Rückgängig“.
    /// - Returns: Zeitwerte.
    static func timing(
        retry: Duration = .milliseconds(60), followUps: [Duration] = [], grace: Duration = .seconds(4), libraryRetry: Duration = .seconds(10),
        notice: Duration = .seconds(8)
    ) -> StorageTiming {
        var timing = StorageTiming()
        timing.retry = retry
        timing.followUps = followUps
        timing.deletionGrace = grace
        timing.libraryRetry = libraryRetry
        timing.notice = notice
        return timing
    }

    /// Bibliotheksmodell auf einem leeren Ordner mit einer Uhr, die je Aufruf eine Sekunde weitergeht.
    ///
    /// - Parameter timing: Zeitwerte.
    /// - Returns: Modell und Wurzelordner seiner Ablage.
    static func library(timing: StorageTiming = Support.timing()) -> (model: LibraryModel, root: URL) {
        let root = emptyDirectory()
        let clock = Clock()
        let model = LibraryModel(
            service: LibraryService(store: LibraryStore(
                root: root, previewLedger: PreviewLedger(directory: emptyDirectory()), removalLedger: RemovalLedger(directory: emptyDirectory()),
                heldInk: HeldInk(directory: emptyDirectory())
            )), now: clock.next, timing: timing
        )
        return (model, root)
    }

    /// Legt ein Fenster in der Szene der laufenden App an.
    ///
    /// Die Tests laufen in der App; ihre Szene steht kurz nach dem Start bereit.
    ///
    /// - Parameter size: Größe des Fensters.
    /// - Returns: noch nicht sichtbares Fenster.
    static func window(size: CGSize) -> UIWindow {
        var scene: UIWindowScene? { UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first }
        let deadline = Date().addingTimeInterval(10)
        while scene == nil, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        guard let scene else {
            preconditionFailure("Die App hat keine Fenster-Szene")
        }
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        return window
    }

    /// Baut eine Ansicht einmal vollständig in einem Fenster auf.
    ///
    /// - Parameters:
    ///   - view: Ansicht.
    ///   - size: Größe des Fensters.
    static func render(_ view: some View, size: CGSize = CGSize(width: 820, height: 1180)) {
        let controller = UIHostingController(rootView: view)
        let window = Support.window(size: size)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        window.isHidden = true
    }
}

extension Support {
    /// Baut eine Ansicht in einem Fenster auf und lässt laufende Aufgaben der Ansicht arbeiten.
    ///
    /// - Parameters:
    ///   - view: Ansicht.
    ///   - size: Größe des Fensters.
    ///   - milliseconds: Wartezeit, in der die Ansicht laden kann.
    static func renderAndWait(_ view: some View, size: CGSize = CGSize(width: 820, height: 1180), milliseconds: Int = 700) async {
        let controller = UIHostingController(rootView: view)
        let window = Support.window(size: size)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.layoutIfNeeded()
        try? await Task.sleep(for: .milliseconds(milliseconds))
        controller.view.layoutIfNeeded()
        window.isHidden = true
    }

    /// Setzt eine UIKit-Ansicht in ein Fenster, damit sie Größe, Rückgängig-Verwaltung und Darstellung hat.
    ///
    /// - Parameters:
    ///   - view: Ansicht.
    ///   - size: Größe des Fensters.
    /// - Returns: Fenster; es muss für die Dauer des Tests gehalten werden.
    static func host(_ view: UIView, size: CGSize = CGSize(width: 800, height: 1000)) -> UIWindow {
        let window = Support.window(size: size)
        let controller = UIViewController()
        window.rootViewController = controller
        view.frame = controller.view.bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        controller.view.addSubview(view)
        window.makeKeyAndVisible()
        controller.view.layoutIfNeeded()
        return window
    }

    /// Strich durch die angegebenen Punkte.
    ///
    /// - Parameters:
    ///   - points: Punkte des Strichs.
    ///   - ink: Tinte.
    /// - Returns: Strich mit festen Werten für Stärke und Druck.
    static func stroke(_ points: [CGPoint], ink: PKInkingTool.InkType = .pen) -> PKStroke {
        let controlPoints = points.enumerated().map { index, point in
            PKStrokePoint(
                location: point, timeOffset: Double(index) * 0.01, size: CGSize(width: 3, height: 3),
                opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2
            )
        }
        return PKStroke(ink: PKInk(ink, color: .black), path: PKStrokePath(controlPoints: controlPoints, creationDate: Date()))
    }

    /// Punkte auf einem Kreis.
    ///
    /// - Parameters:
    ///   - center: Mittelpunkt.
    ///   - radius: Radius.
    /// - Returns: 61 Punkte, fast geschlossen.
    static func circlePoints(center: CGPoint, radius: CGFloat) -> [CGPoint] {
        (0...60).map { step in
            let angle = 2 * Double.pi * Double(step) / 60 * 0.98
            return CGPoint(x: center.x + radius * CGFloat(cos(angle)), y: center.y + radius * CGFloat(sin(angle)))
        }
    }

    /// Kleines einfarbiges Bild als PNG.
    ///
    /// - Parameter size: Größe in Punkt.
    /// - Returns: Bild und seine PNG-Daten.
    static func picture(size: CGSize = CGSize(width: 40, height: 20)) -> (image: UIImage, data: Data) {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.systemRed.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        return (image, image.pngData() ?? Data())
    }

    /// PDF mit Text auf jeder Seite.
    ///
    /// - Parameter sizes: Größe je Seite in Punkt.
    /// - Returns: PDF-Daten; Seite n trägt den Text „Seite n“.
    static func pdf(sizes: [CGSize]) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: sizes.first ?? CGSize(width: 100, height: 100)))
        return renderer.pdfData { context in
            for (index, size) in sizes.enumerated() {
                context.beginPage(withBounds: CGRect(origin: .zero, size: size), pageInfo: [:])
                ("Seite \(index + 1)" as NSString).draw(at: CGPoint(x: 20, y: 20), withAttributes: [.font: UIFont.systemFont(ofSize: 18)])
            }
        }
    }
}

extension Support {
    /// Wörter einer PDF-Seite mit ihrer Lage.
    ///
    /// - Parameters:
    ///   - data: Inhalt der PDF-Datei.
    ///   - page: Position ab 0.
    ///   - size: Größe der gezeigten Seite.
    /// - Returns: Zeilen; leer, wenn die Datei kein PDF ist oder die Seite fehlt.
    static func pdfLines(_ data: Data, page: Int, size: CGSize) -> [RecognizedLine] {
        PDFDocument(data: data)?.page(at: page).map { PDFSupport.lines(of: $0, pageSize: size) } ?? []
    }

    /// Schreibt eine PDF-Datei aus Bildern, die sich kaum verdichten lassen – wie ein eingescanntes Notizbuch.
    ///
    /// - Parameters:
    ///   - pages: Zahl der Seiten.
    ///   - url: Zieldatei.
    /// - Throws: Fehler des Dateisystems.
    static func writeScan(pages: Int, to url: URL) throws {
        let width = 1000, height = 1400
        let sheet = CGRect(x: 0, y: 0, width: 595, height: 842)
        try UIGraphicsPDFRenderer(bounds: sheet).writePDF(to: url) { context in
            for index in 0..<pages {
                autoreleasepool {
                    var noise = [UInt8](repeating: 0, count: width * height)
                    arc4random_buf(&noise, noise.count)
                    let gray = CGImage(
                        width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
                        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: 0), provider: CGDataProvider(data: Data(noise) as CFData)!,
                        decode: nil, shouldInterpolate: false, intent: .defaultIntent
                    )!
                    // Als JPEG eingebettet, wie ein Scanner es tut.
                    let jpeg = UIImage(cgImage: gray).jpegData(compressionQuality: 0.35)!
                    let image = CGImage(jpegDataProviderSource: CGDataProvider(data: jpeg as CFData)!, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
                    context.beginPage()
                    context.cgContext.draw(image, in: sheet)
                    ("Blatt \(index + 1)" as NSString).draw(at: CGPoint(x: 40, y: 40), withAttributes: [.font: UIFont.systemFont(ofSize: 30)])
                }
            }
        }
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
