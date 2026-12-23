# Schreibwerk v0.6 – Entwicklungsdokumentation

Stand: 22.12.2026. Version 0.6 „Befunde und Wünsche aus dem Gebrauch von 0.5“ entsteht in Zwischenschritten nach `Documentation/Schreibwerk_v0.6_Auftrag.md`; jeder Schritt wird auf iPad- und iPhone-Simulator geprüft und markiert. Es gibt keinen Testbuild zwischendurch; der Test auf echten Geräten folgt mit der Abnahme von 0.6.

Das Dokument endet mit den Entscheidungen, die der Auftrag offenließ, den bekannten Grenzen und der Prüfliste für echte Geräte.

## Zwischenschritte

| Marke | Inhalt | Stand |
|---|---|---|
| `v0.5.2` | Fehler: Fortsetzen an derselben Stelle, geordneter Wechsel in den Hintergrund, „Bildschirm anlassen“ (SW-56); eingefügte Symbole sind zu sehen (SW-63) | fertig |

## Schritt 0.5.2 – Fehler (SW-56, SW-63)

### Fortsetzen an derselben Stelle (SW-56)

**Befund.** Geht das iPad beim Schreiben in den Ruhezustand, ist Schreibwerk nach dem Entsperren häufig nicht mehr im Vordergrund; beim erneuten Start erscheint die Bibliothek.

**Ursache, soweit belegbar.** Das geöffnete Dokument stand nur im Speicher; endet der Prozess, war es weg. Das ist behoben. **Warum** das System den Prozess beendet, ist weiter nicht belegt:

| Spur | Ergebnis |
|---|---|
| Wechsel in den Hintergrund | Das Sichern lief ohne Hintergrundaufgabe des Systems; Bibliothek, Texterkennung und Vorschaubilder griffen im Hintergrund weiter koordiniert auf Dateien zu. Hält das System eine App in einem solchen Zugriff an, beendet es sie. Das passt zum Befund, ist aber ohne Bericht vom Gerät eine Vermutung. Der Weg ist geschlossen (siehe unten). |
| Absturzberichte auf dem Mac | Im Organizer-Ordner von Xcode liegen keine Berichte vom Gerät; vorhanden sind nur drei Abstürze der Version 0.2 im Simulator vom 15.12.2026, ohne Bezug. |
| Speicherverbrauch | wächst nicht: 50 beschriebene Seiten viermal durchgeblättert 146, 116, 146, 146 MB; Lupe viermal je 20-mal umgeschaltet 117 bis 118 MB; Whiteboard viermal je viermal geöffnet 89 bis 90 MB (iPhone-Simulator, `MemoryTests`). PDF-Seiten sind ein eigener Fall und Teil von Schritt 0.5.7. |

Bleibt der Befund nach der Abnahme, nennt die Aufzeichnung der Beendigungsgründe (Schritt 0.5.5) die Ursache.

**Geordneter Wechsel in den Hintergrund** (`BackgroundKeeper`, `StorageGate`, `ActiveCoordinations`):

1. Beim Wechsel beginnt sofort eine Hintergrundaufgabe des Systems. Die geöffnete Ansicht hat angemeldet, was zu sichern ist; Arbeiten beim Schließen eines Dokuments laufen ebenfalls in einer solchen Aufgabe.
2. Ist gesichert, schließt das Tor vor der Ablage: Kein Zugriff beginnt mehr – gleich, ob Abgleich, Bibliothek, Texterkennung, Vorschaubilder oder Übungsstand, denn alle gehen über `LibraryService`. Für den Ordner eigener Vorlagen gibt es ein eigenes Tor. Wer im Hintergrund zugreifen will, wartet und läuft nach der Rückkehr weiter.
3. Erst wenn kein koordinierter Zugriff mehr offen ist, endet die Aufgabe.
4. Läuft die Frist des Systems vorher ab, werden wartende Zugriffe abgebrochen. Sie enden mit „noch nicht geladen“; das ist der vorhandene Weg für einen erneuten Versuch, nichts geht verloren.

**Wiederherstellen.** Das Gerät merkt in seinen Einstellungen das geöffnete Dokument mit seiner Art, Ausschnitt und Zoom des Blatts, die Lage der Lupe und den Bereich der Bibliothek (`ResumePoint` im Kern, `ResumeStore`). Seite und Auftragsliste merkte schon `PageMemory`, den Ausschnitt einer Fläche `BoardCamera` – der wird jetzt laufend geschrieben, nicht erst beim Schließen. Geschrieben wird beim Öffnen und Schließen sofort, beim Rollen und Zoomen alle halbe Sekunde und beim Wechsel in den Hintergrund.

