# Schreibwerk v0.6.2 – Entwicklungsdokumentation

Stand: 29.12.2026. Version 0.6.2 (Build 17, Marke `v0.6.2`) ist die Version für den App Store nach `Documentation/Schreibwerk_v0.6.2_Auftrag.md`. Sie bringt **keine neuen Funktionen und keine Fehlerbehebungen**: neutrale Beschreibung des Projekts, Datenschutz-Manifeste für App und Kern, neue Vorführinhalte und Bildschirmfotos, Webseite auf dem Stand der App, Dokumente. Am Verhalten der ausgelieferten App ändert sich nichts; die Formatversion bleibt 1, es kommt keine Datei der Ablage hinzu.

**Befunde, die die Einreichung verhindern: keine** (Abschnitt „Vor der Einreichung“).

**Archiv:** Das signierte Release-Archiv entsteht über die Befehlszeile aus der Marke `v0.6.2`; von Hand ist dafür in Xcode nichts zu tun. Ein Probearchiv am geprüften Stand des Quelltexts war erfolgreich und trägt 0.6.2 (17).

Die Version ist im Simulator vollständig geprüft. Das Hochladen zu App Store Connect, der kurze Test auf echten Geräten, das Übertragen der Webseite und das Einreichen sind ein Vorgang der Abnahme (Prüfliste am Ende).

> **Nachtrag vom 29.12.2026:** Version 0.6.2 (Build 17) ist zu App Store Connect hochgeladen und bei Apple zur Prüfung eingereicht; die Webseite ist übertragen. Die „Entscheidungen zur Bestätigung“ dieses Dokuments sind bestätigt, mit einer Ausnahme: Nr. 11 des Auftrags (Bilder für das iPhone Duo mit 0.7) ist überholt, das iPhone Duo wird nicht unterstützt. Die Aussagen unten zum ausstehenden Hochladen und Übertragen beschreiben den Stand davor.

## Schritte

| Schritt | Inhalt | Stand |
|---|---|---|
| 1 | Neutrale Beschreibung des Projekts | fertig, übertragen |
| 2 | Datenschutz-Manifeste | fertig |
| 3 | Version, Build und Durchsicht vor der Einreichung | fertig |
| 4 | Vorführinhalte und Bildschirmfotos | fertig |
| 5 | Webseite (nicht versioniert, nicht übertragen) | fertig |
| 6 | Abschluss 0.6.2 | fertig |

## Schritt 1 – Neutrale Beschreibung des Projekts

Die Unterlagen beschrieben Schreibwerk an einzelnen Stellen als an einer bestimmten anderen App ausgerichtet und nannten deren Namen. Für die Veröffentlichung ist das Projekt neutral beschrieben. Der Name einer anderen App steht in keiner Datei dieses Stands, auch nicht in diesem Dokument.

### Geändert

| Datei | Stelle | Änderung |
|---|---|---|
| `CLAUDE.md` | Abschnitt 1, erster Absatz | neue Fassung nach dem Auftrag: Der Funktionsumfang folgt dem, was das Schreiben von Hand auf dem iPad braucht |
| Entwicklungsdokumentation 0.2 | Vergleich der App-Symbole | Der Name einer anderen App entfällt aus der Aufzählung, der Rest des Satzes bleibt |
| Gesamtkonzept | Spätere Versionen, gestrichene Funktionen | „Zeichenkurs mit Lektionen“ statt eines Kurses nach fremdem Muster |
| Auftrag 0.3 | runde Stiftpalette | „eine fremde Anordnung wird nicht übernommen“ |
| Entwicklungsdokumentation 0.3 | runde Stiftpalette | „Eine fremde Anordnung ist nicht übernommen“ |

Der Sinn der Sätze ist geblieben; entfallen ist nur der Bezug auf eine andere App. Unverändert sind die fachlichen Verwendungen derselben Wörter (der nachgebaute Originalstrich, Ordner „nach dem Vorbild von `Flaechen/`“, die Vorlagen von „Zeichnen lernen“) und die Regel, dass nichts aus fremden Apps oder Sammlungen übernommen wird.

### Suche

Der Name wurde den Suchbefehlen als Argument übergeben und in keiner Datei und keinem Skript abgelegt. Gesucht wurde ohne Rücksicht auf Groß- und Kleinschreibung, auch als Teil eines anderen Worts:

