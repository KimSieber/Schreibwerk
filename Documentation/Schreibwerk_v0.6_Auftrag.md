# Schreibwerk v0.6 – Auftrag

Dieses Dokument ist der vollständige Auftrag für Version 0.6: Befunde und Wünsche aus dem Gebrauch von 0.5 (SW-41, SW-51, SW-53, SW-54, SW-56 bis SW-65). Für die Umsetzung ist es die einzige Quelle; das Backlog wird erst nach Fertigstellung nachgezogen. Die Kennungen in Klammern (`SW-…`) dienen nur der späteren Zuordnung.

Es gelten alle Regeln aus `CLAUDE.md` (Entscheidungsregel, Dokumentation, Tests, Texte, Versionen). Rechner-, konto- und gerätebezogene Angaben stehen in `CLAUDE.local.md`.

## 1. Arbeitsweise für 0.6

- **Ein Durchgang ohne Rückfragen.** Entscheidungen nach der Entscheidungsregel treffen und in der Entwicklungsdokumentation begründen. Abschnitt 11 nennt die Entscheidungen, die dieser Auftrag schon getroffen hat; sie gelten, solange Kim nicht widerspricht.
- **Kims Anteil ist auf zwei Zeitpunkte begrenzt:**
  1. Start dieses Auftrags.
  2. Abnahme von 0.6: Hochladen nach TestFlight und Test auf iPad und iPhone sind ein Vorgang.

  Es gibt keinen Testbuild zwischendurch. Nichts in diesem Auftrag darf einen weiteren Eingriff verlangen. Was sich ohne echtes Gerät nicht klären lässt, kommt in die Prüfliste für echte Geräte.
- **Fehler zuerst.** Zwischenschritte in dieser Reihenfolge:

| Marke | Inhalt | Abschnitt |
|---|---|---|
| `v0.5.2` | Fehler: Fortsetzen an derselben Stelle (SW-56), Symbole (SW-63) | 2 |
| `v0.5.3` | Stift, Finger und Hand (SW-62, SW-54, SW-57, SW-58, SW-59) | 3 |
| `v0.5.4` | Notizbuch (SW-51, SW-53) | 4 |
| `v0.5.5` | Energie (SW-65) | 5 |
| `v0.5.6` | Handschrifterkennung (SW-41) | 6 |
| `v0.5.7` | Große PDF-Dateien (SW-64) | 7 |
| `v0.5.8` | Formen mit Füllung (SW-61) | 8 |
| `v0.5.9` | Notizzettel (SW-60) | 9 |
| `v0.6` | Abschluss | 10 |

- **Testdurchgang nach jedem Zwischenschritt:** `Werkzeuge/Pruefung/pruefen.sh` auf beiden Simulatoren, alle Prüfungen grün. Erst danach Commit und annotierte Marke. Ein Schritt ohne grünen Durchgang wird nicht markiert. Die Schritte `0.5.3`, `0.5.7`, `0.5.8` und `0.5.9` berühren Leisten, Fenster oder Gesten: die betroffenen Oberflächentests zusätzlich auf einem 11-Zoll-iPad im Vollbild, im Quer- und im Hochformat. 11 Zoll ist die Größe des Testgeräts.
- **Jede Marke ist ein abnahmefähiger Stand.** Auf `main` liegt nie ein halber Bereich; Begonnenes, das nicht fertig wird, bleibt auf einem eigenen Zweig. Lässt sich ein späterer Schritt nicht fertigstellen, wird 0.6 ohne ihn abgeschlossen, und das steht am Anfang der Entwicklungsdokumentation.
- **Vorab:** Die fortgeschriebenen Dokumente (`CLAUDE.md`, `README.md`, Gesamtkonzept, Entwicklungsdokumentation 0.5) und dieser Auftrag werden als erster Commit übernommen; `CLAUDE.md` nennt den Auftrag danach unter „Planung“ als vorliegend. `Documentation/Schreibwerk_Bildschirmfotos_Auftrag.md` gehört nicht dazu und bleibt unberührt.
- **Dateiformat:** Die Formatversion bleibt 1. Neues kommt als zusätzliche Datei oder als neuer Ordner hinzu, nie als neuer Wert in einer vorhandenen Datei. Grund: `PageElement.Kind` und `NoteKind` sind feste Aufzählungen; ein unbekannter Wert macht in 0.5 die ganze `seite.json` oder `notiz.json` unlesbar. `altversion_pruefen.sh` läuft zusätzlich gegen `v0.5.1`, und `BoardCompatTests.writeStorage` legt alle neuen Dateien mit an. Zu belegen ist: 0.5.1 übergeht sie und verändert sie nicht.
- **Neue Dateien und der Abgleich:** Für jede neue Datei gilt der Leseweg aus 0.4 (nicht geladen ist nicht leer) und die Behandlung von Konfliktkopien (`ConflictResolver`). Sie geht mit beim Duplizieren und Herauslösen einer Seite, beim Hinzufügen zu einem Notizbuch und beim Ordnerwechsel. Kennungen werden beim Kopieren erneuert.
- **Lücken im Auftrag:** nach der Entscheidungsregel entscheiden, nicht nachfragen; jede solche Entscheidung kommt in die Entwicklungsdokumentation unter „Entscheidungen zur Bestätigung“, mit gewähltem Weg und verworfener Alternative.
- **Ende:** siehe Abschnitt 10.

## 2. Schritt 0.5.2 – Fehler

### 2.1 Fortsetzen an derselben Stelle (SW-56)

**Befund:** Geht das iPad beim Schreiben in den Ruhezustand, ist Schreibwerk nach dem Entsperren nicht mehr im Vordergrund. Beim erneuten Start erscheint die Bibliothek; das Notizbuch muss neu geöffnet werden. Das passiert in Sitzungen häufig. Das iPad läuft überwiegend im Stromsparmodus, der die automatische Sperre verkürzt.

