#!/usr/bin/env python3
"""Baut die Vorlagen des Bereichs „Zeichnen lernen“ als Daten der App.

Zweck: Die Vorlagen sind eigene Zeichnungen aus Grundformen (Linie, Vieleck, Kurve, Rechteck, Ellipse und
Bogen). Sie stehen hier als Quelltext – je Vorlage Kennung, Gruppe, Name und Striche mit Hinweis in Deutsch und
Englisch – und werden daraus als Schreibwerk/Zeichnen/vorlagen.json geschrieben. Die versionierte Datei
entsteht ausschließlich aus diesem Werkzeug; wer eine Vorlage ändert oder ergänzt, tut es hier.

Aufruf:  python3 Werkzeuge/Zeichnen/vorlagen_bauen.py [Zieldatei]
         (im Projektordner; ohne Zieldatei wird Schreibwerk/Zeichnen/vorlagen.json geschrieben)
Danach:  python3 Werkzeuge/Zeichnen/vorlagen_pruefen.py

Abhängigkeiten: nur die Standardbibliothek.
"""
import json
import math
import sys

ZIEL = "Schreibwerk/Zeichnen/vorlagen.json"

def r1(v):
    """Rundet auf eine Nachkommastelle; ganze Werte bleiben ganze Zahlen."""
    v = round(float(v), 1)
    return int(v) if v == int(v) else v

def pts(points):
    """Liefert Punkte als Liste gerundeter Wertepaare."""
    return [[r1(x), r1(y)] for x, y in points]

def L(de, en, *points):
    """Strich „Linie“ durch die Punkte, mit Hinweis in beiden Sprachen."""
    return {"hint": {"de": de, "en": en}, "kind": "line", "points": pts(points)}

def P(de, en, *points):
    """Strich „Vieleck“ (geschlossen) durch die Punkte, mit Hinweis in beiden Sprachen."""
    return {"hint": {"de": de, "en": en}, "kind": "polygon", "points": pts(points)}

def C(de, en, *points):
    """Strich „Kurve“ durch die Punkte, mit Hinweis in beiden Sprachen."""
    return {"hint": {"de": de, "en": en}, "kind": "curve", "points": pts(points)}

def R(de, en, x, y, w, h, corner=0):
    """Strich „Rechteck“ mit Lage, Größe und auf Wunsch runden Ecken."""
    s = {"hint": {"de": de, "en": en}, "kind": "rect", "frame": [r1(x), r1(y), r1(w), r1(h)]}
    if corner:
        s["corner"] = r1(corner)
    return s

def E(de, en, cx, cy, rx, ry=None, start=0, sweep=360):
    """Strich „Ellipse“ oder Bogen: Mitte, Halbmesser, Anfangswinkel und überstrichener Winkel in Grad."""
    return {"hint": {"de": de, "en": en}, "kind": "ellipse", "center": [r1(cx), r1(cy)],
            "radius": [r1(rx), r1(rx if ry is None else ry)], "from": r1(start), "sweep": r1(sweep)}

def on(cx, cy, radius, deg):
    """Punkt auf einem Kreis um die Mitte beim Winkel in Grad."""
    a = math.radians(deg)
    return (cx + radius * math.cos(a), cy + radius * math.sin(a))

def head(de, en, tip, deg, size=20, spread=35):
    """Pfeilspitze an einem Punkt: zwei Schenkel gegen die Richtung des Pfeils."""
    a, b = math.radians(deg - spread), math.radians(deg + spread)
    return L(de, en, (tip[0] - size * math.cos(a), tip[1] - size * math.sin(a)), tip,
             (tip[0] - size * math.cos(b), tip[1] - size * math.sin(b)))

def arcAB(de, en, A, B, d=0):
    """Bogen von A nach B; `d` verschiebt die Mitte des Kreises quer zur Strecke."""
    dx, dy = B[0] - A[0], B[1] - A[1]
    length = math.hypot(dx, dy)
    cx, cy = (A[0] + B[0]) / 2 + d * dy / length, (A[1] + B[1]) / 2 - d * dx / length
    radius = math.hypot(A[0] - cx, A[1] - cy)
    a = math.degrees(math.atan2(A[1] - cy, A[0] - cx))
    b = math.degrees(math.atan2(B[1] - cy, B[0] - cx))
    return E(de, en, cx, cy, radius, radius, a, (b - a) % 360)

def star(cx, cy, outer, inner, spikes, start=-90):
    """Eckpunkte eines Sterns, abwechselnd außen und innen."""
    out = []
    for k in range(spikes * 2):
        out.append(on(cx, cy, outer if k % 2 == 0 else inner, start + k * 180 / spikes))
    return out

T = []
def add(id, group, de, en, *strokes):
    """Nimmt eine Vorlage in die Liste auf."""
    T.append({"id": id, "group": group, "name": {"de": de, "en": en}, "strokes": list(strokes)})

# ---------------------------------------------------------------- Grundformen
G = "shapes"
add("linie", G, "Waagerechte Linie", "Horizontal line",
    L("Zieh eine ruhige Linie von links nach rechts.", "Draw a steady line from left to right.", (12, 50), (88, 50)))
add("senkrechte", G, "Senkrechte Linie", "Vertical line",
    L("Zieh eine Linie von oben nach unten.", "Draw a line from top to bottom.", (50, 12), (50, 88)))
