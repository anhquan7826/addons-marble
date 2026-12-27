HEXAGONRPC_VERSION := 0.5.0
HEXAGONRPC_SHA256  := 2173985932ab68d8ac593f9954357123bdbbbe9ba5f1b17a098d9cbcec22c5d5
HEXAGONRPC_URL     := https://github.com/linux-msm/hexagonrpc/archive/refs/tags/v$(HEXAGONRPC_VERSION).tar.gz

DESTDIR            ?=

BUILD_ROOT         := $(CURDIR)/.work/hexagonrpc-$(HEXAGONRPC_VERSION)
SRC_DIR            := $(BUILD_ROOT)/src
MESON_BUILD_DIR    := $(BUILD_ROOT)/meson-build
SOURCE_TARBALL     := $(BUILD_ROOT)/hexagonrpc.tar.gz
MESON_CROSS_FILE   := $(BUILD_ROOT)/aarch64-cross.ini

LIBSSC_VERSION     := 0.4.4
LIBSSC_SHA256      := 716d6bd6b34d2d753060c6b54c9a87e34fae75b724c763bf9ef487efa3621587
LIBSSC_URL         := https://codeberg.org/DylanVanAssche/libssc/archive/v$(LIBSSC_VERSION).tar.gz
LIBSSC_ROOT        := $(CURDIR)/.work/libssc-$(LIBSSC_VERSION)
LIBSSC_SRC_DIR     := $(LIBSSC_ROOT)/src
LIBSSC_BUILD_DIR   := $(LIBSSC_ROOT)/meson-build
LIBSSC_TARBALL     := $(LIBSSC_ROOT)/libssc.tar.gz

ISP_VERSION        := 3.9
ISP_SHA256         := af5edd307dcfa52dc3a242d13b7cc756e90a71640caf332efbad960e21649ae4
ISP_URL            := https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/archive/$(ISP_VERSION)/iio-sensor-proxy-$(ISP_VERSION).tar.gz
ISP_ROOT           := $(CURDIR)/.work/iio-sensor-proxy-$(ISP_VERSION)
ISP_SRC_DIR        := $(ISP_ROOT)/src
ISP_BUILD_DIR      := $(ISP_ROOT)/meson-build
ISP_TARBALL        := $(ISP_ROOT)/iio-sensor-proxy.tar

REQUIRED_TOOLS := curl tar sha256sum meson ninja \
	gcc ar strip ranlib pkg-config protoc protoc-gen-c python3 bzip2 g-ir-scanner

REQUIRED_PKGCONFIG := 'glib-2.0 >= 2.76' 'gio-unix-2.0' 'gudev-1.0 >= 237' \
	'polkit-gobject-1 >= 0.91' 'qmi-glib >= 1.33.4' 'libprotobuf-c' \
	'gobject-introspection-1.0'

.PHONY: all clean build install check-tools fetch extract uninstall \
	build-hexagonrpc build-libssc build-iio-sensor-proxy check-iio-sensor-proxy-conflict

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

fetch: check-tools $(SOURCE_TARBALL) $(LIBSSC_TARBALL) $(ISP_TARBALL)

# $(call download,name,url,sha256,output)
define download
	@mkdir -p "$(dir $(4))"
	@echo "Downloading $(1)"
	@curl --fail --location --silent --show-error "$(2)" --output "$(4).tmp"
	@printf '%s  %s\n' "$(3)" "$(4).tmp" | sha256sum --check --status || { \
		printf '%s\n' 'Source checksum verification failed: $(1)' >&2; \
		rm -f "$(4).tmp"; \
		exit 1; \
	}
	@mv "$(4).tmp" "$(4)"
endef

$(LIBSSC_TARBALL):
	$(call download,libssc $(LIBSSC_VERSION),$(LIBSSC_URL),$(LIBSSC_SHA256),$@)

$(ISP_TARBALL):
	$(call download,iio-sensor-proxy $(ISP_VERSION),$(ISP_URL),$(ISP_SHA256),$@)

$(SOURCE_TARBALL):
	@mkdir -p "$(BUILD_ROOT)"
	@echo "Downloading hexagonrpc $(HEXAGONRPC_VERSION)"
	@curl --fail --location --silent --show-error \
		"$(HEXAGONRPC_URL)" \
		--output "$(SOURCE_TARBALL).tmp"
	@printf '%s  %s\n' "$(HEXAGONRPC_SHA256)" "$(SOURCE_TARBALL).tmp" | sha256sum --check --status || { \
		printf '%s\n' 'Source checksum verification failed' >&2; \
		rm -f "$(SOURCE_TARBALL).tmp"; \
		exit 1; \
	}
	@mv "$(SOURCE_TARBALL).tmp" "$(SOURCE_TARBALL)"

extract: fetch $(SRC_DIR)/.extracted $(LIBSSC_SRC_DIR)/.extracted $(ISP_SRC_DIR)/.extracted

$(SRC_DIR)/.extracted: $(SOURCE_TARBALL)
	@echo "Extracting source tarball"
	@mkdir -p "$(SRC_DIR)"
	@tar -xzf "$(SOURCE_TARBALL)" --strip-components=1 -C "$(SRC_DIR)"
	@touch "$@"

$(LIBSSC_SRC_DIR)/.extracted: $(LIBSSC_TARBALL)
	@echo "Extracting libssc $(LIBSSC_VERSION)"
	@mkdir -p "$(LIBSSC_SRC_DIR)"
	@tar -xzf "$(LIBSSC_TARBALL)" --strip-components=1 -C "$(LIBSSC_SRC_DIR)"
	@touch "$@"

$(ISP_SRC_DIR)/.extracted: $(ISP_TARBALL)
	@echo "Extracting iio-sensor-proxy $(ISP_VERSION)"
	@mkdir -p "$(ISP_SRC_DIR)"
	@tar -xf "$(ISP_TARBALL)" --strip-components=1 -C "$(ISP_SRC_DIR)"
	@touch "$@"

$(MESON_CROSS_FILE): check-tools
	@mkdir -p "$(BUILD_ROOT)"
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
		> "$(MESON_CROSS_FILE)"

build: build-hexagonrpc build-libssc build-iio-sensor-proxy

build-hexagonrpc: extract $(MESON_CROSS_FILE)
	@echo "Configuring and building hexagonrpc $(HEXAGONRPC_VERSION)"
	@if [ ! -f "$(MESON_BUILD_DIR)/build.ninja" ]; then \
		meson setup "$(MESON_BUILD_DIR)" "$(SRC_DIR)" \
			--cross-file "$(MESON_CROSS_FILE)" \
			--prefix /usr \
			--libdir=lib \
			--buildtype=release; \
	else \
		meson setup --reconfigure "$(MESON_BUILD_DIR)" "$(SRC_DIR)" \
			--cross-file "$(MESON_CROSS_FILE)" \
			--prefix /usr \
			--libdir=lib \
			--buildtype=release; \
	fi
	@ninja -C "$(MESON_BUILD_DIR)"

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
	@DESTDIR="$(DESTDIR)" ninja -C "$(MESON_BUILD_DIR)" install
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
	@if [ -f "$(MESON_BUILD_DIR)/install_manifest.txt" ]; then \
		while IFS= read -r f; do \
			rm -f "$(DESTDIR)$$f"; \
		done < "$(MESON_BUILD_DIR)/install_manifest.txt"; \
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
	@rm -rf "$(BUILD_ROOT)" "$(LIBSSC_ROOT)" "$(ISP_ROOT)"