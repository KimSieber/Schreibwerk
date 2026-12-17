# Schreibwerk v0.4 – Auftrag

Dieses Dokument ist der vollständige Auftrag für Version 0.4. Kern ist der Abgleich zwischen Geräten (SW-8, SW-34); dazu kommen die Befunde und Wünsche aus dem Test von 0.3 (SW-21, SW-27 bis SW-33, SW-35 bis SW-39). Für die Umsetzung ist es die einzige Quelle; das Backlog wird erst nach Fertigstellung nachgezogen. Die Kennungen in Klammern (`SW-…`) dienen nur der späteren Zuordnung.

Es gelten alle Regeln aus `CLAUDE.md` (Entscheidungsregel, Dokumentation, Tests, Texte, Versionen). Rechner- und kontobezogene Angaben stehen in `CLAUDE.local.md`.

## 1. Arbeitsweise für 0.4

- **Ein Durchgang ohne Rückfragen.** Entscheidungen nach der Entscheidungsregel treffen und in der Entwicklungsdokumentation begründen. Abschnitt 10 nennt die Entscheidungen, die dieser Auftrag schon getroffen hat; sie gelten, solange Kim nicht widerspricht.
- **Kims Anteil ist auf drei Zeitpunkte begrenzt** (er steht nur morgens und abends kurz zur Verfügung):
  1. Start dieses Auftrags.
  2. Ein Testabend mit dem Testbuild aus Schritt `0.3.2` (Abschnitt 4). Hochladen nach TestFlight und der Test auf iPad und iPhone sind ein Vorgang.
  3. Abnahme von 0.4.
  Nichts in diesem Auftrag darf einen weiteren Eingriff verlangen. Was ohne Kim nicht entschieden werden kann, wird nicht erfragt, sondern nach Abschnitt 5.3 behandelt.
- **Zwischenschritte in dieser Reihenfolge:** `0.3.2` Leseweg, Abgleichprotokoll und Abgleichprüfung (Abschnitt 3) → `0.3.3` Fehler und Stiftleiste (6) → `0.3.4` Auswahl und Symbole (7) → `0.3.5` kleine Erweiterungen (8.1 bis 8.5) → `0.3.6` eigene Vorlagen aus einem Ordner (8.6) → `0.3.7` Abgleich fertigstellen (5) → `0.4` Abschluss.
- **Der Abgleich wartet nicht auf Kim, und die übrigen Schritte warten nicht auf den Abgleich.** Nach `0.3.2` geht es sofort mit `0.3.3` weiter. Vor jedem weiteren Schritt wird geprüft, ob die Protokolle vom Testabend in der Ablage liegen (Abschnitt 4.3). Liegen sie vor, kommt `0.3.7` als nächster Schritt; die Nummern der übrigen Schritte bleiben. Liegen sie bis zum Ende von `0.3.6` nicht vor, endet der Durchgang dort mit einem abnahmefähigen Stand; die Entwicklungsdokumentation nennt am Anfang, was fertig ist und was fehlt. Kim startet danach mit dem Satz „Protokolle liegen vor, Auftrag 0.4 fortsetzen“.
- **Testdurchgang nach jedem Zwischenschritt:** `Werkzeuge/Pruefung/pruefen.sh` auf beiden Simulatoren, alle Prüfungen grün. Erst danach Commit und annotierte Marke. Ein Schritt ohne grünen Durchgang wird nicht markiert. Schritt `0.3.3` berührt Leisten: die betroffenen Oberflächentests zusätzlich auf einem 11-Zoll-iPad.
- **Jede Marke ist ein abnahmefähiger Stand.** Auf `main` liegt nie ein halber Bereich; Begonnenes, das nicht fertig wird, bleibt auf einem eigenen Zweig.
- **Vorab:** Im Arbeitsverzeichnis liegen uncommittete Änderungen an `CLAUDE.md`, am Gesamtkonzept und an der Entwicklungsdokumentation 0.3 (Stand nach dem Test von 0.3). Sie werden zusammen mit diesem Auftrag und der Anpassung aus Abschnitt 9 als erster Commit übernommen.
- **Dateiformat:** Neues kommt als zusätzliche Dateien und Ordner hinzu; vorhandene Dateien behalten Aufbau und Bedeutung. Die Gegenprobe `altversion_pruefen.sh` wird um die Marke `v0.3` erweitert und belegt für jede neue Datei (Abschnitte 3.4, 8.1, 8.5), dass die Versionen 0.2 und 0.3 sie übergehen und nichts beschädigen. Dann bleibt die Formatversion 1.
- **Lücken im Auftrag:** nach der Entscheidungsregel entscheiden, nicht nachfragen; jede solche Entscheidung kommt in die Entwicklungsdokumentation unter „Entscheidungen zur Bestätigung“, mit gewähltem Weg und verworfener Alternative.
- **Ende:** Version `0.4` mit `Documentation/Schreibwerk_v0.4_Entwicklungsdokumentation.md`, fortgeschriebenem Gesamtkonzept, fortgeschriebener `CLAUDE.md`, erhöhter Build-Nummer und Prüfliste für echte Geräte. Das Hochladen nach TestFlight übernimmt Kim.

## 2. Abgleich: Befund vom 16. und 17.12.2026

Der Leseweg wurde im Quelltext nachgelesen und auf iPad und iPhone gegen einen Dropbox-Ordner geprüft (Version 0.3, Build 9). Das Folgende ist belegt; es ist die Grundlage der Abschnitte 3 bis 5.