add("schraege", G, "Schräge Linie", "Diagonal line",
    L("Zieh eine Linie von links unten nach rechts oben.", "Draw a line from bottom left to top right.", (16, 84), (84, 16)))
add("kreis", G, "Kreis", "Circle",
    E("Beginne oben und zieh den Kreis in einem Zug herum.", "Start at the top and draw the circle in one go.", 50, 50, 34, 34, -90, 360))
add("oval", G, "Oval", "Oval",
    E("Zieh ein flaches Oval – breiter als hoch.", "Draw a flat oval, wider than it is tall.", 50, 50, 40, 24, -90, 360))
add("quadrat", G, "Quadrat", "Square",
    R("Vier gleich lange Seiten: oben beginnen, im Uhrzeigersinn herum.", "Four sides of equal length: start at the top, go clockwise.", 18, 18, 64, 64))
add("rechteck", G, "Rechteck", "Rectangle",
    R("Zwei lange und zwei kurze Seiten, die Ecken bleiben eckig.", "Two long and two short sides, keep the corners sharp.", 10, 28, 80, 44))
add("dreieck", G, "Dreieck", "Triangle",
    P("Von der Spitze nach rechts unten, zur linken Ecke und zurück.", "From the tip down to the right, across to the left corner and back.", (50, 14), (88, 82), (12, 82)))
add("raute", G, "Raute", "Diamond",
    P("Vier Ecken: oben, rechts, unten, links.", "Four corners: top, right, bottom, left.", (50, 10), (86, 50), (50, 90), (14, 50)))
add("bogen", G, "Bogen", "Arc",
    E("Zieh einen halben Kreis von links über oben nach rechts.", "Draw half a circle from the left over the top to the right.", 50, 68, 38, 38, 180, 180))
add("welle", G, "Wellenlinie", "Wavy line",
    C("Lass die Linie gleichmäßig auf und ab schwingen.", "Let the line swing evenly up and down.", (10, 50), (24, 36), (38, 50), (52, 64), (66, 50), (80, 36), (90, 50)))
add("zickzack", G, "Zickzacklinie", "Zigzag line",
    L("Gleich lange Zacken: hoch, runter, hoch, runter.", "Spikes of equal length: up, down, up, down.", (10, 62), (26, 38), (42, 62), (58, 38), (74, 62), (90, 38)))
add("spirale", G, "Spirale", "Spiral",
    C("Beginne in der Mitte und lass die Linie nach außen wachsen.", "Start in the middle and let the line grow outwards.",
      *[on(50, 50, 3 + 33 * k / 30, k * 30) for k in range(31)]))
add("stern", G, "Stern", "Star",
    P("Fünf Zacken: von der Spitze abwechselnd nach innen und außen.", "Five points: from the tip, go in and out in turn.", *star(50, 53, 40, 16, 5)))
add("wuerfel", G, "Würfel", "Cube",
    R("Zeichne die vordere Fläche als Quadrat.", "Draw the front face as a square.", 14, 34, 52, 52),
    L("Setz die obere Fläche schräg nach hinten an.", "Add the top face, slanting to the back.", (14, 34), (34, 14), (86, 14), (66, 34)),
    L("Schließ die rechte Seite.", "Close the right side.", (86, 14), (86, 66), (66, 86)))
add("zylinder", G, "Zylinder", "Cylinder",
    E("Zeichne oben ein flaches Oval.", "Draw a flat oval at the top.", 50, 24, 30, 12, -90, 360),
    L("Zieh die linke Seite nach unten.", "Draw the left side downwards.", (20, 24), (20, 76)),
    L("Zieh die rechte Seite nach unten.", "Draw the right side downwards.", (80, 24), (80, 76)),
    E("Verbinde unten mit einem halben Oval.", "Join the bottom with half an oval.", 50, 76, 30, 12, 0, 180))

# ------------------------------------------------- Rahmen und Sprechblasen
G = "frames"
add("rahmen", G, "Einfacher Rahmen", "Simple frame",
    R("Zieh ein breites Rechteck – darin ist Platz für Text.", "Draw a wide rectangle with room for text inside.", 8, 22, 84, 56))
add("rahmenrund", G, "Runder Rahmen", "Rounded frame",
    R("Zieh ein Rechteck und nimm jede Ecke als kleinen Bogen.", "Draw a rectangle and turn every corner into a small arc.", 8, 22, 84, 56, 12))
add("doppelrahmen", G, "Doppelter Rahmen", "Double frame",
    R("Zeichne zuerst den äußeren Rahmen.", "Draw the outer frame first.", 8, 20, 84, 60),
    R("Setz einen zweiten Rahmen knapp hinein.", "Add a second frame just inside.", 14, 26, 72, 48))
add("schattenrahmen", G, "Rahmen mit Schatten", "Frame with shadow",
    R("Zeichne den Rahmen.", "Draw the frame.", 8, 18, 76, 56),
    L("Setz unten und rechts einen Schatten an.", "Add a shadow at the bottom and on the right.", (16, 74), (16, 82), (92, 82), (92, 26), (84, 26)))
add("sprechblase", G, "Sprechblase", "Speech bubble",
    R("Zeichne einen Rahmen mit runden Ecken.", "Draw a frame with rounded corners.", 8, 12, 84, 54, 14),
    L("Setz unten eine Spitze an – sie zeigt zum Sprecher.", "Add a tip at the bottom pointing to the speaker.", (30, 66), (22, 88), (48, 66)))
