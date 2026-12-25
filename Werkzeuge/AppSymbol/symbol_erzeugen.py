#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
symbol_erzeugen.py – Schreibwerk
Autor: Kim Sieber (erstellt mit Claude)
Erstellt: 13.12.2026 (v0.1.2)

Zweck: Erzeugt aus der Vektorquelle des App-Symbols alle Bilder des
Asset-Katalogs und dessen Inhaltsverzeichnis.

    python3 Werkzeuge/AppSymbol/symbol_erzeugen.py
    python3 Werkzeuge/AppSymbol/symbol_erzeugen.py --vorschau <Ordner>

Verarbeitung:
1. Aus AppSymbol.svg (hell) entstehen über erscheinungsbilder.json die
   Fassungen „dunkel“ und „getönt“: Farben der Elemente werden anhand
   ihrer Kennung (id) ersetzt. Dasselbe geschieht mit AppSymbol-klein.svg,
   der vereinfachten Fassung für kleine Größen.
2. Jede Größe der Tabelle GROESSEN wird in allen drei Erscheinungsbildern
   als PNG ohne Alphakanal geschrieben (svg_rendern.swift). Bis
   KLEIN_BIS Bildpunkte Kantenlänge dient die vereinfachte Fassung.
3. Contents.json des Symbolsatzes wird neu geschrieben; Bilder, die nicht
   mehr dazugehören, werden entfernt.

Mit --vorschau entstehen zusätzlich drei Bilder mit 1024 Bildpunkten
(hell, dunkel, getönt) im angegebenen Ordner.

