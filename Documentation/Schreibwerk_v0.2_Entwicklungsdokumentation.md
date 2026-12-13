# Schreibwerk v0.2 – Entwicklungsdokumentation

Stand: 13.12.2026. Version 0.2 „Testbefunde und Erweiterungen“ entsteht in Zwischenschritten; jeder Schritt ist auf iPad und iPhone geprüft und markiert. Dieses Dokument fasst alle Schritte zusammen.

## Zwischenschritte

| Marke | Inhalt | Auftrag |
|---|---|---|
| `v0.1.1` | Geöffnete Notiz übernimmt Änderungen anderer Geräte | 2.1 |
| `v0.1.2` | Hinweis zum Cloud-Anbieter, „Über Schreibwerk“, App-Symbol, Sperre | 2.2–2.5 |
| `v0.1.3` | Suchtreffer hervorheben | 2.6 |
| `v0.1.4` | Seitenübersicht als Leiste oder Raster | 2.7 |
| `v0.1.5` | Auftragsliste: Aufträge und Delegationen in Notizen | 2.8 |

## Schritt 0.1.1 – Geöffnete Notiz übernimmt Änderungen anderer Geräte

### Was sich ändert

Bisher las der Editor eine Notiz beim Öffnen und schrieb danach nur noch. Hatte ein zweites Gerät dieselbe Notiz offen, überschrieb das später speichernde Gerät den Stand des anderen. Jetzt gleicht die geöffnete Notiz laufend mit der Ablage ab:

- **Titel, Papier, Seitenfolge, neue und gelöschte Seiten** gelten sofort; die Bibliothek erfährt davon.
- **Handschrift der gezeigten Seite** wird strichweise zusammengeführt. Eigene, noch nicht gespeicherte Striche bleiben immer erhalten.
- **Textfelder und Bilder der gezeigten Seite** werden je Element zusammengeführt.
- **Notiz woanders in den Papierkorb gelegt:** Hinweis mit „Wiederherstellen“ und „Notiz schließen“.
- **Notiz woanders gelöscht:** Es wird nichts mehr geschrieben; Rückfrage mit „Behalten“ (schreibt die Notiz mit dem hier vorliegenden Stand zurück) und „Notiz schließen“.
- **Gezeigte Seite woanders gelöscht:** Ohne eigene Änderung erscheint die Nachbarseite mit Hinweis; mit eigener Änderung bleibt die Seite erhalten und wird zurückgeschrieben, ebenfalls mit Hinweis.

### Aufbau

| Baustein | Ort | Aufgabe |
|---|---|---|
| `FileAccess.stamp`, `stamps(under:)` | Kern | Änderungszeit und Größe von Dateien, ohne sie zu lesen |
| `NoteSync` (Erweiterung von `LibraryStore`) | Kern | Stand einer Notiz lesen (`diskState`), Handschrift und Seitenbeschreibung nur über den bekannten Stand schreiben (`saveDrawing(_:replacing:…)`, `savePage(_:replacing:…)`), Seite oder Notiz zurückschreiben |
| `ConflictMerge.pages(base:local:remote:)` | Kern | Seitenbeschreibung aus drei Ständen zusammenführen |
| `ConflictResolver.resolveCopies(of:)` | Kern | Konfliktkopien einer einzelnen Notiz auflösen |
| `DrawingMerger.merge(base:local:remote:)` | App | Zeichnung aus drei Ständen zusammenführen |
| `NoteWatcher` | App | Beobachtet den Notizordner (`NSFilePresenter`) und meldet gebündelt |
| `NoteEditorModel.syncFromStorage` | App | Abgleich: lesen, übernehmen, zusammenführen |
| `PageCanvasView.whenIdle`, `adoptExternalDrawing` | App | Fremde Striche erst in einer Schreibpause zeigen |

### Entscheidungen

- **Drei Stände statt zwei.** Das Zusammenführen von Konfliktkopien (0.1) kennt nur zwei Stände und kann deshalb nicht unterscheiden, ob ein Strich auf einem Gerät neu oder auf dem anderen radiert ist; ein radierter Strich kann wieder erscheinen. Bei geöffneter Notiz kennt das Modell zusätzlich den gemeinsamen Ausgangsstand (zuletzt gelesen oder selbst geschrieben). Damit gilt: hier radiert bleibt radiert, dort radiert verschwindet (sofern hier unverändert), neue Striche beider Seiten bleiben, ein hier verschobener oder umgefärbter Strich behält den eigenen Stand.
- **Schreiben nur über den bekannten Stand.** Vor jedem Schreiben von Handschrift oder Seitenbeschreibung prüft die Ablage im selben Zugriff, ob noch der Stand vorliegt, den das Modell kennt. Wenn nicht, wird nichts überschrieben, sondern erst zusammengeführt und das Ergebnis geschrieben. So schließt sich die Lücke zwischen „fremde Änderung trifft ein“ und „Beobachter meldet sie“.
- **Beobachter und regelmäßige Prüfung.** `NSFilePresenter` meldet Änderungen, die über die Dateikoordination laufen. Ob jeder Cloud-Anbieter das zuverlässig tut, lässt sich ohne Geräte nicht prüfen. Deshalb vergleicht das Modell zusätzlich alle drei Sekunden Änderungszeit und Größe der Dateien der Notiz (ein Verzeichnisdurchlauf ohne Lesen) und gleicht beim Aktivwerden der App ab. Gelesen wird nur, wenn sich etwas geändert hat. Der Beobachter sagt nur „es könnte sich etwas geändert haben“; was sich geändert hat, entscheidet immer der Vergleich der Inhalte – eigene Schreibvorgänge werden so als unverändert erkannt.
- **Fremde Striche erst in einer Schreibpause.** Das Ersetzen der Zeichnung einer PencilKit-Fläche bricht einen laufenden Strich ab. Die Fläche meldet deshalb, wann nicht geschrieben wird (keine Berührung, kein Werkzeug in Arbeit, 0,35 s Ruhe); erst dann wird zusammengeführt und angezeigt. Beim Blättern, Schließen und Wechsel in den Hintergrund wird in jedem Fall zusammengeführt, bevor gespeichert wird.
- **Rückgängig nach einer Übernahme.** Die Rückgängig-Folge wird nach der Übernahme fremder Striche geleert. Ihre Schritte beziehen sich auf den Stand davor und würden die fremden Striche sonst wieder entfernen.
- **Element in Arbeit.** Ein Textfeld, in dem gerade getippt wird, oder ein Element, das gerade gezogen wird, behält den eigenen Stand, wenn von außen ein anderer kommt.
- **Verschwundene Dateien sind nicht sofort „gelöscht“.** Cloud-Anbieter tauschen Dateien mitunter aus, indem sie sie kurz entfernen, und liefern die Dateien einer Notiz in beliebiger Reihenfolge. Fehlt die Beschreibung der Notiz, wird sofort nichts mehr geschrieben; als gelöscht gilt die Notiz erst, wenn sie vier Sekunden lang fehlt. Taucht sie vorher wieder auf, geht es ohne Rückfrage weiter. Für die gezeigte Seite gilt Entsprechendes: Steht sie noch in der Notiz und fehlt nur ihre Datei, bleibt sie; steht sie nicht mehr in der Notiz, ist aber noch vorhanden, bleibt sie vier Sekunden stehen und kommt dann zurück in die Notiz (so verfährt auch das Öffnen mit Seiten, die in der Seitenfolge fehlen).
- **Schließen einer gerade fehlenden Notiz.** Wird die Notiz in den vier Sekunden geschlossen und gibt es ungespeicherte Änderungen, wird sie zurückgeschrieben – nichts geht stillschweigend verloren.
- **Dateiformat unverändert.** Es kommen keine Dateien hinzu; Formatversion bleibt 1.

