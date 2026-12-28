# Schreibwerk v0.6.1 – Entwicklungsdokumentation

Stand: 28.12.2026. Version 0.6.1 (Build 16, Marke `v0.6.1`) ist eine reine Stabilitätsversion nach `Documentation/Schreibwerk_v0.6.1_Auftrag.md`: zwei Fehler aus dem Test von 0.6 (SW-70, SW-71) und die Befunde aus dem Code-Review vom 25.12.2026 (SW-74 bis SW-82). Neue Funktionen gibt es nicht. Die Formatversion bleibt 1, es kommt keine Datei der Ablage hinzu. **Die Version ist am 28.12.2026 auf echten Geräten getestet und abgenommen**; Ergebnis und Auffälligkeiten stehen im Abschnitt „Test auf echten Geräten (28.12.2026)“.

Das Dokument endet mit dem Test auf echten Geräten, der Tabelle der Review-Befunde, den Entscheidungen zur Bestätigung, den bekannten Grenzen und der Prüfliste für echte Geräte.

## Schritte

| Schritt | Inhalt | Stand |
|---|---|---|
| 1 | Zoomen und Blättern mit dem Finger (SW-71, SW-70) | fertig |
| 2 | Unlesbare Handschrift bleibt erhalten (SW-74) | fertig |
| 3 | Namen von Anhängen und Grenze der Ablage (SW-75) | fertig |
| 4 | Ordnerwechsel und „Rückgängig“ (SW-76, SW-77) | fertig |
| 5 | Fehler nicht mehr verschlucken (SW-78) | fertig |
| 6 | Aufräumen, große PDF-Seiten, Hinweis zur Sperre (SW-79, SW-80, SW-81) | fertig |
| 7 | Testschalter, Werkzeuge, Repository, Testlücken (SW-82) | fertig |
| 8 | Abschluss 0.6.1 | fertig |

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

## Schritt 5 – Fehler nicht mehr verschlucken (SW-78)

Der Schritt behebt die 25 Befunde der Regel M10, die nach Schritt 2 offen waren. Sie haben eine gemeinsame Ursache: Ein Fehler wurde mit `try?` oder einem leeren `catch` zu „nichts“ gemacht – und „nichts“ war an der Stelle eine gültige Antwort („keine Aufträge“, „kein Text“, „kein Bild“). Der Aufrufer konnte das eine nicht vom anderen unterscheiden.

### Drei Grundsätze

1. **„Noch nicht geladen“ ist nie „leer“.** Wer aus der Ablage liest, gibt `StorageError.notLoaded` weiter. Der Aufrufer zeigt den bisherigen Stand oder „Wird geladen …“ und versucht es erneut.
2. **Vom Nutzer Ausgelöstes meldet sein Scheitern** – in der Meldung der Ansicht, in der er es ausgelöst hat.
3. **Hintergrundarbeit hält ihr Scheitern im Abgleichprotokoll fest** (neue Art `fehler`, `SyncLog.failure`, `FileAccess.logFailure`) und meldet nichts am Bildschirm, was beim Schreiben stört. Sie versucht es beim nächsten Durchgang erneut.

Erneute Versuche folgen den vorhandenen Abständen: dem Abstand des erneuten Versuchs im Editor (2 Sekunden, wie bisher für Seite und Auftragsliste), dem der Seitenvorschau (3 Sekunden, höchstens 20 Versuche) und den Abständen der Abfrage (`PollPlan`). Eine neue regelmäßige Abfrage gibt es nicht; `PollPlan` und seine Tests sind unverändert.

### Die Befunde im Einzelnen

| Befund | Stelle | Vorher | Jetzt |
|---|---|---|---|
| `M10-804bc477` | Aufträge einer Seite lesen (Kern) | Ordner oder Datei noch nicht geladen: „keine Aufträge“ | `loadAssignments` wirft `notLoaded`; die Seite zeigt „Wird geladen …“, die gezeigten Aufträge bleiben stehen, die Auftragsliste nennt sich unvollständig |
| `M10-c82fc1b7` | Texte und Fundstellen der Notizzettel (Kern) | „kein Text“ | `slipTexts`, `slipMarks` werfen `notLoaded` |
| `M10-d6c913f2` | Texte der Knoten für die Suche (Kern) | „keine Knoten“ | `mindInkTexts`, `mindSearchTexts`, `mindMatches`, `loadMindInkText` werfen `notLoaded` |
| `M10-feebde43` | Texte und Fundstellen des Whiteboards (Kern) | Fläche fiel aus der Suche | `boardSearchTexts`, `boardSearchReadings`, `boardMarks` werfen `notLoaded`; die Fläche wartet beim Öffnen aus der Suche |
| `M10-8e060beb` | Seiten abgleichen beim Auflösen der Konfliktkopien | Fehler verworfen | Eintrag im Protokoll, die übrigen Notizen werden weiter abgeglichen |
| `M10-eb2dc5e2` | Zurücknehmen eines abgebrochenen Anfügens | Fehler verworfen | Eintrag im Protokoll; gemeldet wird der eigentliche Fehler |
| `M10-6d94b32e` | Zurücknehmen eines abgebrochenen Herauslösens | halber Ordner blieb unbemerkt liegen | Eintrag im Protokoll; das Gerät merkt sich die entstehende Notiz und räumt den Rest weg (`UnfinishedExtract`, `removeUnfinishedNote`) |
| `M10-6ddbc62b` | Testhilfe des Kerns | Schreibfehler der Testablage verworfen | `writeRaw` wirft; der Test scheitert an der Ursache |
| `M10-f4b8cfdf` | Bibliothek laden: Konfliktkopien auflösen | Fehler verworfen | Eintrag im Protokoll, das Laden geht weiter |
| `M10-2f523c3c` | Vorschaubild der Karten von Whiteboard, Mindmap und PDF | noch nicht geladen: leere Karte, bis sich das Dokument ändert | „Wird geladen …“ und erneuter Versuch im Abstand der Seitenvorschau (`CoverPreview`) |
| `M10-06679125` | Seitenleiste: Sichtbarkeit vergleichen | zwei gescheiterte Kodierungen galten als gleich | ohne Form gilt die Seitenleiste nicht als ausgeblendet |
| `M10-fe510e99` | Texterkennung | gescheiterte Erkennung und nicht lesbare Handschrift: leerer Text wurde abgelegt, die Einheit galt als erkannt | kein Text wird abgelegt, Eintrag im Protokoll, der nächste Durchlauf erkennt erneut |
| `M10-06aa0585` | Bilder einer übernommenen Seite nachladen | noch nicht geladenes Bild blieb unsichtbar | erneuter Versuch im Abstand des Editors |
| `M10-8b9b4cab`, `M10-8b9b4cab-2` | Abgleich der geöffneten Notiz | jeder Fehler verworfen | Lese- und Auflösefehler im Protokoll; Aufträge und Zettel, die noch nicht geladen sind, liest der nächste Durchgang erneut |
| `M10-1684776c` | Stände beim Öffnen der Notiz | ohne Begründung | bleibt so, begründet: Ohne Stände liest der erste Durchgang alles |
| `M10-1372f1c3` | Neue Seite: Papier der gezeigten Seite | jede Störung: Papier der Notiz | noch nicht geladen: warten; nicht lesbar: Papier der Notiz und Eintrag im Protokoll |
| `M10-313c7a45` | Blatt „Erkannter Text“ | noch nicht geladener Text wurde neu erkannt und überschrieben | steht als „noch nicht erkannt“ da; erkannt wird nur, wenn feststeht, dass kein Text abgelegt ist |
| `M10-df59f365` | Notizzettel neu lesen | endete stumm | noch nicht geladen: der nächste Durchgang liest erneut; anderer Fehler: Eintrag im Protokoll |
| `M10-a6c4bc63` | Foto einfügen, Datei wählen (Notiz, Whiteboard, Einband, Knoten) | scheiterte stumm | Meldung; ein Abbruch durch den Nutzer bleibt ohne Meldung |
| `M10-ef5eb883` | Abgleich von Whiteboard und Mindmap | Fehler und Bericht des Auflösens verworfen | Fehler und Bericht im Protokoll |
| `M10-f222cee8` | „PDF teilen“ | scheiterte stumm | Meldung mit Grund |
| `M10-86dd7abb` | `bilder_ablegen.py` | Absturz ohne Arbeitsordner | Hinweis zum Aufruf |
| `M10-e97e947d` | `abdeckung.py` | `--ausnahmen` ohne Wert: Absturz; jede Zahl galt als Schwelle | Argumente über `argparse`; eine Zahl gilt als Schwelle nur am Ende und nur, wenn es keine Datei dieses Namens gibt |
| `M10-93f51c7c` | `protokolle_pruefen.py` | unlesbare Zeilen fielen stumm weg | je Gerät gezählt und genannt |

