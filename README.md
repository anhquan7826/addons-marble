# Marble Addons

Additional files for Linux distribution running on Xiaomi POCO F5 / Redmi Note 12 Turbo, including:
- Proprietary firmware files extracted from official stock firmware.
- Services, rules and configurations for different hardwares.

## Dependencies

These packages should be present in order to build.
```
make curl tar sha256sum meson ninja gcc ar strip ranlib valgrind json-c pkg-config protoc protoc-gen-c python3 bzip2 g-ir-scanner
```

The sensor tweak also builds [libssc](https://codeberg.org/DylanVanAssche/libssc)
and iio-sensor-proxy with libssc support, which need glib >= 2.76, gudev,
polkit, libqmi >= 1.33.4 (with QRTR support) and protobuf-c development files.
Build them on the target distro itself (on the phone or in its chroot).

### Arch Linux ARM

```sh
sudo pacman -S --needed base-devel curl bzip2 meson ninja pkgconf python valgrind json-c \
	gobject-introspection glib2 glib2-devel libgudev polkit libqmi protobuf protobuf-c
```

### Debian

Debian 13 (trixie) or newer is required; bookworm's glib and libqmi are too old.

```sh
sudo apt update
sudo apt install build-essential curl tar bzip2 coreutils meson ninja-build valgrind libjson-c-dev \
	pkg-config python3 gobject-introspection libglib2.0-dev libgudev-1.0-dev libpolkit-gobject-1-dev \
	libqmi-glib-dev libprotobuf-c-dev protobuf-c-compiler protobuf-compiler
```

`build-essential` provides `make`, `gcc`, `ar`, `strip`, and `ranlib`.

### Fedora

```sh
sudo dnf install make gcc binutils curl tar gzip bzip2 coreutils \
	meson ninja-build cmake pkgconf-pkg-config valgrind json-c-devel gobject-introspection-devel \
	python3 glib2-devel libgudev-devel polkit-devel libqmi-devel \
	protobuf-c-devel protobuf-c-compiler protobuf-compiler
```

`binutils` provides `ar`, `strip`, and `ranlib`.

### Replacing the distro iio-sensor-proxy

`make install` refuses to overwrite a packaged iio-sensor-proxy, because distro
packages are built without libssc. Remove it first:

```sh
sudo pacman -Rdd iio-sensor-proxy          # Arch; also add `IgnorePkg = iio-sensor-proxy` to /etc/pacman.conf
sudo dpkg -r --force-depends iio-sensor-proxy  # Debian
sudo rpm -e --nodeps iio-sensor-proxy      # Fedora
```

## Build and install

```
make build
sudo make install
```

## Note

Cellular support has additional dependencies:

### Debian

```sh
apt-get install \
	81voltd \
	libqmi-utils \
	modemmanager \
	protection-domain-mapper \
	qcom-phone-utils \
	qrtr-tools \
	rmtfs \
	tqftpserv
```

### Fedora

```sh
sudo dnf install libqmi-utils ModemManager qrtr rmtfs tqftpserv
```

Fedora's `qrtr` provides the `qrtr-tools` utilities. Current Fedora releases no
longer ship a separate `pd-mapper` daemon; use the Marble kernel's
`qcom_pd_mapper` driver instead.

The standard Fedora repositories do not provide
[`81voltd`](https://gitlab.nura.eco/modem/81voltd) or
[`qcom-phone-utils`](https://salsa.debian.org/DebianOnMobile-team/qcom-phone-utils).
Build or package `81voltd` separately if you need IMS/VoLTE support.
`qcom-phone-utils` includes Debian-specific boot and initramfs hooks as well as
modem setup scripts; the Fedora packages above do not replace those scripts.

## Credit

All thanks to [Tatsuki Tanaka](https://github.com/iLtanaka) for his great work in porting postmarketOS to Marble.

Proprietary firmware binaries copyright Qualcomm Technologies, Inc. and Xiaomi Inc.
