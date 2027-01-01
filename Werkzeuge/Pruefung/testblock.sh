#!/bin/sh
#
#  testblock.sh
#  Schreibwerk
#
#  Zweck: Führt einen Testblock auf einem Simulator aus und fährt genau
#  diesen Simulator danach herunter. `pruefen.sh` ruft das Skript je Block
#  unter der gemeinsamen Sperre des Rechners auf; mit dem Ende des Blocks
#  ist die Sperre frei und kein Simulator belegt mehr Speicher.
#
#  Aufruf (immer unter der Sperre):
#    lockf -k /tmp/xcode.lock Werkzeuge/Pruefung/testblock.sh \
#        <UDID> <Testbeschreibung.xctestrun> <Ergebnis ohne Endung> <Test> [<Test> …]
#  Ein Test ist ein Ziel oder `Ziel/Klasse/Methode`, wie bei `-only-testing:`.
#
#  Es entstehen <Ergebnis>.xcresult und <Ergebnis>.log. Rückgabewert ist
#  der von xcodebuild.
#

set -u

if [ $# -lt 4 ]; then
    sed -n '3,20p' "$0"
    exit 2
fi

UDID="$1"
RUNFILE="$2"
RESULT="$3"
shift 3

shut_down() {
    xcrun simctl shutdown "$UDID" > /dev/null 2>&1
}
trap shut_down EXIT
trap 'exit 130' INT TERM

# Aus jedem Testnamen wird ein `-only-testing:`; die Liste der Argumente wird dabei einmal durchgereicht.
for test in "$@"; do
    shift
    set -- "$@" "-only-testing:$test"
done

rm -rf "$RESULT.xcresult"
xcodebuild test-without-building -xctestrun "$RUNFILE" \
    -destination "platform=iOS Simulator,id=$UDID" \
    -enableCodeCoverage YES -resultBundlePath "$RESULT.xcresult" "$@" > "$RESULT.log" 2>&1
