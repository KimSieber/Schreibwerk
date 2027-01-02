# Schreibwerk – Arbeitsgrundlage für Claude

Diese Datei ist der Einstieg für jede neue Sitzung. Einzelheiten stehen in `Documentation/`; hier steht, was man wissen muss, bevor man etwas ändert. Rechner- und kontobezogene Angaben stehen in `CLAUDE.local.md` (nicht versioniert).

## 1. Ausgangslage

Schreibwerk ist eine Notiz-App für das iPad mit Apple Pencil, nutzbar auch auf dem iPhone. Der Funktionsumfang folgt dem, was das Schreiben von Hand auf dem iPad braucht; das Erscheinungsbild stammt aus der eigenen „…werk“-Familie. Texte, Grafiken, Lektionen und Sticker anderer Apps werden nicht übernommen.

- **Plattform:** iPadOS und iOS ab 26, Swift und SwiftUI. Eine Mac-Version ist später denkbar, heute kein Ziel.
- **iPhone:** keine Stifteingabe; alles Übrige, was dort sinnvoll ist (mindestens ansehen und ergänzen).
- **Sprachen:** Deutsch (Quellsprache) und Englisch.
- **Daten:** offenes Dateiformat in einem frei wählbaren Ordner, auch bei einem Cloud-Anbieter der Dateien-App. Kein eigener Server, kein Schreibwerk-Konto, kein Tracking. Den Speicherort wählt der Nutzer frei: lokal, iCloud, ein anderer Anbieter der Dateien-App oder ein eigener Server. Ein direkter Zugriff auf den vom Nutzer gewählten Anbieter ist zulässig, wenn der Abgleich es verlangt; eine dauerhafte Bindung an einen einzelnen Anbieter ist es nicht.
- **Veröffentlichung:** App Store ohne Bezahlmodell, Quelltext unter MIT-Lizenz. Verteilung an Tester über TestFlight.

**Entscheidungsregel, in dieser Reihenfolge:** Stabilität, Funktionalität, Bedienbarkeit. Komfort und Unterstützung des Nutzers gehen vor. Ein Weg wird nicht gewählt, nur weil er pragmatischer oder einfacher umzusetzen ist.

## 2. Entwicklungsstand

**Stand 02.01.2027:** Version 0.6.2 (Marke `v0.6.2`, Build 17) ist zu App Store Connect hochgeladen und bei Apple zur Prüfung eingereicht; sie erscheint nach der Freigabe von selbst. Name im App Store: deutsch „Schreibwerk“, englisch „Schreibwerk Notebook“. Die Webseite ist übertragen. Version 0.7 (Marke `v0.7`, Build 18) ist umgesetzt und im Simulator geprüft; der erste Test am Gerät zeigte, dass das Herauszoomen auf Whiteboard und Mindmap weiter scheitert (SW-86). Der Nachtrag 0.7.1 (Marke `v0.7.1`, Build 19) behebt das und ist im Simulator geprüft; Hochladen und Test auf echten Geräten stehen aus (Prüflisten in den Entwicklungsdokumentationen 0.7 und 0.7.1).

| Version | Marke, Build | Inhalt | Abnahme |
|---|---|---|---|
| 0.1 | `v0.1`, 7 | Notizen und Bibliothek | 12.12.2026 |
| 0.2 | `v0.2`, 8 | Abgleich der geöffneten Notiz, Sperre, Aufträge, Lupenleiste | 15.12.2026 |
| 0.3 | `v0.3`, 9 | Whiteboard, Mindmap, Zeichnen lernen | 16.12.2026 |
| 0.4 | `v0.4`, 12 | Abgleich zwischen Geräten, eigene Auswahl, eigene Vorlagen | 19.12.2026 |
| 0.5, 0.5.1 | `v0.5.1`, 14 | „Rückgängig“, Formenerkennung vor dem Abheben, Notiz zu Notizbuch | 21.12.2026 |
| 0.6 | `v0.6`, 15 | Handballenschutz, Blättern mit dem Finger, Fortsetzen, PDF-Dokumente, Formen, Notizzettel | 25.12.2026 |
| 0.6.1 | `v0.6.1`, 16 | Stabilität: zwei Fehler, Befunde des Code-Reviews vom 25.12.2026 | 28.12.2026 |
| 0.6.2 | `v0.6.2`, 17 | Version für den App Store, ohne Änderung am Verhalten | eingereicht 29.12.2026 |
| 0.7 | `v0.7`, 18 | Fehler aus dem Test von 0.6.1, runde Stiftpalette, Bedienzeile von Whiteboard und Mindmap oben, ein Zugang zur Ablage und Prüfung nur auf Anlass, mehrere Seiten auswählen, Übergang beim Blättern, Auftragsliste mit Wochentagen, Beschreibung des Dateiformats | offen; im Simulator geprüft 01.01.2027 |
| 0.7.1 | `v0.7.1`, 19 | Nachtrag: Herauszoomen auf Whiteboard und Mindmap – zwei Finger sind eine Geste, auch mit großer Auflagefläche (SW-86) | offen; im Simulator geprüft 02.01.2027 |

Was jede Version im Einzelnen enthält, steht im Gesamtkonzept (Abschnitte 2 und 6) und in der Entwicklungsdokumentation der Version; die Zwischenmarken zeigt `git tag`. Die „Entscheidungen zur Bestätigung“ aller Versionen bis einschließlich 0.6.2 sind bestätigt (0.6.2 am 29.12.2026); die 33 Entscheidungen aus 0.7 und die 10 aus 0.7.1 stehen zur Bestätigung aus. Zeigt sich eine Entscheidung im Gebrauch als ungünstig, wird sie über einen Eintrag im Backlog geändert.

**Letzter Prüfstand (0.7.1):** 1012 Einzeltests (424 Kern, 14 Erscheinungsbild, 574 App) und 94 Oberflächentests bestanden; Zeilenabdeckung 98,5 % (iPad-Simulator) und 97,8 % (iPhone-Simulator), keine Datei unter 90 %, 10 begründete Ausnahmen; Dialogverzeichnis 85 Dialoge mit 335 Bedienelementen; Dokumentationsprüfung 0 Lücken; Textprüfung 469 von 469; Gegenprobe zum Dateiformat gegen `v0.2` bis `v0.6.2` bestanden; Datenschutz-Manifeste 0 Mängel. Ein vereinzelt roter Test ist kein Beleg für einen Fehler des Simulators: Bis 0.6.2 waren zwei solche Fälle Fehler der App; in 0.7 war von drei Fällen einer ein Fehler der App (`testAssignments`), einer Verhalten des Systems, auf das die Tests jetzt warten (`testCoverImage`), und einer blieb ungeklärt (`testMindmap`); in 0.7.1 waren von drei Fällen zwei Fehler der Tests (`switchFails`, `testDialogPenTools`) und einer Verhalten des Systems (`testDialogPickers`), jeder mit Sonde oder Systemprotokoll belegt. Die Ursache wird gesucht, bevor ein Test wiederholt wird.

**Offen aus dem Gebrauch:**

