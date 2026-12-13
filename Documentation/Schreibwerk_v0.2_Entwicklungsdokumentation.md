# Schreibwerk v0.2 – Entwicklungsdokumentation

Stand: 13.12.2026. Version 0.2 „Testbefunde und Erweiterungen“ entsteht in Zwischenschritten; jeder Schritt ist auf iPad und iPhone geprüft und markiert. Dieses Dokument fasst alle Schritte zusammen.

## Zwischenschritte

| Marke | Inhalt | Auftrag |
|---|---|---|
| `v0.1.1` | Geöffnete Notiz übernimmt Änderungen anderer Geräte | 2.1 |

## Schritt 0.1.1 – Geöffnete Notiz übernimmt Änderungen anderer Geräte

### Was sich ändert

Bisher las der Editor eine Notiz beim Öffnen und schrieb danach nur noch. Hatte ein zweites Gerät dieselbe Notiz offen, überschrieb das später speichernde Gerät den Stand des anderen. Jetzt gleicht die geöffnete Notiz laufend mit der Ablage ab:

- **Titel, Papier, Seitenfolge, neue und gelöschte Seiten** gelten sofort; die Bibliothek erfährt davon.
- **Handschrift der gezeigten Seite** wird strichweise zusammengeführt. Eigene, noch nicht gespeicherte Striche bleiben immer erhalten.
- **Textfelder und Bilder der gezeigten Seite** werden je Element zusammengeführt.
- **Notiz woanders in den Papierkorb gelegt:** Hinweis mit „Wiederherstellen“ und „Notiz schließen“.
- **Notiz woanders gelöscht:** Es wird nichts mehr geschrieben; Rückfrage mit „Behalten“ (schreibt die Notiz mit dem hier vorliegenden Stand zurück) und „Notiz schließen“.
- **Gezeigte Seite woanders gelöscht:** Ohne eigene Änderung erscheint die Nachbarseite mit Hinweis; mit eigener Änderung bleibt die Seite erhalten und wird zurückgeschrieben, ebenfalls mit Hinweis.

### Aufbau

| Baustein | Ort | Aufgabe |
|---|---|---|
| `FileAccess.stamp`, `stamps(under:)` | Kern | Änderungszeit und Größe von Dateien, ohne sie zu lesen |
| `NoteSync` (Erweiterung von `LibraryStore`) | Kern | Stand einer Notiz lesen (`diskState`), Handschrift und Seitenbeschreibung nur über den bekannten Stand schreiben (`saveDrawing(_:replacing:…)`, `savePage(_:replacing:…)`), Seite oder Notiz zurückschreiben |
| `ConflictMerge.pages(base:local:remote:)` | Kern | Seitenbeschreibung aus drei Ständen zusammenführen |
| `ConflictResolver.resolveCopies(of:)` | Kern | Konfliktkopien einer einzelnen Notiz auflösen |
| `DrawingMerger.merge(base:local:remote:)` | App | Zeichnung aus drei Ständen zusammenführen |
| `NoteWatcher` | App | Beobachtet den Notizordner (`NSFilePresenter`) und meldet gebündelt |
| `NoteEditorModel.syncFromStorage` | App | Abgleich: lesen, übernehmen, zusammenführen |
| `PageCanvasView.whenIdle`, `adoptExternalDrawing` | App | Fremde Striche erst in einer Schreibpause zeigen |

### Entscheidungen