add("rundblase", G, "Runde Sprechblase", "Round speech bubble",
    E("Zeichne ein großes Oval.", "Draw a large oval.", 50, 40, 42, 28, -90, 360),
    L("Setz unten links eine Spitze an.", "Add a tip at the bottom left.", (32, 65), (24, 90), (50, 68)))
add("denkblase", G, "Denkblase", "Thought bubble",
    E("Zeichne ein großes Oval für den Gedanken.", "Draw a large oval for the thought.", 52, 38, 40, 26, -90, 360),
    E("Setz einen kleinen Kreis darunter.", "Add a small circle below.", 26, 74, 7, 6, -90, 360),
    E("Und einen noch kleineren zum Denker hin.", "And an even smaller one towards the thinker.", 14, 88, 4, 4, -90, 360))
add("banner", G, "Banner", "Banner",
    R("Zeichne das Mittelstück.", "Draw the middle part.", 22, 28, 56, 30),
    L("Setz links das Bandende mit Kerbe an.", "Add the notched ribbon end on the left.", (22, 38), (6, 38), (13, 52), (6, 66), (30, 66), (30, 58)),
    L("Setz rechts das zweite Bandende an.", "Add the second ribbon end on the right.", (78, 38), (94, 38), (87, 52), (94, 66), (70, 66), (70, 58)))
add("haftnotiz", G, "Haftnotiz", "Sticky note",
    P("Zeichne ein Quadrat, dem unten rechts die Ecke fehlt.", "Draw a square with the bottom right corner cut off.", (14, 14), (86, 14), (86, 68), (68, 86), (14, 86)),
    L("Zeichne die umgeknickte Ecke.", "Draw the folded corner.", (86, 68), (68, 68), (68, 86)))
add("schild", G, "Schild", "Sign",
    R("Zeichne die Tafel.", "Draw the board.", 12, 12, 76, 44, 4),
    L("Setz den Pfosten darunter.", "Add the post below.", (50, 56), (50, 92)))
add("klemmbrett", G, "Klemmbrett", "Clipboard",
    R("Zeichne das Brett.", "Draw the board.", 18, 14, 64, 78, 4),
    R("Setz oben die Klemme auf.", "Add the clip at the top.", 38, 8, 24, 12, 3),
    L("Erste Zeile.", "First line.", (28, 40), (72, 40)),
    L("Zweite Zeile.", "Second line.", (28, 54), (72, 54)),
    L("Dritte Zeile, etwas kürzer.", "Third line, a little shorter.", (28, 68), (58, 68)))
add("titelkasten", G, "Kasten mit Titelzeile", "Box with title bar",
    R("Zeichne den Kasten.", "Draw the box.", 8, 16, 84, 68),
    L("Trenn oben die Titelzeile ab.", "Separate the title bar at the top.", (8, 34), (92, 34)))
add("etikett", G, "Etikett", "Tag",
    P("Zeichne ein Rechteck, das rechts spitz zuläuft.", "Draw a rectangle that ends in a point on the right.", (8, 30), (70, 30), (92, 50), (70, 70), (8, 70)),
    E("Setz vorn das Loch für die Schnur.", "Add the hole for the string at the front.", 76, 50, 4, 4, -90, 360))

# --------------------------------------------------- Pfeile und Verbinder
G = "arrows"
add("pfeilrechts", G, "Pfeil nach rechts", "Arrow right",
    L("Zieh den Schaft von links nach rechts.", "Draw the shaft from left to right.", (10, 50), (88, 50)),
    head("Setz die Spitze an: zwei kurze Striche.", "Add the head: two short strokes.", (88, 50), 0, 26))
add("pfeillinks", G, "Pfeil nach links", "Arrow left",
    L("Zieh den Schaft von rechts nach links.", "Draw the shaft from right to left.", (90, 50), (12, 50)),
    head("Setz die Spitze links an.", "Add the head on the left.", (12, 50), 180, 26))
add("pfeilhoch", G, "Pfeil nach oben", "Arrow up",
    L("Zieh den Schaft von unten nach oben.", "Draw the shaft from bottom to top.", (50, 90), (50, 12)),
    head("Setz die Spitze oben an.", "Add the head at the top.", (50, 12), -90, 26))
add("pfeilrunter", G, "Pfeil nach unten", "Arrow down",
    L("Zieh den Schaft von oben nach unten.", "Draw the shaft from top to bottom.", (50, 10), (50, 88)),
    head("Setz die Spitze unten an.", "Add the head at the bottom.", (50, 88), 90, 26))
add("doppelpfeil", G, "Doppelpfeil", "Double arrow",
    L("Zieh den Schaft.", "Draw the shaft.", (12, 50), (88, 50)),
    head("Spitze rechts.", "Head on the right.", (88, 50), 0, 22),
    head("Spitze links.", "Head on the left.", (12, 50), 180, 22))
add("bogenpfeil", G, "Gebogener Pfeil", "Curved arrow",
    E("Zieh einen Bogen von links über oben nach rechts.", "Draw an arc from the left over the top to the right.", 48, 70, 34, 44, 180, 180),
    head("Setz die Spitze am Ende an – sie zeigt nach unten.", "Add the head at the end, pointing down.", (82, 70), 90, 20))
