# Schreibwerk v0.7 – Entwicklungsdokumentation

Stand: 31.12.2026, in Arbeit. Auftrag: `Documentation/Schreibwerk_v0.7_Auftrag.md`.

## Schritte

| Schritt | Inhalt | Stand |
|---|---|---|
| 0 | Auftrag und Dokumente übernehmen, Protokoll auswerten | fertig |
| 1 | Fehler: Herauszoomen auf dem Whiteboard, Stiftleiste mit dem Stift, `testDialogPickers` | fertig |
| 2 | Runde Stiftpalette | fertig |
| 3 | Bedienzeile und Übersicht von Whiteboard und Mindmap nach oben | fertig |
| 4 | Ablage: Zugriffe über den Dienst, Prüfung nur beim Öffnen | offen |
| 5 | Notizbuch: mehrere Seiten auswählen, weicher Übergang beim Blättern | offen |
| 6 | Auftragsliste: eine Zeile je Auftrag, Spalten je Wochentag | offen |
| 7 | Beschreibung des Dateiformats, Abschluss | offen |

## Schritt 0 – Vorab

- Auftrag und gekürzte `CLAUDE.md` sind übernommen; Gesamtkonzept und Entwicklungsdokumentation 0.6.2 stehen auf dem Stand der Einreichung (29.12.2026).
- Die zwei Ausnahmen der Schichtung (`FileTransfer`, `WerkTheme`; Befund `A4-6e9ba8c1`) stehen jetzt auch im Gesamtkonzept, Abschnitt 4.1.
- Die Gegenprobe zum Dateiformat läuft zusätzlich gegen den Kern der Marke `v0.6.2`.
- **Protokoll der echten Ablage:** Es gibt keine Einträge ab dem 29.12.2026, nur die bekannten Tage 18. und 19.12.2026. Für die Fehler in Schritt 1 liegen deshalb keine Aufzeichnungen der Art „beruehrung“ vor; sie sind aus Quelltext und Tests zu klären.

## Schritt 1 – Fehler

### Herauszoomen auf dem Whiteboard (SW-86)

**Ursache, mit Test belegt: „Alles zeigen“ war zugleich die untere Grenze.** Die kleinste Zoomstufe war genau die, mit der der belegte Bereich in die Breite der Ansicht passt. Bei einem breiten Whiteboard liegt sie unter 25 % und fällt mit „Alles zeigen“ zusammen. Wer dort – oder nach dem Öffnen am gemerkten Ausschnitt – die Finger zusammenzieht, bewirkt nichts, und weil die Fläche nicht federte (`bouncesZoom = false`), gab es auch keine Rückmeldung. Wer zuerst etwas aufzieht, kommt von der Grenze weg und kann in derselben Geste wieder bis zu ihr verkleinern: genau das gemeldete Verhalten.

**Warum nicht in der Mindmap:** Ihr belegter Bereich ist klein. „Alles zeigen“ liegt dort weit über der Grenze von 25 %, und Zusammenziehen wirkt immer.

Beleg am Stand von 0.6.2 (iPad-Simulator, Whiteboard mit 22 beschriebenen Kacheln, rund 11 000 Punkt breit): „Alles zeigen“ steht bei 12 %, nach dem Zusammenziehen auf das 0,6-Fache weiter bei 12 %. Aus 100 % verkleinert dieselbe Geste dagegen sofort (100 → 62 → 38 → 23 %).

Die Ansätze des Auftrags einzeln:

| Ansatz | Ergebnis |
|---|---|
| 1 – Grenze ohne Rückmeldung | **trifft zu**, siehe oben. `min(minimumZoom, zoomScale)` hielt die Grenze nie höher als gewollt |
| 2 – Handballenschutz | nicht belegt: Blatt, Whiteboard und Mindmap fragen dieselben Regeln (`TouchGuard`, `HandBlocker`), und auf Blatt und Mindmap arbeitet der Zoom. Wie groß die Finger am Gerät aufliegen, zeigt nur das Protokoll |
| 3 – Wettstreit der Gesten | trifft nicht zu: Die Zoomgeste beginnt mit 1545 Punkt Abstand der Finger, und die Fläche folgt nach dem üblichen Mindestweg des Systems |
| zusätzlich geprüft – Nachladen während der Geste | Beim Verkleinern kommen Kacheln hinzu, und die Zeichnung wird mitten in der Geste neu gesetzt. Im Simulator bricht das die Geste nicht ab, auch nicht bei sehr langsamem Zusammenziehen (100 → 41 %, verlangt 40 %) |

