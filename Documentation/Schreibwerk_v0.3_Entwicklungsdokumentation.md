# Schreibwerk v0.3 – Entwicklungsdokumentation

Stand: 15.12.2026. Version 0.3 „Testbefunde, Whiteboard, Mindmap und Zeichnen lernen“ entsteht in Zwischenschritten; jeder Schritt wird auf iPad- und iPhone-Simulator geprüft und markiert. Die letzte Marke ist der Abnahmestand.

**Fertig und markiert:** siehe Tabelle „Zwischenschritte“, Spalte „Stand“.
**Noch offen:** alle Schritte ohne Marke.

Das Dokument endet mit den Entscheidungen, die der Auftrag offenließ und die auf Bestätigung warten, den bekannten Grenzen und der Prüfliste für echte Geräte.

## Zwischenschritte

| Marke | Inhalt | Auftrag | Stand |
|---|---|---|---|
| `v0.2.1` | Prüfung der Testabdeckung: Abdeckung je Datei und je Funktion, Dialogverzeichnis | 2 | fertig, markiert |
| `v0.2.2` | Fehler: Seite löschen in der Übersicht, Papier der Miniaturen, Vorschauen auf dem iPhone | 3.1–3.3 | fertig, markiert |
| `v0.2.3` | Kleine Erweiterungen: Stiftpalette, Auftragsliste als erste Seite, Lupe in der Stiftleiste, Farben der Textfelder, Suche in der Notiz, zuletzt gezeigte Seite | 3.4–3.9 | offen |
| `v0.2.4` | Whiteboard | 4 | offen |
| `v0.2.5` | Mindmap | 5 | offen |
| `v0.2.6` | Zeichnen lernen | 6 | offen |
| `v0.3` | Abschluss: Versionsnummer, Gesamtprüfung, Dokumentation | 7 | offen |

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

## Bekannte Grenzen

- Die Abdeckungsprüfung sieht, ob eine Funktion lief, nicht, ob ihr Ergebnis geprüft wurde. Für Dialoge schließt das Dialogverzeichnis diese Lücke nur so weit, wie die Wirkung im Test geprüft wird; das Werkzeug kann das nicht selbst beurteilen.
- Das Dialogverzeichnis erkennt Dialoge an den Aufrufen im Quelltext. Ein Dialog, der auf einem anderen Weg entsteht (eigene Ansicht über allem), wird nur gefunden, wenn sein Name unter `eigeneDialoge` steht.

- Veraltete Vorschaubilder erkennt ein Gerät an Änderungszeitpunkten. Setzt ein Cloud-Anbieter beim Herunterladen eigene Zeitpunkte, zeichnet das Gerät im Zweifel einmal zu viel; zu wenig kann es nur zeichnen, wenn der Anbieter einer geänderten Datei einen älteren Zeitpunkt gibt als dem Vorschaubild.
- Nachgezeichnet wird beim Einblenden der Seitenübersicht und in der Bibliothek für lose Notizen. Eine Seite, deren Handschrift erst danach vom anderen Gerät ankommt, bekommt ihr Vorschaubild beim nächsten Einblenden.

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
