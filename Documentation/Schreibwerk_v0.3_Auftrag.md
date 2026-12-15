# Schreibwerk v0.3 – Auftrag

Dieses Dokument ist der vollständige Auftrag für Version 0.3. Es fasst die Befunde aus dem Test von 0.2 und die drei neuen Bereiche Whiteboard, Mindmap und Zeichnen lernen zusammen. Für die Umsetzung ist es die einzige Quelle; das Backlog wird erst nach Fertigstellung nachgezogen. Die Kennungen in Klammern (`SW-…`) verweisen auf das Backlog und dienen nur der späteren Zuordnung.

Es gelten alle Regeln aus `CLAUDE.md` (Entscheidungsregel, Dokumentation, Tests, Texte, Versionen). Rechner- und kontobezogene Angaben stehen in `CLAUDE.local.md`.

## 1. Arbeitsweise für 0.3

- **Ein Durchgang ohne Rückfragen.** Abgenommen wird erst das Gesamtergebnis. Entscheidungen nach der Entscheidungsregel treffen und in der Entwicklungsdokumentation begründen.
- **Zwischenschritte in dieser Reihenfolge:** `0.2.1` Prüfung der Testabdeckung (Abschnitt 2) → `0.2.2` Fehler (3.1 bis 3.3) → `0.2.3` kleine Erweiterungen (3.4 bis 3.9) → `0.2.4` Whiteboard (4) → `0.2.5` Mindmap (5) → `0.2.6` Zeichnen lernen (6) → `0.3` Abschluss. Weitere Unterteilung ist erlaubt, die Reihenfolge der Bereiche bleibt.
- **Testdurchgang nach jedem Zwischenschritt:** voller Lauf mit Oberflächentests auf dem iPad- und dem iPhone-Simulator, Abdeckungsprüfung in der verschärften Form aus Abschnitt 2, Dokumentations- und Textprüfung, Archivieren (Release) ohne Warnung. Erst danach Commit und annotierte Marke. Ein Schritt ohne grünen Durchgang wird nicht markiert.
- **Jede Marke ist ein abnahmefähiger Stand.** Auf `main` liegt nie ein halber Bereich: Ein begonnener Bereich, der nicht fertig wird, bleibt auf einem eigenen Zweig. Wird 0.3 nicht in einem Zug fertig, ist die letzte Marke der Stand für die Abnahme; die Entwicklungsdokumentation nennt dann am Anfang, was fertig ist und was fehlt.
- **Vorab:** Im Arbeitsverzeichnis liegen uncommittete Änderungen an `CLAUDE.md` und am Gesamtkonzept (Stand nach dem Test von 0.2). Sie werden zusammen mit der Anpassung aus Abschnitt 7 als erster Commit übernommen.
- **Ende:** Version `0.3` mit `Documentation/Schreibwerk_v0.3_Entwicklungsdokumentation.md` (alle Zwischenschritte zusammengefasst), fortgeschriebenem Gesamtkonzept, fortgeschriebener `CLAUDE.md` und erhöhter Build-Nummer. Das Hochladen nach TestFlight übernimmt Kim.
- **Dateiformat:** Neues wird als zusätzliche Dateien und Ordner neben den vorhandenen abgelegt; vorhandene Dateien behalten Aufbau und Bedeutung. Für die neuen Dokumentarten ist per Test zu belegen, wie Version 0.2 eine Ablage mit Whiteboard oder Mindmap behandelt. Übergeht 0.2 sie, ohne etwas zu beschädigen, bleibt die Formatversion 1. Andernfalls steigt sie auf 2, ältere Ablagen bleiben lesbar, und 0.2 weist die Ablage mit der vorhandenen Meldung „neueres Format“ ab. In keinem Fall darf eine ältere App Daten beschädigen.
- **Lücken im Auftrag:** nach der Entscheidungsregel entscheiden, nicht nachfragen. Jede solche Entscheidung kommt in die Entwicklungsdokumentation unter „Entscheidungen zur Bestätigung“, mit gewähltem Weg und verworfener Alternative. Die 67 Entscheidungen aus 0.2 gelten als bestätigt, soweit dieser Auftrag nichts anderes sagt.
- **Übergabe:** Die Entwicklungsdokumentation endet mit einer Prüfliste für echte Geräte – alles, was der Simulator nicht belegen kann, je Punkt mit dem erwarteten Verhalten.
- **Abgleich zwischen Geräten wird nicht angefasst.** Die Übernahme fremder Änderungen funktioniert auf echten Geräten nicht (SW-8); Analyse und Behebung sind für 0.4 eingeplant. In 0.3 bleiben `NoteWatcher`, `NoteSync`, `syncFromStorage` und der Leseweg in `FileAccess` unverändert. Die neuen Dokumentarten nutzen den vorhandenen Mechanismus, soweit er sich ohne Umbau anwenden lässt; mehr nicht.

