# Schreibwerk v0.5 – Entwicklungsdokumentation

Stand: 21.12.2026. Version 0.5 „Befunde und Wünsche aus dem Test von 0.4“ entsteht in Zwischenschritten nach `Documentation/Schreibwerk_v0.5_Auftrag.md`; jeder Schritt wird auf iPad- und iPhone-Simulator geprüft und markiert. Es gibt keinen Testbuild zwischendurch; der Test auf echten Geräten folgt mit der Abnahme von 0.5. **Stand:** Alle Zwischenschritte und der Abschluss sind umgesetzt und im Simulator geprüft (Marke `v0.5`, Build 13). Im Test von 0.5 fielen drei Fehler der Formenerkennung auf (SW-48 bis SW-50); der Nachtrag 0.5.1 (Marke `v0.5.1`, Build 14) behebt sie. Build 14 ist über TestFlight verteilt und am 21.12.2026 auf echten Geräten erfolgreich getestet; Version 0.5 ist damit abgenommen, der Sprint „Version 0.5“ ist geschlossen.

Das Dokument endet mit den Entscheidungen, die der Auftrag offenließ (am 21.12.2026 bestätigt), den bekannten Grenzen und der Prüfliste für echte Geräte.

## Zwischenschritte

| Marke | Inhalt | Stand |
|---|---|---|
| `v0.4.1` | Rückgängig macht nicht wirklich rückgängig (SW-47): Ursache im Schreibstreifen der Lupenleiste behoben; Prüfung aller Wege mit eigener Rückgängig-Folge; Zusammenführen unterscheidet „hier entfernt“ von „dort neu“ | fertig |
| `v0.4.2` | Bibliothek: Einbandbild eingepasst statt beschnitten (SW-42); lose Notiz einem Notizbuch hinzufügen – Ziehen und Ablegen, Kontextmenü mit Auswahl, Hinweis mit „Rückgängig“ (SW-43) | fertig |
| `v0.4.3` | Blatt und Lupe: Formenerkennung noch vor dem Abheben, die Form folgt dem Stift, Aufleuchten und einmaliger Hinweis (SW-44); Lupenfenster mit dem Finger im Inneren verschieben (SW-46) | fertig |
| `v0.4.4` | Zeichnen üben: eigene Stiftleiste beim Üben – Stifte, „+“, Radierer, Mit dem Finger zeichnen, Lineal, runde Stiftpalette, Rückgängig und Wiederholen; eigener Speicher je Gerät, getrennt von den Notizen (SW-45) | fertig |
| `v0.5` | Abschluss: Version 0.5, Build 13; Gesamtprüfung, Dokumente fortgeschrieben | fertig |
| `v0.5.1` | Nachtrag nach dem Test von 0.5: Formenerkennung – Form in der Stärke und Deckkraft echter Striche (SW-48, SW-49); Rechtecke mit runden Ecken bleiben Rechtecke, schräge Rechtecke und Ellipsen (SW-50); Build 14 | fertig |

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

## Schritt 0.4.2 – Bibliothek (SW-42, SW-43)

### Einbandbild einpassen (SW-42)

Das Einbandbild füllte sein Feld und wurde beschnitten; bei einem hochformatigen Bild fehlten oben und unten Teile. Jetzt wird es **eingepasst**: Die im Verhältnis längere Seite bestimmt die Größe, das ganze Bild ist zu sehen, mittig im Feld. Die freie Fläche daneben zeigt die Einbandfarbe; die Rundung (`WerkCornerRadius.small`) sitzt am Bild selbst. Die Rechnung liegt im Kern (`CoverLayout.fittedSize`).

Der Einband erscheint an zwei Stellen, beide nutzen dieselbe Ansicht (`NotebookCover`) und sind damit geändert: die Karte im Raster der Bibliothek (iPad und iPhone) und die Vorschau im Formular des Notizbuchs. Eine Liste gibt es in der Bibliothek nicht, die Seitenleiste zeigt Bereiche und Ordner, keine Notizbücher, und der PDF-Export zeigt keinen Einband.

Das abgelegte Bild (`einband.jpg`) war schon bisher unbeschnitten gespeichert; vorhandene Einbandbilder erscheinen ohne weiteres Zutun vollständig.

### Lose Notiz einem Notizbuch hinzufügen (SW-43)

**Bedienung.** Zwei Wege, beide ohne Rückfrage:

- **Ziehen und Ablegen:** Die Karte einer losen Notiz lässt sich nach langem Druck ziehen (iPad und iPhone). Ein Notizbuch, über dem sie schwebt, zeigt die Annahme mit einem Rahmen in der Akzentfarbe und wächst leicht. Notizbücher, Whiteboards und Mindmaps lassen sich nicht ziehen; andere Karten nehmen nichts an.
- **Kontextmenü:** „Zu Notizbuch hinzufügen …“ – nur bei losen Notizen – öffnet ein Blatt mit den Notizbüchern (Farbe, Titel, Seitenzahl, nach Titel geordnet). Gibt es keines, sagt das Blatt es.

Danach erscheint am unteren Rand der Hinweis „Zu „<Notizbuch>“ hinzugefügt“ mit „Rückgängig“. Er nimmt nur auf seiner eigenen Fläche Berührungen an, verschwindet nach 8 Sekunden von selbst und wird für die Bedienungshilfen angesagt.

**Wirkung** (`NoteAppend.swift` im Kern). Alle Seiten der Notiz kommen in ihrer Reihenfolge ans Ende des Notizbuchs – als Kopien mit neuen Kennungen. Kopiert wird der ganze Seitenordner: Handschrift, Aufträge, erkannter Text, Lage der Wörter, Vorschaubild; die Seitenbeschreibung behält Papier, Größe, PDF-Hintergrund, Textfelder und Bilder. Anhänge gehen mit; liegt im Notizbuch schon ein Anhang gleichen Namens, bekommt der neue einen anderen Namen und die Verweise der Seite folgen. Die Aufträge bekommen neue Kennungen und erscheinen in der Auftragsliste des Notizbuchs. Die lose Notiz liegt danach im Papierkorb, ihr Inhalt ist unberührt.

**Reihenfolge der Schreibschritte:** (1) Anhänge und Seitenordner schreiben, (2) Seitenfolge in `notiz.json` des Notizbuchs ergänzen, (3) lose Notiz in den Papierkorb. Vor dem ersten Schreiben wird alles gelesen und geprüft. Scheitert ein Schritt, werden die schon geschriebenen Kopien wieder entfernt; die Notiz ist dann unberührt. Bricht die App selbst zwischen (1) und (2) ab, liegen Seitenordner da, die das Notizbuch noch nicht nennt: Es nimmt sie beim nächsten Öffnen auf (`reconcilePages`, seit 0.1), die Notiz gibt es weiter – doppelt, aber nichts fehlt.

**Leseweg.** Ist die Notiz oder das Notizbuch nicht vollständig geladen – eine Datei liegt nur als Platzhalter da, oder eine genannte Seite ist noch nicht angekommen –, wird nichts geschrieben. Die App meldet „Die Daten sind auf diesem Gerät noch nicht geladen. Bitte versuche es gleich noch einmal.“; beide Wege stehen danach unverändert bereit.

**„Rückgängig“** holt zuerst die Notiz aus dem Papierkorb und entfernt dann die angefügten Seiten samt den dazugekommenen Anhängen – ein Anhang bleibt, wenn inzwischen eine andere Seite des Notizbuchs auf ihn verweist. Wird die Notiz später aus dem Papierkorb wiederhergestellt, steht sie wieder für sich; die Seiten im Notizbuch bleiben.

**Anderes Gerät.** Ist das Notizbuch auf einem anderen Gerät geöffnet, erscheinen die Seiten dort über den laufenden Abgleich der geöffneten Notiz (Seitenfolge aus `notiz.json`), und sie verschwinden dort wieder, wenn hier „Rückgängig“ gewählt wird.

### Dateiformat

Unverändert, Formatversion 1: Es entstehen nur Dateien, die es schon gibt. Für das Ziehen erklärt die Info.plist eine eigene Art (`de.sieber-bw.schreibwerk.notiz`); sie gilt nur innerhalb der App und hat mit der Ablage nichts zu tun.

### Tests

