DESTDIR ?=
BUILDDIR := "$(CURDIR)/.build"

.PHONY: all clean build install uninstall

all: build install

build:
	@echo "Nothing to build"

install:
	@echo "Installing power tweaks"
	install -Dm644 "$(CURDIR)/systemd-sleep.conf" "$(DESTDIR)/usr/lib/systemd/sleep.conf.d/30-marble.conf"

uninstall:
	@echo "Uninstalling power tweaks"
	rm -f "$(DESTDIR)/usr/lib/systemd/sleep.conf.d/30-marble.conf"

clean:
	@echo "Nothing to clean"
