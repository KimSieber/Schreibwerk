# Schreibwerk v0.6.2 – Auftrag

Dieses Dokument ist der vollständige Auftrag für Version 0.6.2, die Version für den App Store. Sie bringt **keine neuen Funktionen und keine Fehlerbehebungen**. Ihr Inhalt: neutrale Beschreibung des Projekts, Datenschutz-Manifeste, neue Bildschirmfotos, Webseite auf dem Stand der App und die Dokumente.

Es gelten alle Regeln aus `CLAUDE.md` (Entscheidungsregel, Dokumentation, Tests, Texte, Versionen). Rechner-, konto- und gerätebezogene Angaben stehen in `CLAUDE.local.md`. Ausgangslage der Veröffentlichung: `Documentation/Intern/AppStore_Startpunkt.md`. Texte und Angaben des Store-Eintrags: `Documentation/Intern/AppStore/Store-Eintrag.md` (beide nicht versioniert).

## 1. Arbeitsweise für 0.6.2

- **Ein Durchgang ohne Rückfragen.** Entscheidungen nach der Entscheidungsregel treffen und in der Entwicklungsdokumentation begründen. Abschnitt 8 nennt die Entscheidungen, die schon getroffen sind.
- **Kims Anteil ist auf zwei Zeitpunkte begrenzt:**
  1. Start dieses Auftrags.
  2. Abnahme: Hochladen zu App Store Connect, kurzer Test auf iPad und iPhone, Übertragen der Webseite und Einreichen sind ein Vorgang.
- Schritte in dieser Reihenfolge:

| Schritt | Inhalt | Abschnitt |
|---|---|---|
| 1 | Neutrale Beschreibung des Projekts | 2 |
| 2 | Datenschutz-Manifeste | 3 |
| 3 | Version, Build und Durchsicht vor der Einreichung | 4 |
| 4 | Vorführinhalte und Bildschirmfotos | 5 |
| 5 | Webseite | 6 |
| 6 | Abschluss 0.6.2 | 7 |

- **Vorab:** Dieser Auftrag wird als erster Commit übernommen.
- **Commits und Marke:** ein Commit je Schritt, soweit der Schritt versionierte Dateien ändert; eine Marke `v0.6.2` (annotiert) nach dem Abschluss. **Übertragen (Push) wird gleich nach Schritt 1**, damit der öffentliche Stand die neutrale Beschreibung zeigt, danach wieder nach dem Abschluss.
- **Prüflauf:** `Werkzeuge/Pruefung/pruefen.sh` auf beiden Simulatoren, alle Prüfungen grün – nach Schritt 3 und noch einmal am Endstand nach Schritt 4, weil dieser Tests und Vorführinhalte ändert. Der Lauf der Bildschirmfotos und ein Prüflauf laufen nie gleichzeitig.
- **Keine Änderung am Verhalten der App:** Außerhalb von Abschnitten für Debug-Bauten ändert sich am Quelltext nichts außer Kommentaren (Schritt 1) und Versionsnummern (Schritt 3). Die einzige Ausnahme nennt Abschnitt 4.
- **Dateiformat:** Die Formatversion bleibt 1, es kommt keine Datei der Ablage hinzu. `altversion_pruefen.sh` läuft zusätzlich gegen `v0.6.1`.
- **Öffentliches Repository:** Commit-Nachrichten und öffentliche Dokumente nennen keine fremde App als Ausgangspunkt, keine persönlichen Bezüge und keine lokalen Pfade.
- **Lücken im Auftrag:** nach der Entscheidungsregel entscheiden, nicht nachfragen; jede solche Entscheidung kommt in die Entwicklungsdokumentation unter „Entscheidungen zur Bestätigung“, mit gewähltem Weg und verworfener Alternative.

## 2. Schritt 1 – Neutrale Beschreibung des Projekts

**Ausgangslage:** Die Unterlagen beschreiben Schreibwerk an einzelnen Stellen als an einer bestimmten anderen App ausgerichtet und nennen deren Namen. Für die Veröffentlichung wird das Projekt neutral beschrieben. Der Name steht absichtlich nicht in diesem Auftrag; er steht im Startprompt und heißt im Folgenden „der Name“.

