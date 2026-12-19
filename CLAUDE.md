# Schreibwerk – Arbeitsgrundlage für Claude

Diese Datei ist der Einstieg für jede neue Sitzung. Einzelheiten stehen in `Documentation/`; hier steht, was man wissen muss, bevor man etwas ändert. Rechner- und kontobezogene Angaben stehen in `CLAUDE.local.md` (nicht versioniert).

## 1. Ausgangslage

Schreibwerk ist eine Notiz-App für das iPad mit Apple Pencil, nutzbar auch auf dem iPhone. Vorbild im Funktionsumfang ist die App „Stiftwerk: Notizen & Tagebuch“; das Erscheinungsbild stammt aus der eigenen „…werk“-Familie. Texte, Grafiken, Lektionen und Sticker des Vorbilds werden nicht übernommen.

- **Plattform:** iPadOS und iOS ab 26, Swift und SwiftUI. Eine Mac-Version ist später denkbar, heute kein Ziel.
- **iPhone:** keine Stifteingabe; alles Übrige, was dort sinnvoll ist (mindestens ansehen und ergänzen).
- **Sprachen:** Deutsch (Quellsprache) und Englisch.
- **Daten:** offenes Dateiformat in einem frei wählbaren Ordner, auch bei einem Cloud-Anbieter der Dateien-App. Kein eigener Server, kein Schreibwerk-Konto, kein Tracking. Den Speicherort wählt der Nutzer frei: lokal, iCloud, ein anderer Anbieter der Dateien-App oder ein eigener Server. Ein direkter Zugriff auf den vom Nutzer gewählten Anbieter ist zulässig, wenn der Abgleich es verlangt; eine dauerhafte Bindung an einen einzelnen Anbieter ist es nicht.
- **Veröffentlichung:** App Store ohne Bezahlmodell, Quelltext unter MIT-Lizenz. Verteilung an Tester über TestFlight.

**Entscheidungsregel, in dieser Reihenfolge:** Stabilität, Funktionalität, Bedienbarkeit. Komfort und Unterstützung des Nutzers gehen vor. Ein Weg wird nicht gewählt, nur weil er pragmatischer oder einfacher umzusetzen ist.

## 2. Entwicklungsstand

- **Version 0.3** (Marken `v0.3`, Build 9, und `v0.3.1`, Build 10 – Nachtrag für kleinere iPads) ist fertig. Über TestFlight verteilt und auf iPad und iPhone getestet ist Build 9 (16.12.2026); Build 10 ist nicht hochgeladen. Die Befunde aus dem Test stehen im Backlog und sind für Version 0.4 eingeplant; der Sprint „Version 0.3“ ist geschlossen. Version 0.2 (Marke `v0.2`, Build 8) wurde am 15.12.2026 getestet; ihre Befunde sind in 0.3 umgesetzt, soweit unten nichts anderes steht.
- **Wichtigster offener Befund – der Abgleich zwischen Geräten funktioniert nicht (SW-8, SW-34):** Änderungen eines anderen Geräts kommen auf echten Geräten nicht an, weder in der geöffneten Notiz (Test von 0.2: geänderte und neue Seiten) noch in der Bibliothek (Test von 0.3). Beobachtung vom 16.12.2026: Ein auf dem iPhone angelegtes Notizbuch erscheint auf dem iPad nicht, auch nicht nach Beenden und Neustart der App, obwohl es beim Cloud-Anbieter liegt und dessen App die Dateien zeigt. Erst nachdem in den Einstellungen derselbe Ordner erneut gewählt wurde, erschien es. Vom iPad zum Mac kommen Änderungen an. Die Tests im Simulator belegen das Verhalten nicht. Version 0.3 hat den Abgleich nicht angefasst (`NoteWatcher`, `NoteSync`, `syncFromStorage` und der Leseweg in `FileAccess` sind unverändert). Analyse und Behebung sind der Kern von Version 0.4; der Ansatz dafür steht in der Entwicklungsdokumentation 0.3 unter „Test auf echten Geräten“. Für Whiteboard, Mindmap und Übungsstand ist der Abgleich zwischen echten Geräten ungeprüft.
- **Weitere Befunde und Änderungen aus dem Test von 0.3 (16.12.2026), alle für 0.4 eingeplant:**
  - Stiftleiste neu ordnen (SW-21, SW-30): Die Lupe steht in der Stiftleiste, wenn dort Platz ist, sonst im Menü „Mehr“ – dieses Verhalten ist gewünscht und kein Fehler. Geändert werden Reihenfolge und Vorrang: Lupe direkt vor den Radierer, Lineal nach rechts direkt vor die Schnellauswahl (runde Stiftpalette). Wird die Leiste zu schmal, wird von rechts gekürzt – zuerst die Schnellauswahl, die über den langen Druck auf dem Blatt erreichbar ist –, und alles, was verschwindet, steht im Menü „Mehr“.
  - iPhone: Die Seitenübersicht zeigt eine beschriebene Seite weiter leer (SW-27). Die in 0.2.2 angenommene Ursache (fehlendes Vorschaubild, `PreviewRefresher`) trifft nicht oder nicht allein zu; Bildschirmfotos hängen am Eintrag im Backlog.
  - Die Stiftleiste überdeckt im Notizbuch den oberen Rand des Blatts; das Blatt lässt sich nicht darunter hervorschieben, die Anzeige federt zurück (SW-31).
  - Wünsche: Bild auf dem Einband des Notizbuchs (SW-28), Reihenfolge der Stifte durch Halten und Verschieben ändern (SW-29), erkannten Text der Handschrift zur Kontrolle ansehen und kopieren (SW-32), kleine Übersicht der Mindmap als Miniaturansicht (SW-33), eigene Bildersammlung in „Zeichnen lernen“ (SW-35), Zeichen der Aufträge in gemalter Form (SW-36), Bild im Knoten der Mindmap (SW-37), Ort eines Symbols beim Einfügen durch Tippen wählen statt Bildschirmmitte (SW-38), Größe einer Auswahl ändern – heute lassen sich ausgewählte Striche und Symbole nur verschieben, löschen und duplizieren (SW-39).
