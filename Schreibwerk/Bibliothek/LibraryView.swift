//
//  LibraryView.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (v0.2.4: Whiteboards öffnen sich in ihrer eigenen Ansicht)
//  Geändert: 15.12.2026 (v0.2.6: Bereich „Zeichnen lernen“ in der rechten Spalte)
//  Geändert: 17.12.2026 (v0.3.2: Prüfung der Bibliothek in Abständen, solange sie sichtbar ist)
//  Geändert: 19.12.2026 (v0.4.2: Blatt „Zu Notizbuch hinzufügen“, SW-43)
//  Geändert: 22.12.2026 (v0.5.2: öffnet nach dem Start das zuletzt geöffnete Dokument, SW-56)
//
//  Zweck: Bibliothek als zweispaltige Ansicht – links die Bereiche
//  (LibrarySidebar), rechts die Notizen des gewählten Bereichs
//  (NoteGridView); eine geöffnete Notiz schiebt sich in der rechten
//  Spalte darüber und blendet die Seitenleiste aus, damit die Seite die
//  ganze Breite bekommt. Auf dem iPhone fallen die Spalten zu einem Stapel
//  zusammen. Hier hängen auch die Blätter für Anlegen, Bearbeiten und
//  Einstellungen sowie die Meldung fehlgeschlagener Aktionen.
//
//  Abhängigkeiten: SwiftUI, SchreibwerkKern, LibraryModel, AppModel,
//  ScreenAwake (InputWatcher), SidebarState, LibrarySidebar, NoteGridView, NoteEditorView,
//  NoteFormSheet, FolderFormSheet, SettingsView.
//

import SchreibwerkKern
import SwiftUI
import WerkDesign

/// Blätter der Bibliothek.
enum LibrarySheet: Identifiable {
    /// Neue Notiz der angegebenen Art.
    case newNote(NoteKind)
    /// Gewählte PDF-Datei als Dokument hinzufügen.
    case newPDF(URL)
    /// Notiz bearbeiten.
    case editNote(NoteMetadata)
    /// Neuer Ordner.
    case newFolder
    /// Ordner bearbeiten.
    case editFolder(LibraryFolder)
    /// Einstellungen.
    case settings
    /// Listen der Aufträge einer Notiz.
    case assignments(NoteMetadata)
    /// Auswahl des Notizbuchs, dem eine lose Notiz hinzugefügt wird – verschoben (`isMove`) oder kopiert.
    case addToNotebook(NoteMetadata, isMove: Bool)

    /// Kennung des Blatts.
    var id: String {
        switch self {
        case .newNote(let kind): return "new-" + kind.rawValue
        case .newPDF(let url): return "new-pdf-" + url.lastPathComponent
        case .editNote(let note): return "edit-" + note.id.uuidString
        case .newFolder: return "new-folder"
        case .editFolder(let folder): return "folder-" + folder.id.uuidString
        case .settings: return "settings"
        case .assignments(let note): return "assignments-" + note.id.uuidString
        case .addToNotebook(let note, let isMove): return (isMove ? "append-" : "append-copy-") + note.id.uuidString
        }
    }
}

/// Ziel beim Öffnen einer Notiz: die Notiz und optional eine bestimmte Seite.
struct NoteRoute: Hashable {
    /// Kennung der Notiz.
    let noteID: UUID
    /// Seite, die zuerst gezeigt wird, oder `nil` für die zuletzt gezeigte.
    let pageID: UUID?
    /// Suchtext, dessen Fundstellen in der Notiz hervorgehoben werden, oder `nil`.
    var searchQuery: String?
    /// Auftrag, dessen Zeichen nach dem Öffnen hervorgehoben wird, oder `nil`.
    var assignmentID: UUID?
    /// Art des Dokuments, wenn sie nicht erst dem Stand der Bibliothek zu entnehmen ist (Fortsetzen nach dem Start).
    var kind: NoteKind?
    /// `true`, wenn die App das Dokument nach dem Start von selbst wieder öffnet.
    var isResumed = false
}

/// Bibliothek mit Seitenleiste, Notizraster und geöffneter Notiz.
struct LibraryView: View {
    /// Zustand der Bibliothek.
    @Bindable var model: LibraryModel
    /// Zustand der App (für die Einstellungen).
    let app: AppModel

    /// Offenes Blatt.
    @State private var sheet: LibrarySheet?
    /// Geöffnete Notiz als Pfad der rechten Spalte.
    @State private var path: [NoteRoute]
    /// Spalte, die schmale Geräte zuerst zeigen.
    @State private var compactColumn = NavigationSplitViewColumn.detail
    /// Sichtbarkeit der Seitenleiste; eine geöffnete Notiz bekommt die ganze Breite.
    @State private var sidebar: SidebarState