### Tests

- Kern (`NoteSyncTests`): Dateistände, Lesen des Notizstands, geschütztes Schreiben von Handschrift und Seitenbeschreibung, Zurückschreiben von Seite und Notiz, Zusammenführen dreier Seitenstände, Auflösen der Konfliktkopien einer Notiz.
- Oberflächentests auf dem iPad-Simulator: Zwei Eigenheiten des Simulators mit Bildschirmtastatur traten schon mit dem unveränderten Stand von 0.1 auf und sind in den Tests umgangen. (1) Der erste Tipp auf „Anlegen“ oder „Sichern“ unmittelbar nach einer Texteingabe wird verschluckt; die Tests schließen die Eingabe deshalb mit der Eingabetaste ab und tippen einmal nach, falls das Formular offen bleibt (mit Vermerk im Protokoll). (2) Verschwindet ein Textfeld, während die Tastatur ausgeblendet wird, meldet der Simulator dem Testwerkzeug minutenlang keine Ruhe, obwohl die App nachweislich nichts tut; der Test beendet deshalb erst die Eingabe und löscht dann. Beides steht zur Gegenprobe in der Prüfliste für echte Geräte.
- App (`NoteSyncModelTests`): Das zweite Gerät ist ein zweiter Zugriff auf denselben Ordner. Geprüft: Titel, Papier, neue und verschobene Seiten; fremde Striche bei eigenen ungespeicherten; Schreiben über einen fremden Stand; Warten auf die Schreibpause; Konfliktkopie bei geöffneter Notiz; Elemente beider Geräte; Papierkorb; Löschen mit „Behalten“; kurzzeitig fehlende Notiz; gelöschte Seite mit und ohne eigene Änderung; Seite, die in der Seitenfolge fehlt; fehlende Seitendatei. Dazu das Zusammenführen dreier Zeichnungsstände, der Beobachter und die Übernahme auf der Zeichenfläche.

## Schritt 0.1.2 – Hinweis zum Cloud-Anbieter, „Über Schreibwerk“, App-Symbol, Sperre

### Hinweis zum Cloud-Anbieter (2.2)

Der Satz „Dein Cloud-Anbieter fehlt? Schalte ihn in der Dateien-App unter „Speicherorte“ ein.“ (englisch mit „Files app“ und „Locations“, wie die Dateien-App ihre Bereiche nennt) steht als Baustein `CloudProviderHint` an drei Stellen:

- in den Einstellungen unmittelbar unter „Ordner wählen“,
- in der Ansicht „Ablage nicht erreichbar“,
- vor der ersten Ordnerwahl: Die Ordnerwahl selbst ist ein Fenster des Systems und nimmt keinen eigenen Text auf. Deshalb erscheint beim allerersten Mal davor ein kurzer Hinweis „Ordner für deine Notizen“ mit „Weiter“ und „Abbrechen“. Ob schon einmal ein Ordner gewählt wurde, merkt sich das Gerät (`storage.folderChosen`).

### „Über Schreibwerk“ (2.3)

`AppInfo` nennt Inhaber, Kontaktadresse und Webseite an einer Stelle; die Ansicht zeigt Copyright, Kontakt als Mail-Link und Webseite als Link. Das Copyright lautet im ersten Jahr „© 2026 …“, danach „© 2026–<laufendes Jahr> …“.

### App-Symbol (2.4)

- **Quelle:** `Werkzeuge/AppSymbol/AppSymbol.svg` (große Fassung) und `AppSymbol-klein.svg` (vereinfachte Fassung für kleine Größen). `erscheinungsbilder.json` nennt je Erscheinungsbild die Farben der benannten Elemente.
- **Erzeugung:** `python3 Werkzeuge/AppSymbol/symbol_erzeugen.py` schreibt alle Bilder und die `Contents.json` nach `Assets.xcassets/AppIcon.appiconset`; `--vorschau <Ordner>` legt zusätzlich drei Vorschaubilder (1024 px) ab. Das Skript braucht nur Python und Swift von Xcode (`svg_rendern.swift` zeichnet über AppKit), keine weiteren Werkzeuge. Die Bilder haben keinen Alphakanal.
- **Inhalt des Katalogs:** je Erscheinungsbild (hell, dunkel, getönt) 1024 px und die Größen für Benachrichtigungen (20 pt), Einstellungen (29 pt), Spotlight (38 und 40 pt) und Home-Bildschirm (60, 64, 68, 76 und 83,5 pt) in den jeweiligen Maßstäben – 48 Bilder. Bis 80 Bildpunkte Kantenlänge dient die vereinfachte Fassung: kräftigere Linien, breiterer Stift ohne Ring und Fuge, der Strich als einfacher Bogen statt als „w“.
- **Farben:** Grund im Verlauf um die Akzentfarbe aus `WerkDesign` (`0x3A6FE8`); dunkel mit den dunklen Flächenfarben und dem dunklen Akzent aus `WerkDesign`; getönt als Graustufenbild auf Schwarz.
- **Vergleich mit bekannten Notiz-Apps:** Verglichen wurden die Symbole, die der deutsche App Store am 13.12.2026 zeigt, von Goodnotes, Notability, Noteshelf 3, MyScript Notes (Nebo), Microsoft OneNote, CollaNote, Apple Notizen, Stiftwerk, Penbook, Noteful, Freenotes, Bear, Notes Writer, ZoomNotes, Kilonotes, Evernote, Notizen+, Notebook, Flexcil und MarginNote 5. Befund: Ein schräg stehender Stift ist das häufigste Motiv der Gattung; Blau ist die häufigste Grundfarbe. Am nächsten kommen im Aufbau Goodnotes (Linien, Bogen, Stift rechts – aber türkis und schwarz auf Weiß) und Freenotes (Stift über einer Wellenlinie – aber Umrisszeichnung auf Schwarz), in der Farbe ZoomNotes, CollaNote und Flexcil (anderes Motiv). Kein Symbol verbindet Linien, querenden Stift und Schriftzug.
- **Abweichungen von der Vorlage:** (1) Der Strich unter dem Stift ist kein beliebiger Schnörkel, sondern ein geschriebenes kleines „w“ – das Zeichen der „…werk“-Familie und das Merkmal, das dieses Symbol von den verglichenen unterscheidet. (2) Der Stift ist flächig mit einer Kante statt plastisch mit Glanz, Ring in der Akzentfarbe. (3) Der Grund ist heller und folgt der Akzentfarbe aus `WerkDesign` statt eines dunklen Marineblaus. (4) Stift, Linien und Strich sind als Gruppe gemittelt; die Stiftspitze sitzt genau am Anfang des Strichs. Die Grundidee – weißer Stift schräg über drei Linien, geschwungener Strich darunter, blauer Verlauf – bleibt erkennbar.

### Sperre (2.5)

| Baustein | Ort | Aufgabe |
|---|---|---|
| `LockState`, `LockDelay` | Kern | Regeln: eingeschaltet, Verzögerung (sofort, 1 Minute, 5 Minuten), gesperrt, Abdeckung nötig |
| `DeviceAuthenticator` | App | Ausweisen über `LocalAuthentication` (Face ID, Touch ID, Gerätecode); meldet, was das Gerät kann |
| `LockModel` | App | Einstellung je Gerät, Zeitmessung im Hintergrund, Entsperren |
| `LockCover` | App | Sperransicht und Abdeckung als eigenes Fenster über allem |