- Dateiinhalte im ganzen Projektordner einschließlich der nicht versionierten Teile (lokale Angaben, interne Unterlagen, Webseite), auch in Binärdateien; ohne `.git/` und `Werkzeuge/.venv/`
- dieselben Dateien in der Kodierung UTF-16 (String-Kataloge und Projektdateien können so abgelegt sein)
- Dateinamen und Ordnernamen
- `git grep -i` über den Arbeitsstand

Vor der Änderung: Treffer nur an den beiden bekannten Stellen. Nach der Änderung und am Endstand (Schritt 6): jeweils kein Treffer.

Dazu die Suche nach Wendungen, die Schreibwerk an einer anderen App ausrichten („Vorbild“, „Nachbau“, „nach Art von“, „wie in der App“, „angelehnt“, „orientiert“ und englische Entsprechungen), über Dokumente, Quelltext, Tests, Werkzeuge, Texte der Oberfläche und Webseite: Gefunden wurden die drei im Auftrag genannten Stellen und keine weitere. Die übrigen Fundstellen dieser Wörter sind fachlich gemeint und unverändert.

### GitHub

Mit `gh` durchgesehen: Beschreibung des Repositorys, Themen, Webseiten-Feld, Issues, Pull-Requests, Releases, Kommentare zu Commits und das Wiki. Der Name kommt nirgends vor; Issues, Pull-Requests, Releases und Wiki gibt es nicht. Nichts war anzupassen. Der Verlauf des Repositorys ist unverändert (Entscheidung 10 des Auftrags); ältere Stände und Marken behalten den bisherigen Text.

Der Stand ist gleich nach Schritt 1 übertragen worden.

## Schritt 2 – Datenschutz-Manifeste

### Stand bei Apple (nachgesehen am 28.12.2026)

Quelle: Apples Dokumentation der Schlüssel `NSPrivacyAccessedAPIType` und `NSPrivacyAccessedAPITypeReasons` („Privacy manifest files“, „Describing use of required reason API“), dazu TN3183. Die Listen der Schnittstellen und Begründungen stehen dort inzwischen bei den beiden Schlüsseln, nicht mehr im Artikel selbst. **Der Stand weicht von der Vorprüfung des Auftrags nicht ab.**

| Kategorie | Schnittstellen (Auszug) | Begründungen |
|---|---|---|
| Zeitstempel von Dateien | `creationDate`, `modificationDate`, `fileModificationDate`, `contentModificationDateKey`, `creationDateKey`, `stat`, `fstat`, `lstat`, `getattrlist` und Verwandte | `DDA9.1`, `C617.1`, `3B52.1`, `0A2A.1` |
| Zeit seit dem Systemstart | `systemUptime`, `mach_absolute_time` | `35F9.1`, `8FFB.1`, `3D61.1` |
| Speicherplatz | Schlüssel und Attribute für freien und gesamten Speicher, `statfs`, `statvfs` | `85F4.1`, `E174.1`, `7D9E.1`, `B728.1` |
| aktive Tastaturen | `activeInputModes` | `3EC4.1`, `54BD.1` |
| Einstellungen des Geräts | `UserDefaults` | `CA92.1`, `1C8F.1`, `C56D.1`, `AC6B.1` |

### Was die Programmteile nutzen

Festgestellt über die Suche im Quelltext und über die Symbole der Release-Bauten (`nm -u`, dazu die Namen der Objective-C-Nachrichten in der ausführbaren Datei), weil Apple je ausführbarer Datei prüft.

| Programmteil | Quelltext | Release-Bau |
|---|---|---|
| App | `UserDefaults` (69 Stellen in 33 Dateien), `systemUptime` (11 Stellen in 9 Dateien) | Klasse `NSUserDefaults`, Nachricht `systemUptime`; keine Schnittstelle für Zeitstempel |
| `SchreibwerkKern` | Zeitstempel von Dateien (9 Stellen in `FileAccess`, `DiskBackend`, `FileTransfer`) | `NSFileModificationDate`, `NSURLContentModificationDateKey`, `lstat` |
| `WerkDesign` | nichts | nichts |

Speicherplatz und aktive Tastaturen nutzt kein Programmteil.