### 2.1 Im Quelltext

- `FileAccess` liest Ordner und Dateistände ohne Koordination (`entryNames`, `exists`, `stamp`, `stamps(under:)`). Koordiniert wird nur die einzelne Datei.
- Vor jedem koordinierten Lesen steht die unkoordinierte Prüfung `exists`. Daran hängen `read`, `readIfPresent`, `diskState`, `existingPageIDs`, `savePage(replacing:)`, `boardTileIDs`, `loadMindNodes` und die Vorschaubilder.
- Die Prüfung der geöffneten Notiz alle drei Sekunden (`syncFromStorage`) vergleicht nur lokale Stände.
- Beobachtet wird nur der Ordner der geöffneten Notiz (`NoteWatcher`); Bibliothek, Whiteboard und Mindmap haben keinen Beobachter.
- `LibraryModel.reload` läuft beim Start, bei der Rückkehr in den Vordergrund, beim Herunterziehen der Liste und nach dem Schließen einer Notiz. Das Erkennen in der Bibliothek fehlt also nicht; es liest eine veraltete lokale Kopie.
- `loadLibrary` zählt unlesbare Einträge, `unreadableCount` wird aber nirgends angezeigt.
- Das geschützte Schreiben (`saveDrawing(replacing:)`, `savePage(replacing:)`) vergleicht mit der lokalen Kopie. Ist sie veraltet, wird ein fremder Stand überschrieben.
- `LibraryStore.prepare` legt `Notizen/`, `Ordner/` und die Kennzeichnung an, ohne die Wurzel vorher aufzufrischen. `Flaechen/` legt es nicht an; fehlt der Ordner lokal, liest die Bibliothek dort nichts und meldet nichts.
- Eine Mindmap ohne lokal sichtbares Vorschaubild gilt beim Öffnen als geändert (`hasChanges = !hasPreview`) und schreibt beim Schließen ein Vorschaubild – auch dann, wenn ihre Knoten nur noch nicht geladen waren.

### 2.2 Auf den Geräten

| Fall | Ohne Anstoß | Nachdem die Dateien-App den Ordner aufgelistet hat |
|---|---|---|
| Neues Notizbuch, neue Fläche in einem schon bekannten Ordner | fehlt, auch nach einem Tag und nach Neustart | erscheint beim nächsten Neuladen |
| Inhalt in noch nie gelesenen Unterordnern (`Kacheln/`, `Knoten/`) | erster Zugriff zeigt eine leere Fläche | beim zweiten Öffnen vollständig |
| Geänderte, lokal schon geladene Datei (`zeichnung.data`) | alter Stand, auch nach Minuten | neuer Stand |

- **Transport:** Beim Anbieter liegen die Dateien nach Sekunden. Die lokale Kopie auf iPad und iPhone wird nicht von selbst aufgefrischt, in keiner Richtung. Die Offline-Einstellung in der App des Anbieters ändert daran nichts.
- **Erkennen:** Sobald ein Ordner aufgelistet ist, lädt Schreibwerk die Dateien selbst; Platzhalter („nur online“) sind kein Hindernis. Es fehlt der Anstoß zum Auffrischen, und es fehlt die Unterscheidung zwischen „leer“ und „noch nicht geladen“.
- **Übernehmen:** auf echten Geräten ungeprüft, weil bisher nie ein fremder Stand ankam, während ein eigener offen war.
- **Offen:** ob ein koordinierter Lesezugriff der App einen schon bekannten Ordner so auffrischt, wie es die Dateien-App tut. Der Simulator kann das nicht zeigen. Das klärt Schritt `0.3.2`.

## 3. Schritt 0.3.2 – Leseweg, Abgleichprotokoll und Abgleichprüfung

Der Schritt ist zugleich Lösungsversuch und Messung. Er endet mit einem Testbuild, den Kim auf den Geräten prüft.

### 3.1 Leseweg der Ablage

- **Ordner werden vor dem Auflisten aufgefrischt.** `FileAccess` bekommt einen Leseweg für Ordner, der das Auffrischen anfordert und erst dann auflistet. Er gilt für jede Ebene: Wurzel, `Notizen/`, `Ordner/`, `Flaechen/`, `Zeichnen/`, Notizordner, `Seiten/`, Seitenordner, `Auftraege/`, `Kacheln/`, `Knoten/`, `Elemente/`, `Anhaenge/`.
- **Stufen des Auffrischens**, einzeln schaltbar, damit die Abgleichprüfung sie messen kann:
  1. koordinierter Lesezugriff auf den Ordner, darin Auflisten über die Adresse mit Ressourcenwerten;
  2. zusätzlich ein angemeldeter Beobachter (`NSFilePresenter`) auf dem Ordner;
  3. zusätzlich ausdrückliches Anfordern (`startDownloadingUbiquitousItem`) für Ordner und Platzhalter;
  4. weitere Wege, die die Dokumentation von Apple für Ordner bei einem Dateianbieter nennt. Vor der Umsetzung die aktuelle Dokumentation zu `NSFileCoordinator`, `NSFilePresenter` und zum Zugriff auf gewählte Ordner nachlesen; was dort als Weg zum Auffrischen genannt ist, kommt als eigene Stufe hinzu.
  Im Betrieb gilt die niedrigste Stufe, die laut Einstellung des Geräts gewählt ist; Ausgangswert ist Stufe 3 (alle Wege zusammen), damit der Testbuild die beste Aussicht hat. Abschnitt 5 legt die endgültige Stufe fest.