## 2. Schritt 0.2.1 – Testabdeckung prüfen und vervollständigen

Befund vor 0.3: `Werkzeuge/Pruefung/abdeckung.py` prüft nur den Gesamtwert der Zeilenabdeckung. Dateien unter 90 % werden gelistet, lassen die Prüfung aber nicht scheitern. Ob jede Funktion aufgerufen wird, wertet nichts aus. Ob jeder Dialog geöffnet und bedient wird, weist nichts nach: 21 Dialogstellen in 8 Dateien stehen 11 Oberflächentests gegenüber.

### 2.1 Zeilen und Funktionen

- `abdeckung.py` scheitert künftig auch, wenn **eine einzelne Datei** unter der Schwelle liegt und wenn **eine Funktion keinen Aufruf** hat (der Bericht von `xccov` enthält die Aufrufzahl je Funktion).
- Ausnahmen stehen einzeln mit Begründung in einer Datei unter `Werkzeuge/Pruefung/` (z. B. Code, den nur echte Geräte erreichen). Die Liste ist kurz zu halten; eine Ausnahme ohne Begründung lässt die Prüfung scheitern.
- Die Auswertung gilt für beide Simulatoren. Was nur auf einem Gerät läuft (Lupenleiste, Stifteingabe), wird über beide Läufe zusammen bewertet.
- Lücken im Bestand von 0.2 werden geschlossen, bevor Neues entsteht.

### 2.2 Dialogfunktionen

- **Dialogverzeichnis:** eine maschinenlesbare Liste aller Dialoge der App – Blätter, Hinweise, Rückfragen, Popover, Kontextmenüs, Menüs, Datei- und Bildauswahl, die runde Stiftpalette, die Fenster der Aufträge. Je Eintrag: Ort im Quelltext, Auslöser, alle Bedienelemente mit ihrer Wirkung und der Test, der sie belegt.
- **Werkzeug** `Werkzeuge/Pruefung/dialoge_pruefen.py`: findet die Dialogstellen im Quelltext, vergleicht sie mit dem Verzeichnis und scheitert bei einem Dialog ohne Eintrag, einem Bedienelement ohne Test und einem Eintrag ohne Gegenstück im Quelltext.
- **Was als belegt gilt:** Jeder Dialog wird in einem Oberflächentest geöffnet, jedes Bedienelement mindestens einmal bedient und seine Wirkung geprüft – auch „Abbrechen“ und das Schließen ohne Eingabe. Systemdialoge, die sich im Simulator nicht bedienen lassen, stehen als Ausnahme mit Begründung im Verzeichnis und in der Prüfliste für echte Geräte.
- Beide Prüfungen gehören ab diesem Schritt zu jedem Testdurchgang und werden in `CLAUDE.md`, Abschnitt 5, beschrieben.

## 3. Befunde aus dem Test von 0.2

Zu jedem Fehler entsteht zuerst ein Test, der ihn zeigt.

