#!/bin/bash
# =============================================================================
# Datei:    werkbank.sh
# Zweck:    Bau- und Prüfbrücke zwischen der Claude-Arbeitsumgebung (die den
#           Projektordner nur als Dateien sieht und kein Xcode besitzt) und
#           dem Mac, auf dem Xcode, die Simulatoren und die Git-Anmeldung
#           liegen.
# Ablauf:   Das Skript läuft in einem offenen Terminal-Fenster und wartet auf
#           die Datei <Projektordner>/.werkbank/auftrag. Zeile 1 nennt eine
#           der unten fest hinterlegten Aktionen, Zeile 2 optional ein
#           Simulator-Namensmuster. Ergebnis und Protokolle landen wieder in
#           <Projektordner>/.werkbank/ (nicht versioniert).
# Aktionen: status     – Xcode-Version, verfügbare Simulatoren, Git-Zustand
#           bauen      – Projekt für den Simulator übersetzen
#           pruefen    – alle Tests mit Abdeckungsmessung ausführen, Bericht
#                        und Bildanhänge der Oberflächentests exportieren
#           hochladen  – Commits und Tags nach origin übertragen
#           aufraeumen – eigene Bauablage (DerivedData, Ergebnis, Bilder)
#                        unter ~/Library/Developer/Werkbank/<Projekt> leeren
# Sicherheit: Es werden ausschließlich diese fünf Aktionen ausgeführt; freie
#           Befehle nimmt das Skript nicht an. Bauen und Prüfen führen
#           naturgemäß den Projektcode auf diesem Mac aus.
# Aufruf:   werkbank.sh <Projektordner>      (Beenden mit Ctrl+C)
# =============================================================================
set -u

PROJEKT="${1:?Aufruf: werkbank.sh <Projektordner>}"
SCHEMA="$(basename "$PROJEKT")"
AUSTAUSCH="$PROJEKT/.werkbank"
ABLAGE="$HOME/Library/Developer/Werkbank/$SCHEMA"
ERGEBNIS="$ABLAGE/Ergebnis.xcresult"

mkdir -p "$AUSTAUSCH" "$ABLAGE"

# Hält den Mac wach, solange dieses Skript läuft.
caffeinate -dimsu -w $$ &

# Liefert die Kennung (UDID) des letzten verfügbaren Simulators, dessen Name
# auf das Muster passt. $1 = Namensmuster, z. B. "iPad" oder "iPhone 17".
geraet() {
  xcrun simctl list devices available \
    | grep -F "$1" | tail -1 \
    | grep -oE '[0-9A-F]{8}-([0-9A-F]{4}-){3}[0-9A-F]{12}'
}

# Führt xcodebuild mit festen Projektangaben aus. $1 = build|test,
# $2 = Simulator-Namensmuster. Das vollständige Protokoll wird nach
# .werkbank/xcodebuild.log geschrieben, die letzten Zeilen in die Ausgabe.
xcode_lauf() {
  local udid
  udid="$(geraet "$2")"
  if [ -z "$udid" ]; then
    echo "Kein verfügbarer Simulator passt auf '$2'."
    return 2
  fi
  echo "Simulator: $2 ($udid)"
  rm -rf "$ERGEBNIS"
  xcodebuild "$1" \
    -project "$PROJEKT/$SCHEMA.xcodeproj" \
    -scheme "$SCHEMA" \
    -destination "id=$udid" \
    -derivedDataPath "$ABLAGE/DerivedData" \
    -resultBundlePath "$ERGEBNIS" \
    -enableCodeCoverage YES \
    > "$AUSTAUSCH/xcodebuild.log" 2>&1
  local rc=$?
  grep -E "error:|warning:|Test Suite|Test Case.*failed|\*\* " "$AUSTAUSCH/xcodebuild.log" | tail -n 300
  return $rc
}

# Aktion "status": zeigt Werkzeugstand, Simulatoren und Git-Zustand.
aktion_status() {
  xcodebuild -version
  xcrun simctl list devices available | grep -E "^--|iPad|iPhone"
  git -C "$PROJEKT" status --short --branch
}

# Aktion "pruefen": Tests mit Abdeckung, danach Abdeckungsbericht (JSON) und
# Bildanhänge der Oberflächentests nach .werkbank/ exportieren.
aktion_pruefen() {
  xcode_lauf test "$1"
  local rc=$?
  xcrun xccov view --report --json "$ERGEBNIS" > "$AUSTAUSCH/abdeckung.json" 2>/dev/null
  rm -rf "$ABLAGE/Bilder"
  xcrun xcresulttool export attachments --path "$ERGEBNIS" --output-path "$ABLAGE/Bilder" >/dev/null 2>&1
  mkdir -p "$AUSTAUSCH/bilder"
  cp -f "$ABLAGE/Bilder/"* "$AUSTAUSCH/bilder/" 2>/dev/null
  return $rc
}

# Verteilt einen Auftrag auf die fest hinterlegten Aktionen.
# $1 = Aktion, $2 = Simulator-Namensmuster (Vorgabe "iPad").
ausfuehren() {
  local muster="${2:-iPad}"
  case "$1" in
    status)    aktion_status ;;
    bauen)     xcode_lauf build "$muster" ;;
    pruefen)   aktion_pruefen "$muster" ;;
    hochladen) git -C "$PROJEKT" push --follow-tags origin HEAD ;;
    aufraeumen) rm -rf "$ABLAGE/DerivedData" "$ERGEBNIS" "$ABLAGE/Bilder"; echo "Bauablage geleert." ;;
    *)         echo "Unbekannte Aktion: '$1'"; return 64 ;;
  esac
}

echo "Werkbank bereit für $PROJEKT – wartet auf Aufträge (Ctrl+C beendet)."
while true; do
  if [ -f "$AUSTAUSCH/auftrag" ]; then
    aktion="$(sed -n 1p "$AUSTAUSCH/auftrag" | tr -cd 'a-z')"
    muster="$(sed -n 2p "$AUSTAUSCH/auftrag" | tr -cd 'A-Za-z0-9 ().-')"
    rm -f "$AUSTAUSCH/auftrag" "$AUSTAUSCH/fertig"
    echo "$aktion – gestartet $(date '+%H:%M:%S')" | tee "$AUSTAUSCH/laeuft"
    ausfuehren "$aktion" "$muster" > "$AUSTAUSCH/ausgabe.txt" 2>&1
    rc=$?
    rm -f "$AUSTAUSCH/laeuft"
    echo "$rc" > "$AUSTAUSCH/fertig"
    echo "$aktion – beendet $(date '+%H:%M:%S') mit Code $rc"
  fi
  sleep 2
done