add("blockpfeil", G, "Blockpfeil", "Block arrow",
    P("Zeichne den Umriss in einem Zug: Schaft, Spitze, Schaft.", "Draw the outline in one go: shaft, head, shaft.", (8, 38), (58, 38), (58, 22), (92, 50), (58, 78), (58, 62), (8, 62)))
add("kreispfeil", G, "Kreispfeil", "Circular arrow",
    E("Zieh einen fast geschlossenen Kreis.", "Draw an almost closed circle.", 50, 52, 32, 32, -60, 300),
    head("Setz die Spitze an das offene Ende.", "Add the head at the open end.", on(50, 52, 32, 240), 330, 18))
add("abzweigung", G, "Abzweigung", "Fork",
    L("Zieh den Weg nach rechts oben.", "Draw the path to the upper right.", (10, 50), (44, 50), (66, 26), (88, 26)),
    head("Spitze oben.", "Upper head.", (88, 26), 0, 14),
    L("Zweig den zweiten Weg nach rechts unten ab.", "Branch the second path off to the lower right.", (44, 50), (66, 74), (88, 74)),
    head("Spitze unten.", "Lower head.", (88, 74), 0, 14))
add("winkelpfeil", G, "Winkelpfeil", "Elbow arrow",
    L("Zieh nach unten und knick nach rechts ab.", "Draw downwards, then turn right.", (14, 18), (14, 66), (86, 66)),
    head("Setz die Spitze an.", "Add the head.", (86, 66), 0, 20))
add("verbinder", G, "Verbinder mit Punkten", "Connector with dots",
    E("Zeichne links einen kleinen Kreis.", "Draw a small circle on the left.", 16, 50, 6, 6, -90, 360),
    L("Verbinde nach rechts.", "Connect to the right.", (22, 50), (78, 50)),
    E("Schließ mit einem zweiten Kreis ab.", "Finish with a second circle.", 84, 50, 6, 6, -90, 360))
add("strichpfeil", G, "Gestrichelter Pfeil", "Dashed arrow",
    L("Erster kurzer Strich.", "First short dash.", (10, 50), (24, 50)),
    L("Zweiter Strich, gleicher Abstand.", "Second dash, same gap.", (32, 50), (46, 50)),
    L("Dritter Strich.", "Third dash.", (54, 50), (68, 50)),
    L("Letzter Strich bis zur Spitze.", "Last dash up to the tip.", (76, 50), (90, 50)),
    head("Setz die Spitze an.", "Add the head.", (90, 50), 0, 20))
add("kastenpfeil", G, "Zwei Kästen mit Pfeil", "Two boxes with arrow",
    R("Zeichne den ersten Kasten.", "Draw the first box.", 6, 34, 28, 32),
    R("Zeichne den zweiten Kasten.", "Draw the second box.", 66, 34, 28, 32),
    L("Verbinde beide.", "Connect the two.", (34, 50), (64, 50)),
    head("Die Spitze zeigt auf den zweiten Kasten.", "The head points at the second box.", (64, 50), 0, 12))
add("kehrtpfeil", G, "Kehrtwende", "U-turn arrow",
    L("Zieh links nach oben.", "Draw upwards on the left.", (30, 88), (30, 40)),
    E("Wende mit einem halben Kreis.", "Turn with half a circle.", 50, 40, 20, 20, 180, 180),
    L("Zieh rechts wieder nach unten.", "Draw down again on the right.", (70, 40), (70, 80)),
    head("Setz die Spitze an.", "Add the head.", (70, 80), 90, 18))

# ------------------------------------------------------------------ Figuren
G = "figures"
def kopf(cx=50, cy=20, radius=11):
    """Kopf einer Figur als Kreis."""
    return E("Zeichne den Kopf als Kreis.", "Draw the head as a circle.", cx, cy, radius, radius, -90, 360)
add("strichfigur", G, "Strichfigur", "Stick figure",
    kopf(),
    L("Zieh den Körper nach unten.", "Draw the body downwards.", (50, 31), (50, 64)),
    L("Zieh die Arme quer.", "Draw the arms across.", (28, 44), (72, 44)),
    L("Linkes Bein.", "Left leg.", (50, 64), (34, 92)),
    L("Rechtes Bein.", "Right leg.", (50, 64), (66, 92)))
add("winken", G, "Winkende Figur", "Waving figure",
    kopf(),
    L("Zieh den Körper nach unten.", "Draw the body downwards.", (50, 31), (50, 64)),
    L("Ein Arm hängt herab.", "One arm hangs down.", (50, 42), (30, 58)),
    L("Der andere Arm winkt nach oben.", "The other arm waves upwards.", (50, 42), (66, 34), (76, 14)),
    L("Linkes Bein.", "Left leg.", (50, 64), (36, 92)),
    L("Rechtes Bein.", "Right leg.", (50, 64), (64, 92)))
add("jubeln", G, "Jubelnde Figur", "Cheering figure",
    kopf(50, 24, 10),
    L("Zieh den Körper nach unten.", "Draw the body downwards.", (50, 34), (50, 64)),
    L("Linker Arm hoch.", "Left arm up.", (50, 42), (24, 14)),
    L("Rechter Arm hoch.", "Right arm up.", (50, 42), (76, 14)),
    L("Linkes Bein, weit gestellt.", "Left leg, wide apart.", (50, 64), (30, 92)),
    L("Rechtes Bein.", "Right leg.", (50, 64), (70, 92)))
