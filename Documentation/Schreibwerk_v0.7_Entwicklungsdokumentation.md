# Schreibwerk v0.7 – Entwicklungsdokumentation

Stand: 01.01.2027. Alle sieben Schritte des Auftrags `Documentation/Schreibwerk_v0.7_Auftrag.md` sind umgesetzt und im Simulator geprüft; keiner wurde ausgelassen. Der Test auf echten Geräten steht aus (Prüfliste am Ende).

## Schritte

| Schritt | Inhalt | Stand |
|---|---|---|
| 0 | Auftrag und Dokumente übernehmen, Protokoll auswerten | fertig |
| 1 | Fehler: Herauszoomen auf dem Whiteboard, Stiftleiste mit dem Stift, `testDialogPickers` | fertig |
| 2 | Runde Stiftpalette | fertig |
| 3 | Bedienzeile und Übersicht von Whiteboard und Mindmap nach oben | fertig |
| 4 | Ablage: Zugriffe über den Dienst, Prüfung nur beim Öffnen | fertig |
| 5 | Notizbuch: mehrere Seiten auswählen, weicher Übergang beim Blättern | fertig |
| 6 | Auftragsliste: eine Zeile je Auftrag, Spalten je Wochentag | fertig |
| 7 | Beschreibung des Dateiformats, Abschluss | fertig |

## Schritt 0 – Vorab

- Auftrag und gekürzte `CLAUDE.md` sind übernommen; Gesamtkonzept und Entwicklungsdokumentation 0.6.2 stehen auf dem Stand der Einreichung (29.12.2026).
- Die zwei Ausnahmen der Schichtung (`FileTransfer`, `WerkTheme`; Befund `A4-6e9ba8c1`) stehen jetzt auch im Gesamtkonzept, Abschnitt 4.1.
- Die Gegenprobe zum Dateiformat läuft zusätzlich gegen den Kern der Marke `v0.6.2`.
- **Protokoll der echten Ablage:** Es gibt keine Einträge ab dem 29.12.2026, nur die bekannten Tage 18. und 19.12.2026. Für die Fehler in Schritt 1 liegen deshalb keine Aufzeichnungen der Art „beruehrung“ vor; sie sind aus Quelltext und Tests zu klären.

## Schritt 1 – Fehler

### Herauszoomen auf dem Whiteboard (SW-86)

> **Nachtrag vom 01.01.2027:** Der Test am Gerät (Build 18) zeigte den Fehler weiter, auf Whiteboard und Mindmap. Die hier beschriebene Grenze war eine Ursache im Simulator, nicht die am Gerät: Dort verwirft der Handballenschutz weit gespreizte Finger (Ansatz 2 der Tabelle unten, damals „nicht belegt“). Version 0.7.1 behebt das; Befund, Messwerte und Lösung stehen in `Schreibwerk_v0.7.1_Entwicklungsdokumentation.md`. Die Änderung an der Zoomgrenze bleibt.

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

## Schritt 4 – Ablage

### Alle Zugriffe über den Dienst (SW-84; `A4-40a5e463`)

- `LibraryService` gibt die Ablage nicht mehr heraus. Wer liest oder schreibt, übergibt den Zugriff an `perform` oder – für lange Übertragungen neben den übrigen Zugriffen – an `transfer`; beide warten am Tor (`StorageGate`), solange die App im Hintergrund ist. Ohne den Dienst zu durchlaufen sind nur Angaben erreichbar, die keine Datei der Ablage berühren: Pfade, das Protokoll im Speicher, zurückgehaltene Striche und der Vermerk entfernter Striche auf dem Gerät.
- Das Abgleichprotokoll nimmt Vorgänge weiter überall auf, schreibt sie aber über den Dienst, abseits des Hauptthreads und durch das Tor.
- `PDFLibrary` überträgt über `transfer`. **Ausnahmen, beide außerhalb der Ablage:** `OwnSketchModel` liest den Ordner für eigene Vorlagen selbst (der Übungsstand läuft über den Dienst), und `PDFFiles` liest die vom Nutzer gewählte PDF-Datei, bevor sie in die Ablage kommt.
- `StorageGatewayTests` hält am Quelltext fest, in welchen Dateien ein Dateizugriff entstehen darf: beim Start der App, beim Einrichten des Abgleichs und an den zwei genannten Stellen. Eine weitere Stelle lässt den Test scheitern, eine Ausnahme ohne Bedarf auch.
- Die Nachbildung eines Anbieters (`ProviderDouble`) liegt in einem eigenen Ziel für Tests (`SchreibwerkKernTestSupport`) und nicht mehr im ausgelieferten Kern (`M1-09b89f7d`).

### Prüfung nur noch beim Öffnen (SW-83)

**Was entfällt:** die regelmäßige Abfrage (`PollPlan`, `PollClock`), die Beobachter auf den Ordnern (`NoteWatcher`) und die Meldungen zwischen ihnen und den Modellen (`M1-19fab321`). Die drei Dateien sind entfernt; was von ihnen bleibt, steht in `SaveDelay` (Kern: wie lange ein eigener Stand ungespeichert bleibt) und `DeviceActivity` (Stromsparmodus, Schreibpausen).

**Was gilt:**

| Anlass | Geprüft wird |
|---|---|
| Start der App und Rückkehr in die App | die Bibliothek; ein dabei offenes Dokument einmal, samt Auftragsliste |
| Öffnen eines Dokuments (Notiz, Notizbuch, Whiteboard, Mindmap, PDF-Dokument) | das Dokument |
| Schließen eines Dokuments, Herunterziehen in der Bibliothek | die Bibliothek |

- **Schließen eines Dokuments** heißt: Geprüft wird, sobald sein letztes Sichern beendet ist (`LibraryModel.documentClosed`), nicht schon, wenn die Bibliothek wieder erscheint. Die Prüfung findet so den eigenen Stand sofort; eine Nachschau bringt nur noch, was ein anderes Gerät geändert hat.
- **Rückkehr** heißt: Die App wird wieder aktiv – nach dem Hintergrund, aber auch nach dem App-Umschalter oder der Mitteilungszentrale.
- **Nachschau:** Ein Anbieter liefert verzögert: Das Auffrischen stößt ihn an, das Neue liegt erst Sekunden später da (Testabend vom 18.12.2026). Nach jeder dieser Prüfungen wird deshalb noch zweimal nachgesehen, nach 5 und nach weiteren 10 Sekunden, danach nicht mehr (`StorageCheck`). Ohne die Nachschau erschiene ein frisch geänderter Stand oft erst beim zweiten Öffnen.
- **„Wird geladen …“** und der erneute Versuch bleiben; er endet, sobald geladen ist. Die vier Kopien sind ein Typ (`RetryLater`, `M2-ff609df7`).
- **Speichern** vergleicht wie bisher mit dem Stand, den das Gerät kennt, frischt die Ablage dafür aber nicht mehr auf.
- **Zeitwerte** stehen in einem Wert (`StorageTiming`), den die Modelle beim Anlegen bekommen und den Tests übergeben. Aus veränderlichen statischen Größen sind übergebene Werte geworden (`A4-df5defa9`): die Zeitwerte des Abgleichs in Editor, Notizzetteln, Fläche und Mindmap, PDF-Ansicht, Bibliothek und „Zeichnen lernen“, die Wartezeit der Miniatur (`BoardModel`), die Nachschau der Abgleichprüfung (`SyncProbeModel`) und der erneute Versuch der Vorschaubilder (`PagePreview`, `CoverPreview`). Nicht berührt und deshalb unverändert ist die Dauer des Hinweises zur Formenerkennung (`ToolboxStore.shapeHintDuration`).