**Bekannte Fundstellen des Namens (Stand 28.12.2026):**

- `CLAUDE.md`, Abschnitt 1, erster Absatz („Vorbild im Funktionsumfang ist die App …“)
- `Documentation/Schreibwerk_v0.2_Entwicklungsdokumentation.md`, in der Aufzählung beim Vergleich der App-Symbole

**Erwartet:**

- Der Name kommt im Projektordner nirgends mehr vor: nicht in versionierten Dateien, nicht in den nicht versionierten (`CLAUDE.local.md`, `Documentation/Intern/`, `Webseite/`), nicht in Dateinamen, Quelltext, Kommentaren, Tests, Werkzeugen und Texten der Oberfläche – ohne Rücksicht auf Groß- und Kleinschreibung, auch nicht als Teil eines anderen Worts.
- Er kommt auch in dem nicht vor, was mit 0.6.2 neu entsteht: Commit-Nachrichten, Text der Marke, Entwicklungsdokumentation, Abschlussbericht. Wo über diesen Schritt berichtet wird, heißt es „der Name einer anderen App“.
- `CLAUDE.md`, Abschnitt 1, erster Absatz, lautet künftig: „Schreibwerk ist eine Notiz-App für das iPad mit Apple Pencil, nutzbar auch auf dem iPhone. Der Funktionsumfang folgt dem, was das Schreiben von Hand auf dem iPad braucht; das Erscheinungsbild stammt aus der eigenen „…werk“-Familie. Texte, Grafiken, Lektionen und Sticker anderer Apps werden nicht übernommen.“
- In der Entwicklungsdokumentation 0.2 entfällt der Name aus der Aufzählung; der Rest des Satzes bleibt.
- **Alle Stellen, die Schreibwerk an einer anderen App ausrichten**, bekommen eine neutrale Fassung, auch wenn der Name dort nicht fällt. Bekannt: Gesamtkonzept („Zeichenkurs nach Vorbild“), Auftrag 0.3 und Entwicklungsdokumentation 0.3 (runde Stiftpalette: „Anordnung des Vorbilds“). Weitere selbst suchen (etwa „Vorbild“, „Nachbau“, „nach Art von“, „wie in der App“). Der Sinn der Sätze bleibt, nur der Bezug auf eine andere App entfällt.
- **Unverändert bleiben** die fachlichen Verwendungen dieser Wörter: der nachgebaute Originalstrich, „nach dem Vorbild von `Flaechen/`“, die Vorlagen von „Zeichnen lernen“. Unverändert bleibt auch die Regel, dass nichts aus fremden Apps oder Sammlungen übernommen wird.
- **GitHub:** Beschreibung, Themen und Webseiten-Feld des Repositorys sowie Titel und Texte von Issues, Pull-Requests und Releases mit `gh` durchsehen; kommt der Name vor, anpassen.

**Nicht Teil des Auftrags:** der Verlauf des Repositorys. Ältere Stände und Marken behalten den bisherigen Text; es wird nichts umgeschrieben und nichts mit Zwang übertragen.

**Prüfung, im Abschluss zu wiederholen:** Suche ohne Rücksicht auf Groß- und Kleinschreibung über den ganzen Projektordner ohne `.git/` und `Werkzeuge/.venv/` (Dateiinhalte, auch Binärdateien, und Dateinamen), dazu `git grep -i` über den Arbeitsstand: jeweils kein Treffer. Der Name wird der Suche als Argument übergeben und in keiner Datei und keinem Skript abgelegt.

## 3. Schritt 2 – Datenschutz-Manifeste

**Ausgangslage:** Im Projekt gibt es keine `PrivacyInfo.xcprivacy`. Die App nutzt Schnittstellen, für die Apple eine Begründung verlangt („required reason API“); ohne Manifest nimmt App Store Connect den Build nicht an oder mahnt ihn an (Meldung ITMS-91053).

**Vorgehen:**

