# Schreibwerk v0.6.1 – Entwicklungsdokumentation

Stand: 25.12.2026. Version 0.6.1 (Build 16) ist eine reine Stabilitätsversion nach `Documentation/Schreibwerk_v0.6.1_Auftrag.md`: zwei Fehler aus dem Test von 0.6 (SW-70, SW-71) und die Befunde aus dem Code-Review vom 25.12.2026 (SW-74 bis SW-82). Neue Funktionen gibt es nicht. Die Formatversion bleibt 1, es kommt keine Datei der Ablage hinzu.

Das Dokument endet mit der Tabelle der Review-Befunde, den Entscheidungen zur Bestätigung, den bekannten Grenzen und der Prüfliste für echte Geräte.

## Schritte

| Schritt | Inhalt | Stand |
|---|---|---|
| 1 | Zoomen und Blättern mit dem Finger (SW-71, SW-70) | fertig |
| 2 | Unlesbare Handschrift bleibt erhalten (SW-74) | fertig |
| 3 | Namen von Anhängen und Grenze der Ablage (SW-75) | fertig |
| 4 | Ordnerwechsel und „Rückgängig“ (SW-76, SW-77) | fertig |
| 5 | Fehler nicht mehr verschlucken (SW-78) | offen |
| 6 | Aufräumen, große PDF-Seiten, Hinweis zur Sperre (SW-79, SW-80, SW-81) | offen |
| 7 | Testschalter, Werkzeuge, Repository, Testlücken (SW-82) | offen |
| 8 | Abschluss 0.6.1 | offen |

## Schritt 1 – Zoomen und Blättern mit dem Finger (SW-71, SW-70)

### Was belegt ist und was nicht

Beide Fehler zeigten sich nur auf echten Geräten. Der Simulator kennt weder Stift noch Auflagefläche; die App setzt dort eine feste, kleine Fläche ein. **Vom Gerät gibt es keinen Beleg:** Unter `Protokoll/` der echten Ablage liegen keine Einträge seit dem 24.12.2026 (die jüngsten stammen vom 19.12.2026); das Abgleichprotokoll war im Test von 0.6 nicht eingeschaltet. Die Ablage wurde dafür nur gelesen.

Belegt ist deshalb der **Mechanismus**: Zu jeder Ursache gibt es einen Test, der am Stand von 0.6 scheitert und das gemeldete Verhalten zeigt. Ob am Gerät genau diese Ursachen wirkten, zeigt erst die Abnahme. Dafür schreibt der Handballenschutz ab 0.6.1 mehr mit (siehe „Beleg am Gerät nachholen“).

### Zoomen springt zurück (SW-71) – zwei Ursachen, beide mit Tests belegt

**Ursache 1: Wachsende Auflagefläche während der Geste** (die Vermutung des Auftrags; bestätigt). `TouchGuard.fingerMoved` verwarf jeden zugelassenen Finger, dessen Auflagefläche auf 35 Punkt („Normal“) oder 28 Punkt („Stark“) wuchs, mit dem Grund „Auflagefläche gewachsen“. `HandGuard.moved` meldete das mit „zurücknehmen“, und das Blatt stellte Zoom und Lage vom Aufsetzen des ersten Fingers wieder her. Beim Zoomen liegen Daumen und Zeigefinger flacher auf als beim Tippen.

Beleg am Stand von 0.6 (iPad-Simulator, Auflagefläche mit `HandTouch` nachgestellt): Zwei zugelassene Finger, Zoom auf das 1,5-Fache, die Auflagefläche eines Fingers wächst auf 37 Punkt – der Zoom steht danach wieder auf dem Wert vor der Geste (1,277 statt 1,916). Im Kern: Nach `fingerMoved(1, radius: 36)` ist der Finger mit „gewachsen“ verworfen.

**Ursache 2: Rückkehr an eine alte Stelle** (im Auftrag nicht genannt; beim Prüfen von „`restingPlace` und Ränder gehören zum selben Zeitpunkt“ gefunden). Das Blatt merkte sich seinen Ausschnitt beim Aufsetzen des ersten Fingers **auf dem Blatt** und vergaß ihn erst nach einer Rückkehr. Der Handballenschutz gilt aber für das ganze Fenster: Legt sich die Hand neben das Blatt – auf eine Leiste oder auf den Schreibstreifen der Lupe – und setzt der Stift innerhalb von 0,3 Sekunden („Stark“: 0,6) auf, meldet er „zurücknehmen“ an alle Flächen. Das Blatt kehrte dann an die zuletzt gemerkte Stelle zurück: den Ausschnitt **vor der letzten Fingergeste auf dem Blatt**, also vor dem letzten Zoomen. Wer zoomt und danach in der Lupenleiste schreibt, sieht den Zoom zurückspringen.

Beleg am Stand von 0.6: Zoomen mit zwei Fingern auf das 1,5-Fache, abgeschlossen; eine Minute später ein Finger neben dem Blatt und 0,1 Sekunden danach der Stift – der Zoom steht wieder auf dem Wert vor dem Zoomen.

**Ausgeschlossen:** die Zoomgrenzen (`minimumZoomScale` = 0,8-mal ganze Seite, `maximumZoomScale` = mindestens 4; an den Grenzen federt die Fläche nur bis zur Grenze) und ein Aufruf von `fitToWidth()` während der Geste (er läuft nur, wenn sich die Breite der Ansicht ändert; die Geste ändert die Breite der umgebenden Ansicht nicht). Der gemerkte Ausschnitt für das Fortsetzen (`restore`) wird nur beim ersten Zeigen einer Seite gesetzt und endet mit der ersten Berührung.

### Blättern mit dem Finger setzt aus (SW-70) – die fünf Ansätze einzeln

