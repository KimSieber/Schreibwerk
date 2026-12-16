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

- **Version 0.2** (Marke `v0.2`, Build 8) ist fertig, über TestFlight verteilt und auf iPad und iPhone getestet (15.12.2026). Die Befunde aus dem Test stehen im Backlog und sind für Version 0.3 eingeplant.
- **Wichtigster Befund:** Die Übernahme von Änderungen eines anderen Geräts in die geöffnete Notiz (Schritt 0.1.1) funktioniert auf echten Geräten **nicht** – geprüft im Notizbuch mit geänderten und mit neuen Seiten über einen Cloud-Ordner; die Änderung kommt auf dem iPhone nicht an. Die Tests im Simulator belegen das Verhalten also nicht. Analyse und Behebung sind für Version 0.4 eingeplant (SW-8); in 0.3 bleibt der Abgleich unverändert.
- Umfang 0.1 „Notizen und Bibliothek“: Notizbücher mit Einband, lose Notizen, Ordner, Papierkorb; Seiteneditor mit acht Stiftarten, Stiftleiste, Farbspeicher, runder Stiftpalette, Radierer, Lasso, Lineal, Formenerkennung, Pencil-Gesten; vier Lineaturen, mehrere Formate; Textfelder, Bilder, PDF-Seiten; Suche über Titel, Handschrift, Textfelder und PDF-Text; Export als PDF.
- Umfang 0.2 „Testbefunde und Erweiterungen“: geöffnete Notiz übernimmt Änderungen anderer Geräte; Hinweis zum Cloud-Anbieter, Kontakt und Copyright in „Über Schreibwerk“, neues App-Symbol, optionale Sperre (Face ID, Touch ID, Gerätecode); Suchtreffer auf der Seite hervorgehoben; Seitenübersicht als Leiste oder Raster; Auftragsliste (Aufträge und Delegationen als Zeichen am Seitenrand, Erfassung über die Stiftpalette, Listen je Notiz); Lupenleiste (iPad).
- Marken im Repository: `v0.0.1`, `v0.0.2`, `v0.0.3`, `v0.0.5` (enthält 0.0.4), `v0.0.6`, `v0.1`, `v0.1.1` bis `v0.1.6` (Zwischenschritte von 0.2), `v0.2`, `v0.2.1`, `v0.2.2`, `v0.2.3`, `v0.2.4`, `v0.2.5`, `v0.2.6` (Zwischenschritte von 0.3).
- Letzter Prüfstand (Schritt 0.2.6): 499 Einzeltests (215 Kern, 14 Erscheinungsbild, 270 App) und 41 Oberflächentests bestanden (auf dem iPhone 5 davon übersprungen: Werkzeuge der Stiftleiste, Schreiben, Drehen, Lupe, Lupe in der Stiftleiste); Zeilenabdeckung 98,8 % (iPad-Simulator), 97,2 % (iPhone-Simulator), keine Datei unter 90 %, jede Funktion aufgerufen oder begründet ausgenommen; Dialogverzeichnis in Ordnung; Dokumentationsprüfung 0 Lücken, Textprüfung 311 von 311; Vorlagenprüfung 94 Vorlagen ohne Beanstandung; Gegenprobe zum Dateiformat gegen Version 0.2 bestanden; Archivieren (Release) ohne Warnung.
- **Nicht geprüft:** alles, was der Simulator nicht belegen kann – Schreibgefühl und Gesten mit echtem Apple Pencil (langer Druck, Schreiben in der Lupenleiste), Handschrifterkennung mit echter Schrift, Abgleich zwischen zwei Geräten über einen Cloud-Ordner, Sperre mit echtem Face ID, Prüfung beim Hochladen zu App Store Connect, englische Oberfläche am Bildschirm.
- **Bekannte Grenzen:** siehe `Documentation/Schreibwerk_Gesamtkonzept.md`, Abschnitt 7.
- **Planung:** 0.3 Testbefunde, Whiteboard, Mindmap und Zeichnen lernen; 0.4 Abgleich zwischen Geräten (SW-8); später Zeichenblatt mit Ebenen, Tagesseiten, Monats-/Wochenansicht, Ziele, Zuordnung von Aufträgen zu Wochentagen, App-Store-Veröffentlichung. Gestrichen: Lernen, Gerätekalender, Freundebuch, Spiele, eigene Mac-Version. Einzelheiten: Gesamtkonzept, Abschnitt 2.3.

**Auftrag 0.2 ist umgesetzt** (`Documentation/Schreibwerk_v0.2_Auftrag.md`). Was der Auftrag offenließ, ist entschieden und in der Entwicklungsdokumentation 0.2 unter „Entscheidungen zur Bestätigung“ festgehalten (gewählter Weg und verworfene Alternative) – diese Liste wartet auf die Durchsicht. **Der Auftrag für Version 0.3 liegt vor** (`Documentation/Schreibwerk_v0.3_Auftrag.md`): Prüfung der Testabdeckung, Befunde aus dem Test von 0.2, Whiteboard, Mindmap und Zeichnen lernen, in Zwischenschritten `0.2.1` bis `0.2.6`.

**Backlog:** Darüber hinaus stehen offene Aufgaben im Jira-Projekt „Schreibwerk“ (Schlüssel `SW`). Bei der Umsetzung wird Jira nicht gebraucht und nicht gepflegt; das Nachziehen erfolgt nach Abschluss einer Version außerhalb von Claude Code.

## 3. Architektur

Drei Schichten, Abhängigkeiten nur von oben nach unten:

