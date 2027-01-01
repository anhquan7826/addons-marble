#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

BUILDDIR=${BUILDDIR:-"$script_dir/.build"}
QCOMTEE_VERSION=1.0.2
QCOMTEE_URL=https://github.com/qualcomm/quic-teec/archive/refs/tags/v$QCOMTEE_VERSION.tar.gz
QCOMTEE_ROOT="$BUILDDIR/quic-teec-$QCOMTEE_VERSION"
MINKIPC_VERSION=1.3.0
MINKIPC_URL=https://github.com/qualcomm/minkipc/archive/refs/tags/v$MINKIPC_VERSION.tar.gz
MINKIPC_ROOT="$BUILDDIR/minkipc-$MINKIPC_VERSION"
STAGE="$BUILDDIR/stage"
QCOMTEE_PREFIX="$STAGE/usr"
MINKIPC_PREFIX="$STAGE/usr"
PKG_CONFIG=${PKG_CONFIG:-pkg-config}
CC=${CC:-cc}
OUTPUT=${OUTPUT:-"$STAGE/usr/libexec/marble-camera"}

CFLAGS=${CFLAGS:-"-O2 -Wall -Wextra"}

if ! "$PKG_CONFIG" --exists gstreamer-app-1.0 gstreamer-video-1.0; then
    printf 'GStreamer development packages are required (gstreamer-app-1.0 and gstreamer-video-1.0).\n' >&2
    exit 1
fi

mkdir -p "$BUILDDIR"
if [[ ! -f "$BUILDDIR/quic-teec-$QCOMTEE_VERSION.tar.gz" ]]; then
    echo "Downloading QCOMTEE $QCOMTEE_VERSION"
    wget -O "$BUILDDIR/quic-teec-$QCOMTEE_VERSION.tar.gz" "$QCOMTEE_URL"
fi

echo "Extracting QCOMTEE $QCOMTEE_VERSION"
rm -rf "$QCOMTEE_ROOT"
mkdir -p "$QCOMTEE_ROOT"
tar -xzf "$BUILDDIR/quic-teec-$QCOMTEE_VERSION.tar.gz" -C "$QCOMTEE_ROOT" --strip-components=1

echo "Building QCOMTEE $QCOMTEE_VERSION"
cmake -S "$QCOMTEE_ROOT" -B "$QCOMTEE_ROOT/build" \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCMAKE_INSTALL_LIBDIR=lib
cmake --build "$QCOMTEE_ROOT/build" --config Release
DESTDIR="$STAGE" cmake --install "$QCOMTEE_ROOT/build" --config Release

if [[ ! -f "$BUILDDIR/minkipc-$MINKIPC_VERSION.tar.gz" ]]; then
    echo "Downloading MinkIPC $MINKIPC_VERSION"
    wget -O "$BUILDDIR/minkipc-$MINKIPC_VERSION.tar.gz" "$MINKIPC_URL"
fi

echo "Extracting MinkIPC $MINKIPC_VERSION"
rm -rf "$MINKIPC_ROOT"
mkdir -p "$MINKIPC_ROOT"
tar -xzf "$BUILDDIR/minkipc-$MINKIPC_VERSION.tar.gz" -C "$MINKIPC_ROOT" --strip-components=1
patch -d "$MINKIPC_ROOT" -p1 < "$script_dir/minkipc-1.3.0-cmake-minimum.patch"

echo "Building MinkIPC $MINKIPC_VERSION"
rm -rf "$MINKIPC_ROOT/build"
mkdir -p "$MINKIPC_ROOT/build"
cmake -S "$MINKIPC_ROOT/libminkadaptor" -B "$MINKIPC_ROOT/build" \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_INSTALL_INCLUDEDIR=include \
    -DQCOMTEE_DIR_HINT="$QCOMTEE_PREFIX"
cmake --build "$MINKIPC_ROOT/build" --target minkadaptor --config Release
DESTDIR="$STAGE" cmake --install "$MINKIPC_ROOT/build" --config Release

pkg_config_path="$MINKIPC_PREFIX/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
if ! PKG_CONFIG_PATH="$pkg_config_path" "$PKG_CONFIG" --exists minkadaptor; then
    printf 'minkadaptor.pc not found in staged MinkIPC install: %s\n' "$pkg_config_path" >&2
    exit 1
fi

printf 'Building %s\n' "$OUTPUT"
read -r -a cc_command <<< "$CC"
read -r -a cppflags <<< "${CPPFLAGS:-}"
read -r -a cflags <<< "$CFLAGS"
read -r -a ldflags <<< "${LDFLAGS:-}"
read -r -a gst_cflags <<< "$("$PKG_CONFIG" --cflags gstreamer-app-1.0 gstreamer-video-1.0)"
read -r -a gst_libs <<< "$("$PKG_CONFIG" --libs gstreamer-app-1.0 gstreamer-video-1.0)"
read -r -a mink_cflags <<< "$(PKG_CONFIG_PATH="$pkg_config_path" PKG_CONFIG_SYSROOT_DIR="$STAGE" "$PKG_CONFIG" --cflags minkadaptor)"
read -r -a mink_libs <<< "$(PKG_CONFIG_PATH="$pkg_config_path" PKG_CONFIG_SYSROOT_DIR="$STAGE" "$PKG_CONFIG" --libs minkadaptor)"
mkdir -p "$(dirname -- "$OUTPUT")"
"${cc_command[@]}" "${cppflags[@]}" "${cflags[@]}" \
    "${gst_cflags[@]}" "${mink_cflags[@]}" "${ldflags[@]}" \
    -o "$OUTPUT" "$script_dir/marble-camera.c" \
    "${gst_libs[@]}" "${mink_libs[@]}"
