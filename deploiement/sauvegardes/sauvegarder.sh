#!/bin/sh
# Fait une sauvegarde chiffrée de la base dans DOSSIER (/sauvegardes par défaut).
set -eu
: "${CLE_PUBLIQUE:?CLE_PUBLIQUE_SAUVEGARDES est obligatoire : une sauvegarde se fait toujours chiffrée}"

dossier=${DOSSIER:-/sauvegardes}
nom="tontine-$(date -u +%Y%m%dT%H%M%SZ).dump.age"
travail=$(mktemp -d)
trap 'rm -rf "$travail" "$dossier/.$nom"' EXIT

pg_dump --format=custom --file="$travail/base.dump"
pg_restore --list "$travail/base.dump" >/dev/null
# Le nom définitif n'apparaît que si le fichier est complet.
age -r "$CLE_PUBLIQUE" -o "$dossier/.$nom" "$travail/base.dump"
mv "$dossier/.$nom" "$dossier/$nom"
echo "sauvegarde faite : $nom"

find "$dossier" -name 'tontine-*.dump.age' -mtime "+${JOURS_GARDES:-30}" -delete
