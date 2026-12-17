# Schreibwerk – Gesamtkonzept

Stand: Version 0.3 (16.12.2026). Dieses Dokument beschreibt Ziel, Umfang, Architektur und Grundsatzentscheidungen. Es wird mit jeder Version fortgeschrieben; was sich je Version geändert hat, steht in der jeweiligen Entwicklungsdokumentation.

## 1. Ziel

Schreibwerk ist eine Notiz-App für das iPad mit Apple Pencil, nutzbar auch auf dem iPhone. Sie bietet Notizbücher und lose Notizen mit Handschrift, Text, Bildern und PDF-Seiten, dazu Whiteboards, Mindmaps und einen Bereich zum Zeichnenlernen, geordnet in einer Bibliothek mit Ordnern. Die Daten gehören dem Nutzer: Sie liegen in einem offenen Format in einem Ordner seiner Wahl.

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

### 2.3 Version 0.3 – Testbefunde, Whiteboard, Mindmap und Zeichnen lernen

- Prüfung verschärft: Abdeckung je Datei und je Funktion, Verzeichnis aller Dialoge mit Oberflächentest je Bedienelement
- Fehler aus dem Test von 0.2 behoben: Seite löschen in der Seitenübersicht, Papier der Miniaturen, Vorschaubilder entstehen auf jedem Gerät selbst
- Kleine Erweiterungen: runde Stiftpalette in neuer Gestalt, Auftragsliste als erste Seite des Notizbuchs (auf Wunsch im PDF), Lupe in der Stiftleiste, Farbspeicher auch für Textfelder, Suche in der geöffneten Notiz mit Zähler, zuletzt gezeigte Seite je Notiz
- Whiteboard: Fläche ohne Seitengrenzen mit allen Stiften, Textfeldern und Bildern; verschieben, zoomen, kleine Übersicht, Hintergrund blank, Punkte oder Karos; Suche, Vorschaubild, Export des belegten Bereichs als PDF
- Mindmap: Knoten mit Text oder Handschrift, selbsttätig angeordnet und geschwungen verbunden; Unter- und Nachbarpunkte, Farben, Umhängen, Ein- und Ausklappen, freies Schreiben daneben; Suche und Export wie beim Whiteboard
- Zeichnen lernen: 94 eigene Vorlagen in sechs Gruppen zum Nachzeichnen – Schritt für Schritt, Durchpausen, Frei üben; Übungsstand je Vorlage; dieselben Vorlagen als Symbole zum Einfügen in Notizen, Whiteboards und Mindmaps
- iPhone: Whiteboards ansehen und mit Textfeldern und Bildern ergänzen, Mindmaps mit Textknoten vollständig bedienen, Zeichnen lernen mit dem Finger

### 2.4 Spätere Versionen (eingeplant)

Stand der Planung: 16.12.2026.

| Version | Inhalt |
|---|---|
| 0.4 | Abgleich zwischen Geräten: Änderungen anderer Geräte kommen auf echten Geräten in Bibliothek und geöffneter Notiz an. Dazu die Befunde aus dem Test von 0.3: leere Miniatur auf dem iPhone, Blatt unter der Stiftleiste. Wünsche: neue Reihenfolge der Stiftleiste (Lupe vor dem Radierer, Lineal vor der Schnellauswahl, bei Platzmangel von rechts ins Menü „Mehr“), Bild auf dem Einband, Reihenfolge der Stifte ändern, erkannten Text der Handschrift ansehen und kopieren, Miniaturansicht in der Übersicht der Mindmap, Bild im Knoten der Mindmap, eigene Bildersammlung in „Zeichnen lernen“, Zeichen der Aufträge in gemalter Form, Ort eines Symbols beim Einfügen wählen, Größe einer Auswahl ändern |
| später | Zeichenblatt mit Ebenen, Tagesseiten mit Datum und Feiertagen, Monats- und Wochenansicht, Ziele, Zuordnung von Aufträgen zu Wochentagen, Veröffentlichung im App Store |

Nicht mehr vorgesehen: Lernen (Lernkarten, Vokabeln, Quiz, Mitrechnen), Termine aus dem Gerätekalender, Zeichenkurs nach Vorbild, Freundebuch, Spiele, eigene Mac-Version (die iPad-App läuft auf Macs mit Apple-Chip).

