//
//  WerkMetrics.swift
//  WerkDesign
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 12.12.2026
//  Geändert: 15.12.2026 (Bewegung „Aufspringen“ für schwebende Flächen)
//
//  Zweck: Feste Stufen für Abstände, Eckenradien und Bewegungen – eine
//  Stufenfolge statt einzelner Zahlen in jeder Ansicht. Wer das
//  Erscheinungsbild ändern will, ändert es hier für alle Apps.
//
//  Abhängigkeiten: SwiftUI.
//

import SwiftUI

/// Abstände der Oberfläche in Punkt.
public enum WerkSpacing {
    /// 2 pt – zwischen eng zusammengehörenden Zeilen.
    public static let tiny: CGFloat = 2
    /// 4 pt – Symbol und Text, eng gesetzte Zeilen.
    public static let xSmall: CGFloat = 4
    /// 6 pt – Zeilenabstand in Listen und Kopfzeilen.
    public static let small: CGFloat = 6
    /// 8 pt – Standardabstand zwischen Elementen.
    public static let regular: CGFloat = 8
    /// 10 pt – Abstand zwischen Gruppen in einer Zeile.
    public static let medium: CGFloat = 10
    /// 12 pt – Innenabstand von Leisten und Karten.
    public static let large: CGFloat = 12
    /// 16 pt – Abstand zwischen Abschnitten.
    public static let xLarge: CGFloat = 16
    /// 20 pt – Rand großer Flächen.
    public static let xxLarge: CGFloat = 20
    /// 24 pt – Abstand zwischen großen Blöcken.
    public static let section: CGFloat = 24
}

/// Eckenradien von Karten, Feldern und Markierungen in Punkt.
public enum WerkCornerRadius {
    /// 6 pt – Markierungen, Marken, kleine Felder.
    public static let small: CGFloat = 6
    /// 8 pt – Eingabefelder und Rahmen.
    public static let regular: CGFloat = 8
    /// 10 pt – Karten.
    public static let medium: CGFloat = 10
    /// 12 pt – große Karten und Blätter.
    public static let large: CGFloat = 12
}

/// Bewegungen der Oberfläche – überall gleich schnell.
public enum WerkAnimation {
    /// Standard für Ein- und Ausblenden von Leisten, Spalten, Auswahl.
    public static let standard: Animation = .snappy(duration: 0.25)
    /// Kurz – Aufklappen, Rückfedern, Scrollen zu einem Element.
    public static let quick: Animation = .snappy(duration: 0.2)
    /// Seitliche Schublade.
    public static let drawer: Animation = .snappy(duration: 0.28)
    /// Aufspringen einer schwebenden Fläche – federnd, mit leichtem Überschwingen.
    public static let pop: Animation = .spring(response: 0.3, dampingFraction: 0.72)
}
