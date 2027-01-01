# Schreibwerk – Dateiformat

Stand: Formatversion 1, Schreibwerk 0.7. Dieses Dokument beschreibt jede Datei, die Schreibwerk in den gewählten Ordner (die „Ablage“) schreibt. Maßgeblich für Zweifelsfälle ist der Quelltext unter `Pakete/SchreibwerkKern/Sources/SchreibwerkKern/`; die Typen sind je Abschnitt genannt.

## 1. Grundsätze

- **Offen:** Beschreibungen sind JSON, Texte sind UTF-8, Bilder sind JPEG (Schreibwerk wandelt jedes hinzugefügte Bild um), PDF-Dateien bleiben unverändert. Nur die Handschrift liegt im Format von Apples PencilKit (`PKDrawing.dataRepresentation()`).
- **Eine Datei je kleinster Einheit**, damit zwei Geräte selten dieselbe Datei ändern.
- **Kennungen statt Titel:** Ordner und Dateien heißen nach UUIDs in Großbuchstaben. Ein Umbenennen in der App verschiebt nichts.
- **Papierkorb** ist ein Zeitpunkt in der Beschreibung (`trashedAt`), kein Verschieben.
- **Abgeleitete Dateien** (Vorschaubild, erkannter Text, Lage der Wörter, Lesarten, `kachel.json`) dürfen fehlen; die App erzeugt sie neu.
- **Außerhalb der Ablage** merkt sich jedes Gerät: Stiftleiste, zuletzt gezeigte Seite, Vermerke entfernter Striche, zurückgehaltene Striche. Diese Daten sind kein Teil des Formats.

### Schreibweise der JSON-Dateien

| Angabe | Form |
|---|---|
| Kodierung | UTF-8, Schlüssel alphabetisch sortiert. Beschreibungen sind eingerückt; die abgeleiteten Dateien `rahmen.json`, `lesarten.json`, `.rahmen` und `.lesarten` und die Zeilen des Protokolls stehen in einer Zeile |
| Zeitpunkt | Text nach ISO 8601 in UTC mit ganzen Sekunden, z. B. `"2026-12-29T14:05:00Z"`; nur das Protokoll schreibt Millisekunden |
| Kalendertag | Text `JJJJ-MM-TT`, ohne Zeitzone |
| Kennung | Text, UUID in Großbuchstaben |
| Farbe | Text `#RRGGBB` |
| Maß | Zahl in Punkt (1/72 Zoll), Ursprung oben links |
| Rahmen | Objekt `{"x", "y", "width", "height"}` |
| Vektor | Objekt `{"x", "y"}` |

„Pflicht“ heißt in den Tabellen: Fehlt das Feld oder passt es nicht, gilt die Datei als nicht lesbar. Bei allen übrigen Feldern steht der Wert, der ohne Angabe gilt.

**Kennung und Dateiname:** Nennt `id` etwas anderes als der Dateiname, wird die Datei übergangen – bei Form, Notizzettel, Knoten, Element einer Fläche und Übungsstand. Beim Auftrag gilt der Dateiname. Bei `notiz.json`, `flaeche.json`, `dokument.json`, `seite.json` und `Ordner/` wird nicht verglichen; dort entscheidet der Name des Ordners oder der Datei.

## 2. Übersicht

```
<Ablage>/schreibwerk.json                              Kennzeichnung der Ablage
<Ablage>/Ordner/<UUID>.json                            Ordner der Bibliothek

<Ablage>/Notizen/<UUID>/notiz.json                     Notizbuch oder lose Notiz
<Ablage>/Notizen/<UUID>/einband.jpg                    Einbandbild (seit 0.4)
<Ablage>/Notizen/<UUID>/Anhaenge/<Name>                Bilder und PDF-Dateien
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/seite.json       Seite
                                     /zeichnung.data   Handschrift
                                     /vorschau.jpg     Vorschaubild
                                     /text.txt         erkannter Text
                                     /rahmen.json      Lage der erkannten Wörter (seit 0.2)
                                     /lesarten.json    weitere Lesarten (seit 0.6)
                                     /Auftraege/<UUID>.json   Auftrag (seit 0.2)
                                     /Formen/<UUID>.json      Form (seit 0.6)
                                     /Zettel/<UUID>.*         Notizzettel (seit 0.6)

<Ablage>/Flaechen/<UUID>/flaeche.json                  Whiteboard oder Mindmap (seit 0.3)
<Ablage>/Flaechen/<UUID>/vorschau.jpg                  Vorschaubild
<Ablage>/Flaechen/<UUID>/Anhaenge/<Name>               Bilder
<Ablage>/Flaechen/<UUID>/Kacheln/<x>_<y>/              Handschrift in Kacheln
<Ablage>/Flaechen/<UUID>/Elemente/<UUID>.json          Textfeld oder Bild
<Ablage>/Flaechen/<UUID>/Formen/<UUID>.json            Form (seit 0.6)
<Ablage>/Flaechen/<UUID>/Knoten/<UUID>.*               Knoten der Mindmap (seit 0.3)

<Ablage>/Dokumente/<UUID>/                             PDF-Dokument (seit 0.6)
<Ablage>/Zeichnen/<Kennung>.json                       Übungsstand (seit 0.3)
<Ablage>/Protokoll/                                    Abgleichprotokoll und Proben (seit 0.4)
```