**Lösung.**

- Die Grenze liegt bei drei Vierteln von „Alles zeigen“, höchstens bei 25 % (`BoardCamera.minimumZoom(occupied:viewSize:covered:)`). Sie rechnet die von Leisten bedeckten Ränder mit, wie „Alles zeigen“ es schon tat; vorher konnte sie bei hohen Whiteboards darüber liegen.
- An der Grenze federt die Fläche. Während der Geste und beim Zurückfedern bleibt die Grenze stehen (`applyMinimumZoom`); sonst wanderte sie mit den Fingern nach unten, und die Fläche kehrte nie zurück.
- Die kleine Übersicht folgt wie bisher jeder Änderung des Ausschnitts. Der Handballenschutz ist unverändert (SW-62, SW-71).

### Stiftleiste mit dem Stift bedienen (SW-90)

**Was belegt ist und was nicht.** Der Simulator kennt keinen Stift. Kurze Tipps, bei denen der Finger bis 19 Punkt rutscht, wählten den Stift dort auch am Stand von 0.6.2. Belegt sind zwei Wege, auf denen ein Tipp verloren ging; ob am Gerät genau diese wirkten, zeigt erst die Abnahme:

1. **Länger gedrückt und dabei gerutscht:** Lag die Spitze gut 0,35 Sekunden auf und rutschte sie 8 Punkt oder mehr, galt das als „gehalten und verschoben“: Der Stift wurde weder gewählt noch umgeordnet. Beleg am Stand von 0.6.2 (11-Zoll-iPad, volle Stiftreihe): Rutschen um 12 und 15 Punkt nach 0,3 Sekunden Ruhe wählt nicht.
2. **Rollen der Reihe:** Der Tipp wurde aus dem Verlauf der Geste „Halten und Verschieben“ abgeleitet und verworfen, sobald die rollbare Reihe irgendeine Phase außer „ruht“ meldete – auch „verfolgt eine Berührung“, also ohne dass gerollt wurde (`didScrollWhilePressed`). Das ist aus dem Quelltext belegt; im Simulator ging auf diesem Weg höchstens vereinzelt ein Tipp verloren (siehe „Farbauswahl auf dem 11-Zoll-iPad“).

**Zusätzlich gefunden – die übrigen Leisten:** Die Knöpfe der Seitenleiste, der Bedienzeile von Whiteboard und Mindmap, der Lupenleiste und des Übungsfelds lösen nur aus, wenn sie nicht die Hand gedrückt hat. Gefragt wurde nach der **letzten** Fingerberührung. Wer mit dem Stift tippt und dabei die Hand auflegt – sie berührt das Display oft erst nach der Spitze –, dessen Tipp wurde der Hand zugerechnet und verschluckt.

**Lösung.**

- Ob eine Berührung Tipp, Halten oder Rollen ist, entscheidet eine Regel im Kern (`PenPress`) mit allen Schwellwerten an einer Stelle: bis 20 Punkt Weg (eine halbe Knopfbreite) ein Tipp, darüber Rollen; Halten nach 0,35 Sekunden, solange die Spitze nicht weiter als 10 Punkt gerutscht ist. Auch ein angehobener Stift gilt bis 20 Punkt als nicht bewegt: Er behält seinen Platz, und Loslassen wählt ihn.
- Eine eigene Geste (`PenPressRecognizer`) meldet der Regel die Berührung; die rollbare Reihe kann sie nicht beenden. Umordnen (SW-29) und Rollen bleiben.
- Drückt der Stift einen Knopf, zählt der Tipp, auch wenn sich dabei die Hand auflegt (`HandGuard.penPress`). Schreibt der Stift auf einer Zeichenfläche, drückt die Hand wie bisher keinen Knopf.
- Durchgesehen sind alle übrigen Knöpfe: Radierer, Lasso, Textfelder, Formenerkennung, Finger, Lineal, Lupe, „Mehr“ und „Stift hinzufügen“ sind gewöhnliche Knöpfe und Menüs des Systems ohne eigene Geste; Seitenleiste, Bedienzeile, Lupenleiste und Übungsfeld waren vom zweiten Befund betroffen.