- **Herauszoomen auf Whiteboard und Mindmap (SW-86):** Die Behebung aus 0.7 (Zoomgrenze) traf die Ursache am Gerät nicht. Dort verwirft der Handballenschutz weit gespreizte Finger (gemessen 42 bis 73 Punkt Halbmesser, Schwelle 35). 0.7.1 lässt zwei Finger als Geste zu; belegt ist das am Mechanismus mit den Messwerten, nicht am Gerät – SW-86 bleibt offen, bis die Abnahme es bestätigt (Prüfliste in der Entwicklungsdokumentation 0.7.1).
- Die beiden anderen Fehler aus dem Test von 0.6.1 – runde Stiftpalette auf Notizzetteln (SW-89), Stiftleiste mit dem Stift bedienen (SW-90) – sind in 0.7 behoben; ob am Gerät genau die belegten Ursachen wirkten, zeigt die Abnahme.
- Ein einzelner flach aufliegender Finger rollt und blättert nicht: Er ist von der Hand nicht zu unterscheiden (Entwicklungsdokumentation 0.7.1, „Bekannte Grenzen“).
- Akkuverbrauch: SW-65 sucht weitere Möglichkeiten, den Energiebedarf zu senken; der Test im Ganztageseinsatz (Testvermerk SW-73) folgt im Januar 2027.
- Was nur echte Geräte zeigen (Stift, Auflagefläche der Hand, Ruhezustand, echter Cloud-Anbieter), steht je Version unter „Bekannte Grenzen“ und in den Prüflisten der Entwicklungsdokumentationen. Der Abgleich ist mit einem iPad, einem iPhone und einem Cloud-Anbieter bestätigt (19.12.2026); andere Anbieter und mehr als zwei Geräte sind ungeprüft.
- `testDialogPickers`: Der frühere Fehlschlag auf dem 11-Zoll-iPad-Simulator ließ sich in 0.7 nicht mehr herstellen (Farbauswahl in 31 von 31 Proben da). In 0.7.1 trat dasselbe Bild auf dem 13-Zoll-Simulator auf und ist geklärt: Die Farbauswahl ist ein eigener Dienst des Systems; braucht er beim ersten Start länger als drei Sekunden, verwirft das System die Anzeige, ein zweiter Tipp öffnet sie. Der Test tippt dann ein zweites Mal; an der App ist nichts geändert, die Farbauswahl bleibt in der Prüfliste für echte Geräte.
- Offene Menüs: Bringt eine Prüfung der Ablage die Änderung eines anderen Geräts, während ein Menü offen ist, kann ein Tipp in diesem Augenblick verloren gehen (Entwicklungsdokumentation 0.7, „Bekannte Grenzen“). Kandidat für das Backlog: Menüs in eigene Ansichten legen, die nur von dem abhängen, was sie zeigen.
- Formatversion: Bei Knoten, Form, Notizzettel, Übungsstand und beim Auflösen einer Konfliktkopie wird sie nicht geprüft (`Documentation/Dateiformat.md`, Abschnitt 10). Eine künftige Formatversion dieser Dateien braucht deshalb einen neuen Dateinamen oder Ordner. Kandidat für das Backlog.

**Aus dem Code-Review vom 25.12.2026 weiter offen:** Aufteilen der großen Klassen, feste Werte, Swift 6 für die App, Datei- und Funktionsköpfe (Entwicklungsdokumentation 0.6.1, „Stand der übrigen Befunde“). Was 0.7 davon erledigt hat, steht in der Entwicklungsdokumentation 0.7, „Befunde aus dem Code-Review“.

Muss eine Korrektur in den App Store, bevor 0.7 dort erscheint, entsteht sie aus der Marke `v0.6.2` auf einem eigenen Zweig. Das iPhone Duo wird nicht unterstützt; Bildschirmfotos dafür entstehen nicht.

Später: „Korrigieren und merken“ für die Handschrifterkennung (SW-68, am 29.12.2026 aus 0.7 herausgenommen; Optionen im Backlog), Zeichenblatt mit Ebenen, Lupenleiste und Aufträge auf Whiteboard und Mindmap, Tagesseiten, Monats- und Wochenansicht, Ziele. Gestrichen: Lernen, Gerätekalender, Freundebuch, Spiele, eigene Mac-Version.

**Backlog:** Offene Aufgaben stehen im Jira-Projekt „Schreibwerk“ (Schlüssel `SW`). Bei der Umsetzung wird Jira nicht gebraucht und nicht gepflegt; das Nachziehen erfolgt nach Abschluss einer Version außerhalb von Claude Code. Der Sprint „Version 0.7“ enthält SW-55, SW-66, SW-67, SW-69 und SW-83 bis SW-92. Offen ohne Sprint: SW-14, SW-16 bis SW-18, SW-68, SW-65 mit Testvermerk SW-73.

## 3. Architektur

Drei Schichten, Abhängigkeiten nur von oben nach unten:

| Schicht | Ort | Aufgabe | Darf abhängen von |
|---|---|---|---|
| App | `Schreibwerk/` | Ansichten, Ansichtsmodelle, Anbindung an PencilKit, PDFKit, Vision, PhotosUI | Kern, Erscheinungsbild, Systemframeworks |
| Kern | `Pakete/SchreibwerkKern/` | Alles, was ohne Oberfläche prüfbar ist, je Bereich ein Ordner: `Modell` (Datenmodell, Dateiformat), `Ablage` (Leseweg, Dateizugriff, Konflikte, Abgleich, Protokoll, Nachbildung eines Anbieters), `Auftraege`, `Beruehrung` (Regelwerk für Hand, Finger und Stift, Blättern), `Bibliothek`, `Flaeche` (Whiteboard), `Formen` (Formenerkennung), `Lupe`, `Mindmap`, `Papier`, `Sperre`, `Suche` (Erkennung, Lesarten, Fundstellen), `Werkzeug` (Stiftleiste, Auswahl, Rückgängig-Folgen), `Zeichnen` | nur Foundation und CoreGraphics; Ausnahme: `FileTransfer` nutzt die C-Bibliothek des Systems (Darwin) zum Klonen von Dateien |
| Erscheinungsbild | `Pakete/WerkDesign/` | Farben, Abstände, Rundungen, Bewegungen, schwebende Flächen, Bausteine der „…werk“-Apps | nur SwiftUI; Ausnahme: `WerkTheme` nutzt UIKit und AppKit für Farben, die Hell und Dunkel folgen |

Der Kern kennt keine Oberfläche; Zeichnungen sind für ihn undurchsichtige Daten. `WerkDesign` enthält keine Texte und keine App-Logik und soll von anderen Apps der Familie übernommen werden können. Andere Projekte der Familie werden von hier aus nicht verändert.

### Ordner der App

