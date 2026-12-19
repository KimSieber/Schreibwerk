# Schreibwerk v0.5 – Entwicklungsdokumentation

Stand: 19.12.2026. Version 0.5 „Befunde und Wünsche aus dem Test von 0.4“ entsteht in Zwischenschritten nach `Documentation/Schreibwerk_v0.5_Auftrag.md`; jeder Schritt wird auf iPad- und iPhone-Simulator geprüft und markiert. Es gibt keinen Testbuild zwischendurch; der Test auf echten Geräten folgt mit der Abnahme von 0.5.

Das Dokument endet mit den Entscheidungen, die der Auftrag offenließ und die auf Bestätigung warten, den bekannten Grenzen und der Prüfliste für echte Geräte.

## Zwischenschritte

| Marke | Inhalt | Stand |
|---|---|---|
| `v0.4.1` | Rückgängig macht nicht wirklich rückgängig (SW-47): Ursache im Schreibstreifen der Lupenleiste behoben; Prüfung aller Wege mit eigener Rückgängig-Folge; Zusammenführen unterscheidet „hier entfernt“ von „dort neu“ | fertig |
| `v0.4.2` | Bibliothek: Einbandbild einpassen (SW-42), lose Notiz einem Notizbuch hinzufügen (SW-43) | offen |
| `v0.4.3` | Blatt und Lupe: Formenerkennung verständlicher (SW-44), Lupenfenster im Inneren verschieben (SW-46) | offen |
| `v0.4.4` | Zeichnen üben: Stiftauswahl (SW-45) | offen |
| `v0.5` | Abschluss: Version 0.5, Build 13 | offen |

## Schritt 0.4.1 – Rückgängig macht nicht wirklich rückgängig (SW-47)

### Befund

Test von 0.4 am 19.12.2026, iPad mit Apple Pencil, Lupenleiste geöffnet: Zwei Striche geschrieben, mit „Rückgängig“ zurückgenommen. Mit dem ersten neuen Strich standen beide wieder da; erst der Radierer entfernte sie dauerhaft.

### Erst der Test

Der Oberflächentest `testUndoWithLens` stellt den Befund im Simulator nach: Lupenleiste offen, zwei Striche im Schreibstreifen, zweimal „Rückgängig“, ein neuer Strich im Streifen. Geprüft wird die Zeichnung in der Ablage. Vor der Behebung standen dort **3 statt 1 Strich**. Der Zwischenstand war dabei richtig: Nach dem Zurücknehmen lag in der Ablage eine leere Zeichnung – das Blatt hatte den Schritt also ausgeführt, die zurückgenommenen Striche kamen mit dem nächsten Strich **aus dem Streifen** zurück.

### Ursache

Die Vermutung des Auftrags stimmte im Ort, nicht im Mechanismus. Der Streifen bekam den neuen Stand: Nach jedem „Rückgängig“ setzt das Blatt die Zeichnung der Streifenfläche neu (`sheetDidShow` → `LensPane.setDrawing`), und die Fläche zeigte danach auch die richtige Zahl von Strichen. Eine Messung im laufenden Test belegt das Schritt für Schritt: Zuweisung von 0 Strichen, Abfrage ergibt 0 – und nach dem nächsten Strich 3.

Der Grund liegt in PencilKit. Eine Zeichnung (`PKDrawing`) trägt ihre Herkunft mit sich. Wird einer Fläche, die Striche **selbst gezeichnet** hat, ein **früherer Stand derselben Zeichnung** zugewiesen, behandelt PencilKit das als Fortschreibung und ergänzt beim nächsten Strich wieder, was die Fläche selbst gezeichnet hatte. Genau das geschah im Streifen: Der Strich entsteht in der Streifenfläche, ihre Zeichnung geht an das Blatt, und „Rückgängig“ gibt dem Streifen den Stand zurück, den er vor dem Strich hatte – einen früheren Stand seiner eigenen Zeichnung.