- **Die Prüfung `exists` vor dem Lesen entfällt.** Gelesen wird koordiniert; „Datei fehlt“ ergibt sich aus dem Ergebnis des koordinierten Zugriffs.
- **Drei Zustände statt zwei.** Für Ordner und Dateien unterscheidet der Kern: vorhanden, fehlt, noch nicht geladen (Platzhalter, Ordner noch nicht vollständig aufgelistet, Auffrischen nicht möglich). Jede Stelle, die heute aus „lokal nicht da“ auf „gibt es nicht“ schließt, wird umgestellt: Bibliothek, Seiten und Seitenfolge, Vorschaubilder, Aufträge, Kacheln und Elemente des Whiteboards, Knoten der Mindmap, Übungsstand, Suche, Konfliktkopien, Ordnerwechsel (`copyLibrary`).
- **Nichts blockiert die Oberfläche.** Alle Zugriffe laufen weiter über `LibraryService`. Ein Auffrischen, das nicht antwortet (kein Netz, Anbieter abgemeldet), endet nach einer Frist mit „noch nicht geladen“ und nicht mit einem Fehler oder einem leeren Ergebnis; es wird später wiederholt.
- **`prepare`** frischt zuerst die Wurzel auf und legt nur an, was danach sicher fehlt. Lässt sich die Wurzel nicht auffrischen, wird nichts angelegt.

### 3.2 Leer ist nicht dasselbe wie noch nicht geladen

- Solange der Inhalt eines Dokuments nicht vollständig bekannt ist, zeigt die App an dessen Stelle „Wird geladen …“ und lässt keine Änderung zu: Notiz, Seite, Seitenübersicht, Whiteboard, Mindmap, Übungsstand.
- In diesem Zustand wird nichts geschrieben – keine Zeichnung, keine Beschreibung, kein Vorschaubild, kein Thema einer Mindmap, keine Kennzeichnung. Die Regel für das Vorschaubild der Mindmap (Abschnitt 2.1) wird entsprechend geändert.
- Die Bibliothek zeigt Einträge, deren Beschreibung noch nicht geladen ist, als Karte „Wird geladen …“ statt sie wegzulassen, und holt sie nach. Was sich dauerhaft nicht lesen lässt, steht als Hinweis mit Anzahl in der Bibliothek (`unreadableCount`).
- Vor jedem geschützten Schreiben wird der Ordner der Datei aufgefrischt; erst danach gilt der Vergleich mit dem bekannten Stand.

### 3.3 Auffrischen im Betrieb

- **Bibliothek:** beim Start, bei der Rückkehr in den Vordergrund, beim Herunterziehen, nach dem Schließen eines Dokuments und, solange sie sichtbar ist, in Abständen. Die Wurzel und `Notizen/`, `Ordner/`, `Flaechen/` bekommen einen Beobachter.
- **Geöffnete Notiz:** Die Prüfung in Abständen frischt die Ordner der Notiz auf, bevor sie Stände vergleicht.
- **Whiteboard und Mindmap** bekommen denselben Abgleich wie die Notiz: Beobachter und Prüfung in Abständen, fremde Kacheln, Elemente und Knoten werden übernommen und zusammengeführt, ohne dass das Dokument neu geöffnet werden muss. Die Regeln der Notiz gelten sinngemäß (fremde Striche erst in einer Schreibpause, eigene ungespeicherte Änderungen gehen nie verloren, woanders Gelöschtes wird gemeldet).
- **Abstände:** so kurz, dass eine Änderung des anderen Geräts in einem geöffneten Dokument binnen zehn Sekunden und in der Bibliothek binnen dreißig Sekunden erscheint, sofern der Anbieter sie liefert. Die Werte endgültig nach den Protokollen festlegen (Abschnitt 5); das Auffrischen darf weder die Oberfläche bremsen noch den Akku merklich belasten.

### 3.4 Abgleichprotokoll

- Die App hält je Vorgang fest: Zeitpunkt, Ordner oder Datei (relativ zur Ablage), Stufe des Auffrischens, was vorher und nachher zu sehen war (Namen, Zustand, Änderungszeit, Größe), Dauer, Ergebnis des Lesens, Entscheidung beim Übernehmen (übernommen, zusammengeführt, verworfen, eigener Stand geschrieben) und jeden Fehler im Wortlaut.
- **Ort:** in der Ablage unter `Protokoll/<Gerätekennung>/`, eine Datei je Tag. Jedes Gerät schreibt nur in seinen eigenen Ordner; so entstehen keine Konflikte, und die Protokolle beider Geräte liegen über den Anbieter auch auf dem Mac. Die Gerätekennung ist eine je Installation erzeugte Kennung; Gerätetyp, Systemversion, Version und Build der App stehen im Kopf jeder Datei.
- **Schalter** „Abgleichprotokoll“ in den Einstellungen, je Gerät, aus im Auslieferungszustand. Die Abgleichprüfung schaltet es für 24 Stunden ein. Protokolle, die älter als 14 Tage sind, räumt das Gerät in seinem eigenen Ordner ab. Der Schalter nennt, dass die Protokolle im gewählten Ordner liegen und Dateinamen der Ablage enthalten, aber keine Inhalte.
- `Protokoll/` ist eine zusätzliche Ablage im Sinne von Abschnitt 1 (Gegenprobe gegen 0.2 und 0.3).

