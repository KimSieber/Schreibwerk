#!/bin/sh
#
#  pruefen.sh
#  Schreibwerk
#
#  Zweck: Vollständiger Prüflauf vor einer Versionsmarke – Dialogverzeichnis,
#  Dokumentations- und Textprüfung, Datenschutz-Manifeste, Gegenprobe zum
#  Dateiformat gegen die Versionen 0.2, 0.3, 0.4, 0.5.1, 0.6, 0.6.1 und 0.6.2,
#  Archiv (Release, ohne Signatur) ohne Warnung, ohne die Testhilfen, die
#  nicht in die veröffentlichte App gehören, und mit den Datenschutz-
#  Manifesten in App und Kern, alle Tests auf einem iPad- und einem
#  iPhone-Simulator und die Prüfung der Abdeckung über beide Läufe. Die
#  Versionen von Xcode, Python und Pillow stehen danach in `versionen.txt`
#  im Ergebnisordner.
#
#  Gebaut wird einmal; die beiden Simulatoren laufen danach gleichzeitig
#  (zwei verschiedene Simulatoren – nie zwei Läufe auf demselben). Die
#  schnellen Prüfungen beenden den Lauf beim ersten Fehlschlag; die
#  Testläufe laufen beide durch, damit die Abdeckung vollständig bewertet
#  wird.
#
#  Aufruf (im Projektordner):
#    Werkzeuge/Pruefung/pruefen.sh "<iPad-Simulator>" "<iPhone-Simulator>" [Ergebnisordner]
#  Ohne Ergebnisordner landen Ergebnisse und Zwischenstände in einem
#  temporären Ordner, dessen Name am Ende ausgegeben wird.
#
#  Rückgabewert 0, wenn alles bestanden ist.
#

set -u

