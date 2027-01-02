# Schreibwerk v0.7.1 – Entwicklungsdokumentation

Stand: 02.01.2027. Version 0.7.1 (Build 19, Marke `v0.7.1`) ist ein Nachtrag zu 0.7 nach `Documentation/Schreibwerk_v0.7.1_Auftrag.md`. Er behebt einen Fehler: Herauszoomen mit zwei zusammengezogenen Fingern auf Whiteboard und Mindmap (SW-86). Das Dateiformat ist unverändert (Formatversion 1), es gibt keine neuen Dialoge und keine neuen Texte der Oberfläche.

**Was am Gerät belegt ist und was nur am Mechanismus:**

| Aussage | Beleg |
|---|---|
| Herauszoomen scheitert auf Whiteboard und Mindmap, Hineinzoomen arbeitet; im Notizbuch arbeitet beides | am Gerät (iPad, 0.7 Build 18, 01.01.2027) |
| Mit Handballenschutz „Aus“ arbeitet das Herauszoomen sofort | am Gerät |
| Gespreizte Finger setzen mit 42 bis 73 Punkt Halbmesser auf und werden verworfen | am Gerät: Abgleichprotokoll vom 01.01.2027 |
| Die Regel verwirft ein solches Fingerpaar, die Sperre verweigert Rollen und Zoomen | am Mechanismus: Einzeltests am Stand von `v0.7` |
| Das Zoomen des Notizblatts wartete nie auf die Sperre, das der Fläche schon | am Mechanismus: Sonde und Oberflächentest am Stand von `v0.7` |
| Mit den gemessenen Auflageflächen zoomt im Simulator das Notizblatt, das Whiteboard nicht – dasselbe Bild wie am Gerät | am Mechanismus: Oberflächentest am Stand von `v0.7` |
| Nach der Behebung zoomen Notizblatt, Whiteboard und Mindmap mit solchen Fingern in beide Richtungen | am Mechanismus: Einzeltests und Oberflächentest |
| Das Herauszoomen arbeitet am Gerät | **offen** – das zeigt erst die Abnahme (Prüfliste am Ende) |

Der Simulator misst keine Auflagefläche. Alle Tests geben die am Gerät gemessenen Werte vor; ob die Finger am Gerät in jeder Haltung so aufsetzen wie im Protokoll vom 01.01.2027, zeigt nur das Gerät.

## Befund

Auf Whiteboard und Mindmap lässt sich mit zwei zusammengezogenen Fingern nicht herauszoomen. Die Änderung aus 0.7 (untere Zoomgrenze bei drei Vierteln von „Alles zeigen“, Federn an der Grenze) war richtig und bleibt, traf aber nicht die Ursache am Gerät: Dort verwirft der Handballenschutz die Finger. Zum Herauszoomen setzen die Finger weit gespreizt und flach auf; zum Hineinzoomen setzen sie eng beieinander mit den Kuppen auf – deshalb scheitert nur die eine Richtung.

## Belege vom Gerät

Abgleichprotokoll des iPads vom 01.01.2027 (0.7, Build 18, iPadOS 27.2.1, Stufe „Normal“). Es enthält 31 Einträge der Art „beruehrung“ aus gut einer Minute (der Auftrag nennt 24; gezählt wurde für dieses Dokument neu). Das Protokoll wurde nur gelesen.

| Ergebnis | Grund | Halbmesser | Anzahl |
|---|---|---|---|
| verworfen | große Auflagefläche (beim Aufsetzen) | 42 pt | 9 |
| verworfen | große Auflagefläche (beim Aufsetzen) | 52 pt | 5 |
| verworfen | große Auflagefläche (beim Aufsetzen) | 63 pt | 3 |
| verworfen | große Auflagefläche (beim Aufsetzen) | 73 pt | 6 |
| verworfen | Auflagefläche gewachsen | 42 pt | 3 |
| belassen | Auflagefläche gewachsen, Geste läuft | 42 pt | 5 |

Was sich daraus ablesen lässt:

- **Die Werte liegen in Stufen von rund 10 Punkt** (42, 52, 63, 73). Die Schwelle der Stufe „Normal“ ist 35 Punkt (`PalmProtection.palmRadius`), die der Stufe „Stark“ 28 Punkt; die nächstkleinere Stufe des Geräts läge bei rund 31 Punkt. Ein flach aufgesetzter Finger liegt also immer über der Schwelle „Normal“.
- **Verworfen wird beim Aufsetzen.** 23 der 26 verworfenen Berührungen tragen den Grund „große Auflagefläche“. Die drei übrigen („gewachsen“) folgen 13 bis 65 Millisekunden auf einen Eintrag mit 73 Punkt: Der zweite Finger setzte klein auf und wuchs, während der erste schon verworfen war.
- **Paare liegen dicht beieinander.** Wo beide Finger einen Eintrag haben, liegen 1 bis 65 Millisekunden dazwischen – weit unter `TouchGuard.pairTime` (0,5 Sekunden).
- **Häufig steht nur ein Eintrag je Geste da** (Abstand zum nächsten rund eine Sekunde): Der eine Finger wurde beim Aufsetzen verworfen, der andere setzte klein auf und blieb zugelassen. Für die Sperre genügt das – sie gibt nur frei, wenn alle liegenden Berührungen zugelassen sind.
- **Nach der Folge der Lesezugriffe im selben Protokoll** war in den letzten beiden Durchgängen erst die Mindmap offen (10 Einträge, alle „verworfen“), dann eine Notizseite (8 Einträge, alle „verworfen“). Auf der Notizseite arbeitete der Zoom trotzdem, auf der Mindmap nicht.
- **„Belassen“** steht nur bei Fingern, die klein aufsetzten und in einer laufenden Geste wuchsen (Regel aus 0.6.1, SW-71).

## Ursache

### 1 – Die Regel kennt keine zwei Finger mit großer Auflagefläche (mit Tests belegt)

`TouchGuard.rejection(radius:at:)` verwirft einen Finger mit großer Auflagefläche beim Aufsetzen (`.palm`), ohne Ausnahme für zwei Finger. Wird der erste Finger verworfen, bleibt `HandBlocker` offen: Kommt der zweite, sind nicht alle liegenden Berührungen zugelassen; beim Abheben schlägt die Sperre an, Rollen und Zoomen der Fläche fallen für diese Geste weg. Setzt der kleine Finger zuerst auf, ist die Sperre sofort frei; ein danach aufsetzender großer Finger hält das Zoomen dann nicht mehr auf.

Belege am Stand von `v0.7`, vor jeder Änderung an der Regel:

- **Kern** (`TouchPairTests`): Alle 24 Paare – je zwei aus 42, 52, 63 und 73 Punkt in jeder Reihenfolge, dazu je ein kleiner Finger (20 Punkt) vor und nach einem großen – werden nicht als Geste zugelassen. 27 Tests der Berührungsregeln, 82 Beanstandungen; die Gegenfälle (Stift liegt auf, einzelner großer Kontakt, Stufe „Aus“) und alle vorhandenen Tests waren grün.
- **App** (`HandPairTests`): Die Sperre bleibt „wartend“ und endet „verweigert“ bei allen 20 Paaren, deren erster Finger groß aufsetzt (40 Beanstandungen); bei den vier Paaren mit dem kleinen Finger zuerst ist sie frei. Setzen beide im selben Augenblick auf, wartet sie ebenfalls.

### 2 – Das Zoomen des Notizblatts wartete nie auf die Sperre (mit Sonde und Oberflächentest belegt)

`HandBlocker.guardScrolling(of:)` ließ einmal, beim Anlegen der Ansicht, Rollen und Zoomen auf die Sperre warten (`require(toFail:)`), das Zoomen über `scrollView.pinchGestureRecognizer?`. Eine `UIScrollView`, die nicht zoomen kann, hat keine Zoomgeste. Die Vermutung des Auftrags trifft zu:

| Sonde am Stand von `v0.7` | Ergebnis |
|---|---|
| Frische `PKCanvasView` | keine Zoomgeste, Zoomgrenzen 1 bis 1 |
| Dieselbe nach dem Setzen der Grenzen | Zoomgeste vorhanden |
| Notizblatt nach dem Anlegen (`PageCanvasView`) | keine Zoomgeste, Grenzen 1 bis 1 |
| Notizblatt nach dem Laden einer Seite (`fitToWidth`) | Zoomgeste vorhanden, Grenzen 0,91 bis 5,11; **sie wartet auf keine andere Geste** |
| Rollgeste des Notizblatts | wartet auf die Sperre |
| Fläche nach dem Anlegen (`BoardCanvasView`) | Zoomgeste vorhanden, Grenzen 0,25 bis 4; Roll- und Zoomgeste warten auf die Sperre |

