#!/usr/bin/env python3
"""Prüft die Vorlagen des Bereichs „Zeichnen lernen“ und zeichnet den Übersichtsbogen.

Zweck: Die Vorlagen liegen als Daten in den Ressourcen der App (Schreibwerk/Zeichnen/vorlagen.json).
Das Werkzeug prüft sie nach denselben Regeln wie der Kern (SketchCheck): vollständig (Kennung, Gruppe,
Name und Hinweis je Schritt in beiden Sprachen, mindestens ein Strich), in den Grenzen des Zeichenfelds
(100 × 100 Einheiten, 4 Einheiten Rand), kein Strich ohne Ausdehnung, eindeutige Kennungen, mindestens
8 Vorlagen je Gruppe und 60 insgesamt.

Aufruf:  python3 Werkzeuge/Zeichnen/vorlagen_pruefen.py [--bogen <Bild.png>] [Vorlagendatei]
         (im Projektordner; Rückgabewert 1 bei Beanstandungen)
Mit --bogen entsteht zusätzlich ein Übersichtsbogen aller Vorlagen als Bild; er dient der Sichtprüfung und
liegt unter Documentation/Intern/. Dafür braucht es das Python-Paket Pillow in der Version aus
Werkzeuge/requirements.txt – Aufruf dann mit der Umgebung der Werkzeuge (einrichten mit Werkzeuge/umgebung.sh):
         Werkzeuge/.venv/bin/python3 Werkzeuge/Zeichnen/vorlagen_pruefen.py --bogen <Bild.png>
Die Vorlagen selbst schreibt Werkzeuge/Zeichnen/vorlagen_bauen.py.
"""
import json
import math
import re
import sys

DATEI = "Schreibwerk/Zeichnen/vorlagen.json"
FELD = 100.0
RAND = 4.0
MINDESTENS = 60
JE_GRUPPE = 8
KLEINSTE_LAENGE = 2.0
GRUPPEN = {
    "shapes": "Grundformen",
    "frames": "Rahmen und Sprechblasen",
    "arrows": "Pfeile und Verbinder",
    "figures": "Figuren",
    "objects": "Gegenstände und Symbole",
    "highlights": "Hervorhebungen",
}
KENNUNG = re.compile(r"^[a-z0-9]{1,40}$")


def verdichtet(punkte, schritt):
    """Fügt zwischen den Punkten eines Linienzugs weitere ein, bis kein Abstand größer als der Schritt ist."""
    if not punkte:
        return []
    ergebnis = [punkte[0]]
    for (ax, ay), (bx, by) in zip(punkte, punkte[1:]):
        teile = max(int(math.ceil(math.hypot(bx - ax, by - ay) / schritt)), 1)
        for teil in range(1, teile + 1):
            ergebnis.append((ax + (bx - ax) * teil / teile, ay + (by - ay) * teil / teile))
    return ergebnis


def bogen(mitte, halbmesser, von, weite, schritt):
    """Punkte auf einem Bogen einer Ellipse; Winkel in Grad, positive laufen im Uhrzeigersinn."""
    laenge = abs(weite) * math.pi / 180 * max(abs(halbmesser[0]), abs(halbmesser[1]))
    teile = max(int(math.ceil(laenge / schritt)), 8)
    punkte = []
    for teil in range(teile + 1):
        winkel = math.radians(von + weite * teil / teile)
        punkte.append((mitte[0] + halbmesser[0] * math.cos(winkel), mitte[1] + halbmesser[1] * math.sin(winkel)))
    return punkte


def kurve(punkte, schritt):
    """Punkte auf einer weichen Kurve durch die gegebenen Punkte (Catmull-Rom, wie im Kern)."""
    if len(punkte) <= 2:
        return verdichtet(punkte, schritt)
    ergebnis = [punkte[0]]
    for index in range(len(punkte) - 1):
        davor, start = punkte[max(index - 1, 0)], punkte[index]
        ende, danach = punkte[index + 1], punkte[min(index + 2, len(punkte) - 1)]
        teile = max(int(math.ceil(math.hypot(ende[0] - start[0], ende[1] - start[1]) * 1.3 / schritt)), 4)
        for teil in range(1, teile + 1):
            t = teil / teile
            ergebnis.append(tuple(
                0.5 * (2 * start[k] + (ende[k] - davor[k]) * t + (2 * davor[k] - 5 * start[k] + 4 * ende[k] - danach[k]) * t * t
                       + (3 * start[k] - davor[k] - 3 * ende[k] + danach[k]) * t ** 3)
                for k in (0, 1)))
    return ergebnis