### 3.1 Falsche Anzeige beim Löschen einer Seite (SW-24)

Langer Druck auf eine Seite in der Seitenübersicht und „Löschen“: Hervorgehoben wird die gerade gezeigte Seite, und die Rückfrage zeigt auf sie, auch wenn eine andere Seite gelöscht wird. Gelöscht wird die richtige.

- Hervorhebung und Rückfrage beziehen sich auf die Seite, die gelöscht wird; die Rückfrage nennt deren Seitennummer.
- Dasselbe für die übrigen Einträge des Kontextmenüs prüfen (Duplizieren, Verschieben, Neue Seite dahinter).

### 3.2 Miniatur zeigt andere Lineatur als das Blatt (SW-26)

In der Seitenübersicht erscheint ein anderer Hintergrund (Punkte, Linien, Karos) als auf dem Blatt gewählt.

- Ursache finden: Miniatur und Blatt müssen dieselbe Quelle für das Papier verwenden, auch nach einem Wechsel des Papiers und bei Seiten mit eigenem Papier.
- Vorhandene Vorschaubilder mit falscher Lineatur werden neu gezeichnet.

### 3.3 iPhone: beschriebene Seite erscheint leer (SW-27)

Auf dem iPhone zeigt die Seitenübersicht das dritte Blatt ohne Inhalt, obwohl es beschrieben ist; auf dem iPad nicht.

- Ursache finden (Vorschaubild fehlt, ist veraltet oder wird auf dem iPhone nicht erzeugt). Das iPhone erzeugt fehlende und veraltete Vorschaubilder selbst und verlässt sich nicht auf das iPad.
- Der Test deckt mindestens drei Seiten ab, darunter eine, deren Vorschaubild fehlt.

### 3.4 Runde Stiftpalette: neues Erscheinungsbild (SW-19)

Die Schnellauswahl der Stifte (`PenRing`) wirkt nicht zeitgemäß.

- Gewünscht: schwebend, mit Schatten, modern. Die bisherige Anordnung bleibt, soweit sie in das neue Bild passt; die Anordnung des Vorbilds wird nicht übernommen.
- Liegt unter `Documentation/Intern/` ein Beispielbild mit `SW-19` im Namen, dient es als Anhalt für die Anmutung, nicht als Vorlage zum Nachbauen.
- Flächen, Schatten und Bewegung kommen aus `WerkDesign`; fehlende Bausteine werden dort ergänzt. Hell und dunkel prüfen.
- Bedienung, Größe der Tippflächen und Bedienungshilfen bleiben mindestens so gut wie bisher; die Einträge „Auftrag“ und „Delegation“ bleiben.

### 3.5 Auftragsliste als erste Seite des Notizbuchs (SW-20)

Die Liste der Aufträge soll im Notizbuch kein Fenster sein, sondern vorn im Buch stehen.

- **Nur in Notizbüchern.** Vor der ersten Seite steht eine erzeugte Seite „Aufträge“. Lose Notizen bekommen sie nicht.
- **Erzeugt, nicht gespeichert:** Die Seite entsteht aus der vorhandenen Listenabfrage im Kern. Sie ist keine Seite der Ablage, lässt sich nicht beschreiben, verschieben, duplizieren oder löschen und zählt nicht mit – die Seiten behalten ihre Nummern.
- **Anmutung einer handgeschriebenen Liste:** auf dem Papier des Notizbuchs, Zeilen auf der Lineatur, Schrift mit handschriftlichem Charakter, die Zeichen wie auf den Seiten (rotes „A“ im Kreis, blaues „A“ im Quadrat, grüner Haken). Hell und dunkel wie das Blatt.
- **Inhalt:** Abschnitte „Aufträge“ und „Delegationen“; je Zeile Zeichen, Datum, Seitennummer, Notiz bzw. Empfänger. Offene zuerst nach Datum, ohne Datum in Seitenfolge; Erledigte darunter, blasser, mit Vermerk. Überfällige wie bisher rot. Reicht eine Seite nicht, folgen weitere Listenseiten.
- **Bedienung per Tipp:** Tipp auf die Zeile öffnet die Seite und hebt das Zeichen hervor; Tipp auf das Zeichen öffnet das Fenster des Auftrags. Ohne Aufträge steht ein kurzer Hinweis, wie man einen erfasst.
- **Seitennavigation:** In der Leiste am unteren Rand zwei Knöpfe – zur ersten Seite (der Auftragsliste) und zur letzten Seite. In der Seitenübersicht steht die Auftragsliste als erste Miniatur, erkennbar gekennzeichnet und ohne Kontextmenü.
- **Die bisherige Liste bleibt** (Filter, Gruppierung, Aufruf aus der Bibliothek und über den Knopf im Editor).
- **Export:** Die Auftragsliste erscheint im PDF als erstes Blatt, abschaltbar beim Export.
- iPad und iPhone.

