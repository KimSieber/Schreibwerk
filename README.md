# Schreibwerk

Notizen und Notizbücher für iPad und iPhone – handschriftlich mit dem Apple Pencil, ergänzt um Text, Bilder und PDF-Seiten. Schreibwerk gehört zur „…werk“-Familie und teilt deren Erscheinungsbild.

- **Plattform:** iPadOS und iOS ab Version 26, Swift und SwiftUI
- **Sprachen:** Deutsch und Englisch
- **Daten:** offenes Dateiformat in einem frei wählbaren Ordner (auch bei einem Cloud-Anbieter der Dateien-App); kein eigener Server, kein Konto
- **Lizenz:** MIT

## Aufbau

| Ordner | Inhalt |
|---|---|
| `Schreibwerk/` | App: Oberfläche und Anbindung an PencilKit, PDFKit, Vision |
| `Pakete/SchreibwerkKern/` | Kern: Datenmodell, Dateiformat, Ablage, Regeln (ohne Oberfläche) |
| `Pakete/WerkDesign/` | gemeinsames Erscheinungsbild der „…werk“-Apps |
| `SchreibwerkTests/`, `SchreibwerkUITests/` | Tests der App und der Oberfläche |
| `Documentation/` | Gesamtkonzept und Entwicklungsdokumentation je Version |
| `Werkzeuge/` | Hilfsskripte (Bau- und Prüfbrücke, String-Katalog) |

## Bauen und Prüfen

Projekt `Schreibwerk.xcodeproj` in Xcode öffnen, Schema „Schreibwerk“ wählen, mit ⌘U alle Tests samt Abdeckungsmessung ausführen.

## Dokumentation

- [Gesamtkonzept](Documentation/Schreibwerk_Gesamtkonzept.md)
- Entwicklungsdokumentation je Version unter `Documentation/`