### 3.5 Abgleichprüfung

Eine Seite in den Einstellungen, erreichbar auf iPad und iPhone, mit zwei Knöpfen und einer Ergebnisanzeige.

- **„Probe schreiben“** legt in `Protokoll/Proben/` ab: einen neuen Ordner mit einer Datei, darin einen weiteren Unterordner mit einer Datei (noch nie gelesene Ebene), und überschreibt die Zählerdatei dieses Geräts (geänderte, schon geladene Datei). Was geschrieben wurde, steht im Protokoll.
- **„Proben suchen“** geht die Stufen des Auffrischens nacheinander durch, von „wie bisher ohne Koordination“ bis zur höchsten, und hält nach jeder Stufe fest, was von den Proben des anderen Geräts zu sehen ist: neuer Ordner, Datei darin, tiefer Unterordner, Stand der Zählerdatei, jeweils mit gelesenem Inhalt. Die Anzeige nennt je Fall die erste Stufe, nach der die Probe sichtbar und lesbar war, oder „nicht gesehen“.
- Die Prüfung arbeitet auch dann, wenn der Ablageordner der Dokumentenordner der App ist; sie meldet dann, dass kein Anbieter beteiligt ist.
- Dialogverzeichnis und Oberflächentests wie für jeden Dialog; im Simulator belegen sie Bedienung und Protokoll, nicht das Verhalten des Anbieters.

### 3.6 Nachbildung eines Dateianbieters für Tests

Damit die Tests das Verhalten aus Abschnitt 2.2 zeigen, bekommt der Kern eine Nachbildung des Dateizugriffs:

- Ordnerlisten bleiben veraltet, bis das Auffrischen angefordert wird; neue Einträge erscheinen erst danach.
- Dateien können Platzhalter sein, die erst beim koordinierten Lesen Inhalt bekommen, auch verzögert.
- Geänderte Dateien liefern bis zum Auffrischen den alten Stand.
- Das Auffrischen kann ausbleiben oder die Frist überschreiten.

Zu jedem Fall der Tabelle in Abschnitt 2.2 entsteht zuerst ein Test, der den heutigen Fehler zeigt, dann die Korrektur. Dazu Tests für: kein Schreiben bei unvollständigem Stand, geschütztes Schreiben gegen einen veralteten lokalen Stand, `prepare` bei veralteter Wurzel, leere Fläche gegen noch nicht geladene Fläche, Mindmap ohne geladene Knoten.

### 3.7 Zwischenprüfung auf dem Mac

Die iPad-App auf dem Mac gegen den echten Ablageordner beim Anbieter laufen lassen (Ort: `CLAUDE.local.md`; fehlt die Angabe, den Ordner mit `schreibwerk.json` im Ordner des Anbieters suchen und dort eintragen). Belegt werden Erkennen und Übernehmen, nicht der Transport auf iPad und iPhone. Vorher die Ablage sichern (Kopie außerhalb des Anbieters); die Prüfung arbeitet mit eigenen Probedokumenten und ändert vorhandene Notizen nicht.

### 3.8 Übergabe des Testbuilds

- Marke `v0.3.2`, Build 11.
- Aus dem Stand der Marke ein signiertes Release-Archiv erzeugen, das in Xcode unter „Organizer“ erscheint, damit Kim es von dort hochladen kann, auch wenn im Arbeitsverzeichnis schon der nächste Schritt läuft. Gelingt das Signieren ohne die Oberfläche von Xcode nicht, steht das am Anfang der Übergabedatei; Kim archiviert dann selbst aus der Marke.
- Übergabedatei `Documentation/Intern/Testabend_0.3.2.md` (nicht versioniert): Stand, Ort des Archivs und das Skript aus Abschnitt 4 zum Abhaken.

## 4. Testabend mit dem Testbuild (Kim)

Ein Vorgang, etwa 20 Minuten. Während des ganzen Tests bleiben die Dateien-App und die App des Anbieters auf beiden Geräten geschlossen. Eine Rückmeldung ist nicht nötig; ausgewertet werden die Protokolle.

### 4.1 Vorbereitung

1. Archiv `0.3.2` im Organizer von Xcode nach TestFlight hochladen.
2. Build 11 auf iPad und iPhone installieren und einmal öffnen.

### 4.2 Skript

| Nr. | Gerät | Handlung | Zeigt |
|---|---|---|---|
| 1 | iPad | Einstellungen → Abgleichprüfung → „Probe schreiben“ | – |
| 2 | iPhone | „Probe schreiben“, eine Minute warten, „Proben suchen“ | erster Blick des iPhones |
| 3 | iPad | „Proben suchen“, dann noch einmal „Probe schreiben“ | erster Blick des iPads; neue Probe |
| 4 | iPhone | eine Minute warten, „Proben suchen“ | neuer Eintrag im bekannten Ordner, geänderte Datei |
| 5 | iPad | neues Notizbuch „Abgleich“, ein Strich auf Seite 1, schließen | – |
| 6 | iPhone | Bibliothek offen lassen und warten, bis „Abgleich“ erscheint (höchstens zwei Minuten, dann einmal herunterziehen); öffnen | Bibliothek, neue Notiz |
| 7 | beide | „Abgleich“ auf beiden Geräten offen, Seite 1: abwechselnd je drei Striche, dazwischen zehn Sekunden Pause | Übernehmen in der geöffneten Notiz |
| 8 | iPad | neues Whiteboard „Abgleich W“ mit einigen Strichen, schließen | – |
| 9 | iPhone | „Abgleich W“ öffnen, sobald es erscheint; nichts ändern | Fläche: leer oder „Wird geladen …“ oder Inhalt |
| 10 | iPhone | Notizbuch „Test“ öffnen, Seitenübersicht zeigen (SW-27) | Vorschaubilder auf dem iPhone |