Dazu der Oberflächentest `testZoomWithFlatFingers` in drei Zuständen. Er gibt die Auflagefläche der Finger auf den Zeichenflächen vor (Schalter `-UITestFingerRadius`); die Gesten selbst sind echt und laufen durch die Sperre.

| Zustand | Notizseite, 52 pt | Whiteboard, 63 pt | Mindmap, 73 pt |
|---|---|---|---|
| A – Stand `v0.7` | zoomt: Blattbreite 1336 → 1797 → 1107 | zoomt nicht: 100 % → 100 % → 100 % | nicht erreicht |
| B – neue Anmeldung, alte Regel | zoomt nicht mehr: 1336 → 1336 | nicht erreicht | nicht erreicht |
| C – neue Regel und neue Anmeldung | zoomt: 1336 → 1797 → 1107; ein einzelner flacher Finger rollt nicht | zoomt: 100 % → 62 % → 38 %, danach wieder größer | zoomt: 100 % → 62 % → 38 %, danach wieder größer |

Zustand A zeigt im Simulator genau das Bild vom Gerät. Zustand B zeigt, dass die neue Anmeldung wirkt: Sobald auch das Zoomen des Blatts auf die Sperre wartet, scheitert es dort mit flachen Fingern ebenso. Der Unterschied zwischen Blatt und Fläche lag also allein im Zeitpunkt, zu dem die Zoomgrenzen gesetzt werden. Das erklärt auch, warum der Handballenschutz in 0.7 als Ursache ausschied: Die Regeln sind für Blatt und Fläche dieselben, der Zoom des Blatts hing aber nie an ihnen.

## Lösung

In der Reihenfolge des Auftrags: erst die Regel, dann die Anmeldung.

### Zwei Finger sind eine Geste (`TouchGuard`, Kern)

Setzt ein Finger auf, während genau ein anderer liegt, und liegen höchstens `pairTime` (0,5 Sekunden) zwischen beiden, bilden sie eine Geste – auch wenn einer oder beide so groß aufliegen wie eine Hand, in jeder Reihenfolge (`pairPartner`). Der zuerst verworfene Finger wird wieder zugelassen, so wie es die Regel für „Stift gerade abgehoben“ schon tat. Beide gelten als gewollte Geste (`markGesture`); eine danach wachsende Auflagefläche verwirft sie nicht mehr. Eine Obergrenze für die Auflagefläche gibt es beim Paar nicht.

Es bleibt (SW-62):

- **Solange der Stift aufliegt,** bewirkt keine Fingerberührung etwas, auch nicht zwei.
- **In der Sperrzeit nach dem Abheben des Stifts** (0,8 Sekunden, „Stark“ 3 Sekunden) gilt die neue Regel nicht: Zwei Fingerkuppen dürfen dort wie bisher, eine große Auflagefläche nicht. Die Hand, die sich nach dem Schreiben neu auflegt, sieht genau so aus – zwei große Kontakte kurz nacheinander.
- **Ein einzelner Kontakt mit großer Auflagefläche** bewirkt nichts, auch nicht, wenn der zweite Finger später als `pairTime` kommt.
- **Ein dritter großer Kontakt** gehört nicht zur Geste; die beiden Finger arbeiten weiter.
- **Setzt der Stift nach den Fingern auf,** enden Rollen und Zoomen; folgt er innerhalb der Rücknahmezeit (0,3 Sekunden, „Stark“ 0,6 Sekunden), kehrt die Fläche an die Stelle davor zurück. Das nimmt eine Fehlauslösung durch die Hand zurück.
- Stufe „Aus“: unverändert, jeder Finger wirkt. Schwellen, Sperrzeiten, Rücknahme und Stufen sind nicht geändert.

Neu nach außen: `admittedLarge` (Finger, die groß aufsetzten und als einer von zweien wirken) und `awaitsPartner(_:at:)` (ein einzelner großer Kontakt kann noch eine Geste werden) – beides für das Protokoll.

### Blatt und Fläche melden die Sperre gleich an (`HandBlocker`, App)

Die Sperre nennt dem System jetzt selbst, welche Gesten auf sie warten (`shouldBeRequiredToFail(by:)`, über `holdsBack`): die Roll- und die Zoomgeste der angemeldeten Fläche. Das System fragt bei jedem Erkennen neu. Damit ist gleich, wann eine Fläche ihre Zoomgeste anlegt; das einmalige `require(toFail:)` ist entfallen. Ein Test hält für Blatt und Fläche fest, dass Rollen und Zoomen auf die Sperre warten und andere Gesten nicht.