| Ansatz | Ergebnis | Beleg |
|---|---|---|
| 1 – wachsende Auflagefläche bricht den Zug ab | **trifft zu** (derselbe Mechanismus wie SW-71): Die Rollgeste wird beendet, `pull` läuft in den Zweig für abgebrochene Gesten und blättert nicht; das Blatt springt zurück | Kern: ein einzelner Finger mit wachsender Auflagefläche wird verworfen; App: die Fläche bekommt „zurücknehmen“ |
| 2 – ein Zustand bleibt hängen | **Mechanismus trifft zu, Auslöser am Gerät nicht belegt:** Eine Kennung, deren Abheben nie gemeldet wurde, vererbte ihre Entscheidung an die nächste Berührung mit derselben Kennung (`fingerBegan` gab für eine bekannte Kennung die alte Entscheidung zurück); ein stehen gebliebener Stift ließ `isPenDown` wahr, und jeder Finger war „Stift schreibt“ | Kern: `fingerBegan(1, radius: 50)` ohne Ende, danach `fingerBegan(1, radius: 10)` → weiter „große Auflagefläche“; `penBegan(5)` ohne Ende, danach `fingerBegan(5)` → „Stift schreibt“ |
| 3 – Zug nach rechts gegen „Zurück“ der Navigation | **trifft am Bildschirmrand zu, sonst nicht:** Auf dem iPad gehört ein Zug, der näher als etwa 20 Punkt am linken Bildschirmrand beginnt, der Navigation und schließt die Notiz (bei 12 Punkt geschlossen, bei 20 Punkt zurückgeblättert). Auf dem iPhone blätterte der Zug in der Probe auch bei 6 Punkt | Probe im Simulator mit Zügen ab 60, 40, 28, 20, 12 und 6 Punkt vom Rand; nicht geändert, siehe Entscheidung 4 |
| 4 – Randlage | **trifft zu:** Nach leichtem Zoomen ist das Blatt wenige Punkt breiter als die Einpassung. Sein Rand ist zu sehen, es liegt aber mehr als 2 Punkt vom Ende entfernt, und der Zug blätterte nicht. Liegt es am rechten Ende, ging nur das Vorblättern – das passt zu „vor allem das Zurückblättern hängt“ | App: Zoom auf das 1,02-Fache, Blatt am rechten Ende, Zug 120 Punkt nach rechts → blättert nicht |
| 5 – waagerechter Anteil zu streng | **trifft zu:** Verlangt war doppelt so viel waagerecht wie senkrecht (höchstens 26,6 Grad); ein Daumen zieht im Bogen | Kern: Zug (110, 70) über 90 Punkt blättert nicht |

`restingPlace` und die Ränder gehörten beim Beginn des Zugs zum selben Zeitpunkt, solange die Fläche die Berührung selbst gesehen hat; das war in keiner Probe anders. Der Fehler aus Ursache 2 von SW-71 betrifft die Rückkehr, nicht das Blättern.

### Lösung

**Regel im Kern (`TouchGuard`): Eine gewollte Geste verwirft keine wachsende Auflagefläche mehr.**

- **Zwei Finger:** Liegen mindestens zwei Finger, keiner davon verworfen, und setzte der zweite innerhalb von 0,5 Sekunden nach dem ersten auf, gelten alle als gewollte Geste. Setzte der zweite später auf, beginnt die Geste, sobald sich einer der Finger 10 Punkt bewegt hat. Liegt daneben eine verworfene Berührung, gibt es keine Zwei-Finger-Geste.
- **Ein Finger:** Hat er 20 Punkt zurückgelegt, ist die Bewegung gewollt (Rollen, Blättern).
- **Was bleibt (SW-62):** Setzt der Stift auf, enden Rollen und Zoomen – auch eine gewollte Geste. Eine von Anfang an große Auflagefläche bewirkt nichts, auch nicht zusammen mit einem zweiten Finger. Eine Hand kurz vor dem Stift setzt das Blatt zurück. Eine einzelne Berührung, die an ihrem Ort wächst, wird wie bisher verworfen und zurückgenommen: Eine aufgelegte Hand wächst, bevor sie wandert.
- Die App meldet dafür den Ort jeder Berührung (`HandTouch.location`); den Weg rechnet der Kern.

**Rückkehr nur an eine Stelle, die zu dieser Berührung gehört.** `PenArrival` nennt, seit wann zurückzunehmen ist (Aufsetzen der frühesten betroffenen Berührung); `HandGuardClient.handWasRejected(rewindsSince:)` reicht das weiter. Blatt und Fläche merken ihren Ausschnitt mit dem Zeitpunkt der Berührung und kehren nur zurück, wenn er nicht älter ist. Eine Hand neben dem Blatt bewegt das Blatt nicht mehr.

**Hängende Zustände.**

- Eine Kennung mit anderem Zeitpunkt des Aufsetzens ist eine neue Berührung und erbt nichts; gehörte die Kennung einem Stift, ist er abgehoben, und umgekehrt. Mehrere Beobachter melden dieselbe Berührung weiter mit demselben Zeitpunkt; das ändert nichts.
- `HandGuard.accepts` belässt einer schon liegenden Berührung ihre Entscheidung (ihr Zeitpunkt ist dann der der letzten Bewegung).
- `TouchGuard.reset` und `HandGuard.reset` leeren den Zustand: beim Seitenwechsel, beim Wechsel in den Hintergrund und wenn die Fläche das Fenster verlässt (`forgetTouches` in `PageCanvasView` und `BoardCanvasView`). Dabei endet auch ein laufender Zug, und die gemerkte Stelle entfällt.

**Blättern.**

- `SheetEdges` bekommt die Breite des freien Rands neben dem Blatt: Der Rand gilt als erreicht, solange er im Bild liegt. Ein vergrößertes Blatt, dessen Rand außerhalb des Bilds liegt, blättert weiterhin nicht. Dasselbe gilt für die Seite eines PDF-Dokuments.
- `PageTurn.dominance` ist 1 statt 2: Der Zug muss überwiegend waagerecht verlaufen. Der Pfeil am Rand zeigt wie bisher vor dem Loslassen, was geschieht.

**Beleg am Gerät nachholen.** Bei eingeschaltetem Abgleichprotokoll schreibt der Handballenschutz weiter jede verworfene Berührung mit Grund und Auflagefläche mit, neu auch jede Berührung, deren Auflagefläche in einer gewollten Geste gewachsen ist (`art` = „beruehrung“, `ergebnis` = „belassen“, einmal je Berührung). Daran lässt sich nach der Abnahme ablesen, wie groß Daumen und Finger beim Zoomen und Blättern tatsächlich aufliegen.