**Belegt im Quelltext:** Das geöffnete Dokument steht nur im Speicher (`LibraryView.path`, `@State`). Endet der Prozess, ist es weg. Die zuletzt gezeigte Seite je Notiz ist dagegen schon gemerkt (`PageMemory`).

**Nicht belegt: warum der Prozess endet.** Eine Systemdatei vom Testgerät (`JetsamEvent` vom 20.12.2026, in `Documentation/Intern/`, Unterordner mit den Analysedaten) wurde ausgewertet. Sie erklärt den Befund **nicht**: Beendet wurde dort ein Hilfsprozess des Systems, der sein eigenes Limit überschritt. Schreibwerk steht nicht in der Prozessliste, lief also zu diesem Zeitpunkt nicht, und freier Speicher war vorhanden. Für einen Speichermangel durch Schreibwerk gibt es damit keinen Beleg, er ist aber auch nicht ausgeschlossen.

**Vorgehen zur Ursache:**

1. Zuerst den Wechsel in den Hintergrund prüfen. `NoteEditorView` startet dort `Task { await model.flush() }`, ohne das System um Zeit zum Fertigwerden zu bitten; im Quelltext gibt es keinen Aufruf von `beginBackgroundTask`. Vermutung: Die App wird mitten in einem koordinierten Dateizugriff angehalten und deshalb vom System beendet. Dasselbe gilt für laufende Durchgänge von Abgleich, Bibliothek, Texterkennung und Vorschaubildern.
2. Das Sichern läuft künftig in einer Hintergrundaufgabe des Systems. Neue Dateizugriffe beginnen im Hintergrund nicht mehr, laufende werden zu Ende gebracht oder abgebrochen, bevor die Frist abläuft; danach wird die Aufgabe beendet. Gilt für Notiz, Whiteboard, Mindmap, Bibliothek und Übungsfeld.
3. Auf dem Mac mini nach Absturzberichten der App sehen (Xcode, Organizer), soweit sie ohne Oberfläche erreichbar sind. Liegt nichts vor, ist das kein Hindernis.
4. Speicherverbrauch prüfen: eine Notiz mit 50 Seiten durchblättern, Lupe öffnen und schließen, Whiteboard, PDF-Seiten. Der Verbrauch darf nicht mit jedem Schritt wachsen.
5. Die App hält künftig selbst fest, warum sie beendet wurde (Abschnitt 5.3). Damit lässt sich die Ursache nach der Abnahme belegen, falls der Befund bleibt.

**Wiederherstellen, unabhängig von der Ursache:**

- Beim Start öffnet die App das Dokument, das zuletzt offen war: Notiz, Whiteboard, Mindmap und ab 0.5.7 PDF-Dokument. Dieselbe Seite oder Auftragsliste, derselbe Zoom und derselbe Ausschnitt; war die Lupenleiste offen, ist sie es wieder, mit dem Fenster an derselben Stelle.
- Hat der Nutzer das Dokument selbst geschlossen, startet die App in der Bibliothek, im zuletzt gewählten Bereich.
- Gemerkt wird je Gerät in den Einstellungen, nicht in der Ablage: beim Öffnen, beim Blättern, nach dem Rollen und Zoomen (gebündelt) und beim Wechsel in den Hintergrund. Es darf nicht davon abhängen, dass die App ordentlich beendet wird.
- Die Dokumentart wird mitgemerkt. `LibraryView` leitet die Ansicht heute aus dem Bibliotheksstand ab; ist der beim Start noch nicht geladen, öffnete sich ein Whiteboard sonst als Notiz.
- Ist das Dokument noch nicht geladen, erscheint „Wird geladen …“. Liegt es im Papierkorb oder gibt es das Dokument nicht mehr, erscheint die Bibliothek ohne Fehlermeldung. „Zurück“ führt immer zur Bibliothek.
- Mit App-Sperre erst entsperren, dann dieselbe Stelle.
- War die App nur im Hintergrund und lebt noch, bleibt alles, wie es war: kein Neuladen, kein Sprung.
- Oberflächentests mit `-UITestStorage fresh` beginnen weiter in der Bibliothek. Ein eigener Test beendet die App und startet sie neu, je Dokumentart, auch mit Sperre.

**Bildschirm anlassen:** neue Einstellung „Bildschirm anlassen“ mit „Aus“, „5 Minuten“ und „10 Minuten“, je Gerät, **ab Werk aus**. Eingeschaltet verhindert sie die automatische Sperre, solange ein Dokument geöffnet ist, bis zur gewählten Zeit nach der letzten Eingabe; danach gilt wieder das System. Ein kurzer Text sagt, dass das Akku kostet. Beim Schließen des Dokuments und im Hintergrund wird die Verhinderung immer aufgehoben.

### 2.2 Eingefügtes Symbol ist nicht zu sehen (SW-63)

**Befund:** Beim Einfügen eines Symbols erscheint nur der Markierungsrahmen, gleich welches Symbol gewählt wird.

**Sehr wahrscheinliche Ursache, zuerst mit einem Test belegen:** `SketchInk.stroke` gibt den Strichpunkten die Breite des Werkzeugs (`InkMapping.width`) in voller Deckkraft. Das ist derselbe Fehler wie SW-48 und SW-49, den 0.5.1 nur für die Formenerkennung behoben hat: Beim Fineliner in geringer Stärke zeichnet PencilKit einen solchen Strich nicht sichtbar, bei anderen Stiften gerät er zu dick. `SketchTests` hält das falsche Maß sogar als Erwartung fest; dieser Test wird angepasst.