Folge für das Notizblatt: Sein Zoomen hängt jetzt wie das Rollen am Handballenschutz. Die Hand, die beim Schreiben mit zwei Kontakten aufliegt, kann das Blatt nicht mehr zoomen – bisher fing das nur die Rücknahme beim Aufsetzen des Stifts ab. Umgekehrt zoomt das Blatt mit flachen Fingern nur noch nach der neuen Regel (siehe „Bekannte Grenzen“).

### Protokoll (`HandGuard`)

- Wird ein Paar trotz großer Auflagefläche zugelassen, steht je groß aufgesetztem Finger ein Eintrag „belassen“ im Abgleichprotokoll: `große Auflagefläche, zwei Finger, <Halbmesser> pt`.
- Ein einzelner Kontakt mit großer Auflagefläche steht erst als „verworfen“ im Protokoll, wenn feststeht, dass er kein Paar wird: beim Abheben, nach Ablauf von `pairTime`, wenn der Stift aufsetzt oder wenn ein zweiter Finger zu spät kommt. So stehen beim Zoomen mit flachen Fingern keine Einträge „verworfen“ im Protokoll (Prüfliste, Punkt 5). Rollen und Ziehen einer gewachsenen Berührung enden weiter sofort; nur der Eintrag wartet.
- Die Einträge „gewachsen, Geste läuft“ (0.6.1) bleiben; ein Finger, der schon groß aufsetzte, bekommt keinen zweiten Eintrag.

### Zählung der Berührungen (`TouchObserver`)

Der Beobachter des Blatts zählte nur Berührungen, die beim Aufsetzen zugelassen waren. Ein Finger, der erst verworfen und mit dem zweiten wieder zugelassen wird, zählt jetzt mit. Sonst gälte der zweite als einzelner Finger, und mitten im Zoomen könnte ein langer Druck beginnen (runde Stiftpalette).

### Durchsicht der Flächen

| Fläche | Sperre für Rollen und Zoomen | Ergebnis |
|---|---|---|
| Notizblatt | ja | neue Regel, neue Anmeldung |
| Whiteboard, Mindmap | ja (dieselbe Ansicht) | neue Regel, neue Anmeldung |
| Schreibstreifen der Lupe | nein – rollt und zoomt nicht | unverändert; der Handballenschutz entscheidet dort nur, ob eine Berührung zählt |
| Zeichenfeld beim Üben | nein – rollt nicht | unverändert |
| PDF-Seite | nein – kein Stift, kein Handballenschutz | unverändert |
| Fenster der Lupe, Zeichen der Aufträge, Notizzettel, Knoten der Mindmap | fragen `HandGuard.accepts` | die neue Regel gilt dort von selbst: Ein zugelassenes Paar zählt als zwei Finger |

### Testschalter

`-UITestFingerRadius <Punkt>` gibt im Simulator die Auflagefläche der Finger auf den Zeichenflächen vor (`HandTouch.testRadius`). Er wird wie alle Testschalter nur über `TestArguments` gelesen und wirkt nur in Debug-Bauten; Knöpfe neben der Fläche behalten die Größe einer Fingerkuppe, damit sie auslösen. Am Gerät gilt immer die gemessene Auflagefläche.

## Tests

### Neu

- **Kern, `TouchPairTests`** (9 Tests): die 24 Paare; beide im selben Augenblick („Normal“, „Stark“); Stift liegt auf; einzelner großer Kontakt; zweiter Finger später als `pairTime` und genau an der Frist; dritter Kontakt; Stift folgt innerhalb und nach der Rücknahmezeit („Normal“, „Stark“); Stufe „Stark“ mit 30 Punkt; Stufe „Aus“.
- **App, `HandPairTests`** (10 Tests): Sperre mit den 24 Paaren; beide zugleich; Gegenfälle der Sperre; Anmeldung der Sperre für Blatt und Fläche; Notizblatt und Fläche – Zoom bleibt, Rückkehr, wenn der Stift rasch folgt; Protokoll; Zeitpunkt des Eintrags „verworfen“; Zählung der Berührungen; Testschalter.
- **Oberfläche, `testZoomWithFlatFingers`:** erst die Gegenprobe mit Fingerkuppen (Aufziehen, Rollen mit einem Finger), dann Notizseite mit 52, Whiteboard mit 63 und Mindmap mit 73 Punkt – Zusammenziehen und Aufziehen; ein einzelner flacher Finger rollt die vergrößerte Notizseite nicht. Nur iPad, nur Querformat (im Hochformat setzt XCUITest die Finger auf die Leisten).

