# Schreibwerk v0.5 – Auftrag

Dieses Dokument ist der vollständige Auftrag für Version 0.5: die Befunde und Wünsche aus dem Test von 0.4 (SW-42 bis SW-47). Für die Umsetzung ist es die einzige Quelle; das Backlog wird erst nach Fertigstellung nachgezogen. Die Kennungen in Klammern (`SW-…`) dienen nur der späteren Zuordnung.

Es gelten alle Regeln aus `CLAUDE.md` (Entscheidungsregel, Dokumentation, Tests, Texte, Versionen). Rechner- und kontobezogene Angaben stehen in `CLAUDE.local.md`.

## 1. Arbeitsweise für 0.5

- **Ein Durchgang ohne Rückfragen.** Entscheidungen nach der Entscheidungsregel treffen und in der Entwicklungsdokumentation begründen. Abschnitt 7 nennt die Entscheidungen, die dieser Auftrag schon getroffen hat; sie gelten, solange Kim nicht widerspricht.
- **Kims Anteil ist auf zwei Zeitpunkte begrenzt** (er steht nur morgens und abends kurz zur Verfügung):
  1. Start dieses Auftrags.
  2. Abnahme von 0.5: Hochladen nach TestFlight und Test auf iPad und iPhone sind ein Vorgang.
  Es gibt keinen Testbuild zwischendurch. Nichts in diesem Auftrag darf einen weiteren Eingriff verlangen. Was sich ohne echtes Gerät nicht klären lässt, kommt in die Prüfliste für echte Geräte.
- **Fehler zuerst.** Zwischenschritte in dieser Reihenfolge: `0.4.1` Rückgängig (Abschnitt 2) → `0.4.2` Bibliothek (3) → `0.4.3` Blatt und Lupe (4) → `0.4.4` Zeichnen üben (5) → `0.5` Abschluss.
- **Testdurchgang nach jedem Zwischenschritt:** `Werkzeuge/Pruefung/pruefen.sh` auf beiden Simulatoren, alle Prüfungen grün. Erst danach Commit und annotierte Marke. Ein Schritt ohne grünen Durchgang wird nicht markiert. Die Schritte `0.4.3` und `0.4.4` berühren Leisten und Fenster: die betroffenen Oberflächentests zusätzlich auf einem 11-Zoll-iPad.
- **Jede Marke ist ein abnahmefähiger Stand.** Auf `main` liegt nie ein halber Bereich; Begonnenes, das nicht fertig wird, bleibt auf einem eigenen Zweig.
- **Vorab:** Dieser Auftrag wird als erster Commit übernommen; `CLAUDE.md` nennt ihn danach unter „Planung“ als vorliegend.
- **Dateiformat:** Dieser Auftrag braucht keine neue Datei der Ablage. Bleibt es dabei, bleibt die Formatversion 1; die Gegenprobe `altversion_pruefen.sh` (Marken `v0.2`, `v0.3`, ergänzt um `v0.4`) läuft weiter in jedem Prüflauf. Kommt doch etwas hinzu, gilt die Regel aus `CLAUDE.md`: zusätzliche Datei, Gegenprobe belegt sie.
- **Lücken im Auftrag:** nach der Entscheidungsregel entscheiden, nicht nachfragen; jede solche Entscheidung kommt in die Entwicklungsdokumentation unter „Entscheidungen zur Bestätigung“, mit gewähltem Weg und verworfener Alternative.
- **Ende:** Version `0.5`, Build 13, mit `Documentation/Schreibwerk_v0.5_Entwicklungsdokumentation.md`, fortgeschriebenem Gesamtkonzept, fortgeschriebener `CLAUDE.md` und `CLAUDE.local.md` und Prüfliste für echte Geräte. Aus dem Stand der Marke `v0.5` ein signiertes Release-Archiv erzeugen, das in Xcode unter „Organizer“ erscheint; gelingt das ohne die Oberfläche von Xcode nicht, steht das am Anfang der Entwicklungsdokumentation, und Kim archiviert selbst aus der Marke. Das Hochladen nach TestFlight übernimmt Kim.

