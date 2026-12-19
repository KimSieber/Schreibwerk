# Schreibwerk v0.4 – Entwicklungsdokumentation

Stand: 19.12.2026. Version 0.4 „Abgleich zwischen Geräten, Testbefunde und Wünsche aus dem Test von 0.3“ entsteht in Zwischenschritten nach `Documentation/Schreibwerk_v0.4_Auftrag.md`; jeder Schritt wird auf iPad- und iPhone-Simulator geprüft und markiert.

**Version 0.4 ist abgeschlossen** (Marke `v0.4`, Build 12). Alle Zwischenschritte des Auftrags sind umgesetzt, im Simulator auf iPad und iPhone geprüft und markiert: `v0.3.2` (Build 11, der Testbuild) bis `v0.3.7`.
**Was fertig ist:** der neue Leseweg mit Abgleichprotokoll und Abgleichprüfung (SW-8, SW-34), die Fehler und die Stiftleiste (SW-27, SW-31, SW-21, SW-30, SW-29), die eigene Auswahl und das Symbol per Tipp (SW-39, SW-38), die fünf Wünsche (SW-28, SW-32, SW-33, SW-36, SW-37), die eigenen Vorlagen (SW-35) und die Auswertung des Testabends vom 18.12.2026.
**Nachtrag 19.12.2026 – abgenommen:** Version 0.4 (Build 12) ist auf iPad und iPhone getestet, alle neuen Funktionen ohne Fehler. Der Abgleich ist in beiden Richtungen bestätigt, auch der unten als offen genannte Fall. Die 72 Entscheidungen sind bestätigt. Einzelheiten: „Test auf echten Geräten (19.12.2026)“ am Ende.

**Was nach dem Testabend offen war:** Der Abgleich ist am Testabend im Betrieb belegt, aber **in einem Fall nicht**: dass ein auf dem iPhone neu angelegtes Dokument auf dem iPad von selbst erscheint. SW-8 und SW-34 gelten deshalb nicht als erledigt (Schritt 0.3.7, Entscheidung 71). Build 12 ist auf echten Geräten nicht getestet; alles nach dem Testbuild – Schritte 0.3.3 bis 0.3.7 – kennt nur den Simulator. Die Prüfliste am Ende beginnt mit dem offenen Fall.

Das Dokument endet mit den Entscheidungen, die der Auftrag offenließ und die auf Bestätigung warten, den bekannten Grenzen und der Prüfliste für echte Geräte.

## Zwischenschritte

| Marke | Inhalt | Stand |
|---|---|---|
| `v0.3.2` | Leseweg mit Auffrischen und drei Zuständen, „Wird geladen …“ statt leerer Inhalte, kein Schreiben bei unvollständigem Stand, laufender Abgleich der Bibliothek, des Whiteboards und der Mindmap, Abgleichprotokoll, Abgleichprüfung, Nachbildung eines Dateianbieters | fertig, Build 11 |
| `v0.3.3` | Fehler und Stiftleiste (SW-27, SW-31, SW-21, SW-30, SW-29): Vermerk des gezeichneten Stands für Vorschaubilder, Leisten als Rand der Anzeige, neue Reihenfolge der Stiftleiste mit Kürzen ins Menü „Mehr“, Stifte durch Halten und Verschieben umordnen | fertig |
| `v0.3.4` | Eigene Auswahl mit Rahmen und Griffen (verschieben, Größe ändern, duplizieren, kopieren, ausschneiden, einfügen, löschen), Symbol per Tipp setzen (SW-38, SW-39) | fertig |
| `v0.3.5` | Einbandbild, erkannter Text, Übersicht als Miniatur, gemalte Auftragszeichen, Bild im Knoten (SW-28, SW-32, SW-33, SW-36, SW-37) | fertig |
| `v0.3.6` | Eigene Vorlagen aus einem Ordner (SW-35) | fertig |
| `v0.3.7` | Abgleich fertigstellen nach Auswertung der Protokolle (SW-8, SW-34) | fertig; ein Fall des Abgleichs unbelegt |
| `v0.4` | Abschluss: Version 0.4, Build 12; Gesamtkonzept und Arbeitsgrundlage fortgeschrieben | fertig, Build 12 |

## Schritt 0.3.2 – Leseweg, Abgleichprotokoll und Abgleichprüfung

### Ausgangslage

Im Test von 0.3 kam auf echten Geräten nichts an, was ein anderes Gerät geschrieben hatte: Ein auf dem iPhone angelegtes Notizbuch erschien auf dem iPad auch nach einem Neustart nicht, obwohl es beim Anbieter lag; erst die erneute Wahl desselben Ordners zeigte es. Der Quelltext bis 0.3 las Ordner mit `FileManager.contentsOfDirectory` und fragte vor jedem Lesen mit `fileExists`, ob es eine Datei gibt. Hinter einem Dateianbieter beschreibt beides nur, was das Gerät schon kennt: Ein Ordner, den das System seit dem letzten Abruf nicht neu aufgezählt hat, nennt neue Einträge nicht, und eine Datei, die es gibt, die aber noch nicht geladen ist, „existiert nicht“. Aus „weiß ich noch nicht“ wurde so „gibt es nicht“ – leere Bibliothek, leere Seite, und im schlimmsten Fall ein Schreiben über einen Stand, den das Gerät nie gesehen hatte.

Schritt 0.3.2 ändert den Leseweg grundsätzlich und macht ihn messbar. Ob er auf echten Geräten wirkt, zeigt der Testabend; der Schritt liefert dafür das Werkzeug (Abgleichprotokoll, Abgleichprüfung) und alle Wege, die das System anbietet, einzeln schaltbar.

### Was das System anbietet (Grundlage)

Vor der Umsetzung ist die Dokumentation von Apple zu Dateianbietern, koordiniertem Zugriff und Platzhaltern durchgesehen worden. Ergebnis:

- Es gibt **keine dokumentierte Schnittstelle**, mit der eine App den Dateianbieter eines Dritten zwingt, einen Ordner neu aufzuzählen. Die Dateien-App verwendet dafür Mittel, die Apps nicht offenstehen.
- Dokumentierte Hebel, die ein Auffrischen auslösen oder begünstigen können: ein **koordinierter Lesezugriff** (`NSFileCoordinator`) auf den Ordner; ein angemeldeter **Beobachter** (`NSFilePresenter`) auf dem Ordner, dessen erneutes Anmelden nach der Rückkehr in den Vordergrund den Hinweis wiederholt; **ausdrückliches Anfordern** (`startDownloadingUbiquitousItem`) für Ordner und Platzhalter; die Abfrage der **Werte zugesagter Einträge** (`promisedItemResourceValues`); das **erneute Auflösen des Lesezeichens** und ein neu begonnener Zugriff auf den gewählten Ordner – das ist, was die „erneute Ordnerwahl“ im Test bewirkt hat.
- Platzhalter („dataless files“) erkennt man am Dateisystem (`SF_DATALESS`); ihr Inhalt wird beim koordinierten Lesen geladen.
- In den Entwicklerforen von Apple sind zwei Anfragen zu genau diesem Verhalten (Ordner eines fremden Anbieters zeigt neue Einträge erst nach Besuch in der Dateien-App) ohne Lösung geblieben.

Daraus folgt der Aufbau: jeder Hebel eine Stufe, die Stufen bauen aufeinander auf, und die Abgleichprüfung misst auf dem echten Gerät, ab welcher Stufe eine Probe des anderen Geräts zu sehen ist.

### Leseweg

Der Dateizugriff des Kerns (`FileAccess`) arbeitet über eine Schnittstelle zum Dateisystem (`FileBackend`). Die echte Umsetzung ist `DiskBackend`, die Nachbildung eines Anbieters für Tests `ProviderDouble`.

**Stufen des Auffrischens** (`RefreshLevel`), in den Einstellungen wählbar; jede schließt die niedrigeren ein:

| Stufe | Bedeutung |
|---|---|
| 0 | wie bisher: ohne Koordination lesen (nur zum Vergleich und für die Abgleichprüfung) |
| 1 | koordinierter Lesezugriff auf den Ordner, darin auflisten mit Ressourcenwerten |
| 2 | zusätzlich ein angemeldeter Beobachter auf dem Ordner |
| 3 | zusätzlich ausdrückliches Anfordern für Ordner und Platzhalter |
| 4 | zusätzlich Lesezeichen neu auflösen, Zugriff neu beginnen, Werte zugesagter Einträge abfragen |

**Drei Zustände statt zwei.** Ein Eintrag ist *vorhanden*, *fehlt* oder ist *noch nicht geladen*. „Fehlt“ heißt: Der Ordner darüber ist aufgefrischt und nennt den Eintrag nicht. Alles andere – Platzhalter, ein Ordner, der sich nicht auffrischen ließ, eine überschrittene Frist – ist „noch nicht geladen“ und wird als Fehler `StorageError.notLoaded` gemeldet. Die Abfrage `exists` vor dem Lesen ist aus dem Leseweg entfernt; sie dient nur noch als Vorauswahl dort, wo anschließend genau geprüft wird.

**Fristen.** Das Auffrischen eines Ordners wartet höchstens 5 Sekunden, das Laden einer Datei höchstens 20 Sekunden; danach gilt „noch nicht geladen“. Alle Zugriffe laufen wie bisher außerhalb des Hauptfadens (`LibraryService`); die Oberfläche wartet nie auf die Ablage.

**Wann aufgefrischt wird.** Der Auftrag verlangt das Auffrischen „auf jeder Ebene vor dem Auflisten“. Wörtlich umgesetzt – jeder Unterordner bei jedem Zugriff – war das messbar zu teuer (siehe „Messungen“): Ein Whiteboard mit 400 Kacheln öffnete in 6,5 statt unter 2 Sekunden, und der laufende Vergleich hätte das Gerät dauernd beschäftigt. Der Auftrag verlangt zugleich, dass das Auffrischen „weder die Oberfläche bremsen noch den Akku merklich belasten“ darf. Umgesetzt ist deshalb:

- **Auflisten ist immer streng:** Wer einen Ordner auflistet, bekommt ihn aufgefrischt, samt der Ordner darüber bis zur Wurzel der Ablage (je Ordner höchstens alle 2 Sekunden).
- **Einzelne Datei bei Bedarf:** Was am Gerät liegt, gilt als vorhanden und wird gelesen. Liegt es nicht da, wird der Ordner aufgefrischt, bevor „fehlt“ gesagt wird. Wo es auf den jüngsten Stand ankommt – vor geschütztem Schreiben, beim Prüfen, ob ein Dokument gelöscht wurde –, wird ausdrücklich streng gefragt.
- **Im Blick immer:** Beim Vergleich der Stände eines geöffneten Dokuments werden der Ordner des Dokuments, seine Unterordner und alles, was gerade gezeigt wird (die gezeigte Seite, die geladenen Kacheln), bei jedem Durchgang aufgefrischt.
- **Der Rest reihum:** Die übrigen Unterordner (andere Seiten, nicht geladene Kacheln, in der Bibliothek die Ordner der einzelnen Dokumente) kommen reihum an die Reihe – 8 je Durchgang, jeder höchstens alle 30 Sekunden; dazwischen zählt, was das Gerät sieht.
- **Viele kleine Dateien in einem Zug:** Die Angaben zu den Kacheln einer Fläche (`kachel.json`) liest das Verzeichnis gemeinsam – die Koordination wird für alle Dateien einmal vorbereitet (`FileBackend.readAll`, `FileAccess.readAll`). Je Datei bleibt es bei den drei Zuständen.
- **`prepare` frischt zuerst die Wurzel auf**, bevor die Kennung gelesen oder angelegt wird; eine veraltete Wurzel führt nicht mehr zu einer zweiten Kennung oder zu doppelt angelegten Ordnern.

### Nichts Leeres zeigen, nichts Unvollständiges überschreiben

- **Notiz:** Nennt die Beschreibung Seiten, von denen auf dem Gerät noch keine angekommen ist, zeigt der Editor „Wird geladen …“ und versucht es selbsttätig erneut. Bisher wurden solche Seiten als fehlend aus der Notiz genommen und die Notiz geschrieben. Jetzt wird in diesem Zustand nichts ersetzt und nichts geschrieben.
- **Seite und Seitenübersicht:** Eine Seite, deren Dateien noch nicht geladen sind, erscheint als „wird geladen“, nicht als leeres Blatt; die Miniatur zeigt eine Fortschrittsanzeige und versucht es bis zu 20-mal im Abstand von 3 Sekunden erneut. Ein Vorschaubild wird nur für Seiten neu gezeichnet, deren Inhalt vollständig vorliegt.
- **Whiteboard und Mindmap:** Solange Kacheln, Elemente oder Knoten nicht geladen sind, liegt „Wird geladen …“ über der Fläche; das Vorschaubild wird in diesem Zustand nicht neu geschrieben. Eine Mindmap, deren Knoten noch nicht geladen sind, bekommt kein neues Thema (bisher entstand eines und wurde geschrieben).
- **Übungsstand (Zeichnen lernen):** Solange der Stand einer Vorlage nicht geladen ist, sind „Geübt“ und „Zurücksetzen“ gesperrt.
- **Bibliothek:** Ein Dokument, dessen Ordner da ist, dessen Beschreibung aber noch fehlt, erscheint als Karte „Wird geladen …“. Bleibt es 60 Sekunden dabei, zählt es zu den Einträgen, die sich nicht lesen lassen; deren Zahl steht in einem Hinweis über dem Raster. Lässt sich die Bibliothek nicht vollständig lesen, bleibt der zuletzt bekannte Stand stehen, ein Hinweis sagt es – es erscheint keine Fehlermeldung und keine leere Bibliothek.
- **Geschütztes Schreiben:** Bevor über einen bekannten Stand geschrieben wird, wird der Ordner aufgefrischt und der Stand verglichen; weicht er ab, wird zusammengeführt statt überschrieben.

### Bibliothek gleicht laufend ab

Die Bibliothek wird neu gelesen: beim Start, bei der Rückkehr in den Vordergrund, beim Ziehen nach unten, nach dem Schließen eines Dokuments und, solange sie zu sehen ist, alle 15 Sekunden. Der Durchgang in Abständen liest nicht die ganze Bibliothek, sondern vergleicht Stände (Änderungszeit und Größe der Beschreibungen); nur bei einer Abweichung wird neu gelesen. Auf der Wurzel und auf `Notizen/`, `Ordner/` und `Flaechen/` sind Beobachter angemeldet (`FolderHints`); meldet einer eine Änderung, folgt der Vergleich nach einer Sekunde. Im Hintergrund ruhen Beobachter und Durchgang; bei der Rückkehr werden die Beobachter neu angemeldet.

Ziel des Auftrags: eine Änderung erscheint in der Bibliothek binnen 30 Sekunden, im geöffneten Dokument binnen 10 Sekunden – gerechnet ab dem Zeitpunkt, an dem der Anbieter sie auf das Gerät gebracht hat. Den Transport selbst kann die App nicht beschleunigen.

### Geöffnete Notiz

Der Abgleich der geöffneten Notiz (`NoteSync`, `NoteWatcher`) vergleicht jetzt aufgefrischte Stände: der Ordner der Notiz, `Seiten/` und die gezeigte Seite bei jedem Durchgang, die übrigen Seiten reihum. Die Regeln des Zusammenführens sind unverändert (Handschrift strichweise, Elemente je Element, fremde Striche erst in einer Schreibpause).