- Die Sperre ist aus, solange sie niemand einschaltet; die Einstellung liegt in den Einstellungen des Geräts, nicht in der Ablage.
- Gesperrt wird beim Start und bei der Rückkehr aus dem Hintergrund, wenn die gewählte Zeit abgelaufen ist. Gemessen wird mit einer durchlaufenden Uhr; das Verstellen der Uhrzeit des Geräts ändert nichts.
- Die Abdeckung liegt über dem Inhalt, sobald die App nicht mehr aktiv ist (App-Umschalter), aber nur bei eingeschalteter Sperre.
- Kann sich das Gerät weder mit Face ID oder Touch ID noch mit einem Code ausweisen, ist der Schalter nicht bedienbar; darunter steht der Grund.
- Schlägt das Entsperren fehl oder wird es abgebrochen, bleibt die Sperransicht stehen und bietet „Erneut versuchen“. Einen anderen Weg gibt es nicht.
- Die Begründung für Face ID (`NSFaceIDUsageDescription`) steht deutsch in den Build-Einstellungen und englisch in `InfoPlist.xcstrings`; beides erzeugt `texte_erzeugen.py` aus `Werkzeuge/Texte/infoplist_texte.json`.

### Entscheidungen

- **Abdeckung als eigenes Fenster.** Eine Abdeckung innerhalb der Wurzelansicht läge unter Formularen, Hinweisen und Menüs; die blieben im App-Umschalter und hinter der Sperre lesbar. Ein eigenes Fenster oberhalb der Hinweisebene deckt alles ab.
- **Ein- und Ausschalten verlangen den Ausweis.** Einschalten ohne Ausweis könnte den Nutzer aussperren (Face ID gerade nicht nutzbar); Ausschalten ohne Ausweis ließe jeden, der das entsperrte Gerät kurz in der Hand hat, den Schutz aufheben.
- **Ausweis mit Rückfall auf den Gerätecode** (`deviceOwnerAuthentication`): Wer Face ID nicht nutzen kann oder will, kommt mit dem Code hinein; ohne diesen Rückfall wäre die App nach mehreren Fehlversuchen nicht mehr zu öffnen.
- **Von selbst gefragt wird einmal je Sperrung.** Die Abfrage des Systems lässt die App kurz inaktiv und wieder aktiv werden; ohne diese Grenze folgte auf einen Abbruch sofort die nächste Abfrage.
- **Oberflächentests** geben das Ausweisen über ein Startargument vor (`-UITestAuthentication`), weil der Simulator Face ID nicht ohne Eingriff von außen bestätigt. Dieses Startargument und das Zurücksetzen der Sperre für Tests wirken nur in Debug-Bauten; in der veröffentlichten App führt kein Startargument an der Sperre vorbei.

### Tests

- Kern (`LockStateTests`): Regeln der Sperre und der Verzögerung.
- App (`LockTests`, `AppInfoTests`, `AppModelTests`, `ViewRenderTests`): Einschalten und Ausschalten mit und ohne Ausweis, Rückkehr aus dem Hintergrund vor und nach Ablauf der Zeit, Fehlversuch, Abdeckung je Szene, Adressen und Copyright, erste Ordnerwahl, Darstellung der neuen Ansichten.
- Oberfläche: `testSettingsAndAbout` prüft Hinweis, Links und Copyright; `testLock` schaltet die Sperre ein, wechselt in den Hintergrund und zurück, scheitert einmal am Ausweis und entsperrt dann.
- Archivieren (Release, ohne Signatur): erfolgreich, keine Warnung zum Symbol; das Paket enthält das Symbol in allen Größen und in den drei Erscheinungsbildern sowie die Begründung für Face ID auf Deutsch und Englisch. Die Prüfung beim Hochladen zu App Store Connect lässt sich nur mit Signatur durchführen und steht in der Prüfliste.

## Schritt 0.1.3 – Suchtreffer hervorheben

### Was sich ändert

Öffnet man eine Notiz aus der Suche, sind die Fundstellen auf der Trefferseite markiert; die erste liegt im sichtbaren Ausschnitt. Eine kleine Leiste unter der Stiftleiste zeigt „Treffer 1 von 3“ und wechselt mit zwei Pfeilen zwischen den Fundstellen (nach der letzten folgt die erste). Die Markierung endet beim Weiterschreiben, beim Ändern eines Textfelds oder Bilds, nach einem Tipp auf die Seite oder über „Schließen“ in der Leiste. Solange sie besteht, werden beim Blättern auch die Fundstellen der anderen Seiten markiert.

- **Handschrift:** markiert wird das ganze erkannte Wort, das das Suchwort enthält.
- **PDF-Text:** markiert wird das Wort der PDF-Seite.
- **Textfelder:** markiert wird genau die Stelle im Text.

### Dateiformat

Neben `text.txt` liegt je Seite eine neue Datei `rahmen.json`: die erkannten Wörter aus Handschrift und PDF-Text, zeilenweise, mit Rahmen in Seitenkoordinaten, dazu Größe und Prüfwert der Handschriftdatei, zu der sie gehören. Es ist eine zusätzliche Datei; die Formatversion bleibt 1, und 0.1 übergeht sie. Unbekannte Felder und unbekannte Herkünfte werden beim Lesen geduldet.

```
{"drawingDigest":"…","drawingSize":1234,"lines":[{"source":"ink","words":[{"frame":{"x":…,"y":…,"width":…,"height":…},"text":"Zellkern"}]}]}
```

### Aufbau

| Baustein | Ort | Aufgabe |
|---|---|---|
| `RecognizedLayout`, `RecognizedLine`, `RecognizedWord` | Kern | Lage der erkannten Wörter; `matches(drawing:)` prüft, ob sie zur Handschrift gehört |
| `NoteSearch.marks`, `ranges`, `ordered` | Kern | Fundstellen in erkannten Wörtern, Stellen in getipptem Text, Lesereihenfolge |
| `LibraryStore.saveRecognition`, `loadRecognizedLayout` | Kern | Schreiben und Lesen; `pagesNeedingRecognition` nennt auch Seiten ohne `rahmen.json` |
| `TextRecognizer.recognizeLines` | App | Texterkennung mit Rahmen je Wort |
| `PDFSupport.lines` | App | Wörter einer PDF-Seite mit Rahmen |
| `SearchIndexer.recognition`, `indexPage` | App | Text und Lage einer Seite erkennen und ablegen |
| `SearchHighlight` | App | Zustand: Suchwörter, Fundstellen, aktuelle Fundstelle |
| `SearchMarksView`, `SearchMarkBar` | App | Markierungen über der Seite, Leiste zum Wechseln |
| `NoteEditorModel.refreshSearchMarks` | App | Fundstellen der gezeigten Seite bestimmen |

### Entscheidungen

