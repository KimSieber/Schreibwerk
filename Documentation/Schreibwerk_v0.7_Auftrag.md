# Schreibwerk v0.7 – Auftrag

Dieses Dokument ist der vollständige Auftrag für Version 0.7: drei Fehler aus dem Test von 0.6.1 (SW-86, SW-89, SW-90), Wünsche aus dem Gebrauch (SW-55, SW-66, SW-67, SW-69, SW-87, SW-88, SW-91), die Umstellung des Abgleichs (SW-83, SW-84) und Befunde aus dem Code-Review vom 25.12.2026 (SW-85, SW-92 und die in Abschnitt 10 genannten). Für die Umsetzung ist es die einzige Quelle; das Backlog wird erst nach Fertigstellung nachgezogen. Die Kennungen `SW-…` dienen nur der späteren Zuordnung.

Es gelten alle Regeln aus `CLAUDE.md` (Entscheidungsregel, Dokumentation, Tests, Texte, Versionen). Rechner-, konto- und gerätebezogene Angaben stehen in `CLAUDE.local.md`.

**Einzelheiten der Review-Befunde** stehen unter ihrer Kennung (z. B. `M2-85090b8b`) in `Documentation/Intern/reviews/review-2026-12-25/`: `report.md` zum Lesen, `findings.json` zum Suchen. Die Zeilennummern gelten für den Stand vor Version 0.6.1. Weicht eine Empfehlung des Reviews von diesem Auftrag ab, gilt der Auftrag.

## 1. Arbeitsweise für 0.7

- **Ein Durchgang ohne Rückfragen.** Entscheidungen nach der Entscheidungsregel treffen und in der Entwicklungsdokumentation begründen. Abschnitt 12 nennt die Entscheidungen, die dieser Auftrag schon getroffen hat.
- **Kims Anteil ist auf zwei Zeitpunkte begrenzt:**
  1. Start dieses Auftrags.
  2. Abnahme von 0.7: Hochladen nach TestFlight und Test auf iPad und iPhone sind ein Vorgang.

  Es gibt keinen Testbuild zwischendurch. Was sich ohne echtes Gerät nicht klären lässt, kommt in die Prüfliste für echte Geräte.
- **Fehler zuerst.** Schritte in dieser Reihenfolge:

| Schritt | Inhalt | Abschnitt |
|---|---|---|
| 0 | Vorab: Auftrag und Dokumente übernehmen, Protokoll auswerten | 2 |
| 1 | Fehler: Herauszoomen auf dem Whiteboard (SW-86), Stiftleiste mit dem Stift (SW-90), `testDialogPickers` | 3 |
| 2 | Runde Stiftpalette (SW-92, SW-89, SW-88, SW-91) | 4 |
| 3 | Bedienzeile und Übersicht von Whiteboard und Mindmap nach oben (SW-87) | 5 |
| 4 | Ablage: Zugriffe über den Dienst (SW-84), Prüfung nur beim Öffnen (SW-83) | 6 |
| 5 | Notizbuch: mehrere Seiten auswählen (SW-66), weicher Übergang beim Blättern (SW-69) | 7 |
| 6 | Auftragsliste: eine Zeile je Auftrag (SW-67), Spalten je Wochentag (SW-55) | 8 |
| 7 | Beschreibung des Dateiformats (SW-85), Abschluss 0.7 | 9, 11 |

- **Zuerst der Test, dann die Behebung:** Zu jedem Fehler aus Schritt 1 und 2 entsteht zuerst ein Test, der ihn zeigt. Lässt sich ein Fehler im Simulator nicht nachstellen (Stift, Auflagefläche der Hand), steht das mit Begründung in der Entwicklungsdokumentation, und die Regel dahinter wird so weit wie möglich im Kern oder als Einzeltest belegt.
- **Testdurchgang nach jedem Schritt:** `Werkzeuge/Pruefung/pruefen.sh` auf beiden Simulatoren, alle Prüfungen grün. Erst danach ein Commit je Schritt. Die Schritte 1 bis 3 und 5 zusätzlich mit den betroffenen Oberflächentests auf einem 11-Zoll-iPad im Vollbild, quer und hoch.
- **Marke:** Es gibt nur eine Marke, `v0.7` (annotiert), nach dem Abschluss. Zwischenmarken `v0.6.x` entstehen nicht; die Nummer 0.6.3 bleibt für eine mögliche Korrektur der Version im App Store frei, die aus der Marke `v0.6.2` auf einem eigenen Zweig entstünde. Auf `main` liegt nie ein halber Schritt; Begonnenes bleibt auf einem eigenen Zweig. Lässt sich ein Schritt nicht fertigstellen, wird 0.7 ohne ihn abgeschlossen, und das steht am Anfang der Entwicklungsdokumentation.
- **Dateiformat:** Die Formatversion bleibt 1. Neu ist nur ein zusätzliches Feld am Auftrag (Abschnitt 8). `altversion_pruefen.sh` läuft zusätzlich gegen `v0.6.2`.
- **Version im App Store:** 0.7 ist das erste Update für Nutzer der veröffentlichten Version 0.6.2. Eine Ablage, die 0.6.2 geschrieben hat, muss ohne Zutun weiter funktionieren; ein Test öffnet dazu eine mit dem Kern von `v0.6.2` geschriebene Ablage.
- **Kein Umbau nebenbei:** Die großen Klassen (`NoteEditorModel`, `PageCanvasView`, `BoardCanvasView`, `BoardModel`) werden nicht aufgeteilt. Neues entsteht aber in eigenen Typen und nicht in diesen Klassen; doppelte Stellen werden nur dort zusammengelegt, wo Abschnitt 10 es nennt oder wo ein Schritt ohnehin beide Stellen ändert.
- **Lücken im Auftrag:** nach der Entscheidungsregel entscheiden, nicht nachfragen; jede solche Entscheidung kommt in die Entwicklungsdokumentation unter „Entscheidungen zur Bestätigung“, mit gewähltem Weg und verworfener Alternative.

