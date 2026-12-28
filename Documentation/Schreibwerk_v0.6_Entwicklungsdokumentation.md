# Schreibwerk v0.6 – Entwicklungsdokumentation

Stand: 25.12.2026. Version 0.6 (Build 15) „Befunde und Wünsche aus dem Gebrauch von 0.5“ ist nach `Documentation/Schreibwerk_v0.6_Auftrag.md` umgesetzt und im Simulator geprüft. **Der Test auf echten Geräten ist seit dem 25.12.2026 durch;** seine beiden Fehler (SW-70, SW-71) behebt Version 0.6.1. Offen ist nur der Akkuverbrauch (SW-65), der im Ganztageseinsatz geprüft wird (Testvermerk SW-73). Alle acht Zwischenschritte sind enthalten.

Das signierte Release-Archiv aus der Marke `v0.6` ist auf der Kommandozeile erstellt und erscheint in Xcode unter „Organizer“. Die Verteilung über TestFlight ist veranlasst (25.12.2026).

Das Dokument endet mit den Entscheidungen, die der Auftrag offenließ, den bekannten Grenzen und der Prüfliste für echte Geräte.

## Zwischenschritte

| Marke | Inhalt | Stand |
|---|---|---|
| `v0.5.2` | Fehler: Fortsetzen an derselben Stelle, geordneter Wechsel in den Hintergrund, „Bildschirm anlassen“ (SW-56); eingefügte Symbole sind zu sehen (SW-63) | fertig |
| `v0.5.3` | Stift, Finger und Hand: Seitenleiste oben und Handballenschutz (SW-62), blättern mit dem Finger (SW-54), Lupe tippen (SW-57), Auftragszeichen (SW-58, SW-59) | fertig |
| `v0.5.4` | Notizbuch: Seite als eigene Notiz, verschieben oder kopieren (SW-51); Auftragsliste nur bei Aufträgen (SW-53) | fertig |
| `v0.5.5` | Energie: seltener abfragen, weniger nebenbei, Aufzeichnung der Beendigungsgründe (SW-65, SW-56) | fertig |
| `v0.5.6` | Handschrifterkennung aus den Strichen ab iOS und iPadOS 27 (SW-41) | fertig |
| `v0.5.7` | Große PDF-Dateien ansehen; „PDF als Seiten“ abgesichert (SW-64) | fertig |
| `v0.5.8` | Formen mit Füllung (SW-61) | fertig |
| `v0.5.9` | Notizzettel (SW-60) | fertig |
| `v0.6` | Gesamtprüfung, Abschluss der Dokumentation (Build 15) | fertig |

## Schritt 0.5.2 – Fehler (SW-56, SW-63)

### Fortsetzen an derselben Stelle (SW-56)

**Befund.** Geht das iPad beim Schreiben in den Ruhezustand, ist Schreibwerk nach dem Entsperren häufig nicht mehr im Vordergrund; beim erneuten Start erscheint die Bibliothek.

**Ursache, soweit belegbar.** Das geöffnete Dokument stand nur im Speicher; endet der Prozess, war es weg. Das ist behoben. **Warum** das System den Prozess beendet, ist weiter nicht belegt:

| Spur | Ergebnis |
|---|---|
| Wechsel in den Hintergrund | Das Sichern lief ohne Hintergrundaufgabe des Systems; Bibliothek, Texterkennung und Vorschaubilder griffen im Hintergrund weiter koordiniert auf Dateien zu. Hält das System eine App in einem solchen Zugriff an, beendet es sie. Das passt zum Befund, ist aber ohne Bericht vom Gerät eine Vermutung. Der Weg ist geschlossen (siehe unten). |
| Absturzberichte auf dem Mac | Im Organizer-Ordner von Xcode liegen keine Berichte vom Gerät; vorhanden sind nur drei Abstürze der Version 0.2 im Simulator vom 15.12.2026, ohne Bezug. |
| Speicherverbrauch | wächst nicht: 50 beschriebene Seiten viermal durchgeblättert 146, 116, 146, 146 MB; Lupe viermal je 20-mal umgeschaltet 117 bis 118 MB; Whiteboard viermal je viermal geöffnet 89 bis 90 MB (iPhone-Simulator, `MemoryTests`). PDF-Seiten sind ein eigener Fall und Teil von Schritt 0.5.7. |

Bleibt der Befund nach der Abnahme, nennt die Aufzeichnung der Beendigungsgründe (Schritt 0.5.5) die Ursache.

**Geordneter Wechsel in den Hintergrund** (`BackgroundKeeper`, `StorageGate`, `ActiveCoordinations`):

1. Beim Wechsel beginnt sofort eine Hintergrundaufgabe des Systems. Die geöffnete Ansicht hat angemeldet, was zu sichern ist; Arbeiten beim Schließen eines Dokuments laufen ebenfalls in einer solchen Aufgabe.
2. Ist gesichert, schließt das Tor vor der Ablage: Kein Zugriff beginnt mehr – gleich, ob Abgleich, Bibliothek, Texterkennung, Vorschaubilder oder Übungsstand, denn alle gehen über `LibraryService`. Für den Ordner eigener Vorlagen gibt es ein eigenes Tor. Wer im Hintergrund zugreifen will, wartet und läuft nach der Rückkehr weiter.
3. Erst wenn kein koordinierter Zugriff mehr offen ist, endet die Aufgabe.
4. Läuft die Frist des Systems vorher ab, werden wartende Zugriffe abgebrochen. Sie enden mit „noch nicht geladen“; das ist der vorhandene Weg für einen erneuten Versuch, nichts geht verloren.

**Wiederherstellen.** Das Gerät merkt in seinen Einstellungen das geöffnete Dokument mit seiner Art, Ausschnitt und Zoom des Blatts, die Lage der Lupe und den Bereich der Bibliothek (`ResumePoint` im Kern, `ResumeStore`). Seite und Auftragsliste merkte schon `PageMemory`, den Ausschnitt einer Fläche `BoardCamera` – der wird jetzt laufend geschrieben, nicht erst beim Schließen. Geschrieben wird beim Öffnen und Schließen sofort, beim Rollen und Zoomen alle halbe Sekunde und beim Wechsel in den Hintergrund.

- Der Ausschnitt wird gesetzt, während sich Stiftleiste und Lupenleiste noch einrichten; bis zur ersten Berührung, höchstens 1,5 Sekunden, wird er bei jeder Änderung der Leisten neu gesetzt. Bei anderer Breite (Hoch- statt Querformat) ist dieselbe Breite der Seite zu sehen.
- Fehlt das Dokument im vollständigen Stand der Bibliothek oder liegt es im Papierkorb, erscheint die Bibliothek ohne Meldung. Ist der Stand unvollständig, öffnet sich das Dokument mit „Wird geladen …“; stellt sich dann heraus, dass es fehlt, schließt es sich ohne Meldung.
- Auf dem iPhone verwarf die Seitenleiste beim Start den gewählten Bereich, weil das System sie unter der Notizliste mit aufbaut; das hätte das wieder geöffnete Dokument geschlossen. Sie tut es jetzt erst, wenn der Nutzer zu ihr zurückkehrt.