### Farbauswahl auf dem 11-Zoll-iPad (`testDialogPickers`)

**Ergebnis: Die App zeigt die Farbauswahl auf dem 11-Zoll-iPad; der frühere Fehlschlag lässt sich nicht mehr herstellen.**

- Eine Probe öffnet das Fenster eines Stifts und tippt auf „Eigene Farbe“, je achtmal quer und hoch, am Stand von 0.6.2 und am neuen Stand. Die Farbauswahl erschien in allen 31 Versuchen, in denen das Fenster des Stifts offen war.
- `testDialogPickers` bestand auf demselben Simulator dreimal am Stand von 0.6.2 und zweimal am neuen Stand (quer und hoch).
- In einem der 32 Versuche ging am Stand von 0.6.2 schon der Tipp auf den Stift verloren: Er war gewählt, sein Fenster blieb zu. Am neuen Stand kam das nicht vor. Ob das mit den früheren Fehlschlägen zusammenhängt – dort blieb das Fenster offen –, ist nicht belegt.

An App und Test wurde deshalb nichts geändert; ein wiederholter Tipp im Test würde einen echten Fehler verdecken. Die Farbauswahl steht in der Prüfliste für echte Geräte.

### Namen von Systemdialogen an einer Stelle (`A3-aa8d49fa`)

Die Oberflächentests stützen sich an einigen Stellen auf interne Namen des Systems (Dateiauswahl, Teilen-Blatt, Fotoauswahl, Farbauswahl, XCTest). Sie stehen jetzt in `SchreibwerkUITests/SystemNames.swift`, zusammen mit der Systemversion, auf der sie geprüft sind. Das Dialogverzeichnis löst sie dort auf.

### Tests

- Kern: `BoardViewTests` (Grenze unter „Alles zeigen“, mit bedeckten Rändern), `PenPressTests` (rutschender Tipp bis 20 Punkt, langsamer Tipp, Halten und Rutschen, Rollen, Umordnen, Abbruch).
- App: `BoardCanvasTests` (Federn), `PenPressGestureTests` (zehn rutschende Tipps zählen zehnmal, Haltezeit, zweite Berührung, Abbruch), `HandGuardTests` (`penPressesWithRestingHand`).
- Oberfläche: `testBoardZoomOut` (breites Whiteboard: aus 100 % in vier Runden, aus „Alles zeigen“ und an der Grenze, danach wieder vergrößern), `testPenTapWithSlippingTip` (volle Stiftreihe, 0 bis 15 Punkt Rutschen, kurz und über die Haltezeit). Beide scheitern am Stand von 0.6.2.
- Zusätzlich auf dem 11-Zoll-iPad quer und hoch: beide Tests, `testPenReorder` und `testDialogPickers`. `testBoardZoomOut` entfällt dort im Hochformat: XCUITest setzt die Finger in die Ecken der Fläche, und einer trifft die Stiftleiste. Das gilt auch am Gerät – ein Finger auf einer Leiste gehört der Leiste.

## Schritt 2 – Runde Stiftpalette

### Ein Weg, einen begonnenen Strich abzubrechen (SW-92; `M2-85090b8b`, `M2-3c4448b8`, `A3-472a5ce2`)