## 2. Schritt 0 – Vorab

- Dieser Auftrag und die am 29.12.2026 gekürzte `CLAUDE.md` werden als erster Commit übernommen; `CLAUDE.md` nennt den Auftrag danach unter „Planung“ als vorliegend.
- **Dokumente auf den Stand der Einreichung bringen:** Gesamtkonzept (Abschnitte 2.9 und 7) und Entwicklungsdokumentation 0.6.2 (Nachtrag am Anfang): Version 0.6.2 ist am 29.12.2026 hochgeladen und eingereicht, die Entscheidungen zur Bestätigung sind bestätigt. Das iPhone Duo wird nicht unterstützt; die Hinweise auf Bildschirmfotos dafür entfallen. „Korrigieren und merken“ für die Handschrifterkennung (SW-68) ist auf eine spätere Version verschoben.
- **Protokoll auswerten:** Liegen unter `Protokoll/` der echten Ablage (Ort in `CLAUDE.local.md`) Einträge ab dem 29.12.2026, diese vor Schritt 1 auswerten, besonders die Art „beruehrung“. Die Ablage wird dabei nur gelesen. Stand bei der Planung: Es gab nur Protokolle vom 18. und 19.12.2026.

## 3. Schritt 1 – Fehler

### 3.1 Herauszoomen auf dem Whiteboard (SW-86)

**Befund (Test von 0.6.1 auf dem iPad):** Auf Notizen und in der Mindmap arbeitet der Zoom mit zwei Fingern einwandfrei. Auf dem Whiteboard gelingt das Hineinzoomen; das Herauszoomen gelingt erst, nachdem in derselben Geste etwas hineingezoomt wurde. Es wirkt, als würden zwei auseinanderliegende Finger nicht als Startposition angenommen. Reagiert die Fläche nicht, bewegt sich auch das Rechteck des Ausschnitts in der kleinen Übersicht nicht.

**Ansätze aus dem Quelltext (nicht belegt), einzeln prüfen:**

1. **Untere Grenze ohne Rückmeldung:** `BoardCanvasView` setzt `bouncesZoom = false` und eine kleinste Zoomstufe (`BoardCamera.minimumZoom(occupied:viewSize:)`, höchstens `overviewZoom` = 0,25, bei großem belegtem Bereich tiefer). Steht die Fläche an dieser Grenze, bewirkt Zusammenziehen nichts; nach kurzem Aufziehen geht es bis zur Grenze zurück. Das passt zum Befund. Zu prüfen ist, warum es in der Mindmap nicht auffällt (anderer belegter Bereich, andere Grenze) und ob `canvas.minimumZoomScale = min(minimumZoom, canvas.zoomScale)` die Grenze nach einer Geste höher hält als gewollt.
2. **Handballenschutz:** Zwei weit gespreizte Finger liegen flacher und größer auf; zu prüfen ist, ob `TouchGuard` sie auf der Fläche schon beim Aufsetzen verwirft (anders als auf dem Blatt, das seit 0.6.1 richtig arbeitet) oder ob `handWasRejected` die Geste zurücksetzt.
3. **Wettstreit der Gesten:** ob auf dem Whiteboard eine andere Geste (langer Druck, Auswahl, Verschieben mit zwei Fingern) die Zoomgeste abfängt, solange die Finger weit auseinander liegen.

**Erwartet:**