**Bildschirm anlassen** (`ScreenAwake`): „Aus“, „5 Minuten“, „10 Minuten“, je Gerät, ab Werk aus. Jede Eingabe zählt – Finger, Stift, Tastatur. Beim Schließen des Dokuments und im Hintergrund gilt immer das System.

### Eingefügtes Symbol ist nicht zu sehen (SW-63)

**Ursache, mit einem Test belegt.** `SketchInk.stroke` gab den Strichpunkten die Breite des Werkzeugs in voller Deckkraft – derselbe Fehler wie SW-48 und SW-49. Gemalte Menge des Symbols „Haus“ in Bildpunkten, vor der Behebung:

| Stift | geringste Stärke: Symbol / echter Strich | größte Stärke: Symbol / echter Strich |
|---|---|---|
| Füller | **0** / 3.342 | 36.181 / 26.131 |
| Fineliner | **0** / 2.566 | 10.243 / 20.381 |
| Kugelschreiber | **0** / 5.553 | 81.181 / 10.242 |
| Bleistift | 9.396 / 2.862 | 54.641 / 13.791 |
| Buntstift | 31.555 / 21.053 | 105.318 / 72.824 |
| Aquarell | 38.392 / 10.586 | 167.639 / 64.241 |
| Textmarker | 13.674 / 8.943 | 87.880 / 67.448 |
| Kalligrafiefeder | 13.045 / 12.734 | 73.073 / 73.187 |

Drei Stiftarten waren in geringer Stärke unsichtbar, die übrigen bis zu achtfach zu dick.

**Behebung.** Symbole bekommen Größe und Deckkraft aus `InkGauge`, wie die Formen. Geprüft sind alle Stellen, an denen Schreibwerk Striche baut: `ShapeHold` und `ShapeAssist` (seit 0.5.1 richtig), `SketchInk.stroke` (behoben), `SketchInk.fitted` (übernimmt gezeichnete Striche unverändert), `DemoHand` (Vorführinhalte, eigene Messwerte, nur Debug). Die Regel steht in `CLAUDE.md`, Abschnitt 5. Früher unsichtbar abgelegte Symbole und Formen bleiben, wie sie sind.

### Dateiformat

Unverändert; Schritt 0.5.2 legt nichts Neues in die Ablage.

### Tests

- Kern: `ResumePointTests`, `CancelTests` (Abbrechen wartender Zugriffe beim Lesen, Schreiben und Kopieren).
- App: `ResumeTests` (Merker, Ziel beim Start, fehlende Dokumente, Ausschnitt, Lupe, Hintergrund, Ablauf der Frist, „Bildschirm anlassen“), `MemoryTests`, `SymbolInkTests` (alle Stiftarten in geringster und größter Stärke gegen den echten Strich); die falsche Erwartung in `SketchTests` ist berichtigt.
- Oberfläche: `testResumeNotebook`, `testResumeBoard` (Whiteboard und Mindmap), `testResumeWithLock`, `testBackgroundAndReturn`, `testKeepScreenOn`, `testSymbolInkOnSheet`, `testSymbolInkOnBoard`.

## Schritt 0.5.3 – Stift, Finger und Hand (SW-62, SW-54, SW-57, SW-58, SW-59)

Die fünf Einträge sind ein Regelwerk. Welche Berührung was darf, steht im Kern (`TouchGuard`, `PageTurn`, `Lens.center`, `AssignmentLayout`) und ist dort ohne Oberfläche getestet; die App reicht nur Berührungen hinein und führt aus.

### Seitenleiste nach oben (SW-62)

Auf dem iPad liegt die Seitenleiste unter der Stiftleiste und zählt zum Rand der Anzeige; das Blatt beginnt darunter. Ihre Knöpfe sind dort 32 statt 36 Punkt hoch. Ab 900 Punkt Breite stehen Trefferleiste und Hinweis beim Einfügen daneben, sonst darunter. Der Freiraum am unteren Blattrand ist auf dem iPad 12 Punkt. Auf dem iPhone ist alles wie bisher.

### Handballenschutz (SW-62)

`HandGuard` gehört zum geöffneten Dokument. Beobachter auf Blatt, Fläche, Mindmap, Schreibstreifen, Übungsblatt und Fenster melden jede Berührung einmal; die Regeln entscheiden:

| Regel | Umsetzung |
|---|---|
| Stift liegt auf oder ist eben abgehoben | Jede Fingerberührung ist verworfen; laufendes Rollen, Zoomen und Ziehen endet sofort. |
| Große Auflagefläche | verworfen, auch ohne Stift. Wächst eine Berührung später über die Schwelle, wird sie rückwirkend verworfen, und das Blatt kehrt an seine Stelle zurück. |
| Hand vor dem Stift | Setzt der Stift kurz nach einem Finger auf, kehrt das Blatt an die Stelle vor dieser Berührung zurück. |
| Zwei Finger | rollen und zoomen, außer solange der Stift schreibt. |
| Knöpfe | Die Seitenleiste, die Knöpfe von Whiteboard, Lupenleiste und Übungsblatt sowie die Miniatur lösen nicht aus, wenn die Berührung verworfen ist. |

Eingesetzt sind Gesten nach Berührungsart, nicht der Treffertest: Dort steht noch nicht verlässlich fest, ob Finger oder Stift aufsetzt. Der schwebende Stift wird nicht gebraucht. Die Stufen „Normal“, „Stark“ und „Aus“ haben die Startwerte des Auftrags. Bei eingeschaltetem Abgleichprotokoll hält die App je verworfener Berührung Grund und Auflagefläche fest (`art` = „beruehrung“), keine Orte und keine Inhalte.

### Mit den Fingern blättern (SW-54)

Schwelle, waagerechter Anteil und Randlage wie im Auftrag. Es zählt die Lage beim **Aufsetzen** des Fingers: Wenn die Rollgeste beginnt, ist das Blatt schon ein Stück gefolgt. Ab der Schwelle nennt der Rand die Zielseite („Seite 4“, „Aufträge“). Auftragsliste und Blatt blättern nach denselben Regeln. Auf dem iPhone rollt das Blatt jetzt mit einem Finger; vorher gehörte der erste Finger PencilKit, obwohl dort nicht gezeichnet wird.

### Lupe durch Tippen (SW-57) und Auftragszeichen (SW-58, SW-59)

- Ein kurzer Fingertipp setzt die Mitte des Lupenfensters; ein Tipp im Fenster, auf ein Zeichen oder ein Element nicht.
- Die Ansicht der Auftragszeichen nimmt keine Berührung mehr an. Tippen und Ziehen sind Gesten nur für den Finger; der Stift schreibt, radiert und wählt dort wie auf freiem Papier.
- Beim Ziehen folgt das Zeichen in der Höhe und bleibt auf dem Blatt; geschrieben wird nur `y`. Für Bedienungshilfen gibt es „Nach oben verschieben“ und „Nach unten verschieben“.