### 3.6 Lupe in der Stiftleiste (SW-21)

- Der Knopf der Lupenleiste wandert aus der oberen Leiste in die Stiftleiste (nur iPad).
- Solange die Lupe eingeschaltet ist, ist der Knopf hervorgehoben.
- In schmaler Darstellung bleibt die Lupe erreichbar: in der Stiftleiste, wenn sie dort Platz hat, sonst wie bisher im Menü „Mehr“.
- Das Zeichen der Lupe muss sich vom Zeichen der Suche (3.8) klar unterscheiden.

### 3.7 Farben für Textfelder (SW-22)

- Textfelder nutzen denselben Farbspeicher wie die Stifte: Ein langer Druck auf eine Farbe wählt eine andere, die Palette gilt gemeinsam für Stifte und Text (je Gerät).
- Gespeicherte Farben vorhandener Textfelder bleiben erhalten, auch wenn sie nicht in der Palette stehen.
- iPad und iPhone.

### 3.8 Suche in der geöffneten Notiz (SW-23)

- Suchknopf in der oberen Leiste des Editors, auf dem iPhone bei Platzmangel im Menü „Mehr“.
- Gesucht wird nur in dieser Notiz, mit denselben Regeln wie in der Bibliothek: Handschrift, Textfelder, PDF-Text, Aufträge.
- Treffer werden mit der vorhandenen Leiste gezeigt (Pfeile, Zähler, im Kreis) und über alle Seiten hinweg markiert; der Wechsel blättert zur Seite des Treffers.
- Die Suche lässt sich schließen; danach sind die Markierungen weg.

### 3.9 Zuletzt gezeigte Seite wieder öffnen (SW-25)

- Beim Öffnen eines Notizbuchs erscheint die Seite, die auf diesem Gerät zuletzt gezeigt wurde. Gemerkt wird je Gerät in den Einstellungen des Geräts, nicht in der Ablage.
- Gibt es die Seite nicht mehr, erscheint die nächstgelegene; ohne gemerkte Seite die letzte.
- Ein Aufruf mit Ziel geht vor: Suchtreffer, Eintrag der Auftragsliste.
- Einträge gelöschter Notizen werden aufgeräumt.

## 4. Schritt 0.2.4 – Whiteboard (SW-12)

Neue Dokumentart für Skizzen, Besprechungen und freies Denken: eine Fläche ohne Seitengrenzen.

**Dokumentart**

- In der Bibliothek neben Notizbuch und loser Notiz anzulegen, mit eigener Karte und eigenem Zeichen. Titel, Farbe, Ordner, Duplizieren, Papierkorb, Suche und Sortierung wie bei den anderen Arten.
- Hintergrund wählbar: blank, Punkte, Karos – durchgehend über die ganze Fläche, hell wie das Blatt.

**Fläche**

