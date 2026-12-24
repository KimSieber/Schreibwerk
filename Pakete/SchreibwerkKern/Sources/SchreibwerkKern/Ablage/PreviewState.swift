//
//  PreviewState.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.2)
//  Geändert: 17.12.2026 (v0.3.2: unterscheidet fehlendes von noch nicht geladenem Vorschaubild;
//  v0.3.3: Vermerk des gezeichneten Stands statt Vergleich der Zeiten, SW-27)
//
//  Zweck: Sagt, wann das Vorschaubild einer Seite neu gezeichnet werden
//  muss, und schreibt Vorschaubilder so, dass diese Regel auf jedem Gerät
//  zur Ruhe kommt.
//
//  Regel (seit 0.3.3): Ein Vorschaubild ist veraltet, wenn es fehlt oder
//  wenn die Dateien, die es zeigt – Beschreibung der Seite (`seite.json`),
//  Handschrift (`zeichnung.data`), Aufträge (`Auftraege/<UUID>.json`) –
//  nicht mehr den Stand haben, aus dem dieses Gerät das Bild zuletzt
//  gezeichnet hat (Änderungszeit und Größe je Datei, vermerkt im
//  `PreviewLedger`). Hat das Gerät die Seite noch nie gezeichnet, zeichnet
//  es sie einmal. Ein Vorschaubild, das ein anderes Gerät liefert, wird
//  bei unverändertem Stand der Seite übernommen und nicht neu gezeichnet –
//  so bringen sich zwei Geräte nicht gegenseitig zum Zeichnen.
//
//  Vorher (0.2.2 bis 0.3.2) wurden nur Änderungszeiten verglichen. Das
//  ließ ein leeres Vorschaubild für immer stehen, wenn die Handschrift
//  eines anderen Geräts erst nach dem Zeichnen und mit ihrer älteren
//  Änderungszeit ankam (SW-27). Ohne Vermerk – im Kern allein, in Tests –
//  gilt weiter der Vergleich der Zeiten.
//
//  Ein geschriebenes Vorschaubild ist außerdem nie älter als die Seite:
//  Liegt deren Änderungszeitpunkt in der Zukunft (vorgehende Uhr des
//  anderen Geräts), bekommt das Vorschaubild denselben Zeitpunkt. Das
//  hält ältere Versionen der App ruhig, die noch Zeiten vergleichen.
//
//  Abgrenzung: Das Zeichnen selbst geschieht in der App (PreviewRefresher);
//  der Kern kennt keine Bilder.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Regel für den Stand von Vorschaubildern.
public enum PreviewState {
    /// Prüft, ob eine Datei des Seitenordners in das Vorschaubild eingeht.
    ///
    /// - Parameter name: Pfad relativ zum Ordner der Seite.
    /// - Returns: `true` für Beschreibung, Handschrift und die Dateien der Aufträge.
    static func isSource(_ name: String) -> Bool {
        if name == StoragePaths.pageFile || name == StoragePaths.drawingFile {
            return true
        }
        let parts = name.split(separator: "/")
        // Notizzettel: Lage, Farbe und Handschrift; erkannter Text ändert am Bild nichts.
        if parts.count == 2, parts[0] == StoragePaths.slipsDirectory {
            return [".json", StoragePaths.nodeInkSuffix].contains { parts[1].hasSuffix($0) } && UUID(uuidString: String(parts[1].dropLast(5))) != nil
        }
        guard parts.count == 2, parts[0] == StoragePaths.assignmentsDirectory || parts[0] == StoragePaths.shapesDirectory, parts[1].hasSuffix(".json") else {
            return false
        }
        return UUID(uuidString: String(parts[1].dropLast(5))) != nil
    }

    /// Jüngster Änderungszeitpunkt der Dateien, die das Vorschaubild zeigt.
    ///
    /// - Parameter stamps: Stände der Dateien im Ordner der Seite, benannt relativ zum Ordner.
    /// - Returns: jüngster Zeitpunkt oder `nil`, wenn keine solche Datei vorliegt.
    public static func newestSource(_ stamps: [String: FileStamp]) -> Date? {
        stamps.filter { isSource($0.key) }.map(\.value.modified).max()
    }