`protokolle_pruefen.py --werte` nennt zusätzlich je Gerät, was im Hintergrund gescheitert ist: je Vorgang die Anzahl und den zuletzt festgehaltenen Grund.

### Suche

Die Suche der Bibliothek merkt sich ein unvollständiges Ergebnis nicht als vollständig: Ein Dokument, dessen Inhalt noch nicht geladen ist, zählt vorerst nur mit seinem Titel, und die nächste Abfrage der Bibliothek sucht erneut (`isSearchIncomplete`). Die Suche in der Notiz zählt aus einem halben Stand nicht; die bisherige Zahl bleibt stehen, gezählt wird nach 2 Sekunden erneut.

### Unterbrochenes Herauslösen

Beim Herauslösen einer Seite entsteht die neue Notiz in mehreren Schreibschritten. Scheiterte nach einem Fehler auch das Wegräumen, blieb ein Ordner ohne Beschreibung liegen, den die Bibliothek als „Wird geladen …“ und nach einer Minute als unlesbar führte. Ein solcher Ordner sieht aus wie eine Notiz, die von einem anderen Gerät erst ankommt – er lässt sich deshalb nicht am Inhalt erkennen. Das Gerät vergibt die Kennung der neuen Notiz jetzt selbst und merkt sie sich in seinen Einstellungen, solange der Vorgang läuft (`extract.unfinished`, nach dem Muster der PDF-Dokumente). Nach einem Fehlschlag und bei jedem Laden der Bibliothek räumt es weg, was davon ohne Beschreibung liegen geblieben ist. In der Ablage entsteht dafür keine Datei.

### Tests

- Kern, `NotLoadedTests`: Aufträge, Zettel und Texte einer Notiz, Texte von Kacheln, Textfeldern und Knoten – je als Platzhalter und bei nicht auffrischbarem Ordner „noch nicht geladen“, danach vollständig; eine Notiz mit nicht abgleichbaren Seiten hält das Auflösen nicht auf; gescheitertes Zurücknehmen bei Anfügen und Herauslösen steht im Protokoll; `removeUnfinishedNote` räumt nur den halben Ordner; Protokolleintrag `fehler`.
- App, `QuietFailureTests`: gescheiterte Erkennung und nicht lesbare Handschrift legen keinen Text ab; Karte mit „Wird geladen …“ und erneutem Versuch; Merker des Herauslösens (laufend, gescheitert, gelungen, nach Neustart, nicht entfernbar); Suche der Bibliothek und in der Notiz mit erneutem Versuch; Aufträge und Zettel eines anderen Geräts kommen mit dem nächsten Durchgang; neue Seite bei nicht lesbarer und bei noch nicht geladener Seite; Lesefehler des Abgleichs im Protokoll, ohne Meldung; Whiteboard und Mindmap warten; Vorschaubild und „Erkannter Text“.
- Ergänzt: Bild- und Dateiauswahl in `CoverTests`, `EditorCanvasTests`, `BoardEditorTests`; „PDF teilen“ in `PDFReaderTests`.
- Angepasst, weil sich die Erwartung geändert hat: Nicht lesbare Daten ergeben in der Erkennung kein leeres Ergebnis mehr, sondern keines (`EditorCanvasTests.pageText`, `BoardEditorTests.tileRecognition`, `StrokeRecognitionTests.sketch`).
- `PollTests` sind unverändert und bestehen: Es gibt keine neue Abfrage.

### Grenzen

- Seiten, die nach einem gescheiterten Zurücknehmen des Anfügens im Notizbuch liegen bleiben, werden nicht eigens weggeräumt. Sie stehen im Protokoll; der Abgleich der Seiten nimmt sie später als Seiten ohne Eintrag in das Notizbuch auf. Verloren ist nichts, die lose Notiz ist unberührt – das Notizbuch hat dann aber Seiten, die der Nutzer so nicht angefügt hat.
- Scheitert die Erkennung einer Handschrift auf Dauer, wird sie bei jedem Durchlauf erneut versucht. Das kostet Rechenzeit in Schreibpausen, aber keinen falschen Zustand.
- Einträge der Art `fehler` entstehen nur bei eingeschaltetem Abgleichprotokoll. Ohne Protokoll bleibt Hintergrundarbeit weiter still; für den Test auf Geräten wird das Protokoll deshalb eingeschaltet.
- Die Fälle „noch nicht geladen“ sind gegen die Nachbildung des Anbieters belegt, nicht beim echten Cloud-Anbieter.

## Schritt 6 – Aufräumen, große PDF-Seiten, Hinweis zur Sperre (SW-79, SW-80, SW-81)

### Aufräumen (SW-79)

Zwölf Befunde derselben Art: Etwas wird geöffnet, angemeldet oder angelegt und nicht wieder geschlossen, abgemeldet oder entfernt. Keiner davon ist ein sichtbarer Fehler; zusammen kosten sie über eine lange Sitzung Speicher, Rechenzeit und Platz.

| Stelle | Vorher | Jetzt |
|---|---|---|
| Zugriff auf den gewählten Ablageordner (`StorageLocation`) | Jeder Ordnerwechsel, jedes Zurück zum Ordner der App und jedes „Erneut versuchen“ öffnete einen weiteren Zugriff; keiner endete vor dem Ende der App. | Ein Halter (`StorageAccess`) führt höchstens einen Zugriff. Der Zugriff auf einen früher gewählten Ordner endet, sobald dort keine Arbeit mehr läuft. |
| Stromsparmodus (`PowerState`) | Die Anmeldung beim System blieb bestehen, auch wenn es den Zustand nicht mehr gab. | Sie endet mit dem Zustand. |
| Warten auf die Schreibpause (`PageCanvasView`, `BoardCanvasView`) | Der Zeitgeber prüfte zehnmal je Sekunde weiter, wenn es die Fläche nicht mehr gab. | Er endet mit der Fläche (`IdlePoll`). Ein wartender langer Druck ist abgesagt, sobald die Fläche das Fenster verlässt. |
| Exportierte PDF-Dateien (`PDFExporter`, `BoardRenderer`) | Jeder Export blieb in einem eigenen Ordner im temporären Verzeichnis liegen. | Der Ordner verschwindet mit dem Teilen-Blatt und zusätzlich beim Start der App (`ExportFiles`). |
| Tests des Kerns (`PreviewStateTests`, `StickyNoteTests`) | Zwei Tests ließen je einen Ordner im temporären Verzeichnis zurück. | Die Ordner liegen in der Testablage oder werden am Ende entfernt. |
| Werkzeuge (`doku_pruefen.py`, `abdeckung.py`, `dialoge_pruefen.py`, `vorlagen_pruefen.py`, `symbol_erzeugen.py`) | Dateien wurden geöffnet und nicht geschlossen; eine Zwischendatei blieb liegen, wenn der Aufruf scheiterte. | Jede Datei wird in ihrem Block geschlossen; die Zwischendatei verschwindet in jedem Fall. |

