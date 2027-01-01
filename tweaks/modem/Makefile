DESTDIR ?=
BUILDDIR := "$(CURDIR)/.build"
PKGS := qmi-glib qrtr-glib gio-unix-2.0
CFLAGS ?= -O2

.PHONY: all clean build install uninstall

all: install

build:
	@echo "Building SIM slot tweak"
	mkdir -p "$(BUILDDIR)"
	$(CC) $(CFLAGS) -std=gnu11 -Wall -Wextra $$(pkg-config --cflags $(PKGS)) "$(CURDIR)"/marble-sim2-off.c -o "$(BUILDDIR)/marble-sim2-off" $(LDFLAGS) $$(pkg-config --libs $(PKGS))

install:
	@echo "Installing SIM slot tweak"
	install -Dm755 "$(BUILDDIR)/marble-sim2-off" "$(DESTDIR)"/usr/libexec/marble-sim2-off
	install -Dm644 "$(CURDIR)"/marble-sim2-off.service "$(DESTDIR)"/usr/lib/systemd/system/marble-sim2-off.service
	install -Dm644 "$(CURDIR)"/80-marble-sim2-off.preset "$(DESTDIR)"/usr/lib/systemd/system-preset/80-marble-sim2-off.preset
	install -d "$(DESTDIR)/etc/systemd/system/multi-user.target.wants"
	ln -sfn "../marble-sim2-off.service" "$(DESTDIR)/usr/lib/systemd/system/multi-user.target.wants/marble-sim2-off.service"

uninstall:
	@echo "Uninstalling SIM slot tweak"
	rm -f "$(DESTDIR)"/usr/libexec/marble-sim2-off
	rm -f "$(DESTDIR)"/usr/lib/systemd/system/marble-sim2-off.service
	rm -f "$(DESTDIR)"/usr/lib/systemd/system-preset/80-marble-sim2-off.preset
	rm -f "$(DESTDIR)"/usr/lib/systemd/system/multi-user.target.wants/marble-sim2-off.service

clean:
	@echo "Cleaning SIM slot tweak"
	rm -rf "$(BUILDDIR)"