## 3. Ablage und Ordner

### `schreibwerk.json` (`StorageMarker`)

| Feld | Typ | Bedeutung |
|---|---|---|
| `formatVersion` | Ganzzahl, Pflicht | Version des Dateiformats der Ablage; derzeit `1` |
| `createdAt` | Zeitpunkt, Pflicht | Anlage der Ablage |

An dieser Datei erkennt Schreibwerk eine Ablage. Einen gewählten Ordner ohne sie richtet die App als Ablage ein: Sie legt die Datei und die Ordner `Notizen/`, `Ordner/`, `Flaechen/` und `Dokumente/` an. Nennt die Datei eine höhere Version, als die App kennt, öffnet die App die Ablage nicht und sagt es.

### `Ordner/<UUID>.json` (`LibraryFolder`)

| Feld | Typ | Bedeutung |
|---|---|---|
| `formatVersion` | Ganzzahl, Pflicht | `1` |
| `id` | Kennung, Pflicht | gleich dem Dateinamen |
| `name` | Text, Pflicht | Name |
| `colorHex` | Farbe, Pflicht | Kennfarbe |
| `createdAt`, `modifiedAt` | Zeitpunkt, Pflicht | Anlage, letzte Änderung |

## 4. Beschreibung eines Dokuments (`NoteMetadata`)

`notiz.json`, `flaeche.json` und `dokument.json` haben dieselben Felder.

| Feld | Typ | Bedeutung |
|---|---|---|
| `formatVersion` | Ganzzahl, Pflicht | `1` |
| `id` | Kennung, Pflicht | gleich dem Ordnernamen |
| `kind` | Text, Pflicht | Art, siehe unten |
| `title` | Text, Pflicht | Titel |
| `coverColorHex` | Farbe, Pflicht | Einbandfarbe |
| `folderID` | Kennung; fehlt = ohne Ordner | Ordner der Bibliothek |
| `createdAt`, `modifiedAt` | Zeitpunkt, Pflicht | Anlage, letzte Änderung |
| `trashedAt` | Zeitpunkt; fehlt = nicht im Papierkorb | in den Papierkorb gelegt |
| `pageIDs` | Liste von Kennungen, Pflicht | Seiten in ihrer Reihenfolge; bei Flächen und PDF-Dokumenten leer |
| `defaultPaper` | Papier, Pflicht | Papier neuer Seiten; bei einer Fläche gibt `style` den Hintergrund an |
| `occupied` | Rahmen; fehlt bei Notizen und leeren Flächen | belegter Bereich einer Fläche |

| `kind` | Datei | Bedeutung |
|---|---|---|
| `notebook`, `looseNote` | `Notizen/…/notiz.json` | Notizbuch, lose Notiz |
| `whiteboard`, `mindmap` | `Flaechen/…/flaeche.json` | Whiteboard, Mindmap |
| `pdf` | `Dokumente/…/dokument.json` | PDF-Dokument |

Jede Art darf nur in ihrem Ordner stehen. Ältere Versionen könnten eine Beschreibung mit einer Art, die sie nicht kennen, nicht lesen; deshalb liegt jede neue Art in einem eigenen Ordner, den sie übergehen.

**Papier** (`PaperSettings`): `{"style", "format"}`. `style` ist `blank`, `lined`, `squared` oder `dotted`; `format` ist `a4Portrait` (595 × 842), `a4Landscape` (842 × 595), `a5Portrait` (420 × 595), `letterPortrait` (612 × 792) oder `square` (700 × 700).

