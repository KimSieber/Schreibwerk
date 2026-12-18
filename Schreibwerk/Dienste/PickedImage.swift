//
//  PickedImage.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//
//  Zweck: Ein Bild aus „Fotos“ oder „Dateien“ holen und für die Ablage
//  verkleinern – für das Einbandbild eines Notizbuchs (SW-28) und das
//  Bild im Knoten einer Mindmap (SW-37).
//
//  - `PickedImage`: verkleinert Bilddaten auf eine größte Seitenlänge und
//    wandelt sie in JPEG.
//  - `ImageSourcePicker`: Bildauswahl und Dateiauswahl des Systems als
//    Ergänzung einer Ansicht; liefert die gewählten Bilddaten.
//
//  Abgrenzung: Bilder als Elemente auf Seite oder Fläche fügen
//  `EditorInsertion` und `BoardInsertion` ein.
//
//  Abhängigkeiten: SwiftUI, PhotosUI, UIKit, EditorInsertion (Lesen einer
//  gewählten Datei).
//

import PhotosUI
import SwiftUI
import UIKit

/// Verkleinert gewählte Bilder für die Ablage.
enum PickedImage {
    /// Größte Seitenlänge eines Einbandbilds.
    static let coverSide: CGFloat = 1024
    /// Größte Seitenlänge des Bilds in einem Knoten der Mindmap.
    static let nodeSide: CGFloat = 512

    /// Größe, auf die ein Bild verkleinert wird.
    ///
    /// - Parameters:
    ///   - size: Größe des Bilds.
    ///   - longestSide: größte zulässige Seitenlänge.
    /// - Returns: Größe mit gleichem Seitenverhältnis; ein kleineres Bild behält seine Größe.
    static func fitted(_ size: CGSize, longestSide: CGFloat) -> CGSize {
        let longest = max(size.width, size.height)
        guard longest > longestSide, longest > 0 else {
            return size
        }
        let factor = longestSide / longest
        return CGSize(width: (size.width * factor).rounded(), height: (size.height * factor).rounded())
    }

    /// Bereitet Bilddaten für die Ablage vor.
    ///
    /// - Parameters:
    ///   - data: Bilddaten (JPEG, PNG, HEIC …).
    ///   - longestSide: größte Seitenlänge in Bildpunkten.
    /// - Returns: JPEG-Daten in höchstens dieser Größe oder `nil`, wenn die Daten kein Bild sind.
    static func prepared(_ data: Data, longestSide: CGFloat) -> Data? {
        guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else {
            return nil
        }
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let target = fitted(pixels, longestSide: longestSide)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let scaled = UIGraphicsImageRenderer(size: target, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: target))
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return scaled.jpegData(compressionQuality: 0.85)
    }
}

/// Bildauswahl („Fotos“) und Dateiauswahl („Dateien“) des Systems für ein einzelnes Bild.
struct ImageSourcePicker: ViewModifier {
    /// `true` öffnet die Bildauswahl.
    @Binding var isPhotoPickerShown: Bool
    /// `true` öffnet die Dateiauswahl.
    @Binding var isFileImporterShown: Bool
    /// Bekommt die gewählten Bilddaten; `nil`, wenn sich das Gewählte nicht lesen ließ.
    let onPick: (Data?) -> Void

    /// In der Bildauswahl gewähltes Bild.
    @State private var pickedPhoto: PhotosPickerItem?

    /// Ergänzt die Ansicht um beide Auswahlen.
    ///
    /// - Parameter content: Ansicht.
    /// - Returns: Ansicht mit Bild- und Dateiauswahl.
    func body(content: Content) -> some View {
        content
            // Dialog: bild.bildauswahl
            .photosPicker(isPresented: $isPhotoPickerShown, selection: $pickedPhoto, matching: .images)
            .onChange(of: pickedPhoto, photoPicked)
            // Dialog: bild.dateiauswahl
            .fileImporter(isPresented: $isFileImporterShown, allowedContentTypes: [.image], onCompletion: filePicked)
    }

    /// Übernimmt ein in der Bildauswahl gewähltes Bild.
    ///
    /// - Parameters:
    ///   - previous: bisherige Auswahl.
    ///   - item: gewähltes Bild; `nil`, nachdem die Auswahl zurückgesetzt wurde.
    private func photoPicked(_ previous: PhotosPickerItem?, _ item: PhotosPickerItem?) {
        guard let item else {
            return
        }
        pickedPhoto = nil
        Task { onPick(try? await item.loadTransferable(type: Data.self)) }
    }

    /// Übernimmt eine in der Dateiauswahl gewählte Bilddatei.
    ///
    /// - Parameter result: gewählte Datei oder der Fehler der Auswahl.
    func filePicked(_ result: Result<URL, Error>) {
        if case .success(let url) = result {
            onPick(EditorInsertion.read(url))
        }
    }
}

extension View {
    /// Ergänzt die Ansicht um die Auswahl eines Bilds aus „Fotos“ oder „Dateien“.
    ///
    /// - Parameters:
    ///   - isPhotoPickerShown: `true` öffnet die Bildauswahl.
    ///   - isFileImporterShown: `true` öffnet die Dateiauswahl.
    ///   - onPick: bekommt die gewählten Bilddaten; `nil`, wenn sich das Gewählte nicht lesen ließ.
    /// - Returns: Ansicht mit beiden Auswahlen.
    func imageSource(isPhotoPickerShown: Binding<Bool>, isFileImporterShown: Binding<Bool>, onPick: @escaping (Data?) -> Void) -> some View {
        modifier(ImageSourcePicker(isPhotoPickerShown: isPhotoPickerShown, isFileImporterShown: isFileImporterShown, onPick: onPick))
    }
}