### 4.3 Woran der nächste Schritt erkennt, dass der Test gelaufen ist

In `Protokoll/` der Ablage liegen Ordner zweier Geräte mit Build 11, und beide enthalten Einträge „Proben suchen“, die nach dem jeweils letzten „Probe schreiben“ des anderen Geräts liegen.

## 5. Schritt 0.3.7 – Abgleich fertigstellen

### 5.1 Auswertung

Die Protokolle beider Geräte auswerten und in der Entwicklungsdokumentation je Fall aus Abschnitt 2.2 festhalten: gesehen ab welcher Stufe, nach welcher Zeit, mit welchen Fehlern. Die Schritte 6, 7 und 9 des Skripts getrennt ausweisen.

### 5.2 Wenn eine Stufe den Ordner auffrischt

- Die niedrigste Stufe, die alle drei Fälle auf beiden Geräten erfüllt, wird der feste Leseweg; die Auswahl der Stufe verschwindet aus dem Betrieb und bleibt nur in der Abgleichprüfung.
- Abstände und Fristen nach den gemessenen Zeiten festlegen (Ziele aus Abschnitt 3.3).
- Was Schritt 7 des Skripts an Fehlern beim Übernehmen zeigt (überschriebene Striche, Konfliktkopien, verworfene Stände), zuerst als Test mit der Nachbildung nachstellen, dann beheben.
- Abgleichprotokoll und Abgleichprüfung bleiben in der App, als Hilfe bei einem anderen Anbieter.
- Bekannte Grenzen und Prüfliste für echte Geräte fortschreiben: Was dieser Test belegt, steht als belegt; alles Übrige (andere Anbieter, Übungsstand, Aufträge, Mindmap zwischen zwei Geräten) als ungeprüft mit erwartetem Verhalten.

### 5.3 Wenn keine Stufe genügt

Ein Rückfallweg wird in diesem Durchgang nicht gebaut, weil er eine Entscheidung und Vorarbeit von Kim braucht. Stattdessen:

- Alles aus Abschnitt 3 bleibt in der App (kein leerer Stand, kein Schreiben auf Ungeprüftes, Protokoll, Prüfung) – es schützt die Daten auch ohne verlässliches Auffrischen.
- Die Bibliothek sagt offen, wenn sie nicht sicher aktuell ist, und nennt, was der Nutzer tun kann.
- Unter `Documentation/Intern/` entsteht eine Entscheidungsvorlage mit den Messwerten und zwei ausgearbeiteten Wegen: iCloud-Ordner der App mit Änderungsmeldungen des Systems; direkter Zugriff auf den vom Nutzer gewählten Anbieter hinter einer anbieterneutralen Schnittstelle, mit dem Dateisystem als Lesepfad. Je Weg: Aufwand, was Kim einmalig tun muss, Folgen für andere Anbieter, Risiken.
- SW-8 und SW-34 bleiben offen; 0.4 wird mit den übrigen Einträgen abgeschlossen und nennt das am Anfang der Entwicklungsdokumentation.

## 6. Schritt 0.3.3 – Fehler und Stiftleiste

Zu jedem Fehler entsteht zuerst ein Test, der ihn zeigt.

### 6.1 iPhone: Seitenübersicht zeigt beschriebene Seite leer (SW-27)

Die Seite ist vorhanden und zeigt ihren Inhalt, wenn man sie öffnet; nur die Miniatur in der Seitenübersicht ist auf dem iPhone leer, auf dem iPad nicht. Mit dem Abgleich hat das nach Kims Befund nichts zu tun. Die Annahme aus 0.2.2 (fehlendes Vorschaubild) hat den Fehler nicht behoben.

- Den Weg der Miniatur auf dem iPhone vom Lesen bis zum Bild nachvollziehen und dabei mindestens prüfen: Welches Bild liefert `PreviewRefresher` auf dem iPhone (Größe, Maßstab, leer gezeichnet)? Wird ein gültiges Bild von einem leeren überschrieben? Hält die Übersicht ein altes Bild fest, obwohl der Stand neuer ist? Zeichnet das iPhone eine Seite, deren Handschrift es selbst nicht schreiben kann, anders als das iPad?
- Das Abgleichprotokoll hält je Miniatur fest, woher ihr Bild stammt (Datei, neu gezeichnet, Platzhalter) und wie groß es ist; Schritt 10 des Testabends liefert die Werte vom Gerät. Lässt sich die Ursache im Simulator nicht finden, wird sie in `0.3.7` mit diesen Werten bestimmt.
- Der Test deckt ein Notizbuch mit mindestens drei beschriebenen Seiten auf dem iPhone-Simulator ab, darunter Seiten, die mit dem iPad-Simulator erzeugt wurden.

### 6.2 Stiftleiste überdeckt den oberen Rand des Blatts (SW-31)