    /// Stände der Dateien, die das Vorschaubild zeigt.
    ///
    /// - Parameter stamps: Stände der Dateien im Ordner der Seite, benannt relativ zum Ordner.
    /// - Returns: nur Beschreibung, Handschrift und Aufträge.
    public static func sources(_ stamps: [String: FileStamp]) -> [String: FileStamp] {
        stamps.filter { isSource($0.key) }
    }

    /// Prüft, ob das Vorschaubild einer Seite neu gezeichnet werden muss.
    ///
    /// - Parameters:
    ///   - stamps: Stände der Dateien im Ordner der Seite, benannt relativ zum Ordner.
    ///   - ledger: `true`, wenn das Gerät vermerkt, aus welchem Stand es zeichnet; sonst werden Zeiten verglichen.
    ///   - drawnFrom: Stand, aus dem dieses Gerät das Bild zuletzt gezeichnet hat, oder `nil`.
    /// - Returns: `true`, wenn die Seite vorhanden ist und ihr Vorschaubild fehlt oder veraltet ist.
    public static func needsPreview(_ stamps: [String: FileStamp], ledger: Bool = false, drawnFrom: [String: FileStamp]? = nil) -> Bool {
        guard stamps[StoragePaths.pageFile] != nil, let newest = newestSource(stamps) else {
            return false
        }
        guard let preview = stamps[StoragePaths.previewFile] else {
            return true
        }
        guard ledger else {
            return preview.modified < newest
        }
        return drawnFrom != sources(stamps)
    }
}

extension LibraryStore {
    /// Prüft, ob das Vorschaubild einer Seite fehlt oder veraltet ist.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: `true`, wenn die Seite vorhanden ist und neu gezeichnet werden muss.
    /// - Throws: `StorageError.notLoaded`, wenn die Seite noch nicht geladen ist – dann wird nichts gezeichnet.
    public func needsPreview(noteID: UUID, pageID: UUID) throws -> Bool {
        let entries = try files.listing(of: paths.page(noteID, pageID)) ?? []
        guard !entries.contains(where: \.isPlaceholder) else {
            throw StorageError.notLoaded(pageID.uuidString)
        }
        let stamps = try files.stamps(under: paths.page(noteID, pageID))
        return PreviewState.needsPreview(
            stamps, ledger: previewLedger != nil, drawnFrom: previewLedger?.sources(noteID: noteID, pageID: pageID)
        )
    }

    /// Stand der Dateien, die das Vorschaubild einer Seite zeigt – zu lesen, bevor die Seite zum Zeichnen geladen wird.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Stände von Beschreibung, Handschrift und Aufträgen.
    /// - Throws: `StorageError.notLoaded`, wenn die Seite noch nicht vollständig geladen ist.
    public func previewSources(noteID: UUID, pageID: UUID) throws -> [String: FileStamp] {
        try refreshPage(noteID: noteID, pageID: pageID)
        return PreviewState.sources(try files.stamps(under: paths.page(noteID, pageID)))
    }

    /// Vorauswahl ohne Auffrischen: ob das Vorschaubild einer Seite nach dem Stand am Gerät fehlt oder veraltet ist.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: `true`, wenn die Seite am Gerät liegt und ihr Vorschaubild dort fehlt oder älter ist.
    func mayNeedPreview(noteID: UUID, pageID: UUID) -> Bool {
        PreviewState.needsPreview(
            files.localStamps(under: paths.page(noteID, pageID)),
            ledger: previewLedger != nil, drawnFrom: previewLedger?.sources(noteID: noteID, pageID: pageID)
        )
    }

    /// Seiten einer Notiz, deren Vorschaubild fehlt oder veraltet ist.
    ///
    /// Verarbeitung: Vorausgewählt wird nach dem Stand am Gerät, ohne jeden
    /// Seitenordner aufzufrischen; nur für die so gefundenen Seiten wird der
    /// Ordner aufgefrischt und genau geprüft. So kostet die Frage bei vielen
    /// Seiten wenig, und gezeichnet wird trotzdem nur auf gesichertem Stand.
    ///
    /// - Parameter note: Notiz.
    /// - Returns: Kennungen in der Reihenfolge der Seiten; noch nicht geladene Seiten sind nicht darunter.
    public func pagesNeedingPreview(of note: NoteMetadata) -> [UUID] {
        note.pageIDs.filter { mayNeedPreview(noteID: note.id, pageID: $0) && ((try? needsPreview(noteID: note.id, pageID: $0)) ?? false) }
    }
}
