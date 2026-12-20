#!/bin/bash
# Startet die beiden PBS-Dienste ohne systemd:
# proxmox-backup-api als root, proxmox-backup-proxy als Benutzer "backup".
set -euo pipefail

LIBDIR=/usr/lib/$(uname -m)-linux-gnu/proxmox-backup

# Eingebundene Ordner gehoeren anfangs root, PBS startet nur, wenn sie "backup" gehoeren.
mkdir -p /etc/proxmox-backup /var/lib/proxmox-backup /var/log/proxmox-backup /run/proxmox-backup /backups
chown backup:backup /etc/proxmox-backup /var/lib/proxmox-backup /var/log/proxmox-backup /run/proxmox-backup /backups
chmod 700 /etc/proxmox-backup

# root-Passwort (Anmeldung als root@pam) aus der Variable PBS_ROOT_PASSWORD setzen.
# /etc/shadow liegt im Container, nicht in einem Volume, daher bei jedem Start.
if [ -n "${PBS_ROOT_PASSWORD:-}" ]; then
    echo "root:${PBS_ROOT_PASSWORD}" | chpasswd
fi
# Die Dienste sollen das Passwort nicht in ihrer Umgebung erben.
unset PBS_ROOT_PASSWORD

api=""
proxy=""
stop_daemons() {
    kill -TERM ${api:+"$api"} ${proxy:+"$proxy"} 2>/dev/null || true
    wait
}
trap 'stop_daemons; exit 0' TERM INT

"$LIBDIR/proxmox-backup-api" &
api=$!

# Beim ersten Start erzeugt die API die Schluessel und das Zertifikat, die der Proxy braucht.
for _ in $(seq 30); do
    [ -e /etc/proxmox-backup/proxy.pem ] && [ -e /etc/proxmox-backup/csrf.key ] && break
    kill -0 "$api" 2>/dev/null || { echo "proxmox-backup-api konnte nicht starten" >&2; exit 1; }
    sleep 1
done

setpriv --reuid=backup --regid=backup --init-groups "$LIBDIR/proxmox-backup-proxy" &
proxy=$!

# Stirbt einer der Dienste, beendet sich der Container, und Docker startet ihn neu.
wait -n || true
echo "ein PBS-Dienst wurde beendet, Container stoppt" >&2
stop_daemons
exit 1
