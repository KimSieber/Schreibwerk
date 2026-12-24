# Schreibwerk v0.6 – Entwicklungsdokumentation

Stand: 22.12.2026. Version 0.6 „Befunde und Wünsche aus dem Gebrauch von 0.5“ entsteht in Zwischenschritten nach `Documentation/Schreibwerk_v0.6_Auftrag.md`; jeder Schritt wird auf iPad- und iPhone-Simulator geprüft und markiert. Es gibt keinen Testbuild zwischendurch; der Test auf echten Geräten folgt mit der Abnahme von 0.6.

Das Dokument endet mit den Entscheidungen, die der Auftrag offenließ, den bekannten Grenzen und der Prüfliste für echte Geräte.

## Zwischenschritte

| Marke | Inhalt | Stand |
|---|---|---|
| `v0.5.2` | Fehler: Fortsetzen an derselben Stelle, geordneter Wechsel in den Hintergrund, „Bildschirm anlassen“ (SW-56); eingefügte Symbole sind zu sehen (SW-63) | fertig |
| `v0.5.3` | Stift, Finger und Hand: Seitenleiste oben und Handballenschutz (SW-62), blättern mit dem Finger (SW-54), Lupe tippen (SW-57), Auftragszeichen (SW-58, SW-59) | fertig |
| `v0.5.4` | Notizbuch: Seite als eigene Notiz, verschieben oder kopieren (SW-51); Auftragsliste nur bei Aufträgen (SW-53) | fertig |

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

## Entscheidungen zur Bestätigung

Die Entscheidungen Nr. 17 bis 23 aus Abschnitt 11 des Auftrags gehören mit dazu.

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