- Zusammenziehen mit zwei Fingern verkleinert aus jeder Zoomstufe sofort, auch mit weit gespreizten Fingern als Startposition.
- An der unteren Grenze federt die Fläche sichtbar, damit erkennbar ist, dass die Grenze erreicht ist.
- Die untere Grenze erlaubt immer, den ganzen belegten Bereich mit Rand zu sehen, mindestens aber die Stufe 0,25.
- Das Rechteck der kleinen Übersicht folgt jeder Zoomänderung.
- Der Handballenschutz (SW-62) und die Regeln aus 0.6.1 (SW-71) bleiben wirksam.

### 3.2 Stiftleiste mit dem Stift bedienen (SW-90)

**Befund:** Die Wahl eines Stifts in der oberen Leiste gelingt mit dem Finger immer, mit dem Apple Pencil oft erst nach mehreren Versuchen. In der runden Stiftpalette gelingt sie mit dem Stift einwandfrei.

**Ansatz aus dem Quelltext (nicht belegt):** Die Stiftknöpfe (`PenToolbar.penButton`) sind die einzigen Knöpfe, die den Tipp nicht direkt bekommen. Er wird aus dem Verlauf der Geste „Halten und Verschieben“ abgeleitet (`highPriorityGesture` aus `LongPressGesture` und `DragGesture`, `pressChanged`, `didScrollWhilePressed`), und die Reihe der Stifte ist rollbar. Eine Stiftspitze rutscht beim Tippen leicht; das beendet vermutlich das Halten vorzeitig oder gilt als Rollen, und der Tipp wird verworfen. Die runde Stiftpalette nutzt einen einfachen Tipp.

**Erwartet:**

- Ein Tipp mit dem Stift wählt einen Stift so zuverlässig wie ein Tipp mit dem Finger, auch wenn die Spitze beim Tippen einige Punkt rutscht.
- Dasselbe gilt für alle übrigen Knöpfe der Stiftleiste, der Seitenleiste und der Leisten von Whiteboard und Mindmap; sie sind einzeln durchzusehen.
- Halten und Verschieben zum Umordnen (SW-29) und das Rollen der Reihe bleiben erhalten.
- Die Entscheidung „Tipp, Halten oder Rollen“ liegt als Regel mit Schwellwerten an einer Stelle und ist als Einzeltest belegt, auch mit einem Tipp, der sich um einige Punkt bewegt. Der Simulator kennt keinen Stift; der Beleg am Gerät steht in der Prüfliste.

### 3.3 `testDialogPickers` auf dem 11-Zoll-iPad

Der Oberflächentest findet auf dem 11-Zoll-iPad-Simulator nach dem Tipp auf „Eigene Farbe“ die Farbauswahl des Systems meist nicht (Entwicklungsdokumentation 0.6.1, „Bekannte Grenzen“). Zu klären ist, ob die App auf kleineren iPads die Farbauswahl nicht zeigt oder ob der Test sie nicht findet. Ein Fehler der App wird behoben; ein Fehler des Tests ebenso. Dabei `A3-aa8d49fa` umsetzen: Die internen Namen von Systemdialogen, auf die sich die Oberflächentests stützen, stehen an einer Stelle, mit der Systemversion, auf der sie geprüft sind.

## 4. Schritt 2 – Runde Stiftpalette

Reihenfolge: zuerst der gemeinsame Strichabbruch, dann die Palette auf Notizzetteln, dann die neuen Einträge, zuletzt das Schließen.

### 4.1 Begonnenen Strich überall auf demselben Weg abbrechen (SW-92)

Befunde `M2-85090b8b`, `M2-3c4448b8`, `A3-472a5ce2`.

- Ein gemeinsamer Weg (Erweiterung an `PKCanvasView`) bricht alle Zeichengesten von PencilKit ab. Ihn nutzen Notizblatt, Whiteboard, Mindmap, Schreibstreifen der Lupe, Notizzettel und die Formenerkennung (`ShapeHoldController.cancelStroke`).
- Das Abbrechen einer Geste durch Aus- und Einschalten steht an einer Stelle.
- Ein Test zählt die Zeichengesten einer frischen PencilKit-Fläche und schlägt an, wenn eine Systemversion die Annahme ändert.
- Der Zugriff auf die Zurück-Geste der Navigation über einen Textschlüssel wird durch die typisierte Eigenschaft ersetzt.

**Abnahme:** Beim Öffnen der Palette per langem Druck und beim Erkennen einer Form bleibt nirgends ein begonnener Strich zurück.

### 4.2 Palette auf dem Notizzettel (SW-89)

- Ein langer Druck auf einen Notizzettel öffnet die runde Stiftpalette wie auf dem Blatt.
- Sie bietet dort Stifte, Farben, Stiftbreite, Rückgängig, Wiederherstellen und den Radierer. Auftrag, Delegation, Notizzettel und Formen gibt es dort nicht.
- Der beim langen Druck entstandene Punkt wird verworfen (Weg aus 4.1).
- Dabei `M2-8eb674ce` umsetzen, soweit es der Schritt berührt: Die Verfolgung der Berührung (Halten, Formenerkennung, langer Druck) für Blatt, Fläche, Zettel und Schreibstreifen liegt in einem gemeinsamen Helfer statt in vier Kopien.

