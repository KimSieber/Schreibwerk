# Schreibwerk v0.2 – Auftrag

Dieses Dokument ist der vollständige Auftrag für Version 0.2. Es fasst die Befunde aus dem Test von 0.1 und die beschlossenen Erweiterungen zusammen. Für die Umsetzung ist es die einzige Quelle; das Backlog wird erst nach Fertigstellung nachgezogen. Die Kennungen in Klammern (`SW-…`) verweisen auf das Backlog und dienen nur der späteren Zuordnung.

Es gelten alle Regeln aus `CLAUDE.md` (Entscheidungsregel, Dokumentation, Tests, Texte, Versionen). Persönliche Angaben (Name im Copyright, Kontaktadresse) stehen in `CLAUDE.local.md`.

## 1. Arbeitsweise für 0.2

- Selbstständig in so vielen Zwischenschritten (`0.1.1`, `0.1.2`, …) wie sinnvoll; jeder Schritt mit grünem Lauf auf iPad- und iPhone-Simulator, Dokumentations- und Textprüfung, Commit und annotierter Marke. Rückfragen gibt es keine; Entscheidungen nach der Entscheidungsregel treffen und in der Entwicklungsdokumentation begründen.
- Ende: Version `0.2` mit `Documentation/Schreibwerk_v0.2_Entwicklungsdokumentation.md` (alle Zwischenschritte zusammengefasst), fortgeschriebenem Gesamtkonzept und erhöhter Build-Nummer. Das Hochladen nach TestFlight übernimmt Kim.
- Empfohlene Reihenfolge nach Risiko: 2.1 → 2.2 bis 2.5 → 2.6 → 2.7 → 2.8 → 2.9. Abweichen ist erlaubt, wenn es der Stabilität dient.
- **Dateiformat:** Neues wird als zusätzliche Dateien neben den vorhandenen abgelegt (Aufträge, Trefferrahmen); vorhandene Dateien behalten Aufbau und Bedeutung. Dann bleibt die Formatversion 1, und eine ältere App übergeht die neuen Dateien. Nur wenn sich eine vorhandene Datei ändern muss, steigt die Formatversion auf 2; ältere Ablagen bleiben lesbar, und Version 0.1 weist eine solche Ablage mit ihrer vorhandenen Meldung „neueres Format“ ab (per Test belegen). In keinem Fall darf eine ältere App Daten beschädigen.
- **Lücken im Auftrag:** nach der Entscheidungsregel entscheiden, nicht nachfragen. Jede solche Entscheidung kommt in die Entwicklungsdokumentation unter „Entscheidungen zur Bestätigung“, mit dem gewählten Weg und der verworfenen Alternative.
- **Übergabe:** Die Entwicklungsdokumentation endet mit einer Prüfliste für den Test auf echten Geräten – alles, was der Simulator nicht belegen kann (langer Druck mit dem Stift, Schreiben in der Lupenleiste, Abgleich zweier Geräte, Face ID), je Punkt mit dem erwarteten Verhalten.

## 2. Inhalt

### 2.1 Geöffnete Notiz übernimmt Änderungen anderer Geräte (SW-8)

Heute zeigt eine geöffnete Notiz Änderungen eines anderen Geräts erst nach erneutem Öffnen. Werden dieselben Seiten auf iPad und iPhone bearbeitet, entstehen unnötige Konflikte.

- Die geöffnete Notiz beobachtet ihre Dateien (Dateikoordination, z. B. `NSFilePresenter`) und übernimmt Änderungen von außen ohne erneutes Öffnen.
- Andere Seiten, Seitenreihenfolge, Titel und Papier: sofort übernehmen.
- Angezeigte Seite: Zeichnungen strichweise zusammenführen (vorhandener `DrawingMerger`); eigene, noch nicht gespeicherte Änderungen gehen nie verloren.
- Wird die Notiz woanders gelöscht oder in den Papierkorb gelegt: verständlicher Hinweis, nichts geht stillschweigend verloren.
- Annahme: keine Datenverluste bei gleichzeitiger Bearbeitung auf zwei Geräten; Tests für Kern und App.

### 2.2 Hinweis „Cloud-Anbieter in der Dateien-App einschalten“ (SW-6)

Schreibwerk nutzt die Ordnerauswahl des Systems und kann nur Anbieter zeigen, die in der Dateien-App unter „Speicherorte“ eingeschaltet sind.

