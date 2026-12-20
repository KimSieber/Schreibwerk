//
//  CoverLayout.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 19.12.2026 (v0.4.2)
//
//  Zweck: Rechnet, wie groß das Einbandbild eines Notizbuchs in seinem
//  Feld erscheint (SW-42): eingepasst – die im Verhältnis längere Seite
//  bestimmt die Größe, das ganze Bild ist sichtbar, die andere Richtung
//  füllt das Feld nicht. Die freie Fläche daneben bleibt dem Einband.
//
//  Abhängigkeiten: CoreGraphics.
//

import CoreGraphics

/// Lage des Einbandbilds in seinem Feld.
public enum CoverLayout {
    /// Größe, in der ein Bild eingepasst in einem Feld erscheint.
    ///
    /// - Parameters:
    ///   - image: Größe des Bilds (nur das Seitenverhältnis zählt).
    ///   - field: Größe des Felds.
    /// - Returns: Größe des gezeigten Bilds: Eine Seite füllt das Feld, die andere ist höchstens so lang wie das Feld.
    ///   Ohne Fläche (Bild oder Feld) `.zero`.
    public static func fittedSize(image: CGSize, in field: CGSize) -> CGSize {
        guard image.width > 0, image.height > 0, field.width > 0, field.height > 0 else {
            return .zero
        }
        let scale = min(field.width / image.width, field.height / image.height)
        return CGSize(width: image.width * scale, height: image.height * scale)
    }
}