- Symbole bekommen Größe und Deckkraft aus `InkGauge`, wie die Formen. Dazu alle Stellen prüfen, an denen Schreibwerk selbst Striche baut, und als Regel in `CLAUDE.md` festhalten.
- Oberflächentest: alle acht Stiftarten in geringster und größter Stärke, auf Blatt und Whiteboard; das Symbol ist im Bild der Fläche sichtbar und liegt in Stärke und Deckkraft am echten Strich.
- Trifft die Vermutung nicht zu, Ursache suchen und beheben.
- **Die Symbole bleiben erhalten.** SW-61 ersetzt nur Rechteck und Ellipse, nicht die übrigen Vorlagen.
- Früher unsichtbar abgelegte Symbole und Formen bleiben unangetastet.

## 3. Schritt 0.5.3 – Stift, Finger und Hand

Die fünf Einträge hängen zusammen und werden als ein Regelwerk gebaut: Blättern mit dem Finger (3.3) würde ohne Handballenschutz (3.2) den Befund aus SW-62 verschlimmern. Die Regeln, welche Berührung was darf, liegen im Kern und sind dort getestet.

### 3.1 Seitenleiste nach oben (SW-62)

**Befund:** Beim Schreiben liegt der Handballen im unteren Teil des Bildschirms auf. Dabei wird das Blatt verschoben, geblättert oder eine neue Seite angelegt. Genau dort liegt heute die `PageBar` mit „Vorige“, „Nächste“ und „Neue Seite“.

- Auf dem iPad sitzt die `PageBar` unter der Stiftleiste. Sie zählt als Rand der Anzeige (`topCover`), das Blatt beginnt darunter. So flach wie möglich halten; ist die Breite da, darf sie neben Trefferleiste oder Hinweis in derselben Zeile stehen.
- Auf dem iPhone bleibt sie unten.
- Der Freiraum am unteren Blattrand (`bottomSpace`) wird auf dem iPad entsprechend kleiner. Die Leiste des gewählten Elements (`ElementBar`) und der Hinweis zur Formenerkennung bleiben unten.

### 3.2 Handballenschutz (SW-62)

Heute rollt auf dem iPad jede einzelne Fingerberührung das Blatt, wenn „Mit dem Finger zeichnen“ aus ist.

- **Während der Stift aufliegt und kurz danach** wirken Fingerberührungen nicht: kein Rollen, Blättern, Zoomen, kein Setzen oder Verschieben der Lupe, kein Tipp auf Auftragszeichen, kein langer Druck, kein Knopf der Seitenleiste.
- **Große Auflageflächen** wirken nie, auch ohne Stift. Maß ist `UITouch.majorRadius`; wächst eine Berührung erst nach dem Aufsetzen über die Schwelle, wird sie rückwirkend verworfen.
- **Hand vor dem Stift:** Setzt der Stift kurz nach einer Fingerberührung auf, die das Blatt schon bewegt hat, kehrt das Blatt an die Stelle zurück, an der es vor dieser Berührung stand.
- Zwei Finger zum Rollen und Zoomen bleiben möglich, außer solange der Stift schreibt.
- **Einstellung „Handballenschutz“** mit „Normal“, „Stark“ und „Aus“, je Gerät, ab Werk „Normal“. So lässt sich nach der Abnahme ohne neuen Build nachregeln. Startwerte:

| | Normal | Stark | Aus |
|---|---|---|---|
| Sperre nach dem Abheben des Stifts | 0,8 s | 3 s | keine |
| Auflagefläche gilt als Hand ab (`majorRadius`) | 35 pt | 28 pt | nie |
| Zurücksetzen, wenn der Stift folgt innerhalb von | 0,3 s | 0,6 s | nie |

- Die Startwerte sind Annahmen; der Simulator kennt keine Auflagefläche. Ist das Abgleichprotokoll an, hält die App je verworfener Berührung Größe und Grund fest, ohne Inhalte.
- Das Testgerät erkennt den schwebenden Stift nicht (Modell in `CLAUDE.local.md`). Die Lösung darf nicht darauf bauen.
- Der Schutz gilt auf Blatt, Whiteboard, Mindmap, im Schreibstreifen der Lupe und beim Üben. „Mit dem Finger zeichnen“ und das iPhone sind nicht betroffen.
- **Hinweis zum Bau:** Das Rollen gehört `PKCanvasView` selbst; der bisherige Weg ist `require(toFail:)` (siehe `LensFrameView`). Ob Finger oder Stift, steht beim Treffertest noch nicht verlässlich fest (Entwicklungsdokumentation 0.5, Entscheidung 23) – deshalb Gesten nach Berührungsart, nicht `hitTest`.

### 3.3 Mit den Fingern blättern (SW-54)

- Nur wenn „Mit dem Finger zeichnen“ aus ist, und auf dem iPhone immer.
- **Ein Finger zieht das Blatt über seinen rechten oder linken Rand hinaus.** Beim Loslassen jenseits der Schwelle wird geblättert: nach links gezogen zur nächsten, nach rechts zur vorigen Seite. Unter der Schwelle federt das Blatt zurück.
- Schwelle: 90 Punkt Fingerweg über den Rand, waagerechter Anteil mindestens doppelt so groß wie der senkrechte. Ab der Schwelle zeigt der Rand einen Pfeil mit der Zielseite, damit klar ist, was das Loslassen bewirkt.
- Ist das Blatt vergrößert, muss es beim Beginn der Geste schon am Rand liegen. Ein schneller Schwung aus der Mitte blättert nicht.
- Vor Seite 1 liegt die Auftragsliste, wenn es sie gibt (4.2); auch dort und zurück wird so geblättert. **Am Ende entsteht keine neue Seite**, das Blatt federt zurück.
- Vor dem Blättern wird gespeichert wie bisher. Fasst der Finger die Lupe, einen Auftrag, ein Element oder einen Notizzettel, wird nicht geblättert.
- Die Zurück-Geste der Navigation bleibt im Editor abgeschaltet, wie heute.

### 3.4 Lupe durch Tippen setzen (SW-57)

