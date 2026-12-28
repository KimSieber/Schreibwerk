#!/usr/bin/env python3
"""Prüft die Datenschutz-Manifeste (PrivacyInfo.xcprivacy) gegen Quelltext und Bau.

Zweck: Apple verlangt für bestimmte Schnittstellen eine Begründung im Datenschutz-Manifest
des Bundles, dessen ausführbare Datei sie anspricht („required reason API“). Dieses Werkzeug
stellt je Programmteil – App, SchreibwerkKern, WerkDesign – fest, welche Kategorien der
Quelltext benutzt, und vergleicht sie mit dem Manifest des Programmteils.

Es scheitert, wenn
- eine benutzte Kategorie im Manifest nicht begründet ist,
- ein Manifest fehlt (App und Kern brauchen immer eines, WerkDesign nur bei Bedarf),
- ein Manifest nicht lesbar ist (`plutil -lint`) oder eine Begründung nennt, die Apple für
  die Kategorie nicht kennt,
- ein Manifest Tracking, Tracking-Domains oder erfasste Daten angibt (die App erfasst nichts).
Eine begründete, im Quelltext aber nicht gefundene Kategorie wird nur genannt: Die Symbole
eines Baus können mehr zeigen als die Suche im Quelltext.

Mit `--archiv <Schreibwerk.app>` wird zusätzlich im fertigen Bau nachgesehen: Die Manifeste
liegen in der App und in `Frameworks/SchreibwerkKern.framework`, stimmen mit denen des
Quelltexts überein, und die Symbole jeder ausführbaren Datei (`nm`, dazu die Namen der
Objective-C-Methoden) zeigen keine Kategorie, die das Manifest ihres Bundles nicht begründet.

Stand der Liste: Apple, „Describing use of required reason API“ mit den Seiten zu
`NSPrivacyAccessedAPIType` und `NSPrivacyAccessedAPITypeReasons`, dazu „Privacy manifest
files“ und TN3183 – nachgesehen am 28.12.2026. Ändert Apple die Liste, wird `CATEGORIES`
angepasst und das Datum hier erneuert.

Grenzen: Die Suche im Quelltext arbeitet mit Mustern, nicht mit dem Übersetzer. Abschnitte
für Debug-Bauten zählen mit (strenger als nötig). `creationDate` und `modificationDate`
zählen nur als Schlüssel von Dateiattributen (`.modificationDate` ohne Empfänger davor oder
`FileAttributeKey.…`), nicht als Eigenschaft anderer Typen – `PKStrokePath.creationDate`
von PencilKit ist kein Zeitstempel einer Datei. Apples Prüfung beim Hochladen ersetzt das
Werkzeug nicht.

Aufruf (im Projektordner):
    python3 Werkzeuge/Pruefung/datenschutz_pruefen.py [--archiv <Pfad zu Schreibwerk.app>]
Rückgabewert 1 bei einem Mangel.
"""
import os
import plistlib
import re
import subprocess
import sys

MANIFEST = "PrivacyInfo.xcprivacy"

# Programmteile: Name, Ordner des Quelltexts, Manifest immer verlangt, Ort im fertigen Bau (relativ zur App).
PARTS = [
    ("App", "Schreibwerk", True, ""),
    ("SchreibwerkKern", "Pakete/SchreibwerkKern/Sources/SchreibwerkKern", True, "Frameworks/SchreibwerkKern.framework"),
    ("WerkDesign", "Pakete/WerkDesign/Sources/WerkDesign", False, "Frameworks/WerkDesign.framework"),
]

# Schlüssel von Dateiattributen: ohne Empfänger davor (`[.modificationDate: …]`) oder am Typ selbst.
ATTRIBUTE_KEY = r"(?:(?<![\w)\]?!])|\bFileAttributeKey|\bNSFileAttributeKey)\.(?:creationDate|modificationDate)\b"

