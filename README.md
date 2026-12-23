# Marble Addons

Additional files for Linux distribution running on Xiaomi POCO F5 / Redmi Note 12 Turbo, including:
- Proprietary firmware files extracted from official stock firmware.
- Services, rules and configurations for different hardwares.

## Dependencies

These packages should be present in order to build.
```
make curl tar sha256sum meson ninja gcc ar strip ranlib valgrind json-c
```

### Debian

```sh
sudo apt update
sudo apt install build-essential curl tar coreutils meson ninja-build valgrind libjson-c-dev
```

`build-essential` provides `make`, `gcc`, `ar`, `strip`, and `ranlib`.

### Fedora

```sh
sudo dnf install make gcc binutils curl tar gzip coreutils \
	meson ninja-build cmake pkgconf-pkg-config valgrind json-c-devel
```

`binutils` provides `ar`, `strip`, and `ranlib`.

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
