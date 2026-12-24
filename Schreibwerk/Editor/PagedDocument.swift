//
//  PagedDocument.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 23.12.2026 (v0.5.7, SW-64)
//
//  Zweck: Was Seitenleiste und Suchleiste von einem geöffneten Dokument
//  brauchen. Notiz (`NoteEditorModel`) und PDF (`PDFReaderModel`) erfüllen
//  es, damit beide dieselben Leisten zeigen.
//
//  Abhängigkeiten: SwiftUI, NoteEditorModel, SearchHighlight.
//

import SwiftUI

/// Dokument mit Seiten, durch das die Seitenleiste blättert.
protocol PagedDocument: AnyObject {
    /// `true`, sobald sich blättern lässt.
    var isLoaded: Bool { get }
    /// `true`, wenn vor der ersten Seite eine Auftragsliste steht.
    var hasList: Bool { get }
    /// `true`, wenn der Anfang gezeigt wird.
    var isAtFirst: Bool { get }
    /// `true`, wenn die letzte Seite gezeigt wird.
    var isAtLast: Bool { get }
    /// `true`, wenn es davor etwas gibt.
    var canGoBack: Bool { get }
    /// `true`, wenn danach etwas kommt.
    var canGoForward: Bool { get }
    /// Seitenanzeige, z. B. „3 / 12“.
    var positionText: String { get }
    /// Legt eine neue Seite an; `nil`, wenn das Dokument keine neuen Seiten bekommt.
    var addsPage: (() async -> Void)? { get }

    /// Zeigt den Anfang.
    func goToFirst() async
    /// Zeigt, was davor kommt.
    func goBack() async
    /// Zeigt, was danach kommt.
    func goForward() async
    /// Zeigt die letzte Seite.
    func goToLast() async
}

/// Dokument, in dem die Suchleiste sucht.
protocol SearchableDocument: AnyObject {
    /// Zustand der Suche.
    var search: SearchHighlight { get }
    /// Laufende Nummer der aktuellen Fundstelle oder `nil`.
    var searchPosition: Int? { get }
    /// `true`, wenn „Voriger“ und „Nächster“ etwas bewirken.
    var canStepSearch: Bool { get }
    /// Text im leeren Suchfeld.
    var searchPrompt: LocalizedStringKey { get }

    /// Übernimmt den Text des Suchfelds.
    ///
    /// - Parameter text: Text.
    func setSearchText(_ text: String)
    /// Zeigt die erste Fundstelle ab der gezeigten Seite.
    func showFirstMatch() async
    /// Wechselt zur nächsten oder vorigen Fundstelle.
    ///
    /// - Parameter offset: `1` = weiter, `-1` = zurück.
    func stepSearch(by offset: Int) async
    /// Beendet die Suche.
    func closeSearch()
}

extension NoteEditorModel: PagedDocument, SearchableDocument {
    /// Seitenanzeige der Notiz; auf der Auftragsliste „Aufträge“.
    var positionText: String {
        PageBar.positionText(listPage: listPage, listCount: listPages.count, pageIndex: pageIndex, pageCount: pageCount)
    }

    /// Legt eine neue Seite hinter der gezeigten an.
    var addsPage: (() async -> Void)? {
        { [weak self] in _ = await self?.addPage() }
    }

    /// Text im leeren Suchfeld.
    var searchPrompt: LocalizedStringKey {
        "In der Notiz suchen"
    }

    /// Übernimmt den Text des Suchfelds; gezählt wird nach der üblichen Pause.
    func setSearchText(_ text: String) {
        setSearchText(text, delay: .milliseconds(300))
    }
}
