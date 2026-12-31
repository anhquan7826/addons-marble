#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

BUILDDIR=${BUILDDIR:-"$script_dir/.work"}
SENSOR_CONF_PATH="/usr/share/qcom/sm7475/Xiaomi/marble/sensors"
SSCREGISTRYGEN_SRC="$script_dir/sscregistrygen.c"
SENSOR_REGISTRY_GEN="$script_dir/sensor-registry-gen.py"
GENERATED_OUT="$BUILDDIR/sensor-registry-generated"

mkdir -p "$BUILDDIR"

echo "Building sscregistrygen"

CROSS_COMPILE=${CROSS_COMPILE:-}
${CROSS_COMPILE}gcc -o "$BUILDDIR/sscregistrygen" "$SSCREGISTRYGEN_SRC" -ljson-c

python3 "$SENSOR_REGISTRY_GEN" "$SENSOR_CONF_PATH" "$GENERATED_OUT" --generator "$BUILDDIR/sscregistrygen"