- **Ältere Ablagen.** Seiten ohne `rahmen.json` gelten als noch nicht erkannt; die Erkennung im Hintergrund holt sie beim nächsten Durchlauf nach. Öffnet man vorher einen Treffer auf einer solchen Seite, wird genau diese Seite sofort nacherkannt; die Markierung erscheint, sobald das fertig ist.
- **Zugehörigkeit zur Handschrift.** Ein Gerät mit 0.1 löscht bei geänderter Handschrift nur `text.txt` und kennt `rahmen.json` nicht; die Rahmen passten dann nicht mehr zur Seite. Deshalb nennt die Datei Größe und Prüfwert der Handschrift. Der Editor vergleicht beides mit der Handschrift, die er zeigt, und erkennt bei Abweichung neu, statt falsche Stellen zu markieren.
- **Die Suche selbst bleibt auf `text.txt`.** Welche Notiz passt, entscheidet weiter der erkannte Text; die Rahmen dienen nur dem Hervorheben. So finden 0.1 und 0.2 dasselbe.
- **Erkennung überschreibt keine neuere Handschrift.** Bevor Text und Rahmen abgelegt werden, wird geprüft, ob die Handschrift der Seite noch die erkannte ist. Sonst wird nichts geschrieben und beim nächsten Durchlauf neu erkannt.
- **Markierung als eigene Schicht.** Die Fundstellen liegen als Vektorschicht über Blatt, Elementen und Handschrift, in Seitenkoordinaten; sie bleiben bei jedem Zoom scharf und verändern weder Handschrift noch Textfelder.
- **Sichtbar machen ohne Zoom.** Die Seite rollt so, dass die aktuelle Fundstelle zwischen den Leisten liegt; der Zoom bleibt. Passt sich das Blatt danach neu ein (die Seitenleiste weicht der geöffneten Notiz), wird die Fundstelle wieder gezeigt.
- **Ein Tipp** ist eine Berührung von höchstens 0,35 s und 10 Punkt Weg. Rollen und Zoomen zum Ansehen der Fundstellen beenden die Markierung nicht.
- **Treffer nur im Titel:** Die Notiz öffnet sich wie bisher ohne Markierung.

### Tests

- Kern (`SearchMarkTests`): Prüfwert, Zugehörigkeit zur Handschrift, Fundstellen in Wörtern, Stellen in Text, Lesereihenfolge, Schreiben, Lesen und Löschen der Datei, Duldung unbekannter Felder.
- App (`SearchHighlightTests`): Zustand und Wechsel, Zerlegen in Wörter, Rahmen aus Bild und PDF, Ablegen und Nacherkennen, Fundstellen im Modell (abgelegt, fehlend, unpassend), Ende der Markierung, Zeichenfläche (Rahmen aus Textfeldern, Anordnen, Zeichnen, Sichtbarmachen, neues Einpassen), Tipp, Vermittler, Leiste.
- Oberfläche: `testSearch` öffnet den Treffer, prüft „Treffer 1 von 2“, wechselt vor und zurück, beendet die Markierung durch einen Tipp und beim zweiten Öffnen über „Schließen“.

## Schritt 0.1.4 – Seitenübersicht im Notizbuch

### Was sich ändert

Die Seitenübersicht ist kein Blatt mehr, das sich über den Editor legt, sondern ein Teil des Editors, den man ein- und ausblendet: über den neuen Knopf links in der Seitennummern-Leiste (ein Tipp auf die Seitenzahl wirkt wie bisher ebenso) und über „X“ in der Übersicht.

- **iPad im Querformat:** Leiste am linken Rand mit den Miniaturen untereinander. Rechts bleibt das Blatt mit Stiftleiste; ein Tipp auf eine Miniatur zeigt die Seite, die Leiste bleibt stehen und rollt zur gezeigten Seite. Die Seitenleiste der Bibliothek ist währenddessen ausgeblendet.
- **iPad im Hochformat, schmale Fenster (geteilte Ansicht) und iPhone:** Raster aus Miniaturen anstelle des Blatts, zwei Spalten unter 520 Punkt Breite, sonst drei. Ein Tipp öffnet die Seite und blendet das Raster aus. Solange das Raster steht, entfallen Stiftleiste, Trefferleiste und Elementleiste; „Rückgängig“, „Wiederherstellen“ und „Einfügen“ ruhen.
- **In beiden Formen:** Die gezeigte Seite ist umrandet, ihre Zahl hervorgehoben. Eine Seite wird verschoben, indem man sie auf eine andere zieht: Sie nimmt deren Stelle ein, die Seiten dazwischen rücken auf. Das Kontextmenü bietet „Neue Seite dahinter“, „Seite duplizieren“, „Nach vorn“, „Nach hinten“ und „Seite löschen“ (mit der bisherigen Rückfrage). „+“ in der Kopfzeile fügt eine Seite hinter der gezeigten ein.
- Gezeigt werden die abgelegten Vorschaubilder (`vorschau.jpg`); es entsteht keine neue Datei, das Dateiformat bleibt unberührt.

`PageOverviewSheet` ist entfernt; alle seine Funktionen stehen in `PageOverview`.

### Aufbau

| Baustein | Ort | Aufgabe |
|---|---|---|
| `PageOverview` | App, `Editor/` | Übersicht in beiden Formen; `layout(isPad:size:isCompact:)` wählt die Form, `columnCount(for:)` die Spalten, `droppedPage` prüft eine abgelegte Seite |
| `DraggedPage` | App, `Editor/` | gezogene Seite; nur innerhalb der App sichtbar |
| `NoteEditorView` | App | stellt Leiste neben, Raster über das Blatt; `isStripVisible` entscheidet über die Leiste; merkt die Wahl der Leiste je Gerät (`editor.pageStrip`) |
| `PageBar` | App | Knopf „Seitenübersicht“ |
| `NoteEditorModel.movePage(_:onto:)`, `addPage(after:)` | App | Seite an die Stelle einer anderen setzen; Seite hinter einer beliebigen einfügen |
| `CanvasProxy.endSelection` | App | beendet Texteingabe und Auswahl, bevor das Raster das Blatt verdeckt |
| `PageCanvas.isCovered` | App | verdecktes Blatt: keine Eingabe, für Bedienungshilfen unsichtbar |
| `IdleWait` | Oberflächentests | schaltet für die Schritte am Kontextmenü das Warten von XCUITest auf „App ruht“ ab |
| `LibraryView` | App | reicht die Sichtbarkeit der Seitenleiste der Bibliothek an den Editor |

### Entscheidungen