**Ursache.** PencilKit führt auf seiner Fläche zwei Zeichengesten, nennt aber nur eine. Nur das Notizblatt brach beide ab. Whiteboard, Mindmap und die Formenerkennung sperrten die genannte; die zweite konnte weiterzeichnen, und nach einem langen Druck oder einer erkannten Form blieb ein Punkt oder Strichrest zurück. Das Aus- und Einschalten einer Geste stand verstreut an vielen Stellen.

**Lösung.** `StrokeCancel.swift` enthält den einen Weg: `cancelCurrent()` für jede Geste, `cancelDrawing()` und `cancelInput()` für eine PencilKit-Fläche. Alle Flächen und die Formenerkennung nutzen ihn. Ein Test zählt die Zeichengesten einer frischen Fläche und schlägt an, wenn eine Systemversion die Annahme ändert. Die Zurück-Geste der Navigation wird über die typisierte Eigenschaft des Systems erreicht, nicht mehr über einen Textschlüssel.

**Beleg.** `StrokeCancelTests.bothGestures` beobachtet beide Zeichengesten und zählt, wie oft jede gesperrt wird. Am Stand von Schritt 1 sperrten der lange Druck auf dem Whiteboard und die Formenerkennung nur die genannte (gezählt 1 und 0), jetzt beide. Den zurückbleibenden Punkt selbst zeigt der Simulator nicht: `testDialogBoard` prüft seit 0.6, dass ein langer Fingerdruck keinen Punkt hinterlässt, und war am alten Stand grün. Belegt ist deshalb die Regel als Einzeltest; am Gerät prüft es die Prüfliste.

### Palette auf dem Notizzettel (SW-89; `M2-8eb674ce`)

**Ursache.** Den langen Druck kannten nur Blatt und Fläche; der Zettel verfolgte Berührungen mit einer eigenen, kürzeren Kopie ohne ihn.

**Lösung.** Die Verfolgung einer Berührung – ruhiges Strichende, Form am Stift, langer Druck, Tipp – liegt in einem Typ (`StrokeTracker`) für Blatt, Whiteboard und Mindmap, Schreibstreifen und Zettel; die vier Kopien sind entfernt. Ein langer Druck auf einen Zettel öffnet die Palette mit Stiften, Farben, Stärke, Rückgängig, Wiederholen und Radierer. Einträge der Seite fehlen dort.

**Beleg.** Am Stand von Schritt 1 öffnete ein langer Druck auf einen Zettel im Oberflächentest keine Palette; `testRingOnSlip` prüft es jetzt.

### Einträge und Schließen (SW-88, SW-91)

- Über der Scheibe stehen auf dem Blatt „Auftrag“ und „Delegation“, darunter „Notizzettel“, „Rechteck“ und „Ellipse“; auf dem Whiteboard nur die beiden Formen; auf Zettel, Mindmap und beim Üben keine Einträge. Der Radierer sitzt überall in der Nabe unter Rückgängig und Wiederholen. Alle Tippflächen sind mindestens 44 Punkt groß.
- Nach einem langen Druck entstehen Zettel und Form an dieser Stelle, mit den zuletzt benutzten Einstellungen. Ohne Stelle wartet der Eintrag auf einen Tipp, wie im Menü. Beide Wege nutzen denselben Code (`CanvasInsertion`).
- Die Palette schließt nach jeder Auswahl, bei der Stärke mit dem Abheben. Danach liegt nichts mehr über der Fläche.
- Der Platz der Palette richtet sich nach der Zahl der Einträge (`RingPlace`); sie bleibt am Rand vollständig sichtbar.

### Beim Prüfen gefunden

Drei Oberflächentests waren im ersten Lauf rot. Jeder zeigte einen Fehler der App; keiner wurde im Test umgangen.

