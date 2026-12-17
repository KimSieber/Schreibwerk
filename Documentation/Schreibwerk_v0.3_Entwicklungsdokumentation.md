# Schreibwerk v0.3 – Entwicklungsdokumentation

Stand: 16.12.2026. Version 0.3 „Testbefunde, Whiteboard, Mindmap und Zeichnen lernen“ ist in Zwischenschritten entstanden; jeder Schritt wurde auf iPad- und iPhone-Simulator geprüft und markiert.

**Fertig und markiert:** alle Schritte des Auftrags – `v0.2.1` bis `v0.2.6` und der Abschluss `v0.3` (Version 0.3, Build 9) und der Nachtrag `v0.3.1` (Version 0.3, Build 10). Abnahmestand ist die Marke `v0.3.1`.
**Getestet:** Build 9 (Marke `v0.3`) über TestFlight verteilt und auf iPad und iPhone getestet (16.12.2026); Build 10 (Marke `v0.3.1`) ist nicht hochgeladen. Was im Test nicht bestand, steht im Abschnitt „Test auf echten Geräten (16.12.2026)“ am Ende und ist für Version 0.4 eingeplant.
**Noch offen:** nichts aus dem Auftrag. Die „Entscheidungen zur Bestätigung“ sind durchgesehen und bestätigt (16.12.2026); was sich daran für 0.4 ändert, steht im Abschnitt zum Test. Der Abgleich zwischen Geräten ist auf echten Geräten weiter nicht funktionsfähig (SW-8, geplant für 0.4) und gilt auch für Whiteboard, Mindmap und Übungsstand als ungeprüft.

Das Dokument endet mit den Entscheidungen, die der Auftrag offenließ und die auf Bestätigung warten, den bekannten Grenzen, der Prüfliste für echte Geräte und den Befunden aus dem Test.

## Zwischenschritte

