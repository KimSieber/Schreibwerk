#!/usr/bin/env python3
"""Prüft die Dokumentation im Quelltext.

Zweck: Jede Swift-Datei braucht einen Dateikopf mit „Zweck“, jede Funktion und jeder
Initialisierer einen Beschreibungskommentar (///). Testfunktionen gelten als beschrieben,
wenn sie einen Titel über @Test("…") tragen.
Aufruf: python3 Werkzeuge/Doku/doku_pruefen.py   (im Projektordner; Rückgabewert 1 bei Lücken)
"""
import os
import re
import sys

FUNC = re.compile(r"\s*((public|private|fileprivate|internal|static|override|final|nonisolated|mutating|required|convenience|@\w+(\([^)]*\))?)\s+)*(func\s|init[?(<])")


def check(path):
    """Liefert die Lücken einer Datei als Liste von Texten."""
    with open(path, encoding="utf-8") as handle:
        lines = handle.read().split("\n")
    gaps = []
    if "Zweck" not in "\n".join(lines[:15]):
        gaps.append("%s: Dateikopf fehlt" % path)
    count = 0
    for index, line in enumerate(lines):
        if not FUNC.match(line):
            continue
        count += 1
        above = index - 1
        titled = False
        while above >= 0 and lines[above].strip().startswith("@"):
            titled = titled or lines[above].strip().startswith("@Test(\"")
            above -= 1
        if not titled and not lines[above].strip().startswith("///"):
            gaps.append("%s:%d %s" % (path, index + 1, line.strip()[:80]))
    return count, gaps


def main():
    """Durchläuft alle Swift-Dateien des Projekts und meldet Lücken."""
    total, gaps = 0, []
    for root, dirs, files in os.walk("."):
        dirs[:] = [d for d in dirs if not d.startswith(".")]
        for name in sorted(files):
            if name.endswith(".swift") and name != "Package.swift":
                count, found = check(os.path.join(root, name))
                total += count
                gaps += found
    print("\n".join(gaps))
    print("%d Funktionen geprüft, %d Lücken." % (total, len(gaps)))
    return 1 if gaps else 0


if __name__ == "__main__":
    sys.exit(main())