### Stillstand beim Laden eigener Vorlagen (nebenbei gefunden)

- **Befund.** In Prüfläufen blieb die App zeitweise 45 bis 70 Sekunden lang ohne jeden Zugriff auf die Ablage; alles meldete „noch nicht geladen“. Der Fehler besteht seit 0.4 (eigene Vorlagen).
- **Belegt** durch einen Stapelauszug: Jede sichtbare Kachel lud ihr Vorschaubild in einer eigenen Aufgabe. Acht davon warteten auf den Threads, die sich alle Swift-Aufgaben teilen, auf Lesezugriffe, die ihrerseits keinen Thread bekamen, in ihre Frist liefen und neu versucht wurden. **Nicht geklärt** ist, warum das System die Zugriffe nicht startete, obwohl Threads frei waren; im Kern allein lässt sich der Fall nicht nachstellen.
- **Behoben an beiden Enden.** Ein Lesezugriff mit Frist läuft auf einem eigenen Thread statt aus dem gemeinsamen Vorrat (`DiskBackend`); Bilder eigener Vorlagen laden höchstens drei zugleich und abseits der gemeinsamen Threads (`LimitedWork`). Eine Kachel, die aus dem Bild gerollt ist, wird nicht mehr geladen.

### Tests

- Kern: `CancelTests` – 120 Lesezugriffe zugleich aus Aufgaben zweier Dringlichkeiten. App: `LimitedWorkTests` – Grenze, Ergebnisse, Abbruch.
- Kern: `TouchGuardTests` – Reihenfolge von Hand und Stift, wachsende Auflagefläche, drei Stufen, Schwellen des Blätterns, Lupe am Blattrand, Höhe der Zeichen.
- App: `HandGuardTests` – Blatt, Fläche, Mindmap, Streifen, Üben, Knöpfe, Protokoll.
- Oberfläche: `testPageTurnWithFinger`, `testAssignmentWithFinger`, `testLensByTap`, `testPalmProtectionSetting`. Tests, die die Seitenleiste unten erwarteten, sind angepasst.
- **Zeichen und Zeichengeste:** PencilKit lässt andere Gesten auf seine Zeichengeste warten, während diese auf Tippen und Ziehen am Auftragszeichen wartet. War „Mit dem Finger zeichnen“ eingeschaltet, entschied der Zufall, und mitunter entstand ein Strich, statt dass sich das Zeichen bewegte. Steht Tippen oder Ziehen fest, bricht die Fläche das Zeichnen für diese Berührung jetzt ab.
- **Fenster des Auftrags:** Mit der Bildschirmtastatur blieb im Querformat so wenig Höhe, dass die Mindesthöhe des Fensters die Kopfzeile mit „Fertig“ hinausschob. Die Mindesthöhe ist gesenkt; jetzt rollt das Formular, die Kopfzeile bleibt stehen.
- **Nicht belegbar im Simulator:** Berührungen des Stifts (XCUITest erzeugt nur Finger) und Auflageflächen: Der Simulator meldet je Gerätemodell einen festen Wert (iPad 13 Zoll 37,2 Punkt, iPad 11 Zoll 31,9 Punkt). Er läge auf dem 13-Zoll-Modell über der Schwelle von „Normal“, und jeder Finger gälte als Hand. Im Simulator wertet die App ihn deshalb nicht aus; auf echten Geräten gilt der gemessene Wert. „Stift am Zeichen“ und der Handballenschutz sind deshalb in den App-Tests mit nachgestellten Berührungen belegt und stehen in der Prüfliste.

## Schritt 0.5.4 – Notizbuch (SW-51, SW-53)

### Seite als eigene Notiz; Verschieben oder Kopieren (SW-51)

**Heraus:** Das Kontextmenü der Seitenübersicht hat im Notizbuch das Untermenü „Als eigene Notiz“ mit „Verschieben“ und „Kopieren“. Es entsteht eine lose Notiz „<Notizbuch> – Seite <n>“ mit Papier, Handschrift, Elementen, Anhängen, Aufträgen, erkanntem Text und Vorschaubild; Seite und Aufträge bekommen neue Kennungen. **Hinein:** „Zu Notizbuch hinzufügen“ ist ein Untermenü mit „Verschieben …“ und „Kopieren …“; Ziehen und Ablegen verschiebt weiterhin.

**Ablage** (`PageTransfer`, `NoteAppend`; beide benutzen denselben `PageCopier`):

1. Prüfen, dass Quelle und Ziel vollständig geladen sind; sonst wird nichts geschrieben.
2. Die Kopie der Seite vollständig schreiben.
3. Das Ziel beschreiben – erst jetzt erscheint es.
4. Beim Verschieben die Seite aus dem Notizbuch nehmen. War es die einzige, bekommt es eine leere.

Bricht der Vorgang ab, bleibt bis zum dritten Schritt nichts Sichtbares und danach höchstens die Seite an beiden Stellen; verloren geht nichts.

**Rückgängig** stellt nach dem Verschieben die Seite an ihrer alten Stelle wieder her und entfernt die neue Notiz; nach dem Kopieren entfernt es nur sie. Hat ein anderes Gerät die neue Notiz inzwischen geändert, geht sie in den Papierkorb. Text, Wortlage und Vorschaubild zählen dabei nicht als Änderung, weil das Gerät sie selbst erzeugt.

### Auftragsliste nur bei Aufträgen (SW-53)

`NoteEditorModel.hasList` ist die eine Stelle: Notizbuch mit mindestens einem Auftrag, offen oder erledigt. Die Liste kommt mit dem ersten Auftrag und geht mit dem letzten; gezeigte Seite und Seitenzahlen bleiben. Steht sie offen, wenn der letzte Auftrag verschwindet, erscheint Seite 1. Sind Aufträge noch nicht geladen, wird es weiter versucht; „keine Aufträge“ gilt nur bei vollständigem Stand.

### Tests

- Kern: `PageTransferTests` – Abbruch zwischen allen Schritten, nicht geladener Stand, gleichnamige Anhänge, einzige Seite, Rückgängig mit und ohne fremde Änderung, zweites (nachgebildetes) Gerät mit geöffnetem Notizbuch; Ergänzungen in `NoteAppendTests` und `PageMemoryTests`.
- App: `ExtractTests`, `ListPageTests`, `AppendTests`, `EditorAdditionsTests`.
- Oberfläche: `testExtractPage`, `testAppendCopy`, `testAppendNoteToNotebook`, `testListPage`, `testLastShownPage`.

## Schritt 0.5.5 – Energie (SW-65)

### Seltener abfragen

