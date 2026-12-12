# Schreibwerk v0.0.6 – Entwicklungsdokumentation

Stand: 12.12.2026. Suche über Titel, Handschrift, Textfelder und PDF-Text; Feinschliff für das iPhone und die Tastatur.

## Inhalt der Version

| Bereich | Neu |
|---|---|
| Suche | Suchfeld der Bibliothek findet Notizen über Titel, erkannte Handschrift, Textfelder und den Text von PDF-Seiten; die Karte zeigt Seitennummer und Textausschnitt; die Notiz öffnet sich auf der Trefferseite |
| Texterkennung | `TextRecognizer` (Vision, auf dem Gerät, Deutsch und Englisch); `SearchIndexer` erkennt Seiten, für die noch kein Text abgelegt ist, und legt ihn als `text.txt` zur Seite |
| Kern | `NoteSearch` (Vereinheitlichen, Suchwörter, Ausschnitt, Fundstelle), `PageText`, `SearchHit`, `LibraryStore.searchTexts(of:)`, `pagesNeedingRecognition(of:)` |
| Tastatur | Erscheint die Tastatur, bleiben Zoom und Ausschnitt der Seite erhalten; ein gewähltes Textfeld oder Bild rollt über die Leisten am unteren Rand |
| iPhone | Abläufe der Bibliothek, Einstellungen, Seiten, Textfelder, Export und Suche auf dem iPhone geprüft |
| Erscheinungsbild | Dunkles Erscheinungsbild in Bibliothek und Notiz geprüft |

## Entscheidungen

- **Alle Suchwörter müssen vorkommen**, verteilt über Titel und Seiten einer Notiz. Verglichen wird ohne Groß-/Kleinschreibung und ohne Akzente; „ß“ gilt als „ss“.
- **Die Erkennung läuft im Hintergrund und nur für Seiten ohne abgelegten Text.** Ändert sich die Handschrift einer Seite, wird ihr abgelegter Text entfernt und beim nächsten Durchlauf neu erkannt. Die Suche wartet nicht auf die Erkennung; sie zeigt, was schon erkannt ist, und ergänzt die Treffer, sobald der Durchlauf fertig ist.
- **Der erkannte Text liegt als reine Textdatei bei der Seite.** Jedes Gerät kann ihn nutzen, ohne selbst zu erkennen; er ist auch ohne Schreibwerk lesbar.
- **Textfelder brauchen keine Erkennung**; ihr Text steht in der Seitenbeschreibung und wird direkt durchsucht.
- **Nur eine Änderung der Breite passt das Blatt neu ein** (Drehen, geteilte Ansicht). Eine Änderung der Höhe – die Tastatur – lässt Zoom und Ausschnitt stehen. Vorher sprang die Seite beim Einblenden der Tastatur an den Anfang.
- **Solange ein Element gewählt ist, hält die Seite unten mehr Freiraum**, damit es auch am Seitenende über der Leiste des Elements zu sehen ist.

## Tests

Kern: Vereinheitlichen, Suchwörter, Ausschnitt, Fundstellen (Titel, Seite, mehrere Wörter, kein Treffer), Suchtexte und offene Seiten der Ablage.
App: Texterkennung an gezeichnetem Text, Durchlauf über offene Seiten, Suche im Modell der Bibliothek, sichtbar gehaltenes Element bei niedrigerer Fläche, Bedienungshilfen der Seitenelemente.
Oberfläche: Suche mit Treffer, Trefferseite und ohne Treffer; dunkles Erscheinungsbild; alle Abläufe außer dem Schreiben zusätzlich auf dem iPhone (der Schreibtest wird dort übersprungen).

## Bekannte Grenzen

- Die Güte der Handschrifterkennung hängt von der Schrift ab und lässt sich nur mit echter Handschrift auf dem Gerät beurteilen.
- Der Treffer führt auf die Seite, hebt die Fundstelle auf der Seite aber nicht hervor.
- Auf dem iPhone ist eine Seite im Querformat klein; Zoomen mit zwei Fingern vergrößert sie.