- **Kern** (`CoverLayoutTests`, `NoteAppendTests`): Einpassen im Hoch-, Quer- und Quadratformat; Hinzufügen einer zweiseitigen Notiz mit unterschiedlichem Papier, Handschrift, Text, Auftrag, Bild und PDF-Hintergrund; namensgleicher Anhang; Rückgängig; Wiederherstellen aus dem Papierkorb; Regeln (nur lose Notiz, nur Notizbuch, nichts aus dem Papierkorb); Reihenfolge der Schreibschritte und Abbruch nach jedem Schritt; fehlende Seite; nicht geladener Stand hinter der Nachbildung des Anbieters (Platzhalter, Notizbuch ohne angekommene Seite).
- **App** (`CoverTests.fitted`, `AppendTests`): gezeichneter Einband mit erzeugten Bildern in drei Formaten, hell und dunkel – das ganze Bild ist zu sehen, daneben steht die Einbandfarbe, die Ecke ist gerundet; Aktionen der Bibliothek, Hinweis (verschwindet von selbst, ein neuer ersetzt den alten), Fehler, nicht geladener Stand, **Notizbuch auf einem zweiten Gerät geöffnet**, Bausteine der Oberfläche.
- **Oberfläche** (`testAppendNoteToNotebook`, iPad und iPhone): Kontextmenü, Auswahl (leer, „Abbrechen“, Wegwischen, Notizbuch wählen), Hinweis und „Rückgängig“, Ziehen und Ablegen, Papierkorb und Wiederherstellen, Verschwinden des Hinweises – jeweils auch in der Test-Ablage geprüft.
- **Dialogverzeichnis:** Eintrag im Kontextmenü der Notiz, Blatt `bibliothek.blatt.zuNotizbuch`, Hinweis `bibliothek.hinweis.hinzugefuegt` (66 Dialoge, 264 Bedienelemente).
- **Prüflauf 0.4.2** (`pruefen.sh`, iPad Pro 13" und iPhone): 679 Einzeltests (291 Kern, 14 Erscheinungsbild, 374 App) und 58 Oberflächentests bestanden (auf dem iPhone 14 davon übersprungen); Zeilenabdeckung 98,6 % (iPad), 96,9 % (iPhone), keine Datei unter 90 %, 8 begründete Ausnahmen; Dialogverzeichnis, Dokumentationsprüfung (0 Lücken), Textprüfung (384 von 384), Vorlagenprüfung und Gegenprobe zum Dateiformat (`v0.2`, `v0.3`, `v0.4`) bestanden; Archivieren (Release) ohne Warnung.

## Schritt 0.4.3 – Blatt und Lupe (SW-44, SW-46)

### Formenerkennung verständlicher bedienen (SW-44)

**Umgesetzt ist der volle Umfang, nicht der Mindestumfang:** Der Strich wird umgewandelt, solange der Stift noch aufliegt, und die Form folgt dem Stift bis zum Abheben.

- **Umwandeln beim Ruhen.** Ein gemeinsamer Baustein (`ShapeHoldController`, Datei `ShapeHold.swift`) verfolgt die Berührung jeder PencilKit-Fläche mit – Blatt, Fläche von Whiteboard und Mindmap, beide Flächen des Schreibstreifens der Lupe. Ruht der Stift 0,45 s (`HoldTracker`, neu: `holdTime`, `isHolding(at:)`), gehen die mitverfolgten Stellen an die Formenerkennung des Kerns. Ergibt sich eine Form, wird der laufende Strich von PencilKit abgebrochen und die Form erscheint an seiner Stelle. Ergibt sich keine, schreibt der Stift weiter, als wäre nichts gewesen.
- **Abbrechen des laufenden Strichs.** PencilKit bietet dafür keinen eigenen Aufruf. Die Zeichengeste der Fläche wird für einen Augenblick gesperrt und wieder freigegeben – derselbe Weg, mit dem der lange Druck seit 0.2 den begonnenen Punkt verwirft. Im Simulator geprüft: Der Strich verschwindet sofort, in der Zeichnung und in der Ablage bleibt nichts von ihm, und PencilKit meldet das Ende des Werkzeugs.
- **Die Form bleibt am Stift.** Die Regeln liegen im Kern (`ShapeFollow`): Bei **Linie und Pfeil** bleibt der Anfang, das Ende folgt dem Stift (Länge und Richtung). Bei **Ellipse, Rechteck und Dreieck** bleibt die Mitte; der Abstand des Stifts von der Mitte bestimmt die Größe, sein Winkel um die Mitte die Drehung – jeweils im Verhältnis zur Stelle, an der der Stift beim Umwandeln lag. Bewegungen unter 6 Punkt ändern nichts (der ruhende Stift zittert), eine Drehung unter 5 Grad rastet auf die ursprüngliche Lage ein (ein Rechteck bleibt beim bloßen Vergrößern gerade), die Form schrumpft nicht unter ein Fünftel, die Linie nicht unter 8 Punkt.
- **Anzeige.** Solange der Stift aufliegt, zeichnet eine eigene Ansicht über den Strichen die Form (`ShapeOverlayView`) in Farbe und Stärke des Stifts. Mit dem Abheben steht die Form fest und wird zu echten Strichen.
- **Rückmeldung.** Beim Umwandeln leuchtet die Form 0,4 s in der Akzentfarbe auf (ein Schein um die Linie, der ausklingt).
- **Rückgängig.** Beim Abheben gehen zwei Schritte in die Rückgängig-Folge: erst der Originalstrich, dann die Form an seiner Stelle. Einmal „Rückgängig“ bringt wie bisher den Originalstrich zurück, ein zweites Mal nimmt auch ihn. Im Schreibstreifen läuft beides über die eine Rückgängig-Folge des Blatts.
- **Einmaliger Hinweis.** Beim ersten Einschalten des Knopfs „Formenerkennung“ auf einem Gerät erscheint am unteren Rand „Form zeichnen und den Stift am Ende kurz ruhen lassen“ (`ShapeHint`). Er verschwindet nach 6 Sekunden von selbst, nimmt keine Berührung an – darunter wird weitergeschrieben – und kommt nicht wieder (Merker `shapeHint.shown` in den Einstellungen des Geräts). Wird die Formenerkennung ausgeschaltet, während er steht, verschwindet er sofort.
- **Der bisherige Weg bleibt als Rückfall:** Wo vor dem Abheben nicht umgewandelt wird, wird wie bisher nach dem Abheben geprüft – mit aktivem Lineal (PencilKit richtet den Strich dort selbst aus; die mitverfolgten Stellen liegen daneben) und wenn der Stift erst im Augenblick des Abhebens die Ruhezeit erreicht.
- **Nebenbefund behoben:** Im Schreibstreifen endete der Beobachter der Berührungen, sobald nach dem Abbrechen des Strichs eine andere Geste anschlug; das Abheben blieb unbemerkt und die Form ging verloren. Der Beobachter läuft jetzt wie auf dem Blatt neben allen anderen Gesten mit.

### Lupenfenster im Inneren verschieben (SW-46)

- Der Rahmen der Lupe bekommt eine zweite Geste (`LensFrameView.interiorRecognizer`). Sie liegt auf der Zeichenfläche, nimmt **nur Finger** an und nur Berührungen im Inneren des Fensters, und nur, wenn „Mit dem Finger zeichnen“ aus ist. Das Rollen des Blatts wartet auf ihr Scheitern; fasst der Finger das Fenster, rollt das Blatt nicht.
- **Mit dem Finger zeichnen an:** Im Inneren schreibt der Finger; verschoben wird nur am Rand – wie bisher.
- **Stift:** schreibt im Inneren wie bisher und verschiebt nur am Rand; die neue Geste nimmt den Stift nicht an.
- **Größe ändern** am Griff und **Rollen** außerhalb des Fensters bleiben. Was die Berührung selbst braucht, behält sie: ein Textfeld oder Bild im Modus „Textfelder und Bilder“, das Zeichen eines Auftrags, Rahmen und Leiste einer Auswahl.
- Ein Finger, der das Fenster im Inneren fasst, löst dort keinen langen Druck (runde Stiftpalette) aus.
- Solange der Stift schreibt, fasst eine weitere Berührung das Fenster nicht – die aufgelegte Hand soll es nicht verschieben.
- **Bedienungshilfen:** Der Rahmen bietet vier Aktionen „Nach oben/unten/links/rechts verschieben“ (Schritt 24 Punkt der Seite); Vergrößern und Verkleinern über „anpassbar“ bleiben.
- **Nebenbefund behoben:** Die Art des Ziehens am Rahmen (verschieben oder Größe ändern) richtete sich nach der Stelle, an der die Geste ihren Beginn meldete – einige Punkt nach dem Aufsetzen. Wer vom Griff nach außen zog, um zu vergrößern, verschob deshalb leicht das Fenster. Jetzt zählt die Stelle, an der die Berührung aufgesetzt hat.

### Dateiformat

Unverändert (Formatversion 1, keine neue Datei). Der Merker des Hinweises liegt in den Einstellungen des Geräts.

### Tests

- **Kern** (`ShapeFollowTests`): Ruhen während der Berührung (Zeitpunkt, Zittern unter der Schwelle, nach dem Abheben); Linie und Pfeil folgen mit dem Ende, Ruhezone, kürzeste Linie; Größe und Drehung von Rechteck, Ellipse und Dreieck, Einrasten, kleinstes Maß, Naht bei ±180 Grad; Stift in der Mitte der Form.
- **App** (`ShapeHoldTests`, `LensInteriorTests`): Blatt, Fläche und Schreibstreifen mit gestellter Uhr – Umwandeln nach der Ruhezeit, die Form folgt, Übernehmen beim Abheben, zwei Schritte für „Rückgängig“ und „Wiederholen“; kein Umwandeln ohne Formenerkennung, mit dem Radierer, ohne erkennbare Form, ohne geführtes Werkzeug, am Lineal; zweiter Finger und langer Druck; der Zeitgeber mit echter Uhr; Form neben dem Blatt im Streifen; Ansicht der Form; Hinweis (einmal, verschwindet, Ausschalten); Lupenfenster: wer das Innere fassen darf, Ziehen, Aktionen der Bedienungshilfen, Freigabe nach „Mit dem Finger zeichnen“, kein langer Druck, Stelle des Aufsetzens.
- **Oberfläche** (iPad): `testShapeWhileHolding` – Finger zieht eine Linie und ruht; in der Ablage steht genau die Form (kein zusätzlicher Strich von PencilKit), nach „Rückgängig“ der Originalstrich aus den mitverfolgten Berührungen (Beleg, dass vor dem Abheben umgewandelt wurde), danach nichts; ohne Formenerkennung bleibt der Strich; Hinweis erscheint einmal, nimmt keine Berührung an, verschwindet; dasselbe im Schreibstreifen. `testShapeOnBoard` – dasselbe auf dem Whiteboard. `testLensInterior` – Finger im Fenster schreibt bei eingeschaltetem Fingerzeichnen und verschiebt bei ausgeschaltetem; Größe am Griff; Rollen außerhalb; kein Strich in der Ablage.
- **Dialogverzeichnis:** unverändert. Der Hinweis hat kein Bedienelement und ist kein Dialog (Entscheidung 19).
- **Prüflauf 0.4.3** (`pruefen.sh`, iPad Pro 13" und iPhone): 696 Einzeltests (296 Kern, 14 Erscheinungsbild, 386 App) und 61 Oberflächentests bestanden (auf dem iPhone 17 davon übersprungen); Zeilenabdeckung 98,6 % (iPad), 96,9 % (iPhone), 143 Dateien, keine unter 90 %, 8 begründete Ausnahmen; Dialogverzeichnis, Dokumentationsprüfung (0 Lücken), Textprüfung (389 von 389), Vorlagenprüfung und Gegenprobe zum Dateiformat (`v0.2`, `v0.3`, `v0.4`) bestanden; Archivieren (Release) ohne Warnung.
- **11-Zoll-iPad:** `testShapeWhileHolding`, `testShapeOnBoard`, `testLensInterior`, `testLens` und `testEditorDrawing` zusätzlich auf einem 11-Zoll-iPad im Vollbild bestanden. Auf einem 11-Zoll-Simulator im Modus „Fenster-Apps“, dessen App-Fenster über den Bildschirmrand ragt, scheitern `testLens`, `testLensInterior` und der Strich über den Hinweis in `testShapeWhileHolding`: Gesten am unteren Rand des Fensters treffen dort nichts. `testLens` scheitert dort schon mit dem Stand `v0.4.2` an derselben Stelle (Gegenprobe); es liegt an der Lage des Fensters im Simulator, nicht an der App.

## Schritt 0.4.4 – Zeichnen üben: Stiftauswahl (SW-45)

### Stiftleiste beim Üben

- Über jeder Übung steht die **Stiftleiste der Notizen** – dieselbe Ansicht (`PenToolbar`), nicht ein Nachbau: Stifte mit Fenster für Art, Farbe und Stärke, „+“, Stifte durch Halten und Verschieben umordnen, Farbspeicher, Kürzen von rechts ins Menü „Mehr“. Sie enthält Stifte, „+“, Radierer, Mit dem Finger zeichnen, Lineal und die Schnellauswahl (runde Stiftpalette). Lupe, Lasso, Textfelder und Bilder, Formenerkennung und Aufträge gibt es dort nicht – weder in der Leiste noch im Menü „Mehr“ noch in der Stiftpalette.
- Welche Knöpfe eine Leiste hat, ist eine Angabe an den Kern: `PenBarItem.practice` und `ToolbarLayout.fit(penCount:width:items:metrics:)`. Die Regel des Kürzens ist dieselbe wie in den Notizen (der Radierer bleibt immer).
- **Menü „Mehr“ der Übung:** Was in der Leiste keinen Platz hat, steht dort vor „In eine Notiz übernehmen“ und „Übungsstand zurücksetzen“ – mit Haken, wenn es eingeschaltet ist.
- **Rückgängig und Wiederholen** stehen als Knöpfe neben „Leeren“ und in der runden Stiftpalette. „Leeren“ ist ein Schritt und lässt sich zurücknehmen.
- **Überall beim Üben:** mitgelieferte und eigene Vorlagen, Durchpausen und Frei üben; auch bei „Schritt für Schritt“ steht die Leiste, damit sie beim Wechsel der Art an ihrem Platz bleibt und der Stift schon vor dem Zeichnen gewählt werden kann.
- **iPad und iPhone:** Auf dem iPhone zeichnet immer der Finger; den Schalter „Mit dem Finger zeichnen“ gibt es dort nicht. Auf dem iPad beginnt die Stiftleiste des Übens mit eingeschaltetem „Mit dem Finger zeichnen“ – so ließ sich bisher üben, und wer keinen Stift zur Hand hat, steht nicht vor einem Feld, das nichts annimmt.
- **Gesten am Apple Pencil** (Doppeltippen, Drücken) wirken im Zeichenfeld mit der Belegung aus den Einstellungen des Geräts: Radierer wechseln, voriges Werkzeug, Stiftpalette zeigen, Rückgängig.

### Eigener Speicher

- Die Stiftleiste des Übens liegt in den Einstellungen des Geräts unter einem eigenen Schlüssel (`toolbox.practice`), getrennt von der der Notizen (`toolbox.state`): Stifte, Reihenfolge, gewählter Stift, Farbspeicher, Radierer, „Mit dem Finger zeichnen“. `ToolboxStore` kennt dafür seinen Schlüssel; `ToolboxStore.practice` liefert den Speicher des Übens.
- **Erstes Öffnen:** Gibt es den Speicher noch nicht, entsteht er als Kopie der Stiftleiste der Notizen (`ToolboxState.practiceCopy`) und wird sofort abgelegt. Von da an ändert keine Seite die andere – in beide Richtungen, auch nicht die Farben.
- Je Gerät und nicht in der Ablage, wie die Stiftleiste der Notizen. Das Dateiformat ist unberührt.

### Zeichenfeld und Rückgängig

- Das Zeichenfeld (`SketchPad`) folgt der Stiftleiste: Stift oder Radierer, Lineal, Stift allein oder auch der Finger.
- **Eigene Rückgängig-Folge** (`SnapshotHistory` im Kern, je Übungsart eine): Das Zeichenfeld wird auch vom Programm gesetzt („Leeren“, Wechsel der Übungsart). Mit der Folge von PencilKit käme danach Zurückgenommenes wieder – der Fehler aus SW-47. Die Fläche bekommt deshalb eine verworfene Folge von PencilKit; zurückgenommen wird, indem der frühere Stand als Ganzes gesetzt wird. Ein Zug mit dem Radierer ist ein Schritt, auch wenn er die Zeichnung mehrfach ändert.
- `CanvasProxy` führt „Rückgängig“ und „Wiederholen“ über das neue Protokoll `InkUndoing` aus; so bedient dieselbe Stiftpalette Blatt, Fläche und Zeichenfeld.

### In eine Notiz übernehmen

Die Striche kommen in die Notiz, wie sie gezeichnet sind: Stift, Farbe und **Stärke**. Bisher wurde die Zeichnung als Ganzes verkleinert, die Strichstärke mit ihr. Jetzt wird nur die Lage der Punkte umgerechnet (`SketchInk.fitted`); die Stärke bleibt die des Stifts.

### Dateiformat

Unverändert (Formatversion 1, keine neue Datei).

### Tests

- **Kern** (`SnapshotHistoryTests`): Folge ganzer Stände – zurück, vor, Abschneiden nach neuem Schritt, gleicher Stand ist kein Schritt, Obergrenze; Knöpfe der Leiste des Übens und ihr Kürzen; Kopie für das Üben.
- **App** (`PracticePensTests`, `SketchTests`, `OwnSketchTests`): Kopie beim ersten Öffnen und Unabhängigkeit in beide Richtungen (Stifte, Reihenfolge, Auswahl, Stärke, Farbspeicher); Aufteilung der Leiste auf iPad und iPhone; Rückgängig-Folge je Übungsart samt „Leeren“; Gesten am Apple Pencil; Zeichenfeld folgt Werkzeug, Lineal und Eingabeart, ein Zug mit dem Radierer ist ein Schritt; Übernehmen behält die Stärke.
- **Oberfläche** (iPad und iPhone): `testPracticePens` – Leiste in jeder Art des Übens, Fenster des Stifts, „+“, Radierer mit Fenster, Lineal, Mit dem Finger zeichnen, runde Stiftpalette mit allen Bedienelementen, Rückgängig, Wiederholen, „Leeren“ als Schritt, eigene Folge je Übungsart; die abgelegte Notiz führt den Strich des Buntstifts als Buntstift. `testPracticeOverflow` (iPad) – gekürzte Leiste, Einträge im Menü „Mehr“ in der Reihenfolge der Leiste und ihre Wirkung. `testPracticePensSeparate` (iPad) – Üben beginnt mit der Kopie; danach ändern Notizen und Üben einander nicht. `testOwnTemplates` – Stiftleiste, Rückgängig und Übernehmen bei eigenen Vorlagen.
- **Dialogverzeichnis:** neuer Eintrag `zeichnen.stiftpalette` (sechs Bedienelemente); `zeichnen.menue.mehr` um die drei Einträge der Stiftleiste ergänzt. Die Fenster und Menüs der Leiste selbst (`stiftleiste.*`) sind dieselben Stellen im Quelltext wie in den Notizen; ihr Auslöser nennt jetzt auch das Üben.
- **Abdeckung:** zwei neue begründete Ausnahmen – die beiden Aufrufe des Systems für Doppeltippen und Drücken am Apple Pencil im Zeichenfeld, wie bei Blatt und Fläche; was sie auslösen (`PracticePens.perform`), ist getestet.
- **Prüflauf 0.4.4** (`pruefen.sh`, iPad Pro 13" und iPhone): 705 Einzeltests (300 Kern, 14 Erscheinungsbild, 391 App) und 64 Oberflächentests bestanden (auf dem iPhone 19 davon übersprungen); Zeilenabdeckung 98,6 % (iPad), 97,4 % (iPhone), 145 Dateien, keine unter 90 %, 10 begründete Ausnahmen; Dialogverzeichnis (67 Dialoge, 273 Bedienelemente), Dokumentationsprüfung (0 Lücken), Textprüfung (389 von 389), Vorlagenprüfung und Gegenprobe zum Dateiformat (`v0.2`, `v0.3`, `v0.4`) bestanden; Archivieren (Release) ohne Warnung. Die Abdeckung ist nach dem Eintragen der beiden Ausnahmen aus den Daten desselben Laufs neu ausgewertet.
- **11-Zoll-iPad:** `testPracticePens`, `testPracticeOverflow`, `testPracticePensSeparate` und `testSketching` zusätzlich auf einem 11-Zoll-iPad im Vollbild bestanden.

## Schritt 0.5 – Abschluss

- Version `0.5`, Build 13 (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`).
- Fortgeschrieben: `Documentation/Schreibwerk_Gesamtkonzept.md` (Umfang 0.5, Zusammenführen und Entferntes, Stifteingabe, Zeichnen lernen, Versionstabelle, bekannte Grenzen), `CLAUDE.md` (Entwicklungsstand, Umfang 0.5, Architektur, tragende Entscheidungen, „Nicht einzeln belegt“, „Wo was steht“), `README.md`.
- Dateiformat unverändert (Formatversion 1); Version 0.5 legt keine neue Datei in die Ablage.
- **Prüflauf 0.5** (`pruefen.sh`, iPad Pro 13" und iPhone): 705 Einzeltests (300 Kern, 14 Erscheinungsbild, 391 App) und 64 Oberflächentests bestanden (auf dem iPhone 19 davon übersprungen: was den Stift oder die Stiftleiste der Notizen braucht); Zeilenabdeckung 98,6 % (iPad-Simulator), 97,3 % (iPhone-Simulator), 145 Dateien, keine Datei unter 90 %, jede Funktion aufgerufen oder begründet ausgenommen (10 Ausnahmen); Dialogverzeichnis in Ordnung (67 Dialoge, 273 Bedienelemente); Dokumentationsprüfung 0 Lücken, Textprüfung 389 von 389; Vorlagenprüfung 94 Vorlagen ohne Beanstandung; Gegenprobe zum Dateiformat gegen die Versionen 0.2, 0.3 und 0.4 bestanden; Archivieren (Release) ohne Warnung.
- **Archiv:** Aus der Marke `v0.5` ist auf der Kommandozeile ein signiertes Release-Archiv erstellt (`xcodebuild archive`, Ziel „Any iOS Device“, selbsttätige Signatur); es liegt im Archivordner von Xcode und erscheint im Organizer. Das Hochladen zu TestFlight (Organizer › Distribute App) ist nicht Teil dieses Schritts.

## Nachtrag 0.5.1 – Formenerkennung nach dem Test von 0.5 (SW-48, SW-49, SW-50)

Der Test von 0.5 lief bis auf die Formenerkennung gut. Drei Befunde stehen im Backlog; der ursprüngliche Eintrag SW-44 bleibt offen, bis sie auf echten Geräten bestätigt behoben sind.

### Befunde und Ursachen

- **SW-48 – die Form verschwindet**, vor allem beim Fineliner in geringster Stärke. Die Form wurde nicht gelöscht: Sie stand in der Ablage, war aber unsichtbar dünn. Nachgestellt im Simulator: 14 gehaltene Linien, 13 Formen in der Ablage, keine auf dem Blatt zu sehen.
- **SW-49 – die Form hat nicht die Stärke des Stifts**, meist ist sie deutlich dicker. Dieselbe Ursache wie SW-48.
- **Ursache von SW-48 und SW-49:** PencilKit zeichnet einen Strich nicht in der Breite, die das Werkzeug nennt. Jede Tinte rechnet die Breite auf ihre Weise in Größe und Deckkraft der Strichpunkte um. Seit 0.4.3 baut Schreibwerk die Form vor dem Abheben selbst und gab ihr die Breite des Werkzeugs in voller Deckkraft. Gemessen (Größe der Strichpunkte, echter Strich gegen Form in 0.5, voreingestellte Stärke): Füller 4,6 gegen 4,0; Fineliner 3,2 gegen 1,2; Kugelschreiber 3,3 gegen 5,8; Bleistift 1,8 gegen 5,1 (Deckkraft 0,4 gegen 1); Buntstift 11,1 gegen 18; Aquarell 13,5 gegen 24 (Deckkraft 0,17 gegen 1); Textmarker 12 gegen 18. Beim Fineliner ist der echte Strich um 2 Punkt breiter als das Werkzeug; in geringster Stärke bekam die Form 1 Punkt – das zeichnet PencilKit in dieser Tinte nicht sichtbar. Beim Umwandeln nach dem Abheben (bis 0.4, heute noch am Lineal) trat das nicht auf, weil dort der echte Strich die Vorlage ist.
- **SW-50 – Kreise statt Rechtecke.** Das Rechteck verlangte genau vier scharfe, achsparallele Ecken; alles andere Geschlossene ging an die Prüfung auf eine Ellipse, und deren Schwelle war großzügig (ein vollkommenes Quadrat liegt mit 0,122 knapp über der Schwelle 0,12). Eine Nachbildung handgezeichneter Rechtecke (je 400 je Einstellung, mit Zittern, Überlappen am Schluss, Beginn auf der Kante) ergab mit der Erkennung von 0.5: ohne Eckenrundung 77 % Rechteck und 6 % Ellipse; bei Ecken mit 10 % der kurzen Seite als Halbmesser 63 % und 33 %; bei 15 % 38 % und 61 %; bei 20 % 21 % und 77 %; schräg gezeichnete Rechtecke (25 Grad) wurden nie erkannt.

### Stärke und Deckkraft der Form (SW-48, SW-49)

- **`InkGauge` (App, `Editor/`)** führt je Stift – Tinte und Breite des Werkzeugs, die Farbe zählt nicht – das Maß echter Striche: Größe und Deckkraft der Strichpunkte als Zentralwert über den Strich, damit An- und Absetzen nicht zählen.
- **Gelernt wird aus echten Strichen.** `ShapeHoldController` meldet jeden Strich, den PencilKit ohne Umwandeln abgelegt hat (erkannt daran, dass er der letzte der Zeichnung ist, nicht vor der Berührung begann und die Tinte des Stifts trägt). Das Maß liegt in den Einstellungen des Geräts (`ink.gauge`) und gilt damit auch nach einem Neustart und für den Stift mit Druckverlauf, wie der Nutzer ihn führt.
- **Ohne echten Strich gilt eine Umrechnung je Tinte aus Messwerten** (`InkGauge.table`): Breite des Werkzeugs gegen Größe der Strichpunkte an mehreren Stützstellen, dazwischen geradlinig; dazu die Deckkraft der Tinte. Die Umrechnung ergibt nie weniger als 1,5 Punkt.
- **Form, Originalstrich und Form am Stift** bekommen dieses Maß: die Striche der Form, der aus den Berührungen nachgebaute Originalstrich für „Rückgängig“ und die Linie, die vor dem Abheben am Stift hängt. Es gilt auf Blatt, Fläche und im Schreibstreifen der Lupe, weil alle drei denselben Baustein benutzen.

### Erkennen geschlossener Formen (SW-50)

Der Kern (`ShapeRecognizer`) entscheidet geschlossene Formen neu:

1. **Schluss finden.** Gesucht wird die Stelle, an der das Ende des Strichs seinem Anfang am nächsten kommt (erstes und letztes Viertel). Ein Häkchen beim Ansetzen und ein Überlappen am Schluss werden abgeschnitten. Sonst gilt die bisherige Regel für nicht ganz geschlossene Umrisse.
2. **Gleichmäßig belegen.** Der Umriss wird auf 120 Punkte in gleichem Abstand gebracht; langsam gezeichnete Stellen zählen damit nicht stärker.
3. **Drei Formen anpassen.** Rechteck (in jeder Lage: gesucht wird die Lage mit dem kleinsten mittleren Abstand der Punkte vom Rand; jede der vier Seiten muss belegt sein), Ellipse (Lage aus der Hauptrichtung der Punkte) und Dreieck (drei Ecken des vereinfachten Umrisses).
4. **Die Form mit der kleinsten Abweichung gewinnt**, gemessen im Verhältnis zur Größe und zur Schwelle der jeweiligen Form. Liegt keine unter ihrer Schwelle, bleibt der Strich, wie er ist. Ein Rechteck mit runden Ecken liegt am Rechteck näher als an der Ellipse und bleibt deshalb ein Rechteck.
5. **Lage.** Bis 12 Grad Schräglage wird gerade gerichtet; darüber bleibt die Lage erhalten (`RecognizedShape.tiltedRectangle`, `.tiltedEllipse`). `ShapeGeometry` und `ShapeFollow` zeichnen und führen die schrägen Formen wie die geraden.

Dieselbe Nachbildung mit der neuen Erkennung: Rechtecke mit Ecken bis 20 % der kurzen Seite werden zu 100 % als Rechteck erkannt (gerade oder schräg), bei 30 % zu 90 bis 95 %; Kreise und Ellipsen bis 9 % Unrundheit zu 100 %; Dreiecke zu 100 %; Raute, Trapez, Parallelogramm, Fünfeck, Stern, L-Form und Haus bleiben, wie sie sind.

Linie und Pfeil sind unverändert.

### Oberflächentests im Modus „Fenster-Apps“

Ein Lauf in Xcode auf einem 11-Zoll-Simulator meldete sieben fehlgeschlagene Oberflächentests und einen Einzeltest. Nachgestellt mit der Marke `v0.5`: Der Simulator stand im Modus „Fenster-Apps“ (App-Fenster 1039 × 653 statt Vollbild). Gesten am unteren Rand und Abläufe mit Ziehen treffen dort nicht, was sie im Vollbild treffen; die App hat dort keinen Fehler. Die Oberflächentests erkennen den Zustand jetzt beim Start (Fenster kleiner als 90 % des Bildschirms) und führen einen Fehlschlag als erwarteten Fehlschlag mit dieser Begründung; im Vollbild ändert sich nichts. Der Einzeltest zum Ausschnitt des Whiteboards rechnet gegen die Ränder des Fensters statt gegen eine feste Zahl. Die violetten Vermerke „Thread running at User-interactive quality-of-service class waiting on a thread without a QoS class“ sind Hinweise der Laufzeitprüfung von Xcode aus Systemframeworks, keine Fehlschläge.

### Dateiformat

Unverändert. Die Maße der Stifte liegen in den Einstellungen des Geräts, nicht in der Ablage. Bereits abgelegte Formen aus 0.5 bleiben, wie sie sind (siehe „Bekannte Grenzen“).

### Tests

- Kern, `ShapeRecognizerTests`: die Nachbildung handgezeichneter Rechtecke als fester Test mit Mindestquote (je 200 Rechtecke bei vier Eckenrundungen: mindestens 190 als Rechteck, keines als Ellipse); schräge und steile Rechtecke mit Lage und Maßen; geringe Schräglage wird gerade; Häkchen und Überlappen; „U“, Dreieck und schmale Umrisse sind kein Rechteck; schräge, fast gerade und stehende Ellipsen; die bisherigen Fälle (Raute, Trapez, Stern, Dreieck, Kreis, Linie, Pfeil) unverändert. `ShapeFollowTests`: schräge Formen folgen dem Stift um ihre Mitte, die Drehung kommt zur Schräglage hinzu.
- App, `ShapeHoldTests`: jede Stiftart ergibt in jeder Stärke ein sichtbares Maß; Messwerte der Umrechnung; Lernen je Tinte und Stärke, unabhängig von der Farbe; auf dem Blatt bekommen Form, Originalstrich und Form am Stift das Maß des letzten echten Strichs, ohne einen solchen die Umrechnung.
- Oberfläche, `testShapeStrokeMeasure` (iPad): für alle acht Stiftarten in geringster und größter Stärke eine Form vor dem ersten echten Strich, ein echter Strich und eine Form danach. Die erste Form muss sichtbar sein und in Stärke (30 %) und Deckkraft (0,05) am echten Strich liegen, die zweite genau sein Maß haben. Gemessen wich die Umrechnung in keinem Fall um mehr als 2 % ab.
- **Prüflauf 0.5.1** (`pruefen.sh`, iPad Pro 13" und iPhone): 713 Einzeltests (305 Kern, 14 Erscheinungsbild, 394 App) und 65 Oberflächentests bestanden (auf dem iPhone 20 davon übersprungen); Zeilenabdeckung 98,6 % (iPad-Simulator), 97,4 % (iPhone-Simulator), 146 Dateien, keine Datei unter 90 %, jede Funktion aufgerufen oder begründet ausgenommen (10 Ausnahmen, unverändert); Dialogverzeichnis in Ordnung (67 Dialoge, 273 Bedienelemente, unverändert); Dokumentationsprüfung 0 Lücken, Textprüfung 389 von 389; Vorlagenprüfung ohne Beanstandung; Gegenprobe zum Dateiformat gegen 0.2, 0.3 und 0.4 bestanden; Archivieren (Release) ohne Warnung. Zusätzlich auf einem 11-Zoll-iPad im Vollbild: `testShapeStrokeMeasure`, `testShapeWhileHolding`, `testShapeOnBoard` bestanden.

## Test auf echten Geräten (21.12.2026)

- Getestet: Build 14 (Marke `v0.5.1`), über TestFlight verteilt.
- Ergebnis: erfolgreich. Die Fehler der Formenerkennung (SW-48 bis SW-50) sind behoben; SW-42 bis SW-50 sind erledigt, der Sprint „Version 0.5“ ist geschlossen.
- Alle 20 Punkte der Prüfliste am Ende dieses Dokuments sind auf echten Geräten erfolgreich durchlaufen.
- Die Entscheidungen zur Bestätigung (Nr. 1 bis 45) sind nach bestandenem Test pauschal bestätigt. Zeigt sich eine im Gebrauch als ungünstig, wird sie über einen Eintrag im Backlog geändert.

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

### Schritt 0.4.2

8. **Einband nur an Karte und Formular.** Der Auftrag nennt Raster, Liste, Seitenleiste und PDF-Export „überall, wo der Einband erscheint“. Er erscheint nur auf der Karte im Raster und in der Vorschau des Formulars; dort ist er geändert. *Verworfen:* eine Liste oder Einbände in der Seitenleiste eigens dafür einzuführen – das wäre eine neue Darstellung der Bibliothek, die der Auftrag nicht verlangt. Dasselbe gilt für das Ablegen: Ziel ist die Karte des Notizbuchs im Raster.
9. **Eine Notiz, die eine Seite nennt, die nicht da ist, wird nicht hinzugefügt** („noch nicht geladen“). *Verworfen:* die vorhandenen Seiten anfügen und die fehlende übergehen – käme die Seite später an, läge sie nur noch in der Notiz im Papierkorb. Folge: Eine Notiz, deren Seitenordner wirklich verloren ist, lässt sich nicht hinzufügen (siehe „Bekannte Grenzen“).
10. **Scheitert ein Schreibschritt, werden die Kopien wieder entfernt** – auch wenn nur noch der Papierkorb fehlte. *Verworfen:* die Seiten stehen lassen und nur melden; der Nutzer hätte dann die Seiten doppelt und keinen Hinweis mit „Rückgängig“.
11. **Aufträge der angefügten Seiten bekommen neue Kennungen**, wie beim Duplizieren einer Seite. *Verworfen:* Kennungen behalten – nach dem Wiederherstellen der Notiz gäbe es dieselbe Kennung in zwei Dokumenten.
12. **Der Hinweis bleibt 8 Sekunden und endet mit dem Öffnen eines Dokuments.** „Rückgängig“ entfernt die angefügten Seiten samt allem, was inzwischen darauf geschrieben wurde; deshalb wird es nicht mehr angeboten, sobald ein Dokument geöffnet ist. *Verworfen:* den Hinweis über dem geöffneten Notizbuch stehen lassen.
13. **„Rückgängig“ entfernt nur die Anhänge, die das Hinzufügen gebracht hat**, und nur, wenn keine andere Seite auf sie verweist. *Verworfen:* das allgemeine Aufräumen unbenutzter Anhänge des Notizbuchs – es löschte auch, was mit dem Vorgang nichts zu tun hat.
14. **Annahme beim Darüberziehen: Rahmen in der Akzentfarbe, leichte Vergrößerung.** Der Auftrag lässt die Gestalt offen. *Verworfen:* nur die Vergrößerung (zu unauffällig) oder ein Zeichen über dem Einband (verdeckt Titel oder Bild).
15. **Die gezogene Notiz ist eine eigene Art, die nur innerhalb der App gilt.** *Verworfen:* die Kennung als Text zu übertragen – andere Apps nähmen beim Ziehen im geteilten Bildschirm eine Zeichenkette ohne Sinn an.

### Schritt 0.4.3

16. **Voller Umfang statt Mindestumfang:** Umwandeln vor dem Abheben, die Form folgt dem Stift. Der Versuch im Simulator hat gezeigt, dass sich der laufende Strich zuverlässig abbrechen lässt. *Verworfen:* der Mindestumfang (Form steht mit dem Umwandeln fest) – er wäre nur zulässig gewesen, wenn PencilKit den vollen Weg nicht trüge.
17. **Der Originalstrich für „Rückgängig“ entsteht aus den mitverfolgten Berührungen**, in Tinte, Farbe und Stärke des Stifts. PencilKit gibt den laufenden Strich nicht heraus. *Verworfen:* (a) auf „Rückgängig bringt den Originalstrich“ zu verzichten – der Auftrag verlangt es; (b) den Strich erst von PencilKit fertigstellen zu lassen und dann zu ersetzen – das ist der bisherige Weg nach dem Abheben, den der Auftrag gerade ablösen will. Folge: Der zurückgeholte Originalstrich hat gleichmäßige Stärke, ohne den Druckverlauf (siehe „Bekannte Grenzen“).
18. **Geschlossene Formen folgen um ihre Mitte** (Größe aus dem Abstand, Drehung aus dem Winkel des Stifts), mit Ruhezone und Einrasten der Drehung. Der Auftrag nennt „Größe und Drehung“, nicht die Regel. *Verworfen:* die gegenüberliegende Ecke festzuhalten – der Stift ruht bei einem geschlossenen Strich an beliebiger Stelle des Umrisses, eine „gegenüberliegende Ecke“ gibt es dort nicht verlässlich.
19. **Der Hinweis steht am unteren Rand und ist kein Eintrag des Dialogverzeichnisses.** Am oberen Rand verschöbe er das Blatt (die Leisten dort zählen seit 0.4 als Rand der Anzeige) und unterbräche damit das Schreiben. Er hat kein Bedienelement; belegt ist er durch Einzel- und Oberflächentest. *Verworfen:* ein Eintrag mit Ausnahme im Verzeichnis – das Verzeichnis führt, was sich bedienen lässt.
20. **Der Hinweis erscheint beim ersten Einschalten, nicht beim ersten Öffnen eines Dokuments.** Die Formenerkennung ist im Ausgangszustand eingeschaltet; der Auftrag nennt ausdrücklich das Einschalten des Knopfs. *Verworfen:* ihn zusätzlich beim ersten Schreiben zu zeigen – er unterbräche Nutzer, die die Funktion nicht suchen.
21. **Am Lineal bleibt es beim Umwandeln nach dem Abheben.** *Verworfen:* auch dort vor dem Abheben umzuwandeln – die Form läge neben dem Lineal, weil PencilKit den Strich ausrichtet, die Berührung aber nicht.
22. **Ein zweiter Finger oder ein langer Druck lässt eine Form am Stift feststehen**, statt sie zu verwerfen. *Verworfen:* verwerfen – der Strich wäre ohne Zutun des Nutzers weg.
23. **Lupenfenster: eigene Geste nur für Finger auf der Zeichenfläche.** *Verworfen:* den Rahmen selbst Berührungen im Inneren annehmen zu lassen – ob Finger oder Stift, steht beim Treffertest noch nicht verlässlich fest; der Stift hätte im Inneren nicht mehr schreiben können.
24. **Im Modus „Textfelder und Bilder“ behält ein Element im Fenster seine Berührung;** daneben verschiebt der Finger das Fenster. *Verworfen:* das Verschieben im Inneren in diesem Modus ganz abzustellen.
25. **Bedienungshilfen: vier Aktionen zum Verschieben am Rahmen.** Der Auftrag verlangt nur „ergänzen“. *Verworfen:* allein ein Hinweistext – VoiceOver-Nutzer konnten das Fenster bisher nur über die Knöpfe des Streifens versetzen.

### Schritt 0.4.4

26. **Dieselbe Leiste, nicht eine zweite.** Die Übung benutzt die Ansicht der Stiftleiste der Notizen mit einer Auswahl von Knöpfen. *Verworfen:* eine eigene, kleinere Leiste für das Üben – der Auftrag verlangt „gestaltet und bedient wie die Stiftleiste der Notizen“, und zwei Leisten liefen auseinander.
27. **Die Leiste steht auch bei „Schritt für Schritt“.** Dort wird nicht gezeichnet; der Auftrag nennt aber alle Übungsarten. *Verworfen:* sie dort auszublenden – die Übung spränge beim Wechsel der Art, und der Stift ließe sich nicht vorab wählen.
28. **„Mit dem Finger zeichnen“ ist in der Kopie eingeschaltet**, auch wenn es in den Notizen aus ist. Beim Üben zeichnete bisher immer auch der Finger. *Verworfen:* den Schalter der Notizen zu übernehmen – wer dort nur mit dem Stift schreibt, stünde beim Üben ohne Stift vor einem Feld, das nichts annimmt, ohne zu wissen, warum.
29. **Auf dem iPhone gibt es den Schalter nicht; der Finger zeichnet immer.** *Verworfen:* den Schalter zu zeigen – ausgeschaltet ließe sich auf dem iPhone gar nicht mehr zeichnen.
30. **Eigene Rückgängig-Folge aus ganzen Ständen, je Übungsart.** *Verworfen:* die Folge von PencilKit – nach „Leeren“ oder einem Wechsel der Übungsart brächte sie Zurückgenommenes wieder (SW-47); und eine gemeinsame Folge für beide Übungsarten – „Rückgängig“ änderte dann ein Feld, das gerade nicht zu sehen ist.
31. **„Leeren“ ist ein Schritt für „Rückgängig“.** Der Auftrag nennt es nicht. *Verworfen:* „Leeren“ endgültig – ein versehentlicher Tipp kostete die ganze Übung.
32. **Die Rückgängig-Folge gilt, solange die Übung offen ist.** *Verworfen:* sie abzulegen – die Übungszeichnung selbst wird auch nicht abgelegt.
33. **Übernehmen behält die Strichstärke und rechnet nur die Lage um.** Der Auftrag verlangt „so, wie sie gezeichnet sind (Stift, Farbe, Stärke)“. *Verworfen:* wie bisher als Ganzes verkleinern – die Striche würden dünner als gezeichnet. Ein punktgenau radierter Strich wird weiter als Ganzes umgerechnet, weil seine Maske sonst nicht mehr passte (siehe Grenzen).
34. **Die Belegung der Gesten am Apple Pencil kommt aus den Einstellungen des Geräts**, nicht aus der Kopie. *Verworfen:* sie mit zu kopieren – eine spätere Änderung in den Einstellungen gälte beim Üben nicht, und eine zweite Stelle zum Einstellen gibt es nicht.
35. **„Voriges Werkzeug“ wechselt beim Üben zwischen Stift und Radierer**, weil es dort kein anderes Werkzeug gibt.
36. **Die runde Stiftpalette öffnet sich beim Üben über Knopf, Menü oder Geste am Stift, nicht über einen langen Druck.** Im Zeichenfeld dient der lange Druck auf Blatt und Fläche dem Erfassen von Aufträgen; die gibt es beim Üben nicht. *Verworfen:* den langen Druck auch im kleinen Zeichenfeld – er verwürfe beim Durchpausen leicht einen bewusst gesetzten Punkt.
37. **Das Lineal gilt je Übung und ist nicht gespeichert**, wie in den Notizen je geöffnetem Dokument.

### Nachtrag 0.5.1

38. **Das Maß der Form kommt aus echten Strichen desselben Stifts, sonst aus Messwerten je Tinte.** *Verworfen:* (a) nur die Umrechnung aus Messwerten – sie ist ohne Druck gemessen und träfe den Strich eines Apple Pencil nicht, der je nach Druck und Neigung breiter oder schmaler zeichnet; (b) den letzten Strich der Zeichnung in gleicher Tinte als Vorlage zu nehmen – er kann mit anderer Stärke gezeichnet sein; (c) den Strich von PencilKit fertigstellen zu lassen und erst dann zu ersetzen – das ist der Weg von 0.4, die Form erschiene erst nach dem Abheben.
39. **Das gelernte Maß liegt in den Einstellungen des Geräts.** *Verworfen:* nur im Arbeitsspeicher – nach jedem Neustart gälte bis zum ersten Strich wieder die Umrechnung.
40. **Ein gemessener Strich gilt, wie er ist; nur die Umrechnung hat eine untere Grenze (1,5 Punkt).** *Verworfen:* auch gemessene Maße anzuheben – ein fein gezeichneter Bleistiftstrich bekäme eine dickere Form.
41. **Die Form gewinnt, die am besten passt; passt keine, bleibt der Strich.** *Verworfen:* (a) nur die Schwelle der Ellipse zu verschärfen – Rechtecke mit runden Ecken blieben dann unerkannt statt falsch erkannt; (b) eine Rangfolge (erst Rechteck, dann Ellipse) – ein Kreis mit vier flachen Stellen würde zum Rechteck.
42. **Schräge Rechtecke und Ellipsen behalten ihre Lage, bis 12 Grad wird gerade gerichtet.** Der Vorschlag nannte schräge Rechtecke; die Ellipse folgt derselben Regel, damit eine schräg gezeichnete Ellipse nicht in ihr umschließendes Rechteck gelegt wird. *Verworfen:* immer gerade richten – ein bewusst schräg gezeichnetes Rechteck würde verdreht; und nie gerade richten – fast niemand zeichnet von Hand genau waagerecht.
43. **Rauten, Trapeze und Parallelogramme bleiben, wie sie sind.** *Verworfen:* sie zum Rechteck zu machen – das änderte, was gezeichnet wurde.
44. **Bereits abgelegte Formen aus 0.5 werden nicht nachträglich geändert.** Unsichtbar dünne Formen (SW-48) stehen weiter in der Ablage. *Verworfen:* sie beim Laden selbsttätig zu verbreitern – das ändert abgelegte Zeichnungen und wird nur mit ausdrücklicher Zustimmung getan.
45. **Oberflächentests im Modus „Fenster-Apps“ gelten als erwartete Fehlschläge mit Begründung.** *Verworfen:* (a) sie dort zu überspringen – was dort läuft, soll weiter laufen; (b) jeden Test an ein Fenster anzupassen, das über den Bildschirmrand ragt – der Zustand ist einer des Simulators, die Tests prüften dann ihn und nicht die App.

## Bekannte Grenzen

- **Entferntes und andere Geräte:** Der Vermerk gilt auf dem Gerät, auf dem der Nutzer den Strich entfernt hat. Vereinigt ein **anderes** Gerät eine Konfliktkopie, die den Strich noch führt, steht er dort und in der Ablage wieder – bis das Gerät mit dem Vermerk die Seite oder Kachel das nächste Mal lädt oder abgleicht; dann wird er entfernt und der bereinigte Stand geschrieben. Vorschaubild, Suche und PDF einer nicht geöffneten Seite können ihn bis dahin zeigen.
- **Handschrift im Knoten:** Der Vermerk wirkt beim Auflösen einer Konfliktkopie. Sonst gilt für die Handschrift eines Knotens wie bisher der jüngere Stand als Ganzes; ein strichweises Zusammenführen gibt es dort nicht.
- **Neuinstallation:** Mit der App verschwinden ihre Vermerke; danach gilt wieder nur der Vergleich mit dem gemeinsamen Stand.
- **Hinzufügen und verlorene Seiten:** Nennt eine lose Notiz eine Seite, deren Ordner es nicht mehr gibt, lässt sie sich keinem Notizbuch hinzufügen; die App meldet „noch nicht geladen“. Öffnen und Bearbeiten der Notiz bleiben wie bisher möglich.
- **„Rückgängig“ nach dem Hinzufügen** gibt es nur im Hinweis. Danach lässt sich die Notiz aus dem Papierkorb holen, die Seiten im Notizbuch werden von Hand entfernt.
- **Hinzufügen bei zwei Geräten gleichzeitig:** Fügen zwei Geräte dieselbe Notiz zur selben Zeit hinzu, stehen ihre Seiten zweimal im Notizbuch; verloren geht nichts.
- **Einbandbild:** Ein sehr schmales Bild (etwa ein Panorama) erscheint entsprechend klein, weil es ganz zu sehen sein soll.
- **Originalstrich nach „Rückgängig“ der Formenerkennung:** Er stammt aus den mitverfolgten Berührungen und hat gleichmäßige Stärke; der Druckverlauf des Stifts fehlt. Wird erst nach dem Abheben umgewandelt (Lineal, Ruhezeit erst beim Abheben erreicht), ist es der Strich von PencilKit.
- **Form am Stift und Lineatur:** Die Form rastet nicht an Linien oder Kästchen ein; nur die Drehung rastet auf die ursprüngliche Lage.
- **Abbrechen des laufenden Strichs:** PencilKit hat dafür keinen dokumentierten Aufruf. Der Weg ist im Simulator (iOS 27.2) belegt und wird seit 0.2 für den langen Druck benutzt; ändert ihn eine künftige Systemversion, zeigt das der Oberflächentest `testShapeWhileHolding` (in der Ablage stünde ein zusätzlicher Strich).
- **Lupenfenster und Finger:** Im Inneren verschiebt der Finger nur, wenn „Mit dem Finger zeichnen“ aus ist. Zwei Finger rollen und zoomen das Blatt wie bisher, auch über dem Fenster.
- **Ursache in PencilKit:** Das Verhalten ist beobachtet und durch Gegenproben eingegrenzt, nicht dokumentiert. Es ist im Simulator (iOS 27.2) nachgestellt; dass die Behebung mit echtem Stift ebenso wirkt, steht in der Prüfliste.
- **Übernehmen und punktgenaues Radieren:** Ein Strich, von dem beim Üben punktgenau ein Stück radiert wurde, wird beim Übernehmen als Ganzes verkleinert; seine Stärke folgt dabei dem Maßstab. Alle anderen Striche behalten ihre Stärke.
- **Übungszeichnung und Rückgängig-Folge** bestehen, solange die Übung offen ist; nach dem Schließen ist das Zeichenfeld leer, wie bisher.
- **Stiftleiste des Übens je Gerät:** Sie wird nicht abgeglichen, wie die der Notizen. Eine spätere Änderung der Stiftleiste der Notizen kommt beim Üben nicht an; die Kopie entsteht nur einmal.
- **Maß der Form vor dem ersten Strich:** Mit einem Stift, mit dem auf dem Gerät noch nie gezeichnet wurde, gilt die Umrechnung aus Messwerten. Sie ist ohne Druck gemessen; mit dem Apple Pencil kann die erste Form etwas schmaler oder breiter sein als der folgende Strich. Nach dem ersten gewöhnlichen Strich gilt dessen Maß.
- **Form gleichmäßiger Stärke:** Die Form hat überall dieselbe Stärke, auch bei Füller und Kalligrafiefeder; den Verlauf eines echten Strichs bildet sie nicht nach.
- **Abgelegte Formen aus 0.5:** Formen, die mit 0.5 zu dünn oder zu dick abgelegt wurden, bleiben so. Unsichtbar dünne Formen des Fineliners stehen weiter in der Zeichnung; sie lassen sich mit der Auswahllinie fassen und löschen.
- **Sehr runde Rechtecke:** Ab Ecken mit etwa 30 % der kurzen Seite als Halbmesser wird ein kleiner Teil (in der Nachbildung 5 bis 10 %) als Ellipse erkannt; die Form liegt dann tatsächlich zwischen beiden.
- **Schräge Form am Stift:** Beim Weiterziehen rastet die Drehung auf die erkannte Lage, nicht auf die Waagerechte.
- **Simulator im Modus „Fenster-Apps“:** Oberflächentests gelten nur im Vollbild; dort gemeldete erwartete Fehlschläge sagen nichts über die App.

## Prüfliste für echte Geräte

Ergänzt die Prüfliste aus 0.4.

1. **SW-47, Lupenleiste und Stift:** Lupenleiste öffnen, zwei Striche im Streifen schreiben, zweimal „Rückgängig“, weiterschreiben – im Streifen und auf dem Blatt. Die zurückgenommenen Striche bleiben weg, auch nach Blättern und erneutem Öffnen. Dasselbe mit zwei Strichen direkt auf dem Blatt bei offener Lupe, und mit dem Radierer im Streifen.
2. **Entferntes und das zweite Gerät:** Notiz auf iPad und iPhone öffnen, auf dem iPad einen Strich schreiben, warten, bis er auf dem iPhone steht, auf dem iPad zurücknehmen und weiterschreiben. Der Strich bleibt auf beiden Geräten weg.
3. **Einbandbilder (SW-42):** je ein Bild im Hoch- und im Querformat aus Fotos wählen – das ganze Bild ist zu sehen, daneben die Einbandfarbe; hell und dunkel; Karte und Formular.
4. **Notiz auf Notizbuch ziehen (SW-43), iPad und iPhone:** lose Notiz lange drücken und auf ein Notizbuch ziehen; das Notizbuch zeigt die Annahme; Hinweis mit „Rückgängig“. Dasselbe über „Zu Notizbuch hinzufügen …“. Mit einer mehrseitigen Notiz mit Handschrift, Bild, PDF-Seite und Auftrag: Alles steht am Ende des Notizbuchs, die Aufträge in seiner Auftragsliste.
5. **Abgleich der angefügten Seiten:** Notizbuch auf dem zweiten Gerät geöffnet lassen, auf dem ersten eine Notiz hinzufügen – die Seiten erscheinen dort; ebenso verschwinden sie nach „Rückgängig“.
6. **Formenerkennung mit echtem Ruhen (SW-44):** mit dem Apple Pencil Linie, Pfeil, Kreis, Rechteck und Dreieck zeichnen und den Stift am Ende ruhen lassen, ohne abzuheben – die Form erscheint sofort und leuchtet kurz auf. Prüfen, ob 0,45 s mit echtem Stift passen (zu früh beim langsamen Schreiben, zu spät beim Warten).
7. **Form am Stift:** nach dem Umwandeln weiterziehen, ohne abzuheben – die Linie folgt mit dem Ende; Kreis und Rechteck werden größer und kleiner und drehen sich; mit dem Abheben steht die Form. Einmal „Rückgängig“ bringt den Originalstrich. Auf Blatt, Whiteboard, in der Handschrift der Mindmap und im Schreibstreifen der Lupe.
8. **Hinweis zur Formenerkennung:** Formenerkennung aus- und wieder einschalten – der Hinweis erscheint einmal am unteren Rand, stört das Schreiben nicht und verschwindet; danach nie wieder. (Erscheint nur, wenn er auf dem Gerät noch nicht gezeigt wurde.)
9. **Formenerkennung am Lineal:** Lineal einschalten, Linie am Lineal ziehen und ruhen – die Linie liegt am Lineal.
10. **Lupenfenster mit Finger und Stift (SW-46):** „Mit dem Finger zeichnen“ aus – der Finger fasst das Fenster im Inneren und verschiebt es, der Stift schreibt im Inneren und verschiebt nur am Rand; Größe am Griff (auch nach außen ziehen); Blatt außerhalb des Fensters mit dem Finger rollen. „Mit dem Finger zeichnen“ an – der Finger schreibt im Inneren, verschoben wird am Rand. Mit aufgelegter Handfläche schreiben: Das Fenster darf dabei nicht wandern.
11. **Stiftleiste beim Üben mit eigenen Vorlagen (SW-45):** eine eigene Vorlage öffnen, durchpausen und frei üben – Stift wechseln, Farbe und Stärke im Fenster des Stifts ändern, Stift über „+“ hinzufügen, Stifte durch Halten umordnen, Radierer (ganze Striche und punktgenau), Lineal, runde Stiftpalette; Rückgängig und Wiederholen, „Leeren“ und wieder zurück. Mit dem Apple Pencil: Druck und Neigung wirken wie in der Notiz; Doppeltippen und Drücken wirken wie in den Einstellungen belegt.
12. **Getrennte Stiftleisten:** nach dem Üben eine Notiz öffnen – Stifte, Auswahl und Farben dort sind unverändert; dort einen Stift ändern und wieder üben – die Stiftleiste des Übens ist unverändert.
13. **„Mit dem Finger zeichnen“ beim Üben (iPad):** ausschalten – der Finger zeichnet nicht, die aufgelegte Hand hinterlässt nichts; der Stift zeichnet.
14. **Übernehmen:** mit Füller, Buntstift und Textmarker in verschiedenen Farben und Stärken üben, „In eine Notiz übernehmen“ – in der Notiz sehen die Striche aus wie gezeichnet, nur kleiner in der Lage, nicht dünner.
15. **Stiftleiste beim Üben auf dem iPhone:** Leiste und Menü „Mehr“ lassen sich mit dem Finger bedienen; Fenster des Stifts, „+“ und die runde Stiftpalette passen auf den Bildschirm.
16. **Stärke der Form (SW-48, SW-49):** mit jeder Stiftart in geringster, mittlerer und größter Stärke erst einen gewöhnlichen Strich, dann eine Linie mit Ruhen am Ende zeichnen – die Form ist so stark und so deckend wie der Strich daneben; ebenso die Form, solange sie am Stift hängt. Besonders: Fineliner in geringster Stärke – die Form bleibt sichtbar.
17. **Erste Form eines Stifts:** einen Stift hinzufügen oder die Stärke ändern und sofort eine Form zeichnen, ohne vorher zu schreiben – die Form ist sichtbar und nah an der Stärke des folgenden Strichs. Mit starkem und leichtem Druck prüfen.
18. **Rechtecke (SW-50):** zwanzig Rechtecke von Hand zeichnen – mit runden Ecken, mit Überlappen am Schluss, an einer Kante begonnen, groß und klein. Sie werden Rechtecke, keine Kreise. Dazu Kreise und Ellipsen: Sie bleiben Kreise und Ellipsen.
19. **Schräge Formen:** ein Rechteck und eine Ellipse deutlich schräg zeichnen – die Form behält die Schräglage; leicht schief gezeichnete werden gerade. Auf Blatt, Whiteboard und im Schreibstreifen der Lupe.
20. **„Rückgängig“ nach der Form:** einmal zurück bringt den Originalstrich in derselben Stärke, ein zweites Mal nimmt auch ihn.