### Die Manifeste

| Bundle | Datei | Kategorie | Begründung | Wofür |
|---|---|---|---|---|
| App | `Schreibwerk/PrivacyInfo.xcprivacy` | Einstellungen des Geräts | `CA92.1` | Einstellungen und Merker des Geräts, nur für die App selbst |
| App | | Zeit seit dem Systemstart | `35F9.1` | Zeit zwischen Ereignissen in der App (Speichern, Handballenschutz, Abfrage) |
| `SchreibwerkKern` | `Pakete/SchreibwerkKern/Sources/SchreibwerkKern/PrivacyInfo.xcprivacy` | Zeitstempel von Dateien | `C617.1` | Zeitstempel und Größe von Dateien der Standardablage im Container der App |
| `SchreibwerkKern` | | Zeitstempel von Dateien | `3B52.1` | dasselbe für den Ordner, den der Nutzer über die Dateiauswahl freigegeben hat |

Jedes Manifest nennt außerdem `NSPrivacyTracking` falsch, `NSPrivacyTrackingDomains` leer und `NSPrivacyCollectedDataTypes` leer: Die App erfasst keine Daten, das Abgleichprotokoll bleibt in der Ablage des Nutzers. `WerkDesign` hat kein Manifest, weil es keine begründungspflichtige Schnittstelle nutzt. Die App selbst spricht keine Schnittstelle für Zeitstempel an; ihr Manifest braucht diese Kategorie deshalb nicht.

Beide Dateien liegen in den mit dem Dateisystem synchronisierten Ordnern ihrer Ziele und kommen ohne Eintrag in der Projektdatei in die Bundles. Im Release-Bau liegen sie unter `Schreibwerk.app/PrivacyInfo.xcprivacy` und `Schreibwerk.app/Frameworks/SchreibwerkKern.framework/PrivacyInfo.xcprivacy`. Für die Wiederverwendung des Kerns als Paket nennt `Package.swift` das Manifest als Ressource.

### Prüfung auf Dauer

`Werkzeuge/Pruefung/datenschutz_pruefen.py` führt die Liste der Kategorien mit ihren Schnittstellen und Begründungen (mit dem Datum, an dem sie bei Apple nachgesehen wurde) und prüft je Programmteil:

- **Quelltext** (ohne Argument): Welche Kategorien nutzt der Quelltext, und begründet das Manifest sie? Kommentare und Inhalte von Zeichenketten zählen nicht. `.creationDate` und `.modificationDate` zählen nur als Schlüssel für Dateiattribute – `creationDate` gibt es auch an Strichen von PencilKit.
- **Release-Bau** (`--archiv <Schreibwerk.app>`): Liegen die Manifeste in App und Framework, sind sie gleich denen des Quelltexts, und begründen sie, was die Symbole der ausführbaren Dateien zeigen?

Die Prüfung scheitert bei einer benutzten, aber nicht begründeten Kategorie, bei einem fehlenden Manifest, bei einem unlesbaren (`plutil -lint`), bei einer unbekannten Kategorie oder Begründung und wenn `NSPrivacyTracking` nicht falsch ist oder die beiden Listen nicht leer sind. Eine begründete, aber nicht benutzte Kategorie ist ein Hinweis, kein Mangel. `pruefen.sh` ruft beide Formen auf: die erste bei den schnellen Prüfungen, die zweite nach dem Archivieren.

Belegt durch Gegenproben an einer Kopie: unbegründeter Speicherplatz und Dateiattribute in der App, `activeInputModes` in `WerkDesign` ohne Manifest, fehlendes Manifest des Kerns, unlesbares Manifest, falsche Begründung und `NSPrivacyTracking` wahr – jede wurde gemeldet. Kommentar, Zeichenkette und `creationDate` eines Strichs lösten nichts aus.

`altversion_pruefen.sh` läuft im Prüflauf zusätzlich gegen den Kern der Marke `v0.6.1`.

### Grenzen

- **Apples Prüfung beim Hochladen lässt sich am Rechner nicht belegen.** Sie steht in der Prüfliste (Meldung ITMS-91053).
- Die Suche im Quelltext kennt die Schnittstellen aus Apples Liste. Eine künftig hinzukommende Kategorie muss im Skript nachgetragen werden; das Datum der Liste steht dort.
- Im Release-Bau ist `systemUptime` nur als Name einer Nachricht zu erkennen, nicht als Symbol. Die Prüfung sucht deshalb zusätzlich nach den Namen der Nachrichten.