- Umfang 0.1 „Notizen und Bibliothek“: Notizbücher mit Einband, lose Notizen, Ordner, Papierkorb; Seiteneditor mit acht Stiftarten, Stiftleiste, Farbspeicher, runder Stiftpalette, Radierer, Lasso, Lineal, Formenerkennung, Pencil-Gesten; vier Lineaturen, mehrere Formate; Textfelder, Bilder, PDF-Seiten; Suche über Titel, Handschrift, Textfelder und PDF-Text; Export als PDF.
- Umfang 0.2 „Testbefunde und Erweiterungen“: geöffnete Notiz übernimmt Änderungen anderer Geräte; Hinweis zum Cloud-Anbieter, Kontakt und Copyright in „Über Schreibwerk“, neues App-Symbol, optionale Sperre (Face ID, Touch ID, Gerätecode); Suchtreffer auf der Seite hervorgehoben; Seitenübersicht als Leiste oder Raster; Auftragsliste (Aufträge und Delegationen als Zeichen am Seitenrand, Erfassung über die Stiftpalette, Listen je Notiz); Lupenleiste (iPad).
- Umfang 0.3 „Testbefunde, Whiteboard, Mindmap und Zeichnen lernen“: verschärfte Prüfung (Abdeckung je Datei und Funktion, Dialogverzeichnis); Fehler aus dem Test von 0.2 behoben (Seite löschen in der Übersicht, Papier der Miniaturen, Vorschaubilder auf jedem Gerät); runde Stiftpalette in neuer Gestalt, Auftragsliste als erste Seite, Lupe in der Stiftleiste, Farbspeicher für Textfelder, Suche in der Notiz, zuletzt gezeigte Seite; Whiteboard (Fläche ohne Seitengrenzen); Mindmap (Knoten mit Text oder Handschrift, selbsttätig angeordnet); Zeichnen lernen (94 eigene Vorlagen, drei Übungsarten, Symbole einfügen).
- Marken im Repository: `v0.0.1`, `v0.0.2`, `v0.0.3`, `v0.0.5` (enthält 0.0.4), `v0.0.6`, `v0.1`, `v0.1.1` bis `v0.1.6` (Zwischenschritte von 0.2), `v0.2`, `v0.2.1` bis `v0.2.6` (Zwischenschritte von 0.3), `v0.3`, `v0.3.1` (Nachtrag zu 0.3).
- Letzter Prüfstand (Nachtrag 0.3.1): 502 Einzeltests (216 Kern, 14 Erscheinungsbild, 272 App) und 41 Oberflächentests bestanden (auf dem iPhone 5 davon übersprungen: Werkzeuge der Stiftleiste, Schreiben, Drehen, Lupe, Lupe in der Stiftleiste); Zeilenabdeckung 98,8 % (iPad-Simulator), 97,2 % (iPhone-Simulator), keine Datei unter 90 %, jede Funktion aufgerufen oder begründet ausgenommen; Dialogverzeichnis in Ordnung; Dokumentationsprüfung 0 Lücken, Textprüfung 311 von 311; Vorlagenprüfung 94 Vorlagen ohne Beanstandung; Gegenprobe zum Dateiformat gegen Version 0.2 bestanden; Archivieren (Release) ohne Warnung.
- **Nicht geprüft:** alles, was der Simulator nicht belegen kann – Schreibgefühl und Gesten mit echtem Apple Pencil (langer Druck, Schreiben in der Lupenleiste, Schreiben auf Whiteboard und in Knoten, Üben in „Zeichnen lernen“), Handschrifterkennung mit echter Schrift, Leistung des Whiteboards mit echter Handschrift, Abgleich zwischen zwei Geräten über einen Cloud-Ordner (auch für Whiteboard, Mindmap und Übungsstand), Sperre mit echtem Face ID, Prüfung beim Hochladen zu App Store Connect, englische Oberfläche am Bildschirm.
- **Bekannte Grenzen:** siehe `Documentation/Schreibwerk_Gesamtkonzept.md`, Abschnitt 7.
- **Planung:** 0.4 Abgleich zwischen Geräten (SW-8, SW-34), die übrigen Befunde und Wünsche aus dem Test von 0.3 (SW-21, SW-27 bis SW-33, SW-35 bis SW-39). Später: Zeichenblatt mit Ebenen, Lupenleiste und Aufträge auf Whiteboard und Mindmap, Tagesseiten, Monats-/Wochenansicht, Ziele, Zuordnung von Aufträgen zu Wochentagen, App-Store-Veröffentlichung. Gestrichen: Lernen, Gerätekalender, Freundebuch, Spiele, eigene Mac-Version. Einzelheiten: Gesamtkonzept, Abschnitt 2.4.

**Auftrag 0.3 ist umgesetzt** (`Documentation/Schreibwerk_v0.3_Auftrag.md`) und auf echten Geräten getestet; was im Test nicht bestand, steht oben. Was der Auftrag offenließ, ist entschieden und in der Entwicklungsdokumentation 0.3 unter „Entscheidungen zur Bestätigung“ festgehalten (gewählter Weg und verworfene Alternative). Die Entscheidungen von 0.2 und 0.3 gelten als bestätigt (0.3 am 16.12.2026), soweit ein Eintrag für 0.4 nichts anderes verlangt: Reihenfolge der Stiftleiste (SW-21), Ort und Größe eingefügter Symbole (SW-38, SW-39). **Auftrag 0.4 liegt vor** (`Documentation/Schreibwerk_v0.4_Auftrag.md`) und ist in Arbeit: Zwischenschritte `0.3.2` bis `0.3.7`, Abschluss `0.4`. Der Stand je Schritt steht in `Documentation/Schreibwerk_v0.4_Entwicklungsdokumentation.md`.