- Wächst in alle Richtungen. Ausgangspunkt ist die Mitte; wer an den Rand des Belegten schreibt oder schiebt, bekommt weitere Fläche, ohne etwas tun zu müssen.
- Verschieben mit zwei Fingern, Zoomen mit Spreizen; Zoom von der Gesamtansicht bis zur Detailansicht. Knöpfe „Alles zeigen“ (belegter Bereich passt in den Bildschirm) und „Zum Anfang“.
- Eine kleine Übersicht zeigt den belegten Bereich und den sichtbaren Ausschnitt; Tippen oder Ziehen darin versetzt den Ausschnitt. Sie lässt sich ausblenden.

**Werkzeuge**

- Alle Stifte, Radierer, Lasso, Lineal, Formenerkennung, Rückgängig und Wiederherstellen wie auf dem Blatt; dieselbe Stiftleiste und dieselbe runde Stiftpalette.
- Textfelder und Bilder wie auf dem Blatt, an beliebiger Stelle.
- Nicht auf dem Whiteboard: Lupenleiste, Aufträge, PDF-Seiten, Seitenübersicht.

**Ablage**

- Die Fläche ist in Kacheln fester Größe geteilt; **eine Zeichnungsdatei je Kachel**, damit zwei Geräte selten dieselbe Datei ändern und große Flächen nicht als Ganzes geladen werden. Ein Strich wird an der Kachelgrenze nicht zerschnitten; er gehört zu genau einer Kachel. Die Regel dafür liegt im Kern und ist getestet, auch für Verschieben und Radieren über Grenzen hinweg.
- Textfelder und Bilder: eine Datei je Element. Beschreibung der Fläche (Hintergrund, belegter Bereich) in einer eigenen Datei.
- Geladen und gezeichnet wird, was im Ausschnitt und knapp daneben liegt. Eine Fläche mit sehr vielen Strichen muss beim Öffnen, Verschieben und Zoomen flüssig bleiben; ein Test mit einer großen erzeugten Fläche belegt Ladezeit und Speicher.
- Konfliktkopien werden wie bei Seiten zusammengeführt (Zeichnung strichweise, Elemente je Element).

**Suche, Vorschau, Export**

- Handschrift wird je Kachel erkannt; ein Treffer öffnet das Whiteboard an der Fundstelle und markiert sie.
- Vorschaubild für die Bibliothek: der belegte Bereich.
- Export als PDF: der belegte Bereich mit Rand auf einem Blatt in passender Größe. Ein leeres Whiteboard meldet verständlich, dass es nichts zu exportieren gibt.

**iPhone**

- Ansehen, verschieben, zoomen; Textfelder und Bilder anlegen und bearbeiten. Keine Stifteingabe.

**Annahme**

- Kern testgetrieben, ohne Oberfläche: Kachelrechnung, Zuordnung der Striche, belegter Bereich, Ausschnitt und Übersicht, Dateien der Ablage, Zusammenführen.
- Oberflächentests: anlegen, schreiben, über den Rand hinaus weiterschreiben, „Alles zeigen“, Textfeld setzen, exportieren, schließen und wieder öffnen (Inhalt und Lage unverändert).
- Prüfung gegen 0.2 nach Abschnitt 1 (Dateiformat).

## 5. Schritt 0.2.5 – Mindmap (SW-13)

Neue Dokumentart, die Gedanken als Baum ordnet. Sie nutzt die Fläche des Whiteboards (Verschieben, Zoomen, Übersicht, Export), bringt aber eigene Bausteine mit.

**Dokumentart**

- In der Bibliothek anzulegen wie das Whiteboard. Beim Anlegen entsteht das Thema in der Mitte mit dem Titel der Mindmap.

**Knoten und Verbindungen**