# Kategorien nach Apple (Stand 28.12.2026): zulässige Begründungen, Muster im Quelltext,
# Symbole (`nm`) und Namen von Objective-C-Methoden im fertigen Bau.
CATEGORIES = {
    "NSPrivacyAccessedAPICategoryFileTimestamp": {
        "name": "Zeitstempel von Dateien",
        "reasons": ["DDA9.1", "C617.1", "3B52.1", "0A2A.1"],
        "source": [
            ATTRIBUTE_KEY,
            r"\bNSFile(?:Creation|Modification)Date\b",
            r"\bfileModificationDate\b",
            r"\b(?:contentModificationDateKey|creationDateKey)\b",
            r"\bNSURL(?:ContentModification|Creation)DateKey\b",
            r"\bcontentModificationDate\b",
            r"\b(?:getattrlist|getattrlistbulk|fgetattrlist|getattrlistat|stat|fstat|fstatat|lstat)\s*\(",
        ],
        "symbols": [
            "_NSFileCreationDate", "_NSFileModificationDate", "_NSURLContentModificationDateKey", "_NSURLCreationDateKey",
            "_getattrlist", "_getattrlistbulk", "_fgetattrlist", "_getattrlistat", "_stat", "_fstat", "_fstatat", "_lstat",
        ],
        "selectors": ["fileModificationDate"],
    },
    "NSPrivacyAccessedAPICategorySystemBootTime": {
        "name": "Zeit seit dem Systemstart",
        "reasons": ["35F9.1", "8FFB.1", "3D61.1"],
        "source": [r"\bsystemUptime\b", r"\bmach_absolute_time\s*\("],
        "symbols": ["_mach_absolute_time"],
        "selectors": ["systemUptime"],
    },
    "NSPrivacyAccessedAPICategoryDiskSpace": {
        "name": "Speicherplatz",
        "reasons": ["85F4.1", "E174.1", "7D9E.1", "B728.1"],
        "source": [
            r"\bvolumeAvailableCapacity(?:ForImportantUsage|ForOpportunisticUsage)?(?:Key)?\b",
            r"\bvolumeTotalCapacity(?:Key)?\b",
            r"\bNSURLVolume(?:AvailableCapacity(?:ForImportantUsage|ForOpportunisticUsage)?|TotalCapacity)Key\b",
            r"\b(?:systemFreeSize|systemSize|NSFileSystemFreeSize|NSFileSystemSize)\b",
            r"\b(?:statfs|statvfs|fstatfs|fstatvfs|getattrlist|fgetattrlist|getattrlistat)\s*\(",
        ],
        "symbols": [
            "_NSURLVolumeAvailableCapacityKey", "_NSURLVolumeAvailableCapacityForImportantUsageKey",
            "_NSURLVolumeAvailableCapacityForOpportunisticUsageKey", "_NSURLVolumeTotalCapacityKey",
            "_NSFileSystemFreeSize", "_NSFileSystemSize", "_statfs", "_statvfs", "_fstatfs", "_fstatvfs",
            "_getattrlist", "_fgetattrlist", "_getattrlistat",
        ],
        "selectors": [],
    },
    "NSPrivacyAccessedAPICategoryActiveKeyboards": {
        "name": "aktive Tastaturen",
        "reasons": ["3EC4.1", "54BD.1"],
        "source": [r"\bactiveInputModes\b"],
        "symbols": [],
        "selectors": ["activeInputModes"],
    },
    "NSPrivacyAccessedAPICategoryUserDefaults": {
        "name": "UserDefaults",
        "reasons": ["CA92.1", "1C8F.1", "C56D.1", "AC6B.1"],
        "source": [r"\b(?:NS)?UserDefaults\b", r"@AppStorage\b"],
        "symbols": ["_OBJC_CLASS_$_NSUserDefaults"],
        "selectors": [],
    },
}

BLOCK_COMMENT = re.compile(r"/\*.*?\*/", re.S)
LINE_COMMENT = re.compile(r"//[^\n]*")
STRING = re.compile(r'"(?:\\.|[^"\\\n])*"')


