# Marble Addons (Halhadus / SM7475)

Matching addons folder for Halhadus's `linux-xiaomi-marble` kernel (`sm7475`, 7.3.9), derived from `addons-marble` (iltanana / `sm8475`) and updated against:

- `halhadus-pmaports/device/testing/firmware-xiaomi-marble`
- `halhadus-pmaports/device/testing/device-xiaomi-marble`

## Changes from `addons-marble`

### Firmware paths & names
- Target directory: `/lib/firmware/qcom/sm7475/xiaomi/marble/` (was `sm8475/xiaomi/marble/`)
- `adsp2.*` → `adsp.*`
- `slpi2.*` → `slpi.*`
- `aw88261_acf.bin` → `aw88263s_acf.bin`
- `vpu20_4v.mbn` moved from `/lib/firmware/qcom/vpu/` to `/lib/firmware/qcom/sm7475/xiaomi/marble/vpu20_4v.mbn`
- `a730_zap.mbn`, `ipa_fws.*`, `modem.*`, `modemr.jsn`, `modem_pr/`, `adspr.jsn`, `adspua.jsn`, `battmgr.jsn`, `cdspr.jsn`, `slpir.jsn`, `slpius.jsn` installed under `/lib/firmware/qcom/sm7475/xiaomi/marble/`
- `SM8475-Xiaomi-Marble-tplg.bin` replaced with `SM7475-Xiaomi-Marble-tplg.bin` (compiled from `SM7475-Xiaomi-Marble.m4` + `audioreach-topology` commit `592149f12d1606ba905f4a70dfa4d436c3aac160`) installed to `/lib/firmware/qcom/sm8450/SM7475-Xiaomi-Marble-tplg.bin`
- `voice.bin` is fetched during the audio build from `Halhadus/marble-call-audio` commit `8016413cda4f8acf340754ce3d09251fa37e12da` and installed under `/usr/lib/firmware/qcom/sm7475/xiaomi/marble/`
- The sensor registry is generated from the bundled [`sensor_configs/`](tweaks/sensor/sensor_configs/) inputs.

### Tweaks
- `tweaks/audio/`: updated to halhadus's `HiFi.conf`, `VoiceCall.conf`, and `marble.conf` (installed as `/usr/share/alsa/ucm2/conf.d/sm8450/SM7475-Xiaomi-Marble.conf`)
- `tweaks/haptics/`: **new**, installs `71-xiaomi-marble-haptics.rules` (`qcom-spmi-haptics`, `FEEDBACKD_TYPE=vibra`, `uaccess`)
- `tweaks/sensor/`: updated `81-libssc-xiaomi-marble.rules` (`KERNEL=="fastrpc-sdsp"`, `SYSTEMD_WANTS+=hexagonrpcd-sdsp.service`) and `hexagonrpcd-sdsp-marble.conf` (`BindsTo`/`After=dev-fastrpc\x2dsdsp.device`)
- `tweaks/display/`: updated `50-marble-display-on.sh` from halhadus's `50-display-on.sh`

## Dependencies

### Build tools

- GNU Make, `/bin/sh`, GNU coreutils (`install`, `sha512sum`), GNU `grep`, and `sed`
- C compiler (`cc` by default, e.g. GCC), binutils (`ar`, `strip`, `ranlib`), libc and Linux SCSI/UFS headers
- `pkg-config` or `pkgconf`, Python 3
- `curl`, `wget`, `tar`, `gzip`; `bzip2` (former preflight, not used directly)
- `m4`, `alsatplg` (`alsa-utils` on Arch Linux ARM)
- Meson >= 1.4.0, Ninja, `cmake` (dependency lookup)
- `protoc` (Protobuf), `protoc-gen-c` (protobuf-c), `glib-compile-resources`
- `g-ir-scanner` (optional introspection)
- `sscregistrygen` (optional; otherwise built from source)
- `ccache` (optional, e.g. `make -C tweaks/sensor build CC="ccache gcc"`)

### Development libraries (`pkg-config`)

- GLib >= 2.76: `glib-2.0`, `gio-2.0`, `gio-unix-2.0`, `gobject-2.0`
- `gudev-1.0` >= 237
- `polkit-gobject-1` >= 0.91
- `qmi-glib` >= 1.33.4, `qrtr-glib`
- `libprotobuf-c`
- `gobject-introspection-1.0` (optional)
- `json-c` (when building `sscregistrygen`)

### Runtime and hardware

- Matching Marble kernel and firmware, systemd, udev, system D-Bus, and `ldconfig` for live installs
- Audio: ALSA UCM and `alsa-ucm-conf`, including WCD938x and Qualcomm LPASS profiles
- Bluetooth: Bash, `btmgmt` (`bluez-utils` on Arch Linux ARM), and `hci0`
- Sensors: SDSP FastRPC and Qualcomm sensor firmware
- SIM policy: QRTR/QMI and `rmtfs.service`
- USB switching: kernel role switch and device controller, util-linux (`flock`, `mount`, `mountpoint`, `findmnt`, `umount`), configfs, `libcomposite`, and kmod (`modprobe`)
- USB launchers: polkit (`pkexec`)
- USB MTP: `umtp-responder` (`umtprd`), FunctionFS (`usb_f_fs`), and `sudo` from the account sharing files
- USB RNDIS: `iproute2` (`ip`), `dnsmasq`, and `usb_f_rndis`
- Plasma tweaks: Plasma Mobile or KWin Wayland, `uclampset` (util-linux), `pgrep` (procps-ng), and kernel utilization clamping
- Arch login repair: Bash, `pacman`, and `plasma-login-manager`
- Early display: `mkinitfs` and a framebuffer with a `blank` control
- Haptics: `qcom-spmi-haptics` and a consumer such as Feedbackd
- Wi-Fi: NetworkManager

## Build and install

Run on the phone or in its Arch Linux ARM chroot:

```sh
make build
sudo make install
```

The sensor install supplies an SSC-enabled iio-sensor-proxy and refuses to overwrite a distro-installed copy when installing directly to the system. The generated registry is installed under `/usr/share/qcom/sm7475/Xiaomi/marble/sensors/registry` and is preserved on uninstall.

To build either sensor stack without installing anything, run from the project root:

```sh
bash tweaks/sensor/build-hexagonrpc.sh
bash tweaks/sensor/build-iio-sensor-proxy.sh
```

Both scripts fetch their own sources and leave the build output in `tweaks/sensor/.work/`. The iio-sensor-proxy script builds libssc first and links against it without installing it.
