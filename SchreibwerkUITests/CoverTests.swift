//
//  CoverTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//
//  Zweck: Oberflächentest zum Einbandbild eines Notizbuchs (SW-28) – im
//  Formular „Bild wählen“ (Fotos oder Dateien) und „Bild entfernen“; die
//  Datei `einband.jpg` liegt danach im Ordner der Notiz.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Hilfen), DialogSupport.
//

import XCTest

extension SchreibwerkUITests {
    /// `true`, wenn im Ordner des einzigen Notizbuchs der Testablage ein Einbandbild liegt.
    private var hasCoverFile: Bool {
        guard let folder = try? noteFolders().first else {
            return false
        }
        return FileManager.default.fileExists(atPath: folder.appendingPathComponent("einband.jpg").path)
    }

    /// Öffnet im Formular das Menü „Bild wählen“ und tippt einen Eintrag.
    ///
    /// - Parameter entry: Kennung des Eintrags.
    private func chooseCoverSource(_ entry: String) {
        tap(app.buttons["note.form.cover.choose"])
        tap(app.buttons[entry])
    }

    /// SW-28: Einbandbild wählen (Fotos abbrechen, Dateien abbrechen und wählen), entfernen, sichern; beim Bearbeiten zeigen und entfernen.
    func testCoverImage() throws {
        try writeSampleImage(named: "Schreibwerk-Einband")
        try Data("kein Bild".utf8).write(to: try localFilesRoot().appendingPathComponent("Schreibwerk-Kaputt.png"))
        XCTAssertTrue(app.staticTexts["Noch keine Notizen"].waitForExistence(timeout: 20))
        tap(app.buttons["note.add"])
        tap(app.buttons["note.add.notebook"])
        let field = app.textFields["note.form.title"]
        tap(field)
        field.typeText("Bilderbuch\n")
        let preview = element("note.form.cover.preview")
        let remove = app.buttons["note.form.cover.remove"]
        XCTAssertFalse(remove.exists, "Ohne Bild gibt es „Bild entfernen“ nicht")

        // Mit dem Ende der Eingabe verschwindet die Tastatur, und das Blatt rückt an seinen Platz: erst dann wird getippt.
        let chooser = app.buttons["note.form.cover.choose"]
        var lastFrame = CGRect.null
        XCTAssertTrue(waitUntil(timeout: 10) {
            let frame = chooser.frame
            defer { lastFrame = frame }
            return frame == lastFrame && !self.app.keyboards.firstMatch.exists
        }, "Das Formular kommt nicht zur Ruhe")

        // Menü „Bild wählen“: ohne Auswahl schließen.
        tap(chooser)
        XCTAssertTrue(app.buttons["note.form.cover.photo"].waitForExistence(timeout: 8))
        dismissWithoutChoice(app.buttons["note.form.cover.photo"])

        // „Foto“: Die Bildauswahl öffnet sich; „Abbrechen“ wählt nichts.
        chooseCoverSource("note.form.cover.photo")
        let cancelPhotos = app.buttons[SystemNames.photosCancel]
        XCTAssertTrue(cancelPhotos.waitForExistence(timeout: 30), "Die Bildauswahl erscheint nicht")
        cancelPhotos.tap()
        XCTAssertTrue(cancelPhotos.waitForNonExistence(timeout: 10), "„Abbrechen“ schließt die Bildauswahl")
        XCTAssertFalse(preview.exists, "Ohne Auswahl gibt es kein Einbandbild")

        // „Bild aus Dateien“: abbrechen; eine Datei, die kein Bild ist; dann ein Bild.
        chooseCoverSource("note.form.cover.file")
        cancelFilePicker()
        XCTAssertFalse(preview.exists)
        chooseCoverSource("note.form.cover.file")
        tapLocalFile("Schreibwerk-Kaputt")
        // Der Hinweis nennt seinen Knopf zweimal (Knopf und Fläche darum): Gemeint ist der erste Treffer.
        let errorOK = app.buttons["note.form.cover.error.ok"].firstMatch
        XCTAssertTrue(errorOK.waitForExistence(timeout: 20), "Eine Datei, die kein Bild ist, führt zu einem Hinweis")
        tapInAlert(errorOK)
        XCTAssertTrue(errorOK.waitForNonExistence(timeout: 8), "„OK“ schließt den Hinweis")
        XCTAssertFalse(preview.exists)
        chooseCoverSource("note.form.cover.file")
        tapLocalFile("Schreibwerk-Einband")
        XCTAssertTrue(preview.waitForExistence(timeout: 20), "Das Formular zeigt den Einband mit dem gewählten Bild")
        shot("103-Einbandbild-im-Formular")

        // „Bild entfernen“ nimmt die Wahl zurück; danach erneut wählen und sichern.
        tap(remove)
        XCTAssertTrue(preview.waitForNonExistence(timeout: 8), "„Bild entfernen“ nimmt das Bild vom Einband")
        chooseCoverSource("note.form.cover.file")
        tapLocalFile("Schreibwerk-Einband")
        XCTAssertTrue(preview.waitForExistence(timeout: 20))
        saveForm()
        let card = app.buttons["note.Bilderbuch"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertTrue(waitUntil(timeout: 10) { self.hasCoverFile }, "Das Einbandbild liegt als „einband.jpg“ im Ordner der Notiz")
        shot("104-Einbandbild-in-der-Bibliothek")

        // Bearbeiten: Das Formular zeigt das vorhandene Bild; „Abbrechen“ lässt es stehen, „Bild entfernen“ und „Sichern“ löschen die Datei.
        choose("Bearbeiten", for: card)
        XCTAssertTrue(preview.waitForExistence(timeout: 10), "Das Formular zeigt das vorhandene Einbandbild")
        tap(remove)
        tap(app.buttons["form.cancel"])
        XCTAssertTrue(hasCoverFile, "„Abbrechen“ ändert das Einbandbild nicht")
        choose("Bearbeiten", for: card)
        XCTAssertTrue(preview.waitForExistence(timeout: 10))
        tap(remove)
        saveForm()
        XCTAssertTrue(waitUntil(timeout: 10) { !self.hasCoverFile }, "Nach „Bild entfernen“ und „Sichern“ ist die Datei gelöscht")
    }
}
