//
//  ResumeStore.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 22.12.2026 (v0.5.2, SW-56)
//
//  Zweck: Merkt in den Einstellungen des Geräts, welches Dokument offen ist
//  und welcher Bereich der Bibliothek gewählt war, damit die App nach
//  einem Neustart an derselben Stelle fortsetzt. Geschrieben wird beim
//  Öffnen und Schließen sofort, beim Rollen, Zoomen und Versetzen der Lupe
//  gebündelt und beim Wechsel in den Hintergrund – es hängt nicht davon
//  ab, dass die App ordentlich beendet wird.
//
//  Abgrenzung: Aufbau des Merkers und Regel beim Start → Kern
//  (`ResumePoint`, `ResumeRule`); gezeigte Seite je Notiz →
//  NoteEditorModel (`PageMemory`); Ausschnitt einer Fläche → BoardModel.
//
//  Abhängigkeiten: Foundation, SchreibwerkKern.
//

import Foundation
import SchreibwerkKern

/// Merker des geöffneten Dokuments und des gewählten Bereichs auf diesem Gerät.
final class ResumeStore {
    /// Schlüssel des geöffneten Dokuments.
    nonisolated static let documentKey = "resume.document"
    /// Schlüssel des gewählten Bereichs der Bibliothek.
    nonisolated static let sectionKey = "resume.section"
    /// Zeit, in der Änderungen am Ausschnitt gebündelt werden.
    static let delay: Duration = .milliseconds(500)

    /// Einstellungen des Geräts.
    private let defaults: UserDefaults
    /// Merker des geöffneten Dokuments; `nil`, solange keines offen ist.
    private(set) var point: ResumePoint?
    /// Geplantes Schreiben.
    private var saveTask: Task<Void, Never>?

    /// Liest den Merker des Geräts.
    ///
    /// - Parameter defaults: Einstellungen des Geräts.
    init(defaults: UserDefaults) {
        self.defaults = defaults
        point = defaults.data(forKey: Self.documentKey).flatMap(ResumePoint.init(data:))
    }

    /// Bereich der Bibliothek, der zuletzt gewählt war; `nil`, wenn noch keiner gemerkt ist.
    var section: LibrarySection? {
        get { defaults.string(forKey: Self.sectionKey).flatMap(LibrarySection.init(storageText:)) }
        set {
            // Auf schmalen Geräten ist über der Seitenleiste kein Bereich gewählt; gemerkt bleibt der letzte.
            if let newValue {
                defaults.set(newValue.storageText, forKey: Self.sectionKey)
            }
        }
    }

    /// Ein Dokument wurde geöffnet.
    ///
    /// - Parameters:
    ///   - id: Kennung des Dokuments.
    ///   - kind: Art des Dokuments.
    func opened(_ id: UUID, kind: NoteKind) {
        if point?.documentID != id || point?.kind != kind {
            point = ResumePoint(documentID: id, kind: kind)
        }
        save()
    }

    /// Das Dokument wurde geschlossen: Der nächste Start beginnt in der Bibliothek.
    func closed() {
        point = nil
        save()
    }

    /// Merkt den Ausschnitt der gezeigten Seite; geschrieben wird gebündelt.
    ///
    /// - Parameters:
    ///   - viewport: Ausschnitt.
    ///   - id: Kennung des Dokuments; gehört der Merker zu einem anderen, geschieht nichts.
    func note(_ viewport: SheetViewport, of id: UUID) {
        guard point?.documentID == id, point?.viewport != viewport else {
            return
        }
        point?.viewport = viewport
        scheduleSave()
    }

    /// Merkt die Lage der Lupe; geschrieben wird gebündelt.
    ///
    /// - Parameters:
    ///   - lens: Seite und Lage des Fensters; `nil`, wenn die Lupe aus ist.
    ///   - id: Kennung des Dokuments; gehört der Merker zu einem anderen, geschieht nichts.
    func note(_ lens: ResumeLens?, of id: UUID) {
        guard point?.documentID == id, point?.lens != lens else {
            return
        }
        point?.lens = lens
        scheduleSave()
    }

    /// Plant das Schreiben; weitere Änderungen bis dahin gehen darin auf.
    private func scheduleSave() {
        guard saveTask == nil else {
            return
        }
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: Self.delay)
            if !Task.isCancelled {
                self?.save()
            }
        }
    }

    /// Schreibt den Merker sofort.
    func save() {
        saveTask?.cancel()
        saveTask = nil
        if let data = point?.data {
            defaults.set(data, forKey: Self.documentKey)
        } else {
            defaults.removeObject(forKey: Self.documentKey)
        }
    }
}
