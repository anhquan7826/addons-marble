DESTDIR            ?=

include build-versions.mk

HEXAGONRPC_VERSION             := $(HEXAGONRPC_DEFAULT_VERSION)
HEXAGON_RPC_BUILD_ROOT         := $(CURDIR)/.work/hexagonrpc-$(HEXAGONRPC_VERSION)
HEXAGON_RPC_MESON_BUILD_DIR    := $(HEXAGON_RPC_BUILD_ROOT)/meson-build

LIBSSC_VERSION     := $(LIBSSC_DEFAULT_VERSION)
LIBSSC_ROOT        := $(CURDIR)/.work/libssc-$(LIBSSC_VERSION)
LIBSSC_BUILD_DIR   := $(LIBSSC_ROOT)/meson-build

ISP_VERSION        := $(ISP_DEFAULT_VERSION)
ISP_ROOT           := $(CURDIR)/.work/iio-sensor-proxy-$(ISP_VERSION)
ISP_BUILD_DIR      := $(ISP_ROOT)/meson-build

export HEXAGONRPC_VERSION HEXAGON_RPC_BUILD_ROOT LIBSSC_VERSION LIBSSC_ROOT ISP_VERSION ISP_ROOT

SENSH_VERSION      := 2.0.0
SENSH_URL          := https://gitlab.com/flamingradian/sensh/-/archive/v$(SENSH_VERSION)/sensh-v$(SENSH_VERSION).tar.gz
SENSH_SHA512       := e6b6eb299c8e44a704dc62afad4d2067d058a3f3dfa26d94cdf021587b4115f75567104c64939de93cad70a21f0d8fd62aae2d6ab2419452bafb4c7f4bda4558
SENSH_ROOT         := $(CURDIR)/.work/sensh-$(SENSH_VERSION)
SENSH_TARBALL      := $(SENSH_ROOT)/sensh.tar.gz
SENSH_SRC          := $(SENSH_ROOT)/sscregistrygen.c
SENSH_BINARY       := $(SENSH_ROOT)/sscregistrygen
SENSH_INPUT_DIR    := $(CURDIR)/sensor_configs
SENSH_SENSOR_PATH  := /usr/share/qcom/sm7475/Xiaomi/marble/sensors
SENSH_REGISTRY_DIR := $(SENSH_ROOT)/registry

ifeq ($(shell command -v sscregistrygen),)
SENSH_GENERATOR_DEP := $(SENSH_BINARY)
SENSH_GENERATOR     := $(SENSH_BINARY)
else
SENSH_GENERATOR     := sscregistrygen
endif

.PHONY: all clean build install fetch extract uninstall \
	build-hexagonrpc build-libssc build-iio-sensor-proxy build-sensor-registry check-iio-sensor-proxy-conflict

all: build

fetch:
	@bash "$(CURDIR)/build-hexagonrpc.sh" --fetch
	@bash "$(CURDIR)/build-iio-sensor-proxy.sh" --fetch

extract:
	@bash "$(CURDIR)/build-hexagonrpc.sh" --extract
	@bash "$(CURDIR)/build-iio-sensor-proxy.sh" --extract

$(SENSH_TARBALL):
	@mkdir -p "$(dir $@)"
	@echo "Downloading sensh $(SENSH_VERSION)"
	@set -e; \
	trap 'rm -f "$@.tmp"' EXIT; \
	curl --fail --location --silent --show-error "$(SENSH_URL)" --output "$@.tmp"; \
	printf '%s  %s\n' "$(SENSH_SHA512)" "$@.tmp" | sha512sum --check; \
	mv "$@.tmp" "$@"

$(SENSH_SRC): $(SENSH_TARBALL)
	@echo "Extracting sscregistrygen"
	@set -e; \
	trap 'rm -f "$@.tmp"' EXIT; \
	tar -xOzf "$<" "sensh-v$(SENSH_VERSION)/tools/sscregistrygen.c" > "$@.tmp"; \
	mv "$@.tmp" "$@"

$(SENSH_BINARY): $(SENSH_SRC)
	@echo "Building sscregistrygen"
	@pkg-config --exists json-c || { echo "Required library not found (pkg-config): json-c" >&2; exit 1; }
	@set -e; \
	trap 'rm -f "$@.tmp"' EXIT; \
	$(CC) $(CPPFLAGS) $(CFLAGS) $$(pkg-config --cflags json-c) $(LDFLAGS) -o "$@.tmp" "$<" $$(pkg-config --libs json-c); \
	mv "$@.tmp" "$@"

build: build-hexagonrpc build-iio-sensor-proxy build-sensor-registry

build-sensor-registry: $(SENSH_GENERATOR_DEP)
	@echo "Generating sensor registry"
	@mkdir -p "$(SENSH_ROOT)"
	@rm -rf "$(SENSH_REGISTRY_DIR)"
	@python3 "$(CURDIR)/sensor-registry.py" "$(SENSH_INPUT_DIR)" "$(SENSH_REGISTRY_DIR)" --generator "$(SENSH_GENERATOR)"

build-hexagonrpc: export CC := $(CC)
build-hexagonrpc:
	@bash "$(CURDIR)/build-hexagonrpc.sh"

build-libssc:
	@bash "$(CURDIR)/build-iio-sensor-proxy.sh" --libssc-only

build-iio-sensor-proxy:
	@bash "$(CURDIR)/build-iio-sensor-proxy.sh"