## Schritt 3 – Version, Build und Durchsicht vor der Einreichung

`MARKETING_VERSION` 0.6.2 und `CURRENT_PROJECT_VERSION` 17 stehen auf Projektebene und gelten für alle Ziele. Der Release-Bau trägt 0.6.2 (17) in App und Frameworks.

### Prüfläufe

Zwei vollständige Läufe am Stand von Schritt 3, beide am 28.12.2026:

| Lauf | Ergebnis |
|---|---|
| 1 | **nicht bestanden:** Auf dem iPad scheiterte `testDialogSyncProbe` („Der Schalter schaltet das Protokoll ein“). Alles Übrige bestanden. |
| 2 | **bestanden**, unverändert wiederholt: 952 Einzeltests und 87 Oberflächentests je Gerät ohne Fehlschlag (auf dem iPhone 26 übersprungen, dazu auf beiden Geräten die 7 Läufe für Bildschirmfotos); Zeilenabdeckung 98,4 % (iPad) und 97,4 % (iPhone) |

**Zum Fehlschlag im ersten Lauf:** Der erzeugte Tipp lag laut Testergebnis genau auf dem Schalter; die Bildschirmaufzeichnung zeigt danach keine Veränderung. Der Tipp ist also in der App nicht angekommen. Eine Nebenlast ist für diesen Zeitpunkt nicht bekannt. Mit demselben Bau bestand der Test danach 30 von 30 Wiederholungen (iPad allein 10, iPad und iPhone gleichzeitig je 10) und den zweiten Lauf. Das spricht für einen verlorenen Tipp im Simulator; **bewiesen ist es nicht**, und die Ursache ist nicht gefunden. Derselbe Test ist schon in 0.6.1 einmal gescheitert, damals mit Nebenlast erklärt. Scheitert er erneut, ist er als eigener Befund zu untersuchen.

**Abweichung vom vorgesehenen Ablauf:** Der Commit zu Schritt 3 entstand, bevor sein Prüflauf beendet war. Bestanden ist der zweite Lauf an genau diesem Stand; übertragen wurde bis dahin nichts.

### Vor der Einreichung

Durchsicht aus der Sicht von Apples Prüfung. Befunde werden berichtet und nicht behoben. **Kein Befund verhindert die Einreichung.**

Die Punkte 1 bis 3 sind an einem eigens angelegten, frischen iPad- und iPhone-Simulator durchlaufen (iPad Pro 13 Zoll und iPhone, iOS 27.2), mit der App ohne jeden Testschalter und auf Englisch; der Lauf dafür war ein vorübergehender Oberflächentest, der nicht Teil des Repositorys ist.

| Nr. | Punkt | Ergebnis |
|---|---|---|
| 1 | Erster Start auf einem frischen Gerät | Die Bibliothek erscheint sofort („All Notes“, „No notes yet“, Hinweis auf den Plus-Knopf), ohne Ordnerwahl und ohne Rückfrage. Ein Notizbuch lässt sich anlegen und öffnen; es liegt in der Standardablage der App. |
| 2 | Ohne Apple Pencil | „Mit dem Finger zeichnen“ ist auf einem frischen iPad eingeschaltet. Ein Strich mit dem Finger steht auf dem Blatt, „Rückgängig“ wird danach bedienbar. |
| 3 | Ausrichtungen | iPad: hoch, quer links, kopfüber, quer rechts – jeweils dreht die Anzeige, Blatt und Bibliothek sind vollständig und bedienbar. iPhone: hoch und beide Querformate; kopfüber bietet das iPhone nicht an (so in der Info.plist). |
| 4 | Begründung für Face ID | vorhanden in Deutsch und Englisch (`InfoPlist.strings` beider Sprachen im Bau) |
| 5 | „Über Schreibwerk“ | Version und Build kommen aus dem Bundle; der Release-Bau trägt 0.6.2 (17). Webseite, Support, Datenschutz (deutsch und englisch) und das Repository antworten (HTTP 200, 28.12.2026); die Domain der Kontaktadresse nimmt Post an. |
| 6 | Texte der Oberfläche | Kein Text bezeichnet die App als Test- oder Vorabversion. |

