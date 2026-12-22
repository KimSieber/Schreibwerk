//
//  DemoPicture.swift
//  Schreibwerk
//  Autor: Kim Sieber (erstellt mit Claude)
//  Erstellt: 21.12.2026 (SW-10)
//
//  Zweck: Selbst gezeichnete Bilder für die Vorführinhalte der
//  Bildschirmfotos (Einband, Bild in der Notiz, Bild im Knoten): eine
//  Berglandschaft und ein Kräutertopf aus einfachen Flächen. Keine Fotos.
//  Nur in Debug-Bauten enthalten.
//
//  Abhängigkeiten: UIKit, InkMapping.
//

#if DEBUG
import UIKit

/// Bilder der Vorführinhalte.
nonisolated enum DemoPicture {
    /// Zeichnet ein Bild und liefert es als JPEG.
    ///
    /// - Parameters:
    ///   - size: Größe in Bildpunkten.
    ///   - draw: zeichnet in den Grafikkontext.
    /// - Returns: Bilddaten.
    private static func jpeg(_ size: CGSize, _ draw: () -> Void) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.92) { _ in draw() }
    }

    /// Füllt eine Fläche.
    ///
    /// - Parameters:
    ///   - points: Ecken der Fläche.
    ///   - hex: Farbe.
    private static func fill(_ points: [CGPoint], _ hex: String) {
        let path = UIBezierPath()
        path.move(to: points[0])
        points.dropFirst().forEach { path.addLine(to: $0) }
        path.close()
        InkMapping.color(hex: hex).setFill()
        path.fill()
    }

    /// Füllt eine Ellipse, wahlweise gedreht.
    ///
    /// - Parameters:
    ///   - center: Mitte.
    ///   - size: Breite und Höhe.
    ///   - angle: Drehung im Bogenmaß.
    ///   - hex: Farbe.
    private static func ellipse(_ center: CGPoint, _ size: CGSize, angle: CGFloat = 0, _ hex: String) {
        let path = UIBezierPath(ovalIn: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height))
        path.apply(CGAffineTransform(translationX: center.x, y: center.y).rotated(by: angle))
        InkMapping.color(hex: hex).setFill()
        path.fill()
    }

    /// Berge, Sonne und See.
    ///
    /// - Returns: JPEG, 960 × 640 Bildpunkte.
    static func mountains() -> Data {
        jpeg(CGSize(width: 960, height: 640)) {
            fill([CGPoint(x: 0, y: 0), CGPoint(x: 960, y: 0), CGPoint(x: 960, y: 640), CGPoint(x: 0, y: 640)], "#CFE6F5")
            ellipse(CGPoint(x: 730, y: 150), CGSize(width: 130, height: 130), "#F6C453")
            fill([CGPoint(x: -60, y: 470), CGPoint(x: 210, y: 190), CGPoint(x: 480, y: 470)], "#8FB3CC")
            fill([CGPoint(x: 460, y: 470), CGPoint(x: 740, y: 230), CGPoint(x: 1040, y: 470)], "#8FB3CC")
            fill([CGPoint(x: 150, y: 470), CGPoint(x: 460, y: 110), CGPoint(x: 780, y: 470)], "#5D87A6")
            fill([CGPoint(x: 460, y: 110), CGPoint(x: 383, y: 200), CGPoint(x: 425, y: 188), CGPoint(x: 458, y: 218), CGPoint(x: 497, y: 184), CGPoint(x: 541, y: 201)], "#FFFFFF")
            fill([CGPoint(x: 0, y: 450), CGPoint(x: 960, y: 420), CGPoint(x: 960, y: 640), CGPoint(x: 0, y: 640)], "#7FAE6A")
            ellipse(CGPoint(x: 560, y: 548), CGSize(width: 520, height: 96), "#6FB1D6")
            for (x, y, height) in [(110.0, 560.0, 150.0), (190, 590, 120), (850, 590, 160)] {
                fill([CGPoint(x: x - height * 0.27, y: y), CGPoint(x: x, y: y - height), CGPoint(x: x + height * 0.27, y: y)], "#3F7049")
            }
        }
    }

    /// Topf mit Kräutern.
    ///
    /// - Returns: JPEG, 720 × 720 Bildpunkte.
    static func herbs() -> Data {
        jpeg(CGSize(width: 720, height: 720)) {
            fill([CGPoint(x: 0, y: 0), CGPoint(x: 720, y: 0), CGPoint(x: 720, y: 720), CGPoint(x: 0, y: 720)], "#F4EFE1")
            ellipse(CGPoint(x: 360, y: 640), CGSize(width: 420, height: 50), "#E2D9C3")
            for (angle, length, hex) in [(-0.75, 250.0, "#6FA05A"), (0.75, 250, "#6FA05A"), (-0.38, 330, "#4F8A4C"), (0.38, 330, "#4F8A4C"), (0, 370, "#3F7A45")] {
                let direction = CGPoint(x: sin(angle), y: -cos(angle))
                fill([
                    CGPoint(x: 354, y: 420), CGPoint(x: 366, y: 420),
                    CGPoint(x: 362 + direction.x * length, y: 420 + direction.y * length), CGPoint(x: 358 + direction.x * length, y: 420 + direction.y * length),
                ], hex)
                for part in stride(from: 0.35, through: 1.0, by: 0.16) {
                    let spot = CGPoint(x: 360 + direction.x * length * part, y: 420 + direction.y * length * part)
                    for side in [-1.0, 1.0] {
                        let turn = angle + side * 0.95
                        ellipse(CGPoint(x: spot.x + sin(turn) * 30, y: spot.y - cos(turn) * 30), CGSize(width: 26, height: 64), angle: turn, hex)
                    }
                }
            }
            fill([CGPoint(x: 230, y: 440), CGPoint(x: 490, y: 440), CGPoint(x: 450, y: 640), CGPoint(x: 270, y: 640)], "#C8693D")
            fill([CGPoint(x: 212, y: 400), CGPoint(x: 508, y: 400), CGPoint(x: 502, y: 460), CGPoint(x: 218, y: 460)], "#DB7C4B")
        }
    }
}
#endif