def rechteck(rahmen, ecke, schritt):
    """Punkte auf dem Umriss eines Rechtecks, bei runden Ecken mit Viertelbögen."""
    x, y, breite, hoehe = rahmen
    r = min(max(ecke, 0), min(breite, hoehe) / 2)
    if r <= 0:
        return verdichtet([(x, y), (x + breite, y), (x + breite, y + hoehe), (x, y + hoehe), (x, y)], schritt)
    umriss = [(x + r, y)]
    umriss += bogen((x + breite - r, y + r), (r, r), -90, 90, schritt)
    umriss += bogen((x + breite - r, y + hoehe - r), (r, r), 0, 90, schritt)
    umriss += bogen((x + r, y + hoehe - r), (r, r), 90, 90, schritt)
    umriss += bogen((x + r, y + r), (r, r), 180, 90, schritt)
    umriss.append((x + r, y))
    return verdichtet(umriss, schritt)


def punkte_des_strichs(strich, schritt=1.0):
    """Liefert die Punktfolge eines Strichs im Zeichenfeld; wirft ValueError bei unbrauchbaren Angaben."""
    art = strich.get("kind")
    if art in ("line", "polygon", "curve"):
        punkte = [tuple(float(v) for v in p) for p in strich["points"]]
        if any(len(p) != 2 for p in punkte):
            raise ValueError("Punkt braucht zwei Zahlen")
        if art == "line":
            return verdichtet(punkte, schritt)
        if art == "polygon":
            return verdichtet(punkte + punkte[:1], schritt)
        return kurve(punkte, schritt)
    if art == "rect":
        rahmen = [float(v) for v in strich["frame"]]
        if len(rahmen) != 4:
            raise ValueError("Rahmen braucht vier Zahlen")
        return rechteck(rahmen, float(strich.get("corner", 0)), schritt)
    if art == "ellipse":
        mitte, halbmesser = [float(v) for v in strich["center"]], [float(v) for v in strich["radius"]]
        if len(mitte) != 2 or len(halbmesser) != 2:
            raise ValueError("Mittelpunkt und Halbmesser brauchen je zwei Zahlen")
        return bogen(mitte, halbmesser, float(strich.get("from", 0)), float(strich.get("sweep", 360)), schritt)
    raise ValueError("unbekannte Grundform %r" % art)


def text_fehlt(text):
    """Prüft, ob ein Text in einer der beiden Sprachen fehlt."""
    return not isinstance(text, dict) or not str(text.get("de", "")).strip() or not str(text.get("en", "")).strip()


def pruefen(daten):
    """Prüft alle Vorlagen und liefert die Beanstandungen als Liste von Texten."""
    maengel = []
    if daten.get("formatVersion") != 1:
        maengel.append("formatVersion ist nicht 1")
    vorlagen = daten.get("templates", [])
    gesehen = set()
    zahl = {gruppe: 0 for gruppe in GRUPPEN}
    for vorlage in vorlagen:
        kennung = str(vorlage.get("id", ""))
        if not KENNUNG.match(kennung):
            maengel.append("%r: Kennung nur aus Kleinbuchstaben a–z und Ziffern, höchstens 40 Zeichen" % kennung)
        if kennung in gesehen:
            maengel.append("%s: Kennung doppelt" % kennung)
        gesehen.add(kennung)
        if vorlage.get("group") not in GRUPPEN:
            maengel.append("%s: unbekannte Gruppe %r" % (kennung, vorlage.get("group")))
        else:
            zahl[vorlage["group"]] += 1
        if text_fehlt(vorlage.get("name")):
            maengel.append("%s: Name fehlt in einer Sprache" % kennung)
        striche = vorlage.get("strokes", [])
        if not striche:
            maengel.append("%s: kein Strich" % kennung)
        for nummer, strich in enumerate(striche, start=1):
            if text_fehlt(strich.get("hint")):
                maengel.append("%s, Strich %d: Hinweis fehlt in einer Sprache" % (kennung, nummer))
            try:
                punkte = punkte_des_strichs(strich)
            except (KeyError, TypeError, ValueError) as fehler:
                maengel.append("%s, Strich %d: unbrauchbare Angaben (%s)" % (kennung, nummer, fehler))
                continue
            laenge = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(punkte, punkte[1:]))
            if len(punkte) < 2 or not all(math.isfinite(v) for p in punkte for v in p) or laenge < KLEINSTE_LAENGE:
                maengel.append("%s, Strich %d: ohne Ausdehnung" % (kennung, nummer))
            elif any(v < RAND - 0.001 or v > FELD - RAND + 0.001 for p in punkte for v in p):
                maengel.append("%s, Strich %d: ragt über das Zeichenfeld (%g … %g)" % (kennung, nummer, RAND, FELD - RAND))
    for gruppe, anzahl in zahl.items():
        if anzahl < JE_GRUPPE:
            maengel.append("Gruppe „%s“: nur %d Vorlagen, verlangt sind %d" % (GRUPPEN[gruppe], anzahl, JE_GRUPPE))
    if len(vorlagen) < MINDESTENS:
        maengel.append("nur %d Vorlagen, verlangt sind %d" % (len(vorlagen), MINDESTENS))
    return maengel, zahl


