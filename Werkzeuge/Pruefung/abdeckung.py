#!/usr/bin/env python3
"""Prüft die Testabdeckung aus den Berichten von xccov.

Zweck: Die Prüfung scheitert,
  1. wenn die Zeilenabdeckung eines Laufs insgesamt unter der Schwelle liegt,
  2. wenn eine einzelne Datei unter der Schwelle liegt,
  3. wenn eine Funktion in keinem Lauf aufgerufen wurde,
  4. wenn die Ausnahmeliste einen Eintrag ohne Begründung oder einen überflüssigen
     Eintrag enthält.

Als Funktion gilt, was der Bericht als Funktion, Initialisierer, Zugriffsmethode oder
Closure führt. Nicht als Funktion gelten zwei Arten von Einträgen, die der Bericht ebenfalls
mit einer Zahl der Ausführungen führt:
  - „implicit closure“: der vom Übersetzer verpackte rechte Teil eines Ausdrucks (`a ?? b`,
    `a && b`, `a || b`) – ein Zweig, keine Funktion. Rückfallwerte, die kein Test erreichen
    kann, sollen im Quelltext stehen bleiben dürfen.
  - „variable initialization expression“: der Vorgabewert einer gespeicherten Eigenschaft;
    der Bericht führt ihn mit 0 Ausführungen, auch wenn das Objekt angelegt wurde.
Solche Einträge werden gezählt und mit --liste ausgegeben, lassen die Prüfung aber nicht
scheitern.

Mehrere Läufe (iPad- und iPhone-Simulator) werden gemeinsam bewertet: Eine Funktion gilt
als aufgerufen, wenn sie in mindestens einem Lauf lief; eine Zeile gilt als abgedeckt, wenn
sie in mindestens einem Lauf ausgeführt wurde. So wird, was nur auf einem Gerät läuft
(Lupenleiste, Stifteingabe), über beide Läufe zusammen bewertet. Für die Zeilen braucht die
Prüfung je Lauf zusätzlich die Zeilendaten; fehlen sie, zählt je Datei der bessere Lauf.

Ausnahmen stehen einzeln mit Begründung in abdeckung_ausnahmen.json (neben diesem Skript):
  {"funktionen": [{"datei": "X.swift", "funktion": "Name wie im Bericht", "grund": "…"}],
   "dateien":    [{"datei": "X.swift", "grund": "…"}]}
Eine Ausnahme für eine Funktion gilt für alle gleichnamigen Funktionen der Datei.

Aufruf: python3 Werkzeuge/Pruefung/abdeckung.py <Bericht.json> [<Zeilen.json>] … [Schwelle]
        [--ausnahmen <Datei>] [--liste]
Je Lauf ein Bericht und (bei mehreren Läufen) die Zeilendaten, in beliebiger Reihenfolge:
  xcrun xccov view --report  --json <Ergebnis.xcresult> > bericht.json
  xcrun xccov view --archive --json <Ergebnis.xcresult> > zeilen.json
Rückgabewert 1, wenn eine der Prüfungen scheitert.
"""
import argparse
import json
import os
import sys

DEFAULT_LIMIT = 90.0
DEFAULT_EXCEPTIONS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "abdeckung_ausnahmen.json")


# Einträge des Berichts, die keine Funktionen sind (siehe oben).
PARTIAL_PREFIXES = ("implicit closure", "variable initialization expression")


def is_partial(name):
    """Prüft, ob ein Eintrag des Berichts nur ein Teilausdruck ist (keine Funktion)."""
    return name.startswith(PARTIAL_PREFIXES)


def own_files(report):
    """Liefert die eigenen Quelldateien eines Berichts (ohne Testziele und erzeugte Dateien).

    Rückgabe: Liste aus (Ziel, Dateiname, Eintrag des Berichts).
    """
    rows = []
    for target in report["targets"]:
        if "Tests" in target["name"]:
            continue
        for entry in target["files"]:
            if "/Tests/" in entry["path"] or "DerivedData" in entry["path"]:
                continue
            rows.append((target["name"], entry["name"], entry))
    return rows


def total(report):
    """Zeilenabdeckung eines Laufs: (abgedeckte Zeilen, ausführbare Zeilen, Anzahl Dateien)."""
    rows = own_files(report)
    return (
        sum(entry["coveredLines"] for _, _, entry in rows),
        sum(entry["executableLines"] for _, _, entry in rows),
        len(rows),
    )


