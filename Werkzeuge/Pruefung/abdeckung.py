#!/usr/bin/env python3
"""Fasst einen Abdeckungsbericht von xccov zusammen.

Zweck: Gesamtabdeckung der eigenen Quellen (ohne Testziele) ausgeben und die Dateien
nennen, die unter der Schwelle liegen.
Aufruf: python3 Werkzeuge/Pruefung/abdeckung.py <abdeckung.json> [Schwelle in Prozent, Vorgabe 90]
Der Bericht entsteht mit: xcrun xccov view --report --json <Ergebnis.xcresult> > abdeckung.json
"""
import json
import sys


def main():
    """Liest den Bericht und gibt Gesamtwert und Dateien unter der Schwelle aus."""
    report = json.load(open(sys.argv[1]))
    limit = float(sys.argv[2]) if len(sys.argv) > 2 else 90
    rows = []
    for target in report["targets"]:
        if "Tests" in target["name"]:
            continue
        for entry in target["files"]:
            if "/Tests/" in entry["path"] or "DerivedData" in entry["path"]:
                continue
            rows.append((target["name"], entry["name"], entry["coveredLines"], entry["executableLines"]))
    covered = sum(row[2] for row in rows)
    total = sum(row[3] for row in rows)
    print("GESAMT %.1f%% (%d/%d Zeilen, %d Dateien)" % (100.0 * covered / max(total, 1), covered, total, len(rows)))
    for row in sorted(rows, key=lambda r: r[2] / max(r[3], 1)):
        share = 100.0 * row[2] / max(row[3], 1)
        if share < limit:
            print("  %5.1f%%  %4d/%4d  %s  [%s]" % (share, row[2], row[3], row[1], row[0]))
    return 0 if 100.0 * covered / max(total, 1) >= limit else 1


if __name__ == "__main__":
    sys.exit(main())