**Seitenfolge:** Eine genannte Seite, deren Ordner noch fehlt, wird übergangen, aber nicht aus der Liste genommen; der Abgleich kann noch laufen. Ein Seitenordner mit `seite.json`, den die Liste nicht nennt, kommt beim Lesen ans Ende.

## 5. Notizbuch und lose Notiz

### `seite.json` (`PageMetadata`)

| Feld | Typ | Bedeutung |
|---|---|---|
| `formatVersion` | Ganzzahl, Pflicht | `1` |
| `id` | Kennung, Pflicht | gleich dem Ordnernamen |
| `paper` | Papier, Pflicht | Lineatur und Format |
| `size` | Objekt `{"width", "height"}`, Pflicht | Größe; bei PDF-Seiten die der Vorlage |
| `background` | Objekt `{"attachment", "pageIndex"}`; fehlt = keiner | PDF-Seite als Hintergrund, `pageIndex` ab 0 |
| `elements` | Liste, Pflicht | Textfelder und Bilder, unten zuerst |
| `createdAt`, `modifiedAt` | Zeitpunkt, Pflicht | Anlage, letzte Änderung |

**Element** (`PageElement`): `id` (Kennung), `kind` (`text` oder `image`) und `frame` (Rahmen) sind Pflicht. Ein Textfeld hat dazu `text`, `fontSize` (Vorgabe 16) und `colorHex` (Vorgabe `#1C2438`), ein Bild `attachment`. Formen stehen nie hier, weil eine ältere Version die Seite sonst nicht lesen könnte; sie haben eigene Dateien. Gelesen würde ein Element der Art `shape` mit dem Feld `shape` (den Feldern einer Form); geschrieben wird es nie.

### `Anhaenge/<Name>` (`AttachmentName`)

Bilder und PDF-Dateien, auf die `attachment` verweist. Der Name ist ein einfacher Dateiname: nicht leer, ohne Schrägstrich, ohne Nullzeichen, ohne Punkt am Anfang. Schreibwerk erzeugt `<UUID>.<Endung>`; die Endung hat höchstens acht Zeichen aus den Buchstaben a bis z und Ziffern, in Kleinbuchstaben – taugt sie nicht, heißt die Datei nur `<UUID>`. Bilder tragen immer `.jpg`. Ein Verweis, der kein einfacher Dateiname ist, wird nie zu einem Pfad. Anhänge, auf die keine Seite mehr verweist, entfernt die App – aber nur, wenn alle Seiten lesbar sind; bei einer Fläche ebenso nur, wenn alle Dateien in `Elemente/` lesbar sind (seit 0.7).

### `zeichnung.data`

Handschrift als `PKDrawing`, in Seitenkoordinaten. Keine Datei heißt: keine Handschrift. Eine Datei, die sich nicht lesen lässt, gilt nie als leer: Die App zeigt es an, schreibt sie nicht und entfernt sie nicht.

### `vorschau.jpg`, `text.txt`, `rahmen.json`, `lesarten.json`

Abgeleitet. `text.txt` enthält den wahrscheinlichsten Text, eine erkannte Zeile je Zeile, dazu den Text einer PDF-Seite im Hintergrund; eine leere Datei heißt „erkannt, kein Text“.

`rahmen.json` (`RecognizedLayout`, seit 0.2) hält die Lage der Wörter fest: `drawingSize` (Größe von `zeichnung.data` in Byte), `drawingDigest` (Prüfwert, FNV-1a mit 64 Bit als 16 Hexadezimalziffern) und `lines`, eine Liste aus `{"source", "words"}`. `source` ist `ink` oder `pdf`, ein Wort ist `{"text", "frame"}`; eine unbekannte Quelle bleibt erhalten und gilt als Handschrift. Ohne Handschrift ist `drawingSize` 0 und `drawingDigest` leer. Passt der Prüfwert nicht zur Handschrift, gilt die Datei als veraltet.

`lesarten.json` (`RecognizedReadings`, seit 0.6) nennt weitere Lesarten für die Suche: `engine` (`{"name", "version"}`), `drawingDigest`, `textDigest` (Prüfwert von `text.txt`) und `readings`, eine Liste aus `{"word", "others", "frame"}`. Die Datei entsteht nur, wenn aus den Strichen erkannt wurde (`name` ist dann `striche`); fehlt sie, stammt der Text aus der Erkennung im Bild (`bild`). Ein Name, den diese Version nicht kennt, gilt als besser als beide: Ihr Ergebnis wird nicht überschrieben.

