# Schreibwerk v0.0.5 – Entwicklungsdokumentation

Stand: 12.12.2026. Textfelder, Bilder, PDF-Seiten und der Export als PDF.

## Inhalt der Version

| Bereich | Neu |
|---|---|
| Textfelder | Einfügen, tippen, verschieben, Größe ändern, Schriftgröße und Farbe, löschen; das Feld wächst mit dem Text |
| Bilder | Aus der Fotomediathek oder aus Dateien einfügen, verschieben, Größe ändern (Seitenverhältnis bleibt), löschen |
| PDF-Seiten | PDF-Datei als Seiten einfügen (jede in ihrer Größe), darauf schreiben und markieren |
| Export | Ganze Notiz als PDF: Papier, PDF-Hintergrund als Vektor, Text als Text, Bilder, Handschrift |
| Seitenzeichner | `PageRenderer` zeichnet eine Seite für Vorschau, Texterkennung und Export gleich |

## Entscheidungen

- **Elemente liegen unter der Handschrift.** Im Modus „Textfelder und Bilder“ (iPad) bzw. immer auf dem iPhone liegen sie zum Bearbeiten obenauf.
- **Einfügen über das Menü, nicht per Tipp auf die Seite** – ein versehentlicher Tipp legt so kein Textfeld an. Ein leer gebliebenes Textfeld verschwindet, sobald es nicht mehr gewählt ist.
- **Die Eingabe in einem neuen Textfeld beginnt kurz verzögert**, weil das schließende Menü der Eingabe sonst die Tastatur nimmt.
- **Bilder werden als JPEG im Anhangsordner der Notiz abgelegt**; Anhänge ohne Verweis werden beim Löschen von Seiten aufgeräumt.
- **PDF-Seiten behalten ihre Größe**; das Papierformat lässt sich dort nicht ändern. Die PDF-Datei liegt einmal im Anhangsordner, jede Seite verweist auf ihre Seitennummer.
- **Export:** Die PDF-Seite wird als Vektor gezeichnet, Textfelder als Text (durchsuchbar), die Handschrift als Bild mit dreifacher Auflösung – PencilKit gibt Striche nicht als Vektoren aus.

- **Bedienungshilfen:** Die PencilKit-Fläche gibt ihre Unteransichten nicht an die Bedienungshilfen weiter. Die Seitenansicht nennt Textfelder, Bilder und die Griffe des gewählten Elements deshalb selbst – damit sind sie für VoiceOver und für die Oberflächentests erreichbar.
- **Der Stand enthält bereits die Grundlagen der Suche** (Texterkennung, Suchkern); beschrieben und fertiggestellt werden sie mit 0.0.6.

## Tests

App: Textfelder und Bilder (auswählen, tippen, verschieben, Größe, Griffe, löschen), Seitenzeichner mit Pixelprobe, PDF-Hilfen, Export (Seitenzahl, Größen, Text), Bilder und PDF im Modell der Notiz, Vermittlung zwischen Fläche und Modell.
Oberfläche: Textfeld einfügen, tippen, Schrift und Farbe ändern, verschieben, Größe ändern, löschen; Export öffnet das Teilen-Blatt.

## Bekannte Grenzen

- Die Auswahl von Fotos und Dateien über die Dialoge des Systems wird nicht automatisch geprüft; geprüft ist die Übernahme der gewählten Daten.
- Textfelder haben eine Schriftart; Fett, Kursiv und Listen fehlen.
- Griffe der Elemente werden beim Herauszoomen klein.
