#!/usr/bin/env python3
# =============================================================================
# Datei:  bilder_ablegen.py
# Zweck:  Legt die Aufnahmen von bilder_erzeugen.sh ab: Bilder der Webseite als
#         WebP, Bilder des App Store als PNG ohne Transparenz in sRGB, dazu ein
#         Uebersichtsbogen. Prueft vorher, dass alle Aufnahmen da sind und die
#         verlangten Groessen haben; sonst wird nichts geschrieben. Die
#         Zielordner des App Store werden vor dem Schreiben geleert, damit kein
#         Bild mit alter Nummer liegen bleibt.
# Groessen App Store: Hilfe von App Store Connect, „Screenshot specifications“
#         (nachgesehen am 28.12.2026): iPad 13 Zoll 2752 x 2064, iPhone mit
#         grosser Anzeige (6,9 Zoll) 1320 x 2868, mittlere Anzeige (6,3 Zoll)
#         1206 x 2622 – die mittlere ist die Pflichtgroesse fuer das iPhone,
#         die fuer 13 Zoll die des iPad; 1 bis 10 Bilder je Groesse, PNG oder
#         JPEG ohne Transparenz. Bilder fuer das iPhone Duo (aeussere Anzeige
#         1398 x 2034, innere 2007 x 2853) verlangt Apple ab April 2027; sie
#         entstehen hier noch nicht.
# Aufruf: Werkzeuge/.venv/bin/python3 Werkzeuge/Bilder/bilder_ablegen.py <Arbeitsordner>
# Abhaengigkeiten: Pillow mit WebP in der Version aus Werkzeuge/requirements.txt
#         (Umgebung der Werkzeuge, einrichten mit Werkzeuge/umgebung.sh).
# =============================================================================
import io
import json
import pathlib
import re
import sys

from PIL import Image, ImageChops, ImageCms, ImageDraw

LANGUAGES = ["de", "en"]
# Reihenfolge der Webseite; sie ist auch die Reihenfolge im App Store.
MOTIFS = ["notiz", "suche", "auftraege", "whiteboard", "mindmap", "bibliothek", "pdf", "zeichnen"]
STORE_NAMES = ["Notizbuch", "Suche", "Auftraege", "Whiteboard", "Mindmap", "Bibliothek", "PDF", "Zeichnen"]
SIZES = {"ipad": (2752, 2064), "iphone": (1320, 2868), "iphone-pro": (1206, 2622)}
WEB_WIDTH = {"ipad": 1600, "iphone-pro": 804}
WEB_QUALITY = 84
# Heller Wert, unter dem ein Bildpunkt als Tinte zaehlt, und erlaubte Abweichung zweier gleicher Aufnahmen.
INK_LIMIT = 150
INK_TOLERANCE = 0.002


def upright(image, device):
    """Dreht eine Aufnahme so, wie das Geraet gehalten wurde, und rechnet sie nach sRGB ohne Transparenz um."""
    profile = image.info.get("icc_profile")
    image = image.convert("RGB")
    if profile:
        image = ImageCms.profileToProfile(image, ImageCms.ImageCmsProfile(io.BytesIO(profile)), ImageCms.createProfile("sRGB"))
    if device == "ipad" and image.width < image.height:
        # Der Simulator liefert die Anzeige immer im Hochformat; das iPad liegt im Querformat (Oberkante rechts).
        image = image.transpose(Image.Transpose.ROTATE_90)
    image.info.clear()
    return image


def ink(image):
    """Zaehlt die deutlich gefaerbten oder dunklen Bildpunkte; das Papier und seine Linien zaehlen nicht."""
    red, green, blue = image.split()
    return sum(ImageChops.darker(ImageChops.darker(red, green), blue).histogram()[:INK_LIMIT])


def best(takes):
    """Waehlt aus mehreren Aufnahmen die mit der meisten Tinte; `None`, wenn keine zweite sie bestaetigt.

    Im Simulator bleibt mitunter eine Teilflaeche der Handschrift leer. Eine solche Aufnahme hat weniger Tinte."""
    ordered = sorted(takes, key=ink, reverse=True)
    if len(ordered) > 1 and ink(ordered[1]) < ink(ordered[0]) * (1 - INK_TOLERANCE):
        return None
    return ordered[0]