**Zugriff auf den Ordner.** Der Auftrag verlangt, dass der Zugriff auf einen früher gewählten Ordner beim Wechsel endet, aber erst, wenn keine Arbeit mehr auf ihm läuft. Ein geöffnetes Dokument speichert nach dem Wechsel noch zu Ende; endete der Zugriff sofort, ginge dabei das zuletzt Geschriebene verloren. Deshalb hält der Dienst vor der Ablage (`LibraryService`) den Zugriff auf seinen Ordner fest, solange es ihn gibt. Alle Zugriffe auf die Ablage gehen über diesen Dienst; gibt es ihn nicht mehr, kann auf dem Ordner nichts mehr laufen, und der Zugriff endet. Der Halter selbst führt immer nur den Zugriff auf den Ordner, der gerade die Ablage ist: Derselbe Ordner noch einmal öffnet keinen zweiten, ein nicht erreichbarer Ordner hält keinen.

**Exportierte Dateien.** Entfernt wird, wenn das Teilen-Blatt verschwindet. Das Blatt bleibt stehen, solange eine gewählte Aktion läuft (Mail, AirDrop, „In Dateien sichern“); das Teilen an eine andere App ist dann abgeschlossen. Was dennoch liegen bleibt – die App wird bei offenem Blatt beendet –, räumt der nächste Start weg. Entfernt wird nur, was `ExportFiles` selbst angelegt hat.

### Große PDF-Seiten (SW-80)

**Ursache, mit Test belegt.** `PDFSupport.image(of:pageIndex:)` zeichnete den Hintergrund einer Notizseite immer mit 2,5 Bildpunkten je Punkt, gleich wie groß die Seite ist. Die Größe bestimmt die PDF-Datei: Eine Seite von 5000 × 5000 Punkt ergab 156 Millionen Bildpunkte, rund 625 MB für ein einziges Bild. Die Dokumentart „PDF“ hatte seit 0.6 eine Grenze (`PDFSource.image`), „PDF als Seiten“ nicht. Belegt mit `hugePDFPage` (`EditorCanvasTests`).

**Lösung.** Die Grenze von 12 Millionen Bildpunkten (etwa 48 MB) steht jetzt an der einen Stelle, die zeichnet (`PDFSupport.image(of:area:scale:)`, `PDFSupport.boundedScale`), und gilt damit für beide Wege. Gewöhnliche Seiten bleiben unverändert: A4 braucht bei 2,5 Bildpunkten je Punkt 3,1 Millionen, A3 6,3 Millionen. Erst ab etwa 1,9 Millionen Quadratpunkt (zum Beispiel A2) sinkt die Auflösung; die Seite behält ihre Größe in Punkt.

### Hinweis zur Sperre (SW-81)

Unter dem Schalter „Schreibwerk sperren“ steht jetzt als zweiter Absatz: „Die Sperre schützt den Blick in die App. Die Dateien im Ablageordner bleiben in der Dateien-App lesbar.“ – mit englischem Text. Am Verhalten der Sperre ändert sich nichts. Ein Eintrag im Dialogverzeichnis ist nicht nötig: Es kommt kein Dialog und kein Bedienelement hinzu.

### Tests

- App, neu: `CleanupTests` – Halter des Zugriffs (ein Zugriff, Wechsel, derselbe Ordner, Ende erst nach der Arbeit), Auflösen des Lesezeichens ohne weiteren Zugriff, Ordnerwechsel im App-Zustand (bisheriger Ordner bleibt erreichbar, solange über seinen Dienst gearbeitet wird; gescheiterter Wechsel; Neustart; zurück zum Ordner der App), Abmelden von `PowerState`, Zeitgeber ohne Besitzer, Zeitgeber und langer Druck auf Blatt und Whiteboard, Ordner der Exporte.
- App, ergänzt: `hugePDFPage` (`EditorCanvasTests`).
- Oberfläche: `exportedPageCount` liest die exportierte Datei bei offenem Teilen-Blatt und prüft, dass ihr Ordner nach dem Schließen verschwunden ist; `testSettingsAndAbout` prüft den Hinweis zur Sperre.
- Werkzeuge: Dokumentations-, Dialog- und Vorlagenprüfung laufen mit `python3 -W error` ohne Meldung über offene Dateien.

### Grenzen

- Dass das Teilen an eine andere App abgeschlossen ist, bevor die Datei verschwindet, ist im Simulator nur für das Schließen des Blatts belegt. Mail, AirDrop und „In Dateien sichern“ stehen in der Prüfliste.
- Wie viele Zugriffe das System tatsächlich offen hält, zeigt der Simulator nicht: Für Ordner im Bereich der App gewährt es keinen. Belegt ist die Buchführung – jeder begonnene Zugriff wird wieder abgegeben – gegen eine Aufzeichnung.
- Die Kopie, die „PDF teilen“ in der Dokumentart „PDF“ anlegt, bleibt wie bisher bis zum nächsten Teilen liegen: Es ist höchstens eine, und sie belegt als Klon keinen Platz.

## Schritt 7 – Testschalter, Werkzeuge, Repository, Testlücken (SW-82)

### Testschalter

**Vorher.** Startargumente für Tests wurden an fünf Stellen gelesen (`AppModel`, `LockModel`, `StorageLocationResolver`, `LibraryModel`, `PenToolbar`), jede mit ihrem eigenen Ausschluss für Release-Bauten. `StorageLocationResolver.resolve` hatte keinen: Mit `-UITestStorage` hätte auch die veröffentlichte App rund zwanzig Einstellungen des Geräts zurückgesetzt und in einem temporären Ordner gearbeitet. Der vorgegebene Ausweis der Tests (`ScriptedAuthenticator`) war im Release-Bau enthalten. An der Sperre führte dennoch kein Weg vorbei, weil `LockModel` seine Argumente selbst ausschloss.

**Jetzt.** `TestArguments` ist die einzige Stelle, die die Startargumente liest; außerhalb von Debug-Bauten liefert der Typ nichts. Wer einen Schalter auswertet, verlangt diesen Typ als Parameter – eine bloße Liste von Texten nimmt keine dieser Funktionen mehr an, der Ausschluss lässt sich also nicht mehr vergessen. `ScriptedAuthenticator` steht nur noch in Abschnitten für Debug-Bauten.

**Festgehalten** an zwei Stellen, weil ein Einzeltest im Debug-Bau läuft und den Release-Bau nicht sieht:

- `TestArgumentsTests`: Mit den Argumenten eines Release-Baus bleiben Ablageordner, Einstellungen, Sperre und alle übrigen Schalter unberührt; keine andere Datei der App liest die Startargumente; `ScriptedAuthenticator` kommt im Quelltext nur in Abschnitten für Debug-Bauten vor. Die beiden Prüfungen am Quelltext erscheinen als übersprungen, wo der Projektordner fehlt.
- `pruefen.sh` sieht im Release-Archiv nach: Kommt der Name des vorgegebenen Ausweises in der App vor, scheitert der Prüflauf. Gegen das Archiv von 0.6 schlägt die Prüfung an.

### Werkzeuge

- `Werkzeuge/requirements.txt` nennt Pillow 13.0.0 mit fester Version und den Prüfsummen aller Dateien dieser Version. `Werkzeuge/umgebung.sh` legt dafür eine eigene Python-Umgebung im Projektordner an (`Werkzeuge/.venv`, nicht versioniert); systemweit wird nichts installiert. `bilder_erzeugen.sh` arbeitet nur noch mit dieser Umgebung und bricht ab, wenn die Version nicht stimmt.
- **Vergleich der Bilder** zwischen Pillow 12.3.0 und 13.0.0, je mit denselben Eingaben: Der Übersichtsbogen der Vorlagen und die Bilder für den App Store (PNG) sind Bildpunkt für Bildpunkt gleich. Von zwei Bildern der Webseite (WebP) ist eines gleich; beim anderen weicht schon das verkleinerte Bild geringfügig ab (im Mittel 0,04 von 255 Stufen), nach dem Kodieren 0,6 Stufen im Mittel, 0,003 % der Bildpunkte um mehr als 16 Stufen. Im Bild ist kein Unterschied zu sehen.
- `README.md` nennt die Versionen von Xcode, Python und Pillow; `pruefen.sh` schreibt sie mit den Simulatoren und dem Stand des Quelltexts als `versionen.txt` in den Ergebnisordner (`Werkzeuge/versionen.sh`).
- `vorlagen_bauen.py`, das Werkzeug, aus dem `vorlagen.json` entsteht, liegt jetzt versioniert unter `Werkzeuge/Zeichnen/`. Es enthält keine lokalen Pfade; sein Ergebnis stimmt Zeichen für Zeichen mit der versionierten Datei überein.

