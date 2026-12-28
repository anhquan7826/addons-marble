DESTDIR ?=
BUILDDIR := "$(CURDIR)/.build"

.PHONY: all clean build install uninstall

all: install

build:
	@echo "Nothing to build"

install:
	@echo "Installing display tweaks"
	install -Dm755 "$(CURDIR)"/50-marble-display-on.sh "$(DESTDIR)"/usr/share/mkinitfs/hooks/50-marble-display-on.sh

uninstall:
	@echo "Uninstalling display tweaks"
	rm -f "$(DESTDIR)"/usr/share/mkinitfs/hooks/50-marble-display-on.sh

clean:
	@echo "Nothing to clean"