### 4.3 Notizzettel, Formen und Radierer in der Palette (SW-88)

- Die Palette bekommt die Einträge „Notizzettel“, „Rechteck“, „Ellipse“ und den Radierer.
- Wurde die Palette per langem Druck geöffnet, entstehen Zettel und Form an dieser Stelle, mit den zuletzt benutzten Einstellungen (Farbe, Füllung, Größe). Wurde sie ohne Stelle geöffnet (Geste am Stift, Stiftleiste), wartet der Eintrag wie im Menü auf einen Tipp.
- Der Radierer wird gewählt, wie ihn die Stiftleiste wählt, mit seiner dort eingestellten Art.
- Der Weg über das Menü bleibt.
- Auf dem Whiteboard: Formen und Radierer, kein Notizzettel. In der Mindmap und beim Üben: nur der Radierer, soweit es ihn dort gibt.
- Die Anordnung der Palette ist neu zu ordnen; alle Tippflächen bleiben mindestens 44 Punkt groß, die Palette bleibt am Rand des Bildschirms vollständig sichtbar.

### 4.4 Palette schließt nach jeder Auswahl (SW-91)

- Die Palette schließt nach jedem Tipp, ohne Ausnahme: Stift, Farbe, Stiftbreite, Rückgängig, Wiederherstellen, Radierer, Auftrag, Delegation, Notizzettel, Form.
- Bei der Stiftbreite schließt sie, sobald Finger oder Stift abheben.
- Nach dem Schließen kann sofort geschrieben werden; es bleibt keine Fläche zurück, die den ersten Strich abfängt.
- Die Oberflächentests der Palette sind dreimal geschrieben (`M2-1fd29153`); sie werden bei der Anpassung zu einem Helfer.

## 5. Schritt 3 – Bedienzeile und Übersicht nach oben (SW-87)

**Befund:** Auf dem Notizblatt liegt die Seitenleiste seit 0.6 oben, damit die aufgelegte Hand nichts auslöst. Auf Whiteboard und Mindmap liegen die Bedienzeile und die kleine Übersicht noch unten.

**Erwartet:**

- Auf dem iPad liegen auf Whiteboard und Mindmap die Bedienzeile und die kleine Übersicht oben, unter der Stiftleiste. Die Übersicht bleibt bedienbar (Ausschnitt verschieben).
- Auf dem iPhone bleibt alles, wie es ist.
- Nichts verdeckt die Leiste am gewählten Knoten (`MindBar`), die Suchleiste oder die Leisten für Auswahl und Formen; im Hochformat des 11-Zoll-iPads passt alles nebeneinander oder weicht geordnet aus.
- Dialogverzeichnis und Oberflächentests folgen.

## 6. Schritt 4 – Ablage

### 6.1 Alle Zugriffe über den Dienst (SW-84)

Befund `A4-40a5e463`, zuerst umsetzen.

- `LibraryService.store` ist außerhalb des Dienstes nicht mehr erreichbar. Der Dienst bekommt die wenigen Aufrufe, die die bisherigen Stellen brauchen (Protokolleintrag, eigener Stand, Zeitstempel).
- Das Abgleichprotokoll schreibt nicht mehr vom Hauptthread und läuft durch das Tor (`StorageGate`).
- `PDFLibrary` und `OwnSketchModel` bauen keinen eigenen Dateizugriff mehr, soweit sie auf die Ablage zugreifen. Der Ordner für eigene Vorlagen liegt außerhalb der Ablage und behält seinen eigenen Zugriff; das wird als Ausnahme benannt.
- Ein Test hält fest, dass außerhalb des Dienstes kein Zugriff auf die Ablage entsteht.
- Dabei: Die Nachbildung eines Anbieters (`ProviderDouble`) zieht aus dem ausgelieferten Kern in ein eigenes Ziel für Tests (`M1-09b89f7d`).

### 6.2 Prüfung der Ablage nur noch beim Öffnen (SW-83)

**Nutzungsbild:** Bearbeitet wird auf einem Gerät, meist dem iPad; ein zweites Gerät dient im Ausnahmefall zum Ansehen. Gleichzeitiges Bearbeiten ist unwahrscheinlich und wird nicht durch laufendes Prüfen behandelt.

**Geprüft wird nur noch:**

- beim Start der App und bei der Rückkehr in die App (Bibliothek; ein dabei offenes Dokument einmal),
- beim Öffnen eines Dokuments: Notiz, Notizbuch, Whiteboard, Mindmap, PDF-Dokument,
- in der Bibliothek zusätzlich nach dem Schließen eines Dokuments und beim Herunterziehen.