| Ordner | Inhalt |
|---|---|
| `App/` | Einstieg, `AppModel` (Ablage bereit / nicht erreichbar), `AppInfo`, `LockModel` (Sperre je Gerät), `TestArguments` (einzige Stelle, die Startargumente liest, seit 0.6.1) |
| `Dienste/` | `StorageLocation` (Ordnerwahl, Lesezeichen), `OwnTemplateFolder` (Ordner für eigene Vorlagen, Lesezeichen je Gerät, seit 0.4), `LibraryService` (Akteur vor der Ablage, seit 0.7 ihr einziger Zugang), `StorageCheck` (`StorageTiming`, Prüfung auf Anlass mit Nachschau, `RetryLater`; seit 0.7), `DeviceActivity` (Stromsparmodus, Schreibaktivität), `SyncSetup` und `SyncProbeModel` (Abgleichprotokoll und Abgleichprüfung), `DrawingMerger`, `TextRecognizer`/`SearchIndexer`, `PickedImage` (ein Bild aus Fotos oder Dateien wählen), `DeviceAuthenticator` (Face ID, Touch ID, Gerätecode), `ErrorText`; seit 0.6: `ResumeStore`, `BackgroundKeeper`, `StorageGate` (Fortsetzen, Hintergrund), `MetricLog`, `StrokeReader` (Erkennung aus den Strichen), `LimitedWork` (wartende Arbeiten mit Grenze); seit 0.6.1: `InkHold` (lesbar oder nicht, Zurückhalten eigener Striche), `StorageAccess` (Zugriff auf den gewählten Ordner mit Ende, in `StorageLocation`), `ExportFiles` (exportierte Dateien anlegen und entfernen), `UnfinishedExtract` (Merker für ein unterbrochenes Herauslösen) |
| `Bibliothek/` | `LibraryModel`, `LibraryView` (Spalten auf dem iPad, Stapel auf dem iPhone), Seitenleiste, Raster, Karten, Formulare, `NoteAppendViews` (lose Notiz einem Notizbuch hinzufügen: Ziehen, Auswahl, Hinweis mit „Rückgängig“, seit 0.5) |
| `Editor/` | `NoteEditorModel`, `NoteEditorView`, `PageCanvasView` (PencilKit-Fläche über dem Blatt), `PageElementsView` (Textfelder, Bilder), `PageRenderer`/`PDFExporter`, `ToolboxStore`, `PenToolbar`, `PenRing`, `EditorBars`, `PageOverview`, `EditorInsertion`, `ShapeAssist`, `ShapeHold` (Formenerkennung vor dem Abheben für Blatt, Fläche und Schreibstreifen, seit 0.5), `InkGauge` (Maß echter Striche je Stift für Form und Originalstrich, seit 0.5.1), `InkMapping`, `PDFSupport`, `InkSelectionView`/`InkSelectionController` (eigene Auswahl von Handschrift für Blatt und Fläche, seit 0.4), `SearchHighlight` (Fundstellen und Suchleiste der Notiz), `ColorChooser` (Farbe des Farbspeichers ersetzen), `RecognizedText` (Blatt „Erkannter Text“ für Notiz und Whiteboard); Aufträge: `AssignmentBoard`, `AssignmentMarksView`, `AssignmentPainter`, `AssignmentChoice`, `AssignmentWindow`, `AssignmentListView`, `AssignmentBookView`/`AssignmentBookPainter` (Auftragsliste als erste Seite); Lupenleiste: `LensStore`, `LensFrameView`, `LensStripView`, `LensPanel`; seit 0.6: `HandGuard` (Handballenschutz für Blatt, Fläche, Streifen und Üben), `PagedDocument` (gemeinsame Seitenleiste von Notiz und PDF), `ShapeBar` (Formen mit Füllung), `SlipBoard`, `SlipsView`, `SlipBar` (Notizzettel), `ContentPopHold` (Zurück-Geste anhalten); seit 0.6.1: `IdlePoll` (Zeitgeber für das Warten auf die Schreibpause, endet mit seinem Besitzer); seit 0.7: `PenPressGesture` (Tipp, Halten oder Rollen in der Stiftleiste; Regel im Kern: `PenPress`), `StrokeCancel` (begonnenen Strich abbrechen), `StrokeTracker` (Berührung verfolgen: Ruhen, Form, langer Druck), `RingPlace` (was die runde Stiftpalette wo anbietet), `PageSelection` (mehrere Seiten), `PageTurnTransition` (weicher Übergang) |
| `Flaeche/` | Whiteboard und Fläche der Mindmap: `BoardModel` (Ausschnitt, Kacheln, Elemente, Speichern, Zusammenführen, Rückgängig-Folge), `BoardCanvasView`/`BoardCanvas` (PencilKit-Fläche in festen Koordinaten), `BoardEditorView`, `BoardMinimapView`, `BoardMiniature` (Miniatur der kleinen Übersicht), `BoardInk`, `BoardRenderer` (Vorschaubild, PDF) |
| `Mindmap/` | `MindModel` (Knoten, Auswahl, Bearbeiten, Rückgängig), `MindSheetView` (Knoten über der Fläche), `MindBar` (Leiste am gewählten Knoten), `MindPainter` (Knoten und Verbindungen für Ansicht, Vorschaubild und PDF) |
| `Zeichnen/` | Zeichnen lernen: `vorlagen.json` (die Vorlagen als Daten), `SketchModel` (Katalog, Übungsstand), `SketchBrowserView` (Gruppen, Raster, Auswahl der Symbole), `SketchPracticeView` (Schritt für Schritt, Durchpausen, Frei üben), `SketchSupport` (Zeichnen der Vorlagen, Umsetzen in Striche); eigene Vorlagen (seit 0.4): `OwnSketchModel` (Katalog aus dem Ordner, Vorschaubilder im Cache des Geräts), `OwnSketchViews` (Rubriken, Raster, Üben); `PracticePens` (eigene Stiftleiste beim Üben, Rückgängig-Folge des Zeichenfelds, seit 0.5) |
| `PDF/` | Dokumentart „PDF“ (seit 0.6): `PDFFiles` (hinzufügen, übertragen), `PDFSource` (ein Dokument je Datei, abseits des Hauptthreads), `PDFReaderModel`, `PDFPageView`, `PDFReaderView`, `PDFWorkBar`, `PDFAttachments` (Dokument der „PDF als Seiten“) |
| `Ansichten/` | Wurzelansicht, Papier, Einstellungen, „Über Schreibwerk“, `LockCover` (Sperransicht und Abdeckung), `LoadingCover` („Wird geladen …“), `SyncProbeView` (Abgleichprüfung) |

### Dateiformat (Version 1)

```
<Ablage>/schreibwerk.json                 Kennzeichnung der Ablage: Formatversion, Anlagezeitpunkt
<Ablage>/Ordner/<UUID>.json               ein Ordner der Bibliothek
<Ablage>/Notizen/<UUID>/notiz.json        Beschreibung der Notiz, Seitenreihenfolge
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/    seite.json, zeichnung.data, text.txt, vorschau.jpg,
                                          rahmen.json (Lage der erkannten Wörter, seit 0.2)
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/Auftraege/<UUID>.json   ein Auftrag (seit 0.2; Feld `weekPlan` seit 0.7)
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/lesarten.json          weitere Lesarten, Erkennung und Version (seit 0.6)
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/Formen/<UUID>.json      eine Form mit Füllung (seit 0.6)
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/Zettel/<UUID>.json      ein Notizzettel (seit 0.6); daneben .data, .txt, .rahmen, .lesarten
<Ablage>/Notizen/<UUID>/Anhaenge/<Name>   Bilder und PDF-Dateien
<Ablage>/Notizen/<UUID>/einband.jpg       Einbandbild eines Notizbuchs (seit 0.4)
<Ablage>/Flaechen/<UUID>/flaeche.json     Whiteboard oder Mindmap (seit 0.3): Beschreibung, belegter Bereich
<Ablage>/Flaechen/<UUID>/Kacheln/<x>_<y>/ zeichnung.data, kachel.json, text.txt, rahmen.json (Kachel von 1024 Punkt)
<Ablage>/Flaechen/<UUID>/Elemente/<UUID>.json   ein Textfeld oder Bild der Fläche
<Ablage>/Flaechen/<UUID>/Knoten/<UUID>.json     ein Knoten der Mindmap; daneben .data (Handschrift), .txt (erkannter Text),
                                          .jpg (Bild des Knotens, seit 0.4)
<Ablage>/Flaechen/<UUID>/Formen/<UUID>.json     eine Form der Fläche (seit 0.6); lesarten.json je Kachel, .lesarten je Knoten
<Ablage>/Flaechen/<UUID>/Anhaenge/<Name>, vorschau.jpg
<Ablage>/Dokumente/<UUID>/                PDF-Dokument (seit 0.6): dokument.json, datei.pdf, vorschau.jpg
<Ablage>/Zeichnen/<Kennung>.json          Übungsstand einer Vorlage (seit 0.3)
<Ablage>/Protokoll/<Gerätekennung>/<Tag>.log   Abgleichprotokoll, eine JSON-Zeile je Vorgang (seit 0.4)
<Ablage>/Protokoll/Proben/                Proben der Abgleichprüfung (seit 0.4)
```

Jede Datei mit Feldern, Typen und zulässigen Werten beschreibt `Documentation/Dateiformat.md` (seit 0.7); wer das Format ändert, ändert dieses Dokument im selben Schritt.

