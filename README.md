# Schreibwerk

Notizen und Notizbücher für iPad und iPhone – handschriftlich mit dem Apple Pencil, ergänzt um Text, Bilder, Formen, Notizzettel und PDF-Seiten. Schreibwerk gehört zur „…werk“-Familie und teilt deren Erscheinungsbild.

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
| `Werkzeuge/` | Hilfsskripte: Prüflauf, String-Katalog, Prüfung der Quelltext-Dokumentation, Vorlagen für „Zeichnen lernen“, App-Symbol, Bildschirmfotos |

## Stand

Version 0.7.1 (Marke `v0.7.1`, im Simulator geprüft), das erste Update der Version im App Store. Der Funktionsumfang:

- **Notizen und Bibliothek:** Notizbücher mit Einband und eigenem Einbandbild, lose Notizen, Ordner und Papierkorb; Seiteneditor mit acht Stiftarten, Radierer, Lineal und Formenerkennung; Textfelder, Bilder und PDF-Seiten; Suche über Handschrift und Text mit Fundstellen auf der Seite; erkannter Text zum Ansehen und Kopieren; Export als PDF.
- **Stiftleiste und Auswahl:** Stifte durch Halten und Verschieben umordnen; die Leiste kürzt bei wenig Platz von rechts ins Menü „Mehr“. Eigene Auswahl mit Rahmen und Griffen: verschieben, Größe ändern, duplizieren, kopieren, ausschneiden, löschen.
- **Aufträge und Lupe:** Aufträge und Delegationen als gemalte Zeichen am Seitenrand, Auftragsliste als erste Seite des Notizbuchs, sobald es Aufträge gibt; Lupenleiste zum Schreiben in Vergrößerung (iPad); optionale Sperre über die Anmeldung des Geräts.
- **Whiteboard:** Fläche ohne Seitenrand zum Schreiben, mit Textfeldern, Bildern, kleiner Übersicht als Miniatur des Inhalts und Export als PDF.
- **Mindmap:** Knoten mit Text, Handschrift oder Bild, selbsttätige Anordnung, freie Handschrift daneben, Export als PDF und als Text.
- **Zeichnen lernen:** mitgelieferte Vorlagen aus Grundformen zum Nachzeichnen – Schritt für Schritt, Durchpausen, Frei üben – und als Symbole in Notiz, Whiteboard und Mindmap, eingefügt an der getippten Stelle. Dazu eigene Vorlagen aus einem frei gewählten Ordner: Jeder Unterordner ist eine Rubrik, jedes Bild eine Vorlage zum Durchpausen und freien Üben.
- **Abgleich zwischen Geräten:** Ordner werden vor dem Lesen aufgefrischt; Bibliothek, Notiz, Whiteboard und Mindmap übernehmen Änderungen anderer Geräte beim Öffnen und bei der Rückkehr in die App. Was noch nicht geladen ist, zeigt die App als „Wird geladen …“ und überschreibt es nicht. Abgleichprotokoll und Abgleichprüfung in den Einstellungen.
- **PDF-Dokumente:** große Dateien, etwa eingescannte Notizbücher, in der Bibliothek ablegen, ansehen und durchsuchen.
- **Neu in 0.6:** Nach einer Unterbrechung geht es an derselben Stelle weiter; Handballenschutz in drei Stufen; blättern mit dem Finger; Seiten aus einem Notizbuch herauslösen und hinzufügen, wahlweise verschoben oder kopiert; Formen mit Füllung; Notizzettel mit eigener Handschrift; Handschrifterkennung aus den Strichen (ab iOS und iPadOS 27); weniger Arbeit im Hintergrund.
- **0.6.1 – Stabilität:** Zoomen mit zwei Fingern bleibt stehen, Blättern mit dem Finger setzt nicht mehr aus; Handschrift, die ein Gerät nicht lesen kann, bleibt unverändert erhalten; ein gescheiterter Ordnerwechsel lässt den bisherigen Ordner in Kraft; was noch nicht geladen ist, erscheint nicht als leer; exportierte Dateien werden nach dem Teilen entfernt. Die Sperre schützt den Blick in die App, sie verschlüsselt keine Dateien.
- **0.6.2 – für den App Store:** Datenschutz-Manifeste für App und Kern (es werden keine Daten erfasst), neue Bildschirmfotos.
- **Neu in 0.7:** mehrere Seiten auswählen und gemeinsam löschen, kopieren oder verschieben; weicher Übergang beim Blättern mit dem Finger; Auftragsliste mit einer Zeile je Auftrag und Spalten für die Wochentage; runde Stiftpalette mit Notizzettel, Formen und Radierer, auch auf Notizzetteln; Bedienzeile von Whiteboard und Mindmap oben; Herauszoomen auf dem Whiteboard und Stiftwahl mit dem Apple Pencil verbessert; die Ablage wird nur noch beim Öffnen geprüft.
- **0.7.1 – Nachtrag:** Herauszoomen auf Whiteboard und Mindmap mit weit gespreizten, flach aufliegenden Fingern – zwei Finger, die kurz nacheinander aufsetzen, sind eine Geste und werden vom Handballenschutz nicht mehr verworfen.

Auf dem iPhone alles außer der Stifteingabe. Der Abgleich über einen Cloud-Ordner ist auf iPad und iPhone mit einem Anbieter geprüft: Neue Dokumente und Änderungen in einem Dokument kommen in beiden Richtungen an. Bekannte Grenze: Andere Anbieter sind ungeprüft.

## Bauen und Prüfen

Projekt `Schreibwerk.xcodeproj` in Xcode öffnen, Schema „Schreibwerk“ wählen, mit ⌘U alle Tests samt Abdeckungsmessung ausführen.

Der vollständige Prüflauf – Dialogverzeichnis, Dokumentations- und Textprüfung, Datenschutz-Manifeste, Gegenprobe zum Dateiformat, Release-Archiv, alle Tests auf einem iPad- und einem iPhone-Simulator, Abdeckung:

```
Werkzeuge/Pruefung/pruefen.sh "<iPad-Simulator>" "<iPhone-Simulator>" [Ergebnisordner]
```

Die Datenschutz-Manifeste (`PrivacyInfo.xcprivacy`) prüft `Werkzeuge/Pruefung/datenschutz_pruefen.py` auch einzeln gegen den Quelltext; mit `--archiv <Schreibwerk.app>` gegen einen Release-Bau.

Gebaut und geprüft wird mit:

| Werkzeug | Version | Wofür |
|---|---|---|
| Xcode | 27.2 (iOS-27.2-Simulatoren) | Bauen, Tests, Archiv |
| Python | 3.14 | Prüfwerkzeuge unter `Werkzeuge/` (nur Standardbibliothek) |
| Pillow | 13.0.0 | nur für die Werkzeuge, die Bilder schreiben: Bildschirmfotos und Übersichtsbogen der Vorlagen |

Pillow steht mit fester Version und Prüfsummen in `Werkzeuge/requirements.txt`. `Werkzeuge/umgebung.sh` richtet dafür eine eigene Python-Umgebung im Projektordner ein (`Werkzeuge/.venv`, nicht versioniert); systemweit wird nichts installiert. Der Prüflauf schreibt die Versionen, mit denen er lief, als `versionen.txt` in seinen Ergebnisordner.

## Dokumentation

- [Gesamtkonzept](Documentation/Schreibwerk_Gesamtkonzept.md)
- [Dateiformat](Documentation/Dateiformat.md)
- Entwicklungsdokumentation je Version unter `Documentation/`