- In den Einstellungen direkt bei „Ordner wählen“ ein kurzer Hinweis, sinngemäß: „Dein Cloud-Anbieter fehlt? Schalte ihn in der Dateien-App unter Speicherorte ein.“
- Derselbe Hinweis in der Ansicht, die erscheint, wenn die Ablage nicht erreichbar ist, und bei der ersten Ordnerwahl.
- Wortlaut passend zur Beschriftung der Dateien-App in Deutsch und Englisch; sichtbar auf iPad und iPhone.

### 2.3 „Über Schreibwerk“ mit Copyright, Kontakt und Webseite (SW-3)

- Copyright-Vermerk „© <Jahr> <Name>“ (Name in `CLAUDE.local.md`).
- Kontaktadresse als antippbarer Mail-Link, Webseite als antippbarer Link (beide in `CLAUDE.local.md`). Die Webseite wird angezeigt, obwohl sie noch entsteht; sie steht vor der Veröffentlichung.
- Adressen zentral in `AppInfo` (nicht verstreut im Code).

### 2.4 Neues App-Symbol (SW-1)

- Vorlage: `Documentation/Intern/AppSymbol_Vorlage_SW-1.png` (Stift schräg über drei Zeilen, darunter ein geschwungener Strich, auf blauem Verlauf). Gewünscht: modern, professionell, minimalistisch.
- Auf Ähnlichkeit mit Symbolen bekannter Notiz-Apps prüfen und so weiterentwickeln, dass es unverwechselbar ist; die Grundidee der Vorlage bleibt erkennbar. Farben aus `WerkDesign` bevorzugen, damit es zur Familie passt.
- Quelle als Vektorgrafik (SVG) im Repository, z. B. unter `Werkzeuge/AppSymbol/`, mit einem Skript, das daraus alle Größen erzeugt.
- In `Assets.xcassets/AppIcon.appiconset` einbinden: Ausgangsgröße 1024 × 1024 sowie die Erscheinungsbilder hell, dunkel und getönt. Die einzelnen Größen für iPhone und iPad (Home-Bildschirm, Spotlight, Einstellungen, Benachrichtigungen) werden mit erzeugt und im Asset-Katalog hinterlegt, damit kleine Größen eigens geprüft und bei Bedarf vereinfacht werden können.
- Die Prüfung im Archiv (keine Warnungen zum Symbol) gehört zur Annahme.
- In der Entwicklungsdokumentation festhalten, mit welchen Apps verglichen und was gegenüber der Vorlage geändert wurde. Eine Vorschau (1024 px, alle drei Erscheinungsbilder) nach `Documentation/Intern/` legen.
- Gesamtkonzept, Abschnitt 7: Hinweis „vorläufiger Entwurf“ entfernen.

### 2.5 Optionale Sperre mit Face ID oder Code (SW-11)

- In den Einstellungen einschaltbar, standardmäßig **aus**. Gilt je Gerät (nicht in der Ablage).
- Entsperren mit Face ID / Touch ID, ersatzweise mit dem Gerätecode (`LocalAuthentication`).
- Sperre beim Start und nach Wechsel in den Hintergrund; Verzögerung wählbar: sofort, nach 1 Minute, nach 5 Minuten.
- Im App-Umschalter keine lesbaren Inhalte (Abdeckung beim Wechsel in den Hintergrund, nur bei eingeschalteter Sperre).
- Hat das Gerät weder Biometrie noch Code, ist der Schalter nicht bedienbar und nennt den Grund.
- Schlägt das Entsperren fehl oder wird es abgebrochen, bleibt die App gesperrt und bietet „Erneut versuchen“; es gibt keinen Weg an der Sperre vorbei.
- `NSFaceIDUsageDescription` in Deutsch und Englisch.

### 2.6 Suchtreffer hervorheben (SW-9)

Heute führt ein Treffer auf die Seite, ohne die Fundstelle zu zeigen.

- Beim Öffnen aus der Suche wird die Fundstelle markiert und in den sichtbaren Ausschnitt gebracht.
- Handschrift: Begrenzungsrahmen aus der Texterkennung (Vision) zusammen mit dem erkannten Text bei der Seite ablegen. Seiten ohne Rahmen (ältere Ablagen) werden im Hintergrund nacherkannt; bis dahin führt der Treffer ohne Markierung auf die Seite.
- Textfelder und PDF-Text: Fundstelle im Element markieren.
- Mehrere Treffer auf einer Seite: alle markiert, Wechsel zwischen den Treffern möglich.
- Die Markierung verschwindet beim Weiterschreiben oder nach Antippen.