1. **Apples aktuellen Stand nachschlagen** („Describing use of required reason API“, „Privacy manifest files“, TN3183): Kategorien, die Schnittstellen je Kategorie und die zulässigen Begründungen. Die Angaben unten sind der Stand der Vorprüfung vom 28.12.2026 aus Zweitquellen; weicht Apple ab, gilt Apple, und die Abweichung steht in der Entwicklungsdokumentation.
2. **Je Programmteil feststellen, was er nutzt** – App, `SchreibwerkKern`, `WerkDesign`: über die Suche im Quelltext und zusätzlich über die Symbole der Release-Bauten (`nm`), weil Apple je ausführbarer Datei prüft.
3. **Je Bundle, das eine solche Schnittstelle nutzt, ein Manifest:** für die App und für das Framework `SchreibwerkKern`; für `WerkDesign` nur, wenn es eine nutzt (erwartet: keine). Das Manifest muss im fertigen Bundle liegen, beim Framework in `Frameworks/SchreibwerkKern.framework`.

**Erwarteter Inhalt (Vorprüfung):**

| Bundle | Kategorie | Begründung | Wofür |
|---|---|---|---|
| App | `NSPrivacyAccessedAPICategoryUserDefaults` | `CA92.1` | Einstellungen und Merker des Geräts, nur für die App selbst |
| App | `NSPrivacyAccessedAPICategorySystemBootTime` | `35F9.1` | Zeit zwischen Ereignissen in der App (Speichern, Handballenschutz, Abfrage) über `systemUptime` |
| `SchreibwerkKern` | `NSPrivacyAccessedAPICategoryFileTimestamp` | `C617.1` | Zeitstempel und Größe von Dateien der Standardablage im Container der App |
| `SchreibwerkKern` | `NSPrivacyAccessedAPICategoryFileTimestamp` | `3B52.1` | dasselbe für den Ordner, den der Nutzer über die Dateiauswahl freigegeben hat |

- Zeigt die Prüfung der Symbole, dass auch die App selbst Schnittstellen für Zeitstempel anspricht, bekommt ihr Manifest dieselben beiden Begründungen. Dasselbe gilt sinngemäß für jede weitere Kategorie, die Suche oder Symbole zeigen (Speicherplatz, aktive Tastaturen).
- Jedes Manifest nennt außerdem: `NSPrivacyTracking` falsch, `NSPrivacyTrackingDomains` leer, `NSPrivacyCollectedDataTypes` leer. Die App erfasst keine Daten; das Abgleichprotokoll bleibt in der Ablage des Nutzers.
- Die Begründung für das Anzeigen von Zeitstempeln (`DDA9.1`) wird nicht gebraucht, solange die beiden oben greifen.

**Prüfung auf Dauer:** `Werkzeuge/Pruefung/datenschutz_pruefen.py` vergleicht je Programmteil die im Quelltext benutzten Kategorien mit dem Manifest. Die Liste der Schnittstellen je Kategorie steht im Skript, mit dem Datum, an dem sie bei Apple nachgesehen wurde. Die Prüfung scheitert bei einer benutzten, aber nicht begründeten Kategorie, bei einem fehlenden und bei einem unlesbaren Manifest (`plutil -lint`). Sie läuft in `pruefen.sh` mit; dort wird zusätzlich im Release-Archiv nachgesehen, dass die Manifeste in der App und im Framework liegen.

**Nicht am Rechner zu belegen:** Apples Prüfung beim Hochladen. Sie steht in der Prüfliste.

## 4. Schritt 3 – Version, Build und Durchsicht vor der Einreichung

- `MARKETING_VERSION` 0.6.2, `CURRENT_PROJECT_VERSION` 17, in allen Zielen.
- **Durchsicht aus der Sicht von Apples Prüfung.** Befunde werden in der Entwicklungsdokumentation unter „Vor der Einreichung“ berichtet und nicht behoben; ein Befund, der die Einreichung verhindert (Absturz, App ohne Stift nicht bedienbar), steht zusätzlich am Anfang des Dokuments und im Abschlussbericht.
  1. Erster Start auf einem frischen Gerät: Die App ist ohne Ordnerwahl benutzbar (Standardablage).
  2. Ohne Apple Pencil: Mit „Mit dem Finger zeichnen“ lässt sich auf dem iPad schreiben.
  3. iPad in allen vier Ausrichtungen, iPhone hoch und quer.
  4. Begründung für Face ID in Deutsch und Englisch vorhanden.
  5. „Über Schreibwerk“: Version und Build stimmen, alle Verweise führen zu erreichbaren Seiten.
  6. Kein Text der Oberfläche bezeichnet die App als Test- oder Vorabversion („Beta“, „Test“, „TestFlight“, „Vorschau“).
