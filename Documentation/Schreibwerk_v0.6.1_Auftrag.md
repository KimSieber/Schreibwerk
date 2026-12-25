# Schreibwerk v0.6.1 – Auftrag

Dieses Dokument ist der vollständige Auftrag für Version 0.6.1: zwei Fehler aus dem Test von 0.6 (SW-70, SW-71) und die Befunde aus dem Code-Review vom 25.12.2026 (SW-74 bis SW-82). 0.6.1 ist eine reine Stabilitätsversion ohne neue Funktionen. Das Backlog wird erst nach Fertigstellung nachgezogen; die Kennungen `SW-…` dienen nur der späteren Zuordnung.

Es gelten alle Regeln aus `CLAUDE.md` (Entscheidungsregel, Dokumentation, Tests, Texte, Versionen). Rechner-, konto- und gerätebezogene Angaben stehen in `CLAUDE.local.md`.

**Einzelheiten der Review-Befunde** stehen unter ihrer Kennung (z. B. `M10-50eb0120`) in `Documentation/Intern/reviews/review-2026-12-25/`: `report.md` zum Lesen, `findings.json` zum Suchen. Dort stehen Fundstelle, Ursache und Empfehlung. Die Zeilennummern gelten für den Stand vor diesem Auftrag. Weicht eine Empfehlung des Reviews von diesem Auftrag ab, gilt der Auftrag.

## 1. Arbeitsweise für 0.6.1

- **Ein Durchgang ohne Rückfragen.** Entscheidungen nach der Entscheidungsregel treffen und in der Entwicklungsdokumentation begründen. Abschnitt 10 nennt die Entscheidungen, die dieser Auftrag schon getroffen hat.
- **Kims Anteil ist auf zwei Zeitpunkte begrenzt:**
  1. Start dieses Auftrags.
  2. Abnahme von 0.6.1: Hochladen nach TestFlight und Test auf iPad und iPhone sind ein Vorgang.

  Es gibt keinen Testbuild zwischendurch. Was sich ohne echtes Gerät nicht klären lässt, kommt in die Prüfliste für echte Geräte.
- **Fehler zuerst.** Schritte in dieser Reihenfolge:

| Schritt | Inhalt | Abschnitt |
|---|---|---|
| 1 | Zoomen und Blättern mit dem Finger (SW-71, SW-70) | 2 |
| 2 | Unlesbare Handschrift bleibt erhalten (SW-74) | 3 |
| 3 | Namen von Anhängen und Grenze der Ablage (SW-75) | 4 |
| 4 | Ordnerwechsel und „Rückgängig“ (SW-76, SW-77) | 5 |
| 5 | Fehler nicht mehr verschlucken (SW-78) | 6 |
| 6 | Aufräumen, große PDF-Seiten, Hinweis zur Sperre (SW-79, SW-80, SW-81) | 7 |
| 7 | Testschalter, Werkzeuge, Repository, Testlücken (SW-82) | 8 |
| 8 | Abschluss 0.6.1 | 9 |

- **Zuerst der Test, dann die Behebung:** Zu jedem Fehler der Schritte 1 bis 4 entsteht zuerst ein Test, der ihn zeigt. Lässt sich ein Fehler im Simulator nicht nachstellen, steht das mit Begründung in der Entwicklungsdokumentation.
- **Testdurchgang nach jedem Schritt:** `Werkzeuge/Pruefung/pruefen.sh` auf beiden Simulatoren, alle Prüfungen grün. Erst danach ein Commit je Schritt. Schritt 1 zusätzlich mit den betroffenen Oberflächentests auf einem 11-Zoll-iPad im Vollbild, quer und hoch.
- **Marke:** Es gibt nur eine Marke, `v0.6.1` (annotiert), nach dem Abschluss. Auf `main` liegt nie ein halber Schritt; Begonnenes bleibt auf einem eigenen Zweig. Lässt sich ein Schritt nicht fertigstellen, wird 0.6.1 ohne ihn abgeschlossen, und das steht am Anfang der Entwicklungsdokumentation.
- **Vorab:** Dieser Auftrag wird als erster Commit übernommen; `CLAUDE.md` nennt ihn danach unter „Planung“ als vorliegend. Übertragen (Push) wird erst nach Schritt 3.
- **Öffentliches Repository:** Commit-Nachrichten und öffentliche Dokumente beschreiben die Befunde aus Schritt 3 sachlich als Härtung, ohne Anleitung zum Ausnutzen.
- **Dateiformat:** Die Formatversion bleibt 1, es kommt keine neue Datei der Ablage hinzu. `altversion_pruefen.sh` läuft zusätzlich gegen `v0.6`.
- **Kein Umbau nebenbei:** Die großen Klassen (`NoteEditorModel`, `PageCanvasView`, `BoardCanvasView`, `BoardModel`) werden nicht aufgeteilt, feste Werte und Funktionsköpfe nicht pauschal nachgezogen. Geändert wird, was ein Befund verlangt.
- **Lücken im Auftrag:** nach der Entscheidungsregel entscheiden, nicht nachfragen; jede solche Entscheidung kommt in die Entwicklungsdokumentation unter „Entscheidungen zur Bestätigung“, mit gewähltem Weg und verworfener Alternative.