### `Auftraege/<UUID>.json` (`Assignment`, seit 0.2)

| Feld | Typ | Bedeutung |
|---|---|---|
| `formatVersion` | Ganzzahl; ohne Angabe 1 | `1` |
| `id` | Kennung, Pflicht | gleich dem Dateinamen; bei Abweichung gilt der Dateiname |
| `kind` | Text, Pflicht | `own` (Auftrag) oder `delegation` |
| `y` | Zahl, Pflicht | Höhe des Zeichens auf der Seite |
| `createdAt` | Zeitpunkt, Pflicht | Erfassung |
| `dueDay` | Kalendertag; fehlt = kein Datum | Datum |
| `note` | Text; ohne Angabe leer | Notiz |
| `recipient` | Text; ohne Angabe leer | Empfänger einer Delegation |
| `completedAt` | Zeitpunkt; fehlt = offen | erledigt |
| `completionNote` | Text; ohne Angabe leer | Erledigungsvermerk |
| `modifiedAt` | Zeitpunkt; ohne Angabe `createdAt` | letzte Änderung |
| `weekPlan` | Objekt; fehlt = nichts geplant (seit 0.7) | geplante Wochentage |

`weekPlan` (`WeekPlan`) ordnet Wochentagen eine Priorität zu, z. B. `{"monday": 1, "thursday": 3}`. Zulässig sind die Schlüssel `monday` bis `sunday` und die Werte `1`, `2`, `3`; ein Tag ohne Eintrag fehlt. Andere Schlüssel und Werte bleiben beim Schreiben erhalten und werden nicht angezeigt; ein unbekannter Wert unter einem bekannten Tag weicht, sobald der Tag in der App gesetzt wird. Ist `weekPlan` kein Objekt, ist der Auftrag nicht lesbar. Gezeigt wird der Plan nur bei `kind` = `own`. Ein Datum oder eine Kalenderwoche ist nicht gemeint.

### `Formen/<UUID>.json` (`ShapeFile`, seit 0.6)

| Feld | Typ | Bedeutung |
|---|---|---|
| `formatVersion` | Ganzzahl | `1` |
| `id` | Kennung, Pflicht | gleich dem Dateinamen |
| `outline` | Text, Pflicht | `rectangle` oder `ellipse` |
| `frame` | Rahmen, Pflicht | Lage und Größe |
| `fillHex` | Farbe; fehlt = keine Füllung | Farbe der Füllung |
| `fillOpacity` | Zahl 0 bis 1; ohne Angabe 0.25 | Deckkraft der Füllung |
| `lineHex` | Farbe; fehlt = keine Linie | Farbe der Linie |
| `lineWidth` | Zahl; ohne Angabe 3 | Linienstärke |
| `createdAt` | Zeitpunkt, Pflicht | Einfügen; die neuere Form liegt oben |
| `modifiedAt` | Zeitpunkt; ohne Angabe `createdAt` | letzte Änderung |

Fehlen `fillHex` und `lineHex`, bekommt die Form eine Linie in der Standardfarbe.

### `Zettel/<UUID>.*` (`StickyNote`, seit 0.6)

`<UUID>.json` beschreibt den Notizzettel: `formatVersion`, `id` (Pflicht), `frame` (Rahmen auf der Seite, Pflicht), `color` (`yellow`, `pink`, `blue`, `green`, `orange`; ohne Angabe `yellow`; eine unbekannte Farbe bleibt erhalten und erscheint gelb), `createdAt` (Pflicht; der neuere Zettel liegt oben), `modifiedAt` (ohne Angabe `createdAt`). Daneben liegen, soweit vorhanden: `<UUID>.data` (Handschrift in Koordinaten des Zettels), `<UUID>.txt`, `<UUID>.rahmen` und `<UUID>.lesarten` – mit demselben Inhalt wie die Dateien der Seite.

## 6. Whiteboard und Mindmap

Koordinaten zählen vom Anfang der Fläche; negative Werte liegen links und oberhalb davon.

### `Kacheln/<x>_<y>/`

Eine Kachel ist 1024 × 1024 Punkt groß; der Ordner heißt nach Spalte und Zeile, z. B. `-1_0`; zulässig sind −64 bis 63. Ein Strich gehört ganz zu der Kachel, in der sein erster Punkt liegt, und wird nicht zerschnitten.