- Ist die Lupenleiste offen, setzt ein kurzer **Fingertipp** auf das Blatt das Lupenfenster mit seiner Mitte an diese Stelle, am Blattrand begrenzt. Größe und Vergrößerung bleiben.
- Ein Tipp im Inneren des Fensters ändert nichts. Tipps auf Auftragszeichen, Elemente und Notizzettel gelten diesen.
- Das Blatt selbst bewegt sich dabei nicht, solange das Fenster sichtbar ist.
- Nicht, wenn „Mit dem Finger zeichnen“ an ist. Der **Stift** schreibt auf dem Blatt weiter wie bisher, auch einen Punkt.

### 3.5 Auftragszeichen (SW-58, SW-59)

- **Der Stift öffnet das Fenster nie.** Er schreibt und radiert auf und neben dem Zeichen wie auf freiem Papier; auch Lasso und langer Druck mit dem Stift funktionieren dort. Heute nimmt `AssignmentMarksView` jede Berührung auf dem Zeichen und 7 Punkt darum herum an.
- **Der Finger öffnet es per Tipp** wie bisher, auch wenn „Mit dem Finger zeichnen“ an ist.
- **Der Finger verschiebt das Zeichen**, indem er es nach oben oder unten zieht. Es bleibt am Rand und auf dem Blatt; waagerecht bewegt es sich nicht. Das Blatt rollt dabei nicht. Ein Erledigungsvermerk wandert mit. Nebeneinander stehende Zeichen ordnen sich beim Loslassen neu (`AssignmentLayout`).
- Geändert wird nur die Höhe `y` des Auftrags; gespeichert und abgeglichen wie jede andere Änderung. Gilt auf iPad und iPhone.
- Bedienungshilfen: Auslösen öffnet das Fenster; dazu zwei Aktionen „Nach oben verschieben“ und „Nach unten verschieben“.

**Tests für Abschnitt 3:** Regelwerk im Kern vollständig (Reihenfolge Hand und Stift, wachsende Auflagefläche, alle drei Stufen, alle Schwellen des Blätterns). Oberflächentests für Blättern mit dem Finger auf Blatt, vergrößertem Blatt, Auftragsliste, letzter Seite und iPhone; Lupe tippen; Auftragszeichen tippen und ziehen; Stift am Zeichen; Lage der Seitenleiste. Bestehende Tests, die die Seitenleiste unten erwarten, werden angepasst.

## 4. Schritt 0.5.4 – Notizbuch

### 4.1 Seite herauslösen, Verschieben oder Kopieren (SW-51)

**Aus dem Notizbuch heraus**

- Kontextmenü der Seitenübersicht (Leiste und Raster) im Notizbuch: Untermenü „Als eigene Notiz“ mit **„Verschieben“** und **„Kopieren“**.
- Es entsteht eine lose Notiz mit dieser Seite: Papier, Handschrift, Elemente, Anhänge, Aufträge, erkannter Text, Vorschaubild. Neue Kennungen für Seite und Aufträge.
- Titel „<Notizbuch> – Seite <n>“, Ordner und Farbe wie das Notizbuch.
- „Verschieben“ entfernt die Seite danach aus dem Notizbuch, „Kopieren“ lässt sie stehen. War es die einzige Seite, bekommt das Notizbuch wie beim Löschen eine leere.
- Das Notizbuch bleibt geöffnet. Hinweis „Als eigene Notiz gespeichert“ mit **„Rückgängig“**, verschwindet nach einigen Sekunden. „Rückgängig“ stellt nach dem Verschieben die Seite an ihrer alten Stelle wieder her und entfernt die neue Notiz; nach dem Kopieren entfernt es nur die neue Notiz. Wurde die neue Notiz inzwischen auf einem anderen Gerät geändert, wird sie nicht gelöscht, sondern in den Papierkorb gelegt.

**In ein Notizbuch hinein**

- Im Kontextmenü der losen Notiz wird „Zu Notizbuch hinzufügen“ zum Untermenü mit **„Verschieben …“** und **„Kopieren …“**, danach die Auswahl des Notizbuchs. „Verschieben“ ist das heutige Verhalten; bei „Kopieren“ bleibt die lose Notiz, wo sie ist.
- Ziehen und Ablegen bleibt Verschieben. „Rückgängig“ im Hinweis gilt für beide Wege.

**Ablage:** Schreibreihenfolge wie bei `NoteAppend`: erst die Kopie vollständig schreiben, dann das Ziel ergänzen, zuletzt die Quelle entfernen. Bei einem Abbruch bleibt nichts Halbes stehen und nichts geht verloren. Ist etwas nicht vollständig geladen, wird nichts geschrieben. Tests: Abbruch zwischen allen Schritten, nicht geladener Stand, gleichnamige Anhänge, Notizbuch auf einem zweiten (nachgebildeten) Gerät geöffnet.

### 4.2 Auftragsliste nur bei Aufträgen (SW-53)

- Die Seite „Aufträge“ erscheint nur, wenn das Notizbuch mindestens einen Auftrag hat, offen oder erledigt. Kein Schalter.
- Sie kommt mit dem ersten Auftrag hinzu und verschwindet mit dem letzten. Die gezeigte Seite und die Seitenzahlen ändern sich dadurch nicht. Steht die Liste gerade offen, wenn der letzte Auftrag verschwindet, erscheint Seite 1.
- Sind Aufträge noch nicht geladen, erscheint die Liste, sobald sie da sind. „Fehlt“ wird nie aus „noch nicht geladen“ geschlossen.
- Gilt für Blättern, „Zum Anfang“, Seitenübersicht, gemerkte Seite, Schalter „Auftragsliste im PDF“ und PDF-Export. `NoteEditorModel.hasList` ist dafür die eine Stelle.

## 5. Schritt 0.5.5 – Energie (SW-65)

**Befund:** Schreibwerk verbraucht die Batterie schneller als andere Apps.

