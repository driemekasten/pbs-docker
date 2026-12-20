# Proxmox Backup Server aus den offiziellen Proxmox-Paketen, ohne systemd.
FROM debian:trixie-slim

ARG DEBIAN_FRONTEND=noninteractive
# sha256 des Schluessels laut PBS-Doku (https://pbs.proxmox.com/docs/installation.html)
ARG KEYRING_SHA256=136673be77aba35dcce385b28737689ad64fd785a797e57897589aed08db6e45

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN apt-get update \
 && apt-get upgrade -y \
 && apt-get install -y --no-install-recommends ca-certificates curl tzdata \
 && curl -fsSL -o /usr/share/keyrings/proxmox-archive-keyring.gpg \
      https://enterprise.proxmox.com/debian/proxmox-archive-keyring-trixie.gpg \
 && echo "${KEYRING_SHA256}  /usr/share/keyrings/proxmox-archive-keyring.gpg" | sha256sum -c - \
 && printf '%s\n' \
      'Types: deb' \
      'URIs: http://download.proxmox.com/debian/pbs' \
      'Suites: trixie' \
      'Components: pbs-no-subscription' \
      'Signed-By: /usr/share/keyrings/proxmox-archive-keyring.gpg' \
      > /etc/apt/sources.list.d/pbs.sources \
 && apt-get update \
 && apt-get install -y --no-install-recommends proxmox-backup-server \
 && { grep -rl 'enterprise.proxmox.com' /etc/apt/sources.list.d/ || true; } | xargs -r rm -f \
 && rm -rf /var/lib/apt/lists/*

COPY entrypoint.sh /entrypoint.sh
RUN chmod 755 /entrypoint.sh

EXPOSE 8007
VOLUME ["/etc/proxmox-backup", "/var/lib/proxmox-backup", "/var/log/proxmox-backup"]

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
  CMD ["curl", "-fsk", "-o", "/dev/null", "https://127.0.0.1:8007/"]

ENTRYPOINT ["/entrypoint.sh"]