add("laufen", G, "Laufende Figur", "Running figure",
    kopf(58, 18, 10),
    L("Der Körper neigt sich nach vorn.", "The body leans forward.", (55, 28), (46, 60)),
    L("Die Arme schwingen angewinkelt.", "The arms swing, bent at the elbow.", (30, 50), (40, 38), (52, 38), (66, 44), (74, 34)),
    L("Das vordere Bein greift aus.", "The front leg reaches out.", (46, 60), (64, 70), (62, 92)),
    L("Das hintere Bein stößt ab.", "The back leg pushes off.", (46, 60), (32, 74), (14, 78)))
add("sitzen", G, "Sitzende Figur", "Sitting figure",
    kopf(42, 18, 10),
    L("Zieh den Rücken gerade nach unten.", "Draw the back straight down.", (42, 28), (42, 62)),
    L("Oberschenkel nach vorn, Unterschenkel nach unten.", "Thigh forwards, lower leg downwards.", (42, 62), (68, 62), (68, 90)),
    L("Ein Arm liegt auf dem Bein.", "One arm rests on the leg.", (42, 40), (54, 52), (64, 56)),
    L("Zeichne die Lehne und das hintere Stuhlbein.", "Draw the backrest and the back chair leg.", (28, 34), (28, 90)),
    L("Zeichne die Sitzfläche und das vordere Stuhlbein.", "Draw the seat and the front chair leg.", (28, 68), (60, 68), (60, 90)))
add("zeigen", G, "Zeigende Figur", "Pointing figure",
    kopf(40, 20, 11),
    L("Zieh den Körper nach unten.", "Draw the body downwards.", (40, 31), (40, 64)),
    L("Ein Arm zeigt nach rechts.", "One arm points to the right.", (40, 42), (86, 34)),
    L("Der andere Arm hängt herab.", "The other arm hangs down.", (40, 42), (26, 60)),
    L("Linkes Bein.", "Left leg.", (40, 64), (26, 92)),
    L("Rechtes Bein.", "Right leg.", (40, 64), (54, 92)))
add("sprechen", G, "Figur mit Sprechblase", "Figure with speech bubble",
    kopf(28, 42, 10),
    L("Zieh den Körper nach unten.", "Draw the body downwards.", (28, 52), (28, 74)),
    L("Zieh die Arme quer.", "Draw the arms across.", (14, 62), (42, 62)),
    L("Linkes Bein.", "Left leg.", (28, 74), (18, 94)),
    L("Rechtes Bein.", "Right leg.", (28, 74), (38, 94)),
    R("Zeichne die Sprechblase oben rechts.", "Draw the speech bubble at the top right.", 50, 8, 44, 28, 8),
    L("Die Spitze zeigt zum Kopf.", "The tip points to the head.", (58, 36), (46, 46), (70, 36)))
add("person", G, "Person als Zeichen", "Person icon",
    E("Zeichne den Kopf als Kreis.", "Draw the head as a circle.", 50, 28, 16, 16, -90, 360),
    E("Zeichne die Schultern als Bogen.", "Draw the shoulders as an arc.", 50, 90, 34, 34, 180, 180),
    L("Schließ unten mit einer Linie.", "Close with a line at the bottom.", (16, 90), (84, 90)))
add("gruppe", G, "Gruppe", "Group",
    E("Kopf der ersten Person.", "Head of the first person.", 34, 34, 11, 11, -90, 360),
    E("Schultern der ersten Person.", "Shoulders of the first person.", 34, 86, 22, 26, 180, 180),
    E("Kopf der zweiten Person.", "Head of the second person.", 68, 34, 11, 11, -90, 360),
    E("Schultern der zweiten Person.", "Shoulders of the second person.", 68, 86, 22, 26, 180, 180),
    L("Schließ unten mit einer Linie.", "Close with a line at the bottom.", (12, 86), (90, 86)))
def gesicht():
    """Die drei gemeinsamen Striche der Gesichter: Umriss und Augen."""
    return [E("Zeichne das Gesicht als großen Kreis.", "Draw the face as a large circle.", 50, 50, 38, 38, -90, 360),
            E("Linkes Auge.", "Left eye.", 36, 40, 4, 5, -90, 360),
            E("Rechtes Auge.", "Right eye.", 64, 40, 4, 5, -90, 360)]
add("gesichtfroh", G, "Fröhliches Gesicht", "Happy face", *gesicht(),
    E("Der Mund ist ein Bogen nach oben.", "The mouth is an arc curving up.", 50, 54, 22, 18, 160, -140))
add("gesichttraurig", G, "Trauriges Gesicht", "Sad face", *gesicht(),
    E("Der Mund ist ein Bogen nach unten.", "The mouth is an arc curving down.", 50, 76, 20, 14, 200, 140))
add("gesichtneutral", G, "Neutrales Gesicht", "Neutral face", *gesicht(),
    L("Der Mund ist ein gerader Strich.", "The mouth is a straight line.", (36, 66), (64, 66)))
add("gesichtstaunen", G, "Erstauntes Gesicht", "Surprised face", *gesicht(),
    E("Der Mund ist ein kleines Oval.", "The mouth is a small oval.", 50, 68, 7, 9, -90, 360),
    L("Linke Augenbraue, hochgezogen.", "Left eyebrow, raised.", (28, 30), (36, 26), (44, 29)),
    L("Rechte Augenbraue.", "Right eyebrow.", (56, 29), (64, 26), (72, 30)))