- **Schritt 0.3.2 (Marke `v0.3.2`, Version 0.3.2, Build 11) ist fertig – der Testbuild für den Testabend:** neuer Leseweg (Ordner werden vor dem Auflisten aufgefrischt, Stufen 0 bis 4 schaltbar; ein Eintrag ist vorhanden, fehlt oder ist noch nicht geladen – `StorageError.notLoaded`), „Wird geladen …“ statt leerer Inhalte, kein Schreiben bei unvollständigem Stand, Bibliothek, Whiteboard und Mindmap gleichen laufend ab, Abgleichprotokoll (`Protokoll/` in der Ablage), Abgleichprüfung in den Einstellungen, Nachbildung eines Dateianbieters im Kern (`ProviderDouble`). **Auf echten Geräten ist das ungeprüft**; ausgewertet werden die Protokolle des Testabends in Schritt `0.3.7`.
- **Schritt 0.3.3 (Marke `v0.3.3`) ist fertig – Fehler und Stiftleiste:** Vorschaubilder mit Vermerk des gezeichneten Stands (SW-27), Leisten als Rand der Anzeige, das Blatt lässt sich darunter hervorschieben (SW-31), Stiftleiste in neuer Reihenfolge mit Kürzen von rechts ins Menü „Mehr“ (SW-21, SW-30; die Regel rechnet der Kern, `ToolbarLayout`), Stifte durch Halten und Verschieben umordnen (SW-29; der Stift folgt der Lage des Fingers, der kurze Tipp wird am Verlauf der Halte-Geste erkannt – `PenRow`, `PenTap` in `PenToolbar.swift`). Version und Build bleiben bis zum Abschluss bei 0.3.2 und 11. Prüfstand: 570 Einzeltests, 46 Oberflächentests (iPhone: 8 übersprungen), Abdeckung 98,6 % und 96,7 %.
- **Schritt 0.3.4 (Marke `v0.3.4`) ist fertig – eigene Auswahl und Symbol per Tipp (SW-39, SW-38):** Das Lasso ist kein Werkzeug von PencilKit mehr. Eine eigene Auswahllinie wählt Striche (Regel im Kern, `InkSelection`); um die Auswahl liegt ein Rahmen mit Eckgriffen (`InkSelectionFrameView`) und eine Leiste (`InkSelectionBar`): verschieben, Größe ändern (die Strichstärke folgt über `PKStroke.transform`), duplizieren, kopieren, ausschneiden, löschen, an getippter Stelle einfügen – je ein Schritt für „Rückgängig“. `InkSelectionController` dient Blatt und Fläche gemeinsam (`InkSelectionHost`). Ein Symbol wartet nach der Wahl auf einen Tipp (`PlacementHint`) und erscheint ausgewählt im Rahmen. Auf dem iPhone gibt es die Auswahl nur am eingefügten Symbol. Prüfstand: 598 Einzeltests, 48 Oberflächentests (iPhone: 10 übersprungen), Abdeckung 98,6 % und 96,8 %.
- **Schritt 0.3.5 (Marke `v0.3.5`) ist fertig – fünf Wünsche (SW-28, SW-32, SW-33, SW-36, SW-37):** Einbandbild in einem festen Feld über dem Titel (`einband.jpg`, mit dem Formular gesichert); Blatt „Erkannter Text“ für Notiz und Whiteboard mit „Kopieren“ und „Neu erkennen“; die kleine Übersicht zeigt eine Miniatur des Inhalts (je Kachel, außerhalb des Hauptfadens, nie während des Schreibens – `BoardMiniature`); Auftragszeichen in gemalter Form, Gestalt aus der Kennung des Auftrags (`CrayonSign` im Kern, ein Zeichner für Blatt, Liste, Miniatur und PDF); Bild im Knoten der Mindmap (`Knoten/<UUID>.jpg`, höchstens 160 Punkt breit, „Rückgängig“ trägt die Bilddaten). Prüfstand: 627 Einzeltests, 52 Oberflächentests (iPhone: 10 übersprungen), Abdeckung 98,6 % und 96,8 %.
- **Schritt 0.3.6 (Marke `v0.3.6`) ist fertig – eigene Vorlagen aus einem Ordner (SW-35):** „Zeichnen lernen“ zeigt unter den eingebauten Gruppen eigene Rubriken aus einem frei gewählten Ordner (Wahl in „Zeichnen lernen“ und in den Einstellungen, „Ordner entfernen“). Unterordner sind Rubriken, Bilder (JPEG, PNG, HEIC) Vorlagen; Bilder direkt im Ordner bilden eine Rubrik mit dem Namen des Ordners. Gelesen wird über den Leseweg der Ablage („Wird geladen …“, erneuter Versuch, „nicht erreichbar“), aus dem Ordner wird nie geschrieben. Üben: „Durchpausen“ mit Regler für die Deckkraft und „Frei üben“; „Geübt“ und „In eine Notiz übernehmen“ (nur die eigene Zeichnung). Eigene Vorlagen sind keine Symbole. Prüfstand: 640 Einzeltests, 53 Oberflächentests (iPhone: 10 übersprungen), Abdeckung 98,6 % und 96,9 %.
- **Schritt 0.3.7 (Marke `v0.3.7`) ist fertig – Auswertung des Testabends vom 18.12.2026 und Fertigstellung des Abgleichs (SW-8, SW-34):** Im Betrieb mit Stufe 4 kam auf iPad und iPhone an, was das andere Gerät schrieb (geöffnetes Dokument 2 bis 9 Sekunden, neue Dokumente vom iPad auf dem iPhone 11 bis 33 Sekunden). **Nicht belegt** ist, dass ein auf dem iPhone neu angelegtes Dokument auf dem iPad von selbst erscheint; der Abgleich gilt deshalb nicht als behoben. Stufe 4 ist der feste Leseweg (keine Wahl mehr); „Proben suchen“ sieht nach 5, 15 und 30 Sekunden erneut nach, weil der Anbieter verzögert liefert; die Bibliothek vergleicht alle 10 Sekunden. Behoben: Schleife beim Zusammenführen von `seite.json` – die Beschreibungen des Kerns führen ihre Zeitpunkte jetzt in ganzen Sekunden, wie die Ablage sie schreibt. Prüfstand: 643 Einzeltests, 53 Oberflächentests (iPhone: 10 übersprungen), Abdeckung 98,6 % und 96,9 %.

