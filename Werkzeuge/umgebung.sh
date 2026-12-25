#!/bin/sh
#
#  umgebung.sh
#  Schreibwerk
#
#  Zweck: Richtet die Python-Umgebung der Werkzeuge ein – eine eigene
#  Umgebung im Projektordner (Werkzeuge/.venv, nicht versioniert), nicht die
#  des Systems. Installiert wird genau, was Werkzeuge/requirements.txt nennt,
#  mit Prüfung der Prüfsummen. Ein erneuter Aufruf bringt eine vorhandene
#  Umgebung auf diesen Stand.
#
#  Gebraucht wird die Umgebung nur von den Werkzeugen, die Bilder schreiben
#  (bilder_erzeugen.sh, vorlagen_pruefen.py --bogen); der Prüflauf selbst
#  kommt ohne sie aus.
#
#  Aufruf (im Projektordner):
#    Werkzeuge/umgebung.sh
#
#  Rückgabewert 0, wenn die Umgebung steht und die verlangten Versionen hat.
#

set -u

cd "$(dirname "$0")/.." || exit 1
ENV="Werkzeuge/.venv"

if [ ! -x "$ENV/bin/python3" ]; then
    python3 -m venv "$ENV" || {
        echo "Die Umgebung lässt sich nicht anlegen: $ENV"
        exit 1
    }
fi
"$ENV/bin/python3" -m pip install --quiet --disable-pip-version-check --require-hashes -r Werkzeuge/requirements.txt || {
    echo "Die Pakete aus Werkzeuge/requirements.txt lassen sich nicht installieren."
    exit 1
}
Werkzeuge/versionen.sh
