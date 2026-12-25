# Schreibwerk – Arbeitsgrundlage für Claude

Diese Datei ist der Einstieg für jede neue Sitzung. Einzelheiten stehen in `Documentation/`; hier steht, was man wissen muss, bevor man etwas ändert. Rechner- und kontobezogene Angaben stehen in `CLAUDE.local.md` (nicht versioniert).

## 1. Ausgangslage

Schreibwerk ist eine Notiz-App für das iPad mit Apple Pencil, nutzbar auch auf dem iPhone. Vorbild im Funktionsumfang ist die App „Stiftwerk: Notizen & Tagebuch“; das Erscheinungsbild stammt aus der eigenen „…werk“-Familie. Texte, Grafiken, Lektionen und Sticker des Vorbilds werden nicht übernommen.

- **Plattform:** iPadOS und iOS ab 26, Swift und SwiftUI. Eine Mac-Version ist später denkbar, heute kein Ziel.
- **iPhone:** keine Stifteingabe; alles Übrige, was dort sinnvoll ist (mindestens ansehen und ergänzen).
- **Sprachen:** Deutsch (Quellsprache) und Englisch.
- **Daten:** offenes Dateiformat in einem frei wählbaren Ordner, auch bei einem Cloud-Anbieter der Dateien-App. Kein eigener Server, kein Schreibwerk-Konto, kein Tracking. Den Speicherort wählt der Nutzer frei: lokal, iCloud, ein anderer Anbieter der Dateien-App oder ein eigener Server. Ein direkter Zugriff auf den vom Nutzer gewählten Anbieter ist zulässig, wenn der Abgleich es verlangt; eine dauerhafte Bindung an einen einzelnen Anbieter ist es nicht.
- **Veröffentlichung:** App Store ohne Bezahlmodell, Quelltext unter MIT-Lizenz. Verteilung an Tester über TestFlight.

**Entscheidungsregel, in dieser Reihenfolge:** Stabilität, Funktionalität, Bedienbarkeit. Komfort und Unterstützung des Nutzers gehen vor. Ein Weg wird nicht gewählt, nur weil er pragmatischer oder einfacher umzusetzen ist.

## 2. Entwicklungsstand

- **Version 0.6** (Marke `v0.6`, Build 15) ist fertig: „Befunde und Wünsche aus dem Gebrauch von 0.5“ (SW-41, SW-51, SW-53, SW-54, SW-56 bis SW-65). Sie ist im Simulator vollständig geprüft, die Verteilung über TestFlight ist veranlasst, **der Test auf echten Geräten hat am 25.12.2026 begonnen, Ergebnisse liegen noch nicht vor**; die Prüfliste steht am Ende der Entwicklungsdokumentation 0.6. Vier Ergebnisse hängen am Gerät: Ruhezustand (SW-56), Handballenschutz (SW-62), Erkennung echter Handschrift (SW-41), Akkulaufzeit (SW-65).
- **Version 0.5.1** (Marke `v0.5.1`, Build 14) ist fertig: Nachtrag nach dem Test von 0.5 – drei Fehler der Formenerkennung (SW-48, SW-49, SW-50). Sie ist im Simulator vollständig geprüft, über TestFlight verteilt und am 21.12.2026 auf echten Geräten erfolgreich getestet. Version 0.5 ist damit mit dem Nachtrag 0.5.1 abgenommen; SW-42 bis SW-50 sind erledigt, der Sprint „Version 0.5“ ist geschlossen (21.12.2026).
- **Version 0.5** (Marke `v0.5`, Build 13) ist fertig: „Befunde und Wünsche aus dem Test von 0.4“ (SW-42 bis SW-47). Sie ist im Simulator vollständig geprüft. Im Test von 0.5 (20.12.2026) lief alles bis auf die Formenerkennung gut; die Befunde behebt 0.5.1, abgenommen am 21.12.2026.
- **Version 0.4** (Marke `v0.4`, Build 12) ist fertig: „Abgleich zwischen Geräten, Testbefunde und Wünsche aus dem Test von 0.3“. Sie ist im Simulator vollständig geprüft; der Abgleich ist zusätzlich am Testabend vom 18.12.2026 mit dem Testbuild 0.3.2 (Build 11) auf iPad und iPhone gemessen worden. Build 12 ist über TestFlight verteilt und am 19.12.2026 auf iPad und iPhone getestet: alle neuen Funktionen ohne Fehler. Version 0.4 ist damit abgenommen; der Sprint „Version 0.4“ ist geschlossen. Davor: Version 0.3 (Marken `v0.3`, Build 9, verteilt und getestet am 16.12.2026; `v0.3.1`, Build 10, nicht hochgeladen), Version 0.2 (Build 8, getestet am 15.12.2026).
- **Abgleich zwischen Geräten (SW-8, SW-34) – auf echten Geräten bestätigt (19.12.2026):** Am 19.12.2026 hat der Test von Version 0.4 auf iPad und iPhone den Abgleich in beiden Richtungen bestätigt: Neue Dokumente erscheinen auf dem anderen Gerät, Änderungen in einem Dokument kommen an. Damit ist auch der Fall belegt, der nach dem Testabend offen war (neues Dokument vom iPhone auf dem iPad). Ebenfalls am 19.12.2026 zwischen iPad und iPhone bestätigt: Mindmap, Aufträge, Übungsstand, Einbandbild und Bild im Knoten. Ungeprüft: andere Cloud-Anbieter als der im Test verwendete und mehr als zwei Geräte. Gewollt und bestätigt: Der Ordner für eigene Vorlagen wird je Gerät gewählt; die Bilder erscheinen nur auf Geräten, auf denen er gewählt ist. Stand nach dem Testabend vom 18.12.2026, zur Einordnung: Mit dem neuen Leseweg kam am Testabend auf iPad und iPhone an, was das andere Gerät schrieb: Änderungen an einem geöffneten Dokument in beiden Richtungen nach 2 bis 9 Sekunden, neue Dokumente des iPads auf dem iPhone nach 11 bis 33 Sekunden, ein Whiteboard beim ersten Öffnen vollständig. **Nicht belegt** ist, dass ein auf dem iPhone neu angelegtes Dokument auf dem iPad von selbst erscheint – das ist der ursprüngliche Befund vom 16.12.2026 in genau dieser Richtung; die einzige Probe dazu sah nichts. Die Einträge gelten deshalb nicht als erledigt. Der Fall ist der erste Punkt der Prüfliste; für den Fall, dass er scheitert, liegt eine Entscheidungsvorlage in den internen Unterlagen. Ungeprüft zwischen zwei Geräten: Mindmap, Aufträge, Übungsstand, Einbandbild, Bild im Knoten, andere Anbieter.
- Umfang 0.1 „Notizen und Bibliothek“: Notizbücher mit Einband, lose Notizen, Ordner, Papierkorb; Seiteneditor mit acht Stiftarten, Stiftleiste, Farbspeicher, runder Stiftpalette, Radierer, Lasso, Lineal, Formenerkennung, Pencil-Gesten; vier Lineaturen, mehrere Formate; Textfelder, Bilder, PDF-Seiten; Suche über Titel, Handschrift, Textfelder und PDF-Text; Export als PDF.
- Umfang 0.2 „Testbefunde und Erweiterungen“: geöffnete Notiz übernimmt Änderungen anderer Geräte; Hinweis zum Cloud-Anbieter, Kontakt und Copyright in „Über Schreibwerk“, neues App-Symbol, optionale Sperre (Face ID, Touch ID, Gerätecode); Suchtreffer auf der Seite hervorgehoben; Seitenübersicht als Leiste oder Raster; Auftragsliste (Aufträge und Delegationen als Zeichen am Seitenrand, Erfassung über die Stiftpalette, Listen je Notiz); Lupenleiste (iPad).
- Umfang 0.3 „Testbefunde, Whiteboard, Mindmap und Zeichnen lernen“: verschärfte Prüfung (Abdeckung je Datei und Funktion, Dialogverzeichnis); Fehler aus dem Test von 0.2 behoben; runde Stiftpalette in neuer Gestalt, Auftragsliste als erste Seite, Lupe in der Stiftleiste, Farbspeicher für Textfelder, Suche in der Notiz, zuletzt gezeigte Seite; Whiteboard (Fläche ohne Seitengrenzen); Mindmap (Knoten mit Text oder Handschrift, selbsttätig angeordnet); Zeichnen lernen (94 eigene Vorlagen, drei Übungsarten, Symbole einfügen).
- Umfang 0.4 „Abgleich zwischen Geräten, Testbefunde und Wünsche aus dem Test von 0.3“, in Zwischenschritten:
  - **0.3.2 (Build 11, Testbuild) – Leseweg, Abgleichprotokoll, Abgleichprüfung:** Ordner werden vor dem Auflisten aufgefrischt; ein Eintrag ist vorhanden, fehlt oder ist noch nicht geladen (`StorageError.notLoaded`); „Wird geladen …“ statt leerer Inhalte, kein Schreiben bei unvollständigem Stand; Bibliothek, Whiteboard und Mindmap gleichen laufend ab; Abgleichprotokoll (`Protokoll/` in der Ablage), Abgleichprüfung in den Einstellungen, Nachbildung eines Dateianbieters im Kern (`ProviderDouble`).
  - **0.3.3 – Fehler und Stiftleiste:** Vorschaubilder mit Vermerk des gezeichneten Stands (SW-27), Leisten als Rand der Anzeige, das Blatt lässt sich darunter hervorschieben (SW-31), Stiftleiste in neuer Reihenfolge mit Kürzen von rechts ins Menü „Mehr“ (SW-21, SW-30; `ToolbarLayout` im Kern), Stifte durch Halten und Verschieben umordnen (SW-29; `PenRow`, `PenTap`).
  - **0.3.4 – eigene Auswahl und Symbol per Tipp (SW-39, SW-38):** Das Lasso ist kein Werkzeug von PencilKit mehr. Eine eigene Auswahllinie wählt Striche (`InkSelection` im Kern); Rahmen mit Eckgriffen (`InkSelectionFrameView`) und Leiste (`InkSelectionBar`): verschieben, Größe ändern (die Strichstärke folgt), duplizieren, kopieren, ausschneiden, löschen, an getippter Stelle einfügen – je ein Schritt für „Rückgängig“. `InkSelectionController` dient Blatt und Fläche gemeinsam. Ein Symbol wartet nach der Wahl auf einen Tipp (`PlacementHint`). Auf dem iPhone gibt es die Auswahl nur am eingefügten Symbol.
  - **0.3.5 – fünf Wünsche (SW-28, SW-32, SW-33, SW-36, SW-37):** Einbandbild (`einband.jpg`); Blatt „Erkannter Text“ für Notiz und Whiteboard; kleine Übersicht als Miniatur des Inhalts (`BoardMiniature`); Auftragszeichen in gemalter Form (`CrayonSign` im Kern); Bild im Knoten der Mindmap (`Knoten/<UUID>.jpg`).
  - **0.3.6 – eigene Vorlagen aus einem Ordner (SW-35):** „Zeichnen lernen“ zeigt unter den eingebauten Gruppen eigene Rubriken aus einem frei gewählten Ordner (Unterordner = Rubrik, Bild = Vorlage; JPEG, PNG, HEIC); Durchpausen mit Deckkraft und Frei üben; Übungsstand in der Ablage (`OwnTemplates` im Kern, `OwnTemplateFolder`, `OwnSketchModel`, `OwnSketchViews`).
  - **0.3.7 – Auswertung des Testabends, Abgleich fertiggestellt:** Stufe 4 ist der feste Leseweg (keine Wahl mehr); „Proben suchen“ sieht nach 5, 15 und 30 Sekunden erneut nach, weil der Anbieter verzögert liefert; die Bibliothek vergleicht alle 10 Sekunden. Behoben: Schleife beim Zusammenführen von `seite.json` – die Beschreibungen des Kerns führen ihre Zeitpunkte in ganzen Sekunden, wie die Ablage sie schreibt.
