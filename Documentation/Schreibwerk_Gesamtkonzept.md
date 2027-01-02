# Schreibwerk – Gesamtkonzept

Stand: Version 0.7.1 (02.01.2027). Dieses Dokument beschreibt Ziel, Umfang, Architektur und Grundsatzentscheidungen. Es wird mit jeder Version fortgeschrieben; was sich je Version geändert hat, steht in der jeweiligen Entwicklungsdokumentation.

## 1. Ziel

Schreibwerk ist eine Notiz-App für das iPad mit Apple Pencil, nutzbar auch auf dem iPhone. Sie bietet Notizbücher und lose Notizen mit Handschrift, Text, Bildern und PDF-Seiten, dazu Whiteboards, Mindmaps, PDF-Dokumente zum Ansehen und einen Bereich zum Zeichnenlernen, geordnet in einer Bibliothek mit Ordnern. Die Daten gehören dem Nutzer: Sie liegen in einem offenen Format in einem Ordner seiner Wahl.

Leitlinien für jede Entscheidung, in dieser Reihenfolge: Stabilität, Funktionalität, Bedienbarkeit. Komfort und Unterstützung des Nutzers gehen vor; ein Weg wird nicht gewählt, nur weil er einfacher umzusetzen ist.

## 2. Umfang

### 2.1 Version 0.1 – Notizen und Bibliothek

- Bibliothek: Notizbücher mit Einband, lose Notizen, Ordner, Papierkorb mit Wiederherstellen
- Seiten: Lineatur blanko, liniert, kariert, gepunktet; mehrere Formate; Papier je Seite wählbar
- Stifte: Füller, Fineliner, Kugelschreiber, Bleistift, Buntstift, Aquarell, Textmarker, Kalligrafiefeder – jeweils mit Farbe und Stärke; eigene Stiftleiste mit Lieblingsstiften; Farbspeicher
- Radierer, Lasso, Lineal, Formenerkennung (Linie, Kreis, Rechteck, Dreieck, Pfeil)
- Textfelder und Bilder auf der Seite
- PDF als Seiten einfügen, darauf schreiben und markieren
- Handschriftsuche über die Texterkennung auf dem Gerät
- Export als PDF
- iPhone: alles außer Stifteingabe – Bibliothek verwalten, suchen, Seiten ansehen, Text, Bilder und PDFs ergänzen, exportieren
- Sprachen: Deutsch und Englisch

### 2.2 Version 0.2 – Testbefunde und Erweiterungen

- Geöffnete Notiz übernimmt Änderungen anderer Geräte: Titel, Papier und Seitenfolge sofort, Handschrift strichweise, Textfelder und Bilder je Element; Rückfragen, wenn die Notiz woanders gelöscht oder in den Papierkorb gelegt wurde
- Suchtreffer werden auf der Seite hervorgehoben, mit Leiste zum Weiterblättern von Fundstelle zu Fundstelle
- Seitenübersicht im Notizbuch: Leiste am Rand (iPad im Querformat) oder Raster; Seiten verschieben, einfügen, duplizieren, löschen
- Auftragsliste: Aufträge und Delegationen als Zeichen am Seitenrand, erfasst über die Stiftpalette, mit Datum, Notiz, Empfänger und Erledigungsvermerk; je Notiz Listen der Aufträge und Delegationen
- Lupenleiste (iPad): Schreibstreifen am unteren Rand, der einen Rahmen des Blatts vergrößert zeigt und beim Schreiben von selbst weiterrückt
- Optionale Sperre mit Face ID, Touch ID oder Gerätecode
- Hinweis zum Cloud-Anbieter bei der Ordnerwahl; Kontakt, Webseite und Copyright in „Über Schreibwerk“; neues App-Symbol

### 2.3 Version 0.3 – Testbefunde, Whiteboard, Mindmap und Zeichnen lernen

- Prüfung verschärft: Abdeckung je Datei und je Funktion, Verzeichnis aller Dialoge mit Oberflächentest je Bedienelement
- Fehler aus dem Test von 0.2 behoben: Seite löschen in der Seitenübersicht, Papier der Miniaturen, Vorschaubilder entstehen auf jedem Gerät selbst
- Kleine Erweiterungen: runde Stiftpalette in neuer Gestalt, Auftragsliste als erste Seite des Notizbuchs (auf Wunsch im PDF), Lupe in der Stiftleiste, Farbspeicher auch für Textfelder, Suche in der geöffneten Notiz mit Zähler, zuletzt gezeigte Seite je Notiz
- Whiteboard: Fläche ohne Seitengrenzen mit allen Stiften, Textfeldern und Bildern; verschieben, zoomen, kleine Übersicht, Hintergrund blank, Punkte oder Karos; Suche, Vorschaubild, Export des belegten Bereichs als PDF
- Mindmap: Knoten mit Text oder Handschrift, selbsttätig angeordnet und geschwungen verbunden; Unter- und Nachbarpunkte, Farben, Umhängen, Ein- und Ausklappen, freies Schreiben daneben; Suche und Export wie beim Whiteboard
- Zeichnen lernen: 94 eigene Vorlagen in sechs Gruppen zum Nachzeichnen – Schritt für Schritt, Durchpausen, Frei üben; Übungsstand je Vorlage; dieselben Vorlagen als Symbole zum Einfügen in Notizen, Whiteboards und Mindmaps
- iPhone: Whiteboards ansehen und mit Textfeldern und Bildern ergänzen, Mindmaps mit Textknoten vollständig bedienen, Zeichnen lernen mit dem Finger

### 2.4 Version 0.4 – Abgleich zwischen Geräten, Testbefunde und Wünsche aus dem Test von 0.3

- Abgleich zwischen Geräten: neuer Leseweg der Ablage (Ordner werden vor dem Lesen aufgefrischt; „vorhanden“, „fehlt“ und „noch nicht geladen“ werden unterschieden), „Wird geladen …“ statt leerer Inhalte, kein Schreiben auf einen unvollständigen Stand; Bibliothek, Whiteboard und Mindmap gleichen laufend ab wie die geöffnete Notiz
- Abgleichprotokoll in der Ablage und Abgleichprüfung in den Einstellungen, als Werkzeug für die Fehlersuche hinter einem Cloud-Anbieter
- Fehler aus dem Test von 0.3 behoben: leere Miniatur in der Seitenübersicht, Blatt unter der Stiftleiste
- Stiftleiste in neuer Reihenfolge (Lupe vor dem Radierer, Lineal vor der Schnellauswahl), bei Platzmangel von rechts ins Menü „Mehr“; Stifte durch Halten und Verschieben umordnen
- Eigene Auswahl von Handschrift mit Rahmen und Griffen: verschieben, Größe ändern, duplizieren, kopieren, ausschneiden, einfügen, löschen; ein Symbol erscheint an der getippten Stelle
- Bild auf dem Einband des Notizbuchs; erkannten Text ansehen und kopieren; kleine Übersicht als Miniatur des Inhalts; Zeichen der Aufträge in gemalter Form; Bild im Knoten der Mindmap
- Zeichnen lernen: eigene Vorlagen aus einem frei gewählten Ordner (Unterordner als Rubriken, Bilder als Vorlagen) zum Durchpausen und freien Üben

### 2.5 Version 0.5 – Befunde und Wünsche aus dem Test von 0.4