Beobachtungen ohne Folgen für die Einreichung:

- **„Testordner“:** Der Text ist die Bezeichnung der Ablage der Oberflächentests in den Einstellungen. Er ist in der ausgelieferten App nicht erreichbar, weil `TestArguments` außerhalb von Debug-Bauten nichts liefert, und bezeichnet nicht die App. Ebenso wenig die „Probe“ der Abgleichprüfung. Kein Text wurde geändert.
- **iPhone im Querformat:** In der Bibliothek liegt das Suchfeld des Systems am unteren Rand über der ersten Reihe und verdeckt deren Datumszeile, bis gerollt wird; im Editor liegt die Seitenleiste wie vorgesehen unten über dem Blatt. Beides ist bedienbar.
- **Die veröffentlichte Webseite** zeigt am 28.12.2026 noch den Stand vor 0.6 („Bald im App Store“). Sie wird in der Abnahme übertragen (Schritt 5).
- **Mac und Vision Pro** sind nicht durchgesehen; sie werden nach Entscheidung 8 des Auftrags nicht beworben.

## Schritt 4 – Vorführinhalte und Bildschirmfotos

Alle Bilder sind am 28.12.2026 neu entstanden: 48 für den App Store (acht Motive, zwei Sprachen, drei Gerätegrößen) und 18 für die Webseite (neun je Sprache). Sie sind nicht versioniert. Der Übersichtsbogen zeigt alle Bilder für den App Store auf einen Blick.

| Größe | Gerät | Bildpunkte |
|---|---|---|
| iPad 13 Zoll | iPad Pro 13-inch (M5), quer | 2752 × 2064 |
| iPhone groß | iPhone 18 Pro Max | 1320 × 2868 |
| iPhone mittel | iPhone 18 Pro | 1206 × 2622 |

### Vorführinhalte

Sie gibt es nur in Debug-Bauten und nur mit dem Testschalter für die Vorführablage.

- **Notizbuch „Garten“:** Hinter der Skizze des Beets liegt eine Form mit Füllung, neben der Überschrift ein Notizzettel mit eigener Handschrift. Der Zettel steht oben, weil das iPad im Querformat nur den oberen Teil des Blatts zeigt; am ursprünglichen Platz war er am unteren Rand abgeschnitten.
- **Whiteboard „Werkstatt“:** Hinter der Einkaufsliste liegt eine Form mit Füllung.
- **PDF-Dokument „Kräuterfibel“ / „Herb guide“** (`DemoBooklet`): sechs Seiten A4, von der App selbst gezeichnet, ohne Inhalte von Dritten. Die drei Zeilen mit den Punkten sind so gesetzt, dass sie auf dem iPad im Querformat vollständig im Bild stehen.

### Aufnahme

- `WebseitenbilderTests` hat ein achtes Motiv (`testPDF`). `bilder_ablegen.py` legt die Motive in der Reihenfolge des Auftrags ab und schreibt zusätzlich `pdf.webp`.
- `bilder_erzeugen.sh` legt nur ab, wenn alle sechs Durchgänge (drei Geräte, zwei Sprachen) bestanden sind.

| Lauf | Ergebnis |
|---|---|
| 1 | **nicht bestanden, nichts abgelegt:** Auf beiden iPhones scheiterte in beiden Sprachen `testMindmap`; beide Durchgänge auf dem iPad bestanden. |
| 2 | **bestanden**, alle sechs Durchgänge, 48 und 18 Bilder abgelegt |

**Ursache im ersten Lauf:** ein Fehler des Aufnahmetests, nicht der App. Mit dem zusätzlichen PDF-Dokument lag die Karte der Mindmap auf dem iPhone unter dem sichtbaren Bereich, und der Test suchte sie ohne zu rollen. Er rollt jetzt zur Karte (`card`).

### Durchsicht der Bilder

Jedes der 66 abgelegten Bilder ist angesehen: Handschrift vollständig, Vorschaubilder geladen, keine Platzhalter, keine persönlichen oder lokalen Angaben, kein deutscher Text der Inhalte oder der Oberfläche in den englischen Bildern (der Name der App bleibt), Seitenleiste auf dem iPad oben, die Suche findet ihr Wort zweimal in der Handschrift und hebt es hervor.