    /// Legt die Ansicht an; war zuletzt ein Dokument offen, ist es sofort wieder offen (SW-56).
    ///
    /// - Parameters:
    ///   - model: Zustand der Bibliothek.
    ///   - app: Zustand der App.
    init(model: LibraryModel, app: AppModel) {
        self.model = model
        self.app = app
        let route = model.resumeRoute()
        _path = State(initialValue: route.map { [$0] } ?? [])
        _sidebar = State(initialValue: SidebarState(isHidden: route != nil))
    }

    /// Zweispaltige Ansicht mit Blättern und Fehlermeldung.
    var body: some View {
        NavigationSplitView(columnVisibility: Bindable(sidebar).visibility, preferredCompactColumn: $compactColumn) {
            LibrarySidebar(model: model, sheet: $sheet)
        } detail: {
            NavigationStack(path: $path) {
                Group {
                    if model.section == .sketching {
                        SketchBrowserView(library: model, own: app.ownTemplates)
                    } else {
                        NoteGridView(model: model, sheet: $sheet) { noteID in
                            path = [model.route(for: noteID)]
                        }
                    }
                }
                .navigationDestination(for: NoteRoute.self) { route in
                    let kind = model.snapshot.note(route.noteID)?.kind ?? route.kind
                    if kind == .pdf {
                        PDFReaderView(documentID: route.noteID, library: model, sidebar: sidebar, isResumed: route.isResumed)
                    } else if kind?.isBoard == true {
                        BoardEditorView(boardID: route.noteID, searchQuery: route.searchQuery, library: model, isResumed: route.isResumed)
                    } else {
                        NoteEditorView(
                            noteID: route.noteID, initialPageID: route.pageID, initialAssignmentID: route.assignmentID,
                            searchQuery: route.searchQuery, library: model, sidebar: sidebar, isResumed: route.isResumed
                        )
                    }
                }
            }
        }
        .background(InputWatcher(awake: app.awake).accessibilityHidden(true))
        .onChange(of: model.selectedSection) { _, section in
            path = []
            model.resume.section = section
        }
        .task {
            model.isVisible = path.isEmpty
            app.awake.setDocumentOpen(!path.isEmpty)
            if path.isEmpty {
                // Das gemerkte Dokument liegt im Papierkorb oder ist fort: Die Bibliothek erscheint ohne Meldung.
                model.noteOpened(nil)
            }
            model.startListening()
        }
        .onChange(of: path) { _, newPath in
            model.isVisible = newPath.isEmpty
            model.noteOpened(newPath.first)
            app.awake.setDocumentOpen(!newPath.isEmpty)
            if !newPath.isEmpty {
                // Mit dem Öffnen eines Dokuments endet das Angebot „Rückgängig“ – es nähme sonst zurück, woran schon gearbeitet wird.
                model.dismissAppendNotice()
            }
            withAnimation(WerkAnimation.standard) {
                sidebar.visibility = newPath.isEmpty ? .automatic : .detailOnly
            }
        }
        // Dialog: bibliothek.blatt.notizNeu, bibliothek.blatt.pdfNeu, bibliothek.blatt.notizBearbeiten, bibliothek.blatt.ordnerNeu, bibliothek.blatt.ordnerBearbeiten, bibliothek.blatt.einstellungen, bibliothek.blatt.auftraege, bibliothek.blatt.zuNotizbuch
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .newNote(let kind):
                NoteFormSheet(model: model, mode: .create(kind))
            case .newPDF(let url):
                NoteFormSheet(model: model, mode: .addPDF(url))
            case .editNote(let note):
                NoteFormSheet(model: model, mode: .edit(note))
            case .newFolder:
                FolderFormSheet(model: model, folder: nil)
            case .editFolder(let folder):
                FolderFormSheet(model: model, folder: folder)
            case .settings:
                SettingsView(app: app)
            case .addToNotebook(let note, let isMove):
                NotebookChooserSheet(model: model, note: note, isMove: isMove)
            case .assignments(let note):
                NoteAssignmentsSheet(note: note, service: model.service) { entry in
                    path = [NoteRoute(noteID: note.id, pageID: entry.pageID, assignmentID: entry.assignment.id)]
                }
            }
        }
        // Dialog: bibliothek.hinweis.fehler
        .alert("Hinweis", isPresented: errorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(verbatim: model.errorMessage ?? "")
        }
    }

    /// Bindung, die die Fehlermeldung zeigt und beim Schließen zurücksetzt.
    private var errorBinding: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { isShown in
                if !isShown {
                    model.errorMessage = nil
                }
            }
        )
    }
}