### Whiteboard und Mindmap gleichen wie die Notiz ab

Bisher führten Whiteboard und Mindmap nur beim Speichern, beim Nachladen und über Konfliktkopien zusammen. Jetzt beobachten sie ihren Ordner wie die Notiz und vergleichen zusätzlich alle 4 Sekunden die Stände:

- Geänderte und neue Kacheln, Elemente und Knoten eines anderen Geräts werden übernommen; fremde Striche erscheinen erst in einer Schreibpause, fremde Änderungen an Elementen erst, wenn keines gewählt ist.
- Eigene, noch nicht gespeicherte Änderungen gehen nie verloren: Sie werden mit dem fremden Stand zusammengeführt (Striche strichweise, Elemente und Knoten je Stück nach jüngerem Stand).
- **Woanders gelöscht oder in den Papierkorb gelegt:** Ohne eigene ungespeicherte Änderungen meldet das Dokument es und schließt sich; es wird nichts geschrieben. Mit eigenen Änderungen bleibt das Dokument erhalten: Beschreibung, geladene Kacheln, Elemente und Knoten werden neu geschrieben, eine Meldung sagt es. Vor jedem Speichern wird geprüft, ob es das Dokument noch gibt, damit ein Speichern ein gelöschtes Dokument nicht in Bruchstücken wieder anlegt.

### Abgleichprotokoll

Unter `Protokoll/<Gerätekennung>/` der Ablage liegt je Tag eine Datei (`JJJJ-MM-TT.log`). Jede Zeile ist ein JSON-Objekt; die erste nennt Gerät, System, Version und Build. Festgehalten werden: jedes Auffrischen eines Ordners (Stufe, Einträge vorher und nachher, Dauer, Ergebnis), das Lesen von Dateien, die nicht sofort vorlagen, jede Entscheidung des Abgleichs (übernommen, zusammengeführt, verworfen, gelöscht gemeldet), Schreiben und Suchen der Proben samt Ergebnis und – für den Befund zur leeren Miniatur auf dem iPhone (SW-27) – je Miniatur, woher ihr Bild stammt (Datei, neu gezeichnet, Platzhalter, noch nicht geladen) und wie groß es ist. Das Protokoll enthält Dateinamen der Ablage, aber keine Inhalte. Ein Auffrischen, das für denselben Ordner denselben Stand ergibt wie das vorige, wird nur einmal je Minute festgehalten – so zeigt das Protokoll, dass aufgefrischt wurde und nichts Neues kam, ohne zu wachsen; geschrieben wird gesammelt alle 10 Sekunden und beim Wechsel in den Hintergrund. Die Gerätekennung besteht aus dem Gerätetyp und acht zufälligen, je Installation gemerkten Zeichen; sie enthält keinen Gerätenamen.

Der Schalter „Abgleichprotokoll“ in den Einstellungen ist im Auslieferungszustand aus. Die Abgleichprüfung schaltet das Protokoll für 24 Stunden ein. Protokolle, die älter als 14 Tage sind, löscht das Gerät, das sie geschrieben hat.

### Abgleichprüfung

Einstellungen → „Abgleichprüfung“:

- **„Probe schreiben“** legt unter `Protokoll/Proben/` einen neuen Ordner mit einer Datei, darin einen tiefen Unterordner mit einer Datei und ändert die Zählerdatei des Geräts. Das sind die vier Fälle des Befunds: neuer Ordner, Datei im neuen Ordner, Datei im tiefen Unterordner, geänderte Datei.
- **„Proben suchen“** geht die Stufen 0 bis 4 nacheinander durch und zeigt je anderem Gerät und je Fall, ab welcher Stufe dessen jüngste Probe zu sehen war – oder „nicht gesehen“.
- Liegt die Ablage im Dokumentenordner der App, sagt die Seite, dass an der Prüfung kein Anbieter beteiligt ist.
- Darunter ließ sich im Testbuild die Stufe wählen, mit der das Gerät im Betrieb auffrischt. Seit Schritt 0.3.7 ist sie fest (Stufe 4), und die Suche sieht nach Wartezeiten erneut nach – siehe dort.

Die Seite steht im Dialogverzeichnis (im Testbuild fünf, seit 0.3.7 vier Bedienelemente unter „Einstellungen“) und ist durch `testDialogSyncProbe` belegt.

### Nachbildung eines Dateianbieters

`ProviderDouble` (Kern) bildet nach, was im Test beobachtet wurde: Ein zweites Gerät schreibt „beim Anbieter“; die lokale Kopie erfährt davon erst durch ein Auffrischen, und zwar je nach Einstellung ab einer bestimmten Stufe, gar nicht oder erst nach Ablauf der Frist. Dateien können als Platzhalter ankommen. Zu jedem Fall des Befunds zeigt ein Test zuerst den Fehler des alten Lesewegs (Stufe 0) und dann das Verhalten mit Auffrischen: neues Notizbuch in der Bibliothek, neue und geänderte Seite in der geöffneten Notiz, neue Kachel, neuer Knoten, Übungsstand. Dazu: kein Schreiben bei unvollständigem Stand, geschütztes Schreiben gegen einen veralteten lokalen Stand, `prepare` bei veralteter Wurzel, leere Fläche gegen noch nicht geladene Fläche, Mindmap ohne geladene Knoten.

Die Nachbildung belegt die Logik der App, nicht das Verhalten eines echten Anbieters.

### Messungen

Gemessen im Simulator und auf dem Mac, lokale Ablage:

| Messung | Ergebnis |
|---|---|
| Whiteboard mit 400 Kacheln öffnen, jeder Unterordner bei jedem Zugriff aufgefrischt | 6,5 s (Grenze des Tests: 2 s) |
| dasselbe mit „bei Bedarf, im Blick, reihum“ | unter 2 s, der Test der Leistung besteht |
| Auffrischen eines Ordners (koordinierter Lesezugriff, lokal) | 5 bis 12 ms |
| Blick auf einen einzelnen Eintrag statt Auflisten des Ordners darüber | 1 ms statt 20 ms je gelesener Datei |
| 400 Dateien `kachel.json` einzeln koordiniert lesen (Mac) | 0,45 s |
| dieselben 400 Dateien in einem vorbereiteten Zug | 0,09 s |
| Whiteboard mit 400 Kacheln öffnen, iPhone-Simulator ohne weitere Last: einzeln / in einem Zug | 1,85 s / 1,33 s |

Echte Ablage auf dem Mac (5 Dokumente, 121 Dateien): Bibliothek lesen 26 ms, Stände vergleichen 22 ms.

### Zwischenprüfung auf dem Mac

Geprüft wurde gegen den echten Ablageordner beim Anbieter, nach einer Sicherung außerhalb des Anbieters, mit `Werkzeuge/Pruefung/echtablage_pruefen.sh`: Der Kern läuft mit dem echten Dateizugriff und der höchsten Stufe gegen den Ordner, liest die Ablage vollständig (5 Dokumente, nichts unlesbar, nichts „noch nicht geladen“), erkennt eine von außen angelegte Probenotiz am Vergleich der Stände (5 ms), erkennt eine geänderte und eine neue Seite der Probe (4 ms), unterscheidet nach dem Löschen „fehlt“ von „noch nicht geladen“ und hinterlässt jede vorhandene Datei unverändert; die Probe ist am Ende gelöscht. Ergebnis: **bestanden**; der Vergleich mit der Sicherung zeigt keine Abweichung.

**Was das belegt und was nicht:** Belegt sind Lesen, Erkennen und Übernehmen am echten Ordner mit echten Daten. Auf dem Mac ist der Ordner dieses Anbieters ein gewöhnlicher Ordner, den das Programm des Anbieters füllt – kein Dateianbieter des Systems mit Platzhaltern. Der Fall des Befunds (das Gerät kennt den Ordner, das System zählt ihn nicht neu auf) tritt dort nicht auf; ihn klärt allein der Testabend. **Abweichung vom Auftrag:** Die iPad-App selbst lief nicht auf dem Mac. Sie müsste dort den Ordner über die Dateiauswahl des Systems wählen; das verlangt Bedienung von Hand. Geprüft wurde stattdessen der Kern, der denselben Dateizugriff enthält. Der Punkt steht in der Prüfliste für echte Geräte.

### Dateiformat

Neu ist allein der Ordner `Protokoll/` in der Wurzel der Ablage (Tagesdateien je Gerät, darunter `Proben/`). Die Formatversion bleibt 1. Die Gegenprobe `Werkzeuge/Pruefung/altversion_pruefen.sh` läuft jetzt mit den Marken `v0.2` und `v0.3`: Beide Versionen nehmen eine Ablage mit Protokoll, Proben und der Konfliktkopie einer Tagesdatei an, zeigen davon nichts in der Bibliothek und ändern bei allem, was sie mit der Ablage tun können, keine dieser Dateien. Beim Umzug der Ablage in einen anderen Ordner zieht das Protokoll nicht mit; es gehört zum Ordner, nicht zur Bibliothek.

### Version und Build

Der Testbuild trägt die Version 0.3.2 und die Build-Nummer 11, damit er in TestFlight und in den Protokollen von Build 9 und 10 (beide Version 0.3) zu unterscheiden ist.

### Tests

Prüflauf (`Werkzeuge/Pruefung/pruefen.sh`) auf einem iPad- und einem iPhone-Simulator, bestanden:

- 554 Einzeltests: 243 Kern, 14 Erscheinungsbild, 297 App – auf beiden Simulatoren.
- 42 Oberflächentests; auf dem iPhone sind 5 davon übersprungen (Werkzeuge der Stiftleiste, Schreiben, Drehen, Lupe, Lupe in der Stiftleiste).
- Zeilenabdeckung 98,6 % (iPad-Simulator) und 97,3 % (iPhone-Simulator), keine Datei unter 90 %; 3529 Funktionen geprüft, 8 ohne Aufruf, alle 8 begründet ausgenommen.
- Dialogverzeichnis in Ordnung (50 Dialogstellen, 54 Dialoge, 216 Bedienelemente, 5 Ausnahmen).
- Dokumentationsprüfung 2434 Funktionen, 0 Lücken; Textprüfung 345 von 345; Vorlagenprüfung 94 Vorlagen ohne Beanstandung.
- Gegenprobe zum Dateiformat gegen die Versionen 0.2 und 0.3 bestanden: Beide übergehen das Abgleichprotokoll samt Proben und ändern nichts daran.
- Archivieren (Release) und Bau für die Tests ohne Warnung.

Nicht belegt ist, was nur zwei echte Geräte zeigen können: ob der neue Leseweg Änderungen des anderen Geräts tatsächlich sieht. Das zeigt der Testabend; ausgewertet werden die Protokolle.

## Schritt 0.3.3 – Fehler und Stiftleiste

Zu jedem Fehler entstand zuerst der Test, der ihn zeigt.

### Miniatur in der Seitenübersicht leer (SW-27)

**Ursache nach dem Quelltext:** Ein Vorschaubild galt als aktuell, solange es nicht älter war als die Dateien, die es zeigt. Verglichen wurden nur Änderungszeiten. Liefert der Anbieter zuerst die Beschreibung einer Seite und erst später ihre Handschrift, zeichnet das Gerät in der Zwischenzeit ein Vorschaubild, das nur das Papier zeigt. Die Handschrift kommt danach mit der Änderungszeit des schreibenden Geräts an – also älter als das eben gezeichnete Bild. Das leere Bild galt damit für immer als aktuell. Weil das iPhone Seiten nicht ändert, schrieb dort auch der Editor nie ein neues. Die Korrektur aus 0.2.2 half nicht, weil der Vorschauzeichner das leere Bild selbst erzeugte. Der Dunkelmodus scheidet aus: Handschrift wird immer hell gezeichnet.

**Behebung:** Jedes Gerät vermerkt, aus welchem Stand der Seite es ein Vorschaubild zuletzt gezeichnet hat – Änderungszeit und Größe von Beschreibung, Handschrift und Aufträgen (`PreviewLedger`, je Notiz eine kleine Datei auf dem Gerät, nicht in der Ablage). Veraltet ist ein Vorschaubild, wenn es fehlt, wenn das Gerät die Seite noch nie gezeichnet hat oder wenn der Stand der Seite vom vermerkten abweicht. Eine nachgelieferte Handschrift ändert den Stand und führt zum Neuzeichnen, gleich welche Zeit sie trägt.

- Der Stand wird gelesen, bevor die Seite zum Zeichnen geladen wird. Ändert sie sich danach, wird noch einmal gezeichnet – nie zu wenig.
- Ein Vorschaubild, das ein anderes Gerät liefert, bleibt bei unverändertem Stand der Seite stehen. So bringen sich zwei Geräte nicht gegenseitig zum Zeichnen.
- Eine Handschrift, die sich nicht lesen lässt (Datei erst zum Teil angekommen), ergibt kein Vorschaubild mehr; bisher entstand stillschweigend ein leeres. Der Export als PDF bleibt möglich.
- Die Seitenübersicht speichert vor dem Einblenden; was gerade geschrieben wurde, steht in der Miniatur.
- Ältere Versionen der App vergleichen weiter Zeiten. Für sie bleibt ein geschriebenes Vorschaubild nie älter als die Seite.

**Tests:** Kern – die Regel, der Vermerk über den Neustart hinweg, eine unlesbare Vermerkdatei, und der Fall selbst (leeres Bild, dann Handschrift mit älterer Zeit); derselbe Test zeigt, dass der Vergleich der Zeiten ihn übersieht. App – ein Notizbuch mit drei beschriebenen Seiten, mit dem Editor auf einem iPad-Simulator erzeugt und als Vorlage bei den Tests abgelegt (`SchreibwerkTests/Vorlagen/ipad_notizbuch.json`), wird auf dem iPhone-Simulator in eine leere Ablage gelegt: Handschrift kommt nach den Beschreibungen an; Notizbuch kommt vollständig an; Handschrift einer Seite unlesbar. Geprüft wird das Bild, das die Seitenübersicht lädt (Anteil dunkler Bildpunkte gegen das leere Papier).

**Offen bis zum Testabend:** Ob dies die Ursache auf Kims iPhone war, zeigt Schritt 10 des Testabends (Protokoll: Herkunft und Größe jeder Miniatur). Die Behebung wirkt dort erst ab diesem Schritt; Build 11 enthält sie noch nicht. Zeigt das Protokoll eine andere Ursache, wird sie in 0.3.7 behoben.

### Blatt unter der Stiftleiste (SW-31)

Die Leisten zählen als Rand der Anzeige. Die Zeichenfläche bekommt die Höhe mitgeteilt, die Stiftleiste und Trefferleiste am oberen Rand verdecken (gemessen, nicht angenommen), und rechnet sie in den oberen Rand ein. Nach dem Öffnen und nach jedem neuen Einpassen liegt der obere Rand des Blatts sichtbar unter der Leiste; das ist eine Ruhelage, nichts federt zurück. Am unteren Rand galt das schon für die Seitenleiste; die Lupenleiste liegt unter der Fläche und verkürzt sie. Ändert sich die Höhe der Leisten (Trefferleiste erscheint), bleiben Zoom und Ausschnitt stehen; nur ein Blatt am oberen Anschlag bleibt am Anschlag. Die Regel „nur eine Änderung der Breite passt das Blatt neu ein“ gilt unverändert.

