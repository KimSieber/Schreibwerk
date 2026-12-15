# Schreibwerk – Gesamtkonzept

Stand: Version 0.2 (14.12.2026). Dieses Dokument beschreibt Ziel, Umfang, Architektur und Grundsatzentscheidungen. Es wird mit jeder Version fortgeschrieben; was sich je Version geändert hat, steht in der jeweiligen Entwicklungsdokumentation.

## 1. Ziel

Schreibwerk ist eine Notiz-App für das iPad mit Apple Pencil, nutzbar auch auf dem iPhone. Sie bietet Notizbücher und lose Notizen mit Handschrift, Text, Bildern und PDF-Seiten, geordnet in einer Bibliothek mit Ordnern. Die Daten gehören dem Nutzer: Sie liegen in einem offenen Format in einem Ordner seiner Wahl.

Leitlinien für jede Entscheidung, in dieser Reihenfolge: Stabilität, Funktionalität, Bedienbarkeit. Komfort und Unterstützung des Nutzers gehen vor; ein Weg wird nicht gewählt, nur weil er einfacher umzusetzen ist.

## 2. Umfang

### 2.1 Version 0.1 – Notizen und Bibliothek

- Bibliothek: Notizbücher mit Einband, lose Notizen, Ordner, Papierkorb mit Wiederherstellen
- Seiten: Lineatur blanko, liniert, kariert, gepunktet; mehrere Formate; Papier je Seite wählbar
- Stifte: Füller, Fineliner, Kugelschreiber, Bleistift, Buntstift, Aquarell, Textmarker, Kalligrafiefeder – jeweils mit Farbe und Stärke; eigene Stiftleiste mit Lieblingsstiften; Farbspeicher
- Radierer, Lasso, Lineal, Formenerkennung (Linie, Kreis, Rechteck, Dreieck, Pfeil)
- Textfelder und Bilder auf der Seite
- PDF als Seiten einfügen, darauf schreiben und markieren
- Handschriftsuche über die Texterkennung auf dem Gerät
- Export als PDF
- iPhone: alles außer Stifteingabe – Bibliothek verwalten, suchen, Seiten ansehen, Text, Bilder und PDFs ergänzen, exportieren
- Sprachen: Deutsch und Englisch

### 2.2 Version 0.2 – Testbefunde und Erweiterungen

- Geöffnete Notiz übernimmt Änderungen anderer Geräte: Titel, Papier und Seitenfolge sofort, Handschrift strichweise, Textfelder und Bilder je Element; Rückfragen, wenn die Notiz woanders gelöscht oder in den Papierkorb gelegt wurde
- Suchtreffer werden auf der Seite hervorgehoben, mit Leiste zum Weiterblättern von Fundstelle zu Fundstelle
- Seitenübersicht im Notizbuch: Leiste am Rand (iPad im Querformat) oder Raster; Seiten verschieben, einfügen, duplizieren, löschen
- Auftragsliste: Aufträge und Delegationen als Zeichen am Seitenrand, erfasst über die Stiftpalette, mit Datum, Notiz, Empfänger und Erledigungsvermerk; je Notiz Listen der Aufträge und Delegationen
- Lupenleiste (iPad): Schreibstreifen am unteren Rand, der einen Rahmen des Blatts vergrößert zeigt und beim Schreiben von selbst weiterrückt
- Optionale Sperre mit Face ID, Touch ID oder Gerätecode
- Hinweis zum Cloud-Anbieter bei der Ordnerwahl; Kontakt, Webseite und Copyright in „Über Schreibwerk“; neues App-Symbol

### 2.3 Spätere Versionen (eingeplant)

Stand der Planung: 15.12.2026.

| Version | Inhalt |
|---|---|
| 0.3 | Befunde aus dem Test von 0.2, Whiteboard (Fläche ohne Seitengrenzen), Mindmap, Zeichnen lernen (Bildvokabular zum Nachzeichnen und Üben) |
| 0.4 | Abgleich zwischen Geräten: Übernahme fremder Änderungen in die geöffnete Notiz auf echten Geräten |
| später | Zeichenblatt mit Ebenen, Tagesseiten mit Datum und Feiertagen, Monats- und Wochenansicht, Ziele, Zuordnung von Aufträgen zu Wochentagen, Veröffentlichung im App Store |

Nicht mehr vorgesehen: Lernen (Lernkarten, Vokabeln, Quiz, Mitrechnen), Termine aus dem Gerätekalender, Zeichenkurs nach Vorbild, Freundebuch, Spiele, eigene Mac-Version (die iPad-App läuft auf Macs mit Apple-Chip).