- „Rückgängig“ macht wirklich rückgängig: Fehler im Schreibstreifen der Lupenleiste behoben; was auf einem Gerät entfernt wurde, kommt durch kein Zusammenführen zurück
- Einbandbild eingepasst statt beschnitten; die freie Fläche zeigt die Einbandfarbe
- Lose Notiz einem Notizbuch hinzufügen: durch Ziehen auf das Notizbuch oder über das Kontextmenü; alle Seiten kommen ans Ende, die Notiz geht in den Papierkorb, der Hinweis bietet „Rückgängig“
- Formenerkennung verständlicher: Die Form entsteht beim Ruhen des Stifts noch vor dem Abheben, leuchtet kurz auf und folgt dem Stift; ein einmaliger Hinweis erklärt die Bedienung
- Lupenfenster mit dem Finger im Inneren verschieben
- Nachtrag 0.5.1: Die Form hat Stärke und Deckkraft echter Striche des Stifts; Rechtecke mit runden Ecken bleiben Rechtecke; schräg gezeichnete Rechtecke und Ellipsen behalten ihre Lage
- Zeichnen lernen: eigene Stiftleiste beim Üben, getrennt von der der Notizen – Stifte, Farben, Radierer, Lineal, runde Stiftpalette, Rückgängig und Wiederholen

### 2.6 Version 0.6 – Befunde und Wünsche aus dem Gebrauch von 0.5

- Fortsetzen an derselben Stelle: dasselbe Dokument mit Seite, Zoom und Ausschnitt, auch nach dem Beenden durch das System; „Bildschirm anlassen“
- Eingefügte Symbole sind in jeder Stärke zu sehen
- Handballenschutz in drei Stufen; die Seitenleiste liegt auf dem iPad oben, fern der Hand
- Blättern mit dem Finger, Lupe durch Tippen setzen, Auftragszeichen mit dem Finger verschieben und mit dem Stift überschreiben
- Seite eines Notizbuchs als eigene Notiz; Verschieben oder Kopieren in beiden Richtungen; Auftragsliste nur, wenn es Aufträge gibt
- Weniger Energie: seltener abfragen, Hintergrundarbeiten nur in Schreibpausen
- Handschrifterkennung aus den Strichen ab iOS und iPadOS 27
- Große PDF-Dateien als eigene Dokumente ansehen und durchsuchen
- Formen mit Füllung (Rechteck, Ellipse) auf Blatt und Whiteboard
- Notizzettel mit eigener Handschrift

### 2.7 Version 0.6.1 – Stabilität

Keine neue Funktion. Behoben sind zwei Fehler aus dem Test von 0.6 und die Befunde eines Code-Reviews:

- Zoomen mit zwei Fingern bleibt stehen; Blättern mit dem Finger setzt nicht mehr aus
- Handschrift, die ein Gerät nicht lesen kann, bleibt unverändert erhalten und wird nur gezeigt, nie überschrieben
- Namen von Anhängen werden geprüft; der Dateizugriff bleibt im Ablageordner
- Ein gescheiterter Ordnerwechsel lässt den bisherigen Ordner in Kraft; „Rückgängig“ bleibt nach einem Fehlschlag erreichbar
- Was noch nicht geladen ist, erscheint nicht mehr als leer; Gescheitertes wird gemeldet oder im Abgleichprotokoll festgehalten
- Exportierte Dateien, Zeitgeber und Zugriffe werden aufgeräumt; sehr große PDF-Seiten überfordern den Speicher nicht mehr; die Einstellungen sagen, was die Sperre nicht schützt

### 2.8 Version 0.6.2 – Version für den App Store

Keine neue Funktion, keine Fehlerbehebung, keine Änderung am Verhalten der App:

- Datenschutz-Manifeste für App und Kern, dazu eine Prüfung, die sie in jedem Prüflauf mit Quelltext und Release-Bau vergleicht
- neutrale Beschreibung des Projekts in allen Dokumenten
- neue Vorführinhalte (nur in Debug-Bauten) und Bildschirmfotos in acht Motiven
- Webseite auf dem Stand der App

### 2.9 Version 0.7 – Befunde und Wünsche aus dem Gebrauch von 0.6.1

- Fehler behoben: Herauszoomen auf dem Whiteboard, Stiftleiste mit dem Stift, runde Stiftpalette auf Notizzetteln
- Runde Stiftpalette mit Notizzettel, Rechteck, Ellipse und Radierer; sie schließt nach jeder Auswahl
- Bedienzeile und kleine Übersicht von Whiteboard und Mindmap liegen auf dem iPad oben, fern der Hand
- Andere Geräte: Geprüft wird beim Öffnen der App und eines Dokuments, nicht mehr laufend; einfache Regeln für Konflikte
- Notizbuch: mehrere Seiten auswählen und in einem Zug löschen, in ein neues Notizbuch kopieren oder verschieben; weicher Übergang beim Blättern mit dem Finger
- Auftragsliste: eine Zeile je Auftrag, das Fenster des Auftrags aus der Liste, Spalten für die Wochentage mit Priorität
- Das Dateiformat ist an einer Stelle beschrieben (`Documentation/Dateiformat.md`)

**Nachtrag 0.7.1:** Das Herauszoomen auf Whiteboard und Mindmap scheiterte am Gerät weiter. Ursache war der Handballenschutz: Weit gespreizte Finger liegen so groß auf wie eine Hand (gemessen 42 bis 73 Punkt Halbmesser, Schwelle 35). Seit 0.7.1 sind zwei Finger, die kurz nacheinander aufsetzen, eine Geste, auch wenn sie flach aufliegen; Notizblatt und Fläche lassen Rollen und Zoomen auf dieselbe Weise auf den Handballenschutz warten.

### 2.10 Spätere Versionen (eingeplant)

Stand der Planung: 02.01.2027. Die Versionen 0.6 und 0.6.1 sind auf echten Geräten getestet; offen ist nur der Akkuverbrauch im Ganztageseinsatz. Version 0.6.2 ist am 29.12.2026 zu App Store Connect hochgeladen und eingereicht; sie erscheint nach der Freigabe von selbst. Version 0.7 ist umgesetzt und im Simulator geprüft; der erste Test am Gerät zeigte, dass das Herauszoomen auf Whiteboard und Mindmap weiter scheitert. Der Nachtrag 0.7.1 behebt das und ist im Simulator geprüft; der Test auf echten Geräten steht für 0.7.1 als Ganzes aus.

| Version | Inhalt |
|---|---|
| später | „Korrigieren und merken“ für die Handschrifterkennung, Zeichenblatt mit Ebenen, Lupenleiste und Aufträge auf Whiteboard und Mindmap, Tagesseiten mit Datum und Feiertagen, Monats- und Wochenansicht, Ziele |

Das iPhone Duo wird nicht unterstützt.

Nicht mehr vorgesehen: Lernen (Lernkarten, Vokabeln, Quiz, Mitrechnen), Termine aus dem Gerätekalender, Zeichenkurs mit Lektionen, Freundebuch, Spiele, eigene Mac-Version (die iPad-App läuft auf Macs mit Apple-Chip).

Die Architektur (Abschnitt 4) ist so geschnitten, dass diese Bereiche als weitere Dokumentarten und Ansichten hinzukommen, ohne das Dateiformat zu brechen.

## 3. Rahmen

- Swift und SwiftUI; PencilKit für die Stifteingabe, PDFKit für PDF; Texterkennung mit PencilKit (Striche, ab iOS und iPadOS 27) und Vision
- iPadOS und iOS ab Version 26
- Kein eigener Server, kein Schreibwerk-Konto, keine Werbung, kein Tracking; alle Erkennung läuft auf dem Gerät
- Veröffentlichung im App Store ohne Bezahlmodell; Quelltext unter MIT-Lizenz
- Öffentliche Dokumente enthalten keine persönlichen Bezüge und keine lokalen Pfade

## 4. Architektur

### 4.1 Drei Schichten

