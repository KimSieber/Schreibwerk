# Schreibwerk v0.0.2 – Entwicklungsdokumentation

Stand: 12.12.2026. Datenmodell, Dateiformat und Ablage im Kern. Die App selbst ist gegenüber 0.0.1 unverändert.

## Inhalt der Version

| Bereich | Neu |
|---|---|
| Modell | Notiz (`NoteMetadata`), Seite (`PageMetadata` mit Textfeldern, Bildern, PDF-Hintergrund), Ordner (`LibraryFolder`), Papiereinstellung |
| Format | Formatversion 1, Kennzeichnungsdatei, lesbares JSON (eingerückt, sortierte Schlüssel, ISO-8601-Zeitpunkte) |
| Ablage | `LibraryStore`: vorbereiten, Bibliothek laden, Ordner, Notizen, Seiten, Handschrift, erkannter Text, Vorschau, Anhänge; Kopieren in eine andere Ablage |
| Dateizugriff | `FileAccess`: koordinierte Zugriffe, vollständiges Schreiben über Zwischendatei |
| Konflikte | `ConflictResolver`: Konfliktkopien erkennen und zusammenführen |
| Bibliothek | `LibrarySnapshot`: Bereiche, Sortierung, Zähler, freie Titel |
| Werkzeuge | Werkbank-Aktion `aufraeumen` |

## Dateiformat (Version 1)

```
<Ablage>/
  schreibwerk.json                    Kennzeichnung: formatVersion, createdAt
  Ordner/<Kennung>.json               Ordner: name, colorHex, Zeitpunkte
  Notizen/<Kennung>/
    notiz.json                        Art, Titel, Einbandfarbe, Ordner, Zeitpunkte,
                                      Papierkorb, Reihenfolge der Seiten, Papier für neue Seiten
    Seiten/<Kennung>/
      seite.json                      Papier, Größe, PDF-Hintergrund, Elemente
      zeichnung.data                  Handschrift (PencilKit)
      text.txt                        erkannter Text
      vorschau.jpg                    Vorschaubild
    Anhaenge/<Name>                   Bilder und PDF-Dateien
```

Kennungen sind UUIDs. Maße sind Seitenkoordinaten in Punkt mit Ursprung oben links. Unbekannte Schlüssel werden beim Lesen übergangen; Daten mit höherer Formatversion werden nicht gelesen, sondern gemeldet.

## Entscheidungen

- **Ordnernamen sind Kennungen, nicht Titel.** Ein Umbenennen verschiebt so keine Dateien; das vermeidet Konflikte beim Abgleich.
- **Papierkorb als Zeitpunkt in der Beschreibung**, nicht als Verschieben. Wiederherstellen ist damit immer möglich; endgültig gelöscht wird nur auf ausdrücklichen Wunsch.
- **Eine Notiz hat immer mindestens eine Seite.** Wird die letzte entfernt, entsteht eine neue leere.
- **Ordner löschen lässt die Notizen bestehen**; sie stehen danach ohne Ordner in der Bibliothek.
- **Unlesbares bricht das Laden nicht ab**, sondern wird gezählt und gemeldet.
- **Seiten, deren Ordner (noch) fehlt, werden übergangen, aber nicht aus der Notiz entfernt** – der Abgleich kann noch laufen. Seitenordner, die in der Notiz fehlen, werden ans Ende aufgenommen.
- **Anhänge werden nur aufgeräumt, wenn alle Seiten der Notiz lesbar sind.**
- **Konflikte:** Erkennung am Dateinamen unabhängig vom Anbieter. Beschreibungen: jüngerer Stand gewinnt, Seiten bzw. Elemente des älteren werden ergänzt. Handschrift: strichweise Vereinigung durch die App. Abgeleitete Dateien werden verworfen und neu erzeugt. Nicht Auflösbares bleibt liegen.
- **Zeitpunkte werden hereingereicht**, damit das Verhalten in Tests festliegt.

## Tests

SchreibwerkKernTests: 39 Tests in 6 Gruppen (Papier, Datenmodell, Dateizugriff, Ablage, Konfliktkopien, Bibliotheksstand). Alle Dateien des Kerns liegen über 90 % Zeilenabdeckung.

## Bekannte Grenzen

- Ein auf einem Gerät radierter Strich kann nach dem Zusammenführen zweier Stände wieder erscheinen.
- Konfliktkopien ganzer Ordner (statt einzelner Dateien) werden nicht zusammengeführt.