Eine Kleinigkeit ist so belassen: Auf dem iPhone verdeckt die Zoomleiste des Whiteboards die untere rechte Ecke der gelben Fläche hinter der Einkaufsliste. Text ist nicht verdeckt.

### Nachtrag aus dem Prüflauf

Der Prüflauf am Stand von Schritt 4 war **nicht bestanden**. Alle Tests waren grün, die Abdeckung beanstandete aber eine Funktion, die nie lief: Beim Schreiben des neuen Notizzettels verlangt der Kern eine Angabe, wie ein abweichender Stand zusammenzuführen wäre. Bei einem neuen Zettel gibt es keinen. Die eigene Funktion ist durch das gleichwertige `Optional.some` ersetzt; eine Ausnahme in der Abdeckungsprüfung war nicht nötig. Die Änderung hat einen eigenen Commit („Nachtrag zu Schritt 4“). Sie betrifft nur Debug-Bauten und ändert die Vorführinhalte nicht; die Bilder sind deshalb nicht neu aufgenommen.

## Schritt 5 – Webseite

Die Webseite liegt im Projektordner und ist nicht versioniert. **Sie ist nicht übertragen**; das gehört zur Abnahme.

- **Startseite, deutsch und englisch:** Notizbuch mit Formen mit Füllung, Notizzetteln, Handballenschutz in drei Stufen, Blättern mit dem Finger, Herauslösen und Hinzufügen von Seiten; Suche mit Erkennung aus den Strichen ab iOS und iPadOS 27; die Auftragsliste steht vorn, wenn es Aufträge gibt; Bibliothek mit PDF-Dokumenten und Fortsetzen nach einer Unterbrechung; „Dein Ordner“ nennt die Standardablage in der App und sagt, dass die Sperre keine Dateien verschlüsselt. „Zeichnen lernen“ bleibt der letzte Abschnitt.
- **Bekannte Fehler:** Die Seite verspricht nichts zum Zoomen auf dem Whiteboard (SW-86), zur runden Stiftpalette auf Notizzetteln (SW-89) und zum Bedienen der Stiftleiste mit dem Stift (SW-90).
- **Support:** „Wo liegen meine Notizen?“ war falsch – nach dem ersten Start liegen sie in der App, bis ein Ordner gewählt ist. Neu sind die Fragen zur Sperre und zum Abgleichprotokoll, letztere mit Verweis auf die Datenschutzerklärung. Die Voraussetzungen nennen jetzt auch das Schreiben mit dem Finger auf dem iPad.
- **Datenschutzerklärung:** einmal gegen den Quelltext gelesen (`SyncLog`, `SyncSetup`, `MetricLog`, `MetricSummary`, `HandGuard`, `SyncProbe`). Drei Aussagen waren unvollständig oder falsch und sind in beiden Sprachen berichtigt:
  1. *Ablageort:* Notizen liegen zunächst im Dokumentenordner der App, nicht von Anfang an in einem gewählten Ordner; PDF-Dokumente fehlten in der Aufzählung.
  2. *Berichte des Betriebssystems:* Neben Abstürzen und Hängern hält das Protokoll auch Berichte über hohe Prozessor- oder Schreiblast und langsame Starts fest (`MetricSummary.diagnostics`).
  3. *Gerätetyp:* Er kann auch „Mac“ lauten (`SyncSetup.model`), wenn die App auf einem Mac mit Apple-Chip läuft.
- **Nach der Freigabe:** Die fertige Fassung beider Startseiten liegt bei den internen Unterlagen. Sie gleicht der jetzigen bis auf den Knopf, der dort als Text auf die Seite der App im App Store führt, ohne Grafik von Apple. Bis zur Freigabe bleibt „Bald im App Store“ stehen.
- **Übriges:** `sitemap.xml` nennt für die geänderten Seiten das Datum 28.12.2026. `.htaccess`, `404.html` und das Impressum sind unverändert.