| Schicht | Ort | Aufgabe | Abhängigkeiten |
|---|---|---|---|
| Erscheinungsbild | `Pakete/WerkDesign` | Farben, Abstände, Rundungen, Bewegungen, Bausteine der „…werk“-Apps | SwiftUI |
| Kern | `Pakete/SchreibwerkKern` | Datenmodell, Dateiformat, Ablage im Ordner, Konflikte und Abgleich, Suche mit Fundstellen, Aufträge, Geometrie (Papiermuster, Formenerkennung, Rechenwerk der Lupe), Fläche des Whiteboards (Kacheln, Ausschnitt, Übersicht, Muster), Mindmap (Baum, Anordnung, Verbindungen), Vorlagen zum Zeichnen (Katalog, Prüfung, Geometrie, Übungsstand); seit 0.6 Regelwerk der Berührungen, Fortsetzen, PDF-Dokumente, Formen, Notizzettel | Foundation, CoreGraphics |
| App | `Schreibwerk/` | Ansichten, Ansichtsmodelle, Anbindung an PencilKit, PDFKit, Vision, Fotos | Kern, Erscheinungsbild, Systemframeworks |

Der Kern kennt keine Oberfläche und keine Apple-Frameworks außer Foundation und CoreGraphics. Von der Schichtung gibt es zwei Ausnahmen: `FileTransfer` im Kern nutzt die C-Bibliothek des Systems (Darwin) zum Klonen von Dateien, und `WerkTheme` im Erscheinungsbild nutzt UIKit und AppKit für Farben, die Hell und Dunkel folgen. Dadurch ist er vollständig automatisch prüfbar und später für eine Mac-Version unverändert nutzbar. Zeichnungen behandelt der Kern als undurchsichtige Daten; nur die App weiß, dass es PencilKit-Zeichnungen sind.

### 4.2 Pakete und Xcode-Projekt

Erscheinungsbild und Kern liegen als Swift-Pakete im üblichen Aufbau unter `Pakete/` (je `Package.swift`, `Sources/`, `Tests/`) und lassen sich so von anderen Projekten einbinden. Das Xcode-Projekt von Schreibwerk baut dieselben Quellordner als eigene Framework-Ziele mit je einem Testziel. Grund: Nur so laufen alle Tests in einem Durchgang und die Abdeckung wird für App, Kern und Erscheinungsbild gemeinsam gemessen. Die Projektordner sind mit dem Dateisystem synchronisiert; neue Dateien gehören ohne Eintrag in der Projektdatei zum jeweiligen Ziel.

### 4.3 Erscheinungsbild als eigenes Paket

`WerkDesign` ist aus dem Erscheinungsbild von Mailwerk abgeleitet: getönte Fläche (hell Nebelblau, dunkel Nachtblau), Karten darauf, Akzentblau, Kreisknöpfe, feste Stufen für Abstände und Rundungen, zwölf Kennfarben. Das Paket enthält keine Texte und keine App-Logik und kann von weiteren Apps der Familie übernommen werden.

### 4.4 Daten: offenes Format im frei wählbaren Ordner

Entscheidung: Die Daten liegen als Dateien in einem Ordner, den der Nutzer wählt. Ohne Wahl ist es der Dokumentenordner der App, der in der Dateien-App sichtbar ist. Wählt der Nutzer einen Ordner bei einem Cloud-Anbieter der Dateien-App, übernimmt dieser Anbieter den Abgleich zwischen den Geräten. Den Speicherort wählt der Nutzer frei: lokal, iCloud, ein anderer Anbieter der Dateien-App oder ein eigener Server. Ein direkter Zugriff auf den vom Nutzer gewählten Anbieter ist zulässig, wenn der Abgleich es verlangt; eine dauerhafte Bindung an einen einzelnen Anbieter ist es nicht.

Folgen für das Format:

- **Eine Datei je kleinster Einheit.** Jede Notiz ist ein eigener Ordner; jede Seite hat darin eigene Dateien (Beschreibung, Zeichnung, erkannter Text, Vorschau). So ändern zwei Geräte selten dieselbe Datei.
- **Lesbar ohne Schreibwerk.** Beschreibungen sind JSON, erkannter Text ist reiner Text, Vorschauen und Anhänge sind übliche Bild- und PDF-Dateien.
- **Konflikte werden erkannt und aufgelöst.** Legt der Anbieter Konfliktkopien an, führt Schreibwerk sie zusammen: Zeichnungen strichweise, Beschreibungen nach dem jüngeren Stand; nichts geht stillschweigend verloren.
- **Versionsnummer des Formats** in jeder Beschreibung, damit spätere Versionen ältere Daten sicher lesen.

- **Neues kommt als weitere Datei hinzu.** Seit 0.2 liegen neben der Seite die Rahmen der erkannten Wörter (`rahmen.json`) und bei der Seite je Auftrag eine Datei (`Auftraege/<UUID>.json`). Die Formatversion bleibt 1: Eine ältere App übergeht diese Dateien und lässt sie unberührt.
- **Geschrieben wird nur über den bekannten Stand.** Der Editor merkt sich Änderungszeit und Größe der gelesenen Dateien; hat ein anderes Gerät inzwischen geschrieben, wird zusammengeführt statt überschrieben.
- **Neue Dokumentarten liegen in eigenen Ordnern (seit 0.3).** Whiteboards und Mindmaps stehen unter `Flaechen/<UUID>/`: die Beschreibung (`flaeche.json`), die Handschrift in Kacheln von 1024 Punkt (`Kacheln/<x>_<y>/`), Textfelder und Bilder je Element eine Datei (`Elemente/`), Anhänge, Vorschaubild; bei der Mindmap dazu je Knoten eine Datei samt Handschrift und erkanntem Text (`Knoten/`). Der Übungsstand von „Zeichnen lernen“ liegt je Vorlage als eine Datei unter `Zeichnen/`. Nichts Vorhandenes hat Aufbau oder Bedeutung geändert.
- **Ältere Versionen beschädigen nichts.** Eine Gegenprobe in jedem Prüflauf lässt den Kern der Versionen 0.2 und 0.3 eine Ablage mit allem Neuen öffnen, ändern und aufräumen: Er übergeht, was er nicht kennt, und lässt jede dieser Dateien unberührt. Die Formatversion bleibt deshalb 1.
- **Neu in 0.4, wieder nur als zusätzliche Dateien:** das Abgleichprotokoll unter `Protokoll/<Gerätekennung>/<Tag>.log` und die Proben der Abgleichprüfung unter `Protokoll/Proben/`; das Einbandbild eines Notizbuchs (`einband.jpg` im Ordner der Notiz); das Bild eines Knotens der Mindmap (`Knoten/<UUID>.jpg`).
- **Zeitpunkte stehen in ganzen Sekunden in den Dateien; die Beschreibungen führen sie auch im Speicher so (seit 0.4).** Sonst hält der Abgleich den eigenen, gerade geschriebenen Stand für den eines anderen Geräts.
- **Außerhalb der Ablage, je Gerät:** der Ordner für eigene Vorlagen von „Zeichnen lernen“ (gemerkt als Lesezeichen; Schreibwerk liest dort nur) und die Vorschaubilder dieser Vorlagen (Zwischenspeicher des Geräts). In der Ablage liegt nur der Übungsstand.

**Zusammenführen und Entferntes (seit 0.5).** Zeichnungen zweier Geräte werden strichweise zusammengeführt. Damit ein entfernter Strich dabei nicht zurückkommt, vermerkt das Gerät, was der Nutzer hier entfernt hat (`RemovalLedger`, je Dokument und Einheit; außerhalb der Ablage, Verfall nach 90 Tagen). Der Vermerk wirkt beim Zusammenführen dreier Stände, beim Auflösen einer Konfliktkopie und beim Laden; ein dort neu geschriebener Strich kommt weiter an. Version 0.5 ändert am Dateiformat nichts.