| Schicht | Ort | Aufgabe | Darf abhängen von |
|---|---|---|---|
| App | `Schreibwerk/` | Ansichten, Ansichtsmodelle, Anbindung an PencilKit, PDFKit, Vision, PhotosUI | Kern, Erscheinungsbild, Systemframeworks |
| Kern | `Pakete/SchreibwerkKern/` | Datenmodell, Dateiformat, Ablage, Konflikte, Abgleich der geöffneten Notiz, Bibliotheksstand, Stiftleistenzustand, Formenerkennung, Suche mit Fundstellen, Regeln der Sperre, Aufträge (Modell, Lage der Zeichen, Listenabfrage, Auftragsliste als Seite), Lupe (Rechenwerk für Fenster, Ränder, Weiterschreiben), zuletzt gezeigte Seite je Notiz, Zählung der Fundstellen in der Notiz | nur Foundation und CoreGraphics |
| Erscheinungsbild | `Pakete/WerkDesign/` | Farben, Abstände, Rundungen, Bewegungen, schwebende Flächen, Bausteine der „…werk“-Apps | nur SwiftUI |

Der Kern kennt keine Oberfläche; Zeichnungen sind für ihn undurchsichtige Daten. `WerkDesign` enthält keine Texte und keine App-Logik und soll von anderen Apps der Familie übernommen werden können. Andere Projekte der Familie werden von hier aus nicht verändert.

### Ordner der App

| Ordner | Inhalt |
|---|---|
| `App/` | Einstieg, `AppModel` (Ablage bereit / nicht erreichbar), `AppInfo`, `LockModel` (Sperre je Gerät) |
| `Dienste/` | `StorageLocation` (Ordnerwahl, Lesezeichen), `LibraryService` (Akteur vor der Ablage), `NoteWatcher` (beobachtet den Ordner der geöffneten Notiz), `DrawingMerger`, `TextRecognizer`/`SearchIndexer`, `DeviceAuthenticator` (Face ID, Touch ID, Gerätecode), `ErrorText` |
| `Bibliothek/` | `LibraryModel`, `LibraryView` (Spalten auf dem iPad, Stapel auf dem iPhone), Seitenleiste, Raster, Karten, Formulare |
| `Editor/` | `NoteEditorModel`, `NoteEditorView`, `PageCanvasView` (PencilKit-Fläche über dem Blatt), `PageElementsView` (Textfelder, Bilder), `PageRenderer`/`PDFExporter`, `ToolboxStore`, `PenToolbar`, `PenRing`, `EditorBars`, `PageOverview`, `EditorInsertion`, `ShapeAssist`, `InkMapping`, `PDFSupport`, `SearchHighlight` (Fundstellen und Suchleiste der Notiz), `ColorChooser` (Farbe des Farbspeichers ersetzen); Aufträge: `AssignmentBoard`, `AssignmentMarksView`, `AssignmentPainter`, `AssignmentChoice`, `AssignmentWindow`, `AssignmentListView`, `AssignmentBookView`/`AssignmentBookPainter` (Auftragsliste als erste Seite); Lupenleiste: `LensStore`, `LensFrameView`, `LensStripView`, `LensPanel` |
| `Ansichten/` | Wurzelansicht, Papier, Einstellungen, „Über Schreibwerk“, `LockCover` (Sperransicht und Abdeckung) |

### Dateiformat (Version 1)

```
<Ablage>/schreibwerk.json                 Kennung und Formatversion
<Ablage>/Ordner/<UUID>.json               ein Ordner der Bibliothek
<Ablage>/Notizen/<UUID>/notiz.json        Beschreibung der Notiz, Seitenreihenfolge
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/    seite.json, zeichnung.data, text.txt, vorschau.jpg,
                                          rahmen.json (Lage der erkannten Wörter, seit 0.2)
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/Auftraege/<UUID>.json   ein Auftrag (seit 0.2)
<Ablage>/Notizen/<UUID>/Anhaenge/<Name>   Bilder und PDF-Dateien
```

Eine Datei je kleinster Einheit, damit zwei Geräte selten dieselbe Datei ändern. Papierkorb über `trashedAt`. Konfliktkopien des Cloud-Anbieters werden am Dateinamen erkannt und zusammengeführt (Zeichnungen strichweise, Beschreibungen nach jüngerem Stand). Jeder Dateizugriff läuft über `NSFileCoordinator`. Änderungen am Format brauchen eine neue Formatversion und müssen ältere Daten lesen können. Neues kommt nach Möglichkeit als zusätzliche Datei hinzu (so `rahmen.json` und `Auftraege/` in 0.2, Formatversion weiter 1): Eine ältere App übergeht solche Dateien und beschädigt nichts.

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
- Geprüft wird auf einem iPad- und einem iPhone-Simulator:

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
| Dateiformat im Einzelnen | Entwicklungsdokumentation 0.0.2; Ergänzungen (`rahmen.json`, `Auftraege/`) in 0.2 |
| Auftrag der laufenden Version | `Documentation/Schreibwerk_v0.3_Auftrag.md` |
| Auftrag der zuletzt umgesetzten Version | `Documentation/Schreibwerk_v0.2_Auftrag.md` |
| Offene Entscheidungen und Prüfliste für echte Geräte | Entwicklungsdokumentation 0.2, letzte Abschnitte |
| Beispielbilder und Vorlagen zum Auftrag | `Documentation/Intern/` (nicht versioniert) |
| Offene Aufgaben über die laufende Version hinaus | Jira-Projekt „Schreibwerk“ (`SW`) |
| Rechner, Konten, Verteilung | `CLAUDE.local.md` (nicht versioniert) |