**Regeln für Konflikte**, im Kern und dort getestet:

1. Je Datei gilt die letzte Änderung (`ConflictMerge`).
2. Handschrift wird strichweise zusammengeführt; der Vermerk entfernter Striche und „nicht lesbar“ gelten unverändert.
3. Eine Löschung gilt, außer das Gelöschte wurde danach hier geändert (`DeletionRule`): Dann bleibt das Dokument oder die Seite erhalten. Verglichen wird in ganzen Sekunden; bei Gleichstand bleibt es erhalten. Ist der Zeitpunkt der Löschung nicht bekannt, weil die Dateien fort sind, zählt nur, was hier noch nicht geschrieben ist.
4. Konfliktkopien werden beim Lesen nach denselben Regeln aufgelöst. Eine Seite, die nur die ältere Beschreibung nennt, kommt nur zurück, wenn ihr Ordner noch da ist – `notiz.json` nennt nie eine Seite, die es nicht gibt.
5. Einen Hinweis gibt es nur, wenn das offene Dokument woanders gelöscht und hier nicht geändert wurde; es schließt dann beim nächsten Speichern oder bei der Rückkehr. Die bisherigen Meldungen „… bleibt es erhalten“ und der Hinweis auf eine woanders gelöschte Seite sind entfallen: Das Dokument bleibt ohne Meldung, die Seite verschwindet ohne Meldung.

### Zugriffe und Energiebedarf vorher und nachher (SW-65)

Gemessen mit `EnergyMeasureTests` auf dem iPad-Simulator, mit dem Stand der Marke `v0.6.2` und mit diesem Schritt: Zugriffe auf das Dateisystem und Prozessorzeit je Minute, Ablage mit 12 Dokumenten, darunter ein Notizbuch mit 12 beschriebenen Seiten. Die Messung beginnt fünf Sekunden nach dem Öffnen.

| Lage | 0.6.2 | 0.7 |
|---|---|---|
| Notiz offen und unberührt, erste Minute | 112 Zugriffe, 0,30 s | 56 Zugriffe (zwei Nachschauen zu je 28), 0,21 s |
| Notiz offen und unberührt, zweite Minute | nicht eigens gemessen; die Abfrage lief unverändert weiter | 0 Zugriffe, 0,11 s |
| Notiz beim Schreiben (fünf Sekunden schreiben, zwei Sekunden Pause) | 470 Zugriffe, davon 61 Auffrischen, 168 Auflisten und 9 Schreiben; 1,02 s | 65 Zugriffe: 56 Nachsehen und 9 Schreiben; 0,56 s |
| Bibliothek, erste Minute | 50 Zugriffe, 0,20 s | 162 Zugriffe (zwei Nachschauen zu je 81), 0,22 s |
| Bibliothek, zweite Minute | nicht eigens gemessen; die Abfrage lief unverändert weiter | 0 Zugriffe, 0,10 s |

Die Prozessorzeit einer Minute ohne jeden Zugriff (0,10 s) ist der Sockel des Testprozesses.

- **Offenes Dokument:** 0.6.2 fragte alle 15 Sekunden ab (im Stromsparmodus alle 30), solange das Dokument offen war. 0.7 sieht nach dem Öffnen noch zweimal nach und dann nicht mehr; ab der zweiten Minute gibt es keinen Zugriff.
- **Beim Schreiben:** 0.6.2 frischte bei jedem Speichern die Ordner über der Seite auf und listete sie. 0.7 sieht nur nach den Dateien der Seite und schreibt.
- **Bibliothek:** Eine Prüfung der Bibliothek frischt in 0.7 alle Dokumente auf einmal auf (81 Zugriffe bei 12 Dokumenten), 0.6.2 verteilte das reihum auf die Durchgänge (25 je Durchgang, alle 30 Sekunden). In die erste Minute fallen deshalb mehr Zugriffe als bisher, danach keine mehr.
- Was der Simulator nicht zeigt: den Strombedarf selbst und das Verhalten eines echten Anbieters. Die Messwerte im Abgleichprotokoll (`MetricLog`) bleiben erhalten; der Test im Ganztageseinsatz (SW-73) steht aus.

### Beim Prüfen gefunden

- **Speichern frischte doch auf (Fehler der App).** Das Ablegen des Vorschaubilds las den Stand der Seite über einen Weg, der die Ordner darüber auffrischt – fünfmal je Speichern. `StorageCheckTests.savingDoesNotRefresh` zählt die Zugriffe und schlug an. `LibraryStore.savePreview` vergleicht jetzt mit dem Stand, den das Gerät sieht.
- **Drei Tests der Fläche** erwarteten die Meldung „… bleibt es erhalten“, die es nach Regel 5 nicht mehr gibt. Sie prüfen jetzt, dass das Dokument offen bleibt und keine Meldung erscheint.
- **`testUnreadableInk`** wartete darauf, dass wieder lesbare Handschrift von selbst erscheint. Auf dem iPhone bestand er zufällig, weil das Neuschreiben in die Nachschau nach dem Öffnen fiel; auf dem iPad nicht. Der Test kehrt jetzt in die App zurück, wie die übrigen Tests zu Änderungen anderer Geräte.
- **Tipp im Kontextmenü der Bibliothek ging verloren (Fehler der App).** Im ersten ganzen Prüflauf dieses Schritts schlug `testAssignments` auf dem iPhone fehl: Der Tipp auf „Aufträge“ im Kontextmenü der Notizkarte kam nicht an, das Menü blieb offen. Ursache: Die Bibliothek prüfte, sobald sie wieder erschien – noch vor dem letzten Sichern der geschlossenen Notiz – und fand nichts. Erst die Nachschau fünf Sekunden später übernahm den eigenen Stand; ein in diesem Augenblick offenes Menü baut SwiftUI neu auf, und ein Tipp genau dann geht verloren. Eine Sonde stellte das nach (Tipp 5,3 bis 5,5 Sekunden nach dem Schließen: verloren, davor und danach nicht). Jetzt wird nach dem letzten Sichern geprüft; die Sonde verliert keinen Tipp mehr. Was bleibt, steht unter „Bekannte Grenzen“: Bringt eine Prüfung die Änderung eines anderen Geräts, während ein Menü der Bibliothek offen ist, kann ein Tipp in diesem Augenblick weiter verloren gehen.
- **Rückruf der Mindmap ohne Test.** Mit dem Nachlesen der Knoten (`MindModel.reload`) entfiel der einzige Test, der den erneuten Versuch nach einem abgebrochenen Schreiben der Mindmap auslöste; die Abdeckungsprüfung meldete die Funktion ohne Aufruf. `BoardSyncTests.mindPending` bricht jetzt ein Schreiben ab, wie es das System beim Wechsel in den Hintergrund tut (`ProviderDouble.writeInterrupted`), und prüft, dass die Änderung stehen bleibt und nachgeholt wird.
- **Tipp in einem Hinweis ging verloren (Verhalten des Systems, Test angepasst).** Im zweiten ganzen Prüflauf dieses Schritts schlug `testCoverImage` auf dem iPhone fehl: Der Tipp auf „OK“ im Hinweis „Diese Datei ist kein Bild …“ kam nicht an, der Hinweis blieb stehen. Die Bildschirmaufnahme zeigt den Tipp rund 0,2 Sekunden nach dem ersten Bild des Hinweises; nichts am Formular änderte sich in diesem Augenblick, und der Weg dorthin ist in diesem Schritt unverändert. Eine Sonde öffnete denselben Hinweis zwölfmal und tippte unterschiedlich früh: Tipps bis 0,5 Sekunden nach dem Erscheinen gingen verloren (2 von 2), ab 1,1 Sekunden kamen alle an (10 von 10). Ein Hinweis des Systems nimmt also keinen Tipp an, solange er einblendet; XCUITest wartet das meist von selbst ab, aber nicht immer. Alle Tipps in Hinweisen und Rückfragen laufen in den Oberflächentests jetzt über `tapInAlert`, das vorher eine Sekunde wartet (13 Tests); `testCoverImage` prüft zusätzlich, dass „OK“ den Hinweis schließt.
- **Ablage von 0.6.2 erzeugen:** `swift test` startet die Tests in einem Prozess ohne Bundle-Kennung; PencilKit bricht dort ab, sobald eine Zeichnung mit einem Strich entsteht. `altablage_erzeugen.sh` lässt den Kern der Marke deshalb über `xcodebuild test` schreiben.

