//
//  svg_rendern.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 13.12.2026 (v0.1.2)
//
//  Zweck: Rechnet SVG-Dateien in PNG-Bilder fester Kantenlänge um. Hilfe für
//  symbol_erzeugen.py; wird von dort mit einer Auftragsliste aufgerufen:
//
//      swift svg_rendern.swift <auftraege.json>
//
//  Die Liste ist ein JSON-Feld aus Einträgen {"svg": Pfad, "png": Pfad,
//  "groesse": Bildpunkte}. Die Bilder entstehen ohne Alphakanal im Farbraum
//  sRGB – App-Symbole dürfen keine Durchsichtigkeit enthalten.
//
//  Abhängigkeiten: AppKit (liest SVG), CoreGraphics, ImageIO,
//  UniformTypeIdentifiers. Läuft nur auf dem Mac.
//

import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Ein Auftrag: eine SVG-Datei in einer Größe als PNG schreiben.
struct Job: Decodable {
    /// Pfad der SVG-Datei.
    let svg: String
    /// Pfad des PNG-Bilds.
    let png: String
    /// Kantenlänge in Bildpunkten.
    let groesse: Int
}

/// Fehler beim Umrechnen.
struct RenderError: Error, CustomStringConvertible {
    /// Beschreibung des Fehlers.
    let description: String
}

/// Rechnet eine SVG-Datei in ein quadratisches PNG ohne Alphakanal um.
///
/// - Parameter job: Quelle, Ziel und Kantenlänge.
/// - Throws: `RenderError`, wenn die Quelle nicht lesbar ist oder das Bild nicht geschrieben werden kann.
func render(_ job: Job) throws {
    guard let image = NSImage(contentsOf: URL(fileURLWithPath: job.svg)) else {
        throw RenderError(description: "SVG nicht lesbar: \(job.svg)")
    }
    guard
        let space = CGColorSpace(name: CGColorSpace.sRGB),
        let context = CGContext(
            data: nil, width: job.groesse, height: job.groesse, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )
    else {
        throw RenderError(description: "Zeichenfläche für \(job.groesse) Bildpunkte nicht anlegbar")
    }
    context.interpolationQuality = .high
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    image.draw(in: NSRect(x: 0, y: 0, width: job.groesse, height: job.groesse), from: .zero, operation: .copy, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
    let target = URL(fileURLWithPath: job.png)
    guard
        let result = context.makeImage(),
        let destination = CGImageDestinationCreateWithURL(target as CFURL, UTType.png.identifier as CFString, 1, nil)
    else {
        throw RenderError(description: "PNG nicht anlegbar: \(job.png)")
    }
    CGImageDestinationAddImage(destination, result, nil)
    guard CGImageDestinationFinalize(destination) else {
        throw RenderError(description: "PNG nicht schreibbar: \(job.png)")
    }
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("Aufruf: swift svg_rendern.swift <auftraege.json>\n".utf8))
    exit(2)
}
do {
    let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
    for job in try JSONDecoder().decode([Job].self, from: data) {
        try render(job)
    }
} catch {
    FileHandle.standardError.write(Data("Fehler: \(error)\n".utf8))
    exit(1)
}
