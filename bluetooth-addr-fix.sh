#!/usr/bin/env bash
set -euo pipefail

# Must run as root
if [[ ${EUID} -ne 0 ]]; then
  echo "Error: run this script with sudo or as root." >&2
  exit 1
fi

CUSTOM_MAC="${1:-}"
if [[ -n "${CUSTOM_MAC}" ]]; then
  if [[ ! "${CUSTOM_MAC}" =~ ^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$ ]]; then
    echo "Error: invalid Bluetooth MAC address '${CUSTOM_MAC}' (expected XX:XX:XX:XX:XX:XX)." >&2
    exit 1
  fi
  EXEC_START="/usr/local/bin/bt-set-public-addr ${CUSTOM_MAC}"
else
  EXEC_START="/usr/local/bin/bt-set-public-addr"
fi

echo "==> Checking prerequisites..."
if ! command -v btmgmt >/dev/null 2>&1; then
  echo "Error: btmgmt not found. Install bluez-utils first." >&2
  exit 1
fi

echo "==> Installing /usr/local/bin/bt-set-public-addr..."
install -d -m 755 /usr/local/bin
cat >/usr/local/bin/bt-set-public-addr <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

MAC="${1:-}"
if [[ -z "${MAC}" ]]; then
  if [[ ! -s /etc/machine-id ]]; then
    echo "bt-set-public-addr: /etc/machine-id is missing or empty" >&2
    exit 1
  fi
  mid="$(tr -d '\n' < /etc/machine-id)"
  MAC=$(printf '02:%s:%s:%s:%s:%s' \
    "${mid:0:2}" "${mid:2:2}" "${mid:4:2}" "${mid:6:2}" "${mid:8:2}")
fi

# Wait for hci0 to finish QCA UART firmware setup and appear in btmgmt
for _ in $(seq 1 30); do
  if btmgmt info 2>/dev/null | grep -q '^hci0:'; then
    exit 0
  fi
  if btmgmt config 2>/dev/null | grep -A3 '^hci0:' | grep -q 'missing options:.*public-address'; then
    exec btmgmt --index 0 public-addr "${MAC}"
  fi
  sleep 0.5
done

echo "bt-set-public-addr: timed out waiting for hci0" >&2
exit 1
EOF
chmod 755 /usr/local/bin/bt-set-public-addr

echo "==> Installing /etc/systemd/system/bt-public-addr.service..."
cat >/etc/systemd/system/bt-public-addr.service <<EOF
[Unit]
Description=Set public Bluetooth address for hci0
Wants=sys-subsystem-bluetooth-devices-hci0.device
After=sys-subsystem-bluetooth-devices-hci0.device
Before=bluetooth.service

[Service]
Type=oneshot
ExecStart=${EXEC_START}
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

echo "==> Enabling bt-public-addr.service..."
if [[ -d /run/systemd/system ]]; then
  systemctl daemon-reload
  systemctl enable --now bt-public-addr.service

  echo "==> Checking Bluetooth controller status..."
  btmgmt info || true
else
  systemctl enable bt-public-addr.service
  echo "==> Not running under systemd; service enabled for next boot."
fi

echo "Done."
