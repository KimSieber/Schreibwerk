#!/bin/sh
#
#  versionen.sh
#  Schreibwerk
#
#  Zweck: Nennt die Versionen der Werkzeuge, mit denen gebaut und geprüft
#  wird – Xcode, Python und Pillow –, und vergleicht Pillow mit der Vorgabe
#  aus Werkzeuge/requirements.txt. Der Prüflauf schreibt die Ausgabe in
#  seinen Ergebnisordner; so steht bei jedem Ergebnis, womit es entstand.
#
#  Aufruf (im Projektordner):
#    Werkzeuge/versionen.sh [--pillow]
#  Mit --pillow endet der Aufruf mit 1, wenn die Umgebung der Werkzeuge
#  fehlt oder Pillow nicht die verlangte Version hat (für die Werkzeuge,
#  die Bilder schreiben). Ohne den Schalter wird nur berichtet.
#
#  Rückgabewert 0, sonst wie beschrieben.
#

set -u

cd "$(dirname "$0")/.." || exit 1
ENV="Werkzeuge/.venv"
WANTED=$(sed -n 's/^pillow==\([0-9.]*\).*/\1/p' Werkzeuge/requirements.txt)

echo "macOS:  $(sw_vers -productVersion 2> /dev/null || echo unbekannt)"
echo "Xcode:  $(xcodebuild -version 2> /dev/null | tr '\n' ' ' || echo unbekannt)"
echo "Python: $(python3 --version 2>&1)"
if [ -x "$ENV/bin/python3" ]; then
    FOUND=$("$ENV/bin/python3" -c "import PIL; print(PIL.__version__)" 2> /dev/null || echo fehlt)
    echo "Python der Werkzeuge: $("$ENV/bin/python3" --version 2>&1) ($ENV)"
else
    FOUND="fehlt"
    echo "Python der Werkzeuge: nicht eingerichtet (Werkzeuge/umgebung.sh)"
fi
echo "Pillow: $FOUND (verlangt: $WANTED)"

if [ "${1:-}" = "--pillow" ] && [ "$FOUND" != "$WANTED" ]; then
    echo "Pillow $WANTED fehlt in $ENV – bitte Werkzeuge/umgebung.sh aufrufen."
    exit 1
fi
exit 0