Die Abstände stehen im Kern (`PollPlan`), die App führt sie aus (`PollClock`): 3, 15 und 30 Sekunden für Dokumente, 10, 30 und 60 für die Bibliothek, wie im Auftrag. Während geschrieben wird, ruht die Abfrage und wird in der nächsten Schreibpause nachgeholt. Eine Meldung des Beobachters, das Öffnen und die Rückkehr in den Vordergrund prüfen sofort. Ein Wechsel des Zustands (fremde Änderung, Stromsparmodus) wirkt sofort, auch mitten im Warten.

Die Stufe des Auffrischens bleibt die höchste. Zusätzlich zum Auftrag richtet sich nach dem Zustand, wie oft die Ordner **nicht gezeigter** Seiten und Kacheln reihum an die Reihe kommen: 30 Sekunden nach einer fremden Änderung, sonst 90, im Stromsparmodus 120. Der Ordner der gezeigten Seite wird bei jeder Abfrage aufgefrischt.

### Weniger Arbeit nebenbei

- **Eigenes Schreiben** erkennt der Abgleich am Stand der Datei und am Schreiber: Jedes geöffnete Dokument schreibt unter eigener Kennung. Nur was es selbst geschrieben hat, gilt als bekannt; schreibt ein anderer Teil der App (Bibliothek, Texterkennung) in dasselbe Dokument, ist das weiter eine Änderung. Was das Dokument selbst angelegt hat und was dann fehlt, gilt als fremde Änderung.
- **Speichern** 0,9 Sekunden nach der letzten Änderung, spätestens alle 15 Sekunden.
- **Texterkennung und Vorschaubilder** warten auf eine Schreibpause von 3 Sekunden und laufen Seite für Seite. Im Stromsparmodus entstehen Vorschaubilder nur bei sichtbarer Bibliothek und Text nur, wenn gesucht wird; mit dem Ende des Stromsparmodus wird nachgeholt.
- **Neuzeichnen geprüft:** Die Miniatur zeichnet nur geänderte Kacheln, das Aufleuchten ist eine Animation des Systems und endet nach 0,4 Sekunden. Der Untergrund von Blatt und Schreibstreifen wurde dagegen bei jedem Auffrischen der Oberfläche neu gezeichnet, samt PDF-Seite; er zeichnet jetzt nur noch bei einer Änderung.

### Messwerte

iPad-Simulator, Notizbuch mit 12 Seiten, je eine Minute, dieselben Tests mit 0.5.1 und mit diesem Schritt (`EnergyMeasureTests`, läuft nur auf Anforderung):

| Zustand | Dateizugriffe je Minute: 0.5.1 → jetzt | Prozessorzeit je Minute: 0.5.1 → jetzt |
|---|---|---|
| Notiz offen, unberührt | 627 → 112 (18 %) | 0,68 s → 0,27 s |
| beim Schreiben | 2829 → 477 (17 %) | 2,04 s → 0,94 s |
| Bibliothek | 192 → 44 (23 %) | 0,34 s → 0,19 s |

Das Ziel „höchstens ein Viertel“ für die unberührte Notiz ist erreicht. `PollTests` hält es fest, gerechnet über fünf gestellte Minuten: 662 → 137 Zugriffe je Minute, im Stromsparmodus 78.

**Das belegt weniger Arbeit, nicht eine längere Akkulaufzeit.** Wie viel davon am Akku ankommt, zeigt erst das Gerät; der Bildschirm hat daran einen großen Anteil.

### Aufzeichnung am Gerät

Bei eingeschaltetem Abgleichprotokoll schreibt die App die täglichen Berichte des Systems (MetricKit) dazu: Gründe für das Beenden der App, Prozessorzeit, Laufzeit, Speicher, Schreibvolumen, Abstürze und Hänger mit den ersten Stellen des Aufrufwegs (`MetricSummary`, `MetricLog`, `art` = „metrik“). Sie liegen nur in `Protokoll/` der eigenen Ablage. Wird das Protokoll später eingeschaltet, kommt nach, was das System noch vorhält. Auswertung:

```
python3 Werkzeuge/Pruefung/protokolle_pruefen.py --werte <Ablageordner>
```

Das System liefert die Berichte einmal am Tag; der Simulator liefert keine.

### Tests

- Kern: `PollPlanTests`, `MetricSummaryTests`. Die Tests mit `ProviderDouble` bestehen unverändert.
- App: `PollTests`, `MetricLogTests`, `EnergyMeasureTests`; angepasst `BoardSyncTests`, `SyncStateTests`.

## Schritt 0.5.6 – Handschrifterkennung (SW-41)

### Prüfung und Vergleich

**Deutsch wird unterstützt.** `PKStrokeRecognizer.supportedLanguages` nennt im Simulator (iOS 27.2) Deutsch und 19 weitere Sprachen, Erkennungsversion 9. Das ist die Aussage des Simulators; am Gerät prüft die App selbst: Fehlt Deutsch dort, bleibt es bei der Erkennung aus dem Bild.

Vergleich auf denselben Strichen, Schrift der Vorführinhalte, 49 Wörter auf drei Blättern (`StrokeRecognitionTests`):

| | richtig gelesene Wörter | Beispiele |
|---|---|---|
| aus dem Bild (Vision, bisher) | 38 | „Häse“, „Regonjacke“, „fanuar“, „dia Brücke“ |
| aus den Strichen (neu) | 45 | „Fri Wiederholung“, „antuckern“ |
| aus den Strichen mit weiteren Lesarten | 49 | – |

**Das belegt, dass der Weg trägt, nicht die Güte bei echter Handschrift**: Die Schrift ist erzeugt. Die Ablage des Nutzers wurde dafür nicht gelesen.

### Einbau

Ab iOS und iPadOS 27 liest `StrokeReader` die Striche mit Deutsch und Englisch, je Zeichnung mit einem eigenen Erkenner; auf 26 bleibt Vision. Das gilt für Seiten, Kacheln und Knoten.

- **Text:** `text.txt` enthält weiter den wahrscheinlichsten Text. Die neue Erkennung hängt Zeilen manchmal aneinander; beginnt ein Wort links unter dem vorigen, beginnt eine neue Zeile.
- **Lage der Wörter:** Jedes Wort und jede Lesart wird einzeln in der Zeichnung gesucht; das liefert die Rahmen für `rahmen.json` (58 Wörter in etwa 0,1 s). Fehlt die Lage eines Worts, ergänzt Vision. Liest die neue Erkennung gar nichts, gilt wie bisher Vision.
- **Weitere Lesarten** liegen in einer eigenen Datei daneben und dienen nur der Suche. Sie sind ihrem Wort zugeordnet: Wer „Vase“ sucht, findet die als „Käse“ gelesene Stelle hervorgehoben, und der Ausschnitt zeigt den erkannten Text.
- **Vermerk:** Dieselbe Datei nennt Erkennung und Version und trägt Prüfwerte von Handschrift und Text. Gehört beides noch zusammen, überschreibt ein Gerät mit der alten Erkennung nichts.
- **Bestand:** Sechs Seiten, Kacheln oder Knoten je Durchgang, dann zwei Minuten Pause; nur in Schreibpausen, nie im Stromsparmodus. Durchgesehene Dokumente merkt sich das Gerät bis zu ihrer nächsten Änderung. „Neu erkennen“ geht sofort.