### Tests

- Kern, `TouchGestureTests` (7 Tests): Zoomen mit wachsender Auflagefläche in beiden Stufen; später zweiter Finger; einzelner Finger mit und ohne Weg; der Schutz aus SW-62 bleibt; neu vergebene Kennungen von Finger und Stift; Leeren; „seit wann“. `PageTurnTests` um den Bogen und den Rand im Bild ergänzt.
- App, `HandGestureTests` (9 Tests): Zoom bleibt (Blatt und Whiteboard); Hand neben dem Blatt; Hand, die an ihrem Ort wächst, gegen Finger im Zug; Rand im Bild; Leeren bei Seitenwechsel, im Hintergrund und ohne Fenster; Kennungen; Protokolleintrag „belassen“; **50 Runden** vor- und zurückblättern im Wechsel mit Zoomen, Stift, aufgelegter Hand, ausbleibendem Abheben, stehen gebliebenem Stift und Wechsel in den Hintergrund, mit immer denselben Kennungen.
- Oberfläche, `testZoomAndPageTurnInTurns`: sechs Runden mit echten Gesten – aufziehen, zuziehen (der Zoom bleibt jeweils stehen), zurück- und vorblättern im Bogen; auf iPad und iPhone.
- Zusatzläufe auf einem 11-Zoll-iPad im Vollbild, quer und hoch, mit den Oberflächentests zu Blättern, Zoomen, Aufträgen mit dem Finger, Lupe, Handballenschutz, PDF-Dokument und Whiteboard (`testPageTurnWithFinger`, `testZoomAndPageTurnInTurns`, `testSignWinsOverDrawing`, `testAssignmentWithFinger`, `testLensByTap`, `testPalmProtectionSetting`, `testPDFDocument`, `testBoard`): quer alle acht bestanden. Hoch bestanden sechs sofort; zwei scheiterten aus Gründen, die nicht in der App liegen, und bestehen nach Anpassung des Tests:
  - `testZoomAndPageTurnInTurns`: Das Testwerkzeug setzt die Finger zum Zusammenziehen an die Enden der kürzeren Seite der Fläche. Im Hochformat des iPads sind das die Bildschirmränder, und die Geste kommt nicht an – genauso mit dem Stand `v0.6` (Gegenprobe mit `testResumeBoard` im Hochformat). Der Test zieht dort nur auf und blättert vom Rand des vergrößerten Blatts aus; das Zusammenziehen im Hochformat des iPads steht in der Prüfliste für echte Geräte.
  - `testBoard`: Der Tipp auf „Schließen“ des Teilen-Blatts kam an, bevor das Blatt stand (siehe Schritt 2, Tests).

## Schritt 2 – Unlesbare Handschrift bleibt erhalten (SW-74)

Befunde aus dem Review: `M10-50eb0120`, `M10-0a9f134a`, `M10-566d2766`, `M10-113ce2b9`, `M10-efa294e4`, `M10-58a7fa69`.

### Ursache, mit Tests belegt

An vier Stellen stand dasselbe Muster: Ließ sich abgelegte Handschrift nicht lesen, galt sie als leer. Die Fläche zeigte nichts, und das nächste Speichern schrieb den leeren oder den eigenen Stand über die Datei. Vor der Änderung schlugen vier Tests an, je einer für Seite, Kachel, Notizzettel und Knoten: unlesbare Bytes ablegen, öffnen, schreiben, schließen – die Datei war danach überschrieben. Bei der Kachel kam hinzu, dass sie aus dem Verzeichnis der Fläche verschwand (der bisherige Test `missingSummary` schrieb das sogar fest).

Wann ist eine Datei „nicht lesbar“? PencilKit meldet für abgeschnittene Dateien und für die meisten fremden Bytes einen Fehler. Eine Probe zeigte aber: Manche Bytes liest PencilKit **ohne Fehler als leere Zeichnung** – etwa eine Datei, die nur aus Nullen besteht, oder einzelne kurze Texte. Solche Dateien entstehen, wenn ein Anbieter Platz belegt, bevor der Inhalt da ist. Deshalb gilt eine Zeichnung ohne Striche nur dann als gelesen, wenn die Daten mit der Kennung beginnen, mit der jede von PencilKit geschriebene Zeichnung beginnt (`InkHold.drawing`). Alle Zeichnungsdateien der echten Ablage (nur gelesen) beginnen so; ein Test hält fest, dass das für die leere und die geleerte Zeichnung gilt, und fällt auf, falls ein künftiges System anders schreibt. Auch eine Datei mit 0 Byte gilt als nicht lesbar: Eine leere Zeichnung schreibt Schreibwerk als Zeichnung, nicht als leere Datei.

### Lösung

**Dritter Zustand je Einheit.** Neben „nicht geladen“ und „leer“ gibt es „nicht lesbar“ für die Seite (`NoteEditorModel.isDrawingUnreadable`), die Kachel (`TileState.isUnreadable`), den Notizzettel (`Slip.isInkUnreadable`) und den Knoten (`MindModel.unreadableInks`). Für eine solche Einheit gilt:

- Sie wird **nie geschrieben, nie entfernt und nie zusammengeführt**. Das prüft jede Stelle, die schreibt – auch die, an der erst beim Speichern auffällt, dass dort inzwischen ein fremder Stand liegt (Zusammenführen der Seite, der Kachel, des Zettels; beim Knoten ein Blick auf den abgelegten Stand vor jedem Schreiben).
- Sie ist **nur ansehbar**. Auf einer nicht lesbaren Seite ruhen Stift, Radierer und Auswahllinie, die Lupenleiste ist ausgeblendet. Ein nicht lesbarer Zettel bekommt die Schreibfläche nicht. Das Schreibfeld eines Knotens öffnet nicht.
- **Alles Übrige bleibt bearbeitbar:** Textfelder, Bilder, Formen, Aufträge, andere Seiten, Lage und Farbe des Zettels, Text und Farbe des Knotens.
- **Löschen wird verweigert**, wo es die Handschrift mitnähme: Zettel, Knoten, Ast mit einem solchen Knoten und jeder Schritt der Rückgängig-Folge, der dasselbe täte – mit einer Meldung, die den Grund nennt.
- Der Nutzer erfährt es **einmal je Dokument** als Meldung; dauerhaft zeigt die Seite einen Hinweis am Blatt, der Zettel ein Zeichen (für Bedienungshilfen als Wert genannt).
- Das **Abgleichprotokoll** bekommt je Einheit einen Eintrag „nicht lesbar“ mit der Datei und der Zahl der zurückgehaltenen eigenen Striche.
- **Wird die Datei später lesbar**, erscheint sie beim nächsten Abgleich ohne weiteres Zutun; die Sperre fällt. Wird sie entfernt, gilt die Einheit als leer.