### 2.7 Seitenübersicht im Notizbuch (SW-5)

Die vorhandene Seitenübersicht (Blatt) wird zur dauerhaften Übersicht, die man ein- und ausblendet.

- Aufruf über einen Knopf an der Seitennummern-Leiste am unteren Rand; Schließen über einen Knopf („X“).
- **iPad hochkant und iPhone:** Das Einzelblatt weicht einem Raster aus Miniaturen (2 oder 3 Spalten je nach Breite) zum Blättern und Auswählen; Auswahl öffnet die Seite.
- **iPad quer:** Miniaturen untereinander in einer Leiste am linken Rand; die Seitenleiste der Bibliothek ist währenddessen ausgeblendet. Rechts bleibt das Einzelblatt; Antippen einer Miniatur zeigt die Seite.
- In der Übersicht: Seiten per Ziehen verschieben; über das Kontextmenü duplizieren und löschen (mit der vorhandenen Bestätigung); neue Seite hinter der gewählten einfügen. Das bisherige Blatt `PageOverviewSheet` entfällt, seine Funktionen gehen vollständig in die neue Übersicht über.
- Die aktuelle Seite ist hervorgehoben; Miniaturen nutzen die vorhandenen Vorschaubilder.

### 2.8 Auftragsliste (SW-7)

In Notizen werden Aufträge markiert und je Notiz in Listen geführt. „Notiz“ meint hier das einzelne Dokument: ein Notizbuch oder eine lose Notiz.

**Arten und Darstellung**

- Eigener Auftrag: rotes „A“ im Kreis. Delegation (Auftrag an andere): blaues „A“ im Quadrat.
- Das Zeichen steht am **linken Seitenrand** (fester Abstand zur Blattkante, Durchmesser bzw. Kantenlänge etwa 22 Punkt in Seitenkoordinaten) auf der Höhe der Stelle, an der es erfasst wurde. Mehrere Zeichen auf gleicher Höhe rücken nebeneinander.
- Erledigt: großer grüner Haken über dem Zeichen; darunter in kleiner grüner Schrift der Erledigungsvermerk, höchstens zwei Zeilen, der volle Text steht im Fenster.
- Das Zeichen ist kein Strich und kein Textfeld: Radierer und Lasso erfassen es nicht; es liegt über der Handschrift und ist auch im Schreibmodus antippbar (ein Tipp mit Stift oder Finger auf das Zeichen zeichnet nichts). Verschieben ist in 0.2 nicht vorgesehen.

**Erfassen – vollständig mit dem Stift**

- **Langer Druck:** Der Stift setzt auf und bleibt 0,5 s liegen, ohne sich mehr als wenige Punkt zu bewegen. Dann öffnet die runde Stiftpalette (`PenRing`) mit ihrem Mittelpunkt an dieser Stelle; der bis dahin entstandene Punkt wird verworfen, nicht gespeichert und erscheint nicht in „Rückgängig“. Abgrenzung zur Formenerkennung: Diese verlangt einen Strich von mindestens 24 Punkt Länge, der am Ende ruht; der lange Druck gilt nur, solange seit dem Aufsetzen keine Strecke zurückgelegt wurde. Ein langer Druck mit dem Finger wirkt ebenso.
- Der lange Druck gilt mit allen Schreibwerkzeugen und dem Radierer; nicht im Modus „Textfelder und Bilder“ und nicht auf einem vorhandenen Element.
- Die Palette erhält zwei zusätzliche, beschriftete Einträge „Auftrag“ und „Delegation“ (mit dem jeweiligen Zeichen). Sie erscheinen immer, auch wenn die Palette über die Geste am Stift oder die Stiftleiste geöffnet wurde; dann gilt als Stelle die Höhe des zuletzt geschriebenen Strichs auf dieser Seite, ersatzweise die Mitte des sichtbaren Ausschnitts.
- Nach der Wahl wird das Zeichen gesetzt und ein kleines Fenster geöffnet. Schließen ohne Eingabe behält den Auftrag; „Abbrechen“ verwirft ihn.
  - Datum: wählbar, nicht Pflicht
  - Notiz: optional
  - nur Delegation: Empfänger als freier Text, mit Vorschlägen aus den früher in dieser Ablage eingegebenen Empfängern; kein Zugriff auf Kontakte