- **Einzige zulässige Änderung an Texten der Oberfläche:** ein Text nach Punkt 6 wird neutral gefasst, deutsch und englisch, mit Eintrag unter „Entscheidungen zur Bestätigung“.

## 5. Schritt 4 – Vorführinhalte und Bildschirmfotos

**Ausgangslage:** Die Bilder unter `Documentation/Intern/AppStore/` und `Webseite/assets/bilder/` sind vom 22.12.2026, also vor 0.6. Seitdem liegt die Seitenleiste auf dem iPad oben; Formen mit Füllung, Notizzettel und PDF-Dokumente sind neu. Alle Bilder entstehen neu. Es gelten die Vorgaben aus `Documentation/Intern/Schreibwerk_Bildschirmfotos_Auftrag.md` (Inhalte, Handschrift, keine personenbezogenen oder lokalen Angaben, Statusleiste, helles Erscheinungsbild, Vollbild).

**Acht Motive, in dieser Reihenfolge im App Store:**

| Nr. | Name (Webseite) | Name (App Store) | Inhalt |
|---|---|---|---|
| 01 | `notiz` | Notizbuch | wie bisher, dazu eine Form mit Füllung hinter der Handschrift und ein Notizzettel mit Handschrift |
| 02 | `suche` | Suche | wie bisher |
| 03 | `auftraege` | Auftraege | wie bisher |
| 04 | `whiteboard` | Whiteboard | wie bisher, dazu eine Form mit Füllung |
| 05 | `mindmap` | Mindmap | wie bisher |
| 06 | `bibliothek` | Bibliothek | wie bisher, dazu ein PDF-Dokument unter den Einbänden |
| 07 | `pdf` | PDF | **neu:** ein geöffnetes PDF-Dokument mit mehreren Seiten und Seitenleiste |
| 08 | `zeichnen` | Zeichnen | wie bisher |

- **Vorführinhalte** (`Schreibwerk/Vorfuehrung/`, nur in Debug-Bauten): um Form, Notizzettel und PDF-Dokument erweitern, deutsch und englisch. Das PDF erzeugt die App selbst aus eigenen Inhalten, mit Textebene; keine Datei und kein Bild Dritter.
- **Aufnahme:** `WebseitenbilderTests` bekommt den Lauf für das PDF-Dokument; `bilder_erzeugen.sh` und `bilder_ablegen.py` kennen das achte Motiv. Die Läufe laufen weiter nur auf Anforderung und verändern den regulären Prüflauf nicht.
- **Größen für den App Store** vor dem Erzeugen in Apples Hilfe („Screenshot specifications“) nachsehen und das Datum im Skript vermerken. Stand der Vorprüfung: iPad 13 Zoll 2752 × 2064, iPhone mit großer Anzeige 1320 × 2868, iPhone mit mittlerer Anzeige 1206 × 2622 – die mittlere ist die Pflichtgröße für das iPhone. PNG ohne Transparenz, sRGB.
- **Ablage:** `Documentation/Intern/AppStore/<de|en>/<ipad|iphone|iphone-pro>/NN-Name.png`. Die Zielordner werden vorher geleert, damit kein Bild mit alter Nummer liegen bleibt. Dazu der Übersichtsbogen `Uebersicht.png`.
- **Webseite:** dieselben Dateinamen wie bisher unter `Webseite/assets/bilder/<de|en>/`, dazu `pdf.webp`. Das Vorschaubild `vorschau.png` wird erneuert, wenn es einen Bildschirm der App zeigt.
- **Prüfung vor der Übergabe:** jedes Bild angesehen. Keine Platzhalter, keine personenbezogenen oder lokalen Angaben, englische Bilder ohne deutsche Texte, Seitenleiste auf dem iPad oben, die Texterkennung findet die Suchbegriffe, kein leeres Teilstück in der Handschrift.
- **Nicht in 0.6.2:** Bilder für das iPhone Duo. Apple verlangt sie nach heutigem Stand ab April 2027; sie sind für 0.7 vorzumerken (Entwicklungsdokumentation, „Bekannte Grenzen“).