Geprüft: alle neun Seiten auf wohlgeformten Aufbau, vorhandene Ziele aller eigenen Verweise und Bilder, gleichen Aufbau beider Sprachen und darauf, dass nichts von fremden Servern geladen wird (0 Mängel). Alle neun Seiten sind in Chrome bei 1280 Punkt Breite angesehen, beide Startseiten zusätzlich bei 500 Punkt. In den ersten Aufnahmen der langen Startseiten fehlten Bilder, weil die Seite sie verzögert lädt und die Aufnahme schneller war; mit sofort geladenen Bildern (nur in einer Kopie für die Aufnahme) sind alle Bilder zu sehen. Nicht geprüft: Safari und echte Geräte; das gehört zu Punkt 4 der Prüfliste.

## Schritt 6 – Abschluss

### Prüflauf am Endstand

| Lauf | Stand | Ergebnis |
|---|---|---|
| 1 | Schritt 4 | **nicht bestanden:** Abdeckung, eine nie aufgerufene Funktion (Schritt 4, „Nachtrag aus dem Prüflauf“); alle Tests grün |
| 2 | Nachtrag zu Schritt 4 | **bestanden** (29.12.2026) |

Nach dem bestandenen Lauf sind nur noch Dokumente geändert worden. Seine Werte:

- **Einzeltests:** 953 je Gerät (397 Kern, 14 Erscheinungsbild, 542 App), kein Fehlschlag.
- **Oberflächentests:** 87 je Gerät, kein Fehlschlag; auf dem iPhone sind 26 davon übersprungen (was den Stift oder die Stiftleiste der Notizen braucht). Dazu auf beiden Geräten die 8 Läufe für Bildschirmfotos, die nur auf Anforderung laufen.
- **Abdeckung:** 98,4 % der Zeilen auf dem iPad, 97,4 % auf dem iPhone; 190 Dateien, keine unter 90 %; 5796 Funktionen, 10 ohne Aufruf und jede davon begründet ausgenommen (Liste unverändert).
- **Übrige Prüfungen:** Dialogverzeichnis in Ordnung (83 Dialoge, 320 Bedienelemente); Dokumentation 0 Lücken in 4170 Funktionen; Texte 449 von 449; 94 Vorlagen ohne Beanstandung; Datenschutz-Manifeste 0 Mängel in Quelltext und Release-Bau; Gegenprobe zum Dateiformat gegen 0.2, 0.3, 0.4, 0.5.1, 0.6 und 0.6.1 bestanden.
- **Release-Archiv:** ohne Warnung, ohne den Ausweis der Tests, mit den Manifesten in App und Kern.

`testDialogSyncProbe`, im ersten Lauf von Schritt 3 gescheitert, bestand in beiden Läufen.

### Namenssuche

Wiederholt wie in Schritt 1 beschrieben, über den ganzen Projektordner einschließlich der nicht versionierten Teile: kein Treffer in Inhalten, UTF-16-Fassungen, Datei- und Ordnernamen und mit `git grep`; ebenso keiner in den Commit-Nachrichten dieser Version. Als Gegenprobe fand dieselbe Suche den Namen „Schreibwerk“ wie erwartet.

### Dokumente

Gesamtkonzept, `README.md` und `CLAUDE.md` sind auf dem Stand von 0.6.2.

## Entscheidungen zur Bestätigung

Was der Auftrag offenließ, ist nach der Entscheidungsregel (Stabilität, Funktionalität, Bedienbarkeit) entschieden. Je Eintrag: gewählter Weg – verworfene Alternative – Grund.

### Schritt 2

1. **Die Prüfung der Manifeste sieht zusätzlich in den Release-Bau (Symbole und Namen der Nachrichten).** – Verworfen: nur das Vorhandensein der Dateien prüfen. – Apple prüft die ausführbare Datei; was nur eine Bibliothek oder ein Makro hineinbringt, zeigt der Quelltext nicht.
2. **Eine begründete, aber nicht benutzte Kategorie ist ein Hinweis, kein Mangel.** – Verworfen: den Prüflauf daran scheitern lassen. – Sie verhindert keine Einreichung.
3. **`Package.swift` nennt das Manifest des Kerns als Ressource.** – Verworfen: nur das Xcode-Projekt versorgen. – Wird der Kern als Paket wiederverwendet, fehlte das Manifest sonst.

### Schritt 3