**Es entfallen:** die regelmäßige Abfrage geöffneter Dokumente und der Bibliothek (`PollPlan`, `PollClock` und ihre Einstellungen), die Beobachter auf den Ordnern (`NoteWatcher`) und alles, was nur ihnen dient. Ungenutzt gewordener Code wird entfernt, nicht stillgelegt (auch `M1-19fab321`).

**Es bleiben:**

- Beim Öffnen erscheint der aktuelle Stand, auch wenn eine Datei erst geladen werden muss: „Wird geladen …“ und der erneute Versuch bleiben, bis der Stand vollständig ist. Dieser Versuch endet, sobald geladen ist; er ist keine laufende Prüfung. Die vier Kopien des erneuten Versuchs werden dabei ein Typ (`M2-ff609df7`).
- Vor jedem Speichern vergleicht das Gerät wie bisher mit dem Stand, den es kennt, ohne die Ablage dafür eigens aufzufrischen.
- Die Abgleichprüfung in den Einstellungen und das Abgleichprotokoll.
- Texterkennung und Vorschaubilder nur in Schreibpausen.

**Regeln für Konflikte** (einfach gehalten):

1. Je Datei gilt die letzte Änderung: Seitenbeschreibung, Auftrag, Knoten, Notizzettel, Form, Element, Beschreibung des Dokuments.
2. Handschrift wird wie bisher strichweise zusammengeführt; der Vermerk entfernter Striche und der Zustand „nicht lesbar“ gelten unverändert.
3. Eine Löschung gilt, außer das Gelöschte wurde danach geändert: Dann bleibt das Dokument oder die Seite erhalten.
4. Konfliktkopien des Anbieters werden wie bisher beim Lesen aufgelöst, nach den Regeln 1 bis 3.
5. Der Nutzer bekommt keinen Hinweis, außer das offene Dokument wurde woanders gelöscht und hier nicht geändert: Dann schließt es beim nächsten Speichern oder bei der Rückkehr in die App mit der bisherigen Meldung.

Die Regeln liegen im Kern und sind dort getestet, je Regel mit einem Fall für Notiz und für Fläche. Kein Fall darf zu unvollständigen oder widersprüchlichen Daten führen (etwa eine Seite, die `notiz.json` nennt, die aber entfernt ist).

**Abnahmekriterien:**

- Solange ein Dokument offen ist und die App vorn bleibt, liest die App nichts aus der Ablage außer dem, was sie zum Speichern und zum Nachladen sichtbarer Teile braucht. Ein Test zählt die Zugriffe über die Nachbildung des Anbieters.
- Wird auf einem zweiten Gerät geändert, während das Dokument hier offen ist, erscheint die Änderung nach dem erneuten Öffnen oder nach der Rückkehr in die App; bis dahin geht hier nichts verloren.
- Die Messwerte zum Energiebedarf (SW-65, `MetricLog`) bleiben erhalten; der Vergleich vorher und nachher steht in der Entwicklungsdokumentation, soweit er sich am Rechner bestimmen lässt.

`CLAUDE.md` (Abschnitt 4) und das Gesamtkonzept fassen die Einträge zum Abgleich neu; der Hinweis „Abgleich ab 0.7“ in `CLAUDE.md` entfällt dann. Zeitwerte in neuem und berührtem Code werden als Wert übergeben, nicht als veränderliche statische Größe (`A4-df5defa9`).

## 7. Schritt 5 – Notizbuch

### 7.1 Mehrere Seiten auswählen (SW-66)

- Das Kontextmenü einer Seite in der Seitenübersicht (langer Druck) bekommt den Eintrag „Auswählen“.
- Danach zeigt jede Seite oben rechts einen kleinen Kreis; die Seite, auf der gedrückt wurde, hat einen Haken. Ein Tipp auf eine Seite oder ihren Kreis wählt sie dazu oder ab.
- Für die Auswahl gibt es gemeinsam: **Löschen**, **In neues Notizbuch kopieren**, **In neues Notizbuch verschieben**. Die Aktionen stehen im Kopf der Übersicht, zusammen mit der Zahl der gewählten Seiten und „Fertig“.
- Das neue Notizbuch bekommt die Seiten in ihrer Reihenfolge im Ausgangsnotizbuch, mit allem Inhalt (Handschrift, Elemente, Formen, Notizzettel, Aufträge, Anhänge) nach den Regeln von `PageTransfer`; Einband und Papier wie beim Herauslösen einer einzelnen Seite.
- Löschen fragt einmal nach, mit der Zahl der Seiten. Löschen und Verschieben lassen sich über den Hinweis mit „Rückgängig“ zurücknehmen. Bei unvollständig geladenem Stand wird nichts geschrieben; eine nicht lesbare Seite wird weder gelöscht noch verschoben, und die Meldung sagt das.
- Die erzeugte Seite „Aufträge“ ist nicht auswählbar. Sind alle Seiten gewählt, gilt beim Löschen und Verschieben dieselbe Regel wie heute beim Löschen der letzten Seite eines Notizbuchs.
- Die Auswahl gibt es im Raster und in der Leiste, auf iPad und iPhone.
- Der Helfer für das Kontextmenü einer Seite in den Oberflächentests ist viermal geschrieben (`M2-0bd12661`); er wird dabei einer.

