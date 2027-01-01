# Schreibwerk v0.7.1 – Auftrag

Dieses Dokument ist der vollständige Auftrag für Version 0.7.1: ein einziger Fehler aus dem Test von 0.7 (SW-86, Herauszoomen auf Whiteboard und Mindmap). 0.7.1 ist ein Nachtrag ohne neue Funktionen. Die Kennung `SW-86` dient nur der späteren Zuordnung; das Backlog wird außerhalb von Claude Code nachgezogen.

Es gelten alle Regeln aus `CLAUDE.md`. Rechner-, konto- und gerätebezogene Angaben stehen in `CLAUDE.local.md`.

## 1. Befund

**Test von 0.7 (Build 18) auf dem iPad, 01.01.2027:** Das Herauszoomen mit zwei zueinander gezogenen Fingern gelingt auf Whiteboard und Mindmap weiterhin nicht. Hineinzoomen gelingt. Im Notizbuch arbeitet der Zoom in beide Richtungen einwandfrei, mit derselben Handhaltung.

Die Änderung aus 0.7 (untere Zoomgrenze unter „Alles zeigen“, Federn an der Grenze) behebt einen anderen, im Simulator nachgestellten Fall. Sie bleibt.

## 2. Belege vom Gerät

1. **Handballenschutz „Aus“:** Damit gelingt das Herauszoomen auf Whiteboard und Mindmap sofort.
2. **Abgleichprotokoll des iPads vom 01.01.2027** (Ort der Ablage in `CLAUDE.local.md`; nur lesen), 24 Einträge der Art „beruehrung“:
   - Gespreizte Finger setzen mit 42, 52, 63 und 73 Punkt Halbmesser auf. Die Schwelle der Stufe „Normal“ liegt bei 35 Punkt (`PalmProtection.palmRadius`); solche Finger werden beim Aufsetzen als Hand verworfen („große Auflagefläche“).
   - Auf der Notizseite stehen dieselben Einträge „verworfen“, daneben Einträge „belassen“. Das Zoomen gelingt dort trotzdem jedes Mal.
   - Auf der Fläche sind im zweiten Durchgang alle Berührungen verworfen, teils beide Finger beim Aufsetzen, teils der zweite als „Auflagefläche gewachsen“.

## 3. Ursache

Zwei Dinge wirken zusammen. Das erste ist am Gerät belegt, das zweite aus dem Quelltext abgeleitet und vor der Behebung mit einem Test zu belegen.

1. **Die Regel:** `TouchGuard.rejection(radius:at:)` verwirft einen Finger mit großer Auflagefläche schon beim Aufsetzen (`.palm`). Für zwei Finger gibt es dort keine Ausnahme; die Ausnahme aus 0.6.1 (gewollte Geste) gilt nur für Auflageflächen, die nach dem Aufsetzen wachsen. Ist der zuerst aufsetzende Finger verworfen, bleibt `HandBlocker` offen und schlägt beim Abheben an: Rollen und Zoomen entfallen für diese Berührungen ganz. Eng stehende Finger (Hineinzoomen) setzen mit den Kuppen auf und bleiben unter der Schwelle.
2. **Der Unterschied zwischen Blatt und Fläche:** `HandBlocker.guardScrolling` ruft `scrollView.pinchGestureRecognizer?.require(toFail: self)`. `BoardCanvasView` setzt seine Zoomgrenzen vor diesem Aufruf, die Zoomgeste existiert, und sie wartet auf die Sperre. `PageCanvasView` setzt seine Zoomgrenzen erst in `fitToWidth`, nach dem Aufruf. Solange eine UIScrollView nicht zoomen kann, liefert sie keine Zoomgeste; die Zeile bewirkt dann nichts. Das Zoomen des Notizblatts hing deshalb vermutlich nie an der Sperre. Das erklärt, warum das Notizblatt zoomt, obwohl die Finger auch dort verworfen werden.

## 4. Erwartet