Zwei Gegenproben grenzen die Ursache ein:

- **Die verworfene Rückgängig-Folge des Streifens ist es nicht.** Bleiben ihre Schritte stehen, statt nach jeder Änderung geleert zu werden, tritt der Fehler unverändert auf.
- **Eine neu aufgebaute Zeichnung behebt ihn.** Bekommt die Fläche dieselben Striche als neue Zeichnung (`PKDrawing(strokes:)`), übernimmt sie den Stand ohne Ergänzung; der Test besteht.

Auf dem Blatt selbst trat der Fehler nicht auf: Dort nimmt PencilKit eigene Striche über seine eigene Rückgängig-Folge zurück, und was das Programm setzt (Auswahl, Formenerkennung, übernommene Striche), sind neu aufgebaute Zeichnungen oder spätere Stände. Das belegen die Tests des nächsten Abschnitts.

### Behebung

- `PKDrawing.rebuilt` (in `InkMapping.swift`) liefert dieselben Striche als neu aufgebaute Zeichnung. Die Striche bleiben dieselben (Entstehungszeit, Punkte, Tinte); das strichweise Zusammenführen erkennt sie wieder.
- `LensPane.setDrawing` weist der Streifenfläche nur noch neu aufgebaute Zeichnungen zu. Das gilt auch für die zweite Fläche (das Feld zum Weiterschreiben), die ihren Stand beim Einblenden nachholt.
- Vorsorglich setzen auch das Laden einer Seite und die Übernahme fremder Striche auf dem Blatt (`PageCanvasView.load`, `adoptExternalDrawing`) eine neu aufgebaute Zeichnung. Beide leeren ohnehin die Rückgängig-Folge; so kann auch ein erneut geladener älterer Stand derselben Seite nichts zurückbringen, was die Fläche selbst gezeichnet hatte.
- Nicht geändert ist `PageCanvasView.setDrawing(_:undoingTo:)`: Seine Schritte liegen mit denen von PencilKit in einer Folge, die Reihenfolge schließt den Fall dort aus, und die Tests belegen das Verhalten, wie es ist.

### Prüfung aller Wege mit eigener oder zweiter Rückgängig-Folge

Je Weg ein Oberflächentest (`UndoTests.swift`), der nach jedem Entfernen weiterschreibt und die Zeichnung in der Ablage zählt – auch nach Blättern und erneutem Öffnen:

| Weg | Test | Ergebnis vor der Behebung |
|---|---|---|
| Lupenleiste: Striche im Streifen, zurück, neuer Strich im Streifen und auf dem Blatt; Striche auf dem Blatt, zurück, neuer Strich im Streifen und auf dem Blatt | `testUndoWithLens` | **Fehler** (der Befund) |
| Blatt ohne Lupe: Rückgängig, Wiederholen, Rückgängig; Formenerkennung (Originalstrich zurück, die Form bleibt weg); Radierer; Auswahl (verschieben und zurücknehmen, löschen); eingefügtes Symbol | `testUndoOnSheet` | bestanden |
| Whiteboard (`StepHistory`): Rückgängig, Wiederholen, Formenerkennung, Radierer, Auswahl löschen; Ausschnitt weit weg und zurück (Kacheln gehen und kommen) | `testUndoOnBoard` | bestanden |
| Handschrift im Knoten der Mindmap: Rückgängig und „Leeren“ im Schreibfeld, danach weiterschreiben | `testUndoInMindNode` | bestanden |

Der Fehler steckte damit nur im Schreibstreifen. Die drei übrigen Tests bleiben als Sicherung im Prüflauf.

### Zusammenführen und Abgleich

Der Auftrag verlangt den Beleg, dass ein entfernter Strich durch das strichweise Zusammenführen nicht zurückkommt – weder aus dem eigenen gespeicherten Stand noch aus dem Stand eines anderen Geräts –, und dass ein dort neu geschriebener Strich weiter ankommt.