## 2. Schritt 0.4.1 – Rückgängig macht nicht wirklich rückgängig (SW-47)

### 2.1 Befund (Test von 0.4, 19.12.2026)

- iPad mit Apple Pencil, **Lupenleiste geöffnet**. Auf einer Notizseite zwei Striche geschrieben, dann mit dem Knopf „Rückgängig“ zurückgenommen.
- **Unmittelbar mit dem ersten neuen Strich** erscheinen die beiden zurückgenommenen Striche wieder. Erst der Radierer entfernt sie dauerhaft.
- Auf dem iPhone war Schreibwerk geöffnet, aber im Hintergrund, das iPhone gesperrt. Ein zweites Gerät hat also nicht mitgeschrieben.

Dies ist der schwerste Befund der Version: Etwas, das der Nutzer entfernt hat, kommt ungefragt zurück.

### 2.2 Vermutung zum Ansatz (nicht belegt)

Dass die Striche sofort und nur beim nächsten Strich zurückkommen, spricht gegen Abgleich und Zusammenführen und für einen zweiten Zeichenstand, der beim Schreiben wieder auf das Blatt übertragen wird. Naheliegend ist die Lupenleiste: Ihre Flächen (`LensCanvasView`) haben eine eigene, verworfene Rückgängig-Folge, und ihre Schritte werden in die Folge des Blatts übertragen. Wird auf dem Blatt über `canvas.undoManager` zurückgenommen, ohne dass der Schreibstreifen den neuen Stand erhält, trägt der nächste Strich im Streifen dessen alten Stand – mit den zurückgenommenen Strichen – zurück auf das Blatt. Zu prüfen ist dabei auch, ob jeder Weg, der die Zeichnung des Blatts ändert (Rückgängig und Wiederholen von PencilKit, `setDrawing(_:undoingTo:)`, Auswahl, Formenerkennung, Radierer, übernommene fremde Striche), den Streifen nachzieht (`mirror?.sheetDidShow`).

Erst die Ursache belegen, dann beheben. Die Vermutung kann falsch sein.

### 2.3 Vorgehen

1. **Zuerst ein Test, der den Fehler zeigt:** Seite mit geöffneter Lupenleiste, zwei Striche über den Streifen und zwei direkt auf dem Blatt (je ein Fall), „Rückgängig“ über den Knopf, dann ein neuer Strich im Streifen und ein neuer Strich auf dem Blatt; erwartet: die zurückgenommenen Striche bleiben weg, auch nach Speichern, Blättern und erneutem Öffnen.
2. Ursache bestimmen und in der Entwicklungsdokumentation beschreiben; dann beheben.
3. **Danach dieselbe Prüfung für alle Wege mit eigener oder zweiter Rückgängig-Folge**, je mit Test: Blatt ohne Lupe, Lupenleiste, Whiteboard (`StepHistory`, Kacheln, die kommen und gehen), Handschrift der Mindmap und Knoten, eigene Auswahl (`InkSelectionController`), eingefügte Symbole, Formenerkennung (Originalstrich zurück), „Wiederholen“ nach „Rückgängig“.
4. **Zusammenführen und Abgleich:** Mit der Nachbildung des Anbieters (`ProviderDouble`) belegen, dass ein zurückgenommener, radierter oder per Auswahl gelöschter Strich durch das strichweise Zusammenführen nicht zurückkommt – weder aus dem eigenen gespeicherten Stand noch aus dem Stand eines anderen Geräts, der diesen Strich noch enthält. Ein Strich, den das andere Gerät danach neu schreibt, kommt weiterhin an. Hält das heutige Zusammenführen das nicht ein, wird es so geändert, dass es zwischen „hier entfernt“ und „dort neu“ unterscheidet (Vergleich mit dem zuletzt bekannten gemeinsamen Stand); gilt für Seiten und Kacheln.