- Das Blatt lässt sich vollständig unter der Stiftleiste hervorschieben: Die Leisten zählen als Rand der Anzeige, nicht als Teil des Blatts. Nach dem Öffnen und nach „Einpassen“ liegt der obere Rand des Blatts sichtbar unter der Leiste; nichts federt zurück.
- Dasselbe für die Leiste am unteren Rand und für die Lupenleiste prüfen.
- Die Regel „nur eine Änderung der Breite passt das Blatt neu ein“ bleibt.
- Oberflächentest auf iPad (13 und 11 Zoll) und iPhone: oberer Rand des Blatts nach dem Öffnen und nach dem Verschieben sichtbar.

### 6.3 Stiftleiste neu ordnen (SW-21, SW-30)

- **Reihenfolge:** Stifte, „+“ | Lupe, Radierer, Lasso, Textfelder und Bilder | Formenerkennung, Mit dem Finger zeichnen | Lineal, Schnellauswahl.
- **Bei Platzmangel wird von rechts gekürzt:** zuerst die Schnellauswahl, dann das Lineal, dann der jeweils nächste Knopf von rechts bis einschließlich Lasso. Stifte, „+“, Lupe und Radierer bleiben in der Leiste; reicht der Platz auch dafür nicht, geht zuletzt die Lupe ins Menü.
- Alles, was aus der Leiste verschwindet, steht im Menü „Mehr“, in derselben Reihenfolge. Die Lupe bleibt hervorgehoben, solange sie eingeschaltet ist, in der Leiste wie im Menü.
- Die Rechnung „was hat Platz“ liegt an einer Stelle (heute `PenToolbar.hasRoomForLens`) und ist für alle Breiten getestet.

### 6.4 Reihenfolge der Stifte ändern (SW-29)

- Halten und Verschieben eines Stifts in der Stiftleiste ändert die Reihenfolge; die übrigen Stifte weichen aus. Die Reihenfolge gilt je Gerät (`ToolboxState`) und auch in der runden Stiftpalette.
- Was ein langer Druck auf einen Stift heute bewirkt, bleibt erhalten: Loslassen ohne Bewegung löst es wie bisher aus.
- Für Bedienungshilfen: Aktionen „Nach links“ und „Nach rechts“ am Stift.

## 7. Schritt 0.3.4 – Auswahl und Symbole

### 7.1 Auswahl: Größe ändern (SW-39)

Das Lasso von PencilKit kann nicht skalieren und gibt seine Auswahl nicht heraus. Deshalb bekommt Schreibwerk eine eigene Auswahl.

- Der Knopf „Lasso“ zeichnet eine eigene Auswahllinie; ausgewählt sind die Striche, die überwiegend darin liegen. Die Regel liegt im Kern und ist getestet.
- Um die Auswahl liegt ein Rahmen mit Griffen: verschieben, Größe ändern (Eckgriffe, Seitenverhältnis bleibt), dazu Duplizieren, Löschen, Kopieren, Ausschneiden und Einfügen. Vor der Umsetzung festhalten, was das Lasso von PencilKit heute anbietet; nichts davon darf entfallen.
- Beim Ändern der Größe ändert sich die Strichstärke im selben Verhältnis.
- Jede Handlung an der Auswahl ist ein Schritt für „Rückgängig“.
- Gilt in Notizen, auf dem Whiteboard (auch über Kachelgrenzen; ein Strich bleibt ganz und gehört danach zur Kachel seines ersten Punkts) und für die freie Handschrift der Mindmap. Textfelder und Bilder behalten ihre eigenen Griffe.
- Auf dem iPhone steht die Auswahl zur Verfügung, soweit dort Handschrift bearbeitet werden kann.

### 7.2 Symbol einfügen: Ort durch Tippen (SW-38)

- Nach der Wahl eines Symbols wartet die App auf einen Tipp: Ein Hinweis am Rand sagt das und bietet „Abbrechen“. Der Tipp setzt die Mitte des Symbols; während des Wartens wird nicht gezeichnet.
- Das Symbol erscheint ausgewählt im Rahmen aus 7.1, sodass sich Lage und Größe sofort ändern lassen. Die feste Größe von 160 Punkt ist nur noch der Ausgangswert.
- Einfügen ist ein Schritt für „Rückgängig“.
- Gilt in Notizen, auf dem Whiteboard und in der Mindmap, auf iPad und iPhone.

## 8. Schritte 0.3.5 und 0.3.6 – Erweiterungen

### 8.1 Bild auf dem Einband (SW-28)

- Im Formular des Notizbuchs: „Bild wählen“ (Fotos oder Dateien) und „Bild entfernen“. Das Bild steht auf dem Einband über dem Titel, in einem festen Feld, füllend beschnitten, mit der Rundung aus `WerkDesign`.
- Ablage als zusätzliche Datei `einband.jpg` im Ordner der Notiz, verkleinert auf höchstens 1024 Punkt an der langen Seite. Die Beschreibung der Notiz bleibt unverändert; vorhanden ist das Bild, wenn die Datei da ist. Duplizieren nimmt es mit.
- Nur Notizbücher. iPad und iPhone. Hell und dunkel prüfen; der Titel bleibt lesbar.

### 8.2 Erkannten Text ansehen und kopieren (SW-32)