**Neu in 0.6, wieder nur als zusätzliche Dateien und Ordner:** PDF-Dokumente (`Dokumente/<UUID>/`), Formen (`Formen/<UUID>.json` bei Seite und Fläche), Notizzettel (`Zettel/<UUID>.*` bei der Seite) und weitere Lesarten der Handschrift (`lesarten.json`, beim Knoten `<UUID>.lesarten`). Neue Werte in vorhandenen Dateien kommen nicht in Frage: Eine unbekannte Dokument- oder Elementart könnte eine ältere App nicht lesen. Bei Formen, Zetteln und PDF-Dokumenten entsteht beim Kopieren und Verschieben zuerst das Neue vollständig, dann verschwindet das Alte.

**Seit 0.6.1, ohne Änderung am Format:**

- **Nicht lesbar ist nicht leer.** Abgelegte Handschrift, die ein Gerät nicht lesen kann – beschädigt, erst halb angekommen oder von einer späteren Version geschrieben –, wird nie überschrieben, entfernt oder zusammengeführt. Die Einheit (Seite, Kachel, Notizzettel, Knoten) ist auf diesem Gerät nur ansehbar; eigene Striche, die noch nicht in der Ablage stehen, hält das Gerät außerhalb der Ablage zurück und schreibt sie, sobald der Stand wieder lesbar ist.
- **Namen aus gespeichertem Text werden geprüft.** Der Name eines Anhangs ist ein einfacher Dateiname im Anhangsordner; nur dann entsteht daraus ein Pfad. Unabhängig davon führt der Dateizugriff einer Ablage nichts außerhalb ihres Ordners aus.
- **Ein Fehler ist keine leere Antwort.** Was noch nicht geladen ist, erscheint als „Wird geladen …“ oder mit dem bisherigen Stand; was der Nutzer auslöst, meldet sein Scheitern; was im Hintergrund scheitert, steht im Abgleichprotokoll.
- **Ordnerwechsel:** Der neue Ordner gilt erst, wenn alle Einträge kopiert sind; jeder Eintrag wird ganz oder gar nicht kopiert.

**Neu in 0.7:** ein zusätzliches Feld am Auftrag (`weekPlan`, geplante Wochentage mit Priorität). Ältere Versionen erhalten es beim Schreiben; die Formatversion bleibt 1.

Das Format im Einzelnen beschreibt `Documentation/Dateiformat.md`.

**Leseweg der Ablage (seit 0.4).** Ein Cloud-Anbieter der Dateien-App frischt die lokale Kopie eines Ordners nicht von selbst auf; eine App, die nur liest, sieht dann einen alten Stand. Deshalb liest Schreibwerk ausschließlich über einen Dateizugriff (`FileAccess`), der Ordner vor dem Auflisten auffrischt – mit allen Mitteln, die das System anbietet, zusammen (koordinierter Lesezugriff, angemeldeter Beobachter, ausdrückliches Anfordern, erneutes Auflösen des Lesezeichens). Aufgefrischt wird, wenn geprüft wird (siehe unten), immer mit der höchsten Stufe. Drei Zustände werden unterschieden: Ein Eintrag ist **vorhanden**, er **fehlt** – das darf nur gesagt werden, wenn der Ordner darüber aufgefrischt ist – oder er ist **noch nicht geladen**. Der dritte Zustand führt zu „Wird geladen …“ und einem erneuten Versuch, nie zu leerem Inhalt und nie zu einem Schreiben.

**Wann geprüft wird (seit 0.7).** Bearbeitet wird meist auf einem Gerät. Schreibwerk sieht deshalb nur nach, wenn es einen Anlass gibt: beim Start und bei der Rückkehr in die App, beim Öffnen eines Dokuments, in der Bibliothek dazu nach dem Schließen eines Dokuments und beim Herunterziehen. Weil ein Anbieter verzögert liefert, folgen zwei Nachschauen nach 5 und weiteren 10 Sekunden; danach liest die App nur noch, was sie zum Speichern und zum Nachladen sichtbarer Teile braucht. Beobachter und regelmäßige Abfrage gibt es nicht mehr.

**Regeln für Konflikte (seit 0.7).** Je Datei gilt die letzte Änderung; Handschrift wird strichweise zusammengeführt; eine Löschung gilt, außer das Gelöschte wurde danach geändert; Konfliktkopien des Anbieters werden beim Lesen nach denselben Regeln aufgelöst. Gemeldet wird nur, wenn das offene Dokument woanders gelöscht und hier nicht geändert wurde.

**Ein Zugang zur Ablage (seit 0.7).** Jeder Zugriff läuft über `LibraryService` und das Tor `StorageGate`, auch Übertragungen großer Dateien und das Abgleichprotokoll. Ausgenommen sind die gewählte PDF-Datei vor dem Hinzufügen und der Ordner für eigene Vorlagen; beide liegen außerhalb der Ablage. Ein Test prüft das am Quelltext.

**Abgleichprotokoll und Abgleichprüfung (seit 0.4).** Auf Wunsch hält jedes Gerät in seinem eigenen Ordner der Ablage fest, was es beim Auffrischen und Lesen gesehen und beim Übernehmen entschieden hat – Dateinamen, keine Inhalte. Die Abgleichprüfung schreibt Proben und sucht die des anderen Geräts, Stufe für Stufe und nach Wartezeiten erneut; so lässt sich hinter jedem Anbieter messen, was ankommt. Für Tests bildet ein eigenes Ziel des Kerns (`SchreibwerkKernTestSupport`) einen Anbieter nach, der Änderungen erst nach einem Auffrischen, verzögert oder als Platzhalter liefert.

### 4.5 Stifteingabe

PencilKit liefert Eingabe mit geringer Latenz, Druck und Neigung sowie die Tinten des Systems. Schreibwerk legt darüber eine eigene Stiftleiste (Lieblingsstifte, Farbspeicher) und eigene Funktionen (Formenerkennung, Papier, Seitenelemente). Die Geometrie der Formenerkennung liegt im Kern.

Aufbau des Seiteneditors:

| Baustein | Aufgabe |
|---|---|
| `NoteEditorModel` | Zustand der geöffneten Notiz: Seiten, Papier, Speichern (kurz verzögert, sofort beim Blättern und Schließen), Bilder, PDF-Seiten, Export |
| `PageCanvasView` | Zeichenfläche einer Seite: Blatt, Handschrift, Zoom, Formenerkennung, Gesten am Apple Pencil |
| `PageElementsView` | Textfelder und Bilder der Seite: wählen, verschieben, Größe ändern, tippen |
| `PageRenderer`, `PDFExporter` | Zeichnen einer Seite für Vorschau, Texterkennung und PDF-Export aus einer Quelle |
| `StrokeCancel`, `StrokeTracker` | begonnenen Strich abbrechen und Berührung verfolgen (Ruhen, Form, langer Druck) – für Blatt, Fläche, Notizzettel und Schreibstreifen an einer Stelle (seit 0.7) |
| `PageSelection`, `PageTurnTransition` | mehrere Seiten auswählen; weicher Übergang beim Blättern (seit 0.7) |
| `ToolboxStore`, `PenToolbar`, `PenRing` | Stiftleiste und runde Stiftpalette; der Zustand liegt je Gerät – getrennt für Notizen und für das Üben in „Zeichnen lernen“ (seit 0.5) |
| `ShapeAssist`, `ShapeHold` | Formenerkennung: Umsetzen in Striche; seit 0.5 Umwandeln noch vor dem Abheben, die Form folgt dem Stift (Rechnung im Kern: `ShapeFollow`) |
| `InkGauge` | Maß echter Striche je Stift (Größe und Deckkraft der Strichpunkte): gelernt aus Strichen von PencilKit, sonst Umrechnung je Tinte aus Messwerten; gilt für Form und Originalstrich (seit 0.5.1) |
| `EditorInsertion` | Einfügen von Bildern und PDF-Dateien |
| `StorageCheck`, `DrawingMerger` | Prüfung der Ablage auf Anlass mit begrenzter Nachschau; Zusammenführen mit dem Stand anderer Geräte |
| `SearchHighlight` | Fundstellen der Suche auf der Seite |
| `PageOverview` | Seitenübersicht als Leiste oder Raster |
| `AssignmentBoard`, `AssignmentMarksView`, `AssignmentWindow`, `AssignmentListView` | Aufträge: Zustand, Zeichen am Seitenrand, Fenster zum Bearbeiten, Listen |
| `LensStore`, `LensFrameView`, `LensStripView`, `LensPanel` | Lupenleiste: Zustand, Rahmen auf dem Blatt, Schreibstreifen, Knöpfe |
| `HandGuard` | Handballenschutz: meldet Berührungen an das Regelwerk im Kern (`TouchGuard`) und führt dessen Entscheidung aus (seit 0.6). Seit 0.7.1: Zwei Finger kurz nacheinander sind eine Geste, auch flach aufliegend; die Sperre (`HandBlocker`) nennt dem System selbst, dass Rollen und Zoomen von Blatt und Fläche auf sie warten |
| `ShapeBar` | Formen mit Füllung: Menü, Leiste, zuletzt benutzte Werte (seit 0.6) |
| `SlipBoard`, `SlipsView`, `SlipPen`, `SlipBar` | Notizzettel: Zustand, Zettel auf dem Blatt, eine Schreibfläche für alle, Leiste (seit 0.6) |
| `ResumeStore`, `BackgroundKeeper`, `StorageGate` | Fortsetzen an derselben Stelle; kein Zugriff auf die Ablage im Hintergrund (seit 0.6) |

Es ist immer eine Seite geöffnet; geblättert wird über die Seitenleiste, die Seitenübersicht oder mit dem Finger durch Ziehen über den Blattrand. Zeichnungen liegen in Seitenkoordinaten und sind damit unabhängig von Gerät und Zoomstufe.

Die Lupenleiste schreibt in dieselbe Zeichnung: Ihr Streifen besteht aus eigenen PencilKit-Flächen, die einen Ausschnitt der Seite vergrößert zeigen. Jede Änderung dort wird ein Schritt der Rückgängig-Folge des Blatts; es gibt nur diese eine Folge.

Seit 0.5 gilt für jede Rückgängig-Folge: Setzt Schreibwerk eine Zeichnung selbst, bekommt die PencilKit-Fläche eine neu aufgebaute Zeichnung, oder Schreibwerk führt die Folge selbst. Im Schreibstreifen der Lupe brachte PencilKit sonst Zurückgenommenes mit dem nächsten Strich wieder (SW-47). Das Fenster der Lupe lässt sich mit dem Finger auch im Inneren verschieben, wenn der Finger nicht zeichnet.

### 4.6 Whiteboard, Mindmap und Zeichnen lernen

Whiteboard und Mindmap teilen sich eine Fläche ohne Seitengrenzen. Ihr Aufbau:

| Baustein | Aufgabe |
|---|---|
| `BoardModel` | Zustand der geöffneten Fläche: Ausschnitt, geladene Kacheln, Elemente, Speichern, Zusammenführen, eigene Rückgängig-Folge |
| `BoardCanvasView`, `BoardCanvas` | PencilKit-Fläche in festen Koordinaten; geladen wird, was im Ausschnitt und knapp daneben liegt |
| `BoardEditorView`, `BoardRenderer` | Ansicht mit Leisten und kleiner Übersicht; Vorschaubild und PDF des belegten Bereichs |
| `MindModel`, `MindSheetView`, `MindBar`, `MindPainter` | Mindmap: Knoten, Auswahl und Bearbeitung, Leiste am Knoten, Zeichnen von Knoten und Verbindungen |
| `SketchModel`, `SketchBrowserView`, `SketchPracticeView` | Zeichnen lernen: Vorlagen und Übungsstand, Übersicht nach Gruppen, Üben in drei Arten |

Die Regeln liegen im Kern: Kacheln und Zuordnung der Striche (`BoardGrid`, `BoardTiling`), Ausschnitt (`BoardCamera`), Baum und Anordnung der Mindmap, Katalog und Geometrie der Vorlagen. Ein Strich wird an einer Kachelgrenze nicht zerschnitten; er gehört zur Kachel seines ersten Punkts. Die Mindmap ordnet ihre Knoten selbst an, von Hand verschobene Äste behalten ihren Platz. Die Vorlagen zum Zeichnen sind für dieses Projekt neu gezeichnet, bestehen aus Grundformen und liegen als Daten in der App; als Symbol eingefügt werden sie zu echten Strichen des gewählten Stifts und sind ein Schritt der Rückgängig-Folge.

Whiteboard und Mindmap prüfen die Ablage bei denselben Anlässen wie die Notiz (Abschnitt 4.4); fremde Striche erscheinen erst in einer Schreibpause, eigene ungespeicherte Änderungen gehen nie verloren.

Die Auswahl von Handschrift ist seit 0.4 eine eigene (kein Werkzeug von PencilKit): Die Regel, welche Striche eine Auswahllinie trifft, und der Rahmen mit seinen Griffen liegen im Kern (`InkSelection`, `SelectionFrame`); ein Baustein der App bedient Blatt und Fläche gemeinsam.

Beim Üben in „Zeichnen lernen“ steht seit 0.5 die Stiftleiste der Notizen über dem Zeichenfeld, mit eigener Auswahl von Knöpfen und eigenem Speicher je Gerät (`PracticePens`); er beginnt als Kopie und ist danach unabhängig. Das Zeichenfeld führt seine Rückgängig-Folge selbst (`SnapshotHistory` im Kern). „In eine Notiz übernehmen“ behält Stift, Farbe und Stärke.

**PDF-Dokumente (seit 0.6).** Eine eigene Dokumentart zum Ansehen, für Dateien von 60 MB und mehr. Die Datei wird in Stücken übertragen und einmal je Gerät aus der Ablage geladen; gezeigt wird die Kopie auf dem Gerät. Je Datei gibt es ein geöffnetes PDF-Dokument, im Speicher stehen nur die Bilder der gezeigten Seite. Blättern, Seitenleiste, Übersicht und Suche sind wie in der Notiz.

### 4.7 iPhone

Dieselbe App mit angepasster Oberfläche. Ohne Stift entfällt das Schreiben und mit ihm Stiftleiste und Lupenleiste; Bibliothek, Suche mit Fundstellen, Ansehen, Seiten, Papier, Textfelder, Bilder, PDF-Seiten, Aufträge, Sperre und Export bleiben nutzbar. Whiteboards lassen sich ansehen und mit Textfeldern und Bildern ergänzen, Mindmaps mit Textknoten vollständig bedienen; in „Zeichnen lernen“ wird mit dem Finger geübt, Symbole lassen sich einfügen. Die Bibliothek erscheint als Folge von Ansichten statt in Spalten.

### 4.8 Texte

Quellsprache der Oberfläche ist Deutsch; die englischen Texte stehen in `Werkzeuge/Texte/texte_en.json`, aus der der String-Katalog erzeugt wird. Ein Test stellt sicher, dass kein Text ohne Übersetzung bleibt.

### 4.9 Suche