**Belegt im Quelltext:** Eine geöffnete Notiz fragt alle 3 Sekunden den Ordner beim Cloud-Anbieter ab, Whiteboard und Mindmap alle 4, die Bibliothek alle 10 – auch wenn nichts geschieht und unabhängig vom Stromsparmodus. Jede Abfrage frischt mit der höchsten Stufe auf und weckt den Anbieter mit. Dabei läuft schon ein Beobachter (`NoteWatcher`), der Änderungen meldet.

### 5.1 Seltener abfragen

| Zustand | Notiz, Whiteboard, Mindmap | Bibliothek |
|---|---|---|
| In den letzten 2 Minuten kam eine fremde Änderung an | 3 s | 10 s |
| sonst | 15 s | 30 s |
| Stromsparmodus | 30 s | 60 s |
| Während geschrieben wird | keine Abfrage, holt die nächste Schreibpause nach | – |

- Eine Meldung des Beobachters, die Rückkehr in den Vordergrund und das Öffnen eines Dokuments prüfen weiterhin sofort.
- Im Stromsparmodus gilt der Wert der dritten Zeile auch nach einer fremden Änderung.
- **Die Stufe des Auffrischens bleibt die höchste.** Der Abgleich ist auf echten Geräten bestätigt (SW-8) und darf nicht leiden; geändert wird nur, wie oft gefragt wird. Alle Tests mit `ProviderDouble` bestehen unverändert, dazu neue für die Abstände und den Wechsel zwischen ihnen.

### 5.2 Weniger Arbeit nebenbei

- Eigenes Schreiben löst keinen vollen Durchgang des Abgleichs aus, soweit der Stand als eigener erkannt wird.
- Gespeichert wird weiter 0,9 s nach der letzten Änderung, neu aber **spätestens alle 15 s**, auch wenn ohne Pause geschrieben wird. Heute verschiebt jeder Strich das Speichern erneut.
- Texterkennung und Vorschaubilder entstehen nicht, während geschrieben wird; im Stromsparmodus nur für das, was gerade gebraucht wird.
- Schreibstreifen der Lupe, Miniatur und Aufleuchten auf unnötiges Neuzeichnen prüfen.

### 5.3 Messen

- **Vorher und nachher messen** und in der Entwicklungsdokumentation als Tabelle nennen: Dateizugriffe je Minute und Prozessorzeit je Minute bei offener, unberührter Notiz, beim Schreiben und in der Bibliothek. Ziel für die unberührte Notiz: höchstens ein Viertel der heutigen Zugriffe. Ein Test hält die Zahl der Zugriffe im Ruhezustand fest.
- Den Akkuverbrauch selbst belegt erst das Gerät; der Bildschirm hat daran einen großen Anteil. Keine Aussage zur Akkulaufzeit ohne Messung.
- **Aufzeichnung am Gerät:** Ist das Abgleichprotokoll eingeschaltet, schreibt die App die täglichen Werte von MetricKit dazu: Gründe für das Beenden der App (Speicher, Zeitüberschreitung, gesperrte Datei, Absturz), Prozessorzeit, Schreibvolumen, Absturz- und Hängeberichte. Nur in den Ordner `Protokoll/` der eigenen Ablage, keine Übertragung, keine Notizinhalte. Der Text zum Schalter in den Einstellungen nennt das. Eine kurze Auswertung liest `Werkzeuge/Pruefung/protokolle_pruefen.py`.

## 6. Schritt 0.5.6 – Handschrifterkennung (SW-41)

**Ergebnis der Prüfung:** Ein echtes Training auf eine einzelne Handschrift bietet keine bekannte Schnittstelle des Systems; vorgegebene Übungstexte brächten nichts. Realistisch sind zwei Stufen: eine bessere Erkennung (dieser Schritt) und später „Korrigieren und merken“ (nicht in 0.6, siehe Abschnitt 12).

Heute erkennt Vision ein **Bild** der Seite. Seit iOS und iPadOS 27 gibt es in PencilKit `PKStrokeRecognizer`: Er liest die **Striche** selbst, läuft auf dem Gerät und liefert den wahrscheinlichsten Text, mehrdeutige Lesarten für die Suche (`indexableContent`) und Fundstellen mit Rahmen (`search`).

1. **Zuerst prüfen:** Steht Deutsch in `supportedLanguages`? Das ist nicht belegt. Fehlt es, bleibt es bei Vision, der Schritt endet mit diesem Befund in der Entwicklungsdokumentation, und nichts wird umgebaut. Die Aussage des Simulators dabei als solche kennzeichnen.
2. **Vergleichen:** Beide Erkennungen auf denselben Strichen messen, mit der Schrift aus den Vorführinhalten (`DemoHand`). Synthetische Schrift belegt nur, dass der Weg trägt, nicht die Güte bei echter Handschrift. Die Ablage des Nutzers wird dafür nicht gelesen.
3. **Einbauen:** ab iOS/iPadOS 27 die neue Erkennung mit Deutsch und Englisch, auf 26 weiter Vision. Mindestversion bleibt 26. Gilt für Seiten, Kacheln und Knoten.
   - `text.txt` enthält den wahrscheinlichsten Text, wie bisher. Die weiteren Lesarten kommen in eine eigene Datei daneben und dienen nur der Suche, nicht dem Blatt „Erkannter Text“.
   - Die Lage der Wörter (`rahmen.json`) muss für das Hervorheben erhalten bleiben: aus der Suche der neuen Erkennung oder, wo sie nichts liefert, wie bisher aus Vision.
   - Je Zeichnung ein eigener Erkenner; ihn für andere Zeichnungen weiterzuverwenden, führt nach Berichten anderer Entwickler zu Fehlern.
   - Vermerkt wird, womit erkannt wurde (Erkennung und ihre Version). Ein Gerät mit der alten Erkennung überschreibt kein Ergebnis der neuen.
4. **Bestand nachziehen:** Vorhandene Seiten werden schrittweise neu erkannt, je Durchgang wenige, nur wenn nicht geschrieben wird, nicht im Stromsparmodus. „Neu erkennen“ im Blatt „Erkannter Text“ geht sofort.

