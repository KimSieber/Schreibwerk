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

Seit 0.6 wertet dasselbe Werkzeug aus, was die App sonst noch festhält (`--werte`): die täglichen
Werte des Systems – Gründe für das Beenden der App, Prozessorzeit, Schreibvolumen, Abstürze und
Hänger (`art` = „metrik“) – und die vom Handballenschutz verworfenen Berührungen mit Grund und
Größe (`art` = „beruehrung“).

Aufruf:
  python3 Werkzeuge/Pruefung/protokolle_pruefen.py <Ablageordner> [Build]     (Vorgabe: 11)
  python3 Werkzeuge/Pruefung/protokolle_pruefen.py --werte <Ablageordner>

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


# Was die Zähler des Systems bedeuten; unbekannte erscheinen mit ihrem Namen.
EXIT_REASONS = {
    "cumulativeNormalAppExitCount": "regulär beendet",
    "cumulativeMemoryResourceLimitExitCount": "zu viel Speicher verbraucht",
    "cumulativeMemoryPressureExitCount": "Speicher des Geräts knapp",
    "cumulativeBadAccessExitCount": "Absturz (Speicherzugriff)",
    "cumulativeAbnormalExitCount": "Absturz (Abbruch)",
    "cumulativeIllegalInstructionExitCount": "Absturz (unzulässiger Befehl)",
    "cumulativeAppWatchdogExitCount": "Zeitüberschreitung",
    "cumulativeCPUResourceLimitExitCount": "zu viel Prozessorzeit",
    "cumulativeSuspendedWithLockedFileExitCount": "mit gesperrter Datei angehalten",
    "cumulativeBackgroundTaskAssertionTimeoutExitCount": "Hintergrundaufgabe nicht rechtzeitig beendet",
    "cumulativeBackgroundFetchCompletionTimeoutExitCount": "Hintergrundabruf nicht rechtzeitig beendet",
}


def report_values(root):
    """Fasst je Gerät Beendigungsgründe, Tageswerte, Fehlerberichte und verworfene Berührungen zusammen.

    Parameter: root – Ablageordner.
    Rückgabe: 0, wenn es Einträge gibt, sonst 1.
    """
    logs = os.path.join(root, "Protokoll")
    found = False
    for device in sorted(os.listdir(logs)) if os.path.isdir(logs) else []:
        folder = os.path.join(logs, device)
        if device == "Proben" or device.startswith(".") or not os.path.isdir(folder):
            continue
        exits, days, reports, touches = {}, [], [], {}
        for name in sorted(os.listdir(folder)):
            if not name.endswith(".log"):
                continue
            with open(os.path.join(folder, name), encoding="utf-8", errors="replace") as handle:
                for line in handle:
                    try:
                        entry = json.loads(line)
                    except ValueError:
                        continue
                    values = entry.get("werte") or {}
                    if entry.get("art") == "beruehrung":
                        reason, _, size = (entry.get("angabe") or "").rpartition(", ")
                        touches.setdefault(reason, []).append(int(size.split()[0]) if size.split() else 0)
                    elif entry.get("art") != "metrik":
                        continue
                    elif entry.get("ergebnis") == "Beendigungsgründe":
                        days.append(f"{entry.get('angabe', '?')}: erfasst")
                        for key, value in values.items():
                            place, _, reason = key.rpartition(".")
                            where = "im Hintergrund" if place.startswith("background") else "im Vordergrund"
                            label = f"{EXIT_REASONS.get(reason, reason)} ({where})"
                            exits[label] = exits.get(label, 0) + int(float(value))
                    elif entry.get("ergebnis") in ("Prozessorzeit", "Laufzeit", "Speicher", "Schreibvolumen"):
                        days.append(f"{entry.get('angabe', '?')}: {entry['ergebnis']} "
                                    + ", ".join(f"{key} = {value}" for key, value in sorted(values.items())))
                    else:
                        reports.append(f"{entry.get('ergebnis')}: "
                                       + ", ".join(f"{key} = {value}" for key, value in sorted(values.items()))
                                       + "".join(f"\n      {frame}" for frame in (entry.get("nachher") or [])[:8]))
        if not (exits or days or reports or touches):
            continue
        found = True
        print(f"{device}")
        print("  Gründe für das Beenden der App:")
        for label, count in sorted(exits.items(), key=lambda item: -item[1]):
            print(f"    {count:4}  {label}")
        if not exits:
            print("    keine erfasst")
        for title, lines in (("Tageswerte", days), ("Fehlerberichte", reports)):
            if lines:
                print(f"  {title}:")
                for line in lines:
                    print(f"    {line}")
        if touches:
            print("  Verworfene Berührungen (Anzahl, kleinste, mittlere und größte Auflagefläche in Punkt):")
            for reason, sizes in sorted(touches.items()):
                sizes.sort()
                print(f"    {len(sizes):4}  {reason}: {sizes[0]}, {sizes[len(sizes) // 2]}, {sizes[-1]}")
    if not found:
        print("Keine Tageswerte und keine verworfenen Berührungen im Protokoll. Das System liefert die Werte einmal am Tag, "
              "und nur bei eingeschaltetem Abgleichprotokoll werden sie festgehalten.")
    return 0 if found else 1


def main(arguments):
    """Wertet die Protokolle aus und meldet das Ergebnis.

    Parameter: arguments – Ablageordner und wahlweise die Build-Nummer.
    Rückgabe: Rückgabewert des Programms.
    """
    if len(arguments) == 2 and arguments[0] == "--werte":
        return report_values(arguments[1])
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
