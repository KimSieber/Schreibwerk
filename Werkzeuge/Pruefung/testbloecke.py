#!/usr/bin/env python3
"""Teilt die Tests in Blöcke und prüft, ob jeder geplante Oberflächentest gelaufen ist.

Zweck: Auf dem Rechner arbeiten mehrere Projekte. Ein Prüflauf belegt ihn deshalb nicht am
Stück, sondern in Blöcken von höchstens 30 Minuten, zwischen denen die gemeinsame Sperre frei
wird. Die Oberflächentests liest das Skript aus dem Quelltext; ein neuer Test ist ohne Eintrag
dabei. Die gemessenen Dauern in testdauer.json dienen nur der gleichmäßigen Verteilung.

Aufruf (im Projektordner):
  python3 Werkzeuge/Pruefung/testbloecke.py plan <ipad|iphone>
      eine Zeile je Block: die Tests, durch Leerzeichen getrennt. Der erste Block enthält alle
      Einzeltests, die weiteren die Oberflächentests.
  python3 Werkzeuge/Pruefung/testbloecke.py gelaufen <Protokoll.log> <Test> [<Test> …]
      Rückgabewert 1, wenn ein Oberflächentest im Protokoll weder bestanden noch übersprungen ist.
      Nötig, weil xcodebuild einen Testnamen, den es nicht gibt, ohne Fehler übergeht.
  python3 Werkzeuge/Pruefung/testbloecke.py simulator <Name oder UDID>
      gibt die UDID aus; bei mehreren gleichnamigen Simulatoren die mit dem neuesten System.
"""
import glob
import json
import os
import re
import subprocess
import sys

UNIT_TARGETS = ["SchreibwerkTests", "SchreibwerkKernTests", "WerkDesignTests"]
UI_CLASS = "SchreibwerkUITests/SchreibwerkUITests"
# Die Bildschirmfotos der Webseite entstehen nur über bilder_erzeugen.sh.
LEFT_OUT = {"WebseitenbilderTests.swift"}
# Reine Testzeit je Block in Sekunden; bis zur Grenze von 30 Minuten bleibt Luft für den Start des Simulators.
TARGET = 20 * 60
# Angenommene Dauer eines Tests ohne Messwert.
UNKNOWN = 180
DURATIONS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "testdauer.json")


def ui_tests(folder="SchreibwerkUITests"):
    """Liefert die Namen aller Oberflächentests aus dem Quelltext, sortiert."""
    names = set()
    for path in glob.glob(os.path.join(folder, "**", "*.swift"), recursive=True):
        if os.path.basename(path) in LEFT_OUT:
            continue
        with open(path, encoding="utf-8") as handle:
            names.update(re.findall(r"^\s*(?:@\w+\s+)*func (test\w+)\(\)", handle.read(), re.MULTILINE))
    return sorted(names)


def split(names, durations, target=TARGET):
    """Verteilt die Tests auf Blöcke: die längsten zuerst, jeder in den ersten Block mit Platz.

    Parameter: durations – Name -> Sekunden. Rückgabe: Liste der Blöcke (Listen von Namen).
    Ein Test, der länger dauert als ein Block, bekommt einen eigenen.
    """
    blocks = []
    for name in sorted(names, key=lambda item: (-durations.get(item, UNKNOWN), item)):
        duration = durations.get(name, UNKNOWN)
        for block in blocks:
            if block["sum"] + duration <= target:
                break
        else:
            block = {"sum": 0, "names": []}
            blocks.append(block)
        block["sum"] += duration
        block["names"].append(name)
    return [sorted(block["names"]) for block in blocks]


def plan(device):
    """Gibt die Blöcke eines Geräts aus. Rückgabe: Rückgabewert des Skripts."""
    with open(DURATIONS, encoding="utf-8") as handle:
        durations = json.load(handle)["sekunden"][device]
    names = ui_tests()
    if not names:
        print("Keine Oberflächentests gefunden (Aufruf im Projektordner?)", file=sys.stderr)
        return 1
    print(" ".join(UNIT_TARGETS))
    for block in split(names, durations):
        print(" ".join("%s/%s" % (UI_CLASS, name) for name in block))
    return 0


def missing(log, tests):
    """Nennt die Oberflächentests, die im Protokoll weder bestanden noch übersprungen sind."""
    done = set(re.findall(r"Test Case '-\[\S+ (\w+)\]' (?:passed|skipped)", log))
    return [test for test in tests if "/" in test and test.rsplit("/", 1)[1] not in done]


def simulator(wanted, listing):
    """Sucht einen Simulator nach Name oder UDID.

    Parameter: listing – Ausgabe von `simctl list devices available --json`. Rückgabe: UDID oder None.
    """
    found = []
    for runtime, devices in listing["devices"].items():
        if "iOS" not in runtime:
            continue
        version = [int(number) for number in re.findall(r"\d+", runtime.rsplit("iOS", 1)[1])]
        for device in devices:
            if wanted in (device["name"], device["udid"]):
                found.append((version, device["udid"]))
    return max(found)[1] if found else None


def main(arguments):
    """Wertet den Aufruf aus. Rückgabe: Rückgabewert des Skripts."""
    if len(arguments) == 2 and arguments[0] == "plan" and arguments[1] in ("ipad", "iphone"):
        return plan(arguments[1])
    if len(arguments) >= 3 and arguments[0] == "gelaufen":
        with open(arguments[1], encoding="utf-8", errors="replace") as handle:
            left = missing(handle.read(), arguments[2:])
        for test in left:
            print("Nicht bestanden oder nicht gelaufen: %s" % test)
        return 1 if left else 0
    if len(arguments) == 2 and arguments[0] == "simulator":
        output = subprocess.run(["xcrun", "simctl", "list", "devices", "available", "--json"],
                                check=True, capture_output=True, text=True).stdout
        udid = simulator(arguments[1], json.loads(output))
        if udid is None:
            print("Simulator nicht gefunden: %s" % arguments[1], file=sys.stderr)
            return 1
        print(udid)
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
