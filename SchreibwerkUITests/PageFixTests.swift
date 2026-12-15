//
//  PageFixTests.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.2)
//
//  Zweck: Oberflächentests zu den Befunden aus dem Test von Version 0.2,
//  die die Seitenübersicht betreffen:
//  - SW-24: Löschen und die übrigen Einträge des Kontextmenüs wirken auf
//    die Seite, an der das Menü geöffnet wurde – nicht auf die gezeigte;
//    die Rückfrage nennt die Seite und ihre Miniatur ist markiert.
//  - SW-27: Fehlende Vorschaubilder zeichnet das Gerät selbst, auch für
//    Seiten, die es nie geändert hat (iPhone wie iPad).
//  Geprüft wird an der Ablage, welche Seite betroffen ist.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen), DialogSupport.
//

import XCTest

extension SchreibwerkUITests {
    /// Liest die Seitenreihenfolge einer Notiz aus der Test-Ablage.
    ///
    /// - Parameter folder: Ordner der Notiz.
    /// - Returns: Kennungen der Seiten in ihrer Reihenfolge; leer, solange die Datei fehlt.
    func storedPageIDs(in folder: URL) -> [String] {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("notiz.json")),
              let note = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }
        return note["pageIDs"] as? [String] ?? []
    }

    /// Vorschaubild einer Seite in der Test-Ablage.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite.
    ///   - folder: Ordner der Notiz.
    /// - Returns: Adresse der Datei `vorschau.jpg`.
    func previewFile(of pageID: String, in folder: URL) -> URL {
        folder.appendingPathComponent("Seiten/\(pageID)/vorschau.jpg")
    }

    /// Legt ein Notizbuch mit drei Seiten an und wartet, bis sie in der Ablage liegen.
    ///
    /// - Parameter title: Titel des Notizbuchs.
    /// - Returns: Ordner der Notiz und die Kennungen der drei Seiten; gezeigt wird Seite 3.
    /// - Throws: wenn die Notiz in der Test-Ablage nicht zu finden ist.
    func openNotebookWithThreePages(_ title: String) throws -> (folder: URL, pages: [String]) {
        _ = openNewNotebook(title)
        tap(app.buttons["page.add"])
        tap(app.buttons["page.add"])
        XCTAssertTrue(waitForValue("3 / 3", of: element("page.indicator")))
        let folder = try XCTUnwrap(try noteFolders().first)
        XCTAssertTrue(waitUntil(timeout: 8) { self.storedPageIDs(in: folder).count == 3 }, "Drei Seiten liegen in der Ablage")
        return (folder, storedPageIDs(in: folder))
    }

    /// Befund SW-24: Die Einträge des Kontextmenüs wirken auf die Seite, an der es geöffnet wurde.
    ///
    /// Gezeigt wird Seite 3, bedient wird Seite 1: Die Rückfrage nennt Seite 1, ihre Miniatur ist
    /// markiert, gelöscht wird Seite 1. Danach „Seite duplizieren“, „Nach hinten“, „Neue Seite
    /// dahinter“ und „Nach vorn“ an einer nicht gezeigten Seite.
    func testOverviewActsOnChosenPage() throws {
        let (folder, before) = try openNotebookWithThreePages("Auswahl")
        let indicator = element("page.indicator")
        tap(app.buttons["page.overview"])
        XCTAssertTrue(app.buttons["overview.page.3"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["overview.page.3"].isSelected, "Gezeigt wird Seite 3")

        choosePageMenu("Seite löschen", page: 1)
        let confirm = app.buttons["overview.delete.confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Seite 1 löschen?"].waitForExistence(timeout: 4), "Die Rückfrage nennt die Seite, die gelöscht wird")
        let marked = NSPredicate(format: "identifier BEGINSWITH 'overview.page.' AND value == 'Zum Löschen markiert'")
        if app.buttons["overview.page.1"].exists {
            XCTAssertEqual(app.buttons["overview.page.1"].value as? String, "Zum Löschen markiert", "Die Miniatur der Seite ist markiert")
            XCTAssertEqual(app.buttons.matching(marked).count, 1, "Nur die betroffene Miniatur ist markiert")
        }
        shot("17-Seite-loeschen-Rueckfrage")
        tap(confirm)
        XCTAssertTrue(waitUntil(timeout: 8) { self.storedPageIDs(in: folder) == Array(before.dropFirst()) }, "Gelöscht wird Seite 1, nicht die gezeigte")
        XCTAssertTrue(waitForValue("2 / 2", of: indicator), "Die gezeigte Seite bleibt die gezeigte")
        XCTAssertTrue(app.buttons["overview.page.3"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(marked).count, 0, "Nach dem Löschen ist nichts mehr markiert")

        // Übrige Einträge, jeweils an einer Seite, die nicht gezeigt wird.
        choosePageMenu("Seite duplizieren", page: 1)
        XCTAssertTrue(waitUntil(timeout: 8) { self.storedPageIDs(in: folder).count == 3 })
        var stored = storedPageIDs(in: folder)
        XCTAssertEqual([stored[0], stored[2]], [before[1], before[2]], "Die Kopie liegt hinter Seite 1")
        let copy = stored[1]
        XCTAssertTrue(waitForValue("2 / 3", of: indicator), "Die Kopie wird gezeigt")

        choosePageMenu("Nach hinten", page: 1)
        XCTAssertTrue(waitUntil(timeout: 8) { self.storedPageIDs(in: folder) == [copy, before[1], before[2]] }, "Seite 1 rückt eine Stelle zurück")
        XCTAssertTrue(waitForValue("1 / 3", of: indicator), "Die gezeigte Seite bleibt die gezeigte")

        choosePageMenu("Neue Seite dahinter", page: 3)
        XCTAssertTrue(waitUntil(timeout: 8) { self.storedPageIDs(in: folder).count == 4 })
        stored = storedPageIDs(in: folder)
        XCTAssertEqual(Array(stored.prefix(3)), [copy, before[1], before[2]], "Die neue Seite liegt hinter Seite 3")
        XCTAssertTrue(waitForValue("4 / 4", of: indicator))

        choosePageMenu("Nach vorn", page: 3)
        XCTAssertTrue(waitUntil(timeout: 8) { self.storedPageIDs(in: folder) == [copy, before[2], before[1], stored[3]] }, "Seite 3 rückt eine Stelle vor")
        XCTAssertTrue(waitForValue("4 / 4", of: indicator))
    }

    /// Befund SW-27: Fehlende Vorschaubilder entstehen auf dem Gerät selbst.
    ///
    /// Notizbuch mit drei Seiten, von denen keine je geändert wurde: Beim Einblenden der Übersicht
    /// bekommt jede ihr Vorschaubild. Danach fehlt das Vorschaubild der mittleren Seite (von außen
    /// gelöscht, so wie es ein Gerät vorfindet, das die Seite nie geöffnet hat); nach dem erneuten
    /// Öffnen ist es wieder da, die beiden anderen sind unberührt.
    func testMissingPreviewsAreDrawn() throws {
        let (folder, pages) = try openNotebookWithThreePages("Vorschau")
        let files = FileManager.default
        let previews = pages.map { previewFile(of: $0, in: folder) }
        tap(app.buttons["page.overview"])
        XCTAssertTrue(app.buttons["overview.page.3"].waitForExistence(timeout: 8))
        XCTAssertTrue(
            waitUntil(timeout: 15) { previews.allSatisfy { files.fileExists(atPath: $0.path) } },
            "Jede Seite bekommt ihr Vorschaubild, auch wenn sie nie geändert wurde"
        )
        shot("18-Vorschaubilder")
        leaveEditor()
        XCTAssertTrue(app.buttons["note.Vorschau"].waitForExistence(timeout: 8))

        let date: (URL) -> Date? = { (try? files.attributesOfItem(atPath: $0.path))?[.modificationDate] as? Date }
        let kept = [date(previews[0]), date(previews[2])]
        try files.removeItem(at: previews[1])
        tap(app.buttons["note.Vorschau"])
        XCTAssertTrue(element("editor.canvas").waitForExistence(timeout: 10))
        if !app.buttons["overview.page.2"].waitForExistence(timeout: 3) {
            tap(app.buttons["page.overview"])
        }
        XCTAssertTrue(app.buttons["overview.page.2"].waitForExistence(timeout: 8))
        XCTAssertTrue(waitUntil(timeout: 15) { files.fileExists(atPath: previews[1].path) }, "Das fehlende Vorschaubild wird nachgezeichnet")
        XCTAssertEqual([date(previews[0]), date(previews[2])], kept, "Aktuelle Vorschaubilder bleiben unberührt")
    }
}