**Eigene ungespeicherte Handschrift, wenn nur der fremde Stand nicht lesbar ist.** Sie darf nicht über den fremden Stand geschrieben werden und nicht verloren gehen. Das Gerät **hält sie zurück**: Die eigenen Striche – alles, was über den zuletzt bekannten gemeinsamen Stand hinausgeht – liegen außerhalb der Ablage auf dem Gerät (`HeldInk` im Kern, Ordner `Zurueckgehalten` neben dem Vermerk entfernter Striche; Einheiten heißen wie dort). Die Einheit zeigt dann nur diese Striche. Sobald der Stand der Ablage wieder lesbar ist, kommen sie strichweise dazu, werden geschrieben, und erst danach gibt das Gerät sie frei. Das übersteht einen Neustart.

Auf dem **Whiteboard** lässt sich eine einzelne Kachel nicht sperren, weil die Fläche eine einzige Zeichenfläche ist. Ein Strich, der in einer nicht lesbaren Kachel beginnt, bleibt deshalb sichtbar und wird wie oben zurückgehalten.

**Export und Vorschau lassen nichts stillschweigend weg.** Der Export als PDF entsteht weiterhin mit allem, was lesbar ist; vorher erscheint die Meldung „Im PDF fehlt Handschrift, die auf diesem Gerät nicht gelesen werden kann.“, erst nach ihrem Schließen das Teilen-Blatt. Vorschaubilder einer Einheit mit nicht lesbarer Handschrift werden nicht neu gezeichnet – das vorhandene Bild bleibt –, und das Abgleichprotokoll bekommt einen Eintrag „nicht gezeichnet“.

**Mindmap lesen.** Lässt sich der Ordner der Knoten nicht auflisten, wird der Fehler weitergegeben, statt die Mindmap mit dem Thema allein zu öffnen. Eine einzelne Handschrift- oder Bilddatei, die sich nicht lesen lässt, bekommt einen Protokolleintrag; die Handschrift gilt dann als nicht lesbar, nicht als fehlend.

**Format.** Keine neue Datei in der Ablage, Formatversion weiter 1. Das Zurückgehaltene liegt je Gerät außerhalb der Ablage und wird mit dem endgültig gelöschten Dokument vergessen.

### Tests

- Kern, `HeldInkTests` (4 Tests): zurückhalten, ersetzen, nach einem Neustart lesen, freigeben; Einheiten; Fehler beim Anlegen; Vergessen mit dem Dokument.
- App, `UnreadableInkTests` (16 Tests): was als lesbar gilt (Nullen, fremde Bytes, halbe Datei, 0 Byte); je Art der Fläche unlesbare Bytes ablegen, öffnen, schreiben, schließen – **Datei Byte für Byte unverändert**; Meldung einmal je Dokument; zurückgehaltene Striche nach dem Neustart; wieder lesbar (auch: entfernt); fremder nicht lesbarer Stand beim Speichern und beim Abgleich, auch mitten im Schreiben; Löschen verweigert; PDF mit Meldung; kein Vorschaubild; Protokolleinträge mit eingeschaltetem Abgleichprotokoll; Lesen der Mindmap.
- Angepasst: `missingSummary` (`BoardModelTests`) erwartet, dass die Kachel bleibt; `guardedSave` (`NoteSyncModelTests`) erwartet die gesperrte Seite statt eines stillen Abbruchs.
- `tilePending` (`BoardLoadingTests`) wartet das laufende Schreiben ab, bevor er die Datei liest. Der Test scheiterte gelegentlich; untersucht in 40 Runden: In drei davon sah er in die Datei, während das Zusammengeführte noch geschrieben wurde – nach Abschluss des Speicherns standen in allen 40 Runden beide Striche da. Verloren ging nichts; die Kachel gilt, wie schon in 0.6, während des Schreibens als geschrieben, und das Schreiben dauert seit diesem Schritt etwas länger.
- Oberfläche, `testUnreadableInk`: Meldung beim Öffnen, Hinweis am Blatt, der Finger schreibt nicht, Datei unverändert, Export mit Meldung vor dem Teilen-Blatt, wieder lesbar ohne Zutun; auf iPad und iPhone.
- Oberflächentests schließen das Teilen-Blatt über einen gemeinsamen Helfer (`closeShareSheet`): Getippt wird erst, wenn das Blatt an seinem Platz steht. Auf dem 11-Zoll-iPad nahm das System einen Tipp während des Einfahrens nicht an – gesehen in `testUnreadableInk` und, im Zusatzlauf zu Schritt 1 im Hochformat, in `testBoard`. Das Blatt gehört dem System; an der App ändert das nichts.

### Grenzen

- Erkannt wird, was PencilKit als Fehler meldet, und zusätzlich der Fall „leer ohne Kennung“. Eine Datei, in der einzelne Bytes verändert sind, liest PencilKit meist ohne Fehler, gelegentlich mit weniger Strichen; das lässt sich ohne Prüfsumme in der Ablage nicht erkennen. Eine Prüfsumme wäre eine neue Datei der Ablage und ist nicht Teil von 0.6.1.
- Zurückgehaltene Striche liegen nur auf diesem Gerät. Bleibt die Datei dauerhaft nicht lesbar, erscheinen sie auf keinem anderen Gerät und in keinem Export.
- Wird ein Zettel, eine Seite oder ein Knoten mit zurückgehaltenen Strichen auf einem anderen Gerät gelöscht, bleibt das Zurückgehaltene auf dem Gerät liegen, bis das Dokument endgültig gelöscht ist.
- Die Texterkennung behandelt eine nicht lesbare Kachel weiter wie eine Kachel ohne Schrift; das gehört zu Schritt 5.

