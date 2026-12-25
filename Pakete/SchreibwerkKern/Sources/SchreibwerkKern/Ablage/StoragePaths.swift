//
//  StoragePaths.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.4: Flächen – Whiteboards – als zusätzlicher Ordner)
//  Geändert: 15.12.2026 (v0.2.5: Knoten der Mindmap)
//  Geändert: 25.12.2026 (v0.6.1: Anhänge nur über den geprüften Namen `AttachmentName`, SW-75)
//
//  Zweck: Aufbau der Ablage – alle Ordner- und Dateinamen an einer Stelle.
//
//      <Ablage>/
//        schreibwerk.json                    Kennzeichnung mit Formatversion
//        Ordner/<Kennung>.json               Ordner der Bibliothek
//        Notizen/<Kennung>/
//          notiz.json                        Beschreibung der Notiz
//          Seiten/<Kennung>/
//            seite.json                      Beschreibung der Seite
//            zeichnung.data                  Handschrift (PencilKit)
//            text.txt                        erkannter Text (Suche)
//            rahmen.json                     Lage der erkannten Wörter (Fundstellen)
//            vorschau.jpg                    Vorschaubild
//            Auftraege/<Kennung>.json        ein Auftrag (siehe AssignmentStore)
//          Anhaenge/<Name>                   Bilder und PDF-Dateien
//      Flaechen/<Kennung>/                   eine Fläche (Whiteboard; seit 0.3)
//          flaeche.json                      Beschreibung (Titel, Farbe, Ordner, Hintergrund, belegter Bereich)
//          vorschau.jpg                      Vorschaubild des belegten Bereichs
//          Kacheln/<Spalte>_<Zeile>/         eine Kachel der Fläche
//            zeichnung.data                  Striche, deren erster Punkt in der Kachel liegt
//            kachel.json                     Rahmen und Anzahl der Striche
//            text.txt, rahmen.json           erkannter Text und Lage der Wörter
//          Elemente/<Kennung>.json           ein Textfeld oder Bild
//          Anhaenge/<Name>                   Bilder
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Pfade innerhalb einer Ablage.
public struct StoragePaths: Sendable {
    /// Name der Kennzeichnungsdatei.
    public static let markerName = "schreibwerk.json"
    /// Ordner mit allen Notizen.
    public static let notesDirectory = "Notizen"
    /// Ordner mit den Ordnern der Bibliothek.
    public static let foldersDirectory = "Ordner"
    /// Ordner mit den Seiten einer Notiz.
    public static let pagesDirectory = "Seiten"
    /// Ordner mit den Anhängen einer Notiz.
    public static let attachmentsDirectory = "Anhaenge"
    /// Kennwort der Fehlermeldung für einen Zugriff außerhalb des Ablageordners (`StorageError.invalid`).
    public static let outside = "Ablageordner"
    /// Beschreibung einer Notiz.
    public static let noteFile = "notiz.json"
    /// Beschreibung einer Seite.
    public static let pageFile = "seite.json"
    /// Handschrift einer Seite.
    public static let drawingFile = "zeichnung.data"
    /// Erkannter Text einer Seite.
    public static let textFile = "text.txt"
    /// Lage der erkannten Wörter einer Seite (seit 0.2; ältere Versionen übergehen die Datei).
    public static let layoutFile = "rahmen.json"
    /// Weitere Lesarten der Handschrift und der Vermerk, womit erkannt wurde (seit 0.6; ältere Versionen übergehen die Datei).
    public static let readingsFile = "lesarten.json"
    /// Vorschaubild einer Seite.
    public static let previewFile = "vorschau.jpg"
    /// Dateiname des Einbandbilds eines Notizbuchs (seit 0.4).
    public static let coverFile = "einband.jpg"
    /// Ordner mit allen Flächen (Whiteboards; seit 0.3 – ältere Versionen übergehen den Ordner).
    public static let boardsDirectory = "Flaechen"
    /// Beschreibung einer Fläche.
    public static let boardFile = "flaeche.json"
    /// Ordner mit allen PDF-Dokumenten (seit 0.6; ältere Versionen übergehen den Ordner).
    public static let documentsDirectory = "Dokumente"
    /// Beschreibung eines PDF-Dokuments.
    public static let documentFile = "dokument.json"
    /// PDF-Datei eines PDF-Dokuments; sie wird nach dem Hinzufügen nie geändert.
    public static let pdfFile = "datei.pdf"
    /// Ordner mit den Kacheln einer Fläche.
    public static let tilesDirectory = "Kacheln"
    /// Angaben zum Inhalt einer Kachel (Rahmen der Striche, Anzahl).
    public static let tileFile = "kachel.json"
    /// Ordner mit den Textfeldern und Bildern einer Fläche, eine Datei je Element.
    public static let elementsDirectory = "Elemente"
    /// Name des Ordners mit den Knoten einer Mindmap.
    public static let nodesDirectory = "Knoten"
    /// Endung der Datei eines Knotens.
    public static let nodeSuffix = ".json"
    /// Endung der Handschrift eines Knotens.
    public static let nodeInkSuffix = ".data"
    /// Endung des erkannten Texts zur Handschrift eines Knotens.
    public static let nodeTextSuffix = ".txt"
    /// Endung der Lesarten zur Handschrift eines Knotens (seit 0.6).
    public static let nodeReadingsSuffix = ".lesarten"
    /// Endung des Bilds eines Knotens (seit 0.4).
    public static let nodeImageSuffix = ".jpg"