- **Das Raster liegt über dem Blatt, das Blatt bleibt geladen.** So kostet der Wechsel zurück keine Ladezeit, ungesicherte Striche und der Abgleich mit anderen Geräten (Schritt 0.1.1) laufen unverändert weiter. Für Bedienungshilfen ist das verdeckte Blatt ausgeblendet.
- **Die Leiste ist eine Einstellung des Geräts, das Raster nicht.** Wer die Leiste einblendet, will sie beim nächsten Öffnen und in der nächsten Notiz wieder vorfinden. Das Raster verdeckt das Blatt; es bleibt nie über das Schließen der Notiz hinaus stehen.
- **Drehen.** Im Hochformat erscheint bei gewählter Leiste nur das Blatt – das Raster öffnet sich nicht von selbst, weil es das Blatt verdeckte. Zurück im Querformat steht die Leiste wieder.
- **Leiste und Seitenleiste der Bibliothek schließen einander aus.** Das Einblenden der Leiste blendet die Seitenleiste aus. Holt man die Seitenleiste über den Knopf des Systems zurück, weicht die Leiste, solange die Seitenleiste steht, und kehrt danach zurück.
- **Sichtbarkeit der Seitenleiste wird an ihrer gespeicherten Form erkannt.** Der Vergleich zweier Sichtbarkeiten der zweispaltigen Ansicht mit `==` ist dafür ungeeignet: Die Vorgabe des Systems gleicht dabei je nach Umgebung „nur Inhalt“ oder „alle Spalten“ – derselbe Test fiel einzeln anders aus als im gesamten Lauf. `SidebarState` vergleicht deshalb die Form, in der das System den Wert zum Wiederherstellen ablegt (mit Feldern in fester Reihenfolge); sie nennt den gesetzten Wert selbst.
- **Verschieben durch Loslassen auf einer Seite.** Das Ziel ist die Miniatur selbst, sie wird beim Darüberziehen getönt. Die bisherigen Wege „Nach vorn“ und „Nach hinten“ bleiben im Kontextmenü, damit das Verschieben auch ohne Ziehen geht (Bedienungshilfen, Schaltersteuerung).
- **Die gezeigte Seite bleibt beim Verschieben die gezeigte**, auch wenn sich ihre Seitenzahl ändert.
- **Texteingabe endet, bevor das Raster erscheint.** Ein offenes Textfeld nähme sonst Eingaben unter dem Raster an. Das verdeckte Blatt nimmt keine Berührung an und ist für Bedienungshilfen ausgeblendet.
- **Gezogene Seiten bleiben in der App.** Die gezogene Seite ist für andere Apps nicht sichtbar (`visibility(.ownProcess)`); in der geteilten Ansicht lässt sich keine Seitenkennung in eine fremde App ziehen, und fremder Text lässt sich nicht auf eine Seite ablegen.
- **Ziehen und Kontextmenü an derselben Miniatur** – wie in den Apps des Systems: Halten hebt die Miniatur an und öffnet das Menü; bewegt man den Finger, beginnt das Ziehen. Im Simulator beginnt das Ziehen sicher, wenn die Bewegung nach etwa einer halben Sekunde einsetzt; steht das Menü schon länger, deutet der Simulator die Bewegung teils als Wahl im Menü. Das Verhalten am Gerät steht in der Prüfliste.
- **Kennungen für Tests.** Trägt ein Behälter eine Kennung für Bedienungshilfen, überschreibt sie unter iOS 27 die Kennungen der Kinder. Behälter mit eigener Kennung (Sperransicht, Seitenübersicht) sind deshalb als eigenes Element mit Kindern ausgewiesen (`accessibilityElement(children: .contain)`).
- **Warten von XCUITest am Kontextmenü.** Solange das Menü einer ziehbaren Miniatur offen ist, meldet XCUITest „App ruht nicht“ und wartet je Schritt 60 Sekunden, obwohl die App ruht. Für genau diese Schritte schaltet `IdleWait` das Warten ab. Es nutzt dazu eine nicht veröffentlichte Methode von XCTest, ausschließlich im Testziel; fehlt sie, laufen die Tests unverändert richtig, nur langsamer.

### Tests

- App (`PageOverviewTests`): Wahl der Form, Spaltenzahl, Sichtbarkeit der Leiste, Prüfung einer abgelegten Seite, Kennung der gezogenen Seite als Text, verdecktes Blatt, Verschieben an die Stelle einer anderen (vorwärts, rückwärts, ungültige Ziele), Einfügen hinter einer beliebigen Seite, Beenden der Auswahl, Ausgangszustand für Oberflächentests; `ViewRenderTests` zeichnet Leiste und Raster in beiden Spaltenzahlen.
- Oberfläche: `testEditorPagesAndText` öffnet die Übersicht, prüft die Hervorhebung, dupliziert, verschiebt über das Menü, löscht mit Rückfrage, fügt über „+“ und über „Neue Seite dahinter“ ein, wählt (iPad: Leiste bleibt, iPhone: Raster weicht), zieht Seite 3 auf Seite 1 und schließt über „X“. `testPageOverviewOrientation` (nur iPad) prüft Leiste im Querformat, Raster im Hochformat und die Rückkehr der Leiste nach dem Drehen.

## Schritt 0.1.5 – Auftragsliste

### Was sich ändert

In Notizen lassen sich Aufträge markieren und je Notiz in Listen führen.

- **Zeichen am Rand.** Ein eigener Auftrag ist ein rotes „A“ im Kreis, eine Delegation ein blaues „A“ im Quadrat (22 Punkt, 6 Punkt neben der linken Blattkante), auf der Höhe der Stelle, an der er erfasst wurde. Mehrere auf gleicher Höhe rücken nebeneinander. Ein erledigter Auftrag trägt einen großen grünen Haken über dem Zeichen und darunter in kleiner grüner Schrift den Erledigungsvermerk (höchstens zwei Zeilen, der volle Text steht im Fenster). Das Zeichen ist kein Strich und kein Textfeld: Radierer und Lasso erfassen es nicht, es liegt über der Handschrift, und ein Tipp darauf – mit Stift oder Finger, in jedem Werkzeug – öffnet sein Fenster, ohne etwas zu zeichnen.
- **Erfassen mit dem Stift.** Bleibt der Stift (oder der Finger) 0,5 Sekunden auf der Seite liegen, ohne sich mehr als 6 Punkt zu bewegen, öffnet sich die runde Stiftpalette mit dem Mittelpunkt an dieser Stelle; der bis dahin entstandene Punkt wird verworfen und erscheint nicht in „Rückgängig“. Die Palette hat zwei neue, beschriftete Einträge „Auftrag“ und „Delegation“. Sie stehen immer da – auch wenn die Palette über die Stiftleiste oder eine Geste am Stift geöffnet wurde; dann gilt als Stelle die Höhe des zuletzt geschriebenen Strichs, ersatzweise die Mitte des sichtbaren Ausschnitts. Nach der Wahl steht das Zeichen, und sein Fenster öffnet sich.
- **Fenster.** Datum (wählbar, nicht Pflicht), Notiz, bei Delegationen der Empfänger als freier Text mit Vorschlägen aus früher in dieser Ablage eingegebenen Empfängern (kein Zugriff auf Kontakte). Bei vorhandenen Aufträgen zusätzlich „Erledigt“ mit Erledigungsvermerk – derselbe Schalter öffnet den Auftrag wieder – und „Entfernen“. „Fertig“ und das Schließen durch einen Tipp daneben übernehmen die Eingaben; „Abbrechen“ verwirft sie und einen gerade angelegten Auftrag ganz.
- **iPhone.** Ein langer Fingerdruck auf die Seite zeigt an dieser Stelle eine kleine Auswahl „Auftrag“ / „Delegation“ (eine Stiftpalette gibt es dort nicht); alles Weitere ist gleich. Das Fenster erscheint als halbhohes Blatt.
- **Listen.** Je Notiz eine Ansicht mit Umschalter „Aufträge“ / „Delegationen“ und Filter „Offen“ (Vorgabe), „Erledigt“, „Alle“. Zeile: Zeichen, Notiz bzw. Empfänger, Datum, Seitenzahl, bei Erledigten der Vermerk. Sortiert wird nach Datum aufsteigend, Einträge ohne Datum danach in Seitenreihenfolge; Delegationen wahlweise nach Empfänger gruppiert. Der Knopf rechts in der Zeile erledigt oder öffnet wieder. Ein Tipp auf den Eintrag zeigt die Seite, bringt das Zeichen in den sichtbaren Ausschnitt und hebt es kurz hervor. Aufruf: Knopf „Aufträge“ in der oberen Leiste des Editors (in schmaler Darstellung im Menü „Mehr“) und Eintrag „Aufträge“ im Kontextmenü der Notiz in der Bibliothek. Eine Liste über mehrere Notizen gibt es nicht.
- **Überall sonst.** Die Zeichen erscheinen samt Haken und Vermerk im PDF-Export und in den Miniaturen der Seitenübersicht. Die Suche findet Notiz, Empfänger und Erledigungsvermerk; in der geöffneten Notiz ist das Zeichen des Treffers markiert. Seite duplizieren nimmt die Aufträge mit, Seite löschen entfernt sie. Änderungen eines anderen Geräts erscheinen auf der geöffneten Seite.