## 2. Schritt 1 – Zoomen und Blättern mit dem Finger

### 2.1 Zoomen springt zurück (SW-71)

**Befund (Test von 0.6 auf echten Geräten):** Zoomen im Notizblatt ist häufig nicht möglich, hinein wie hinaus. Das Blatt springt in die Größe vor dem Versuch zurück. Bis 0.5 funktionierte es einwandfrei.

**Vermutung aus dem Quelltext (nicht belegt):** Das Verhalten entspricht genau dem Zurücksetzen des Handballenschutzes.

- `HandGuard.moved` meldet `tellClients(rewinds: true)`, sobald die Auflagefläche eines schon zugelassenen Fingers auf 35 Punkt („Normal“) oder 28 Punkt („Stark“) wächst (`TouchGuard.fingerMoved`, Grund `grown`).
- `PageCanvasView.handWasRejected` bricht darauf Rollen und Zoomen ab und stellt Zoom und Lage aus `restingPlace` wieder her, also den Stand vor der Berührung.
- Beim Zoomen drücken Daumen und Zeigefinger flacher auf als beim Tippen. Der Simulator zeigt das nicht, weil die App dort eine feste kleine Auflagefläche einsetzt.

Als zweite Ursache ausschließen: die Grenzen `minimumZoomScale` und `maximumZoomScale` und ein unbeabsichtigter Aufruf von `fitToWidth()` während der Geste.

**Beleg am echten Gerät:** Der Handballenschutz schreibt bei eingeschaltetem Abgleichprotokoll jede verworfene Berührung mit Grund und Auflagefläche mit (`art` = „beruehrung“). Liegen unter `Protokoll/` der echten Ablage (Ort in `CLAUDE.local.md`) solche Einträge seit dem 24.12.2026, diese auswerten. Die Ablage wird dabei nur gelesen.

**Erwartet:**

- Zoomen mit zwei Fingern wirkt immer, in beide Richtungen, auch mit Daumen und bei flach liegenden Fingern. An den Zoomgrenzen federt das Blatt höchstens bis zur Grenze zurück, nie auf den Stand vor der Geste.
- Hat eine Zwei-Finger-Geste mit zugelassenen Fingern begonnen, verwirft sie keine wachsende Auflagefläche mehr.
- Eine schon laufende, erkennbar gewollte Bewegung eines einzelnen Fingers wird nicht allein wegen wachsender Auflagefläche zurückgesetzt.
- **Der Handballenschutz aus SW-62 bleibt wirksam:** Setzt der Stift auf, enden Rollen und Zoomen; eine von Anfang an große Auflagefläche bewirkt nichts; eine Hand kurz vor dem Stift setzt das Blatt zurück.
- Dasselbe gilt für Whiteboard und Mindmap (`BoardCanvasView`).

Die Regel gehört in den Kern (`TouchGuard`) und wird dort getestet. Die App-Tests stellen die wachsende Auflagefläche mit `HandTouch` nach.

### 2.2 Blättern mit dem Finger setzt aus (SW-70)

**Befund:** Das Blättern funktionierte im ersten Test, später nicht mehr. Vor allem das Zurückblättern hängt.

**Ansätze (nicht belegt), einzeln prüfen:**