if [ $# -lt 2 ]; then
    sed -n '3,27p' "$0"
    exit 2
fi

IPAD="$1"
IPHONE="$2"
OUT="${3:-$(mktemp -d)}"
mkdir -p "$OUT"
FAILED=0

step() {
    printf '\n== %s ==\n' "$1"
}

step "Versionen"
# Womit dieser Lauf entstand, steht bei seinem Ergebnis (Xcode, Python, Pillow; dazu der Stand des Quelltexts).
{
    Werkzeuge/versionen.sh
    echo "Simulatoren: $IPAD, $IPHONE"
    echo "Stand:  $(git rev-parse --short HEAD 2> /dev/null || echo unbekannt)$(git diff --quiet HEAD 2> /dev/null || echo ' mit ungespeicherten Änderungen')"
} | tee "$OUT/versionen.txt"

step "Dialogverzeichnis"
python3 Werkzeuge/Pruefung/dialoge_pruefen.py || exit 1

step "Dokumentation"
python3 Werkzeuge/Doku/doku_pruefen.py || exit 1

step "Texte"
python3 Werkzeuge/Texte/texte_pruefen.py || exit 1

step "Vorlagen (Zeichnen lernen)"
python3 Werkzeuge/Zeichnen/vorlagen_pruefen.py || exit 1

step "Datenschutz-Manifeste (Quelltext)"
python3 Werkzeuge/Pruefung/datenschutz_pruefen.py || exit 1

step "Gegenprobe zum Dateiformat (Versionen 0.2, 0.3, 0.4, 0.5.1, 0.6, 0.6.1 und 0.6.2)"
Werkzeuge/Pruefung/altversion_pruefen.sh v0.2 || exit 1
Werkzeuge/Pruefung/altversion_pruefen.sh v0.3 || exit 1
Werkzeuge/Pruefung/altversion_pruefen.sh v0.4 || exit 1
Werkzeuge/Pruefung/altversion_pruefen.sh v0.5.1 || exit 1
Werkzeuge/Pruefung/altversion_pruefen.sh v0.6 || exit 1
Werkzeuge/Pruefung/altversion_pruefen.sh v0.6.1 || exit 1
Werkzeuge/Pruefung/altversion_pruefen.sh v0.6.2 || exit 1

step "Archiv (Release, ohne Signatur)"
rm -rf "$OUT/Schreibwerk.xcarchive"
xcodebuild archive -project Schreibwerk.xcodeproj -scheme Schreibwerk -configuration Release \
    -destination "generic/platform=iOS" -derivedDataPath "$OUT/DerivedDataArchiv" \
    -archivePath "$OUT/Schreibwerk.xcarchive" CODE_SIGNING_ALLOWED=NO > "$OUT/archiv.log" 2>&1
if [ $? -ne 0 ] || ! grep -q "ARCHIVE SUCCEEDED" "$OUT/archiv.log"; then
    grep -E "error:" "$OUT/archiv.log" | sort -u | head -20
    echo "Archiv: FEHLGESCHLAGEN (Protokoll: $OUT/archiv.log)"
    exit 1
fi
if grep -E "warning:" "$OUT/archiv.log" | grep -v "Metadata extraction skipped" | sort -u | grep . ; then
    echo "Archiv: WARNUNGEN (Protokoll: $OUT/archiv.log)"
    exit 1
fi
echo "Archiv ohne Warnung."
# Testschalter gehören nicht in die veröffentlichte App: Der vorgegebene Ausweis darf im Release-Bau nicht vorkommen (SW-82).
RELEASE_APP="$OUT/Schreibwerk.xcarchive/Products/Applications/Schreibwerk.app"
if [ ! -f "$RELEASE_APP/Schreibwerk" ]; then
    echo "Archiv: Die App fehlt im Archiv ($RELEASE_APP)"
    exit 1
fi
if strings -a "$RELEASE_APP/Schreibwerk" | grep -E "ScriptedAuthenticator|UITestAuthentication" | sort -u | grep . ; then
    echo "Archiv: Der Release-Bau enthält den vorgegebenen Ausweis der Tests (ScriptedAuthenticator)"
    exit 1
fi
echo "Release-Bau ohne den Ausweis der Tests."
# Apple prüft je ausführbarer Datei: Die Manifeste müssen in der App und im Framework des Kerns liegen und begründen, was die Symbole zeigen.
python3 Werkzeuge/Pruefung/datenschutz_pruefen.py --archiv "$RELEASE_APP" > "$OUT/datenschutz.log" 2>&1
if [ $? -ne 0 ]; then
    grep -E "MANGEL" "$OUT/datenschutz.log"
    echo "Archiv: Datenschutz-Manifeste nicht in Ordnung (Protokoll: $OUT/datenschutz.log)"
    exit 1
fi
grep -E "\(Bau\)" "$OUT/datenschutz.log"
echo "Release-Bau mit Datenschutz-Manifesten in App und Kern."

step "Bau für die Tests"
xcodebuild build-for-testing -project Schreibwerk.xcodeproj -scheme Schreibwerk \
    -destination "platform=iOS Simulator,name=$IPAD" -derivedDataPath "$OUT/DerivedData" \
    -enableCodeCoverage YES > "$OUT/bau.log" 2>&1
if [ $? -ne 0 ]; then
    grep -E "error:" "$OUT/bau.log" | sort -u | head -20
    echo "Bau: FEHLGESCHLAGEN (Protokoll: $OUT/bau.log)"
    exit 1
fi
if grep -E "warning:" "$OUT/bau.log" | grep -v "Metadata extraction skipped" | sort -u | grep . ; then
    echo "Bau: WARNUNGEN (Protokoll: $OUT/bau.log)"
    exit 1
fi
RUNFILE=$(ls "$OUT"/DerivedData/Build/Products/*.xctestrun 2>/dev/null | head -1)
if [ -z "$RUNFILE" ]; then
    echo "Bau: keine Testbeschreibung (.xctestrun) gefunden"
    exit 1
fi
echo "Bau ohne Warnung."

run_tests() {
    name="$1"
    device="$2"
    rm -rf "$OUT/$name.xcresult"
    xcodebuild test-without-building -xctestrun "$RUNFILE" \
        -destination "platform=iOS Simulator,name=$device" \
        -enableCodeCoverage YES -resultBundlePath "$OUT/$name.xcresult" > "$OUT/$name.log" 2>&1
    echo $? > "$OUT/$name.status"
}

report_tests() {
    name="$1"
    device="$2"
    step "Tests auf $device"
    grep -E "Test Case .* failed|✘|\*\* TEST|error:" "$OUT/$name.log" | cut -c1-300 | tail -20
    grep -E "Test run with [0-9]+ tests|Executed [1-9][0-9]* tests" "$OUT/$name.log" | cut -c1-200
    if [ "$(cat "$OUT/$name.status" 2>/dev/null)" != "0" ]; then
        echo "Tests auf $device: FEHLGESCHLAGEN (Protokoll: $OUT/$name.log)"
        FAILED=1
    fi
    xcrun xccov view --report --json "$OUT/$name.xcresult" > "$OUT/$name.json" 2>/dev/null || FAILED=1
    xcrun xccov view --archive --json "$OUT/$name.xcresult" > "$OUT/$name-zeilen.json" 2>/dev/null || FAILED=1
}

step "Tests auf beiden Simulatoren (gleichzeitig)"
run_tests ipad "$IPAD" &
run_tests iphone "$IPHONE" &
wait
report_tests ipad "$IPAD"
report_tests iphone "$IPHONE"

step "Abdeckung"
python3 Werkzeuge/Pruefung/abdeckung.py "$OUT/ipad.json" "$OUT/ipad-zeilen.json" \
    "$OUT/iphone.json" "$OUT/iphone-zeilen.json" 90 || FAILED=1

step "Ergebnis"
echo "Ergebnisse in: $OUT"
if [ $FAILED -ne 0 ]; then
    echo "PRÜFLAUF NICHT BESTANDEN"
    exit 1
fi
echo "PRÜFLAUF BESTANDEN"
