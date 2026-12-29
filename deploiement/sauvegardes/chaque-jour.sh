#!/bin/sh
# Lance une sauvegarde par jour, à HEURE_UTC. Un échec est retenté après 10 minutes.
set -eu
heure=${HEURE_UTC:-02}
: "${CLE_PUBLIQUE:?CLE_PUBLIQUE_SAUVEGARDES est obligatoire}"
trap 'exit 0' TERM INT

faite=""
while :; do
    jour=$(date -u +%Y%m%d)
    if [ "$(date -u +%H)" = "$heure" ] && [ "$faite" != "$jour" ]; then
        if sauvegarder.sh; then faite=$jour; else echo "ÉCHEC de la sauvegarde" >&2; sleep 540 & wait $!; fi
    fi
    sleep 60 & wait $!
done
