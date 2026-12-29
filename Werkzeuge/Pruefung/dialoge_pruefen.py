#!/usr/bin/env python3
"""Prüft das Dialogverzeichnis gegen Quelltext und Oberflächentests.

Zweck: Jeder Dialog der App – Blätter, Hinweise, Rückfragen, Popover, Kontextmenüs, Menüs,
Datei-, Bild- und Farbauswahl, die runde Stiftpalette und weitere eigene Dialoge – steht im
Verzeichnis dialoge.json (neben diesem Skript), mit Auslöser, allen Bedienelementen, ihrer
Wirkung und dem Oberflächentest, der sie belegt. Die Prüfung scheitert bei
  - einer Dialogstelle im Quelltext ohne Kennzeichnung oder mit unbekannter Kennung,
  - einem Eintrag des Verzeichnisses ohne Gegenstück im Quelltext,
  - einem Bedienelement ohne Test (oder mit einem Test, den es nicht gibt oder der die
    Kennung des Bedienelements nicht anspricht),
  - einer Ausnahme ohne Begründung.

Kennzeichnung im Quelltext: Auf der Zeile der Dialogstelle oder in den Kommentarzeilen direkt
darüber steht `// Dialog: <Kennung>[, <Kennung> …]`. Eine Stelle kann mehrere Dialoge zeigen
(ein Blatt mit wechselndem Inhalt), ein Dialog an mehreren Stellen stehen.

Aufbau des Verzeichnisses:
  {"eigeneDialoge": ["PenRing", …],          Ansichten der App, die als Dialog gelten
   "dialoge": [{
      "id": "…", "art": "…", "datei": "Schreibwerk/…/X.swift", "ausloeser": "…",
      "ausnahme": "Begründung",              nur für Dialoge, die sich im Simulator nicht bedienen lassen
      "bedienelemente": [{
         "name": "…", "wirkung": "…",
         "test": "Klasse.testName", "kennung": "Text, mit dem der Test das Element anspricht",
         "ausnahme": "Begründung"            anstelle von test und kennung
      }]}]}

Als belegt gilt ein Bedienelement, wenn der genannte Oberflächentest existiert und seine
Kennung in einem Zeichenkettenliteral des Tests oder einer von ihm aufgerufenen Hilfsfunktion
vorkommt; die Kennung darf auch der Name einer solchen Hilfsfunktion sein (etwa
`dismissWithoutChoice` für das Schließen ohne Auswahl). Namen von Systemdialogen stehen in den
Tests als Konstanten (SystemNames.swift) und zählen wie ihr Text. Ob der Test die Wirkung prüft, steht
im Test selbst.

Aufruf: python3 Werkzeuge/Pruefung/dialoge_pruefen.py [--liste]   (im Projektordner)
Rückgabewert 1 bei Beanstandungen.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DIRECTORY = os.path.join(os.path.dirname(os.path.abspath(__file__)), "dialoge.json")
APP_SOURCES = "Schreibwerk"
TEST_SOURCES = "SchreibwerkUITests"

# Dialogstellen des Systems: Muster und Art.
PATTERNS = [
    (re.compile(r"\.sheet\("), "Blatt"),
    (re.compile(r"\.fullScreenCover\("), "Blatt"),
    (re.compile(r"\.alert\("), "Hinweis"),
    (re.compile(r"\.confirmationDialog\("), "Rückfrage"),
    (re.compile(r"\.popover\("), "Popover"),
    (re.compile(r"\.contextMenu\b"), "Kontextmenü"),
    (re.compile(r"(?<![\w.])Menu\s*[({]"), "Menü"),
    (re.compile(r"\.fileImporter\("), "Dateiauswahl"),
    (re.compile(r"\.fileExporter\("), "Dateiauswahl"),
    (re.compile(r"\.photosPicker\("), "Bildauswahl"),
    (re.compile(r"(?<![\w.])PhotosPicker\("), "Bildauswahl"),
    (re.compile(r"(?<![\w.])ColorPicker\("), "Farbauswahl"),
    (re.compile(r"(?<![\w.])ShareLink\("), "Teilen"),
    (re.compile(r"(?<![\w.])UIActivityViewController\("), "Teilen"),
    (re.compile(r"(?<![\w.])UIAlertController\("), "Hinweis"),
    (re.compile(r"(?<![\w.])UIMenu\("), "Menü"),
    (re.compile(r"(?<![\w.])UIColorPickerViewController\("), "Farbauswahl"),
    (re.compile(r"(?<![\w.])UIDocumentPickerViewController\("), "Dateiauswahl"),
]
MARKER = re.compile(r"//\s*Dialog:\s*(.+?)\s*$")


def swift_files(folder):
    """Liefert alle Swift-Dateien unterhalb eines Ordners des Projekts, sortiert, als Pfade relativ zum Projekt."""
    found = []
    for base, dirs, files in os.walk(os.path.join(ROOT, folder)):
        dirs[:] = sorted(d for d in dirs if not d.startswith("."))
        for name in sorted(files):
            if name.endswith(".swift"):
                found.append(os.path.relpath(os.path.join(base, name), ROOT))
    return found


def strip_comment(line):
    """Entfernt einen Zeilenkommentar, der nicht in einer Zeichenkette steht."""
    in_string = False
    index = 0
    while index < len(line):
        char = line[index]
        if char == "\\" and in_string:
            index += 2
            continue
        if char == '"':
            in_string = not in_string
        elif not in_string and line.startswith("//", index):
            return line[:index]
        index += 1
    return line


def find_sites(custom):
    """Sucht die Dialogstellen im Quelltext der App.

    Parameter: custom – Namen eigener Ansichten, deren Verwendung als Dialogstelle gilt.
    Rückgabe: Liste aus (Datei, Zeile, Art, Kennungen der Kennzeichnung).
    """
    custom_patterns = [(re.compile(r"(?<![\w.])%s\(" % re.escape(name)), "Eigener Dialog") for name in custom]
    sites = []
    for path in swift_files(APP_SOURCES):
        with open(os.path.join(ROOT, path), encoding="utf-8") as handle:
            lines = handle.read().split("\n")
        for number, raw in enumerate(lines):
            code = strip_comment(raw)
            if not code.strip():
                continue
            for pattern, kind in PATTERNS + custom_patterns:
                if not pattern.search(code):
                    continue
                ids = marker_ids(lines, number)
                sites.append((path, number + 1, kind, ids))
                break
    return sites


def marker_ids(lines, number):
    """Liest die Kennzeichnung einer Dialogstelle: auf der Zeile selbst oder in den Kommentarzeilen direkt darüber."""
    found = MARKER.search(lines[number])
    above = number - 1
    while not found and above >= 0 and lines[above].strip().startswith("//"):
        found = MARKER.search(lines[above])
        above -= 1
    if not found:
        return []
    return [part.strip() for part in found.group(1).split(",") if part.strip()]


def scan_swift(text):
    """Zerlegt Swift-Quelltext in Funktionen.

    Rückgabe: Liste aus (Name, Klasse, Rumpf ohne Kommentare, Zeichenkettenliterale des Rumpfs).
    """
    functions = []
    cleaned, literals = blank_strings(text)
    class_spans = [
        (match.start(), match.group(1))
        for match in re.finditer(r"\b(?:class|extension)\s+(?!func\b|var\b|let\b)(\w+)", cleaned)
    ]
    for match in re.finditer(r"\bfunc\s+(\w+)\s*[(<]", cleaned):
        start = cleaned.find("{", match.end())
        if start < 0:
            continue
        depth, index = 0, start
        while index < len(cleaned):
            if cleaned[index] == "{":
                depth += 1
            elif cleaned[index] == "}":
                depth -= 1
                if depth == 0:
                    break
            index += 1
        owner = ""
        for position, name in class_spans:
            if position < match.start():
                owner = name
        body = cleaned[start:index + 1]
        inside = [value for position, value in literals if start <= position <= index]
        functions.append((match.group(1), owner, body, inside))
    return functions


def blank_strings(text):
    """Ersetzt Kommentare und Zeichenketten durch Leerraum gleicher Länge.

    Rückgabe: (Text ohne Kommentare und Zeichenketteninhalte, Liste aus (Position, Inhalt) der Literale).
    """
    out = list(text)
    literals = []
    index, length = 0, len(text)
    while index < length:
        if text.startswith("//", index):
            end = text.find("\n", index)
            end = length if end < 0 else end
            for position in range(index, end):
                out[position] = " "
            index = end
        elif text.startswith("/*", index):
            end = text.find("*/", index + 2)
            end = length if end < 0 else end + 2
            for position in range(index, end):
                if out[position] != "\n":
                    out[position] = " "
            index = end
        elif text[index] == '"':
            quote = '"""' if text.startswith('"""', index) else '"'
            start = index + len(quote)
            position = start
            while position < length:
                if text[position] == "\\":
                    position += 2
                    continue
                if text.startswith(quote, position):
                    break
                position += 1
            literals.append((index, text[start:position]))
            for blank in range(start, min(position, length)):
                if out[blank] != "\n":
                    out[blank] = " "
            index = position + len(quote)
        else:
            index += 1
    return "".join(out), literals


def system_names():
    """Liest die Namen von Systemdialogen, die die Oberflächentests an einer Stelle führen (SystemNames.swift).

    Rückgabe: Wörterbuch Konstante -> Name.
    """
    path = os.path.join(ROOT, TEST_SOURCES, "SystemNames.swift")
    if not os.path.exists(path):
        return {}
    with open(path, encoding="utf-8") as handle:
        return dict(re.findall(r'static let (\w+) = "([^"]*)"', handle.read()))


def load_tests():
    """Liest alle Funktionen der Oberflächentests.

    Rückgabe: (Wörterbuch Name -> Liste aus (Klasse, Rumpf, Literale), Menge der Testnamen „Klasse.test“).
    """
    by_name = {}
    tests = set()
    names = system_names()
    for path in swift_files(TEST_SOURCES):
        with open(os.path.join(ROOT, path), encoding="utf-8") as handle:
            text = handle.read()
        for name, owner, body, literals in scan_swift(text):
            # `SystemNames.x` steht im Test für den Namen, den die Konstante nennt.
            literals = literals + [names[used] for used in re.findall(r"\bSystemNames\.(\w+)", body) if used in names]
            by_name.setdefault(name, []).append((owner, body, literals))
            if name.startswith("test"):
                tests.add("%s.%s" % (owner, name))
    return by_name, tests


def reachable_literals(test, by_name):
    """Sammelt, was ein Test anspricht: die Zeichenkettenliterale des Tests und aller Hilfsfunktionen,
    die er (auch mittelbar) aufruft, und die Namen dieser Hilfsfunktionen.

    Rückgabe: (Liste der Literale, Menge der aufgerufenen Hilfsfunktionen).
    """
    owner, name = test.split(".", 1)
    pending = [name]
    seen = set()
    collected = []
    first = True
    while pending:
        current = pending.pop()
        if current in seen:
            continue
        seen.add(current)
        for function_owner, body, literals in by_name.get(current, []):
            if first and function_owner != owner:
                continue
            collected += literals
            for called in re.findall(r"\b(\w+)\s*\(", body):
                if called in by_name and called not in seen:
                    pending.append(called)
        first = False
    seen.discard(name)
    return collected, seen


def check(listing=False):
    """Führt alle Prüfungen aus und gibt das Ergebnis aus.

    Rückgabe: Anzahl der Beanstandungen.
    """
    with open(DIRECTORY, encoding="utf-8") as handle:
        data = json.load(handle)
    entries = data.get("dialoge", [])
    problems = []
    by_id = {}
    for entry in entries:
        identifier = entry.get("id", "")
        if not identifier:
            problems.append("Eintrag ohne Kennung: %s" % json.dumps(entry, ensure_ascii=False)[:80])
        elif identifier in by_id:
            problems.append("Kennung doppelt im Verzeichnis: %s" % identifier)
        by_id[identifier] = entry

    sites = find_sites(data.get("eigeneDialoge", []))
    sites_by_id = {}
    for path, line, kind, ids in sites:
        if not ids:
            problems.append("Dialog ohne Eintrag: %s:%d (%s) trägt keine Kennzeichnung „// Dialog: …“" % (path, line, kind))
        for identifier in ids:
            if identifier not in by_id:
                problems.append("Dialog ohne Eintrag: %s:%d nennt „%s“, das im Verzeichnis fehlt" % (path, line, identifier))
            sites_by_id.setdefault(identifier, []).append(path)

    by_name, tests = load_tests()
    literal_cache = {}
    control_count = 0
    exception_count = 0
    for entry in entries:
        identifier = entry.get("id", "")
        where = entry.get("datei", "")
        if where not in sites_by_id.get(identifier, []):
            problems.append("Eintrag ohne Gegenstück im Quelltext: %s (erwartet in %s)" % (identifier, where or "?"))
        for field in ("art", "ausloeser"):
            if not str(entry.get(field, "")).strip():
                problems.append("%s: Angabe „%s“ fehlt" % (identifier, field))
        controls = entry.get("bedienelemente", [])
        if "ausnahme" in entry:
            exception_count += 1
            if not str(entry["ausnahme"]).strip():
                problems.append("%s: Ausnahme ohne Begründung" % identifier)
        elif not controls:
            problems.append("%s: keine Bedienelemente verzeichnet" % identifier)
        for control in controls:
            control_count += 1
            name = control.get("name", "")
            label = "%s › %s" % (identifier, name or "?")
            if not name or not str(control.get("wirkung", "")).strip():
                problems.append("%s: Name oder Wirkung fehlt" % label)
            if "ausnahme" in control:
                exception_count += 1
                if not str(control["ausnahme"]).strip():
                    problems.append("%s: Ausnahme ohne Begründung" % label)
                continue
            test = control.get("test", "")
            token = control.get("kennung", "")
            if not test or not token:
                problems.append("Bedienelement ohne Test: %s" % label)
                continue
            if test not in tests:
                problems.append("Bedienelement ohne Test: %s nennt „%s“, den es nicht gibt" % (label, test))
                continue
            if test not in literal_cache:
                literal_cache[test] = reachable_literals(test, by_name)
            literals, helpers = literal_cache[test]
            if token not in helpers and not any(token in literal for literal in literals):
                problems.append("Bedienelement ohne Test: %s – „%s“ kommt in %s nicht vor" % (label, token, test))

    if listing:
        for entry in entries:
            print("%-44s %-12s %2d Bedienelemente  %s" % (
                entry.get("id", ""), entry.get("art", ""), len(entry.get("bedienelemente", [])), entry.get("datei", "")))
    print("%d Dialogstellen im Quelltext, %d Dialoge und %d Bedienelemente im Verzeichnis, %d Ausnahmen." % (
        len(sites), len(entries), control_count, exception_count))
    if problems:
        print("BEANSTANDUNGEN (%d):" % len(problems))
        print("\n".join("  " + text for text in problems))
    else:
        print("Dialogverzeichnis in Ordnung.")
    return len(problems)


def main():
    """Startet die Prüfung."""
    return 1 if check("--liste" in sys.argv[1:]) else 0


if __name__ == "__main__":
    sys.exit(main())
