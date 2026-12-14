# Schreibwerk – Arbeitsgrundlage für Claude

Diese Datei ist der Einstieg für jede neue Sitzung. Einzelheiten stehen in `Documentation/`; hier steht, was man wissen muss, bevor man etwas ändert. Rechner- und kontobezogene Angaben stehen in `CLAUDE.local.md` (nicht versioniert).

## 1. Ausgangslage

Schreibwerk ist eine Notiz-App für das iPad mit Apple Pencil, nutzbar auch auf dem iPhone. Vorbild im Funktionsumfang ist die App „Stiftwerk: Notizen & Tagebuch“; das Erscheinungsbild stammt aus der eigenen „…werk“-Familie. Texte, Grafiken, Lektionen und Sticker des Vorbilds werden nicht übernommen.

- **Plattform:** iPadOS und iOS ab 26, Swift und SwiftUI. Eine Mac-Version ist später denkbar, heute kein Ziel.
- **iPhone:** keine Stifteingabe; alles Übrige, was dort sinnvoll ist (mindestens ansehen und ergänzen).
- **Sprachen:** Deutsch (Quellsprache) und Englisch.
- **Daten:** offenes Dateiformat in einem frei wählbaren Ordner, auch bei einem Cloud-Anbieter der Dateien-App. Kein Server, kein Konto, kein Tracking. Schreibwerk spricht selbst mit keinem Cloud-Dienst.
- **Veröffentlichung:** App Store ohne Bezahlmodell, Quelltext unter MIT-Lizenz. Verteilung an Tester über TestFlight.

**Entscheidungsregel, in dieser Reihenfolge:** Stabilität, Funktionalität, Bedienbarkeit. Komfort und Unterstützung des Nutzers gehen vor. Ein Weg wird nicht gewählt, nur weil er pragmatischer oder einfacher umzusetzen ist.

## 2. Entwicklungsstand

- **Version 0.1** (Marke `v0.1`) ist fertig und über TestFlight verteilt; danach folgten nur zwei Commits, die Compiler-Warnungen beheben.
- Umfang 0.1 „Notizen und Bibliothek“: Notizbücher mit Einband, lose Notizen, Ordner, Papierkorb; Seiteneditor mit acht Stiftarten, Stiftleiste, Farbspeicher, runder Stiftpalette, Radierer, Lasso, Lineal, Formenerkennung, Pencil-Gesten; vier Lineaturen, mehrere Formate; Textfelder, Bilder, PDF-Seiten; Suche über Titel, Handschrift, Textfelder und PDF-Text; Export als PDF.
- Marken im Repository: `v0.0.1`, `v0.0.2`, `v0.0.3`, `v0.0.5` (enthält 0.0.4), `v0.0.6`, `v0.1`.
- Letzter Prüfstand (0.1): 135 Einzeltests und 7 Oberflächentests bestanden; Zeilenabdeckung 97,0 % (iPad-Simulator), 93,7 % (iPhone-Simulator), 91,4 % nur mit Einzeltests.
- **Nicht geprüft:** Release-Bau außerhalb des Archivierens, Schreibgefühl und Gesten mit echtem Apple Pencil, Handschrifterkennung mit echter Schrift, Abgleich zwischen zwei Geräten über einen Cloud-Ordner, englische Oberfläche am Bildschirm.
- **Bekannte Grenzen:** siehe `Documentation/Schreibwerk_Gesamtkonzept.md`, Abschnitt 7. Das App-Symbol ist ein vorläufiger Entwurf.
- **Planung:** 0.2 Testbefunde und Erweiterungen (Auftrag unten), 0.3 Whiteboard, Mindmap und Zeichnen (Zeichenblatt mit Ebenen, Zeichnen lernen); später Tagesseiten, Monats-/Wochenansicht, Ziele, App-Store-Veröffentlichung. Gestrichen: Lernen, Gerätekalender, Freundebuch, Spiele, eigene Mac-Version. Einzelheiten: Gesamtkonzept, Abschnitt 2.2.

**Aktueller Auftrag: Version 0.2.** Vollständig beschrieben in `Documentation/Schreibwerk_v0.2_Auftrag.md` – für die Umsetzung die einzige Quelle. Selbstständig umsetzen, ohne Rückfragen, in beliebig vielen Zwischenschritten mit Commits und Marken; fertig ist 0.2 erst nach grünem Lauf auf iPad und iPhone, bestandener Dokumentations- und Textprüfung und geschriebener Entwicklungsdokumentation. Als ersten Commit die vorbereiteten, noch nicht übertragenen Dokumente (diese Datei, Gesamtkonzept, Auftrag) übernehmen.

