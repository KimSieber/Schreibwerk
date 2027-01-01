//
//  DialogSupport.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.1)
//  Geändert: 16.12.2026 (v0.2.5) – Dateiauswahl: Tipp auf den Speicherort
//  wird wiederholt, wenn die Auswahl des Systems ihn übergangen hat.
//  Geändert: 16.12.2026 (v0.3) – ebenso der Tipp auf „Mehr“ beim Abbrechen.
//  Geändert: 02.01.2027 (v0.7.1) – Farbauswahl des Systems: zweiter Tipp,
//  wenn ihr Dienst zu spät gestartet ist; Regler werden weit gezogen.
//
//  Zweck: Hilfen für die Oberflächentests der Dialoge – Schließen ohne
//  Auswahl, Wegwischen eines Blatts, Auswahlfelder, Schieberegler und der
//  Zugriff auf die Test-Ablage von außen, so wie ein anderes Gerät die
//  Dateien ändern würde.
//
//  Abgrenzung: Der Zugriff auf die Test-Ablage geht am Programm vorbei auf
//  das Dateisystem des Simulators; auf einem echten Gerät gibt es ihn nicht.
//
//  Abhängigkeiten: XCTest, SchreibwerkUITests (Grundhilfen).
//

import XCTest

extension SchreibwerkUITests {
    /// Schließt eine Rückfrage, ein Menü oder ein Popover, ohne etwas zu wählen: Tipp weit neben den Dialog.
    ///
    /// - Parameters:
    ///   - control: ein Bedienelement des Dialogs; es muss danach verschwunden sein.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func dismissWithoutChoice(_ control: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let entry = control.firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 8), "Dialog fehlt: \(entry)", file: file, line: line)
        Thread.sleep(forTimeInterval: 0.4)
        let window = app.windows.firstMatch
        let frame = entry.frame
        let screen = window.frame
        let far = CGVector(dx: frame.midX < screen.midX ? 0.93 : 0.07, dy: frame.midY < screen.midY ? 0.90 : 0.13)
        window.coordinate(withNormalizedOffset: far).tap()
        // Unter Last verschluckt das System einen Tipp, solange sich das Menü noch aufbaut; dann gilt der zweite.
        if !entry.waitForNonExistence(timeout: 3) {
            window.coordinate(withNormalizedOffset: far).tap()
        }
        XCTAssertTrue(entry.waitForNonExistence(timeout: 5), "Dialog schließt sich nicht: \(entry)", file: file, line: line)
    }

    /// Wischt ein Blatt nach unten weg (Schließen ohne Eingabe).
    ///
    /// - Parameter handle: Element am oberen Rand des Blatts, an dem gezogen wird.
    func swipeSheetAway(_ handle: XCUIElement) {
        XCTAssertTrue(handle.firstMatch.waitForExistence(timeout: 8), "Blatt fehlt: \(handle)")
        let start = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.99))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// Wählt in einem Auswahlfeld (Menü) einen Wert.
    ///
    /// - Parameters:
    ///   - value: Beschriftung des Werts.
    ///   - identifier: Kennung des Auswahlfelds.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func choosePickerValue(_ value: String, in identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        tap(element(identifier), file: file, line: line)
        tap(app.buttons[value], file: file, line: line)
    }

    /// Prüft, ob ein Auswahlfeld einen Wert zeigt.
    ///
    /// - Parameters:
    ///   - value: erwartete Beschriftung des Werts.
    ///   - identifier: Kennung des Auswahlfelds.
    /// - Returns: `true`, wenn das Feld oder ein Teil davon den Wert innerhalb von sechs Sekunden trägt.
    func pickerShows(_ value: String, in identifier: String) -> Bool {
        let field = element(identifier)
        let carrying = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", value, value)
        return waitUntil {
            guard field.exists else {
                return false
            }
            if field.label.contains(value) || ((field.value as? String) ?? "").contains(value) {
                return true
            }
            return field.descendants(matching: .any).matching(carrying).firstMatch.exists
        }
    }

    /// Stellt einen Schieberegler und prüft, dass sich sein Wert geändert hat.
    ///
    /// - Parameters:
    ///   - identifier: Kennung des Reglers.
    ///   - position: Zielstellung von 0 bis 1.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    /// - Returns: Wert des Reglers nach dem Stellen.
    @discardableResult
    func moveSlider(_ identifier: String, to position: CGFloat, file: StaticString = #filePath, line: UInt = #line) -> String {
        let slider = app.sliders[identifier]
        XCTAssertTrue(slider.waitForExistence(timeout: 8), "Regler fehlt: \(identifier)", file: file, line: line)
        let before = slider.value as? String ?? ""
        slider.adjust(toNormalizedSliderPosition: position)
        let after = slider.value as? String ?? ""
        XCTAssertNotEqual(before, after, "Regler \(identifier) ändert seinen Wert nicht", file: file, line: line)
        return after
    }

    /// Zielstellung für einen Regler, die weit von seinem Wert entfernt liegt.
    ///
    /// `adjust(toNormalizedSliderPosition:)` zieht den Griff. Liegt das Ziel nah am Wert, besteht der Zug im Simulator
    /// nur aus zwei oder drei Bewegungen; der Regler des Systems beginnt ihn dann, ändert aber nichts.
    ///
    /// - Parameter value: Wert des Reglers als Text, z. B. „60 %“.
    /// - Returns: 0,2 ab einem Wert von 50 %, sonst 0,8.
    func farSliderPosition(from value: String?) -> CGFloat {
        let percent = Int((value ?? "").filter(\.isNumber)) ?? 0
        return percent >= 50 ? 0.2 : 0.8
    }

    /// Öffnet die Farbauswahl des Systems über das Farbfeld einer Zeile und wartet, bis sie steht.
    ///
    /// Die Farbauswahl ist ein eigener Dienst des Systems. Braucht er nach seinem ersten Start länger als drei
    /// Sekunden, verwirft das System die Anzeige ohne Meldung (Entwicklungsdokumentation 0.7.1, „Beim Prüfen
    /// gefunden“); der Dienst läuft danach, ein zweiter Tipp öffnet die Farbauswahl.
    ///
    /// - Parameters:
    ///   - row: Zeile mit dem Farbfeld am rechten Rand.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    /// - Returns: gelbes Feld der Farbauswahl.
    func openSystemColorPicker(from row: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let well = row.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5))
        let color = app.otherElements[SystemNames.paletteYellow]
        well.tap()
        if !color.waitForExistence(timeout: 8) {
            well.tap()
        }
        XCTAssertTrue(color.waitForExistence(timeout: 15), "Die Farbauswahl erscheint nicht", file: file, line: line)
        return color
    }

    /// Ordner der Test-Ablage der App, vom Testprozess aus gesehen.
    ///
    /// Im Simulator liegen die Datenordner aller Apps nebeneinander; gesucht wird der Ordner
    /// „SchreibwerkUITest“ mit der Kennungsdatei der Ablage, bei mehreren der zuletzt geänderte.
    ///
    /// - Returns: Wurzelordner der Test-Ablage.
    /// - Throws: `XCTSkip`, wenn der Ordner nicht erreichbar ist (echtes Gerät).
    func storageRoot() throws -> URL {
        let files = FileManager.default
        let containers = files.temporaryDirectory.deletingLastPathComponent().deletingLastPathComponent()
        let names = (try? files.contentsOfDirectory(atPath: containers.path)) ?? []
        var found: (url: URL, date: Date)?
        for name in names {
            let root = containers.appendingPathComponent(name).appendingPathComponent("tmp/SchreibwerkUITest", isDirectory: true)
            let marker = root.appendingPathComponent("schreibwerk.json")
            guard let attributes = try? files.attributesOfItem(atPath: marker.path),
                  let date = attributes[.modificationDate] as? Date else {
                continue
            }
            if found == nil || date > found!.date {
                found = (root, date)
            }
        }
        guard let found else {
            throw XCTSkip("Die Test-Ablage ist vom Testprozess aus nicht erreichbar")
        }
        return found.url
    }

    /// Ordner der Notizen in der Test-Ablage, sortiert nach Namen.
    ///
    /// - Returns: Ordner je Notiz.
    /// - Throws: `XCTSkip`, wenn die Test-Ablage nicht erreichbar ist.
    func noteFolders() throws -> [URL] {
        let notes = try storageRoot().appendingPathComponent("Notizen", isDirectory: true)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: notes.path)) ?? []
        return names.filter { UUID(uuidString: $0) != nil }.sorted().map { notes.appendingPathComponent($0, isDirectory: true) }
    }

    /// Ändert die Beschreibung einer Notiz in der Test-Ablage, so wie ein anderes Gerät es täte.
    ///
    /// - Parameters:
    ///   - folder: Ordner der Notiz.
    ///   - change: Änderung an den Feldern der Beschreibung.
    /// - Throws: Fehler beim Lesen oder Schreiben.
    func rewriteNote(in folder: URL, _ change: (inout [String: Any]) -> Void) throws {
        let url = folder.appendingPathComponent("notiz.json")
        var fields = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        change(&fields)
        try JSONSerialization.data(withJSONObject: fields, options: [.prettyPrinted, .sortedKeys]).write(to: url, options: .atomic)
    }

    /// Ordner „Auf meinem iPad“ bzw. „Auf meinem iPhone“ der Dateien-App im Simulator, vom Testprozess aus gesehen.
    ///
    /// - Returns: Ordner des lokalen Speicherorts.
    /// - Throws: `XCTSkip`, wenn der Ordner nicht erreichbar ist (echtes Gerät).
    func localFilesRoot() throws -> URL {
        let files = FileManager.default
        var containers = files.temporaryDirectory
        for _ in 0 ..< 4 {
            containers.deleteLastPathComponent()
        }
        let groups = containers.appendingPathComponent("Shared/AppGroup", isDirectory: true)
        for name in (try? files.contentsOfDirectory(atPath: groups.path)) ?? [] {
            let group = groups.appendingPathComponent(name, isDirectory: true)
            let metadata = group.appendingPathComponent(".com.apple.mobile_container_manager.metadata.plist")
            guard let fields = NSDictionary(contentsOf: metadata),
                  fields["MCMMetadataIdentifier"] as? String == "group.com.apple.FileProvider.LocalStorage" else {
                continue
            }
            let root = group.appendingPathComponent("File Provider Storage", isDirectory: true)
            try files.createDirectory(at: root, withIntermediateDirectories: true)
            return root
        }
        throw XCTSkip("Der lokale Speicherort der Dateien-App ist vom Testprozess aus nicht erreichbar")
    }

    /// Legt im lokalen Speicherort der Dateien-App eine kleine PDF-Datei mit einer Seite an.
    ///
    /// - Parameter name: Dateiname ohne Endung.
    /// - Returns: Adresse der Datei.
    /// - Throws: Fehler beim Schreiben; `XCTSkip` auf einem echten Gerät.
    @discardableResult
    func writeSamplePDF(named name: String) throws -> URL {
        let url = try localFilesRoot().appendingPathComponent(name + ".pdf")
        let bounds = CGRect(x: 0, y: 0, width: 300, height: 400)
        let data = UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
            context.beginPage()
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 40, y: 40, width: 220, height: 120))
        }
        try data.write(to: url, options: .atomic)
        return url
    }

    /// Legt im lokalen Speicherort der Dateien-App ein kleines Bild an.
    ///
    /// - Parameter name: Dateiname ohne Endung.
    /// - Returns: Adresse der Datei.
    /// - Throws: Fehler beim Schreiben; `XCTSkip` auf einem echten Gerät.
    @discardableResult
    func writeSampleImage(named name: String) throws -> URL {
        let url = try localFilesRoot().appendingPathComponent(name + ".png")
        let image = UIGraphicsImageRenderer(size: CGSize(width: 120, height: 80)).image { context in
            UIColor.systemOrange.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 120, height: 80))
        }
        try XCTUnwrap(image.pngData()).write(to: url, options: .atomic)
        return url
    }

    /// Bricht die offene Datei- oder Ordnerwahl des Systems ab.
    ///
    /// Auf dem iPhone steht „Abbrechen“ im Menü „Mehr“ der Auswahl, sobald sie in einem Unterordner
    /// öffnet (die Auswahl merkt sich den zuletzt gezeigten Ordner); dann führt der Weg über dieses Menü.
    ///
    /// - Parameters:
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func cancelFilePicker(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(waitUntil(timeout: 30) { isFilePickerOpen }, "Die Dateiauswahl erscheint nicht", file: file, line: line)
        // Liegt die Auswahl über einem Formular, gibt es zwei „Abbrechen“: Gemeint ist das der Auswahl, nicht das des Formulars.
        let cancel = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Abbrechen", "form.cancel")).firstMatch
        let more = app.buttons[SystemNames.filePickerMore].firstMatch
        XCTAssertTrue(waitUntil(timeout: 8) { cancel.exists || more.exists }, "Die Leiste der Dateiauswahl fehlt", file: file, line: line)
        // Die Auswahl des Systems übergeht den Tipp auf „Mehr“ gelegentlich, solange sie noch einblendet;
        // dann wird er wiederholt.
        var attempts = 0
        while !cancel.exists, more.exists, attempts < 3 {
            more.tap()
            attempts += 1
            _ = cancel.waitForExistence(timeout: 4)
        }
        XCTAssertTrue(cancel.waitForExistence(timeout: 8), "„Abbrechen“ der Dateiauswahl fehlt", file: file, line: line)
        cancel.tap()
        XCTAssertTrue(waitUntil(timeout: 10) { !isFilePickerOpen }, "Die Dateiauswahl schließt sich nicht", file: file, line: line)
    }

    /// `true`, solange die Datei- oder Ordnerwahl des Systems offen ist.
    ///
    /// Die Liste der Dateien („File View“) fehlt, solange der gezeigte Ordner leer ist; deshalb zählen auch
    /// die Leisten der Auswahl (Titelleiste auf dem iPad, Reiter auf dem iPhone).
    var isFilePickerOpen: Bool {
        app.collectionViews[SystemNames.fileList].exists
            || app.navigationBars[SystemNames.filePickerBar].exists
            || app.tabBars[SystemNames.filePickerTabs].exists
    }

    /// Wartet, bis die Einstellungen einen Ablageort nennen.
    ///
    /// - Parameter name: erwartete Bezeichnung des Orts.
    /// - Returns: `true`, wenn die Zeile „Ort“ die Bezeichnung zeigt.
    func locationShows(_ name: String) -> Bool {
        let location = element("storage.location")
        return waitUntil(timeout: 10) { location.exists && location.label.contains(name) }
    }

    /// Zeigt in der offenen Datei- oder Ordnerwahl den lokalen Speicherort („Auf meinem iPad“ bzw. „Auf meinem iPhone“).
    ///
    /// Auf dem iPad steht der Speicherort in der Seitenleiste der Auswahl, auf dem iPhone unter „Durchsuchen“.
    ///
    /// - Parameters:
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func showLocalFilesInPicker(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(waitUntil(timeout: 30) { isFilePickerOpen }, "Die Dateiauswahl erscheint nicht", file: file, line: line)
        let named = NSPredicate(format: "identifier BEGINSWITH %@ OR label BEGINSWITH 'Auf meinem'", SystemNames.localStorageItem)
        let location = app.cells.matching(named).firstMatch
        if !location.waitForExistence(timeout: 4) {
            let browse = app.tabBars.buttons["Durchsuchen"]
            if browse.waitForExistence(timeout: 8) {
                browse.tap()
                if !location.waitForExistence(timeout: 4) {
                    browse.tap()
                }
            }
        }
        XCTAssertTrue(location.waitForExistence(timeout: 8), "Der lokale Speicherort fehlt in der Dateiauswahl", file: file, line: line)
        location.tap()
    }

    /// Tippt in der offenen Datei- oder Ordnerwahl einen Eintrag des lokalen Speicherorts an.
    ///
    /// - Parameters:
    ///   - name: Anfang des Namens der Datei oder des Ordners.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func tapLocalFile(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        showLocalFilesInPicker(file: file, line: line)
        let entry = app.cells.matching(NSPredicate(format: "identifier BEGINSWITH %@ OR label BEGINSWITH %@", name, name)).firstMatch
        if !entry.waitForExistence(timeout: 6) {
            // Die Auswahl des Systems übergeht den Tipp auf den Speicherort gelegentlich, solange sie noch einblendet.
            let named = NSPredicate(format: "identifier BEGINSWITH %@ OR label BEGINSWITH 'Auf meinem'", SystemNames.localStorageItem)
            let location = app.cells.matching(named).firstMatch
            if location.exists, location.isHittable {
                location.tap()
            }
        }
        XCTAssertTrue(entry.waitForExistence(timeout: 15), "„\(name)“ fehlt in der Dateiauswahl", file: file, line: line)
        entry.tap()
    }

    /// Wählt in der offenen Ordnerwahl einen Ordner des lokalen Speicherorts und bestätigt mit „Öffnen“.
    ///
    /// Die Auswahl wechselt erst in den Ordner; „Öffnen“ wirkt, sobald dessen Name in der Titelleiste steht.
    ///
    /// - Parameters:
    ///   - name: Name des Ordners.
    ///   - file: Datei des Aufrufers (für Fehlermeldungen).
    ///   - line: Zeile des Aufrufers.
    func openLocalFolder(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        tapLocalFile(name, file: file, line: line)
        let title = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ",")).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 15), "Die Auswahl zeigt den Ordner „\(name)“ nicht", file: file, line: line)
        Thread.sleep(forTimeInterval: 0.8)
        let open = app.buttons[SystemNames.filePickerOpen]
        XCTAssertTrue(open.waitForExistence(timeout: 8), "„Öffnen“ fehlt in der Ordnerwahl", file: file, line: line)
        open.tap()
        if !waitUntil(timeout: 5, { !isFilePickerOpen }), open.exists {
            open.tap()
        }
        XCTAssertTrue(waitUntil(timeout: 15) { !isFilePickerOpen }, "Die Ordnerwahl schließt sich nicht", file: file, line: line)
    }

    /// Zeitpunkt „jetzt“ in der Schreibweise der Ablage.
    ///
    /// - Returns: Datum nach ISO 8601.
    func storageTimestamp() -> String {
        ISO8601DateFormatter().string(from: Date())
    }
}