### Tests

- Kern: `DeletionRuleTests` (jede Regel mit einem Fall für Notiz und für Fläche; eine gelöschte Seite kommt nicht als leerer Verweis zurück), `SaveDelayTests`, `ProviderTests`.
- App: `StorageCheckTests` – Prüfung und Nachschau enden, der erneute Versuch auch; **bei offenem Dokument gibt es danach keinen einzigen Zugriff** (gezählt für Notiz, Whiteboard und Bibliothek); Speichern frischt nicht auf. `StorageGatewayTests` (Quelltext; Übertragung und Protokoll warten am Tor), `NoteSyncModelTests`, `BoardSyncTests`, `SyncStateTests`.
- **Ablage von 0.6.2:** `OldStorageTests` öffnet eine Ablage, die der Kern der Marke `v0.6.2` geschrieben hat (`Werkzeuge/Pruefung/Altablage/v0.6.2`, erzeugt mit `altablage_erzeugen.sh`): Bibliothek, Notizbuch, Whiteboard, Mindmap und PDF-Dokument erscheinen vollständig, Ansehen ändert keine ihrer Dateien.
- Oberfläche: Was ein zweites Gerät ändert, stellen die Tests weiter von außen her; danach verlassen sie die App und kehren zurück (`leaveAndReturn`). `testTypedTextSurvives` prüft zusätzlich, dass ohne Anlass nichts geschieht: Eine Notiz, die woanders in den Papierkorb gelegt wird, bleibt ruhig, bis die App zurückkehrt. Angepasst sind `testDialogEditorNotices` (eine gelöschte Seite verschwindet ohne Hinweis), `testDialogLibraryError`, `testPDFCard` und `testUnreadableInk`.

## Schritt 5 – Notizbuch

### Mehrere Seiten auswählen (SW-66)

- „Auswählen“ im Kontextmenü einer Seite schaltet die Seitenübersicht um: Jede Seite zeigt oben rechts einen Kreis, die gedrückte einen Haken. Im Kopf stehen die Zahl der gewählten Seiten, die drei Aktionen und „Fertig“. Das gilt im Raster und in der Leiste, auf iPad und iPhone.
- **In neues Notizbuch kopieren oder verschieben:** die Seiten in ihrer Reihenfolge, mit allem Inhalt, nach den Regeln von `PageTransfer`; Einband und Papier wie beim Herauslösen einer Seite.
- **Löschen** fragt einmal nach, mit der Zahl der Seiten. Löschen und Verschieben lassen sich über den Hinweis zurücknehmen. Bis er verschwindet, liegt der Inhalt gelöschter Seiten im temporären Ordner des Geräts; ein Rest wird beim nächsten Start entfernt.
- Anhänge gelöschter Seiten (Bilder, PDF-Hintergründe) werden als Datei aufbewahrt und als Datei zurückgebracht (`FileAccess.fetch`, `importFile`), nie über den Arbeitsspeicher: Ein PDF-Hintergrund kann groß sein. Fehlt ein Anhang schon in der Ablage, lässt sich die Seite trotzdem löschen und zurückholen.
- Ist etwas noch nicht geladen, wird nichts geschrieben. Nicht lesbare Seiten bleiben beim Löschen und Verschieben stehen, und die Meldung sagt das; kopieren lassen sie sich.
- Sind alle Seiten gewählt, bleibt wie beim Löschen der letzten Seite eine leere Seite zurück. Die erzeugte Seite „Aufträge“ ist nicht auswählbar.

### Weicher Übergang beim Blättern mit dem Finger (SW-69)

**Ergebnis der Prüfung: umgesetzt.** Der Übergang arbeitet mit Bildern: Ein Bild der alten Seite gleitet hinaus, eines der neuen herein, darunter liegt schon die neue Seite in der einen PencilKit-Fläche. Er fängt keine Berührung ab. Ein Strich, der währenddessen beginnt, landet deshalb auf der neuen Seite; der Übergang endet dabei sofort. Gespeichert wird wie bisher vor dem Wechsel, am Speichern und an den Regeln aus SW-70 ändert sich nichts.

- Nur bei der Wischgeste, nicht bei Seitenleiste und Übersicht, und nur zwischen beschriebenen Seiten: Von und zu der erzeugten Auftragsliste wechselt die Ansicht wie bisher, weil sie keine PencilKit-Seite ist.
- „Bewegung reduzieren“ schaltet ihn ab.
- Das Bild der neuen Seite ist höchstens so breit wie die Ansicht (`PageTurnTransition.imageWidth`): Bei stark vergrößertem Blatt belegte es sonst mehrere hundert Megabyte.
- Wird nach dem Loslassen nicht geblättert – es gibt keine weitere Seite, oder das Speichern davor scheitert –, endet der Übergang sofort; nichts liegt über dem Blatt.

### Beim Prüfen gefunden

Die Vorläufe – alle Einzeltests, 26 betroffene Oberflächentests auf dem 13-Zoll-iPad und dem iPhone, neun davon auf dem 11-Zoll-iPad quer und hoch – zeigten drei rote Tests. Alle drei waren Mängel der Tests; an der App wurde dafür nichts geändert.

