DESTDIR            ?=

HEXAGONRPC_VERSION 			   := 0.5.0
HEXAGONRPC_URL     			   := https://github.com/linux-msm/hexagonrpc/archive/refs/tags/v$(HEXAGONRPC_VERSION).tar.gz
HEXAGON_RPC_BUILD_ROOT         := $(CURDIR)/.work/hexagonrpc-$(HEXAGONRPC_VERSION)
HEXAGON_RPC_SRC_DIR            := $(HEXAGON_RPC_BUILD_ROOT)/src
HEXAGON_RPC_MESON_BUILD_DIR    := $(HEXAGON_RPC_BUILD_ROOT)/meson-build
HEXAGON_RPC_SRC_TARBALL        := $(HEXAGON_RPC_BUILD_ROOT)/hexagonrpc.tar.gz
HEXAGON_RPC_MESON_CROSS_FILE   := $(HEXAGON_RPC_BUILD_ROOT)/aarch64-cross.ini

LIBSSC_VERSION     := 0.4.4
LIBSSC_URL         := https://codeberg.org/DylanVanAssche/libssc/archive/v$(LIBSSC_VERSION).tar.gz
LIBSSC_ROOT        := $(CURDIR)/.work/libssc-$(LIBSSC_VERSION)
LIBSSC_SRC_DIR     := $(LIBSSC_ROOT)/src
LIBSSC_BUILD_DIR   := $(LIBSSC_ROOT)/meson-build
LIBSSC_TARBALL     := $(LIBSSC_ROOT)/libssc.tar.gz

ISP_VERSION        := 3.9
ISP_URL            := https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/archive/$(ISP_VERSION)/iio-sensor-proxy-$(ISP_VERSION).tar.gz
ISP_ROOT           := $(CURDIR)/.work/iio-sensor-proxy-$(ISP_VERSION)
ISP_SRC_DIR        := $(ISP_ROOT)/src
ISP_BUILD_DIR      := $(ISP_ROOT)/meson-build
ISP_TARBALL        := $(ISP_ROOT)/iio-sensor-proxy.tar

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

REQUIRED_TOOLS := curl tar meson ninja \
	gcc ar strip ranlib pkg-config protoc protoc-gen-c python3 bzip2 g-ir-scanner

REQUIRED_PKGCONFIG := 'glib-2.0 >= 2.76' 'gio-unix-2.0' 'gudev-1.0 >= 237' \
	'polkit-gobject-1 >= 0.91' 'qmi-glib >= 1.33.4' 'libprotobuf-c' \
	'gobject-introspection-1.0'

.PHONY: all clean build install check-tools fetch extract uninstall \
	build-hexagonrpc build-libssc build-iio-sensor-proxy build-sensor-registry check-iio-sensor-proxy-conflict

all: build

check-tools:
	@for tool in $(REQUIRED_TOOLS); do \
		command -v "$$tool" >/dev/null 2>&1 || { \
			printf 'Required build tool not found: %s\n' "$$tool" >&2; \
			exit 1; \
		}; \
	done
	@for mod in $(REQUIRED_PKGCONFIG); do \
		pkg-config --exists "$$mod" || { \
			printf 'Required library not found (pkg-config): %s\n' "$$mod" >&2; \
			exit 1; \
		}; \
	done

fetch: check-tools $(HEXAGON_RPC_SRC_TARBALL) $(LIBSSC_TARBALL) $(ISP_TARBALL)

# $(call download,name,url,output)
define download
	@mkdir -p "$(dir $(3))"
	@echo "Downloading $(1)"
	@curl --fail --location --silent --show-error "$(2)" --output "$(3).tmp"
	@mv "$(3).tmp" "$(3)"
endef

$(HEXAGON_RPC_SRC_TARBALL):
	$(call download,hexagonrpc $(HEXAGONRPC_VERSION),$(HEXAGONRPC_URL),$@)

$(LIBSSC_TARBALL):
	$(call download,libssc $(LIBSSC_VERSION),$(LIBSSC_URL),$@)

$(ISP_TARBALL):
	$(call download,iio-sensor-proxy $(ISP_VERSION),$(ISP_URL),$@)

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

extract: fetch $(HEXAGON_RPC_SRC_DIR)/.extracted $(LIBSSC_SRC_DIR)/.extracted $(ISP_SRC_DIR)/.extracted

$(HEXAGON_RPC_SRC_DIR)/.extracted: $(HEXAGON_RPC_SRC_TARBALL)
	@echo "Extracting source tarball"
	@mkdir -p "$(HEXAGON_RPC_SRC_DIR)"
	@tar -xf "$(HEXAGON_RPC_SRC_TARBALL)" --strip-components=1 -C "$(HEXAGON_RPC_SRC_DIR)"
	@touch "$@"