### 7.2 Weicher Übergang beim Blättern mit dem Finger (SW-69)

**Befund:** Das Blättern mit dem Finger (SW-54) funktioniert, sieht aber nicht flüssig aus: Der Bildschirm zuckt, die neue Seite erscheint einfach.

**Auftrag: prüfen und bei positivem Ergebnis umsetzen.**

- Beim Blättern mit dem Finger, vor wie zurück, schiebt sich die alte Seite in Zugrichtung hinaus und die neue fährt von der anderen Seite ein.
- Gilt nur für die Wischgeste mit dem Finger. Blättern über Seitenleiste und Übersicht bleibt, wie es ist.
- Die Regel „eine Seite zur Zeit“ bleibt: Es gibt weiter eine PencilKit-Fläche; der Übergang arbeitet mit Bildern der Seiten.
- Der Stift kann unmittelbar nach dem Übergang schreiben; ein Strich, der während des Übergangs beginnt, geht nicht verloren und landet auf der neuen Seite.
- „Bewegung reduzieren“ des Systems schaltet den Übergang ab.
- Das Speichern beim Blättern und die Regeln aus SW-70 bleiben unverändert.
- Lässt sich der Übergang nicht ohne Zucken oder nicht ohne Risiko für Speichern und Stifteingabe bauen, bleibt es beim bisherigen Verhalten, und die Entwicklungsdokumentation nennt den Grund.

## 8. Schritt 6 – Auftragsliste

Gemeint ist in beiden Einträgen die Auftragsliste als erzeugte Seite am Anfang des Notizbuchs (Seite 1 ff., `AssignmentBook`, `AssignmentBookPainter`), nicht das Listenfenster.

### 8.1 Eine Zeile je Auftrag (SW-67)

- Je Auftrag eine Zeile mit Zeichen und Auftragstext (die Notiz; bei Delegationen Empfänger und Notiz). Datum, Seite und Erledigungsvermerk stehen nicht mehr in der Zeile. Zu langer Text wird am Ende gekürzt.
- Ein Tipp auf die Zeile öffnet dasselbe kleine Fenster wie ein Tipp auf das Zeichen am Seitenrand: mit allen Daten des Auftrags, änderbar. Das Fenster zeigt dabei zusätzlich die Seite und einen Knopf, der zur Stelle in den Notizen springt. Die Zeile selbst springt nicht mehr.
- Reihenfolge und Abschnitte der Liste bleiben.

### 8.2 Spalten je Wochentag mit Priorität (SW-55)

- Der Abschnitt „Aufträge“ bekommt rechts sieben schmale Spalten **Mo, Di, Mi, Do, Fr, Sa, So** unter der Überschrift „Erledigen geplant (Prio)“. Der Abschnitt „Delegationen“ bekommt keine Spalten.
- In eine Zelle wird die Priorität 1, 2 oder 3 eingetragen. Der Eintrag ordnet damit zugleich den Wochentag zu.
- Ein Tipp in die Zelle öffnet ein kleines Menü: 1, 2, 3, leer.
- Je Auftrag sind mehrere Tage möglich.
- **Die Spalten sind unspezifisch:** kein Datum, keine Kalenderwoche, kein selbsttätiges Verschieben, Zurücksetzen oder Sortieren. Zuordnen und Verschieben macht der Nutzer selbst.
- Erledigte Aufträge behalten ihre Einträge und zeigen sie abgeblasst.
- **Ablage:** ein zusätzliches Feld am Auftrag (Wochentag → Priorität). Ältere Versionen erhalten unbekannte Felder beim Schreiben; die Gegenprobe belegt das. Das Erhalten unbekannter Felder ist dreimal geschrieben (`M2-38aa7e14`); es wird dabei eine Stelle.
- Die Spalten erscheinen auch im PDF der Auftragsliste und in der Miniatur. Auf dem iPhone sind sie ebenso bedienbar.
- Bedienungshilfen: Jede Zelle nennt Auftrag, Wochentag und Priorität.
- Die Lage von Zeilen, Spalten und Tippflächen rechnet der Kern (`AssignmentBookLayout`); auf jedem Papierformat bleibt für den Auftragstext mindestens die halbe Breite.

## 9. Schritt 7 – Beschreibung des Dateiformats (SW-85)