Die Architektur (Abschnitt 4) ist so geschnitten, dass diese Bereiche als weitere Dokumentarten und Ansichten hinzukommen, ohne das Dateiformat zu brechen.

## 3. Rahmen

- Swift und SwiftUI; PencilKit für die Stifteingabe, PDFKit für PDF, Vision für die Texterkennung
- iPadOS und iOS ab Version 26
- Kein Server, kein Konto, keine Werbung, kein Tracking; alle Erkennung läuft auf dem Gerät
- Veröffentlichung im App Store ohne Bezahlmodell; Quelltext unter MIT-Lizenz
- Öffentliche Dokumente enthalten keine persönlichen Bezüge und keine lokalen Pfade

## 4. Architektur

### 4.1 Drei Schichten

| Schicht | Ort | Aufgabe | Abhängigkeiten |
|---|---|---|---|
| Erscheinungsbild | `Pakete/WerkDesign` | Farben, Abstände, Rundungen, Bewegungen, Bausteine der „…werk“-Apps | SwiftUI |
| Kern | `Pakete/SchreibwerkKern` | Datenmodell, Dateiformat, Ablage im Ordner, Konflikte und Abgleich, Suche mit Fundstellen, Aufträge, Geometrie (Papiermuster, Formenerkennung, Rechenwerk der Lupe) | Foundation, CoreGraphics |
| App | `Schreibwerk/` | Ansichten, Ansichtsmodelle, Anbindung an PencilKit, PDFKit, Vision, Fotos | Kern, Erscheinungsbild, Systemframeworks |

Der Kern kennt keine Oberfläche und keine Apple-Frameworks außer Foundation und CoreGraphics. Dadurch ist er vollständig automatisch prüfbar und später für eine Mac-Version unverändert nutzbar. Zeichnungen behandelt der Kern als undurchsichtige Daten; nur die App weiß, dass es PencilKit-Zeichnungen sind.

### 4.2 Pakete und Xcode-Projekt

Erscheinungsbild und Kern liegen als Swift-Pakete im üblichen Aufbau unter `Pakete/` (je `Package.swift`, `Sources/`, `Tests/`) und lassen sich so von anderen Projekten einbinden. Das Xcode-Projekt von Schreibwerk baut dieselben Quellordner als eigene Framework-Ziele mit je einem Testziel. Grund: Nur so laufen alle Tests in einem Durchgang und die Abdeckung wird für App, Kern und Erscheinungsbild gemeinsam gemessen. Die Projektordner sind mit dem Dateisystem synchronisiert; neue Dateien gehören ohne Eintrag in der Projektdatei zum jeweiligen Ziel.

### 4.3 Erscheinungsbild als eigenes Paket

`WerkDesign` ist aus dem Erscheinungsbild von Mailwerk abgeleitet: getönte Fläche (hell Nebelblau, dunkel Nachtblau), Karten darauf, Akzentblau, Kreisknöpfe, feste Stufen für Abstände und Rundungen, zwölf Kennfarben. Das Paket enthält keine Texte und keine App-Logik und kann von weiteren Apps der Familie übernommen werden.

### 4.4 Daten: offenes Format im frei wählbaren Ordner

Entscheidung: Die Daten liegen als Dateien in einem Ordner, den der Nutzer wählt. Ohne Wahl ist es der Dokumentenordner der App, der in der Dateien-App sichtbar ist. Wählt der Nutzer einen Ordner bei einem Cloud-Anbieter der Dateien-App, übernimmt dieser Anbieter den Abgleich zwischen den Geräten. Schreibwerk selbst spricht mit keinem Cloud-Dienst.

Folgen für das Format:

- **Eine Datei je kleinster Einheit.** Jede Notiz ist ein eigener Ordner; jede Seite hat darin eigene Dateien (Beschreibung, Zeichnung, erkannter Text, Vorschau). So ändern zwei Geräte selten dieselbe Datei.
- **Lesbar ohne Schreibwerk.** Beschreibungen sind JSON, erkannter Text ist reiner Text, Vorschauen und Anhänge sind übliche Bild- und PDF-Dateien.
- **Konflikte werden erkannt und aufgelöst.** Legt der Anbieter Konfliktkopien an, führt Schreibwerk sie zusammen: Zeichnungen strichweise, Beschreibungen nach dem jüngeren Stand; nichts geht stillschweigend verloren.
- **Versionsnummer des Formats** in jeder Beschreibung, damit spätere Versionen ältere Daten sicher lesen.

