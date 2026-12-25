//
//  CoverTests.swift
//  SchreibwerkTests
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 18.12.2026 (v0.3.5)
//  Geändert: 19.12.2026 (v0.4.2: Einbandbild eingepasst – Hoch-, Quer- und Quadratformat, SW-42)
//
//  Zweck: Tests zum Einbandbild eines Notizbuchs (SW-28) – Verkleinern
//  gewählter Bilder, Übernahme aus der Dateiauswahl, Ablegen und Entfernen
//  über die Bibliothek, Laden und Zeichnen des Einbands.
//
//  Abhängigkeiten: Testing, UIKit, SwiftUI, PhotosUI, SchreibwerkKern,
//  Support.
//

import PhotosUI
import SchreibwerkKern
import SwiftUI
import Testing
import UIKit
import WerkDesign
@testable import Schreibwerk

@Suite("Einbandbild und gewählte Bilder")
@MainActor
struct CoverTests {
    /// Erzeugt ein einfarbiges Bild.
    ///
    /// - Parameters:
    ///   - width: Breite in Bildpunkten.
    ///   - height: Höhe in Bildpunkten.
    /// - Returns: PNG-Daten.
    static func sample(width: CGFloat, height: CGFloat) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        return image.pngData() ?? Data()
    }

    @Test("Gewähltes Bild: verkleinert auf die größte Seitenlänge, Seitenverhältnis bleibt, Kleines bleibt klein, kein Bild ergibt nichts")
    func prepared() throws {
        #expect(PickedImage.fitted(CGSize(width: 3000, height: 1500), longestSide: 1024) == CGSize(width: 1024, height: 512))
        #expect(PickedImage.fitted(CGSize(width: 500, height: 2000), longestSide: 512) == CGSize(width: 128, height: 512))
        #expect(PickedImage.fitted(CGSize(width: 300, height: 200), longestSide: 1024) == CGSize(width: 300, height: 200))
        #expect(PickedImage.fitted(.zero, longestSide: 1024) == .zero)

        let large = try #require(PickedImage.prepared(Self.sample(width: 3000, height: 1500), longestSide: PickedImage.coverSide))
        let image = try #require(UIImage(data: large))
        #expect(image.size.width * image.scale == 1024 && image.size.height * image.scale == 512)
        #expect(large.prefix(2) == Data([0xFF, 0xD8]), "abgelegt wird JPEG")
        let small = try #require(PickedImage.prepared(Self.sample(width: 120, height: 80), longestSide: PickedImage.nodeSide))
        #expect(UIImage(data: small)?.size == CGSize(width: 120, height: 80))
        #expect(PickedImage.prepared(Data("kein Bild".utf8), longestSide: 1024) == nil)
    }

    @Test("Dateiauswahl: liefert die Daten der gewählten Datei; unlesbar oder gescheitert ergibt „nichts“, Abbrechen meldet nichts")
    func filePicked() throws {
        var picked: [Data?] = []
        let picker = ImageSourcePicker(isPhotoPickerShown: .constant(false), isFileImporterShown: .constant(false)) { picked.append($0) }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Einband-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: url) }
        try Self.sample(width: 40, height: 30).write(to: url)
        picker.filePicked(.success(url))
        picker.filePicked(.success(url.appendingPathExtension("fehlt")))
        picker.filePicked(.failure(CocoaError(.userCancelled)))
        #expect(picked.count == 2 && picked[0] != nil && picked[1] == nil)
        // Eine Auswahl, die mit einem Fehler endet, bleibt nicht stumm (SW-78): Der Aufrufer bekommt „nichts“ und meldet es.
        picker.filePicked(.failure(CocoaError(.fileReadNoPermission)))
        #expect(picked.count == 3 && picked[2] == nil)
        #expect(PickedImage.fileFailureText(CocoaError(.userCancelled)) == nil)
        #expect(PickedImage.fileFailureText(CocoaError(.fileReadNoPermission))?.isEmpty == false)
        #expect(PickedImage.fileFailureText(StorageError.unreadable("x")) != nil && !PickedImage.photoFailureText.isEmpty)
        Support.render(Color.clear.imageSource(isPhotoPickerShown: .constant(false), isFileImporterShown: .constant(false)) { _ in })
    }

    @Test("Bildauswahl: ohne Auswahl geschieht nichts; ein Bild, das sich nicht laden lässt, ergibt „nichts“")
    func photoPicked() async throws {
        var picked: [Data?] = []
        let picker = ImageSourcePicker(isPhotoPickerShown: .constant(false), isFileImporterShown: .constant(false)) { picked.append($0) }
        picker.photoPicked(nil, nil)
        #expect(picked.isEmpty)
        picker.photoPicked(nil, PhotosPickerItem(itemIdentifier: "gibt-es-nicht-\(UUID().uuidString)"))
        for _ in 0 ..< 200 where picked.isEmpty {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(picked.count == 1 && picked[0] == nil)
    }

    @Test("Bibliothek: Notizbuch mit Einbandbild anlegen, Bild ersetzen und entfernen; die Karten laden danach neu")
    func library() async throws {
        let (model, root) = Support.library()
        await model.reload()
        let cover = try #require(PickedImage.prepared(Self.sample(width: 200, height: 100), longestSide: PickedImage.coverSide))
        let created = await model.createNote(kind: .notebook, title: "Heft", coverColorHex: "#378ADD", paper: .standard, folderID: nil, cover: cover)
        let note = try #require(created)
        let store = LibraryStore(root: root)
        #expect(try store.loadCoverImage(noteID: note.id) == cover)
        #expect(await NotebookCover.load(note.id, service: model.service)?.size == CGSize(width: 200, height: 100))
        #expect(model.coverRevision == 0)

        let other = try #require(PickedImage.prepared(Self.sample(width: 90, height: 90), longestSide: PickedImage.coverSide))
        await model.setCover(other, for: note.id)
        #expect(try store.loadCoverImage(noteID: note.id) == other)
        #expect(model.coverRevision == 1)
        await model.setCover(nil, for: note.id)
        #expect(try store.loadCoverImage(noteID: note.id) == nil)
        #expect(model.coverRevision == 2)
        #expect(await NotebookCover.load(note.id, service: model.service) == nil)

        await model.setCover(other, for: UUID())
        #expect(model.coverRevision == 2 && model.errorMessage != nil, "ein Bild für ein Notizbuch, das es nicht gibt, wird gemeldet")
    }

    @Test("Einband: zeichnet mit und ohne Bild; das Formular zeigt die Zeilen zum Einbandbild")
    func cover() async throws {
        let (model, _) = Support.library()
        await model.reload()
        let data = try #require(PickedImage.prepared(Self.sample(width: 300, height: 400), longestSide: PickedImage.coverSide))
        let created = await model.createNote(kind: .notebook, title: "Reise", coverColorHex: "#1D9E75", paper: .standard, folderID: nil, cover: data)
        let note = try #require(created)
        let image = try #require(UIImage(data: data))
        Support.render(NotebookCover(note: note), size: CGSize(width: 150, height: 200))
        Support.render(NotebookCover(note: note, preview: image), size: CGSize(width: 150, height: 200))
        Support.render(
            NotebookCover(note: note, stamp: CoverStamp(modified: note.modifiedAt, revision: 0), service: model.service),
            size: CGSize(width: 150, height: 200)
        )
        Support.render(NoteCard(note: note, hit: nil, service: model.service, coverRevision: 1), size: CGSize(width: 180, height: 300))
        Support.render(NoteFormSheet(model: model, mode: .edit(note)))
        #expect(CoverStamp(modified: note.modifiedAt, revision: 0) != CoverStamp(modified: note.modifiedAt, revision: 1))
        #expect(NoteFormSheet.CoverChoice.chosen(data) != .removed && NoteFormSheet.CoverChoice.unchanged == .unchanged)
    }

    @Test("Einband in heller und dunkler Darstellung: Bild im Feld, Titel hell auf der Einbandfarbe – in beiden gleich")
    func schemes() throws {
        let data = try #require(PickedImage.prepared(Self.sample(width: 300, height: 400), longestSide: PickedImage.coverSide))
        let picture = try #require(UIImage(data: data))
        let note = NoteMetadata(kind: .notebook, title: "Reise", coverColorHex: "#1D9E75", createdAt: Date(), modifiedAt: Date(), pageIDs: [UUID()])
        var images: [ColorScheme: UIImage] = [:]
        for scheme in [ColorScheme.light, ColorScheme.dark] {
            let renderer = ImageRenderer(
                content: NotebookCover(note: note, preview: picture).frame(width: 150, height: 200).environment(\.colorScheme, scheme)
            )
            renderer.scale = 1
            let image = try #require(renderer.uiImage)
            images[scheme] = image
        }
        let light = try #require(images[.light]), dark = try #require(images[.dark])
        for image in [light, dark] {
            // Einbandfarbe neben dem Titel, unverändert in beiden Darstellungen.
            let ground = AssignmentSupport.pixel(image, x: 140, y: 150)
            #expect(abs(ground.red - 0.114) < 0.05 && abs(ground.green - 0.62) < 0.05 && abs(ground.blue - 0.46) < 0.05)
            // Der Titel steht hell auf der Einbandfarbe, nicht auf dem Bild.
            let whitish = (112..<190).reduce(0) { sum, y in
                sum + (30..<140).filter { x in
                    let pixel = AssignmentSupport.pixel(image, x: x, y: y)
                    return pixel.red > 0.85 && pixel.green > 0.9 && pixel.blue > 0.85
                }.count
            }
            #expect(whitish > 40, "helle Bildpunkte des Titels: \(whitish)")
        }
        let centreLight = AssignmentSupport.pixel(light, x: 82, y: 60), centreDark = AssignmentSupport.pixel(dark, x: 82, y: 60)
        #expect(centreLight == centreDark, "das Bild sieht in beiden Darstellungen gleich aus")
        let groundLight = AssignmentSupport.pixel(light, x: 140, y: 150), groundDark = AssignmentSupport.pixel(dark, x: 140, y: 150)
        #expect(groundLight == groundDark)
    }
    /// Erzeugt ein rotes Bild – eine Farbe, die auf keinem Einband vorkommt.
    ///
    /// - Parameters:
    ///   - width: Breite in Bildpunkten.
    ///   - height: Höhe in Bildpunkten.
    /// - Returns: Bild.
    private static func red(width: CGFloat, height: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    @Test("Einbandbild eingepasst: Hoch-, Quer- und Quadratformat sind ganz zu sehen, daneben steht die Einbandfarbe – hell wie dunkel")
    func fitted() throws {
        let note = NoteMetadata(kind: .notebook, title: "Reise", coverColorHex: "#1D9E75", createdAt: Date(), modifiedAt: Date(), pageIDs: [UUID()])
        let size = CGSize(width: 150, height: 200)
        // Feld des Bilds auf dem Einband: neben dem Buchrücken, über dem Titel.
        let field = CGRect(
            x: 12 + WerkSpacing.regular, y: WerkSpacing.regular, width: size.width - 12 - 2 * WerkSpacing.regular,
            height: size.height * NotebookCover.imageShare
        )
        let formats = [CGSize(width: 300, height: 600), CGSize(width: 600, height: 200), CGSize(width: 400, height: 400)]
        for scheme in [ColorScheme.light, ColorScheme.dark] {
            for format in formats {
                let picture = Self.red(width: format.width, height: format.height)
                let renderer = ImageRenderer(
                    content: NotebookCover(note: note, preview: picture).frame(width: size.width, height: size.height).environment(\.colorScheme, scheme)
                )
                renderer.scale = 1
                let image = try #require(renderer.uiImage)
                let shown = CoverLayout.fittedSize(image: format, in: field.size)
                let frame = CGRect(x: field.midX - shown.width / 2, y: field.midY - shown.height / 2, width: shown.width, height: shown.height)
                /// Prüft, ob an einer Stelle das Bild (rot) zu sehen ist.
                func isPicture(_ x: CGFloat, _ y: CGFloat) -> Bool {
                    let pixel = AssignmentSupport.pixel(image, x: Int(x), y: Int(y))
                    return pixel.red > 0.8 && pixel.green < 0.3 && pixel.blue < 0.3
                }
                /// Prüft, ob an einer Stelle die Einbandfarbe zu sehen ist.
                func isGround(_ x: CGFloat, _ y: CGFloat) -> Bool {
                    let pixel = AssignmentSupport.pixel(image, x: Int(x), y: Int(y))
                    return abs(pixel.red - 0.114) < 0.05 && abs(pixel.green - 0.62) < 0.05 && abs(pixel.blue - 0.46) < 0.05
                }
                let label = "\(Int(format.width))×\(Int(format.height)), \(scheme)"
                #expect(isPicture(frame.midX, frame.midY), "Mitte: \(label)")
                // Das ganze Bild: bis knapp an alle vier Ränder seiner eingepassten Größe.
                #expect(isPicture(frame.minX + 4, frame.midY) && isPicture(frame.maxX - 4, frame.midY), "Breite: \(label)")
                #expect(isPicture(frame.midX, frame.minY + 4) && isPicture(frame.midX, frame.maxY - 4), "Höhe: \(label)")
                // Die freie Fläche des Felds zeigt die Einbandfarbe; über das Feld hinaus reicht das Bild nie.
                if frame.width < field.width - 8 {
                    #expect(isGround(field.minX + 2, field.midY) && isGround(field.maxX - 2, field.midY), "frei links und rechts: \(label)")
                }
                if frame.height < field.height - 8 {
                    #expect(isGround(field.midX, field.minY + 2) && isGround(field.midX, field.maxY - 2), "frei oben und unten: \(label)")
                }
                #expect(isGround(field.maxX + 4, field.midY) && isGround(field.midX, field.minY - 4), "außerhalb des Felds: \(label)")
                // Rundung am Bild selbst: Die äußerste Ecke des Bilds zeigt die Einbandfarbe.
                #expect(isGround(frame.minX, frame.minY), "Rundung: \(label)")
            }
        }
    }
}
