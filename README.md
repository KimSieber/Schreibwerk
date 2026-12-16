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
| `Werkzeuge/` | Hilfsskripte (Bau- und Prüfbrücke, String-Katalog, Prüfung der Quelltext-Dokumentation) |

## Stand

Version 0.3 (im Simulator auf iPad und iPhone geprüft):

- **Notizen und Bibliothek:** Notizbücher mit Einband, lose Notizen, Ordner und Papierkorb; Seiteneditor mit acht Stiftarten, Radierer, Lasso, Lineal und Formenerkennung; Textfelder, Bilder und PDF-Seiten; Suche über Handschrift und Text mit Fundstellen auf der Seite; Export als PDF.
- **Aufträge und Lupe:** Aufträge und Delegationen als Zeichen am Seitenrand, Auftragsliste als erste Seite des Notizbuchs; Lupenleiste zum Schreiben in Vergrößerung (iPad); optionale Sperre über die Anmeldung des Geräts.
- **Whiteboard:** Fläche ohne Seitenrand zum Schreiben, mit Textfeldern, Bildern, kleiner Übersicht und Export als PDF.
- **Mindmap:** Knoten mit Text oder Handschrift, selbsttätige Anordnung, freie Handschrift daneben, Export als PDF und als Text.
- **Zeichnen lernen:** eigene Vorlagen aus Grundformen zum Nachzeichnen – Schritt für Schritt, Durchpausen, Frei üben; dieselben Vorlagen als Symbole in Notiz, Whiteboard und Mindmap.

Auf dem iPhone alles außer der Stifteingabe. Bekannte Grenze: Der Abgleich einer geöffneten Notiz zwischen zwei Geräten über einen Cloud-Ordner funktioniert auf echten Geräten noch nicht zuverlässig; die Behebung ist für Version 0.4 geplant.

## Bauen und Prüfen

Projekt `Schreibwerk.xcodeproj` in Xcode öffnen, Schema „Schreibwerk“ wählen, mit ⌘U alle Tests samt Abdeckungsmessung ausführen.

## Dokumentation

- [Gesamtkonzept](Documentation/Schreibwerk_Gesamtkonzept.md)
- Entwicklungsdokumentation je Version unter `Documentation/`