### Repository

- **`CLAUDE.md`:** Die Erlaubnisse zum Committen, Markieren, Übertragen und Löschen stehen nicht mehr in der versionierten Datei, sondern inhaltlich unverändert in der nicht versionierten `CLAUDE.local.md`. In `CLAUDE.md` steht nur noch, dass sie dort stehen und ohne diese Datei nicht gelten. Eine Änderung an der öffentlichen Datei kann damit keine Erlaubnis erteilen.
- **Werkbank:** `Werkzeuge/Werkbank/`, der Austauschordner `.werkbank/` und seine Zeile in `.gitignore` sind entfernt. Der Ordner enthielt Bildschirmfotos und Protokolle vom 12. und 13.12.2026; davon wird nichts mehr gebraucht.
- **Review-Profil:** `review-profile.md` liegt im Wurzelverzeichnis und ist versioniert – Komponenten wie im Review, Pflichtfelder des Dateikopfs Datei, Thema, Autor, erstellt (das Datum der letzten Änderung führt Git). Als bewusst angenommen steht darin: Die Sperre verschlüsselt keine Dateien.

### Testlücken

- `SlipTests.twoDevices`: Der Schritt „Konfliktkopie der Handschrift“ erwartete nichts. Jetzt ist belegt, dass der Strich aus der Konfliktkopie übernommen ist, die eigenen bleiben und die Konfliktkopie verschwindet.
- `StrokeRecognitionTests`: Drei Tests kehrten ohne Erkennung aus den Strichen vorzeitig zurück und galten dann als bestanden. Sie tragen jetzt die Bedingung und erscheinen als übersprungen. Die Regel „eine schwächere Erkennung überschreibt kein besseres Ergebnis“ belegt zusätzlich `keepsBetterResult` mit einem abgelegten Ergebnis, das kein System braucht.

### Grenzen

- Die Prüfung am Release-Archiv sucht den Namen eines Typs. Ein künftiger Testschalter, der ohne eigenen Typ auskommt und `TestArguments` umgeht, fiele dort nicht auf – wohl aber im Einzeltest, der das Lesen der Startargumente auf eine Datei beschränkt.
- Für eine Schwachstelle von Pillow (Auswertung von Ausdrücken in `ImageMath`) gibt es noch keine bereinigte Version; die Werkzeuge benutzen diese Funktion nicht.

## Schritt 8 – Abschluss