def combine(reports):
    """Führt die Berichte mehrerer Läufe je Datei und Funktion zusammen.

    Rückgabe: Wörterbuch (Ziel, Datei) -> {"path": Pfad, "functions": {(Name, Zeile): Aufrufe},
    "covered": bester Dateiwert, "executable": ausführbare Zeilen}.
    """
    files = {}
    for report in reports:
        for target, name, entry in own_files(report):
            slot = files.setdefault((target, name), {"path": entry["path"], "functions": {}, "covered": 0, "executable": 0})
            if entry["coveredLines"] > slot["covered"] or slot["executable"] == 0:
                slot["covered"] = entry["coveredLines"]
                slot["executable"] = entry["executableLines"]
            for function in entry.get("functions", []):
                key = (function["name"], function["lineNumber"])
                slot["functions"][key] = max(slot["functions"].get(key, 0), function["executionCount"])
    return files


def file_share(slot, line_sets):
    """Anteil der abgedeckten Zeilen einer Datei über alle Läufe.

    Parameter: line_sets – Zeilendaten der Läufe (Pfad -> Zeilen); leer, wenn sie nicht vorliegen.
    Rückgabe: (abgedeckte Zeilen, ausführbare Zeilen, Anteil in Prozent). Mit Zeilendaten aller
    Läufe ist es die Vereinigung der Läufe, sonst der Wert des besseren Laufs.
    """
    covered, executable = slot["covered"], slot["executable"]
    if line_sets and all(slot["path"] in lines for lines in line_sets):
        hit, known = set(), set()
        for lines in line_sets:
            for line in lines[slot["path"]]:
                if line.get("isExecutable"):
                    known.add(line["line"])
                    if line.get("executionCount", 0) > 0:
                        hit.add(line["line"])
        covered, executable = len(hit), len(known)
    return covered, executable, 100.0 * covered / max(executable, 1)


def load_exceptions(path):
    """Liest die Ausnahmeliste.

    Rückgabe: (Ausnahmen für Funktionen, Ausnahmen für Dateien, Fehlertexte).
    """
    if not os.path.exists(path):
        return [], [], []
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
    problems = []
    functions = data.get("funktionen", [])
    files = data.get("dateien", [])
    for item in functions:
        if not item.get("datei") or not item.get("funktion"):
            problems.append("Ausnahme ohne Datei oder Funktion: %s" % json.dumps(item, ensure_ascii=False))
        if not str(item.get("grund", "")).strip():
            problems.append("Ausnahme ohne Begründung: %s – %s" % (item.get("datei"), item.get("funktion")))
    for item in files:
        if not item.get("datei"):
            problems.append("Ausnahme ohne Datei: %s" % json.dumps(item, ensure_ascii=False))
        if not str(item.get("grund", "")).strip():
            problems.append("Ausnahme ohne Begründung: %s" % item.get("datei"))
    return functions, files, problems