| Marke | Inhalt | Auftrag | Stand |
|---|---|---|---|
| `v0.2.1` | Prüfung der Testabdeckung: Abdeckung je Datei und je Funktion, Dialogverzeichnis | 2 | fertig, markiert |
| `v0.2.2` | Fehler: Seite löschen in der Übersicht, Papier der Miniaturen, Vorschauen auf dem iPhone | 3.1–3.3 | fertig, markiert |
| `v0.2.3` | Kleine Erweiterungen: Stiftpalette, Auftragsliste als erste Seite, Lupe in der Stiftleiste, Farben der Textfelder, Suche in der Notiz, zuletzt gezeigte Seite | 3.4–3.9 | fertig, markiert |
| `v0.2.4` | Whiteboard | 4 | fertig, markiert |
| `v0.2.5` | Mindmap | 5 | fertig, markiert |
| `v0.2.6` | Zeichnen lernen | 6 | fertig, markiert |
| `v0.3` | Abschluss: Versionsnummer, Gesamtprüfung, Dokumentation | 7 | fertig, markiert |
| `v0.3.1` | Nachtrag: Textfelder und Farbauswahl auf kleineren iPads (Befund aus einem Testlauf auf dem iPad Air 11") | – | fertig, markiert |

## Schritt 0.2.1 – Prüfung der Testabdeckung

### Ausgangslage

Version 0.2 meldete 97,1 % Zeilenabdeckung und 11 bestandene Oberflächentests. Die Prüfung sah aber nur die Summe: Eine einzelne Datei durfte unter der Schwelle liegen, eine Funktion durfte ganz ohne Aufruf bleiben, und ob ein Dialog je geöffnet und jedes seiner Bedienelemente je bedient wurde, prüfte niemand. Der erste Lauf mit der verschärften Prüfung zeigte auf dem Stand von 0.2: zwei Dateien unter 90 %, 95 Funktionen ohne Aufruf (die meisten davon Aktionen von Knöpfen in Menüs, Rückfragen und Hinweisen) und 34 Dialogstellen, von denen die Oberflächentests nur einen Teil öffneten.

### Abdeckungsprüfung

`Werkzeuge/Pruefung/abdeckung.py` scheitert jetzt in vier Fällen:

1. Ein Lauf liegt insgesamt unter der Schwelle (90 %).
2. Eine einzelne Datei liegt unter der Schwelle.
3. Eine Funktion hat keinen Aufruf.
4. Eine Ausnahme hat keine Begründung oder wird nicht mehr gebraucht.

Bewertet werden beide Simulatoren zusammen. Das Werkzeug bekommt je Lauf den Bericht von `xccov` (Funktionen mit der Zahl ihrer Ausführungen) und die Zeilendaten (`xccov view --archive --json`). Eine Funktion gilt als aufgerufen, wenn sie in einem der Läufe lief; eine Zeile gilt als abgedeckt, wenn sie in einem der Läufe ausgeführt wurde. So wird, was nur auf einem Gerät läuft – Lupenleiste und Stifteingabe auf dem iPad, die Auswahl „Auftrag oder Delegation“ als Blatt auf dem iPhone –, über beide Läufe zusammen bewertet und nicht doppelt verlangt.

Ausnahmen stehen einzeln mit Begründung in `Werkzeuge/Pruefung/abdeckung_ausnahmen.json`, getrennt nach Funktionen und Dateien. Die Liste enthält zwei Einträge: die beiden Rückrufe des Systems für Gesten am Apple Pencil (`pencilInteraction(_:didReceiveTap:)`, `…didReceiveSqueeze:`), deren Werte sich in Tests nicht anlegen lassen. Beide stehen in der Prüfliste für echte Geräte.

Der Bericht von `xccov` führt neben Funktionen zwei weitere Arten von Einträgen mit einer Zahl der Ausführungen: den rechten Teil eines Ausdrucks wie `a ?? b` („implicit closure“) und den Vorgabewert einer gespeicherten Eigenschaft („variable initialization expression“). Beides sind keine Funktionen. Sie werden gezählt und mit `--liste` genannt, lassen die Prüfung aber nicht scheitern (siehe Entscheidungen).

### Lücken im Quelltext von 0.2 geschlossen

| Lücke | Weg |
|---|---|
| Aktionen in Menüs, Rückfragen, Hinweisen, Formularen | Oberflächentests des Dialogverzeichnisses (unten) |
| `SystemAuthenticator.authenticate` (Face ID, Gerätecode) | Der Zugang zum System (`LAContext`) kommt aus einer Fabrik; ein Test gibt einen Zugang mit vorgegebenen Antworten vor und prüft Erfolg, Fehlschlag, Abbruch und fehlenden Gerätecode. Damit liegt auch die Datei über der Schwelle |
| „Ordner nicht erreichbar“ mit „Erneut versuchen“, „Anderen Ordner wählen …“, „In der App speichern“ | Oberflächentest: Ordner wählen, App beenden, Ordner von außen löschen, App ohne Testablage starten |
| Abdeckung der gesperrten App: Eingabe geht an das Fenster der App zurück | `LockCoverController.update` merkt sich vor dem Ausblenden, ob das Abdeckfenster die Eingabe hatte – das System nimmt sie einem ausgeblendeten Fenster sofort, die Rückgabe an das Fenster der App lief deshalb nie |
| Umrechnung erkannter Wörter der Handschrift auf die Seite | Eigene Funktion `SearchIndexer.handwritingLines`, mit vorgegebenen Zeilen getestet (bisher nur erreichbar, wenn die Texterkennung im Simulator Handschrift las) |
| Zusammenführen mit doppelt geführten Strichen oder Elementen | Tests mit doppeltem Strich (`DrawingMerger.merge`) und doppelter Kennung (`ConflictMerge.pages`) |
| Laden der Bibliothek mit Konfliktkopie einer Handschrift | Test: Konfliktkopie wird beim Laden strichweise zusammengeführt |
| Fehler beim Schreiben eines Auftrags erreicht den Editor | Test |
| Zwei Zeichen von Aufträgen in Reichweite eines Tipps; Textstelle über mehrere Zeilen; Seitenanzeige öffnet die Übersicht; rechter Rand der Lupe | Tests |
| Wechsel der App in den Hintergrund und zurück bei geöffneter Notiz (Speichern, Beobachtung der Ablage anhalten und fortsetzen) | Oberflächentest `testTypedTextSurvives`: Home-Taste, Blick in die Testablage, Rückkehr, danach eine Änderung „eines anderen Geräts“ |
| Neuladen der Bibliothek durch Ziehen; Wischaktionen eines Ordners in der Seitenleiste | Oberflächentest `testRefreshAndFolderSwipe` |
| Übernahme eines Bilds aus der Bildauswahl | Das Laden steht als eigene Funktion in `EditorInsertion` und ist getestet; die Ansicht ruft sie über eine benannte Funktion auf, die als einzige ausgenommen ist (Ausnahme mit Begründung, Prüfliste Nr. 3) |

### Fehler, die die neuen Tests aufgedeckt haben

**iPhone: Nach der Ordnerwahl schlossen sich die Einstellungen, die Meldung „Ablage“ erschien nie.** Beim Wechsel des Ablageordners öffnet die App eine neue Bibliothek. Deren Bereich stand auf „Alle Notizen“; auf dem iPhone, das in der Seitenleiste keinen Bereich gewählt hat, wechselte die Ansicht dadurch von der Seitenleiste zur Notizliste und schloss dabei das Blatt der Einstellungen – samt der Meldung, ob die Notizen kopiert wurden. Jetzt gehen Bereich und Sortierung auf die neu geöffnete Bibliothek über (`LibraryModel.adoptViewState`); die Einstellungen bleiben offen und die Meldung erscheint. Belegt durch einen Einzeltest (Bereich und Sortierung bleiben über den Ordnerwechsel stehen) und den Oberflächentest der Einstellungen auf dem iPhone. Nebenwirkung auf dem iPad: Wer in einem Ordner der Bibliothek steht und die Ablage wechselt, bleibt in diesem Ordner, sofern es ihn in der neuen Ablage gibt.

**Getippter Text ging verloren, wenn die App während der Eingabe in den Hintergrund wechselte.** Was in ein Textfeld getippt wird, kannte bis zum Ende der Eingabe nur die Ansicht des Textfelds; das Modell der Notiz erfuhr davon erst, wenn die Eingabe endete. Beim Wechsel in den Hintergrund speicherte der Editor deshalb den Stand ohne den getippten Text – beendete das System die App danach, war der Text weg. Der Test für den Hintergrundwechsel (eine der Lücken der Abdeckungsprüfung) zeigte das auf beiden Geräten. Jetzt holt das Modell vor jedem sofortigen Speichern, was die Oberfläche noch nicht gemeldet hat (`NoteEditorModel.commitPendingInput`, `PageElementsView.commitTyping`); die Eingabe läuft dabei weiter. Derselbe Weg greift beim Blättern und beim Verlassen der Notiz während der Eingabe. Beim Blättern endet die Eingabe mit der verlassenen Seite (`PageElementsView.leavePage`): Vorher blieb das Textfeld in Arbeit stehen und wäre mit dem Ende der Eingabe auf die neue Seite gewandert. Belegt durch Einzeltests (Melden ohne Ende der Eingabe, leeres Textfeld, Verlassen der Seite, Aufruf vor dem Speichern) und den Oberflächentest `testTypedTextSurvives` (Hintergrund, Blättern, Verlassen – jeweils mit Blick in die Testablage).

### Dialogverzeichnis

`Werkzeuge/Pruefung/dialoge.json` führt jeden Dialog der App: Blätter, Hinweise, Rückfragen, Popover, Kontextmenüs, Menüs, Datei- und Bildauswahl, das Teilen-Blatt, die Farbwahl des Systems, die runde Stiftpalette, die Auswahl „Auftrag oder Delegation“ und das Fenster der Aufträge. Je Eintrag: Kennung, Art, Datei, Auslöser, alle Bedienelemente mit ihrer Wirkung und der Oberflächentest, der sie belegt.

Im Quelltext trägt jede Dialogstelle eine Zeile `// Dialog: <Kennung>` (mehrere Kennungen, wenn dieselbe Stelle mehrere Dialoge trägt – etwa ein Menü, das je nach Zustand andere Einträge zeigt).

`Werkzeuge/Pruefung/dialoge_pruefen.py` sucht die Dialogstellen selbst – an den Aufrufen von SwiftUI und UIKit (`.sheet`, `.fullScreenCover`, `.alert`, `.confirmationDialog`, `.popover`, `.contextMenu`, `Menu`, `.fileImporter`, `.fileExporter`, `PhotosPicker`, `ColorPicker`, `ShareLink`, `UIActivityViewController` und weiteren) und an den Namen der eigenen Dialoge (`eigeneDialoge` im Verzeichnis) – und vergleicht sie mit dem Verzeichnis. Es scheitert bei

- einer Dialogstelle ohne Kennung oder mit einer Kennung, die das Verzeichnis nicht kennt,
- einem Eintrag, zu dem es in der genannten Datei keine Stelle gibt,
- einem Eintrag ohne Art, Auslöser oder Bedienelemente,
- einem Bedienelement ohne Test, mit einem Test, den es nicht gibt, oder mit einem Test, in dem die Kennung des Bedienelements nicht vorkommt (auch nicht in den Hilfsfunktionen, die er aufruft),
- einer Ausnahme ohne Begründung.

Belegt heißt: Der Dialog wird in einem Oberflächentest geöffnet, jedes Bedienelement mindestens einmal bedient und seine Wirkung geprüft – auch „Abbrechen“ und das Schließen ohne Eingabe (Tipp daneben, Wegwischen). Die Tests stehen in `LibraryDialogTests.swift` und `EditorDialogTests.swift` und ergänzen die bisherigen elf.

Drei Bedienelemente kann der Simulator nicht bedienen; sie stehen als Ausnahme mit Begründung im Verzeichnis und in der Prüfliste:

- „Bild wählen“ in der Bildauswahl des Systems: Das Raster der Fotos läuft in einem eigenen Prozess und ist für Oberflächentests nicht zugänglich. Belegt sind Öffnen und Abbrechen; das Einfügen eines Bilds belegt der Weg über „Bild aus Dateien“.
- Die übrigen Ziele des Teilen-Blatts (Mail, Nachrichten, Sichern in Dateien …): Sie gehören dem System und hängen von den Apps des Geräts ab. Belegt sind Öffnen, Schließen und „Kopieren“.
- „Lupe“ im Menü „Mehr“ bei schmaler Darstellung auf dem iPad (geteilte Ansicht): Der Simulator lässt sich aus einem Test nicht in die geteilte Ansicht bringen. Belegt ist der Knopf in der Leiste.

### Hilfen der Oberflächentests

- **Die Testablage von außen ändern.** Die Tests laufen im Simulator auf demselben Rechner wie die App und finden deren Testordner im Dateisystem. So lässt sich nachstellen, was sonst ein zweites Gerät täte: eine Notiz in den Papierkorb legen, ihren Ordner löschen, eine Seite entfernen. Dieselbe Hilfe liest geschriebene Dateien, um Wirkungen zu prüfen (Lineatur und Format einer Seite).
- **Dateien für die Dateiauswahl.** Die Tests legen Bild, PDF und Zielordner im lokalen Speicher der Dateien-App des Simulators ab und wählen sie in der Dateiauswahl des Systems.
- **`-UITestStorage fresh` vergisst auch den gewählten Ordner**, damit jeder Test ohne Ordnerwahl beginnt.
- **Hänger des Wartens.** Gelegentlich meldet die App im Simulator nach einer Texteingabe keine Ruhe mehr; XCUITest wartet dann vor jedem Schritt 60 Sekunden. `IdleWait` erkennt das am ersten überlangen Warten und setzt für den Rest des Tests eine kurze feste Pause.
- **„Abbrechen“ der Dateiauswahl auf dem iPhone.** Öffnet sich die Dateiauswahl des Systems in einem Unterordner (sie merkt sich den zuletzt gezeigten), steht „Abbrechen“ auf dem iPhone im Menü „Mehr“ ihrer Leiste. Die Testhilfe öffnet dann erst dieses Menü.
- **Wischaktionen.** Die Tests ziehen die Zeile nur ein Stück nach links und halten kurz, damit die Aktionen stehen bleiben; ein voller Wisch löste gleich die erste Aktion aus.
- **Gewählte Farbe erkennbar.** Farbpunkte der Stiftleiste und der Stiftpalette tragen für Bedienungshilfen das Merkmal „ausgewählt“; das nützt VoiceOver und macht die Wahl prüfbar.

### Prüflauf in einem Schritt

`Werkzeuge/Pruefung/pruefen.sh "<iPad-Simulator>" "<iPhone-Simulator>"` führt Dialogverzeichnis, Dokumentations- und Textprüfung, die Tests auf beiden Simulatoren und die Abdeckungsprüfung über beide Läufe aus und meldet am Ende „bestanden“ oder „nicht bestanden“. Beide neuen Prüfungen sind in `CLAUDE.md`, Abschnitt 5, beschrieben.

### Tests

Prüfstand des Schritts (Prüflauf in einem Schritt, iPad Pro 13" und iPhone 18 Pro, iOS 27.2):

- 299 Einzeltests (121 Kern, 12 Erscheinungsbild, 166 App) auf beiden Simulatoren bestanden.
- 25 Oberflächentests: auf dem iPad alle bestanden; auf dem iPhone 21 bestanden, 4 übersprungen (Werkzeuge der Stiftleiste, Schreiben, Drehen, Lupe – sie brauchen Stift oder Stiftleiste).
- Zeilenabdeckung 98,8 % (iPad), 96,0 % (iPhone); keine Datei unter 90 %. 1834 Funktionen geprüft, 4 ohne Aufruf, alle 4 als begründete Ausnahme (Doppeltippen und Drücken des Apple Pencil, Übernahme aus der Bildauswahl).
- Dialogverzeichnis in Ordnung (39 Dialoge, 153 Bedienelemente, 3 Ausnahmen); Dokumentationsprüfung 0 Lücken (1217 Funktionen); Textprüfung 225 von 225; Archiv (Release) und Bau ohne Warnung.

Ein erster voller Lauf war nicht bestanden: ein Oberflächentest auf dem iPhone („Abbrechen“ der Dateiauswahl, siehe Hilfen) und zehn Funktionen ohne Aufruf. Die Lücken sind oben unter „Lücken im Quelltext von 0.2 geschlossen“ und „Fehler, die die neuen Tests aufgedeckt haben“ beschrieben.

## Schritt 0.2.2 – Fehler aus dem Test von 0.2

Drei Befunde aus dem Test auf echten Geräten, alle in der Seitenübersicht. Zu jedem entstand zuerst ein Test, der den Fehler zeigt; die Gegenprobe auf dem Stand von 0.2.1 steht unter „Tests“.

### Seite löschen: Rückfrage und Hervorhebung an der richtigen Seite (SW-24)

**Ursache.** Die Rückfrage hing an der ganzen Übersicht, nicht an einer Miniatur. Das System richtete sie deshalb an der Übersicht aus, und hervorgehoben war weiter nur die gezeigte Seite. Gelöscht wurde die richtige Seite – erkennen konnte man das nicht.

**Behebung.**

- Die Rückfrage hängt an der Miniatur der Seite, die gelöscht wird; auf dem iPad zeigt ihr Pfeil auf diese Miniatur.
- Ihr Titel nennt die Seite: „Seite 3 löschen?“.
- Solange die Rückfrage offen ist, ist die betroffene Miniatur rot hinterlegt und umrandet. Die Hervorhebung der gezeigten Seite (Rahmen in der Akzentfarbe) bleibt daneben stehen – beide Angaben sind richtig und unterscheidbar. Für Bedienungshilfen trägt die Miniatur solange den Wert „Zum Löschen markiert“.

**Übrige Einträge des Kontextmenüs.** Duplizieren, „Nach vorn“, „Nach hinten“ und Löschen wirkten schon in 0.2 auf die Seite des Menüs. Bei „Neue Seite dahinter“ stand die neue Seite an der richtigen Stelle, bekam aber das Papier der *gezeigten* Seite statt der Seite, hinter der sie eingefügt wurde. Jetzt bekommt sie das Papier der Seite davor (`NoteEditorModel.addPage(after:)`).

### Miniatur und Blatt zeigen dasselbe Papier (SW-26)

**Ursache.** Das Blatt im Editor und das gezeichnete Vorschaubild nahmen das Papier aus der Beschreibung der Seite. Die Miniatur zeigte aber, solange kein Vorschaubild vorlag, das Papier der *Notiz*. Ein Vorschaubild entstand in 0.2 nur, wenn die Seite auf diesem Gerät geändert und danach verlassen wurde. Eine neu angelegte, noch leere Seite hatte also keines – und weil eine neue Seite das Papier ihrer Vorgängerin übernimmt, zeigte die Miniatur etwa Linien (Papier der Notiz), das Blatt aber Karos (Papier der Seite). Dazu kam: Nach einem Wechsel des Papiers blieb das alte Vorschaubild stehen, bis man die Seite verließ.

**Behebung.**

- **Eine Quelle:** Ohne Vorschaubild zeigt die Miniatur das Papier und die Größe der Seite selbst (`PagePreview.loadSheet`), auf PDF-Seiten ein blankes Blatt. Das Papier der Notiz dient nur noch für den Augenblick, bis die Beschreibung der Seite gelesen ist.
- **Papierwechsel:** `setPaper` zeichnet das Vorschaubild sofort neu, nicht erst beim Verlassen der Seite.
- **Veraltete Vorschaubilder** werden nach der folgenden Regel erkannt und neu gezeichnet – auch solche, die vor dieser Version entstanden sind.

### Vorschaubilder entstehen auf jedem Gerät selbst (SW-27)

**Ursache.** Vorschaubilder entstanden nur beim Speichern einer geänderten Seite. Ein Gerät, das eine Seite nur ansieht, zeichnete nie eines. Das iPhone hat keine Stifteingabe und ändert Seiten deshalb selten; es war darauf angewiesen, dass das Vorschaubild vom iPad über den Cloud-Ordner ankommt. Kam die Handschrift an, das Vorschaubild aber nicht oder ein älteres, blieb die Miniatur leer.

**Regel (Kern, `PreviewState`).** Ein Vorschaubild muss neu gezeichnet werden, wenn es fehlt oder älter ist als eine der Dateien, die es zeigt: Beschreibung der Seite (`seite.json`), Handschrift (`zeichnung.data`), Aufträge (`Auftraege/<UUID>.json`). Verglichen werden die Änderungszeitpunkte der Dateien, so wie sie auf dem Gerät liegen. Erkannter Text, Rahmen der Wörter und Konfliktkopien zählen nicht.

Damit zwei Geräte sich nicht gegenseitig zum Neuzeichnen bringen, ist ein geschriebenes Vorschaubild nie älter als die Seite: Liegt deren Änderungszeitpunkt in der Zukunft (vorgehende Uhr des anderen Geräts), setzt `LibraryStore.savePreview` den Zeitpunkt des Vorschaubilds knapp dahinter. Ein zweiter Lauf zeichnet dann nichts mehr.

**Nachzeichnen (App, `PreviewRefresher`).** Zeichnet die betroffenen Seiten aus dem gespeicherten Stand – Beschreibung, Handschrift, Bilder, PDF-Hintergrund, Aufträge – mit demselben `PageRenderer`, der auch das Vorschaubild beim Speichern und den PDF-Export zeichnet. Das Laden dieser Eingaben lag bisher im Modell des Editors; es ist in den `PreviewRefresher` gewandert und wird von Export und Nachzeichnen gemeinsam benutzt. Ausgelöst wird:

- beim Einblenden der Seitenübersicht und bei jeder Änderung der Seitenfolge, für alle Seiten der Notiz (`NoteEditorModel.refreshPreviews`). Die gezeigte Seite wird übergangen, solange sie ungespeicherte Änderungen trägt; ihr Vorschaubild entsteht beim Speichern;
- in der Bibliothek zusammen mit der Texterkennung, für die erste Seite jeder losen Notiz – das ist das Bild ihrer Karte. Notizbücher zeigen dort den Einband.

Beides gilt für iPad und iPhone gleich. Der Abgleich der geöffneten Notiz ist nicht berührt: Vorschaubilder waren schon bisher abgeleitete Dateien, die der Editor beim Vergleich der Stände nur zum Neuladen der Miniaturen heranzieht.

### Dateiformat

Unverändert. `vorschau.jpg` behält Namen, Ort und Bedeutung; neu ist nur, wann die Datei geschrieben wird. Eine ältere App liest die Vorschaubilder wie bisher.

### Tests

- **Erst der Test, dann die Behebung – Gegenprobe:** Die beiden Oberflächentests des Schritts liefen gegen den Stand von 0.2.1 und scheiterten dort auf iPad und iPhone: `testOverviewActsOnChosenPage` an „Die Rückfrage nennt die Seite, die gelöscht wird“ (SW-24), `testMissingPreviewsAreDrawn` an „Jede Seite bekommt ihr Vorschaubild, auch wenn sie nie geändert wurde“ (SW-27). Der Test zu SW-26 ist ein Einzeltest der neuen Funktion `PagePreview.loadSheet` (Miniatur ohne Vorschaubild zeigt Papier und Größe der Seite, nach Papierwechsel das neue Papier, auf PDF-Seiten ein blankes Blatt); er lässt sich gegen den alten Stand nicht übersetzen.
- **Kern:** `PreviewStateTests` – Regel für veraltete Vorschaubilder (fehlt, älter als Beschreibung, Handschrift oder Auftrag; Text und Rahmen zählen nicht), Zeitpunkt des Vorschaubilds nie vor dem der Seite.
- **App:** `PreviewTests` – Nachzeichnen aus dem gespeicherten Stand, nur was fehlt, gezeigte Seite mit ungespeicherten Änderungen bleibt dem Speichern überlassen, Bibliothek zeichnet die erste Seite loser Notizen, Papier der Miniatur; Tests der Übersicht für Rückfrage und Markierung an der betroffenen Seite sowie „Neue Seite dahinter“ mit dem Papier der Seite davor.
- **Oberfläche:** `testOverviewActsOnChosenPage` (gezeigt wird Seite 3, bedient wird Seite 1: Rückfrage, Markierung, Löschen, danach die übrigen Einträge des Kontextmenüs), `testMissingPreviewsAreDrawn` (Notizbuch mit drei Seiten, das Vorschaubild der mittleren fehlt und entsteht beim Öffnen neu, die anderen bleiben unberührt).
- **Fehler, den die neuen Tests aufgedeckt haben:** Auf dem iPad steht die Seitenübersicht beim Öffnen einer Notiz sofort; das Nachzeichnen wurde ausgelöst, bevor die Notiz geladen war, und geschah dann nicht. Der Auslöser hängt jetzt an Seitenfolge und Bereitschaft der Notiz (`PageOverview.PreviewTrigger`).

Prüfstand des Schritts (Prüflauf in einem Schritt, iPad Pro 13" und iPhone 18 Pro, iOS 27.2):

- 309 Einzeltests (124 Kern, 12 Erscheinungsbild, 173 App) auf beiden Simulatoren bestanden.
- 27 Oberflächentests: auf dem iPad alle bestanden; auf dem iPhone 23 bestanden, 4 übersprungen (Werkzeuge der Stiftleiste, Schreiben, Drehen, Lupe – sie brauchen Stift oder Stiftleiste).
- Zeilenabdeckung 98,8 % (iPad), 96,0 % (iPhone); keine Datei unter 90 %. 1854 Funktionen geprüft, 4 ohne Aufruf, alle 4 als begründete Ausnahme (unverändert).
- Dialogverzeichnis in Ordnung (39 Dialoge, 153 Bedienelemente, 3 Ausnahmen); Dokumentationsprüfung 0 Lücken (1248 Funktionen); Textprüfung 226 von 226; Archiv (Release) und Bau ohne Warnung.

## Schritt 0.2.3 – Kleine Erweiterungen

Sechs Erweiterungen aus dem Test von 0.2 (Auftrag 3.4 bis 3.9). Das Dateiformat bleibt unverändert: Nichts davon legt neue Dateien in der Ablage an; was sich ein Gerät merkt, steht in den Einstellungen des Geräts.

### Runde Stiftpalette in neuer Gestalt (3.4)

Die Palette schwebt über dem Blatt: durchscheinende Fläche mit feiner Lichtkante und zwei Schatten (ein weicher, weiter und ein kurzer, dichter), eine eigene Spur für die Stifte, in der Mitte eine angehobene Nabe mit „Rückgängig“ und „Wiederholen“. Sie erscheint mit einer kurzen, federnden Bewegung aus der Stelle des Drucks; mit „Bewegung reduzieren“ blendet sie nur ein. Der Hintergrund wird nur noch leicht abgedunkelt, das Blatt bleibt lesbar.

- **Anordnung:** unverändert – Stifte im inneren Ring, Farben außen, Strichstärke als Regler darunter, „Auftrag“ und „Delegation“ darüber. Die Anordnung des Vorbilds ist nicht übernommen.
- **Bausteine in `WerkDesign`:** `WerkElevation` (zwei Höhen mit je zwei Schatten), `WerkFloatingBackground` und `werkFloating(in:elevation:)` (schwebende Fläche in beliebigem Umriss), `werkPop(isShown:)` mit `WerkAnimation.pop`. Sie enthalten keine Texte und keine App-Logik; auch die Einträge „Auftrag“/„Delegation“ und der Regler nutzen sie.
- **Tippflächen:** Jeder Stift, jede Farbe und beide Knöpfe der Nabe haben mindestens 44 × 44 Punkt (bisher 34 bis 40). Der gewählte Stift und die gewählte Farbe sind größer gezeichnet und tragen für Bedienungshilfen weiter das Merkmal „ausgewählt“.
- **Hell und dunkel:** geprüft über Bildschirmfotos des Oberflächentests in beiden Darstellungen. Die Stifte liegen auf kleinen Scheiben in der Farbe des Blatts – in der dunklen Darstellung wären dunkle Tinten auf der dunklen Fläche sonst nicht zu erkennen.

### Auftragsliste als erste Seite des Notizbuchs (3.5)

Ein Notizbuch beginnt mit der Auftragsliste. Sie wird aus den Aufträgen aller Seiten erzeugt und nirgends gespeichert; sie zählt nicht mit („1 / 12“ ist weiter die erste echte Seite) und lässt sich nicht beschreiben, verschieben, duplizieren oder löschen. Lose Notizen haben keine.

- **Inhalt (Kern, `AssignmentBook`):** Abschnitte „Aufträge“ und „Delegationen“. Je Zeile Zeichen, Datum, Seitenzahl und Notiz (bei Delegationen der Empfänger davor). Offene zuerst, nach Datum; ohne Datum in Seitenreihenfolge. Erledigte darunter, blasser, mit Vermerk. Überfällige rot. Ohne Aufträge steht ein Hinweis. Reicht ein Blatt nicht, folgen weitere Listenseiten; ein Abschnittstitel steht nie als letzte Zeile allein.
- **Aussehen (App, `AssignmentBookPainter`):** Schreibschrift auf dem Papier des Notizbuchs, die Zeilen auf der Lineatur (`AssignmentBookLayout` richtet sie am Linienabstand aus, zwei Schreibzeilen je Eintrag), die Zeichen wie am Seitenrand (`AssignmentPainter`). Derselbe Zeichner dient dem Blatt im Editor, der Miniatur und dem PDF.
- **Bedienung:** Tipp auf die Zeile blättert zur Seite und hebt das Zeichen hervor; Tipp auf das Zeichen öffnet das Fenster des Auftrags. Das Blatt lässt sich verschieben und mit zwei Fingern vergrößern. Stiftleiste, Einfügen, Rückgängig, Lupe, Lineatur und Format ruhen, solange die Liste zu sehen ist.
- **Seitenleiste:** zwei neue Knöpfe – „Zur Auftragsliste“ (bei losen Notizen „Erste Seite“) und „Letzte Seite“. „Vorige Seite“ führt von Seite 1 zur Liste, von dort blättern die Pfeile durch die Listenseiten. Die Anzeige zeigt auf der Liste „Aufträge“, bei mehreren Listenseiten mit Zähler. „Neue Seite“ legt von der Liste aus die neue Seite vorn an.
- **Seitenübersicht:** Die Liste ist die erste Miniatur, mit Symbol und Beschriftung „Aufträge“ gekennzeichnet, ohne Kontextmenü und nicht ziehbar.
- **Export:** Die Liste steht im PDF als erstes Blatt (alle Listenseiten). Abschalten lässt sich das im Menü „Mehr“ über „Auftragsliste im PDF“; die Wahl bleibt je Gerät stehen.
- **Die bisherige Liste bleibt** (Blatt „Aufträge“ mit Filtern und Sortierung, auch aus der Bibliothek).
- **iPhone:** alles gleich; Aufträge lassen sich dort wie bisher über den langen Druck erfassen.

### Lupe in der Stiftleiste (3.6)

Der Knopf der Lupe steht nicht mehr in der oberen Leiste, sondern in der Stiftleiste vor der Stiftpalette (nur iPad) und ist hervorgehoben, solange die Lupe an ist. Das Symbol ist ein Buchstabe unter der Lupe (`character.magnify`) – deutlich anders als die Lupe der Suche. Hat die Stiftleiste nicht genug Platz, um alle Knöpfe ohne Verschieben zu zeigen (`PenToolbar.hasRoomForLens`), steht die Lupe stattdessen als Schalter im Menü „Mehr“.

### Farben der Textfelder aus dem Farbspeicher (3.7)

Die Leiste eines Textfelds zeigt den Farbspeicher der Stifte statt einer festen Farbreihe. Ein langer Druck auf eine Farbe – in der Leiste des Textfelds oder im Fenster eines Stifts – öffnet die Farbauswahl des Systems und ersetzt diesen Platz (`ToolboxState.replaceColor`); das gewählte Textfeld oder der gewählte Stift bekommt die neue Farbe. Steht die gewählte Farbe schon im Farbspeicher, entsteht kein zweiter Eintrag. Der Farbspeicher gilt je Gerät.

Farben vorhandener Textfelder bleiben, wie sie gespeichert sind. Steht die Farbe eines Textfelds nicht (mehr) im Farbspeicher, zeigt die Leiste sie zusätzlich vorn als gewählte Farbe.

### Suche in der geöffneten Notiz (3.8)

Suchknopf in der oberen Leiste des Editors, in schmaler Darstellung (iPhone) im Menü „Mehr“. Die vorhandene Trefferleiste hat ein Suchfeld bekommen; gesucht wird nur in dieser Notiz mit den Regeln der Bibliothek (Handschrift, Textfelder, PDF-Text, Aufträge; alle Suchwörter müssen in der Notiz vorkommen).

- **Zählung (Kern):** `LibraryStore.searchCounts` zählt die Fundstellen je Seite, `SearchWalk` rechnet laufende Nummer und nächsten Halt über alle Seiten, im Kreis. Der Zähler zeigt „Treffer 2 von 5“, auf einer Seite ohne Fundstelle „5 Treffer“, sonst „Keine Treffer“.
- **Wechsel:** Die Pfeile gehen zur nächsten oder vorigen Fundstelle und blättern, wenn sie auf einer anderen Seite liegt. Die Eingabetaste zeigt die erste Fundstelle ab der gezeigten Seite. Beim Tippen wird nicht geblättert.
- **Markierung:** Auf jeder Seite sind alle Fundstellen markiert, die aktuelle kräftiger. Seiten, deren Handschrift noch nicht erkannt ist oder deren Wortlage fehlt, werden nach dem Öffnen der Suche nacherkannt; die Zählung folgt.
- **Schließen:** über „Suche schließen“, den Suchknopf oder einen Tipp auf das Blatt. Danach sind Suchwort und Markierungen weg.
- Wird die Notiz aus einem Suchtreffer der Bibliothek geöffnet, steht deren Suchwort im Feld; solange es nicht geändert wird, gilt die Regel der Bibliothek (der Titel zählt mit).

### Zuletzt gezeigte Seite (3.9)

Beim Öffnen erscheint die Seite, die auf diesem Gerät zuletzt zu sehen war. Gemerkt wird je Notiz in den Einstellungen des Geräts (Kern: `PageMemory`, `RememberedPage`), nicht in der Ablage: Kennung und Position der Seite, oder „Auftragsliste“.

- Gibt es die Seite nicht mehr, erscheint die nächstgelegene (die Seite, die jetzt an der gemerkten Position steht, sonst die letzte).
- Ohne gemerkte Seite erscheint die letzte Seite.
- Ein Aufruf mit Ziel geht vor: Suchtreffer, Eintrag der Auftragsliste.
- Einträge gelöschter Notizen räumt die Bibliothek beim Laden auf und beim endgültigen Löschen sofort. Notizen im Papierkorb behalten ihren Eintrag. Lässt sich ein Teil der Ablage gerade nicht lesen, wird nichts aufgeräumt.

### Tests

- **Kern:** `AssignmentBookTests` (Abschnitte, Reihenfolge, Seitenumbruch der Liste, Hinweis ohne Aufträge), `NoteSearchInNoteTests` (Zählung je Seite, laufende Nummer, Wechsel im Kreis, Regel „alle Suchwörter“), `PageMemoryTests` (gemerkte Seite, nächstgelegene Seite, Aufräumen), `ToolboxStateTests` (Farbe ersetzen ohne doppelten Eintrag).
- **Erscheinungsbild:** `WerkDesignTests` – Höhen und Schatten, schwebende Fläche, Erscheinen mit und ohne Bewegung.
- **App:** `ListPageTests` (Auftragsliste als Blatt, Miniatur und PDF; Seitenleiste; neue Seite von der Liste aus), `EditorAdditionsTests` (Suche in der Notiz, Farbspeicher der Textfelder, Farbauswahl, Lupe in der Stiftleiste, zuletzt gezeigte Seite samt Aufräumen in der Bibliothek), angepasst in `ViewRenderTests`.
- **Oberfläche:** `testListPage`, `testNoteSearch`, `testPaletteColors`, `testLastShownPage`, `testToolbarLensAndRing` (Lupe in der Stiftleiste und Stiftpalette hell und dunkel, nur iPad).
- **Fehler, die die neuen Tests aufgedeckt haben:** Zwei Fehler im Zähler der Suche. Nach einem neuen Suchwort wurde die Zahl der gezeigten Seite auf null gesetzt, bevor die Seite zum neuen Suchwort angeordnet war – der Zähler zeigte kurz zu wenig. Und auf einer Seite ohne Fundstelle wurde die Zählung nicht mit dem abgeglichen, was zu sehen ist. Beides ist in `SearchHighlight` behoben (`setQuery` vergisst die Seite, `show` gleicht auch ohne neue Fundstellen ab).
- **Angepasste ältere Tests:** `PreviewTests` blättert nach dem Öffnen ausdrücklich auf Seite 1 (ohne gemerkte Seite öffnet eine Notiz jetzt auf der letzten). `SearchHighlightTests` prüft nicht mehr eine feste Zahl von Eingaben, sondern dass der Stand nach dem Zählen ruht und ein erneutes Bestimmen genau eine Eingabe auslöst.
- **Weitere Fehler aus den Oberflächentests:** Wer das Suchfeld nach einem Wechsel der Fundstelle wieder antippte, fand das Suchwort ausgewählt vor – die nächste Eingabe ersetzte es, statt es fortzusetzen. Das Suchfeld setzt die Schreibmarke jetzt ans Ende, sobald es die Tastatur bekommt. Auf der Auftragsliste zählte die Leiste die Fundstellen der Seite dahinter mit („Treffer 1 von 1“), und bei einer einzigen Fundstelle waren die Pfeile gesperrt; dort steht jetzt nur die Zahl der Treffer, und die Pfeile führen zur Fundstelle (`NoteEditorModel.searchPosition`, `canStepSearch`).

Prüfstand des Schritts (Prüflauf in einem Schritt, iPad Pro 13" und iPhone 18 Pro, iOS 27.2):

- 350 Einzeltests (138 Kern, 14 Erscheinungsbild, 198 App) auf beiden Simulatoren bestanden.
- 32 Oberflächentests: auf dem iPad alle bestanden; auf dem iPhone 27 bestanden, 5 übersprungen (Werkzeuge der Stiftleiste, Schreiben, Drehen, Lupe, Lupe in der Stiftleiste samt Stiftpalette – sie brauchen Stift oder Stiftleiste).
- Zeilenabdeckung 98,8 % (iPad), 96,3 % (iPhone); keine Datei unter 90 %. 2076 Funktionen geprüft, 4 ohne Aufruf, alle 4 als begründete Ausnahme (unverändert).
- Ein erster Prüflauf scheiterte an fünf Funktionen ohne Aufruf (Zoomen der Auftragsliste, zwei leere Aktionen der Farbpunkte, Schalter „Lupe“ im Menü „Mehr“). Die leeren Aktionen sind entfallen (`ColorSpot` nimmt die Aktion wahlweise); Zoomen und Schalter belegen jetzt `testListPage` und `testToolbarLensAndRing`. Der Schalter „Lupe“ im Menü „Mehr“ steht seitdem im Dialogverzeichnis.
- Dialogverzeichnis in Ordnung (40 Dialoge, 158 Bedienelemente, 3 Ausnahmen); Dokumentationsprüfung 0 Lücken (1402 Funktionen); Textprüfung 241 von 241; Archiv (Release) und Bau ohne Warnung.

## Schritt 0.2.4 – Whiteboard

Neue Dokumentart: eine Fläche ohne Seitengrenzen (Auftrag 4, SW-12). Sie steht in der Bibliothek neben Notizbuch und loser Notiz, wächst in alle Richtungen und nutzt Stiftleiste, runde Stiftpalette, Textfelder und Bilder des Blatts. Lupenleiste, Aufträge, PDF-Seiten und Seitenübersicht gibt es auf dem Whiteboard nicht.

### Bibliothek

- Menü „Hinzufügen“ › „Neues Whiteboard“; das Formular fragt Titel, Farbe, Hintergrund (blank, Punkte, Karos) und Ordner – Lineatur und Format entfallen.
- Eigene Karte (`BoardCover`): helles Querformat mit Farbstreifen und Zeichen, darauf das Vorschaubild des belegten Bereichs. Eigener Bereich „Whiteboards“ in der Seitenleiste; in „Alle Notizen“, in Ordnern, im Papierkorb, bei Sortierung und Suche stehen Whiteboards zwischen den übrigen Notizen.
- Titel, Farbe, Ordner, Duplizieren, Papierkorb, Wiederherstellen und endgültiges Löschen laufen über dieselben Wege wie bei Notizen; der Eintrag „Aufträge“ des Kontextmenüs fehlt.

### Fläche, Ausschnitt und Übersicht

- **Koordinaten:** Der Anfang der Fläche ist ihr Mittelpunkt (0, 0). Die Fläche reicht 65 536 Punkt in jede Richtung (`BoardGrid.halfExtent`) – bei natürlicher Größe gut 170 Bildschirmbreiten eines iPad nach jeder Seite. Wer an den Rand des Belegten schreibt oder schiebt, bekommt weitere Fläche, ohne etwas zu tun: Die Fläche ist von Anfang an ganz da, belegt ist nur, was beschrieben wurde.
- **Ausschnitt (Kern, `BoardCamera`):** Mittelpunkt und Zoom. Verschieben mit zwei Fingern, Zoomen mit Spreizen, von der Gesamtansicht (der belegte Bereich passt in den Bildschirm, mindestens bis 25 %) bis 400 %. „Alles zeigen“ passt den belegten Bereich in den freien Teil des Bildschirms und vergrößert nie über die natürliche Größe; „Zum Anfang“ zeigt die Mitte in natürlicher Größe. Die Leiste am unteren Rand zeigt den Zoom in Prozent.
- **Kleine Übersicht (Kern, `BoardMinimap`):** zeigt den belegten Bereich und den sichtbaren Ausschnitt; Tippen oder Ziehen darin versetzt den Ausschnitt. Sie lässt sich über die Leiste ausblenden; die Wahl gilt je Gerät.
- **Hintergrund (Kern, `BoardPattern`):** Punkte oder Karos laufen über die ganze Fläche, immer hell wie das Blatt. Gezeichnet wird nur der sichtbare Teil; wird das Muster beim Herauszoomen enger als 10 Punkt am Bildschirm, verdoppelt sich der Abstand.
- **Zuletzt gezeigter Ausschnitt:** je Gerät gemerkt (`PageMemory`, wie die zuletzt gezeigte Seite); ein neues Whiteboard öffnet am Anfang.

### Werkzeuge

Alle Stifte, Radierer, Lasso, Lineal, Formenerkennung, Rückgängig und Wiederherstellen wie auf dem Blatt, mit derselben Stiftleiste und derselben runden Stiftpalette (ohne die Einträge „Auftrag“ und „Delegation“; die Anordnung bleibt). Textfelder und Bilder entstehen in der Mitte des Ausschnitts und lassen sich an jede Stelle schieben.

- **Zeichenfläche (`BoardCanvasView`):** eine PencilKit-Fläche in festen Koordinaten; die Mitte der Fläche liegt bei (65 536, 65 536) der Zeichenfläche. Umgerechnet wird nur über die Verschiebung eines Strichs, seine Punkte bleiben unangetastet – das Speichern und Laden verändert keinen Strich.
- **Rückgängig-Folge:** eine eigene Folge je Whiteboard (`StepHistory`, 100 Schritte) aus Strichen, die hinzukamen oder verschwanden. So bleibt sie richtig, auch wenn Kacheln nachgeladen oder freigegeben werden; Kacheln, auf die ein gemerkter Schritt verweist, bleiben geladen.

### Ablage

Neuer Ordner neben den vorhandenen; nichts Vorhandenes ändert Aufbau oder Bedeutung. Formatversion weiter 1 (siehe „Prüfung gegen 0.2“).

```
<Ablage>/Flaechen/<UUID>/flaeche.json                 Beschreibung: Art, Titel, Farbe, Ordner, Hintergrund,
                                                      belegter Bereich, Papierkorb, Zeitpunkte
<Ablage>/Flaechen/<UUID>/Kacheln/<x>_<y>/             zeichnung.data, kachel.json (Zahl der Striche, Ausdehnung),
                                                      text.txt und rahmen.json (erkannte Handschrift)
<Ablage>/Flaechen/<UUID>/Elemente/<UUID>.json         ein Textfeld oder Bild
<Ablage>/Flaechen/<UUID>/Anhaenge/<Name>              Bilddateien
<Ablage>/Flaechen/<UUID>/vorschau.jpg                 Vorschaubild des belegten Bereichs
```

- **Kacheln (Kern, `BoardGrid`, `BoardTiling`):** Quadrate von 1024 Punkt, benannt nach Spalte und Zeile ab der Mitte. Ein Strich wird an der Kachelgrenze nicht zerschnitten: Er gehört ganz zu der Kachel, in der sein erster Punkt liegt. `kachel.json` hält fest, wie weit die Striche einer Kachel über sie hinausreichen; daraus weiß die App, welche Kacheln einen Ausschnitt berühren, ohne die Zeichnungen zu laden.
- **Verschieben und Radieren über Grenzen:** Nach jeder Änderung werden die Striche neu zugeordnet (`BoardTiling.changes`); geschrieben werden nur die Kacheln, deren Inhalt sich geändert hat, leere Kacheln verschwinden. Ein mit dem Lasso verschobener Strich wechselt die Kachel, wenn sein erster Punkt sie verlässt; ein Strich, den der punktgenaue Radierer teilt, wird zu zwei Strichen, jeder in der Kachel seines ersten Punkts.
- **Elemente:** eine Datei je Textfeld oder Bild (`BoardElement`: die Felder der Elemente des Blatts und ein Änderungszeitpunkt).
- **Beschreibung:** `flaeche.json` hat den Aufbau von `notiz.json` mit der Art `whiteboard`, ohne Seiten, und dem belegten Bereich.

### Laden, Speichern, Zusammenführen

- **Geladen wird, was im Ausschnitt und knapp daneben liegt:** Kacheln, deren Striche den Ausschnitt samt einer halben Bildschirmbreite Rand berühren. Freigegeben werden sie erst jenseits von anderthalb Bildschirmbreiten, damit beim Hin- und Herschieben nichts flackert. Während ein Strich gezogen wird, kommt und geht keine Kachel.
- **Speichern:** kurz verzögert nach jeder Änderung, sofort beim Schließen und beim Wechsel in den Hintergrund – je geänderter Kachel eine Datei.
- **Anderes Gerät:** Eine Kachel wird nur über den Stand geschrieben, den die App geladen hat. Hat sich die Datei inzwischen geändert, werden beide Stände strichweise zusammengeführt (`DrawingMerger`, wie bei Seiten); Elemente je Element nach jüngerem Stand. Konfliktkopien des Cloud-Anbieters räumt `ConflictResolver` für Kacheln, Elemente und Beschreibung wie bei Seiten auf.
- Der Abgleich der geöffneten Notiz (`NoteWatcher`, `NoteSync`) ist unverändert und wird vom Whiteboard nicht benutzt: Ein geöffnetes Whiteboard beobachtet seinen Ordner nicht. Fremde Änderungen erscheinen beim Nachladen einer Kachel und beim nächsten Öffnen.

### Suche, Vorschaubild, Export

- **Suche:** Handschrift wird je Kachel erkannt (`text.txt`, `rahmen.json` bei der Kachel); die Bibliothek findet Whiteboards über Titel, erkannte Handschrift und Textfelder. Ein Treffer öffnet das Whiteboard an der ersten Fundstelle in natürlicher Größe und markiert alle Fundstellen; ein Tipp auf die Fläche nimmt die Markierungen weg.
- **Vorschaubild:** der belegte Bereich, 480 Bildpunkte breit; geschrieben beim Schließen, wenn sich etwas geändert hat. Ein leeres Whiteboard hat keines und zeigt die leere Karte.
- **Export als PDF (`BoardRenderer`):** der belegte Bereich mit 36 Punkt Rand auf einem Blatt in passender Größe. Blätter über 14 400 Punkt Kantenlänge (die Grenze des PDF-Formats) werden verkleinert. Ein leeres Whiteboard meldet „Dieses Whiteboard ist leer. Es gibt nichts zu exportieren.“

### iPhone

Ansehen, verschieben, zoomen, „Alles zeigen“, „Zum Anfang“, Übersicht; Textfelder und Bilder anlegen und bearbeiten; Hintergrund ändern und exportieren. Keine Stifteingabe und keine Stiftleiste – ein Finger verschiebt die Fläche.

### Prüfung gegen 0.2

`Werkzeuge/Pruefung/altversion_pruefen.sh` belegt, wie Version 0.2 eine Ablage mit Whiteboard behandelt: Der aktuelle Kern legt eine Ablage mit Notizbuch, Ordner und Whiteboard an; der Kern der Marke `v0.2` öffnet sie, liest die Bibliothek, ändert und löscht Notizen, leert den Papierkorb und räumt Konfliktkopien auf; danach liest der aktuelle Kern das Whiteboard wieder. Ergebnis: 0.2 nimmt die Ablage an, zeigt das Whiteboard nicht und ändert keine seiner Dateien. **Die Formatversion bleibt 1.** Die Gegenprobe läuft in jedem Prüflauf mit.

### Leistung

Ein Einzeltest (`BoardEditorTests.largeBoard`) erzeugt eine Fläche mit 400 Kacheln und 24 000 Strichen auf gut 20 000 × 20 000 Punkt und misst im Simulator:

| Vorgang | iPad-Simulator | iPhone-Simulator | Schranke des Tests |
|---|---|---|---|
| Öffnen bis zum ersten Inhalt | 1,1 s | 1,1 s | 2 s |
| Verschieben, je Schritt | 0,05 s | 0,05 s | 0,7 s |
| Gesamtansicht (alle 24 000 Striche) | 4,6 s | 4,5 s | 12 s |
| Speicherzuwachs in der Gesamtansicht | rund 60 MB | rund 60 MB | 600 MB |

- Geladen wird nur, was im Ausschnitt und knapp daneben liegt (bei Zoomstufe 1 höchstens zwölf Kacheln); beim Verschieben bleiben höchstens die Kacheln im dreifachen Ausschnitt geladen.
- **Fehler, den der Test aufgedeckt hat:** Jede geladene Kachel setzte die ganze Zeichnung der PencilKit-Fläche neu. Die Gesamtansicht brauchte so 15,7 s und 1,3 GB. Kacheln, die zusammen ankommen oder zusammen auf eine Schreibpause gewartet haben, werden jetzt gebündelt aufgenommen (`BoardCanvasView.batch`); die Zeichnung wird einmal gesetzt.
- Die Zahlen stammen vom Simulator auf dem Entwicklungsrechner; auf echten Geräten sind sie nachzumessen (Prüfliste).

### Tests

Prüfstand des Schritts (Prüflauf in einem Schritt, iPad Pro 13" und iPhone 18 Pro, iOS 27.2):

- 412 Einzeltests (166 Kern, 14 Erscheinungsbild, 232 App) auf beiden Simulatoren bestanden.
- 34 Oberflächentests: auf dem iPad alle bestanden; auf dem iPhone 29 bestanden, 5 übersprungen (wie in 0.2.3).
- Zeilenabdeckung 98,7 % (iPad), 96,1 % (iPhone); keine Datei unter 90 %. 2543 Funktionen geprüft, 8 ohne Aufruf, alle 8 als begründete Ausnahme (neu: die beiden Gesten des Apple Pencil und die Bildauswahl des Systems auf dem Whiteboard, aus denselben Gründen wie auf dem Blatt).
- Ein erster Prüflauf scheiterte an acht Funktionen ohne Aufruf; sie sind mit Tests belegt (Bild aus der Bildauswahl, Wechsel in den Hintergrund, Merkmal eines teilweise radierten Strichs, Zurücklegen mehrerer Striche) oder vereinfacht (Elemente mit gleicher Kennung, Zeilen ohne Wörter).
- **Fehler, die die Tests aufgedeckt haben:** das Neusetzen der ganzen Zeichnung je geladener Kachel (siehe Leistung) und die für Bedienungshilfen noch vorhandenen Einträge „Auftrag“ und „Delegation“ in der Stiftpalette des Whiteboards – sie werden dort nicht mehr erzeugt.
- Dialogverzeichnis in Ordnung (47 Dialoge, 183 Bedienelemente, 5 Ausnahmen); Dokumentationsprüfung 0 Lücken (1749 Funktionen); Textprüfung 256 von 256; Gegenprobe zum Dateiformat gegen Version 0.2 bestanden; Archiv (Release) und Bau ohne Warnung.

## Schritt 0.2.5 – Mindmap

Neue Dokumentart auf der Fläche des Whiteboards (Auftrag 5, SW-13): Knoten mit Text oder Handschrift, verbunden durch geschwungene Linien, selbsttätig angeordnet. Verschieben, Zoomen, kleine Übersicht, Hintergrund, Vorschaubild und Export stammen vom Whiteboard; neben den Knoten lässt sich frei schreiben, Textfelder und Bilder gibt es ebenfalls. Lupenleiste, Aufträge, PDF-Seiten und Seitenübersicht gibt es nicht.

### Bibliothek

- Menü „Hinzufügen“ › „Neue Mindmap“; das Formular fragt wie beim Whiteboard Titel, Farbe, Hintergrund und Ordner. Eigener Bereich „Mindmaps“ in der Seitenleiste; Karte, Sortierung, Suche, Duplizieren, Papierkorb und endgültiges Löschen wie beim Whiteboard.
- Eine neue Mindmap enthält genau einen Knoten: das Thema in der Mitte der Fläche, mit dem Titel als Text. Der Titel folgt dem Text des Themas, solange beide gleich lauteten; wer der Mindmap in der Bibliothek einen eigenen Titel gibt, behält ihn.

### Knoten und Baum (Kern)

- **`MindNode`:** Kennung, Elternknoten, Reihenfolge unter den Geschwistern, Lage, Text, Farbe, eingeklappt, Größe der Handschrift, Änderungszeit. Felder, die diese Version nicht kennt, bleiben beim Schreiben erhalten.
- **`MindTree`:** der Baum im Speicher mit allen Änderungen – Unterpunkt, Nachbarpunkt, Text, Farbe, Ein- und Ausklappen, Lage, Umhängen, Löschen samt Ast, Neu anordnen. Jede Änderung liefert ein `MindChange` (Knoten vorher und nachher); daraus entstehen die Schritte für „Rückgängig“ und das, was in die Ablage geschrieben wird.
- **Lage:** `position` ist der Versatz der Knotenmitte zur Mitte des Elternknotens (beim Thema: der Ort auf der Fläche). Ohne Lage ordnet die App den Knoten selbsttätig an. Ein von Hand verschobener Ast bleibt beim Elternknoten: Wer den Elternknoten verschiebt, nimmt ihn mit.
- **Farben:** Ein neuer Hauptast bekommt die Kennfarbe aus `WerkDesign`, die unter den Hauptästen am seltensten vorkommt (Reihenfolge: Blau, Koralle, Türkis, Violett, Bernstein, Rosa, Grün, Rot, Marine, Magenta, Braun, Schiefer). Unterpunkte tragen keine eigene Farbe und übernehmen die des nächsten Knotens über ihnen, der eine hat; über „Farbe“ bekommt jeder Knoten eine eigene, „Farbe zurücksetzen“ nimmt sie wieder. Das Thema ist marineblau gefüllt.
- **Beschädigte Verweise** werden beim Lesen aufgelöst, nichts wird verworfen: Ein Knoten, dessen Elternknoten fehlt, hängt am Thema; in einem Kreis wird der Knoten mit der kleinsten Kennung an das Thema gehängt; fehlt das Thema, entsteht es mit dem Titel neu. Thema ist der Knoten ohne Elternknoten – trägt keiner die Kennung der Mindmap, der mit der kleinsten Kennung (so behält eine duplizierte Mindmap ihr Thema). Die Auflösung gilt zunächst nur im Speicher; geschrieben wird ein reparierter Knoten erst mit seiner nächsten Änderung, damit das Öffnen allein keine Datei ändert.

### Anordnung und Verbindungen (Kern)

- **`MindLayout`:** Die Hauptäste verteilen sich auf die rechte und die linke Seite des Themas, sodass beide Seiten möglichst gleich hoch werden; die Reihenfolge der Geschwister bleibt von oben nach unten erhalten. Jeder Ast bekommt so viel Höhe, wie seine Unterpunkte brauchen – Knoten überdecken sich nicht. Abstand zwischen den Ebenen 56 Punkt, zwischen Geschwistern 14 Punkt. Eingeklappte Äste brauchen keinen Platz.
- **Von Hand gesetzte Lagen** bleiben: Ein verschobener Knoten liegt, wo er abgelegt wurde, samt seinem Ast; die übrigen Knoten rücken zusammen. „Neu anordnen“ nimmt alle von Hand gesetzten Lagen zurück (das Thema bleibt an seinem Ort), „Ast neu anordnen“ die im Ast des gewählten Knotens.
- **Verbindungen (`MindConnector`):** kubische Kurve von der dem Kind zugewandten Kante des Elternknotens zur zugewandten Kante des Kinds, mit waagerechten Tangenten. Sie werden aus den Rahmen berechnet und folgen damit jeder Änderung – beim Tippen, Verschieben und Umhängen.
- **Gegliederter Text (`MindOutline`):** eine Zeile je Knoten, je Ebene um einen Tabulator eingerückt, eingeklappte Äste eingeschlossen. Ein Knoten nur mit Handschrift steht mit dem erkannten Text darin, vor der Erkennung mit „(Handschrift)“; ein leerer Knoten als Gedankenstrich, damit die Gliederung darunter stimmt.

### Bedienung

- **Knotenebene (`MindSheetView`):** liegt über der Handschrift der Fläche und folgt Zoom und Ausschnitt. Sie zeichnet Knoten, Verbindungen und Zähler mit demselben Zeichner (`MindPainter`), der auch Vorschaubild und PDF bedient.
- **Berührungen:** Ein eigener Erkenner auf der Zeichenfläche geht allen anderen Gesten vor und nimmt nur Berührungen an, die auf einem Knoten oder Zähler beginnen. Auf einem Knoten wird also nie gezeichnet und die Fläche nie verschoben; neben den Knoten verhält sich die Fläche wie das Whiteboard.
- **Wählen und Tippen:** Ein Tipp wählt den Knoten; ein Tipp auf den gewählten Knoten oder „Text bearbeiten“ öffnet das Eingabefeld im Knoten, der beim Tippen mitwächst (Umbruch ab 240 Punkt). Ein Tipp neben die Knoten hebt die Auswahl auf. Läuft eine Texteingabe, beendet eine Berührung neben den Knoten nur die Eingabe – sie zeichnet nicht, und der Knoten bleibt gewählt.
- **Leiste am gewählten Knoten (`MindBar`):** Unterpunkt, Nachbarpunkt, Text bearbeiten, Handschrift (iPad), Farbe, Ein-/Ausklappen, Löschen. Am Thema ist „Löschen“ ausgegraut; „Nachbarpunkt“ legt dort einen Unterpunkt an.
- **Tastatur:** Tabulator legt einen Unterpunkt an, die Eingabetaste einen Nachbarpunkt – im Eingabefeld (die laufende Eingabe gilt) und bei gewähltem Knoten; die Löschtaste löscht den gewählten Knoten. So entsteht eine Mindmap, ohne die Hände von der Tastatur zu nehmen. Die Eingabetaste in einem eben angelegten, leer gebliebenen Knoten beendet die Reihe: Der leere Knoten verschwindet wieder.
- **Verschieben und Umhängen:** Ziehen (ab 8 Punkt am Bildschirm) verschiebt den Knoten mit seinem Ast. Liegt der Finger dabei über einem anderen Knoten, wird dieser als Ziel hervorgehoben; Loslassen hängt den Ast dort an. Ziel kann kein Knoten des eigenen Asts sein und nicht der bisherige Elternknoten. Ein umgehängter Knoten verliert seine von Hand gesetzte Lage und reiht sich am Ziel ein.
- **Ein- und Ausklappen:** Ein eingeklappter Knoten zeigt neben sich die Zahl der verborgenen Knoten; ein Tipp auf die Zahl klappt aus.
- **Löschen:** Ein Knoten ohne Unterpunkte verschwindet sofort („Rückgängig“ bringt ihn zurück); bei einem Knoten mit Unterpunkten fragt die App vorher und nennt deren Zahl.
- **Handschrift im Knoten (iPad):** „Handschrift“ öffnet ein Schreibfeld; geschrieben wird mit dem Stift der Stiftleiste. Die Handschrift steht im Knoten über dem Text, verkleinert auf höchstens 280 × 140 Punkt; der Knoten wächst mit.
- **Rückgängig und Wiederherstellen:** eine gemeinsame Folge für Knoten und freie Handschrift (`StepHistory<BoardStep>`), in der Reihenfolge der Änderungen. Jede Änderung an Knoten ist ein Schritt; Anlegen und erster Text eines Knotens zählen zusammen als einer.
- **Als Text kopieren** (Menü): legt den gegliederten Text in die Zwischenablage.

### Ablage

Zusätzliche Dateien im Ordner der Fläche; Formatversion weiter 1.

```
<Ablage>/Flaechen/<UUID>/flaeche.json            wie beim Whiteboard, Art „mindmap“
<Ablage>/Flaechen/<UUID>/Knoten/<UUID>.json      ein Knoten
<Ablage>/Flaechen/<UUID>/Knoten/<UUID>.data      Handschrift des Knotens (PencilKit-Zeichnung)
<Ablage>/Flaechen/<UUID>/Knoten/<UUID>.txt       erkannter Text der Handschrift (abgeleitet)
```

Kacheln, Elemente, Anhänge und Vorschaubild wie beim Whiteboard. Das Thema trägt beim Anlegen die Kennung der Mindmap.

- **Speichern:** Jede Änderung schreibt nur die betroffenen Knotendateien, in der Reihenfolge der Änderungen; ein gelöschter Knoten verliert Datei, Handschrift und erkannten Text. Was sich nicht schreiben lässt, bleibt für den nächsten Versuch stehen und wird gemeldet.
- **Zusammenführen:** Konfliktkopien einer Knotendatei werden je Knoten nach jüngerem Stand zusammengeführt, Kopien der Handschrift strichweise wie Seiten (`ConflictResolver.resolveMindNodes`). Kommt die App wieder nach vorn, liest die geöffnete Mindmap die Knoten neu; solange getippt oder verschoben wird, bleibt der eigene Stand.
- **Abgleich zwischen Geräten:** nicht angefasst. Wie das Whiteboard beobachtet die Mindmap ihren Ordner nicht laufend (der vorhandene Mechanismus ist auf die Seiten einer Notiz gebaut und ließe sich nur mit Umbau anwenden).

### Suche, Vorschaubild, Export

- Die Suche der Bibliothek findet den Text der Knoten und die erkannte Handschrift der Knoten (Erkennung im Hintergrund, wie bei Kacheln), dazu freie Handschrift, Textfelder und Titel wie beim Whiteboard. Der Treffer öffnet die Mindmap am Knoten und markiert ihn; liegt er in einem eingeklappten Ast, wird der nächste sichtbare Knoten darüber markiert.
- Der belegte Bereich umfasst Knoten, Zähler, freie Handschrift, Textfelder und Bilder. Vorschaubild und PDF zeigen ihn wie beim Whiteboard, mit Knoten und Verbindungen über der Handschrift; eingeklappte Äste bleiben eingeklappt. Eine Mindmap ist nie leer – das Thema steht immer da –, sie hat also immer ein Vorschaubild und lässt sich immer exportieren.

### iPhone

Vollständig bedienbar mit Textknoten: wählen, Unter- und Nachbarpunkt, Text, Farbe, verschieben, umhängen, ein- und ausklappen, löschen, neu anordnen, kopieren, exportieren. „Rückgängig“ und „Wiederherstellen“ stehen dort für die Änderungen an den Knoten bereit. Es fehlen – wie überall auf dem iPhone – die Stifteingabe und damit das Schreibfeld für Handschrift; vorhandene Handschrift in Knoten wird gezeigt.

### Prüfung gegen 0.2

Die Gegenprobe (`altversion_pruefen.sh`) enthält jetzt auch eine Mindmap mit zwei Knoten, Handschrift, erkanntem Text und der Konfliktkopie einer Knotendatei. Version 0.2 nimmt die Ablage an, übergeht `Flaechen/` und ändert keine Datei darin; danach liest die aktuelle Version die Mindmap unversehrt und führt die Kopie zusammen. Die Formatversion bleibt 1.

### Tests

Prüfstand des Schritts (Prüflauf in einem Schritt, iPad Pro 13" und iPhone 18 Pro, iOS 27.2):

- 467 Einzeltests (195 Kern, 14 Erscheinungsbild, 258 App) auf beiden Simulatoren bestanden.
- 36 Oberflächentests: auf dem iPad alle bestanden; auf dem iPhone 31 bestanden, 5 übersprungen (wie in 0.2.3). Neu: `testMindmap` (Ablauf von der Bibliothek bis zum Export) und `testDialogMindmap` (jedes Bedienelement der Leiste am Knoten, der Farbwahl und des Menüs).
- Zeilenabdeckung 98,7 % (iPad), 96,6 % (iPhone); keine Datei unter 90 %. 2917 Funktionen geprüft, 8 ohne Aufruf, alle 8 als begründete Ausnahme (unverändert gegenüber 0.2.4).
- **Fehler, die die Tests aufgedeckt haben:** Auf dem iPhone fehlten „Rückgängig“ und „Wiederherstellen“ in der Mindmap, obwohl sich Knoten dort ändern und löschen lassen – die Leiste zeigt sie jetzt. Auf dem iPad nahm der Tipp, der die Farbwahl schließt, zugleich die Auswahl des Knotens weg; die Fläche übergeht diesen Tipp jetzt (`MindModel.isClosingColorChoice`).
- Ein erster Prüflauf scheiterte auf dem iPhone an einem Test, der mit der Mindmap nichts zu tun hat: Die Dateiauswahl des Systems hatte den Tipp auf den Speicherort übergangen (`testDialogPickers`). Die Testhilfe wiederholt den Tipp jetzt, wenn der Ordner nicht aufgeht; der zweite Lauf bestand vollständig.
- Dialogverzeichnis in Ordnung (50 Dialoge, 197 Bedienelemente, 5 Ausnahmen); Dokumentationsprüfung 0 Lücken (2044 Funktionen); Textprüfung 278 von 278; Gegenprobe zum Dateiformat gegen Version 0.2 bestanden; Archiv (Release) und Bau ohne Warnung.

## Schritt 0.2.6 – Zeichnen lernen

Neuer Bereich der Bibliothek (Auftrag 6, SW-15): einfache Symbole, Figuren, Rahmen und Pfeile zum Nachzeichnen und Üben; dieselben Vorlagen lassen sich als Symbole in Notizen, Whiteboards und Mindmaps einfügen.

### Vorlagen

- **94 eigene Vorlagen** in sechs Gruppen: Grundformen (16), Rahmen und Sprechblasen (13), Pfeile und Verbinder (14), Figuren (13), Gegenstände und Symbole (21), Hervorhebungen (17) – zusammen 258 Striche. Alle sind für dieses Projekt neu gezeichnet und stehen mit dem Quelltext unter MIT-Lizenz; nichts stammt aus fremden Sammlungen, Büchern oder Apps.
- **Aus Grundformen:** Jeder Strich ist ein Linienzug, ein Vieleck, ein Rechteck (auf Wunsch mit runden Ecken), ein Kreis, Oval oder Bogen oder eine weiche Kurve durch Stützpunkte. Gezeichnet wird in einem Zeichenfeld von 100 × 100 Einheiten mit 4 Einheiten Rand.
- **Als Daten:** `Schreibwerk/Zeichnen/vorlagen.json` in den Ressourcen der App – je Vorlage Kennung, Gruppe, Name deutsch und englisch, die Striche in fester Reihenfolge und je Strich ein kurzer Hinweis in beiden Sprachen. Der Aufbau trägt eine eigene Versionsnummer (`formatVersion` 1); er gehört zur App, nicht zur Ablage.
- **Prüfwerkzeug:** `python3 Werkzeuge/Zeichnen/vorlagen_pruefen.py` prüft die Daten nach denselben Regeln wie der Kern (`SketchCheck`): Kennung, Gruppe, Name und Hinweise in beiden Sprachen, mindestens ein Strich, kein Strich ohne Ausdehnung, alles in den Grenzen des Zeichenfelds, eindeutige Kennungen, mindestens 8 Vorlagen je Gruppe und 60 insgesamt. Es läuft im Prüflauf mit (`pruefen.sh`); zusätzlich prüft ein Einzeltest die Vorlagen, wie die App sie liest.
- **Übersichtsbogen:** Mit `--bogen <Bild.png>` zeichnet das Werkzeug alle Vorlagen nach Gruppen auf einen Bogen. Er liegt unter `Documentation/Intern/` und dient der Sichtprüfung; die Güte der Zeichnungen steht in der Prüfliste für echte Geräte.

### Kern

- **`SketchTemplate`, `SketchStroke`, `SketchPath`, `SketchCatalog`:** Lesen und Schreiben der Vorlagen, Gruppen, Suche nach Namen (alle Suchwörter, beide Sprachen, ohne Groß-/Kleinschreibung und Akzente wie in der Bibliothek).
- **`SketchCheck`:** Prüfung einer Vorlage und des ganzen Katalogs; die Beanstandungen sind einzeln benannt.
- **`SketchGeometry`:** Umrechnung der Grundformen in Punktfolgen – im Zeichenfeld und in einem beliebigen Rahmen (mittig, unverzerrt). Der Abstand der Punkte gilt im Zielrahmen: Ein großes Symbol bekommt mehr Punkte, nicht größere Abstände; Ecken bleiben Ecken. Unbrauchbare Zahlen bringen die Rechnung nicht zu Fall.
- **`SketchPractice`:** Übungsstand einer Vorlage – die Zeitpunkte der Markierungen „Geübt“ und der Zeitpunkt des letzten Zurücksetzens; Felder, die diese Version nicht kennt, bleiben beim Schreiben erhalten.

### Bibliothek und Üben

- **Seitenleiste:** eigener Eintrag „Zeichnen lernen“. Die rechte Spalte zeigt die Gruppen als Karten (Umfang, Zahl der geübten Vorlagen, drei Vorlagen als Bild); eine Gruppe öffnet das Raster ihrer Vorlagen mit Namen. Geübte Vorlagen tragen ein Zeichen mit der Anzahl. Das Suchfeld findet Vorlagen nach ihrem Namen über alle Gruppen.
- **Schritt für Schritt:** Die Vorlage entsteht Strich für Strich; der Strich des Schritts ist hervorgehoben, darunter steht sein Hinweis. Vor, zurück und „Ablaufen lassen“ (1,2 Sekunden je Strich; am Ende hält der Ablauf an, ein weiterer Tipp beginnt von vorn).
- **Durchpausen:** Die Vorlage liegt blass im Zeichenfeld, der nächste Strich ist hervorgehoben; darüber wird gezeichnet. Jeder gezeichnete Strich rückt die Hervorhebung weiter.
- **Frei üben:** leeres Zeichenfeld neben der Vorlage (auf dem iPhone darunter).
- **Leeren** jederzeit; es wird nicht bewertet. **„Geübt“** setzt der Nutzer selbst, so oft er mag. „Mehr“ › „Übungsstand zurücksetzen“ nimmt die Zählung zurück.
- **„In eine Notiz übernehmen“** („Mehr“) legt die Zeichnung des Zeichenfelds als lose Notiz mit dem Namen der Vorlage auf einem leeren Blatt ab; die Ansicht nennt danach den Titel der Notiz. Sonst werden Übungszeichnungen nicht aufbewahrt.
- **Zeichenfeld:** eine PencilKit-Fläche für Stift und Finger, immer hell; gezeichnet wird mit dem in der Stiftleiste gewählten Stift.

### Symbole

- **„Einfügen“ › „Symbol“** in Notizen, Whiteboards und Mindmaps öffnet die Auswahl aller Vorlagen nach Gruppen, mit Suchfeld. Die gewählte Vorlage kommt als echte Striche in Art, Farbe und Stärke des gewählten Stifts in die Mitte des sichtbaren Ausschnitts (160 Punkt Seitenlänge; in einer Mindmap rückt sie neben die Knoten, die sie sonst verdecken würden – zuerst darunter, sonst darüber oder daneben, `SketchGeometry.freePlace`) und lässt sich danach wie Handschrift radieren, mit dem Lasso verschieben und umfärben.
- **Ein Schritt der Rückgängig-Folge:** „Rückgängig“ nimmt das ganze Symbol zurück – auf dem Blatt über die Rückgängig-Verwaltung der Zeichenfläche, auf der Fläche über die Schrittfolge des Whiteboards.

### Ablage

```
<Ablage>/Zeichnen/<Kennung der Vorlage>.json     Übungsstand einer Vorlage (seit 0.3)
```

- Eine Datei je Vorlage; sie entsteht mit der ersten Markierung. Formatversion der Ablage weiter 1: Version 0.2 kennt den Ordner nicht und übergeht ihn (Gegenprobe, siehe unten).
- **Zusammenführen:** Konfliktkopien eines Cloud-Anbieters werden je Vorlage zusammengeführt – die Markierungen beider Geräte bleiben erhalten (Vereinigung der Zeitpunkte); es gilt das spätere Zurücksetzen, ältere Markierungen kommen danach nicht zurück.
- Kennungen der Vorlagen bestehen nur aus Kleinbuchstaben und Ziffern, damit sich Konfliktkopien („haus 2.json“) sicher von Vorlagen unterscheiden lassen.

### iPhone

Stöbern, Schritt für Schritt ansehen, Durchpausen und Frei üben mit dem Finger, „Geübt“, Ablegen als Notiz; Symbole einfügen in Notizen, Whiteboards und Mindmaps. Weil es auf dem iPhone weder Radierer noch Lasso gibt, stehen „Rückgängig“ und „Wiederholen“ dort jetzt auch in Notiz und Whiteboard in der Leiste – sonst ließe sich ein eingefügtes Symbol nicht wieder wegnehmen. Die Karten der Gruppen zeigen in schmaler Darstellung zwei statt drei Bilder, damit der Titel nicht in Silben zerfällt.

### Prüfung gegen 0.2

Die Gegenprobe (`BoardCompatTests`) enthält jetzt auch einen Übungsstand samt Konfliktkopie: Version 0.2 liest die Ablage, lässt den Ordner `Zeichnen/` unberührt, und die aktuelle Version führt danach beide Stände zusammen.

### Tests

Prüfstand des Schritts (Prüflauf in einem Schritt, iPad Pro 13" und iPhone 18 Pro, iOS 27.2):

- 499 Einzeltests (215 Kern, 14 Erscheinungsbild, 270 App) auf beiden Simulatoren bestanden.
- 41 Oberflächentests: auf dem iPad alle bestanden; auf dem iPhone 36 bestanden, 5 übersprungen (wie in 0.2.3). Neu: `testSketching` (Ablauf von der Seitenleiste über die drei Arten des Übens bis „Geübt“ und „In eine Notiz übernehmen“), `testDialogSketch` (jedes Bedienelement des Bereichs und der Symbolauswahl) sowie `testSketchSymbolInNote`, `testSketchSymbolOnBoard` und `testSketchSymbolInMindmap` (Symbol einfügen als Striche, ein Schritt „Rückgängig“).
- Zeilenabdeckung 98,8 % (iPad), 97,2 % (iPhone); keine Datei unter 90 %. 3153 Funktionen in 114 Dateien geprüft, 8 ohne Aufruf, alle 8 als begründete Ausnahme (unverändert gegenüber 0.2.4).
- Vorlagenprüfung: 94 Vorlagen mit 258 Strichen in 6 Gruppen, 0 Beanstandungen.
- **Fehler, die die Tests aufgedeckt haben:** Auf dem iPhone fehlten „Rückgängig“ und „Wiederholen“ in Notiz und Whiteboard – ein eingefügtes Symbol ließ sich dort nicht wieder wegnehmen; die Leiste zeigt beide jetzt immer. In der Mindmap lag ein eingefügtes Symbol verdeckt unter dem Knoten in der Mitte; es rückt jetzt an die nächste freie Stelle neben die Knoten (`SketchGeometry.freePlace`). Auf dem iPhone verdeckte das Suchfeld am unteren Rand die Karten der Gruppen; die Oberflächentests rollen die Karte jetzt in den sichtbaren Bereich.
- Dialogverzeichnis in Ordnung (54 Dialoge, 211 Bedienelemente, 5 Ausnahmen); Dokumentationsprüfung 0 Lücken (2181 Funktionen); Textprüfung 311 von 311; Gegenprobe zum Dateiformat gegen Version 0.2 bestanden; Archiv (Release) und Bau ohne Warnung.

## Schritt 0.3 – Abschluss

- **Versionsnummer:** `MARKETING_VERSION` 0.3, Build 9 (beide Konfigurationen).
- **Dokumente:** Gesamtkonzept auf Stand 0.3 fortgeschrieben (Umfang, Architektur, Dateiformat mit den neuen Ordnern, Versionstabelle, bekannte Grenzen), ebenso `CLAUDE.md` und der Abschnitt „Stand“ der Liesmich-Datei.
- **Abgleich zwischen Geräten:** In 0.3 nicht angefasst – `NoteWatcher`, `NoteSync`, `syncFromStorage` und der Leseweg in `FileAccess` sind gegenüber 0.2 unverändert. Die Behebung des Befunds aus dem Test von 0.2 ist für Version 0.4 eingeplant (SW-8). Bis dahin ist der Abgleich auf echten Geräten nicht funktionsfähig und gilt auch für die neuen Dokumentarten als ungeprüft.
- **Dateiformat:** Formatversion weiter 1. Neu sind nur zusätzliche Ordner und Dateien (Whiteboard, Mindmap, Übungsstand); die Gegenprobe gegen Version 0.2 läuft in jedem Prüflauf.
- **Nicht Teil von 0.3** (Auftrag): Analyse und Behebung des Abgleichs, Zeichenblatt mit Ebenen, Lupenleiste und Aufträge auf Whiteboard und Mindmap, Wochentage, Tagesseiten, Monats- und Wochenansicht, Ziele, Webseite, Datenschutzerklärung und App-Store-Eintrag.

### Tests

Prüfstand der Version (Prüflauf in einem Schritt, iPad Pro 13" und iPhone 18 Pro, iOS 27.2):

- 499 Einzeltests (215 Kern, 14 Erscheinungsbild, 270 App) auf beiden Simulatoren bestanden.
- 41 Oberflächentests: auf dem iPad alle bestanden; auf dem iPhone 36 bestanden, 5 übersprungen (Werkzeuge der Stiftleiste, Schreiben, Drehen, Lupe, Lupe in der Stiftleiste).
- Zeilenabdeckung 98,8 % (iPad), 97,2 % (iPhone); keine Datei unter 90 %. 3153 Funktionen in 114 Dateien geprüft, 8 ohne Aufruf, alle 8 als begründete Ausnahme.
- Dialogverzeichnis in Ordnung (54 Dialoge, 211 Bedienelemente, 5 Ausnahmen); Dokumentationsprüfung 0 Lücken (2181 Funktionen); Textprüfung 311 von 311; Vorlagenprüfung 94 Vorlagen ohne Beanstandung; Gegenprobe zum Dateiformat gegen Version 0.2 bestanden; Archiv (Release) und Bau ohne Warnung.
- Ein erster Abschlusslauf scheiterte auf dem iPhone an einem Oberflächentest (`testDialogSettings`): Die Dateiauswahl des Systems hatte den Tipp auf „Mehr“ übergangen, „Abbrechen“ erschien nicht. Die Testhilfe wiederholt den Tipp jetzt (`cancelFilePicker`); die App blieb unverändert, der zweite Lauf bestand vollständig.

## Nachtrag 0.3.1 – Textfelder und Farbauswahl auf kleineren iPads

Nach der Marke `v0.3` scheiterte ein Testlauf in Xcode auf dem Simulator „iPad Air 11"“ an `testPaletteColors` („Die Farbe außerhalb des Farbspeichers wird gezeigt“). Die Prüfläufe der Version laufen auf dem iPad Pro 13" und dem iPhone; dort trat der Fehler nicht auf. Die Untersuchung ergab zwei Schwächen der App und eine des Tests:

- **Zweites Textfeld deckungsgleich auf dem ersten:** Ein neues Textfeld oder Bild entsteht in der Mitte des sichtbaren Ausschnitts. Hat sich der Ausschnitt seit dem letzten Einfügen nicht bewegt (angeschlossene Tastatur, großes Blatt), lag das neue Element genau auf dem vorigen und verdeckte es; ein Tipp traf immer das obere. Jetzt rückt ein neues Element um 28 Punkt nach rechts unten, solange seine Ecke auf der eines vorhandenen liegt (`PageFrame.staggered(past:)` im Kern; genutzt in Notiz und Whiteboard).
- **Farbauswahl unter der Bildschirmtastatur:** Auf dem 11-Zoll-iPad im Querformat öffnete sich die Farbauswahl des Farbspeichers (langer Druck auf eine Farbe in der Leiste des Textfelds) unter der Bildschirmtastatur und ließ sich nicht bedienen. Der lange Druck beendet jetzt die Eingabe und blendet die Tastatur aus; das Textfeld bleibt gewählt und bekommt die neue Farbe (`CanvasProxy.endTyping`).
- **Test:** Auf kleineren iPads steht das Blatt nach der Eingabe noch verschoben; der Tipp des Tests auf das erste Textfeld rollte es nur in den Ausschnitt. Der Test tippt in diesem Fall ein zweites Mal.

Die Build-Nummer steigt auf 10, damit sich der Stand vom markierten Build 9 unterscheiden lässt; die Version bleibt 0.3.

### Tests

Neu: `staggeredFrames` (Kern), `insertStaggered` und `elementsStaggered` (App), `endTyping` im Test des Editors. Gegenprobe: `testPaletteColors` auf einem Simulator „iPad Air 11"“ mit Bildschirmtastatur und auf dem iPad Pro 13" bestanden. Der Fall mit angeschlossener Tastatur (deckungsgleiche Textfelder) ist über die Einzeltests belegt, nicht über einen eigenen Oberflächentest.

Prüfstand des Nachtrags (Prüflauf in einem Schritt, iPad Pro 13" und iPhone 18 Pro, iOS 27.2):

- 502 Einzeltests (216 Kern, 14 Erscheinungsbild, 272 App) auf beiden Simulatoren bestanden.
- 41 Oberflächentests: auf dem iPad alle bestanden; auf dem iPhone 36 bestanden, 5 übersprungen.
- Zeilenabdeckung 98,8 % (iPad), 97,2 % (iPhone); keine Datei unter 90 %. 3156 Funktionen in 114 Dateien geprüft, 8 ohne Aufruf, alle 8 als begründete Ausnahme.
- Dialogverzeichnis in Ordnung (54 Dialoge, 211 Bedienelemente, 5 Ausnahmen); Dokumentationsprüfung 0 Lücken (2186 Funktionen); Textprüfung 311 von 311; Vorlagenprüfung 94 Vorlagen ohne Beanstandung; Gegenprobe zum Dateiformat gegen Version 0.2 bestanden; Archiv (Release) und Bau ohne Warnung.

## Entscheidungen zur Bestätigung

Was der Auftrag offenließ. Je Punkt der gewählte Weg und die verworfene Alternative.

### Schritt 0.2.1

| Nr. | Frage | Gewählt | Verworfen |
|---|---|---|---|
| 1 | Wie werden zwei Läufe gemeinsam bewertet? | Vereinigung: Eine Funktion oder Zeile gilt als belegt, wenn sie in einem der Läufe lief. Die Gesamtabdeckung muss trotzdem in jedem Lauf für sich über der Schwelle liegen | Jede Datei in jedem Lauf über der Schwelle – dann bräuchte alles, was nur auf einem Gerät läuft, eine Ausnahme, und die Liste wäre nicht kurz |
| 2 | Was zählt als Funktion? | Funktionen, Initialisierer, Zugriffsmethoden und Closures. Rückfallwerte in Ausdrücken (`a ?? b`) und Vorgabewerte von Eigenschaften führt der Bericht zwar einzeln, sie zählen aber nicht als Funktion und werden nur genannt | Auch Rückfallwerte verlangen: Rund 70 Rückfälle sind Absicherungen, die kein Test erreichen kann (etwa der Farbwert einer fest hinterlegten Kennfarbe). Sie zu entfernen, schwächte die Stabilität; sie einzeln auszunehmen, machte die Liste lang |
| 3 | Darf eine Ausnahme stehen bleiben, wenn sie nicht mehr gebraucht wird? | Nein, die Prüfung scheitert – die Liste bleibt so von selbst kurz und aktuell | Unbenutzte Ausnahmen dulden |
| 4 | Wie findet das Werkzeug Dialoge, und wie werden sie dem Verzeichnis zugeordnet? | Suche nach den Aufrufen im Quelltext; Zuordnung über eine Zeile `// Dialog: <Kennung>` an der Stelle. Eine neue Dialogstelle ohne Kennung lässt die Prüfung scheitern | Zuordnung über Datei und Zeilennummer (bricht bei jeder Änderung) oder ein von Hand gepflegtes Verzeichnis ohne Abgleich mit dem Quelltext |
| 5 | Wie wird „Bedienelement hat einen Test“ geprüft? | Das Verzeichnis nennt je Bedienelement Test und Kennung (Kennung für Bedienungshilfen oder Beschriftung); das Werkzeug prüft, dass es den Test gibt und die Kennung in ihm oder in seinen Hilfsfunktionen vorkommt | Nur den Namen des Tests prüfen – dann ließe sich ein Bedienelement eintragen, das der Test gar nicht berührt |
| 6 | Wie stellen Oberflächentests Änderungen „eines anderen Geräts“ her? | Sie ändern die Testablage von außen im Dateisystem | Startargumente oder versteckte Schalter in der App, die solche Zustände herstellen – Testcode in der App, der auch in der Auslieferung steckte |
| 7 | Wie wird „Ordner nicht erreichbar“ geprüft? | Echter Ablauf: Ordner wählen, App beenden, Ordner löschen, App ohne Testablage starten | Ein Startargument, das den Zustand vortäuscht |
| 8 | Ausweis über das System testbar machen? | `SystemAuthenticator` bekommt eine Fabrik für `LAContext`; Tests geben einen Zugang mit vorgegebenen Antworten vor | Ausnahme für Funktion und Datei |
| 9 | Hänger des Wartens im Simulator | Erkennen und für den Rest des Tests feste Pausen | Das Warten überall abschalten (verdeckte echte Fehler durch zu frühe Schritte) oder lange Läufe hinnehmen (ein Test dauerte über zwölf Minuten) |
| 10 | Übernahme eines Fotos aus der Bildauswahl: Das Raster der Bildauswahl lässt sich im Simulator nicht bedienen | Laden und Einfügen als eigene, getestete Funktion (`EditorInsertion.insertPhoto`); nur die zwei Zeilen der Ansicht, die sie aufrufen, sind ausgenommen (benannte Funktion `photoPicked`, Ausnahme mit Begründung, Prüfliste) | Die Bildauswahl durch eine eigene Ansicht ersetzen, die sich im Test bedienen ließe – die Auswahl des Systems braucht keine Freigabe der Fotomediathek und ist dem Nutzer vertraut |
| 11 | Wie erfährt das Modell vor dem Speichern, was gerade getippt wird? | Das Modell ruft vor jedem sofortigen Speichern einen Aufruf, den die Ansicht des Editors setzt; die Zeichenfläche meldet dann den Text, die Eingabe läuft weiter | Jeden Tastendruck sofort an das Modell melden: Jede Meldung löst Speichern, Vorschaubild und Rückgängig-Schritt aus – bei schnellem Tippen viele Schreibvorgänge und ein Rückgängig je Buchstabe. Oder die Eingabe vor dem Speichern beenden: Dann verschwände beim kurzen Wechsel der App die Tastatur |
| 12 | Was geschieht mit der laufenden Eingabe beim Blättern? | Der Text wird auf seiner Seite gespeichert, die Eingabe endet | Das Textfeld in Arbeit stehen lassen (wie bei der Übernahme fremder Stände derselben Seite) – es wäre auf der neuen Seite erschienen |

### Schritt 0.2.2

| Nr. | Frage | Gewählt | Verworfen |
|---|---|---|---|
| 1 | Seite löschen: Was ist hervorgehoben, solange die Rückfrage offen ist? | Die betroffene Miniatur rot hinterlegt und umrandet; die gezeigte Seite behält ihren Rahmen in der Akzentfarbe | Den Rahmen der gezeigten Seite solange ausblenden – beim Abbrechen spränge die Anzeige, und beide Angaben sind richtig |
| 2 | Woran erkennt ein Gerät ein veraltetes Vorschaubild? | An den Änderungszeitpunkten der Dateien, wie sie auf dem Gerät liegen: Vorschaubild fehlt oder ist älter als Beschreibung, Handschrift oder ein Auftrag der Seite | Eine Prüfsumme oder Stand-Datei je Seite – eine weitere Datei, die zwei Geräte gegeneinander ändern, und eine Änderung am Dateiformat |
| 3 | Wann wird nachgezeichnet? | Beim Einblenden der Seitenübersicht und bei geänderter Seitenfolge für die Seiten dieser Notiz; in der Bibliothek für die erste Seite jeder losen Notiz (das Bild ihrer Karte) | Alle Seiten aller Notizen beim Start – bei großen Ablagen lange Laufzeit und Last, für Bilder, die niemand ansieht |
| 4 | Was, wenn die Uhr des anderen Geräts vorgeht und die Seite „in der Zukunft“ geändert wurde? | Das geschriebene Vorschaubild bekommt einen Zeitpunkt knapp hinter dem der Seite; ein zweiter Lauf zeichnet nichts mehr | Hinnehmen – das Vorschaubild gälte bis zum Erreichen dieser Uhrzeit bei jedem Öffnen als veraltet |
| 5 | Welches Papier bekommt „Neue Seite dahinter“? | Das Papier der Seite, hinter der sie eingefügt wird | Das Papier der gezeigten Seite (Verhalten von 0.2) – das Menü gehört zu einer anderen Seite |
| 6 | Was zeigt die Miniatur einer PDF-Seite ohne Vorschaubild? | Ein blankes Blatt in der Größe der PDF-Seite, bis das Vorschaubild gezeichnet ist | Die Lineatur der Notiz – sie liegt nie auf einer PDF-Seite |

### Schritt 0.2.3

| Nr. | Frage | Gewählt | Verworfen |
|---|---|---|---|
| 1 | Stiftpalette: Was heißt „schwebend, modern“, wenn kein Beispielbild vorliegt? | Durchscheinende Fläche mit Lichtkante und doppeltem Schatten, eigene Spur für die Stifte, angehobene Nabe, federndes Erscheinen; die Anordnung bleibt | Neue Anordnung (Fächer, Halbkreis): Der Auftrag will die bisherige Anordnung behalten, und wer sie kennt, müsste umlernen |
| 2 | Tippflächen der Palette | Auf 44 Punkt vergrößert; die Palette wächst dadurch leicht | Bisherige Größe behalten – „mindestens so gut wie bisher“ wäre erfüllt, aber unter der Empfehlung des Systems |
| 3 | Für welche Notizen gilt die zuletzt gezeigte Seite? | Für alle Notizen; der Auftrag nennt das Notizbuch, lose Notizen mit mehreren Seiten (PDF) verhalten sich sonst anders als erwartet | Nur Notizbücher |
| 4 | Was wird gemerkt? | Kennung und Position der Seite – die Position findet die nächstgelegene Seite, wenn die gemerkte gelöscht ist | Nur die Kennung: Dann bliebe ohne die Seite nur die letzte Seite, nicht die nächstgelegene |
| 5 | Wann werden Einträge gelöschter Notizen aufgeräumt? | Beim Laden der Bibliothek (nur wenn alles lesbar war) und beim endgültigen Löschen; der Papierkorb behält die Einträge | Beim Legen in den Papierkorb aufräumen – nach dem Wiederherstellen wäre die Stelle verloren |
| 6 | Zählt die Auftragsliste als gemerkte Seite? | Ja – wer die Liste als Einstieg nutzt, findet sie beim Öffnen wieder | Die Liste nie merken |
| 7 | Auftragsliste: Wie viele Zeilen je Eintrag? | Zwei Schreibzeilen: oben Datum, Seite und Notiz, darunter der Vermerk oder die Fortsetzung der Notiz – auf jeder Lineatur lesbar | Eine Zeile: auf enger Lineatur zu klein und ohne Platz für den Vermerk |
| 8 | Welches Papier hat die Auftragsliste? | Das Papier des Notizbuchs (Vorgabe für neue Seiten), immer hell wie jedes Blatt | Das Papier der ersten Seite – es kann je Seite abweichen und wäre bei einem Notizbuch aus PDF-Seiten nicht bestimmt |
| 9 | Schrift der Auftragsliste | Eine Schreibschrift des Systems („Noteworthy“), mit der Systemschrift als Rückfall | Eigene Schriftdatei mitliefern (Lizenz, Größe der App) |
| 10 | Wo steht der Schalter für den Export der Liste? | Im Menü „Mehr“ direkt über „Als PDF exportieren“, Vorgabe „an“, je Gerät gemerkt | Rückfrage bei jedem Export – ein zusätzlicher Schritt bei jedem Export |
| 11 | Wie übernimmt die Liste Änderungen anderer Geräte? | Sie liest die Aufträge beim Einblenden und nach jeder eigenen Änderung neu; der Abgleich selbst bleibt unberührt | Den Beobachter der Notiz erweitern – der Auftrag schließt Änderungen am Abgleich aus |
| 12 | Neue Seite von der Liste aus | Entsteht vorn als Seite 1 | Knopf sperren – auf der Liste ließe sich dann keine Seite anlegen |
| 13 | Lupe: Was heißt „wenn dort Platz ist“? | Die Lupe steht in der Stiftleiste, wenn alle Knöpfe ohne Verschieben hineinpassen; sonst im Menü „Mehr“ | Immer in der Stiftleiste, notfalls verschiebbar – der Knopf wäre dann womöglich nicht zu sehen |
| 14 | Wie wird eine Farbe des Farbspeichers ersetzt? | Langer Druck öffnet die Farbauswahl des Systems; die Wahl ersetzt genau diesen Platz | Eigenes Farbraster – die Auswahl des Systems kennt Raster, Spektrum, Regler und Pipette |
| 15 | Was geschieht mit dem Stift oder Textfeld, das die ersetzte Farbe trug? | Das gerade gewählte bekommt die neue Farbe; alle anderen behalten ihre gespeicherte Farbe | Alle Stifte und Textfelder mit der alten Farbe umfärben – der Auftrag verlangt, dass gespeicherte Farben erhalten bleiben |
| 16 | Farbe eines Textfelds, die nicht im Farbspeicher steht | Die Leiste zeigt sie zusätzlich vorn, als gewählt | Nichts als gewählt zeigen – die Farbe des Textfelds wäre nicht erkennbar |
| 17 | Langer Druck auch in der runden Stiftpalette? | Nein – dort öffnet der lange Druck schon die Palette selbst und die Farben dienen der schnellen Wahl | Auch dort ersetzen: zwei Bedeutungen des langen Drucks an einer Stelle |
| 18 | Suche: Blättert die Eingabe schon beim Tippen? | Nein; die Eingabetaste zeigt die erste Fundstelle ab der gezeigten Seite, die Pfeile wechseln | Sofort zur ersten Fundstelle blättern – bei jedem Buchstaben spränge das Blatt |
| 19 | Zählt der Titel bei der Suche in der Notiz? | Nein, er ist in jeder Seite derselbe und nicht markierbar. Kommt die Notiz aus einem Treffer der Bibliothek, gilt deren Regel, bis das Suchwort geändert wird | Titel immer mitzählen – jedes Wort des Titels träfe alle Seiten |
| 20 | Wann endet die Suche? | „Suche schließen“, Suchknopf oder Tipp auf das Blatt; während der Eingabe blendet der erste Tipp nur die Tastatur aus | Nur über den Knopf – die Markierungen lägen beim Weiterschreiben im Weg |
| 21 | Suchknopf auf dem iPhone | Immer im Menü „Mehr“: Die obere Leiste des iPhone fasst die vorhandenen Knöpfe gerade so | Zusätzlicher Knopf in der Leiste – das System lagert dann andere Knöpfe aus |

### Schritt 0.2.4

| Nr. | Frage | Gewählt | Verworfen |
|---|---|---|---|
| 1 | Wo liegen Whiteboards in der Ablage? | In einem eigenen Ordner `Flaechen/` neben `Notizen/`; Version 0.2 übergeht ihn vollständig, die Formatversion bleibt 1 | Unter `Notizen/` mit neuer Art – 0.2 läse die Beschreibung, scheiterte an der unbekannten Art und könnte den Ordner beim Aufräumen anfassen |
| 2 | Wie groß ist eine Kachel? | 1024 Punkt: Ein Bildschirm des iPad berührt in natürlicher Größe höchstens sechs Kacheln, und eine dicht beschriebene Kachel bleibt eine kleine Datei | Kleinere Kacheln (mehr Dateien je Bildschirm, mehr Dateizugriffe beim Schieben) oder größere (zwei Geräte ändern öfter dieselbe Datei) |
| 3 | Zu welcher Kachel gehört ein Strich, der über Grenzen läuft? | Zu der Kachel seines ersten Punkts – eindeutig, ohne Rechnen über die Form, und beim Weiterschreiben ändert sich die Zuordnung nicht | Kachel des Mittelpunkts oder der größten Überdeckung: Ein verlängerter oder teilweise radierter Strich spränge in eine andere Datei |
| 4 | Wie „wächst“ die Fläche? | Sie ist von Anfang an ganz da (65 536 Punkt in jede Richtung); belegt ist, was beschrieben wurde. Niemand muss etwas tun, und kein Strich verschiebt je seine Koordinaten | Fläche bei Bedarf vergrößern und den Inhalt verschieben – jede Vergrößerung nach links oder oben änderte die Koordinaten aller Striche und damit alle Dateien |
| 5 | Was geschieht am äußersten Rand der Fläche? | Der Ausschnitt hält dort an; ein Strich darüber hinaus zählt zur Randkachel | Unbegrenzte Fläche – PencilKit verliert bei sehr großen Koordinaten Genauigkeit |
| 6 | Welcher Hintergrund für ein neues Whiteboard? | Blank; wählbar im Formular und im Menü der Fläche | Die Lineatur der letzten Notiz übernehmen – „liniert“ gibt es auf dem Whiteboard nicht |
| 7 | Welche Zoomstufen? | Von der Gesamtansicht (mindestens bis 25 %, bei großen Flächen bis 2 %) bis 400 %; „Alles zeigen“ vergrößert nie über 100 % | Feste Stufen – beim Spreizen spränge die Ansicht |
| 8 | Was merkt sich das Gerät? | Den zuletzt gezeigten Ausschnitt je Whiteboard und ob die Übersicht eingeblendet ist; in den Einstellungen des Geräts | In der Ablage – zwei Geräte überschrieben einander den Ausschnitt |
| 9 | Eigene Rückgängig-Folge statt der von PencilKit? | Eigene Folge aus hinzugekommenen und verschwundenen Strichen; sie bleibt gültig, wenn Kacheln geladen oder freigegeben werden | Die Folge von PencilKit: Sie merkt sich ganze Zeichnungen und brächte freigegebene Kacheln als leer zurück |
| 10 | Beobachtet ein geöffnetes Whiteboard seinen Ordner? | Nein. Geschrieben wird nur über den bekannten Stand, sonst wird zusammengeführt; fremde Änderungen erscheinen beim Nachladen und beim nächsten Öffnen | Den Beobachter der Notiz erweitern – der Auftrag schließt Änderungen am Abgleich aus, und er funktioniert auf echten Geräten nicht (SW-8) |
| 11 | Wie findet die App die Kacheln eines Ausschnitts, ohne alle Zeichnungen zu laden? | Kleine Datei `kachel.json` je Kachel mit Zahl und Ausdehnung der Striche; fehlt sie, gilt die Kachel samt einer Kachelbreite ringsum als belegt, und die Angaben entstehen beim Laden neu | Ein Verzeichnis aller Kacheln in einer Datei – jede Änderung irgendwo schriebe dieselbe Datei, zwei Geräte kämen sich ständig in die Quere |
| 12 | Wo steht der belegte Bereich? | In `flaeche.json`, wie der Auftrag verlangt; gerechnet wird beim Öffnen aus den Angaben der Kacheln und den Elementen, die Angabe in der Beschreibung wird beim Speichern daraus berichtigt | Nur aus der Angabe lesen – nach einem Zusammenführen zweier Geräte kann sie veraltet sein |
| 13 | Worauf zeigt ein Suchtreffer? | Auf die erste Fundstelle in natürlicher Größe, alle Fundstellen markiert; ein Tipp auf die Fläche nimmt die Markierungen weg | Die Suchleiste der Notiz mit Zähler und Pfeilen – sie rechnet in Seiten |
| 14 | Wie groß wird das PDF? | Belegter Bereich mit 36 Punkt Rand in natürlicher Größe; über 14 400 Punkt Kantenlänge verkleinert | Auf A4 einpassen – ein großes Whiteboard würde unleserlich klein |
| 15 | Wie kommt die Handschrift ins PDF? | Als Bild in Stücken von höchstens 1024 Punkt, in dreifacher Auflösung; bei sehr großen Flächen sinkt die Auflösung, damit der Speicher reicht | Alles in einem Bild – bei großen Flächen reicht der Speicher nicht |
| 16 | Langer Druck auf dem iPhone | Nichts: Er öffnete die Stiftpalette, und Stifte gibt es dort nicht | Die Palette trotzdem zeigen |
| 17 | Eintrag „Aufträge“ und Einträge der Palette | Auf dem Whiteboard ausgeblendet; die Palette behält Größe und Anordnung | Eine zweite Palette nur für das Whiteboard |
| 18 | Wo steht das Whiteboard in der Seitenleiste? | Eigener Bereich „Whiteboards“ unter „Lose Notizen“; in „Alle Notizen“ stehen alle Arten gemischt | Nur gemischt – die Arten ließen sich nicht mehr getrennt ansehen |

### Schritt 0.2.5

| Nr. | Frage | Gewählt | Verworfen |
|---|---|---|---|
| 1 | Wo liegen die Knoten? | Im Ordner der Fläche unter `Knoten/`, eine Datei je Knoten; die Mindmap ist eine Fläche mit der Art „mindmap“ und erbt Ablage, Kacheln, Elemente, Vorschaubild und Export | Eigener Ordner neben `Flaechen/` – alles, was das Whiteboard schon kann, wäre ein zweites Mal zu bauen und zu prüfen |
| 2 | Woran erkennt die App das Thema? | Am fehlenden Elternknoten; beim Anlegen trägt es die Kennung der Mindmap | Nur an der Kennung der Mindmap – eine duplizierte Mindmap hat eine neue Kennung und verlöre ihr Thema |
| 3 | Was bedeutet die Lage eines Knotens? | Versatz zum Elternknoten; ohne Lage ordnet die App selbsttätig an | Feste Orte auf der Fläche für alle Knoten: Jede selbsttätige Anordnung schriebe alle Dateien neu, und zwei Geräte änderten ständig dieselben Dateien |
| 4 | Wann werden beim Lesen aufgelöste Verweise geschrieben? | Erst mit der nächsten Änderung des Knotens | Sofort beim Öffnen – Ansehen änderte Dateien, und zwei Geräte reparierten gegeneinander |
| 5 | Wie verteilen sich die Hauptäste? | Auf beide Seiten, so dass die Höhen möglichst gleich sind; die Reihenfolge bleibt | Abwechselnd rechts und links – ein großer Ast machte eine Seite viel höher |
| 6 | Welche Farbe bekommt ein neuer Hauptast? | Die unter den Hauptästen seltenste Kennfarbe, in fester Reihenfolge | Fortlaufend nach der Zahl der Äste – nach dem Löschen eines Asts stünden zwei gleichfarbige nebeneinander |
| 7 | Wie werden Knoten bedient, wenn darunter gezeichnet werden kann? | Ein Erkenner, der allen anderen Gesten vorgeht und nur Berührungen auf Knoten annimmt; auf Knoten zeichnen Stift und Finger nicht | Ein eigener Modus „Knoten bearbeiten“ – jeder Wechsel zwischen Schreiben und Knoten kostete einen Tipp |
| 8 | Wie beginnt die Texteingabe? | Neuer Knoten: sofort. Vorhandener Knoten: Tipp auf den gewählten Knoten oder „Text bearbeiten“ | Doppeltipp – er verzögerte jeden einfachen Tipp um die Wartezeit auf den zweiten |
| 9 | Was tut die Eingabetaste im leeren neuen Knoten? | Sie beendet die Reihe; der leere Knoten verschwindet | Weitere leere Knoten anlegen – wer die Taste zweimal drückt, bekäme leere Knoten, die er einzeln löschen müsste |
| 10 | Wie zählen Anlegen und erster Text für „Rückgängig“? | Als ein Schritt, solange kein anderer Schritt dazwischenkam | Zwei Schritte – nach „Rückgängig“ bliebe ein leerer Knoten stehen |
| 11 | Eine Folge für „Rückgängig“ oder zwei? | Eine gemeinsame für Knoten und freie Handschrift, in der Reihenfolge der Änderungen | Je eine eigene – „Rückgängig“ nähme nicht das zuletzt Getane zurück |
| 12 | Wie kommt Handschrift in einen Knoten? | Über ein Schreibfeld mit eigener Fläche; im Knoten steht sie verkleinert | Direkt im Knoten schreiben – auf einem Knoten in Lesegröße ist kein Platz zum Schreiben, und jede Berührung wäre zugleich Wählen, Ziehen oder Schreiben |
| 13 | Text und Handschrift zugleich? | Ja, die Handschrift steht über dem Text | Entweder–oder – eine Skizze ließe sich nicht beschriften |
| 14 | Lässt sich das Schreibfeld wegwischen? | Nein, nur „Abbrechen“ oder „Fertig“ | Wegwischen erlauben – beim Schreiben nahe am Rand ginge Geschriebenes verloren |
| 15 | Was geschieht mit einer von Hand gesetzten Lage beim Umhängen? | Sie verfällt; der Knoten reiht sich am Ziel ein | Behalten – der Versatz zum alten Elternknoten zeigte am neuen irgendwohin |
| 16 | Darf ein Knoten auf seinen bisherigen Elternknoten gezogen werden? | Nein, dort wird er nur verschoben | Als „Umhängen“ werten – die von Hand gesetzte Lage verfiele ohne erkennbaren Grund |
| 17 | Rückfrage beim Löschen | Nur bei Knoten mit Unterpunkten, mit deren Zahl | Immer fragen – das Löschen eines einzelnen Knotens ist mit „Rückgängig“ sofort zurückzunehmen |
| 18 | Wohin führt „Als Text kopieren“? | In die Zwischenablage, mit Hinweis | Teilen-Blatt – der Auftrag nennt Kopieren; Einfügen in andere Apps ist der kürzeste Weg |
| 19 | Folgt der Titel dem Thema? | Ja, solange beide gleich lauteten | Immer – ein in der Bibliothek vergebener Titel ginge verloren; nie – nach dem Umbenennen des Themas hieße die Karte anders als die Mindmap |
| 20 | Was zeigt ein Suchtreffer in einem eingeklappten Ast? | Der nächste sichtbare Knoten darüber wird markiert; der Ast bleibt eingeklappt | Ausklappen – das änderte die Mindmap (und ihre Datei) durch bloßes Suchen |
| 21 | Wie stehen eingeklappte Äste in Vorschaubild und PDF? | Eingeklappt, mit Zähler – wie am Bildschirm | Für den Export ausklappen – das PDF zeigte etwas anderes als die Mindmap |
| 22 | Übernimmt die geöffnete Mindmap Änderungen anderer Geräte? | Beim Zurückkehren in den Vordergrund, je Knoten nach jüngerem Stand | Laufendes Beobachten – das wäre ein Umbau des Abgleichs, den der Auftrag für 0.3 ausschließt |
| 23 | Wo steht die Mindmap in der Seitenleiste? | Eigener Bereich „Mindmaps“ unter „Whiteboards“ | Mit den Whiteboards in einem Bereich – die Arten ließen sich nicht getrennt ansehen |
| 24 | Was tut eine Berührung neben den Knoten, während getippt wird? | Sie beendet nur die Eingabe; der Knoten bleibt gewählt | Zugleich zeichnen oder die Auswahl aufheben – wer neben das Eingabefeld tippt, hinterließe einen Punkt auf der Fläche |
| 25 | Gibt es „Rückgängig“ auf dem iPhone? | Ja, in der Mindmap: Knoten lassen sich dort anlegen, ändern und samt Ast löschen | Wie in Notiz und Whiteboard auf dem iPhone weglassen – dort gibt es nichts Gezeichnetes zurückzunehmen, in der Mindmap aber ginge ein versehentlich gelöschter Ast verloren |
| 26 | Was tut der Tipp, der auf dem iPad die Farbwahl schließt? | Er schließt nur die Farbwahl; der Knoten bleibt gewählt | Die Auswahl aufheben wie jeder Tipp neben die Knoten – mit ihr verschwände die Leiste, und wer eine zweite Farbe probieren will, müsste den Knoten neu wählen |

### Schritt 0.2.6

| Nr. | Frage | Gewählt | Verworfen |
|---|---|---|---|
| 1 | Wie werden Vorlagen beschrieben? | Als Folge von Grundformen (Linienzug, Vieleck, Rechteck, Ellipse/Bogen, weiche Kurve) in einem Zeichenfeld von 100 × 100 Einheiten | Abgelegte PencilKit-Zeichnungen – nicht lesbar, nicht prüfbar, an eine Größe gebunden; SVG – ein Format, das weit mehr zulässt, als geprüft werden kann |
| 2 | Wo stehen die Namen und Hinweise? | In der Vorlagendatei, deutsch und englisch je Vorlage und je Strich | In der Texttabelle der App – über 350 weitere Texte, deren Zuordnung zu den Strichen das Werkzeug nicht prüfen könnte |
| 3 | Wie viele Vorlagen? | 94 in sechs Gruppen (verlangt: 60, je Gruppe 8) | Genau das Verlangte – beim Aussortieren nach der Sichtprüfung auf echten Geräten bliebe kein Spielraum |
| 4 | Was hält der Übungsstand fest? | Die Zeitpunkte der Markierungen und den des letzten Zurücksetzens | Nur eine Zahl – zwei Geräte, die beide zählen, lassen sich dann nicht ohne Verlust oder Doppelzählung zusammenführen |
| 5 | Lässt sich der Übungsstand zurücksetzen? | Ja, je Vorlage über „Mehr“; ältere Markierungen anderer Geräte kommen danach nicht zurück | Kein Zurücksetzen – ein versehentliches „Geübt“ bliebe für immer stehen |
| 6 | Welche Zeichen dürfen Kennungen haben? | Kleinbuchstaben a–z und Ziffern | Auch Bindestriche – „pfeil-rechts.json“ wäre von der Konfliktkopie einer Vorlage „pfeil“ nicht zu unterscheiden |
| 7 | Wie gliedert sich der Bereich? | Gruppen als Karten, darin das Raster; die Suche geht über alle Gruppen | Ein einziges langes Raster mit Zwischenüberschriften – auf dem iPhone über zehn Bildschirme lang |
| 8 | Wie rückt beim Durchpausen der nächste Strich vor? | Mit jedem gezeichneten Strich, ohne die Güte zu beurteilen | Vergleich des Strichs mit der Vorlage – das wäre eine Bewertung, die der Auftrag ausschließt, und sie stört, wer einen Strich in zwei Zügen zeichnet |
| 9 | Womit wird im Zeichenfeld gezeichnet? | Mit dem in der Stiftleiste gewählten Stift des Geräts, mit Stift und Finger | Eigene Stiftwahl im Bereich – eine zweite Stiftleiste für eine Übung; nur Apple Pencil – auf dem iPhone ließe sich nicht üben |
| 10 | Was geschieht bei „In eine Notiz übernehmen“? | Eine lose Notiz mit dem Namen der Vorlage auf leerem Blatt entsteht; die Übung bleibt offen und nennt den Titel | Sofort in die Notiz wechseln – wer weiterüben will, müsste zurückfinden |
| 11 | Welche Zeichnung wird übernommen? | Die des gerade gezeigten Zeichenfelds (Durchpausen oder Frei üben); bei „Schritt für Schritt“ ist der Eintrag ausgegraut | Die Vorlage selbst – dafür gibt es „Einfügen › Symbol“ |
| 12 | Wie groß und wo wird ein Symbol eingefügt? | 160 Punkt Seitenlänge, Mitte des sichtbaren Ausschnitts – wie Textfelder und Bilder | Größe vor dem Einfügen wählen – ein weiterer Dialog; die Striche lassen sich danach mit dem Lasso verschieben |
| 13 | In welcher Tinte kommt ein Symbol? | Art, Farbe und Stärke des gewählten Stifts, auch wenn gerade Radierer oder Lasso gewählt ist | Immer schwarzer Stift – der Auftrag verlangt die gewählte Farbe und Stärke |
| 14 | Wie wird das Symbol ein einziger Schritt für „Rückgängig“? | Alle Striche kommen in einer Änderung der Zeichnung hinzu | Strich für Strich einfügen – „Rückgängig“ nähme nur den letzten Strich |
| 15 | Wie kommt der Bereich in die Seitenleiste? | Als eigener Bereich der Bibliothek (`LibrarySection.sketching`) ohne Notizen | Eigene Auswahl neben der Liste – zwei Auswahlen in einer Seitenleiste, die sich gegenseitig aufheben müssten |
| 16 | Wo steht die Meldung nach dem Ablegen als Notiz? | Als Zeile unter dem Zeichenfeld | Als Hinweisfenster – es unterbräche die Übung für eine Mitteilung, die keine Antwort braucht |
| 17 | Wie nimmt man auf dem iPhone ein eingefügtes Symbol wieder weg? | „Rückgängig“ und „Wiederholen“ stehen auf dem iPhone jetzt auch in Notiz und Whiteboard in der Leiste | Symbole auf dem iPhone nur einfügen, nicht zurücknehmen können – ohne Radierer und Lasso bliebe ein versehentlich eingefügtes Symbol bis zum iPad stehen |

### Nachtrag 0.3.1

| Nr. | Frage | Gewählt | Verworfen |
|---|---|---|---|
| N1 | Wohin kommt ein neues Textfeld oder Bild, wenn an der Stelle schon eines liegt? | 28 Punkt nach rechts unten versetzt, bis die Ecke frei ist – beide bleiben sichtbar und einzeln antippbar | An derselben Stelle lassen – das vorige Element wäre verdeckt und nur nach Wegschieben des neuen erreichbar |
| N2 | Was geschieht mit der Tastatur, wenn die Farbauswahl am Textfeld aufgeht? | Die Eingabe endet, die Tastatur verschwindet, das Textfeld bleibt gewählt | Tastatur stehen lassen – auf 11-Zoll-iPads verdeckt sie die Farbauswahl; die Auswahl als Blatt über allem zeigen – auf großen iPads unnötig schwer |
| N3 | Wie heißt der Stand nach der Korrektur? | Marke `v0.3.1`, Version 0.3, Build 10; die Marke `v0.3` bleibt unverändert stehen | Die übertragene Marke `v0.3` versetzen – eine veröffentlichte Marke würde nachträglich etwas anderes bedeuten |

## Bekannte Grenzen

- **Abgleich zwischen Geräten:** Die Übernahme von Änderungen eines anderen Geräts in die geöffnete Notiz funktioniert auf echten Geräten nicht (Befund aus dem Test von 0.2, SW-8). Version 0.3 ändert daran nichts; die Tests im Simulator belegen dieses Verhalten nicht. Whiteboard, Mindmap und Übungsstand nutzen den vorhandenen Mechanismus der Ablage (Konfliktkopien zusammenführen) und sind zwischen echten Geräten ungeprüft.

- Die Abdeckungsprüfung sieht, ob eine Funktion lief, nicht, ob ihr Ergebnis geprüft wurde. Für Dialoge schließt das Dialogverzeichnis diese Lücke nur so weit, wie die Wirkung im Test geprüft wird; das Werkzeug kann das nicht selbst beurteilen.
- Das Dialogverzeichnis erkennt Dialoge an den Aufrufen im Quelltext. Ein Dialog, der auf einem anderen Weg entsteht (eigene Ansicht über allem), wird nur gefunden, wenn sein Name unter `eigeneDialoge` steht.

- Veraltete Vorschaubilder erkennt ein Gerät an Änderungszeitpunkten. Setzt ein Cloud-Anbieter beim Herunterladen eigene Zeitpunkte, zeichnet das Gerät im Zweifel einmal zu viel; zu wenig kann es nur zeichnen, wenn der Anbieter einer geänderten Datei einen älteren Zeitpunkt gibt als dem Vorschaubild.
- Nachgezeichnet wird beim Einblenden der Seitenübersicht und in der Bibliothek für lose Notizen. Eine Seite, deren Handschrift erst danach vom anderen Gerät ankommt, bekommt ihr Vorschaubild beim nächsten Einblenden.

- Die zuletzt gezeigte Seite und der Farbspeicher gelten je Gerät. Ein anderes Gerät öffnet dieselbe Notiz an seiner eigenen Stelle und zeigt seine eigenen Farben.
- Die Auftragsliste liest die Aufträge beim Einblenden und nach jeder eigenen Änderung. Ein Auftrag, den ein anderes Gerät anlegt, während die Liste zu sehen ist, erscheint erst beim nächsten Einblenden.
- Die Schreibschrift der Auftragsliste ist eine Schrift des Systems. Fehlt sie auf einem Gerät, steht die Liste in der Systemschrift.
- Suche in der Notiz: Seiten, deren Handschrift noch nicht erkannt ist, werden erst nach dem Nacherkennen gezählt; bei langen Notizen kann der Zähler deshalb kurz nach dem Öffnen der Suche noch steigen.

- Whiteboard: Das geöffnete Whiteboard beobachtet seinen Ordner nicht. Änderungen anderer Geräte erscheinen beim Nachladen von Kacheln, beim nächsten Speichern (dann wird zusammengeführt) und nach dem erneuten Öffnen. Der Abgleich zwischen echten Geräten ist wie bei Notizen ungeprüft (SW-8, geplant für 0.4).
- Whiteboard: Lupenleiste und Aufträge gibt es dort nicht (Auftrag); die Stiftpalette zeigt die Einträge für Aufträge nicht.
- Whiteboard: Ein Strich gehört ungeteilt zur Kachel seines ersten Punkts; ein sehr langer Strich wird erst sichtbar, wenn diese Kachel in den Ladebereich reicht (die Reichweite jeder Kachel ist dafür abgelegt).
- Whiteboard: Die Fläche endet 65 536 Punkt vom Ursprung; der Ausschnitt hält dort an.
- Whiteboard: Die Leistung ist mit einer erzeugten Fläche im Simulator gemessen, nicht mit echter Handschrift auf echten Geräten.
- Whiteboard: Sehr große Flächen werden im PDF verkleinert (über 14 400 Punkt Kantenlänge) und in geringerer Auflösung gezeichnet.

- Mindmap: Beim Verschieben eines Knotens an den Rand des Bildschirms wandert der Ausschnitt nicht mit; wer weiter ziehen will, legt den Knoten ab, verschiebt die Fläche und zieht erneut.
- Mindmap: Die geöffnete Mindmap übernimmt Änderungen anderer Geräte erst, wenn die App wieder nach vorn kommt oder die Mindmap neu geöffnet wird (kein laufendes Beobachten, siehe Whiteboard).
- Mindmap: Handschrift in Knoten entsteht nur auf dem iPad; das iPhone zeigt sie.
- Mindmap: Die selbsttätige Anordnung berücksichtigt freie Handschrift, Textfelder und Bilder nicht; ein wachsender Ast kann über sie zu liegen kommen (Knoten liegen über der Handschrift).
- Mindmap: Ein von Hand verschobener Ast wird von der selbsttätigen Anordnung der übrigen Knoten nicht umgangen; er kann andere Knoten überdecken, bis er verschoben oder „Neu anordnen“ gewählt wird.
- Mindmap: Das Titelfeld der Bibliothek ändert den Text des Themas nicht (nur umgekehrt folgt der Titel dem Thema).

- Zeichnen lernen: Die Güte der Vorlagen ist am Übersichtsbogen und im Simulator geprüft, nicht mit dem Apple Pencil auf echten Geräten (siehe Prüfliste).
- Zeichnen lernen: Beim Durchpausen zählt jeder gezeichnete Strich als ein Schritt der Vorlage, gleich wo und wie er gezeichnet wurde; wer einen Strich der Vorlage in zwei Zügen zeichnet, ist der Hervorhebung einen Schritt voraus.
- Zeichnen lernen: Dreht man das Gerät während einer Übung, behält die Zeichnung ihre Größe; passt das Zeichenfeld danach nicht mehr dazu, hilft „Leeren“.
- Zeichnen lernen: Im Zeichenfeld gibt es kein „Rückgängig“ für einzelne Striche, nur „Leeren“.
- Zeichnen lernen: Der Übungsstand wird beim Öffnen des Bereichs gelesen; Markierungen eines anderen Geräts erscheinen erst danach (kein laufendes Beobachten).
- Symbole werden in fester Größe eingefügt (160 Punkt); danach lassen sie sich verschieben, aber nicht vergrößern oder verkleinern – das Lasso von PencilKit skaliert nicht.

## Prüfliste für echte Geräte

Was der Simulator nicht belegen kann. Je Punkt: was zu tun ist und was zu erwarten ist. Die Prüfliste der Version 0.2 gilt weiter; hier steht, was mit 0.3 hinzukommt.

### Ausnahmen der Abdeckungsprüfung und des Dialogverzeichnisses (0.2.1)

| Nr. | Tun | Erwartet |
|---|---|---|
| 1 | Im Editor (iPad) am Apple Pencil doppelt tippen; in den Einstellungen die Belegung ändern und erneut tippen | Es geschieht, was unter „Apple Pencil – Doppeltippen“ gewählt ist (Vorgabe: Wechsel zwischen Stift und Radierer) |
| 2 | Apple Pencil Pro drücken | Es geschieht, was unter „Apple Pencil – Drücken“ gewählt ist (Vorgabe: Stiftpalette zeigen) |
| 3 | „Einfügen“ → „Bild aus Fotos“, ein Foto wählen | Das Bild liegt auf der Seite, lässt sich verschieben und in der Größe ändern |
| 4 | „Mehr“ → „Als PDF exportieren“; im Teilen-Blatt „In Dateien sichern“ und ein weiteres Ziel (Mail, AirDrop) wählen | Die PDF-Datei kommt vollständig an; nach dem Schließen des Blatts ist der Editor unverändert |
| 5 | iPad in geteilter Ansicht (Schreibwerk schmal neben einer anderen App), Notiz öffnen, „Mehr“ → „Lupe“ | Die Lupenleiste erscheint; der Eintrag steht im Menü, solange die Leiste keinen Platz für den Knopf hat |

### Fehler aus dem Test von 0.2 (0.2.2)

| Nr. | Tun | Erwartet |
|---|---|---|
| 6 | Notizbuch mit mehreren Seiten, Seitenübersicht; gezeigt wird eine andere Seite als die, an der „Seite löschen“ gewählt wird (iPad und iPhone) | Die Rückfrage zeigt auf die gewählte Miniatur und nennt ihre Seitenzahl; diese Miniatur ist rot markiert; gelöscht wird sie |
| 7 | Seiten mit unterschiedlicher Lineatur anlegen (neue Seite, Lineatur ändern), Seitenübersicht ansehen | Jede Miniatur zeigt die Lineatur ihres Blatts, auch bei leeren Seiten und sofort nach dem Wechsel |
| 8 | Auf dem iPad in einem Notizbuch im Cloud-Ordner mehrere Seiten beschreiben; nach dem Abgleich dasselbe Notizbuch auf dem iPhone öffnen und die Seitenübersicht zeigen | Jede Miniatur zeigt die Handschrift ihrer Seite; keine beschriebene Seite erscheint leer |
| 9 | Wie Nr. 8, danach auf dem iPad eine Seite ändern und auf dem iPhone die Übersicht erneut zeigen | Die Miniatur der geänderten Seite zeigt den neuen Stand, sobald die Handschrift angekommen ist |

### Kleine Erweiterungen (0.2.3)

| Nr. | Tun | Erwartet |
|---|---|---|
| 10 | Im Editor (iPad) mit dem Apple Pencil lange auf das Blatt drücken; hell und dunkel | Die Stiftpalette erscheint an der Stelle des Drucks mit kurzer, federnder Bewegung, schwebt mit Schatten über dem Blatt und ist in beiden Darstellungen gut lesbar; Stifte, Farben, „Rückgängig“ und „Wiederholen“ lassen sich mit Finger und Stift sicher treffen |
| 11 | „Bewegung reduzieren“ einschalten (Einstellungen des Geräts) und die Stiftpalette öffnen | Die Palette blendet ein, ohne zu federn |
| 12 | Notizbuch mit Aufträgen und Delegationen auf mehreren Seiten öffnen, „Zur Auftragsliste“ | Die Liste steht vor Seite 1 in Schreibschrift auf den Linien des Papiers; Tipp auf eine Zeile blättert zur Seite und hebt das Zeichen hervor; Tipp auf das Zeichen öffnet das Fenster des Auftrags |
| 13 | „Mehr“ → „Als PDF exportieren“ mit und ohne „Auftragsliste im PDF“, in Dateien sichern und ansehen | Mit Schalter ist die Liste das erste Blatt des PDF, ohne fehlt sie; die Wahl steht beim nächsten Export noch |
| 14 | Stiftleiste (iPad, ganze Breite): Knopf der Lupe antippen | Die Lupenleiste erscheint, der Knopf ist hervorgehoben; in geteilter Ansicht steht die Lupe stattdessen im Menü „Mehr“ (siehe Nr. 5) |
| 15 | Textfeld wählen, lange auf eine Farbe seiner Leiste drücken, in der Farbauswahl des Systems Spektrum, Regler und Pipette nutzen | Die gewählte Farbe ersetzt diesen Platz im Farbspeicher – auch im Fenster der Stifte –, das Textfeld bekommt sie; andere Textfelder und Stifte behalten ihre Farbe |
| 16 | Notizbuch mit echter Handschrift auf mehreren Seiten, Suchknopf, ein geschriebenes Wort eingeben; Pfeile und Eingabetaste | Der Zähler nennt alle Fundstellen der Notiz, die Wörter sind auf jeder Seite markiert, die Pfeile wechseln über die Seiten hinweg im Kreis; beim Tippen wird nicht geblättert |
| 17 | Wie Nr. 16 auf dem iPhone mit Bildschirmtastatur | Suchfeld und Zähler bleiben über der Tastatur sichtbar; ein Tipp auf das Blatt blendet erst die Tastatur aus, der nächste beendet die Suche |
| 18 | Notizbuch auf Seite 3 von 5 verlassen, App beenden, neu starten, Notizbuch öffnen | Es erscheint Seite 3; ein Notizbuch, das auf diesem Gerät noch nie offen war, zeigt die letzte Seite |
| 19 | Englische Oberfläche: Stiftpalette, Auftragsliste, Suche in der Notiz, Farbauswahl | Alle neuen Texte sind englisch und nirgends abgeschnitten |

### Whiteboard (0.2.4)

- Schreiben mit dem Apple Pencil an beliebiger Stelle, auch weit vom Ursprung: Schreibgefühl, Handballen, Verschieben und Zoomen mit zwei Fingern während des Schreibens.
- Formenerkennung (Stift am Strichende ruhen lassen), Radierer, Lasso und Lineal auf der Fläche; „Rückgängig“ und „Wiederherstellen“ über Leiste, Gesten und Tastatur.
- Langer Druck öffnet die Stiftpalette an der Stelle, ohne Einträge für Aufträge; Doppeltipp und Drücken am Apple Pencil.
- Großes Whiteboard mit echter Handschrift: Öffnen, Verschieben, Gesamtansicht und Rückkehr ins Detail bleiben flüssig; Speicher bleibt im Rahmen (Zahlen des Simulators nachmessen).
- Kleine Übersicht: Lage des Ausschnitts, Tippen und Ziehen in der Übersicht.
- Textfelder und Bilder auf der Fläche; Bild aus Fotos und aus Dateien.
- Suche in der Bibliothek mit echter Handschrift: Treffer öffnet das Whiteboard an der Fundstelle.
- Export als PDF und Teilen: Lesbarkeit, Größe des Blatts, Hintergrund.
- Zwei Geräte über einen Cloud-Ordner: an verschiedenen Stellen und in derselben Kachel schreiben – nichts geht verloren, keine Konfliktkopie bleibt liegen.
- Ablage mit Whiteboard in Version 0.2 öffnen (TestFlight-Build 8): Notizen bleiben bedienbar, das Whiteboard bleibt unberührt.
- Englische Oberfläche des Whiteboards am Bildschirm.

### Mindmap (0.2.5)

- Knoten mit dem Apple Pencil antippen, ziehen und umhängen; auf Knoten darf dabei kein Strich entstehen, neben den Knoten muss der Stift sofort schreiben.
- Schreibfeld für die Handschrift eines Knotens mit dem Apple Pencil: Schreibgefühl, Handballen, „Rückgängig“ und „Leeren“; Lesbarkeit der verkleinerten Handschrift im Knoten.
- Erkennung echter Handschrift in Knoten: Suche in der Bibliothek, Treffer öffnet am Knoten.
- Angeschlossene Tastatur: Tabulator, Eingabetaste und Löschtaste bei gewähltem Knoten und im Eingabefeld; Bildschirmtastatur: Der getippte Knoten bleibt über der Tastatur sichtbar.
- Größere Mindmap (über 100 Knoten): Tippen, Verschieben und Zoomen bleiben flüssig.
- Zwei Geräte über einen Cloud-Ordner: Knoten auf beiden Geräten ändern, App nach vorn holen – je Knoten gilt der jüngere Stand, keine Konfliktkopie bleibt liegen.
- „Als Text kopieren“ und Einfügen in eine andere App (Einrückung mit Tabulatoren).
- Englische Oberfläche der Mindmap am Bildschirm.

### Zeichnen lernen (0.2.6)

- Güte der Vorlagen: jede Gruppe im Raster und einige Vorlagen in der Übung ansehen (Übersichtsbogen als Gegenstück) – Proportionen, Reihenfolge der Striche, Verständlichkeit der Hinweise in beiden Sprachen.
- Durchpausen und Frei üben mit dem Apple Pencil: Schreibgefühl, Handballen, Strichstärke des gewählten Stifts; auf dem iPhone mit dem Finger.
- „Ablaufen lassen“: Tempo angenehm, hält am Ende an.
- „In eine Notiz übernehmen“: Die Zeichnung steht in der neuen losen Notiz an sinnvoller Stelle und in gleicher Größe.
- Symbol einfügen in Notiz, Whiteboard und Mindmap: Tinte des gewählten Stifts (auch Marker und Füller), danach radieren, mit dem Lasso verschieben, umfärben; „Rückgängig“ nimmt das ganze Symbol.
- Zwei Geräte über einen Cloud-Ordner: dieselbe Vorlage auf beiden als geübt markieren – nach dem Abgleich zählt jede Markierung einmal, keine Konfliktkopie bleibt liegen.
- Englische Oberfläche des Bereichs am Bildschirm.

### Nachtrag 0.3.1

- iPad mit 11 Zoll, Querformat, Bildschirmtastatur: Textfeld einfügen, tippen, lange auf eine Farbe der Leiste drücken – die Tastatur verschwindet, die Farbauswahl ist ganz zu sehen und bedienbar; nach dem Schließen ist das Textfeld noch gewählt.
- Mit angeschlossener Tastatur zwei Textfelder nacheinander einfügen, ohne das Blatt zu bewegen – das zweite liegt leicht versetzt, beide lassen sich einzeln antippen. Ebenso auf dem Whiteboard und mit Bildern.
- Die Prüfläufe laufen nur auf dem iPad Pro 13" und dem iPhone; andere iPad-Größen (11 Zoll, iPad mini) einmal von Hand durchgehen: Leisten, Fenster und Dialoge bei eingeblendeter Tastatur.

## Test auf echten Geräten (16.12.2026)

Version 0.3 wurde als Build 9 über TestFlight verteilt und auf iPad und iPhone getestet; der Nachtrag 0.3.1 (Build 10) war nicht Teil des Tests. Die Einträge des Auftrags gelten als abgenommen, soweit hier nichts anderes steht. Alle Befunde sind für Version 0.4 eingeplant.

### Nicht bestanden

| Backlog | Befund | Einordnung |
|---|---|---|
| SW-8, SW-34 | Der Abgleich zwischen iPhone und iPad funktioniert nicht. Ein auf dem iPhone angelegtes Notizbuch erscheint auf dem iPad nicht, auch nicht nach Beenden und Neustart der App, obwohl es beim Cloud-Anbieter liegt und dessen App die Dateien zeigt. Erst nachdem in den Einstellungen derselbe Ordner erneut gewählt wurde, erschien das Notizbuch. Vom iPad zum Mac kommen Änderungen an. | Nicht Teil von 0.3 (Auftrag, Abschnitt 1). Der Befund reicht weiter als der aus dem Test von 0.2: Betroffen ist nicht nur die geöffnete Notiz, sondern schon die Bibliothek. |
| SW-27 | iPhone: Die Seitenübersicht zeigt eine beschriebene Seite weiter leer. Bildschirmfotos hängen am Eintrag im Backlog. | Die in Schritt 0.2.2 angenommene Ursache (Vorschaubild fehlt oder ist veraltet) trifft nicht oder nicht allein zu; das Nachzeichnen durch den `PreviewRefresher` behebt den Fehler auf dem Gerät nicht. Ein Zusammenhang mit dem Abgleich ist möglich: Kommt die Handschrift der Seite auf dem iPhone nicht an, bleibt auch ein neu gezeichnetes Vorschaubild leer. |
| SW-31 | Die Stiftleiste überdeckt im Notizbuch den oberen Rand des Blatts. Das Blatt lässt sich nicht darunter hervorschieben; die Anzeige federt zurück. | Neu. |

### Geklärt: Lupe in der Stiftleiste

Im Test ließ sich die Lupe nur im Menü „Mehr“ einschalten (SW-21, SW-30). Das ist kein Fehler: Schritt 0.2.3 setzt den Knopf in die Stiftleiste, wenn `PenToolbar.hasRoomForLens` Platz meldet, sonst ins Menü „Mehr“. Dieses Verhalten ist gewünscht. Für 0.4 ändern sich Reihenfolge und Vorrang der Leiste:

- Die Lupe steht direkt vor dem Radierer, das Lineal rückt nach rechts direkt vor die Schnellauswahl (runde Stiftpalette).
- Wird die Leiste zu schmal, wird von rechts gekürzt: zuerst die Schnellauswahl, die über den langen Druck auf dem Blatt erreichbar ist, dann das Lineal, dann der nächste Knopf von rechts.
- Alles, was aus der Leiste verschwindet, steht im Menü „Mehr“.

Damit ist Entscheidung 13 zu Schritt 0.2.3 („Was heißt: wenn dort Platz ist?“) im Grundsatz bestätigt und in der Reihenfolge überholt.

### Wünsche aus dem Test

- Bild auf dem Einband des Notizbuchs: über dem Titel eine beliebige Grafik oder ein Bild (SW-28).
- Reihenfolge der Stifte durch Drücken, Halten und Verschieben ändern (SW-29).
- Erkannten Text der Handschrift zur Kontrolle ansehen und kopieren, ohne dauerhafte Anzeige (SW-32).
- Kleine Übersicht der Mindmap als Miniaturansicht, zur besseren Orientierung (SW-33).
- Eigene Bildersammlung in „Zeichnen lernen“ ergänzen (SW-35).
- Zeichen der Aufträge in gemalter Form (SW-36).
- Mindmap: im Knoten auch ein Bild (SW-37).
- Symbol einfügen: Ein Tipp auf das Blatt bestimmt den Ort; heute kommt das Symbol immer in die Mitte des Ausschnitts und kann über vorhandenem Text liegen (SW-38).
- Auswahl mit dem Lasso: auch die Größe ändern, nicht nur verschieben, löschen und duplizieren (SW-39).

### Entscheidungen zur Bestätigung

Die Liste der Entscheidungen ist bestätigt (16.12.2026). Einzeln angesehen und bestätigt: Handschrift im Knoten der Mindmap über ein Schreibfeld (0.2.5, Nr. 12), die Auftragsliste als gemerkte Seite (0.2.3, Nr. 6), kein Blättern beim Tippen in der Suche (0.2.3, Nr. 18). Durch Einträge für 0.4 überholt: Reihenfolge der Stiftleiste (0.2.3, Nr. 13; SW-21), Ort und feste Größe eingefügter Symbole (0.2.6, Nr. 12; SW-38, SW-39).

### Ansatz für den Abgleich in 0.4

Stand einer Durchsicht des Quelltexts, noch nicht belegt:

- **Auf iPad und iPhone sieht die App nur eine lokale Kopie des Ordners,** die der Dateianbieter des Cloud-Dienstes auffrischt, wenn das System ihn dazu veranlasst. Auf dem Mac gleicht das Programm des Anbieters den Ordner selbst laufend ab; dass Änderungen dort ankommen, belegt nur den Weg zum Anbieter.
- **Die App veranlasst das Auffrischen kaum.** `FileAccess` liest Ordner und Dateistände unkoordiniert (`contentsOfDirectory`, `enumerator`, `fileExists`); das zeigt nur, was schon lokal liegt. Koordiniert gelesen wird erst die einzelne Datei, und davor steht eine unkoordinierte Prüfung, ob sie vorhanden ist – eine Datei, die das Gerät noch nicht kennt, wird so nie angefordert. Auch die Prüfung alle drei Sekunden vergleicht nur lokale Stände.
- **Beobachtet wird nur der Ordner der geöffneten Notiz** (`NoteWatcher`), die Bibliothek nicht.
- **Die Beobachtung aus dem Test passt dazu:** Die erneute Wahl desselben Ordners brachte das fehlende Notizbuch. Die Dateien waren also beim Anbieter vorhanden; erst die Ordnerwahl hat das Auffrischen der lokalen Kopie ausgelöst.

Die Suche trennt drei Stufen: Liegt die Datei in der lokalen Kopie (Transport)? Bemerkt die App sie (Erkennen)? Wird sie richtig zusammengeführt oder vom eigenen Stand überschrieben (Übernehmen)? Der Simulator kann das nicht nachstellen, weil dort kein Dateianbieter eines Cloud-Dienstes läuft. Vorgesehen sind deshalb ein Abgleichprotokoll in der App, das je Stufe zeigt, was wann gesehen, gelesen und übernommen wurde, und eine Zwischenprüfung mit der iPad-App auf dem Mac gegen einen echten Cloud-Ordner (belegt Erkennen und Übernehmen, nicht den Transport auf iPad und iPhone).