### Vorhandene Tests, die angepasst wurden

Der Auftrag verlangt, die Tests zu SW-62, SW-70 und SW-71 unverändert zu lassen und jede Ausnahme zu begründen. Drei Stellen mussten sich ändern, jede nur in dem, was die neue Regel ausdrücklich anders will:

| Test | Änderung | Grund |
|---|---|---|
| Kern, `protectionStays` (SW-62) | Der zweite Finger kommt 0,6 statt 0,1 Sekunden nach dem großen Kontakt | Der Fall „großer Kontakt, 0,1 Sekunden später ein Finger: keine Geste“ ist genau der Fehler. Dass ein schon länger liegender großer Kontakt mit einem späteren Finger keine Geste wird, prüft der Test weiter |
| App, `clients` | Die Meldung „verworfen“ für einen einzelnen großen Kontakt wird nach dem Abheben erwartet, nicht beim Aufsetzen | Der Eintrag wartet, bis feststeht, dass kein zweiter Finger folgt. Dass Rollen und Ziehen sofort enden, prüft der Test weiter |
| App, `identifiers` (SW-70) | Dieselbe Verschiebung: „einmal vermerkt“ wird geprüft, sobald die Kennung wiederkommt | wie oben |

Drei weitere Tests, die mit dem Handballenschutz nichts zu tun haben, sind nach dem zweiten ganzen Prüflauf robuster gemacht („Beim Prüfen gefunden“). Alle übrigen Tests zum Handballenschutz sind unverändert grün, darunter `twoFingers` (zwei Finger nach dem Abheben des Stifts; eine große Auflagefläche zählt dort nicht) – deshalb gilt die neue Regel in der Sperrzeit nicht.

### Prüfläufe

Geprüft wurde in Blöcken von höchstens 30 Minuten unter der gemeinsamen Sperre des Rechners, erst auf dem iPad-, dann auf dem iPhone-Simulator, nie auf beiden zugleich. Ein ganzer Lauf von `Werkzeuge/Pruefung/pruefen.sh` dauert so rund sechseinhalb Stunden.

| Lauf | Stand | Ergebnis |
|---|---|---|
| Vorab | `v0.7` mit den neuen Tests | rot wie verlangt (Abschnitt „Ursache“) |
| Vorab | Behebung | alle Einzeltests, `testZoomWithFlatFingers`, `testBoardZoomOut` und zehn weitere Oberflächentests zu Hand, Finger, Lupe und Palette bestanden; ein Zeitmesswert unter Last (unten) |
| Erster ganzer Lauf | Behebung | alle Tests bestanden; nicht bestanden, weil die Abdeckungsprüfung eine Funktion ohne Aufruf meldete |
| Zweiter ganzer Lauf | dazu die Funktion ohne Aufruf entfernt | Abdeckung in Ordnung; drei Tests rot, die mit SW-86 nichts zu tun haben (unten) |
| Dritter ganzer Lauf | dazu die drei Tests robuster – Stand der Marke | bestanden (02.01.2027, 03:41 bis 10:12 Uhr) |
| Zusatzläufe, iPad 11 Zoll, quer und hoch | Stand der Marke | quer: alle acht bestanden (`testBoardZoomOut`, `testZoomWithFlatFingers`, `testPageTurnWithFinger`, `testZoomAndPageTurnInTurns`, `testSignWinsOverDrawing`, `testAssignmentWithFinger`, `testLensByTap`, `testPalmProtectionSetting`); hoch: sechs bestanden, die beiden Zoomtests übersprungen – XCUITest setzt die Finger dort auf die Leisten (bei `testBoardZoomOut` schon seit 0.7) |

**Prüfstand der Marke (dritter ganzer Lauf):** 1012 Einzeltests bestanden (424 Kern, 14 Erscheinungsbild, 574 App), auf beiden Simulatoren; 94 Oberflächentests auf dem iPad bestanden, auf dem iPhone 64 bestanden und 30 übersprungen (sie brauchen den Stift oder die Lupenleiste). Zeilenabdeckung 98,5 % auf dem iPad-Simulator (33 591 von 34 101 Zeilen) und 97,8 % auf dem iPhone-Simulator (33 343 von 34 101), 200 Dateien, keine unter 90 %; 5987 Funktionen, 10 ohne Aufruf, alle 10 als begründete Ausnahme geführt. Dialogverzeichnis 85 Dialoge mit 335 Bedienelementen, 7 Ausnahmen; Dokumentationsprüfung 4379 Funktionen, 0 Lücken; Textprüfung 469 von 469; Datenschutz-Manifeste 0 Mängel; Gegenprobe zum Dateiformat gegen `v0.2` bis `v0.6.2` bestanden; Bau und Release-Archiv ohne Warnung.

