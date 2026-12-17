//
//  PreviewState.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 15.12.2026 (v0.2.2)
//  Geändert: 17.12.2026 (v0.3.2: unterscheidet fehlendes von noch nicht geladenem Vorschaubild)
//
//  Zweck: Sagt, wann das Vorschaubild einer Seite neu gezeichnet werden
//  muss, und schreibt Vorschaubilder so, dass diese Regel auf jedem Gerät
//  zur Ruhe kommt.
//
//  Regel: Ein Vorschaubild ist veraltet, wenn es fehlt oder älter ist als
//  eine der Dateien, die es zeigt – Beschreibung der Seite (`seite.json`),
//  Handschrift (`zeichnung.data`), Aufträge (`Auftraege/<UUID>.json`).
//  Verglichen werden die Änderungszeitpunkte der Dateien, so wie sie auf
//  diesem Gerät liegen. Damit zeichnet jedes Gerät nach, was ihm fehlt –
//  auch ein iPhone, das die Seite nie geöffnet hat – und nichts, was
//  aktuell ist.
//
//  Damit zwei Geräte sich nicht gegenseitig zum Neuzeichnen bringen, ist
//  ein geschriebenes Vorschaubild nie älter als die Seite: Liegt deren
//  Änderungszeitpunkt in der Zukunft (vorgehende Uhr des anderen Geräts),
//  bekommt das Vorschaubild denselben Zeitpunkt.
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
        guard parts.count == 2, parts[0] == StoragePaths.assignmentsDirectory, parts[1].hasSuffix(".json") else {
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

    /// Prüft, ob das Vorschaubild einer Seite neu gezeichnet werden muss.
    ///
    /// - Parameter stamps: Stände der Dateien im Ordner der Seite, benannt relativ zum Ordner.
    /// - Returns: `true`, wenn die Seite vorhanden ist und ihr Vorschaubild fehlt oder älter ist als die Seite.
    public static func needsPreview(_ stamps: [String: FileStamp]) -> Bool {
        guard stamps[StoragePaths.pageFile] != nil, let newest = newestSource(stamps) else {
            return false
        }
        guard let preview = stamps[StoragePaths.previewFile] else {
            return true
        }
        return preview.modified < newest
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
        return PreviewState.needsPreview(try files.stamps(under: paths.page(noteID, pageID)))
    }

    /// Vorauswahl ohne Auffrischen: ob das Vorschaubild einer Seite nach dem Stand am Gerät fehlt oder veraltet ist.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: `true`, wenn die Seite am Gerät liegt und ihr Vorschaubild dort fehlt oder älter ist.
    func mayNeedPreview(noteID: UUID, pageID: UUID) -> Bool {
        PreviewState.needsPreview(files.localStamps(under: paths.page(noteID, pageID)))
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