Eine Datei je kleinster Einheit, damit zwei Geräte selten dieselbe Datei ändern. Papierkorb über `trashedAt`. Konfliktkopien des Cloud-Anbieters werden am Dateinamen erkannt und zusammengeführt (Zeichnungen strichweise, Beschreibungen nach jüngerem Stand). Jeder Dateizugriff läuft über `NSFileCoordinator`. Änderungen am Format brauchen eine neue Formatversion und müssen ältere Daten lesen können. Neues kommt nach Möglichkeit als zusätzliche Datei oder als zusätzliches Feld hinzu, die Formatversion bleibt dann 1: Eine ältere App übergeht solche Dateien und beschädigt nichts. Das belegt die Gegenprobe `Werkzeuge/Pruefung/altversion_pruefen.sh` mit dem Kern der Marken `v0.2`, `v0.3`, `v0.4`, `v0.5.1`, `v0.6`, `v0.6.1` und `v0.6.2`; sie läuft in jedem Prüflauf mit. Die Art `pdf` steht nur in `dokument.json`: Eine unbekannte Art in `notiz.json` oder `seite.json` könnte eine ältere App nicht lesen.

**Leseweg (seit 0.4):** Gelesen wird nur über `FileAccess`, aufgefrischt fest mit der höchsten Stufe (`RefreshLevel.highest`); die einzelnen Stufen gibt es nur in der Abgleichprüfung. „Fehlt“ darf nur gesagt werden, wenn der Ordner darüber aufgefrischt ist; alles andere ist „noch nicht geladen“ (`StorageError.notLoaded`) und führt zu „Wird geladen …“ und erneutem Versuch – nie zu leerem Inhalt und nie zu einem Schreiben. `exists` taugt nur als Vorauswahl vor einer genauen Prüfung. Ein Lesezugriff mit Frist läuft auf einem eigenen Thread. Wer neben `LibraryService` viele Dateien zugleich liest, nimmt `LimitedWork`, nicht `Task.detached` je Datei: Wartende Aufgaben belegen sonst alle Threads für Swift-Aufgaben, und jeder Zugriff läuft in seine Frist (seit 0.6).

**Zusammenführen und Entferntes (seit 0.5):** Zeichnungen werden strichweise zusammengeführt; dabei gilt: Was der Nutzer auf diesem Gerät entfernt hat (Rückgängig, Radierer, Auswahl), kommt durch kein Zusammenführen zurück – nicht aus dem eigenen früheren Stand, nicht aus einem veralteten Stand eines anderen Geräts, nicht aus einer Konfliktkopie. Das Gerät führt dazu einen Vermerk je Dokument und Einheit (`RemovalLedger`; Seite, Kachel, Knoten, Notizzettel) außerhalb der Ablage (`Application Support/Entfernt`), der nach 90 Tagen verfällt. Angewandt wird er beim Zusammenführen, beim Auflösen einer Konfliktkopie und beim Laden. Ein dort neu geschriebener Strich kommt weiter an.

**Nicht lesbar (seit 0.6.1):** Handschrift hat drei Zustände neben „vorhanden“: noch nicht geladen, leer und **nicht lesbar**. Abgelegte Handschrift, die dieses Gerät nicht lesen kann, gilt nie als leer (`InkHold.isReadable`; auch eine Datei aus Nullen, die PencilKit ohne Fehler als leere Zeichnung liest, ist nicht lesbar). Eine solche Einheit – Seite, Kachel, Notizzettel, Knoten – wird nie geschrieben, nie entfernt und nie zusammengeführt; sie ist nur ansehbar, alles Übrige bleibt bearbeitbar. Eigene Striche, die noch nicht in der Ablage stehen, hält das Gerät außerhalb der Ablage zurück (`HeldInk`, `Application Support/Zurueckgehalten`) und schreibt sie, sobald der Stand wieder lesbar ist. Wer Handschrift aus der Ablage liest, fragt `InkHold` und schreibt nicht `try? PKDrawing(data:)`.

**Anhänge und Grenze der Ablage (seit 0.6.1):** Namen von Anhängen stehen als Text in `seite.json` und in den Elementen einer Fläche. Ein Pfad entsteht daraus nur über den geprüften Typ `AttachmentName` (ein einfacher Dateiname); `StoragePaths` nimmt keinen Text an. Kopierte Anhänge bekommen immer einen erzeugten Namen. Unabhängig davon führt der Dateizugriff einer Ablage nichts außerhalb ihres Ordners aus (`FileAccess`); von außen herein geht es nur über `importFile`, hinaus nur über `fetch`. Ungenutzte Anhänge werden nur entfernt, wenn alle Seiten der Notiz oder alle Elemente der Fläche lesbar sind (Fläche seit 0.7): Die Verweise einer nicht lesbaren Datei sind unbekannt.

