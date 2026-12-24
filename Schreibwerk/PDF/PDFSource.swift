//
//  PDFSource.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//
//  Zweck: Eine geöffnete PDF-Datei. Je Datei gibt es genau ein
//  `PDFDocument`, das für Seitenbilder, Ausschnitte, Miniaturen und Suche
//  wiederverwendet wird; alle Zugriffe laufen nacheinander und abseits des
//  Hauptthreads. Geöffnet wird von einer Adresse, nie aus Daten im Speicher.
//
//  Abgrenzung: PDF-Seiten als Hintergrund einer Notiz → `PDFSupport`.
//
//  Abhängigkeiten: PDFKit, UIKit, SchreibwerkKern, PDFSupport.
//

import PDFKit
import SchreibwerkKern
import UIKit

/// Geöffnete PDF-Datei.
actor PDFSource {
    /// Höchstzahl der Bildpunkte eines gezeichneten Bilds (etwa 48 MB im Speicher).
    static let pixelLimit: CGFloat = 12_000_000

    /// Zahl der Seiten.
    nonisolated let pageCount: Int
    /// Das eine Dokument dieser Datei.
    private let document: PDFDocument
    /// Wörter der schon durchsuchten Seiten mit ihrer Lage.
    private var words: [Int: [RecognizedLine]] = [:]

    /// Öffnet eine Datei auf dem Gerät.
    ///
    /// - Parameter url: Datei.
    /// - Throws: `PDFProblem`, wenn sie leer, beschädigt oder mit einem Kennwort geschützt ist.
    init(url: URL) throws {
        guard let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, size > 0 else {
            throw PDFProblem.empty
        }
        guard let document = PDFDocument(url: url) else {
            throw PDFProblem.damaged
        }
        guard !document.isLocked else {
            throw PDFProblem.locked
        }
        guard document.pageCount > 0 else {
            throw PDFProblem.empty
        }
        self.document = document
        pageCount = document.pageCount
    }

    /// Größe einer Seite, wie sie zu sehen ist (gedrehte Seiten mit vertauschten Seiten).
    ///
    /// - Parameter index: Position ab 0.
    /// - Returns: Größe in Punkt; A4, wenn die Seite fehlt oder keine brauchbare Größe nennt.
    func pageSize(_ index: Int) -> CGSize {
        guard let page = document.page(at: index) else {
            return PaperFormat.a4Portrait.size
        }
        return PDFSupport.shownSize(of: page) ?? PaperFormat.a4Portrait.size
    }

    /// Bild einer Seite oder eines Ausschnitts auf weißem Grund.
    ///
    /// - Parameters:
    ///   - index: Position ab 0.
    ///   - scale: Bildpunkte je Punkt; bei sehr großen Bildern weniger.
    ///   - region: Ausschnitt in Punkt, Ursprung oben links; `nil` = ganze Seite.
    /// - Returns: Bild; `nil`, wenn die Seite fehlt oder die Aufgabe abgebrochen ist.
    func image(_ index: Int, scale: CGFloat, region: CGRect? = nil) -> UIImage? {
        guard !Task.isCancelled, let page = document.page(at: index) else {
            return nil
        }
        let area = region ?? CGRect(origin: .zero, size: pageSize(index))
        guard area.width > 0, area.height > 0 else {
            return nil
        }
        return autoreleasepool {
            PDFSupport.image(of: page, area: area, scale: min(scale, (Self.pixelLimit / (area.width * area.height)).squareRoot()))
        }
    }

    /// Vorschaubild der ersten Seite.
    ///
    /// - Parameter longestSide: längste Seite in Bildpunkten.
    /// - Returns: JPEG-Daten.
    func preview(longestSide: CGFloat) -> Data? {
        let size = pageSize(0)
        return image(0, scale: longestSide / max(size.width, size.height))?.jpegData(compressionQuality: 0.8)
    }

    /// Wörter einer Seite mit ihrer Lage; jede Seite wird nur einmal gelesen.
    ///
    /// - Parameter index: Position ab 0.
    /// - Returns: Zeilen mit Wörtern; leer ohne Text (eingescannte Seiten).
    func lines(_ index: Int) -> [RecognizedLine] {
        if let known = words[index] {
            return known
        }
        guard let page = document.page(at: index) else {
            return []
        }
        let found = autoreleasepool { PDFSupport.lines(of: page, pageSize: pageSize(index)) }
        words[index] = found
        return found
    }

    /// Fundstellen einer Seite.
    ///
    /// - Parameters:
    ///   - terms: vereinheitlichte Suchwörter.
    ///   - index: Position ab 0.
    /// - Returns: Fundstellen in Lesereihenfolge.
    func marks(for terms: [String], on index: Int) -> [SearchMark] {
        NoteSearch.ordered(NoteSearch.marks(for: terms, in: RecognizedLayout(drawing: nil, lines: lines(index))))
    }

    /// Zählt die Fundstellen über alle Seiten.
    ///
    /// - Parameter terms: vereinheitlichte Suchwörter.
    /// - Returns: Zahl je Seite; `nil`, wenn die Aufgabe abgebrochen ist. Kommt nicht jedes Suchwort in der Datei vor, ist sie kein Treffer.
    func matches(for terms: [String]) async -> (pages: [PageMatches], isHit: Bool)? {
        var pages: [PageMatches] = [], missing = Set(terms)
        for index in 0..<pageCount {
            guard !Task.isCancelled else {
                return nil
            }
            let text = lines(index).map { $0.words.map(\.text).joined(separator: " ") }.joined(separator: "\n")
            let plain = NoteSearch.normalize(text)
            missing = missing.filter { !plain.contains($0) }
            pages.append(PageMatches(pageID: PDFPageID.id(index), count: marks(for: terms, on: index).count))
            // Zwischen den Seiten kommen Bilder der gezeigten Seite an die Reihe.
            await Task.yield()
        }
        let isHit = missing.isEmpty && !terms.isEmpty
        return (isHit ? pages : pages.map { PageMatches(pageID: $0.pageID, count: 0) }, isHit)
    }
}