def code_of(text):
    """Liefert den Quelltext ohne Kommentare und ohne Inhalte von Zeichenketten; die Zeilen bleiben erhalten."""
    text = BLOCK_COMMENT.sub(lambda match: "\n" * match.group(0).count("\n"), text)
    text = STRING.sub('""', text)
    return LINE_COMMENT.sub("", text)


def used_in_source(folder):
    """Sucht die Kategorien im Quelltext eines Programmteils.

    Liefert je benutzter Kategorie die Fundstellen als Liste von „Datei:Zeile“."""
    found = {}
    for root, dirs, files in os.walk(folder):
        dirs.sort()
        for name in sorted(files):
            if not name.endswith(".swift"):
                continue
            path = os.path.join(root, name)
            with open(path, encoding="utf-8") as handle:
                lines = code_of(handle.read()).split("\n")
            for number, line in enumerate(lines, 1):
                for category, entry in CATEGORIES.items():
                    if any(re.search(pattern, line) for pattern in entry["source"]):
                        found.setdefault(category, []).append("%s:%d" % (path, number))
    return found


def read_manifest(path, faults):
    """Liest ein Manifest und prüft seine festen Angaben.

    Liefert je begründeter Kategorie ihre Begründungen; `None`, wenn das Manifest nicht lesbar ist.
    Mängel kommen als Texte in `faults`."""
    lint = subprocess.run(["plutil", "-lint", path], capture_output=True, text=True)
    if lint.returncode != 0:
        faults.append("%s: nicht lesbar (%s)" % (path, (lint.stdout + lint.stderr).strip()))
        return None
    try:
        with open(path, "rb") as handle:
            content = plistlib.load(handle)
    except Exception as error:  # plistlib meldet je nach Schaden verschiedene Fehlerarten.
        faults.append("%s: nicht lesbar (%s)" % (path, error))
        return None
    if not isinstance(content, dict):
        faults.append("%s: kein Verzeichnis auf oberster Ebene" % path)
        return None
    if content.get("NSPrivacyTracking") is not False:
        faults.append("%s: NSPrivacyTracking muss falsch sein" % path)
    for key in ("NSPrivacyTrackingDomains", "NSPrivacyCollectedDataTypes"):
        if content.get(key) != []:
            faults.append("%s: %s muss vorhanden und leer sein" % (path, key))
    declared = {}
    types = content.get("NSPrivacyAccessedAPITypes")
    if not isinstance(types, list):
        faults.append("%s: NSPrivacyAccessedAPITypes fehlt" % path)
        return declared
    for item in types:
        category = item.get("NSPrivacyAccessedAPIType") if isinstance(item, dict) else None
        reasons = item.get("NSPrivacyAccessedAPITypeReasons") if isinstance(item, dict) else None
        if category not in CATEGORIES:
            faults.append("%s: unbekannte Kategorie %s" % (path, category))
            continue
        if category in declared:
            faults.append("%s: %s steht mehrfach im Manifest" % (path, category))
        if not isinstance(reasons, list) or not reasons:
            faults.append("%s: %s ohne Begründung" % (path, category))
            reasons = []
        for reason in reasons:
            if reason not in CATEGORIES[category]["reasons"]:
                faults.append("%s: %s kennt die Begründung %s nicht" % (path, category, reason))
        declared[category] = list(reasons)
    return declared


def check_sources(faults):
    """Vergleicht je Programmteil den Quelltext mit dem Manifest.

    Liefert je Programmteil die begründeten Kategorien (`None` ohne Manifest); Mängel kommen in `faults`."""
    result = {}
    for name, folder, required, _ in PARTS:
        used = used_in_source(folder)
        path = os.path.join(folder, MANIFEST)
        declared = None
        if os.path.isfile(path):
            declared = read_manifest(path, faults)
        elif required or used:
            faults.append("%s: Manifest fehlt (%s)" % (name, path))
        result[name] = declared
        for category in sorted(used):
            label = CATEGORIES[category]["name"]
            places = used[category]
            if declared is not None and category not in declared:
                faults.append("%s: %s (%s) wird benutzt, aber nicht begründet – z. B. %s" % (name, label, category, places[0]))
            else:
                reasons = ", ".join((declared or {}).get(category, [])) or "–"
                print("%s: %s – %d Stellen in %d Dateien, begründet mit %s" % (
                    name, label, len(places), len({place.rsplit(":", 1)[0] for place in places}), reasons))
        for category in sorted(set(declared or {}) - set(used)):
            print("%s: Hinweis – %s ist begründet, im Quelltext aber nicht gefunden" % (name, CATEGORIES[category]["name"]))
        if not used and declared is None and not required:
            print("%s: keine begründungspflichtige Schnittstelle, kein Manifest nötig" % name)
    return result


