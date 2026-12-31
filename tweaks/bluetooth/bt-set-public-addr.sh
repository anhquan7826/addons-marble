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