# ------------------------------------------------- Gegenstände und Symbole
G = "objects"
add("gluehbirne", G, "Glühbirne", "Light bulb",
    E("Zeichne den Glaskolben – unten bleibt er offen.", "Draw the glass bulb and leave it open at the bottom.", 50, 38, 26, 26, 120, 300),
    R("Setz die Fassung darunter.", "Add the socket below.", 38, 61, 24, 14, 2),
    L("Ein kurzer Strich als Kontakt.", "A short line as the contact.", (43, 82), (57, 82)))
add("haus", G, "Haus", "House",
    R("Zeichne die Wand.", "Draw the wall.", 22, 46, 56, 42),
    L("Setz das Dach als Winkel darüber.", "Add the roof as an angle on top.", (12, 48), (50, 14), (88, 48)),
    R("Zeichne die Tür.", "Draw the door.", 44, 64, 14, 24),
    R("Zeichne ein Fenster.", "Draw a window.", 27, 56, 11, 11))
add("uhr", G, "Uhr", "Clock",
    E("Zeichne das Zifferblatt.", "Draw the clock face.", 50, 50, 38, 38, -90, 360),
    L("Der große Zeiger zeigt nach oben.", "The long hand points up.", (50, 50), (50, 22)),
    L("Der kleine Zeiger zeigt schräg nach rechts.", "The short hand points diagonally to the right.", (50, 50), (68, 58)))
add("brief", G, "Brief", "Envelope",
    R("Zeichne den Umschlag.", "Draw the envelope.", 10, 24, 80, 52),
    L("Zeichne die Klappe als Winkel.", "Draw the flap as an angle.", (10, 24), (50, 56), (90, 24)))
add("lupe", G, "Lupe", "Magnifier",
    E("Zeichne das Glas.", "Draw the lens.", 42, 42, 26, 26, -90, 360),
    L("Setz den Griff schräg an.", "Add the handle at an angle.", (61, 61), (88, 88)))
def herz(sign):
    """Punkte einer Herzhälfte; `sign` wählt links (-1) oder rechts (1)."""
    out = []
    for k in range(15):
        t = math.pi * k / 14
        x = 16 * math.sin(t) ** 3
        y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
        out.append((50 + sign * x * 2.4, 43.9 + y * 2.4))
    return out
add("herz", G, "Herz", "Heart",
    C("Linke Hälfte: von der Kerbe oben im Bogen zur Spitze.", "Left half: from the notch at the top round to the tip.", *herz(-1)),
    C("Rechte Hälfte genauso.", "Right half the same way.", *herz(1)))
add("sonne", G, "Sonne", "Sun",
    E("Zeichne die Scheibe.", "Draw the disc.", 50, 50, 18, 18, -90, 360),
    *[L("Ein Strahl." if k else "Setz ringsum acht Strahlen an – der erste zeigt nach oben.",
        "One ray." if k else "Add eight rays all around, the first pointing up.",
        on(50, 50, 26, -90 + k * 45), on(50, 50, 40, -90 + k * 45)) for k in range(8)])
add("wolke", G, "Wolke", "Cloud",
    arcAB("Beginne links mit einem kleinen Bogen.", "Start with a small arc on the left.", (18, 74), (30, 48)),
    arcAB("Setz oben einen großen Bogen an.", "Add a large arc on top.", (30, 48), (62, 40)),
    arcAB("Schließ rechts mit einem dritten Bogen.", "Finish with a third arc on the right.", (62, 40), (84, 74)),
    L("Zieh unten eine gerade Linie.", "Draw a straight line at the bottom.", (84, 74), (18, 74)))
add("fahne", G, "Fahne", "Flag",
    L("Zeichne den Mast.", "Draw the pole.", (22, 10), (22, 92)),
    P("Setz oben ein dreieckiges Tuch an.", "Add a triangular flag at the top.", (22, 14), (84, 30), (22, 46)))
add("schluessel", G, "Schlüssel", "Key",
    E("Zeichne den Griff als Kreis.", "Draw the bow as a circle.", 26, 50, 16, 16, -90, 360),
    E("Setz ein kleines Loch hinein.", "Add a small hole inside.", 21, 50, 4, 4, -90, 360),
    L("Zieh den Schaft nach rechts.", "Draw the shaft to the right.", (42, 50), (90, 50)),
    L("Erster Zahn.", "First tooth.", (74, 50), (74, 64)),
    L("Zweiter Zahn.", "Second tooth.", (86, 50), (86, 62)))
add("zielscheibe", G, "Zielscheibe", "Target",
    E("Zeichne den äußeren Ring.", "Draw the outer ring.", 50, 50, 38, 38, -90, 360),
    E("Zeichne den mittleren Ring.", "Draw the middle ring.", 50, 50, 24, 24, -90, 360),
    E("Zeichne die Mitte.", "Draw the centre.", 50, 50, 9, 9, -90, 360))
add("bildschirm", G, "Bildschirm", "Screen",
    R("Zeichne den Bildschirm.", "Draw the screen.", 10, 14, 80, 52, 4),
    L("Setz den Hals darunter.", "Add the neck below.", (50, 66), (50, 82)),
    L("Zeichne den Fuß.", "Draw the base.", (30, 84), (70, 84)))
