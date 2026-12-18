//
//  OwnTemplateFolder.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.6)
//
//  Zweck: Merkt je Gerät den Ordner für eigene Vorlagen von „Zeichnen
//  lernen“ (SW-35) als Lesezeichen und findet ihn wieder. Der Ordner ist
//  unabhängig vom Ablageordner; aus ihm wird nur gelesen. Dazu die
//  verkleinerten Vorschaubilder im Zwischenspeicher des Geräts und das
//  Verkleinern der Bilder.
//
//  Abgrenzung: Lesen der Rubriken und Vorlagen → Kern (`OwnTemplateReader`);
//  Zustand für die Ansichten → `OwnSketchModel`.
//
//  Abhängigkeiten: Foundation, ImageIO, UIKit, SchreibwerkKern.
//

import Foundation
import ImageIO
import SchreibwerkKern
import UIKit

/// Ordner für eigene Vorlagen: Lesezeichen je Gerät.
nonisolated enum OwnTemplateFolder {
    /// Schlüssel des Lesezeichens in den Einstellungen des Geräts.
    static let bookmarkKey = "sketch.ownFolder.bookmark"
    /// Schlüssel des Ordnernamens; er wird genannt, wenn der Ordner nicht erreichbar ist.
    static let nameKey = "sketch.ownFolder.name"

    /// Ergebnis der Suche nach dem Ordner.
    enum Resolution: Equatable, Sendable {
        /// Es ist kein Ordner gewählt.
        case none
        /// Der Ordner steht bereit.
        case ready(URL)
        /// Der gewählte Ordner ist nicht erreichbar; der Wert ist sein Name.
        case unreachable(String)
    }

    /// Hält den Zugriff auf den gewählten Ordner offen und gibt den vorigen ab.
    private final class AccessState: @unchecked Sendable {
        /// Sperre für den Ordner.
        private let lock = NSLock()
        /// Ordner, auf den der Zugriff offen ist.
        private var opened: URL?

        /// Öffnet den Zugriff auf einen Ordner; der Zugriff auf einen anderen, vorher geöffneten endet.
        ///
        /// - Parameter url: Ordner oder `nil`, um nur den offenen Zugriff zu beenden.
        func open(_ url: URL?) {
            lock.withLock {
                guard opened != url else {
                    return
                }
                opened?.stopAccessingSecurityScopedResource()
                opened = nil
                if let url, url.startAccessingSecurityScopedResource() {
                    opened = url
                }
            }
        }
    }

    /// Offener Zugriff auf den gewählten Ordner.
    private static let access = AccessState()

    /// Merkt den gewählten Ordner und öffnet den Zugriff darauf.
    ///
    /// - Parameters:
    ///   - url: gewählter Ordner.
    ///   - defaults: Einstellungen des Geräts.
    /// - Throws: Fehler, wenn sich kein Lesezeichen anlegen lässt.
    static func save(_ url: URL, defaults: UserDefaults) throws {
        access.open(url)
        defaults.set(try url.bookmarkData(), forKey: bookmarkKey)
        defaults.set(url.lastPathComponent, forKey: nameKey)
    }

    /// Vergisst den Ordner und gibt den Zugriff ab. Der Ordner selbst bleibt unberührt.
    ///
    /// - Parameter defaults: Einstellungen des Geräts.
    static func clear(defaults: UserDefaults) {
        defaults.removeObject(forKey: bookmarkKey)
        defaults.removeObject(forKey: nameKey)
        access.open(nil)
    }

    /// Findet den gewählten Ordner über sein Lesezeichen wieder.
    ///
    /// - Parameter defaults: Einstellungen des Geräts; ein veraltetes Lesezeichen wird dort erneuert.
    /// - Returns: kein Ordner gewählt, Ordner bereit oder nicht erreichbar.
    static func resolve(defaults: UserDefaults) -> Resolution {
        guard let bookmark = defaults.data(forKey: bookmarkKey) else {
            return .none
        }
        let name = defaults.string(forKey: nameKey) ?? ""
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale) else {
            return .unreachable(name)
        }
        access.open(url)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return .unreachable(name.isEmpty ? url.lastPathComponent : name)
        }
        if isStale, let fresh = try? url.bookmarkData() {
            defaults.set(fresh, forKey: bookmarkKey)
        }
        return .ready(url)
    }
}

