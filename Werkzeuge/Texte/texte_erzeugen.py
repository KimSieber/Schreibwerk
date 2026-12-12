#!/usr/bin/env python3
# =============================================================================
# Datei:  texte_erzeugen.py
# Zweck:  Erzeugt den String-Katalog der App (Schreibwerk/Localizable.xcstrings)
#         aus der Uebersetzungstabelle texte_en.json. Die Schluessel sind die
#         deutschen Texte aus dem Quelltext (Quellsprache Deutsch), die Werte
#         die englischen Uebersetzungen.
# Aufruf: python3 Werkzeuge/Texte/texte_erzeugen.py   (im Projektordner)
# =============================================================================
import json
import pathlib


def build_catalog(translations):
    """Baut den Inhalt des String-Katalogs aus der Tabelle deutsch -> englisch."""
    strings = {}
    for key in sorted(translations):
        strings[key] = {
            "localizations": {
                "en": {"stringUnit": {"state": "translated", "value": translations[key]}}
            }
        }
    return {"sourceLanguage": "de", "strings": strings, "version": "1.0"}


def main():
    """Liest texte_en.json und schreibt Schreibwerk/Localizable.xcstrings."""
    root = pathlib.Path(__file__).resolve().parents[2]
    table = json.loads((root / "Werkzeuge/Texte/texte_en.json").read_text(encoding="utf-8"))
    catalog = build_catalog(table)
    target = root / "Schreibwerk/Localizable.xcstrings"
    target.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{len(table)} Texte nach {target.relative_to(root)} geschrieben.")


if __name__ == "__main__":
    main()