- **Einzeltest zum Übergang (`PageSelectionTests`).** Der Test legte die Ansicht in ein Fenster, das nie sichtbar war. Von einer Ansicht, die noch nie gezeichnet wurde, gibt das System kein Bild; `PageTurnTransition.begin` blättert dann ohne Übergang – so ist es gewollt, in der App steht das Blatt beim Loslassen immer auf dem Bildschirm. Der Test zeigt das Fenster jetzt, wartet auf das erste Zeichnen und belegt den Fall ohne Bild eigens.
- **`testEditorPagesAndText` und `testPageOverviewOrientation` auf dem 11-Zoll-iPad im Hochformat.** Beide setzten die Seitenleiste voraus, die es nach der unveränderten Regel nur im Querformat gibt (`PageOverview.layout`); im Hochformat ist die Übersicht ein Raster, das nach der Auswahl einer Seite dem Blatt weicht. `testEditorPagesAndText` prüft im Hochformat jetzt das Raster (`hasPageStrip`); `testPageOverviewOrientation` dreht selbst und beginnt deshalb immer quer. Im Querformat liefen beide vorher wie nachher.

### Tests

- Kern: `PageRemovalTests` (Entfernen, Zurücknehmen, Reihenfolge, noch nicht geladen, nicht lesbar, fehlender Anhang), `PageTransferTests` (mehrere Seiten).
- App: `PageSelectionTests` (Auswahl, Übergang samt Bildbreite), `PageTurnTransition` in den Tests der Zeichenfläche.
- Oberfläche: `testSelectPages`; der Helfer für das Kontextmenü einer Seite ist einer statt vier (`M2-0bd12661`). Zusätzlich auf dem 11-Zoll-iPad quer und hoch, je ohne Fehlschlag: `testSelectPages`, `testPageTurnWithFinger`, `testZoomAndPageTurnInTurns`, `testExtractPage`, `testAppendNoteToNotebook`, `testDialogPageOverview`, `testOverviewActsOnChosenPage`, `testPageOverviewOrientation`, `testEditorPagesAndText` (die beiden letzten im Hochformat nach der Anpassung).

## Schritt 6 – Auftragsliste des Notizbuchs

- **Eine Zeile je Auftrag (SW-67):** Zeichen und Text, bei Delegationen Empfänger und Text; zu langer Text wird am Ende gekürzt. Datum, Seite und Erledigungsvermerk stehen nicht mehr in der Zeile. Ein Tipp öffnet das Fenster des Auftrags; daraus führt „Zur Stelle in den Notizen“ auf die Seite.
- **Spalten Mo bis So (SW-55):** Aufträge haben rechts sieben Spalten unter der Überschrift „Erledigen geplant (Prio)“. Ein Tipp in eine Zelle öffnet ein kleines Menü mit 1, 2, 3 und „Leer“. Mehrere Tage sind möglich, erledigte Aufträge behalten ihre Einträge. Delegationen haben keine Spalten.
- Läuft ein Abschnitt über mehrere Listenseiten, steht seine Überschrift mit den Wochentagen auf jeder.
- Blatt, Miniatur und PDF zeichnet weiter derselbe Zeichner; im PDF stehen die Prioritäten mit.
- **Dateiformat:** Der Auftrag bekommt das zusätzliche Feld `weekPlan`; die Formatversion bleibt 1. Eine ältere Version erhält das Feld beim Schreiben. Das belegt die Gegenprobe mit allen Marken ab `v0.2`.
- Das Erhalten unbekannter Felder stand in fünf Typen je einmal; es ist jetzt ein Helfer (`M2-38aa7e14`).

### Beim Prüfen gefunden

Die Vorläufe – alle Einzeltests, elf betroffene Oberflächentests auf dem 13-Zoll-iPad und dem iPhone, drei davon auf dem 11-Zoll-iPad quer und hoch – zeigten einen roten Test und eine Warnung des Compilers.

- **`testListPage` fand die Einträge des Menüs einer Zelle nicht, auf allen Simulatoren.** Das Menü öffnete sich und zeigte „1“, „2“, „3“ und „Leer“; die Einträge trugen aber keine Kennung. Eine Sonde mit zusätzlichen Einträgen belegte den Grund: Einträge unter der Überschrift eines Menüs – hier der Wochentag – gibt das System ohne Kennung weiter, Einträge außerhalb des Abschnitts behalten sie. Die Überschrift bleibt, weil sie beim Tippen zeigt, für welchen Tag eingetragen wird; der Test spricht die Einträge über ihre Beschriftung an, innerhalb des Menüs. Die wirkungslose Kennung ist entfernt. Danach lief der Test auf allen vier Anordnungen ohne Fehlschlag.
- **Warnung in `ListPageTests`:** Ein Verweis auf eine Funktion des Hauptthreads stand in einer Prüfung außerhalb davon; er ist durch einen Aufruf ersetzt. Der Bau ist ohne Warnung.

### Tests

- Kern: `WeekPlanTests`, `AssignmentBookTests`, `BoardCompatTests`.
- App: `ListPageTests`.
- Oberfläche: `testListPage` (Spalten, Menü mit 1, 2, 3 und „Leer“, Schließen ohne Auswahl, Fenster des Auftrags mit Sprung zur Seite). Zusätzlich auf dem 11-Zoll-iPad quer und hoch, je ohne Fehlschlag: `testListPage`, `testAssignments`, `testDialogAssignmentWindow`.
- Gegenprobe zum Dateiformat (`altversion_pruefen.sh`) im Prüflauf: Ältere Versionen erhalten das Feld `weekPlan`.

## Schritt 7 – Beschreibung des Dateiformats, Abschluss