## Beim Prüfen gefunden

- **Funktion ohne Aufruf (erster ganzer Lauf).** `HandGuard.settle` sortierte die offenen Einträge mit einer eigenen Vergleichsfunktion. Sie lief nie: Es gibt nie zwei offene Einträge zugleich, denn ein einzelner großer Kontakt wird vermerkt, sobald er abhebt oder ein weiterer aufsetzt. Die Vergleichsfunktion ist entfallen (die Kennungen werden ohne sie sortiert), das Verhalten ist gleich.
- **Ordnerwechsel, Einzeltest `switchFails` (zweiter ganzer Lauf, iPhone) – Fehler des Tests.** Der erneute Versuch des Ordnerwechsels scheiterte mit „Die Datei ‚rahmen.json.sb-…‘ existiert nicht“. Das ist die Zwischendatei eines Schreibens im bisherigen Ordner, die beim Auflisten da war und beim Kopieren schon fort. Ursache: Der Test stellt einen Neustart nach, indem er eine zweite App auf demselben Ordner startet, während die erste weiterlebt. Die zweite erkennt im Hintergrund Text und schreibt ihn; die erste kopiert gleichzeitig. Im Gebrauch gibt es je Gerät eine App, und alle ihre Zugriffe laufen nacheinander über `LibraryService`. Sonde (Notiz mit 41 Seiten, Wechsel neben einer zweiten App): ohne Warten 2 von 40 Runden mit demselben Fehlerbild gescheitert, mit Warten 0 von 40. Der Test wartet jetzt, bis die zweite App fertig ist (`waitForIndexing`). An der App ist nichts geändert. Zur Kenntnis: Das Kopieren beim Ordnerwechsel verträgt keinen zweiten Schreiber auf der Quelle, der am Dienst vorbei arbeitet; es scheitert dann sicher – der bisherige Ordner bleibt, die Meldung nennt den erneuten Versuch.
- **Farbauswahl des Systems, `testDialogPickers` (zweiter ganzer Lauf, iPad) – Verhalten des Systems.** Der Tipp auf das Farbfeld „Eigene Farbe“ kam an, die Farbauswahl erschien nicht; dadurch blieben zwei Funktionen ohne Aufruf. Das Systemprotokoll des Simulators zeigt den Ablauf: Die Farbauswahl ist ein eigener Dienst des Systems (`ColorPickerUIService`), der beim ersten Gebrauch startet. Hier meldete er seine Anzeige 3,02 Sekunden nach der Anforderung bereit; genau 3,00 Sekunden nach der Anforderung hatte das System die Anzeige verworfen, ohne Meldung an die App. Sonde: Der Dienst wurde bei seinem Start 3,6 Sekunden angehalten – der erste Tipp öffnete nichts, der zweite die Farbauswahl. Der Test tippt jetzt ein zweites Mal, wenn die Farbauswahl nach 8 Sekunden nicht steht (`openSystemColorPicker`). Dasselbe Fehlerbild hatte der frühere Fehlschlag dieses Tests auf dem 11-Zoll-iPad, der sich in 0.7 nicht nachstellen ließ; dass dort dieselbe Ursache wirkte, liegt nahe, ist aber nicht belegt. An der App ist nichts geändert; am Gerät hieße derselbe Fall: noch einmal tippen.
- **Regler der runden Stiftpalette, `testDialogPenTools` (zweiter ganzer Lauf, iPad) – Fehler des Tests.** Der Test zog den Regler „Stärke“ von 60 auf 80 %, danach stand er weiter auf 60 %. Das Systemprotokoll zeigt: Der Zug bestand aus drei Bewegungen in 0,05 Sekunden; der Regler des Systems begann ihn und bekam vor dem Abheben keine weitere Bewegung. Ein bestandener Zug im selben Lauf (von 25 auf 80 %) hatte 14 Bewegungen. Der Test zieht jetzt weit – ab 50 % nach unten auf 20 %, sonst nach oben auf 80 % (`farSliderPosition`). An der App ist nichts geändert.
- **Zeitmesswert unter Last (Vorablauf).** `BoardEditorTests`, „Eine große erzeugte Fläche …“: Öffnen in 2,17 statt unter 2 Sekunden, während der Rechner durch fremde Programme stark belastet war (Last 15 bis 21). In der Wiederholung und in allen ganzen Läufen bestanden.
- **Rechenzeit.** Der zweite ganze Lauf lief langsamer als der erste (Einzeltests der App auf dem iPad: 408 statt 354 Sekunden), der dritte ebenso (407 Sekunden) – und bestand. Die Dauer allein erklärt die drei roten Tests also nicht; belegt sind die drei Ursachen je für sich (oben). Gemeinsam ist ihnen, dass der Ausgang an Bruchteilen von Sekunden hing; keiner war ein Fehler der App.
- **Arbeitsspeicher.** Vor dem ersten ganzen Lauf waren 8,8 GB ausgelagert, belegt von fremden Programmen. Nach der Regel für den Rechner wurde angehalten, bis der Speicher frei war.
- **Prüflauf in Blöcken.** Die Aufteilung des Prüflaufs in Blöcke unter einer gemeinsamen Sperre (`pruefen.sh`, `testbloecke.py`, `testblock.sh`, `abdeckung_vereinen.py`, `testdauer.json`, Abschnitt in `CLAUDE.md`) lag zu Beginn uncommittet im Projektordner und ist unverändert als eigener Commit übernommen; 0.7.1 hat nur die Dauer des neuen Oberflächentests in `testdauer.json` ergänzt.

