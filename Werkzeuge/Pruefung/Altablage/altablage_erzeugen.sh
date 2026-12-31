#!/bin/sh
#
#  altablage_erzeugen.sh
#  Schreibwerk
#
#  Zweck: Schreibt mit dem Kern einer älteren Marke eine Ablage mit echter
#  Handschrift und legt sie unter `Werkzeuge/Pruefung/Altablage/<Marke>`
#  ab. Der Test `OldStorageTests` öffnet sie mit der aktuellen App. Nur
#  nötig, wenn eine weitere Version aus dem App Store dazukommt.
#
#  Aufruf (im Projektordner):
#    Werkzeuge/Pruefung/Altablage/altablage_erzeugen.sh [Marke]     (Vorgabe: v0.6.2)
#

set -eu

TAG="${1:-v0.6.2}"
ROOT="$(pwd)"
WORK="$(mktemp -d)"

cleanup() {
    git -C "$ROOT" worktree remove --force "$WORK/alt" > /dev/null 2>&1 || true
    rm -rf "$WORK"
}
trap cleanup EXIT

git -C "$ROOT" worktree add --quiet --detach "$WORK/alt" "$TAG"
cp "$ROOT/Werkzeuge/Pruefung/Altablage/AltablageSchreiben.swift" "$WORK/alt/Pakete/SchreibwerkKern/Tests/SchreibwerkKernTests/"
# Über xcodebuild, nicht über `swift test`: Dessen Testprozess hat keine
# Bundle-Kennung, und PencilKit bricht dort beim ersten Strich ab.
(cd "$WORK/alt/Pakete/SchreibwerkKern" && TEST_RUNNER_SCHREIBWERK_ZIEL="$WORK/ablage" xcodebuild test -scheme SchreibwerkKern \
    -destination 'platform=macOS' -derivedDataPath "$WORK/bau" -only-testing:SchreibwerkKernTests/AltablageSchreiben > "$WORK/lauf.log" 2>&1) || {
    tail -n 40 "$WORK/lauf.log"
    exit 1
}
[ -f "$WORK/ablage/schreibwerk.json" ] || { echo "Die Ablage ist nicht entstanden." >&2; exit 1; }
rm -rf "$ROOT/Werkzeuge/Pruefung/Altablage/$TAG"
cp -R "$WORK/ablage" "$ROOT/Werkzeuge/Pruefung/Altablage/$TAG"
echo "Ablage der Marke $TAG geschrieben: $(find "$ROOT/Werkzeuge/Pruefung/Altablage/$TAG" -type f | wc -l | tr -d ' ') Dateien."