- **Zwei Finger sind eine Geste:** Setzen zwei Finger innerhalb von `TouchGuard.pairTime` auf, dürfen sie rollen und zoomen, auch wenn einer oder beide mit großer Auflagefläche aufsetzen, und gleich in welcher Reihenfolge. Der zuerst verworfene Finger wird dabei wieder zugelassen, wie es die Regel für „Stift gerade abgehoben“ schon tut. Beide gelten als gewollte Geste; wachsende Auflagefläche verwirft sie nicht mehr.
- **Der Schutz beim Schreiben bleibt (SW-62):**
  - Solange der Stift aufliegt, bewirkt keine Fingerberührung etwas, auch nicht zu zweit.
  - Ein einzelner Kontakt mit großer Auflagefläche bewirkt weiterhin nichts.
  - Setzt der Stift kurz nach den Fingern auf, kehrt die Fläche wie bisher an die Stelle davor zurück.
- **Blatt und Fläche verhalten sich gleich.** Die Sperre wird für beide auf dieselbe, bewusst gewählte Weise angemeldet, unabhängig davon, wann die Zoomgrenzen gesetzt werden. Ein Test hält für Blatt und Fläche fest, ob die Zoomgeste auf die Sperre wartet. Reihenfolge der Arbeit: zuerst die Regel, dann die Anmeldung – sonst bekäme das Notizblatt den Fehler der Fläche.
- **Protokoll:** Wird ein Paar trotz großer Auflagefläche zugelassen, steht das als eigener Eintrag „belassen“ mit Grund und Auflagefläche im Abgleichprotokoll.
- Whiteboard, Mindmap, Notizblatt, Schreibstreifen der Lupe, Übungsfeld und PDF-Seite sind durchzusehen; überall, wo die Sperre gilt, gilt dieselbe Regel.
- Die Regeln aus 0.6.1 (SW-70, SW-71) und die Zoomgrenze aus 0.7 bleiben unverändert.

**Nicht ändern, aber festhalten:** Ein einzelner flach aufliegender Finger (42 Punkt und mehr) rollt und blättert nach der heutigen Regel nicht. Ob das im Gebrauch stört, ist nicht gemeldet. Die Entwicklungsdokumentation nennt es unter „Bekannte Grenzen“ mit den gemessenen Werten.

## 5. Tests

Der Simulator liefert keine Auflagefläche (`HandTouch` setzt dort einen festen Wert). Die Tests geben die gemessenen Werte deshalb vor.

- **Zuerst die Tests, die den Fehler zeigen:**
  - Kern (`TouchGuardTests`): zwei Finger mit 42, 52, 63 und 73 Punkt, in beiden Reihenfolgen, auch einer klein und einer groß – am Stand von `v0.7` verworfen.
  - App: `HandBlocker` mit solchen Berührungen (`HandTouch` mit Halbmesser) – am Stand von `v0.7` „verweigert“.
  - App: der Test zur Anmeldung der Sperre für `PageCanvasView` und `BoardCanvasView`; er belegt oder widerlegt Punkt 2 aus Abschnitt 3. Wird er widerlegt, steht der wirkliche Unterschied zwischen Blatt und Fläche in der Entwicklungsdokumentation, bevor etwas geändert wird.
- **Danach:** dieselben Tests grün; dazu die Gegenfälle – Stift liegt auf, einzelner großer Kontakt, zweiter Finger später als `pairTime`, Stift folgt den Fingern innerhalb der Rücknahmezeit, Stufe „Stark“ (28 Punkt), Stufe „Aus“.
- Die vorhandenen Tests zu SW-62, SW-70 und SW-71 bleiben grün und unverändert; muss einer angepasst werden, steht der Grund in der Entwicklungsdokumentation.
- Ein ganzer Prüflauf (`Werkzeuge/Pruefung/pruefen.sh`) auf beiden Simulatoren, danach `testBoardZoomOut` und die Oberflächentests zum Handballenschutz zusätzlich auf dem 11-Zoll-iPad quer und hoch. Die Regeln für den Speicher des Rechners aus der laufenden Arbeit gelten weiter: nie mehr als zwei Simulatoren gleichzeitig, Zusatzläufe nacheinander.

## 6. Arbeitsweise und Abschluss

