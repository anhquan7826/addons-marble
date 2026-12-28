DESTDIR ?=
BUILDDIR := .build
SRCDIR := usr
# Wi-Fi firmware comes from the distribution's linux-firmware package.
_vendor_ath11k := $(SRCDIR)/lib/firmware/ath11k
# linux-firmware's WCN6855 amss.bin 3.6510.45+ times out in MHI SBL on marble, so
# $(SRCDIR)/lib/firmware/updates/ath11k ships the 3.6510.41 build (linux-firmware
# 20261124, as used by postmarketOS), which takes priority over linux-firmware.

_topology_commit=592149f12d1606ba905f4a70dfa4d436c3aac160
_voice_commit=8016413cda4f8acf340754ce3d09251fa37e12da
_sensh_release := v2.0.0
_sensh_source := sensh-$(_sensh_release)
_sensh_sha512 := e6b6eb299c8e44a704dc62afad4d2067d058a3f3dfa26d94cdf021587b4115f75567104c64939de93cad70a21f0d8fd62aae2d6ab2419452bafb4c7f4bda4558
_ssc_root := $(BUILDDIR)/$(_sensh_source)
_ssc_binary := $(_ssc_root)/sscregistrygen

ifeq ($(shell command -v sscregistrygen),)
_ssc_dep := $(_ssc_binary)
_ssc_args := --generator "$(_ssc_binary)"
endif

.PHONY: all install uninstall

all: install

build: $(_ssc_dep)
	@echo "Building firmware additional files"
	mkdir -p "$(BUILDDIR)"
	wget "https://raw.githubusercontent.com/Halhadus/marble-call-audio/$(_voice_commit)/firmware/qcom/marble-voice-active.bin" -O "$(BUILDDIR)/voice-bin.bin"
	wget "https://github.com/linux-msm/audioreach-topology/archive/$(_topology_commit).tar.gz" -O "$(BUILDDIR)/audioreach-topology.tar.gz"
	tar -xf "$(BUILDDIR)/audioreach-topology.tar.gz" -C "$(BUILDDIR)"
	m4 -I "$(BUILDDIR)/audioreach-topology-$(_topology_commit)" "$(CURDIR)/SM7475-Xiaomi-Marble.m4" > "$(BUILDDIR)/SM7475-Xiaomi-Marble.conf"
	alsatplg -c "$(BUILDDIR)/SM7475-Xiaomi-Marble.conf" -o "$(BUILDDIR)/SM7475-Xiaomi-Marble-tplg.bin"
	python3 "$(CURDIR)/sensor-registry.py" "$(SRCDIR)/share/qcom/sm7475/Xiaomi/marble/sensors" "$(BUILDDIR)/registry" $(_ssc_args)

$(_ssc_binary): $(_ssc_root)/sscregistrygen.c Makefile
	$(CC) $(CPPFLAGS) $(CFLAGS) $(LDFLAGS) -o "$@" "$<" -ljson-c

$(_ssc_root)/sscregistrygen.c: Makefile
	@echo "Downloading sscregistrygen source ($(_sensh_release))"
	@set -e; \
	mkdir -p "$(@D)"; \
	archive=$$(mktemp "$(@D)/source.XXXXXX"); \
	trap 'rm -f "$$archive"' EXIT; \
	wget -O "$$archive" "https://gitlab.com/flamingradian/sensh/-/archive/$(_sensh_release)/$(_sensh_source).tar.gz"; \
	printf '%s  %s\n' "$(_sensh_sha512)" "$$archive" | sha512sum --check; \
	tar -xzf "$$archive" --touch --strip-components=2 -C "$(@D)" "$(_sensh_source)/tools/sscregistrygen.c"

install:
	@echo "Installing firmware"
	@cd "$(CURDIR)" && find $(SRCDIR) -path $(_vendor_ath11k) -prune -o -type f -print | while read -r f; do \
		install -Dm644 "$$f" "$(DESTDIR)/$$f" || exit 1; \
	done
	@cd "$(CURDIR)" && find $(SRCDIR) -path $(_vendor_ath11k) -prune -o -type l -print | while read -r f; do \
		install -d "$(DESTDIR)/$$(dirname "$$f")" && \
		cp -P --remove-destination "$$f" "$(DESTDIR)/$$f" || exit 1; \
	done
	install -Dm644 "$(BUILDDIR)/voice-bin.bin" "$(DESTDIR)/usr/lib/firmware/qcom/sm7475/xiaomi/marble/voice.bin"
	install -Dm644 "$(CURDIR)/topology.LICENSE" "$(DESTDIR)/usr/share/licenses/$pkgname/topology.LICENSE"
	install -Dm644 "$(BUILDDIR)/SM7475-Xiaomi-Marble-tplg.bin" "$(DESTDIR)/usr/lib/firmware/qcom/sm8450/SM7475-Xiaomi-Marble-tplg.bin"
	install -Dm644 "$(CURDIR)/firmware-initramfs.files" "$(DESTDIR)/usr/share/mkinitfs/files/firmware-xiaomi-marble.files"
	cp -a "$(BUILDDIR)/registry" "$(DESTDIR)/usr/share/qcom/sm7475/Xiaomi/marble/sensors/"

uninstall:
	@echo "Uninstalling firmware"
	@cd "$(CURDIR)" && find $(SRCDIR) -path $(_vendor_ath11k) -prune -o \( -type f -o -type l \) -print | while read -r f; do \
		rm -f "$(DESTDIR)/$$f"; \
	done
	@# Remove now-empty directories left behind, but never standard system dirs
	@cd "$(CURDIR)" && find $(SRCDIR) -depth -mindepth 2 -type d ! -path $(SRCDIR)/lib/firmware ! -path "$(_vendor_ath11k)*" | while read -r d; do \
		[ -d "$(DESTDIR)/$$d" ] && rmdir --ignore-fail-on-non-empty "$(DESTDIR)/$$d"; \
	done; true

clean:
	@echo "Cleaning build directory"
	rm -rf "$(BUILDDIR)"