Das Blatt ist dabei ein eigenes Element für Bedienungshilfen geworden („Blatt“); daran misst auch der Oberflächentest.

**Tests:** Einzeltest der Zeichenfläche (Ruhelage oben, Anschlag unten, geänderte Leistenhöhe, kleines Blatt mittig). Oberflächentest `testSheetBelowBars` auf iPad 13 Zoll, iPad 11 Zoll und iPhone: nach dem Öffnen, nach Verschieben nach unten und zurück, mit Trefferleiste, mit Lupenleiste, nach dem Drehen in beide Richtungen.

### Reihenfolge und Vorrang der Stiftleiste (SW-21, SW-30)

Reihenfolge: Stifte, „+“ | Lupe, Radierer, Lasso, Textfelder und Bilder | Formenerkennung, Mit dem Finger zeichnen | Lineal, Schnellauswahl. Bei Platzmangel wird von rechts gekürzt: Schnellauswahl, Lineal, dann der jeweils nächste Knopf bis einschließlich Lasso; zuletzt die Lupe. Stifte, „+“ und Radierer bleiben immer. Alles Verschwundene steht im Menü „Mehr“ in der Reihenfolge der Leiste, als Schalter mit Haken; die Lupe trägt ihn, solange sie eingeschaltet ist. Das gilt in Notiz, Whiteboard und Mindmap (dort ohne Lupe).

Die Rechnung „was hat Platz“ liegt im Kern (`ToolbarLayout.fit`) und wird in der App nur an einer Stelle aufgerufen (`PenToolbar.layout`, vorher `hasRoomForLens`). Ein Trennstrich steht nur vor einer Gruppe, die noch Knöpfe hat.

**Tests:** Kern – Reihenfolge, Breite, jede Stufe des Kürzens in der verlangten Folge, und für jede Breite von 200 bis 1400 Punkt und jede Stiftzahl von 1 bis 12: nichts geht verloren, die Leiste passt, es wird nicht zu früh gekürzt. Oberflächentests `testToolbarOrderAndOverflow` (Notiz) und `testToolbarOverflowOnBoard`: Reihenfolge bei voller Breite, dann drei schmalere Stufen; jeder Eintrag des Menüs wird bedient und seine Wirkung geprüft.

### Reihenfolge der Stifte ändern (SW-29)

Ein Stift wird gehalten (0,35 Sekunden) und verschoben; er wandert auf den Platz, über dem der Finger liegt, die übrigen weichen aus. Maßgeblich ist die Lage des Fingers in der Reihe der Stifte, nicht der Weg seit dem Anheben: Der zweite vollständige Prüflauf zeigte, dass der Stift unter Last einen Platz zu kurz kam, wenn das Halten verspätet erkannt wurde, während der Finger schon unterwegs war. Die Reihenfolge liegt im Zustand der Stiftleiste (`ToolboxState`, je Gerät) und gilt damit auch in der runden Stiftpalette. Ein langer Druck ohne Bewegung wirkt wie bisher als Tipp. Der kurze Tipp wird am Verlauf der Halte-Geste erkannt (begonnen und beendet, bevor die Haltezeit erreicht ist, und ohne dass die Leiste verschoben wurde): Der erste vollständige Prüflauf zeigte, dass der Knopf ihn neben einer Geste mit Vorrang nicht mehr bekam – ein Stift ließ sich durch Antippen nicht mehr wählen. Aufgefallen war das nur in `testDialogBoard`; `testPenReorder` prüft seither auch den kurzen Tipp (wählen, aus dem Radierer heraus wählen, Einstellungen des gewählten Stifts öffnen). Eine zweite Geste nur für den Tipp schied aus: Sie verzögerte das Anheben des gehaltenen Stifts, auf dem 11-Zoll-iPad kam das Verschieben dadurch einen Platz zu kurz. Für Bedienungshilfen trägt jeder Stift die Aktionen „Nach links“ und „Nach rechts“.

**Tests:** Einzeltests (Platz unter dem Finger, Enden der Leiste, Bestand über den Neustart; Tipp auf einen Stift, dieselbe Berührung zählt einmal), Oberflächentest `testPenReorder` (Halten ohne Bewegung, nach rechts, nach links, runde Stiftpalette, Schließen und Öffnen).

### Tests

Prüflauf (`Werkzeuge/Pruefung/pruefen.sh`) auf einem iPad- und einem iPhone-Simulator, bestanden (18.12.2026):

- 570 Einzeltests: 250 Kern, 14 Erscheinungsbild, 306 App – auf beiden Simulatoren.
- 46 Oberflächentests; auf dem iPhone sind 8 davon übersprungen (Werkzeuge der Stiftleiste, Schreiben, Drehen, Lupe, Lupe in der Stiftleiste, Reihenfolge und Kürzen der Stiftleiste in Notiz und Whiteboard, Stifte umordnen).
- Zusätzlich auf einem 11-Zoll-iPad, weil der Schritt Leisten berührt: `testPenReorder`, `testToolbarOrderAndOverflow`, `testToolbarOverflowOnBoard`, `testToolbarLensAndRing` und `testSheetBelowBars` bestanden.
- Zeilenabdeckung 98,6 % (iPad-Simulator) und 96,7 % (iPhone-Simulator), keine Datei unter 90 %; 3593 Funktionen geprüft, 8 ohne Aufruf, alle 8 begründet ausgenommen.
- Dialogverzeichnis in Ordnung (50 Dialogstellen, 54 Dialoge, 228 Bedienelemente, 4 Ausnahmen).
- Dokumentationsprüfung 2493 Funktionen, 0 Lücken; Textprüfung 348 von 348; Vorlagenprüfung 94 Vorlagen ohne Beanstandung.
- Gegenprobe zum Dateiformat gegen die Versionen 0.2 und 0.3 bestanden.
- Archivieren (Release) und Bau für die Tests ohne Warnung.

Zwei vollständige Läufe davor waren nicht bestanden und haben je einen Fehler der Stiftleiste gezeigt, der in den Einzelläufen nicht auffiel (kurzer Tipp wählte den Stift nicht mehr; Verschieben kam unter Last einen Platz zu kurz); beide sind oben unter „Reihenfolge der Stifte ändern“ beschrieben und behoben.

## Schritt 0.3.4 – eigene Auswahl mit Größenänderung, Symbol per Tipp

### Was das Lasso von PencilKit bot (festgehalten vor der Umsetzung)

Aus dem Quelltext von 0.3 und der Dokumentation von PencilKit; das Lasso war dort `PKLassoTool` ohne eigene Zutaten.

| Angebot des Lassos von PencilKit | In der eigenen Auswahl |
|---|---|
| Schleife um Striche ziehen wählt sie aus | Auswahllinie; gewählt ist, was überwiegend darin liegt |
| Tipp auf einen Strich wählt ihn aus | Tipp auf einen Strich wählt ihn aus |
| Auswahl verschieben | Ziehen im Rahmen |
| Menü an der Auswahl: Ausschneiden, Kopieren, Löschen, Duplizieren | Leiste am Rahmen mit denselben vier Handlungen |
| Tipp auf eine freie Stelle bietet „Einfügen“ an | Tipp auf eine freie Stelle bietet „Einfügen“ an, wenn die Zwischenablage Handschrift enthält |
| Tipp daneben hebt die Auswahl auf | Tipp daneben hebt die Auswahl auf |
| Jede Handlung lässt sich zurücknehmen | Jede Handlung ist genau ein Schritt für „Rückgängig“ |
| Kopiertes lässt sich in anderen Apps einfügen (Zeichnung und Bild) | Die Zwischenablage bekommt die Zeichnung im Format von PencilKit und ein Bild |
| Auswahl aus der App heraus in eine andere App ziehen | entfällt – siehe Entscheidung 31 |
| Größe ändern | **neu** (bot PencilKit nicht) |

Nicht belegen ließ sich im Simulator, ob das Lasso von PencilKit über den Tipp hinaus Wörter oder Absätze durch mehrfaches Tippen wählt; die eigene Auswahl kennt das nicht.

### Die eigene Auswahl (SW-39)

- **Regel im Kern** (`InkSelection`): Ein Strich ist gewählt, wenn mehr als die Hälfte seiner Punkte in der Auswahllinie liegt. Die Linie wird von selbst geschlossen; eine Linie ohne Fläche (kleiner als 8 Punkt in einer Richtung) wählt nichts. Ein Tipp wählt den obersten Strich in Reichweite. `SelectionFrame` rechnet Verschieben und Größenänderung, hält beides innerhalb des Blatts und liefert die Abbildung für die Striche.
- **Rahmen mit Griffen** (`InkSelectionFrameView`): Ziehen im Rahmen verschiebt; die vier Eckgriffe ändern die Größe, das Seitenverhältnis bleibt, die gegenüberliegende Ecke steht. Maßgeblich ist der Weg des Fingers entlang der Diagonale des Rahmens; so lässt sich auch eine flache Auswahl (eine Zeile, ein gerader Strich) durch Ziehen entlang ihrer langen Seite ändern. Der Weg zählt ab dem Aufsetzen des Fingers, nicht erst ab dem Erkennen der Geste – die Auswahl bleibt nicht hinter dem Finger zurück. Die kürzere Seite wird nicht kleiner als 12 Punkt; ist sie es schon (ein gerader Strich), bleibt die längere mindestens 24 Punkt. Jede Ecke hat ein Feld für die Größenänderung: nach außen durch den ganzen Streifen um den Rahmen, nach innen so weit wie der Griff, je Richtung aber höchstens ein Drittel der Seite. So bleibt auch bei einer kleinen oder flachen Auswahl die Mitte jeder Seite zum Verschieben, und die Ecke selbst ändert immer die Größe. Die Strichstärke ändert sich im selben Verhältnis, weil die Striche als Ganzes abgebildet werden (`PKStroke.transform`), nicht Punkt für Punkt. Eine Messung im Test belegt für alle Stiftarten, dass PencilKit die Strichstärke dabei im selben Verhältnis zeichnet und dass eine Maske (Strich, von dem der Radierer ein Stück genommen hat) der Abbildung folgt.
- **Leiste am Rahmen** (`InkSelectionBar`): Duplizieren, Kopieren, Ausschneiden, Löschen; ohne Auswahl an der getippten freien Stelle „Einfügen“. Die Leiste liegt über dem Rahmen, bei wenig Platz darunter, und nie unter den Leisten des Editors.
- **Während des Ziehens** liegen die gewählten Striche als Bild über dem Blatt und sind aus der Zeichnung genommen; erst beim Loslassen werden sie mit der neuen Lage geschrieben. So bleibt das Ziehen flüssig, und es entsteht genau ein Schritt für „Rückgängig“.
- **Rückgängig:** In der Notiz ist jede Handlung ein Schritt der Rückgängig-Folge des Blatts, auf dem Whiteboard und in der Mindmap ein Schritt der Folge der Fläche. Ändert sich die Zeichnung von anderer Seite (Rückgängig, Abgleich, Radierer), prüft die Auswahl, ob ihre Striche noch da sind, und endet sonst.
- **Whiteboard:** Die Auswahl gilt über Kachelgrenzen. Ein Strich bleibt ganz und gehört nach der Handlung zur Kachel seines ersten Punkts; dafür sorgt der vorhandene Weg, über den jede Änderung der Fläche in die Kacheln geht.
- **Mindmap:** gilt für die freie Handschrift der Fläche; Knoten behalten ihre eigene Auswahl und ihre Leiste.
- **Textfelder und Bilder** behalten ihre eigenen Griffe; die Auswahl erfasst nur Handschrift.
- **Bedienungshilfen:** Der Rahmen ist ein eigenes Element „Auswahl“ mit den Handlungen der Leiste; „Größer“ und „Kleiner“ ändern die Größe in Stufen.
- **iPhone:** Dort wird Handschrift nicht geschrieben, und es gibt keine Stiftleiste, also kein Lasso. Die Auswahl erscheint dort für ein eben eingefügtes Symbol (Abschnitt unten) mit Rahmen, Griffen und Leiste.
- **Lupenleiste:** Im Schreibstreifen wird mit dem Lasso nicht geschrieben und nicht ausgewählt; ausgewählt wird auf dem Blatt.

### Symbol an die getippte Stelle (SW-38)

Nach der Wahl eines Symbols schließt sich das Blatt, und am Rand steht der Hinweis „Tippe auf die Stelle, an der das Symbol liegen soll.“ mit „Abbrechen“. Während des Wartens wird nicht gezeichnet und nichts verschoben; der Tipp setzt die Mitte des Symbols. Es erscheint ausgewählt im Rahmen der Auswahl; Lage und Größe lassen sich sofort ändern. 160 Punkt sind nur noch der Ausgangswert. Einfügen ist ein Schritt für „Rückgängig“. Das gilt in Notiz, Whiteboard und Mindmap, auf iPad und iPhone. Wird die Seite gewechselt, die Seitenübersicht geöffnet oder das Dokument verlassen, endet das Warten ohne Einfügen.

### Dateiformat

Unverändert. Die Auswahl ändert nur Striche in den vorhandenen Dateien.

### Tests

Prüflauf vom 18.12.2026 auf „iPad Pro 13-inch (M5)“ und „iPhone 18 Pro“, bestanden:

- **Einzeltests:** 598 (262 Kern, 14 Erscheinungsbild, 322 App), alle bestanden.
- **Oberflächentests:** 48, auf dem iPad alle bestanden; auf dem iPhone 38 bestanden und 10 übersprungen (was den Stift braucht).
- **Abdeckung:** 98,6 % (iPad-Simulator, 29 498 von 29 909 Zeilen) und 96,8 % (iPhone-Simulator), 128 Dateien, keine unter 90 %; 3752 Funktionen, 8 ohne Aufruf, alle 8 begründet ausgenommen.
- **Statische Prüfungen:** Dokumentationsprüfung 0 Lücken, Textprüfung und Dialogverzeichnis in Ordnung, Gegenprobe zum Dateiformat gegen die Marken `v0.2` und `v0.3` bestanden, Release-Archiv ohne Warnung.
- **11-Zoll-iPad** (zusätzlich, weil Leisten betroffen sind): `testPenReorder`, `testSketchSymbolInNote`, `testSelectionInNote` und `testSelectionOnBoard` bestanden.

## Schritt 0.3.5 – Einbandbild, erkannter Text, Übersicht als Miniatur, gemalte Auftragszeichen, Bild im Knoten

Fünf Wünsche aus dem Test von 0.3 (Abschnitte 8.1 bis 8.5 des Auftrags). Zwei davon bringen neue Dateien in die Ablage; beide sind zusätzliche Dateien neben vorhandenen, die Formatversion bleibt 1.

### Einbandbild (SW-28)