1. Dieselbe Ursache wie in 2.1: Die Geste wird wegen wachsender Auflagefläche abgebrochen; `pull` läuft dann in den Zweig `default` und blättert nicht.
2. Ein Zustand bleibt hängen. Das passt zu „später nicht mehr“: `TouchGuard` führt Berührungen unter einer Kennung aus `ObjectIdentifier(touch)`, die das System wiederverwendet. Bleibt ein Finger oder ein Stift stehen, etwa nach einer abgebrochenen Berührung oder einem Wechsel in den Hintergrund, erbt die nächste Berührung die alte Entscheidung, oder `isPenDown` bleibt wahr.
3. Beim Zurückblättern konkurriert der Zug nach rechts mit dem Wischen vom linken Bildschirmrand („Zurück“ der Navigation).
4. Die Randlage: Zurückblättern verlangt, dass das Blatt beim Aufsetzen höchstens 2 Punkt vom linken Rand entfernt liegt. Nach Zoomen, Federn oder dem Ändern der Leisten kann es knapp daneben liegen, obwohl der Rand zu sehen ist. Zu prüfen ist auch, ob `restingPlace` und die Ränder beim Beginn der Geste zum selben Zeitpunkt gehören.
5. Der verlangte waagerechte Anteil (doppelt so weit wie senkrecht) ist für einen bogenförmigen Daumenzug zu streng.

**Erwartet:**

- Vor- und Zurückblättern wirken gleich zuverlässig, auch nach langem Arbeiten, nach Zoomen, nach Schreiben mit dem Stift und nach der Rückkehr aus dem Hintergrund.
- Der Zustand der Berührungen wird bei Seitenwechsel, Wechsel in den Hintergrund und Entfernen aus dem Fenster geleert.
- Ein vergrößertes Blatt, das nicht am Rand liegt, blättert weiterhin nicht.
- Ein Test wiederholt mindestens 50 Mal Vor- und Zurückblättern im Wechsel mit Zoomen, Stift und abgebrochenen Berührungen.

Ein weicher Übergang zwischen den Seiten gehört nicht hierher (SW-69, Version 0.7).

## 3. Schritt 2 – Unlesbare Handschrift bleibt erhalten (SW-74)

**Befund:** Lässt sich gespeicherte Handschrift nicht lesen, gilt sie als leer und bleibt beschreibbar. Der nächste Strich überschreibt die Datei.

Befunde: `M10-50eb0120`, `M10-0a9f134a`, `M10-566d2766`, `M10-113ce2b9`, `M10-efa294e4`, `M10-58a7fa69`.

**Erwartet:**

- Neben „nicht geladen“ und „leer“ gibt es den Zustand **„nicht lesbar“** für Seite, Kachel, Notizzettel und Knoten.
- Nicht Lesbares wird nie geschrieben, nie entfernt und nie mit einem leeren Stand zusammengeführt. Es ist nur ansehbar.
- Der Nutzer erfährt es einmal je Dokument, zum Beispiel: „Die Handschrift dieser Seite kann auf diesem Gerät nicht gelesen werden. Sie bleibt unverändert erhalten.“ Das Abgleichprotokoll bekommt einen Eintrag.
- Alles Übrige im Dokument bleibt bearbeitbar.
- Ist nur der fremde Stand beim Zusammenführen nicht lesbar, geht die eigene ungespeicherte Handschrift nicht verloren. Der Weg dafür ist zu entscheiden und zu begründen.
- Wird die Datei später lesbar, etwa weil ein anderes Gerät sie neu schreibt, erscheint sie ohne weiteres Zutun.
- PDF-Export und Vorschau lassen Unlesbares nicht stillschweigend weg: Beim Export kommt eine Meldung, bei der Vorschau ein Protokolleintrag.

Der Test `missingSummary` (`BoardModelTests`) erwartet heute, dass die Kachel mit unlesbarer Zeichnung entfernt wird. Künftig muss sie erhalten bleiben.

**Tests:** je Art der Fläche unlesbare Bytes ablegen, öffnen, schreiben, schließen; danach ist die Datei Byte für Byte unverändert.

## 4. Schritt 3 – Namen von Anhängen und Grenze der Ablage (SW-75)