Die Suche der Bibliothek durchsucht Titel, Textfelder, den Text von PDF-Seiten und die erkannte Handschrift. Die Handschrift erkennt das Gerät – ab iOS und iPadOS 27 aus den Strichen, sonst Vision aus dem Bild –, im Hintergrund und nur für Seiten ohne abgelegten Text; das Ergebnis liegt als Textdatei bei der Seite und steht damit allen Geräten zur Verfügung. Vergleich und Fundstellen (ohne Groß-/Kleinschreibung und Akzente, alle Suchwörter müssen vorkommen) liegen im Kern. Die Erkennung aus den Strichen nennt weitere Lesarten; sie liegen in einer eigenen Datei und dienen nur der Suche. Ein Gerät mit schlechterer Erkennung überschreibt kein besseres Ergebnis derselben Handschrift.

Zu jedem erkannten Wort legt die Erkennung seinen Rahmen auf der Seite ab (`rahmen.json`). Öffnet man eine Notiz aus der Suche, sind die Fundstellen auf der Seite hervorgehoben; eine Leiste blättert von Fundstelle zu Fundstelle, auch über Seiten hinweg. Seit 0.3 lässt sich auch in der geöffneten Notiz suchen; Whiteboards und Mindmaps findet die Bibliothek über Titel, erkannte Handschrift, Textfelder und den Text der Knoten und öffnet sie an der Fundstelle.

### 4.10 Bedienungshilfen

Bedienelemente tragen Beschriftungen für VoiceOver. Textfelder, Bilder, Zeichen der Aufträge und den Rahmen der Lupe nennt die Seitenansicht selbst, weil die PencilKit-Fläche ihre Unteransichten nicht weitergibt.

### 4.11 Sperre

Die Sperre ist freiwillig und gilt je Gerät. Sie nutzt die Anmeldung des Geräts (Face ID, Touch ID oder Code); Schreibwerk kennt und speichert kein eigenes Kennwort. Sie schützt vor dem Blick in die App, nicht die Dateien in der Ablage – die bleiben im offenen Format lesbar. Seit 0.6.1 steht das auch in den Einstellungen bei der Sperre. Eine Verschlüsselung der Ablage wäre eine Entscheidung über das Dateiformat und ist nicht vorgesehen.

## 5. Qualität

- Jede Datei trägt einen Kopf mit Zweck, Abgrenzung und Abhängigkeiten; jede Funktion ist beschrieben.
- Automatische Tests decken jede Funktion ab; verlangt sind mindestens 90 % der Codezeilen insgesamt und in jeder einzelnen Datei, und jede Funktion muss in einem Test laufen (Ausnahmen einzeln mit Begründung). Kernlogik entsteht testgetrieben; Ansichten werden über Oberflächentests geprüft, die zugleich Bildschirmfotos liefern.
- Ein Verzeichnis führt jeden Dialog mit allen Bedienelementen und dem Oberflächentest, der sie belegt; ein Werkzeug vergleicht es mit dem Quelltext.
- `Werkzeuge/Pruefung/datenschutz_pruefen.py` vergleicht die Datenschutz-Manifeste mit den Schnittstellen, die Quelltext und Release-Bau nutzen.
- Eine Gegenprobe mit dem Kern der Versionen 0.2, 0.3, 0.4, 0.5.1, 0.6, 0.6.1 und 0.6.2 belegt in jedem Prüflauf, dass eine ältere App die Ablage nicht beschädigt. Umgekehrt öffnet ein Test eine Ablage, die der Kern der Version 0.6.2 geschrieben hat.
- Jede Version hat eine Entwicklungsdokumentation mit den Änderungen.
- `Werkzeuge/Doku/doku_pruefen.py` prüft Dateiköpfe und Funktionsbeschreibungen, `Werkzeuge/Texte/texte_pruefen.py` die Vollständigkeit der Übersetzungen.
- Geprüft wird auf iPad- und iPhone-Simulator. Das Schreibgefühl mit dem Apple Pencil (Druck, Neigung, Gesten am Stift) und der Abgleich über einen Cloud-Ordner lassen sich nur auf echten Geräten beurteilen und sind Teil des manuellen Tests.

## 6. Versionen

| Version | Inhalt |
|---|---|
| 0.0.1 | Projektgerüst, Paket WerkDesign, Papiermuster im Kern, Startansicht, „Über Schreibwerk“ |
| 0.0.2 | Datenmodell und Ablage im Ordner |
| 0.0.3 | Bibliothek |
| 0.0.4 | Seiteneditor mit Stiften und Papier (gemeinsam mit 0.0.5 abgelegt) |
| 0.0.5 | Textfelder, Bilder, PDF-Seiten, PDF-Export |
| 0.0.6 | Suche über Handschrift, Textfelder und PDF-Text; iPhone- und Tastatur-Feinschliff |
| 0.1 | Gesamtprüfung und Abschluss der Dokumentation |
| 0.1.1 | Geöffnete Notiz übernimmt Änderungen anderer Geräte |
| 0.1.2 | Hinweis zum Cloud-Anbieter, „Über Schreibwerk“, App-Symbol, Sperre |
| 0.1.3 | Suchtreffer hervorheben |
| 0.1.4 | Seitenübersicht als Leiste oder Raster |
| 0.1.5 | Auftragsliste: Aufträge und Delegationen |
| 0.1.6 | Lupenleiste |
| 0.2 | Gesamtprüfung und Abschluss der Dokumentation |
| 0.2.1 | Prüfung der Testabdeckung: je Datei und je Funktion, Dialogverzeichnis |
| 0.2.2 | Fehler aus dem Test von 0.2: Seite löschen in der Übersicht, Papier der Miniaturen, Vorschaubilder |
| 0.2.3 | Kleine Erweiterungen: Stiftpalette, Auftragsliste als erste Seite, Lupe in der Stiftleiste, Farben der Textfelder, Suche in der Notiz, zuletzt gezeigte Seite |
| 0.2.4 | Whiteboard |
| 0.2.5 | Mindmap |
| 0.2.6 | Zeichnen lernen |
| 0.3 | Gesamtprüfung und Abschluss der Dokumentation |
| 0.3.1 | Nachtrag: neues Textfeld oder Bild liegt nie deckungsgleich auf einem vorhandenen; die Farbauswahl am Textfeld blendet die Tastatur aus (Build 10) |
| 0.3.2 | Leseweg der Ablage mit Auffrischen und drei Zuständen, laufender Abgleich von Bibliothek, Whiteboard und Mindmap, Abgleichprotokoll, Abgleichprüfung (Build 11, Testbuild) |
| 0.3.3 | Fehler aus dem Test von 0.3 (Miniatur, Blatt unter der Leiste), Stiftleiste neu geordnet, Stifte umordnen |
| 0.3.4 | Eigene Auswahl mit Größenänderung, Symbol per Tipp |
| 0.3.5 | Einbandbild, erkannter Text, Übersicht als Miniatur, gemalte Auftragszeichen, Bild im Knoten |
| 0.3.6 | Zeichnen lernen: eigene Vorlagen aus einem Ordner |
| 0.3.7 | Auswertung des Testabends: fester Leseweg, Nachschau in der Abgleichprüfung, Schleife beim Zusammenführen behoben |
| 0.4 | Gesamtprüfung und Abschluss der Dokumentation (Build 12) |
| 0.4.1 | Rückgängig macht wirklich rückgängig: Schreibstreifen der Lupenleiste, Vermerk hier entfernter Striche beim Zusammenführen |
| 0.4.2 | Einbandbild eingepasst; lose Notiz einem Notizbuch hinzufügen |
| 0.4.3 | Formenerkennung vor dem Abheben, Form am Stift, Hinweis; Lupenfenster im Inneren verschieben |
| 0.4.4 | Zeichnen lernen: eigene Stiftleiste beim Üben |
| 0.5 | Gesamtprüfung und Abschluss der Dokumentation (Build 13) |
| 0.5.1 | Nachtrag nach dem Test von 0.5: Form in Stärke und Deckkraft echter Striche (SW-48, SW-49); geschlossene Formen über den Vergleich der Passgenauigkeit, schräge Rechtecke und Ellipsen (SW-50); Oberflächentests erkennen den Modus „Fenster-Apps“ (Build 14) |
| 0.5.2 | Fortsetzen an derselben Stelle, geordneter Wechsel in den Hintergrund, „Bildschirm anlassen“; eingefügte Symbole sind zu sehen |
| 0.5.3 | Handballenschutz, Seitenleiste oben, blättern mit dem Finger, Lupe tippen, Auftragszeichen |
| 0.5.4 | Seite als eigene Notiz, Verschieben oder Kopieren; Auftragsliste nur bei Aufträgen |
| 0.5.5 | Energie: Abstände der Abfrage, Arbeiten nur in Schreibpausen, Aufzeichnung der Beendigungsgründe |
| 0.5.6 | Handschrifterkennung aus den Strichen ab iOS und iPadOS 27 |
| 0.5.7 | Große PDF-Dateien ansehen; „PDF als Seiten“ abgesichert |
| 0.5.8 | Formen mit Füllung |
| 0.5.9 | Notizzettel |
| 0.6 | Gesamtprüfung und Abschluss der Dokumentation (Build 15) |
| 0.6.1 | Stabilität: Zoomen und Blättern mit dem Finger, unlesbare Handschrift, Namen von Anhängen und Grenze der Ablage, Ordnerwechsel und „Rückgängig“, Fehler nicht mehr verschlucken, Aufräumen, Testschalter und Werkzeuge (Build 16) |
| 0.6.2 | Version für den App Store: Datenschutz-Manifeste, neutrale Beschreibung, Vorführinhalte und Bildschirmfotos, Webseite (Build 17) |
| 0.7 | Drei Fehler aus dem Test von 0.6.1; runde Stiftpalette erweitert; Bedienzeile von Whiteboard und Mindmap oben; Prüfung der Ablage nur auf Anlass, ein Zugang, einfache Regeln für Konflikte; mehrere Seiten auswählen, weicher Übergang; Auftragsliste mit Wochentagen; Beschreibung des Dateiformats (Build 18) |
| 0.7.1 | Nachtrag: Herauszoomen auf Whiteboard und Mindmap – zwei Finger sind eine Geste, auch mit großer Auflagefläche; Blatt und Fläche melden die Sperre für Rollen und Zoomen gleich an (Build 19) |