- Umfang 0.5 „Befunde und Wünsche aus dem Test von 0.4“, in Zwischenschritten:
  - **0.4.1 – Rückgängig macht wirklich rückgängig (SW-47):** Der Schreibstreifen der Lupenleiste bekommt neu aufgebaute Zeichnungen (PencilKit holte sonst Zurückgenommenes mit dem nächsten Strich wieder); alle Wege mit eigener Rückgängig-Folge geprüft; das Gerät vermerkt, was der Nutzer hier entfernt hat (`RemovalLedger` im Kern), und kein Zusammenführen bringt es zurück.
  - **0.4.2 – Bibliothek (SW-42, SW-43):** Einbandbild eingepasst statt beschnitten (`CoverLayout`); lose Notiz einem Notizbuch hinzufügen – Ziehen und Ablegen oder Kontextmenü, Hinweis mit „Rückgängig“ (`NoteAppend` im Kern, `NoteAppendViews`).
  - **0.4.3 – Blatt und Lupe (SW-44, SW-46):** Formenerkennung noch vor dem Abheben, die Form folgt dem Stift (`ShapeFollow` im Kern, `ShapeHold`), Aufleuchten und einmaliger Hinweis; Lupenfenster mit dem Finger im Inneren verschieben.
  - **0.5.1 – Nachtrag Formenerkennung (SW-48, SW-49, SW-50):** Die Form bekommt Stärke und Deckkraft echter Striche des Stifts (`InkGauge`: gelernt aus Strichen von PencilKit, sonst Umrechnung je Tinte aus Messwerten) statt der Breite des Werkzeugs; geschlossene Formen entscheidet der Kern über den Vergleich der Passgenauigkeit von Rechteck, Ellipse und Dreieck, Rechtecke mit runden Ecken bleiben Rechtecke; schräge Rechtecke und Ellipsen behalten ihre Lage (`RecognizedShape.tiltedRectangle`, `.tiltedEllipse`). Oberflächentests erkennen einen Simulator im Modus „Fenster-Apps“.
  - **0.4.4 – Zeichnen üben (SW-45):** eigene Stiftleiste beim Üben mit eigenem Speicher je Gerät (`PracticePens`, `ToolboxStore.practice`), eigene Rückgängig-Folge des Zeichenfelds (`SnapshotHistory` im Kern); übernommen wird, wie gezeichnet ist.
- Umfang 0.6 „Befunde und Wünsche aus dem Gebrauch von 0.5“, in Zwischenschritten:
  - **0.5.2 – Fehler (SW-56, SW-63):** Nach einem Neustart erscheint dasselbe Dokument mit Seite, Zoom, Ausschnitt und Lupe (`ResumePoint` im Kern, `ResumeStore`); geordneter Wechsel in den Hintergrund (`BackgroundKeeper`, `StorageGate`); „Bildschirm anlassen“; eingefügte Symbole bekommen ihr Maß aus `InkGauge`.
  - **0.5.3 – Stift, Finger und Hand (SW-62, SW-54, SW-57, SW-58, SW-59):** Handballenschutz in drei Stufen (`TouchGuard` im Kern, `HandGuard`), Seitenleiste auf dem iPad oben, blättern durch Ziehen über den Blattrand (`PageTurn`), Lupe durch Fingertipp setzen, Auftragszeichen nur mit dem Finger tippen und in der Höhe ziehen.
  - **0.5.4 – Notizbuch (SW-51, SW-53):** Seite als eigene Notiz, Verschieben oder Kopieren in beiden Richtungen (`PageTransfer`); Auftragsliste nur, wenn es Aufträge gibt.
  - **0.5.5 – Energie (SW-65):** Abstände der Abfrage nach Zustand (`PollPlan`, `PollClock`), Hintergrundarbeiten nur in Schreibpausen, Berichte des Systems im Abgleichprotokoll (`MetricSummary`, `MetricLog`).
  - **0.5.6 – Handschrifterkennung (SW-41):** ab iOS und iPadOS 27 aus den Strichen (`StrokeReader`), sonst weiter Vision; weitere Lesarten für die Suche (`RecognizedReadings`).
  - **0.5.7 – große PDF-Dateien (SW-64):** Dokumentart „PDF“ zum Ansehen (`Schreibwerk/PDF/`); „PDF als Seiten“ abgesichert.
  - **0.5.8 – Formen mit Füllung (SW-61):** Rechteck und Ellipse auf Blatt und Whiteboard, hinter der Handschrift (`ShapeLook`, `ShapeBar`).
  - **0.5.9 – Notizzettel (SW-60):** Klebezettel auf dem Blatt mit eigener Handschrift (`StickyNote`, `SlipBoard`, `SlipsView`).