### Dateiformat

Jeder Auftrag ist eine eigene Datei bei seiner Seite:

```
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/Auftraege/<UUID>.json
{"formatVersion":1,"id":"…","kind":"own","y":312.5,"createdAt":"2026-12-13T09:30:00Z","modifiedAt":"2026-12-13T09:31:10Z",
 "dueDay":"2026-12-24","note":"Angebot einholen","recipient":"","completedAt":"2026-12-14T08:00:00Z","completionNote":"per Mail"}
```

- `kind` ist `own` oder `delegation`; `y` die Höhe der Erfassungsstelle in Seitenkoordinaten; `dueDay` ein Kalendertag ohne Uhrzeit und Zeitzone (`JJJJ-MM-TT`), damit das Datum auf jedem Gerät derselbe Tag ist. `dueDay` und `completedAt` fehlen, solange sie nicht gesetzt sind.
- Es sind zusätzliche Dateien; keine vorhandene Datei ändert sich, die Formatversion der Ablage bleibt 1. Version 0.1 kennt den Ordner nicht und lässt ihn unberührt; beim Duplizieren einer Seite kopiert sie ihn mit, beim Löschen der Seite verschwindet er mit ihr.
- **Unbekannte Felder bleiben erhalten:** Was eine spätere Version in die Datei schreibt (etwa einen geplanten Tag für die Löhn-Methode), liest 0.2 mit, zeigt es nicht an und schreibt es beim nächsten Ändern unverändert zurück. Eine Datei mit höherer `formatVersion` wird nicht angezeigt und nie verändert.
- **Entfernen löscht die Datei.** Konfliktkopien des Cloud-Anbieters werden je Auftrag aufgelöst: Der Stand mit der jüngeren Änderungszeit gewinnt ganz. Eine Kopie ohne eigentliche Datei tritt an deren Stelle; eine Kopie, die sich nicht lesen lässt, bleibt liegen.
- Zeitpunkte gelten auf ganze Sekunden – so genau schreibt sie die Ablage; der Stand im Speicher gleicht damit dem geschriebenen.

### Aufbau

| Baustein | Ort | Aufgabe |
|---|---|---|
| `Assignment`, `AssignmentKind`, `CalendarDay` | Kern, `Auftraege/` | Datenmodell; Lesen und Schreiben mit Erhalt unbekannter Felder (`JSONValue`); Erledigen, Wiederöffnen, Suchtext |
| `AssignmentLayout` | Kern | Lage der Zeichen am Rand: Höhe, Spalten bei gleicher Höhe, Platz für den Vermerk, alles auf dem Blatt |
| `AssignmentList` | Kern | Abfrage für die Listen: Art, Filter, Sortierung, Gruppierung nach Empfänger; Vorschläge für Empfänger |
| `AssignmentStore` (Erweiterung von `LibraryStore`, `ConflictResolver`, `NoteSearch`) | Kern | Dateien lesen, schreiben, entfernen; alle Aufträge einer Notiz; Empfänger der Ablage; neue Kennungen für kopierte Seiten; Konfliktkopien; Fundstellen am Zeichen |
| `AssignmentBoard`, `AssignmentDraft` | App, `Editor/` | Zustand für die Oberfläche: Aufträge der gezeigten Seite, Änderungen sofort im Speicher und nacheinander in die Ablage; Eingaben des Fensters |
| `AssignmentPainter`, `AssignmentSign` | App | eine Zeichnung der Zeichen für Fläche, Vorschau, PDF, Listen und Knöpfe |
| `AssignmentMarksView` | App | Zeichen über der Handschrift; nimmt nur Berührungen auf einem Zeichen an und meldet den Tipp |
| `PageCanvasView` | App | langer Druck (`longPressDuration`, `longPressTolerance`), Abbruch des begonnenen Strichs, Zeichen sichtbar machen und hervorheben |
| `PenRing`, `AssignmentChoice` | App | Einträge „Auftrag“ und „Delegation“; Lage der Palette an der Stelle des Drucks; Auswahl für das iPhone |
| `AssignmentWindow`, `AssignmentListView` | App | Fenster eines Auftrags; Listen mit Umschalter, Filter und Gruppierung |
| `NoteEditorModel` | App | lädt Aufträge mit der Seite, übernimmt fremde Änderungen, hält Vorschau, Export und Fundstellen auf ihrem Stand |

Die Liste kommt aus einer Abfrage im Kern (`AssignmentList.sections(_:query:)`), nicht aus der Ansicht; ein weiteres Feld und eine weitere Gruppierung (geplanter Tag, Wochenansicht) kommen dort hinzu, ohne Ansicht oder Dateien umzubauen.

### Entscheidungen

- **Ein Tipp auf ein Zeichen zeichnet nie.** PencilKit hängt seine Zeichengeste an eine eigene Unteransicht der Fläche. Die Zeichen liegen als Geschwisteransicht darüber und nehmen genau die Berührungen an, die ein Zeichen treffen (samt 7 Punkt Rand, damit die Stiftspitze nicht genau zielen muss); diese Berührungen erreichen die Zeichengeste gar nicht erst. Alle anderen Berührungen gehen unverändert an Handschrift und Elemente.
- **Der lange Druck beobachtet nur.** Die Fläche verfolgt Berührungen ohnehin (ruhender Stift für die Formenerkennung, Schreibpausen); der lange Druck nutzt dieselbe Beobachtung. Schreiben beginnt deshalb ohne jede Verzögerung – eine Systemgeste für langes Drücken hätte den Strichbeginn aufgehalten oder mit PencilKit um die Berührung gestritten. Nach 0,5 Sekunden wird die Zeichengeste abgebrochen; PencilKit verwirft den begonnenen Strich, bevor er in Zeichnung und „Rückgängig“ gelangt. Ein begonnenes Rollen wird ebenso abgebrochen.
- **Abgrenzung.** Der lange Druck gilt nur für eine einzelne Berührung, die seit dem Aufsetzen nie weiter als 6 Punkt vom Anfang entfernt war; wer eine Strecke zurückgelegt hat, schreibt (und löst mit ruhendem Stift am Ende die Formenerkennung aus). Er gilt mit den Stiften, dem Radierer und beim Ansehen auf dem iPhone – nicht mit dem Lasso, nicht im Modus „Textfelder und Bilder“, nicht auf einem Textfeld, Bild oder Zeichen und nicht neben dem Blatt.
- **Lage der Palette.** Der Mittelpunkt der Scheibe liegt an der Stelle des Drucks. Nahe am Rand rückt die Palette so weit ein, dass Einträge, Scheibe und Stärkeregler ganz zu sehen sind. Die beiden Einträge stehen als beschriftete Knöpfe über der Scheibe: In der Mitte ist neben „Rückgängig“ und „Wiederherstellen“ kein Platz für Beschriftungen, und unter der Scheibe verdeckt sie die schreibende Hand.
- **Fenster am Zeichen.** Auf dem iPad setzt das Fenster als kleines Fenster am Zeichen an und lässt das Blatt sichtbar; auf dem iPhone ist es ein halbhohes Blatt. Eingaben gelten beim Schließen als gewollt – wer sie nicht will, tippt „Abbrechen“. Hat ein anderes Gerät den Auftrag inzwischen geändert, werden nur die bearbeiteten Angaben überschrieben.
- **Änderungen gelten sofort, geschrieben wird der Reihe nach.** Zeichen, Listen und Vorschläge folgen dem Stand im Speicher; die Dateien werden nacheinander geschrieben, und Listen warten auf das Schreiben, bevor sie lesen. Fehlt die Notiz gerade in der Ablage (anderswo gelöscht), wird nicht geschrieben; behält der Nutzer die Notiz, werden die Aufträge der gezeigten Seite zurückgeschrieben.
- **Empfänger ohne eigene Datei.** Die Vorschläge werden aus den Delegationen der Ablage gelesen (auch erledigten und solchen im Papierkorb). Eine eigene Liste wäre eine zweite Wahrheit, die zwischen Geräten auseinanderlaufen kann.
- **Miniaturen.** Die Zeichen gehören zum Bild der Seite. Wird ein Auftrag einer nicht gezeigten Seite aus der Liste erledigt, zeichnet der Editor deren Vorschaubild sofort neu.
- **Bedienungshilfen.** Jedes Zeichen ist ein Knopf mit Namen („Auftrag“, „Delegation“) und Wert (Zustand, Empfänger, Notiz, Vermerk); sein Rahmen ist das Zeichen selbst, nicht der Vermerk darunter.