- Menü „Mehr“ → „Erkannter Text“: ein Blatt mit dem erkannten Text der gezeigten Seite, auswählbar, mit „Kopieren“ und „Neu erkennen“. Ein Umschalter zeigt stattdessen die ganze Notiz, Seite für Seite mit Seitennummer.
- Keine dauerhafte Anzeige auf dem Blatt.
- Ist für eine Seite noch nichts erkannt, wird die Erkennung angestoßen und der Fortschritt gezeigt.
- Auf dem Whiteboard dasselbe für die ganze Fläche. Die Mindmap hat dafür schon den gegliederten Text.

### 8.3 Kleine Übersicht als Miniatur (SW-33)

- Die kleine Übersicht von Whiteboard und Mindmap zeigt den Inhalt verkleinert statt nur den belegten Bereich: Striche, Textfelder und Bilder, in der Mindmap Knoten und Verbindungen.
- Gezeichnet wird in der Größe der Übersicht, nach einer Änderung kurz verzögert, nie während des Schreibens. Auf sehr großen Flächen darf die Miniatur das Verschieben und Zoomen nicht bremsen; der Test mit der großen erzeugten Fläche aus 0.2.4 belegt das.
- Tippen und Ziehen in der Übersicht wie bisher.

### 8.4 Zeichen der Aufträge in gemalter Form (SW-36)

- Die Zeichen am Seitenrand (rotes „A“ im Kreis, blaues „A“ im Quadrat, grüner Haken) sehen aus wie mit einem dicken Buntstift von Hand gemalt: leicht unregelmäßige Linien, sichtbare Strichstruktur.
- Jedes Zeichen behält seine Gestalt (abgeleitet aus der Kennung des Auftrags), damit es nicht bei jedem Zeichnen anders aussieht.
- Ein Zeichner für Blatt, Auftragsliste als Seite, Miniatur und PDF. Farben, Größe der Tippfläche und Bedienungshilfen bleiben.

### 8.5 Mindmap: Bild im Knoten (SW-37)

- Am gewählten Knoten: „Bild“ (Fotos oder Dateien) und „Bild entfernen“. Das Bild steht im Knoten über dem Text; der Knoten wächst mit, höchstens 160 Punkt breit.
- Ablage als zusätzliche Datei neben dem Knoten, verkleinert auf höchstens 512 Punkt an der langen Seite, nicht in Originalgröße. Löschen des Knotens entfernt sie; Zusammenführen nach jüngerem Stand.
- Vorschaubild, PDF und gegliederter Text (dort als Vermerk „[Bild]“) berücksichtigen das Bild.
- iPad und iPhone; „Rückgängig“ wie für die übrigen Änderungen am Knoten.

### 8.6 Zeichnen lernen: eigene Vorlagen (SW-35)

Die mitgelieferten Vorlagen sind ein Einstieg, aber keine Herausforderung. Der Nutzer soll eigene Bilder hinterlegen können, zum Beispiel aus einem gekauften Buch. Die Bilder bleiben in seinem Ordner; Schreibwerk liefert sie nicht aus und nimmt sie nicht ins Repository.

**Ordner**

- In „Zeichnen lernen“ und in den Einstellungen: „Ordner für eigene Vorlagen wählen“, mit der Ordnerauswahl des Systems, auch bei einem Cloud-Anbieter. Der Ordner ist unabhängig vom Ablageordner. Gemerkt wird er je Gerät über ein Lesezeichen; „Ordner entfernen“ vergisst ihn.
- Die Unterordner legt der Nutzer selbst in der Dateien-App an und legt Bilder hinein. Schreibwerk liest nur: Es ändert, verschiebt und löscht in diesem Ordner nichts und legt dort nichts ab.

**Rubriken und Vorlagen**

- Jeder Unterordner ist eine Rubrik; ihr Name ist der Ordnername. Die eigenen Rubriken stehen unter den mitgelieferten („Grundformen“, „Figuren“ …), nach Namen sortiert, erkennbar als eigene.
- Jedes Bild im Unterordner ist eine Vorlage; ihr Name ist der Dateiname ohne Endung. Gelesen werden JPEG, PNG und HEIC. Bilder direkt im gewählten Ordner bilden eine Rubrik mit dem Namen dieses Ordners. Tiefere Ebenen werden nicht gelesen.
- Raster mit Vorschaubildern wie bei den mitgelieferten Vorlagen; die Suche nach Namen findet auch die eigenen. Verkleinerte Vorschaubilder hält die App im Zwischenspeicher des Geräts, nicht im Ordner.
- Gelesen wird über den Leseweg aus Abschnitt 3 (Auffrischen, Platzhalter, „Wird geladen …“). Neue Unterordner und Bilder erscheinen beim Öffnen von „Zeichnen lernen“ und beim Herunterziehen. Ist der Ordner nicht erreichbar, sagt die App das; die mitgelieferten Rubriken bleiben nutzbar.

**Üben**

- Zwei Arten: **Durchpausen** (das Bild liegt blass und eingepasst im Zeichenfeld, darüber wird gezeichnet; die Deckkraft lässt sich einstellen) und **Frei üben** (leeres Feld neben dem Bild). „Schritt für Schritt“ gibt es für eigene Vorlagen nicht.
- Leeren, wiederholen, „Geübt“ und „In eine Notiz übernehmen“ wie bei den mitgelieferten. Übernommen wird nur die eigene Zeichnung, nicht das Bild.
- Der Übungsstand liegt wie bisher in der Ablage unter `Zeichnen/`, eine Datei je Vorlage; die Kennung ergibt sich aus Rubrik und Dateiname. Wird ein Bild umbenannt oder verschoben, beginnt sein Übungsstand neu.
- Als Symbol einfügen lassen sich eigene Vorlagen nicht; sie sind Bilder, keine Striche.