## 7. Bekannte Grenzen der Version 0.7.1

- **Version 0.7.1 ist im Simulator geprüft, nicht auf echten Geräten.** Was nur dort zu sehen ist – Stift, aufgelegte Hand, echter Cloud-Anbieter –, steht in den Prüflisten der Entwicklungsdokumentationen 0.7 und 0.7.1. Der Simulator misst keine Auflagefläche; die Tests zu 0.7.1 geben die am Gerät gemessenen Werte vor.
- **Ein einzelner flach aufliegender Finger rollt und blättert nicht** (gemessen 42 bis 73 Punkt Halbmesser, Schwelle 35 Punkt, in der Stufe „Stark“ 28): Er ist von der Hand nicht zu unterscheiden. Zwei Finger sind nur dann eine Geste, wenn der zweite innerhalb einer halben Sekunde folgt; direkt nach dem Schreiben (0,8 Sekunden, „Stark“ 3 Sekunden) zoomen nur Fingerkuppen.
- **Änderungen anderer Geräte erscheinen nicht mehr von selbst,** solange ein Dokument offen ist und die App vorn bleibt, sondern beim erneuten Öffnen und bei der Rückkehr in die App.
- Die Wochentage der Auftragsliste sind unspezifisch: kein Datum, kein selbsttätiges Verschieben. Auf dem iPhone sind ihre Zellen klein; die Liste lässt sich vergrößern.
- Das Löschen mehrerer Seiten lässt sich nur zurücknehmen, solange der Hinweis zu sehen ist.
- Zur Auftragsliste und von ihr weg wird ohne Übergang geblättert.
- Ändert sich der gezeigte Stand, während ein Menü offen ist – etwa weil eine Prüfung der Ablage die Änderung eines anderen Geräts bringt –, kann ein Tipp in diesem Augenblick verloren gehen; das Menü bleibt offen, ein zweiter Tipp wirkt.

Aus 0.6.2 und davor gilt weiter:

- **Version 0.6.2 ändert nichts am Verhalten der App;** es gelten die Grenzen von 0.6.1. Apples Prüfung der Datenschutz-Manifeste beim Hochladen ist am Rechner nicht zu belegen. Das iPhone Duo wird nicht unterstützt. Mac mit Apple-Chip und Apple Vision Pro sind nicht getestet.
- **Version 0.6.1 ist am 28.12.2026 auf echten Geräten getestet.** Zoomen mit zwei Fingern arbeitet auf Notizen und Mindmap; auf dem Whiteboard gelingt das Herauszoomen erst nach kurzem Hineinzoomen in derselben Geste. Die runde Stiftpalette fehlt auf Notizzetteln, und die Stiftleiste nimmt einen Tipp mit dem Stift oft nicht an. Diese Fehler sind in 0.7 bearbeitet.
- Handschrift, die ein Gerät nicht lesen kann, ist dort nur ansehbar. Auf dem Whiteboard lässt sich eine einzelne Kachel nicht sperren; ein Strich, der in einer solchen Kachel beginnt, bleibt sichtbar und wird auf dem Gerät zurückgehalten, bis die Kachel wieder lesbar ist.
- Die Grenze der Ablage vergleicht Pfade; einen symbolischen Verweis, den jemand in den Ablageordner legt, erkennt sie nicht.
- Ordnerwechsel und „noch nicht geladen“ sind mit Ordnern auf dem Gerät und der Nachbildung eines Anbieters belegt, nicht beim echten Cloud-Anbieter.
- Was im Hintergrund scheitert, steht nur bei eingeschaltetem Abgleichprotokoll im Protokoll.
- Die Sperre verschlüsselt keine Dateien.
- Alle Grenzen von 0.6.1 im Einzelnen und die Prüfliste stehen am Ende der Entwicklungsdokumentation 0.6.1. Aus 0.6 gilt weiter:

- **Version 0.6 ist auf echten Geräten getestet; offen ist nur der Akkuverbrauch im Ganztageseinsatz.** Stand vor dem Test, zur Einordnung – offen war dort vor allem: ob und warum das System die App nach dem Ruhezustand beendet, der Handballenschutz, die Güte der Erkennung bei echter Handschrift, die Akkulaufzeit und der Abgleich der neuen Dateien.
- Auf eine PDF-Datei wird nicht geschrieben; ihr Text wird in der geöffneten Datei durchsucht, nicht in der Bibliothek. Scans ohne Textebene sind nicht durchsuchbar.
- Formen lassen sich nicht drehen und nicht mit dem Lasso erfassen.
- Notizzettel gibt es nur auf dem Blatt; das Lasso wirkt auf ihnen nicht.
- Ältere Versionen zeigen PDF-Dokumente, Formen und Notizzettel nicht; sie lassen die Dateien liegen.
- Alle Grenzen von 0.6 im Einzelnen und die Prüfliste stehen am Ende der Entwicklungsdokumentation 0.6. Aus 0.5 gilt weiter:

- **Version 0.5.1 ist am 21.12.2026 auf echten Geräten erfolgreich getestet**, alle 20 Punkte der Prüfliste der Entwicklungsdokumentation 0.5 eingeschlossen.
- Die Form hat gleichmäßige Stärke. Vor dem ersten Strich mit einem Stift gilt für ihr Maß eine Umrechnung aus Messwerten ohne Druck; mit 0.5 zu dünn oder zu dick abgelegte Formen bleiben, wie sie sind.
- Der Vermerk entfernter Striche gilt auf dem Gerät, auf dem entfernt wurde. Vereinigt ein anderes Gerät eine Konfliktkopie, die den Strich noch führt, steht er dort wieder, bis das Gerät mit dem Vermerk die Seite oder Kachel das nächste Mal lädt und bereinigt. Mit einer Neuinstallation verschwinden die Vermerke.
- Nach „Rückgängig“ der Formenerkennung hat der Originalstrich gleichmäßige Stärke (er stammt aus den mitverfolgten Berührungen). Das Abbrechen des laufenden Strichs nutzt einen Weg, den PencilKit nicht dokumentiert; ein Oberflächentest zeigt an, wenn eine Systemversion ihn ändert.
- Das Lupenfenster verschiebt der Finger im Inneren nur, wenn „Mit dem Finger zeichnen“ aus ist.
- Eine lose Notiz, die eine nicht vorhandene Seite nennt, lässt sich keinem Notizbuch hinzufügen. „Rückgängig“ nach dem Hinzufügen gibt es nur im Hinweis (8 Sekunden).
- Übungszeichnung und Rückgängig-Folge beim Üben bestehen, solange die Übung offen ist. Die Stiftleiste des Übens gilt je Gerät; die Kopie der Stiftleiste der Notizen entsteht nur einmal.
- Alle Grenzen von 0.5 im Einzelnen stehen am Ende der Entwicklungsdokumentation 0.5. Aus 0.4 gilt weiter:

- Schreibgefühl, Druck, Neigung und die Gesten am Apple Pencil sowie die Güte der Handschrifterkennung sind nur auf echten Geräten zu beurteilen. Das gilt besonders für die Lupenleiste, für den langen Druck mit dem Stift, für das Schreiben auf Whiteboard und Mindmap, für die Auswahllinie und ihre Griffe und für das Üben in „Zeichnen lernen“.
- **Abgleich zwischen Geräten – auf echten Geräten bestätigt (19.12.2026):** Am 19.12.2026 hat der Test von Version 0.4 auf iPad und iPhone den Abgleich in beiden Richtungen bestätigt: Neue Dokumente erscheinen auf dem anderen Gerät, Änderungen in einem Dokument kommen an. Der nach dem Testabend offene Fall (neues Dokument vom iPhone auf dem iPad) ist damit belegt. Ebenfalls am 19.12.2026 zwischen iPad und iPhone bestätigt: Mindmap, Aufträge, Übungsstand, Einbandbild und Bild im Knoten. Ungeprüft: andere Cloud-Anbieter als der im Test verwendete und mehr als zwei Geräte. Gewollt und bestätigt: Der Ordner für eigene Vorlagen wird je Gerät gewählt; die Bilder erscheinen nur auf Geräten, auf denen er gewählt ist.
- **Abgleich – Stand nach dem Testabend vom 18.12.2026, zur Einordnung** (ein iPad, ein iPhone, ein Cloud-Anbieter, Testbuild 0.3.2): Änderungen an einem geöffneten Dokument kamen in beiden Richtungen nach 2 bis 9 Sekunden an; neue Dokumente des iPads erschienen auf dem iPhone nach 11 bis 33 Sekunden; ein Whiteboard zeigte beim ersten Öffnen seinen Inhalt. **Nicht belegt** ist, dass ein auf dem iPhone neu angelegtes Dokument auf dem iPad von selbst erscheint – die einzige Probe dazu sah nichts. Der Abgleich gilt deshalb nicht als behoben. Ungeprüft zwischen zwei Geräten sind Mindmap, Aufträge, Übungsstand, Einbandbild und Bild im Knoten, andere Anbieter und mehr als zwei Geräte.
- Der Anbieter liefert verzögert: Ein Auffrischen stößt ihn an, das Neue steht erst beim nächsten Durchgang da. Unmittelbar nach dem Aufwachen eines Geräts kann die Bibliothek für 10 bis 20 Sekunden den alten Stand zeigen. Den Transport selbst bestimmt der Anbieter.
- Haben zwei Geräte dieselbe Seite offen, erkennen beide ihren Text; dabei können kurzlebige Konfliktkopien der abgeleiteten Dateien entstehen, die beim nächsten Lesen aufgelöst werden.
- In zwei Prüfläufen stockte im iPhone-Simulator der Lesezugriff für mehrere Sekunden; die Ursache ist nicht gefunden. Die App fängt das ab („Wird geladen …“, erneuter Versuch, kein Schreiben); ob es auf echten Geräten vorkommt, ist ungeprüft.
- Eine Notiz, von deren Seiten keine einzige in der Ablage liegt, bleibt bei „Wird geladen …“. Wird ein Whiteboard woanders gelöscht und hier weiter geändert, bleibt erhalten, was auf diesem Gerät geladen war.
- Eine Auswahl lässt sich nicht mehr in eine andere App ziehen; „Kopieren“ legt Zeichnung und Bild in die Zwischenablage. Auf dem iPhone gibt es die Auswahl nur am eben eingefügten Symbol.
- Eigene Vorlagen gelten je Gerät (der Ordner wird auf jedem Gerät gewählt), haben kein „Schritt für Schritt“ und lassen sich nicht als Symbol einfügen; gelesen werden eine Ordnerebene und die Formate JPEG, PNG und HEIC. Wird ein Bild oder eine Rubrik umbenannt, beginnt sein Übungsstand neu.
- Der erkannte Text eines Whiteboards folgt der Reihenfolge der Kacheln, nicht einer Lesereihenfolge. Die Miniatur der kleinen Übersicht folgt einer Änderung mit etwa einer Sekunde Abstand.
- Einbandbild und Bild im Knoten zeigt eine ältere Version nicht; sie lässt die Dateien liegen.
- In der Handschrift wird das ganze erkannte Wort hervorgehoben, nicht der Teil, der zum Suchwort passt.
- Die Lupenleiste gibt es nur auf dem iPad und nur auf dem Blatt. Im Streifen sind Textfelder, Bilder und Aufträge zu sehen, aber nicht zu bedienen; das Lineal wirkt nur auf dem Blatt. Aufträge gibt es auf Whiteboard und Mindmap nicht.
- Die Leistung von Whiteboard und Miniatur ist mit einer erzeugten Fläche im Simulator gemessen, nicht mit echter Handschrift auf echten Geräten. Sehr große Flächen werden im PDF verkleinert.
- Die selbsttätige Anordnung der Mindmap berücksichtigt freie Handschrift, Textfelder, Bilder und von Hand verschobene Äste nicht; Knoten können darüber zu liegen kommen.
- Zeichnen lernen bewertet nicht; „Geübt“ setzt der Nutzer selbst.
- Die zuletzt gezeigte Seite, der zuletzt gezeigte Ausschnitt, der Farbspeicher, die Stiftleiste und der Ordner für eigene Vorlagen gelten je Gerät.
- Die Sperre schützt den Blick in die App, nicht die Dateien in der Ablage. Das Abgleichprotokoll enthält Dateinamen der Ablage, aber keine Inhalte.
- Alle Grenzen im Einzelnen und die Prüfliste für echte Geräte stehen am Ende der Entwicklungsdokumentation 0.4 (sie ergänzt die Prüfliste aus 0.3).
