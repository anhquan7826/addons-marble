DESTDIR ?=

UMTPRD_VERSION := 2.0.0
UMTPRD_SHA256 := ec615675cbd7f37762e95708ca42eb56206aaa5e1b0e29f9b784ca7e85d1fdac
UMTPRD_URL := https://github.com/viveris/uMTP-Responder/archive/refs/tags/umtprd-$(UMTPRD_VERSION).tar.gz
UMTPRD_ROOT := $(CURDIR)/.work/umtprd-$(UMTPRD_VERSION)
UMTPRD_SRC := $(UMTPRD_ROOT)/src
UMTPRD_TARBALL := $(UMTPRD_ROOT)/umtprd.tar.gz
UMTPRD_BIN := $(UMTPRD_SRC)/umtprd

ifneq ($(strip $(CROSS_COMPILE)),)
CC := $(CROSS_COMPILE)gcc
endif

.PHONY: all clean build install uninstall

all: install

build: $(UMTPRD_BIN)

$(UMTPRD_TARBALL):
	@mkdir -p "$(UMTPRD_ROOT)"
	@echo "Downloading uMTP-Responder $(UMTPRD_VERSION)"
	@curl --fail --location --silent --show-error "$(UMTPRD_URL)" --output "$@.tmp"
	@printf '%s  %s\n' "$(UMTPRD_SHA256)" "$@.tmp" | sha256sum --check --status || { \
		printf '%s\n' 'uMTP-Responder source checksum verification failed' >&2; \
		rm -f "$@.tmp"; \
		exit 1; \
	}
	@mv "$@.tmp" "$@"

$(UMTPRD_SRC)/.extracted: $(UMTPRD_TARBALL)
	@mkdir -p "$(UMTPRD_SRC)"
	@tar -xzf "$(UMTPRD_TARBALL)" --strip-components=1 -C "$(UMTPRD_SRC)"
	@touch "$@"

$(UMTPRD_BIN): $(UMTPRD_SRC)/.extracted
	$(MAKE) -C "$(UMTPRD_SRC)" CC="$(CC)"

install: build
	@echo "Installing uMTP-Responder $(UMTPRD_VERSION)"
	install -Dm755 "$(UMTPRD_BIN)" "$(DESTDIR)/usr/bin/umtprd"
	install -Dm644 "$(UMTPRD_SRC)/LICENSE" "$(DESTDIR)/usr/share/licenses/umtprd/LICENSE"
	@echo "Installing storage tweaks"
	install -Dm644 "$(CURDIR)/60-marble-storage.rules" "$(DESTDIR)/usr/lib/udev/rules.d/60-marble-storage.rules"

uninstall:
	@echo "Uninstalling storage tweaks"
	rm -f "$(DESTDIR)/usr/lib/udev/rules.d/60-marble-storage.rules"
	rm -f "$(DESTDIR)/usr/bin/umtprd"
	rm -f "$(DESTDIR)/usr/share/licenses/umtprd/LICENSE"
	-rmdir "$(DESTDIR)/usr/share/licenses/umtprd" 2>/dev/null || true

clean:
	@echo "Cleaning uMTP-Responder build artifacts"
	rm -rf "$(UMTPRD_ROOT)"