**Backlog:** Darüber hinaus stehen offene Aufgaben im Jira-Projekt „Schreibwerk“ (Schlüssel `SW`). Bei der Umsetzung wird Jira nicht gebraucht und nicht gepflegt; das Nachziehen erfolgt nach Abschluss einer Version außerhalb von Claude Code.

## 3. Architektur

Drei Schichten, Abhängigkeiten nur von oben nach unten:

| Schicht | Ort | Aufgabe | Darf abhängen von |
|---|---|---|---|
| App | `Schreibwerk/` | Ansichten, Ansichtsmodelle, Anbindung an PencilKit, PDFKit, Vision, PhotosUI | Kern, Erscheinungsbild, Systemframeworks |
| Kern | `Pakete/SchreibwerkKern/` | Datenmodell, Dateiformat, Ablage, Konflikte, Bibliotheksstand, Stiftleistenzustand, Formenerkennung, Suche, Aufträge (Modell, Lage der Zeichen, Listenabfrage), Lupe (Rechenwerk für Fenster, Ränder, Weiterschreiben) | nur Foundation und CoreGraphics |
| Erscheinungsbild | `Pakete/WerkDesign/` | Farben, Abstände, Rundungen, Bewegungen, Bausteine der „…werk“-Apps | nur SwiftUI |

Der Kern kennt keine Oberfläche; Zeichnungen sind für ihn undurchsichtige Daten. `WerkDesign` enthält keine Texte und keine App-Logik und soll von anderen Apps der Familie übernommen werden können. Andere Projekte der Familie werden von hier aus nicht verändert.

### Ordner der App

| Ordner | Inhalt |
|---|---|
| `App/` | Einstieg, `AppModel` (Ablage bereit / nicht erreichbar), `AppInfo` |
| `Dienste/` | `StorageLocation` (Ordnerwahl, Lesezeichen), `LibraryService` (Akteur vor der Ablage), `DrawingMerger`, `TextRecognizer`/`SearchIndexer`, `ErrorText` |
| `Bibliothek/` | `LibraryModel`, `LibraryView` (Spalten auf dem iPad, Stapel auf dem iPhone), Seitenleiste, Raster, Karten, Formulare |
| `Editor/` | `NoteEditorModel`, `NoteEditorView`, `PageCanvasView` (PencilKit-Fläche über dem Blatt), `PageElementsView` (Textfelder, Bilder), `PageRenderer`/`PDFExporter`, `ToolboxStore`, `PenToolbar`, `PenRing`, `EditorBars`, `PageOverview`, `EditorInsertion`, `ShapeAssist`, `InkMapping`, `PDFSupport`, `SearchHighlight`; Aufträge: `AssignmentBoard`, `AssignmentMarksView`, `AssignmentPainter`, `AssignmentChoice`, `AssignmentWindow`, `AssignmentListView`; Lupenleiste: `LensStore`, `LensFrameView`, `LensStripView`, `LensPanel` |
| `Ansichten/` | Wurzelansicht, Papier, Einstellungen, „Über Schreibwerk“ |

### Dateiformat (Version 1)

```
<Ablage>/schreibwerk.json                 Kennung und Formatversion
<Ablage>/Ordner/<UUID>.json               ein Ordner der Bibliothek
<Ablage>/Notizen/<UUID>/notiz.json        Beschreibung der Notiz, Seitenreihenfolge
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/    seite.json, zeichnung.data, text.txt, vorschau.jpg
<Ablage>/Notizen/<UUID>/Anhaenge/<Name>   Bilder und PDF-Dateien
```

Eine Datei je kleinster Einheit, damit zwei Geräte selten dieselbe Datei ändern. Papierkorb über `trashedAt`. Konfliktkopien des Cloud-Anbieters werden am Dateinamen erkannt und zusammengeführt (Zeichnungen strichweise, Beschreibungen nach jüngerem Stand). Jeder Dateizugriff läuft über `NSFileCoordinator`. Änderungen am Format brauchen eine neue Formatversion und müssen ältere Daten lesen können.

### Xcode-Projekt