**Grundsatz:** Was der Nutzer rückgängig gemacht, radiert oder gelöscht hat, kommt durch kein Zusammenführen, keinen Abgleich und keine zweite Zeichenfläche zurück.

## 3. Schritt 0.4.2 – Bibliothek

### 3.1 Einbandbild einpassen (SW-42)

Heute füllt das Einbandbild sein festes Feld und wird beschnitten (`NoteCard`, `aspectRatio(contentMode: .fill)`). Kims Beispielbild aus dem Test liegt im Jira-Eintrag; es zeigt ein hochformatiges Bild, dessen oberer und unterer Teil fehlen.

- Das Bild wird **eingepasst**: Die im Verhältnis längere Seite bestimmt die Größe, das ganze Bild ist sichtbar, die andere Richtung füllt das Feld nicht.
- Die freie Fläche daneben zeigt die **Einbandfarbe** des Notizbuchs. Das Bild sitzt mittig, mit der Rundung aus `WerkDesign` am Bild selbst.
- Gilt überall, wo der Einband erscheint: Karte im Raster, Liste und Seitenleiste auf iPad und iPhone, Formular des Notizbuchs (Vorschau), PDF-Export, falls er den Einband zeigt.
- Hell und dunkel prüfen; der Titel bleibt lesbar. Tests mit erzeugten Bildern im Hoch-, Quer- und Quadratformat.

### 3.2 Lose Notiz einem Notizbuch hinzufügen (SW-43)

**Bedienung**

- Eine lose Notiz wird durch **Ziehen und Ablegen auf ein Notizbuch** in der Bibliothek hinzugefügt (Raster, Liste, Seitenleiste; auf dem iPhone über langes Drücken und Ziehen). Das Notizbuch zeigt beim Darüberziehen, dass es die Notiz annimmt.
- **Zweiter Weg:** im Kontextmenü der losen Notiz „Zu Notizbuch hinzufügen …“ mit Auswahl des Notizbuchs (für das iPhone und die Bedienungshilfen).
- Nur lose Notizen. Notizbücher, Whiteboards und Mindmaps lassen sich so nicht hinzufügen; das Notizbuch nimmt sie beim Darüberziehen nicht an. Ablegen auf einen Ordner bleibt, was es heute ist.
- Keine Rückfrage vor dem Hinzufügen. Danach erscheint ein Hinweis „Zu „<Notizbuch>“ hinzugefügt“ mit „Rückgängig“, der nach einigen Sekunden von selbst verschwindet und die Arbeit nicht blockiert.

**Wirkung**

- **Alle Seiten** der Notiz kommen in ihrer Reihenfolge ans Ende des Notizbuchs.
- Jede Seite behält **ihr eigenes Papier** (Format, Lineatur). Mit ihr gehen Handschrift, Textfelder, Bilder, PDF-Seiten, Anhänge, Aufträge, erkannter Text (`text.txt`, `rahmen.json`) und Vorschaubild. Die Aufträge erscheinen danach in der Auftragsliste des Notizbuchs.
- Die lose Notiz verschwindet aus der Bibliothek und liegt im **Papierkorb**. „Rückgängig“ im Hinweis entfernt die angefügten Seiten wieder und holt die Notiz aus dem Papierkorb. Wird sie später aus dem Papierkorb wiederhergestellt, steht sie wieder als eigene Notiz da; die Seiten im Notizbuch bleiben.

**Ablage und Abgleich**

- Die Seiten werden ins Notizbuch **kopiert, mit neuen Kennungen**, und die lose Notiz wird erst danach in den Papierkorb gelegt (`trashedAt`). So geht bei einem Abbruch nichts verloren, und keine Seitenkennung gibt es zweimal. Reihenfolge: Seitenordner und Anhänge schreiben → Seitenfolge in `notiz.json` des Notizbuchs ergänzen → lose Notiz in den Papierkorb. Namensgleiche Anhänge werden umbenannt und die Verweise angepasst.
- Gilt der Leseweg aus 0.4: Ist die Notiz oder das Notizbuch nicht vollständig geladen, wird nichts geschrieben; die App sagt das und bietet es später an.
- Ist das Notizbuch auf einem anderen Gerät gerade geöffnet, erscheinen die Seiten dort über den laufenden Abgleich.
- Kein neues Dateiformat.