def used_in_binary(path):
    """Liest aus einer ausführbaren Datei, welche Kategorien ihre Symbole und Methodennamen zeigen.

    Liefert je Kategorie die gefundenen Namen."""
    listing = subprocess.run(["nm", "-u", path], capture_output=True, text=True, check=True).stdout
    symbols = {line.split()[-1] for line in listing.splitlines() if line.strip()}
    with open(path, "rb") as handle:
        data = handle.read()
    found = {}
    for category, entry in CATEGORIES.items():
        names = [symbol for symbol in entry["symbols"] if symbol in symbols]
        names += [selector for selector in entry["selectors"] if b"\x00" + selector.encode() + b"\x00" in data]
        if names:
            found[category] = names
    return found


def check_build(app, sources, faults):
    """Sieht im fertigen Bau nach: Manifeste an ihrem Ort, gleich denen des Quelltexts, Symbole begründet.

    `app` ist der Pfad zu `Schreibwerk.app`, `sources` das Ergebnis von `check_sources`."""
    for name, folder, required, place in PARTS:
        bundle = os.path.join(app, place) if place else app
        binary = os.path.join(bundle, "Schreibwerk" if not place else os.path.basename(place).replace(".framework", ""))
        if not os.path.isfile(binary):
            faults.append("%s: ausführbare Datei fehlt im Bau (%s)" % (name, binary))
            continue
        used = used_in_binary(binary)
        path = os.path.join(bundle, MANIFEST)
        declared = None
        if os.path.isfile(path):
            declared = read_manifest(path, faults)
            if declared is not None and declared != sources.get(name):
                faults.append("%s: Das Manifest im Bau weicht von dem des Quelltexts ab (%s)" % (name, path))
        elif required or used:
            faults.append("%s: Manifest fehlt im Bau (%s)" % (name, path))
        for category in sorted(used):
            label = CATEGORIES[category]["name"]
            if declared is not None and category not in declared:
                faults.append("%s: Der Bau spricht %s (%s) an, das Manifest begründet es nicht – %s" % (
                    name, label, category, ", ".join(used[category])))
            else:
                print("%s (Bau): %s – %s" % (name, label, ", ".join(used[category])))
        if not used:
            print("%s (Bau): keine begründungspflichtige Schnittstelle in den Symbolen" % name)
        if declared is not None:
            print("%s (Bau): Manifest liegt in %s" % (name, os.path.relpath(path, app)))


def main():
    """Prüft Quelltext und – auf Wunsch – den fertigen Bau; meldet Mängel."""
    arguments = sys.argv[1:]
    app = None
    if len(arguments) == 2 and arguments[0] == "--archiv":
        app = arguments[1]
    elif arguments:
        sys.exit("Aufruf: python3 Werkzeuge/Pruefung/datenschutz_pruefen.py [--archiv <Pfad zu Schreibwerk.app>]")
    faults = []
    sources = check_sources(faults)
    if app is not None:
        if os.path.isdir(app):
            check_build(app, sources, faults)
        else:
            faults.append("Der Bau fehlt: %s" % app)
    for fault in faults:
        print("MANGEL: " + fault)
    print("Datenschutz-Manifeste: %d Mängel." % len(faults))
    return 1 if faults else 0


if __name__ == "__main__":
    sys.exit(main())
