#!/bin/sh
#
#  echtablage_pruefen.sh
#  Schreibwerk
#
#  Zweck: Zwischenprüfung auf dem Mac gegen einen echten Ablageordner beim
#  Cloud-Anbieter (Auftrag 0.4, Abschnitt 3.7). Lässt den Kern mit dem
#  echten Dateizugriff und der höchsten Stufe des Auffrischens gegen den
#  genannten Ordner laufen (`RealStorageTests`): die Ablage vollständig
#  lesen, eine Probenotiz von außen anlegen, ändern und löschen, jeweils
#  erkennen und übernehmen. Vorhandene Notizen werden nur gelesen; die
#  Probe wird wieder gelöscht.
#
#  Vor dem Lauf die Ablage sichern (Kopie außerhalb des Anbieters).
#  Der Ort der Ablage steht nicht in versionierten Dateien.
#
#  Aufruf (im Projektordner):
#    Werkzeuge/Pruefung/echtablage_pruefen.sh <Ablageordner>
#
#  Rückgabewert 0, wenn die Prüfung bestanden ist.
#

set -u

if [ $# -ne 1 ] || [ ! -f "$1/schreibwerk.json" ]; then
    echo "Aufruf: $0 <Ablageordner mit schreibwerk.json>"
    exit 2
fi

ROOT="$(pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

export SCHREIBWERK_ECHTABLAGE="$1"
if ! swift test --package-path "$ROOT/Pakete/SchreibwerkKern" --scratch-path "$WORK/bau" --filter RealStorageTests > "$WORK/lauf.log" 2>&1; then
    grep -E "error|✘|recorded an issue|↳" "$WORK/lauf.log" | cut -c1-400 | head -30
    echo "Zwischenprüfung an der echten Ablage: FEHLGESCHLAGEN"
    exit 1
fi
if ! grep -q "^ECHTABLAGE: " "$WORK/lauf.log"; then
    tail -5 "$WORK/lauf.log"
    echo "Zwischenprüfung an der echten Ablage: FEHLGESCHLAGEN (kein Ergebnis)"
    exit 1
fi
grep "^ECHTABLAGE: " "$WORK/lauf.log"
echo "Zwischenprüfung an der echten Ablage: bestanden – vollständig gelesen, Probe erkannt und übernommen, nichts Vorhandenes geändert."
exit 0