- Tipp auf ein vorhandenes Zeichen öffnet dasselbe Fenster: ändern, als erledigt markieren (mit optionalem Erledigungsvermerk als getipptem Text), wieder öffnen, entfernen.
- iPhone: gleiche Funktionen mit langem Fingerdruck auf der Seite.

**Listen**

- Je Notiz zwei Listen, „Aufträge“ und „Delegationen“, in einer Ansicht mit Umschalter. Aufruf: eigener Knopf in der oberen Leiste des Editors (auf dem iPhone bei Platzmangel im Menü „Mehr“) und im Kontextmenü der Notiz in der Bibliothek. Es gibt **keine** Liste über mehrere Notizen hinweg.
- Zeile: Zeichen, Datum, Seitennummer, Notiz bzw. Empfänger, bei Erledigten der Vermerk.
- Sortierung nach Datum aufsteigend, Aufträge ohne Datum danach in Seitenreihenfolge. Delegationen wahlweise nach Empfänger gruppiert oder nur nach Datum.
- Filter: offen (Vorgabe) / erledigt / alle. Erledigen ist auch aus der Liste möglich.
- Tipp auf einen Eintrag öffnet die Seite, bringt die Stelle in den sichtbaren Ausschnitt und hebt das Zeichen kurz hervor.
- **Vorbereitung Löhn-Methode:** Später sollen Aufträge grafisch einem Wochentag zugeordnet werden; die Form wird erst im Praxistest festgelegt. In 0.2 wird davon nichts gebaut. Datenmodell und Liste sind aber so anzulegen, dass ein weiteres Feld „geplanter Tag“ und eine Wochenansicht ohne Umbau hinzukommen können (unbekannte Felder beim Lesen erhalten, Liste aus einer Abfrage im Kern statt aus der Ansicht).

**Ablage**

- Eine Datei je Auftrag: `Notizen/<UUID>/Seiten/<UUID>/Auftraege/<UUID>.json` mit Art, Lage (y in Seitenkoordinaten), Erfassungszeit, Datum, Notiz, Empfänger, Erledigt-Zeitpunkt, Erledigungsvermerk, Änderungszeit. Entfernen löscht die Datei. Konfliktkopien: der jüngere Stand gewinnt je Auftrag.
- Duplizieren einer Seite nimmt die Aufträge mit (neue Kennungen); Löschen der Seite entfernt sie.
- Im PDF-Export erscheinen die Zeichen samt Haken und Vermerk am Rand.
- Die Suche findet Notiz, Empfänger und Erledigungsvermerk.

### 2.9 Lupenleiste (SW-4)

Komfortables Schreiben von Zeilen in gleichbleibender Handschriftgröße, nach dem Muster der Zoom-Leiste bekannter Notiz-Apps. Beispielbild: `Documentation/Intern/Lupenleiste_Beispiel_SW-4.png` – oben das Blatt mit dem Rahmen, unten der Schreibstreifen, darin links das hinterlegte Feld zum Weiterschreiben.

**Ein- und Ausschalten**

- Lupenknopf in der **oberen Leiste** des Editors, nur auf dem iPad. Vorgabe beim Öffnen einer Notiz: aus.
- Aus: weder Rahmen noch Schreibstreifen sind zu sehen; der Editor verhält sich wie bisher (Zeichnen, Lesen).
- Ein: Rahmen und Schreibstreifen erscheinen. Der Rahmen steht dort, wo er auf dieser Seite in dieser Sitzung zuletzt stand; sonst oben links im sichtbaren Ausschnitt, an der Lineatur ausgerichtet. Seine Größe ist die zuletzt benutzte (je Gerät gespeichert).

**Aufbau**

