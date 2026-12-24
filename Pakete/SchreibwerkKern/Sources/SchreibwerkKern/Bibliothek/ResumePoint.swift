//
//  ResumePoint.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.2, SW-56)
//
//  Zweck: Merker, mit dem die App nach einem Neustart an derselben Stelle
//  fortsetzt. Das Gerät merkt sich in seinen eigenen Einstellungen, nicht
//  in der Ablage:
//  - `ResumePoint`: das geöffnete Dokument mit seiner Art, dazu Ausschnitt
//    des Blatts (`SheetViewport`) und Lage der Lupe (`ResumeLens`);
//  - `ResumeRule`: was beim Start damit geschieht – öffnen oder verwerfen;
//  - Schreibweise des gewählten Bereichs der Bibliothek.
//
//  Abgrenzung: Die gezeigte Seite je Notiz merkt `PageMemory`, den
//  Ausschnitt einer Fläche `BoardCamera`; Lesen und Schreiben der
//  Einstellungen → App (`ResumeStore`).
//
//  Abhängigkeiten: Foundation, CoreGraphics, NoteMetadata, LibrarySnapshot,
//  Lens (LensPlacement).
//

import CoreGraphics
import Foundation

/// Ausschnitt, den die Zeichenfläche von einer Seite zeigt.
public struct SheetViewport: Codable, Equatable, Sendable {
    /// Kennung der Seite, zu der der Ausschnitt gehört.
    public var pageID: UUID
    /// Stelle der Seite, die in der linken oberen Ecke der Fläche liegt, in Seitenkoordinaten; am Rand auch negativ.
    public var origin: CGPoint
    /// Zoomstufe: Bildschirmpunkte je Seitenpunkt.
    public var zoom: Double
    /// Breite der Fläche in Punkt, zu der die Zoomstufe gehört.
    public var viewWidth: Double

    /// Legt einen Ausschnitt an.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite.
    ///   - origin: Stelle der Seite in der linken oberen Ecke der Fläche.
    ///   - zoom: Zoomstufe.
    ///   - viewWidth: Breite der Fläche in Punkt.
    public init(pageID: UUID, origin: CGPoint, zoom: Double, viewWidth: Double) {
        self.pageID = pageID
        self.origin = origin
        self.zoom = zoom
        self.viewWidth = viewWidth
    }

    /// Zoomstufe für eine Fläche anderer Breite: Zu sehen ist dieselbe Breite der Seite.
    ///
    /// - Parameter width: Breite der Fläche in Punkt.
    /// - Returns: Zoomstufe; `nil`, wenn eine der Größen unbrauchbar ist.
    public func zoom(forWidth width: Double) -> Double? {
        guard zoom > 0, zoom.isFinite, viewWidth > 0, width > 0 else {
            return nil
        }
        return abs(width - viewWidth) < 1 ? zoom : zoom * width / viewWidth
    }
}

/// Eingeschaltete Lupenleiste samt ihrem Fenster.
public struct ResumeLens: Codable, Equatable, Sendable {
    /// Kennung der Seite, auf der das Fenster steht.
    public var pageID: UUID
    /// Lage des Fensters und der Ränder.
    public var placement: LensPlacement

    /// Legt den Merker an.
    ///
    /// - Parameters:
    ///   - pageID: Kennung der Seite.
    ///   - placement: Lage des Fensters und der Ränder.
    public init(pageID: UUID, placement: LensPlacement) {
        self.pageID = pageID
        self.placement = placement
    }
}

/// Stelle, an der die App nach einem Neustart fortsetzt: das geöffnete Dokument.
public struct ResumePoint: Codable, Equatable, Sendable {
    /// Kennung des Dokuments.
    public var documentID: UUID
    /// Art des Dokuments. Sie steht hier, weil der Stand der Bibliothek beim Start noch nicht geladen sein kann.
    public var kind: NoteKind
    /// Ausschnitt der gezeigten Seite; `nil` bei einer Fläche oder solange nichts gerollt wurde.
    public var viewport: SheetViewport?
    /// Lupenleiste; `nil`, wenn sie aus ist.
    public var lens: ResumeLens?

    /// Legt den Merker an.
    ///
    /// - Parameters:
    ///   - documentID: Kennung des Dokuments.
    ///   - kind: Art des Dokuments.
    ///   - viewport: Ausschnitt der gezeigten Seite.
    ///   - lens: Lupenleiste.
    public init(documentID: UUID, kind: NoteKind, viewport: SheetViewport? = nil, lens: ResumeLens? = nil) {
        self.documentID = documentID
        self.kind = kind
        self.viewport = viewport
        self.lens = lens
    }

    /// Liest einen Merker aus seiner abgelegten Form.
    ///
    /// - Parameter data: abgelegte Form; Unlesbares (etwa eine Art, die diese Version nicht kennt) ergibt `nil`.
    public init?(data: Data) {
        guard let decoded = try? JSONDecoder().decode(ResumePoint.self, from: data) else {
            return nil
        }
        self = decoded
    }

    /// Abgelegte Form des Merkers.
    public var data: Data? {
        try? JSONEncoder().encode(self)
    }
}

/// Regel, was beim Start mit dem gemerkten Dokument geschieht.
public enum ResumeRule {
    /// Ergebnis der Prüfung.
    public enum Outcome: Equatable, Sendable {
        /// Das Dokument wird geöffnet; ist es noch nicht geladen, erscheint „Wird geladen …“.
        case open
        /// Das Dokument gibt es nicht mehr, oder es liegt im Papierkorb: Es erscheint die Bibliothek.
        case discard
    }

    /// Prüft, ob ein gemerktes Dokument geöffnet wird.
    ///
    /// „Gibt es nicht mehr“ gilt nur, wenn der Stand der Bibliothek vollständig ist. Fehlt das Dokument in einem
    /// unvollständigen Stand, ist es nur noch nicht geladen.
    ///
    /// - Parameters:
    ///   - documentID: Kennung des gemerkten Dokuments.
    ///   - snapshot: Stand der Bibliothek.
    ///   - isComplete: `true`, wenn der Stand vollständig aufgefrischt ist und kein Eintrag aussteht oder unlesbar war.
    /// - Returns: öffnen oder verwerfen.
    public static func outcome(for documentID: UUID, in snapshot: LibrarySnapshot, isComplete: Bool) -> Outcome {
        if let note = snapshot.note(documentID) {
            return note.isTrashed ? .discard : .open
        }
        return isComplete ? .discard : .open
    }
}

public extension LibrarySection {
    /// Text, unter dem das Gerät den gewählten Bereich merkt.
    var storageText: String {
        switch self {
        case .all: return "all"
        case .notebooks: return "notebooks"
        case .looseNotes: return "looseNotes"
        case .whiteboards: return "whiteboards"
        case .mindmaps: return "mindmaps"
        case .pdfs: return "pdfs"
        case .trash: return "trash"
        case .sketching: return "sketching"
        case .folder(let id): return "folder|" + id.uuidString
        }
    }

    /// Liest einen gemerkten Bereich.
    ///
    /// - Parameter storageText: gemerkter Text; Unbekanntes ergibt `nil`.
    init?(storageText: String) {
        let plain: [LibrarySection] = [.all, .notebooks, .looseNotes, .whiteboards, .mindmaps, .pdfs, .trash, .sketching]
        if let found = plain.first(where: { $0.storageText == storageText }) {
            self = found
            return
        }
        let parts = storageText.split(separator: "|", maxSplits: 1).map(String.init)
        guard parts.count == 2, parts[0] == "folder", let id = UUID(uuidString: parts[1]) else {
            return nil
        }
        self = .folder(id)
    }
}