- **Drei Stände statt zwei.** Das Zusammenführen von Konfliktkopien (0.1) kennt nur zwei Stände und kann deshalb nicht unterscheiden, ob ein Strich auf einem Gerät neu oder auf dem anderen radiert ist; ein radierter Strich kann wieder erscheinen. Bei geöffneter Notiz kennt das Modell zusätzlich den gemeinsamen Ausgangsstand (zuletzt gelesen oder selbst geschrieben). Damit gilt: hier radiert bleibt radiert, dort radiert verschwindet (sofern hier unverändert), neue Striche beider Seiten bleiben, ein hier verschobener oder umgefärbter Strich behält den eigenen Stand.
- **Schreiben nur über den bekannten Stand.** Vor jedem Schreiben von Handschrift oder Seitenbeschreibung prüft die Ablage im selben Zugriff, ob noch der Stand vorliegt, den das Modell kennt. Wenn nicht, wird nichts überschrieben, sondern erst zusammengeführt und das Ergebnis geschrieben. So schließt sich die Lücke zwischen „fremde Änderung trifft ein“ und „Beobachter meldet sie“.
- **Beobachter und regelmäßige Prüfung.** `NSFilePresenter` meldet Änderungen, die über die Dateikoordination laufen. Ob jeder Cloud-Anbieter das zuverlässig tut, lässt sich ohne Geräte nicht prüfen. Deshalb vergleicht das Modell zusätzlich alle drei Sekunden Änderungszeit und Größe der Dateien der Notiz (ein Verzeichnisdurchlauf ohne Lesen) und gleicht beim Aktivwerden der App ab. Gelesen wird nur, wenn sich etwas geändert hat. Der Beobachter sagt nur „es könnte sich etwas geändert haben“; was sich geändert hat, entscheidet immer der Vergleich der Inhalte – eigene Schreibvorgänge werden so als unverändert erkannt.
- **Fremde Striche erst in einer Schreibpause.** Das Ersetzen der Zeichnung einer PencilKit-Fläche bricht einen laufenden Strich ab. Die Fläche meldet deshalb, wann nicht geschrieben wird (keine Berührung, kein Werkzeug in Arbeit, 0,35 s Ruhe); erst dann wird zusammengeführt und angezeigt. Beim Blättern, Schließen und Wechsel in den Hintergrund wird in jedem Fall zusammengeführt, bevor gespeichert wird.
- **Rückgängig nach einer Übernahme.** Die Rückgängig-Folge wird nach der Übernahme fremder Striche geleert. Ihre Schritte beziehen sich auf den Stand davor und würden die fremden Striche sonst wieder entfernen.
- **Element in Arbeit.** Ein Textfeld, in dem gerade getippt wird, oder ein Element, das gerade gezogen wird, behält den eigenen Stand, wenn von außen ein anderer kommt.
- **Verschwundene Dateien sind nicht sofort „gelöscht“.** Cloud-Anbieter tauschen Dateien mitunter aus, indem sie sie kurz entfernen, und liefern die Dateien einer Notiz in beliebiger Reihenfolge. Fehlt die Beschreibung der Notiz, wird sofort nichts mehr geschrieben; als gelöscht gilt die Notiz erst, wenn sie vier Sekunden lang fehlt. Taucht sie vorher wieder auf, geht es ohne Rückfrage weiter. Für die gezeigte Seite gilt Entsprechendes: Steht sie noch in der Notiz und fehlt nur ihre Datei, bleibt sie; steht sie nicht mehr in der Notiz, ist aber noch vorhanden, bleibt sie vier Sekunden stehen und kommt dann zurück in die Notiz (so verfährt auch das Öffnen mit Seiten, die in der Seitenfolge fehlen).
- **Schließen einer gerade fehlenden Notiz.** Wird die Notiz in den vier Sekunden geschlossen und gibt es ungespeicherte Änderungen, wird sie zurückgeschrieben – nichts geht stillschweigend verloren.
- **Dateiformat unverändert.** Es kommen keine Dateien hinzu; Formatversion bleibt 1.

### Tests

- Kern (`NoteSyncTests`): Dateistände, Lesen des Notizstands, geschütztes Schreiben von Handschrift und Seitenbeschreibung, Zurückschreiben von Seite und Notiz, Zusammenführen dreier Seitenstände, Auflösen der Konfliktkopien einer Notiz.
- App (`NoteSyncModelTests`): Das zweite Gerät ist ein zweiter Zugriff auf denselben Ordner. Geprüft: Titel, Papier, neue und verschobene Seiten; fremde Striche bei eigenen ungespeicherten; Schreiben über einen fremden Stand; Warten auf die Schreibpause; Konfliktkopie bei geöffneter Notiz; Elemente beider Geräte; Papierkorb; Löschen mit „Behalten“; kurzzeitig fehlende Notiz; gelöschte Seite mit und ohne eigene Änderung; Seite, die in der Seitenfolge fehlt; fehlende Seitendatei. Dazu das Zusammenführen dreier Zeichnungsstände, der Beobachter und die Übernahme auf der Zeichenfläche.

## Entscheidungen zur Bestätigung

Lücken des Auftrags, die bei der Umsetzung entschieden wurden. Jeweils: gewählter Weg, verworfene Alternative.

| Nr. | Thema | Gewählt | Verworfen |
|---|---|---|---|
| 1 | 2.1 Erkennen fremder Änderungen | Beobachter (`NSFilePresenter`) **und** Prüfung alle 3 s **und** Abgleich beim Aktivwerden | Nur der Beobachter – ob jeder Anbieter Änderungen darüber meldet, ist ohne Geräte nicht prüfbar |
| 2 | 2.1 Zeitpunkt der Anzeige fremder Striche | In der nächsten Schreibpause (0,35 s ohne Eingabe) | Sofort – bricht den Strich ab, der gerade geschrieben wird |
| 3 | 2.1 Rückgängig nach Übernahme fremder Striche | Rückgängig-Folge wird geleert | Folge behalten – „Rückgängig“ entfernte dann auch fremde Striche |
| 4 | 2.1 Notiz woanders gelöscht | Rückfrage „Behalten“ / „Notiz schließen“; bis zur Antwort wird nichts geschrieben | Notiz ohne Rückfrage schließen (Änderungen gingen verloren) oder ohne Rückfrage zurückschreiben (das Löschen des anderen Geräts wäre wirkungslos) |
| 5 | 2.1 Notiz woanders im Papierkorb | Hinweis mit „Wiederherstellen“ / „Notiz schließen“; die Notiz bleibt bis dahin offen und speichert weiter | Editor sofort schließen |
| 6 | 2.1 Gezeigte Seite woanders gelöscht, hier geändert | Seite bleibt und wird zurückgeschrieben, mit Hinweis | Seite verwerfen – eigene Änderungen gingen verloren |
| 7 | 2.1 Wartezeit, bevor Fehlendes als gelöscht gilt | 4 Sekunden | Sofort – ein Anbieter, der Dateien beim Austausch kurz entfernt, löste falsche Meldungen aus |
