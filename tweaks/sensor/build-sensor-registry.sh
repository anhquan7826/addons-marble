#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

BUILDDIR=${BUILDDIR:-"$script_dir/.work"}
STAGEDIR="$BUILDDIR/stage"
SENSOR_CONF_PATH="/usr/share/qcom/sm7475/Xiaomi/marble/sensors"
SSCREGISTRYGEN_SRC="$script_dir/sscregistrygen.c"
SENSOR_REGISTRY_GEN="$script_dir/sensor-registry-gen.py"

mkdir -p "$BUILDDIR"
mkdir -p "$STAGEDIR$SENSOR_CONF_PATH"
cp -rf "$SENSOR_CONF_PATH/." "$STAGEDIR$SENSOR_CONF_PATH/"

echo "Building sscregistrygen"

CROSS_COMPILE=${CROSS_COMPILE:-}
${CROSS_COMPILE}gcc -o "$BUILDDIR/sscregistrygen" "$SSCREGISTRYGEN_SRC" -ljson-c

rm -rf "$STAGEDIR$SENSOR_CONF_PATH/registry"
python3 "$SENSOR_REGISTRY_GEN" "$STAGEDIR$SENSOR_CONF_PATH" "$STAGEDIR$SENSOR_CONF_PATH/registry" --generator "$BUILDDIR/sscregistrygen"