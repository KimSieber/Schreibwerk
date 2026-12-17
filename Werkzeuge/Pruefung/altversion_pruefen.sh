#!/bin/sh
#
#  altversion_pruefen.sh
#  Schreibwerk
#
#  Zweck: Gegenprobe zum Dateiformat – belegt, wie eine ältere Version
#  eine Ablage mit den Dokumentarten und zusätzlichen Dateien der
#  aktuellen Version behandelt.
#  1. Der aktuelle Kern legt eine Ablage mit Notizbuch, Ordner,
#     Whiteboard, Mindmap, Übungsstand und Abgleichprotokoll samt Proben
#     an (`BoardCompatTests.writeStorage`).
#  2. Der Kern der älteren Marke arbeitet mit dieser Ablage
#     (`Altversion/AltablageTests.swift`, in einen eigenen Arbeitsbaum der
#     Marke kopiert): Er nimmt sie an, übergeht, was er nicht kennt –
#     `v0.2` die Flächen, `v0.2` und `v0.3` den Ordner `Protokoll/` –,
#     und ändert keine dieser Dateien.
#  3. Der aktuelle Kern liest die Ablage wieder
#     (`BoardCompatTests.readStorageAfterwards`): Alles ist unversehrt.
#  Besteht die Gegenprobe, bleibt die Formatversion unverändert.
#
#  Die Tests laufen mit `swift test` auf dem Mac, ohne Simulator.
#
#  Aufruf (im Projektordner):
#    Werkzeuge/Pruefung/altversion_pruefen.sh [Marke]     (Vorgabe: v0.2)
#
#  Rückgabewert 0, wenn alle drei Schritte bestanden sind.
#

set -u

TAG="${1:-v0.2}"
ROOT="$(pwd)"
WORK="$(mktemp -d)"
STATUS=1

cleanup() {
    git -C "$ROOT" worktree remove --force "$WORK/alt" > /dev/null 2>&1
    rm -rf "$WORK"
}
trap cleanup EXIT

run() {
    label="$1"
    shift
    if ! "$@" > "$WORK/schritt.log" 2>&1; then
        grep -E "error|✘|recorded an issue" "$WORK/schritt.log" | cut -c1-300 | head -20
        echo "Gegenprobe ($TAG): FEHLGESCHLAGEN – $label"
        exit 1
    fi
    if ! grep -q "Test run with [1-9][0-9]* tests* .* passed" "$WORK/schritt.log"; then
        tail -5 "$WORK/schritt.log"
        echo "Gegenprobe ($TAG): FEHLGESCHLAGEN – $label (kein Test gelaufen)"
        exit 1
    fi
}

export SCHREIBWERK_ALTABLAGE="$WORK/ablage"
export SCHREIBWERK_ALTMARKE="$TAG"

run "Ablage mit der aktuellen Version anlegen" \
    swift test --package-path "$ROOT/Pakete/SchreibwerkKern" --scratch-path "$WORK/neu" --filter BoardCompatTests
if [ ! -d "$SCHREIBWERK_ALTABLAGE/Flaechen" ] || [ ! -d "$SCHREIBWERK_ALTABLAGE/Protokoll" ]; then
    echo "Gegenprobe ($TAG): FEHLGESCHLAGEN – die Ablage enthält keine Fläche oder kein Abgleichprotokoll"
    exit 1
fi

if ! git -C "$ROOT" worktree add --detach "$WORK/alt" "$TAG" > "$WORK/baum.log" 2>&1; then
    cat "$WORK/baum.log"
    echo "Gegenprobe ($TAG): FEHLGESCHLAGEN – die Marke lässt sich nicht auschecken"
    exit 1
fi
cp "$ROOT/Werkzeuge/Pruefung/Altversion/AltablageTests.swift" "$WORK/alt/Pakete/SchreibwerkKern/Tests/SchreibwerkKernTests/"
run "ältere Version arbeitet mit der Ablage" \
    swift test --package-path "$WORK/alt/Pakete/SchreibwerkKern" --scratch-path "$WORK/altbau" --filter AltablageTests
if [ ! -f "$SCHREIBWERK_ALTABLAGE/altversion-fertig" ]; then
    echo "Gegenprobe ($TAG): FEHLGESCHLAGEN – die ältere Version hat die Ablage nicht bearbeitet"
    exit 1
fi

run "Ablage mit der aktuellen Version wieder lesen" \
    swift test --package-path "$ROOT/Pakete/SchreibwerkKern" --scratch-path "$WORK/neu" --filter BoardCompatTests

STATUS=0
echo "Gegenprobe ($TAG): bestanden – die ältere Version übergeht, was sie nicht kennt, und ändert keine dieser Dateien."
exit $STATUS