Die Architektur (Abschnitt 4) ist so geschnitten, dass diese Bereiche als weitere Dokumentarten und Ansichten hinzukommen, ohne das Dateiformat zu brechen.

## 3. Rahmen

- Swift und SwiftUI; PencilKit für die Stifteingabe, PDFKit für PDF, Vision für die Texterkennung
- iPadOS und iOS ab Version 26
- Kein eigener Server, kein Schreibwerk-Konto, keine Werbung, kein Tracking; alle Erkennung läuft auf dem Gerät
- Veröffentlichung im App Store ohne Bezahlmodell; Quelltext unter MIT-Lizenz
- Öffentliche Dokumente enthalten keine persönlichen Bezüge und keine lokalen Pfade

## 4. Architektur

### 4.1 Drei Schichten

| Schicht | Ort | Aufgabe | Abhängigkeiten |
|---|---|---|---|
| Erscheinungsbild | `Pakete/WerkDesign` | Farben, Abstände, Rundungen, Bewegungen, Bausteine der „…werk“-Apps | SwiftUI |
| Kern | `Pakete/SchreibwerkKern` | Datenmodell, Dateiformat, Ablage im Ordner, Konflikte und Abgleich, Suche mit Fundstellen, Aufträge, Geometrie (Papiermuster, Formenerkennung, Rechenwerk der Lupe), Fläche des Whiteboards (Kacheln, Ausschnitt, Übersicht, Muster), Mindmap (Baum, Anordnung, Verbindungen), Vorlagen zum Zeichnen (Katalog, Prüfung, Geometrie, Übungsstand) | Foundation, CoreGraphics |
| App | `Schreibwerk/` | Ansichten, Ansichtsmodelle, Anbindung an PencilKit, PDFKit, Vision, Fotos | Kern, Erscheinungsbild, Systemframeworks |

Der Kern kennt keine Oberfläche und keine Apple-Frameworks außer Foundation und CoreGraphics. Dadurch ist er vollständig automatisch prüfbar und später für eine Mac-Version unverändert nutzbar. Zeichnungen behandelt der Kern als undurchsichtige Daten; nur die App weiß, dass es PencilKit-Zeichnungen sind.

### 4.2 Pakete und Xcode-Projekt

Erscheinungsbild und Kern liegen als Swift-Pakete im üblichen Aufbau unter `Pakete/` (je `Package.swift`, `Sources/`, `Tests/`) und lassen sich so von anderen Projekten einbinden. Das Xcode-Projekt von Schreibwerk baut dieselben Quellordner als eigene Framework-Ziele mit je einem Testziel. Grund: Nur so laufen alle Tests in einem Durchgang und die Abdeckung wird für App, Kern und Erscheinungsbild gemeinsam gemessen. Die Projektordner sind mit dem Dateisystem synchronisiert; neue Dateien gehören ohne Eintrag in der Projektdatei zum jeweiligen Ziel.

### 4.3 Erscheinungsbild als eigenes Paket

`WerkDesign` ist aus dem Erscheinungsbild von Mailwerk abgeleitet: getönte Fläche (hell Nebelblau, dunkel Nachtblau), Karten darauf, Akzentblau, Kreisknöpfe, feste Stufen für Abstände und Rundungen, zwölf Kennfarben. Das Paket enthält keine Texte und keine App-Logik und kann von weiteren Apps der Familie übernommen werden.

### 4.4 Daten: offenes Format im frei wählbaren Ordner

Entscheidung: Die Daten liegen als Dateien in einem Ordner, den der Nutzer wählt. Ohne Wahl ist es der Dokumentenordner der App, der in der Dateien-App sichtbar ist. Wählt der Nutzer einen Ordner bei einem Cloud-Anbieter der Dateien-App, übernimmt dieser Anbieter den Abgleich zwischen den Geräten. Den Speicherort wählt der Nutzer frei: lokal, iCloud, ein anderer Anbieter der Dateien-App oder ein eigener Server. Ein direkter Zugriff auf den vom Nutzer gewählten Anbieter ist zulässig, wenn der Abgleich es verlangt; eine dauerhafte Bindung an einen einzelnen Anbieter ist es nicht.

Folgen für das Format:

- **Eine Datei je kleinster Einheit.** Jede Notiz ist ein eigener Ordner; jede Seite hat darin eigene Dateien (Beschreibung, Zeichnung, erkannter Text, Vorschau). So ändern zwei Geräte selten dieselbe Datei.
- **Lesbar ohne Schreibwerk.** Beschreibungen sind JSON, erkannter Text ist reiner Text, Vorschauen und Anhänge sind übliche Bild- und PDF-Dateien.
- **Konflikte werden erkannt und aufgelöst.** Legt der Anbieter Konfliktkopien an, führt Schreibwerk sie zusammen: Zeichnungen strichweise, Beschreibungen nach dem jüngeren Stand; nichts geht stillschweigend verloren.
- **Versionsnummer des Formats** in jeder Beschreibung, damit spätere Versionen ältere Daten sicher lesen.

- **Neues kommt als weitere Datei hinzu.** Seit 0.2 liegen neben der Seite die Rahmen der erkannten Wörter (`rahmen.json`) und bei der Seite je Auftrag eine Datei (`Auftraege/<UUID>.json`). Die Formatversion bleibt 1: Eine ältere App übergeht diese Dateien und lässt sie unberührt.
- **Geschrieben wird nur über den bekannten Stand.** Der Editor merkt sich Änderungszeit und Größe der gelesenen Dateien; hat ein anderes Gerät inzwischen geschrieben, wird zusammengeführt statt überschrieben.
- **Neue Dokumentarten liegen in eigenen Ordnern (seit 0.3).** Whiteboards und Mindmaps stehen unter `Flaechen/<UUID>/`: die Beschreibung (`flaeche.json`), die Handschrift in Kacheln von 1024 Punkt (`Kacheln/<x>_<y>/`), Textfelder und Bilder je Element eine Datei (`Elemente/`), Anhänge, Vorschaubild; bei der Mindmap dazu je Knoten eine Datei samt Handschrift und erkanntem Text (`Knoten/`). Der Übungsstand von „Zeichnen lernen“ liegt je Vorlage als eine Datei unter `Zeichnen/`. Nichts Vorhandenes hat Aufbau oder Bedeutung geändert.
- **Ältere Versionen beschädigen nichts.** Eine Gegenprobe in jedem Prüflauf lässt den Kern der Version 0.2 eine Ablage mit Whiteboard, Mindmap und Übungsstand öffnen, ändern und aufräumen: Er übergeht die neuen Ordner und lässt jede Datei darin unberührt. Die Formatversion bleibt deshalb 1.

Das Format im Einzelnen beschreibt die Entwicklungsdokumentation der Version, die es einführt (0.0.2; Ergänzungen in 0.2 und 0.3).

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

### 4.6 Whiteboard, Mindmap und Zeichnen lernen

Whiteboard und Mindmap teilen sich eine Fläche ohne Seitengrenzen. Ihr Aufbau:

| Baustein | Aufgabe |
|---|---|
| `BoardModel` | Zustand der geöffneten Fläche: Ausschnitt, geladene Kacheln, Elemente, Speichern, Zusammenführen, eigene Rückgängig-Folge |
| `BoardCanvasView`, `BoardCanvas` | PencilKit-Fläche in festen Koordinaten; geladen wird, was im Ausschnitt und knapp daneben liegt |
| `BoardEditorView`, `BoardRenderer` | Ansicht mit Leisten und kleiner Übersicht; Vorschaubild und PDF des belegten Bereichs |
| `MindModel`, `MindSheetView`, `MindBar`, `MindPainter` | Mindmap: Knoten, Auswahl und Bearbeitung, Leiste am Knoten, Zeichnen von Knoten und Verbindungen |
| `SketchModel`, `SketchBrowserView`, `SketchPracticeView` | Zeichnen lernen: Vorlagen und Übungsstand, Übersicht nach Gruppen, Üben in drei Arten |

Die Regeln liegen im Kern: Kacheln und Zuordnung der Striche (`BoardGrid`, `BoardTiling`), Ausschnitt (`BoardCamera`), Baum und Anordnung der Mindmap, Katalog und Geometrie der Vorlagen. Ein Strich wird an einer Kachelgrenze nicht zerschnitten; er gehört zur Kachel seines ersten Punkts. Die Mindmap ordnet ihre Knoten selbst an, von Hand verschobene Äste behalten ihren Platz. Die Vorlagen zum Zeichnen sind für dieses Projekt neu gezeichnet, bestehen aus Grundformen und liegen als Daten in der App; als Symbol eingefügt werden sie zu echten Strichen des gewählten Stifts und sind ein Schritt der Rückgängig-Folge.

