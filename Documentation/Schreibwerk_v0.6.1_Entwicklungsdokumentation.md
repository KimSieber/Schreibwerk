# Schreibwerk v0.6.1 – Entwicklungsdokumentation

Stand: 25.12.2026. Version 0.6.1 (Build 16) ist eine reine Stabilitätsversion nach `Documentation/Schreibwerk_v0.6.1_Auftrag.md`: zwei Fehler aus dem Test von 0.6 (SW-70, SW-71) und die Befunde aus dem Code-Review vom 25.12.2026 (SW-74 bis SW-82). Neue Funktionen gibt es nicht. Die Formatversion bleibt 1, es kommt keine Datei der Ablage hinzu.

Das Dokument endet mit der Tabelle der Review-Befunde, den Entscheidungen zur Bestätigung, den bekannten Grenzen und der Prüfliste für echte Geräte.

## Schritte

| Schritt | Inhalt | Stand |
|---|---|---|
| 1 | Zoomen und Blättern mit dem Finger (SW-71, SW-70) | fertig |
| 2 | Unlesbare Handschrift bleibt erhalten (SW-74) | offen |
| 3 | Namen von Anhängen und Grenze der Ablage (SW-75) | offen |
| 4 | Ordnerwechsel und „Rückgängig“ (SW-76, SW-77) | offen |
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