$(LIBSSC_SRC_DIR)/.extracted: $(LIBSSC_TARBALL)
	@echo "Extracting libssc $(LIBSSC_VERSION)"
	@mkdir -p "$(LIBSSC_SRC_DIR)"
	@tar -xf "$(LIBSSC_TARBALL)" --strip-components=1 -C "$(LIBSSC_SRC_DIR)"
	@touch "$@"

$(ISP_SRC_DIR)/.extracted: $(ISP_TARBALL)
	@echo "Extracting iio-sensor-proxy $(ISP_VERSION)"
	@mkdir -p "$(ISP_SRC_DIR)"
	@tar -xf "$(ISP_TARBALL)" --strip-components=1 -C "$(ISP_SRC_DIR)"
	@touch "$@"

$(HEXAGON_RPC_MESON_CROSS_FILE): check-tools
	@mkdir -p "$(HEXAGON_RPC_BUILD_ROOT)"
	@gcc=$$(command -v "gcc"); \
	ar=$$(command -v "ar"); \
	strip=$$(command -v "strip"); \
	ranlib=$$(command -v "ranlib"); \
	pkg_config=$$(command -v "pkg-config"); \
	cmake=$$(command -v cmake); \
	printf '%s\n' \
		'[binaries]' \
		"c = '$$gcc'" \
		"ar = '$$ar'" \
		"strip = '$$strip'" \
		"ranlib = '$$ranlib'" \
		"pkg-config = '$$pkg_config'" \
		"cmake = '$$cmake'" \
		'' \
		'[host_machine]' \
		"system = 'linux'" \
		"cpu_family = 'aarch64'" \
		"cpu = 'aarch64'" \
		"endian = 'little'" \
		'' \
		'[properties]' \
		'needs_exe_wrapper = true' \
		> "$(HEXAGON_RPC_MESON_CROSS_FILE)"

build: build-hexagonrpc build-libssc build-iio-sensor-proxy build-sensor-registry

build-sensor-registry: $(SENSH_GENERATOR_DEP)
	@echo "Generating sensor registry"
	@mkdir -p "$(SENSH_ROOT)"
	@rm -rf "$(SENSH_REGISTRY_DIR)"
	@python3 "$(CURDIR)/sensor-registry.py" "$(SENSH_INPUT_DIR)" "$(SENSH_REGISTRY_DIR)" --generator "$(SENSH_GENERATOR)"

build-hexagonrpc: extract $(HEXAGON_RPC_MESON_CROSS_FILE)
	@echo "Configuring and building hexagonrpc $(HEXAGONRPC_VERSION)"
	@if [ ! -f "$(HEXAGON_RPC_MESON_BUILD_DIR)/build.ninja" ]; then \
		meson setup "$(HEXAGON_RPC_MESON_BUILD_DIR)" "$(HEXAGON_RPC_SRC_DIR)" \
			--cross-file "$(HEXAGON_RPC_MESON_CROSS_FILE)" \
			--prefix /usr \
			--libdir=lib \
			--buildtype=release; \
	else \
		meson setup --reconfigure "$(HEXAGON_RPC_MESON_BUILD_DIR)" "$(HEXAGON_RPC_SRC_DIR)" \
			--cross-file "$(HEXAGON_RPC_MESON_CROSS_FILE)" \
			--prefix /usr \
			--libdir=lib \
			--buildtype=release; \
	fi
	@ninja -C "$(HEXAGON_RPC_MESON_BUILD_DIR)"

# libssc and iio-sensor-proxy are built natively against the running distro's
# libraries; the libdir follows the distro (lib, lib64 or the multiarch dir).
build-libssc: extract
	@echo "Configuring and building libssc $(LIBSSC_VERSION)"
	@if [ ! -f "$(LIBSSC_BUILD_DIR)/build.ninja" ]; then \
		meson setup "$(LIBSSC_BUILD_DIR)" "$(LIBSSC_SRC_DIR)" \
			--prefix /usr \
			--buildtype=release; \
	fi
	@ninja -C "$(LIBSSC_BUILD_DIR)"

# Link against the not-yet-installed libssc through its -uninstalled.pc file.
build-iio-sensor-proxy: build-libssc
	@echo "Configuring and building iio-sensor-proxy $(ISP_VERSION) with libssc"
	@if [ ! -f "$(ISP_BUILD_DIR)/build.ninja" ]; then \
		PKG_CONFIG_PATH="$(LIBSSC_BUILD_DIR)/meson-uninstalled$${PKG_CONFIG_PATH:+:$$PKG_CONFIG_PATH}" \
		meson setup "$(ISP_BUILD_DIR)" "$(ISP_SRC_DIR)" \
			--prefix /usr \
			--buildtype=release \
			-Dssc-support=enabled \
			-Dsystemdsystemunitdir=/usr/lib/systemd/system \
			-Dudevrulesdir=/usr/lib/udev/rules.d; \
	fi
	@ninja -C "$(ISP_BUILD_DIR)"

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