| Datei | Inhalt |
|---|---|
| `zeichnung.data` | Striche der Kachel in Flächenkoordinaten |
| `kachel.json` (`TileSummary`) | `bounds` (Rahmen aller Striche, kann über die Kachel hinausreichen), `strokeCount` (Anzahl); abgeleitet, ohne `formatVersion` |
| `text.txt`, `rahmen.json`, `lesarten.json` | wie bei der Seite |

### `Elemente/<UUID>.json` (`BoardElement`)

Die Felder eines Elements der Seite (Abschnitt 5) und `modifiedAt` (Zeitpunkt, Pflicht) nebeneinander in einem Objekt, ohne `formatVersion`. Das zuletzt geänderte Element liegt oben. `Formen/` und `Anhaenge/` haben dieselbe Form wie bei der Notiz.

### `Knoten/<UUID>.*` (`MindNode`)

| Feld in `<UUID>.json` | Typ | Bedeutung |
|---|---|---|
| `formatVersion` | Ganzzahl; ohne Angabe 1 | `1` |
| `id` | Kennung, Pflicht | gleich dem Dateinamen |
| `parentID` | Kennung; fehlt beim Thema | Elternknoten. Thema ist der Knoten ohne Elternknoten; beim Anlegen trägt es die Kennung der Mindmap, in einer kopierten Mindmap die des Originals |
| `order` | Zahl; ohne Angabe 0 | Reihenfolge unter den Geschwistern |
| `position` | Vektor; fehlt = selbsttätige Anordnung | Versatz zum Mittelpunkt des Elternknotens; beim Thema die Lage auf der Fläche |
| `text` | Text; ohne Angabe leer | Text |
| `colorHex` | Farbe; fehlt = Farbe des Astes | eigene Farbe |
| `isCollapsed` | Wahrheitswert; ohne Angabe `false` | Ast eingeklappt |
| `inkSize` | Vektor (Breite, Höhe); fehlt = keine Handschrift | Größe der Handschrift |
| `modifiedAt` | Zeitpunkt, Pflicht | letzte Änderung |

Daneben liegen, soweit vorhanden: `<UUID>.data` (Handschrift), `<UUID>.txt` (erkannter Text), `<UUID>.lesarten` (seit 0.6) und `<UUID>.jpg` (Bild des Knotens, seit 0.4).

## 7. PDF-Dokument (seit 0.6)

`Dokumente/<UUID>/` enthält `dokument.json` (Abschnitt 4, Art `pdf`), `datei.pdf` und `vorschau.jpg`. `datei.pdf` wird nach dem Hinzufügen nie geändert.

## 8. Zeichnen lernen (`SketchPractice`, seit 0.3)

`Zeichnen/<Kennung>.json` hält den Übungsstand einer Vorlage: `formatVersion` (ohne Angabe 1), `templateID` (Text, Pflicht, gleich dem Dateinamen; 1 bis 40 Zeichen aus a bis z und Ziffern, sonst wird die Datei übergangen), `sessions` (Liste von Zeitpunkten, aufsteigend, jeder einmal; ohne Angabe leer) und `clearedAt` (Zeitpunkt des letzten Zurücksetzens; frühere Einträge zählen nicht). Die Vorlagen selbst liegen nicht in der Ablage.

## 9. Protokoll (seit 0.4)

`Protokoll/<Gerätekennung>/<JJJJ-MM-TT>.log` entsteht nur, wenn das Abgleichprotokoll eingeschaltet ist. Der Tag im Dateinamen ist der Tag in UTC. Die erste Zeile ist ein JSON-Objekt mit `id`, `model`, `system`, `version` und `build`, jede weitere ein Vorgang als JSON-Objekt mit den Feldern `zeit`, `art`, `pfad`, `stufe`, `vorher`, `nachher`, `dauer_ms`, `ergebnis`, `angabe` und `werte`, soweit zutreffend. Es enthält Dateinamen, keine Inhalte. Jedes Gerät schreibt nur in seinen Ordner und räumt nach 14 Tagen auf. `Protokoll/Proben/` gehört zur Abgleichprüfung. Beides ist kein Teil der Bibliothek und darf gelöscht werden.

## 10. Unbekanntes und ältere Versionen