- Ein Thema in der Mitte, darunter Zweige beliebiger Tiefe. Jeder Knoten trägt **Text oder Handschrift**: Text über die Tastatur; Handschrift, indem man mit dem Stift in den Knoten schreibt. Der Knoten wächst mit seinem Inhalt.
- Verbindungen sind geschwungene Linien vom Elternknoten zum Kind. Sie folgen jeder Bewegung von selbst; von Hand gezogen werden sie nicht.
- Hauptzweige bekommen Farben aus `WerkDesign`; Unterzweige erben sie. Die Farbe eines Zweigs lässt sich ändern.

**Bedienung**

- Tipp wählt einen Knoten. Am gewählten Knoten: Unterpunkt anlegen, Nachbarpunkt anlegen, bearbeiten, Farbe, ein- und ausklappen, löschen. Mit Tastatur: Tabulator legt einen Unterpunkt an, Eingabe einen Nachbarpunkt.
- Ziehen verschiebt einen Knoten samt seinem Zweig. Ziehen auf einen anderen Knoten hängt ihn dort an; das Ziel ist während des Ziehens hervorgehoben. Ein Knoten kann nicht unter seinen eigenen Zweig gehängt werden.
- Neue Knoten ordnen sich von selbst an (beidseits des Themas ausgewogen, ohne Überdeckung). Von Hand gesetzte Lagen bleiben; „Neu anordnen“ ordnet die ganze Mindmap oder einen Zweig.
- Eingeklappte Zweige zeigen die Zahl der verborgenen Knoten.
- Löschen eines Knotens mit Unterpunkten fragt nach. Rückgängig und Wiederherstellen für alle Änderungen.
- Freies Schreiben und Zeichnen neben den Knoten ist möglich; Knoten liegen über der Handschrift.

**Ablage**

- Eine Datei je Knoten (Elternknoten, Reihenfolge, Lage, Text, Farbe, eingeklappt, Änderungszeit); Handschrift eines Knotens als eigene Zeichnungsdatei. Unbekannte Felder bleiben beim Schreiben erhalten.
- Zusammenführen je Knoten nach jüngerem Stand. Ein Knoten, dessen Elternknoten fehlt, wird an das Thema gehängt und nicht verworfen; ein Kreis in den Verweisen wird beim Lesen aufgelöst. Beides ist getestet.

**Suche, Vorschau, Export**

- Die Suche findet Text und erkannte Handschrift der Knoten; ein Treffer öffnet die Mindmap am Knoten.
- Vorschaubild und PDF wie beim Whiteboard. Zusätzlich: die Mindmap als gegliederten Text kopieren (eingerückt nach Ebene).

**iPhone**

- Voll nutzbar mit Textknoten: anlegen, bearbeiten, verschieben, umhängen, ein- und ausklappen. Handschrift wird gezeigt, nicht geschrieben.

**Annahme**

- Kern testgetrieben: Baum (anlegen, umhängen, löschen, Reihenfolge), Anordnung ohne Überdeckung, Verlauf der Verbindungen, gegliederter Text, Zusammenführen, beschädigte Verweise.
- Oberflächentests: anlegen, Unter- und Nachbarpunkt, Text eingeben, verschieben, umhängen, einklappen, löschen mit Rückfrage, neu anordnen, exportieren.

## 6. Schritt 0.2.6 – Zeichnen lernen (SW-15)

Visualisieren lernen wie mit einem Bildwörterbuch: einfache Symbole, Figuren, Rahmen und Pfeile zum Nachzeichnen und Üben.

**Vorlagen**