Abhängigkeiten: Python 3 (nur Standardbibliothek), Swift mit AppKit
(Xcode auf dem Mac).
"""

import argparse
import json
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

HIER = Path(__file__).resolve().parent
WURZEL = HIER.parent.parent
SYMBOLSATZ = WURZEL / "Schreibwerk" / "Assets.xcassets" / "AppIcon.appiconset"
SVG_NS = "http://www.w3.org/2000/svg"

# Erscheinungsbilder: Name, Namenszusatz der Datei, Eintrag im Katalog (None = Standard).
ERSCHEINUNGSBILDER = [
    ("hell", "", None),
    ("dunkel", "-Dunkel", "dark"),
    ("getoent", "-Getoent", "tinted"),
]

# Größen in Punkt und Maßstab: Benachrichtigungen (20), Einstellungen (29),
# Spotlight (38, 40), Home-Bildschirm iPhone (60), iPad (64, 68, 76, 83,5)
# und die Ausgangsgröße 1024.
GROESSEN = [
    ("20", 2), ("20", 3),
    ("29", 2), ("29", 3),
    ("38", 2), ("38", 3),
    ("40", 2), ("40", 3),
    ("60", 2), ("60", 3),
    ("64", 2), ("64", 3),
    ("68", 2),
    ("76", 2),
    ("83.5", 2),
    ("1024", 1),
]

# Bis zu dieser Kantenlänge in Bildpunkten wird die vereinfachte Fassung verwendet.
KLEIN_BIS = 80


def variante(quelle: Path, farben: dict, ziel: Path) -> None:
    """Schreibt eine Fassung der SVG-Datei mit ersetzten Farben.

    Parameter:
        quelle: SVG-Datei des hellen Erscheinungsbilds.
        farben: je Kennung (id) die zu setzenden Attribute; leer = unverändert.
        ziel: Pfad der erzeugten SVG-Datei.
    """
    ET.register_namespace("", SVG_NS)
    baum = ET.parse(quelle)
    nach_kennung = {element.get("id"): element for element in baum.iter() if element.get("id")}
    for kennung, attribute in farben.items():
        element = nach_kennung.get(kennung)
        if element is None:
            continue  # die vereinfachte Fassung kennt nicht jedes Element
        for name, wert in attribute.items():
            element.set(name, wert)
    baum.write(ziel, encoding="utf-8", xml_declaration=True)


def bildpunkte(punkt: str, massstab: int) -> int:
    """Kantenlänge in Bildpunkten.

    Parameter:
        punkt: Größe in Punkt als Text, z. B. "83.5".
        massstab: 1, 2 oder 3.
    Rückgabe: Kantenlänge, gerundet.
    """
    return round(float(punkt) * massstab)


def dateiname(punkt: str, massstab: int, zusatz: str) -> str:
    """Dateiname eines Symbolbilds.

    Parameter:
        punkt: Größe in Punkt als Text.
        massstab: 1, 2 oder 3.
        zusatz: Namenszusatz des Erscheinungsbilds.
    Rückgabe: z. B. "AppIcon-60@3x-Dunkel.png"; die Ausgangsgröße heißt "AppIcon.png".
    """
    if punkt == "1024":
        return f"AppIcon{zusatz}.png"
    return f"AppIcon-{punkt}@{massstab}x{zusatz}.png"


def rendern(auftraege: list) -> None:
    """Lässt svg_rendern.swift die Aufträge ausführen.

    Parameter:
        auftraege: Liste aus {"svg", "png", "groesse"}.
    """
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as liste:
        json.dump(auftraege, liste)
    try:
        ergebnis = subprocess.run(["swift", str(HIER / "svg_rendern.swift"), liste.name])
    finally:
        # Die Auftragsliste verschwindet auch dann, wenn der Aufruf scheitert oder abgebrochen wird.
        Path(liste.name).unlink(missing_ok=True)
    if ergebnis.returncode != 0:
        sys.exit("Umrechnen der SVG-Dateien fehlgeschlagen.")


def main() -> int:
    """Erzeugt Symbolbilder, Inhaltsverzeichnis und auf Wunsch die Vorschau.

    Rückgabe: 0 bei Erfolg.
    """
    parser = argparse.ArgumentParser(description="Erzeugt die Bilder des App-Symbols aus der Vektorquelle.")
    parser.add_argument("--vorschau", metavar="ORDNER", help="zusätzlich drei Vorschaubilder (1024 px) in diesen Ordner schreiben")
    argumente = parser.parse_args()

    farbtabelle = json.loads((HIER / "erscheinungsbilder.json").read_text(encoding="utf-8"))
    SYMBOLSATZ.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory() as arbeitsordner:
        arbeit = Path(arbeitsordner)
        quellen = {}
        for name, _, _ in ERSCHEINUNGSBILDER:
            for fassung, datei in (("gross", "AppSymbol.svg"), ("klein", "AppSymbol-klein.svg")):
                ziel = arbeit / f"{fassung}-{name}.svg"
                variante(HIER / datei, farbtabelle.get(name, {}), ziel)
                quellen[(fassung, name)] = ziel

        auftraege = []
        bilder = []
        for punkt, massstab in GROESSEN:
            kante = bildpunkte(punkt, massstab)
            fassung = "klein" if kante <= KLEIN_BIS else "gross"
            for name, zusatz, katalogwert in ERSCHEINUNGSBILDER:
                datei = dateiname(punkt, massstab, zusatz)
                auftraege.append({"svg": str(quellen[(fassung, name)]), "png": str(SYMBOLSATZ / datei), "groesse": kante})
                eintrag = {"filename": datei, "idiom": "universal", "platform": "ios", "size": f"{punkt}x{punkt}"}
                if punkt != "1024":
                    eintrag["scale"] = f"{massstab}x"
                if katalogwert:
                    eintrag["appearances"] = [{"appearance": "luminosity", "value": katalogwert}]
                bilder.append(eintrag)

        if argumente.vorschau:
            vorschau = Path(argumente.vorschau)
            vorschau.mkdir(parents=True, exist_ok=True)
            for name, _, _ in ERSCHEINUNGSBILDER:
                auftraege.append({
                    "svg": str(quellen[("gross", name)]),
                    "png": str(vorschau / f"AppSymbol_Vorschau_{name}.png"),
                    "groesse": 1024,
                })

        rendern(auftraege)

    erwartet = {eintrag["filename"] for eintrag in bilder}
    for alt in SYMBOLSATZ.glob("*.png"):
        if alt.name not in erwartet:
            alt.unlink()
    inhalt = {"images": bilder, "info": {"author": "xcode", "version": 1}}
    (SYMBOLSATZ / "Contents.json").write_text(json.dumps(inhalt, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"{len(bilder)} Symbolbilder nach {SYMBOLSATZ.relative_to(WURZEL)} geschrieben.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