## Entscheidungen zur Bestätigung

Jede Entscheidung mit gewähltem Weg, verworfener Alternative und Grund. Sie gelten, solange nicht widersprochen wird. Nr. 1 bis 3 stammen aus dem Auftrag (dort Nr. 3 bis 5).

1. **Blatt und Fläche bekommen dieselbe Anmeldung der Sperre; die Sperre nennt dem System selbst, wer auf sie wartet.** – Verworfen: das Notizblatt so lassen; die Anmeldung nach dem Setzen der Zoomgrenzen wiederholen. – Der Schutz beim Schreiben soll auf beiden gleich sein; eine Anmeldung, die vom Zeitpunkt abhängt, war die Ursache des Unterschieds.
2. **Keine Obergrenze der Auflagefläche für das Paar.** – Verworfen: Paare nur bis zu einer Größe zulassen. – Gemessen sind bis 73 Punkt; eine Fehlauslösung durch die Hand nimmt der Stift zurück.
3. **Ein einzelner flach aufliegender Finger bleibt verworfen.** – Verworfen: auch ihn zulassen. – Er ist von der Hand nicht zu unterscheiden.
4. **In der Sperrzeit nach dem Abheben des Stifts wird ein Paar mit großer Auflagefläche nicht zugelassen.** – Verworfen: die neue Regel auch dort. – Zwei große Kontakte kurz nach dem Abheben sind das Bild der Hand, die sich nach dem Schreiben neu auflegt; der vorhandene Test zu SW-62 verlangt es so. Folge: Wer innerhalb von 0,8 Sekunden („Stark“: 3 Sekunden) nach dem Schreiben mit flachen Fingern zoomt, bewirkt nichts – auf dem Notizblatt ging das bisher.
5. **Der Eintrag „verworfen“ für einen einzelnen großen Kontakt kommt erst, wenn feststeht, dass kein zweiter Finger folgt.** – Verworfen: sofort „verworfen“ und danach „belassen“. – Das Protokoll soll beim Zoomen keine verworfenen Berührungen nennen, die wirkten; sonst lässt sich die Abnahme nicht daran ablesen.
6. **Auch ein Finger, der klein aufsetzte und allein auf die Größe einer Hand wuchs, bildet mit einem rechtzeitigen zweiten Finger ein Paar.** – Verworfen: nur beim Aufsetzen verworfene Finger wieder zulassen. – Der Auftrag nennt jede Reihenfolge; ein flach aufgelegter Finger kann klein beginnen. Grenze siehe unten.
7. **Ein wieder zugelassener Finger zählt für langen Druck und Tipp als Berührung mit.** – Verworfen: Zählung wie bisher. – Sonst könnte beim Zoomen die runde Stiftpalette aufgehen.
8. **Ein Testschalter für die Auflagefläche im Simulator.** – Verworfen: nur Einzeltests. – Dass die echten Gesten der Fläche auf die Sperre warten, zeigt nur ein Oberflächentest; ohne ihn wäre Ursache 2 nicht zu belegen gewesen. Der Schalter wirkt nur in Debug-Bauten.
9. **Drei vorhandene Tests wurden angepasst** (Tabelle oben). – Verworfen: die Meldung „verworfen“ weiter sofort. – Siehe Nr. 5.
10. **Drei Tests außerhalb von SW-86 sind robuster gemacht; die App bleibt dort unverändert** (`switchFails`, `testDialogPickers`, `testDialogPenTools`; „Beim Prüfen gefunden“). – Verworfen: die roten Tests nur wiederholen; das Kopieren beim Ordnerwechsel in diesem Nachtrag ändern. – Die Ursachen sind belegt und liegen im Testaufbau oder im System; ein Test, der bei knapper Rechenzeit kippt, macht den Prüflauf unzuverlässig. Eine Änderung am Ordnerwechsel gehört nicht in einen Nachtrag zu einem Fehler der Gesten.