**Backlog:** Offene Aufgaben stehen im Jira-Projekt „Schreibwerk“ (Schlüssel `SW`); die Einträge der nächsten Version liegen im Sprint „Version 0.4“. Bei der Umsetzung wird Jira nicht gebraucht und nicht gepflegt; das Nachziehen erfolgt nach Abschluss einer Version außerhalb von Claude Code.

## 3. Architektur

Drei Schichten, Abhängigkeiten nur von oben nach unten:

| Schicht | Ort | Aufgabe | Darf abhängen von |
|---|---|---|---|
| App | `Schreibwerk/` | Ansichten, Ansichtsmodelle, Anbindung an PencilKit, PDFKit, Vision, PhotosUI | Kern, Erscheinungsbild, Systemframeworks |
| Kern | `Pakete/SchreibwerkKern/` | Datenmodell, Dateiformat, Ablage (Leseweg mit Auffrischen: `FileBackend`, `DiskBackend`, `FileAccess`; Abgleichprotokoll `SyncLog`, Proben `SyncProbe`, Nachbildung eines Anbieters `ProviderDouble`; Einbandbild `CoverStore`), Konflikte, Abgleich der geöffneten Notiz, Bibliotheksstand, Stiftleistenzustand, Auswahl von Handschrift (`InkSelection`, `SelectionFrame`), Formenerkennung, Suche mit Fundstellen, Regeln der Sperre, Aufträge (Modell, Lage der Zeichen, gemalte Gestalt der Zeichen `CrayonSign`, Listenabfrage, Auftragsliste als Seite), Lupe (Rechenwerk für Fenster, Ränder, Weiterschreiben), zuletzt gezeigte Seite je Notiz, Zählung der Fundstellen in der Notiz, Fläche des Whiteboards (Kacheln, Zuordnung der Striche, Ausschnitt, kleine Übersicht, Muster, Schrittfolge für Rückgängig), Mindmap (Knoten, Baum, Anordnung, Verbindungen, Ablage der Knoten), Zeichnen lernen (Vorlagen, Prüfung, Geometrie, Übungsstand, eigene Vorlagen aus einem Ordner: `OwnTemplates`) | nur Foundation und CoreGraphics |
| Erscheinungsbild | `Pakete/WerkDesign/` | Farben, Abstände, Rundungen, Bewegungen, schwebende Flächen, Bausteine der „…werk“-Apps | nur SwiftUI |

Der Kern kennt keine Oberfläche; Zeichnungen sind für ihn undurchsichtige Daten. `WerkDesign` enthält keine Texte und keine App-Logik und soll von anderen Apps der Familie übernommen werden können. Andere Projekte der Familie werden von hier aus nicht verändert.

### Ordner der App

| Ordner | Inhalt |
|---|---|
| `App/` | Einstieg, `AppModel` (Ablage bereit / nicht erreichbar), `AppInfo`, `LockModel` (Sperre je Gerät) |
| `Dienste/` | `StorageLocation` (Ordnerwahl, Lesezeichen), `OwnTemplateFolder` (Ordner für eigene Vorlagen, Lesezeichen je Gerät, seit 0.4), `LibraryService` (Akteur vor der Ablage), `NoteWatcher` (beobachtet den Ordner des geöffneten Dokuments), `SyncSetup` und `SyncProbeModel` (Abgleichprotokoll und Abgleichprüfung), `DrawingMerger`, `TextRecognizer`/`SearchIndexer`, `PickedImage` (ein Bild aus Fotos oder Dateien wählen), `DeviceAuthenticator` (Face ID, Touch ID, Gerätecode), `ErrorText` |
| `Bibliothek/` | `LibraryModel`, `LibraryView` (Spalten auf dem iPad, Stapel auf dem iPhone), Seitenleiste, Raster, Karten, Formulare |
| `Editor/` | `NoteEditorModel`, `NoteEditorView`, `PageCanvasView` (PencilKit-Fläche über dem Blatt), `PageElementsView` (Textfelder, Bilder), `PageRenderer`/`PDFExporter`, `ToolboxStore`, `PenToolbar`, `PenRing`, `EditorBars`, `PageOverview`, `EditorInsertion`, `ShapeAssist`, `InkMapping`, `PDFSupport`, `InkSelectionView`/`InkSelectionController` (eigene Auswahl von Handschrift für Blatt und Fläche, seit 0.4), `SearchHighlight` (Fundstellen und Suchleiste der Notiz), `ColorChooser` (Farbe des Farbspeichers ersetzen), `RecognizedText` (Blatt „Erkannter Text“ für Notiz und Whiteboard); Aufträge: `AssignmentBoard`, `AssignmentMarksView`, `AssignmentPainter`, `AssignmentChoice`, `AssignmentWindow`, `AssignmentListView`, `AssignmentBookView`/`AssignmentBookPainter` (Auftragsliste als erste Seite); Lupenleiste: `LensStore`, `LensFrameView`, `LensStripView`, `LensPanel` |
| `Flaeche/` | Whiteboard und Fläche der Mindmap: `BoardModel` (Ausschnitt, Kacheln, Elemente, Speichern, Zusammenführen, Rückgängig-Folge), `BoardCanvasView`/`BoardCanvas` (PencilKit-Fläche in festen Koordinaten), `BoardEditorView`, `BoardMinimapView`, `BoardMiniature` (Miniatur der kleinen Übersicht), `BoardInk`, `BoardRenderer` (Vorschaubild, PDF) |
| `Mindmap/` | `MindModel` (Knoten, Auswahl, Bearbeiten, Rückgängig), `MindSheetView` (Knoten über der Fläche), `MindBar` (Leiste am gewählten Knoten), `MindPainter` (Knoten und Verbindungen für Ansicht, Vorschaubild und PDF) |
| `Zeichnen/` | Zeichnen lernen: `vorlagen.json` (die Vorlagen als Daten), `SketchModel` (Katalog, Übungsstand), `SketchBrowserView` (Gruppen, Raster, Auswahl der Symbole), `SketchPracticeView` (Schritt für Schritt, Durchpausen, Frei üben), `SketchSupport` (Zeichnen der Vorlagen, Umsetzen in Striche); eigene Vorlagen (seit 0.4): `OwnSketchModel` (Katalog aus dem Ordner, Vorschaubilder im Cache des Geräts), `OwnSketchViews` (Rubriken, Raster, Üben) |
| `Ansichten/` | Wurzelansicht, Papier, Einstellungen, „Über Schreibwerk“, `LockCover` (Sperransicht und Abdeckung), `LoadingCover` („Wird geladen …“), `SyncProbeView` (Abgleichprüfung) |