- `Schreibwerk.xcodeproj`, ein Schema „Schreibwerk“. Ziele: App `Schreibwerk`, Frameworks `WerkDesign` und `SchreibwerkKern` (aus `Pakete/*/Sources`), Tests `SchreibwerkTests` (in der App gehostet), `SchreibwerkUITests`, `WerkDesignTests`, `SchreibwerkKernTests` (aus `Pakete/*/Tests`).
- Die Pakete haben zusätzlich ein `Package.swift` für die Wiederverwendung; gebaut und geprüft wird über das Projekt, damit alle Tests in einem Lauf laufen und die Abdeckung gemeinsam gemessen wird.
- Projektordner sind mit dem Dateisystem synchronisiert: Neue Dateien gehören ohne Eintrag in der Projektdatei zum Ziel ihres Ordners.
- App im Swift-5-Modus mit `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`; die Frameworks in Swift 6.
- Versionsnummern stehen in den Build-Einstellungen (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`); die Build-Nummer steigt mit jeder Version.
- `Konfiguration/Schreibwerk-Info.plist` ergänzt Schlüssel, die sich nicht über Build-Einstellungen setzen lassen.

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
- **Bedienungshilfen:** Die PencilKit-Fläche gibt Unteransichten nicht weiter; `PageCanvasView` nennt Textfelder, Bilder und Griffe selbst.

Begründungen und Einzelheiten je Version stehen in den Entwicklungsdokumentationen.

## 5. Regeln für die Arbeit

### Quelltext

- Bezeichner englisch, Kommentare deutsch.
- Jede Datei mit Kopf: Dateiname, Projekt, Autorzeile, Datum, **Zweck**, gegebenenfalls Abgrenzung, **Abhängigkeiten**. Vorlage: jede vorhandene Datei.
- Jede Funktion und jeder Initialisierer mit Beschreibung (`///`), Parameter und Rückgabe benannt. Prüfung: `python3 Werkzeuge/Doku/doku_pruefen.py` muss 0 Lücken melden.
- Keine Zugangsdaten, keine lokalen Pfade und keine Server-Interna in versionierten Dateien; solche Angaben gehören in nicht versionierte Dateien (`CLAUDE.local.md`, `Documentation/Intern/`).

### Texte der Oberfläche

- Schlüssel ist der deutsche Text. Englisch steht in `Werkzeuge/Texte/texte_en.json`; daraus erzeugt `python3 Werkzeuge/Texte/texte_erzeugen.py` die Datei `Schreibwerk/Localizable.xcstrings`. Die Katalogdatei nicht von Hand ändern.
- `python3 Werkzeuge/Texte/texte_pruefen.py` findet Texte ohne Übersetzung. In lokalisierten Texten nur einfache Einsetzungen, keine verschachtelten Anführungszeichen.

### Tests

- Jede Funktion wird von Tests abgedeckt; Zeilenabdeckung mindestens 90 %. Kernlogik entsteht testgetrieben, soweit sinnvoll.
- Einzeltests mit Swift Testing (`@Test("deutscher Titel")`); verändernde Aufrufe nicht innerhalb von `#expect`. Oberflächentests mit XCTest.
- Oberflächentests starten die App mit `-UITestStorage fresh` (eigener leerer Ordner, Stiftleiste im Ausgangszustand), auf Deutsch, das iPad im Querformat. Sie laufen auch auf dem iPhone; der Schreibtest wird dort übersprungen.
- Fenster in Tests über `Support.window(size:)` anlegen (Szene der App).
- Geprüft wird auf einem iPad- und einem iPhone-Simulator:

```
xcodebuild test -project Schreibwerk.xcodeproj -scheme Schreibwerk \
  -destination 'platform=iOS Simulator,name=<Gerät>' \
  -enableCodeCoverage YES -resultBundlePath <Ergebnis.xcresult>
xcrun xccov view --report --json <Ergebnis.xcresult> > abdeckung.json
python3 Werkzeuge/Pruefung/abdeckung.py abdeckung.json 90
```

Ein voller Lauf mit Oberflächentests dauert etwa 8 bis 9 Minuten, ohne etwa 2 bis 3. Nie zwei Läufe gleichzeitig auf demselben Simulator.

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
| Dateiformat im Einzelnen | Entwicklungsdokumentation 0.0.2 |
| Auftrag der laufenden Version | `Documentation/Schreibwerk_v0.2_Auftrag.md` |
| Beispielbilder und Vorlagen zum Auftrag | `Documentation/Intern/` (nicht versioniert) |
| Offene Aufgaben über die laufende Version hinaus | Jira-Projekt „Schreibwerk“ (`SW`) |
| Rechner, Konten, Verteilung | `CLAUDE.local.md` (nicht versioniert) |