- **Whiteboard, langer Druck über einer Form.** Auf dem Whiteboard verhinderte jede Form den langen Druck: Dort hindert ihn jedes Element, und seit 0.6 sind Formen Elemente (auf dem Blatt galt das für Formen nie). Nach „Rechteck“ aus der Palette öffnete sie sich an derselben Stelle nicht mehr. Jetzt hindert eine Form den langen Druck auch dort nicht; Textfelder und Bilder weiterhin. Test: `BoardCanvasTests.longPressOverShape`, `testDialogBoard`.
- **Notizzettel, „Wiederholen“ nach einem langen Druck.** Nach „Rückgängig“ auf einem Zettel nahm der nächste lange Druck „Wiederholen“ weg: Die Schreibfläche meldet den abgebrochenen Strich als Änderung ohne Unterschied, und daraus wurde ein Schritt. Auf dem Blatt trat das nicht auf. `SlipBoard.setDrawing` übergeht jetzt unveränderte Handschrift. Test: `SlipTests.sameDrawingIsNoStep`, `testRingOnSlip`.
- **Mindmap, Bildschirmtastatur beim Menü.** Bei gewähltem Knoten nimmt die Knotenebene Tasten an. Öffnete sich dann ein Menü, erschien die Bildschirmtastatur und verdeckte die untere Hälfte. Der Fehler bestand schon vor 0.7 (am Stand von Schritt 1 nachgestellt) und gehört nicht zum Auftrag; er fiel auf, weil `testDialogMindmap` einzeln gestartet scheiterte: Der Tipp neben das Menü traf die Tastatur. Im ganzen Prüflauf blieb er verborgen: Dort zeigte der Simulator an dieser Stelle keine Bildschirmtastatur – vermutlich, weil frühere Tests Tasten senden und er danach von einer angeschlossenen Tastatur ausgeht. Die Knotenebene hat jetzt eine leere Eingabefläche, wie seit 0.6 die Schreibflächen des Schreibstreifens der Lupe; die Tasten einer angeschlossenen Tastatur wirken weiter. Test: `testDialogMindmap` (prüft, dass keine Tastatur erscheint), `MindSheetTests`.

Dazu ein Fehler im Test, nicht in der App: `testListPage` scheiterte, wenn er als erster Test auf einem frisch gestarteten Simulator lief. Das Teilen-Blatt baute sich beim Tipp auf „Schließen“ noch auf, und das System nahm den Tipp nicht an (in der Aufzeichnung zu sehen). Der Helfer `exportedPageCount` wartet jetzt wie `closeShareSheet`, bis der Knopf an seinem Platz steht.

### Tests

- App: `StrokeCancelTests` (zwei Zeichengesten, beide werden abgebrochen, Abbruch auf jeder Fläche, `StrokeTracker`), `BoardCanvasTests.longPressOverShape`, `SlipTests.sameDrawingIsNoStep`, `MindSheetTests` (leere Eingabefläche), angepasst `ShapeHoldTests`, `SlipTests`, `LensViewTests`, `BoardCanvasTests`, `EditorCanvasTests`, `ViewRenderTests`, `ContentPopHoldTests`.
- Oberfläche: `RingTests`, `BoardTests`, `PracticePenTests` – auf Blatt, Zettel, Whiteboard, Mindmap und beim Üben jeden Eintrag einmal, die Palette schließt, es bleibt kein Punkt, danach wird sofort geschrieben. Die drei früheren Fassungen der Bedienung sind ein Helfer (`M2-1fd29153`).
- Zusätzlich auf dem 11-Zoll-iPad quer und hoch: `testRingOnSheet`, `testRingOnSlip`, `testToolbarLensAndRing`, `testDialogBoard`, `testPracticePens`, `testDialogMindmap`, `testSlipWriting` und `testFilledShapeOnBoard` – je acht von acht bestanden.

## Schritt 3 – Bedienzeile und Übersicht nach oben (SW-87)

**Ursache.** Auf dem Notizblatt liegt die Seitenleiste seit 0.6 unter der Stiftleiste; auf Whiteboard und Mindmap lagen Bedienzeile und kleine Übersicht noch unten, wo beim Schreiben die Hand aufliegt.

**Lösung.**