Befunde: `A5-ea80b873`, `S2-783f5c83`, `S2-6bf21cbe`, `S2-09339bf2`, `S2-471f5589`, `S2-db8ce8c0`, `S3-666807e0`, `M13-9f1a140d`.

**Erwartet:**

- **Zwei Sicherungen:** `StoragePaths` nimmt für Anhänge einen geprüften Typ statt eines beliebigen Textes, und `FileAccess` weist jeden Zugriff (Lesen, Schreiben, Kopieren, Entfernen) außerhalb des Ablageordners ab.
- **Zulässig ist jeder einfache Dateiname:** eine einzelne Pfadkomponente, nicht leer, nicht `.` oder `..`, ohne `/`, ohne führenden Punkt. Die strengere Form `<UUID>.<Endung>`, die `S3-666807e0` vorschlägt, wird **nicht** verlangt, damit kein vorhandener Anhang verschwindet.
- Ein Element mit unzulässigem Namen erscheint wie ein fehlendes Bild. Die gespeicherte Datei bleibt unverändert.
- Kopierte Anhänge bekommen immer einen neu erzeugten Namen; der Name im Ziel hängt nie von gespeichertem Text ab. Entfernt wird beim Zurücknehmen nur, was der Vorgang selbst angelegt hat.
- Die Prüfung vergleicht bereinigte Pfade und berücksichtigt, dass der Ablageordner selbst über einen symbolischen Verweis erreichbar sein kann (z. B. `/var` und `/private/var`). Ordner von Cloud-Anbietern müssen weiter funktionieren. Die Prüfung darf keine zusätzlichen Dateizugriffe je Aufruf kosten.

**Tests:** Suite `AttachmentNameTests` im Kern nach `M13-9f1a140d`, für Notiz und Whiteboard; zusätzlich ein Test mit gewöhnlichen, aber nicht von Schreibwerk erzeugten Dateinamen, die weiter sichtbar bleiben.

## 5. Schritt 4 – Ordnerwechsel und „Rückgängig“

- **Ordnerwechsel (SW-76, `M17-241819e3`):** `AppModel.useFolder` merkt sich den neuen Ordner erst, wenn die Notizen vollständig kopiert sind. Scheitert das Kopieren, bleibt der bisherige Ordner in Kraft, auch nach einem Neustart, und die Meldung sagt das. Ein halb gefüllter Zielordner wird nicht gelöscht; ein neuer Versuch setzt darauf auf, ohne Doppeltes anzulegen. Der Zugriff auf den neuen Ordner muss schon während des Kopierens bestehen.
- **„Rückgängig“ nach dem Hinzufügen (SW-77, `M17-1d8ca2ce`):** Der Hinweis verschwindet erst nach Erfolg. Scheitert der Versuch, bleibt er für einen neuen Versuch stehen, und zweimaliges Tippen löst nicht doppelt aus. Dieselbe Prüfung für die anderen Hinweise mit „Rückgängig“ (Seite als eigene Notiz, Zettel auf andere Seite).

## 6. Schritt 5 – Fehler nicht mehr verschlucken (SW-78)

Alle übrigen Befunde der Regel **M10** (im Report Abschnitt „M10 — Error handling“). Grundsätze:

- **„Nicht geladen“ ist nie „leer“:** Aufträge, Mindmap-Knoten, Zettel, Whiteboard-Texte und erkannter Text geben den Zustand weiter. Die Suche merkt sich ein unvollständiges Ergebnis nicht als vollständig, sondern versucht es erneut.
- **Vom Nutzer Ausgelöstes meldet sein Scheitern:** Foto einfügen, Datei wählen, PDF teilen.
- **Hintergrundarbeit protokolliert ihr Scheitern:** Abgleich, Auflösen von Konfliktkopien, Zurücknehmen halb fertiger Vorgänge. Es erscheint keine Meldung, die beim Schreiben stört.
- Erneute Versuche folgen den vorhandenen Abständen. Es entsteht keine neue regelmäßige Abfrage; der Stand aus SW-65 darf sich nicht verschlechtern (`PollTests`).
- Die drei Befunde in `Werkzeuge/` gehören dazu.

## 7. Schritt 6 – Aufräumen, große PDF-Seiten, Hinweis zur Sperre

