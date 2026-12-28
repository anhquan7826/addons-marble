#!/usr/bin/env bash
set -euo pipefail

# Workaround for corrupted Plasma rendering on the Adreno 730 (noise, wrong
# colours, blocky/shifted text and icons):
#   KWIN_DRM_USE_MODIFIERS=0  scan out linear buffers instead of UBWC (fixes noise)
#   FD_MESA_DEBUG=notile      no tiled texture layouts (fixes blocky text/icons)
#   FD_MESA_DEBUG=nofp16      no mediump lowering
# Some black-dot artifacts remain. postmarketOS needs none of this, so remove it
# once the underlying GPU/firmware issue is fixed:  sudo $0 --revert

ENV_FILE=/etc/environment
BEGIN_MARK="# BEGIN marble kwin-fix-rendering"
END_MARK="# END marble kwin-fix-rendering"

if [[ ${EUID} -ne 0 ]]; then
  echo "Error: run this script with sudo or as root." >&2
  exit 1
fi

case "${1:-}" in
  "") mode=apply ;;
  --revert) mode=revert ;;
  *) echo "Usage: $0 [--revert]" >&2; exit 1 ;;
esac

touch "${ENV_FILE}"

echo "==> Removing previous rendering workaround from ${ENV_FILE}..."
sed -i \
  -e "/^${BEGIN_MARK}\$/,/^${END_MARK}\$/d" \
  -e '/^KWIN_DRM_USE_MODIFIERS=/d' \
  -e '/^FD_MESA_DEBUG=/d' \
  "${ENV_FILE}"

if [[ ${mode} == apply ]]; then
  echo "==> Adding rendering workaround to ${ENV_FILE}..."
  cat >> "${ENV_FILE}" <<EOF
${BEGIN_MARK}
KWIN_DRM_USE_MODIFIERS=0
FD_MESA_DEBUG=notile,nofp16
${END_MARK}
EOF
fi

echo "Done. Reboot (or run: sudo systemctl restart plasmalogin.service) to apply."
