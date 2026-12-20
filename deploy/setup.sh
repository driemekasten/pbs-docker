#!/bin/bash
# Bereitet den Docker-Host einmalig vor:
#  - legt das macvlan-Netzwerk an, falls es noch nicht existiert
#  - legt die Ordner fuer die Bind-Mounts an
#  - setzt die Rechte der Datei .env auf 600
# Alle Werte kommen aus der Datei .env. Das Skript loescht und aendert nichts Vorhandenes.
set -euo pipefail

cd "$(dirname "$0")"

if [ ! -f .env ]; then
    echo "Datei .env fehlt. Zuerst: cp .env.example .env und die Werte anpassen." >&2
    exit 1
fi

# Liest den Wert einer Variable aus .env (letzter Eintrag gewinnt, keine Shell-Auswertung).
get() {
    local value
    value=$(grep -E "^$1=" .env | tail -n 1 | cut -d= -f2-) || true
    printf '%s' "$value"
}

for var in PBS_NETWORK PBS_SUBNET PBS_GATEWAY PBS_PARENT PBS_ETC PBS_LIB PBS_LOG PBS_BACKUPS; do
    if [ -z "$(get "$var")" ]; then
        echo "$var ist in .env nicht gesetzt." >&2
        exit 1
    fi
done

network=$(get PBS_NETWORK)

if docker network inspect "$network" >/dev/null 2>&1; then
    echo "Netzwerk '$network' existiert bereits, wird nicht veraendert."
else
    docker network create -d macvlan \
        --subnet="$(get PBS_SUBNET)" \
        --gateway="$(get PBS_GATEWAY)" \
        -o parent="$(get PBS_PARENT)" \
        "$network"
    echo "Netzwerk '$network' angelegt."
fi

for var in PBS_ETC PBS_LIB PBS_LOG PBS_BACKUPS; do
    mkdir -p "$(get "$var")"
done

chmod 600 .env

echo "Fertig. Weiter mit: docker login <registry>; docker compose pull; docker compose up -d"
