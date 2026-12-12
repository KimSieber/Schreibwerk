# Schreibwerk v0.1 – Entwicklungsdokumentation

Stand: 12.12.2026. Abschluss des ersten Umfangs „Notizen und Bibliothek“: Gesamtprüfung auf iPad und iPhone, Lücken in Tests und Dokumentation geschlossen.

## Inhalt der Version

| Bereich | Neu |
|---|---|
| Einfügen | `EditorInsertion` bündelt das Einfügen von Bildern und PDF-Dateien; damit ist es ohne Oberfläche prüfbar |
| Apple Pencil | Die Weitergabe der Gesten läuft über `PageCanvasView.reportPencil` und ist damit prüfbar |
| Suche | Kommt durch die Texterkennung Text hinzu, wird eine laufende Suche wiederholt |
| Werkzeuge | `Werkzeuge/Doku/doku_pruefen.py` prüft Dateikopf und Beschreibung jeder Funktion |
| Dokumentation | Gesamtkonzept auf den Stand 0.1 gebracht (Seiteneditor, Suche, Bedienungshilfen, bekannte Grenzen) |

## Umfang von 0.1 im Überblick

- Bibliothek: Notizbücher mit Einband, lose Notizen, Ordner, Sortierung, Papierkorb mit Wiederherstellen
- Seiten: vier Lineaturen, mehrere Formate, Papier je Seite, Seitenübersicht (hinzufügen, duplizieren, verschieben, löschen)
- Schreiben (iPad): acht Stiftarten mit Farbe und Stärke, eigene Stiftleiste, Farbspeicher, runde Stiftpalette, Radierer, Lasso, Lineal, Formenerkennung, Gesten am Apple Pencil
- Textfelder, Bilder, PDF-Seiten; Export als PDF
- Suche über Titel, Handschrift, Textfelder und PDF-Text
- Ablage in einem frei wählbaren Ordner, offenes Format, Zusammenführen von Konfliktkopien
- iPhone: alles außer der Stifteingabe; Deutsch und Englisch; helles und dunkles Erscheinungsbild

## Prüfung

- Automatische Tests auf dem iPad-Simulator (Querformat) und dem iPhone-Simulator; die Zahlen des Abschlusslaufs stehen unten.
- Jede benannte Funktion wird von mindestens einem Test ausgeführt. Ausnahmen: die beiden Einsprungpunkte für Gesten am Apple Pencil, weil sich deren Systemereignisse nicht nachbilden lassen (ihre Logik liegt in `reportPencil` und ist geprüft), und die Übergabe aus der Foto- und Dateiauswahl des Systems an `EditorInsertion` (das Einfügen selbst ist geprüft).
- Dokumentation: jede Datei mit Kopf, jede Funktion beschrieben (Prüfskript ohne Befund); alle Texte der Oberfläche übersetzt (Prüfskript ohne Befund).

| Lauf | Tests | Ergebnis | Zeilenabdeckung |
|---|---|---|---|
| iPad Pro 13″ (Simulator, Querformat) | 135 Einzeltests (App 61, Kern 62, Erscheinungsbild 12) und 7 Oberflächentests | alle bestanden | 97,0 % |
| iPhone 18 Pro (Simulator) | dieselben; der Schreibtest der Oberfläche wird übersprungen | alle bestanden | 93,7 % |
| nur Einzeltests, ohne Oberflächentests | 135 | alle bestanden | 91,4 % |

Die Version für die Veröffentlichung (Release-Bau, Archiv) entsteht erst beim Archivieren in Xcode; die automatischen Läufe nutzen den Entwicklungsbau.

## Manuell zu prüfen (auf echten Geräten)

- Schreibgefühl mit dem Apple Pencil: Latenz, Druck, Neigung, die acht Stiftarten
- Doppeltippen und Drücken am Apple Pencil mit den Belegungen aus den Einstellungen
- Formenerkennung mit ruhig gehaltenem Stift
- Handschrifterkennung und Suche mit eigener Schrift
- Ablage in einem Cloud-Ordner: Ordner wählen, auf dem zweiten Gerät denselben Ordner wählen, Abgleich
- Fotos aus der Mediathek und Dateien aus der Dateien-App einfügen
- Englische Oberfläche (Gerätesprache Englisch)

## Bekannte Grenzen

Siehe Gesamtkonzept, Abschnitt 7.