- **Version:** 0.6.1, Build 16 (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`). Eine Marke, `v0.6.1`, annotiert; Zwischenmarken gibt es in dieser Version nicht.
- **Dokumente:** Gesamtkonzept (Stand, Abschnitt 2.7, Planung, Versionstabelle, Grenzen), `CLAUDE.md`, `README.md` und dieses Dokument.
- **Gegenprobe zum Dateiformat:** `altversion_pruefen.sh` läuft seit Schritt 1 zusätzlich gegen den Kern der Marke `v0.6` und ist in jedem Prüflauf bestanden.
- **Archiv:** Das signierte Release-Archiv entsteht aus der Marke `v0.6.1`; das Hochladen nach TestFlight geschieht außerhalb.

### Prüfläufe je Schritt

Jeder Schritt hat einen vollständigen, bestandenen Lauf von `Werkzeuge/Pruefung/pruefen.sh` auf iPad und iPhone; erst danach kam er auf `main`. Auf `main` lag nie ein halber Schritt: Gearbeitet wurde auf einem eigenen Zweig, übertragen erst ab Schritt 3.

| Schritt | Einzeltests (App, Erscheinungsbild, Kern) | Oberflächentests | Abdeckung iPad / iPhone | Dateien | Lauf |
|---|---|---|---|---|---|
| 1 | 881 (492, 14, 375) | 86 | 98,4 % / 97,4 % | 182 | zweiter |
| 2 | 902 (509, 14, 379) | 87 | 98,4 % / 97,4 % | 184 | zweiter |
| 3 | 915 (511, 14, 390) | 87 | 98,4 % / 97,4 % | 185 | erster |
| 4 | 921 (515, 14, 392) | 87 | 98,4 % / 97,4 % | 185 | erster |
| 5 | 938 (527, 14, 397) | 87 | 98,4 % / 97,4 % | 186 | zweiter |
| 6 | 947 (536, 14, 397) | 87 | 98,4 % / 97,4 % | 188 | zweiter |
| 7 | 952 (541, 14, 397) | 87 | 98,4 % / 97,4 % | 189 | zweiter |
| 8 | 952 (541, 14, 397) | 87 | 98,4 % / 97,4 % | 189 | erster |

Auf dem iPhone sind 26 der Oberflächentests übersprungen (was den Stift oder die Stiftleiste der Notizen braucht); dazu kommen auf beiden Geräten die 7 Läufe für Bildschirmfotos, die nur auf Anforderung laufen. In jedem Lauf: keine Datei unter 90 %, jede Funktion aufgerufen oder begründet ausgenommen (10 Ausnahmen, unverändert), Dialogverzeichnis, Dokumentations-, Text- und Vorlagenprüfung in Ordnung, Archiv (Release) ohne Warnung und – ab Schritt 7 – ohne den Ausweis der Tests.

### Was die Prüfläufe gezeigt haben

Fünf Läufe mussten wiederholt werden. In keinem Fall lag es an einer Änderung dieser Version in der App; geändert wurden Tests und eine Arbeitsregel.

- **Schritt 1, Nebenlast:** `testDialogSyncProbe` war auf dem iPad rot (ein Tipp auf einen Schalter kam nicht an), während auf demselben Rechner nebenher der Kern gebaut wurde. Mit demselben Bau bestand der Test danach dreimal einzeln. Folge: Während eines Prüflaufs wird nichts anderes gebaut oder getestet (`CLAUDE.md`, Abschnitt 5).
- **Schritt 2, Abdeckung:** Alle Tests waren grün, aber ein Abschluss in `DrawingMerger.own` (derselbe Strich zweimal im Ausgangsstand) hatte keinen Aufruf. Ergänzt: `ownStrokes` in `UnreadableInkTests`.
- **Schritt 5, Wettlauf in einem Test:** `noticeAndFailure` (`ExtractTests`) entfernte einen Seitenordner und erwartete danach dieselbe Seitenzahl. Einen verschwundenen Seitenordner wertet der Editor aber zu Recht als „woanders gelöscht“ und nimmt die Seite heraus, sobald sein Beobachter es bemerkt – im roten Durchgang war er schneller als die Prüfung. Den Wettlauf gab es schon in 0.6. Der Test prüft „nichts geändert“ jetzt an einer unlesbaren Seitenbeschreibung; der fehlende Ordner wird weiter geprüft, ohne die Seitenzahl.
- **Schritt 6, verkürzter Zug im Simulator:** `testFilledShapeOnSheet` verlangt, dass eine Form dem Finger um mehr als 15 und 20 Punkt folgt, wenn 30 und 40 gezogen werden. Die Bildschirmaufnahme des roten Durchgangs zeigt: Die Form folgte, aber nur um rund 15 und 18 Punkt; auch die beiden Züge davor kamen verkürzt an. Die Geste beginnt erst nach einem Stück Weg, und stockt der Simulator beim Ansetzen, geht bei schnellem Zug entsprechend mehr verloren. Mit demselben Bau bestand der Test sechsmal in Folge. Die Formen-Tests ziehen jetzt langsamer (100 statt 250 Punkt je Sekunde); an der App ist nichts geändert.
- **Schritt 7, Schreibweise des Pfads in einem neuen Test:** `singleReader` (`TestArgumentsTests`) sucht im Quelltext der App nach Stellen, die Startargumente lesen, und rechnete den Dateinamen aus der Länge des Ordnerpfads aus. Liegt das Projekt unter einem Pfad, den das System in zwei Schreibweisen führt (`/tmp` und `/private/tmp`, so der Ordner des Prüflaufs), stimmt die Länge nicht, und der Test nannte die richtige Datei mit verstümmeltem Namen. Der Helfer vergleicht jetzt beide Seiten in derselben Schreibweise. Im Projektordner selbst fiel das nicht auf.

Dazu aus dem ersten Übersetzen der Schritte 4 bis 7 (sie entstanden, während der Lauf zu Schritt 1 lief, und wurden danach erstmals gebaut): Übersetzungsfehler in neuen Tests, die enger gefasste zweite Schreibweise des Ablageordners (Entscheidung 56), `tilePending` (Schritt 2, „Tests“) und der Helfer der Oberflächentests für exportierte Dateien, der seit Schritt 6 keine liegen gebliebene Datei mehr erwarten darf. Vor den Prüfläufen der Schritte 2 bis 6 liefen deshalb die Einzeltests jedes Schritts mit Abdeckung vorab.

### Stand am Ende

Prüfstand der Version 0.6.1 (Schritt 8, iPad Pro 13 Zoll und iPhone, beide Simulatoren mit iOS 27.2):

- 952 Einzeltests (397 Kern, 14 Erscheinungsbild, 541 App) und 87 Oberflächentests bestanden; auf dem iPhone 26 davon übersprungen.
- Zeilenabdeckung 98,4 % (iPad-Simulator), 97,4 % (iPhone-Simulator), 189 Dateien, keine Datei unter 90 %; 5784 Funktionen, jede aufgerufen oder begründet ausgenommen (10 Ausnahmen).
- Dialogverzeichnis in Ordnung (83 Dialoge, 320 Bedienelemente, 7 Ausnahmen); Dokumentationsprüfung 4157 Funktionen, 0 Lücken; Textprüfung 449 von 449; Vorlagenprüfung 94 Vorlagen ohne Beanstandung.
- Gegenprobe zum Dateiformat gegen die Versionen 0.2, 0.3, 0.4, 0.5.1 und 0.6 bestanden.
- Archivieren (Release) ohne Warnung; der Release-Bau enthält den Ausweis der Tests nicht.
- Zusätzlich auf einem 11-Zoll-iPad im Vollbild: die acht Oberflächentests zu Schritt 1 quer und hoch (siehe dort), am Endstand quer 16 weitere zu den Schritten 2 bis 7 (Hinzufügen und Herauslösen, Whiteboard, Meldungen des Editors und der Bibliothek, Sperre, PDF-Dokument, Üben, Auffrischen, Fortsetzen, Einstellungen, Notizzettel, Stiftleiste, nicht lesbare Handschrift, Auftragsliste). `testDialogPickers` scheitert dort, mit dem Stand `v0.6` ebenso (siehe „Bekannte Grenzen“).

## Test auf echten Geräten (28.12.2026)

Version 0.6.1 (Build 16) ist auf echten Geräten nach der Prüfliste am Ende dieses Dokuments getestet und damit abgenommen. Alle Einträge der Version (SW-70, SW-71, SW-74 bis SW-82) sind erledigt.

- **Zoomen (SW-71):** Auf Notizen und in der Mindmap arbeitet der Zoom mit zwei Fingern einwandfrei. Auf dem **Whiteboard** bleibt ein Fehler: Hineinzoomen gelingt, Herauszoomen erst, nachdem in derselben Geste etwas hineingezoomt wurde (SW-86).
- **Was der Test nicht klärt:** ob am Gerät genau die in Schritt 1 belegten Ursachen wirkten. Eine Auswertung des Abgleichprotokolls (Punkt 12 der Prüfliste) ist hier nicht festgehalten.
- **Akkuverbrauch (SW-65):** weiter offen aus 0.6, wird im Ganztageseinsatz geprüft (Testvermerk SW-73).

Auffälligkeiten und Wünsche aus dem Test, alle für Version 0.7 vorgesehen:

| Eintrag | Art | Inhalt |
|---|---|---|
| SW-86 | Fehler | Whiteboard: Herauszoomen gelingt erst nach kurzem Hineinzoomen |
| SW-89 | Fehler | Die runde Stiftpalette lässt sich auf einem Notizzettel nicht aufrufen |
| SW-90 | Fehler | Die Stiftleiste nimmt einen Tipp mit dem Stift oft nicht an, mit dem Finger schon |
| SW-87 | Aufgabe | Whiteboard und Mindmap: Zoom-Zeile und Übersicht nach oben |
| SW-88 | Aufgabe | Notizzettel, Formen und Radierer auch über die runde Stiftpalette |
| SW-91 | Aufgabe | Die runde Stiftpalette schließt nach der Auswahl |

## Befunde aus dem Code-Review vom 25.12.2026

Jede bearbeitete Kennung mit ihrem Ergebnis. „Behoben“ heißt: geändert und mit einem Test belegt, der im Prüflauf mitläuft. Keiner der Befunde hat der Prüfung nicht standgehalten; wo die Empfehlung des Reviews nicht oder anders umgesetzt ist, steht der Grund dabei.

| Kennung | Eintrag | Schritt | Ergebnis |
|---|---|---|---|
| `M10-50eb0120` | SW-74 | 2 | behoben – nicht lesbare Handschrift einer Seite ist ein eigener Zustand, die Seite ist nur ansehbar |
| `M10-0a9f134a` | SW-74 | 2 | behoben – nicht lesbarer fremder Stand beendet das Speichern nicht mehr stumm |
| `M10-566d2766` | SW-74 | 2 | behoben – Notizzettel |
| `M10-efa294e4` | SW-74 | 2 | behoben – Vorschaubild und PDF des Whiteboards |
| `M10-113ce2b9` | SW-74 | 2 | behoben – Kachel des Whiteboards |
| `M10-58a7fa69` | SW-74 | 2 | behoben – Knoten der Mindmap |
| `S2-783f5c83` | SW-75 | 3 | behoben – „Rückgängig“ entfernt nur geprüfte, selbst erzeugte Namen |
| `S2-6bf21cbe` | SW-75 | 3 | behoben – Kopieren von Anhängen |
| `S2-471f5589` | SW-75 | 3 | behoben – Lesen eines Anhangs der Notiz |
| `S2-09339bf2` | SW-75 | 3 | behoben – Lesen eines Anhangs der Fläche |
| `S2-db8ce8c0` | SW-75 | 3 | behoben – Herauslösen einer Seite |
| `S3-666807e0` | SW-75 | 3 | behoben – geprüfter Typ `AttachmentName` |
| `A5-ea80b873` | SW-75 | 3 | behoben – Grenze der Ablage in `FileAccess`, geprüfter Name in `StoragePaths` |
| `M13-9f1a140d` | SW-75 | 3 | behoben – `AttachmentNameTests`, `AttachmentBoundaryTests` |
| `M17-241819e3` | SW-76 | 4 | behoben – nicht nur der Funktionskopf: Der neue Ordner wird erst gemerkt, wenn das Kopieren gelungen ist |
| `M17-1d8ca2ce` | SW-77 | 4 | behoben – nicht nur der Funktionskopf: Der Hinweis mit „Rückgängig“ bleibt nach einem Fehlschlag stehen |
| `M10-804bc477`, `M10-c82fc1b7`, `M10-d6c913f2`, `M10-feebde43` | SW-78 | 5 | behoben – „noch nicht geladen“ wird weitergegeben (Aufträge, Zettel, Knoten, Whiteboard) |
| `M10-8e060beb`, `M10-eb2dc5e2`, `M10-6d94b32e`, `M10-f4b8cfdf`, `M10-8b9b4cab`, `M10-8b9b4cab-2`, `M10-ef5eb883` | SW-78 | 5 | behoben – Fehler der Hintergrundarbeit stehen im Abgleichprotokoll |
| `M10-2f523c3c`, `M10-06aa0585`, `M10-1372f1c3`, `M10-313c7a45`, `M10-df59f365` | SW-78 | 5 | behoben – „Wird geladen …“ oder bisheriger Stand, erneuter Versuch |
| `M10-fe510e99` | SW-78 | 5 | behoben – gescheiterte Erkennung legt keinen leeren Text ab |
| `M10-a6c4bc63`, `M10-f222cee8` | SW-78 | 5 | behoben – Meldung an den Nutzer |
| `M10-06679125` | SW-78 | 5 | behoben – Seitenleiste |
| `M10-1684776c` | SW-78 | 5 | behoben nach der ersten Empfehlung: Der Rückfall bleibt und ist begründet (ohne Stände liest der erste Durchgang alles) |
| `M10-6ddbc62b` | SW-78 | 5 | behoben – Testhilfe des Kerns |
| `M10-86dd7abb`, `M10-e97e947d`, `M10-93f51c7c` | SW-78 | 5 | behoben – Werkzeuge |
| `M11-8ae5ebe7` | SW-79 | 6 | behoben – Zugriff auf den gewählten Ordner endet, wenn keine Arbeit mehr auf ihm läuft |
| `M11-930b0a17` | SW-79 | 6 | behoben – Beobachter des Stromsparmodus |
| `M11-14b2cdef`, `M11-9f186762` | SW-79 | 6 | behoben – Zeitgeber von Blatt und Fläche |
| `M11-4eeda936` | SW-79 | 6 | behoben – exportierte Dateien werden nach dem Teilen und beim Start entfernt |
| `M11-4c430b12`, `M11-61995dc0` | SW-79 | 6 | behoben – Ordner der Tests |
| `M11-7c837a03`, `M11-c7acb464`, `M11-82d3b16a`, `M11-d20a89bb`, `M11-af002899` | SW-79 | 6 | behoben – Werkzeuge schließen ihre Dateien |
| `S3-dd1d3370` | SW-80 | 6 | behoben – Obergrenze der Bildpunkte beim Zeichnen einer PDF-Seite |
| `S8-03b6791c` | SW-81 | 6 | Hinweis in den Einstellungen ergänzt, wie empfohlen. **Nicht umgesetzt:** Verschlüsselung der Ablage – ausdrücklich nicht Teil von 0.6.1; als angenommenes Risiko im Review-Profil vermerkt |
| `A5-761f4d6b` | SW-82 | 7 | behoben – `TestArguments` als einzige Stelle |
| `S8-b06cd9db` | SW-82 | 7 | behoben – Testschalter wirken nur in Debug-Bauten, der vorgegebene Ausweis fehlt im Release-Bau |
| `D1-d33f8ac7` | SW-82 | 7 | behoben – Pillow 13.0.0. Eine Meldung (`ImageMath`) hat noch keine bereinigte Version; die Funktion wird nicht benutzt |
| `D4-31e56527` | SW-82 | 7 | behoben – `Werkzeuge/requirements.txt` mit fester Version und Prüfsummen |
| `A7-c98db573` | SW-82 | 7 | behoben – Versionen im README und im Ergebnisordner, `vorlagen_bauen.py` versioniert. **Nicht umgesetzt:** ein Prüflauf auf einem fremden Rechner (im Review als freigestellt genannt) |
| `S9-c59afdd9` | SW-82 | 7 | behoben – Erlaubnisse stehen nicht mehr in `CLAUDE.md` |
| `S9-f892de6f` | SW-82 | 7 | behoben – Werkbank entfernt. Eine Kopie des Skripts außerhalb des Projektordners gehört nicht zum Repository und ist nicht angefasst |
| `M13-40f2acc9` | SW-82 | 7 | behoben – Erwartungen zur Konfliktkopie der Zettel-Handschrift |
| `M13-a71bc7e1` | SW-82 | 7 | behoben – Tests erscheinen als übersprungen; die Regel ist zusätzlich ohne Erkennung des Systems belegt |

Nicht bearbeitet sind die Befunde der Review-Pakete, die der Auftrag ausdrücklich ausnimmt (Abschnitt 11): Aufteilen großer Klassen, doppelte Stellen, Zeitwerte als übergebener Wert, feste Werte, Swift 6 für die App, Funktions- und Dateiköpfe.

### Stand der übrigen Befunde (28.12.2026)

Von 786 Befunden sind 64 bearbeitet. Für Version 0.7 eingeplant sind `A4-40a5e463` (Zugriffe nur über den Dienst, SW-84) und `A6-8076c78b` (Beschreibung des Dateiformats, SW-85). Dazu kommt aus Paket 12 der Befund `M2-85090b8b` (Strich überall auf demselben Weg abbrechen, SW-92). Die übrigen 719 sind nicht eingeplant; ein Sicherheitsbefund ist nicht darunter. Gezählt sind Kennungen; ob einzelne Stellen durch die Änderungen von 0.6.1 nebenbei entfallen sind, zeigt erst ein neues Review.

| Review-Paket | Befunde | Inhalt | Stand |
|---|---|---|---|
| 11 | 171 | vier sehr große Klassen (`A4-3d4746a5`), lange Funktionen (M3), Trennung von Ein- und Ausgabe (M4) | zurückgestellt; schrittweise, wo ohnehin gearbeitet wird |
| 12 | 35 | doppelte Stellen (M2, ohne `M2-85090b8b`), Abhängigkeit von internem Verhalten des Systems (`A3-472a5ce2`, `A3-aa8d49fa`) | zurückgestellt |
| 13 | 2 | Zeitwerte als übergebener Wert (`A4-df5defa9`), zwei Ausnahmen der Schichtung (`A4-6e9ba8c1`) | zurückgestellt |
| 14 | 117 | feste Werte im Quelltext (M9) | nicht vorgesehen |
| 15 | 1 | Swift 6 für die App (`A1-a497c318`) | eigenes Vorhaben |
| 17 | 393 | Dateiköpfe (M16: 205), Funktionsköpfe (M15: 152), Namen (M5: 14), Beschreibungen (M17: 11, M8: 6, M7: 1), ungenutzter Code (M1: 4) | nicht vorgesehen; 195 der 205 Befunde zu Dateiköpfen entfallen durch das Review-Profil |

## Entscheidungen zur Bestätigung

Was der Auftrag offenließ, ist nach der Entscheidungsregel (Stabilität, Funktionalität, Bedienbarkeit) entschieden. Je Eintrag: gewählter Weg – verworfene Alternative – Grund.

**Alle 59 Entscheidungen und Nr. 6 bis 10 aus dem Auftrag sind am 28.12.2026 nach dem Test auf echten Geräten pauschal bestätigt.** Zeigt sich eine im Gebrauch als ungünstig, wird sie über einen Eintrag im Backlog geändert.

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

### Schritt 5

31. **Die Lesefunktionen der Suche geben „noch nicht geladen“ weiter, statt ein Teilergebnis zu liefern.** – Verworfen: Teilergebnis mit einem Vermerk „unvollständig“ je Funktion. – Ein Fehler lässt sich nicht übersehen; ein Vermerk neben einem gültig aussehenden Ergebnis schon – genau das war die Ursache.
32. **In der Bibliothek zählt ein noch nicht geladenes Dokument vorerst mit seinem Titel.** – Verworfen: die ganze Suche zurückhalten, bis alles geladen ist. – Ein Treffer im Titel ist sicher; ihn zurückzuhalten nähme dem Nutzer etwas, das schon feststeht.
33. **Gescheiterte Hintergrundarbeit steht im Abgleichprotokoll als eigene Art `fehler`.** – Verworfen: Meldung am Bildschirm; eigene Protokolldatei. – Eine Meldung stört beim Schreiben, und der Auftrag schließt sie aus. Eine neue Datei der Ablage ist ausgeschlossen; das Protokoll gibt es schon, und `protokolle_pruefen.py` liest es.
34. **Der halbe Ordner eines unterbrochenen Herauslösens wird über einen Merker des Geräts weggeräumt.** – Verworfen: Ordner ohne Beschreibung am Inhalt erkennen und entfernen; eine Markierungsdatei in der Ablage. – Ein Ordner ohne Beschreibung kann eine Notiz sein, die gerade von einem anderen Gerät ankommt: Sie zu entfernen wäre Datenverlust. Eine neue Datei der Ablage ist ausgeschlossen.
35. **Liegen gebliebene Seiten eines gescheiterten Zurücknehmens beim Anfügen werden nur protokolliert.** – Verworfen: ebenfalls über einen Merker wegräumen. – Der Abgleich der Seiten nimmt sie auf, es geht nichts verloren; ein zweiter Merker mit eigenem Aufräumen griffe in einen abgenommenen Ablauf ein, den kein Befund verlangt.
36. **Nicht lesbare Handschrift und gescheiterte Erkennung legen keinen Text ab – auch nicht den PDF-Text derselben Seite.** – Verworfen: leeren Text oder nur den PDF-Text ablegen. – Mit abgelegtem Text gilt die Seite als erkannt; die Handschrift würde dann nie mehr gelesen, auch wenn sie wieder lesbar ist.
37. **Neue Seite: Bei nicht lesbarer gezeigter Seite entsteht sie mit dem Papier der Notiz; bei noch nicht geladener wird gewartet.** – Verworfen: in beiden Fällen das Papier der Notiz (bisher); in beiden Fällen verweigern. – Eine Seite muss sich auch dann anlegen lassen, wenn eine andere beschädigt ist; ist sie nur noch nicht angekommen, bekäme die neue Seite sonst ein anderes Papier als erwartet.
38. **Eine abgebrochene Dateiauswahl bleibt ohne Meldung.** – Verworfen: jede Auswahl ohne Ergebnis melden. – Abbrechen ist kein Fehler.
39. **Die Karten lesen ihr Vorschaubild im Abstand der Seitenvorschau erneut, höchstens 20-mal je Stand.** – Verworfen: eigener Abstand; an die Abfrage der Bibliothek hängen. – Derselbe Vorgang wie bei den Seitenvorschauen, also dieselben Werte; die Abfrage der Bibliothek vergleicht Beschreibungen und kennt die Vorschaubilder nicht.
40. **Aufträge und Zettel, die beim Abgleich noch nicht geladen sind, liest der nächste Durchgang erneut: Die geöffnete Notiz vergisst dafür deren bekannte Stände.** – Verworfen: eigener Zeitgeber für den erneuten Versuch. – Kein weiterer Zeitgeber; der Abstand bleibt der von `PollPlan`.
41. **`abdeckung.py` behält die Schwelle als bloße Zahl am Ende des Aufrufs.** – Verworfen: Schalter `--schwelle`. – `pruefen.sh`, `CLAUDE.md` und die Entwicklungsdokumentationen nennen den Aufruf so; er bleibt gültig.

### Schritt 6

42. **Der Zugriff auf einen früher gewählten Ordner endet, wenn es den Dienst vor dessen Ablage nicht mehr gibt.** – Verworfen: sofort beim Wechsel beenden; nach einer festen Frist beenden. – Sofort ginge verloren, was ein geöffnetes Dokument noch speichert. Eine Frist ist geraten: zu kurz verliert sie Daten, zu lang hält sie den Zugriff ohne Grund. Der Dienst ist die eine Stelle, über die jeder Zugriff läuft.
43. **Exportierte Dateien verschwinden, wenn das Teilen-Blatt verschwindet, nicht über die Rückmeldung des Blatts.** – Verworfen: Rückmeldung des Systems über die beendete Aktion. – Wird das Blatt nach unten weggezogen, bleibt die Rückmeldung aus, wenn das Blatt in eine eigene Ansicht eingebettet ist; die Datei bliebe liegen.
44. **Beim Start räumt der Einstieg der App auf, nicht der App-Zustand.** – Verworfen: Aufräumen in `AppModel.start`. – `start` läuft auch bei „Erneut versuchen“ und könnte dann eine Datei entfernen, die gerade geteilt wird.
45. **Verlässt die Zeichenfläche das Fenster, bleibt erhalten, was auf die Schreibpause wartet; nur der lange Druck ist abgesagt.** – Verworfen: auch das Warten beenden. – Was wartet, ist das Übernehmen fremder Striche oder geladener Kacheln; es zu verwerfen, ließe die Anzeige hinter der Ablage zurück. Der Zeitgeber endet ohnehin mit der Schreibpause oder mit der Fläche.
46. **Die Grenze der Bildpunkte gilt in der Funktion, die zeichnet, nicht bei jedem Aufrufer.** – Verworfen: dieselbe Rechnung an beiden Aufrufern. – Genau so ist die Lücke entstanden: Ein Aufrufer hatte die Grenze, der andere nicht.
47. **Der Hinweis zur Sperre steht immer unter der Einstellung, auch wenn die Sperre auf dem Gerät nicht einschaltbar ist.** – Verworfen: nur bei eingeschalteter Sperre. – Wer überlegt, die Sperre einzuschalten, soll vorher wissen, was sie leistet.
48. **Die Kopie beim „PDF teilen“ der Dokumentart „PDF“ bleibt unverändert.** – Verworfen: ebenfalls nach dem Teilen entfernen. – Kein Befund verlangt es; es ist höchstens eine Datei, die als Klon keinen Platz belegt.

### Schritt 7

49. **Jede Stelle, die einen Testschalter auswertet, verlangt den Typ `TestArguments` als Parameter.** – Verworfen: weiter eine Liste von Texten annehmen und sie in der Funktion filtern. – Genau das war die Ursache: Eine der fünf Stellen filterte nicht. Mit dem Typ verhindert der Compiler den Fehler.
50. **Dass der vorgegebene Ausweis im Release-Bau fehlt, prüft der Prüflauf am Archiv; ein Einzeltest hält die Regel am Quelltext fest.** – Verworfen: nur der Einzeltest. – Er läuft im Debug-Bau und kann den Release-Bau nicht sehen.
51. **`requirements.txt` nennt neben der festen Version die Prüfsummen aller Dateien der Version.** – Verworfen: nur die Versionsnummer. – Mit Prüfsummen lehnt die Installation ein verändertes Paket ab; mit allen Dateien gelingt sie auf jedem Rechner.
52. **Der Prüflauf verlangt die Umgebung der Werkzeuge nicht, er nennt nur ihre Version.** – Verworfen: Prüflauf scheitert ohne Umgebung. – Kein Schritt des Prüflaufs braucht Pillow; verlangt wird sie von den Werkzeugen, die Bilder schreiben.
53. **Der Inhalt von `.werkbank/` ist ohne Sicherung entfernt.** – Verworfen: nach `Documentation/Intern/` verschieben. – Es waren Zwischenergebnisse der Versionen 0.0.x (verkleinerte Bildschirmfotos, ein Bauprotokoll, ein Abdeckungsbericht); alles davon lässt sich neu erzeugen.
54. **Das Review-Profil ist versioniert; das angenommene Risiko wird bis zum 30.06.2027 wieder vorgelegt.** – Verworfen: Profil unter `Documentation/Intern/`; ohne Wiedervorlage. – Es enthält nichts Internes, und die Review-Anweisung liest es im Wurzelverzeichnis. Eine Wiedervorlage verlangt das Format; ein halbes Jahr liegt vor der geplanten Veröffentlichung im App Store.
55. **`vorlagen_bauen.py` schreibt ohne Angabe unmittelbar die versionierte Datei.** – Verworfen: Zieldatei als Pflichtangabe. – Es gibt nur dieses eine Ziel; ob sich etwas geändert hat, zeigt Git.

### Schritt 8 und Nachträge aus dem Prüfen

56. **Eine zweite Schreibweise des Ablageordners gilt nur für die Ordner, die das System selbst unter `/private` führt (`var`, `tmp`, `etc`).** – Verworfen: jeden Pfad auch mit und ohne `/private` davor gelten lassen (erste Fassung von Schritt 3). – Sonst zählte ein anderer Ort als „innen“. Aufgefallen ist das, weil ein Test des Kerns im Simulator andere Pfade vorfand als auf dem Mac.
57. **Der Hinweis mit „Rückgängig“ bleibt nach einem Fehlschlag auch dann stehen, wenn der Grund nicht vergeht (das Notizbuch ist inzwischen gelöscht).** – Verworfen: nach Art des Fehlers unterscheiden. – Die App kann nicht verlässlich wissen, ob ein Fehler vergeht; der Hinweis verschwindet nach seiner üblichen Zeit von selbst.
58. **Ein Prüflauf mit einem einzelnen roten Oberflächentest wird ganz wiederholt, auch wenn der Test einzeln besteht.** – Verworfen: den einzelnen Test nachholen und den Lauf als bestanden werten. – Verlangt ist ein grüner Lauf je Schritt; die Ursache (Nebenlast durch gleichzeitiges Bauen) ist abgestellt und steht als Regel in `CLAUDE.md`.
59. **`testDialogPickers` auf dem 11-Zoll-iPad bleibt, wie er ist.** – Verworfen: den Test oder die Farbauswahl jetzt ändern. – Der Fehlschlag tritt mit dem Stand `v0.6` genauso auf und gehört nicht zu den Befunden dieser Version; er steht unter „Bekannte Grenzen“ und ist ein Kandidat für das Backlog.

### Aus dem Auftrag (Abschnitt 10)

Nr. 1 bis 5 des Auftrags sind abgestimmt. Nr. 6 bis 10 hat der Auftrag ergänzt; sie gelten, solange niemand widerspricht:

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| A6 | Alle Befunde der Regel M10, nicht nur die zur Handschrift | Auswahl | gleiche Ursache, gleiche Tests |
| A7 | Nicht Lesbares nur ansehbar | Sicherungskopie anlegen und weiterschreiben | keine neue Datei der Ablage, kein Datenverlust |
| A8 | Eine Marke `v0.6.1`, ein Commit je Schritt | Marken je Schritt | Nachtrag, kein eigener Funktionsumfang |
| A9 | Handballenschutz verfeinern | Schwellen nur anheben oder Schutz abschalten | SW-62 ist abgenommen und bleibt |
| A10 | Übertragen erst nach Schritt 3 | sofort | das Repository ist öffentlich |

## Bekannte Grenzen

Die Grenzen je Schritt stehen dort. Darüber hinaus gilt für die Version als Ganzes:

- **Whiteboard:** Herauszoomen gelingt am Gerät erst nach kurzem Hineinzoomen in derselben Geste (SW-86, Test vom 28.12.2026).
- **Die Ursachen von SW-70 und SW-71 sind am Mechanismus belegt, nicht am Gerät.** Zu jeder Ursache gibt es einen Test, der am Stand von 0.6 scheitert und das gemeldete Verhalten zeigt. Der Test auf echten Geräten bestätigt das Verhalten auf Notizen und Mindmap, nicht die einzelne Ursache; der Simulator kennt weder Stift noch Auflagefläche. Das Abgleichprotokoll hält dafür fest, was der Handballenschutz verwirft und belässt.
- **Zusammenziehen mit zwei Fingern im Hochformat des iPads** lässt sich im Simulator nicht auslösen (das Testwerkzeug setzt die Finger an den Bildschirmrand). Belegt sind Aufziehen im Hochformat und beide Richtungen im Querformat.
- **Ordnerwechsel:** belegt mit Ordnern auf dem Gerät und der Nachbildung eines Anbieters, nicht mit einem echten Cloud-Anbieter. Das gilt auch für das Ende des Zugriffs auf den bisherigen Ordner.
- **„Noch nicht geladen“** ist durchgehend gegen die Nachbildung belegt. Wie lange ein echter Anbieter eine Datei schuldig bleibt, zeigt nur das Gerät.
- **Teilen einer exportierten Datei:** Die Datei wird entfernt, wenn das Teilen-Blatt schließt. Belegt ist, dass sie bis dahin vollständig lesbar ist. Ob jede empfangende App sie bis dahin übernommen hat, lässt sich im Simulator nicht prüfen.
- **Die Sperre verschlüsselt nicht.** Sie schützt den Blick in die App; die Dateien im Ablageordner bleiben lesbar. Das sagen jetzt auch die Einstellungen.
- **Farbauswahl im Oberflächentest auf dem 11-Zoll-iPad:** `testDialogPickers` findet dort nach dem Tipp auf „Eigene Farbe“ die Farbauswahl des Systems meist nicht (das Fenster des Stifts bleibt offen). Das ist keine Folge von 0.6.1: Mit dem Stand `v0.6` bestand der Test auf demselben Simulator einmal und scheiterte zweimal, mit Schritt 1 und dem Endstand scheiterte er jedes Mal. Auf dem 13-Zoll-iPad des Prüflaufs besteht er. Ob dahinter das Testwerkzeug, der Simulator oder die App auf kleineren iPads steht, ist nicht untersucht; „Eigene Farbe“ steht deshalb in der Prüfliste.
- **Unverändert aus 0.6:** alles, was dort unter „Bekannte Grenzen“ steht. 0.6.1 fügt keine Funktion hinzu und nimmt keine weg.

## Prüfliste für echte Geräte

**Am 28.12.2026 durchlaufen;** Ergebnis im Abschnitt „Test auf echten Geräten (28.12.2026)“.

Ergänzt die Prüfliste am Ende der Entwicklungsdokumentation 0.6. **Vor dem Test das Abgleichprotokoll einschalten** (Einstellungen › Abgleich): Es hält fest, was der Handballenschutz verwirft und belässt und was im Hintergrund scheitert. Auswertung danach mit `Werkzeuge/Pruefung/protokolle_pruefen.py --werte`.

1. **Zoomen (SW-71):** im Notizblatt hinein und hinaus, mit Daumen und Zeigefinger, mehrfach hintereinander – der Zoom bleibt stehen. Ebenso auf dem Whiteboard. Auf dem iPad auch im Hochformat zusammenziehen.
2. **Blättern (SW-70):** mit dem Finger vor und zurück, auch nach längerem Schreiben, nach dem Zoomen und nach dem Ruhezustand. Auch mit dem Daumen im Bogen.
3. **Aufgelegte Hand (SW-62 bleibt):** mit aufgelegter Hand schreiben – das Blatt bleibt stehen, es entstehen keine Striche der Hand. Die Hand neben das Blatt auf eine Leiste legen und schreiben: Das Blatt springt nicht an eine frühere Stelle.
4. **Vorhandene Notizbücher** mit Bildern und PDF-Seiten öffnen: Alle Bilder sind da (SW-75).
5. **Notiz zu einem Notizbuch hinzufügen und „Rückgängig“** (SW-77).
6. **PDF exportieren und an eine andere App teilen** – Mail, AirDrop und „In Dateien sichern“: Die Datei kommt vollständig an (SW-79).
7. **Ordner wechseln (SW-76):** in den Einstellungen einen anderen Ordner beim Cloud-Anbieter wählen, während eine Notiz kurz zuvor geändert wurde. Danach: Alle Notizen sind im neuen Ordner, der alte ist unverändert; zurückwechseln gelingt.
8. **Großes PDF als Seiten (SW-80):** ein PDF mit sehr großen Seiten (Plan, Poster) als Seiten einfügen und hineinzoomen – die App bleibt bedienbar.
9. **Hinweis zur Sperre (SW-81):** Einstellungen › Sperre zeigt den Satz zu den Dateien im Ablageordner, auf Deutsch und Englisch.
10. **Bild auf einem zweiten Gerät (SW-78):** auf dem iPad ein Bild einfügen, die Notiz auf dem iPhone geöffnet lassen – das Bild erscheint dort von selbst, ohne die Notiz neu zu öffnen.
11. **Eigene Farbe:** im Fenster eines Stifts auf „Eigene Farbe“ tippen – die Farbauswahl des Systems erscheint, die gewählte Farbe steht danach vorn im Farbspeicher (auf einem 11-Zoll-iPad und einem größeren).
12. **Nach dem Test:** Protokoll auswerten. Erwartet: keine Einträge „verworfen“ während des Zoomens und Blättern; Einträge „belassen“ zeigen, wie groß die Finger aufliegen; Einträge der Art `fehler` nennen, was im Hintergrund gescheitert ist.