- **Neues kommt als weitere Datei hinzu.** Seit 0.2 liegen neben der Seite die Rahmen der erkannten Wörter (`rahmen.json`) und bei der Seite je Auftrag eine Datei (`Auftraege/<UUID>.json`). Die Formatversion bleibt 1: Eine ältere App übergeht diese Dateien und lässt sie unberührt.
- **Geschrieben wird nur über den bekannten Stand.** Der Editor merkt sich Änderungszeit und Größe der gelesenen Dateien; hat ein anderes Gerät inzwischen geschrieben, wird zusammengeführt statt überschrieben.

Das Format im Einzelnen beschreibt die Entwicklungsdokumentation der Version, die es einführt (0.0.2; Ergänzungen in 0.2).

### 4.5 Stifteingabe

PencilKit liefert Eingabe mit geringer Latenz, Druck und Neigung sowie die Tinten des Systems. Schreibwerk legt darüber eine eigene Stiftleiste (Lieblingsstifte, Farbspeicher) und eigene Funktionen (Formenerkennung, Papier, Seitenelemente). Die Geometrie der Formenerkennung liegt im Kern.

Aufbau des Seiteneditors:

| Baustein | Aufgabe |
|---|---|
| `NoteEditorModel` | Zustand der geöffneten Notiz: Seiten, Papier, Speichern (kurz verzögert, sofort beim Blättern und Schließen), Bilder, PDF-Seiten, Export |
| `PageCanvasView` | Zeichenfläche einer Seite: Blatt, Handschrift, Zoom, Formenerkennung, Gesten am Apple Pencil |
| `PageElementsView` | Textfelder und Bilder der Seite: wählen, verschieben, Größe ändern, tippen |
| `PageRenderer`, `PDFExporter` | Zeichnen einer Seite für Vorschau, Texterkennung und PDF-Export aus einer Quelle |
| `ToolboxStore`, `PenToolbar`, `PenRing` | Stiftleiste und runde Stiftpalette; der Zustand liegt je Gerät |
| `EditorInsertion` | Einfügen von Bildern und PDF-Dateien |
| `NoteWatcher`, `DrawingMerger` | Beobachten des Notizordners und Zusammenführen mit dem Stand anderer Geräte |
| `SearchHighlight` | Fundstellen der Suche auf der Seite |
| `PageOverview` | Seitenübersicht als Leiste oder Raster |
| `AssignmentBoard`, `AssignmentMarksView`, `AssignmentWindow`, `AssignmentListView` | Aufträge: Zustand, Zeichen am Seitenrand, Fenster zum Bearbeiten, Listen |
| `LensStore`, `LensFrameView`, `LensStripView`, `LensPanel` | Lupenleiste: Zustand, Rahmen auf dem Blatt, Schreibstreifen, Knöpfe |

Es ist immer eine Seite geöffnet; geblättert wird über die Leiste am unteren Rand oder die Seitenübersicht. Zeichnungen liegen in Seitenkoordinaten und sind damit unabhängig von Gerät und Zoomstufe.

Die Lupenleiste schreibt in dieselbe Zeichnung: Ihr Streifen besteht aus eigenen PencilKit-Flächen, die einen Ausschnitt der Seite vergrößert zeigen. Jede Änderung dort wird ein Schritt der Rückgängig-Folge des Blatts; es gibt nur diese eine Folge.

### 4.6 iPhone

Dieselbe App mit angepasster Oberfläche. Ohne Stift entfällt das Schreiben und mit ihm Stiftleiste und Lupenleiste; Bibliothek, Suche mit Fundstellen, Ansehen, Seiten, Papier, Textfelder, Bilder, PDF-Seiten, Aufträge, Sperre und Export bleiben nutzbar. Die Bibliothek erscheint als Folge von Ansichten statt in Spalten.

### 4.7 Texte

Quellsprache der Oberfläche ist Deutsch; die englischen Texte stehen in `Werkzeuge/Texte/texte_en.json`, aus der der String-Katalog erzeugt wird. Ein Test stellt sicher, dass kein Text ohne Übersetzung bleibt.

### 4.8 Suche

Die Suche der Bibliothek durchsucht Titel, Textfelder, den Text von PDF-Seiten und die erkannte Handschrift. Die Handschrift erkennt Vision auf dem Gerät, im Hintergrund und nur für Seiten ohne abgelegten Text; das Ergebnis liegt als Textdatei bei der Seite und steht damit allen Geräten zur Verfügung. Vergleich und Fundstellen (ohne Groß-/Kleinschreibung und Akzente, alle Suchwörter müssen vorkommen) liegen im Kern.

Zu jedem erkannten Wort legt die Erkennung seinen Rahmen auf der Seite ab (`rahmen.json`). Öffnet man eine Notiz aus der Suche, sind die Fundstellen auf der Seite hervorgehoben; eine Leiste blättert von Fundstelle zu Fundstelle, auch über Seiten hinweg.