## 6. Schritt 5 – Webseite

Die Webseite liegt in `Webseite/` und ist nicht versioniert. **Sie wird nicht übertragen**; das macht Kim.

**Schon erledigt (28.12.2026):** `datenschutz.html` und `en/privacy.html` sind ergänzt – Daten auf dem Gerät, vollständige Beschreibung des Abgleichprotokolls, Berichte von Apple, Kontakt. Diese Texte werden nicht neu geschrieben. Sie werden einmal gegen den Quelltext gelesen (`SyncLog`, `SyncSetup`, `MetricLog`, `MetricSummary`, `HandGuard`, `SyncProbe`); eine sachlich falsche Aussage wird in beiden Sprachen berichtigt und im Abschlussbericht genannt.

**Startseite (`index.html`, `en/index.html`) auf den Stand 0.6.2 bringen:**

- Notizbuch: Formen mit Füllung, Notizzettel mit eigener Handschrift, Handballenschutz in drei Stufen, blättern mit dem Finger, Seiten herauslösen und hinzufügen.
- Suche: Erkennung aus den Strichen ab iOS und iPadOS 27, weiterhin auf dem Gerät.
- Aufträge: „Auftragsliste vorn“ stimmt nicht mehr – die Liste steht vorn, wenn es Aufträge gibt.
- Bibliothek: PDF-Dokumente ablegen, ansehen und durchsuchen (mit dem neuen Bild); nach einer Unterbrechung geht es an derselben Stelle weiter.
- Dein Ordner: Die Sperre schützt den Blick in die App und verschlüsselt keine Dateien.
- Jede Aussage der Seite gegen die App prüfen. Nichts versprechen, was die bekannten Fehler berührt (Entwicklungsdokumentation 0.6.1, „Test auf echten Geräten“).
- Gestaltung, Aufbau und Tonfall bleiben; „Zeichnen lernen“ bleibt der letzte Abschnitt. Ob PDF-Dokumente ein eigener Abschnitt werden oder zur Bibliothek gehören, entscheidet die Entscheidungsregel.

**Support (`support.html`, `en/support.html`):** gegen die App prüfen, besonders „Wo liegen meine Notizen?“ (nach dem ersten Start in der Standardablage der App, bis ein Ordner gewählt ist). Ergänzen: eine Frage zur Sperre und eine zum Abgleichprotokoll mit Verweis auf die Datenschutzerklärung.

**Verweis zum App Store:** Bis zur Freigabe bleibt „Bald im App Store“ stehen. Für danach entsteht die fertige Fassung der beiden Startseiten unter `Documentation/Intern/Webseite_nach_Freigabe/` (`index.html`, `en/index.html`): gleich bis auf den Knopf, der dann als Verweis auf die Seite der App im App Store führt (Apple-ID der App in `CLAUDE.local.md`), als Text im Stil der Seite, ohne Grafik von Apple.

**Übriges:** `sitemap.xml` mit dem Datum der Änderung; `.htaccess` und `404.html` bleiben.

**Prüfung:** Alle Seiten sind wohlgeformt; jeder lokale Verweis und jedes Bild existiert; deutsche und englische Seite sagen dasselbe; keine Inhalte von fremden Servern; die Suche aus Schritt 1 findet auch hier nichts.

## 7. Schritt 6 – Abschluss 0.6.2 und Dokumente