### Dateiformat (Version 1)

```
<Ablage>/schreibwerk.json                 Kennung und Formatversion
<Ablage>/Ordner/<UUID>.json               ein Ordner der Bibliothek
<Ablage>/Notizen/<UUID>/notiz.json        Beschreibung der Notiz, Seitenreihenfolge
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/    seite.json, zeichnung.data, text.txt, vorschau.jpg,
                                          rahmen.json (Lage der erkannten Wörter, seit 0.2)
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/Auftraege/<UUID>.json   ein Auftrag (seit 0.2)
<Ablage>/Notizen/<UUID>/Anhaenge/<Name>   Bilder und PDF-Dateien
<Ablage>/Notizen/<UUID>/einband.jpg       Einbandbild eines Notizbuchs (seit 0.4)
<Ablage>/Flaechen/<UUID>/flaeche.json     Whiteboard oder Mindmap (seit 0.3): Beschreibung, belegter Bereich
<Ablage>/Flaechen/<UUID>/Kacheln/<x>_<y>/ zeichnung.data, kachel.json, text.txt, rahmen.json (Kachel von 1024 Punkt)
<Ablage>/Flaechen/<UUID>/Elemente/<UUID>.json   ein Textfeld oder Bild der Fläche
<Ablage>/Flaechen/<UUID>/Knoten/<UUID>.json     ein Knoten der Mindmap; daneben .data (Handschrift), .txt (erkannter Text),
                                          .jpg (Bild des Knotens, seit 0.4)
<Ablage>/Flaechen/<UUID>/Anhaenge/<Name>, vorschau.jpg
<Ablage>/Zeichnen/<Kennung>.json          Übungsstand einer Vorlage (seit 0.3)
<Ablage>/Protokoll/<Gerätekennung>/<Tag>.log   Abgleichprotokoll, eine JSON-Zeile je Vorgang (seit 0.4)
<Ablage>/Protokoll/Proben/                Proben der Abgleichprüfung (seit 0.4)
```

Eine Datei je kleinster Einheit, damit zwei Geräte selten dieselbe Datei ändern. Papierkorb über `trashedAt`. Konfliktkopien des Cloud-Anbieters werden am Dateinamen erkannt und zusammengeführt (Zeichnungen strichweise, Beschreibungen nach jüngerem Stand). Jeder Dateizugriff läuft über `NSFileCoordinator`. Änderungen am Format brauchen eine neue Formatversion und müssen ältere Daten lesen können. Neues kommt nach Möglichkeit als zusätzliche Datei hinzu (so `rahmen.json` und `Auftraege/` in 0.2, Formatversion weiter 1): Eine ältere App übergeht solche Dateien und beschädigt nichts. Für `Flaechen/` und `Zeichnen/` (0.3) und für `Protokoll/`, `einband.jpg` und das Bild am Knoten (0.4) belegt das die Gegenprobe `Werkzeuge/Pruefung/altversion_pruefen.sh` mit dem Kern der Marken `v0.2` und `v0.3`; sie läuft in jedem Prüflauf mit.

**Leseweg (seit 0.4):** Gelesen wird nur über `FileAccess`, aufgefrischt fest mit der höchsten Stufe (`RefreshLevel.highest`); die einzelnen Stufen gibt es nur in der Abgleichprüfung. „Fehlt“ darf nur gesagt werden, wenn der Ordner darüber aufgefrischt ist; alles andere ist „noch nicht geladen“ (`StorageError.notLoaded`) und führt zu „Wird geladen …“ und erneutem Versuch – nie zu leerem Inhalt und nie zu einem Schreiben. `exists` taugt nur als Vorauswahl vor einer genauen Prüfung.

### Xcode-Projekt