**Fehler (seit 0.6.1):** Ein Fehler wird nicht zu „nichts“ gemacht, wo „nichts“ eine gültige Antwort ist. „Noch nicht geladen“ wird weitergegeben; vom Nutzer Ausgelöstes meldet sein Scheitern in der Ansicht, in der es ausgelöst wurde; Hintergrundarbeit hält es im Abgleichprotokoll fest (`FileAccess.logFailure`, Art `fehler`) und versucht es mit dem nächsten Durchgang erneut – ohne Meldung, die beim Schreiben stört, und ohne neue regelmäßige Abfrage.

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
- **Eine Seite zur Zeit**, Blättern über die Seitenleiste, die Seitenübersicht oder (seit 0.6) mit dem Finger durch Ziehen über den Blattrand. Die Seitenleiste liegt auf dem iPad unter der Stiftleiste, auf dem iPhone unten.
- **Elemente (Textfelder, Bilder) liegen unter der Handschrift**; zum Bearbeiten kommen sie im Modus „Textfelder, Bilder und Formen“ nach oben (auf dem iPhone immer).
- **Speichern** kurz verzögert nach jeder Änderung, spätestens alle 15 Sekunden, sofort beim Blättern, Schließen und Wechsel in den Hintergrund. Die Seitenbeschreibung gilt sofort im Speicher und wird nacheinander geschrieben.
- **Formenerkennung** nur, wenn der Stift am Strichende ruht (0,45 s). Seit 0.5 wird noch vor dem Abheben umgewandelt: Der laufende Strich von PencilKit wird verworfen, die Form leuchtet kurz auf und folgt dem Stift bis zum Abheben (Linie und Pfeil mit dem Ende, geschlossene Formen in Größe und Drehung um ihre Mitte). „Rückgängig“ bringt den Originalstrich zurück (aus den mitverfolgten Berührungen), ein zweites Mal nimmt auch ihn. Am Lineal wird erst nach dem Abheben umgewandelt. Gilt auf Blatt, Fläche und im Schreibstreifen der Lupe. Seit 0.5.1: Die Form bekommt nie die Breite des Werkzeugs, sondern Größe und Deckkraft echter Striche desselben Stifts (`InkGauge`; PencilKit rechnet die Breite je Tinte anders um) – wer Striche selbst baut, nimmt das Maß von dort. Geschlossene Formen: Rechteck, Ellipse und Dreieck werden angepasst, die beste gewinnt, sonst bleibt der Strich; bis 12 Grad Schräglage wird gerade gerichtet, darüber bleibt die Lage. Ein Hinweis erscheint einmal je Gerät beim ersten Einschalten und nimmt keine Berührung an.
- **Stiftleiste je Gerät** in den Einstellungen des Geräts, nicht in der Ablage.
- **Suche:** Handschrift erkennt das Gerät im Hintergrund (seit 0.6 ab iOS und iPadOS 27 aus den Strichen, sonst Vision), nur für Seiten ohne abgelegten Text; das Ergebnis liegt als `text.txt` bei der Seite. Alle Suchwörter müssen vorkommen; Vergleich ohne Groß-/Kleinschreibung und Akzente.
- **Die Zurück-Geste über der Inhaltsfläche ruht**, wo waagerecht gezogen wird – Blatt, Whiteboard, seit 0.6 auch Zeichenfeld beim Üben und PDF-Seite; sonst schließt ein waagerechter Strich, woran gearbeitet wird. Neue Flächen dieser Art rufen `setContentPopGesture` wie die vorhandenen (`ContentPopHold`).
- **Nur eine Änderung der Breite passt das Blatt neu ein**; die Tastatur lässt Zoom und Ausschnitt stehen, ein gewähltes Element bleibt sichtbar.
- **Bedienungshilfen:** Die PencilKit-Fläche gibt Unteransichten nicht weiter; `PageCanvasView` nennt Textfelder, Bilder, Griffe, Zeichen der Aufträge und den Rahmen der Lupe selbst.
- **Andere Geräte (seit 0.7, SW-83):** Geprüft wird nur auf Anlass – Start, Rückkehr in die App, Öffnen eines Dokuments; die Bibliothek dazu nach dem Schließen eines Dokuments (sobald dessen letztes Sichern beendet ist, `LibraryModel.documentClosed`) und beim Herunterziehen – mit zwei Nachschauen nach 5 und weiteren 10 Sekunden, weil ein Anbieter verzögert liefert (`StorageCheck`). Es gibt keine Beobachter und keine Abfrage; Speichern vergleicht mit dem bekannten Stand, ohne aufzufrischen. Fremde Striche erscheinen erst in einer Schreibpause.
- **Regeln für Konflikte (seit 0.7):** Je Datei gilt die letzte Änderung; Handschrift wird strichweise zusammengeführt; eine Löschung gilt, außer das Gelöschte wurde danach geändert (`DeletionRule` im Kern); keine Meldung, außer das offene Dokument wurde woanders gelöscht und hier nicht geändert. `notiz.json` nennt nie eine entfernte Seite.
- **Ein Zugang zur Ablage (seit 0.7, SW-84):** Nur `LibraryService` erreicht die Ablage (`perform`, `transfer`), immer durch das Tor. Neue Stellen bauen keinen eigenen `LibraryStore`, `DiskBackend` oder `FileAccess`; `StorageGatewayTests` nennt die Ausnahmen.
- **Offene Menüs (seit 0.7):** Ändert sich der Zustand, aus dem eine Ansicht mit offenem Menü gezeichnet wird, baut SwiftUI das Menü neu auf; ein Tipp in diesem Augenblick geht verloren. Was sich ohnehin ändert, wird deshalb sofort übernommen und nicht zeitversetzt nachgeholt; Hintergrundarbeit ändert gezeigten Zustand nur, wenn sich wirklich etwas geändert hat.
- **Fundstellen:** Die Erkennung legt die Lage der Wörter als `rahmen.json` ab; markiert wird in der Handschrift das ganze Wort.
- **Aufträge:** eine Datei je Auftrag bei der Seite; unbekannte Felder bleiben beim Schreiben erhalten. Erfasst wird über einen langen Druck (0,5 s), der die runde Stiftpalette an der Stelle öffnet; der dabei entstandene Punkt wird verworfen.
- **Lupenleiste:** Der Schreibstreifen besteht aus zwei PencilKit-Flächen – eine zeigt das Fenster, die andere als „Feld“ schon das nächste; so läuft ein im Feld begonnener Strich ohne Sprung weiter. Jede Änderung aus dem Streifen wird ein Schritt der Rückgängig-Folge des Blatts; es gibt nur diese eine. Die Rechenregeln liegen im Kern (`Lens`). Die Flächen des Streifens bekommen immer neu aufgebaute Zeichnungen (seit 0.5, SW-47): Sonst bringt PencilKit dort Zurückgenommenes mit dem nächsten Strich wieder.
- **Lupenfenster (seit 0.5):** Der Finger verschiebt das Fenster auch im Inneren – nur wenn „Mit dem Finger zeichnen“ aus ist; der Stift schreibt im Inneren und verschiebt am Rand. Solange der Stift schreibt, fasst keine weitere Berührung das Fenster. Für Bedienungshilfen gibt es vier Aktionen zum Verschieben.
- **Auftragsliste als erste Seite (seit 0.3):** Notizbücher beginnen mit einer erzeugten Seite „Aufträge“ – seit 0.6 nur, wenn es einen Auftrag gibt. Sie ist keine Seite der Ablage, zählt nicht mit, lässt sich nicht beschreiben und nicht auswählen; derselbe Zeichner dient Blatt, Miniatur und PDF. Seit 0.7: eine Zeile je Auftrag, ein Tipp öffnet das Fenster des Auftrags; Spalten Mo bis So mit Priorität 1 bis 3 (`WeekPlan`, unspezifisch, ohne Datum) nur für eigene Aufträge.
- **Suche in der Notiz (seit 0.3):** Die Suchleiste des Editors zählt die Fundstellen über alle Seiten und wechselt im Kreis; beim Tippen wird nicht geblättert. Ein Tipp auf das Blatt beendet die Suche.
- **Je Gerät gemerkt, nicht in der Ablage (seit 0.3):** die zuletzt gezeigte Seite je Notiz (`PageMemory`), der Farbspeicher (er gilt für Stifte und Textfelder), der Schalter „Auftragsliste im PDF“.
- **Whiteboard (seit 0.3):** eine PencilKit-Fläche in festen Koordinaten, abgelegt in Kacheln von 1024 Punkt. Ein Strich wird nicht zerschnitten; er gehört zur Kachel seines ersten Punkts, `kachel.json` nennt die Reichweite. Geladen wird, was im Ausschnitt und knapp daneben liegt; mehrere Kacheln kommen in einem Zug auf die Fläche (`batch`). Eigene Rückgängig-Folge (`StepHistory`), weil Kacheln kommen und gehen.
- **Mindmap (seit 0.3):** nutzt die Fläche des Whiteboards; eine Datei je Knoten. Die Anordnung rechnet der Kern, von Hand verschobene Äste behalten ihren Platz. „Rückgängig“ gibt es für Knoten auch auf dem iPhone.
- **Zeichnen lernen (seit 0.3):** ausschließlich eigene Vorlagen aus Grundformen, als Daten in der App (`vorlagen.json`), geprüft von `Werkzeuge/Zeichnen/vorlagen_pruefen.py`. Nichts aus fremden Sammlungen, auch nicht abgewandelt. Es wird nicht bewertet; „Geübt“ setzt der Nutzer. Symbole werden echte Striche des gewählten Stifts und sind ein Schritt der Rückgängig-Folge.
- **Eigene Vorlagen (seit 0.4):** Der Ordner für eigene Vorlagen gilt je Gerät und liegt außerhalb der Ablage; gemerkt wird er als Lesezeichen in den Einstellungen des Geräts. Schreibwerk liest daraus und ändert nichts. Die Kennung einer Vorlage entsteht aus Rubrik und Dateiname, damit der Übungsstand (`Zeichnen/<Kennung>.json` in der Ablage, wie bei den eingebauten) auf jedem Gerät zur selben Vorlage gehört. Vorschaubilder liegen im Cache des Geräts.
- **Rückgängig-Folgen (seit 0.5):** Wo Schreibwerk eine Zeichnung selbst setzt, bekommt die PencilKit-Fläche eine neu aufgebaute Zeichnung, oder Schreibwerk führt die Folge selbst (Whiteboard: `StepHistory`; Zeichenfeld beim Üben: `SnapshotHistory`). Die Folge von PencilKit darf nach einem Setzen von außen nicht weiterbenutzt werden.
- **Lose Notiz einem Notizbuch hinzufügen (seit 0.5):** Alle Seiten kommen als Kopien mit neuen Kennungen ans Ende des Notizbuchs, mit eigenem Papier und allem Inhalt; erst danach geht die Notiz in den Papierkorb. Ohne Rückfrage, umkehrbar über den Hinweis („Rückgängig“). Bei unvollständig geladenem Stand wird nichts geschrieben.
- **Einbandbild (seit 0.5):** eingepasst, nie beschnitten; die freie Fläche zeigt die Einbandfarbe.
- **Stiftleiste beim Üben (seit 0.5):** dieselbe Ansicht wie in den Notizen mit einer Auswahl von Knöpfen, aber ein eigener Speicher je Gerät (`toolbox.practice`). Er beginnt als Kopie der Stiftleiste der Notizen und ist danach unabhängig – in beide Richtungen, auch bei den Farben. Auf dem iPhone zeichnet immer der Finger.
- **Hintergrundarbeit (seit 0.6):** Texterkennung und Vorschaubilder laufen nur in Schreibpausen.
- **Hand, Finger und Stift (seit 0.6):** Welche Berührung was darf, entscheidet der Kern (`TouchGuard`); die App meldet Berührungen und führt aus. Unterschieden wird nach Berührungsart in den Gesten, nie im `hitTest` – dort steht noch nicht verlässlich fest, ob Finger oder Stift aufsetzt. Neue Gesten auf Blatt oder Fläche fragen `HandGuard`. Der Simulator meldet je Gerätemodell eine feste, erfundene Auflagefläche; `HandTouch` wertet sie dort nicht aus. PencilKit führt zwei Zeichengesten, nennt aber nur eine: Wer einen Strich abbricht, nimmt `cancelDrawing()` (`StrokeCancel`, seit 0.7 der eine Weg für alle Flächen), nie `drawingGestureRecognizer` allein. Ob ein Druck auf einen Stift der Leiste Tipp, Halten oder Rollen ist, entscheidet `PenPress` im Kern. **Zwei Finger sind eine Geste (seit 0.7.1, SW-86):** Setzen zwei Finger innerhalb von `TouchGuard.pairTime` auf, dürfen sie rollen und zoomen, auch wenn einer oder beide so groß aufliegen wie eine Hand; der zuerst verworfene wird wieder zugelassen. Es bleibt: Solange der Stift aufliegt und in der Sperrzeit nach seinem Abheben wirkt keine große Auflagefläche, ein einzelner großer Kontakt wirkt nie. Rollen und Zoomen von Blatt und Fläche warten auf die Sperre, weil diese es dem System selbst sagt (`HandBlocker.shouldBeRequiredToFail`) – nicht über `require(toFail:)`, das eine später angelegte Zoomgeste nicht erreicht. Ein einzelner großer Kontakt steht erst als „verworfen“ im Abgleichprotokoll, wenn kein zweiter Finger mehr folgen kann.
- **Fortsetzen und Hintergrund (seit 0.6):** Was offen ist, merkt das Gerät laufend. Im Hintergrund beginnt kein Zugriff auf die Ablage; alle Zugriffe gehen über `LibraryService` und das Tor (`StorageGate`).
- **Erkennung (seit 0.6):** `text.txt` bleibt der wahrscheinlichste Text; weitere Lesarten dienen nur der Suche. Ein Gerät mit schlechterer Erkennung überschreibt kein besseres Ergebnis derselben Handschrift.
- **PDF-Dokumente (seit 0.6):** nur ansehen. Die Datei steht nie ganz im Speicher; gezeigt wird eine Kopie auf dem Gerät. Je Datei gibt es ein `PDFDocument`, auch für „PDF als Seiten“.
- **Formen mit Füllung (seit 0.6):** hinter der Handschrift, unter Textfeldern und Bildern. Im Speicher ein Element, in der Ablage eine eigene Datei; `seite.json` nennt sie nicht. Es gibt „Rückgängig“ (nur der Unterschied, fremde Formen bleiben).
- **Notizzettel (seit 0.6):** liegen über allem auf dem Blatt und haben eigene Handschrift. Eine einzige PencilKit-Fläche (`SlipPen`) wird beim Aufsetzen auf den berührten Zettel gelegt; ihre Schritte stehen in der Rückgängig-Folge des Blatts. Nicht auf Whiteboard, Mindmap, PDF-Dokument und Auftragsliste.
- **Ordnerwechsel (seit 0.6.1):** Der neue Ordner wird erst gemerkt, wenn das Kopieren gelungen ist; bis dahin bleibt der bisherige in Kraft, auch nach einem Neustart. Kopiert wird je Eintrag ganz oder gar nicht, ein erneuter Versuch ergänzt nur das Fehlende. Den Zugriff auf einen gewählten Ordner hält `StorageAccess`; er endet erst, wenn kein Dienst mehr auf dem Ordner arbeitet.
- **Hinweise mit „Rückgängig“ (seit 0.6.1):** Ein Hinweis verschwindet erst, wenn das Zurücknehmen gelungen ist; nach einem Fehlschlag bleibt er für die übliche Zeit stehen.
- **Exportierte Dateien (seit 0.6.1):** entstehen nur über `ExportFiles` im temporären Ordner und werden entfernt, wenn das Teilen-Blatt schließt, sonst beim nächsten Start.
- **Sperre:** je Gerät, über die Anmeldung des Geräts; kein eigenes Kennwort. Sie schützt den Blick in die App und verschlüsselt keine Dateien; die Einstellungen sagen das (seit 0.6.1).
- **Testschalter (seit 0.6.1):** Startargumente für Tests liest nur `TestArguments`; außerhalb von Debug-Bauten liefert der Typ nichts. Wer einen Schalter auswertet, verlangt diesen Typ als Parameter, nie eine Liste von Texten. Der vorgegebene Ausweis der Tests (`ScriptedAuthenticator`) steht nur in Abschnitten für Debug-Bauten; der Prüflauf sieht dazu im Release-Archiv nach.