- **Formatversion:** Eine Datei mit höherer `formatVersion` wird nicht verarbeitet und nicht überschrieben – das gilt für `schreibwerk.json`, `Ordner/`, `notiz.json`, `flaeche.json`, `dokument.json`, `seite.json` und Aufträge. **Nicht geprüft** wird die Version bei Knoten und Übungsstand (sie werden gelesen und mit ihrem Wert zurückgeschrieben), bei Form und Notizzettel (sie werden gelesen und mit `1` zurückgeschrieben) und beim Auflösen einer Konfliktkopie (Abschnitt 11). `Elemente/` und `kachel.json` tragen keine Version. Eine künftige Formatversion dieser Dateien braucht deshalb einen neuen Dateinamen oder Ordner. Neues kommt nach Möglichkeit als zusätzliche Datei oder als zusätzliches Feld hinzu; die Formatversion bleibt dann 1.
- **Unbekannte Dateien und Ordner** werden übergangen und bleiben liegen. Wird eine Seite oder ein Dokument gelöscht, verschwindet der Ordner im Ganzen; von einem Knoten und einem Notizzettel werden nur die oben genannten Dateien entfernt. **Ausnahme:** Eine Datei, deren Name wie die Konfliktkopie einer bekannten Datei aussieht (Abschnitt 11), wird als solche behandelt. Neue Dateien neben bekannten dürfen deshalb nicht deren Stamm und Endung tragen – `text.en.txt` gälte als Kopie von `text.txt` und würde entfernt.
- **Unbekannte Felder** behalten beim Schreiben: Auftrag, Form, Notizzettel, Knoten, Übungsstand. In `schreibwerk.json`, `notiz.json`, `flaeche.json`, `dokument.json`, `seite.json`, `Ordner/` und `Elemente/` gehen sie beim nächsten Schreiben verloren. Ein neues Feld dort braucht deshalb eine eigene Datei oder eine neue Formatversion.
- **Unbekannte Werte** in `kind`, `style`, `format` und `outline` machen die Datei für diese Version nicht lesbar; sie bleibt unberührt. Liegt allerdings eine lesbare Konfliktkopie daneben, tritt diese an ihre Stelle.

| Seit | Neu | Verhalten älterer Versionen |
|---|---|---|
| 0.2 | `rahmen.json`, `Auftraege/` | – |
| 0.3 | `Flaechen/`, `Zeichnen/` | 0.2 übergeht beide Ordner |
| 0.4 | `einband.jpg`, Bild des Knotens, `Protokoll/` | werden übergangen |
| 0.6 | `lesarten.json`, `Formen/`, `Zettel/`, `Dokumente/` | werden übergangen; Formen und Zettel erscheinen dort nicht |
| 0.7 | Feld `weekPlan` am Auftrag | bleibt beim Schreiben erhalten, wird nicht gezeigt |

Die Gegenprobe `Werkzeuge/Pruefung/altversion_pruefen.sh` belegt das mit dem Kern der früheren Marken; sie läuft in jedem Prüflauf.

## 11. Konflikte

Legt ein Cloud-Anbieter eine zweite Fassung einer Datei daneben (`notiz (Konflikt).json`, `seite 2.json`), erkennt Schreibwerk sie am Namen: derselbe Stamm, dieselbe Endung, dazwischen ein Zusatz nach Leerzeichen, `-`, `_`, `(` oder `.`. Sie wird beim Lesen aufgelöst und danach entfernt:

1. Je Beschreibung gilt der Stand mit dem jüngeren `modifiedAt`. Seiten und Elemente, die nur der ältere nennt, kommen dazu – Seiten nur, wenn es sie noch gibt. Lässt sich die eigentliche Datei nicht lesen oder fehlt sie, tritt die lesbare Kopie an ihre Stelle. Die Formatversion wird dabei nicht geprüft.
2. Handschrift wird strichweise zusammengeführt. Striche, die auf diesem Gerät entfernt wurden, kommen nicht zurück.
3. Beim Übungsstand werden die Einträge beider Fassungen vereinigt; es gilt das spätere `clearedAt`. Beim Bild eines Knotens gilt die zuletzt geänderte Datei.
4. Abgeleitete Dateien (auch `kachel.json`) und Kopien von `datei.pdf` und `vorschau.jpg` werden verworfen; Abgeleitetes entsteht neu.

Was sich nicht auflösen lässt, bleibt liegen.

**Löschung auf einem anderen Gerät:** Sie ist keine Sache der Konfliktkopien. Vergleicht die App ein offenes Dokument mit der Ablage, gilt eine Löschung, außer das Gelöschte wurde danach hier geändert (`DeletionRule`); verglichen wird in ganzen Sekunden, bei Gleichstand bleibt es erhalten.
