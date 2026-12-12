# Schreibwerk v0.0.4 – Entwicklungsdokumentation

Stand: 12.12.2026. Der Seiteneditor: Schreiben mit Stiften, Radierer, Lasso, Lineal, Formenerkennung, Papier und Seiten.

## Inhalt der Version

| Bereich | Neu |
|---|---|
| Zeichenfläche | `PageCanvasView`: PencilKit-Fläche über dem Blatt (Papier in Seitenkoordinaten), Zoomen und Verschieben, Einpassen in die Breite |
| Stiftleiste | Eigene Stifte („Meine Stifte“) in acht Arten mit Farbe und Stärke; hinzufügen, ändern, entfernen; Farbspeicher; Radierer (ganze Striche oder punktgenau), Lasso, Lineal, Formenerkennung, Fingerzeichnen |
| Stiftpalette | Runde Palette mit Stiften, Farben, Stärke, Rückgängig und Wiederholen; über die Leiste oder eine Geste am Apple Pencil |
| Apple Pencil | Doppeltippen und Drücken frei belegbar (Palette, Radierer, voriges Werkzeug, Rückgängig, nichts) |
| Formenerkennung | Kern: Linie, Pfeil, Kreis/Ellipse, Rechteck, Dreieck aus einem Strich, der mit ruhig gehaltenem Stift endet |
| Seiten | Blättern, neue Seite, Seitenübersicht mit Vorschauen; duplizieren, verschieben, löschen; Papier je Seite (Lineatur, Format) |
| Speichern | Kurz verzögert nach jeder Änderung; sofort beim Seitenwechsel, Schließen und Wechsel in den Hintergrund; Vorschaubild je Seite |
| Kern | `ToolboxState`, `HoldTracker`, `ShapeRecognizer`, `ShapeGeometry`, `LibraryStore.removeRecognizedText` |

## Entscheidungen

- **PencilKit als Zeichenfläche** – geringe Latenz, Druck und Neigung, Tinten des Systems. Darüber liegen eine eigene Stiftleiste und eigene Funktionen.
- **Zeichnungen in Seitenkoordinaten.** Zoomstufe 1 heißt ein Bildschirmpunkt je Seitenpunkt; das Blatt wird mit der Zoomstufe skaliert und nach dem Zoomen in passender Auflösung neu gezeichnet.
- **Die Fläche ist immer hell dargestellt**, sonst färbte das System Tinten im dunklen Erscheinungsbild um.
- **Eine Seite zur Zeit**, Blättern über die Leiste am unteren Rand. Das hält die Fläche schnell und den Speicherbedarf klein.
- **Formenerkennung nur bei ruhig gehaltenem Stift** am Strichende (0,45 s). Dafür werden die Berührungen selbst mitverfolgt; die Zeitangaben der Striche reichen dafür nicht verlässlich. „Rückgängig“ bringt den handgezeichneten Strich zurück.
- **Saubere Formen als dicht belegte Punktfolgen mit dreifachen Ecken**, damit die Glättung der Zeichenfläche Ecken nicht abrundet.
- **Stärken als Anteil 0 bis 1**, umgerechnet auf den zulässigen Bereich der jeweiligen Tinte.
- **Stiftleiste je Gerät gespeichert** (Einstellungen des Geräts), nicht in der Ablage – Werkzeuge sind Gerätesache.
- **Zurück-Geste über der Inhaltsfläche ruht im Editor.** Ein waagerechter Strich würde sonst die Notiz schließen. Wischen vom Rand und der Zurück-Knopf bleiben.
- **Geöffnete Notiz bekommt die ganze Breite**; die Seitenleiste blendet sich aus.
- **iPhone:** keine Stifteingabe; die Stiftleiste entfällt.
- **Seitenbeschreibung gilt sofort im Speicher** und wird nacheinander geschrieben, immer der jüngste Stand. So bauen rasch aufeinanderfolgende Änderungen aufeinander auf.

## Tests

Kern: Stiftleiste (Werkzeuge, Stifte, Farbspeicher, Speicherung mit Reparatur), ruhig gehaltener Stift, Formenerkennung mit verwackelten Strichen und Gegenbeispielen, Punktfolgen der Formen.
App: Tinten und Werkzeuge, Zeichenfläche (Laden, Einpassen, Werkzeug, Formenerkennung mit Rückgängig, Zurück-Geste), Modell der geöffneten Notiz (Öffnen, Speichern, verzögertes Speichern, Seitenaktionen, Papier), Aufbau der Leisten.
Oberfläche: Schreiben, Stifte wechseln, Stift-Einstellungen, Radierer, Lasso, Stiftpalette, Rückgängig; Seiten, Papier, Übersicht.

## Bekannte Grenzen

- Druck, Neigung, Latenz und die Gesten am Apple Pencil lassen sich nur am echten Gerät beurteilen.
- Wird dieselbe Seite gleichzeitig auf zwei Geräten bearbeitet, sieht der offene Editor die fremde Änderung erst nach dem erneuten Öffnen.

## Hinweis zum Stand im Repository

Die Version 0.0.4 hat keine eigene Marke im Repository: Seiteneditor (0.0.4) und Seitenelemente (0.0.5) wurden zusammen geprüft und gemeinsam unter `v0.0.5` abgelegt.