## Schritt 3 – Namen von Anhängen und Grenze der Ablage (SW-75)

Eine Härtung der Ablage. Ein Fehlerbild aus dem Gebrauch gibt es nicht; die Befunde stammen aus dem Code-Review.

### Ursache, mit Tests belegt

Namen von Anhängen stehen als Text in `seite.json` und in den Elementen einer Fläche. Aus diesem Text entstanden Dateipfade, ohne dass geprüft wurde, ob er ein Dateiname im Anhangsordner ist – beim Lesen eines Bilds, beim Anfügen einer Notiz an ein Notizbuch, beim Herauslösen einer Seite und beim Zurücknehmen. Der Dateizugriff der Ablage kannte außerdem keine Grenze: Er führte jeden Pfad aus, den er bekam. Die Ablage liegt in einem Ordner, den auch andere Programme und Geräte beschreiben; ihr Inhalt ist deshalb als Eingabe zu behandeln, nicht als eigener Zustand.

Belegt ist das mit den Tests der neuen Suite `AttachmentNameTests`, die vor der Änderung gegen den unveränderten Kern liefen: Lesen, Anfügen, Zurücknehmen und Herauslösen nahmen einen Namen an, der kein einfacher Dateiname ist, und der Dateizugriff las, schrieb und entfernte außerhalb des Ablageordners. Die erste Fassung der Tests war zu schwach – ohne vorhandenen Anhangsordner scheiterte der Zugriff aus einem anderen Grund, und der Test sah „abgewiesen“; erst mit dem Ordner, wie ihn jede Notiz mit Bild hat, zeigte sich der Befund.

### Lösung

**Zwei Sicherungen, unabhängig voneinander.**

1. **Geprüfter Name (`AttachmentName` im Kern).** `StoragePaths.attachment` und `StoragePaths.boardAttachment` nehmen keinen Text mehr an, sondern nur diesen Typ. Zulässig ist jeder einfache Dateiname: eine einzelne Pfadkomponente, nicht leer, nicht `.` oder `..`, ohne Schrägstrich, ohne führenden Punkt. Die strengere Form `<UUID>.<Endung>` wird nicht verlangt – ein vorhandener Anhang mit gewöhnlichem Namen bleibt sichtbar. Wer aus gespeichertem Text einen Pfad braucht, muss prüfen (`AttachmentName(checking:)`, sonst `StorageError.invalid`); der Übersetzer erzwingt das.
2. **Grenze der Ablage (`FileAccess`).** Der Dateizugriff einer Ablage führt nichts außerhalb ihres Ordners aus: auflisten, Eintrag, lesen, holen, schreiben, Ordner anlegen, Zeitpunkt setzen, entfernen, kopieren (Quelle und Ziel). `exists` und `stamp` sehen außerhalb nichts. Verglichen werden rechnerisch bereinigte Pfade – das kostet je Aufruf keinen Dateizugriff. Die Schreibweisen des Ablageordners werden einmal beim Anlegen des Zugriffs bestimmt: wie angegeben und mit aufgelösten Verweisen, dazu die zweite Schreibweise des Systems für die Ordner, die es selbst unter `/private` führt; so gelten `/var/…` und `/private/var/…` als derselbe Ort, und Ordner von Cloud-Anbietern arbeiten wie bisher. Ein Zugriff ohne Wurzel (eigene Vorlagen, Abgleichprüfung) hat keine Grenze; jede Ablage hat eine.

**Zwei benannte Wege über die Grenze.** Eine gewählte Datei, eine Datei auf dem Gerät oder ein Eintrag einer anderen Ablage kommt nur über `FileAccess.importFile(from:to:)` herein (Bild oder PDF einfügen, PDF-Dokument anlegen, Ablage in einen neuen Ordner kopieren – dort prüft jede der beiden Ablagen ihre eigene Seite). Hinaus geht nur `fetch(_:to:)`, das eine Datei der Ablage auf das Gerät holt.

**Verhalten.**

- Ein Bild, dessen Name kein einfacher Dateiname ist, erscheint wie ein fehlendes Bild – ohne Fehlermeldung, auf Blatt, Whiteboard, Vorschaubild und im PDF. Das Element und `seite.json` bleiben, wie sie sind; nichts wird umgeschrieben oder entfernt.
- Anfügen einer Notiz an ein Notizbuch und Herauslösen einer Seite brechen mit einer Meldung ab, bevor etwas geschrieben ist, wenn eine Seite einen unzulässigen Namen nennt.
- Kopierte Anhänge bekommen immer einen neu erzeugten Namen (`<UUID>.<Endung>`); der Name im Ziel hängt nie von gespeichertem Text ab. Bisher blieb der Name erhalten, solange er im Ziel frei war. Die Endung wird nur übernommen, wenn sie kurz ist und aus Buchstaben und Ziffern besteht – auch bei neu eingefügten Bildern und Dateien.
- „Rückgängig“ nach dem Anfügen entfernt nur Anhänge, die der Vorgang selbst angelegt hat: Der Vermerk nennt ausschließlich die erzeugten Namen, und was kein einfacher Dateiname ist, wird übergangen.
- Aufräumen unbenutzter Anhänge beim Schließen arbeitet mit den Namen aus dem Ordner selbst und bleibt im Anhangsordner.

**Format.** Unverändert; keine neue Datei, Formatversion weiter 1.

### Tests

- Kern, `AttachmentNameTests` (für Notiz und Whiteboard): Lesen, Anfügen, Zurücknehmen und Herauslösen mit Namen, die keine einfachen Dateinamen sind – erwartet `StorageError.invalid` und eine **unveränderte Ablage** (Vergleich aller Dateien vorher und nachher, einschließlich eines Ordners neben der Ablage); gewöhnliche, nicht von Schreibwerk erzeugte Namen bleiben lesbar und werden beim Aufräumen nicht entfernt; kopierte Anhänge tragen erzeugte Namen, auch wenn es im Ziel einen gleichnamigen gibt; neue Anhänge mit ungewöhnlicher Endung; die Grenze für jede Zugriffsart auf mehreren Schreibweisen desselben Orts; Ablage hinter einem symbolischen Verweis; Kopieren von einer Ablage in eine andere.
- App, `AttachmentBoundaryTests`: Editor und Whiteboard zeigen ein Bild mit gewöhnlichem Namen und behandeln eines mit unzulässigem Namen wie ein fehlendes – Element, Seite und Dateien bleiben unverändert, auch nach Bearbeiten, Vorschau, PDF und Schließen. `PDFReaderTests` für den PDF-Hintergrund.
- Angepasst: `NoteAppendTests` erwartet erzeugte Namen für alle kopierten Anhänge.

