#!/usr/bin/env python3
# =============================================================================
# Datei:  texte_erzeugen.py
# Zweck:  Erzeugt den String-Katalog der App (Schreibwerk/Localizable.xcstrings)
#         aus der Uebersetzungstabelle texte_en.json. Die Schluessel sind die
#         deutschen Texte aus dem Quelltext (Quellsprache Deutsch), die Werte
#         die englischen Uebersetzungen.
#         Erzeugt ausserdem Schreibwerk/InfoPlist.xcstrings aus
#         infoplist_texte.json: Texte der Info.plist (z. B. die Begruendung
#         fuer Face ID) je Schluessel in Deutsch und Englisch. Dazu kommen die
#         Eintraege, die Xcode beim Bauen selbst aus der Info.plist uebernimmt
#         (Name der App); die Datei wird in der Schreibweise von Xcode
#         abgelegt, damit Xcode sie beim Bauen nicht umschreibt.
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


# Eintraege, die Xcode aus der Info.plist uebernimmt: Schluessel -> (Kommentar, Wert).
# Der Wert kommt aus den Build-Einstellungen und ist in beiden Sprachen gleich.
EXTRACTED_INFO = {
    "CFBundleDisplayName": ("Bundle display name", "Schreibwerk"),
    "CFBundleName": ("Bundle name", "Schreibwerk"),
}


def build_info_catalog(entries):
    """Baut den Katalog der Info.plist-Texte aus der Tabelle Schluessel -> Sprache -> Text."""
    strings = {}
    for key, (comment, value) in EXTRACTED_INFO.items():
        strings[key] = {
            "comment": comment,
            "extractionState": "extracted_with_value",
            "localizations": {
                "de": {"stringUnit": {"state": "new", "value": value}},
                "en": {"stringUnit": {"state": "translated", "value": value}},
            },
        }
    for key in entries:
        strings[key] = {
            "extractionState": "manual",
            "localizations": {
                language: {"stringUnit": {"state": "translated", "value": text}}
                for language, text in sorted(entries[key].items())
            },
        }
    return {"sourceLanguage": "de", "strings": {key: strings[key] for key in sorted(strings)}, "version": "1.0"}


def xcode_json(catalog):
    """Gibt einen Katalog in der Schreibweise von Xcode zurueck (Leerzeichen vor dem Doppelpunkt, kein Zeilenende am Schluss)."""
    return json.dumps(catalog, ensure_ascii=False, indent=2, separators=(",", " : "))


def main():
    """Liest die Tabellen und schreibt Localizable.xcstrings und InfoPlist.xcstrings."""
    root = pathlib.Path(__file__).resolve().parents[2]
    table = json.loads((root / "Werkzeuge/Texte/texte_en.json").read_text(encoding="utf-8"))
    catalog = build_catalog(table)
    target = root / "Schreibwerk/Localizable.xcstrings"
    target.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{len(table)} Texte nach {target.relative_to(root)} geschrieben.")
    entries = json.loads((root / "Werkzeuge/Texte/infoplist_texte.json").read_text(encoding="utf-8"))
    info_target = root / "Schreibwerk/InfoPlist.xcstrings"
    info_target.write_text(xcode_json(build_info_catalog(entries)), encoding="utf-8")
    print(f"{len(entries)} Info.plist-Texte nach {info_target.relative_to(root)} geschrieben.")


if __name__ == "__main__":
    main()