Der Abgleich der geöffneten Notiz (`NoteWatcher`, `NoteSync`) ist in 0.3 unverändert und wird von den neuen Dokumentarten nicht benutzt: Sie beobachten ihren Ordner nicht laufend, führen aber beim Speichern, beim Nachladen und über Konfliktkopien zusammen.

### 4.7 iPhone

Dieselbe App mit angepasster Oberfläche. Ohne Stift entfällt das Schreiben und mit ihm Stiftleiste und Lupenleiste; Bibliothek, Suche mit Fundstellen, Ansehen, Seiten, Papier, Textfelder, Bilder, PDF-Seiten, Aufträge, Sperre und Export bleiben nutzbar. Whiteboards lassen sich ansehen und mit Textfeldern und Bildern ergänzen, Mindmaps mit Textknoten vollständig bedienen; in „Zeichnen lernen“ wird mit dem Finger geübt, Symbole lassen sich einfügen. Die Bibliothek erscheint als Folge von Ansichten statt in Spalten.

### 4.8 Texte

Quellsprache der Oberfläche ist Deutsch; die englischen Texte stehen in `Werkzeuge/Texte/texte_en.json`, aus der der String-Katalog erzeugt wird. Ein Test stellt sicher, dass kein Text ohne Übersetzung bleibt.

### 4.9 Suche

Die Suche der Bibliothek durchsucht Titel, Textfelder, den Text von PDF-Seiten und die erkannte Handschrift. Die Handschrift erkennt Vision auf dem Gerät, im Hintergrund und nur für Seiten ohne abgelegten Text; das Ergebnis liegt als Textdatei bei der Seite und steht damit allen Geräten zur Verfügung. Vergleich und Fundstellen (ohne Groß-/Kleinschreibung und Akzente, alle Suchwörter müssen vorkommen) liegen im Kern.

Zu jedem erkannten Wort legt die Erkennung seinen Rahmen auf der Seite ab (`rahmen.json`). Öffnet man eine Notiz aus der Suche, sind die Fundstellen auf der Seite hervorgehoben; eine Leiste blättert von Fundstelle zu Fundstelle, auch über Seiten hinweg. Seit 0.3 lässt sich auch in der geöffneten Notiz suchen; Whiteboards und Mindmaps findet die Bibliothek über Titel, erkannte Handschrift, Textfelder und den Text der Knoten und öffnet sie an der Fundstelle.

### 4.10 Bedienungshilfen

Bedienelemente tragen Beschriftungen für VoiceOver. Textfelder, Bilder, Zeichen der Aufträge und den Rahmen der Lupe nennt die Seitenansicht selbst, weil die PencilKit-Fläche ihre Unteransichten nicht weitergibt.

### 4.11 Sperre

Die Sperre ist freiwillig und gilt je Gerät. Sie nutzt die Anmeldung des Geräts (Face ID, Touch ID oder Code); Schreibwerk kennt und speichert kein eigenes Kennwort. Sie schützt vor dem Blick in die App, nicht die Dateien in der Ablage – die bleiben im offenen Format lesbar.

## 5. Qualität

- Jede Datei trägt einen Kopf mit Zweck, Abgrenzung und Abhängigkeiten; jede Funktion ist beschrieben.
- Automatische Tests decken jede Funktion ab; verlangt sind mindestens 90 % der Codezeilen insgesamt und in jeder einzelnen Datei, und jede Funktion muss in einem Test laufen (Ausnahmen einzeln mit Begründung). Kernlogik entsteht testgetrieben; Ansichten werden über Oberflächentests geprüft, die zugleich Bildschirmfotos liefern.
- Ein Verzeichnis führt jeden Dialog mit allen Bedienelementen und dem Oberflächentest, der sie belegt; ein Werkzeug vergleicht es mit dem Quelltext.
- Eine Gegenprobe mit dem Kern der Version 0.2 belegt in jedem Prüflauf, dass eine ältere App die Ablage nicht beschädigt.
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
| 0.2.1 | Prüfung der Testabdeckung: je Datei und je Funktion, Dialogverzeichnis |
| 0.2.2 | Fehler aus dem Test von 0.2: Seite löschen in der Übersicht, Papier der Miniaturen, Vorschaubilder |
| 0.2.3 | Kleine Erweiterungen: Stiftpalette, Auftragsliste als erste Seite, Lupe in der Stiftleiste, Farben der Textfelder, Suche in der Notiz, zuletzt gezeigte Seite |
| 0.2.4 | Whiteboard |
| 0.2.5 | Mindmap |
| 0.2.6 | Zeichnen lernen |
| 0.3 | Gesamtprüfung und Abschluss der Dokumentation |
| 0.3.1 | Nachtrag: neues Textfeld oder Bild liegt nie deckungsgleich auf einem vorhandenen; die Farbauswahl am Textfeld blendet die Tastatur aus (Build 10) |