Begründungen und Einzelheiten je Version stehen in den Entwicklungsdokumentationen.

## 5. Regeln für die Arbeit

### Quelltext

- Bezeichner englisch, Kommentare deutsch.
- Jede Datei mit Kopf: Dateiname, Projekt, Autorzeile, Datum, **Zweck**, gegebenenfalls Abgrenzung, **Abhängigkeiten**. Vorlage: jede vorhandene Datei.
- **Wer Striche selbst baut** (Formen, Symbole und alles Künftige), nimmt Größe und Deckkraft der Strichpunkte aus `InkGauge`, nie die Breite des Werkzeugs (`InkMapping.width`): PencilKit rechnet sie je Tinte anders um; ein solcher Strich ist in geringer Stärke unsichtbar und sonst zu dick (SW-48, SW-49, SW-63).
- **Kein `try?` und kein leeres `catch`, wo „nichts“ eine gültige Antwort ist** („keine Aufträge“, „kein Text“, „leere Zeichnung“): Der Aufrufer könnte den Fehler nicht mehr von der Antwort unterscheiden (SW-74, SW-78). Bleibt ein Rückfall gewollt, steht der Grund als Kommentar dabei.
- **Wer Handschrift aus der Ablage liest**, unterscheidet „nicht lesbar“ von „leer“ über `InkHold`; **wer aus gespeichertem Text einen Pfad bildet**, nimmt einen geprüften Typ (`AttachmentName`, `UUID`, `TileID`).
- Jede Funktion und jeder Initialisierer mit Beschreibung (`///`), Parameter und Rückgabe benannt. Prüfung: `python3 Werkzeuge/Doku/doku_pruefen.py` muss 0 Lücken melden.
- Keine Zugangsdaten, keine lokalen Pfade und keine Server-Interna in versionierten Dateien; solche Angaben gehören in nicht versionierte Dateien (`CLAUDE.local.md`, `Documentation/Intern/`).