- **Dateiformat:** `Documentation/Dateiformat.md` beschreibt die Formatversion 1 an einer Stelle: jede Datei der Ablage mit Feldern, Typen und zulässigen Werten, die Regeln für unbekannte Felder und Dateien, und was ältere Versionen übergehen (SW-85, `A6-8076c78b`). Das Dokument ist unabhängig gegen den Kern gegengelesen und danach berichtigt (siehe „Beim Prüfen gefunden“).
- **Bilder einer Fläche:** Ungenutzte Bilder werden nur noch entfernt, wenn sich alle Elemente der Fläche lesen lassen – wie bei Notizen seit 0.6.1. Nicht im Auftrag; beim Gegenlesen gefunden.
- **Ungenutzter Code** aus dem Review ist entfernt (`M1-4f9eb5db`, `M1-03074b49`).
- **Version:** 0.7, Build 18 (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`). Eine Marke, `v0.7`, annotiert; Zwischenmarken gibt es in dieser Version nicht.
- **Dokumente:** Gesamtkonzept, `CLAUDE.md`, `README.md` und dieses Dokument stehen auf dem Stand von 0.7. In `CLAUDE.md` sind die vier Einträge zum laufenden Abgleich durch die Regeln von 0.7 ersetzt; die Planung der Version ist dort zur Zeile der Versionstabelle geworden.
- **Archiv:** Das signierte Release-Archiv entsteht aus der Marke `v0.7`; das Hochladen geschieht außerhalb.

### Beim Prüfen gefunden

`Documentation/Dateiformat.md` entstand vor den Schritten 4 bis 6 und wurde für den Abschluss unabhängig gegen den Quelltext gelesen. Pfade, Dateinamen, Felder, Typen und zulässige Werte stimmten; ungenau waren allgemeine Aussagen. Berichtigt und ergänzt sind:

- **Formatversion:** Die Aussage „eine Datei mit höherer Formatversion wird nie überschrieben“ gilt für Ablage, Ordner, Dokument, Seite und Auftrag. Bei Knoten, Form, Notizzettel und Übungsstand und beim Auflösen einer Konfliktkopie prüft der Kern die Version nicht. Das Dokument sagt das jetzt und nennt die Folge: Eine künftige Formatversion dieser Dateien braucht einen neuen Dateinamen oder Ordner. Am Kern ist dazu nichts geändert (Entscheidung 26).
- **Bilder** sind immer JPEG, nicht „das hinzugefügte Format“. **Abgeleitete Dateien** und das Protokoll stehen in einer Zeile, nicht eingerückt. **Ein Knoten und ein Notizzettel** haben keinen Ordner; beim Löschen verschwinden ihre bekannten Dateien. **Das Thema** einer kopierten Mindmap behält die Kennung des Originals. **`lesarten.json`** gibt es nur für die Erkennung aus den Strichen.
- **Konfliktkopien:** Eine lesbare Kopie tritt an die Stelle einer nicht lesbaren Datei; Übungsstand, Bild eines Knotens, `datei.pdf` und `vorschau.jpg` folgen eigenen Regeln; die Regel für Löschungen gehört zum Vergleich mit dem offenen Dokument, nicht zu den Kopien. Neu genannt ist die Einschränkung für künftige Dateinamen: Was wie die Kopie einer bekannten Datei heißt, wird als solche behandelt.
- Ergänzt: was gilt, wenn `id` und Dateiname nicht übereinstimmen; Vorgaben des Notizzettels; Grenzfälle von `weekPlan`; Kopfzeile und Zeitangaben des Protokolls; Einrichten eines Ordners ohne `schreibwerk.json`.

**Fehler der App, dabei gefunden und behoben:** Das Aufräumen ungenutzter Bilder einer Fläche (`removeUnusedBoardAttachments`) zählte nur die Verweise lesbarer Elemente. Ließ sich eine Datei in `Elemente/` nicht lesen – beschädigt, unvollständig angekommen oder von einer späteren Version –, galt ihr Bild als ungenutzt und wurde gelöscht. Bei Notizen schützt davor seit 0.6.1 eine Regel: Ist eine Seite nicht lesbar, wird nichts gelöscht. Dieselbe Regel gilt jetzt für Flächen. Der Fehler bestand seit 0.3 und gehört nicht zum Auftrag (Entscheidung 27). Test: `BoardStoreTests` – am alten Stand wurde das Bild gelöscht.

### Tests

- Kern: `BoardStoreTests` – ein nicht lesbares Element und eine Datei, die nicht zu ihrem Namen passt, schützen alle Bilder der Fläche; danach wird das ungenutzte Bild entfernt. Gegenprobe am alten Stand: zwei Fehlschläge, das Bild war gelöscht.
- Vorab: alle Einzeltests (564 App, 14 Erscheinungsbild, 415 Kern) und sieben Oberflächentests auf iPad und iPhone ohne Fehlschlag: `testBoard`, `testDialogBoard`, `testMindNodeImage`, `testToolbarOrderAndOverflow`, `testToolbarOverflowOnBoard`, `testSettingsAndAbout`, `testDialogSettings` (auf dem iPhone zwei davon übersprungen). Bau ohne Warnung.
- Dokumentationsprüfung 0 Lücken bei 4342 Funktionen; Dialogverzeichnis, Textprüfung und Datenschutz-Manifeste unverändert in Ordnung.

### Prüfläufe je Schritt

Jeder Schritt hat einen vollständigen, bestandenen Lauf von `Werkzeuge/Pruefung/pruefen.sh` auf iPad und iPhone; erst danach kam er auf `main`. Auf `main` lag nie ein halber Schritt: Gearbeitet wurde je Schritt auf einem eigenen Zweig, übertragen erst am Ende.

| Schritt | Einzeltests (App, Erscheinungsbild, Kern) | Oberflächentests | Abdeckung iPad / iPhone | Dateien | Lauf |
|---|---|---|---|---|---|
| 0 | 953 (542, 14, 397) | 87 | 98,4 % / 97,4 % | 190 | erster |
| 1 | 962 (546, 14, 402) | 89 | 98,4 % / 97,5 % | 192 | zweiter |
| 2 | 970 (554, 14, 402) | 91 | 98,4 % / 97,5 % | 195 | zweiter |
| 3 | 970 (554, 14, 402) | 92 | 98,4 % / 97,3 % | 195 | erster |
| 4 | 977 (557, 14, 406) | 92 | 98,4 % / 97,3 % | 196 | dritter |
| 5 | 989 (563, 14, 412) | 93 | 98,4 % / 97,3 % | 199 | erster |
| 6 | 993 (564, 14, 415) | 93 | 98,4 % / 97,4 % | 200 | erster |
| 7 | 993 (564, 14, 415) | 93 | 98,4 % / 97,4 % | 200 | erster |

Auf dem iPhone sind 29 der Oberflächentests übersprungen (bis Schritt 1: 27; was den Stift oder die Stiftleiste der Notizen braucht); dazu kommen auf beiden Geräten die 8 Läufe für Bildschirmfotos, die nur auf Anforderung laufen. In jedem bestandenen Lauf: keine Datei unter 90 %, jede Funktion aufgerufen oder begründet ausgenommen (10 Ausnahmen, unverändert), Dialogverzeichnis, Dokumentations-, Text- und Vorlagenprüfung in Ordnung, Datenschutz-Manifeste ohne Mangel, Gegenprobe zum Dateiformat gegen die Versionen 0.2 bis 0.6.2 bestanden, Archiv (Release) ohne Warnung und ohne den Ausweis der Tests.

### Was die Prüfläufe gezeigt haben

Vier Läufe mussten wiederholt werden.

- **Schritt 1, Speichermangel:** Der erste Lauf wurde nach zwei Stunden abgebrochen, weil der Arbeitsspeicher des Rechners erschöpft war (vier Simulatoren liefen, der Auslagerungsspeicher war fast voll); bis dahin waren drei Oberflächentests rot, bei denen die Wirkung eines Tipps nicht rechtzeitig eintrat. Am selben Stand liefen die drei danach je dreimal auf iPad und iPhone, 18 von 18 ohne Fehlschlag, und der wiederholte Lauf bestand. Folge für die Arbeit: nie mehr als zwei Simulatoren zugleich, nach jedem Lauf alle herunterfahren, vor jedem Lauf den Speicher ansehen.
- **Schritt 2, ein verlorener Tipp im Menü der Mindmap:** `testMindmap` scheiterte auf dem iPad einmal: Der Tipp auf „Als Text kopieren“ kam im Menü an, die Auswahl brach aber ab, das Menü blieb offen. Nicht nachstellbar: derselbe Test sechsmal ohne Fehlschlag, dazu 72 Runden zweier Sonden. Der zweite Lauf bestand. Die wahrscheinliche Ursache zeigte sich erst in Schritt 4 (siehe „Bekannte Grenzen“).
- **Schritt 4, erster Lauf – Fehler der App:** `testAssignments` verlor auf dem iPhone einen Tipp im Kontextmenü einer Notizkarte, weil die Bibliothek den eigenen Stand erst fünf Sekunden nach dem Schließen übernahm und das offene Menü dabei neu aufgebaut wurde. Dazu meldete die Abdeckungsprüfung eine Funktion ohne Aufruf. Beides ist behoben (Schritt 4, „Beim Prüfen gefunden“).
- **Schritt 4, zweiter Lauf – Verhalten des Systems:** `testCoverImage` verlor auf dem iPhone den Tipp auf „OK“ in einem Hinweis. Ein Hinweis des Systems nimmt keinen Tipp an, solange er einblendet (Sonde: bis 0,5 Sekunden verloren, ab 1,1 Sekunden angekommen). Die Oberflächentests warten dort jetzt (`tapInAlert`).

Von den drei vereinzelt roten Tests dieser Version war damit einer ein Fehler der App, einer Verhalten des Systems und einer blieb ungeklärt. Keiner wurde als Eigenheit des Simulators abgetan, bevor die Ursache gesucht war.

Die Schritte 2 bis 7 entstanden, bevor Schritt 1 geprüft war, und wurden danach einzeln zum ersten Mal gebaut. Vor jedem ganzen Lauf liefen deshalb alle Einzeltests und die betroffenen Oberflächentests des Schritts vorab, bei den Schritten 1 bis 3, 5 und 6 zusätzlich auf einem 11-Zoll-iPad quer und hoch. Was sie zeigten, steht je Schritt unter „Beim Prüfen gefunden“.

### Stand am Ende

Letzter Prüflauf (Schritt 7, 01.01.2027): 993 Einzeltests (415 Kern, 14 Erscheinungsbild, 564 App) und 93 Oberflächentests bestanden, auf dem iPad alle 93, auf dem iPhone 64 (29 übersprungen). Zeilenabdeckung 98,4 % auf dem iPad-Simulator (47 868 von 48 652 Zeilen) und 97,4 % auf dem iPhone-Simulator (47 363 von 48 652), 200 Dateien, keine unter 90 %; 5970 Funktionen, 10 ohne Aufruf, alle als begründete Ausnahme. Dialogverzeichnis: 85 Dialoge mit 335 Bedienelementen an 81 Stellen im Quelltext, 7 Ausnahmen. Dokumentationsprüfung: 4342 Funktionen, 0 Lücken. Textprüfung: 469 von 469. Datenschutz-Manifeste: 0 Mängel. Gegenprobe zum Dateiformat gegen `v0.2` bis `v0.6.2` bestanden. Bau und Release-Archiv ohne Warnung; der Ausweis der Tests fehlt im Archiv.

Gegenüber 0.6.2: 40 Einzeltests und 6 Oberflächentests mehr, 10 Dateien mehr, 2 Dialoge und 15 Bedienelemente mehr.

## Befunde aus dem Code-Review

| Kennung | Inhalt | Schritt | Ergebnis |
|---|---|---|---|
| `A3-472a5ce2` | Annahme über die Zeichengesten von PencilKit an einer Stelle, mit Test | 2 | behoben |
| `A3-aa8d49fa` | Namen von Systemdialogen in den Oberflächentests an einer Stelle | 1 | behoben |
| `A4-40a5e463` | Zugriffe auf die Ablage am Dienst vorbei | 4 | behoben |
| `A4-6e9ba8c1` | zwei Ausnahmen der Schichtung | 0 | behoben: benannt in `CLAUDE.md` und Gesamtkonzept |
| `A4-df5defa9` | Zeitwerte als veränderliche statische Größe | 4 | behoben in neuem und berührtem Code; die übrigen Stellen bleiben, wie im Auftrag vorgesehen |
| `A6-8076c78b` | Beschreibung des Dateiformats | 7 | behoben |
| `M1-09b89f7d` | Nachbildung des Anbieters im ausgelieferten Kern | 4 | behoben |
| `M1-19fab321` | ungenutzter Code der Abfrage | 4 | behoben |
| `M1-4f9eb5db`, `M1-03074b49` | ungenutzter Code in zwei Tests | 7 | behoben |
| `M2-3c4448b8`, `M2-85090b8b` | Geste und Strich abbrechen | 2 | behoben |
| `M2-8eb674ce` | Verfolgung der Berührung viermal | 2 | behoben |
| `M2-1fd29153` | Helfer der Oberflächentests für die Palette | 2 | behoben |
| `M2-0bd12661` | Helfer der Oberflächentests für das Seitenmenü | 5 | behoben |
| `M2-ff609df7` | erneuter Versuch nach „noch nicht geladen“ viermal | 4 | behoben |
| `M2-38aa7e14` | unbekannte Felder erhalten | 6 | behoben |

Nicht eingeplant und unverändert offen: Aufteilen der großen Klassen, feste Werte, Swift 6 für die App, Datei- und Funktionsköpfe (Entwicklungsdokumentation 0.6.1, „Stand der übrigen Befunde“).

## Entscheidungen zur Bestätigung

Jede Entscheidung mit gewähltem Weg, verworfener Alternative und Grund. Sie gelten, solange nicht widersprochen wird.

### Schritt 1

1. **Die Zoomgrenze liegt bei drei Vierteln von „Alles zeigen“.** – Verworfen: Grenze genau auf „Alles zeigen“, nur mit Federn. – Auch von „Alles zeigen“ aus soll Zusammenziehen etwas bewirken.
2. **Kacheln werden weiter während der Zoomgeste nachgeladen.** – Verworfen: Nachladen erst nach der Geste. – Es bricht die Geste nicht ab; sonst blieben beim Verkleinern leere Flächen stehen.
3. **Ein Tipp in der Stiftleiste darf bis 20 Punkt rutschen, auch nach der Haltezeit.** – Verworfen: 8 Punkt nach der Haltezeit wie bisher. – Umgeordnet wird erst ab einer halben Knopfbreite; ein kürzerer Weg ist ein ungenauer Tipp.
4. **Ein Stift, der einen Knopf drückt, geht der Hand vor.** – Verworfen: jede verworfene Berührung sperrt alle Knöpfe. – Der Stift ist immer gewollt.
5. **`testDialogPickers` bleibt unverändert.** – Verworfen: Tipp im Test wiederholen. – Das verdeckte einen echten Fehler.

### Schritt 2

6. **Eine Form aus der Palette lässt das Werkzeug stehen und ist nicht gewählt.** – Verworfen: Wechsel in den Modus für Elemente wie im Menü. – Nach der Palette soll sofort weitergeschrieben werden.
7. **Die Einträge „Notizzettel“, „Rechteck“ und „Ellipse“ sind Symbole ohne Beschriftung.** – Verworfen: beschriftete Knöpfe. – Mit Beschriftung passt die Zeile im Hochformat nicht; VoiceOver nennt den Namen.
8. **Der Radierer sitzt in der Nabe.** – Verworfen: ein Platz im Ring der Stifte. – Dort steht er immer an derselben Stelle, unabhängig von der Zahl der Stifte.
9. **Auf Klebestreifen und Griff eines Zettels und auf einem nicht lesbaren Zettel öffnet ein langer Druck keine Palette.** – Verworfen: überall. – Dort wird nicht geschrieben.
10. **Auf dem Whiteboard hindert eine Form den langen Druck nicht mehr.** – Verworfen: die Regel von 0.6.2 belassen (kein langer Druck über einer Form). – Auf dem Blatt galt es schon so; eine Form liegt hinter der Handschrift, und nach dem Einfügen aus der Palette soll an derselben Stelle weitergearbeitet werden können.
11. **Unveränderte Handschrift eines Notizzettels ist kein Schritt für „Rückgängig“.** – Verworfen: jede Meldung der Schreibfläche als Schritt. – Ein abgebrochener Strich (langer Druck) nahm sonst „Wiederholen“ alles Zurückgenommene.
12. **Die Knotenebene der Mindmap hat eine leere Eingabefläche.** Nicht im Auftrag; beim Prüfen von Schritt 2 gefunden: Bei gewähltem Knoten rief ein Menü die Bildschirmtastatur auf, und sie verdeckte die halbe Fläche. – Verworfen: nur den Test anpassen und den Fehler ins Backlog geben. – Der Fehler stört die Bedienung, die Behebung ist dieselbe wie seit 0.6 beim Schreibstreifen der Lupe und ändert die Tasten einer angeschlossenen Tastatur nicht.

### Schritt 3

13. **Die Leisten am gewählten Knoten und Element bleiben unten.** – Verworfen: auch sie nach oben. – Sie erscheinen nur nach einer bewussten Wahl; oben wäre im Hochformat kein Platz.

### Schritt 4

14. **Nach jeder Prüfung wird noch zweimal nachgesehen, nach 5 und weiteren 10 Sekunden, danach nicht mehr.** – Verworfen: genau eine Prüfung; ebenso verworfen: weiter nachsehen, bis etwas kommt. – Ein Anbieter liefert den neuen Stand oft erst Sekunden nach dem Auffrischen; ein dauerndes Nachsehen wäre wieder die Abfrage, die entfallen soll.
15. **Nach dem Schließen eines Dokuments prüft die Bibliothek erst, wenn dessen letztes Sichern beendet ist.** – Verworfen: sofort prüfen, wenn die Bibliothek erscheint, und den eigenen Stand mit der Nachschau übernehmen. – So fand die erste Prüfung nichts, und die Nachschau baute fünf Sekunden später ein offenes Menü neu auf; ein Tipp ging dabei verloren.
16. **Die Meldungen „im Papierkorb“ und „gelöscht“ bleiben im Wortlaut; sie erscheinen nur ohne eigene spätere Änderung.** – Verworfen: neue Texte. – Die vorhandenen treffen zu.
17. **Eine woanders gelöschte Seite verschwindet ohne Hinweis.** – Verworfen: Meldung. – Der Auftrag sieht einen Hinweis nur für das ganze Dokument vor.
18. **Die Auftragsliste wird bei der Rückkehr in die App mitgelesen.** – Verworfen: nur die gezeigte Seite. – Sie zeigt sonst Aufträge anderer Seiten in altem Stand.

### Schritt 5

19. **Der Übergang beim Blättern gilt nicht zur und von der Auftragsliste.** – Verworfen: auch dort. – Sie ist eine erzeugte Ansicht ohne PencilKit-Fläche.
20. **Nicht lesbare Seiten lassen sich kopieren, aber weder löschen noch verschieben.** – Verworfen: auch nicht kopieren. – Kopieren übernimmt die Datei unverändert und verliert nichts.
21. **Der Inhalt gelöschter Seiten liegt bis zum Ende des Hinweises im temporären Ordner des Geräts.** – Verworfen: in der Ablage. – Dort müsste ihn ein anderes Gerät mit übertragen.

### Schritt 6

22. **Die Überschrift mit den Wochentagen wiederholt sich auf jeder Listenseite.** – Verworfen: nur auf der ersten. – Ohne sie sind die Spalten auf Folgeseiten nicht zuzuordnen.
23. **Auf dem iPhone sind die Zellen klein.** – Verworfen: eine eigene Darstellung für das iPhone. – Das Blatt lässt sich vergrößern, und Blatt und PDF bleiben gleich.
24. **Das Menü einer Zelle nennt den Wochentag als Überschrift.** – Verworfen: ohne Überschrift, damit die Einträge für Oberflächentests eine Kennung tragen. – Die Überschrift zeigt beim Tippen, für welchen Tag eingetragen wird; die Tests sprechen die Einträge über ihre Beschriftung an.

### Prüfen

25. **Tipps in Hinweisen und Rückfragen des Systems warten in den Oberflächentests eine Sekunde (`tapInAlert`).** – Verworfen: den Tipp wiederholen, wenn der Hinweis stehen bleibt. – Ein wiederholter Tipp verdeckte einen Hinweis, der sich wirklich nicht schließen lässt; die Wartezeit ist mit einer Sonde belegt.

### Schritt 7

26. **Dass die Formatversion bei Knoten, Form, Notizzettel, Übungsstand und beim Auflösen einer Konfliktkopie nicht geprüft wird, ist beschrieben und nicht geändert.** – Verworfen: die Prüfung jetzt ergänzen. – Die ausgelieferte Version 0.6.2 verhält sich ebenso; eine künftige Formatversion dieser Dateien muss deshalb ohnehin einen neuen Namen bekommen, und eine Änderung an fünf Lesewegen gehört nicht in den Abschluss. Kandidat für das Backlog.
27. **Das Aufräumen ungenutzter Bilder einer Fläche löscht nichts, solange sich ein Element nicht lesen lässt.** Nicht im Auftrag; beim Gegenlesen des Dateiformats gefunden. – Verworfen: nur beschreiben und ins Backlog geben. – Ein unvollständig angekommenes Element kostete sonst sein Bild, endgültig; die Regel gilt bei Notizen schon, die Änderung ist klein und mit Test belegt.

### Aus dem Auftrag (Abschnitt 12, Nr. 13 bis 18)

28. **Eine Marke `v0.7`, ein Commit je Schritt.** – Verworfen: Zwischenmarken `v0.6.x`. – 0.6.3 bleibt für eine Korrektur im App Store frei.
29. **Handschrift wird weiter strichweise zusammengeführt.** – Verworfen: auch hier „letzte Änderung gilt“. – Vorhanden, getestet, verliert nichts.
30. **Aktionen der Seitenauswahl stehen im Kopf der Übersicht.** – Verworfen: im Kontextmenü jeder Seite. – Ein Ort, immer sichtbar.
31. **Die erzeugte Seite „Aufträge“ ist nicht auswählbar.** – Verworfen: auswählbar. – Sie ist keine Seite der Ablage.
32. **Erledigte Aufträge behalten ihre Spalteneinträge.** – Verworfen: beim Erledigen leeren. – Kein selbsttätiges Ändern.
33. **Große Klassen bleiben, Neues steht in eigenen Typen.** – Verworfen: jetzt aufteilen. – Speichern und Abgleich laufen stabil.

## Bekannte Grenzen

- **Nur im Simulator geprüft.** Was nur echte Geräte zeigen – Stift, Auflagefläche der Hand, echter Anbieter, Ruhezustand –, steht in der Prüfliste unten.
- **SW-90 am Gerät:** Belegt sind zwei Wege, auf denen ein Tipp mit dem Stift verloren ging; ob am Gerät genau diese wirkten, zeigt erst die Abnahme.
- **Zoomen mit einem Finger auf einer Leiste:** Ein Finger, der auf einer Leiste aufsetzt, gehört der Leiste. Liegt einer der beiden Finger dort, zoomt die Fläche nicht.
- **Abgleich:** Eine Änderung von einem anderen Gerät erscheint in einem offenen Dokument erst nach der Rückkehr in die App oder nach erneutem Öffnen. Liefert der Anbieter später als 15 Sekunden nach dem Öffnen, ebenso.
- **Gleichzeitiges Bearbeiten** desselben Dokuments auf zwei Geräten wird nicht laufend abgeglichen; Handschrift beider Geräte bleibt beim nächsten Speichern oder Öffnen erhalten, bei allem anderen gilt je Datei die letzte Änderung.
- **Offene Menüs:** Ändert sich der Zustand, aus dem eine Ansicht mit offenem Menü gezeichnet wird, baut SwiftUI das Menü neu auf; die Einträge werden dabei kurz grau, und ein Tipp in diesen etwa 0,3 Sekunden geht verloren. Das Menü bleibt offen, ein zweiter Tipp wirkt. Seit Schritt 4 gibt es bei offenem Dokument keine regelmäßige Abfrage mehr, und die Bibliothek übernimmt den eigenen Stand sofort nach dem Schließen; der Fall ist damit seltener, aber nicht ausgeschlossen: Bringt eine Prüfung die Änderung eines anderen Geräts, während ein Menü offen ist, kann es weiter geschehen. Kandidat für das Backlog: Menüs in eigene Ansichten legen, die nur von dem abhängen, was sie zeigen.
- **`testMindmap`, einmal rot:** Der Fehlschlag im ersten Lauf zu Schritt 2 (Menü „Mehr“ der Mindmap) zeigte dasselbe Bild wie der später belegte Fall der Bibliothek; vermutlich derselbe Mechanismus, dort nicht nachgestellt.
- **Auftragsliste auf dem iPhone:** Die Zellen der Wochentage sind ohne Vergrößern kleiner als 44 Punkt.
- **Farbauswahl auf dem 11-Zoll-iPad:** Der frühere Fehlschlag von `testDialogPickers` ließ sich in dieser Version nicht herstellen (Schritt 1); geändert wurde nichts.
- **Zusammenziehen im Hochformat des iPads** prüfen die Oberflächentests nicht: XCUITest setzt einen Finger auf die Stiftleiste. Der Hauptlauf prüft im Querformat.
- **Formatversion einzelner Dateien:** Bei Knoten, Form, Notizzettel, Übungsstand und beim Auflösen einer Konfliktkopie wird sie nicht geprüft (`Documentation/Dateiformat.md`, Abschnitt 10).
- **Energiebedarf:** Gemessen sind die Zugriffe auf die Ablage im Simulator (Schritt 4). Den Verbrauch am Gerät zeigt erst der Test im Ganztageseinsatz (SW-65, SW-73).
- Geräte ohne Stift und Anbieter außer dem bisher geprüften sind weiter ungeprüft.

## Prüfliste für echte Geräte

Vorher in den Einstellungen das Abgleichprotokoll einschalten.

1. **Whiteboard:** mit weit gespreizten Fingern herauszoomen, mehrfach, aus verschiedenen Zoomstufen, auch direkt nach „Alles zeigen“; an der Grenze federt die Fläche.
2. **Stiftleiste:** mit dem Apple Pencil zehnmal nacheinander verschiedene Stifte wählen; jeder Tipp wirkt. Halten und Verschieben ordnet weiter um.
3. **Runde Stiftpalette** auf Blatt, Notizzettel und Whiteboard: öffnen per langem Druck, je einmal Stift, Farbe, Breite, Rückgängig, Radierer, Notizzettel, Rechteck, Ellipse, Auftrag – sie schließt jedes Mal, es bleibt kein Punkt zurück, danach lässt sich sofort schreiben.
4. **Notizzettel:** Strich schreiben, „Rückgängig“, langer Druck auf den Zettel – „Wiederholen“ in der Palette bringt den Strich zurück. **Whiteboard:** Ein langer Druck auf eine Form öffnet die Palette.
5. **Whiteboard und Mindmap mit aufgelegter Hand:** Bedienzeile und Übersicht oben lösen nichts aus.
6. **Mindmap:** einen Knoten wählen und das Menü „Mehr“ öffnen – die Bildschirmtastatur erscheint nicht. Mit angeschlossener Tastatur wirken bei gewähltem Knoten weiter Tabulator, Eingabe und Löschen. Nach einem Strich das Menü „Mehr“ mehrfach bedienen – jeder Tipp wirkt.
7. **Abgleich:** auf dem iPad schreiben, auf dem iPhone dasselbe Dokument öffnen – der Stand ist da. Auf dem iPhone offen lassen, auf dem iPad weiterschreiben, auf dem iPhone schließen und öffnen – der neue Stand ist da.
8. **Konflikt:** auf dem iPhone eine Notiz in den Papierkorb legen, die auf dem iPad offen ist und danach geändert wird – sie bleibt erhalten.
9. **Menü nach dem Schließen:** eine Notiz ändern, schließen, sofort das Kontextmenü ihrer Karte öffnen und nach etwa fünf Sekunden einen Eintrag tippen – der Tipp wirkt.
10. **Mehrere Seiten** auswählen, in ein neues Notizbuch verschieben, „Rückgängig“; mehrere Seiten löschen, „Rückgängig“.
11. **Blättern mit dem Finger** vor und zurück: Die Seiten gleiten ohne Ruckeln; unmittelbar danach mit dem Stift schreiben – der Strich steht auf der neuen Seite.
12. **Auftragsliste:** eine Zeile je Auftrag; ein Tipp auf die Zeile öffnet das Fenster; in den Spalten Prioritäten für mehrere Tage setzen und entfernen; auf dem zweiten Gerät erscheinen sie. Auf dem iPhone die Zellen nach dem Vergrößern treffen.
13. **Eigene Farbe** im Fenster eines Stifts auf dem 11-Zoll-iPad.
14. **Nach dem Test:** Protokoll auswerten (`Werkzeuge/Pruefung/protokolle_pruefen.py`).