**Übriges**

- Die Regel „ausschließlich eigene Vorlagen“ für das, was mit der App ausgeliefert wird, bleibt. Tests arbeiten mit erzeugten Bildern; unter `Documentation/` und im Repository liegen keine fremden Bilder.
- iPad und iPhone (auf dem iPhone mit dem Finger). Dialogverzeichnis und Oberflächentests: Ordner wählen und entfernen, Rubrik und Vorlage öffnen, durchpausen, frei üben, als geübt markieren.

## 9. Dokumente fortschreiben

- **`CLAUDE.md`, Abschnitt 1, Zeile „Daten“:** Der Satz „Kein Server, kein Konto, kein Tracking. Schreibwerk spricht selbst mit keinem Cloud-Dienst.“ wird ersetzt durch: „Kein eigener Server, kein Schreibwerk-Konto, kein Tracking. Den Speicherort wählt der Nutzer frei: lokal, iCloud, ein anderer Anbieter der Dateien-App oder ein eigener Server. Ein direkter Zugriff auf den vom Nutzer gewählten Anbieter ist zulässig, wenn der Abgleich es verlangt; eine dauerhafte Bindung an einen einzelnen Anbieter ist es nicht.“ Dasselbe im Gesamtkonzept.
- `CLAUDE.md` und Gesamtkonzept: Entwicklungsstand, Architektur (Leseweg der Ablage, drei Zustände, Abgleichprotokoll und -prüfung, eigene Auswahl), Dateiformat (`Protokoll/`, `einband.jpg`, Bild am Knoten), Ordner für eigene Vorlagen (je Gerät, außerhalb der Ablage), tragende Entscheidungen, „Nicht geprüft“, „Wo was steht“; Verweis auf diesen Auftrag.
- Bekannte Grenzen: Stand des Abgleichs so, wie ihn die Protokolle belegen – nicht besser.
- `CLAUDE.local.md`: Ort der Ablage auf dem Mac, Stand der Verteilung.

## 10. Entscheidungen dieses Auftrags (zur Bestätigung durch Kim)

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 1 | Auffrischen über das Dateisystem in Stufen, gemessen auf den Geräten | sofort direkter Zugriff auf den Anbieter | bindet an keinen Anbieter; der Rückfallweg bleibt offen |
| 2 | Rückfallweg wird nicht ohne Kim gebaut (5.3) | Anbindung an Dropbox oder iCloud auf Verdacht | braucht eine Entscheidung und Vorarbeit von Kim |
| 3 | Protokoll liegt in der Ablage, je Gerät ein Ordner | Protokoll nur auf dem Gerät, von Hand zu teilen | Auswertung ohne Kims Zutun |
| 4 | „Wird geladen …“ und kein Schreiben bei unvollständigem Stand | wie bisher leer anzeigen | Stabilität vor Bequemlichkeit; verhindert überschriebene Stände |
| 5 | Whiteboard und Mindmap bekommen den laufenden Abgleich der Notiz | weiter nur beim Speichern und Nachladen | sonst bleibt derselbe Fehler für zwei Dokumentarten |
| 6 | Stiftleiste: Stifte, „+“, Lupe und Radierer bleiben am längsten (6.3) | streng von rechts bis zum letzten Knopf | ohne Radierer ist die Leiste nicht brauchbar |
| 7 | Eigene Auswahl ersetzt das Lasso von PencilKit (7.1) | zweites Werkzeug nur für die Größe | ein Werkzeug für alles; bisherige Funktionen bleiben |
| 8 | Strichstärke ändert sich mit der Größe | Strichstärke bleibt | Symbol sieht in jeder Größe gleich aus |
| 9 | Einbandbild als Datei `einband.jpg`, Beschreibung unverändert | neues Feld in `notiz.json` | ältere Versionen beschädigen nichts |
| 10 | Erkannter Text: Seite oder ganze Notiz, als Blatt | Einblendung über der Handschrift | ausdrücklich keine dauerhafte Anzeige gewünscht |
| 11 | Ordner für eigene Vorlagen wird je Gerät gewählt; Schreibwerk liest dort nur | fester Unterordner in der Ablage | so gewünscht; die Bilder bleiben, wo der Nutzer sie hinlegt, und werden nie verändert |
| 13 | Eigene Vorlagen: nur eine Ordnerebene; JPEG, PNG, HEIC; kein Einfügen als Symbol | beliebige Tiefe, PDF, Umwandeln in Striche | einfache, vorhersehbare Regel; Bilder sind keine Striche |
| 12 | Bild im Knoten höchstens 512 Punkt, Anzeige höchstens 160 Punkt breit | Originalgröße | ausdrücklich gewünscht: nicht in Originalgröße speichern |

## 11. Ausdrücklich nicht in 0.4

- Anbindung an einen bestimmten Anbieter oder an iCloud (nur Entscheidungsvorlage nach 5.3, falls nötig)
- Zeichenblatt mit Ebenen
- Lupenleiste und Aufträge auf Whiteboard und Mindmap
- Wochentagszuordnung der Aufträge, Tagesseiten, Monats- und Wochenansicht, Ziele
- Webseite, Datenschutzerklärung, App-Store-Eintrag