- **Aufräumen (SW-79, alle Befunde M11):** Exportierte PDF-Dateien verschwinden nach dem Schließen des Teilen-Fensters und zusätzlich beim Start der App. Das Teilen an eine andere App muss vorher abgeschlossen sein. Wartende Zeitgeber enden mit der Zeichenfläche. Der Zugriff auf einen früher gewählten Ordner endet beim Wechsel, aber erst, wenn keine Arbeit mehr auf ihm läuft.
- **Große PDF-Seiten (SW-80, `S3-dd1d3370`):** „PDF als Seiten“ bekommt dieselbe Obergrenze wie `PDFSource.image`; die Grenze steht an einer Stelle. Gewöhnliche Seiten (A4, A3) bleiben unverändert scharf.
- **Sperre (SW-81, `S8-03b6791c`):** Unter der Einstellung steht: „Die Sperre schützt den Blick in die App. Die Dateien im Ablageordner bleiben in der Dateien-App lesbar.“ Dazu der englische Text und, falls nötig, der Eintrag im Dialogverzeichnis.

## 8. Schritt 7 – Testschalter, Werkzeuge, Repository, Testlücken (SW-82)

- **Testschalter (`A5-761f4d6b`, `S8-b06cd9db`):** Ein Typ `TestArguments` ist die einzige Stelle, die Startargumente liest; außerhalb von Debug-Bauten liefert er nichts. `ScriptedAuthenticator` gehört nicht in den Release-Bau. Ein Test hält beides fest.
- **Werkzeuge (`D1-d33f8ac7`, `D4-31e56527`, `A7-c98db573`):** `Werkzeuge/requirements.txt` nennt Pillow in einer aktuellen, fehlerbereinigten Version (mindestens 13.0.0) mit fester Versionsnummer. Installiert wird in eine eigene, nicht versionierte Python-Umgebung im Projektordner, nicht systemweit. Erzeugte Bilder einmal mit den bisherigen vergleichen. `README.md` nennt die Versionen von Xcode, Python und Pillow, `pruefen.sh` schreibt sie in den Ergebnisordner. `vorlagen_bauen.py` zieht von `Documentation/Intern/` nach `Werkzeuge/Zeichnen/`, ohne lokale Pfade.
- **`CLAUDE.md` (`S9-c59afdd9`):** Die Erlaubnisse zum Committen, Markieren, Übertragen und Löschen ziehen inhaltlich unverändert nach `CLAUDE.local.md`. In `CLAUDE.md` bleibt der Satz, dass die Erlaubnisse dort stehen und ohne diese Datei nicht gelten.
- **Werkbank (`S9-f892de6f`):** `Werkzeuge/Werkbank/`, der Ordner `.werkbank/` und die zugehörige Zeile in `.gitignore` entfallen, ebenso der Abschnitt in `CLAUDE.local.md`. Enthält `.werkbank/` etwas, das noch gebraucht wird, kommt es vorher nach `Documentation/Intern/`.
- **Testlücken (`M13-40f2acc9`, `M13-a71bc7e1`):** wie im Review empfohlen. Übersprungene Tests erscheinen als übersprungen, nicht als bestanden.
- **Review-Profil:** `review-profile.md` nach dem Vorschlag im Anhang des Reports an dem Ort anlegen, den die Review-Anweisung vorsieht. Pflichtfelder im Dateikopf: Datei, Thema, Autor, erstellt. Das Datum der letzten Änderung führt Git. Als bewusst angenommen gilt: Die Sperre verschlüsselt keine Dateien. Enthält das Profil interne Angaben, wird es nicht versioniert.

## 9. Abschluss 0.6.1 und Dokumente