- **Ausschließlich eigene Vorlagen**, für dieses Projekt neu gezeichnet und mit dem Quelltext unter MIT-Lizenz. Keine Übernahme aus fremden Sammlungen, Büchern oder Apps, auch nicht in abgewandelter Form; die Bildsprache geschützter Vorbilder wird nicht nachgeahmt. Die Formen entstehen aus Grundformen (Kreis, Rechteck, Dreieck, Linie, Bogen).
- Jede Vorlage ist eine Folge von Strichen in fester Reihenfolge, als Daten in den Ressourcen der App (Name deutsch und englisch, Gruppe, Striche, kurzer Hinweis je Schritt). Ein Werkzeug prüft die Daten (vollständig, in den Grenzen des Zeichenfelds, beide Sprachen).
- Gruppen: Grundformen, Rahmen und Sprechblasen, Pfeile und Verbinder, Figuren, Gegenstände und Symbole, Hervorhebungen. Mindestens 60 Vorlagen, mindestens 8 je Gruppe.
- Zur Durchsicht entsteht ein Übersichtsbogen aller Vorlagen als Bild unter `Documentation/Intern/`. Die Güte der Zeichnungen ist Teil der Prüfliste für echte Geräte.

**Bereich in der App**

- Eigener Eintrag „Zeichnen lernen“ in der Seitenleiste der Bibliothek: Gruppen, darin die Vorlagen als Raster mit Namen; Suche nach Namen.
- Je Vorlage ist zu sehen, ob und wie oft sie geübt wurde.

**Üben**

- **Schritt für Schritt:** Die Vorlage baut sich Strich für Strich auf; vor und zurück, von selbst ablaufen lassen, mit dem Hinweis zum Schritt.
- **Durchpausen:** Die Vorlage liegt blass im Zeichenfeld; der nächste Strich ist hervorgehoben, darüber wird gezeichnet.
- **Frei üben:** leeres Feld neben der Vorlage.
- Leeren und wiederholen jederzeit. Es wird nicht bewertet; „Geübt“ setzt der Nutzer selbst.
- Der Übungsstand liegt in der Ablage, eine Datei je Vorlage, und gilt damit auf allen Geräten. Übungszeichnungen werden nicht aufbewahrt; „In eine Notiz übernehmen“ legt die Zeichnung als lose Notiz ab.

**Symbole als Bausteine**

- In Notizen, auf dem Whiteboard und in der Mindmap lässt sich eine Vorlage über „Einfügen“ als Symbol setzen. Sie kommt als echte Striche in der gewählten Stiftfarbe und -stärke und lässt sich danach wie Handschrift bearbeiten (Lasso, Farbe, Größe, Radierer).
- Das Einfügen ist ein Schritt der Rückgängig-Folge.

**iPhone**

- Stöbern, Schritt für Schritt ansehen, mit dem Finger üben; Symbole einfügen.

**Annahme**

- Kern testgetrieben: Lesen und Prüfen der Vorlagen, Umrechnung in Striche für jede Größe, Übungsstand, Zusammenführen des Übungsstands.
- Oberflächentests: Gruppe öffnen, Vorlage öffnen, Schritte vor und zurück, durchpausen, als geübt markieren, Symbol in eine Notiz einfügen.

## 7. Dokumente fortschreiben

- `CLAUDE.md` und Gesamtkonzept: Die Behebung von SW-8 ist für 0.4 eingeplant, nicht für 0.3. Entwicklungsstand, Architektur, Ordner der App, Dateiformat, tragende Entscheidungen und „Wo was steht“ an 0.3 anpassen; Verweis auf diesen Auftrag statt auf den Auftrag 0.2.
- Gesamtkonzept, Abschnitt 2.3: 0.3 wie umgesetzt; 0.4 mit Abgleich zwischen Geräten (SW-8); das Zeichenblatt mit Ebenen steht unter „später“.
- Bekannte Grenzen: Der Abgleich auf echten Geräten ist weiter nicht funktionsfähig und gilt auch für die neuen Dokumentarten als ungeprüft.

## 8. Ausdrücklich nicht in 0.3

- Analyse und Behebung des Abgleichs zwischen Geräten (SW-8, Version 0.4)
- Zeichenblatt mit Ebenen
- Lupenleiste und Aufträge auf Whiteboard und Mindmap
- Wochentagszuordnung der Aufträge, Tagesseiten, Monats- und Wochenansicht, Ziele
- Webseite, Datenschutzerklärung, App-Store-Eintrag