### 4.9 Bedienungshilfen

Bedienelemente tragen Beschriftungen für VoiceOver. Textfelder, Bilder, Zeichen der Aufträge und den Rahmen der Lupe nennt die Seitenansicht selbst, weil die PencilKit-Fläche ihre Unteransichten nicht weitergibt.

### 4.10 Sperre

Die Sperre ist freiwillig und gilt je Gerät. Sie nutzt die Anmeldung des Geräts (Face ID, Touch ID oder Code); Schreibwerk kennt und speichert kein eigenes Kennwort. Sie schützt vor dem Blick in die App, nicht die Dateien in der Ablage – die bleiben im offenen Format lesbar.

## 5. Qualität

- Jede Datei trägt einen Kopf mit Zweck, Abgrenzung und Abhängigkeiten; jede Funktion ist beschrieben.
- Automatische Tests decken jede Funktion ab; Ziel sind mindestens 90 % der Codezeilen. Kernlogik entsteht testgetrieben; Ansichten werden über Oberflächentests geprüft, die zugleich Bildschirmfotos liefern.
- Jede Version hat eine Entwicklungsdokumentation mit den Änderungen.
- `Werkzeuge/Doku/doku_pruefen.py` prüft Dateiköpfe und Funktionsbeschreibungen, `Werkzeuge/Texte/texte_pruefen.py` die Vollständigkeit der Übersetzungen.
- Geprüft wird auf iPad- und iPhone-Simulator. Das Schreibgefühl mit dem Apple Pencil (Druck, Neigung, Gesten am Stift) und der Abgleich über einen Cloud-Ordner lassen sich nur auf echten Geräten beurteilen und sind Teil des manuellen Tests.

## 6. Versionen

| Version | Inhalt |
|---|---|
| 0.0.1 | Projektgerüst, Paket WerkDesign, Papiermuster im Kern, Startansicht, „Über Schreibwerk“ |
| 0.0.2 | Datenmodell und Ablage im Ordner |
| 0.0.3 | Bibliothek |
| 0.0.4 | Seiteneditor mit Stiften und Papier (gemeinsam mit 0.0.5 abgelegt) |
| 0.0.5 | Textfelder, Bilder, PDF-Seiten, PDF-Export |
| 0.0.6 | Suche über Handschrift, Textfelder und PDF-Text; iPhone- und Tastatur-Feinschliff |
| 0.1 | Gesamtprüfung und Abschluss der Dokumentation |
| 0.1.1 | Geöffnete Notiz übernimmt Änderungen anderer Geräte |
| 0.1.2 | Hinweis zum Cloud-Anbieter, „Über Schreibwerk“, App-Symbol, Sperre |
| 0.1.3 | Suchtreffer hervorheben |
| 0.1.4 | Seitenübersicht als Leiste oder Raster |
| 0.1.5 | Auftragsliste: Aufträge und Delegationen |
| 0.1.6 | Lupenleiste |
| 0.2 | Gesamtprüfung und Abschluss der Dokumentation |

## 7. Bekannte Grenzen der Version 0.2

- Schreibgefühl, Druck, Neigung und die Gesten am Apple Pencil sowie die Güte der Handschrifterkennung sind nur auf echten Geräten zu beurteilen. Das gilt besonders für die Lupenleiste (Weiterschreiben im Feld, Handballen, Tempo bei vollen Seiten) und für den langen Druck mit dem Stift.
- Im Test auf echten Geräten (15.12.2026) kam eine Änderung vom anderen Gerät in der geöffneten Notiz nicht an, weder auf vorhandenen noch auf neuen Seiten. Die Übernahme gilt damit als nicht funktionsfähig; Analyse und Behebung sind für Version 0.4 eingeplant.
- Der Abgleich über einen Cloud-Ordner hängt vom Anbieter ab; geprüft sind das Zusammenführen von Konfliktkopien und die Übernahme von Änderungen in die geöffnete Notiz, nicht das Verhalten einzelner Anbieter.
- In der Handschrift wird das ganze erkannte Wort hervorgehoben, nicht der Teil, der zum Suchwort passt. Seiten aus älteren Ablagen werden dafür im Hintergrund nacherkannt.
- Die Lupenleiste gibt es nur auf dem iPad. Im Streifen sind Textfelder, Bilder und Aufträge zu sehen, aber nicht zu bedienen; das Lineal wirkt nur auf dem Blatt.
- Die Sperre schützt den Blick in die App, nicht die Dateien in der Ablage.
- Die Prüfliste für echte Geräte steht am Ende der Entwicklungsdokumentation 0.2.