- Marken im Repository: `v0.0.1`, `v0.0.2`, `v0.0.3`, `v0.0.5` (enthält 0.0.4), `v0.0.6`, `v0.1`, `v0.1.1` bis `v0.1.6` (Zwischenschritte von 0.2), `v0.2`, `v0.2.1` bis `v0.2.6` (Zwischenschritte von 0.3), `v0.3`, `v0.3.1` (Nachtrag zu 0.3), `v0.3.2` bis `v0.3.7` (Zwischenschritte von 0.4), `v0.4`, `v0.4.1` bis `v0.4.4` (Zwischenschritte von 0.5), `v0.5`, `v0.5.1` (Nachtrag zu 0.5), `v0.5.2` bis `v0.5.9` (Zwischenschritte von 0.6), `v0.6`.
- Letzter Prüfstand (Version 0.6): 865 Einzeltests (368 Kern, 14 Erscheinungsbild, 483 App) und 85 Oberflächentests bestanden (auf dem iPhone 26 davon übersprungen: was den Stift oder die Stiftleiste der Notizen braucht; dazu auf beiden Geräten die 7 Läufe für Bildschirmfotos, die nur auf Anforderung laufen); Zeilenabdeckung 98,4 % (iPad-Simulator), 97,4 % (iPhone-Simulator), 182 Dateien, keine Datei unter 90 %, jede Funktion aufgerufen oder begründet ausgenommen (10 Ausnahmen); Dialogverzeichnis in Ordnung (83 Dialoge, 320 Bedienelemente); Dokumentationsprüfung 0 Lücken, Textprüfung 438 von 438; Vorlagenprüfung 94 Vorlagen ohne Beanstandung; Gegenprobe zum Dateiformat gegen die Versionen 0.2, 0.3, 0.4 und 0.5.1 bestanden; Archivieren (Release) ohne Warnung. Zusätzlich auf einem 11-Zoll-iPad im Vollbild, quer und hoch: die Oberflächentests zu den Schritten 0.5.3, 0.5.7, 0.5.8 und 0.5.9. Ein vereinzelt roter Test ist kein Beleg für einen Fehler des Simulators: Zwei solche Fälle waren Fehler der App (Entwicklungsdokumentation 0.6, Schritte 0.5.3 und 0.5.6).
- **Auf echten Geräten belegt (0.5 und 0.5.1, 21.12.2026):** Alle 20 Punkte der Prüfliste am Ende der Entwicklungsdokumentation 0.5 sind auf echten Geräten erfolgreich durchlaufen, darunter SW-47 mit Lupenleiste und Apple Pencil, die Formenerkennung mit echtem Ruhen des Stifts, das Lupenfenster, das Hinzufügen einer Notiz zu einem Notizbuch, die Einbandbilder und die Stiftleiste beim Üben.
- **Nicht einzeln belegt (0.6):** alles, was der Simulator nicht zeigen kann: Verhalten nach dem Ruhezustand und warum das System die App dabei beendet; Berührungen des Stifts und Auflageflächen der Hand (XCUITest erzeugt nur Finger); Güte der Erkennung bei echter Handschrift; Akkulaufzeit; ein eingescanntes Notizbuch beim echten Cloud-Anbieter; der Abgleich von Formen, Zetteln und PDF-Dokumenten zwischen zwei Geräten.
- **Nicht einzeln belegt (0.4):** Der Test vom 19.12.2026 hat die neuen Funktionen von 0.4 auf iPad und iPhone ohne Fehler durchlaufen. Darüber hinaus nicht ausdrücklich geprüft ist, was der Simulator nicht belegen kann – der Abgleich bei anderen Cloud-Anbietern und mit mehr als zwei Geräten; Schreibgefühl und Gesten mit echtem Apple Pencil (langer Druck, Schreiben in der Lupenleiste, auf Whiteboard und in Knoten, Üben und Durchpausen in „Zeichnen lernen“, Auswahllinie, Eckgriffe, Stifte umordnen); Handschrifterkennung mit echter Schrift (auch im Blatt „Erkannter Text“); Leistung von Whiteboard und Miniatur mit echter Handschrift; eigene Vorlagen aus einem Ordner beim Cloud-Anbieter; Bildauswahl aus Fotos (Einband, Knoten); Sperre mit echtem Face ID; Prüfung beim Hochladen zu App Store Connect; englische Oberfläche am Bildschirm.
- **Bekannte Grenzen:** siehe `Documentation/Schreibwerk_Gesamtkonzept.md`, Abschnitt 7, und das Ende der Entwicklungsdokumentationen 0.6, 0.5 und 0.4.
- **Planung:** Als Nächstes Version 0.6.1, eine reine Stabilitätsversion: zwei Fehler aus dem Test von 0.6 (SW-70, SW-71) und die Befunde aus dem Code-Review vom 25.12.2026 (SW-74 bis SW-82). Der Auftrag liegt vor: `Documentation/Schreibwerk_v0.6.1_Auftrag.md`. Daneben die Abnahme von 0.6 auf echten Geräten (Test läuft seit dem 25.12.2026). Nach 0.6.1: „Korrigieren und merken“ für die Handschrifterkennung (zweite Stufe von SW-41). Später: Zeichenblatt mit Ebenen, Lupenleiste und Aufträge auf Whiteboard und Mindmap, Tagesseiten, Monats-/Wochenansicht, Ziele, Aufträge priorisieren und Wochentagen zuordnen (SW-55), App-Store-Veröffentlichung. Gestrichen: Lernen, Gerätekalender, Freundebuch, Spiele, eigene Mac-Version. Einzelheiten: Gesamtkonzept, Abschnitt 2.7.

**Auftrag 0.6 ist umgesetzt** (`Documentation/Schreibwerk_v0.6_Auftrag.md`) und im Simulator geprüft; der Test auf echten Geräten läuft seit dem 25.12.2026, die Abnahme steht aus. Was der Auftrag offenließ, steht in der Entwicklungsdokumentation 0.6 unter „Entscheidungen zur Bestätigung“ – dazu Nr. 17 bis 23 aus dem Auftrag selbst. Die 40 Entscheidungen sind am 25.12.2026 pauschal angenommen, Nr. 17 bis 23 gelten nach dem Auftrag ohne Widerspruch. Die Auswirkungen zeigt der Test; nötige Anpassungen werden neue Einträge im Backlog.

**Auftrag 0.5 ist umgesetzt** (`Documentation/Schreibwerk_v0.5_Auftrag.md`, SW-42 bis SW-47), im Simulator geprüft und mit dem Nachtrag 0.5.1 auf echten Geräten abgenommen (21.12.2026). Was der Auftrag offenließ, ist entschieden und in der Entwicklungsdokumentation 0.5 unter „Entscheidungen zur Bestätigung“ festgehalten (37 Einträge, je gewählter Weg und verworfene Alternative); der Nachtrag 0.5.1 fügt die Einträge 38 bis 45 hinzu. Alle 45 sind am 21.12.2026 nach bestandenem Test pauschal bestätigt.

**Auftrag 0.4 ist umgesetzt** (`Documentation/Schreibwerk_v0.4_Auftrag.md`) und auf echten Geräten abgenommen (19.12.2026). Was der Auftrag offenließ, ist entschieden und in der Entwicklungsdokumentation 0.4 unter „Entscheidungen zur Bestätigung“ festgehalten (72 Einträge, je gewählter Weg und verworfene Alternative). Sie sind am 19.12.2026 nach bestandenem Test pauschal bestätigt; Nr. 71 ist durch den Test überholt. Die Entscheidungen von 0.2 und 0.3 gelten ebenfalls als bestätigt (0.3 am 16.12.2026). Zeigt sich eine Entscheidung im Gebrauch als ungünstig, wird sie über einen Eintrag im Backlog geändert.

**Backlog:** Offene Aufgaben stehen im Jira-Projekt „Schreibwerk“ (Schlüssel `SW`). Bei der Umsetzung wird Jira nicht gebraucht und nicht gepflegt; das Nachziehen erfolgt nach Abschluss einer Version außerhalb von Claude Code. Stand 25.12.2026: Die Sprints „Version 0.4“ und „Version 0.5“ sind geschlossen, alle ihre Einträge erledigt (0.5: SW-42 bis SW-50). Der Sprint „Version 0.6“ enthält SW-41, SW-51, SW-53, SW-54 und SW-56 bis SW-65; sie sind umgesetzt und warten auf die Abnahme. Offen ohne Sprint: SW-10, SW-14, SW-16 bis SW-18, SW-55.