**Tests:** Hinzufügen über Ziehen und über das Kontextmenü, mehrseitige Notiz, unterschiedliches Papier, Aufträge, Anhänge mit gleichem Namen, Rückgängig, Wiederherstellen aus dem Papierkorb, Abbruch zwischen den Schreibschritten, nicht geladener Stand, Notizbuch auf einem zweiten (nachgebildeten) Gerät geöffnet. Dialogverzeichnis: Kontextmenüeintrag, Auswahl des Notizbuchs, Hinweis mit „Rückgängig“.

## 4. Schritt 0.4.3 – Blatt und Lupe

### 4.1 Formenerkennung verständlicher (SW-44)

Heute wird eine Form erst nach dem Abheben erkannt, und nur, wenn der Stift am Strichende 0,45 s geruht hat. Das ist ohne Erklärung nicht zu entdecken; Kim hat es im Test nicht herausgefunden.

- **Umwandeln, solange der Stift noch aufliegt:** Ist die Formenerkennung eingeschaltet und ruht der Stift am Ende einer Form 0,45 s, wird der Strich sofort in die Form umgewandelt – noch vor dem Abheben. Die Veränderung ist so unmittelbar sichtbar.
- **Die Form bleibt am Stift:** Bewegt sich der Stift danach weiter, ohne abzuheben, passt sich die Form an (Größe, bei Linien Endpunkt und Richtung, bei Ellipsen und Vielecken Größe und Drehung), wie man es aus Apple Notizen kennt. Mit dem Abheben steht sie fest.
  Lässt sich das mit PencilKit nicht zuverlässig bauen, gilt der Mindestumfang: Die Form steht mit dem Umwandeln fest, weitere Bewegung bis zum Abheben ändert nichts und zeichnet nichts. Der Grund kommt in die Entwicklungsdokumentation.
- **Rückmeldung:** beim Umwandeln ein kurzes, dezentes Aufleuchten der Form.
- **Einmaliger Hinweis:** Beim ersten Einschalten des Knopfs auf einem Gerät erscheint am Rand ein kurzer Hinweis „Form zeichnen und den Stift am Ende kurz ruhen lassen“. Er verschwindet nach einigen Sekunden von selbst, nimmt keine Berührung an und unterbricht das Schreiben nicht. Danach erscheint er nicht wieder (gemerkt je Gerät).
- „Rückgängig“ bringt wie bisher den Originalstrich zurück, ein Schritt.
- **Gilt überall, wo es den Knopf gibt:** Blatt, Whiteboard, Handschrift der Mindmap, Lupenleiste.
- Die Regeln (Ruhezeit, Erkennen während des Strichs, Anpassen an die Stiftlage) liegen im Kern und sind getestet; was der Simulator nicht belegen kann (echtes Ruhen mit dem Stift), kommt in die Prüfliste.

### 4.2 Lupenfenster im Inneren verschieben (SW-46)

Heute lässt sich der Rahmen der Lupe auf dem Blatt nur genau am Rand verschieben (`LensFrameView` nimmt nur Rand und Griff an).

- **Mit dem Finger** lässt sich das Fenster auch im Inneren fassen und verschieben, wenn „Mit dem Finger zeichnen“ **aus** ist.
- Ist „Mit dem Finger zeichnen“ an, bleibt es beim Verschieben am Rand wie heute.
- **Mit dem Stift** wird im Fenster wie bisher geschrieben; der Stift verschiebt das Fenster nur am Rand.
- Größe ändern am Griff wie bisher. Das Verschieben des Blatts mit dem Finger außerhalb des Fensters bleibt unverändert.
- Bedienungshilfen und Oberflächentests ergänzen (Ziehen im Inneren mit dem Finger, bei eingeschaltetem Fingerzeichnen kein Verschieben im Inneren).