Befund `A6-8076c78b`. `Documentation/Dateiformat.md` beschreibt die Formatversion 1 an einer Stelle: jede Datei der Ablage mit Feldern, Typen und zulässigen Werten (auch die Form der Anhangsnamen und das neue Feld aus Abschnitt 8.2), die Regel für unbekannte Felder und für unbekannte Dateien, und was ältere Versionen übergehen. `CLAUDE.md` verweist darauf; der Dateibaum dort bleibt als Übersicht.

## 10. Befunde aus dem Code-Review

Zusätzlich zu SW-84, SW-85 und SW-92 werden diese Befunde bearbeitet, jeweils im genannten Schritt:

| Kennung | Inhalt | Schritt |
|---|---|---|
| `A3-472a5ce2` | Abhängigkeit von internem Verhalten von PencilKit an einer Stelle, mit Test | 2 |
| `A3-aa8d49fa` | interne Namen von Systemdialogen in den Oberflächentests an einer Stelle | 1 |
| `A4-df5defa9` | Zeitwerte als übergebener Wert – nur in neuem und berührtem Code | 4 |
| `A4-6e9ba8c1` | zwei Ausnahmen der Schichtung – in `CLAUDE.md` benannt, erledigt; ins Gesamtkonzept übernehmen | 0 |
| `M1-09b89f7d` | Nachbildung des Anbieters in ein Ziel für Tests | 4 |
| `M1-19fab321`, `M1-4f9eb5db`, `M1-03074b49` | ungenutzter Code | 4, 7 |
| `M2-3c4448b8`, `M2-8eb674ce` | Geste abbrechen, Verfolgung der Berührung | 2 |
| `M2-1fd29153`, `M2-0bd12661` | Helfer der Oberflächentests für Palette und Seitenmenü | 2, 5 |
| `M2-ff609df7` | erneuter Versuch nach „noch nicht geladen“ | 4 |
| `M2-38aa7e14` | unbekannte Felder erhalten | 6 |

Die Entwicklungsdokumentation führt jede dieser Kennungen mit „behoben“ oder „nicht behoben“ und Grund. Hält ein Befund der Prüfung nicht stand, steht dort die Begründung.

## 11. Abschluss 0.7 und Dokumente

- Version `0.7`, Build 18, Marke `v0.7`.
- `Documentation/Schreibwerk_v0.7_Entwicklungsdokumentation.md`: je Schritt Ursache, Lösung und Tests; belegte Ursachen von SW-86 und SW-90 oder die Angabe, was nur das Gerät zeigt; Ergebnis der Prüfung zu SW-69; Entscheidungen mit Begründung, „Entscheidungen zur Bestätigung“, bekannte Grenzen, Prüfliste.
- `CLAUDE.md`, Gesamtkonzept und `README.md`: Stand, Marke, neue Regeln (Strichabbruch, Abgleich nur beim Öffnen, Regeln für Konflikte, Zugriffe nur über den Dienst), „Wo was steht“. `CLAUDE.md` bleibt dabei so knapp wie jetzt: Der Stand einer Version kommt als Zeile in die Tabelle, Einzelheiten in die Entwicklungsdokumentation.
- `CLAUDE.local.md`: Stand der Verteilung; Sprint „Version 0.7“ mit SW-55, SW-66, SW-67, SW-69 und SW-83 bis SW-92.
- Dialogverzeichnis, Texte (deutsch und englisch) und Datenschutz-Manifeste sind nachgezogen.
- **Prüfliste für echte Geräte**, kurz gehalten, vorher das Abgleichprotokoll einschalten; darin mindestens:
  1. Whiteboard: mit weit gespreizten Fingern herauszoomen, mehrfach, aus verschiedenen Zoomstufen; an der Grenze federt die Fläche.
  2. Stiftleiste: mit dem Apple Pencil zehnmal nacheinander verschiedene Stifte wählen; jeder Tipp wirkt. Halten und Verschieben ordnet weiter um.
  3. Runde Stiftpalette auf Blatt, Notizzettel und Whiteboard: öffnen per langem Druck, je einmal Stift, Farbe, Breite, Rückgängig, Radierer, Notizzettel, Rechteck, Ellipse, Auftrag – sie schließt jedes Mal, es bleibt kein Punkt zurück, danach lässt sich sofort schreiben.
  4. Whiteboard und Mindmap mit aufgelegter Hand: Bedienzeile und Übersicht oben lösen nichts aus.
  5. Abgleich: auf dem iPad schreiben, auf dem iPhone dasselbe Dokument öffnen – der Stand ist da. Auf dem iPhone offen lassen, auf dem iPad weiterschreiben, auf dem iPhone schließen und öffnen – der neue Stand ist da.
  6. Konflikt: auf dem iPhone eine Notiz in den Papierkorb legen, die auf dem iPad offen ist und danach geändert wird – sie bleibt erhalten.
  7. Mehrere Seiten auswählen, in ein neues Notizbuch verschieben, „Rückgängig“; mehrere Seiten löschen.
  8. Blättern mit dem Finger vor und zurück: Die Seiten gleiten; unmittelbar danach mit dem Stift schreiben.
  9. Auftragsliste: eine Zeile je Auftrag; Tipp auf die Zeile öffnet das Fenster; in den Spalten Prioritäten für mehrere Tage setzen und entfernen; auf dem zweiten Gerät erscheinen sie.
  10. Eigene Farbe im Fenster eines Stifts auf dem 11-Zoll-iPad.
  11. Nach dem Test: Protokoll auswerten.