## 3. Architektur

Drei Schichten, Abhängigkeiten nur von oben nach unten:

| Schicht | Ort | Aufgabe | Darf abhängen von |
|---|---|---|---|
| App | `Schreibwerk/` | Ansichten, Ansichtsmodelle, Anbindung an PencilKit, PDFKit, Vision, PhotosUI | Kern, Erscheinungsbild, Systemframeworks |
| Kern | `Pakete/SchreibwerkKern/` | Datenmodell (Zeitpunkte in ganzen Sekunden, wie die Ablage sie schreibt), Dateiformat, Ablage (Leseweg mit Auffrischen: `FileBackend`, `DiskBackend`, `FileAccess`; Abgleichprotokoll `SyncLog`, Proben und Nachschau `SyncProbe`, Nachbildung eines Anbieters `ProviderDouble`; Einbandbild `CoverStore`), Konflikte, Abgleich der geöffneten Notiz, Bibliotheksstand, Stiftleistenzustand (auch die Auswahl der Knöpfe je Leiste: `ToolbarLayout`, `PenBarItem.practice`), Rückgängig-Folge ganzer Stände (`SnapshotHistory`), Vermerk hier entfernter Striche (`RemovalLedger`), Anfügen einer Notiz an ein Notizbuch (`NoteAppend`), Einpassen des Einbandbilds (`CoverLayout`), Auswahl von Handschrift (`InkSelection`, `SelectionFrame`), Formenerkennung (geschlossene Formen über den Vergleich der Passgenauigkeit, auch schräge Rechtecke und Ellipsen, seit 0.5.1; die Form am Stift: `ShapeFollow`), Suche mit Fundstellen, Regeln der Sperre, Aufträge (Modell, Lage der Zeichen, gemalte Gestalt der Zeichen `CrayonSign`, Listenabfrage, Auftragsliste als Seite), Lupe (Rechenwerk für Fenster, Ränder, Weiterschreiben), zuletzt gezeigte Seite je Notiz, Zählung der Fundstellen in der Notiz, Fläche des Whiteboards (Kacheln, Zuordnung der Striche, Ausschnitt, kleine Übersicht, Muster, Schrittfolge für Rückgängig), Mindmap (Knoten, Baum, Anordnung, Verbindungen, Ablage der Knoten), Zeichnen lernen (Vorlagen, Prüfung, Geometrie, Übungsstand, eigene Vorlagen aus einem Ordner: `OwnTemplates`); seit 0.6: Fortsetzen (`ResumePoint`), Regelwerk der Berührungen (`TouchGuard`, `PageTurn`), Abstände der Abfrage (`PollPlan`), Seite herauslösen (`PageTransfer`), Erkennung mit Lesarten und Rang (`RecognizedReadings`), PDF-Dokumente mit Übertragung in Stücken und Kopie auf dem Gerät (`PDFStore`, `FileTransfer`), Formen (`ShapeElement`), Notizzettel (`StickyNote`) | nur Foundation und CoreGraphics |
| Erscheinungsbild | `Pakete/WerkDesign/` | Farben, Abstände, Rundungen, Bewegungen, schwebende Flächen, Bausteine der „…werk“-Apps | nur SwiftUI |

Der Kern kennt keine Oberfläche; Zeichnungen sind für ihn undurchsichtige Daten. `WerkDesign` enthält keine Texte und keine App-Logik und soll von anderen Apps der Familie übernommen werden können. Andere Projekte der Familie werden von hier aus nicht verändert.

### Ordner der App

| Ordner | Inhalt |
|---|---|
| `App/` | Einstieg, `AppModel` (Ablage bereit / nicht erreichbar), `AppInfo`, `LockModel` (Sperre je Gerät) |
| `Dienste/` | `StorageLocation` (Ordnerwahl, Lesezeichen), `OwnTemplateFolder` (Ordner für eigene Vorlagen, Lesezeichen je Gerät, seit 0.4), `LibraryService` (Akteur vor der Ablage), `NoteWatcher` (beobachtet den Ordner des geöffneten Dokuments), `SyncSetup` und `SyncProbeModel` (Abgleichprotokoll und Abgleichprüfung), `DrawingMerger`, `TextRecognizer`/`SearchIndexer`, `PickedImage` (ein Bild aus Fotos oder Dateien wählen), `DeviceAuthenticator` (Face ID, Touch ID, Gerätecode), `ErrorText`; seit 0.6: `ResumeStore`, `BackgroundKeeper`, `StorageGate` (Fortsetzen, Hintergrund), `PollClock`, `MetricLog`, `StrokeReader` (Erkennung aus den Strichen), `LimitedWork` (wartende Arbeiten mit Grenze) |
| `Bibliothek/` | `LibraryModel`, `LibraryView` (Spalten auf dem iPad, Stapel auf dem iPhone), Seitenleiste, Raster, Karten, Formulare, `NoteAppendViews` (lose Notiz einem Notizbuch hinzufügen: Ziehen, Auswahl, Hinweis mit „Rückgängig“, seit 0.5) |
| `Editor/` | `NoteEditorModel`, `NoteEditorView`, `PageCanvasView` (PencilKit-Fläche über dem Blatt), `PageElementsView` (Textfelder, Bilder), `PageRenderer`/`PDFExporter`, `ToolboxStore`, `PenToolbar`, `PenRing`, `EditorBars`, `PageOverview`, `EditorInsertion`, `ShapeAssist`, `ShapeHold` (Formenerkennung vor dem Abheben für Blatt, Fläche und Schreibstreifen, seit 0.5), `InkGauge` (Maß echter Striche je Stift für Form und Originalstrich, seit 0.5.1), `InkMapping`, `PDFSupport`, `InkSelectionView`/`InkSelectionController` (eigene Auswahl von Handschrift für Blatt und Fläche, seit 0.4), `SearchHighlight` (Fundstellen und Suchleiste der Notiz), `ColorChooser` (Farbe des Farbspeichers ersetzen), `RecognizedText` (Blatt „Erkannter Text“ für Notiz und Whiteboard); Aufträge: `AssignmentBoard`, `AssignmentMarksView`, `AssignmentPainter`, `AssignmentChoice`, `AssignmentWindow`, `AssignmentListView`, `AssignmentBookView`/`AssignmentBookPainter` (Auftragsliste als erste Seite); Lupenleiste: `LensStore`, `LensFrameView`, `LensStripView`, `LensPanel`; seit 0.6: `HandGuard` (Handballenschutz für Blatt, Fläche, Streifen und Üben), `PagedDocument` (gemeinsame Seitenleiste von Notiz und PDF), `ShapeBar` (Formen mit Füllung), `SlipBoard`, `SlipsView`, `SlipBar` (Notizzettel), `ContentPopHold` (Zurück-Geste anhalten) |
| `Flaeche/` | Whiteboard und Fläche der Mindmap: `BoardModel` (Ausschnitt, Kacheln, Elemente, Speichern, Zusammenführen, Rückgängig-Folge), `BoardCanvasView`/`BoardCanvas` (PencilKit-Fläche in festen Koordinaten), `BoardEditorView`, `BoardMinimapView`, `BoardMiniature` (Miniatur der kleinen Übersicht), `BoardInk`, `BoardRenderer` (Vorschaubild, PDF) |
| `Mindmap/` | `MindModel` (Knoten, Auswahl, Bearbeiten, Rückgängig), `MindSheetView` (Knoten über der Fläche), `MindBar` (Leiste am gewählten Knoten), `MindPainter` (Knoten und Verbindungen für Ansicht, Vorschaubild und PDF) |
| `Zeichnen/` | Zeichnen lernen: `vorlagen.json` (die Vorlagen als Daten), `SketchModel` (Katalog, Übungsstand), `SketchBrowserView` (Gruppen, Raster, Auswahl der Symbole), `SketchPracticeView` (Schritt für Schritt, Durchpausen, Frei üben), `SketchSupport` (Zeichnen der Vorlagen, Umsetzen in Striche); eigene Vorlagen (seit 0.4): `OwnSketchModel` (Katalog aus dem Ordner, Vorschaubilder im Cache des Geräts), `OwnSketchViews` (Rubriken, Raster, Üben); `PracticePens` (eigene Stiftleiste beim Üben, Rückgängig-Folge des Zeichenfelds, seit 0.5) |
| `PDF/` | Dokumentart „PDF“ (seit 0.6): `PDFFiles` (hinzufügen, übertragen), `PDFSource` (ein Dokument je Datei, abseits des Hauptthreads), `PDFReaderModel`, `PDFPageView`, `PDFReaderView`, `PDFWorkBar`, `PDFAttachments` (Dokument der „PDF als Seiten“) |
| `Ansichten/` | Wurzelansicht, Papier, Einstellungen, „Über Schreibwerk“, `LockCover` (Sperransicht und Abdeckung), `LoadingCover` („Wird geladen …“), `SyncProbeView` (Abgleichprüfung) |

