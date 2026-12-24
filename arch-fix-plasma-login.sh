#!/usr/bin/env bash
set -euo pipefail

# Must run as root
if [[ ${EUID} -ne 0 ]]; then
  echo "Error: run this script with sudo or as root." >&2
  exit 1
fi

echo "==> Checking plasma-login-manager package..."
if ! pacman -Qi plasma-login-manager >/dev/null 2>&1; then
  echo "Error: plasma-login-manager is not installed." >&2
  exit 1
fi

# Optionally pass --reinstall to reinstall the package (e.g. if hooks/files were skipped)
if [[ "${1:-}" == "--reinstall" ]]; then
  PACMAN_ARGS=(-S --noconfirm)
  if ! grep -qw landlock /sys/kernel/security/lsm 2>/dev/null; then
    echo "==> Landlock not active in kernel; passing --disable-sandbox to pacman."
    PACMAN_ARGS+=(--disable-sandbox)
  fi
  echo "==> Reinstalling plasma-login-manager..."
  pacman "${PACMAN_ARGS[@]}" plasma-login-manager
fi

echo "==> Ensuring plasmalogin user and home directory exist..."
if ! getent passwd plasmalogin >/dev/null 2>&1; then
  echo "==> Running systemd-sysusers to create plasmalogin user..."
  systemd-sysusers
fi

if ! getent passwd plasmalogin >/dev/null 2>&1; then
  echo "Error: plasmalogin user still missing after systemd-sysusers." >&2
  exit 1
fi

PLM_HOME="$(getent passwd plasmalogin | cut -d: -f6)"
if [[ ! -d "${PLM_HOME}" ]]; then
  echo "==> Creating ${PLM_HOME} owned by plasmalogin:plasmalogin (0750)..."
  install -d -o plasmalogin -g plasmalogin -m 0750 "${PLM_HOME}"
else
  echo "==> Fixing ownership and permissions on ${PLM_HOME}..."
  chown plasmalogin:plasmalogin "${PLM_HOME}"
  chmod 0750 "${PLM_HOME}"
fi

echo "==> Applying systemd-tmpfiles rules..."
systemd-tmpfiles --create

echo "==> Verifying package files..."
if pacman -Qk plasma-login-manager 2>&1 | grep -qv '0 missing files'; then
  echo "Warning: some files from plasma-login-manager are missing. Re-run with: sudo $0 --reinstall" >&2
fi

echo "==> Disabling sddm (if enabled) and enabling plasmalogin.service..."
systemctl disable sddm.service >/dev/null 2>&1 || true
systemctl enable --force plasmalogin.service

echo "==> Starting plasmalogin.service..."
systemctl restart plasmalogin.service
sleep 2

if systemctl is-active --quiet plasmalogin.service; then
  echo "Success: plasmalogin.service is active."
  ls -ld "${PLM_HOME}"
else
  echo "Error: plasmalogin.service failed to stay active. Recent logs:" >&2
  journalctl -u plasmalogin.service -b --no-pager -n 40 >&2 || true
  exit 1
fi