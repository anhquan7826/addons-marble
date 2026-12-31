DESTDIR ?=
BUILDDIR := "$(CURDIR)/.build"
CFLAGS ?= -O2

.PHONY: all clean build install uninstall

all: build install

build:
	@echo "Building additional tools"
	mkdir -p "$(BUILDDIR)"
	$(CC) $(CFLAGS) -Wall -Wextra -std=gnu11 -o "$(BUILDDIR)/marble-abslot" "$(CURDIR)"/marble-abslot.c

install:
	@echo "Installing additional tools"
	install -Dm755 "$(BUILDDIR)/marble-abslot" "$(DESTDIR)"/usr/bin/marble-abslot
	install -Dm755 "$(CURDIR)/marble-usb-role" "$(DESTDIR)"/usr/bin/marble-usb-role
	install -Dm755 "$(CURDIR)/usb-mtp.desktop" "$(DESTDIR)"/usr/share/applications/
	install -Dm755 "$(CURDIR)/usb-otp.desktop" "$(DESTDIR)"/usr/share/applications/
	install -Dm755 "$(CURDIR)/usb-peripheral.desktop" "$(DESTDIR)"/usr/share/applications/

uninstall:
	@echo "Uninstalling additional tools"
	rm -f "$(DESTDIR)"/usr/bin/marble-abslot
	rm -f "$(DESTDIR)"/usr/bin/marble-usb-role
	rm -f "$(DESTDIR)"/usr/share/applications/usb-mtp.desktop
	rm -f "$(DESTDIR)"/usr/share/applications/usb-otp.desktop
	rm -f "$(DESTDIR)"/usr/share/applications/usb-peripheral.desktop

clean:
	@echo "Cleaning additional tools"
	rm -rf "$(BUILDDIR)"