### Dateiformat (Version 1)

```
<Ablage>/schreibwerk.json                 Kennung und Formatversion
<Ablage>/Ordner/<UUID>.json               ein Ordner der Bibliothek
<Ablage>/Notizen/<UUID>/notiz.json        Beschreibung der Notiz, Seitenreihenfolge
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/    seite.json, zeichnung.data, text.txt, vorschau.jpg,
                                          rahmen.json (Lage der erkannten Wörter, seit 0.2)
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/Auftraege/<UUID>.json   ein Auftrag (seit 0.2)
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/lesarten.json          weitere Lesarten, Erkennung und Version (seit 0.6)
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/Formen/<UUID>.json      eine Form mit Füllung (seit 0.6)
<Ablage>/Notizen/<UUID>/Seiten/<UUID>/Zettel/<UUID>.json      ein Notizzettel (seit 0.6); daneben .data, .txt, .rahmen, .lesarten
<Ablage>/Notizen/<UUID>/Anhaenge/<Name>   Bilder und PDF-Dateien
<Ablage>/Notizen/<UUID>/einband.jpg       Einbandbild eines Notizbuchs (seit 0.4)
<Ablage>/Flaechen/<UUID>/flaeche.json     Whiteboard oder Mindmap (seit 0.3): Beschreibung, belegter Bereich
<Ablage>/Flaechen/<UUID>/Kacheln/<x>_<y>/ zeichnung.data, kachel.json, text.txt, rahmen.json (Kachel von 1024 Punkt)
<Ablage>/Flaechen/<UUID>/Elemente/<UUID>.json   ein Textfeld oder Bild der Fläche
<Ablage>/Flaechen/<UUID>/Knoten/<UUID>.json     ein Knoten der Mindmap; daneben .data (Handschrift), .txt (erkannter Text),
                                          .jpg (Bild des Knotens, seit 0.4)
<Ablage>/Flaechen/<UUID>/Formen/<UUID>.json     eine Form der Fläche (seit 0.6); lesarten.json je Kachel, .lesarten je Knoten
<Ablage>/Flaechen/<UUID>/Anhaenge/<Name>, vorschau.jpg
<Ablage>/Dokumente/<UUID>/                PDF-Dokument (seit 0.6): dokument.json, datei.pdf, vorschau.jpg
<Ablage>/Zeichnen/<Kennung>.json          Übungsstand einer Vorlage (seit 0.3)
<Ablage>/Protokoll/<Gerätekennung>/<Tag>.log   Abgleichprotokoll, eine JSON-Zeile je Vorgang (seit 0.4)
<Ablage>/Protokoll/Proben/                Proben der Abgleichprüfung (seit 0.4)
```

Eine Datei je kleinster Einheit, damit zwei Geräte selten dieselbe Datei ändern. Papierkorb über `trashedAt`. Konfliktkopien des Cloud-Anbieters werden am Dateinamen erkannt und zusammengeführt (Zeichnungen strichweise, Beschreibungen nach jüngerem Stand). Jeder Dateizugriff läuft über `NSFileCoordinator`. Änderungen am Format brauchen eine neue Formatversion und müssen ältere Daten lesen können. Neues kommt nach Möglichkeit als zusätzliche Datei hinzu (so `rahmen.json` und `Auftraege/` in 0.2, Formatversion weiter 1): Eine ältere App übergeht solche Dateien und beschädigt nichts. Für `Flaechen/` und `Zeichnen/` (0.3) und für `Protokoll/`, `einband.jpg` und das Bild am Knoten (0.4) belegt das die Gegenprobe `Werkzeuge/Pruefung/altversion_pruefen.sh` mit dem Kern der Marken `v0.2`, `v0.3`, `v0.4` und `v0.5.1`; sie läuft in jedem Prüflauf mit. Version 0.5 ändert am Format nichts. Auch in 0.6 (`Dokumente/`, `Formen/`, `Zettel/`, Lesarten) bleibt die Formatversion 1; die Gegenprobe schließt alle neuen Dateien ein. Die Art `pdf` steht nur in `dokument.json`: Eine unbekannte Art in `notiz.json` oder `seite.json` könnte eine ältere App nicht lesen.

**Leseweg (seit 0.4):** Gelesen wird nur über `FileAccess`, aufgefrischt fest mit der höchsten Stufe (`RefreshLevel.highest`); die einzelnen Stufen gibt es nur in der Abgleichprüfung. „Fehlt“ darf nur gesagt werden, wenn der Ordner darüber aufgefrischt ist; alles andere ist „noch nicht geladen“ (`StorageError.notLoaded`) und führt zu „Wird geladen …“ und erneutem Versuch – nie zu leerem Inhalt und nie zu einem Schreiben. `exists` taugt nur als Vorauswahl vor einer genauen Prüfung. Ein Lesezugriff mit Frist läuft auf einem eigenen Thread. Wer neben `LibraryService` viele Dateien zugleich liest, nimmt `LimitedWork`, nicht `Task.detached` je Datei: Wartende Aufgaben belegen sonst alle Threads für Swift-Aufgaben, und jeder Zugriff läuft in seine Frist (seit 0.6).

**Zusammenführen und Entferntes (seit 0.5):** Zeichnungen werden strichweise zusammengeführt; dabei gilt: Was der Nutzer auf diesem Gerät entfernt hat (Rückgängig, Radierer, Auswahl), kommt durch kein Zusammenführen zurück – nicht aus dem eigenen früheren Stand, nicht aus einem veralteten Stand eines anderen Geräts, nicht aus einer Konfliktkopie. Das Gerät führt dazu einen Vermerk je Dokument und Einheit (`RemovalLedger`; Seite, Kachel, Knoten) außerhalb der Ablage (`Application Support/Entfernt`), der nach 90 Tagen verfällt. Angewandt wird er beim Zusammenführen, beim Auflösen einer Konfliktkopie und beim Laden. Ein dort neu geschriebener Strich kommt weiter an.

### Xcode-Projekt