### Tests

- Kern (`AssignmentTests`, 21 Tests): Kalendertag, Datei mit allen und mit fehlenden Feldern, Erhalt unbekannter Felder, Zeitpunkte auf ganze Sekunden, Erledigen und Wiederöffnen, Lage der Zeichen (Spalten, Blattrand, Vermerk), Sortierung, Filter, Gruppierung, Vorschläge, Ablage (Schreiben, Lesen, Entfernen samt Kopien, unlesbare und neuere Dateien bleiben unberührt), Einträge einer Notiz, Seite duplizieren und löschen, Empfänger der Ablage, Suche und Fundstellen, Konfliktkopien.
- App (`AssignmentViewTests`, 26 Tests): Zustand (alle Änderungen, andere Seiten, Schreibsperre, Neu-Lesen), Eingaben des Fensters, Farben und Formen der Zeichen am Bild geprüft, Ansicht der Zeichen (Treffen, Tipp, Hervorheben), langer Druck (Dauer, Strecke, zwei Finger, Werkzeuge, Orte), Lage der Palette, Modell des Editors (Laden, Vorschau der gezeigten und einer anderen Seite, Duplizieren, Abgleich mit Konfliktkopie, Suche, Behalten einer gelöschten Notiz), Darstellung von Palette, Auswahl, Fenster und Listen.
- Oberfläche (`testAssignments`, iPad und iPhone): langer Druck, Eintrag „Auftrag“, Fenster mit Notiz, Zeichen mit Namen und Wert, nichts in „Rückgängig“ (iPad); Delegation über die Stiftleiste (iPad) bzw. langen Druck (iPhone) mit Empfänger; Vorschlag für den Empfänger und „Abbrechen“; Erledigen mit Vermerk über das Zeichen; Listen mit Filter, Umschalter, Gruppierung, Erledigen und Wiederöffnen; Eintrag öffnet die Seite; Liste aus dem Kontextmenü der Bibliothek öffnet die Notiz.

## Entscheidungen zur Bestätigung

Lücken des Auftrags, die bei der Umsetzung entschieden wurden. Jeweils: gewählter Weg, verworfene Alternative.

