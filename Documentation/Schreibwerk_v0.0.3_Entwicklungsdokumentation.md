# Schreibwerk v0.0.3 – Entwicklungsdokumentation

Stand: 12.12.2026. Die Bibliothek: Notizbücher, lose Notizen, Ordner und Papierkorb in der Oberfläche; Wahl des Ablageordners.

## Inhalt der Version

| Bereich | Neu |
|---|---|
| Start | `AppModel` findet den Ablageordner, öffnet die Bibliothek und meldet einen nicht erreichbaren Ordner |
| Ablageort | Dokumentenordner der App oder frei gewählter Ordner (Lesezeichen); beim Wechsel werden die bisherigen Notizen in den neuen Ordner kopiert |
| Bibliothek | Seitenleiste mit Bereichen, Ordnern und Papierkorb; Raster der Notizen mit Einband bzw. Seitenvorschau; Suche nach Titeln; Sortierung |
| Aktionen | Notizbuch und lose Notiz anlegen, bearbeiten, in Ordner bewegen, duplizieren, in den Papierkorb, wiederherstellen, endgültig löschen, Papierkorb leeren; Ordner anlegen, bearbeiten, löschen |
| Einstellungen | Ablageort anzeigen und wechseln, „Über Schreibwerk“ |
| Notiz öffnen | Seiten der Notiz mit ihrem Papier (noch ohne Schreiben) |
| Texte | 96 Texte Deutsch/Englisch; Prüfskript `texte_pruefen.py` findet unübersetzte Texte |
| Kern | `LibraryStore.copyLibrary`, `isInitialized` |

## Entscheidungen

- **Zugriffe auf die Ablage laufen über einen eigenen Akteur** (`LibraryService`) abseits des Hauptthreads und nacheinander. Die Oberfläche bleibt bei langsamen Ordnern bedienbar.
- **Aktionen schreiben zuerst in die Ablage, dann in den Stand im Speicher.** Schlägt eine Aktion fehl, bleibt die Anzeige unverändert und es erscheint eine Meldung.
- **Nicht erreichbarer Ordner wird gemeldet**, nicht stillschweigend durch die lokale Ablage ersetzt – sonst sähe es aus, als wären die Notizen verschwunden. Auswege: erneut versuchen, anderen Ordner wählen, in der App speichern.
- **Ordnerwechsel kopiert, statt zu verschieben.** Vorhandenes im Zielordner bleibt unberührt; die bisherige Ablage bleibt als Sicherung bestehen. So lässt sich auf einem zweiten Gerät derselbe Ordner wählen, ohne etwas zu überschreiben.
- **Beim Zurückkehren in die App wird die Bibliothek neu geladen**, damit Änderungen anderer Geräte erscheinen; dabei werden Konfliktkopien aufgelöst.
- **Papier ist immer weiß**, auch im dunklen Erscheinungsbild – wie echtes Papier und wie im Export.
- **Tipp auf eine Notiz im Papierkorb fragt nach** (wiederherstellen oder endgültig löschen), statt sie zu öffnen.
- **Übersetzte Texte enthalten nur Text-Einfügungen**, keine Zahlen; so bleibt der Schlüssel im String-Katalog eindeutig und das Prüfskript einfach.
- **Oberflächentests nutzen eine eigene, leere Ablage** (Startargument `-UITestStorage`).

## Tests

| Ziel | Tests | Gegenstand |
|---|---|---|
| SchreibwerkKernTests | 40 | wie 0.0.2, dazu Kopieren der Bibliothek |
| WerkDesignTests | 12 | unverändert |
| SchreibwerkTests | 22 | Bibliotheksmodell, App-Zustand und Ablageort, Fehlertexte, Anzeigenamen, Zusammenführen von Zeichnungen, Aufbau aller Ansichten |
| SchreibwerkUITests | 3 | Ablauf der Bibliothek, Ordner bearbeiten und löschen, Einstellungen |

Abdeckung der eigenen Quellen: 97,2 % der Zeilen (3599 von 3701), iPad Pro 13" mit iOS 27.2.

## Bekannte Grenzen

- Die Ordnerwahl des Systems selbst wird nicht automatisch geprüft; geprüft ist die Übernahme eines gewählten Ordners.
- Die Suche findet in dieser Version nur Titel.