add("buch", G, "Buch", "Book",
    L("Zeichne die Mitte des aufgeschlagenen Buchs.", "Draw the centre of the open book.", (50, 24), (50, 84)),
    L("Linke Seite.", "Left page.", (50, 24), (12, 18), (12, 78), (50, 84)),
    L("Rechte Seite.", "Right page.", (50, 24), (88, 18), (88, 78), (50, 84)))
add("stift", G, "Stift", "Pencil",
    P("Zeichne den Schaft als schräges Rechteck.", "Draw the barrel as a slanted rectangle.", (24, 62), (66, 20), (80, 34), (38, 76)),
    L("Setz unten die Spitze an.", "Add the tip at the bottom.", (24, 62), (14, 86), (38, 76)),
    L("Trenn oben das Ende ab.", "Mark off the end at the top.", (58, 28), (72, 42)))
add("kalender", G, "Kalender", "Calendar",
    R("Zeichne das Blatt.", "Draw the sheet.", 12, 18, 76, 68, 4),
    L("Trenn oben die Kopfzeile ab.", "Separate the header at the top.", (12, 36), (88, 36)),
    L("Linker Ring.", "Left ring.", (32, 10), (32, 24)),
    L("Rechter Ring.", "Right ring.", (68, 10), (68, 24)))
add("tasse", G, "Tasse", "Cup",
    P("Zeichne den Becher – unten etwas schmaler.", "Draw the cup, a little narrower at the bottom.", (20, 34), (68, 34), (63, 82), (25, 82)),
    E("Setz rechts den Henkel an.", "Add the handle on the right.", 66, 54, 16, 14, -90, 180),
    C("Dampf steigt auf.", "Steam rises.", (36, 26), (32, 20), (38, 13), (34, 6)),
    C("Noch eine Dampffahne.", "Another wisp of steam.", (52, 26), (48, 20), (54, 13), (50, 6)))
add("blitz", G, "Blitz", "Lightning",
    P("Zeichne den Zacken in einem Zug.", "Draw the bolt in one go.", (58, 8), (28, 54), (48, 54), (40, 92), (74, 42), (54, 42)))
add("schloss", G, "Schloss", "Lock",
    R("Zeichne den Körper.", "Draw the body.", 22, 44, 56, 46, 6),
    E("Setz den Bügel als Bogen darauf.", "Add the shackle as an arc on top.", 50, 44, 18, 30, 180, 180),
    E("Zeichne das Schlüsselloch.", "Draw the keyhole.", 50, 62, 5, 5, -90, 360),
    L("Ein kurzer Strich nach unten.", "A short stroke downwards.", (50, 67), (50, 78)))
add("ordner", G, "Ordner", "Folder",
    P("Zeichne den Umriss mit der Lasche oben links.", "Draw the outline with the tab at the top left.", (10, 26), (40, 26), (48, 36), (90, 36), (90, 82), (10, 82)))
add("baum", G, "Baum", "Tree",
    E("Zeichne die Krone.", "Draw the crown.", 50, 36, 28, 26, -90, 360),
    L("Linke Seite des Stamms.", "Left side of the trunk.", (45, 62), (45, 90)),
    L("Rechte Seite des Stamms.", "Right side of the trunk.", (55, 62), (55, 90)),
    L("Zeichne den Boden.", "Draw the ground.", (28, 90), (72, 90)))
add("ortsmarke", G, "Ortsmarke", "Location pin",
    E("Zeichne oben einen Bogen, der unten offen bleibt.", "Draw an arc at the top that stays open below.", 50, 38, 24, 24, 150, 240),
    L("Führe beide Enden unten zur Spitze zusammen.", "Bring both ends together to a point at the bottom.", on(50, 38, 24, 150), (50, 90), on(50, 38, 24, 30)),
    E("Setz einen kleinen Kreis in die Mitte.", "Add a small circle in the middle.", 50, 38, 8, 8, -90, 360))

# ------------------------------------------------------------ Hervorhebungen
G = "highlights"
add("unterstrich", G, "Unterstreichung", "Underline",
    L("Zieh eine Linie unter das Wort.", "Draw a line under the word.", (10, 56), (90, 56)))
add("doppelstrich", G, "Doppelte Unterstreichung", "Double underline",
    L("Erste Linie.", "First line.", (10, 50), (90, 50)),
    L("Zweite Linie knapp darunter.", "Second line just below.", (10, 60), (90, 60)))
add("wellenstrich", G, "Wellen-Unterstreichung", "Wavy underline",
    C("Zieh eine flache Welle unter das Wort.", "Draw a flat wave under the word.",
      (8, 54), (18, 48), (28, 54), (38, 60), (48, 54), (58, 48), (68, 54), (78, 60), (90, 54)))
add("haken", G, "Haken", "Check mark",
    L("Kurz nach unten, dann lang nach oben.", "Briefly down, then a long stroke up.", (16, 54), (40, 78), (86, 22)))
add("kreuz", G, "Kreuz", "Cross",
    L("Erster Strich schräg nach unten.", "First stroke diagonally down.", (20, 20), (80, 80)),
    L("Zweiter Strich kreuzt ihn.", "The second stroke crosses it.", (80, 20), (20, 80)))
add("ausrufezeichen", G, "Ausrufezeichen", "Exclamation mark",
    L("Zieh einen kräftigen Strich nach unten.", "Draw a firm stroke downwards.", (50, 12), (50, 66)),
    E("Setz den Punkt darunter.", "Add the dot below.", 50, 84, 4, 4, -90, 360))