- Ein Durchgang ohne Rückfragen; ein Commit, bei Bedarf ein zweiter für die Dokumente. Auf `main` liegt nie ein halber Stand.
- Version `0.7.1`, Build 19, Marke `v0.7.1` (annotiert). Die Formatversion bleibt 1, an der Ablage ändert sich nichts.
- Dieser Auftrag wird als erster Commit übernommen.
- `Documentation/Schreibwerk_v0.7.1_Entwicklungsdokumentation.md`: Befund, Belege vom Gerät mit den gemessenen Werten, belegte Ursache, Lösung, Tests, Entscheidungen zur Bestätigung, bekannte Grenzen, Prüfliste. Am Anfang steht, was am Gerät belegt ist und was nur am Mechanismus.
- `CLAUDE.md` (eine Zeile in der Versionstabelle, die Regel „zwei Finger sind eine Geste“ im Eintrag „Hand, Finger und Stift“, SW-86 aus „Offen aus dem Gebrauch“ erst nach der Abnahme), Gesamtkonzept und `README.md`. Die Entwicklungsdokumentation 0.7 bekommt am Abschnitt zu SW-86 den Hinweis, dass der Test am Gerät den Fehler weiter zeigte und 0.7.1 ihn behebt.
- `CLAUDE.local.md`: Stand der Verteilung; unter `Protokoll/` liegt seit dem 01.01.2027 ein Protokoll des iPads mit Einträgen der Art „beruehrung“.
- Aus dem Stand der Marke `v0.7.1` ein signiertes Release-Archiv für den Organizer. Das Hochladen übernimmt Kim.

**Prüfliste für echte Geräte** (vorher das Abgleichprotokoll einschalten, Handballenschutz auf „Normal“):

1. Whiteboard, Mindmap und Notizseite: je zehnmal mit weit gespreizten Fingern herauszoomen, auch mit Daumen und Zeigefinger flach – jedes Mal folgt die Fläche, das Rechteck der kleinen Übersicht folgt mit.
2. Dasselbe in der Stufe „Stark“.
3. Mit aufgelegter Hand schreiben, auf Notizseite, Whiteboard und Mindmap: Nichts rollt, nichts zoomt, es entstehen keine Striche der Hand.
4. Die Hand auflegen und unmittelbar danach mit dem Stift schreiben: Blatt und Fläche stehen danach an derselben Stelle wie vorher.
5. Nach dem Test das Protokoll auswerten: Einträge „belassen“ für die Paare, keine Einträge „verworfen“ während des Zoomens.

## 7. Entscheidungen dieses Auftrags

Nr. 1 und 2 sind mit Kim abgestimmt (01.01.2027). Nr. 3 bis 5 hat der Auftrag ergänzt; sie gelten, solange Kim nicht widerspricht, und kommen mit in die „Entscheidungen zur Bestätigung“.

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 1 | Eigener Nachtrag 0.7.1 nur für SW-86 | mit Version 0.8 | Fehler zuerst; 0.8 hat ein anderes Thema |
| 2 | Zwei Finger kurz nacheinander gelten als Geste, auch mit großer Auflagefläche | Schwelle anheben oder Schutz abschalten | gemessene Finger reichen bis 73 Punkt; eine höhere Schwelle ließe die Hand durch |
| 3 | Blatt und Fläche bekommen dieselbe Anmeldung der Sperre | Fläche wie das Blatt ohne Sperre für das Zoomen | ein Verhalten, ein Test; kein Verhalten aus Zufall |
| 4 | Keine obere Grenze der Auflagefläche für das Paar | Paare oberhalb eines Werts weiter verwerfen | es gibt keine Messwerte einer aufgelegten Hand; der Stift nimmt eine Fehlauslösung zurück |
| 5 | Einzelner flacher Finger bleibt verworfen | auch ihn zulassen | SW-62 ist abgenommen; kein Befund dazu |

## 8. Ausdrücklich nicht in 0.7.1

- Alles aus Version 0.8 (Energiebedarf, Startzeit, Öffnen eines Notizbuchs, Bildschirm anlassen).
- Änderungen an den Schwellen des Handballenschutzes, an der Rücknahme und an den Stufen.
- Umbau von `HandGuard`, `HandBlocker` oder der großen Klassen über das hinaus, was der Fehler verlangt.
