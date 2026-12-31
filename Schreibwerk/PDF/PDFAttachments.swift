//
//  PDFAttachments.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//  Geändert: 25.12.2026 (v0.6.1: unzulässiger Name gilt wie ein fehlender Anhang, SW-75)
//
//  Zweck: PDF-Dateien, deren Seiten den Hintergrund von Notizseiten bilden
//  („PDF als Seiten“). Jede Datei wird einmal als Datei auf das Gerät
//  geholt und von dort geöffnet; Blatt, Vorschaubilder, Texterkennung und
//  Export benutzen dasselbe `PDFDocument`. Vorher las jedes Blättern die
//  ganze Datei neu, und die Texterkennung hielt je Seite eine Kopie im
//  Speicher.
//
//  Anhänge werden nach dem Anlegen nie geändert; ihr Name ist eine Kennung.
//  Eine Kopie auf dem Gerät gilt deshalb ohne Rückfrage bei der Ablage.
//
//  Abgrenzung: Dokumentart „PDF“ → `PDFFiles`, `PDFSource`.
//
//  Abhängigkeiten: PDFKit, SchreibwerkKern, PDFFiles.
//

import PDFKit
import SchreibwerkKern

/// Geöffnete PDF-Anhänge; alle Zugriffe laufen auf dem Hauptthread.
final class PDFAttachments {
    /// Gemeinsame Anhänge der App.
    static let shared = PDFAttachments()
    /// Zahl der Dateien, die gleichzeitig geöffnet bleiben.
    static let limit = 2

    /// Geöffnete Dateien; die zuletzt gebrauchte steht hinten.
    private var open: [(id: UUID, document: PDFDocument)] = []
    /// Laufendes Holen je Datei, damit zwei Anfragen nicht zweimal laden.
    private var loading: [UUID: Task<PDFDocument?, Error>] = [:]
    /// Zahl der Male, die eine Datei geöffnet wurde (für Tests).
    private(set) var openings = 0

    /// Liefert einen PDF-Anhang als geöffnete Datei.
    ///
    /// - Parameters:
    ///   - name: Dateiname im Anhangsordner („<Kennung>.pdf“).
    ///   - noteID: Kennung der Notiz.
    ///   - service: Zugriff auf die Ablage.
    /// - Returns: geöffnete Datei; `nil`, wenn der Anhang fehlt oder kein lesbares PDF ist.
    /// - Throws: `StorageError.notLoaded`, wenn er noch nicht geladen ist.
    func document(_ name: String, noteID: UUID, service: LibraryService) async throws -> PDFDocument? {
        // Ein Name, der kein einfacher Dateiname ist, gilt wie ein fehlender Anhang (SW-75).
        guard let checked = AttachmentName(name), let id = UUID(uuidString: (name as NSString).deletingPathExtension) else {
            return nil
        }
        if let index = open.firstIndex(where: { $0.id == id }) {
            let found = open.remove(at: index)
            open.append(found)
            return found.document
        }
        if let running = loading[id] {
            return try await running.value
        }
        let task = Task { () throws -> PDFDocument? in
            defer { loading[id] = nil }
            let files = PDFFiles(service: service)
            var local = files.cache.existing(id, size: nil)
            if local == nil {
                let part = try files.cache.partial()
                do {
                    try await service.transfer { try $0.files.fetch($0.paths.attachment(checked, noteID), to: part) }
                    local = try files.cache.adopt(part, as: id)
                } catch StorageError.notFound {
                    return nil
                }
            }
            guard let local, let document = PDFDocument(url: local) else {
                return nil
            }
            keep(document, as: id)
            return document
        }
        loading[id] = task
        return try await task.value
    }

    /// Merkt eine geöffnete Datei; die am längsten nicht gebrauchte geht zuerst.
    ///
    /// - Parameters:
    ///   - document: geöffnete Datei.
    ///   - id: Kennung des Anhangs.
    private func keep(_ document: PDFDocument, as id: UUID) {
        openings += 1
        open.append((id, document))
        if open.count > Self.limit {
            open.removeFirst()
        }
    }

    /// Schließt alle Dateien (die Notiz ist geschlossen); die Kopien auf dem Gerät bleiben.
    func closeAll() {
        open = []
    }
}
