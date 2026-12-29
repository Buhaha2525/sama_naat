#!/bin/sh
# Prouve qu'une sauvegarde se relit : sauvegarde, restaure dans une base neuve,
# puis compare le nombre de lignes de chaque table. Clé jetable, base d'essai supprimée.
set -eu
DOSSIER=$(mktemp -d)
export DOSSIER
CLE_PUBLIQUE=$(age-keygen -o "$DOSSIER/essai.key" 2>&1 | sed -n 's/^Public key: //p')
export CLE_PUBLIQUE
sauvegarder.sh
fichier=$(ls "$DOSSIER"/tontine-*.dump.age)
essai="essai_restauration_$(date -u +%s)"
trap 'dropdb --if-exists "$essai"; rm -rf "$DOSSIER"' EXIT
restaurer.sh "$fichier" "$DOSSIER/essai.key" "$essai"

compter="SELECT string_agg(relname || '=' || (xpath('/row/n/text()',
    query_to_xml(format('SELECT count(*) AS n FROM %I', relname), false, true, '')))[1]::text, ' ' ORDER BY relname)
    FROM pg_class WHERE relkind = 'r' AND relnamespace = 'public'::regnamespace"
avant=$(psql -XAtc "$compter")
apres=$(psql -XAt -d "$essai" -c "$compter")
[ -n "$avant" ] && [ "$avant" = "$apres" ] || { echo "ÉCART
avant : $avant
après : $apres" >&2; exit 1; }
echo "restauration identique : $apres"