### Dateiformat

Formatversion weiter 1. Neu, von älteren Versionen übergangen:

| Datei | Inhalt |
|---|---|
| `lesarten.json` im Ordner einer Seite oder Kachel | Erkennung mit Version, Prüfwerte von Handschrift und Text, je Wort die weiteren Lesarten mit Rahmen |
| `Knoten/<UUID>.lesarten` | dasselbe für einen Knoten |

Fehlt die Datei, stammt der Text aus dem Bild. Hat 0.5 den Text inzwischen selbst neu erkannt, passt der Prüfwert nicht mehr, und die Datei gilt nicht.

### Übung geht beim Wischen verloren (nebenbei gefunden)

**Befund:** Ist beim Üben in „Zeichnen lernen“ das Zeichnen mit dem Finger ausgeschaltet, gilt ein waagerechter Zug mit dem Finger über das Zeichenfeld als „Zurück“. Das Üben schließt sich, und die Zeichnung ist verloren. Der Fehler besteht, seit sich das Fingerzeichnen beim Üben ausschalten lässt (0.4.4). Er zeigt sich nicht bei jedem Zug; in früheren Prüfläufen blieb er unbemerkt. Mit raschen Zügen ist er im Simulator nachgestellt.

**Ursache:** Blatt und Whiteboard halten die Zurück-Geste über der Inhaltsfläche an, das Zeichenfeld tat es nicht.

**Behoben:** Auch das Zeichenfeld hält sie an. `ContentPopHold` vermerkt je Geste, welche Flächen sie anhalten; frei wird sie erst mit der letzten. Das Wischen vom linken Bildschirmrand und der Zurück-Knopf bleiben.

### Tests

- Kern: `RecognizedReadingsTests` – Zusammensetzen, Rang, Vorrang, Bestand, Suche auf Seite, Kachel und Knoten.
- App: `StrokeRecognitionTests` – Vergleich, Ablage, altes gegen neues Gerät, Nachlesen, Stromsparmodus.
- Gegenprobe: Lesarten bei Seite, Kachel und Knoten; 0.2 bis 0.5.1 übergehen sie.
- App: `ContentPopHoldTests` – Zurück-Geste beim Üben. Oberfläche: `testPracticeOverflow` zieht zusätzlich rasch über das Zeichenfeld.

## Schritt 0.5.7 – Große PDF-Dateien (SW-64)

### Dokumentart „PDF“

Eingescannte Notizbücher stehen als eigene Dokumente in der Bibliothek, zum Ansehen, nicht zum Beschreiben: „Hinzufügen“ › „PDF hinzufügen …“, Dateiauswahl, Formular mit Titel (vorbelegt mit dem Dateinamen), Farbe und Ordner. Die Karte zeigt die erste Seite mit der Kennzeichnung „PDF“; die Seitenleiste hat den Bereich „PDF-Dateien“. Umbenennen, Ordner, Papierkorb, Duplizieren und Sortieren sind wie bei anderen Dokumenten.

Die Ansicht zeigt eine Seite zur Zeit, mit derselben Seitenleiste (ohne „Neue Seite“), denselben Regeln beim Blättern mit dem Finger, Übersicht als Leiste oder Raster, Zoom bis zum Sechsfachen, Suche im Text der Datei und „PDF teilen“ unter „Mehr“. Seite, Zoom und Ausschnitt überstehen den Neustart.

Die Zurück-Geste über der Inhaltsfläche ruht auch hier (`ContentPopHold`), weil derselbe Zug blättert. Das ist Vorsorge: Ohne sie schlossen zehn rasche Züge im Simulator das Dokument nicht.

### Umgang mit der Größe

- **Übertragen als Datei** (`TransferControl`, `DiskBackend.fetch`): ein Klon, wenn Quelle und Ziel auf demselben Datenträger liegen, sonst in Stücken von 1 MB mit Fortschritt. Die Datei steht nie ganz im Speicher.
- **Neben den übrigen Zugriffen** (`PDFFiles.transfer`): Ein langer Download hält die Bibliothek nicht auf. Geht die App in den Hintergrund, ruht er und beginnt danach von vorn.
- **Frist** 20 Sekunden zuzüglich der Größe bei 200 kB je Sekunde, für 60 MB gut fünf Minuten. Sie gilt jetzt für jedes Lesen, auch für Anhänge.
- **Kopie auf dem Gerät** (`LocalFileCache`): Jedes Gerät lädt eine Datei einmal. Höchstens 500 MB, geleert wird vom Ältesten her. Die Datei in der Ablage wird nie geändert; eine vorhandene Kopie gilt deshalb.
- **Ein `PDFDocument` je Datei** (`PDFSource`), alle Zugriffe nacheinander und abseits des Hauptthreads. Im Speicher stehen ein Bild der ganzen Seite und beim Vergrößern eines des Ausschnitts, je höchstens 12 Millionen Bildpunkte.
- **Unterbrochenes Hinzufügen** räumt der nächste Start weg.

**Messung** mit einer erzeugten Bild-PDF (71 MB, 120 Seiten; iPad-Simulator): 62 MB vor und nach dem Hinzufügen; dreimal öffnen, je 50 Seiten blättern und schließen 73, 79, 76 MB; Höchstwert 79 MB.

### „PDF als Seiten“

Die PDF-Datei einer Notiz wird einmal geöffnet (`PDFAttachments`); Blatt, Vorschaubilder, Texterkennung und Export benutzen dasselbe Dokument. Vorher las jedes Blättern sie neu, und die Texterkennung hielt je Seite eine Kopie. Dabei behoben: Seiten, die in der PDF-Datei um 90 oder 270 Grad gedreht sind – bei Scans üblich –, bekommen beim Einfügen das richtige Format.

### Dateiformat

`Dokumente/<UUID>/` mit `dokument.json` (Beschreibung wie `notiz.json`, Art `pdf`), `datei.pdf` und `vorschau.jpg`. Die neue Art gilt nur in diesem Ordner; ältere Versionen übergehen ihn. Geschrieben wird zuerst die Datei, zuletzt die Beschreibung.

### Tests

- Kern: `PDFStoreTests` – Lebenslauf, Abbruch, langsamer Anbieter, Zwischenspeicher, Konfliktkopien.
- App: `PDFReaderTests` – hinzufügen, beschädigte, leere und geschützte Datei, Abbruch, langsamer Anbieter, Hintergrund, lesen, suchen, Rollfläche, 71-MB-Datei, „PDF als Seiten“; `rotatedPDF` in den Tests der PDF-Hilfen.
- Oberfläche: `testPDFDocument`, `testPDFCard`.
- Gegenprobe: 0.2 bis 0.5.1 lassen `Dokumente/` unberührt.

## Schritt 0.5.8 – Formen mit Füllung (SW-61)

### Bedienung