Das Formular eines Notizbuchs hat die Zeilen „Bild wählen“ (aus Fotos oder aus Dateien) und – wenn ein Bild gesetzt ist – „Bild entfernen“; darüber steht der Einband als Vorschau. Das Bild wird auf höchstens 1024 Bildpunkte an der langen Seite verkleinert, auf weißen Grund gelegt und als `einband.jpg` im Ordner der Notiz abgelegt – erst mit „Sichern“ des Formulars, „Abbrechen“ lässt alles beim Alten. Die Beschreibung der Notiz (`notiz.json`) bleibt unverändert: Ein Einbandbild hat das Notizbuch, wenn die Datei da ist. „Duplizieren“ nimmt das Bild mit, weil der ganze Ordner kopiert wird.

Auf der Karte in der Bibliothek steht das Bild in einem festen Feld im oberen Teil des Einbands; es füllt das Feld und wird an den Rändern beschnitten. Buchrücken, Einbandfarbe, Titel und Seitenzahl bleiben. Der Titel steht darunter auf der Einbandfarbe, nicht auf dem Bild – so bleibt er bei jedem Bild lesbar, in heller wie in dunkler Darstellung (ein Einzeltest zeichnet den Einband in beiden und vergleicht Bildfeld, Einbandfarbe und Titel; die helle Darstellung ist zusätzlich am Bildschirmfoto des Oberflächentests angesehen). Lose Notizen, Whiteboards und Mindmaps haben kein Einbandbild; ihr Formular zeigt die Zeilen nicht.

Die Auswahl eines einzelnen Bilds aus Fotos oder Dateien ist ein eigener Baustein (`ImageSourcePicker` in `PickedImage.swift`); ihn nutzt auch das Bild im Knoten. Eine Datei, die kein Bild ist, führt zum Hinweis „Diese Datei ist kein Bild, das Schreibwerk lesen kann.“

### Erkannter Text (SW-32)

Im Menü „Mehr“ der Notiz und des Whiteboards steht „Erkannter Text“. Das Blatt zeigt, was die Handschrifterkennung für die Suche abgelegt hat (`text.txt`), als auswählbaren Text, mit „Kopieren“ und „Neu erkennen“. In der Notiz schaltet ein Umschalter zwischen „Diese Seite“ und „Ganze Notiz“; für die ganze Notiz stehen die Seiten mit ihrer Seitenzahl als Überschrift untereinander, und so wird auch kopiert. Auf dem Whiteboard gilt immer die ganze Fläche, Kachel für Kachel von oben nach unten und von links nach rechts. Die Mindmap hat das Blatt nicht – sie hat die Gliederung.

Liegt für eine Seite noch kein Text vor, steht dort „Für diese Handschrift liegt noch kein erkannter Text vor.“; eine Seite ohne Schrift nennt „Kein Text erkannt.“ Während erkannt wird, steht „Wird erkannt …“ da, und ein Fortschritt zeigt, wie weit die Erkennung ist. „Neu erkennen“ verwirft den abgelegten Text der gezeigten Seiten und erkennt neu – derselbe Weg wie die Erkennung im Hintergrund (`SearchIndexer`), also mit denselben Dateien als Ergebnis (`text.txt`, `rahmen.json`). Auf der Auftragsliste (erste Seite des Notizbuchs) ist der Eintrag ausgegraut: Sie ist keine Seite der Ablage.

### Übersicht als Miniatur (SW-33)

Die kleine Übersicht von Whiteboard und Mindmap zeigt den Inhalt verkleinert statt einer getönten Fläche: Handschrift, Textfelder, Bilder, Knoten und Verbindungen. `BoardMiniature` hält je Kachel ein verkleinertes Bild der Handschrift und setzt daraus, aus den Elementen und – in der Mindmap – aus den Knoten ein Bild von höchstens 320 × 200 Bildpunkten zusammen.

- **Leistung:** Neu gezeichnet wird nur die Kachel, deren abgelegter Stand sich geändert hat; alle anderen kommen aus dem Speicher. Die Kacheln werden außerhalb des Hauptfadens gezeichnet, eine nach der anderen. Der Maßstab ist eine Zweierpotenz (1/2 bis 1/64), damit er sich beim Wachsen der Fläche selten ändert und die gehaltenen Bilder gültig bleiben.
- **Nie während des Schreibens:** Die Miniatur entsteht 0,9 Sekunden nach dem Speichern, nach dem Öffnen und nach übernommenen Änderungen eines anderen Geräts. Ruht der Stift nicht, wird sie verschoben.
- **Gemessen** an einer erzeugten Fläche mit 400 Kacheln (Einzeltest `largeBoard`): erste Miniatur, längste Pause des Hauptfadens und die Zeit nach der Änderung einer einzelnen Kachel – Werte unter „Tests“.

Solange noch keine Miniatur vorliegt, zeigt die Übersicht wie bisher die getönte Fläche des belegten Bereichs.

### Gemalte Auftragszeichen (SW-36)

Die Zeichen der Aufträge – „A“ im Kreis, „A“ im Quadrat, der Haken der Erledigten – sehen aus wie mit einem dicken Buntstift von Hand gemalt: leicht unregelmäßige Linien aus mehreren dünnen Fasern unterschiedlicher Deckkraft. Die Gestalt rechnet der Kern (`CrayonSign`) in einem Einheitsquadrat; `AssignmentPainter` zeichnet sie für Blatt, Auftragsliste als Seite, Miniatur, PDF und Listen. Farben, Größe und Lage der Zeichen sind unverändert, ebenso die Dateien der Aufträge.

Die Unregelmäßigkeit stammt aus der Kennung des Auftrags: Dasselbe Zeichen sieht bei jedem Zeichnen, auf jedem Gerät und in jeder Größe gleich aus und flackert nicht, wenn die Ansicht neu zeichnet.

### Bild im Knoten der Mindmap (SW-37)

Die Leiste am gewählten Knoten hat „Bild“; die Auswahl darunter – ein Popover wie die Farbwahl – bietet „Foto“, „Bild aus Dateien“ und, wenn der Knoten ein Bild hat, „Bild entfernen“. (Ein Menü des Systems ließ an dieser Stelle auf dem 11-Zoll-iPad die Bildschirmtastatur erscheinen; der Oberflächentest prüft, dass sie ausbleibt und der Knoten gewählt bleibt, wenn die Auswahl ohne Wahl geschlossen wird.) Das Bild steht über dem Text oder der Handschrift des Knotens, höchstens 160 Punkt breit und 200 Punkt hoch; die Anordnung rechnet mit der größeren Knotengröße. Es liegt als `Knoten/<UUID>.jpg` neben der Datei des Knotens, verkleinert auf höchstens 512 Bildpunkte. Die Beschreibung des Knotens (`<UUID>.json`) bleibt unverändert.

- Löschen eines Knotens entfernt sein Bild mit; „Rückgängig“ bringt Knoten und Bild zurück. Setzen und Entfernen eines Bilds sind eigene Schritte der Rückgängig-Folge.
- Zusammenführen: Haben zwei Geräte das Bild desselben Knotens geändert, gilt das mit dem jüngeren Änderungsdatum der Datei; Konfliktkopien werden entfernt.
- Vorschaubild und PDF zeigen das Bild; die Gliederung nennt es als „[Bild]“ in der Zeile des Knotens.
- Die Bedienungshilfen nennen einen Knoten mit Bild „mit Bild“.

### Dateiformat

Zwei zusätzliche Dateien, Formatversion weiter 1:

```
<Ablage>/Notizen/<UUID>/einband.jpg           Einbandbild eines Notizbuchs (seit 0.4)
<Ablage>/Flaechen/<UUID>/Knoten/<UUID>.jpg    Bild eines Knotens der Mindmap (seit 0.4)
```

Die Gegenprobe `altversion_pruefen.sh` legt beide in die Ablage und belegt mit dem Kern der Marken `v0.2` und `v0.3`, dass die älteren Versionen sie übergehen, die übrigen Daten unverändert lesen und beim Schreiben nichts beschädigen.

### Tests

Prüflauf vom 18.12.2026 auf „iPad Pro 13-inch (M5)“ und „iPhone 18 Pro“, bestanden:

- **Einzeltests:** 627 (271 Kern, 14 Erscheinungsbild, 342 App), alle bestanden.
- **Oberflächentests:** 52, auf dem iPad alle bestanden; auf dem iPhone 42 bestanden und 10 übersprungen (was den Stift braucht).
- **Abdeckung:** 98,6 % (iPad-Simulator, 31 289 von 31 733 Zeilen) und 96,8 % (iPhone-Simulator), 133 Dateien, keine unter 90 %; 3946 Funktionen, 8 ohne Aufruf, alle 8 begründet ausgenommen (unverändert gegenüber 0.3.4).
- **Statische Prüfungen:** Dokumentationsprüfung 0 Lücken, Textprüfung (368 von 368) und Dialogverzeichnis in Ordnung, Gegenprobe zum Dateiformat gegen die Marken `v0.2` und `v0.3` bestanden – mit `einband.jpg` und dem Bild am Knoten –, Release-Archiv ohne Warnung.
- **Miniatur, gemessen** im Prüflauf an einer erzeugten Fläche mit 400 Kacheln und 24 000 Strichen (Einzeltest `largeBoard`, iPad-Simulator): erste Miniatur der ganzen Fläche 2,74 s, längste Pause des Hauptfadens dabei 46 ms, nach der Änderung einer einzelnen Kachel 0,12 s. Die übrigen Werte des Whiteboards bleiben im Rahmen von 0.3: Öffnen 1,50 s, Verschieben 0,06 s je Schritt.
- **11-Zoll-iPad** (zusätzlich, weil Leisten und Blätter betroffen sind): `testCoverImage`, `testMindNodeImage`, `testRecognizedTextInNote` und `testRecognizedTextOnBoard` bestanden. Dort zeigte sich, dass ein Menü an der Leiste des Knotens die Bildschirmtastatur ruft; die Auswahl „Bild“ ist deshalb ein Popover (siehe oben).

## Schritt 0.3.6 – eigene Vorlagen aus einem Ordner (SW-35)

„Zeichnen lernen“ zeigt unter den eingebauten Gruppen eigene Rubriken aus einem Ordner, den der Nutzer wählt. Die eingebauten Vorlagen bleiben unverändert; Schreibwerk liefert weiterhin keine fremden Bilder mit.

### Ordner

„Ordner für eigene Vorlagen wählen“ steht in „Zeichnen lernen“ unter den eingebauten Gruppen und in den Einstellungen (Abschnitt „Zeichnen lernen“); beide öffnen die Ordnerwahl des Systems. Der Ordner ist unabhängig vom Ablageordner und wird je Gerät als Lesezeichen gemerkt (`OwnTemplateFolder`), nicht in der Ablage. „Ordner entfernen“ vergisst ihn; der Ordner und seine Bilder bleiben unberührt, ebenso der Übungsstand. Aus dem Ordner wird nur gelesen.

- Jeder Unterordner ist eine Rubrik, jedes Bild darin eine Vorlage mit dem Dateinamen ohne Endung als Namen (JPEG, PNG, HEIC).
- Bilder direkt im Ordner bilden eine Rubrik mit dem Namen des Ordners.
- Tiefere Ebenen, versteckte Einträge und andere Dateien werden übergangen; Rubriken ohne Bild erscheinen nicht.
- Die Rubriken stehen unter der Überschrift „Eigene Vorlagen“ unter den eingebauten, nach Namen sortiert (Zahlen im Namen zählen als Zahlen), mit Ordnerzeichen und – für die Bedienungshilfen – als „Eigene Rubrik“ benannt.

### Lesen

Gelesen wird über den Leseweg der Ablage (`FileAccess`, Abschnitt 3 des Auftrags): Der Ordner und jeder Unterordner werden vor dem Auflisten aufgefrischt. Ist etwas noch nicht geladen, steht „Wird geladen …“ da und es wird selbsttätig erneut versucht; ein schon gelesener Stand bleibt dabei stehen. Eine leere Liste gibt es nur, wenn der Ordner aufgefrischt und wirklich leer ist („Der Ordner … enthält keine Bilder.“). Neu gelesen wird beim Öffnen von „Zeichnen lernen“, beim Öffnen der Einstellungen und beim Ziehen nach unten – in der Übersicht und in der Rubrik. Ist der Ordner nicht erreichbar, steht eine Meldung da; die eingebauten Vorlagen bleiben nutzbar.

Den Leser stellt der Kern (`OwnTemplateReader`): Er kennt keine Oberfläche und ist gegen die Nachbildung eines Dateianbieters geprüft.

### Vorschaubilder

Das Raster zeigt verkleinerte Vorschaubilder (längste Seite 360 Bildpunkte). Sie entstehen beim ersten Zeigen außerhalb des Hauptfadens, werden beim Entschlüsseln verkleinert – das volle Bild liegt dabei nie im Speicher – und liegen im Zwischenspeicher des Geräts (`Caches/EigeneVorlagen`), nicht in der Ablage und nicht im Ordner des Nutzers. Der Schlüssel eines Vorschaubilds enthält Größe und Änderungsdatum der Bilddatei: Ein geändertes Bild bekommt ein neues Vorschaubild, und was es im Ordner nicht mehr gibt, wird aus dem Zwischenspeicher entfernt. Eine Datei, die kein lesbares Bild ist, trägt ein Zeichen statt eines Bilds.

### Üben

Eine eigene Vorlage hat zwei Arten des Übens; „Schritt für Schritt“ gibt es nicht, weil ein Bild keine Striche hat.

- **Durchpausen:** Das Bild liegt blass und eingepasst unter dem Zeichenfeld; ein Regler stellt seine Deckkraft ein (10 bis 80 %, anfangs 30 %).
- **Frei üben:** leeres Zeichenfeld neben dem Bild.

„Leeren“ räumt das Feld zum Wiederholen, „Geübt“ zählt, „In eine Notiz übernehmen“ legt die eigene Zeichnung – nicht das Bild – als lose Notiz mit dem Namen der Vorlage ab. Leiste und Menü „Mehr“ sind dieselben wie bei den eingebauten Vorlagen (`SketchPracticeBar`). Zum Üben wird das Bild auf höchstens 2048 Bildpunkte verkleinert geladen.

Der Übungsstand liegt wie bei den eingebauten Vorlagen in der Ablage unter `Zeichnen/<Kennung>.json` und gleicht zwischen den Geräten ab. Die Kennung entsteht aus Rubrik und Dateiname ohne Endung (`eigen` und 32 Zeichen eines Streuwerts): Sie ist auf jedem Gerät gleich, wenn dort derselbe Ordner gewählt ist, und bleibt, wenn der Ordner entfernt und neu gewählt wird.

Die Suche in „Zeichnen lernen“ findet eigene Vorlagen nach Name und Rubrik; sie stehen unter den Treffern der eingebauten. Als Symbol einfügen lassen sich eigene Vorlagen nicht – die Auswahl der Symbole zeigt nur die eingebauten.

### Dateiformat

Unverändert. Der Übungsstand eigener Vorlagen nutzt die vorhandene Datei `Zeichnen/<Kennung>.json`. Ordner, Lesezeichen und Vorschaubilder liegen außerhalb der Ablage.

### Tests

Prüflauf vom 18.12.2026 auf „iPad Pro 13-inch (M5)“ und „iPhone 18 Pro“, bestanden:

- **Einzeltests:** 640 (275 Kern, 14 Erscheinungsbild, 351 App), alle bestanden.
- **Oberflächentests:** 53, auf dem iPad alle bestanden; auf dem iPhone 43 bestanden und 10 übersprungen (was den Stift braucht). Neu ist `testOwnTemplates`; er läuft auf iPad und iPhone.
- **Abdeckung:** 98,6 % (iPad-Simulator, 32 679 von 33 142 Zeilen) und 96,9 % (iPhone-Simulator), 137 Dateien, keine unter 90 %; 4100 Funktionen, 8 ohne Aufruf, alle 8 begründet ausgenommen (unverändert gegenüber 0.3.5).
- **Statische Prüfungen:** Dokumentationsprüfung 0 Lücken (2817 Funktionen), Textprüfung (384 von 384) und Dialogverzeichnis in Ordnung (61 Dialogstellen, 64 Dialoge, 259 Bedienelemente, 5 Ausnahmen), Vorlagenprüfung 94 Vorlagen ohne Beanstandung, Gegenprobe zum Dateiformat gegen die Marken `v0.2` und `v0.3` bestanden, Release-Archiv ohne Warnung.
- **11-Zoll-iPad** (zusätzlich, weil Einstellungen und ein Blatt betroffen sind): `testOwnTemplates`, `testSketching` und `testDialogSettings` bestanden.
- **Ein Prüflauf davor bestand nicht – festgehalten, weil die Ursache nicht gefunden ist:** Auf dem iPhone-Simulator scheiterten sechs Erwartungen in den Einzeltests, zwei davon in älteren Tests der Seitenübersicht mit „noch nicht geladen“ nach genau fünf Sekunden – der Frist für koordiniertes Lesen. Das Lesen stockte also einmal für mehrere Sekunden, beginnend während des Ansichtstests der eigenen Vorlagen. Zehn Wiederholungen (vier vollständige Läufe der Einzeltests auf dem iPhone, sechs Läufe der betroffenen Tests unter gleichzeitiger Last auf dem iPad) und der hier genannte Prüflauf waren fehlerfrei; im Laden der Vorschaubilder fand sich nichts, was den Hauptfaden oder die Koordination anhält. Gewertet wird das als einmaliges Stocken des Simulators, nicht als belegter Fehler der App – ausgeschlossen ist ein Fehler damit nicht. Der Ansichtstest der eigenen Vorlagen wartet seither auf den Zustand (Vorschaubild vorhanden, Bild als unlesbar erkannt) statt eine feste Frist lang.
- **Ein Oberflächentest war im selben Lauf rot, Ursache im Test:** `testRecognizedTextOnBoard` legt den erkannten Text von außen in die Ablage; die Erkennung im Hintergrund hatte ihn einmal überschrieben. Der Test legt den Text jetzt so lange ab, bis er zwei Sekunden stehen bleibt. Die App ist unverändert.

## Schritt 0.3.7 – Abgleich: Auswertung des Testabends und Fertigstellung (SW-8, SW-34)

Der Testabend mit Build 11 lief am 18.12.2026 zwischen 19:14 und 19:32 Uhr (Weltzeit) auf einem iPad und einem iPhone (beide System 27.2.1) gegen den Ordner beim Cloud-Anbieter. Ausgewertet sind die Abgleichprotokolle beider Geräte (434 und 630 Zeilen). Sie enthalten keinen einzigen Fehler und keinen Eintrag „noch nicht geladen“.

### Was die Protokolle zeigen

**Im Betrieb kam alles an.** Beide Geräte liefen durchgehend mit Stufe 4. Schritte 6, 7 und 9 des Skripts getrennt:

| Schritt | Vorgang | Belegt durch | Zeit |
|---|---|---|---|
| 6 | Notizbuch „Abgleich“, auf dem iPad angelegt, erscheint in der Bibliothek des iPhones | Auflistung von `Notizen/` auf dem iPhone | zwischen 19 und 33 Sekunden nach dem Anlegen (der Durchgang davor zeigte es noch nicht) |
| 7 | iPad schreibt Striche, iPhone hat die Seite offen | Auflistung der Seite, Entscheidung „übernommen“ (eigene Striche 1, fremde 4, Ergebnis 4) | höchstens 9 Sekunden |
| 7 | iPhone ändert die Seite (Textfeld), iPad hat sie offen | Auflistung der Seite auf dem iPad, Entscheidung „übernommen“ | 2 bis 7 Sekunden |
| 7 | Vorschaubild der Seite vom iPhone auf dem iPad | Auflistung der Seite | höchstens 59 Sekunden (kein früherer Durchgang im Protokoll) |
| 9 | Whiteboard „Abgleich W“ erscheint auf dem iPhone und zeigt beim ersten Öffnen seinen Inhalt | Auflistung von `Flaechen/`, `Kacheln/` und beider Kacheln; alle Dateien gelesen | 11 Sekunden nach Rückkehr in die Bibliothek; beim Öffnen vollständig, kein „Wird geladen …“ |
| 10 | Seitenübersicht des Notizbuchs „Test“ auf dem iPhone (SW-27) | fünf Einträge „miniatur“ mit Herkunft „Datei“, 480 × 679 Bildpunkte | – |

Überschriebene Striche, verworfene Stände oder verlorene Änderungen zeigt das Protokoll nicht.

**Die drei Fälle des Befunds (Abschnitt 2.2 des Auftrags):**

| Fall | iPhone (sieht das iPad) | iPad (sieht das iPhone) |
|---|---|---|
| Neuer Eintrag in einem bekannten Ordner | belegt: Probe nach 2 Minuten schon in Stufe 0; Notizbuch und Whiteboard im Betrieb nach 11 bis 33 Sekunden | **nicht belegt:** Die einzige Probensuche des iPads (5 Minuten nach dem Schreiben, 33 Sekunden nach dem Aufwachen des Geräts) sah in keiner Stufe etwas. Im Betrieb hat das iPhone an diesem Abend nichts Neues angelegt, das das iPad hätte zeigen können |
| Inhalt in noch nie gelesenen Unterordnern | belegt: tiefer Unterordner der Probe in Stufe 0; Kacheln des Whiteboards beim ersten Öffnen vollständig | nicht belegt (kein solcher Vorgang im Protokoll) |
| Geänderte, schon geladene Datei | belegt: Zählerdatei ab Stufe 1 (Stufe 0 zeigte den alten Stand); Handschrift im Betrieb nach höchstens 9 Sekunden | belegt im Betrieb: Seitenbeschreibung nach 2 bis 7 Sekunden, Vorschaubild; in der Probensuche nicht gesehen |

**Das Auffrischen wirkt verzögert.** Jeder der 810 Einträge „auffrischen“ nennt als Ergebnis „unverändert“ oder „fehlt“: Kein Auffrischen hat *während seines Aufrufs* etwas Neues gebracht. Das Neue stand beim *nächsten* Durchgang da. Der Anbieter liefert also nicht auf Zuruf, sondern einige Sekunden nachdem die App den Ordner angefasst hat. Daraus folgt zweierlei:

- „Proben suchen“ ging alle fünf Stufen in 55 Millisekunden durch. Was eine Stufe anstößt, kann so keiner Stufe zugeordnet werden – und eine einzelne Suche kurz nach dem Aufwachen sieht nichts. Die leere Suche des iPads ist damit erklärbar, aber nicht widerlegt.
- **Welche Stufe die niedrigste ist, die genügt, lässt sich aus diesen Protokollen nicht ablesen.** Belegt ist nur: Mit Stufe 4 im Dauerbetrieb kam auf beiden Geräten an, was im Betrieb geschrieben wurde – anders als mit Version 0.3 am 16. und 17.12.2026, wo nichts ankam.

**Kosten:** Ein Auffrischen in Stufe 4 dauerte auf dem iPad 7 ms (Median; 95 % unter 19 ms, längstes 45 ms), auf dem iPhone 10 ms (95 % unter 31 ms, längstes 125 ms). Das erste Lesen einer noch nicht geladenen Datei dauerte auf dem iPhone 1,1 Sekunden (Median, längstes 2,4 Sekunden). Die Fristen (5 Sekunden je Ordner, 20 Sekunden je Datei) wurden nie erreicht.

### Zwei Fehler, die der Testabend zeigte

**Schleife beim Zusammenführen der Seitenbeschreibung.** Nachdem auf dem iPhone ein Textfeld angelegt war, schrieb das iPhone `seite.json` 53 Sekunden lang etwa einmal je Sekunde neu (54 Entscheidungen „zusammengeführt“), bis die Notiz geschlossen wurde. Ursache: Die Ablage schreibt Zeitpunkte in ganzen Sekunden, die Beschreibung im Speicher trug Sekundenbruchteile. Der Abgleich las den eigenen, eben geschriebenen Stand, hielt ihn wegen des abweichenden Zeitpunkts für den eines anderen Geräts, führte zusammen, schrieb – und begann von vorn. Der Inhalt war jedes Mal derselbe; verloren ging nichts, aber jedes Schreiben ist eine Gelegenheit für eine Konfliktkopie. Der Fehler bestand seit dem Abgleich der geöffneten Notiz (0.2) und trat auf jedem Gerät auf, das ein Textfeld oder Bild änderte.

- *Nachgestellt:* Einzeltest `ownPageChangeSettles` – er scheiterte am Stand von 0.3.6 (die Datei wurde erneut geschrieben, das Protokoll nannte Entscheidungen) und besteht jetzt. Die Nachbildung des Anbieters braucht er nicht, weil kein zweites Gerät beteiligt ist.
- *Behoben im Kern:* Die Beschreibungen von Seite, Notiz, Ordner und Element der Fläche führen ihre Zeitpunkte in ganzen Sekunden – wie Aufträge und Knoten es schon taten. Der Stand im Speicher gleicht damit dem, der nach dem Schreiben und Lesen entsteht. Zusätzlich gibt das Zusammenführen einer Seite den fremden Stand unverändert zurück, wenn vom eigenen nichts zu übernehmen ist; es schreibt nie mehr nur der Zeit wegen.
- Dieselbe Ursache ließ das iPad das eigene Schreiben von `flaeche.json` zweimal als „übernommen“ festhalten; dort wurde nichts geschrieben. Auch das entfällt.

**Konfliktkopien der abgeleiteten Dateien.** Beide Geräte erkennen den Text einer Seite selbst und schreiben `text.txt` und `rahmen.json`. Um 19:25:06 schrieb das iPhone beide Dateien in dem Augenblick, in dem die des iPads ankamen; der Anbieter legte `text (1).txt` und `rahmen (1).json` an. Die Kopien wurden am Namen erkannt und beim nächsten Lesen aufgelöst – in der Ablage liegt keine mehr. Das ist das vorgesehene Verhalten und bleibt so (Entscheidung 70).

**Beobachtung ohne Folge für 0.4:** Im Notizbuch „Test“ liegt neben sechs Seitenordnern ein Ordner mit klein geschriebener Kennung, der nur `rahmen.json` enthält (vom 15.12.2026, aus Version 0.2). Die Seite steht in der Seitenfolge, hat aber keine Beschreibung; die App übergeht sie. Der Ordner ist ein Rest und richtet nichts an.

### Was daraus folgt (Auftrag, Abschnitt 5.2)

- **Fester Leseweg ist Stufe 4.** Die Wahl der Stufe ist aus dem Betrieb verschwunden (Einstellung, Seite „Abgleichprüfung“, `SyncSetup`); der Eintrag, den der Testbuild dafür anlegte, wird abgeräumt. Die einzelnen Stufen gibt es nur noch in der Abgleichprüfung.
- **„Proben suchen“ sieht nach.** Nach dem Durchgang durch die Stufen sieht die Suche nach 5, 15 und 30 Sekunden mit Stufe 4 erneut nach (`SyncProbe.look`). Was erst dann zu sehen ist, steht mit der Wartezeit im Ergebnis („nach 15 Sekunden“) und als `proben-nachschau` im Protokoll. Die Seite zeigt, wie lange es bis zur nächsten Nachschau dauert; solange ruht der Knopf. Damit lässt sich der offene Fall auf dem iPad mit einem Handgriff prüfen.
- **Abstände:** Die Bibliothek vergleicht alle 10 statt 15 Sekunden. Weil der Anbieter erst nach dem Durchgang liefert, der ihn anstößt, vergingen mit 15 Sekunden bis zu 33; mit 10 bleiben es höchstens 20 Sekunden zuzüglich Transport. Notiz (3 Sekunden) und Fläche (4 Sekunden) bleiben: gemessen 2 bis 9 Sekunden, Ziel 10. Die Fristen bleiben.
- **Abgleichprotokoll und Abgleichprüfung bleiben in der App.**
- **Die Bibliothek sagt offen, wenn sie nicht sicher aktuell ist** (seit 0.3.2: Hinweis am unteren Rand, „Wird geladen …“ statt „Noch keine Notizen“). Daran ändert sich nichts.

Ein Rückfallweg (Abschnitt 5.3) ist nicht gebaut. Weil ein Fall auf dem iPad unbelegt ist, liegt die dort verlangte Entscheidungsvorlage trotzdem vor – mit den Messwerten und beiden Wegen –, in den nicht versionierten internen Unterlagen.

### Stand von SW-8 und SW-34

**Im Betrieb zwischen zwei Geräten belegt** – in beiden Richtungen für Änderungen an einem geöffneten Dokument, vom iPad zum iPhone auch für neue Dokumente in der Bibliothek und das erste Öffnen eines Whiteboards. **Nicht belegt:** dass ein auf dem iPhone neu angelegtes Dokument auf dem iPad von selbst erscheint – das ist der ursprüngliche Befund vom 16.12.2026 in genau dieser Richtung. Die Einträge gelten deshalb nicht als erledigt, sondern als „im Test bestanden, ein Fall offen“; er steht als erster Punkt in der Prüfliste.

### Dateiformat

Unverändert. Zeitpunkte standen in den Dateien schon immer in ganzen Sekunden; geändert ist nur der Stand im Speicher.

### Nebenbefund im Prüflauf: derselbe Fehler auf der Fläche

Der erste Prüflauf dieses Schritts meldete eine Funktion ohne Aufruf: die Abfrage der Fläche, ob gerade ein Element gewählt ist. Sie wird nur gestellt, wenn der gelesene Stand der Elemente vom eigenen abweicht. Bis `v0.3.6` wich er nach jedem eigenen Speichern eines Textfelds oder Bilds ab – aus demselben Grund wie bei `seite.json` (Bruchteile von Sekunden im Speicher, ganze Sekunden in der Datei) –, und Whiteboard und Mindmap „übernahmen“ dann ihren eigenen Stand als fremden. Mit den ganzen Sekunden ist auch das behoben; die Abfrage belegt jetzt ein eigener Einzeltest. Im selben Lauf verschluckte der iPad-Simulator in der Suche der Notiz einen Anschlag der Löschtaste; der Test löscht nun Zeichen für Zeichen mit Blick auf das Feld.

### Tests

Prüflauf vom 19.12.2026 auf „iPad Pro 13-inch (M5)“ und „iPhone 18 Pro“, bestanden:

- **Einzeltests:** 643 (277 Kern, 14 Erscheinungsbild, 352 App), alle bestanden. Neu: die Schleife beim Zusammenführen (`ownPageChangeSettles` – gegen den Stand von `v0.3.6` scheitert er wie am Testabend beobachtet, mit der Behebung besteht er), Zeitpunkte in ganzen Sekunden, Nachschau der Proben (auch mit mehreren Geräten), die Abfrage der Fläche nach einem gewählten Element.
- **Oberflächentests:** 53, auf dem iPad alle bestanden; auf dem iPhone 43 bestanden und 10 übersprungen (was den Stift braucht). `testDialogSyncProbe` belegt die Nachschau mit einer von außen nachgelegten Probe.
- **Abdeckung:** 98,6 % (iPad-Simulator, 32 759 von 33 227 Zeilen) und 96,9 % (iPhone-Simulator), 137 Dateien, keine unter 90 %; 4111 Funktionen, 8 ohne Aufruf, alle 8 begründet ausgenommen (unverändert).
- **Statische Prüfungen:** Dokumentationsprüfung 0 Lücken (2825 Funktionen), Textprüfung (378 von 378) und Dialogverzeichnis in Ordnung (61 Dialogstellen, 64 Dialoge, 258 Bedienelemente, 5 Ausnahmen), Vorlagenprüfung 94 Vorlagen ohne Beanstandung, Gegenprobe zum Dateiformat gegen die Marken `v0.2` und `v0.3` bestanden, Release-Archiv ohne Warnung.
- **11-Zoll-iPad** (zusätzlich, weil die Abgleichprüfung und die Einstellungen betroffen sind): `testDialogSyncProbe` und `testDialogSettings` bestanden.
- **Drei Prüfläufe davor bestanden nicht:**
  - Erster Lauf: zwei Funktionen der Nachschau und die Abfrage der Fläche ohne Aufruf (siehe Nebenbefund; durch Tests belegt), dazu `testNoteSearch` auf dem iPad mit einem verschluckten Anschlag der Löschtaste (Test geändert, App unverändert).
  - Zweiter Lauf: `testRecognizedTextInNote` auf dem iPhone – die Erkennung der App hatte den von außen abgelegten Text der leeren Seite ersetzt. Der Test schreibt ihn in diesem Fall erneut und öffnet das Blatt noch einmal; die App ist unverändert.
  - Dritter Lauf: **das Stocken des Lesens aus Schritt 0.3.6 trat ein zweites Mal auf.** Wieder auf dem iPhone-Simulator, wieder beginnend im Ansichtstest der eigenen Vorlagen: sieben Erwartungen in vier Einzeltests scheiterten, drei davon in der Seitenübersicht mit „noch nicht geladen“ nach genau fünf Sekunden. Der Lauf danach, mit unverändertem Quelltext, bestand. Die Ursache ist weiterhin nicht gefunden. Zwei Vorkommen in rund einem Dutzend Läufen sprechen gegen einen reinen Zufall des Simulators; möglich ist, dass ein koordinierter Lesezugriff auf einen Ordner wartet, solange ein angemeldeter Beobachter nicht antwortet. Die App fängt ein solches Stocken ab – der Zugriff endet nach fünf Sekunden als „noch nicht geladen“, gezeigt wird „Wird geladen …“, und es wird erneut versucht; geschrieben wird dabei nichts. Der Punkt steht bei den bekannten Grenzen und in der Prüfliste.

## Abschluss 0.4

- **Version und Build:** `MARKETING_VERSION` 0.4, `CURRENT_PROJECT_VERSION` 12. Die Zwischenschritte 0.3.3 bis 0.3.7 trugen weiter 0.3.2 und 11.
- **Fortgeschrieben:** das Gesamtkonzept (Umfang 0.4, Leseweg mit drei Zuständen, Abgleichprotokoll und -prüfung, eigene Auswahl, Dateiformat mit `Protokoll/`, `einband.jpg` und Bild am Knoten, Ordner für eigene Vorlagen, Versionstabelle, bekannte Grenzen) und die Arbeitsgrundlage `CLAUDE.md` (Entwicklungsstand, „Nicht geprüft“, „Wo was steht“).
- **Quelltext:** gegenüber `v0.3.7` unverändert.
- **Hochladen nach TestFlight** ist nicht Teil dieses Durchgangs.

### Tests

Prüflauf vom 19.12.2026 mit Version 0.4, Build 12, auf „iPad Pro 13-inch (M5)“ und „iPhone 18 Pro“, im ersten Anlauf bestanden:

- **Einzeltests:** 643 (277 Kern, 14 Erscheinungsbild, 352 App), alle bestanden.
- **Oberflächentests:** 53, auf dem iPad alle bestanden; auf dem iPhone 43 bestanden und 10 übersprungen (was den Stift braucht).
- **Abdeckung:** 98,6 % (iPad-Simulator, 32 760 von 33 227 Zeilen) und 96,9 % (iPhone-Simulator), 137 Dateien, keine unter 90 %; 4111 Funktionen, 8 ohne Aufruf, alle 8 begründet ausgenommen.
- **Statische Prüfungen:** Dokumentationsprüfung 0 Lücken (2825 Funktionen), Textprüfung (378 von 378) und Dialogverzeichnis in Ordnung (61 Dialogstellen, 64 Dialoge, 258 Bedienelemente, 5 Ausnahmen), Vorlagenprüfung 94 Vorlagen ohne Beanstandung, Gegenprobe zum Dateiformat gegen die Marken `v0.2` und `v0.3` bestanden, Release-Archiv ohne Warnung.

## Entscheidungen zur Bestätigung

Der Auftrag verlangt einen Durchgang ohne Rückfragen. Wo er etwas offenließ oder wo vom Wortlaut abgewichen wurde, steht hier der gewählte Weg und die verworfene Alternative. Maßstab ist die Entscheidungsregel: Stabilität, Funktionalität, Bedienbarkeit.

### Schritt 0.3.2

1. **Auffrischen bei Bedarf, im Blick und reihum** statt jedes Unterordners bei jedem Zugriff. *Verworfen:* die wörtliche Umsetzung („auf jeder Ebene vor dem Auflisten“ für jeden Lesezugriff). Sie bremste die Oberfläche messbar und hätte das Gerät dauernd beschäftigt – beides schließt der Auftrag selbst aus. Auflisten bleibt streng; nur der Blick auf einzelne Dateien und tiefe, gerade nicht gezeigte Ordner ist entlastet.
2. **Ausgangswert ist Stufe 4** (alle Wege zusammen). Der Auftrag nennt „Stufe 3 (alle Wege zusammen)“; umgesetzt sind vier Stufen, weil das erneute Auflösen des Lesezeichens – das, was im Test nachweislich half – ein eigener Hebel ist. Gemeint und gewählt ist in beiden Fällen die höchste Stufe. *Verworfen:* Stufe 3 als Ausgangswert und der vierte Hebel nur in der Prüfung.
3. **„Noch nicht geladen“ ist ein Fehler** (`StorageError.notLoaded`), kein dritter Rückgabewert an jeder Stelle. So kann keine Stelle den Zustand übersehen und als „leer“ behandeln. *Verworfen:* ein Zustand als Rückgabewert, den jeder Aufrufer auswerten müsste.
4. **Eine Notiz, die Seiten nennt, von denen keine da ist, gilt als noch nicht geladen** – sie bleibt bei „Wird geladen …“, nichts wird ersetzt oder geschrieben. *Verworfen:* das bisherige Verhalten (fehlende Seiten aus der Notiz nehmen und eine leere Seite anlegen); es war der Weg, auf dem ein Gerät einen fremden Stand hätte überschreiben können. Folge: Eine Notiz, deren Seitenordner wirklich alle verloren sind, öffnet sich nicht mehr von selbst mit einer leeren Seite (siehe „Bekannte Grenzen“).
5. **Ordner eines Dokuments ohne Beschreibung:** Karte „Wird geladen …“, nach 60 Sekunden „lässt sich nicht lesen“. *Verworfen:* sofort als unlesbar zählen (falscher Alarm bei jedem langsamen Transport) oder für immer warten (ein wirklich beschädigter Eintrag fiele nie auf).
6. **Bibliothek vergleicht alle 15 Sekunden Stände** und liest nur bei Abweichung neu. *Verworfen:* alle 30 Sekunden (verfehlt das Ziel des Auftrags, sobald ein Durchgang knapp nach einer Änderung lag) und das vollständige Neulesen in jedem Durchgang (unnötige Last).
7. **Whiteboard und Mindmap vergleichen alle 4 Sekunden**, zusätzlich zum Beobachter. Der Beobachter allein ist hinter einem Anbieter nicht verlässlich – das ist der Befund. *Verworfen:* nur beobachten.
8. **Woanders gelöschtes Whiteboard, hier gerade geändert: Es bleibt erhalten.** Ungespeicherte Arbeit geht nie verloren. *Verworfen:* das Löschen gewinnen lassen. Folge: Kacheln, die auf diesem Gerät nicht geladen waren, sind dann verloren (siehe „Bekannte Grenzen“).
9. **Fremde Änderungen an Elementen warten, solange ein Element gewählt ist** – wie fremde Striche auf die Schreibpause warten. *Verworfen:* sofort übernehmen; das Element spränge unter dem Finger weg.
10. **Speichern auf Whiteboard und Mindmap ist während „Wird geladen …“ nicht gesperrt.** Jedes einzelne Speichern ist geschützt (auffrischen, vergleichen, zusammenführen); gesperrt ist nur, was den unvollständigen Stand festschreiben würde (Vorschaubild, neues Thema). *Verworfen:* alles sperren – dann ginge Geschriebenes verloren, wenn die App beendet wird, bevor der Rest geladen ist.
11. **Protokoll: JSON je Zeile mit deutschen Schlüsseln, unverändertes Auffrischen je Ordner nur einmal je Minute, Gerätekennung ohne Gerätenamen.** *Verworfen:* freier Text (nicht auswertbar), jede Wiederholung festhalten (das Protokoll wüchse beim laufenden Vergleich um Tausende gleicher Zeilen je Stunde) und der Gerätename als Kennung (persönlicher Bezug in einer Datei, die beim Anbieter liegt).
12. **Proben liegen unter `Protokoll/Proben/`**, nicht in der Bibliothek. So entsteht durch die Prüfung kein Dokument, das der Nutzer aufräumen müsste. *Verworfen:* Probenotizen in der Bibliothek.
13. **Version 0.3.2 für den Testbuild** statt weiter 0.3 mit höherer Build-Nummer. *Verworfen:* 0.3 (Build 11) – in TestFlight und in den Protokollen schlechter zu unterscheiden.
14. **Zwischenprüfung auf dem Mac mit dem Kern statt mit der iPad-App** (siehe oben). *Verworfen:* die Prüfung auslassen.
15. **Angaben der Kacheln in einem Zug lesen.** Im ersten vollständigen Prüflauf lag das Öffnen des großen Whiteboards auf dem iPhone-Simulator unter Last über der Grenze von 2 Sekunden; die Messung zeigte, dass die Zeit in 400 einzeln koordinierten Lesezugriffen steckt. Eine gemeinsam vorbereitete Koordination ist fünfmal schneller und hinter einem Dateianbieter – wo jede Koordination ein Gespräch mit dessen Dienst ist – erst recht ein Gewinn. *Verworfen:* die Grenze des Tests anheben (er misst, was der Nutzer beim Öffnen spürt) und die Stände erst nach dem Öffnen lesen (zwischen Lesen und Ständen könnte eine fremde Änderung unbemerkt bleiben).
16. **Oberflächentest „Hinweis der Bibliothek“ über einen schreibgeschützten Ordner.** Bisher löschte der Test die Notiz von außen und löste dann „Duplizieren“ aus. Seit die Bibliothek fremde Löschungen selbst bemerkt, verschwindet die Karte vorher. Der Fehler entsteht jetzt, indem der Ordner der Notizen kurz schreibgeschützt wird; dass die gelöschte Notiz von selbst verschwindet, prüft derselbe Test anschließend. *Verworfen:* den Abgleich der Bibliothek im Test ausschalten – dann liefe der Test nicht mehr gegen die App, wie sie ist.
17. **Verworfenen Lesestand sofort neu lesen.** Der Abgleich der geöffneten Notiz verwirft, was er gelesen hat, wenn währenddessen selbst geschrieben wurde. Bisher holte erst die nächste Prüfung das nach. Seit der Leseweg Fristen kennt, dauert das Lesen etwas länger, und der Fall trat im Prüflauf unter Last auf (eine fremde Änderung blieb liegen). Jetzt liest derselbe Durchgang neu, höchstens dreimal. *Verworfen:* den Test warten lassen, bis die nächste Prüfung kommt – die Verzögerung träfe auch den Nutzer.

### Schritt 0.3.3

18. **Vermerk des gezeichneten Stands je Gerät** statt Vergleich der Änderungszeiten. *Verworfen:* beim Vergleich der Zeiten bleiben und leere Bilder an ihrem Inhalt erkennen (ein leeres Blatt ist ein gültiges Bild), und eine Prüfsumme der Seite als weitere Datei in der Ablage (jede Prüfung müsste alle Dateien der Seite lesen; mehr Dateien für den Abgleich).
19. **Ohne Vermerk wird einmal gezeichnet.** Nach dem Wechsel auf diese Version zeichnet jedes Gerät jede Seite, die es zeigt, einmal neu. Nur so verschwinden leere Miniaturen, die schon in der Ablage liegen. *Verworfen:* einem vorhandenen Vorschaubild ohne Vermerk trauen.
20. **Ein fremdes Vorschaubild bleibt bei unverändertem Stand der Seite stehen.** *Verworfen:* neu zeichnen, sobald das Vorschaubild nicht das eigene ist – zwei Geräte zeichneten dann abwechselnd ohne Ende. Folge: Ein Gerät mit unvollständigem Stand kann kurz ein leeres Bild verteilen; es zeichnet neu, sobald es vollständig ist, und das richtige Bild folgt.
21. **Die Stiftleiste darf so breit werden, wie sie mit allen zwölf Stiften braucht** (bisher höchstens 760 Punkt). Sonst würde auf einem großen iPad gekürzt, obwohl Platz ist. *Verworfen:* die alte Grenze.
22. **Der Radierer verlässt die Leiste nie.** Reicht der Platz nicht einmal für Stifte, „+“ und Radierer (sehr schmale geteilte Ansicht), lässt sich die Leiste verschieben. *Verworfen:* auch Stifte ins Menü legen.
23. **Startargument für die Breite der Leiste im Test** (`-UITestToolbarWidth`, nur Debug-Bau). Der Prüflauf nutzt ein großes iPad, auf dem die Leiste immer Platz hat; so sind alle Einträge des Menüs „Mehr“ belegt, und die bisherige Ausnahme für „Lupe“ im Dialogverzeichnis entfällt. *Verworfen:* die Einträge als Ausnahme führen.
24. **Verschoben wird in der Stiftleiste; die runde Stiftpalette zeigt dieselbe Reihenfolge.** *Verworfen:* auch in der Palette halten und verschieben – sie ist zum schnellen Wählen da und schließt sich bei einer Berührung daneben; ein gehaltener Stift stünde dem im Weg.
25. **Im Menü „Mehr“ sind Lasso und „Textfelder und Bilder“ Schalter:** ein zweites Mal gewählt, gilt wieder der Stift. *Verworfen:* reine Knöpfe ohne Haken – dann wäre nicht zu sehen, welches Werkzeug gilt.
26. **Unlesbare Handschrift ergibt kein Vorschaubild; der Export bleibt möglich** und zeigt die Seite ohne sie. *Verworfen:* auch den Export abbrechen – ein einzelner Fehler sperrte das ganze Dokument.