add("fragezeichen", G, "Fragezeichen", "Question mark",
    E("Zieh den Bogen: links beginnen, über oben bis zur Mitte.", "Draw the hook: start on the left, over the top to the centre.", 50, 32, 18, 18, 180, 270),
    L("Ein kurzer Strich nach unten.", "A short stroke downwards.", (50, 50), (50, 66)),
    E("Setz den Punkt darunter.", "Add the dot below.", 50, 84, 4, 4, -90, 360))
add("klammer", G, "Geschweifte Klammer", "Curly brace",
    C("Von oben in die Mitte, kleine Nase nach links, weiter nach unten.", "From the top to the middle, a small nose to the left, on to the bottom.",
      (64, 10), (52, 14), (50, 28), (50, 42), (38, 50), (50, 58), (50, 72), (52, 86), (64, 90)))
add("eckklammern", G, "Eckige Klammern", "Square brackets",
    L("Linke Klammer.", "Left bracket.", (30, 14), (14, 14), (14, 86), (30, 86)),
    L("Rechte Klammer.", "Right bracket.", (70, 14), (86, 14), (86, 86), (70, 86)))
add("kaestchen", G, "Kästchen mit Haken", "Checked box",
    R("Zeichne das Kästchen.", "Draw the box.", 14, 24, 60, 60, 4),
    L("Setz den Haken hinein – er darf oben herausragen.", "Add the check mark and let it stick out at the top.", (26, 52), (42, 70), (90, 14)))
add("aufzaehlung", G, "Aufzählung", "Bullet list",
    E("Erster Punkt.", "First bullet.", 16, 26, 5, 5, -90, 360),
    L("Erste Zeile.", "First line.", (30, 26), (88, 26)),
    E("Zweiter Punkt.", "Second bullet.", 16, 50, 5, 5, -90, 360),
    L("Zweite Zeile.", "Second line.", (30, 50), (88, 50)),
    E("Dritter Punkt.", "Third bullet.", 16, 74, 5, 5, -90, 360),
    L("Dritte Zeile, etwas kürzer.", "Third line, a little shorter.", (30, 74), (74, 74)))
add("einkreisen", G, "Einkreisen", "Circling",
    E("Zieh ein Oval um das Wort – die Enden dürfen sich überlappen.", "Draw an oval around the word and let the ends overlap.", 50, 50, 42, 24, -110, 385))
add("sternchen", G, "Sternchen", "Asterisk",
    L("Ein Strich von oben nach unten.", "One stroke from top to bottom.", (50, 16), (50, 84)),
    L("Ein Strich schräg von links oben.", "One stroke diagonally from the top left.", (20, 33), (80, 67)),
    L("Ein Strich schräg von rechts oben.", "One stroke diagonally from the top right.", (80, 33), (20, 67)))
add("markierung", G, "Markierung", "Highlight bar",
    P("Zeichne einen schrägen Balken hinter das Wort.", "Draw a slanted bar behind the word.", (14, 38), (92, 38), (86, 62), (8, 62)))
add("nummer", G, "Nummer im Kreis", "Number in a circle",
    E("Zeichne den Kreis.", "Draw the circle.", 50, 50, 34, 34, -90, 360),
    L("Schreib die Eins hinein.", "Write the one inside.", (40, 38), (52, 28), (52, 74)))
add("zackenstern", G, "Zackenstern", "Burst",
    P("Viele kurze Zacken rundherum – abwechselnd außen und innen.", "Many short spikes all around, out and in by turns.", *star(50, 50, 42, 30, 12)))
add("trennlinie", G, "Trennlinie mit Raute", "Divider with diamond",
    L("Linke Linie.", "Left line.", (8, 50), (38, 50)),
    P("Kleine Raute in der Mitte.", "Small diamond in the middle.", (50, 40), (60, 50), (50, 60), (40, 50)),
    L("Rechte Linie.", "Right line.", (62, 50), (92, 50)))

def dump(target):
    """Schreibt die Vorlagen als JSON, eine Zeile je Strich."""
    lines = ['{', '  "formatVersion": 1,', '  "templates": [']
    for ti, t in enumerate(T):
        lines.append('    {"id": %s, "group": %s, "name": %s, "strokes": [' % (
            json.dumps(t["id"]), json.dumps(t["group"]), json.dumps(t["name"], ensure_ascii=False)))
        for si, s in enumerate(t["strokes"]):
            lines.append('      ' + json.dumps(s, ensure_ascii=False) + (',' if si + 1 < len(t["strokes"]) else ''))
        lines.append('    ]}' + (',' if ti + 1 < len(T) else ''))
    lines += ['  ]', '}', '']
    with open(target, "w", encoding="utf-8") as datei:
        datei.write("\n".join(lines))


def main():
    """Schreibt die Vorlagendatei und nennt die Anzahl je Gruppe."""
    if len(sys.argv) > 2:
        print(__doc__)
        return 2
    dump(sys.argv[1] if len(sys.argv) == 2 else ZIEL)
    print(len(T), "Vorlagen;", {g: sum(1 for t in T if t["group"] == g) for g in dict.fromkeys(t["group"] for t in T)})
    return 0


if __name__ == "__main__":
    sys.exit(main())