## 5. Schritt 0.4.4 – Zeichnen üben: Stiftauswahl (SW-45)

Beim Üben gibt es heute keine Stiftauswahl. Kim hat eigene Vorlagen, für die er verschiedene Stifte braucht.

- **Stiftleiste beim Üben**, gestaltet und bedient wie die Stiftleiste der Notizen (Stifte, „+“, Farben, Stärke, runde Stiftpalette, Stifte umordnen, Kürzen von rechts ins Menü „Mehr“).
- Enthalten: Stifte, „+“, Radierer, Lineal, Mit dem Finger zeichnen, Schnellauswahl; dazu Rückgängig und Wiederholen. Nicht enthalten, weil es beim Üben keinen Sinn hat: Lupe, Lasso/Auswahl, Textfelder und Bilder, Formenerkennung, Aufträge.
- **Eigene Auswahl:** Stifte, Reihenfolge, gewählter Stift und Farbspeicher beim Üben sind getrennt von denen der Notizen. Eine Änderung beim Üben verändert die Vorbelegung und Auswahl in den Notizen nicht, auch nicht die Farben, und umgekehrt. Heute nutzt das Üben denselben Speicher wie die Notizen (`ToolboxStore`, Schlüssel `toolbox.state`); es bekommt einen eigenen, je Gerät.
- Beim ersten Öffnen beginnt die Stiftleiste des Übens mit einer Kopie der Stiftleiste der Notizen; danach ist sie unabhängig.
- **Gilt überall beim Üben:** mitgelieferte und eigene Vorlagen, alle Übungsarten (Schritt für Schritt, Durchpausen, Frei üben).
- „In eine Notiz übernehmen“ übernimmt die Striche so, wie sie gezeichnet sind (Stift, Farbe, Stärke).
- iPad und iPhone (auf dem iPhone mit dem Finger). Dialogverzeichnis und Oberflächentests für die neue Leiste und ihre Menüs; Test, dass eine Änderung beim Üben die Stiftleiste der Notizen nicht verändert und umgekehrt.

## 6. Dokumente fortschreiben

- `CLAUDE.md` und Gesamtkonzept: Entwicklungsstand, Umfang 0.5, Architektur (getrennte Stiftleiste des Übens, Regel zum Zusammenführen aus 2.3, falls geändert), tragende Entscheidungen (Formenerkennung während des Strichs, Lupenfenster, Hinzufügen einer Notiz), „Nicht einzeln belegt“, „Wo was steht“; Verweis auf diesen Auftrag.
- Entwicklungsdokumentation 0.5: je Zwischenschritt Inhalt, Ursache von SW-47, Entscheidungen mit Begründung, Tests, bekannte Grenzen, „Entscheidungen zur Bestätigung“, Prüfliste für echte Geräte (ergänzt die aus 0.4), darin mindestens: SW-47 mit Lupenleiste und Stift; Formenerkennung mit echtem Ruhen des Stifts, Form am Stift, Hinweis; Lupenfenster mit Finger und Stift; Ziehen einer Notiz auf ein Notizbuch auf iPad und iPhone, Abgleich der angefügten Seiten zum anderen Gerät; Einbandbilder im Hoch- und Querformat; Stiftleiste beim Üben mit eigenen Vorlagen.
- `CLAUDE.local.md`: Stand der Verteilung, Sprint „Version 0.5“ mit SW-42 bis SW-47.