## 7. Bekannte Grenzen der Version 0.3

- Schreibgefühl, Druck, Neigung und die Gesten am Apple Pencil sowie die Güte der Handschrifterkennung sind nur auf echten Geräten zu beurteilen. Das gilt besonders für die Lupenleiste (Weiterschreiben im Feld, Handballen, Tempo bei vollen Seiten), für den langen Druck mit dem Stift, für das Schreiben auf Whiteboard und Mindmap und für das Üben in „Zeichnen lernen“.
- **Der Abgleich zwischen Geräten ist nicht funktionsfähig.** Im Test von 0.2 (15.12.2026) kam eine Änderung vom anderen Gerät in der geöffneten Notiz nicht an, weder auf vorhandenen noch auf neuen Seiten. Im Test von 0.3 (16.12.2026) erschien ein auf dem iPhone angelegtes Notizbuch auf dem iPad auch nach einem Neustart der App nicht, obwohl es beim Cloud-Anbieter lag; erst die erneute Wahl desselben Ordners in den Einstellungen brachte es. Version 0.3 hat am Abgleich nichts geändert; Analyse und Behebung sind für Version 0.4 eingeplant. Für die neuen Dokumentarten – Whiteboard, Mindmap, Übungsstand – ist der Abgleich zwischen echten Geräten ungeprüft.
- Befunde aus dem Test von 0.3 auf echten Geräten, eingeplant für 0.4: Auf dem iPhone zeigt die Seitenübersicht eine beschriebene Seite weiter leer. Die Stiftleiste überdeckt im Notizbuch den oberen Rand des Blatts, und das Blatt lässt sich nicht darunter hervorschieben. Die Lupe steht nur bei ausreichend Platz in der Stiftleiste, sonst im Menü „Mehr“; das ist gewünscht, die Reihenfolge der Leiste wird in 0.4 geändert.
- Whiteboard und Mindmap beobachten ihren Ordner nicht laufend. Änderungen anderer Geräte erscheinen beim Nachladen, beim nächsten Speichern (dann wird zusammengeführt), wenn die App wieder nach vorn kommt (Mindmap) und nach dem erneuten Öffnen.
- Der Abgleich über einen Cloud-Ordner hängt vom Anbieter ab; geprüft ist das Zusammenführen von Konfliktkopien im Simulator, nicht das Verhalten einzelner Anbieter.
- In der Handschrift wird das ganze erkannte Wort hervorgehoben, nicht der Teil, der zum Suchwort passt. Seiten aus älteren Ablagen werden dafür im Hintergrund nacherkannt.
- Die Lupenleiste gibt es nur auf dem iPad und nur auf dem Blatt. Im Streifen sind Textfelder, Bilder und Aufträge zu sehen, aber nicht zu bedienen; das Lineal wirkt nur auf dem Blatt. Aufträge gibt es auf Whiteboard und Mindmap nicht.
- Die Leistung des Whiteboards ist mit einer erzeugten Fläche im Simulator gemessen, nicht mit echter Handschrift auf echten Geräten. Sehr große Flächen werden im PDF verkleinert.
- Die selbsttätige Anordnung der Mindmap berücksichtigt freie Handschrift, Textfelder, Bilder und von Hand verschobene Äste nicht; Knoten können darüber zu liegen kommen.
- Zeichnen lernen bewertet nicht; „Geübt“ setzt der Nutzer selbst. Symbole werden in fester Größe eingefügt. Die Güte der Vorlagen ist am Übersichtsbogen und im Simulator geprüft, nicht mit dem Apple Pencil.
- Die zuletzt gezeigte Seite, der zuletzt gezeigte Ausschnitt und der Farbspeicher gelten je Gerät.
- Die Sperre schützt den Blick in die App, nicht die Dateien in der Ablage.
- Alle Grenzen im Einzelnen und die Prüfliste für echte Geräte stehen am Ende der Entwicklungsdokumentation 0.3.
