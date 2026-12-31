#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

HEXAGONRPC_VERSION=0.5.0

BUILDDIR=${BUILDDIR:-"$script_dir/.work"}
HEXAGONRPC_ROOT="$BUILDDIR/hexagonrpc-$HEXAGONRPC_VERSION"
HEXAGONRPC_BUILD="$HEXAGONRPC_ROOT/build"
HEXAGONRPC_OUT="$HEXAGONRPC_ROOT/out"

mkdir -p "$BUILDDIR"

if [[ ! -f "$BUILDDIR/hexagonrpc.tar.gz" ]]; then
    echo "Downloading hexagonrpc $HEXAGONRPC_VERSION"
    wget "https://github.com/linux-msm/hexagonrpc/archive/refs/tags/v$HEXAGONRPC_VERSION.tar.gz" -O "$BUILDDIR/hexagonrpc.tar.gz"
fi

echo "Extracting hexagonrpc $HEXAGONRPC_VERSION"
rm -rf "$HEXAGONRPC_ROOT"
mkdir -p "$HEXAGONRPC_ROOT"
tar -xzf "$BUILDDIR/hexagonrpc.tar.gz" -C "$HEXAGONRPC_ROOT" --strip-components=1

echo "Configuring and building hexagonrpc $HEXAGONRPC_VERSION"

meson setup "$HEXAGONRPC_BUILD" "$HEXAGONRPC_ROOT" \
    --prefix /usr \
    --libdir=lib \
    --buildtype=release
meson compile -C "$HEXAGONRPC_BUILD"
meson install -C "$HEXAGONRPC_BUILD" --destdir "$HEXAGONRPC_OUT"