- Auf dem iPad steht unter der Stiftleiste eine Zeile: in der Mitte die Bedienzeile, rechts die Übersicht. Tippen und Ziehen in der Übersicht versetzen den Ausschnitt wie bisher. Auf dem iPhone bleibt alles unten.
- Der Hinweis beim Einfügen („Tippe auf die Stelle …“) steht neben der Bedienzeile, wenn zwischen den Rändern und der Übersicht mindestens 900 Punkt frei sind (13-Zoll-iPad quer), sonst darunter (11-Zoll-iPad, Hochformat). Er bekommt höchstens die Breite, die neben der Übersicht frei ist, und bricht um, statt unter die Übersicht zu geraten.
- Unten bleiben die Leiste am gewählten Knoten (`MindBar`) und die am gewählten Element oder an der gewählten Form (`ElementBar`). Sie teilen sich den Rand nicht mehr mit der Bedienzeile.
- Die Leiste einer Auswahl, die an der Handschrift hängt, weicht der Übersicht aus: links daneben, sonst darunter.
- „Zum Anfang“, „Alles zeigen“ und die Zoomgrenze rechnen mit den neuen bedeckten Rändern (iPad oben 176 statt 124 Punkt, unten 76 statt 88). Der Anfang der Fläche steht dadurch auf dem iPad 32 Punkt tiefer als bisher, in der Mitte des freien Bereichs.
- Eine Suchleiste haben Whiteboard und Mindmap nicht; Fundstellen der Bibliothekssuche werden dort nur markiert. Der Punkt des Auftrags trifft deshalb nichts.
- Dialogverzeichnis: Der Hinweis `hinweis.symbol` hat auf der Fläche jetzt zwei Stellen im Quelltext (iPad oben, iPhone wie bisher); Einträge und Bedienelemente sind unverändert.

### Beim Prüfen gefunden

Zwei Tests waren im ersten Lauf rot. Beide Male lag es am Test, nicht an der App.

- **`BoardCanvasTests.cameraOnLargeSurface`** rechnete die Lage des Anfangs nur gegen die Ränder des Fensters und ließ für die Leisten 12 Punkt Spielraum. Mit der Bedienzeile oben reicht das nicht mehr. Der Test rechnet jetzt gegen die bedeckten Ränder der Ansicht (`coveredEdges`) und lässt nur noch 2 Punkt zu.
- **`testResumeBoard` im Hochformat des 11-Zoll-iPads.** XCUITest setzt die Finger zum Zusammenziehen in die Ecken der Fläche; im Hochformat liegt dort die Stiftleiste, die die ganze Breite einnimmt (aus den aufgezeichneten Berührungen abgelesen: ein Finger auf der Stiftleiste, der andere zeichnete einen Strich). Das gilt seit jeher und ist bei `testBoardZoomOut` schon vermerkt; der Hauptlauf prüft im Querformat. Der Test lässt im Hochformat des iPads das Zusammenziehen aus und prüft alles Übrige.

### Tests

- App: `InkSelectionViewTests` (Ausweichen der Auswahlleiste), `BoardCanvasTests.cameraOnLargeSurface` (Anfang in der Mitte des freien Bereichs).
- Oberfläche: `testBoardBarsOnTop` – Lage quer und hoch, der Hinweis überdeckt nichts, Ziehen in der Übersicht versetzt den Ausschnitt; auf dem iPhone bleibt beides unten.
- Zusätzlich auf dem 11-Zoll-iPad quer und hoch alle 18 Oberflächentests, die Whiteboard oder Mindmap öffnen: `testBoard`, `testBoardBarsOnTop`, `testDialogBoard`, `testBoardZoomOut`, `testFilledShapeOnBoard`, `testMindNodeImage`, `testMindmap`, `testDialogMindmap`, `testRecognizedTextOnBoard`, `testResumeBoard`, `testSelectionOnBoard`, `testShapeOnBoard`, `testSketchSymbolOnBoard`, `testSketchSymbolInMindmap`, `testSymbolInkOnBoard`, `testToolbarOverflowOnBoard`, `testUndoOnBoard` und `testUndoInMindNode`. Quer 18 von 18 bestanden; hoch 17 bestanden, `testBoardZoomOut` wird dort übersprungen (Finger der Testgeste auf der Stiftleiste).