### Grenzen

- Die Grenze vergleicht Pfade und verfolgt keine Verweise im Dateisystem je Zugriff (das wären zusätzliche Dateizugriffe). Ein symbolischer Verweis, den jemand *in* den Ablageordner legt, wird nicht erkannt. Dateianbieter gleichen symbolische Verweise in der Regel nicht ab; der Fall setzt Zugriff auf das Gerät selbst voraus.
- Ein Ablageordner, der selbst ein symbolischer Verweis ist, ließ sich schon bisher nicht auffrischen; das ist unverändert. Die Ordnerwahl der Dateien-App liefert keinen solchen Ordner.
- Eine PDF-Datei, deren Seiten den Hintergrund bilden („PDF als Seiten“), trägt nach dem Anfügen oder Herauslösen im Ziel einen neuen Namen und wird dort beim ersten Öffnen erneut auf das Gerät geholt. In der Ablage ändert sich am Platzbedarf nichts: Kopiert wurde die Datei schon bisher.

## Schritt 4 – Ordnerwechsel und „Rückgängig“ (SW-76, SW-77)

### Ursache, mit Tests belegt

**Ordnerwechsel (SW-76).** `AppModel.useFolder` merkte den neuen Ordner (das Lesezeichen in den Einstellungen des Geräts) als Erstes und kopierte danach. Scheiterte das Kopieren – oder wurde der Ordner abgelehnt, weil er aus einer neueren Version stammt –, zeigte die Meldung den Fehler, die App arbeitete im bisherigen Ordner weiter, und der nächste Start öffnete den neuen Ordner ohne die Notizen. Belegt mit `switchToNewerFolder` und `switchFails` (`AppModelTests`) gegen den unveränderten Stand.

Beim Belegen fiel ein zweiter Fehler auf, den der Befund nicht nennt: Ein Eintrag (der Ordner einer Notiz), dessen Kopie mittendrin abbrach, blieb halb im Ziel liegen. Der erneute Versuch hielt ihn für vorhanden und übersprang ihn; im neuen Ordner fehlten dann Seiten, ohne dass etwas darauf hinwies. Belegt mit `copyLibraryInterrupted` (Kern) gegen den unveränderten Stand: Lässt sich eine Datei im Ordner einer Notiz nicht lesen, bricht das Kopieren mitten im Eintrag ab, der Ordner der Notiz liegt halb im Ziel, der zweite Versuch kopiert nichts mehr, und die Handschrift der Seite fehlt. Ein Ziel, das gar nichts annimmt, hinterließ dagegen auch vorher nichts Halbes; dieser Teil des Tests hält nur fest, dass es so bleibt.

**„Rückgängig“ (SW-77).** Alle drei Hinweise – „Zu … hinzugefügt“, „Als eigene Notiz gespeichert“, „Der Notizzettel liegt jetzt auf Seite …“ – wurden ausgeblendet, bevor der Versuch begann. Scheiterte er, etwa weil etwas noch nicht geladen war, erschien die Meldung, aber „Rückgängig“ war fort. Belegt je Hinweis mit einem Test `undoFailure` (`AppendTests`, `ExtractTests`) und `undoMoveFailure` (`SlipTests`).

### Lösung

**Ordnerwechsel.** Die Reihenfolge ist jetzt: Zugriff auf den gewählten Ordner öffnen – Lesezeichen anlegen, aber nicht merken – Notizen kopieren – Lesezeichen merken – Ordner öffnen. Scheitert etwas davor, gibt die App den eben geöffneten Zugriff wieder ab; der bisherige Ordner bleibt in Kraft, auch nach einem Neustart. Die Meldung sagt das, nennt den Grund und dass ein erneuter Versuch das Kopieren fortsetzt. Eine zweite Ordnerwahl beginnt nicht, solange die erste läuft.

**Ganz oder gar nicht je Eintrag.** Beim Ordnerwechsel wird jeder Eintrag (ein Ordner der Bibliothek, eine Notiz, eine Fläche, ein PDF-Dokument) zuerst in einen Zwischenordner des Systems kopiert – auf demselben Datenträger, außerhalb der Ablage – und von dort an sein Ziel verschoben (`DiskBackend.copyWhole`, `FileAccess.importFile(…, whole: true)`). Bricht das Kopieren ab, auch weil die App beendet wird, steht im Ziel nichts Halbes. Stellt das System keinen Zwischenordner bereit oder gelingt das Verschieben nicht, wird wie bisher unmittelbar kopiert; scheitert das, wird der unfertige Rest dieses einen Eintrags wieder entfernt. Was vollständig angekommen ist, bleibt liegen: Das halb gefüllte Ziel wird nicht gelöscht, und der erneute Versuch kopiert nur, was fehlt.

**„Rückgängig“.** Der Hinweis verschwindet erst, wenn das Zurücknehmen gelungen ist. Solange der Versuch läuft, verschwindet er auch nicht von selbst, und ein weiterer Tipp löst nichts aus. Scheitert der Versuch, erscheint die Meldung, und der Hinweis bleibt für die übliche Zeit stehen. Das gilt für alle drei Hinweise gleich.

### Tests