## 7. Entscheidungen dieses Auftrags (mit Kim abgestimmt am 19.12.2026)

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 1 | SW-47 als erster Schritt; erst Test, dann Ursache, dann Behebung; danach alle Wege mit eigener Rückgängig-Folge und das Zusammenführen prüfen | nur den beobachteten Fall beheben | Fehler zuerst; derselbe Fehler darf an anderer Stelle nicht bleiben |
| 2 | Entferntes kommt durch kein Zusammenführen zurück; Neues vom anderen Gerät kommt weiter an | Zusammenführen bleibt rein additiv | Stabilität; der Nutzer muss sich auf „Rückgängig“ verlassen können |
| 3 | Einbandbild eingepasst, freie Fläche in der Einbandfarbe, überall, wo der Einband erscheint | beschnitten füllen; neutrale oder unscharfe Fläche | so gewünscht; Einbandfarbe wirkt als Teil des Einbands |
| 4 | Alle Seiten der Notiz ans Ende, je mit eigenem Papier, mit allem Inhalt | nur erste Seite; Papier des Notizbuchs übernehmen | nichts geht verloren, die Seite sieht aus wie zuvor |
| 5 | Lose Notiz danach im Papierkorb, „Rückgängig“ im Hinweis | Notiz bleibt als Kopie bestehen; Rückfrage vor dem Hinzufügen | aufgeräumte Bibliothek, trotzdem umkehrbar |
| 6 | Seiten kopieren mit neuen Kennungen, erst dann Papierkorb | Seitenordner verschieben | bei Abbruch und beim Abgleich kein Verlust und keine doppelte Kennung |
| 7 | Zusätzlich „Zu Notizbuch hinzufügen …“ im Kontextmenü; nur lose Notizen | nur Ziehen; auch Notizbücher, Flächen | iPhone und Bedienungshilfen; Notizbuch in Notizbuch ist nicht gewünscht |
| 8 | Form wird beim Ruhen schon vor dem Abheben umgewandelt und folgt dem Stift bis zum Abheben; Rückfall: Form steht fest | Umwandeln erst nach dem Abheben | Wirkung wird beim Zeichnen sichtbar und damit verständlich |
| 9 | Dezentes Aufleuchten; einmaliger Hinweis, der von selbst verschwindet und nicht stört | Hinweis bei jedem Einschalten; Hinweis, der bestätigt werden muss | so gewünscht: ungestört weiterarbeiten |
| 10 | Formenerkennung überall, wo es den Knopf gibt, auch in der Lupenleiste | nur auf dem Blatt | ein Knopf, eine Wirkung |
| 11 | Lupenfenster mit dem Finger im Inneren verschieben, nur wenn der Finger nicht zeichnet; Stift schreibt im Fenster | Verschieben im Inneren auch mit dem Stift oder mit zwei Fingern | Stift bleibt Schreibwerkzeug; Fingerzeichnen mit Lupe ist selten |
| 12 | Eigene Stiftleiste beim Üben, getrennt von den Notizen samt Farben, je Gerät; Beginn mit einer Kopie | gemeinsame Stiftleiste mit den Notizen | so gewünscht: Üben verändert die Notizen nicht |
| 13 | Stiftleiste beim Üben ohne Lupe, Lasso, Textfelder und Bilder, Formenerkennung, Aufträge | volle Stiftleiste | beim Üben ohne Sinn |
| 14 | Kein Testbuild zwischendurch; Kim kommt erst zur Abnahme von 0.5 | Testbuild nach SW-47 | Kims Anteil auf das Minimum; SW-47 ist im Simulator nachstellbar |

## 8. Ausdrücklich nicht in 0.5

- Einträge ohne Sprint: SW-10, SW-14, SW-16 bis SW-18, SW-41
- Abgleich mit anderen Cloud-Anbietern als dem im Test verwendeten (zurückgestellt, Kim prüft bei Bedarf)
- Notizbücher, Whiteboards oder Mindmaps in ein Notizbuch übernehmen
- Zeichenblatt mit Ebenen; Lupenleiste und Aufträge auf Whiteboard und Mindmap
- Wochentagszuordnung der Aufträge, Tagesseiten, Monats- und Wochenansicht, Ziele
- Webseite, Datenschutzerklärung, App-Store-Eintrag
