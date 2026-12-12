#!/usr/bin/env python3
# =============================================================================
# Datei:  texte_pruefen.py
# Zweck:  Sucht in den Quelltexten der App alle Texte, die uebersetzt werden,
#         und vergleicht sie mit der Tabelle texte_en.json. Meldet fehlende
#         und ueberzaehlige Eintraege. Endet mit Code 1, wenn etwas fehlt.
# Regel:  Uebersetzt wird das erste Zeichenketten-Literal nach den unten
#         aufgefuehrten Aufrufen sowie nach `title:` und den Hilfsfunktionen
#         `button(` und `barButton(`; `verbatim:` ist ausgenommen. Einfuegungen
#         `\(…)` werden zu %@ – in uebersetzten Texten daher nur Text
#         einfuegen, keine Zahlen.
# Aufruf: python3 Werkzeuge/Texte/texte_pruefen.py   (im Projektordner)
# =============================================================================
import json
import pathlib
import re
import sys

CALLS = [
    "Text", "Label", "Button", "Section", "Picker", "Toggle", "TextField", "Menu", "Link",
    "LabeledContent", "NavigationLink", "ContentUnavailableView", "String(localized:",
    "LocalizedStringKey", "StorageFolderPicker(app: app, title:", "Stepper", "ShareLink",
]
MODIFIERS = [
    "navigationTitle", "alert", "confirmationDialog", "help", "accessibilityLabel",
    "accessibilityHint", "accessibilityValue",
]
LITERAL = r'"((?:[^"\\]|\\.)*)"'


def to_key(literal):
    """Wandelt ein Swift-Literal in den Schluessel des String-Katalogs."""
    out, depth, i = "", 0, 0
    while i < len(literal):
        if literal.startswith("\\(", i):
            depth, i = 1, i + 2
            while i < len(literal) and depth:
                depth += {"(": 1, ")": -1}.get(literal[i], 0)
                i += 1
            out += "%@"
        elif literal.startswith('\\"', i):
            out, i = out + '"', i + 2
        else:
            out, i = out + literal[i], i + 1
    return out


def find_keys(source):
    """Liefert alle uebersetzten Texte eines Quelltexts."""
    keys = set()
    for call in CALLS:
        opener = re.escape(call) if call.endswith(":") else re.escape(call) + r"\("
        for match in re.finditer(opener + r"\s*" + LITERAL, source):
            keys.add(to_key(match.group(1)))
    for modifier in MODIFIERS:
        for match in re.finditer(r"\." + modifier + r"\(\s*(?:Text\()?" + LITERAL, source):
            keys.add(to_key(match.group(1)))
    for match in re.finditer(r"\b(?:title:|button\(|barButton\()\s*" + LITERAL, source):
        keys.add(to_key(match.group(1)))
    for match in re.finditer(r"prompt:\s*Text\(" + LITERAL, source):
        keys.add(to_key(match.group(1)))
    for match in re.finditer(r'\?\s*' + LITERAL + r'\s*:\s*' + LITERAL + r'\)\s*\{', source):
        keys.update([to_key(match.group(1)), to_key(match.group(2))])
    return {key for key in keys if key and not key.startswith(("section.", "note.", "folder."))}


def main():
    """Vergleicht die Texte der App mit der Uebersetzungstabelle."""
    root = pathlib.Path(__file__).resolve().parents[2]
    used = set()
    for path in sorted((root / "Schreibwerk").rglob("*.swift")):
        used |= find_keys(path.read_text(encoding="utf-8"))
    table = json.loads((root / "Werkzeuge/Texte/texte_en.json").read_text(encoding="utf-8"))
    missing, unused = sorted(used - set(table)), sorted(set(table) - used)
    for key in missing:
        print("FEHLT:   " + key)
    for key in unused:
        print("UNGENUTZT: " + key)
    print(f"{len(used)} Texte im Quelltext, {len(table)} in der Tabelle.")
    sys.exit(1 if missing else 0)


if __name__ == "__main__":
    main()