# Installing over a distro-packaged iio-sensor-proxy (built without libssc)
# would be undone by the next package upgrade.
check-iio-sensor-proxy-conflict:
	@if [ -z "$(DESTDIR)" ]; then \
		if { command -v pacman >/dev/null 2>&1 && pacman -Qq iio-sensor-proxy >/dev/null 2>&1; } || \
		   { command -v dpkg-query >/dev/null 2>&1 && dpkg-query -W -f='$${Status}' iio-sensor-proxy 2>/dev/null | grep -q 'ok installed'; } || \
		   { command -v rpm >/dev/null 2>&1 && rpm -q iio-sensor-proxy >/dev/null 2>&1; }; then \
			printf '%s\n' 'The distro iio-sensor-proxy package is installed; remove it first (see addons-marble/README.md)' >&2; \
			exit 1; \
		fi; \
	fi

install: build check-iio-sensor-proxy-conflict
	@echo "Installing hexagonrpc $(HEXAGONRPC_VERSION)"
	@DESTDIR="$(DESTDIR)" ninja -C "$(HEXAGON_RPC_MESON_BUILD_DIR)" install
	@echo "Installing libssc $(LIBSSC_VERSION)"
	@DESTDIR="$(DESTDIR)" meson install --no-rebuild -C "$(LIBSSC_BUILD_DIR)"
	@echo "Installing iio-sensor-proxy $(ISP_VERSION)"
	@DESTDIR="$(DESTDIR)" meson install --no-rebuild -C "$(ISP_BUILD_DIR)"
	@if [ -z "$(DESTDIR)" ]; then ldconfig; fi
	install -d "$(DESTDIR)/usr/lib/systemd/system/multi-user.target.wants"
	ln -sfn "../hexagonrpcd-sdsp.service" "$(DESTDIR)/usr/lib/systemd/system/multi-user.target.wants/hexagonrpcd-sdsp.service"
	install -Dm644 "$(CURDIR)/hexagonrpc.sysusers" "$(DESTDIR)/usr/lib/sysusers.d/hexagonrpc.conf"
	@if [ -z "$(DESTDIR)" ] && command -v systemd-sysusers >/dev/null 2>&1; then \
		systemd-sysusers /usr/lib/sysusers.d/hexagonrpc.conf; \
	fi
	install -Dm644 "$(CURDIR)/10-fastrpc.rules" "$(DESTDIR)/usr/lib/udev/rules.d/10-fastrpc.rules"
	install -Dm644 "$(CURDIR)/81-libssc-xiaomi-marble.rules" "$(DESTDIR)/usr/lib/udev/rules.d/81-libssc-xiaomi-marble.rules"
	install -Dm644 "$(CURDIR)/90-iio-sensor-proxy-ssc.rules" "$(DESTDIR)/usr/lib/udev/rules.d/90-iio-sensor-proxy-ssc.rules"
	install -Dm644 "$(CURDIR)/hexagonrpcd-sdsp-marble.conf" "$(DESTDIR)/usr/lib/systemd/system/hexagonrpcd-sdsp.service.d/50-marble.conf"
	install -Dm644 "$(CURDIR)/iio-sensor-proxy-marble.conf" "$(DESTDIR)/usr/lib/systemd/system/iio-sensor-proxy.service.d/50-marble.conf"
	install -d "$(DESTDIR)$(SENSH_SENSOR_PATH)"
	cp -a "$(SENSH_REGISTRY_DIR)" "$(DESTDIR)$(SENSH_SENSOR_PATH)/"

uninstall:
	@echo "Uninstalling iio-sensor-proxy $(ISP_VERSION) and libssc $(LIBSSC_VERSION)"
	@for log in "$(ISP_BUILD_DIR)/meson-logs/install-log.txt" "$(LIBSSC_BUILD_DIR)/meson-logs/install-log.txt"; do \
		[ -f "$$log" ] || continue; \
		grep -v '^#' "$$log" | while IFS= read -r f; do \
			[ -d "$$f" ] || rm -f "$$f"; \
		done; \
	done
	@if [ -z "$(DESTDIR)" ]; then ldconfig; fi
	@echo "Uninstalling hexagonrpc $(HEXAGONRPC_VERSION)"
	@if [ -f "$(HEXAGON_RPC_MESON_BUILD_DIR)/install_manifest.txt" ]; then \
		while IFS= read -r f; do \
			rm -f "$(DESTDIR)$$f"; \
		done < "$(HEXAGON_RPC_MESON_BUILD_DIR)/install_manifest.txt"; \
	fi
	rm -f "$(DESTDIR)/usr/lib/systemd/system/multi-user.target.wants/hexagonrpcd-sdsp.service"
	rm -f "$(DESTDIR)/usr/lib/sysusers.d/hexagonrpc.conf"
	rm -f "$(DESTDIR)/usr/lib/udev/rules.d/10-fastrpc.rules"
	rm -f "$(DESTDIR)/usr/lib/udev/rules.d/81-libssc-xiaomi-marble.rules"
	rm -f "$(DESTDIR)/usr/lib/udev/rules.d/90-iio-sensor-proxy-ssc.rules"
	rm -f "$(DESTDIR)/usr/lib/systemd/system/hexagonrpcd-sdsp.service.d/50-marble.conf"
	rm -f "$(DESTDIR)/usr/lib/systemd/system/iio-sensor-proxy.service.d/50-marble.conf"
	-rmdir "$(DESTDIR)/usr/lib/systemd/system/hexagonrpcd-sdsp.service.d" 2>/dev/null || true
	-rmdir "$(DESTDIR)/usr/lib/systemd/system/iio-sensor-proxy.service.d" 2>/dev/null || true
	-rmdir "$(DESTDIR)/usr/lib/systemd/system/multi-user.target.wants" 2>/dev/null || true

clean:
	@echo "Cleaning build artifacts"
	@rm -rf "$(HEXAGON_RPC_BUILD_ROOT)" "$(LIBSSC_ROOT)" "$(ISP_ROOT)" "$(SENSH_ROOT)"