| Nr. | Thema | Gewählt | Verworfen |
|---|---|---|---|
| 1 | 2.1 Erkennen fremder Änderungen | Beobachter (`NSFilePresenter`) **und** Prüfung alle 3 s **und** Abgleich beim Aktivwerden | Nur der Beobachter – ob jeder Anbieter Änderungen darüber meldet, ist ohne Geräte nicht prüfbar |
| 2 | 2.1 Zeitpunkt der Anzeige fremder Striche | In der nächsten Schreibpause (0,35 s ohne Eingabe) | Sofort – bricht den Strich ab, der gerade geschrieben wird |
| 3 | 2.1 Rückgängig nach Übernahme fremder Striche | Rückgängig-Folge wird geleert | Folge behalten – „Rückgängig“ entfernte dann auch fremde Striche |
| 4 | 2.1 Notiz woanders gelöscht | Rückfrage „Behalten“ / „Notiz schließen“; bis zur Antwort wird nichts geschrieben | Notiz ohne Rückfrage schließen (Änderungen gingen verloren) oder ohne Rückfrage zurückschreiben (das Löschen des anderen Geräts wäre wirkungslos) |
| 5 | 2.1 Notiz woanders im Papierkorb | Hinweis mit „Wiederherstellen“ / „Notiz schließen“; die Notiz bleibt bis dahin offen und speichert weiter | Editor sofort schließen |
| 6 | 2.1 Gezeigte Seite woanders gelöscht, hier geändert | Seite bleibt und wird zurückgeschrieben, mit Hinweis | Seite verwerfen – eigene Änderungen gingen verloren |
| 7 | 2.1 Wartezeit, bevor Fehlendes als gelöscht gilt | 4 Sekunden | Sofort – ein Anbieter, der Dateien beim Austausch kurz entfernt, löste falsche Meldungen aus |
| 8 | 2.2 Hinweis bei der ersten Ordnerwahl | Eigener kurzer Hinweis vor dem Fenster des Systems, nur beim allerersten Mal | Hinweis nur in den Ansichten dahinter – während der Wahl, wo er gebraucht wird, wäre er nicht zu sehen |
| 9 | 2.3 Jahr im Copyright | „© 2026“, ab dem Folgejahr „© 2026–<Jahr>“ | Nur das laufende Jahr – das Jahr der ersten Veröffentlichung ginge verloren |
| 10 | 2.4 Unterscheidungsmerkmal des Symbols | Der Strich ist ein geschriebenes „w“ (Familie „…werk“) | Schnörkel der Vorlage – verwechselbar mit den Wellenlinien anderer Symbole |
| 11 | 2.4 Dunkles Symbol | Deckend mit den dunklen Flächenfarben aus `WerkDesign` | Durchsichtiger Grund, den das System füllt – Farbton nicht aus der Familie, und Bilder mit Alphakanal sind eine bekannte Quelle für Warnungen beim Hochladen |
| 12 | 2.4 Kleine Größen | Vereinfachte Fassung bis 80 Bildpunkte | Große Fassung verkleinern – dünne Linien, Ring und das „w“ verschwimmen |
| 13 | 2.5 Ein- und Ausschalten der Sperre | Beides verlangt den Ausweis | Ohne Ausweis – siehe Entscheidungen zu Schritt 0.1.2 |
| 14 | 2.5 Art des Ausweises | Face ID oder Touch ID, sonst Gerätecode | Nur Biometrie – nach Fehlversuchen käme niemand mehr hinein |
| 15 | 2.5 Abdeckung | Eigenes Fenster über allem, sobald die App inaktiv wird | Abdeckung in der Wurzelansicht – Formulare und Hinweise blieben sichtbar |
| 16 | 2.5 Start der App | Immer gesperrt, wenn die Sperre eingeschaltet ist, unabhängig von der Verzögerung | Verzögerung auch über einen Neustart hinweg – verlangte eine gespeicherte Uhrzeit, die sich verstellen lässt |
| 17 | 2.6 Ablage der Rahmen | Zusätzliche Datei `rahmen.json` je Seite, Formatversion bleibt 1 | Rahmen in `text.txt` oder `seite.json` – hätte eine bestehende Datei geändert und Formatversion 2 verlangt |
| 18 | 2.6 Was in der Handschrift markiert wird | Das ganze erkannte Wort | Der Teil des Worts – die Texterkennung liefert für Wortteile nur geschätzte Rahmen |
| 19 | 2.6 Wechsel zwischen den Treffern | Leiste mit zwei Pfeilen und Zähler, im Kreis | Wechsel durch Tippen auf die Markierung – ein Tipp soll die Markierung beenden |
| 20 | 2.6 Blättern bei bestehender Markierung | Fundstellen der anderen Seiten werden ebenfalls markiert | Markierung endet beim Blättern – weitere Fundstellen derselben Notiz blieben unentdeckt |
| 21 | 2.6 Treffer auf einer Seite ohne Rahmen | Diese Seite wird sofort nacherkannt, die Markierung erscheint danach | Warten auf den Durchlauf im Hintergrund – bei großen Ablagen kann der lange dauern |
| 22 | 2.6 Rahmen, die nicht mehr zur Handschrift passen | Größe und Prüfwert der Handschrift in der Datei; bei Abweichung neu erkennen | Rahmen ungeprüft verwenden – nach einer Änderung durch ein Gerät mit 0.1 stünden Markierungen an falschen Stellen |
| 23 | 2.7 Aufruf der Übersicht | Eigener Knopf links in der Seitennummern-Leiste; der Tipp auf die Seitenzahl schaltet weiterhin ebenfalls | Nur der neue Knopf – wer die Seitenzahl gewohnt ist, fände die Übersicht nicht mehr |
| 24 | 2.7 Merken der Übersicht | Die Leiste (Querformat) merkt sich das Gerät über Notizen und Neustarts hinweg; das Raster nie | Nichts merken – die „dauerhafte“ Leiste müsste in jeder Notiz neu eingeblendet werden |
| 25 | 2.7 Leiste gewählt, Gerät ins Hochformat gedreht | Es bleibt das Blatt; das Raster öffnet sich nur auf Wunsch | Raster von selbst öffnen – das Drehen verdeckte das Blatt, auf dem man gerade schreibt |
| 26 | 2.7 Seitenleiste der Bibliothek bei eingeblendeter Leiste | Holt man sie zurück, weicht die Leiste so lange | Knopf des Systems sperren – ein Knopf ohne Wirkung; oder beide zeigen – für das Blatt bliebe zu wenig Breite |
| 27 | 2.7 Ziel beim Ziehen | Loslassen auf einer Seite; die gezogene nimmt deren Stelle ein | Einfügemarke zwischen den Seiten – im Raster am Zeilenende zweideutig und mit dem Finger schwer zu treffen |
| 28 | 2.7 Neue Seite | „+“ fügt hinter der gezeigten (hervorgehobenen) Seite ein; zusätzlich „Neue Seite dahinter“ im Kontextmenü jeder Seite | Nur „+“ – zum Einfügen an anderer Stelle müsste man die Seite erst öffnen |
| 29 | 2.7 „Nach vorn“ und „Nach hinten“ | Bleiben im Kontextmenü neben dem Ziehen | Entfernen – Verschieben wäre ohne Ziehgeste nicht mehr möglich |
| 30 | 2.8 Strecke beim langen Druck („wenige Punkt“) | 6 Punkt am Bildschirm, gemessen als größte Entfernung vom Aufsetzpunkt | 10 Punkt wie die Systemgeste – kurze Zeichen (Punkt, Komma, Akzent) lägen näher an der Schwelle |
| 31 | 2.8 Langer Druck mit dem Lasso | Gilt nicht; der Auftrag nennt Schreibwerkzeuge und Radierer | Auch mit Lasso – wer eine Auswahl vor dem Verschieben kurz hält, öffnete die Palette |
| 32 | 2.8 Ort der Einträge „Auftrag“ und „Delegation“ in der Palette | Zwei beschriftete Knöpfe über der Scheibe | In der Mitte – kein Platz für Beschriftungen; unter der Scheibe – von der schreibenden Hand verdeckt |
| 33 | 2.8 Palette nahe am Rand | Mittelpunkt rückt so weit ein, dass alles sichtbar bleibt | Mittelpunkt genau an der Stelle – Einträge oder Stärkeregler lägen außerhalb |
| 34 | 2.8 iPhone | Kleine Auswahl „Auftrag“ / „Delegation“ an der Stelle des Fingerdrucks | Stiftpalette auch auf dem iPhone – Stifte und Farben haben dort keine Wirkung |
| 35 | 2.8 Schließen des Fensters mit Eingaben | Übernimmt die Eingaben; „Abbrechen“ verwirft sie | Verwerfen beim Schließen – ein Tipp daneben kostete das Getippte |
| 36 | 2.8 Erledigen und Wiederöffnen im Fenster | Ein Schalter „Erledigt“; der Vermerk bleibt beim Wiederöffnen gespeichert, wird aber nicht gezeigt | Zwei Knöpfe; Vermerk beim Wiederöffnen löschen – wer versehentlich öffnet, müsste neu tippen |
| 37 | 2.8 Entfernen | Mit Rückfrage | Sofort – die Datei ist danach gelöscht, ein Fehltipp nicht zurückzunehmen |
| 38 | 2.8 „Gleiche Höhe“ der Zeichen | Zeichen, deren Rahmen (samt Vermerk) sich berühren würden, rücken in die nächste freie Spalte; Abstand zur Blattkante 6 Punkt | Nur exakt gleiche Höhe – knapp versetzte Zeichen überdeckten einander |
| 39 | 2.8 Vorschläge für Empfänger | Aus den Delegationen der Ablage gelesen | Eigene Datei mit Empfängern – zweite Wahrheit, eigene Konflikte |
| 40 | 2.8 Knopf „Aufträge“ bei Platzmangel | In schmaler Darstellung (iPhone, geteilte Ansicht) im Menü „Mehr“ | Immer eigener Knopf – der Titel der Notiz würde auf dem iPhone abgeschnitten |
| 41 | 2.8 Merken der Listenwahl | Gruppierung merkt sich das Gerät; Art und Filter beginnen bei „Aufträge“ und „Offen“ | Alles merken – die Vorgabe „Offen“ des Auftrags gälte dann nur beim ersten Mal |
| 42 | 2.8 Erledigen aus der Liste | Ohne Vermerk; der Vermerk wird im Fenster ergänzt | Eingabe in der Liste – macht aus einem Tipp einen Dialog |
| 43 | 2.8 Stelle ohne langen Druck | „Zuletzt geschriebener Strich“ ist der letzte Strich der Zeichnung der Seite, auch nach einem Neustart | Nur Striche dieser Sitzung – die Stelle spränge nach dem Wiederöffnen in die Mitte |
| 44 | 2.8 Miniaturen | Zeichen erscheinen im Vorschaubild; Änderungen aus der Liste zeichnen es neu | Vorschau ohne Zeichen – Übersicht und Seite zeigten Verschiedenes |
| 45 | 2.8 Suche in der geöffneten Notiz | Markiert wird das Zeichen des Auftrags | Keine Markierung – der Treffer wäre auf der Seite nicht zu finden |
| 46 | 2.8 Konflikt bei gleicher Änderungszeit | Der Stand der eigentlichen Datei bleibt | Kopie gewinnt – ohne Grund würde der sichtbare Stand ersetzt |
| 47 | 2.8 Duplizierte Seite | Aufträge behalten Zustand, Datum und Vermerk; nur Kennung und Änderungszeit sind neu | Kopien wieder öffnen – „duplizieren“ hieße dann nicht mehr „gleich“ |
| 48 | 2.8 Überfällige Aufträge in der Liste | Datum eines offenen Auftrags vor heute erscheint rot | Keine Hervorhebung |