- **Schreibstreifen:** fest am unteren Bildschirmrand, volle Breite, Schreibfläche etwa 220 Punkt hoch, darüber eine schmale Leiste mit den Knöpfen. Lage und Größe sind nicht veränderbar. Das Blatt darüber bleibt bedienbar und wird so verschoben, dass der Rahmen sichtbar bleibt.
- **Rahmen auf dem Blatt:** Rechteck mit demselben Seitenverhältnis wie die Schreibfläche. Verschiebbar durch Ziehen am Rand; ein Griff unten rechts ändert die Größe, das Seitenverhältnis bleibt immer erhalten. Dreht man das Gerät, behält der Rahmen seine Breite, die Höhe folgt dem neuen Verhältnis.
- **Vergrößerung** = Breite der Schreibfläche ÷ Breite des Rahmens; Vorgabe 2,5-fach, zulässig 1,5- bis 5-fach. Man schreibt im Streifen immer gleich groß; ein kleinerer Rahmen ergibt kleinere Schrift auf dem Blatt, ein größerer größere.
- Der Streifen zeigt alles, was im Rahmen liegt (Lineatur, Handschrift, Textfelder, Bilder, PDF). Was im Streifen geschrieben wird, liegt in Seitenkoordinaten im Rahmen und ist auf dem Blatt sofort zu sehen, Strich für Strich schon während des Schreibens. Strichstärken werden mit umgerechnet: Die im Streifen sichtbare Stärke entspricht vergrößert der Stärke auf dem Blatt.
- Im Streifen wirken alle Stifte, Radierer, Lasso, Rückgängig/Wiederherstellen und die Formenerkennung wie auf dem Blatt; es gibt nur eine gemeinsame Rückgängig-Folge. Schreiben direkt auf dem Blatt bleibt möglich.

**Fließendes Weiterschreiben – ohne Knopf**

Bezeichnungen: *Fenster* ist der Bereich des Blatts, den der Rahmen umschließt; *b* seine Breite.

1. Sobald ein abgeschlossener Strich in das rechte Drittel des Fensters reicht, erscheint über dem **linken Drittel** der Schreibfläche ein hinterlegtes Feld (im Beispiel bläulich). Es zeigt das rechte Drittel des Fensters, also das zuletzt Geschriebene samt freiem Platz dahinter, im selben Maßstab. Es ist der Anfang des nächsten Fensters.
2. Setzt der Stift **in diesem Feld** an, rückt das Fenster um zwei Drittel von *b* nach rechts: Der Rahmen auf dem Blatt wandert mit, die Schreibfläche zeigt nun das neue Fenster in voller Breite, das Feld verschwindet. Der begonnene Strich läuft dabei ohne Sprung weiter, weil das Feld den Anfang des neuen Fensters bereits lagegleich gezeigt hat.
3. Schreibt man stattdessen rechts vom Feld weiter, gilt wie bisher das alte Fenster; das Feld bleibt stehen. Ein kleines „X“ am Feld blendet es aus, bis wieder ein Strich im rechten Drittel endet.
4. **Zeilenende:** Bleibt rechts vom Fenster bis zum rechten Rand weniger als ein Drittel von *b*, zeigt das Feld statt der Fortsetzung den Anfang der nächsten Zeile: linker Rand, einen Zeilenschritt tiefer. Ansetzen im Feld versetzt das Fenster dorthin.
5. **Ränder und Zeilenschritt:** Linker Rand ist die linke Kante des Rahmens, wie er zuletzt von Hand gesetzt wurde; rechter Rand ist die rechte Blattkante abzüglich 24 Punkt. Der Zeilenschritt ist die Rahmenhöhe, auf ein ganzes Vielfaches des Linienabstands der Lineatur gerundet (mindestens einer); bei blankem Papier die Rahmenhöhe.
6. **Seitenende:** Passt keine weitere Zeile auf die Seite, erscheint kein Feld; es wird keine Seite selbsttätig angelegt.

**Knöpfe in der Leiste des Streifens** (für Korrekturen, nicht für den normalen Ablauf): Fenster ein Stück nach links, nach rechts, neue Zeile, linken und rechten Rand an die jetzige Rahmenkante setzen, Lupe schließen.

**Annahme**

- Mehrere Zeilen hintereinander schreiben, ohne den Stift für etwas anderes als das Schreiben abzusetzen.
- Kernlogik testgetrieben im Kern, ohne Oberfläche: Umrechnung zwischen Streifen und Blatt in beide Richtungen, Größenänderung mit festem Verhältnis und Grenzen, Bedingung für das Feld, Vorrücken, Zeilenwechsel, Seitenende.
- Oberflächentests: ein- und ausschalten (Rahmen und Streifen erscheinen und verschwinden), Größe ändern, Vorrücken und Zeilenwechsel über die Knöpfe.

## 3. Ausdrücklich nicht in 0.2

- Wochentagszuordnung nach der Löhn-Methode (nur vorbereiten, siehe 2.8)
- Webseite, Datenschutzerklärung, App-Store-Eintrag (später)
- Alles aus Version 0.3 (Whiteboard, Mindmap, Zeichnen)