### Schritt 0.3.4

27. **Die Auswahllinie zeichnet eine eigene Geste, nicht ein Strich von PencilKit.** Mit dem Lasso bekommt die Fläche von PencilKit keine Eingabe; die Linie liegt als eigene Ebene darüber. *Verworfen:* die Linie als gewöhnlichen Strich schreiben lassen und danach wieder entfernen – das hinterließe Schritte in der Rückgängig-Folge und ließe die Linie kurz als Tinte erscheinen.
28. **Gewählt ist ein Strich, wenn mehr als die Hälfte seiner Punkte in der Linie liegt** – so legt der Auftrag „überwiegend“ fest. *Verworfen:* schon eine Berührung der Linie (wählt beim Umfahren enger Schrift zu viel) und die ganze Länge (ein knapp überstehender Strich bliebe zurück).
29. **Beim Ziehen liegen die Striche als Bild über dem Blatt; geschrieben wird beim Loslassen.** *Verworfen:* die Zeichnung bei jeder Bewegung neu setzen – das ruckelt bei viel Handschrift und füllte die Rückgängig-Folge.
30. **Größe über die Abbildung des ganzen Strichs.** Die Strichstärke folgt dadurch im selben Verhältnis, wie der Auftrag es verlangt, und die Punkte bleiben unverändert. *Verworfen:* Punkte einzeln umrechnen – verlustbehaftet und bei wiederholtem Ändern ungenau.
31. **Ziehen der Auswahl in eine andere App entfällt.** Das Lasso von PencilKit bot es an; mit eigener Auswahl müsste es nachgebaut werden. Derselbe Zweck bleibt über „Kopieren“ erhalten (Zeichnung und Bild in der Zwischenablage). Das ist die eine Stelle, an der gegenüber PencilKit etwas fehlt; sie steht unter „Bekannte Grenzen“. *Verworfen:* das Lasso von PencilKit daneben behalten – zwei Arten von Auswahl mit verschiedenen Fähigkeiten wären nicht zu erklären.
32. **Kopien bekommen einen neuen Zeitstempel.** Die Zusammenführung beim Abgleich erkennt Striche an ihrem Zeitstempel; eine Kopie mit dem alten gälte als derselbe Strich und ginge beim Zusammenführen verloren. *Verworfen:* Zeitstempel übernehmen.
33. **„Einfügen“ wird an der getippten freien Stelle angeboten,** wie beim Lasso von PencilKit, und das Eingefügte liegt mit seiner Mitte dort. *Verworfen:* ein fester Knopf in der Stiftleiste – er hätte keinen Ort und kostete Platz, den Schritt 0.3.3 gerade ordnet.
34. **Auf dem iPhone gibt es die Auswahl nur am eingefügten Symbol.** Handschrift lässt sich dort nicht schreiben; ein Lasso ohne Stiftleiste bräuchte einen eigenen Zugang für einen Fall, den der Auftrag nicht verlangt („soweit dort Handschrift bearbeitet werden kann“). *Verworfen:* ein Lasso-Knopf in der Navigationsleiste des iPhones.
35. **In der Mindmap weicht ein Symbol den Knoten nicht mehr aus.** Bisher suchte die App einen freien Platz neben den Knoten; jetzt bestimmt der Tipp den Ort. Ein Tipp auf einen Knoten wählt weiter den Knoten und setzt kein Symbol. *Verworfen:* den getippten Ort nachträglich verschieben – das widerspräche dem Auftrag.
36. **Mit dem Lasso schreibt der Schreibstreifen der Lupe nicht.** *Verworfen:* eine zweite Auswahl im vergrößerten Streifen – zwei Rahmen für dieselben Striche.
37. **Die Größe folgt dem Weg entlang der Diagonale.** *Verworfen:* der größere der beiden Anteile (waagerecht oder senkrecht) – damit ließ sich eine flache Auswahl nicht verkleinern, weil der senkrechte Anteil beim Ziehen entlang der langen Seite stehen bleibt.
38. **Die Mindestgröße zwingt nichts größer.** Ein gerader Strich ist flacher als die Mindestgröße der kurzen Seite; für ihn gilt die Grenze an der langen Seite. *Verworfen:* die kurze Seite immer auf die Mindestgröße bringen – ein dünner Strich wäre beim ersten Ziehen auf ein Vielfaches gewachsen (im ersten Testlauf so gesehen).

### Schritt 0.3.5

39. **Das Einbandbild steht in einem festen Feld über dem Titel, nicht hinter ihm.** Der Titel bleibt auf der Einbandfarbe und damit bei jedem Bild lesbar, in heller wie in dunkler Darstellung. *Verworfen:* das Bild über den ganzen Einband mit dem Titel darauf – auf unruhigen oder hellen Bildern wäre der Titel nur mit einem abdunkelnden Streifen lesbar, der das Bild wieder verdeckt.
40. **Das Einbandbild wird mit dem Formular gesichert.** „Bild wählen“ und „Bild entfernen“ wirken erst mit „Sichern“; „Abbrechen“ lässt das Notizbuch unverändert. *Verworfen:* sofort schreiben – das Formular hätte dann zwei Arten von Feldern, und ein Abbruch ließe ein halb geändertes Notizbuch zurück.
41. **Das Einbandbild ist eine Datei, kein Feld der Beschreibung.** Vorhanden ist es, wenn `einband.jpg` da ist; `notiz.json` bleibt unverändert. *Verworfen:* ein Verweis in `notiz.json` – ein zusätzliches Feld in einer vorhandenen Datei, das ältere Versionen beim Schreiben verlören.
42. **Bild aus Fotos oder aus Dateien.** Beide Quellen stehen am Einband und am Knoten zur Wahl, über denselben Baustein. *Verworfen:* nur die Fotomediathek – Bilder aus einem Cloud-Ordner wären nicht erreichbar.
43. **„Erkannter Text“ der ganzen Notiz nennt die Seitenzahl über jedem Abschnitt, auch in der Kopie.** *Verworfen:* fortlaufender Text ohne Seitenbezug – zur Kontrolle der Erkennung muss sich eine Stelle wiederfinden lassen.
44. **„Neu erkennen“ gilt für das Gezeigte** – die Seite oder, bei „Ganze Notiz“, alle Seiten; auf dem Whiteboard alle Kacheln. *Verworfen:* immer alles – bei einem langen Notizbuch dauerte das für die Kontrolle einer Seite unnötig lange.
45. **Auf dem Whiteboard steht der erkannte Text Kachel für Kachel, zeilenweise von oben links.** Eine Lesereihenfolge kennt eine freie Fläche nicht; die Kachelfolge ist nachvollziehbar und stabil. *Verworfen:* eine Sortierung nach der Lage einzelner Wörter über Kachelgrenzen hinweg – sie verspräche eine Ordnung, die es auf einer freien Fläche nicht gibt.
46. **Die Miniatur entsteht aus dem abgelegten Stand, je Kachel, außerhalb des Hauptfadens.** Nur geänderte Kacheln werden neu gezeichnet; der Maßstab ist eine Zweierpotenz. *Verworfen:* die sichtbare Zeichenfläche abbilden (zeigt nur den geladenen Ausschnitt) und die ganze Fläche in einem Zug zeichnen (bremst große Flächen, was der Auftrag ausschließt).
47. **Die Miniatur wartet 0,9 Sekunden nach dem Speichern und weicht dem Stift.** Schreibt jemand, wird sie verschoben. *Verworfen:* bei jeder Änderung sofort neu zeichnen.
48. **Die Gestalt eines gemalten Zeichens folgt aus der Kennung des Auftrags.** Es sieht überall und jedes Mal gleich aus. *Verworfen:* echter Zufall je Zeichnen – das Zeichen würde bei jedem Neuzeichnen flackern, und Blatt, Miniatur und PDF zeigten verschiedene Formen.
49. **Gemalte Zeichen werden gerechnet, nicht als Bilddateien mitgeliefert.** Sie bleiben in jeder Größe scharf, im PDF als Linien. *Verworfen:* gemalte Bilder als Ressourcen – unscharf in der Vergrößerung und nicht einfärbbar.
50. **Das Bild eines Knotens ist eine Datei neben dem Knoten, kein Feld seiner Beschreibung** – aus demselben Grund wie beim Einband (Entscheidung 41). Ein Bild ohne Knoten (etwa nach einem Löschen durch eine ältere Version) wird übergangen.
51. **Höchstens 160 Punkt breit und 200 Punkt hoch.** Die Breite gibt der Auftrag vor; die Höhe ist begrenzt, damit ein Hochformat den Ast nicht auseinanderzieht. *Verworfen:* nur die Breite begrenzen.
52. **Beim Zusammenführen gilt das jüngere Bild.** Ein Bild lässt sich nicht teilweise zusammenführen; maßgeblich ist das Änderungsdatum der Datei. *Verworfen:* beide behalten – ein Knoten hat genau ein Bild.
53. **„Rückgängig“ trägt die Bilddaten.** Ein entferntes oder ersetztes Bild liegt bis zum Schließen der Mindmap im Speicher der Rückgängig-Folge. *Verworfen:* die Datei bis dahin in der Ablage belassen – ein anderes Gerät sähe ein Bild, das hier schon entfernt ist.
54. **Die Gliederung nennt ein Bild als „[Bild]“.** *Verworfen:* das Bild in der Gliederung auslassen – ein Knoten nur mit Bild erschiene dort leer.

### Schritt 0.3.6

55. **Die Kennung einer eigenen Vorlage ist ein Streuwert aus Rubrik und Name ohne Endung.** Sie muss als Dateiname des Übungsstands taugen (nur a–z und Ziffern, höchstens 40 Zeichen), auf jedem Gerät gleich sein und beliebige Namen vertragen. Umlaute werden vorher vereinheitlicht, weil Dateisysteme sie verschieden zerlegt liefern. *Verworfen:* der Name selbst, auf erlaubte Zeichen gekürzt – „Bär“ und „Bar“ oder zwei lange Namen fielen zusammen und teilten sich den Übungsstand.
56. **Dasselbe Bild in anderem Dateiformat ist dieselbe Vorlage.** Die Endung geht nicht in die Kennung ein; liegen `Katze.png` und `Katze.jpg` nebeneinander, erscheint eine Vorlage. *Verworfen:* zwei Vorlagen mit gleichem Namen im Raster.
57. **Ein Unterordner mit dem Namen des Ordners und die Bilder direkt im Ordner bilden eine Rubrik.** *Verworfen:* zwei gleichnamige Rubriken – nicht zu unterscheiden.
58. **Eigene Rubriken stehen unter einer Überschrift „Eigene Vorlagen“ und tragen ein Ordnerzeichen.** So sind sie als eigene erkennbar, ohne die Karten anders zu bauen. *Verworfen:* eine eigene Farbe der Karten – Farbe allein unterscheidet für die Bedienungshilfen nichts.
59. **Der Ordner für eigene Vorlagen schreibt kein Abgleichprotokoll.** Das Protokoll gehört in die Ablage; der Ordner wird nur gelesen. Die Stufe des Auffrischens ist dieselbe wie für die Ablage. *Verworfen:* Protokollzeilen in den Ordner des Nutzers schreiben – aus ihm wird nie geschrieben.
60. **Vorschaubilder liegen im Zwischenspeicher des Geräts und werden beim Entschlüsseln verkleinert.** Das System darf sie jederzeit löschen; sie entstehen dann neu. *Verworfen:* Vorschaubilder in der Ablage (fremde Bilder gehören nicht dorthin) oder neben den Bildern (der Ordner wird nur gelesen); ebenso das volle Bild laden und dann verkleinern – ein Ordner mit vielen großen Fotos sprengte den Speicher.
61. **Fehler der Ordnerwahl stehen als Text unter den Knöpfen, nicht in einem Hinweisfenster.** Ein Ordner, der sich nicht merken lässt, ist selten und verlangt keine Bestätigung. *Verworfen:* ein weiterer Hinweis – er ließe sich im Simulator nicht auslösen und bliebe ungeprüft.
62. **Die Deckkraft beim Durchpausen gilt für die laufende Übung** und beginnt jedes Mal bei 30 %. *Verworfen:* je Vorlage merken – das wäre ein weiterer Wert in der Ablage oder je Gerät, für einen Regler, der mit einem Griff gestellt ist.
63. **Ist der Ordner nicht erreichbar, bleibt er gewählt.** Die Meldung nennt ihn, „Ordner entfernen“ und die erneute Wahl stehen daneben; ist er wieder da (Laufwerk, Anbieter), erscheinen die Rubriken beim nächsten Lesen. *Verworfen:* das Lesezeichen selbsttätig verwerfen.
64. **Leiste und Menü der Übung sind für eingebaute und eigene Vorlagen ein Baustein.** „Geübt“, „In eine Notiz übernehmen“ und „Übungsstand zurücksetzen“ verhalten sich gleich. *Verworfen:* eine zweite, gleich aussehende Leiste – zwei Stellen für dieselbe Regel.

### Schritt 0.3.7

65. **Stufe 4 ist der feste Leseweg.** Der Auftrag verlangt die niedrigste Stufe, die alle Fälle auf beiden Geräten erfüllt. Die Protokolle lassen diese Aussage nicht zu: Das Auffrischen wirkt verzögert, und im Betrieb lief nur Stufe 4. Gewählt ist deshalb die Stufe, mit der der Abgleich an diesem Abend nachweislich arbeitete; sie kostet 7 bis 10 ms je Ordner. *Verworfen:* Stufe 1 – die Probe des iPhones zeigte die geänderte Datei ab Stufe 1, aber niemand hat gemessen, ob Stufe 1 allein den Anbieter so anstößt wie alle Wege zusammen. Eine niedrigere Stufe auf Verdacht wäre ein Risiko für den Kern der Version, um wenige Millisekunden zu sparen.
66. **Die Abgleichprüfung sieht nach Wartezeiten erneut nach** (5, 15 und 30 Sekunden). *Verworfen:* die Prüfung unverändert lassen – ihr Ergebnis „nicht gesehen“ wäre hinter einem Anbieter, der verzögert liefert, weiter nicht zu deuten; ebenso eine Suche, die läuft, bis etwas kommt – sie endete nie, wenn nichts kommt.
67. **Ganze Sekunden in den Beschreibungen des Kerns** statt eines nachsichtigen Vergleichs im Editor. So gilt die Regel für Seite, Notiz, Ordner und Element der Fläche an jeder Stelle, auch an künftigen. *Verworfen:* Sekundenbruchteile in die Dateien schreiben – das änderte das Dateiformat, und die Versionen 0.2 und 0.3 könnten solche Dateien nicht lesen.
68. **Bibliothek alle 10 Sekunden.** *Verworfen:* 15 Sekunden (gemessen bis 33 Sekunden, Ziel 30) und 5 Sekunden (doppelte Last ohne Bedarf: Das Ziel ist mit 10 erreicht).
69. **Abstände von Notiz und Fläche und alle Fristen bleiben.** Gemessen 2 bis 9 Sekunden bei einem Ziel von 10; kein Auffrischen kam auch nur in die Nähe einer Frist. *Verworfen:* kürzere Abstände – ohne Messwert, der sie verlangt.
70. **Konfliktkopien von `text.txt` und `rahmen.json` bleiben dem Auflösen überlassen.** Sie entstehen, wenn zwei Geräte denselben Text gleichzeitig erkennen, und werden beim nächsten Lesen erkannt und gelöscht; das Protokoll belegt es. *Verworfen:* eine Ruhefrist, in der nur das Gerät erkennt, das die Handschrift geschrieben hat. Sie hielte die Suche auf dem zweiten Gerät um Minuten auf und versagte, wenn das erste Gerät vor dem Erkennen schlafen geht – ein spürbarer Nachteil gegen Dateien, die von selbst verschwinden.
71. **SW-8 und SW-34 gelten nicht als erledigt, und es wird kein Rückfallweg gebaut.** Die Protokolle belegen den Abgleich im Betrieb, lassen aber einen Fall auf dem iPad offen. Gewählt: fertigstellen nach Abschnitt 5.2, den offenen Fall benennen, die Abgleichprüfung so erweitern, dass er sich prüfen lässt, und die Entscheidungsvorlage aus Abschnitt 5.3 vorsorglich bereitlegen. *Verworfen:* den Abgleich als behoben melden (besser als belegt) oder nach Abschnitt 5.3 als gescheitert behandeln (schlechter als belegt).
72. **Die Schleife ist ohne die Nachbildung des Anbieters nachgestellt.** Der Auftrag nennt die Nachbildung als Mittel; dieser Fehler braucht kein zweites Gerät, er zeigt sich an der eigenen Datei. Die Nachschau der Abgleichprüfung ist mit der Nachbildung geprüft (Anbieter liefert erst später).