def bogen_zeichnen(daten, ziel):
    """Zeichnet alle Vorlagen nach Gruppen auf einen Übersichtsbogen und legt ihn als Bild ab."""
    from PIL import Image, ImageDraw, ImageFont

    def schrift(groesse):
        """Liefert eine Schrift in der gewünschten Größe; ohne Systemschrift die eingebaute."""
        for pfad in ("/System/Library/Fonts/Helvetica.ttc", "/System/Library/Fonts/Supplemental/Arial.ttf"):
            try:
                return ImageFont.truetype(pfad, groesse)
            except OSError:
                continue
        return ImageFont.load_default()

    spalten, feld, abstand, rand, titel = 8, 190, 46, 40, 64
    vorlagen = daten.get("templates", [])
    zeilen = sum(math.ceil(sum(1 for v in vorlagen if v.get("group") == g) / spalten) for g in GRUPPEN)
    breite = 2 * rand + spalten * feld + (spalten - 1) * 16
    hoehe = 2 * rand + 70 + len(GRUPPEN) * titel + zeilen * (feld + abstand)
    bild = Image.new("RGB", (breite, hoehe), "white")
    stift = ImageDraw.Draw(bild)
    stift.text((rand, rand), "Schreibwerk – Zeichnen lernen: %d Vorlagen" % len(vorlagen), fill="#111111", font=schrift(34))
    y = rand + 70
    klein, mittel = schrift(17), schrift(24)
    for gruppe, name in GRUPPEN.items():
        eintraege = [v for v in vorlagen if v.get("group") == gruppe]
        stift.text((rand, y + 16), "%s (%d)" % (name, len(eintraege)), fill="#185FA5", font=mittel)
        y += titel
        for index, vorlage in enumerate(eintraege):
            x = rand + (index % spalten) * (feld + 16)
            oben = y + (index // spalten) * (feld + abstand)
            stift.rectangle([x, oben, x + feld, oben + feld], outline="#D0D0D0")
            for strich in vorlage.get("strokes", []):
                try:
                    punkte = punkte_des_strichs(strich, 0.5)
                except (KeyError, TypeError, ValueError):
                    continue
                stift.line([(x + px * feld / FELD, oben + py * feld / FELD) for px, py in punkte], fill="#111111", width=4, joint="curve")
            stift.text((x, oben + feld + 6), "%s · %d" % (vorlage.get("name", {}).get("de", "?"), len(vorlage.get("strokes", []))),
                       fill="#333333", font=klein)
        y += math.ceil(len(eintraege) / spalten) * (feld + abstand)
    bild.save(ziel)


def main():
    """Liest die Vorlagendatei, meldet Beanstandungen und zeichnet auf Wunsch den Übersichtsbogen."""
    argumente = sys.argv[1:]
    ziel = None
    if "--bogen" in argumente:
        stelle = argumente.index("--bogen")
        if stelle + 1 >= len(argumente):
            print("--bogen braucht den Namen der Bilddatei")
            return 2
        ziel = argumente[stelle + 1]
        del argumente[stelle:stelle + 2]
    datei = argumente[0] if argumente else DATEI
    try:
        with open(datei, encoding="utf-8") as quelle:
            daten = json.load(quelle)
    except (OSError, ValueError) as fehler:
        print("Vorlagendatei nicht lesbar: %s" % fehler)
        return 1
    maengel, zahl = pruefen(daten)
    for mangel in maengel:
        print("BEANSTANDUNG: " + mangel)
    striche = sum(len(v.get("strokes", [])) for v in daten.get("templates", []))
    print("%d Vorlagen mit %d Strichen in %d Gruppen (%s), %d Beanstandungen." % (
        len(daten.get("templates", [])), striche, len(GRUPPEN), ", ".join("%s %d" % (GRUPPEN[g], n) for g, n in zahl.items()), len(maengel)))
    if ziel:
        bogen_zeichnen(daten, ziel)
        print("Übersichtsbogen: %s" % ziel)
    return 1 if maengel else 0


if __name__ == "__main__":
    sys.exit(main())
