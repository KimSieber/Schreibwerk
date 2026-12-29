//
//  SystemNames.swift
//  SchreibwerkUITests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 29.12.2026 (v0.7, Befund A3-aa8d49fa)
//
//  Zweck: Die internen Namen von Apple, auf die sich die Oberflächentests
//  stützen: Kennungen in Dialogen des Systems und Teile von XCTest. Keine
//  Dokumentation sagt sie zu; nach einem Wechsel von Xcode oder iOS können
//  sie anders heißen, ohne dass sich an der App etwas geändert hat. Fehlt
//  dann ein Element, ist hier die eine Stelle zum Nachsehen.
//
//  Geprüft mit: siehe `verifiedSystem`. Beschriftungen, die der Nutzer
//  sieht („Abbrechen“, „Durchsuchen“), gehören nicht hierher.
//
//  Abhängigkeiten: keine.
//

/// Interne Namen des Systems, die Oberflächentests brauchen.
enum SystemNames {
    /// Systemversion, mit der die Namen zuletzt geprüft wurden.
    nonisolated static let verifiedSystem = "iOS und iPadOS 27.2 (Simulator), Xcode 27.2"

    // MARK: - Datei- und Ordnerwahl

    /// Liste der Dateien; sie fehlt, solange der gezeigte Ordner leer ist.
    nonisolated static let fileList = "File View"
    /// Titelleiste der Auswahl auf dem iPad.
    nonisolated static let filePickerBar = "FullDocumentManagerViewControllerNavigationBar"
    /// Reiter der Auswahl auf dem iPhone.
    nonisolated static let filePickerTabs = "DOC.browsingModeTabBar"
    /// Knopf „Mehr“ in der Leiste der Auswahl.
    nonisolated static let filePickerMore = "TopOverflowBarButtonItem"
    /// Knopf „Öffnen“ der Ordnerwahl.
    nonisolated static let filePickerOpen = "DOCPicker.actionButton"
    /// Anfang der Kennung des lokalen Speicherorts in der Seitenleiste der Auswahl.
    nonisolated static let localStorageItem = "DOC.sidebar.item.Auf meinem"

    // MARK: - Teilen, Fotos, Farben

    /// Schließen-Knopf des Teilen-Blatts.
    nonisolated static let shareClose = "header.closeButton"
    /// Titelleiste des Teilen-Blatts.
    nonisolated static let shareBar = "UIActivityContentView"
    /// Inhalt des Teilen-Blatts.
    nonisolated static let shareList = "ActivityListView"
    /// Knopf zum Abbrechen der Fotoauswahl; sie läuft in einem eigenen Prozess und ist nicht übersetzt.
    nonisolated static let photosCancel = "Cancel"
    /// Ein Feld der Farbauswahl, Ansicht „Raster“, wie VoiceOver es nennt.
    nonisolated static let paletteYellow = "gelb 49"

    // MARK: - XCTest

    /// Klasse von XCTest, die auf „App ruht“ wartet (siehe `IdleWait`).
    nonisolated static let idleWaitClass = "XCUIApplicationProcess"
    /// Anfang des Namens ihrer Methode.
    nonisolated static let idleWaitMethod = "waitForQuiescenceIncludingAnimationsIdle:"
}
