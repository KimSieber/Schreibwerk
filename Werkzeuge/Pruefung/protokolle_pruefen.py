#!/usr/bin/env python3
"""Prüft, ob die Abgleichprotokolle vom Testabend in der Ablage liegen.

Zweck: Auftrag 0.4, Abschnitt 4.3 – der Schritt „Abgleich fertigstellen“ (0.3.7) beginnt erst,
wenn der Testabend mit dem Testbuild gelaufen ist. Erkannt wird das an den Protokollen:
In `Protokoll/` der Ablage liegen Ordner zweier Geräte mit dem genannten Build, und beide
enthalten Einträge „Proben suchen“, die nach dem jeweils letzten „Probe schreiben“ des
anderen Geräts liegen.

Aufbau der Protokolle (siehe `SyncLog` im Kern): je Gerät ein Ordner, je Tag eine Datei
`JJJJ-MM-TT.log`; jede Zeile ein JSON-Objekt. Die erste Zeile nennt das Gerät (`id`, `model`,
`system`, `version`, `build`), jede weitere einen Vorgang (`zeit`, `art`, …).

Aufruf:
  python3 Werkzeuge/Pruefung/protokolle_pruefen.py <Ablageordner> [Build]     (Vorgabe: 11)

Rückgabewert 0, wenn die Protokolle vollständig vorliegen; 1, wenn nicht; 2 bei falschem Aufruf.
Der Ort der Ablage steht nicht in versionierten Dateien.
"""

import json
import os
import sys


def read_device(folder, build):
    """Liest die Protokolle eines Geräts.

    Parameter: folder – Ordner des Geräts; build – verlangte Build-Nummer.
    Rückgabe: (Zeiten „Probe schreiben“, Zeiten „Proben suchen“) aus den Dateien dieses Builds;
    beide Listen leer, wenn es keine Datei dieses Builds gibt.
    """
    written, searched = [], []
    for name in sorted(os.listdir(folder)):
        if not name.endswith(".log"):
            continue
        with open(os.path.join(folder, name), encoding="utf-8", errors="replace") as handle:
            lines = [line for line in handle.read().split("\n") if line.strip()]
        entries = []
        for line in lines:
            try:
                entries.append(json.loads(line))
            except ValueError:
                continue
        if not entries or str(entries[0].get("build", "")) != build:
            continue
        for entry in entries[1:]:
            if entry.get("art") == "probe-schreiben" and entry.get("zeit"):
                written.append(entry["zeit"])
            elif entry.get("art") == "proben-suchen" and entry.get("zeit"):
                searched.append(entry["zeit"])
    return sorted(written), sorted(searched)


def main(arguments):
    """Wertet die Protokolle aus und meldet das Ergebnis.

    Parameter: arguments – Ablageordner und wahlweise die Build-Nummer.
    Rückgabe: Rückgabewert des Programms.
    """
    if len(arguments) not in (1, 2):
        print(__doc__)
        return 2
    logs = os.path.join(arguments[0], "Protokoll")
    build = arguments[1] if len(arguments) == 2 else "11"
    if not os.path.isdir(logs):
        print("Protokolle: kein Ordner „Protokoll“ in der Ablage – der Testabend ist noch nicht gelaufen.")
        return 1
    devices = {}
    for name in sorted(os.listdir(logs)):
        folder = os.path.join(logs, name)
        if name == "Proben" or name.startswith(".") or not os.path.isdir(folder):
            continue
        written, searched = read_device(folder, build)
        if written or searched:
            devices[name] = (written, searched)
    for name, (written, searched) in devices.items():
        print(f"  {name}: {len(written)}-mal „Probe schreiben“, {len(searched)}-mal „Proben suchen“")
    names = sorted(devices)
    for index, first in enumerate(names):
        for second in names[index + 1:]:
            first_written, first_searched = devices[first]
            second_written, second_searched = devices[second]
            # Zeiten sind ISO 8601 in UTC und lassen sich als Text vergleichen.
            if (first_written and second_written
                    and any(time > second_written[-1] for time in first_searched)
                    and any(time > first_written[-1] for time in second_searched)):
                print(f"Protokolle: vollständig – {first} und {second} (Build {build}) haben die Proben des anderen gesucht.")
                return 0
    print(f"Protokolle: unvollständig – es fehlen zwei Geräte mit Build {build}, die nach der letzten Probe des anderen gesucht haben.")
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