**Was das bisherige Zusammenführen leistete.** Für die geöffnete Notiz und die geladene Kachel gibt es seit 0.2 den Vergleich mit dem gemeinsamen Ausgangsstand (`DrawingMerger.merge(base:local:remote:)`): „hier radiert“ bleibt radiert, solange der Ausgangsstand den Strich noch kennt. Zwei Lücken blieben:

1. **Der veraltete Stand.** Nach dem eigenen Speichern ist der Ausgangsstand der eigene Stand – ohne den entfernten Strich. Schreibt danach ein anderes Gerät aus einem Stand, der den Strich noch führt (es hatte die Seite vorher geladen), oder liefert der Anbieter verzögert noch einmal den eigenen früheren Stand, sieht der Strich aus wie „dort neu“ und kommt zurück.
2. **Die Konfliktkopie.** Legt der Anbieter eine Konfliktkopie an, gibt es keinen Ausgangsstand; beide Stände wurden rein additiv vereinigt. Der Dateikopf von `DrawingMerger` nannte das selbst: „Ein auf einem Gerät radierter Strich kann dadurch wieder erscheinen.“

Beides zeigen Tests, die vor der Änderung scheiterten (`RemovalTests.swift`).

**Was geändert ist.** Das Gerät merkt sich, welche Striche der Nutzer **hier** entfernt hat (`RemovalLedger` im Kern, je Dokument und Einheit: Seite, Kachel, Knoten). Vermerkt wird das Merkmal des Strichs, an dem ihn das Zusammenführen seit jeher wiedererkennt (Entstehungszeit, Punktzahl, Anfangspunkt, Tinte).

- **Vermerkt** wird bei jeder Änderung des Nutzers: Was vorher dastand und danach nicht mehr, gilt als hier entfernt – gleich, ob durch „Rückgängig“, Radierer oder Auswahl. Änderungen, die ein anderes Gerät bringt, werden nicht vermerkt.
- **Zurückgeholt** („Wiederholen“, „Rückgängig“ nach dem Radieren, Einfügen nach dem Ausschneiden): Der Vermerk wird sofort gelöscht und sofort geschrieben.
- **Angewandt** wird der Vermerk an drei Stellen: beim Zusammenführen dreier Stände (ein „dort neuer“ Strich, den dieses Gerät entfernt hat, bleibt weg), beim Auflösen einer Konfliktkopie (`ConflictResolver` reicht die Vermerke der Einheit an das Zusammenführen) und beim Laden einer Seite oder Kachel (führt die Ablage einen hier entfernten Strich wieder, wird er herausgenommen und der bereinigte Stand geschrieben).
- Der Vermerk liegt in einem Ordner des Geräts (`Application Support/Entfernt`, je Dokument eine kleine JSON-Datei), **nicht in der Ablage**. Er verfällt nach 90 Tagen und verschwindet mit dem endgültigen Löschen des Dokuments.

Gilt für Seiten, Kacheln und die Handschrift der Knoten. Ein Strich, den das andere Gerät danach neu schreibt, hat ein neues Merkmal und kommt an; das belegen dieselben Tests.

### Dateiformat

Unverändert, Formatversion 1. Der Vermerk entfernter Striche liegt je Gerät außerhalb der Ablage. Die Gegenprobe `altversion_pruefen.sh` läuft im Prüflauf jetzt auch gegen die Marke `v0.4`.

### Tests