## Bekannte Grenzen

- **Abgleich zwischen Geräten – Stand nach dem Testabend vom 18.12.2026 (ein iPad, ein iPhone, ein Anbieter):** Belegt ist, dass Änderungen an einem geöffneten Dokument in beiden Richtungen ankommen (2 bis 9 Sekunden) und dass neue Dokumente des iPads auf dem iPhone erscheinen (11 bis 33 Sekunden, mit dem alten Abstand von 15 Sekunden). **Nicht belegt** ist, dass ein auf dem iPhone neu angelegtes Dokument auf dem iPad von selbst erscheint; die einzige Probe dazu sah nichts. Der Abgleich gilt deshalb nicht als behoben.
- **Ungeprüft, mit erwartetem Verhalten:** andere Anbieter und iCloud (derselbe Leseweg; ob sie auf das Auffrischen ansprechen, zeigt dort die Abgleichprüfung); Mindmap zwischen zwei Geräten (wie das Whiteboard, je Knoten der jüngere Stand); Aufträge (der Stand der Ablage gilt, solange nicht gerade selbst geändert wird); Übungsstand von „Zeichnen lernen“ (beim Öffnen und Ziehen neu gelesen); Einbandbild und Bild im Knoten; Löschen eines Dokuments auf dem anderen Gerät; mehr als zwei Geräte; Betrieb nach längerer Zeit im Hintergrund.
- **Der Anbieter liefert verzögert.** Ein Auffrischen stößt ihn an; das Neue steht erst beim nächsten Durchgang da. Unmittelbar nach dem Aufwachen eines Geräts kann die Bibliothek deshalb für einen oder zwei Durchgänge (10 bis 20 Sekunden) den alten Stand zeigen.
- **Zwei Geräte, die dieselbe Seite offen haben, erkennen beide ihren Text.** Dabei können beim Anbieter kurzlebige Konfliktkopien von `text.txt` und `rahmen.json` entstehen; sie werden beim nächsten Lesen aufgelöst (Entscheidung 70).
- **Den Transport bestimmt der Anbieter.** Die Zielzeiten (10 und 30 Sekunden) gelten ab dem Zeitpunkt, an dem die Änderung auf dem Gerät angekommen ist.
- **Notiz ohne einen einzigen Seitenordner:** bleibt bei „Wird geladen …“ (Entscheidung 4). Abhilfe: die Notiz in den Papierkorb legen oder die Seitenordner wiederherstellen.
- **Woanders gelöschtes und hier weiter geändertes Whiteboard:** Erhalten bleibt, was auf diesem Gerät geladen war (Entscheidung 8).
- **Tiefe Ordner, die gerade nicht gezeigt werden,** werden reihum aufgefrischt; eine Änderung dort (andere Seite, entfernte Kachel) kann bis zu 30 Sekunden länger brauchen. Beim Blättern oder Verschieben des Ausschnitts wird der Ordner sofort aufgefrischt.
- **Stocken des Lesens, Ursache nicht gefunden:** In zwei Prüfläufen (Schritte 0.3.6 und 0.3.7) stockte im iPhone-Simulator der koordinierte Lesezugriff für mehrere Sekunden, beide Male beginnend im Ansichtstest der eigenen Vorlagen. Die App fängt das ab („Wird geladen …“, erneuter Versuch nach höchstens fünf Sekunden, kein Schreiben). Ob es auf echten Geräten vorkommt, ist ungeprüft.
- **Umzug der Ablage:** Das Abgleichprotokoll zieht nicht mit um.
- **Auswahl in eine andere App ziehen** geht mit der eigenen Auswahl nicht mehr (Entscheidung 31); „Kopieren“ legt Zeichnung und Bild in die Zwischenablage.
- **Auswahl auf dem iPhone** gibt es nur am eben eingefügten Symbol (Entscheidung 34).
- **Auf dem Whiteboard kann die kleine Übersicht einen Griff der Auswahl verdecken,** wenn die Auswahl unten rechts liegt; die Fläche lässt sich verschieben.
- **Einbandbild und Bild im Knoten bei einer älteren Version:** Version 0.3 zeigt sie nicht und lässt die Dateien liegen. Löscht 0.3 einen Knoten, bleibt sein Bild als Datei zurück; 0.4 übergeht es.
- **Erkannter Text des Whiteboards** folgt der Reihenfolge der Kacheln, nicht einer Lesereihenfolge (Entscheidung 45).
- **Die Miniatur der kleinen Übersicht** zeigt den abgelegten Stand; sie folgt einer Änderung mit etwa einer Sekunde Abstand und nie während des Schreibens.
- **Eigene Vorlagen gelten je Gerät.** Der Ordner wird auf jedem Gerät gewählt; der Übungsstand gleicht ab und findet die Vorlage wieder, wenn Rubrik und Name übereinstimmen. Wird ein Bild oder eine Rubrik umbenannt, beginnt sein Übungsstand neu.
- **Eigene Vorlagen haben kein „Schritt für Schritt“ und lassen sich nicht als Symbol einfügen** – ein Bild hat keine Striche.
- **Nur eine Ordnerebene; JPEG, PNG und HEIC.** Tiefere Ordner und andere Formate werden übergangen.

## Prüfliste für echte Geräte

Zusätzlich zur Prüfliste aus der Entwicklungsdokumentation 0.3:

- **Zuerst, weil am Testabend offengeblieben:** Auf dem iPhone ein Notizbuch anlegen; die Bibliothek des iPads offen lassen – es erscheint von selbst (erwartet: binnen 30 Sekunden). Dazu auf dem iPhone „Probe schreiben“, auf dem iPad „Proben suchen“: Das Ergebnis nennt je Fall eine Stufe oder eine Wartezeit, nicht „nicht gesehen“. Dateien-App und App des Anbieters bleiben dabei geschlossen.
- Ein Textfeld auf einer Seite anlegen und die Notiz eine Minute offen lassen: Im Abgleichprotokoll steht danach keine Folge von Einträgen „zusammengeführt“ für `seite.json` (am Testabend eine je Sekunde).
- Am Testabend belegt und nur noch im Vorbeigehen zu prüfen: Striche und Textfelder in der auf beiden Geräten geöffneten Notiz, neues Notizbuch und neues Whiteboard vom iPad auf dem iPhone.
- Testabend mit Build 11 nach Abschnitt 4 des Auftrags: gelaufen am 18.12.2026, ausgewertet in Schritt 0.3.7.
- Neues Notizbuch vom anderen Gerät erscheint in der Bibliothek ohne Neustart und ohne erneute Ordnerwahl.
- Geänderte und neue Seite in der geöffneten Notiz; neue Kachel im geöffneten Whiteboard; neuer Knoten in der geöffneten Mindmap; Übungsstand.
- „Wird geladen …“ erscheint statt einer leeren Seite oder Fläche und verschwindet von selbst.
- Dokument auf dem anderen Gerät löschen, während es hier offen ist – ohne und mit eigener Änderung.
- Akku und Flüssigkeit: Bibliothek zehn Minuten offen lassen; Schreiben auf einem großen Whiteboard während des laufenden Abgleichs.
- iPad-App auf dem Mac gegen den Ordner beim Anbieter (in der Zwischenprüfung durch den Kern ersetzt).
- Auswahl (0.3.4): mit dem Apple Pencil eine Auswahllinie ziehen, auch eng um einzelne Wörter; verschieben, an jedem Eckgriff die Größe ändern, Strichstärke am Bildschirm vergleichen; duplizieren, kopieren, ausschneiden, löschen, an getippter Stelle einfügen; jeweils „Rückgängig“. Dasselbe auf dem Whiteboard über eine Kachelgrenze und in der Mindmap neben Knoten.
- Kopierte Handschrift in einer anderen App einfügen (Notizen, Freeform).
- Symbol wählen, Hinweis lesen, „Abbrechen“; Symbol per Tipp setzen, sofort verschieben und in der Größe ändern – in Notiz, Whiteboard und Mindmap, auf iPad und iPhone.
- Einbandbild (0.3.5): Bild aus Fotos und aus Dateien wählen, auch ein Hochformat und ein sehr großes Foto; Einband in heller und dunkler Darstellung ansehen; „Bild entfernen“; Notizbuch duplizieren; auf dem zweiten Gerät erscheint das Bild.
- Erkannter Text (0.3.5): eine Seite mit echter Handschrift – Text lesen, auswählen, kopieren und in einer anderen App einfügen; „Neu erkennen“; „Ganze Notiz“ mit mehreren Seiten; dasselbe auf einem Whiteboard.
- Miniatur (0.3.5): auf einem großen Whiteboard mit echter Handschrift schreiben, verschieben und zoomen – die Übersicht folgt kurz nach dem Absetzen und bremst nicht; Mindmap mit vielen Knoten.
- Gemalte Auftragszeichen (0.3.5): Zeichen am Seitenrand, in der Auftragsliste, in der Seitenübersicht und im PDF vergleichen – dieselbe Gestalt; Tippfläche wie bisher.
- Bild im Knoten (0.3.5): Bild setzen, ersetzen, entfernen, „Rückgängig“; Knoten mit Bild löschen; zweites Gerät zeigt das Bild; PDF und Gliederung („[Bild]“).
- Eigene Vorlagen (0.3.6): einen Ordner beim Cloud-Anbieter mit Unterordnern und Bildern wählen (JPEG, PNG, HEIC, auch große Fotos) – auf iPad und iPhone; Rubriken und Vorschaubilder erscheinen, „Wird geladen …“ verschwindet von selbst; auf dem anderen Gerät ein Bild in den Ordner legen und nach unten ziehen.
- Durchpausen mit dem Apple Pencil, Deckkraft stellen; Frei üben; „Geübt“ erscheint auf dem zweiten Gerät, wenn dort derselbe Ordner gewählt ist; „In eine Notiz übernehmen“.
- Eigene Vorlagen und Lesen: „Zeichnen lernen“ mit gewähltem Ordner öffnen, eine Rubrik ansehen, zurück in die Bibliothek und eine Notiz öffnen – nichts bleibt länger als einen Augenblick bei „Wird geladen …“ stehen (in zwei Prüfläufen stockte das Lesen im Simulator an dieser Stelle).
- Ordner nicht erreichbar (Anbieter abgemeldet, Flugmodus bei nicht geladenem Ordner): Meldung, die eingebauten Vorlagen bleiben nutzbar; „Ordner entfernen“ in „Zeichnen lernen“ und in den Einstellungen.

## Test auf echten Geräten (19.12.2026)

Version 0.4 (Build 12) wurde über TestFlight verteilt und auf iPad und iPhone gegen den Cloud-Ordner getestet. Alle neuen Funktionen wurden durchgegangen; es trat kein Fehler auf. Version 0.4 ist damit abgenommen, die Einträge im Backlog sind erledigt, der Sprint „Version 0.4“ ist geschlossen.

### Abgleich zwischen Geräten (SW-8, SW-34) – bestanden

- Neue Dokumente erscheinen auf dem anderen Gerät, in beiden Richtungen. Damit ist der Fall belegt, den der Testabend vom 18.12.2026 offenließ (neues Dokument vom iPhone auf dem iPad; Schritt 0.3.7, Entscheidung 71).
- Änderungen in einem Dokument kommen auf dem anderen Gerät an, in beiden Richtungen.
- Die Entscheidungsvorlage für einen Rückfallweg wird nicht gebraucht.
- Ebenfalls bestätigt zwischen iPad und iPhone: Mindmap, Aufträge, Übungsstand, Einbandbild und Bild im Knoten.
- Ungeprüft und zurückgestellt: andere Cloud-Anbieter als der im Test verwendete (wird geprüft, wenn es gebraucht wird); mehr als zwei Geräte.
- Gewollt und bestätigt: Der Ordner für eigene Vorlagen wird je Gerät gewählt (Auftrag, Abschnitt 8.6). Die Bilder erscheinen nur auf Geräten, auf denen er gewählt ist; bei einem Speicherort, der nicht auf beiden Geräten derselbe ist, wäre es anders nicht richtig.

### Übrige Einträge – bestanden

SW-21, SW-27 bis SW-33 und SW-35 bis SW-39 sind getestet und ohne Beanstandung.

### Entscheidungen zur Bestätigung

Die 72 Entscheidungen sind am 19.12.2026 nach bestandenem Test pauschal bestätigt. Bewusst mitgetragen sind die Folgen, die ein Test nicht zeigt: eine Notiz ohne vorhandene Seiten bleibt bei „Wird geladen …“ (Nr. 4); ein woanders gelöschtes, hier geändertes Whiteboard bleibt ohne die nicht geladenen Kacheln erhalten (Nr. 8); ein Gerät mit unvollständigem Stand kann kurz eine leere Miniatur verteilen (Nr. 20); die Auswahl lässt sich nicht in eine andere App ziehen (Nr. 31); auf dem iPhone gibt es die Auswahl nur am eingefügten Symbol (Nr. 34); die Deckkraft beim Durchpausen beginnt jedes Mal bei 30 % (Nr. 62). Nr. 71 ist durch den Test überholt. Zeigt sich eine Entscheidung im Gebrauch als ungünstig, wird sie über einen Eintrag im Backlog geändert.

### Befunde und Wünsche für Version 0.5

Im Backlog im Sprint „Version 0.5“:

- Bild auf Ordner einpassen (SW-42).
- Einzelne Notiz einem Notizbuch hinzufügen (SW-43).
- Formenerkennung verständlicher bedienen (SW-44): Dass der Stift am Strichende ruhen muss, erschließt sich bei der Bedienung nicht.
- Zeichnen üben: Stiftauswahl ermöglichen (SW-45).
