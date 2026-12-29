#!/bin/sh
# Restaure une sauvegarde dans une base NEUVE, sans toucher à la base en service.
#   restaurer.sh <fichier.dump.age> <fichier de clé privée> <nom de la nouvelle base>
set -eu
[ $# -eq 3 ] || { echo "usage : restaurer.sh <sauvegarde> <clé privée> <nouvelle base>" >&2; exit 2; }

travail=$(mktemp -d)
trap 'rm -rf "$travail"' EXIT
age -d -i "$2" -o "$travail/base.dump" "$1"

# createdb échoue si la base existe déjà : rien ne peut être écrasé.
createdb "$3"
pg_restore --exit-on-error --single-transaction --no-owner --dbname="$3" "$travail/base.dump"
echo "restauration faite dans la base $3"