- Aus dem Stand der Marke `v0.7` ein signiertes Release-Archiv erzeugen, das in Xcode unter „Organizer“ erscheint. Das Hochladen übernimmt Kim.

## 12. Entscheidungen dieses Auftrags

Nr. 1 bis 12 sind mit Kim abgestimmt (29.12.2026). Nr. 13 bis 18 hat der Auftrag ergänzt; sie gelten, solange Kim nicht widerspricht, und kommen mit in die „Entscheidungen zur Bestätigung“.

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 1 | „Korrigieren und merken“ (SW-68) in einer späteren Version | in 0.7 | 0.7 ist sonst zu groß |
| 2 | Prüfung der Ablage nur beim Öffnen von App und Dokument | laufende Prüfung | ein Gerät bearbeitet, Energiebedarf |
| 3 | Einfache Regeln für Konflikte: letzte Änderung gilt; Löschung gilt, außer es wurde geändert | Rückfrage beim Nutzer | Konflikte sind selten, Daten bleiben stimmig |
| 4 | Die runde Stiftpalette schließt nach jedem Tipp | offen bleiben bei Rückgängig und Breite | sie dient der schnellen Einzelauswahl |
| 5 | Auf dem Notizzettel: Stifte, Farben, Breite, Rückgängig, Radierer | auch Auftrag und Delegation | Aufträge gehören zur Seite |
| 6 | Formen in der Palette: Rechteck und Ellipse | weitere Formen | wie im Menü |
| 7 | SW-87 nur auf dem iPad | auch iPhone | dort keine Schwierigkeit |
| 8 | Wochentage als unspezifische Spalten, vom Nutzer gepflegt | Datum, selbsttätiges Verschieben | so gewünscht; einfach |
| 9 | Spalten nur für Aufträge, mehrere Tage möglich, Auswahl über ein kleines Menü | auch Delegationen; Durchschalten per Tipp | so gewünscht |
| 10 | Tipp auf die Zeile öffnet das Fenster des Auftrags | Sprung zur Stelle | Überblick; Sprung aus dem Fenster |
| 11 | Weicher Übergang nur für die Wischgeste | für jeden Seitenwechsel | so gewünscht |
| 12 | Mehrere Seiten: löschen, in neues Notizbuch kopieren oder verschieben | weitere Aktionen | so gewünscht |
| 13 | Eine Marke `v0.7`, ein Commit je Schritt | Zwischenmarken `v0.6.x` | 0.6.3 bleibt für eine Korrektur im App Store frei |
| 14 | Handschrift weiter strichweise zusammenführen | auch hier „letzte Änderung gilt“ | vorhanden, getestet, verliert nichts |
| 15 | Aktionen der Seitenauswahl im Kopf der Übersicht | im Kontextmenü jeder Seite | ein Ort, immer sichtbar |
| 16 | Erzeugte Seite „Aufträge“ nicht auswählbar | auswählbar | sie ist keine Seite der Ablage |
| 17 | Erledigte Aufträge behalten ihre Spalteneinträge | beim Erledigen leeren | kein selbsttätiges Ändern |
| 18 | Große Klassen bleiben; Neues in eigenen Typen | jetzt aufteilen | Speichern und Abgleich laufen stabil |

## 13. Ausdrücklich nicht in 0.7

- „Korrigieren und merken“ für die Handschrifterkennung (SW-68); die Optionen dazu stehen im Backlog.
- Weitere Suche nach Möglichkeiten, den Energiebedarf zu senken (SW-65), und der Test im Ganztageseinsatz (SW-73).
- Aufteilen der großen Klassen und die übrigen doppelten Stellen (Review-Pakete 11 und 12), feste Werte (14), Swift 6 für die App (15), Funktions- und Dateiköpfe (17).
- Bildschirmfotos für das iPhone Duo; das Gerät wird nicht unterstützt.
- Verschlüsselung der Ablage.
- Zeichenblatt mit Ebenen, Lupenleiste und Aufträge auf Whiteboard und Mindmap, Tagesseiten, Monats- und Wochenansicht, Ziele.