def load(folder, device):
    """Liest die Aufnahmen eines Laufs: Name des Motivs -> Liste der Bilder."""
    result = {}
    for test in json.loads((folder / "manifest.json").read_text(encoding="utf-8")):
        for item in test["attachments"]:
            match = re.match(r"([a-z]+)(?:-\d)?_\d+_[0-9A-Fa-f-]{36}\.png$", item["suggestedHumanReadableName"])
            if match and match.group(1) in MOTIFS:
                with Image.open(folder / item["exportedFileName"]) as image:
                    result.setdefault(match.group(1), []).append(upright(image, device))
    return result


def collect(work):
    """Sammelt alle Aufnahmen und prueft Vollstaendigkeit und Groesse. Liefert Bilder und Maengel."""
    images, faults = {}, []
    for language in LANGUAGES:
        for device, size in SIZES.items():
            found = load(work / f"{device}-{language}", device)
            for motif in MOTIFS:
                takes = found.get(motif, [])
                image = best(takes) if takes else None
                if not takes:
                    faults.append(f"{device}, {language}: „{motif}“ fehlt")
                elif image is None:
                    faults.append(f"{device}, {language}: „{motif}“: Die Aufnahmen stimmen nicht überein, Tinte {[ink(take) for take in takes]}")
                elif image.size != size:
                    faults.append(f"{device}, {language}: „{motif}“ hat {image.size}, verlangt ist {size}")
                images[language, device, motif] = image
    return images, faults


def save_web(image, width, target):
    """Schreibt ein Bild der Webseite als WebP."""
    height = round(image.height * width / image.width)
    image.resize((width, height), Image.Resampling.LANCZOS).save(target, "WEBP", quality=WEB_QUALITY, method=6)


def clear(store):
    """Leert die Zielordner des App Store: Entfernt werden nur Bilder mit Nummer (`NN-Name.png`), nichts sonst."""
    for language in LANGUAGES:
        for device in SIZES:
            folder = store / language / device
            if folder.is_dir():
                for old in folder.iterdir():
                    if re.fullmatch(r"\d\d-[A-Za-z]+\.png", old.name):
                        old.unlink()


def contact_sheet(images, target):
    """Zeichnet den Uebersichtsbogen: je Sprache und Geraet eine Zeile."""
    height, gap, label = 460, 24, 34
    rows = [(language, device) for language in LANGUAGES for device in SIZES]
    widths = {device: round(height * size[0] / size[1]) for device, size in SIZES.items()}
    sheet = Image.new("RGB", (gap + len(MOTIFS) * (max(widths.values()) + gap), len(rows) * (height + label + gap) + gap), "white")
    draw = ImageDraw.Draw(sheet)
    for row, (language, device) in enumerate(rows):
        top = gap + row * (height + label + gap)
        draw.text((gap, top), f"{language} / {device}  {SIZES[device][0]} x {SIZES[device][1]}", fill="black", font_size=22)
        for column, motif in enumerate(MOTIFS):
            small = images[language, device, motif].resize((widths[device], height), Image.Resampling.LANCZOS)
            left = gap + column * (widths[device] + gap)
            sheet.paste(small, (left, top + label))
            draw.rectangle((left - 1, top + label - 1, left + widths[device], top + label + height), outline="#999999")
    sheet.save(target)


def main():
    """Prueft die Aufnahmen und legt sie ab."""
    if len(sys.argv) != 2:
        sys.exit("Aufruf: Werkzeuge/.venv/bin/python3 Werkzeuge/Bilder/bilder_ablegen.py <Arbeitsordner>")
    root = pathlib.Path(__file__).resolve().parents[2]
    images, faults = collect(pathlib.Path(sys.argv[1]))
    if faults:
        print("\n".join(faults))
        sys.exit(1)
    store, web = root / "Documentation/Intern/AppStore", root / "Webseite/assets/bilder"
    clear(store)
    for (language, device, motif), image in images.items():
        position = MOTIFS.index(motif)
        folder = store / language / device
        folder.mkdir(parents=True, exist_ok=True)
        image.save(folder / f"{position + 1:02d}-{STORE_NAMES[position]}.png", optimize=True)
        name = motif if device == "ipad" else ("iphone" if (device, motif) == ("iphone-pro", "notiz") else None)
        # Die Webseite ist nicht versioniert; ohne ihren Ordner entstehen nur die Bilder des App Store.
        if name and (web / language).is_dir():
            save_web(image, WEB_WIDTH[device], web / language / f"{name}.webp")
    contact_sheet(images, store / "Uebersicht.png")
    print(f"{len(images)} Bilder für den App Store in {store.relative_to(root)}")
    if web.is_dir():
        print(f"{len(LANGUAGES) * (len(MOTIFS) + 1)} Bilder der Webseite in {web.relative_to(root)}")


if __name__ == "__main__":
    main()
