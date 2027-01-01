#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

LIBSSC_VERSION=0.4.4
ISP_VERSION=3.9

BUILDDIR=${BUILDDIR:-"$script_dir/.work"}
LIBSSC_ROOT="$BUILDDIR/libssc-$LIBSSC_VERSION"
LIBSSC_BUILD="$LIBSSC_ROOT/build"
LIBSSC_OUT="$BUILDDIR/stage"
ISP_ROOT="$BUILDDIR/iio-sensor-proxy-$ISP_VERSION"
ISP_BUILD="$ISP_ROOT/build"
ISP_OUT="$BUILDDIR/stage"

mkdir -p "$BUILDDIR"

if [[ ! -f "$BUILDDIR/libssc.tar.gz" ]]; then
    echo "Downloading libssc $LIBSSC_VERSION"
    wget "https://codeberg.org/DylanVanAssche/libssc/archive/v$LIBSSC_VERSION.tar.gz" -O "$BUILDDIR/libssc.tar.gz"
fi

if [[ ! -f "$BUILDDIR/iio-sensor-proxy.tar.gz" ]]; then
    echo "Downloading isp $ISP_VERSION"
    wget "https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/archive/$ISP_VERSION/iio-sensor-proxy-$ISP_VERSION.tar.gz" -O "$BUILDDIR/iio-sensor-proxy.tar.gz"
fi

echo "Extracting libssc and isp"
rm -rf "$LIBSSC_ROOT" "$ISP_ROOT"
mkdir -p "$LIBSSC_ROOT" "$ISP_ROOT"
tar -xzf "$BUILDDIR/libssc.tar.gz" -C "$LIBSSC_ROOT" --strip-components=1
tar -xzf "$BUILDDIR/iio-sensor-proxy.tar.gz" -C "$ISP_ROOT" --strip-components=1

echo "Configuring and building libssc $LIBSSC_VERSION"
meson setup "$LIBSSC_BUILD" "$LIBSSC_ROOT" \
    --prefix /usr \
    --buildtype=release
meson compile -C "$LIBSSC_BUILD"
meson install -C "$LIBSSC_BUILD" --destdir "$LIBSSC_OUT"

printf 'Configuring and building iio-sensor-proxy %s with libssc\n' "$ISP_VERSION"
PKG_CONFIG_PATH="$LIBSSC_BUILD/meson-uninstalled${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}" \
    meson setup "$ISP_BUILD" "$ISP_ROOT" \
        --prefix /usr \
        --buildtype=release \
        -Dssc-support=enabled \
        -Dsystemdsystemunitdir=/usr/lib/systemd/system \
        -Dudevrulesdir=/usr/lib/udev/rules.d
meson compile -C "$ISP_BUILD"
meson install -C "$ISP_BUILD" --destdir "$ISP_OUT"
