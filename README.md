# PBS im Docker-Container

Selbst gebautes Docker-Image für den Proxmox Backup Server (PBS). Kein Community-Image, kein Community-Skript.

## Inhalt

```
build/
  Dockerfile          Image: debian:trixie-slim + Paket proxmox-backup-server
  entrypoint.sh       Startet die PBS-Dienste ohne systemd
deploy/
  compose.yaml        Container, alle Werte aus .env
  .env.example        Vorlage mit Beispielwerten
  setup.sh            Einmalige Vorbereitung des Docker-Hosts
.github/workflows/
  build.yaml          Baut das Image und lädt es nach ghcr.io (GitHub)
.gitea/workflows/
  build.yaml          Baut das Image und lädt es in die Gitea-Registry
```

## Image

- Basis: `debian:trixie-slim`.
- Das Paket `proxmox-backup-server` kommt aus dem offiziellen Repository `http://download.proxmox.com/debian/pbs` (Suite `trixie`, Komponente `pbs-no-subscription`).
- Der Schlüsselbund wird beim Bauen gegen eine feste SHA-256-Summe geprüft (`KEYRING_SHA256` im Dockerfile).
- Die Enterprise-Quelle, die das Paket mitbringt, wird beim Bauen entfernt (ohne Subscription liefert sie 401).
- Kein systemd. `entrypoint.sh` startet `proxmox-backup-api` als root und `proxmox-backup-proxy` als Benutzer `backup`.
- Die Oberfläche läuft auf Port 8007 (HTTPS). Anmeldung als `root@pam` mit dem Wert von `PBS_ROOT_PASSWORD`.
- Zertifikat und Schlüssel erzeugt PBS beim ersten Start selbst, wie nach einer ISO-Installation.

## Image bauen

Es gibt zwei Workflows mit demselben Ablauf. Beide laufen:

- bei einem Push, der `build/**` oder den eigenen Workflow ändert,
- wöchentlich per Zeitplan (Cron `0 3 * * 1`, montags 03:00),
- manuell über `workflow_dispatch`.

Ergebnis: `<registry>/<owner>/<repo>:latest` (auf `main`) und ein Tag mit den ersten 8 Zeichen des Commit-SHA.

### GitHub (`.github/workflows/build.yaml`)

- Das Image geht nach `ghcr.io/<owner>/<repo>`. Anmeldung mit dem `GITHUB_TOKEN` des Workflows, keine Secrets nötig.
- Ein neues Paket ist laut GitHub-Doku zunächst privat. Für den Abruf ohne Anmeldung die Sichtbarkeit in den Einstellungen des Pakets auf Public stellen. Das lässt sich nicht rückgängig machen.
- In einem öffentlichen Repository werden Zeitpläne laut GitHub-Doku nach 60 Tagen ohne Aktivität deaktiviert.

### Gitea (`.gitea/workflows/build.yaml`)

- Actions sind im Repository aktiviert (Standard: aus).
- Secrets `REGISTRY_USER` und `REGISTRY_PASSWORD` sind im Repository gesetzt.

## Deployment

Alle Befehle im Ordner `deploy/` auf dem Docker-Host.

1. `.env` anlegen und anpassen:

   ```
   cp .env.example .env
   ```

2. Host einmalig vorbereiten (Netzwerk, Ordner, Rechte von `.env`):

   ```
   bash setup.sh
   ```

3. Image holen und starten. Bei einem öffentlichen Image ist keine Anmeldung nötig, bei einer privaten Registry vorher `docker login <registry>`:

   ```
   docker compose pull
   docker compose up -d
   ```

4. In der Oberfläche (`https://<PBS_IP>:8007`) den Datastore anlegen: Datastore → Add Datastore, Backing Path `/backups`.

### Variablen in `.env`

| Variable | Bedeutung |
|---|---|
| `PBS_IMAGE` | Image aus der Registry |
| `PBS_HOSTNAME` | Hostname des Containers (FQDN) |
| `PBS_TZ` | Zeitzone |
| `PBS_ROOT_PASSWORD` | Passwort von `root@pam`, wird bei jedem Start gesetzt |
| `PBS_IP` | Feste IP des Containers |
| `PBS_NETWORK` | Name des externen macvlan-Netzwerks |
| `PBS_SUBNET`, `PBS_GATEWAY` | Subnetz und Gateway des macvlan-Netzwerks (nur `setup.sh`) |
| `PBS_PARENT` | Netzwerk-Interface des Hosts (nur `setup.sh`) |
| `PBS_ETC`, `PBS_LIB`, `PBS_LOG` | Bind-Mounts für `/etc`, `/var/lib` und `/var/log` von PBS |
| `PBS_BACKUPS` | Bind-Mount für `/backups` (Datastore) |

Die echte `.env` enthält das Root-Passwort und gehört nicht ins Repository.

## Netzwerk (macvlan)

- Das Netzwerk wird einmal von `setup.sh` angelegt und in `compose.yaml` als `external` eingebunden. `docker compose down` löscht es daher nicht.
- Pro Parent-Interface und Subnetz kann nur ein macvlan-Netzwerk mit gleichem Subnetz und Gateway existieren. Mehrere Stacks im selben Netz nutzen dasselbe Netzwerk und setzen jeweils eine eigene `ipv4_address`.
- Docker-Hosts erreichen ihre macvlan-Container nicht direkt. Andere Geräte im Netz erreichen sie.
- Ist auf dem Host Open vSwitch aktiv, ist `PBS_PARENT` das OVS-Interface (bei Synology `ovs_eth0`).
- Ein Docker-Netzwerk lässt sich nicht umbenennen, nur löschen und neu anlegen.

## Updates

- Updates kommen über ein neu gebautes Image: `docker compose pull`, dann `docker compose up -d`.
- Pakete, die im laufenden Container per `apt` aktualisiert werden, gehen verloren, sobald der Container neu erstellt wird.
- Nach `.env`-Änderungen muss der Container neu erstellt werden (`docker compose up -d`). `docker restart` liest die `.env` nicht neu.

## Sicherung

- Die Server-Konfiguration liegt in `PBS_ETC` (`/etc/proxmox-backup`). Dieses Verzeichnis mitsichern.
- Die Backup-Daten liegen im Datastore (`PBS_BACKUPS`).
- Backup-Jobs liegen auf dem PVE-Cluster, nicht im PBS.
- Verschlüsselungs-Schlüssel (falls verwendet) getrennt aufbewahren. Ohne Schlüssel sind verschlüsselte Backups nicht lesbar.