4. **„Testordner“ bleibt unverändert.** – Verworfen: umbenennen. – Der Text bezeichnet nicht die App und ist in der ausgelieferten App nicht erreichbar.
5. **Der Oberflächentest der Durchsicht ist nicht Teil des Repositorys.** – Verworfen: aufnehmen. – Er startet die App ohne eigenen Testordner und würde auf einem benutzten Simulator in dessen Ablage schreiben.

### Schritt 4

6. **Das PDF der Vorführinhalte zeichnet die App bei jedem Füllen neu (`DemoBooklet`).** – Verworfen: eine fertige Datei mitliefern. – Im Quelltext ist nachvollziehbar, dass nichts von Dritten stammt, und die ausgelieferte App enthält keine zusätzliche Datei.
7. **Geleert werden in den Zielordnern des App Store nur Bilder mit Nummer, und erst, wenn alle Aufnahmen vollständig sind.** – Verworfen: den Ordner vor der Aufnahme löschen. – Nach einem abgebrochenen Lauf bleiben die bisherigen Bilder erhalten.

### Schritt 5

8. **PDF-Dokumente stehen als zweiter Teil im Abschnitt „Bibliothek“, mit eigenem Bild.** – Verworfen: ein neunter Abschnitt. – In der App liegen sie in der Bibliothek; ein eigener Abschnitt änderte Aufbau und Regal der Seite, die der Auftrag stehen lässt.
9. **Der Verweis zum App Store nennt kein Land (`apps.apple.com/app/id…`).** – Verworfen: je Sprache ein fester Länder-Store. – Apple leitet in den Store des Besuchers weiter.

### Aus dem Auftrag (Abschnitt 8)

Sie gelten, solange kein Widerspruch kommt:

- **Nr. 9:** zwei Manifeste (App und Kern) – verworfen: eines für alles.
- **Nr. 10:** Der Verlauf des Repositorys bleibt, wie er ist – verworfen: umschreiben.
- **Nr. 11:** Bilder für das iPhone Duo erst mit 0.7 – verworfen: jetzt. Überholt (29.12.2026): Das iPhone Duo wird nicht unterstützt.

## Bekannte Grenzen

- **Drei offene Fehler aus dem Test von 0.6.1**, vorgesehen für 0.7: Auf dem Whiteboard gelingt das Herauszoomen erst nach kurzem Hineinzoomen in derselben Geste (SW-86); die runde Stiftpalette lässt sich auf einem Notizzettel nicht aufrufen (SW-89); die Stiftleiste nimmt einen Tipp mit dem Stift oft nicht an, mit dem Finger schon (SW-90).
- **Das iPhone Duo wird nicht unterstützt** (entschieden am 29.12.2026); Bildschirmfotos dafür entstehen nicht.
- **Apples Prüfung beim Hochladen** ist am Rechner nicht zu belegen (Schritt 2, „Grenzen“).
- **Kein Test auf echten Geräten** mit diesem Build; er ist Teil der Abnahme. Am Verhalten der App hat sich gegenüber 0.6.1 nichts geändert.
- **Mac mit Apple-Chip und Apple Vision Pro** sind nicht getestet.
- **Akkuverbrauch (SW-65):** weiter offen, wird im Ganztageseinsatz geprüft.
- **Unverändert aus 0.6.1:** alles, was dort unter „Bekannte Grenzen“ steht.

## Prüfliste für die Abnahme

1. **Hochladen:** Organizer › „Schreibwerk 0.6.2 (17)“ › Distribute App › App Store Connect. Erwartet: kein Fehler; danach keine Nachricht von Apple über fehlende Begründungen (ITMS-91053).
2. **Build 17 über TestFlight auf iPad und iPhone:** Die App startet, die vorhandenen Notizen sind da. Eine Zeile schreiben, danach suchen; die Änderung kommt auf dem anderen Gerät an. „Über Schreibwerk“ zeigt 0.6.2 (17).
3. **Bildschirmfotos:** den Übersichtsbogen ansehen, deutsch und englisch.
4. **Webseite:** im Projektordner ansehen, deutsch und englisch, dann übertragen – vor dem Einreichen, weil der Eintrag im App Store auf Support und Datenschutz verweist.
5. **Nach der Freigabe:** die vorbereitete Fassung der beiden Startseiten übertragen und den Knopf einmal antippen.