- **Datenschutz-Manifeste (seit 0.6.2):** Wer eine Schnittstelle nutzt, für die Apple eine Begründung verlangt (`UserDefaults`, Zeitstempel von Dateien, `systemUptime`, Speicherplatz, aktive Tastaturen), trägt sie in das Manifest des Programmteils ein, der sie nutzt – App und Kern haben je eines. Prüfung: `python3 Werkzeuge/Pruefung/datenschutz_pruefen.py`.

### Texte der Oberfläche

- Schlüssel ist der deutsche Text. Englisch steht in `Werkzeuge/Texte/texte_en.json`; daraus erzeugt `python3 Werkzeuge/Texte/texte_erzeugen.py` die Datei `Schreibwerk/Localizable.xcstrings`. Die Katalogdatei nicht von Hand ändern. Dasselbe Werkzeug erzeugt `Schreibwerk/InfoPlist.xcstrings` (Texte der Info.plist) in der Schreibweise von Xcode, mit den Einträgen, die Xcode beim Bauen selbst ergänzt.
- `python3 Werkzeuge/Texte/texte_pruefen.py` findet Texte ohne Übersetzung. In lokalisierten Texten nur einfache Einsetzungen, keine verschachtelten Anführungszeichen.

### Tests

- Jede Funktion wird von Tests abgedeckt; Zeilenabdeckung mindestens 90 % – insgesamt und für jede einzelne Datei. Kernlogik entsteht testgetrieben, soweit sinnvoll.
- **Abdeckungsprüfung** (`Werkzeuge/Pruefung/abdeckung.py`): scheitert, wenn ein Lauf insgesamt oder eine einzelne Datei unter der Schwelle liegt oder wenn eine Funktion keinen Aufruf hat. Bewertet werden beide Simulatoren zusammen: Eine Funktion oder Zeile gilt als belegt, wenn sie in einem der Läufe lief (Lupenleiste und Stifteingabe laufen nur auf dem iPad). Ausnahmen stehen einzeln mit Begründung in `Werkzeuge/Pruefung/abdeckung_ausnahmen.json`; die Liste bleibt kurz, eine Ausnahme ohne Begründung oder ohne Bedarf lässt die Prüfung scheitern. Rückfallwerte in Ausdrücken (`a ?? b`) führt der Bericht als eigene Einträge; sie zählen nicht als Funktion und werden nur genannt (`--liste`).
- **Dialogverzeichnis** (`Werkzeuge/Pruefung/dialoge.json`): führt jeden Dialog – Blatt, Hinweis, Rückfrage, Popover, Kontextmenü, Menü, Datei- und Bildauswahl, runde Stiftpalette, Fenster der Aufträge – mit Fundstelle, Auslöser, allen Bedienelementen samt Wirkung und dem Oberflächentest, der sie belegt. Im Quelltext trägt jede Dialogstelle die Zeile `// Dialog: <Kennung>`. `python3 Werkzeuge/Pruefung/dialoge_pruefen.py` scheitert bei einem Dialog ohne Eintrag, einem Bedienelement ohne Test und einem Eintrag ohne Gegenstück im Quelltext. Belegt heißt: im Oberflächentest geöffnet, jedes Bedienelement einmal bedient und die Wirkung geprüft – auch „Abbrechen“ und das Schließen ohne Eingabe. Was der Simulator nicht bedienen kann, steht als Ausnahme mit Begründung im Verzeichnis und in der Prüfliste für echte Geräte. **Wer einen Dialog oder ein Bedienelement hinzufügt, ergänzt Verzeichnis und Test im selben Schritt.**
- Einzeltests mit Swift Testing (`@Test("deutscher Titel")`); verändernde Aufrufe nicht innerhalb von `#expect`. Oberflächentests mit XCTest.
- Oberflächentests starten die App mit `-UITestStorage fresh` (eigener leerer Ordner, Einstellungen des Geräts im Ausgangszustand, kein gewählter Ordner), auf Deutsch, das iPad im Querformat. Sie laufen auch auf dem iPhone; was den Stift braucht, wird dort übersprungen. Zustände, die sonst ein zweites Gerät herstellt (Notiz im Papierkorb, gelöschte Seite), stellen sie her, indem sie die Testablage von außen ändern (`DialogSupport.swift`).
- Fenster in Tests über `Support.window(size:)` anlegen (Szene der App). Das Fenster ist unsichtbar; ein Test, der ein Bild einer Ansicht braucht (`snapshotView`), zeigt es und wartet auf das erste Zeichnen.
- Oberflächentests gelten nur im Vollbild. Steht ein iPad-Simulator im Modus „Fenster-Apps“, erkennen die Tests das beim Start und führen Fehlschläge als erwartete Fehlschläge mit dieser Begründung (`expectFailuresInSmallWindow`).
- **Tipps in Hinweisen und Rückfragen des Systems** laufen in Oberflächentests über `tapInAlert`: Solange ein Hinweis einblendet, nimmt das System keinen Tipp an (seit 0.7, mit Sonde belegt). **Einträge unter der Überschrift eines Menüs** gibt das System ohne Kennung weiter; Tests sprechen sie über die Beschriftung an, innerhalb des Menüs.
- **Dienste des Systems, Regler, zweite App (seit 0.7.1):** Die Farbauswahl des Systems öffnen Oberflächentests über `openSystemColorPicker` – startet ihr Dienst zu spät, verwirft das System die Anzeige, und erst ein zweiter Tipp öffnet sie. Regler werden weit gezogen (`farSliderPosition`); ein kurzer Zug ändert im Simulator mitunter nichts. Ein Einzeltest, der eine zweite App auf demselben Ordner startet, wartet auf deren Hintergrundarbeit (`waitForIndexing`), bevor die erste weiterarbeitet. Ob ein Tipp ankam und was das System daraus machte, zeigt das Systemprotokoll des Simulators im Ergebnispaket (`xcresulttool export diagnostics`, `log show --archive`).
- **Auflagefläche im Simulator (seit 0.7.1):** Der Simulator misst keine. Einzeltests geben sie über `HandTouch(id:isPen:radius:…)` vor, Oberflächentests über den Schalter `-UITestFingerRadius <Punkt>` (gilt nur für Berührungen auf den Zeichenflächen; `testZoomWithFlatFingers`).
- **Zusatzläufe im Hochformat:** Die Seitenübersicht ist auf dem iPad nur im Querformat eine Leiste, sonst ein Raster; Tests unterscheiden das über `hasPageStrip`. Ein Test, der selbst dreht, setzt seine Ausgangslage selbst.
- Geprüft wird auf einem iPad- und einem iPhone-Simulator (iPad Pro 13"; andere iPad-Größen deckt der Prüflauf nicht ab – bei Änderungen an Leisten, Fenstern oder Tastatur einzelne Oberflächentests zusätzlich auf einem 11-Zoll-iPad laufen lassen, quer und mit `TEST_RUNNER_HOCHFORMAT=1` vor dem Aufruf hoch):

```
lockf -k /tmp/xcode.lock xcodebuild test -project Schreibwerk.xcodeproj -scheme Schreibwerk \
  -destination 'platform=iOS Simulator,id=<UDID>' -only-testing:<Test> \
  -enableCodeCoverage YES -resultBundlePath <Ergebnis.xcresult>
xcrun xccov view --report --json <Ergebnis.xcresult> > abdeckung.json
python3 Werkzeuge/Pruefung/abdeckung.py abdeckung.json 90
```

Mit beiden Läufen zusammen (je Lauf der Bericht und die Zeilendaten):

```
xcrun xccov view --archive --json <Ergebnis.xcresult> > zeilen.json
python3 Werkzeuge/Pruefung/abdeckung.py ipad.json ipad-zeilen.json iphone.json iphone-zeilen.json 90
```

Der ganze Prüflauf in einem Schritt – Dialogverzeichnis, Dokumentations- und Textprüfung, Datenschutz-Manifeste, Tests auf beiden Simulatoren, Abdeckung über beide Läufe:

```
Werkzeuge/Pruefung/pruefen.sh "<iPad-Simulator>" "<iPhone-Simulator>" [Ergebnisordner]
```

Das Skript baut einmal, prüft zusätzlich das Release-Archiv auf Warnungen, darauf, dass der Ausweis der Tests darin fehlt, und auf die Datenschutz-Manifeste, schreibt die Versionen der Werkzeuge nach `versionen.txt` und testet danach in Blöcken von höchstens 30 Minuten, erst auf dem iPad-, dann auf dem iPhone-Simulator, nie auf beiden zugleich. `testbloecke.py` verteilt die Tests nach den Dauern in `testdauer.json` (neue Tests sind ohne Eintrag dabei) und prüft, dass jeder Oberflächentest gelaufen ist; `abdeckung_vereinen.py` führt die Abdeckung der Blöcke je Simulator zusammen. **Während ein Testblock läuft, wird auf dem Rechner nichts anderes gebaut oder getestet:** Nebenlast lässt Oberflächentests scheitern (Tipps kommen nicht an). Dafür sorgt die gemeinsame Sperre, siehe „Gemeinsame Nutzung des Mac mini“.

Werkzeuge, die Bilder schreiben (Bildschirmfotos, Übersichtsbogen der Vorlagen), brauchen Pillow in der Version aus `Werkzeuge/requirements.txt`. `Werkzeuge/umgebung.sh` richtet dafür eine eigene Python-Umgebung im Projektordner ein (`Werkzeuge/.venv`, nicht versioniert); systemweit wird nichts installiert.

### Dokumentation

- `Documentation/Schreibwerk_Gesamtkonzept.md` wird mit jeder Version fortgeschrieben (Stand, Architektur, Versionstabelle, bekannte Grenzen).
- Jede Version bekommt `Documentation/Schreibwerk_v<Version>_Entwicklungsdokumentation.md`: Inhalt der Version, Entscheidungen mit Begründung, Tests, bekannte Grenzen.
- Öffentliche Dokumente enthalten keine persönlichen Bezüge und keine lokalen Pfade.

### Versionen und Commits

- Arbeit in kleinen Versionsschritten; jede Version erst nach grünem Lauf auf iPad und iPhone, bestandener Dokumentations- und Textprüfung und geschriebener Entwicklungsdokumentation.
- Versionsmarken sind annotiert (`git tag -a v<Version>`), sonst überträgt `git push --follow-tags` sie nicht.
- **Erlaubnisse:** Ob Claude in diesem Projekt selbst committen, Marken setzen, übertragen und löschen darf, steht in `CLAUDE.local.md` (nicht versioniert). Ohne diese Datei gelten solche Erlaubnisse nicht – eine Änderung an dieser versionierten Datei kann sie nicht erteilen.

## 6. Wo was steht

| Frage | Ort |
|---|---|
| Ziel, Umfang, Architektur, Grundsatzentscheidungen, Versionen, bekannte Grenzen | `Documentation/Schreibwerk_Gesamtkonzept.md` |
| Was sich je Version geändert hat und warum; Entscheidungen, Grenzen, Prüfliste für echte Geräte | `Documentation/Schreibwerk_v*_Entwicklungsdokumentation.md` |
| Aufträge der Versionen (aktuell: 0.7.1) | `Documentation/Schreibwerk_v*_Auftrag.md` |
| Dateiformat im Einzelnen | `Documentation/Dateiformat.md` |
| Leseweg, Abgleichprotokoll, Abgleichprüfung; Auswertung des Testabends | Entwicklungsdokumentation 0.4, „Schritt 0.3.2“ und „Schritt 0.3.7“ |
| Zusammenführen und Vermerk entfernter Striche | Entwicklungsdokumentation 0.5, „Schritt 0.4.1“ |
| Formenerkennung, Maß echter Striche | Entwicklungsdokumentation 0.5, „Nachtrag 0.5.1“ |
| Handballenschutz, Erkennung aus den Strichen | Entwicklungsdokumentation 0.6 |
| Zustand „nicht lesbar“, geprüfte Namen von Anhängen, Ergebnis je Befund des Code-Reviews, Stand der übrigen Befunde | Entwicklungsdokumentation 0.6.1 |
| Datenschutz-Manifeste, Bildschirmfotos | Entwicklungsdokumentation 0.6.2; `Werkzeuge/Bilder/bilder_erzeugen.sh` |
| Prüfung der Ablage auf Anlass, Regeln für Konflikte, Zugang über den Dienst, runde Stiftpalette, Auftragsliste | Entwicklungsdokumentation 0.7 |
| Zwei Finger als Geste, Messwerte der Auflagefläche vom Gerät, Anmeldung der Sperre für Rollen und Zoomen | Entwicklungsdokumentation 0.7.1 |
| Einstellungen des Code-Reviews, angenommene Risiken | `review-profile.md` |
| Dialoge und ihre Oberflächentests | `Werkzeuge/Pruefung/dialoge.json` |
| Vorlagen von „Zeichnen lernen“ und ihre Prüfung | `Schreibwerk/Zeichnen/vorlagen.json`, `Werkzeuge/Zeichnen/vorlagen_pruefen.py` |
| Versionen der Werkzeuge, Python-Umgebung | `README.md`, `Werkzeuge/requirements.txt`, `Werkzeuge/umgebung.sh` |
| Abgleichprotokoll auswerten | `Werkzeuge/Pruefung/protokolle_pruefen.py` (`--werte` für Messwerte) |
| Offene Aufgaben über die laufende Version hinaus | Jira-Projekt „Schreibwerk“ (`SW`) |
| Rechner, Konten, Verteilung, Erlaubnisse, Review-Bericht, Beispielbilder | `CLAUDE.local.md` und `Documentation/Intern/` (nicht versioniert) |

## Gemeinsame Nutzung des Mac mini
- Auf diesem Mac arbeitet parallel ein zweites Projekt.
- Jeder Build und jeder Testblock läuft über
  `lockf -k /tmp/xcode.lock <Befehl>`, im Hintergrund gestartet.
- Ein Testblock dauert höchstens 30 Minuten. Nie den
  gesamten Testlauf unter einer einzigen Sperre starten.
- Nur den eigenen Simulator verwenden, immer per UDID.
  Ihn vor Freigabe der Sperre herunterfahren.
- Verboten: `simctl shutdown all`, `simctl erase all`,
  `killall Simulator`, `killall xcodebuild`, Ziel `booted`.
- Während des Wartens ohne Build weiterarbeiten, aber keine
  Dateien ändern, die der wartende Lauf prüft.
- **Ausnahme `pruefen.sh`:** ohne `lockf` aufrufen. Das Skript holt
  sich die Sperre je Bau und Testblock selbst und gibt sie dazwischen
  frei; es bricht ab, wenn es unter `lockf` gestartet wird.
- **Ausnahme `bilder_erzeugen.sh`:** als Ganzes unter der Sperre
  aufrufen, obwohl es gut eine Stunde dauert.
- Alle übrigen Skripte, die bauen oder testen (`altversion_pruefen.sh`,
  `altablage_erzeugen.sh`, `echtablage_pruefen.sh`), einzeln nur mit
  `lockf` aufrufen.