- **Oberflächentests** (`UndoTests.swift`, vier Tests, nur iPad): siehe Tabelle oben.
- **Einzeltests App** (`RemovalTests.swift`): Zusammenführen zweier und dreier Stände in Kenntnis der entfernten Striche; geöffnete Notiz gegen den veralteten Stand eines anderen Geräts, gegen den eigenen veralteten Stand und gegen eine Konfliktkopie; „Wiederholen“ hebt den Vermerk auf; bereinigtes Laden; fremdes Entfernen wird nicht vermerkt; Duplikate; Kacheln (Vermerk nur für gezeigte Kacheln, bereinigte Übernahme auf der Fläche); Handschrift der Knoten; neu aufgebaute Zeichnung.
- **Mit der Nachbildung des Anbieters** (`RemovalProviderTests`): Der Anbieter liefert für eine geöffnete Notiz den Stand eines Geräts, das den entfernten Strich noch führt und einen neuen schreibt, und legt denselben veralteten Stand als Konfliktkopie daneben – entfernt bleibt entfernt, neu kommt an. Dasselbe für eine Kachel des Whiteboards, beim Speichern und beim erneuten Öffnen.
- **Einzeltests Kern** (`RemovalLedgerTests.swift`): Regeln, Verfall, Einheiten, Ablage über den Neustart hinweg, beschädigte Datei, Weitergabe an das Zusammenführen, Verwerfen mit dem Dokument.
- Die Testablagen der vorhandenen Einzeltests führen jetzt ebenfalls einen Vermerk; alle bisherigen Tests des Abgleichs bestehen unverändert.
- **Prüflauf 0.4.1** (`pruefen.sh`, iPad Pro 13" und iPhone): 664 Einzeltests (283 Kern, 14 Erscheinungsbild, 367 App) und 57 Oberflächentests bestanden (auf dem iPhone 14 davon übersprungen: was den Stift braucht); Zeilenabdeckung 98,6 % (iPad), 96,9 % (iPhone), keine Datei unter 90 %, jede Funktion aufgerufen oder begründet ausgenommen (8 Ausnahmen); Dialogverzeichnis in Ordnung (64 Dialoge, 258 Bedienelemente); Dokumentationsprüfung 0 Lücken; Gegenprobe zum Dateiformat gegen `v0.2`, `v0.3` und `v0.4` bestanden; Archivieren (Release) ohne Warnung.

## Entscheidungen zur Bestätigung

Der Auftrag verlangt einen Durchgang ohne Rückfragen. Wo er etwas offenließ oder wo vom Wortlaut abgewichen wurde, steht hier der gewählte Weg und die verworfene Alternative. Maßstab ist die Entscheidungsregel: Stabilität, Funktionalität, Bedienbarkeit.

### Schritt 0.4.1

1. **Die Streifenfläche bekommt neu aufgebaute Zeichnungen**; der Aufbau des Streifens aus zwei PencilKit-Flächen bleibt. *Verworfen:* den Streifen nach jedem „Rückgängig“ neu anlegen (ein laufender Strich im Feld ginge verloren, die Fläche flackerte) oder „Rückgängig“ bei offener Lupe über eine eigene Folge des Streifens führen (zwei Folgen, die auseinanderlaufen können – genau das wollte 0.2 vermeiden).
2. **Laden und Übernehmen auf dem Blatt setzen vorsorglich ebenfalls eine neu aufgebaute Zeichnung**, obwohl dort kein Fehler nachgewiesen ist. Beide leeren die Rückgängig-Folge, ein Nachteil entsteht nicht. *Verworfen:* nur den Streifen ändern. `setDrawing(_:undoingTo:)` bleibt dagegen, wie es ist: Dort mischen sich die Schritte mit denen von PencilKit, und das geprüfte Verhalten wird nicht ohne Befund geändert.
3. **„Hier entfernt“ merkt sich das Gerät, nicht die Ablage.** Der Auftrag nennt als Mittel den Vergleich mit dem zuletzt bekannten gemeinsamen Stand; den gibt es für geöffnete Dokumente bereits, er reicht aber in den beiden oben genannten Fällen nicht, weil der gemeinsame Stand nach dem eigenen Speichern der eigene ist. *Verworfen:* (a) eine Liste entfernter Striche als zusätzliche Datei in der Ablage – sie gälte für alle Geräte, bräuchte aber eine zweite Datei je Seite und Kachel, die unabhängig von der Zeichnung beim anderen Gerät ankommt; trifft sie später ein als eine Zeichnung mit einem zurückgeholten Strich, ginge dieser Strich verloren. Verlust wiegt schwerer als ein Strich, der zurückkommt. (b) den Ausgangsstand je Gerät dauerhaft ablegen – er unterscheidet nach dem eigenen Speichern ebenso wenig. Der Vermerk je Gerät kann nichts verlieren: Er betrifft nur Striche, die der Nutzer auf diesem Gerät selbst entfernt und nicht zurückgeholt hat.
4. **Beim Laden wird bereinigt und neu geschrieben.** Führt die Ablage einen hier entfernten Strich wieder, bleibt er auf diesem Gerät entfernt, und der bereinigte Stand geht in die Ablage. *Verworfen:* nur beim Zusammenführen anwenden – dann zeigte das Gerät, auf dem der Nutzer den Strich entfernt hat, ihn beim nächsten Öffnen wieder.
5. **Vermerke verfallen nach 90 Tagen.** *Verworfen:* unbegrenzt aufbewahren (die Dateien wüchsen mit jedem zurückgenommenen Strich) oder wenige Tage (ein Gerät, das zwei Wochen nicht am Netz war, brächte Entferntes zurück).
6. **Gleiche Striche (Duplikate) zählen als einer.** Ein duplizierter Strich hat dasselbe Merkmal wie sein Original; vermerkt wird erst, wenn kein Strich mit diesem Merkmal mehr dasteht. *Verworfen:* Duplikaten eine neue Entstehungszeit geben – das änderte das Verhalten der Auswahl und der Rückgängig-Folge ohne Befund.
7. **Die Gegenprobe zum Dateiformat läuft zusätzlich gegen `v0.4`**, wie der Auftrag vorgibt, obwohl sich am Format nichts geändert hat.

## Bekannte Grenzen

- **Entferntes und andere Geräte:** Der Vermerk gilt auf dem Gerät, auf dem der Nutzer den Strich entfernt hat. Vereinigt ein **anderes** Gerät eine Konfliktkopie, die den Strich noch führt, steht er dort und in der Ablage wieder – bis das Gerät mit dem Vermerk die Seite oder Kachel das nächste Mal lädt oder abgleicht; dann wird er entfernt und der bereinigte Stand geschrieben. Vorschaubild, Suche und PDF einer nicht geöffneten Seite können ihn bis dahin zeigen.
- **Handschrift im Knoten:** Der Vermerk wirkt beim Auflösen einer Konfliktkopie. Sonst gilt für die Handschrift eines Knotens wie bisher der jüngere Stand als Ganzes; ein strichweises Zusammenführen gibt es dort nicht.
- **Neuinstallation:** Mit der App verschwinden ihre Vermerke; danach gilt wieder nur der Vergleich mit dem gemeinsamen Stand.
- **Ursache in PencilKit:** Das Verhalten ist beobachtet und durch Gegenproben eingegrenzt, nicht dokumentiert. Es ist im Simulator (iOS 27.2) nachgestellt; dass die Behebung mit echtem Stift ebenso wirkt, steht in der Prüfliste.

## Prüfliste für echte Geräte

Ergänzt die Prüfliste aus 0.4.

1. **SW-47, Lupenleiste und Stift:** Lupenleiste öffnen, zwei Striche im Streifen schreiben, zweimal „Rückgängig“, weiterschreiben – im Streifen und auf dem Blatt. Die zurückgenommenen Striche bleiben weg, auch nach Blättern und erneutem Öffnen. Dasselbe mit zwei Strichen direkt auf dem Blatt bei offener Lupe, und mit dem Radierer im Streifen.
2. **Entferntes und das zweite Gerät:** Notiz auf iPad und iPhone öffnen, auf dem iPad einen Strich schreiben, warten, bis er auf dem iPhone steht, auf dem iPad zurücknehmen und weiterschreiben. Der Strich bleibt auf beiden Geräten weg.