- `Schreibwerk.xcodeproj`, ein Schema „Schreibwerk“. Ziele: App `Schreibwerk`, Frameworks `WerkDesign` und `SchreibwerkKern` (aus `Pakete/*/Sources`), Tests `SchreibwerkTests` (in der App gehostet), `SchreibwerkUITests`, `WerkDesignTests`, `SchreibwerkKernTests` (aus `Pakete/*/Tests`).
- Die Pakete haben zusätzlich ein `Package.swift` für die Wiederverwendung; gebaut und geprüft wird über das Projekt, damit alle Tests in einem Lauf laufen und die Abdeckung gemeinsam gemessen wird.
- Projektordner sind mit dem Dateisystem synchronisiert: Neue Dateien gehören ohne Eintrag in der Projektdatei zum Ziel ihres Ordners.
- App im Swift-5-Modus mit `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`; die Frameworks in Swift 6.
- Versionsnummern stehen in den Build-Einstellungen (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`); die Build-Nummer steigt mit jeder Version.
- `Konfiguration/Schreibwerk-Info.plist` ergänzt Schlüssel, die sich nicht über Build-Einstellungen setzen lassen.
- Die Frameworks werden beim Bauen nicht signiert (`CODE_SIGN_IDENTITY = ""`), sondern erst beim Einbetten in die App; sonst warnt das Archivieren („not stripping binary because it is signed“). Die Einstellungen auf Projektebene folgen der Projektvorlage von Xcode, damit Xcode kein „Update to recommended settings“ meldet.

## 4. Konzeption – tragende Entscheidungen

- **PencilKit als Zeichenfläche**, darüber eigene Stiftleiste und eigene Funktionen. Zeichnungen liegen in Seitenkoordinaten; die Fläche ist immer hell, sonst färbt das System Tinten um.
- **Eine Seite zur Zeit**, Blättern über die Leiste am unteren Rand oder die Seitenübersicht.
- **Elemente (Textfelder, Bilder) liegen unter der Handschrift**; zum Bearbeiten kommen sie im Modus „Textfelder und Bilder“ nach oben (auf dem iPhone immer).
- **Speichern** kurz verzögert nach jeder Änderung, sofort beim Blättern, Schließen und Wechsel in den Hintergrund. Die Seitenbeschreibung gilt sofort im Speicher und wird nacheinander geschrieben.
- **Formenerkennung** nur, wenn der Stift am Strichende ruht (0,45 s); „Rückgängig“ bringt den Originalstrich zurück.
- **Stiftleiste je Gerät** in den Einstellungen des Geräts, nicht in der Ablage.
- **Suche:** Handschrift erkennt Vision auf dem Gerät im Hintergrund, nur für Seiten ohne abgelegten Text; das Ergebnis liegt als `text.txt` bei der Seite. Alle Suchwörter müssen vorkommen; Vergleich ohne Groß-/Kleinschreibung und Akzente.
- **Die Zurück-Geste über der Inhaltsfläche ruht im Editor**, sonst schließt ein waagerechter Strich die Notiz.
- **Nur eine Änderung der Breite passt das Blatt neu ein**; die Tastatur lässt Zoom und Ausschnitt stehen, ein gewähltes Element bleibt sichtbar.
- **Bedienungshilfen:** Die PencilKit-Fläche gibt Unteransichten nicht weiter; `PageCanvasView` nennt Textfelder, Bilder, Griffe, Zeichen der Aufträge und den Rahmen der Lupe selbst.
- **Geöffnete Notiz und andere Geräte:** Der Editor beobachtet den Ordner der Notiz, schreibt nur über den Stand, den er kennt, und führt sonst zusammen (Handschrift strichweise, Elemente je Element). Fremde Striche erscheinen erst in einer Schreibpause.
- **Fundstellen:** Die Erkennung legt die Lage der Wörter als `rahmen.json` ab; markiert wird in der Handschrift das ganze Wort.
- **Aufträge:** eine Datei je Auftrag bei der Seite; unbekannte Felder bleiben beim Schreiben erhalten. Erfasst wird über einen langen Druck (0,5 s), der die runde Stiftpalette an der Stelle öffnet; der dabei entstandene Punkt wird verworfen.
- **Lupenleiste:** Der Schreibstreifen besteht aus zwei PencilKit-Flächen – eine zeigt das Fenster, die andere als „Feld“ schon das nächste; so läuft ein im Feld begonnener Strich ohne Sprung weiter. Jede Änderung aus dem Streifen wird ein Schritt der Rückgängig-Folge des Blatts; es gibt nur diese eine. Die Rechenregeln liegen im Kern (`Lens`).
- **Auftragsliste als erste Seite (seit 0.3):** Notizbücher beginnen mit einer erzeugten Seite „Aufträge“. Sie ist keine Seite der Ablage, zählt nicht mit und lässt sich nicht beschreiben; derselbe Zeichner dient Blatt, Miniatur und PDF.
- **Suche in der Notiz (seit 0.3):** Die Suchleiste des Editors zählt die Fundstellen über alle Seiten und wechselt im Kreis; beim Tippen wird nicht geblättert. Ein Tipp auf das Blatt beendet die Suche.
- **Je Gerät gemerkt, nicht in der Ablage (seit 0.3):** die zuletzt gezeigte Seite je Notiz (`PageMemory`), der Farbspeicher (er gilt für Stifte und Textfelder), der Schalter „Auftragsliste im PDF“.
- **Whiteboard (seit 0.3):** eine PencilKit-Fläche in festen Koordinaten, abgelegt in Kacheln von 1024 Punkt. Ein Strich wird nicht zerschnitten; er gehört zur Kachel seines ersten Punkts, `kachel.json` nennt die Reichweite. Geladen wird, was im Ausschnitt und knapp daneben liegt; mehrere Kacheln kommen in einem Zug auf die Fläche (`batch`). Eigene Rückgängig-Folge (`StepHistory`), weil Kacheln kommen und gehen.
- **Mindmap (seit 0.3):** nutzt die Fläche des Whiteboards; eine Datei je Knoten. Die Anordnung rechnet der Kern, von Hand verschobene Äste behalten ihren Platz. „Rückgängig“ gibt es für Knoten auch auf dem iPhone.
- **Zeichnen lernen (seit 0.3):** ausschließlich eigene Vorlagen aus Grundformen, als Daten in der App (`vorlagen.json`), geprüft von `Werkzeuge/Zeichnen/vorlagen_pruefen.py`. Nichts aus fremden Sammlungen, auch nicht abgewandelt. Es wird nicht bewertet; „Geübt“ setzt der Nutzer. Symbole werden echte Striche des gewählten Stifts und sind ein Schritt der Rückgängig-Folge.
- **Eigene Vorlagen (seit 0.4):** Der Ordner für eigene Vorlagen gilt je Gerät und liegt außerhalb der Ablage; gemerkt wird er als Lesezeichen in den Einstellungen des Geräts. Schreibwerk liest daraus und ändert nichts. Die Kennung einer Vorlage entsteht aus Rubrik und Dateiname, damit der Übungsstand (`Zeichnen/<Kennung>.json` in der Ablage, wie bei den eingebauten) auf jedem Gerät zur selben Vorlage gehört. Vorschaubilder liegen im Cache des Geräts.
- **Whiteboard, Mindmap und andere Geräte (seit 0.4):** Whiteboard und Mindmap gleichen wie die Notiz laufend ab (Beobachter auf dem Ordner und Vergleich der Stände alle 4 Sekunden); fremde Striche erscheinen erst in einer Schreibpause, eigene ungespeicherte Änderungen gehen nie verloren. Wird das Dokument woanders gelöscht, schließt es sich mit einer Meldung – außer es wurde hier gerade geändert, dann bleibt es erhalten.
- **Bibliothek und andere Geräte (seit 0.4):** Neu gelesen wird beim Start, im Vordergrund, beim Ziehen, nach dem Schließen eines Dokuments und alle 10 Sekunden über einen Vergleich der Stände. Auffrischen: Auflisten immer, einzelne Dateien bei Bedarf, Gezeigtes bei jedem Durchgang, der Rest reihum.
- **Sperre:** je Gerät, über die Anmeldung des Geräts; kein eigenes Kennwort. Startargumente für Tests wirken nur in Debug-Bauten.

Begründungen und Einzelheiten je Version stehen in den Entwicklungsdokumentationen.

## 5. Regeln für die Arbeit

### Quelltext

- Bezeichner englisch, Kommentare deutsch.
- Jede Datei mit Kopf: Dateiname, Projekt, Autorzeile, Datum, **Zweck**, gegebenenfalls Abgrenzung, **Abhängigkeiten**. Vorlage: jede vorhandene Datei.
- Jede Funktion und jeder Initialisierer mit Beschreibung (`///`), Parameter und Rückgabe benannt. Prüfung: `python3 Werkzeuge/Doku/doku_pruefen.py` muss 0 Lücken melden.
- Keine Zugangsdaten, keine lokalen Pfade und keine Server-Interna in versionierten Dateien; solche Angaben gehören in nicht versionierte Dateien (`CLAUDE.local.md`, `Documentation/Intern/`).

### Texte der Oberfläche

- Schlüssel ist der deutsche Text. Englisch steht in `Werkzeuge/Texte/texte_en.json`; daraus erzeugt `python3 Werkzeuge/Texte/texte_erzeugen.py` die Datei `Schreibwerk/Localizable.xcstrings`. Die Katalogdatei nicht von Hand ändern. Dasselbe Werkzeug erzeugt `Schreibwerk/InfoPlist.xcstrings` (Texte der Info.plist) in der Schreibweise von Xcode, mit den Einträgen, die Xcode beim Bauen selbst ergänzt.
- `python3 Werkzeuge/Texte/texte_pruefen.py` findet Texte ohne Übersetzung. In lokalisierten Texten nur einfache Einsetzungen, keine verschachtelten Anführungszeichen.

### Tests

- Jede Funktion wird von Tests abgedeckt; Zeilenabdeckung mindestens 90 % – insgesamt und für jede einzelne Datei. Kernlogik entsteht testgetrieben, soweit sinnvoll.
- **Abdeckungsprüfung** (`Werkzeuge/Pruefung/abdeckung.py`): scheitert, wenn ein Lauf insgesamt oder eine einzelne Datei unter der Schwelle liegt oder wenn eine Funktion keinen Aufruf hat. Bewertet werden beide Simulatoren zusammen: Eine Funktion oder Zeile gilt als belegt, wenn sie in einem der Läufe lief (Lupenleiste und Stifteingabe laufen nur auf dem iPad). Ausnahmen stehen einzeln mit Begründung in `Werkzeuge/Pruefung/abdeckung_ausnahmen.json`; die Liste bleibt kurz, eine Ausnahme ohne Begründung oder ohne Bedarf lässt die Prüfung scheitern. Rückfallwerte in Ausdrücken (`a ?? b`) führt der Bericht als eigene Einträge; sie zählen nicht als Funktion und werden nur genannt (`--liste`).
- **Dialogverzeichnis** (`Werkzeuge/Pruefung/dialoge.json`): führt jeden Dialog – Blatt, Hinweis, Rückfrage, Popover, Kontextmenü, Menü, Datei- und Bildauswahl, runde Stiftpalette, Fenster der Aufträge – mit Fundstelle, Auslöser, allen Bedienelementen samt Wirkung und dem Oberflächentest, der sie belegt. Im Quelltext trägt jede Dialogstelle die Zeile `// Dialog: <Kennung>`. `python3 Werkzeuge/Pruefung/dialoge_pruefen.py` scheitert bei einem Dialog ohne Eintrag, einem Bedienelement ohne Test und einem Eintrag ohne Gegenstück im Quelltext. Belegt heißt: im Oberflächentest geöffnet, jedes Bedienelement einmal bedient und die Wirkung geprüft – auch „Abbrechen“ und das Schließen ohne Eingabe. Was der Simulator nicht bedienen kann, steht als Ausnahme mit Begründung im Verzeichnis und in der Prüfliste für echte Geräte. **Wer einen Dialog oder ein Bedienelement hinzufügt, ergänzt Verzeichnis und Test im selben Schritt.**
- Einzeltests mit Swift Testing (`@Test("deutscher Titel")`); verändernde Aufrufe nicht innerhalb von `#expect`. Oberflächentests mit XCTest.
- Oberflächentests starten die App mit `-UITestStorage fresh` (eigener leerer Ordner, Einstellungen des Geräts im Ausgangszustand, kein gewählter Ordner), auf Deutsch, das iPad im Querformat. Sie laufen auch auf dem iPhone; was den Stift braucht, wird dort übersprungen. Zustände, die sonst ein zweites Gerät herstellt (Notiz im Papierkorb, gelöschte Seite), stellen sie her, indem sie die Testablage von außen ändern (`DialogSupport.swift`).
- Fenster in Tests über `Support.window(size:)` anlegen (Szene der App).
- Geprüft wird auf einem iPad- und einem iPhone-Simulator (iPad Pro 13"; andere iPad-Größen deckt der Prüflauf nicht ab – bei Änderungen an Leisten, Fenstern oder Tastatur einzelne Oberflächentests zusätzlich auf einem 11-Zoll-iPad laufen lassen):

```
xcodebuild test -project Schreibwerk.xcodeproj -scheme Schreibwerk \
  -destination 'platform=iOS Simulator,name=<Gerät>' \
  -enableCodeCoverage YES -resultBundlePath <Ergebnis.xcresult>
xcrun xccov view --report --json <Ergebnis.xcresult> > abdeckung.json
python3 Werkzeuge/Pruefung/abdeckung.py abdeckung.json 90
```

Mit beiden Läufen zusammen (je Lauf der Bericht und die Zeilendaten):

```
xcrun xccov view --archive --json <Ergebnis.xcresult> > zeilen.json
python3 Werkzeuge/Pruefung/abdeckung.py ipad.json ipad-zeilen.json iphone.json iphone-zeilen.json 90
```

Der ganze Prüflauf in einem Schritt – Dialogverzeichnis, Dokumentations- und Textprüfung, Tests auf beiden Simulatoren, Abdeckung über beide Läufe:

```
Werkzeuge/Pruefung/pruefen.sh "<iPad-Simulator>" "<iPhone-Simulator>" [Ergebnisordner]
```

Das Skript baut einmal, prüft zusätzlich das Release-Archiv auf Warnungen und lässt die beiden Simulatoren gleichzeitig laufen. Nie zwei Läufe gleichzeitig auf demselben Simulator.

### Dokumentation

- `Documentation/Schreibwerk_Gesamtkonzept.md` wird mit jeder Version fortgeschrieben (Stand, Architektur, Versionstabelle, bekannte Grenzen).
- Jede Version bekommt `Documentation/Schreibwerk_v<Version>_Entwicklungsdokumentation.md`: Inhalt der Version, Entscheidungen mit Begründung, Tests, bekannte Grenzen.
- Öffentliche Dokumente enthalten keine persönlichen Bezüge und keine lokalen Pfade.

### Versionen und Commits

- Arbeit in kleinen Versionsschritten; jede Version erst nach grünem Lauf auf iPad und iPhone, bestandener Dokumentations- und Textprüfung und geschriebener Entwicklungsdokumentation.
- Versionsmarken sind annotiert (`git tag -a v<Version>`), sonst überträgt `git push --follow-tags` sie nicht.
- **Committen ist in diesem Projekt grundsätzlich erlaubt** – Claude darf hier selbst committen, Marken setzen und übertragen. Diese Erlaubnis gilt ausschließlich für Schreibwerk und für kein anderes Projekt, auch nicht für andere Apps der „…werk“-Familie.
- **Löschen ist innerhalb dieses Projektordners erlaubt.** Außerhalb des Projektordners wird vor dem Löschen für jede einzelne Datei gefragt.

## 6. Wo was steht

| Frage | Ort |
|---|---|
| Ziel, Umfang, Architektur, Grundsatzentscheidungen | `Documentation/Schreibwerk_Gesamtkonzept.md` |
| Was sich je Version geändert hat und warum | `Documentation/Schreibwerk_v*_Entwicklungsdokumentation.md` |
| Dateiformat im Einzelnen | Entwicklungsdokumentation 0.0.2; Ergänzungen (`rahmen.json`, `Auftraege/`) in 0.2; `Flaechen/` und `Zeichnen/` in 0.3 |
| Auftrag der laufenden Version | `Documentation/Schreibwerk_v0.4_Auftrag.md` |
| Stand, Entscheidungen und Grenzen der laufenden Version | `Documentation/Schreibwerk_v0.4_Entwicklungsdokumentation.md` |
| Auftrag der zuletzt umgesetzten Version | `Documentation/Schreibwerk_v0.3_Auftrag.md` |
| Getroffene Entscheidungen und Prüfliste für echte Geräte | Entwicklungsdokumentation 0.3, letzte Abschnitte |
| Befunde aus dem Test von 0.3 und Ansatz für den Abgleich | Entwicklungsdokumentation 0.3, „Test auf echten Geräten (16.12.2026)“ |
| Dialoge und ihre Oberflächentests | `Werkzeuge/Pruefung/dialoge.json` |
| Vorlagen von „Zeichnen lernen“ und ihre Prüfung | `Schreibwerk/Zeichnen/vorlagen.json`, `Werkzeuge/Zeichnen/vorlagen_pruefen.py` |
| Beispielbilder und Vorlagen zum Auftrag | `Documentation/Intern/` (nicht versioniert) |
| Offene Aufgaben über die laufende Version hinaus | Jira-Projekt „Schreibwerk“ (`SW`) |
| Rechner, Konten, Verteilung | `CLAUDE.local.md` (nicht versioniert) |
