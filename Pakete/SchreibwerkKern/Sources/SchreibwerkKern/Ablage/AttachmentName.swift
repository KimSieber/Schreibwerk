//
//  AttachmentName.swift
//  SchreibwerkKern
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 25.12.2026 (v0.6.1, SW-75)
//
//  Zweck: Geprüfter Dateiname eines Anhangs. Namen von Anhängen stehen als
//  Text in `seite.json` und in den Elementen einer Fläche; aus ihnen
//  entstehen Dateipfade. `StoragePaths` nimmt deshalb nur diesen Typ an:
//  einen einfachen Dateinamen – eine einzelne Pfadkomponente, die im
//  Anhangsordner bleibt.
//
//  Abgrenzung: Die zweite Sicherung – kein Zugriff außerhalb des
//  Ablageordners – liegt in `FileAccess`.
//
//  Abhängigkeiten: Foundation.
//

import Foundation

/// Dateiname eines Anhangs, geprüft: ein einfacher Dateiname im Anhangsordner.
public struct AttachmentName: Hashable, Sendable, CustomStringConvertible {
    /// Der Dateiname.
    public let value: String

    /// Längste Dateiendung, die ein erzeugter Name übernimmt.
    static let longestExtension = 8

    /// Prüft, ob ein Text ein einfacher Dateiname ist.
    ///
    /// Zulässig ist eine einzelne Pfadkomponente: nicht leer, nicht `.` oder `..`, ohne Schrägstrich und
    /// ohne führenden Punkt; dazu ohne Nullzeichen, das kein Dateiname enthalten kann. Die Form
    /// `<UUID>.<Endung>`, die Schreibwerk selbst erzeugt, wird nicht verlangt – sonst verschwände ein
    /// vorhandener Anhang mit gewöhnlichem Namen.
    ///
    /// - Parameter text: Name, wie er gespeichert ist.
    /// - Returns: `true` für einen einfachen Dateinamen.
    public static func isValid(_ text: String) -> Bool {
        !text.isEmpty && !text.hasPrefix(".") && !text.contains("/") && !text.unicodeScalars.contains { $0.value == 0 }
    }

    /// Übernimmt einen gespeicherten Namen, wenn er ein einfacher Dateiname ist.
    ///
    /// - Parameter text: Name, wie er gespeichert ist.
    /// - Returns: `nil` für jeden anderen Text.
    public init?(_ text: String) {
        guard Self.isValid(text) else {
            return nil
        }
        value = text
    }

    /// Übernimmt einen gespeicherten Namen oder meldet ihn als unzulässig.
    ///
    /// - Parameter text: Name, wie er gespeichert ist.
    /// - Throws: `StorageError.invalid`, wenn der Text kein einfacher Dateiname ist.
    public init(checking text: String) throws {
        guard let name = AttachmentName(text) else {
            throw StorageError.invalid(StoragePaths.attachmentsDirectory)
        }
        self = name
    }

    /// Erzeugt einen neuen Namen; er hängt von keinem gespeicherten Text ab.
    ///
    /// - Parameter fileExtension: gewünschte Dateiendung ohne Punkt. Übernommen wird sie nur, wenn sie kurz ist
    ///   und aus Buchstaben und Ziffern besteht; sonst bekommt der Name keine Endung.
    /// - Returns: Name aus einer neuen Kennung und der Endung in Kleinbuchstaben.
    public static func generated(fileExtension: String) -> AttachmentName {
        let plain = Self.plainExtension(fileExtension)
        // Eine Kennung mit schlichter Endung ist immer ein einfacher Dateiname.
        return AttachmentName(unchecked: UUID().uuidString + (plain.isEmpty ? "" : "." + plain))
    }

    /// Dateiendung in Kleinbuchstaben, soweit sie kurz ist und aus Buchstaben und Ziffern besteht; sonst leer.
    public var fileExtension: String {
        Self.plainExtension((value as NSString).pathExtension)
    }

    /// Der Dateiname.
    public var description: String {
        value
    }

    /// Übernimmt einen Namen, der nach seiner Entstehung ein einfacher Dateiname ist.
    ///
    /// - Parameter value: Dateiname.
    private init(unchecked value: String) {
        self.value = value
    }

    /// Lässt von einer Dateiendung nur eine kurze Folge aus Buchstaben und Ziffern gelten.
    ///
    /// - Parameter text: Dateiendung ohne Punkt.
    /// - Returns: Endung in Kleinbuchstaben oder leer.
    private static func plainExtension(_ text: String) -> String {
        let isPlain = !text.isEmpty && text.count <= longestExtension
            && text.unicodeScalars.allSatisfy { $0.isASCII && CharacterSet.alphanumerics.contains($0) }
        return isPlain ? text.lowercased() : ""
    }
}