- Der Ausschnitt wird gesetzt, während sich Stiftleiste und Lupenleiste noch einrichten; bis zur ersten Berührung, höchstens 1,5 Sekunden, wird er bei jeder Änderung der Leisten neu gesetzt. Bei anderer Breite (Hoch- statt Querformat) ist dieselbe Breite der Seite zu sehen.
- Fehlt das Dokument im vollständigen Stand der Bibliothek oder liegt es im Papierkorb, erscheint die Bibliothek ohne Meldung. Ist der Stand unvollständig, öffnet sich das Dokument mit „Wird geladen …“; stellt sich dann heraus, dass es fehlt, schließt es sich ohne Meldung.
- Auf dem iPhone verwarf die Seitenleiste beim Start den gewählten Bereich, weil das System sie unter der Notizliste mit aufbaut; das hätte das wieder geöffnete Dokument geschlossen. Sie tut es jetzt erst, wenn der Nutzer zu ihr zurückkehrt.

**Bildschirm anlassen** (`ScreenAwake`): „Aus“, „5 Minuten“, „10 Minuten“, je Gerät, ab Werk aus. Jede Eingabe zählt – Finger, Stift, Tastatur. Beim Schließen des Dokuments und im Hintergrund gilt immer das System.

### Eingefügtes Symbol ist nicht zu sehen (SW-63)

**Ursache, mit einem Test belegt.** `SketchInk.stroke` gab den Strichpunkten die Breite des Werkzeugs in voller Deckkraft – derselbe Fehler wie SW-48 und SW-49. Gemalte Menge des Symbols „Haus“ in Bildpunkten, vor der Behebung:

| Stift | geringste Stärke: Symbol / echter Strich | größte Stärke: Symbol / echter Strich |
|---|---|---|
| Füller | **0** / 3.342 | 36.181 / 26.131 |
| Fineliner | **0** / 2.566 | 10.243 / 20.381 |
| Kugelschreiber | **0** / 5.553 | 81.181 / 10.242 |
| Bleistift | 9.396 / 2.862 | 54.641 / 13.791 |
| Buntstift | 31.555 / 21.053 | 105.318 / 72.824 |
| Aquarell | 38.392 / 10.586 | 167.639 / 64.241 |
| Textmarker | 13.674 / 8.943 | 87.880 / 67.448 |
| Kalligrafiefeder | 13.045 / 12.734 | 73.073 / 73.187 |

Drei Stiftarten waren in geringer Stärke unsichtbar, die übrigen bis zu achtfach zu dick.

**Behebung.** Symbole bekommen Größe und Deckkraft aus `InkGauge`, wie die Formen. Geprüft sind alle Stellen, an denen Schreibwerk Striche baut: `ShapeHold` und `ShapeAssist` (seit 0.5.1 richtig), `SketchInk.stroke` (behoben), `SketchInk.fitted` (übernimmt gezeichnete Striche unverändert), `DemoHand` (Vorführinhalte, eigene Messwerte, nur Debug). Die Regel steht in `CLAUDE.md`, Abschnitt 5. Früher unsichtbar abgelegte Symbole und Formen bleiben, wie sie sind.

### Dateiformat

Unverändert; Schritt 0.5.2 legt nichts Neues in die Ablage.

### Tests

- Kern: `ResumePointTests`, `CancelTests` (Abbrechen wartender Zugriffe beim Lesen, Schreiben und Kopieren).
- App: `ResumeTests` (Merker, Ziel beim Start, fehlende Dokumente, Ausschnitt, Lupe, Hintergrund, Ablauf der Frist, „Bildschirm anlassen“), `MemoryTests`, `SymbolInkTests` (alle Stiftarten in geringster und größter Stärke gegen den echten Strich); die falsche Erwartung in `SketchTests` ist berichtigt.
- Oberfläche: `testResumeNotebook`, `testResumeBoard` (Whiteboard und Mindmap), `testResumeWithLock`, `testBackgroundAndReturn`, `testKeepScreenOn`, `testSymbolInkOnSheet`, `testSymbolInkOnBoard`.

## Entscheidungen zur Bestätigung

Die Entscheidungen Nr. 17 bis 23 aus Abschnitt 11 des Auftrags gehören mit dazu.

### Schritt 0.5.2

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 1 | Im Hintergrund beginnt gar kein Zugriff auf die Ablage mehr; wer einen will, wartet bis zur Rückkehr | nur das Sichern schützen | jeder koordinierte Zugriff kann die App beim Anhalten beenden, nicht nur das Schreiben |
| 2 | Abgebrochene Zugriffe gelten als „noch nicht geladen“ | eigener Fehler mit Meldung | dafür gibt es einen geprüften Weg mit erneutem Versuch |
| 3 | Ausschnitt bei anderer Breite: dieselbe Breite der Seite | derselbe Zoomwert | nach dem Drehen wäre sonst ein anderer Teil der Seite zu sehen |
| 4 | Gemerkter Bereich der Bibliothek auch auf dem iPhone; die App beginnt dort in der Notizliste des Bereichs | Beginn in der Seitenleiste | „im zuletzt gewählten Bereich“ |
| 5 | „Bildschirm anlassen“ gilt nur bei offenem Dokument, nicht beim Üben | auch beim Üben | der Auftrag nennt Dokumente; eine Übung lässt sich jederzeit neu beginnen |