## Bekannte Grenzen

- **Ein einzelner flach aufliegender Finger rollt und blättert nicht.** Am Gerät gemessen: Flach aufgesetzte Finger liegen mit 42, 52, 63 oder 73 Punkt Halbmesser auf, die Schwelle ist 35 Punkt („Normal“) und 28 Punkt („Stark“). Mit der Fingerkuppe rollt und blättert ein einzelner Finger wie bisher. Nicht geändert, weil ein solcher Kontakt von der Hand nicht zu unterscheiden ist.
- **Der zweite Finger muss innerhalb von 0,5 Sekunden folgen,** wenn einer der beiden flach aufliegt. Auf dem Notizblatt zoomte bisher auch ein späterer zweiter Finger, weil dessen Zoomen nicht am Handballenschutz hing.
- **Direkt nach dem Schreiben** (0,8 Sekunden, „Stark“ 3 Sekunden) zoomen nur Fingerkuppen (Entscheidung 4).
- **Die Hand mit zwei Kontakten ohne Stift:** Legt sich die Hand mit zwei Kontakten innerhalb von 0,5 Sekunden auf, kann sie rollen und zoomen, bis der Stift aufsetzt. Folgt der Stift innerhalb der Rücknahmezeit, kehrt die Fläche zurück; folgt er später, bleibt eine Verschiebung stehen.
- **Finger, der allein wächst:** Setzt ein Finger klein auf und wächst auf die Größe einer Hand, bevor der zweite kommt, endet das Rollen dieser Berührung wie bisher sofort. Die Regel lässt das Paar danach zu; ob die Fläche die Geste dann noch aufnimmt, zeigt nur das Gerät. Im Protokoll vom 01.01.2027 kommt die Folge nicht vor.
- **Simulator:** Er misst keine Auflagefläche. Die Tests geben die Messwerte vor; Stift, echte Hand und die Folge, in der das Gerät Berührungen meldet, prüft nur die Abnahme.
- **Hochformat:** Das Zoomen mit zwei Fingern prüft im Hochformat des iPads kein Oberflächentest (`testBoardZoomOut` und `testZoomWithFlatFingers` werden dort übersprungen). Die Regel selbst hängt nicht an der Ausrichtung und ist mit Einzeltests belegt; das Hochformat steht in der Prüfliste.
- Die Grenzen aus 0.7 gelten weiter.

## Prüfliste für echte Geräte

Vorher in den Einstellungen das Abgleichprotokoll einschalten; Handballenschutz „Normal“.

1. **Whiteboard, Mindmap und Notizseite:** je zehnmal mit weit gespreizten, flach aufgesetzten Fingern herauszoomen – jedes Mal wirkt es.
2. **Dasselbe in der Stufe „Stark“.**
3. **Schreiben mit aufgelegter Hand** auf Notizseite und Whiteboard: Nichts rollt und nichts zoomt, auch nicht, wenn die Hand mit zwei Kontakten aufliegt.
4. **Hand auflegen, dann den Stift:** Der Ausschnitt steht, wo er vorher stand.
5. **Hochformat:** Nr. 1 einmal im Hochformat – dort prüft es kein Oberflächentest.
6. **Protokoll auswerten:** Für die Paare stehen Einträge „belassen“ mit „große Auflagefläche, zwei Finger“ darin; während des Zoomens stehen keine Einträge „verworfen“ darin.

Dazu aus den Entscheidungen: direkt nach dem Schreiben mit flachen Fingern zoomen (Entscheidung 4) – stört die Sperrzeit im Gebrauch, wird sie über das Backlog geändert.