/// Verkleinern der Bilder eigener Vorlagen.
nonisolated enum OwnTemplateImage {
    /// Längste Seite eines Vorschaubilds in Bildpunkten.
    static let thumbnailSide = 360
    /// Längste Seite des Bilds beim Üben in Bildpunkten.
    static let practiceSide = 2048

    /// Verkleinert ein Bild beim Entschlüsseln; das ganze Bild liegt dabei nie in voller Größe im Speicher.
    ///
    /// - Parameters:
    ///   - data: Bilddaten (JPEG, PNG, HEIC).
    ///   - side: längste Seite in Bildpunkten.
    /// - Returns: aufrecht gedrehtes Bild in höchstens dieser Größe oder `nil`, wenn die Daten kein Bild sind.
    static func downsampled(_ data: Data, side: Int) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else {
            return nil
        }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else {
            return nil
        }
        return UIImage(cgImage: image)
    }

    /// Verkleinertes Vorschaubild als JPEG auf weißem Grund.
    ///
    /// - Parameter data: Bilddaten der Vorlage.
    /// - Returns: JPEG-Daten oder `nil`, wenn die Daten kein Bild sind.
    static func thumbnailData(_ data: Data) -> Data? {
        guard let image = downsampled(data, side: thumbnailSide) else {
            return nil
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let flat = UIGraphicsImageRenderer(size: image.size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: image.size))
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        return flat.jpegData(compressionQuality: 0.8)
    }
}

/// Vorschaubilder eigener Vorlagen im Zwischenspeicher des Geräts.
nonisolated struct OwnThumbnailCache: Sendable {
    /// Ordner der Vorschaubilder.
    let directory: URL

    /// Zwischenspeicher im Cache-Ordner der App; das System darf ihn jederzeit leeren.
    static let standard = OwnThumbnailCache(
        directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("EigeneVorlagen", isDirectory: true)
    )

    /// Schlüssel eines Vorschaubilds: Kennung der Vorlage und Stand der Bilddatei.
    ///
    /// - Parameter template: Vorlage.
    /// - Returns: Schlüssel; ändert sich die Bilddatei, ändert er sich mit.
    static func key(for template: OwnTemplate) -> String {
        guard let stamp = template.stamp else {
            return template.id
        }
        return template.id + "-" + String(stamp.size) + "-" + String(Int64((stamp.modified.timeIntervalSince1970 * 1000).rounded()))
    }

    /// Datei eines Vorschaubilds.
    ///
    /// - Parameter key: Schlüssel des Vorschaubilds.
    /// - Returns: Adresse im Zwischenspeicher.
    func file(_ key: String) -> URL {
        directory.appendingPathComponent(key + ".jpg", isDirectory: false)
    }

    /// Liest ein Vorschaubild.
    ///
    /// - Parameter key: Schlüssel des Vorschaubilds.
    /// - Returns: JPEG-Daten oder `nil`, wenn es noch keins gibt.
    func load(_ key: String) -> Data? {
        try? Data(contentsOf: file(key))
    }

    /// Legt ein Vorschaubild ab. Scheitert das Schreiben, wird das Bild beim nächsten Mal neu gerechnet.
    ///
    /// - Parameters:
    ///   - data: JPEG-Daten.
    ///   - key: Schlüssel des Vorschaubilds.
    func store(_ data: Data, key: String) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: file(key), options: .atomic)
    }

    /// Entfernt Vorschaubilder, zu denen es keine Vorlage mehr gibt.
    ///
    /// - Parameter keys: Schlüssel der Vorschaubilder, die bleiben.
    func prune(keeping keys: Set<String>) {
        for name in (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? [] {
            let key = name.hasSuffix(".jpg") ? String(name.dropLast(4)) : name
            if !keys.contains(key) {
                try? FileManager.default.removeItem(at: directory.appendingPathComponent(name, isDirectory: false))
            }
        }
    }

    /// Leert den Zwischenspeicher.
    func clear() {
        try? FileManager.default.removeItem(at: directory)
    }
}