## 7. Schritt 0.5.7 – Große PDF-Dateien (SW-64)

**Zweck:** Eingescannte Papiernotizbücher (etwa 60 MB) stehen in der Bibliothek neben den neuen und lassen sich ansehen. Keine Bearbeitung, keine Notizen darauf.

**Warum nicht über „PDF als Seiten“ (belegt im Quelltext):** `loadCurrentPage` liest bei jedem Blättern die ganze Datei neu und baut daraus ein neues `PDFDocument`. `SearchIndexer.indexMissingPages` liest sie je Seite einmal und hält alle Kopien gleichzeitig im Speicher. Das Laden einer Datei bricht nach 20 Sekunden ab (`fileDeadline`), und alle Zugriffe laufen nacheinander durch `LibraryService`; ein langer Download hielte alles andere auf.

### 7.1 Dokumentart „PDF“

- Bibliothek, Anlegen: „PDF hinzufügen …“ mit Dateiauswahl. Das PDF erscheint als Karte mit der ersten Seite als Bild und einer Kennzeichnung „PDF“. Titel (vorbelegt mit dem Dateinamen), Farbe, Ordner, Papierkorb, Duplizieren und Sortierung wie bei anderen Dokumenten.
- **Ansicht:** eine Seite zur Zeit; blättern mit dem Finger (Regeln aus 3.3) und über dieselbe Seitenleiste, ohne „Neue Seite“; Seitenübersicht; zoomen und rollen; die zuletzt gezeigte Seite wird je Gerät gemerkt. Keine Stiftleiste, keine Aufträge. Teilen der Datei über „Mehr“. iPad und iPhone.
- **Suche:** Titel in der Bibliothek. Enthält die Datei Text, ist er im geöffneten PDF durchsuchbar. Gescannte Handschrift wird nicht erkannt.
- **Ablage:** eigener Ordner `Dokumente/<UUID>/` mit `dokument.json`, `datei.pdf` und `vorschau.jpg`, nach dem Vorbild von `Flaechen/`. Eine neue Art in `NoteKind` darf nur in diesem Ordner vorkommen.

### 7.2 Umgang mit der Größe

- Kopiert wird als Datei, nie über den Arbeitsspeicher. Geöffnet wird von einer Adresse, nie aus `Data`: Die App legt beim Öffnen eine lokale Kopie in den Cache des Geräts und zeigt diese. Der Cache ist begrenzt und wird vom Ältesten her geleert.
- **Ein `PDFDocument` je geöffneter Datei**, das wiederverwendet wird. Berichten zufolge gibt PDFKit unter iPadOS 26 bei jedem neu erzeugten und gezeichneten `PDFDocument` Speicher nicht mehr frei. Undokumentierte Schalter werden nicht benutzt.
- Hinzufügen und erstes Laden zeigen einen Fortschritt oder „Wird geladen …“ und lassen sich abbrechen; der Rest der App bleibt bedienbar. Die Frist richtet sich nach der Dateigröße. Jedes Gerät lädt die Datei einmal.
- Abfragen in Abständen lesen von dieser Datei nur den Stand, nie den Inhalt.

### 7.3 „PDF als Seiten“ absichern

Die Funktion bleibt, liest aber die Datei einer geöffneten Notiz nur einmal, benutzt dasselbe `PDFDocument` weiter und erkennt den Text Seite für Seite, ohne mehrere Kopien zu halten. Dasselbe gilt für Vorschaubilder und Export.

**Tests:** erzeugte Bild-PDF mit 60 MB und mindestens 120 Seiten: hinzufügen, öffnen, 50 Seiten blättern, schließen, erneut öffnen, dabei Obergrenze für den Speicher prüfen; Abbruch beim Hinzufügen; Anbieter liefert langsam (`ProviderDouble`); beschädigte, leere und kennwortgeschützte Datei mit verständlicher Meldung. Die Testdatei wird erzeugt und nicht versioniert.

## 8. Schritt 0.5.8 – Formen mit Füllung (SW-61)

- „Einfügen“ › „Form“ mit **Rechteck** und **Ellipse**. Wie beim Symbol bestimmt ein Tipp die Stelle; danach ist die Form gewählt, mit Griffen.
- **Leiste der gewählten Form:** Füllfarbe (auch „keine“), Deckkraft der Füllung (25, 50, 100 %), Linienfarbe (auch „keine“), Linienstärke (drei Stufen), Duplizieren, Löschen. Linie und Füllung können nicht beide „keine“ sein. Farben aus dem gemeinsamen Farbspeicher. Neue Formen beginnen mit 25 % Füllung in der Farbe des gewählten Stifts und mittlerer Linie; danach gelten die zuletzt benutzten Werte, je Gerät.
- Größe frei ändern über Griffe an den Ecken und an den Seitenmitten, sodass sich Breite und Höhe auch getrennt ändern lassen. Kein Drehen, keine runden Ecken.
- **Lage:** immer hinter der Handschrift, über dem Papier und einer PDF-Seite, unter Textfeldern und Bildern; bei mehreren Formen liegt die neuere oben. Mit dem Stift wird darüber geschrieben, ohne die Form zu berühren.
- **Ändern im Modus „Textfelder und Bilder“**, dessen Name die Formen künftig einschließt; auf dem iPhone immer. Radierer und Lasso erfassen Formen nicht.
- „Rückgängig“ und „Wiederholen“ gelten für Einfügen, Ändern und Löschen einer Form, so weit das heute für Textfelder und Bilder gilt.
- Gilt auf **Blatt und Whiteboard**. Erscheint in Vorschaubild, Miniatur und PDF-Export (dort als Vektor).
- **Ablage:** eine Datei je Form, `Formen/<UUID>.json` bei der Seite und bei der Fläche. Nicht als Element in `seite.json` (siehe Abschnitt 1, Dateiformat). Unbekannte Felder bleiben erhalten; bei Konflikten gilt der jüngere Stand.