- `Schreibwerk.xcodeproj`, ein Schema „Schreibwerk“. Ziele: App `Schreibwerk`, Frameworks `WerkDesign` und `SchreibwerkKern` (aus `Pakete/*/Sources`), Tests `SchreibwerkTests` (in der App gehostet), `SchreibwerkUITests`, `WerkDesignTests`, `SchreibwerkKernTests` (aus `Pakete/*/Tests`).
- Die Pakete haben zusätzlich ein `Package.swift` für die Wiederverwendung; gebaut und geprüft wird über das Projekt, damit alle Tests in einem Lauf laufen und die Abdeckung gemeinsam gemessen wird.
- Projektordner sind mit dem Dateisystem synchronisiert: Neue Dateien gehören ohne Eintrag in der Projektdatei zum Ziel ihres Ordners.
- App im Swift-5-Modus mit `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`; die Frameworks in Swift 6.
- Versionsnummern stehen in den Build-Einstellungen (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`); die Build-Nummer steigt mit jeder Version.
- `Konfiguration/Schreibwerk-Info.plist` ergänzt Schlüssel, die sich nicht über Build-Einstellungen setzen lassen.
- Die Frameworks werden beim Bauen nicht signiert (`CODE_SIGN_IDENTITY = ""`), sondern erst beim Einbetten in die App; sonst warnt das Archivieren („not stripping binary because it is signed“). Die Einstellungen auf Projektebene folgen der Projektvorlage von Xcode, damit Xcode kein „Update to recommended settings“ meldet.

## 4. Konzeption – tragende Entscheidungen

- **PencilKit als Zeichenfläche**, darüber eigene Stiftleiste und eigene Funktionen. Zeichnungen liegen in Seitenkoordinaten; die Fläche ist immer hell, sonst färbt das System Tinten um.
- **Eine Seite zur Zeit**, Blättern über die Seitenleiste, die Seitenübersicht oder (seit 0.6) mit dem Finger durch Ziehen über den Blattrand. Die Seitenleiste liegt auf dem iPad unter der Stiftleiste, auf dem iPhone unten.
- **Elemente (Textfelder, Bilder) liegen unter der Handschrift**; zum Bearbeiten kommen sie im Modus „Textfelder, Bilder und Formen“ nach oben (auf dem iPhone immer).
- **Speichern** kurz verzögert nach jeder Änderung, spätestens alle 15 Sekunden, sofort beim Blättern, Schließen und Wechsel in den Hintergrund. Die Seitenbeschreibung gilt sofort im Speicher und wird nacheinander geschrieben.
- **Formenerkennung** nur, wenn der Stift am Strichende ruht (0,45 s). Seit 0.5 wird noch vor dem Abheben umgewandelt: Der laufende Strich von PencilKit wird verworfen, die Form leuchtet kurz auf und folgt dem Stift bis zum Abheben (Linie und Pfeil mit dem Ende, geschlossene Formen in Größe und Drehung um ihre Mitte). „Rückgängig“ bringt den Originalstrich zurück (aus den mitverfolgten Berührungen), ein zweites Mal nimmt auch ihn. Am Lineal wird erst nach dem Abheben umgewandelt. Gilt auf Blatt, Fläche und im Schreibstreifen der Lupe. Seit 0.5.1: Die Form bekommt nie die Breite des Werkzeugs, sondern Größe und Deckkraft echter Striche desselben Stifts (`InkGauge`; PencilKit rechnet die Breite je Tinte anders um) – wer Striche selbst baut, nimmt das Maß von dort. Geschlossene Formen: Rechteck, Ellipse und Dreieck werden angepasst, die beste gewinnt, sonst bleibt der Strich; bis 12 Grad Schräglage wird gerade gerichtet, darüber bleibt die Lage. Ein Hinweis erscheint einmal je Gerät beim ersten Einschalten und nimmt keine Berührung an.
- **Stiftleiste je Gerät** in den Einstellungen des Geräts, nicht in der Ablage.
- **Suche:** Handschrift erkennt das Gerät im Hintergrund (seit 0.6 ab iOS und iPadOS 27 aus den Strichen, sonst Vision), nur für Seiten ohne abgelegten Text; das Ergebnis liegt als `text.txt` bei der Seite. Alle Suchwörter müssen vorkommen; Vergleich ohne Groß-/Kleinschreibung und Akzente.
- **Die Zurück-Geste über der Inhaltsfläche ruht**, wo waagerecht gezogen wird – Blatt, Whiteboard, seit 0.6 auch Zeichenfeld beim Üben und PDF-Seite; sonst schließt ein waagerechter Strich, woran gearbeitet wird. Neue Flächen dieser Art rufen `setContentPopGesture` wie die vorhandenen (`ContentPopHold`).
- **Nur eine Änderung der Breite passt das Blatt neu ein**; die Tastatur lässt Zoom und Ausschnitt stehen, ein gewähltes Element bleibt sichtbar.
- **Bedienungshilfen:** Die PencilKit-Fläche gibt Unteransichten nicht weiter; `PageCanvasView` nennt Textfelder, Bilder, Griffe, Zeichen der Aufträge und den Rahmen der Lupe selbst.
- **Geöffnete Notiz und andere Geräte:** Der Editor beobachtet den Ordner der Notiz, schreibt nur über den Stand, den er kennt, und führt sonst zusammen (Handschrift strichweise, Elemente je Element). Fremde Striche erscheinen erst in einer Schreibpause.
- **Fundstellen:** Die Erkennung legt die Lage der Wörter als `rahmen.json` ab; markiert wird in der Handschrift das ganze Wort.
- **Aufträge:** eine Datei je Auftrag bei der Seite; unbekannte Felder bleiben beim Schreiben erhalten. Erfasst wird über einen langen Druck (0,5 s), der die runde Stiftpalette an der Stelle öffnet; der dabei entstandene Punkt wird verworfen.
- **Lupenleiste:** Der Schreibstreifen besteht aus zwei PencilKit-Flächen – eine zeigt das Fenster, die andere als „Feld“ schon das nächste; so läuft ein im Feld begonnener Strich ohne Sprung weiter. Jede Änderung aus dem Streifen wird ein Schritt der Rückgängig-Folge des Blatts; es gibt nur diese eine. Die Rechenregeln liegen im Kern (`Lens`). Die Flächen des Streifens bekommen immer neu aufgebaute Zeichnungen (seit 0.5, SW-47): Sonst bringt PencilKit dort Zurückgenommenes mit dem nächsten Strich wieder.
- **Lupenfenster (seit 0.5):** Der Finger verschiebt das Fenster auch im Inneren – nur wenn „Mit dem Finger zeichnen“ aus ist; der Stift schreibt im Inneren und verschiebt am Rand. Solange der Stift schreibt, fasst keine weitere Berührung das Fenster. Für Bedienungshilfen gibt es vier Aktionen zum Verschieben.
- **Auftragsliste als erste Seite (seit 0.3):** Notizbücher beginnen mit einer erzeugten Seite „Aufträge“ – seit 0.6 nur, wenn es einen Auftrag gibt. Sie ist keine Seite der Ablage, zählt nicht mit und lässt sich nicht beschreiben; derselbe Zeichner dient Blatt, Miniatur und PDF.
- **Suche in der Notiz (seit 0.3):** Die Suchleiste des Editors zählt die Fundstellen über alle Seiten und wechselt im Kreis; beim Tippen wird nicht geblättert. Ein Tipp auf das Blatt beendet die Suche.
- **Je Gerät gemerkt, nicht in der Ablage (seit 0.3):** die zuletzt gezeigte Seite je Notiz (`PageMemory`), der Farbspeicher (er gilt für Stifte und Textfelder), der Schalter „Auftragsliste im PDF“.
- **Whiteboard (seit 0.3):** eine PencilKit-Fläche in festen Koordinaten, abgelegt in Kacheln von 1024 Punkt. Ein Strich wird nicht zerschnitten; er gehört zur Kachel seines ersten Punkts, `kachel.json` nennt die Reichweite. Geladen wird, was im Ausschnitt und knapp daneben liegt; mehrere Kacheln kommen in einem Zug auf die Fläche (`batch`). Eigene Rückgängig-Folge (`StepHistory`), weil Kacheln kommen und gehen.
- **Mindmap (seit 0.3):** nutzt die Fläche des Whiteboards; eine Datei je Knoten. Die Anordnung rechnet der Kern, von Hand verschobene Äste behalten ihren Platz. „Rückgängig“ gibt es für Knoten auch auf dem iPhone.
- **Zeichnen lernen (seit 0.3):** ausschließlich eigene Vorlagen aus Grundformen, als Daten in der App (`vorlagen.json`), geprüft von `Werkzeuge/Zeichnen/vorlagen_pruefen.py`. Nichts aus fremden Sammlungen, auch nicht abgewandelt. Es wird nicht bewertet; „Geübt“ setzt der Nutzer. Symbole werden echte Striche des gewählten Stifts und sind ein Schritt der Rückgängig-Folge.
- **Eigene Vorlagen (seit 0.4):** Der Ordner für eigene Vorlagen gilt je Gerät und liegt außerhalb der Ablage; gemerkt wird er als Lesezeichen in den Einstellungen des Geräts. Schreibwerk liest daraus und ändert nichts. Die Kennung einer Vorlage entsteht aus Rubrik und Dateiname, damit der Übungsstand (`Zeichnen/<Kennung>.json` in der Ablage, wie bei den eingebauten) auf jedem Gerät zur selben Vorlage gehört. Vorschaubilder liegen im Cache des Geräts.
- **Whiteboard, Mindmap und andere Geräte (seit 0.4):** Whiteboard und Mindmap gleichen wie die Notiz laufend ab (Beobachter auf dem Ordner und Vergleich der Stände); fremde Striche erscheinen erst in einer Schreibpause, eigene ungespeicherte Änderungen gehen nie verloren. Wird das Dokument woanders gelöscht, schließt es sich mit einer Meldung – außer es wurde hier gerade geändert, dann bleibt es erhalten.
- **Bibliothek und andere Geräte (seit 0.4):** Neu gelesen wird beim Start, im Vordergrund, beim Ziehen, nach dem Schließen eines Dokuments und regelmäßig über einen Vergleich der Stände. Auffrischen: Auflisten immer, einzelne Dateien bei Bedarf, Gezeigtes bei jedem Durchgang, der Rest reihum.
- **Rückgängig-Folgen (seit 0.5):** Wo Schreibwerk eine Zeichnung selbst setzt, bekommt die PencilKit-Fläche eine neu aufgebaute Zeichnung, oder Schreibwerk führt die Folge selbst (Whiteboard: `StepHistory`; Zeichenfeld beim Üben: `SnapshotHistory`). Die Folge von PencilKit darf nach einem Setzen von außen nicht weiterbenutzt werden.
- **Lose Notiz einem Notizbuch hinzufügen (seit 0.5):** Alle Seiten kommen als Kopien mit neuen Kennungen ans Ende des Notizbuchs, mit eigenem Papier und allem Inhalt; erst danach geht die Notiz in den Papierkorb. Ohne Rückfrage, umkehrbar über den Hinweis („Rückgängig“). Bei unvollständig geladenem Stand wird nichts geschrieben.
- **Einbandbild (seit 0.5):** eingepasst, nie beschnitten; die freie Fläche zeigt die Einbandfarbe.
- **Stiftleiste beim Üben (seit 0.5):** dieselbe Ansicht wie in den Notizen mit einer Auswahl von Knöpfen, aber ein eigener Speicher je Gerät (`toolbox.practice`). Er beginnt als Kopie der Stiftleiste der Notizen und ist danach unabhängig – in beide Richtungen, auch bei den Farben. Auf dem iPhone zeichnet immer der Finger.
- **Abstände der Abfrage (seit 0.6):** im Kern (`PollPlan`): 3, 15 und 30 Sekunden für Dokumente, 10, 30 und 60 für die Bibliothek, je nach letzter fremder Änderung und Stromsparmodus. Beim Schreiben ruht die Abfrage. Eine Meldung des Beobachters prüft sofort. Texterkennung und Vorschaubilder laufen nur in Schreibpausen.
- **Hand, Finger und Stift (seit 0.6):** Welche Berührung was darf, entscheidet der Kern (`TouchGuard`); die App meldet Berührungen und führt aus. Unterschieden wird nach Berührungsart in den Gesten, nie im `hitTest` – dort steht noch nicht verlässlich fest, ob Finger oder Stift aufsetzt. Neue Gesten auf Blatt oder Fläche fragen `HandGuard`. Der Simulator meldet je Gerätemodell eine feste, erfundene Auflagefläche; `HandTouch` wertet sie dort nicht aus. PencilKit führt zwei Zeichengesten, nennt aber nur eine: Wer einen Strich abbricht, nimmt `cancelInput` (`PageCanvasView`), nicht `drawingGestureRecognizer` allein.
- **Fortsetzen und Hintergrund (seit 0.6):** Was offen ist, merkt das Gerät laufend. Im Hintergrund beginnt kein Zugriff auf die Ablage; alle Zugriffe gehen über `LibraryService` und das Tor (`StorageGate`).
- **Erkennung (seit 0.6):** `text.txt` bleibt der wahrscheinlichste Text; weitere Lesarten dienen nur der Suche. Ein Gerät mit schlechterer Erkennung überschreibt kein besseres Ergebnis derselben Handschrift.
- **PDF-Dokumente (seit 0.6):** nur ansehen. Die Datei steht nie ganz im Speicher; gezeigt wird eine Kopie auf dem Gerät. Je Datei gibt es ein `PDFDocument`, auch für „PDF als Seiten“.
- **Formen mit Füllung (seit 0.6):** hinter der Handschrift, unter Textfeldern und Bildern. Im Speicher ein Element, in der Ablage eine eigene Datei; `seite.json` nennt sie nicht. Es gibt „Rückgängig“ (nur der Unterschied, fremde Formen bleiben).
- **Notizzettel (seit 0.6):** liegen über allem auf dem Blatt und haben eigene Handschrift. Eine einzige PencilKit-Fläche (`SlipPen`) wird beim Aufsetzen auf den berührten Zettel gelegt; ihre Schritte stehen in der Rückgängig-Folge des Blatts. Nicht auf Whiteboard, Mindmap, PDF-Dokument und Auftragsliste.
- **Sperre:** je Gerät, über die Anmeldung des Geräts; kein eigenes Kennwort. Startargumente für Tests wirken nur in Debug-Bauten.

Begründungen und Einzelheiten je Version stehen in den Entwicklungsdokumentationen.

## 5. Regeln für die Arbeit

### Quelltext

- Bezeichner englisch, Kommentare deutsch.
- Jede Datei mit Kopf: Dateiname, Projekt, Autorzeile, Datum, **Zweck**, gegebenenfalls Abgrenzung, **Abhängigkeiten**. Vorlage: jede vorhandene Datei.
- **Wer Striche selbst baut** (Formen, Symbole und alles Künftige), nimmt Größe und Deckkraft der Strichpunkte aus `InkGauge`, nie die Breite des Werkzeugs (`InkMapping.width`): PencilKit rechnet sie je Tinte anders um; ein solcher Strich ist in geringer Stärke unsichtbar und sonst zu dick (SW-48, SW-49, SW-63).
- Jede Funktion und jeder Initialisierer mit Beschreibung (`///`), Parameter und Rückgabe benannt. Prüfung: `python3 Werkzeuge/Doku/doku_pruefen.py` muss 0 Lücken melden.
- Keine Zugangsdaten, keine lokalen Pfade und keine Server-Interna in versionierten Dateien; solche Angaben gehören in nicht versionierte Dateien (`CLAUDE.local.md`, `Documentation/Intern/`).

### Texte der Oberfläche

- Schlüssel ist der deutsche Text. Englisch steht in `Werkzeuge/Texte/texte_en.json`; daraus erzeugt `python3 Werkzeuge/Texte/texte_erzeugen.py` die Datei `Schreibwerk/Localizable.xcstrings`. Die Katalogdatei nicht von Hand ändern. Dasselbe Werkzeug erzeugt `Schreibwerk/InfoPlist.xcstrings` (Texte der Info.plist) in der Schreibweise von Xcode, mit den Einträgen, die Xcode beim Bauen selbst ergänzt.
- `python3 Werkzeuge/Texte/texte_pruefen.py` findet Texte ohne Übersetzung. In lokalisierten Texten nur einfache Einsetzungen, keine verschachtelten Anführungszeichen.

### Tests

- Jede Funktion wird von Tests abgedeckt; Zeilenabdeckung mindestens 90 % – insgesamt und für jede einzelne Datei. Kernlogik entsteht testgetrieben, soweit sinnvoll.
- **Abdeckungsprüfung** (`Werkzeuge/Pruefung/abdeckung.py`): scheitert, wenn ein Lauf insgesamt oder eine einzelne Datei unter der Schwelle liegt oder wenn eine Funktion keinen Aufruf hat. Bewertet werden beide Simulatoren zusammen: Eine Funktion oder Zeile gilt als belegt, wenn sie in einem der Läufe lief (Lupenleiste und Stifteingabe laufen nur auf dem iPad). Ausnahmen stehen einzeln mit Begründung in `Werkzeuge/Pruefung/abdeckung_ausnahmen.json`; die Liste bleibt kurz, eine Ausnahme ohne Begründung oder ohne Bedarf lässt die Prüfung scheitern. Rückfallwerte in Ausdrücken (`a ?? b`) führt der Bericht als eigene Einträge; sie zählen nicht als Funktion und werden nur genannt (`--liste`).
- **Dialogverzeichnis** (`Werkzeuge/Pruefung/dialoge.json`): führt jeden Dialog – Blatt, Hinweis, Rückfrage, Popover, Kontextmenü, Menü, Datei- und Bildauswahl, runde Stiftpalette, Fenster der Aufträge – mit Fundstelle, Auslöser, allen Bedienelementen samt Wirkung und dem Oberflächentest, der sie belegt. Im Quelltext trägt jede Dialogstelle die Zeile `// Dialog: <Kennung>`. `python3 Werkzeuge/Pruefung/dialoge_pruefen.py` scheitert bei einem Dialog ohne Eintrag, einem Bedienelement ohne Test und einem Eintrag ohne Gegenstück im Quelltext. Belegt heißt: im Oberflächentest geöffnet, jedes Bedienelement einmal bedient und die Wirkung geprüft – auch „Abbrechen“ und das Schließen ohne Eingabe. Was der Simulator nicht bedienen kann, steht als Ausnahme mit Begründung im Verzeichnis und in der Prüfliste für echte Geräte. **Wer einen Dialog oder ein Bedienelement hinzufügt, ergänzt Verzeichnis und Test im selben Schritt.**
- Einzeltests mit Swift Testing (`@Test("deutscher Titel")`); verändernde Aufrufe nicht innerhalb von `#expect`. Oberflächentests mit XCTest.
- Oberflächentests starten die App mit `-UITestStorage fresh` (eigener leerer Ordner, Einstellungen des Geräts im Ausgangszustand, kein gewählter Ordner), auf Deutsch, das iPad im Querformat. Sie laufen auch auf dem iPhone; was den Stift braucht, wird dort übersprungen. Zustände, die sonst ein zweites Gerät herstellt (Notiz im Papierkorb, gelöschte Seite), stellen sie her, indem sie die Testablage von außen ändern (`DialogSupport.swift`).
- Fenster in Tests über `Support.window(size:)` anlegen (Szene der App).
- Oberflächentests gelten nur im Vollbild. Steht ein iPad-Simulator im Modus „Fenster-Apps“, erkennen die Tests das beim Start und führen Fehlschläge als erwartete Fehlschläge mit dieser Begründung (`expectFailuresInSmallWindow`).
- Geprüft wird auf einem iPad- und einem iPhone-Simulator (iPad Pro 13"; andere iPad-Größen deckt der Prüflauf nicht ab – bei Änderungen an Leisten, Fenstern oder Tastatur einzelne Oberflächentests zusätzlich auf einem 11-Zoll-iPad laufen lassen, quer und mit `TEST_RUNNER_HOCHFORMAT=1` vor dem Aufruf hoch):

```
xcodebuild test -project Schreibwerk.xcodeproj -scheme Schreibwerk \
  -destination 'platform=iOS Simulator,name=<Gerät>' \
  -enableCodeCoverage YES -resultBundlePath <Ergebnis.xcresult>
xcrun xccov view --report --json <Ergebnis.xcresult> > abdeckung.json
python3 Werkzeuge/Pruefung/abdeckung.py abdeckung.json 90
```

Mit beiden Läufen zusammen (je Lauf der Bericht und die Zeilendaten):

```
xcrun xccov view --archive --json <Ergebnis.xcresult> > zeilen.json
python3 Werkzeuge/Pruefung/abdeckung.py ipad.json ipad-zeilen.json iphone.json iphone-zeilen.json 90
```

Der ganze Prüflauf in einem Schritt – Dialogverzeichnis, Dokumentations- und Textprüfung, Tests auf beiden Simulatoren, Abdeckung über beide Läufe:

```
Werkzeuge/Pruefung/pruefen.sh "<iPad-Simulator>" "<iPhone-Simulator>" [Ergebnisordner]
```

Das Skript baut einmal, prüft zusätzlich das Release-Archiv auf Warnungen und lässt die beiden Simulatoren gleichzeitig laufen. Nie zwei Läufe gleichzeitig auf demselben Simulator.

### Dokumentation

- `Documentation/Schreibwerk_Gesamtkonzept.md` wird mit jeder Version fortgeschrieben (Stand, Architektur, Versionstabelle, bekannte Grenzen).
- Jede Version bekommt `Documentation/Schreibwerk_v<Version>_Entwicklungsdokumentation.md`: Inhalt der Version, Entscheidungen mit Begründung, Tests, bekannte Grenzen.
- Öffentliche Dokumente enthalten keine persönlichen Bezüge und keine lokalen Pfade.

### Versionen und Commits

- Arbeit in kleinen Versionsschritten; jede Version erst nach grünem Lauf auf iPad und iPhone, bestandener Dokumentations- und Textprüfung und geschriebener Entwicklungsdokumentation.
- Versionsmarken sind annotiert (`git tag -a v<Version>`), sonst überträgt `git push --follow-tags` sie nicht.
- **Committen ist in diesem Projekt grundsätzlich erlaubt** – Claude darf hier selbst committen, Marken setzen und übertragen. Diese Erlaubnis gilt ausschließlich für Schreibwerk und für kein anderes Projekt, auch nicht für andere Apps der „…werk“-Familie.
- **Löschen ist innerhalb dieses Projektordners erlaubt.** Außerhalb des Projektordners wird vor dem Löschen für jede einzelne Datei gefragt.

## 6. Wo was steht

| Frage | Ort |
|---|---|
| Ziel, Umfang, Architektur, Grundsatzentscheidungen | `Documentation/Schreibwerk_Gesamtkonzept.md` |
| Was sich je Version geändert hat und warum | `Documentation/Schreibwerk_v*_Entwicklungsdokumentation.md` |
| Dateiformat im Einzelnen | Entwicklungsdokumentation 0.0.2; Ergänzungen (`rahmen.json`, `Auftraege/`) in 0.2; `Flaechen/` und `Zeichnen/` in 0.3; `Protokoll/`, `einband.jpg` und Bild am Knoten in 0.4; `Dokumente/`, `Formen/`, `Zettel/` und Lesarten in 0.6 |
| Auftrag der Version 0.6.1 (liegt vor, in Arbeit) | `Documentation/Schreibwerk_v0.6.1_Auftrag.md` |
| Auftrag der zuletzt umgesetzten Version 0.6 | `Documentation/Schreibwerk_v0.6_Auftrag.md` |
| Stand je Zwischenschritt von 0.6, Ursachen von SW-56 und SW-63, Messwerte zu SW-65, Vergleich zu SW-41, Entscheidungen zur Bestätigung, Grenzen und Prüfliste | `Documentation/Schreibwerk_v0.6_Entwicklungsdokumentation.md` |
| Aufzeichnung der Beendigungsgründe auswerten | `Werkzeuge/Pruefung/protokolle_pruefen.py --werte` |
| Auftrag 0.5 | `Documentation/Schreibwerk_v0.5_Auftrag.md` |
| Nachtrag 0.5.1: Ursachen von SW-48 bis SW-50, Messwerte, Erkennen geschlossener Formen | Entwicklungsdokumentation 0.5, „Nachtrag 0.5.1“ |
| Stand je Zwischenschritt von 0.5, Ursache von SW-47, Entscheidungen zur Bestätigung, Grenzen und Prüfliste für echte Geräte | `Documentation/Schreibwerk_v0.5_Entwicklungsdokumentation.md` (Prüfliste ergänzt die aus 0.4) |
| Zusammenführen und Vermerk entfernter Striche | Entwicklungsdokumentation 0.5, „Schritt 0.4.1“, „Zusammenführen und Abgleich“ |
| Auftrag 0.4 | `Documentation/Schreibwerk_v0.4_Auftrag.md` |
| Stand je Zwischenschritt von 0.4, Entscheidungen, Grenzen und Prüfliste für echte Geräte | `Documentation/Schreibwerk_v0.4_Entwicklungsdokumentation.md` (Prüfliste ergänzt die aus 0.3) |
| Auswertung des Testabends vom 18.12.2026 (Abgleich) | Entwicklungsdokumentation 0.4, „Schritt 0.3.7“ |
| Leseweg, Abgleichprotokoll, Abgleichprüfung im Einzelnen | Entwicklungsdokumentation 0.4, „Schritt 0.3.2“ |
| Entscheidungsvorlage, falls der Abgleich in der Abnahme scheitert | `Documentation/Intern/` (nicht versioniert) |
| Auftrag 0.3 | `Documentation/Schreibwerk_v0.3_Auftrag.md` |
| Befunde aus dem Test von 0.3 | Entwicklungsdokumentation 0.3, „Test auf echten Geräten (16.12.2026)“ |
| Dialoge und ihre Oberflächentests | `Werkzeuge/Pruefung/dialoge.json` |
| Vorlagen von „Zeichnen lernen“ und ihre Prüfung | `Schreibwerk/Zeichnen/vorlagen.json`, `Werkzeuge/Zeichnen/vorlagen_pruefen.py` |
| Beispielbilder und Vorlagen zum Auftrag | `Documentation/Intern/` (nicht versioniert) |
| Offene Aufgaben über die laufende Version hinaus | Jira-Projekt „Schreibwerk“ (`SW`) |
| Rechner, Konten, Verteilung | `CLAUDE.local.md` (nicht versioniert) |