- Prüflauf am Endstand grün, die Suche aus Schritt 1 ohne Treffer.
- `Documentation/Schreibwerk_v0.6.2_Entwicklungsdokumentation.md`: Inhalt je Schritt, Stand der Manifeste mit Quelle und Datum, „Vor der Einreichung“, Entscheidungen mit Begründung, „Entscheidungen zur Bestätigung“, bekannte Grenzen, Prüfliste. Unter den bekannten Grenzen stehen die drei offenen Fehler aus dem Test von 0.6.1; sie sind für 0.7 vorgesehen.
- `CLAUDE.md`, Gesamtkonzept und `README.md`: Stand, Marke, neue Prüfung (`datenschutz_pruefen.py`), „Wo was steht“.
- `CLAUDE.local.md`: Stand der Verteilung. `Documentation/Intern/AppStore_Startpunkt.md`: je Punkt, was erledigt ist und was bei Kim liegt.
- Marke `v0.6.2`, übertragen mit Marken.
- Aus dem Stand der Marke ein signiertes Release-Archiv, das in Xcode unter „Organizer“ erscheint („Schreibwerk 0.6.2 (17)“). Gelingt das ohne die Oberfläche von Xcode nicht, steht das am Anfang der Entwicklungsdokumentation, und Kim archiviert selbst aus der Marke.
- **Prüfliste für die Abnahme**, kurz gehalten, darin mindestens:
  1. Hochladen: Organizer › Distribute App › App Store Connect. Kein Fehler; danach keine Nachricht von Apple über fehlende Begründungen (ITMS-91053).
  2. Build 17 über TestFlight auf iPad und iPhone: startet, die vorhandenen Notizen sind da, eine Zeile schreiben, suchen, die Änderung kommt auf dem anderen Gerät an. „Über Schreibwerk“ zeigt 0.6.2 (17).
  3. Übersichtsbogen der Bildschirmfotos ansehen.
  4. Webseite im Ordner ansehen, deutsch und englisch, dann übertragen.
- **Abschlussbericht** am Ende der Sitzung: was entstanden ist, was nicht ging und warum, Befunde aus „Vor der Einreichung“, berichtigte Aussagen der Datenschutzerklärung.

## 8. Entscheidungen dieses Auftrags

Nr. 1 bis 8 sind mit Kim abgestimmt (28.12.2026). Nr. 9 bis 11 hat der Auftrag ergänzt; sie gelten, solange Kim nicht widerspricht, und kommen mit in die „Entscheidungen zur Bestätigung“.

| Nr. | Gewählt | Verworfen | Grund |
|---|---|---|---|
| 1 | Eingereicht wird 0.6.2; 1.0 folgt später | sofort 1.0 | nach einer 1.0 wäre 0.7 nicht mehr möglich |
| 2 | Keine Fehlerbehebung in 0.6.2; die drei offenen Fehler kommen mit 0.7 | vorher beheben | Fehler gibt es immer; die Veröffentlichung wartet nicht darauf |
| 3 | Die Veröffentlichung wartet nicht auf den Akkutest (SW-65) | warten | der Test läuft unabhängig |
| 4 | Alle Bildschirmfotos neu, acht Motive | nur die veralteten ersetzen | ein einheitlicher Stand |
| 5 | Webseite wird im Projektordner aktualisiert; Kim überträgt sie | Übertragen durch Claude Code | Zugang und Zeitpunkt liegen bei Kim |
| 6 | Datenschutzerklärung beschreibt das Abgleichprotokoll vollständig | nur die drei Ergänzungen aus dem Startpunkt | sie soll stimmen, nicht nur genügen |
| 7 | Neutrale Beschreibung, der Name einer anderen App entfällt überall | Nennung belassen | öffentliches Repository, Veröffentlichung |
| 8 | Angeboten für iPad und iPhone; der Mac wird nicht beworben | eigene Angaben für Mac und Vision Pro | dort nicht getestet |
| 9 | Zwei Manifeste (App und Kern) | eines für alles | Apple prüft je ausführbarer Datei |
| 10 | Verlauf des Repositorys bleibt, wie er ist | umschreiben | Marken und Prüfsummen blieben sonst nicht gültig; eigene Entscheidung von Kim |
| 11 | Bilder für das iPhone Duo erst mit 0.7 | jetzt | noch nicht verlangt |

## 9. Ausdrücklich nicht in 0.6.2

- SW-86, SW-89, SW-90 und alle übrigen Einträge für 0.7
- jede Änderung am Verhalten der App und am Dateiformat
- Umschreiben des Verlaufs
- Hochladen des Builds, Angaben in App Store Connect, Übertragen der Webseite, Nachziehen im Jira
