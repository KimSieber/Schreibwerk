#!/bin/bash
#
#  bilder_erzeugen.sh
#  Schreibwerk
#
#  Zweck: Erzeugt die Bildschirmfotos für Webseite und App Store aus
#  Testläufen im Simulator, auf Deutsch und Englisch (SW-10). Die drei
#  Geräte laufen nacheinander: iPad Pro 13", iPhone Pro und iPhone Pro Max
#  (gleichzeitig überlasten sie den Mac, und PencilKit lässt dann Teile der
#  Handschrift leer). Danach
#  schneidet `bilder_ablegen.py` zu, wandelt um und legt ab. Dauer gut eine
#  Stunde; nicht über Mitternacht laufen lassen, sonst wechselt das Datum.
#
#  Simulatoren: Das Skript legt eigene Simulatoren an und löscht genau diese
#  danach wieder. Vorhandene Simulatoren bleiben unberührt. Das Datum der
#  Statusleiste folgt der Sprache des Simulators, deshalb wird auch sie
#  gesetzt; das iPad läuft im Vollbild (nicht im Modus „Fenster-Apps“).
#
#  Ergebnis:
#    Webseite/assets/bilder/<de|en>/<Name>.webp             (neun je Sprache:
#                                                            acht Motive und das iPhone)
#    Documentation/Intern/AppStore/<de|en>/<ipad|iphone|iphone-pro>/NN-Name.png
#    Documentation/Intern/AppStore/Uebersicht.png
#
#  Aufruf (im Projektordner):
#    Werkzeuge/Bilder/bilder_erzeugen.sh [Arbeitsordner]
#  Ohne Arbeitsordner entsteht ein temporärer; sein Name wird ausgegeben.
#  Abgelegt wird nur, wenn alle Läufe bestanden sind.
#
#  Voraussetzungen: Xcode mit den drei Gerätearten und die Python-Umgebung
#  der Werkzeuge mit Pillow in der Version aus Werkzeuge/requirements.txt
#  (einrichten mit Werkzeuge/umgebung.sh).
#

set -u

IPAD_TYPE="iPad Pro 13-inch (M5)"
IPHONE_TYPE="iPhone 18 Pro"
IPHONE_MAX_TYPE="iPhone 18 Pro Max"

cd "$(dirname "$0")/../.." || exit 1
OUT="${1:-$(mktemp -d)}"
mkdir -p "$OUT" || exit 1
if [ -n "$(ls -A "$OUT")" ]; then
    echo "Der Arbeitsordner muss leer sein: $OUT"
    exit 1
fi
PYTHON="Werkzeuge/.venv/bin/python3"
Werkzeuge/versionen.sh --pillow || exit 1
"$PYTHON" -c "import PIL.Image, PIL.features, sys; sys.exit(not PIL.features.check('webp'))" || {
    echo "Pillow in Werkzeuge/.venv kann kein WebP schreiben."
    exit 1
}
echo "Arbeitsordner: $OUT"

CREATED=()

# Löscht die Simulatoren, die dieses Skript angelegt hat.
clean_up() {
    for udid in ${CREATED[@]+"${CREATED[@]}"}; do
        xcrun simctl shutdown "$udid" > /dev/null 2>&1
        xcrun simctl delete "$udid" > /dev/null 2>&1
    done
    CREATED=()
}
trap clean_up EXIT
trap 'exit 130' INT TERM

# Legt einen Simulator an und stellt das Vollbild ein. Ergebnis in UDID.
create() {
    UDID=$(xcrun simctl create "Schreibwerk Bilder $1" "$2" 2> /dev/null) || {
        echo "Der Simulator „$2“ lässt sich nicht anlegen."
        exit 1
    }
    CREATED+=("$UDID")
    # Der erste Start eines neuen Simulators dauert einige Minuten.
    xcrun simctl bootstatus "$UDID" -b > /dev/null || exit 1
    xcrun simctl spawn "$UDID" defaults write com.apple.springboard SBChamoisWindowingEnabled -bool false
    xcrun simctl spawn "$UDID" defaults write com.apple.springboard SBMedusaMultitaskingEnabled -bool false
}

# Stellt Sprache, helles Erscheinungsbild und Statusleiste eines Simulators ein; die Sprache gilt nach einem Neustart.
prepare() {
    udid="$1"
    if [ "$2" = "de" ]; then
        region="de_DE"
    else
        region="en_US"
    fi
    xcrun simctl spawn "$udid" defaults write -g AppleLanguages -array "${region/_/-}"
    xcrun simctl spawn "$udid" defaults write -g AppleLocale "$region"
    xcrun simctl shutdown "$udid"
    xcrun simctl bootstatus "$udid" -b > /dev/null || exit 1
    xcrun simctl ui "$udid" appearance light
    xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 \
        --cellularMode active --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100
}

# Nimmt alle Bilder eines Geräts in einer Sprache auf und holt sie aus dem Testergebnis.
take() {
    name="$1"
    language="$2"
    udid="$3"
    run="$OUT/$name-$language"
    TEST_RUNNER_SCHREIBWERK_BILDER=1 TEST_RUNNER_SCHREIBWERK_SPRACHE="$language" \
        xcodebuild test-without-building -xctestrun "$RUNFILE" -destination "platform=iOS Simulator,id=$udid" \
        -only-testing:SchreibwerkUITests/WebseitenbilderTests -resultBundlePath "$run.xcresult" > "$run.log" 2>&1
    status=$?
    xcrun xcresulttool export attachments --path "$run.xcresult" --output-path "$run" > /dev/null 2>&1 || status=1
    echo "$status" > "$run.status"
}

echo "== Bau =="
xcodebuild build-for-testing -project Schreibwerk.xcodeproj -scheme Schreibwerk \
    -destination "generic/platform=iOS Simulator" -derivedDataPath "$OUT/DerivedData" > "$OUT/bau.log" 2>&1 || {
    grep -E "error:" "$OUT/bau.log" | sort -u | head -20
    echo "Bau: FEHLGESCHLAGEN (Protokoll: $OUT/bau.log)"
    exit 1
}
RUNFILE=$(ls "$OUT"/DerivedData/Build/Products/*.xctestrun 2> /dev/null | head -1)

FAILED=0
# Alle Bilder eines Geräts: Name im Ergebnis, Gerätetyp.
run_device() {
    create "$1" "$2"
    for language in de en; do
        echo "== Aufnahmen: $2, $language =="
        prepare "$UDID" "$language"
        take "$1" "$language" "$UDID"
        if [ "$(cat "$OUT/$1-$language.status")" != "0" ]; then
            grep -E "error:" "$OUT/$1-$language.log" | cut -c1-300 | sort -u | head -10
            echo "$2, $language: FEHLGESCHLAGEN (Protokoll: $OUT/$1-$language.log)"
            FAILED=1
        fi
    done
    clean_up
}
run_device ipad "$IPAD_TYPE"
run_device iphone-pro "$IPHONE_TYPE"
run_device iphone "$IPHONE_MAX_TYPE"
if [ $FAILED -ne 0 ]; then
    echo "Nichts abgelegt."
    exit 1
fi

echo "== Ablegen =="
"$PYTHON" Werkzeuge/Bilder/bilder_ablegen.py "$OUT" || exit 1
echo "Fertig. Jetzt jedes Bild ansehen: Documentation/Intern/AppStore/Uebersicht.png"
