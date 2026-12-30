DESTDIR ?=

.PHONY: all clean build install uninstall

all: install

build:
	@echo "Nothing to build"

install:
	@echo "Installing network tweaks"
	install -Dm755 "$(CURDIR)/99-wifi-mac-random.conf" "$(DESTDIR)/etc/NetworkManager/conf.d/"

uninstall:
	@echo "Uninstalling network tweaks"
	rm -f "$(DESTDIR)/etc/NetworkManager/conf.d/99-wifi-mac-random.conf"

clean:
	@echo "Nothing to clean"