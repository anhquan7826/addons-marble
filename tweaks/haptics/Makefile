DESTDIR ?=

.PHONY: all clean build install uninstall

all: install

build:
	@echo "Nothing to build"

install:
	@echo "Installing haptics tweaks (halhadus)"
	install -Dm644 "$(CURDIR)/71-xiaomi-marble-haptics.rules" "$(DESTDIR)/usr/lib/udev/rules.d/71-xiaomi-marble-haptics.rules"

uninstall:
	@echo "Uninstalling haptics tweaks"
	rm -f "$(DESTDIR)/usr/lib/udev/rules.d/71-xiaomi-marble-haptics.rules"

clean:
	@echo "Nothing to clean"
