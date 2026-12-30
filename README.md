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
- `voice.bin` fetched during `make build` from `Halhadus/marble-call-audio` commit `8016413cda4f8acf340754ce3d09251fa37e12da` (SHA512 verified) and installed to `/lib/firmware/qcom/sm7475/xiaomi/marble/voice.bin`
- `firmware/hexagonfs/sm7475/` is now a real directory (was a symlink to `sm8475/`), with the nested `registry/registry/` flattened to `sm7475/Xiaomi/marble/sensors/registry/` and halhadus's `sensor-registry.py` included

### Tweaks
- `tweaks/audio/`: updated to halhadus's `HiFi.conf`, `VoiceCall.conf`, and `marble.conf` (installed as `/usr/share/alsa/ucm2/conf.d/sm8450/SM7475-Xiaomi-Marble.conf`)
- `tweaks/haptics/`: **new**, installs `71-xiaomi-marble-haptics.rules` (`qcom-spmi-haptics`, `FEEDBACKD_TYPE=vibra`, `uaccess`)
- `tweaks/sensor/`: updated `81-libssc-xiaomi-marble.rules` (`KERNEL=="fastrpc-sdsp"`, `SYSTEMD_WANTS+=hexagonrpcd-sdsp.service`) and `hexagonrpcd-sdsp-marble.conf` (`BindsTo`/`After=dev-fastrpc\x2dsdsp.device`)
- `tweaks/display/`: updated `50-marble-display-on.sh` from halhadus's `50-display-on.sh`

## Additional build dependencies

In addition to the dependencies listed in `addons-marble/README.md`:

- **Arch Linux ARM**: `sudo pacman -S --needed m4 alsa-utils` (provides `m4` and `alsatplg` to compile `SM7475-Xiaomi-Marble-tplg.bin`)
- The sensor build generates the registry from the sensor configs in the `firmware-xiaomi-marble` submodule, and installs it under `/usr/share/qcom/sm7475/Xiaomi/marble/sensors/registry`. It uses `sscregistrygen` from `PATH` if available; otherwise it downloads and verifies sensh source and builds the generator using the host's C compiler and JSON-C. On Arch, install these with `sudo pacman -S --needed gcc json-c`. Ensure the firmware submodule is initialized and its sensor data is installed separately. Uninstall leaves the registry in place to preserve any changes made after installation.

## Build and install

All three upstream sources from `firmware-xiaomi-marble/APKBUILD` (`firmware-xiaomi-marble-1.tar.xz`, `voice.bin`, and `audioreach-topology`) have been downloaded, SHA512-verified, and staged in this directory:

- `firmware/marble/` contains the exact upstream `qcom/sm7475/xiaomi/marble/` blobs (including `cdsp.*`) plus `voice.bin`.
- `firmware/hexagonfs/sm7475/Xiaomi/marble/` contains the exact upstream `sensors/` and `socinfo/` files (with the flattened pre-generated `sensors/registry/`).
- `firmware/generic/.work/audioreach-topology-592149f12d1606ba905f4a70dfa4d436c3aac160.tar.gz` is pre-staged so `make build` only needs `m4` and `alsatplg` to compile `SM7475-Xiaomi-Marble-tplg.bin`.

Run on the phone (or inside its Arch Linux ARM chroot):

```sh
make build
sudo make install
```

## Notes
- `marble-sim2-off` from `device-xiaomi-marble` is not included here; add it separately if you need SIM slot 2 power-off handling.
