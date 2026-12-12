# Schreibwerk v0.0.1 – Entwicklungsdokumentation

Stand: 12.12.2026. Erste Version: Projektgerüst, Erscheinungsbild, erster Baustein des Kerns.

## Inhalt der Version

| Bereich | Neu |
|---|---|
| Projekt | `Schreibwerk.xcodeproj` mit App, zwei Framework-Zielen (WerkDesign, SchreibwerkKern) und vier Testzielen; gemeinsames Schema „Schreibwerk“ mit Abdeckungsmessung |
| Erscheinungsbild | Paket `WerkDesign`: Farbwerte, dynamische Farben, zwölf Kennfarben, Stufen für Abstände, Rundungen und Bewegungen, Flächen-Bausteine, Kreisknöpfe |
| Kern | Paket `SchreibwerkKern`: Lineaturen, Seitenformate und Berechnung der Papiermuster |
| App | Startansicht mit leerem Zustand, „Über Schreibwerk“ mit Version, App-Icon (vorläufig), Akzentfarbe |
| Texte | String-Katalog Deutsch/Englisch, erzeugt aus `Werkzeuge/Texte/texte_en.json` |
| Dokumentation | Gesamtkonzept, README, Lizenz (MIT) |
| Werkzeuge | Bau- und Prüfbrücke `Werkzeuge/Werkbank/werkbank.sh` |

## Entscheidungen

- **Mindestversion iPadOS/iOS 26**, Swift mit MainActor als Vorgabe in der App; die Pakete im Swift-6-Sprachmodus.
- **Quellordner mit dem Dateisystem synchronisiert** (Projektformat 77): Dateien werden ohne Eintrag in der Projektdatei Teil ihres Ziels.
- **Pakete als Framework-Ziele im Projekt gebaut.** Als reine Paketabhängigkeit liefen die Pakettests nicht im Schema mit und der Paketcode fehlte im Abdeckungsbericht. Die Paketbeschreibungen bleiben erhalten, damit andere Projekte die Pakete einbinden können.
- **Ergänzende Info.plist außerhalb des synchronisierten Ordners** (`Konfiguration/Schreibwerk-Info.plist`), damit sie nicht zusätzlich als Ressource kopiert wird. Sie macht den Dokumentenordner der App in der Dateien-App sichtbar.
- **Version nur auf Projektebene** (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`), nicht je Ziel.
- **Papiermuster als Geometrie im Kern:** Die Oberfläche zeichnet nur; dasselbe Muster dient später dem PDF-Export.

## Tests

| Ziel | Tests | Gegenstand |
|---|---|---|
| WerkDesignTests | 12 | Farbwerte, Hex-Umrechnung, Helligkeit, Kennfarben, Stufen, dynamische Farben hell/dunkel, Aufbau der Bausteine |
| SchreibwerkKernTests | 6 | Formate, Muster je Lineatur, Grenzfälle |
| SchreibwerkTests | 3 | App-Angaben |
| SchreibwerkUITests | 1 | Start, „Über Schreibwerk“ öffnen und schließen, Bildschirmfotos |

Abdeckung der eigenen Quellen: 99,8 % der Zeilen (485 von 486), gemessen auf dem Simulator iPad Pro 13" mit iOS 27.2.

## Bekannte Grenzen

- Das App-Icon ist ein Platzhalter.
- Die Paketbeschreibungen (`Package.swift`) werden im Testlauf des Projekts nicht mitgebaut; sie wurden bei Anlage einmal erfolgreich gebaut.