- Version `0.6.1`, Build 16, Marke `v0.6.1`.
- `Documentation/Schreibwerk_v0.6.1_Entwicklungsdokumentation.md`: je Schritt Ursache, Lösung und Tests; belegte Ursachen von SW-70 und SW-71; Entscheidungen mit Begründung, „Entscheidungen zur Bestätigung“, bekannte Grenzen, Prüfliste.
- **Tabelle der Review-Befunde:** jede bearbeitete Kennung mit „behoben“ oder „nicht behoben“ und Grund. Hält ein Befund der Prüfung nicht stand, steht dort die Begründung.
- `CLAUDE.md`, Gesamtkonzept und `README.md`: Stand, Marken, neue Regeln (Zustand „nicht lesbar“, geprüfte Anhangsnamen, `TestArguments`), „Wo was steht“. Die Abnahme von 0.6 eintragen: Alle Tests sind durch, nur der Akkuverbrauch (SW-65) steht aus und wird im Ganztageseinsatz geprüft (Testvermerk SW-73).
- `CLAUDE.local.md`: Stand der Verteilung; Sprint „Version 0.6“ geschlossen; Sprint „Version 0.6.1“ mit SW-70, SW-71 und SW-74 bis SW-82.
- **Prüfliste für echte Geräte**, kurz gehalten, darin mindestens:
  1. Zoomen im Notizblatt, hinein und hinaus, mit Daumen und Zeigefinger, mehrfach hintereinander; ebenso auf dem Whiteboard.
  2. Vor- und zurückblättern mit dem Finger, auch nach längerem Schreiben, nach dem Zoomen und nach dem Ruhezustand.
  3. Mit aufgelegter Hand schreiben: Das Blatt bleibt stehen.
  4. Vorhandene Notizbücher mit Bildern und PDF-Seiten öffnen: Alle Bilder sind da.
  5. Notiz zu einem Notizbuch hinzufügen und „Rückgängig“.
  6. PDF exportieren und an eine andere App teilen.
- Aus dem Stand der Marke `v0.6.1` ein signiertes Release-Archiv erzeugen, das in Xcode unter „Organizer“ erscheint. Gelingt das ohne die Oberfläche von Xcode nicht, steht das am Anfang der Entwicklungsdokumentation, und Kim archiviert selbst aus der Marke. Das Hochladen nach TestFlight übernimmt Kim.

## 10. Entscheidungen dieses Auftrags

Nr. 1 bis 5 sind mit Kim abgestimmt (25.12.2026). Nr. 6 bis 10 hat der Auftrag ergänzt; sie gelten, solange Kim nicht widerspricht, und kommen mit in die „Entscheidungen zur Bestätigung“.

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 1 | Eigene Stabilitätsversion ohne neue Funktionen | Befunde zusammen mit den Wünschen in 0.7 | Fehler zuerst, überschaubare Abnahme |
| 2 | Einfache Dateinamen als Anhänge zulassen | nur `<UUID>.<Endung>` | vorhandene Anhänge bleiben sichtbar |
| 3 | Große Klassen bleiben, wie sie sind | jetzt aufteilen | Speichern und Abgleich laufen stabil |
| 4 | Änderungsdatum im Dateikopf ist kein Pflichtfeld | in rund 200 Dateien nachtragen | Git führt es bereits |
| 5 | Zugriffe nur über den Dienst und Beschreibung des Dateiformats in 0.7 | in 0.6.1 | größerer Eingriff ohne Fehlerbild |
| 6 | Alle Befunde der Regel M10, nicht nur die zur Handschrift | Auswahl | gleiche Ursache, gleiche Tests |
| 7 | Nicht Lesbares nur ansehbar | Sicherungskopie anlegen und weiterschreiben | keine neue Datei der Ablage, kein Datenverlust |
| 8 | Eine Marke `v0.6.1`, ein Commit je Schritt | Marken je Schritt | Nachtrag, kein eigener Funktionsumfang |
| 9 | Handballenschutz verfeinern | Schwellen nur anheben oder Schutz abschalten | SW-62 ist abgenommen und bleibt |
| 10 | Übertragen erst nach Schritt 3 | sofort | das Repository ist öffentlich |

## 11. Ausdrücklich nicht in 0.6.1

- Version 0.7: SW-55, SW-66 bis SW-69, SW-83 (Prüfung der Ablage nur noch beim Öffnen), SW-84 (Zugriffe nur über den Dienst), SW-85 (Beschreibung des Dateiformats). Insbesondere bleiben die Abstände in `PollPlan` unverändert.
- Aufteilen der großen Klassen und Zusammenlegen doppelter Stellen (Review-Pakete 11 und 12), Zeitwerte als übergebener Wert (13), feste Werte (14), Swift 6 für die App (15), Funktions- und Dateiköpfe (17, ausgenommen SW-76, SW-77 und das Review-Profil)
- Verschlüsselung der Ablage