## 9. Schritt 0.5.9 – Notizzettel (SW-60)

**Zweck:** ein Klebezettel auf einer Seite, als Merker, meist später wieder entfernt.

- „Einfügen“ › „Notizzettel“; ein Tipp bestimmt die Stelle. Startgröße etwa 160 × 160 Punkt.
- **Fünf Farben:** Gelb, Rosa, Blau, Grün, Orange, jederzeit änderbar. Oben ein etwas dunklerer Klebestreifen.
- **Der Zettel verdeckt das Blatt darunter**, auch vorhandene Handschrift, Formen, Textfelder und Bilder.
- **Der Stift schreibt direkt auf den Zettel**, mit dem gewählten Stift und dem Radierer, ohne ihn vorher zu öffnen. Ein Strich, der auf dem Zettel beginnt, gehört zum Zettel und endet an seinem Rand; ein Strich, der auf dem Blatt beginnt, gehört zum Blatt. Ist „Mit dem Finger zeichnen“ an, gilt das auch für den Finger.
- **Verschieben** am Klebestreifen mit Finger oder Stift; mit dem Finger auch im Inneren, wenn er nicht zeichnet. **Größe** am Griff unten rechts; die Handschrift behält ihre Größe und ihren Platz, was über den Rand reicht, ist verdeckt und nicht verloren.
- **Tipp mit dem Finger** wählt den Zettel; Leiste mit Farbe, Duplizieren, Löschen und **„Auf andere Seite“** mit „Vorige Seite“, „Nächste Seite“ und „Seite wählen …“. Der Zettel behält dort Lage, Größe und Inhalt; Hinweis mit „Rückgängig“. Ein Zettel auf einer Seite kleineren Formats rückt ganz auf das Blatt.
- „Rückgängig“ und „Wiederholen“ gelten für Striche auf dem Zettel sowie für Einfügen, Verschieben, Größe, Farbe und Löschen, in einer gemeinsamen Folge mit dem Blatt. Die Grundsätze aus 0.5 gelten: Entferntes kommt durch kein Zusammenführen zurück (`RemovalLedger` mit eigener Einheit), Flächen bekommen neu aufgebaute Zeichnungen.
- Handschrift auf Zetteln wird erkannt und gefunden, die Fundstelle auf dem Zettel hervorgehoben. Zettel erscheinen in Vorschaubild, Seitenübersicht und PDF-Export.
- **iPhone:** ansehen, verschieben, Farbe und Größe ändern, löschen, auf andere Seite; nicht schreiben.
- **Nicht** auf Whiteboard, Mindmap, PDF-Dokument und Auftragsliste. Der Schreibstreifen der Lupe schreibt auf das Blatt; liegt ein Zettel im Fenster, ist er dort zu sehen, aber nicht beschreibbar.
- **Leistung:** nur der Zettel, auf dem geschrieben wird, braucht eine eigene PencilKit-Fläche; die übrigen zeigen ein Bild.
- **Ablage:** `Zettel/<UUID>.json` (Lage, Größe, Farbe), daneben `.data` (Handschrift) und `.txt` (erkannter Text), im Ordner der Seite. Beim Wechsel der Seite wird zuerst am Ziel geschrieben, dann an der Quelle entfernt. Zusammengeführt wird die Handschrift strichweise, die Beschreibung nach jüngerem Stand.

**Tests:** jeder Weg oben auf iPad und iPhone; Strich über den Rand in beide Richtungen; Zettel über Handschrift; Rückgängig quer über Blatt und Zettel; Formenerkennung auf dem Zettel; Abbruch beim Seitenwechsel; zwei nachgebildete Geräte schreiben auf denselben Zettel; Konfliktkopie; Seite mit 20 Zetteln.

## 10. Abschluss 0.6 und Dokumente

- Version `0.6`, Build 15.
- `CLAUDE.md` und Gesamtkonzept: Entwicklungsstand, Umfang 0.6, Architektur (Regelwerk der Berührungen, Dokumentart PDF, Formen, Zettel, Erkennung), Dateiformat, tragende Entscheidungen, „Nicht einzeln belegt“, „Wo was steht“, Marken; Verweis auf diesen Auftrag. `README.md`: Stand und Funktionen.
- `CLAUDE.local.md`: Stand der Verteilung, Sprint „Version 0.6“.
- `Documentation/Schreibwerk_v0.6_Entwicklungsdokumentation.md`: je Zwischenschritt Inhalt, Ursachen von SW-56 und SW-63, Messwerte zu SW-65, Ergebnis des Vergleichs zu SW-41, Entscheidungen mit Begründung, Tests, bekannte Grenzen, „Entscheidungen zur Bestätigung“.
- Dialogverzeichnis, deutsche und englische Texte und Bedienungshilfen für alles Neue.
- **Prüfliste für echte Geräte**, darin mindestens:
  1. Beim Schreiben das iPad in den Ruhezustand gehen lassen, im Stromsparmodus, kurz und länger als 30 Minuten; danach dieselbe Stelle. Auch nach Beenden der App über den App-Umschalter.
  2. „Bildschirm anlassen“.
  3. Symbole mit allen genutzten Stiften, besonders dem Fineliner in geringer Stärke.
  4. Eine Seite mit aufgelegter Hand schreiben, oben und unten auf dem Blatt; Stufen „Normal“ und „Stark“.
  5. Mit dem Finger blättern, auch vergrößert; Lupe tippen.
  6. Mit dem Stift neben und über ein Auftragszeichen schreiben; Zeichen mit dem Finger verschieben.
  7. Seite herauslösen und Notiz hinzufügen, je Verschieben und Kopieren, mit „Rückgängig“; Notizbuch mit und ohne Aufträge.
  8. Abgleich zwischen iPad und iPhone mit den neuen Abständen, normal und im Stromsparmodus; auch für Formen, Zettel und PDF.
  9. Erkannter Text einer eigenen Seite, Vergleich mit 0.5; Suche danach.
  10. Ein eingescanntes Notizbuch von etwa 60 MB hinzufügen, auf beiden Geräten öffnen und durchblättern.
  11. Formen und Notizzettel mit dem Stift; Zettel auf eine andere Seite.
  12. Akku: einen Arbeitstag mit eingeschaltetem Abgleichprotokoll, danach Anteil von Schreibwerk in den Batterie-Einstellungen.