„Einfügen“ › „Form“ bietet Rechteck und Ellipse; ein Tipp bestimmt die Stelle, danach ist die Form gewählt. Acht Griffe ändern die Größe, an den Seitenmitten nur Breite oder Höhe. Die Leiste hat Füllfarbe, Deckkraft (25, 50, 100 %), Linienfarbe, Linienstärke, Duplizieren und Löschen. Linie und Füllung können nicht beide fehlen. Die erste Form beginnt mit 25 % Füllung in der Farbe des gewählten Stifts und mittlerer Linie, jede weitere mit den zuletzt benutzten Werten (je Gerät).

Formen liegen über Papier und PDF-Seite, unter Textfeldern, Bildern und Handschrift; die neuere liegt über der älteren. Der Stift schreibt darüber wie auf freiem Papier. Geändert werden sie im Modus „Textfelder, Bilder und Formen“, auf dem iPhone immer. Das gilt auf Blatt und Whiteboard; im PDF stehen sie als Vektor.

### Aufbau

- `ShapeElement.swift` (Kern): `ShapeLook` (Umriss, Füllung, Linie), `ShapeHandle` (Rechnung der acht Griffe), `ShapeStep` (Schritt für „Rückgängig“).
- Im Speicher ist eine Form ein Element wie Textfeld und Bild; Auswahl, Ziehen, Zeichnen und Abgleich gelten damit auch für sie. In der Ablage steht sie in einer eigenen Datei.
- `ShapeBar.swift`: Menü, Leiste, Farbfenster, zuletzt benutzte Werte.

### Dateiformat

`Formen/<UUID>.json` bei der Seite und bei der Fläche. Unbekannte Felder bleiben erhalten, bei Konflikten gilt der jüngere Stand. `seite.json` nennt Formen nicht: 0.5 könnte die Seite sonst nicht mehr lesen.

### Tests

- Kern: `ShapeTests` – Aussehen, Griffe, Ablage, Kopieren, Konfliktkopien, Schritte.
- App: `ShapeBarTests` – Blatt, Whiteboard, Reihenfolge, Vorschau und PDF, Abgleich, Leiste.
- Oberfläche: `testFilledShapeOnSheet`, `testFilledShapeOnBoard`.
- Gegenprobe: 0.2 bis 0.5.1 lassen `Formen/` unberührt.

## Schritt 0.5.9 – Notizzettel (SW-60)

### Bedienung

„Einfügen“ › „Notizzettel“, ein Tipp bestimmt die Stelle, 160 × 160 Punkt. Der Zettel verdeckt, was unter ihm liegt. Der Stift schreibt und radiert direkt darauf. Ein Strich, der auf dem Zettel beginnt, gehört dem Zettel und endet an seinem Rand; einer, der auf dem Blatt beginnt, gehört dem Blatt.

Verschoben wird am Klebestreifen mit Finger oder Stift, im Inneren mit dem Finger, wenn er nicht zeichnet; der Griff unten rechts ändert die Größe. Ein Fingertipp wählt den Zettel (zeichnet der Finger, dann am Klebestreifen). Die Leiste hat fünf Farben, „Auf andere Seite“, Duplizieren und Löschen. Auf dem iPhone gilt alles außer dem Schreiben.

### Aufbau

- `StickyNote.swift` (Kern): Beschreibung, Regeln für Lage und Größe, Ablage, Wechsel der Seite, Suche, Konfliktkopien.
- `SlipBoard`: Zettel der gezeigten Seite, Speichern, Zusammenführen, Wechsel der Seite.
- `SlipsView`: Zettel auf dem Blatt und ihre Gesten; `SlipPainter` zeichnet sie für Vorschaubild, PDF und Lupe.
- `SlipPen`: **eine** PencilKit-Fläche für alle Zettel. Sie wird beim Aufsetzen auf den berührten Zettel gelegt, noch bevor die Berührung zugestellt ist; der erste Strich geht so nicht verloren. Die übrigen Zettel zeigen ein Bild.
- **Rückgängig:** Jede Änderung am Zettel ist ein Schritt in der Folge des Blatts. PencilKit führt für die Schreibfläche der Zettel keine eigene. Die Formenerkennung legt wie auf dem Blatt zwei Schritte an.
- **Zusammenführen:** Handschrift strichweise, Beschreibung nach jüngerem Stand; `RemovalLedger` führt je Zettel eine eigene Einheit. Wird ein Zettel woanders gelöscht, während hier Striche ungespeichert sind, bleibt er.
- **Bildschirmtastatur:** Nach einer Berührung nimmt PencilKit die Texteingabe an sich; öffnete sich danach ein Menü, erschien die Tastatur. `LensCanvasView` hat jetzt eine leere Eingabefläche. Das gilt auch für den Schreibstreifen der Lupe.

### Dateiformat

`Zettel/<UUID>.json` (Lage, Größe, Farbe) im Ordner der Seite, daneben `.data` (Handschrift), `.txt` (erkannter Text), `.rahmen` (Lage der Wörter) und `.lesarten`. Beim Wechsel der Seite wird zuerst am Ziel geschrieben, dann an der Quelle entfernt.

### Tests

- Kern: `StickyNoteTests` – Regeln, Ablage, Kopieren, Wechsel der Seite mit Abbruch, Erkennung und Suche, Konfliktkopien, Entferntes.
- App: `SlipTests` – bedienen, schreiben, Rand, Rückgängig quer über Blatt und Zettel, Formenerkennung, Berührungen, zwei Geräte, andere Seite, Abbruch beim Seitenwechsel, Vorschau, PDF, Lupe, Suche, 20 Zettel.
- Oberfläche: `testSlip` (iPad und iPhone), `testSlipWriting` (iPad).
- Gegenprobe: 0.2 bis 0.5.1 lassen `Zettel/` unberührt.

## Entscheidungen zur Bestätigung

**Die 40 Entscheidungen dieses Abschnitts sind am 25.12.2026 pauschal angenommen**, vor dem Test auf echten Geräten. Wie sie sich auswirken, zeigt der Test; nötige Anpassungen werden als neue Einträge im Backlog aufgenommen.

Die Entscheidungen Nr. 17 bis 23 aus Abschnitt 11 des Auftrags gehören mit dazu. Sie gelten nach dem Auftrag, solange ihnen nicht widersprochen wird; ein Widerspruch liegt nicht vor.

### Schritt 0.5.2

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 1 | Im Hintergrund beginnt gar kein Zugriff auf die Ablage mehr; wer einen will, wartet bis zur Rückkehr | nur das Sichern schützen | jeder koordinierte Zugriff kann die App beim Anhalten beenden, nicht nur das Schreiben |
| 2 | Abgebrochene Zugriffe gelten als „noch nicht geladen“ | eigener Fehler mit Meldung | dafür gibt es einen geprüften Weg mit erneutem Versuch |
| 3 | Ausschnitt bei anderer Breite: dieselbe Breite der Seite | derselbe Zoomwert | nach dem Drehen wäre sonst ein anderer Teil der Seite zu sehen |
| 4 | Gemerkter Bereich der Bibliothek auch auf dem iPhone; die App beginnt dort in der Notizliste des Bereichs | Beginn in der Seitenleiste | „im zuletzt gewählten Bereich“ |
| 5 | „Bildschirm anlassen“ gilt nur bei offenem Dokument, nicht beim Üben | auch beim Üben | der Auftrag nennt Dokumente; eine Übung lässt sich jederzeit neu beginnen |