def check(reports, line_sets, limit, exceptions_path, listing=False):
    """Führt alle Prüfungen aus und gibt das Ergebnis aus.

    Parameter: reports – Berichte der Läufe; line_sets – Zeilendaten der Läufe (vollzählig oder leer).
    Rückgabe: Anzahl der Beanstandungen.
    """
    problems = []
    for index, report in enumerate(reports):
        covered, executable, count = total(report)
        share = 100.0 * covered / max(executable, 1)
        print("LAUF %d GESAMT %.1f%% (%d/%d Zeilen, %d Dateien)" % (index + 1, share, covered, executable, count))
        if share < limit:
            problems.append("Lauf %d liegt mit %.1f %% unter der Schwelle von %.0f %%" % (index + 1, share, limit))

    files = combine(reports)
    function_exceptions, file_exceptions, exception_problems = load_exceptions(exceptions_path)
    problems += exception_problems
    used_function_exceptions = set()
    used_file_exceptions = set()
    function_count = 0

    low = []
    if len(reports) > 1 and len(line_sets) != len(reports):
        line_sets = []
        print("Hinweis: Ohne Zeilendaten aller Läufe zählt je Datei der bessere Lauf.")
    for (target, name), slot in sorted(files.items(), key=lambda item: file_share(item[1], line_sets)[2]):
        covered, executable, share = file_share(slot, line_sets)
        if share < limit:
            excused = [i for i, item in enumerate(file_exceptions) if item.get("datei") == name]
            used_file_exceptions.update(excused)
            mark = " (Ausnahme)" if excused else ""
            low.append("  %5.1f%%  %4d/%4d  %s  [%s]%s" % (share, covered, executable, name, target, mark))
            if not excused:
                problems.append("Datei unter der Schwelle: %s mit %.1f %%" % (name, share))
    if low:
        print("DATEIEN UNTER %.0f %%:" % limit)
        print("\n".join(low))

    uncalled = []
    partial = []
    for (target, name), slot in sorted(files.items()):
        for (function, line), calls in sorted(slot["functions"].items(), key=lambda item: item[0][1]):
            if is_partial(function):
                if calls == 0:
                    partial.append("  %s:%d  %s" % (name, line, function))
                continue
            function_count += 1
            if calls > 0:
                continue
            excused = [
                i for i, item in enumerate(function_exceptions)
                if item.get("datei") == name and item.get("funktion") == function
            ]
            used_function_exceptions.update(excused)
            mark = " (Ausnahme)" if excused else ""
            uncalled.append("  %s:%d  %s%s" % (name, line, function, mark))
            if not excused:
                problems.append("Funktion ohne Aufruf: %s:%d %s" % (name, line, function))
    if uncalled and (listing or any(not line.endswith("(Ausnahme)") for line in uncalled)):
        print("FUNKTIONEN OHNE AUFRUF:")
        print("\n".join(uncalled))

    if partial and listing:
        print("NICHT AUSGEFÜHRTE TEILAUSDRÜCKE (zur Kenntnis, keine Funktionen):")
        print("\n".join(partial))

    for index, item in enumerate(function_exceptions):
        if index not in used_function_exceptions:
            problems.append("Überflüssige Ausnahme (Funktion wird aufgerufen oder fehlt): %s – %s" % (item.get("datei"), item.get("funktion")))
    for index, item in enumerate(file_exceptions):
        if index not in used_file_exceptions:
            problems.append("Überflüssige Ausnahme (Datei liegt über der Schwelle oder fehlt): %s" % item.get("datei"))

    excused_count = sum(1 for line in uncalled if line.endswith("(Ausnahme)"))
    print("%d Dateien, %d Funktionen geprüft; %d ohne Aufruf, davon %d als Ausnahme; %d Dateien unter der Schwelle; "
          "%d nicht ausgeführte Teilausdrücke (zur Kenntnis)." % (
              len(files), function_count, len(uncalled), excused_count, len(low), len(partial)))
    if problems:
        print("BEANSTANDUNGEN (%d):" % len(problems))
        print("\n".join("  " + text for text in problems))
    else:
        print("Abdeckung in Ordnung.")
    return len(problems)


def main():
    """Liest die Aufrufangaben und startet die Prüfung."""
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("angaben", nargs="*", metavar="DATEI|SCHWELLE",
                        help="Berichte und Zeilendaten der Läufe; eine Zahl am Ende ist die Schwelle in Prozent")
    parser.add_argument("--ausnahmen", default=DEFAULT_EXCEPTIONS, metavar="DATEI", help="Liste der Ausnahmen")
    parser.add_argument("--liste", action="store_true", help="nennt die Rückfallwerte in Ausdrücken")
    options = parser.parse_args()
    exceptions_path = options.ausnahmen
    listing = options.liste
    paths = list(options.angaben)
    limit = DEFAULT_LIMIT
    # Die Schwelle steht wie bisher als bloße Zahl am Ende; eine Datei, die es unter diesem Namen gibt, bleibt eine Datei.
    if paths and not os.path.exists(paths[-1]):
        try:
            limit = float(paths[-1])
            paths.pop()
        except ValueError:
            pass
    if not paths:
        print(__doc__)
        return 2
    reports, line_sets = [], []
    for path in paths:
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
        if isinstance(data, dict) and "targets" in data:
            reports.append(data)
        else:
            line_sets.append(data)
    if not reports:
        print("Kein Bericht von xccov unter den Dateien.")
        return 2
    return 1 if check(reports, line_sets, limit, exceptions_path, listing) else 0


if __name__ == "__main__":
    sys.exit(main())
