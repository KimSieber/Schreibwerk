//
//  EditorInsertion.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026 (v0.1)
//  Geändert: 15.12.2026 (v0.2.1: Laden eines Bilds aus der Bildauswahl)
//
//  Zweck: Einfügen von Bildern und Dateien in die geöffnete Notiz.
//  Liest gewählte Dateien, legt Bilder als Anhang ab und setzt sie auf die
//  Seite, fügt PDF-Dateien als Seiten ein.
//
//  Abgrenzung: Die Auswahl (Fotomediathek, Dateien) gehört zur
//  NoteEditorView, das Ablegen zum NoteEditorModel.
//
//  Abhängigkeiten: Foundation, PhotosUI, SwiftUI, SchreibwerkKern,
//  NoteEditorModel, ToolboxStore, CanvasProxy.
//

import Foundation
import PhotosUI
import SchreibwerkKern
import SwiftUI

/// Fügt Bilder und Dateien in die geöffnete Notiz ein.
struct EditorInsertion {
    /// Art einer Datei, die eingefügt wird.
    enum FileKind {
        /// Bilddatei.
        case image
        /// PDF-Datei.
        case pdf
    }

    /// Zustand der geöffneten Notiz.
    let model: NoteEditorModel
    /// Zustand der Stiftleiste.
    let toolbox: ToolboxStore
    /// Zugang zur Zeichenfläche.
    let proxy: CanvasProxy

    /// Liest den Inhalt einer vom Nutzer gewählten Datei.
    ///
    /// Dateien aus der Dateiauswahl liegen außerhalb der App; der Zugriff
    /// wird für das Lesen geöffnet und danach wieder geschlossen.
    ///
    /// - Parameter url: gewählte Datei.
    /// - Returns: Inhalt oder `nil`, wenn die Datei nicht lesbar ist.
    static func read(_ url: URL) -> Data? {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer {
            if isScoped {
                url.stopAccessingSecurityScopedResource()
            }
        }
        // Eingeblendet statt eingelesen: Auch eine große PDF-Datei belegt so keinen Arbeitsspeicher (SW-64).
        return try? Data(contentsOf: url, options: .mappedIfSafe)
    }

    /// Legt Bilddaten als Anhang ab und fügt das Bild auf der Seite ein.
    ///
    /// Auf dem iPad wechselt die Stiftleiste dabei in den Modus
    /// „Textfelder und Bilder“, damit das Bild gleich verschoben werden kann.
    ///
    /// - Parameter data: Bilddaten.
    /// - Returns: `true`, wenn das Bild eingefügt wurde.
    @discardableResult
    func insertImage(_ data: Data) async -> Bool {
        guard let stored = await model.addImage(data) else {
            return false
        }
        toolbox.update { $0.select(.elements) }
        proxy.insertImage(stored.image, attachment: stored.name)
        return true
    }

    /// Lädt ein in der Bildauswahl gewähltes Bild und fügt es auf der gezeigten Seite ein.
    ///
    /// - Parameter item: Eintrag der Bildauswahl.
    /// - Returns: `true`, wenn das Bild eingefügt wurde; `false`, wenn es sich nicht laden ließ – dann steht die
    ///   Meldung im Zustand der Notiz (SW-78).
    @discardableResult
    func insertPhoto(_ item: PhotosPickerItem) async -> Bool {
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            model.errorMessage = PickedImage.photoFailureText
            return false
        }
        return await insertImage(data)
    }

    /// Übernimmt das Ergebnis der Dateiauswahl: fügt die Datei ein oder meldet, dass die Auswahl gescheitert ist.
    ///
    /// - Parameters:
    ///   - result: gewählte Datei oder der Fehler der Auswahl.
    ///   - kind: Bild oder PDF.
    func filePicked(_ result: Result<URL, Error>, as kind: FileKind) async {
        switch result {
        case .success(let url):
            await importFile(url, as: kind)
        case .failure(let error):
            if let text = PickedImage.fileFailureText(error) {
                model.errorMessage = text
            }
        }
    }

    /// Liest eine gewählte Datei und fügt sie als Bild oder als PDF-Seiten ein.
    ///
    /// Ist die Datei nicht lesbar, steht die Meldung im Zustand der Notiz.
    ///
    /// - Parameters:
    ///   - url: gewählte Datei.
    ///   - kind: Bild oder PDF.
    func importFile(_ url: URL, as kind: FileKind) async {
        guard let data = Self.read(url) else {
            model.errorMessage = ErrorText.message(for: StorageError.unreadable(url.lastPathComponent))
            return
        }
        switch kind {
        case .image:
            await insertImage(data)
        case .pdf:
            await model.importPDF(data)
        }
    }
}