### Schritt 0.5.3

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 6 | Die Frist „Hand vor dem Stift“ zählt ab dem Aufsetzen des Fingers | ab der letzten Bewegung | sonst nähme der Stift auch bewusstes Rollen zurück |
| 7 | Zwei Finger dürfen auch in der Sperre nach dem Abheben | erst nach Ablauf der Sperre | „außer solange der Stift schreibt“; zwei Finger sind eine bewusste Geste |
| 8 | Auch die Knöpfe von Whiteboard, Lupenleiste, Miniatur und Übungsblatt sind geschützt | nur die Seitenleiste | sie liegen ebenfalls unten, unter der Hand |
| 9 | Eine geänderte Stufe gilt ab dem nächsten Öffnen eines Dokuments | sofort | die Einstellungen sind nur aus der Bibliothek zu erreichen |

### Schritt 0.5.4

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 10 | Ist die Auftragsliste gemerkt, gibt es sie aber nicht mehr, öffnet das Notizbuch mit Seite 1 | mit der letzten Seite | die Liste lag vor Seite 1; wer dort war, ist am Anfang |
| 11 | Erkannter Text und Vorschaubild der neuen Notiz zählen bei „Rückgängig“ nicht als fremde Änderung | jede Änderung zählt | sie entstehen von selbst; die Notiz landete sonst fast immer im Papierkorb |
| 12 | Der Hinweis „Als eigene Notiz gespeichert“ verschwindet nach derselben Zeit wie der beim Hinzufügen | eigene Dauer | ein Verhalten für beide Richtungen |

### Schritt 0.5.5

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 13 | „Eigene Änderung“ gilt je Schreiber, nicht je App | alles, was die App schreibt, gilt als bekannt | sonst übersähe der Editor, was Bibliothek oder Texterkennung am selben Dokument ändern |
| 14 | Nicht gezeigte Seiten und Kacheln werden im Ruhezustand seltener aufgefrischt (90 statt 30 s) | nur die Abstände des Auftrags | allein damit blieben 207 Zugriffe je Minute, mehr als ein Viertel |
| 15 | Beim Speichern ohne Pause gilt die Grenze von 15 s ab der ersten ungespeicherten Änderung | ab dem letzten Speichern | nie liegen mehr als 15 s Arbeit nur im Speicher |
| 16 | Die Berichte des Systems werden abschnittsweise übernommen, nicht Feld für Feld | feste Liste bekannter Gründe | nennt eine neuere Systemversion weitere Gründe, stehen auch sie im Protokoll |

### Schritt 0.5.6

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 17 | Lesarten mit Rahmen je Wort ablegen | nur als Text | sonst fände die Suche eine Notiz, ohne die Stelle zu zeigen |
| 18 | Zeilen nach der Lage der Wörter trennen | Text der Erkennung unverändert übernehmen | Listen stünden im Blatt „Erkannter Text“ sonst in einer Zeile |
| 19 | Liest die neue Erkennung nichts, gilt Vision | leerer Text | nie weniger Fundstellen als bisher |
| 20 | Aus dem Bild erkannter Text wird nicht eigens vermerkt | Vermerk für jede Erkennung | so gilt aller Bestand ohne Umschreiben als alt |
| 21 | Einzelne Zeichen zählen nicht als weitere Lesart | alles übernehmen | die Erkennung liefert auch gesperrte Schreibweisen („M i“), die jede Suche nach einem Buchstaben träfe |

### Schritt 0.5.7

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 22 | Eigener Bereich „PDF-Dateien“ in der Seitenleiste | nur unter „Alle Notizen“ | jede andere Dokumentart hat ihren Bereich |
| 23 | Eigene Rollfläche mit gezeichneten Bildern | `PDFView` des Systems | Blättern über den Rand, Leisten als Rand und Fundstellen sollen wie auf dem Blatt sein; dafür bräuchte es Zugriff auf das Innere von `PDFView` |
| 24 | Fortschritt am unteren Rand der Bibliothek | im Formular | der Rest der App bleibt bedienbar |
| 25 | Es läuft nur ein Hinzufügen zur Zeit | mehrere zugleich | große Dateien nähmen sich gegenseitig die Bandbreite |
| 26 | Auf einem anderen Gerät gelöscht: Ansicht schließt sich mit Meldung | Rückfrage „Behalten“ | hier entsteht nichts, was verloren gehen könnte |
| 27 | Ein bereits falsch eingefügtes, gedrehtes PDF bleibt, wie es ist | Seitenformat nachträglich ändern | Handschrift und Elemente lägen sonst an anderer Stelle |

### Schritt 0.5.8

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 28 | „Rückgängig“ gilt für Formen auf Blatt und Whiteboard | nur so weit wie bei Textfeldern und Bildern, also gar nicht | der Auftrag verlangt nicht mehr; ohne „Rückgängig“ wäre eine versehentlich gelöschte Form verloren |
| 29 | Ein Schritt hält nur den Unterschied fest | den ganzen Stand der Seite | „Rückgängig“ entfernt so keine Form, die inzwischen ein anderes Gerät eingefügt hat |
| 30 | Langer Druck und Lupen-Tipp wirken über einer Form wie auf freiem Papier | die Form fängt sie ab | sie liegt hinter der Schrift |
| 31 | Löschen in der Leiste, nicht am Rahmen | Löschknopf am Rahmen wie beim Bild | dort liegt schon ein Griff |
| 32 | Griffe an den Seitenmitten erst ab 56 Punkt Seitenlänge | immer acht Griffe | auf kleinen Formen lägen sie übereinander |

### Schritt 0.5.9

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 33 | Zeichnet der Finger, wählt ein Tipp auf den Klebestreifen; im Inneren entsteht ein Punkt | Tipp im Inneren wählt immer | sonst ließen sich mit dem Finger keine Punkte setzen |
| 34 | Schreiben hebt die Auswahl auf; ein Tipp auf das Blatt auch | Auswahl bleibt | Rahmen und Leiste stören beim Schreiben |
| 35 | Der jüngere Zettel liegt oben, der gewählte vorn, solange er gewählt ist | eigene Reihenfolge zum Umordnen | der Griff muss frei liegen; mehr verlangt der Auftrag nicht |
| 36 | Der Wechsel auf eine andere Seite wird über den Hinweis zurückgenommen, nicht über „Rückgängig“ der Leiste | in der Folge des Blatts | die Folge gehört zu einer Seite; ältere Schritte holen einen weggezogenen Zettel deshalb nicht zurück |
| 37 | Nach dem Einfügen ist ein Stift gewählt, falls es keiner war | Werkzeug bleibt | auf einen neuen Zettel wird meist gleich geschrieben |
| 38 | Neue Zettel beginnen mit der zuletzt gewählten Farbe, je Gerät | immer Gelb | wie bei den Formen |
| 39 | Ein Auftragszeichen über einem Zettel geht vor | der Zettel geht vor | sonst wäre das Zeichen dort nicht zu bedienen |
| 40 | Lasso und langer Druck wirken auf einem Zettel nicht | auch auf dem Zettel | der Auftrag nennt dort nur Stift und Radierer |

