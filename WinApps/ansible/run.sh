#!/usr/bin/env bash
# =====================================================================
# WinApps — runs INSIDE WSL (Ubuntu). Called by Install-WinApps.ps1 via:
#     wsl -d <distro> -- bash /mnt/c/.../WinApps/ansible/run.sh
#
# Receives (through WSLENV environment variables):
#   WINAPPS_WINDOWS_USER      Windows username for WinRM
#   WINAPPS_ANSIBLE_PASSWORD  Windows password for WinRM
#
# What it does:
#   1. finds the IP of the Windows host as seen from inside WSL
#   2. installs Ansible (pip) + pywinrm if missing
#   3. installs the required Ansible collections
#   4. runs the playbook (site.yml) against Windows over WinRM
# =====================================================================
set -euo pipefail

ANSIBLE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

log()  { printf '\033[1;36m[*]\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m[!]\033[0m %s\n' "$*" >&2; exit 1; }

: "${WINAPPS_WINDOWS_USER:?WINAPPS_WINDOWS_USER not set - run via Install-WinApps.ps1}"
: "${WINAPPS_ANSIBLE_PASSWORD:?WINAPPS_ANSIBLE_PASSWORD not set - run via Install-WinApps.ps1}"

# ---------------------------------------------------------------------
# 1. Find the Windows host IP (WSL NAT -> default gateway; mirrored -> 127.0.0.1)
# ---------------------------------------------------------------------
probe() { timeout 3 bash -c "exec 3<>/dev/tcp/$1/5986" 2>/dev/null; }

DEFAULT_GW="$(ip route show default 2>/dev/null | awk '{print $3}' | head -n1 || true)"
DNS_IP="$(awk '/^nameserver/ {print $2; exit}' /etc/resolv.conf 2>/dev/null || true)"

HOST_IP=""
for cand in "$DEFAULT_GW" 127.0.0.1 "$DNS_IP"; do
  [ -z "$cand" ] && continue
  if probe "$cand"; then HOST_IP="$cand"; break; fi
done
[ -n "$HOST_IP" ] || fail "Cannot reach Windows WinRM (port 5986) from WSL.
    Re-run Install-WinApps.ps1 so it configures the WinRM HTTPS listener."
log "Windows host IP: $HOST_IP"

# ---------------------------------------------------------------------
# 2. Ansible + pywinrm (latest ansible-core via pip; apt's is too old
#    for the chocolatey.chocolatey collection)
# ---------------------------------------------------------------------
export PATH="$HOME/.local/bin:$PATH"

if ! command -v ansible-playbook >/dev/null 2>&1; then
  command -v pip3 >/dev/null 2>&1 || { sudo apt-get update -y; sudo apt-get install -y python3-pip; }
  log "Installing Ansible via pip (a few minutes, only the first time)..."
  pip3 install --user --break-system-packages --upgrade ansible 2>/dev/null \
    || pip3 install --user --upgrade ansible
fi

if ! python3 -c 'import winrm' >/dev/null 2>&1; then
  log "Installing pywinrm (WinRM client for Ansible)..."
  pip3 install --user --break-system-packages pywinrm 2>/dev/null \
    || pip3 install --user pywinrm
fi

# ---------------------------------------------------------------------
# 3. Ansible collections
# ---------------------------------------------------------------------
log "Installing Ansible collections..."
ansible-galaxy collection install -r "$ANSIBLE_DIR/requirements.yml"

# ---------------------------------------------------------------------
# 4. Credentials + host, then run the playbook
# ---------------------------------------------------------------------
# printf arguments are data - a password containing $, backticks or quotes
# cannot break anything (only \ and " need escaping for valid JSON).
ESC_PASS="$(printf '%s' "$WINAPPS_ANSIBLE_PASSWORD" | sed 's/\\/\\\\/g; s/"/\\"/g')"
EXTRA_VARS="$ANSIBLE_DIR/extra-vars.json"
trap 'rm -f "$EXTRA_VARS"' EXIT
printf '{\n  "ansible_host": "%s",\n  "ansible_user": "%s",\n  "ansible_password": "%s"\n}\n' \
  "$HOST_IP" "$WINAPPS_WINDOWS_USER" "$ESC_PASS" > "$EXTRA_VARS"

log "Running playbook: $ANSIBLE_DIR/site.yml"
ansible-playbook -i "$ANSIBLE_DIR/inventory.ini" -e "@$EXTRA_VARS" "$ANSIBLE_DIR/site.yml"
log "Playbook finished."
