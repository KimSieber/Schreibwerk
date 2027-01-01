#!/usr/bin/env python3
"""Führt die Abdeckung der Testblöcke eines Simulators zu einem Lauf zusammen.

Zweck: Der Prüflauf testet in Blöcken; jeder hat ein eigenes Ergebnis. abdeckung.py bewertet
ganze Läufe (Schwelle je Lauf) und bekommt deshalb je Simulator einen Bericht über alle Blöcke.
Eine Zeile gilt als abgedeckt, wenn sie in einem Block lief; Aufrufe einer Funktion werden
addiert. Gezählt werden die Zeilen der Datei, jede einmal; der Bericht von xccov zählt Zeilen in
Closures mehrfach. Der Gesamtwert weicht deshalb leicht von Läufen bis 0.7 ab. Voraussetzung: Alle Blöcke stammen aus demselben Bau.

Aufruf:
  python3 Werkzeuge/Pruefung/abdeckung_vereinen.py <Bericht.json> <Zeilen.json> \\
      <Block-Bericht.json> <Block-Zeilen.json> [<Block-Bericht.json> <Block-Zeilen.json> …]
Die ersten beiden Dateien werden geschrieben, in der Form von `xccov view --json`.
"""
import json
import sys


def merge_lines(total, lines):
    """Nimmt die Zeilendaten eines Blocks in `total` auf (Pfad -> Zeile -> Eintrag)."""
    for path, entries in lines.items():
        known = total.setdefault(path, {})
        for entry in entries:
            old = known.get(entry["line"])
            if old is None:
                known[entry["line"]] = {key: entry[key] for key in ("line", "isExecutable", "executionCount") if key in entry}
            elif entry.get("isExecutable"):
                old["isExecutable"] = True
                old["executionCount"] = old.get("executionCount", 0) + entry.get("executionCount", 0)


def merge_report(total, report):
    """Nimmt den Bericht eines Blocks in `total` auf ((Ziel, Pfad) -> Eintrag der Datei)."""
    for target in report["targets"]:
        for entry in target["files"]:
            slot = total.setdefault((target["name"], entry["path"]), dict(entry, functions={}))
            slot["coveredLines"] = max(slot["coveredLines"], entry["coveredLines"])
            for function in entry.get("functions", []):
                key = (function["name"], function["lineNumber"])
                old = slot["functions"].get(key)
                if old is None:
                    slot["functions"][key] = dict(function)
                else:
                    old["executionCount"] += function["executionCount"]
                    old["coveredLines"] = max(old["coveredLines"], function["coveredLines"])


def share(entry):
    """Trägt den Anteil der abgedeckten Zeilen in einen Eintrag ein und gibt ihn zurück."""
    entry["lineCoverage"] = entry["coveredLines"] / max(entry["executableLines"], 1)
    return entry


def merge(blocks):
    """Vereint die Blöcke.

    Parameter: blocks – Liste aus (Bericht, Zeilendaten). Rückgabe: (Bericht, Zeilendaten).
    """
    files, lines = {}, {}
    for report, block_lines in blocks:
        merge_report(files, report)
        merge_lines(lines, block_lines)
    targets = {}
    for (target, path), entry in files.items():
        if path in lines:
            executable = [line for line in lines[path].values() if line.get("isExecutable")]
            entry["executableLines"] = len(executable)
            entry["coveredLines"] = sum(1 for line in executable if line.get("executionCount", 0) > 0)
        entry["functions"] = [share(function) for function in entry["functions"].values()]
        targets.setdefault(target, []).append(share(entry))
    report = {"targets": []}
    for name, entries in targets.items():
        report["targets"].append(share({
            "name": name, "files": entries,
            "coveredLines": sum(entry["coveredLines"] for entry in entries),
            "executableLines": sum(entry["executableLines"] for entry in entries)}))
    report["coveredLines"] = sum(target["coveredLines"] for target in report["targets"])
    report["executableLines"] = sum(target["executableLines"] for target in report["targets"])
    return share(report), {path: [known[number] for number in sorted(known)] for path, known in lines.items()}


def main(arguments):
    """Liest die Blöcke und schreibt das Ergebnis. Rückgabe: Rückgabewert des Skripts."""
    if len(arguments) < 4 or len(arguments) % 2:
        print(__doc__)
        return 2
    data = []
    for path in arguments[2:]:
        with open(path, encoding="utf-8") as handle:
            data.append(json.load(handle))
    for path, content in zip(arguments[:2], merge(list(zip(data[::2], data[1::2])))):
        with open(path, "w", encoding="utf-8") as handle:
            json.dump(content, handle, ensure_ascii=False)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