- Kern: `copyLibraryInterrupted` (Abbruch vor dem Eintrag und mitten im Eintrag: nichts Halbes im Ziel, der zweite Versuch ergänzt genau das Fehlende) und `copyWhole` (über den Zwischenordner, ohne ihn, vorhandenes Ziel, fehlende Quelle, Ziel ohne Schreibrecht – jeweils: nichts bleibt liegen; Nachbildung eines Anbieters).
- App: `switchFails` – gescheitertes Kopieren, bisheriger Ordner bleibt (auch nach Neustart), Meldung, halb gefülltes Ziel bleibt, erneuter Versuch ohne Doppeltes, zwei Wahlen zugleich; `switchToNewerFolder` – abgelehnter Ordner wird nicht gemerkt. `undoFailure` und `undoMoveFailure` – Hinweis bleibt nach Fehlschlag, erneuter Versuch gelingt, Hinweis hält über seine Zeit, solange der Versuch läuft, zweiter Tipp während des Versuchs wartet nicht und ändert nichts.
- Angepasst: `noticeAndFailure` (`ExtractTests`) und `errors` (`AppendTests`) erwarten, dass der Hinweis nach einem Fehlschlag stehen bleibt.

### Grenzen

- Der Zwischenordner ist im Simulator belegt, nicht beim echten Cloud-Anbieter. Trägt er dort nicht, greift der bisherige Weg; ein Abbruch durch das Beenden der App mitten in einem Eintrag kann dann weiter einen halben Eintrag hinterlassen. Der Ordnerwechsel steht in der Prüfliste.
- Der Übungsstand von „Zeichnen lernen“ (`Zeichnen/`) und das Abgleichprotokoll werden beim Ordnerwechsel wie bisher nicht mitgenommen.

## Entscheidungen zur Bestätigung

Was der Auftrag offenließ, ist nach der Entscheidungsregel (Stabilität, Funktionalität, Bedienbarkeit) entschieden. Je Eintrag: gewählter Weg – verworfene Alternative – Grund.

### Schritt 1

1. **Zwei Finger gelten von Beginn an als Geste, wenn der zweite innerhalb von 0,5 Sekunden aufsetzt; sonst ab 10 Punkt Bewegung. Nicht, solange eine verworfene Berührung liegt.** – Verworfen: jede zweite Berührung sofort als Geste werten. – Eine Hand, die sich neben einem schon liegenden Handballen aufstützt, wäre sonst eine Zoomgeste.
2. **Ein einzelner Finger gilt nach 20 Punkt Weg als gewollt.** – Verworfen: Schwelle der Auflagefläche nur anheben (Entscheidung 9 des Auftrags schließt das aus). – Eine aufgelegte Hand wächst an ihrem Ort, ein Finger im Zug wandert.
3. **Blättern: überwiegend waagerecht genügt (`PageTurn.dominance` 1 statt 2); der Rand gilt als erreicht, solange er im Bild liegt.** – Verworfen: Winkel beibehalten und nur die Randlage lockern. – Ein Daumen zieht im Bogen; der Pfeil am Rand zeigt weiterhin vor dem Loslassen, was geschieht.
4. **Am linken Bildschirmrand des iPads bleibt der Zug „Zurück“ der Navigation.** – Verworfen: Zurück-Geste des Systems dort abschalten. – Der Zug vom Bildschirmrand ist die gewohnte Geste des Systems; geblättert wird ab etwa 20 Punkt Abstand vom Rand.
5. **Kein Abgleich der Berührungen mit `event.allTouches`.** – Verworfen: bei jedem Ereignis alle liegenden Berührungen neu einlesen. – Hängende Zustände sind über Zeitpunkt des Aufsetzens und das Leeren beim Seitenwechsel behoben; ein zweiter Weg hätte neue Fehlerquellen gebracht.
6. **Protokolleintrag „belassen“ für Berührungen, deren Auflagefläche in einer gewollten Geste gewachsen ist.** – Verworfen: nichts mitschreiben. – Nur so lässt sich am Gerät nachmessen, was der Simulator nicht zeigt.
7. **Zurückgenommen wird nur an eine Stelle, die zur abgewiesenen Berührung gehört.** – Verworfen: immer an die zuletzt gemerkte Stelle. – Genau das ließ den Zoom zurückspringen.

### Schritt 2

8. **Eigene ungespeicherte Striche hält das Gerät außerhalb der Ablage zurück, bis die Einheit wieder lesbar ist.** – Verworfen: unter eigenem Namen in der Ablage sichern (neue Datei der Ablage; Entscheidung 7 des Auftrags); nur im Speicher halten (Verlust beim Schließen). – Kein Datenverlust, Format unverändert.
9. **Eine nicht lesbare Einheit zeigt nur die zurückgehaltenen eigenen Striche – auch wenn sie erst im Lauf der Sitzung unlesbar wird.** – Verworfen: den zuletzt gelesenen Stand weiter zeigen. – Was gezeigt wird, soll dem entsprechen, was sicher ist; ein veralteter Stand sähe aus wie der Inhalt der Datei.
10. **Seite, Zettel und Knoten sind für den Stift gesperrt; alles Übrige bleibt bearbeitbar.** – Verworfen: das ganze Dokument nur ansehbar. – Der Auftrag verlangt, dass alles Übrige bearbeitbar bleibt.
11. **Whiteboard: Was in einer nicht lesbaren Kachel geschrieben wird, bleibt sichtbar und wird zurückgehalten.** – Verworfen: den Strich verwerfen; die ganze Fläche sperren. – Eine Kachel lässt sich auf der einen Zeichenfläche nicht einzeln sperren; verworfene Striche wären Datenverlust.
12. **Löschen von Zettel, Knoten oder Ast mit nicht lesbarer Handschrift wird mit Meldung verweigert – auch über „Rückgängig“ und „Wiederholen“.** – Verworfen: löschen lassen. – „Nie entfernt“ gilt auch für den Nutzer, der nicht sehen kann, was er löscht.
13. **Eine Zeichnungsdatei mit 0 Byte und eine Datei, die PencilKit ohne Fehler als leer liest, aber nicht mit seiner Kennung beginnt, gelten als nicht lesbar.** – Verworfen: nur den Fehler von PencilKit werten. – Sonst würde eine Datei aus Nullen als leere Seite überschrieben.
14. **Neben der einmaligen Meldung zeigt die Seite einen bleibenden Hinweis, der Zettel ein Zeichen.** – Verworfen: nur die Meldung. – Sonst ist nach dem Schließen der Meldung nicht erkennbar, warum der Stift nicht schreibt.
15. **Der Export als PDF entsteht trotzdem; die Meldung kommt vor dem Teilen-Blatt.** – Verworfen: Export verweigern. – Der lesbare Teil bleibt nutzbar, und nichts fehlt stillschweigend.
16. **Vorschaubilder nicht lesbarer Einheiten werden nicht neu gezeichnet; das vorhandene Bild bleibt.** – Verworfen: Vorschau ohne die Handschrift zeichnen. – Die Vorschau zeigte sonst eine leere Seite.
17. **Zurückgehaltenes verfällt nicht; es verschwindet mit dem endgültig gelöschten Dokument.** – Verworfen: Verfall nach 90 Tagen wie beim Vermerk entfernter Striche. – Es ist Handschrift des Nutzers, kein Vermerk.
18. **Vor jedem Schreiben der Handschrift eines Knotens wird der abgelegte Stand gelesen.** – Verworfen: ohne Blick überschreiben wie bisher. – Ein Lesezugriff mehr je geänderter Handschrift; nur so bleibt ein fremder nicht lesbarer Stand erhalten.
19. **Lässt sich der Ordner der Knoten nicht auflisten, öffnet die Mindmap nicht mit dem Thema allein.** – Verworfen: leer öffnen. – Das nächste Speichern hätte sonst einen Baum ohne Knoten geschrieben.