- Aus dem Stand der Marke `v0.6` ein signiertes Release-Archiv erzeugen, das in Xcode unter „Organizer“ erscheint; gelingt das ohne die Oberfläche von Xcode nicht, steht das am Anfang der Entwicklungsdokumentation, und Kim archiviert selbst aus der Marke. Das Hochladen nach TestFlight übernimmt Kim.

## 11. Entscheidungen dieses Auftrags

Nr. 1 bis 16 sind mit Kim abgestimmt (22.12.2026). Nr. 17 bis 23 hat der Auftrag ergänzt; sie gelten, solange Kim nicht widerspricht, und kommen mit in die „Entscheidungen zur Bestätigung“.

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 1 | Alle 14 Einträge in 0.6, Fehler zuerst | Aufteilen auf 0.6 und 0.7 | ein Durchgang, eine Abnahme |
| 2 | App öffnet dasselbe Dokument mit Seite, Zoom und Ausschnitt | nur die Bibliothek mit Hinweis auf das letzte Dokument | Sitzungen werden nicht mehr unterbrochen |
| 3 | „Bildschirm anlassen“ als Einstellung, ab Werk aus | immer anlassen | kostet Akku |
| 4 | Symbole beheben und behalten; Unsichtbares von früher bleibt | Symbole entfallen lassen | Formen ersetzen nur zwei der Vorlagen |
| 5 | Seitenleiste auf dem iPad unter der Stiftleiste | unten lassen | sie liegt sonst unter der Hand |
| 6 | Handballenschutz in drei Stufen | feste Werte | nur am echten Gerät einstellbar, ohne neuen Build |
| 7 | Blättern durch Ziehen über den Rand, keine neue Seite am Ende | Wischen an beliebiger Stelle | kein versehentliches Blättern |
| 8 | Fingertipp setzt die Lupe mittig, Stift schreibt | auch mit dem Stift tippen | Punkte bleiben schreibbar |
| 9 | Stift öffnet Aufträge nie; Finger tippt und zieht | kleinere Trefferfläche für beide | der Stift bleibt Schreibwerkzeug |
| 10 | Verschieben und Kopieren in beiden Richtungen, mit „Rückgängig“ | Rückfrage vor jedem Vorgang | umkehrbar statt unterbrechend |
| 11 | Auftragsliste nur bei Aufträgen | Schalter je Notizbuch | kein Zutun nötig |
| 12 | Notizzettel mit eigener Handschrift, Seitenwechsel über das Menü | Zettel als Gruppe von Strichen des Blatts | er muss Vorhandenes verdecken und als Ganzes wandern |
| 13 | Rechteck und Ellipse als eigene Ebene hinter der Handschrift | erkannte Formen füllen | bleibt änderbar und stört das Schreiben nicht |
| 14 | Eigene Dokumentart PDF, nur ansehen | „PDF als Seiten“ für große Dateien | Speicher und Ladezeit |
| 15 | Neue Erkennung ab iPadOS 27, sofern Deutsch | Übungstexte; eigenes Modell | kein Zugang zum Training; unverhältnismäßig |
| 16 | Abfragen 3, 15 und 30 s; Aufzeichnung der Beendigungsgründe | feste 3 s; niedrigere Stufe des Auffrischens | weniger Energie, ohne den bestätigten Abgleich zu gefährden |
| 17 | Vergrößertes Blatt muss zum Blättern schon am Rand liegen | blättern in einem Schwung | kein Blättern beim Verschieben |
| 18 | „Als eigene Notiz“ nur im Notizbuch | auch in mehrseitigen losen Notizen | so gewünscht |
| 19 | Beim Kopieren werden Aufträge mitkopiert | Kopie ohne Aufträge | die Kopie ist vollständig |
| 20 | PDF wird aus einer lokalen Kopie im Cache gezeigt | direkt aus dem Ordner des Anbieters | der Anbieter kann die Datei jederzeit auslagern |
| 21 | Beim Ändern der Zettelgröße bleibt die Handschrift, wie sie ist | mitskalieren | wie beim echten Zettel; nichts geht verloren |
| 22 | Speichern spätestens alle 15 s | nur nach einer Schreibpause | weniger Verlust, falls die App beendet wird |
| 23 | Formen, Zettel und PDF als eigene Dateien und Ordner | neue Werte in vorhandenen Dateien | 0.5 könnte Seite oder Notiz sonst nicht mehr lesen |

## 12. Ausdrücklich nicht in 0.6

- **SW-41, zweite Stufe „Korrigieren und merken“** (0.7): Der erkannte Text lässt sich verbessern, und Schreibwerk wendet wiederkehrende Korrekturen selbst an. Erst sinnvoll, wenn die neue Erkennung mit echter Handschrift bewertet ist.
- Einträge ohne Sprint: SW-10, SW-14, SW-16 bis SW-18, SW-55
- Notizzettel auf Whiteboard und Mindmap; Notizzettel durch Ziehen über den Blattrand auf eine andere Seite bringen
- Formen drehen, weitere Formen, erkannte Formen füllen
- Notizen auf PDF-Dokumenten, Texterkennung in gescannten PDF-Dateien
- Nachträgliches Reparieren früher unsichtbar abgelegter Striche
- Abgleich mit anderen Cloud-Anbietern als dem im Test verwendeten
- Lupenleiste und Aufträge auf Whiteboard und Mindmap; Webseite und App-Store-Eintrag