## Bekannte Grenzen

- **Stand vor dem Test auf echten Geräten.** Warum das System die App nach dem Ruhezustand beendet, ist nicht belegt; behoben ist, was danach geschieht, und ein möglicher Auslöser (Dateizugriffe im Hintergrund).
- Die Werte des Handballenschutzes sind Annahmen. Der Simulator kennt weder echte Auflageflächen noch Berührungen des Stifts. Seine festen Ersatzwerte (32 und 37 Punkt) liegen nahe an den Schwellen (35 und 28 Punkt); ob ein gewöhnlicher Finger auf dem echten Gerät deutlich darunter bleibt, zeigt erst der Test.
- Der Vergleich der Handschrifterkennung beruht auf erzeugter Schrift. Auf Geräten mit iOS oder iPadOS 26 bleibt es bei der Erkennung aus dem Bild.
- Belegt ist weniger Arbeit der App, nicht eine längere Akkulaufzeit.
- Früher unsichtbar abgelegte Symbole und falsch eingefügte gedrehte PDF-Seiten bleiben, wie sie sind.
- PDF-Dokumente werden nur angesehen. Die Bibliothek findet sie nach dem Titel; der Text wird in der geöffneten Datei durchsucht, Scans ohne Textebene nicht. Kennwortgeschützte Dateien werden abgelehnt.
- Formen: kein Drehen, keine runden Ecken; Radierer und Lasso erfassen sie nicht.
- Notizzettel: nur auf dem Blatt; Lasso und langer Druck wirken dort nicht. Der Wechsel auf eine andere Seite ist nur über den Hinweis umkehrbar, solange er steht.
- Bearbeitet eine ältere Version eine Seite, bleiben Formen und Zettel erhalten, im Vorschaubild dieser Version fehlen sie.

## Schritt 0.6 – Abschluss

- Version `0.6`, Build 15. Gegenüber `v0.5.9` ändern sich nur Dokumente und Versionsnummer.
- **Prüflauf 0.6** (`pruefen.sh`, iPad Pro 13" und iPhone, 24.12.2026): 865 Einzeltests (368 Kern, 14 Erscheinungsbild, 483 App) und 85 Oberflächentests bestanden (auf dem iPhone 26 davon übersprungen: was den Stift oder die Stiftleiste der Notizen braucht; dazu auf beiden Geräten die 7 Läufe für Bildschirmfotos, die nur auf Anforderung laufen); Zeilenabdeckung 98,4 % (iPad-Simulator), 97,4 % (iPhone-Simulator), 182 Dateien, keine Datei unter 90 %, jede Funktion aufgerufen oder begründet ausgenommen (10 Ausnahmen); Dialogverzeichnis in Ordnung (83 Dialoge, 320 Bedienelemente); Dokumentationsprüfung 0 Lücken, Textprüfung 438 von 438; Vorlagenprüfung 94 Vorlagen ohne Beanstandung; Gegenprobe zum Dateiformat gegen die Versionen 0.2, 0.3, 0.4 und 0.5.1 bestanden; Archivieren (Release) ohne Warnung. Danach sind nur noch diese Ergebnisse in die Dokumente eingetragen.
- **Zwischenschritte:** Jede Marke von `v0.5.2` bis `v0.5.9` hat einen eigenen vollen Lauf auf beiden Simulatoren bestanden.
- **Berichtigung:** Die Nachricht zur Marke `v0.5.3` ordnet mehrere SW-Nummern falsch zu; richtig stehen sie in der Tabelle oben und in der Nachricht zu `v0.5.4`.

## Prüfliste für echte Geräte

1. **Ruhezustand:** beim Schreiben das iPad in den Ruhezustand gehen lassen, im Stromsparmodus, einmal kurz und einmal länger als 30 Minuten. Danach dieselbe Stelle. Dasselbe nach dem Beenden über den App-Umschalter.
2. **„Bildschirm anlassen“** mit 5 und 10 Minuten.
3. **Symbole** mit allen genutzten Stiften, besonders dem Fineliner in geringer Stärke.
4. **Aufgelegte Hand und einzelner Finger:** eine Seite oben und unten beschreiben, mit „Normal“ und „Stark“. Ohne Stift mit einem Finger rollen, blättern und die Lupe verschieben, auch mit dem Daumen: Das muss immer wirken. Wirkt es nicht, ist die Schwelle zu niedrig; bis zu einer Korrektur hilft „Aus“. Bei eingeschaltetem Abgleichprotokoll stehen Grund und Auflagefläche verworfener Berührungen darin.
5. **Mit dem Finger blättern,** auch vergrößert; Lupe tippen; mit zwei Fingern zoomen.
6. **Auftragszeichen:** mit dem Stift daneben und darüber schreiben, mit dem Finger verschieben.
7. **Seite herauslösen und Notiz hinzufügen,** je Verschieben und Kopieren, mit „Rückgängig“; Notizbuch mit und ohne Aufträge.
8. **Abgleich** zwischen iPad und iPhone mit den neuen Abständen, normal und im Stromsparmodus; auch für Formen, Zettel und PDF.
9. **Erkannter Text** einer eigenen Seite, Vergleich mit 0.5; Suche danach.
10. **Eingescanntes Notizbuch** von etwa 60 MB hinzufügen, auf beiden Geräten öffnen und durchblättern; ein Hinzufügen abbrechen; „PDF teilen“ an eine andere App.
11. **Formen und Notizzettel mit dem Stift:** auf und neben dem Zettel schreiben, über den Rand hinaus, radieren, Formenerkennung, am Klebestreifen ziehen; Zettel auf eine andere Seite.
12. **Akku:** einen Arbeitstag mit eingeschaltetem Abgleichprotokoll; danach Anteil von Schreibwerk in den Batterie-Einstellungen und `protokolle_pruefen.py --werte`.
13. **Eigene Vorlagen beim Cloud-Anbieter:** einen Ordner mit mindestens acht Bildern öffnen, die noch nicht auf dem Gerät liegen, und währenddessen weiterarbeiten. Alle Bilder erscheinen, nichts bleibt stehen.
14. **Üben ohne Fingerzeichnen:** mit dem Stift zeichnen, dann mit dem Finger oder der Hand waagerecht über das Feld wischen. Das Üben bleibt offen, die Zeichnung erhalten.