### Schritt 3

20. **Ein unzulässiger Name lässt Anfügen und Herauslösen mit Meldung scheitern, bevor etwas geschrieben ist.** – Verworfen: die Seite ohne das Bild kopieren. – Ein still fehlendes Bild in der Kopie fiele erst auf, wenn die Quelle im Papierkorb liegt.
21. **`seite.json` und die Elemente bleiben beim Lesen unangetastet; der Name wird erst geprüft, wo ein Pfad entsteht.** – Verworfen: unzulässige Namen schon beim Lesen der Seite verwerfen. – Sonst schriebe das nächste Speichern die Seite ohne den Verweis; der Auftrag verlangt, dass Gespeichertes unverändert bleibt.
22. **Auch die Dateiendung eines neuen oder kopierten Anhangs wird nur übernommen, wenn sie schlicht ist (höchstens acht Buchstaben und Ziffern).** – Verworfen: Endung der Quelle unverändert anhängen. – Die Endung ist ebenfalls fremder Text; ohne Endung bleibt der Anhang lesbar, weil der Inhalt entscheidet.
23. **Die Grenze gilt auch für `exists`, `stamp` und die Abfrage der Stände – dort ohne Fehler, als „nicht vorhanden“.** – Verworfen: nur Lesen, Schreiben, Kopieren und Entfernen prüfen. – Auch die Frage, ob es eine Datei außerhalb gibt, geht die Ablage nichts an.
24. **Für das Kopieren der Ablage in einen neuen Ordner prüft jede Ablage ihre Seite; es gibt keinen Zugriff, der zwei Ordner zugleich umfasst.** – Verworfen: für den Ordnerwechsel einen Zugriff ohne Grenze verwenden. – Die Ausnahme wäre genau der Weg, den die Grenze schließen soll.
25. **Der Backslash ist in Namen zulässig.** – Verworfen: wie den Schrägstrich abweisen. – Auf Apple-Geräten ist er ein gewöhnliches Zeichen eines Dateinamens und trennt keine Pfade; der Auftrag nennt die Regeln abschließend.

### Schritt 4

26. **Beim Ordnerwechsel wird jeder Eintrag ganz oder gar nicht kopiert, über einen Zwischenordner des Systems außerhalb der Ablage.** – Verworfen: halbe Einträge beim erneuten Versuch erkennen und ergänzen (von einem bewusst abweichenden Stand im Ziel nicht zu unterscheiden; ergänzt würden auch Dateien, die dort gelöscht wurden); einen Vermerk unfertiger Kopien in den Zielordner legen (neue Datei der Ablage). – Nur so stimmt „ein neuer Versuch setzt darauf auf“ auch nach einem Abbruch mitten in einer Notiz.
27. **Der Weg „ganz oder gar nicht“ gilt nur für den Ordnerwechsel.** – Verworfen: für jedes Kopieren (Duplizieren, Anfügen, Herauslösen). – Diese Abläufe sind abgenommen und haben ihr eigenes Zurücknehmen; der Auftrag verlangt dort nichts.
28. **Nach gescheitertem „Rückgängig“ bleibt der Hinweis für die übliche Zeit stehen, auch wenn der Fehler bleibend ist (etwa: die neue Notiz wurde woanders gelöscht).** – Verworfen: nach Art des Fehlers unterscheiden. – Ob ein Fehler vorübergeht, lässt sich nicht verlässlich sagen; der Hinweis verschwindet ohnehin von selbst.
29. **Die Meldung nach gescheitertem Ordnerwechsel nennt den Grund und sagt, dass der bisherige Ordner bleibt und ein erneuter Versuch fortsetzt.** – Verworfen: nur der Fehlertext wie bisher. – Der Auftrag verlangt, dass die Meldung es sagt.
30. **Eine zweite Ordnerwahl während eines laufenden Wechsels wird übergangen.** – Verworfen: nacheinander ausführen. – Zwei Kopiervorgänge in verschiedene Ziele ließen offen, welcher Ordner am Ende gilt.

### Aus dem Auftrag (Abschnitt 10)

Nr. 1 bis 5 des Auftrags sind abgestimmt. Nr. 6 bis 10 hat der Auftrag ergänzt; sie gelten, solange niemand widerspricht:

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| A6 | Alle Befunde der Regel M10, nicht nur die zur Handschrift | Auswahl | gleiche Ursache, gleiche Tests |
| A7 | Nicht Lesbares nur ansehbar | Sicherungskopie anlegen und weiterschreiben | keine neue Datei der Ablage, kein Datenverlust |
| A8 | Eine Marke `v0.6.1`, ein Commit je Schritt | Marken je Schritt | Nachtrag, kein eigener Funktionsumfang |
| A9 | Handballenschutz verfeinern | Schwellen nur anheben oder Schutz abschalten | SW-62 ist abgenommen und bleibt |
| A10 | Übertragen erst nach Schritt 3 | sofort | das Repository ist öffentlich |