    /// Wurzelordner der Ablage.
    public let root: URL

    /// Legt die Pfade zu einem Wurzelordner an.
    ///
    /// - Parameter root: Wurzelordner der Ablage.
    public init(root: URL) {
        self.root = root
    }

    /// Kennzeichnungsdatei der Ablage.
    public var marker: URL {
        root.appendingPathComponent(Self.markerName, isDirectory: false)
    }

    /// Ordner mit allen Notizen.
    public var notes: URL {
        root.appendingPathComponent(Self.notesDirectory, isDirectory: true)
    }

    /// Ordner mit den Ordnern der Bibliothek.
    public var folders: URL {
        root.appendingPathComponent(Self.foldersDirectory, isDirectory: true)
    }

    /// Beschreibungsdatei eines Ordners der Bibliothek.
    ///
    /// - Parameter id: Kennung des Ordners.
    /// - Returns: Pfad der Datei.
    public func folderFile(_ id: UUID) -> URL {
        folders.appendingPathComponent(id.uuidString + ".json", isDirectory: false)
    }

    /// Ordner einer Notiz.
    ///
    /// - Parameter id: Kennung der Notiz.
    /// - Returns: Pfad des Notizordners.
    public func note(_ id: UUID) -> URL {
        notes.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    /// Einbandbild eines Notizbuchs (seit 0.4).
    ///
    /// - Parameter id: Kennung der Notiz.
    /// - Returns: Pfad der Bilddatei im Ordner der Notiz.
    public func coverImage(_ id: UUID) -> URL {
        note(id).appendingPathComponent(Self.coverFile, isDirectory: false)
    }

    /// Beschreibungsdatei einer Notiz.
    ///
    /// - Parameter id: Kennung der Notiz.
    /// - Returns: Pfad der Datei.
    public func noteFile(_ id: UUID) -> URL {
        note(id).appendingPathComponent(Self.noteFile, isDirectory: false)
    }

    /// Ordner mit den Seiten einer Notiz.
    ///
    /// - Parameter noteID: Kennung der Notiz.
    /// - Returns: Pfad des Seitenordners.
    public func pages(_ noteID: UUID) -> URL {
        note(noteID).appendingPathComponent(Self.pagesDirectory, isDirectory: true)
    }

    /// Ordner einer Seite.
    ///
    /// - Parameters:
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Pfad des Ordners der Seite.
    public func page(_ noteID: UUID, _ pageID: UUID) -> URL {
        pages(noteID).appendingPathComponent(pageID.uuidString, isDirectory: true)
    }

    /// Datei innerhalb des Ordners einer Seite.
    ///
    /// - Parameters:
    ///   - name: Dateiname, z. B. `StoragePaths.pageFile`.
    ///   - noteID: Kennung der Notiz.
    ///   - pageID: Kennung der Seite.
    /// - Returns: Pfad der Datei.
    public func pageItem(_ name: String, _ noteID: UUID, _ pageID: UUID) -> URL {
        page(noteID, pageID).appendingPathComponent(name, isDirectory: false)
    }

    /// Ordner mit den Anhängen einer Notiz.
    ///
    /// - Parameter noteID: Kennung der Notiz.
    /// - Returns: Pfad des Anhangsordners.
    public func attachments(_ noteID: UUID) -> URL {
        note(noteID).appendingPathComponent(Self.attachmentsDirectory, isDirectory: true)
    }

    /// Anhang einer Notiz.
    ///
    /// - Parameters:
    ///   - name: geprüfter Dateiname des Anhangs – nie der Text aus `seite.json` selbst (SW-75).
    ///   - noteID: Kennung der Notiz.
    /// - Returns: Pfad der Datei im Anhangsordner.
    public func attachment(_ name: AttachmentName, _ noteID: UUID) -> URL {
        attachments(noteID).appendingPathComponent(name.value, isDirectory: false)
    }

    // MARK: - Dokumente nach Ordner

    /// Ordner mit allen Dokumenten einer Gruppe.
    ///
    /// - Parameter place: Gruppe.
    /// - Returns: Pfad des Ordners.
    public func directory(_ place: DocumentPlace) -> URL {
        root.appendingPathComponent(place.directoryName, isDirectory: true)
    }

    /// Ordner eines Dokuments.
    ///
    /// - Parameters:
    ///   - id: Kennung des Dokuments.
    ///   - place: Gruppe.
    /// - Returns: Pfad des Ordners.
    public func folder(_ id: UUID, in place: DocumentPlace) -> URL {
        directory(place).appendingPathComponent(id.uuidString, isDirectory: true)
    }

    /// Beschreibungsdatei eines Dokuments.
    ///
    /// - Parameters:
    ///   - id: Kennung des Dokuments.
    ///   - place: Gruppe.
    /// - Returns: Pfad der Datei.
    public func descriptionFile(_ id: UUID, in place: DocumentPlace) -> URL {
        folder(id, in: place).appendingPathComponent(place.fileName, isDirectory: false)
    }

    /// Datei im Ordner eines PDF-Dokuments.
    ///
    /// - Parameters:
    ///   - name: Dateiname, z. B. `StoragePaths.pdfFile`.
    ///   - id: Kennung des Dokuments.
    /// - Returns: Pfad der Datei.
    public func documentItem(_ name: String, _ id: UUID) -> URL {
        folder(id, in: .documents).appendingPathComponent(name, isDirectory: false)
    }

    // MARK: - Flächen

    /// Ordner mit allen Flächen.
    public var boards: URL {
        root.appendingPathComponent(Self.boardsDirectory, isDirectory: true)
    }

    /// Ordner einer Fläche.
    ///
    /// - Parameter id: Kennung der Fläche.
    /// - Returns: Pfad des Ordners.
    public func board(_ id: UUID) -> URL {
        boards.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    /// Beschreibungsdatei einer Fläche.
    ///
    /// - Parameter id: Kennung der Fläche.
    /// - Returns: Pfad der Datei.
    public func boardFile(_ id: UUID) -> URL {
        board(id).appendingPathComponent(Self.boardFile, isDirectory: false)
    }

    /// Datei unmittelbar im Ordner einer Fläche (Vorschaubild).
    ///
    /// - Parameters:
    ///   - name: Dateiname.
    ///   - id: Kennung der Fläche.
    /// - Returns: Pfad der Datei.
    public func boardItem(_ name: String, _ id: UUID) -> URL {
        board(id).appendingPathComponent(name, isDirectory: false)
    }

    /// Ordner mit den Kacheln einer Fläche.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Pfad des Ordners.
    public func tiles(_ boardID: UUID) -> URL {
        board(boardID).appendingPathComponent(Self.tilesDirectory, isDirectory: true)
    }

    /// Ordner einer Kachel.
    ///
    /// - Parameters:
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Returns: Pfad des Ordners.
    public func tile(_ boardID: UUID, _ tile: TileID) -> URL {
        tiles(boardID).appendingPathComponent(tile.name, isDirectory: true)
    }

    /// Datei im Ordner einer Kachel.
    ///
    /// - Parameters:
    ///   - name: Dateiname, z. B. `StoragePaths.drawingFile`.
    ///   - boardID: Kennung der Fläche.
    ///   - tile: Kachel.
    /// - Returns: Pfad der Datei.
    public func tileItem(_ name: String, _ boardID: UUID, _ tile: TileID) -> URL {
        self.tile(boardID, tile).appendingPathComponent(name, isDirectory: false)
    }

    /// Ordner mit den Textfeldern und Bildern einer Fläche.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Pfad des Ordners.
    public func boardElements(_ boardID: UUID) -> URL {
        board(boardID).appendingPathComponent(Self.elementsDirectory, isDirectory: true)
    }

    /// Datei eines Textfelds oder Bilds einer Fläche.
    ///
    /// - Parameters:
    ///   - elementID: Kennung des Elements.
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Pfad der Datei.
    public func boardElement(_ elementID: UUID, _ boardID: UUID) -> URL {
        boardElements(boardID).appendingPathComponent(elementID.uuidString + ".json", isDirectory: false)
    }

    /// Ordner mit den Knoten einer Mindmap.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Pfad des Ordners.
    public func mindNodes(_ boardID: UUID) -> URL {
        board(boardID).appendingPathComponent(Self.nodesDirectory, isDirectory: true)
    }

    /// Datei eines Knotens: seine Beschreibung, seine Handschrift oder deren erkannter Text.
    ///
    /// - Parameters:
    ///   - nodeID: Kennung des Knotens.
    ///   - suffix: Endung, z. B. `StoragePaths.nodeSuffix`.
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Pfad der Datei.
    public func mindNode(_ nodeID: UUID, _ suffix: String, _ boardID: UUID) -> URL {
        mindNodes(boardID).appendingPathComponent(nodeID.uuidString + suffix, isDirectory: false)
    }

    /// Ordner mit den Anhängen einer Fläche.
    ///
    /// - Parameter boardID: Kennung der Fläche.
    /// - Returns: Pfad des Ordners.
    public func boardAttachments(_ boardID: UUID) -> URL {
        board(boardID).appendingPathComponent(Self.attachmentsDirectory, isDirectory: true)
    }

    /// Anhang einer Fläche.
    ///
    /// - Parameters:
    ///   - name: geprüfter Dateiname des Anhangs – nie der Text aus der Beschreibung eines Elements selbst (SW-75).
    ///   - boardID: Kennung der Fläche.
    /// - Returns: Pfad der Datei im Anhangsordner.
    public func boardAttachment(_ name: AttachmentName, _ boardID: UUID) -> URL {
        boardAttachments(boardID).appendingPathComponent(name.value, isDirectory: false)
    }
}
